import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_client/l10n/app_localizations.dart';
import 'package:frontend_client/main.dart';
import 'package:frontend_client/models/call_state.dart';
import 'package:frontend_client/providers/call_provider.dart';
import 'package:frontend_client/screens/active_call_ui.dart';
import 'package:frontend_client/screens/incoming_call_ui.dart';
import 'package:frontend_client/screens/stealth_blackout_screen.dart';
import 'package:frontend_client/screens/stealth_trigger.dart';
import 'package:frontend_client/services/device_services.dart';
import 'package:frontend_client/services/setup_preferences_store.dart';
import 'package:provider/provider.dart';

import 'helpers/audio_fakes.dart';
import 'helpers/real_fonts.dart';

class _RecordingScreenWake implements ScreenWakeController {
  final List<bool> calls = [];

  @override
  Future<void> setKeepScreenOn(bool keepOn) async {
    calls.add(keepOn);
  }
}

class _RecordingVibrationController implements RingVibrationController {
  final List<String> events = [];
  bool isRunning = false;
  bool isDisposed = false;

  int get startCount => events.where((e) => e == 'start').length;
  int get stopCount => events.where((e) => e == 'stop').length;
  int get disposeCount => events.where((e) => e == 'dispose').length;

  @override
  void startRingingVibration() {
    if (isDisposed) return;
    isRunning = true;
    events.add('start');
  }

  @override
  void stop() {
    isRunning = false;
    events.add('stop');
  }

  @override
  void dispose() {
    isRunning = false;
    isDisposed = true;
    events.add('dispose');
  }
}

class _InMemorySetupBackend implements SetupPreferencesBackend {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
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

Future<void> _doubleTap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(finder);
  await tester.pump();
}

void main() {
  group('v2.1 Stealth Blackout Mode & Keep-Screen-On', () {
    testWidgets(
      'setup -> Stealth Blackout -> double-tap arm -> countdown -> ringing auto-exits blackout',
      (tester) async {
        final audio = RecordingAudioService();
        final wake = _RecordingScreenWake();
        final vibration = _RecordingVibrationController();
        final provider = CallProvider(
          audioService: audio,
          screenWake: wake,
          assetProbe: _allAssetsPresent,
          vibrationController: vibration,
        );
        provider.setPersona(CallerPersona.defaultPersona);

        await tester.pumpWidget(GhostBusterApp(provider: provider));
        await tester.pumpAndSettle();

        expect(provider.isStealthBlackout, isFalse);
        expect(provider.isScreenKeptOn, isFalse);

        // Enter Stealth Blackout from setup button.
        final blackoutButton = find.byKey(const Key('stealth_blackout_button'));
        expect(blackoutButton, findsOneWidget);
        await tester.ensureVisible(blackoutButton);
        await tester.tap(blackoutButton);
        await tester.pump();

        expect(provider.isStealthBlackout, isTrue);
        expect(provider.state, CallLifecycleState.configuration);
        expect(provider.isScreenKeptOn, isTrue);
        expect(wake.calls, [true]);
        expect(find.byType(StealthBlackoutScreen), findsOneWidget);

        // Covert double-tap arms the countdown while staying in blackout.
        await _doubleTap(tester, find.byType(StealthBlackoutScreen));
        expect(provider.state, CallLifecycleState.countdown);
        expect(provider.isStealthBlackout, isTrue);
        expect(provider.isScreenKeptOn, isTrue);
        expect(wake.calls, [true], reason: 'no redundant wake call');
        expect(find.byType(StealthBlackoutScreen), findsOneWidget);
        expect(find.text('Armed · Long-press to cancel'), findsOneWidget);

        // Countdown reaches zero -> ringing auto-exits blackout and shows call.
        await tester.pump(const Duration(seconds: 10));
        expect(provider.state, CallLifecycleState.ringing);
        expect(provider.isStealthBlackout, isFalse);
        expect(provider.isScreenKeptOn, isTrue);
        expect(find.byType(StealthBlackoutScreen), findsNothing);
        expect(find.byType(IncomingCallScreen), findsOneWidget);
        expect(vibration.isRunning, isTrue);

        // Decline releases wake and vibration cleanly.
        provider.declineCall();
        await tester.pump();
        expect(provider.isScreenKeptOn, isFalse);
        expect(wake.calls, [true, false]);
        expect(vibration.isRunning, isFalse);
      },
    );

    testWidgets(
      'long-press in Stealth Blackout cancels countdown, exits blackout, and releases wake',
      (tester) async {
        final audio = RecordingAudioService();
        final wake = _RecordingScreenWake();
        final provider = CallProvider(
          audioService: audio,
          screenWake: wake,
          assetProbe: _allAssetsPresent,
          vibrationController: _RecordingVibrationController(),
        );
        provider.setPersona(CallerPersona.defaultPersona);

        await tester.pumpWidget(GhostBusterApp(provider: provider));
        await tester.pumpAndSettle();

        final blackoutButton = find.byKey(const Key('stealth_blackout_button'));
        await tester.ensureVisible(blackoutButton);
        await tester.tap(blackoutButton);
        await tester.pump();
        expect(find.byType(StealthBlackoutScreen), findsOneWidget);
        expect(wake.calls, [true]);

        // Arm via double-tap.
        await _doubleTap(tester, find.byType(StealthBlackoutScreen));
        expect(provider.state, CallLifecycleState.countdown);
        expect(provider.isStealthBlackout, isTrue);

        // Long-press cancels countdown and exits Stealth Blackout back to setup.
        await tester.longPress(find.byType(StealthBlackoutScreen));
        await tester.pumpAndSettle();

        expect(provider.state, CallLifecycleState.configuration);
        expect(provider.isStealthBlackout, isFalse);
        expect(provider.isScreenKeptOn, isFalse);
        expect(wake.calls, [true, false]);
        expect(find.byType(StealthBlackoutScreen), findsNothing);
        expect(find.byType(StealthTriggerScreen), findsOneWidget);
        expect(audio.count('playRingtone'), 0);
      },
    );

    testWidgets(
      'tapping Stealth Blackout stops any active ringtone preview first',
      (tester) async {
        final audio = RecordingAudioService();
        final provider = CallProvider(
          audioService: audio,
          screenWake: _RecordingScreenWake(),
          assetProbe: _allAssetsPresent,
          vibrationController: _RecordingVibrationController(),
        );
        provider.setPersona(CallerPersona.defaultPersona);
        addTearDown(provider.dispose);

        await tester.pumpWidget(
          _wrapScreen(
            provider: provider,
            child: StealthTriggerScreen(audioService: audio),
          ),
        );
        await tester.pumpAndSettle();

        final previewButton = find.byKey(const Key('ringtone_preview_button'));
        await tester.ensureVisible(previewButton);
        await tester.tap(previewButton);
        await tester.pumpAndSettle();
        expect(audio.isPreviewPlaying, isTrue);

        final blackoutButton = find.byKey(const Key('stealth_blackout_button'));
        await tester.ensureVisible(blackoutButton);
        await tester.tap(blackoutButton);
        await tester.pump();

        expect(audio.count('stopPreview'), 1);
        expect(audio.isPreviewPlaying, isFalse);
        expect(provider.isStealthBlackout, isTrue);
      },
    );

    test(
        'blackout guardrails: only allowed in setup/countdown, clears on reset',
        () {
      fakeAsync((async) {
        final wake = _RecordingScreenWake();
        final provider = CallProvider(
          audioService: RecordingAudioService(),
          screenWake: wake,
          assetProbe: _allAssetsPresent,
          vibrationController: _RecordingVibrationController(),
        );

        provider.enterStealthBlackout();
        expect(provider.isStealthBlackout, isTrue);
        expect(provider.isScreenKeptOn, isTrue);

        // Reset clears blackout and releases screen wake.
        provider.reset();
        expect(provider.isStealthBlackout, isFalse);
        expect(provider.isScreenKeptOn, isFalse);
        expect(wake.calls, [true, false]);

        // Rejected during ringing, active, and ended.
        provider.triggerRinging();
        provider.enterStealthBlackout();
        expect(provider.isStealthBlackout, isFalse);

        provider.answerCall();
        provider.enterStealthBlackout();
        expect(provider.isStealthBlackout, isFalse);

        provider.endCall();
        provider.enterStealthBlackout();
        expect(provider.isStealthBlackout, isFalse);

        provider.dispose();
        async.flushMicrotasks();
      });
    });
  });

  group('v2.1 Automatic Ringing Timeout', () {
    test(
        'fires automatically after configured timeout and stops audio/vibration',
        () {
      fakeAsync((async) {
        final audio = RecordingAudioService();
        final vibration = _RecordingVibrationController();
        final provider = CallProvider(
          audioService: audio,
          screenWake: _RecordingScreenWake(),
          assetProbe: _allAssetsPresent,
          vibrationController: vibration,
        );

        provider.setRingingTimeoutSeconds(20);
        expect(provider.ringingTimeoutSeconds, 20);

        provider.startCountdown(delaySeconds: 10);
        async.elapse(const Duration(seconds: 10));
        expect(provider.state, CallLifecycleState.ringing);
        expect(vibration.isRunning, isTrue);

        // 19s elapsed: still ringing.
        async.elapse(const Duration(seconds: 19));
        expect(provider.state, CallLifecycleState.ringing);

        // 20s elapsed: auto-timeout ends call and stops vibration/audio.
        async.elapse(const Duration(seconds: 1));
        expect(provider.state, CallLifecycleState.ended);
        expect(vibration.isRunning, isFalse);
        expect(audio.log, ['playRingtone', 'stopAll']);
        expect(async.nonPeriodicTimerCount + async.periodicTimerCount, 0);

        provider.dispose();
        async.flushMicrotasks();
      });
    });

    test('ringing timeout timer is cancelled on answer, decline, and reset',
        () {
      fakeAsync((async) {
        final audio = RecordingAudioService();
        final provider = CallProvider(
          audioService: audio,
          screenWake: _RecordingScreenWake(),
          assetProbe: _allAssetsPresent,
          vibrationController: _RecordingVibrationController(),
        );

        provider.setRingingTimeoutSeconds(20);

        // 1. Answer cancels timeout so active call stays active past 20s.
        provider.triggerRinging();
        async.elapse(const Duration(seconds: 5));
        provider.answerCall();
        async.elapse(const Duration(seconds: 25));
        expect(provider.state, CallLifecycleState.active);
        expect(provider.activeDurationSeconds, 25);

        // 2. Decline cancels timeout cleanly.
        provider.endCall();
        provider.returnToSetup();
        provider.triggerRinging();
        async.elapse(const Duration(seconds: 3));
        provider.declineCall();
        expect(async.nonPeriodicTimerCount + async.periodicTimerCount, 0);
        async.elapse(const Duration(seconds: 30));
        expect(provider.state, CallLifecycleState.ended);

        // 3. Reset cancels timeout cleanly.
        provider.returnToSetup();
        provider.triggerRinging();
        async.elapse(const Duration(seconds: 3));
        provider.reset();
        expect(async.nonPeriodicTimerCount + async.periodicTimerCount, 0);
        async.elapse(const Duration(seconds: 30));
        expect(provider.state, CallLifecycleState.configuration);

        provider.dispose();
        async.flushMicrotasks();
      });
    });

    test('validates ringingTimeoutSeconds bounds and ignores invalid edits',
        () {
      final provider = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _RecordingScreenWake(),
        assetProbe: _allAssetsPresent,
        vibrationController: _RecordingVibrationController(),
      );
      addTearDown(provider.dispose);

      expect(CallSession.isValidRingingTimeout(0), isTrue);
      expect(CallSession.isValidRingingTimeout(15), isTrue);
      expect(CallSession.isValidRingingTimeout(20), isTrue);
      expect(CallSession.isValidRingingTimeout(35), isTrue);
      expect(CallSession.isValidRingingTimeout(60), isTrue);
      expect(CallSession.isValidRingingTimeout(120), isTrue);
      expect(CallSession.isValidRingingTimeout(-1), isFalse);
      expect(CallSession.isValidRingingTimeout(14), isFalse);
      expect(CallSession.isValidRingingTimeout(121), isFalse);

      provider.setRingingTimeoutSeconds(14);
      expect(provider.ringingTimeoutSeconds, 0);

      provider.setRingingTimeoutSeconds(35);
      expect(provider.ringingTimeoutSeconds, 35);

      provider.setRingingTimeoutSeconds(999);
      expect(provider.ringingTimeoutSeconds, 35);

      // Ignored mid-simulation.
      provider.startCountdown(delaySeconds: 10);
      provider.setRingingTimeoutSeconds(60);
      expect(provider.ringingTimeoutSeconds, 35);
      provider.cancelCountdown();
    });
  });

  group('v2.1 Auto-End on Voice Complete', () {
    test('off by default: voice completion does not end active call', () {
      fakeAsync((async) {
        final audio = RecordingAudioService();
        final provider = CallProvider(
          audioService: audio,
          screenWake: _RecordingScreenWake(),
          assetProbe: _allAssetsPresent,
          vibrationController: _RecordingVibrationController(),
        );

        expect(provider.autoEndOnVoiceComplete, isFalse);
        provider.triggerRinging();
        provider.answerCall();
        async.flushMicrotasks();

        audio.emitVoiceComplete();
        async.flushMicrotasks();

        expect(provider.state, CallLifecycleState.active);
        provider.dispose();
        async.flushMicrotasks();
      });
    });

    test('when enabled: auto-ends active call, ignored outside active state',
        () {
      fakeAsync((async) {
        final audio = RecordingAudioService();
        final provider = CallProvider(
          audioService: audio,
          screenWake: _RecordingScreenWake(),
          assetProbe: _allAssetsPresent,
          vibrationController: _RecordingVibrationController(),
        );

        provider.setAutoEndOnVoiceComplete(true);
        expect(provider.autoEndOnVoiceComplete, isTrue);

        // Ignored in configuration.
        audio.emitVoiceComplete();
        async.flushMicrotasks();
        expect(provider.state, CallLifecycleState.configuration);

        // Ignored in countdown.
        provider.startCountdown(delaySeconds: 10);
        audio.emitVoiceComplete();
        async.flushMicrotasks();
        expect(provider.state, CallLifecycleState.countdown);

        // Ignored in ringing.
        async.elapse(const Duration(seconds: 10));
        expect(provider.state, CallLifecycleState.ringing);
        audio.emitVoiceComplete();
        async.flushMicrotasks();
        expect(provider.state, CallLifecycleState.ringing);

        // Active call ends automatically on voice completion.
        provider.answerCall();
        async.elapse(const Duration(seconds: 4));
        expect(provider.state, CallLifecycleState.active);

        audio.emitVoiceComplete();
        async.flushMicrotasks();

        expect(provider.state, CallLifecycleState.ended);
        expect(provider.activeDurationSeconds, 4);
        expect(audio.log.last, 'stopAll');

        // Safe after dispose.
        provider.dispose();
        audio.emitVoiceComplete();
        async.flushMicrotasks();
      });
    });
  });

  group('v2.1 Live Speaker & Mute Audio Forwarding + ActiveCallScreen', () {
    test(
        'toggleSpeaker and toggleMute forward to AudioService and reset cleanly',
        () {
      fakeAsync((async) {
        final audio = RecordingAudioService();
        final provider = CallProvider(
          audioService: audio,
          screenWake: _RecordingScreenWake(),
          assetProbe: _allAssetsPresent,
          vibrationController: _RecordingVibrationController(),
        );

        // Ignored outside active state.
        provider.toggleSpeaker();
        provider.toggleMute();
        expect(audio.log, isEmpty);

        provider.triggerRinging();
        provider.answerCall();
        async.flushMicrotasks();

        provider.toggleSpeaker();
        async.flushMicrotasks();
        expect(provider.isSpeakerOn, isTrue);
        expect(audio.isSpeakerEnabled, isTrue);
        expect(audio.log.last, 'setSpeakerEnabled:true');

        provider.toggleMute();
        async.flushMicrotasks();
        expect(provider.isMuted, isTrue);
        expect(audio.isVoiceMuted, isTrue);
        expect(audio.log.last, 'setVoiceMuted:true');

        provider.toggleSpeaker();
        provider.toggleMute();
        async.flushMicrotasks();
        expect(provider.isSpeakerOn, isFalse);
        expect(provider.isMuted, isFalse);
        expect(audio.isSpeakerEnabled, isFalse);
        expect(audio.isVoiceMuted, isFalse);

        // Re-enable both and verify endCall resets both cleanly.
        provider.toggleSpeaker();
        provider.toggleMute();
        async.flushMicrotasks();
        provider.endCall();
        async.flushMicrotasks();

        expect(provider.isSpeakerOn, isFalse);
        expect(provider.isMuted, isFalse);
        expect(audio.isSpeakerEnabled, isFalse);
        expect(audio.isVoiceMuted, isFalse);
        expect(audio.log, contains('setSpeakerEnabled:false'));
        expect(audio.log, contains('setVoiceMuted:false'));
        expect(audio.log.last, 'stopAll');

        // Re-enter active, enable both, and verify reset() resets both cleanly.
        provider.returnToSetup();
        provider.triggerRinging();
        provider.answerCall();
        provider.toggleSpeaker();
        provider.toggleMute();
        async.flushMicrotasks();
        provider.reset();
        async.flushMicrotasks();

        expect(provider.isSpeakerOn, isFalse);
        expect(provider.isMuted, isFalse);
        expect(audio.isSpeakerEnabled, isFalse);
        expect(audio.isVoiceMuted, isFalse);

        provider.dispose();
        async.flushMicrotasks();
      });
    });

    testWidgets(
      'ActiveCallScreen buttons forward to provider and AudioService live',
      (tester) async {
        final audio = RecordingAudioService();
        final provider = CallProvider(
          audioService: audio,
          screenWake: _RecordingScreenWake(),
          assetProbe: _allAssetsPresent,
          vibrationController: _RecordingVibrationController(),
        );

        await tester.pumpWidget(GhostBusterApp(provider: provider));
        await tester.pumpAndSettle();

        provider.triggerRinging();
        provider.answerCall();
        await tester.pumpAndSettle();

        final speakerButton = find.text('Speaker');
        await tester.ensureVisible(speakerButton);
        await tester.tap(speakerButton);
        await tester.pump();
        expect(provider.isSpeakerOn, isTrue);
        expect(audio.isSpeakerEnabled, isTrue);

        final muteButton = find.text('Mute');
        await tester.ensureVisible(muteButton);
        await tester.tap(muteButton);
        await tester.pump();
        expect(provider.isMuted, isTrue);
        expect(audio.isVoiceMuted, isTrue);
        expect(find.text('Unmute'), findsOneWidget);

        provider.endCall();
        await tester.pump();
      },
    );

    testWidgets(
        'ActiveCallScreen standalone fallback still toggles local state',
        (tester) async {
      await tester.pumpWidget(
        _wrapScreen(
          child: ActiveCallScreen(
            script: 'Standalone test script',
            onEndCall: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Mute'));
      await tester.pump();
      expect(find.text('Unmute'), findsOneWidget);

      await tester.tap(find.text('Speaker'));
      await tester.pump();
      expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);
    });
  });

  group('v2.1 Ring Vibration Lifecycle', () {
    test(
        'starts on ringing and stops on answer/decline/timeout/lifecycle/dispose',
        () {
      fakeAsync((async) {
        final vibration = _RecordingVibrationController();
        final provider = CallProvider(
          audioService: RecordingAudioService(),
          screenWake: _RecordingScreenWake(),
          assetProbe: _allAssetsPresent,
          vibrationController: vibration,
        );

        // 1. Ringing via countdown -> answer stops vibration.
        provider.startCountdown(delaySeconds: 10);
        expect(vibration.startCount, 0);
        async.elapse(const Duration(seconds: 10));
        expect(vibration.startCount, 1);
        expect(vibration.isRunning, isTrue);

        provider.answerCall();
        expect(vibration.isRunning, isFalse);
        expect(vibration.stopCount, greaterThanOrEqualTo(1));

        // 2. End call + return -> triggerRinging -> decline stops vibration.
        provider.endCall();
        provider.returnToSetup();
        provider.triggerRinging();
        expect(vibration.startCount, 2);
        expect(vibration.isRunning, isTrue);

        provider.declineCall();
        expect(vibration.isRunning, isFalse);

        // 3. Timeout stops vibration.
        provider.returnToSetup();
        provider.setRingingTimeoutSeconds(20);
        provider.triggerRinging();
        expect(vibration.startCount, 3);
        expect(vibration.isRunning, isTrue);

        async.elapse(const Duration(seconds: 20));
        expect(provider.state, CallLifecycleState.ended);
        expect(vibration.isRunning, isFalse);

        // 4. Lifecycle pause while ringing stops vibration.
        provider.returnToSetup();
        provider.triggerRinging();
        expect(vibration.startCount, 4);
        expect(vibration.isRunning, isTrue);

        provider.handleAppLifecycle(AppLifecycleState.paused);
        expect(provider.state, CallLifecycleState.configuration);
        expect(vibration.isRunning, isFalse);

        // 5. Reset while ringing stops vibration.
        provider.triggerRinging();
        expect(vibration.isRunning, isTrue);
        provider.reset();
        expect(vibration.isRunning, isFalse);

        // 6. Dispose while ringing calls vibrationController.dispose().
        provider.triggerRinging();
        expect(vibration.isRunning, isTrue);
        provider.dispose();
        expect(vibration.isRunning, isFalse);
        expect(vibration.isDisposed, isTrue);
        expect(vibration.disposeCount, 1);
        async.flushMicrotasks();
      });
    });
  });

  group('v2.1 SetupPreferences Persistence & v1 Compatibility', () {
    test('persists ringingTimeoutSeconds and autoEndOnVoiceComplete round-trip',
        () async {
      final backend = _InMemorySetupBackend();
      final store = SetupPreferencesStore(backend: backend);

      final first = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _RecordingScreenWake(),
        assetProbe: _allAssetsPresent,
        preferencesStore: store,
        vibrationController: _RecordingVibrationController(),
      );
      first.setRingingTimeoutSeconds(35);
      first.setAutoEndOnVoiceComplete(true);
      await Future<void>.delayed(Duration.zero);
      first.dispose();

      final second = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _RecordingScreenWake(),
        assetProbe: _allAssetsPresent,
        preferencesStore: store,
        vibrationController: _RecordingVibrationController(),
      );
      await second.loadPreferences();

      expect(second.ringingTimeoutSeconds, 35);
      expect(second.autoEndOnVoiceComplete, isTrue);
      second.dispose();
    });

    test('decodes v1 JSON payloads omitting v2.1 keys with safe defaults', () {
      final v1Payload = jsonEncode({
        'persona_id': 'landlord',
        'ringtone_id': 'classic',
        'delay_seconds': 30,
        'script_language': 'tl',
        'locale_override': 'ceb',
      });

      final decoded = SetupPreferences.decode(v1Payload);
      expect(decoded.personaId, 'landlord');
      expect(decoded.ringtoneId, 'classic');
      expect(decoded.delaySeconds, 30);
      expect(decoded.scriptLanguage, 'tl');
      expect(decoded.localeOverride, 'ceb');
      expect(decoded.ringingTimeoutSeconds, 0);
      expect(decoded.autoEndOnVoiceComplete, isFalse);
    });

    test('rejects invalid ringing_timeout_seconds and auto_end types safely',
        () {
      final invalidPayload = jsonEncode({
        'persona_id': 'landlord',
        'ringing_timeout_seconds': 5, // below 15
        'auto_end_on_voice_complete': 'yes', // wrong type
      });

      final decoded = SetupPreferences.decode(invalidPayload);
      expect(decoded.personaId, 'landlord');
      expect(decoded.ringingTimeoutSeconds, 0);
      expect(decoded.autoEndOnVoiceComplete, isFalse);

      final aboveMax = SetupPreferences.decode(
        jsonEncode({'ringing_timeout_seconds': 180}),
      );
      expect(aboveMax.ringingTimeoutSeconds, 0);
    });
  });

  group('v2.1 Setup Controls UI & Compact 320x568 @ 1.5x Layout', () {
    setUpAll(() async {
      expect(await loadSdkRoboto(), isTrue);
    });

    testWidgets('ringing timeout chips and auto-hang-up toggle update provider',
        (tester) async {
      final provider = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _RecordingScreenWake(),
        assetProbe: _allAssetsPresent,
        vibrationController: _RecordingVibrationController(),
      );
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        _wrapScreen(
          provider: provider,
          child: const StealthTriggerScreen(),
        ),
      );
      await tester.pumpAndSettle();

      final chip35 = find.byKey(const Key('ringing_timeout_chip_35'));
      await tester.ensureVisible(chip35);
      await tester.tap(chip35);
      await tester.pump();
      expect(provider.ringingTimeoutSeconds, 35);

      final chipOff = find.byKey(const Key('ringing_timeout_chip_0'));
      await tester.ensureVisible(chipOff);
      await tester.tap(chipOff);
      await tester.pump();
      expect(provider.ringingTimeoutSeconds, 0);

      final autoEndSwitch = find.byKey(const Key('auto_end_voice_switch'));
      await tester.ensureVisible(autoEndSwitch);
      await tester.tap(autoEndSwitch);
      await tester.pump();
      expect(provider.autoEndOnVoiceComplete, isTrue);
    });

    for (final code in ['en', 'tl', 'ceb']) {
      testWidgets(
        'setup screen with v2.1 controls fits 320x568 @ 1.5x in $code without overflow',
        (tester) async {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;
          tester.platformDispatcher.textScaleFactorTestValue = 1.5;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

          final provider = CallProvider(
            audioService: RecordingAudioService(),
            screenWake: _RecordingScreenWake(),
            assetProbe: _allAssetsPresent,
            vibrationController: _RecordingVibrationController(),
          );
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
              reason: 'initial render $code');

          for (final key in const [
            Key('ringing_timeout_chip_0'),
            Key('ringing_timeout_chip_60'),
            Key('auto_end_voice_switch'),
            Key('stealth_blackout_button'),
          ]) {
            final finder = find.byKey(key);
            expect(finder, findsOneWidget, reason: '$key in $code');
            await tester.ensureVisible(finder);
            await tester.pump();
            expect(tester.takeException(), isNull, reason: '$key scroll $code');
          }
        },
      );
    }
  });
}
