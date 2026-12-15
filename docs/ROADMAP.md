# NOTINGEN yol haritası

**Özet (TR):** SAP danışmanı kişisel alanı: not, şifre, bookmark, müşteri eksenli aktivite/ticket. AI onay kapısı ikincil. Mesajlaşma / sosyal / eşleşme kodu kalır, yeni özellik dondurulur. Brif: `docs/briefs/NOTINGEN-AJAN-BRIFI-v1.1.md` (delta; v1.0 silinmez). Değerlendirme: `...-DEGERLENDIRME-v1.1.md`. Manifesto: `docs/briefs/AND-NOTINGEN-MATTERS-v1.0.md`.

**Deneme sihirbazı:** Her sürümden sonra `/admin/notingen/deneme` — her PR `priv/test_wizards/` altına adım ekler.

Kaynak vizyonlar: `docs/UNIVERSAL_WORKSPACE.md`, `docs/roadmap/universal-human-gateway.md`, `docs/NOTINGEN_MCP_VAULT.md`.

---

## Dondurulan (freeze)

- Mesajlaşmaya yeni özellik ekleme (medya/ses vb. brifteki sıra 8'e kadar yok)
- Sosyal paylaşım / akış yeni özellik
- Eşleşme (matchmaking) yeni özellik
- Mevcut kod bozulmadan kalır

---

## Now (şimdi — sırayla, PR başına bir madde)

### N6 — Markdown çoklu depolama + GitHub + takvim tarihleri (WIP)
- **Goal:** MdNotes; hedefler desktop/mobile/server/github; girişte tek tarih (belge); takvim ekranı; ICS; DOX/MCP.
- **Acceptance:** `/admin/notingen/dosyalar`, `/admin/notingen/takvim`; sunucu kapalıysa gövde yok; GitHub Contents API; deneme sihirbazı.
- **Later in N6:** Google/Outlook OAuth canlı, sürükle-bırak, P2P sync.
- **ADR:** `docs/adr/004-note-storage-markdown.md`, `docs/adr/005-calendar-date-management.md`

---

## Now (önceki maddeler)

### N1 — Güvenli AI secret / link paylaşımı (vault_request cilası) ✅
- **Done:** PR #16 canlı (`notingen-vault-polish-20261211`).

### N2 — Notion kalitesinde mobil notlar ✅
- **Done:** PR #17 canlı (`notingen-mobile-notes-20261211`).

### N3 — WhatsApp-basit mesajlaşma ✅ (özellik donduruldu)
- **Done:** PR #18 / #27. Yeni mesaj özelliği eklenmez.

### N4 — SAP Bugün: ticket + günlük dakika (WIP)
- **Goal:** Telefondan hızlı ticket aç/takip; bugün hangi müşteriye kaç dakika; ay özeti.
- **Acceptance:** `/admin/notingen/isler`; mobil ilk sekme Bugün; ticket_no/transport/modül; hızlı satır; deneme sihirbazı; yatay taşma yok.
- **Approach:** Mevcut `hub_entries` kind=activity (büyük `items` migration yok; sahip onayı gerekir).
- **Done when:** Bu PR merge + canlı smoke.

### N5 — Mantık + görünüm oturtma (WIP)
- **Goal:** Çekirdek 4 sekme (Bugün · Notlar · Şifreler · Onaylar); ilk viewport tek iş; sakin teal/koyu tüketici görünümü.
- **Acceptance:** Mesajlar Daha’da; Bugün formu kapalı başlar; notlarda arama önde; `NOTINGEN-MANTIK-GORUNUM-v1.0.md`; deneme sihirbazı.
- **Done when:** Bu PR merge + canlı smoke.

---

## Next

### X1 — Sosyal paylaşım ✅ (freeze sonrası yeni iş yok)
### X2 — Eşleşme ✅ (freeze sonrası yeni iş yok)
### X3 — Universal Card / providers (spec önce; brif §8)
### X4 — Android APK ✅
### X5 — Mesaj içi onay + Bağla ✅ (çekirdek kaldı; genişletme Bağla ile)
### X6 — Müşteri ekranı: sistem / VPN alanları (VPN açılmaz; kayıt + deep link)
### X7 — TipTap editör cilası (`/` menü, sürüm geçmişi) mevcut not yolu üzerinde
- JSON kaydet; Yjs / `y_ex` yok. Bkz. brif v1.1 sıra.
### X8 — Ortak items modeli (geri alınabilir migration; yedek zorunlu; ayrı onay)
### X9 — Yjs + y_ex + Channels (yalnızca çoklu cihaz / ortak not ihtiyacı + brif v1.1 kabul ölçütleri yeşil)

---

## Later (sahip onayı)

- İstemci E2E kasa (Argon2 WASM + tehdit modeli belgesi)
- Oban (hatırlatma/fiyat arka planı)
- Android Autofill + paylaşım hedefi
- FCM push + AI bağlama ekranı
- Mesaj medyası (yalnızca onay/AI akışını destekleyecek kadar)
- Human Gateway / Marketplace
