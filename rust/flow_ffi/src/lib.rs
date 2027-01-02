//! UniFFI bridge for the Compose Multiplatform app.
//!
//! The Flutter app keeps using `flow_core::rust_api` through
//! flutter_rust_bridge. This crate is the separate bridge for the new
//! Compose app, so the two frontends never fight over one crate.
//!
//! All business logic lives in `flow_core`; this crate only converts
//! types into UniFFI-friendly shapes.

include!(concat!(env!("OUT_DIR"), "/uniffi_bindgen_kotlin_jni.uniffi.rs"));

/// Hello-world roundtrip used to validate the toolchain (M0).
#[uniffi::export]
pub fn hello_world() -> String {
    flow_core::rust_api::hello_world()
}

/// Quick-input result as seen from Kotlin. The category is passed as a
/// plain string ("prov" / "lektion") so Kotlin does not need the enum.
#[derive(Debug, Clone, PartialEq, Eq, uniffi::Record)]
pub struct QuickParseResult {
    pub title: String,
    /// Due moment as epoch milliseconds (local wall clock), or null.
    pub due_epoch_ms: Option<i64>,
    /// "prov", "lektion" or null.
    pub category: Option<String>,
}

fn category_name(c: flow_core::quick_input::QuickCategory) -> &'static str {
    match c {
        flow_core::quick_input::QuickCategory::Exam => "prov",
        flow_core::quick_input::QuickCategory::Lesson => "lektion",
    }
}

/// Map a flow_core parse result into the UniFFI record.
/// Runs a blocking call on a fresh thread with its own tokio runtime.
///
/// The JNI layer drives exports from threads that already belong to a
/// runtime, so `Runtime::new` plus `block_on` panics there. A fresh thread
/// has no runtime context and can block safely.
fn run_on_new_thread<T, F>(f: F) -> Result<T, FlowError>
where
    T: Send + 'static,
    F: FnOnce() -> Result<T, FlowError> + Send + 'static,
{
    let handle = std::thread::spawn(f);
    handle
        .join()
        .map_err(|_| FlowError::Message("worker thread panicked".to_string()))?
}
pub fn to_result(p: flow_core::quick_input::QuickParse) -> QuickParseResult {
    QuickParseResult {
        title: p.title,
        due_epoch_ms: p.due_epoch_ms,
        category: p.category.map(|c| category_name(c).to_string()),
    }
}

/// Quick-input parsing (M0 proof that flow_core links and converts).
#[uniffi::export]
pub fn parse_quick_input(input: String, now_epoch_ms: i64) -> QuickParseResult {
    to_result(flow_core::quick_input::parse_quick_input(&input, now_epoch_ms))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn hello_world_roundtrip() {
        assert_eq!(hello_world(), "Hello from Rust core");
    }

    #[test]
    fn quick_input_maps_category() {
        // 2026-01-05 12:00:00 UTC, a Monday.
        let now = 1767614400000;
        let r = to_result(flow_core::quick_input::parse_quick_input(
            "imorgon kl. 15:00 matteprov #prov",
            now,
        ));
        assert_eq!(r.category.as_deref(), Some("prov"));
        assert!(r.due_epoch_ms.is_some());
        // The matched time token and the #tag are stripped from the title.
        assert!(!r.title.contains("15:00"));
        assert!(!r.title.contains('#'));
    }

    #[test]
    fn quick_input_no_category_is_none() {
        let now = 1767614400000;
        let r = parse_quick_input("handla mjolk".to_string(), now);
        assert_eq!(r.title, "handla mjolk");
        assert!(r.category.is_none());
        assert!(r.due_epoch_ms.is_none());
    }
}
// The single error type the bridge throws. The JNI backend maps a UniFFI
// error enum onto a Kotlin exception; a plain String is not allowed.
#[derive(Debug, Clone, PartialEq, Eq, uniffi::Error)]
pub enum FlowError {
    /// Anything the core reported as a string message.
    Message(String),
}

impl std::fmt::Display for FlowError {
    fn fmt(&self, f: &mut std::fmt::Formatter) -> std::fmt::Result {
        match self {
            FlowError::Message(msg) => write!(f, "{}", msg),
        }
    }
}

// ---------------------------------------------------------------------------
// M3: database settings and Skola24 for the Compose UI
// ---------------------------------------------------------------------------

/// The database file lives next to everything else the app stores.
fn db_at(path: &str) -> Result<flow_core::db::Db, FlowError> {
    flow_core::db::Db::open(std::path::Path::new(path)).map_err(|e| FlowError::Message(e.to_string()))
}

/// Read one setting. `None` when the key is absent.
#[uniffi::export]
pub fn db_get_setting(path: String, key: String) -> Result<Option<String>, FlowError> {
    db_at(&path)?.get_setting(&key).map_err(|e| FlowError::Message(e.to_string()))
}

/// Write one setting, replacing any previous value.
#[uniffi::export]
pub fn db_set_setting(path: String, key: String, value: String) -> Result<(), FlowError> {
    db_at(&path)?.set_setting(&key, &value).map_err(|e| FlowError::Message(e.to_string()))
}

/// One school unit from the Skola24 units response.
#[derive(Debug, Clone, uniffi::Record)]
pub struct UnitRecord {
    pub unit_guid: String,
    pub unit_id: String,
}

/// One school year from the Skola24 years response.
#[derive(Debug, Clone, uniffi::Record)]
pub struct SchoolYearRecord {
    pub guid: String,
    pub name: String,
    pub from: Option<String>,
    pub to: Option<String>,
}

/// One class from the Skola24 selection response.
#[derive(Debug, Clone, uniffi::Record)]
pub struct ClassRecord {
    pub group_guid: String,
    pub group_name: String,
}

/// One lesson of one week, with absolute local times.
#[derive(Debug, Clone, uniffi::Record)]
pub struct LessonRecord {
    pub guid_id: String,
    pub name: String,
    pub teacher: String,
    pub location: String,
    /// Start as epoch milliseconds in the device's local zone.
    pub start_epoch_ms: i64,
    /// End as epoch milliseconds in the device's local zone.
    pub end_epoch_ms: i64,
    /// ISO day of week: 1 is Monday.
    pub day_of_week: i32,
    /// `#RRGGBB` when the school paints the lesson, else null.
    pub color: Option<String>,
}

fn local_epoch_ms(naive: &chrono::NaiveDateTime) -> i64 {
    use chrono::TimeZone;
    chrono::Local
        .from_local_datetime(&naive)
        .single()
        .map(|dt| dt.timestamp_millis())
        .unwrap_or(0)
}

fn to_lesson_record(lesson: &flow_core::skola24::Lesson) -> LessonRecord {
    LessonRecord {
        guid_id: lesson.guid_id.clone(),
        name: lesson.name().unwrap_or("").to_string(),
        teacher: lesson.teacher().unwrap_or("").to_string(),
        location: lesson.location().unwrap_or("").to_string(),
        start_epoch_ms: local_epoch_ms(&lesson.start),
        end_epoch_ms: local_epoch_ms(&lesson.end),
        day_of_week: lesson.day_of_week_number,
        color: lesson.color.clone(),
    }
}

/// Reads the API scope from the widget page of one school.
#[uniffi::export]
pub fn skola24_fetch_scope(host: String, school: String) -> Result<String, FlowError> {
    run_on_new_thread(move || {
        let client = flow_core::skola24::Skola24Client::new(None);
        let rt = tokio::runtime::Runtime::new().map_err(|e| FlowError::Message(e.to_string()))?;
        rt.block_on(client.fetch_scope(&host, &school)).map_err(|e| FlowError::Message(e.to_string()))
    })
}

/// The school units that can be rendered.
#[uniffi::export]
pub fn skola24_fetch_units(scope: String, host: String) -> Result<Vec<UnitRecord>, FlowError> {
    run_on_new_thread(move || {
        let client = flow_core::skola24::Skola24Client::new(None);
        let rt = tokio::runtime::Runtime::new().map_err(|e| FlowError::Message(e.to_string()))?;
        let units = rt
            .block_on(client.fetch_units(&scope, &host))
            .map_err(|e| FlowError::Message(e.to_string()))?;
        Ok(units
            .into_iter()
            .map(|s| UnitRecord { unit_guid: s.unit_guid, unit_id: s.unit_id })
            .collect())
    })
}

/// The school years that can be rendered.
#[uniffi::export]
pub fn skola24_fetch_school_years(scope: String, host: String) -> Result<Vec<SchoolYearRecord>, FlowError> {
    run_on_new_thread(move || {
        let client = flow_core::skola24::Skola24Client::new(None);
        let rt = tokio::runtime::Runtime::new().map_err(|e| FlowError::Message(e.to_string()))?;
        let years = rt
            .block_on(client.fetch_school_years(&scope, &host))
            .map_err(|e| FlowError::Message(e.to_string()))?;
        Ok(years
            .into_iter()
            .map(|y| SchoolYearRecord { guid: y.guid, name: y.name, from: y.from, to: y.to })
            .collect())
    })
}

/// Every class offered by one school.
#[uniffi::export]
pub fn skola24_fetch_classes(scope: String, host: String, unit_guid: String) -> Result<Vec<ClassRecord>, FlowError> {
    run_on_new_thread(move || {
        let client = flow_core::skola24::Skola24Client::new(None);
        let rt = tokio::runtime::Runtime::new().map_err(|e| FlowError::Message(e.to_string()))?;
        let classes = rt
            .block_on(client.fetch_classes(&scope, &host, &unit_guid))
            .map_err(|e| FlowError::Message(e.to_string()))?;
        Ok(classes
            .into_iter()
            .map(|c| ClassRecord { group_guid: c.group_guid, group_name: c.group_name })
            .collect())
    })
}

/// Renders one ISO week of a class schedule.
///
/// `selection_type` is 0 for a class and 4 for a person signature.
#[uniffi::export]
pub fn skola24_fetch_week(
    scope: String,
    host: String,
    unit_guid: String,
    school_year_guid: String,
    selection_type: i32,
    selection: String,
    week: i32,
    year: i32,
) -> Result<Vec<LessonRecord>, FlowError> {
    run_on_new_thread(move || {
        let client = flow_core::skola24::Skola24Client::new(None);
        let sel = if selection_type == 4 {
            flow_core::skola24::SelectionType::Person
        } else {
            flow_core::skola24::SelectionType::ClassGuid
        };
        let rt = tokio::runtime::Runtime::new().map_err(|e| FlowError::Message(e.to_string()))?;
        let result = rt
            .block_on(client.fetch_lessons(
                &scope, &host, &unit_guid, &school_year_guid, sel, &selection, week, year,
            ))
            .map_err(|e| FlowError::Message(e.to_string()))?;
        Ok(result.lessons.iter().map(to_lesson_record).collect())
    })
}
// ---------------------------------------------------------------------------
// M4: exams (GTC import) and alarms for the Compose UI
// ---------------------------------------------------------------------------

/// One class from the GTC class list.
#[derive(Debug, Clone, uniffi::Record)]
pub struct GtcClassRecord {
    pub code: String,
    pub name: String,
}

/// One imported exam.
#[derive(Debug, Clone, uniffi::Record)]
pub struct ExamRecord {
    /// Hex of the 16-byte calendar item id.
    pub id_hex: String,
    pub name: String,
    pub location: String,
    /// Start as epoch milliseconds (local wall clock).
    pub start_epoch_ms: i64,
    pub end_epoch_ms: i64,
    pub day_of_week: i32,
}

/// One alarm as seen from Kotlin.
#[derive(Debug, Clone, uniffi::Record)]
pub struct AlarmRecord {
    pub id_hex: String,
    pub item_hex: String,
    pub alarm_epoch_ms: i64,
    pub message: String,
    pub notified: bool,
}

fn hex(bytes: &[u8]) -> String {
    bytes.iter().map(|b| format!("{b:02x}")).collect()
}

fn unhex(value: &str) -> Result<Vec<u8>, FlowError> {
    if value.len() % 2 != 0 || value.len() > 32 {
        return Err(FlowError::Message(format!("bad hex id: {value}")));
    }
    (0..value.len() / 2)
        .map(|i| u8::from_str_radix(&value[i * 2..i * 2 + 2], 16).map_err(|_| FlowError::Message("bad hex".into())))
        .collect()
}

/// The classes GTC advertises.
#[uniffi::export]
pub fn gtc_fetch_classes() -> Result<Vec<GtcClassRecord>, FlowError> {
    run_on_new_thread(|| {
        let rt = tokio::runtime::Runtime::new().map_err(|e| FlowError::Message(e.to_string()))?;
        let classes = rt
            .block_on(flow_core::gtc_client::fetch_classes())
            .map_err(|e| FlowError::Message(e.to_string()))?;
        Ok(classes
            .into_iter()
            .map(|c| GtcClassRecord { code: c.code, name: c.display_name })
            .collect())
    })
}

/// Fetches one class schedule and stores it as calendar items and alarms.
///
/// Re-importing the same class updates the stored items instead of
/// duplicating them: the provenance table keys items by
/// (source, class code, upstream activity id). Returns the number of exams
/// now stored.
#[uniffi::export]
pub fn gtc_import(path: String, class_code: String) -> Result<i32, FlowError> {
    use chrono::TimeZone;
    let db = db_at(&path)?;
    let schedule = {
        let code = class_code.clone();
        run_on_new_thread(move || {
            let rt = tokio::runtime::Runtime::new().map_err(|e| FlowError::Message(e.to_string()))?;
            rt.block_on(flow_core::gtc_client::fetch_schedule(&code))
                .map_err(|e| FlowError::Message(e.to_string()))
        })?
    };
    if !schedule.is_valid {
        return Err(FlowError::Message(
            schedule
                .validation_error
                .unwrap_or_else(|| "Ogiltigt provschema.".to_string()),
        ));
    }
    // One event groups the exams of this class import.
    let event_id = flow_core::db::new_id();
    db.save_event(
        &event_id,
        None,
        false,
        &format!("Prov {class_code}"),
        "",
        "",
        None,
    )
    .map_err(|e| FlowError::Message(e.to_string()))?;

    let mut count = 0i32;
    for item in &schedule.items {
        // Reuse the stored item for this upstream activity when present.
        let item_id: Vec<u8> = match db
            .get_item_source("gtc", &class_code, &item.activity.id)
            .map_err(|e| FlowError::Message(e.to_string()))?
        {
            Some((existing, _)) => existing,
            None => flow_core::db::new_id().to_vec(),
        };
        // A whole-day exam at 08:00 local on its date.
        let date = item.date;
        let start = chrono::Local
            .from_local_datetime(&date.and_hms_opt(8, 0, 0).unwrap())
            .single()
            .map(|dt| dt.timestamp_millis())
            .unwrap_or(0);
        let end = start + 2 * 60 * 60 * 1000;
        db.save_calendar_item(&flow_core::db::CalendarItemRow {
            runtime_type: "FixedCalendarItem".into(),
            id: item_id.clone(),
            name: item.activity.title.clone(),
            description: item.activity.build_description(),
            location: String::new(),
            event_id: Some(event_id.to_vec()),
            start: Some(start),
            end: Some(end),
            status: "confirmed".into(),
            category: "prov".into(),
            color: None,
            repeat_type: "daily".into(),
            interval: 1,
            variation: 0,
            count: 0,
            until: None,
            exceptions: None,
        })
        .map_err(|e| FlowError::Message(e.to_string()))?;
        db.save_item_source(
            &item_id,
            "gtc",
            &class_code,
            &item.activity.id,
            None,
        )
        .map_err(|e| FlowError::Message(e.to_string()))?;
        // Default reminder: the evening before at 18:00 local.
        let evening_before = start - 24 * 60 * 60 * 1000;
        let evening_before = evening_before - (evening_before % (24 * 60 * 60 * 1000)) + 18 * 60 * 60 * 1000;
        let alarm_id = flow_core::db::new_id();
        db.save_alarm(&flow_core::db::AlarmRow {
            id: alarm_id,
            item_id: item_id.as_slice().try_into().expect("16-byte id"),
            alarm_epoch_ms: evening_before,
            message: format!("Imorgon: {}", item.activity.title),
            notified: false,
        })
        .map_err(|e| FlowError::Message(e.to_string()))?;
        count += 1;
    }
    Ok(count)
}

/// All stored exams, soonest first.
#[uniffi::export]
pub fn db_list_exams(path: String) -> Result<Vec<ExamRecord>, FlowError> {
    let db = db_at(&path)?;
    Ok(db
        .list_exam_items()
        .map_err(|e| FlowError::Message(e.to_string()))?
        .into_iter()
        .map(|(id, name, location, start, end)| ExamRecord {
            id_hex: hex(&id),
            name,
            location,
            start_epoch_ms: start,
            end_epoch_ms: end,
            day_of_week: 0,
        })
        .collect())
}

/// Stores one alarm for an exam.
#[uniffi::export]
pub fn db_save_alarm(
    path: String,
    item_hex: String,
    alarm_epoch_ms: i64,
    message: String,
) -> Result<String, FlowError> {
    let db = db_at(&path)?;
    let item = unhex(&item_hex)?;
    let id = flow_core::db::new_id();
    db.save_alarm(&flow_core::db::AlarmRow {
        id,
        item_id: item.as_slice().try_into().expect("16-byte id"),
        alarm_epoch_ms,
        message,
        notified: false,
    })
    .map_err(|e| FlowError::Message(e.to_string()))?;
    Ok(hex(&flow_core::db::new_id()))
}

/// The alarms of one exam.
#[uniffi::export]
pub fn db_list_alarms(path: String, item_hex: String) -> Result<Vec<AlarmRecord>, FlowError> {
    let db = db_at(&path)?;
    let item = unhex(&item_hex)?;
    Ok(db
        .list_alarms_for_item(&item)
        .map_err(|e| FlowError::Message(e.to_string()))?
        .into_iter()
        .map(|a| AlarmRecord {
            id_hex: hex(&a.id),
            item_hex: hex(&a.item_id),
            alarm_epoch_ms: a.alarm_epoch_ms,
            message: a.message,
            notified: a.notified,
        })
        .collect())
}

/// Removes one alarm.
#[uniffi::export]
pub fn db_delete_alarm(path: String, id_hex: String) -> Result<(), FlowError> {
    let db = db_at(&path)?;
    let id = unhex(&id_hex)?;
    db.delete_alarm(&id).map_err(|e| FlowError::Message(e.to_string()))?;
    Ok(())
}

/// Alarms whose time has arrived and that have not fired.
#[uniffi::export]
pub fn db_list_due_alarms(path: String, now_epoch_ms: i64) -> Result<Vec<AlarmRecord>, FlowError> {
    let db = db_at(&path)?;
    Ok(db
        .list_due_alarms(now_epoch_ms)
        .map_err(|e| FlowError::Message(e.to_string()))?
        .into_iter()
        .map(|a| AlarmRecord {
            id_hex: hex(&a.id),
            item_hex: hex(&a.item_id),
            alarm_epoch_ms: a.alarm_epoch_ms,
            message: a.message,
            notified: a.notified,
        })
        .collect())
}

/// Marks one alarm as fired.
#[uniffi::export]
pub fn db_mark_alarm_notified(path: String, id_hex: String) -> Result<(), FlowError> {
    let db = db_at(&path)?;
    let id = unhex(&id_hex)?;
    db.mark_alarm_notified(&id).map_err(|e| FlowError::Message(e.to_string()))?;
    Ok(())
}

// ---------------------------------------------------------------------------
// M5: canteen menus for the Compose UI
// ---------------------------------------------------------------------------

/// One dish of one menu day.
#[derive(Debug, Clone, uniffi::Record)]
pub struct DishRecord {
    pub title: String,
    pub description: String,
    pub category: String,
}

/// One day of a canteen menu.
#[derive(Debug, Clone, uniffi::Record)]
pub struct MenuDayRecord {
    /// ISO weekday: 1 is Monday.
    pub weekday: i32,
    pub is_today: bool,
    pub dishes: Vec<DishRecord>,
}

/// A whole canteen week.
#[derive(Debug, Clone, uniffi::Record)]
pub struct MenuRecord {
    pub iso_week: i32,
    pub iso_week_year: i32,
    /// Monday of the covered week as epoch milliseconds.
    pub monday_epoch_ms: i64,
    pub days: Vec<MenuDayRecord>,
}

/// One restaurant on the Lindholmen map.
#[derive(Debug, Clone, uniffi::Record)]
pub struct RestaurantRecord {
    pub id: i64,
    pub name: String,
    pub latitude: f64,
    pub longitude: f64,
    pub rating: f64,
    /// "torslanda" or "lindholmen".
    pub campus: String,
    /// Google Maps walking directions URL.
    pub directions_url: String,
}

/// Fetches and parses Torslanda's menu.
#[uniffi::export]
pub fn food_fetch_torslanda(language: String) -> Result<MenuRecord, FlowError> {
    use chrono::TimeZone;
    let menu = run_on_new_thread(move || {
        let client = flow_core::net::http_client();
        let rt = tokio::runtime::Runtime::new().map_err(|e| FlowError::Message(e.to_string()))?;
        rt.block_on(flow_core::food::fetch_torslanda_menu(&client, &language))
            .map_err(|e| FlowError::Message(e.to_string()))
    })?;
    Ok(MenuRecord {
        iso_week: menu.iso_week,
        iso_week_year: menu.iso_week_year,
        monday_epoch_ms: menu
            .monday()
            .and_hms_opt(0, 0, 0)
            .and_then(|dt| {
                chrono::Local
                    .from_local_datetime(&dt)
                    .single()
                    .map(|local| local.timestamp_millis())
            })
            .unwrap_or(0),
        days: menu
            .days
            .into_iter()
            .map(|day| MenuDayRecord {
                weekday: day.weekday,
                is_today: day.is_today,
                dishes: day
                    .dishes
                    .into_iter()
                    .map(|dish| DishRecord {
                        title: dish.title,
                        description: dish.description,
                        category: dish.category,
                    })
                    .collect(),
            })
            .collect(),
    })
}

/// Fetches and parses the Lindholmen restaurant list.
#[uniffi::export]
pub fn food_fetch_lindholmen() -> Result<Vec<RestaurantRecord>, FlowError> {
    let restaurants = run_on_new_thread(|| {
        let client = flow_core::net::http_client();
        let rt = tokio::runtime::Runtime::new().map_err(|e| FlowError::Message(e.to_string()))?;
        rt.block_on(flow_core::food::fetch_lindholmen_restaurants(&client))
            .map_err(|e| FlowError::Message(e.to_string()))
    })?;
    Ok(restaurants
        .into_iter()
        .map(|r| {
            let campus = if r.campus == flow_core::food::SchoolLocation::Torslanda {
                "torslanda"
            } else {
                "lindholmen"
            };
            let url = r.walking_directions_url();
            RestaurantRecord {
                id: r.id,
                name: r.name,
                latitude: r.latitude,
                longitude: r.longitude,
                rating: r.rating,
                campus: campus.to_string(),
                directions_url: url,
            }
        })
        .collect())
}

// ---------------------------------------------------------------------------
// M6: CalDAV pull and database export for the Compose UI
// ---------------------------------------------------------------------------

/// Outcome of one CalDAV sync as seen from Kotlin.
#[derive(Debug, Clone, uniffi::Record)]
pub struct SyncReportRecord {
    pub pulled: i32,
    pub skipped: i32,
    pub errors: Vec<String>,
}

/// Pulls the remote calendar into the local database.
#[uniffi::export]
pub fn caldav_pull(path: String, url: String, user: String, pass: String) -> Result<SyncReportRecord, FlowError> {
    let db = db_at(&path)?;
    let auth = flow_core::caldav::CalDavAuth::Basic { user, pass };
    let client = flow_core::caldav::CalDavClient::new(&url, auth);
    let entries = rt_block_on(async move { client.sync_report().await })?
        .map_err(|e| FlowError::Message(e.to_string()))?;
    let report = flow_core::sync::pull(&db, &url, &entries)
        .map_err(|e| FlowError::Message(e.to_string()))?;
    Ok(SyncReportRecord {
        pulled: report.pulled as i32,
        skipped: report.skipped as i32,
        errors: Vec::new(),
    })
}

/// Runs a blocking async call on a fresh thread.
fn rt_block_on<F>(future: F) -> Result<F::Output, FlowError>
where
    F: std::future::Future + Send + 'static,
    F::Output: Send + 'static,
{
    let handle = std::thread::spawn(move || -> Result<F::Output, FlowError> {
        let rt = tokio::runtime::Runtime::new().map_err(|e| FlowError::Message(e.to_string()))?;
        Ok(rt.block_on(future))
    });
    handle
        .join()
        .map_err(|_| FlowError::Message("worker thread panicked".to_string()))?
}

/// Copies the database file to a backup location.
#[uniffi::export]
pub fn db_export_database(path: String, destination: String) -> Result<(), FlowError> {
    std::fs::copy(&path, &destination)
        .map_err(|e| FlowError::Message(e.to_string()))?;
    Ok(())
}
// ---------------------------------------------------------------------------
// M6: personal events for the Compose UI
// ---------------------------------------------------------------------------

/// One personal calendar item as seen from Kotlin.
#[derive(Debug, Clone, uniffi::Record)]
pub struct EventRecord {
    pub id_hex: String,
    pub name: String,
    pub start_epoch_ms: i64,
    pub end_epoch_ms: i64,
    /// `#RRGGBB` or null.
    pub color: Option<String>,
}

/// All personal calendar items, soonest first.
#[uniffi::export]
pub fn db_list_personal_events(path: String) -> Result<Vec<EventRecord>, FlowError> {
    let db = db_at(&path)?;
    Ok(db
        .list_personal_items()
        .map_err(|e| FlowError::Message(e.to_string()))?
        .into_iter()
        .map(|(id, name, start, end, color)| EventRecord {
            id_hex: hex(&id),
            name,
            start_epoch_ms: start,
            end_epoch_ms: end,
            color,
        })
        .collect())
}

/// Creates one personal event with its own color.
#[uniffi::export]
pub fn db_create_personal_event(
    path: String,
    name: String,
    start_epoch_ms: i64,
    end_epoch_ms: i64,
    color: String,
) -> Result<String, FlowError> {
    let db = db_at(&path)?;
    let event_id = flow_core::db::new_id();
    db.save_event(&event_id, None, false, &name, "", "", None)
        .map_err(|e| FlowError::Message(e.to_string()))?;
    let item_id = flow_core::db::new_id();
    db.save_calendar_item(&flow_core::db::CalendarItemRow {
        runtime_type: "FixedCalendarItem".into(),
        id: item_id.to_vec(),
        name: name.clone(),
        description: String::new(),
        location: String::new(),
        event_id: Some(event_id.to_vec()),
        start: Some(start_epoch_ms),
        end: Some(end_epoch_ms),
        status: "confirmed".into(),
        category: "none".into(),
        color: Some(color),
        repeat_type: "daily".into(),
        interval: 1,
        variation: 0,
        count: 0,
        until: None,
        exceptions: None,
    })
    .map_err(|e| FlowError::Message(e.to_string()))?;
    Ok(hex(&item_id))
}