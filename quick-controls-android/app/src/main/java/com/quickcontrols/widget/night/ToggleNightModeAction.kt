package com.quickcontrols.widget.night

import android.content.Context
import android.content.Intent
import android.util.Log
import androidx.core.content.ContextCompat
import androidx.glance.GlanceId
import androidx.glance.action.ActionParameters
import androidx.glance.appwidget.action.ActionCallback

class ToggleNightModeAction : ActionCallback {

    override suspend fun onAction(
        context: Context,
        glanceId: GlanceId,
        parameters: ActionParameters,
    ) {
        try {
            ContextCompat.startForegroundService(context, Intent(context, NightModeService::class.java))
        } catch (error: IllegalStateException) {
            Log.e("QuickNight", "Servicio rechazado; se aplica directamente", error)
            toggleNightMode(context)
        }
    }
}
