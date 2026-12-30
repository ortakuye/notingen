# NOTINGEN yol haritası

**Özet:** Operasyon merkezi (SSOT) — İlker · ekip · AI.  
**Vizyon:** `PRODUCT_VISION.md` · TR brief `briefs/NOTINGEN-VIZYON-SSOT-AI-v1.1.md` · ADR 006  
**Masraf:** `EXPENSE_MANAGEMENT.md` · **ERP:** `ERP_INTEGRATIONS.md` / `SAP_INTEGRATION.md` / `LRP_INTEGRATION.md`  
**Slogan:** Senin bilgin. Senin ekibin. Senin yapay zekâların. Senin kontrolünde.

**Deneme:** `/admin/notingen/deneme` · güncel `2026.12.30-not-md-kota` (önceki: `2026.12.30-fitness-gorsel-video`)

---

## Freeze

Mesaj / sosyal / eşleşme yeni özellik yok (kod kalır). WhatsApp klonu yok. Canlı SAP/LRP işlem yok (şimdilik mimari).

---

## Faz 1–11 (dürüst durum)

| Faz | Kapsam | Durum |
| --- | --- | --- |
| **1** Kritik düzeltmeler | Hatırlatıcı mükerrerliği, Bugün etiketleri, TZ, MCP `write`/tasks, card_search | **Kısmi ✅** — MCP çift yazım/`write`/etiket OK; LocalTime Notlar due + Bağlantılar card_search (#32); birleşik Bugün paneli → Faz 2 |
| **2** IA sadeleştirme | 5 menü, Alanlar, ＋, arama | **Açık** (hedef IA dokümanda; UI hâlâ 4 sekme) |
| **3** Not/dosya | Markdown, DOX, çoklu depolama, sync | **Kısmi ✅** (#29 MdNotes/GitHub; Drive/P2P Later) |
| **4** Takvim | Dört tarih, görünümler, bağlar | **Kısmi ✅** (ADR 005 + CalendarLive; OAuth Later) |
| **5** Masraf | Fiş, OCR, kart, rapor | **Spec ✅ / kod yok** |
| **6** AI merkezi | MCP genişleme, AI kimlikleri, hafıza | **Kısmi** (MCP+vault; ajan kartları yok) |
| **7** Kasa/onay | Merkezi erişim, TTL izin, geçmiş | **Kısmi** (vault_request+Onaylar) |
| **8** Takım | Roller, paylaşım, onay | **Later** |
| **9** Finans | Hakediş, fatura, tahsilat, kârlılık | **Spec ✅ / kod yok** |
| **10** Harici | Drive, takvim, WhatsApp, e-posta | **Later** |
| **11** ERP | LRP + SAP FI adaptörleri | **Mimari prep ✅ / canlı yok** |

Hedef IA: **Bugün · Alanlar · ＋ · Kasa · Ben** (Masraf ＋ ve alanda).

---

## Now (PR stack)

| Madde | PR | Durum |
| --- | --- | --- |
| N6 MdNotes + takvim | #29 | açık / WIP merge |
| N7 Bugün day picker + demo | #31 | açık |
| N8 Vizyon + DOX + ERP prep | #32 | açık |
| N9 Rust CLI + Tauri desktop | (bu dal) | `native/notingen-*`; Ctrl+Y / yank |

---

Self-host / modül ayrımı: `docs/self-host-and-module-isolation.md`. Tam kurulum veya yalnızca `onay` düğümü. Notlar ana ekranı değişmez.

## Next (öncelik)

- **X16** Masraf modeli + manuel/foto (Faz 5)
- **X17** OCR/AI + MCP expense_* + dedupe
- **X18** Hakediş paketi (aktivite × masraf × tahsilat)
- **X11** ＋ evrensel hızlı kayıt + doğal Türkçe parse
- **X12** Alanlar iskeleti
- **X10** Bugün birleşik paneller (kişiye özel)
- **X14–X15** AI kimlikleri + işlem yetki matrisi
- **X6–X9** müşteri sistem kartı, TipTap, Card modeli, Yjs (ihtiyaçla)

---

## Later

V5 takım · V6 OAuth/Drive · SAP FI / LRP canlı adaptör (kaynak keşfinden sonra) · E2E kasa · Oban · FCM · Human Gateway
