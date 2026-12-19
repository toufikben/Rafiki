package com.animai.rafiq

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.BatteryManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

/**
 * What the phone feels, for the pet to react to: motion (for shakes and
 * tilts), ambient light, the battery and charger, and headphones.
 *
 * Runs only while the Flutter side listens (the home screen is visible), at
 * a modest rate, and sends small maps over one event channel.
 */
class WorldSense(
    private val context: Context,
    private val events: EventChannel.EventSink,
) : SensorEventListener {
    private val main = Handler(Looper.getMainLooper())
    private val sensors = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private var lastAccel = 0L
    private var lastLight = 0L
    private var running = false

    /// Music starting or stopping is not broadcast, so it is checked now and then.
    private val poll = object : Runnable {
        override fun run() {
            if (!running) return
            reportHeadphones()
            main.postDelayed(this, 5000)
        }
    }

    private val battery = object : BroadcastReceiver() {
        override fun onReceive(c: Context?, intent: Intent?) {
            if (intent == null) return
            val level = intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
            val scale = intent.getIntExtra(BatteryManager.EXTRA_SCALE, 100)
            val status = intent.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
            val charging = status == BatteryManager.BATTERY_STATUS_CHARGING ||
                status == BatteryManager.BATTERY_STATUS_FULL
            send(mapOf(
                "type" to "battery",
                "level" to if (level >= 0 && scale > 0) level * 100 / scale else -1,
                "charging" to charging,
            ))
        }
    }

    private val devices = object : AudioDeviceCallback() {
        override fun onAudioDevicesAdded(added: Array<out AudioDeviceInfo>?) = reportHeadphones()
        override fun onAudioDevicesRemoved(removed: Array<out AudioDeviceInfo>?) = reportHeadphones()
    }

    fun start() {
        sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)?.let {
            sensors.registerListener(this, it, SensorManager.SENSOR_DELAY_UI)
        }
        sensors.getDefaultSensor(Sensor.TYPE_LIGHT)?.let {
            sensors.registerListener(this, it, SensorManager.SENSOR_DELAY_NORMAL)
        }
        val sticky = if (Build.VERSION.SDK_INT >= 33) {
            context.registerReceiver(battery, IntentFilter(Intent.ACTION_BATTERY_CHANGED), Context.RECEIVER_NOT_EXPORTED)
        } else {
            context.registerReceiver(battery, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        }
        sticky?.let { battery.onReceive(context, it) }
        // A phone with the battery broadcast already consumed (rare, but seen
        // after a process restart) left the pet without a battery reading for
        // the whole session. Ask the manager directly as a fallback.
        if (sticky == null) {
            val bm = context.getSystemService(Context.BATTERY_SERVICE) as BatteryManager
            val level = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
            val status = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_STATUS)
            send(mapOf(
                "type" to "battery",
                "level" to level,
                "charging" to (status == BatteryManager.BATTERY_STATUS_CHARGING ||
                    status == BatteryManager.BATTERY_STATUS_FULL),
            ))
        }
        audio.registerAudioDeviceCallback(devices, main)
        running = true
        poll.run()
    }

    fun stop() {
        running = false
        main.removeCallbacks(poll)
        sensors.unregisterListener(this)
        try {
            context.unregisterReceiver(battery)
        } catch (_: IllegalArgumentException) {
        }
        audio.unregisterAudioDeviceCallback(devices)
    }

    private fun reportHeadphones() {
        val outputs = audio.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        val on = outputs.any {
            it.type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES ||
                it.type == AudioDeviceInfo.TYPE_WIRED_HEADSET ||
                it.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
                (Build.VERSION.SDK_INT >= 26 && it.type == AudioDeviceInfo.TYPE_USB_HEADSET) ||
                (Build.VERSION.SDK_INT >= 31 && it.type == AudioDeviceInfo.TYPE_BLE_HEADSET)
        }
        send(mapOf("type" to "headphones", "on" to on, "music" to audio.isMusicActive))
    }

    override fun onSensorChanged(event: SensorEvent) {
        val now = System.currentTimeMillis()
        when (event.sensor.type) {
            Sensor.TYPE_ACCELEROMETER -> {
                if (now - lastAccel < 50) return // about 20 Hz is plenty
                lastAccel = now
                send(mapOf(
                    "type" to "accel",
                    "x" to event.values[0].toDouble(),
                    "y" to event.values[1].toDouble(),
                    "z" to event.values[2].toDouble(),
                ))
            }
            Sensor.TYPE_LIGHT -> {
                if (now - lastLight < 1000) return
                lastLight = now
                send(mapOf("type" to "light", "lux" to event.values[0].toDouble()))
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    private fun send(map: Map<String, Any>) {
        main.post {
            try {
                events.success(map)
            } catch (_: Exception) {
            }
        }
    }
}
