package com.quickcontrols.widget.data

import android.app.NotificationManager
import android.content.Context
import android.media.AudioManager
import android.net.Uri
import androidx.core.net.toUri
import androidx.datastore.core.DataStore
import androidx.datastore.core.handlers.ReplaceFileCorruptionHandler
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.emptyPreferences
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import com.quickcontrols.widget.night.VibrationSnapshot
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map

private val Context.controlsDataStore: DataStore<Preferences> by preferencesDataStore(
    name = "quick_controls",
    corruptionHandler = ReplaceFileCorruptionHandler { emptyPreferences() },
)

/** Estado del teléfono justo antes de activar el modo noche. */
data class NightSnapshot(
    val ringerMode: Int,
    val ringVolume: Int,
    val notificationVolume: Int,
    val mediaVolume: Int,
    val interruptionFilter: Int,
    /** `null` si no había permiso para cambiar la vibración: entonces no se toca. */
    val vibration: VibrationSnapshot? = null,
)

/** Única puerta de entrada a DataStore. */
class ControlsStore(context: Context) {

    private val dataStore = context.applicationContext.controlsDataStore

    val isRecording: Flow<Boolean> =
        dataStore.data.map { it[RECORDING_URI] != null }.distinctUntilChanged()

    val isNightActive: Flow<Boolean> =
        dataStore.data.map { it[NIGHT_ACTIVE] == true }.distinctUntilChanged()

    suspend fun recordingUri(): Uri? = dataStore.data.first()[RECORDING_URI]?.toUri()

    suspend fun setRecordingUri(uri: Uri?) {
        dataStore.edit { preferences ->
            if (uri == null) {
                preferences.remove(RECORDING_URI)
            } else {
                preferences[RECORDING_URI] = uri.toString()
            }
        }
    }

    /** Devuelve la instantánea guardada, o `null` si el modo noche está apagado. */
    suspend fun activeNightSnapshot(): NightSnapshot? {
        val preferences = dataStore.data.first()
        if (preferences[NIGHT_ACTIVE] != true) return null
        return NightSnapshot(
            ringerMode = preferences[RINGER_MODE] ?: AudioManager.RINGER_MODE_NORMAL,
            ringVolume = preferences[RING_VOLUME] ?: 0,
            notificationVolume = preferences[NOTIFICATION_VOLUME] ?: 0,
            mediaVolume = preferences[MEDIA_VOLUME] ?: 0,
            interruptionFilter = preferences[INTERRUPTION_FILTER]
                ?: NotificationManager.INTERRUPTION_FILTER_ALL,
            vibration = preferences[VIBRATION_MASTER]?.let { master ->
                VibrationSnapshot(master = master, touch = preferences[VIBRATION_TOUCH] ?: 1)
            },
        )
    }

    /**
     * Guarda la instantánea y marca el modo noche como activo en una sola transacción.
     * Si ya estaba activo no toca nada y devuelve `false`.
     */
    suspend fun beginNight(snapshot: NightSnapshot): Boolean {
        var stored = false
        dataStore.edit { preferences ->
            stored = preferences[NIGHT_ACTIVE] != true
            if (stored) {
                preferences[RINGER_MODE] = snapshot.ringerMode
                preferences[RING_VOLUME] = snapshot.ringVolume
                preferences[NOTIFICATION_VOLUME] = snapshot.notificationVolume
                preferences[MEDIA_VOLUME] = snapshot.mediaVolume
                preferences[INTERRUPTION_FILTER] = snapshot.interruptionFilter
                if (snapshot.vibration == null) {
                    preferences.remove(VIBRATION_MASTER)
                    preferences.remove(VIBRATION_TOUCH)
                } else {
                    preferences[VIBRATION_MASTER] = snapshot.vibration.master
                    preferences[VIBRATION_TOUCH] = snapshot.vibration.touch
                }
                preferences[NIGHT_ACTIVE] = true
            }
        }
        return stored
    }

    suspend fun endNight() {
        dataStore.edit { it[NIGHT_ACTIVE] = false }
    }

    private companion object {
        val RECORDING_URI = stringPreferencesKey("recording_uri")
        val NIGHT_ACTIVE = booleanPreferencesKey("night_active")
        val RINGER_MODE = intPreferencesKey("night_ringer_mode")
        val RING_VOLUME = intPreferencesKey("night_ring_volume")
        val NOTIFICATION_VOLUME = intPreferencesKey("night_notification_volume")
        val MEDIA_VOLUME = intPreferencesKey("night_media_volume")
        val INTERRUPTION_FILTER = intPreferencesKey("night_interruption_filter")
        val VIBRATION_MASTER = intPreferencesKey("night_vibration_master")
        val VIBRATION_TOUCH = intPreferencesKey("night_vibration_touch")
    }
}
