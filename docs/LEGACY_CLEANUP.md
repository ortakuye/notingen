# Legacy → NOTINGEN cleanup

Personal toolkit UI folded into mobile-first NOTINGEN. Source tables kept; Content.Migrate copies into blocks/pages.

| Legacy | Outcome |
| --- | --- |
| `/admin` personal home | → `/admin/notingen` (admin); ops at `/admin/dashboard` |
| Shopping / Lists / Reminders | → `?view=shopping` / `?view=todos` |
| Bookmarks | → `?view=links` (+ `/admin/links/save` writes Content blocks) |
| Prices | → `?view=prices` (bookmarklet `/admin/prices` redirects) |
| Documents | → NOTINGEN import + migrate to notes; download route kept |
| `/admin/notingen/alan` HubLive | removed UI → `/admin/notingen` |
| `/admin/notingen/domainler` | → `/admin/notingen?view=domains` (domain = note) |
| Passwords / auth / vault | **untouched** |
| Api tokens / profile / feed / messages / match / approvals | kept |
| Hub activity / OneNote import UI (`alan`) | **UI kaldırıldı** — `NotingenBridge` + `mix notingen.onenote_probe` duruyor; aktivite/OneNote UI yeniden istenirse Next |
| Reminder / price schedulers | Hâlâ legacy tablolarda; NOTINGEN todo ekleme dual-write `reminders` (bildirim kırılmasın) |
