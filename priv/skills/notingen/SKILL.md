# NOTINGEN

Use this skill when a bot or agent needs to read or write İlker's NOTINGEN notes.

NOTINGEN is a personal SAP consultant workspace. The home surface is notes.
Bots talk to the same hub notes through MCP, the `notingen` CLI, or REST.
Humans stay in charge of secrets.

## When to use

- Save a thought, SAP finding, or reminder as a note
- Tag a note with a hashtag such as `#Fikri`
- Search, list, or read existing notes
- List hashtags already used in Notlar

Do not use this skill to fetch passwords, dump customer data, or paste tokens into chat.

## Setup

1. Human opens NOTINGEN, then **Ben → Diğer → API anahtarları**.
2. Create a token. Suggested scope: `vault,cards,write`.
3. Store the token only in the environment:

```bash
export NOTINGEN_URL=https://notingen.com
export NOTINGEN_TOKEN=YOUR_NOTINGEN_TOKEN
```

Never print, commit, or paste `YOUR_NOTINGEN_TOKEN`. The live value is shown once.

In-app guide: `/admin/notingen/botlar`  
Raw skill: `https://notingen.com/skills/notingen/SKILL.md`

## Choose a path

| Client | Path |
| --- | --- |
| ChatGPT, Claude, Cursor, Grok Bot, Codex with MCP | MCP `POST /mcp` |
| Terminal agents (Codex, Claude Code, OpenCode, Orca) | CLI `cli/notingen` |
| Scripts and HTTP clients | REST `/api/hub/notes` |

Hub notes are the Notlar list (`hub_entries`, kind=note).  
`/api/notes` and MCP `note_create` are the older file/Markdown store. Prefer hub notes for everyday capture.

## MCP

- URL: `https://notingen.com/mcp`
- Transport: Streamable HTTP
- Auth: `Authorization: Bearer YOUR_NOTINGEN_TOKEN`
- Handshake: `initialize`, `notifications/initialized` (HTTP 202), `tools/list`, `tools/call`
- `GET /mcp` returns 405 because this server has no standalone SSE stream

Cursor / Claude Desktop snippet:

```json
{
  "mcpServers": {
    "NOTINGEN": {
      "url": "https://notingen.com/mcp",
      "headers": {
        "Authorization": "Bearer YOUR_NOTINGEN_TOKEN"
      }
    }
  }
}
```

Core tools:

| Tool | Use |
| --- | --- |
| `hub_note_list` | List notes. Optional `query`, `tag` |
| `hub_note_search` | Search notes by text or hashtag |
| `hub_note_read` | Read one note by `id` |
| `hub_note_create` | Create a note. `title`, `body`, `tags` |
| `hub_note_update` | Update `id`, `title`, `body`, `tags` |
| `hashtag_list` | List hashtags used on notes |
| `card_search` | Search notes and link cards |
| `vault_request` | Ask a human to approve secret use. Never returns the secret |
| `skill_path_nutrition` | Read youth-safe nutrition tips and today's check. Optional `activity` slug |
| `skill_path_nutrition_check` | Toggle a catalog daily item. Optional `activity` |
| `skill_path_nutrition_note` | Save today's check as a short tagged note |
| `coach_roster_get` | Get the group notebook. Default `activity_slug` `futbol` |
| `coach_member_list` | List members and homework counts |
| `coach_member_add` | Add one name, or `paste` one name per line. Optional `role` |
| `coach_assignment_give` | Give homework to all or selected members |
| `coach_assignment_status` | Set `pending`, `done`, or `struggled` |
| `coach_progress` | Read group progress |
| `coach_invite_join` | Join with invite `code`, `name`, and `role` |
| `activity_submission_list` | List pending drill videos for any activity (`futbol`, `fitness`, `yoga`, `satranc`) |
| `activity_submission_review` | Approve or retry. `reviewer_role`: `antrenor`, `veli`, `ogretmen`, `kaptan`, `arkadas`, `ai` |

Roles: `antrenor`, `veli`, `ogretmen`, `kaptan`, `arkadas`, `oyuncu`.  
Other activities use the same tools with `activity_slug` such as `fitness`, `yoga`, or `satranc`.

Example create:

```json
{
  "jsonrpc": "2.0",
  "id": 1,
  "method": "tools/call",
  "params": {
    "name": "hub_note_create",
    "arguments": {
      "title": "Fikir",
      "body": "Ilk taslak #Fikri",
      "tags": "Fikri"
    }
  }
}
```

## CLI

Portable client (Python 3, no extra packages), from the repo root:

```bash
export NOTINGEN_URL=https://notingen.com
export NOTINGEN_TOKEN=YOUR_NOTINGEN_TOKEN

python3 cli/notingen status
python3 cli/notingen notes list
python3 cli/notingen notes search Fikri
python3 cli/notingen notes read 123
python3 cli/notingen notes add --title "Fikir" --body "Ilk taslak #Fikri"
python3 cli/notingen notes tag 123 "Fikri,SAP"
python3 cli/notingen hashtags
python3 cli/notingen nutrition --activity futbol
python3 cli/notingen nutrition check water --activity futbol
python3 cli/notingen nutrition note --note "Suyumu ictim" --activity futbol
python3 cli/notingen coach roster
python3 cli/notingen coach add --name "Ali" --jersey 10 --role oyuncu
python3 cli/notingen coach homework --title "Gunde 5 dk sol ayak duvar pasi"
python3 cli/notingen coach progress
python3 cli/notingen submissions list --activity futbol
python3 cli/notingen submissions review 12 --decision approved --stars 3 --role ai --feedback "Hareket tamam"
```

Rust client (ADR 007), after `cd native && cargo build -p notingen --release`:

```bash
native/target/release/notingen notes list
native/target/release/notingen notes search Fikri
native/target/release/notingen notes add -t "Fikir" -b "Ilk taslak #Fikri"
```

## REST

```bash
curl -sS "$NOTINGEN_URL/api/hub/notes" \
  -H "Authorization: Bearer $NOTINGEN_TOKEN"

curl -sS "$NOTINGEN_URL/api/hub/notes?tag=Fikri" \
  -H "Authorization: Bearer $NOTINGEN_TOKEN"

curl -sS "$NOTINGEN_URL/api/hub/notes" \
  -H "Authorization: Bearer $NOTINGEN_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"title":"Fikir","body":"Ilk taslak #Fikri","tags":"Fikri"}'

curl -sS "$NOTINGEN_URL/api/hub/hashtags" \
  -H "Authorization: Bearer $NOTINGEN_TOKEN"

curl -sS "$NOTINGEN_URL/api/skill_path/nutrition?activity=futbol" \
  -H "Authorization: Bearer $NOTINGEN_TOKEN"

curl -sS "$NOTINGEN_URL/api/coach/members?activity_slug=futbol" \
  -H "Authorization: Bearer $NOTINGEN_TOKEN"

curl -sS "$NOTINGEN_URL/api/coach/assignments" \
  -H "Authorization: Bearer $NOTINGEN_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"title":"Gunde 5 dk sol ayak duvar pasi","all":true}'

curl -sS "$NOTINGEN_URL/api/activity/submissions?activity=futbol" \
  -H "Authorization: Bearer $NOTINGEN_TOKEN"
```

## Workflows

### Add a note with a hashtag

1. Create with title + body.
2. Include `#Fikri` in the body or `tags`.
3. Confirm with search or `hashtag_list`.
4. Tell the human the note id and that it is in Notlar.

### Find and read

1. `hub_note_search` or `notes search`.
2. `hub_note_read` or `notes read ID`.
3. Summarize. Do not paste secrets if a note looks sensitive.

### Tag an existing note

1. Read the note.
2. Update `tags` (keep old tags unless the human asked to replace them).
3. Read again to confirm.

### Activity nutrition

Use this only when Gelişim Yolu is on and the human asks about food, water, or sleep habits for an activity.

1. Pass `activity` as a slug such as `futbol`, `fitness`, or `satranc`. Omit it to use the active Gelişim track.
2. `skill_path_nutrition` reads that catalog's tip cards, path hint, and today's checks.
3. `skill_path_nutrition_check` toggles a catalog item id from the snapshot.
4. `skill_path_nutrition_note` writes a short tagged note. Do not add calorie, diet, or supplement advice.

## Safe usage

- Auth is a user API token. Do not bypass login or invent tokens.
- Never put tokens, passwords, PINs, or customer secrets in notes, logs, skill files, or model context.
- Password tools return approval ids only. Humans approve in Gelen / Onaylar.
- Customer data stays closed to AI unless the human opens it.
- Prefer one clear note over a dashboard dump.
- If a call returns 401, stop and ask the human to set `NOTINGEN_TOKEN`.
