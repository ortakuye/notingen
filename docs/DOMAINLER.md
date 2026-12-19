# Domainler

Domain takibi bir not türüdür. Notlar içindeki Domains çipi listeyi açar. Bir alan adına dokununca aynı not açılır: firma, bitiş, kasa bağlantısı, DNS, sunucu ve serbest metin.

Eski adresler (`/admin/notingen/domainler`) nota veya Domains görünümüne yönlenir.

## Ne değil

On ayrı menü yok. Ben altında ayrı Domainler uygulaması yok. Ana Notlar ekranı kalabalıklaşmaz. Sunucu envanteri mevcut Sunucular kayıtlarını kullanır.

## Güvenlik

Parola domain veya üyelik satırında tutulmaz. Kasa kaydı `personal_passwords` üzerindedir.
MCP `domain_*` yanıtları şifre döndürmez; `note_id` döner. Public DNS ve RDAP elle girilen bitişi ezmez.
Kontroller özel IP ve localhost hedeflerini reddeder. DNS değişikliği yapılmaz.
Domain notları varsayılan gizli kalır; domain bloğu paylaşılmaz.

## İçe aktarma

Notlar → Domains → İçe aktar. CSV önizler, mükerrerleri işaretler, onaydan sonra yazar.
Kişisel envanter repoya konmaz.

## Kurulum

1. Yedek al.
2. `mix ecto.migrate` ile `infra_provider_accounts`, `infra_domains`, bağ ve DNS tabloları gelir. Her domain bir `hub_entries` notuna bağlanır.
3. Canlıya almadan önce sahip onayı gerekir.
