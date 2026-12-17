# Deneme sihirbazı manifests

## Purpose
Per-release Turkish, test-safe step manifests İlker runs in `/admin/notingen/deneme`.

## Ownership
- JSON under `priv/test_wizards/`
- Progress rows: `test_wizard_step_results` (app context `TestWizards`)

## Local Contracts
- **Every PR with user-visible change adds steps** (new version file or append)
- No real secrets, tokens, or production passwords in manifests
- Each step: `path`, `anchor`, `expect`, `safe_note`
- Version id sortable; include `released_at`

## Work Guidance
- Prefer one focused wizard per ship theme
- Anchors must match real DOM ids

## Verification
- `mix test test/e_any_panel_web/test_wizard_live_test.exs`
- Live: open Deneme sihirbazı after deploy

## Child DOX Index
- (none)
