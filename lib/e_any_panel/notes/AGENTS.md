# Notes — MdNotes / depolama / takvim

## Purpose
Çoklu hedef Markdown notları, GitHub Contents, DOX yardımcıları, tarih/takvim projeksiyonları.

## Ownership
- `lib/e_any_panel/notes/**`, `lib/e_any_panel/notes.ex`
- LiveView: `NotesFilesLive`, `CalendarLive` (web)

## Local Contracts
- Yeni notta yalnızca `document_date` otomatik (bugün); vade/gerçekleşme uydurulmaz
- `server` hedefi yoksa gövde DB'de NULL
- GitHub token Cloak; loglara yazılmaz
- Drive/OneDrive ve Google/Outlook OAuth: stub / Later
- Harici `.md`e izinsiz frontmatter yok

## Work Guidance
- Depolama: `Notes.Storage` adapter
- Tarih: `Notes.Dates`; takvim occurrence aynı `note_uid`
- MCP: note_* / calendar_* / today_summary (file notes). Hub Notlar notes: `hub_note_*` + `hashtag_list`

## Verification
- `mix test test/e_any_panel/notes_storage_test.exs test/e_any_panel_web/notes_files_live_test.exs`

## Child DOX Index
- (none)
