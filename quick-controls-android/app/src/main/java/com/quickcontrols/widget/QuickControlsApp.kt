package com.quickcontrols.widget

import android.app.Application
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.nfc.NfcAdapter
import androidx.core.content.ContextCompat
import com.quickcontrols.widget.data.AccessMonitor
import com.quickcontrols.widget.recording.RecordingRecovery
import com.quickcontrols.widget.widget.refreshWidgets
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

/** Ámbito de vida del proceso, para trabajo que debe sobrevivir a servicios y actividades. */
val processScope = CoroutineScope(SupervisorJob() + Dispatchers.Default)

class QuickControlsApp : Application() {

    private val nfcStateReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            AccessMonitor.refresh(context)
            processScope.launch { refreshWidgets(this@QuickControlsApp) }
        }
    }

    override fun onCreate() {
        super.onCreate()
        AccessMonitor.refresh(this)

        // Emisión protegida del sistema, pero enviada por el UID de NFC (no por system):
        // con RECEIVER_NOT_EXPORTED no llegaría.
        ContextCompat.registerReceiver(
            this,
            nfcStateReceiver,
            IntentFilter(NfcAdapter.ACTION_ADAPTER_STATE_CHANGED),
            ContextCompat.RECEIVER_EXPORTED,
        )

        processScope.launch {
            if (RecordingRecovery.recoverOnce(this@QuickControlsApp)) {
                refreshWidgets(this@QuickControlsApp)
            }
        }
    }
}
