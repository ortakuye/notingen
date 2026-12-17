# ChatGPT MCP baglanti v1.0

Tarih: 2026-12-15  
Amac: ChatGPT masaustu Eklentiler → MCP'ler sekmesine NOTINGEN eklemek.

## Onemli ayirim

- **Eklentiler / Uygulamalar dizini** (Gmail, GitHub): OpenAI katalog uygulamasi. NOTINGEN orada degil.
- **MCP'ler → Ekle**: Senin sunucun. Hedef bu.

## Adimlar (sen ekleyeceksin)

1. Panelde giris: https://panel.e-any.online
2. `/admin/api-tokens` → yeni token  
   - Ad: `chatgpt`  
   - Kapsam: `vault,cards,write` (write = note_save, bookmark_save, reminder_create, task_create, task_complete)  

   - `eany_…` degerini kopyala (bir kez gosterilir)
3. ChatGPT masaustu → Ayarlar → **Eklentiler** → **MCP'ler** → **Ekle**
4. Form:
   - Ad: `NOTINGEN`
   - Tur: **Streamable HTTP**
   - URL: `https://panel.e-any.online/mcp`
   - Auth: Bearer → `Bearer eany_…` (veya Authorization header)
5. Kaydet → Restart
6. Sohbette `/mcp` → NOTINGEN gorunmeli
7. Test istekleri:
   - "NOTINGEN'de baslikli 'ChatGPT deneme' notu kaydet"
   - "NOTINGEN'de deneme ara"
   - Sifre: "Mail sifresini kullan" → Onaylar'da kart; cevapta sifre olmamali

## Protokol

Sunucu **Streamable HTTP** MCP konusur:

- `POST /mcp` JSON-RPC: `initialize`, `tools/list`, `tools/call`, `ping`
- `notifications/*` → HTTP **202** (bos govde)
- `GET /mcp` → **405** (ayri SSE stream yok; normal)
- Protokol surumu: istemcinin istedigi (`2025-11-25` / `2025-06-18` / `2025-03-26` / `2024-11-05`) yanitlanir

Eski dogrudan `method: vault_request` cagrilari da calisir.

## Guvenlik

- Secret MCP yanitina girmez
- `vault_request` → pending id; insan Onaylar'da PIN ile onaylar
- Token'i sohbete yapistirma; yalnizca MCP ayarina koy
