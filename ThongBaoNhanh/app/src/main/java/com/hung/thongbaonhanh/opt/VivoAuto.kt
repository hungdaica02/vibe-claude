package com.hung.thongbaonhanh.opt

import com.hung.thongbaonhanh.core.LogBook
import com.hung.thongbaonhanh.core.Pkg
import com.hung.thongbaonhanh.shell.Shell
import kotlinx.coroutines.delay
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

/**
 * Tu bat "Tu dong khoi dong" va "Cho phep su dung pin ngam" tren OriginOS bang cach dieu khien man hinh
 * cai dat cua vivo qua quyen shell (uiautomator dump + input tap). Khong dung quyen Tro nang.
 *
 * Ly do: bang du lieu cua vivo khong cho shell ghi (can quyen rieng com.vivo.permissionmanager.provider.write),
 * va tren OriginOS 7 bang start_bg_activity khong con la noi luu trang thai that. Trang thai duoc doc lai
 * tu chinh cong tac / nut chon tren man hinh sau khi cham (da thu tren vivo X300 Pro, OriginOS 7).
 * Chi chay khi man hinh dang bat va nguoi dung vua thao tac.
 */
object VivoAuto {
    private const val AUTOSTART_ACT = "com.vivo.permissionmanager/.activity.BgStartUpManagerActivity"
    private const val BGPOWER_ACT = "com.iqoo.powersaving/.BackgroundHighUsageActivity"
    private const val DUMP = "/data/local/tmp/tbn_ui.xml"
    const val POWER_ALLOW = "Cho phép sử dụng pin ngầm"
    val POWER_OPTIONS = listOf("Kiểm soát pin thông minh dưới nền", POWER_ALLOW, "Hạn chế sử dụng pin ngầm")

    private val lock = Mutex()
    private lateinit var appCtx: android.content.Context
    fun init(ctx: android.content.Context) { appCtx = ctx.applicationContext }

    private data class Node(val text: String, val cls: String, val checked: Boolean, val x1: Int, val y1: Int, val x2: Int, val y2: Int) {
        val cx get() = (x1 + x2) / 2
        val cy get() = (y1 + y2) / 2
    }

    private val nodeRe = Regex("<node [^>]*?>")
    private fun attr(s: String, name: String) = Regex("$name=\"([^\"]*)\"").find(s)?.groupValues?.get(1) ?: ""

    @Volatile private var lastStep = ""
    private fun step(s: String) { lastStep = s; android.util.Log.i("TBN", "vivo: $s") }

    private suspend fun dump(): List<Node>? {
        step("dump")
        AutoBanner.paused = true
        val t0 = System.currentTimeMillis()
        val r0 = Shell.run("uiautomator dump $DUMP >/dev/null 2>&1; cat $DUMP; rm -f $DUMP", 15_000)
        AutoBanner.paused = false
        step("dump xong ${System.currentTimeMillis() - t0}ms code=${r0?.code} len=${r0?.out?.length}")
        val r = r0 ?: return null
        if (!r.out.contains("<hierarchy")) { LogBook.log("vivo_dump_fail", "code" to r.code, "out" to r.out.take(200)); return null }
        return nodeRe.findAll(r.out).mapNotNull { m ->
            val s = m.value
            val b = Regex("\\[(\\d+),(\\d+)\\]\\[(\\d+),(\\d+)\\]").find(attr(s, "bounds")) ?: return@mapNotNull null
            val (x1, y1, x2, y2) = b.destructured
            Node(unescape(attr(s, "text")), attr(s, "class"), attr(s, "checked") == "true", x1.toInt(), y1.toInt(), x2.toInt(), y2.toInt())
        }.toList()
    }

    private fun unescape(s: String) = s.replace("&amp;", "&").replace("&lt;", "<").replace("&gt;", ">").replace("&quot;", "\"").replace("&#10;", "\n")

    private suspend fun tap(n: Node) { Shell.run("input tap ${n.cx} ${n.cy}") }

    private suspend fun open(act: String): Boolean {
        // Mo task moi de danh sach bat dau tu dau
        step("open $act")
        val r = Shell.run("am start -W -f 0x10008000 -n $act", 10_000)
        step("open xong code=${r?.code}")
        if (r == null || !r.ok || r.out.contains("Error")) return false
        val pkg = act.substringBefore('/')
        repeat(10) { // cho dung man hinh len tren cung
            delay(400)
            if (topPackage() == pkg) { delay(500); return true }
        }
        return false
    }

    /** Goi dang o tren cung man hinh. */
    private suspend fun topPackage(): String? =
        Shell.run("dumpsys activity activities | grep -m1 topResumedActivity", 5_000)?.out
            ?.let { Regex("u0 ([a-zA-Z0-9_.]+)/").find(it)?.groupValues?.get(1) }

    /** Dong man hinh cai dat cua vivo (chi bam Back khi no con mo, khong thoat khoi app nay). */
    private suspend fun closeScreens() {
        repeat(3) {
            val top = topPackage() ?: return
            if (top != "com.vivo.permissionmanager" && top != "com.iqoo.powersaving" && top != "com.iqoo.secure") return
            Shell.run("input keyevent 4"); delay(400)
        }
    }

    private suspend fun back(times: Int = 1) { repeat(times) { Shell.run("input keyevent 4"); delay(300) } }

    /** Cuon danh sach tim dong co ten app; tra ve (danh sach node hien tai, node ten) */
    private suspend fun findRow(label: String): Pair<List<Node>, Node>? {
        var prevSig = ""
        repeat(25) {
            val nodes = dump() ?: return null
            nodes.firstOrNull { it.text == label }?.let { return nodes to it }
            val sig = nodes.joinToString("|") { it.text }
            if (sig == prevSig) return null // het danh sach
            prevSig = sig
            val root = nodes.firstOrNull() ?: return null
            val x = (root.x1 + root.x2) / 2
            step("swipe $it")
            // Vuot cham (it quan tinh) va cho danh sach dung han, tranh cham lech sang dong khac
            Shell.run("input swipe $x ${(root.y2 * 0.75).toInt()} $x ${(root.y2 * 0.40).toInt()} 700")
            delay(1200)
        }
        return null
    }

    data class Result(val ok: Boolean, val before: String?, val detail: String)

    /** Dat tu khoi dong cua app co ten label thanh on/off. before = "on"/"off". */
    suspend fun setAutostart(pkg: String, label: String, on: Boolean): Result = lock.withLock {
        Pkg.require(pkg)
        AutoBanner.ensurePermission(appCtx)
        AutoBanner.show(appCtx)
        val r = try {
            withTimeoutOrNull(90_000) { autostartImpl(label, on) } ?: Result(false, null, "qua thoi gian: ${lastStep}")
        } catch (e: kotlinx.coroutines.CancellationException) {
            // Bi huy giua chung (vd. dich vu bi khoi dong lai): van dong man hinh va ghi log
            LogBook.log("vivo_ui_cancelled", "step" to lastStep)
            throw e
        } finally { withContext(NonCancellable) { closeScreens() }; AutoBanner.hideSoon() }
        LogBook.log("vivo_autostart_ui", "pkg" to pkg, "on" to on, "ok" to r.ok, "before" to r.before, "d" to r.detail)
        r
    }

    private suspend fun autostartImpl(label: String, on: Boolean): Result {
        run {
            if (!open(AUTOSTART_ACT)) return Result(false, null, "khong mo duoc man hinh tu khoi dong")
            val (nodes, row) = findRow(label) ?: return Result(false, null, "khong thay app trong danh sach")
            val sw = switchFor(nodes, row) ?: return Result(false, null, "khong thay cong tac")
            val before = if (sw.checked) "on" else "off"
            if (sw.checked == on) return Result(true, before, "da dung san")
            tap(sw)
            var after: Node? = null
            for (i in 0 until 3) {
                delay(800)
                after = dump()?.let { n -> n.firstOrNull { it.text == label }?.let { switchFor(n, it) } }
                if (after?.checked == on) break
            }
            val ok = after?.checked == on
            return Result(ok, before, if (ok) "da cham cong tac" else "cham xong nhung doc lai khong dung")
        }
    }

    /** Cong tac nho nam cung hang voi ten app (ben phai). */
    private fun switchFor(nodes: List<Node>, row: Node): Node? =
        nodes.filter { it.cls.endsWith("Switch") && it.x1 > row.x2 && row.cy in it.y1..it.y2 && (it.x2 - it.x1) < 400 }
            .minByOrNull { it.x2 - it.x1 }

    /** Dat che do pin nen. option: mot trong POWER_OPTIONS. before = ten che do cu. */
    suspend fun setBgPower(pkg: String, label: String, option: String): Result = lock.withLock {
        Pkg.require(pkg)
        AutoBanner.ensurePermission(appCtx)
        AutoBanner.show(appCtx)
        val r = try {
            withTimeoutOrNull(150_000) {
                var res = bgPowerImpl(label, option)
                // Doc nham trang (man hinh dang chuyen canh): dong lai va lam them mot lan
                if (!res.ok && res.detail.startsWith("khong thay lua chon")) { closeScreens(); res = bgPowerImpl(label, option) }
                res
            } ?: Result(false, null, "qua thoi gian: ${lastStep}")
        } catch (e: kotlinx.coroutines.CancellationException) {
            // Bi huy giua chung (vd. dich vu bi khoi dong lai): van dong man hinh va ghi log
            LogBook.log("vivo_ui_cancelled", "step" to lastStep)
            throw e
        } finally { withContext(NonCancellable) { closeScreens() }; AutoBanner.hideSoon() }
        LogBook.log("vivo_bgpower_ui", "pkg" to pkg, "opt" to option, "ok" to r.ok, "before" to r.before, "d" to r.detail)
        r
    }

    private suspend fun bgPowerImpl(label: String, option: String): Result {
        run {
            if (!open(BGPOWER_ACT)) return Result(false, null, "khong mo duoc man hinh pin nen")
            val (_, row) = findRow(label) ?: return Result(false, null, "khong thay app trong danh sach")
            tap(row)
            delay(1500)
            var nodes: List<Node>? = null
            for (i in 0 until 5) { // cho trang chi tiet hien xong (co nut chon)
                if (i > 0) delay(800)
                nodes = dump()
                if (nodes != null && currentOption(nodes) != null) break
            }
            nodes ?: return Result(false, null, "khong doc duoc man hinh")
            // Bat buoc dung trang cua app nay (ten app o dau trang); sai thi dung, khong chon gi
            if (nodes.none { it.text == label }) return Result(false, null, "mo nham trang, khong doi gi")
            val before = currentOption(nodes)
            if (before == option) return Result(true, before, "da dung san")
            val target = nodes.firstOrNull { it.text == option }
                ?: return Result(false, before, "khong thay lua chon '$option' (trang: ${nodes.filter { it.text.isNotBlank() }.take(3).joinToString(" / ") { it.text.take(30) }})")
            tap(target)
            var after: String? = null
            var last: List<Node>? = null
            for (i in 0 until 5) {
                delay(800)
                last = dump()
                after = last?.let { currentOption(it) }
                if (after == option) break
            }
            if (after == null) LogBook.log("vivo_radio_read_fail", "radios" to last?.filter { it.cls.endsWith("RadioButton") }
                ?.joinToString(";") { "${it.checked}@${it.cy}" }, "texts" to last?.filter { it.text in POWER_OPTIONS }?.joinToString(";") { "${it.text.take(12)}@${it.y1}-${it.y2}" })
            val ok = after == option
            return Result(ok, before, if (ok) "da chon" else "doc lai: $after")
        }
    }

    /** Lua chon dang duoc chon: nut RadioButton checked nam cung hang voi chu cua lua chon. */
    private fun currentOption(nodes: List<Node>): String? {
        val radio = nodes.firstOrNull { it.cls.endsWith("RadioButton") && it.checked } ?: return null
        return POWER_OPTIONS.firstOrNull { opt ->
            nodes.any { it.text == opt && radio.cy in (it.y1 - 60)..(it.y2 + 60) }
        }
    }

    /** Dua app nay ve truoc sau khi tu dong hoa. */
    suspend fun returnToApp(myPkg: String) { Shell.run("am start -n $myPkg/.ui.MainActivity") }

    /** Man hinh dang bat va khong khoa: moi duoc tu dong hoa. */
    suspend fun screenUsable(): Boolean {
        val r = Shell.run("dumpsys window | grep -E 'mDreamingLockscreen|mShowingLockscreen|isKeyguardShowing'", 5_000)?.out ?: return false
        return !Regex("(mShowingLockscreen|isKeyguardShowing)=true").containsMatchIn(r)
    }
}
