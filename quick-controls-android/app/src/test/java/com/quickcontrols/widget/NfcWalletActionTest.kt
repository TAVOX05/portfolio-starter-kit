package com.quickcontrols.widget

import android.Manifest
import android.app.Application
import android.content.pm.PackageManager
import android.nfc.NfcAdapter
import android.provider.Settings
import androidx.test.core.app.ApplicationProvider
import com.quickcontrols.widget.nfc.NfcWalletAction
import com.quickcontrols.widget.nfc.NfcWalletAction.Destination
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34, 35], application = Application::class)
class NfcWalletActionTest {

    private val app: Application = ApplicationProvider.getApplicationContext()
    private val action = NfcWalletAction(app)

    @Before
    fun declareNfcHardware() {
        shadowOf(app.packageManager).setSystemFeature(PackageManager.FEATURE_NFC, true)
    }

    private fun setNfc(enabled: Boolean) {
        shadowOf(NfcAdapter.getDefaultAdapter(app)).setEnabled(enabled)
    }

    @Test
    fun enabledNfcOpensWallet() = runBlocking {
        setNfc(true)
        assertEquals(Destination.WALLET, action.resolve())
    }

    @Test
    fun disabledNfcWithoutAdbPermissionOpensSettings() = runBlocking {
        setNfc(false)
        assertEquals(Destination.NFC_SETTINGS, action.resolve())
    }

    @Test
    fun ignoredSecureWriteFallsBackToSettings() = runBlocking {
        shadowOf(app).grantPermissions(Manifest.permission.WRITE_SECURE_SETTINGS)
        setNfc(false)
        assertEquals(Destination.NFC_SETTINGS, action.resolve())
        assertEquals(1, Settings.Global.getInt(app.contentResolver, "nfc_on", 0))
    }
}
