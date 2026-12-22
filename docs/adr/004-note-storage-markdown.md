# ADR 004 — Markdown çoklu depolama ve DOX

## Status
Accepted — 2026-12-16

## Context
NOTINGEN notları bugün `hub_entries` (şifreli DB) + isteğe bağlı `file_documents` ayna dosyaları üzerinden yaşar. TipTap Yazı/Kaynak mevcut. Kullanıcı bilgisayar/telefon/sunucu/GitHub hedeflerini seçmek, harici `.md` dosyasını doğrudan düzenlemek ve DOX (`AGENTS.md`) hiyerarşisi istiyor. Drive/OneDrive sonraki sürüm.

## Decision
1. Yeni bağlam: `EAnyPanel.MdNotes` — kalıcı `note_uid`, revision, storage_targets, sync durumu.
2. İçerik sunucu hedefinde yoksa DB gövdesi `NULL` kalır (yalnız metadata/envelope).
3. Depolama sağlayıcı arayüzü: `desktop`, `mobile`, `server`, `github` (+ `gdrive`/`onedrive` stub).
4. GitHub: Contents API; kullanıcı PAT’i Cloak ile şifreli; repo/yol not başına veya varsayılan.
5. Masaüstü yerel dosya: File System Access API (tarayıcı); Android: paylaşımlı aç + Capacitor FS (kademeli).
6. Mevcut hub notları bozulmaz; yeni dosya yöneticisi `/admin/notingen/dosyalar` üzerinden MdNotes.
7. Harici `.md` dosyalarına kullanıcı izni olmadan NOTINGEN frontmatter yazılmaz.

## Consequences
- Autosave sunucu hedefi yoksa gövde yazmaz.
- Cihazlar arası köprü: sunucu ve/veya GitHub; doğrudan P2P Later.
- Drive/OneDrive yalnızca adapter stub.
- Hub notları için isteğe bağlı MD kopyası 2026-12-22: kullanıcı açınca sunucu dosyası + laptop klasörü; DOX `AGENTS.md` ağacı; varsayılan kapalı.
