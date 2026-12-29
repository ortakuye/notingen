//! Thin HTTP client for NOTINGEN panel `/api/*`.
//! Token never logged.

use anyhow::{bail, Context, Result};
use serde_json::{json, Value};

#[derive(Clone, Debug)]
pub struct Config {
    pub base_url: String,
    pub token: String,
}

impl Config {
    pub fn from_env() -> Result<Self> {
        let base_url = std::env::var("NOTINGEN_URL")
            .unwrap_or_else(|_| "https://notingen.com".into())
            .trim_end_matches('/')
            .to_string();
        let token = std::env::var("NOTINGEN_TOKEN")
            .map(|s| s.trim().to_string())
            .unwrap_or_default();
        if token.is_empty() {
            bail!("NOTINGEN_TOKEN required (panel → API tokens)");
        }
        Ok(Self { base_url, token })
    }

    pub fn with(base_url: impl Into<String>, token: impl Into<String>) -> Result<Self> {
        let base_url = base_url.into().trim_end_matches('/').to_string();
        let token = token.into().trim().to_string();
        if token.is_empty() {
            bail!("NOTINGEN_TOKEN required (panel → API tokens)");
        }
        Ok(Self { base_url, token })
    }
}

pub struct Client {
    cfg: Config,
    http: reqwest::blocking::Client,
}

impl Client {
    pub fn new(cfg: Config) -> Result<Self> {
        let http = reqwest::blocking::Client::builder()
            .user_agent(concat!("notingen-client/", env!("CARGO_PKG_VERSION")))
            .timeout(std::time::Duration::from_secs(30))
            .build()?;
        Ok(Self { cfg, http })
    }

    pub fn base_url(&self) -> &str {
        &self.cfg.base_url
    }

    pub fn get(&self, path: &str) -> Result<Value> {
        let url = format!("{}{}", self.cfg.base_url, path);
        let res = self
            .http
            .get(&url)
            .bearer_auth(&self.cfg.token)
            .send()
            .with_context(|| format!("GET {url}"))?;
        json_response(res)
    }

    pub fn post(&self, path: &str, body: &Value) -> Result<Value> {
        let url = format!("{}{}", self.cfg.base_url, path);
        let res = self
            .http
            .post(&url)
            .bearer_auth(&self.cfg.token)
            .json(body)
            .send()
            .with_context(|| format!("POST {url}"))?;
        json_response(res)
    }

    pub fn patch(&self, path: &str, body: &Value) -> Result<Value> {
        let url = format!("{}{}", self.cfg.base_url, path);
        let res = self
            .http
            .patch(&url)
            .bearer_auth(&self.cfg.token)
            .json(body)
            .send()
            .with_context(|| format!("PATCH {url}"))?;
        json_response(res)
    }

    pub fn list_notes(&self) -> Result<Value> {
        self.get("/api/notes")
    }

    pub fn create_note(&self, title: &str, body: &str, folder: &str) -> Result<Value> {
        self.post(
            "/api/notes",
            &json!({ "title": title, "body": body, "folder": folder }),
        )
    }

    pub fn list_hub_notes(&self, q: &str, tag: &str) -> Result<Value> {
        let mut path = String::from("/api/hub/notes");
        let mut parts = Vec::new();
        if !q.is_empty() {
            parts.push(format!("q={}", urlencoding_lite(q)));
        }
        if !tag.is_empty() {
            parts.push(format!("tag={}", urlencoding_lite(tag)));
        }
        if !parts.is_empty() {
            path.push('?');
            path.push_str(&parts.join("&"));
        }
        self.get(&path)
    }

    pub fn read_hub_note(&self, id: &str) -> Result<Value> {
        self.get(&format!("/api/hub/notes/{id}"))
    }

    pub fn create_hub_note(&self, title: &str, body: &str, tags: &str) -> Result<Value> {
        self.post(
            "/api/hub/notes",
            &json!({ "title": title, "body": body, "tags": tags }),
        )
    }

    pub fn update_hub_note_tags(&self, id: &str, tags: &str) -> Result<Value> {
        self.patch(&format!("/api/hub/notes/{id}"), &json!({ "tags": tags }))
    }

    pub fn list_hashtags(&self) -> Result<Value> {
        self.get("/api/hub/hashtags")
    }

    pub fn list_links(&self) -> Result<Value> {
        self.get("/api/links")
    }

    pub fn create_link(
        &self,
        url: &str,
        title: Option<&str>,
        note: Option<&str>,
        folder: &str,
        tags: &str,
    ) -> Result<Value> {
        let mut body = json!({ "url": url, "folder": folder, "tags": tags });
        if let Some(t) = title {
            body["title"] = json!(t);
        }
        if let Some(n) = note {
            body["note"] = json!(n);
        }
        self.post("/api/links", &body)
    }

    pub fn reminders(&self) -> Result<Value> {
        self.get("/api/reminders")
    }

    /// URL → link; otherwise note (title = first line, body = rest or full text).
    pub fn capture(&self, text: &str, extra_body: Option<&str>) -> Result<CaptureResult> {
        let text = text.trim();
        if text.is_empty() {
            bail!("empty capture");
        }
        if looks_like_url(text) {
            let v = self.create_link(text, None, extra_body, "", "")?;
            Ok(CaptureResult::Link(v))
        } else {
            let (title, body) = split_title_body(text, extra_body);
            let v = self.create_note(&title, &body, "")?;
            Ok(CaptureResult::Note(v))
        }
    }
}

#[derive(Debug)]
pub enum CaptureResult {
    Link(Value),
    Note(Value),
}

pub fn looks_like_url(s: &str) -> bool {
    let s = s.trim();
    s.starts_with("http://") || s.starts_with("https://")
}

fn split_title_body(text: &str, extra: Option<&str>) -> (String, String) {
    let mut lines = text.lines();
    let title = lines
        .next()
        .unwrap_or("Nota")
        .chars()
        .take(120)
        .collect::<String>();
    let rest: String = lines.collect::<Vec<_>>().join("\n");
    let body = match extra {
        Some(e) if !e.is_empty() && rest.is_empty() => e.to_string(),
        Some(e) if !e.is_empty() => format!("{rest}\n{e}"),
        _ => rest,
    };
    (title, body)
}

fn urlencoding_lite(value: &str) -> String {
    value
        .bytes()
        .map(|b| match b {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'_' | b'.' | b'~' => {
                (b as char).to_string()
            }
            _ => format!("%{b:02X}"),
        })
        .collect()
}

fn json_response(res: reqwest::blocking::Response) -> Result<Value> {
    let status = res.status();
    let text = res.text().unwrap_or_default();
    if !status.is_success() {
        bail!("HTTP {status}: {text}");
    }
    if text.trim().is_empty() {
        return Ok(json!({}));
    }
    serde_json::from_str(&text).with_context(|| format!("invalid JSON: {text}"))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn url_detect() {
        assert!(looks_like_url("https://a.b/c"));
        assert!(!looks_like_url("not a url"));
    }

    #[test]
    fn title_split() {
        let (t, b) = split_title_body("Baslik\nSatir2", None);
        assert_eq!(t, "Baslik");
        assert_eq!(b, "Satir2");
    }
}
