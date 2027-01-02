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

rootProject.name = "CalendarFlowCompose"
include(":composeApp")
include(":androidApp")
include(":desktopApp")
