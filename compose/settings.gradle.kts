pluginManagement {
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

dependencyResolutionManagement {
    repositories {
        google()
        mavenCentral()
    }
}

rootProject.name = "flow-compose"
include(":core")
include(":alarms")
include(":androidApp")
include(":data")
include(":rustBridge")
include(":desktopApp")
