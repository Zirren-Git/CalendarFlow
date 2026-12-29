pub mod gen;
pub mod ical;
pub mod quick_input;
pub mod report;
pub mod write;
pub mod rust_api;
pub mod ffi;

// The UniFFI scaffolding for the Compose Multiplatform rewrite. The Flutter
// app keeps using the flutter_rust_bridge surface in `rust_api`; the two
// bridges coexist in this crate and share the same parsing modules.
uniffi::setup_scaffolding!();
