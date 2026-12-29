package flow.desktop

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Window
import androidx.compose.ui.window.application
import flow.core.Designs
import uniffi.flow_core.helloWorld

/// The Phase 3 skeleton: one window, one design's colours, one Rust call.
/// Every later phase replaces pieces of this with real screens.
fun main() = application {
    Window(onCloseRequest = ::exitApplication, title = "Flow") {
        val design = remember { Designs.forId(Designs.defaultId) }
        val rust = remember { runCatching { helloWorld() } }
        MaterialTheme {
            Surface(
                modifier = Modifier.fillMaxSize(),
                color = Color(design.canvas),
            ) {
                Column(
                    modifier = Modifier.padding(24.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Text(
                        "Flow ${design.id} · ${design.brightness}",
                        color = Color(design.primary),
                        style = MaterialTheme.typography.headlineMedium,
                    )
                    Text(
                        rust.getOrDefault("Rust core did not load"),
                        color = Color(design.card).let {
                            if (design.brightness == flow.core.Brightness.Dark)
                                Color(0xFFF1F5F9UL) else Color(0xFF0F172AUL)
                        },
                        style = MaterialTheme.typography.bodyMedium,
                    )
                }
            }
        }
    }
}
