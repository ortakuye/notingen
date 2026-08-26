# OpenCode Görevi: e-any-panel auth tamamlama

Proje: /data/stacks/e-any-panel (Phoenix 1.8 admin panel)
Sen: OpenCode (yardımcı geliştirici). Lead (Hermes) auth çekirdeğini yazdı, sen kapanış parçalarını yapacaksın.

## YAPILAN (dokunma)
- lib/e_any_panel_web/user_auth.ex  → Plug + on_mount hook'ları (current_scope ile)
- lib/e_any_panel_web/router.ex     → auth live_session route'ları + SessionController route'ları
- lib/e_any_panel_web/live/session_live.ex → login form + handle_event (token ile controller'a yönlendirir)
- lib/e_any_panel_web/live/dashboard_live.ex → admin dashboard
- lib/e_any_panel_web/controllers/session_controller.ex → POST/GET session create/delete (controller'da session yazılır)

## SENİN GÖREVİN (3 parça)

### 1. create_admin mix task
Dosya: lib/mix/tasks/e_any_panel.create_admin.ex
- `mix e_any_panel.create_admin EMAIL PASSWORD` çalıştırılabilmeli
- EAnyPanel.Accounts.create_user(%{email: email, password: password}) çağır
- Başarılıysa "Admin created: <email>" yaz, hata varsa Changeset hatalarını yazdırıp exit(1)
- TOTP secret otomatik üretilsin: NimbleTOTP.secret() ile User.changeset'e totp_secret ekle
- AGENTS.md kurallarına uy (Req kullanma, mix precommit kullan)

### 2. Setup akışı (ilk kullanıcı)
- lib/e_any_panel/accounts.ex içine `setup_needed?/0` ekle: `user_count() == 0`
- SessionLive.new.html.heex içinde: eğer kullanıcı yoksa "First-time setup" mesajı + admin oluşturma yönlendirmesi göster (mix task komutu yaz)
- Gerekirse bir SetupLive yaz (opsiyonel, sadece user_count==0 iken)

### 3. Verify + commit
- `mix compile` hatasız geçmeli
- `mix precommit` (alias varsa) veya en azından `mix format` çalıştır
- Değişikliklerini commit et: `git add -A && git commit -m "Add create_admin task + first-time setup flow"`
- ÇALIŞTIRMA ORTAMI:
  - DB: core-postgres container'ında (172.19.0.2), şifre env'den: DB_PASSWORD=20911980Kolay!!!
  - config/dev.exs hostname: System.get_env("DB_HOSTNAME", "core-postgres")
  - CLOAK_KEY env gerekli: openssl rand -base64 32 ile üret
  - Host'tan DB'ye direkt erişim yok; migrationlar zaten uygulandı (schema_migrations dolu)
  - Eğer mix ecto.migrate çalıştıramıyorsan, atla (tablolar hazır)

## ÖNEMLİ KURAL
- Phoenix 1.8: formlar `to_form/2` + `<.input>`, layout `<Layouts.app flash={@flash}>`
- LiveView'da `put_session` YOK — session yazma sadece controller'da (SessionController)
- Syntax hatası yapma: case clause'ları `->` ile biter, `do` ile değil
- Bitirince özet ver (hangi dosyaları yazdın, compile geçti mi)
