package com.hung.thongbaonhanh.opt

import android.content.Context
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import com.hung.thongbaonhanh.core.AppState
import com.hung.thongbaonhanh.core.LogBook
import com.hung.thongbaonhanh.core.Pkg
import com.hung.thongbaonhanh.core.Prefs
import com.hung.thongbaonhanh.core.StepResult
import com.hung.thongbaonhanh.shell.Shell
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.withContext
import kotlinx.coroutines.sync.withLock
import org.json.JSONArray
import org.json.JSONObject

/**
 * Ap dung / doc lai / khoi phuc cau hinh nhan thong bao cho mot goi.
 * Moi buoc: doc gia tri cu -> dat -> doc lai xac nhan. Lenh bi ROM chan duoc bao "bi_chan".
 */
object Optimizer {
    private lateinit var app: Context
    private val lock = Mutex()

    fun init(ctx: Context) { app = ctx.applicationContext; VivoAuto.init(app) }

    // Ten buoc (dung lam khoa cho gia tri cu)
    const val S_DOZE = "doze"
    const val S_RIB = "run_in_bg"
    const val S_RAIB = "run_any_in_bg"
    const val S_NOTIF = "post_notif"
    const val S_BUCKET = "bucket"
    const val S_DATASAVER = "data_saver"
    const val S_AUTOREVOKE = "auto_revoke"
    const val S_HIBERNATE = "hibernation"
    const val S_AUTOSTART = "autostart"
    const val S_BGPOWER = "bg_power"

    val STEP_LABEL = mapOf(
        S_DOZE to "Mien Doze (whitelist)",
        S_RIB to "Cho chay nen (RUN_IN_BACKGROUND)",
        S_RAIB to "Cho chay nen (RUN_ANY_IN_BACKGROUND)",
        S_NOTIF to "Quyen thong bao",
        S_BUCKET to "Standby bucket = active",
        S_DATASAVER to "Mien Tiet kiem du lieu",
        S_AUTOREVOKE to "Khong tu thu hoi quyen",
        S_HIBERNATE to "Khong ngu dong",
        S_AUTOSTART to "Tu khoi chay (vivo)",
        S_BGPOWER to "Pin nen (vivo)",
    )

    private class Ctx(val pkg: String, val uid: Int, val requestsNotif: Boolean)

    private fun pkgCtx(pkg: String): Ctx? = runCatching {
        val pi: PackageInfo = app.packageManager.getPackageInfo(pkg, PackageManager.GET_PERMISSIONS)
        Ctx(pkg, pi.applicationInfo!!.uid, pi.requestedPermissions?.contains("android.permission.POST_NOTIFICATIONS") == true)
    }.getOrNull()

    // ---------------- Doc trang thai ----------------

    private suspend fun sh(c: String) = Shell.run(c)

    private suspend fun dozeWhitelist(): String? = sh("dumpsys deviceidle whitelist")?.takeIf { it.ok }?.out

    /** "user" | "system" | "none" | null (khong doc duoc) */
    private fun dozeState(list: String?, pkg: String): String? {
        list ?: return null
        val lines = list.lines().map { it.trim() }
        return when {
            lines.any { it.startsWith("system,$pkg,") || it.startsWith("system-excidle,$pkg,") } -> "system"
            lines.any { it.startsWith("user,$pkg,") } -> "user"
            else -> "none"
        }
    }

    private suspend fun appop(pkg: String, op: String): String? {
        val r = sh("cmd appops get $pkg $op") ?: return null
        if (!r.ok) return null
        val m = Regex("$op: (\\w+)").find(r.out) ?: return "default"
        return m.groupValues[1]
    }

    /** Che do thuc te: che do rieng cua app, neu khong co thi lay "Default mode" cua he thong. */
    private suspend fun appopEffective(pkg: String, op: String): String? {
        val r = sh("cmd appops get $pkg $op") ?: return null
        if (!r.ok) return null
        Regex("$op: (\\w+)").find(r.out)?.let { return it.groupValues[1] }
        return Regex("Default mode: (\\w+)").find(r.out)?.groupValues?.get(1) ?: "default"
    }

    private suspend fun bucket(pkg: String): Int? = sh("am get-standby-bucket $pkg")?.takeIf { it.ok }?.out?.trim()?.toIntOrNull()

    private suspend fun dataSaverList(): Set<Int>? {
        val r = sh("cmd netpolicy list restrict-background-whitelist") ?: return null
        if (!r.ok) return null
        return Regex("\\d+").findAll(r.out.substringAfter(":", "")).mapNotNull { it.value.toIntOrNull() }.toSet()
    }

    private suspend fun hibernating(pkg: String): Boolean? =
        sh("cmd app_hibernation get-state $pkg")?.takeIf { it.ok }?.out?.trim()?.lowercase()?.let { it == "true" }

    private fun notifGranted(pkg: String) =
        app.packageManager.checkPermission("android.permission.POST_NOTIFICATIONS", pkg) == PackageManager.PERMISSION_GRANTED

    private fun bucketName(b: Int) = when (b) {
        5 -> "exempted"; 10 -> "active"; 20 -> "working_set"; 30 -> "frequent"; 40 -> "rare"; 45 -> "restricted"; else -> null
    }

    // ---------------- Ap dung ----------------

    data class ApplyOutcome(val steps: List<StepResult>, val originals: Map<String, String>)

    /**
     * Ap dung moi buoc cho goi. originals: gia tri cu da luu tu lan truoc (giu nguyen neu da co,
     * de khong ghi de gia tri goc bang gia tri da toi uu).
     */
    private suspend fun applyAll(
        pkg: String, originals: Map<String, String>, reapplyBucket: Boolean = true,
        ui: Boolean = false, prevSteps: List<StepResult> = emptyList(), vivoSteps: Set<String> = setOf(S_AUTOSTART, S_BGPOWER),
        retryBlocked: Boolean = false,
    ): ApplyOutcome? {
        Pkg.require(pkg)
        val c = pkgCtx(pkg) ?: return ApplyOutcome(listOf(StepResult("pkg", StepResult.FAILED, "khong tim thay goi")), originals)
        if (!Shell.available()) return null
        val orig = originals.toMutableMap()
        val steps = ArrayList<StepResult>()

        // 1. Doze whitelist
        run {
            val st = dozeState(dozeWhitelist(), pkg)
            if (st == null) { steps += StepResult(S_DOZE, StepResult.FAILED, "khong doc duoc danh sach"); return@run }
            orig.putIfAbsent(S_DOZE, st)
            if (st == "system") { steps += StepResult(S_DOZE, StepResult.OK, "da co san cua he thong"); return@run }
            if (st != "user") sh("dumpsys deviceidle whitelist +$pkg")
            val after = dozeState(dozeWhitelist(), pkg)
            steps += if (after == "user" || after == "system") StepResult(S_DOZE, StepResult.OK) else StepResult(S_DOZE, StepResult.BLOCKED, "doc lai: $after")
        }

        // 2-3. appops chay nen
        for ((step, op) in listOf(S_RIB to "RUN_IN_BACKGROUND", S_RAIB to "RUN_ANY_IN_BACKGROUND")) {
            val cur = appop(pkg, op)
            if (cur == null) { steps += StepResult(step, StepResult.FAILED, "khong doc duoc"); continue }
            orig.putIfAbsent(step, cur)
            if (cur != "allow") sh("cmd appops set $pkg $op allow")
            val after = appopEffective(pkg, op)
            // Chi "ignore"/"deny" moi la bi han che; "default" (vivo giu nguyen voi mot so app) la khong han che
            steps += when (after) {
                "allow" -> StepResult(step, StepResult.OK)
                "default" -> StepResult(step, StepResult.OK, "mac dinh he thong (khong han che)")
                else -> StepResult(step, StepResult.BLOCKED, "doc lai: $after")
            }
        }

        // 4. Quyen thong bao
        if (c.requestsNotif) {
            val cur = notifGranted(pkg)
            orig.putIfAbsent(S_NOTIF, cur.toString())
            if (!cur) sh("pm grant $pkg android.permission.POST_NOTIFICATIONS")
            steps += if (notifGranted(pkg)) StepResult(S_NOTIF, StepResult.OK) else StepResult(S_NOTIF, StepResult.BLOCKED)
        } else {
            steps += StepResult(S_NOTIF, StepResult.SKIPPED, "app khong khai bao")
        }

        // 5. Standby bucket
        run {
            val cur = bucket(pkg)
            if (cur == null) { steps += StepResult(S_BUCKET, StepResult.FAILED, "khong doc duoc"); return@run }
            orig.putIfAbsent(S_BUCKET, cur.toString())
            if (cur == 5) { steps += StepResult(S_BUCKET, StepResult.OK, "exempted"); return@run }
            if (cur != 10 || reapplyBucket) sh("am set-standby-bucket $pkg active")
            val after = bucket(pkg)
            steps += if (after == 10 || after == 5) StepResult(S_BUCKET, StepResult.OK) else StepResult(S_BUCKET, StepResult.BLOCKED, "doc lai: $after")
        }

        // 6. Mien Tiet kiem du lieu
        run {
            val list = dataSaverList()
            if (list == null) { steps += StepResult(S_DATASAVER, StepResult.FAILED, "khong doc duoc"); return@run }
            val cur = c.uid in list
            orig.putIfAbsent(S_DATASAVER, cur.toString())
            if (!cur) sh("cmd netpolicy add restrict-background-whitelist ${c.uid}")
            steps += if (dataSaverList()?.contains(c.uid) == true) StepResult(S_DATASAVER, StepResult.OK) else StepResult(S_DATASAVER, StepResult.BLOCKED)
        }

        // 7. Khong tu thu hoi quyen khi it dung
        run {
            val op = "AUTO_REVOKE_PERMISSIONS_IF_UNUSED"
            val cur = appop(pkg, op)
            if (cur == null) { steps += StepResult(S_AUTOREVOKE, StepResult.FAILED, "khong doc duoc"); return@run }
            orig.putIfAbsent(S_AUTOREVOKE, cur)
            if (cur != "ignore") sh("cmd appops set $pkg $op ignore")
            val after = appop(pkg, op)
            steps += when (after) {
                "ignore" -> StepResult(S_AUTOREVOKE, StepResult.OK)
                // He thong khong nhan lenh cho app nay (lenh tra ve thanh cong nhung khong luu); khong anh huong thong bao
                "default" -> StepResult(S_AUTOREVOKE, StepResult.SKIPPED, "he thong khong ap dung cho app nay")
                else -> StepResult(S_AUTOREVOKE, StepResult.BLOCKED, "doc lai: $after")
            }
        }

        // 8. Ngu dong
        run {
            val cur = hibernating(pkg)
            if (cur == null) { steps += StepResult(S_HIBERNATE, StepResult.SKIPPED, "ROM khong ho tro lenh"); return@run }
            orig.putIfAbsent(S_HIBERNATE, cur.toString())
            if (cur) sh("cmd app_hibernation set-state $pkg false")
            steps += if (hibernating(pkg) == false) StepResult(S_HIBERNATE, StepResult.OK) else StepResult(S_HIBERNATE, StepResult.BLOCKED)
        }

        // 9-10. Tu khoi dong + pin nen cua vivo: dieu khien man hinh cai dat (chi khi nguoi dung vua thao tac)
        val label = runCatching { app.packageManager.getApplicationInfo(pkg, 0).loadLabel(app.packageManager).toString() }.getOrDefault(pkg)
        for (step in listOf(S_AUTOSTART, S_BGPOWER)) {
            if (step !in vivoSteps) continue
            val prev = prevSteps.firstOrNull { it.step == step }
            if (!ui) {
                // Chay nen: giu ket qua lan truoc (khong tu mo man hinh khi nguoi dung khong dung may)
                steps += prev ?: StepResult(step, StepResult.SKIPPED, "cho lan mo app tiep theo")
                continue
            }
            if (prev?.result == StepResult.OK) { steps += prev; continue }
            // Da thu ma khong duoc: chi thu lai khi nguoi dung bat app / bam dong chu cam (tranh cua so nhay moi lan mo app)
            if (prev?.result == StepResult.BLOCKED && !retryBlocked) { steps += prev; continue }
            val r = if (step == S_AUTOSTART) VivoAuto.setAutostart(pkg, label, true)
            else VivoAuto.setBgPower(pkg, label, VivoAuto.POWER_ALLOW)
            r.before?.let { orig.putIfAbsent(step, it) }
            uiUsed = true
            steps += if (r.ok) StepResult(step, StepResult.OK) else StepResult(step, StepResult.BLOCKED, r.detail)
        }

        steps.forEach { s ->
            if (s.result != StepResult.OK) LogBook.log("cmd", "pkg" to pkg, "step" to s.step, "res" to s.result, "d" to s.detail)
        }
        return ApplyOutcome(steps, orig)
    }

    /** Tra lai gia tri cu. */
    private suspend fun restoreAll(pkg: String, orig: Map<String, String>): List<StepResult>? {
        Pkg.require(pkg)
        if (!Shell.available()) return null
        val c = pkgCtx(pkg)
        val steps = ArrayList<StepResult>()
        fun res(step: String, ok: Boolean, d: String = "") { steps += StepResult(step, if (ok) StepResult.OK else StepResult.BLOCKED, d) }

        orig[S_DOZE]?.let { o ->
            if (o == "none") {
                sh("dumpsys deviceidle whitelist -$pkg")
                res(S_DOZE, dozeState(dozeWhitelist(), pkg) != "user")
            }
        }
        for ((step, op) in listOf(S_RIB to "RUN_IN_BACKGROUND", S_RAIB to "RUN_ANY_IN_BACKGROUND", S_AUTOREVOKE to "AUTO_REVOKE_PERMISSIONS_IF_UNUSED")) {
            val o = orig[step] ?: continue
            if (!Regex("^[a-z_]+$").matches(o)) continue
            sh("cmd appops set $pkg $op $o")
            res(step, appop(pkg, op) == o)
        }
        if (orig[S_NOTIF] == "false" && c != null) {
            sh("pm revoke $pkg android.permission.POST_NOTIFICATIONS")
            res(S_NOTIF, !notifGranted(pkg))
        }
        orig[S_BUCKET]?.toIntOrNull()?.let { b ->
            bucketName(b)?.takeIf { b != 5 }?.let { name ->
                sh("am set-standby-bucket $pkg $name")
                res(S_BUCKET, bucket(pkg) == b, "ve $name")
            }
        }
        if (orig[S_DATASAVER] == "false" && c != null) {
            sh("cmd netpolicy remove restrict-background-whitelist ${c.uid}")
            res(S_DATASAVER, dataSaverList()?.contains(c.uid) == false)
        }
        if (orig[S_HIBERNATE] == "true") {
            sh("cmd app_hibernation set-state $pkg true")
            res(S_HIBERNATE, hibernating(pkg) == true)
        }
        // Tu khoi dong / pin nen: tra ve nhu cu bang man hinh cai dat
        val label = runCatching { app.packageManager.getApplicationInfo(pkg, 0).loadLabel(app.packageManager).toString() }.getOrDefault(pkg)
        if (orig[S_AUTOSTART] == "off") { uiUsed = true; res(S_AUTOSTART, VivoAuto.setAutostart(pkg, label, false).ok) }
        orig[S_BGPOWER]?.takeIf { it != VivoAuto.POWER_ALLOW && it in VivoAuto.POWER_OPTIONS }?.let { o ->
            uiUsed = true; res(S_BGPOWER, VivoAuto.setBgPower(pkg, label, o).ok, "ve $o")
        }
        steps.filter { it.result != StepResult.OK }.forEach { LogBook.log("restore_fail", "pkg" to pkg, "step" to it.step) }
        return steps
    }

    private fun statusOf(steps: List<StepResult>): String =
        if (steps.any { (it.result == StepResult.FAILED || it.result == StepResult.BLOCKED) && it.step != S_AUTOSTART && it.step != S_BGPOWER }) AppState.ERROR else AppState.OK

    /** Co dung man hinh cai dat vivo trong luot vua roi (de dua app ve truoc). */
    @Volatile private var uiUsed = false

    private val UI_REASONS = setOf("user", "user_reapply", "setup_done", "pairing", "app_open")

    private suspend fun uiAllowed(reason: String) = reason.removePrefix("queue:").removePrefix("verify:") in UI_REASONS && VivoAuto.screenUsable()

    private suspend fun backToApp() {
        if (uiUsed) { uiUsed = false; VivoAuto.returnToApp(app.packageName) }
    }

    // ---------------- API cho UI / dich vu ----------------

    /** Nguoi dung bat/tat cong tac. */
    suspend fun setEnabled(pkg: String, enabled: Boolean) {
        if (!Pkg.valid(pkg)) return
        val s = Prefs.app(pkg)
        Prefs.saveApp(s.copy(enabled = enabled, status = if (enabled) AppState.APPLYING else AppState.APPLYING, updatedAt = System.currentTimeMillis()))
        process(pkg)
    }

    /** Xu ly mot goi theo trang thai mong muon (enabled). Neu khong co shell: xep hang cho. */
    // Chay tren luong nen (Dispatchers.IO), khong tren luong giao dien: OriginOS hoan cac tac vu
    // tren luong giao dien cua app dang o duoi nen, lam phan tu dong hoa dung lai cho toi khi
    // nguoi dung quay lai app (da thay tren may that, ban .27).
    suspend fun process(pkg: String, reason: String = "user") = withContext(Dispatchers.IO) {
        try {
            processImpl(pkg, reason)
        } finally {
            withContext(NonCancellable) { backToApp() }
        }
        if (reason == "user" || reason == "user_reapply") notifyDone(pkg)
    }

    /** Bao ngan cho nguoi dung khi bat/tat xong (app da tu quay ve trang chinh). */
    private fun notifyDone(pkg: String) {
        val s = Prefs.app(pkg)
        val label = runCatching { app.packageManager.getApplicationInfo(pkg, 0).loadLabel(app.packageManager).toString() }.getOrDefault(pkg)
        val vivoFail = s.steps.any { (it.step == S_AUTOSTART || it.step == S_BGPOWER) && it.result == StepResult.BLOCKED }
        val msg = when {
            !s.enabled && s.status == AppState.OFF -> "Đã tắt: $label"
            s.status == AppState.PENDING -> "$label: đang chờ quyền hệ thống"
            s.status == AppState.ERROR -> "$label: có bước chưa làm được"
            vivoFail -> "Đã bật $label (chưa bật được tự khởi chạy/pin nền)"
            s.enabled -> "Đã bật xong: $label"
            else -> return
        }
        android.os.Handler(android.os.Looper.getMainLooper()).post {
            android.widget.Toast.makeText(app, msg, android.widget.Toast.LENGTH_LONG).show()
        }
    }

    private suspend fun processImpl(pkg: String, reason: String) = lock.withLock {
        val s = Prefs.app(pkg)
        if (!Shell.available()) Shell.ensure("apply:$pkg")
        val ui = uiAllowed(reason)
        if (s.enabled) {
            var orig0 = s.originals
            var prev0 = s.steps
            // Chuyen ve Can bang: tra pin nen ve nhu cu (neu truoc do app nay da doi)
            if (!s.fast && orig0.containsKey(S_BGPOWER) && ui) {
                val o = orig0[S_BGPOWER]!!
                val label = runCatching { app.packageManager.getApplicationInfo(pkg, 0).loadLabel(app.packageManager).toString() }.getOrDefault(pkg)
                if (o == VivoAuto.POWER_ALLOW || VivoAuto.setBgPower(pkg, label, o).ok) {
                    uiUsed = true
                    orig0 = orig0 - S_BGPOWER
                    prev0 = prev0.filter { it.step != S_BGPOWER }
                }
            }
            val vivo = if (s.fast) setOf(S_AUTOSTART, S_BGPOWER) else setOf(S_AUTOSTART)
            val r = applyAll(pkg, orig0, ui = ui, prevSteps = prev0, vivoSteps = vivo, retryBlocked = reason in setOf("user", "user_reapply"))
            if (r == null) {
                Prefs.saveApp(s.copy(status = AppState.PENDING, updatedAt = System.currentTimeMillis()))
                LogBook.log("queued", "pkg" to pkg, "op" to "apply", "net" to LogBook.netType(app))
                return@withLock
            }
            val auto = autostartLabel(r.steps, s.autostart)
            val st = s.copy(status = statusOf(r.steps), steps = r.steps, originals = r.originals, autostart = auto, updatedAt = System.currentTimeMillis())
            Prefs.saveApp(st)
            LogBook.log("apply", "pkg" to pkg, "reason" to reason, "status" to st.status,
                "steps" to r.steps.joinToString(",") { "${it.step}:${it.result}" })
            syncRestore()
        } else {
            if (s.originals.isEmpty()) {
                Prefs.saveApp(s.copy(status = AppState.OFF, steps = emptyList()))
                return@withLock
            }
            val r = if (ui) restoreAll(pkg, s.originals) else restoreAll(pkg, s.originals - setOf(S_AUTOSTART, S_BGPOWER))
            if (r == null) {
                Prefs.saveApp(s.copy(status = AppState.PENDING, updatedAt = System.currentTimeMillis()))
                LogBook.log("queued", "pkg" to pkg, "op" to "restore", "net" to LogBook.netType(app))
                return@withLock
            }
            val failed = r.any { it.result != StepResult.OK }
            LogBook.log("restore", "pkg" to pkg, "ok" to !failed, "steps" to r.joinToString(",") { "${it.step}:${it.result}" })
            if (failed) Prefs.saveApp(s.copy(status = AppState.ERROR, steps = r))
            else Prefs.saveApp(AppState(pkg, autostart = s.autostart))
            syncRestore()
        }
    }

    private fun autostartLabel(steps: List<StepResult>, prev: String): String {
        val a = steps.firstOrNull { it.step == S_AUTOSTART } ?: return prev
        return when {
            a.result == StepResult.OK -> AppState.AUTOSTART_ON
            else -> prev
        }
    }

    /** Doi che do cua mot app (Can bang / Nhanh toi da) va ap dung ngay. */
    suspend fun setFast(pkg: String, fast: Boolean) {
        if (!Pkg.valid(pkg)) return
        Prefs.saveApp(Prefs.app(pkg).copy(fast = fast))
        LogBook.log("mode", "pkg" to pkg, "fast" to fast)
        if (Prefs.app(pkg).enabled) process(pkg, "user")
    }

    /** App Nhanh toi da: dat lai standby bucket moi gio (he thong tu ha bucket theo thoi gian). */
    suspend fun refreshFastBuckets() {
        if (System.currentTimeMillis() - Prefs.lastFastBucket < 3600_000L) return
        val fast = Prefs.apps.value.values.filter { it.enabled && it.fast }
        if (fast.isEmpty() || !Shell.available()) return
        Prefs.lastFastBucket = System.currentTimeMillis()
        fast.forEach { s -> if (bucket(s.pkg).let { it != null && it != 10 && it != 5 }) sh("am set-standby-bucket ${s.pkg} active") }
    }

    /** Xu ly hang doi (khi co Wi-Fi / shell tro lai). */
    suspend fun flushPending(reason: String) {
        // APPLYING: chi lay lai khi da treo lau (vd. app bi tat giua chung), tranh lam 2 lan khi dang lam do
        val stale = System.currentTimeMillis() - 5 * 60_000L
        val pend = Prefs.apps.value.values.filter { it.status == AppState.PENDING || (it.status == AppState.APPLYING && it.updatedAt < stale) }
        if (pend.isEmpty()) return
        if (!Shell.available() && !Shell.ensure("flush:$reason")) return
        pend.forEach { process(it.pkg, "queue:$reason") }
    }

    /**
     * Kiem tra lai moi app dang bat (sau reboot, cap nhat he thong, dinh ky). Buoc nao bi reset thi
     * ap dung lai va ghi log "bi_reset".
     */
    suspend fun verifyAll(reason: String) {
        if (!Shell.available()) return
        val before = Prefs.apps.value.values.filter { it.enabled }
        for (s in before) {
            val wasOk = s.steps.filter { it.result == StepResult.OK }.map { it.step }.toSet()
            // Doc nhanh truoc khi ap dung lai de phat hien bi reset
            val resets = detectResets(s.pkg, wasOk)
            if (resets.isNotEmpty()) LogBook.log("bi_reset", "pkg" to s.pkg, "steps" to resets.joinToString(","), "reason" to reason)
            process(s.pkg, "verify:$reason")
        }
        applyCore(reason)
        Prefs.lastFullVerify = System.currentTimeMillis()
    }

    private suspend fun detectResets(pkg: String, wasOk: Set<String>): List<String> {
        val out = ArrayList<String>()
        if (S_DOZE in wasOk && dozeState(dozeWhitelist(), pkg) == "none") out += S_DOZE
        if (S_RAIB in wasOk && appop(pkg, "RUN_ANY_IN_BACKGROUND").let { it != null && it != "allow" }) out += S_RAIB
        if (S_BUCKET in wasOk && bucket(pkg).let { it != null && it != 10 && it != 5 }) out += S_BUCKET
        return out
    }

    // ---------------- Bo Google + chinh app nay ----------------

    /** Ap dung cho Play services, Google Services Framework, Play Store va chinh app nay. */
    suspend fun applyCore(reason: String) = withContext(Dispatchers.IO) { applyCoreImpl(reason) }

    private suspend fun applyCoreImpl(reason: String) = lock.withLock {
        if (!Shell.available()) return@withLock
        val origAll = Prefs.coreOriginals?.let { runCatching { JSONObject(it) }.getOrNull() } ?: JSONObject()
        val stepsAll = JSONObject()
        val prevCore = coreSteps()
        val ui = uiAllowed(reason)
        val targets = listOf(app.packageName) + Pkg.GOOGLE_CORE
        for (p in targets) {
            if (pkgCtx(p) == null) continue
            // Bat lai neu bi tat (chi bo Google)
            if (p != app.packageName && runCatching { !app.packageManager.getApplicationInfo(p, 0).enabled }.getOrDefault(false)) {
                val r = sh("pm enable $p")
                LogBook.log("gms_enable", "pkg" to p, "ok" to (r?.ok == true))
            }
            val prev = origAll.optJSONObject(p)?.let { j -> j.keys().asSequence().associateWith { j.getString(it) } } ?: emptyMap()
            val vivo = when (p) {
                app.packageName -> setOf(S_AUTOSTART, S_BGPOWER)
                Pkg.GMS -> setOf(S_BGPOWER)
                else -> emptySet()
            }
            val r = applyAll(p, prev, ui = ui, prevSteps = prevCore[p] ?: emptyList(), vivoSteps = vivo) ?: continue
            origAll.put(p, JSONObject(r.originals))
            stepsAll.put(p, JSONArray().apply { r.steps.forEach { put(it.toJson()) } })
        }
        backToApp()
        Prefs.coreOriginals = origAll.toString()
        Prefs.coreSteps = stepsAll.toString()
        coreSteps()[app.packageName]?.let { st ->
            if (st.any { it.step == S_AUTOSTART && it.result == StepResult.OK }) Prefs.selfAutostartConfirmed = true
        }
        LogBook.log("apply_core", "reason" to reason)
        syncRestore()
    }

    fun coreSteps(): Map<String, List<StepResult>> {
        val j = Prefs.coreSteps?.let { runCatching { JSONObject(it) }.getOrNull() } ?: return emptyMap()
        return j.keys().asSequence().associateWith { k ->
            val a = j.getJSONArray(k)
            (0 until a.length()).map { StepResult.fromJson(a.getJSONObject(it)) }
        }
    }

    // ---------------- Khoi phuc khi go app ----------------

    /** Lenh shell tra lai gia tri cu cho mot goi (chi phan lam duoc bang lenh). */
    private fun restoreLines(pkg: String, orig: Map<String, String>): List<String> {
        if (!Pkg.valid(pkg)) return emptyList()
        val uid = runCatching { app.packageManager.getApplicationInfo(pkg, 0).uid }.getOrNull()
        val l = ArrayList<String>()
        if (orig[S_DOZE] == "none") l += "dumpsys deviceidle whitelist -$pkg"
        for ((step, op) in listOf(S_RIB to "RUN_IN_BACKGROUND", S_RAIB to "RUN_ANY_IN_BACKGROUND", S_AUTOREVOKE to "AUTO_REVOKE_PERMISSIONS_IF_UNUSED")) {
            val o = orig[step] ?: continue
            val set = if (step == S_AUTOREVOKE) "ignore" else "allow"
            if (o != set && Regex("^[a-z_]+$").matches(o)) l += "cmd appops set $pkg $op $o"
        }
        if (orig[S_NOTIF] == "false") l += "pm revoke $pkg android.permission.POST_NOTIFICATIONS"
        orig[S_BUCKET]?.toIntOrNull()?.takeIf { it != 5 }?.let { b -> bucketName(b)?.let { l += "am set-standby-bucket $pkg $it" } }
        if (orig[S_DATASAVER] == "false" && uid != null) l += "cmd netpolicy remove restrict-background-whitelist $uid"
        if (orig[S_HIBERNATE] == "true") l += "cmd app_hibernation set-state $pkg true"
        return l
    }

    /**
     * Gui kich ban khoi phuc cho tien trinh shell nen. Khi app bi go, tien trinh nay thay APK bien mat
     * va chay kich ban de tra moi cai dat ve nhu cu.
     */
    fun syncRestore(force: Boolean = false): Boolean {
        val sb = StringBuilder("#!/system/bin/sh\n# ThongBaoNhanh: tra lai cai dat cu khi app bi go\n")
        Prefs.apps.value.values.filter { it.originals.isNotEmpty() }.forEach { s ->
            restoreLines(s.pkg, s.originals).forEach { sb.append(it).append(" >/dev/null 2>&1\n") }
        }
        Prefs.coreOriginals?.let { runCatching { JSONObject(it) }.getOrNull() }?.let { all ->
            for (p in all.keys()) {
                if (p == app.packageName) continue
                val j = all.getJSONObject(p)
                restoreLines(p, j.keys().asSequence().associateWith { j.getString(it) }).forEach { sb.append(it).append(" >/dev/null 2>&1\n") }
            }
        }
        val script = sb.toString()
        if (!force && script == lastRestoreScript && System.currentTimeMillis() - lastRestoreSync < 3600_000L) return true
        val ok = Shell.saveRestore(script)
        if (ok) { lastRestoreScript = script; lastRestoreSync = System.currentTimeMillis() }
        LogBook.log("restore_script", "ok" to ok, "lines" to script.count { it == '\n' } - 2)
        return ok
    }

    @Volatile private var lastRestoreScript: String? = null
    @Volatile private var lastRestoreSync = 0L

    /** Go toan bo: tra lai gia tri cu cho moi app va bo Google. */
    suspend fun restoreEverything(): Boolean {
        if (!Shell.available() && !Shell.ensure("restore_all")) return false
        Prefs.apps.value.values.filter { it.enabled || it.originals.isNotEmpty() }.forEach {
            Prefs.saveApp(it.copy(enabled = false))
            process(it.pkg, "restore_all")
        }
        lock.withLock {
            val origAll = Prefs.coreOriginals?.let { runCatching { JSONObject(it) }.getOrNull() } ?: return@withLock
            for (p in origAll.keys()) {
                val j = origAll.getJSONObject(p)
                restoreAll(p, j.keys().asSequence().associateWith { j.getString(it) })
            }
            Prefs.coreOriginals = null
            Prefs.coreSteps = null
        }
        LogBook.log("restore_everything")
        syncRestore()
        return true
    }
}
