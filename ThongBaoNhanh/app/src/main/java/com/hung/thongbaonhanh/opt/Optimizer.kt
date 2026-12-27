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
import kotlinx.coroutines.sync.Mutex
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

    fun init(ctx: Context) { app = ctx.applicationContext }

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
    private suspend fun applyAll(pkg: String, originals: Map<String, String>, reapplyBucket: Boolean = true): ApplyOutcome? {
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
            val after = appop(pkg, op)
            steps += if (after == "allow") StepResult(step, StepResult.OK) else StepResult(step, StepResult.BLOCKED, "doc lai: $after")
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
            steps += if (after == "ignore") StepResult(S_AUTOREVOKE, StepResult.OK) else StepResult(S_AUTOREVOKE, StepResult.BLOCKED, "doc lai: $after")
        }

        // 8. Ngu dong
        run {
            val cur = hibernating(pkg)
            if (cur == null) { steps += StepResult(S_HIBERNATE, StepResult.SKIPPED, "ROM khong ho tro lenh"); return@run }
            orig.putIfAbsent(S_HIBERNATE, cur.toString())
            if (cur) sh("cmd app_hibernation set-state $pkg false")
            steps += if (hibernating(pkg) == false) StepResult(S_HIBERNATE, StepResult.OK) else StepResult(S_HIBERNATE, StepResult.BLOCKED)
        }

        // 9. Tu khoi chay vivo (neu ROM cho doc/ghi bang lenh)
        run {
            val raw = Vivo.autostartRaw(pkg)
            steps += StepResult(S_AUTOSTART, StepResult.SKIPPED,
                if (raw == null) "khong dat duoc bang lenh, mo man hinh cai dat" else "ROM tra ve currentstate=$raw, chua xac minh; mo man hinh cai dat")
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
        steps.filter { it.result != StepResult.OK }.forEach { LogBook.log("restore_fail", "pkg" to pkg, "step" to it.step) }
        return steps
    }

    private fun statusOf(steps: List<StepResult>): String =
        if (steps.any { it.result == StepResult.FAILED || it.result == StepResult.BLOCKED }) AppState.ERROR else AppState.OK

    // ---------------- API cho UI / dich vu ----------------

    /** Nguoi dung bat/tat cong tac. */
    suspend fun setEnabled(pkg: String, enabled: Boolean) {
        if (!Pkg.valid(pkg)) return
        val s = Prefs.app(pkg)
        Prefs.saveApp(s.copy(enabled = enabled, status = if (enabled) AppState.APPLYING else AppState.APPLYING, updatedAt = System.currentTimeMillis()))
        process(pkg)
    }

    /** Xu ly mot goi theo trang thai mong muon (enabled). Neu khong co shell: xep hang cho. */
    suspend fun process(pkg: String, reason: String = "user") = lock.withLock {
        val s = Prefs.app(pkg)
        if (!Shell.available()) Shell.ensure("apply:$pkg")
        if (s.enabled) {
            val r = applyAll(pkg, s.originals)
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
        } else {
            if (s.originals.isEmpty()) {
                Prefs.saveApp(s.copy(status = AppState.OFF, steps = emptyList()))
                return@withLock
            }
            val r = restoreAll(pkg, s.originals)
            if (r == null) {
                Prefs.saveApp(s.copy(status = AppState.PENDING, updatedAt = System.currentTimeMillis()))
                LogBook.log("queued", "pkg" to pkg, "op" to "restore", "net" to LogBook.netType(app))
                return@withLock
            }
            val failed = r.any { it.result != StepResult.OK }
            LogBook.log("restore", "pkg" to pkg, "ok" to !failed, "steps" to r.joinToString(",") { "${it.step}:${it.result}" })
            if (failed) Prefs.saveApp(s.copy(status = AppState.ERROR, steps = r))
            else Prefs.saveApp(AppState(pkg, autostart = s.autostart))
        }
    }

    private fun autostartLabel(steps: List<StepResult>, prev: String): String {
        val a = steps.firstOrNull { it.step == S_AUTOSTART } ?: return prev
        return when {
            a.result == StepResult.OK -> AppState.AUTOSTART_ON
            else -> prev
        }
    }

    /** Xu ly hang doi (khi co Wi-Fi / shell tro lai). */
    suspend fun flushPending(reason: String) {
        val pend = Prefs.apps.value.values.filter { it.status == AppState.PENDING || it.status == AppState.APPLYING }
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
    suspend fun applyCore(reason: String) = lock.withLock {
        if (!Shell.available()) return@withLock
        val origAll = Prefs.coreOriginals?.let { runCatching { JSONObject(it) }.getOrNull() } ?: JSONObject()
        val stepsAll = JSONObject()
        val targets = Pkg.GOOGLE_CORE + app.packageName
        for (p in targets) {
            if (pkgCtx(p) == null) continue
            // Bat lai neu bi tat (chi bo Google)
            if (p != app.packageName && runCatching { !app.packageManager.getApplicationInfo(p, 0).enabled }.getOrDefault(false)) {
                val r = sh("pm enable $p")
                LogBook.log("gms_enable", "pkg" to p, "ok" to (r?.ok == true))
            }
            val prev = origAll.optJSONObject(p)?.let { j -> j.keys().asSequence().associateWith { j.getString(it) } } ?: emptyMap()
            val r = applyAll(p, prev) ?: continue
            origAll.put(p, JSONObject(r.originals))
            stepsAll.put(p, JSONArray().apply { r.steps.forEach { put(it.toJson()) } })
        }
        Prefs.coreOriginals = origAll.toString()
        Prefs.coreSteps = stepsAll.toString()
        LogBook.log("apply_core", "reason" to reason)
    }

    fun coreSteps(): Map<String, List<StepResult>> {
        val j = Prefs.coreSteps?.let { runCatching { JSONObject(it) }.getOrNull() } ?: return emptyMap()
        return j.keys().asSequence().associateWith { k ->
            val a = j.getJSONArray(k)
            (0 until a.length()).map { StepResult.fromJson(a.getJSONObject(it)) }
        }
    }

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
        return true
    }
}
