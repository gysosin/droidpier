package io.github.shrey113.openandroiddex.companion

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioManager
import android.net.wifi.WifiManager
import android.os.BatteryManager
import android.os.Build
import android.os.IBinder
import android.provider.Settings
import org.json.JSONObject

class CompanionService : Service() {
    private var socket: CompanionSocket? = null
    private var receiverRegistered = false

    private val batteryReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            sendBattery(intent)
        }
    }

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        startForeground(NOTIFICATION_ID, foregroundNotification())
        registerReceiver(batteryReceiver, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        receiverRegistered = true
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val token = intent?.getStringExtra(EXTRA_SESSION_TOKEN)
        if (token == null || !TOKEN_PATTERN.matches(token)) {
            stopSelf()
            return START_NOT_STICKY
        }
        socket?.close()
        socket = CompanionSocket(token, ::sendSnapshot).also { it.connect() }
        return START_STICKY
    }

    override fun onDestroy() {
        socket?.close()
        socket = null
        if (receiverRegistered) unregisterReceiver(batteryReceiver)
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun sendSnapshot() {
        sendBattery(registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED)))
        sendDeviceState()
        val enabledListeners = Settings.Secure.getString(
            contentResolver,
            "enabled_notification_listeners",
        ).orEmpty()
        CompanionEventBus.send(
            "permissions.update",
            JSONObject().put(
                "notifications",
                enabledListeners.contains(packageName),
            ),
        )
        NotificationCommandBridge.publishActive()
    }

    private fun sendDeviceState() {
        val audio = getSystemService(AudioManager::class.java)
        val volumes = JSONObject()
        listOf(
            "voiceCall" to AudioManager.STREAM_VOICE_CALL,
            "system" to AudioManager.STREAM_SYSTEM,
            "ring" to AudioManager.STREAM_RING,
            "music" to AudioManager.STREAM_MUSIC,
            "alarm" to AudioManager.STREAM_ALARM,
            "notification" to AudioManager.STREAM_NOTIFICATION,
        ).forEach { (name, stream) ->
            volumes.put(
                name,
                JSONObject()
                    .put("current", audio.getStreamVolume(stream))
                    .put("maximum", audio.getStreamMaxVolume(stream)),
            )
        }
        CompanionEventBus.send(
            "device.update",
            JSONObject()
                .put(
                    "wifiEnabled",
                    getSystemService(WifiManager::class.java).isWifiEnabled,
                )
                .put(
                    "bluetoothEnabled",
                    Settings.Global.getInt(contentResolver, "bluetooth_on", 0) == 1,
                )
                .put(
                    "rotationLocked",
                    Settings.System.getInt(
                        contentResolver,
                        Settings.System.ACCELEROMETER_ROTATION,
                        1,
                    ) == 0,
                )
                .put(
                    "airplaneMode",
                    Settings.Global.getInt(
                        contentResolver,
                        Settings.Global.AIRPLANE_MODE_ON,
                        0,
                    ) == 1,
                )
                .put(
                    "mobileDataEnabled",
                    Settings.Global.getInt(contentResolver, "mobile_data", 0) == 1,
                )
                .put(
                    "locationEnabled",
                    Settings.Secure.getInt(
                        contentResolver,
                        Settings.Secure.LOCATION_MODE,
                        0,
                    ) != 0,
                )
                .put("volume", volumes),
        )
    }

    private fun sendBattery(intent: Intent?) {
        if (intent == null) return
        val level = intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
        val scale = intent.getIntExtra(BatteryManager.EXTRA_SCALE, 100)
        val status = intent.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
        val percentage = if (level >= 0 && scale > 0) level * 100 / scale else -1
        CompanionEventBus.send(
            "battery.update",
            JSONObject()
                .put("percentage", percentage)
                .put(
                    "charging",
                    status == BatteryManager.BATTERY_STATUS_CHARGING ||
                        status == BatteryManager.BATTERY_STATUS_FULL,
                ),
        )
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Desktop connection",
                NotificationManager.IMPORTANCE_LOW,
            )
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }

    private fun foregroundNotification(): Notification = Notification.Builder(this, CHANNEL_ID)
        .setContentTitle("Open Android DEX")
        .setContentText("Desktop connection is active")
        .setSmallIcon(android.R.drawable.stat_notify_sync)
        .setOngoing(true)
        .build()

    companion object {
        const val EXTRA_SESSION_TOKEN = "session_token"
        private const val CHANNEL_ID = "open_dex_connection"
        private const val NOTIFICATION_ID = 3699
        private val TOKEN_PATTERN = Regex("^[A-Za-z0-9_-]{32,128}$")
    }
}
