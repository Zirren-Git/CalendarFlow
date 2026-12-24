//! Outgoing VCALENDAR payload generation, ported from the write side of
//! `api/lib/converters/ical.dart` (M4 of the Planner plan).
//!
//! Dart serialises the current `CachedData` (items + notes + calendar name)
//! to JSON; this module formats the exact iCal lines the Dart `write` family
//! produced, so the server receives identical payloads. The offline request
//! queue stays in Dart.
//!
//! NOTE (behavior drift watch): escaping, UTC formatting and the RRULE line
//! order must stay identical to the Dart converter; the golden test below
//! pins one full payload.

use chrono::{Datelike, TimeZone, Timelike};

fn escape(value: &str) -> String {
    let mut out = String::new();
    for c in value.chars() {
        match c {
            '\\' => out.push_str(r"\\"),
            ';' => out.push_str(r"\;"),
            ',' => out.push_str(r"\,"),
            '\n' => out.push_str(r"\n"),
            _ => out.push(c),
        }
    }
    out
}

fn format_utc(epoch_ms: i64) -> String {
    let dt = match chrono::Utc.timestamp_millis_opt(epoch_ms).single() {
        Some(dt) => dt,
        None => return String::new(),
    };
    format!(
        "{:04}{:02}{:02}T{:02}{:02}{:02}Z",
        dt.year(),
        dt.month(),
        dt.day(),
        dt.hour(),
        dt.minute(),
        dt.second()
    )
}

fn weekday_to_ics(weekday: i64) -> &'static str {
    match weekday {
        1 => "MO",
        2 => "TU",
        3 => "WE",
        4 => "TH",
        5 => "FR",
        6 => "SA",
        7 => "SU",
        _ => "MO",
    }
}

fn freq_token(freq: i64) -> &'static str {
    match freq {
        0 => "DAILY",
        1 => "WEEKLY",
        2 => "MONTHLY",
        3 => "YEARLY",
        _ => "DAILY",
    }
}

fn event_status_token(status: &str) -> &'static str {
    match status {
        "tentative" => "TENTATIVE",
        "cancelled" => "CANCELLED",
        _ => "CONFIRMED",
    }
}

fn note_status_token(status: &str) -> &'static str {
    match status {
        "done" => "COMPLETED",
        "in_progress" => "IN-PROCESS",
        _ => "NEEDS-ACTION",
    }
}

fn item_lines(item: &serde_json::Value) -> Vec<String> {
    let get_str = |key: &str| item.get(key).and_then(|v| v.as_str()).unwrap_or("").to_string();
    let lines = vec![
        "BEGIN:VEVENT".to_string(),
        format!("SUMMARY:{}", escape(&get_str("name"))),
        format!("DESCRIPTION:{}", escape(&get_str("description"))),
    ];
    let mut out = lines;
    let location = get_str("location");
    if !location.is_empty() {
        out.push(format!("LOCATION:{}", escape(&location)));
    }
    if let Some(ms) = item.get("start_ms").and_then(|v| v.as_i64()) {
        out.push(format!("DTSTART:{}", format_utc(ms)));
    }
    if let Some(ms) = item.get("end_ms").and_then(|v| v.as_i64()) {
        out.push(format!("DTEND:{}", format_utc(ms)));
    }
    let repeating = item.get("repeating").and_then(|v| v.as_bool()).unwrap_or(false);
    if repeating {
        let mut parts = vec![format!(
            "FREQ={}",
            freq_token(item.get("freq").and_then(|v| v.as_i64()).unwrap_or(0))
        )];
        let interval = item.get("interval").and_then(|v| v.as_i64()).unwrap_or(1);
        if interval > 1 {
            parts.push(format!("INTERVAL={interval}"));
        }
        let count = item.get("count").and_then(|v| v.as_i64()).unwrap_or(0);
        if count > 0 {
            parts.push(format!("COUNT={count}"));
        }
        if let Some(ms) = item.get("until_ms").and_then(|v| v.as_i64()) {
            parts.push(format!("UNTIL={}", format_utc(ms)));
        }
        let freq = item.get("freq").and_then(|v| v.as_i64()).unwrap_or(0);
        if freq == 1 {
            let days: Vec<String> = item
                .get("weekdays")
                .and_then(|v| v.as_array())
                .map(|arr| {
                    arr.iter()
                        .filter_map(|d| d.as_i64())
                        .map(weekday_to_ics)
                        .map(|s| s.to_string())
                        .collect()
                })
                .unwrap_or_default();
            if !days.is_empty() {
                parts.push(format!("BYDAY={}", days.join(",")));
            }
        } else if freq == 2 {
            let days: Vec<String> = item
                .get("month_days")
                .and_then(|v| v.as_array())
                .map(|arr| {
                    arr.iter()
                        .filter_map(|d| d.as_i64())
                        .map(|d| d.to_string())
                        .collect()
                })
                .unwrap_or_default();
            if !days.is_empty() {
                parts.push(format!("BYMONTHDAY={}", days.join(",")));
            }
        }
        out.push(format!("RRULE:{}", parts.join(";")));
        let exceptions: Vec<i64> = item
            .get("exceptions")
            .and_then(|v| v.as_array())
            .map(|arr| arr.iter().filter_map(|d| d.as_i64()).collect())
            .unwrap_or_default();
        if !exceptions.is_empty() {
            out.push(format!(
                "EXDATE:{}",
                exceptions.iter().map(|s| format_utc(s * 1000)).collect::<Vec<_>>().join(",")
            ));
        }
    }
    out.push(format!(
        "STATUS:{}",
        event_status_token(&get_str("status"))
    ));
    out.push("END:VEVENT".to_string());
    out
}

fn note_lines(note: &serde_json::Value) -> Vec<String> {
    let get_str = |key: &str| note.get(key).and_then(|v| v.as_str()).unwrap_or("").to_string();
    let mut out = vec![
        "BEGIN:VTODO".to_string(),
        format!("SUMMARY:{}", escape(&get_str("name"))),
        format!("DESCRIPTION:{}", escape(&get_str("description"))),
    ];
    out.push(format!(
        "STATUS:{}",
        note_status_token(&get_str("status"))
    ));
    let priority = note.get("priority").and_then(|v| v.as_i64()).unwrap_or(0);
    if priority != 0 {
        out.push(format!("PRIORITY:{priority}"));
    }
    out.push("END:VTODO".to_string());
    out
}

/// Format the outgoing VCALENDAR payload. `payload` is the JSON document
/// Dart builds from the current `CachedData`; the return value is the body
/// with `\r\n` line endings, exactly like the Dart `.join('\r\n')`.
pub fn write_calendar(payload: &str) -> String {
    let doc: serde_json::Value = match serde_json::from_str(payload) {
        Ok(v) => v,
        Err(_) => return String::new(),
    };
    let mut lines: Vec<String> = vec![
        "BEGIN:VCALENDAR".to_string(),
        "VERSION:2.0".to_string(),
    ];
    if let Some(name) = doc.get("name").and_then(|v| v.as_str()) {
        lines.push(format!("NAME:{}", escape(name)));
        lines.push(format!("X-WR-CALNAME:{}", escape(name)));
    }
    if let Some(items) = doc.get("items").and_then(|v| v.as_array()) {
        for item in items {
            lines.extend(item_lines(item));
        }
    }
    if let Some(notes) = doc.get("notes").and_then(|v| v.as_array()) {
        for note in notes {
            lines.extend(note_lines(note));
        }
    }
    lines.push("END:VCALENDAR".to_string());
    lines.join("\r\n")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn golden_write_matches_dart_layout() {
        let payload = r#"{
          "name": "Work",
          "items": [
            {
              "name": "Team, meeting",
              "description": "Weekly sync",
              "location": "Room 1",
              "start_ms": 1798106400000,
              "end_ms": 1798110000000,
              "status": "confirmed",
              "repeating": true,
              "freq": 1,
              "interval": 2,
              "count": 0,
              "until_ms": null,
              "weekdays": [4],
              "month_days": [],
              "exceptions": [1798797600]
            }
          ],
          "notes": [
            {"name": "Write report", "description": "", "status": "in_progress", "priority": 3}
          ]
        }"#;
        let body = write_calendar(payload);
        let expected = [
            "BEGIN:VCALENDAR",
            "VERSION:2.0",
            "NAME:Work",
            "X-WR-CALNAME:Work",
            "BEGIN:VEVENT",
            r"SUMMARY:Team\, meeting",
            "DESCRIPTION:Weekly sync",
            "LOCATION:Room 1",
            "DTSTART:20261224T100000Z",
            "DTEND:20261224T110000Z",
            "RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=TH",
            "EXDATE:20270101T100000Z",
            "STATUS:CONFIRMED",
            "END:VEVENT",
            "BEGIN:VTODO",
            "SUMMARY:Write report",
            "DESCRIPTION:",
            "STATUS:IN-PROCESS",
            "PRIORITY:3",
            "END:VTODO",
            "END:VCALENDAR",
        ]
        .join("\r\n");
        assert_eq!(body, expected);
    }

    #[test]
    fn invalid_payload_yields_empty_body() {
        assert_eq!(write_calendar("not json"), "");
    }
}
