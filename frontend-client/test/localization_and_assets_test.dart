import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_client/l10n/app_localizations.dart';
import 'package:frontend_client/main.dart';
import 'package:frontend_client/providers/call_provider.dart';
import 'package:frontend_client/providers/voice_script_manager_controller.dart';
import 'package:frontend_client/screens/active_call_ui.dart';
import 'package:frontend_client/screens/call_ended_screen.dart';
import 'package:frontend_client/screens/countdown_screen.dart';
import 'package:frontend_client/screens/incoming_call_ui.dart';
import 'package:frontend_client/screens/stealth_trigger.dart';
import 'package:frontend_client/screens/voice_script_manager_screen.dart';
import 'package:frontend_client/services/audio_service.dart';
import 'package:frontend_client/services/voice_recorder.dart';
import 'package:frontend_client/services/voice_scenario_store.dart';
import 'package:provider/provider.dart';

import 'helpers/audio_fakes.dart';
import 'helpers/voice_fakes.dart';

class _MockAudioService implements AudioServiceBase {
  @override
  Future<void> initialize() async {}
  @override
  Future<void> playRingtone({String? assetPath}) async {}
  @override
  Future<void> stopRingtone() async {}
  @override
  Future<void> playPeerAudio(String assetPath) async {}
  @override
  Future<void> playScenarioVoice(String assetPath) async {}
  @override
  Future<void> playVoiceFile(String filePath) async {}
  @override
  Future<void> playPreviewFile(String filePath) async {}
  @override
  Future<void> playPreviewAsset(String assetPath) async {}
  @override
  Future<void> stopPreview() async {}
  @override
  Future<void> playDtmfTone(String digit) async {}
  @override
  Future<void> stopVoice() async {}
  @override
  Future<void> setSpeakerEnabled(bool enabled) async {}
  @override
  Future<void> setVoiceMuted(bool muted) async {}
  @override
  Stream<void> get onVoiceComplete => const Stream<void>.empty();
  @override
  Stream<void> get onPreviewComplete => const Stream<void>.empty();
  @override
  Future<void> stopAll() async {}
  @override
  Future<void> dispose() async {}
  @override
  bool get isPlaying => false;
  @override
  bool get isRingtonePlaying => false;
  @override
  bool get isVoicePlaying => false;
  @override
  bool get isPreviewPlaying => false;
  @override
  String? get currentAsset => null;
}

Widget _buildLocalizedScreen(Widget child, Locale locale, {Key? key}) {
  return MaterialApp(
    key: key,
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
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 7 — ARB Syntax, Parity & Completeness', () {
    test('all ARB files parse as valid JSON', () {
      final enFile = File('lib/l10n/app_en.arb');
      final tlFile = File('lib/l10n/app_tl.arb');
      final cebFile = File('lib/l10n/app_ceb.arb');

      expect(enFile.existsSync(), isTrue, reason: 'app_en.arb must exist');
      expect(tlFile.existsSync(), isTrue, reason: 'app_tl.arb must exist');
      expect(cebFile.existsSync(), isTrue, reason: 'app_ceb.arb must exist');

      final enMap =
          jsonDecode(enFile.readAsStringSync()) as Map<String, dynamic>;
      final tlMap =
          jsonDecode(tlFile.readAsStringSync()) as Map<String, dynamic>;
      final cebMap =
          jsonDecode(cebFile.readAsStringSync()) as Map<String, dynamic>;

      expect(enMap['@@locale'], 'en');
      expect(tlMap['@@locale'], 'tl');
      expect(cebMap['@@locale'], 'ceb');
    });

    test('translation keys match 100% across English, Tagalog, and Cebuano',
        () {
      final enMap = jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
          as Map<String, dynamic>;
      final tlMap = jsonDecode(File('lib/l10n/app_tl.arb').readAsStringSync())
          as Map<String, dynamic>;
      final cebMap = jsonDecode(File('lib/l10n/app_ceb.arb').readAsStringSync())
          as Map<String, dynamic>;

      final enKeys = enMap.keys.where((k) => !k.startsWith('@')).toSet();
      final tlKeys = tlMap.keys.where((k) => !k.startsWith('@')).toSet();
      final cebKeys = cebMap.keys.where((k) => !k.startsWith('@')).toSet();

      expect(enKeys.length, greaterThanOrEqualTo(70));
      expect(tlKeys, equals(enKeys),
          reason: 'Tagalog keys must match English keys exactly');
      expect(cebKeys, equals(enKeys),
          reason: 'Cebuano keys must match English keys exactly');
    });

    test('placeholders are consistent across locales', () {
      final enMap = jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
          as Map<String, dynamic>;
      final tlMap = jsonDecode(File('lib/l10n/app_tl.arb').readAsStringSync())
          as Map<String, dynamic>;
      final cebMap = jsonDecode(File('lib/l10n/app_ceb.arb').readAsStringSync())
          as Map<String, dynamic>;

      final placeholderSpecs = <String, String>{
        'incomingCallTriggersIn': '{seconds}',
        'armEscapeCall': '{seconds}',
        'cancelCountdown': '{seconds}',
        'callerDeleteConfirmBody': '{name}',
        'semanticsDialDigit': '{digit}',
      };
      for (final entry in placeholderSpecs.entries) {
        final key = entry.key;
        final placeholder = entry.value;
        expect(enMap[key], contains(placeholder),
            reason: 'English $key must contain $placeholder');
        expect(tlMap[key], contains(placeholder),
            reason: 'Tagalog $key must contain $placeholder');
        expect(cebMap[key], contains(placeholder),
            reason: 'Cebuano $key must contain $placeholder');
      }

      expect(cebMap['setupVoicePanicked'], 'TINGOG: NATARANTA');
    });

    test('Cebuano custom delay and Tagalog/Cebuano labels are consistent', () {
      final enMap = jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
          as Map<String, dynamic>;
      final tlMap = jsonDecode(File('lib/l10n/app_tl.arb').readAsStringSync())
          as Map<String, dynamic>;
      final cebMap = jsonDecode(File('lib/l10n/app_ceb.arb').readAsStringSync())
          as Map<String, dynamic>;

      expect(cebMap['setupDelayCustom'], 'Pinasahi');
      expect(cebMap['setupDelayCustom'], isNot('Pasahon'));

      expect(enMap['keypad'], 'Keypad');
      expect(tlMap['keypad'], 'Keypad');
      expect(cebMap['keypad'], 'Keypad');

      expect(enMap['speaker'], 'Speaker');
      expect(tlMap['speaker'], 'Speaker');
      expect(cebMap['speaker'], 'Speaker');
    });

    test('Task 5 ARB keys exist across English, Tagalog, and Cebuano', () {
      final enMap = jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
          as Map<String, dynamic>;
      final tlMap = jsonDecode(File('lib/l10n/app_tl.arb').readAsStringSync())
          as Map<String, dynamic>;
      final cebMap = jsonDecode(File('lib/l10n/app_ceb.arb').readAsStringSync())
          as Map<String, dynamic>;

      const requiredKeys = [
        'countdownBannerBrand',
        'countdownBannerStealth',
        'customCallerSaveFailed',
        'unitSecondsShort',
        'unitMinutesShort',
        'voiceOpenSettings',
        'voiceNameRequired',
        'setupClearRecordedVoice',
        'easterEggRelMarites',
        'easterEggRelLechon',
        'easterEggRelTraffic',
      ];

      for (final key in requiredKeys) {
        expect(enMap[key], isA<String>(), reason: 'en missing $key');
        expect((enMap[key] as String).trim(), isNotEmpty);
        expect(tlMap[key], isA<String>(), reason: 'tl missing $key');
        expect((tlMap[key] as String).trim(), isNotEmpty);
        expect(cebMap[key], isA<String>(), reason: 'ceb missing $key');
        expect((cebMap[key] as String).trim(), isNotEmpty);
      }

      expect(enMap['countdownBannerBrand'], 'PHANTOM EXIT');
      expect(tlMap['countdownBannerBrand'], 'PHANTOM EXIT');
      expect(cebMap['countdownBannerBrand'], 'PHANTOM EXIT');
      expect(enMap['countdownBannerStealth'], 'STEALTH ACTIVE');
      expect(tlMap['countdownBannerStealth'], 'AKTIBO ANG STEALTH');
      expect(cebMap['countdownBannerStealth'], 'AKTIBO ANG STEALTH');
    });

    test(
        'screens do not leave hardcoded English literals without AppLocalizations',
        () {
      final countdownSource =
          File('lib/screens/countdown_screen.dart').readAsStringSync();
      final stealthSource =
          File('lib/screens/stealth_trigger.dart').readAsStringSync();
      final voiceSource = File('lib/screens/voice_script_manager_screen.dart')
          .readAsStringSync();

      expect(countdownSource, contains('l10n?.countdownStandingBy'));
      expect(countdownSource, contains('l10n?.countdownSilent'));
      expect(countdownSource, contains('l10n?.countdownKeepOpen'));
      expect(countdownSource, isNot(contains('PHANTOM EXIT')));
      expect(countdownSource, isNot(contains('STEALTH ACTIVE')));

      expect(stealthSource, contains('l10n?.customCallerSaveFailed'));
      expect(
        stealthSource,
        isNot(contains(": 'Could not save caller. Please try again.'")),
      );
      expect(stealthSource, contains('l10n?.setupClearRecordedVoice'));
      expect(stealthSource, isNot(contains("const Text('Clear')")));
      expect(stealthSource, contains('l10n?.unitSecondsShort'));
      expect(stealthSource, contains('l10n?.unitMinutesShort'));
      expect(stealthSource, contains('l10n?.personaLandlord'));
      expect(stealthSource, contains('l10n?.personaOffice'));
      expect(stealthSource, contains('l10n?.easterEggRelMarites'));
      expect(stealthSource, contains('l10n?.easterEggRelLechon'));
      expect(stealthSource, contains('l10n?.easterEggRelTraffic'));

      expect(voiceSource, contains('l10n?.voiceOpenSettings'));
      expect(voiceSource, isNot(contains("const Text('Open Settings')")));
      expect(voiceSource, contains('l10n?.voiceNameRequired'));
      expect(
        voiceSource,
        isNot(
          contains("emptyNameError: 'Please enter a name for this recording.'"),
        ),
      );
    });
  });

  group('Phase 7 — Locale Selection, Resolution & Fallback', () {
    test('supportedLocales contains ceb, en, and tl', () {
      final codes =
          AppLocalizations.supportedLocales.map((l) => l.languageCode).toSet();
      expect(codes, containsAll(['ceb', 'en', 'tl']));
    });

    test('CallProvider handles valid and unsupported locales safely', () {
      final provider = CallProvider(audioService: _MockAudioService());
      expect(provider.currentLocale.languageCode, 'en');

      provider.setLocale(const Locale('tl'));
      expect(provider.currentLocale.languageCode, 'tl');

      provider.setLocale(const Locale('ceb'));
      expect(provider.currentLocale.languageCode, 'ceb');

      // Unsupported locale safely falls back to English
      provider.setLocale(const Locale('fr'));
      expect(provider.currentLocale.languageCode, 'en');

      provider.setLocale(const Locale('ja'));
      expect(provider.currentLocale.languageCode, 'en');

      provider.dispose();
    });

    testWidgets('unsupported device locale resolves to English fallback',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fr', 'FR'),
          supportedLocales: AppLocalizations.supportedLocales,
          localeResolutionCallback: (deviceLocale, supportedLocales) {
            if (deviceLocale != null) {
              for (final supportedLocale in supportedLocales) {
                if (supportedLocale.languageCode == deviceLocale.languageCode) {
                  return supportedLocale;
                }
              }
            }
            return const Locale('en');
          },
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Builder(
            builder: (context) {
              final l10n = AppLocalizations.of(context)!;
              return Text(l10n.setupTitle);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Set your exit'), findsOneWidget);
    });

    testWidgets('GhostBusterApp starts cleanly with default English locale',
        (tester) async {
      final provider = CallProvider(audioService: _MockAudioService());
      await tester.pumpWidget(GhostBusterApp(provider: provider));
      await tester.pumpAndSettle();

      // Setup screen marker (the "Set your exit" heading was removed from the UI).
      expect(find.text('ARM STEALTH MODE'), findsOneWidget);

      provider.dispose();
    });
  });

  group('Phase 7 — Multi-Locale Screen Rendering', () {
    for (final locale in [
      const Locale('en'),
      const Locale('tl'),
      const Locale('ceb')
    ]) {
      final code = locale.languageCode;

      testWidgets('StealthTriggerScreen renders in $code without layout errors',
          (tester) async {
        await tester.pumpWidget(
            _buildLocalizedScreen(const StealthTriggerScreen(), locale));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(StealthTriggerScreen), findsOneWidget);
      });

      testWidgets('CountdownScreen renders in $code without layout errors',
          (tester) async {
        await tester.pumpWidget(
          _buildLocalizedScreen(
            CountdownScreen(
              delaySeconds: 30,
              onCancel: () {},
              onPreviewIncoming: () {},
            ),
            locale,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(CountdownScreen), findsOneWidget);
      });

      testWidgets('IncomingCallScreen renders in $code without layout errors',
          (tester) async {
        await tester.pumpWidget(
          _buildLocalizedScreen(
            IncomingCallScreen(
              onAnswer: () {},
              onDecline: () {},
            ),
            locale,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(IncomingCallScreen), findsOneWidget);
      });

      testWidgets('ActiveCallScreen renders in $code without layout errors',
          (tester) async {
        await tester.pumpWidget(
          _buildLocalizedScreen(
            ActiveCallScreen(
              script: 'Test dialogue script',
              onEndCall: () {},
            ),
            locale,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(ActiveCallScreen), findsOneWidget);
      });

      testWidgets('CallEndedScreen renders in $code without layout errors',
          (tester) async {
        await tester.pumpWidget(
          _buildLocalizedScreen(
            CallEndedScreen(onReturnToSetup: () {}),
            locale,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(CallEndedScreen), findsOneWidget);
      });
    }

    testWidgets(
        'StealthTriggerScreen renders cleanly on compact 320x568 screen in Tagalog and Cebuano',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      for (final locale in [const Locale('tl'), const Locale('ceb')]) {
        await tester.pumpWidget(
            _buildLocalizedScreen(const StealthTriggerScreen(), locale));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(StealthTriggerScreen), findsOneWidget);
      }
    });

    testWidgets(
        'CountdownScreen renders localized calm status across en, tl, and ceb',
        (tester) async {
      final expectedStandingBy = {
        'en': 'Standing by...',
        'tl': 'Nakaantabay...',
        'ceb': 'Naghulat...',
      };
      for (final entry in expectedStandingBy.entries) {
        await tester.pumpWidget(
          _buildLocalizedScreen(
            CountdownScreen(
              delaySeconds: 30,
              onCancel: () {},
              onPreviewIncoming: () {},
            ),
            Locale(entry.key),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text(entry.value), findsOneWidget);
        expect(find.textContaining('PHANTOM EXIT'), findsNothing);
      }
    });

    testWidgets(
        'StealthTriggerScreen renders localized delay units, empty caller state, and Easter Egg relationships across en, tl, and ceb',
        (tester) async {
      final expectedClear = {
        'en': 'Clear',
        'tl': 'Alisin',
        'ceb': 'Tangtanga',
      };
      final expectedCustomDelay = {
        'en': 'Custom · 45 sec',
        'tl': 'Pasadya · 45 seg',
        'ceb': 'Pinasahi · 45 seg',
      };
      final expectedLandlord = {
        'en': 'Landlord (Maintenance)',
        'tl': 'May-ari ng Bahay (Maintenance)',
        'ceb': 'Tag-iya sa Balay (Maintenance)',
      };
      final expectedOffice = {
        'en': 'Office Dispatch',
        'tl': 'Opisina / Dispatch',
        'ceb': 'Opisina / Dispatch',
      };
      final expectedMaritesRel = {
        'en': 'Neighborhood Intel',
        'tl': 'Balitang Barangay',
        'ceb': 'Balita sa Silong',
      };
      final expectedLechonRel = {
        'en': 'Cebu Priority',
        'tl': 'Prayoridad sa Cebu',
        'ceb': 'Prayoridad sa Sugbo',
      };
      final expectedTrafficRel = {
        'en': 'Banilad Gridlock',
        'tl': 'Trapiko sa Banilad',
        'ceb': 'Trapiko sa Banilad',
      };

      for (final code in ['en', 'tl', 'ceb']) {
        final provider = CallProvider(
          audioService: _MockAudioService(),
          assetProbe: (_) async => true,
        );
        addTearDown(provider.dispose);
        provider.setLocale(Locale(code));
        provider.setDelaySeconds(45);
        provider.selectRecordedVoice(
          scenarioId: 'rec_1',
          filePath: '/tmp/rec_1.m4a',
        );
        provider.unlockEasterEgg();

        await tester.pumpWidget(
          ChangeNotifierProvider<CallProvider>.value(
            value: provider,
            child: _buildLocalizedScreen(
              const StealthTriggerScreen(),
              Locale(code),
              key: ValueKey<String>('stealth_$code'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(expectedClear[code]!), findsOneWidget);
        expect(find.text(expectedCustomDelay[code]!), findsOneWidget);

        final l10n = AppLocalizations.of(
          tester.element(find.byType(StealthTriggerScreen)),
        )!;
        expect(find.text(l10n.setupNoCallerSelected), findsOneWidget);
        final semantics = tester.ensureSemantics();
        try {
          final callerCard = find.bySemanticsLabel(
            RegExp('^${RegExp.escape(l10n.setupChooseCaller)}'),
          );
          await tester.ensureVisible(callerCard);
          await tester.tap(callerCard);
          await tester.pumpAndSettle();

          expect(find.text(expectedLandlord[code]!), findsNothing);
          expect(find.text(expectedOffice[code]!), findsNothing);
          expect(
            find.textContaining(expectedMaritesRel[code]!),
            findsOneWidget,
          );
          expect(
            find.textContaining(expectedLechonRel[code]!),
            findsOneWidget,
          );
          expect(
            find.textContaining(expectedTrafficRel[code]!),
            findsOneWidget,
          );
        } finally {
          semantics.dispose();
        }
      }
    });

    testWidgets(
        'VoiceScriptManagerScreen localizes Open Settings CTA and empty name error across en, tl, and ceb',
        (tester) async {
      final expectedOpenSettings = {
        'en': 'Open Settings',
        'tl': 'Buksan ang Settings',
        'ceb': 'Ablihi ang Settings',
      };
      final expectedNameError = {
        'en': 'Please enter a name for this recording.',
        'tl': 'Maglagay ng pangalan para sa recording na ito.',
        'ceb': 'Palihug isulat ang ngalan niini nga recording.',
      };
      final expectedCreate = {
        'en': 'Create Recording',
        'tl': 'Gumawa ng Recording',
        'ceb': 'Paghimo og Recording',
      };

      for (final code in ['en', 'tl', 'ceb']) {
        final recorder = FakeVoiceRecorder()
          ..permission = MicPermissionStatus.permanentlyDenied;
        final store = VoiceScenarioStore(
          backend: InMemoryMetadataBackend(),
          storage: FakeRecordingFileStorage(),
        );
        final audio = RecordingAudioService();
        final controller = VoiceScriptManagerController(
          recorder: recorder,
          store: store,
          audio: audio,
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _buildLocalizedScreen(
            VoiceScriptManagerScreen(
              key: ValueKey<String>(code),
              controller: controller,
              onOpenSettings: () async => true,
            ),
            Locale(code),
            key: ValueKey<String>('voice_app_$code'),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text(expectedCreate[code]!));
        await tester.pumpAndSettle();

        expect(find.text(expectedOpenSettings[code]!), findsOneWidget);

        recorder.permission = MicPermissionStatus.granted;
        await tester.runAsync(() => controller.startRecording());
        await tester.runAsync(() => controller.stopRecording());
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.save_rounded));
        await tester.pumpAndSettle();

        await tester.tap(find.byType(FilledButton).last);
        await tester.pump();
        expect(find.text(expectedNameError[code]!), findsOneWidget);

        Navigator.of(tester.element(find.byType(FilledButton).last)).pop();
        await tester.pumpAndSettle();
      }
    });

    testWidgets(
        'CountdownScreen and StealthTriggerScreen render at 320x568 @ 2.0x with zero overflow in en, tl, and ceb',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      for (final code in ['en', 'tl', 'ceb']) {
        final provider = CallProvider(
          audioService: _MockAudioService(),
          assetProbe: (_) async => true,
        );
        addTearDown(provider.dispose);
        provider.setLocale(Locale(code));
        provider.setDelaySeconds(90);
        provider.selectRecordedVoice(
          scenarioId: 'rec_1',
          filePath: '/tmp/rec_1.m4a',
        );
        provider.unlockEasterEgg();

        await tester.pumpWidget(
          ChangeNotifierProvider<CallProvider>.value(
            value: provider,
            child: _buildLocalizedScreen(
              const StealthTriggerScreen(),
              Locale(code),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          _buildLocalizedScreen(
            CountdownScreen(
              delaySeconds: 90,
              remainingSeconds: 45,
              onCancel: () {},
              onPreviewIncoming: () {},
            ),
            Locale(code),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('Phase 7 — Asset Path Validation & Safe Audio Fallbacks', () {
    test('asset directories exist and contain documentation README files', () {
      final audioDir = Directory('assets/audio');
      final fontsDir = Directory('assets/fonts');

      expect(audioDir.existsSync(), isTrue, reason: 'assets/audio must exist');
      expect(fontsDir.existsSync(), isTrue, reason: 'assets/fonts must exist');

      final audioReadme = File('assets/audio/README.md');
      final fontsReadme = File('assets/fonts/README.md');
      expect(audioReadme.existsSync(), isTrue,
          reason: 'assets/audio/README.md must exist');
      expect(fontsReadme.existsSync(), isTrue,
          reason: 'assets/fonts/README.md must exist');
    });

    test(
        'AudioService handles missing binary audio assets safely without throwing',
        () async {
      final audioService = AudioService.custom(enableHardware: false);
      await audioService.initialize();

      // Attempting to play an unbundled/missing audio asset succeeds safely via fallback simulation
      await expectLater(
        audioService.playRingtone(
            assetPath: 'assets/audio/nonexistent_ringtone.mp3'),
        completes,
      );
      expect(audioService.isRingtonePlaying, isTrue);

      await expectLater(
        audioService.playPeerAudio('assets/audio/nonexistent_voice.mp3'),
        completes,
      );
      expect(audioService.isVoicePlaying, isTrue);

      await audioService.stopAll();
      expect(audioService.isPlaying, isFalse);
      await audioService.dispose();
    });

    test(
        'CallProvider rejects invalid delay boundaries and unknown scenarios safely',
        () {
      final provider = CallProvider(audioService: _MockAudioService());

      expect(provider.validateDelay(5), isFalse);
      expect(provider.validateDelay(10), isTrue);
      expect(provider.validateDelay(30), isTrue);
      expect(provider.validateDelay(180), isTrue);
      expect(provider.validateDelay(300), isFalse);

      // Attempting to set an invalid delay does not change the configured value
      final originalDelay = provider.delaySeconds;
      provider.setDelaySeconds(-10);
      expect(provider.delaySeconds, originalDelay);

      // Unsupported script language is rejected safely
      provider.setScriptLanguage('unsupported_lang');
      expect(provider.languageCode, 'en');

      provider.dispose();
    });
  });
}
