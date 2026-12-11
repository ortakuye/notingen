# NOTINGEN mobile

## Package identity (permanent)

| Field | Value |
| --- | --- |
| Android applicationId / package | **`online.eany.notingen`** |
| App name | NOTINGEN |
| First shell | Capacitor (WebView → `https://panel.e-any.online`) |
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

## Install on phone

1. Download APK from the GitHub Release.
2. Allow install from browser / Files.
3. Open NOTINGEN → login with panel credentials.
4. Run **Deneme sihirbazı** (banner on Notlar).

## Next native capabilities (ordered)

1. Deep links (`online.eany.notingen://` + App Links)
2. Push (FCM) for vault_request / messages
3. Biometric unlock for device vault
4. Share sheet → bookmark / note capture
5. SQLite offline queue (Improve DeviceVault)

See `docs/ARCHITECTURE.md` and `docs/adr/`.
