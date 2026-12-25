package com.quickcontrols.widget.night

import android.content.Context
import android.provider.Settings
import android.util.Log

data class VibrationSnapshot(val master: Int, val touch: Int)

/**
 * No molestar no silencia la respuesta táctil del sistema. Se apagan dos ajustes públicos:
 * el interruptor general de vibración (Android 13+) y la vibración al tocar (el que obedece
 * Android 12). Requiere el acceso especial "Modificar ajustes del sistema".
 */
class VibrationControl(context: Context) {

    private val appContext = context.applicationContext
    private val resolver = appContext.contentResolver

    /** Devuelve `null` si la app no puede modificar estos ajustes. */
    fun capture(): VibrationSnapshot? {
        if (!Settings.System.canWrite(appContext)) return null
        return VibrationSnapshot(master = read(MASTER), touch = read(TOUCH))
    }

    fun mute(): Boolean = restore(VibrationSnapshot(master = 0, touch = 0))

    fun restore(snapshot: VibrationSnapshot): Boolean {
        val master = write(MASTER, snapshot.master)
        val touch = write(TOUCH, snapshot.touch)
        return master && touch
    }

    private fun read(key: String): Int = Settings.System.getInt(resolver, key, 1)

    private fun write(key: String, value: Int): Boolean = try {
        Settings.System.putInt(resolver, key, value) && read(key) == value
    } catch (error: SecurityException) {
        Log.e(TAG, "Sin permiso para cambiar $key", error)
        false
    } catch (error: IllegalArgumentException) {
        Log.e(TAG, "El fabricante no permite cambiar $key", error)
        false
    }

    private companion object {
        const val TAG = "QuickNight"
        const val MASTER = Settings.System.VIBRATE_ON

        @Suppress("DEPRECATION")
        const val TOUCH = Settings.System.HAPTIC_FEEDBACK_ENABLED
    }
}
