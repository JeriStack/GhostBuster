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
    private var isProximityMonitoringEnabled = false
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
                    }

                    override fun onCancel(arguments: Any?) {
                        proximityEventSink = null
                        setProximityMonitoringEnabled(false)
                    }
                }
            )
    }

    private fun setProximityMonitoringEnabled(enabled: Boolean): Boolean {
        val sensor = proximitySensor ?: run {
            isProximityMonitoringEnabled = false
            isNear = false
            restoreScreenBrightness()
            return false
        }
        val manager = sensorManager ?: run {
            isProximityMonitoringEnabled = false
            isNear = false
            restoreScreenBrightness()
            return false
        }

        if (enabled) {
            if (!isProximityMonitoringEnabled) {
                val registered = manager.registerListener(
                    this,
                    sensor,
                    SensorManager.SENSOR_DELAY_NORMAL
                )
                isProximityMonitoringEnabled = registered
                if (!registered) {
                    return false
                }
            }
            return true
        }

        if (isProximityMonitoringEnabled) {
            manager.unregisterListener(this)
            isProximityMonitoringEnabled = false
        }
        restoreScreenBrightness()
        if (isNear) {
            isNear = false
            proximityEventSink?.success(false)
        }
        return true
    }

    override fun onSensorChanged(event: SensorEvent?) {
        if (event == null || event.sensor.type != Sensor.TYPE_PROXIMITY) return
        if (event.values.isEmpty()) return

        val threshold = minOf(event.sensor.maximumRange, 5.0f)
        val near = event.values[0] < threshold

        runOnUiThread {
            if (!isProximityMonitoringEnabled) return@runOnUiThread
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

    override fun onPause() {
        setProximityMonitoringEnabled(false)
        restoreScreenBrightness()
        super.onPause()
    }

    override fun onDestroy() {
        proximityEventSink = null
        setProximityMonitoringEnabled(false)
        restoreScreenBrightness()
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
