import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_client/main.dart';
import 'package:frontend_client/models/call_state.dart';
import 'package:frontend_client/providers/call_provider.dart';
import 'package:frontend_client/services/setup_preferences_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/audio_fakes.dart';

class _InMemorySetupBackend implements SetupPreferencesBackend {
  final Map<String, String> values = {};
  bool throwOnRead = false;
  bool throwOnWrite = false;
  Completer<void>? readGate;
  int writeCount = 0;

  @override
  Future<String?> read(String key) async {
    if (readGate != null) {
      await readGate!.future;
    }
    if (throwOnRead) {
      throw StateError('simulated read failure');
    }
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    writeCount++;
    if (throwOnWrite) {
      throw StateError('simulated write failure');
    }
    values[key] = value;
  }
}

class _ThrowingStore extends SetupPreferencesStore {
  _ThrowingStore({this.syncThrow = false});

  final bool syncThrow;

  @override
  Future<SetupPreferences> load() {
    if (syncThrow) throw StateError('sync load boom');
    return Future<SetupPreferences>.error(StateError('async load boom'));
  }

  @override
  Future<void> save(SetupPreferences preferences) {
    if (syncThrow) throw StateError('sync save boom');
    return Future<void>.error(StateError('async save boom'));
  }
}

Future<bool> _allAssetsPresent(String _) async => true;

void main() {
  group('SetupPreferences serialization & validation', () {
    test('defaults match expected baseline setup values', () {
      const prefs = SetupPreferences.defaults;
      expect(prefs.personaId, CallerPersona.defaultPersona.id);
      expect(prefs.ringtoneId, RingtoneOption.defaultId);
      expect(prefs.delaySeconds, 10);
      expect(prefs.scriptLanguage, 'en');
      expect(prefs.localeOverride, isNull);
    });

    test('round-trips valid preferences with explicit locale override', () {
      const original = SetupPreferences(
        personaId: 'landlord',
        ringtoneId: 'classic',
        delaySeconds: 60,
        scriptLanguage: 'ceb',
        localeOverride: 'tl',
      );

      final decoded = SetupPreferences.decode(original.encode());
      expect(decoded, original);
    });

    test('round-trips valid preferences with null (device default) locale', () {
      const original = SetupPreferences(
        personaId: 'work_boss',
        ringtoneId: 'modern2',
        delaySeconds: 180,
        scriptLanguage: 'tl',
        localeOverride: null,
      );

      final decoded = SetupPreferences.decode(original.encode());
      expect(decoded, original);
      expect(decoded.localeOverride, isNull);
    });

    test('accepts min (10) and max (180) delay boundaries', () {
      final minDecoded = SetupPreferences.decode(
        jsonEncode({'delay_seconds': 10}),
      );
      final maxDecoded = SetupPreferences.decode(
        jsonEncode({'delay_seconds': 180}),
      );

      expect(minDecoded.delaySeconds, 10);
      expect(maxDecoded.delaySeconds, 180);
    });

    test('corrupt, blank, or non-object payloads fall back to defaults', () {
      expect(SetupPreferences.decode(null), SetupPreferences.defaults);
      expect(SetupPreferences.decode(''), SetupPreferences.defaults);
      expect(SetupPreferences.decode('   '), SetupPreferences.defaults);
      expect(SetupPreferences.decode('not json'), SetupPreferences.defaults);
      expect(SetupPreferences.decode('[]'), SetupPreferences.defaults);
      expect(SetupPreferences.decode('123'), SetupPreferences.defaults);
      expect(SetupPreferences.decode('"string"'), SetupPreferences.defaults);
    });

    test(
        'invalid or out-of-bounds fields fall back individually while preserving valid siblings',
        () {
      final payload = jsonEncode({
        'persona_id': 'nonexistent_persona',
        'ringtone_id': 'modern1',
        'delay_seconds': 9, // below min 10
        'script_language': 'ceb',
        'locale_override': 'fr', // unsupported locale
      });

      final decoded = SetupPreferences.decode(payload);
      expect(decoded.personaId, SetupPreferences.defaultPersonaId);
      expect(decoded.ringtoneId, 'modern1');
      expect(decoded.delaySeconds, SetupPreferences.defaultDelaySeconds);
      expect(decoded.scriptLanguage, 'ceb');
      expect(decoded.localeOverride, isNull);
    });

    test('rejects delay above max and wrong JSON value types safely', () {
      final payload = jsonEncode({
        'persona_id': 42,
        'ringtone_id': true,
        'delay_seconds': 181,
        'script_language': ['en'],
        'locale_override': 99,
      });

      expect(SetupPreferences.decode(payload), SetupPreferences.defaults);

      final floatDelay = SetupPreferences.decode(
        jsonEncode({'delay_seconds': 30.5}),
      );
      expect(floatDelay.delaySeconds, SetupPreferences.defaultDelaySeconds);

      final stringDelay = SetupPreferences.decode(
        jsonEncode({'delay_seconds': '30'}),
      );
      expect(stringDelay.delaySeconds, SetupPreferences.defaultDelaySeconds);
    });

    test('copyWith supports clearing localeOverride back to null', () {
      const withLocale = SetupPreferences(localeOverride: 'ceb');
      final cleared = withLocale.copyWith(clearLocaleOverride: true);
      expect(cleared.localeOverride, isNull);
    });
  });

  group('SetupPreferencesStore', () {
    late _InMemorySetupBackend backend;
    late SetupPreferencesStore store;

    setUp(() {
      backend = _InMemorySetupBackend();
      store = SetupPreferencesStore(backend: backend);
    });

    test('loads defaults when storage is empty', () async {
      expect(await store.load(), SetupPreferences.defaults);
    });

    test('persists across fresh store instances sharing a backend', () async {
      const saved = SetupPreferences(
        personaId: 'landlord',
        ringtoneId: 'ringing',
        delaySeconds: 30,
        scriptLanguage: 'tl',
        localeOverride: 'ceb',
      );
      await store.save(saved);

      final reopened = SetupPreferencesStore(backend: backend);
      expect(await reopened.load(), saved);
    });

    test('sanitizes invalid values before writing', () async {
      const invalid = SetupPreferences(
        personaId: 'ghost',
        ringtoneId: 'broken',
        delaySeconds: 999,
        scriptLanguage: 'jp',
        localeOverride: 'de',
      );
      await store.save(invalid);

      expect(await store.load(), SetupPreferences.defaults);
    });

    test('tolerates corrupt stored payload without throwing', () async {
      backend.values[SetupPreferencesStore.storageKey] = '{corrupt json';
      expect(await store.load(), SetupPreferences.defaults);
    });

    test('swallows backend read and write errors safely', () async {
      backend.throwOnRead = true;
      expect(await store.load(), SetupPreferences.defaults);

      backend.throwOnWrite = true;
      await expectLater(
        store.save(const SetupPreferences(delaySeconds: 60)),
        completes,
      );
    });

    test('works end-to-end with SharedPreferencesSetupBackend', () async {
      SharedPreferences.setMockInitialValues({});
      final realStore = SetupPreferencesStore();
      const prefs = SetupPreferences(
        personaId: 'work_boss',
        ringtoneId: 'classic',
        delaySeconds: 180,
        scriptLanguage: 'ceb',
        localeOverride: 'tl',
      );

      await realStore.save(prefs);
      final reloaded = await SetupPreferencesStore().load();
      expect(reloaded, prefs);
    });
  });

  group('CallProvider preferences integration', () {
    late _InMemorySetupBackend backend;
    late SetupPreferencesStore store;

    setUp(() {
      backend = _InMemorySetupBackend();
      store = SetupPreferencesStore(backend: backend);
    });

    CallProvider createProvider({SetupPreferencesStore? prefsStore}) {
      return CallProvider(
        audioService: RecordingAudioService(),
        assetProbe: _allAssetsPresent,
        preferencesStore: prefsStore,
      );
    }

    test('auto-persists setup changes and restores into a fresh provider',
        () async {
      final first = createProvider(prefsStore: store);
      first.setPersona(CallerPersona.defaultPersonas[1]); // landlord
      first.setRingtone('classic');
      first.setDelaySeconds(60);
      first.setScriptLanguage('ceb');
      first.setLocale(const Locale('tl'));
      await Future<void>.delayed(Duration.zero);
      first.dispose();

      final second = createProvider(prefsStore: store);
      await second.loadPreferences();

      expect(second.persona.id, 'landlord');
      expect(second.ringtoneId, 'classic');
      expect(second.delaySeconds, 60);
      expect(second.remainingCountdown, 60);
      expect(second.languageCode, 'ceb');
      expect(second.localeOverride, const Locale('tl'));
      expect(second.currentLocale, const Locale('tl'));
      second.dispose();
    });

    test('persists null device-default locale when useSystemLocale is called',
        () async {
      final first = createProvider(prefsStore: store);
      first.setLocale(const Locale('ceb'));
      await Future<void>.delayed(Duration.zero);
      expect((await store.load()).localeOverride, 'ceb');

      first.useSystemLocale();
      await Future<void>.delayed(Duration.zero);
      first.dispose();

      // Verify useSystemLocale wrote null back to storage and restores cleanly.
      final restored = createProvider(prefsStore: store);
      restored.setLocale(const Locale('tl'));
      await Future<void>.delayed(Duration.zero);

      // Reload from a separate store whose saved payload has null localeOverride
      // alongside non-default setup values.
      final nullBackend = _InMemorySetupBackend();
      final nullStore = SetupPreferencesStore(backend: nullBackend);
      await nullStore.save(
        const SetupPreferences(
          personaId: 'work_boss',
          ringtoneId: 'modern1',
          delaySeconds: 30,
          scriptLanguage: 'tl',
          localeOverride: null,
        ),
      );
      restored.dispose();

      final third = createProvider(prefsStore: nullStore);
      await third.loadPreferences();
      expect(third.persona.id, 'work_boss');
      expect(third.ringtoneId, 'modern1');
      expect(third.delaySeconds, 30);
      expect(third.languageCode, 'tl');
      expect(third.localeOverride, isNull);
      expect(third.currentLocale, const Locale('en'));
      third.dispose();

      // Also verify directly on a clean backend that useSystemLocale persists null.
      final cleanBackend = _InMemorySetupBackend();
      final cleanStore = SetupPreferencesStore(backend: cleanBackend);
      final p1 = createProvider(prefsStore: cleanStore);
      p1.setLocale(const Locale('tl'));
      await Future<void>.delayed(Duration.zero);
      p1.useSystemLocale();
      await Future<void>.delayed(Duration.zero);
      p1.dispose();

      final p2 = createProvider(prefsStore: cleanStore);
      await p2.loadPreferences();
      expect(p2.localeOverride, isNull);
      p2.dispose();
    });

    test('loadPreferences ignores corrupt stored values safely', () async {
      backend.values[SetupPreferencesStore.storageKey] = jsonEncode({
        'persona_id': 'corrupt',
        'ringtone_id': 'corrupt',
        'delay_seconds': -50,
        'script_language': 'xx',
        'locale_override': 'zz',
      });

      final provider = createProvider(prefsStore: store);
      await provider.loadPreferences();

      expect(provider.persona.id, CallerPersona.defaultPersona.id);
      expect(provider.ringtoneId, RingtoneOption.defaultId);
      expect(provider.delaySeconds, 10);
      expect(provider.languageCode, 'en');
      expect(provider.localeOverride, isNull);
      provider.dispose();
    });

    test('does not throw when store fails synchronously or asynchronously',
        () async {
      for (final syncThrow in [false, true]) {
        final provider =
            createProvider(prefsStore: _ThrowingStore(syncThrow: syncThrow));

        await expectLater(provider.loadPreferences(), completes);

        expect(
          () {
            provider.setPersona(CallerPersona.defaultPersonas[1]);
            provider.setRingtone('modern2');
            provider.setDelaySeconds(30);
            provider.setScriptLanguage('tl');
            provider.setLocale(const Locale('ceb'));
            provider.useSystemLocale();
          },
          returnsNormally,
        );
        await Future<void>.delayed(Duration.zero);

        expect(provider.persona.id, 'landlord');
        expect(provider.ringtoneId, 'modern2');
        expect(provider.delaySeconds, 30);
        expect(provider.languageCode, 'tl');
        expect(provider.localeOverride, isNull);
        provider.dispose();
      }
    });

    test('loadPreferences is a no-op without a store', () async {
      final provider = createProvider();
      int notifications = 0;
      provider.addListener(() => notifications++);

      await provider.loadPreferences();
      expect(notifications, 0);
      expect(provider.delaySeconds, 10);
      provider.dispose();
    });

    test(
        'in-flight loadPreferences does not overwrite newer user edits or run after dispose',
        () async {
      await store.save(const SetupPreferences(
        personaId: 'landlord',
        ringtoneId: 'classic',
        delaySeconds: 180,
        scriptLanguage: 'tl',
        localeOverride: 'tl',
      ));

      backend.readGate = Completer<void>();
      final provider = createProvider(prefsStore: store);

      final loadFuture = provider.loadPreferences();
      // User edits before storage read finishes.
      provider.setDelaySeconds(30);
      backend.readGate!.complete();
      await loadFuture;

      expect(provider.delaySeconds, 30);
      expect(provider.persona.id, CallerPersona.defaultPersona.id);
      provider.dispose();

      // Also verify disposal during in-flight load is safe.
      backend.readGate = Completer<void>();
      final disposedProvider = createProvider(prefsStore: store);
      final disposedLoad = disposedProvider.loadPreferences();
      disposedProvider.dispose();
      backend.readGate!.complete();
      await expectLater(disposedLoad, completes);
    });

    test('reset restores in-memory defaults without erasing stored preferences',
        () async {
      final provider = createProvider(prefsStore: store);
      provider.setPersona(CallerPersona.defaultPersonas[2]); // work_boss
      provider.setRingtone('modern1');
      provider.setDelaySeconds(60);
      await Future<void>.delayed(Duration.zero);

      provider.reset();
      expect(provider.persona.id, CallerPersona.defaultPersona.id);
      expect(provider.delaySeconds, 10);

      final reloaded = await store.load();
      expect(reloaded.personaId, 'work_boss');
      expect(reloaded.ringtoneId, 'modern1');
      expect(reloaded.delaySeconds, 60);
      provider.dispose();
    });
  });

  group('GhostBusterApp startup preferences hydration', () {
    testWidgets('renders hydrated locale and persona when pre-loaded',
        (tester) async {
      final backend = _InMemorySetupBackend();
      final store = SetupPreferencesStore(backend: backend);
      await store.save(const SetupPreferences(
        personaId: 'landlord',
        ringtoneId: 'classic',
        delaySeconds: 60,
        scriptLanguage: 'tl',
        localeOverride: 'tl',
      ));

      final provider = CallProvider(
        audioService: RecordingAudioService(),
        assetProbe: _allAssetsPresent,
        preferencesStore: store,
      );
      await provider.loadPreferences();

      await tester.pumpWidget(GhostBusterApp(provider: provider));
      await tester.pumpAndSettle();

      // Restored localized persona name appears on the setup screen.
      expect(provider.persona.id, 'landlord');
      expect(find.text('May-ari ng Bahay (Maintenance)'), findsOneWidget);
      // Restored Tagalog locale is active on first frame.
      expect(provider.localeOverride, const Locale('tl'));
      expect(provider.delaySeconds, 60);
      expect(provider.ringtoneId, 'classic');
      expect(provider.languageCode, 'tl');
    });
  });
}
