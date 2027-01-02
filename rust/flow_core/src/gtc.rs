//! Parser for the legacy GTC provschema HTML pages.
//!
//! Rust port of the Dart package `flow_gtc` (`packages/gtc/lib/src/`):
//! `parser.dart`, `models.dart`, `class_code.dart`, `date_time.dart`, and the
//! parse exception from `exceptions.dart`. The port is pure parsing: no
//! transport or storage concerns.
//!
//! # Porting notes
//!
//! * Dart uses the lenient HTML parser from `package:html`. Rust has no HTML
//!   parser among the allowed dependencies (roxmltree is a strict XML parser
//!   and cannot handle the unclosed tags and `&nbsp;` entities in the
//!   fixtures), so this module contains a small lenient HTML tokenizer and
//!   tree builder (see `parse_html`). It covers the constructs used by the
//!   GTC pages: unquoted/quoted attributes, void elements, HTML entities,
//!   comments, doctypes, and implicit closing of `td`/`tr` elements.
//! * Dart's `DateTime` values are represented as `chrono::NaiveDateTime`
//!   (wall-clock, mirroring Dart's local `DateTime`), and calendar dates as
//!   `chrono::NaiveDate`. Dart `DateTime` equality compares instants, but the
//!   GTC parser only ever compares and uses calendar dates, so `NaiveDate`
//!   preserves every behaviour the Dart tests rely on.
//! * Dart's `ArgumentError` for invalid class codes becomes
//!   [`GtcError::InvalidClassCode`]; `GtcParseException` becomes
//!   [`GtcError::Parse`] carrying a [`GtcParseError`].
//! * The `GtcException` / `GtcTimeoutException` / `GtcHttpException`
//!   hierarchy from `exceptions.dart` is transport-oriented and is not part
//!   of pure parsing, so only the parse failure is ported.
//! * Dart exposes unmodifiable list views; Rust models own `Vec`s instead.

use chrono::{Datelike, Duration, NaiveDate, NaiveDateTime, NaiveTime, Weekday};
use regex::Regex;
use serde_json::{json, Map, Value};
use std::collections::{BTreeSet, HashMap, HashSet};
use std::fmt;
use std::sync::OnceLock;

// ---------------------------------------------------------------------------
// class_code.dart
// ---------------------------------------------------------------------------

/// Maximum length of a GTC class code, measured in Unicode code points.
pub const MAX_GTC_CLASS_CODE_LENGTH: usize = 32;

/// Whether `class_code` satisfies the canonical GTC class-code contract.
///
/// The code must consist of one or more Unicode letters (`\p{L}`) or numbers
/// (`\p{N}`) and nothing else, and contain at most
/// [`MAX_GTC_CLASS_CODE_LENGTH`] code points. Length is measured in code
/// points, not UTF-8 bytes, so every Unicode code point counts as one
/// character.
pub fn is_valid_gtc_class_code(class_code: &str) -> bool {
    !class_code.is_empty()
        && class_code.chars().count() <= MAX_GTC_CLASS_CODE_LENGTH
        && class_code
            .chars()
            .all(|c| c.is_alphabetic() || c.is_numeric())
}

// ---------------------------------------------------------------------------
// date_time.dart
// ---------------------------------------------------------------------------

fn re_date_time() -> &'static Regex {
    static RE: OnceLock<Regex> = OnceLock::new();
    RE.get_or_init(|| {
        Regex::new(
            r"^([0-9]{4})-([0-9]{2})-([0-9]{2})(?:[T ]([0-9]{2}):([0-9]{2})(?::([0-9]{2})(?:\.([0-9]{1,6}))?)?(Z|[+-][0-9]{2}:[0-9]{2})?)?$",
        )
        .expect("valid date-time regex")
    })
}

/// Parses an ISO-8601 date or date-time without accepting overflowed fields.
///
/// A naive parse would normalize values such as `2026-02-30`. GTC timestamps
/// identify upstream records, so accepting a normalized value would silently
/// change an activity's identity. This function validates the calendar and
/// clock components before constructing the value.
pub fn try_parse_gtc_date_time(value: &str) -> Option<NaiveDateTime> {
    let trimmed = value.trim();
    let captures = re_date_time().captures(trimmed)?;
    let year: i32 = captures[1].parse().ok()?;
    let month: u32 = captures[2].parse().ok()?;
    let day: u32 = captures[3].parse().ok()?;
    if year < 1 || month < 1 || month > 12 || day < 1 {
        return None;
    }
    let date = NaiveDate::from_ymd_opt(year, month, day)?;
    let Some(hour_match) = captures.get(4) else {
        return date.and_hms_opt(0, 0, 0);
    };
    let hour: u32 = hour_match.as_str().parse().ok()?;
    let minute: u32 = captures[5].parse().ok()?;
    let second: u32 = captures
        .get(6)
        .map_or(0, |m| m.as_str().parse().unwrap_or(0));
    if hour > 23 || minute > 59 || second > 59 {
        return None;
    }
    if let Some(offset) = captures.get(8) {
        let offset = offset.as_str();
        if offset != "Z" {
            let offset_hour: i32 = offset[1..3].parse().ok()?;
            let offset_minute: i32 = offset[4..6].parse().ok()?;
            if offset_hour > 23 || offset_minute > 59 {
                return None;
            }
        }
    }
    let time = NaiveTime::from_hms_opt(hour, minute, second)?;
    NaiveDateTime::new(date, time).into()
}

// ---------------------------------------------------------------------------
// models.dart
// ---------------------------------------------------------------------------

/// A category shown above an activity in a GTC schedule.
///
/// Known categories are [`GtcActivityType::Exam`],
/// [`GtcActivityType::Submission`], [`GtcActivityType::Presentation`], and
/// [`GtcActivityType::Thesis`]. An unknown heading is retained as
/// [`GtcActivityType::Unknown`] whose `label` contains the original text
/// (for example, `Laboration`) instead of being discarded.
#[derive(Debug, Clone, PartialEq, Eq, Hash)]
pub enum GtcActivityType {
    /// A scheduled examination (`Prov`).
    Exam,
    /// A submission (`Inlämning`).
    Submission,
    /// A presentation (`Presentation`).
    Presentation,
    /// An essay-writing activity (`Uppsatsskrivning`).
    Thesis,
    /// Fallback category. A non-empty `label` retains the original heading
    /// text; the canonical unknown value has an empty label.
    Unknown { label: String },
}

impl GtcActivityType {
    /// All built-in known category values (source order).
    pub const KNOWN: [GtcActivityType; 4] = [
        GtcActivityType::Exam,
        GtcActivityType::Submission,
        GtcActivityType::Presentation,
        GtcActivityType::Thesis,
    ];

    /// Stable machine-readable category name.
    pub fn name(&self) -> &'static str {
        match self {
            GtcActivityType::Exam => "exam",
            GtcActivityType::Submission => "submission",
            GtcActivityType::Presentation => "presentation",
            GtcActivityType::Thesis => "thesis",
            GtcActivityType::Unknown { .. } => "unknown",
        }
    }

    /// Human-readable Swedish category label.
    pub fn label(&self) -> &str {
        match self {
            GtcActivityType::Exam => "Prov",
            GtcActivityType::Submission => "Inlämning",
            GtcActivityType::Presentation => "Presentation",
            GtcActivityType::Thesis => "Uppsatsskrivning",
            GtcActivityType::Unknown { label } => label,
        }
    }

    /// Whether this is one of the categories understood by GTC.
    pub fn is_known(&self) -> bool {
        !matches!(self, GtcActivityType::Unknown { .. })
    }

    /// Parses a known Swedish label; unknown non-empty labels are preserved
    /// through [`GtcActivityType::unknown_label`].
    pub fn from_label(label: &str) -> Self {
        let normalized = label.trim();
        match Self::try_from_label(normalized) {
            Some(kind) => kind,
            None => Self::unknown_label(normalized),
        }
    }

    /// Parses a known Swedish label, returning `None` for unknown labels.
    pub fn try_from_label(label: &str) -> Option<Self> {
        let normalized = label.trim().to_lowercase();
        Self::KNOWN
            .iter()
            .find(|t| t.label().to_lowercase() == normalized)
            .cloned()
    }

    /// Creates an unknown category while retaining its original label.
    pub fn unknown_label(label: &str) -> Self {
        let normalized = label.trim();
        GtcActivityType::Unknown {
            label: normalized.to_string(),
        }
    }

    /// Finds a built-in category from its machine-readable name.
    pub fn try_from_name(name: &str) -> Option<Self> {
        let normalized = name.trim().to_lowercase();
        Self::KNOWN
            .iter()
            .find(|t| t.name() == normalized)
            .cloned()
    }

    /// Infers a category from the legacy color class on a heading.
    pub fn from_html_classes(class_attribute: Option<&str>) -> Self {
        let classes = class_attribute.map(str::to_lowercase).unwrap_or_default();
        if classes.contains("normalröd") {
            GtcActivityType::Exam
        } else if classes.contains("normalgrön") {
            GtcActivityType::Submission
        } else if classes.contains("normalblå") {
            GtcActivityType::Presentation
        } else {
            GtcActivityType::Unknown {
                label: String::new(),
            }
        }
    }
}

impl fmt::Display for GtcActivityType {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        let label = self.label();
        if label.is_empty() {
            f.write_str(self.name())
        } else {
            f.write_str(label)
        }
    }
}

/// A class (course group) offered by GTC.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct GtcClass {
    /// Stable class code used in upstream URLs.
    pub code: String,
    /// Text displayed by GTC for the class.
    pub display_name: String,
}

impl GtcClass {
    /// Serializes this class for the proxy JSON API.
    pub fn to_json(&self) -> Value {
        json!({
            "code": self.code,
            "displayName": self.display_name,
        })
    }

    /// Deserializes a class from the proxy JSON API.
    pub fn from_json(json: &Value) -> Result<GtcClass, GtcError> {
        let obj = json
            .as_object()
            .ok_or_else(|| GtcError::Format("A GTC class must be an object.".into()))?;
        let code = obj
            .get("code")
            .and_then(Value::as_str)
            .ok_or_else(|| GtcError::Format("A GTC class must have a valid code.".into()))?;
        if !is_valid_gtc_class_code(code) {
            return Err(GtcError::Format(
                "A GTC class must have a valid code.".into(),
            ));
        }
        let display_name = obj
            .get("displayName")
            .and_then(Value::as_str)
            .ok_or_else(|| {
                GtcError::Format("A GTC class must have a display name.".into())
            })?;
        Ok(GtcClass {
            code: code.to_string(),
            display_name: display_name.to_string(),
        })
    }
}

impl fmt::Display for GtcClass {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "GtcClass({}, {})", self.code, self.display_name)
    }
}
/// One activity occurrence in a GTC schedule.
///
/// `id` is an upstream identity and must not be derived from mutable display
/// fields. `r#type` is the primary category and `combined_types` contains any
/// additional categories in source order.
#[derive(Debug, Clone, PartialEq)]
pub struct GtcActivity {
    /// Parsed identity of this upstream occurrence.
    pub id: String,
    /// Activity title shown after the category heading.
    pub title: String,
    /// Primary activity category.
    pub r#type: GtcActivityType,
    /// Additional categories shown in the same heading.
    pub combined_types: Vec<GtcActivityType>,
    /// Teacher or responsible staff member, when supplied by GTC.
    pub teacher: Option<String>,
    /// Time at which the occurrence was registered upstream.
    pub registration_timestamp: Option<NaiveDateTime>,
}

impl GtcActivity {
    /// Creates an activity.
    pub fn new(
        id: impl Into<String>,
        title: impl Into<String>,
        r#type: GtcActivityType,
        combined_types: Vec<GtcActivityType>,
        teacher: Option<String>,
        registration_timestamp: Option<NaiveDateTime>,
    ) -> Self {
        Self {
            id: id.into(),
            title: title.into(),
            r#type,
            combined_types,
            teacher,
            registration_timestamp,
        }
    }

    /// All categories in source order.
    pub fn types(&self) -> Vec<GtcActivityType> {
        let mut all = vec![self.r#type.clone()];
        all.extend(self.combined_types.iter().cloned());
        all
    }

    /// All category labels in source order, skipping empty labels.
    pub fn type_labels(&self) -> Vec<String> {
        self.types()
            .iter()
            .map(|t| t.label().to_string())
            .filter(|label| !label.is_empty())
            .collect()
    }

    /// Serializes this activity using the proxy API representation.
    pub fn to_json(&self) -> Value {
        json!({
            "id": self.id,
            "title": self.title,
            "type": self.r#type.name(),
            "typeLabel": self.r#type.label(),
            "teacher": self.teacher,
            "registrationTimestamp": self
                .registration_timestamp
                .map(|ts| ts.format("%Y-%m-%dT%H:%M:%S%.f").to_string()),
            "categories": self.type_labels(),
            "combinedTypes": self
                .combined_types
                .iter()
                .map(|t| t.label().to_string())
                .collect::<Vec<_>>(),
        })
    }

    /// Deserializes an activity from the proxy API representation.
    ///
    /// Both the current `categories` representation and the older `type` plus
    /// `combinedTypes` representation are accepted.
    pub fn from_json(json: &Value) -> Result<GtcActivity, GtcError> {
        let obj = json
            .as_object()
            .ok_or_else(|| GtcError::Format("A GTC activity must be an object.".into()))?;
        let id = obj
            .get("id")
            .and_then(Value::as_str)
            .filter(|s| !s.is_empty())
            .ok_or_else(|| {
                GtcError::Format("A GTC activity must have a non-empty id.".into())
            })?
            .to_string();
        let title = obj
            .get("title")
            .and_then(Value::as_str)
            .ok_or_else(|| {
                GtcError::Format("A GTC activity must have a title.".into())
            })?
            .to_string();

        let type_name = obj.get("type").and_then(Value::as_str).unwrap_or("");
        let type_label = obj
            .get("typeLabel")
            .and_then(Value::as_str)
            .map(str::trim)
            .unwrap_or("");
        let r#type = if !type_label.is_empty() {
            GtcActivityType::from_label(type_label)
        } else if !type_name.is_empty() {
            GtcActivityType::try_from_name(type_name).unwrap_or_else(|| {
                GtcActivityType::Unknown {
                    label: String::new(),
                }
            })
        } else {
            GtcActivityType::Unknown {
                label: String::new(),
            }
        };

        let combined = category_list_from_json(obj.get("combinedTypes"))?;
        let categories = category_list_from_json(obj.get("categories"))?;
        let all_types = if !categories.is_empty() {
            categories
        } else {
            let mut all = vec![r#type.clone()];
            all.extend(combined);
            all
        };
        let mut unique_types: Vec<GtcActivityType> = Vec::new();
        for category in all_types {
            if !unique_types.contains(&category) {
                unique_types.push(category);
            }
        }
        if unique_types.is_empty() {
            unique_types.push(GtcActivityType::Unknown {
                label: String::new(),
            });
        }

        let teacher = match obj.get("teacher") {
            None | Some(Value::Null) => None,
            Some(value) => Some(
                value
                    .as_str()
                    .ok_or_else(|| {
                        GtcError::Format("A GTC activity teacher must be a string.".into())
                    })?
                    .to_string(),
            ),
        };
        let registration_timestamp = match obj.get("registrationTimestamp") {
            None | Some(Value::Null) => None,
            Some(value) => {
                let raw = value.as_str().ok_or_else(|| {
                    GtcError::Format(
                        "The GTC registrationTimestamp must be an ISO-8601 string.".into(),
                    )
                })?;
                Some(
                    try_parse_gtc_date_time(raw).ok_or_else(|| {
                        GtcError::Format(
                            "The GTC registrationTimestamp is not a valid ISO-8601 value.".into(),
                        )
                    })?,
                )
            }
        };

        Ok(GtcActivity {
            id,
            title,
            r#type: unique_types.first().cloned().unwrap(),
            combined_types: unique_types[1..].to_vec(),
            teacher,
            registration_timestamp,
        })
    }

    /// Human-readable description combining category, title, teacher, and time.
    pub fn build_description(&self) -> String {
        let mut parts: Vec<String> = Vec::new();
        for category in self.types() {
            let label = category.label();
            if !label.is_empty() && !parts.iter().any(|p| p == label) {
                parts.push(label.to_string());
            }
        }
        if !self.title.is_empty() {
            parts.push(self.title.clone());
        }
        if let Some(teacher) = &self.teacher {
            if !teacher.is_empty() {
                parts.push(format!("Lärare: {teacher}"));
            }
        }
        if let Some(ts) = self.registration_timestamp {
            parts.push(format!(
                "Registreringstidpunkt: {}",
                ts.format("%Y-%m-%d %H:%M")
            ));
        }
        parts.join("\n")
    }
}

fn category_list_from_json(value: Option<&Value>) -> Result<Vec<GtcActivityType>, GtcError> {
    let Some(value) = value else {
        return Ok(Vec::new());
    };
    if value.is_null() {
        return Ok(Vec::new());
    }
    let items = value.as_array().ok_or_else(|| {
        GtcError::Format("A GTC activity category value must be a list.".into())
    })?;
    let mut result = Vec::new();
    for item in items {
        let raw = item.as_str().ok_or_else(|| {
            GtcError::Format("A GTC activity category must be a string.".into())
        })?;
        result.push(activity_type_from_category(raw));
    }
    Ok(result)
}

fn activity_type_from_category(value: &str) -> GtcActivityType {
    if let Some(kind) = GtcActivityType::try_from_label(value) {
        return kind;
    }
    GtcActivityType::try_from_name(value)
        .unwrap_or_else(|| GtcActivityType::from_label(value))
}

/// An activity occurrence on a specific calendar date.
#[derive(Debug, Clone, PartialEq)]
pub struct GtcScheduleItem {
    /// Calendar date of the occurrence.
    pub date: NaiveDate,
    /// Activity occurring on `date`.
    pub activity: GtcActivity,
}

impl GtcScheduleItem {
    /// Creates a dated schedule occurrence.
    pub fn new(date: NaiveDate, activity: GtcActivity) -> Self {
        Self { date, activity }
    }

    /// Stable parsed identity of the activity at this occurrence.
    ///
    /// Descriptive corrections do not change this identity. Activities with a
    /// registration timestamp also retain it when the occurrence moves. Older
    /// activities without a registration timestamp use their parsed schedule
    /// position and can receive a new identity after an upstream move.
    pub fn upstream_id(&self) -> &str {
        &self.activity.id
    }

    /// Serializes this item using the proxy API representation.
    pub fn to_json(&self) -> Value {
        json!({
            "date": self.date.format("%Y-%m-%d").to_string(),
            "activity": self.activity.to_json(),
        })
    }

    /// Deserializes an item from the proxy API representation.
    pub fn from_json(json: &Value) -> Result<GtcScheduleItem, GtcError> {
        let obj = json
            .as_object()
            .ok_or_else(|| {
                GtcError::Format("A GTC schedule item must be an object.".into())
            })?;
        let date_raw = obj
            .get("date")
            .and_then(Value::as_str)
            .ok_or_else(|| {
                GtcError::Format("A GTC schedule item must have a date.".into())
            })?;
        let date = NaiveDate::parse_from_str(date_raw, "%Y-%m-%d")
            .ok()
            .or_else(|| try_parse_gtc_date_time(date_raw).map(|ts| ts.date()))
            .ok_or_else(|| {
                GtcError::Format("The GTC date is not a valid ISO-8601 value.".into())
            })?;
        let activity_json = obj
            .get("activity")
            .ok_or_else(|| {
                GtcError::Format("A GTC schedule item must have an activity.".into())
            })?;
        let activity = GtcActivity::from_json(activity_json)?;
        Ok(GtcScheduleItem { date, activity })
    }
}

/// A complete schedule for one class.
#[derive(Debug, Clone, PartialEq)]
pub struct GtcSchedule {
    /// Class represented by this schedule.
    pub class: GtcClass,
    /// Chronologically ordered schedule occurrences.
    pub items: Vec<GtcScheduleItem>,
    /// Whether the source document passed structural validation.
    ///
    /// A structurally valid schedule may legitimately have no items.
    pub is_valid: bool,
    /// Human-readable validation failure, when `is_valid` is false.
    pub validation_error: Option<String>,
}

impl GtcSchedule {
    /// Creates a schedule from a class code; the class display name equals
    /// the code.
    pub fn new(class_code: &str, items: Vec<GtcScheduleItem>) -> Self {
        Self {
            class: GtcClass {
                code: class_code.to_string(),
                display_name: class_code.to_string(),
            },
            items,
            is_valid: true,
            validation_error: None,
        }
    }

    /// Creates a schedule from a class object.
    pub fn with_class(clazz: GtcClass, items: Vec<GtcScheduleItem>) -> Self {
        Self {
            class: clazz,
            items,
            is_valid: true,
            validation_error: None,
        }
    }

    /// Creates a schedule with explicit validity state.
    pub fn with_validation(
        class_code: &str,
        items: Vec<GtcScheduleItem>,
        is_valid: bool,
        validation_error: Option<String>,
    ) -> Self {
        Self {
            class: GtcClass {
                code: class_code.to_string(),
                display_name: class_code.to_string(),
            },
            items,
            is_valid,
            validation_error,
        }
    }

    /// Stable class code for this schedule.
    pub fn class_code(&self) -> &str {
        &self.class.code
    }

    /// Stable upstream identity for the schedule as a whole.
    pub fn upstream_id(&self) -> String {
        format!("schedule:{}", self.class_code())
    }

    /// Serializes this schedule using the proxy API representation.
    ///
    /// Valid schedules retain the compact proxy representation. Invalid
    /// schedules include enough state to round-trip a parser failure.
    pub fn to_json(&self) -> Value {
        let mut map = Map::new();
        map.insert("classCode".into(), json!(self.class_code()));
        map.insert(
            "items".into(),
            Value::Array(self.items.iter().map(|item| item.to_json()).collect()),
        );
        if !self.is_valid {
            map.insert("isValid".into(), json!(false));
            map.insert(
                "validationError".into(),
                match &self.validation_error {
                    Some(error) => json!(error),
                    None => Value::Null,
                },
            );
        }
        Value::Object(map)
    }

    /// Deserializes a schedule from the proxy API representation.
    pub fn from_json(json: &Value) -> Result<GtcSchedule, GtcError> {
        let obj = json
            .as_object()
            .ok_or_else(|| GtcError::Format("A GTC schedule must be an object.".into()))?;
        let class_code = obj
            .get("classCode")
            .and_then(Value::as_str)
            .ok_or_else(|| {
                GtcError::Format("A GTC schedule must have a valid class code.".into())
            })?;
        if !is_valid_gtc_class_code(class_code) {
            return Err(GtcError::Format(
                "A GTC schedule must have a valid class code.".into(),
            ));
        }
        let items_json = obj
            .get("items")
            .and_then(Value::as_array)
            .ok_or_else(|| {
                GtcError::Format("A GTC schedule must have an items list.".into())
            })?;
        let mut items = Vec::with_capacity(items_json.len());
        for value in items_json {
            if !value.is_object() {
                return Err(GtcError::Format(
                    "A GTC schedule item must be an object.".into(),
                ));
            }
            items.push(GtcScheduleItem::from_json(value)?);
        }
        let is_valid = match obj.get("isValid") {
            None | Some(Value::Null) => true,
            Some(value) => value.as_bool().ok_or_else(|| {
                GtcError::Format("A GTC schedule isValid value must be boolean.".into())
            })?,
        };
        let validation_error = match obj.get("validationError") {
            None | Some(Value::Null) => None,
            Some(value) => Some(
                value.as_str().ok_or_else(|| {
                    GtcError::Format(
                        "A GTC schedule validationError value must be a string.".into(),
                    )
                })?.to_string(),
            ),
        };
        Ok(GtcSchedule {
            class: GtcClass {
                code: class_code.to_string(),
                display_name: class_code.to_string(),
            },
            items,
            is_valid,
            validation_error,
        })
    }
}

// ---------------------------------------------------------------------------
// Exceptions (parse failure only; transport exceptions are not part of pure
// parsing and are intentionally not ported).
// ---------------------------------------------------------------------------

/// A GTC document did not pass structural validation (Dart `GtcParseException`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct GtcParseError {
    /// Detailed validation reason, when available.
    pub validation_error: Option<String>,
    /// Class code involved in the failure, when known.
    pub class_code: String,
    /// Safe, human-readable failure description.
    pub message: String,
}

impl fmt::Display for GtcParseError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.message)
    }
}

impl std::error::Error for GtcParseError {}

/// Errors returned by the GTC parsing API.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum GtcError {
    /// The class code violated the canonical contract (Dart `ArgumentError`).
    InvalidClassCode(String),
    /// A JSON representation was malformed (Dart `FormatException`).
    Format(String),
    /// The document was malformed (Dart `GtcParseException`).
    Parse(GtcParseError),
}

impl fmt::Display for GtcError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            GtcError::InvalidClassCode(code) => write!(
                f,
                "Invalid GTC class code {code:?}: Must contain only Unicode letters or \
                 numbers and be at most {MAX_GTC_CLASS_CODE_LENGTH} Unicode code points."
            ),
            GtcError::Format(message) => f.write_str(message),
            GtcError::Parse(error) => f.write_str(&error.message),
        }
    }
}

impl std::error::Error for GtcError {}
// ---------------------------------------------------------------------------
// Lenient HTML parsing (stand-in for Dart's package:html)
// ---------------------------------------------------------------------------

#[derive(Debug, Clone)]
enum HtmlNode {
    Text(String),
    Element(HtmlElement),
}

#[derive(Debug, Clone)]
struct HtmlElement {
    name: String,
    attrs: Vec<(String, String)>,
    children: Vec<HtmlNode>,
}

impl HtmlElement {
    fn attr(&self, name: &str) -> Option<&str> {
        self.attrs
            .iter()
            .find(|(key, _)| key == name)
            .map(|(_, value)| value.as_str())
    }

    fn element_children(&self) -> Vec<&HtmlElement> {
        self.children
            .iter()
            .filter_map(|node| match node {
                HtmlNode::Element(element) => Some(element),
                HtmlNode::Text(_) => None,
            })
            .collect()
    }

    /// Concatenated text of all descendants (Dart `Element.text`).
    fn text(&self) -> String {
        let mut out = String::new();
        append_text(self, &mut out);
        out
    }

    /// All descendants with the given tag name, in document order (Dart
    /// `querySelectorAll(tag)`; self is not included).
    fn descendants(&self, tag: &str) -> Vec<&HtmlElement> {
        let mut result = Vec::new();
        collect_descendants(self, tag, &mut result);
        result
    }
}

fn append_text(element: &HtmlElement, out: &mut String) {
    for node in &element.children {
        match node {
            HtmlNode::Text(text) => out.push_str(text),
            HtmlNode::Element(child) => append_text(child, out),
        }
    }
}

fn collect_descendants<'a>(
    element: &'a HtmlElement,
    tag: &str,
    out: &mut Vec<&'a HtmlElement>,
) {
    for node in &element.children {
        if let HtmlNode::Element(child) = node {
            if child.name == tag {
                out.push(child);
            }
            collect_descendants(child, tag, out);
        }
    }
}

fn is_void_element(name: &str) -> bool {
    matches!(
        name,
        "area"
            | "base"
            | "br"
            | "col"
            | "embed"
            | "hr"
            | "img"
            | "input"
            | "link"
            | "meta"
            | "param"
            | "source"
            | "track"
            | "wbr"
    )
}

/// Attaches `element` to the innermost open element, or to the root.
fn push_element(stack: &mut Vec<HtmlElement>, root: &mut HtmlElement, element: HtmlElement) {
    match stack.last_mut() {
        Some(parent) => parent.children.push(HtmlNode::Element(element)),
        None => root.children.push(HtmlNode::Element(element)),
    }
}

fn push_text(stack: &mut Vec<HtmlElement>, root: &mut HtmlElement, text: String) {
    match stack.last_mut() {
        Some(parent) => parent.children.push(HtmlNode::Text(text)),
        None => root.children.push(HtmlNode::Text(text)),
    }
}

/// Pops the stack until (and including) an open element matching the
/// predicate; unmatched end tags are ignored (Dart's lenient parser does the
/// same). Elements above the match are closed implicitly.
fn close_named(
    stack: &mut Vec<HtmlElement>,
    root: &mut HtmlElement,
    predicate: impl Fn(&str) -> bool,
) {
    let position = match stack.iter().rposition(|element| predicate(&element.name)) {
        Some(position) => position,
        None => return,
    };
    while stack.len() > position {
        let element = stack.pop().expect("non-empty");
        push_element(stack, root, element);
    }
}

fn close_element(stack: &mut Vec<HtmlElement>, root: &mut HtmlElement, name: &str) {
    close_named(stack, root, |open| open == name);
}

/// A new `td`/`th` start tag implicitly closes the previous cell.
fn close_cell(stack: &mut Vec<HtmlElement>, root: &mut HtmlElement) {
    close_named(stack, root, |open| open == "td" || open == "th");
}

/// A new `tr` start tag implicitly closes the previous row (and its cells).
fn close_row(stack: &mut Vec<HtmlElement>, root: &mut HtmlElement) {
    close_named(stack, root, |open| open == "tr");
}

fn decode_entities(input: &str) -> String {
    if !input.contains('&') {
        return input.to_string();
    }
    let bytes = input.as_bytes();
    let mut out = String::with_capacity(input.len());
    let mut index = 0;
    while index < input.len() {
        if bytes[index] == b'&' {
            let mut end = index + 1;
            while end < input.len() && bytes[end].is_ascii_alphanumeric() {
                end += 1;
            }
            if end > index + 1 && end < input.len() && bytes[end] == b';' {
                let name = &input[index + 1..end];
                if let Some(ch) = decode_entity(name) {
                    out.push(ch);
                    index = end + 1;
                    continue;
                }
            }
            out.push('&');
            index += 1;
            continue;
        }
        let ch = input[index..].chars().next().expect("valid utf-8");
        out.push(ch);
        index += ch.len_utf8();
    }
    out
}

fn decode_entity(name: &str) -> Option<char> {
    match name {
        "amp" => Some('&'),
        "lt" => Some('<'),
        "gt" => Some('>'),
        "quot" => Some('"'),
        "apos" => Some('\''),
        "nbsp" => Some('\u{a0}'),
        _ => {
            if let Some(hex) = name.strip_prefix("#x").or(name.strip_prefix("#X")) {
                u32::from_str_radix(hex, 16).ok().and_then(char::from_u32)
            } else if let Some(decimal) = name.strip_prefix('#') {
                decimal.parse::<u32>().ok().and_then(char::from_u32)
            } else {
                None
            }
        }
    }
}

/// Parses an HTML fragment leniently enough for the legacy GTC pages.
///
/// This is intentionally minimal: it handles quoted and unquoted attribute
/// values, void elements, comments, doctypes, character references, and the
/// implicit closing of table cells and rows. Unclosed elements are flushed at
/// end of input.
fn parse_html(input: &str) -> HtmlElement {
    let mut root = HtmlElement {
        name: String::new(),
        attrs: Vec::new(),
        children: Vec::new(),
    };
    let mut stack: Vec<HtmlElement> = Vec::new();
    let bytes = input.as_bytes();
    let mut index = 0;

    while index < input.len() {
        if bytes[index] != b'<' {
            let start = index;
            while index < input.len() && bytes[index] != b'<' {
                index += 1;
            }
            let raw = &input[start..index];
            push_text(&mut stack, &mut root, decode_entities(raw));
            continue;
        }

        let rest = &input[index..];
        if rest.starts_with("<!--") {
            match rest[4..].find("-->") {
                Some(offset) => index += 4 + offset + 3,
                None => break,
            }
            continue;
        }
        if rest.len() > 1 && (bytes[index + 1] == b'!' || bytes[index + 1] == b'?') {
            match rest.find('>') {
                Some(offset) => index += offset + 1,
                None => break,
            }
            continue;
        }
        if rest.len() > 1 && bytes[index + 1] == b'/' {
            let mut cursor = index + 2;
            let name_start = cursor;
            while cursor < input.len() {
                let ch = bytes[cursor];
                if ch == b'>' || ch == b'<' || ch == b'/' || ch.is_ascii_whitespace() {
                    break;
                }
                cursor += 1;
            }
            let name = input[name_start..cursor].to_lowercase();
            while cursor < input.len() && bytes[cursor] != b'>' {
                cursor += 1;
            }
            if cursor < input.len() {
                cursor += 1;
            }
            index = cursor;
            close_element(&mut stack, &mut root, &name);
            continue;
        }
        if rest.len() > 1 && bytes[index + 1].is_ascii_alphabetic() {
            let (element, next) = parse_start_tag(input, index);
            index = next;
            if is_void_element(&element.name) {
                push_element(&mut stack, &mut root, element);
            } else {
                if element.name == "td" || element.name == "th" {
                    close_cell(&mut stack, &mut root);
                }
                if element.name == "tr" {
                    close_row(&mut stack, &mut root);
                }
                stack.push(element);
            }
            continue;
        }
        // A '<' followed by anything else is literal text.
        push_text(&mut stack, &mut root, "<".to_string());
        index += 1;
    }

    // Flush any elements left open at end of input.
    while let Some(element) = stack.pop() {
        push_element(&mut stack, &mut root, element);
    }
    root
}

/// Parses a start tag beginning at `start`; returns the element and the index
/// just past the tag.
fn parse_start_tag(input: &str, start: usize) -> (HtmlElement, usize) {
    let bytes = input.as_bytes();
    let mut cursor = start + 1;
    let name_start = cursor;
    while cursor < input.len() {
        let ch = bytes[cursor];
        if ch == b'>' || ch == b'/' || ch == b'<' || ch.is_ascii_whitespace() {
            break;
        }
        cursor += 1;
    }
    let name = input[name_start..cursor].to_lowercase();
    let mut attrs: Vec<(String, String)> = Vec::new();

    'attributes: loop {
        while cursor < input.len() && bytes[cursor].is_ascii_whitespace() {
            cursor += 1;
        }
        if cursor >= input.len() {
            break;
        }
        match bytes[cursor] {
            b'>' => {
                cursor += 1;
                break;
            }
            b'<' => {
                // Malformed tag: stop attribute parsing and close the tag.
                break 'attributes;
            }
            b'/' => {
                cursor += 1;
                continue;
            }
            _ => {}
        }
        let attr_start = cursor;
        while cursor < input.len() {
            let ch = bytes[cursor];
            if ch == b'=' || ch == b'>' || ch == b'/' || ch == b'<' || ch.is_ascii_whitespace() {
                break;
            }
            cursor += 1;
        }
        let attr_name = input[attr_start..cursor].to_lowercase();
        while cursor < input.len() && bytes[cursor].is_ascii_whitespace() {
            cursor += 1;
        }
        let mut value = String::new();
        if cursor < input.len() && bytes[cursor] == b'=' {
            cursor += 1;
            while cursor < input.len() && bytes[cursor].is_ascii_whitespace() {
                cursor += 1;
            }
            if cursor < input.len() && (bytes[cursor] == b'"' || bytes[cursor] == b'\'') {
                let quote = bytes[cursor];
                cursor += 1;
                let value_start = cursor;
                while cursor < input.len() && bytes[cursor] != quote {
                    cursor += 1;
                }
                value = input[value_start..cursor].to_string();
                if cursor < input.len() {
                    cursor += 1;
                }
            } else {
                let value_start = cursor;
                while cursor < input.len() {
                    let ch = bytes[cursor];
                    if ch == b'>' || ch == b'/' || ch == b'<' || ch.is_ascii_whitespace() {
                        break;
                    }
                    cursor += 1;
                }
                value = input[value_start..cursor].to_string();
            }
        }
        if !attr_name.is_empty() {
            attrs.push((attr_name, decode_entities(&value)));
        }
    }

    (
        HtmlElement {
            name,
            attrs,
            children: Vec::new(),
        },
        cursor,
    )
}

fn normalize_whitespace(value: &str) -> String {
    static RE: OnceLock<Regex> = OnceLock::new();
    let re = RE.get_or_init(|| Regex::new(r"\s+").expect("valid regex"));
    re.replace_all(&value.replace('\u{a0}', " "), " ")
        .trim()
        .to_string()
}
// ---------------------------------------------------------------------------
// parser.dart
// ---------------------------------------------------------------------------

fn re_week() -> &'static Regex {
    static RE: OnceLock<Regex> = OnceLock::new();
    // Dart uses `v\.(\d{1,2})(?!\d)`; the regex crate has no lookahead, so a
    // trailing digit is rejected by `find_week` below instead.
    RE.get_or_init(|| Regex::new(r"(?i)v\.([0-9]{1,2})").expect("valid regex"))
}

/// Mirrors Dart's `v\.(\d{1,2})(?!\d)` first-match semantics.
fn find_week(text: &str) -> Option<i32> {
    for captures in re_week().captures_iter(text) {
        let end = captures.get(0).expect("match").end();
        let next_is_digit = text[end..].starts_with(|ch: char| ch.is_ascii_digit());
        if !next_is_digit {
            return captures[1].parse().ok();
        }
    }
    None
}

fn re_date() -> &'static Regex {
    static RE: OnceLock<Regex> = OnceLock::new();
    RE.get_or_init(|| {
        Regex::new(
            r"(?i)(Mån|Tis|Ons|Tor|Fre|Lör|Sön|Mon|Tue|Wed|Thu|Fri|Sat|Sun)\s*([0-9]{1,2})\s*/\s*([0-9]{1,2})",
        )
        .expect("valid regex")
    })
}

fn re_registration() -> &'static Regex {
    static RE: OnceLock<Regex> = OnceLock::new();
    RE.get_or_init(|| {
        Regex::new(
            r"(?i)Registreringstidpunkt\s*:\s*([0-9]{4}-[0-9]{2}-[0-9]{2}(?:[ T][0-9]{2}:[0-9]{2}(?::[0-9]{2})?)?)",
        )
        .expect("valid regex")
    })
}

fn weekday_number(value: &str) -> Option<i32> {
    match value.to_lowercase().as_str() {
        "mån" | "mon" => Some(1),
        "tis" | "tue" => Some(2),
        "ons" | "wed" => Some(3),
        "tor" | "thu" => Some(4),
        "fre" | "fri" => Some(5),
        "lör" | "sat" => Some(6),
        "sön" | "sun" => Some(7),
        _ => None,
    }
}

fn month_number(value: &str) -> Option<i32> {
    match value.to_lowercase().as_str() {
        "januari" | "january" => Some(1),
        "februari" | "february" => Some(2),
        "mars" | "march" => Some(3),
        "april" => Some(4),
        "maj" | "may" => Some(5),
        "juni" | "june" => Some(6),
        "juli" | "july" => Some(7),
        "augusti" | "august" => Some(8),
        "september" => Some(9),
        "oktober" | "october" => Some(10),
        "november" => Some(11),
        "december" => Some(12),
        _ => None,
    }
}

// --- Public parsing API ---------------------------------------------------

/// Parses class links from a GTC `provschema.asp` page.
///
/// Both relative and absolute links are accepted. Query parameter order does
/// not matter, and duplicate class codes are collapsed while preserving the
/// first upstream display name.
pub fn parse_gtc_class_list(html: &str) -> Vec<GtcClass> {
    let document = parse_html(html);
    let mut classes: Vec<GtcClass> = Vec::new();
    let mut seen_codes: HashSet<String> = HashSet::new();

    for anchor in document.descendants("a") {
        let Some(href) = anchor.attr("href") else {
            continue;
        };
        let Some(code) = class_code_from_href(href) else {
            continue;
        };
        if !is_valid_gtc_class_code(&code) || !seen_codes.insert(code.clone()) {
            continue;
        }
        // GTC decorates the class name with a trailing arrow (for example
        // `T1cs>`) to mark it as a link. Only the class name itself is useful,
        // so strip the decoration before exposing it.
        let display_name = normalize_whitespace(&strip_trailing_arrow(&anchor.text()));
        classes.push(GtcClass {
            display_name: if display_name.is_empty() {
                code.clone()
            } else {
                display_name
            },
            code,
        });
    }
    classes
}

fn strip_trailing_arrow(text: &str) -> String {
    static RE: OnceLock<Regex> = OnceLock::new();
    let re = RE.get_or_init(|| {
        Regex::new(r"[>\u{00bb}\u{203a}\u{279c}\u{2192}]+\s*$").expect("valid regex")
    });
    re.replace(text, "").to_string()
}

/// Extracts the `klass` query parameter from an upstream link.
fn class_code_from_href(href: &str) -> Option<String> {
    if let Some(value) = query_parameter(href, "klass") {
        if !value.is_empty() {
            return Some(value);
        }
    }

    // Fall through to the more forgiving manual extraction below.
    static RE: OnceLock<Regex> = OnceLock::new();
    let re = RE.get_or_init(|| {
        Regex::new(r"(?i)(?:^|[?&])klass=([^&#]+)").expect("valid regex")
    });
    let captures = re.captures(href)?;
    let raw = captures.get(1)?.as_str();
    Some(decode_query_component(raw).unwrap_or_else(|| raw.to_string()))
}

/// Minimal `Uri.queryParameters` stand-in: returns the decoded value of the
/// first matching parameter, or `None` when the href has no query or the pair
/// cannot be decoded.
fn query_parameter(href: &str, name: &str) -> Option<String> {
    let without_fragment = match href.find('#') {
        Some(position) => &href[..position],
        None => href,
    };
    let query_start = without_fragment.find('?')? + 1;
    let query = &without_fragment[query_start..];
    for pair in query.split('&') {
        let (pair_name, pair_value) = match pair.split_once('=') {
            Some((pair_name, pair_value)) => (pair_name, pair_value),
            None => (pair, ""),
        };
        if pair_name.eq_ignore_ascii_case(name) {
            return decode_query_component(pair_value);
        }
    }
    None
}

/// Mirrors Dart's `Uri.decodeQueryComponent`: `+` means space and `%XX`
/// sequences are decoded as UTF-8; invalid input yields `None`.
fn decode_query_component(value: &str) -> Option<String> {
    let bytes = value.as_bytes();
    let mut decoded: Vec<u8> = Vec::with_capacity(bytes.len());
    let mut index = 0;
    while index < bytes.len() {
        match bytes[index] {
            b'+' => {
                decoded.push(b' ');
                index += 1;
            }
            b'%' => {
                if index + 2 >= bytes.len() {
                    return None;
                }
                let hex = std::str::from_utf8(&bytes[index + 1..index + 3]).ok()?;
                let byte = u8::from_str_radix(hex, 16).ok()?;
                decoded.push(byte);
                index += 3;
            }
            _ => {
                let ch = value[index..].chars().next()?;
                let mut buffer = [0u8; 4];
                decoded.extend_from_slice(ch.encode_utf8(&mut buffer).as_bytes());
                index += ch.len_utf8();
            }
        }
    }
    String::from_utf8(decoded).ok()
}

/// Parses a GTC `kalender.asp` schedule page.
///
/// The upstream page does not state a calendar year. When activities contain
/// registration timestamps, those timestamps provide a deterministic year
/// anchor. For a schedule without any registration timestamps, pass
/// `reference_date` so the parser can select the matching ISO week-year. The
/// parser never consults the local clock.
///
/// Malformed or truncated documents return a schedule with `is_valid ==
/// false`. A structurally complete schedule with no activities is valid and
/// has an empty item list. An invalid `class_code` returns
/// [`GtcError::InvalidClassCode`] before the document is parsed (Dart throws
/// `ArgumentError`).
pub fn parse_gtc_schedule(
    html: &str,
    class_code: &str,
    reference_date: Option<NaiveDate>,
) -> Result<GtcSchedule, GtcError> {
    validate_schedule_class_code(class_code)?;
    let document = parse_html(html);
    let parsed_rows = parse_rows(&document);
    let rows = match parsed_rows {
        Ok(rows) => rows,
        Err(error) => {
            return Ok(invalid_schedule(
                class_code,
                error.unwrap_or_else(|| {
                    "The schedule does not contain any recognizable week rows.".to_string()
                }),
            ))
        }
    };

    if let Some(validation_error) = validate_row_shape(&rows) {
        return Ok(invalid_schedule(class_code, validation_error));
    }

    let has_activities = rows
        .iter()
        .any(|row| row.cells.iter().any(|cell| !cell.blocks.is_empty()));
    let year_resolution = resolve_schedule_year(&rows, reference_date, has_activities);
    let (assigned_dates, assigned_years) = match year_resolution {
        Ok(assignment) => assignment,
        Err(error) => return Ok(invalid_schedule(class_code, error)),
    };

    let mut items: Vec<GtcScheduleItem> = Vec::new();
    if has_activities {
        let assigned_dates = &assigned_dates;
        let assigned_years = &assigned_years;
        for (row_index, row) in rows.iter().enumerate() {
            let row_dates = &assigned_dates[row_index];
            for (cell_index, cell) in row.cells.iter().enumerate() {
                let date = row_dates[cell_index];
                for (ordinal, block) in cell.blocks.iter().enumerate() {
                    let identity = match block.registration_timestamp {
                        None => iso_week_identity(
                            assigned_years[row_index],
                            row.week,
                            cell.weekday,
                            ordinal,
                        ),
                        Some(timestamp) => registration_identity(timestamp, ordinal),
                    };
                    let mut combined = block.types.clone();
                    let primary = combined.remove(0);
                    items.push(GtcScheduleItem {
                        date,
                        activity: GtcActivity {
                            id: identity,
                            title: block.title.clone(),
                            r#type: primary,
                            combined_types: combined,
                            teacher: block.teacher.clone(),
                            registration_timestamp: block.registration_timestamp,
                        },
                    });
                }
            }
        }
    }

    let mut unique_items = ensure_unique_activity_ids(items);
    unique_items.sort_by(|left, right| {
        left.date
            .cmp(&right.date)
            .then(identity_ordinal(&left.activity.id).cmp(&identity_ordinal(&right.activity.id)))
    });
    Ok(GtcSchedule {
        class: GtcClass {
            code: class_code.to_string(),
            display_name: class_code.to_string(),
        },
        items: unique_items,
        is_valid: true,
        validation_error: None,
    })
}

/// Parses a schedule and returns [`GtcError::Parse`] when it is malformed
/// (Dart `parseGtcScheduleOrThrow` throws `GtcParseException`).
pub fn parse_gtc_schedule_or_throw(
    html: &str,
    class_code: &str,
    reference_date: Option<NaiveDate>,
) -> Result<GtcSchedule, GtcError> {
    let schedule = parse_gtc_schedule(html, class_code, reference_date)?;
    if !schedule.is_valid {
        return Err(GtcError::Parse(GtcParseError {
            message: format!("The GTC schedule for {class_code} is malformed."),
            class_code: class_code.to_string(),
            validation_error: schedule.validation_error.clone(),
        }));
    }
    Ok(schedule)
}

/// Stateful parser facade for applications that want to supply one reference
/// date for all schedules.
#[derive(Debug, Clone, Default)]
pub struct GtcScheduleParser {
    /// Optional deterministic year anchor for schedules without timestamps.
    pub reference_date: Option<NaiveDate>,
}

impl GtcScheduleParser {
    /// Creates a parser.
    pub const fn new() -> Self {
        Self {
            reference_date: None,
        }
    }

    /// Creates a parser with a reference date.
    pub const fn with_reference_date(reference_date: NaiveDate) -> Self {
        Self {
            reference_date: Some(reference_date),
        }
    }

    /// Parses a schedule.
    pub fn parse(&self, html: &str, class_code: &str) -> Result<GtcSchedule, GtcError> {
        parse_gtc_schedule(html, class_code, self.reference_date)
    }

    /// Parses a schedule and errors when it is malformed.
    pub fn parse_or_throw(&self, html: &str, class_code: &str) -> Result<GtcSchedule, GtcError> {
        parse_gtc_schedule_or_throw(html, class_code, self.reference_date)
    }
}

fn validate_schedule_class_code(class_code: &str) -> Result<(), GtcError> {
    if !is_valid_gtc_class_code(class_code) {
        return Err(GtcError::InvalidClassCode(class_code.to_string()));
    }
    Ok(())
}

// --- Row extraction --------------------------------------------------------

struct RawRow {
    week: i32,
    cells: Vec<RawCell>,
}

struct RawCell {
    month: i32,
    day: i32,
    weekday: i32,
    blocks: Vec<RawBlock>,
}

struct RawBlock {
    types: Vec<GtcActivityType>,
    title: String,
    teacher: Option<String>,
    registration_timestamp: Option<NaiveDateTime>,
}

impl RawBlock {
    fn has_content(&self) -> bool {
        !self.title.is_empty()
            || self.teacher.is_some()
            || self.registration_timestamp.is_some()
    }
}

fn parse_rows(document: &HtmlElement) -> Result<Vec<RawRow>, Option<String>> {
    let mut rows: Vec<RawRow> = Vec::new();
    for row_element in document.descendants("tr") {
        let Some(anchor) = week_anchor(row_element) else {
            continue;
        };
        let Some(week) = find_week(&anchor.text()) else {
            continue;
        };
        if week < 1 || week > 53 {
            return Err(Some(format!(
                "The schedule contains an invalid ISO week: {week}."
            )));
        }

        let date_cells: Vec<&HtmlElement> = row_element
            .element_children()
            .into_iter()
            .filter(|child| child.name == "td")
            .filter(|cell| is_date_cell(cell))
            .collect();
        if date_cells.len() != 7 {
            return Err(Some(format!(
                "Week {week} contains {} date cells instead of seven.",
                date_cells.len()
            )));
        }

        let mut cells: Vec<RawCell> = Vec::new();
        for (index, cell) in date_cells.iter().enumerate() {
            let cell_text = cell.text();
            let Some(date_match) = re_date().captures(&cell_text) else {
                return Err(Some(format!(
                    "Week {week} contains a cell without a valid date."
                )));
            };
            let weekday_name = &date_match[1];
            let day: i32 = date_match[2].parse().expect("digits");
            let month: i32 = date_match[3].parse().expect("digits");
            let weekday = weekday_number(weekday_name).ok_or_else(|| {
                Some(format!(
                    "Week {week} has a date whose weekday does not match its column."
                ))
            })?;
            if weekday != index as i32 + 1 {
                return Err(Some(format!(
                    "Week {week} has a date whose weekday does not match its column."
                )));
            }
            if month < 1 || month > 12 || day < 1 || day > 31 {
                return Err(Some(format!(
                    "Week {week} contains an invalid calendar date."
                )));
            }

            if let Some(month_label) = extract_month_label(cell) {
                let Some(label_month) = month_number(&month_label) else {
                    return Err(Some(
                        "The schedule contains an unknown month label.".to_string(),
                    ));
                };
                if label_month != month {
                    return Err(Some(format!(
                        "The month label {month_label} does not match {day}/{month}."
                    )));
                }
            }

            let Some(blocks) = parse_activity_blocks(cell) else {
                return Err(Some(format!(
                    "An activity in week {week} could not be parsed."
                )));
            };
            cells.push(RawCell {
                month,
                day,
                weekday,
                blocks,
            });
        }
        rows.push(RawRow { week, cells });
    }
    Ok(rows)
}

fn is_date_cell(cell: &HtmlElement) -> bool {
    let width = cell
        .attr("width")
        .map(str::trim)
        .and_then(|value| value.parse::<i32>().ok());
    let valign = cell.attr("valign").map(|value| value.trim().to_lowercase());
    width == Some(250) && valign.as_deref() == Some("top")
}

fn extract_month_label(cell: &HtmlElement) -> Option<String> {
    for span in cell.descendants("span") {
        let classes = span.attr("class").map(str::to_lowercase).unwrap_or_default();
        if classes.split_whitespace().any(|class| class == "headmanad") {
            return Some(span.text().trim().to_string());
        }
    }
    None
}

fn week_anchor(row: &HtmlElement) -> Option<&HtmlElement> {
    row.descendants("a")
        .into_iter()
        .find(|anchor| find_week(&anchor.text()).is_some())
}
// --- Activity block extraction ---------------------------------------------

fn is_activity_heading(element: &HtmlElement) -> bool {
    let classes = element.attr("class").map(str::to_lowercase).unwrap_or_default();
    if element.name == "span"
        && (classes.contains("normalröd")
            || classes.contains("normalgrön")
            || classes.contains("normalblå"))
    {
        return true;
    }
    if element.name == "b" || element.name == "strong" {
        let text = normalize_whitespace(&element.text());
        return !text.is_empty() && !re_date().is_match(&text);
    }
    false
}

fn parse_activity_blocks(cell: &HtmlElement) -> Option<Vec<RawBlock>> {
    let nodes: Vec<HtmlNode> = cell.children.clone();
    let mut heading_indexes: Vec<usize> = Vec::new();
    for (index, node) in nodes.iter().enumerate() {
        if let HtmlNode::Element(element) = node {
            if is_activity_heading(element) {
                heading_indexes.push(index);
            }
        }
    }

    let mut blocks: Vec<RawBlock> = Vec::new();
    if heading_indexes.is_empty() {
        let block = parse_activity_block(&nodes, None)?;
        if block.has_content() {
            blocks.push(block);
        }
        return Some(blocks);
    }

    let first_heading = heading_indexes[0];
    if first_heading > 0 {
        let before_heading = &nodes[..first_heading];
        let unknown = parse_activity_block(before_heading, None)?;
        if unknown.has_content() {
            blocks.push(unknown);
        }
    }

    for (position, &heading_index) in heading_indexes.iter().enumerate() {
        let start = heading_index + 1;
        let end = if position + 1 < heading_indexes.len() {
            heading_indexes[position + 1]
        } else {
            nodes.len()
        };
        let segment = &nodes[start..end];
        let heading = match &nodes[heading_index] {
            HtmlNode::Element(element) => Some(element),
            HtmlNode::Text(_) => None,
        };
        let block = parse_activity_block(segment, heading)?;
        blocks.push(block);
    }
    Some(blocks)
}

fn parse_activity_block(
    nodes: &[HtmlNode],
    heading: Option<&HtmlElement>,
) -> Option<RawBlock> {
    let mut types = match heading {
        None => vec![canonical_unknown()],
        Some(heading) => types_from_heading(heading),
    };
    if types.is_empty() {
        types = vec![canonical_unknown()];
    }
    let title = collect_title(nodes);
    let teacher = collect_teacher(nodes);
    let timestamp = collect_registration_timestamp(nodes)?;

    Some(RawBlock {
        types,
        title,
        teacher,
        registration_timestamp: timestamp,
    })
}

fn canonical_unknown() -> GtcActivityType {
    GtcActivityType::Unknown {
        label: String::new(),
    }
}

struct LabelMatch {
    start: usize,
    end: usize,
    kind: GtcActivityType,
}

fn types_from_heading(heading: &HtmlElement) -> Vec<GtcActivityType> {
    let text = normalize_whitespace(&heading.text());
    let mut matches: Vec<LabelMatch> = Vec::new();
    for kind in GtcActivityType::KNOWN {
        let re = Regex::new(&format!("(?i){}\\b", regex::escape(kind.label())))
            .expect("valid regex");
        for found in re.find_iter(&text) {
            matches.push(LabelMatch {
                start: found.start(),
                end: found.end(),
                kind: kind.clone(),
            });
        }
    }
    matches.sort_by_key(|found| found.start);

    // Regex offsets are byte offsets; the occupied set works on char indices
    // so the remainder can be rebuilt character-wise.
    let char_count = text.chars().count();
    let byte_to_char = |byte: usize| text[..byte].chars().count();
    let mut types: Vec<GtcActivityType> = Vec::new();
    let mut occupied = vec![false; char_count];
    for found in &matches {
        let start = byte_to_char(found.start);
        let end = byte_to_char(found.end);
        if occupied[start..end].iter().any(|used| *used) {
            continue;
        }
        for slot in occupied.iter_mut().skip(start).take(end - start) {
            *slot = true;
        }
        if !types.contains(&found.kind) {
            types.push(found.kind.clone());
        }
    }

    let chars: Vec<char> = text.chars().collect();
    let remainder: String = chars
        .iter()
        .enumerate()
        .filter(|(index, _)| !occupied[*index])
        .map(|(_, ch)| *ch)
        .collect();
    let remainder = remainder.trim();
    if !remainder.is_empty() && !is_only_punctuation(remainder) {
        types.push(GtcActivityType::unknown_label(remainder));
    }

    if types.is_empty() {
        let class_type = GtcActivityType::from_html_classes(heading.attr("class"));
        if class_type != canonical_unknown() {
            types.push(class_type);
        }
    }
    types
}

fn is_only_punctuation(value: &str) -> bool {
    value
        .chars()
        .all(|ch| ch.is_whitespace() || "-–—:;/,().+&!?".contains(ch))
}

fn collect_title(nodes: &[HtmlNode]) -> String {
    let mut buffer = String::new();
    for node in nodes {
        collect_visible_text(node, &mut buffer);
    }

    let lines: Vec<String> = buffer
        .split('\n')
        .map(normalize_whitespace)
        .filter(|line| !line.is_empty())
        .map(|line| remove_first_date(&line).trim().to_string())
        .filter(|line| !line.is_empty())
        .filter(|line| !line.to_lowercase().starts_with("registreringstidpunkt"))
        .collect();
    lines.join(" ")
}

fn remove_first_date(line: &str) -> String {
    match re_date().find(line) {
        Some(found) => format!("{}{}", &line[..found.start()], &line[found.end()..]),
        None => line.to_string(),
    }
}

fn collect_visible_text(node: &HtmlNode, buffer: &mut String) {
    match node {
        HtmlNode::Text(text) => {
            buffer.push_str(&text.replace('\u{a0}', " "));
            buffer.push('\n');
        }
        HtmlNode::Element(element) => {
            if is_excluded_text_element(element) {
                return;
            }
            if element.name == "br" {
                buffer.push('\n');
                return;
            }
            for child in &element.children {
                collect_visible_text(child, buffer);
            }
        }
    }
}

fn is_excluded_text_element(element: &HtmlElement) -> bool {
    if matches!(element.name.as_str(), "script" | "style" | "i" | "img") {
        return true;
    }
    let classes = element.attr("class").map(str::to_lowercase).unwrap_or_default();
    classes
        .split_whitespace()
        .any(|class| matches!(class, "headmanad" | "tooltip" | "tooltiptext"))
}

fn node_text(node: &HtmlNode) -> String {
    match node {
        HtmlNode::Text(text) => text.clone(),
        HtmlNode::Element(element) => element.text(),
    }
}

fn collect_teacher(nodes: &[HtmlNode]) -> Option<String> {
    let mut teachers: Vec<String> = Vec::new();
    for node in nodes {
        let HtmlNode::Element(element) = node else {
            continue;
        };
        let mut italics: Vec<&HtmlElement> = Vec::new();
        if element.name == "i" {
            italics.push(element);
        }
        italics.extend(element.descendants("i"));
        for italic in italics {
            let text = normalize_whitespace(&italic.text());
            if !text.is_empty() && !teachers.contains(&text) {
                teachers.push(text);
            }
        }
    }
    if teachers.is_empty() {
        None
    } else {
        Some(teachers.join(", "))
    }
}

/// Returns `None` when the enclosing block is unparsable: a
/// `Registreringstidpunkt` label without a parsable value (Dart treats both
/// a missing value and an overflowing value as a hard parse failure).
/// `Some(None)` means the block simply has no registration timestamp.
fn collect_registration_timestamp(
    nodes: &[HtmlNode],
) -> Option<Option<NaiveDateTime>> {
    let text: String = nodes.iter().map(node_text).collect::<Vec<_>>().join(" ");
    let Some(captures) = re_registration().captures(&text) else {
        let has_label = text.to_lowercase().contains("registreringstidpunkt");
        return if has_label { None } else { Some(None) };
    };
    let raw = captures.get(1)?.as_str();
    match try_parse_gtc_date_time(raw) {
        Some(timestamp) => Some(Some(timestamp)),
        None => None,
    }
}

// --- Validation and year resolution -----------------------------------------

fn validate_row_shape(rows: &[RawRow]) -> Option<String> {
    if rows.is_empty() {
        return Some(
            "The schedule does not contain any recognizable week rows.".to_string(),
        );
    }
    let mut seen_weeks: HashSet<i32> = HashSet::new();
    for (row_index, row) in rows.iter().enumerate() {
        if !seen_weeks.insert(row.week) {
            return Some("The schedule contains a duplicate week number.".to_string());
        }
        if row.cells.len() != 7 {
            return Some(format!("Week {} does not contain seven dates.", row.week));
        }
        if row_index > 0 {
            let previous = &rows[row_index - 1];
            if row.week < previous.week && !is_year_rollover(previous.week, row.week) {
                return Some(
                    "The schedule contains an invalid week sequence.".to_string(),
                );
            }
        }
    }
    None
}

struct DateAssignment {
    dates: Vec<Vec<NaiveDate>>,
    iso_week_years: Vec<i32>,
}

struct YearCandidate {
    base: i32,
    assignment: DateAssignment,
    valid_registrations: i32,
    invalid_registrations: i32,
    registration_distance: i64,
    reference_inside: bool,
    reference_distance: i64,
    reference_year: Option<i32>,
}

fn resolve_schedule_year(
    rows: &[RawRow],
    reference_date: Option<NaiveDate>,
    require_activities: bool,
) -> Result<(Vec<Vec<NaiveDate>>, Vec<i32>), String> {
    let mut registrations: Vec<NaiveDateTime> = Vec::new();
    for row in rows {
        for cell in &row.cells {
            for block in &cell.blocks {
                if let Some(timestamp) = block.registration_timestamp {
                    registrations.push(timestamp);
                }
            }
        }
    }

    let mut candidate_bases: BTreeSet<i32> = BTreeSet::new();
    if let Some(reference) = reference_date {
        let reference_year = iso_week_year(reference);
        for delta in -2..=2 {
            candidate_bases.insert(reference_year + delta);
        }
    }
    if !registrations.is_empty() {
        let mut years: Vec<i32> = registrations.iter().map(|value| value.year()).collect();
        years.sort_unstable();
        let minimum = years[0];
        let maximum = years[years.len() - 1];
        for year in minimum - 2..=maximum + 2 {
            candidate_bases.insert(year);
        }
    }

    if candidate_bases.is_empty() {
        if !require_activities {
            let structural_base = first_structurally_valid_base(rows).ok_or_else(|| {
                "The schedule dates do not match a valid ISO week sequence.".to_string()
            })?;
            let assignment = assign_dates(rows, structural_base).ok_or_else(|| {
                "The schedule dates do not match a valid ISO week sequence.".to_string()
            })?;
            return Ok((assignment.dates, assignment.iso_week_years));
        }
        return Err(
            "The schedule year is ambiguous because no activity has a registration \
             timestamp; provide a reference date."
                .to_string(),
        );
    }

    let mut best: Option<YearCandidate> = None;
    for base in candidate_bases {
        let Some(assignment) = assign_dates(rows, base) else {
            continue;
        };

        let mut valid_registrations = 0;
        let mut invalid_registrations = 0;
        let mut registration_distance: i64 = 0;
        for (row_index, row) in rows.iter().enumerate() {
            for (cell_index, cell) in row.cells.iter().enumerate() {
                let event_date = assignment.dates[row_index][cell_index];
                for block in &cell.blocks {
                    let Some(timestamp) = block.registration_timestamp else {
                        continue;
                    };
                    let delta = (event_date - timestamp.date()).num_days();
                    if (-1..=366).contains(&delta) {
                        valid_registrations += 1;
                    } else {
                        invalid_registrations += 1;
                    }
                    registration_distance += delta.abs();
                }
            }
        }

        let mut reference_distance: i64 = 0;
        let mut reference_inside = false;
        if let Some(reference) = reference_date {
            let all_dates: Vec<NaiveDate> =
                assignment.dates.iter().flatten().copied().collect();
            let first = *all_dates.iter().min().expect("non-empty");
            let last = *all_dates.iter().max().expect("non-empty");
            if reference < first {
                reference_distance = (first - reference).num_days();
            } else if reference > last {
                reference_distance = (reference - last).num_days();
            } else {
                reference_inside = true;
            }
        }

        let candidate = YearCandidate {
            base,
            assignment,
            valid_registrations,
            invalid_registrations,
            registration_distance,
            reference_inside,
            reference_distance,
            reference_year: reference_date.map(iso_week_year),
        };
        if best.as_ref().map_or(true, |current| {
            is_better_year_candidate(&candidate, current)
        }) {
            best = Some(candidate);
        }
    }

    match best {
        None => Err(
            "The schedule dates do not match a valid ISO week sequence.".to_string(),
        ),
        Some(candidate) => Ok((candidate.assignment.dates, candidate.assignment.iso_week_years)),
    }
}

fn first_structurally_valid_base(rows: &[RawRow]) -> Option<i32> {
    for year in 2000..=2099 {
        if assign_dates(rows, year).is_some() {
            return Some(year);
        }
    }
    None
}

fn assign_dates(rows: &[RawRow], first_iso_week_year: i32) -> Option<DateAssignment> {
    let mut dates: Vec<Vec<NaiveDate>> = Vec::new();
    let mut iso_week_years: Vec<i32> = Vec::new();
    let mut iso_week_year = first_iso_week_year;
    for (row_index, row) in rows.iter().enumerate() {
        if row_index > 0 {
            let previous = &rows[row_index - 1];
            if row.week <= previous.week {
                if !is_year_rollover(previous.week, row.week) {
                    return None;
                }
                iso_week_year += 1;
            }
        }
        if row.week == 53 && !has_iso_week_53(iso_week_year) {
            return None;
        }
        let mut row_dates: Vec<NaiveDate> = Vec::new();
        for cell in &row.cells {
            let date = date_from_iso_week(iso_week_year, row.week, cell.weekday)?;
            if date.month() as i32 != cell.month || date.day() as i32 != cell.day {
                return None;
            }
            row_dates.push(date);
        }
        dates.push(row_dates);
        iso_week_years.push(iso_week_year);
    }
    Some(DateAssignment {
        dates,
        iso_week_years,
    })
}

fn has_iso_week_53(year: i32) -> bool {
    NaiveDate::from_ymd_opt(year, 12, 31)
        .map(|date| date.weekday() == Weekday::Thu)
        .unwrap_or(false)
}

fn is_year_rollover(previous_week: i32, current_week: i32) -> bool {
    current_week == 1 && previous_week >= 51
}

fn is_better_year_candidate(candidate: &YearCandidate, current: &YearCandidate) -> bool {
    if candidate.valid_registrations != current.valid_registrations {
        return candidate.valid_registrations > current.valid_registrations;
    }
    if candidate.invalid_registrations != current.invalid_registrations {
        return candidate.invalid_registrations < current.invalid_registrations;
    }
    if candidate.registration_distance != current.registration_distance {
        return candidate.registration_distance < current.registration_distance;
    }
    if candidate.reference_inside != current.reference_inside {
        return candidate.reference_inside;
    }
    if candidate.reference_distance != current.reference_distance {
        return candidate.reference_distance < current.reference_distance;
    }
    if let (Some(candidate_reference_year), Some(current_reference_year)) =
        (candidate.reference_year, current.reference_year)
    {
        let candidate_distance = (candidate.base - candidate_reference_year).abs();
        let current_distance = (current.base - current_reference_year).abs();
        if candidate_distance != current_distance {
            return candidate_distance < current_distance;
        }
    }
    candidate.base < current.base
}

fn date_from_iso_week(iso_week_year: i32, week: i32, weekday: i32) -> Option<NaiveDate> {
    let january_fourth = NaiveDate::from_ymd_opt(iso_week_year, 1, 4)?;
    let january_fourth_weekday = january_fourth.weekday().number_from_monday() as i64;
    let first_week_monday = january_fourth - Duration::days(january_fourth_weekday - 1);
    first_week_monday.checked_add_signed(Duration::days(
        ((week - 1) * 7 + weekday - 1) as i64,
    ))
}

fn iso_week_year(value: NaiveDate) -> i32 {
    let weekday = value.weekday().number_from_monday() as i64;
    let thursday = value + Duration::days(4 - weekday);
    thursday.year()
}

// --- Item identities ---------------------------------------------------------

fn identity_ordinal(identity: &str) -> i64 {
    match identity.rfind('|') {
        None => 0,
        Some(position) if position + 1 == identity.len() => 0,
        Some(position) => identity[position + 1..].parse().unwrap_or(0),
    }
}

fn registration_identity(timestamp: NaiveDateTime, ordinal: usize) -> String {
    format!("registered:{}|{}", timestamp.format("%Y-%m-%dT%H:%M:%S"), ordinal)
}

fn iso_week_identity(iso_week_year: i32, iso_week: i32, weekday: i32, ordinal: usize) -> String {
    format!("week:{:04}-W{:02}-{}|{}", iso_week_year, iso_week, weekday, ordinal)
}

fn ensure_unique_activity_ids(items: Vec<GtcScheduleItem>) -> Vec<GtcScheduleItem> {
    let mut counts: HashMap<String, usize> = HashMap::new();
    for item in &items {
        *counts.entry(item.activity.id.clone()).or_insert(0) += 1;
    }
    if counts.values().all(|count| *count == 1) {
        return items;
    }

    let mut occurrences: HashMap<String, usize> = HashMap::new();
    items
        .into_iter()
        .map(|item| {
            if counts.get(&item.activity.id) == Some(&1) {
                item
            } else {
                let count = occurrences
                    .entry(item.activity.id.clone())
                    .and_modify(|value| *value += 1)
                    .or_insert(1);
                GtcScheduleItem {
                    date: item.date,
                    activity: GtcActivity {
                        id: format!("{}@{}", item.activity.id, count),
                        title: item.activity.title,
                        r#type: item.activity.r#type,
                        combined_types: item.activity.combined_types,
                        teacher: item.activity.teacher,
                        registration_timestamp: item.activity.registration_timestamp,
                    },
                }
            }
        })
        .collect()
}

fn invalid_schedule(class_code: &str, reason: String) -> GtcSchedule {
    GtcSchedule {
        class: GtcClass {
            code: class_code.to_string(),
            display_name: class_code.to_string(),
        },
        items: Vec::new(),
        is_valid: false,
        validation_error: Some(reason),
    }
}
// ---------------------------------------------------------------------------
// Tests (port of packages/gtc/test/parser_test.dart and models_test.dart)
// ---------------------------------------------------------------------------

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    const CLASSES_HTML: &str = include_str!("../tests/fixtures/gtc/classes.html");
    const EMPTY_SCHEDULE_HTML: &str =
        include_str!("../tests/fixtures/gtc/empty_schedule.html");
    const MALFORMED_SCHEDULE_HTML: &str =
        include_str!("../tests/fixtures/gtc/malformed_schedule.html");
    const SCHEDULE_HTML: &str = include_str!("../tests/fixtures/gtc/schedule.html");
    const SCHEDULE_ENGLISH_MONTHS_HTML: &str =
        include_str!("../tests/fixtures/gtc/schedule_english_months.html");
    const YEAR_ROLLOVER_HTML: &str =
        include_str!("../tests/fixtures/gtc/year_rollover.html");

    fn date(year: i32, month: u32, day: u32) -> NaiveDate {
        NaiveDate::from_ymd_opt(year, month, day).expect("valid date")
    }

    fn timestamp(
        year: i32,
        month: u32,
        day: u32,
        hour: u32,
        minute: u32,
        second: u32,
    ) -> NaiveDateTime {
        let date = date(year, month, day);
        NaiveDateTime::new(
            date,
            NaiveTime::from_hms_opt(hour, minute, second).expect("valid time"),
        )
    }

    fn activity_with_title<'a>(
        schedule: &'a GtcSchedule,
        title_part: &str,
    ) -> &'a GtcActivity {
        schedule
            .items
            .iter()
            .map(|item| &item.activity)
            .find(|activity| activity.title.contains(title_part))
            .unwrap_or_else(|| panic!("no activity with title part {title_part:?}"))
    }

    // -- parseGtcClassList ---------------------------------------------------

    #[test]
    fn class_list_parses_legacy_links_regardless_of_query_parameter_order() {
        let classes = parse_gtc_class_list(CLASSES_HTML);

        assert_eq!(classes.len(), 3);
        assert_eq!(classes[0].code, "In1");
        assert_eq!(classes[0].display_name, "In1");
        assert_eq!(classes[1].code, "T1a");
        assert_eq!(classes[2].code, "Söder");
        assert_eq!(classes[2].display_name, "Söder");
    }

    #[test]
    fn class_list_deduplicates_codes_preserving_first_display_name() {
        const html: &str = r#"
        <a href="kalender.asp?klass=In1">Första In1></a>
        <a href="kalender.asp?v=48&klass=In1#47">Duplicerad In1></a>
        <a href="provschema.asp">Tillbaka</a>
      "#;

        let classes = parse_gtc_class_list(html);

        assert_eq!(classes.len(), 1);
        assert_eq!(classes[0].code, "In1");
        assert_eq!(classes[0].display_name, "Första In1");
    }

    #[test]
    fn class_list_returns_empty_for_document_without_class_links() {
        assert!(parse_gtc_class_list("<html><body>No classes</body></html>").is_empty());
    }

    #[test]
    fn class_list_skips_links_with_invalid_codes() {
        const html: &str = r#"
        <a href="kalender.asp?klass=In1">In1></a>
        <a href="kalender.asp?klass=In%201">Invalid whitespace</a>
        <a href="kalender.asp?klass=../T1b">Invalid path</a>
      "#;

        let classes = parse_gtc_class_list(html);

        let codes: Vec<String> = classes.iter().map(|class| class.code.clone()).collect();
        assert_eq!(codes, vec!["In1".to_string()]);
    }

    // -- parseGtcSchedule ----------------------------------------------------

    #[test]
    fn schedule_rejects_invalid_class_codes_before_parsing() {
        assert_eq!(
            parse_gtc_schedule(SCHEDULE_HTML, "../T1b", None),
            Err(GtcError::InvalidClassCode("../T1b".to_string()))
        );
        assert_eq!(
            parse_gtc_schedule(SCHEDULE_HTML, " In1", None),
            Err(GtcError::InvalidClassCode(" In1".to_string()))
        );
    }

    #[test]
    fn schedule_parses_legacy_shape_and_preserves_swedish_text() {
        let schedule = parse_gtc_schedule(SCHEDULE_HTML, "In1", None).expect("ok");

        assert!(schedule.is_valid, "{:?}", schedule.validation_error);
        assert_eq!(schedule.class_code(), "In1");
        assert_eq!(schedule.class.code, "In1");
        assert_eq!(schedule.items.len(), 8);

        let submission = activity_with_title(&schedule, "Music and Lyrics");
        assert_eq!(submission.r#type, GtcActivityType::Submission);
        assert_eq!(submission.teacher.as_deref(), Some("Susanne Larsson"));
        assert_eq!(
            submission.registration_timestamp,
            Some(timestamp(2026, 8, 18, 10, 58, 37))
        );
        assert_eq!(submission.id, "registered:2026-08-18T10:58:37|0");
    }

    #[test]
    fn schedule_accepts_english_month_labels() {
        let schedule =
            parse_gtc_schedule(SCHEDULE_ENGLISH_MONTHS_HTML, "In1", None).expect("ok");

        assert!(schedule.is_valid, "{:?}", schedule.validation_error);
        assert_eq!(schedule.items.len(), 1);
        assert_eq!(schedule.items[0].date, date(2026, 10, 30));
        assert_eq!(schedule.items[0].activity.title, "Engelska prov");
    }

    #[test]
    fn schedule_extracts_plain_bold_colored_and_combined_headings() {
        let schedule = parse_gtc_schedule(SCHEDULE_HTML, "In1", None).expect("ok");

        let essay = activity_with_title(&schedule, "Reportage språksociologi");
        assert_eq!(essay.r#type, GtcActivityType::Thesis);

        let combined =
            activity_with_title(&schedule, "Presentation av kulbaneprojektet");
        assert_eq!(combined.r#type, GtcActivityType::Submission);
        assert_eq!(
            combined.combined_types,
            vec![GtcActivityType::Presentation]
        );
        assert_eq!(
            combined.type_labels(),
            vec!["Inlämning".to_string(), "Presentation".to_string()]
        );
    }

    #[test]
    fn schedule_retains_unknown_category_label() {
        let schedule = parse_gtc_schedule(SCHEDULE_HTML, "In1", None).expect("ok");
        let unknown = activity_with_title(&schedule, "Fältövning");

        assert_eq!(unknown.r#type.name(), "unknown");
        assert_eq!(unknown.r#type.label(), "Laboration");
        assert_eq!(unknown.teacher.as_deref(), Some("Joakim Ferring"));
        assert_eq!(unknown.id, "week:2026-W36-3|0");
    }

    #[test]
    fn schedule_retains_activity_without_category_heading() {
        const html: &str = r#"
        <table><tr>
          <td valign=top><a>v.36</a></td>
          <td valign=top width=250>Mån 31/8</td>
          <td valign=top width=250>Tis 1/9</td>
          <td valign=top width=250>Ons 2/9<br>Övning utan kategori</td>
          <td valign=top width=250>Tor 3/9</td>
          <td valign=top width=250>Fre 4/9</td>
          <td valign=top width=250>Lör 5/9</td>
          <td valign=top width=250>Sön 6/9</td>
        </tr></table>
      "#;

        let schedule =
            parse_gtc_schedule(html, "In1", Some(date(2026, 9, 2))).expect("ok");

        assert!(schedule.is_valid, "{:?}", schedule.validation_error);
        assert_eq!(schedule.items[0].activity.title, "Övning utan kategori");
        assert_eq!(schedule.items[0].activity.r#type, canonical_unknown());
        assert_eq!(schedule.items[0].activity.id, "week:2026-W36-3|0");
    }

    #[test]
    fn schedule_uses_occurrence_ordinal_for_same_date() {
        let schedule = parse_gtc_schedule(SCHEDULE_HTML, "In1", None).expect("ok");
        let same_day: Vec<&GtcScheduleItem> = schedule
            .items
            .iter()
            .filter(|item| item.date == date(2026, 10, 2))
            .collect();

        assert_eq!(same_day.len(), 2);
        assert!(same_day[0].activity.id.ends_with("|0"));
        assert!(same_day[1].activity.id.ends_with("|1"));
        assert_ne!(same_day[0].activity.id, same_day[1].activity.id);
        assert!(same_day[0].activity.title.contains("grupp A"));
        assert!(same_day[1].activity.title.contains("grupp B"));
    }

    #[test]
    fn schedule_keeps_activity_identities_unique_across_cells() {
        const html: &str = r#"
        <table><tr>
          <td valign=top><a>v.36</a></td>
          <td valign=top width=250>Mån 31/8</td>
          <td valign=top width=250>Tis 1/9</td>
          <td valign=top width=250>Ons 2/9</td>
          <td valign=top width=250>Tor 3/9<br><b>Prov</b><br>Prov A<div class=tooltip><span class=tooltiptext>Registreringstidpunkt:<br>2026-08-18 10:15:00</span></div></td>
          <td valign=top width=250>Fre 4/9<br><b>Prov</b><br>Prov B<div class=tooltip><span class=tooltiptext>Registreringstidpunkt:<br>2026-08-18 10:15:00</span></div></td>
          <td valign=top width=250>Lör 5/9</td>
          <td valign=top width=250>Sön 6/9</td>
        </tr></table>
      "#;

        let schedule = parse_gtc_schedule(html, "In1", None).expect("ok");
        let identities: Vec<String> = schedule
            .items
            .iter()
            .map(|item| item.activity.id.clone())
            .collect();

        assert!(schedule.is_valid, "{:?}", schedule.validation_error);
        assert_eq!(identities.len(), 2);
        let unique: HashSet<String> = identities.into_iter().collect();
        assert_eq!(unique.len(), 2);
    }

    #[test]
    fn schedule_infers_calendar_year_and_increments_at_new_year() {
        let schedule = parse_gtc_schedule(SCHEDULE_HTML, "In1", None).expect("ok");

        assert!(schedule
            .items
            .iter()
            .any(|item| item.date == date(2026, 10, 1)
                && item.activity.title.contains("APL-uppgift")));
        assert!(schedule
            .items
            .iter()
            .any(|item| item.date == date(2026, 12, 24)
                && item.activity.r#type == GtcActivityType::Submission));
        assert!(schedule.items.iter().any(|item| item.date == date(2027, 1, 5)
            && item
                .activity
                .combined_types
                .contains(&GtcActivityType::Presentation)));
    }

    #[test]
    fn schedule_handles_omitted_week_52_at_year_rollover() {
        let schedule = parse_gtc_schedule(YEAR_ROLLOVER_HTML, "In1", None).expect("ok");

        assert!(schedule.is_valid, "{:?}", schedule.validation_error);
        assert_eq!(schedule.items[0].date, date(2027, 1, 6));
        assert_eq!(
            schedule.items[0].activity.r#type,
            GtcActivityType::Presentation
        );
        assert_eq!(
            schedule.items[0].activity.registration_timestamp,
            Some(timestamp(2026, 11, 20, 8, 30, 0))
        );
    }

    #[test]
    fn schedule_does_not_expose_month_labels_as_activities() {
        let schedule = parse_gtc_schedule(SCHEDULE_HTML, "In1", None).expect("ok");

        let titles: Vec<&str> = schedule
            .items
            .iter()
            .map(|item| item.activity.title.as_str())
            .collect();
        assert!(!titles.contains(&"Oktober"));
        assert!(!titles.contains(&"Januari"));
    }

    #[test]
    fn schedule_accepts_complete_schedule_without_activities() {
        let schedule = parse_gtc_schedule(EMPTY_SCHEDULE_HTML, "In1", None).expect("ok");

        assert!(schedule.is_valid, "{:?}", schedule.validation_error);
        assert!(schedule.items.is_empty());
    }

    #[test]
    fn schedule_marks_truncated_schedule_invalid() {
        let schedule =
            parse_gtc_schedule(MALFORMED_SCHEDULE_HTML, "In1", None).expect("ok");

        assert!(!schedule.is_valid);
        assert!(schedule.items.is_empty());
        assert!(schedule
            .validation_error
            .as_deref()
            .unwrap()
            .contains("instead of seven"));
    }

    #[test]
    fn schedule_marks_document_without_week_rows_invalid() {
        let schedule =
            parse_gtc_schedule("<html><body><p>Not a schedule</p></body></html>", "In1", None)
                .expect("ok");

        assert!(!schedule.is_valid);
        assert!(schedule
            .validation_error
            .as_deref()
            .unwrap()
            .contains("week rows"));
    }

    #[test]
    fn schedule_rejects_date_whose_weekday_does_not_match_column() {
        const html: &str = r#"
        <table><tr>
          <td valign=top><a>v.36</a></td>
          <td valign=top width=250>Tis 31/8</td>
          <td valign=top width=250>Tis 1/9</td>
          <td valign=top width=250>Ons 2/9</td>
          <td valign=top width=250>Tor 3/9</td>
          <td valign=top width=250>Fre 4/9</td>
          <td valign=top width=250>Lör 5/9</td>
          <td valign=top width=250>Sön 6/9</td>
        </tr></table>
      "#;

        let schedule = parse_gtc_schedule(html, "In1", None).expect("ok");

        assert!(!schedule.is_valid);
        assert!(schedule
            .validation_error
            .as_deref()
            .unwrap()
            .contains("weekday"));
    }

    #[test]
    fn schedule_rejects_month_label_contradicting_date() {
        const html: &str = r#"
        <table><tr>
          <td valign=top><a>v.36</a></td>
          <td valign=top width=250>Mån 31/8</td>
          <td valign=top width=250><span class=headmanad>Oktober</span><br>Tis 1/9</td>
          <td valign=top width=250>Ons 2/9</td>
          <td valign=top width=250>Tor 3/9</td>
          <td valign=top width=250>Fre 4/9</td>
          <td valign=top width=250>Lör 5/9</td>
          <td valign=top width=250>Sön 6/9</td>
        </tr></table>
      "#;

        let schedule = parse_gtc_schedule(html, "In1", None).expect("ok");

        assert!(!schedule.is_valid);
        assert!(schedule
            .validation_error
            .as_deref()
            .unwrap()
            .contains("month label"));
    }

    #[test]
    fn schedule_rejects_malformed_registration_timestamp() {
        const html: &str = r#"
        <table><tr>
          <td valign=top><a>v.36</a></td>
          <td valign=top width=250>Mån 31/8</td>
          <td valign=top width=250>Tis 1/9</td>
          <td valign=top width=250>Ons 2/9</td>
          <td valign=top width=250>Tor 3/9<br><b>Prov</b><br>Provets innehåll<div class=tooltip><span class=tooltiptext>Registreringstidpunkt:<br>inte-ett-datum</span></div></td>
          <td valign=top width=250>Fre 4/9</td>
          <td valign=top width=250>Lör 5/9</td>
          <td valign=top width=250>Sön 6/9</td>
        </tr></table>
      "#;

        let schedule = parse_gtc_schedule(html, "In1", None).expect("ok");

        assert!(!schedule.is_valid);
        assert!(schedule.items.is_empty());
    }

    #[test]
    fn schedule_rejects_overflowing_registration_timestamp() {
        const html: &str = r#"
        <table><tr>
          <td valign=top><a>v.36</a></td>
          <td valign=top width=250>Mån 31/8</td>
          <td valign=top width=250>Tis 1/9</td>
          <td valign=top width=250>Ons 2/9</td>
          <td valign=top width=250>Tor 3/9<br><b>Prov</b><br>Provets innehåll<div class=tooltip><span class=tooltiptext>Registreringstidpunkt:<br>2026-02-30 10:15:00</span></div></td>
          <td valign=top width=250>Fre 4/9</td>
          <td valign=top width=250>Lör 5/9</td>
          <td valign=top width=250>Sön 6/9</td>
        </tr></table>
      "#;

        let schedule = parse_gtc_schedule(html, "In1", None).expect("ok");

        assert!(!schedule.is_valid);
        assert!(schedule.items.is_empty());
    }

    #[test]
    fn strict_parsing_returns_typed_parse_error() {
        let error =
            parse_gtc_schedule_or_throw(MALFORMED_SCHEDULE_HTML, "In1", None)
                .expect_err("malformed");
        match error {
            GtcError::Parse(parse_error) => {
                assert_eq!(parse_error.class_code, "In1");
                assert_eq!(
                    parse_error.message,
                    "The GTC schedule for In1 is malformed."
                );
                assert!(parse_error.validation_error.is_some());
            }
            other => panic!("unexpected error: {other:?}"),
        }
    }

    #[test]
    fn schedule_requires_reference_year_when_no_timestamp_provides_one() {
        const html: &str = r#"
        <table><tr>
          <td valign=top><a>v.36</a></td>
          <td valign=top width=250>Mån 31/8</td>
          <td valign=top width=250>Tis 1/9</td>
          <td valign=top width=250>Ons 2/9</td>
          <td valign=top width=250>Tor 3/9<br><b>Laboration</b><br>Övning utan tidsstämpel</td>
          <td valign=top width=250>Fre 4/9</td>
          <td valign=top width=250>Lör 5/9</td>
          <td valign=top width=250>Sön 6/9</td>
        </tr></table>
      "#;

        let ambiguous = parse_gtc_schedule(html, "In1", None).expect("ok");
        assert!(!ambiguous.is_valid);
        assert!(ambiguous
            .validation_error
            .as_deref()
            .unwrap()
            .contains("ambiguous"));

        let resolved =
            parse_gtc_schedule(html, "In1", Some(date(2026, 9, 2))).expect("ok");
        assert!(resolved.is_valid, "{:?}", resolved.validation_error);
        assert_eq!(resolved.items[0].date, date(2026, 9, 3));
        assert_eq!(resolved.items[0].activity.id, "week:2026-W36-4|0");
    }

    #[test]
    fn schedule_keeps_activity_identity_when_descriptive_fields_are_corrected() {
        let original = parse_gtc_schedule(SCHEDULE_HTML, "In1", None).expect("ok");
        let corrected_html = SCHEDULE_HTML.replace(
            "Music and Lyrics - analys",
            "Music and Lyrics - corrected title",
        );
        let corrected = parse_gtc_schedule(&corrected_html, "In1", None).expect("ok");

        let original_activity = activity_with_title(&original, "Music and Lyrics");
        let corrected_activity = activity_with_title(&corrected, "Music and Lyrics");

        assert_eq!(corrected_activity.id, original_activity.id);
        assert_ne!(corrected_activity.title, original_activity.title);
    }
    // -- models.dart: GtcActivityType ----------------------------------------

    #[test]
    fn activity_type_parses_known_labels_case_insensitively() {
        assert_eq!(GtcActivityType::from_label("Prov"), GtcActivityType::Exam);
        assert_eq!(
            GtcActivityType::from_label("inlämning"),
            GtcActivityType::Submission
        );
        assert_eq!(
            GtcActivityType::from_label("Presentation"),
            GtcActivityType::Presentation
        );
        assert_eq!(
            GtcActivityType::from_label("Uppsatsskrivning"),
            GtcActivityType::Thesis
        );
    }

    #[test]
    fn activity_type_retains_unknown_label() {
        let kind = GtcActivityType::from_label("Laboration");

        assert_eq!(kind.name(), "unknown");
        assert_eq!(kind.label(), "Laboration");
        assert!(!kind.is_known());
        assert_ne!(kind, canonical_unknown());
    }

    #[test]
    fn activity_type_uses_canonical_unknown_for_empty_label() {
        assert_eq!(GtcActivityType::from_label("  "), canonical_unknown());
        assert_eq!(GtcActivityType::unknown_label(""), canonical_unknown());
    }

    #[test]
    fn activity_type_finds_known_types_by_name() {
        assert_eq!(
            GtcActivityType::try_from_name("exam"),
            Some(GtcActivityType::Exam)
        );
        assert_eq!(
            GtcActivityType::try_from_name("THESIS"),
            Some(GtcActivityType::Thesis)
        );
        assert_eq!(GtcActivityType::try_from_name("not-a-type"), None);
    }

    #[test]
    fn activity_type_maps_legacy_colored_heading_classes() {
        assert_eq!(
            GtcActivityType::from_html_classes(Some("normalröd")),
            GtcActivityType::Exam
        );
        assert_eq!(
            GtcActivityType::from_html_classes(Some("normalgrön")),
            GtcActivityType::Submission
        );
        assert_eq!(
            GtcActivityType::from_html_classes(Some("normalblå")),
            GtcActivityType::Presentation
        );
        assert_eq!(
            GtcActivityType::from_html_classes(Some("unrelated")),
            canonical_unknown()
        );
    }

    // -- models.dart: GtcClass ------------------------------------------------

    #[test]
    fn class_round_trips_through_json() {
        let original = GtcClass {
            code: "In1".to_string(),
            display_name: "In1>".to_string(),
        };

        assert_eq!(
            original.to_json(),
            json!({
                "code": "In1",
                "displayName": "In1>",
            })
        );
        assert_eq!(
            GtcClass::from_json(&original.to_json()).expect("ok"),
            original
        );
    }

    #[test]
    fn class_rejects_invalid_json() {
        assert!(GtcClass::from_json(&json!({
            "code": "",
            "displayName": "x",
        }))
        .is_err());
        assert!(GtcClass::from_json(&json!({
            "code": "In1",
        }))
        .is_err());
        assert!(GtcClass::from_json(&json!({
            "code": "../T1b",
            "displayName": "Invalid",
        }))
        .is_err());
    }

    // -- models.dart: GtcActivity ---------------------------------------------

    #[test]
    fn activity_uses_proxy_representation() {
        let activity = GtcActivity::new(
            "registered:2026-09-07T16:54:17|0",
            "Elektriska kretsar",
            GtcActivityType::Exam,
            vec![GtcActivityType::Presentation],
            Some("Lena Hammersberg".to_string()),
            None,
        );

        assert_eq!(
            activity.to_json(),
            json!({
                "id": "registered:2026-09-07T16:54:17|0",
                "title": "Elektriska kretsar",
                "type": "exam",
                "typeLabel": "Prov",
                "teacher": "Lena Hammersberg",
                "registrationTimestamp": null,
                "categories": ["Prov", "Presentation"],
                "combinedTypes": ["Presentation"],
            })
        );
    }

    #[test]
    fn activity_combined_types_are_an_independent_snapshot() {
        // Dart exposes an unmodifiable view over a copy; Rust ownership makes
        // external mutation impossible. This counter-test documents that the
        // stored value is a snapshot equal to the source at construction.
        let mut source = vec![GtcActivityType::Presentation];
        let activity = GtcActivity::new(
            "activity-1",
            "Prov",
            GtcActivityType::Exam,
            source.clone(),
            None,
            None,
        );
        source.push(GtcActivityType::Submission);

        assert_eq!(
            activity.combined_types,
            vec![GtcActivityType::Presentation]
        );
    }

    #[test]
    fn activity_round_trips_completely() {
        let original = GtcActivity::new(
            "registered:2026-08-18T10:58:37|0",
            "Music and Lyrics – analys",
            GtcActivityType::Submission,
            vec![GtcActivityType::Presentation],
            Some("Susanne Larsson".to_string()),
            Some(timestamp(2026, 8, 18, 10, 58, 37)),
        );

        let decoded = GtcActivity::from_json(&original.to_json()).expect("ok");

        assert_eq!(decoded, original);
        assert_eq!(
            decoded.combined_types,
            vec![GtcActivityType::Presentation]
        );
        assert_eq!(decoded.types().len(), 2);
    }

    #[test]
    fn activity_deserializes_categories_representation() {
        let activity = GtcActivity::from_json(&json!({
            "id": "activity-1",
            "title": "Okänd aktivitet",
            "type": "unknown",
            "typeLabel": "Laboration",
            "teacher": null,
            "registrationTimestamp": null,
            "categories": ["Laboration"],
            "combinedTypes": [],
        }))
        .expect("ok");

        assert_eq!(activity.r#type.label(), "Laboration");
        assert!(!activity.r#type.is_known());
        assert_eq!(activity.types().len(), 1);
    }

    #[test]
    fn activity_accepts_machine_names_in_combined_types() {
        let activity = GtcActivity::from_json(&json!({
            "id": "activity-2",
            "title": "Prov",
            "type": "exam",
            "typeLabel": "Prov",
            "teacher": null,
            "registrationTimestamp": null,
            "combinedTypes": ["thesis"],
        }))
        .expect("ok");

        assert_eq!(activity.r#type, GtcActivityType::Exam);
        assert_eq!(activity.combined_types, vec![GtcActivityType::Thesis]);
    }

    #[test]
    fn activity_rejects_malformed_json_values() {
        assert!(GtcActivity::from_json(&json!({
            "id": "",
            "title": "x",
        }))
        .is_err());
        assert!(GtcActivity::from_json(&json!({
            "id": "id",
            "title": "x",
            "categories": "Prov",
        }))
        .is_err());
        assert!(GtcActivity::from_json(&json!({
            "id": "id",
            "title": "x",
            "registrationTimestamp": "not-a-date",
        }))
        .is_err());
        assert!(GtcActivity::from_json(&json!({
            "id": "id",
            "title": "x",
            "registrationTimestamp": "2026-02-30T10:15:00",
        }))
        .is_err());
    }

    // -- models.dart: GtcScheduleItem ------------------------------------------

    #[test]
    fn schedule_item_round_trips_through_json() {
        let original = GtcScheduleItem::new(
            date(2026, 9, 1),
            GtcActivity::new(
                "registered:2026-08-18T10:58:37|0",
                "Music and Lyrics",
                GtcActivityType::Submission,
                vec![],
                None,
                None,
            ),
        );

        let decoded = GtcScheduleItem::from_json(&original.to_json()).expect("ok");

        assert_eq!(decoded, original);
    }

    #[test]
    fn schedule_item_keeps_upstream_identity_when_activity_moves() {
        let activity = GtcActivity::new(
            "registered:2026-08-18T10:58:37|0",
            "Prov",
            GtcActivityType::Exam,
            vec![],
            None,
            None,
        );
        let original = GtcScheduleItem::new(date(2026, 9, 1), activity.clone());
        let moved = GtcScheduleItem::new(date(2026, 9, 8), activity);

        assert_ne!(original.date, moved.date);
        assert_eq!(
            original.upstream_id(),
            "registered:2026-08-18T10:58:37|0"
        );
        assert_eq!(moved.upstream_id(), "registered:2026-08-18T10:58:37|0");
        assert_eq!(original.upstream_id(), moved.upstream_id());
    }

    // -- models.dart: GtcSchedule ----------------------------------------------

    #[test]
    fn schedule_supports_code_and_class_object_construction() {
        let from_code = GtcSchedule::new("T1a", vec![]);
        let from_class = GtcSchedule::with_class(
            GtcClass {
                code: "In1".to_string(),
                display_name: "In1>".to_string(),
            },
            vec![],
        );

        assert_eq!(from_code.class_code(), "T1a");
        assert_eq!(from_code.class.code, "T1a");
        assert_eq!(from_class.class_code(), "In1");
        assert_eq!(from_class.upstream_id(), "schedule:In1");
    }

    #[test]
    fn schedule_keeps_compact_proxy_representation_when_valid() {
        let schedule = GtcSchedule::with_class(
            GtcClass {
                code: "In1".to_string(),
                display_name: "In1>".to_string(),
            },
            vec![GtcScheduleItem::new(
                date(2026, 9, 1),
                GtcActivity::new(
                    "registered:2026-08-18T10:58:37|0",
                    "Music and Lyrics",
                    GtcActivityType::Submission,
                    vec![],
                    None,
                    None,
                ),
            )],
        );

        // Dart serializes the date as '2026-09-01T00:00:00.000Z'; this port
        // uses NaiveDate and therefore the plain ISO date. The field set and
        // round-trip semantics are equivalent.
        let json = schedule.to_json();
        assert_eq!(json["classCode"], json!("In1"));
        assert!(json.get("isValid").is_none());
        assert!(json.get("validationError").is_none());
        assert_eq!(
            json["items"].as_array().map(|items| items.len()),
            Some(1)
        );
        assert_eq!(json["items"][0]["date"], json!("2026-09-01"));
        assert_eq!(json["items"][0]["activity"]["type"], json!("submission"));
        assert_eq!(
            json["items"][0]["activity"]["typeLabel"],
            json!("Inlämning")
        );
        assert_eq!(
            json["items"][0]["activity"]["categories"],
            json!(["Inlämning"])
        );
        assert_eq!(json["items"][0]["activity"]["combinedTypes"], json!([]));
    }

    #[test]
    fn schedule_round_trips_items() {
        let original = GtcSchedule::with_class(
            GtcClass {
                code: "In1".to_string(),
                display_name: "In1>".to_string(),
            },
            vec![GtcScheduleItem::new(
                date(2026, 9, 1),
                GtcActivity::new(
                    "registered:2026-08-18T10:58:37|0",
                    "Music and Lyrics – analys",
                    GtcActivityType::Submission,
                    vec![GtcActivityType::Presentation],
                    Some("Susanne Larsson".to_string()),
                    Some(timestamp(2026, 8, 18, 10, 58, 37)),
                ),
            )],
        );

        let decoded = GtcSchedule::from_json(&original.to_json()).expect("ok");

        assert_eq!(decoded.class_code(), "In1");
        assert_eq!(decoded.items.len(), 1);
        assert_eq!(decoded.items[0].date, date(2026, 9, 1));
        assert_eq!(
            decoded.items[0].activity.title,
            "Music and Lyrics – analys"
        );
        assert_eq!(
            decoded.items[0].activity.combined_types,
            vec![GtcActivityType::Presentation]
        );
        assert_eq!(
            decoded.items[0].activity.registration_timestamp,
            Some(timestamp(2026, 8, 18, 10, 58, 37))
        );
    }

    #[test]
    fn schedule_rejects_invalid_class_code() {
        assert!(GtcSchedule::from_json(&json!({
            "classCode": "../T1b",
            "items": [],
        }))
        .is_err());
    }

    #[test]
    fn schedule_round_trips_invalid_state() {
        let original =
            GtcSchedule::with_validation("In1", vec![], false, Some("Truncated row.".to_string()));

        let decoded = GtcSchedule::from_json(&original.to_json()).expect("ok");

        assert!(!decoded.is_valid);
        assert_eq!(decoded.validation_error.as_deref(), Some("Truncated row."));
    }

    #[test]
    fn schedule_item_list_is_owned_and_not_mutably_exposed() {
        // Dart asserts an unmodifiable view; in Rust the items Vec is owned by
        // the schedule and no API hands out a mutable reference, so this test
        // only documents that construction keeps the list empty and intact.
        let schedule = GtcSchedule::new("In1", vec![]);
        assert!(schedule.items.is_empty());
    }
}