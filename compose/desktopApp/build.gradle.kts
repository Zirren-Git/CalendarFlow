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
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.7.3")
    implementation("com.squareup.okhttp3:okhttp:4.12.0")
    implementation("org.jsoup:jsoup:1.18.1")
}

tasks.withType<JavaExec> {
    // Load the Rust core's native library from the cargo workspace target.
    // Packaging copies it next to the app and drops this property.
    systemProperty(
        "jna.library.path",
        file("../../rust/target/debug").absolutePath,
    )
}