package com.hung.thongbaonhanh.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

@Composable
fun Chip(text: String, color: Color) {
    Box(
        Modifier.background(color.copy(alpha = 0.16f), RoundedCornerShape(50)).padding(horizontal = 8.dp, vertical = 2.dp),
    ) { Text(text, color = color, fontSize = 12.sp, style = MaterialTheme.typography.labelMedium) }
}

val Green = Color(0xFF2E9E5B)
val Amber = Color(0xFFC77700)
val Red = Color(0xFFD93025)
val Gray = Color(0xFF7A7A7A)

fun ago(ts: Long): String {
    if (ts <= 0) return "—"
    val s = (System.currentTimeMillis() - ts) / 1000
    return when {
        s < 60 -> "${s}s trước"
        s < 3600 -> "${s / 60} phút trước"
        s < 86400 -> "${s / 3600} giờ ${(s % 3600) / 60} phút trước"
        else -> "${s / 86400} ngày trước"
    }
}

fun duration(ts: Long): String {
    if (ts <= 0) return "—"
    val s = (System.currentTimeMillis() - ts) / 1000
    return when {
        s < 60 -> "${s} giây"
        s < 3600 -> "${s / 60} phút"
        s < 86400 -> "${s / 3600} giờ ${(s % 3600) / 60} phút"
        else -> "${s / 86400} ngày ${(s % 86400) / 3600} giờ"
    }
}
