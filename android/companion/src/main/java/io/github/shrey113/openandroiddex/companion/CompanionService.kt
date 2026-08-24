package io.github.shrey113.openandroiddex.companion

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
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
