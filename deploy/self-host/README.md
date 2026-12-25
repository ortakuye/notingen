# Self-host kitleri

Ayrıntılı Türkçe anlatım: `docs/self-host-and-module-isolation.md`.

1. `cp .env.example .env` ve `CHANGE_ME` değerlerini kendi ürettiğin sırlarla değiştir.
2. Tam kurulum: `docker compose -f docker-compose.full.yml --env-file .env up -d --build`
3. Yalnız Şirket Onay: `docker compose -f docker-compose.module-only.yml --env-file .env up -d --build`
4. Sağlık: `curl -s http://localhost:4000/api/node/info` veya onay düğümü için `http://localhost:4001/api/node/info`

Gerçek parola, token veya anahtar bu klasöre yazılmaz.
