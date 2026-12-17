# NOTINGEN vizyonu — SSOT + AI çalışma merkezi

Sürüm: v1.0  
Tarih: 2026-12-16  
Kaynak: sahip + ChatGPT ürün incelemesi (ürün yönü). Bu dosya üzerine yazılmaz; revizyon için v1.1 açılır.  
İlgili: `docs/ROADMAP.md`, `docs/UNIVERSAL_WORKSPACE.md`, `docs/NOTINGEN_MCP_VAULT.md`, `docs/briefs/AND-NOTINGEN-MATTERS-v1.0.md`

## Tek cümle

**NOTINGEN, İlker’in, ekibinin ve yapay zekâlarının ortak çalışma merkezidir:** insan karar verir, AI iş yapar, NOTINGEN bilgiyi, yetkiyi, geçmişi ve koordinasyonu yönetir.

## Slogan

> NOTINGEN — Senin bilgin. Senin ekibin. Senin yapay zekâların. Senin kontrolünde.

İşlerin hafızası NOTINGEN’de kalır; model, cihaz veya ekip üyesi değişince kurumsal/kişisel hafıza kaybolmaz.

---

## 1. Mimari (SSOT)

```text
                  İLKER
                    │
          ┌─────────┴─────────┐
          │                   │
        EKİP             YAPAY ZEKÂLAR
          │            ChatGPT · Claude
          │            Codex · diğer
          └─────────┬─────────┘
                    │
             ┌──────┴───────┐
             │  NOTINGEN    │
             │ Bilgi·Hafıza │
             │ İş·Yetki     │
             │ Onay·Geçmiş  │
             └──────┬───────┘
                    │
         SAP · SSH · Dosya · Takvim · E-posta
```

**Single Source of Truth (SSOT)**

| Ne | Kural |
| --- | --- |
| Müşteri / alan bilgisi | Tek yerde |
| İşin güncel durumu | Tek yerde (`DURUM.md` + yapılandırılmış kayıt) |
| Kararın aslı | Tek yerde (`KARARLAR.md`) |
| Erişim yetkisi | Tek yerden (kasa + onay) |
| AI ortak hafızası | NOTINGEN’den beslenir |
| Cihazlar | Seçilmiş kopya taşır; asıl kayıt SSOT’tur |

NOTINGEN’e büyük tek bir “her şeyi yapan AI” gömülmez. Mevcut modeller MCP / Bağla üzerinden birlikte çalışır.

| Bileşen | Sorumluluk |
| --- | --- |
| Sahip | Karar, öncelik, yetkilendirme |
| Ekip | İşlerin gerçekleştirilmesi |
| ChatGPT / Claude | Analiz, araştırma, doküman |
| Codex | Yazılım, teknik işlem |
| Diğer AI | Uzmanlık alanına göre |
| NOTINGEN | Bilgi, hafıza, görev, erişim, koordinasyon |

Örnek: “Gratis arşivlemeye kaldığımız yerden devam” → AI, izinli kapsamda son durumu, kararları, açık işleri, dokümanları, sistem kartlarını, proje `AGENTS.md` ve önceki AI çalışmalarını okur; bitince çalışmayı NOTINGEN’e yazar.

---

## 2. Ana erişim (hedef IA)

Beş nokta (mobil alt şerit hedefi):

| 🏠 Bugün | 📚 Alanlar | ＋ | 🔐 Kasa | 👤 Ben |

| Ekran | İş |
| --- | --- |
| **Bugün** | Günaydın özeti, tarih şeridi, onaylar, bugünkü etkinlik/görev, aktivite süreleri, son çalışmalar; bölümler kişiselleştirilebilir |
| **Alanlar** | Favoriler + Kişisel / İş / Geliştirme / Ekipler ağacı; her alan: Genel · Notlar · İşler · Takvim · Dosyalar (+ sistemler, erişimler, AI kuralları yalnızca ilgili alanda) |
| **＋** | Hızlı kayıt: not, görev, aktivite, etkinlik, bağlantı, dosya, kasa, ses; serbest metinden aktivite/görev önerisi |
| **Kasa** | Şifre, SAP, VPN, SSH, DB, API, sertifika; bekleyen / aktif / geçmiş onaylar |
| **Ben** | Profil, çalışma alanları, ekip, AI’lar, cihazlar, depolama/senkron, takvim, bildirim, güvenlik, ayar |

**Geçiş:** Bugün mevcut çekirdekte vardır. Kasa ≈ Şifreler + Onaylar birleşimi. Alanlar / ＋ / Ben aşamalı (ROADMAP V1→V5). Mesaj / sosyal / eşleşme / alışveriş / fiyat: Daha’da kalır, dondurulur veya isteğe bağlı modül.

---

## 3. AI yetkilendirme merkezi (ticari çekirdek)

AI şifreyi mümkün olduğunca **almaz**; onaylanan **işlemi** süreli / kapsamlı çalıştırır.

| Yetki | Örnek |
| --- | --- |
| Okuma | Proje dosyalarını incele |
| Düzenleme | Kaynak değiştir |
| Çalıştırma | Test çalıştır |
| Yayınlama | Canlıya al |
| Ticari işlem | SAP kaydı |
| Silme | Belirli veri sil |

TTL: bir defalık · 15 dk · görev bitene · proje kalıcı okuma · anında iptal.  
Her onay: hangi iş için, ne yapıldı — denetim kaydı zorunlu.

**Yapay zekâlarım:** hangi alan/not/yazma; hangi işlemde onay; son iş; bekleyen görev; görünür projeler (ör. Köksan açık, Gratis kapalı).

Mevcut temel: `vault_request` + Onaylar + brokered/sealed (`docs/NOTINGEN_MCP_VAULT.md`). Genişleme: kaynak/işlem matrisi + AI ajan kartları (V3–V4).

---

## 4. DOX hafıza modeli

```text
NOTINGEN/
├── AGENTS.md
├── SAP/
│   ├── AGENTS.md
│   ├── Köksan/  AGENTS · KARARLAR · DURUM · FI · TRM
│   └── Gratis/  …
└── Geliştirme/
    └── NOTINGEN/ AGENTS.md
```

| Dosya | Görev |
| --- | --- |
| **AGENTS.md** | Nasıl çalışılacak? |
| **DURUM.md** | Nerede kaldık? |
| **KARARLAR.md** | Neye, neden karar verdik? |

Aktivite ve görevler yapılandırılmış kayıttır; Markdown görünümleri bunlardan üretilebilir. AGENTS.md günlük olmaz.

---

## 5. Tek kayıt modeli

Bir not sonradan görev, aktivite, toplantı, takvim, ek, paylaşım ve AI kaynağı olabilir — aynı bilgiyi sekiz kez yazmadan. Hedef: ilişkili yetenekler (capability) tek kimlik üzerinde; X8 / Card modeliyle uyumlu.

---

## 6. Takım (V5)

Alan bazlı roller: Sahip · Yönetici · Üye · Misafir · AI.  
Görev atama, yorum, bahsetme, belge paylaşma, onay, geçmiş, iş devri.  
Mesajlaşma mümkün olduğunca iş/belge altında (bağımsız sohbet ürünü değil).

---

## 7. On özellik (ürün kalitesi)

Evrensel arama · Ctrl+K · Gelen kutusu · İlişkili kayıtlar · Zaman çizelgesi · Şablonlar · Sürüm geçmişi · Cihaz yönetimi · AI iş takibi · Standart formatlarda taşınabilirlik.

---

## 8. Bilerek yapılmayanlar (şimdi)

Sosyal akış · insan eşleştirme · kapsamlı alışveriş · fiyat platformu · bağımsız WhatsApp benzeri mesaj · kendi büyük AI sohbet uygulaması · kapsamlı ERP.

Mevcut kod silinmez; isteğe bağlı / Daha / freeze.  
**En büyük risk:** özellik yığınının temel kullanım kolaylığını bozması.

---

## 9. Fazlar (özet)

| Faz | Kapsam |
| --- | --- |
| **V1** | Kişisel alan: not, Markdown, görev, tarihler, takvim, aktivite, Bugün |
| **V2** | Veri bağımsızlığı: yerel, telefon, bilgisayar, sunucu, senkron |
| **V3** | AI merkezi: MCP, DOX, ortak hafıza, AI görevleri |
| **V4** | Güvenli erişim: kasa, onay, süreli işlem, geçmiş |
| **V5** | Takım: alanlar, üyeler, roller |
| **V6** | Ekosistem: Drive, OneDrive, takvimler, e-posta |

Güvenlik ve sahip izolasyonu tüm fazlarda korunur. Öncelik sırası `docs/ROADMAP.md` Now/Next/Later’dadır.
