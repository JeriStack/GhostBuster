import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_client/l10n/app_localizations.dart';
import 'package:frontend_client/main.dart';
import 'package:frontend_client/models/call_state.dart';
import 'package:frontend_client/screens/active_call_ui.dart';
import 'package:frontend_client/screens/incoming_call_ui.dart';
import 'package:frontend_client/widgets/call_screen_components.dart';
import 'package:frontend_client/widgets/dial_pad_button.dart';
import 'package:frontend_client/widgets/slide_button.dart';

import 'helpers/real_fonts.dart';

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

void main() {
  group('v2.2 Call Screen Skins & Avatar Customization', () {
    for (final skinId in CallScreenSkin.ids) {
      testWidgets(
        'IncomingCallScreen ($skinId) renders avatar badge/color and invokes Answer & Decline',
        (tester) async {
          var answered = 0;
          var declined = 0;
          const customColor = 0xFF8C4A6B;
          const customBadge = '☕';

          await tester.pumpWidget(
            _wrapLocalized(
              IncomingCallScreen(
                callerName: 'Tita Marites',
                callerNumber: '+63 917 555 0199',
                callSkinId: skinId,
                avatarColorValue: customColor,
                avatarBadge: customBadge,
                onAnswer: () => answered++,
                onDecline: () => declined++,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(
            find.byKey(ValueKey<String>('incoming_call_skin_$skinId')),
            findsOneWidget,
          );
          expect(find.text('Tita Marites'), findsOneWidget);
          expect(find.text('+63 917 555 0199'), findsOneWidget);
          expect(find.text(customBadge), findsOneWidget);
          expect(find.byType(SlideButton), findsOneWidget);

          final avatarWidget = tester.widget<CallAvatar>(
            find.byType(CallAvatar),
          );
          expect(avatarWidget.colorValue, customColor);
          expect(avatarWidget.badge, customBadge);

          // Answer action button
          final answerIcon = find.byIcon(Icons.call_rounded);
          await tester.ensureVisible(answerIcon);
          await tester.tap(answerIcon);
          await tester.pump();
          expect(answered, 1);

          // Decline action button
          final declineIcon = find.byIcon(Icons.call_end_rounded);
          await tester.ensureVisible(declineIcon);
          await tester.tap(declineIcon);
          await tester.pump();
          expect(declined, 1);
        },
      );

      testWidgets(
        'ActiveCallScreen ($skinId) renders avatar badge/color and invokes End Call',
        (tester) async {
          var ended = 0;
          const customColor = 0xFF2B5B84;
          const customBadge = 'AG';

          await tester.pumpWidget(
            _wrapLocalized(
              ActiveCallScreen(
                callerName: 'Ate Grace',
                script: 'Please step outside right away.',
                durationText: '00:42',
                callSkinId: skinId,
                avatarColorValue: customColor,
                avatarBadge: customBadge,
                onEndCall: () => ended++,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(
            find.byKey(ValueKey<String>('active_call_skin_$skinId')),
            findsOneWidget,
          );
          expect(find.text('Ate Grace'), findsOneWidget);
          expect(find.text('00:42'), findsOneWidget);
          expect(find.text(customBadge), findsOneWidget);

          final avatarWidget = tester.widget<CallAvatar>(
            find.byType(CallAvatar),
          );
          expect(avatarWidget.colorValue, customColor);
          expect(avatarWidget.badge, customBadge);

          final endIcon = find.byIcon(Icons.call_end_rounded);
          await tester.ensureVisible(endIcon);
          await tester.tap(endIcon);
          await tester.pump();
          expect(ended, 1);
        },
      );
    }

    testWidgets('unknown callSkinId safely falls back to ghostbuster skin',
        (tester) async {
      await tester.pumpWidget(
        _wrapLocalized(
          IncomingCallScreen(
            callSkinId: 'nonexistent_skin',
            onAnswer: () {},
            onDecline: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('incoming_call_skin_ghostbuster')),
        findsOneWidget,
      );
    });
  });

  group('v2.2 Live DTMF Keypad Integration', () {
    testWidgets('tapping keypad digits 1, 5, *, 0, # invokes onDialDigit',
        (tester) async {
      final dialed = <String>[];

      await tester.pumpWidget(
        _wrapLocalized(
          ActiveCallScreen(
            script: 'Press extension digits to stay convincing.',
            onEndCall: () {},
            onDialDigit: dialed.add,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open keypad
      final keypadButton = find.byIcon(Icons.dialpad_rounded);
      await tester.ensureVisible(keypadButton);
      await tester.tap(keypadButton);
      await tester.pumpAndSettle();

      // All 12 standard telephone keys should be rendered
      expect(find.byType(DialPadButton), findsNWidgets(12));

      for (final digit in ['1', '5', '*', '0', '#']) {
        final keyFinder = find.widgetWithText(DialPadButton, digit);
        expect(keyFinder, findsOneWidget);
        await tester.ensureVisible(keyFinder);
        await tester.tap(keyFinder);
        await tester.pump();
      }

      expect(dialed, ['1', '5', '*', '0', '#']);

      // Hide keypad closes cleanly
      final hideButton = find.text('HIDE KEYPAD');
      await tester.ensureVisible(hideButton);
      await tester.tap(hideButton);
      await tester.pumpAndSettle();
      expect(find.byType(DialPadButton), findsNothing);
    });
  });

  group('v2.2 Localized Call Semantics (en, tl, ceb)', () {
    for (final locale in const [Locale('en'), Locale('tl'), Locale('ceb')]) {
      final code = locale.languageCode;

      testWidgets('IncomingCallScreen exposes localized semantics in $code',
          (tester) async {
        final semantics = tester.ensureSemantics();
        final l10n = lookupAppLocalizations(locale);

        await tester.pumpWidget(
          _wrapLocalized(
            IncomingCallScreen(
              onAnswer: () {},
              onDecline: () {},
            ),
            locale: locale,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.bySemanticsLabel(l10n.semanticsDeclineCall),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(l10n.semanticsAnswerCall),
          findsOneWidget,
        );

        semantics.dispose();
      });

      testWidgets(
          'ActiveCallScreen & keypad expose localized semantics in $code',
          (tester) async {
        final semantics = tester.ensureSemantics();
        final l10n = lookupAppLocalizations(locale);

        await tester.pumpWidget(
          _wrapLocalized(
            ActiveCallScreen(
              script: 'Localized accessibility verification.',
              onEndCall: () {},
              onDialDigit: (_) {},
            ),
            locale: locale,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.bySemanticsLabel(l10n.semanticsEndCall), findsOneWidget);
        expect(
          find.bySemanticsLabel(l10n.semanticsToggleMute),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(l10n.semanticsToggleKeypad),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(l10n.semanticsToggleSpeaker),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(l10n.semanticsToggleScript),
          findsOneWidget,
        );

        // Open keypad and verify localized digit + hide keypad semantics
        final keypadButton = find.byIcon(Icons.dialpad_rounded);
        await tester.ensureVisible(keypadButton);
        await tester.tap(keypadButton);
        await tester.pumpAndSettle();

        expect(
          find.bySemanticsLabel(l10n.semanticsDialDigit('1')),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(l10n.semanticsDialDigit('5')),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(l10n.semanticsDialDigit('*')),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(l10n.semanticsDialDigit('#')),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(l10n.semanticsHideKeypad),
          findsOneWidget,
        );

        semantics.dispose();
      });
    }
  });

  group('v2.2 Compact 320x568 @ 2.0x Text-Scale Overflow Safety', () {
    setUpAll(() async {
      expect(
        await loadSdkRoboto(),
        isTrue,
        reason:
            'Vendored Roboto font is required for deterministic layout tests',
      );
    });

    for (final locale in const [Locale('en'), Locale('tl'), Locale('ceb')]) {
      final code = locale.languageCode;

      for (final skinId in CallScreenSkin.ids) {
        testWidgets(
          'IncomingCallScreen ($skinId) fits 320x568 @ 2.0x in $code without overflow',
          (tester) async {
            tester.view.physicalSize = const Size(320, 568);
            tester.view.devicePixelRatio = 1.0;
            tester.platformDispatcher.textScaleFactorTestValue = 2.0;
            addTearDown(tester.view.reset);
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );

            await tester.pumpWidget(
              _wrapLocalized(
                IncomingCallScreen(
                  callerName: 'Landlord (Maintenance)',
                  callerNumber: '+63 917 555 0199',
                  callSkinId: skinId,
                  avatarColorValue: 0xFF2B5B84,
                  avatarBadge: 'LM',
                  onAnswer: () {},
                  onDecline: () {},
                ),
                locale: locale,
              ),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
          },
        );

        testWidgets(
          'ActiveCallScreen ($skinId, with keypad) fits 320x568 @ 2.0x in $code without overflow',
          (tester) async {
            tester.view.physicalSize = const Size(320, 568);
            tester.view.devicePixelRatio = 1.0;
            tester.platformDispatcher.textScaleFactorTestValue = 2.0;
            addTearDown(tester.view.reset);
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );

            await tester.pumpWidget(
              _wrapLocalized(
                ActiveCallScreen(
                  callerName: 'Landlord (Maintenance)',
                  script:
                      'Please step outside right now, there is an urgent delivery waiting at the gate.',
                  durationText: '01:23',
                  callSkinId: skinId,
                  avatarColorValue: 0xFF2E7A46,
                  avatarBadge: 'LM',
                  onEndCall: () {},
                  onDialDigit: (_) {},
                ),
                locale: locale,
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Open keypad at 2.0x text scale to verify DialPadButton & keypad rows do not overflow
            final keypadIcon = find.byIcon(Icons.dialpad_rounded);
            await tester.ensureVisible(keypadIcon);
            await tester.tap(keypadIcon);
            await tester.pumpAndSettle();

            expect(find.byType(DialPadButton), findsNWidgets(12));
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  });
}
