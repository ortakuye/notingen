# ADR 001 — First mobile shell: Capacitor (not Tauri / Flutter / LVN)

- **Status:** Accepted (2026-12-12)
- **Context:** Need an installable Android APK without rewriting LiveView; long-term may want Rust Core + multi-desktop.
- **Decision:** Ship **Capacitor** Android app `online.eany.notingen` loading the production LiveView URL. Keep PWA. Defer Tauri until a Tauri-independent Rust Core exists. Do not use LiveView Native (archived 2026-02). Do not rewrite UI in Flutter/RN now.
- **Consequences:** Fast APK; native plugins via Capacitor; risk of WebView limits — mitigate with Kotlin plugins later. Tauri remains a valid future distribution target.
- **Sources:** [Capacitor](https://capacitorjs.com/docs), [Tauri 2](https://v2.tauri.app/blog/tauri-20/), [LVN archived](https://github.com/liveview-native/live_view_native).
