//! The UniFFI surface for the Compose Multiplatform rewrite.
//!
//! The types here mirror the parser types in `quick_input` and `report` so
//! the core modules stay free of bridge dependencies. The mirror is small and
//! explicit on purpose: a Kotlin-facing contract should change deliberately.
//!
//! `parse_ical` exposes the iCal parser in `ical` through the same mirror
//! pattern (Phase 4 of the rewrite plan, read side).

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

/// A parsed iCal moment: epoch milliseconds plus whether it was UTC (`Z`).
/// Mirrors `ical::IcalDateTime` (the flattened form the Dart layer expects).
#[derive(Debug, Clone, Copy, PartialEq, Eq, uniffi::Record)]
pub struct IcalMoment {
    pub epoch_ms: i64,
    pub is_utc: bool,
}

/// A parsed RRULE line. `freq`: 0 daily, 1 weekly, 2 monthly, 3 yearly
/// (kept as the core's raw numeric code). `by_week_days` uses Dart weekday
/// numbers (1 = Monday .. 7 = Sunday).
#[derive(Debug, Clone, PartialEq, Eq, uniffi::Record)]
pub struct IcalRrule {
    pub freq: u8,
    pub interval: i64,
    pub count: i64,
    pub until: Option<IcalMoment>,
    pub by_week_days: Vec<u8>,
    pub by_month_days: Vec<u8>,
}

/// One VEVENT. `status` is the core's lower-case string:
/// `confirmed` | `tentative` | `cancelled`.
#[derive(Debug, Clone, PartialEq, Eq, uniffi::Record)]
pub struct IcalEvent {
    pub name: String,
    pub description: String,
    pub location: String,
    pub start: Option<IcalMoment>,
    pub end: Option<IcalMoment>,
    pub status: String,
    pub rrule: Option<IcalRrule>,
    /// EXDATE moments as epoch seconds (like the Dart `secondsSinceEpoch`).
    pub exdates: Vec<i64>,
}

/// One VTODO. `status` is the core's lower-case string:
/// `todo` | `in_progress` | `done`.
#[derive(Debug, Clone, PartialEq, Eq, uniffi::Record)]
pub struct IcalTodo {
    pub name: String,
    pub description: String,
    pub status: String,
    pub priority: i64,
}

/// A whole VCALENDAR payload.
#[derive(Debug, Clone, PartialEq, Eq, uniffi::Record)]
pub struct IcalDocument {
    pub name: Option<String>,
    pub items: Vec<IcalEvent>,
    pub notes: Vec<IcalTodo>,
}

// --- core -> mirror conversions -------------------------------------------------

fn mirror_moment(m: crate::ical::IcalDateTime) -> IcalMoment {
    IcalMoment { epoch_ms: m.epoch_ms, is_utc: m.is_utc }
}

fn mirror_rrule(r: &crate::ical::IcalRrule) -> IcalRrule {
    IcalRrule {
        freq: r.freq,
        interval: r.interval,
        count: r.count,
        until: r.until.map(mirror_moment),
        by_week_days: r.by_week_days.clone(),
        by_month_days: r.by_month_days.clone(),
    }
}

fn mirror_event(i: &crate::ical::IcalItem) -> IcalEvent {
    IcalEvent {
        name: i.name.clone(),
        description: i.description.clone(),
        location: i.location.clone(),
        start: i.start.map(mirror_moment),
        end: i.end.map(mirror_moment),
        status: i.status.clone(),
        rrule: i.rrule.as_ref().map(mirror_rrule),
        exdates: i.exdates.clone(),
    }
}

fn mirror_todo(n: &crate::ical::IcalNote) -> IcalTodo {
    IcalTodo {
        name: n.name.clone(),
        description: n.description.clone(),
        status: n.status.clone(),
        priority: n.priority,
    }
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

/// iCal parsing: the parser the Dart converter's logic was ported into.
/// `text` is the raw VCALENDAR payload.
#[uniffi::export]
pub fn parse_ical(text: String) -> IcalDocument {
    let doc = crate::ical::parse_ical(&text);
    IcalDocument {
        name: doc.name,
        items: doc.items.iter().map(mirror_event).collect(),
        notes: doc.notes.iter().map(mirror_todo).collect(),
    }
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

    #[test]
    fn ical_mirror_matches_the_golden_fixture() {
        // Same golden fixture as tests/golden_ical_test.rs, parsed through the
        // UniFFI-exported wrapper.
        let doc = parse_ical(include_str!("../tests/golden_sync.ics").into());
        assert_eq!(doc.name.as_deref(), Some("Work"));
        assert_eq!(doc.items.len(), 1);
        assert_eq!(doc.notes.len(), 1);

        let item = &doc.items[0];
        assert_eq!(item.name, "Team meeting");
        // Folded line: "Weekly " + continuation " sync" (fold space removed).
        assert_eq!(item.description, "Weekly sync");
        assert_eq!(item.location, "Room 1");
        assert_eq!(item.status, "confirmed");

        // DTSTART:20261224T100000Z -> UTC.
        let start = item.start.expect("start");
        assert!(start.is_utc);
        let expect = chrono::DateTime::parse_from_rfc3339("2026-12-24T10:00:00Z")
            .unwrap()
            .timestamp_millis();
        assert_eq!(start.epoch_ms, expect);

        let rrule = item.rrule.as_ref().expect("rrule");
        assert_eq!(rrule.freq, 1);
        assert_eq!(rrule.by_week_days, vec![4]);

        // EXDATE:20270101T100000Z -> epoch seconds.
        assert_eq!(item.exdates.len(), 1);
        let expect_ex = chrono::DateTime::parse_from_rfc3339("2027-01-01T10:00:00Z")
            .unwrap()
            .timestamp();
        assert_eq!(item.exdates[0], expect_ex);

        let note = &doc.notes[0];
        assert_eq!(note.name, "Write report");
        assert_eq!(note.status, "in_progress");
        assert_eq!(note.priority, 3);
    }
}