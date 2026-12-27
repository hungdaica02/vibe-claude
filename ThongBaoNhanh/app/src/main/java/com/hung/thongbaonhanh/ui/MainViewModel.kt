package com.hung.thongbaonhanh.ui

import android.app.Application
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.Settings
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.core.graphics.drawable.toBitmap
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.hung.thongbaonhanh.core.AppState
import com.hung.thongbaonhanh.core.LogBook
import com.hung.thongbaonhanh.core.Pkg
import com.hung.thongbaonhanh.core.Prefs
import com.hung.thongbaonhanh.fcm.FcmMonitor
import com.hung.thongbaonhanh.opt.Optimizer
import com.hung.thongbaonhanh.service.KeeperService
import com.hung.thongbaonhanh.shell.Shell
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

data class AppEntry(
    val pkg: String,
    val label: String,
    val icon: ImageBitmap?,
    val fcm: Boolean,
    val system: Boolean,
)

data class SetupState(
    val gms: Boolean = false,
    val notif: Boolean = false,
    val devOptions: Boolean = false,
    val wirelessDebug: Boolean = false,
    val paired: Boolean = false,
    val selfAutostart: Boolean = false,
) {
    val requiredDone get() = gms && notif && paired
}

class MainViewModel(app: Application) : AndroidViewModel(app) {
    private val ctx get() = getApplication<Application>()

    private val _entries = MutableStateFlow<List<AppEntry>>(emptyList())
    val entries: StateFlow<List<AppEntry>> = _entries
    private val _loading = MutableStateFlow(true)
    val loading: StateFlow<Boolean> = _loading
    private val _setup = MutableStateFlow(SetupState())
    val setup: StateFlow<SetupState> = _setup
    private val _busy = MutableStateFlow(false)
    val busy: StateFlow<Boolean> = _busy

    val apps = Prefs.apps
    val fcm = FcmMonitor.status
    val shell = Shell.status

    init {
        loadApps()
    }

    fun loadApps() {
        viewModelScope.launch(Dispatchers.IO) {
            _loading.value = true
            val pm = ctx.packageManager
            val fcmPkgs = pm.queryBroadcastReceivers(
                Intent("com.google.android.c2dm.intent.RECEIVE"),
                PackageManager.ResolveInfoFlags.of(PackageManager.MATCH_DISABLED_COMPONENTS.toLong()),
            ).mapNotNull { it.activityInfo?.packageName }.toSet()
            val exclude = Pkg.GOOGLE_CORE.toSet() + ctx.packageName
            val list = pm.getInstalledApplications(PackageManager.ApplicationInfoFlags.of(0))
                .filter { it.packageName !in exclude && Pkg.valid(it.packageName) }
                .filter { it.packageName in fcmPkgs || pm.getLaunchIntentForPackage(it.packageName) != null }
                .map { ai ->
                    AppEntry(
                        pkg = ai.packageName,
                        label = ai.loadLabel(pm).toString(),
                        icon = runCatching { ai.loadIcon(pm).toBitmap(96, 96).asImageBitmap() }.getOrNull(),
                        fcm = ai.packageName in fcmPkgs,
                        system = (ai.flags and ApplicationInfo.FLAG_SYSTEM) != 0,
                    )
                }
                .sortedWith(compareByDescending<AppEntry> { Prefs.app(it.pkg).enabled }.thenBy { it.label.lowercase() })
            _entries.value = list
            _loading.value = false
        }
    }

    fun refreshSetup() {
        viewModelScope.launch(Dispatchers.IO) {
            val cr = ctx.contentResolver
            val gmsOk = runCatching { ctx.packageManager.getApplicationInfo(Pkg.GMS, 0).enabled }.getOrDefault(false)
            val notif = ctx.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
            val dev = Settings.Global.getInt(cr, Settings.Global.DEVELOPMENT_SETTINGS_ENABLED, 0) == 1
            val wd = Settings.Global.getInt(cr, "adb_wifi_enabled", 0) == 1
            val selfAuto = Prefs.selfAutostartConfirmed
            _setup.value = SetupState(gmsOk, notif, dev, wd, Prefs.paired, selfAuto)
            Shell.refreshStatus()
        }
    }

    fun toggle(pkg: String, on: Boolean) {
        viewModelScope.launch { Optimizer.setEnabled(pkg, on) }
    }

    fun reapply(pkg: String) {
        viewModelScope.launch { Optimizer.process(pkg, "user_reapply") }
    }

    fun confirmAutostart(pkg: String) {
        val s = Prefs.app(pkg)
        Prefs.saveApp(s.copy(autostart = AppState.AUTOSTART_CONFIRMED))
        LogBook.log("autostart_confirmed", "pkg" to pkg)
    }

    fun confirmSelfAutostart() {
        Prefs.selfAutostartConfirmed = true
        LogBook.log("autostart_confirmed", "pkg" to "self")
        refreshSetup()
    }

    fun setFast(fast: Boolean) {
        Prefs.fastMode = fast
        LogBook.log("mode", "fast" to fast)
        KeeperService.scheduleAlarm(ctx)
    }

    fun checkNow() {
        viewModelScope.launch {
            _busy.value = true
            try {
                if (Prefs.paired) Shell.ensure("user")
                Optimizer.flushPending("user")
                FcmMonitor.check("user")
            } finally {
                _busy.value = false
            }
        }
    }

    fun reconnect() {
        viewModelScope.launch {
            _busy.value = true
            try {
                Shell.ensure("user_reconnect")
                if (Shell.available()) {
                    Optimizer.applyCore("user_reconnect")
                    Optimizer.flushPending("user_reconnect")
                }
            } finally {
                _busy.value = false
                refreshSetup()
            }
        }
    }

    fun finishSetup() {
        Prefs.setupDismissed = true
        KeeperService.start(ctx, "setup_done")
        viewModelScope.launch { if (Shell.available()) Optimizer.applyCore("setup_done") }
    }

    fun reportMissed(pkg: String, sent: String, received: String) {
        LogBook.log("missed_report", "pkg" to pkg, "sent" to sent, "received" to received.ifBlank { "khong_nhan" }, *LogBook.context(),
            "fcm" to FcmMonitor.status.value.state)
    }

    fun restoreEverything(done: (Boolean) -> Unit) {
        viewModelScope.launch {
            _busy.value = true
            val ok = try { Optimizer.restoreEverything() } finally { _busy.value = false }
            if (ok) {
                // Dung dich vu de khong tu ap dung lai; mo lai Thiet lap neu muon dung tiep
                KeeperService.stop(ctx)
                Prefs.setupDismissed = false
            }
            done(ok)
        }
    }

    // ---- Chan doan ----
    suspend fun portCheck() = FcmMonitor.portCheck()
    suspend fun rawDump() = FcmMonitor.freshDump()

    /** Thiet bi da dang ky voi Google chua (GSF Android ID co gia tri). Khong hien gia tri. */
    suspend fun gsfRegistered(): Boolean? = withContext(Dispatchers.IO) {
        runCatching {
            ctx.contentResolver.query(Uri.parse("content://com.google.android.gsf.gservices"), null, null, arrayOf("android_id"), null)?.use { c ->
                if (c.moveToFirst() && c.columnCount >= 2) !c.getString(1).isNullOrBlank() else false
            }
        }.getOrNull()
    }

    data class GmsPerms(val notGrantedPrivileged: List<String>, val notGrantedRuntime: List<String>)

    suspend fun gmsPermissions(): GmsPerms? = withContext(Dispatchers.IO) {
        runCatching {
            val pm = ctx.packageManager
            val pi = pm.getPackageInfo(Pkg.GMS, PackageManager.GET_PERMISSIONS)
            val req = pi.requestedPermissions ?: return@runCatching GmsPerms(emptyList(), emptyList())
            val flags = pi.requestedPermissionsFlags ?: IntArray(req.size)
            val priv = ArrayList<String>()
            val runtime = ArrayList<String>()
            req.forEachIndexed { i, p ->
                if (flags[i] and android.content.pm.PackageInfo.REQUESTED_PERMISSION_GRANTED != 0) return@forEachIndexed
                val info = runCatching { pm.getPermissionInfo(p, 0) }.getOrNull() ?: return@forEachIndexed
                val base = info.protection
                val privileged = info.protectionFlags and android.content.pm.PermissionInfo.PROTECTION_FLAG_PRIVILEGED != 0
                when {
                    base == android.content.pm.PermissionInfo.PROTECTION_DANGEROUS -> runtime += p.substringAfterLast('.')
                    privileged -> priv += p.removePrefix("android.permission.")
                }
            }
            GmsPerms(priv.sorted(), runtime.sorted())
        }.getOrNull()
    }
}
