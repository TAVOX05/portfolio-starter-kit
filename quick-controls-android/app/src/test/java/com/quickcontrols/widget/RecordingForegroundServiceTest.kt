package com.quickcontrols.widget

import android.Manifest
import android.app.Application
import android.content.ContentProvider
import android.content.ContentUris
import android.content.ContentValues
import android.content.pm.ServiceInfo
import android.database.Cursor
import android.net.Uri
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.provider.MediaStore
import androidx.test.core.app.ApplicationProvider
import com.quickcontrols.widget.data.ControlsStore
import com.quickcontrols.widget.recording.RecordingForegroundService
import java.io.File
import java.util.concurrent.CopyOnWriteArrayList
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.android.controller.ServiceController
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34, 35])
class RecordingForegroundServiceTest {

    private val app: Application = ApplicationProvider.getApplicationContext()
    private val store = ControlsStore(app)
    private lateinit var media: FakeMediaProvider
    private lateinit var controller: ServiceController<RecordingForegroundService>

    @Before
    fun setUp() {
        shadowOf(app).grantPermissions(Manifest.permission.RECORD_AUDIO)
        runBlocking { store.setRecordingUri(null) }
        media = Robolectric.setupContentProvider(FakeMediaProvider::class.java, MediaStore.AUTHORITY)
        controller = Robolectric.buildService(
            RecordingForegroundService::class.java,
            RecordingForegroundService.toggleIntent(app),
        ).create()
    }

    private fun isRecording() = runBlocking { store.isRecording.first() }

    private fun waitFor(condition: () -> Boolean) {
        val deadline = System.currentTimeMillis() + 5_000
        while (!condition()) {
            check(System.currentTimeMillis() < deadline) { "Tiempo de espera agotado" }
            shadowOf(Looper.getMainLooper()).idle()
            Thread.sleep(10)
        }
    }

    @Test
    fun firstTapRecordsAndSecondTapPublishes() {
        val service = controller.startCommand(0, 1).get()
        assertEquals(ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE, service.foregroundServiceType)
        waitFor(::isRecording)

        val values = media.inserted.single()
        assertTrue(values.getAsString(MediaStore.Audio.Media.DISPLAY_NAME).endsWith(".m4a"))
        assertEquals("Music/QuickRecordings", values.getAsString(MediaStore.Audio.Media.RELATIVE_PATH))
        assertEquals(1, values.getAsInteger(MediaStore.Audio.Media.IS_PENDING))
        assertFalse(shadowOf(service).isStoppedBySelf)

        controller.startCommand(0, 2)
        waitFor { shadowOf(service).isStoppedBySelf }

        assertEquals(0, media.updated.single().getAsInteger(MediaStore.Audio.Media.IS_PENDING))
        assertFalse(isRecording())
    }

    @Test
    fun twoImmediateTapsAreSerialized() {
        val service = controller.startCommand(0, 1).get()
        controller.startCommand(0, 2)
        waitFor { shadowOf(service).isStoppedBySelf }

        assertEquals(1, media.inserted.size)
        assertEquals(1, media.updated.size)
        assertFalse(isRecording())
    }

    class FakeMediaProvider : ContentProvider() {
        val inserted = CopyOnWriteArrayList<ContentValues>()
        val updated = CopyOnWriteArrayList<ContentValues>()

        override fun onCreate() = true

        override fun insert(uri: Uri, values: ContentValues?): Uri {
            inserted += ContentValues(values)
            return ContentUris.withAppendedId(uri, inserted.size.toLong())
        }

        override fun update(uri: Uri, values: ContentValues?, where: String?, args: Array<String>?): Int {
            updated += ContentValues(values)
            return 1
        }

        override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor {
            assertEquals("rw", mode)
            val file = File.createTempFile("recording", ".m4a")
            return ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_WRITE)
        }

        override fun delete(uri: Uri, where: String?, args: Array<String>?) = 1
        override fun getType(uri: Uri) = "audio/mp4"
        override fun query(
            uri: Uri,
            projection: Array<String>?,
            where: String?,
            args: Array<String>?,
            order: String?,
        ): Cursor? = null
    }
}
