package com.quickcontrols.widget.widget

import android.content.Context
import androidx.annotation.DrawableRes
import androidx.annotation.StringRes
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.LocalContext
import androidx.glance.LocalSize
import androidx.glance.action.Action
import androidx.glance.action.actionStartActivity
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.action.actionRunCallback
import androidx.glance.appwidget.appWidgetBackground
import androidx.glance.appwidget.cornerRadius
import androidx.glance.appwidget.provideContent
import androidx.glance.appwidget.updateAll
import androidx.glance.background
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.RowScope
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxHeight
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.size
import androidx.glance.semantics.contentDescription
import androidx.glance.semantics.semantics
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider
import com.quickcontrols.widget.MainActivity
import com.quickcontrols.widget.R
import com.quickcontrols.widget.data.AccessMonitor
import com.quickcontrols.widget.data.ControlsStore
import com.quickcontrols.widget.nfc.NfcWalletActivity
import com.quickcontrols.widget.night.ToggleNightModeAction
import com.quickcontrols.widget.recording.ToggleRecordingAction
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.first

data class QuickControlsState(
    val nfcEnabled: Boolean,
    val recording: Boolean,
    val nightActive: Boolean,
    val canRecord: Boolean,
    val canSilence: Boolean,
)

suspend fun refreshWidgets(context: Context) {
    QuickControlsWidget().updateAll(context)
}

class QuickControlsWidget : GlanceAppWidget() {

    override val sizeMode = SizeMode.Responsive(setOf(ICONS_ONLY, ICONS_AND_LABELS))

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        AccessMonitor.refresh(context)
        val store = ControlsStore(context)
        val states = combine(
            store.isRecording,
            store.isNightActive,
            AccessMonitor.state,
        ) { recording, nightActive, access ->
            QuickControlsState(
                nfcEnabled = access.nfcEnabled,
                recording = recording,
                nightActive = nightActive,
                canRecord = access.microphone,
                canSilence = access.doNotDisturb,
            )
        }
        val initial = states.first()

        provideContent {
            // Se observa el flujo: mientras la sesión de Glance sigue viva, updateAll()
            // no vuelve a ejecutar provideGlance().
            val state by states.collectAsState(initial)
            QuickControlsContent(state)
        }
    }

    companion object {
        val ICONS_ONLY = DpSize(180.dp, 40.dp)
        val ICONS_AND_LABELS = DpSize(180.dp, 84.dp)
    }
}

@Composable
fun QuickControlsContent(state: QuickControlsState) {
    val showLabels = LocalSize.current.height >= QuickControlsWidget.ICONS_AND_LABELS.height
    Row(
        modifier = GlanceModifier
            .fillMaxSize()
            .appWidgetBackground()
            .background(ImageProvider(R.drawable.widget_glass))
            .cornerRadius(24.dp)
            .padding(horizontal = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        ControlTile(
            icon = R.drawable.ic_wallet_nfc,
            background = if (state.nfcEnabled) R.drawable.tile_blue else R.drawable.tile_idle,
            label = R.string.tile_wallet,
            description = if (state.nfcEnabled) R.string.cd_wallet_on else R.string.cd_wallet_off,
            showLabel = showLabels,
            onClick = actionStartActivity<NfcWalletActivity>(),
        )
        ControlTile(
            icon = if (state.recording) R.drawable.ic_stop else R.drawable.ic_microphone,
            background = if (state.recording) R.drawable.tile_red else R.drawable.tile_idle,
            label = if (state.recording) R.string.tile_recording else R.string.tile_record,
            description = if (state.recording) R.string.cd_record_stop else R.string.cd_record_start,
            showLabel = showLabels,
            onClick = if (state.canRecord) {
                actionRunCallback<ToggleRecordingAction>()
            } else {
                actionStartActivity<MainActivity>()
            },
        )
        ControlTile(
            icon = R.drawable.ic_moon,
            background = if (state.nightActive) R.drawable.tile_indigo else R.drawable.tile_idle,
            label = R.string.tile_night,
            description = if (state.nightActive) R.string.cd_night_off else R.string.cd_night_on,
            showLabel = showLabels,
            onClick = if (state.canSilence) {
                actionRunCallback<ToggleNightModeAction>()
            } else {
                actionStartActivity<MainActivity>()
            },
        )
    }
}

@Composable
private fun RowScope.ControlTile(
    @DrawableRes icon: Int,
    @DrawableRes background: Int,
    @StringRes label: Int,
    @StringRes description: Int,
    showLabel: Boolean,
    onClick: Action,
) {
    val context = LocalContext.current
    val tileSize = if (showLabel) 48.dp else 40.dp
    Column(
        modifier = GlanceModifier
            .defaultWeight()
            .fillMaxHeight()
            .cornerRadius(20.dp)
            .clickable(onClick)
            .semantics { contentDescription = context.getString(description) },
        verticalAlignment = Alignment.CenterVertically,
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Box(
            modifier = GlanceModifier
                .size(tileSize)
                .background(ImageProvider(background)),
            contentAlignment = Alignment.Center,
        ) {
            Image(
                provider = ImageProvider(icon),
                contentDescription = null,
                modifier = GlanceModifier.size(24.dp),
            )
        }
        if (showLabel) {
            Spacer(GlanceModifier.height(4.dp))
            Text(
                text = context.getString(label),
                maxLines = 1,
                style = TextStyle(
                    color = ColorProvider(Color.White),
                    fontSize = 11.sp,
                    fontWeight = FontWeight.Medium,
                ),
            )
        }
    }
}
