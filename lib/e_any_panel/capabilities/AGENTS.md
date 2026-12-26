# Domain — capabilities (opt-in modules)

## Purpose
Capability / Module Registry. Basic notes stay uncluttered. Advanced modules stay off until Ben → Modules.

## Ownership
- `EAnyPanel.Capabilities` + `user_capabilities`
- Child contexts: `LiveTriggers`, `GuestApprovals`, `ErpWebhooks`, `EmergencyVault`, `Nodeingen`, `SkillPath`, `Akis`
- UI: `ModulesLive`, guest `/g/:token`, `POST/GET /api/approvals`

## Local Contracts
- All opt-in modules default off/hidden, including `skill_path` (Gelişim Yolu / Futbol) and `akis` (Akış)
- Enabled modules publish main-nav items via `nav_specs/0`. `Capabilities.enabled_nav_items/1` is the menu source. Skill Path expands playable packs; later packs appear when `playable?`
- Note write and approval stay local; chain/webhook/anchor work is async
- Guest links show only explicitly allowed shareable blocks; password/vault never
- Drawn/PIN/scanned signatures never claim qualified 5070 e-signature
- Anchors receive hashes only; node private keys Cloak-encrypted, never committed
- ERP intake uses PR #53 N-of-M `vault_request` cards and `idempotency_key`
- SAP is first-class (`source: sap` + bukrs/belnr/gjahr/laufd/laufi/tcode/vendor_code/iban); generic ERP/CRM/bank contract stays
- SAP examples and F110 preset live only on the Modules page after `erp_webhooks` is enabled
- Emergency unlock never returns plaintext secrets

## Work Guidance
- New providers implement the existing behaviours; do not rewrite notes core
- Do not add Oban; use `Capabilities.Scheduler`
- Keep HomeLive chrome unchanged unless a module is enabled
- New modules implement `nav_specs/0` with a short label and href so they show in the main menu as soon as they are turned on

## Verification
- `mix test test/e_any_panel/capabilities_test.exs test/e_any_panel/nodeingen_test.exs test/e_any_panel/guest_approvals_test.exs test/e_any_panel/erp_webhooks_test.exs test/e_any_panel/live_triggers_test.exs test/e_any_panel/emergency_vault_test.exs test/e_any_panel/skill_path_test.exs test/e_any_panel/akis_test.exs test/e_any_panel/coach_test.exs test/e_any_panel_web/active_modules_nav_test.exs`

## Child DOX Index
- (none)
