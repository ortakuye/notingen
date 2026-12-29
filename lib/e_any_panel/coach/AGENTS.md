# Domain — Coach group notebook

## Purpose
Activity-agnostic group notebook for coaches, teachers, parents and players. Default UI is a note: one name, bulk homework, one-glance status.

## Ownership
- `lib/e_any_panel/coach.ex`, `lib/e_any_panel/coach/**`
- Tables: `coach_rosters`, `coach_members`, `coach_assignments`
- UI: `CoachLive`, `/admin/notingen/gelisim/antrenor`
- API: `/api/coach/*`, MCP `coach_*`

## Local Contracts
- Default `activity_slug` is `futbol`. Other slugs (`fitness`, `yoga`, `satranc`, …) need no extra migration
- Optional `track_slug` scopes a roster inside an activity
- `role` is a label: `antrenor`, `veli`, `ogretmen`, `kaptan`, `arkadas`, `oyuncu`
- Invite code is a short share link. Join uses existing guest/session auth. Guests never become admin
- Writes require `skill_path` on the roster owner
- Homework summary notes may appear in Notlar tagged with the activity and `Antrenor`
- Secrets never enter member notes, MCP maps, or invite payloads

## Work Guidance
- Keep actions note-simple. No club ERP tables or dashboards
- Do not hardcode football fields in core coach logic
- Owner fields (`user_id`, `roster_id`, `linked_user_id`) are set explicitly, never cast from client params except invite join on the server

## Verification
- `mix test test/e_any_panel/coach_test.exs test/e_any_panel_web/coach_live_test.exs test/e_any_panel_web/coach_api_test.exs`

## Child DOX Index
- (none)
