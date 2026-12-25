package com.quickcontrols.widget.nfc

import android.content.ActivityNotFoundException
import android.content.Intent
import android.os.Bundle
import android.provider.Settings
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.annotation.StringRes
import androidx.core.net.toUri
import androidx.lifecycle.lifecycleScope
import com.quickcontrols.widget.R
import kotlinx.coroutines.launch

/**
 * Trampolín sin interfaz. El toque del widget abre una actividad mediante un PendingIntent
 * directo, así que Android no lo trata como un lanzamiento desde segundo plano.
 */
class NfcWalletActivity : ComponentActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        lifecycleScope.launch {
            when (NfcWalletAction(this@NfcWalletActivity).resolve()) {
                NfcWalletAction.Destination.WALLET -> openWallet()
                NfcWalletAction.Destination.NFC_SETTINGS -> open(Intent(Settings.ACTION_NFC_SETTINGS))
                NfcWalletAction.Destination.UNSUPPORTED -> toast(R.string.toast_nfc_missing)
            }
            finish()
        }
    }

    private fun openWallet() {
        val wallet = packageManager.getLaunchIntentForPackage(WALLET_PACKAGE)
        if (wallet != null && open(wallet)) return
        toast(R.string.toast_wallet_missing)
        open(Intent(Intent.ACTION_VIEW, "market://details?id=$WALLET_PACKAGE".toUri()))
    }

    private fun open(intent: Intent): Boolean = try {
        startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        true
    } catch (_: ActivityNotFoundException) {
        false
    }

    private fun toast(@StringRes message: Int) {
        Toast.makeText(applicationContext, message, Toast.LENGTH_SHORT).show()
    }

    private companion object {
        const val WALLET_PACKAGE = "com.google.android.apps.walletnfcrel"
    }
}
