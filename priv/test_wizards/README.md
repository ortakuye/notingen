# Deneme sihirbazı (test wizards)

Her sürüm için bir JSON dosyası ekleyin: `priv/test_wizards/<version>.json`.

**Her PR** kendi değişikliğine ait adımları eklemeli veya mevcut sürüm dosyasına yeni `steps` append etmeli.
Yeni büyük sürümde yeni dosya açın (`released_at` ISO tarih). Uygulama en yeni `released_at` dosyasını «güncel» sayar.

## Şema

```json
{
  "version": "2026.12.99-ornek",
  "title": "Kısa başlık",
  "released_at": "2026-12-99",
  "summary": "Ne denenecek (TR)",
  "steps": [
    {
      "id": "benzersiz-slug",
      "title": "Adım başlığı",
      "what": "Kullanıcı ne yapsın",
      "path": "/admin/...",
      "anchor": "#opsiyonel-dom-id",
      "expect": "Beklenen sonuç",
      "safe_note": "Gerçek secret kullanmayın…"
    }
  ]
}
```

- `path` yalnızca uygulama içi göreli yol.
- Secret / gerçek şifre / üretim verisi adımda istenmez.
