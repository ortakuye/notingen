# Domain — vault_requests

## Purpose
NOTINGEN human-authorization pipeline: AI/ERP/CRM/manual ask → humans approve → optional secret delivery without leaking plaintext to agents.

## Ownership
- `Request`, `Approver`, `ApprovalPin`, `VaultRequests` context
- Parent `lib/e_any_panel/AGENTS.md` + root DOX still apply

## Local Contracts
- Statuses: pending | approved | denied | revoked | expired | used
- Quorum: `required_approvals` + `vault_request_approvers`; any deny ends request
- `source_system`: manual | mcp | ai | erp | crm | bank | agentandbot | other
- ERP webhook intake (`POST /api/approvals`) creates `item_kind=approval` cards; callbacks stay async
- SAP metadata on those cards is non-secret business keys only (bukrs, belnr, gjahr, F110 laufd/laufi, tcode)
- `item_kind` includes `approval` (no password item; delivery `none`)
- On create: open a message thread (solo group, direct, or group) + `attachment_type=vault_request` card
- Duplicate vote by the same user is rejected (`already_decided`); `required_approvals` cannot exceed eligible approvers
- Public/API maps: never password, grant raw token in list views, sealed plaintext, username secrets

## Work Guidance
- Finalize grant only when approved_count ≥ required
- PIN via `ApprovalPin` per deciding user
- Keep `/admin/approvals` as backup UX; primary UX is messaging card

## Verification
- `mix test test/e_any_panel/vault_approval_test.exs`
- `mix test test/e_any_panel_web/approvals_live_test.exs`

## Child DOX Index
- (none)
