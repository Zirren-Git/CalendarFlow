use flow_core::ical;

#[test]
fn golden_ical_parses_event_and_todo() {
    let doc = ical::parse_ical(include_str!("golden_sync.ics"));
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