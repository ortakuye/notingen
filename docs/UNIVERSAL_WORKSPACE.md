# Universal Digital Workspace — durum, boşluklar, backlog

**Ürün north star (2026-12-16):** `docs/briefs/NOTINGEN-VIZYON-SSOT-AI-v1.1.md` + ADR 006 — NOTINGEN = SSOT + AI + operasyon merkezi (aktivite · masraf · hakediş). Bu dosya Universal Card / Gateway teknik backlog’udur; öncelik çakışırsa vizyon + `docs/ROADMAP.md` kazanır.

Hard rules korunur: private-by-default; şifreler asla paylaşılmaz / AI context’e gitmez; cihaz-içi kasa sunucuya plaintext göndermez. AI’ya mümkün olduğunca secret yerine süreli brokered işlem.

## Mevcut durum (2026-12-11)

| Vizyon parçası | Kodda ne var | Uyum |
| --- | --- | --- |
| Everything is a Card | `hub_entries` sayfa + `content_blocks` (`Content` / `BlockType` / `Registry`) | Kısmi — tek model başlangıcı; Card adı ve çoklu capability henüz ince |
| Extensible blocks | Pluggable `BlockType` + şablonlar + görünümler | Uyumlu; Capability registry’ye evrilecek |
| Native-first | Notlar, görev/alışveriş, bağlantı, fiyat, mesaj, cihaz kasası, Vaultwarden linki | Kısmi Native; harici adapter yok |
| Provider adapters | Yok (yalnızca OneNote probe, Vaultwarden URL, Infisical stub) | Eksik |
| MCP / AI gateway | `POST /mcp` + scoped Bearer; vault_request → Onaylar | Uyumlu (brokered/sealed; secret yok) |
| Universal memory | Yok | Eksik |
| Control center | MobileShell sekmeleri + dashboard | Kısmi |
| Security first | Cloak, Privacy, password `shareable: false`, device vault | Uyumlu — AI yolları açılırken sıkı tutulmalı |
| Views | List/note editor + filtreli view’lar | Kanban/graph/inbox yok |
| Marketplace | Yok | Sonraki faz |
| Social / Match | Akış + Eşleşme (opt-in) canlıda | Çalışıyor; vizyon backlog’unda Control Center ile birleştirilecek |

Canlı imaj (doğrulandı): `e-any-panel:notingen-social2-20261211` — #7+#8+#9 içerir.

## Uyumsuz / riskli alanlar

- Ayrı legacy tablolar (reminders/shopping/bookmarks/prices) hâlâ yazıyor; Card Source of Truth’a tamamen geçilmedi.
- AI’ya açık MCP yok → harici modeller workspace’i kullanamıyor.
- Provider seçimi kullanıcı/workspace/kart seviyesinde yok.
- Hafıza katmanı ve denetim (kim/ne/ne zaman/hangi araç) yok.
- Web push fanout hâlâ iskelet; Onaylar inbox + PubSub anlık. WebAuthn PIN yerine geçebilir.

## Geri dönüşü zor değişiklikler

1. `hub_entries` + `content_blocks`’u Card kimliği yapmak (legacy dual-write kaldırılınca).
2. MCP OAuth scope modeli (token’lara scope alanı).
3. Embedding/arama indeksi — kasa alanları asla index’e girmemeli.

Migrasyon kuralı: kaynak satırları silme; `legacy_table`/`legacy_id` + DB dump + image tag rollback.

## Aşamalı backlog

### Faz 0 — tamamlandı
Login normalize, mobile shell, blocks+messaging, social/match, canlı E2E, #7/#8/#9 merge.

### Faz 1 — foundation (tamam)
- Card facade + Capability + Native providers + MCP + audit/memory
- NOTINGEN vault_request / Onaylar / brokered+sealed+plain + PIN re-auth (`docs/NOTINGEN_MCP_VAULT.md`)

### Future — Universal Human Gateway (liste; kodlama yok)
- Vizyon: `docs/roadmap/universal-human-gateway.md` · özet: `docs/ROADMAP.md`
- Mevcut temeller: Card/Capability, vault_request + Onaylar, MCP, Audit, Control Center
- Rezerve: `EAnyPanel.HumanGateway`, Capability id’leri (human_action, approval, …)

### Faz 2
- Memory semantik/FTS, çelişki, hassasiyet sınıfı
- Control Center LiveView (inbox: görev/mesaj/AI/onay)
- Provider bindings UI (capability → native|external)
- Social/Match Control Center’a bağla

### Faz 3
- Harici adapter iskeletleri (Todoist, Raindrop, Google Calendar) — resmi API doğrulaması sonrası
- OAuth app + webhook
- Kanban / calendar / graph views

### Faz 4
- Marketplace eklenti sözleşmesi, freemium kapıları, self-host paket

## Mimari kararlar (korunacak)

- Phoenix/LiveView + Ecto + Cloak; HTTP için Req.
- Card kimliği: `hub_entries.id` (kind=note). Bloklar capability örnekleridir.
- AI asla şifre plaintext almaz; `vault_request` yalnızca onay kaydı üretir.
- Native provider varsayılan; harici seçilmeden “destekleniyor” gösterilmez.
