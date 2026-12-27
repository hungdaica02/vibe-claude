package com.hung.thongbaonhanh.opt

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import com.hung.thongbaonhanh.core.LogBook
import com.hung.thongbaonhanh.core.Pkg
import com.hung.thongbaonhanh.shell.Shell

/**
 * Phan rieng cua vivo / OriginOS.
 *
 * Tu khoi chay: vivo luu trong content provider cua com.vivo.permissionmanager
 * (bang start_bg_activity, cot pkgname + currentstate, 0 = cho phep). Day la cau truc tim thay
 * tren cac ban ROM cu, khong chinh thuc: ROM moi co the chan quyen shell hoac doi cau truc.
 * Vi vay: chi ghi khi doc duoc dung cau truc, ghi xong doc lai; khong duoc thi mo man hinh cai dat.
 */
object Vivo {
    private const val URI_AUTOSTART = "content://com.vivo.permissionmanager.provider.permission/start_bg_activity"

    @Volatile private var providerUsable: Boolean? = null

    /**
     * Chi DOC gia tri tho currentstate cua goi (de ghi log, xac minh y nghia sau).
     * null = khong doc duoc bang lenh; "none" = doc duoc bang nhung khong co dong cho goi nay.
     * Chua ghi bang lenh vi chua xac minh 0/1 nghia la bat hay tat: ghi nguoc se TAT tu khoi chay.
     */
    suspend fun autostartRaw(pkg: String): String? {
        Pkg.require(pkg)
        if (providerUsable == false) return null
        val r = Shell.run("content query --uri $URI_AUTOSTART --where \"pkgname='$pkg'\"", 8_000)
        if (r == null) return null // chua co shell: khong ket luan
        if (!r.ok || r.out.contains("Exception") || r.out.contains("Error")) {
            if (providerUsable == null) LogBook.log("vivo_autostart_probe", "ok" to false, "out" to r.out.take(160))
            providerUsable = false
            return null
        }
        providerUsable = true
        val row = r.out.lines().firstOrNull { it.contains("pkgname=$pkg") }
        val v = row?.let { Regex("currentstate=(-?\\d+)").find(it)?.groupValues?.get(1) } ?: "none"
        // Ghi ca dong (bo ten goi) de biet cau truc bang tren ROM nay
        LogBook.log("vivo_autostart_probe", "ok" to true, "pkg" to pkg, "currentstate" to v,
            "row" to row?.replace(pkg, "<pkg>")?.take(200))
        return v
    }

    /** Mo dung man hinh tu khoi chay / quyen cua app tren vivo; thu lan luot, cuoi cung la trang thong tin app. */
    fun openAutostart(ctx: Context, pkg: String): Boolean {
        val candidates = listOf(
            Intent().setComponent(ComponentName("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.SoftPermissionDetailActivity"))
                .putExtra("packagename", pkg),
            Intent().setComponent(ComponentName("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity")),
            Intent().setComponent(ComponentName("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.BgStartUpManager")),
            Intent().setComponent(ComponentName("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.PurviewTabActivity")),
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$pkg")),
        )
        return launchFirst(ctx, candidates, "autostart")
    }

    /** Man hinh pin nen / "tieu thu dien nen cao" cua iManager. */
    fun openBackgroundPower(ctx: Context, pkg: String): Boolean {
        val candidates = listOf(
            Intent().setComponent(ComponentName("com.iqoo.powersaving", "com.iqoo.powersaving.PowerSavingManagerActivity")),
            Intent().setComponent(ComponentName("com.vivo.abe", "com.vivo.applicationbehaviorengine.ui.ExcessivePowerManagerActivity")),
            Intent().setComponent(ComponentName("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity")),
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$pkg")),
        )
        return launchFirst(ctx, candidates, "bg_power")
    }

    private fun launchFirst(ctx: Context, intents: List<Intent>, what: String): Boolean {
        for ((i, it) in intents.withIndex()) {
            try {
                ctx.startActivity(it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                LogBook.log("open_settings", "what" to what, "variant" to i)
                return true
            } catch (_: Exception) {
            }
        }
        return false
    }
}
