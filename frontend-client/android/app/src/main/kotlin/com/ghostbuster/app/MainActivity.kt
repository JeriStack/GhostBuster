package com.ghostbuster.app

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity(), SensorEventListener {
    private var sensorManager: SensorManager? = null
    private var proximitySensor: Sensor? = null
    private var proximityEventSink: EventChannel.EventSink? = null
    private var proximityMonitoringDesired = false
    private var isProximityListenerRegistered = false
    private var isNear = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        proximitySensor = sensorManager?.getDefaultSensor(Sensor.TYPE_PROXIMITY)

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
        pauseProximityMonitoring(emitFalseIfNear = true)
        super.onPause()
    }

    override fun onDestroy() {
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
