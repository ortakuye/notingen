# NOTINGEN

- URL: https://panel.e-any.online/admin/notingen
- Access: existing panel sign-in; admin only. Every hub query and mutation uses the signed-in user's ID.
- Notes: title, customer/category, status, source URL and Markdown text; manual UTF-8 .md/.markdown/.txt import (200 KB maximum), filtered Markdown export.
- Daily work: customer/category, date, minutes and status. Month/search filters determine displayed records and hour totals. Zero minutes is allowed for an unestimated record; no hours are invented.
- Links: HTTP/HTTPS bookmarks and document references.
- OneNote, OneDrive, Google Drive and Bitwarden open their existing services. OAuth/API/background synchronization is not configured.
- Existing panel notes and bookmarks remain in their own tables and are accessible through Yönetim paneli. No customer note migration was performed.
- Markdown bodies currently display as source text; full Markdown/rich-text rendering is not implemented.
- Private credentials remain in Bitwarden. No credential import is part of this hub.
- Hub bodies are encrypted with the existing Cloak runtime key. Existing key/credential values must never enter source control.

## Verification
- mix precommit: 32 tests, 0 failures (2026-12-03).
- Tests cover owner isolation, viewer rejection, URL validation, encrypted storage, note edit identity, import/export, monthly totals and critical legacy note masking.
- Production Docker build completed including asset compilation.
- Authenticated browser: created the usage note; verified note form and activity form at 390 x 844, then restored viewport.
- Existing test warnings: unused variables, deprecated get_flash and NPM hostname unavailable in the isolated test environment.

## Operations
- Source: /mnt/data/stacks/e-any-panel; feature branch codex/notingen-hub.
- Image: e-any-panel:notingen-20261203. Container: e-any-panel.
- Additive migrations: ensure existing user role columns if absent; create hub_entries. Role migration down deliberately preserves existing columns.
- Pre-deploy PostgreSQL custom-format dump: /mnt/data/stacks/e-any-panel-notingen/tmp/deploy-backup/ (restricted to owner).
- Rollback image: e-any-panel:before-notingen-20261203. Roll back the service image only; keep additive tables/data. Database restoration requires a separate deliberate recovery decision.
- Do not expose test databases or reuse production credentials in tests.

## Phone installation
- PWA manifest, 192/512 maskable icons and 180 Apple touch icon are served publicly; existing sign-in still protects notes.
- Android: install button when the browser offers it, otherwise Chrome menu. iPhone: Safari Share > Add to Home Screen.
- Installation opens /admin/notingen in standalone mode; offline screen contains no personal data. Internet is required for reads/writes.

- PWA validation: 34 tests passed; JavaScript syntax checks passed. Release image: e-any-panel:notingen-pwa-20261203. Previous image e-any-panel:notingen-20261203 remains available for rollback. No database migration required.
