# NOTINGEN slogan bank

Wordplay is fine; **explain it inside the product**, not on the public marketing landing.

In-app UI (empty states, feature labels, share flows): every slogan chip is
**icon + slogan + plain gloss**. Do not show “Merry Notes” alone — pair with
`hero-share` and gloss “Shared notes”.

Public landing may keep English-native lockups (`NOTINGEN matters`) without a
meta “what this means” section.

### Locale rule
- **EN chrome** keeps English-native lines only (`NOTINGEN matters`, Metallica / Nottingham wordplay that reads as English).
- Do **not** force Turkish-only jokes into EN (e.g. “Elin Musk'ının değil…” stays in `tr` msgstr).
- Other locales may keep their own idioms; gloss icons still apply in-app.

Heroicons: use `<.icon name="hero-…">` only.

Component: `EAnyPanelWeb.SloganChip` (`<.chip id="…" name="merry" />`). Catalog keys live in that module.

## Core brand

| Slogan | Gloss (EN) | Gloss (TR) | Icon | Key |
|--------|------------|------------|------|-----|
| NOTINGEN matters | Our motto | Sloganımız | `hero-sparkles` | `matters` |
| Nothing matters? NOTINGEN matters. | Full lockup | Tam kilit | brand mark | — |
| NOTINGEN Forest | Spaces under one canopy | Space / dünyalar | `hero-globe-alt` | `forest` |

## Feature slogans (use with feature, not as orphan text)

| Slogan | Gloss (EN) | Gloss (TR) | Icon | Feature | Key |
|--------|------------|------------|------|---------|-----|
| Hardwired to Self-Save | Auto-save | Otomatik kayıt | `hero-arrow-down-tray` | editor save | `self-save` |
| Wherever I May Roam | Sync across devices | Her cihazda senkron | `hero-device-phone-mobile` | sync / PWA | `roam` |
| Seek & Restore | Recover deleted notes | Silineni geri getir | `hero-arrow-uturn-left` | trash / undo | `restore` |
| Creeping Deadline | Upcoming due reminders | Yaklaşan son tarih | `hero-bell-alert` | reminders | `deadline` |
| The Unforgotten | Notes that stay | Unutulmayan notlar | `hero-bookmark` | pin / archive | `unforgotten` |
| Master of Notes | Power editor | Güçlü editör | `hero-command-line` | editor | `master` |
| Write the Lightning | Capture fast | Şimşek hızında yaz | `hero-bolt` | quick capture | `lightning` |
| Merry Notes | Shared notes | Paylaşılan notlar | `hero-share` | share / collab | `merry` |
| Notstradamus | Note tomorrow today | Yarını bugünden not al. | `hero-eye` | capture / foresight | `notstradamus` |
| Notella | Spread notes here — not on toast | Notlarını ekmeğe değil, Notella'ya sür. | `hero-pencil-square` | notes inbox | `notella` |
| Notingen personal | Locked / private | Gizli / kilitli | `hero-lock-closed` | private notes | `personal` |

## Empty / system states

| Slogan | Gloss (EN) | Gloss (TR) | Icon | Key |
|--------|------------|------------|------|-----|
| 404: Notingen found | No search results | Sonuç yok | `hero-magnifying-glass` | `empty-search` |
| Notingen to see here | Empty note | Boş not | `hero-document` | `empty-note` |
| Notingen 2 do | No todos yet | Yapılacak yok | `hero-check-circle` | `empty-todos` |

## Nottingham family (Forest line)

| Slogan | Gloss (EN) | Icon | Notes |
|--------|------------|------|-------|
| NOTINGEN Forest | Your spaces | `hero-globe-alt` | key `forest` |
| Sherwrote Forest | Folder forest | `hero-folder` | bank only until wired |
| Merry Notes | Shared with others | `hero-share` | key `merry` |
| Sheriff of Notingen | Marketing only | `hero-shield-check` | not a nav label |

## Bank only (do not put in chrome without gloss + icon)

Note 'Em All, …And Notes for All, Fade to Black, Notingen Hill, Robin Hood: Prince of Notes, Notingen 2 lose, Notingen left to forget, Notingen Compares 2 U, Notallica.

## UI rule

```
[icon] Slogan
       plain gloss
```

Or compact chip: `[icon] Slogan` with `title={gloss}` and screen-reader text for the gloss.
