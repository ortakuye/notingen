# Web — `EAnyPanelWeb`

## Purpose
Phoenix HTTP/LiveView surface for NOTINGEN: mobile shell, notes-as-core, messages, approvals, connectors, MCP HTTP, APK download.

## Ownership
- `live/`, `controllers/`, `components/`, `router.ex`, plugs, endpoint
- Domain rules live in `lib/e_any_panel/**` — web calls contexts, does not re-implement policy

## Local Contracts
- Authenticated LiveViews: pass `current_scope`; wrap with `MobileShell.shell` / `Layouts.app`
- Product core = **one note object**, loop **al → gelsin → düzenle → onayla → gönder**
- Default chrome: bottom tabs **Notlar · Gelen · Ben**. Anımsatıcı / Takvim / Bağlantı / Şifreler / Domainler = Notlar içi filtre veya Ben
- **Gelen** (`/admin/notingen/gelen`, `InboxLive`): unread messages + pending approvals. Notlar üstünde `#inbox-strip` when badge > 0
- **Aktif modüller:** `Capabilities.enabled_nav_items/1` is the single source. When a module is on, its items appear in `#active-modules-nav` (mobile, 1 tap, horizontally scrollable) and desktop **Aktif**. Gelişim Yolu lists playable packs (Futbol, Fitness). Off modules take no space. Notes · Inbox · Me stay the core tabs
- **Ben** sheet: Şifreler, Sunucular, Onaylar, Bugün, Mesajlar + Diğer (Dosyalar, Bağla, Botlar, Modüller, İndir, Profil, API, Yönetim). Advanced modules stay off until toggled at `/admin/notingen/moduller`. **Gelişim** appears in Diğer / desktop Me only after `skill_path` is on. Futbol path uses local unit covers, move diagrams, and a YouTube preview card; Notes home stays uncluttered. When the active track has a nutrition catalog, HUD `#skill-open-nutrition` opens `/admin/notingen/gelisim/beslenme` with that activity's tip cards, path hint, and daily checks. **Antrenör** (`/admin/notingen/gelisim/antrenor`) is a one-tap group notebook on that screen. Drill cards share one upload form (`Hareketi Gönder / Video Yükle`) and one review list (`Onay Bekleyenler / Videolar`) for every pack. Reviewer role is one tap. **Akış** appears the same way after `akis` is on (`/admin/notingen/akis`)
- **Botlar** (`/admin/notingen/botlar`): MCP JSON, CLI, REST, SKILL.md copy/download. Home stays notes-only. Raw skill: `/skills/notingen/SKILL.md`
- **Sunucu ve modül ayrımı** (`/admin/notingen/sunucu-ayrimi`): linked from Modules, never from Notes home. Shows node mode, maps a module to local or a remote self-host URL, probes `/api/node/info`, copies compose snippets
- Guest approval (opt-in): public `/g/:token` shows only allowed blocks; password/vault never. Empty signer name falls back to a friendly guest name; the guest may type their own
- Guest session: personal `/admin/notingen` stays open; `/admin/dashboard` and Admin nav require a registered (non-guest) member. Profile `#profile-display-name` shows the friendly guest name
- **Şifreler** (`/admin/passwords`): saved list first; add form behind `#new-password-btn` / `#password-add-sheet`. Device vault, Vaultwarden, and panel secrets are collapsible. List HTML never includes raw secret values; reveal/copy fetch on demand
- **Mesajlar** inbox: conversation list sits under search; `#messages-new` opens new chat + Spaces. Messaging stays feature-frozen; layout only
- **Sunucular** (`/admin/notingen/sunucular`): pick host → resources (Netdata/Status/Portainer/Logs) → services by group → Aç/bağlan + SSH copy. Secrets stay in Şifreler/Vaultwarden. Linked domains open as notes
- **Domainler**: note variant. Chip `?view=domains` on `/admin/notingen`. Each domain is a `hub_entries` note (`infra_domains.note_id`) with a `domain` block. Vault link only. Public DNS/SSL/RDAP checks do not overwrite manual expiry. Import: `?view=domains&ice=1`. Legacy `/admin/notingen/domainler` redirects here
- Note send sheet (`#share-sheet`): Mesaja gönder (peer + `hub_entry` card), Şifre gönder (`VaultRequests.create`), Yayınla + Onayla. Password blocks never publish / never go in message body
- Capture: FAB new note; `#quick-capture` / `#quick-note-input` for 1-tap save; paste URL on `#notes-home` (`PasteCapture`); PWA `share_target` → `/admin/notingen?url=`. When `akis` is on, the same shared URL is also pinned. Dedicated handler: `/admin/notingen/akis/paylas`
- Note editor: TipTap host and `#note-meta-form-*` stay client-owned (`phx-update="ignore"` + `NoteEditor` / `NoteMeta` hooks) so typing never loses caret. Autosave is debounced on the client. Checklist toggle and pin update local assigns first
- Note open: `/admin/notingen/n/:id` and list card click must not 500. Missing notes redirect to Notlar. Link preview failure must not block the editor. `#editor-status` shows saving / saved / pending / failed / conflict. Failed or pending drafts stay on device. Body saves use `rev`; stale writes show `#note-save-conflict`. Title/status/url saves do not rewrite body
- SAP access / support: template chip `#tpl-sap-erisim` creates a normal note tagged `sap-erisim`. `#case-track` shows status, source link, pending step, fee/decision, history. No passwords, tokens, or activation links
- In-Notlar chips (`Content.views`): Notlar · Anımsatıcılar · Bağlantılar · Şifreler · Domainler + Takvim link. Labels follow Gettext. Template chips (`#notes-templates`) only on `view=all`. Legacy `?view=todos|due` → reminders; `?view=domainler` → domains
- Desktop sidebar: Notlar + Gelen, then Ben group (includes Botlar)
- Header search (`#header-search`) opens the quick switcher. Mobile header has labeled `#header-logout`; Ben sheet and desktop sidebar also expose logout
- Message thread renders interactive `vault_request` cards (`#msg-approval-card-*`) with quorum `n / N`, PIN, approve/reject. `/admin/approvals` remains backup
- Unread message count on Ben; inbox badge (messages + approvals) on Gelen
- Unique DOM ids on interactive elements for LiveViewTest
- No embedded `<script>` in HEEx; hooks in `assets/js`

## Work Guidance
- Prefer streams for message lists
- Keep home lean — shopping/prices/feed/match are not primary chrome
- Every user-visible change: wizard step in `priv/test_wizards/` when applicable

## Verification
- `mix test test/e_any_panel_web/nav_usability_test.exs test/e_any_panel_web/home_live_test.exs test/e_any_panel_web/note_open_save_test.exs test/e_any_panel_web/skill_path_live_test.exs test/e_any_panel_web/coach_live_test.exs test/e_any_panel_web/activity_submission_api_test.exs test/e_any_panel_web/akis_live_test.exs test/e_any_panel_web/active_modules_nav_test.exs`
- Live smoke: `/admin/notingen`, `/admin/notingen/gelen`, `/admin/notingen?view=reminders`, `/admin/passwords`, `/admin/notingen/botlar`
- Botlar: `mix test test/e_any_panel_web/bots_live_test.exs test/e_any_panel_web/hub_notes_api_test.exs test/e_any_panel_web/mcp_controller_test.exs test/e_any_panel_web/skill_path_nutrition_api_test.exs`

## Child DOX Index
- (none — LiveViews share this contract)
