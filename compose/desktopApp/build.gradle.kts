plugins {
    kotlin("jvm")
    id("org.jetbrains.kotlin.plugin.compose")
    id("org.jetbrains.compose")
}

kotlin {
    jvmToolchain(21)
}

compose.desktop {
    application {
        mainClass = "flow.desktop.MainKt"
        nativeDistributions {
            packageName = "Flow"
            packageVersion = "6.0.0"
        }
    }
}

dependencies {
    implementation(compose.desktop.currentOs)
    implementation(compose.material3)
    implementation(project(":core"))
implementation(project(":alarms"))
    implementation(project(":data"))
    implementation(project(":rustBridge"))
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.7.3")
    implementation("com.squareup.okhttp3:okhttp:4.12.0")
    implementation("org.jsoup:jsoup:1.18.1")
}

// The packaged app loads the Rust core through JNA (see RustLibrary in
// rustBridge). Copy the cargo library next to the app image so the bundled
// app finds it; development runs keep using the jna.library.path property
// set on the JavaExec tasks below.
val rustLibDir = rootProject.projectDir.parentFile.resolve("rust/target/debug")
val copyRustNativeLibrary by tasks.registering(Copy::class) {
    from(rustLibDir) {
        include("flow_core.dll", "libflow_core.so", "flow_core.dylib")
    }
    into(layout.buildDirectory.dir("compose/binaries/main/app/Flow"))
}
tasks.matching { it.name == "createDistributable" }.configureEach {
    finalizedBy(copyRustNativeLibrary)
}
tasks.withType<JavaExec> {
    // Load the Rust core's native library from the cargo workspace target.
    // Packaging copies it next to the app and drops this property.
    systemProperty(
        "jna.library.path",
        file("../../rust/target/debug").absolutePath,
    )
}