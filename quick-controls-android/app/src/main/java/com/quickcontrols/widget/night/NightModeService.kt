package com.quickcontrols.widget.night

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.IBinder
import android.util.Log
import android.widget.Toast
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import com.quickcontrols.widget.R
import com.quickcontrols.widget.data.AccessMonitor
import com.quickcontrols.widget.processScope
import com.quickcontrols.widget.widget.refreshWidgets
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * Android 17 ignora sin avisar los cambios de timbre y volumen hechos desde segundo plano, salvo
 * que la app tenga un servicio en primer plano. Este vive uno o dos segundos: su notificación se
 * pospone y normalmente no llega a verse.
 */
class NightModeService : Service() {

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            enterForeground()
        } catch (error: SecurityException) {
            Log.e(TAG, "Primer plano denegado; se continúa sin él", error)
        } catch (error: IllegalStateException) {
            Log.e(TAG, "Primer plano denegado; se continúa sin él", error)
        }
        processScope.launch {
            try {
                toggleNightMode(applicationContext)
            } finally {
                stopSelf(startId)
            }
        }
        return START_NOT_STICKY
    }

    private fun enterForeground() {
        getSystemService(NotificationManager::class.java).createNotificationChannel(
            NotificationChannel(
                CHANNEL_ID,
                getString(R.string.night_channel),
                NotificationManager.IMPORTANCE_LOW,
            ),
        )
        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_moon)
            .setContentTitle(getString(R.string.night_working))
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_DEFERRED)
            .build()
        ServiceCompat.startForeground(
            this,
            NOTIFICATION_ID,
            notification,
            ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
        )
    }

    private companion object {
        const val TAG = "QuickNight"
        const val CHANNEL_ID = "night"
        const val NOTIFICATION_ID = 2
    }
}

/** Cambia el modo noche, refresca el widget y avisa solo si algo no salió completo. */
suspend fun toggleNightMode(context: Context) {
    val message = when (NightModeStateManager(context).toggle()) {
        NightModeStateManager.Result.ENABLED,
        NightModeStateManager.Result.DISABLED -> null
        NightModeStateManager.Result.ENABLED_STILL_VIBRATING -> R.string.toast_vibration_needed
        NightModeStateManager.Result.DISABLED_WITHOUT_VIBRATION -> R.string.toast_vibration_not_restored
        NightModeStateManager.Result.NEEDS_POLICY_ACCESS -> R.string.toast_dnd_needed
        NightModeStateManager.Result.REJECTED -> R.string.toast_night_failed
    }
    AccessMonitor.refresh(context)
    refreshWidgets(context)
    if (message != null) {
        withContext(Dispatchers.Main) {
            Toast.makeText(context.applicationContext, message, Toast.LENGTH_LONG).show()
        }
    }
}
