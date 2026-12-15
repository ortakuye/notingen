# NOTINGEN Ajan Brifi v1.1

Tarih: 2026-12-15  
Onceki: `NOTINGEN-AJAN-BRIFI-v1.0.md` (silinmez; bu dosya delta + netlestirme)  
Durum: Oneri. Ucretli servis veya geri donusu zor tasima sahibi onayina bagli.

## Bu surumde ne degisti

1. Editör / senkron ayrimi netlestirildi (asagida).
2. Gercek zamanli ortak duzenleme Now disinda tutuldu; once TipTap JSON kayit.
3. Ilerideki CRDT zinciri ve kabul olcutleri eklendi.
4. v1.0 cekirdek urun tanimi, dondurma kurallari ve SAP Bugun onceligi aynen gecerli.

## Editör vs senkron (netlestirme)

Editörün kendisi (TipTap, BlockNote) JavaScript'tir. Elixir / Rust uyumu editörde aranmaz; altindaki senkronizasyon ve depolama (Yjs / CRDT) katmaninda aranir.

Hedef zincir (ileride, ortak duzenleme veya coklu cihaz cakisma cozumu dogunca):

`TipTap (MIT) + Yjs + y_ex (yrs / Rust NIF) + Phoenix Channels`

- Rust: `yrs` (y-crdt). Yjs ikili protokol uyumlulugu hedeflenir. LICENSE: MIT (y-crdt deposu dogrulandi, 2026-12-15).
- Elixir: Hex paketi adi **`y_ex`** (alt tire). Eski / benzer adli `yex` paketiyle karistirma; o uretime hazir degil isareti tasir. `y_ex` LICENSE: MIT (satoren/y_ex dogrulandi). Hex guncel surum bu yazida ~0.14.x; ajan bagimliliginda o anki kararli surumu kontrol et, eski ornek koddan kopyalama.
- TipTap acik kaynak cekirdek: MIT. TipTap Cloud / resmi Notion-like sablon uretim plani kullanilmaz.
- BlockNote: React ister; LiveView + phx-hook yoluna uymaz. XL / GPL paketlerinden uzak dur. Secilmez.
- Hocuspocus: MIT ama Node.js ikinci runtime. `y_ex` + Channels varken gerek yok. Secilmez.

## Sira (zorunlu)

1. **Simdi:** TipTap `phx-hook` ile; belge ProseMirror / TipTap JSON olarak saklanir; debounce `pushEvent`; sunucu `content_text` turetir. Tek kullanici. Gercek zamanli ortak duzenleme yok.
2. **Sonra (ihtiyac dogunca):** Yjs istemci baglantisi + `y_ex` sunucu + Phoenix Channels. Veri modeli buna engel olmamali (`content` jsonb / ileride CRDT blob yan yana veya gecis yolu).
3. Offline taslak kuyrugu once `rev` / son-yazar + kullaniciya cakisma gosterme ile cozulebilir; tam CRDT zorunlu degil.

## Prototip kabul olcutleri (Yjs dalgasi baslamadan once dogrula)

Asagidakiler Yesil olmadan `y_ex` / Yjs uretime alinmaz:

1. **Paket kimligi:** Bagimlilik `{:y_ex, ...}` olur; `yex` degil. LICENSE dosyalari (y_ex, yrs, kullanilan TipTap paketleri) depoda veya `docs/briefs/` altinda referanslanir.
2. **XML tipleri:** TipTap Collaboration / Yjs baglantisinin ihtiyac duydugu XmlFragment / XmlElement / XmlText davranisi `y_ex` ile smoke testte gosterilir (kucuk Phoenix Channel prototipi yeter).
3. **Ag:** Senkron Phoenix Channels uzerinden; ayri Hocuspocus / Node sureci yok.
4. **Android WebView:** Ayni prototip Capacitor WebView'de bellek ve gecikme olcumu (buyuk not + hizli yazma); kabul esigi sahip ile netlestirilir, regresyon yok.
5. **Geri donus:** CRDT eklemesi additive; mevcut TipTap JSON notlari okunabilir kalir veya tek yonlu migrasyon scripti + yedek zorunlu.

## Now ile iliski

v1.0 / degerlendirme v1.0 Now'u degismez: SAP Bugun (ticket + dakika), mesaj/sosyal/match dondurma, buyuk `items` rewrite yok. Bu v1.1 yalnizca not editörü / ilerideki ortak duzenleme yolunu netlestirir.
