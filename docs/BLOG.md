# Blog

Yayınlanan not blog yazısıdır. Ayrı bir yazı türü veya editör yoktur. Not varsayılan olarak gizlidir. Sahibi **Yayınla** deyince o andaki kopya yayınlanır. Sonraki otomatik kayıtlar **Yayındaki kopyayı güncelle** denene kadar gizli kalır. **Yayından kaldır** yazıyı, akışı ve medyayı hemen kapatır.

Her kayıtlı kullanıcı kendi adresini seçer. Aynı blog iki yerde açılır:

- `https://notingen.com/<adres>`
- `https://<adres>.notingen.com`

Kanonik adres yol biçimidir: `https://notingen.com/<adres>/<yazi>`. Alt alan aynı içeriği sunar. Yol biçimi, joker DNS hazır olmadan da çalışır.

## Adres

Adres küçük harfe çevrilir. Türkçe harfler sadeleşir: `ç` → `c`, `ğ` → `g`, `ı` → `i`, `ö` → `o`, `ş` → `s`, `ü` → `u`. Mevcut yollar ve altyapı adları kapalıdır: `admin`, `login`, `api`, `auth`, `vault`, `www`, `mail` ve benzerleri.

İsteğe bağlı tutulan adresler `NOTINGEN_BLOG_HOLD_HANDLES` ile virgülle yazılır. Uygulama bunları kimseye vermez. Operatör doğru kullanıcı numarasını bildikten sonra:

```
mix notingen.blog.claim ADRES KULLANICI_ID
```

Kullanıcı numarası tahmin edilmez. Canlı veritabanından okunur.

## Kendi alan adı

Blog ayarında alan adı yazılır. Doğrulama olmadan yönlendirme yoktur. Bir alan adı tek bloga aittir. NOTINGEN ana bilgisayarları kabul edilmez.

Eklenecek kayıtlar:

1. `TXT` `_notingen-blog.<alan>` = `notingen-blog-verify=<jeton>`
2. `CNAME` `<alan>` → `<adres>.notingen.com`

Doğrulanan alan, yolu koruyarak kanonik adrese **302** gider. Hedef kayıtlı adresten üretilir, istekten alınmaz.

## Yayın ve medya

Yazı, fotoğraf, galeri, video, ses, dosya veya bağlantı aynı Yayınla ile çıkar. Başlıksız medya notu tarihli bir adres ve kısa bir başlık alır.

Sınırlar arayüzde yazar. Dönüştürme yoktur. iPhone için H.264/AAC MP4 kullanın. Fotoğraf JPEG/PNG/WebP en fazla 10 MB. Video MP4/MOV/WebM en fazla 50 MB. Ses en fazla 20 MB. PDF/TXT/MD en fazla 20 MB. Kullanıcı başına medya tavanı 500 MB. Gelişim Yolu ile aynı fotoğraf ve video tavanı geçerlidir.

Herkese açık fotoğraftan konum ve EXIF silinir. HTML ve SVG çalıştırılmaz. Medya adresi tahmin edilemez. Yayından kalkınca `Cache-Control: no-store` ile kapanır. Video aralık isteği (`Range`) destekler. Gömülü YouTube ve Vimeo yalnızca dokununca yüklenir.

## Güvenlik

Blog alt alanı paneli, girişi ve API'yi sunmaz. Oturum çerezi ana bilgisayara bağlıdır, alt alanla paylaşılmaz. LiveView kaynak denetimi blog alt alanını kabul etmez. Bilinmeyen `*.notingen.com` adı 404 döner.

Yayın hızı kullanıcı başına sınırlıdır. Genel sayfada bildirim bağlantısı vardır. Yönetici yazıyı kaldırabilir veya blogu askıya alabilir. İçerik boş blog `noindex` kalır. Kullanıcı blogunu dışa aktarabilir veya silebilir; notlar durur.

## Okuma

Aynı sayfa telefon, tablet, dizüstü ve geniş ekranda tek düzendir. Satır genişliği uzamaz. Dokunma hedefleri büyüktür. Görünüm Açık, Koyu veya E-ink seçilir ve cihazda kalır. JavaScript yoksa sayfa yine okunur. E-ink tarayıcı hareketi azaltmayı veya yavaş güncellemeyi bildirirse sayfa yüksek kontrast kullanır.

Düz metin: `/<adres>.txt` ve `/<adres>/<yazi>.txt`. Markdown için `.md`. `Accept: text/plain` veya `text/markdown` aynı yayın kurallarını kullanır. Yayından kalkan yazı metinde de yoktur. Not metnindeki terminal kaçış karakterleri silinir.

Kindle ve Kobo tarayıcıları en iyi çaba ile okunur. Yazma bu tarayıcılarda garanti edilmez.

## Dağıtım

Bu belge canlı sistemi değiştirmez. Dağıtımdan önce yedek alın.

1. `mix ecto.migrate` yeni tabloları ekler. Mevcut satırlar değişmez.
2. `sites/notingen-com/nginx.conf` içindeki yol vekili `/<adres>` isteklerini Phoenix'e verir. Bugün `https://notingen.com/<adres>` tanıtım sayfasını döndürür, çünkü nginx bu yolu Phoenix'e iletmez.
3. Joker alt alan için DNS: `*.notingen.com` kaydı ana sunucunun adresine `A` veya `AAAA`. İsteğe bağlı `CNAME` de olur, kök kayıt `A` kalır.
4. TLS ters vekilde biter. Joker sertifika `*.notingen.com` ve `notingen.com` için DNS-01 ile alınır. Her kullanıcı için ayrı sertifika adımı yoktur.
5. Özel alan adı için kullanıcı CNAME ekler. Sertifika, alan bu sunucuya geldikten sonra HTTP-01 veya vekilde otomatik verilir. Öneri: Caddy veya nginx'te isteğe bağlı sertifika, yalnızca doğrulanmış alan adları için. Phoenix TLS sonlandırmaz.
6. İsteğe bağlı ortam: `NOTINGEN_BLOG_HOLD_HANDLES`. Alt alan hazırsa `NOTINGEN_BLOG_SUBDOMAINS=1`. Aksi halde ayar yalnızca yol adresini gösterir.
7. Yol adresi joker DNS olmadan çalışır. Alt alan, DNS ve sertifika gelince açılır.

## Sonra

Bağlı hesaplar bu sürümde yoktur. Sonraki iş: YouTube ve RSS keşfi, Bluesky, Mastodon, herkese açık gönderi bağlantısını gömme, onay isteyen Instagram ve TikTok bağlayıcıları.
