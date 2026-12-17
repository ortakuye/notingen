# NOTINGEN ← SAP GUI esin haritası

Sürüm: v1.0  
Tarih: 2026-12-17  
Durum: Tasarım notu (kod yok). SAP GUI klonu değil — danışman alışkanlıklarından seçici esin.  
İlgili: PRODUCT_VISION (Alanlar · ＋ · Ctrl+K), Bugün, Tauri/CLI planı

## Ne alınır / ne alınmaz

| Al | Alma |
| --- | --- |
| Komut alanı (T-code refleksi) | Classic GUI görsel stili (gri, yoğun toolbar) |
| Favoriler + klasör ağacı | Her şeyi tek ekranda sıkıştırmak |
| Çoklu oturum (`/o`) hissi | Transaction kodlarının aynen kopyası |
| Selection screen → Execute | ALV’nin tüm karmaşıklığı ilk günde |
| Status bar / mesaj netliği | Fiori’yi taklit etmek zorunda kalmak |
| Variant / kayıtlı filtre | Modalsız kaydetmeden gezmek (veri kaybı) |

---

## Esin → NOTINGEN karşılığı

### 1. Command field (OK-code) → Ctrl+K / komut kutusu
SAP: `FB03`, `/nSE16`, `/oVA01` — her yerden sıçra.  
**NOTINGEN:** Evrensel komut (ROADMAP kalite paketi + Tauri kısayol):

| Yazılan | Sonuç |
| --- | --- |
| `kok` / `köksan` | Alan / müşteri aç |
| `bugun` / `isler` | Bugün ekranı |
| `not …` | Not oluştur |
| `link https://…` | Bağlantı kaydet |
| `2s koksan trm` | Aktivite hızlı satır (mevcut parse) |
| `masraf 550 yemek kok` | Masraf taslağı (X16+) |
| `/o not` | Yeni “oturum” = yeni sekme/pencere (Tauri) |

CLI aynısı: `notingen add`, ileride `notingen go koksan`.

### 1b. Ctrl+Y (metin seç / blok seç) → yakala ve kaydet
SAP GUI: **Ctrl+Y** ile ekranda normalde zor seçilen metni blok olarak seçip kopyalama — danışman kas hafızasının parçası.

**NOTINGEN karşılığı (üç yüzey):**

| Yüzey | Davranış |
| --- | --- |
| **Web / LiveView** | Seçili metin + kısayol (veya sağ tık): «Nota ekle» / «Görev» / «Hızlı aktivite satırı olarak öner» |
| **Tauri** | Global veya pencere içi **Ctrl+Y** (veya Ctrl+Shift+Y çakışmada): (1) WebView’de seçim varsa onu al; (2) yoksa panoyu al → küçük menü: Not · Bağlantı (URL ise) · ＋ parse |
| **CLI** | `notingen add "$(xclip -o)"` / `notingen yank` — stdin veya pano → not gövdesi |

Kurallar:
- Seçim boşsa no-op veya “pano boş” mesajı.
- URL seçildiyse varsayılan **link**; düz metinse **not** (başlık = ilk satır, gövde = tamamı).
- Belirsiz müşteri/kategori **uydurulmaz**; isterse komut kutusuna düşer.
- Kasa/şifre alanlarından yakalama yok (password input ignore).

### 2. Favorites + Easy Access ağacı → Alanlar
SAP: Favoriler + SAP/User menü ağacı.  
**NOTINGEN:** Alanlar (Kişisel / SAP / Köksan / Gratis…) + ⭐ favori pin.  
Her düğüm: Genel · Notlar · İşler · Takvim · Masraflar — kullanılmayan modül gizlenir (vizyon).

### 3. `/o` çoklu oturum → Tauri / tarayıcı sekmeleri
SAP: Aynı logon, paralel pencere.  
**NOTINGEN:** Tauri’de ikinci pencere veya “Köksan + Bugün” yan yana; web’de tarayıcı sekmesi. Tek SSOT, çok bakış.

### 4. Selection screen → Execute → Liste
SAP: Önce kriter, sonra Execute (F8), sonra ALV.  
**NOTINGEN:** Masraf/hakediş/aktivite raporları: ay + müşteri + durum → çalıştır → tablo + export. Bugün ay seçici bunun hafif hali.

### 5. ALV layout / variant → kayıtlı görünüm
SAP: Kullanıcı kolon, sıralama, filtre kaydeder.  
**NOTINGEN:** Bugün panellerini göster/gizle/sırala; ileride “Köksan bu ay hakediş” kaydı.

### 6. Status bar + mesaj sınıfı → flash + denetim
SAP: Success / Warning / Error altta net.  
**NOTINGEN:** Kaydet/onay/MCP sonucu tek satır; AI işlemlerinde audit (kim, ne, TTL).

### 7. F4 value help → müşteri/proje/kategori önerisi
SAP: Alanda yardımcısı.  
**NOTINGEN:** Hızlı satır ve ＋ doğal dilde müşteri çipleri; belirsiz alanı uydurma (masraf kuralı ile aynı).

### 8. Sistem kartı / bağlantı nesnesi
SAP GUI’nin “sisteme bağlan” dünyası.  
**NOTINGEN Kasa:** SID, client, VPN, URL — tıkla deep link / kopyala; şifreyi AI’ya verme (vault_request).

### 9. Transaction = iş birimi
SAP: Her T-code tek iş.  
**NOTINGEN:** Her Alan + her kayıt türü (aktivite, masraf, not) net iş; dashboard çöplüğü yok.

---

## Öncelik (ürün sırasına bağla)

| # | Esin | Ne zaman |
| --- | --- | --- |
| P1 | Ctrl+K komut alanı (+ CLI eşleniği) | Faz 2 / Tauri T2 ile |
| P1b | **Ctrl+Y** seç → not/link/＋ (Tauri + web + `notingen yank`) | Tauri T2 ile aynı paket |
| P2 | Alanlar = Easy Access + Favoriler | X12 |
| P3 | Rapor: seç → çalıştır → export | X18 hakediş |
| P4 | Kayıtlı Bugün/rapor varyantı | X10 |
| P5 | `/o` ikinci pencere | Tauri T2+ |
| P6 | Sistem favorileri (SAP/VPN) | X6 + Kasa |

---

## Bilinçli sınır

NOTINGEN bir SAP GUI değildir. Amaç: **danışmanın kas hafızasını** (komut, favori, paralel iş, sıkı liste) modern, mobil-öncelikli SSOT’a taşımak — görsel klon değil.
