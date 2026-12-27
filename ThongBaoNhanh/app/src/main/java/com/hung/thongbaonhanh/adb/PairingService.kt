package com.hung.thongbaonhanh.adb

import android.app.Notification
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.RemoteInput
import androidx.core.app.ServiceCompat
import com.hung.thongbaonhanh.App
import com.hung.thongbaonhanh.R
import com.hung.thongbaonhanh.core.LogBook
import com.hung.thongbaonhanh.opt.Optimizer
import com.hung.thongbaonhanh.service.KeeperService
import com.hung.thongbaonhanh.shell.Shell
import com.hung.thongbaonhanh.ui.MainActivity
import io.github.muntashirakon.adb.android.AdbMdns
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch

/**
 * Ghep noi go loi khong day: tim cong ghep noi bang mDNS, nguoi dung nhap ma 6 so
 * ngay tren thong bao (o tra loi), roi ket noi va khoi dong shell nen.
 * Ma ghep noi khong duoc ghi log hay luu lai.
 */
class PairingService : Service() {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private var mdns: AdbMdns? = null
    @Volatile private var host: String? = null
    @Volatile private var port: Int = -1
    private var timeoutJob: Job? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> { finish(); return START_NOT_STICKY }
            ACTION_REPLY -> {
                val code = RemoteInput.getResultsFromIntent(intent)?.getCharSequence(KEY_CODE)?.toString()?.trim()
                handleCode(code)
                return START_NOT_STICKY
            }
        }
        ServiceCompat.startForeground(this, NOTIF_ID, build("Đang tìm dịch vụ ghép nối…", "Mở Gỡ lỗi không dây > Ghép nối thiết bị bằng mã ghép nối, rồi bấm Nhập mã ở đây và nhập mã 6 số."), ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        _state.value = "Dang tim dich vu ghep noi"
        startDiscovery()
        timeoutJob?.cancel()
        timeoutJob = scope.launch { delay(10 * 60_000); finish() }
        return START_NOT_STICKY
    }

    private fun startDiscovery() {
        if (mdns?.isRunning == true) return
        mdns = AdbMdns(this, AdbMdns.SERVICE_TYPE_TLS_PAIRING) { addr, p ->
            if (addr != null && p > 0) {
                host = addr.hostAddress
                port = p
                _state.value = "Da thay dich vu ghep noi, nhap ma"
                notify(build("Đã thấy dịch vụ ghép nối", "Bấm Nhập mã và nhập mã 6 số đang hiện trong Cài đặt."))
            }
        }.also { it.start() }
    }

    private fun handleCode(code: String?) {
        if (code == null || !Regex("^\\d{6}$").matches(code)) {
            notify(build("Mã không hợp lệ", "Mã ghép nối gồm 6 chữ số. Nhập lại."))
            return
        }
        scope.launch {
            val h = host
            val p = port
            if (h == null || p <= 0) {
                notify(build("Chưa thấy dịch vụ ghép nối", "Hãy mở hộp thoại 'Ghép nối thiết bị bằng mã ghép nối' trong Gỡ lỗi không dây rồi nhập lại mã."))
                return@launch
            }
            notify(build("Đang ghép nối…", "", ongoing = true, withReply = false))
            val r = Adb.pair(this@PairingService, h, p, code)
            if (r.isFailure) {
                LogBook.log("pair_fail", "err" to r.exceptionOrNull()?.javaClass?.simpleName)
                _state.value = "Ghep noi that bai"
                notify(build("Ghép nối thất bại", "Mã có thể đã hết hạn. Mở lại hộp thoại ghép nối và nhập mã mới."))
                return@launch
            }
            LogBook.log("paired")
            Shell.markPaired()
            notify(build("Đã ghép nối, đang kết nối…", "", ongoing = true, withReply = false))
            delay(1500)
            val ok = Shell.ensure("pairing")
            if (ok) {
                Optimizer.applyCore("pairing")
                Optimizer.flushPending("pairing")
                KeeperService.start(this@PairingService, "pairing")
                _state.value = "Hoan tat"
                NotificationManagerCompat.from(this@PairingService).notify(
                    NOTIF_DONE,
                    NotificationCompat.Builder(this@PairingService, App.CH_ALERT).setSmallIcon(R.drawable.ic_stat)
                        .setContentTitle("Ghép nối thành công").setContentText("Thông báo nhanh đã sẵn sàng.")
                        .setContentIntent(mainIntent()).setAutoCancel(true).build(),
                )
            } else {
                _state.value = "Da ghep noi nhung chua ket noi duoc"
                NotificationManagerCompat.from(this@PairingService).notify(
                    NOTIF_DONE,
                    NotificationCompat.Builder(this@PairingService, App.CH_ALERT).setSmallIcon(R.drawable.ic_stat)
                        .setContentTitle("Đã ghép nối").setContentText(Shell.status.value.message)
                        .setContentIntent(mainIntent()).setAutoCancel(true).build(),
                )
            }
            finish()
        }
    }

    private fun mainIntent() = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)

    private fun build(title: String, text: String, ongoing: Boolean = true, withReply: Boolean = true): Notification {
        val b = NotificationCompat.Builder(this, App.CH_PAIR)
            .setSmallIcon(R.drawable.ic_stat)
            .setContentTitle(title)
            .setContentText(text)
            .setStyle(NotificationCompat.BigTextStyle().bigText(text))
            .setOngoing(ongoing)
            .setOnlyAlertOnce(false)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setContentIntent(mainIntent())
        if (withReply) {
            val ri = RemoteInput.Builder(KEY_CODE).setLabel("Mã ghép nối 6 số").build()
            val pi = PendingIntent.getService(
                this, 1, Intent(this, PairingService::class.java).setAction(ACTION_REPLY),
                PendingIntent.FLAG_MUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            b.addAction(NotificationCompat.Action.Builder(R.drawable.ic_stat, "Nhập mã", pi).addRemoteInput(ri).build())
        }
        val stop = PendingIntent.getService(this, 2, Intent(this, PairingService::class.java).setAction(ACTION_STOP), PendingIntent.FLAG_IMMUTABLE)
        b.addAction(0, "Huỷ", stop)
        return b.build()
    }

    private fun notify(n: Notification) {
        runCatching { NotificationManagerCompat.from(this).notify(NOTIF_ID, n) }
    }

    private fun finish() {
        runCatching { mdns?.stop() }
        mdns = null
        timeoutJob?.cancel()
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        runCatching { mdns?.stop() }
        scope.cancel()
        super.onDestroy()
    }

    companion object {
        private const val KEY_CODE = "code"
        private const val ACTION_REPLY = "reply"
        private const val ACTION_STOP = "stop"
        private const val NOTIF_ID = 11
        private const val NOTIF_DONE = 12
        private val _state = MutableStateFlow("")
        val state: StateFlow<String> = _state

        fun start(ctx: Context) {
            ctx.startForegroundService(Intent(ctx, PairingService::class.java))
        }
    }
}
