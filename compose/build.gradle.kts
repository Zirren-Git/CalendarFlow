plugins {
    // The plugin versions live here, once. Each module applies them
    // without a version, so the Kotlin plugin is loaded a single time.
    kotlin("jvm") version "2.0.21" apply false
kotlin("android") version "2.0.21" apply false
id("com.android.application") version "8.7.3" apply false
    id("org.jetbrains.kotlin.plugin.compose") version "2.0.21" apply false
    id("org.jetbrains.compose") version "1.7.3" apply false
}
