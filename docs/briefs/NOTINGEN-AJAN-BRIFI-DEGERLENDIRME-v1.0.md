# NOTINGEN Ajan Brifi Degerlendirme v1.0

Tarih: 2026-12-15  
Kapsam: Ajan Brifi v1.0 + sahip metni `AND-NOTINGEN-MATTERS-v1.0` + diger ajan calismalari  
Durum: Kritik degerlendirme. Her maddeyi kabul etmek zorunlu degil.

## Ozet karar

Sahibin gercek gunluk acisi SAP danismanligi: hizli ticket ac/takip et, gunluk hangi musteri icin kac dakika. Brifin cekirdek cumlesi bunu destekler. Buyuk `items` birlestirmesi, istemci E2E kasa, Oban, Autofill, FCM su an onay bekler. Mesajlasma / sosyal / eslesme ozellik gelistirmesi dondurulur; mevcut kod kalir.

## Manifesto ile hizalama

`AND-NOTINGEN-MATTERS-v1.0` sunlari netlestirir:

1. Icerik birlesik dusunulur (not / sifre / mesaj / paylasim = ayni madde, farkli muhatap ve yetki).
2. AI'ya duz sifre yok; onay kapisi urunun hikayesinin parcasi.
3. Bookmark pasif kalmamali (fiyat takibi bu yuzden dogdu).
4. Sahip, "Cin telefonu / Nokia cakmasi" metaforuyla kapsam sismasini kendisi teslim ediyor ve sadelestirme soyluyor.

Bu yuzden uzun vadeli ortak model fikri dogru; hemen her seyi yeni tabloya tasimak yanlis. Once gunluk SAP is akisini mobilde 60 saniyenin altina indir, sonra ortak modele kucuk adimlarla yaklas.

## Brif maddeleri (kabul / ertele / reddet)

| Madde | Karar | Gerekce |
| --- | --- | --- |
| Cekirdek: sifre, not, bookmark, musteri ekseni | Kabul | Manifesto + brif + mevcut urun |
| Aktivite / ticket / gunluk dakika | Kabul (Now) | Sahibin acik talebi; `hub_entries` kind=activity zaten var |
| Mesajlasma / sosyal / match yeni ozellik | Kabul (dondur) | Brif + "sadelesecek"; mevcut kod bozulmaz |
| Ortak `items` tablosu buyuk migration | Ertele | Geri donusu zor; Once hub_entries genisletmesi yeterli |
| Ayri `customers` tablosu | Ertele (hafif) | Ilk surumde `category` + bilinen musteri listesi; DB musteri tablosu sonra |
| TipTap / Notion editor | Kabul (sonra) | Notlar zaten bu yonde; aktivite Now'dan once degil |
| Istemci E2E kasa (Argon2 WASM) | Ertele + sahip onayi | Mevcut Cloak + Vaultwarden; buyuk tehdit modeli degisikligi |
| Oban | Ertele + sahip onayi | GenServer hatirlatici/fiyat var; yeni altyapi ucretli/operasyonel |
| Sistem / VPN kayitlari | Sonra | Aktivite UI'dan sonra; VPN acma yok kurali kabul |
| AI onay kapisi sertlestirme / FCM | Sonra | Mevcut vault_request korunur; push ayri is |
| Android Autofill / paylasim hedefi | Sonra | Capacitor yol haritasinda; Now degil |
| Universal Card acik spesifikasyon | Kabul (belge) | Koddan once surumlu spec; protokolu ozel kilma |
| Deneme sihirbazi her surum | Kabul | Zaten kural |
| Em dash yasagi / surumlu belgeler | Kabul | Bu klasorde uygulanir |

## Diger ajan gorusleri

Diger ajan (`bc-4d64e561`, toolkit donemi) not / yer imi / hatirlatici / alisveris / fiyat / API'yi genisletti. Bu, manifesto'daki "her bir halt kapsama girdi" asamasina uyuyor. O ajanin degerli mirasi:

- Additive migration disiplini
- Owner-scoped hub
- API token modeli
- Fiyat takibi (pasif bookmark eleştirisine cevap)

Kabul etmediklerimiz / sinirladiklarimiz:

- Toolkit'i sinirsiz buyutmeye devam etmek (alisveris/fiyat Now degil; Daha menusunde kalsin)
- Mesajlasma WhatsApp-seviyesi ozellik yigini (PR #27 sonrasi dondurma)
- Sosyal akis / eslesmeyi ana sekmeye koymak (SAP danismani ilk ekranda Bugun ister)
- Brifteki `items` semasini "ilk is" diye hemen yazmak (veri tasima riski)

Sonuc: diger ajanin altyapi ve toolkit katkilari korunur; urun yonu manifesto + brif cekirdegine cekilir.

## Now (bu PR ve hemen sonrasi)

1. Brif + manifesto + bu degerlendirme surumlu dosya olarak kalsin.
2. `hub_entries` uzerine ticket/transport/modul/faturalanabilir alanlari (geri alinabilir, additive).
3. `/admin/notingen/isler` Bugun ekrani: hizli ticket, bugunun musteri-dakika ozeti, acik isler.
4. Mobil sekme: Bugun one alinir; Akis/Eslesme Daha'da kalir; mesaj ozellik dondurma ROADMAP'te yazilir.
5. Buyuk `items` migration, E2E kasa, Oban, Autofill icin ayri sahip onayi.

## Acik sorular (sahibe - kod yazmadan once degil, sonraki dalga)

- Musteri kaydi ayri tablo mu, yoksa category metni yeter mi? (onerı: once metin)
- Zamanlayici (baslat/durdur) bu hafta mi, yoksa dakika elle giris yeter mi? (onerı: elle + hizli satir)
- OneNote bridge yazma/conflict politikasi ayni mi kalsin? (onerı: evet, dokunma)
