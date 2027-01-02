# CalendarFlow Compose app (rebuild)

Compose Multiplatform UI + Rust core (`rust/flow_core` behind the
`rust/flow_ffi` JNI bridge). Targets: Android and Windows.

## Build everything

```
powershell -ExecutionPolicy Bypass -File ..\tools\build_compose.ps1
```

## Run the Windows app

```
java "-Djava.library.path=<repo>\rust\target\release" -cp "compose\desktopApp\build\install\desktopApp\lib\*" org.calendarflow.desktop.MainKt
```

Or from `compose\`: `.\gradlew.bat :desktopApp:run` (sets the path for you).

## Build the APK

```
.\gradlew.bat :androidApp:assembleDebug
```

Native libraries come from `composeApp\src\androidMain\jniLibs`,
built by `cargo ndk` inside `build_compose.ps1`.

## Regenerate Kotlin bindings after Rust API changes

```
cd ..\rust
cargo run -p flow_ffi --bin jni-bindgen -- bindings src:flow_ffi ..\compose\composeApp\src\commonMain\kotlin
```

## Structure

- `composeApp` - shared Kotlin UI + generated UniFFI JNI bindings.
- `androidApp` - Android entry point.
- `desktopApp` - Windows entry point (Compose Desktop).
- `../rust/flow_ffi` - JNI scaffolding around `flow_core` (UniFFI).
## Packaging

- Windows portable zip: `powershell -ExecutionPolicy Bypass -File ..\tools\package_windows.ps1`
  after `build_compose.ps1 -Target windows`. The zip contains the launcher
  `CalendarFlow.bat`, the JVM libs and `flow_ffi.dll`.
- Signed Android APK: `gradlew :androidApp:assembleRelease`. Signing reads
  `keystore.properties`, which stays out of git. Generate the keystore once
  with keytool and write the properties file.