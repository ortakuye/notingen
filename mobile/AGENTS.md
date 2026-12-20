# Mobile — Capacitor shell

## Purpose
Installable Android shell (`online.eany.notingen`) loading the live panel URL — not a UI rewrite.

## Ownership
- `mobile/` Capacitor project + signing/handover notes in `docs/MOBILE.md`
- Panel UI remains LiveView on server

## Local Contracts
- Package id permanent: `online.eany.notingen`
- Never commit `*.jks` / keystore passwords
- Authenticated APK serve is server-side (`/admin/notingen/apk`); binary on volume, not Git. Optional `NOTINGEN_APK_URL` / latest.json `url` fallback when the file is missing
- PWA/service-worker rules still apply inside WebView

## Work Guidance
- Native plugins (push, biometrics) come after shell stability
- Prefer documenting secrets handover over storing secrets in repo

## Verification
- See `docs/BUILD.md` / `docs/MOBILE.md`; panel tests cover download headers

## Child DOX Index
- (none)
