package com.quickcontrols.widget.recording

import android.content.ContentValues
import android.content.Context
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Environment
import android.os.ParcelFileDescriptor
import android.provider.MediaStore
import java.io.IOException
import java.time.LocalDateTime
import java.time.format.DateTimeFormatter

/** Archivos .m4a en Music/QuickRecordings a través de MediaStore. */
class RecordingFileStore(context: Context) {

    private val appContext = context.applicationContext
    private val resolver = appContext.contentResolver

    /** Crea una entrada pendiente: invisible para otras apps hasta llamar a [publish]. */
    fun create(): Uri {
        val timestamp = LocalDateTime.now().format(FILE_TIMESTAMP)
        val values = ContentValues().apply {
            put(MediaStore.Audio.Media.DISPLAY_NAME, "Grabacion_$timestamp.m4a")
            put(MediaStore.Audio.Media.MIME_TYPE, "audio/mp4")
            put(MediaStore.Audio.Media.RELATIVE_PATH, RELATIVE_PATH)
            put(MediaStore.Audio.Media.IS_PENDING, 1)
        }
        val collection = MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        return resolver.insert(collection, values)
            ?: throw IOException("MediaStore no creó el archivo de audio")
    }

    /** El contenedor MPEG-4 necesita un descriptor en modo lectura y escritura. */
    fun open(uri: Uri): ParcelFileDescriptor =
        resolver.openFileDescriptor(uri, "rw")
            ?: throw IOException("MediaStore no abrió el archivo de audio")

    fun publish(uri: Uri) {
        val values = ContentValues().apply { put(MediaStore.Audio.Media.IS_PENDING, 0) }
        resolver.update(uri, values, null, null)
    }

    fun discard(uri: Uri) {
        resolver.delete(uri, null, null)
    }

    /** Indica si el archivo quedó bien cerrado y puede reproducirse. */
    fun isPlayable(uri: Uri): Boolean = try {
        MediaMetadataRetriever().use { retriever ->
            retriever.setDataSource(appContext, uri)
            val duration = retriever
                .extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                ?.toLongOrNull()
            duration != null && duration > 0
        }
    } catch (_: RuntimeException) {
        false
    } catch (_: IOException) {
        false
    }

    private companion object {
        val RELATIVE_PATH = "${Environment.DIRECTORY_MUSIC}/QuickRecordings"
        val FILE_TIMESTAMP: DateTimeFormatter = DateTimeFormatter.ofPattern("yyyy-MM-dd_HH-mm-ss")
    }
}
