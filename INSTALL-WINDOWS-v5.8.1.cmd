@echo off
setlocal EnableDelayedExpansion

:: INSTALL-WINDOWS-v5.8.1.cmd
:: Double-click to run the interactive menu.
:: Windows installers (.exe) are downloaded from the GitHub release.
::
:: Usage:
::   "INSTALL-WINDOWS-v5.8.1.cmd"          (interactive menu)
::   "INSTALL-WINDOWS-v5.8.1.cmd" --uninstall

title Flow - Windows Installer
color 3F

:: ---- Banner ----
echo.
echo ============================================
echo   Flow - Windows Installer
echo ============================================
echo.

:: ---- Detect architecture ----
set "ARCH=%PROCESSOR_ARCHITECTURE%"
if "%ARCH%"=="AMD64" (
    set "INSTALLER=linwood-flow-windows-setup.exe"
) else if "%ARCH%"=="ARM64" (
    set "INSTALLER=linwood-flow-windows-setup-arm64.exe"
) else (
    set "ARCH=x86"
    set "INSTALLER=linwood-flow-windows-setup.exe"
)

echo Detected architecture: %ARCH%
echo Installer:           %INSTALLER%
echo.

:: ---- If no arguments, show interactive menu ----
if "%~1"=="" (
    echo What would you like to do?
    echo   1) Install Flow
    echo   2) Uninstall Flow
    echo   3) Exit
    echo.
    set /p CHOICE=Select an option (1-3):
    echo.
    if "%CHOICE%"=="1" goto :install
    if "%CHOICE%"=="2" goto :uninstall
    echo Goodbye!
    pause
    goto :eof
)

:: ---- Parse arguments ----
set "UNINSTALL=0"
set "INSTALL_DIR="
set "DESKTOP=1"
set "LAUNCH=1"

:parse_args
if "%~1"=="" goto :done_args
if "%~1"=="--uninstall" set "UNINSTALL=1" & shift & goto :parse_args
if "%~1"=="--no-prompt" set "NOPROMPT=1" & shift & goto :parse_args
if "%~1"=="--arch" set "ARCH=%~2" & shift & shift & goto :parse_args
if "%~1"=="--dir" set "INSTALL_DIR=%~2" & shift & shift & goto :parse_args
if "%~1"=="--no-desktop" set "DESKTOP=0" & shift & goto :parse_args
if "%~1"=="--no-launch" set "LAUNCH=0" & shift & goto :parse_args
echo Unknown argument: %~1
shift
goto :parse_args
:done_args

:: ---- Uninstall mode ----
if "%UNINSTALL%"=="1" goto :uninstall

:: ---- Download installer ----
set "REPO=Zirren-Git/CalendarFlow"
set "TAG=v5.8.1"
set "ASSET_URL=https://github.com/%REPO%/releases/download/%TAG%/%INSTALLER%"
set "INSTALLER_PATH=%TEMP%\flow-install\%INSTALLER%"

echo Downloading %INSTALLER% ...
if not exist "%TEMP%\flow-install\" mkdir "%TEMP%\flow-install"
powershell -Command "Invoke-WebRequest -Uri '%ASSET_URL%' -OutFile '%INSTALLER_PATH%'"
if %ERRORLEVEL% neq 0 (
    echo [X] Download failed.
    pause
    exit /b 1
)

for %%f in ("%INSTALLER_PATH%") do set "SIZE=%%~zf"
set /a SIZE_MB=!SIZE!/1048576
echo [OK] %SIZE_MB% MB
echo.

:: ---- Prompt for settings ----
echo Installation settings:
set /p INSTALL_DIR=  Install directory [(default)]:
set /p DESKTOP_Q=  Create Desktop shortcut? [y/n] (default: y):
if /i "%DESKTOP_Q%"=="n" set "DESKTOP=0"
set /p LAUNCH_Q=  Launch Flow after install? [y/n] (default: y):
if /i "%LAUNCH_Q%"=="n" set "LAUNCH=0"
echo.

:: ---- Install ----
echo Running installer...
set "ARGS=/VERYSILENT /NORESTART"
if defined INSTALL_DIR set "ARGS=!ARGS! /DIR=%INSTALL_DIR%"
if "%DESKTOP%"=="0" set "ARGS=!ARGS! /TASKS=!desktopicon!"
echo   Arguments: !ARGS!
echo.

start "" /wait "%INSTALLER_PATH%" !ARGS!
if %ERRORLEVEL% equ 0 (
    echo [OK] Flow installed successfully!
    echo.
    echo   You can now start Flow from the Start Menu or Desktop shortcut.
    if "%LAUNCH%"=="1" (
        echo   > Launching Flow...
        set "FLOW_EXE=%ProgramFiles%\Flow\Flow\flow.exe"
        if not exist "!FLOW_EXE!" set "FLOW_EXE=%LOCALAPPDATA%\Programs\Flow\Flow\flow.exe"
        if exist "!FLOW_EXE!" (
            start "" "!FLOW_EXE!"
        ) else (
            echo [!] flow.exe not found at expected path.
        )
    )
    pause
    goto :eof
) else (
    echo [X] Installer exited with code %ERRORLEVEL%.
    pause
    exit /b %ERRORLEVEL%
)

:: ---- Uninstall ----
:uninstall
echo Uninstall mode enabled.
set "UNINSTALLER=%ProgramFiles%\Flow\Flow\unins000.exe"
if not exist "%UNINSTALLER%" set "UNINSTALLER=%LOCALAPPDATA%\Programs\Flow\Flow\unins000.exe"
if not exist "%UNINSTALLER%" (
    echo [X] Flow is not installed (no uninstaller found).
    pause
    exit /b 1
)
echo Found uninstaller: %UNINSTALLER%
if not defined NOPROMPT (
    set /p CONFIRM=  Uninstall Flow? [y/n] (default: y):
    if /i "%CONFIRM%"=="n" (
        echo Aborted.
        pause
        goto :eof
    )
)
echo Running uninstaller...
start "" /wait "%UNINSTALLER%" /VERYSILENT /NORESTART
if %ERRORLEVEL% equ 0 (
    echo [OK] Flow uninstalled successfully.
) else (
    echo [X] Uninstaller exited with code %ERRORLEVEL%.
)
pause
goto :eof
