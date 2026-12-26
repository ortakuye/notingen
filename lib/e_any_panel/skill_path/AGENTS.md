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
- Guests never gain admin through this module
- Actions stay note-simple: one-line log, photo/video attach, tap a saved move note
- Group notebook (`EAnyPanel.Coach`) is activity-agnostic (`activity_slug`, default `futbol`) with simple `role` labels and a short invite code. No RBAC tables
- Football demo art is self-hosted under `priv/static/images/gelisim/futbol/` (unit covers + move diagrams). YouTube thumbs may load remotely and fall back to the local move cover

## Work Guidance
- Add a new discipline by implementing `SkillPath.Pack` and registering it in `SkillPath.Packs`
- Do not hardcode football axes in core logic
- Keep HomeLive chrome unchanged while the module is off

## Verification
- `mix test test/e_any_panel/skill_path_test.exs test/e_any_panel_web/skill_path_live_test.exs test/e_any_panel/coach_test.exs test/e_any_panel_web/coach_live_test.exs`

## Child DOX Index
- (none)
