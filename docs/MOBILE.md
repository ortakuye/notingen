# NOTINGEN mobile

## Package identity (permanent)

| Field | Value |
| --- | --- |
| Android applicationId / package | **`online.eany.notingen`** |
| App name | NOTINGEN |
| First shell | Capacitor (WebView → `https://notingen.com`) |
| Signing alias | `notingen` |

Do **not** change `online.eany.notingen` after Play Console registration.

## What the first APK is

- A thin Capacitor Android app that opens the live NOTINGEN panel.
- Same auth, LiveView, messaging, vault approvals as the website.
- Not a UI rewrite. Native plugins come next (push, biometrics, share).

## Signing keys (never in Git)

- Release keystore for this agent run was generated at:
  - **`/home/ubuntu/.notingen-signing/notingen-release.jks`** (host path, outside repo)
  - Password file: `/home/ubuntu/.notingen-signing/storepass.txt` (chmod 600)
- Also mirrored for handover under `/opt/cursor/artifacts/` as `notingen-release.jks.b64` (base64) — **move to a password manager / Infisical; delete from shared disks**.
- Recommended GitHub Actions secrets (Settings → Secrets):
  - `ANDROID_KEYSTORE_BASE64`
  - `ANDROID_KEYSTORE_PASSWORD`
  - `ANDROID_KEY_ALIAS` = `notingen`
  - `ANDROID_KEY_PASSWORD`
- This agent could **not** write repo secrets (HTTP 403). İlker must paste secrets once.

## Install on phone (preferred)

1. Login at https://notingen.com
2. Open **Uygulama indir** (`/admin/notingen/indir`) or the home **İndir** link.
3. Download APK from `/admin/notingen/apk` (authenticated; not public).
4. Chrome → allow unknown apps → open the file → install.
5. Open NOTINGEN → login → **Deneme sihirbazı**.

APK binary path on server: `$NOTINGEN_FILES_DIR/releases/android/` or `$NOTINGEN_APK_DIR` (see `priv/mobile_releases/android/README.md`). If the file is missing, `NOTINGEN_APK_URL` or `latest.json` `url` can point at a release mirror; otherwise the download page shows a clear missing-file status.

Windows Tauri installer: same page, `/admin/notingen/windows`, volume `$NOTINGEN_FILES_DIR/releases/windows/` (see `priv/desktop_releases/windows/README.md` and `docs/BUILD.md`).

GitHub Release remains a backup mirror only.

## iPhone / iOS

- **Today:** Safari → Share → Add to Home Screen (PWA). Same panel URL; no App Store binary yet.
- **Native IPA:** Capacitor iOS shell is possible (same WebView model as Android) but needs a Mac + Xcode + Apple Developer Program. Sideload is not like APK; TestFlight or App Store distribution is the usual path.
- Windows desktop download is paused on the public site until the installer is fixed; Android APK remains.

## Next native capabilities (ordered)

1. Deep links (`online.eany.notingen://` + App Links)
2. Push (FCM) for vault_request / messages
3. Biometric unlock for device vault
4. Share sheet → bookmark / note capture
5. SQLite offline queue (Improve DeviceVault)
6. Capacitor iOS (when Apple Developer + Mac build host are available)

See `docs/ARCHITECTURE.md` and `docs/adr/`.
