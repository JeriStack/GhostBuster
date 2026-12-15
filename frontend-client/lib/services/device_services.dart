import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

bool _hasServicesBinding(String logTag) {
  try {
    ServicesBinding.instance;
    return true;
  } catch (error) {
    debugPrint('[$logTag] ServicesBinding unavailable: $error');
    return false;
  }
}

/// Desired audio output route for an active simulated call.
enum CallAudioRoute { normal, earpiece, speaker }

/// Controls native call audio routing between earpiece, speaker, and normal.
abstract class CallAudioRouteController {
  Future<void> setRoute(CallAudioRoute route);
}

/// Platform implementation backed by `ghostbuster/audio` (`setCallAudioRoute`).
///
/// Platforms without the native handler (iOS, web, desktop, tests) swallow
/// [MissingPluginException] and [PlatformException] as best-effort.
class PlatformCallAudioRouteController implements CallAudioRouteController {
  const PlatformCallAudioRouteController();

  static const MethodChannel _channel = MethodChannel('ghostbuster/audio');

  @override
  Future<void> setRoute(CallAudioRoute route) async {
    if (!_hasServicesBinding('CallAudioRouteController')) return;
    try {
      await _channel.invokeMethod<void>('setCallAudioRoute', route.name);
    } on MissingPluginException catch (error) {
      debugPrint('[CallAudioRouteController] Channel unavailable: $error');
    } on PlatformException catch (error) {
      debugPrint(
        '[CallAudioRouteController] setCallAudioRoute(${route.name}) failed: $error',
      );
    } catch (error) {
      debugPrint('[CallAudioRouteController] Unexpected error: $error');
    }
  }
}

/// Keeps the display awake while a simulation is in progress.
///
/// GhostBuster's countdown is a foreground Dart timer: if the screen sleeps,
/// Android pauses the app and the countdown is cancelled by the lifecycle
/// policy. Holding the screen on during countdown/ringing/active prevents that.
abstract class ScreenWakeController {
  Future<void> setKeepScreenOn(bool keepOn);
}

/// Android implementation backed by `FLAG_KEEP_SCREEN_ON` in MainActivity.
///
/// Platforms without the channel (iOS, web, desktop, tests) throw
/// MissingPluginException, which the caller treats as best-effort.
class PlatformScreenWakeController implements ScreenWakeController {
  const PlatformScreenWakeController();

  static const MethodChannel _channel = MethodChannel('ghostbuster/screen');

  @override
  Future<void> setKeepScreenOn(bool keepOn) =>
      _channel.invokeMethod<void>('setKeepScreenOn', keepOn);
}

/// Returns whether a bundled asset can be loaded.
typedef AssetProbe = Future<bool> Function(String assetPath);

Set<String>? _cachedBundleAssets;

/// Clears the in-memory [AssetManifest] cache used by [bundleAssetExists].
@visibleForTesting
void resetBundleAssetCache() {
  _cachedBundleAssets = null;
}

/// Default [AssetProbe]: checks Flutter's [AssetManifest] first so missing
/// optional assets (such as unbundled peer voice tracks) return `false` without
/// issuing a failing HTTP 404 fetch on Flutter Web, falling back to
/// [rootBundle.load] when no manifest is present (e.g. minimal test bindings).
Future<bool> bundleAssetExists(String assetPath) async {
  var manifestAssets = _cachedBundleAssets;
  if (manifestAssets == null) {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      manifestAssets = manifest.listAssets().toSet();
      _cachedBundleAssets = manifestAssets;
    } catch (_) {
      manifestAssets = null;
    }
  }
  if (manifestAssets != null) {
    return manifestAssets.contains(assetPath);
  }
  try {
    await rootBundle.load(assetPath);
    return true;
  } catch (error) {
    debugPrint('[AssetProbe] Missing asset $assetPath');
    return false;
  }
}

/// Controls tactile vibration pulses while an incoming simulated call is ringing.
abstract class RingVibrationController {
  /// Starts periodic ring vibration pulses. Idempotent when already active.
  void startRingingVibration();

  /// Stops any active ring vibration cadence immediately.
  void stop();

  /// Permanently stops and releases ring vibration resources.
  void dispose();
}

/// Callback that triggers a single haptic/vibration pulse.
typedef HapticPulseCallback = Future<void> Function();

/// Periodic haptic pulse controller for incoming simulated calls.
///
/// Defaults to [HapticFeedback.heavyImpact] so ringing produces a phone-like
/// vibration cadence without extra native plugins or permissions. Platform
/// exceptions (synchronous or asynchronous) are safely contained so tests and
/// non-haptic platforms never crash.
class HapticRingVibrationController implements RingVibrationController {
  HapticRingVibrationController({
    HapticPulseCallback? pulse,
    Duration interval = defaultInterval,
  })  : _pulse = pulse ?? HapticFeedback.heavyImpact,
        _interval = interval;

  /// Default cadence between ring vibration pulses.
  static const Duration defaultInterval = Duration(milliseconds: 1200);

  final HapticPulseCallback _pulse;
  final Duration _interval;
  Timer? _timer;
  bool _isDisposed = false;

  /// Whether a ringing vibration cadence is currently active.
  bool get isActive => _timer != null;

  @override
  void startRingingVibration() {
    if (_isDisposed || _timer != null) return;
    _timer = Timer.periodic(_interval, (_) {
      if (_isDisposed) {
        stop();
        return;
      }
      _triggerPulse();
    });
    _triggerPulse();
  }

  void _triggerPulse() {
    unawaited(
      Future<void>.sync(_pulse).catchError((Object error) {
        debugPrint(
            '[RingVibrationController] Haptic pulse unavailable: $error');
      }),
    );
  }

  @override
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    stop();
  }
}

/// Native Android ring vibration controller backed by `ghostbuster/audio`,
/// falling back to [HapticRingVibrationController] when unavailable.
class PlatformRingVibrationController implements RingVibrationController {
  PlatformRingVibrationController({RingVibrationController? fallback})
      : _fallback = fallback ?? HapticRingVibrationController();

  static const MethodChannel _channel = MethodChannel('ghostbuster/audio');

  final RingVibrationController _fallback;
  bool _isActive = false;
  bool _usingFallback = false;
  bool _isDisposed = false;
  int _generation = 0;

  @override
  void startRingingVibration() {
    if (_isDisposed || _isActive) return;
    _isActive = true;
    _usingFallback = false;
    final generation = ++_generation;

    if (!_hasServicesBinding('RingVibrationController')) {
      _activateFallback(generation);
      return;
    }

    unawaited(_startNative(generation));
  }

  Future<void> _startNative(int generation) async {
    var started = false;
    try {
      final result = await _channel.invokeMethod<bool>('startRingVibration');
      started = result == true;
    } on MissingPluginException catch (error) {
      debugPrint('[RingVibrationController] Channel unavailable: $error');
      started = false;
    } on PlatformException catch (error) {
      debugPrint('[RingVibrationController] startRingVibration failed: $error');
      started = false;
    } catch (error) {
      debugPrint('[RingVibrationController] Unexpected start error: $error');
      started = false;
    }

    if (_isDisposed || !_isActive || generation != _generation) {
      return;
    }

    if (!started) {
      _activateFallback(generation);
    }
  }

  void _activateFallback(int generation) {
    if (_isDisposed || !_isActive || generation != _generation) return;
    _usingFallback = true;
    _fallback.startRingingVibration();
  }

  Future<void> _invokeStopNative() async {
    try {
      await _channel.invokeMethod<void>('stopRingVibration');
    } on MissingPluginException catch (error) {
      debugPrint('[RingVibrationController] Channel unavailable: $error');
    } on PlatformException catch (error) {
      debugPrint('[RingVibrationController] stopRingVibration failed: $error');
    } catch (error) {
      debugPrint('[RingVibrationController] Unexpected stop error: $error');
    }
  }

  @override
  void stop() {
    _generation++;
    final wasActive = _isActive;
    final wasUsingFallback = _usingFallback;
    _isActive = false;
    _usingFallback = false;

    if (wasUsingFallback) {
      _fallback.stop();
    }
    if (wasActive && _hasServicesBinding('RingVibrationController')) {
      unawaited(_invokeStopNative());
    }
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    stop();
    _fallback.dispose();
  }
}

/// Monitors the hardware proximity sensor during active earpiece calls.
abstract class ProximitySensorController {
  /// Broadcast stream of proximity state (`true` = near ear, `false` = far).
  Stream<bool> get onProximityChanged;

  /// Enables or disables native proximity monitoring.
  Future<void> setMonitoringEnabled(bool enabled);

  /// Stops monitoring and releases controller resources.
  void dispose();
}

/// Platform implementation backed by `ghostbuster/screen` and
/// `ghostbuster/proximity`.
///
/// Lazily subscribes to the event channel only while monitoring is enabled so
/// the sensor stays dormant outside active earpiece calls. Platform and
/// stream errors are caught and logged via [debugPrint] so tests and
/// unsupported devices never fail.
class PlatformProximitySensorController implements ProximitySensorController {
  static const MethodChannel _screenChannel =
      MethodChannel('ghostbuster/screen');
  static const EventChannel _eventChannel =
      EventChannel('ghostbuster/proximity');

  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  StreamSubscription<dynamic>? _eventSub;
  bool _monitoringEnabled = false;
  bool _nativeCleanupNeeded = false;
  bool _isDisposed = false;
  int _generation = 0;

  @override
  Stream<bool> get onProximityChanged => _controller.stream;

  @override
  Future<void> setMonitoringEnabled(bool enabled) async {
    if (_isDisposed) return;
    final generation = ++_generation;

    if (!enabled) {
      _monitoringEnabled = false;
      await _cancelEventSubscription();
      if (_isDisposed || generation != _generation) return;
      _nativeCleanupNeeded = false;
      await _invokeSetMonitoring(false);
      return;
    }

    _monitoringEnabled = true;
    _nativeCleanupNeeded = true;
    _ensureEventSubscription();
    final applied = await _invokeSetMonitoring(true);
    if (_isDisposed || generation != _generation || !_monitoringEnabled) {
      return;
    }
    if (applied == false) {
      _monitoringEnabled = false;
      _nativeCleanupNeeded = false;
      await _cancelEventSubscription();
    }
  }

  void _ensureEventSubscription() {
    if (_eventSub != null ||
        _isDisposed ||
        !_hasServicesBinding('ProximitySensorController')) {
      return;
    }
    try {
      _eventSub = _eventChannel.receiveBroadcastStream().listen(
        (dynamic event) {
          if (_isDisposed || !_monitoringEnabled) return;
          if (event is bool && !_controller.isClosed) {
            _controller.add(event);
          }
        },
        onError: (Object error) {
          debugPrint('[ProximitySensorController] Stream error: $error');
        },
      );
    } on MissingPluginException catch (error) {
      debugPrint('[ProximitySensorController] Channel unavailable: $error');
    } on PlatformException catch (error) {
      debugPrint('[ProximitySensorController] Subscribe failed: $error');
    } catch (error) {
      debugPrint('[ProximitySensorController] Unexpected listen error: $error');
    }
  }

  Future<void> _cancelEventSubscription() async {
    final sub = _eventSub;
    _eventSub = null;
    if (sub == null) return;
    try {
      await sub.cancel();
    } on MissingPluginException catch (error) {
      debugPrint('[ProximitySensorController] Cancel unavailable: $error');
    } on PlatformException catch (error) {
      debugPrint('[ProximitySensorController] Cancel failed: $error');
    } catch (error) {
      debugPrint('[ProximitySensorController] Unexpected cancel error: $error');
    }
  }

  Future<bool?> _invokeSetMonitoring(bool enabled) async {
    if (!_hasServicesBinding('ProximitySensorController')) return false;
    try {
      return await _screenChannel.invokeMethod<bool>(
        'setProximityMonitoringEnabled',
        enabled,
      );
    } on MissingPluginException catch (error) {
      debugPrint('[ProximitySensorController] Method unavailable: $error');
      return false;
    } on PlatformException catch (error) {
      debugPrint(
          '[ProximitySensorController] setProximityMonitoringEnabled($enabled) failed: $error');
      return false;
    } catch (error) {
      debugPrint('[ProximitySensorController] Unexpected method error: $error');
      return false;
    }
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _generation++;
    _monitoringEnabled = false;
    final needsNativeDisable = _nativeCleanupNeeded;
    _nativeCleanupNeeded = false;
    unawaited(_cancelEventSubscription());
    if (needsNativeDisable) {
      unawaited(_invokeSetMonitoring(false));
    }
    if (!_controller.isClosed) {
      unawaited(_controller.close());
    }
  }
}
