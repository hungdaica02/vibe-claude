package com.hung.thongbaonhanh.ui

import android.Manifest
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.hung.thongbaonhanh.adb.PairingService
import com.hung.thongbaonhanh.core.Pkg
import com.hung.thongbaonhanh.opt.Vivo

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SetupScreen(vm: MainViewModel, s: SetupState, onDone: () -> Unit, onBack: (() -> Unit)?) {
    val ctx = LocalContext.current
    val pairState by PairingService.state.collectAsState()
    val shell by vm.shell.collectAsState()
    val busy by vm.busy.collectAsState()
    val notifLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        vm.refreshSetup()
    }
    val localNetLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        PairingService.start(ctx)
        openWirelessDebugging(ctx)
    }
    val permsLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { res ->
        if (res[Manifest.permission.POST_NOTIFICATIONS] == false)
            openSafe(ctx, Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, ctx.packageName))
        vm.refreshSetup()
    }

    Scaffold(topBar = {
        TopAppBar(
            title = { Text("Thiết lập lần đầu") },
            navigationIcon = { if (onBack != null) IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, "Quay lại") } },
        )
    }) { pad ->
        Column(
            Modifier.fillMaxSize().padding(pad).verticalScroll(rememberScrollState()).padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Text(
                "Làm lần lượt từng bước. Mọi giá trị mặc định đã là tốt nhất, chỉ cần bấm nút và làm theo.",
                style = MaterialTheme.typography.bodyMedium,
            )
            Card(colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.secondaryContainer)) {
                Text(
                    "Lưu ý: để nhận thông báo nhanh hơn, máy có thể tốn pin hơn một chút.",
                    Modifier.padding(12.dp), style = MaterialTheme.typography.bodyMedium,
                )
            }

            Step(1, "Bật Google Play services", s.gms,
                "Trên OriginOS nội địa: Cài đặt > Tài khoản > bật Dịch vụ cơ bản của Google (Google 基础服务).") {
                Button(onClick = {
                    if (!openSafe(ctx, Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${Pkg.GMS}"))))
                        openSafe(ctx, Intent(Settings.ACTION_SETTINGS))
                }) { Text("Mở cài đặt") }
            }

            Step(2, "Cho phép thông báo", s.notif,
                "Cần để app chạy nền ổn định (thông báo thường trực).") {
                Button(onClick = { permsLauncher.launch(arrayOf(Manifest.permission.POST_NOTIFICATIONS)) }) { Text("Cho phép") }
            }

            // Chi hien khi chua co quyen he thong: da cap qua cap USB (may tinh) hoac da ghep noi thi an han.
            if (!s.paired && !shell.server) {
                Step(3, "Cấp quyền hệ thống (một lần)", false,
                    "Cách 1: cắm cáp vào máy tính có công cụ của app (không cần làm gì trên điện thoại).\n" +
                        "Cách 2: tự ghép nối gỡ lỗi không dây với chính máy (không cần máy tính):\n" +
                        "  1. Bật 'Gỡ lỗi không dây' (cần Wi-Fi), tích 'Luôn cho phép trên mạng này'.\n" +
                        "  2. Bấm 'Bắt đầu ghép nối', rồi chạm vào CHỮ 'Gỡ lỗi không dây' > 'Ghép nối thiết bị bằng mã ghép nối'.\n" +
                        "  3. Kéo thanh thông báo xuống, bấm 'Nhập mã' trên thông báo của app và gõ mã 6 số.") {
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            if (!s.devOptions || !s.wirelessDebug) OutlinedButton(onClick = {
                                if (!s.devOptions) openSafe(ctx, Intent(Settings.ACTION_DEVICE_INFO_SETTINGS)) else openWirelessDebugging(ctx)
                            }) { Text("Mở gỡ lỗi không dây") }
                            Button(enabled = s.notif, onClick = {
                                // Quyen mang cuc bo (Android 17+) chi can de tim cong go loi khong day
                                if (android.os.Build.VERSION.SDK_INT >= 37) localNetLauncher.launch("android.permission.ACCESS_LOCAL_NETWORK")
                                else { PairingService.start(ctx); openWirelessDebugging(ctx) }
                            }) { Text("Bắt đầu ghép nối") }
                        }
                        if (pairState.isNotBlank()) Text("Trạng thái: ${pairStateVi(pairState)}", style = MaterialTheme.typography.bodySmall)
                    }
                }
            } else if (!shell.server && shell.message.isNotBlank()) {
                Text(shell.message, style = MaterialTheme.typography.bodySmall, color = Amber)
            }

            Spacer(Modifier.size(8.dp))
            Button(enabled = s.requiredDone, onClick = onDone, modifier = Modifier.fillMaxWidth()) {
                Text(if (s.requiredDone) "Xong, vào màn hình chính" else "Hoàn thành các bước trên để tiếp tục")
            }
        }
    }
}

private fun pairStateVi(s: String) = when (s) {
    "Dang tim dich vu ghep noi" -> "đang tìm dịch vụ ghép nối…"
    "Da thay dich vu ghep noi, nhap ma" -> "đã thấy dịch vụ ghép nối, hãy nhập mã trên thông báo"
    "Ghep noi that bai" -> "ghép nối thất bại, mở lại hộp thoại và nhập mã mới"
    "Hoan tat" -> "hoàn tất ✓"
    "Da ghep noi nhung chua ket noi duoc" -> "đã ghép nối nhưng chưa kết nối được"
    else -> s
}

@Composable
private fun Step(n: Int, title: String, done: Boolean, hint: String, actions: @Composable () -> Unit) {
    Card(Modifier.fillMaxWidth()) {
        Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                if (done) Icon(Icons.Filled.CheckCircle, "Xong", tint = Green, modifier = Modifier.size(22.dp))
                else Text("$n", fontWeight = FontWeight.Bold, color = MaterialTheme.colorScheme.primary, modifier = Modifier.width(22.dp))
                Spacer(Modifier.width(8.dp))
                Text(title, style = MaterialTheme.typography.titleMedium)
            }
            if (!done) {
                Text(hint, style = MaterialTheme.typography.bodySmall)
                actions()
            }
        }
    }
}

fun openSafe(ctx: Context, i: Intent): Boolean = try {
    ctx.startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); true
} catch (_: Exception) { false }

/** Mo tuy chon nha phat trien, danh dau muc Go loi khong day. */
fun openWirelessDebugging(ctx: Context) {
    val i = Intent(Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS)
        .putExtra(":settings:fragment_args_key", "toggle_adb_wireless")
        .putExtra(":settings:show_fragment_args", android.os.Bundle().apply { putString(":settings:fragment_args_key", "toggle_adb_wireless") })
    if (!openSafe(ctx, i)) openSafe(ctx, Intent(Settings.ACTION_SETTINGS))
}
