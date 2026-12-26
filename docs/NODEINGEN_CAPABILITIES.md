# NODEINGEN modular capabilities

Design law: everything with the simplicity of a note. Basic users see the same clean note app. Advanced features stay behind Ben → Modules. After a module is turned on, it appears in the main menu for 1-tap use and leaves the menu when turned off.

## Modules (default off)

| id | UI |
| --- | --- |
| `live_triggers` | Optional note rule; background tick opens an approval card |
| `guest_approvals` | Time-limited `/g/:token` link; masked blocks; signature tiers |
| `erp_webhooks` | SAP-first `POST /api/approvals`, `GET /api/approvals/:id` |
| `emergency_vault` | N-of-M trustees + optional inactivity |
| `nodeingen_proofs` | Local Ed25519 DID, proof verify, async hash anchors |
| `skill_path` | Gelişim Yolu. First pack Futbol. Duolingo-like units. Default off. Includes the activity-agnostic group notebook |
| `akis` | Note-themed Akış, RSS, universal pin. Default off |

## Signatures

- Fast and free: PIN/one-tap Ed25519, drawn wet signature, scanned wet-signed file
- Official path: upload external `.p7s` or signed PDF; store hash and certificate metadata
- Drawn or scanned marks are not labelled as qualified 5070 / eIDAS signatures
- Future QTSP adapters (E-Güven, TURKTRUST, Mobil İmza) plug into `SignatureProvider`

## SAP approval gate

Generic contract stays `POST /api/approvals`. SAP is first-class:

- `source: "sap"`
- Optional keys: `bukrs`, `belnr`, `gjahr`, `laufd`, `laufi`, `tcode`, `vendor_code`, `iban`
- Present fields render on the approval card
- Modules UI (only when `erp_webhooks` is on) shows cURL, ABAP `CL_HTTP_CLIENT`, and an F110 test preset

Example:

```bash
curl -X POST https://notingen.example/api/approvals \
  -H "Authorization: Bearer eany_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"source":"sap","idempotency_key":"F110-1000-20261220-TEST1","bukrs":"1000","laufd":"20261220","laufi":"TEST1","tcode":"F110","required_approvals":2}'
```

## Anchors

Default `none`. Optional `opentimestamps`, `base`, `avalanche_c_chain`. Direct HTTP / JSON-RPC only. Batches carry Merkle roots of proof hashes.

## Migration

`mix ecto.migrate` is required (`20261220120000_create_modular_capabilities`).
