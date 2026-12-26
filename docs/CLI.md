# NOTINGEN CLI (`notingen`)

**Owner:** `native/notingen-cli/` (Rust)  
**Portable agent CLI:** `cli/notingen` (Python 3, hub notes)  
**Status:** v0.2 — hub notes + hashtags, plus legacy file notes / links / reminders  
**Stack rule:** Elixir SSOT · Rust thin client · portable CLI for terminal agents

## Install

```bash
cd native
cargo build -p notingen --release
# binary: native/target/release/notingen
export NOTINGEN_TOKEN='eany_…'   # /admin/api-tokens
# optional: export NOTINGEN_URL=https://notingen.com
```

Desktop (Tauri): `native/notingen-desktop/README.md` — `npm run tauri build -- --bundles nsis` → Windows installer under `native/target/release/bundle/nsis/`. Panel download: `/admin/notingen/indir` (admin). CI: `.github/workflows/windows-tauri.yml`.

## Commands

| Command | Effect |
| --- | --- |
| `notingen status` | URL + token set? |
| `notingen add <url\|title> [-b body]` | URL → link; else → note |
| `notingen note list` | List file notes (`/api/notes`) |
| `notingen note add -t TITLE [-b BODY]` | Create file note |
| `notingen notes list` | List hub notes (Notlar) |
| `notingen notes search QUERY` | Search hub notes |
| `notingen notes read ID` | Read hub note |
| `notingen notes add -t TITLE [-b BODY] [--tags TAGS]` | Create hub note |
| `notingen notes tag ID TAGS` | Set hub note tags |
| `notingen hashtags` | List hub hashtags |
| `notingen link list` | List links |
| `notingen link add URL [-t title]` | Create bookmark (+ Bağlantılar block for admin) |
| `notingen reminders` | Open + due reminders |
| `notingen yank` | SAP GUI **Ctrl+Y** esini: pano veya stdin → URL ise link, değilse not |

Examples:

```bash
notingen add 'https://example.com/vpn' -b 'Köksan VPN'
notingen add 'TRM kontrol notu' -b 'QAS bak'
notingen note add -t 'Gratis arşiv' -b 'Kaldığımız yer'
notingen notes add -t 'Fikir' -b 'Ilk taslak #Fikri'
notingen notes search Fikri
python3 cli/notingen notes list
# Linux: seçili metin / pano
xclip -o | notingen yank
notingen yank          # clipboard
```

## Roadmap

- MCP `today_summary` / activity quick line
- `yank` + Tauri **Ctrl+Y** (selection → note/link) — `NOTINGEN-SAP-GUI-ESIN-v1.0.md`
- Expense create when X16 lands
