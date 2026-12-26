# Botlar, MCP, CLI, Skill

NOTINGEN not yüzeyi sade kalır. Botlar aynı hub notlarını MCP, CLI veya REST ile kullanır.

Uygulama içi kopya sayfası: `/admin/notingen/botlar`  
Skill dosyası: `skills/notingen/SKILL.md`  
Ham skill: `/skills/notingen/SKILL.md`

## Kurulum

1. Panelde **API anahtarları** → token oluştur. Önerilen kapsam: `vault,cards,write`.
2. Token yalnızca ortam değişkeninde durur:

```bash
export NOTINGEN_URL=https://notingen.com
export NOTINGEN_TOKEN=YOUR_NOTINGEN_TOKEN
```

Gerçek token, şifre veya PIN bu belgeye yazılmaz.

## Hangi not?

Günlük Notlar listesi hub notudur (`hub_entries`, kind=note).  
MCP: `hub_note_*` ve `hashtag_list`.  
REST: `/api/hub/notes`.  
Eski `/api/notes` ve MCP `note_create` dosya/Markdown deposudur; mevcut istemciler için durur.

## MCP

- `POST https://notingen.com/mcp`
- `Authorization: Bearer YOUR_NOTINGEN_TOKEN`
- Streamable HTTP: `initialize`, `tools/list`, `tools/call`
- `notifications/*` → 202
- `GET /mcp` → 405 (ayrı SSE yok)

Araçlar: `hub_note_list`, `hub_note_search`, `hub_note_read`, `hub_note_create`, `hub_note_update`, `hashtag_list`.  
`#Fikri` başlık, gövde veya `tags` içinde yeter.

Gelişim Yolu açıksa beslenme: `skill_path_nutrition`, `skill_path_nutrition_check`, `skill_path_nutrition_note`. `activity` slug: `futbol`, `fitness`, `satranc`. Kalori, diyet veya takviye dili yok.

Grup defteri (varsayılan `activity_slug=futbol`): `coach_roster_get`, `coach_member_list`, `coach_member_add`, `coach_assignment_give`, `coach_assignment_status`, `coach_progress`, `coach_invite_join`.  
`role`: `antrenor`, `veli`, `ogretmen`, `kaptan`, `arkadas`, `oyuncu`.

Gelişim Yolu gönderimleri (her aktivite): `activity_submission_list`, `activity_submission_get`, `activity_submission_request_ai`, `activity_submission_review`.  
`reviewer_role`: `antrenor` | `veli` | `ogretmen` | `kaptan` | `arkadas` | `ai`.  
REST: `/api/activity/submissions`.

Ayrıntı: `docs/NOTINGEN_MCP_VAULT.md`.

## CLI

Hafif istemci (ajanlar ve terminal):

```bash
python3 cli/notingen status
python3 cli/notingen notes list
python3 cli/notingen notes search Fikri
python3 cli/notingen notes add --title "Fikir" --body "Ilk taslak #Fikri"
python3 cli/notingen hashtags
python3 cli/notingen nutrition --activity futbol
python3 cli/notingen nutrition check water --activity futbol
python3 cli/notingen coach roster
python3 cli/notingen coach add --name "Ali" --jersey 10
python3 cli/notingen coach homework --title "Gunde 5 dk sol ayak duvar pasi"
python3 cli/notingen coach progress
python3 cli/notingen submissions list --activity futbol
python3 cli/notingen submissions review 12 --decision approved --stars 3 --role ai --feedback "Hareket tamam"
```

Rust istemci: `docs/CLI.md` ve `native/notingen-cli`.

## REST

| Method | Path | İş |
| --- | --- | --- |
| GET | `/api/hub/notes?q=&tag=` | Liste / ara |
| POST | `/api/hub/notes` | Oluştur |
| GET | `/api/hub/notes/:id` | Oku |
| PATCH | `/api/hub/notes/:id` | Güncelle / etiketle |
| GET | `/api/hub/hashtags` | Hashtag listesi |
| GET | `/api/skill_path/nutrition?activity=futbol` | Aktivite beslenme tavsiyesi ve günlük kontrol |
| POST | `/api/skill_path/nutrition/check` | Katalog maddesini işaretle (`activity` + `item`) |
| POST | `/api/skill_path/nutrition/note` | Kontrolü kısa etiketli nota yaz |
| GET | `/api/coach/roster?activity_slug=` | Grup defteri |
| GET/POST | `/api/coach/members` | Üye listele / ekle |
| GET/POST | `/api/coach/assignments` | Ödev listele / ver |
| PATCH | `/api/coach/assignments/:id` | Durum güncelle |
| GET | `/api/coach/progress` | Gelişim özeti |
| GET/POST | `/api/activity/submissions` | Gönderim listele / oluştur |
| POST | `/api/activity/submissions/:id/review` | Gönderimi onayla veya tekrar iste |

Auth: `Authorization: Bearer YOUR_NOTINGEN_TOKEN`.

## Botlar

Grok Bot, Claude, ChatGPT, Cursor, Codex, Orca, Hermes:

1. Skill dosyasını yükle veya `/admin/notingen/botlar` üzerinden kopyala.
2. MCP varsa MCP kullan.
3. Terminal ajanıysa CLI kullan.
4. İkisi de yoksa REST kullan.

## Güvenlik

- Token sohbete yapıştırılmaz.
- `vault_request` şifre döndürmez; insan onaylar.
- Müşteri verisi AI için varsayılan kapalıdır.
- 401 gelirse dur; insandan `NOTINGEN_TOKEN` iste.
