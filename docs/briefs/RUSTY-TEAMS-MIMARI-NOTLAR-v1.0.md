# Rusty Teams mimari notlar v1.0

Kaynak: https://github.com/danieldaeschle/rusty-teams (MIT, Rust native Teams istemcisi)  
Tarih: 2026-12-16  
Durum: Gozlem notu. Kod/crate import yok. Resmi Microsoft urunu degil.

## Ne ise yarar (bizim icin)

Kisisel laptopta alternatif Teams istemcisi + yerel MCP (varsayilan kapali).  
Resmi Teams toplantisina katilabilir (Join / link / meeting ID); ayni tenant oturumu.

## Alinacak mimari fikirler (NOTINGEN / Phoenix)

1. **Cache-first UI**: Once yerel his, sonra sync. Bizde LiveView sunucu merkezli; PWA offline ve Bugun ilk viewport icin ayni his.
2. **Event = invalidation**: Realtime sadece "degisti" der; icerik yeniden cekilir. PubSub/Oban + refetch.
3. **MCP yazma = insan kapisi**: Agent asla dogrudan gondermez; oneri karti, sen onaylarsin. Mevcut `vault_request` + Onaylar ayni cizgi; not/kart yazimina genisletilebilir.
4. **Dar kapsam**: Chat/kanal All|Selected|None. Bizde API token scope + Bagla "ne acik".
5. **Token disiplini**: Bellekte, log/MCP yanitinda secret yok. Mevcut scrub kurallariyla uyumlu.
6. **Ctrl+K / draft survive**: Quick switcher var; draft/autosave guclendirilebilir.

## Alinmayacak

- GPUI, CDP, gizli Teams web token koprusu
- libwebrtc / native cagri stack
- Unofficial Teams API senkronunu panele gommek
- Mesajlasma/sosyal urununu Rust'a tasimak (brifte dondurulmus)

## Urun ilkesi (tek cumle)

AI okuyabilir; yazma ve secret kullanimi insan Onaylar kapisindan gecer. Teams istemcisi ayri uygulama kalir, NOTINGEN cekirdegine karismaz.
