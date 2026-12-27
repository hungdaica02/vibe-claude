package com.hung.thongbaonhanh.service

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.hung.thongbaonhanh.core.LogBook
import com.hung.thongbaonhanh.core.Prefs

/** Khoi dong may / cap nhat app: chay lai dich vu, kiem tra va ap dung lai. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        val reason = when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED -> "boot"
            Intent.ACTION_MY_PACKAGE_REPLACED -> "app_updated"
            else -> return
        }
        LogBook.log(reason, *LogBook.context())
        if (!Prefs.paired) return
        KeeperService.start(ctx, reason)
    }
}

/** Kiem tra du phong dinh ky. */
class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        KeeperService.onAlarm(ctx)
    }
}
