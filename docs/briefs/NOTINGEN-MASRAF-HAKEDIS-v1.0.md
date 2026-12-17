# NOTINGEN — Masraf ve hakediş

Sürüm: v1.0  
Tarih: 2026-12-16  
Kaynak: sahip + ChatGPT ürün incelemesi. Bu dosya üzerine yazılmaz; revizyon için v1.1 açılır.  
İlgili: `docs/briefs/NOTINGEN-VIZYON-SSOT-AI-v1.1.md`, `docs/ROADMAP.md` (X16–X18)

## Tek cümle

Masraf yönetimi çekirdek özelliktir: fiş girişi form doldurmadan (kamera / paylaşım / AI / e-posta / PDF), müşteriye yansıtma ve aktivite + masraf + hakediş tek çetede birleşir.

Ana menüye yeni sekme eklenmez. Giriş: **＋ → Masraf**; alan içinde **Masraflar / Hakediş**.

---

## 1. Giriş kanalları

```text
Kamera · Paylaşım menüsü · ChatGPT/MCP · E-posta · PDF/foto · NOTINGEN UI
        │
        ▼
   Fişi oku (OCR + AI) — belirsiz alanı uydurma
        │
        ▼
   Ayrıştır (işletme, tarih, tutar, KDV, kategori adayı)
        │
        ▼
   Mükerrerlik (aynı fiş iki kanaldan → tek kayıt)
        │
        ▼
   Masraf kartı (Bekliyor) → insan Düzenle / Onayla
```

Örnek: fotoğraf + “Köksan’a yaz” → AI ayrıştırır, müşteri Köksan, durum Bekliyor.

WhatsApp: **yetkili entegrasyon veya telefon paylaşım menüsü** — bağımsız WhatsApp klonu yapılmaz (freeze).

---

## 2. Masraf kartı (alanlar)

| Alan | Not |
| --- | --- |
| Kategori | Kullanıcı düzenlenebilir sözlük (aşağıda) |
| İşletme / belge no / belge tarihi / saat | OCR; okunamayan boş kalır |
| Matrah · KDV · toplam | Para birimi (TL varsayılan) |
| Müşteri · proje | Alan bağlantısı |
| Ödeme yöntemi | Nakit / kart / … |
| Masraf sahibi | Kullanıcı |
| Yansıtılacak | Evet / hayır (müşteri vs işletme vs kişisel) |
| Durum | Yaşam döngüsü |
| Orijinal ek | Fotoğraf / PDF (zorunlu tercih; fişsiz kayıt da mümkün) |

**Kural:** AI belirsiz veya okunamayan alanı tahminle doldurmaz; boş bırakır veya “kontrol et” işaretler.

---

## 3. Kategori sözlüğü (varsayılan; kullanıcı değiştirir)

Yemek · Yakıt · Ulaşım · Seyahat · Konaklama · Otopark · Geçiş (HGS) · Teknoloji · Abonelik · İletişim · Ofis · Kişisel (+ özel kategoriler).

---

## 4. Çetele (ay görünümü)

- Toplam harcama
- Müşteriye yansıtılacak · Kendi işletme · Kişisel
- Tahsilat: tahsil edildi / bekliyor
- Müşteri bazında çubuk özet

---

## 5. Aktivite + masraf + hakediş

Bir müşteri / dönem için:

| Kalem | Kaynak |
| --- | --- |
| Danışmanlık günü / saat | Aktivite (Bugün) |
| Uçak, otel, yemek, taksi… | Masraf (yansıtılacak) |
| **Hakediş toplamı** | Aktivite ücreti + yansıtılan masraflar |

Komut örneği: “Köksan’ın bu ayki aktivitelerini ve masraflarını çıkar, hakediş dosyasını hazırla.”

Çıktı: aktivite listesi · masraf listesi · fiş ekleri · yansıtılacak · faturalanan · tahsil edilen · kalan alacak (Excel/Markdown export).

---

## 6. Yaşam döngüsü

```text
Fiş alındı → AI okudu → Kontrol → Kaydedildi → Müşteriye iletildi
  → Onaylandı → Faturalandı / talep → Tahsil edildi → Kapandı
```

Her aşama: zaman damgası + işlem geçmişi.  
Mükerrer: aynı belge hash / tutar+tarih+işletme+ek — ikinci kanal yeni satır açmaz.

---

## 7. Takım (V5) ve SAP (Later)

Personel çeker → AI ayrıştırır → projeye bağlar → yönetici onayı → muhasebe → ödeme → kapanış.  
SAP FI entegrasyonu Later (sahip onayı); önce NOTINGEN SSOT.

---

## 8. MCP / ChatGPT komut örnekleri (izinli kapsam)

- Bu fişi Gratis’e masraf yaz.
- Bugün 350 TL taksi, fişim yok.
- Geçen ay yemek toplamı?
- Köksan’ın ödenmemiş masrafları.
- Bu ay aboneliklerim.
- Muhasebeye Excel.
- Aralık eksik fişler.
- Bu seyahatin toplam maliyeti.
- Bu müşteri ne kazandırdı? (aktivite + masraf + tahsilat)

Secret/kasa değerleri masraf araçlarına karışmaz.

---

## 9. IA yerleşimi

| Yer | Ne |
| --- | --- |
| ＋ menü | **Masraf** (sekme yok) |
| Alan (müşteri) | Masraflar · Hakediş |
| Bugün (opsiyonel panel) | Bugünkü / bekleyen masraflar |
| MCP | `expense_*` araçları (scope ayrı; yazma onayı politikası) |

---

## 10. Uygulama sırası (ROADMAP)

1. **X16** — Masraf modeli + manuel/foto giriş + çetele (V1)
2. **X17** — OCR/AI ayrıştırma + mükerrerlik + MCP komutları (V3)
3. **X18** — Hakediş paketi (aktivite×masraf×tahsilat) + export (V1/V3)
4. Takım onay zinciri → V5; SAP FI → Later
