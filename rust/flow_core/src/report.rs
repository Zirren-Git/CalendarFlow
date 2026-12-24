//! CalDAV REPORT body building and multistatus response parsing.
//!
//! Ported from the `package:xml` walk in
//! `app/lib/api/storage/remote/caldav.dart` (`synchronize`). Pure string
//! work: the Dart side keeps HTTP and applies the parsed entries.

/// One `<response>` of a `calendar-query` REPORT: href, etag and the raw
/// iCal payload.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ReportEntry {
    pub href: String,
    pub etag: String,
    pub calendar_data: String,
}

/// The static calendar-query REPORT body, byte-identical to the Dart literal.
pub fn calendar_query_body() -> String {
    r#"
<?xml version="1.0" encoding="utf-8" ?>
<C:calendar-query xmlns:D="DAV:"
                  xmlns:C="urn:ietf:params:xml:ns:caldav">
  <D:prop>
    <D:getetag/>
    <C:calendar-data/>
  </D:prop>
  <C:filter>
    <C:comp-filter name="VCALENDAR">
      <C:comp-filter name="VEVENT"/>
      <C:comp-filter name="VTODO"/>
    </C:comp-filter>
  </C:filter>
</C:calendar-query>
"#
    .to_string()
}

fn child_by_local_name<'a, 'b>(
    node: roxmltree::Node<'a, 'b>,
    local: &str,
) -> Option<roxmltree::Node<'a, 'b>> {
    node.children()
        .find(|n| n.is_element() && n.tag_name().name() == local)
}

fn inner_text<'a, 'b>(node: roxmltree::Node<'a, 'b>) -> Option<String> {
    let mut out = String::new();
    for n in node.descendants() {
        // Only text nodes: on this roxmltree version `text()` also answers
        // for elements, which would duplicate the content.
        if n.is_text() {
            if let Some(t) = n.text() {
                out.push_str(t);
            }
        }
    }
    if out.is_empty() {
        None
    } else {
        Some(out)
    }
}

/// Parse a `multistatus` REPORT response, prefix-agnostic like the Dart walk.
pub fn parse_report(xml: &str) -> Vec<ReportEntry> {
    let doc = match roxmltree::Document::parse(xml) {
        Ok(d) => d,
        Err(_) => return Vec::new(),
    };
    let root = doc.root_element();
    if root.tag_name().name() != "multistatus" {
        return Vec::new();
    }
    let mut out = Vec::new();
    for response in root
        .children()
        .filter(|n| n.is_element() && n.tag_name().name() == "response")
    {
        let href = match child_by_local_name(response, "href").and_then(inner_text) {
            Some(h) => h,
            None => continue,
        };
        let propstat = child_by_local_name(response, "propstat");
        let prop = propstat.and_then(|ps| child_by_local_name(ps, "prop"));
        let calendar_data = prop
            .and_then(|p| child_by_local_name(p, "calendar-data"))
            .and_then(inner_text);
        let etag = prop
            .and_then(|p| child_by_local_name(p, "getetag"))
            .and_then(inner_text);
        let (Some(calendar_data), Some(etag)) = (calendar_data, etag) else {
            continue;
        };
        out.push(ReportEntry { href, etag, calendar_data });
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn golden_report_parses_one_entry() {
        let xml = include_str!("../tests/golden_sync.xml");
        let entries = parse_report(xml);
        assert_eq!(entries.len(), 1);
        assert_eq!(entries[0].href, "/cal/abc.ics");
        assert_eq!(entries[0].etag, "\"W/123\"");
        assert!(entries[0].calendar_data.contains("SUMMARY:X"));
    }

    #[test]
    fn non_multistatus_yields_nothing() {
        assert!(parse_report("<html></html>").is_empty());
        assert!(parse_report("not xml").is_empty());
    }
}
