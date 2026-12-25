# Akış ve evrensel pin

Optional note-themed feed. Default off under Ben → Modüller → Akış.

## Why a module
Notes home stays a clean note list. Akış appears in Ben / desktop Me only after the owner turns it on.

## Benim Akışım
- RSS / Atom subscriptions with timeout, cache and a visible error on the source row
- Link Pinle for any public http(s) URL
- PWA share still lands on Notlar; when Akış is on the same URL is also pinned
- Dedicated share handler: `/admin/notingen/akis/paylas`

Metadata uses oEmbed when the host is known, then OpenGraph. If a site blocks scraping, the card keeps the host name.

## Ortak Akış
Private by default. A card or note appears only after **Ortak Akışta Yayınla**. Password blocks never publish.

Filters: category (`Fikir`, `Uygulama`, `Oyun`, `Video`, `Senaryo`, `Not`) and `#hashtag`. Sort: Yeni / En Çok Oy Alan.

## Card actions
Every personal and shared card has four taps: Oyla, Üzerine not al, Kendime pinle, Arkadaşıma gönder.

Kendime pinle writes a private hub note with source URL and tags. Arkadaşıma gönder uses the existing direct message path.

## Privacy
Regular notes stay private. Votes are per user and idempotent. Secrets never enter Akış cards, messages, or logs.
