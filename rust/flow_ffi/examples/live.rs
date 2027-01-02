//! Manual live check of the canteen fetches. Run with:
//!   cargo run -p flow_ffi --example live
fn main() {
    {
        let rt = tokio::runtime::Runtime::new().unwrap();
        let html = rt.block_on(async {
            let response = reqwest::Client::new()
                .get(flow_core::food::TORSLANDA_MENU_URL)
                .send()
                .await;
            match response {
                Ok(r) => r.text().await.unwrap_or_default(),
                Err(e) => format!("ERR {e}"),
            }
        });
        std::fs::write("C:/cflow/torslanda.html", &html).unwrap(); eprintln!("html len {}", html.len());
        eprintln!("castit-day count {}", html.matches("castit-day").count());
        eprintln!("section count {}", html.matches("<section").count());
        if let Some(i) = html.find("<section") {
            let end = (i + 500).min(html.len());
            eprintln!("snippet: {}", html[i..end].replace('\n', " "));
        }
    }
    match flow_ffi::food_fetch_torslanda("sv".to_string()) {
        Ok(menu) => println!("Torslanda: vecka {0} år {1} med {2} dagar", menu.iso_week, menu.iso_week_year, menu.days.len()),
        Err(e) => println!("Torslanda failed: {e}"),
    }
    let scope_rt = tokio::runtime::Runtime::new().unwrap();
    match flow_ffi::skola24_fetch_scope("goteborgstekniskacollege.skola24.se".to_string(), "Göteborgs Tekniska College".to_string()) {
        Ok(scope) => println!("Skola24 scope ok: {} chars", scope.len()),
        Err(e) => println!("Skola24 scope failed: {e}"),
    }
    match flow_ffi::food_fetch_lindholmen() {
        Ok(list) => println!("Lindholmen: {} restaurants", list.len()),
        Err(e) => println!("Lindholmen failed: {e}"),
    }
}