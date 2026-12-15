import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_client/services/audio_service.dart';
import 'package:frontend_client/services/dtmf_synthesizer.dart';

import 'helpers/audio_fakes.dart';

/// Computes DFT magnitude at [targetHz] for 16-bit mono PCM samples starting at
/// byte offset 44 of [wavBytes].
double _frequencyMagnitude(
  Uint8List wavBytes,
  double targetHz, {
  int sampleRate = DtmfSynthesizer.defaultSampleRate,
}) {
  final data = ByteData.sublistView(wavBytes, 44);
  final sampleCount = data.lengthInBytes ~/ 2;
  var real = 0.0;
  var imag = 0.0;
  final angularStep = 2.0 * math.pi * targetHz / sampleRate;
  for (var i = 0; i < sampleCount; i++) {
    final sample = data.getInt16(i * 2, Endian.little).toDouble();
    final angle = angularStep * i;
    real += sample * math.cos(angle);
    imag -= sample * math.sin(angle);
  }
  return math.sqrt(real * real + imag * imag) / sampleCount;
}

void main() {
  const allTwelveKeys = [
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
  ];

  const expectedFrequencies = <String, (double, double)>{
    '1': (697.0, 1209.0),
    '2': (697.0, 1336.0),
    '3': (697.0, 1477.0),
    '4': (770.0, 1209.0),
    '5': (770.0, 1336.0),
    '6': (770.0, 1477.0),
    '7': (852.0, 1209.0),
    '8': (852.0, 1336.0),
    '9': (852.0, 1477.0),
    '*': (941.0, 1209.0),
    '0': (941.0, 1336.0),
    '#': (941.0, 1477.0),
  };

  group('DtmfSynthesizer', () {
    test('synthesizes valid 16-bit mono PCM WAV for all 12 standard keys', () {
      const expectedSamples = (DtmfSynthesizer.defaultSampleRate *
              DtmfSynthesizer.defaultDurationMs) ~/
          1000;
      const expectedDataBytes = expectedSamples * 2;
      const expectedTotalBytes = 44 + expectedDataBytes;

      final uniqueBuffers = <String>{};

      for (final key in allTwelveKeys) {
        final wav = DtmfSynthesizer.synthesize(key);
        expect(wav, isNotNull, reason: 'Key "$key" must synthesize WAV bytes');
        final bytes = wav!;
        expect(bytes.length, expectedTotalBytes);

        // Verify canonical 44-byte RIFF/WAVE PCM header
        expect(ascii.decode(bytes.sublist(0, 4)), 'RIFF');
        expect(ascii.decode(bytes.sublist(8, 12)), 'WAVE');
        expect(ascii.decode(bytes.sublist(12, 16)), 'fmt ');
        expect(ascii.decode(bytes.sublist(36, 40)), 'data');

        final header = ByteData.sublistView(bytes, 0, 44);
        expect(header.getUint32(4, Endian.little), 36 + expectedDataBytes);
        expect(header.getUint32(16, Endian.little), 16); // PCM fmt chunk size
        expect(header.getUint16(20, Endian.little), 1); // PCM format
        expect(header.getUint16(22, Endian.little), 1); // Mono
        expect(
          header.getUint32(24, Endian.little),
          DtmfSynthesizer.defaultSampleRate,
        );
        expect(
          header.getUint32(28, Endian.little),
          DtmfSynthesizer.defaultSampleRate * 2,
        ); // ByteRate
        expect(header.getUint16(32, Endian.little), 2); // BlockAlign
        expect(header.getUint16(34, Endian.little), 16); // BitsPerSample
        expect(header.getUint32(40, Endian.little), expectedDataBytes);

        // Verify non-silence and click-free fade-in/fade-out endpoints
        final pcm = ByteData.sublistView(bytes, 44);
        var maxAbs = 0;
        for (var i = 0; i < expectedSamples; i++) {
          final value = pcm.getInt16(i * 2, Endian.little).abs();
          if (value > maxAbs) maxAbs = value;
        }
        expect(
          maxAbs,
          greaterThan(4000),
          reason: 'Key "$key" PCM waveform must be clearly audible',
        );
        expect(
          maxAbs,
          lessThanOrEqualTo(8200),
          reason: 'Key "$key" must stay within default 0.25 amplitude',
        );
        expect(pcm.getInt16(0, Endian.little), 0);
        expect(pcm.getInt16((expectedSamples - 1) * 2, Endian.little), 0);

        // Verify exact ITU-T row/column frequency pair dominates the spectrum
        final (expectedLow, expectedHigh) = expectedFrequencies[key]!;
        const allRows = [697.0, 770.0, 852.0, 941.0];
        const allCols = [1209.0, 1336.0, 1477.0];

        final lowEnergy = _frequencyMagnitude(bytes, expectedLow);
        final highEnergy = _frequencyMagnitude(bytes, expectedHigh);
        for (final row in allRows) {
          if (row == expectedLow) continue;
          expect(
            lowEnergy,
            greaterThan(_frequencyMagnitude(bytes, row) * 5),
            reason: 'Key "$key" should peak at row $expectedLow Hz vs $row Hz',
          );
        }
        for (final col in allCols) {
          if (col == expectedHigh) continue;
          expect(
            highEnergy,
            greaterThan(_frequencyMagnitude(bytes, col) * 5),
            reason: 'Key "$key" should peak at col $expectedHigh Hz vs $col Hz',
          );
        }

        // Verify repeated calls return identical WAV content from the cache
        // while handing callers isolated copies.
        final cached = DtmfSynthesizer.synthesize(key);
        expect(cached, equals(bytes));
        expect(identical(bytes, cached), isFalse);

        uniqueBuffers.add(base64Encode(bytes));
      }

      expect(uniqueBuffers.length, allTwelveKeys.length);
    });

    test('supports custom sample rate, duration, and amplitude without caching',
        () {
      final defaultWav = DtmfSynthesizer.synthesize('5');
      final customWav = DtmfSynthesizer.synthesize(
        '5',
        sampleRate: 16000,
        durationMs: 100,
        amplitude: 0.5,
      );

      expect(defaultWav, isNotNull);
      expect(customWav, isNotNull);
      expect(identical(defaultWav, customWav), isFalse);

      // 16000 Hz * 0.1s * 2 bytes/sample = 3200 bytes + 44 header
      expect(customWav!.length, 44 + 3200);
      final header = ByteData.sublistView(customWav, 0, 44);
      expect(header.getUint32(24, Endian.little), 16000);
      expect(header.getUint32(40, Endian.little), 3200);
    });

    test('returns null safely for unsupported keys and invalid parameters', () {
      const invalidKeys = ['', 'A', 'a', '10', ' ', '+', '?', '12', '\n'];
      for (final key in invalidKeys) {
        expect(
          DtmfSynthesizer.synthesize(key),
          isNull,
          reason: 'Unsupported key "$key" must return null',
        );
      }

      expect(DtmfSynthesizer.synthesize('1', sampleRate: 0), isNull);
      expect(DtmfSynthesizer.synthesize('1', sampleRate: -8000), isNull);
      expect(DtmfSynthesizer.synthesize('1', durationMs: 0), isNull);
      expect(DtmfSynthesizer.synthesize('1', durationMs: -50), isNull);
      expect(
        DtmfSynthesizer.synthesize('1', amplitude: double.nan),
        isNull,
      );
      expect(
        DtmfSynthesizer.synthesize('1', amplitude: double.infinity),
        isNull,
      );
    });

    test('mutating a returned WAV buffer does not corrupt the cache', () {
      final first = DtmfSynthesizer.synthesize('5');
      expect(first, isNotNull);
      final originalFirstByte = first![0];
      expect(originalFirstByte, isNot(0x00));

      first[0] = 0x00;

      final second = DtmfSynthesizer.synthesize('5');
      expect(second, isNotNull);
      expect(second![0], originalFirstByte);
      expect(second, isNot(equals(first)));
    });
  });

  group('AudioService - DTMF Playback', () {
    late List<String> log;
    late FakeAudioPlayer ringtone;
    late FakeAudioPlayer voice;
    late FakeAudioPlayer dtmf;
    late AudioService service;

    setUp(() {
      log = [];
      ringtone = FakeAudioPlayer('ringtone', log);
      voice = FakeAudioPlayer('voice', log);
      dtmf = FakeAudioPlayer('dtmf', log);
      service = AudioService.custom(
        ringtonePlayer: ringtone,
        voicePlayer: voice,
        dtmfPlayer: dtmf,
      );
    });

    tearDown(() async {
      dtmf.releaseModeGate = null;
      await service.dispose();
    });

    test('playDtmfTone plays BytesSource WAV on isolated DTMF player',
        () async {
      await service.playDtmfTone('5');

      expect(dtmf.lastReleaseMode, ReleaseMode.stop);
      expect(dtmf.isPlayingNow, isTrue);
      expect(dtmf.lastSource, isA<BytesSource>());
      final bytesSource = dtmf.lastSource! as BytesSource;
      expect(bytesSource.bytes, equals(DtmfSynthesizer.synthesize('5')));
      expect(log.where((e) => e.startsWith('ringtone.')), isEmpty);
      expect(log.where((e) => e.startsWith('voice.')), isEmpty);
    });

    test('playDtmfTone does not stop or interfere with active voice playback',
        () async {
      await service.playPeerAudio('assets/audio/peer_mom.mp3');
      log.clear();

      await service.playDtmfTone('1');
      await service.playDtmfTone('#');

      expect(service.isVoicePlaying, isTrue);
      expect(service.currentAsset, 'assets/audio/peer_mom.mp3');
      expect(voice.isPlayingNow, isTrue);
      expect(log.where((e) => e.startsWith('voice.')), isEmpty);
      expect(log.where((e) => e.startsWith('ringtone.')), isEmpty);
      expect(dtmf.sourceHistory.length, 2);
      expect(
        (dtmf.sourceHistory[0] as BytesSource).bytes,
        equals(DtmfSynthesizer.synthesize('1')),
      );
      expect(
        (dtmf.sourceHistory[1] as BytesSource).bytes,
        equals(DtmfSynthesizer.synthesize('#')),
      );
    });

    test('playDtmfTone does not interfere with active ringtone playback',
        () async {
      await service.playRingtone();
      log.clear();

      await service.playDtmfTone('*');

      expect(service.isRingtonePlaying, isTrue);
      expect(ringtone.isPlayingNow, isTrue);
      expect(log.where((e) => e.startsWith('ringtone.')), isEmpty);
    });

    test('unknown key is a safe no-op that never touches DTMF player',
        () async {
      await service.playDtmfTone('Z');
      await service.playDtmfTone('');

      expect(log, isEmpty);
      expect(dtmf.lastSource, isNull);
      expect(dtmf.isPlayingNow, isFalse);
    });

    test('stopAll stops DTMF player only when it was played', () async {
      await service.playPeerAudio('assets/audio/peer_mom.mp3');
      log.clear();

      // DTMF was never played: stopAll must not call dtmf.stop.
      await service.stopAll();
      expect(log, ['ringtone.stop', 'voice.stop']);

      // Now play a DTMF tone and verify stopAll stops it cleanly, including on
      // repeated idempotent stopAll calls.
      await service.playDtmfTone('0');
      log.clear();

      await service.stopAll();
      expect(log, ['ringtone.stop', 'voice.stop', 'dtmf.stop']);
      expect(dtmf.isPlayingNow, isFalse);

      log.clear();
      await service.stopAll();
      expect(log, ['ringtone.stop', 'voice.stop', 'dtmf.stop']);
    });

    test(
        'playDtmfTone configures non-focus-stealing voice-compatible AudioContext and syncs with setSpeakerEnabled',
        () async {
      await service.playDtmfTone('5');

      final earpieceCtx = dtmf.lastAudioContext;
      expect(earpieceCtx, isNotNull);
      expect(earpieceCtx!.android.audioFocus, AndroidAudioFocus.none);
      expect(
        earpieceCtx.android.usageType,
        AndroidUsageType.voiceCommunication,
      );
      expect(earpieceCtx.android.audioMode, AndroidAudioMode.inCommunication);
      expect(earpieceCtx.android.isSpeakerphoneOn, isFalse);
      expect(earpieceCtx.iOS.category, AVAudioSessionCategory.playAndRecord);
      expect(
        earpieceCtx.iOS.options,
        contains(AVAudioSessionOptions.mixWithOthers),
      );
      expect(
        earpieceCtx.iOS.options,
        isNot(contains(AVAudioSessionOptions.defaultToSpeaker)),
      );

      // Toggling speaker updates DTMF AudioContext lazily on the next tone.
      await service.setSpeakerEnabled(true);
      await service.playDtmfTone('6');
      final speakerCtx = dtmf.lastAudioContext;
      expect(speakerCtx, isNotNull);
      expect(speakerCtx!.android.audioFocus, AndroidAudioFocus.none);
      expect(speakerCtx.android.usageType, AndroidUsageType.voiceCommunication);
      expect(speakerCtx.android.audioMode, AndroidAudioMode.inCommunication);
      expect(speakerCtx.android.isSpeakerphoneOn, isTrue);
      expect(speakerCtx.iOS.category, AVAudioSessionCategory.playAndRecord);
      expect(
        speakerCtx.iOS.options,
        containsAll([
          AVAudioSessionOptions.mixWithOthers,
          AVAudioSessionOptions.defaultToSpeaker,
        ]),
      );

      await service.setSpeakerEnabled(false);
      await service.playDtmfTone('7');
      expect(dtmf.lastAudioContext!.android.isSpeakerphoneOn, isFalse);
      expect(
        dtmf.lastAudioContext!.iOS.options,
        isNot(contains(AVAudioSessionOptions.defaultToSpeaker)),
      );
    });

    test('rapid overlapping playDtmfTone calls supersede stale in-flight tone',
        () async {
      final firstGate = Completer<void>();
      dtmf.releaseModeGate = firstGate;

      final firstPlay = service.playDtmfTone('1');
      // Let firstPlay finish setAudioContext and park on setReleaseMode.
      await Future<void>.delayed(Duration.zero);
      // Release gate for the second call before issuing it so the second tone
      // finishes while the first is still suspended at setReleaseMode.
      dtmf.releaseModeGate = null;
      final secondPlay = service.playDtmfTone('9');
      await secondPlay;

      firstGate.complete();
      await firstPlay;

      expect(dtmf.sourceHistory, hasLength(1));
      expect(
        (dtmf.sourceHistory.single as BytesSource).bytes,
        equals(DtmfSynthesizer.synthesize('9')),
      );
    });

    test('playDtmfTone debug log omits the raw dialed digit', () async {
      final captured = <String>[];
      final originalDebugPrint = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) {
        if (message != null) captured.add(message);
      };
      addTearDown(() => debugPrint = originalDebugPrint);

      await service.playDtmfTone('7');

      expect(captured, contains('[AudioService] DTMF tone triggered'));
      expect(captured.any((line) => line.contains('7')), isFalse);
    });

    test('platform errors during playDtmfTone and stopAll are safely contained',
        () async {
      dtmf.playError = StateError('platform dtmf play failed');
      await expectLater(service.playDtmfTone('9'), completes);

      dtmf.stopError = StateError('platform dtmf stop failed');
      await expectLater(service.stopAll(), completes);
    });

    test('dispose releases DTMF player and ignores subsequent tones', () async {
      await service.playDtmfTone('3');
      await service.dispose();

      expect(dtmf.isDisposed, isTrue);
      log.clear();

      await expectLater(service.playDtmfTone('4'), completes);
      expect(log, isEmpty);
    });

    test('stopAll during in-flight DTMF start prevents stale playback',
        () async {
      dtmf.releaseModeGate = Completer<void>();

      final playFuture = service.playDtmfTone('7');
      final stopFuture = service.stopAll();
      dtmf.releaseModeGate!.complete();
      await Future.wait([playFuture, stopFuture]);

      expect(log.where((e) => e.startsWith('dtmf.play')), isEmpty);
      expect(dtmf.isPlayingNow, isFalse);
    });

    test('virtual mode (enableHardware: false) handles playDtmfTone safely',
        () async {
      final virtual = AudioService.custom(enableHardware: false);
      addTearDown(virtual.dispose);

      for (final key in allTwelveKeys) {
        await expectLater(virtual.playDtmfTone(key), completes);
      }
      await expectLater(virtual.playDtmfTone('invalid'), completes);
      expect(virtual.isPlaying, isFalse);
    });

    test('RecordingAudioService records playDtmfTone calls cleanly', () async {
      final recorder = RecordingAudioService();
      addTearDown(recorder.dispose);

      await recorder.playDtmfTone('2');
      await recorder.playDtmfTone('#');

      expect(recorder.log, ['playDtmfTone:2', 'playDtmfTone:#']);
      expect(recorder.count('playDtmfTone'), 2);
    });
  });
}
