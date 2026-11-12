package com.skyvela.whenly

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createReminderChannel()
    }

    // The server sends pushes to this channel id. High importance makes a
    // reminder appear on screen with sound instead of only in the tray.
    private fun createReminderChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            "reminders",
            "Task reminders",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "New tasks, reminders and overdue alerts from your groups"
        }
        getSystemService(NotificationManager::class.java)
            .createNotificationChannel(channel)
    }
}
