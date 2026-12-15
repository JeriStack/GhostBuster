import 'dart:convert';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_client/l10n/app_localizations.dart';
import 'package:frontend_client/main.dart';
import 'package:frontend_client/models/call_state.dart';
import 'package:frontend_client/providers/call_provider.dart';
import 'package:frontend_client/providers/voice_script_manager_controller.dart';
import 'package:frontend_client/screens/active_call_ui.dart';
import 'package:frontend_client/screens/call_ended_screen.dart';
import 'package:frontend_client/screens/countdown_screen.dart';
import 'package:frontend_client/screens/incoming_call_ui.dart';
import 'package:frontend_client/screens/stealth_trigger.dart';
import 'package:frontend_client/screens/voice_script_manager_screen.dart';
import 'package:frontend_client/services/audio_service.dart';
import 'package:frontend_client/services/device_services.dart';
import 'package:frontend_client/services/voice_scenario_store.dart';
import 'package:frontend_client/theme/app_theme.dart';
import 'package:frontend_client/widgets/call_screen_components.dart';
import 'package:frontend_client/widgets/dial_pad_button.dart';
import 'package:frontend_client/widgets/ghost_logo.dart';
import 'package:frontend_client/widgets/slide_button.dart';
import 'package:provider/provider.dart';

import 'helpers/audio_fakes.dart';
import 'helpers/real_fonts.dart';
import 'helpers/voice_fakes.dart';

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

Future<bool> _allFilesPresent(String _) async => true;

void main() {
  group('Quiet Utility Theme & GhostPalette', () {
    test('GhostPalette.dark exposes exact Matte Obsidian tokens', () {
      const p = GhostPalette.dark;
      expect(p.background, const Color(0xFF0B0D0F));
      expect(p.surface, const Color(0xFF15181B));
      expect(p.surfaceRaised, const Color(0xFF1D2126));
      expect(p.field, const Color(0xFF1B1F24));
      expect(p.border, const Color(0xFF262B31));
      expect(p.accent, const Color(0xFF34C759));
      expect(p.onAccent, const Color(0xFF061A0C));
      expect(p.textPrimary, const Color(0xFFF4F6F8));
      expect(p.muted, const Color(0xFF9099A3));
      expect(p.subtle, const Color(0xFF6B747E));
      expect(p.hint, const Color(0xFF6B747E));
      expect(p.selectedFill, const Color(0xFF1A2E20));
      expect(p.avatarFill, const Color(0xFF20262C));
      expect(p.avatarIcon, const Color(0xFFD4DCE4));
      expect(p.warning, const Color(0xFFE5A038));
      expect(p.warningSurface, const Color(0xFF261E12));
      expect(p.warningText, const Color(0xFFF5DCB0));
      expect(p.danger, const Color(0xFFEA4335));
      expect(p.amber, const Color(0xFFF5B041));
      expect(p.logoGlow, Colors.transparent);
    });

    test('GhostPalette.light exposes exact Crisp Paper tokens', () {
      const p = GhostPalette.light;
      expect(p.background, const Color(0xFFF3F4F6));
      expect(p.surface, const Color(0xFFFFFFFF));
      expect(p.surfaceRaised, const Color(0xFFEAEDF0));
      expect(p.field, const Color(0xFFF7F8FA));
      expect(p.border, const Color(0xFFDFE3E8));
      expect(p.accent, const Color(0xFF1B7F42));
      expect(p.onAccent, Colors.white);
      expect(p.textPrimary, const Color(0xFF111418));
      expect(p.muted, const Color(0xFF555F6B));
      expect(p.subtle, const Color(0xFF687380));
      expect(p.hint, const Color(0xFF76818E));
      expect(p.selectedFill, const Color(0xFFE4F4EA));
      expect(p.avatarFill, const Color(0xFFE7ECEF));
      expect(p.avatarIcon, const Color(0xFF1B7F42));
      expect(p.warning, const Color(0xFF9A5500));
      expect(p.warningSurface, const Color(0xFFFFF4E5));
      expect(p.warningText, const Color(0xFF5E3700));
      expect(p.danger, const Color(0xFFD93025));
      expect(p.amber, const Color(0xFFA66D00));
      expect(p.logoGlow, Colors.transparent);
    });

    test('GhostTheme dark and light match Quiet Utility palette tokens', () {
      final dark = GhostTheme.dark();
      expect(dark.colorScheme.primary, GhostPalette.dark.accent);
      expect(dark.colorScheme.onPrimary, GhostPalette.dark.onAccent);
      expect(dark.colorScheme.surface, GhostPalette.dark.surface);
      expect(dark.colorScheme.error, GhostPalette.dark.danger);
      expect(dark.scaffoldBackgroundColor, GhostPalette.dark.background);

      final light = GhostTheme.light();
      expect(light.colorScheme.primary, GhostPalette.light.accent);
      expect(light.colorScheme.onPrimary, GhostPalette.light.onAccent);
      expect(light.colorScheme.surface, GhostPalette.light.surface);
      expect(light.colorScheme.error, GhostPalette.light.danger);
      expect(light.scaffoldBackgroundColor, GhostPalette.light.background);
    });
  });

  group('Flat GhostLogo', () {
    testWidgets('renders cleanly in dark and light themes with compatible args',
        (tester) async {
      for (final theme in [GhostTheme.dark(), GhostTheme.light()]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: const Scaffold(
              body: Column(
                children: [
                  GhostLogo(),
                  GhostLogo(
                    width: 48,
                    color: Colors.green,
                    eyeColor: Colors.black,
                    glowColor: Colors.transparent,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(GhostLogo), findsNWidgets(2));
      }
    });

    test('ghost_logo.dart contains no blur glow or linear gradient shader', () {
      final source = File('lib/widgets/ghost_logo.dart').readAsStringSync();
      expect(source, isNot(contains('MaskFilter.blur')));
      expect(source, isNot(contains('LinearGradient')));
    });
  });

  group('CallSession & CallProvider selectedVoiceScenarioName sync', () {
    test('CallSession stores and clears selectedVoiceScenarioName', () {
      const initial = CallSession();
      expect(initial.selectedVoiceScenarioName, isNull);

      final selected = initial.copyWith(
        selectedVoiceScenarioId: 's1',
        selectedVoiceFilePath: '/tmp/s1.m4a',
        selectedVoiceScenarioName: 'Boss Urgency',
      );
      expect(selected.selectedVoiceScenarioName, 'Boss Urgency');

      final cleared = selected.copyWith(clearSelectedVoice: true);
      expect(cleared.selectedVoiceScenarioId, isNull);
      expect(cleared.selectedVoiceFilePath, isNull);
      expect(cleared.selectedVoiceScenarioName, isNull);
    });

    test('selectRecordedVoice trims name, handles blanks, and clears on switch',
        () {
      final provider = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _NoOpScreenWake(),
        assetProbe: _allAssetsPresent,
        fileExistsProbe: _allFilesPresent,
        vibrationController: _NoOpVibration(),
      );
      addTearDown(provider.dispose);

      var notifications = 0;
      provider.addListener(() => notifications++);

      expect(provider.selectedVoiceScenarioName, isNull);

      provider.selectRecordedVoice(
        scenarioId: 's1',
        filePath: '/tmp/s1.m4a',
        scenarioName: '  Morning excuse  ',
      );
      expect(provider.selectedVoiceScenarioId, 's1');
      expect(provider.selectedVoiceFilePath, '/tmp/s1.m4a');
      expect(provider.selectedVoiceScenarioName, 'Morning excuse');
      expect(notifications, 1);

      // Re-selecting identical ID, path, and trimmed name is a no-op.
      provider.selectRecordedVoice(
        scenarioId: 's1',
        filePath: '/tmp/s1.m4a',
        scenarioName: 'Morning excuse',
      );
      expect(notifications, 1);

      // Re-selecting same ID and path with updated name notifies.
      provider.selectRecordedVoice(
        scenarioId: 's1',
        filePath: '/tmp/s1.m4a',
        scenarioName: 'Evening excuse',
      );
      expect(provider.selectedVoiceScenarioName, 'Evening excuse');
      expect(notifications, 2);

      // Switching to another clip without a name clears the previous name.
      provider.selectRecordedVoice(
        scenarioId: 's2',
        filePath: '/tmp/s2.m4a',
      );
      expect(provider.selectedVoiceScenarioId, 's2');
      expect(provider.selectedVoiceScenarioName, isNull);
      expect(notifications, 3);

      // Blank name is normalized to null.
      provider.selectRecordedVoice(
        scenarioId: 's3',
        filePath: '/tmp/s3.m4a',
        scenarioName: '   ',
      );
      expect(provider.selectedVoiceScenarioId, 's3');
      expect(provider.selectedVoiceScenarioName, isNull);
      expect(notifications, 4);

      // Clearing selection clears name as well.
      provider.selectRecordedVoice(
        scenarioId: 's3',
        filePath: '/tmp/s3.m4a',
        scenarioName: 'Clip 3',
      );
      expect(provider.selectedVoiceScenarioName, 'Clip 3');
      provider.clearRecordedVoice();
      expect(provider.selectedVoiceScenarioId, isNull);
      expect(provider.selectedVoiceFilePath, isNull);
      expect(provider.selectedVoiceScenarioName, isNull);
    });

    test('updateRecordedVoiceName enforces ID match, non-blank, and edit state',
        () {
      fakeAsync((async) {
        final provider = CallProvider(
          audioService: RecordingAudioService(),
          screenWake: _NoOpScreenWake(),
          assetProbe: _allAssetsPresent,
          fileExistsProbe: _allFilesPresent,
          vibrationController: _NoOpVibration(),
        );
        addTearDown(provider.dispose);

        provider.selectRecordedVoice(
          scenarioId: 's1',
          filePath: '/tmp/s1.m4a',
          scenarioName: 'Initial Name',
        );
        async.flushMicrotasks();

        var notifications = 0;
        provider.addListener(() => notifications++);

        // Non-matching ID is ignored.
        provider.updateRecordedVoiceName('s2', 'Other Name');
        expect(provider.selectedVoiceScenarioName, 'Initial Name');
        expect(notifications, 0);

        // Blank name is ignored.
        provider.updateRecordedVoiceName('s1', '   ');
        expect(provider.selectedVoiceScenarioName, 'Initial Name');
        expect(notifications, 0);

        // Unchanged (after trim) name is ignored.
        provider.updateRecordedVoiceName('s1', '  Initial Name  ');
        expect(provider.selectedVoiceScenarioName, 'Initial Name');
        expect(notifications, 0);

        // Matching ID and new non-blank name updates and notifies.
        provider.updateRecordedVoiceName('s1', '  Renamed Clip  ');
        expect(provider.selectedVoiceScenarioName, 'Renamed Clip');
        expect(notifications, 1);

        // Guarded mid-simulation (countdown, ringing, active).
        provider.startCountdown(delaySeconds: 10);
        provider.updateRecordedVoiceName('s1', 'During Countdown');
        expect(provider.selectedVoiceScenarioName, 'Renamed Clip');

        async.elapse(const Duration(seconds: 10));
        expect(provider.state, CallLifecycleState.ringing);
        provider.updateRecordedVoiceName('s1', 'During Ringing');
        expect(provider.selectedVoiceScenarioName, 'Renamed Clip');

        provider.answerCall();
        expect(provider.state, CallLifecycleState.active);
        provider.updateRecordedVoiceName('s1', 'During Active');
        expect(provider.selectedVoiceScenarioName, 'Renamed Clip');

        provider.endCall();
      });
    });
  });

  group('Quiet Utility ARB keys & AppLocalizations', () {
    test('ARB files have 203 keys at 100% parity', () {
      final enMap = jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
          as Map<String, dynamic>;
      final tlMap = jsonDecode(File('lib/l10n/app_tl.arb').readAsStringSync())
          as Map<String, dynamic>;
      final cebMap = jsonDecode(File('lib/l10n/app_ceb.arb').readAsStringSync())
          as Map<String, dynamic>;

      final enKeys = enMap.keys.where((k) => !k.startsWith('@')).toSet();
      final tlKeys = tlMap.keys.where((k) => !k.startsWith('@')).toSet();
      final cebKeys = cebMap.keys.where((k) => !k.startsWith('@')).toSet();

      expect(enKeys.length, 203);
      expect(tlKeys, equals(enKeys));
      expect(cebKeys, equals(enKeys));
    });

    testWidgets(
        'AppLocalizations exposes answer, activeCallMutedStatus, and updated setupAudioMissingVoice across en, tl, ceb',
        (tester) async {
      final expected = <String, Map<String, String>>{
        'en': {
          'answer': 'Answer',
          'muted': 'Muted',
          'missingVoice':
              'No voice recording selected yet. Record a short clip so you hear a real voice when you answer.',
        },
        'tl': {
          'answer': 'Sagutin',
          'muted': 'Naka-mute',
          'missingVoice':
              'Wala pang napiling voice recording. Mag-record ng maikling clip para may maririnig kang totoong boses pagkasagot mo.',
        },
        'ceb': {
          'answer': 'Tubaga',
          'muted': 'Naka-mute',
          'missingVoice':
              'Wala pay napiling voice recording. Pag-record og mubo nga clip aron naa kay madungog nga tinuod nga tingog inig tubag nimo.',
        },
      };

      for (final entry in expected.entries) {
        late AppLocalizations l10n;
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(entry.key),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              FallbackMaterialLocalizationsDelegate(),
              FallbackCupertinoLocalizationsDelegate(),
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Builder(
              builder: (context) {
                l10n = AppLocalizations.of(context)!;
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(l10n.answer, entry.value['answer']);
        expect(l10n.activeCallMutedStatus, entry.value['muted']);
        expect(l10n.setupAudioMissingVoice, entry.value['missingVoice']);
        expect(
          l10n.setupAudioMissingVoice.toLowerCase(),
          isNot(contains('on-screen script')),
        );
      }
    });
  });

  group('Task 2 — Quiet Utility Setup Screen (StealthTriggerScreen)', () {
    setUpAll(() async {
      expect(await loadSdkRoboto(), isTrue);
    });

    CallProvider makeProvider({
      AudioServiceBase? audio,
      AssetProbe? assetProbe,
    }) {
      return CallProvider(
        audioService: audio ?? RecordingAudioService(),
        screenWake: _NoOpScreenWake(),
        assetProbe: assetProbe ?? _allAssetsPresent,
        fileExistsProbe: _allFilesPresent,
        vibrationController: _NoOpVibration(),
      );
    }

    Future<void> pumpSetup(
      WidgetTester tester, {
      required CallProvider provider,
      ThemeController? themeController,
      Locale? locale,
      AudioServiceBase? audioService,
      VoiceScriptManagerController Function()? voiceManagerControllerFactory,
    }) async {
      final controller =
          themeController ?? ThemeController(initialMode: ThemeMode.dark);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<CallProvider>.value(value: provider),
            ChangeNotifierProvider<ThemeController>.value(value: controller),
          ],
          child: Consumer2<CallProvider, ThemeController>(
            builder: (context, call, theme, _) => MaterialApp(
              locale: locale ?? call.localeOverride ?? const Locale('en'),
              theme: GhostTheme.light(),
              darkTheme: GhostTheme.dark(),
              themeMode: theme.mode,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                FallbackMaterialLocalizationsDelegate(),
                FallbackCupertinoLocalizationsDelegate(),
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: StealthTriggerScreen(
                audioService: audioService,
                voiceManagerControllerFactory: voiceManagerControllerFactory,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
        'removes Situation, Voice Script, Script Language, Call Skin, and Bell MT',
        (tester) async {
      final provider = makeProvider();
      addTearDown(provider.dispose);

      await pumpSetup(tester, provider: provider);

      expect(find.text('SITUATION / EVENT'), findsNothing);
      expect(find.text('VOICE SCRIPT'), findsNothing);
      expect(find.text('Generate with AI'), findsNothing);
      expect(find.text('Write my own'), findsNothing);
      expect(find.text('SCRIPT LANGUAGE'), findsNothing);
      expect(find.text('Call screen style'), findsNothing);
      expect(find.byKey(const Key('call_skin_chip_android')), findsNothing);
      expect(find.byKey(const Key('call_skin_chip_ios')), findsNothing);
      expect(find.byKey(const Key('call_skin_chip_ghostbuster')), findsNothing);
      expect(find.text('PREVIEW'), findsNothing);

      // Zero Bell MT fontFamily anywhere in the widget tree or source file.
      final setupContext = tester.element(find.byType(StealthTriggerScreen));
      final theme = Theme.of(setupContext);
      expect(theme.textTheme.bodyMedium?.fontFamily, isNot('Bell MT'));
      final source =
          File('lib/screens/stealth_trigger.dart').readAsStringSync();
      expect(source, isNot(contains('Bell MT')));

      // Compact header displays GhostBuster wordmark and 26px logo.
      expect(find.text('GhostBuster'), findsOneWidget);
      final logo = tester.widget<GhostLogo>(find.byType(GhostLogo));
      expect(logo.width, 26);
    });

    testWidgets(
        'pinned bottom dock keeps Arm and Stealth Blackout visible at 360x800 without scrolling',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final provider = makeProvider();
      addTearDown(provider.dispose);

      await pumpSetup(tester, provider: provider);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.bottomNavigationBar, isNotNull);

      final armFinder = find.text('ARM STEALTH MODE');
      final blackoutFinder = find.byKey(const Key('stealth_blackout_button'));
      expect(armFinder, findsOneWidget);
      expect(blackoutFinder, findsOneWidget);

      // Both dock controls are strictly within the initial 800px viewport.
      final armRect = tester.getRect(armFinder);
      final blackoutRect = tester.getRect(blackoutFinder);
      expect(armRect.top, greaterThanOrEqualTo(0));
      expect(armRect.bottom, lessThanOrEqualTo(800));
      expect(blackoutRect.top, greaterThanOrEqualTo(0));
      expect(blackoutRect.bottom, lessThanOrEqualTo(800));
      expect(blackoutRect.width, greaterThanOrEqualTo(48));
      expect(blackoutRect.height, greaterThanOrEqualTo(48));

      final armButton = find.ancestor(
        of: armFinder,
        matching: find.byType(FilledButton),
      );
      expect(tester.getSize(armButton).height, greaterThanOrEqualTo(52));
    });

    for (final code in ['en', 'tl', 'ceb']) {
      testWidgets(
          'renders pinned dock and all Setup sections with zero overflow at 320x568 @ 2.0x in $code',
          (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final provider = makeProvider(assetProbe: (_) async => false);
        provider.unlockEasterEgg();
        provider.selectRecordedVoice(
          scenarioId: 'rec_1',
          filePath: '/tmp/mom.m4a',
          scenarioName: 'Mom Call',
        );
        addTearDown(provider.dispose);

        await pumpSetup(tester, provider: provider, locale: Locale(code));
        expect(tester.takeException(), isNull, reason: 'initial render $code');

        final blackoutFinder = find.byKey(const Key('stealth_blackout_button'));
        expect(blackoutFinder, findsOneWidget);
        expect(tester.getRect(blackoutFinder).bottom, lessThanOrEqualTo(568));

        for (final key in const [
          Key('ringtone_preview_button'),
          Key('clear_recorded_voice_button'),
          Key('easter_egg_pack_switch'),
          Key('ringing_timeout_chip_0'),
          Key('auto_end_voice_switch'),
        ]) {
          final finder = find.byKey(key);
          expect(finder, findsOneWidget, reason: '$key in $code');
          await tester.ensureVisible(finder);
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '$key scroll $code');
        }
      });
    }

    testWidgets(
        'header Language & 3-option Theme pickers meet >=48dp touch targets and keep readable dock contrast',
        (tester) async {
      final provider = makeProvider();
      final themeController = ThemeController(initialMode: ThemeMode.system);
      addTearDown(provider.dispose);
      addTearDown(themeController.dispose);

      await pumpSetup(
        tester,
        provider: provider,
        themeController: themeController,
      );

      final langBtn = find.byTooltip('Language');
      final themeBtn = find.byTooltip('Theme');
      expect(langBtn, findsOneWidget);
      expect(themeBtn, findsOneWidget);
      expect(tester.getSize(langBtn).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(langBtn).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(themeBtn).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(themeBtn).height, greaterThanOrEqualTo(48));

      // System mode uses outlined brightness_auto icon.
      expect(find.byIcon(Icons.brightness_auto_outlined), findsOneWidget);

      // Switch to Light via 3-option picker.
      await tester.tap(themeBtn);
      await tester.pumpAndSettle();
      expect(find.text('Device setting'), findsOneWidget);
      expect(find.text('Light'), findsOneWidget);
      expect(find.text('Dark'), findsOneWidget);
      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      expect(themeController.mode, ThemeMode.light);
      expect(find.byIcon(Icons.light_mode_outlined), findsOneWidget);

      // Verify Light dock button uses GhostPalette.light.accent / onAccent.
      final lightArmBtn = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('ARM STEALTH MODE'),
          matching: find.byType(FilledButton),
        ),
      );
      expect(
        lightArmBtn.style?.backgroundColor?.resolve(<WidgetState>{}),
        GhostPalette.light.accent,
      );
      expect(
        lightArmBtn.style?.foregroundColor?.resolve(<WidgetState>{}),
        GhostPalette.light.onAccent,
      );

      // Switch to Dark via 3-option picker.
      await tester.tap(themeBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(themeController.mode, ThemeMode.dark);
      expect(find.byIcon(Icons.dark_mode_outlined), findsOneWidget);

      final darkArmBtn = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('ARM STEALTH MODE'),
          matching: find.byType(FilledButton),
        ),
      );
      expect(
        darkArmBtn.style?.backgroundColor?.resolve(<WidgetState>{}),
        GhostPalette.dark.accent,
      );
      expect(
        darkArmBtn.style?.foregroundColor?.resolve(<WidgetState>{}),
        GhostPalette.dark.onAccent,
      );

      // Language picker switches locale cleanly.
      await tester.tap(langBtn);
      await tester.pumpAndSettle();
      expect(find.text('Device language'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(find.text('Tagalog'), findsOneWidget);
      expect(find.text('Cebuano / Bisaya'), findsOneWidget);
      await tester.tap(find.text('Cebuano / Bisaya'));
      await tester.pumpAndSettle();
      expect(provider.localeOverride, const Locale('ceb'));
      expect(find.text('ANDAMA ANG TAGO NGA MODE'), findsOneWidget);
    });

    testWidgets(
        'displays selectedVoiceScenarioName in Audio group and Clear removes it',
        (tester) async {
      final provider = makeProvider();
      addTearDown(provider.dispose);

      await pumpSetup(tester, provider: provider);

      expect(find.text('Mom Call'), findsNothing);
      expect(
        find.byKey(const Key('clear_recorded_voice_button')),
        findsNothing,
      );

      provider.selectRecordedVoice(
        scenarioId: 'mom_1',
        filePath: '/tmp/mom_call.m4a',
        scenarioName: 'Mom Call',
      );
      await tester.pumpAndSettle();

      expect(find.text('Mom Call'), findsOneWidget);
      final clearBtn = find.byKey(const Key('clear_recorded_voice_button'));
      expect(clearBtn, findsOneWidget);
      expect(tester.getSize(clearBtn).height, greaterThanOrEqualTo(48));

      await tester.ensureVisible(clearBtn);
      await tester.tap(clearBtn);
      await tester.pumpAndSettle();

      expect(provider.usesRecordedVoice, isFalse);
      expect(provider.selectedVoiceScenarioName, isNull);
      expect(find.text('Mom Call'), findsNothing);
      expect(clearBtn, findsNothing);
    });

    testWidgets(
        'picking a recording from VoiceScriptManagerScreen passes scenarioName back to Setup',
        (tester) async {
      final audio = RecordingAudioService();
      final provider = makeProvider(audio: audio);
      addTearDown(provider.dispose);

      final backend = InMemoryMetadataBackend();
      final storage = FakeRecordingFileStorage()
        ..existing.add('/tmp/voice/boss.m4a');
      final store = VoiceScenarioStore(backend: backend, storage: storage);
      await store.upsert(
        makeScenario(
          id: 'boss_1',
          name: 'Boss Urgent',
          filePath: '/tmp/voice/boss.m4a',
        ),
      );

      await pumpSetup(
        tester,
        provider: provider,
        audioService: audio,
        voiceManagerControllerFactory: () => VoiceScriptManagerController(
          recorder: FakeVoiceRecorder(),
          store: store,
          audio: audio,
        ),
      );

      final voiceRow = find.text('Voice scripts');
      await tester.ensureVisible(voiceRow);
      await tester.tap(voiceRow);
      await tester.pumpAndSettle();

      expect(find.text('Boss Urgent'), findsOneWidget);
      await tester.tap(find.text('Use for call'));
      await tester.pumpAndSettle();

      expect(provider.selectedVoiceScenarioId, 'boss_1');
      expect(provider.selectedVoiceScenarioName, 'Boss Urgent');
      expect(find.text('Boss Urgent'), findsOneWidget);
    });

    testWidgets(
        'Ringtone PopupMenuButton meets >= 48dp height at 1.0x scale with localized tooltip',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final provider = makeProvider();
      addTearDown(provider.dispose);

      await pumpSetup(tester, provider: provider);

      final popupFinder = find.byType(PopupMenuButton<String>);
      expect(popupFinder, findsOneWidget);
      final popup = tester.widget<PopupMenuButton<String>>(popupFinder);
      expect(popup.tooltip, 'Ringtone');
      expect(
        tester.getSize(popupFinder).height,
        greaterThanOrEqualTo(48.0),
      );
      final inkWellFinder = find.descendant(
        of: popupFinder,
        matching: find.byType(InkWell),
      );
      expect(
        tester.getSize(inkWellFinder.first).height,
        greaterThanOrEqualTo(48.0),
      );
    });
  });

  group('Task 3 — Hyper-Realistic Incoming & Active Call Screens', () {
    setUpAll(() async {
      expect(await loadSdkRoboto(), isTrue);
    });

    Widget wrapCallScreen(
      Widget child, {
      Locale locale = const Locale('en'),
    }) {
      return MaterialApp(
        locale: locale,
        theme: GhostTheme.dark(),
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

    test('CallSkinStyle uses refined matte realistic call palettes', () {
      final androidGrad =
          CallSkinStyle.android.backgroundGradient as LinearGradient?;
      expect(
        androidGrad?.colors,
        const [Color(0xFF12161C), Color(0xFF0A0D11), Color(0xFF060709)],
      );
      final iosGrad = CallSkinStyle.ios.backgroundGradient as LinearGradient?;
      expect(
        iosGrad?.colors,
        const [Color(0xFF1B1E24), Color(0xFF101216), Color(0xFF08090B)],
      );

      for (final style in const [
        CallSkinStyle.ghostbuster,
        CallSkinStyle.android,
        CallSkinStyle.ios,
      ]) {
        expect(style.controlFill, const Color(0x1FFFFFFF));
        expect(style.controlSelectedFill, const Color(0xFFF4F6F8));
        expect(style.controlSelectedForeground, const Color(0xFF0B0D0F));
        expect(style.controlBorder, const Color(0x1FFFFFFF));
        expect(style.accentRed, const Color(0xFFEA4335));
        expect(style.answerButtonFill, const Color(0xFF1E8E3E));
        expect(style.answerButtonForeground, Colors.white);
      }
    });

    testWidgets(
        'IncomingCallScreen renders identity, non-glowing avatar, and side-by-side Decline/Answer without slider clutter',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final semantics = tester.ensureSemantics();
      try {
        var answered = 0;
        var declined = 0;

        await tester.pumpWidget(
          wrapCallScreen(
            IncomingCallScreen(
              callerName: 'Riley Morgan',
              callerNumber: '+1 (555) 234-5678',
              avatarBadge: 'RM',
              onAnswer: () => answered++,
              onDecline: () => declined++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Incoming call...'), findsOneWidget);
        expect(find.text('Riley Morgan'), findsOneWidget);
        expect(find.text('+1 (555) 234-5678'), findsOneWidget);
        expect(find.text('Decline'), findsOneWidget);
        expect(find.text('Answer'), findsOneWidget);

        // Zero SlideButton or TAP TO ANSWER / SLIDE TO ANSWER clutter.
        expect(find.byType(SlideButton), findsNothing);
        expect(find.text('SLIDE TO ANSWER'), findsNothing);
        expect(find.text('TAP TO ANSWER'), findsNothing);

        // Non-glowing CallAvatar (no BoxShadow even when showHalo is passed).
        final avatarContainer = tester.widget<Container>(
          find.descendant(
            of: find.byType(CallAvatar),
            matching: find.byType(Container),
          ),
        );
        final avatarBox = avatarContainer.decoration! as BoxDecoration;
        expect(avatarBox.boxShadow, isNull);

        // Side-by-side circular Decline & Answer share exact same dy center and >= 48dp targets.
        final declineIcon = find.byIcon(Icons.call_end_rounded);
        final answerIcon = find.byIcon(Icons.call_rounded);
        expect(declineIcon, findsOneWidget);
        expect(answerIcon, findsOneWidget);

        final declineCenter = tester.getCenter(declineIcon);
        final answerCenter = tester.getCenter(answerIcon);
        expect((declineCenter.dy - answerCenter.dy).abs(), lessThan(0.01));
        expect(declineCenter.dx, lessThan(answerCenter.dx));

        final declineSemantic = find.bySemanticsLabel('Decline call');
        final answerSemantic = find.bySemanticsLabel('Answer call');
        expect(declineSemantic, findsOneWidget);
        expect(answerSemantic, findsOneWidget);
        expect(tester.getSize(declineSemantic).width, greaterThanOrEqualTo(48));
        expect(
          tester.getSize(declineSemantic).height,
          greaterThanOrEqualTo(48),
        );
        expect(tester.getSize(answerSemantic).width, greaterThanOrEqualTo(48));
        expect(tester.getSize(answerSemantic).height, greaterThanOrEqualTo(48));

        await tester.tap(answerIcon);
        await tester.pump();
        expect(answered, 1);

        await tester.tap(declineIcon);
        await tester.pump();
        expect(declined, 1);
      } finally {
        semantics.dispose();
      }
    });

    testWidgets(
        'CallAvatar suppresses boxShadow halo even when showHalo is true',
        (tester) async {
      await tester.pumpWidget(
        wrapCallScreen(
          const Scaffold(
            body: Center(
              child: CallAvatar(
                diameter: 96,
                badge: 'RM',
                showHalo: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final container = tester.widget<Container>(
        find.descendant(
          of: find.byType(CallAvatar),
          matching: find.byType(Container),
        ),
      );
      final decoration = container.decoration! as BoxDecoration;
      expect(decoration.boxShadow, isNull);
    });

    testWidgets(
        'ActiveCallScreen renders 3 aligned controls, tabular duration, muted status, and zero script card',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(
        wrapCallScreen(
          ActiveCallScreen(
            callerName: 'Riley Morgan',
            script: 'Legacy script must not render on active call screen.',
            durationText: '01:05',
            isMuted: true,
            onEndCall: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Riley Morgan'), findsOneWidget);
      expect(find.text('01:05'), findsOneWidget);
      expect(find.text('Muted'), findsOneWidget);

      // No EmergencyScriptCard, no Script button, no bright green Connected header.
      expect(find.byType(EmergencyScriptCard), findsNothing);
      expect(find.text('EMERGENCY SCRIPT'), findsNothing);
      expect(find.text('Script'), findsNothing);
      expect(find.text('Connected'), findsNothing);

      // Tabular duration text style.
      final durationWidget = tester.widget<Text>(find.text('01:05'));
      expect(
        durationWidget.style?.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );

      // Exactly 3 CallControlButton widgets sharing the exact same dy center.
      final controls = find.byType(CallControlButton);
      expect(controls, findsNWidgets(3));
      final centers = [
        for (var i = 0; i < 3; i++) tester.getCenter(controls.at(i)).dy,
      ];
      expect(
        centers.every((dy) => (dy - centers.first).abs() < 0.01),
        isTrue,
        reason: 'Expected all 3 CallControlButtons on 1 row, got $centers',
      );
    });

    testWidgets(
        'ActiveCallScreen keypad hides avatar, dials 25+ digits without overflow, and backspace removes only last digit',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final dialed = <String>[];

      await tester.pumpWidget(
        wrapCallScreen(
          ActiveCallScreen(
            callerName: 'Riley Morgan',
            script: '',
            durationText: '00:12',
            onEndCall: () {},
            onDialDigit: dialed.add,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Avatar visible before keypad opens.
      expect(find.byType(CallAvatar), findsOneWidget);

      // Open keypad.
      await tester.tap(find.byIcon(Icons.dialpad_rounded));
      await tester.pumpAndSettle();

      // Avatar hidden, 12 dial buttons shown, backspace hidden while empty.
      expect(find.byType(CallAvatar), findsNothing);
      expect(find.byType(DialPadButton), findsNWidgets(12));
      expect(
          find.byKey(const Key('active_call_dialed_digits')), findsOneWidget);
      expect(
        find.byKey(const Key('active_call_keypad_backspace')),
        findsNothing,
      );

      // Dial 26 digits across all rows.
      const sequence = [
        '1',
        '2',
        '3',
        '4',
        '5',
        '6',
        '7',
        '8',
        '9',
        '*',
        '0',
        '#',
        '1',
        '2',
        '3',
        '4',
        '5',
        '6',
        '7',
        '8',
        '9',
        '0',
        '1',
        '2',
        '3',
        '4',
      ];
      for (final d in sequence) {
        final btn = find.widgetWithText(DialPadButton, d);
        await tester.ensureVisible(btn);
        await tester.tap(btn);
        await tester.pump();
      }

      expect(tester.takeException(), isNull);
      expect(dialed, equals(sequence));

      final digitsText = tester.widget<Text>(
        find.byKey(const Key('active_call_dialed_digits')),
      );
      expect(digitsText.data, equals(sequence.join()));

      // Backspace button meets >= 48dp and removes only the last digit.
      final backspace = find.byKey(const Key('active_call_keypad_backspace'));
      expect(backspace, findsOneWidget);
      expect(tester.getSize(backspace).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(backspace).height, greaterThanOrEqualTo(48));

      await tester.tap(backspace);
      await tester.pump();

      final afterBackspace = tester.widget<Text>(
        find.byKey(const Key('active_call_dialed_digits')),
      );
      expect(
        afterBackspace.data,
        equals(sequence.sublist(0, sequence.length - 1).join()),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'ActiveCallScreen proximity cheek-guard covers open keypad in opaque black and blocks keypad taps',
        (tester) async {
      final dialed = <String>[];
      var isNear = false;
      late StateSetter setHostState;

      await tester.pumpWidget(
        wrapCallScreen(
          StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return ActiveCallScreen(
                callerName: 'Riley Morgan',
                script: '',
                durationText: '00:25',
                isProximityNear: isNear,
                onEndCall: () {},
                onDialDigit: dialed.add,
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open keypad first.
      await tester.tap(find.byIcon(Icons.dialpad_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(DialPadButton), findsNWidgets(12));

      // Trigger proximity near while keypad is open.
      setHostState(() => isNear = true);
      await tester.pump();

      final shield =
          find.byKey(const ValueKey<String>('active_call_proximity_shield'));
      expect(shield, findsOneWidget);
      final shieldBox = tester.widget<ColoredBox>(
        find.descendant(of: shield, matching: find.byType(ColoredBox)),
      );
      expect(shieldBox.color, Colors.black);

      // Tapping keypad digit '5' while near must be absorbed.
      await tester.tap(
        find.widgetWithText(DialPadButton, '5'),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(dialed, isEmpty);
    });

    testWidgets(
        'ActiveCallScreen adapts End Call shape: 84x64 pill on Android vs 70x70 circle on iOS',
        (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        await tester.pumpWidget(
          wrapCallScreen(
            ActiveCallScreen(
              callerName: 'Riley Morgan',
              onEndCall: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        final androidEndSize = tester.getSize(
          find
              .ancestor(
                of: find.byIcon(Icons.call_end_rounded),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(androidEndSize, const Size(84, 64));

        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        await tester.pumpWidget(
          wrapCallScreen(
            ActiveCallScreen(
              callerName: 'Riley Morgan',
              onEndCall: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        final iosEndSize = tester.getSize(
          find
              .ancestor(
                of: find.byIcon(Icons.call_end_rounded),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(iosEndSize, const Size(70, 70));
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    for (final platform in const [TargetPlatform.android, TargetPlatform.iOS]) {
      for (final code in const ['en', 'tl', 'ceb']) {
        testWidgets(
            'IncomingCallScreen & ActiveCallScreen fit 320x568 @ 2.0x in $code on ${platform.name}',
            (tester) async {
          debugDefaultTargetPlatformOverride = platform;
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;
          tester.platformDispatcher.textScaleFactorTestValue = 2.0;
          addTearDown(tester.view.reset);
          addTearDown(
            tester.platformDispatcher.clearTextScaleFactorTestValue,
          );

          try {
            await tester.pumpWidget(
              wrapCallScreen(
                IncomingCallScreen(
                  callerName: 'Landlord (Maintenance)',
                  callerNumber: '+63 917 555 0199',
                  avatarBadge: 'LM',
                  onAnswer: () {},
                  onDecline: () {},
                ),
                locale: Locale(code),
              ),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'IncomingCallScreen $code ${platform.name}',
            );

            await tester.pumpWidget(
              wrapCallScreen(
                ActiveCallScreen(
                  callerName: 'Landlord (Maintenance)',
                  script: '',
                  durationText: '01:23',
                  isMuted: true,
                  avatarBadge: 'LM',
                  onEndCall: () {},
                  onDialDigit: (_) {},
                ),
                locale: Locale(code),
              ),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'ActiveCallScreen $code ${platform.name}',
            );

            // Also verify open keypad at 320x568 @ 2.0x with dialed digits.
            final keypadIcon = find.byIcon(Icons.dialpad_rounded);
            await tester.ensureVisible(keypadIcon);
            await tester.tap(keypadIcon);
            await tester.pumpAndSettle();

            final digit5 = find.text('5');
            await tester.ensureVisible(digit5);
            await tester.tap(digit5);
            await tester.pump();
            expect(
              find.byKey(const Key('active_call_dialed_digits')),
              findsOneWidget,
            );
            expect(
              find.byKey(const Key('active_call_keypad_backspace')),
              findsOneWidget,
            );
            expect(
              tester.takeException(),
              isNull,
              reason: 'ActiveCallScreen keypad $code ${platform.name}',
            );
          } finally {
            debugDefaultTargetPlatformOverride = null;
          }
        });
      }
    }
  });

  group(
      'Task 4 — Calm Countdown, Realistic Call Ended & Studio Voice Script Manager',
      () {
    setUpAll(() async {
      expect(await loadSdkRoboto(), isTrue);
    });

    Widget wrapUtilityScreen(
      Widget child, {
      Locale locale = const Locale('en'),
      ThemeData? theme,
      CallProvider? callProvider,
    }) {
      final app = MaterialApp(
        locale: locale,
        theme: theme ?? GhostTheme.dark(),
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
      if (callProvider == null) return app;
      return ChangeNotifierProvider<CallProvider>.value(
        value: callProvider,
        child: app,
      );
    }

    testWidgets(
        'CountdownScreen renders calm utility timer without PHANTOM EXIT banner or glossy shadows',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var cancelled = 0;
      var previewed = 0;

      for (final theme in [GhostTheme.dark(), GhostTheme.light()]) {
        await tester.pumpWidget(
          wrapUtilityScreen(
            CountdownScreen(
              delaySeconds: 90,
              remainingSeconds: 45,
              callerName: 'Ate Grace',
              onCancel: () => cancelled++,
              onPreviewIncoming: () => previewed++,
            ),
            theme: theme,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Standing by...'), findsOneWidget);
        expect(find.text('00:45'), findsOneWidget);
        expect(find.text('Ate Grace'), findsOneWidget);
        expect(find.text('CANCEL'), findsOneWidget);
        expect(find.text('Preview incoming call screen'), findsOneWidget);

        // Zero PHANTOM EXIT or STEALTH ACTIVE banner text.
        expect(find.textContaining('PHANTOM EXIT'), findsNothing);
        expect(find.textContaining('STEALTH ACTIVE'), findsNothing);

        // Tabular digits and 3px precision progress ring.
        final timeWidget = tester.widget<Text>(find.text('00:45'));
        expect(
          timeWidget.style?.fontFeatures,
          contains(const FontFeature.tabularFigures()),
        );
        final ring = tester.widget<CircularProgressIndicator>(
          find.byType(CircularProgressIndicator),
        );
        expect(ring.strokeWidth, 3);

        // Touch targets >= 48dp.
        final cancelBtn = find.byType(OutlinedButton);
        expect(tester.getSize(cancelBtn).height, greaterThanOrEqualTo(52));
        final previewBtn = find.byType(TextButton);
        expect(tester.getSize(previewBtn).height, greaterThanOrEqualTo(48));
      }

      await tester.tap(find.byType(OutlinedButton));
      await tester.pump();
      expect(cancelled, 1);

      await tester.tap(find.byType(TextButton));
      await tester.pump();
      expect(previewed, 1);

      // Source guard: no _glossyIconShadows or PHANTOM EXIT banner.
      final source =
          File('lib/screens/countdown_screen.dart').readAsStringSync();
      expect(source, isNot(contains('_glossyIconShadows')));
      expect(source, isNot(contains('PHANTOM EXIT')));
    });

    for (final code in const ['en', 'tl', 'ceb']) {
      testWidgets(
          'CountdownScreen renders with zero overflow at 320x568 @ 2.0x in $code',
          (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await tester.pumpWidget(
          wrapUtilityScreen(
            CountdownScreen(
              delaySeconds: 90,
              remainingSeconds: 45,
              callerName: 'Landlord (Maintenance)',
              onCancel: () {},
              onPreviewIncoming: () {},
            ),
            locale: Locale(code),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull, reason: 'Countdown $code');
        expect(find.text('00:45'), findsOneWidget);
        expect(find.textContaining('PHANTOM EXIT'), findsNothing);
      });
    }

    testWidgets(
        'CallEndedScreen renders dark post-call surface, muted phone-ended badge, tabular summary, and Return button',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var returned = 0;
      await tester.pumpWidget(
        wrapUtilityScreen(
          CallEndedScreen(
            callerName: 'Ate Grace',
            durationText: '01:24',
            onReturnToSetup: () => returned++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, const Color(0xFF0A0D11));

      expect(find.byIcon(Icons.call_end_rounded), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline_rounded), findsNothing);
      expect(find.text('Call ended'), findsOneWidget);
      expect(find.text('Your call has ended.'), findsOneWidget);
      expect(find.text('Ate Grace  ·  01:24'), findsOneWidget);
      expect(find.text('RETURN TO SETUP'), findsOneWidget);

      final summaryText = tester.widget<Text>(find.text('Ate Grace  ·  01:24'));
      expect(
        summaryText.style?.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );

      final returnBtn = find.byType(FilledButton);
      expect(tester.getSize(returnBtn).height, greaterThanOrEqualTo(52));
      final filledWidget = tester.widget<FilledButton>(returnBtn);
      expect(
        filledWidget.style?.backgroundColor?.resolve(<WidgetState>{}),
        const Color(0xFF1F252D),
      );

      await tester.tap(returnBtn);
      await tester.pump();
      expect(returned, 1);
    });

    for (final code in const ['en', 'tl', 'ceb']) {
      testWidgets(
          'CallEndedScreen renders with zero overflow at 320x568 @ 2.0x in $code',
          (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await tester.pumpWidget(
          wrapUtilityScreen(
            CallEndedScreen(
              callerName: 'Landlord (Maintenance)',
              durationText: '02:15',
              onReturnToSetup: () {},
            ),
            locale: Locale(code),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull, reason: 'CallEnded $code');
        expect(find.text('Landlord (Maintenance)  ·  02:15'), findsOneWidget);
      });
    }

    testWidgets(
        'VoiceScriptManagerScreen removes Bell MT, renders 11-bar studio level meter in recording phase, and fits 320x568 @ 2.0x',
        (tester) async {
      final source = File('lib/screens/voice_script_manager_screen.dart')
          .readAsStringSync();
      expect(source, isNot(contains('Bell MT')));

      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final recorder = FakeVoiceRecorder();
      final storage = FakeRecordingFileStorage();
      final store = VoiceScenarioStore(
        backend: InMemoryMetadataBackend(),
        storage: storage,
      );
      final audio = RecordingAudioService();
      final controller = VoiceScriptManagerController(
        recorder: recorder,
        store: store,
        audio: audio,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        wrapUtilityScreen(
          VoiceScriptManagerScreen(controller: controller),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Verify zero Bell MT fontFamily in rendered widget tree.
      final screenContext =
          tester.element(find.byType(VoiceScriptManagerScreen));
      expect(Theme.of(screenContext).textTheme.bodyMedium?.fontFamily,
          isNot('Bell MT'));
      expect(find.byIcon(Icons.mic_none_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Enter recording phase -> verify deterministic 11-bar level meter scales with amplitude & zero overflow.
      await tester.runAsync(() => controller.startRecording());
      await tester.pump();

      final meterFinder = find.byKey(const Key('voice_recording_level_meter'));
      expect(meterFinder, findsOneWidget);
      final barContainers = find.descendant(
        of: meterFinder,
        matching: find.byType(Container),
      );
      expect(barContainers, findsNWidgets(11));
      final quietCenterHeight = tester.getSize(barContainers.at(5)).height;

      recorder.emitAmplitude(0.95);
      await tester.pump();
      final loudCenterHeight = tester.getSize(barContainers.at(5)).height;
      expect(loudCenterHeight, greaterThan(quietCenterHeight));

      expect(find.text('Recording...'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Enter review phase -> verify inset card & zero overflow.
      await tester.runAsync(() => controller.stopRecording());
      await tester.pump();
      expect(find.text('Recording captured'), findsOneWidget);
      expect(find.byIcon(Icons.save_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final code in const ['en', 'tl', 'ceb']) {
      testWidgets(
          'VoiceScriptManagerScreen list, recording, and review fit 320x568 @ 2.0x in $code',
          (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final storage = FakeRecordingFileStorage()
          ..existing.addAll(['/tmp/voice/s1.m4a', '/tmp/voice/s2.m4a']);
        final store = VoiceScenarioStore(
          backend: InMemoryMetadataBackend(),
          storage: storage,
        );
        await store.upsert(
          makeScenario(
            id: 's1',
            name: 'Emergency Ride Home',
            description: 'Quick pickup excuse',
            filePath: '/tmp/voice/s1.m4a',
            durationMs: 8000,
          ),
        );
        await store.upsert(
          makeScenario(
            id: 's2',
            name: 'Landlord Pipe Leak',
            description: 'Urgent maintenance callback',
            filePath: '/tmp/voice/s2.m4a',
            durationMs: 12000,
          ),
        );

        final controller = VoiceScriptManagerController(
          recorder: FakeVoiceRecorder(),
          store: store,
          audio: RecordingAudioService(),
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          wrapUtilityScreen(
            VoiceScriptManagerScreen(
              controller: controller,
              selectedScenarioId: 's1',
            ),
            locale: Locale(code),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull, reason: 'Voice list $code');

        await tester.runAsync(() => controller.startRecording());
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'Voice recording $code');

        await tester.runAsync(() => controller.stopRecording());
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'Voice review $code');
      });
    }

    testWidgets(
        'VoiceScriptManagerScreen renaming selected clip updates CallProvider.selectedVoiceScenarioName and deleting clears it',
        (tester) async {
      final storage = FakeRecordingFileStorage()
        ..existing.add('/tmp/voice/s1.m4a');
      final store = VoiceScenarioStore(
        backend: InMemoryMetadataBackend(),
        storage: storage,
      );
      await store.upsert(
        makeScenario(
          id: 's1',
          name: 'Original Name',
          filePath: '/tmp/voice/s1.m4a',
          durationMs: 8000,
        ),
      );

      final callProvider = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _NoOpScreenWake(),
        assetProbe: _allAssetsPresent,
        fileExistsProbe: _allFilesPresent,
        vibrationController: _NoOpVibration(),
      );
      addTearDown(callProvider.dispose);
      callProvider.selectRecordedVoice(
        scenarioId: 's1',
        filePath: '/tmp/voice/s1.m4a',
        scenarioName: 'Original Name',
      );

      final controller = VoiceScriptManagerController(
        recorder: FakeVoiceRecorder(),
        store: store,
        audio: RecordingAudioService(),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        wrapUtilityScreen(
          VoiceScriptManagerScreen(
            controller: controller,
            selectedScenarioId: callProvider.selectedVoiceScenarioId,
          ),
          callProvider: callProvider,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Original Name'), findsOneWidget);
      expect(callProvider.selectedVoiceScenarioName, 'Original Name');

      // Rename via overflow menu -> sheet -> Save.
      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename').last);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'Boss Urgent Call');
      await tester.tap(find.widgetWithText(FilledButton, 'Save').last);
      await tester.pumpAndSettle();

      expect(find.text('Boss Urgent Call'), findsOneWidget);
      expect(callProvider.selectedVoiceScenarioName, 'Boss Urgent Call');

      // Delete active clip -> clears CallProvider selection & name.
      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(callProvider.selectedVoiceScenarioId, isNull);
      expect(callProvider.selectedVoiceScenarioName, isNull);
    });
  });

  group('Web console & missing-asset 404 guards', () {
    test('web/index.html includes non-deprecated mobile-web-app-capable meta',
        () {
      final html = File('web/index.html').readAsStringSync();
      expect(
        html,
        contains('<meta name="mobile-web-app-capable" content="yes">'),
      );
    });

    test(
        'bundleAssetExists resolves bundled ringtones true and unbundled peer tracks false via AssetManifest',
        () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      resetBundleAssetCache();
      expect(
        await bundleAssetExists('assets/audio/ringtone_telephone.mp3'),
        isTrue,
      );
      expect(
        await bundleAssetExists('assets/audio/peer_mom.mp3'),
        isFalse,
      );
    });
  });
}
