# Domainler

Domain takibi bir not türüdür. Notlar içindeki Domains çipi tek bakışı açar. Her kartta kayıt firması, hesap veya kullanıcı adı, bitiş tarihi ve kalan gün birlikte durur. Yaklaşan bitişler ve bilinmeyen alanlar ayrı vurgulanır. Ada dokununca aynı not açılır; alanlar orada düzenlenir.

Eski adresler (`/admin/notingen/domainler`) nota veya Domains görünümüne yönlenir.

## Bakış

- Kayıt firması registrar alanıdır. DNS ve hosting ayrı satırdadır; kayıt firması yerine yazılmaz.
- Hesap, bağlı sağlayıcı üyeliğindeki kullanıcı adı veya giriş e-postasıdır. Kanıt yoksa hesap boş kalır.
- İletişim e-postası giriş adı değildir. WHOIS veya hatırlatmadaki adres üyeliğe otomatik yazılmaz.
- Bitiş ve kayıt için kaynak saklanır: kullanıcı listesi, e-posta, RDAP, WHOIS, elle, panel.
- Public DNS ve RDAP elle girilen bitişi ezmez. RDAP tarihi ayrı alanda durur.
- Sahiplik durumu doğrulanmadı / bekliyor / doğrulandı olarak kalır.

## Ne değil

On ayrı menü yok. Ben altında ayrı Domainler uygulaması yok. Ana Notlar ekranı kalabalıklaşmaz. Sunucu envanteri mevcut Sunucular kayıtlarını kullanır. Satın alma, yenileme, DNS veya hesap değişikliği bu bakışta yapılmaz.

## Güvenlik

Parola domain veya üyelik satırında tutulmaz. Kasa kaydı `personal_passwords` üzerindedir.
MCP `domain_*` yanıtları şifre döndürmez; `note_id` döner. Public DNS ve RDAP elle girilen bitişi ezmez.
Kontroller özel IP ve localhost hedeflerini reddeder. DNS değişikliği yapılmaz.
Domain notları varsayılan gizli kalır; domain bloğu paylaşılmaz.
Kişisel envanter repoya konmaz. Liste kullanıcıya özeldir; başka kullanıcının kaydı görünmez.

## İçe aktarma

Notlar → Domains → İçe aktar. CSV önizler, mükerrerleri işaretler, onaydan sonra yazar.
Aynı kullanıcıda var olan ad atlanır. Şifre sütunu alınmaz. Hesap, içe aktarmayla uydurulmaz.

## Kurulum

1. Yedek al.
2. `mix ecto.migrate` ile `infra_provider_accounts`, `infra_domains`, bağ ve DNS tabloları gelir. `contact_email`, `registrar_source` ve `expires_source` kaynak alanları eklenir. Her domain bir `hub_entries` notuna bağlanır.
3. Canlıya almadan önce sahip onayı gerekir. Mevcut kayıtlar silinmez, çoğaltılmaz.
