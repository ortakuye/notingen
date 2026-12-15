# ADR 005 — Tarih yönetimi ve evrensel takvim

## Status
Accepted — 2026-12-16

## Context
NOTINGEN notları (MdNotes + hub) belge, vade, gerçekleşme ve kayıt tarihlerini ayırt etmeli. Aynı not farklı tarih türleriyle takvimde birden fazla görünebilir; mükerrer kayıt yok. Harici Google/Outlook/CalDAV/ICS sonraki veya kademeli; gizlilik varsayılanı tam içerik göndermez.

## Decision
1. `md_notes` üzerinde: `created_at` (sistem), `document_date`, `due_at`, `completed_at`, `reminder_at`, `timezone`, `all_day`, `recurrence`, `workflow_status`, `priority`, müşteri/proje.
2. **Giriş UX:** Yeni notta yalnızca `document_date` otomatik dolar (bugün, İstanbul). `due_at` / `completed_at` boş kalır; kullanıcı isterse ayırır. Sistem tarih uydurmaz.
3. Gecikme hesaplanan alandır; `workflow_status` değiştirmez.
3. Takvim ekranı `/admin/notingen/takvim`: gün/hafta/ay/ajanda; tarih türü filtreleri.
4. Harici sağlayıcılar `calendar_accounts` + `calendar_event_links` (note_uid × date_kind × provider event id).
5. ICS/CSV içe-dışa aktarım ilk sürümde dosya tabanlı; OAuth Google/Graph mimari stub + `sync_mode`.
6. YAML frontmatter yalnızca NOTINGEN yönetimli dosyalarda veya kullanıcı izniyle; harici `.md`e zorla yazılmaz.
7. ADR-004 ile uyum: sunucu hedefi yoksa gövde yok; takvim metadata sunucuda tutulabilir (tarihler gizli içerik değildir) — kullanıcı isterse yalnızca yerel.

## Consequences
- Bugün ekranı takvim özetini tüketebilir (sonraki cilalama).
- Drive/OneDrive gibi Google/Outlook OAuth canlı bağlama sahip onayı + secret ister.
