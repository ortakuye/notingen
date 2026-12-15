# NOTINGEN yol haritası

**Özet (TR):** NOTINGEN = İlker + ekip + AI’ların ortak çalışma merkezi (SSOT). Bilgi, yetki, geçmiş ve koordinasyon burada; modeller değişse hafıza kalır.  
**Vizyon:** `docs/briefs/NOTINGEN-VIZYON-SSOT-AI-v1.0.md` · ADR: `docs/adr/006-ssot-ai-coordination.md`  
**Slogan:** Senin bilgin. Senin ekibin. Senin yapay zekâların. Senin kontrolünde.

**Deneme sihirbazı:** `/admin/notingen/deneme` — güncel demo `2026.12.16-notingen-demo`. Her kullanıcıya görünür PR adım ekler veya demoyu günceller.

Diğer kaynaklar: `docs/UNIVERSAL_WORKSPACE.md`, `docs/NOTINGEN_MCP_VAULT.md`, manifesto `docs/briefs/AND-NOTINGEN-MATTERS-v1.0.md`, brif `docs/briefs/NOTINGEN-AJAN-BRIFI-v1.1.md`.

---

## Dondurulan (freeze)

- Mesajlaşmaya yeni özellik (medya/ses vb. brifteki sıra 8’e kadar yok)
- Sosyal paylaşım / akış yeni özellik
- Eşleşme (matchmaking) yeni özellik
- Mevcut kod bozulmadan kalır; UI Daha / isteğe bağlı modüle kayar

**Bilerek şimdi yapılmayan:** kendi büyük AI sohbet uygulaması, kapsamlı ERP, alışveriş/fiyat platformu genişletmesi, bağımsız WhatsApp klonu.

---

## Faz haritası (vizyon V1–V6)

| Faz | Kapsam | Durum (2026-12-16) |
| --- | --- | --- |
| **V1** Kişisel çalışma alanı | Not, Markdown, görev, tarihler, takvim, aktivite, Bugün | İlerliyor (N4–N6, day picker) |
| **V2** Veri bağımsızlığı | Yerel / telefon / bilgisayar / sunucu / GitHub senkron | Kısmi (MdNotes hedefleri; P2P Later) |
| **V3** AI çalışma merkezi | MCP, DOX (AGENTS/DURUM/KARARLAR), ortak hafıza, AI görevleri | MCP + vault_request var; DOX/hafıza inceltilir |
| **V4** Güvenli erişim | Kasa, onay, süreli işlem yetkileri, AI ajan kartları, denetim | Onaylar + brokered/sealed var; işlem matrisi Next |
| **V5** Takım | Alanlar, üyeler, roller, ortak proje | Later |
| **V6** Ekosistem | Drive, OneDrive, takvim OAuth, e-posta | Later (sahip onayı) |

Hedef IA (aşamalı): **Bugün · Alanlar · ＋ · Kasa · Ben**. Bugün canlı; Kasa = Şifreler+Onaylar birleşimi; Alanlar / ＋ / Ben V1→V5.

---

## Now (şimdi — sırayla, PR başına bir madde)

### N6 — Markdown çoklu depolama + GitHub + takvim (#29) ✅ / Later cilası
- **Done:** MdNotes, dosyalar, takvim, ICS, GitHub Contents, DOX/MCP iskeleti.
- **Later in N6:** Google/Outlook OAuth canlı, sürükle-bırak, P2P sync.
- **ADR:** 004, 005

### N7 — Bugün day/month picker + tek deneme demosu (#31)
- **Goal:** Tarihe tıkla → gün/ay seçici; parçalı wizard’lar yerine tek anlaşılır demo.
- **Acceptance:** `#today-date-button`, `#day-picker-panel`; `2026.12.16-notingen-demo`; precommit yeşil.
- **Faz:** V1

### N8 — Vizyon kilidi (bu PR)
- **Goal:** SSOT + AI koordinasyon vizyonunu brief + ADR + ROADMAP’e yaz; IA/faz sözleşmesi.
- **Acceptance:** `NOTINGEN-VIZYON-SSOT-AI-v1.0.md`, ADR 006; freeze listesi korunur.
- **Faz:** ürün sözleşmesi (kod yok)

---

## Now (önceki maddeler)

### N1 — Güvenli AI secret / link paylaşımı ✅
### N2 — Notion kalitesinde mobil notlar ✅
### N3 — WhatsApp-basit mesajlaşma ✅ (freeze)
### N4 — SAP Bugün: ticket + günlük dakika (WIP → V1)
### N5 — Mantık + görünüm (çekirdek 4 sekme; hedef 5’e evrilecek) (WIP → V1)

---

## Next (V1–V4 öncelik)

### X10 — Bugün kişiselleştirilebilir paneller (onay / görev / aktivite / son çalışmalar)
### X11 — ＋ hızlı kayıt + serbest metinden aktivite/görev önerisi
### X12 — Alanlar iskeleti (müşteri/proje ağacı; alan içi Genel·Notlar·İşler·Takvim·Dosyalar)
### X13 — DOX ayrımı: AGENTS / DURUM / KARARLAR (alan başına; AGENTS şişmesin)
### X14 — Yapay zekâlarım kartları (alan kapsamı, onay politikası, son iş)
### X15 — AI işlem yetki matrisi (okuma/düzenleme/çalıştırma/… + TTL + denetim) — vault_request üstüne
### X6 — Müşteri ekranı: sistem / VPN alanları (VPN açılmaz; kayıt + deep link)
### X7 — TipTap cilası (`/` menü, sürüm geçmişi); JSON kaydet; Yjs yok
### X8 — Ortak items / Card modeli (geri alınabilir; yedek + sahip onayı) — tek kayıt ilişkileri
### X3 — Universal Card / providers (spec önce)
### X9 — Yjs + y_ex + Channels (yalnızca çoklu cihaz ihtiyacı + brif kabul ölçütleri)

### X1 / X2 — Sosyal / eşleşme ✅ sonra freeze

---

## Later (sahip onayı)

- V5 takım rolleri ve alan üyeliği
- V6 Google Drive / OneDrive / takvim / e-posta OAuth
- İstemci E2E kasa (Argon2 WASM + tehdit modeli)
- Oban (hatırlatma arka planı)
- Android Autofill + paylaşım hedefi
- FCM push + AI bağlama ekranı
- Ctrl+K, evrensel arama, gelen kutusu, zaman çizelgesi (ürün kalitesi paketi)
- Human Gateway / Marketplace (`docs/roadmap/universal-human-gateway.md`)
- Mesaj medyası (yalnızca onay/AI akışını destekleyecek kadar)
