import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    alias(libs.plugins.kotlinJvm)
    alias(libs.plugins.composeMultiplatform)
    alias(libs.plugins.composeCompiler)
    application
}

kotlin {
    compilerOptions {
        jvmTarget.set(JvmTarget.JVM_17)
    }
}

dependencies {
    implementation(project(":composeApp"))
    implementation(compose.desktop.currentOs)
}

java {
    sourceCompatibility = JavaVersion.VERSION_17
    targetCompatibility = JavaVersion.VERSION_17
}

application {
    mainClass.set("org.calendarflow.desktop.MainKt")
}

tasks.named<JavaExec>("run") {
    // JNI loads flow_ffi.dll with System.loadLibrary; this is where it looks.
    systemProperty(
        "java.library.path",
        "${rootDir.parentFile.absolutePath}/rust/target/release"
    )
}
