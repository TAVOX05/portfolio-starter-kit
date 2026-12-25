package com.quickcontrols.widget

import android.app.AppOpsManager
import android.app.NotificationManager
import android.app.NotificationManager.INTERRUPTION_FILTER_ALL
import android.app.NotificationManager.INTERRUPTION_FILTER_NONE
import android.app.NotificationManager.INTERRUPTION_FILTER_PRIORITY
import android.content.Context
import android.media.AudioManager
import android.os.Build
import android.os.Process
import android.provider.Settings
import androidx.test.core.app.ApplicationProvider
import com.quickcontrols.widget.data.ControlsStore
import com.quickcontrols.widget.night.NightModeStateManager
import com.quickcontrols.widget.night.NightModeStateManager.Result
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [31, 34, 35])
class NightModeStateManagerTest {

    private val context: Context = ApplicationProvider.getApplicationContext()
    private val audio = context.getSystemService(AudioManager::class.java)
    private val notifications = context.getSystemService(NotificationManager::class.java)
    private val store = ControlsStore(context)
    private val manager = NightModeStateManager(context)

    private fun allowSystemSettings(allowed: Boolean) {
        shadowOf(context.getSystemService(AppOpsManager::class.java)).setMode(
            AppOpsManager.OPSTR_WRITE_SETTINGS,
            Process.myUid(),
            context.packageName,
            if (allowed) AppOpsManager.MODE_ALLOWED else AppOpsManager.MODE_ERRORED,
        )
    }

    private fun setting(key: String) = Settings.System.getInt(context.contentResolver, key, 1)

    @Before
    fun setUp() = runBlocking {
        allowSystemSettings(true)
        shadowOf(notifications).setNotificationPolicyAccessGranted(true)
        notifications.setInterruptionFilter(INTERRUPTION_FILTER_ALL)
        store.endNight()
    }

    /** Ejemplo de la especificación: vibración, multimedia al 60 % y No molestar apagado. */
    @Test
    fun restoresVibrateAndMediaVolume() = runBlocking {
        val sixtyPercent = audio.getStreamMaxVolume(AudioManager.STREAM_MUSIC) * 60 / 100
        audio.ringerMode = AudioManager.RINGER_MODE_VIBRATE
        audio.setStreamVolume(AudioManager.STREAM_MUSIC, sixtyPercent, 0)

        assertEquals(Result.ENABLED, manager.toggle())
        assertEquals(INTERRUPTION_FILTER_NONE, notifications.currentInterruptionFilter)
        val snapshot = store.activeNightSnapshot()!!
        assertEquals(AudioManager.RINGER_MODE_VIBRATE, snapshot.ringerMode)
        assertEquals(sixtyPercent, snapshot.mediaVolume)
        assertEquals(INTERRUPTION_FILTER_ALL, snapshot.interruptionFilter)
        assertTrue(store.isNightActive.first())

        audio.ringerMode = AudioManager.RINGER_MODE_SILENT
        audio.setStreamVolume(AudioManager.STREAM_MUSIC, 0, 0)

        assertEquals(Result.DISABLED, manager.toggle())
        assertEquals(INTERRUPTION_FILTER_ALL, notifications.currentInterruptionFilter)
        assertEquals(AudioManager.RINGER_MODE_VIBRATE, audio.ringerMode)
        assertEquals(sixtyPercent, audio.getStreamVolume(AudioManager.STREAM_MUSIC))
        assertFalse(store.isNightActive.first())
    }

    @Test
    fun restoresRingAndNotificationVolumesInNormalMode() = runBlocking {
        audio.ringerMode = AudioManager.RINGER_MODE_NORMAL
        audio.setStreamVolume(AudioManager.STREAM_RING, 5, 0)
        audio.setStreamVolume(AudioManager.STREAM_NOTIFICATION, 3, 0)

        manager.toggle()
        audio.setStreamVolume(AudioManager.STREAM_RING, 1, 0)
        audio.setStreamVolume(AudioManager.STREAM_NOTIFICATION, 1, 0)
        manager.toggle()

        assertEquals(5, audio.getStreamVolume(AudioManager.STREAM_RING))
        assertEquals(3, audio.getStreamVolume(AudioManager.STREAM_NOTIFICATION))
    }

    /** En Android 15 basta con retirar la regla propia; antes hay que reponer el filtro. */
    @Test
    fun previousDoNotDisturbIsHandledPerVersion() = runBlocking {
        notifications.setInterruptionFilter(INTERRUPTION_FILTER_PRIORITY)

        manager.toggle()
        assertEquals(INTERRUPTION_FILTER_PRIORITY, store.activeNightSnapshot()!!.interruptionFilter)
        manager.toggle()

        val expected = if (Build.VERSION.SDK_INT >= 35) {
            INTERRUPTION_FILTER_ALL
        } else {
            INTERRUPTION_FILTER_PRIORITY
        }
        assertEquals(expected, notifications.currentInterruptionFilter)
    }

    @Test
    fun simultaneousTapsNeverOverwriteTheSnapshot() = runBlocking {
        audio.ringerMode = AudioManager.RINGER_MODE_VIBRATE

        val results = List(3) {
            async(Dispatchers.Default) { NightModeStateManager(context).toggle() }
        }.awaitAll()

        assertEquals(2, results.count { it == Result.ENABLED })
        assertEquals(1, results.count { it == Result.DISABLED })
        val snapshot = store.activeNightSnapshot()!!
        assertEquals(AudioManager.RINGER_MODE_VIBRATE, snapshot.ringerMode)
        assertEquals(INTERRUPTION_FILTER_ALL, snapshot.interruptionFilter)
    }

    @Test
    fun vibrationIsMutedAndRestoredExactly() = runBlocking {
        Settings.System.putInt(context.contentResolver, "vibrate_on", 1)
        Settings.System.putInt(context.contentResolver, "haptic_feedback_enabled", 0)

        assertEquals(Result.ENABLED, manager.toggle())
        assertEquals(0, setting("vibrate_on"))
        assertEquals(0, setting("haptic_feedback_enabled"))

        assertEquals(Result.DISABLED, manager.toggle())
        assertEquals(1, setting("vibrate_on"))
        assertEquals(0, setting("haptic_feedback_enabled"))
    }

    @Test
    fun withoutSystemSettingsVibrationIsLeftAlone() = runBlocking {
        allowSystemSettings(false)

        assertEquals(Result.ENABLED_STILL_VIBRATING, manager.toggle())
        assertNull(store.activeNightSnapshot()!!.vibration)
        assertEquals(1, setting("vibrate_on"))
        assertEquals(Result.DISABLED, manager.toggle())
    }

    @Test
    fun withoutPolicyAccessNothingChanges() = runBlocking {
        shadowOf(notifications).setNotificationPolicyAccessGranted(false)

        assertEquals(Result.NEEDS_POLICY_ACCESS, manager.toggle())
        assertNull(store.activeNightSnapshot())
        assertEquals(INTERRUPTION_FILTER_ALL, notifications.currentInterruptionFilter)
    }
}
