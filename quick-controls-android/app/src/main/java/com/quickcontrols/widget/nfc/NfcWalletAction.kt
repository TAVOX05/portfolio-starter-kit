package com.quickcontrols.widget.nfc

import android.content.Context
import android.nfc.NfcAdapter
import android.provider.Settings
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
            requestEnable() && adapter.awaitEnabled() -> Destination.WALLET
            else -> Destination.NFC_SETTINGS
        }
    }

    /**
     * Mejor esfuerzo sin reflexión. En Android 12 a 15 no existe una API pública que encienda
     * la radio, así que nunca se confía en esta escritura: [awaitEnabled] comprueba el resultado.
     */
    private fun requestEnable(): Boolean = try {
        Settings.Global.putInt(appContext.contentResolver, NFC_ON_SETTING, 1)
    } catch (_: SecurityException) {
        false
    } catch (_: IllegalArgumentException) {
        false
    }

    private suspend fun NfcAdapter.awaitEnabled(): Boolean =
        withTimeoutOrNull(ENABLE_TIMEOUT_MS) {
            while (!isEnabled) delay(POLL_INTERVAL_MS)
            true
        } ?: false

    private companion object {
        const val NFC_ON_SETTING = "nfc_on"
        const val ENABLE_TIMEOUT_MS = 1_200L
        const val POLL_INTERVAL_MS = 80L
    }
}
