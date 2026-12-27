package com.hung.thongbaonhanh.core

import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.BatteryManager
import android.os.Build
import android.os.PowerManager
import android.os.Process
import androidx.core.content.FileProvider
import com.hung.thongbaonhanh.BuildConfig
import org.json.JSONObject
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.Executors

/**
 * Log dang JSON moi dong, moi ngay mot file. Giu 14 ngay, toi da 5 MB.
 * KHONG ghi noi dung thong bao, ten nguoi gui, khoa ghep noi, ma ghep noi.
 */
object LogBook {
    private const val KEEP_DAYS = 14
    private const val MAX_BYTES = 5L * 1024 * 1024
    private lateinit var dir: File
    private lateinit var app: Context
    private val io = Executors.newSingleThreadExecutor()
    private val dayFmt = SimpleDateFormat("yyyy-MM-dd", Locale.US)
    private val tsFmt = SimpleDateFormat("yyyy-MM-dd HH:mm:ss.SSS", Locale.US)

    /**
     * Log nam o thu muc rieng cua app tren bo nho ngoai (Android/data/<goi>/files/logs) de may tinh
     * keo ve duoc bang `adb pull` (ban release khong dung run-as duoc). Khong can quyen bo nho.
     */
    fun init(ctx: Context) {
        app = ctx.applicationContext
        val ext = runCatching { ctx.getExternalFilesDir("logs") }.getOrNull()
        dir = (ext ?: File(ctx.filesDir, "logs")).apply { mkdirs() }
        io.execute {
            // Chuyen log cu tu bo nho trong (ban dau tien) sang
            val old = File(ctx.filesDir, "logs")
            if (old != dir) old.listFiles()?.forEach { f -> runCatching { File(dir, f.name).appendText(f.readText()); f.delete() } }
            prune()
        }
    }

    /** Thu muc cha cua logs: noi ghi anh chup trang thai cho may tinh doc. */
    private fun outDir(): File = dir.parentFile ?: dir

    @Volatile private var lastSnapshot = 0L

    /**
     * Ghi anh chup trang thai (thiet bi, app dang bat, ket qua tung buoc, FCM) ra snapshot.json.
     * Toi da 1 lan / 10 phut tru khi force.
     */
    fun snapshot(extra: JSONObject? = null, force: Boolean = false) {
        val now = System.currentTimeMillis()
        if (!force && now - lastSnapshot < 10 * 60_000) return
        lastSnapshot = now
        io.execute {
            runCatching {
                val o = JSONObject()
                    .put("t", tsFmt.format(Date(now)))
                    .put("device", deviceInfo(app))
                    .put("mode", if (Prefs.fastMode) "nhanh_toi_da" else "can_bang")
                    .put("paired", Prefs.paired)
                    .put("fcm", JSONObject().put("state", Prefs.fcmState).put("since", Prefs.fcmStateSince).put("last_check", Prefs.fcmLastCheck))
                    .put("apps", org.json.JSONArray().apply { Prefs.apps.value.values.forEach { put(JSONObject(it.toJson())) } })
                    .put("core_steps", Prefs.coreSteps?.let { JSONObject(it) })
                    .put("context", JSONObject().apply { context().forEach { (k, v) -> put(k, v) } })
                extra?.keys()?.forEach { k -> o.put(k, extra.get(k)) }
                File(outDir(), "snapshot.json").writeText(o.toString(2))
            }
        }
    }

    /** Luu ban dump GcmService gan nhat de chinh bo phan tich FCM (chi nam tren may, khong xuat di). */
    fun saveDump(text: String) {
        io.execute { runCatching { File(outDir(), "gcm_dump.txt").writeText(tsFmt.format(Date()) + "\n" + text.replace(Regex("DeviceID: *\\d+"), "DeviceID: <an>")) } }
    }

    /** Ghi mot su kien. fields: chi gia tri ky thuat (khong noi dung ca nhan). */
    fun log(type: String, vararg fields: Pair<String, Any?>) {
        val now = System.currentTimeMillis()
        val o = JSONObject().put("t", tsFmt.format(Date(now))).put("ev", type)
        fields.forEach { (k, v) -> o.put(k, v ?: JSONObject.NULL) }
        io.execute {
            runCatching {
                File(dir, dayFmt.format(Date(now)) + ".jsonl").appendText(o.toString() + "\n")
            }
        }
    }

    /** Boi canh hien tai: mang, man hinh, Doze, pin. */
    fun context(): Array<Pair<String, Any?>> = arrayOf(
        "net" to netType(app), "screen" to isScreenOn(app), "doze" to isDoze(app), "bat" to batteryPct(app),
    )

    fun netType(ctx: Context): String {
        val cm = ctx.getSystemService(ConnectivityManager::class.java)
        val caps = cm.getNetworkCapabilities(cm.activeNetwork) ?: return "none"
        val base = when {
            isWifi(ctx) -> "wifi"
            caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> "cell"
            caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> "eth"
            caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN) -> "vpn_only"
            else -> "other"
        }
        return base + if (caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN) && base != "vpn_only") "+vpn" else ""
    }

    /** Co Wi-Fi dang ket noi (ke ca khi VPN dang la mang mac dinh). */
    @Suppress("DEPRECATION")
    fun isWifi(ctx: Context): Boolean {
        val cm = ctx.getSystemService(ConnectivityManager::class.java)
        return cm.allNetworks.any { n -> cm.getNetworkCapabilities(n)?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true }
    }

    fun isScreenOn(ctx: Context) = ctx.getSystemService(PowerManager::class.java).isInteractive
    fun isDoze(ctx: Context) = ctx.getSystemService(PowerManager::class.java).isDeviceIdleMode
    fun batteryPct(ctx: Context) = ctx.getSystemService(BatteryManager::class.java).getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)

    fun deviceInfo(ctx: Context): JSONObject {
        val pm = ctx.packageManager
        fun ver(p: String) = runCatching { pm.getPackageInfo(p, 0).let { "${it.versionName} (${it.longVersionCode})" } }.getOrDefault("khong co")
        return JSONObject()
            .put("app", "${BuildConfig.VERSION_NAME} (${BuildConfig.VERSION_CODE})")
            .put("android", "${Build.VERSION.RELEASE} (SDK ${Build.VERSION.SDK_INT})")
            .put("security_patch", Build.VERSION.SECURITY_PATCH)
            .put("model", "${Build.MANUFACTURER} ${Build.MODEL} (${Build.DEVICE})")
            .put("originos", sysProp("ro.vivo.os.build.display.id") ?: sysProp("ro.vivo.product.version") ?: "?")
            .put("rom_ver", sysProp("ro.vivo.os.version") ?: "?")
            .put("fingerprint", Build.FINGERPRINT)
            .put("gms", ver(Pkg.GMS)).put("gsf", ver(Pkg.GSF)).put("vending", ver(Pkg.VENDING))
            .put("app_cpu_ms", Process.getElapsedCpuTime())
    }

    fun sysProp(key: String): String? = runCatching {
        val c = Class.forName("android.os.SystemProperties")
        (c.getMethod("get", String::class.java).invoke(null, key) as String).takeIf { it.isNotBlank() }
    }.getOrNull()

    private fun prune() {
        val cutoff = System.currentTimeMillis() - KEEP_DAYS * 86_400_000L
        val files = dir.listFiles()?.sortedBy { it.name } ?: return
        files.filter { it.lastModified() < cutoff }.forEach { it.delete() }
        var remain = dir.listFiles()?.sortedBy { it.name }?.toMutableList() ?: return
        while (remain.sumOf { it.length() } > MAX_BYTES && remain.size > 1) {
            remain.removeAt(0).delete()
        }
        // Mot file qua lon: giu nua cuoi
        remain = dir.listFiles()?.sortedBy { it.name }?.toMutableList() ?: return
        remain.lastOrNull()?.takeIf { it.length() > MAX_BYTES }?.let { f ->
            val lines = f.readLines()
            f.writeText(lines.takeLast(lines.size / 2).joinToString("\n", postfix = "\n"))
        }
    }

    /** Gop tat ca log thanh mot file va tra ve Intent chia se. */
    fun exportIntent(ctx: Context): Intent {
        io.submit { prune() }.get()
        val out = File(ctx.cacheDir, "export").apply { mkdirs() }
        out.listFiles()?.forEach { it.delete() }
        val f = File(out, "thongbaonhanh-log-${SimpleDateFormat("yyyyMMdd-HHmm", Locale.US).format(Date())}.txt")
        f.bufferedWriter().use { w ->
            w.write("# ThongBaoNhanh log\n# device: ${deviceInfo(ctx).toString(2)}\n")
            w.write("# apps: " + Prefs.apps.value.values.filter { it.enabled }.joinToString { "${it.pkg}=${it.status}/auto:${it.autostart}" } + "\n")
            w.write("# mode: ${if (Prefs.fastMode) "nhanh_toi_da" else "can_bang"}\n\n")
            dir.listFiles()?.sortedBy { it.name }?.forEach { w.write(it.readText()) }
        }
        val uri = FileProvider.getUriForFile(ctx, "${ctx.packageName}.files", f)
        return Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_STREAM, uri)
            putExtra(Intent.EXTRA_SUBJECT, f.name)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
    }

    fun recent(maxLines: Int = 200): List<String> {
        val files = dir.listFiles()?.sortedByDescending { it.name } ?: return emptyList()
        val out = ArrayList<String>()
        for (f in files) {
            out.addAll(0, f.readLines())
            if (out.size >= maxLines) break
        }
        return out.takeLast(maxLines)
    }
}
