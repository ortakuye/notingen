# Self-host ve modül bazlı ayrık kurulum

NOTINGEN bir şirketin kendi sunucusunda veya dizüstünde, merkezi `notingen.com` olmadan çalışabilir. İstersen yalnızca hassas bir modül, örneğin Şirket Onay, ayrı bir düğümde durur. Diğer modüller ana sunucuda kalır.

Notlar ana ekranı sade kalır. Ayar: **Ben → Modüller → Sunucu ve modül ayrımı** (`/admin/notingen/sunucu-ayrimi`).

## Ne değişmez

- Varsayılan kurulum `full` + `all` durur. Mevcut ortam değişkenleri aynı kalır.
- `GET /api/node/info` ve `GET /healthz` yalnızca düğüm adı, kip ve açık modül listesini verir. Kullanıcı verisi ve sır yoktur.
- Ayrık düğüm açılışta `notingen.com` çağırmaz. `VAULTWARDEN_URL` boş bırakılabilir.

## Ortam değişkenleri

| Değişken | Varsayılan | Anlam |
| --- | --- | --- |
| `NOTINGEN_NODE_NAME` | `NOTINGEN` | Bu sunucu veya dizüstü için görünen ad |
| `NOTINGEN_DEPLOYMENT_MODE` | `full` | `full`, `isolated` veya `modular` |
| `NOTINGEN_ENABLED_MODULES` | `all` | İzole kipte virgülle ayrılmış liste, örnek `onay` |
| `PHX_HOST` | mevcut | Bu düğümün genel adı. Self-host köken kontrolüne eklenir |
| `PHX_SCHEME` | `https` | Dizüstü için `http` |
| `NOTINGEN_ALLOWED_HOSTS` | boş | Ek izinli köken adları |

`isolated` ve `modular` aynı allowlist kuralını kullanır. Listede `onay` varsa onay ekranları, misafir imza ve `POST /api/approvals` açılır. Kapalı modül yolu bu düğümde durur.

## Tam kurulum (sunucu veya dizüstü)

```bash
cp deploy/self-host/.env.example deploy/self-host/.env
# CHANGE_ME alanlarını değiştir: openssl rand -base64 32  ve  mix phx.gen.secret
docker compose -f deploy/self-host/docker-compose.full.yml --env-file deploy/self-host/.env up -d --build
curl -s http://localhost:4000/api/node/info
```

Tarayıcı: `http://localhost:4000/login`

Kendi alan adın varsa `.env` içinde `PHX_HOST` değerini o ada çek. HTTPS için ters vekil kullan.

## Yalnız Şirket Onay düğümü

```bash
cp deploy/self-host/.env.example deploy/self-host/.env
# NOTINGEN_DEPLOYMENT_MODE=isolated
# NOTINGEN_ENABLED_MODULES=onay
# NOTINGEN_NODE_NAME=sirket-onay
docker compose -f deploy/self-host/docker-compose.module-only.yml --env-file deploy/self-host/.env up -d --build
curl -s http://localhost:4001/api/node/info
```

Bu örnek 4001 portunu kullanır; tam kurulum 4000 ile yan yana durabilir.

## Hibrit yönlendirme

1. Ana NOTINGEN açık kalsın.
2. Şirket Onay düğümünü yukarıdaki kit ile aç.
3. Ana uygulamada **Sunucu ve modül ayrımı** ekranında `Şirket Onay` için **Kendi Sunucum / Bilgisayarım** seç.
4. Adres olarak `http://localhost:4001` veya şirket URL'sini yaz, kaydet, **Bağlantıyı dene**.
5. **Ayrık düğümü aç** o düğümdeki `/admin/approvals` yoluna gider. Onay verisi o sunucuda kalır.

Ters yön de geçerlidir: onay ana sunucuda kalır, başka bir modül ayrılır.

## Teknik adımlar

1. İmaj repo kökündeki `Dockerfile` ile üretilir.
2. Compose açılışta `EAnyPanel.Release.migrate()` çalıştırır, sonra uygulamayı başlatır.
3. Postgres ve dosya birimi bu kite aittir; dış `proxy-network` gerekmez.
4. `.env` git'e girmez. Örnek dosyada yalnızca yer tutucu vardır.

## Doğrulama

- `mix test test/e_any_panel/node_test.exs test/e_any_panel_web/node_info_controller_test.exs test/e_any_panel_web/node_isolation_live_test.exs`
- Telefonda `/admin/notingen/deneme` içindeki self-host adımları
