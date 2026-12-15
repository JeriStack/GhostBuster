import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_client/l10n/app_localizations.dart';
import 'package:frontend_client/main.dart';
import 'package:frontend_client/screens/stealth_blackout_screen.dart';

Widget _wrapLocalized(Widget child, {Locale locale = const Locale('en')}) {
  return MaterialApp(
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

Future<void> _doubleTap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(finder);
  await tester.pump();
}

void main() {
  group('StealthBlackoutScreen — visuals & hint fade', () {
    testWidgets('renders pure #000000 background and fades hint after duration',
        (tester) async {
      await tester.pumpWidget(
        _wrapLocalized(
          StealthBlackoutScreen(
            isCountingDown: false,
            remainingSeconds: 30,
            onArm: () {},
            onCancel: () {},
            onExit: () {},
            enableSystemUiChanges: false,
            hintFadeDuration: const Duration(milliseconds: 500),
          ),
        ),
      );
      await tester.pump();

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, const Color(0xFF000000));

      final coloredBox = tester.widget<ColoredBox>(
        find
            .descendant(
              of: find.byType(StealthBlackoutScreen),
              matching: find.byType(ColoredBox),
            )
            .first,
      );
      expect(coloredBox.color, const Color(0xFF000000));

      expect(
        find.text('Double-tap to arm · Long-press to exit'),
        findsOneWidget,
      );
      expect(
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
        1.0,
      );

      // Still visible just before hintFadeDuration elapses.
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
        1.0,
      );

      // Fades to full blackout (opacity 0.0) once hintFadeDuration elapses.
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
        0.0,
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
        0.0,
      );
    });

    testWidgets(
        're-shows armed hint when isCountingDown changes, not on remainingSeconds ticks',
        (tester) async {
      bool armed = false;
      int remaining = 30;
      late StateSetter hostSetState;

      await tester.pumpWidget(
        _wrapLocalized(
          StatefulBuilder(
            builder: (context, setState) {
              hostSetState = setState;
              return StealthBlackoutScreen(
                isCountingDown: armed,
                remainingSeconds: remaining,
                onArm: () => setState(() => armed = true),
                onCancel: () {},
                onExit: () {},
                enableSystemUiChanges: false,
                hintFadeDuration: const Duration(milliseconds: 300),
              );
            },
          ),
        ),
      );

      // Fade initial idle hint out completely.
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
        0.0,
      );

      // Transition to armed: subtle armed hint briefly re-appears.
      hostSetState(() => armed = true);
      await tester.pump();
      expect(find.text('Armed · Long-press to cancel'), findsOneWidget);
      expect(
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
        1.0,
      );

      // Fades back to pitch black after hintFadeDuration.
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
        0.0,
      );

      // Countdown second ticks must NOT re-show the hint.
      hostSetState(() => remaining = 29);
      await tester.pump();
      expect(
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
        0.0,
      );
    });

    testWidgets('disposing before hintFadeDuration cancels timer cleanly',
        (tester) async {
      await tester.pumpWidget(
        _wrapLocalized(
          StealthBlackoutScreen(
            isCountingDown: false,
            remainingSeconds: 30,
            onArm: () {},
            onCancel: () {},
            onExit: () {},
            enableSystemUiChanges: false,
            hintFadeDuration: const Duration(seconds: 10),
          ),
        ),
      );
      await tester.pump();

      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    });
  });

  group('StealthBlackoutScreen — covert gestures & haptics', () {
    testWidgets(
        'double-tap arms once when idle with haptic pulse and is ignored when already armed',
        (tester) async {
      final events = <String>[];
      bool armed = false;

      await tester.pumpWidget(
        _wrapLocalized(
          StatefulBuilder(
            builder: (context, setState) {
              return StealthBlackoutScreen(
                isCountingDown: armed,
                remainingSeconds: 30,
                onArm: () {
                  events.add('arm');
                  setState(() => armed = true);
                },
                onCancel: () => events.add('cancel'),
                onExit: () => events.add('exit'),
                enableSystemUiChanges: false,
                onHapticPulse: () => events.add('haptic'),
              );
            },
          ),
        ),
      );

      await _doubleTap(tester, find.byType(StealthBlackoutScreen));
      expect(armed, isTrue);
      expect(events, ['haptic', 'arm']);

      // Subsequent double-tap while counting down must be ignored.
      await _doubleTap(tester, find.byType(StealthBlackoutScreen));
      expect(events, ['haptic', 'arm']);
      await tester.pump(const Duration(milliseconds: 500));
    });

    testWidgets('long-press exits without cancel when idle', (tester) async {
      final events = <String>[];

      await tester.pumpWidget(
        _wrapLocalized(
          StealthBlackoutScreen(
            isCountingDown: false,
            remainingSeconds: 30,
            onArm: () => events.add('arm'),
            onCancel: () => events.add('cancel'),
            onExit: () => events.add('exit'),
            enableSystemUiChanges: false,
            onHapticPulse: () => events.add('haptic'),
          ),
        ),
      );

      await tester.longPress(find.byType(StealthBlackoutScreen));
      await tester.pump();

      expect(events, ['haptic', 'exit']);
    });

    testWidgets('long-press cancels then exits when counting down',
        (tester) async {
      final events = <String>[];

      await tester.pumpWidget(
        _wrapLocalized(
          StealthBlackoutScreen(
            isCountingDown: true,
            remainingSeconds: 15,
            onArm: () => events.add('arm'),
            onCancel: () => events.add('cancel'),
            onExit: () => events.add('exit'),
            enableSystemUiChanges: false,
            onHapticPulse: () => events.add('haptic'),
          ),
        ),
      );

      await tester.longPress(find.byType(StealthBlackoutScreen));
      await tester.pump();

      expect(events, ['haptic', 'cancel', 'exit']);
    });

    testWidgets('haptic failure is contained and still invokes callbacks',
        (tester) async {
      var armCalls = 0;

      await tester.pumpWidget(
        _wrapLocalized(
          StealthBlackoutScreen(
            isCountingDown: false,
            remainingSeconds: 30,
            onArm: () => armCalls++,
            onCancel: () {},
            onExit: () {},
            enableSystemUiChanges: false,
            onHapticPulse: () => Future<void>.error(Exception('no motor')),
          ),
        ),
      );

      await _doubleTap(tester, find.byType(StealthBlackoutScreen));
      expect(armCalls, 1);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(milliseconds: 500));
    });
  });

  group('StealthBlackoutScreen — PopScope back button & System UI', () {
    testWidgets('back navigation cancels if counting down then exits',
        (tester) async {
      final events = <String>[];

      await tester.pumpWidget(
        _wrapLocalized(
          StealthBlackoutScreen(
            isCountingDown: true,
            remainingSeconds: 20,
            onArm: () => events.add('arm'),
            onCancel: () => events.add('cancel'),
            onExit: () => events.add('exit'),
            enableSystemUiChanges: false,
          ),
        ),
      );

      final context = tester.element(find.byType(StealthBlackoutScreen));
      await Navigator.of(context).maybePop();
      await tester.pump();

      expect(events, ['cancel', 'exit']);
    });

    testWidgets('back navigation only exits when idle', (tester) async {
      final events = <String>[];

      await tester.pumpWidget(
        _wrapLocalized(
          StealthBlackoutScreen(
            isCountingDown: false,
            remainingSeconds: 20,
            onArm: () => events.add('arm'),
            onCancel: () => events.add('cancel'),
            onExit: () => events.add('exit'),
            enableSystemUiChanges: false,
          ),
        ),
      );

      final context = tester.element(find.byType(StealthBlackoutScreen));
      await Navigator.of(context).maybePop();
      await tester.pump();

      expect(events, ['exit']);
    });

    testWidgets(
        'enters immersiveSticky on mount and restores manual overlays on dispose',
        (tester) async {
      final uiModeCalls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'SystemChrome.setEnabledSystemUIMode' ||
            call.method == 'SystemChrome.setEnabledSystemUIOverlays') {
          uiModeCalls.add('${call.method}:${call.arguments}');
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      await tester.pumpWidget(
        _wrapLocalized(
          StealthBlackoutScreen(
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
      expect(uiModeCalls, [
        'SystemChrome.setEnabledSystemUIMode:SystemUiMode.immersiveSticky',
      ]);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(uiModeCalls, [
        'SystemChrome.setEnabledSystemUIMode:SystemUiMode.immersiveSticky',
        'SystemChrome.setEnabledSystemUIOverlays:[SystemUiOverlay.top, SystemUiOverlay.bottom]',
      ]);
    });

    testWidgets(
        'skips SystemChrome mode calls when enableSystemUiChanges=false',
        (tester) async {
      final uiModeCalls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'SystemChrome.setEnabledSystemUIMode') {
          uiModeCalls.add('${call.arguments}');
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      await tester.pumpWidget(
        _wrapLocalized(
          StealthBlackoutScreen(
            isCountingDown: false,
            remainingSeconds: 30,
            onArm: () {},
            onCancel: () {},
            onExit: () {},
            enableSystemUiChanges: false,
          ),
        ),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(uiModeCalls, isEmpty);
    });
  });

  group('StealthBlackoutScreen — accessibility & localization', () {
    testWidgets('semantics arm and exit actions work safely for screen readers',
        (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        final events = <String>[];
        bool armed = false;

        await tester.pumpWidget(
          _wrapLocalized(
            StatefulBuilder(
              builder: (context, setState) {
                return StealthBlackoutScreen(
                  isCountingDown: armed,
                  remainingSeconds: 30,
                  onArm: () {
                    events.add('arm');
                    setState(() => armed = true);
                  },
                  onCancel: () => events.add('cancel'),
                  onExit: () => events.add('exit'),
                  enableSystemUiChanges: false,
                  onHapticPulse: () => events.add('haptic'),
                );
              },
            ),
          ),
        );
        await tester.pump();

        final armFinder = find.semantics.byLabel('Arm simulated call');
        final exitFinder = find.semantics.byLabel('Exit stealth mode');
        expect(armFinder, findsOneWidget);
        expect(exitFinder, findsOneWidget);

        tester.semantics.tap(armFinder);
        await tester.pump();
        expect(armed, isTrue);
        expect(events, ['haptic', 'arm']);

        // Once armed, the arm action is removed so screen-reader users don't
        // double-trigger, while exit remains available.
        expect(find.semantics.byLabel('Arm simulated call'), findsNothing);
        expect(exitFinder, findsOneWidget);

        tester.semantics.tap(exitFinder);
        await tester.pump();
        expect(events, ['haptic', 'arm', 'haptic', 'cancel', 'exit']);
      } finally {
        semantics.dispose();
      }
    });

    testWidgets('keyboard shortcuts Enter and Escape arm and exit safely',
        (tester) async {
      final events = <String>[];
      bool armed = false;

      await tester.pumpWidget(
        _wrapLocalized(
          StatefulBuilder(
            builder: (context, setState) {
              return StealthBlackoutScreen(
                isCountingDown: armed,
                remainingSeconds: 30,
                onArm: () {
                  events.add('arm');
                  setState(() => armed = true);
                },
                onCancel: () => events.add('cancel'),
                onExit: () => events.add('exit'),
                enableSystemUiChanges: false,
                onHapticPulse: () => events.add('haptic'),
              );
            },
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(armed, isTrue);
      expect(events, ['haptic', 'arm']);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(events, ['haptic', 'arm', 'haptic', 'cancel', 'exit']);
    });

    final expectedHints = <String, (String, String, String, String)>{
      'en': (
        'Double-tap to arm · Long-press to exit',
        'Armed · Long-press to cancel',
        'Arm simulated call',
        'Exit stealth mode',
      ),
      'tl': (
        'I-double tap para ihanda · Pindutin nang matagal para lumabas',
        'Nakahanda · Pindutin nang matagal para ikansela',
        'Ihanda ang huwad na tawag',
        'Lumabas sa palihim na mode',
      ),
      'ceb': (
        'I-double tap aron andamon · Pindota og dugay aron mogawas',
        'Andam na · Pindota og dugay aron ikansela',
        'Andama ang pekeng tawag',
        'Gawas sa tago nga mode',
      ),
    };

    for (final entry in expectedHints.entries) {
      final code = entry.key;
      final (idleHint, armedHint, armAction, exitAction) = entry.value;

      testWidgets(
          'renders cleanly on 320x568 @ 1.5x in $code (idle and armed states)',
          (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;
          tester.platformDispatcher.textScaleFactorTestValue = 1.5;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

          await tester.pumpWidget(
            _wrapLocalized(
              StealthBlackoutScreen(
                isCountingDown: false,
                remainingSeconds: 30,
                onArm: () {},
                onCancel: () {},
                onExit: () {},
                enableSystemUiChanges: false,
              ),
              locale: Locale(code),
            ),
          );
          await tester.pump();

          expect(
            tester.takeException(),
            isNull,
            reason: 'idle overflow in $code',
          );
          expect(find.text(idleHint), findsOneWidget);
          expect(find.bySemanticsLabel(armAction), findsOneWidget);
          expect(find.bySemanticsLabel(exitAction), findsOneWidget);

          await tester.pumpWidget(
            _wrapLocalized(
              StealthBlackoutScreen(
                isCountingDown: true,
                remainingSeconds: 12,
                onArm: () {},
                onCancel: () {},
                onExit: () {},
                enableSystemUiChanges: false,
              ),
              locale: Locale(code),
            ),
          );
          await tester.pump();

          expect(
            tester.takeException(),
            isNull,
            reason: 'armed overflow in $code',
          );
          expect(find.text(armedHint), findsOneWidget);
          expect(find.bySemanticsLabel(exitAction), findsOneWidget);
        } finally {
          semantics.dispose();
        }
      });
    }
  });
}
