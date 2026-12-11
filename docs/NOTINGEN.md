# NOTINGEN

- URL: https://panel.e-any.online/admin/notingen
- Motto: “Nothing matters? NOTINGEN matters.”
- Access: existing panel sign-in; admin only. Every hub query and mutation uses the signed-in user's ID.
- Notes: title, customer/category, status, source URL and Markdown text; manual UTF-8 .md/.markdown/.txt import (200 KB maximum), filtered Markdown export.
- Daily work: customer/category, date, minutes and status. Month/search filters determine displayed records and hour totals. Zero minutes is allowed for an unestimated record; no hours are invented.
- Links: HTTP/HTTPS bookmarks and document references.
- OneDrive, Google Drive and Bitwarden open their existing services. Google Drive customer uploads remain blocked until explicit user approval.
- OneNote bridge (on-demand): customer cards for Köksan/Gratis/Mata, Graph read via `MICROSOFT_GRAPH_ACCESS_TOKEN` (or optional free public client device-code), and `NOTINGEN-DURUM.md` paste import. Activity rows use `external_id` (e.g. GRA-20261203-001). Conflicts are listed; hub rows are never silently overwritten. No OneNote writes, no background sync, no Drive upload.
- Laptop mapping: `C:\Users\ilker\OneDrive\Documents\SAP\NOTINGEN-ESLEME.json` and per-customer `NOTINGEN-DURUM.md`. OneNote daily pages remain the notebook originals.
- Existing panel notes and bookmarks remain in their own tables and are accessible through Yönetim paneli. No customer note migration was performed.
- Markdown bodies currently display as source text; full Markdown/rich-text rendering is not implemented.
- Password vault is self-hosted Vaultwarden at `https://vault.e-any.online`. Panel/NOTINGEN only link there (no MCP, no password import into hub). Bitwarden mobile/desktop apps use that server URL. Laptop AI MCP stays local-only if used.
- Hub bodies are encrypted with the existing Cloak runtime key. Existing key/credential values must never enter source control.

## Verification
- mix precommit: 44 tests, 0 failures (2026-12-03). Includes OneNote client, NotingenBridge reconcile/conflict tests and DURUM.md LiveView import (no live Graph calls in CI).
- Tests cover owner isolation, viewer rejection, URL validation, encrypted storage, note edit identity, import/export, monthly totals, critical legacy note masking and OneNote preview/parse helpers.
- Production Docker build completed including asset compilation for the PWA release image.
- Mobile: sticky tabs, bottom action bar, bottom-sheet dialogs, safe-area padding, denser source grid; PWA install chrome only on NOTINGEN. Admin search compact on small screens.
- Authenticated browser: created the usage note; verified note form and activity form at 390 x 844, then restored viewport.
- Existing test warnings: unused variables, deprecated get_flash and NPM hostname unavailable in the isolated test environment.
- Live OneNote Graph probe requires a user-provided token or Azure public client id; not run against production automatically.

## Operations
- Source: /mnt/data/stacks/e-any-panel; feature branch codex/notingen-hub.
- Image: e-any-panel:notingen-vault-20261203. Container: e-any-panel. Vault: https://vault.e-any.online (Vaultwarden stack /mnt/data/stacks/vaultwarden).
- Additive migrations: ensure existing user role columns if absent; create hub_entries. Role migration down deliberately preserves existing columns.
- Pre-deploy PostgreSQL custom-format dump: /mnt/data/stacks/e-any-panel-notingen/tmp/deploy-backup/ (restricted to owner).
- Rollback image: e-any-panel:before-notingen-20261203. Roll back the service image only; keep additive tables/data. Database restoration requires a separate deliberate recovery decision.
- Do not expose test databases or reuse production credentials in tests.

## Phone installation
- PWA manifest, 192/512 maskable icons and 180 Apple touch icon are served publicly; existing sign-in still protects notes.
- Android: install button when the browser offers it, otherwise Chrome menu. iPhone: Safari Share > Add to Home Screen.
- Installation opens /admin/notingen in standalone mode; offline screen contains no personal data. Internet is required for reads/writes.

- PWA validation: earlier 34 tests; current suite 45 tests, 0 failures including Bitwarden link-only and mobile chrome checks.
- Release image: e-any-panel:notingen-vault-20261203 (Vaultwarden links, motto, mobile UX, OneNote bridge). Rollback: e-any-panel:notingen-secure-20261203 / before-secure-20261203.
- Additive migration `20261203140000_add_hub_entry_external_id` applied. Pre-deploy dump: tmp/deploy-backup/before-secure-*.dump.
