# Deneme sihirbazı (test wizards)

Güncel demo: `2026.12.16-notingen-demo.json` — tek anlaşılır tur (Bugün → not → dosya → takvim → onay → Bağla).

Eski parçalı sürüm dosyaları temizlendi. Yeni özellik için ya bu demoya adım ekleyin ya da yeni `released_at` ile yeni dosya açın; uygulama en yeni `released_at` dosyasını «güncel» sayar.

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
