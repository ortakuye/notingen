# Domainler

Ben menüsündeki Domainler ekranı. Bir alan adı tek karttır: firma, bitiş, kasa bağlantısı, DNS, sunucu.

## Ne değil

On ayrı menü yok. Ana Notlar ekranı kalabalıklaşmaz. Sunucu envanteri mevcut Sunucular kayıtlarını kullanır.

## Güvenlik

Parola domain veya üyelik satırında tutulmaz. Kasa kaydı `personal_passwords` üzerindedir.
MCP `domain_*` yanıtları şifre döndürmez. Public DNS ve RDAP elle girilen bitişi ezmez.
Kontroller özel IP ve localhost hedeflerini reddeder. DNS değişikliği yapılmaz.

## İçe aktarma

`/admin/notingen/domainler/ice-aktar` CSV önizler, mükerrerleri işaretler, onaydan sonra yazar.
Kişisel envanter repoya konmaz.

## Kurulum

1. Yedek al.
2. `mix ecto.migrate` ile `infra_provider_accounts`, `infra_domains`, bağ ve DNS tabloları gelir.
3. Canlıya almadan önce sahip onayı gerekir.
