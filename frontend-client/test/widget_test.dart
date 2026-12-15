import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_client/main.dart';
import 'package:frontend_client/models/call_state.dart';
import 'package:frontend_client/providers/call_provider.dart';

Widget _appWithCaller() {
  final provider = CallProvider();
  provider.setPersona(
    const CallerPersona(
      id: 'custom_test_contact',
      name: 'Taylor Example',
      number: '+1 (555) 010-0100',
      isCustom: true,
    ),
  );
  return GhostBusterApp(provider: provider);
}

void main() {
  testWidgets('setup previews a static countdown with the selected delay', (
    tester,
  ) async {
    await tester.pumpWidget(_appWithCaller());
    await tester.pumpAndSettle();

    expect(find.text('ARM STEALTH MODE'), findsOneWidget);
    await tester.tap(find.text('1 min'));
    await tester.pump();

    final armButton = find.text('ARM STEALTH MODE');
    await tester.ensureVisible(armButton);
    await tester.tap(armButton);
    await tester.pumpAndSettle();

    expect(find.text('01:00'), findsOneWidget);
    expect(find.text('SILENT COUNTDOWN'), findsOneWidget);

    final cancelButton = find.text('CANCEL');
    await tester.ensureVisible(cancelButton);
    await tester.tap(cancelButton);
    await tester.pumpAndSettle();
    expect(find.text('ARM STEALTH MODE'), findsOneWidget);
  });

  testWidgets('preview flow shows incoming, active, ended, and setup screens', (
    tester,
  ) async {
    await tester.pumpWidget(_appWithCaller());
    await tester.pumpAndSettle();

    final armButton = find.text('ARM STEALTH MODE');
    await tester.ensureVisible(armButton);
    await tester.tap(armButton);
    await tester.pumpAndSettle();

    final incomingPreview = find.text('Preview incoming call screen');
    await tester.ensureVisible(incomingPreview);
    await tester.tap(incomingPreview);
    await tester.pumpAndSettle();
    expect(find.text('Incoming call...'), findsOneWidget);
    expect(find.text('Taylor Example'), findsOneWidget);

    final answerButton = find.byIcon(Icons.call_rounded);
    await tester.ensureVisible(answerButton);
    await tester.tap(answerButton);
    await tester.pumpAndSettle();
    // Phase 9: the live flow shows the provider's real simulated duration,
    // which starts at 00:00 (previously a hard-coded 00:18 placeholder).
    expect(find.text('00:00'), findsOneWidget);

    final muteButton = find.text('Mute');
    await tester.ensureVisible(muteButton);
    await tester.tap(muteButton);
    await tester.pump();
    expect(find.text('Unmute'), findsOneWidget);

    await tester.tap(find.text('Keypad'));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);

    final hideKeypad = find.text('Hide Keypad');
    await tester.ensureVisible(hideKeypad);
    await tester.tap(hideKeypad);
    await tester.pump();

    final endCall = find.byIcon(Icons.call_end_rounded);
    await tester.ensureVisible(endCall);
    await tester.tap(endCall);
    await tester.pumpAndSettle();
    expect(find.text('Call ended'), findsOneWidget);

    final returnButton = find.text('RETURN TO SETUP');
    await tester.ensureVisible(returnButton);
    await tester.tap(returnButton);
    await tester.pumpAndSettle();
    expect(find.text('ARM STEALTH MODE'), findsOneWidget);
  });

  testWidgets('setup delay chips update countdown and omit legacy script UI', (
    tester,
  ) async {
    await tester.pumpWidget(_appWithCaller());
    await tester.pumpAndSettle();

    expect(find.text('Generate with AI'), findsNothing);
    expect(find.text('VOICE SCRIPT'), findsNothing);
    expect(find.text('SITUATION / EVENT'), findsNothing);

    final thirtySec = find.text('30 sec');
    await tester.ensureVisible(thirtySec);
    await tester.tap(thirtySec);
    await tester.pump();

    await tester.tap(find.text('ARM STEALTH MODE'));
    await tester.pumpAndSettle();
    expect(find.text('00:30'), findsOneWidget);

    final cancelButton = find.text('CANCEL');
    await tester.ensureVisible(cancelButton);
    await tester.tap(cancelButton);
    await tester.pumpAndSettle();
    expect(find.text('ARM STEALTH MODE'), findsOneWidget);
  });
}
