package com.quickcontrols.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Shader
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.glance.ExperimentalGlanceApi
import androidx.glance.GlanceId
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.compose
import androidx.glance.appwidget.provideContent
import androidx.test.core.app.ApplicationProvider
import com.quickcontrols.widget.widget.QuickControlsContent
import com.quickcontrols.widget.widget.QuickControlsState
import java.io.File
import java.util.ArrayList
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

/** Convierte el widget en RemoteViews reales y deja una imagen en build/widget-renders. */
@OptIn(ExperimentalGlanceApi::class)
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35], qualifiers = "xxhdpi")
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class WidgetRenderTest {

    private val context: Context = ApplicationProvider.getApplicationContext()
    private val idle = QuickControlsState(
        nfcEnabled = false,
        recording = false,
        nightActive = false,
        canRecord = true,
        canSilence = true,
    )
    private val active = idle.copy(nfcEnabled = true, recording = true, nightActive = true)

    private class Preview(private val state: QuickControlsState) : GlanceAppWidget() {
        override val sizeMode = SizeMode.Single
        override suspend fun provideGlance(context: Context, id: GlanceId) =
            provideContent { QuickControlsContent(state) }
    }

    private fun render(name: String, state: QuickControlsState, size: DpSize) {
        val density = context.resources.displayMetrics.density
        val width = (size.width.value * density).toInt()
        val height = (size.height.value * density).toInt()
        val margin = (16 * density).toInt()

        val remoteViews = runBlocking { Preview(state).compose(context, size = size) }
        val host = FrameLayout(context)
        host.addView(
            remoteViews.apply(context, host),
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.MATCH_PARENT,
        )
        host.measure(
            View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(height, View.MeasureSpec.EXACTLY),
        )
        host.layout(0, 0, width, height)

        val described = ArrayList<View>()
        collectClickable(host, described)
        assertEquals("Tres botones pulsables", 3, described.size)

        val bitmap = Bitmap.createBitmap(width + 2 * margin, height + 2 * margin, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        canvas.drawPaint(
            Paint().apply {
                shader = LinearGradient(
                    0f, 0f, bitmap.width.toFloat(), bitmap.height.toFloat(),
                    intArrayOf(0xFF1B4B8F.toInt(), 0xFFB65C8A.toInt(), 0xFFF0B27A.toInt()),
                    null,
                    Shader.TileMode.CLAMP,
                )
            },
        )
        canvas.translate(margin.toFloat(), margin.toFloat())
        host.draw(canvas)
        val folder = File("build/widget-renders").apply { mkdirs() }
        File(folder, "$name.png").outputStream().use {
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, it)
        }
    }

    private fun collectClickable(view: View, into: MutableList<View>) {
        if (view.hasOnClickListeners()) into += view
        if (view is ViewGroup) {
            for (index in 0 until view.childCount) collectClickable(view.getChildAt(index), into)
        }
    }

    @Test
    fun rendersEverySizeAndState() {
        render("4x1-reposo", idle, DpSize(320.dp, 96.dp))
        render("4x1-activo", active, DpSize(320.dp, 96.dp))
        render("3x1-reposo", idle, DpSize(200.dp, 56.dp))
        render("3x1-activo", active, DpSize(200.dp, 56.dp))
    }
}
