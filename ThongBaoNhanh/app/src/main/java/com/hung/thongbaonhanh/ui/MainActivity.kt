package com.hung.thongbaonhanh.ui

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.Color
import com.hung.thongbaonhanh.core.Prefs
import com.hung.thongbaonhanh.service.KeeperService

class MainActivity : ComponentActivity() {
    private val vm: MainViewModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            AppTheme {
                var screen by rememberSaveable { mutableStateOf(if (Prefs.setupDismissed) "home" else "setup") }
                val setup by vm.setup.collectAsState()
                BackHandler(enabled = screen != "home" && Prefs.setupDismissed) { screen = "home" }
                when (screen) {
                    "setup" -> SetupScreen(vm, setup, onDone = { vm.finishSetup(); screen = "home" }, onBack = if (Prefs.setupDismissed) ({ screen = "home" }) else null)
                    "diag" -> DiagScreen(vm, onBack = { screen = "home" })
                    else -> HomeScreen(vm, onSetup = { screen = "setup" }, onDiag = { screen = "diag" })
                }
            }
        }
    }

    override fun onResume() {
        super.onResume()
        vm.refreshSetup()
        if (Prefs.setupDismissed && Prefs.paired) KeeperService.start(this, "app_open")
    }
}

@Composable
fun AppTheme(content: @Composable () -> Unit) {
    val dark = isSystemInDarkTheme()
    val scheme = if (dark) darkColorScheme(
        primary = Color(0xFF5FD4C0), secondary = Color(0xFFFFC857), tertiary = Color(0xFF8AB4F8),
    ) else lightColorScheme(
        primary = Color(0xFF00796B), secondary = Color(0xFFB7791F), tertiary = Color(0xFF1A73E8),
    )
    MaterialTheme(colorScheme = scheme, content = content)
}
