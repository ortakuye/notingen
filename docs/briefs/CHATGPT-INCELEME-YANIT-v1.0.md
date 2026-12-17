# ChatGPT incelemeye yanit v1.0

Tarih: 2026-12-16  
Kaynak: ChatGPT'nin sunucu derlemesi uzerinden urun incelemesi (kullanici iletisi).  
Durum: Degerlendirme + Now duzeltmeleri. Buyuk urun rewrite onayi bekler.

## Genel karar

Vizyon dogru: Bugun + musteri alani + MCP + onayli AI.  
Ajan Brifi ile uyum: mesajlasma/sosyal/eslesme dondurulur; once kritik bug + MCP; OneNote-parity / offline / hakedis genisletmesi ayri onay.

## Bulgular (dogrulama)

| # | Bildirim | Kod | Now |
| --- | --- | --- | --- |
| 1 | Iki Bugun | CONFIRMED (`/isler` + `?view=due` etiketi) | due etiketi yeniden adlandir |
| 2 | Cift hatirlatici | CONFIRMED (`reminder_create` + `add_todo` dual-write) | reminder_create sadeleştir |
| 3 | TRM | CONFIRMED (`tr` transport alias) | TRM modul + transport regex |
| 4 | tasks scope | CONFIRMED (`write` task acmiyor) | `write` → task_* |
| 5 | card_search sadece not | PARTIAL (kart modeli note; VPN ayri) | note+link ara; VPN kart modeli sonra |
| 6 | Web Push | CONFIRMED (bilerek) | Later / onay |
| 7 | UTC vs LocalTime | CONFIRMED | due filtresi LocalTime |
| 8 | task_complete toggle | CONFIRMED | complete = checked true |
| 9 | Arama bellege | CONFIRMED | Later (SQL ilike) |
| 10 | Offline sinirli | CONFIRMED (PWA sozlesmesi) | Later / onay |

## Onay bekleyen buyuk isler

Musteri calisma alani, hakedis/tahsilat, OneNote agaci, Web Push, offline vault, Bugun birlesik dashboard UI, sesli kayit.  
Bunlar brifteki Now disinda; sahip onayi ile siralanir.

## Ilk etap (bu dalga) — uygulandi

- TRM modul + `tr` transport ayirimi (TRM artik transport degil)
- `2 saat 30 dakika` dakika toplami
- `reminder_create` tek dual-write yolu (cift hatirlatici yok)
- `write` kapsaminda `task_create` / `task_complete`
- `task_complete` idempotent (`complete_block`)
- Due etiketi: `Vadesi bugun` (Isler = Bugun)
- Due penceresi Istanbul gunu
- `card_search` note + link

Canlida dogrula. Buyuk vizyon maddeleri onay bekler.
