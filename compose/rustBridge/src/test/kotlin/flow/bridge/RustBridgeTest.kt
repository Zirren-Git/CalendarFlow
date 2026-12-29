package flow.bridge

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import uniffi.flow_core.helloWorld
import uniffi.flow_core.parseQuickInput

/// The bridge proof: Kotlin calls into the same Rust core the Flutter app
/// used, through UniFFI and JNA.
class RustBridgeTest {
    @Test
    fun theRustCoreAnswersHelloWorld() {
        assertEquals("Hello from Rust core", helloWorld())
    }

    @Test
    fun quickInputParsesThroughTheBridge() {
        val parsed = parseQuickInput("buy milk", 0)
        assertEquals("buy milk", parsed.title)
        assertNull(parsed.dueEpochMs)
        assertNull(parsed.category)
    }
}
