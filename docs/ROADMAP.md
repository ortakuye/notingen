# NOTINGEN yol haritası

**Özet (TR):** Önce yapay zekâya güvenli kasa/onay (vault_request) cilası; sonra mobilde Notion kalitesinde notlar; ardından WhatsApp kadar basit mesajlaşma; paylaşım varsayılan gizli; eşleşme; Card/provider/marketplace; Human Gateway en sonda. Legacy toolkit NOTINGEN’e katlandı (`docs/LEGACY_CLEANUP.md`).

**Deneme sihirbazı:** Her sürümden sonra `/admin/notingen/deneme` — her PR `priv/test_wizards/` altına adım ekler.

Kaynak vizyonlar: `docs/UNIVERSAL_WORKSPACE.md`, `docs/roadmap/universal-human-gateway.md`, `docs/NOTINGEN_MCP_VAULT.md`.

---

## Now (şimdi — sırayla, PR başına bir madde)

### N1 — Güvenli AI secret / link paylaşımı (vault_request cilası) ✅
- **Goal:** Telefonda PIN veya passkey ile onay; ajan scoped token; Control Center’da audit; secret asla MCP/log/memory’de yok.
- **Acceptance:** Onaylar’da WebAuthn veya PIN; token scope `vault` zorunlu örnek; audit listesinde request/approve/deny/revoke/broker; canlı smoke + testler yeşil; Human Gateway kodlanmaz.
- **Done:** PR #16 canlı (`notingen-vault-polish-20261211`). PIN + audit; passkey sonraki adım.

### N2 — Notion kalitesinde mobil notlar ✅
- **Goal:** Slash menü, bloklar, şablonlar ve editör mobilde akıcı; paylaşım şifreli notlarda kapalı kalsın.
- **Acceptance:** iPhone 390 viewport’ta slash + autosave + reload; boşluk/kaydırma sürtünmesi yok; mevcut not regresyonu yok.
- **Done:** PR #17 canlı (`notingen-mobile-notes-20261211`).

### N3 — WhatsApp-basit / Discord-hızlı mesajlaşma ✅
- **Goal:** İki kullanıcı arası sohbet anlık, düşük gecikme, okundu hissi net.
- **Acceptance:** Ölçülen round-trip < ~100ms lab; thread UI sade; eski mesajlar korunur; okundu (✓✓) + yazıyor….
- **Done:** PR #18 canlı (`notingen-messaging-n3-20261211`).

---

## Next

### X1 — Sosyal paylaşım (private by default) ✅
- **Goal:** Not yalnızca İlker paylaşırsa görünür; unshare → 404.
- **Acceptance:** followers/public confirm; password notu paylaşılamaz; feed yalnızca izinli içerik; followers görünürlüğü gerçek takip grafına bağlı.

### X2 — Eşleşme (matchmaking) ✅
- **Goal:** Opt-in profil, öneri + gerekçe, karşılıklı kabul → sohbet.
- **Acceptance:** Kapalı profilde öneri yok; mutual accept thread açar.

### X3 — Universal Card / providers / marketplace temeli
- **Goal:** Capability + Native provider genişlemesi; harici provider sadece lisanslı API sonrası.
- **Acceptance:** MCP card_* kararlı; yeni capability kırmaz; marketplace yok (Later).

### X5 — Mesaj içi onay + Bağla çekirdeği (WIP → bu PR)
- **Goal:** Varsayılan: Notlar · Mesajlar · Kasa · Onay (mesaj kartı). AI/ERP/CRM sonra Bağla.
- **Acceptance:** N kişi quorum; `source_system`; sohbette vault_request kartı; `/admin/notingen/baglantilar` katalog.

### X4 — Android APK (Capacitor shell) ✅
- **Goal:** İlker’in telefonuna kurulabilir imzalı APK; kalıcı package id.
- **Acceptance:** Release APK + Deneme sihirbazı adımları; keystore git dışı.
- **Done:** `online.eany.notingen` · tag `notingen-android-v0.1.0` · docs/MOBILE.md.

---

## Later

### L1 — Universal Human Gateway
- **Goal:** AI executes · Human authorizes · NOTINGEN bağlar (`docs/roadmap/universal-human-gateway.md`).
- **Acceptance:** HAP / SSH / payment vb. yalnızca Now+Next yeşil ve İlker onayı sonrası başlar. Şimdilik yalnızca rezerv Capability + `EAnyPanel.HumanGateway`.

### L2 — Human Marketplace / Task Broker
- **Goal:** İnsan–AI görev ekonomisi.
- **Acceptance:** Kimlik, ücret, gizlilik politikası yazılı olmadan kod yok.
