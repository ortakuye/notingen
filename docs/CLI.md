# NOTINGEN CLI (`notingen`)

**Owner:** `native/notingen-cli/` (Rust)  
**Status:** v0.1 — note / link / reminders against `/api/*`  
**Stack rule:** Elixir SSOT · Rust thin client

## Install

```bash
cd native
cargo build -p notingen --release
# binary: native/target/release/notingen
export NOTINGEN_TOKEN='eany_…'   # /admin/api-tokens
# optional: export NOTINGEN_URL=https://panel.e-any.online
```

Desktop (Tauri): `native/notingen-desktop/README.md` — `npm run tauri build -- --bundles nsis` → Windows installer under `native/target/release/bundle/nsis/`. Panel download: `/admin/notingen/indir` (admin). CI: `.github/workflows/windows-tauri.yml`.

## Commands

| Command | Effect |
| --- | --- |
| `notingen status` | URL + token set? |
| `notingen add <url\|title> [-b body]` | URL → link; else → note |
| `notingen note list` | List notes |
| `notingen note add -t TITLE [-b BODY]` | Create note |
| `notingen link list` | List links |
| `notingen link add URL [-t title]` | Create bookmark (+ Bağlantılar block for admin) |
| `notingen reminders` | Open + due reminders |
| `notingen yank` | SAP GUI **Ctrl+Y** esini: pano veya stdin → URL ise link, değilse not |

Examples:

```bash
notingen add 'https://example.com/vpn' -b 'Köksan VPN'
notingen add 'TRM kontrol notu' -b 'QAS bak'
notingen note add -t 'Gratis arşiv' -b 'Kaldığımız yer'
# Linux: seçili metin / pano
xclip -o | notingen yank
notingen yank          # clipboard
```

## Roadmap

- MCP `today_summary` / activity quick line
- `yank` + Tauri **Ctrl+Y** (selection → note/link) — `NOTINGEN-SAP-GUI-ESIN-v1.0.md`
- Expense create when X16 lands
