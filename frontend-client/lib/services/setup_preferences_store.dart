import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/call_state.dart';

/// Abstract key/value backend for setup preferences.
///
/// Injectable so unit tests can supply an in-memory map instead of real
/// `shared_preferences` platform channels.
abstract class SetupPreferencesBackend {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

/// Default backend backed by `shared_preferences`.
class SharedPreferencesSetupBackend implements SetupPreferencesBackend {
  @override
  Future<String?> read(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  @override
  Future<void> write(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }
}

/// Persisted snapshot of user setup choices from the configuration screen.
///
/// Covers caller persona, ringtone, countdown delay, simulated voice script
/// language, and optional app locale override (`null` follows the device
/// locale).
@immutable
class SetupPreferences {
  static const String defaultPersonaId = CallerPersona.noContactId;
  static const String defaultRingtoneId = RingtoneOption.defaultId;
  static const int defaultDelaySeconds = 10;
  static const int minDelaySeconds = 10;
  static const int maxDelaySeconds = 180;
  static const String defaultScriptLanguage = 'en';
  static const Set<String> supportedLanguageCodes = {'en', 'tl', 'ceb'};
  static const int defaultRingingTimeoutSeconds =
      CallSession.defaultRingingTimeoutSeconds;
  static const int minRingingTimeoutSeconds =
      CallSession.minRingingTimeoutSeconds;
  static const int maxRingingTimeoutSeconds =
      CallSession.maxRingingTimeoutSeconds;
  static const bool defaultAutoEndOnVoiceComplete = false;
  static const String defaultCallSkinId = CallScreenSkin.defaultId;
  static const bool defaultEasterEggUnlocked = false;
  static const bool defaultEasterEggEnabled = false;

  final String personaId;
  final String ringtoneId;
  final int delaySeconds;
  final String scriptLanguage;

  /// App locale override (`'en'`, `'tl'`, `'ceb'`), or `null` for device
  /// default.
  final String? localeOverride;

  /// Seconds before unanswered ringing times out (`0` = Never, or `15..120`).
  final int ringingTimeoutSeconds;

  /// Whether active calls automatically hang up when voice playback completes.
  final bool autoEndOnVoiceComplete;

  /// Selected call screen skin (`ghostbuster`, `android`, `ios`).
  final String callSkinId;

  /// Whether the Hacktoberfest Cebu 2026 Easter Egg pack has been unlocked.
  final bool easterEggUnlocked;

  /// Whether unlocked Easter Egg callers are currently enabled in the picker.
  final bool easterEggEnabled;

  const SetupPreferences({
    this.personaId = defaultPersonaId,
    this.ringtoneId = defaultRingtoneId,
    this.delaySeconds = defaultDelaySeconds,
    this.scriptLanguage = defaultScriptLanguage,
    this.localeOverride,
    this.ringingTimeoutSeconds = defaultRingingTimeoutSeconds,
    this.autoEndOnVoiceComplete = defaultAutoEndOnVoiceComplete,
    this.callSkinId = defaultCallSkinId,
    this.easterEggUnlocked = defaultEasterEggUnlocked,
    this.easterEggEnabled = defaultEasterEggEnabled,
  });

  static const SetupPreferences defaults = SetupPreferences();

  /// Whether [id] is the empty state, a legacy built-in, an Easter Egg preset,
  /// or a well-formed `custom_*` caller ID. Legacy IDs are accepted for
  /// migration compatibility but are not treated as selected callers.
  static bool isValidPersonaId(String? id) {
    if (id == null) return false;
    return id == CallerPersona.noContactId ||
        CallerPersona.isBuiltInId(id) ||
        CallerPersona.isEasterEggId(id) ||
        CallerPersona.isValidCustomId(id);
  }

  /// Resolves [id] to a known built-in, Easter Egg, or user-created caller,
  /// falling back to [CallerPersona.defaultPersona].
  static CallerPersona personaForId(
    String? id, {
    Iterable<CallerPersona> customPersonas = const [],
  }) {
    if (id == CallerPersona.noContactId) return CallerPersona.defaultPersona;
    if (id != null) {
      for (final persona in CallerPersona.defaultPersonas) {
        if (persona.id == id) return persona;
      }
      for (final persona in CallerPersona.easterEggPersonas) {
        if (persona.id == id) return persona;
      }
      for (final persona in customPersonas) {
        if (persona.id == id) return persona;
      }
    }
    return CallerPersona.defaultPersona;
  }

  /// Whether [id] is a registered ringtone option.
  static bool isValidRingtoneId(String? id) =>
      id != null && RingtoneOption.assetPaths.containsKey(id);

  /// Whether [seconds] falls within `[minDelaySeconds, maxDelaySeconds]`.
  static bool isValidDelaySeconds(int? seconds) =>
      seconds != null &&
      seconds >= minDelaySeconds &&
      seconds <= maxDelaySeconds;

  /// Whether [code] is one of the supported language codes (`en`, `tl`, `ceb`).
  static bool isValidLanguageCode(String? code) =>
      code != null && supportedLanguageCodes.contains(code);

  /// Whether [seconds] is `0` (Never) or falls within `[15, 120]`.
  static bool isValidRingingTimeoutSeconds(int? seconds) =>
      CallSession.isValidRingingTimeout(seconds);

  /// Whether [id] is a registered call screen skin.
  static bool isValidCallSkinId(String? id) =>
      id != null && CallScreenSkin.isValid(id);

  /// Returns a copy with all fields validated against allowed bounds.
  SetupPreferences sanitized() => SetupPreferences(
        personaId: isValidPersonaId(personaId) ? personaId : defaultPersonaId,
        ringtoneId:
            isValidRingtoneId(ringtoneId) ? ringtoneId : defaultRingtoneId,
        delaySeconds: isValidDelaySeconds(delaySeconds)
            ? delaySeconds
            : defaultDelaySeconds,
        scriptLanguage: isValidLanguageCode(scriptLanguage)
            ? scriptLanguage
            : defaultScriptLanguage,
        localeOverride:
            isValidLanguageCode(localeOverride) ? localeOverride : null,
        ringingTimeoutSeconds:
            isValidRingingTimeoutSeconds(ringingTimeoutSeconds)
                ? ringingTimeoutSeconds
                : defaultRingingTimeoutSeconds,
        autoEndOnVoiceComplete: autoEndOnVoiceComplete,
        callSkinId:
            isValidCallSkinId(callSkinId) ? callSkinId : defaultCallSkinId,
        easterEggUnlocked: easterEggUnlocked,
        easterEggEnabled: easterEggUnlocked && easterEggEnabled,
      );

  SetupPreferences copyWith({
    String? personaId,
    String? ringtoneId,
    int? delaySeconds,
    String? scriptLanguage,
    String? localeOverride,
    bool clearLocaleOverride = false,
    int? ringingTimeoutSeconds,
    bool? autoEndOnVoiceComplete,
    String? callSkinId,
    bool? easterEggUnlocked,
    bool? easterEggEnabled,
  }) {
    return SetupPreferences(
      personaId: personaId ?? this.personaId,
      ringtoneId: ringtoneId ?? this.ringtoneId,
      delaySeconds: delaySeconds ?? this.delaySeconds,
      scriptLanguage: scriptLanguage ?? this.scriptLanguage,
      localeOverride:
          clearLocaleOverride ? null : (localeOverride ?? this.localeOverride),
      ringingTimeoutSeconds:
          ringingTimeoutSeconds ?? this.ringingTimeoutSeconds,
      autoEndOnVoiceComplete:
          autoEndOnVoiceComplete ?? this.autoEndOnVoiceComplete,
      callSkinId: callSkinId ?? this.callSkinId,
      easterEggUnlocked: easterEggUnlocked ?? this.easterEggUnlocked,
      easterEggEnabled: easterEggEnabled ?? this.easterEggEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'persona_id': personaId,
        'ringtone_id': ringtoneId,
        'delay_seconds': delaySeconds,
        'script_language': scriptLanguage,
        'locale_override': localeOverride,
        'ringing_timeout_seconds': ringingTimeoutSeconds,
        'auto_end_on_voice_complete': autoEndOnVoiceComplete,
        'call_skin_id': callSkinId,
        'easter_egg_unlocked': easterEggUnlocked,
        'easter_egg_enabled': easterEggEnabled,
      };

  /// Parses [json], validating each field independently and falling back to
  /// defaults for missing, wrong-type, or out-of-bounds values.
  static SetupPreferences fromJson(Map<String, dynamic> json) {
    final rawPersona = json['persona_id'];
    final rawRingtone = json['ringtone_id'];
    final rawDelay = json['delay_seconds'];
    final rawScriptLanguage = json['script_language'];
    final rawLocaleOverride = json['locale_override'];
    final rawRingingTimeout = json['ringing_timeout_seconds'];
    final rawAutoEndOnVoiceComplete = json['auto_end_on_voice_complete'];
    final rawCallSkinId = json['call_skin_id'];
    final rawEasterEggUnlocked = json['easter_egg_unlocked'];
    final rawEasterEggEnabled = json['easter_egg_enabled'];

    final easterEggUnlocked = rawEasterEggUnlocked is bool
        ? rawEasterEggUnlocked
        : defaultEasterEggUnlocked;
    final easterEggEnabled = easterEggUnlocked &&
        (rawEasterEggEnabled is bool
            ? rawEasterEggEnabled
            : defaultEasterEggEnabled);

    return SetupPreferences(
      personaId: rawPersona is String && isValidPersonaId(rawPersona)
          ? rawPersona
          : defaultPersonaId,
      ringtoneId: rawRingtone is String && isValidRingtoneId(rawRingtone)
          ? rawRingtone
          : defaultRingtoneId,
      delaySeconds: rawDelay is int && isValidDelaySeconds(rawDelay)
          ? rawDelay
          : defaultDelaySeconds,
      scriptLanguage:
          rawScriptLanguage is String && isValidLanguageCode(rawScriptLanguage)
              ? rawScriptLanguage
              : defaultScriptLanguage,
      localeOverride:
          rawLocaleOverride is String && isValidLanguageCode(rawLocaleOverride)
              ? rawLocaleOverride
              : null,
      ringingTimeoutSeconds: rawRingingTimeout is int &&
              isValidRingingTimeoutSeconds(rawRingingTimeout)
          ? rawRingingTimeout
          : defaultRingingTimeoutSeconds,
      autoEndOnVoiceComplete: rawAutoEndOnVoiceComplete is bool
          ? rawAutoEndOnVoiceComplete
          : defaultAutoEndOnVoiceComplete,
      callSkinId: rawCallSkinId is String && isValidCallSkinId(rawCallSkinId)
          ? rawCallSkinId
          : defaultCallSkinId,
      easterEggUnlocked: easterEggUnlocked,
      easterEggEnabled: easterEggEnabled,
    );
  }

  String encode() => jsonEncode(toJson());

  /// Decodes a JSON string into validated [SetupPreferences].
  ///
  /// Any missing, blank, malformed, or non-object payload returns [defaults].
  static SetupPreferences decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return defaults;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return defaults;
      return fromJson(decoded);
    } catch (_) {
      return defaults;
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SetupPreferences &&
          other.personaId == personaId &&
          other.ringtoneId == ringtoneId &&
          other.delaySeconds == delaySeconds &&
          other.scriptLanguage == scriptLanguage &&
          other.localeOverride == localeOverride &&
          other.ringingTimeoutSeconds == ringingTimeoutSeconds &&
          other.autoEndOnVoiceComplete == autoEndOnVoiceComplete &&
          other.callSkinId == callSkinId &&
          other.easterEggUnlocked == easterEggUnlocked &&
          other.easterEggEnabled == easterEggEnabled;

  @override
  int get hashCode => Object.hash(
        personaId,
        ringtoneId,
        delaySeconds,
        scriptLanguage,
        localeOverride,
        ringingTimeoutSeconds,
        autoEndOnVoiceComplete,
        callSkinId,
        easterEggUnlocked,
        easterEggEnabled,
      );

  @override
  String toString() => 'SetupPreferences('
      'personaId: $personaId, '
      'ringtoneId: $ringtoneId, '
      'delaySeconds: $delaySeconds, '
      'scriptLanguage: $scriptLanguage, '
      'localeOverride: $localeOverride, '
      'ringingTimeoutSeconds: $ringingTimeoutSeconds, '
      'autoEndOnVoiceComplete: $autoEndOnVoiceComplete, '
      'callSkinId: $callSkinId, '
      'easterEggUnlocked: $easterEggUnlocked, '
      'easterEggEnabled: $easterEggEnabled)';
}

/// Persists setup configuration locally using [SetupPreferencesBackend].
///
/// Preferences are stored as a single JSON object under [storageKey]. All
/// operations are defensive: corruption, invalid values, or storage errors
/// degrade gracefully to [SetupPreferences.defaults] instead of throwing.
class SetupPreferencesStore {
  static const String storageKey = 'ghostbuster.setup_preferences.v1';

  final SetupPreferencesBackend _backend;

  SetupPreferencesStore({SetupPreferencesBackend? backend})
      : _backend = backend ?? SharedPreferencesSetupBackend();

  /// Loads and validates persisted setup preferences.
  ///
  /// Returns [SetupPreferences.defaults] if nothing has been saved yet, if
  /// stored data is corrupt, or if storage read fails.
  Future<SetupPreferences> load() async {
    try {
      final raw = await _backend.read(storageKey);
      return SetupPreferences.decode(raw);
    } catch (error) {
      debugPrint('[SetupPreferencesStore] Failed to load preferences: $error');
      return SetupPreferences.defaults;
    }
  }

  /// Saves validated [preferences] to storage. Never throws on storage errors.
  Future<void> save(SetupPreferences preferences) async {
    try {
      await _backend.write(storageKey, preferences.sanitized().encode());
    } catch (error) {
      debugPrint('[SetupPreferencesStore] Failed to save preferences: $error');
    }
  }
}
