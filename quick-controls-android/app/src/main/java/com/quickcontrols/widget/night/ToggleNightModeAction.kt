package com.quickcontrols.widget.night

import android.content.Context
import android.widget.Toast
import androidx.glance.GlanceId
import androidx.glance.action.ActionParameters
import androidx.glance.appwidget.action.ActionCallback
import com.quickcontrols.widget.R
import com.quickcontrols.widget.data.AccessMonitor
import com.quickcontrols.widget.widget.refreshWidgets
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

class ToggleNightModeAction : ActionCallback {

    override suspend fun onAction(
        context: Context,
        glanceId: GlanceId,
        parameters: ActionParameters,
    ) {
        val message = when (NightModeStateManager(context).toggle()) {
            NightModeStateManager.Result.ENABLED,
            NightModeStateManager.Result.DISABLED -> null
            NightModeStateManager.Result.NEEDS_POLICY_ACCESS -> R.string.toast_dnd_needed
            NightModeStateManager.Result.REJECTED -> R.string.toast_night_failed
        }
        AccessMonitor.refresh(context)
        refreshWidgets(context)
        if (message != null) {
            withContext(Dispatchers.Main) {
                Toast.makeText(context.applicationContext, message, Toast.LENGTH_SHORT).show()
            }
        }
    }
}
