# Build & release

## Phoenix panel (server)

```bash
mix setup
mix assets.build
mix precommit
```

Production deploy (existing pattern):

1. `pg_dump` to `tmp/deploy-backup/`
2. Tag previous image `e-any-panel:before-<change>-YYYYMMDD`
3. `docker build -t e-any-panel:<change>-YYYYMMDD`
4. Stop/rename/run container; `Release.migrate`
5. Smoke `/admin/notingen` + Deneme sihirbazı

## Android APK (Capacitor)

Project root: `mobile/`

```bash
cd mobile
npm ci
npx cap sync android
# local signed build (keystore outside repo):
npx cap build android \
  --keystorepath /path/to/notingen-release.jks \
  --keystorepass "$ANDROID_KEYSTORE_PASSWORD" \
  --keystorealias notingen \
  --keystorealiaspass "$ANDROID_KEY_PASSWORD" \
  --androidreleasetype APK
```

CI: `.github/workflows/android-apk.yml` (workflow_dispatch). Needs repo secrets listed in `docs/MOBILE.md`.

Release: tag `notingen-android-vX.Y.Z`, attach `app-release-signed.apk`.

## Windows desktop (Tauri)

Project root: `native/notingen-desktop`

```bash
cd native/notingen-desktop
npm ci
npm run tauri build -- --bundles nsis
```

CI: `.github/workflows/windows-tauri.yml` (workflow_dispatch or tag `notingen-windows-v*`).
Artifact: `NOTINGEN_*_x64-setup.exe` under `native/target/release/bundle/nsis/`.

Publish to panel:

1. Copy installer to `$NOTINGEN_FILES_DIR/releases/windows/` (host: `/mnt/data/volumes/notingen/releases/windows/`).
2. Update `priv/desktop_releases/windows/latest.json` (version, filename, sha256, bytes).
3. Redeploy / restart. Download UI: `/admin/notingen/indir` → `/admin/notingen/windows`.

## Deneme sihirbazı

Every PR that changes user-visible behaviour **must** append steps under `priv/test_wizards/` (see README there).
