# Android release pointer

- `latest.json` — current APK metadata (version, filename, sha256).
- Binary APK files live on the **server volume**, not in Git:
  - Container: `$NOTINGEN_FILES_DIR/releases/android/<filename>`
  - Default host: `/mnt/data/volumes/notingen/releases/android/`

To publish a new APK:

1. Copy `NOTINGEN-vX.Y.Z.apk` into that directory.
2. Update `latest.json` (`version`, `filename`, `sha256`, `bytes`).
3. Redeploy / restart so the app reloads the pointer (or hot-read on each request).

Optional fallback: set `NOTINGEN_APK_URL` or add `"url"` to `latest.json` when the volume file is not ready yet.

Never put keystores or signing passwords here.
