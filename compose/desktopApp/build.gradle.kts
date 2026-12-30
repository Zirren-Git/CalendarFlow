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
    implementation(project(":data"))
    implementation(project(":rustBridge"))
}

tasks.withType<JavaExec> {
    // Load the Rust core's native library from the cargo workspace target.
    // Packaging copies it next to the app and drops this property.
    systemProperty(
        "jna.library.path",
        file("../../rust/target/debug").absolutePath,
    )
}
