# NOTINGEN Ajan Brifi v1.0

Tarih: 2026-12-15  
Hedef okuyucu: NOTINGEN kod tabanında çalışan yapay zeka kodlama ajani  
Durum: Oneri ve yon belgesi. Ucretli servis veya geri donusu zor veri tasimasi gerektiren her adim sahibinin onayina baglidir.

## 1. Urun tanimi (bu cumleyi her kararda olcu al)

NOTINGEN, bir SAP danismaninin sifrelerini, notlarini, baglantilarini, musteri/sistem/VPN bilgilerini ve musteriler icin yaptigi aktiviteleri tek yerde yonettigi, mobil oncelikli kisisel calisma alanidir. Yapay zeka istege bagli eklentidir ve hassas adimlarda insan onay kapisindan gecer.

Cekirdek (mutlaka): sifre, not, bookmark, ve bunlarin musteri ekseninde toplanmasi.  
Ikincil: AI onay kapisi (MCP, vault_request, onay kartlari).  
Dondurulan: mesajlasmaya yeni ozellik eklemek, sosyal paylasim, eslesme (matchmaking). Mevcut kod bozulmadan kalir, gelistirme durur.

## 2. Degismez kurallar

- Sirlar duz metin olarak AI'ya, loglara, koda, hata mesajlarina girmez. Imza anahtarlari depoya girmez.
- Notlar, sifreler, musteri verisi kullanici acikca paylasmadikca yayinlanmaz. Sifreler asla paylasilamaz.
- Musteri verisi AI'ya varsayilan olarak kapalidir. Musteri bazinda acik izin gerekir.
- Her canliya cikistan once veritabani yedegi ve geri donus imaji alinir.
- Her surumde "Deneme sihirbazi" (Oldu / Olmadi adimlari) guncellenir.
- Mobilde yatay tasma olmaz. Hedef 2026 kalitesinde tuketici uygulamasi, yonetim paneli gorunumu degil.
- Belge ve dokuman uretirken em dash kullanma; duz tire kullan veya cumleyi yeniden kur.
- Dokuman revizyonlari surum numarali ayri dosyalarla yonetilir (v1.1, v1.2). Eski dosya silinmez, uzerine yazilmaz.

## 3. Teknik yon (Elixir)

Yigin degismiyor: Elixir, Phoenix LiveView, PostgreSQL, Docker, Capacitor (Android, paket id `online.eany.notingen`).

- Arayuz LiveView ile. Zengin istemci ihtiyaclari (editor, kriptografi) `phx-hook` icinde izole JS modulleri olarak yazilir. Ayri SPA kurma.
- JS paketleme Phoenix'in esbuild hatti uzerinden. Bagimliliklar acik kaynak ve ucretsiz olmali (Tiptap cekirdegi MIT, Tiptap Cloud kullanilmaz).
- Zamanlayici, hatirlatma, fiyat takibi gibi arka plan isleri icin Oban onerilir (sahip onayina sun).
- Gercek zamanli akis icin Phoenix PubSub kalir.

## 4. Ortak oge modeli (ilk is)

Sifre, not, bookmark, sistem, aktivite ayri moduller degil, ayni `items` tablosunun turleri olsun. Ortak arama, etiket, klasor, arsiv, AI izni ve denetim kaydi tek yerden calissin.

Taslak sema (isimler oneridir, mevcut semaya uyarla, migration'i geri alinabilir yaz):

- `customers(id, name, tax_no, notes_rich, contract_info, archived_at, inserted_at, updated_at)`
- `items(id, owner_id, customer_id NULL, kind, title, tags, folder_id, favorite, archived_at, content jsonb, content_text, ciphertext, nonce, key_ver, rev, timestamps)`  
  kind: `note | bookmark | secret | system | connection | activity`
- `item_links(from_item_id, to_item_id, relation)`
- `activities` (veya `items.kind = activity`) - customer_id, system_id, occurred_on, minutes, ticket_no, transport_no, module, summary, result, next_step, billable
- `audit_log(id, actor, action, item_id, scope, at, meta)`

Kurallar:

- `rev` ile iyimser kilit. Cakismada kullaniciya gosterilir; eski surum kaybolmaz.
- Tam metin arama: PostgreSQL `tsvector` + Turkce sozluk. Sifreli turlerde arama istemci tarafinda.

## 5. Notion benzeri not editoru

Karar: Tiptap (ProseMirror) + LiveView. Mevcut editor bu yone tasinir.

- Tiptap `phx-hook` olarak baglanir. Belge ProseMirror JSON olarak `items.content` alanina yazilir. Kaydetme debounce ile `pushEvent`; sunucu `content_text` turetir.
- Baslangic: StarterKit, TaskList/TaskItem, Link, Placeholder, Underline, Highlight.
- `/` komut menusu: `@tiptap/suggestion`. Mobilde klavye ustunde blok arac cubugu.
- Surukle-birak blok siralama (mobilde uzun basma).
- Sonraki: tablo, gorsel, `[[not adi]]` backlinks, sablonlar.
- Baglanti karti: URL yapistirinca baslik, favicon, onizleme (mevcut davranis korunur).
- Cevrimdisi: yerel taslak kuyrugu, baglanti gelince `rev` kontroluyle gonder.
- Gercek zamanli ortak duzenleme simdi yok. Ileride Yjs (`y_ex`) dusunulebilir; veri modeli engel olmamali.
- Tiptap Cloud kullanilmaz.

## 6. Sifre kasasi (uctan uca sifreleme)

- Sifreleme istemcide (WebCrypto veya Capacitor eklentisi). Sunucu yalnizca ciphertext/nonce/key_ver gorur.
- Anahtar turetimi: Argon2id (WASM). Veri: AES-256-GCM.
- Anahtar hiyerarsisi: ana anahtar -> musteri kasa anahtari -> oge.
- Biyometrik kilit, otomatik kilit, panoya kopyada temizleme.
- Parola uretici, zayif/tekrar uyari, TOTP.
- Ice/disa aktarma; disa aktarma sifreli arsiv de sunar.
- Kurtarma anahtari bir kez gosterilir. Anahtar kaybi = veri kaybi (arayuzde acik soylenmeli).
- Tehdit modeli belge olarak yazilir ve surumlenir.

## 7. Musteri, sistem, VPN, aktivite

Hiyerarsi: Musteri > Sistemler (DEV/QAS/PRD) > Baglantilar (VPN, RDP, jump, SAProuter) > Kimlik bilgileri > Notlar/bookmark > Aktiviteler.

- Musteri ekrani tek bakista: sistemler, VPN, son aktiviteler, acik isler.
- VPN: NOTINGEN VPN acmaz; kimlik bilgisi sifreli saklanir, derin baglanti ile istemci baslatilir.
- Aktivite: baslat/durdur zamanlayici, hizli giris ("2 saat, Musteri X, QAS, talep 4512"), ticket/transport no, faturalanabilir.
- Ciktilar: musteri bazli aylik faaliyet raporu, saat ozeti, transport gecmisi, "bu musteride en son ne yaptim".
- Musteri verisini AI'ya acma musteri bazli izin + maskeleme ile.

## 8. AI onay kapisi

- Mevcut MCP, scoped token, vault_request, onay kartlari korunur.
- Her AI icin ayri token, ayri kapsam, tek tusla iptal, "son 24 saatte ne yapti".
- Onay karti: kisa omurlu, tek kullanimlik, imzali istek kimligi, replay korumasi.
- Sifre AI'ya gitmez.
- FCM push bu katmanin on kosuludur (onay telefonda aninda).
- Universal Card semasi surumlu, acik spesifikasyon; protokolu NOTINGEN'e ozel yapma.

## 9. Mobil (Capacitor)

- Android paylasim hedefi: "NOTINGEN'e kaydet".
- Android Autofill (Kotlin eklentisi).
- Tarayici eklentisi ikinci asama.
- APK CI imzalama yol haritasinda; imza anahtari depoda degil.
- Ilk acilis: once "Bekleyen onaylar" ve "Bugun", notlar ikinci sekme.

## 10. Calisma sirasi

1. Ortak items modeli, musteri ekseni, arama (mevcut not/baglanti bozulmadan).
2. Not editorunu Tiptap'a tasi (`/`, yapilacak, baglanti karti, surum gecmisi).
3. Sifre kasasi: E2E, TOTP, ice aktarma, tehdit modeli.
4. Sistem ve baglanti kayitlari, VPN alanlari.
5. Aktivite kaydi, zamanlayici, aylik rapor.
6. Android paylasim hedefi, Autofill, panoya temizleme.
7. FCM push, AI baglama ekrani, AI basina izin, onay karti sertlestirme.
8. Mesajlasma medyasi yalnizca bu noktadan sonra ve yalnizca onay/AI akisini destekleyecek kadar.

## 11. Kabul olcutleri (ornek)

- Telefondan yeni musteri + sistem + VPN + bir aktivite 60 saniye altinda.
- Sifre ogasi sunucu DB'de okunabilir bicimde bulunmaz (ciphertext testi).
- AI, izni olmayan musterinin hicbir ogesini goremez; denetim kaydinda istek gorunur.
- Editorde `/`, yapilacak, surukle siralama, cevrimdisi duzenleme mobilde calisir.
- Hicbir ekranda yatay tasma yok.

## 12. Ajan icin calisma duzeni

- Her adimda kucuk, geri alinabilir degisiklik; canliya almadan once yedek + geri donus imaji.
- Ucretli servis, yeni altyapi, geri donusu zor veri tasimasi varsa dur ve sahibe sor.
- Belirsiz kararda varsayim yapma; secenekleri ve onerini kisa yaz, sahibe sor.
- Bu belgeyi degistirirsen yeni surum dosyasi ac (v1.1); v1.0'i silme.
