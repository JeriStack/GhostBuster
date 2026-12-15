import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../models/voice_scenario.dart';
import '../services/audio_service.dart';
import '../services/voice_recorder.dart';
import '../services/voice_scenario_store.dart';

/// High-level phases of the Voice Script Manager.
enum ManagerPhase {
  /// Loading the persisted scenario list.
  loading,

  /// Showing the saved scenario list (possibly empty).
  list,

  /// Actively recording or paused.
  recording,

  /// Recording captured; awaiting preview / save / retake decision.
  review,
}

/// Recording error categories surfaced to the UI for localized messaging.
enum RecordingError {
  none,
  permissionDenied,
  permissionPermanentlyDenied,
  startFailed,
  saveFailed,
  emptyRecording,
}

/// Orchestrates recording, previewing, and persistence for voice scenarios.
///
/// UI-framework agnostic (no BuildContext) so it can be unit tested with fake
/// recorder/store/audio collaborators. All external operations are guarded
/// against stale async callbacks via [_generation].
class VoiceScriptManagerController extends ChangeNotifier {
  final VoiceRecorderBase _recorder;
  final VoiceScenarioStore _store;
  final AudioServiceBase _audio;
  final String Function() _idFactory;
  final DateTime Function() _clock;

  VoiceScriptManagerController({
    required VoiceRecorderBase recorder,
    required VoiceScenarioStore store,
    required AudioServiceBase audio,
    String Function()? idFactory,
    DateTime Function()? clock,
  })  : _recorder = recorder,
        _store = store,
        _audio = audio,
        _idFactory = idFactory ??
            (() => DateTime.now().microsecondsSinceEpoch.toString()),
        _clock = clock ?? DateTime.now {
    try {
      _previewCompleteSub = _audio.onPreviewComplete.listen(
        (_) {
          if (_isDisposed || _previewingId == null) return;
          _previewingId = null;
          _safeNotify();
        },
        onError: (Object error) {
          debugPrint(
            '[VoiceScriptManagerController] Preview completion error: $error',
          );
        },
      );
    } catch (error) {
      debugPrint(
        '[VoiceScriptManagerController] Preview listener unavailable: $error',
      );
    }
  }

  ManagerPhase _phase = ManagerPhase.loading;
  List<VoiceScenario> _scenarios = const [];
  RecordingError _error = RecordingError.none;

  bool _isPaused = false;
  Duration _elapsed = Duration.zero;
  double _level = 0;
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _ticker;
  StreamSubscription<double>? _ampSub;
  StreamSubscription<void>? _previewCompleteSub;

  String? _pendingFilePath;
  int _pendingDurationMs = 0;
  String? _previewingId;
  String? _pendingPreviewId;
  bool _isDisposed = false;
  bool _isStartingRecording = false;
  bool _isRetaking = false;
  bool _isSaving = false;
  int _generation = 0;
  int _previewGeneration = 0;

  ManagerPhase get phase => _phase;
  List<VoiceScenario> get scenarios => List.unmodifiable(_scenarios);
  bool get isEmpty => _scenarios.isEmpty;
  RecordingError get error => _error;
  bool get isPaused => _isPaused;
  Duration get elapsed => _elapsed;
  double get level => _level;

  /// Id of the scenario currently previewing, or null.
  String? get previewingId => _previewingId;

  /// Formatted mm:ss elapsed recording time.
  String get formattedElapsed {
    final totalSeconds = _elapsed.inSeconds;
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _safeNotify() {
    if (!_isDisposed) notifyListeners();
  }

  /// Loads persisted scenarios into the list phase.
  Future<void> load() async {
    _phase = ManagerPhase.loading;
    _safeNotify();
    final loaded = await _store.loadAll();
    if (_isDisposed) return;
    _scenarios = loaded;
    _phase = ManagerPhase.list;
    _safeNotify();
  }

  void clearError() {
    if (_error == RecordingError.none) return;
    _error = RecordingError.none;
    _safeNotify();
  }

  void _deleteFileIfExistsSync(String? path) {
    if (path == null || path.isEmpty) return;
    try {
      final file = File(path);
      if (file.existsSync()) {
        file.deleteSync();
      }
    } catch (error) {
      debugPrint(
        '[VoiceScriptManagerController] Failed to delete temp file (${error.runtimeType})',
      );
    }
  }

  Future<void> _deleteFileIfExists(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (error) {
      debugPrint(
        '[VoiceScriptManagerController] Failed to delete temp file (${error.runtimeType})',
      );
    }
  }

  /// Begins a new recording after verifying microphone permission.
  Future<void> startRecording() async {
    if (_isDisposed ||
        _isStartingRecording ||
        _phase == ManagerPhase.recording) {
      return;
    }
    _isStartingRecording = true;
    try {
      final generation = ++_generation;
      _error = RecordingError.none;
      await stopPreview();
      if (_isDisposed || generation != _generation) return;

      final status = await _recorder.ensurePermission();
      if (_isDisposed || generation != _generation) return;
      if (status == MicPermissionStatus.permanentlyDenied) {
        _error = RecordingError.permissionPermanentlyDenied;
        _safeNotify();
        return;
      }
      if (status != MicPermissionStatus.granted) {
        _error = RecordingError.permissionDenied;
        _safeNotify();
        return;
      }

      final id = _idFactory();
      final dir = await _store.recordingsDirectory();
      if (_isDisposed || generation != _generation) return;
      final path = '$dir/scenario_$id.${VoiceRecorder.fileExtension}';

      try {
        await _recorder.start(path);
      } catch (error) {
        await _deleteFileIfExists(path);
        _error = RecordingError.startFailed;
        _safeNotify();
        return;
      }
      if (_isDisposed || generation != _generation) {
        // Superseded (e.g. cancelled) while starting: stop quietly.
        try {
          await _recorder.cancel();
        } catch (_) {}
        await _deleteFileIfExists(path);
        return;
      }

      _pendingFilePath = path;
      _pendingDurationMs = 0;
      _isPaused = false;
      _elapsed = Duration.zero;
      _level = 0;
      _phase = ManagerPhase.recording;
      _stopwatch
        ..reset()
        ..start();
      _startTicker();
      await _ampSub?.cancel();
      _ampSub = _recorder.amplitudeStream().listen((value) {
        _level = value;
        _safeNotify();
      });
      _safeNotify();
    } finally {
      _isStartingRecording = false;
    }
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (_isDisposed || _phase != ManagerPhase.recording || _isPaused) return;
      _elapsed = _stopwatch.elapsed;
      _safeNotify();
    });
  }

  Future<void> pauseRecording() async {
    if (_phase != ManagerPhase.recording || _isPaused) return;
    try {
      await _recorder.pause();
      if (_isDisposed || _phase != ManagerPhase.recording) return;
      final paused = await _recorder.isPaused();
      if (_isDisposed || _phase != ManagerPhase.recording) return;
      _isPaused = paused;
      if (_isPaused) {
        _stopwatch.stop();
        _elapsed = _stopwatch.elapsed;
      }
    } catch (_) {
      // Preserve prior pause state if recorder threw.
    }
    _safeNotify();
  }

  Future<void> resumeRecording() async {
    if (_phase != ManagerPhase.recording || !_isPaused) return;
    try {
      await _recorder.resume();
      if (_isDisposed || _phase != ManagerPhase.recording) return;
      final paused = await _recorder.isPaused();
      if (_isDisposed || _phase != ManagerPhase.recording) return;
      _isPaused = paused;
      if (!_isPaused) {
        _stopwatch.start();
      }
    } catch (_) {
      // Preserve prior pause state if recorder threw.
    }
    _safeNotify();
  }

  /// Stops recording and moves to the review phase.
  Future<void> stopRecording() async {
    if (_phase != ManagerPhase.recording) return;
    _stopwatch.stop();
    _elapsed = _stopwatch.elapsed;
    _ticker?.cancel();
    _ticker = null;
    await _ampSub?.cancel();
    _ampSub = null;

    final specPath = _pendingFilePath;
    RecordingResult result;
    try {
      result = await _recorder.stop();
    } catch (error) {
      _pendingFilePath = null;
      await _deleteFileIfExists(specPath);
      _error = RecordingError.startFailed;
      _phase = ManagerPhase.list;
      _safeNotify();
      return;
    }
    if (_isDisposed) {
      await _deleteFileIfExists(result.path);
      if (specPath != result.path) {
        await _deleteFileIfExists(specPath);
      }
      return;
    }

    // A null/empty path from stop() means no usable file was produced; the
    // speculative start path is not trusted as a fallback here.
    final path =
        (result.path != null && result.path!.isNotEmpty) ? result.path! : null;
    if (path == null) {
      _pendingFilePath = null;
      await _deleteFileIfExists(specPath);
      _error = RecordingError.emptyRecording;
      _phase = ManagerPhase.list;
      _safeNotify();
      return;
    }
    if (specPath != null && specPath != path) {
      await _deleteFileIfExists(specPath);
    }
    _pendingFilePath = path;
    _pendingDurationMs = math.max(1, _stopwatch.elapsedMilliseconds);
    _isPaused = false;
    _phase = ManagerPhase.review;
    _safeNotify();
  }

  /// Cancels an in-progress recording or discards a review recording.
  Future<void> cancelRecording() async {
    _generation++;
    _previewGeneration++;
    _ticker?.cancel();
    _ticker = null;
    _stopwatch
      ..stop()
      ..reset();
    final ampSub = _ampSub;
    _ampSub = null;
    final wasRecording = _phase == ManagerPhase.recording;
    final pendingPath = _pendingFilePath;
    _pendingFilePath = null;
    _pendingDurationMs = 0;
    _isPaused = false;
    _elapsed = Duration.zero;
    _level = 0;
    _previewingId = null;
    _phase = ManagerPhase.list;
    _safeNotify();

    if (ampSub != null) {
      await ampSub.cancel();
    }
    if (wasRecording) {
      try {
        await _recorder.cancel();
      } catch (_) {}
    }
    await _deleteFileIfExists(pendingPath);
    await _audio.stopPreview();
  }

  /// Discards the just-captured recording and starts a fresh one.
  Future<void> retake() async {
    if (_isDisposed ||
        _isRetaking ||
        _isStartingRecording ||
        _phase != ManagerPhase.review) {
      return;
    }
    _isRetaking = true;
    try {
      final generation = ++_generation;
      await stopPreview();
      if (_isDisposed || generation != _generation) return;

      final oldPath = _pendingFilePath;
      _pendingFilePath = null;
      _pendingDurationMs = 0;
      _elapsed = Duration.zero;
      _level = 0;
      _stopwatch
        ..stop()
        ..reset();
      await _deleteFileIfExists(oldPath);
      if (_isDisposed || generation != _generation) return;
      _phase = ManagerPhase.list;
      await startRecording();
    } finally {
      _isRetaking = false;
    }
  }

  /// Previews the pending (unsaved) recording.
  Future<void> previewPending() async {
    if (_isDisposed) return;
    final path = _pendingFilePath;
    if (path == null) return;
    final recordingGen = _generation;
    final previewGen = ++_previewGeneration;
    try {
      await _audio.playPreviewFile(path);
    } catch (error) {
      debugPrint('[VoiceScriptManagerController] Preview failed: $error');
    }
    if (_isDisposed ||
        recordingGen != _generation ||
        previewGen != _previewGeneration ||
        _pendingFilePath != path) {
      return;
    }
    if (!_audio.isPreviewPlaying) {
      if (_previewingId != null) {
        _previewingId = null;
        _safeNotify();
      }
      return;
    }
    _previewingId = '__pending__';
    _safeNotify();
  }

  /// Previews a saved scenario, guarding against a missing file.
  Future<bool> previewScenario(VoiceScenario scenario) async {
    if (_isDisposed) return false;
    final recordingGen = _generation;
    final previewGen = ++_previewGeneration;
    _pendingPreviewId = scenario.id;
    try {
      final exists = await _store.audioExists(scenario);
      if (_isDisposed ||
          recordingGen != _generation ||
          previewGen != _previewGeneration) {
        return false;
      }
      if (!exists) {
        _error = RecordingError.emptyRecording;
        _safeNotify();
        return false;
      }
      try {
        await _audio.playPreviewFile(scenario.filePath);
      } catch (error) {
        debugPrint('[VoiceScriptManagerController] Preview failed: $error');
      }
      if (_isDisposed ||
          recordingGen != _generation ||
          previewGen != _previewGeneration) {
        return false;
      }
      if (!_audio.isPreviewPlaying) {
        if (_previewingId != null) {
          _previewingId = null;
          _safeNotify();
        }
        return false;
      }
      _previewingId = scenario.id;
      _safeNotify();
      return true;
    } finally {
      if (previewGen == _previewGeneration) {
        _pendingPreviewId = null;
      }
    }
  }

  Future<void> stopPreview() async {
    _previewGeneration++;
    _pendingPreviewId = null;
    await _audio.stopPreview();
    if (_isDisposed) return;
    _previewingId = null;
    _safeNotify();
  }

  /// Saves the pending recording as a named scenario.
  Future<VoiceScenario?> save({
    required String name,
    String description = '',
  }) async {
    if (_isDisposed || _isSaving) {
      return null;
    }
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      return null;
    }
    final path = _pendingFilePath;
    if (path == null || path.isEmpty) {
      _error = RecordingError.saveFailed;
      _safeNotify();
      return null;
    }

    _isSaving = true;
    final generation = _generation;
    final durationMs = _pendingDurationMs;
    try {
      await stopPreview();
      if (_isDisposed ||
          generation != _generation ||
          _pendingFilePath != path) {
        return null;
      }

      final scenario = VoiceScenario(
        id: _idFactory(),
        name: trimmedName,
        description: description.trim(),
        filePath: path,
        durationMs: durationMs,
        createdAt: _clock().toUtc(),
      );

      // Clear pending ownership before persisting so concurrent dispose() or
      // cancelRecording() cannot delete the file once upsert begins.
      _pendingFilePath = null;
      try {
        final updated = await _store.upsert(scenario);
        if (_isDisposed || generation != _generation) {
          return scenario;
        }
        _scenarios = updated;
      } catch (error) {
        if (!_isDisposed && generation == _generation) {
          _pendingFilePath = path;
          _error = RecordingError.saveFailed;
          _safeNotify();
        }
        return null;
      }

      _pendingDurationMs = 0;
      _elapsed = Duration.zero;
      _phase = ManagerPhase.list;
      _safeNotify();
      return scenario;
    } finally {
      _isSaving = false;
    }
  }

  /// Renames / re-describes an existing scenario.
  Future<void> rename(String id,
      {required String name, String description = ''}) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) return;
    _scenarios = await _store.rename(
      id,
      name: trimmedName,
      description: description.trim(),
    );
    _safeNotify();
  }

  /// Deletes a scenario and stops its preview if it is playing or starting.
  Future<void> delete(String id) async {
    if (_previewingId == id || _pendingPreviewId == id) {
      await stopPreview();
    }
    if (_isDisposed) return;
    _scenarios = await _store.delete(id);
    _safeNotify();
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _generation++;
    _previewGeneration++;
    _ticker?.cancel();
    _ticker = null;
    _stopwatch.stop();
    final ampSub = _ampSub;
    _ampSub = null;
    if (ampSub != null) {
      unawaited(ampSub.cancel());
    }
    final previewSub = _previewCompleteSub;
    _previewCompleteSub = null;
    if (previewSub != null) {
      unawaited(previewSub.cancel());
    }
    final wasRecording = _phase == ManagerPhase.recording;
    final pendingPath = _pendingFilePath;
    _pendingFilePath = null;
    if (!wasRecording) {
      _deleteFileIfExistsSync(pendingPath);
    }
    unawaited(() async {
      if (wasRecording) {
        try {
          await _recorder.cancel();
        } catch (_) {}
        await _deleteFileIfExists(pendingPath);
      }
      await _recorder.dispose();
    }());
    unawaited(_audio.stopPreview());
    super.dispose();
  }
}
