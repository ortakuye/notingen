# NOTINGEN architecture

**North star:** Elixir First. Keep cores independent. Distribute with the thinnest shell that preserves LiveView today; go native where OS security requires it.

## Current stack (as of 2026-12-12)

| Layer | Technology | Notes |
| --- | --- | --- |
| Backend | Elixir / Phoenix 1.8 | Auth, Hub, Content blocks, Cards, Messaging, Match, VaultRequests, MCP |
| Realtime | Phoenix PubSub / LiveView / Presence | Chat latency, inbox, typing |
| Web UI | Phoenix LiveView + HEEx + TipTap | Mobile shell already first-class |
| DB | PostgreSQL | Owner-scoped; Cloak AES-GCM field encryption |
| Secrets product | Vaultwarden link + local Cloak passwords + vault_request | AI never gets plaintext in tool responses |
| PWA | Service worker network-only + offline shell page | No caching of auth HTML / note bodies |
| Mobile distribution (new) | **Capacitor** Android shell → `online.eany.notingen` | Loads `https://panel.e-any.online` |

## Decision table vs proposed “Elixir + Rust Core + Tauri” stack

| Area | Today | Proposed | Decision | Why |
| --- | --- | --- | --- | --- |
| Backend / AI / MCP / messaging | Elixir/Phoenix | Elixir/Phoenix | **KEEP** | Already matches vision; realtime & OTP fit Human Gateway later |
| Universal Card / Providers | `EAnyPanel.Cards` + Native providers | Same | **KEEP / IMPROVE** | Interface-agnostic already; expand capabilities without UI rewrite |
| Web UI | LiveView | LiveView | **KEEP** | Working mobile UX; do not rewrite for first APK |
| Field encryption | Cloak (AES-GCM) | Rust crypto | **KEEP** now · **ADD** Rust Core later | Cloak is audited libs; Rust Core only when offline vault / SSH needs shared native crypto |
| Device offline notes | DeviceVault (browser) | SQLite local-first | **IMPROVE** | Capacitor + SQLite/plugin path later; no data migration yet |
| Central data | Postgres | Postgres | **KEEP** | No irreversible migration |
| App shell (Android first) | PWA only | Tauri 2 | **ADD Capacitor now** · **DEFER Tauri** | Capacitor ships installable APK wrapping LiveView without rewriting UI; Tauri mobile OK but heavier CI/tooling and Rust Core not ready |
| Rust Core | — | Crypto/SSH/offline | **ADD (stub/ADR)** · implement later | Must be Tauri-independent library when introduced |
| LiveView Native | — | LVN | **DEFER / avoid** | Upstream **archived** 2026-02-10; discontinued ([repo](https://github.com/liveview-native/live_view_native)) |
| Flutter / RN UI | — | Full client | **DEFER** | Would rewrite working LiveView; keep for optional future clients talking REST/MCP |
| Human Gateway | Capability stub | Full | **DEFER** | Roadmap Later; needs İlker approval |

## Shell framework comparison (official sources)

| Option | Status | License | Fit for NOTINGEN | Verdict |
| --- | --- | --- | --- | --- |
| **Capacitor** | Active (Ionic) | MIT | Wraps existing LiveView URL; native plugins (push, biometrics) | **Chosen for first APK** — [docs](https://capacitorjs.com/docs) |
| **Tauri 2** | Stable; mobile supported | Apache-2.0 / MIT | Great long-term with Rust Core; mobile DX & GH action still maturing | **Future distribution** when Rust Core exists — [v2](https://v2.tauri.app/), [mobile notes](https://v2.tauri.app/blog/tauri-20/) |
| **Flutter** | Active | BSD-3 | New UI in Dart | Rewrite cost too high now — [FAQ](https://docs.flutter.dev/resources/faq) |
| **React Native / Expo** | Active | MIT | New UI in JS | Same rewrite cost — [RN license](https://github.com/facebook/react-native/blob/main/LICENSE) |
| **PWA** | Live today | — | Installable browser app | **KEEP** alongside APK |
| **LiveView Native** | **Archived / discontinued** | MIT | — | **Do not depend** — [archive](https://github.com/liveview-native/live_view_native) |
| Native Kotlin/Swift | Always | — | Plugins / Keystore / Share | **ADD where needed** inside Capacitor (then reusable from Tauri plugins) |

## Independence rules (permanent)

1. Universal Card Engine stays UI-framework-agnostic (`EAnyPanel.Cards`).
2. Provider adapters stay behind Elixir interfaces.
3. Any Rust Core must be a plain crate usable from Capacitor JNI / Tauri / CLI — not inside Tauri only.
4. Elixir backend never assumes a specific mobile shell.
5. Version APIs (`/api`, MCP tools); no silent contract breaks.
6. User data stays in Postgres + explicit exports — no technology lock-in.

## Platform roadmap (Elixir + Rust)

| Surface | Tech | Status |
| --- | --- | --- |
| Server / LiveView / MCP / API | Elixir | Live |
| CLI `notingen` | Rust → `/api` | `native/notingen-cli` (ADR 007) |
| Desktop | Tauri 2 (Rust) wrap LiveView | Next |
| Android | Capacitor WebView | Now; Tauri Mobile later |
| Chrome extension | Optional thin MV3 → API | Later (not required for bookmark if CLI/desktop) |

See `docs/adr/007-elixir-rust-shells.md`, `docs/CLI.md`.
