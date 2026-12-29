plugins {
    kotlin("jvm")
}

kotlin {
    jvmToolchain(21)
}

dependencies {
    // The UniFFI Kotlin bindings talk to the native library through JNA.
    api("net.java.dev.jna:jna:5.15.0")
    testImplementation(kotlin("test"))
}

tasks.withType<Test> {
    // The debug build of the Rust core lives in the cargo workspace target.
    // Release packaging copies the native library next to the app instead.
    systemProperty(
        "jna.library.path",
        file("../../rust/target/debug").absolutePath,
    )
}
