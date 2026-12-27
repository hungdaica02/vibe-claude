package com.hung.thongbaonhanh.shell

import org.json.JSONObject
import java.io.BufferedReader
import java.io.File
import java.io.InputStreamReader
import java.net.InetAddress
import java.net.ServerSocket
import java.net.Socket
import java.security.MessageDigest
import java.util.concurrent.TimeUnit
import kotlin.concurrent.thread
import kotlin.system.exitProcess

/**
 * Tien trinh nen chay voi quyen shell (uid 2000), duoc khoi dong qua ADB bang app_process
 * (cach lam giong Shizuku, nhung nhung ngay trong app). Song cho den khi khoi dong lai may,
 * ke ca khi roi Wi-Fi hoac tat go loi khong day.
 *
 * Bao mat: chi lang nghe 127.0.0.1, moi yeu cau phai kem token bi mat (truyen qua bien moi truong
 * luc khoi dong, app khac khong doc duoc). Tu thoat khi file APK khong con (go app / cap nhat).
 *
 * Giao thuc: moi ket noi mot dong JSON {"t":token,"op":"exec|ping|exit","c":lenh,"to":ms}
 * -> mot dong JSON {"code":int,"out":"..."}.
 */
object ShellServer {
    const val PROTOCOL = 2

    @JvmStatic
    fun main(args: Array<String>) {
        val port = args.getOrNull(0)?.toIntOrNull() ?: exitProcess(2)
        val token = System.getenv("TBN_TOKEN")?.takeIf { it.length >= 32 } ?: exitProcess(3)
        val apk = System.getenv("CLASSPATH") ?: ""
        val tokenHash = sha(token)

        val server = try {
            ServerSocket(port, 16, InetAddress.getByName("127.0.0.1"))
        } catch (e: Exception) {
            exitProcess(4)
        }

        // Tu thoat khi APK bi go/cap nhat
        thread(isDaemon = true, name = "apk-watch") {
            while (true) {
                Thread.sleep(60_000)
                if (apk.isNotEmpty() && !File(apk).exists()) {
                    runCatching { server.close() }
                    exitProcess(0)
                }
            }
        }

        while (true) {
            val s = try { server.accept() } catch (e: Exception) { break }
            thread(isDaemon = true) { handle(s, tokenHash) }
        }
        exitProcess(0)
    }

    private fun handle(s: Socket, tokenHash: ByteArray) {
        s.use { sock ->
            runCatching {
                sock.soTimeout = 15_000
                val reader = BufferedReader(InputStreamReader(sock.getInputStream()))
                val line = reader.readLine() ?: return
                val req = JSONObject(line)
                if (!MessageDigest.isEqual(sha(req.optString("t")), tokenHash)) {
                    reply(sock, JSONObject().put("code", -401).put("out", "unauthorized"))
                    return
                }
                when (req.optString("op")) {
                    "ping" -> reply(
                        sock,
                        JSONObject().put("code", 0).put("uid", android.os.Process.myUid())
                            .put("pid", android.os.Process.myPid()).put("proto", PROTOCOL),
                    )
                    "exit" -> {
                        reply(sock, JSONObject().put("code", 0))
                        exitProcess(0)
                    }
                    "exec" -> {
                        val (code, out) = exec(req.getString("c"), req.optLong("to", 20_000))
                        reply(sock, JSONObject().put("code", code).put("out", out))
                    }
                    else -> reply(sock, JSONObject().put("code", -400).put("out", "bad op"))
                }
            }
        }
    }

    private fun exec(cmd: String, timeoutMs: Long): Pair<Int, String> {
        val p = ProcessBuilder("sh", "-c", cmd).redirectErrorStream(true).start()
        p.outputStream.close()
        val sb = StringBuilder()
        val reader = thread(isDaemon = true) {
            runCatching {
                p.inputStream.bufferedReader().use { r ->
                    val buf = CharArray(8192)
                    while (true) {
                        val n = r.read(buf)
                        if (n < 0) break
                        synchronized(sb) { if (sb.length < 2_000_000) sb.append(buf, 0, n) }
                    }
                }
            }
        }
        val done = p.waitFor(timeoutMs, TimeUnit.MILLISECONDS)
        if (!done) {
            p.destroyForcibly()
            reader.join(1000)
            return -124 to synchronized(sb) { sb.toString() } + "\n[timeout]"
        }
        reader.join(2000)
        return p.exitValue() to synchronized(sb) { sb.toString() }
    }

    private fun reply(s: Socket, o: JSONObject) {
        val w = s.getOutputStream()
        w.write((o.toString() + "\n").toByteArray())
        w.flush()
    }

    private fun sha(s: String): ByteArray = MessageDigest.getInstance("SHA-256").digest(s.toByteArray())
}
