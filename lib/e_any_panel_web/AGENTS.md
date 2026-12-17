# Web — `EAnyPanelWeb`

## Purpose
Phoenix HTTP/LiveView surface for NOTINGEN: mobile shell, notes-as-core, messages, approvals, connectors, MCP HTTP, APK download.

## Ownership
- `live/`, `controllers/`, `components/`, `router.ex`, plugs, endpoint
- Domain rules live in `lib/e_any_panel/**` — web calls contexts, does not re-implement policy

## Local Contracts
- Authenticated LiveViews: pass `current_scope`; wrap with `MobileShell.shell` / `Layouts.app`
- Product core = **note variants**: Notlar · Anımsatıcılar · Takvim · Bağlantılar · Şifreler (+ header search)
- Default chrome: bottom tabs **Notlar · Anımsatıcı · Takvim · Bağlantı**. **Daha** groups Çekirdek (Şifreler, Mesajlar, Onaylar, Bugün) / Diğer (Dosyalar, Bağla, İndir, Profil, API, Yönetim)
- Note loop surfaces: capture/edit on Notlar; inbound via Mesajlar; approve+send on note sheet (Mesaja gönder · Şifre gönder · Yayınla + Onayla)
- In-Notlar chips (`Content.views`): Notlar · Anımsatıcılar · Bağlantılar · Şifreler. Legacy `?view=todos|due` → reminders
- Desktop sidebar lists the same core destinations first
- Header search (`#header-search`) opens the quick switcher. Logout stays in Daha / desktop sidebar
- Unread message count shows on the Daha button and the Mesajlar row
- Unique DOM ids on interactive elements for LiveViewTest
- No embedded `<script>` in HEEx; hooks in `assets/js`

## Work Guidance
- Prefer streams for message lists
- Keep home lean — shopping/prices/feed/match are not primary chrome
- Every user-visible change: wizard step in `priv/test_wizards/` when applicable

## Verification
- `mix test test/e_any_panel_web/nav_usability_test.exs test/e_any_panel_web/home_live_test.exs`
- Live smoke: `/admin/notingen`, `/admin/notingen?view=reminders`, `/admin/notingen/takvim`, `/admin/passwords`

## Child DOX Index
- (none — LiveViews share this contract)
