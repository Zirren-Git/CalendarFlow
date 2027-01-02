# CalendarFlow rebuild: Compose Multiplatform + Rust

## Goal
A new app in `compose/` with shared Kotlin/Compose UI and all business logic in Rust.
Targets: **Android** and **Windows** only. The Flutter app in `app/` stays untouched until you retire it.

Decisions confirmed:
- New folder `compose/`, Flutter kept.
- Full core in Rust: storage, Skola24/GTC/food/CalDAV, parsing. Kotlin does UI only.
- Phased delivery, milestone by milestone.

## Architecture

```
compose/
  settings.gradle.kts
  gradle/libs.versions.toml
  androidApp/          # Android entry (Compose Multiplatform android target)
  desktopApp/          # Windows entry (Compose Desktop jvm target)
  composeApp/          # shared Kotlin: UI, navigation, state (commonMain + androidMain + jvmMain)
rust/
  flow_core/           # extended existing crate (ical.rs, quick_input.rs, report.rs, write.rs kept)
    src/db.rs          # SQLite via rusqlite (bundled), schema + migrations
    src/skola24.rs     # Skola24 login/session/schedule fetch (port of packages/skola24, proxy support)
    src/gtc.rs         # GTC exam import (port of packages/gtc)
    src/food.rs        # food menu Torslanda/Lindholmen
    src/caldav.rs      # CalDAV sync (uses ical.rs, report.rs, write.rs)
    src/year.rs        # school-year computation from schedule
    src/api.rs         # UniFFI-facing API surface
```

- **FFI: UniFFI.** Generates Kotlin bindings. Android uses JNI `.so`; Windows desktop loads `flow_core.dll` via JNA.
- **Rust deps:** rusqlite (bundled), reqwest + rustls, tokio, serde, chrono, existing roxmltree/regex.
- **Async:** Rust calls expose async UniFFI functions; Kotlin collects results with kotlinx.coroutines.
- **UI state:** plain Kotlin (no BLoC). Screens read data through a small `FlowCore` repository that wraps UniFFI calls.
- **Localizations:** port `app/lib/l10n` ARB strings into Compose string resources; Swedish default, keep existing languages that port cleanly.
- **Build scripts:** new `tools/build_compose.ps1` builds the Rust libs for both targets (cargo-ndk for Android ABIs, cargo for Windows) and runs Gradle. Local builds only, per your no-GitHub-Actions rule. Prerequisites already on the machine (Rust 1.100.1, cargo-ndk, VS 2026, CMake). Android SDK needs verifying before M0 ends.

## Milestones

### M0 — Scaffold and toolchain proof
- Create `compose/` Gradle KMP project, Android + Windows targets.
- Add UniFFI to `flow_core`, generate Kotlin bindings.
- `hello_world()` round trip runs on Windows desktop and Android emulator.
- `tools/build_compose.ps1` builds everything in one command.
- Verify: `cargo test` passes; app window opens on Windows; APK installs on emulator.

### M1 — Domain core in Rust
- SQLite schema and migrations in `db.rs` (events, groups, alarms, settings), ported from `api/lib/models`.
- School-year computation (`year.rs`), settings persistence.
- Rust unit tests for each module; logic ported from `api/` and `app/lib/models`.
- Verify: `cargo test` covers parser + db round trips.

### M2 — Data sources in Rust
- Skola24 client with session handling and proxy support (port `packages/skola24`, `proxy/`, `API-NOTES.md`).
- GTC exam importer (`packages/gtc` fixtures reused as Rust test fixtures).
- Food menu fetch, CalDAV two-way sync using the existing `ical.rs`/`report.rs`/`write.rs`.
- Verify: integration tests against stored fixtures; no live API calls in CI-less local runs.

### M3 — First user-facing build (phased delivery point)
- Navigation shell, theme (port `theme.dart` colors, dark mode).
- **Min dag** screen and **Schema** (week view with rooms), fed by the Rust core.
- Onboarding: Skola24 login + class select.
- Verify: manual run on Windows and Android emulator.

### M4 — Prov and alarms
- Exam list with reminders. Android: AlarmManager notifications. Windows: in-app reminder + notification via Win32 toast.

### M5 — Mat
- Food menu for Torslanda/Lindholmen, opening map/directions via platform intent/URL.

### M6 — Kalender, settings, backup
- Personal events CRUD with per-event color, CalDAV settings screen, data export/backup.

### M7 — Packaging
- Windows: adapt `FlowSetup.iss` for Inno Setup to package the new exe + dll.
- Android: signed release APK/AAB with Gradle signing config you provide.
- Local build only.

## Out of scope for this rebuild
- Linux, macOS, web targets.
- iOS/macOS folders.
- Retiring the Flutter app (separate decision after parity).

## Risks I will flag if hit
- UniFFI desktop library loading path can be fiddly with JNA; fallback is a small hand-written JNI shim.
- Skola24 session quirks may need live testing against the real service; I will pause and ask before hardcoding anything fragile.
- Workmanager-style background sync has no direct Compose equivalent; Android background work and Windows scheduled tasks need a design decision at M4.