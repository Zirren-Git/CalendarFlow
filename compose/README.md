# Flow Compose Multiplatform rewrite

The Kotlin replacement for the Flutter app. Design spec: ../docs/design-system.md.

## Modules

- `core` - pure Kotlin logic: design palettes first, database and sync later.
- `rustBridge` - UniFFI Kotlin bindings to `../rust/flow_core`, loaded via JNA.
- `desktopApp` - Compose for Desktop window (Phase 3 skeleton).

## Prerequisites

- JDK 21 (set JAVA_HOME).
- Rust MSVC toolchain with cargo.
- Gradle wrapper included; no global Gradle needed.

## Build and test

From this directory:

    .\gradlew.bat build

The `rustBridge` tests load the debug native library from `../rust/target/debug`.
Build it first when it is missing:

    cd ..\rust\flow_core ; cargo build

## Regenerate the Rust Kotlin bindings

After changing `rust/flow_core/src/ffi.rs`:

    cd ..\rust\flow_core
    cargo build
    cargo run --bin uniffi-bindgen -- generate --library ..\target\debug\flow_core.dll --language kotlin --out-dir ..\..\compose\rustBridge\src\main\kotlin

The generated file is `rustBridge/src/main/kotlin/uniffi/flow_core/flow_core.kt`.
Do not hand-edit it.
