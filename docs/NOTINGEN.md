# NOTINGEN

- URL: https://notingen.com/admin/notingen
- Motto: “Nothing matters? NOTINGEN matters.”
- Slogan bank (Metallica / Nottingham wordplay + UI rule: always icon + plain gloss): `docs/NOTINGEN-SLOGAN-BANK.md`, component `EAnyPanelWeb.SloganChip`.
- Product line: “Senin bilgin. Senin ekibin. Senin yapay zekâların. Senin kontrolünde.” — SSOT + AI + operasyon merkezi (`docs/briefs/NOTINGEN-VIZYON-SSOT-AI-v1.1.md`, masraf `NOTINGEN-MASRAF-HAKEDIS-v1.0.md`, ADR 006).
- Access: `/login` and self-serve `/register`. Every hub query and mutation uses the signed-in user's ID.
- OAuth sign-in (Assent): Google / GitHub / Microsoft when `GOOGLE_*` / `GITHUB_*` / `MICROSOFT_*` client id+secret are set; callback `/auth/:provider/callback`. ChatGPT / Claude / Grok shown as coming soon (no public consumer IdP). Identities live in `user_identities`; local password remains optional for OAuth-only users. Separate from OneNote Graph device-code.
- Tenant address (register + Profil): `xxxx.notingen.com` (subdomain), `notingen.com/xxxx` (path), or a custom domain. Mode is stored on `tenants.url_mode`.
- Notes: title, customer/category, status, source URL and Markdown text; manual UTF-8 .md/.markdown/.txt import (200 KB maximum), filtered Markdown export.
- Daily work: customer/category, date, minutes and status. Month/search filters determine displayed records and hour totals. Zero minutes is allowed for an unestimated record; no hours are invented.
- Bugün UI: `/admin/notingen/isler` — quick ticket line, ticket/transport/module/billable fields, today totals by customer, open tickets, month report. Mobile first tab is Bugün.
- Links: HTTP/HTTPS bookmarks and document references.
- OneDrive, Google Drive and Bitwarden open their existing services. Google Drive customer uploads remain blocked until explicit user approval.
- OneNote bridge (on-demand): customer cards for Köksan/Gratis/Mata, Graph read via `MICROSOFT_GRAPH_ACCESS_TOKEN` (or optional free public client device-code), and `NOTINGEN-DURUM.md` paste import. Activity rows use `external_id` (e.g. GRA-20261203-001). Conflicts are listed; hub rows are never silently overwritten. No OneNote writes, no background sync, no Drive upload.
- Laptop mapping: `C:\Users\ilker\OneDrive\Documents\SAP\NOTINGEN-ESLEME.json` and per-customer `NOTINGEN-DURUM.md`. OneNote daily pages remain the notebook originals.
- Existing panel notes and bookmarks remain in their own tables and are accessible through Yönetim paneli. No customer note migration was performed.
- Hub note bodies render as Markdown when a note is opened, and the editor shows the same preview. Raw HTML in the source is escaped.
- Password vault is self-hosted Vaultwarden at `https://vault.notingen.com`. Panel/NOTINGEN only link there (no MCP, no password import into hub). Bitwarden mobile/desktop apps use that server URL. Laptop AI MCP stays local-only if used.
- Hub bodies are encrypted with the existing Cloak runtime key. Existing key/credential values must never enter source control.

## Verification
- mix precommit: 44 tests, 0 failures (2026-12-03). Includes OneNote client, NotingenBridge reconcile/conflict tests and DURUM.md LiveView import (no live Graph calls in CI).
- Tests cover owner isolation, viewer rejection, URL validation, encrypted storage, note edit identity, import/export, monthly totals, critical legacy note masking and OneNote preview/parse helpers.
- Production Docker build completed including asset compilation for the PWA release image.
- Mobile: sticky tabs, bottom action bar, bottom-sheet dialogs, safe-area padding, denser source grid; PWA install chrome only on NOTINGEN. Admin search compact on small screens.
- Authenticated browser: created the usage note; verified note form and activity form at 390 x 844, then restored viewport.
- Existing test warnings: unused variables, deprecated get_flash and NPM hostname unavailable in the isolated test environment.
- Live OneNote Graph probe requires a user-provided token or Azure public client id; not run against production automatically.

## Kişisel araç kutusu

Üretim anlık görüntüsünün (`notingen-server-snapshot-20261211`) üstüne eklendi. Giriş, TOTP, admin kabuğu, hub, panel notları ve yer imi tablosu duruyor. Yeni kayıtlar kullanıcıya aittir; yer imleri eski panel tablosunu kullanır (ortak liste).

### Dosyalar (Markdown ve TSV)
Veritabanı satırı kaynak kayıttır; gövde Cloak ile şifrelenir. Her kayıt aynı zamanda `NOTINGEN_FILES_DIR/user-<id>/<klasör>/<ad>.md|.tsv` dosyasına kayıpsız yazılır. “Dosyadan içe al” bir `.md`, `.markdown`, `.txt` veya `.tsv` dosyasını yeni kayıt yapar. “Diskten içe al” dosyayı geri okur, “Aynayı yaz” dosyaları yeniden üretir, “İndir” gerçek dosyayı verir. Hub `hub_entries` ve panel `notes` tablolarına dokunulmaz. Ayna düz metindir; dizin özel bir volume olmalıdır.

### Hub notu MD kopyası
Not kaydı varsayılan olarak yalnızca veritabanındadır. Not menüsündeki **MD kopyası** açılırsa aynı not `notlar/`, `notlar/sunucular/` veya `notlar/ajanlar/` altında `.md` olur. Klasörlerde DOX `AGENTS.md` durur. Laptop kopyası kullanıcının seçtiği klasöre yazılır. Şifre bloğu dosyaya girmez.

MD kopyası yalnızca başarılı not kaydından sonra yazılır. Eski revizyonla gelen çakışan kayıt dosyayı değiştirmez. Disk yazılamazsa not yine kaydolur. Şifreli kasa değeri ve şifre bloğu düz `.md` dosyasına girmez. Dosyalar `NOTINGEN_FILES_DIR` altındadır; üretimde varsayılan `/data/notingen`. Bu dizin kalıcı volume olmalıdır.

### Yer imleri
Mevcut `bookmarks` tablosuna `folder` ve `tags` eklendi. Arama, klasör, hızlı ekleme, Netscape HTML içe/dışa aktarma (`/admin/bookmarks` ve `/admin/bookmarks/export`). Eski kategori alanı duruyor.

### Bağlantı kaydetme
`/admin/links/save` başlık ve açıklamayı Open Graph / `<title>` / description meta üzerinden okur. PWA `share_target` bu adrese GET ile gelir. Sayfadaki yer imi düğmesi aynı adresi açar.

### Anımsatıcılar
Vade, tekrar (`none|daily|weekly|monthly`) ve tamamlanma. Formdaki saat Türkiye saatidir (UTC+3) ve UTC olarak saklanır. Açık olanlar düzenlenebilir. Vadesi gelenler NOTINGEN sayfasında da görünür. `EAnyPanel.Reminders.Scheduler` GenServer’ı vadesi geleni `reminders:<user_id>` PubSub konusuyla bildirir ve `notified_at` yazar. E-posta ve web push yok. `REMINDER_WEBHOOK_URL` doluysa `{id,title,due_at}` JSON POST edilir; bu, sonraki e-posta/push bağının yeridir.

### Alışveriş
Birden fazla liste, adet (metin) ve işaret. “İşaretlileri sil” seçili listedeki işaretli ürünleri kaldırır.

### Fiyat takibi
Ürün adresi sepete alınır ve zamanla izlenir. Başlık boşsa adres veya sayfa başlığı kullanılır. “Her siteden sepete at” yer imi, açık sayfanın adresini `/admin/prices?url=` formuna taşır. Paylaşılan bağlantıda “Fiyatını izle” aynı formu açar. Aynı adres yeniden eklenirse mevcut ürün yenilenir. Başlık, hedef fiyat ve para birimi sonradan düzenlenebilir. “Tümüne bak” listedeki ürünleri kontrol eder. Kartta görülen en düşük fiyat durur. Fiyatı düşenler NOTINGEN sayfasında da görünür. İlk eklemede fiyat okunur; okunamazsa ürün sepette kalır ve `last_error` görünür. Görülen fiyat elle de kaydedilebilir.

Okuyucu sırası: JSON-LD, Open Graph `product:price:*`, `itemprop=price`. İşaret yoksa “Grok üyeliğiyle oku” istemi hazırlar ve `https://grok.com/?q=` adresini kullanıcının kendi Grok oturumunda açar. API anahtarı gerekmez. Üyelik çerezi sunucuya alınmaz. Grok yanıtı yapıştırılınca fiyat `grok` kaynağıyla geçmişe yazılır. İsteğe bağlı `XAI_API_KEY` veya `OPENAI_API_KEY` varsa sunucu da sayfa metninden fiyat okuyabilir. `PRICE_AI_PROVIDER` değeri `grok`, `openai` veya `auto` olabilir. Para birimi ürünle aynıysa hedefe eşit/altı veya son fiyatın altı `price_drop` olur. Farklı para biriminde düşüş işaretlenmez (`drop_reason=currency`). `EAnyPanel.Prices.Scheduler` en fazla 10 eski ürünü aralıkta bir kontrol eder. Özel ve loopback adresler reddedilir. Ajanlar `POST /api/prices` ile ürün ekler, `watch=true` ilk fiyatı okur, `GET /api/prices/:id` geçmişi döner.

### Gezinme
Telefonda alt şerit: **Notlar · Gelen · Ben**. Anımsatıcı, Takvim, Bağlantı ve Şifreler Notlar içi filtre (veya Ben). Gelen: okunmamış mesaj + bekleyen onay (`/admin/notingen/gelen`). Ben: Şifreler, Onaylar, Bugün, Mesajlar ve Diğer (Dosyalar, Bağla, İndir, Profil, API, Yönetim). Not gönder sheet: mesaja kart, şifre onayı, yayınla. Paylaşım hedefi ve URL yapıştırma Notlar yakalama hattına düşer. Masaüstünde Notlar + Gelen, sonra Ben grubu. Üstteki ara simgesi her sayfayı açar. Çıkış üst çubukta yok. Eski adresler durur.

### Şifreler
`/admin/passwords` kişisel şifre kasasıdır. `/admin/notingen` not ekranıdır. Önceki hub `/admin/notingen/alan` adresindedir.

Kişisel şifreler kullanıcıya aittir ve Cloak ile saklanır. Liste önce gelir; ekleme formu `+ Yeni şifre` çekmecesindedir. Değer listede kapalı durur, Göster ile açılır. Cihaz kasası, Vaultwarden ve panel kayıtları katlanır. Vaultwarden (`VAULTWARDEN_URL`, varsayılan `https://vault.notingen.com`) ayrı kasa olarak bağlı kalır. Eski secret kayıtları mevcut Cloak alanlarında kalır; değerler parola sayfasında gösterilmez.

### JSON API
`Authorization: Bearer eany_…`. Belirteç SHA-256 ile saklanır, düz metin bir kez admin arayüzünde (`/admin/api-tokens`) gösterilir.

- `GET/POST /api/notes`, `GET /api/notes/:id`
- `GET/POST /api/links`
- `GET/POST /api/reminders`
- `GET/POST /api/shopping_items`
- `GET/POST /api/prices`, `GET /api/prices/:id`, `POST /api/prices/:id/check`

Oturum çerezi API’de geçmez. Not, anımsatıcı, alışveriş ve fiyat isteği belirtecin kullanıcısına yazılır. Yer imleri mevcut ortak tablodadır.

### Ortam değişkenleri
| Değişken | Anlam |
| --- | --- |
| `NOTINGEN_FILES_DIR` | Konteyner içi ayna dizini. Compose varsayılanı `/data/notingen`. |
| `NOTINGEN_DATA_DIR` | Host volume. Varsayılan `/mnt/data/volumes/notingen`. |
| `VAULTWARDEN_URL` | Kasa bağlantısı. |
| `REMINDER_SCHEDULER` | `false` ise vade tick’i kapalı. |
| `REMINDER_CHECK_INTERVAL_MS` | Varsayılan `60000`. |
| `REMINDER_WEBHOOK_URL` | İsteğe bağlı vade POST’u. Boş bırakın. |
| `PRICE_SCHEDULER` | `false` ise fiyat tick’i kapalı. |
| `PRICE_CHECK_INTERVAL_MS` | Varsayılan `21600000` (6 saat). |
| `NOTINGEN_NODE_NAME` | Bu düğümün görünen adı. Varsayılan `NOTINGEN`. |
| `NOTINGEN_DEPLOYMENT_MODE` | `full` (varsayılan), `isolated` veya `modular`. |
| `NOTINGEN_ENABLED_MODULES` | İzole kipte allowlist. Varsayılan `all`. Örnek: `onay`. |
| `PHX_SCHEME` | Üretim URL şeması. Dizüstü self-host için `http`. |
| `XAI_API_KEY` | İsteğe bağlı Grok API anahtarı. Sohbet üyeliği yerine geçer. |
| `OPENAI_API_KEY` | İsteğe bağlı OpenAI API anahtarı. ChatGPT üyeliği yerine geçer. |
| `PRICE_AI_PROVIDER` | `auto`, `grok` veya `openai`. |
| `PRICE_GROK_MODEL` | Varsayılan `grok-3-mini`. |
| `PRICE_OPENAI_MODEL` | Varsayılan `gpt-4o-mini`. |

Mevcut `DATABASE_URL`, `SECRET_KEY_BASE`, `CLOAK_KEY` zorunluluğu değişmedi. Gizli değer commit edilmez.

### Dağıtım ve göç
1. Üretim veritabanının özel yedeğini alın. Bu değişiklik dağıtım yapmaz.
2. İmajı bu daldan derleyin. `docker compose` volume’u `/data/notingen` bağlar; host dizini yoksa Docker oluşturur. Dizin özel kalmalı.
3. Yeni imajı çalıştırmadan önce göç: `bin/e_any_panel eval "EAnyPanel.Release.migrate()"`. Göç yalnızca ekler: `bookmarks.folder`, `bookmarks.tags` ve yeni tablolar (`file_documents`, `reminders`, `shopping_lists`, `shopping_items`, `tracked_products`, `price_snapshots`, `api_tokens`). Eski sütunlar ve hub satırları durur.
4. Servisi yeni imajla başlatın. Geri almak kod imajını eski sürüme alır; ek tablolar yerinde kalır. Veritabanını geri yüklemek ayrı bir karardır.
5. PWA manifesti hâlâ `/admin/notingen` ve `standalone`. Service worker ağ-only; not, API ve kimlik önbelleğe alınmaz. Paylaşım hedefi `/admin/links/save`.

### Doğrulama
`mix test` yeni context ve API testlerini içerir. `mix compile --warnings-as-errors` ve Docker imaj derlemesi bu dalda çalıştırılır. Canlı üretim sunucusuna bağlanılmaz.

## Operations
- Source: /mnt/data/stacks/e-any-panel; feature branch codex/notingen-hub.
- Image: e-any-panel:notingen-vault-20261203. Container: e-any-panel. Vault: https://vault.notingen.com (Vaultwarden stack /mnt/data/stacks/vaultwarden).
- Additive migrations: ensure existing user role columns if absent; create hub_entries. Role migration down deliberately preserves existing columns.
- Pre-deploy PostgreSQL custom-format dump: /mnt/data/stacks/e-any-panel-notingen/tmp/deploy-backup/ (restricted to owner).
- Rollback image: e-any-panel:before-notingen-20261203. Roll back the service image only; keep additive tables/data. Database restoration requires a separate deliberate recovery decision.
- Do not expose test databases or reuse production credentials in tests.

## Phone installation
- PWA manifest, 192/512 maskable icons and 180 Apple touch icon are served publicly; existing sign-in still protects notes.
- Android: install button when the browser offers it, otherwise Chrome menu. iPhone: Safari Share > Add to Home Screen.
- Installation opens /admin/notingen in standalone mode; offline screen contains no personal data. Internet is required for reads/writes.

- PWA validation: earlier 34 tests; current suite 45 tests, 0 failures including Bitwarden link-only and mobile chrome checks.
- Release image: e-any-panel:notingen-vault-20261203 (Vaultwarden links, motto, mobile UX, OneNote bridge). Rollback: e-any-panel:notingen-secure-20261203 / before-secure-20261203.
- Additive migration `20261203140000_add_hub_entry_external_id` applied. Pre-deploy dump: tmp/deploy-backup/before-secure-*.dump.
