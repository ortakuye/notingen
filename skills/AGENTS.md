# Agent skills

## Purpose
Drop-in skill files that tell bots how to use NOTINGEN.

## Ownership
- `skills/notingen/SKILL.md` — canonical skill
- Runtime copy: `priv/skills/notingen/SKILL.md`
- In-app page: `/admin/notingen/botlar`

## Local Contracts
- Placeholders only; never real tokens
- Do not overwrite repo `AGENTS.md` files with skill text
- Skill must match MCP hub_note_* and coach_* tools, CLI, `/api/hub/notes`, `/api/skill_path/nutrition`, and `/api/coach/*`
- Nutrition tools stay youth-safe, activity-slug based, and match `/api/skill_path/nutrition`

## Work Guidance
- Keep `skills/notingen/SKILL.md` and `priv/skills/notingen/SKILL.md` identical
- Guide: `docs/bots-mcp-cli.md`

## Verification
- `mix test test/e_any_panel_web/bots_live_test.exs`

## Child DOX Index
- (none)
