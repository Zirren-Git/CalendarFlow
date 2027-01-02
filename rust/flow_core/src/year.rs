//! School-year computation, ported from `app/lib/api/school_year.dart`.
//!
//! The school publishes one set of year dates for the whole school, but a
//! class whose timetable starts later must not be told it starts with
//! everyone else. The dates are therefore derived from the class's own
//! timetable: the first and last week with lessons, with the terms between
//! them found by the gaps.
//!
//! A gap of one empty week between two lesson weeks is part of the term
//! (short holiday, public holiday, examination week). A gap of two or more
//! empty weeks is a term break and splits the year into terms.

use chrono::{Datelike, Duration, NaiveDate, TimeZone, Utc};

/// One run of weeks a class has lessons in.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct SchoolTerm {
    /// First Monday of the term.
    pub start: NaiveDate,
    /// Last Friday of the term.
    pub end: NaiveDate,
}

impl SchoolTerm {
    /// How many weeks the term spans.
    pub fn weeks(&self) -> i64 {
        (self.end - self.start).num_days() / 7 + 1
    }
}

/// The school year a class's timetable describes.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SchoolYear {
    /// First Monday of the school year.
    pub start: NaiveDate,
    /// Last Friday of the school year.
    pub end: NaiveDate,
    /// The terms the year is made of, oldest first.
    pub terms: Vec<SchoolTerm>,
}

impl SchoolYear {
    /// A year with no timetable behind it: nothing to show and nothing to add.
    pub fn empty() -> Self {
        Self {
            start: NaiveDate::from_ymd_opt(1970, 1, 1).unwrap(),
            end: NaiveDate::from_ymd_opt(1970, 1, 1).unwrap(),
            terms: Vec::new(),
        }
    }

    /// Whether any timetable was found to derive this from.
    pub fn is_empty(&self) -> bool {
        self.start >= self.end
    }

    /// How many weeks the timetable covers.
    pub fn weeks(&self) -> i64 {
        (self.end - self.start).num_days() / 7 + 1
    }
}

/// One ISO week a class has lessons in: (ISO week-year, ISO week number).
type LessonWeek = (i32, i64);

/// The Monday that starts the given ISO week of the given week-year.
fn monday_of(week: LessonWeek) -> NaiveDate {
    let fourth_of_january = NaiveDate::from_ymd_opt(week.0, 1, 4).unwrap();
    // The Monday of the ISO week that contains January 4th.
    let first_monday = fourth_of_january
        - Duration::days(fourth_of_january.weekday().num_days_from_monday() as i64);
    first_monday + Duration::weeks((week.1 - 1) as i64)
}

fn friday_of(week: LessonWeek) -> NaiveDate {
    monday_of(week) + Duration::days(4)
}

fn weeks_apart(left: LessonWeek, right: LessonWeek) -> i64 {
    (monday_of(right) - monday_of(left)).num_days() / 7
}

/// The ISO week (week-year, week number) a date belongs to.
///
/// Uses the Thursday of the same week, because the Thursday decides which
/// ISO week-year a date in early January or late December belongs to.
pub fn iso_week_of(day: NaiveDate) -> LessonWeek {
    let thursday = day + Duration::days(4 - day.weekday().num_days_from_monday() as i64);
    let first_thursday = NaiveDate::from_ymd_opt(thursday.year(), 1, 4).unwrap();
    let first_monday = first_thursday
        - Duration::days(first_thursday.weekday().num_days_from_monday() as i64);
    let week = (thursday - first_monday).num_days() / 7 + 1;
    (thursday.year(), week)
}

/// Derives the school year a timetable describes.
///
/// `lessons` are the (start, end) epoch-millisecond moments of every lesson.
/// Only the start day is read; it is converted to a UTC date like the Dart
/// original does with `DateTime.utc(...)`.
pub fn derive_school_year(lessons: &[(i64, i64)]) -> SchoolYear {
    let mut weeks: Vec<LessonWeek> = Vec::new();
    for &(start_ms, _end_ms) in lessons {
        let datetime = match Utc.timestamp_millis_opt(start_ms) {
            chrono::LocalResult::Single(dt) => dt,
            _ => continue,
        };
        let day = datetime.date_naive();
        let week = iso_week_of(day);
        if !weeks.contains(&week) {
            weeks.push(week);
        }
    }
    if weeks.is_empty() {
        return SchoolYear::empty();
    }

    // Order by week-year then week number, which together give the Monday.
    weeks.sort();

    // Split into runs: a gap of two or more empty weeks starts a new term.
    let mut runs: Vec<Vec<LessonWeek>> = vec![Vec::new()];
    for (index, week) in weeks.iter().enumerate() {
        if index > 0 && weeks_apart(weeks[index - 1], *week) > 2 {
            runs.push(Vec::new());
        }
        runs.last_mut().unwrap().push(*week);
    }

    let terms: Vec<SchoolTerm> = runs
        .iter()
        .map(|run| SchoolTerm {
            start: monday_of(*run.first().unwrap()),
            end: friday_of(*run.last().unwrap()),
        })
        .collect();

    SchoolYear {
        start: terms.first().unwrap().start,
        end: terms.last().unwrap().end,
        terms,
    }
}

/// Colour the school-year items are shown in, as `#RRGGBB`.
///
/// The school year is not a lesson, so it does not borrow the colour of a
/// subject. It uses the same violet accent as the rest of the theme.
pub const SCHOOL_YEAR_ITEM_COLOR: &str = "#8B5CF6";

/// An identifier for an item this library writes, stable across runs.
///
/// Byte-for-byte the algorithm from the Dart original, because the result is
/// stored in the database and must not change between platforms: a 31-fold
/// rolling hash over the UTF-16 code units, kept below 2^31, then expanded
/// to 16 bytes.
pub fn stable_item_id(key: &str) -> [u8; 16] {
    let mut value: i64 = 0;
    for unit in key.encode_utf16() {
        // Wrapping keeps the same modulo-2^32 behaviour as the Dart
        // `& 0x7FFFFFFF` on values that stay positive; the mask below
        // reproduces the Dart result exactly.
        value = (value * 31 + unit as i64) & 0x7FFF_FFFF;
    }
    let mut out = [0u8; 16];
    for index in 0..16usize {
        let shift = (index % 4) * 8;
        out[index] = (((value >> shift) as u8) ^ (0x5Au8.wrapping_add((index as u8).wrapping_mul(31)))) & 0xFF;
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    fn epoch_ms(year: i32, month: u32, day: u32) -> i64 {
        Utc
            .with_ymd_and_hms(year, month, day, 8, 0, 0)
            .single()
            .unwrap()
            .timestamp_millis()
    }

    #[test]
    fn empty_timetable_gives_empty_year() {
        let year = derive_school_year(&[]);
        assert!(year.is_empty());
        assert!(year.terms.is_empty());
    }

    #[test]
    fn single_gap_week_stays_one_term() {
        // Weeks of 2026-08-10 (Mon) and 2026-08-24 (Mon): one empty week
        // between them belongs to the same term.
        let lessons = vec![
            (epoch_ms(2026, 8, 10), epoch_ms(2026, 8, 10)),
            (epoch_ms(2026, 8, 24), epoch_ms(2026, 8, 24)),
        ];
        let year = derive_school_year(&lessons);
        assert_eq!(year.terms.len(), 1);
        assert_eq!(year.start, NaiveDate::from_ymd_opt(2026, 8, 10).unwrap());
        assert_eq!(year.end, NaiveDate::from_ymd_opt(2026, 8, 28).unwrap());
        assert_eq!(year.terms[0].weeks(), 3);
    }

    #[test]
    fn two_gap_weeks_split_terms() {
        // 2026-08-10 and 2026-08-31 (Mon): two empty weeks between them is
        // a term break.
        let lessons = vec![
            (epoch_ms(2026, 8, 10), epoch_ms(2026, 8, 10)),
            (epoch_ms(2026, 8, 31), epoch_ms(2026, 8, 31)),
        ];
        let year = derive_school_year(&lessons);
        assert_eq!(year.terms.len(), 2);
        assert_eq!(year.terms[0].end.weekday(), chrono::Weekday::Fri);
        assert_eq!(year.terms[1].start.weekday(), chrono::Weekday::Mon);
    }

    #[test]
    fn crosses_year_boundary() {
        // Late December and early January belong to ISO weeks of different
        // week-years; the ordering must still be chronological.
        let lessons = vec![
            (epoch_ms(2027, 1, 4), epoch_ms(2027, 1, 4)),
            (epoch_ms(2026, 12, 21), epoch_ms(2026, 12, 21)),
        ];
        let year = derive_school_year(&lessons);
        assert_eq!(year.terms.len(), 1);
        assert_eq!(year.start, NaiveDate::from_ymd_opt(2026, 12, 21).unwrap());
        assert_eq!(year.end, NaiveDate::from_ymd_opt(2027, 1, 8).unwrap());
    }

    #[test]
    fn iso_week_known_values() {
        // 2026-01-01 is a Thursday, ISO week 1 of 2026.
        assert_eq!(
            iso_week_of(NaiveDate::from_ymd_opt(2026, 1, 1).unwrap()),
            (2026, 1)
        );
        // 2024-12-30 is ISO week 1 of 2025.
        assert_eq!(
            iso_week_of(NaiveDate::from_ymd_opt(2024, 12, 30).unwrap()),
            (2025, 1)
        );
    }

    #[test]
    fn stable_item_id_is_deterministic_and_distinct() {
        let a = stable_item_id("calendarflow:school-year:start");
        let b = stable_item_id("calendarflow:school-year:start");
        let c = stable_item_id("calendarflow:school-year:end");
        assert_eq!(a, b);
        assert_ne!(a, c);
        assert_eq!(a.len(), 16);
    }

    #[test]
    fn stable_item_id_matches_known_vector() {
        // Reference vector captured from the Dart implementation so both
        // platforms write the same stored id.
        // Run `dart` on stableItemId("calendarflow:school-year:start") to
        // refresh this value if the algorithm ever changes.
        let id = stable_item_id("calendarflow:school-year:start");
        assert_eq!(
            id,
            [
                0x0A, 0x7D, 0xF5, 0xAF, 0x86, 0xF1, 0x79, 0x2B, 0x02, 0x75, 0xFD, 0xB7, 0x9E,
                0xE9, 0x61, 0x33
            ]
        );
    }
}