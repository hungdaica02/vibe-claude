package com.hung.thongbaonhanh

import android.app.ActivityManager
import android.app.Application
import android.app.NotificationChannel
import android.app.NotificationManager
import com.hung.thongbaonhanh.core.LogBook
import com.hung.thongbaonhanh.core.Prefs
import com.hung.thongbaonhanh.fcm.FcmMonitor
import com.hung.thongbaonhanh.opt.Optimizer
import com.hung.thongbaonhanh.shell.Shell
import org.conscrypt.Conscrypt
import java.security.Security

class App : Application() {
    override fun onCreate() {
        super.onCreate()
        // Conscrypt cho TLS 1.3 + exportKeyingMaterial (ghep noi ADB)
        runCatching { Security.insertProviderAt(Conscrypt.newProvider(), 1) }
        Prefs.init(this)
        LogBook.init(this)
        Shell.init(this)
        Optimizer.init(this)
        FcmMonitor.init(this)
        createChannels()
        logLastExit()
    }

    private fun createChannels() {
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(
            NotificationChannel(CH_KEEPER, "Dịch vụ nền", NotificationManager.IMPORTANCE_MIN).apply {
                description = "Thông báo thường trực để hệ thống không tắt app"
                setShowBadge(false)
            },
        )
        nm.createNotificationChannel(NotificationChannel(CH_PAIR, "Ghép nối", NotificationManager.IMPORTANCE_HIGH).apply { setShowBadge(false) })
        nm.createNotificationChannel(NotificationChannel(CH_ALERT, "Cảnh báo", NotificationManager.IMPORTANCE_DEFAULT))
    }

    /** Ghi ly do lan truoc app bi tat (he thong diet, crash, nguoi dung...). */
    private fun logLastExit() {
        runCatching {
            val am = getSystemService(ActivityManager::class.java)
            val last = am.getHistoricalProcessExitReasons(packageName, 0, 1).firstOrNull() ?: return
            val sp = getSharedPreferences("tbn", MODE_PRIVATE)
            if (sp.getLong("last_exit_ts", 0) == last.timestamp) return
            sp.edit().putLong("last_exit_ts", last.timestamp).apply()
            LogBook.log(
                "process_exit", "reason" to last.reason, "sub" to runCatching { last.javaClass.getMethod("getSubReason").invoke(last) }.getOrNull(),
                "desc" to last.description?.take(120), "importance" to last.importance, "at" to last.timestamp,
            )
        }
        LogBook.log("process_start", *LogBook.context())
    }

    companion object {
        const val CH_KEEPER = "keeper"
        const val CH_PAIR = "pairing"
        const val CH_ALERT = "alert"
    }
}
