# Blok içerik modeli

Notion benzeri tek model: her şey sayfa (`hub_entries` not) + yeniden kullanılabilir bloklar.

Universal Workspace dilinde sayfa = **Card**; blok türleri = **Capability** örnekleri.
Facade: `EAnyPanel.Cards` + `EAnyPanel.Cards.Capability`. Sağlayıcılar: `EAnyPanel.Providers`.
MCP: `POST /mcp` (bkz. `docs/UNIVERSAL_WORKSPACE.md`).

## Blok türleri (registry)
`paragraph`, `heading`, `todo` (anımsatıcı/due), `checklist_item` (alışveriş), `link`, `price_watch`, `password` (asla paylaşılamaz), `image`, `file`, `divider`.

Yeni modül: `EAnyPanel.Content.BlockType` behaviour + `Registry` listesine ekle.

## Görünümler
`/admin/notingen?view=todos|shopping|links|prices|due|all`

## Şablonlar
Dahili: Alışveriş listesi, Yapılacaklar, Günlük, Toplantı notu. Kullanıcı sayfayı şablon kaydedebilir.

## Migrasyon
`EAnyPanel.Content.Migrate.run_for_user/1` eski reminders/shopping/bookmarks/prices satırlarını kopyalar (`legacy_table`/`legacy_id`). Kaynak tablolar rollback için durur.

## API
Mevcut `/api/reminders|shopping_items|prices|links` uçları legacy tabloya yazar ve blok görünümüne de yansıtır.
