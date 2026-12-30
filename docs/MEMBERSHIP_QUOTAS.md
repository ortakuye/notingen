# Üyelik kotaları

Kişisel Cursor, ChatGPT ve Google Antigravity üyeliklerinin kalan kullanımı ve sıfırlanma zamanı `/admin/notingen/kotalar` sayfasındadır. Notlar ana ekranına yığılmaz. Ben → Diğer altında durur.

## Ne izlenir

Her sağlayıcı kendi üyelik kotasını tutar. Pencereler birbirine karışmaz.

| Sağlayıcı | Üyelik pencereleri | Ayrı tutulan değer |
| --- | --- | --- |
| Cursor | Dahil kullanım | Ön ödemeli kredi |
| ChatGPT | 5 saatlik ve haftalık dahil kullanım | Kişisel kredi |
| Google Antigravity | Gemini ve Claude/GPT için haftalık ve 5 saatlik pencereler | Gemini API anahtarı kotası izlenmez |

Geliştirici API faturası, OpenAI Platform hız limiti, Cursor Admin API harcaması ve Cloud Agents koşu kullanımı üyelik kotası değildir. Uygulama bunları kalan üyelik olarak yazmaz.

## Otomatik kaynak

Doğrulama 2026-12-23:

- Cursor: kişisel kalan üyelik kotası için resmi genel API veya MCP yok. Pano Usage / Billing ekranı resmi bakış yeridir. Admin API takım içindir.
- ChatGPT: kalan üyelik Ayarlar → Kullanım içindedir. Sign in with ChatGPT bu kotayı okumayı desteklemez. OpenAI API anahtarı üyelik kotası vermez.
- Google Antigravity: üçüncü taraf için genel kota API'si yok. Resmi CLI `agy usage --json` üyelik kotası okur. CLI yoksa veya oturum yoksa değer uydurulmaz.

Otomatik okuma başarısız olursa önceki kayıt durur. Yeni sayı yazılmaz.

## Elle güncelleme

Resmi ekrandan görülen kalan oran veya miktar, sıfırlanma zamanı ve saat dilimi kaydedilir. Kaynak `Elle kayıt` olur. Saat dilimi `Europe/Istanbul` veya `UTC`.

## Ekran

Her pencerede kalan oran veya miktar, sıfırlanma zamanı, saat dilimi, son güncelleme, kaynak ve durum görünür. Durum: değer yok, güncel, eski veri, sıfırlanma zamanı geçti. Otomatik deneme ayrıca desteklenmiyor, kaynak yok, hata veya otomatik olabilir.

Dahil kullanım penceresinde kalan değer varsa ve sıfırlanma 5 saatlik pencerede 90 dakika, diğerlerinde 24 saat içindeyse Gelen ve kota sayfası dikkat çeker.

## Sırlar

Şifre, çerez, oturum veya token saklanmaz. Kota kaydı yalnızca sayı, zaman ve kısa nottur.
