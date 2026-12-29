# CFlow inventory (retheme-and-kmp branch)

Snapshot at plan approval. Root: `D:\CalendarFlow`.

## Flutter app (`app\`, Flutter 3.47.9, Dart 3.13.7)

### Pages (`app\lib\pages`, 66 dart files)
alarm, calendar, dashboard, events, food, gtc, notes, onboarding,
resources, settings, skola24, sources, tasks

### Cubits (`app\lib\cubits`)
alarm, flow, food, gtc, school_year, settings, skola24, task
(+ generated `*.mapper.dart`, regen with build_runner)

### Blocs (`app\lib\blocs`)
sourced_paging (+ event/state)

### Other lib areas
- `app\lib\api\` — services: backup, directory, school_matching, school_year, settings, update
- `app\lib\rust\` — flutter_rust_bridge v2 bindings (frb_generated.*) + typed wrappers: ical, quick_input, report, rust_api
- `app\lib\ui\planner\` — data, quick_add, screens, shell, state, theme, widgets
- `app\lib\widgets\` — 16 shared widgets
- `app\lib\theme.dart`, `app\lib\main.dart` — theme resolution
- `app\lib\helpers\theme_mode.dart` — deleted by Phase 1

## Dart core package (`api\`, package `flow_api`)
- sqflite database + migration chain (`services\database.dart`, `services\migration.dart`, `services\source.dart`)
- WebSocket sync (`web_socket_channel`), caching (`models\cached.dart`)
- iCal converter (`converters\ical.dart`)
- ~60 model/service files: event, event item, note, label, resource, user, group (database/group/model/mapper/user/service each)

## Rust core (`rust\flow_core`, ~76 KB, 8 files)
Entry points (`src\lib.rs`, `src\rust_api.rs`):
- `hello_world()`
- `parse_quick_input(input, now_epoch_ms) -> QuickParse`
- `parse_ical(text) -> IcalDoc`
- `parse_report(xml) -> Vec<ReportEntry>`
- `calendar_query_body() -> String`
- `write_calendar(payload) -> String`

Modules: gen (frb generated), ical, quick_input, report, write, rust_api.
Phase 4 note: `api\lib\converters\ical.dart` (Dart) should move into Rust `ical.rs`.

## Toolchain (per LOCAL_BUILD_RULES.md)
- Flutter 3.47.9 at `C:\tools\flutter-3479`, Dart 3.13.7 bundled
- Rust MSVC 1.101, cargo-ndk
- Inno Setup 6, VS Community 2026, CMake 4.4.2
- JDK/Android SDK: NOT yet installed (needed Phase 3)
- Local builds only, no GitHub Actions