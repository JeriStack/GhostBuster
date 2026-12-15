import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'device_services.dart';
import 'dtmf_synthesizer.dart';

/// Abstract contract for audio playback during simulated calls.
abstract class AudioServiceBase {
  /// Initialize audio session / background handling.
  Future<void> initialize();

  /// Play simulated ringtone track (loops during ringing state).
  Future<void> playRingtone({String? assetPath});

  /// Explicitly stop only the ringtone player.
  Future<void> stopRingtone();

  /// Play simulated peer dialogue speech track from a bundled asset.
  Future<void> playPeerAudio(String assetPath);

  /// Alias for playPeerAudio matching scenario playback specifications.
  Future<void> playScenarioVoice(String assetPath);

  /// Play simulated peer dialogue from a device file path (user recording).
  ///
  /// Stops the ringtone first, mirroring [playPeerAudio], so the call sequence
  /// (ring -> answer -> stop ringtone -> play voice) is preserved for both
  /// bundled assets and user recordings.
  Future<void> playVoiceFile(String filePath);

  /// Explicitly stop only the voice player.
  Future<void> stopVoice();

  /// Preview a recording from a device file path on an isolated player.
  ///
  /// Independent of the call ringtone/voice players so the Voice Script Manager
  /// can preview without disturbing (or being disturbed by) a call.
  Future<void> playPreviewFile(String filePath);

  /// Preview a bundled audio asset (e.g. a ringtone) on the isolated player.
  ///
  /// Independent of the call ringtone/voice players so setup previews never
  /// disturb (or get disturbed by) a call.
  Future<void> playPreviewAsset(String assetPath);

  /// Stops the preview player.
  Future<void> stopPreview();

  /// Play a synthesized DTMF keypad tone (`0`-`9`, `*`, `#`) on an isolated
  /// player without disturbing active call ringtone or voice playback.
  Future<void> playDtmfTone(String digit);

  /// Whether the preview player is currently playing.
  bool get isPreviewPlaying;

  /// Stop all active audio streams and reset player state.
  Future<void> stopAll();

  /// Route voice playback through the device loudspeaker (`true`) or earpiece
  /// (`false`, default).
  Future<void> setSpeakerEnabled(bool enabled);

  /// Mute (`true`, volume 0.0) or unmute (`false`, volume 1.0) the voice track.
  Future<void> setVoiceMuted(bool muted);

  /// Emits once when a peer/recorded voice track finishes playing naturally.
  ///
  /// Never emits when playback is halted via [stopVoice], [stopAll], [dispose],
  /// or superseded by a newer playback request.
  Stream<void> get onVoiceComplete;

  /// Emits once when a preview track finishes playing naturally.
  ///
  /// Never emits when playback is halted via [stopPreview], [stopAll],
  /// [dispose], or superseded by a newer preview request.
  Stream<void> get onPreviewComplete;

  /// Release and dispose all audio resources.
  Future<void> dispose();

  /// Whether any audio stream is currently actively playing.
  bool get isPlaying;

  /// Whether the ringtone is actively playing/looping.
  bool get isRingtonePlaying;

  /// Whether the voice dialogue track is actively playing.
  bool get isVoicePlaying;

  /// Current audio asset path in use.
  String? get currentAsset;
}

/// Centralized audio service for the GhostBuster simulated call lifecycle.
///
/// Owns dedicated AudioPlayer resources for ringtone looping and peer voice playback.
/// Features graceful exception handling and safe fallback simulation when binary
/// audio assets are not present on disk, ensuring zero runtime crashes.
class AudioService implements AudioServiceBase {
  static final AudioService _instance = AudioService._internal();
  factory AudioService() => _instance;

  AudioPlayer? _ringtonePlayer;
  AudioPlayer? _voicePlayer;
  AudioPlayer? _previewPlayer;
  AudioPlayer? _dtmfPlayer;
  final bool _enableHardware;
  final CallAudioRouteController _routeController;

  bool _isRingtonePlaying = false;
  bool _isVoicePlaying = false;
  bool _isPreviewPlaying = false;
  bool _dtmfPlayerUsed = false;
  bool? _dtmfContextSpeakerEnabled;
  bool _iosCallAudioSessionActive = false;
  bool _isSpeakerEnabled = false;
  bool _isVoiceMuted = false;
  String? _currentAsset;
  bool _isDisposed = false;
  int _operationGeneration = 0;
  int _activeVoiceGeneration = 0;
  int _previewGeneration = 0;
  int _activePreviewGeneration = 0;
  int _dtmfGeneration = 0;

  final StreamController<void> _voiceCompleteController =
      StreamController<void>.broadcast();
  StreamSubscription<void>? _voiceCompleteSub;

  final StreamController<void> _previewCompleteController =
      StreamController<void>.broadcast();
  StreamSubscription<void>? _previewCompleteSub;

  AudioService._internal({
    bool enableHardware = true,
    CallAudioRouteController? routeController,
  })  : _enableHardware = enableHardware,
        _routeController =
            routeController ?? const PlatformCallAudioRouteController() {
    _initPlayers();
  }

  /// Visible for testing to inject mock/isolated players.
  @visibleForTesting
  AudioService.custom({
    AudioPlayer? ringtonePlayer,
    AudioPlayer? voicePlayer,
    AudioPlayer? previewPlayer,
    AudioPlayer? dtmfPlayer,
    bool enableHardware = true,
    CallAudioRouteController? routeController,
  })  : _ringtonePlayer = ringtonePlayer,
        _voicePlayer = voicePlayer,
        _previewPlayer = previewPlayer,
        _dtmfPlayer = dtmfPlayer,
        _enableHardware = enableHardware,
        _routeController =
            routeController ?? const PlatformCallAudioRouteController() {
    if (_enableHardware &&
        _ringtonePlayer == null &&
        _voicePlayer == null &&
        _previewPlayer == null &&
        _dtmfPlayer == null) {
      _initPlayers();
    } else {
      _attachVoiceCompletionListener();
      _attachPreviewCompletionListener();
    }
  }

  void _initPlayers() {
    if (!_enableHardware) return;
    try {
      _ringtonePlayer ??= AudioPlayer();
      _voicePlayer ??= AudioPlayer();
      _previewPlayer ??= AudioPlayer();
    } catch (e) {
      debugPrint('[AudioService] AudioPlayer hardware init warning: $e');
    }
    _attachVoiceCompletionListener();
    _attachPreviewCompletionListener();
  }

  void _attachVoiceCompletionListener() {
    if (!_enableHardware || _isDisposed || _voicePlayer == null) return;
    if (_voiceCompleteSub != null) return;
    try {
      _voiceCompleteSub = _voicePlayer!.onPlayerComplete.listen(
        (_) => _handleVoiceComplete(),
        onError: (Object error) {
          debugPrint('[AudioService] Voice completion stream error: $error');
        },
      );
    } catch (e) {
      debugPrint('[AudioService] Voice completion listener unavailable: $e');
    }
  }

  void _attachPreviewCompletionListener() {
    if (!_enableHardware || _isDisposed || _previewPlayer == null) return;
    if (_previewCompleteSub != null) return;
    try {
      _previewCompleteSub = _previewPlayer!.onPlayerComplete.listen(
        (_) => _handlePreviewComplete(),
        onError: (Object error) {
          debugPrint('[AudioService] Preview completion stream error: $error');
        },
      );
    } catch (e) {
      debugPrint('[AudioService] Preview completion listener unavailable: $e');
    }
  }

  void _handleVoiceComplete() {
    if (_isDisposed ||
        !_isVoicePlaying ||
        _activeVoiceGeneration == 0 ||
        _activeVoiceGeneration != _operationGeneration) {
      return;
    }
    _isVoicePlaying = false;
    _activeVoiceGeneration = 0;
    if (!_voiceCompleteController.isClosed) {
      _voiceCompleteController.add(null);
    }
  }

  void _handlePreviewComplete() {
    if (_isDisposed ||
        !_isPreviewPlaying ||
        _activePreviewGeneration == 0 ||
        _activePreviewGeneration != _previewGeneration) {
      return;
    }
    _isPreviewPlaying = false;
    _activePreviewGeneration = 0;
    if (!_previewCompleteController.isClosed) {
      _previewCompleteController.add(null);
    }
  }

  // Uses media usage rather than notificationRingtone so Android AppOps /
  // Do Not Disturb (Zen Mode) does not silently mute an armed simulated call,
  // and so in-app Volume Up/Down keys control the ringtone identically to
  // setup ringtone previews.
  AudioContext _ringtoneAudioContext() => AudioContext(
        android: const AudioContextAndroid(
          isSpeakerphoneOn: true,
          audioMode: AndroidAudioMode.normal,
          contentType: AndroidContentType.music,
          usageType: AndroidUsageType.media,
          audioFocus: AndroidAudioFocus.gainTransient,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playback,
        ),
      );

  AudioContext _voiceAudioContext({required bool speakerEnabled}) =>
      AudioContext(
        android: AudioContextAndroid(
          isSpeakerphoneOn: speakerEnabled,
          audioMode: AndroidAudioMode.inCommunication,
          contentType: AndroidContentType.speech,
          usageType: AndroidUsageType.voiceCommunication,
          audioFocus: AndroidAudioFocus.gainTransient,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playAndRecord,
          options: {
            if (speakerEnabled) AVAudioSessionOptions.defaultToSpeaker,
          },
        ),
      );

  AudioContext _dtmfAudioContext({required bool speakerEnabled}) =>
      AudioContext(
        android: AudioContextAndroid(
          isSpeakerphoneOn: speakerEnabled,
          audioMode: AndroidAudioMode.inCommunication,
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.voiceCommunication,
          audioFocus: AndroidAudioFocus.none,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playAndRecord,
          options: {
            AVAudioSessionOptions.mixWithOthers,
            if (speakerEnabled) AVAudioSessionOptions.defaultToSpeaker,
          },
        ),
      );

  AudioContext _previewAudioContext() => AudioContext(
        android: const AudioContextAndroid(
          isSpeakerphoneOn: true,
          audioMode: AndroidAudioMode.normal,
          contentType: AndroidContentType.music,
          usageType: AndroidUsageType.media,
          audioFocus: AndroidAudioFocus.gainTransientMayDuck,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playback,
        ),
      );

  AudioContext _idleIosAudioContext() => AudioContext(
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playback,
          options: const {AVAudioSessionOptions.mixWithOthers},
        ),
      );

  Future<void> _applyRingtoneAudioContext() async {
    if (!_enableHardware || _isDisposed || _ringtonePlayer == null) return;
    try {
      await _ringtonePlayer?.setAudioContext(_ringtoneAudioContext());
    } catch (e) {
      debugPrint('[AudioService] Ringtone audio context fallback: $e');
    }
  }

  Future<void> _applyVoiceAudioContext() async {
    if (!_enableHardware || _isDisposed || _voicePlayer == null) return;
    try {
      await _voicePlayer?.setAudioContext(
        _voiceAudioContext(speakerEnabled: _isSpeakerEnabled),
      );
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        _iosCallAudioSessionActive = true;
      }
    } catch (e) {
      debugPrint('[AudioService] Voice audio context fallback: $e');
    }
  }

  Future<void> _applyPreviewAudioContext() async {
    if (!_enableHardware || _isDisposed || _previewPlayer == null) return;
    try {
      await _previewPlayer?.setAudioContext(_previewAudioContext());
    } catch (e) {
      debugPrint('[AudioService] Preview audio context fallback: $e');
    }
  }

  Future<void> _applyDtmfAudioContext() async {
    if (!_enableHardware || _isDisposed || _dtmfPlayer == null) return;
    try {
      final speakerEnabled = _isSpeakerEnabled;
      await _dtmfPlayer?.setAudioContext(
        _dtmfAudioContext(speakerEnabled: speakerEnabled),
      );
      _dtmfContextSpeakerEnabled = speakerEnabled;
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        _iosCallAudioSessionActive = true;
      }
    } catch (e) {
      debugPrint('[AudioService] DTMF audio context fallback: $e');
    }
  }

  Future<void> _resetIosCallAudioSession() async {
    if (!_iosCallAudioSessionActive) return;
    _iosCallAudioSessionActive = false;
    if (!_enableHardware ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    final player = _voicePlayer ?? _dtmfPlayer;
    if (player == null) return;
    try {
      await player.setAudioContext(_idleIosAudioContext());
    } catch (e) {
      debugPrint('[AudioService] iOS audio session reset fallback: $e');
    }
  }

  Future<void> _setCallRoute(CallAudioRoute route) async {
    if (!_enableHardware) return;
    try {
      await _routeController.setRoute(route);
    } catch (e) {
      debugPrint('[AudioService] Call audio route fallback: $e');
    }
  }

  Future<void> _applyVoiceVolume() async {
    if (!_enableHardware || _isDisposed || _voicePlayer == null) return;
    try {
      await _voicePlayer?.setVolume(_isVoiceMuted ? 0.0 : 1.0);
    } catch (e) {
      debugPrint('[AudioService] Voice volume fallback: $e');
    }
  }

  @override
  bool get isPlaying => _isRingtonePlaying || _isVoicePlaying;

  @override
  bool get isRingtonePlaying => _isRingtonePlaying;

  @override
  bool get isVoicePlaying => _isVoicePlaying;

  @override
  bool get isPreviewPlaying => _isPreviewPlaying;

  @override
  String? get currentAsset => _currentAsset;

  /// Whether speakerphone routing is currently enabled for voice playback.
  bool get isSpeakerEnabled => _isSpeakerEnabled;

  /// Whether voice playback volume is currently muted.
  bool get isVoiceMuted => _isVoiceMuted;

  @override
  Stream<void> get onVoiceComplete => _voiceCompleteController.stream;

  @override
  Stream<void> get onPreviewComplete => _previewCompleteController.stream;

  @override
  Future<void> setSpeakerEnabled(bool enabled) async {
    if (_isDisposed) return;
    _isSpeakerEnabled = enabled;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      // Android's CallAudioRouteController channel does not switch iOS audio
      // routes; re-apply the voice AudioContext so
      // AVAudioSessionOptions.defaultToSpeaker toggles mid-call.
      await _applyVoiceAudioContext();
      return;
    }
    // Route via AudioManager without re-applying _voicePlayer.setAudioContext
    // mid-playback (which stops and restarts Android WrappedPlayer from 00:00).
    await _setCallRoute(
      enabled ? CallAudioRoute.speaker : CallAudioRoute.earpiece,
    );
  }

  @override
  Future<void> setVoiceMuted(bool muted) async {
    if (_isDisposed) return;
    _isVoiceMuted = muted;
    await _applyVoiceVolume();
  }

  String _cleanAssetPath(String rawPath) {
    if (rawPath.startsWith('assets/')) {
      return rawPath.substring(7);
    }
    return rawPath;
  }

  @override
  Future<void> initialize() async {
    if (_isDisposed) return;
    debugPrint('[AudioService] Audio service initialized');
  }

  @override
  Future<void> playRingtone({String? assetPath}) async {
    if (_isDisposed) return;
    final generation = ++_operationGeneration;
    _activeVoiceGeneration = 0;
    final path = assetPath ?? 'assets/audio/ringtone_telephone.mp3';

    _currentAsset = path;
    _isRingtonePlaying = true;
    debugPrint('[AudioService] Ringtone triggered: $path');

    if (!_enableHardware || _ringtonePlayer == null) return;

    try {
      await _applyRingtoneAudioContext();
      if (_isDisposed ||
          generation != _operationGeneration ||
          !_isRingtonePlaying) {
        return;
      }
      await _ringtonePlayer?.setReleaseMode(ReleaseMode.loop);
      if (_isDisposed ||
          generation != _operationGeneration ||
          !_isRingtonePlaying) {
        return;
      }
      await _ringtonePlayer?.play(AssetSource(_cleanAssetPath(path)));
    } catch (e) {
      if (generation == _operationGeneration) {
        _isRingtonePlaying = false;
      }
      debugPrint('[AudioService] Hardware ringtone playback fallback: $e');
    }
  }

  @override
  Future<void> stopRingtone() async {
    await _stopRingtonePlayer();
    debugPrint('[AudioService] Ringtone stopped');
  }

  /// Stops the ringtone player. Returns `false` if the platform stop threw,
  /// meaning the ringtone may still be audible.
  Future<bool> _stopRingtonePlayer() async {
    _isRingtonePlaying = false;
    if (_ringtonePlayer == null) return true;
    try {
      await _ringtonePlayer?.stop();
      return true;
    } catch (e) {
      debugPrint('[AudioService] Error stopping ringtone player: $e');
      return false;
    }
  }

  @override
  Future<void> playPeerAudio(String assetPath) => _playVoiceSource(
        assetPath,
        AssetSource(_cleanAssetPath(assetPath)),
        '[AudioService] Peer voice triggered: $assetPath',
      );

  @override
  Future<void> playScenarioVoice(String assetPath) => playPeerAudio(assetPath);

  @override
  Future<void> playVoiceFile(String filePath) => _playVoiceSource(
        filePath,
        DeviceFileSource(filePath),
        '[AudioService] Peer voice (file) triggered',
      );

  Future<void> _playVoiceSource(
    String assetOrPath,
    Source source,
    String logMessage,
  ) async {
    if (_isDisposed) return;
    final generation = ++_operationGeneration;
    _activeVoiceGeneration = 0;

    // Invariant: Ringtone must be stopped before voice audio begins
    final ringtoneStopped = await _stopRingtonePlayer();

    // A hang-up, reset or dispose may have happened while the stop was in
    // flight; do not mark a superseded voice request as playing.
    if (_isDisposed || generation != _operationGeneration) return;
    if (!ringtoneStopped) {
      debugPrint(
          '[AudioService] Voice not started: ringtone stop failed (avoids overlap)');
      return;
    }

    _currentAsset = assetOrPath;
    _isVoicePlaying = true;
    debugPrint(logMessage);

    if (!_enableHardware || _voicePlayer == null) return;

    try {
      await _applyVoiceAudioContext();
      if (_isDisposed ||
          generation != _operationGeneration ||
          !_isVoicePlaying) {
        return;
      }
      await _setCallRoute(
        _isSpeakerEnabled ? CallAudioRoute.speaker : CallAudioRoute.earpiece,
      );
      if (_isDisposed ||
          generation != _operationGeneration ||
          !_isVoicePlaying) {
        return;
      }
      await _voicePlayer?.setReleaseMode(ReleaseMode.stop);
      if (_isDisposed ||
          generation != _operationGeneration ||
          !_isVoicePlaying) {
        return;
      }
      await _applyVoiceVolume();
      if (_isDisposed ||
          generation != _operationGeneration ||
          !_isVoicePlaying) {
        return;
      }
      if (kIsWeb && source is AssetSource) {
        final exists = await bundleAssetExists(assetOrPath);
        if (!exists) {
          if (generation == _operationGeneration) {
            _isVoicePlaying = false;
          }
          return;
        }
        if (_isDisposed ||
            generation != _operationGeneration ||
            !_isVoicePlaying) {
          return;
        }
      }
      _activeVoiceGeneration = generation;
      await _voicePlayer?.play(source);
    } catch (e) {
      if (_activeVoiceGeneration == generation) {
        _activeVoiceGeneration = 0;
      }
      if (generation == _operationGeneration) {
        _isVoicePlaying = false;
      }
      debugPrint('[AudioService] Hardware voice playback fallback: $e');
    }
  }

  @override
  Future<void> playPreviewFile(String filePath) => _playPreviewSource(
        DeviceFileSource(filePath),
        '[AudioService] Preview triggered',
      );

  @override
  Future<void> playPreviewAsset(String assetPath) => _playPreviewSource(
        AssetSource(_cleanAssetPath(assetPath)),
        '[AudioService] Preview asset triggered: $assetPath',
      );

  Future<void> _playPreviewSource(Source source, String logMessage) async {
    if (_isDisposed) return;
    final generation = ++_previewGeneration;
    _activePreviewGeneration = 0;
    _isPreviewPlaying = true;
    debugPrint(logMessage);

    if (!_enableHardware || _previewPlayer == null) return;

    try {
      await _previewPlayer?.stop();
      if (_isDisposed ||
          generation != _previewGeneration ||
          !_isPreviewPlaying) {
        return;
      }
      await _applyPreviewAudioContext();
      if (_isDisposed ||
          generation != _previewGeneration ||
          !_isPreviewPlaying) {
        return;
      }
      await _previewPlayer?.setReleaseMode(ReleaseMode.stop);
      if (_isDisposed ||
          generation != _previewGeneration ||
          !_isPreviewPlaying) {
        return;
      }
      _activePreviewGeneration = generation;
      await _previewPlayer?.play(source);
    } catch (e) {
      if (_activePreviewGeneration == generation) {
        _activePreviewGeneration = 0;
      }
      if (generation == _previewGeneration) {
        _isPreviewPlaying = false;
      }
      debugPrint('[AudioService] Preview playback fallback: $e');
    }
  }

  @override
  Future<void> stopPreview() async {
    _previewGeneration++;
    _activePreviewGeneration = 0;
    _isPreviewPlaying = false;
    if (_previewPlayer != null) {
      try {
        await _previewPlayer?.stop();
      } catch (e) {
        debugPrint('[AudioService] Error stopping preview player: $e');
      }
    }
    debugPrint('[AudioService] Preview stopped');
  }

  @override
  Future<void> playDtmfTone(String digit) async {
    if (_isDisposed) return;
    final wavBytes = DtmfSynthesizer.synthesize(digit);
    if (wavBytes == null) return;

    final dtmfGen = ++_dtmfGeneration;
    debugPrint('[AudioService] DTMF tone triggered');

    if (!_enableHardware) return;

    try {
      final player = _dtmfPlayer ??= AudioPlayer();
      final wasUsed = _dtmfPlayerUsed;
      _dtmfPlayerUsed = true;
      if (wasUsed) {
        try {
          await player.stop();
        } catch (e) {
          debugPrint('[AudioService] Error stopping previous DTMF tone: $e');
        }
        if (_isDisposed || dtmfGen != _dtmfGeneration) return;
      }
      if (_dtmfContextSpeakerEnabled != _isSpeakerEnabled) {
        await _applyDtmfAudioContext();
        if (_isDisposed || dtmfGen != _dtmfGeneration) return;
      }
      await player.setReleaseMode(ReleaseMode.stop);
      if (_isDisposed || dtmfGen != _dtmfGeneration) return;
      await player.play(BytesSource(wavBytes, mimeType: 'audio/wav'));
    } catch (e) {
      debugPrint('[AudioService] DTMF playback fallback: $e');
    }
  }

  @override
  Future<void> stopVoice() async {
    _activeVoiceGeneration = 0;
    _isVoicePlaying = false;
    if (_voicePlayer != null) {
      try {
        await _voicePlayer?.stop();
      } catch (e) {
        debugPrint('[AudioService] Error stopping voice player: $e');
      }
    }
    debugPrint('[AudioService] Peer voice stopped');
  }

  @override
  Future<void> stopAll() async {
    _operationGeneration++;
    _activeVoiceGeneration = 0;
    _previewGeneration++;
    _activePreviewGeneration = 0;
    _dtmfGeneration++;
    _isRingtonePlaying = false;
    _isVoicePlaying = false;
    _isPreviewPlaying = false;
    _isSpeakerEnabled = false;
    _isVoiceMuted = false;
    _currentAsset = null;

    // Independent stops ensure failure of one player does not block the other
    if (_ringtonePlayer != null) {
      try {
        await _ringtonePlayer?.stop();
      } catch (e) {
        debugPrint('[AudioService] Error stopping ringtone during stopAll: $e');
      }
    }

    if (_voicePlayer != null) {
      try {
        await _voicePlayer?.stop();
      } catch (e) {
        debugPrint('[AudioService] Error stopping voice during stopAll: $e');
      }
    }

    if (_previewPlayer != null) {
      try {
        await _previewPlayer?.stop();
      } catch (e) {
        debugPrint('[AudioService] Error stopping preview during stopAll: $e');
      }
    }

    if (_dtmfPlayer != null && _dtmfPlayerUsed) {
      try {
        await _dtmfPlayer?.stop();
      } catch (e) {
        debugPrint('[AudioService] Error stopping DTMF during stopAll: $e');
      }
    }

    _dtmfContextSpeakerEnabled = null;
    await _resetIosCallAudioSession();
    await _setCallRoute(CallAudioRoute.normal);

    debugPrint('[AudioService] All audio tracks stopped');
  }

  @override
  Future<void> dispose() async {
    if (_isDisposed) return;
    _isDisposed = true;
    await stopAll();

    try {
      await _voiceCompleteSub?.cancel();
    } catch (e) {
      debugPrint(
          '[AudioService] Error cancelling voice completion listener: $e');
    } finally {
      _voiceCompleteSub = null;
    }

    if (!_voiceCompleteController.isClosed) {
      await _voiceCompleteController.close();
    }

    try {
      await _previewCompleteSub?.cancel();
    } catch (e) {
      debugPrint(
          '[AudioService] Error cancelling preview completion listener: $e');
    } finally {
      _previewCompleteSub = null;
    }

    if (!_previewCompleteController.isClosed) {
      await _previewCompleteController.close();
    }

    try {
      await _ringtonePlayer?.dispose();
    } catch (e) {
      debugPrint('[AudioService] Error disposing ringtone player: $e');
    } finally {
      _ringtonePlayer = null;
    }

    try {
      await _voicePlayer?.dispose();
    } catch (e) {
      debugPrint('[AudioService] Error disposing voice player: $e');
    } finally {
      _voicePlayer = null;
    }

    try {
      await _previewPlayer?.dispose();
    } catch (e) {
      debugPrint('[AudioService] Error disposing preview player: $e');
    } finally {
      _previewPlayer = null;
    }

    try {
      await _dtmfPlayer?.dispose();
    } catch (e) {
      debugPrint('[AudioService] Error disposing DTMF player: $e');
    } finally {
      _dtmfPlayer = null;
      _dtmfPlayerUsed = false;
    }

    debugPrint('[AudioService] AudioService disposed');
  }
}
