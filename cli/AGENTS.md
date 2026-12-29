# Portable CLI — `cli/`

## Purpose
Zero-dependency Python client so humans and terminal agents can use hub notes without Cargo.

## Ownership
- `cli/notingen` — `NOTINGEN_URL` + `NOTINGEN_TOKEN`
- Talks to `/api/hub/notes`, `/api/hub/hashtags`, `/api/skill_path/nutrition`, `/api/coach/*`, and `/api/activity/submissions`

## Local Contracts
- Never print or log the token
- Hub notes stay the default; nutrition is a thin activity-slug read/check surface
- Coach commands are a thin group-notebook surface over `/api/coach/*`
- Submission commands list and review activity drill uploads
- Documents `/api/notes` stays on the Rust CLI legacy commands
- Placeholders only in docs (`YOUR_NOTINGEN_TOKEN`)

## Work Guidance
- Keep the script stdlib-only
- Domain rules stay in Elixir (`Cards` / Hub)

## Verification
- `python3 cli/notingen status`
- `mix test test/e_any_panel_web/hub_notes_api_test.exs test/e_any_panel_web/skill_path_nutrition_api_test.exs test/e_any_panel_web/coach_api_test.exs test/e_any_panel_web/activity_submission_api_test.exs`

## Child DOX Index
- `../native/AGENTS.md` — Rust CLI
- `../skills/notingen/SKILL.md` — agent skill
