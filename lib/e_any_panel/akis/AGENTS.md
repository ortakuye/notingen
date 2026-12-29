# Domain — Akış (Feed + Universal Pin)

## Purpose
Optional note-themed feed. Personal RSS and pins stay private. Ortak Akış only shows cards the owner published.

## Ownership
- `lib/e_any_panel/akis.ex`, `lib/e_any_panel/akis/**`
- Capability id: `akis` (default off)
- UI: `AkisLive` `/admin/notingen/akis`; share handler `/admin/notingen/akis/paylas`

## Local Contracts
- Notes home stays clean while the module is off
- When `akis` is on, `#active-nav-akis` appears in the main menu for 1-tap open
- Regular notes remain private until **Ortak Akışta Yayınla**
- Password blocks never publish and never enter a card body
- HTTP out uses `Req` through `HttpClient` / `LinkPreview`; private IPs are blocked
- Votes are idempotent per user
- Friend send reuses existing direct messaging

## Work Guidance
- Keep cards looking like notes (`ntg-pin-card`), not a social clone
- Fetch failures fall back to host title; do not crash the feed
- Do not dump Akış onto default chrome while the module is off

## Verification
- `mix test test/e_any_panel/akis_test.exs test/e_any_panel/akis_rss_test.exs test/e_any_panel_web/akis_live_test.exs`

## Child DOX Index
- (none)
