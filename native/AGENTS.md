# Native shells (Rust)

## Purpose
Desktop (Tauri, later) and CLI clients that talk to the Elixir NOTINGEN API/MCP. No business logic duplication — SSOT stays on the panel.

## Ownership
- `native/notingen-client/` — shared `/api` client
- `native/notingen-cli/` — `notingen` binary
- `native/notingen-desktop/` — Tauri 2 shell (LiveView URL + tray + Ctrl+Y)

## Local Contracts
- Auth: `NOTINGEN_TOKEN` + optional `NOTINGEN_URL` (default `https://notingen.com`)
- Prefer `rustls-tls`; never log tokens
- Elixir First for domain rules; Rust for OS/CLI/desktop shell
- Workspace: `native/Cargo.toml` members include cli + desktop src-tauri

## Work Guidance
- Keep CLI/desktop thin: HTTP to `/api/*` (MCP later)
- Hub notes: `notingen notes …` and `notingen hashtags` → `/api/hub/notes`. Portable agent CLI: `cli/notingen`
- Chrome extension (if any) stays separate JS glue → same API
- Plan: `docs/briefs/NOTINGEN-TAURI-CLI-PLAN-v1.0.md`

## Verification
```bash
cd native && cargo test -p notingen-client && cargo build -p notingen --release
./target/release/notingen status
cd notingen-desktop && npm install && npm run tauri build
```

## Child DOX Index
- `docs/CLI.md`, `docs/ARCHITECTURE.md`, ADR 007
