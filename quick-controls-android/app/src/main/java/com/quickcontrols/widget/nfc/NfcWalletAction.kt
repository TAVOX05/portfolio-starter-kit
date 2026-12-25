package com.quickcontrols.widget.nfc

import android.content.Context
import android.nfc.NfcAdapter
import android.os.Build
import android.provider.Settings
import android.util.Log
import com.quickcontrols.widget.data.AccessMonitor
import kotlinx.coroutines.delay
import kotlinx.coroutines.withTimeoutOrNull

/** Decide qué debe abrirse al pulsar el mosaico de Tarjeta y NFC. */
class NfcWalletAction(context: Context) {

    enum class Destination { WALLET, NFC_SETTINGS, UNSUPPORTED }

    private val appContext = context.applicationContext

    suspend fun resolve(): Destination {
        val adapter = NfcAdapter.getDefaultAdapter(appContext) ?: return Destination.UNSUPPORTED
        return when {
            adapter.isEnabled -> Destination.WALLET
            !AccessMonitor.refresh(appContext).secureSettings -> Destination.NFC_SETTINGS
            requestEnable(adapter) && adapter.awaitEnabled() -> Destination.WALLET
            else -> Destination.NFC_SETTINGS
        }
    }

    /**
     * Sin reflexión. NfcAdapter.enable() es API pública desde Android 16 y exige
     * WRITE_SECURE_SETTINGS. Antes no hay ninguna, así que solo queda un intento de mejor esfuerzo.
     * En ambos casos [awaitEnabled] comprueba el resultado real.
     */
    private fun requestEnable(adapter: NfcAdapter): Boolean = try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA) {
            adapter.enable()
        } else {
            Settings.Global.putInt(appContext.contentResolver, NFC_ON_SETTING, 1)
        }
    } catch (error: SecurityException) {
        Log.w(TAG, "El sistema no permite encender el NFC", error)
        false
    } catch (error: IllegalArgumentException) {
        Log.w(TAG, "El sistema no permite encender el NFC", error)
        false
    }

    private suspend fun NfcAdapter.awaitEnabled(): Boolean =
        withTimeoutOrNull(enableTimeoutMs) {
            while (!isEnabled) delay(POLL_INTERVAL_MS)
            true
        } ?: false

    private companion object {
        const val TAG = "QuickNfc"
        const val NFC_ON_SETTING = "nfc_on"

        // Con la API real la radio tarda en arrancar; sin ella no tiene sentido hacer esperar.
        val enableTimeoutMs =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA) 3_000L else 1_200L
        const val POLL_INTERVAL_MS = 80L
    }
}
