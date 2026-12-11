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

## Deneme sihirbazı

Every PR that changes user-visible behaviour **must** append steps under `priv/test_wizards/` (see README there).
