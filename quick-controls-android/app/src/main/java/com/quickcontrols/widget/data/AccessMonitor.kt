package com.quickcontrols.widget.data

import android.Manifest
import android.app.NotificationManager
import android.content.Context
import android.content.pm.PackageManager
import android.nfc.NfcAdapter
import android.os.Build
import android.provider.Settings
import androidx.core.content.ContextCompat
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

data class AccessState(
    val microphone: Boolean = false,
    val notifications: Boolean = false,
    val doNotDisturb: Boolean = false,
    val systemSettings: Boolean = false,
    val secureSettings: Boolean = false,
    val nfcEnabled: Boolean = false,
)

/** Fotografía observable de los permisos y del estado del NFC. */
object AccessMonitor {

    private val mutableState = MutableStateFlow(AccessState())
    val state: StateFlow<AccessState> = mutableState.asStateFlow()

    fun refresh(context: Context): AccessState {
        val current = AccessState(
            microphone = context.isGranted(Manifest.permission.RECORD_AUDIO),
            notifications = Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
                context.isGranted(Manifest.permission.POST_NOTIFICATIONS),
            doNotDisturb = context.getSystemService(NotificationManager::class.java)
                .isNotificationPolicyAccessGranted,
            systemSettings = Settings.System.canWrite(context),
            secureSettings = context.isGranted(Manifest.permission.WRITE_SECURE_SETTINGS),
            nfcEnabled = NfcAdapter.getDefaultAdapter(context)?.isEnabled == true,
        )
        mutableState.value = current
        return current
    }

    private fun Context.isGranted(permission: String): Boolean =
        ContextCompat.checkSelfPermission(this, permission) == PackageManager.PERMISSION_GRANTED
}
