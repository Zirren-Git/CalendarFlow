//! iCal parsing, ported from `api/lib/converters/ical.dart` (read side).
//!
//! Pure string work: line unfolding, field extraction, RRULE parsing and
//! datetime decoding. The Dart layer maps the result onto the existing
//! `CalendarItem` / `Note` models, so stored data stays identical.
//!
//! NOTE (behavior drift watch): recurrence rules and timezone handling must
//! stay byte-identical to the Dart converter. The golden tests in `tests/`
//! pin the parsed shape; keep them in sync when changing anything here.

use chrono::{Local, NaiveDate, NaiveDateTime, TimeZone};

/// A parsed iCal moment: epoch milliseconds plus whether it was UTC (`Z`).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct IcalDateTime {
    pub epoch_ms: i64,
    pub is_utc: bool,
}

/// A parsed RRULE line. `freq`: 0 daily, 1 weekly, 2 monthly, 3 yearly.
/// `by_week_days` uses Dart weekday numbers (1 = Monday .. 7 = Sunday).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct IcalRrule {
    pub freq: u8,
    pub interval: i64,
    pub count: i64,
    pub until: Option<IcalDateTime>,
    pub by_week_days: Vec<u8>,
    pub by_month_days: Vec<u8>,
}

/// One VEVENT.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct IcalItem {
    pub name: String,
    pub description: String,
    pub location: String,
    pub start: Option<IcalDateTime>,
    pub end: Option<IcalDateTime>,
    /// `confirmed` | `tentative` | `cancelled`.
    pub status: String,
    pub rrule: Option<IcalRrule>,
    /// EXDATE moments as epoch seconds (like the Dart `secondsSinceEpoch`).
    pub exdates: Vec<i64>,
}

/// One VTODO.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct IcalNote {
    pub name: String,
    pub description: String,
    /// `todo` | `in_progress` | `done`.
    pub status: String,
    pub priority: i64,
}

/// A whole VCALENDAR payload.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct IcalDoc {
    pub name: Option<String>,
    pub items: Vec<IcalItem>,
    pub notes: Vec<IcalNote>,
}

/// Unfold continuation lines and trim, exactly like the Dart `read`.
fn unfold(lines: &[&str]) -> Vec<String> {
    let mut out: Vec<String> = Vec::new();
    for line in lines {
        if line.is_empty() {
            continue;
        }
        if line.starts_with(' ') || line.starts_with('\t') {
            if let Some(last) = out.last_mut() {
                last.push_str(&line[1..]);
            }
        } else {
            out.push(line.trim().to_string());
        }
    }
    out
}

/// Port of the Dart `_unescape`: `\\,` `\\;` `\\\\` `\\n`/`\\N`.
fn unescape(value: &str) -> String {
    let mut out = String::new();
    let mut chars = value.chars();
    while let Some(c) = chars.next() {
        if c == '\\' {
            match chars.next() {
                Some(',') => out.push(','),
                Some(';') => out.push(';'),
                Some('\\') => out.push('\\'),
                Some('n') | Some('N') => out.push('\n'),
                Some(other) => {
                    out.push('\\');
                    out.push(other);
                }
                None => out.push('\\'),
            }
        } else {
            out.push(c);
        }
    }
    out
}

/// Port of the Dart `_parseDateTime`.
fn parse_date_time(value: &str) -> Option<IcalDateTime> {
    if value.len() == 8 {
        let y: i32 = value[0..4].parse().ok()?;
        let m: u32 = value[4..6].parse().ok()?;
        let d: u32 = value[6..8].parse().ok()?;
        let naive = NaiveDate::from_ymd_opt(y, m, d)?.and_hms_opt(0, 0, 0)?;
        let local = Local.from_local_datetime(&naive).single()?;
        return Some(IcalDateTime { epoch_ms: local.timestamp_millis(), is_utc: false });
    }
    if value.len() >= 15 && value.as_bytes()[8] == b'T' {
        let iso = format!(
            "{}-{}-{}T{}:{}:{}",
            &value[0..4],
            &value[4..6],
            &value[6..8],
            &value[9..11],
            &value[11..13],
            &value[13..15]
        );
        if value.ends_with('Z') {
            let dt = chrono::DateTime::parse_from_rfc3339(&format!("{iso}Z")).ok()?;
            return Some(IcalDateTime { epoch_ms: dt.timestamp_millis(), is_utc: true });
        }
        let naive = NaiveDateTime::parse_from_str(&iso, "%Y-%m-%dT%H:%M:%S").ok()?;
        let local = Local.from_local_datetime(&naive).single()?;
        return Some(IcalDateTime { epoch_ms: local.timestamp_millis(), is_utc: false });
    }
    if let Ok(dt) = chrono::DateTime::parse_from_rfc3339(value) {
        return Some(IcalDateTime { epoch_ms: dt.timestamp_millis(), is_utc: true });
    }
    if let Ok(naive) = NaiveDateTime::parse_from_str(value, "%Y-%m-%dT%H:%M:%S") {
        let local = Local.from_local_datetime(&naive).single()?;
        return Some(IcalDateTime { epoch_ms: local.timestamp_millis(), is_utc: false });
    }
    None
}

fn weekday_from_ics(day: &str) -> Option<u8> {
    Some(match day {
        "MO" => 1,
        "TU" => 2,
        "WE" => 3,
        "TH" => 4,
        "FR" => 5,
        "SA" => 6,
        "SU" => 7,
        _ => return None,
    })
}

fn parse_rrule(value: &str) -> IcalRrule {
    let mut rule = IcalRrule {
        freq: 0,
        interval: 1,
        count: 0,
        until: None,
        by_week_days: Vec::new(),
        by_month_days: Vec::new(),
    };
    for part in value.split(';') {
        let mut kv = part.split('=');
        let k = kv.next().unwrap_or("").to_uppercase();
        let v = kv.next().unwrap_or("");
        match k.as_str() {
            "FREQ" => {
                rule.freq = match v.to_uppercase().as_str() {
                    "DAILY" => 0,
                    "WEEKLY" => 1,
                    "MONTHLY" => 2,
                    "YEARLY" => 3,
                    _ => rule.freq,
                };
            }
            "INTERVAL" => rule.interval = v.parse().unwrap_or(1),
            "COUNT" => rule.count = v.parse().unwrap_or(0),
            "UNTIL" => rule.until = parse_date_time(v),
            "BYDAY" => {
                for token in v.split(',') {
                    let token = token.trim().to_uppercase();
                    if token.len() < 2 {
                        continue;
                    }
                    if let Some(day) = weekday_from_ics(&token[token.len() - 2..]) {
                        rule.by_week_days.push(day);
                    }
                }
            }
            "BYMONTHDAY" => {
                for token in v.split(',') {
                    if let Ok(day) = token.trim().parse::<i64>() {
                        if (1..=31).contains(&day) {
                            rule.by_month_days.push(day as u8);
                        }
                    }
                }
            }
            _ => {}
        }
    }
    rule
}

/// Parse a VCALENDAR payload into structured data.
pub fn parse_ical(text: &str) -> IcalDoc {
    // Real iCal files use CRLF line endings; normalise before splitting so no
    // value keeps a stray carriage return.
    let lines = unfold(&text.replace("\r\n", "\n").split('\n').collect::<Vec<_>>());
    let mut doc = IcalDoc { name: None, items: Vec::new(), notes: Vec::new() };

    let mut item: Option<IcalItem> = None;
    let mut note: Option<IcalNote> = None;

    for line in &lines {
        let mut parts = line.split(':');
        let key_part = parts.next().unwrap_or("");
        let value = unescape(&parts.collect::<Vec<_>>().join(":"));
        if parts_len(line) < 2 {
            continue;
        }
        let key = key_part.split(';').next().unwrap_or("").to_uppercase().trim().to_string();

        match key.as_str() {
            "BEGIN" if value == "VEVENT" => {
                item = Some(IcalItem {
                    name: String::new(),
                    description: String::new(),
                    location: String::new(),
                    start: None,
                    end: None,
                    status: "confirmed".into(),
                    rrule: None,
                    exdates: Vec::new(),
                });
            }
            "BEGIN" if value == "VTODO" => {
                note = Some(IcalNote {
                    name: String::new(),
                    description: String::new(),
                    status: "todo".into(),
                    priority: 0,
                });
            }
            "END" if value == "VEVENT" => {
                if let Some(it) = item.take() {
                    doc.items.push(it);
                }
            }
            "END" if value == "VTODO" => {
                if let Some(n) = note.take() {
                    doc.notes.push(n);
                }
            }
            _ => {
                if let Some(it) = item.as_mut() {
                    match key.as_str() {
                        "SUMMARY" => it.name = value,
                        "DESCRIPTION" => it.description = value,
                        "LOCATION" => it.location = value,
                        "DTSTART" => it.start = parse_date_time(&value),
                        "DTEND" => it.end = parse_date_time(&value),
                        "STATUS" => {
                            it.status = match value.to_uppercase().as_str() {
                                "TENTATIVE" => "tentative".into(),
                                "CANCELLED" => "cancelled".into(),
                                _ => "confirmed".into(),
                            };
                        }
                        "RRULE" => it.rrule = Some(parse_rrule(&value)),
                        "EXDATE" => {
                            for entry in value.split(',') {
                                if let Some(dt) = parse_date_time(entry.trim()) {
                                    it.exdates.push(dt.epoch_ms.div_euclid(1000));
                                }
                            }
                        }
                        _ => {}
                    }
                } else if let Some(n) = note.as_mut() {
                    match key.as_str() {
                        "SUMMARY" => n.name = value,
                        "DESCRIPTION" => n.description = value,
                        "STATUS" => {
                            n.status = match value.to_uppercase().as_str() {
                                "COMPLETED" => "done".into(),
                                "IN-PROCESS" => "in_progress".into(),
                                _ => "todo".into(),
                            };
                        }
                        "PRIORITY" => n.priority = value.parse().unwrap_or(0),
                        _ => {}
                    }
                } else if key == "NAME" || key == "X-WR-CALNAME" {
                    doc.name = Some(value);
                }
            }
        }
    }
    doc
}

/// Number of `:`-separated parts, mirroring the Dart `parts.length < 2`.
fn parts_len(line: &str) -> usize {
    line.split(':').count()
}