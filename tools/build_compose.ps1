# Builds the CalendarFlow Compose app (Android + Windows) locally.
# Usage:
#   powershell -ExecutionPolicy Bypass -File tools\build_compose.ps1            # both targets
#   powershell -ExecutionPolicy Bypass -File tools\build_compose.ps1 -Target windows
#   powershell -ExecutionPolicy Bypass -File tools\build_compose.ps1 -RunWindows
param(
    [ValidateSet("windows", "android", "both")]
    [string]$Target = "both",
    [switch]$RunWindows,
    [switch]$SkipRust
)

$ErrorActionPreference = "Stop"
$repo = Split-Path $PSScriptRoot -Parent

$env:PATH = "$env:USERPROFILE\.cargo\bin;$env:PATH"
$env:ANDROID_NDK_HOME = "C:\Android\sdk\ndk\27.2.12479018"

Push-Location "$repo\rust"
try {
    if (-not $SkipRust) {
        Write-Host "== Rust tests =="
        cargo test 2>&1 | Select-String "test result" | ForEach-Object { $_.Line }

        Write-Host "== Kotlin JNI bindings =="
        cargo run -p flow_ffi --bin jni-bindgen -- bindings src:flow_ffi `
            ..\compose\composeApp\src\commonMain\kotlin

        if ($Target -in "windows", "both") {
            Write-Host "== Rust release (Windows DLL) =="
            cargo build --release -p flow_ffi
        }
        if ($Target -in "android", "both") {
            Write-Host "== Rust release (Android .so) =="
            foreach ($abi in @("arm64-v8a", "armeabi-v7a", "x86_64")) {
                cargo ndk -t $abi -o ..\compose\composeApp\src\androidMain\jniLibs `
                    build --release -p flow_ffi
            }
        }
    }
}
finally {
    Pop-Location
}

Push-Location "$repo\compose"
try {
    if ($RunWindows) {
        Write-Host "== Running Windows app =="
        .\gradlew.bat :desktopApp:run
    }
    else {
        Write-Host "== Gradle build =="
        $tasks = @()
        if ($Target -in "windows", "both") { $tasks += ":desktopApp:installDist" }
        if ($Target -in "android", "both") { $tasks += ":androidApp:assembleDebug" }
        .\gradlew.bat @tasks
        Write-Host "APK:  compose\androidApp\build\outputs\apk\debug\androidApp-debug.apk"
        Write-Host "Desk: compose\desktopApp\build\install\desktopApp\bin\desktopApp.bat"
        Write-Host "Note: run the desktop exe with -Djava.library.path pointing at rust\target\release"
    }
}
finally {
    Pop-Location
}