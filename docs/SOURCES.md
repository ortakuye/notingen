# Kaynaklar

Bağlı hesaplardan gelenler gizli not olur. Blogda görünmeleri için sahip **Göster** der. **Gizle** yayını kapatır. Sonraki eşitleme gizli öğeyi yeniden açmaz. Aynı kaynak kimliği ikinci kez not üretmez.

## Şimdi çalışanlar

- YouTube: kanal bağlantısı. Herkese açık akış `https://www.youtube.com/feeds/videos.xml?channel_id=...`. Anahtar yok. Akış en yeni 15 videoyu verir.
- Blog: site adresi. Sayfadaki RSS veya Atom bağlantısı aranır.
- Bağlantı: LinkedIn ve otomatik alınamayan her yer. Yapıştır veya telefondan paylaş. Önizleme gelmezse bağlantı yine kaydolur.

LinkedIn kişisel gönderileri otomatik okunmaz. `r_member_social` kapalı izindir. Üye veri taşınabilirliği EEA ve İsviçre içindir.

X ücretli olduğu için kapalıdır.

## Instagram

Yalnız profesyonel hesap. Anahtar yoksa düğme görünmez.

Ortam:

- `INSTAGRAM_APP_ID`
- `INSTAGRAM_APP_SECRET`

Sahibin yapması gerekenler:

1. Meta uygulaması aç. Instagram API with Instagram Login ekle.
2. İzin: `instagram_business_basic`.
3. Geçerli OAuth dönüş adresi: `https://notingen.com/admin/notingen/kaynaklar/instagram/donus`
4. Kendi profesyonel hesabını uygulamaya ekle. Standard Access kendi hesabın içindir.
5. Başka kullanıcıların hesapları için App Review ve Business Verification gerekir.
6. Uzun ömürlü jeton 60 gün sürer ve yenilenir. Jeton şifreli saklanır, loga yazılmaz.

Kişisel Instagram hesabı bu API ile okunmaz. O durumda gönderi bağlantısı yapıştırılır.

## Güvenlik

Adres çekimi özel ağları ve yönlendirmeleri denetler. Boyut ve süre sınırı vardır. Gelen HTML nota düz metin olarak yazılır. Hesabı kesmek eşitlemeyi durdurur. Notlar kalabilir veya silinebilir. Kaynakta silinen öğe notu bozmaz, işaretlenir.

## Sonra

WebSub ile YouTube anlık bildirimi. TikTok, Facebook Sayfaları, Pinterest. X, ücret kalkmadan açılmaz.
