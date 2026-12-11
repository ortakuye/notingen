# Product roadmap (NOTINGEN)

## Current priority

1. **Secure `vault_request` / Onaylar** (PR #12) — AI never gets secrets; human approves; brokered → sealed → plain.
2. Preserve NOTINGEN notes, blocks, messaging, prices, bookmarklet, API.

## Near-term backlog

- Social feed + matchmaking polish (already seeded).
- Web push for Onaylar; WebAuthn instead of PIN.
- Control Center audit UI for vault/approvals.

## Future — Universal Human Gateway (do not build yet)

Full vision: [`docs/roadmap/universal-human-gateway.md`](roadmap/universal-human-gateway.md).

**Builds on today:** Card/Capability engine, `vault_request` + `/admin/approvals`, MCP gateway (`POST /mcp`), Audit log, Onaylar as Control Center seed.

**Reserved extension points (no gateway code yet):** `EAnyPanel.HumanGateway`, reserved Capability ids (`human_action`, `approval`, `credential_request`, …).

Phased plan in the vision doc (§12): Foundation → Identity/Security → Secure Execution → Advanced Human Actions → Collaboration → Marketplace.
