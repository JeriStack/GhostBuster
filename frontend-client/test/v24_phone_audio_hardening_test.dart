import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_client/services/device_services.dart';

class _RecordingVibrationController implements RingVibrationController {
  int startCount = 0;
  int stopCount = 0;
  int disposeCount = 0;

  @override
  void startRingingVibration() {
    startCount++;
  }

  @override
  void stop() {
    stopCount++;
  }

  @override
  void dispose() {
    disposeCount++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const audioChannel = MethodChannel('ghostbuster/audio');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audioChannel, null);
  });

  group('PlatformCallAudioRouteController', () {
    test('invokes setCallAudioRoute with earpiece, speaker, and normal',
        () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(audioChannel, (call) async {
        calls.add(call);
        return null;
      });

      const controller = PlatformCallAudioRouteController();
      await controller.setRoute(CallAudioRoute.earpiece);
      await controller.setRoute(CallAudioRoute.speaker);
      await controller.setRoute(CallAudioRoute.normal);

      expect(calls.length, 3);
      expect(calls.map((c) => c.method), everyElement('setCallAudioRoute'));
      expect(
        calls.map((c) => c.arguments),
        equals(['earpiece', 'speaker', 'normal']),
      );
    });

    test('swallows MissingPluginException and PlatformException cleanly',
        () async {
      const controller = PlatformCallAudioRouteController();

      // No mock handler -> MissingPluginException.
      await expectLater(
        controller.setRoute(CallAudioRoute.earpiece),
        completes,
      );

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(audioChannel, (call) async {
        throw PlatformException(code: 'AUDIO_ERR', message: 'route failed');
      });
      await expectLater(
        controller.setRoute(CallAudioRoute.speaker),
        completes,
      );
    });
  });

  group('PlatformRingVibrationController', () {
    test(
        'invokes startRingVibration and stopRingVibration on ghostbuster/audio',
        () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(audioChannel, (call) async {
        calls.add(call);
        if (call.method == 'startRingVibration') {
          return true;
        }
        return null;
      });

      final fallback = _RecordingVibrationController();
      final controller = PlatformRingVibrationController(fallback: fallback);

      controller.startRingingVibration();
      // Idempotent while already active.
      controller.startRingingVibration();
      await Future<void>.delayed(Duration.zero);

      expect(calls.map((c) => c.method), equals(['startRingVibration']));
      expect(fallback.startCount, 0);

      controller.stop();
      await Future<void>.delayed(Duration.zero);
      expect(
        calls.map((c) => c.method),
        equals(['startRingVibration', 'stopRingVibration']),
      );
      expect(fallback.stopCount, 0);

      controller.dispose();
      await Future<void>.delayed(Duration.zero);
      expect(fallback.disposeCount, 1);
    });

    test(
        'falls back to injected RingVibrationController on MissingPluginException',
        () async {
      final fallback = _RecordingVibrationController();
      final controller = PlatformRingVibrationController(fallback: fallback);

      controller.startRingingVibration();
      await pumpEventQueue();

      expect(fallback.startCount, 1);

      controller.stop();
      await pumpEventQueue();
      expect(fallback.stopCount, 1);

      controller.dispose();
      await pumpEventQueue();
      expect(fallback.disposeCount, 1);
    });

    test(
        'falls back to injected RingVibrationController when native returns false',
        () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(audioChannel, (call) async {
        calls.add(call);
        if (call.method == 'startRingVibration') {
          return false;
        }
        return null;
      });

      final fallback = _RecordingVibrationController();
      final controller = PlatformRingVibrationController(fallback: fallback);

      controller.startRingingVibration();
      await Future<void>.delayed(Duration.zero);

      expect(calls.map((c) => c.method), equals(['startRingVibration']));
      expect(fallback.startCount, 1);

      controller.stop();
      await Future<void>.delayed(Duration.zero);
      expect(fallback.stopCount, 1);

      controller.dispose();
      await Future<void>.delayed(Duration.zero);
      expect(fallback.disposeCount, 1);
    });

    test(
        'does not start fallback if stop() or dispose() runs before async MissingPluginException or false',
        () async {
      final firstCompleter = Completer<bool>();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(audioChannel, (call) async {
        if (call.method == 'startRingVibration') {
          return firstCompleter.future;
        }
        return null;
      });

      final fallback = _RecordingVibrationController();
      final controller = PlatformRingVibrationController(fallback: fallback);

      controller.startRingingVibration();
      controller.stop();
      firstCompleter.complete(false);
      await Future<void>.delayed(Duration.zero);

      expect(fallback.startCount, 0);

      // Same check when disposed while MissingPluginException is pending.
      final secondCompleter = Completer<bool>();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(audioChannel, (call) async {
        if (call.method == 'startRingVibration') {
          return secondCompleter.future;
        }
        return null;
      });

      controller.startRingingVibration();
      controller.dispose();
      secondCompleter.completeError(MissingPluginException('no channel'));
      await Future<void>.delayed(Duration.zero);

      expect(fallback.startCount, 0);
      expect(fallback.disposeCount, 1);

      // Starting after dispose must be a no-op.
      controller.startRingingVibration();
      await Future<void>.delayed(Duration.zero);
      expect(fallback.startCount, 0);
    });

    test('dispose() while active stops native and disposes fallback', () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(audioChannel, (call) async {
        calls.add(call);
        if (call.method == 'startRingVibration') {
          return true;
        }
        return null;
      });

      final fallback = _RecordingVibrationController();
      final controller = PlatformRingVibrationController(fallback: fallback);

      controller.startRingingVibration();
      await Future<void>.delayed(Duration.zero);
      controller.dispose();
      await Future<void>.delayed(Duration.zero);

      expect(
        calls.map((c) => c.method),
        equals(['startRingVibration', 'stopRingVibration']),
      );
      expect(fallback.disposeCount, 1);
    });
  });
}
