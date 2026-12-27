package com.hung.thongbaonhanh.shell

import android.content.Context
import android.content.pm.PackageManager
import android.provider.Settings
import com.hung.thongbaonhanh.adb.Adb
import com.hung.thongbaonhanh.adb.AdbConnectResult
import com.hung.thongbaonhanh.core.LogBook
import com.hung.thongbaonhanh.core.Prefs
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
    val adb: Boolean = false,
    val paired: Boolean = false,
    val message: String = "",
)

/**
 * Lop goi lenh shell cho ca app.
 * Uu tien tien trinh shell nen (song ca khi dung 4G); neu chua co thi dung ket noi ADB truc tiep;
 * khong co gi thi tra null (nguoi goi se xep hang cho Wi-Fi).
 */
object Shell {
    private lateinit var app: Context
    private val ensureLock = Mutex()
    private val _status = MutableStateFlow(ShellStatus())
    val status: StateFlow<ShellStatus> = _status
    @Volatile private var lastPingOk = 0L

    fun init(ctx: Context) {
        app = ctx.applicationContext
        _status.value = ShellStatus(paired = Prefs.paired)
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

    /**
     * Dam bao co kenh shell: neu tien trinh nen chet thi ket noi ADB (can Wi-Fi + da ghep noi)
     * va khoi dong lai. Tra ve true neu co shell.
     */
    suspend fun ensure(reason: String): Boolean = ensureLock.withLock {
        withContext(Dispatchers.IO) {
            if (pingServer()) {
                update(server = true)
                return@withContext true
            }
            if (!Prefs.paired) {
                update(server = false, adb = false, msg = "Chưa ghép nối")
                return@withContext false
            }
            enableWirelessDebugging()
            if (!LogBook.isWifi(app)) {
                update(server = false, adb = Adb.isConnected(app), msg = "Chờ Wi-Fi để kết nối ADB")
                return@withContext Adb.isConnected(app)
            }
            when (val r = Adb.connect(app)) {
                is AdbConnectResult.Ok -> Unit
                is AdbConnectResult.NeedPairing -> {
                    Prefs.paired = false
                    LogBook.log("adb_need_pairing", "reason" to reason)
                    update(server = false, adb = false, msg = "Cần ghép nối lại (bước 4)")
                    return@withContext false
                }
                is AdbConnectResult.Fail -> {
                    LogBook.log("adb_connect_fail", "reason" to reason, "err" to r.reason, *LogBook.context())
                    update(server = false, adb = false, msg = "Không kết nối được ADB: ${r.reason}. Kiểm tra Gỡ lỗi không dây đã bật.")
                    return@withContext false
                }
            }
            LogBook.log("adb_connected", "reason" to reason)
            selfGrant()
            val started = startServer()
            update(server = started, adb = true, msg = if (started) "" else "Không khởi động được shell nền, đang dùng ADB trực tiếp")
            true
        }
    }

    /** Tu cap quyen cho chinh app (chi lam qua ADB). */
    private fun selfGrant() {
        val me = app.packageName
        for (perm in listOf("android.permission.WRITE_SECURE_SETTINGS", "android.permission.DUMP", "android.permission.ACCESS_LOCAL_NETWORK")) {
            if (app.checkSelfPermission(perm) == PackageManager.PERMISSION_GRANTED) continue
            val r = runCatching { Adb.exec(app, "pm grant $me $perm") }.getOrNull()
            LogBook.log("cmd", "c" to "pm grant self ${perm.substringAfterLast('.')}", "res" to if (r?.code == 0) "ok" else "bi_chan", "out" to r?.out?.take(200))
        }
    }

    private fun startServer(): Boolean {
        // Tat ban cu (neu co, vd. sau cap nhat app)
        if (request(JSONObject().put("op", "exit"), 2_000) != null) Thread.sleep(800)
        val token = ByteArray(32).also { SecureRandom().nextBytes(it) }.joinToString("") { "%02x".format(it) }
        val apk = app.applicationInfo.sourceDir
        val port = Prefs.serverPort.takeIf { it > 0 } ?: DEFAULT_PORT
        for (attempt in 0 until 3) {
            val p = if (attempt == 0) port else 40000 + SecureRandom().nextInt(20000)
            // Token qua file trong Android/data cua app (app khac khong doc duoc, shell doc duoc);
            // khong dat token tren dong lenh vi adbd ghi cau lenh vao logcat.
            val tokFile = java.io.File(app.getExternalFilesDir(null), "tbn_token")
            tokFile.writeText(token)
            val tokPath = "/sdcard/Android/data/${app.packageName}/files/tbn_token"
            val cmd = "trap '' HUP; T=\$(cat $tokPath); rm -f $tokPath; TBN_TOKEN=\$T CLASSPATH=$apk nohup setsid app_process /system/bin --nice-name=tbn_shell " +
                "${ShellServer::class.java.name} $p ${app.packageName} </dev/null >/data/local/tmp/tbn_srv.log 2>&1 &"
            val r = runCatching { Adb.exec(app, cmd, 8_000, pty = true, holdMs = 3_000) }
            Prefs.serverToken = token
            Prefs.serverPort = p
            var started = false
            repeat(20) {
                if (started) return@repeat
                Thread.sleep(250)
                if (pingServer()) started = true
            }
            tokFile.delete()
            if (started) {
                LogBook.log("server_started", "port" to p)
                return true
            }
            val srvLog = runCatching { Adb.exec(app, "cat /data/local/tmp/tbn_srv.log 2>/dev/null | tail -c 600", 5_000).out }.getOrNull()
            LogBook.log("server_start_fail", "port" to p, "err" to (r.exceptionOrNull()?.message ?: r.getOrNull()?.out?.take(200)),
                "code" to r.getOrNull()?.code, "srv_log" to srvLog?.take(600))
        }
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
                LogBook.log("adb_wifi_enabled_by_app", "dev" to Settings.Global.getInt(cr, Settings.Global.DEVELOPMENT_SETTINGS_ENABLED, 0))
            }
            true
        }.getOrDefault(false)
    }

    private fun update(server: Boolean, adb: Boolean = Adb.isConnected(app), msg: String = "") {
        val before = _status.value
        _status.value = ShellStatus(server, adb, Prefs.paired, msg)
        if (before.server && !server) LogBook.log("server_lost", *LogBook.context())
    }

    /** Lam moi trang thai hien thi (khong ket noi lai). */
    suspend fun refreshStatus() = withContext(Dispatchers.IO) {
        update(pingServer(), Adb.isConnected(app), _status.value.message.takeIf { !pingServer() } ?: "")
    }

    fun markPaired() {
        Prefs.paired = true
        _status.value = _status.value.copy(paired = true)
    }
}
