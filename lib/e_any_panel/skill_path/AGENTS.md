# Domain — Gelişim Yolu (Skill Path)

## Purpose
Optional, pack-driven mastery engine. Default UI stays a clean note app. Football is the first playable pack; chess and later packs plug in as data.

## Ownership
- `lib/e_any_panel/skill_path/**`, `lib/e_any_panel/skill_path.ex`
- Capability id: `skill_path` (default off)
- UI: `SkillPathLive`, `/admin/notingen/gelisim`

## Local Contracts
- Core reads pack schema only: profile fields, history fields, environments, skill axes, idols, moves, units
- Master data and logs mirror to private `hub_entries` tagged `gelisim`; Home notes list hides them
- Idol League returns anonymous counts and weekly minutes/points only
- Mastery videos stay private to the athlete and chosen reviewer
- Drill submissions live in `activity_submissions` with `activity_slug` (`futbol`, `fitness`, `satranc`, later `yoga`) so every pack reuses the same upload and review flow
- Review is a light label, not a permission system: `reviewer_role` is `antrenor`, `veli`, `ogretmen`, `kaptan`, `arkadas` or `ai`. Approval badges read "Antrenör Onaylı", "Veli Onaylı", "AI Onaylı"
- Uploads stay under `SKILL_PATH_UPLOAD_DIR` / `NOTINGEN_FILES_DIR` at `activity-submissions/<activity_slug>/`. Path traversal, MIME and magic-byte checks apply. Video ~50 MB, photo ~10 MB
- AI review is pull-based: UI sets `ai_requested`; MCP `activity_submission_*` and `/api/activity/submissions` list and review. No paid vision API key
- Guests never gain admin through this module
- Actions stay note-simple: one-line log, photo/video attach, tap a saved move note
- Group notebook (`EAnyPanel.Coach`) is activity-agnostic (`activity_slug`, default `futbol`) with simple `role` labels and a short invite code. No RBAC tables
- Football demo art is self-hosted under `priv/static/images/gelisim/futbol/` (unit covers + move diagrams). YouTube thumbs may load remotely and fall back to the local move cover
- Nutrition is activity-agnostic: catalogs keyed by `activity_slug` (`futbol`, `fitness`, `satranc`, later sports). Futbol is the first built-in pack
- Daily checks persist in `skill_path_nutrition_checks` (`activity_slug` + `checks` map) and may write a short tagged note
- Advice stays youth-safe: real food, water, sleep, growth. No calorie, diet, supplement, or body-judgment language
- Agents read the same snapshot through MCP `skill_path_nutrition*`, REST `/api/skill_path/nutrition?activity=`, and `cli/notingen nutrition --activity`

## Work Guidance
- Add a new discipline by implementing `SkillPath.Pack` and registering it in `SkillPath.Packs`
- Add nutrition for a sport by implementing `Nutrition.Catalog` and registering it in `Nutrition.Catalogs`
- Do not hardcode football axes in core logic
- Keep HomeLive chrome unchanged while the module is off
- When `skill_path` is on, playable packs appear in the main menu (`#active-nav-football`, `#active-nav-fitness`). `/admin/notingen/gelisim?pack=` selects the pack

## Verification
- `mix test test/e_any_panel/skill_path_test.exs test/e_any_panel/activity_submission_test.exs test/e_any_panel_web/skill_path_live_test.exs test/e_any_panel_web/activity_submission_api_test.exs test/e_any_panel/coach_test.exs test/e_any_panel_web/coach_live_test.exs`

## Child DOX Index
- (none)
