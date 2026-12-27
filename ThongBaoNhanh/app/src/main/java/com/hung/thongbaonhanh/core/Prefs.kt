package com.hung.thongbaonhanh.core

import android.content.Context
import android.content.SharedPreferences
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import org.json.JSONArray
import org.json.JSONObject

/** Ket qua mot buoc (mot lenh) khi ap dung / khoi phuc cho mot goi. */
data class StepResult(val step: String, val result: String, val detail: String = "") {
    fun toJson() = JSONObject().put("s", step).put("r", result).put("d", detail)
    companion object {
        const val OK = "ok"
        const val BLOCKED = "bi_chan"
        const val SKIPPED = "bo_qua"
        const val FAILED = "loi"
        fun fromJson(o: JSONObject) = StepResult(o.optString("s"), o.optString("r"), o.optString("d"))
    }
}

/**
 * Trang thai mot app trong danh sach.
 * status: OFF, APPLYING, OK, PENDING (cho Wi-Fi / shell), ERROR
 * originals: gia tri cu truoc khi ap dung, de tra lai khi tat.
 */
data class AppState(
    val pkg: String,
    val enabled: Boolean = false,
    val status: String = OFF,
    val steps: List<StepResult> = emptyList(),
    val originals: Map<String, String> = emptyMap(),
    val autostart: String = AUTOSTART_UNKNOWN,
    val updatedAt: Long = 0,
    /** true = Nhanh toi da (mac dinh khi bat), false = Can bang. */
    val fast: Boolean = true,
) {
    fun toJson(): String = JSONObject()
        .put("pkg", pkg).put("en", enabled).put("st", status)
        .put("steps", JSONArray().apply { steps.forEach { put(it.toJson()) } })
        .put("orig", JSONObject().apply { originals.forEach { (k, v) -> put(k, v) } })
        .put("auto", autostart).put("t", updatedAt).put("fast", fast)
        .toString()

    companion object {
        const val OFF = "OFF"
        const val APPLYING = "APPLYING"
        const val OK = "OK"
        const val PENDING = "PENDING"
        const val ERROR = "ERROR"

        const val AUTOSTART_UNKNOWN = "unknown"
        const val AUTOSTART_ON = "on"            // doc duoc tu ROM: da bat
        const val AUTOSTART_OFF = "off"          // doc duoc tu ROM: dang tat
        const val AUTOSTART_CONFIRMED = "confirmed" // nguoi dung tu xac nhan da bat

        fun fromJson(s: String): AppState? = runCatching {
            val o = JSONObject(s)
            val steps = o.optJSONArray("steps")?.let { a -> (0 until a.length()).map { StepResult.fromJson(a.getJSONObject(it)) } } ?: emptyList()
            val orig = o.optJSONObject("orig")?.let { j -> j.keys().asSequence().associateWith { j.getString(it) } } ?: emptyMap()
            AppState(o.getString("pkg"), o.optBoolean("en"), o.optString("st", OFF), steps, orig, o.optString("auto", AUTOSTART_UNKNOWN), o.optLong("t"), o.optBoolean("fast", true))
        }.getOrNull()
    }
}

object Prefs {
    private lateinit var sp: SharedPreferences
    private val _apps = MutableStateFlow<Map<String, AppState>>(emptyMap())
    val apps: StateFlow<Map<String, AppState>> = _apps

    fun init(ctx: Context) {
        sp = ctx.getSharedPreferences("tbn", Context.MODE_PRIVATE)
        _apps.value = loadApps()
        // Mot lan: cong tac bat = Nhanh toi da -> chuyen cac app da luu sang Nhanh toi da
        if (!sp.getBoolean("mig_fast_default", false)) {
            _apps.value.values.forEach { saveApp(it.copy(fast = true)) }
            sp.edit().putBoolean("mig_fast_default", true).apply()
        }
    }

    private fun loadApps(): Map<String, AppState> =
        sp.all.filterKeys { it.startsWith("app:") }.values.mapNotNull { (it as? String)?.let(AppState::fromJson) }.associateBy { it.pkg }

    fun app(pkg: String): AppState = _apps.value[pkg] ?: AppState(pkg)

    @Synchronized
    fun saveApp(s: AppState) {
        sp.edit().putString("app:${s.pkg}", s.toJson()).apply()
        _apps.value = _apps.value + (s.pkg to s)
    }

    @Synchronized
    fun removeApp(pkg: String) {
        sp.edit().remove("app:$pkg").apply()
        _apps.value = _apps.value - pkg
    }

    // ---- Cau hinh chung ----
    /** Kiem tra du phong 15 phut neu co it nhat mot app dang bat o che do Nhanh toi da, nguoc lai 30 phut. */
    val fastMode: Boolean
        get() = _apps.value.values.any { it.enabled && it.fast }

    var lastFastBucket: Long
        get() = sp.getLong("last_fast_bucket", 0)
        set(v) = sp.edit().putLong("last_fast_bucket", v).apply()

    /** Token xac thuc voi tien trinh shell nen. */
    var serverToken: String?
        get() = sp.getString("srv_token", null)
        set(v) = sp.edit().putString("srv_token", v).apply()

    var serverPort: Int
        get() = sp.getInt("srv_port", 0)
        set(v) = sp.edit().putInt("srv_port", v).apply()

    var paired: Boolean
        get() = sp.getBoolean("paired", false)
        set(v) = sp.edit().putBoolean("paired", v).apply()

    var selfAutostartConfirmed: Boolean
        get() = sp.getBoolean("self_auto", false)
        set(v) = sp.edit().putBoolean("self_auto", v).apply()

    var setupDismissed: Boolean
        get() = sp.getBoolean("setup_done", false)
        set(v) = sp.edit().putBoolean("setup_done", v).apply()

    var lastFingerprint: String?
        get() = sp.getString("fp", null)
        set(v) = sp.edit().putString("fp", v).apply()

    var lastFullVerify: Long
        get() = sp.getLong("last_verify", 0)
        set(v) = sp.edit().putLong("last_verify", v).apply()

    var lastBlindHeartbeat: Long
        get() = sp.getLong("last_blind_hb", 0)
        set(v) = sp.edit().putLong("last_blind_hb", v).apply()

    var lastEscalation: Long
        get() = sp.getLong("last_escal", 0)
        set(v) = sp.edit().putLong("last_escal", v).apply()

    /** Trang thai FCM lan cuoi: CONNECTED / DISCONNECTED / UNKNOWN va thoi diem doi trang thai. */
    var fcmState: String
        get() = sp.getString("fcm_state", "UNKNOWN")!!
        set(v) = sp.edit().putString("fcm_state", v).apply()

    var fcmStateSince: Long
        get() = sp.getLong("fcm_since", 0)
        set(v) = sp.edit().putLong("fcm_since", v).apply()

    var fcmLastCheck: Long
        get() = sp.getLong("fcm_check", 0)
        set(v) = sp.edit().putLong("fcm_check", v).apply()

    /** Toi uu cho bo Google + chinh app nay: luu gia tri cu (JSON) de co the go bo. */
    var coreOriginals: String?
        get() = sp.getString("core_orig", null)
        set(v) = sp.edit().putString("core_orig", v).apply()

    var coreSteps: String?
        get() = sp.getString("core_steps", null)
        set(v) = sp.edit().putString("core_steps", v).apply()
}
