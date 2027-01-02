//! CalDAV sync merge logic, M6.
//!
//! Pull turns REPORT entries into local rows, keyed by provenance so a second
//! sync updates instead of duplicating. Push is orchestrated in flow_ffi where
//! the HTTP transport lives; this module only picks the local rows to push.

use crate::db::{self, CalendarItemRow, Db};
use crate::ical::{self, IcalDateTime};
use crate::report::ReportEntry;

/// The provenance source tag for CalDAV.
pub const SOURCE: &str = "caldav";

/// Outcome of one pull.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PullReport {
    /// Calendar items created or updated from the server.
    pub pulled: usize,
    /// Server objects that carried no usable items.
    pub skipped: usize,
}

fn item_to_row(
    id: [u8; 16],
    event_id: [u8; 16],
    name: &str,
    description: &str,
    location: &str,
    start: Option<&IcalDateTime>,
    end: Option<&IcalDateTime>,
    status: &str,
) -> CalendarItemRow {
    CalendarItemRow {
        runtime_type: "FixedCalendarItem".into(),
        id: id.to_vec(),
        name: name.into(),
        description: description.into(),
        location: location.into(),
        event_id: Some(event_id.to_vec()),
        start: start.map(|d| d.epoch_ms),
        end: end.map(|d| d.epoch_ms),
        status: status.into(),
        category: "none".into(),
        color: None,
        repeat_type: "daily".into(),
        interval: 1,
        variation: 0,
        count: 0,
        until: None,
        exceptions: None,
    }
}

/// Applies one REPORT entry to the local database.
///
/// The upstream id is the object href. A known href updates its item in
/// place; a new href creates an event plus item.
pub fn apply_entry(db: &Db, scope: &str, entry: &ReportEntry) -> db::Result<Option<usize>> {
    let doc = ical::parse_ical(&entry.calendar_data);
    if doc.items.is_empty() {
        return Ok(None);
    }
    // One event per calendar object, like the Dart converter groups them.
    let event_id: [u8; 16] = match db.get_item_source(SOURCE, scope, &entry.href)? {
        Some((item_id, _)) => {
            // Keep the existing event of the existing item.
            let item = db.get_calendar_item(&item_id)?;
            match item.and_then(|i| i.event_id) {
                Some(event_id) => event_id.as_slice().try_into().unwrap_or(db::new_id()),
                None => db::new_id(),
            }
        }
        None => db::new_id(),
    };
    let known = db.get_item_source(SOURCE, scope, &entry.href)?.is_some();
    if !known {
        db.save_event(&event_id, None, false, &doc.name.unwrap_or_default(), "", "", None)?;
    }
    let mut written = 0usize;
    for item in &doc.items {
        let id = if known {
            db.get_item_source(SOURCE, scope, &entry.href)?
                .map(|(existing, _)| existing)
                .unwrap_or_else(|| db::new_id().to_vec())
        } else {
            db::new_id().to_vec()
        };
        // One object can carry several items; store the first under the href
        // key and the rest under suffixed keys so none is lost.
        let upstream = if written == 0 {
            entry.href.clone()
        } else {
            format!("{}#{}", entry.href, written)
        };
        let row = item_to_row(
            id.as_slice().try_into().unwrap_or(db::new_id()),
            event_id,
            &item.name,
            &item.description,
            &item.location,
            item.start.as_ref(),
            item.end.as_ref(),
            &item.status,
        );
        db.save_calendar_item(&row)?;
        db.save_item_source(&id, SOURCE, scope, &upstream, Some(&entry.etag))?;
        written += 1;
    }
    Ok(Some(written))
}

/// Pulls every REPORT entry into the local database.
pub fn pull(db: &Db, scope: &str, entries: &[ReportEntry]) -> db::Result<PullReport> {
    let mut report = PullReport { pulled: 0, skipped: 0 };
    for entry in entries {
        match apply_entry(db, scope, entry)? {
            Some(count) => report.pulled += count,
            None => report.skipped += 1,
        }
    }
    Ok(report)
}

/// Local calendar items that have no provenance row yet and are worth pushing.
///
/// Items imported from any source and items without an event are skipped; the
/// push path only handles items the user created locally.
pub fn unsynced_items(db: &Db) -> db::Result<Vec<CalendarItemRow>> {
    let mut stmt = db.conn().prepare(
        "SELECT ci.runtimeType, ci.id, ci.name, ci.description, ci.location, ci.eventId,
                ci.start, ci.end, ci.status, ci.category, ci.color, ci.repeatType,
                ci.interval, ci.variation, ci.count, ci.until, ci.exceptions
         FROM calendarItems ci
         WHERE NOT EXISTS (
             SELECT 1 FROM calendarItemSources s WHERE s.itemId = ci.id
         )
         AND ci.eventId IS NOT NULL
         ORDER BY ci.start",
    )?;
    let rows = stmt
        .query_map([], |row| {
            Ok(CalendarItemRow {
                runtime_type: row.get(0)?,
                id: row.get(1)?,
                name: row.get(2)?,
                description: row.get(3)?,
                location: row.get(4)?,
                event_id: row.get(5)?,
                start: row.get(6)?,
                end: row.get(7)?,
                status: row.get(8)?,
                category: row.get(9)?,
                color: row.get(10)?,
                repeat_type: row.get(11)?,
                interval: row.get(12)?,
                variation: row.get(13)?,
                count: row.get(14)?,
                until: row.get(15)?,
                exceptions: row.get(16)?,
            })
        })?
        .collect::<rusqlite::Result<Vec<_>>>()?;
    Ok(rows)
}

#[cfg(test)]
mod tests {
    use super::*;

    const ICS: &str = "BEGIN:VCALENDAR\r\nPRODID:-//test//EN\r\nVERSION:2.0\r\nBEGIN:VEVENT\r\nUID:1\r\nSUMMARY:Möte\r\nDTSTART:20260901T090000Z\r\nDTEND:20260901T100000Z\r\nLOCATION:Sal 5\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n";

    fn entry(href: &str) -> ReportEntry {
        ReportEntry {
            href: href.into(),
            etag: "W/\"1\"".into(),
            calendar_data: ICS.into(),
        }
    }

    #[test]
    fn pull_creates_then_updates() {
        let db = Db::open_in_memory().unwrap();
        let report = pull(&db, "https://dav/cal/", &[entry("https://dav/cal/a.ics")]).unwrap();
        assert_eq!(report.pulled, 1);
        assert_eq!(report.skipped, 0);
        let items = db.list_calendar_items_between(0, i64::MAX, 10, 0).unwrap();
        assert_eq!(items.len(), 1);
        assert_eq!(items[0].name, "Möte");
        assert_eq!(items[0].location, "Sal 5");

        // A second pull of the same href updates instead of duplicating.
        let again = pull(&db, "https://dav/cal/", &[entry("https://dav/cal/a.ics")]).unwrap();
        assert_eq!(again.pulled, 1);
        let items = db.list_calendar_items_between(0, i64::MAX, 10, 0).unwrap();
        assert_eq!(items.len(), 1);
    }

    #[test]
    fn pull_skips_empty_objects() {
        let db = Db::open_in_memory().unwrap();
        let empty = ReportEntry {
            href: "x.ics".into(),
            etag: "1".into(),
            calendar_data: "BEGIN:VCALENDAR\r\nEND:VCALENDAR\r\n".into(),
        };
        let report = pull(&db, "s", &[empty]).unwrap();
        assert_eq!(report.pulled, 0);
        assert_eq!(report.skipped, 1);
    }

    #[test]
    fn unsynced_items_excludes_known_sources() {
        let db = Db::open_in_memory().unwrap();
        // A local item with an event but no provenance.
        let event_id = db::new_id();
        db.save_event(&event_id, None, false, "Eget", "", "", None).unwrap();
        let item_id = db::new_id();
        db.save_calendar_item(&CalendarItemRow {
            runtime_type: "FixedCalendarItem".into(),
            id: item_id.to_vec(),
            name: "Eget mål".into(),
            description: String::new(),
            location: String::new(),
            event_id: Some(event_id.to_vec()),
            start: Some(1),
            end: Some(2),
            status: "confirmed".into(),
            category: "none".into(),
            color: None,
            repeat_type: "daily".into(),
            interval: 1,
            variation: 0,
            count: 0,
            until: None,
            exceptions: None,
        })
        .unwrap();
        let unsynced = unsynced_items(&db).unwrap();
        assert_eq!(unsynced.len(), 1);

        // Marking it synced removes it from the push set.
        db.save_item_source(&item_id, "caldav", "s", "href", None).unwrap();
        assert!(unsynced_items(&db).unwrap().is_empty());
    }
}