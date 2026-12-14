import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_client/l10n/app_localizations.dart';
import 'package:frontend_client/main.dart';
import 'package:frontend_client/models/call_state.dart';
import 'package:frontend_client/providers/call_provider.dart';
import 'package:frontend_client/screens/active_call_ui.dart';
import 'package:frontend_client/screens/screen_preview_host.dart';
import 'package:frontend_client/services/device_services.dart';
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

class _FakeProximitySensorController implements ProximitySensorController {
  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  final List<bool> monitoringCalls = [];
  bool isMonitoring = false;
  bool isDisposed = false;
  Object? nextEnableError;
  bool throwSynchronously = false;

  @override
  Stream<bool> get onProximityChanged => _controller.stream;

  void emitNear(bool near) {
    if (!_controller.isClosed) {
      _controller.add(near);
    }
  }

  void emitError(Object error) {
    if (!_controller.isClosed) {
      _controller.addError(error);
    }
  }

  @override
  Future<void> setMonitoringEnabled(bool enabled) async {
    monitoringCalls.add(enabled);
    if (nextEnableError != null) {
      final error = nextEnableError!;
      nextEnableError = null;
      if (throwSynchronously) {
        throw error;
      }
      return Future<void>.error(error);
    }
    isMonitoring = enabled;
  }

  @override
  void dispose() {
    isDisposed = true;
    isMonitoring = false;
    if (!_controller.isClosed) {
      unawaited(_controller.close());
    }
  }
}

class _ThrowingStreamProximityController implements ProximitySensorController {
  final List<bool> monitoringCalls = [];
  bool isDisposed = false;

  @override
  Stream<bool> get onProximityChanged => throw StateError('stream unavailable');

  @override
  Future<void> setMonitoringEnabled(bool enabled) {
    monitoringCalls.add(enabled);
    throw StateError('sync monitoring failure');
  }

  @override
  void dispose() {
    isDisposed = true;
  }
}

Future<bool> _allAssetsPresent(String _) async => true;

CallProvider _makeProvider({
  required ProximitySensorController proximitySensor,
}) {
  return CallProvider(
    audioService: RecordingAudioService(),
    screenWake: _NoOpScreenWake(),
    assetProbe: _allAssetsPresent,
    vibrationController: _NoOpVibration(),
    proximitySensor: proximitySensor,
  );
}

void _enterActiveCall(CallProvider provider) {
  provider.startCountdown();
  provider.triggerRinging();
  provider.answerCall();
  expect(provider.state, CallLifecycleState.active);
}

Widget _wrapLocalized({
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
  TestWidgetsFlutterBinding.ensureInitialized();

  const screenChannel = MethodChannel('ghostbuster/screen');
  const proximityChannel = EventChannel('ghostbuster/proximity');

  group('PlatformProximitySensorController', () {
    tearDown(() {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(screenChannel, null);
      messenger.setMockStreamHandler(proximityChannel, null);
    });

    test(
      'forwards setProximityMonitoringEnabled, lazily subscribes, emits bools, and ignores non-bools',
      () async {
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        final methodCalls = <MethodCall>[];
        var listenCount = 0;
        var cancelCount = 0;
        MockStreamHandlerEventSink? activeSink;

        messenger.setMockMethodCallHandler(screenChannel, (call) async {
          methodCalls.add(call);
          if (call.method == 'setProximityMonitoringEnabled') {
            return true;
          }
          return null;
        });

        messenger.setMockStreamHandler(
          proximityChannel,
          MockStreamHandler.inline(
            onListen: (arguments, events) {
              listenCount++;
              activeSink = events;
            },
            onCancel: (arguments) {
              cancelCount++;
              activeSink = null;
            },
          ),
        );

        final controller = PlatformProximitySensorController();
        final received = <bool>[];
        final sub = controller.onProximityChanged.listen(received.add);
        addTearDown(() async {
          await sub.cancel();
          controller.dispose();
        });

        // Lazy subscription: EventChannel is not listened to before monitoring starts.
        await Future<void>.delayed(Duration.zero);
        expect(listenCount, 0);

        await controller.setMonitoringEnabled(true);
        await Future<void>.delayed(Duration.zero);

        expect(listenCount, 1);
        expect(methodCalls.length, 1);
        expect(methodCalls.single.method, 'setProximityMonitoringEnabled');
        expect(methodCalls.single.arguments, isTrue);

        activeSink!.success(true);
        activeSink!.success('ignored');
        activeSink!.success(123);
        activeSink!.success(null);
        activeSink!.success(false);
        await Future<void>.delayed(Duration.zero);

        expect(received, [true, false]);

        await controller.setMonitoringEnabled(false);
        await Future<void>.delayed(Duration.zero);

        expect(cancelCount, 1);
        expect(methodCalls.length, 2);
        expect(methodCalls.last.method, 'setProximityMonitoringEnabled');
        expect(methodCalls.last.arguments, isFalse);
      },
    );

    test(
      'swallows MissingPluginException, PlatformException, and stream errors without throwing',
      () async {
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

        final controller = PlatformProximitySensorController();
        final errors = <Object>[];
        final received = <bool>[];
        final sub = controller.onProximityChanged.listen(
          received.add,
          onError: errors.add,
        );
        addTearDown(() async {
          await sub.cancel();
          controller.dispose();
        });

        // No handlers registered -> MissingPluginException must not throw.
        await expectLater(controller.setMonitoringEnabled(true), completes);
        await expectLater(controller.setMonitoringEnabled(false), completes);
        await Future<void>.delayed(Duration.zero);
        expect(errors, isEmpty);

        // Register handlers that emit PlatformException and stream error.
        messenger.setMockMethodCallHandler(screenChannel, (call) async {
          throw PlatformException(code: 'SENSOR_ERR', message: 'failed');
        });
        await expectLater(controller.setMonitoringEnabled(true), completes);

        messenger.setMockMethodCallHandler(screenChannel, (call) async => true);
        MockStreamHandlerEventSink? activeSink;
        messenger.setMockStreamHandler(
          proximityChannel,
          MockStreamHandler.inline(
            onListen: (_, events) => activeSink = events,
            onCancel: (_) => activeSink = null,
          ),
        );

        await expectLater(controller.setMonitoringEnabled(true), completes);
        await Future<void>.delayed(Duration.zero);
        activeSink?.error(code: 'STREAM_ERR', message: 'broken');
        activeSink?.success(true);
        await Future<void>.delayed(Duration.zero);

        expect(errors, isEmpty);
        expect(received, [true]);
      },
    );

    test(
      'cleans up subscription when native reports sensor unavailable (false)',
      () async {
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        var cancelCount = 0;

        messenger.setMockMethodCallHandler(screenChannel, (call) async {
          return false;
        });
        messenger.setMockStreamHandler(
          proximityChannel,
          MockStreamHandler.inline(
            onListen: (_, __) {},
            onCancel: (_) => cancelCount++,
          ),
        );

        final controller = PlatformProximitySensorController();
        addTearDown(controller.dispose);

        await controller.setMonitoringEnabled(true);
        await Future<void>.delayed(Duration.zero);

        expect(cancelCount, 1);
      },
    );

    test(
      'rapid disable followed by re-enable does not send stale false after true, and dispose still disables native',
      () async {
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        final screenArgs = <Object?>[];

        messenger.setMockMethodCallHandler(screenChannel, (call) async {
          if (call.method == 'setProximityMonitoringEnabled') {
            screenArgs.add(call.arguments);
            return true;
          }
          return null;
        });

        messenger.setMockStreamHandler(
          proximityChannel,
          MockStreamHandler.inline(
            onListen: (_, __) {},
            onCancel: (_) {},
          ),
        );

        final controller = PlatformProximitySensorController();
        addTearDown(controller.dispose);

        await controller.setMonitoringEnabled(true);
        expect(screenArgs, [true]);

        // Start disabling (suspends at await sub.cancel()) and immediately
        // re-enable before the cancel microtask resolves.
        final disableFuture = controller.setMonitoringEnabled(false);
        final reenableFuture = controller.setMonitoringEnabled(true);
        await Future.wait([disableFuture, reenableFuture]);

        // Must never emit a stale `false` after the newer `true`.
        expect(screenArgs, [true, true]);

        // Now verify dispose() while a disable is in flight still sends `false`.
        final pendingDisable = controller.setMonitoringEnabled(false);
        controller.dispose();
        await pendingDisable;

        expect(screenArgs, [true, true, false]);
      },
    );
  });

  group('CallProvider proximity integration', () {
    test(
      'enables monitoring only during active earpiece calls and ignores non-active states',
      () async {
        final sensor = _FakeProximitySensorController();
        final provider = _makeProvider(proximitySensor: sensor);
        addTearDown(provider.dispose);

        expect(provider.isProximityNear, isFalse);
        expect(sensor.monitoringCalls, isEmpty);

        // Ignore events in configuration.
        sensor.emitNear(true);
        await Future<void>.delayed(Duration.zero);
        expect(provider.isProximityNear, isFalse);

        // Countdown does not enable proximity monitoring.
        provider.startCountdown();
        expect(provider.state, CallLifecycleState.countdown);
        expect(sensor.monitoringCalls, isEmpty);
        sensor.emitNear(true);
        await Future<void>.delayed(Duration.zero);
        expect(provider.isProximityNear, isFalse);

        // Ringing does not enable proximity monitoring.
        provider.triggerRinging();
        expect(provider.state, CallLifecycleState.ringing);
        expect(sensor.monitoringCalls, isEmpty);
        sensor.emitNear(true);
        await Future<void>.delayed(Duration.zero);
        expect(provider.isProximityNear, isFalse);

        // Answer enables monitoring.
        provider.answerCall();
        expect(provider.state, CallLifecycleState.active);
        expect(sensor.monitoringCalls, [true]);

        sensor.emitNear(true);
        await Future<void>.delayed(Duration.zero);
        expect(provider.isProximityNear, isTrue);

        sensor.emitNear(false);
        await Future<void>.delayed(Duration.zero);
        expect(provider.isProximityNear, isFalse);
      },
    );

    test(
      'resets isProximityNear and disables monitoring on speaker toggle, endCall, pause, and dispose',
      () async {
        // 1. Speaker toggle resets near and disables; toggling back off re-enables.
        final sensor = _FakeProximitySensorController();
        final provider = _makeProvider(proximitySensor: sensor);
        _enterActiveCall(provider);
        expect(sensor.monitoringCalls, [true]);

        sensor.emitNear(true);
        await Future<void>.delayed(Duration.zero);
        expect(provider.isProximityNear, isTrue);

        provider.toggleSpeaker();
        expect(provider.isSpeakerOn, isTrue);
        expect(provider.isProximityNear, isFalse);
        expect(sensor.monitoringCalls, [true, false]);

        // Stale true while speakerphone is ON must be ignored.
        sensor.emitNear(true);
        await Future<void>.delayed(Duration.zero);
        expect(provider.isProximityNear, isFalse);

        // Toggling speakerphone off re-enables monitoring.
        provider.toggleSpeaker();
        expect(provider.isSpeakerOn, isFalse);
        expect(sensor.monitoringCalls, [true, false, true]);

        sensor.emitNear(true);
        await Future<void>.delayed(Duration.zero);
        expect(provider.isProximityNear, isTrue);

        // 2. endCall resets near and disables monitoring.
        provider.endCall();
        expect(provider.state, CallLifecycleState.ended);
        expect(provider.isProximityNear, isFalse);
        expect(sensor.monitoringCalls, [true, false, true, false]);

        // Stale true after endCall must be ignored.
        sensor.emitNear(true);
        await Future<void>.delayed(Duration.zero);
        expect(provider.isProximityNear, isFalse);
        provider.dispose();
        expect(sensor.isDisposed, isTrue);

        // 3. handleAppLifecycle(paused) resets near and disables monitoring.
        final sensorPause = _FakeProximitySensorController();
        final providerPause = _makeProvider(proximitySensor: sensorPause);
        _enterActiveCall(providerPause);
        sensorPause.emitNear(true);
        await Future<void>.delayed(Duration.zero);
        expect(providerPause.isProximityNear, isTrue);

        providerPause.handleAppLifecycle(AppLifecycleState.paused);
        expect(providerPause.state, CallLifecycleState.configuration);
        expect(providerPause.isProximityNear, isFalse);
        expect(sensorPause.monitoringCalls, [true, false]);
        providerPause.dispose();

        // 4. dispose() resets near, disables monitoring, and disposes controller.
        final sensorDispose = _FakeProximitySensorController();
        final providerDispose = _makeProvider(proximitySensor: sensorDispose);
        _enterActiveCall(providerDispose);
        sensorDispose.emitNear(true);
        await Future<void>.delayed(Duration.zero);
        expect(providerDispose.isProximityNear, isTrue);

        providerDispose.dispose();
        expect(providerDispose.isProximityNear, isFalse);
        expect(sensorDispose.monitoringCalls, [true, false]);
        expect(sensorDispose.isDisposed, isTrue);
      },
    );

    test(
      'contains controller exceptions and stream errors without breaking answerCall or toggleSpeaker',
      () async {
        final sensor = _FakeProximitySensorController();
        final provider = _makeProvider(proximitySensor: sensor);
        addTearDown(provider.dispose);

        sensor.nextEnableError = PlatformException(code: 'ERR');
        expect(() => _enterActiveCall(provider), returnsNormally);
        await Future<void>.delayed(Duration.zero);

        sensor.emitError(StateError('proximity boom'));
        await Future<void>.delayed(Duration.zero);

        sensor.nextEnableError = StateError('disable boom');
        sensor.throwSynchronously = true;
        expect(() => provider.toggleSpeaker(), returnsNormally);
        expect(provider.isSpeakerOn, isTrue);

        // Also test when onProximityChanged getter itself throws synchronously.
        final throwingSensor = _ThrowingStreamProximityController();
        final resilientProvider =
            _makeProvider(proximitySensor: throwingSensor);
        expect(() => _enterActiveCall(resilientProvider), returnsNormally);
        expect(() => resilientProvider.toggleSpeaker(), returnsNormally);
        resilientProvider.dispose();
        expect(throwingSensor.isDisposed, isTrue);
      },
    );

    test(
      'stays active across AppLifecycleState.inactive and re-syncs proximity monitoring on AppLifecycleState.resumed',
      () async {
        final sensor = _FakeProximitySensorController();
        final provider = _makeProvider(proximitySensor: sensor);
        addTearDown(provider.dispose);

        _enterActiveCall(provider);
        expect(sensor.monitoringCalls, [true]);

        // Transient inactive lifecycle keeps call active and monitoring enabled.
        provider.handleAppLifecycle(AppLifecycleState.inactive);
        expect(provider.state, CallLifecycleState.active);
        expect(sensor.monitoringCalls, [true]);

        // Resuming while on earpiece re-syncs monitoring as defense-in-depth.
        provider.handleAppLifecycle(AppLifecycleState.resumed);
        await Future<void>.delayed(Duration.zero);
        expect(provider.state, CallLifecycleState.active);
        expect(sensor.monitoringCalls, [true, true]);

        // While on speakerphone, resuming does not re-enable proximity monitoring.
        provider.toggleSpeaker();
        expect(sensor.monitoringCalls, [true, true, false]);
        provider.handleAppLifecycle(AppLifecycleState.resumed);
        await Future<void>.delayed(Duration.zero);
        expect(sensor.monitoringCalls, [true, true, false]);
      },
    );
  });

  group('ActiveCallScreen cheek-guard shield & ScreenPreviewHost', () {
    setUpAll(() async {
      expect(await loadSdkRoboto(), isTrue);
    });

    testWidgets(
      'renders opaque black shield with localized semantics and absorbs all taps when near',
      (tester) async {
        var endCalls = 0;
        var muteCalls = 0;
        var speakerCalls = 0;
        final dialed = <String>[];
        var isNear = true;

        Future<void> pumpWithLocale(Locale locale, bool near) async {
          isNear = near;
          await tester.pumpWidget(
            _wrapLocalized(
              locale: locale,
              child: ActiveCallScreen(
                script: 'Test script',
                onEndCall: () => endCalls++,
                onToggleMute: () => muteCalls++,
                onToggleSpeaker: () => speakerCalls++,
                onDialDigit: dialed.add,
                isProximityNear: isNear,
              ),
            ),
          );
          await tester.pump();
        }

        // Verify localized semantics in en, tl, ceb while near.
        for (final locale in const [
          Locale('en'),
          Locale('tl'),
          Locale('ceb')
        ]) {
          await pumpWithLocale(locale, true);
          final context = tester.element(find.byType(ActiveCallScreen));
          final l10n = AppLocalizations.of(context)!;

          final shield = find
              .byKey(const ValueKey<String>('active_call_proximity_shield'));
          expect(shield, findsOneWidget);

          final coloredBox = tester.widget<ColoredBox>(
            find.descendant(of: shield, matching: find.byType(ColoredBox)),
          );
          expect(coloredBox.color, Colors.black);

          expect(
            find.bySemanticsLabel(l10n.semanticsProximityScreenDimmed),
            findsOneWidget,
          );
        }

        // With isProximityNear == true in English, tapping End Call, Mute, Speaker, Keypad fires zero callbacks.
        await pumpWithLocale(const Locale('en'), true);
        await tester.tap(find.byIcon(Icons.call_end_rounded),
            warnIfMissed: false);
        await tester.tap(find.byIcon(Icons.mic_none_rounded),
            warnIfMissed: false);
        await tester.tap(find.byIcon(Icons.volume_down_rounded),
            warnIfMissed: false);
        await tester.tap(find.byIcon(Icons.dialpad_rounded),
            warnIfMissed: false);
        await tester.pump();

        expect(endCalls, 0);
        expect(muteCalls, 0);
        expect(speakerCalls, 0);
        expect(dialed, isEmpty);

        // Rebuild with isProximityNear: false -> shield removed and callbacks fire normally.
        await pumpWithLocale(const Locale('en'), false);
        expect(
          find.byKey(const ValueKey<String>('active_call_proximity_shield')),
          findsNothing,
        );

        await tester.tap(find.byIcon(Icons.mic_none_rounded));
        await tester.tap(find.byIcon(Icons.volume_down_rounded));
        await tester.tap(find.byIcon(Icons.dialpad_rounded));
        await tester.pump();
        await tester.ensureVisible(find.text('5'));
        await tester.tap(find.text('5'));
        await tester.ensureVisible(find.byIcon(Icons.call_end_rounded));
        await tester.tap(find.byIcon(Icons.call_end_rounded));
        await tester.pump();

        expect(muteCalls, 1);
        expect(speakerCalls, 1);
        expect(dialed, ['5']);
        expect(endCalls, 1);
      },
    );

    testWidgets(
      'excludes underlying call-control semantics and focus while proximity shield is active, and restores them when far',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          Future<void> pumpWithNear(bool near) async {
            await tester.pumpWidget(
              _wrapLocalized(
                locale: const Locale('en'),
                child: ActiveCallScreen(
                  script: 'Test script',
                  onEndCall: () {},
                  isProximityNear: near,
                ),
              ),
            );
            await tester.pump();
          }

          await pumpWithNear(true);
          final context = tester.element(find.byType(ActiveCallScreen));
          final l10n = AppLocalizations.of(context)!;

          expect(
            find.bySemanticsLabel(l10n.semanticsProximityScreenDimmed),
            findsOneWidget,
          );
          expect(find.bySemanticsLabel(l10n.semanticsEndCall), findsNothing);
          expect(find.bySemanticsLabel(l10n.semanticsToggleMute), findsNothing);
          expect(
            find.bySemanticsLabel(l10n.semanticsToggleSpeaker),
            findsNothing,
          );
          expect(
            find.bySemanticsLabel(l10n.semanticsToggleKeypad),
            findsNothing,
          );

          final excludeFocusFinder = find.descendant(
            of: find.byType(AbsorbPointer),
            matching: find.byType(ExcludeFocus),
          );
          expect(excludeFocusFinder, findsOneWidget);
          expect(
            tester.widget<ExcludeFocus>(excludeFocusFinder).excluding,
            isTrue,
          );

          await pumpWithNear(false);
          expect(
            find.bySemanticsLabel(l10n.semanticsProximityScreenDimmed),
            findsNothing,
          );
          expect(find.bySemanticsLabel(l10n.semanticsEndCall), findsOneWidget);
          expect(
            find.bySemanticsLabel(l10n.semanticsToggleMute),
            findsOneWidget,
          );
          expect(
            find.bySemanticsLabel(l10n.semanticsToggleSpeaker),
            findsOneWidget,
          );
          expect(
            find.bySemanticsLabel(l10n.semanticsToggleKeypad),
            findsOneWidget,
          );
          expect(
            tester.widget<ExcludeFocus>(excludeFocusFinder).excluding,
            isFalse,
          );
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'ActiveCallScreen renders cleanly at 320x568 @ 2.0x with proximity shield off and on',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        for (final near in [false, true]) {
          await tester.pumpWidget(
            _wrapLocalized(
              locale: const Locale('ceb'),
              child: ActiveCallScreen(
                script: 'Palihug ko og tabang, pauli na ko.',
                onEndCall: () {},
                isProximityNear: near,
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull,
              reason: '320x568 @ 2.0x near=$near');
        }
      },
    );

    testWidgets(
      'ScreenPreviewHost wires callProvider.isProximityNear into ActiveCallScreen',
      (tester) async {
        final sensor = _FakeProximitySensorController();
        final provider = _makeProvider(proximitySensor: sensor);
        addTearDown(provider.dispose);

        _enterActiveCall(provider);

        await tester.pumpWidget(
          _wrapLocalized(
            provider: provider,
            child: const ScreenPreviewHost(),
          ),
        );
        await tester.pump();

        expect(find.byType(ActiveCallScreen), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('active_call_proximity_shield')),
          findsNothing,
        );

        sensor.emitNear(true);
        await tester.pump();
        await tester.pump();

        expect(
          find.byKey(const ValueKey<String>('active_call_proximity_shield')),
          findsOneWidget,
        );
        final activeScreen =
            tester.widget<ActiveCallScreen>(find.byType(ActiveCallScreen));
        expect(activeScreen.isProximityNear, isTrue);

        // Toggling speaker removes the shield immediately.
        provider.toggleSpeaker();
        await tester.pump();

        expect(
          find.byKey(const ValueKey<String>('active_call_proximity_shield')),
          findsNothing,
        );

        // Ending the call stops the elapsed timer and leaves active state cleanly.
        provider.toggleSpeaker();
        sensor.emitNear(true);
        await tester.pump();
        await tester.pump();
        expect(
          find.byKey(const ValueKey<String>('active_call_proximity_shield')),
          findsOneWidget,
        );

        provider.endCall();
        await tester.pump();
        expect(
          find.byKey(const ValueKey<String>('active_call_proximity_shield')),
          findsNothing,
        );
      },
    );
  });
}
