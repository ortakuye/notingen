# Web — `EAnyPanelWeb`

## Purpose
Phoenix HTTP/LiveView surface for NOTINGEN: mobile shell, notes, messages, approvals, connectors, MCP HTTP, APK download.

## Ownership
- `live/`, `controllers/`, `components/`, `router.ex`, plugs, endpoint
- Domain rules live in `lib/e_any_panel/**` — web calls contexts, does not re-implement policy

## Local Contracts
- Authenticated LiveViews: pass `current_scope`; wrap with `MobileShell.shell` / `Layouts.app`
- Default chrome: bottom tabs **Bugün · Notlar · Şifreler · Onaylar**. **Daha** is a full-width dark bottom sheet grouped Günlük (Mesajlar, Yapılacaklar, Alışveriş, Bağlantılar, Fiyatlar, Dosyalar, Takvim) / Paylaşım (Akış, Eşleşme) / Araçlar (Bağla, Bağlantı kaydet, Deneme sihirbazı, Uygulama indir) / Hesap (Profil, API anahtarları, Yönetim paneli, Çıkış yap). Uygulama indir serves Android APK + Windows Tauri NSIS (admin)
- Desktop sidebar lists the same destinations. The bottom tab bar is hidden from the `md` breakpoint up (unlayered CSS, not only `md:hidden`)
- Header search (`#header-search`) opens the quick switcher, which lists every in-app page. Logout stays in Daha → Hesap and the desktop sidebar, not the header
- Unread message count shows on the Daha button and the Mesajlar row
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
