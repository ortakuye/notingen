# Web — `EAnyPanelWeb`

## Purpose
Phoenix HTTP/LiveView surface for NOTINGEN: mobile shell, notes, messages, approvals, connectors, MCP HTTP, APK download.

## Ownership
- `live/`, `controllers/`, `components/`, `router.ex`, plugs, endpoint
- Domain rules live in `lib/e_any_panel/**` — web calls contexts, does not re-implement policy

## Local Contracts
- Authenticated LiveViews: pass `current_scope`; wrap with `MobileShell.shell` / `Layouts.app`
- Default chrome: Notlar, Mesajlar, Onaylar, Şifreler; **Bağla** for expansion
- Approval primary CTA in chat: link/card → `/admin/approvals` (PIN there until inline PIN ships)
- Unique DOM ids on interactive elements for LiveViewTest
- No embedded `<script>` in HEEx; hooks in `assets/js`

## Work Guidance
- Prefer streams for message lists
- Keep home lean — heavy optional cards belong under Bağla or dedicated routes
- Every user-visible change: wizard step in `priv/test_wizards/`

## Verification
- `mix test test/e_any_panel_web/`
- Live smoke paths: `/admin/notingen`, `/admin/messages`, `/admin/approvals`, `/admin/notingen/baglantilar`

## Child DOX Index
- (none — LiveViews share this contract)
