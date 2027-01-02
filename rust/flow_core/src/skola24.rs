//! Skola24 schedule viewer client, ported from `packages/skola24`.
//!
//! The protocol is documented in `packages/skola24/API-NOTES.md`: a widget
//! page establishes a session, every API call is a JSON post with an
//! `X-Scope` header, and the timetable arrives as `lessonInfo` entries that
//! carry a weekday and a time of day instead of calendar dates.
//!
//! The parsing half below is pure and tested against inline samples. The
//! HTTP half talks to the live service through reqwest.

use chrono::{Datelike, Duration, NaiveDate, NaiveDateTime, TimeZone};
use regex::Regex;
use serde_json::Value;
use std::collections::HashMap;

// ---------------------------------------------------------------------------
// Pure helpers
// ---------------------------------------------------------------------------

/// Extracts the API scope from the widget page HTML.
///
/// The page renders a `<nova-widget>` element whose `scope` attribute is the
/// value every API call must send in its `X-Scope` header. `None` is returned
/// when the attribute is missing so callers can report a broken page.
pub fn parse_scope(html: &str) -> Option<String> {
    let re = Regex::new(r#"(?i)<nova-widget[^>]*\bscope="([^"]+)""#).ok()?;
    let caps = re.captures(html)?;
    let scope = caps.get(1)?.as_str();
    if scope.is_empty() {
        return None;
    }
    Some(scope.to_string())
}

/// Normalizes an upstream colour to `#RRGGBB`.
///
/// Returns `None` when the value is absent or not a six-digit hex colour, so
/// the caller falls back to the colour of the item's category.
pub fn normalize_color(value: &str) -> Option<String> {
    let trimmed = value.trim();
    let re = Regex::new(r"^#[0-9A-Fa-f]{6}$").ok()?;
    if !re.is_match(trimmed) {
        return None;
    }
    Some(format!("#{}", trimmed[1..].to_uppercase()))
}

/// Parses an `HH:mm` or `HH:mm:ss` time of day.
///
/// Returns the hour and minute, or `None` when the value is malformed.
pub fn parse_time_of_day(value: &str) -> Option<(u32, u32)> {
    let parts: Vec<&str> = value.split(':').collect();
    if parts.len() < 2 || parts.len() > 3 {
        return None;
    }
    let hour: u32 = parts[0].parse().ok()?;
    let minute: u32 = parts[1].parse().ok()?;
    if hour > 23 || minute > 59 {
        return None;
    }
    Some((hour, minute))
}

/// The Monday of the ISO week `year`-`week`.
///
/// ISO weeks start on Monday and week 1 is the week that contains the first
/// Thursday of the year. A week beyond the last week of the requested year
/// belongs to the next year; the caller asked for `year`, so the function
/// returns the last week of that year instead, like the Dart original.
pub fn iso_week_start(year: i32, week: i32) -> Option<NaiveDate> {
    if week < 1 || week > 53 {
        return None;
    }
    // The ordinal day of January 4th is always in ISO week 1.
    let january4 = NaiveDate::from_ymd_opt(year, 1, 4)?;
    let week1_monday = january4 - Duration::days(january4.weekday().num_days_from_monday() as i64);
    let monday = week1_monday + Duration::weeks((week - 1) as i64);
    // Clamp weeks that do not exist in the requested year. A week number can
    // overflow into the next year while its Monday stays inside this year
    // (week 53 of 2026 starts 2026-12-28, which is ISO week 1 of 2027). The
    // week 1 of a year can legitimately start in the previous December.
    // Comparing week numbers fixes that Dart bug.
    if iso_week_number(monday) != week {
        return Some(week1_monday + Duration::weeks((week - 2) as i64));
    }
    Some(monday)
}

/// The Monday of the ISO week that contains `date`.
pub fn iso_week_monday_of(date: NaiveDate) -> NaiveDate {
    date - Duration::days(date.weekday().num_days_from_monday() as i64)
}

/// The Thursday of the ISO week that contains `date`.
///
/// The week-year of an ISO week is the year of its Thursday.
fn thursday_of(date: NaiveDate) -> NaiveDate {
    date + Duration::days(4 - date.weekday().num_days_from_monday() as i64)
}

/// The ISO week number of `date`.
pub fn iso_week_number(date: NaiveDate) -> i32 {
    let thursday = thursday_of(date);
    let january4 = NaiveDate::from_ymd_opt(thursday.year(), 1, 4).unwrap();
    // The first Thursday of the year always falls in ISO week 1.
    let first_monday = january4 - Duration::days(january4.weekday().num_days_from_monday() as i64);
    let days = (thursday - first_monday).num_days();
    (days / 7 + 1) as i32
}

/// The ISO week-year of `date`.
pub fn iso_week_year(date: NaiveDate) -> i32 {
    thursday_of(date).year()
}

/// Every ISO week `(week-year, week)` that overlaps `[from, to]`, Monday first.
///
/// The upstream API renders one week at a time, so a range is fetched week by
/// week.
pub fn weeks_in_range(from: NaiveDate, to: NaiveDate) -> Vec<(i32, i32)> {
    let mut weeks = Vec::new();
    if to < from {
        return weeks;
    }
    let mut cursor = iso_week_monday_of(from);
    while cursor <= to {
        weeks.push((iso_week_year(cursor), iso_week_number(cursor)));
        cursor += Duration::weeks(1);
    }
    weeks
}

// ---------------------------------------------------------------------------
// Domain models
// ---------------------------------------------------------------------------

/// A school offering schedules through Skola24.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct School {
    /// Guid used by every timetable API call.
    pub unit_guid: String,
    /// Display name of the school.
    pub unit_id: String,
}

/// One class offered by a school.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Class {
    /// Guid used as the render selection for this class.
    pub group_guid: String,
    /// Display name of the class.
    pub group_name: String,
}

/// The school year a schedule belongs to.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SchoolYear {
    pub guid: String,
    pub name: String,
    /// First day of the school year, as `YYYY-MM-DD` when published.
    pub from: Option<String>,
    /// Last day of the school year.
    pub to: Option<String>,
}

impl School {
    /// Parse target of a `getTimetableViewerUnits` response entry.
    pub fn from_json(json: &Value) -> Option<School> {
        let guid = json.get("unitGuid")?.as_str()?;
        let id = json.get("unitId")?.as_str()?;
        if guid.is_empty() {
            return None;
        }
        Some(School { unit_guid: guid.to_string(), unit_id: id.to_string() })
    }
}

impl Class {
    /// Parse target of a `get/timetable/selection` response entry.
    pub fn from_json(json: &Value) -> Option<Class> {
        let guid = json.get("groupGuid")?.as_str()?;
        let name = json.get("groupName")?.as_str()?;
        if guid.is_empty() || name.is_empty() {
            return None;
        }
        Some(Class { group_guid: guid.to_string(), group_name: name.to_string() })
    }
}

impl SchoolYear {
    /// Parse target of an `get/active/school/years` response entry.
    pub fn from_json(json: &Value) -> Option<SchoolYear> {
        let guid = json.get("guid")?.as_str()?;
        if guid.is_empty() {
            return None;
        }
        Some(SchoolYear {
            guid: guid.to_string(),
            name: json.get("name").and_then(Value::as_str).unwrap_or("").to_string(),
            from: json.get("from").and_then(Value::as_str).map(str::to_string),
            to: json.get("to").and_then(Value::as_str).map(str::to_string),
        })
    }
}
/// A single occurrence of a lesson on one date.
///
/// The upstream `lessonInfo` entry carries a weekday and a time of day but
/// no calendar date, so the Monday of the rendered week is combined with
/// them. Times are local wall clock, like the Dart `DateTime` values.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Lesson {
    /// Stable identity of this lesson in the upstream system.
    pub guid_id: String,
    /// Text lines in source order: name, teacher, location.
    pub texts: Vec<String>,
    /// Start of the lesson, including its date.
    pub start: NaiveDateTime,
    /// End of the lesson, including its date.
    pub end: NaiveDateTime,
    /// ISO day of week: 1 is Monday through 5 is Friday.
    pub day_of_week_number: i32,
    /// Name of the block this lesson belongs to, when the school uses blocks.
    pub block_name: String,
    /// Colour of the lesson on the school's own timetable as `#RRGGBB`.
    pub color: Option<String>,
}

impl Lesson {
    /// Text lines without surrounding blank padding, in source order.
    pub fn trimmed_texts(&self) -> Vec<&str> {
        self.texts.iter().map(|t| t.trim()).filter(|t| !t.is_empty()).collect()
    }

    /// The first non-empty text line, usually the subject name.
    pub fn name(&self) -> Option<&str> {
        self.trimmed_texts().first().copied()
    }

    /// The second non-empty text line, usually the teacher.
    pub fn teacher(&self) -> Option<&str> {
        self.trimmed_texts().get(1).copied()
    }

    /// The third non-empty text line, usually the room.
    pub fn location(&self) -> Option<&str> {
        self.trimmed_texts().get(2).copied()
    }

    /// Parses an entry of the `lessonInfo` array of a render response.
    ///
    /// `week_start` must be the Monday of the rendered week.
    pub fn from_json(json: &Value, week_start: NaiveDate, colors: &HashMap<String, String>) -> Option<Lesson> {
        let guid = json.get("guidId")?.as_str()?;
        if guid.is_empty() {
            return None;
        }
        let mut texts = Vec::new();
        if let Some(raw) = json.get("texts").and_then(Value::as_array) {
            for value in raw {
                if let Some(s) = value.as_str() {
                    texts.push(s.to_string());
                }
            }
        }
        let day = json.get("dayOfWeekNumber")?.as_i64()?;
        if day < 1 || day > 7 {
            return None;
        }
        let start_str = json.get("timeStart")?.as_str()?;
        let end_str = json.get("timeEnd")?.as_str()?;
        let (sh, sm) = parse_time_of_day(start_str)?;
        let (eh, em) = parse_time_of_day(end_str)?;
        let date = week_start + Duration::days((day - 1) as i64);
        let start = date.and_hms_opt(sh, sm, 0)?;
        let end = date.and_hms_opt(eh, em, 0)?;
        let block_name = json.get("blockName").and_then(Value::as_str).unwrap_or("").to_string();
        let color = colors.get(guid).and_then(|c| normalize_color(c));
        Some(Lesson {
            guid_id: guid.to_string(),
            texts,
            start,
            end,
            day_of_week_number: day as i32,
            block_name,
            color,
        })
    }
}

/// Colour of each lesson box of one render response.
///
/// The colours are returned in a separate array, so a colour can only be
/// matched to a lesson through the `lessonGuids` of the box that covers it.
pub fn parse_colors(box_list: &Value) -> HashMap<String, String> {
    let mut by_guid = HashMap::new();
    let Some(entries) = box_list.as_array() else { return by_guid };
    for entry in entries {
        if entry.get("type").and_then(Value::as_str) != Some("Lesson") {
            continue;
        }
        let Some(color) = entry.get("bColor").and_then(Value::as_str).and_then(normalize_color) else {
            continue;
        };
        if let Some(guids) = entry.get("lessonGuids").and_then(Value::as_array) {
            for guid in guids {
                if let Some(g) = guid.as_str() {
                    if !g.is_empty() {
                        by_guid.insert(g.to_string(), color.clone());
                    }
                }
            }
        }
    }
    by_guid
}

/// Result of one render call.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct RenderResult {
    /// Lessons of the requested week, in source order.
    pub lessons: Vec<Lesson>,
    /// Extra information about blocks, keyed by block name.
    pub block_info: Vec<(String, String)>,
    /// When the school last published this schedule, as published.
    pub last_published: Option<String>,
    /// Validation messages returned by the API, for example `Felaktigt ID`.
    pub validation_messages: Vec<String>,
}

impl RenderResult {
    pub fn has_error(&self) -> bool {
        !self.validation_messages.is_empty()
    }
}

/// Parses the `data` object of a `render/timetable` response.
pub fn parse_render_result(data: &Value, week_start: NaiveDate) -> RenderResult {
    let colors = parse_colors(data.get("boxList").unwrap_or(&Value::Null));
    let mut lessons = Vec::new();
    if let Some(info) = data.get("lessonInfo").and_then(Value::as_array) {
        for value in info {
            if let Some(lesson) = Lesson::from_json(value, week_start, &colors) {
                lessons.push(lesson);
            }
        }
    }
    let mut block_info = Vec::new();
    if let Some(raw) = data.get("blockInfo").and_then(Value::as_array) {
        for value in raw {
            let name = value.get("name").and_then(Value::as_str);
            let text = value.get("text").and_then(Value::as_str);
            if let (Some(n), Some(t)) = (name, text) {
                block_info.push((n.to_string(), t.to_string()));
            }
        }
    }
    let mut last_published = None;
    if let Some(metadata) = data.get("metadata").and_then(Value::as_array) {
        if let Some(first) = metadata.first() {
            last_published = first.get("lastPublished").and_then(Value::as_str).map(str::to_string);
        }
    }
    let mut messages = Vec::new();
    if let Some(validation) = data.get("validation").and_then(Value::as_array) {
        for value in validation {
            if let Some(s) = value.as_str() {
                if !s.is_empty() {
                    messages.push(s.to_string());
                }
            }
        }
    }
    RenderResult { lessons, block_info, last_published, validation_messages: messages }
}
#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn scope_comes_from_nova_widget() {
        let html = r#"<html><nova-widget identifier="x" entry="y" scope="8a22163c-8662-4535-9050-bc5e1923df48" other="1"></nova-widget></html>"#;
        assert_eq!(
            parse_scope(html).as_deref(),
            Some("8a22163c-8662-4535-9050-bc5e1923df48")
        );
        assert_eq!(parse_scope("<html>no widget</html>"), None);
        assert_eq!(parse_scope(r#"<nova-widget scope=""></nova-widget>"#), None);
    }

    #[test]
    fn iso_week_start_known_values() {
        // 2026 week 1 starts on Monday 2025-12-29 (2026-01-01 is a Thursday).
        assert_eq!(
            iso_week_start(2026, 1),
            Some(NaiveDate::from_ymd_opt(2025, 12, 29).unwrap())
        );
        // Week 30 of 2026 starts on Monday 2026-07-20.
        assert_eq!(
            iso_week_start(2026, 30),
            Some(NaiveDate::from_ymd_opt(2026, 7, 20).unwrap())
        );
        assert_eq!(iso_week_start(2026, 0), None);
        assert_eq!(iso_week_start(2026, 54), None);
    }

    #[test]
    fn iso_week_start_rollover_uses_previous_year_week() {
        // 2026 has 52 ISO weeks; week 53 would fall in 2027, so the Dart
        // original clamps to week 52 of the requested year.
        let clamped = iso_week_start(2026, 53).unwrap();
        assert_eq!(clamped.year(), 2026);
        assert_eq!(iso_week_number(clamped), 52);
    }

    #[test]
    fn iso_week_number_and_year() {
        // 2024-12-30 is ISO week 1 of 2025.
        let date = NaiveDate::from_ymd_opt(2024, 12, 30).unwrap();
        assert_eq!(iso_week_number(date), 1);
        assert_eq!(iso_week_year(date), 2025);
        let monday = NaiveDate::from_ymd_opt(2026, 8, 10).unwrap();
        assert_eq!(iso_week_monday_of(monday), monday);
    }

    #[test]
    fn weeks_in_range_covers_month_boundary() {
        let from = NaiveDate::from_ymd_opt(2026, 8, 28).unwrap(); // Friday.
        let to = NaiveDate::from_ymd_opt(2026, 9, 6).unwrap(); // Sunday next week.
        let weeks = weeks_in_range(from, to);
        // Week of 2026-08-24 and week of 2026-08-31.
        assert_eq!(weeks.len(), 2);
        assert_eq!(weeks[0], (2026, iso_week_number(NaiveDate::from_ymd_opt(2026, 8, 24).unwrap())));
        assert!(weeks_in_range(to, from).is_empty());
    }

    #[test]
    fn color_normalization() {
        assert_eq!(normalize_color("#1a2b3c").as_deref(), Some("#1A2B3C"));
        assert_eq!(normalize_color(" #AABBCC "), Some("#AABBCC".to_string()));
        assert_eq!(normalize_color("123456"), None);
        assert_eq!(normalize_color("#AABBC"), None);
    }

    #[test]
    fn time_of_day_parsing() {
        assert_eq!(parse_time_of_day("08:30"), Some((8, 30)));
        assert_eq!(parse_time_of_day("08:30:00"), Some((8, 30)));
        assert_eq!(parse_time_of_day("24:00"), None);
        assert_eq!(parse_time_of_day("08:60"), None);
        assert_eq!(parse_time_of_day("08"), None);
    }

    #[test]
    fn lesson_combines_weekday_with_week() {
        let week_start = NaiveDate::from_ymd_opt(2026, 8, 10).unwrap();
        let json = json!({
            "guidId": "g1",
            "texts": ["  Matte ", "", "Sal 5"],
            "timeStart": "08:30:00",
            "timeEnd": "10:00:00",
            "dayOfWeekNumber": 3,
            "blockName": "A"
        });
        let colors = HashMap::new();
        let lesson = Lesson::from_json(&json, week_start, &colors).unwrap();
        assert_eq!(lesson.name(), Some("Matte"));
        // The empty middle line drops out, so "Sal 5" lands in the teacher
        // slot, exactly like the Dart trimmedTexts behaviour.
        assert_eq!(lesson.teacher(), Some("Sal 5"));
        assert_eq!(lesson.location(), None);
        assert_eq!(lesson.start.date(), NaiveDate::from_ymd_opt(2026, 8, 12).unwrap());
        assert_eq!(lesson.start.format("%H:%M").to_string(), "08:30");
        assert_eq!(lesson.day_of_week_number, 3);
        assert_eq!(lesson.block_name, "A");
    }

    #[test]
    fn lesson_rejects_bad_input() {
        let week_start = NaiveDate::from_ymd_opt(2026, 8, 10).unwrap();
        let colors = HashMap::new();
        let bad_day = json!({"guidId": "g", "dayOfWeekNumber": 9, "timeStart": "08:00", "timeEnd": "09:00"});
        assert!(Lesson::from_json(&bad_day, week_start, &colors).is_none());
        let no_guid = json!({"dayOfWeekNumber": 1, "timeStart": "08:00", "timeEnd": "09:00"});
        assert!(Lesson::from_json(&no_guid, week_start, &colors).is_none());
    }

    #[test]
    fn colors_come_from_lesson_boxes() {
        let box_list = json!([
            {"type": "Lesson", "bColor": "#1a2b3c", "lessonGuids": ["g1", "g2"]},
            {"type": "Break", "bColor": "#000000", "lessonGuids": ["g3"]},
            {"type": "Lesson", "bColor": "bad", "lessonGuids": ["g4"]}
        ]);
        let colors = parse_colors(&box_list);
        assert_eq!(colors.get("g1").map(String::as_str), Some("#1A2B3C"));
        assert_eq!(colors.get("g2").map(String::as_str), Some("#1A2B3C"));
        assert!(!colors.contains_key("g3"));
        assert!(!colors.contains_key("g4"));
    }

    #[test]
    fn render_result_collects_lessons_and_validation() {
        let data = json!({
            "lessonInfo": [
                {"guidId": "g1", "texts": ["Matte"], "timeStart": "08:00:00", "timeEnd": "09:00:00", "dayOfWeekNumber": 1}
            ],
            "boxList": [{"type": "Lesson", "bColor": "#AABBCC", "lessonGuids": ["g1"]}],
            "blockInfo": [{"name": "A", "text": "Block A"}],
            "metadata": [{"schoolName": "X", "lastPublished": "2026-08-01T10:00:00"}],
            "validation": ["Felaktigt ID"]
        });
        let week_start = NaiveDate::from_ymd_opt(2026, 8, 10).unwrap();
        let result = parse_render_result(&data, week_start);
        assert_eq!(result.lessons.len(), 1);
        assert_eq!(result.lessons[0].color.as_deref(), Some("#AABBCC"));
        assert_eq!(result.block_info, vec![("A".to_string(), "Block A".to_string())]);
        assert_eq!(result.last_published.as_deref(), Some("2026-08-01T10:00:00"));
        assert!(result.has_error());
        assert_eq!(result.validation_messages, vec!["Felaktigt ID".to_string()]);
    }

    #[test]
    fn school_models_parse_and_reject() {
        let school = School::from_json(&json!({"unitGuid": "u1", "unitId": "Skola"})).unwrap();
        assert_eq!(school.unit_guid, "u1");
        assert!(School::from_json(&json!({"unitGuid": "", "unitId": "x"})).is_none());
        let class = Class::from_json(&json!({"groupGuid": "g1", "groupName": "TE23"})).unwrap();
        assert_eq!(class.group_name, "TE23");
        assert!(Class::from_json(&json!({"groupGuid": "g1", "groupName": ""})).is_none());
        let year = SchoolYear::from_json(&json!({"guid": "y1", "name": "2026/2027", "from": "2026-08-01", "to": "2027-06-01"})).unwrap();
        assert_eq!(year.from.as_deref(), Some("2026-08-01"));
        assert!(SchoolYear::from_json(&json!({"name": "no guid"})).is_none());
    }
}

// ---------------------------------------------------------------------------
// HTTP client

/// Flattens a reqwest error into a readable chain.
fn transport(e: reqwest::Error) -> Skola24Error {
    use std::error::Error as _;
    use std::error::Error as _;
    let mut msg = e.to_string();
    let mut src = e.source();
    while let Some(s) = src {
        msg = format!("{msg}: {s}");
        src = s.source();
    }
    Skola24Error::Transport(msg)
}

// ---------------------------------------------------------------------------

/// Which kind of schedule to render.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum SelectionType {
    /// A class schedule, selected by the class group guid.
    ClassGuid,
    /// A person's schedule, selected by an encrypted ID signature.
    Person,
}

impl SelectionType {
    /// Value sent to the API as `selectionType`.
    pub fn api_value(self) -> i32 {
        match self {
            SelectionType::ClassGuid => 0,
            SelectionType::Person => 4,
        }
    }
}

/// Anything that can go wrong while talking to Skola24.
#[derive(Debug, PartialEq, Eq)]
pub enum Skola24Error {
    /// The widget page held no scope.
    NoScope,
    /// A call answered with a non-200 status.
    Http(u16),
    /// A call did not answer with JSON.
    NotJson,
    /// A call answered without a data object.
    NoData(String),
    /// The render key call did not return a key.
    NoRenderKey,
    /// The signature call did not return a signature.
    NoSignature,
    /// The HTTP layer failed.
    Transport(String),
}

impl std::fmt::Display for Skola24Error {
    fn fmt(&self, f: &mut std::fmt::Formatter) -> std::fmt::Result {
        match self {
            Skola24Error::NoScope => write!(f, "The Skola24 widget page did not contain a scope."),
            Skola24Error::Http(code) => write!(f, "Skola24 answered HTTP {code}."),
            Skola24Error::NotJson => write!(f, "Skola24 did not return JSON."),
            Skola24Error::NoData(msg) => write!(f, "Skola24 returned no data: {msg}"),
            Skola24Error::NoRenderKey => write!(f, "Skola24 did not return a render key."),
            Skola24Error::NoSignature => write!(f, "Skola24 did not return a signature."),
            Skola24Error::Transport(msg) => write!(f, "Skola24 transport failed: {msg}"),
        }
    }
}

impl std::error::Error for Skola24Error {}

type Skola24Result<T> = Result<T, Skola24Error>;

/// Talks to the Skola24 timetable viewer API.
///
/// Every call needs the session scope, which [`Skola24Client::fetch_scope`]
/// reads from the widget page. All requests are JSON posts with an `X-Scope`
/// header. The base URL is configurable so a proxy can sit in front.
pub struct Skola24Client {
    http: reqwest::Client,
    base_url: String,
}

impl Skola24Client {
    /// A client for `base_url`, or `https://web.skola24.se` when `None`.
    pub fn new(base_url: Option<&str>) -> Self {
        let http = reqwest::Client::builder()
            .cookie_store(true)
            .dns_resolver(std::sync::Arc::new(crate::net::PublicDns))
            .build()
            .expect("reqwest client builds");
        Skola24Client {
            http,
            base_url: base_url
                .unwrap_or("https://web.skola24.se")
                .trim_end_matches('/')
                .to_string(),
        }
    }

    /// Reads the API scope from the widget page of one school.
    pub async fn fetch_scope(&self, host: &str, school_name: &str) -> Skola24Result<String> {
        let url = format!(
            "{}/timetable/timetable-viewer/{host}/{school_name}/",
            self.base_url
        );
        let response = self
            .http
            .get(&url)
            .send()
            .await
            .map_err(|e| transport(e))?;
        let status = response.status().as_u16();
        if status != 200 {
            return Err(Skola24Error::Http(status));
        }
        let body = response.text().await.map_err(|e| transport(e))?;
        parse_scope(&body).ok_or(Skola24Error::NoScope)
    }

    async fn post(&self, path: &str, scope: &str, body: Option<Value>) -> Skola24Result<Value> {
        let url = format!("{}/{}", self.base_url, path);
        let payload = match &body {
            Some(value) => value.to_string(),
            None => "null".to_string(),
        };
        let response = self
            .http
            .post(&url)
            .header("Content-Type", "application/json")
            .header("Accept", "application/json, text/javascript, */*; q=0.01")
            .header("X-Requested-With", "XMLHttpRequest")
            .header("X-Scope", scope)
            .body(payload)
            .send()
            .await
            .map_err(|e| transport(e))?;
        let status = response.status().as_u16();
        if status != 200 {
            return Err(Skola24Error::Http(status));
        }
        let text = response.text().await.map_err(|e| transport(e))?;
        let decoded: Value = serde_json::from_str(&text).map_err(|_| Skola24Error::NotJson)?;
        let data = decoded.get("data").cloned().unwrap_or(Value::Null);
        if !data.is_object() {
            let error = decoded
                .get("error")
                .or_else(|| decoded.get("exception"))
                .and_then(Value::as_str)
                .filter(|s| !s.is_empty())
                .unwrap_or("no data")
                .to_string();
            return Err(Skola24Error::NoData(error));
        }
        // Fold top-level validation and error messages into the data object,
        // like the Dart `_post` does.
        let mut data = data;
        let mut messages: Vec<String> = Vec::new();
        if let Some(validation) = decoded.get("validation").and_then(Value::as_array) {
            for value in validation {
                if let Some(message) = value.get("message").and_then(Value::as_str) {
                    if !message.is_empty() {
                        messages.push(message.to_string());
                    }
                }
            }
        }
        if let Some(error) = decoded.get("error").or_else(|| decoded.get("exception")).and_then(Value::as_str) {
            if !error.is_empty() {
                messages.push(error.to_string());
            }
        }
        if !messages.is_empty() {
            data["validation"] = Value::Array(messages.into_iter().map(Value::String).collect());
        }
        Ok(data)
    }

    /// The school units that can be rendered.
    pub async fn fetch_units(&self, scope: &str, host: &str) -> Skola24Result<Vec<School>> {
        let data = self
            .post(
                "api/services/skola24/get/timetable/viewer/units",
                scope,
                Some(serde_json::json!({
                    "getTimetableViewerUnitsRequest": { "hostName": host }
                })),
            )
            .await?;
        let units = data
            .get("getTimetableViewerUnitsResponse")
            .and_then(|r| r.get("units"))
            .and_then(Value::as_array)
            .cloned()
            .unwrap_or_default();
        Ok(units.iter().filter_map(School::from_json).collect())
    }

    /// The school years that can be rendered.
    pub async fn fetch_school_years(&self, scope: &str, host: &str) -> Skola24Result<Vec<SchoolYear>> {
        let data = self
            .post(
                "api/get/active/school/years",
                scope,
                Some(serde_json::json!({
                    "hostName": host,
                    "checkSchoolYearsFeatures": false
                })),
            )
            .await?;
        let years = data
            .get("activeSchoolYears")
            .and_then(Value::as_array)
            .cloned()
            .unwrap_or_default();
        Ok(years.iter().filter_map(SchoolYear::from_json).collect())
    }

    /// Every class offered by one school.
    pub async fn fetch_classes(&self, scope: &str, host: &str, unit_guid: &str) -> Skola24Result<Vec<Class>> {
        let data = self
            .post(
                "api/get/timetable/selection",
                scope,
                Some(serde_json::json!({
                    "hostName": host,
                    "unitGuid": unit_guid,
                    "filters": {
                        "class": true, "course": false, "group": false, "period": false,
                        "room": false, "resource": false, "student": false,
                        "subject": false, "teacher": false
                    }
                })),
            )
            .await?;
        let classes = data
            .get("classes")
            .and_then(Value::as_array)
            .cloned()
            .unwrap_or_default();
        Ok(classes.iter().filter_map(Class::from_json).collect())
    }

    /// A fresh render key. Keys are short-lived, so request one immediately
    /// before the render call.
    pub async fn fetch_render_key(&self, scope: &str, host: &str) -> Skola24Result<String> {
        let data = self.post("api/get/timetable/render/key", scope, None).await?;
        data.get("key")
            .and_then(Value::as_str)
            .filter(|s| !s.is_empty())
            .map(str::to_string)
            .ok_or(Skola24Error::NoRenderKey)
    }

    /// Encrypts a personal ID into the signature the render call expects.
    pub async fn fetch_person_signature(&self, scope: &str, id: &str) -> Skola24Result<String> {
        let data = self
            .post("api/encrypt/signature", scope, Some(serde_json::json!({ "signature": id })))
            .await?;
        data.get("signature")
            .and_then(Value::as_str)
            .filter(|s| !s.is_empty())
            .map(str::to_string)
            .ok_or(Skola24Error::NoSignature)
    }

    /// Renders one week of a class or person schedule.
    pub async fn fetch_lessons(
        &self,
        scope: &str,
        host: &str,
        unit_guid: &str,
        school_year_guid: &str,
        selection_type: SelectionType,
        selection: &str,
        week: i32,
        year: i32,
    ) -> Skola24Result<RenderResult> {
        let key = self.fetch_render_key(scope, host).await?;
        let data = self
            .post(
                "api/render/timetable",
                scope,
                Some(serde_json::json!({
                    "renderKey": key,
                    "host": host,
                    "unitGuid": unit_guid,
                    "schoolYear": school_year_guid,
                    "startDate": null,
                    "endDate": null,
                    "scheduleDay": 0,
                    "blackAndWhite": false,
                    "width": 1000,
                    "height": 800,
                    "selectionType": selection_type.api_value(),
                    "selection": selection,
                    "showHeader": false,
                    "periodText": "",
                    "week": week,
                    "year": year,
                    "privateFreeTextMode": null,
                    "privateSelectionMode": false,
                    "customerKey": "",
                    "personalTimetable": false
                })),
            )
            .await?;
        let week_start = iso_week_start(year, week).ok_or(Skola24Error::NoData("bad week".into()))?;
        Ok(parse_render_result(&data, week_start))
    }

    /// Renders every week that overlaps `[from, to]`.
    ///
    /// A render key is fetched for every week because the keys are
    /// short-lived and single-use.
    pub async fn fetch_lessons_in_range(
        &self,
        scope: &str,
        host: &str,
        unit_guid: &str,
        school_year_guid: &str,
        selection_type: SelectionType,
        selection: &str,
        from: NaiveDate,
        to: NaiveDate,
    ) -> Skola24Result<RenderResult> {
        if to < from {
            return Err(Skola24Error::NoData("range end before start".into()));
        }
        let mut merged = RenderResult::default();
        for (year, week) in weeks_in_range(from, to) {
            let result = self
                .fetch_lessons(scope, host, unit_guid, school_year_guid, selection_type, selection, week, year)
                .await?;
            merged.lessons.extend(result.lessons);
            merged.block_info.extend(result.block_info);
            merged.validation_messages.extend(result.validation_messages);
            if let Some(published) = result.last_published {
                let keep = merged
                    .last_published
                    .as_ref()
                    .map(|old: &String| published > *old)
                    .unwrap_or(true);
                if keep {
                    merged.last_published = Some(published);
                }
            }
        }
        Ok(merged)
    }
}
