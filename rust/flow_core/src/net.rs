//! A fixed DNS-over-HTTPS resolver for platforms whose in-app resolver path
//! is unreliable. The Android emulator blocked UDP/53 from app sockets
//! (EPERM) and the system resolver answered the shell but not the app with
//! "No address associated with hostname", so the app queries Cloudflare
//! over HTTPS against a hardcoded address instead.

use reqwest::dns::{Addrs, Name, Resolve, Resolving};
use std::net::{IpAddr, Ipv4Addr, SocketAddr};
use std::sync::Arc;

/// The DoH endpoint, connected to by address so no DNS is needed for it.
const DOH_URL: &str = "https://cloudflare-dns.com/dns-query";
const DOH_HOST: &str = "cloudflare-dns.com";
fn doh_ips() -> Vec<IpAddr> {
    vec![IpAddr::V4(Ipv4Addr::new(1, 1, 1, 1)), IpAddr::V4(Ipv4Addr::new(1, 0, 0, 1))]
}

fn doh_client() -> reqwest::Client {
    let mut builder = reqwest::Client::builder();
    for ip in doh_ips() {
        builder = builder.resolve(DOH_HOST, SocketAddr::new(ip, 443));
    }
    builder.build().expect("doh client builds")
}

/// Resolves every name through Cloudflare DNS-over-HTTPS.
pub struct PublicDns;

impl Resolve for PublicDns {
    fn resolve(&self, name: Name) -> Resolving {
        let host = name.as_str().to_string();
        Box::pin(async move {
            let client = doh_client();
            let response = client
                .get(DOH_URL)
                .header("accept", "application/dns-json")
                .query(&[("name", host.as_str()), ("type", "A")])
                .send()
                .await
                .map_err(|e| flatten(e))?;
            let body: serde_json::Value = response.json().await.map_err(|e| flatten2(e))?;
            let mut addrs = Vec::new();
            if let Some(answer) = body.get("Answer").and_then(|a| a.as_array()) {
                for entry in answer {
                    if let Some(data) = entry.get("data").and_then(|d| d.as_str()) {
                        if let Ok(ip) = data.parse::<IpAddr>() {
                            addrs.push(SocketAddr::new(ip, 0));
                        }
                    }
                }
            }
            if addrs.is_empty() {
                return Err(format!("no A record for {host}").into());
            }
            Ok(Box::new(addrs.into_iter()) as Addrs)
        })
    }
}

/// A reqwest client that bypasses the platform resolver.
pub fn http_client() -> reqwest::Client {
    reqwest::Client::builder()
        .dns_resolver(Arc::new(PublicDns))
        .build()
        .expect("reqwest client builds")
}
/// Flattens an error chain into one readable string.
fn flatten(e: reqwest::Error) -> String {
    use std::error::Error as _;
    let mut msg = e.to_string();
    let mut src = e.source();
    while let Some(s) = src {
        msg = format!("{msg}: {s}");
        src = s.source();
    }
    msg
}

fn flatten2<E: std::fmt::Display>(e: E) -> String {
    e.to_string()
}