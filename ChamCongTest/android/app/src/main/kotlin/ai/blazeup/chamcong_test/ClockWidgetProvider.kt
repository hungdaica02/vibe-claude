package ai.blazeup.chamcong_test

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Typeface
import android.net.Uri
import android.os.Bundle
import android.text.Spannable
import android.text.SpannableStringBuilder
import android.text.style.RelativeSizeSpan
import android.text.style.StyleSpan
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONObject
import java.util.Calendar

/// Widget chấm công:
///  - nhỏ : header + 1 nút động (Clock In/Out) + 3 label (giờ in/out/tổng giờ)
///  - vừa : + lịch TUẦN
///  - lớn : + lịch THÁNG
///
/// Nút Clock gọi API nền (Dart). Chọn ngày / qua lại tuần-tháng / nút Hôm nay
/// xử lý HẲN trong Kotlin, đọc từ map lịch đã cache (cal_all) — không spawn
/// isolate Dart mỗi lần bấm nên không bị treo.
class ClockWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { id -> render(context, appWidgetManager, id, widgetData) }
        // Đảm bảo luôn có alarm nửa đêm trong khi widget còn tồn tại.
        scheduleMidnight(context)
    }

    // Widget vừa được thêm → kéo trạng thái + lịch mới nhất từ BE ngay,
    // và đặt 1 lần đánh thức lúc nửa đêm để tự lật ngày.
    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        HomeWidgetBackgroundIntent.getBroadcast(
            context, Uri.parse("chamcong://refresh")
        ).send()
        scheduleMidnight(context)
    }

    // Widget bị gỡ hết → huỷ alarm nửa đêm.
    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        cancelMidnight(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        render(context, appWidgetManager, appWidgetId, prefs(context))
    }

    // Chọn ngày: xử lý offline trong Kotlin (không điều hướng tháng khác).
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            ACTION_SELECT -> {
                val d = intent.getStringExtra("date") ?: return
                prefs(context).edit().putString("sel_date", d).apply()
                renderAll(context)
            }
            // Sang ngày mới: bỏ ngày đã chọn (mặc định về hôm nay), vẽ lại,
            // rồi đặt lại alarm cho nửa đêm hôm sau.
            ACTION_MIDNIGHT -> {
                prefs(context).edit().remove("sel_date").apply()
                renderAll(context)
                scheduleMidnight(context)
            }
            // Nút Refresh: gọi Dart lấy trạng thái + lịch mới nhất từ BE (không
            // mở app). Dùng cờ RIÊNG refresh_busy (chỉ đổi ↻→… trên nút refresh),
            // KHÔNG đụng clock_busy nên nút Clock giữ nguyên trạng thái.
            ACTION_REFRESH -> {
                val p = prefs(context)
                val e = p.edit()
                    .putBoolean("refresh_busy", true)
                    .putLong("refresh_busy_ts", System.currentTimeMillis())
                // Nếu nút Clock đang kẹt "Đang gửi..." do isolate nền bị kill
                // (cờ clock_busy cũ > BUSY_TIMEOUT_MS) → gỡ kẹt luôn khi refresh;
                // trạng thái thật sẽ được fetch ghi đè ngay sau đó.
                val cbTs = p.getLong("clock_busy_ts", 0L)
                if (p.getBoolean("clock_busy", false) &&
                    System.currentTimeMillis() - cbTs >= BUSY_TIMEOUT_MS) {
                    e.putBoolean("clock_busy", false)
                }
                e.apply()
                renderAll(context)
                HomeWidgetBackgroundIntent.getBroadcast(
                    context, Uri.parse("chamcong://refresh")
                ).send()
            }
            // Bấm nút Clock: hiện loading + khoá nút NGAY (Kotlin, nhanh), rồi
            // mới gọi API ở Dart. Debounce: đang busy thì bỏ qua lần bấm sau.
            ACTION_CLOCK -> {
                val p = prefs(context)
                // Debounce: đang busy (và chưa quá hạn) thì bỏ qua.
                val busyTs = p.getLong("clock_busy_ts", 0L)
                val stillBusy = p.getBoolean("clock_busy", false) &&
                    (System.currentTimeMillis() - busyTs < BUSY_TIMEOUT_MS)
                if (stillBusy) return
                val a = intent.getStringExtra("action") ?: return
                p.edit()
                    .putBoolean("clock_busy", true)
                    .putLong("clock_busy_ts", System.currentTimeMillis())
                    .apply()
                renderAll(context)
                HomeWidgetBackgroundIntent.getBroadcast(
                    context, Uri.parse("chamcong://clock?action=$a")
                ).send()
            }
        }
    }

    private fun clockIntent(context: Context, action: String): PendingIntent {
        val intent = Intent(context, ClockWidgetProvider::class.java)
            .setAction(ACTION_CLOCK)
            .setData(Uri.parse("widget://clock/$action"))
            .putExtra("action", action)
        return PendingIntent.getBroadcast(
            context, ("clock$action").hashCode(), intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun fmtDur(min: Long): String {
        if (min <= 0) return ""
        val h = min / 60
        val m = min % 60
        return when {
            h > 0 && m > 0 -> "${h}h ${m}m"
            h > 0 -> "${h}h"
            else -> "${m}m"
        }
    }

    private fun fmtDurZ(min: Long): String = if (min <= 0) "0m" else fmtDur(min)

    /// "Tổng: {local} - {api}" với phần local (giờ máy) in ĐẬM + to hơn 1 cỡ,
    /// phần API giữ font thường. Trả null nếu chưa có số nào.
    private fun workedSpannable(totalMin: Long, apiMin: Long): CharSequence? {
        if (totalMin <= 0 && apiMin <= 0) return null
        val sb = SpannableStringBuilder()
        sb.append("Tổng: ")
        val s = sb.length
        sb.append(fmtDurZ(totalMin))
        sb.setSpan(StyleSpan(Typeface.BOLD), s, sb.length, Spannable.SPAN_EXCLUSIVE_EXCLUSIVE)
        sb.setSpan(RelativeSizeSpan(1.18f), s, sb.length, Spannable.SPAN_EXCLUSIVE_EXCLUSIVE)
        sb.append(" - ")
        sb.append(fmtDurZ(apiMin))
        return sb
    }

    // ---------- Alarm nửa đêm (1 lần/ngày, chỉ vẽ lại widget) ----------

    private fun midnightIntent(context: Context): PendingIntent {
        val intent = Intent(context, ClockWidgetProvider::class.java)
            .setAction(ACTION_MIDNIGHT)
        return PendingIntent.getBroadcast(
            context, MIDNIGHT_REQ, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun refreshIntent(context: Context): PendingIntent {
        val intent = Intent(context, ClockWidgetProvider::class.java)
            .setAction(ACTION_REFRESH)
        return PendingIntent.getBroadcast(
            context, REFRESH_REQ, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    /// Đặt 1 lần đánh thức lúc 00:00:05 ngày kế. setAndAllowWhileIdle chạy được
    /// cả trong Doze, KHÔNG cần quyền exact-alarm, chỉ để lật ngày widget —
    /// không gọi mạng, không giữ app sống. ~1 lần/ngày nên pin không đáng kể.
    private fun scheduleMidnight(context: Context) {
        try {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val c = Calendar.getInstance()
            c.add(Calendar.DAY_OF_YEAR, 1)
            c.set(Calendar.HOUR_OF_DAY, 0)
            c.set(Calendar.MINUTE, 0)
            c.set(Calendar.SECOND, 5)
            c.set(Calendar.MILLISECOND, 0)
            am.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP, c.timeInMillis, midnightIntent(context)
            )
        } catch (_: Exception) {}
    }

    private fun cancelMidnight(context: Context) {
        try {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            am.cancel(midnightIntent(context))
        } catch (_: Exception) {}
    }

    private fun renderAll(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)
        val ids = mgr.getAppWidgetIds(ComponentName(context, ClockWidgetProvider::class.java))
        val data = prefs(context)
        ids.forEach { id -> render(context, mgr, id, data) }
    }

    private fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)

    private fun render(
        context: Context,
        mgr: AppWidgetManager,
        id: Int,
        data: SharedPreferences
    ) {
        val views = RemoteViews(context.packageName, R.layout.clock_widget)

        // Dữ liệu clock đã lưu thuộc NGÀY NÀO. App bị kill khi sang ngày mới →
        // chưa kịp sync BE → dữ liệu trong prefs là của ngày cũ. Khi đó vẽ lại
        // trạng thái NGÀY MỚI (Clock In, giờ trống, tổng 0) thay vì giữ nút/giờ
        // của hôm qua. Dữ liệu thật sẽ lấy lại từ BE khi mở app.
        val dataDay = data.getString("clock_data_day", "") ?: ""
        val stale = dataDay.isNotEmpty() && dataDay != todayKey()

        val status = if (stale) "none" else (data.getString("clock_status", "none") ?: "none")
        // Busy có lưới an toàn: nếu cờ busy đã bật quá BUSY_TIMEOUT_MS (isolate
        // nền có thể bị kill không kịp nhả cờ) thì coi như hết busy để nút
        // không kẹt "Đang gửi..." mãi.
        val busyTs = data.getLong("clock_busy_ts", 0L)
        val busy = !stale && data.getBoolean("clock_busy", false) &&
            (System.currentTimeMillis() - busyTs < BUSY_TIMEOUT_MS)
        val limit = !stale && data.getBoolean("clock_limit", false)
        val inTime = if (stale) "" else (data.getString("clock_in_time", "") ?: "")
        val outTime = if (stale) "" else (data.getString("clock_out_time", "") ?: "")
        // Tổng giờ làm hôm nay = phút phiên đã đóng + phần ca đang mở tính tới
        // "bây giờ" theo đồng hồ máy (tự cập nhật mỗi lần widget vẽ lại).
        val closedMin = if (stale) 0L else (data.getString("clock_closed_min", "0") ?: "0").toLongOrNull() ?: 0L
        val openSince = if (stale) 0L else (data.getString("clock_open_since", "0") ?: "0").toLongOrNull() ?: 0L
        var totalMin = closedMin
        if (openSince > 0) totalMin += (System.currentTimeMillis() - openSince) / 60000L
        if (totalMin < 0) totalMin = 0
        val apiMin = if (stale) 0L else (data.getString("clock_api_min", "0") ?: "0").toLongOrNull() ?: 0L
        // Tổng: giờ máy (local, in ĐẬM + to hơn) - giờ API (workedMinutes BE trả,
        // font thường) để đối chiếu.
        val worked = workedSpannable(totalMin, apiMin)

        // Header mở app + hiện ngày hôm nay (theo đồng hồ máy). Phần NGÀY in ĐẬM.
        val todayHdr = todayKey()
        val hdr = SpannableStringBuilder("Chấm công ngày ")
        val ds = hdr.length
        hdr.append(ddmmyyyy(todayHdr))
        hdr.setSpan(StyleSpan(Typeface.BOLD), ds, hdr.length, Spannable.SPAN_EXCLUSIVE_EXCLUSIVE)
        views.setTextViewText(R.id.widget_header, hdr)
        views.setOnClickPendingIntent(
            R.id.widget_header,
            HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java)
        )
        // Nút Refresh: cập nhật trạng thái/lịch từ BE, không cần mở app.
        // Đang tải → đổi ↻ thành "…" để biết đã bấm đúng nút; xong tự về ↻.
        // Dùng cờ refresh_busy RIÊNG (có trần thời gian phòng khi isolate nền bị
        // kill không kịp nhả cờ) — không ảnh hưởng trạng thái nút Clock.
        val refreshTs = data.getLong("refresh_busy_ts", 0L)
        val refreshBusy = data.getBoolean("refresh_busy", false) &&
            (System.currentTimeMillis() - refreshTs < BUSY_TIMEOUT_MS)
        views.setTextViewText(R.id.widget_refresh, if (refreshBusy) "…" else "↻")
        views.setOnClickPendingIntent(R.id.widget_refresh, refreshIntent(context))

        // ----- 1 nút động giống trong app -----
        if (limit) {
            views.setViewVisibility(R.id.widget_button, View.GONE)
            views.setViewVisibility(R.id.widget_btn_done, View.VISIBLE)
        } else {
            views.setViewVisibility(R.id.widget_button, View.VISIBLE)
            views.setViewVisibility(R.id.widget_btn_done, View.GONE)
            val clockedIn = status == "in"
            val action = if (clockedIn) "OUT" else "IN"
            views.setTextViewText(
                R.id.widget_button,
                if (busy) "Đang gửi..." else if (clockedIn) "Clock Out" else "Clock In"
            )
            views.setInt(
                R.id.widget_button, "setBackgroundResource",
                if (busy) R.drawable.widget_btn_grey
                else if (clockedIn) R.drawable.widget_btn_orange
                else R.drawable.widget_btn_green
            )
            // Bấm → tự broadcast về Kotlin (ACTION_CLOCK) để hiện loading + khoá
            // nút NGAY, rồi mới chạy API ở Dart. Đang busy → không cho bấm.
            views.setOnClickPendingIntent(
                R.id.widget_button,
                if (busy) null else clockIntent(context, action)
            )
        }

        // ----- Label giờ in/out + tổng giờ -----
        views.setTextViewText(
            R.id.widget_in_label, if (inTime.isNotEmpty()) "In $inTime" else "In --:--"
        )
        views.setTextViewText(
            R.id.widget_out_label, if (outTime.isNotEmpty()) "Out $outTime" else "Out --:--"
        )
        if (worked != null) {
            views.setViewVisibility(R.id.widget_worked, View.VISIBLE)
            views.setTextViewText(R.id.widget_worked, worked)
        } else {
            views.setViewVisibility(R.id.widget_worked, View.GONE)
        }

        // ----- Chọn hiển thị lịch theo chiều cao -----
        val minH = mgr.getAppWidgetOptions(id)
            .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
        val showMonth = minH >= 300
        val showWeek = !showMonth && minH >= 180

        views.setViewVisibility(R.id.widget_week, if (showWeek) View.VISIBLE else View.GONE)
        views.setViewVisibility(R.id.widget_month, if (showMonth) View.VISIBLE else View.GONE)

        val calAll = parseObj(data.getString("cal_all", "") ?: "")
        // Luôn lấy "hôm nay" theo đồng hồ máy → qua nửa đêm là tính ngày mới
        // ngay lần vẽ kế (không phụ thuộc cal_today đã lưu).
        val today = todayKey()
        var selDate = data.getString("sel_date", "") ?: ""
        if (selDate.isEmpty()) selDate = today // mặc định chọn hôm nay

        var detailKey: String? = null
        if (showWeek) {
            val cells = weekGrid(today, 0) // tuần này + tuần kế (14 ngày)
            // Widget đủ cao → hiện 2 hàng (2 tuần); thấp → chỉ 1 hàng (tuần này),
            // hàng 1 tự giãn lấp đầy nên không còn khoảng trắng dư.
            val show2 = minH >= WEEK2_MIN_H
            views.setViewVisibility(R.id.week_row2, if (show2) View.VISIBLE else View.GONE)
            val shown = if (show2) cells else cells.subList(0, 7)
            views.setTextViewText(R.id.widget_week_label, weekLabel(shown))
            for (i in cells.indices) {
                paintCell(context, views, WEEK_IDS[i], cells[i], calAll, today, selDate)
            }
            detailKey = selDate
        }
        if (showMonth) {
            val cells = monthGrid(today, 0) // luôn tháng hiện tại
            views.setTextViewText(R.id.widget_month_label, monthLabel(today, 0))
            for (i in cells.indices) {
                paintCell(context, views, MONTH_IDS[i], cells[i], calAll, today, selDate)
            }
            // Ẩn dòng không chứa ngày nào của tháng (để tháng gọn ≤5 dòng,
            // ô to dễ nhìn), chỉ hiện các dòng có ngày trong tháng.
            for (r in 0 until 6) {
                val hasIn = (0 until 7).any { c -> !cells[r * 7 + c].outside }
                views.setViewVisibility(
                    MONTH_ROW_IDS[r], if (hasIn) View.VISIBLE else View.GONE
                )
            }
            detailKey = selDate
        }

        // Chi tiết ngày đã chọn: chỉ giờ In / Out, đủ→xanh, thiếu→đỏ, đậm.
        if (detailKey != null) {
            views.setViewVisibility(R.id.widget_day_detail, View.VISIBLE)
            views.setTextViewText(R.id.widget_day_detail, dayDetail(detailKey, calAll))
            val sc = statusChar(detailKey, calAll, today, false)
            views.setTextColor(
                R.id.widget_day_detail,
                if (sc == "D") 0xFF2E9E4F.toInt() else 0xFFE53935.toInt()
            )
        } else {
            views.setViewVisibility(R.id.widget_day_detail, View.GONE)
        }

        mgr.updateAppWidget(id, views)
    }

    // ---------- Lưới lịch (tính trong Kotlin) ----------

    private data class Cell(val day: Int, val key: String, val outside: Boolean)

    private fun weekGrid(todayKey: String, wOff: Int): List<Cell> {
        val base = cal(todayKey)
        base.add(Calendar.DAY_OF_YEAR, wOff * 7)
        // Lùi về Chủ Nhật.
        base.add(Calendar.DAY_OF_YEAR, -(base.get(Calendar.DAY_OF_WEEK) - Calendar.SUNDAY))
        // 2 tuần (tuần này + tuần kế) để lấp khoảng trống widget vừa.
        val out = ArrayList<Cell>(14)
        for (i in 0 until 14) {
            out.add(Cell(base.get(Calendar.DAY_OF_MONTH), key(base), false))
            base.add(Calendar.DAY_OF_YEAR, 1)
        }
        return out
    }

    private fun monthGrid(todayKey: String, mOff: Int): List<Cell> {
        val first = cal(todayKey)
        first.set(Calendar.DAY_OF_MONTH, 1)
        first.add(Calendar.MONTH, mOff)
        val month = first.get(Calendar.MONTH)
        val grid = first.clone() as Calendar
        grid.add(Calendar.DAY_OF_YEAR, -(grid.get(Calendar.DAY_OF_WEEK) - Calendar.SUNDAY))
        val out = ArrayList<Cell>(42)
        for (i in 0 until 42) {
            out.add(
                Cell(
                    grid.get(Calendar.DAY_OF_MONTH), key(grid),
                    grid.get(Calendar.MONTH) != month
                )
            )
            grid.add(Calendar.DAY_OF_YEAR, 1)
        }
        return out
    }

    private fun weekLabel(cells: List<Cell>): String {
        if (cells.isEmpty()) return ""
        fun dm(k: String) = k.split("-").let { if (it.size == 3) "${it[2]}/${it[1]}" else k }
        return "${dm(cells.first().key)} – ${dm(cells.last().key)}"
    }

    private fun monthLabel(todayKey: String, mOff: Int): String {
        val c = cal(todayKey)
        c.set(Calendar.DAY_OF_MONTH, 1)
        c.add(Calendar.MONTH, mOff)
        return "Tháng ${c.get(Calendar.MONTH) + 1}/${c.get(Calendar.YEAR)}"
    }

    // ---------- Vẽ ô + chi tiết ----------

    private fun paintCell(
        context: Context,
        views: RemoteViews,
        cellId: Int,
        cell: Cell,
        calAll: JSONObject?,
        today: String,
        selDate: String,
    ) {
        // Ô thuộc tháng khác (lọt vào dòng chung 2 tháng): để TRỐNG hẳn — không
        // số, không màu, không bấm — tránh nhầm ngày tháng kia là của tháng này.
        if (cell.outside) {
            views.setTextViewText(cellId, "")
            views.setInt(cellId, "setBackgroundResource", 0)
            views.setOnClickPendingIntent(cellId, null)
            return
        }
        views.setTextViewText(cellId, cell.day.toString())
        val sChar = statusChar(cell.key, calAll, today, cell.outside)
        val isToday = !cell.outside && cell.key == today
        val selected = cell.key == selDate
        // Hôm nay: tròn TÔ xanh lá nhẹ (ưu tiên cao nhất) + chữ xanh đậm cho rõ.
        // Ngày đang chọn (khác hôm nay): tròn chỉ VIỀN 2px, không tô.
        views.setInt(
            cellId, "setBackgroundResource",
            when {
                isToday -> R.drawable.widget_cell_today
                selected -> R.drawable.widget_cell_selected
                else -> 0
            }
        )
        views.setTextColor(
            cellId,
            if (isToday) 0xFF1B5E20.toInt() else statusColor(sChar, cell.outside)
        )
        views.setOnClickPendingIntent(cellId, selectIntent(context, cell.key))
    }

    private fun dayDetail(selDate: String, calAll: JSONObject?): String {
        val rec = calAll?.optJSONObject(selDate)
        val ci = rec?.optString("ci", "") ?: ""
        val co = rec?.optString("co", "") ?: ""
        val dmy = selDate.split("-").let { if (it.size == 3) "${it[2]}/${it[1]}" else selDate }
        return "$dmy · In ${if (ci.isNotEmpty()) ci else "--:--"} · Out ${if (co.isNotEmpty()) co else "--:--"}"
    }

    /// Trạng thái 1 ngày: ưu tiên bản ghi thực; nếu không có thì cuối tuần/
    /// tương lai = '-', ngày thường đã qua = 'B' (thiếu cả 2).
    private fun statusChar(
        key: String,
        calAll: JSONObject?,
        today: String,
        outside: Boolean
    ): String {
        val rec = calAll?.optJSONObject(key)
        if (rec != null) return rec.optString("s", "B")
        if (isWeekend(key) || key > today) return "-"
        return "B"
    }

    private fun statusColor(s: String, outside: Boolean): Int {
        if (outside) return 0xFFB0BEC5.toInt()
        return when (s) {
            "D" -> 0xFF2E9E4F.toInt() // xanh đủ
            "O" -> 0xFFF57C00.toInt() // cam thiếu out
            "I" -> 0xFFF9A825.toInt() // vàng thiếu in
            "B" -> 0xFFE53935.toInt() // đỏ thiếu cả 2
            else -> 0xFF90A4AE.toInt() // xám (cuối tuần/tương lai)
        }
    }

    // ---------- PendingIntent (self-broadcast, xử lý trong onReceive) ----------

    private fun selectIntent(context: Context, dateKey: String): PendingIntent {
        val intent = Intent(context, ClockWidgetProvider::class.java)
            .setAction(ACTION_SELECT)
            .setData(Uri.parse("widget://select/$dateKey"))
            .putExtra("date", dateKey)
        return PendingIntent.getBroadcast(
            context, dateKey.hashCode(), intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    // ---------- Tiện ích ngày ----------

    private fun parseObj(json: String): JSONObject? =
        if (json.isEmpty()) null else try { JSONObject(json) } catch (e: Exception) { null }

    private fun cal(key: String): Calendar {
        val c = Calendar.getInstance()
        val p = key.split("-")
        if (p.size == 3) {
            val y = p[0].toIntOrNull()
            val m = p[1].toIntOrNull()
            val d = p[2].toIntOrNull()
            if (y != null && m != null && d != null) {
                c.set(y, m - 1, d, 0, 0, 0)
                c.set(Calendar.MILLISECOND, 0)
            }
        }
        return c
    }

    private fun key(c: Calendar): String {
        val y = c.get(Calendar.YEAR)
        val m = c.get(Calendar.MONTH) + 1
        val d = c.get(Calendar.DAY_OF_MONTH)
        return "%04d-%02d-%02d".format(y, m, d)
    }

    private fun isWeekend(key: String): Boolean {
        val dow = cal(key).get(Calendar.DAY_OF_WEEK)
        return dow == Calendar.SATURDAY || dow == Calendar.SUNDAY
    }

    private fun todayKey(): String = key(Calendar.getInstance())

    private fun ddmmyyyy(key: String): String =
        key.split("-").let { if (it.size == 3) "${it[2]}/${it[1]}/${it[0]}" else key }

    companion object {
        private const val ACTION_SELECT = "ai.blazeup.chamcong_test.WIDGET_SELECT"
        private const val ACTION_MIDNIGHT = "ai.blazeup.chamcong_test.WIDGET_MIDNIGHT"
        private const val ACTION_CLOCK = "ai.blazeup.chamcong_test.WIDGET_CLOCK"
        private const val ACTION_REFRESH = "ai.blazeup.chamcong_test.WIDGET_REFRESH"
        private const val MIDNIGHT_REQ = 99001
        private const val REFRESH_REQ = 99002
        // Trần thời gian giữ cờ "đang gửi" — quá hạn thì nút tự nhả (phòng khi
        // isolate nền bị kill không kịp xoá cờ).
        private const val BUSY_TIMEOUT_MS = 30_000L
        // Ngưỡng chiều cao (dp) để hiện hàng tuần thứ 2 (tuần kế).
        private const val WEEK2_MIN_H = 240

        private val WEEK_IDS = intArrayOf(
            R.id.week_c0, R.id.week_c1, R.id.week_c2, R.id.week_c3,
            R.id.week_c4, R.id.week_c5, R.id.week_c6,
            R.id.week_c7, R.id.week_c8, R.id.week_c9, R.id.week_c10,
            R.id.week_c11, R.id.week_c12, R.id.week_c13
        )
        private val MONTH_ROW_IDS = intArrayOf(
            R.id.m_row0, R.id.m_row1, R.id.m_row2, R.id.m_row3, R.id.m_row4, R.id.m_row5
        )
        private val MONTH_IDS = intArrayOf(
            R.id.m_0, R.id.m_1, R.id.m_2, R.id.m_3, R.id.m_4, R.id.m_5, R.id.m_6,
            R.id.m_7, R.id.m_8, R.id.m_9, R.id.m_10, R.id.m_11, R.id.m_12, R.id.m_13,
            R.id.m_14, R.id.m_15, R.id.m_16, R.id.m_17, R.id.m_18, R.id.m_19, R.id.m_20,
            R.id.m_21, R.id.m_22, R.id.m_23, R.id.m_24, R.id.m_25, R.id.m_26, R.id.m_27,
            R.id.m_28, R.id.m_29, R.id.m_30, R.id.m_31, R.id.m_32, R.id.m_33, R.id.m_34,
            R.id.m_35, R.id.m_36, R.id.m_37, R.id.m_38, R.id.m_39, R.id.m_40, R.id.m_41
        )
    }
}
