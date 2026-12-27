package com.hung.thongbaonhanh.ui

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Intent
import android.provider.Settings
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Card
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.hung.thongbaonhanh.core.LogBook
import com.hung.thongbaonhanh.core.Pkg
import com.hung.thongbaonhanh.core.StepResult
import com.hung.thongbaonhanh.opt.Optimizer
import kotlinx.coroutines.launch

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun DiagScreen(vm: MainViewModel, onBack: () -> Unit) {
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    val shell by vm.shell.collectAsState()
    val fcm by vm.fcm.collectAsState()
    val busy by vm.busy.collectAsState()
    var gsf by remember { mutableStateOf<Boolean?>(null) }
    var perms by remember { mutableStateOf<MainViewModel.GmsPerms?>(null) }
    var ports by remember { mutableStateOf<Map<Int, String>?>(null) }
    var dump by remember { mutableStateOf<String?>(null) }
    var confirmRestore by remember { mutableStateOf(false) }
    var restoreMsg by remember { mutableStateOf<String?>(null) }
    var core by remember { mutableStateOf(Optimizer.coreSteps()) }
    val info = remember { LogBook.deviceInfo(ctx) }

    LaunchedEffect(Unit) {
        gsf = vm.gsfRegistered()
        perms = vm.gmsPermissions()
    }

    Scaffold(topBar = {
        TopAppBar(title = { Text("Chẩn đoán") }, navigationIcon = { IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, "Quay lại") } })
    }) { pad ->
        Column(
            Modifier.fillMaxSize().padding(pad).verticalScroll(rememberScrollState()).padding(12.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Section("Thiết bị") {
                Line("App", info.optString("app"))
                Line("Android", info.optString("android"))
                Line("OriginOS", info.optString("originos"))
                Line("Máy", info.optString("model"))
            }

            Section("Kết nối shell") {
                Line("Shell nền", if (shell.server) "đang chạy" else "không chạy")
                Line("ADB", if (shell.adb) "đã kết nối" else "chưa kết nối")
                Line("Ghép nối", if (shell.paired) "đã ghép nối" else "chưa")
                if (shell.message.isNotBlank()) Text(shell.message, style = MaterialTheme.typography.bodySmall, color = Amber)
                OutlinedButton(enabled = !busy, onClick = { vm.reconnect(); core = Optimizer.coreSteps() }) { Text(if (busy) "Đang kết nối…" else "Kết nối lại / áp dụng lại") }
            }

            Section("Google") {
                Line("Play services", info.optString("gms"))
                Line("Services Framework", info.optString("gsf"))
                Line("Play Store", info.optString("vending"))
                Line("Đã đăng ký thiết bị (GSF ID)", when (gsf) { true -> "có"; false -> "KHÔNG – FCM sẽ không hoạt động"; null -> "không đọc được" })
                Line("FCM", "${fcm.state} · ${fcm.via}")
                if (fcm.detail.isNotBlank()) Text(fcm.detail, style = MaterialTheme.typography.bodySmall, fontFamily = FontFamily.Monospace)
                Line("Tiến trình gms.persistent", when (fcm.persistentAlive) { true -> "đang chạy"; false -> "KHÔNG chạy"; null -> "chưa rõ" })
                perms?.let { p ->
                    Text("Quyền đặc quyền GMS không được cấp (ROM nội địa không cấp, không root thì không cấp được): ${p.notGrantedPrivileged.size}",
                        style = MaterialTheme.typography.bodySmall)
                    if (p.notGrantedPrivileged.isNotEmpty())
                        Text(p.notGrantedPrivileged.joinToString(", "), style = MaterialTheme.typography.bodySmall, color = Gray, fontSize = 11.sp)
                    if (p.notGrantedRuntime.isNotEmpty())
                        Text("Quyền runtime GMS chưa cấp (không tự cấp vì liên quan riêng tư): ${p.notGrantedRuntime.joinToString(", ")}",
                            style = MaterialTheme.typography.bodySmall, color = Gray, fontSize = 11.sp)
                }
                Text("Tối ưu cho bộ Google và app này:", style = MaterialTheme.typography.titleSmall)
                if (core.isEmpty()) Text("Chưa áp dụng (cần kết nối shell).", style = MaterialTheme.typography.bodySmall)
                core.forEach { (pkg, steps) ->
                    val bad = steps.filter { it.result == StepResult.BLOCKED || it.result == StepResult.FAILED }
                    Line(shortPkg(pkg, ctx.packageName), if (bad.isEmpty()) "✓ đủ ${steps.count { it.result == StepResult.OK }} mục"
                    else "bị chặn: " + bad.joinToString { stepLabel(it.step) })
                }
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedButton(onClick = { scope.launch { ports = null; ports = vm.portCheck() } }) { Text("Kiểm tra mạng FCM") }
                    OutlinedButton(onClick = { scope.launch { dump = "Đang đọc…"; dump = vm.rawDump() } }) { Text("Xem dump FCM") }
                }
                ports?.let { Text("mtalk.google.com:5228 → ${it[5228]}\nmtalk.google.com:443 → ${it[443]}", style = MaterialTheme.typography.bodySmall, fontFamily = FontFamily.Monospace) }
            }

            Section("Thông báo của OriginOS") {
                Text("OriginOS có thể tự xếp thông báo vào nhóm 'không quan trọng' hoặc gộp im lặng, trông như nhận trễ dù đã nhận. Kiểm tra trong cài đặt thông báo.",
                    style = MaterialTheme.typography.bodySmall)
                OutlinedButton(onClick = { openSafe(ctx, Intent("android.settings.NOTIFICATION_SETTINGS")) || openSafe(ctx, Intent(Settings.ACTION_SETTINGS)) }) {
                    Text("Mở cài đặt thông báo")
                }
            }

            Section("Gỡ bỏ") {
                Text("Trả lại toàn bộ cài đặt như cũ cho mọi app và bộ Google (dùng trước khi gỡ app).", style = MaterialTheme.typography.bodySmall)
                OutlinedButton(enabled = !busy, onClick = { confirmRestore = true }) { Text("Gỡ toàn bộ tối ưu") }
                restoreMsg?.let { Text(it, style = MaterialTheme.typography.bodySmall) }
            }

            Section("Log gần đây") {
                val lines = remember { LogBook.recent(60).reversed() }
                SelectionContainer {
                    Text(lines.joinToString("\n"), fontFamily = FontFamily.Monospace, fontSize = 10.sp, modifier = Modifier.horizontalScroll(rememberScrollState()))
                }
            }
        }
    }

    dump?.let { d ->
        AlertDialog(
            onDismissRequest = { dump = null },
            title = { Text("Dump GcmService") },
            text = {
                SelectionContainer {
                    Text(d, fontFamily = FontFamily.Monospace, fontSize = 10.sp, modifier = Modifier.heightIn(max = 420.dp).verticalScroll(rememberScrollState()))
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    ctx.getSystemService(ClipboardManager::class.java).setPrimaryClip(ClipData.newPlainText("gcm", d))
                }) { Text("Sao chép") }
            },
            dismissButton = { TextButton(onClick = { dump = null }) { Text("Đóng") } },
        )
    }
    if (confirmRestore) {
        AlertDialog(
            onDismissRequest = { confirmRestore = false },
            title = { Text("Gỡ toàn bộ tối ưu?") },
            text = { Text("Mọi app sẽ bị tắt tối ưu và cài đặt trở về như trước khi dùng ThongBaoNhanh.") },
            confirmButton = {
                TextButton(onClick = {
                    confirmRestore = false
                    vm.restoreEverything { ok ->
                        restoreMsg = if (ok) "Đã trả lại cài đặt cũ." else "Chưa làm được: cần kết nối shell (bật Wi-Fi)."
                        core = Optimizer.coreSteps()
                    }
                }) { Text("Gỡ") }
            },
            dismissButton = { TextButton(onClick = { confirmRestore = false }) { Text("Huỷ") } },
        )
    }
}

private fun shortPkg(p: String, me: String) = when (p) {
    Pkg.GMS -> "Play services"; Pkg.GSF -> "Services Framework"; Pkg.VENDING -> "Play Store"; me -> "App này"; else -> p
}

@Composable
private fun Section(title: String, content: @Composable () -> Unit) {
    Card(Modifier.fillMaxWidth()) {
        Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(title, style = MaterialTheme.typography.titleMedium)
            content()
        }
    }
}

@Composable
private fun Line(k: String, v: String) {
    Row(Modifier.fillMaxWidth()) {
        Text(k, style = MaterialTheme.typography.bodyMedium, modifier = Modifier.weight(1f))
        Text(v, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.primary, modifier = Modifier.weight(1.2f))
    }
}
