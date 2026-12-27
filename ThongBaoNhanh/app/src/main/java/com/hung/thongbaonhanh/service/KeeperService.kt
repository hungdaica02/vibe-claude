package com.hung.thongbaonhanh.service

import android.app.AlarmManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.SystemClock
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import com.hung.thongbaonhanh.App
import com.hung.thongbaonhanh.R
import com.hung.thongbaonhanh.core.LogBook
import com.hung.thongbaonhanh.core.Prefs
import com.hung.thongbaonhanh.fcm.FcmMonitor
import com.hung.thongbaonhanh.opt.Optimizer
import com.hung.thongbaonhanh.shell.Shell
import com.hung.thongbaonhanh.ui.MainActivity
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

/**
 * Dich vu nen (foreground, thong bao muc thap). Khong giu wake lock.
 * Phan ung theo su kien: doi mang, mo man hinh, thoat Doze, khoi dong may; kiem tra du phong
 * bang alarm 30 phut (Can bang) hoac 15 phut (Nhanh toi da).
 */
class KeeperService : Service() {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    private val runLock = Mutex()
    private var netDebounce: Job? = null
    private var lastWifi: Boolean? = null
    private var lastEnsure = 0L

    override fun onBind(intent: Intent?): IBinder? = null

    private val sysReceiver = object : BroadcastReceiver() {
        override fun onReceive(c: Context, i: Intent) {
            when (i.action) {
                Intent.ACTION_SCREEN_ON -> event("screen_on")
                PowerManager.ACTION_DEVICE_IDLE_MODE_CHANGED -> {
                    val idle = getSystemService(PowerManager::class.java).isDeviceIdleMode
                    LogBook.log(if (idle) "doze_enter" else "doze_exit", "bat" to LogBook.batteryPct(c))
                    if (!idle) event("doze_exit")
                }
            }
        }
    }

    private val netCb = object : ConnectivityManager.NetworkCallback() {
        override fun onAvailable(network: Network) = netChanged()
        override fun onLost(network: Network) = netChanged()
        override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) {
            val wifi = caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)
            if (wifi != lastWifi) netChanged()
        }
    }

    private fun netChanged() {
        netDebounce?.cancel()
        netDebounce = scope.launch {
            delay(4_000) // gom nhieu su kien mang lien tiep
            val wifi = LogBook.isWifi(this@KeeperService)
            val prev = lastWifi
            lastWifi = wifi
            LogBook.log("net_change", "net" to LogBook.netType(this@KeeperService), "wifi" to wifi)
            if (prev != null || wifi) runEvent("net_change")
        }
    }

    override fun onCreate() {
        super.onCreate()
        instance = this
        ServiceCompat.startForeground(this, NOTIF_ID, buildNotif(), ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        val f = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(PowerManager.ACTION_DEVICE_IDLE_MODE_CHANGED)
        }
        ContextCompat.registerReceiver(this, sysReceiver, f, ContextCompat.RECEIVER_NOT_EXPORTED)
        getSystemService(ConnectivityManager::class.java).registerDefaultNetworkCallback(netCb)
        lastWifi = LogBook.isWifi(this)
        // Cap nhat thong bao thuong truc khi trang thai doi
        scope.launch { FcmMonitor.status.collect { updateNotif() } }
        scope.launch { Shell.status.collect { updateNotif() } }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val reason = intent?.getStringExtra(EXTRA_REASON) ?: "restart"
        if (intent == null) LogBook.log("service_restarted_by_system")
        event(reason)
        return START_STICKY
    }

    private fun event(reason: String) {
        scope.launch { runEvent(reason) }
    }

    private suspend fun runEvent(reason: String) {
        scheduleAlarm(this)
        if (!runLock.tryLock()) return // dang chay mot luot kiem tra
        try {
            // 1. Shell: neu mat va co Wi-Fi thi ket noi lai (sau reboot, sau khi bi diet)
            val hadShell = Shell.pingServer()
            val now = System.currentTimeMillis()
            val urgent = reason in setOf("boot", "net_change", "user", "app_open", "pairing", "setup_done", "app_updated")
            if (!hadShell && Prefs.paired && (urgent || now - lastEnsure > 120_000)) {
                lastEnsure = now
                Shell.ensure(reason)
            } else Shell.refreshStatus()
            val haveShell = Shell.available()
            // Kich ban khoi phuc khi go app: gui lai cho tien trinh nen (bat buoc neu vua khoi dong lai)
            if (haveShell && Shell.pingServer()) Optimizer.syncRestore(force = !hadShell)

            // 2. Hang doi va kiem tra lai cau hinh
            if (haveShell) {
                Optimizer.flushPending(reason)
                val fpChanged = Prefs.lastFingerprint != Build.FINGERPRINT
                if (fpChanged) {
                    LogBook.log("system_updated", "from" to Prefs.lastFingerprint, "to" to Build.FINGERPRINT)
                }
                val due = System.currentTimeMillis() - Prefs.lastFullVerify > 6 * 3600_000L
                if (due) {
                    LogBook.log("battery_usage", "app_cpu_ms" to android.os.Process.getElapsedCpuTime(), *LogBook.context())
                }
                if (fpChanged || due || reason == "boot" || (!hadShell && reason != "alarm")) {
                    Optimizer.verifyAll(reason)
                    Prefs.lastFingerprint = Build.FINGERPRINT
                }
            }

            if (haveShell) Optimizer.refreshFastBuckets()

            // 3. FCM
            FcmMonitor.check(reason)
            LogBook.snapshot(force = reason == "boot" || reason == "user")
        } catch (e: Throwable) {
            LogBook.log("event_error", "reason" to reason, "err" to "${e.javaClass.simpleName}: ${e.message}")
        } finally {
            runLock.unlock()
        }
    }

    private fun buildNotif() = NotificationCompat.Builder(this, App.CH_KEEPER)
        .setSmallIcon(R.drawable.ic_stat)
        .setContentTitle("Đang giữ kết nối thông báo")
        .setContentText(statusLine())
        .setPriority(NotificationCompat.PRIORITY_MIN)
        .setOngoing(true)
        .setShowWhen(false)
        .setContentIntent(PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE))
        .build()

    private fun statusLine(): String {
        val f = when (FcmMonitor.status.value.state) {
            FcmMonitor.CONNECTED -> "FCM: đã kết nối"
            FcmMonitor.DISCONNECTED -> "FCM: mất kết nối"
            else -> "FCM: chưa rõ"
        }
        val s = if (Shell.status.value.server) "Shell: OK" else if (Shell.status.value.adb) "Shell: ADB" else "Shell: chờ Wi-Fi"
        return "$f · $s"
    }

    private fun updateNotif() {
        runCatching { NotificationManagerCompat.from(this).notify(NOTIF_ID, buildNotif()) }
    }

    override fun onDestroy() {
        instance = null
        runCatching { unregisterReceiver(sysReceiver) }
        runCatching { getSystemService(ConnectivityManager::class.java).unregisterNetworkCallback(netCb) }
        scope.cancel()
        LogBook.log("service_destroyed")
        super.onDestroy()
    }

    companion object {
        private const val NOTIF_ID = 10
        const val EXTRA_REASON = "reason"
        @Volatile var instance: KeeperService? = null

        fun start(ctx: Context, reason: String) {
            val i = Intent(ctx, KeeperService::class.java).putExtra(EXTRA_REASON, reason)
            try {
                ctx.startForegroundService(i)
            } catch (e: Exception) {
                LogBook.log("service_start_fail", "reason" to reason, "err" to e.javaClass.simpleName)
            }
        }

        fun stop(ctx: Context) {
            ctx.stopService(Intent(ctx, KeeperService::class.java))
            cancelAlarm(ctx)
        }

        /** Goi tu alarm: neu dich vu dang chay thi xu ly truc tiep. */
        fun onAlarm(ctx: Context) {
            val s = instance
            if (s != null) s.event("alarm") else start(ctx, "alarm")
        }

        private fun alarmIntent(ctx: Context) = PendingIntent.getBroadcast(
            ctx, 0, Intent(ctx, AlarmReceiver::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

        fun scheduleAlarm(ctx: Context) {
            val minutes = if (Prefs.fastMode) 15L else 30L
            val am = ctx.getSystemService(AlarmManager::class.java)
            am.setAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, SystemClock.elapsedRealtime() + minutes * 60_000, alarmIntent(ctx))
        }

        fun cancelAlarm(ctx: Context) {
            ctx.getSystemService(AlarmManager::class.java).cancel(alarmIntent(ctx))
        }
    }
}
