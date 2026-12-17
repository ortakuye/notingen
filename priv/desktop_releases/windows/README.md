# Windows (Tauri) release pointer

- `latest.json` — current NSIS installer metadata (version, filename, sha256).
- Binary installer files live on the **server volume**, not in Git:
  - Container: `$NOTINGEN_FILES_DIR/releases/windows/<filename>`
  - Default host: `/mnt/data/volumes/notingen/releases/windows/`

To publish a new Windows build:

1. Run `.github/workflows/windows-tauri.yml` (workflow_dispatch or tag `notingen-windows-v*`).
2. Copy `NOTINGEN_*_x64-setup.exe` into the volume directory above.
3. Update `latest.json` (`version`, `filename`, `sha256`, `bytes`).
4. Redeploy / restart so the app reloads the pointer (or hot-read on each request).

Never put code-signing certificates or passwords here.
