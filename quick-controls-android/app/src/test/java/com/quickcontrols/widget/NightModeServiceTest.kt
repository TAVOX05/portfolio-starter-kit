package com.quickcontrols.widget

import android.app.Application
import android.app.NotificationManager
import android.content.pm.ServiceInfo
import android.os.Looper
import androidx.test.core.app.ApplicationProvider
import com.quickcontrols.widget.data.ControlsStore
import com.quickcontrols.widget.night.NightModeService
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34, 35])
class NightModeServiceTest {

    private val app: Application = ApplicationProvider.getApplicationContext()

    /** Android 17 solo acepta cambios de volumen con un servicio en primer plano. */
    @Test
    fun togglesFromTheForegroundAndStops() {
        val store = ControlsStore(app)
        runBlocking { store.endNight() }
        shadowOf(app.getSystemService(NotificationManager::class.java))
            .setNotificationPolicyAccessGranted(true)

        val service = Robolectric.buildService(NightModeService::class.java)
            .create().startCommand(0, 1).get()
        assertEquals(ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE, service.foregroundServiceType)

        val deadline = System.currentTimeMillis() + 5_000
        while (!shadowOf(service).isStoppedBySelf && System.currentTimeMillis() < deadline) {
            shadowOf(Looper.getMainLooper()).idle()
            Thread.sleep(10)
        }
        assertTrue(shadowOf(service).isStoppedBySelf)
        assertTrue(runBlocking { store.isNightActive.first() })
        runBlocking { store.endNight() }
    }
}
