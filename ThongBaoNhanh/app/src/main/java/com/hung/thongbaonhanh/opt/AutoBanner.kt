package com.hung.thongbaonhanh.opt

import android.content.Context
import android.graphics.PixelFormat
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.TextView
import com.hung.thongbaonhanh.shell.Shell

/**
 * Dai thong bao noi o dau man hinh khi app dang tu dieu khien man hinh cai dat cua vivo,
 * de nguoi dung biet va khong cham vao (cham vao lam app doc nham trang).
 * Khong nhan cham (cham xuyen qua), khong lay tieu diem: khong can tro lenh "input tap" cua app.
 * Quyen hien cua so noi do app tu cap qua shell (appops SYSTEM_ALERT_WINDOW).
 */
object AutoBanner {
    private val main = Handler(Looper.getMainLooper())
    private var view: View? = null
    private val hideRunnable = Runnable { removeNow() }

    /** Tu cap quyen cua so noi neu chua co (can shell). */
    suspend fun ensurePermission(ctx: Context) {
        if (Settings.canDrawOverlays(ctx)) return
        Shell.run("appops set ${ctx.packageName} SYSTEM_ALERT_WINDOW allow")
    }

    fun show(ctx: Context) {
        val app = ctx.applicationContext
        main.post {
            main.removeCallbacks(hideRunnable)
            if (!Settings.canDrawOverlays(app)) {
                // vivo chan cap quyen cua so noi qua shell. KHONG dung Toast lap lai: man hinh khong bao gio
                // "dung yen" nen uiautomator dump phai cho rat lau / treo (da thay tren may that, ban .25-.26).
                return@post
            }
            if (view != null) return@post
            runCatching {
                val tv = TextView(app).apply {
                    text = "Thông báo nhanh đang tự cài đặt…\nVui lòng không chạm màn hình"
                    setTextColor(0xFFFFFFFF.toInt())
                    textSize = 15f
                    gravity = Gravity.CENTER
                    setBackgroundColor(0xE600796B.toInt())
                    val p = (16 * resources.displayMetrics.density).toInt()
                    setPadding(p, p * 2, p, p)
                }
                val lp = WindowManager.LayoutParams(
                    WindowManager.LayoutParams.MATCH_PARENT,
                    WindowManager.LayoutParams.WRAP_CONTENT,
                    WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
                    WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                        WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
                    PixelFormat.TRANSLUCENT,
                ).apply { gravity = Gravity.TOP }
                app.getSystemService(WindowManager::class.java).addView(tv, lp)
                view = tv
            }
        }
    }

    /** An sau mot chut (tranh nhap nhay giua cac buoc lien tiep). */
    fun hideSoon() {
        main.post { main.removeCallbacks(hideRunnable); main.postDelayed(hideRunnable, 1500) }
    }

    @Volatile private var toasting = false
    private var toast: android.widget.Toast? = null

    /** Tam an Toast trong luc doc man hinh (Toast co the lam uiautomator doc nham cua so). */
    @Volatile var paused = false

    private fun toastLoop(app: Context) {
        if (!toasting) return
        if (paused) { main.postDelayed({ toastLoop(app) }, 500); return }
        toast?.cancel()
        toast = android.widget.Toast.makeText(app, "Thông báo nhanh đang tự cài đặt…\nVui lòng không chạm màn hình", android.widget.Toast.LENGTH_LONG)
            .also { it.show() }
        main.postDelayed({ toastLoop(app) }, 3_500)
    }

    private fun removeNow() {
        if (toasting) { toasting = false; toast?.cancel(); toast = null }
        val v = view ?: return
        view = null
        runCatching { v.context.getSystemService(WindowManager::class.java).removeView(v) }
    }
}
