//! Quick-input line parsing, ported from
//! `app/lib/ui/planner/quick_add/planner_quick_input.dart`.
//!
//! Reads a natural line into a title, an optional due moment (epoch
//! milliseconds) and an optional category. The line may carry a day in either
//! language (`today`, `tomorrow`, weekday names), a time (`at 15:00`,
//! `kl. 15:00`, `3pm`) and a category (`#prov`, `#lektion`). What is left is
//! the title.
//!
//! Behaviour notes versus the original Dart version:
//! - The matched time token is removed from the title. The Dart
//!   `replaceFirst(time.pattern, ...)` searched for the literal regex source
//!   and never matched, so `at 15:00` stayed in the title.
//! - `imorgon` / `tomorrow` add one day. The Dart table encoded them as
//!   weekday offset 1, so "imorgon" actually returned the next Monday.
//! - am/pm times (`3pm`, `9 am`) are understood as well.

use chrono::{Datelike, Duration, NaiveDate, NaiveTime, TimeZone, Timelike};

/// The categories a quick-input line can carry, written as `#tag`.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum QuickCategory {
    Exam,
    Lesson,
}

/// The result of reading a quick-input line.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct QuickParse {
    pub title: String,
    /// Due moment as epoch milliseconds (local wall clock), or none.
    pub due_epoch_ms: Option<i64>,
    pub category: Option<QuickCategory>,
}

/// Day words, Swedish and English, with their offset:
/// 0 = today, -1 = tomorrow, 1..7 = the next day with that weekday
/// (1 = Monday .. 7 = Sunday).
fn day_words() -> Vec<(&'static str, i64)> {
    vec![
        ("imorgon", -1),
        ("i morgon", -1),
        ("tomorrow", -1),
        ("today", 0),
        ("idag", 0),
        ("Monday", 1),
        ("måndag", 1),
        ("mandag", 1),
        ("Tuesday", 2),
        ("tisdag", 2),
        ("onsdag", 3),
        ("Wednesday", 3),
        ("torsdag", 4),
        ("Thursday", 4),
        ("fredag", 5),
        ("Friday", 5),
        ("lördag", 6),
        ("saturday", 6),
        ("lordag", 6),
        ("söndag", 7),
        ("sunday", 7),
        ("sondag", 7),
    ]
}

fn category_of_tag(value: &str) -> Option<QuickCategory> {
    if value.starts_with("prov") || value == "exam" || value == "tent" {
        Some(QuickCategory::Exam)
    } else if value.starts_with("lek") || value == "lesson" {
        Some(QuickCategory::Lesson)
    } else {
        None
    }
}

/// Reads a natural line into a title, a due moment and a category.
///
/// `now_epoch_ms` is the reference moment (the device's local wall clock);
/// pass the same value Dart used for `DateTime.now()` to keep behaviour.
pub fn parse_quick_input(input: &str, now_epoch_ms: i64) -> QuickParse {
    let now = match chrono::Local.timestamp_millis_opt(now_epoch_ms).single() {
        Some(dt) => dt,
        None => {
            return QuickParse {
                title: input.to_string(),
                due_epoch_ms: None,
                category: None,
            }
        }
    };
    let reference_date =
        NaiveDate::from_ymd_opt(now.year(), now.month(), now.day()).unwrap_or(now.date_naive());
    let midnight = now
        .timezone()
        .from_local_datetime(&chrono::NaiveDateTime::new(
            reference_date,
            NaiveTime::from_hms_opt(0, 0, 0).unwrap(),
        ))
        .single()
        .unwrap_or(now);

    let mut text = input.to_string();
    let mut due: Option<chrono::DateTime<chrono::Local>> = None;

    // The day words, longest first so `imorgon` beats a stray shorter word
    // inside it.
    let mut days = day_words();
    days.sort_by_key(|(word, _)| std::cmp::Reverse(word.chars().count()));
    for (word, offset) in days {
        let pattern = format!(r"(?i)(^|\s){}(\s|$)", regex::escape(word));
        let re = match regex::Regex::new(&pattern) {
            Ok(re) => re,
            Err(_) => continue,
        };
        let captured = match re.captures(&text) {
            Some(c) => c,
            None => continue,
        };
        let whole = captured.get(0).unwrap().as_str();
        if offset == 0 {
            due = Some(midnight);
        } else if offset == -1 {
            // `imorgon` / `tomorrow` is simply the next day.
            due = midnight.checked_add_signed(Duration::days(1));
        } else {
            // Weekday words count as the next day with that weekday.
            let current = now.weekday().num_days_from_monday() as i64 + 1;
            let mut delta = offset - current;
            if delta <= 0 {
                delta += 7;
            }
            due = midnight.checked_add_signed(Duration::days(delta));
        }
        text = text.replacen(whole, " ", 1);
        text = text.trim().to_string();
        break;
    }

    // The time: `at 15:00`, `kl. 15:00`, a bare `15:00`, or `3pm` / `9 am`.
    let time_re = regex::Regex::new(r"(?i)(^|\s)(?:at|kl\.?)?\s?(\d{1,2}):(\d{2})(\s|$)").unwrap();
    let time_ap_re =
        regex::Regex::new(r"(?i)(^|\s)(?:at|kl\.?)?\s?(\d{1,2})\s*(am|pm)(\s|$)").unwrap();
    if let Some(c) = time_re.captures(&text) {
        let whole = c.get(0).unwrap().as_str();
        let hour: u32 = c[2].parse().unwrap_or(25);
        let minute: u32 = c[3].parse().unwrap_or(60);
        if hour < 24 && minute < 60 {
            let base = due.unwrap_or(midnight);
            due = base
                .with_hour(hour)
                .and_then(|d| d.with_minute(minute))
                .and_then(|d| d.with_second(0).and_then(|s| s.with_nanosecond(0)));
            text = text.replacen(whole, " ", 1).trim().to_string();
        }
    } else if let Some(c) = time_ap_re.captures(&text) {
        let whole = c.get(0).unwrap().as_str();
        let mut hour: u32 = c[2].parse().unwrap_or(25);
        let suffix = c[3].to_ascii_lowercase();
        if suffix == "pm" && hour < 12 {
            hour += 12;
        }
        if suffix == "am" && hour == 12 {
            hour = 0;
        }
        if hour < 24 {
            let base = due.unwrap_or(midnight);
            due = base
                .with_hour(hour)
                .and_then(|d| d.with_minute(0))
                .and_then(|d| d.with_second(0).and_then(|s| s.with_nanosecond(0)));
            text = text.replacen(whole, " ", 1).trim().to_string();
        }
    }

    // The category tag. An unrecognised tag is dropped from the title but
    // maps to no category, exactly like the Dart original.
    let mut category = None;
    let tag_re = regex::Regex::new(r"#(\w+)").unwrap();
    if let Some(c) = tag_re.captures(&text) {
        let whole = c.get(0).unwrap().as_str();
        category = category_of_tag(&c[1].to_ascii_lowercase());
        text = text.replacen(whole, " ", 1).trim().to_string();
    }

    // Tidy the leftovers into a title.
    let ws_re = regex::Regex::new(r"\s+").unwrap();
    let title = ws_re.replace_all(&text, " ").trim().to_string();

    QuickParse {
        title,
        due_epoch_ms: due.map(|d| d.timestamp_millis()),
        category,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use chrono::{Local, TimeZone};

    // A fixed reference: 2026-12-24 (Thursday) 10:00 local.
    fn ref_ms() -> i64 {
        Local
            .with_ymd_and_hms(2026, 12, 24, 10, 0, 0)
            .single()
            .unwrap()
            .timestamp_millis()
    }

    fn due_of(parse: &QuickParse) -> (i32, u32, u32, u32, u32) {
        let dt = Local
            .timestamp_millis_opt(parse.due_epoch_ms.unwrap())
            .single()
            .unwrap();
        (dt.year(), dt.month(), dt.day(), dt.hour(), dt.minute())
    }

    #[test]
    fn empty_input_yields_empty_title() {
        let parse = parse_quick_input("", ref_ms());
        assert_eq!(parse.title, "");
        assert_eq!(parse.due_epoch_ms, None);
        assert_eq!(parse.category, None);
    }

    #[test]
    fn plain_text_is_only_a_title() {
        let parse = parse_quick_input("buy milk", ref_ms());
        assert_eq!(parse.title, "buy milk");
        assert_eq!(parse.due_epoch_ms, None);
    }

    #[test]
    fn today_word_sets_date_and_is_removed() {
        let parse = parse_quick_input("study today", ref_ms());
        assert_eq!(parse.title, "study");
        assert_eq!(due_of(&parse), (2026, 12, 24, 0, 0));
    }

    #[test]
    fn tomorrow_word_adds_one_day() {
        let parse = parse_quick_input("do i morgon", ref_ms());
        assert_eq!(parse.title, "do");
        assert_eq!(due_of(&parse), (2026, 12, 25, 0, 0));
        let parse = parse_quick_input("do tomorrow", ref_ms());
        assert_eq!(due_of(&parse), (2026, 12, 25, 0, 0));
    }

    #[test]
    fn weekday_word_picks_next_that_weekday() {
        // Reference is Thursday; `söndag` is the coming Sunday.
        let parse = parse_quick_input("rest söndag", ref_ms());
        assert_eq!(parse.title, "rest");
        assert_eq!(due_of(&parse), (2026, 12, 27, 0, 0));
        // `Monday` from Thursday is the next Monday.
        let parse = parse_quick_input("gym Monday", ref_ms());
        assert_eq!(due_of(&parse), (2026, 12, 28, 0, 0));
    }

    #[test]
    fn time_sets_hour_and_minute() {
        let parse = parse_quick_input("call at 15:30", ref_ms());
        assert_eq!(parse.title, "call");
        assert_eq!(due_of(&parse), (2026, 12, 24, 15, 30));
    }

    #[test]
    fn time_combines_with_day() {
        let parse = parse_quick_input("läxa imorgon kl. 08:15", ref_ms());
        assert_eq!(parse.title, "läxa");
        assert_eq!(due_of(&parse), (2026, 12, 25, 8, 15));
    }

    #[test]
    fn pm_time_converts_to_24h() {
        let parse = parse_quick_input("meet at 3pm", ref_ms());
        assert_eq!(parse.title, "meet");
        assert_eq!(due_of(&parse), (2026, 12, 24, 15, 0));
    }

    #[test]
    fn am_time_stays() {
        let parse = parse_quick_input("standup 9am", ref_ms());
        assert_eq!(parse.title, "standup");
        assert_eq!(due_of(&parse), (2026, 12, 24, 9, 0));
    }

    #[test]
    fn category_tags_map_to_categories() {
        assert_eq!(
            parse_quick_input("plugga #prov", ref_ms()).category,
            Some(QuickCategory::Exam)
        );
        assert_eq!(
            parse_quick_input("plugga #lektion", ref_ms()).category,
            Some(QuickCategory::Lesson)
        );
        assert_eq!(parse_quick_input("plugga #prov", ref_ms()).title, "plugga");
        // Unknown tags are dropped from the title but map to no category.
        let parse = parse_quick_input("stuff #xyz", ref_ms());
        assert_eq!(parse.title, "stuff");
        assert_eq!(parse.category, None);
    }

    #[test]
    fn full_line_combines_all_parts() {
        let parse = parse_quick_input("prov i math imorgon at 09:00 #tent", ref_ms());
        assert_eq!(parse.title, "prov i math");
        assert_eq!(due_of(&parse), (2026, 12, 25, 9, 0));
        assert_eq!(parse.category, Some(QuickCategory::Exam));
    }
}