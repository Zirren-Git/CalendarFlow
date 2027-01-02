//! HTTP half of the GTC provschema service.
//!
//! The parser lives in `gtc.rs`; this module only fetches the two HTML pages
//! the legacy service serves.

use crate::gtc::{self, GtcClass, GtcError, GtcSchedule};

/// Base URL of the legacy GTC provschema pages.
const GTC_BASE: &str = "https://www.gtc.com/provschema";

/// Fetches the classes advertised by GTC.
pub async fn fetch_classes() -> Result<Vec<GtcClass>, GtcError> {
    let html = get(&format!("{GTC_BASE}/provschema.asp")).await?;
    Ok(gtc::parse_gtc_class_list(&html))
}

/// Fetches and parses the schedule of one class.
pub async fn fetch_schedule(class_code: &str) -> Result<GtcSchedule, GtcError> {
    let url = format!("{GTC_BASE}/kalender.asp?klass={class_code}");
    let html = get(&url).await?;
    gtc::parse_gtc_schedule(&html, class_code, None)
}

async fn get(url: &str) -> Result<String, GtcError> {
    let client = crate::net::http_client();
    let response = client
        .get(url)
        .send()
        .await
        .map_err(|e| GtcError::Format(e.to_string()))?;
    let status = response.status().as_u16();
    if status != 200 {
        return Err(GtcError::Format(format!("GTC answered HTTP {status}.")));
    }
    response
        .text()
        .await
        .map_err(|e| GtcError::Format(e.to_string()))
}