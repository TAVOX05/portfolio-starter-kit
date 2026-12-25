package com.quickcontrols.widget.night

import android.app.NotificationManager
import android.content.Context
import android.media.AudioManager
import android.os.Build
import android.util.Log
import com.quickcontrols.widget.data.ControlsStore
import com.quickcontrols.widget.data.NightSnapshot
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.delay
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull

/** Respalda el sonido del teléfono, aplica silencio total y lo devuelve a su estado previo. */
class NightModeStateManager(context: Context) {

    enum class Result { ENABLED, DISABLED, NEEDS_POLICY_ACCESS, REJECTED }

    private val appContext = context.applicationContext
    private val store = ControlsStore(appContext)
    private val audio = appContext.getSystemService(AudioManager::class.java)
    private val notifications = appContext.getSystemService(NotificationManager::class.java)

    /**
     * El candado es del proceso, así que dos toques seguidos se ejecutan uno detrás de otro.
     * NonCancellable evita que un cambio quede a medias si se cancela la acción del widget.
     */
    suspend fun toggle(): Result = withContext(NonCancellable) {
        gate.withLock {
            if (!notifications.isNotificationPolicyAccessGranted) {
                return@withLock Result.NEEDS_POLICY_ACCESS
            }
            val saved = store.activeNightSnapshot()
            if (saved == null) enable() else disable(saved)
        }
    }

    private suspend fun enable(): Result {
        // Primero se persiste y después se silencia: si el proceso muere entre ambos pasos,
        // el siguiente toque todavía encuentra la instantánea original.
        if (!store.beginNight(captureSnapshot())) return Result.ENABLED

        val applied = setFilter(NotificationManager.INTERRUPTION_FILTER_NONE) && awaitUntil {
            notifications.currentInterruptionFilter == NotificationManager.INTERRUPTION_FILTER_NONE
        }
        if (applied) return Result.ENABLED

        store.activeNightSnapshot()?.let { releaseSilence(it) }
        store.endNight()
        return Result.REJECTED
    }

    private suspend fun disable(snapshot: NightSnapshot): Result {
        if (!releaseSilence(snapshot)) return Result.NEEDS_POLICY_ACCESS
        awaitUntil {
            snapshot.interruptionFilter == NotificationManager.INTERRUPTION_FILTER_NONE ||
                notifications.currentInterruptionFilter != NotificationManager.INTERRUPTION_FILTER_NONE
        }
        // Al salir de No molestar, Android recupera por su cuenta el timbre y los volúmenes.
        // Se le da tiempo y luego se corrige solo lo que no coincida.
        awaitUntil { soundMatches(snapshot) }
        restoreSound(snapshot)
        store.endNight()
        return Result.DISABLED
    }

    private fun captureSnapshot(): NightSnapshot {
        val filter = notifications.currentInterruptionFilter
        return NightSnapshot(
            ringerMode = audio.ringerMode,
            ringVolume = audio.getStreamVolume(AudioManager.STREAM_RING),
            notificationVolume = audio.getStreamVolume(AudioManager.STREAM_NOTIFICATION),
            mediaVolume = audio.getStreamVolume(AudioManager.STREAM_MUSIC),
            interruptionFilter = if (filter == NotificationManager.INTERRUPTION_FILTER_UNKNOWN) {
                NotificationManager.INTERRUPTION_FILTER_ALL
            } else {
                filter
            },
        )
    }

    /**
     * Con targetSdk 35 en Android 15, setInterruptionFilter() ya no cambia el estado global: activa
     * o desactiva una regla propia de la app. INTERRUPTION_FILTER_ALL retira esa regla y reaparece
     * el No molestar que tuviera el usuario. Repetir ahí el filtro previo dejaría una regla de más.
     */
    private fun releaseSilence(snapshot: NightSnapshot): Boolean = setFilter(
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM) {
            NotificationManager.INTERRUPTION_FILTER_ALL
        } else {
            snapshot.interruptionFilter
        },
    )

    private fun setFilter(filter: Int): Boolean = try {
        notifications.setInterruptionFilter(filter)
        true
    } catch (error: SecurityException) {
        Log.e(TAG, "Acceso a No molestar revocado", error)
        false
    }

    private fun soundMatches(snapshot: NightSnapshot): Boolean =
        audio.ringerMode == snapshot.ringerMode &&
            audio.getStreamVolume(AudioManager.STREAM_RING) == snapshot.ringVolume &&
            audio.getStreamVolume(AudioManager.STREAM_NOTIFICATION) == snapshot.notificationVolume &&
            audio.getStreamVolume(AudioManager.STREAM_MUSIC) == snapshot.mediaVolume

    private fun restoreSound(snapshot: NightSnapshot) {
        // Cambiar el timbre con No molestar encendido lo apagaría, así que solo se toca
        // cuando el usuario lo tenía apagado.
        val dndWasOff = snapshot.interruptionFilter == NotificationManager.INTERRUPTION_FILTER_ALL
        if (dndWasOff) {
            if (audio.ringerMode != snapshot.ringerMode) audio.ringerMode = snapshot.ringerMode
            // En vibración o silencio el volumen de timbre es 0 por definición, y escribirlo
            // volvería a alterar el modo de timbre.
            if (snapshot.ringerMode == AudioManager.RINGER_MODE_NORMAL) {
                restoreVolume(AudioManager.STREAM_RING, snapshot.ringVolume)
                restoreVolume(AudioManager.STREAM_NOTIFICATION, snapshot.notificationVolume)
            }
        }
        restoreVolume(AudioManager.STREAM_MUSIC, snapshot.mediaVolume)
    }

    private fun restoreVolume(stream: Int, volume: Int) {
        if (audio.getStreamVolume(stream) != volume) audio.setStreamVolume(stream, volume, 0)
    }

    private suspend fun awaitUntil(condition: () -> Boolean): Boolean =
        withTimeoutOrNull(SETTLE_TIMEOUT_MS) {
            while (!condition()) delay(POLL_INTERVAL_MS)
            true
        } ?: false

    private companion object {
        const val TAG = "QuickNight"
        const val SETTLE_TIMEOUT_MS = 1_000L
        const val POLL_INTERVAL_MS = 40L
        val gate = Mutex()
    }
}
