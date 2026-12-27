package com.hung.thongbaonhanh.fcm

import android.content.Context
import android.content.Intent
import com.hung.thongbaonhanh.core.LogBook
import com.hung.thongbaonhanh.core.Pkg
import com.hung.thongbaonhanh.core.Prefs
import com.hung.thongbaonhanh.shell.Shell
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import java.net.InetSocketAddress
import java.net.Socket

/**
 * Theo doi ket noi FCM cua Google Play services.
 * Doc bang `dumpsys activity service .../GcmService` (qua shell nen, hoac chinh app neu duoc cap DUMP).
 * Chi gui heartbeat khi da xac nhan mat ket noi; khong doc duoc thi gui theo su kien, toi da 1 lan / 5 phut.
 */
object FcmMonitor {
    const val CONNECTED = "CONNECTED"
    const val DISCONNECTED = "DISCONNECTED"
    const val UNKNOWN = "UNKNOWN"

    private lateinit var app: Context
    private val lock = Mutex()

    data class FcmStatus(
        val state: String = UNKNOWN,
        val since: Long = 0,
        val lastCheck: Long = 0,
        val persistentAlive: Boolean? = null,
        val via: String = "",
        val detail: String = "",
    )

    private val _status = MutableStateFlow(FcmStatus())
    val status: StateFlow<FcmStatus> = _status

    /** Ban dump gan nhat (chi hien o man hinh Chan doan, khong ghi log). */
    @Volatile var lastRawDump: String = ""; private set
    @Volatile private var lastDumpSaved = 0L

    fun init(ctx: Context) {
        app = ctx.applicationContext
        _status.value = FcmStatus(Prefs.fcmState, Prefs.fcmStateSince, Prefs.fcmLastCheck)
    }

    private const val DUMP_CMD = "dumpsys activity service com.google.android.gms/.gcm.GcmService"

    private data class Read(val state: String, val via: String, val line: String)

    private suspend fun readState(): Read = withContext(Dispatchers.IO) {
        var text: String? = null
        var via = ""
        Shell.run(DUMP_CMD, 15_000)?.takeIf { it.ok && it.out.isNotBlank() }?.let { text = it.out; via = "shell" }
        if (text == null && app.checkSelfPermission("android.permission.DUMP") == android.content.pm.PackageManager.PERMISSION_GRANTED) {
            text = runCatching {
                val p = Runtime.getRuntime().exec(arrayOf("dumpsys", "activity", "service", "com.google.android.gms/.gcm.GcmService"))
                p.inputStream.bufferedReader().use { it.readText() }.also { p.waitFor() }
            }.getOrNull()?.takeIf { it.isNotBlank() && !it.contains("Permission Denial") }
            if (text != null) via = "app_dump"
        }
        val t = text ?: return@withContext Read(UNKNOWN, "none", "khong doc duoc")
        val changed = lastRawDump.isEmpty()
        lastRawDump = t.take(20_000)
        if (changed || System.currentTimeMillis() - lastDumpSaved > 3600_000) {
            lastDumpSaved = System.currentTimeMillis()
            LogBook.saveDump(lastRawDump)
        }
        parse(t, via)
    }

    /**
     * Phan tich theo kieu chiu loi: cau truc dump cua GMS khong cong khai va doi theo phien ban.
     * Ban dump that duoc xem o man hinh Chan doan de chinh lai neu can.
     */
    private fun parse(t: String, via: String): Read {
        if (t.contains("No services match") || t.contains("Can't find service")) return Read(UNKNOWN, via, "khong thay GcmService")
        // Dinh dang that (GMS tren OriginOS 7): phan "Client:" co dong
        //   connected=mtalk.google.com/74.125.68.188,port=5228
        //   streamId=8/7,connects=23,failedLogins=0,lastConnectionDurationS=0
        //   connectTime=26:30/00:00
        // Phan sau la lich su su kien (co "Connecting using ..."), KHONG dung de ket luan.
        val head = t.lineSequence().take(40).map { it.trim() }.toList()
        val conn = head.firstOrNull { it.startsWith("connected=") }
        if (conn != null) {
            val v = conn.removePrefix("connected=").substringBefore(',').trim()
            val extra = listOfNotNull(
                head.firstOrNull { it.startsWith("connectTime=") },
                head.firstOrNull { it.startsWith("streamId=") }?.let { Regex("connects=\\d+,failedLogins=\\d+").find(it)?.value },
                head.firstOrNull { it.startsWith("Heartbeat:") },
            ).joinToString(" ")
            return if (v.isEmpty() || v == "null" || v.startsWith("null")) Read(DISCONNECTED, via, "connected=null $extra".trim())
            else Read(CONNECTED, via, "${conn.take(80)} $extra".trim())
        }
        if (head.any { Regex("(?i)\\b(disconnected|not connected)\\b").containsMatchIn(it) }) return Read(DISCONNECTED, via, "khong co dong connected=")
        return Read(UNKNOWN, via, "khong nhan dang duoc dinh dang")
    }

    private suspend fun persistentAlive(): Boolean? =
        // OriginOS 7 gop tien trinh persistent vao com.google.android.gms
        Shell.run("pidof com.google.android.gms.persistent || pidof com.google.android.gms", 5_000)?.let { it.ok && it.out.trim().isNotEmpty() }

    private suspend fun sendHeartbeat(reason: String): String {
        val actions = listOf("com.google.android.intent.action.GTALK_HEARTBEAT", "com.google.android.intent.action.MCS_HEARTBEAT")
        val viaShell = Shell.run(actions.joinToString("; ") { "am broadcast -a $it" }, 10_000)
        val res = if (viaShell != null && viaShell.ok) "shell" else {
            actions.forEach { runCatching { app.sendBroadcast(Intent(it)) } }
            "app"
        }
        LogBook.log("heartbeat", "reason" to reason, "via" to res, *LogBook.context())
        return res
    }

    /** Kiem tra va xu ly. reason: net_change, screen_on, doze_exit, boot, alarm, user... */
    suspend fun check(reason: String) = lock.withLock {
        val gmsEnabled = runCatching { app.packageManager.getApplicationInfo(Pkg.GMS, 0).enabled }.getOrDefault(false)
        if (!gmsEnabled) {
            val r = Shell.run("pm enable ${Pkg.GMS}")
            LogBook.log("gms_enable", "ok" to (r?.ok == true), "reason" to reason)
        }

        var read = readState()
        // Mot lan doc loi (dump bi cat / may dang ban) thi doc lai, khong vo tinh bao "Chua ro"
        if (read.state == UNKNOWN && read.line == "khong nhan dang duoc dinh dang") {
            kotlinx.coroutines.delay(1500)
            read = readState()
            if (read.state == UNKNOWN && Prefs.fcmState != UNKNOWN) {
                LogBook.log("fcm_read_fail", "reason" to reason, "keep" to Prefs.fcmState)
                return
            }
        }
        val alive = persistentAlive()
        if (alive == false) LogBook.log("gms_persistent_dead", "reason" to reason, *LogBook.context())

        val now = System.currentTimeMillis()
        when (read.state) {
            DISCONNECTED -> {
                sendHeartbeat("mat_ket_noi:$reason")
                delay(15_000)
                read = readState()
                LogBook.log("heartbeat_result", "state" to read.state, "line" to read.line)
            }
            UNKNOWN -> {
                // Khong doc duoc trang thai: gui heartbeat theo su kien, toi da 1 lan / 5 phut
                if (reason != "alarm" && reason != "user" && now - Prefs.lastBlindHeartbeat > 5 * 60_000) {
                    Prefs.lastBlindHeartbeat = now
                    sendHeartbeat("khong_doc_duoc:$reason")
                }
            }
        }
        record(read, alive, reason)
    }

    private fun record(read: Read, alive: Boolean?, reason: String) {
        val now = System.currentTimeMillis()
        val prev = Prefs.fcmState
        val since = if (prev != read.state) {
            val dur = if (Prefs.fcmStateSince > 0) (now - Prefs.fcmStateSince) / 1000 else -1
            LogBook.log(
                "fcm_state", "from" to prev, "to" to read.state, "prev_dur_s" to dur, "reason" to reason,
                "via" to read.via, "line" to read.line, *LogBook.context(),
            )
            Prefs.fcmState = read.state
            Prefs.fcmStateSince = now
            now
        } else Prefs.fcmStateSince
        Prefs.fcmLastCheck = now
        _status.value = FcmStatus(read.state, since, now, alive, read.via, read.line)
    }

    /** Kiem tra mang toi may chu FCM (cong 5228 va 443). */
    suspend fun portCheck(): Map<Int, String> = withContext(Dispatchers.IO) {
        listOf(5228, 443).associateWith { port ->
            val t0 = System.currentTimeMillis()
            runCatching {
                Socket().use { it.connect(InetSocketAddress("mtalk.google.com", port), 5_000) }
                "OK ${System.currentTimeMillis() - t0} ms"
            }.getOrElse { "Loi: ${it.javaClass.simpleName}" }
        }.also { LogBook.log("port_check", "p5228" to it[5228], "p443" to it[443], "net" to LogBook.netType(app)) }
    }

    /** Lay dump moi nhat cho man hinh Chan doan. */
    suspend fun freshDump(): String {
        readState()
        return lastRawDump.ifBlank { "Khong doc duoc (chua co shell va chua co quyen DUMP)" }
    }
}
