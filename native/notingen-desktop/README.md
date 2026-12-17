# NOTINGEN Desktop (Tauri 2)

Thin Rust shell: WebView loads LiveView at `NOTINGEN_URL/admin/notingen`.

## Requirements

- Rust stable, Node 20+
- Linux: `libwebkit2gtk-4.1-dev` (+ tray/appindicator deps)
- `NOTINGEN_TOKEN` for Ctrl+Y / tray clipboard capture (same as CLI)
- Optional `NOTINGEN_URL` (default `https://panel.e-any.online`)

## Dev

```bash
cd native/notingen-desktop
npm install
npm run tauri dev
```

## Release

```bash
npm run tauri build
```

## Shortcuts

| Shortcut | Action |
| --- | --- |
| Ctrl+Y | Clipboard → note or link (SAP GUI esini) |
| Ctrl+Shift+N | Same capture |
| Tray | Open / Yank / Quit |

Login uses the panel cookie session inside the WebView (separate from API token).
