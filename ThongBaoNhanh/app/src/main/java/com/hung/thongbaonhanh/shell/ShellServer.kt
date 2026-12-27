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
    const val PROTOCOL = 4
    const val RESTORE_FILE = "/data/local/tmp/tbn_restore.sh"

    @JvmStatic
    fun main(args: Array<String>) {
        val port = args.getOrNull(0)?.toIntOrNull() ?: run { System.err.println("tbn: thieu cong"); exitProcess(2) }
        val token = System.getenv("TBN_TOKEN")?.trim()?.takeIf { it.length >= 32 }
            ?: run { System.err.println("tbn: thieu token (len=${System.getenv("TBN_TOKEN")?.length})"); exitProcess(3) }
        System.err.println("tbn: start port=$port uid=${android.os.Process.myUid()}")
        val apk = System.getenv("CLASSPATH") ?: ""
        val pkg = args.getOrNull(1)?.takeIf { Regex("^[a-zA-Z0-9_.]+$").matches(it) } ?: ""
        apkPath = apk
        val tokenHash = sha(token)

        val server = try {
            ServerSocket(port, 16, InetAddress.getByName("127.0.0.1"))
        } catch (e: Exception) {
            System.err.println("tbn: khong mo duoc cong $port: $e")
            exitProcess(4)
        }

        // APK bien mat: cap nhat app -> chi thoat; go app -> tra lai moi cai dat cu, don sach roi thoat
        thread(isDaemon = true, name = "apk-watch") {
            while (true) {
                Thread.sleep(5_000)
                if (apk.isEmpty() || File(apk).exists()) continue
                var installed = pkg.isEmpty()
                for (i in 0 until 6) { // cho tien trinh cai dat ket thuc
                    if (!installed && exec("pm path $pkg", 10_000).second.contains("package:")) installed = true
                    if (installed) break
                    Thread.sleep(2_000)
                }
                if (!installed) {
                    System.err.println("tbn: app da bi go, khoi phuc cai dat")
                    if (File(RESTORE_FILE).exists()) exec("sh $RESTORE_FILE", 120_000)
                    exec("rm -f /data/local/tmp/tbn_*", 5_000)
                }
                runCatching { server.close() }
                exitProcess(0)
            }
        }

        while (true) {
            val s = try { server.accept() } catch (e: Exception) { break }
            thread(isDaemon = true) { handle(s, tokenHash) }
        }
        exitProcess(0)
    }

    @Volatile private var apkPath = ""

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
                            .put("pid", android.os.Process.myPid()).put("proto", PROTOCOL).put("apk", apkPath),
                    )
                    "exit" -> {
                        reply(sock, JSONObject().put("code", 0))
                        exitProcess(0)
                    }
                    "save_restore" -> {
                        val f = File(RESTORE_FILE)
                        val tmp = File("$RESTORE_FILE.tmp")
                        tmp.writeText(req.getString("s"))
                        val ok = tmp.renameTo(f)
                        reply(sock, JSONObject().put("code", if (ok) 0 else 1))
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
