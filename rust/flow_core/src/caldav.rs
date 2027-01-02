//! CalDAV transport, ported from `app/lib/api/storage/remote/caldav.dart`.
//!
//! The read path already parses in Rust: `report.rs` turns a multistatus
//! REPORT body into href/etag/calendar-data entries and `ical.rs` turns each
//! payload into items and notes. `write.rs` formats outgoing payloads. This
//! module adds the HTTP half: REPORT, PUT and DELETE with authorization,
//! plus the object-path and auth helpers the Dart layer owned.

use crate::report::{self, ReportEntry};

/// Base64url encoding without padding, like the Dart `base64UrlEncode`.
pub fn base64url(bytes: &[u8]) -> String {
    const ALPHABET: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
    let mut out = String::new();
    for chunk in bytes.chunks(3) {
        let b0 = chunk[0] as u32;
        let b1 = if chunk.len() > 1 { chunk[1] as u32 } else { 0 };
        let b2 = if chunk.len() > 2 { chunk[2] as u32 } else { 0 };
        let triple = (b0 << 16) | (b1 << 8) | b2;
        out.push(ALPHABET[((triple >> 18) & 63) as usize] as char);
        out.push(ALPHABET[((triple >> 12) & 63) as usize] as char);
        if chunk.len() > 1 {
            out.push(ALPHABET[((triple >> 6) & 63) as usize] as char);
        }
        if chunk.len() > 2 {
            out.push(ALPHABET[(triple & 63) as usize] as char);
        }
    }
    out
}

/// The path of the calendar object that stores one local event id.
///
/// The filename is the base64url of the id, like the Dart
/// `_calendarObjectPath`. A stored `CalDavExtraProperties.path` wins over
/// this; the caller checks that before calling.
pub fn calendar_object_path(collection: &str, id: &[u8]) -> String {
    let filename = format!("{}.ics", base64url(id));
    if collection.ends_with('/') {
        format!("{collection}{filename}")
    } else {
        format!("{collection}/{filename}")
    }
}

/// Authorization for a CalDAV server.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum CalDavAuth {
    /// HTTP Basic, the form the Dart app stores.
    Basic { user: String, pass: String },
}

impl CalDavAuth {
    /// The value of the `Authorization` header.
    pub fn header(&self) -> String {
        match self {
            CalDavAuth::Basic { user, pass } => {
                format!("Basic {}", base64url_of_credentials(user, pass))
            }
        }
    }
}

fn base64url_of_credentials(user: &str, pass: &str) -> String {
    // Credentials use standard base64 with padding in the HTTP Basic scheme;
    // the Dart layer used `base64Encode`, so match it exactly.
    const ALPHABET: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let bytes = format!("{user}:{pass}").into_bytes();
    let mut out = String::new();
    for chunk in bytes.chunks(3) {
        let b0 = chunk[0] as u32;
        let b1 = if chunk.len() > 1 { chunk[1] as u32 } else { 0 };
        let b2 = if chunk.len() > 2 { chunk[2] as u32 } else { 0 };
        let triple = (b0 << 16) | (b1 << 8) | b2;
        out.push(ALPHABET[((triple >> 18) & 63) as usize] as char);
        out.push(ALPHABET[((triple >> 12) & 63) as usize] as char);
        if chunk.len() > 1 {
            out.push(ALPHABET[((triple >> 6) & 63) as usize] as char);
        }
        if chunk.len() > 2 {
            out.push(ALPHABET[(triple & 63) as usize] as char);
        }
    }
    // Padding.
    let remainder = bytes.len() % 3;
    if remainder == 1 {
        out.push('=');
        out.push('=');
    } else if remainder == 2 {
        out.push('=');
    }
    out
}

/// Anything that can go wrong while talking to a CalDAV server.
#[derive(Debug, PartialEq, Eq)]
pub enum CalDavError {
    /// The server answered with an unexpected status.
    Http(u16, &'static str),
    /// The HTTP layer failed.
    Transport(String),
    /// A REPORT body did not parse.
    BadReport(String),
}

impl std::fmt::Display for CalDavError {
    fn fmt(&self, f: &mut std::fmt::Formatter) -> std::fmt::Result {
        match self {
            CalDavError::Http(code, what) => write!(f, "CalDAV {what} answered HTTP {code}."),
            CalDavError::Transport(msg) => write!(f, "CalDAV transport failed: {msg}"),
            CalDavError::BadReport(msg) => write!(f, "CalDAV report did not parse: {msg}"),
        }
    }
}

impl std::error::Error for CalDavError {}

type CalDavResult<T> = Result<T, CalDavError>;

/// A CalDAV connection: one calendar collection on one server.
pub struct CalDavClient {
    http: reqwest::Client,
    /// Full URL of the calendar collection, e.g. `https://host/dav/cal/`.
    collection_url: String,
    auth: CalDavAuth,
}

impl CalDavClient {
    /// A client for `collection_url` with `auth`.
    pub fn new(collection_url: &str, auth: CalDavAuth) -> Self {
        CalDavClient {
            http: reqwest::Client::new(),
            collection_url: collection_url.to_string(),
            auth,
        }
    }

    /// The collection URL this client was built with.
    pub fn collection_url(&self) -> &str {
        &self.collection_url
    }

    /// The stored path of the object for `id`, when it differs from the
    /// derived one; the caller passes `stored` from CalDavExtraProperties.
    pub fn object_path(&self, id: &[u8], stored: Option<&str>) -> String {
        match stored {
            Some(path) if !path.is_empty() => path.to_string(),
            _ => calendar_object_path(&self.collection_url, id),
        }
    }

    /// REPORTs the calendar-query body and parses the multistatus.
    pub async fn sync_report(&self) -> CalDavResult<Vec<ReportEntry>> {
        let response = self
            .http
            .request(
                reqwest::Method::from_bytes(b"REPORT").unwrap(),
                &self.collection_url,
            )
            .header("Content-Type", "application/xml; charset=utf-8")
            .header("Depth", "1")
            .header("Authorization", self.auth.header())
            .body(report::calendar_query_body())
            .send()
            .await
            .map_err(|e| CalDavError::Transport(e.to_string()))?;
        let status = response.status().as_u16();
        if status != 200 && status != 207 {
            return Err(CalDavError::Http(status, "REPORT"));
        }
        let body = response
            .text()
            .await
            .map_err(|e| CalDavError::Transport(e.to_string()))?;
        Ok(report::parse_report(&body))
    }

    /// PUTs one calendar object and reports the new etag.
    pub async fn put_object(&self, path: &str, body: &str) -> CalDavResult<String> {
        let response = self
            .http
            .put(path)
            .header("Content-Type", "text/calendar; charset=utf-8")
            .header("Authorization", self.auth.header())
            .body(body.to_string())
            .send()
            .await
            .map_err(|e| CalDavError::Transport(e.to_string()))?;
        let status = response.status().as_u16();
        if status != 200 && status != 201 && status != 204 {
            return Err(CalDavError::Http(status, "PUT"));
        }
        Ok(response
            .headers()
            .get("etag")
            .and_then(|v| v.to_str().ok())
            .unwrap_or("")
            .to_string())
    }

    /// DELETEs one calendar object.
    pub async fn delete_object(&self, path: &str) -> CalDavResult<()> {
        let response = self
            .http
            .delete(path)
            .header("Authorization", self.auth.header())
            .send()
            .await
            .map_err(|e| CalDavError::Transport(e.to_string()))?;
        let status = response.status().as_u16();
        if status != 200 && status != 204 && status != 404 {
            return Err(CalDavError::Http(status, "DELETE"));
        }
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn base64url_matches_rfc4648_vectors() {
        assert_eq!(base64url(b""), "");
        assert_eq!(base64url(b"f"), "Zg");
        assert_eq!(base64url(b"fo"), "Zm8");
        assert_eq!(base64url(b"foo"), "Zm9v");
        assert_eq!(base64url(b"foob"), "Zm9vYg");
        assert_eq!(base64url(b"fooba"), "Zm9vYmE");
        assert_eq!(base64url(b"foobar"), "Zm9vYmFy");
        // The url-safe alphabet replaces + and /.
        assert_eq!(base64url(&[0xFB, 0xFF, 0xFE]), "-__-");
    }

    #[test]
    fn object_path_joins_collection_and_id() {
        let id = [1u8, 2, 3];
        let path = calendar_object_path("https://host/dav/cal/", &id);
        assert!(path.starts_with("https://host/dav/cal/"));
        assert!(path.ends_with(".ics"));
        let joined = calendar_object_path("https://host/dav/cal", &id);
        assert!(joined.starts_with("https://host/dav/cal/"));
    }

    #[test]
    fn basic_auth_header_is_padded_base64() {
        let auth = CalDavAuth::Basic { user: "alu".into(), pass: "sakerhet".into() };
        // "alu:sakerhet" in standard base64.
        assert_eq!(auth.header(), "Basic YWx1OnNha2VyaGV0");
    }
}