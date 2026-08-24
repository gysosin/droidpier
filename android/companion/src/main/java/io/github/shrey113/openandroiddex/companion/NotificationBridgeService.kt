package io.github.shrey113.openandroiddex.companion

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.json.JSONObject

class NotificationBridgeService : NotificationListenerService() {
    override fun onNotificationPosted(notification: StatusBarNotification) {
        val extras = notification.notification.extras
        CompanionEventBus.send(
            "notification.posted",
            JSONObject()
                .put("key", notification.key)
                .put("packageName", notification.packageName)
                .put("timestamp", notification.postTime)
                .put("title", extras.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty())
                .put("body", extras.getCharSequence(Notification.EXTRA_TEXT)?.toString().orEmpty()),
        )
    }

    override fun onNotificationRemoved(notification: StatusBarNotification) {
        CompanionEventBus.send(
            "notification.removed",
            JSONObject().put("key", notification.key),
        )
    }
}
