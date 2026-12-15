package com.ghostbuster.app

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity(), SensorEventListener {
    private var sensorManager: SensorManager? = null
    private var proximitySensor: Sensor? = null
    private var audioManager: AudioManager? = null
    private var vibrator: Vibrator? = null
    private var proximityEventSink: EventChannel.EventSink? = null
    private var proximityMonitoringDesired = false
    private var isProximityListenerRegistered = false
    private var isNear = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        proximitySensor = sensorManager?.getDefaultSensor(Sensor.TYPE_PROXIMITY)
        audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        vibrator = resolveVibrator()

        // Keeps the display on while a simulation runs, so screen sleep does not
        // pause the app and cancel the foreground countdown. Cleared otherwise.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ghostbuster/screen")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setKeepScreenOn" -> {
                        if (call.arguments == true) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }
                        result.success(null)
                    }
                    "setProximityMonitoringEnabled" -> {
                        val enabled = call.arguments == true
                        result.success(setProximityMonitoringEnabled(enabled))
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "ghostbuster/proximity")
            .setStreamHandler(
                object : EventChannel.StreamHandler {
                    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                        proximityEventSink = events
                        if (isProximityListenerRegistered) {
                            events?.success(isNear)
                        }
                    }

                    override fun onCancel(arguments: Any?) {
                        proximityEventSink = null
                        setProximityMonitoringEnabled(false)
                    }
                }
            )

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ghostbuster/audio")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setCallAudioRoute" -> {
                        val route = call.arguments as? String
                        if (route == null) {
                            result.error("INVALID_ARGUMENT", "Expected string audio route", null)
                        } else if (applyCallAudioRoute(route)) {
                            result.success(null)
                        } else {
                            result.error("INVALID_ARGUMENT", "Unknown audio route: $route", null)
                        }
                    }
                    "startRingVibration" -> {
                        result.success(startRingVibration())
                    }
                    "stopRingVibration" -> {
                        stopRingVibration()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun resolveVibrator(): Vibrator? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val vibratorManager =
                getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
            vibratorManager?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }

    private fun applyCallAudioRoute(route: String): Boolean {
        val manager = audioManager
        return when (route) {
            "earpiece" -> {
                if (manager != null) {
                    manager.mode = AudioManager.MODE_IN_COMMUNICATION
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        val earpiece = manager.availableCommunicationDevices.firstOrNull {
                            it.type == AudioDeviceInfo.TYPE_BUILTIN_EARPIECE
                        }
                        if (earpiece != null) {
                            manager.setCommunicationDevice(earpiece)
                        } else {
                            manager.clearCommunicationDevice()
                        }
                    } else {
                        @Suppress("DEPRECATION")
                        manager.isSpeakerphoneOn = false
                    }
                }
                true
            }
            "speaker" -> {
                if (manager != null) {
                    manager.mode = AudioManager.MODE_IN_COMMUNICATION
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        val speaker = manager.availableCommunicationDevices.firstOrNull {
                            it.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER
                        }
                        if (speaker != null) {
                            manager.setCommunicationDevice(speaker)
                        }
                    } else {
                        @Suppress("DEPRECATION")
                        manager.isSpeakerphoneOn = true
                    }
                }
                true
            }
            "normal" -> {
                if (manager != null) {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        manager.clearCommunicationDevice()
                    } else {
                        @Suppress("DEPRECATION")
                        manager.isSpeakerphoneOn = false
                    }
                    manager.mode = AudioManager.MODE_NORMAL
                }
                true
            }
            else -> false
        }
    }

    private fun startRingVibration(): Boolean {
        val vib = vibrator ?: return false
        if (!vib.hasVibrator()) return false

        // Uses USAGE_MEDIA rather than USAGE_RINGTONE (and avoids checking
        // ringerMode == RINGER_MODE_SILENT, which Android reports whenever
        // Do Not Disturb / Zen Mode is active) so an explicitly armed simulated
        // call still vibrates reliably during meetings or DND.
        val pattern = longArrayOf(0L, 500L, 700L)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val effect = VibrationEffect.createWaveform(pattern, 0)
            val attrs = VibrationAttributes.Builder()
                .setUsage(VibrationAttributes.USAGE_MEDIA)
                .build()
            vib.vibrate(effect, attrs)
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val effect = VibrationEffect.createWaveform(pattern, 0)
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            @Suppress("DEPRECATION")
            vib.vibrate(effect, attrs)
        } else {
            @Suppress("DEPRECATION")
            vib.vibrate(pattern, 0)
        }
        return true
    }

    private fun stopRingVibration() {
        vibrator?.cancel()
    }

    private fun setProximityMonitoringEnabled(enabled: Boolean): Boolean {
        if (!enabled) {
            proximityMonitoringDesired = false
            pauseProximityMonitoring(emitFalseIfNear = true)
            return proximitySensor != null && sensorManager != null
        }
        proximityMonitoringDesired = true
        return registerProximityListenerIfAvailable()
    }

    private fun registerProximityListenerIfAvailable(): Boolean {
        val sensor = proximitySensor
        val manager = sensorManager
        if (sensor == null || manager == null) {
            proximityMonitoringDesired = false
            pauseProximityMonitoring(emitFalseIfNear = true)
            return false
        }

        if (!isProximityListenerRegistered) {
            val registered = manager.registerListener(
                this,
                sensor,
                SensorManager.SENSOR_DELAY_NORMAL
            )
            isProximityListenerRegistered = registered
            if (!registered) {
                proximityMonitoringDesired = false
                return false
            }
        }
        return true
    }

    private fun pauseProximityMonitoring(emitFalseIfNear: Boolean) {
        if (isProximityListenerRegistered) {
            sensorManager?.unregisterListener(this)
            isProximityListenerRegistered = false
        }
        restoreScreenBrightness()
        if (isNear) {
            isNear = false
            if (emitFalseIfNear) {
                proximityEventSink?.success(false)
            }
        }
    }

    override fun onSensorChanged(event: SensorEvent?) {
        if (event == null || event.sensor.type != Sensor.TYPE_PROXIMITY) return
        if (event.values.isEmpty()) return

        val threshold = minOf(event.sensor.maximumRange, 5.0f)
        val near = event.values[0] < threshold

        runOnUiThread {
            if (!proximityMonitoringDesired || !isProximityListenerRegistered) return@runOnUiThread
            if (near != isNear) {
                isNear = near
                if (near) {
                    dimScreenBrightness()
                } else {
                    restoreScreenBrightness()
                }
                proximityEventSink?.success(near)
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {
        // No-op: binary near/far state is derived from distance threshold in onSensorChanged.
    }

    override fun onResume() {
        super.onResume()
        if (proximityMonitoringDesired) {
            registerProximityListenerIfAvailable()
        }
    }

    override fun onPause() {
        stopRingVibration()
        pauseProximityMonitoring(emitFalseIfNear = true)
        super.onPause()
    }

    override fun onStop() {
        stopRingVibration()
        super.onStop()
    }

    override fun onDestroy() {
        stopRingVibration()
        applyCallAudioRoute("normal")
        proximityEventSink = null
        proximityMonitoringDesired = false
        pauseProximityMonitoring(emitFalseIfNear = false)
        super.onDestroy()
    }

    private fun dimScreenBrightness() {
        val attrs = window.attributes
        if (attrs.screenBrightness != 0.01f) {
            attrs.screenBrightness = 0.01f
            window.attributes = attrs
        }
    }

    private fun restoreScreenBrightness() {
        val attrs = window.attributes
        if (attrs.screenBrightness != WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE) {
            attrs.screenBrightness = WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
            window.attributes = attrs
        }
    }
}
