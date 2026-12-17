# Domain — connectors (Bağla)

## Purpose
Opt-in catalog of external/optional capabilities. Core stays always on; expansion is explicit “Bağla”.

## Ownership
- `Connectors` context + `user_connectors` schema
- UI: `ConnectorsLive` under web

## Local Contracts
- **Core (always on):** notes, messaging, vault, approvals
- **Optional (default off):** chatgpt, grok, claude, agentandbot, sap, crm, bitwarden, feed, match, …
- Core kinds cannot be turned off via API
- Linking an optional connector does **not** imply OAuth/sync until a later PR implements it

## Work Guidance
- Do not dump optional connectors onto Notlar home
- Real provider auth belongs in later PRs; keep catalog honest (“ileride”)

## Verification
- `mix test test/e_any_panel_web/connectors_live_test.exs`

## Child DOX Index
- (none)
