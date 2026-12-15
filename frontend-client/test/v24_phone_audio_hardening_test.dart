import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_client/models/call_state.dart';
import 'package:frontend_client/providers/call_provider.dart';
import 'package:frontend_client/services/audio_service.dart';
import 'package:frontend_client/services/device_services.dart';
import 'package:frontend_client/services/dtmf_synthesizer.dart';

import 'helpers/audio_fakes.dart';

class _RecordingRouteController implements CallAudioRouteController {
  final List<CallAudioRoute> routes = [];
  Object? error;

  @override
  Future<void> setRoute(CallAudioRoute route) async {
    routes.add(route);
    if (error != null) throw error!;
  }
}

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

  group('AudioService - Task 2 Phone Audio Hardening', () {
    late List<String> log;
    late FakeAudioPlayer ringtone;
    late FakeAudioPlayer voice;
    late FakeAudioPlayer preview;
    late FakeAudioPlayer dtmf;
    late _RecordingRouteController routeController;
    late AudioService service;

    setUp(() {
      log = [];
      ringtone = FakeAudioPlayer('ringtone', log);
      voice = FakeAudioPlayer('voice', log);
      preview = FakeAudioPlayer('preview', log);
      dtmf = FakeAudioPlayer('dtmf', log);
      routeController = _RecordingRouteController();
      service = AudioService.custom(
        ringtonePlayer: ringtone,
        voicePlayer: voice,
        previewPlayer: preview,
        dtmfPlayer: dtmf,
        routeController: routeController,
      );
    });

    tearDown(() async {
      await service.dispose();
    });

    test(
        'setSpeakerEnabled routes via CallAudioRouteController without calling setAudioContext mid-playback',
        () async {
      await service.playPeerAudio('assets/audio/peer_mom.mp3');

      expect(voice.audioContextHistory, hasLength(1));
      expect(routeController.routes, equals([CallAudioRoute.earpiece]));

      await service.setSpeakerEnabled(true);
      expect(service.isSpeakerEnabled, isTrue);
      expect(voice.audioContextHistory, hasLength(1));
      expect(dtmf.audioContextHistory, isEmpty);
      expect(
        routeController.routes,
        equals([CallAudioRoute.earpiece, CallAudioRoute.speaker]),
      );

      await service.setSpeakerEnabled(false);
      expect(service.isSpeakerEnabled, isFalse);
      expect(voice.audioContextHistory, hasLength(1));
      expect(dtmf.audioContextHistory, isEmpty);
      expect(
        routeController.routes,
        equals([
          CallAudioRoute.earpiece,
          CallAudioRoute.speaker,
          CallAudioRoute.earpiece,
        ]),
      );
    });

    test(
        'setSpeakerEnabled falls back to _applyVoiceAudioContext on iOS while Android uses CallAudioRouteController only',
        () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      await service.playPeerAudio('assets/audio/peer_mom.mp3');
      expect(voice.audioContextHistory, hasLength(1));
      expect(routeController.routes, equals([CallAudioRoute.earpiece]));

      await service.setSpeakerEnabled(true);
      expect(voice.audioContextHistory, hasLength(1));
      expect(
        routeController.routes,
        equals([CallAudioRoute.earpiece, CallAudioRoute.speaker]),
      );

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final routesBeforeIos = routeController.routes.length;

      await service.setSpeakerEnabled(true);
      expect(voice.audioContextHistory, hasLength(2));
      expect(
        voice.lastAudioContext!.iOS.options,
        contains(AVAudioSessionOptions.defaultToSpeaker),
      );
      expect(routeController.routes, hasLength(routesBeforeIos));

      await service.setSpeakerEnabled(false);
      expect(voice.audioContextHistory, hasLength(3));
      expect(
        voice.lastAudioContext!.iOS.options,
        isNot(contains(AVAudioSessionOptions.defaultToSpeaker)),
      );
      expect(routeController.routes, hasLength(routesBeforeIos));
    });

    test('stopAll and dispose reset CallAudioRoute to normal cleanly',
        () async {
      await service.playPeerAudio('assets/audio/peer_mom.mp3');
      await service.setSpeakerEnabled(true);
      await service.stopAll();

      expect(routeController.routes.last, CallAudioRoute.normal);

      // Errors from routeController must also be contained in stopAll/dispose.
      await service.playVoiceFile('/tmp/voice.m4a');
      routeController.error = PlatformException(code: 'ROUTE_ERR');
      await expectLater(service.stopAll(), completes);
      expect(routeController.routes.last, CallAudioRoute.normal);

      routeController.error = null;
      await service.playPeerAudio('assets/audio/peer_mom.mp3');
      await expectLater(service.dispose(), completes);
      expect(routeController.routes.last, CallAudioRoute.normal);
    });

    test(
        'preview configures loudspeaker media context, emits onPreviewComplete naturally, and suppresses on manual stop',
        () async {
      var completions = 0;
      var streamDone = false;
      final sub = service.onPreviewComplete.listen(
        (_) => completions++,
        onDone: () => streamDone = true,
      );
      addTearDown(sub.cancel);

      await service.playPreviewAsset('assets/audio/ringtone_telephone.mp3');
      final assetCtx = preview.lastAudioContext;
      expect(assetCtx, isNotNull);
      expect(assetCtx!.android.usageType, AndroidUsageType.media);
      expect(assetCtx.android.contentType, AndroidContentType.music);
      expect(assetCtx.android.audioMode, AndroidAudioMode.normal);
      expect(assetCtx.android.isSpeakerphoneOn, isTrue);
      expect(
        assetCtx.android.audioFocus,
        AndroidAudioFocus.gainTransientMayDuck,
      );
      expect(service.isPreviewPlaying, isTrue);

      preview.emitComplete();
      await pumpEventQueue();
      expect(completions, 1);
      expect(service.isPreviewPlaying, isFalse);

      // Duplicate completion for an already-ended preview is ignored.
      preview.emitComplete();
      await pumpEventQueue();
      expect(completions, 1);

      // File preview also uses loudspeaker media context and emits completion.
      await service.playPreviewFile('/tmp/preview.m4a');
      expect(
        preview.lastAudioContext!.android.usageType,
        AndroidUsageType.media,
      );
      expect(preview.lastAudioContext!.android.isSpeakerphoneOn, isTrue);
      preview.emitComplete();
      await pumpEventQueue();
      expect(completions, 2);
      expect(service.isPreviewPlaying, isFalse);

      // Manual stopPreview must never emit onPreviewComplete.
      await service.playPreviewAsset('assets/audio/ringtone_classic.mp3');
      await service.stopPreview();
      preview.emitComplete();
      await pumpEventQueue();
      expect(completions, 2);
      expect(service.isPreviewPlaying, isFalse);

      await service.dispose();
      expect(streamDone, isTrue);
    });

    test('play errors immediately reset isVoicePlaying and isRingtonePlaying',
        () async {
      ringtone.playError = Exception('Missing ringtone');
      await service.playRingtone();
      expect(service.isRingtonePlaying, isFalse);
      expect(service.isPlaying, isFalse);

      voice.playError = Exception('Missing peer_mom.mp3');
      await service.playPeerAudio('assets/audio/peer_mom.mp3');
      expect(service.isVoicePlaying, isFalse);
      expect(service.isPlaying, isFalse);

      await service.playVoiceFile('/tmp/missing.m4a');
      expect(service.isVoicePlaying, isFalse);
      expect(service.isPlaying, isFalse);
    });

    test(
        'rapid consecutive playDtmfTone stops prior tone and does not drop second digit on stale completion',
        () async {
      await service.playDtmfTone('1');
      dtmf.emitComplete();
      await service.playDtmfTone('2');

      expect(log, contains('dtmf.stop'));
      expect(dtmf.sourceHistory, hasLength(2));
      expect(
        (dtmf.sourceHistory[0] as BytesSource).bytes,
        equals(DtmfSynthesizer.synthesize('1')),
      );
      expect(
        (dtmf.sourceHistory[1] as BytesSource).bytes,
        equals(DtmfSynthesizer.synthesize('2')),
      );
      expect(dtmf.isPlayingNow, isTrue);

      // Overlapping unawaited calls with an older completion event.
      log.clear();
      dtmf.sourceHistory.clear();
      final first = service.playDtmfTone('1');
      final second = service.playDtmfTone('2');
      dtmf.emitComplete();
      await Future.wait([first, second]);

      expect(dtmf.sourceHistory, hasLength(1));
      expect(
        (dtmf.sourceHistory.single as BytesSource).bytes,
        equals(DtmfSynthesizer.synthesize('2')),
      );
      expect(dtmf.isPlayingNow, isTrue);
    });

    test(
        'playDtmfTone specifies audio/wav mimeType and avoids redundant AudioContext churn across same-route digits',
        () async {
      await service.playDtmfTone('1');
      await service.playDtmfTone('2');
      await service.playDtmfTone('3');

      expect(dtmf.sourceHistory, hasLength(3));
      for (final source in dtmf.sourceHistory) {
        expect(source, isA<BytesSource>());
        expect((source as BytesSource).mimeType, 'audio/wav');
      }
      expect(dtmf.audioContextHistory, hasLength(1));

      await service.setSpeakerEnabled(true);
      await service.playDtmfTone('4');
      expect(dtmf.audioContextHistory, hasLength(2));
    });

    test('stopAll resets iOS AVAudioSession out of playAndRecord after a call',
        () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      await service.playPeerAudio('assets/audio/peer_mom.mp3');
      expect(
        voice.lastAudioContext!.iOS.category,
        AVAudioSessionCategory.playAndRecord,
      );

      await service.stopAll();
      expect(
        voice.lastAudioContext!.iOS.category,
        AVAudioSessionCategory.playback,
      );
      expect(
        voice.lastAudioContext!.iOS.options,
        contains(AVAudioSessionOptions.mixWithOthers),
      );
    });
  });

  group('CallProvider.answerCall() - Task 2 Race-Free Sequencing', () {
    test(
        'answerCall with persona asset invokes playPeerAudio without concurrent stopAll',
        () {
      final audio = RecordingAudioService();
      final provider = CallProvider(
        audioService: audio,
        vibrationController: _RecordingVibrationController(),
      );
      addTearDown(provider.dispose);

      provider.triggerRinging();
      provider.answerCall();

      expect(
        audio.log,
        equals([
          'playRingtone',
          'playPeerAudio:assets/audio/peer_mom.mp3',
        ]),
      );
    });

    test(
        'answerCall with recorded voice invokes playVoiceFile without concurrent stopAll',
        () {
      final audio = RecordingAudioService();
      final provider = CallProvider(
        audioService: audio,
        vibrationController: _RecordingVibrationController(),
      );
      addTearDown(provider.dispose);

      provider.selectRecordedVoice(
        scenarioId: 'rec_1',
        filePath: '/tmp/rec_1.m4a',
      );
      provider.triggerRinging();
      provider.answerCall();

      expect(
        audio.log,
        equals([
          'playRingtone',
          'playVoiceFile:/tmp/rec_1.m4a',
        ]),
      );
    });

    test('answerCall with no voice source still invokes stopAll', () {
      final audio = RecordingAudioService();
      final provider = CallProvider(
        audioService: audio,
        vibrationController: _RecordingVibrationController(),
      );
      addTearDown(provider.dispose);

      final noAudioPersona = CallerPersona.defaultPersonas.firstWhere(
        (p) => (p.audioTrackAsset ?? '').isEmpty,
      );
      provider.setPersona(noAudioPersona);
      provider.triggerRinging();
      provider.answerCall();

      expect(audio.log, equals(['playRingtone', 'stopAll']));
    });
  });
}
