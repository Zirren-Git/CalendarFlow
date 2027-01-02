# Packages the Windows app as a portable zip.
# Usage: powershell -ExecutionPolicy Bypass -File tools\package_windows.ps1
$ErrorActionPreference = "Stop"
$repo = Split-Path $PSScriptRoot -Parent
$dist = Join-Path $repo "compose\dist"
New-Item -ItemType Directory -Force $dist | Out-Null
$install = Join-Path $repo "compose\desktopApp\build\install\desktopApp"
if (-not (Test-Path $install)) {
    Write-Host "Run tools\build_compose.ps1 -Target windows first."
    exit 1
}
$zip = Join-Path $dist "CalendarFlow-windows-portable.zip"
if (Test-Path $zip) { Remove-Item $zip }
Compress-Archive -Path (Join-Path $install "*") -DestinationPath $zip
# The native library and a launcher with the DLL path set.
$dll = Join-Path $repo "rust\target\release\flow_ffi.dll"
$stage = Join-Path $env:TEMP "cf-package"
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Force $stage | Out-Null
Expand-Archive -Path $zip -DestinationPath $stage
Copy-Item $dll $stage
$launcher = @"
@echo off
set JAVA_OPTS=-Djava.library.path=%~dp0
"%~dp0bin\desktopApp.bat" %*
"@
[System.IO.File]::WriteAllText((Join-Path $stage "CalendarFlow.bat"), $launcher, (New-Object System.Text.UTF8Encoding($false)))
Remove-Item $zip
Compress-Archive -Path (Join-Path $stage "*") -DestinationPath $zip
Remove-Item $stage -Recurse -Force
Write-Host "Wrote $zip"