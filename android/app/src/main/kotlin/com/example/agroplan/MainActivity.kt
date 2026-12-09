package com.example.agroplan

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createFcmNotificationChannel()
    }

    /// Membuat channel notifikasi prioritas tinggi untuk push notification FCM pada Android 8+.
    private fun createFcmNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channelId = "agroplan_fcm_channel"
            val channelName = "Pengingat AgroPlan"
            val channelDescription =
                "Notifikasi pengingat rencana tanam, laporan kondisi lahan, dan jadwal perawatan AgroPlan"
            val channel = NotificationChannel(
                channelId,
                channelName,
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = channelDescription
                enableVibration(true)
            }
            val manager = getSystemService(NotificationManager::class.java)
            manager?.createNotificationChannel(channel)
        }
    }
}
