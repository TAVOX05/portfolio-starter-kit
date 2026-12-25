package com.quickcontrols.widget

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.annotation.StringRes
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.colorResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.quickcontrols.widget.data.AccessMonitor
import com.quickcontrols.widget.data.AccessState
import com.quickcontrols.widget.widget.refreshWidgets
import kotlinx.coroutines.launch

class MainActivity : ComponentActivity() {

    private var requestedPermission: String? = null

    private val permissionLauncher =
        registerForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
            val permission = requestedPermission
            requestedPermission = null
            // Tras dos rechazos Android ya no muestra el diálogo: se abre la ficha de la app.
            if (!granted && permission != null && !shouldShowRequestPermissionRationale(permission)) {
                openAppSettings()
            }
        }

    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
            navigationBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
        )
        super.onCreate(savedInstanceState)
        setContent {
            val access by AccessMonitor.state.collectAsState()
            SetupScreen(
                access = access,
                packageName = packageName,
                onRequestMicrophone = { request(Manifest.permission.RECORD_AUDIO) },
                onRequestNotifications = {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        request(Manifest.permission.POST_NOTIFICATIONS)
                    }
                },
                onRequestDoNotDisturb = {
                    open(Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS))
                },
                onRequestSystemSettings = {
                    open(
                        Intent(
                            Settings.ACTION_MANAGE_WRITE_SETTINGS,
                            Uri.fromParts("package", packageName, null),
                        ),
                    )
                },
            )
        }
    }

    override fun onResume() {
        super.onResume()
        AccessMonitor.refresh(this)
        processScope.launch { refreshWidgets(applicationContext) }
    }

    private fun request(permission: String) {
        requestedPermission = permission
        permissionLauncher.launch(permission)
    }

    private fun openAppSettings() {
        open(
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", packageName, null),
            ),
        )
    }

    private fun open(intent: Intent) {
        try {
            startActivity(intent)
        } catch (_: ActivityNotFoundException) {
            startActivity(Intent(Settings.ACTION_SETTINGS))
        }
    }
}

@Composable
private fun SetupScreen(
    access: AccessState,
    packageName: String,
    onRequestMicrophone: () -> Unit,
    onRequestNotifications: () -> Unit,
    onRequestDoNotDisturb: () -> Unit,
    onRequestSystemSettings: () -> Unit,
) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(Color.Black)
            .safeDrawingPadding()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 20.dp, vertical = 24.dp),
    ) {
        Text(
            text = stringResource(R.string.setup_title),
            color = Color.White,
            fontSize = 34.sp,
            fontWeight = FontWeight.Bold,
        )
        Text(
            text = stringResource(R.string.setup_subtitle),
            color = SecondaryLabel,
            fontSize = 16.sp,
            modifier = Modifier.padding(top = 4.dp),
        )

        SectionHeader(R.string.setup_required)
        SettingsGroup {
            PermissionRow(
                title = R.string.setup_mic_title,
                body = R.string.setup_mic_body,
                granted = access.microphone,
                onRequest = onRequestMicrophone,
            )
            GroupDivider()
            PermissionRow(
                title = R.string.setup_notifications_title,
                body = R.string.setup_notifications_body,
                granted = access.notifications,
                onRequest = onRequestNotifications,
            )
            GroupDivider()
            PermissionRow(
                title = R.string.setup_dnd_title,
                body = R.string.setup_dnd_body,
                granted = access.doNotDisturb,
                onRequest = onRequestDoNotDisturb,
            )
            GroupDivider()
            PermissionRow(
                title = R.string.setup_vibration_title,
                body = R.string.setup_vibration_body,
                granted = access.systemSettings,
                onRequest = onRequestSystemSettings,
            )
        }
        Text(
            text = stringResource(R.string.setup_alarm_warning),
            color = SecondaryLabel,
            fontSize = 13.sp,
            modifier = Modifier.padding(start = 16.dp, top = 8.dp, end = 16.dp),
        )

        SectionHeader(R.string.setup_optional)
        SettingsGroup {
            PermissionRow(
                title = R.string.setup_nfc_title,
                body = R.string.setup_nfc_body,
                granted = access.secureSettings,
                onRequest = null,
            )
            if (!access.secureSettings) {
                SelectionContainer {
                    Text(
                        text = "adb shell pm grant $packageName " +
                            Manifest.permission.WRITE_SECURE_SETTINGS,
                        color = SecondaryLabel,
                        fontFamily = FontFamily.Monospace,
                        fontSize = 12.sp,
                        modifier = Modifier.padding(start = 16.dp, end = 16.dp, bottom = 14.dp),
                    )
                }
            }
        }
    }
}

@Composable
private fun SectionHeader(@StringRes title: Int) {
    Text(
        text = stringResource(title),
        color = SecondaryLabel,
        fontSize = 13.sp,
        modifier = Modifier.padding(start = 16.dp, top = 28.dp, bottom = 8.dp),
    )
}

@Composable
private fun SettingsGroup(content: @Composable ColumnScope.() -> Unit) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(16.dp))
            .background(GroupBackground),
        content = content,
    )
}

@Composable
private fun GroupDivider() {
    HorizontalDivider(
        modifier = Modifier.padding(start = 16.dp),
        thickness = 0.5.dp,
        color = Separator,
    )
}

@Composable
private fun PermissionRow(
    @StringRes title: Int,
    @StringRes body: Int,
    granted: Boolean,
    onRequest: (() -> Unit)?,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp, vertical = 12.dp),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(modifier = Modifier.weight(1f)) {
            Text(text = stringResource(title), color = Color.White, fontSize = 17.sp)
            Text(text = stringResource(body), color = SecondaryLabel, fontSize = 13.sp)
        }
        when {
            granted -> Text(
                text = stringResource(R.string.setup_granted),
                color = GrantedGreen,
                fontSize = 15.sp,
            )

            onRequest != null -> Button(
                onClick = onRequest,
                colors = ButtonDefaults.buttonColors(
                    containerColor = colorResource(R.color.ios_blue),
                    contentColor = Color.White,
                ),
            ) {
                Text(text = stringResource(R.string.setup_allow), fontSize = 15.sp)
            }

            else -> Text(
                text = stringResource(R.string.setup_not_granted),
                color = SecondaryLabel,
                fontSize = 15.sp,
            )
        }
    }
}

private val GroupBackground = Color(0xFF1C1C1E)
private val Separator = Color(0xFF38383A)
private val SecondaryLabel = Color(0xFF98989F)
private val GrantedGreen = Color(0xFF30D158)
