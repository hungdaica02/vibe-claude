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
        if (!granted) openSafe(ctx, Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, ctx.packageName))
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

            Step(2, "Cho phép thông báo cho app này", s.notif,
                "Cần để nhập mã ghép nối ngay trên thông báo và để chạy nền ổn định.") {
                Button(onClick = { notifLauncher.launch(Manifest.permission.POST_NOTIFICATIONS) }) { Text("Cho phép") }
            }

            Step(3, "Bật tuỳ chọn nhà phát triển và gỡ lỗi không dây", s.devOptions && s.wirelessDebug,
                if (!s.devOptions) "Vào Thông tin điện thoại > Thông tin phiên bản, chạm 7 lần vào 'Phiên bản phần mềm' để bật tuỳ chọn nhà phát triển."
                else "Bật 'Gỡ lỗi không dây' (cần Wi-Fi). Khi máy hỏi, tích 'Luôn cho phép trên mạng này' để sau khi khởi động lại app tự kết nối được.") {
                if (!s.devOptions) Button(onClick = { openSafe(ctx, Intent(Settings.ACTION_DEVICE_INFO_SETTINGS)) }) { Text("Mở thông tin điện thoại") }
                else Button(onClick = { openWirelessDebugging(ctx) }) { Text("Mở gỡ lỗi không dây") }
            }

            Step(4, "Ghép nối bằng mã", s.paired && (shell.server || shell.adb),
                "1. Bấm 'Bắt đầu ghép nối'.\n2. Trong Gỡ lỗi không dây chọn 'Ghép nối thiết bị bằng mã ghép nối'.\n" +
                    "3. Kéo thanh thông báo xuống, bấm 'Nhập mã' trên thông báo của ThongBaoNhanh, nhập mã 6 số.\n" +
                    "Không cần ghép nối lại sau này.") {
                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Button(enabled = s.notif && s.wirelessDebug, onClick = {
                            PairingService.start(ctx)
                            openWirelessDebugging(ctx)
                        }) { Text("Bắt đầu ghép nối") }
                        if (s.paired) OutlinedButton(enabled = !busy, onClick = { vm.reconnect() }) { Text(if (busy) "Đang kết nối…" else "Kết nối lại") }
                    }
                    if (pairState.isNotBlank()) Text("Trạng thái: ${pairStateVi(pairState)}", style = MaterialTheme.typography.bodySmall)
                    if (s.paired && !(shell.server || shell.adb) && shell.message.isNotBlank())
                        Text(shell.message, style = MaterialTheme.typography.bodySmall, color = Amber)
                }
            }

            Step(5, "Bật tự khởi chạy và pin nền cho app này", s.selfAutostart,
                "OriginOS có thể tắt app chạy nền. Bật 'Tự khởi chạy' và cho phép 'Tiêu thụ điện nền cao' cho ThongBaoNhanh, rồi bấm 'Tôi đã bật'.") {
                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Button(onClick = { Vivo.openAutostart(ctx, ctx.packageName) }) { Text("Tự khởi chạy") }
                        OutlinedButton(onClick = { Vivo.openBackgroundPower(ctx, ctx.packageName) }) { Text("Pin nền") }
                    }
                    if (!s.selfAutostart) OutlinedButton(onClick = { vm.confirmSelfAutostart() }) { Text("Tôi đã bật") }
                }
            }

            Spacer(Modifier.size(8.dp))
            Button(enabled = s.requiredDone, onClick = onDone, modifier = Modifier.fillMaxWidth()) {
                Text(if (s.requiredDone) "Xong, vào màn hình chính" else "Hoàn thành bước 1, 2, 4 để tiếp tục")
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
