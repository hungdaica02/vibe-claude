package com.hung.thongbaonhanh.adb

import android.content.Context
import android.os.Build
import io.github.muntashirakon.adb.AbsAdbConnectionManager
import io.github.muntashirakon.adb.AdbPairingRequiredException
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
        return try {
            if (fresh.connectTls(ctx.applicationContext, timeoutMs)) AdbConnectResult.Ok
            else AdbConnectResult.Fail("khong tim thay cong go loi khong day (mDNS)")
        } catch (e: AdbPairingRequiredException) {
            AdbConnectResult.NeedPairing
        } catch (e: Throwable) {
            AdbConnectResult.Fail(e.javaClass.simpleName + ": " + (e.message ?: ""))
        }
    }

    fun pair(ctx: Context, host: String, port: Int, code: String): Result<Unit> = runCatching {
        val ok = AdbMgr.get(ctx).pair(host, port, code)
        check(ok) { "ghep noi that bai" }
    }

    fun isConnected(ctx: Context) = runCatching { AdbMgr.get(ctx).isConnected }.getOrDefault(false)

    private fun ping(ctx: Context) = runCatching { exec(ctx, "echo ok", 5_000).out.trim() == "ok" }.getOrDefault(false)

    data class Out(val code: Int, val out: String)

    /** Chay lenh qua stream shell: cua adbd. Ma thoat lay bang marker o cuoi. */
    fun exec(ctx: Context, cmd: String, timeoutMs: Long = 20_000): Out {
        val marker = "__TBN_EXIT__"
        val stream = AdbMgr.get(ctx).openStream("shell:$cmd 2>&1; echo $marker\$?")
        val sb = StringBuilder()
        val deadline = System.currentTimeMillis() + timeoutMs
        stream.use { s ->
            val input = s.openInputStream()
            val buf = ByteArray(8192)
            while (System.currentTimeMillis() < deadline) {
                val n = try { input.read(buf) } catch (e: Exception) { -1 }
                if (n < 0) break
                sb.append(String(buf, 0, n))
                if (sb.contains(marker) && sb.endsWith("\n")) break
            }
        }
        val text = sb.toString()
        val idx = text.lastIndexOf(marker)
        if (idx < 0) return Out(-1, text)
        val code = text.substring(idx + marker.length).trim().toIntOrNull() ?: -1
        return Out(code, text.substring(0, idx))
    }
}
