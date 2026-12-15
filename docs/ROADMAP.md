# NOTINGEN yol haritası

**Özet (TR):** NOTINGEN = kişisel + profesyonel operasyon merkezi (SSOT). Bilgi, aktivite, masraf, hakediş, yetki ve AI koordinasyonu burada.  
**Vizyon:** `docs/briefs/NOTINGEN-VIZYON-SSOT-AI-v1.1.md` (v1.0 arşiv) · Masraf: `docs/briefs/NOTINGEN-MASRAF-HAKEDIS-v1.0.md` · ADR: `docs/adr/006-ssot-ai-coordination.md`  
**Slogan:** Senin bilgin. Senin ekibin. Senin yapay zekâların. Senin kontrolünde.

**Deneme sihirbazı:** `/admin/notingen/deneme` — güncel demo `2026.12.16-notingen-demo`. Her kullanıcıya görünür PR adım ekler veya demoyu günceller.

Diğer kaynaklar: `docs/UNIVERSAL_WORKSPACE.md`, `docs/NOTINGEN_MCP_VAULT.md`, manifesto `docs/briefs/AND-NOTINGEN-MATTERS-v1.0.md`, brif `docs/briefs/NOTINGEN-AJAN-BRIFI-v1.1.md`.

---

## Dondurulan (freeze)

- Mesajlaşmaya yeni özellik (medya/ses vb. brifteki sıra 8’e kadar yok)
- Sosyal paylaşım / akış yeni özellik
- Eşleşme (matchmaking) yeni özellik
- Mevcut kod bozulmadan kalır; UI Daha / isteğe bağlı modüle kayar

**Bilerek şimdi yapılmayan:** kendi büyük AI sohbet uygulaması, kapsamlı ERP/FI, alışveriş/fiyat platformu genişletmesi, bağımsız WhatsApp klonu (masraf için paylaşım menüsü / yetkili bağlayıcı OK).

---

## Faz haritası (vizyon V1–V6)

| Faz | Kapsam | Durum (2026-12-16) |
| --- | --- | --- |
| **V1** Kişisel çalışma alanı | Not, Markdown, görev, tarihler, takvim, aktivite, Bugün, **manuel/foto masraf** | İlerliyor (N4–N8) |
| **V2** Veri bağımsızlığı | Yerel / telefon / bilgisayar / sunucu / GitHub senkron | Kısmi (MdNotes; P2P Later) |
| **V3** AI çalışma merkezi | MCP, DOX, ortak hafıza, AI görevleri, **OCR masraf + hakediş paketi** | MCP + vault_request var |
| **V4** Güvenli erişim | Kasa, onay, süreli işlem, AI ajan kartları | Onaylar var; işlem matrisi Next |
| **V5** Takım | Alanlar, üyeler, roller, **masraf onay zinciri** | Later |
| **V6** Ekosistem | Drive, OneDrive, takvim OAuth, e-posta; **SAP FI Later** | Later |

Hedef IA: **Bugün · Alanlar · ＋ · Kasa · Ben**. Masraf = ＋ ve alan içi (yeni sekme yok).

---

## Now (şimdi — sırayla, PR başına bir madde)

### N6 — Markdown çoklu depolama + GitHub + takvim (#29) ✅ / Later cilası
- **Done:** MdNotes, dosyalar, takvim, ICS, GitHub Contents, DOX/MCP iskeleti.
- **Later in N6:** Google/Outlook OAuth canlı, sürükle-bırak, P2P sync.
- **ADR:** 004, 005

### N7 — Bugün day/month picker + tek deneme demosu (#31)
- **Goal:** Tarihe tıkla → gün/ay seçici; tek anlaşılır demo.
- **Acceptance:** `#today-date-button`, `#day-picker-panel`; `2026.12.16-notingen-demo`.
- **Faz:** V1

### N8 — Vizyon kilidi (#32)
- **Goal:** SSOT + AI + operasyon merkezi + masraf/hakediş sözleşmesi (doküman).
- **Acceptance:** vizyon v1.1, `NOTINGEN-MASRAF-HAKEDIS-v1.0.md`, ADR 006 güncel; freeze korunur.
- **Faz:** ürün sözleşmesi (kod yok)

---

## Now (önceki maddeler)

### N1 — Güvenli AI secret / link paylaşımı ✅
### N2 — Notion kalitesinde mobil notlar ✅
### N3 — WhatsApp-basit mesajlaşma ✅ (freeze)
### N4 — SAP Bugün: ticket + günlük dakika (WIP → V1)
### N5 — Mantık + görünüm (çekirdek 4; hedef 5) (WIP → V1)

---

## Next (V1–V4 öncelik)

### X16 — Masraf modeli + manuel/foto giriş + ay çetelesi (V1)
- **Goal:** Masraf kaydı (müşteri, kategori, tutar, yansıtma, ek); ＋ menü / alan Masraflar; mükerrerlik için kimlik alanları.
- **Acceptance:** sahip izolasyonu; fişsiz kayıt OK; belirsiz OCR alanı yok (manuel); deneme adımı.
- **Brief:** `NOTINGEN-MASRAF-HAKEDIS-v1.0.md`

### X17 — Masraf OCR/AI + MCP komutları + mükerrerlik (V3)
- **Goal:** foto/PDF → önerilen kart; AI uydurmaz; kanal çapraz dedupe; MCP expense araçları.
- **Acceptance:** boş/şüpheli alanlar işaretli; aynı fiş iki kanaldan tek kayıt.

### X18 — Hakediş paketi: aktivite × masraf × tahsilat (V1/V3)
- **Goal:** müşteri+ay için aktivite + yansıtılan masraf + fatura/tahsilat/kalan; export.
- **Acceptance:** “Köksan bu ay hakediş hazırla” MCP veya UI paketi.

### X10 — Bugün kişiselleştirilebilir paneller (onay / görev / aktivite / masraf / son çalışmalar)
### X11 — ＋ hızlı kayıt + serbest metin önerisi (Masraf dahil)
### X12 — Alanlar iskeleti (+ Masraflar · Hakediş)
### X13 — DOX: AGENTS / DURUM / KARARLAR
### X14 — Yapay zekâlarım kartları
### X15 — AI işlem yetki matrisi — vault_request üstüne
### X6 — Müşteri ekranı: sistem / VPN alanları
### X7 — TipTap cilası; JSON kaydet; Yjs yok
### X8 — Ortak items / Card modeli — tek kayıt ilişkileri
### X3 — Universal Card / providers (spec önce)
### X9 — Yjs + y_ex + Channels (ihtiyaç + brif ölçütleri)

### X1 / X2 — Sosyal / eşleşme ✅ sonra freeze

---

## Later (sahip onayı)

- V5 takım rolleri + masraf onay zinciri
- V6 Google Drive / OneDrive / takvim / e-posta OAuth
- SAP FI masraf entegrasyonu
- İstemci E2E kasa (Argon2 WASM + tehdit modeli)
- Oban (hatırlatma arka planı)
- Android Autofill + paylaşım hedefi
- FCM push + AI bağlama ekranı
- Ctrl+K, evrensel arama, gelen kutusu, zaman çizelgesi
- Human Gateway / Marketplace (`docs/roadmap/universal-human-gateway.md`)
- Mesaj medyası (yalnızca onay/AI akışını destekleyecek kadar)
