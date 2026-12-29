# Context — `EAnyPanel` (domain)

## Purpose
Owner-scoped NOTINGEN domain: notes/hub, messaging, vault requests, cards/MCP providers, social/match, prices, connectors catalog.

## Ownership
- All `lib/e_any_panel/**` business logic, schemas, contexts
- Does **not** own LiveView/router/HEEx (see `lib/e_any_panel_web/AGENTS.md`)

## Local Contracts
- Secrets never appear in MCP/tool/public maps, logs, memory, or embeddings
- `vault_request` finalizes delivery only after quorum; prefer brokered → sealed → plain(non-secret) → none(approval)
- Messaging card attachments (`vault_request`) must be non-secret summaries only
- Connectors: core kinds always on; optional kinds default off
- HTTP out: use `Req` via existing clients (`HttpClient` / panel clients)
- Guests get a persisted warm `display_name` (`Accounts.GuestNames`); robotic `guest-*` labels stay off UI
- Guests (`guest: true`) never receive `admin`. `Accounts.admin?/1` requires a registered member. Claim/OAuth membership may grant admin for the personal workspace

## Work Guidance
- Prefer extending existing contexts over new top-level apps
- Owner fields (`user_id`) set explicitly — never `cast`
- Preload associations used by callers/templates

## Verification
- `mix test test/e_any_panel/`
- Domain-sensitive: `test/e_any_panel/vault_approval_test.exs`, `messaging_test.exs`

## Child DOX Index
- `vault_requests/` — human approval + secret grant pipeline
- `messaging/` — conversations, card messages, PubSub inbox
- `connectors/` — Bağla catalog + user_connectors
- `capabilities/` — opt-in modules (live triggers, guest approvals, ERP webhooks, emergency vault, NODEINGEN proofs, Gelişim Yolu, Akış)
- `skill_path/` — optional pack-driven Gelişim Yolu; Football first; default off. Drill submissions are activity-agnostic (`activity_submissions`, `activity_slug`)
- `coach/` — activity-agnostic group notebook (members, bulk homework, progress); default `futbol`
- `akis/` — optional note-themed Akış, RSS, universal pin; default off
- `notes/` — MdNotes çoklu depolama, GitHub, DOX, takvim tarihleri (ADR 004/005)
- `node/` — self-host düğüm kimliği, modül allowlist, ayrık düğüm yönlendirme
- Parent keeps: hub, cards, providers, accounts, prices, social, matchmaking, memory, audit, domains (`Domains`, infra hosts). A domain is a note (`hub_entries` + `domain` block); inventory tables stay for registrar/DNS/SSL fields
- Hub notes: `Hub.get/2` is safe for bad ids. Body writes bump `rev` and keep encrypted `hub_entry_revisions`. Stale `expected_rev` returns conflict. SAP access tracking is a tagged note (`Content.CaseTrack`), not a new module. Template create writes blocks first, then syncs markdown once so `rev` does not jump per block
- Hub notes for bots: `Cards.list/2`, `Cards.hashtags/1`, `Cards.create/3` extracts `#hashtag` into tags. MCP `hub_note_*`. REST `/api/hub/notes`. Guide copy: `AgentGuide`
