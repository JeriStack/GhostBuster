import 'dart:math' as math;
import 'dart:typed_data';

/// Pure-Dart ITU-T Q.23 dual-tone multi-frequency (DTMF) PCM WAV synthesizer.
///
/// Generates 16-bit signed mono PCM WAV buffers in memory with a 5 ms linear
/// fade-in/fade-out envelope to prevent clicks, requiring zero bundled audio
/// assets or external dependencies.
class DtmfSynthesizer {
  DtmfSynthesizer._();

  /// Default output sample rate in Hz (standard telephony narrowband).
  static const int defaultSampleRate = 8000;

  /// Default tone duration in milliseconds.
  static const int defaultDurationMs = 140;

  /// Default peak amplitude scale in the range `0.0..1.0`.
  static const double defaultAmplitude = 0.25;

  static const int _fadeDurationMs = 5;
  static const int _wavHeaderLength = 44;
  static const int _bitsPerSample = 16;
  static const int _numChannels = 1;

  /// Standard ITU-T keypad frequency pairs `(lowRowHz, highColHz)`.
  static const Map<String, (double, double)> _keyFrequencies = {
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

  /// In-memory cache of synthesized WAV buffers for the default parameters.
  static final Map<String, Uint8List> _defaultCache = <String, Uint8List>{};

  /// All 12 standard DTMF keypad keys supported by [synthesize].
  static Iterable<String> get supportedKeys => _keyFrequencies.keys;

  /// Synthesizes a 16-bit mono PCM WAV buffer for the given keypad [key].
  ///
  /// Returns `null` if [key] is not one of the 12 standard DTMF keypad keys
  /// (`0`-`9`, `*`, `#`) or if [sampleRate], [durationMs], or [amplitude] is
  /// invalid. Results for the default parameter values are cached in memory.
  static Uint8List? synthesize(
    String key, {
    int sampleRate = defaultSampleRate,
    int durationMs = defaultDurationMs,
    double amplitude = defaultAmplitude,
  }) {
    final freqs = _keyFrequencies[key];
    if (freqs == null) return null;
    if (sampleRate <= 0 || durationMs <= 0) return null;
    if (amplitude.isNaN || amplitude.isInfinite) return null;

    final numSamples = (sampleRate * durationMs) ~/ 1000;
    if (numSamples <= 0) return null;

    final useCache = sampleRate == defaultSampleRate &&
        durationMs == defaultDurationMs &&
        amplitude == defaultAmplitude;
    if (useCache) {
      final cached = _defaultCache[key];
      if (cached != null) return Uint8List.fromList(cached);
    }

    const bytesPerSample = _bitsPerSample ~/ 8;
    final dataSize = numSamples * _numChannels * bytesPerSample;
    final totalSize = _wavHeaderLength + dataSize;

    final bytes = Uint8List(totalSize);
    final data = ByteData.view(bytes.buffer);

    // RIFF chunk descriptor (12 bytes)
    bytes[0] = 0x52; // 'R'
    bytes[1] = 0x49; // 'I'
    bytes[2] = 0x46; // 'F'
    bytes[3] = 0x46; // 'F'
    data.setUint32(4, 36 + dataSize, Endian.little);
    bytes[8] = 0x57; // 'W'
    bytes[9] = 0x41; // 'A'
    bytes[10] = 0x56; // 'V'
    bytes[11] = 0x45; // 'E'

    // fmt sub-chunk (24 bytes)
    bytes[12] = 0x66; // 'f'
    bytes[13] = 0x6D; // 'm'
    bytes[14] = 0x74; // 't'
    bytes[15] = 0x20; // ' '
    data.setUint32(16, 16, Endian.little); // Subchunk1Size (PCM)
    data.setUint16(20, 1, Endian.little); // AudioFormat = 1 (linear PCM)
    data.setUint16(22, _numChannels, Endian.little);
    data.setUint32(24, sampleRate, Endian.little);
    data.setUint32(
      28,
      sampleRate * _numChannels * bytesPerSample,
      Endian.little,
    ); // ByteRate
    data.setUint16(
      32,
      _numChannels * bytesPerSample,
      Endian.little,
    ); // BlockAlign
    data.setUint16(34, _bitsPerSample, Endian.little);

    // data sub-chunk header (8 bytes)
    bytes[36] = 0x64; // 'd'
    bytes[37] = 0x61; // 'a'
    bytes[38] = 0x74; // 't'
    bytes[39] = 0x61; // 'a'
    data.setUint32(40, dataSize, Endian.little);

    // PCM 16-bit signed little-endian samples with 5 ms linear fade envelope
    final (lowFreq, highFreq) = freqs;
    final clampedAmplitude = amplitude.clamp(0.0, 1.0).toDouble();
    const twoPi = 2.0 * math.pi;
    final fadeSamples =
        math.min((sampleRate * _fadeDurationMs) ~/ 1000, numSamples ~/ 2);

    for (var i = 0; i < numSamples; i++) {
      final t = i / sampleRate;
      var envelope = 1.0;
      if (fadeSamples > 0) {
        if (i < fadeSamples) {
          envelope = i / fadeSamples;
        } else if (i >= numSamples - fadeSamples) {
          envelope = (numSamples - 1 - i) / fadeSamples;
        }
      }
      final sample = 0.5 *
          (math.sin(twoPi * lowFreq * t) + math.sin(twoPi * highFreq * t));
      final pcm = (sample * clampedAmplitude * envelope * 32767.0)
          .round()
          .clamp(-32768, 32767)
          .toInt();
      data.setInt16(
        _wavHeaderLength + (i * bytesPerSample),
        pcm,
        Endian.little,
      );
    }

    if (useCache) {
      _defaultCache[key] = bytes;
      return Uint8List.fromList(bytes);
    }

    return bytes;
  }
}
