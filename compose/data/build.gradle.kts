plugins {
    kotlin("jvm")
}

kotlin {
    jvmToolchain(21)
}

dependencies {
    // The same SQLite the Flutter app used through sqflite; the JVM driver
    // reads and writes the identical file format.
    api("org.xerial:sqlite-jdbc:3.46.0.0")
    // The sync layer calls into the Rust core (parseReport, parseIcal,
    // calendarQueryBody) through the UniFFI bindings.
    implementation(project(":rustBridge"))
    testImplementation(kotlin("test"))
}
