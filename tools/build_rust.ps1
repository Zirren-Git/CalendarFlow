# Builds the Rust core (flow_core) for every target the app ships.
#
# Usage:
#   powershell -ExecutionPolicy Bypass -File tools\build_rust.ps1 -All
#   powershell -ExecutionPolicy Bypass -File tools\build_rust.ps1 -HostDebug
#
# -HostDebug debug dylib for `flutter test` (rust/target/debug/flow_core.dll)
# -Android  release .so per ABI into app/android/app/src/main/jniLibs
# -Windows  release cdylib; copy flow_core.dll next to the Windows runner exe
#
# Requires: rustup with the MSVC and Android targets, cargo-ndk, and the
# Android NDK (ANDROID_NDK_HOME or the SDK's ndk/ folder).

param(
    # NOT called $Host: Windows PowerShell refuses to bind a parameter to the
    # read-only automatic variable $Host, which made every run that used
    # -Host or -All die before building anything. That silent failure is how
    # a release once shipped without flow_core.dll.
    [switch]$HostDebug,
    [switch]$Android,
    [switch]$Windows,
    [switch]$All,
    # Build output root for the Windows copy. Defaults to x64; CI passes the
    # matrix arch directory so arm64 installers get the DLL too.
    [string]$BuildRoot = ''
)

$ErrorActionPreference = 'Stop'

if (-not ($HostDebug -or $Android -or $Windows -or $All)) { $All = $true }
if ($All) { $HostDebug = $Android = $Windows = $true }

$repoRoot = Split-Path -Parent $PSScriptRoot
$rustDir = Join-Path $repoRoot 'rust'
$cargo = (Get-Command cargo).Source

function Invoke-Cargo([string[]]$Arguments) {
    & $cargo @Arguments
    if ($LASTEXITCODE -ne 0) { throw "cargo $($Arguments -join ' ') failed" }
}

if ($HostDebug) {
    Push-Location $rustDir
    try {
        Invoke-Cargo @('build')
        Write-Host "host dylib: $rustDir\target\debug\flow_core.dll"
    }
    finally { Pop-Location }
}

if ($Android) {
    $sdk = Join-Path $env:LOCALAPPDATA 'Android\Sdk'
    $ndkParent = Join-Path $sdk 'ndk'
    if (-not $env:ANDROID_NDK_HOME -and (Test-Path $ndkParent)) {
        $ndk = Get-ChildItem $ndkParent -Directory | Select-Object -First 1
        if ($ndk) { $env:ANDROID_NDK_HOME = $ndk.FullName }
    }
    Push-Location $rustDir
    try {
        $jniLibs = Join-Path $repoRoot 'app\android\app\src\main\jniLibs'
        & (Join-Path (Split-Path $cargo) 'cargo-ndk.exe') `
            -t arm64-v8a -t armeabi-v7a -t x86_64 `
            -o $jniLibs build --release
        if ($LASTEXITCODE -ne 0) { throw 'cargo ndk build failed' }
        Write-Host "android libs in $jniLibs"
    }
    finally { Pop-Location }
}

if ($Windows) {
    Push-Location $rustDir
    try {
        Invoke-Cargo @('build', '--release')
    }
    finally { Pop-Location }
    $dll = Join-Path $rustDir 'target\release\flow_core.dll'
    if (-not (Test-Path $dll)) { throw "missing $dll" }
    # Copy next to every Flutter Windows build output so the runner finds it.
    $buildRoot = $BuildRoot
    if (-not $buildRoot) { $buildRoot = Join-Path $repoRoot 'app\build\windows\x64' }
    if (Test-Path $buildRoot) {
        Get-ChildItem $buildRoot -Recurse -Filter '*.exe' |
            Where-Object { $_.Directory.Name -eq 'Release' -or $_.Directory.Name -eq 'Debug' } |
            ForEach-Object {
                Copy-Item $dll (Join-Path $_.Directory.FullName 'flow_core.dll') -Force
                Write-Host "copied dll to $($_.Directory.FullName)"
            }
    }
    Write-Host "windows cdylib: $dll"
}
