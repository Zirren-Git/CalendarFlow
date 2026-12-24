//! Public Rust API exposed to Flutter through flutter_rust_bridge.

use flutter_rust_bridge::frb;

/// Hello-world roundtrip used to validate the toolchain (M1).
#[frb]
pub fn hello_world() -> String {
    "Hello from Rust core".into()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn hello_world_roundtrip() {
        assert_eq!(hello_world(), "Hello from Rust core");
    }
}

/// Quick-input parsing (M2): the Dart widget calls this instead of its own
/// parser. `now_epoch_ms` is `DateTime.now().millisecondsSinceEpoch`.
#[frb]
pub fn parse_quick_input(input: String, now_epoch_ms: i64) -> crate::quick_input::QuickParse {
    crate::quick_input::parse_quick_input(&input, now_epoch_ms)
}

/// iCal parsing (M3): structured VEVENT/VTODO data for the Dart sync layer.
#[frb]
pub fn parse_ical(text: String) -> crate::ical::IcalDoc {
    crate::ical::parse_ical(&text)
}

/// CalDAV REPORT parsing (M3): href/etag/calendar-data per response.
#[frb]
pub fn parse_report(xml: String) -> Vec<crate::report::ReportEntry> {
    crate::report::parse_report(&xml)
}

/// The static calendar-query REPORT body (M3).
#[frb]
pub fn calendar_query_body() -> String {
    crate::report::calendar_query_body()
}

/// Outgoing VCALENDAR payload generation (M4): formats the body Dart used to
/// build with `ICalConverter.write`.
#[frb]
pub fn write_calendar(payload: String) -> String {
    crate::write::write_calendar(&payload)
}
