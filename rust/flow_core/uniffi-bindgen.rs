//! The UniFFI binding generator for the Compose Multiplatform rewrite.
//!
//! Run from this directory after `cargo build`:
//! `cargo run --bin uniffi-bindgen -- generate --library target\\debug\\flow_core.dll --language kotlin --out-dir <kotlin dir>`
fn main() {
    uniffi::uniffi_bindgen_main()
}
