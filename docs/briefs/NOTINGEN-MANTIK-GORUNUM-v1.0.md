# NOTINGEN Mantık ve Görünüm v1.0

Tarih: 2026-12-15  
Durum: Urun IA + gorunum sozlesmesi. Brif v1.1 ve manifesto ile uyumlu.

## Tek cumle

NOTINGEN, SAP danismaninin gununu musteri ekseninde yuruttugu kisisel mobil calisma alanidir: Bugun isler, notlar, sifreler, onaylar.

Urun north star (v1.0 uzerine yazilmaz; IA evrimi vizyon + ROADMAP): `docs/briefs/NOTINGEN-VIZYON-SSOT-AI-v1.0.md` — hedef bes nokta Bugun · Alanlar · ＋ · Kasa · Ben. Bu dosya cekirdek 4’u dondurur; gecis asamalidir.

## Bilgi mimarisi (cekirdek 4 — canli)

| Sekme | Is | Ilk bakista |
| --- | --- | --- |
| Bugun | Ticket + dakika | Saat ozeti, hizli satir, acik isler |
| Notlar | Yaz / oku | Arama + not izgarasi (+ FAB) |
| Sifreler | Kasa | Liste + ekle (paylasim yok) |
| Onaylar | AI / vault onayi | Bekleyen kartlar |

Mesajlar, Akis, Eslesme, Alisveris, Fiyat, Bağla: **Daha** menusunde. Yeni ozellik dondurulmus alanlarda eklenmez.

## Hiyerarsi

Musteri (category) > ticket / aktivite > not / bookmark / sifre baglantisi.

Gunluk soru: "Bugun kime ne kadar vakit ayirdim?"  
Is sorusu: "Bu talep / transport nerede?"

## Gorunum kurallari

1. Ilk viewport tek is: dashboard degil.
2. Marka: NOTINGEN ustte; baslik markayi ezmesin.
3. Kart yoksa kart kullanma; etkilesim icin gerekirse.
4. Yatay tasma yok.
5. Mor / glow / "AI panel" estetiğinden uzak; koyu kabuk + sakin teal vurgu.
6. Tipografi: NOTINGEN icin ayirt edici yuz (display + metin); varsayilan Inter/Roboto yigini yok.
7. Promolar (APK, sihirbaz) notlarin onune gecmesin; tek satirlik / sessiz.

## Editör

Yazi (TipTap) + Kaynak (Markdown). Blog/post ayni motor; muhatap degisir.

## Bilerek disarida

Buyuk items rewrite, Yjs, Oban, Autofill, mesaj medyasi - brifteki sıra + sahip onayi.
