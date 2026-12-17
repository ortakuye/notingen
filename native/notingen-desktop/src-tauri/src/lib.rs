//! NOTINGEN Tauri shell — LiveView in WebView + tray / Ctrl+Y capture.

use notingen_client::{Client, Config};
use serde::Serialize;
use std::sync::Mutex;
use tauri::menu::{Menu, MenuItem};
use tauri::tray::TrayIconBuilder;
use tauri::{AppHandle, Manager, State};
use tauri_plugin_clipboard_manager::ClipboardExt;
use tauri_plugin_global_shortcut::{Code, GlobalShortcutExt, Modifiers, Shortcut, ShortcutState};
use tauri_plugin_notification::NotificationExt;

struct AppState {
    base_url: String,
}

#[derive(Serialize)]
struct CaptureOut {
    kind: String,
    ok: bool,
    message: String,
}

fn api_client(base_url: &str) -> Result<Client, String> {
    let token = std::env::var("NOTINGEN_TOKEN").unwrap_or_default();
    if token.trim().is_empty() {
        return Err(
            "NOTINGEN_TOKEN eksik. CLI ile aynı: export NOTINGEN_TOKEN=eany_…".into(),
        );
    }
    let cfg = Config::with(base_url, token).map_err(|e| e.to_string())?;
    Client::new(cfg).map_err(|e| e.to_string())
}

fn capture_text(app: &AppHandle, text: &str) -> CaptureOut {
    let state = app.state::<Mutex<AppState>>();
    let base = state.lock().map(|s| s.base_url.clone()).unwrap_or_else(|_| {
        std::env::var("NOTINGEN_URL").unwrap_or_else(|_| "https://panel.e-any.online".into())
    });

    let text = text.trim();
    if text.is_empty() {
        return CaptureOut {
            kind: "empty".into(),
            ok: false,
            message: "Seçim/pano boş".into(),
        };
    }

    match api_client(&base) {
        Ok(client) => match client.capture(text, None) {
            Ok(notingen_client::CaptureResult::Link(_)) => CaptureOut {
                kind: "link".into(),
                ok: true,
                message: "Bağlantı kaydedildi".into(),
            },
            Ok(notingen_client::CaptureResult::Note(_)) => CaptureOut {
                kind: "note".into(),
                ok: true,
                message: "Not kaydedildi".into(),
            },
            Err(e) => CaptureOut {
                kind: "error".into(),
                ok: false,
                message: e.to_string(),
            },
        },
        Err(e) => CaptureOut {
            kind: "error".into(),
            ok: false,
            message: e,
        },
    }
}

fn notify(app: &AppHandle, title: &str, body: &str) {
    let _ = app
        .notification()
        .builder()
        .title(title)
        .body(body)
        .show();
}

fn show_main(app: &AppHandle) {
    if let Some(win) = app.get_webview_window("main") {
        let _ = win.show();
        let _ = win.set_focus();
    }
}

fn yank_from_clipboard(app: &AppHandle) {
    let text = app
        .clipboard()
        .read_text()
        .unwrap_or_default();
    let out = capture_text(app, &text);
    notify(
        app,
        if out.ok { "NOTINGEN" } else { "NOTINGEN — hata" },
        &out.message,
    );
}

#[tauri::command]
fn yank_clipboard(app: AppHandle) -> CaptureOut {
    let text = app.clipboard().read_text().unwrap_or_default();
    let out = capture_text(&app, &text);
    notify(
        &app,
        if out.ok { "NOTINGEN" } else { "NOTINGEN — hata" },
        &out.message,
    );
    out
}

#[tauri::command]
fn yank_text(app: AppHandle, text: String) -> CaptureOut {
    let out = capture_text(&app, &text);
    notify(
        &app,
        if out.ok { "NOTINGEN" } else { "NOTINGEN — hata" },
        &out.message,
    );
    out
}

#[tauri::command]
fn panel_url(state: State<'_, Mutex<AppState>>) -> String {
    state
        .lock()
        .map(|s| format!("{}/admin/notingen", s.base_url.trim_end_matches('/')))
        .unwrap_or_else(|_| "https://panel.e-any.online/admin/notingen".into())
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    let base_url = std::env::var("NOTINGEN_URL")
        .unwrap_or_else(|_| "https://panel.e-any.online".into())
        .trim_end_matches('/')
        .to_string();

    tauri::Builder::default()
        .plugin(tauri_plugin_opener::init())
        .plugin(tauri_plugin_clipboard_manager::init())
        .plugin(tauri_plugin_notification::init())
        .plugin(tauri_plugin_global_shortcut::Builder::new().build())
        .manage(Mutex::new(AppState {
            base_url: base_url.clone(),
        }))
        .invoke_handler(tauri::generate_handler![yank_clipboard, yank_text, panel_url])
        .setup(|app| {
            let handle = app.handle().clone();

            let open_i = MenuItem::with_id(app, "open", "NOTINGEN'i aç", true, None::<&str>)?;
            let yank_i = MenuItem::with_id(
                app,
                "yank",
                "Panodan kaydet (Ctrl+Y)",
                true,
                None::<&str>,
            )?;
            let quit_i = MenuItem::with_id(app, "quit", "Çıkış", true, None::<&str>)?;
            let menu = Menu::with_items(app, &[&open_i, &yank_i, &quit_i])?;

            let _tray = TrayIconBuilder::new()
                .icon(app.default_window_icon().unwrap().clone())
                .menu(&menu)
                .tooltip("NOTINGEN")
                .on_menu_event(move |app, event| match event.id.as_ref() {
                    "open" => show_main(app),
                    "yank" => yank_from_clipboard(app),
                    "quit" => app.exit(0),
                    _ => {}
                })
                .build(app)?;

            // SAP GUI Ctrl+Y esini — panodaki seçimi kaydet
            let ctrl_y = Shortcut::new(Some(Modifiers::CONTROL), Code::KeyY);
            let ctrl_shift_n = Shortcut::new(
                Some(Modifiers::CONTROL.union(Modifiers::SHIFT)),
                Code::KeyN,
            );

            let h1 = handle.clone();
            app.global_shortcut().on_shortcut(ctrl_y, move |_app, _shortcut, event| {
                if event.state == ShortcutState::Pressed {
                    yank_from_clipboard(&h1);
                }
            })?;

            let h2 = handle.clone();
            app.global_shortcut()
                .on_shortcut(ctrl_shift_n, move |_app, _shortcut, event| {
                    if event.state == ShortcutState::Pressed {
                        yank_from_clipboard(&h2);
                    }
                })?;

            Ok(())
        })
        .run(tauri::generate_context!())
        .expect("error while running NOTINGEN desktop");
}
