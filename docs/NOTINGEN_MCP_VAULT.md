# NOTINGEN MCP + güvenli kasa (vault_request)

NOTINGEN ürün adıdır. Card motoru, MCP gateway ve kasa onay akışı NOTINGEN’in temelidir; ayrı bir uygulama değildir.

## Bağlantı (ChatGPT / Claude / Grok / OpenCode)

1. Panelde **API** → token oluştur. Varsayılan kapsam: `vault,cards`. AI kasa için `vault` zorunlu; boş kapsam tüm araçlara açar (önerilmez). ChatGPT için önerilen: `vault,cards,write` (`write` görev oluşturma/tamamlama ve hatırlatıcıyı da açar; ayrı `tasks` kapsamı da geçerli).
2. MCP / HTTP istemcisinde:
   - Base: `https://notingen.com`
   - `POST /mcp` — `Authorization: Bearer <token>`
   - `Content-Type: application/json`
   - Streamable HTTP MCP: `initialize`, `tools/list`, `tools/call`; `notifications/*` → 202; `GET /mcp` → 405 (SSE yok)
3. Araç listesi: `GET /mcp/tools` veya `tools/list`
4. ChatGPT masaüstü adımları: `docs/briefs/CHATGPT-MCP-BAGLANTI-v1.0.md` ve `/admin/notingen/baglantilar` kartı

### ChatGPT (MCP’ler sekmesi)

- URL: `https://notingen.com/mcp`
- Tür: Streamable HTTP
- Auth: Bearer `eany_…`
- Dizindeki Gmail/GitHub eklentisi değil; **MCP’ler → Ekle**

Örnek `vault_request`:

```json
{
  "jsonrpc": "2.0",
  "id": 1,
  "method": "vault_request",
  "params": {
    "item": "Mail",
    "item_kind": "password",
    "purpose": "SMTP auth for draft send",
    "scope": "use",
    "target": "https://api.example.com/send",
    "ttl": 300,
    "delivery_mode": "brokered",
    "from_external_content": false,
    "required_approvals": 1,
    "approver_ids": []
  }
}
```

Yanıt yalnızca `id` / `status: pending` / `required_approvals` içerir. **Şifre yok**.

`required_approvals` varsayılan 1 (eski istemciler aynı kalır). N kişi için `approver_ids` + `required_approvals: N`. Aynı kullanıcı iki kez oy veremez. Herhangi bir red isteği kapatır.

Durum: `vault_status` + `{"id": <request_id>}` (`approved_count`, `required_approvals`; secret yok).

## Onay (telefon)

Birincil yüzey: Mesajlar thread kartı (ilerleme `n / N`, kim onayladı, PIN, Onayla / Reddet).  
Yedek: `/admin/approvals`.  
Cihaz-içi öğeler yalnızca o cihazda onaylanır.

## Teslimat

| Mod | Ne zaman | AI’ya ne gider |
| --- | --- | --- |
| **brokered** | `scope=use` (varsayılan şifre) | Kısa ömürlü `grant_token` (insan UI / broker); MCP status’ta secret yok. `POST /api/broker/http` secret’ı sunucuda enjekte eder |
| **sealed** | `scope=reveal` + `agent_public_key` (base64 32 byte) | Mühürlü ciphertext — sohbet/model metnine koyma |
| **plain** | bookmark / note / link | Onay sonrası güvenli alanlar |

## Asla

Log, embedding, arama indeksi, AI memory, MCP sonuç metni, hata mesajı içinde secret.  
Grant tek kullanımlık / TTL; kullanıcı Onaylar’dan iptal edebilir.

## Smoke (deploy sonrası)

```bash
mix test test/e_any_panel/vault_approval_test.exs test/e_any_panel_web/hub_live_test.exs
# canlı: login → /admin/notingen → /admin/approvals; MCP vault_request secret içermemeli
```
