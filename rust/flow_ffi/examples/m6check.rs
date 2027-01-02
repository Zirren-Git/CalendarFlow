//! M6 check: personal event CRUD against the desktop database path.
fn main() {
    let dir = std::path::PathBuf::from(std::env::var("USERPROFILE").unwrap())
        .join(".calendarflow");
    std::fs::create_dir_all(&dir).unwrap();
    let db = dir.join("flow.db");
    let path = db.to_string_lossy().to_string();
    let id = flow_ffi::db_create_personal_event(
        path.clone(),
        "Möte med handledare".to_string(),
        1767225600000,
        1767229200000,
        "#35CDEF".to_string(),
    )
    .expect("create");
    println!("created: {id}");
    let list = flow_ffi::db_list_personal_events(path).expect("list");
    println!("events: {}", list.len());
    for e in &list {
        println!("- {} @ {} color={:?}", e.name, e.start_epoch_ms, e.color);
    }
}