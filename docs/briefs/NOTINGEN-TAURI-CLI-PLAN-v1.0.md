# NOTINGEN — Tauri masaüstü + Rust CLI planı

Sürüm: v1.0  
Tarih: 2026-12-17  
Durum: Plan (uygulama bu belgeye göre). Üzerine yazılmaz; revizyon v1.1.  
ADR: `docs/adr/007-elixir-rust-shells.md` · CLI notları: `docs/CLI.md`

## 1. Amaç

İlker’in bilgisayarında iki ince Rust yüzeyi:

| Yüzey | İş |
| --- | --- |
| **CLI (`notingen`)** | Terminalden hızlı not / bağlantı / durum; scriptlenebilir |
| **Tauri desktop** | LiveView’ı native pencerede; tray, kısayol, panodan kaydet |

**SSOT değişmez:** Phoenix / LiveView / `/api` / MCP. Kabuklar iş kuralı taşımaz.

Chrome eklentisi bu planda **yok** (Later). Mobil Capacitor aynı kalır.

---

## 2. Olmayanlar (bilerek)

- Electron
- LiveView’ı yeniden yazmak (React/Flutter)
- Eklentide veya CLI’de ikinci bir veri modeli
- Secret’ı loglamak / token’ı repoya koymak
- Offline-first senkron (V2; şimdi online API)
- Canlı SAP/LRP

---

## 3. Mimari

```text
┌─────────────────────────────────────────┐
│  Tauri 2 (Rust)                         │
│  · WebView → panel.e-any.online         │
│  · Tray · global shortcut · clipboard   │
│  · (opsiyonel) aynı HTTP client crate   │
└─────────────────┬───────────────────────┘
                  │ HTTPS Bearer
┌─────────────────▼───────────────────────┐
│  notingen CLI (Rust)                    │
│  · clap · reqwest · rustls              │
└─────────────────┬───────────────────────┘
                  │
                  ▼
         Elixir /api  (+ ileride MCP)
```

Paylaşılan kütüphane (hedef): `native/notingen-client` (URL, token, note/link API).  
İlk dilimde CLI tek crate olabilir; Tauri eklenince client ayrılır.

**Ortam**

| Değişken | Anlam |
| --- | --- |
| `NOTINGEN_URL` | Varsayılan `https://panel.e-any.online` |
| `NOTINGEN_TOKEN` | `/admin/api-tokens` Bearer `eany_…` |

Tauri: aynı değerler ayar dosyasında (`~/.config/notingen/config.toml`) veya ilk açılışta yapıştırma; asla git’e yazılmaz.

---

## 4. Fazlar

### Faz C0 — Plan + repo iskeleti ✅ (bu belge)
- ADR 007, `docs/CLI.md`, `native/AGENTS.md`
- Branch: `cursor/notingen-cli-7a94` (Tauri aynı dalda veya hemen ardından)

### Faz C1 — CLI v0.1 (önce burası)
**Neden önce:** Tauri’den küçük, API’yi doğrular, günlük terminal işine hemen yarar.

| Komut | API |
| --- | --- |
| `notingen status` | token/url kontrol |
| `notingen add <url\|başlık> [-b]` | URL→`POST /api/links`, değilse→`POST /api/notes` |
| `notingen note list\|add` | `/api/notes` |
| `notingen link list\|add` | `/api/links` |
| `notingen reminders` | `/api/reminders` |

**Kabul**

- `cargo build --release` (ortamdaki Rust 1.83 ile uyumlu dependency pin)
- Token yoksa anlaşılır hata
- Token ile not + link oluşturma (dev veya canlı smoke; secret commit yok)
- `docs/CLI.md` güncel

**Teknik not:** clap/reqwest sürümlerini Rust 1.83’e pinle (edition2024 isteyen latest clap kullanılmaz).

### Faz T1 — Tauri iskelet
- `native/notingen-desktop/` (Tauri 2)
- Tek pencere: `NOTINGEN_URL/admin/notingen` (veya `/login`)
- App id / ürün adı: NOTINGEN
- Linux (bu VM) + Windows hedef dokümante; macOS “sahip makinede imzala”
- Harici linkler: sistem tarayıcısı veya aynı WebView politikası (karar: panel origin içinde kal, dışarı OS tarayıcı)

**Kabul**

- `cargo tauri build` (veya dev) dokümante komutla ayağa kalkar
- Oturum çerezi WebView’de çalışır (kullanıcı login olur)
- Token CLI ile ayrı kalır (WebView oturumu ≠ API token; ikisi de desteklenir)

### Faz T2 — Masaüstü güçleri (CLI ile aynı API)
- Sistem tray: “NOTINGEN’i aç”, “Panodaki URL’yi kaydet”, Çıkış
- Global kısayol (örn. Ctrl+Shift+N): panodaki metin → link veya not (`notingen-client`)
- **Ctrl+Y (SAP GUI esini):** seçili metin veya pano → Not / Link / ＋ öneri menüsü  
  (`docs/briefs/NOTINGEN-SAP-GUI-ESIN-v1.0.md` §1b). WebView selection öncelikli; yoksa clipboard.
- CLI: `notingen yank` (stdin/pano → not veya link)
- Ayarlar: base URL (gelişmiş)
- İsteğe bağlı: deep link `notingen://add?url=`

**Kabul**

- Pano URL → panelde bağlantı görünür (API)
- Ctrl+Y / `yank` ile seçili metin not olur
- Tray’den pencere göster/gizle

### Faz T3 — Cilâ (Later / ayrı PR)
- Auto-updater imzası
- Yerel md klasörü köprüsü (File System / ADR 004)
- MCP `today_summary` CLI altkomutu
- Windows/macOS installer CI

---

## 5. Dizin yapısı (hedef)

```text
native/
  AGENTS.md
  notingen-client/     # C1 sonunda veya T1’de extract
  notingen-cli/        # bin: notingen
  notingen-desktop/    # Tauri 2 app
docs/
  CLI.md
  adr/007-elixir-rust-shells.md
  briefs/NOTINGEN-TAURI-CLI-PLAN-v1.0.md
```

---

## 6. Güvenlik

- Token yalnızca env / user config; örneklerde placeholder
- CLI user-agent: `notingen-cli/x.y`
- Tauri CSP: yalnızca panel origin + gerekli asset
- Şifre / kasa içeriği CLI çıktısına düşmez
- `mix precommit` Elixir tarafı; Rust: `cargo test` + `cargo build --release`

---

## 7. PR stratejisi

| PR | İçerik | Base |
| --- | --- | --- |
| #A CLI | C1 binary + docs | vizyon / toolkit stack |
| #B Tauri skeleton | T1 | #A üstüne |
| #C Tray/clipboard | T2 | #B üstüne |

Deneme sihirbazı: CLI/Tauri kullanıcıya görünür kabuk → `priv/test_wizards` demoya 1–2 adım (kurulum + `notingen add`).

---

## 8. Sıra (uygulama başlayınca)

1. CLI bağımlılık pin + build yeşil  
2. Smoke: `status`, `add` URL, `note add`  
3. Docs/README native  
4. Tauri projesi scaffold + LiveView URL  
5. Tray + clipboard → aynı client  
6. Plan maddelerini ROADMAP’e “Now” olarak işle  

---

## 9. Sahip onayı (tek karar)

Bu planla ilerleme varsayılanı:

**C1 → T1 → T2**; eklenti yok; Capacitor dokunulmaz.

Uygulamaya geçmek için ek onay sorusu sorulmaz; sapma (Electron, eklenti-önce, offline) olursa v1.1.
