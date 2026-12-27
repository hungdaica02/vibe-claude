package com.hung.thongbaonhanh.core

/** Kiem tra ten goi truoc khi ghep vao lenh shell. */
object Pkg {
    private val RE = Regex("^[A-Za-z][A-Za-z0-9_]*(\\.[A-Za-z0-9_]+)+$")
    fun valid(p: String?): Boolean = p != null && p.length <= 255 && RE.matches(p)
    fun require(p: String): String {
        require(valid(p)) { "Ten goi khong hop le: $p" }
        return p
    }

    const val GMS = "com.google.android.gms"
    const val GSF = "com.google.android.gsf"
    const val VENDING = "com.android.vending"
    val GOOGLE_CORE = listOf(GMS, GSF, VENDING)
}
