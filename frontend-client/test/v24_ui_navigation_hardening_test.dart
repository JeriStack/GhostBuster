import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_client/l10n/app_localizations.dart';
import 'package:frontend_client/main.dart';
import 'package:frontend_client/models/call_state.dart';
import 'package:frontend_client/providers/call_provider.dart';
import 'package:frontend_client/screens/active_call_ui.dart';
import 'package:frontend_client/screens/call_ended_screen.dart';
import 'package:frontend_client/screens/countdown_screen.dart';
import 'package:frontend_client/screens/incoming_call_ui.dart';
import 'package:frontend_client/screens/screen_preview_host.dart';
import 'package:frontend_client/screens/stealth_blackout_screen.dart';
import 'package:frontend_client/screens/stealth_trigger.dart';
import 'package:frontend_client/services/device_services.dart';
import 'package:frontend_client/theme/app_theme.dart';
import 'package:frontend_client/widgets/call_screen_components.dart';
import 'package:frontend_client/widgets/slide_button.dart';
import 'package:provider/provider.dart';

import 'helpers/audio_fakes.dart';
import 'helpers/real_fonts.dart';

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
  ThemeData? theme,
  Locale locale = const Locale('en'),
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
  if (provider == null) return app;
  return ChangeNotifierProvider<CallProvider>.value(
    value: provider,
    child: app,
  );
}

void main() {
  setUpAll(() async {
    expect(await loadSdkRoboto(), isTrue);
  });

  group('PopScope back-navigation guards', () {
    testWidgets('CountdownScreen Back invokes onCancel without popping root',
        (tester) async {
      var cancelled = 0;
      await tester.pumpWidget(
        _wrapScreen(
          child: CountdownScreen(
            delaySeconds: 30,
            remainingSeconds: 25,
            onCancel: () => cancelled++,
            onPreviewIncoming: () {},
          ),
        ),
      );
      await tester.pump();

      final context = tester.element(find.byType(CountdownScreen));
      final handledByNavigator = await Navigator.of(context).maybePop();
      await tester.pump();

      expect(handledByNavigator, isTrue);
      expect(cancelled, 1);
      expect(find.byType(CountdownScreen), findsOneWidget);
    });

    testWidgets(
        'IncomingCallScreen absorbs Back via PopScope(canPop: false) without declining or popping',
        (tester) async {
      var answered = 0;
      var declined = 0;

      await tester.pumpWidget(
        _wrapScreen(
          child: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => IncomingCallScreen(
                        onAnswer: () => answered++,
                        onDecline: () => declined++,
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byType(IncomingCallScreen), findsOneWidget);

      final context = tester.element(find.byType(IncomingCallScreen));
      final handledByNavigator = await Navigator.of(context).maybePop();
      await tester.pump();

      expect(handledByNavigator, isTrue);
      expect(answered, 0);
      expect(declined, 0);
      expect(find.byType(IncomingCallScreen), findsOneWidget);
      expect(find.text('Open'), findsNothing);
    });

    testWidgets(
        'ActiveCallScreen absorbs Back via PopScope(canPop: false) without ending call or popping',
        (tester) async {
      var ended = 0;

      await tester.pumpWidget(
        _wrapScreen(
          child: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ActiveCallScreen(
                        script: 'Please step outside.',
                        onEndCall: () => ended++,
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byType(ActiveCallScreen), findsOneWidget);

      final context = tester.element(find.byType(ActiveCallScreen));
      final handledByNavigator = await Navigator.of(context).maybePop();
      await tester.pump();

      expect(handledByNavigator, isTrue);
      expect(ended, 0);
      expect(find.byType(ActiveCallScreen), findsOneWidget);
      expect(find.text('Open'), findsNothing);
    });

    testWidgets('CallEndedScreen Back invokes onReturnToSetup', (tester) async {
      var returned = 0;
      await tester.pumpWidget(
        _wrapScreen(
          child: CallEndedScreen(
            onReturnToSetup: () => returned++,
          ),
        ),
      );
      await tester.pump();

      final context = tester.element(find.byType(CallEndedScreen));
      final handledByNavigator = await Navigator.of(context).maybePop();
      await tester.pump();

      expect(handledByNavigator, isTrue);
      expect(returned, 1);
      expect(find.byType(CallEndedScreen), findsOneWidget);
    });
  });

  group('ActiveCallScreen 360dp single-row controls & 320x568 @ 2.0x wrap', () {
    testWidgets(
        'at 360x800 @ 1.0x all 4 control buttons share the exact same dy center',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(
        _wrapScreen(
          child: ActiveCallScreen(
            script: 'Hey, can you call me? I need a reason to step out.',
            onEndCall: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final buttons = find.byType(CallControlButton);
      expect(buttons, findsNWidgets(4));

      final centers = [
        for (var i = 0; i < 4; i++) tester.getCenter(buttons.at(i)).dy,
      ];
      expect(
        centers.every((dy) => (dy - centers.first).abs() < 0.01),
        isTrue,
        reason: 'Expected all 4 buttons on 1 row, got dy centers: $centers',
      );
    });

    testWidgets(
        'at 320x568 @ 2.0x falls back to Wrap and renders with zero overflow',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(
        _wrapScreen(
          child: ActiveCallScreen(
            callerName: 'Landlord (Maintenance)',
            script: 'Hey, can you call me? I need a reason to step out.',
            onEndCall: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(CallControlButton), findsNWidgets(4));
      expect(find.byType(Wrap), findsWidgets);
    });
  });

  group('CountdownScreen & SlideButton polish', () {
    testWidgets(
        'CountdownScreen has no dead menu_rounded or more_horiz_rounded icons',
        (tester) async {
      await tester.pumpWidget(
        _wrapScreen(
          child: CountdownScreen(
            delaySeconds: 30,
            remainingSeconds: 20,
            onCancel: () {},
            onPreviewIncoming: () {},
          ),
        ),
      );
      await tester.pump();

      expect(find.byIcon(Icons.menu_rounded), findsNothing);
      expect(find.byIcon(Icons.more_horiz_rounded), findsNothing);
    });

    testWidgets(
        'SlideButton resets thumb to start on horizontal drag cancel without completing',
        (tester) async {
      var completed = 0;
      await tester.pumpWidget(
        _wrapScreen(
          child: Scaffold(
            body: Center(
              child: SlideButton(
                onSlideComplete: () => completed++,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final thumbFinder = find.byIcon(Icons.call);
      final initialCenter = tester.getCenter(thumbFinder);

      final gesture = await tester.startGesture(initialCenter);
      await gesture.moveBy(const Offset(90, 0));
      await tester.pump();
      expect(tester.getCenter(thumbFinder).dx, greaterThan(initialCenter.dx));

      await gesture.cancel();
      await tester.pump();

      expect(completed, 0);
      expect(tester.getCenter(thumbFinder).dx, closeTo(initialCenter.dx, 0.01));
    });
  });

  group('StealthTriggerScreen preview, custom caller, script sync & ergonomics',
      () {
    testWidgets(
        'ringtone preview icon resets from Stop back to Play when audio.onPreviewComplete emits',
        (tester) async {
      final audio = RecordingAudioService();
      final provider = CallProvider(
        audioService: audio,
        screenWake: _NoOpScreenWake(),
        assetProbe: _allAssetsPresent,
        vibrationController: _NoOpVibration(),
      );
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        _wrapScreen(
          provider: provider,
          child: StealthTriggerScreen(audioService: audio),
        ),
      );
      await tester.pumpAndSettle();

      final previewBtn = find.byKey(const Key('ringtone_preview_button'));
      await tester.ensureVisible(previewBtn);
      expect(find.byIcon(Icons.play_circle_outline_rounded), findsOneWidget);
      expect(find.byIcon(Icons.stop_circle_outlined), findsNothing);

      await tester.tap(previewBtn);
      await tester.pump();
      expect(find.byIcon(Icons.stop_circle_outlined), findsOneWidget);

      audio.emitPreviewComplete();
      await tester.pump();

      expect(find.byIcon(Icons.play_circle_outline_rounded), findsOneWidget);
      expect(find.byIcon(Icons.stop_circle_outlined), findsNothing);
    });

    testWidgets(
        'creating a new custom caller closes both _CustomCallerFormSheet and parent Choose caller sheet',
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
        final callerCard = find.bySemanticsLabel(RegExp('^Choose caller'));
        await tester.ensureVisible(callerCard);
        await tester.tap(callerCard);
        await tester.pumpAndSettle();
        expect(find.text('Choose caller'), findsOneWidget);

        final addBtn = find.byKey(const Key('add_custom_caller_button'));
        await tester.ensureVisible(addBtn);
        await tester.tap(addBtn);
        await tester.pumpAndSettle();
        expect(find.text('New custom caller'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('caller_name_field')),
          'Ate Grace',
        );
        final saveBtn = find.byKey(const Key('save_caller_button'));
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        expect(find.text('New custom caller'), findsNothing);
        expect(find.text('Choose caller'), findsNothing);
        expect(provider.persona.name, 'Ate Grace');
      } finally {
        semantics.dispose();
      }
    });

    testWidgets(
        'switching from Easter Egg persona back to Riley Morgan in tl/ceb resets voiceScriptText and controller to localized default',
        (tester) async {
      for (final lang in ['tl', 'ceb']) {
        final provider = CallProvider(
          audioService: RecordingAudioService(),
          screenWake: _NoOpScreenWake(),
          assetProbe: _allAssetsPresent,
          vibrationController: _NoOpVibration(),
        );
        provider.unlockEasterEgg();
        provider.setScriptLanguage(lang);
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
          // Select Tita Marites
          final callerCard = find.bySemanticsLabel(RegExp('^Choose caller'));
          await tester.ensureVisible(callerCard);
          await tester.tap(callerCard);
          await tester.pumpAndSettle();

          final titaTile = find.text('Tita Marites');
          await tester.ensureVisible(titaTile);
          await tester.tap(titaTile);
          await tester.pumpAndSettle();

          final titaPreset =
              CallerPersona.easterEggPersonas.first.presetScriptFor(lang)!;
          expect(provider.voiceScriptText, titaPreset);
          expect(
            tester
                .widget<TextField>(find.byType(TextField).last)
                .controller!
                .text,
            titaPreset,
          );

          // Switch back to Riley Morgan
          await tester.ensureVisible(callerCard);
          await tester.tap(callerCard);
          await tester.pumpAndSettle();

          final rileyTile = find.text('Riley Morgan').last;
          await tester.ensureVisible(rileyTile);
          await tester.tap(rileyTile);
          await tester.pumpAndSettle();

          final expectedDefault = CallSession.defaultScriptForLanguage(lang);
          expect(provider.persona, CallerPersona.defaultPersona);
          expect(provider.voiceScriptText, expectedDefault);
          expect(
            tester
                .widget<TextField>(find.byType(TextField).last)
                .controller!
                .text,
            expectedDefault,
          );
        } finally {
          semantics.dispose();
        }
      }
    });

    testWidgets(
        'switching script language does not overwrite user-edited custom script',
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

      final scriptField = find.byType(TextField).last;
      await tester.ensureVisible(scriptField);
      await tester.enterText(scriptField, 'User custom emergency note');
      await tester.pump();

      final tagalogChip = find.text('Tagalog');
      await tester.ensureVisible(tagalogChip);
      await tester.tap(tagalogChip);
      await tester.pump();

      expect(provider.languageCode, 'tl');
      expect(provider.voiceScriptText, 'User custom emergency note');
      expect(
        tester.widget<TextField>(scriptField).controller!.text,
        'User custom emergency note',
      );
    });

    testWidgets(
        'when app UI locale is tl or ceb and provider.languageCode is en, script initializes to English default',
        (tester) async {
      for (final uiLocale in [const Locale('tl'), const Locale('ceb')]) {
        final provider = CallProvider(
          audioService: RecordingAudioService(),
          screenWake: _NoOpScreenWake(),
          assetProbe: _allAssetsPresent,
          vibrationController: _NoOpVibration(),
        );
        provider.setLocale(uiLocale);
        expect(provider.languageCode, 'en');
        addTearDown(provider.dispose);

        await tester.pumpWidget(
          _wrapScreen(
            provider: provider,
            locale: uiLocale,
            child: const StealthTriggerScreen(),
          ),
        );
        await tester.pumpAndSettle();

        final scriptField =
            tester.widget<TextField>(find.byType(TextField).last);
        expect(
          scriptField.controller!.text,
          CallSession.defaultScriptForLanguage('en'),
        );
      }
    });

    test(
        'saveCustomPersona resets Easter Egg comedy script to default when auto-selecting new custom caller',
        () async {
      final provider = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _NoOpScreenWake(),
        assetProbe: _allAssetsPresent,
        vibrationController: _NoOpVibration(),
      );
      addTearDown(provider.dispose);

      provider.unlockEasterEgg();
      provider.setScriptLanguage('ceb');
      provider.setPersona(CallerPersona.easterEggPersonas.first);
      expect(
        provider.voiceScriptText,
        CallerPersona.easterEggPersonas.first.presetScriptFor('ceb'),
      );

      final saved = await provider.saveCustomPersona(
        const CallerPersona(
          id: '',
          name: 'Ate Grace',
          number: '+63 917 555 0100',
        ),
      );
      expect(saved, isTrue);
      expect(provider.persona.name, 'Ate Grace');
      expect(
        provider.voiceScriptText,
        CallSession.defaultScriptForLanguage('ceb'),
      );
    });

    testWidgets('_SelectionChip maintains >= 48dp minimum height',
        (tester) async {
      await tester.pumpWidget(
        _wrapScreen(
          child: const StealthTriggerScreen(),
        ),
      );
      await tester.pumpAndSettle();

      for (final label in ['10 sec', 'Custom', 'English', 'Tagalog']) {
        final finder = find.text(label);
        await tester.ensureVisible(finder);
        final inkWell = find.ancestor(
          of: finder,
          matching: find.byType(InkWell),
        );
        expect(
          tester.getSize(inkWell.first).height,
          greaterThanOrEqualTo(48.0),
          reason: '$label chip must meet 48dp min touch target',
        );
      }
    });
  });

  group('Theme, SystemUiOverlayStyle & StealthBlackoutSystemUi', () {
    test(
        'GhostTheme.dark().colorScheme.primary matches GhostPalette.dark.accent',
        () {
      final dark = GhostTheme.dark();
      expect(dark.colorScheme.primary, GhostPalette.dark.accent);
      expect(dark.colorScheme.primary, const Color(0xFF34C759));
    });

    testWidgets(
        'ScreenPreviewHost in Light Mode sets dark system nav/status bar icons on Setup and light icons on call screens',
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
          theme: GhostTheme.light(),
          child: const ScreenPreviewHost(),
        ),
      );
      await tester.pumpAndSettle();

      final setupRegion = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
        find
            .descendant(
              of: find.byType(ScreenPreviewHost),
              matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
            )
            .first,
      );
      expect(
        setupRegion.value.systemNavigationBarIconBrightness,
        Brightness.dark,
      );
      expect(setupRegion.value.statusBarIconBrightness, Brightness.dark);

      // Transition to incoming call screen (dark call UI)
      provider.triggerRinging();
      await tester.pump();

      final callRegion = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
        find
            .descendant(
              of: find.byType(ScreenPreviewHost),
              matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
            )
            .first,
      );
      expect(
        callRegion.value.systemNavigationBarIconBrightness,
        Brightness.light,
      );
      expect(callRegion.value.statusBarIconBrightness, Brightness.light);
    });

    testWidgets(
        'StealthBlackoutScreen restores SystemUiMode.manual with SystemUiOverlay.values on dispose',
        (tester) async {
      final platformCalls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        platformCalls.add('${call.method}:${call.arguments}');
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      await tester.pumpWidget(
        _wrapScreen(
          child: StealthBlackoutScreen(
            isCountingDown: false,
            remainingSeconds: 30,
            onArm: () {},
            onCancel: () {},
            onExit: () {},
            enableSystemUiChanges: true,
          ),
        ),
      );
      await tester.pump();

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      expect(
        platformCalls,
        contains(
          'SystemChrome.setEnabledSystemUIOverlays:[SystemUiOverlay.top, SystemUiOverlay.bottom]',
        ),
      );
    });

    testWidgets(
        'ScreenPreviewHost localizes built-in landlord and work_boss names across countdown, incoming, active, and ended screens',
        (tester) async {
      final provider = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _NoOpScreenWake(),
        assetProbe: _allAssetsPresent,
        vibrationController: _NoOpVibration(),
      );
      addTearDown(provider.dispose);

      final landlord =
          CallerPersona.defaultPersonas.firstWhere((p) => p.id == 'landlord');
      provider.setPersona(landlord);

      await tester.pumpWidget(
        _wrapScreen(
          provider: provider,
          locale: const Locale('tl'),
          child: const ScreenPreviewHost(),
        ),
      );
      await tester.pumpAndSettle();

      final expectedLandlordTl =
          AppLocalizations.of(tester.element(find.byType(ScreenPreviewHost)))!
              .personaLandlord;
      expect(expectedLandlordTl, isNot('Landlord (Maintenance)'));

      provider.startCountdown();
      await tester.pump();
      expect(find.textContaining(expectedLandlordTl), findsWidgets);

      provider.triggerRinging();
      await tester.pump();
      expect(find.text(expectedLandlordTl), findsOneWidget);

      provider.answerCall();
      await tester.pump();
      expect(find.text(expectedLandlordTl), findsOneWidget);

      provider.endCall();
      await tester.pump();
      expect(find.textContaining(expectedLandlordTl), findsOneWidget);
    });

    testWidgets(
        'audio_warning_record_voice_cta meets 48dp touch target with warningText contrast and 360dp language chips center cleanly',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final provider = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _NoOpScreenWake(),
        // Simulate missing peer voice asset so warning banner + CTA render.
        assetProbe: (path) async => path.contains('ringtone'),
        vibrationController: _NoOpVibration(),
      );
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        _wrapScreen(
          provider: provider,
          theme: GhostTheme.light(),
          child: const StealthTriggerScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final ctaFinder = find.byKey(const Key('audio_warning_record_voice_cta'));
      await tester.ensureVisible(ctaFinder);
      final ctaSize = tester.getSize(ctaFinder);
      expect(ctaSize.height, greaterThanOrEqualTo(48));

      final ctaButton = tester.widget<TextButton>(ctaFinder);
      expect(
        ctaButton.style?.foregroundColor?.resolve(<WidgetState>{}),
        GhostPalette.light.warningText,
      );

      final cebuanoText = tester.widget<Text>(find.text('Cebuano / Bisaya'));
      expect(cebuanoText.textAlign, TextAlign.center);
    });
  });
}
