package flow.bridge

import java.io.File

/// Points JNA at the Rust core's native library before the generated
/// UniFFI bindings load it.
///
/// Development runs get the library from the cargo target dir through the
/// `jna.library.path` system property that the Gradle run/test tasks set.
/// The packaged app has no such property, so this locator fills it in from
/// the running jar's location: the library is copied next to the app image
/// (see the `copyRustNativeLibrary` task in desktopApp's build script), and
/// a jpackage image keeps the jars one level below the launcher, so both
/// the jar directory and its parent are offered to JNA.
///
/// Calling this more than once is harmless: the first call wins when the
/// property is already set.
object RustLibrary {
    fun install() {
        if (!System.getProperty("jna.library.path").isNullOrBlank()) return
        val candidates = mutableListOf<File>()
        // The working directory covers `gradlew run` outside the JavaExec
        // property and a launcher started from the app folder.
        System.getProperty("user.dir")?.let { candidates.add(File(it)) }
        // The jar's own location, then the folders around it: in a jpackage
        // image the launcher sits one level above the jars.
        val codeSource = object {}::class.java.protectionDomain.codeSource?.location
        val jarDir = codeSource?.toURI()?.let { runCatching { File(it) }.getOrNull() }
        if (jarDir != null) {
            candidates.add(jarDir)
            jarDir.parentFile?.let { candidates.add(it) }
            jarDir.parentFile?.parentFile?.let { candidates.add(it) }
        }
        val existing = candidates
            .filter { it.isDirectory }
            .distinctBy { it.absolutePath }
            .joinToString(File.pathSeparator)
        if (existing.isNotBlank()) {
            System.setProperty("jna.library.path", existing)
        }
    }
}
