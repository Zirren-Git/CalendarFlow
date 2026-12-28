# INSTALL WINDOWS.ps1
# Unified Windows installer for Flow.
# Auto-detects architecture, downloads the correct installer from GitHub releases,
# runs it, and offers uninstall.
#
# Usage:
#   powershell -ExecutionPolicy Bypass -File "INSTALL WINDOWS.ps1"
#   (run with no arguments for the interactive menu)
#
# Everything is interactive. All defaults are safe.

param(
    [switch]$Uninstall,
    [switch]$NoPrompt,
    [string]$Version = '',
    [string]$Arch = 'auto',
    [string]$InstallDir = '',
    [switch]$DesktopShortcut = $true,
    [switch]$LaunchAfterInstall = $true
)

$ErrorActionPreference = 'Stop'
$repo = 'Zirren-Git/CalendarFlow'
$apiBase = "https://api.github.com/repos/$repo"
# Installers (Windows .exe) live in a separate release tagged v5.8.1-installers.
# Scripts + APKs live in v5.8.1.
$installerTag = 'v5.8.1-installers'

function Write-Banner {
    Write-Host ""
    Write-Host "╔════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "║          Flow - Windows Installer          ║" -ForegroundColor Cyan
    Write-Host "╚═════════════════════════════════════════════╝" -ForegroundColor Cyan
    Write-Host ""
}

function Write-Success($msg) { Write-Host "  [OK] $msg" -ForegroundColor Green }
function Write-Info($msg)  { Write-Host "  > $msg" -ForegroundColor Gray }
function Write-Warn($msg)  { Write-Host "  [!] $msg" -ForegroundColor Yellow }
function Write-Error($msg) { Write-Host "  [X] $msg" -ForegroundColor Red }

# ---- Detect architecture ----
function Get-SystemArch {
    if ([Environment]::Is64BitOperatingSystem) { return 'x86_64' }
    return 'x86'
}

if ($Arch -eq 'auto') { $Arch = Get-SystemArch }

switch ($Arch) {
    'x86_64' { $installerName = 'linwood-flow-windows-setup.exe' }
    'arm64'  { $installerName = 'linwood-flow-windows-setup-arm64.exe' }
    default  { Write-Error "Unsupported architecture: $Arch"; exit 1 }
}

Write-Banner
Write-Info "Architecture: $Arch"
Write-Info "Installer:    $installerName"
Write-Host ""

# ---- If no arguments at all, show interactive menu ----
$hasArgs = ($PSBoundParameters.Count -gt 0)
if (-not $hasArgs) {
    Write-Host "What would you like to do?" -ForegroundColor Yellow
    Write-Host "  1) Install Flow"
    Write-Host "  2) Uninstall Flow"
    Write-Host "  3) Exit"
    Write-Host ""
    $choice = Read-Host "  Select an option (1-3)"
    Write-Host ""
    if ($choice -eq '1') {
        # fall through to install flow
    } elseif ($choice -eq '2') {
        $Uninstall = $true
    } else {
        Write-Info "Goodbye!"
        exit 0
    }
}

# ---- Resolve version ----
if (-not $Version) {
    if ($Uninstall) {
        $Version = 'v5.8.1'  # version not needed for uninstall
    } else {
        Write-Error "You must specify a version to install. Use -Version v5.8.1."
        exit 1
    }
}

if (-not $Uninstall) {
    Write-Info "Resolving version $Version from installer release ($installerTag)..."
    $release = Invoke-RestMethod -Uri "$apiBase/releases/tags/$installerTag" -Headers @{ Accept = 'application/vnd.github+json' } -ErrorAction Stop
    Write-Info "Installer release tag: $installerTag"
    Write-Host ""
}

# ---- Uninstall mode ----
if ($Uninstall) {
    Write-Info "Uninstall mode enabled."
    $uninstaller = Join-Path $env:ProgramFiles "Flow\Flow\unins000.exe"
    if (-not (Test-Path $uninstaller)) {
        $uninstaller = Join-Path $env:LOCALAPPDATA "Programs\Flow\Flow\unins000.exe"
    }
    if (-not (Test-Path $uninstaller)) {
        Write-Error "Flow is not installed (no uninstaller found)."
        exit 1
    }
    Write-Info "Found uninstaller: $uninstaller"
    if (-not $NoPrompt) {
        $resp = Read-Host "  Uninstall Flow? [y/n] (default: y)"
        if ($resp -match '^[nN]') { Write-Info "Aborted."; exit 0 }
    }
    $args = @('/VERYSILENT', '/NORESTART')
    $proc = Start-Process -FilePath $uninstaller -ArgumentList $args -Wait -PassThru -ErrorAction Stop
    if ($proc.ExitCode -eq 0) { Write-Success "Flow uninstalled successfully." } else { Write-Error "Uninstaller exited with code $($proc.ExitCode)."; exit $proc.ExitCode }
    exit 0
}

# ---- Prompt for settings ----
if (-not $NoPrompt) {
    Write-Host "Installation settings:" -ForegroundColor Yellow
    $resp = Read-Host "  Install directory [(default)]"
    if ($resp -and $resp -ne '') { $InstallDir = $resp }
    $resp = Read-Host "  Create Desktop shortcut? [y/n] (default: y)"
    if ($resp -match '^[nN]') { $DesktopShortcut = $false }
    $resp = Read-Host "  Launch Flow after install? [y/n] (default: y)"
    if ($resp -match '^[nN]') { $LaunchAfterInstall = $false }
    Write-Host ""
}

# ---- Download ----
$assetUrl = "https://github.com/$repo/releases/download/$installerTag/$installerName"
Write-Info "Downloading $installerName..."
$tempDir = Join-Path $env:TEMP "flow-install-$Version"
New-Item -ItemType Directory -Path $tempDir -Force | Out-Null
$installerPath = Join-Path $tempDir $installerName
Invoke-WebRequest -Uri $assetUrl -OutFile $installerPath -ErrorAction Stop
$sizeMB = [math]::Round((Get-Item $installerPath).Length / 1MB, 2)
Write-Success "Downloaded $sizeMB MB"
Write-Host ""

# ---- Install ----
Write-Info "Running installer..."
$args = @('/VERYSILENT', '/NORESTART')
if ($InstallDir) { $args += @("/DIR=$InstallDir") }
if (-not $DesktopShortcut) { $args += @('/TASKS=!desktopicon') }

Write-Info "Arguments: $($args -join ' ')"
Write-Host ""

$proc = Start-Process -FilePath $installerPath -ArgumentList $args -Wait -PassThru -ErrorAction Stop

if ($proc.ExitCode -eq 0) {
    Write-Success "Flow installed successfully!"
    Write-Host ""
    Write-Host "  You can now start Flow from the Start Menu or Desktop shortcut." -ForegroundColor Gray
    if ($LaunchAfterInstall) {
        Write-Info "Launching Flow..."
        $flowExe = Join-Path $env:ProgramFiles "Flow\Flow\flow.exe"
        if (-not (Test-Path $flowExe)) { $flowExe = Join-Path $env:LOCALAPPDATA "Programs\Flow\Flow\flow.exe" }
        if (Test-Path $flowExe) { Start-Process $flowExe } else { Write-Warn "flow.exe not found at expected path." }
    }
} else {
    Write-Error "Installer exited with code $($proc.ExitCode)."
    exit $proc.ExitCode
}
