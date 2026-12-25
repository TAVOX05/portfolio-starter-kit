package com.quickcontrols.widget.recording

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.MediaRecorder
import android.net.Uri
import android.os.IBinder
import android.os.ParcelFileDescriptor
import android.util.Log
import android.widget.Toast
import androidx.annotation.StringRes
import androidx.core.app.NotificationCompat
import com.quickcontrols.widget.R
import com.quickcontrols.widget.data.ControlsStore
import com.quickcontrols.widget.processScope
import com.quickcontrols.widget.widget.refreshWidgets
import java.io.IOException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/** Graba del micrófono en primer plano. Es la única fuente de verdad sobre si se está grabando. */
class RecordingForegroundService : Service() {

    private class Session(
        val recorder: MediaRecorder,
        val descriptor: ParcelFileDescriptor,
        val uri: Uri,
    )

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val gate = Mutex()
    private val store by lazy { ControlsStore(this) }
    private val files by lazy { RecordingFileStore(this) }

    private var session: Session? = null
    private var latestStartId = 0

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        latestStartId = startId
        when (intent?.action) {
            ACTION_TOGGLE -> if (enterForeground()) {
                runExclusive(startId) { if (session == null) begin() else finish() }
            } else {
                stopSelf(startId)
            }

            ACTION_STOP -> runExclusive(startId) { finish() }

            // Reinicio del sistema tras matar el proceso (intent nulo): la recuperación ya la
            // hace QuickControlsApp y Android no permite reabrir el micrófono desde aquí.
            else -> stopSelf(startId)
        }
        return START_STICKY
    }

    override fun onDestroy() {
        scope.cancel()
        session?.let { active ->
            session = null
            val app = applicationContext
            processScope.launch {
                closeAndStore(active)
                ControlsStore(app).setRecordingUri(null)
                refreshWidgets(app)
            }
        }
        super.onDestroy()
    }

    /** Serializa los toques: el segundo espera a que termine el primero. */
    private fun runExclusive(startId: Int, block: suspend () -> Unit) {
        scope.launch {
            gate.withLock { block() }
            if (session == null && startId == latestStartId) {
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf(startId)
            }
        }
    }

    private fun enterForeground(): Boolean = try {
        startForeground(
            NOTIFICATION_ID,
            buildNotification(),
            ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE,
        )
        true
    } catch (error: SecurityException) {
        Log.e(TAG, "El sistema negó el micrófono en primer plano", error)
        false
    } catch (error: IllegalStateException) {
        Log.e(TAG, "El sistema negó el servicio en primer plano", error)
        false
    }

    private suspend fun begin() {
        RecordingRecovery.recoverOnce(this)
        val started = withContext(Dispatchers.IO) { openSession() }
        if (started == null) {
            toast(R.string.toast_recording_failed)
            return
        }
        session = started
        store.setRecordingUri(started.uri)
        refreshWidgets(this)
    }

    private suspend fun finish() {
        val active = session ?: return
        session = null
        val saved = withContext(Dispatchers.IO) { closeAndStore(active) }
        store.setRecordingUri(null)
        toast(if (saved) R.string.toast_recording_saved else R.string.toast_recording_discarded)
        refreshWidgets(this)
    }

    private fun openSession(): Session? {
        var uri: Uri? = null
        var descriptor: ParcelFileDescriptor? = null
        val recorder = MediaRecorder(this)
        return try {
            uri = files.create()
            descriptor = files.open(uri)
            recorder.apply {
                setAudioSource(MediaRecorder.AudioSource.MIC)
                setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                setAudioChannels(1)
                setAudioSamplingRate(44_100)
                setAudioEncodingBitRate(128_000)
                setOutputFile(descriptor.fileDescriptor)
                setOnErrorListener { _, what, extra ->
                    Log.e(TAG, "MediaRecorder falló: what=$what extra=$extra")
                    runExclusive(latestStartId) { finish() }
                }
                prepare()
                start()
            }
            Session(recorder, descriptor, uri)
        } catch (error: IOException) {
            abandon(error, recorder, descriptor, uri)
        } catch (error: RuntimeException) {
            abandon(error, recorder, descriptor, uri)
        }
    }

    private fun abandon(
        error: Exception,
        recorder: MediaRecorder,
        descriptor: ParcelFileDescriptor?,
        uri: Uri?,
    ): Session? {
        Log.e(TAG, "No se pudo iniciar la grabación", error)
        recorder.release()
        descriptor?.close()
        uri?.let(files::discard)
        return null
    }

    /** Cierra el contenedor y publica el archivo. Devuelve `false` si no había audio válido. */
    private fun closeAndStore(active: Session): Boolean {
        val valid = try {
            active.recorder.stop()
            true
        } catch (error: RuntimeException) {
            // MediaRecorder.stop() lanza esta excepción si no llegó a recibir audio.
            Log.w(TAG, "Grabación sin audio válido", error)
            false
        } finally {
            active.recorder.release()
            active.descriptor.close()
        }
        if (valid) files.publish(active.uri) else files.discard(active.uri)
        return valid
    }

    private fun buildNotification(): Notification {
        getSystemService(NotificationManager::class.java).createNotificationChannel(
            NotificationChannel(
                CHANNEL_ID,
                getString(R.string.recording_channel),
                NotificationManager.IMPORTANCE_LOW,
            ),
        )
        val stop = PendingIntent.getService(
            this,
            0,
            Intent(this, RecordingForegroundService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_microphone)
            .setColor(getColor(R.color.ios_red))
            .setContentTitle(getString(R.string.recording_title))
            .setContentText(getString(R.string.recording_text))
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .setOngoing(true)
            .setUsesChronometer(true)
            .addAction(R.drawable.ic_stop, getString(R.string.recording_stop), stop)
            .build()
    }

    private fun toast(@StringRes message: Int) {
        Toast.makeText(applicationContext, message, Toast.LENGTH_SHORT).show()
    }

    companion object {
        private const val TAG = "QuickRecording"
        private const val CHANNEL_ID = "recording"
        private const val NOTIFICATION_ID = 1
        private const val ACTION_TOGGLE = "com.quickcontrols.widget.action.TOGGLE_RECORDING"
        private const val ACTION_STOP = "com.quickcontrols.widget.action.STOP_RECORDING"

        fun toggleIntent(context: Context): Intent =
            Intent(context, RecordingForegroundService::class.java).setAction(ACTION_TOGGLE)
    }
}
