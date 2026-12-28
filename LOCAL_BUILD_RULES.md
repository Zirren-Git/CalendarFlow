# Local Build Rules (not for GitHub)

These rules apply to building installers on this local Windows machine only.
Do not copy this file to GitHub.

## Prerequisites installed on this machine
- Flutter SDK 3.47.9 at C:\tools\flutter-3479 (stable channel)
- Dart SDK 3.13.7 (bundled with Flutter)
- Rust MSVC toolchain 1.100.1 (cargo, rustc, cargo-ndk)
- Inno Setup 6 (ISCC.exe at C:\Users\emil.gunnerlind\AppData\Local\Programs\Inno Setup 6\)
- Visual Studio Community 2026 (Desktop development with C++ workload)
- CMake 4.4.2 (from CLion, on PATH)
- Git (safe.directory configured for .offline-build pub-cache)

## Environment variables required for every build
```
PATH = C:\tools\flutter-3479\bin\cache\dart-sdk\bin;C:\Users\emil.gunnerlind\.cargo\bin;<existing PATH>
```
Run `vcvars64.bat` before building (sets up cl.exe, link.exe, lib.exe):
```
"C:\Program Files\Microsoft Visual Studio\18\Community\VC\Auxiliary\Build\vcvars64.bat"
```

## Build the Windows installer
1. Enable Windows desktop: `flutter config --enable-windows-desktop`
2. Get dependencies: `flutter pub get` (run from CFlow/app)
3. Apply branding: `dart ../tools/apply_branding.dart production windows`
4. Build the app: `flutter build windows --release --flavor production`
   - Uses patched Flutter tool (C:\tools\flutter-3479) that falls back to directory copy when symlinks are unavailable (no Developer Mode).
5. Build the Rust core DLL: `powershell -ExecutionPolicy Bypass -File tools\build_rust.ps1 -Windows`
   - Copies flow_core.dll into build\windows\x64\production\runner\Release\
6. Run Inno Setup: `ISCC.exe /DMyAppVersion=5.8.0 /DMyAppArch=x64 /DMyAppFlavor=production app\FlowSetup.iss`
   - Produces app\build\windows\x64\linwood-flow-windows-setup.exe

## Android
- Android SDK is installing; not yet verified for local builds.
- CI builds APKs/AABs and fastlane deploys to Play Store.

## Linux / macOS
- Cannot be built on this Windows machine.
- CI builds deb, rpm, AppImage, tar.gz, snap (Linux) and zip/dmg (macOS).

## GitHub release
- Push a `stable` tag to trigger the release pipeline.
- If CI is unavailable, create the release manually with the locally built installer.