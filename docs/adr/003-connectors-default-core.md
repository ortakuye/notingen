# ADR 003 — Bağla modeli ve varsayılan çekirdek

## Karar

NOTINGEN açılınca her şey gelmez. **Varsayılan çekirdek:**

1. **Notlar** — kişisel not / bookmark / todo yüzeyi  
2. **Mesajlaşma** — Elixir LiveView sohbet  
3. **Şifre kasası** — yerel Cloak + Vaultwarden *linki* (secret host değil)  
4. **Onay** — ayrı “her şeyi dolduran” ana ekran değil; **mesajlaşma içinde** onay kartı + gerekirse `/admin/approvals` yedek

**Bağla (isteğe bağlı):** ChatGPT, Grok, Claude/Cursor MCP, agentandbot, SAP/ERP/CRM, Bitwarden derin entegrasyon, Akış, Eşleşme, Android APK kartı vb.

## Akış

Bağlı AI/ERP/CRM → standart talep (`vault_request` / `human_action`) → ilgili kişilerin sohbet thread’inde onay kartı → N kişi PIN/onay → sonuç kaynağa; secret AI context’e girmez.

## Sonuçlar

- Tab / home sade tutulur; katalog `/admin/notingen/baglantilar`
- Onay birincil UX = mesaj attachment (`vault_request`)
- Kaynak alanları: `source_system`, `source_ref` (ai | erp | crm | manual | …)
