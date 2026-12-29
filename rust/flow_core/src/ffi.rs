//! The UniFFI surface for the Compose Multiplatform rewrite.
//!
//! The types here mirror the parser types in `quick_input` and `report` so
//! the core modules stay free of bridge dependencies. The mirror is small and
//! explicit on purpose: a Kotlin-facing contract should change deliberately.
//!
//! `parse_ical` is not exposed yet. The iCal document shape is being redesigned
//! when the Dart converter moves into Rust (Phase 4 of the rewrite plan).

use crate::{quick_input, report, rust_api, write};

/// The category a quick-input line carries, written as `#tag`.
#[derive(Debug, Clone, Copy, PartialEq, Eq, uniffi::Enum)]
pub enum QuickCategory {
    Exam,
    Lesson,
}

/// The result of reading a quick-input line.
#[derive(Debug, Clone, PartialEq, Eq, uniffi::Record)]
pub struct QuickParse {
    pub title: String,
    /// Due moment as epoch milliseconds (local wall clock), or none.
    pub due_epoch_ms: Option<i64>,
    pub category: Option<QuickCategory>,
}

/// One CalDAV REPORT response entry: href, etag and calendar-data.
#[derive(Debug, Clone, PartialEq, Eq, uniffi::Record)]
pub struct ReportEntry {
    pub href: String,
    pub etag: String,
    pub calendar_data: String,
}

/// Hello-world roundtrip used to validate the toolchain.
#[uniffi::export]
pub fn hello_world() -> String {
    rust_api::hello_world()
}

/// Quick-input parsing: the same parser the Flutter app calls.
/// `now_epoch_ms` is the current time in epoch milliseconds.
#[uniffi::export]
pub fn parse_quick_input(input: String, now_epoch_ms: i64) -> QuickParse {
    let parsed = quick_input::parse_quick_input(&input, now_epoch_ms);
    QuickParse {
        title: parsed.title,
        due_epoch_ms: parsed.due_epoch_ms,
        category: parsed.category.map(|category| match category {
            quick_input::QuickCategory::Exam => QuickCategory::Exam,
            quick_input::QuickCategory::Lesson => QuickCategory::Lesson,
        }),
    }
}

/// CalDAV REPORT parsing: href/etag/calendar-data per response.
#[uniffi::export]
pub fn parse_report(xml: String) -> Vec<ReportEntry> {
    report::parse_report(&xml)
        .into_iter()
        .map(|entry| ReportEntry {
            href: entry.href,
            etag: entry.etag,
            calendar_data: entry.calendar_data,
        })
        .collect()
}

/// The static calendar-query REPORT body.
#[uniffi::export]
pub fn calendar_query_body() -> String {
    report::calendar_query_body()
}

/// Outgoing VCALENDAR payload generation.
#[uniffi::export]
pub fn write_calendar(payload: String) -> String {
    write::write_calendar(&payload)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn hello_world_matches_the_flutter_surface() {
        assert_eq!(hello_world(), rust_api::hello_world());
    }

    #[test]
    fn quick_input_mirror_matches_the_core_parser() {
        let mirrored = parse_quick_input("Maths tomorrow".into(), 0);
        let core = quick_input::parse_quick_input("Maths tomorrow", 0);
        assert_eq!(mirrored.title, core.title);
        assert_eq!(mirrored.due_epoch_ms, core.due_epoch_ms);
    }

    #[test]
    fn report_and_write_mirrors_match_the_core() {
        assert_eq!(calendar_query_body(), report::calendar_query_body());
        assert_eq!(write_calendar("x".into()), write::write_calendar("x"));
    }
}
