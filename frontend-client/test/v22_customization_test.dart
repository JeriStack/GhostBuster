import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_client/l10n/app_localizations.dart';
import 'package:frontend_client/main.dart';
import 'package:frontend_client/models/call_state.dart';
import 'package:frontend_client/providers/call_provider.dart';
import 'package:frontend_client/screens/call_ended_screen.dart';
import 'package:frontend_client/screens/countdown_screen.dart';
import 'package:frontend_client/screens/stealth_trigger.dart';
import 'package:frontend_client/services/caller_persona_store.dart';
import 'package:frontend_client/services/device_services.dart';
import 'package:frontend_client/services/setup_preferences_store.dart';
import 'package:provider/provider.dart';

import 'helpers/audio_fakes.dart';
import 'helpers/real_fonts.dart';

class _InMemorySetupBackend implements SetupPreferencesBackend {
  final Map<String, String> values = {};
  bool throwOnRead = false;
  bool throwOnWrite = false;
  Completer<void>? readGate;

  @override
  Future<String?> read(String key) async {
    final gate = readGate;
    if (gate != null) {
      readGate = null;
      await gate.future;
    }
    if (throwOnRead) {
      throw StateError('simulated setup read failure');
    }
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    if (throwOnWrite) {
      throw StateError('simulated setup write failure');
    }
    values[key] = value;
  }
}

class _InMemoryCallerBackend implements CallerPersonaBackend {
  final Map<String, String> values = {};
  bool throwOnRead = false;
  bool throwOnWrite = false;
  Completer<void>? readGate;
  Completer<void>? writeGate;

  @override
  Future<String?> read(String key) async {
    final gate = readGate;
    if (gate != null) {
      readGate = null;
      await gate.future;
    }
    if (throwOnRead) {
      throw StateError('simulated caller read failure');
    }
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    final gate = writeGate;
    if (gate != null) {
      writeGate = null;
      await gate.future;
    }
    if (throwOnWrite) {
      throw StateError('simulated caller write failure');
    }
    values[key] = value;
  }
}

class _NoOpScreenWake implements ScreenWakeController {
  @override
  Future<void> setKeepScreenOn(bool keepOn) async {}
}

class _NoOpVibration implements RingVibrationController {
  @override
  void startRingingVibration() {}

  @override
  void stop() {}

  @override
  void dispose() {}
}

Future<bool> _allAssetsPresent(String _) async => true;

Widget _wrapScreen({
  required Widget child,
  CallProvider? provider,
  Locale locale = const Locale('en'),
}) {
  final app = MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      FallbackMaterialLocalizationsDelegate(),
      FallbackCupertinoLocalizationsDelegate(),
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: child,
  );
  if (provider == null) return app;
  return ChangeNotifierProvider<CallProvider>.value(
    value: provider,
    child: app,
  );
}

void main() {
  group('CallProvider v2.2 custom caller CRUD & hydration', () {
    late _InMemorySetupBackend setupBackend;
    late _InMemoryCallerBackend callerBackend;
    late SetupPreferencesStore prefsStore;
    late CallerPersonaStore personaStore;
    var tick = 1000;

    setUp(() {
      tick = 1000;
      setupBackend = _InMemorySetupBackend();
      callerBackend = _InMemoryCallerBackend();
      prefsStore = SetupPreferencesStore(backend: setupBackend);
      personaStore = CallerPersonaStore(
        backend: callerBackend,
        clock: () => DateTime.fromMillisecondsSinceEpoch(tick++),
      );
    });

    CallProvider createProvider({bool withStores = true}) => CallProvider(
          audioService: RecordingAudioService(),
          screenWake: _NoOpScreenWake(),
          assetProbe: _allAssetsPresent,
          vibrationController: _NoOpVibration(),
          preferencesStore: withStores ? prefsStore : null,
          personaStore: withStores ? personaStore : null,
        );

    test('creates, edits, persists, hydrates, and deletes custom callers',
        () async {
      final first = createProvider();

      // Reject blank names and protected IDs.
      expect(
        await first.saveCustomPersona(
          const CallerPersona(id: '', name: '   ', number: ''),
        ),
        isFalse,
      );
      expect(
        await first.saveCustomPersona(
          const CallerPersona(
            id: 'riley_morgan',
            name: 'Spoof Built-In',
            number: '+63 917 555 0100',
          ),
        ),
        isFalse,
      );
      expect(
        await first.saveCustomPersona(
          const CallerPersona(
            id: 'tita_marites',
            name: 'Spoof Easter Egg',
            number: '+63 917 555 0101',
          ),
        ),
        isFalse,
      );

      // Create a custom caller: newly created caller is auto-selected.
      final created = await first.saveCustomPersona(
        const CallerPersona(
          id: '',
          name: 'Ate Grace',
          number: '+63 917 555 0100',
          relationship: 'Family',
          avatarColorValue: 0xFF1F6E7A,
          isCustom: true,
        ),
      );
      expect(created, isTrue);
      expect(first.customPersonas, hasLength(1));
      final savedId = first.customPersonas.first.id;
      expect(savedId, startsWith(CallerPersona.customIdPrefix));
      expect(first.persona.id, savedId);
      expect(first.persona.name, 'Ate Grace');
      expect(first.availablePersonas.any((p) => p.id == savedId), isTrue);

      // Edit the selected custom caller: selection updates in place.
      final edited = await first.saveCustomPersona(
        first.persona.copyWith(
          name: 'Ate Grace (Home)',
          relationship: 'Sister',
        ),
      );
      expect(edited, isTrue);
      expect(first.customPersonas, hasLength(1));
      expect(first.persona.name, 'Ate Grace (Home)');
      expect(first.persona.relationship, 'Sister');

      await Future<void>.delayed(Duration.zero);
      first.dispose();

      // Hydrate into a brand-new provider: custom callers load BEFORE personaId
      // resolves so the saved custom persona restores cleanly.
      final restored = createProvider();
      await restored.loadPreferences();
      expect(restored.customPersonas, hasLength(1));
      expect(restored.persona.id, savedId);
      expect(restored.persona.name, 'Ate Grace (Home)');
      expect(restored.persona.relationship, 'Sister');

      // Protected built-in & Easter-Egg IDs cannot be deleted.
      expect(await restored.deleteCustomPersona('riley_morgan'), isFalse);
      expect(await restored.deleteCustomPersona('tita_marites'), isFalse);

      // Deleting the currently selected custom caller falls back to default
      // and persists the fallback.
      expect(await restored.deleteCustomPersona(savedId), isTrue);
      expect(restored.customPersonas, isEmpty);
      expect(restored.persona, CallerPersona.defaultPersona);

      await Future<void>.delayed(Duration.zero);
      restored.dispose();

      final afterDelete = createProvider();
      await afterDelete.loadPreferences();
      expect(afterDelete.customPersonas, isEmpty);
      expect(afterDelete.persona, CallerPersona.defaultPersona);
      afterDelete.dispose();
    });

    test('in-memory mode (null stores) works and enforces 20-caller cap',
        () async {
      final provider = createProvider(withStores: false);
      addTearDown(provider.dispose);

      for (var i = 0; i < CallerPersonaStore.maxCustomCallers; i++) {
        final ok = await provider.saveCustomPersona(
          CallerPersona(
            id: 'custom_cap_$i',
            name: 'Caller $i',
            number: '+63 917 555 01${i.toString().padLeft(2, '0')}',
            isCustom: true,
          ),
        );
        expect(ok, isTrue, reason: 'caller #$i should fit within cap');
      }

      expect(provider.customPersonas,
          hasLength(CallerPersonaStore.maxCustomCallers));

      // Adding a 21st caller is rejected.
      expect(
        await provider.saveCustomPersona(
          const CallerPersona(
            id: '',
            name: 'Overflow Caller',
            number: '',
            isCustom: true,
          ),
        ),
        isFalse,
      );

      // Editing an existing caller at cap still succeeds.
      expect(
        await provider.saveCustomPersona(
          const CallerPersona(
            id: 'custom_cap_0',
            name: 'Updated Caller 0',
            number: '+63 917 555 0199',
            isCustom: true,
          ),
        ),
        isTrue,
      );
      expect(
        provider.customPersonas.firstWhere((p) => p.id == 'custom_cap_0').name,
        'Updated Caller 0',
      );
    });

    test(
        'saveCustomPersona and deleteCustomPersona return false on store errors without corrupting memory',
        () async {
      final provider = createProvider();
      addTearDown(provider.dispose);

      expect(
        await provider.saveCustomPersona(
          const CallerPersona(
            id: 'custom_stable',
            name: 'Ate Grace',
            number: '+63 917 555 0100',
          ),
        ),
        isTrue,
      );
      expect(provider.customPersonas, hasLength(1));

      // Read error on save/delete returns false and keeps memory & disk intact.
      callerBackend.throwOnRead = true;
      expect(
        await provider.saveCustomPersona(
          const CallerPersona(
            id: 'custom_should_fail',
            name: 'Will Fail',
            number: '',
          ),
        ),
        isFalse,
      );
      expect(await provider.deleteCustomPersona('custom_stable'), isFalse);
      expect(provider.customPersonas.map((p) => p.id).toList(),
          const ['custom_stable']);
      expect(provider.persona.id, 'custom_stable');

      // Write error also returns false without corrupting in-memory list.
      callerBackend.throwOnRead = false;
      callerBackend.throwOnWrite = true;
      expect(
        await provider.saveCustomPersona(
          const CallerPersona(
            id: 'custom_write_fail',
            name: 'Write Fail',
            number: '',
          ),
        ),
        isFalse,
      );
      expect(await provider.deleteCustomPersona('custom_stable'), isFalse);
      expect(provider.customPersonas.map((p) => p.id).toList(),
          const ['custom_stable']);

      // Rejects invalid non-custom_* IDs and control-char-only names.
      callerBackend.throwOnWrite = false;
      expect(
        await provider.saveCustomPersona(
          const CallerPersona(
            id: 'not_custom_id',
            name: 'Bad ID',
            number: '',
          ),
        ),
        isFalse,
      );
      expect(
        await provider.saveCustomPersona(
          const CallerPersona(
            id: '',
            name: '\r\n\t\x00',
            number: '',
          ),
        ),
        isFalse,
      );
    });

    test(
        'async saveCustomPersona serializes overlapping writes, preserves switched persona, and syncs memory on mid-save call start',
        () async {
      final provider = createProvider();
      addTearDown(provider.dispose);

      // 1. Overlapping creates serialize with zero lost updates.
      final firstGate = Completer<void>();
      callerBackend.readGate = firstGate;
      final createA = provider.saveCustomPersona(
        const CallerPersona(
          id: 'custom_overlap_a',
          name: 'Caller A',
          number: '+63 917 555 0101',
        ),
      );
      final createB = provider.saveCustomPersona(
        const CallerPersona(
          id: 'custom_overlap_b',
          name: 'Caller B',
          number: '+63 917 555 0102',
        ),
      );
      firstGate.complete();
      final results = await Future.wait([createA, createB]);
      expect(results, const [true, true]);
      expect(
        provider.customPersonas.map((p) => p.id).toList(),
        const ['custom_overlap_a', 'custom_overlap_b'],
      );

      // 2. Switching persona mid-edit does not clobber the user's new selection.
      provider.setPersona(provider.customPersonas.first);
      expect(provider.persona.id, 'custom_overlap_a');
      final editGate = Completer<void>();
      callerBackend.writeGate = editGate;
      final editFuture = provider.saveCustomPersona(
        provider.customPersonas.first.copyWith(name: 'Caller A Edited'),
      );
      await Future<void>.delayed(Duration.zero);
      provider.setPersona(CallerPersona.defaultPersonas[1]); // Landlord
      expect(provider.persona.id, 'landlord');
      editGate.complete();
      expect(await editFuture, isTrue);
      expect(provider.persona.id, 'landlord');
      expect(
        provider.customPersonas
            .firstWhere((p) => p.id == 'custom_overlap_a')
            .name,
        'Caller A Edited',
      );

      // 3. Starting a simulation mid-save keeps _customPersonas synced with disk
      // without mutating the active simulation's persona.
      final midCallGate = Completer<void>();
      callerBackend.writeGate = midCallGate;
      final midCallSave = provider.saveCustomPersona(
        const CallerPersona(
          id: 'custom_mid_call',
          name: 'Mid Call Caller',
          number: '+63 917 555 0103',
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(provider.startCountdown(delaySeconds: 10), isTrue);
      midCallGate.complete();
      expect(await midCallSave, isTrue);
      expect(provider.persona.id, 'landlord');
      expect(
        provider.customPersonas.any((p) => p.id == 'custom_mid_call'),
        isTrue,
      );
    });
  });

  group('CallProvider v2.2 skins, Easter Egg, comedy scripts & DTMF guard', () {
    late _InMemorySetupBackend setupBackend;
    late _InMemoryCallerBackend callerBackend;
    late SetupPreferencesStore prefsStore;
    late CallerPersonaStore personaStore;

    setUp(() {
      setupBackend = _InMemorySetupBackend();
      callerBackend = _InMemoryCallerBackend();
      prefsStore = SetupPreferencesStore(backend: setupBackend);
      personaStore = CallerPersonaStore(backend: callerBackend);
    });

    test('callSkinId validates, persists, and restores across restarts',
        () async {
      final first = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _NoOpScreenWake(),
        assetProbe: _allAssetsPresent,
        vibrationController: _NoOpVibration(),
        preferencesStore: prefsStore,
        personaStore: personaStore,
      );

      expect(first.callSkinId, CallScreenSkin.defaultId);
      first.setCallSkin('unknown_skin');
      expect(first.callSkinId, CallScreenSkin.defaultId);

      first.setCallSkin(CallScreenSkin.ios);
      expect(first.callSkinId, CallScreenSkin.ios);
      await Future<void>.delayed(Duration.zero);
      first.dispose();

      final second = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _NoOpScreenWake(),
        assetProbe: _allAssetsPresent,
        vibrationController: _NoOpVibration(),
        preferencesStore: prefsStore,
        personaStore: personaStore,
      );
      await second.loadPreferences();
      expect(second.callSkinId, CallScreenSkin.ios);
      second.dispose();
    });

    test(
        'Easter Egg unlock, comedy preset script, persistence, and toggle-off fallback',
        () async {
      final first = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _NoOpScreenWake(),
        assetProbe: _allAssetsPresent,
        vibrationController: _NoOpVibration(),
        preferencesStore: prefsStore,
        personaStore: personaStore,
      );

      expect(first.easterEggUnlocked, isFalse);
      expect(first.easterEggEnabled, isFalse);
      expect(
        first.availablePersonas.any((p) => p.isEasterEgg),
        isFalse,
      );

      // First unlock returns true; subsequent call returns false.
      expect(first.unlockEasterEgg(), isTrue);
      expect(first.easterEggUnlocked, isTrue);
      expect(first.easterEggEnabled, isTrue);
      expect(first.unlockEasterEgg(), isFalse);
      expect(
        first.availablePersonas.where((p) => p.isEasterEgg),
        hasLength(CallerPersona.easterEggPersonas.length),
      );

      // Built-in persona selection does NOT overwrite voiceScriptText.
      first.setVoiceScriptText('My custom script');
      first.setPersona(CallerPersona.defaultPersonas[1]);
      expect(first.voiceScriptText, 'My custom script');

      // Selecting an Easter-Egg persona applies its comedy script in active lang.
      final tita = CallerPersona.easterEggPersonas.first;
      first.setScriptLanguage('ceb');
      first.setPersona(tita);
      expect(first.persona.id, tita.id);
      expect(first.voiceScriptText, tita.presetScriptFor('ceb'));

      // Switching script language updates the comedy script.
      first.setScriptLanguage('tl');
      expect(first.voiceScriptText, tita.presetScriptFor('tl'));

      await Future<void>.delayed(Duration.zero);
      first.dispose();

      // Restart restores Easter Egg unlocked/enabled state and saved comedy caller.
      final restored = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _NoOpScreenWake(),
        assetProbe: _allAssetsPresent,
        vibrationController: _NoOpVibration(),
        preferencesStore: prefsStore,
        personaStore: personaStore,
      );
      await restored.loadPreferences();
      expect(restored.easterEggUnlocked, isTrue);
      expect(restored.easterEggEnabled, isTrue);
      expect(restored.persona.id, tita.id);
      expect(restored.voiceScriptText, tita.presetScriptFor('tl'));

      // Toggling Easter Egg off falls back from Easter Egg caller to default
      // and resets voiceScriptText to the localized default when it matched the preset.
      restored.setEasterEggEnabled(false);
      expect(restored.easterEggEnabled, isFalse);
      expect(restored.persona, CallerPersona.defaultPersona);
      expect(
        restored.voiceScriptText,
        CallSession.defaultScriptForLanguage('tl'),
      );
      expect(
        restored.availablePersonas.any((p) => p.isEasterEgg),
        isFalse,
      );
      // Re-enabling preserves a user-edited script when toggling back off.
      restored.setEasterEggEnabled(true);
      restored.setPersona(tita);
      restored.setVoiceScriptText('User custom script kept');
      restored.setEasterEggEnabled(false);
      expect(restored.persona, CallerPersona.defaultPersona);
      expect(restored.voiceScriptText, 'User custom script kept');
      restored.dispose();
    });

    test(
        'guards setEasterEggEnabled before unlock, blocks Easter Egg setPersona when disabled, and falls back on hydration',
        () async {
      final provider = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _NoOpScreenWake(),
        assetProbe: _allAssetsPresent,
        vibrationController: _NoOpVibration(),
        preferencesStore: prefsStore,
        personaStore: personaStore,
      );
      addTearDown(provider.dispose);

      // Cannot enable Easter Egg pack before unlocking.
      provider.setEasterEggEnabled(true);
      expect(provider.easterEggUnlocked, isFalse);
      expect(provider.easterEggEnabled, isFalse);
      expect(provider.availablePersonas.any((p) => p.isEasterEgg), isFalse);

      // Cannot select an Easter Egg persona while Easter Egg pack is disabled.
      provider.setPersona(CallerPersona.easterEggPersonas.first);
      expect(provider.persona, CallerPersona.defaultPersona);

      // Persisted Easter Egg personaId when easterEggEnabled is false must fall
      // back safely to defaultPersona on loadPreferences().
      setupBackend.values[SetupPreferencesStore.storageKey] = jsonEncode({
        'persona_id': 'tita_marites',
        'easter_egg_unlocked': true,
        'easter_egg_enabled': false,
      });
      await provider.loadPreferences();
      expect(provider.easterEggUnlocked, isTrue);
      expect(provider.easterEggEnabled, isFalse);
      expect(provider.persona, CallerPersona.defaultPersona);
    });

    test(
        'blocks custom caller, skin, and Easter Egg mutations during active simulations',
        () async {
      final provider = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _NoOpScreenWake(),
        assetProbe: _allAssetsPresent,
        vibrationController: _NoOpVibration(),
        preferencesStore: prefsStore,
        personaStore: personaStore,
      );
      addTearDown(provider.dispose);

      expect(
        await provider.saveCustomPersona(
          const CallerPersona(
            id: 'custom_existing',
            name: 'Ate Grace',
            number: '+63 917 555 0100',
          ),
        ),
        isTrue,
      );

      Future<void> assertMutationsBlocked(String phase) async {
        expect(
          await provider.saveCustomPersona(
            const CallerPersona(
              id: 'custom_blocked',
              name: 'Blocked',
              number: '',
            ),
          ),
          isFalse,
          reason: 'saveCustomPersona must be blocked during $phase',
        );
        expect(
          await provider.deleteCustomPersona('custom_existing'),
          isFalse,
          reason: 'deleteCustomPersona must be blocked during $phase',
        );
        provider.setCallSkin(CallScreenSkin.ios);
        expect(
          provider.callSkinId,
          CallScreenSkin.defaultId,
          reason: 'setCallSkin must be blocked during $phase',
        );
        expect(
          provider.unlockEasterEgg(),
          isFalse,
          reason: 'unlockEasterEgg must be blocked during $phase',
        );
        provider.setEasterEggEnabled(true);
        expect(
          provider.easterEggEnabled,
          isFalse,
          reason: 'setEasterEggEnabled must be blocked during $phase',
        );
      }

      // Countdown
      expect(provider.startCountdown(delaySeconds: 10), isTrue);
      await assertMutationsBlocked('countdown');

      // Ringing
      provider.triggerRinging();
      await assertMutationsBlocked('ringing');

      // Active
      provider.answerCall();
      await assertMutationsBlocked('active');
    });

    test(
        'loadPreferences race guard does not overwrite live edits, active calls, or reset()',
        () async {
      setupBackend.values[SetupPreferencesStore.storageKey] = jsonEncode({
        'persona_id': 'landlord',
        'call_skin_id': 'ios',
        'delay_seconds': 60,
        'easter_egg_unlocked': true,
        'easter_egg_enabled': true,
      });
      callerBackend.values[CallerPersonaStore.storageKey] =
          CallerPersonaStore.encodeList(const [
        CallerPersona(
          id: 'custom_stored',
          name: 'Stored Caller',
          number: '+63 917 555 0155',
          isCustom: true,
        ),
      ]);

      // 1. Live setVoiceScriptText edit mid-load invalidates stale load.
      final p1 = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _NoOpScreenWake(),
        assetProbe: _allAssetsPresent,
        vibrationController: _NoOpVibration(),
        preferencesStore: prefsStore,
        personaStore: personaStore,
      );
      addTearDown(p1.dispose);
      final gate1 = Completer<void>();
      setupBackend.readGate = gate1;
      final load1 = p1.loadPreferences();
      await Future<void>.delayed(Duration.zero);
      p1.setVoiceScriptText('Live user script edit');
      gate1.complete();
      await load1;
      expect(p1.voiceScriptText, 'Live user script edit');
      expect(p1.callSkinId, CallScreenSkin.defaultId);
      expect(p1.persona, CallerPersona.defaultPersona);

      // 2. reset() mid-load invalidates stale load.
      final p2 = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _NoOpScreenWake(),
        assetProbe: _allAssetsPresent,
        vibrationController: _NoOpVibration(),
        preferencesStore: prefsStore,
        personaStore: personaStore,
      );
      addTearDown(p2.dispose);
      final gate2 = Completer<void>();
      setupBackend.readGate = gate2;
      final load2 = p2.loadPreferences();
      await Future<void>.delayed(Duration.zero);
      p2.reset();
      gate2.complete();
      await load2;
      expect(p2.callSkinId, CallScreenSkin.defaultId);
      expect(p2.delaySeconds, 10);

      // 3. Call lifecycle round-trip (start -> ring -> answer -> end) mid-load
      // does not allow stale load to hydrate onto CallEndedScreen.
      final p3 = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _NoOpScreenWake(),
        assetProbe: _allAssetsPresent,
        vibrationController: _NoOpVibration(),
        preferencesStore: prefsStore,
        personaStore: personaStore,
      );
      addTearDown(p3.dispose);
      final gate3 = Completer<void>();
      setupBackend.readGate = gate3;
      final load3 = p3.loadPreferences();
      await Future<void>.delayed(Duration.zero);
      expect(p3.startCountdown(delaySeconds: 10), isTrue);
      p3.triggerRinging();
      p3.answerCall();
      p3.endCall();
      expect(p3.state, CallLifecycleState.ended);
      gate3.complete();
      await load3;
      expect(p3.callSkinId, CallScreenSkin.defaultId);
      expect(p3.persona, CallerPersona.defaultPersona);

      // 4. Partial store failure: callerBackend fails while setupBackend succeeds.
      final p4 = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _NoOpScreenWake(),
        assetProbe: _allAssetsPresent,
        vibrationController: _NoOpVibration(),
        preferencesStore: prefsStore,
        personaStore: personaStore,
      );
      addTearDown(p4.dispose);
      callerBackend.throwOnRead = true;
      await p4.loadPreferences();
      callerBackend.throwOnRead = false;
      expect(p4.customPersonas, isEmpty);
      expect(p4.callSkinId, CallScreenSkin.ios);
      expect(p4.persona.id, 'landlord');
    });

    test('playDtmfDigit only fires during CallLifecycleState.active', () async {
      final audio = RecordingAudioService();
      final provider = CallProvider(
        audioService: audio,
        screenWake: _NoOpScreenWake(),
        assetProbe: _allAssetsPresent,
        vibrationController: _NoOpVibration(),
      );
      addTearDown(provider.dispose);

      // Configuration: ignored
      provider.playDtmfDigit('1');
      // Countdown: ignored
      provider.startCountdown(delaySeconds: 10);
      provider.playDtmfDigit('2');
      // Ringing: ignored
      provider.triggerRinging();
      provider.playDtmfDigit('3');
      await Future<void>.delayed(Duration.zero);
      expect(audio.count('playDtmfTone'), 0);

      // Active: plays DTMF tones
      provider.answerCall();
      provider.playDtmfDigit('5');
      provider.playDtmfDigit('*');
      provider.playDtmfDigit('#');
      await Future<void>.delayed(Duration.zero);
      expect(
          audio.log,
          containsAllInOrder([
            'playDtmfTone:5',
            'playDtmfTone:*',
            'playDtmfTone:#',
          ]));

      // Ended: ignored again
      provider.endCall();
      provider.playDtmfDigit('9');
      await Future<void>.delayed(Duration.zero);
      expect(audio.count('playDtmfTone'), 3);
    });
  });

  group(
      'StealthTriggerScreen v2.2 UI: Skins, 5-tap Easter Egg & Custom Callers',
      () {
    testWidgets(
        '5-tap GhostLogo unlocks Cebu Easter Egg Pack with SnackBar & toggle',
        (tester) async {
      final provider = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _NoOpScreenWake(),
        assetProbe: _allAssetsPresent,
        vibrationController: _NoOpVibration(),
      );
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        _wrapScreen(
          provider: provider,
          child: const StealthTriggerScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(provider.easterEggUnlocked, isFalse);
      expect(find.byKey(const Key('easter_egg_pack_switch')), findsNothing);

      final logoTrigger =
          find.byKey(const Key('ghost_logo_easter_egg_trigger'));
      expect(logoTrigger, findsOneWidget);

      // 4 taps do not unlock yet.
      for (var i = 0; i < 4; i++) {
        await tester.tap(logoTrigger);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(provider.easterEggUnlocked, isFalse);

      // 5th tap within 2.5s unlocks and shows SnackBar.
      await tester.tap(logoTrigger);
      await tester.pumpAndSettle();

      expect(provider.easterEggUnlocked, isTrue);
      expect(provider.easterEggEnabled, isTrue);
      expect(find.text('Cebu Easter Egg Pack unlocked!'), findsOneWidget);
      expect(find.byKey(const Key('easter_egg_pack_switch')), findsOneWidget);

      final semantics = tester.ensureSemantics();
      try {
        // Open caller picker -> Easter Egg caller with comedy badge appears.
        final callerCard = find.bySemanticsLabel(RegExp('^Choose caller'));
        await tester.ensureVisible(callerCard);
        await tester.tap(callerCard);
        await tester.pumpAndSettle();

        final titaTile = find.text('Tita Marites');
        await tester.ensureVisible(titaTile);
        expect(titaTile, findsOneWidget);
        expect(find.text('Cebu Easter Egg'), findsWidgets);

        // Select Tita Marites -> applies comedy script.
        await tester.tap(titaTile);
        await tester.pumpAndSettle();
        expect(provider.persona.id, 'tita_marites');
        expect(
          provider.voiceScriptText,
          CallerPersona.easterEggPersonas.first.presetScriptFor('en'),
        );

        // Toggle Cebu Comedy Pack off -> falls back to default caller.
        final packSwitch = find.byKey(const Key('easter_egg_pack_switch'));
        await tester.ensureVisible(packSwitch);
        await tester.tap(packSwitch);
        await tester.pumpAndSettle();
        expect(provider.easterEggEnabled, isFalse);
        expect(provider.persona, CallerPersona.defaultPersona);
      } finally {
        semantics.dispose();
      }
    });

    testWidgets('call screen style chips update CallProvider.callSkinId',
        (tester) async {
      final provider = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _NoOpScreenWake(),
        assetProbe: _allAssetsPresent,
        vibrationController: _NoOpVibration(),
      );
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        _wrapScreen(
          provider: provider,
          child: const StealthTriggerScreen(),
        ),
      );
      await tester.pumpAndSettle();

      final androidChip = find.byKey(const Key('call_skin_chip_android'));
      await tester.ensureVisible(androidChip);
      await tester.tap(androidChip);
      await tester.pump();
      expect(provider.callSkinId, CallScreenSkin.android);

      final iosChip = find.byKey(const Key('call_skin_chip_ios'));
      await tester.ensureVisible(iosChip);
      await tester.tap(iosChip);
      await tester.pump();
      expect(provider.callSkinId, CallScreenSkin.ios);
    });

    testWidgets(
        'caller picker create, validate, edit, and delete custom caller',
        (tester) async {
      final provider = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _NoOpScreenWake(),
        assetProbe: _allAssetsPresent,
        vibrationController: _NoOpVibration(),
      );
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        _wrapScreen(
          provider: provider,
          child: const StealthTriggerScreen(),
        ),
      );
      await tester.pumpAndSettle();

      final semantics = tester.ensureSemantics();
      try {
        // Open caller picker.
        final callerCard = find.bySemanticsLabel(RegExp('^Choose caller'));
        await tester.ensureVisible(callerCard);
        await tester.tap(callerCard);
        await tester.pumpAndSettle();

        // Tap Add custom caller.
        final addButton = find.byKey(const Key('add_custom_caller_button'));
        await tester.ensureVisible(addButton);
        await tester.tap(addButton);
        await tester.pumpAndSettle();

        // Saving with blank name shows validation error.
        final saveButton = find.byKey(const Key('save_caller_button'));
        await tester.ensureVisible(saveButton);
        await tester.tap(saveButton);
        await tester.pumpAndSettle();
        expect(find.text('Enter a caller name'), findsOneWidget);

        // Fill details, choose second avatar color, save.
        await tester.enterText(
            find.byKey(const Key('caller_name_field')), 'Ate Grace');
        await tester.enterText(
            find.byKey(const Key('caller_number_field')), '+63 917 555 0100');
        await tester.enterText(
            find.byKey(const Key('caller_relationship_field')), 'Family');
        final colorSwatch = find.byKey(
          Key('avatar_color_${CallerPersona.avatarColorPalette[1]}'),
        );
        await tester.ensureVisible(colorSwatch);
        await tester.tap(colorSwatch);
        await tester.ensureVisible(saveButton);
        await tester.tap(saveButton);
        await tester.pumpAndSettle();

        expect(provider.customPersonas, hasLength(1));
        final customId = provider.customPersonas.first.id;
        expect(provider.persona.name, 'Ate Grace');
        expect(provider.persona.avatarColorValue,
            CallerPersona.avatarColorPalette[1]);
        expect(find.text('Custom'), findsWidgets);

        // Creating a new custom caller auto-closes the parent Choose caller sheet;
        // re-open it to edit and delete the custom caller.
        await tester.ensureVisible(callerCard);
        await tester.tap(callerCard);
        await tester.pumpAndSettle();

        // Edit custom caller.
        final editButton = find.byKey(Key('edit_caller_$customId'));
        await tester.ensureVisible(editButton);
        await tester.tap(editButton);
        await tester.pumpAndSettle();
        await tester.enterText(
            find.byKey(const Key('caller_name_field')), 'Kuya Marco');
        await tester.ensureVisible(saveButton);
        await tester.tap(saveButton);
        await tester.pumpAndSettle();
        expect(provider.persona.name, 'Kuya Marco');

        // Delete custom caller via confirmation dialog -> falls back to default.
        final deleteButton = find.byKey(Key('delete_caller_$customId'));
        await tester.ensureVisible(deleteButton);
        await tester.tap(deleteButton);
        await tester.pumpAndSettle();
        expect(find.text('Delete custom caller?'), findsOneWidget);
        await tester.tap(find.byKey(const Key('confirm_delete_caller_button')));
        await tester.pumpAndSettle();

        expect(provider.customPersonas, isEmpty);
        expect(provider.persona, CallerPersona.defaultPersona);
      } finally {
        semantics.dispose();
      }
    });
  });

  group('v2.2 320x568 @ 2.0x text-scale overflow checks (en, tl, ceb)', () {
    setUpAll(() async {
      expect(await loadSdkRoboto(), isTrue);
    });

    for (final code in ['en', 'tl', 'ceb']) {
      testWidgets(
        'StealthTriggerScreen renders cleanly at 320x568 @ 2.0x in $code',
        (tester) async {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;
          tester.platformDispatcher.textScaleFactorTestValue = 2.0;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

          final provider = CallProvider(
            audioService: RecordingAudioService(),
            screenWake: _NoOpScreenWake(),
            assetProbe: _allAssetsPresent,
            vibrationController: _NoOpVibration(),
          );
          provider.unlockEasterEgg();
          addTearDown(provider.dispose);

          await tester.pumpWidget(
            _wrapScreen(
              provider: provider,
              locale: Locale(code),
              child: const StealthTriggerScreen(),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull,
              reason: 'StealthTriggerScreen initial render $code @ 2.0x');

          for (final key in const [
            Key('call_skin_chip_ghostbuster'),
            Key('call_skin_chip_android'),
            Key('call_skin_chip_ios'),
            Key('easter_egg_pack_switch'),
            Key('ringing_timeout_chip_0'),
            Key('auto_end_voice_switch'),
            Key('stealth_blackout_button'),
          ]) {
            final finder = find.byKey(key);
            expect(finder, findsOneWidget, reason: '$key in $code');
            await tester.ensureVisible(finder);
            await tester.pump();
            expect(tester.takeException(), isNull,
                reason: '$key scroll in $code @ 2.0x');
          }
        },
      );

      testWidgets(
        'CountdownScreen renders cleanly at 320x568 @ 2.0x in $code',
        (tester) async {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;
          tester.platformDispatcher.textScaleFactorTestValue = 2.0;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

          await tester.pumpWidget(
            _wrapScreen(
              locale: Locale(code),
              child: CountdownScreen(
                delaySeconds: 30,
                remainingSeconds: 18,
                callerName: 'Landlord (Maintenance)',
                onCancel: () {},
                onPreviewIncoming: () {},
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull,
              reason: 'CountdownScreen render in $code @ 2.0x');
        },
      );

      testWidgets(
        'CallEndedScreen renders cleanly at 320x568 @ 2.0x in $code',
        (tester) async {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;
          tester.platformDispatcher.textScaleFactorTestValue = 2.0;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

          await tester.pumpWidget(
            _wrapScreen(
              locale: Locale(code),
              child: CallEndedScreen(
                callerName: 'Landlord (Maintenance)',
                durationSeconds: 75,
                onReturnToSetup: () {},
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull,
              reason: 'CallEndedScreen render in $code @ 2.0x');
        },
      );
    }
  });
}
