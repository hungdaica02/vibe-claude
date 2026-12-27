package com.hung.thongbaonhanh.shell

import android.content.Context
import com.hung.thongbaonhanh.core.LogBook
import com.hung.thongbaonhanh.core.Prefs
import android.content.pm.PackageManager
import android.provider.Settings
import com.hung.thongbaonhanh.adb.Adb
import com.hung.thongbaonhanh.adb.AdbConnectResult
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.net.InetSocketAddress
import java.net.Socket
import java.security.SecureRandom

data class ShellOut(val code: Int, val out: String, val via: String) {
    val ok get() = code == 0
}

data class ShellStatus(
    val server: Boolean = false,
    val message: String = "",
)

/**
 * Lop goi lenh shell cho ca app.
 * Uu tien tien trinh shell nen (uid 2000, song toi khi khoi dong lai may, ke ca khi dung 4G); neu chua co
 * thi dung ket noi ADB truc tiep (khi da ghep noi khong day); khong co gi thi tra null (xep hang cho).
 */
object Shell {
    private lateinit var app: Context
    private val ensureLock = Mutex()
    private val _status = MutableStateFlow(ShellStatus())
    val status: StateFlow<ShellStatus> = _status
    @Volatile private var lastPingOk = 0L

    fun init(ctx: Context) {
        app = ctx.applicationContext
        writeStartFiles()
    }

    private const val DEFAULT_PORT = 47291

    // ---------------- Tien trinh shell nen ----------------

    private fun request(o: JSONObject, timeoutMs: Long): JSONObject? {
        val token = Prefs.serverToken ?: return null
        val port = Prefs.serverPort.takeIf { it > 0 } ?: return null
        return runCatching {
            Socket().use { s ->
                s.connect(InetSocketAddress("127.0.0.1", port), 1500)
                s.soTimeout = (timeoutMs + 5_000).toInt()
                s.getOutputStream().apply { write((o.put("t", token).toString() + "\n").toByteArray()); flush() }
                val line = s.getInputStream().bufferedReader().readLine() ?: return null
                JSONObject(line)
            }
        }.getOrNull()
    }

    /** Gui kich ban khoi phuc cho tien trinh nen (chay khi app bi go). */
    fun saveRestore(script: String): Boolean =
        request(JSONObject().put("op", "save_restore").put("s", script), 3_000)?.optInt("code", -1) == 0

    /** Kiem tra tien trinh shell nen con song va dung la uid shell. */
    fun pingServer(): Boolean {
        val r = request(JSONObject().put("op", "ping"), 3_000)
        // Phai dung ban APK hien tai: sau khi cap nhat app, ban cu se tu thoat -> khoi dong lai ngay
        val ok = r != null && r.optInt("code") == 0 && r.optInt("uid") == 2000 && r.optInt("proto") == ShellServer.PROTOCOL &&
            r.optString("apk") == app.applicationInfo.sourceDir
        if (ok) lastPingOk = System.currentTimeMillis()
        return ok
    }

    private fun serverAlive(): Boolean =
        System.currentTimeMillis() - lastPingOk < 15_000 || pingServer()

    // ---------------- Chay lenh ----------------

    /** Chay lenh; null neu khong co kenh shell nao. Goi tu coroutine. */
    suspend fun run(cmd: String, timeoutMs: Long = 20_000): ShellOut? = withContext(Dispatchers.IO) {
        if (serverAlive()) {
            val r = request(JSONObject().put("op", "exec").put("c", cmd).put("to", timeoutMs), timeoutMs)
            if (r != null && r.optInt("code") != -401) return@withContext ShellOut(r.optInt("code"), r.optString("out"), "srv")
            lastPingOk = 0
        }
        if (Adb.isConnected(app)) {
            runCatching { Adb.exec(app, cmd, timeoutMs) }.getOrNull()?.let { return@withContext ShellOut(it.code, it.out, "adb") }
        }
        null
    }

    fun available(): Boolean = serverAlive() || Adb.isConnected(app)

    @Volatile private var lastAdbTry = 0L
    private val URGENT = setOf("boot", "net_change", "user", "app_open", "pairing", "setup_done", "app_updated")

    /**
     * Dam bao co shell nen. Hai cach lay:
     *  - Cam cap: may tinh chay files/tbn_start.sh (tools/phone.ps1). App chi can ghi san kich ban.
     *  - Ghep noi khong day (neu da ghep noi trong app): tu ket noi ADB toi chinh may va chay kich ban do.
     */
    suspend fun ensure(reason: String): Boolean = ensureLock.withLock {
        withContext(Dispatchers.IO) {
            if (pingServer()) { update(server = true); return@withContext true }
            writeStartFiles()
            if (!Prefs.paired) {
                update(server = false, msg = "Chưa có quyền hệ thống")
                return@withContext false
            }
            val now = System.currentTimeMillis()
            if (reason !in URGENT && now - lastAdbTry < 120_000) return@withContext Adb.isConnected(app)
            lastAdbTry = now
            enableWirelessDebugging()
            if (!LogBook.isWifi(app)) {
                update(server = false, msg = "Chờ Wi-Fi")
                return@withContext Adb.isConnected(app)
            }
            when (val r = Adb.connect(app)) {
                is AdbConnectResult.Ok -> Unit
                is AdbConnectResult.NeedPairing -> {
                    Prefs.paired = false
                    LogBook.log("adb_need_pairing", "reason" to reason)
                    update(server = false, msg = "Cần ghép nối lại")
                    return@withContext false
                }
                is AdbConnectResult.Fail -> {
                    LogBook.log("adb_connect_fail", "reason" to reason, "err" to r.reason, *LogBook.context())
                    update(server = false, msg = "Không kết nối được gỡ lỗi không dây")
                    return@withContext false
                }
            }
            LogBook.log("adb_connected", "reason" to reason)
            selfGrant()
            val started = startServerViaAdb()
            update(server = started, msg = if (started) "" else "Không khởi động được shell nền")
            true
        }
    }

    /** Tu cap quyen cho chinh app (chi lam qua ADB). */
    private fun selfGrant() {
        val me = app.packageName
        for (perm in listOf("android.permission.WRITE_SECURE_SETTINGS", "android.permission.ACCESS_LOCAL_NETWORK")) {
            if (app.checkSelfPermission(perm) == PackageManager.PERMISSION_GRANTED) continue
            val r = runCatching { Adb.exec(app, "pm grant $me $perm") }.getOrNull()
            LogBook.log("cmd", "c" to "pm grant self ${perm.substringAfterLast('.')}", "res" to if (r?.code == 0) "ok" else "bi_chan", "out" to r?.out?.take(200))
        }
    }

    /** Chay files/tbn_start.sh qua ket noi ADB (dich vu shell: co pty; giu luong 3 giay cho tien trinh tach ra). */
    private fun startServerViaAdb(): Boolean {
        val r = runCatching { Adb.exec(app, "sh /sdcard/Android/data/${app.packageName}/files/tbn_start.sh", 10_000, pty = true, holdMs = 3_000) }
        repeat(20) {
            if (pingServer()) { LogBook.log("server_started", "via" to "adb", "port" to Prefs.serverPort); return true }
            Thread.sleep(250)
        }
        LogBook.log("server_start_fail", "via" to "adb", "out" to (r.getOrNull()?.out?.take(400) ?: r.exceptionOrNull()?.message))
        return false
    }

    /** Sau khoi dong lai may: bat lai go loi khong day bang WRITE_SECURE_SETTINGS (neu da cap). */
    fun enableWirelessDebugging(): Boolean {
        if (app.checkSelfPermission("android.permission.WRITE_SECURE_SETTINGS") != PackageManager.PERMISSION_GRANTED) return false
        return runCatching {
            val cr = app.contentResolver
            // OriginOS 7: neu co nay = 0 thi he thong tat go loi khong day ngay sau khi bat (thay tren may that)
            if (Settings.Global.getInt(cr, Settings.Global.DEVELOPMENT_SETTINGS_ENABLED, 0) != 1) {
                Settings.Global.putInt(cr, Settings.Global.DEVELOPMENT_SETTINGS_ENABLED, 1)
                LogBook.log("dev_settings_enabled_by_app")
            }
            if (Settings.Global.getInt(cr, "adb_wifi_enabled", 0) != 1) {
                Settings.Global.putInt(cr, "adb_wifi_enabled", 1)
                LogBook.log("adb_wifi_enabled_by_app")
            }
            true
        }.getOrDefault(false)
    }

    fun markPaired() {
        Prefs.paired = true
    }

    /**
     * Ghi token va kich ban khoi dong vao Android/data/<pkg>/files (chi app nay va shell doc duoc).
     * Token khong dat tren dong lenh vi adbd ghi cau lenh vao logcat.
     */
    fun writeStartFiles() {
        runCatching {
            val token = Prefs.serverToken?.takeIf { it.length >= 32 }
                ?: ByteArray(32).also { SecureRandom().nextBytes(it) }.joinToString("") { "%02x".format(it) }.also { Prefs.serverToken = it }
            val port = Prefs.serverPort.takeIf { it > 0 } ?: DEFAULT_PORT.also { Prefs.serverPort = it }
            val dir = app.getExternalFilesDir(null) ?: return
            val pkg = app.packageName
            val base = "/sdcard/Android/data/$pkg/files"
            java.io.File(dir, "tbn_token").writeText(token)
            java.io.File(dir, "tbn_start.sh").writeText(
                "# ThongBaoNhanh: khoi dong shell nen (qua cap USB tu may tinh, hoac qua ghep noi khong day)\n" +
                    "APK=\$(pm path $pkg | head -n 1 | sed 's/^package://')\n" +
                    "[ -z \"\$APK\" ] && { echo 'tbn: chua cai app'; exit 1; }\n" +
                    "trap '' HUP\n" +
                    "T=\$(cat $base/tbn_token)\n" +
                    "TBN_TOKEN=\$T CLASSPATH=\$APK nohup setsid app_process /system/bin --nice-name=tbn_shell " +
                    "${ShellServer::class.java.name} $port $pkg </dev/null >/data/local/tmp/tbn_srv.log 2>&1 &\n" +
                    "sleep 2\n" +
                    "cat /data/local/tmp/tbn_srv.log\n",
            )
        }.onFailure { LogBook.log("start_files_fail", "err" to it.message) }
    }

    private fun update(server: Boolean, msg: String = "") {
        val before = _status.value
        _status.value = ShellStatus(server, msg)
        if (before.server && !server) LogBook.log("server_lost", *LogBook.context())
    }

    /** Lam moi trang thai hien thi (khong ket noi lai). */
    suspend fun refreshStatus() = withContext(Dispatchers.IO) {
        val ok = pingServer()
        update(ok, if (ok) "" else _status.value.message.ifBlank { "Chưa có quyền hệ thống" })
    }
}
