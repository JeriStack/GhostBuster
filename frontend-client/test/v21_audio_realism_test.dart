import 'package:audioplayers/audioplayers.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_client/services/audio_service.dart';
import 'package:frontend_client/services/device_services.dart';

import 'helpers/audio_fakes.dart';

class _RecordingRouteController implements CallAudioRouteController {
  final List<CallAudioRoute> routes = [];

  @override
  Future<void> setRoute(CallAudioRoute route) async {
    routes.add(route);
  }
}

/// Minimal fake that deliberately omits [setAudioContext], [setVolume], and
/// [onPlayerComplete] so [Fake] throws [UnimplementedError] on those members.
class _MinimalAudioPlayer extends Fake implements AudioPlayer {
  int playCount = 0;
  int stopCount = 0;
  int disposeCount = 0;

  @override
  Future<void> setReleaseMode(ReleaseMode mode) async {}

  @override
  Future<void> play(
    Source source, {
    double? volume,
    double? balance,
    AudioContext? ctx,
    Duration? position,
    PlayerMode? mode,
  }) async {
    playCount++;
  }

  @override
  Future<void> stop() async {
    stopCount++;
  }

  @override
  Future<void> dispose() async {
    disposeCount++;
  }
}

void main() {
  group('AudioService - Audio Routing Contexts', () {
    late List<String> log;
    late FakeAudioPlayer ringtone;
    late FakeAudioPlayer voice;
    late AudioService service;

    setUp(() {
      log = [];
      ringtone = FakeAudioPlayer('ringtone', log);
      voice = FakeAudioPlayer('voice', log);
      service = AudioService.custom(
        ringtonePlayer: ringtone,
        voicePlayer: voice,
      );
    });

    tearDown(() async {
      await service.dispose();
    });

    test('playRingtone configures loudspeaker ringtone audio context and loops',
        () async {
      await service.playRingtone();

      final ctx = ringtone.lastAudioContext;
      expect(ctx, isNotNull);
      expect(ctx!.android.isSpeakerphoneOn, isTrue);
      expect(ctx.android.audioMode, AndroidAudioMode.normal);
      expect(ctx.android.usageType, AndroidUsageType.media);
      expect(ctx.android.contentType, AndroidContentType.music);
      expect(ctx.android.audioFocus, AndroidAudioFocus.gainTransient);
      expect(ctx.iOS.category, AVAudioSessionCategory.playback);
      expect(ringtone.lastReleaseMode, ReleaseMode.loop);
      expect(ringtone.isPlayingNow, isTrue);
    });

    test('playPeerAudio configures earpiece-by-default voice context',
        () async {
      await service.playPeerAudio('assets/audio/peer_mom.mp3');

      final ctx = voice.lastAudioContext;
      expect(ctx, isNotNull);
      expect(ctx!.android.usageType, AndroidUsageType.voiceCommunication);
      expect(ctx.android.audioMode, AndroidAudioMode.inCommunication);
      expect(ctx.android.isSpeakerphoneOn, isFalse);
      expect(ctx.android.audioFocus, AndroidAudioFocus.gainTransient);
      expect(ctx.iOS.category, AVAudioSessionCategory.playAndRecord);
      expect(
        ctx.iOS.options,
        isNot(contains(AVAudioSessionOptions.defaultToSpeaker)),
      );
      expect(voice.lastVolume, 1.0);
      expect(voice.lastReleaseMode, ReleaseMode.stop);
      expect(voice.isPlayingNow, isTrue);
    });

    test('playVoiceFile configures earpiece-by-default voice context',
        () async {
      await service.playVoiceFile('/tmp/recording_1.m4a');

      final ctx = voice.lastAudioContext;
      expect(ctx, isNotNull);
      expect(ctx!.android.usageType, AndroidUsageType.voiceCommunication);
      expect(ctx.android.audioMode, AndroidAudioMode.inCommunication);
      expect(ctx.android.isSpeakerphoneOn, isFalse);
      expect(ctx.android.audioFocus, AndroidAudioFocus.gainTransient);
      expect(ctx.iOS.category, AVAudioSessionCategory.playAndRecord);
      expect(
        ctx.iOS.options,
        isNot(contains(AVAudioSessionOptions.defaultToSpeaker)),
      );
      expect(voice.lastVolume, 1.0);
      expect(voice.isPlayingNow, isTrue);
    });

    test('playPeerAudio respects speaker enabled when set before playback',
        () async {
      await service.setSpeakerEnabled(true);
      await service.playPeerAudio('assets/audio/peer_mom.mp3');

      final ctx = voice.lastAudioContext;
      expect(ctx, isNotNull);
      expect(ctx!.android.isSpeakerphoneOn, isTrue);
      expect(ctx.android.usageType, AndroidUsageType.voiceCommunication);
      expect(ctx.android.audioMode, AndroidAudioMode.inCommunication);
      expect(ctx.iOS.category, AVAudioSessionCategory.playAndRecord);
      expect(
        ctx.iOS.options,
        contains(AVAudioSessionOptions.defaultToSpeaker),
      );
    });
  });

  group('AudioService - Speaker & Mute Controls and Error Containment', () {
    late List<String> log;
    late FakeAudioPlayer ringtone;
    late FakeAudioPlayer voice;
    late _RecordingRouteController routeController;
    late AudioService service;

    setUp(() {
      log = [];
      ringtone = FakeAudioPlayer('ringtone', log);
      voice = FakeAudioPlayer('voice', log);
      routeController = _RecordingRouteController();
      service = AudioService.custom(
        ringtonePlayer: ringtone,
        voicePlayer: voice,
        routeController: routeController,
      );
    });

    tearDown(() async {
      await service.dispose();
    });

    test('setSpeakerEnabled live-toggles earpiece and speakerphone routing',
        () async {
      await service.playPeerAudio('assets/audio/peer_mom.mp3');
      expect(voice.lastAudioContext!.android.isSpeakerphoneOn, isFalse);
      expect(
        voice.lastAudioContext!.iOS.options,
        isNot(contains(AVAudioSessionOptions.defaultToSpeaker)),
      );
      expect(routeController.routes, [CallAudioRoute.earpiece]);

      await service.setSpeakerEnabled(true);
      expect(service.isSpeakerEnabled, isTrue);
      expect(voice.audioContextHistory, hasLength(1));
      expect(
        routeController.routes,
        [CallAudioRoute.earpiece, CallAudioRoute.speaker],
      );

      await service.setSpeakerEnabled(false);
      expect(service.isSpeakerEnabled, isFalse);
      expect(voice.audioContextHistory, hasLength(1));
      expect(
        routeController.routes,
        [
          CallAudioRoute.earpiece,
          CallAudioRoute.speaker,
          CallAudioRoute.earpiece,
        ],
      );
    });

    test('setVoiceMuted live-toggles volume between 0.0 and 1.0', () async {
      await service.playPeerAudio('assets/audio/peer_mom.mp3');
      expect(voice.lastVolume, 1.0);

      await service.setVoiceMuted(true);
      expect(service.isVoiceMuted, isTrue);
      expect(voice.lastVolume, 0.0);

      await service.setVoiceMuted(false);
      expect(service.isVoiceMuted, isFalse);
      expect(voice.lastVolume, 1.0);
    });

    test('pre-muted voice starts playback at 0.0 volume', () async {
      await service.setVoiceMuted(true);
      await service.playVoiceFile('/tmp/recording_muted.m4a');
      expect(voice.lastVolume, 0.0);
      expect(voice.isPlayingNow, isTrue);
    });

    test('stopAll resets speaker and mute state for subsequent calls',
        () async {
      await service.playPeerAudio('assets/audio/peer_mom.mp3');
      await service.setSpeakerEnabled(true);
      await service.setVoiceMuted(true);

      await service.stopAll();
      expect(service.isSpeakerEnabled, isFalse);
      expect(service.isVoiceMuted, isFalse);

      await service.playPeerAudio('assets/audio/peer_landlord.mp3');
      expect(voice.lastAudioContext!.android.isSpeakerphoneOn, isFalse);
      expect(voice.lastVolume, 1.0);
    });

    test('platform errors on setAudioContext and setVolume are contained',
        () async {
      ringtone.setAudioContextError = PlatformException(
        code: 'AUDIO_CONTEXT_ERROR',
        message: 'Simulated ringtone context failure',
      );
      voice.setAudioContextError = PlatformException(
        code: 'AUDIO_CONTEXT_ERROR',
        message: 'Simulated voice context failure',
      );
      voice.setVolumeError = PlatformException(
        code: 'VOLUME_ERROR',
        message: 'Simulated volume failure',
      );

      await expectLater(service.playRingtone(), completes);
      expect(ringtone.isPlayingNow, isTrue);

      await expectLater(
        service.playPeerAudio('assets/audio/peer_mom.mp3'),
        completes,
      );
      expect(voice.isPlayingNow, isTrue);

      await expectLater(service.setSpeakerEnabled(true), completes);
      await expectLater(service.setVoiceMuted(true), completes);
    });

    test('controls after dispose are safely ignored', () async {
      await service.dispose();

      final contextsBefore = voice.audioContextHistory.length;
      final volumesBefore = voice.volumeHistory.length;

      await expectLater(service.setSpeakerEnabled(true), completes);
      await expectLater(service.setVoiceMuted(true), completes);

      expect(voice.audioContextHistory.length, contextsBefore);
      expect(voice.volumeHistory.length, volumesBefore);
    });

    test('enableHardware false mode supports controls safely', () async {
      final virtual = AudioService.custom(enableHardware: false);
      addTearDown(virtual.dispose);

      await virtual.setSpeakerEnabled(true);
      await virtual.setVoiceMuted(true);
      expect(virtual.isSpeakerEnabled, isTrue);
      expect(virtual.isVoiceMuted, isTrue);

      await virtual.playPeerAudio('assets/audio/peer_mom.mp3');
      expect(virtual.isVoicePlaying, isTrue);

      await virtual.stopAll();
      expect(virtual.isSpeakerEnabled, isFalse);
      expect(virtual.isVoiceMuted, isFalse);
    });

    test('minimal AudioPlayer fake throwing UnimplementedError stays supported',
        () async {
      final minimalRingtone = _MinimalAudioPlayer();
      final minimalVoice = _MinimalAudioPlayer();
      final minimalService = AudioService.custom(
        ringtonePlayer: minimalRingtone,
        voicePlayer: minimalVoice,
      );
      addTearDown(minimalService.dispose);

      await expectLater(minimalService.playRingtone(), completes);
      expect(minimalRingtone.playCount, 1);

      await expectLater(
        minimalService.playPeerAudio('assets/audio/peer_mom.mp3'),
        completes,
      );
      expect(minimalVoice.playCount, 1);

      await expectLater(minimalService.setSpeakerEnabled(true), completes);
      await expectLater(minimalService.setVoiceMuted(true), completes);
    });
  });

  group('AudioService - onVoiceComplete Stream', () {
    late List<String> log;
    late FakeAudioPlayer ringtone;
    late FakeAudioPlayer voice;
    late AudioService service;

    setUp(() {
      log = [];
      ringtone = FakeAudioPlayer('ringtone', log);
      voice = FakeAudioPlayer('voice', log);
      service = AudioService.custom(
        ringtonePlayer: ringtone,
        voicePlayer: voice,
      );
    });

    tearDown(() async {
      await service.dispose();
    });

    test('emits once on natural playPeerAudio completion and clears state',
        () async {
      var completions = 0;
      final sub = service.onVoiceComplete.listen((_) => completions++);
      addTearDown(sub.cancel);

      await service.playPeerAudio('assets/audio/peer_mom.mp3');
      expect(service.isVoicePlaying, isTrue);

      voice.emitComplete();
      await pumpEventQueue();

      expect(completions, 1);
      expect(service.isVoicePlaying, isFalse);
      expect(service.isPlaying, isFalse);

      // Duplicate completion event for an already-completed track is ignored.
      voice.emitComplete();
      await pumpEventQueue();
      expect(completions, 1);
    });

    test('emits on natural playVoiceFile completion', () async {
      var completions = 0;
      final sub = service.onVoiceComplete.listen((_) => completions++);
      addTearDown(sub.cancel);

      await service.playVoiceFile('/tmp/custom_voice.m4a');
      expect(service.isVoicePlaying, isTrue);

      voice.emitComplete();
      await pumpEventQueue();

      expect(completions, 1);
      expect(service.isVoicePlaying, isFalse);
    });

    test('does not emit after stopVoice', () async {
      var completions = 0;
      final sub = service.onVoiceComplete.listen((_) => completions++);
      addTearDown(sub.cancel);

      await service.playPeerAudio('assets/audio/peer_mom.mp3');
      await service.stopVoice();
      voice.emitComplete();
      await pumpEventQueue();

      expect(completions, 0);
      expect(service.isVoicePlaying, isFalse);
    });

    test('does not emit after stopAll', () async {
      var completions = 0;
      final sub = service.onVoiceComplete.listen((_) => completions++);
      addTearDown(sub.cancel);

      await service.playPeerAudio('assets/audio/peer_mom.mp3');
      await service.stopAll();
      voice.emitComplete();
      await pumpEventQueue();

      expect(completions, 0);
      expect(service.isVoicePlaying, isFalse);
    });

    test('does not emit after dispose and closes stream cleanly', () async {
      var completions = 0;
      var streamDone = false;
      final sub = service.onVoiceComplete.listen(
        (_) => completions++,
        onDone: () => streamDone = true,
      );
      addTearDown(sub.cancel);

      await service.playPeerAudio('assets/audio/peer_mom.mp3');
      await service.dispose();
      voice.emitComplete();
      await pumpEventQueue();

      expect(completions, 0);
      expect(streamDone, isTrue);
    });

    test('does not emit for stale voice generation superseded by ringtone',
        () async {
      var completions = 0;
      final sub = service.onVoiceComplete.listen((_) => completions++);
      addTearDown(sub.cancel);

      await service.playPeerAudio('assets/audio/peer_mom.mp3');
      // Starting a new ringtone advances generation and invalidates voice.
      await service.playRingtone();
      voice.emitComplete();
      await pumpEventQueue();

      expect(completions, 0);
    });

    test('does not emit when play threw an asset error', () async {
      var completions = 0;
      final sub = service.onVoiceComplete.listen((_) => completions++);
      addTearDown(sub.cancel);

      voice.playError = Exception('Missing asset');
      await service.playPeerAudio('assets/audio/missing.mp3');
      voice.emitComplete();
      await pumpEventQueue();

      expect(completions, 0);
    });
  });

  group('HapticRingVibrationController', () {
    test('fires immediate pulse and repeats on periodic cadence', () {
      fakeAsync((async) {
        var pulseCount = 0;
        final controller = HapticRingVibrationController(
          pulse: () async {
            pulseCount++;
          },
        );

        controller.startRingingVibration();
        async.flushMicrotasks();
        expect(controller.isActive, isTrue);
        expect(pulseCount, 1);
        expect(async.periodicTimerCount, 1);

        async.elapse(HapticRingVibrationController.defaultInterval);
        expect(pulseCount, 2);

        async.elapse(HapticRingVibrationController.defaultInterval * 2);
        expect(pulseCount, 4);

        controller.dispose();
        expect(async.periodicTimerCount, 0);
      });
    });

    test('duplicate startRingingVibration calls do not duplicate timers', () {
      fakeAsync((async) {
        var pulseCount = 0;
        final controller = HapticRingVibrationController(
          pulse: () async {
            pulseCount++;
          },
        );

        controller.startRingingVibration();
        controller.startRingingVibration();
        controller.startRingingVibration();
        async.flushMicrotasks();

        expect(pulseCount, 1);
        expect(async.periodicTimerCount, 1);

        async.elapse(HapticRingVibrationController.defaultInterval);
        expect(pulseCount, 2);

        controller.dispose();
      });
    });

    test('stop halts pulses immediately and allows clean restart', () {
      fakeAsync((async) {
        var pulseCount = 0;
        final controller = HapticRingVibrationController(
          pulse: () async {
            pulseCount++;
          },
        );

        controller.startRingingVibration();
        async.flushMicrotasks();
        expect(pulseCount, 1);

        controller.stop();
        expect(controller.isActive, isFalse);
        expect(async.periodicTimerCount, 0);

        async.elapse(const Duration(seconds: 10));
        expect(pulseCount, 1);

        // Idempotent extra stop calls.
        controller.stop();
        expect(controller.isActive, isFalse);

        // Restarting after stop works cleanly.
        controller.startRingingVibration();
        async.flushMicrotasks();
        expect(pulseCount, 2);
        expect(async.periodicTimerCount, 1);

        controller.dispose();
      });
    });

    test('dispose stops immediately and permanently blocks future starts', () {
      fakeAsync((async) {
        var pulseCount = 0;
        final controller = HapticRingVibrationController(
          pulse: () async {
            pulseCount++;
          },
        );

        controller.startRingingVibration();
        async.flushMicrotasks();
        expect(pulseCount, 1);

        controller.dispose();
        controller.dispose();
        expect(controller.isActive, isFalse);
        expect(async.periodicTimerCount, 0);

        controller.startRingingVibration();
        async.elapse(const Duration(seconds: 10));
        expect(pulseCount, 1);
        expect(async.periodicTimerCount, 0);
      });
    });

    test('safely contains synchronous and asynchronous platform exceptions',
        () {
      fakeAsync((async) {
        var attempts = 0;
        final controller = HapticRingVibrationController(
          pulse: () {
            attempts++;
            if (attempts.isOdd) {
              throw PlatformException(
                code: 'HAPTIC_SYNC',
                message: 'Sync vibration failure',
              );
            }
            return Future<void>.error(
              PlatformException(
                code: 'HAPTIC_ASYNC',
                message: 'Async vibration failure',
              ),
            );
          },
        );

        expect(controller.startRingingVibration, returnsNormally);
        async.flushMicrotasks();
        expect(attempts, 1);

        async.elapse(HapticRingVibrationController.defaultInterval);
        expect(attempts, 2);

        async.elapse(HapticRingVibrationController.defaultInterval);
        expect(attempts, 3);

        controller.dispose();
        expect(async.periodicTimerCount, 0);
      });
    });
  });
}
