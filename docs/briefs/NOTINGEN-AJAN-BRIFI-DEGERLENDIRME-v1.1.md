# NOTINGEN Ajan Brifi Degerlendirme v1.1

Tarih: 2026-12-15  
Kapsam: Editör / CRDT senkron gorusu + brif v1.1  
Onceki: `NOTINGEN-AJAN-BRIFI-DEGERLENDIRME-v1.0.md` (silinmez)  
Durum: Kritik degerlendirme. Her maddeyi kabul etmek zorunlu degil.

## Ozet karar

Gorusun ana tezi dogru: editör JS, Elixir/Rust yalnizca CRDT senkron katmaninda. Ticari olarak en temiz zincir TipTap + Yjs + **y_ex** + Phoenix Channels. **Simdi Yjs / y_ex eklenmez**; TipTap JSON kayit yeterli. BlockNote ve Hocuspocus reddedilir.

## Madde maddee

| Oneri | Karar | Not |
| --- | --- | --- |
| Editör JS, senkron ayri katman | Kabul | Brif v1.0 zaten TipTap phx-hook demisti; v1.1 bunu netlestirdi |
| TipTap MIT + JSON once | Kabul | Repoda TipTap zaten var (`assets/js/hooks/note_editor.js`) |
| Ileride Yjs + y_ex + Channels | Kabul (sonra) | Tek kullanici Now; coklu cihaz / ortak not ihtiyaci dogunca |
| yrs MIT | Kabul (dogrulandi) | y-crdt LICENSE MIT |
| y_ex MIT, paket adi y_ex | Kabul (dogrulandi) | Hex ~0.14.x (2026-12); gorusdeki 0.10.5 eski |
| "y_ex'te WebSocket yok" | Kismen eskimis | Guncel feature tabloda y-phoenix-channel isaretli; yine de Channels ile kendi senkronumuz tercih |
| BlockNote | Red | React + LiveView cakismasi; XL/GPL riski |
| Hocuspocus | Red | Node ikinci runtime; y_ex varken gereksiz |
| TipTap Cloud / ucretli Notion sablon | Red | Acik kaynak cekirdek yeterli |
| Veri modeli CRDT'ye engel olmasin | Kabul | content jsonb / ileride blob; buyuk rewrite sart degil |
| Prototip kabul olcutleri (XML, WebView, lisans) | Kabul | Brif v1.1'e yazildi; Yesil olmadan y_ex uretimde yok |

## Bu gorus Now'u degistirmez

SAP Bugun / ticket / dakika onceligi ve mesaj dondurma ayakta. Editör cilasi Next; CRDT Later + sahip onayi.

## Ajan uyarilari (kisa)

- Bagimlilik adi: `y_ex`, asla `yex`.
- Surum: Hex'ten guncel kararli; eski blog / 0.10 orneklerini kopyalama.
- Docker / NIF: `y_ex` Rustler precompiled kullanir; image'da native build gerekip gerekmedigini prototipte kanitla (Alpine vs glibc).
- Ortak duzenleme kodu yazmadan once brif v1.1 kabul olcutlerini isle.
