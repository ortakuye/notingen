# AI workspace (coordination center)

**Owner:** MCP + vault · `lib/e_any_panel_web/controllers/mcp_controller.ex`, `vault_requests/`  
**DOX:** this file · `NOTINGEN_MCP_VAULT.md` · ADR 006 · ROADMAP Faz 6–7  
**Status:** Partial — MCP + vault_request live; AI identity cards / full tool matrix Next

## Model

External clients (ChatGPT, Codex, Claude, Cursor, local, other MCP) — not an in-app mega-LLM.  
Each AI: identity, readable/writable areas, customers, tools, approval-required ops, active tasks, history, last summary.

## Rules

- Provider-independent memory lives in NOTINGEN (DOX + structured records).
- Prefer brokered TTL grants over secret reveal.
- Work results write back into the relevant workspace when authorized.
- Expand tools per `ROADMAP` (expense_*, activity_*, dox_*, access_*, …); keep scopes accurate on Bağla screen.
