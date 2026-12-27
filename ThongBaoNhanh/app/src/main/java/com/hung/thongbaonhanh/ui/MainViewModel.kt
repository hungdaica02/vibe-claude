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
    val shellOk: Boolean = false,
    val selfAutostart: Boolean = false,
) {
    val requiredDone get() = gms && notif && (paired || shellOk)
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
            val gmsOk = runCatching { ctx.packageManager.getApplicationInfo(Pkg.GMS, 0).enabled }.getOrDefault(false)
            val notif = ctx.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
            val cr = ctx.contentResolver
            val dev = Settings.Global.getInt(cr, Settings.Global.DEVELOPMENT_SETTINGS_ENABLED, 0) == 1
            val wd = Settings.Global.getInt(cr, "adb_wifi_enabled", 0) == 1
            Shell.refreshStatus()
            _setup.value = SetupState(gmsOk, notif, dev, wd, Prefs.paired, Shell.status.value.server, Prefs.selfAutostartConfirmed)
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

    fun setFast(pkg: String, fast: Boolean) {
        viewModelScope.launch {
            Optimizer.setFast(pkg, fast)
            KeeperService.scheduleAlarm(ctx)
        }
    }

    fun checkNow() {
        viewModelScope.launch {
            _busy.value = true
            try {
                Shell.ensure("user")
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
}
