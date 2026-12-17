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
npm run tauri build -- --bundles nsis
```

Windows NSIS output: `../target/release/bundle/nsis/NOTINGEN_*_x64-setup.exe`.

Publish via panel volume (`docs/BUILD.md`): copy to `$NOTINGEN_FILES_DIR/releases/windows/`, update `priv/desktop_releases/windows/latest.json`, then admins download at `/admin/notingen/indir`.

## Shortcuts

| Shortcut | Action |
| --- | --- |
| Ctrl+Y | Clipboard → note or link (SAP GUI esini) |
| Ctrl+Shift+N | Same capture |
| Tray | Open / Yank / Quit |

Login uses the panel cookie session inside the WebView (separate from API token).
