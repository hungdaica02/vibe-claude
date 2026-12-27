package com.hung.thongbaonhanh.adb

import android.content.Context
import android.os.Build
import io.github.muntashirakon.adb.AbsAdbConnectionManager
import io.github.muntashirakon.adb.AdbPairingRequiredException
import com.hung.thongbaonhanh.core.LogBook
import java.security.PrivateKey
import java.security.cert.Certificate
import java.util.concurrent.TimeUnit

/** Ket noi ADB toi chinh may qua go loi khong day (TLS). */
class AdbMgr private constructor(ctx: Context) : AbsAdbConnectionManager() {
    private val keys = AdbKeys(ctx.applicationContext).apply { load() }

    init {
        setApi(Build.VERSION.SDK_INT)
        setTimeout(20, TimeUnit.SECONDS)
    }

    override fun getPrivateKey(): PrivateKey = keys.privateKey
    override fun getCertificate(): Certificate = keys.certificate
    override fun getDeviceName(): String = "ThongBaoNhanh"

    companion object {
        @Volatile private var inst: AdbMgr? = null
        fun get(ctx: Context): AdbMgr = inst ?: synchronized(this) { inst ?: AdbMgr(ctx).also { inst = it } }

        /** Bo ket noi cu (vd. sau khi doi mang) de lan sau tao moi. */
        fun reset() = synchronized(this) {
            runCatching { inst?.close() }
            inst = null
        }
    }
}

sealed class AdbConnectResult {
    data object Ok : AdbConnectResult()
    data object NeedPairing : AdbConnectResult()
    data class Fail(val reason: String) : AdbConnectResult()
}

object Adb {
    /** Ket noi (tu tim cong bang mDNS). Chay tren thread nen. */
    fun connect(ctx: Context, timeoutMs: Long = 15_000): AdbConnectResult {
        val m = AdbMgr.get(ctx)
        if (m.isConnected && ping(ctx)) return AdbConnectResult.Ok
        AdbMgr.reset()
        val fresh = AdbMgr.get(ctx)
        val port = Mdns.findPort(ctx, Mdns.CONNECT, timeoutMs)
            ?: return AdbConnectResult.Fail("khong tim thay cong go loi khong day (mDNS)")
        return try {
            // Thu loopback truoc (tranh gioi han mang cuc bo), roi IP Wi-Fi cua chinh may
            var ok = false
            var lastErr: Throwable? = null
            for (h in hosts()) {
                try {
                    if (h != LOOPBACK) { AdbMgr.reset() }
                    if (AdbMgr.get(ctx).connect(h, port)) { ok = true; LogBook.log("adb_connect_host", "host" to if (h == LOOPBACK) "loopback" else "wifi_ip"); break }
                } catch (e: AdbPairingRequiredException) { throw e } catch (e: Throwable) { lastErr = e }
            }
            if (ok) AdbConnectResult.Ok
            else AdbConnectResult.Fail("ket noi that bai (cong $port): ${lastErr?.javaClass?.simpleName} ${lastErr?.message ?: ""}")
        } catch (e: AdbPairingRequiredException) {
            AdbConnectResult.NeedPairing
        } catch (e: Throwable) {
            AdbConnectResult.Fail(e.javaClass.simpleName + ": " + (e.message ?: ""))
        }
    }

    const val LOOPBACK = "127.0.0.1"

    /** Loopback truoc, sau do cac IPv4 cua chinh may. */
    fun hosts(): List<String> = listOf(LOOPBACK) + runCatching {
        java.net.NetworkInterface.getNetworkInterfaces().toList().filter { it.isUp && !it.isLoopback }
            .flatMap { it.inetAddresses.toList() }.filterIsInstance<java.net.Inet4Address>().mapNotNull { it.hostAddress }
    }.getOrDefault(emptyList())

    fun pair(ctx: Context, port: Int, code: String): Result<Unit> {
        var last: Throwable? = null
        for (h in hosts()) {
            val r = runCatching { check(AdbMgr.get(ctx).pair(h, port, code)) { "ghep noi that bai" } }
            if (r.isSuccess) { LogBook.log("pair_host", "host" to if (h == LOOPBACK) "loopback" else "wifi_ip"); return r }
            last = r.exceptionOrNull()
            // Ma sai thi khong thu tiep (tranh het luot)
            if (last?.message?.contains("password", true) == true || last?.javaClass?.simpleName?.contains("Auth") == true) break
        }
        return Result.failure(last ?: IllegalStateException("ghep noi that bai"))
    }

    fun isConnected(ctx: Context) = runCatching { AdbMgr.get(ctx).isConnected }.getOrDefault(false)

    private fun ping(ctx: Context) = runCatching { exec(ctx, "echo ok", 5_000).out.trim() == "ok" }.getOrDefault(false)

    data class Out(val code: Int, val out: String)

    /**
     * Chay lenh qua dich vu exec: cua adbd (khong cap PTY). Doc tren thread rieng voi han thoi gian that,
     * vi read() cua stream co the treo neu tien trinh con giu ket noi.
     * stdin: neu khac null thi ghi vao dau vao cua lenh (dung de truyen token, khong lo ra logcat).
     */
    fun exec(ctx: Context, cmd: String, timeoutMs: Long = 20_000, stdin: String? = null, pty: Boolean = false, holdMs: Long = 0): Out {
        val marker = "__TBN_EXIT__"
        // pty=true: dich vu shell: (tien trinh chay nen song tiep sau khi dong; exec: thi bi diet theo)
        val sep = if (cmd.trimEnd().endsWith("&")) " " else "; "
        val stream = if (pty) AdbMgr.get(ctx).openStream("shell:${cmd.trimEnd()}${sep}echo $marker\$?")
        else AdbMgr.get(ctx).openStream("exec:sh -c '" + cmd.replace("'", "'\\''") + " 2>&1; echo $marker\$?'")
        val sb = StringBuilder()
        val done = java.util.concurrent.CountDownLatch(1)
        val reader = Thread {
            runCatching {
                val input = stream.openInputStream()
                val buf = ByteArray(8192)
                while (true) {
                    val n = input.read(buf)
                    if (n < 0) break
                    synchronized(sb) { sb.append(String(buf, 0, n)) }
                    val t = synchronized(sb) { sb.toString() }
                    val i = t.lastIndexOf(marker)
                    if (i >= 0 && t.indexOf('\n', i) >= 0) break
                }
            }
            done.countDown()
        }.apply { isDaemon = true; start() }
        if (stdin != null) runCatching { stream.openOutputStream().apply { write(stdin.toByteArray()); flush() } }
        done.await(timeoutMs, java.util.concurrent.TimeUnit.MILLISECONDS)
        // Giu ket noi them mot luc cho tien trinh chay nen kip khoi dong (dong som thi bi diet theo)
        if (holdMs > 0) Thread.sleep(holdMs)
        runCatching { stream.close() }
        reader.interrupt()
        val text = synchronized(sb) { sb.toString() }
        val idx = text.lastIndexOf(marker)
        if (idx < 0) return Out(-1, text)
        val code = text.substring(idx + marker.length).trim().lines().firstOrNull()?.trim()?.toIntOrNull() ?: -1
        return Out(code, text.substring(0, idx))
    }
}
