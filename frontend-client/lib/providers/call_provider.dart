import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import '../models/call_state.dart';
import '../services/audio_service.dart';
import '../services/caller_persona_store.dart';
import '../services/device_services.dart';
import '../services/setup_preferences_store.dart';

/// Probes whether a recorded voice file still exists on disk.
typedef FileExistsProbe = Future<bool> Function(String filePath);

/// Centralized state provider for the GhostBuster simulated call lifecycle.
///
/// Encapsulates timer control, countdown progression, elapsed active duration,
/// audio triggers, in-call audio toggles, and current application locale.
class CallProvider extends ChangeNotifier {
  final AudioServiceBase _audioService;
  final ScreenWakeController _screenWake;
  final AssetProbe _assetProbe;
  final FileExistsProbe _fileExistsProbe;
  final SetupPreferencesStore? _preferencesStore;
  final CallerPersonaStore? _personaStore;
  final RingVibrationController _vibrationController;
  final ProximitySensorController _proximitySensor;

  CallSession _session = const CallSession();
  Timer? _countdownTimer;
  Timer? _elapsedTimer;
  Timer? _ringingTimeoutTimer;
  StreamSubscription<void>? _voiceCompleteSub;
  StreamSubscription<bool>? _proximitySub;

  /// In-app language choice; `null` follows the device language.
  Locale? _localeOverride;

  List<CallerPersona> _customPersonas = const [];
  bool _easterEggUnlocked = false;
  bool _easterEggEnabled = false;
  bool _hasSelectedCaller = false;

  bool _isStealthBlackout = false;
  bool _screenKeptOn = false;
  bool _proximityMonitoringEnabled = false;
  bool _isProximityNear = false;
  bool? _ringtoneAvailable;
  bool? _voiceAvailable;
  int _readinessCheck = 0;

  /// Tracks active operation generation to invalidate stale asynchronous callbacks.
  int _operationGeneration = 0;
  int _preferencesRevision = 0;
  bool _isDisposed = false;
  Future<void> _personaMutationTail = Future<void>.value();

  /// Delay boundaries according to UX specifications.
  static const int minCountdownDelay = 10;
  static const int maxCountdownDelay = 180;

  static Future<bool> _defaultFileExistsProbe(String filePath) async {
    try {
      return await File(filePath).exists();
    } catch (_) {
      return false;
    }
  }

  CallProvider({
    AudioServiceBase? audioService,
    ScreenWakeController? screenWake,
    AssetProbe? assetProbe,
    FileExistsProbe? fileExistsProbe,
    SetupPreferencesStore? preferencesStore,
    CallerPersonaStore? personaStore,
    RingVibrationController? vibrationController,
    ProximitySensorController? proximitySensor,
  })  : _audioService = audioService ?? AudioService(),
        _screenWake = screenWake ?? const PlatformScreenWakeController(),
        _assetProbe = assetProbe ?? bundleAssetExists,
        _fileExistsProbe = fileExistsProbe ?? _defaultFileExistsProbe,
        _preferencesStore = preferencesStore,
        _personaStore = personaStore,
        _vibrationController =
            vibrationController ?? PlatformRingVibrationController(),
        _proximitySensor =
            proximitySensor ?? PlatformProximitySensorController() {
    try {
      _voiceCompleteSub = _audioService.onVoiceComplete.listen(
        (_) => _handleVoiceComplete(),
        onError: (Object error) {
          debugPrint('[CallProvider] Voice completion stream error: $error');
        },
      );
    } catch (error) {
      debugPrint(
          '[CallProvider] Voice completion listener unavailable: $error');
    }
    try {
      _proximitySub = _proximitySensor.onProximityChanged.listen(
        _handleProximityChanged,
        onError: (Object error) {
          debugPrint('[CallProvider] Proximity stream error: $error');
        },
      );
    } catch (error) {
      debugPrint('[CallProvider] Proximity listener unavailable: $error');
    }
  }

  CallSession get session => _session;
  CallLifecycleState get state => _session.state;
  CallerPersona get persona => _session.persona;
  int get delaySeconds => _session.countdownSeconds;
  String get languageCode => _session.languageCode;
  String get situationText => _session.situationText;
  String get voiceScriptText => _session.voiceScriptText;
  int get remainingCountdown => _session.remainingCountdown;
  int get activeDurationSeconds => _session.activeDurationSeconds;
  bool get isMuted => _session.isMuted;
  bool get isSpeakerOn => _session.isSpeakerOn;
  bool get isCountdownActive => _session.state == CallLifecycleState.countdown;
  String get ringtoneId => _session.ringtoneId;
  String get ringtoneAsset => RingtoneOption.assetFor(_session.ringtoneId);
  int get ringingTimeoutSeconds => _session.ringingTimeoutSeconds;
  bool get autoEndOnVoiceComplete => _session.autoEndOnVoiceComplete;
  String get callSkinId => _session.callSkinId;
  bool get easterEggUnlocked => _easterEggUnlocked;
  bool get easterEggEnabled => _easterEggEnabled;

  /// User-created custom callers persisted locally (or kept in memory in tests).
  List<CallerPersona> get customPersonas =>
      List<CallerPersona>.unmodifiable(_customPersonas);

  /// All selectable callers: user-created callers and enabled Easter Egg
  /// callers.
  List<CallerPersona> get availablePersonas =>
      List<CallerPersona>.unmodifiable([
        ..._customPersonas,
        if (_easterEggUnlocked && _easterEggEnabled)
          ...CallerPersona.easterEggPersonas,
      ]);

  bool get hasCaller => _hasSelectedCaller;

  /// Whether pitch-black Stealth Blackout Mode is currently active.
  bool get isStealthBlackout => _isStealthBlackout;

  /// Id of the selected user recording, or null when using the persona asset.
  String? get selectedVoiceScenarioId => _session.selectedVoiceScenarioId;

  /// Device file path of the selected user recording, if any.
  String? get selectedVoiceFilePath => _session.selectedVoiceFilePath;

  /// Display name of the selected user recording, if known.
  String? get selectedVoiceScenarioName => _session.selectedVoiceScenarioName;

  /// Whether a user recording (rather than a bundled asset) will be played.
  bool get usesRecordedVoice =>
      (_session.selectedVoiceFilePath ?? '').isNotEmpty;

  /// Whether audio is currently playing, so the UI can block recording while a
  /// simulated call is producing sound.
  bool get isCallAudioActive =>
      _session.state == CallLifecycleState.ringing ||
      _session.state == CallLifecycleState.active;

  /// Selected in-app language, or English when following the device.
  Locale get currentLocale => _localeOverride ?? const Locale('en');

  /// Locale passed to MaterialApp; `null` means "use the device language".
  Locale? get localeOverride => _localeOverride;

  /// True once a readiness check found the selected ringtone file missing.
  bool get ringtoneMissing => _ringtoneAvailable == false;

  /// True once a readiness check found no playable voice for the persona.
  bool get voiceMissing => _voiceAvailable == false;

  /// Whether the screen is currently being held awake.
  bool get isScreenKeptOn => _screenKeptOn;

  /// Whether the proximity sensor currently detects the phone near the ear.
  bool get isProximityNear => _isProximityNear;

  /// Formatted call duration string (mm:ss).
  String get formattedElapsedTime {
    final minutes =
        (_session.activeDurationSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds =
        (_session.activeDurationSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  /// Restores persisted setup preferences and custom callers into the current
  /// configuration.
  ///
  /// Safe no-op when no store was injected, when disposed, or when storage
  /// fails. Ignored if a simulation starts or the user edits preferences while
  /// the load is in flight.
  Future<void> loadPreferences() async {
    final store = _preferencesStore;
    final personaStore = _personaStore;
    if ((store == null && personaStore == null) ||
        _isDisposed ||
        !_canEditConfiguration) {
      return;
    }

    final revision = _preferencesRevision;

    List<CallerPersona>? loadedCustomPersonas;
    if (personaStore != null) {
      try {
        loadedCustomPersonas = await personaStore.load();
      } catch (error) {
        debugPrint('[CallProvider] Failed to load custom callers: $error');
      }
      if (_isDisposed ||
          !_canEditConfiguration ||
          revision != _preferencesRevision) {
        return;
      }
    }

    SetupPreferences? loaded;
    if (store != null) {
      try {
        loaded = (await store.load()).sanitized();
      } catch (error) {
        debugPrint('[CallProvider] Failed to load setup preferences: $error');
      }
      if (_isDisposed ||
          !_canEditConfiguration ||
          revision != _preferencesRevision) {
        return;
      }
    }

    final nextCustomPersonas = loadedCustomPersonas != null
        ? List<CallerPersona>.unmodifiable(loadedCustomPersonas)
        : _customPersonas;
    final customPersonasChanged =
        !_samePersonaList(_customPersonas, nextCustomPersonas);

    if (loaded == null) {
      if (!customPersonasChanged) return;
      _customPersonas = nextCustomPersonas;
      notifyListeners();
      return;
    }

    final easterEggUnlocked = loaded.easterEggUnlocked;
    final easterEggEnabled = easterEggUnlocked && loaded.easterEggEnabled;

    var persona = SetupPreferences.personaForId(
      loaded.personaId,
      customPersonas: nextCustomPersonas,
    );
    final hasSelectedCaller = loaded.personaId != CallerPersona.noContactId &&
        !CallerPersona.isBuiltInId(persona.id);
    if (persona.isEasterEgg && !easterEggEnabled) {
      persona = CallerPersona.defaultPersona;
    }
    _hasSelectedCaller =
        hasSelectedCaller && (persona.isCustom || persona.isEasterEgg);

    final ringtone = SetupPreferences.isValidRingtoneId(loaded.ringtoneId)
        ? loaded.ringtoneId
        : RingtoneOption.defaultId;
    final delay = validateDelay(loaded.delaySeconds)
        ? loaded.delaySeconds
        : const CallSession().countdownSeconds;
    final scriptLanguage =
        SetupPreferences.isValidLanguageCode(loaded.scriptLanguage)
            ? loaded.scriptLanguage
            : const CallSession().languageCode;
    final localeOverride =
        SetupPreferences.isValidLanguageCode(loaded.localeOverride)
            ? Locale(loaded.localeOverride!)
            : null;
    final ringingTimeout = SetupPreferences.isValidRingingTimeoutSeconds(
            loaded.ringingTimeoutSeconds)
        ? loaded.ringingTimeoutSeconds
        : SetupPreferences.defaultRingingTimeoutSeconds;
    final autoEndOnVoiceComplete = loaded.autoEndOnVoiceComplete;
    final callSkin = SetupPreferences.isValidCallSkinId(loaded.callSkinId)
        ? loaded.callSkinId
        : CallScreenSkin.defaultId;

    final personaChanged = _session.persona != persona;
    final ringtoneChanged = _session.ringtoneId != ringtone;
    final delayChanged = _session.countdownSeconds != delay;
    final scriptChanged = _session.languageCode != scriptLanguage;
    final localeChanged = _localeOverride != localeOverride;
    final ringingTimeoutChanged =
        _session.ringingTimeoutSeconds != ringingTimeout;
    final autoEndChanged =
        _session.autoEndOnVoiceComplete != autoEndOnVoiceComplete;
    final callSkinChanged = _session.callSkinId != callSkin;
    final easterEggUnlockedChanged = _easterEggUnlocked != easterEggUnlocked;
    final easterEggEnabledChanged = _easterEggEnabled != easterEggEnabled;

    if (!customPersonasChanged &&
        !personaChanged &&
        !ringtoneChanged &&
        !delayChanged &&
        !scriptChanged &&
        !localeChanged &&
        !ringingTimeoutChanged &&
        !autoEndChanged &&
        !callSkinChanged &&
        !easterEggUnlockedChanged &&
        !easterEggEnabledChanged) {
      return;
    }

    final presetScript = persona.presetScriptFor(scriptLanguage);
    String? nextScript;
    if (personaChanged && presetScript != null && presetScript.isNotEmpty) {
      nextScript = presetScript;
    } else if (scriptChanged &&
        CallSession.isDefaultScript(_session.voiceScriptText)) {
      nextScript = (presetScript != null && presetScript.isNotEmpty)
          ? presetScript
          : CallSession.defaultScriptForLanguage(scriptLanguage);
    }

    _customPersonas = nextCustomPersonas;
    _easterEggUnlocked = easterEggUnlocked;
    _easterEggEnabled = easterEggEnabled;
    _session = _session.copyWith(
      persona: persona,
      ringtoneId: ringtone,
      countdownSeconds: delay,
      remainingCountdown: delay,
      languageCode: scriptLanguage,
      voiceScriptText: nextScript,
      ringingTimeoutSeconds: ringingTimeout,
      autoEndOnVoiceComplete: autoEndOnVoiceComplete,
      callSkinId: callSkin,
    );
    _localeOverride = localeOverride;
    if (personaChanged) _voiceAvailable = null;
    if (ringtoneChanged) _ringtoneAvailable = null;
    notifyListeners();
  }

  void _persistPreferences() {
    _preferencesRevision++;
    final store = _preferencesStore;
    if (store == null) return;
    final snapshot = SetupPreferences(
      personaId:
          _hasSelectedCaller ? _session.persona.id : CallerPersona.noContactId,
      ringtoneId: _session.ringtoneId,
      delaySeconds: validateDelay(_session.countdownSeconds)
          ? _session.countdownSeconds
          : SetupPreferences.defaultDelaySeconds,
      scriptLanguage: _session.languageCode,
      localeOverride: _localeOverride?.languageCode,
      ringingTimeoutSeconds: _session.ringingTimeoutSeconds,
      autoEndOnVoiceComplete: _session.autoEndOnVoiceComplete,
      callSkinId: _session.callSkinId,
      easterEggUnlocked: _easterEggUnlocked,
      easterEggEnabled: _easterEggEnabled,
    );
    unawaited(
      Future<void>.sync(() => store.save(snapshot)).catchError((Object error) {
        debugPrint(
            '[CallProvider] Failed to persist setup preferences: $error');
      }),
    );
  }

  /// Change active application locale between English, Tagalog, and Cebuano.
  void setLocale(Locale locale) {
    const supported = {'en', 'tl', 'ceb'};
    final effectiveLocale =
        supported.contains(locale.languageCode) ? locale : const Locale('en');
    if (_localeOverride == effectiveLocale) return;
    _localeOverride = effectiveLocale;
    notifyListeners();
    _persistPreferences();
  }

  /// Follow the device language again (resolved by MaterialApp).
  void useSystemLocale() {
    if (_localeOverride == null) return;
    _localeOverride = null;
    notifyListeners();
    _persistPreferences();
  }

  /// Select one of [RingtoneOption.assetPaths] for the next call.
  void setRingtone(String ringtoneId) {
    if (!_canEditConfiguration ||
        !RingtoneOption.assetPaths.containsKey(ringtoneId) ||
        _session.ringtoneId == ringtoneId) {
      return;
    }
    _session = _session.copyWith(ringtoneId: ringtoneId);
    _ringtoneAvailable = null;
    notifyListeners();
    _persistPreferences();
    unawaited(refreshAudioReadiness());
  }

  /// Checks whether the selected ringtone and voice (recorded file or persona
  /// asset) are available.
  ///
  /// Missing audio never blocks a call; the setup screen warns instead.
  /// Missing recorded files are auto-cleared so readiness falls back to the
  /// persona's bundled asset. Later checks supersede earlier ones in flight.
  Future<void> refreshAudioReadiness() async {
    final check = ++_readinessCheck;
    final ringtonePath = ringtoneAsset;
    final selectedPath = _session.selectedVoiceFilePath;
    final hasRecordedVoice = selectedPath != null && selectedPath.isNotEmpty;

    bool ringtoneOk;
    bool voiceOk;
    var clearedStaleRecording = false;
    try {
      ringtoneOk = await _assetProbe(ringtonePath);
      if (_isDisposed || check != _readinessCheck) return;

      if (hasRecordedVoice) {
        final recordedExists = await _fileExistsProbe(selectedPath);
        if (_isDisposed || check != _readinessCheck) return;
        if (recordedExists) {
          voiceOk = true;
        } else {
          if (_canEditConfiguration &&
              _session.selectedVoiceFilePath == selectedPath) {
            _preferencesRevision++;
            _session = _session.copyWith(clearSelectedVoice: true);
            clearedStaleRecording = true;
          }
          final voicePath = _session.persona.audioTrackAsset;
          voiceOk = voicePath != null &&
              voicePath.isNotEmpty &&
              await _assetProbe(voicePath);
        }
      } else {
        final voicePath = _session.persona.audioTrackAsset;
        voiceOk = voicePath != null &&
            voicePath.isNotEmpty &&
            await _assetProbe(voicePath);
      }
    } catch (error) {
      debugPrint('[CallProvider] Audio readiness check failed: $error');
      return;
    }

    if (_isDisposed || check != _readinessCheck) return;
    if (!clearedStaleRecording &&
        _ringtoneAvailable == ringtoneOk &&
        _voiceAvailable == voiceOk) {
      return;
    }
    _ringtoneAvailable = ringtoneOk;
    _voiceAvailable = voiceOk;
    notifyListeners();
  }

  /// Select the language used for the simulated voice script.
  void setScriptLanguage(String languageCode) {
    const supportedLanguageCodes = {'en', 'tl', 'ceb'};
    if (!_canEditConfiguration ||
        !supportedLanguageCodes.contains(languageCode) ||
        _session.languageCode == languageCode) {
      return;
    }

    final currentPreset =
        _session.persona.presetScriptFor(_session.languageCode);
    final matchesPreset = currentPreset != null &&
        currentPreset.isNotEmpty &&
        _session.voiceScriptText == currentPreset;
    final matchesDefault =
        CallSession.isDefaultScript(_session.voiceScriptText);

    String? nextScript;
    if (matchesPreset || matchesDefault) {
      final nextPreset = _session.persona.presetScriptFor(languageCode);
      nextScript = (nextPreset != null && nextPreset.isNotEmpty)
          ? nextPreset
          : CallSession.defaultScriptForLanguage(languageCode);
    }

    _session = _session.copyWith(
      languageCode: languageCode,
      voiceScriptText: nextScript,
    );
    notifyListeners();
    _persistPreferences();
  }

  /// Select a caller persona for the simulated call.
  ///
  /// When [persona] defines a localized preset script (such as Hacktoberfest
  /// Cebu Easter Egg comedy personas), updates `voiceScriptText` to that script.
  /// When switching away from a preset caller while `voiceScriptText` still
  /// matches that preset, resets `voiceScriptText` to the active language's
  /// default script.
  void setPersona(CallerPersona persona) {
    if (!_canEditConfiguration) {
      return;
    }
    if ((persona.isEasterEgg || CallerPersona.isEasterEggId(persona.id)) &&
        !_easterEggEnabled) {
      return;
    }
    if (_session.persona == persona) {
      if (!_hasSelectedCaller && persona.id != CallerPersona.noContactId) {
        _hasSelectedCaller = true;
        notifyListeners();
        _persistPreferences();
      }
      return;
    }
    final presetScript = persona.presetScriptFor(_session.languageCode);
    String? nextScript;
    if (presetScript != null && presetScript.isNotEmpty) {
      nextScript = presetScript;
    } else if (_matchesPresetScript(
        _session.persona, _session.voiceScriptText)) {
      nextScript = CallSession.defaultScriptForLanguage(_session.languageCode);
    }
    _session = _session.copyWith(
      persona: persona,
      voiceScriptText: nextScript,
    );
    _hasSelectedCaller = persona.id != CallerPersona.noContactId;
    _voiceAvailable = null;
    notifyListeners();
    _persistPreferences();
    unawaited(refreshAudioReadiness());
  }

  Future<T> _enqueuePersonaMutation<T>(Future<T> Function() action) {
    final previous = _personaMutationTail;
    final completer = Completer<void>();
    _personaMutationTail = completer.future;
    return previous.then((_) async {
      try {
        return await action();
      } finally {
        if (!completer.isCompleted) {
          completer.complete();
        }
      }
    });
  }

  /// Creates or updates a user custom caller persona.
  ///
  /// Returns `false` if configuration is locked, the name is blank, the ID is
  /// invalid or collides with a built-in/Easter Egg preset, storage fails, or
  /// adding a new caller would exceed [CallerPersonaStore.maxCustomCallers].
  /// Selects the saved persona when newly created (if the user did not switch
  /// personas mid-save) or when still selected after the async save completes.
  Future<bool> saveCustomPersona(CallerPersona persona) {
    if (_isDisposed || !_canEditConfiguration) {
      return Future<bool>.value(false);
    }
    final sanitizedName = CallerPersonaStore.sanitizeSingleLine(
      persona.name,
      CallerPersonaStore.maxNameLength,
    );
    if (sanitizedName.isEmpty) {
      return Future<bool>.value(false);
    }

    final rawId = persona.id.trim();
    if (rawId.isNotEmpty &&
        (CallerPersona.isProtectedId(rawId) ||
            !CallerPersona.isValidCustomId(rawId))) {
      return Future<bool>.value(false);
    }

    _preferencesRevision++;
    return _enqueuePersonaMutation<bool>(() async {
      if (_isDisposed || !_canEditConfiguration) return false;

      final store = _personaStore;
      final selectedIdBefore = _session.persona.id;
      _preferencesRevision++;

      late final CallerPersona savedPersona;
      late final bool isNewlyCreated;

      if (store != null) {
        final CallerPersonaUpsertResult result;
        try {
          result = await store.upsertDetailed(persona);
        } catch (error) {
          debugPrint('[CallProvider] Failed to save custom caller: $error');
          return false;
        }
        if (_isDisposed) return false;

        final nextList = List<CallerPersona>.unmodifiable(result.personas);
        final listChanged = !_samePersonaList(_customPersonas, nextList);
        // Always sync in-memory custom personas with the store result so disk
        // and memory never desync even if a call started while writing.
        _customPersonas = nextList;

        if (!result.didSave) {
          if (listChanged) notifyListeners();
          return false;
        }
        savedPersona = result.saved!;
        isNewlyCreated = result.created;
      } else {
        final existingIndex = rawId.isEmpty
            ? -1
            : _customPersonas.indexWhere((p) => p.id == rawId);
        isNewlyCreated = existingIndex < 0;
        if (isNewlyCreated &&
            _customPersonas.length >= CallerPersonaStore.maxCustomCallers) {
          return false;
        }
        final existingIds = _customPersonas.map((p) => p.id).toSet();
        final resolvedId =
            rawId.isEmpty ? _generateCustomPersonaId(existingIds) : rawId;
        final sanitized = CallerPersonaStore.sanitizeCustomPersona(
          persona,
          resolvedId: resolvedId,
        );
        if (sanitized == null) return false;
        savedPersona = sanitized;
        final next = List<CallerPersona>.of(_customPersonas);
        if (existingIndex >= 0) {
          next[existingIndex] = savedPersona;
        } else {
          next.add(savedPersona);
        }
        _customPersonas = List<CallerPersona>.unmodifiable(next);
      }

      // Re-check lifecycle & current selection AFTER await so we never
      // clobber an active simulation or a persona the user switched to.
      if (_canEditConfiguration) {
        final isStillSelected = _session.persona.id == savedPersona.id;
        final shouldAutoSelectNew =
            isNewlyCreated && _session.persona.id == selectedIdBefore;
        if (shouldAutoSelectNew || isStillSelected) {
          final presetScript =
              savedPersona.presetScriptFor(_session.languageCode);
          String? nextScript;
          if (presetScript != null && presetScript.isNotEmpty) {
            nextScript = presetScript;
          } else if (shouldAutoSelectNew &&
              _matchesPresetScript(
                  _session.persona, _session.voiceScriptText)) {
            nextScript =
                CallSession.defaultScriptForLanguage(_session.languageCode);
          }
          _session = _session.copyWith(
            persona: savedPersona,
            voiceScriptText: nextScript,
          );
          _hasSelectedCaller = true;
          _voiceAvailable = null;
          _persistPreferences();
          unawaited(refreshAudioReadiness());
        }
      }

      notifyListeners();
      return true;
    });
  }

  /// Deletes a user custom caller by [id].
  ///
  /// Refuses invalid, built-in, and Easter Egg IDs. If the deleted caller was
  /// selected (and configuration is still editable), safely falls back to
  /// [CallerPersona.defaultPersona] and persists.
  Future<bool> deleteCustomPersona(String id) {
    if (_isDisposed || !_canEditConfiguration) {
      return Future<bool>.value(false);
    }
    final trimmedId = id.trim();
    if (trimmedId.isEmpty ||
        CallerPersona.isProtectedId(trimmedId) ||
        !CallerPersona.isValidCustomId(trimmedId)) {
      return Future<bool>.value(false);
    }

    _preferencesRevision++;
    return _enqueuePersonaMutation<bool>(() async {
      if (_isDisposed || !_canEditConfiguration) return false;

      final store = _personaStore;
      final hadLocally = _customPersonas.any((p) => p.id == trimmedId);
      _preferencesRevision++;

      if (store != null) {
        final CallerPersonaDeleteResult result;
        try {
          result = await store.deleteDetailed(trimmedId);
        } catch (error) {
          debugPrint('[CallProvider] Failed to delete custom caller: $error');
          return false;
        }
        if (_isDisposed) return false;

        final nextList = List<CallerPersona>.unmodifiable(result.personas);
        final listChanged = !_samePersonaList(_customPersonas, nextList);
        _customPersonas = nextList;

        if (!result.deleted && !hadLocally) {
          if (listChanged) notifyListeners();
          return false;
        }
      } else {
        if (!hadLocally) return false;
        _customPersonas = List<CallerPersona>.unmodifiable(
          _customPersonas.where((p) => p.id != trimmedId),
        );
      }

      if (_canEditConfiguration && _session.persona.id == trimmedId) {
        final shouldResetScript =
            _matchesPresetScript(_session.persona, _session.voiceScriptText);
        _session = _session.copyWith(
          persona: CallerPersona.defaultPersona,
          voiceScriptText: shouldResetScript
              ? CallSession.defaultScriptForLanguage(_session.languageCode)
              : null,
        );
        _hasSelectedCaller = false;
        _voiceAvailable = null;
        _persistPreferences();
        unawaited(refreshAudioReadiness());
      }

      notifyListeners();
      return true;
    });
  }

  /// Select the simulated call screen skin (`ghostbuster`, `android`, `ios`).
  void setCallSkin(String skinId) {
    if (!_canEditConfiguration ||
        !CallScreenSkin.isValid(skinId) ||
        _session.callSkinId == skinId) {
      return;
    }
    _session = _session.copyWith(callSkinId: skinId);
    notifyListeners();
    _persistPreferences();
  }

  /// Unlocks and enables the Hacktoberfest Cebu 2026 Easter Egg pack.
  ///
  /// Returns `true` when newly unlocked, or `false` if already unlocked or
  /// configuration is locked during an active simulation.
  bool unlockEasterEgg() {
    if (_isDisposed || !_canEditConfiguration) return false;
    if (_easterEggUnlocked) {
      if (!_easterEggEnabled) {
        _easterEggEnabled = true;
        notifyListeners();
        _persistPreferences();
      }
      return false;
    }
    _easterEggUnlocked = true;
    _easterEggEnabled = true;
    notifyListeners();
    _persistPreferences();
    return true;
  }

  /// Enables or disables the unlocked Easter Egg callers in the caller picker.
  ///
  /// Ignored if configuration is locked or if attempting to enable before the
  /// pack has been unlocked. If disabling while an Easter Egg caller is
  /// selected, falls back to [CallerPersona.defaultPersona] and resets
  /// `voiceScriptText` to the default script if it still matches the Easter Egg
  /// persona's preset script.
  void setEasterEggEnabled(bool enabled) {
    if (!_canEditConfiguration || _easterEggEnabled == enabled) return;
    if (enabled && !_easterEggUnlocked) return;
    _easterEggEnabled = enabled;
    if (!enabled && _session.persona.isEasterEgg) {
      final shouldResetScript =
          _matchesPresetScript(_session.persona, _session.voiceScriptText);
      _session = _session.copyWith(
        persona: CallerPersona.defaultPersona,
        voiceScriptText: shouldResetScript
            ? CallSession.defaultScriptForLanguage(_session.languageCode)
            : null,
      );
      _hasSelectedCaller = false;
      _voiceAvailable = null;
      unawaited(refreshAudioReadiness());
    }
    notifyListeners();
    _persistPreferences();
  }

  static bool _matchesPresetScript(CallerPersona persona, String script) {
    final candidates = [
      persona.presetScriptEn?.trim(),
      persona.presetScriptTl?.trim(),
      persona.presetScriptCeb?.trim(),
    ];
    return candidates.any((c) => c != null && c.isNotEmpty && c == script);
  }

  /// Plays a live DTMF keypad tone during an active simulated call.
  ///
  /// Safely ignored outside [CallLifecycleState.active].
  void playDtmfDigit(String digit) {
    if (_isDisposed || _session.state != CallLifecycleState.active) return;
    _runAudio('playDtmfTone', () => _audioService.playDtmfTone(digit));
  }

  static bool _samePersonaList(
    List<CallerPersona> a,
    List<CallerPersona> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static String _generateCustomPersonaId(Set<String> existingIds) {
    final base =
        '${CallerPersona.customIdPrefix}${DateTime.now().millisecondsSinceEpoch}';
    if (!existingIds.contains(base)) return base;
    var suffix = 1;
    while (existingIds.contains('${base}_$suffix')) {
      suffix++;
    }
    return '${base}_$suffix';
  }

  /// Selects a user-recorded voice scenario to play during the next call.
  ///
  /// Ignored mid-simulation. Passing an empty/blank path clears the selection
  /// and falls back to the persona's bundled asset.
  void selectRecordedVoice({
    required String scenarioId,
    required String filePath,
    String? scenarioName,
  }) {
    if (!_canEditConfiguration) return;
    if (filePath.isEmpty) {
      clearRecordedVoice();
      return;
    }
    final trimmedName = scenarioName?.trim();
    final normalizedName =
        (trimmedName == null || trimmedName.isEmpty) ? null : trimmedName;
    final idOrPathChanged = _session.selectedVoiceScenarioId != scenarioId ||
        _session.selectedVoiceFilePath != filePath;
    if (!idOrPathChanged &&
        _session.selectedVoiceScenarioName == normalizedName) {
      return;
    }
    _preferencesRevision++;
    _session = _session.copyWith(
      selectedVoiceScenarioId: scenarioId,
      selectedVoiceFilePath: filePath,
      selectedVoiceScenarioName: normalizedName,
      clearSelectedVoiceScenarioName: normalizedName == null,
    );
    if (idOrPathChanged) {
      _voiceAvailable = null;
    }
    notifyListeners();
    if (idOrPathChanged) {
      unawaited(refreshAudioReadiness());
    }
  }

  /// Updates the display name of the currently selected recorded voice
  /// scenario when [scenarioId] matches the active selection.
  void updateRecordedVoiceName(String scenarioId, String name) {
    if (!_canEditConfiguration) return;
    if (_session.selectedVoiceScenarioId != scenarioId) return;
    final trimmed = name.trim();
    if (trimmed.isEmpty || _session.selectedVoiceScenarioName == trimmed) {
      return;
    }
    _session = _session.copyWith(selectedVoiceScenarioName: trimmed);
    notifyListeners();
  }

  /// Clears any selected recording, reverting to the persona's bundled asset.
  void clearRecordedVoice() {
    if (!_canEditConfiguration) return;
    if (_session.selectedVoiceScenarioId == null &&
        _session.selectedVoiceFilePath == null &&
        _session.selectedVoiceScenarioName == null) {
      return;
    }
    _preferencesRevision++;
    _session = _session.copyWith(clearSelectedVoice: true);
    _voiceAvailable = null;
    notifyListeners();
    unawaited(refreshAudioReadiness());
  }

  /// Runs one fire-and-forget audio operation and contains its failure.
  ///
  /// Audio is best-effort: a missing asset or player error (synchronous or
  /// asynchronous) is logged and never escapes into timers or the UI. The
  /// visual simulation continues and decline/hang-up/reset still clean up.
  void _runAudio(String operation, Future<void> Function() action) {
    unawaited(
      Future<void>.sync(action).catchError((Object error) {
        debugPrint('[CallProvider] Audio "$operation" failed: $error');
      }),
    );
  }

  /// Validates whether a delay in seconds falls within the allowed range [10, 180].
  bool validateDelay(int seconds) =>
      seconds >= minCountdownDelay && seconds <= maxCountdownDelay;

  /// Select countdown delay in seconds.
  void setDelaySeconds(int seconds) {
    if (!_canEditConfiguration || !validateDelay(seconds)) return;
    _session = _session.copyWith(
      state: CallLifecycleState.configuration,
      countdownSeconds: seconds,
      remainingCountdown: seconds,
    );
    notifyListeners();
    _persistPreferences();
  }

  /// Configure automatic ringing timeout in seconds (`0` = Never, or `15..120`).
  void setRingingTimeoutSeconds(int seconds) {
    if (!_canEditConfiguration ||
        !CallSession.isValidRingingTimeout(seconds) ||
        _session.ringingTimeoutSeconds == seconds) {
      return;
    }
    _session = _session.copyWith(ringingTimeoutSeconds: seconds);
    notifyListeners();
    _persistPreferences();
  }

  /// Configure whether active calls automatically end when voice audio finishes.
  void setAutoEndOnVoiceComplete(bool enabled) {
    if (!_canEditConfiguration || _session.autoEndOnVoiceComplete == enabled) {
      return;
    }
    _session = _session.copyWith(autoEndOnVoiceComplete: enabled);
    notifyListeners();
    _persistPreferences();
  }

  /// Enter pitch-black Stealth Blackout Mode (allowed in setup or countdown).
  void enterStealthBlackout() {
    if (_session.state != CallLifecycleState.configuration &&
        _session.state != CallLifecycleState.countdown) {
      return;
    }
    if (_isStealthBlackout) return;
    _isStealthBlackout = true;
    notifyListeners();
  }

  /// Exit Stealth Blackout Mode and update keep-screen-on state.
  void exitStealthBlackout() {
    if (!_isStealthBlackout) return;
    _isStealthBlackout = false;
    notifyListeners();
  }

  /// Store situation context for the next simulated call.
  void setSituationText(String text) {
    if (!_canEditConfiguration || _session.situationText == text) return;
    _preferencesRevision++;
    _session = _session.copyWith(
      state: CallLifecycleState.configuration,
      situationText: text,
    );
    notifyListeners();
  }

  /// Store the editable voice script for the next simulated call.
  void setVoiceScriptText(String text) {
    if (!_canEditConfiguration || _session.voiceScriptText == text) return;
    _preferencesRevision++;
    _session = _session.copyWith(
      state: CallLifecycleState.configuration,
      voiceScriptText: text,
    );
    notifyListeners();
  }

  /// Whether the session is in a state where configuration can be modified.
  bool get canEditConfiguration => _canEditConfiguration;

  bool get _canEditConfiguration =>
      _session.state == CallLifecycleState.configuration ||
      _session.state == CallLifecycleState.ended;

  /// Arm and start the stealth countdown timer.
  ///
  /// Rejects duplicate triggers if countdown or call is already active.
  /// Validates delay against [minCountdownDelay] and [maxCountdownDelay].
  bool startCountdown({
    int? delaySeconds,
    CallerPersona? persona,
    VoidCallback? onTriggered,
  }) {
    if (!_canEditConfiguration) {
      debugPrint(
          '[CallProvider] Duplicate countdown trigger rejected: state is ${_session.state}');
      return false;
    }

    final delay = delaySeconds ?? _session.countdownSeconds;
    if (!validateDelay(delay)) {
      debugPrint(
          '[CallProvider] Rejected invalid countdown delay: $delay (must be $minCountdownDelay-$maxCountdownDelay s)');
      return false;
    }

    final generation = ++_operationGeneration;
    _preferencesRevision++;
    _countdownTimer?.cancel();
    _countdownTimer = null;

    _session = _session.copyWith(
      state: CallLifecycleState.countdown,
      persona: persona ?? _session.persona,
      countdownSeconds: delay,
      remainingCountdown: delay,
    );
    notifyListeners();

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (generation != _operationGeneration) {
        timer.cancel();
        return;
      }

      if (_session.remainingCountdown <= 1) {
        timer.cancel();
        _countdownTimer = null;
        if (generation != _operationGeneration) return;

        _enterRinging(generation: generation, onTriggered: onTriggered);
      } else {
        _session = _session.copyWith(
          remainingCountdown: _session.remainingCountdown - 1,
        );
        notifyListeners();
      }
    });

    return true;
  }

  /// Cancel active countdown and return to configuration state.
  void cancelCountdown() {
    if (_session.state != CallLifecycleState.countdown) return;
    _operationGeneration++;
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _cancelRingingTimeoutTimer();
    _vibrationController.stop();

    _session = _session.copyWith(
      state: CallLifecycleState.configuration,
      remainingCountdown: _session.countdownSeconds,
    );
    notifyListeners();
  }

  /// Immediately transitions to ringing state (useful for instant triggers or preview flows).
  void triggerRinging() {
    if (_session.state != CallLifecycleState.configuration &&
        _session.state != CallLifecycleState.countdown) {
      return;
    }
    final generation = ++_operationGeneration;
    _preferencesRevision++;
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _enterRinging(generation: generation);
  }

  void _enterRinging({required int generation, VoidCallback? onTriggered}) {
    _isStealthBlackout = false;
    _session = _session.copyWith(
      state: CallLifecycleState.ringing,
      remainingCountdown: 0,
    );
    _startRingtone();
    _vibrationController.startRingingVibration();
    _startRingingTimeoutTimer(generation);
    notifyListeners();
    onTriggered?.call();
  }

  void _startRingtone() {
    final asset = ringtoneAsset;
    _runAudio(
        'playRingtone', () => _audioService.playRingtone(assetPath: asset));
  }

  void _startRingingTimeoutTimer(int generation) {
    _cancelRingingTimeoutTimer();
    final timeoutSeconds = _session.ringingTimeoutSeconds;
    if (timeoutSeconds <= 0) return;
    _ringingTimeoutTimer = Timer(Duration(seconds: timeoutSeconds), () {
      _ringingTimeoutTimer = null;
      if (_isDisposed || generation != _operationGeneration) return;
      handleRingingTimeout();
    });
  }

  void _cancelRingingTimeoutTimer() {
    _ringingTimeoutTimer?.cancel();
    _ringingTimeoutTimer = null;
  }

  void _handleVoiceComplete() {
    if (_isDisposed) return;
    if (_session.state == CallLifecycleState.active &&
        _session.autoEndOnVoiceComplete) {
      endCall();
    }
  }

  void _resetVoiceAudioControls() {
    if (_session.isSpeakerOn) {
      _runAudio(
        'setSpeakerEnabled',
        () => _audioService.setSpeakerEnabled(false),
      );
    }
    if (_session.isMuted) {
      _runAudio(
        'setVoiceMuted',
        () => _audioService.setVoiceMuted(false),
      );
    }
  }

  /// Answer incoming call, transition to active state, and start elapsed timer.
  ///
  /// When a voice source is present, invokes [playVoiceFile] or [playPeerAudio]
  /// directly (which stops the ringtone sequentially before starting voice);
  /// otherwise calls [stopAll] to silence the ringtone.
  void answerCall() {
    if (_session.state != CallLifecycleState.ringing) return;
    final generation = ++_operationGeneration;
    _cancelRingingTimeoutTimer();
    _vibrationController.stop();
    _isStealthBlackout = false;

    final recordedPath = _session.selectedVoiceFilePath;
    final hasRecordedVoice = recordedPath != null && recordedPath.isNotEmpty;
    final audioTrack = _session.persona.audioTrackAsset;
    final hasAssetVoice =
        !hasRecordedVoice && audioTrack != null && audioTrack.isNotEmpty;
    final hasVoiceSource = hasRecordedVoice || hasAssetVoice;

    if (_session.isSpeakerOn || _session.isMuted) {
      _resetVoiceAudioControls();
    }
    if (!hasVoiceSource) {
      _runAudio('stopAll', _audioService.stopAll);
    }

    _session = _session.copyWith(
      state: CallLifecycleState.active,
      activeDurationSeconds: 0,
      isMuted: false,
      isSpeakerOn: false,
    );
    notifyListeners();

    _elapsedTimer?.cancel();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (generation != _operationGeneration) {
        timer.cancel();
        return;
      }
      _session = _session.copyWith(
        activeDurationSeconds: _session.activeDurationSeconds + 1,
      );
      notifyListeners();
    });

    if (hasRecordedVoice) {
      // A user recording takes precedence over the persona's bundled asset.
      _runAudio(
          'playVoiceFile', () => _audioService.playVoiceFile(recordedPath));
    } else if (hasAssetVoice) {
      _runAudio('playPeerAudio', () => _audioService.playPeerAudio(audioTrack));
    }
  }

  /// Decline incoming call, halt ringtone, and transition to ended state.
  void declineCall() {
    if (_session.state != CallLifecycleState.ringing) return;
    _operationGeneration++;
    _cancelRingingTimeoutTimer();
    _vibrationController.stop();
    _isStealthBlackout = false;
    _runAudio('stopAll', _audioService.stopAll);
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _elapsedTimer?.cancel();
    _elapsedTimer = null;

    _session = _session.copyWith(
      state: CallLifecycleState.ended,
    );
    notifyListeners();
  }

  /// Handles incoming ringing timeout.
  void handleRingingTimeout() {
    if (_session.state != CallLifecycleState.ringing) return;
    declineCall();
  }

  /// Terminate active call and transition to ended state.
  void endCall() {
    if (_session.state != CallLifecycleState.active) return;
    _operationGeneration++;
    _cancelRingingTimeoutTimer();
    _vibrationController.stop();
    _isStealthBlackout = false;
    _resetVoiceAudioControls();
    _runAudio('stopAll', _audioService.stopAll);
    _elapsedTimer?.cancel();
    _elapsedTimer = null;

    _session = _session.copyWith(
      state: CallLifecycleState.ended,
      isMuted: false,
      isSpeakerOn: false,
    );
    notifyListeners();
  }

  /// Return from ended state back to configuration state.
  ///
  /// Ignored in any other state: leaving countdown/ringing/active this way would
  /// skip timer and audio cleanup (use [cancelCountdown], [declineCall],
  /// [endCall] or [reset] instead).
  void returnToSetup() {
    if (_session.state != CallLifecycleState.ended) return;
    // Media was already stopped on decline/hang-up; repeat it idempotently so
    // configuration is always silent even if that earlier stop failed.
    _runAudio('stopAll', _audioService.stopAll);
    _session = _session.copyWith(
      state: CallLifecycleState.configuration,
      activeDurationSeconds: 0,
      remainingCountdown: _session.countdownSeconds,
    );
    notifyListeners();
  }

  /// Toggle in-call microphone mute state.
  void toggleMute() {
    if (_session.state != CallLifecycleState.active) return;
    final nextMuted = !_session.isMuted;
    _session = _session.copyWith(isMuted: nextMuted);
    _runAudio('setVoiceMuted', () => _audioService.setVoiceMuted(nextMuted));
    notifyListeners();
  }

  /// Toggle in-call speakerphone state.
  void toggleSpeaker() {
    if (_session.state != CallLifecycleState.active) return;
    final nextSpeaker = !_session.isSpeakerOn;
    _session = _session.copyWith(isSpeakerOn: nextSpeaker);
    _runAudio(
      'setSpeakerEnabled',
      () => _audioService.setSpeakerEnabled(nextSpeaker),
    );
    notifyListeners();
  }

  /// Reset all active timers, stop all audio, and restore initial configuration.
  ///
  /// Safe to invoke repeatedly or during error recovery.
  void reset() {
    _operationGeneration++;
    _preferencesRevision++;
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
    _cancelRingingTimeoutTimer();
    _vibrationController.stop();
    _isStealthBlackout = false;
    _resetVoiceAudioControls();
    _runAudio('stopAll', _audioService.stopAll);

    _session = const CallSession();
    _hasSelectedCaller = false;
    notifyListeners();
  }

  /// Handles foreground/background app lifecycle changes.
  ///
  /// Foreground-first MVP policy:
  /// - Suspended/paused/hidden while in countdown: cancels countdown safely.
  /// - Suspended/paused/hidden while in ringing or active call: stops audio and
  ///   returns to configuration, keeping the user's setup (caller, delay,
  ///   script, ringtone, language).
  void handleAppLifecycle(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.paused ||
        lifecycle == AppLifecycleState.detached ||
        lifecycle == AppLifecycleState.hidden) {
      if (_session.state == CallLifecycleState.countdown) {
        cancelCountdown();
      } else if (_session.state == CallLifecycleState.ringing ||
          _session.state == CallLifecycleState.active) {
        _abortToConfiguration();
      }
    } else if (lifecycle == AppLifecycleState.resumed) {
      if (_session.state == CallLifecycleState.active &&
          !_session.isSpeakerOn &&
          _proximityMonitoringEnabled) {
        _runPlatform(
          'setProximityMonitoringEnabled(true)',
          () => _proximitySensor.setMonitoringEnabled(true),
        );
      }
    }
  }

  /// Stops every timer and player and returns to configuration without
  /// discarding the user's configuration (unlike [reset]).
  void _abortToConfiguration() {
    _operationGeneration++;
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
    _cancelRingingTimeoutTimer();
    _vibrationController.stop();
    _isStealthBlackout = false;
    _resetVoiceAudioControls();
    _runAudio('stopAll', _audioService.stopAll);
    _session = _session.copyWith(
      state: CallLifecycleState.configuration,
      remainingCountdown: _session.countdownSeconds,
      activeDurationSeconds: 0,
      isMuted: false,
      isSpeakerOn: false,
    );
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_isDisposed) {
      _syncScreenWake();
      _syncProximityMonitoring();
      super.notifyListeners();
    }
  }

  /// Holds the screen on during Stealth Blackout or countdown/ringing/active.
  void _syncScreenWake() {
    final shouldKeepOn = _isStealthBlackout ||
        _session.state == CallLifecycleState.countdown ||
        _session.state == CallLifecycleState.ringing ||
        _session.state == CallLifecycleState.active;
    if (shouldKeepOn == _screenKeptOn) return;
    _screenKeptOn = shouldKeepOn;
    _runPlatform(
      'setKeepScreenOn($shouldKeepOn)',
      () => _screenWake.setKeepScreenOn(shouldKeepOn),
    );
  }

  void _handleProximityChanged(bool near) {
    if (_isDisposed || !_proximityMonitoringEnabled) return;
    if (_isProximityNear == near) return;
    _isProximityNear = near;
    notifyListeners();
  }

  /// Enables proximity monitoring only while an active call is on earpiece.
  void _syncProximityMonitoring() {
    final shouldMonitor =
        _session.state == CallLifecycleState.active && !_session.isSpeakerOn;
    if (!shouldMonitor && _isProximityNear) {
      _isProximityNear = false;
    }
    if (shouldMonitor == _proximityMonitoringEnabled) return;
    _proximityMonitoringEnabled = shouldMonitor;
    _runPlatform(
      'setProximityMonitoringEnabled($shouldMonitor)',
      () => _proximitySensor.setMonitoringEnabled(shouldMonitor),
    );
  }

  static bool _loggedPlatformFailure = false;

  void _runPlatform(String operation, Future<void> Function() action) {
    unawaited(
      Future<void>.sync(action).catchError((Object error) {
        if (_loggedPlatformFailure) return;
        _loggedPlatformFailure = true;
        debugPrint(
            '[CallProvider] Platform "$operation" unavailable (best-effort): $error');
      }),
    );
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _operationGeneration++;
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
    _cancelRingingTimeoutTimer();
    final voiceSub = _voiceCompleteSub;
    _voiceCompleteSub = null;
    if (voiceSub != null) {
      unawaited(voiceSub.cancel());
    }
    final proximitySub = _proximitySub;
    _proximitySub = null;
    if (proximitySub != null) {
      unawaited(proximitySub.cancel());
    }
    _isProximityNear = false;
    if (_proximityMonitoringEnabled) {
      _proximityMonitoringEnabled = false;
      _runPlatform(
        'setProximityMonitoringEnabled(false)',
        () => _proximitySensor.setMonitoringEnabled(false),
      );
    }
    try {
      _proximitySensor.dispose();
    } catch (error) {
      debugPrint('[CallProvider] Proximity dispose error: $error');
    }
    _vibrationController.dispose();
    _isStealthBlackout = false;
    _runAudio('stopAll', _audioService.stopAll);
    if (_screenKeptOn) {
      _screenKeptOn = false;
      _runPlatform(
          'setKeepScreenOn(false)', () => _screenWake.setKeepScreenOn(false));
    }
    super.dispose();
  }
}
