package com.quickcontrols.widget.recording

import android.content.Context
import android.util.Log
import android.widget.Toast
import androidx.annotation.StringRes
import androidx.core.content.ContextCompat
import androidx.glance.GlanceId
import androidx.glance.action.ActionParameters
import androidx.glance.appwidget.action.ActionCallback
import com.quickcontrols.widget.R
import com.quickcontrols.widget.data.AccessMonitor
import com.quickcontrols.widget.widget.refreshWidgets
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** Primer toque: graba. Segundo toque: detiene y guarda. No abre ninguna pantalla. */
class ToggleRecordingAction : ActionCallback {

    override suspend fun onAction(
        context: Context,
        glanceId: GlanceId,
        parameters: ActionParameters,
    ) {
        // Sin este permiso, startForeground() con tipo "microphone" lanza SecurityException.
        if (!AccessMonitor.refresh(context).microphone) {
            context.toast(R.string.toast_microphone_needed)
            refreshWidgets(context)
            return
        }
        try {
            ContextCompat.startForegroundService(
                context,
                RecordingForegroundService.toggleIntent(context),
            )
        } catch (error: IllegalStateException) {
            // ForegroundServiceStartNotAllowedException hereda de IllegalStateException.
            Log.e("QuickRecording", "Inicio en segundo plano rechazado", error)
            context.toast(R.string.toast_recording_failed)
        }
    }

    private suspend fun Context.toast(@StringRes message: Int) = withContext(Dispatchers.Main) {
        Toast.makeText(applicationContext, message, Toast.LENGTH_SHORT).show()
    }
}
