package com.hung.thongbaonhanh.ui

import androidx.compose.foundation.Image
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ExposedDropdownMenuBox
import androidx.compose.material3.ExposedDropdownMenuDefaults
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ExposedDropdownMenuAnchorType
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.hung.thongbaonhanh.core.AppState
import com.hung.thongbaonhanh.core.LogBook
import com.hung.thongbaonhanh.core.Prefs
import com.hung.thongbaonhanh.core.StepResult
import com.hung.thongbaonhanh.fcm.FcmMonitor
import com.hung.thongbaonhanh.opt.Optimizer
import com.hung.thongbaonhanh.opt.Vivo
import kotlinx.coroutines.delay
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun HomeScreen(vm: MainViewModel, onSetup: () -> Unit, onDiag: () -> Unit) {
    val ctx = LocalContext.current
    val entries by vm.entries.collectAsState()
    val loading by vm.loading.collectAsState()
    val states by vm.apps.collectAsState()
    var query by remember { mutableStateOf("") }
    var showAll by remember { mutableStateOf(false) }
    var detail by remember { mutableStateOf<AppEntry?>(null) }
    var showMissed by remember { mutableStateOf(false) }

    Scaffold(topBar = {
        TopAppBar(
            title = { Text("Thông báo nhanh") },
            actions = {
                IconButton(onClick = onDiag) { Icon(Icons.Filled.Info, "Chẩn đoán") }
                IconButton(onClick = onSetup) { Icon(Icons.Filled.Settings, "Thiết lập") }
            },
        )
    }) { pad ->
        Column(Modifier.fillMaxSize().padding(pad)) {
            StatusCard(vm)

            OutlinedTextField(
                value = query, onValueChange = { query = it },
                leadingIcon = { Icon(Icons.Filled.Search, null) },
                placeholder = { Text("Tìm app") }, singleLine = true,
                modifier = Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 4.dp),
            )
            Row(Modifier.padding(horizontal = 12.dp), verticalAlignment = Alignment.CenterVertically) {
                FilterChip(selected = showAll, onClick = { showAll = !showAll }, label = { Text("Hiện tất cả app") })
                Spacer(Modifier.weight(1f))
                val n = states.values.count { it.enabled }
                Text("Đang bật: $n", style = MaterialTheme.typography.labelMedium)
            }

            val q = query.trim().lowercase()
            val list = entries.filter { (showAll || it.fcm || states[it.pkg]?.enabled == true) }
                .filter { q.isEmpty() || it.label.lowercase().contains(q) || it.pkg.contains(q) }

            Box(Modifier.weight(1f)) {
                if (loading) CircularProgressIndicator(Modifier.align(Alignment.Center))
                LazyColumn {
                    items(list, key = { it.pkg }) { e ->
                        AppRow(e, states[e.pkg], onToggle = { vm.toggle(e.pkg, it) }, onClick = { detail = e })
                        HorizontalDivider()
                    }
                }
            }

            Row(Modifier.fillMaxWidth().padding(12.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedButton(onClick = { showMissed = true }, modifier = Modifier.weight(1f)) { Text("Bị mất thông báo") }
                Button(onClick = {
                    runCatching { ctx.startActivity(android.content.Intent.createChooser(LogBook.exportIntent(ctx), "Xuất log")) }
                }, modifier = Modifier.weight(1f)) { Text("Xuất log") }
            }
        }
    }

    detail?.let { e -> AppDetailDialog(vm, e, states[e.pkg] ?: AppState(e.pkg)) { detail = null } }
    if (showMissed) MissedDialog(vm, entries, states) { showMissed = false }
}

@Composable
private fun StatusCard(vm: MainViewModel) {
    val fcm by vm.fcm.collectAsState()
    val shell by vm.shell.collectAsState()
    val busy by vm.busy.collectAsState()
    var tick by remember { mutableStateOf(0) }
    LaunchedEffect(Unit) { while (true) { delay(30_000); tick++ } }
    var fast by remember { mutableStateOf(Prefs.fastMode) }

    Card(Modifier.fillMaxWidth().padding(12.dp)) {
        Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("FCM:", style = MaterialTheme.typography.titleSmall)
                Spacer(Modifier.width(8.dp))
                when (fcm.state) {
                    FcmMonitor.CONNECTED -> Chip("Đã kết nối", Green)
                    FcmMonitor.DISCONNECTED -> Chip("Mất kết nối", Red)
                    else -> Chip("Chưa rõ", Gray)
                }
                Spacer(Modifier.width(8.dp))
                key(tick) { Text(if (fcm.since > 0) duration(fcm.since) else "", style = MaterialTheme.typography.bodySmall) }
                Spacer(Modifier.weight(1f))
                if (busy) CircularProgressIndicator(Modifier.size(20.dp), strokeWidth = 2.dp)
                else IconButton(onClick = { vm.checkNow() }, modifier = Modifier.size(28.dp)) { Icon(Icons.Filled.Refresh, "Kiểm tra ngay") }
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("ADB:", style = MaterialTheme.typography.titleSmall)
                Spacer(Modifier.width(8.dp))
                when {
                    shell.server -> Chip("Shell nền đang chạy", Green)
                    shell.adb -> Chip("Đã kết nối ADB", Green)
                    !shell.paired -> Chip("Chưa ghép nối", Red)
                    else -> Chip("Chờ Wi-Fi", Amber)
                }
            }
            if (fcm.lastCheck > 0) key(tick) { Text("Kiểm tra lần cuối: ${ago(fcm.lastCheck)}", style = MaterialTheme.typography.bodySmall) }
            SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
                SegmentedButton(selected = !fast, onClick = { fast = false; vm.setFast(false) }, shape = SegmentedButtonDefaults.itemShape(0, 2)) { Text("Cân bằng") }
                SegmentedButton(selected = fast, onClick = { fast = true; vm.setFast(true) }, shape = SegmentedButtonDefaults.itemShape(1, 2)) { Text("Nhanh tối đa") }
            }
        }
    }
}

@Composable
private fun key(@Suppress("UNUSED_PARAMETER") k: Any, content: @Composable () -> Unit) = androidx.compose.runtime.key(k) { content() }

@Composable
private fun AppRow(e: AppEntry, s: AppState?, onToggle: (Boolean) -> Unit, onClick: () -> Unit) {
    val ctx = LocalContext.current
    Row(
        Modifier.fillMaxWidth().clickable(onClick = onClick).padding(horizontal = 12.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (e.icon != null) Image(e.icon, null, Modifier.size(40.dp)) else Spacer(Modifier.size(40.dp))
        Spacer(Modifier.width(12.dp))
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(e.label, style = MaterialTheme.typography.bodyLarge, maxLines = 1, overflow = TextOverflow.Ellipsis)
            if (s != null && s.enabled) {
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                    when (s.status) {
                        AppState.OK -> Chip("Đã tối ưu", Green)
                        AppState.PENDING -> Chip("Đang chờ Wi-Fi", Amber)
                        AppState.APPLYING -> Chip("Đang áp dụng…", Gray)
                        AppState.ERROR -> Chip("Lỗi", Red)
                    }
                    if (needsAutostart(s)) {
                        Text(
                            "Cần bật tự khởi chạy ›", color = Amber, style = MaterialTheme.typography.labelMedium,
                            modifier = Modifier.clickable { Vivo.openAutostart(ctx, e.pkg) },
                        )
                    }
                }
            } else if (!e.fcm) {
                Text("Không khai báo FCM", style = MaterialTheme.typography.labelSmall, color = Gray)
            }
        }
        Switch(checked = s?.enabled == true, onCheckedChange = onToggle)
    }
}

private fun needsAutostart(s: AppState) = s.enabled && s.autostart != AppState.AUTOSTART_ON && s.autostart != AppState.AUTOSTART_CONFIRMED

@Composable
private fun AppDetailDialog(vm: MainViewModel, e: AppEntry, s: AppState, onClose: () -> Unit) {
    val ctx = LocalContext.current
    AlertDialog(
        onDismissRequest = onClose,
        title = { Text(e.label) },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(e.pkg, style = MaterialTheme.typography.bodySmall, color = Gray)
                if (!s.enabled) Text("Chưa bật tối ưu cho app này.")
                s.steps.forEach { st ->
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        val (txt, c) = when (st.result) {
                            StepResult.OK -> "✓" to Green
                            StepResult.SKIPPED -> "–" to Gray
                            StepResult.BLOCKED -> "Bị chặn" to Red
                            else -> "Lỗi" to Red
                        }
                        Chip(txt, c)
                        Spacer(Modifier.width(8.dp))
                        Column {
                            Text(stepLabel(st.step), style = MaterialTheme.typography.bodyMedium)
                            if (st.detail.isNotBlank()) Text(stepDetailVi(st.detail), style = MaterialTheme.typography.bodySmall, color = Gray)
                        }
                    }
                }
                if (s.enabled) {
                    HorizontalDivider()
                    Text("Tự khởi chạy (vivo): " + when (s.autostart) {
                        AppState.AUTOSTART_ON -> "đã bật"
                        AppState.AUTOSTART_CONFIRMED -> "bạn đã xác nhận bật"
                        AppState.AUTOSTART_OFF -> "đang tắt"
                        else -> "chưa rõ (ROM không cho đọc bằng lệnh)"
                    }, style = MaterialTheme.typography.bodyMedium)
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        OutlinedButton(onClick = { Vivo.openAutostart(ctx, e.pkg) }) { Text("Mở tự khởi chạy") }
                        if (needsAutostart(s)) TextButton(onClick = { vm.confirmAutostart(e.pkg) }) { Text("Tôi đã bật") }
                    }
                }
            }
        },
        confirmButton = { TextButton(onClick = onClose) { Text("Đóng") } },
        dismissButton = { if (s.enabled) TextButton(onClick = { vm.reapply(e.pkg) }) { Text("Áp dụng lại") } },
    )
}

fun stepLabel(step: String) = when (step) {
    Optimizer.S_DOZE -> "Miễn Doze (whitelist)"
    Optimizer.S_RIB -> "Cho chạy nền (RUN_IN_BACKGROUND)"
    Optimizer.S_RAIB -> "Cho chạy nền (RUN_ANY_IN_BACKGROUND)"
    Optimizer.S_NOTIF -> "Quyền thông báo"
    Optimizer.S_BUCKET -> "Standby bucket = active"
    Optimizer.S_DATASAVER -> "Miễn Tiết kiệm dữ liệu"
    Optimizer.S_AUTOREVOKE -> "Không tự thu hồi quyền khi ít dùng"
    Optimizer.S_HIBERNATE -> "Không cho ngủ đông"
    Optimizer.S_AUTOSTART -> "Tự khởi chạy (vivo)"
    "pkg" -> "Gói ứng dụng"
    else -> step
}

fun stepDetailVi(d: String) = when {
    d == "da co san cua he thong" -> "đã có sẵn của hệ thống"
    d == "khong doc duoc danh sach" || d == "khong doc duoc" -> "không đọc được"
    d == "app khong khai bao" -> "app không khai báo quyền này"
    d == "ROM khong ho tro lenh" -> "ROM không hỗ trợ lệnh"
    d.startsWith("khong dat duoc bang lenh") -> "không đặt được bằng lệnh, hãy mở màn hình cài đặt"
    d.startsWith("ROM tra ve") -> "chưa đặt bằng lệnh (đang xác minh), hãy mở màn hình cài đặt"
    d == "mo man hinh cai dat" -> "hãy mở màn hình cài đặt"
    d == "dat bang lenh" -> "đã đặt bằng lệnh"
    d == "khong tim thay goi" -> "không tìm thấy gói"
    d.startsWith("doc lai:") -> "đọc lại: " + d.removePrefix("doc lai:").trim()
    else -> d
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun MissedDialog(vm: MainViewModel, entries: List<AppEntry>, states: Map<String, AppState>, onClose: () -> Unit) {
    val enabled = entries.filter { states[it.pkg]?.enabled == true }.ifEmpty { entries.filter { it.fcm } }
    var pick by remember { mutableStateOf(enabled.firstOrNull()) }
    var expanded by remember { mutableStateOf(false) }
    val now = SimpleDateFormat("HH:mm", Locale.US).format(Date())
    var sent by remember { mutableStateOf(now) }
    var recv by remember { mutableStateOf("") }
    var done by remember { mutableStateOf(false) }

    AlertDialog(
        onDismissRequest = onClose,
        title = { Text("Báo bị mất thông báo") },
        text = {
            if (done) Text("Đã ghi vào log. Khi xuất log, báo cáo này sẽ đi kèm.")
            else Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                ExposedDropdownMenuBox(expanded = expanded, onExpandedChange = { expanded = it }) {
                    OutlinedTextField(
                        value = pick?.label ?: "", onValueChange = {}, readOnly = true, label = { Text("App") },
                        trailingIcon = { ExposedDropdownMenuDefaults.TrailingIcon(expanded) },
                        modifier = Modifier.menuAnchor(ExposedDropdownMenuAnchorType.PrimaryNotEditable).fillMaxWidth(),
                    )
                    ExposedDropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
                        enabled.forEach { e -> DropdownMenuItem(text = { Text(e.label) }, onClick = { pick = e; expanded = false }) }
                    }
                }
                OutlinedTextField(sent, { sent = it }, label = { Text("Giờ gửi (HH:mm)") }, singleLine = true)
                OutlinedTextField(recv, { recv = it }, label = { Text("Giờ nhận (để trống nếu không nhận)") }, singleLine = true)
                Text("Không ghi nội dung tin nhắn hay tên người gửi.", style = MaterialTheme.typography.bodySmall, color = Gray)
            }
        },
        confirmButton = {
            if (done) TextButton(onClick = onClose) { Text("Đóng") }
            else TextButton(enabled = pick != null, onClick = {
                vm.reportMissed(pick!!.pkg, sent.trim(), recv.trim()); done = true
            }) { Text("Ghi lại") }
        },
        dismissButton = { if (!done) TextButton(onClick = onClose) { Text("Huỷ") } },
    )
}
