# Security notes (mobile + vault)

## Invariants

- Passwords / vault secrets never in MCP tool responses, embeddings, or AI memory.
- `vault_request`: human approves in `/admin/approvals` (PIN; passkey later).
- Cloak AES-GCM for field encryption at rest in Postgres.
- PWA service worker must not cache authenticated HTML or note bodies.
- Capacitor WebView loads **only** `https://panel.e-any.online` (no cleartext).
- Do not grant remote web content arbitrary native privileges; Capacitor plugins allow-list only.
- Android release keystore **never** committed; store in GH Actions secrets / Infisical.
- Signing passwords are operational secrets — rotate only with a deliberate Play App Signing plan.

## Threat notes for first APK

- Hybrid WebView inherits web XSS risk → keep CSP / LiveView CSRF; avoid `javascript:` bridges for secrets.
- Biometrics / Keystore: implement in Kotlin plugins later; do not put vault master keys in JS.
- Offline sync: defer CRDT until conflict policy is written; DeviceVault stays device-local.

## Audit

Vault audit UI (`#vault-audit`) logs who/what/when without secret values.
