package com.quickcontrols.widget.recording

import android.content.Context
import com.quickcontrols.widget.data.ControlsStore
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/**
 * Cierra la grabación que quedó a medias si el sistema mató el proceso. Se ejecuta una sola vez
 * por proceso y siempre antes de empezar otra grabación.
 */
object RecordingRecovery {

    private val gate = Mutex()
    private var completed = false

    /** Devuelve `true` si había una grabación huérfana y el widget necesita refrescarse. */
    suspend fun recoverOnce(context: Context): Boolean = gate.withLock {
        if (completed) return@withLock false
        val store = ControlsStore(context)
        val orphan = store.recordingUri()
        if (orphan != null) {
            withContext(Dispatchers.IO) {
                val files = RecordingFileStore(context)
                try {
                    if (files.isPlayable(orphan)) files.publish(orphan) else files.discard(orphan)
                } catch (_: SecurityException) {
                    // La entrada ya no pertenece a la app (reinstalación): solo se limpia el estado.
                }
            }
            store.setRecordingUri(null)
        }
        completed = true
        orphan != null
    }
}
