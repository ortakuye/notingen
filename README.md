# NOTINGEN

**Website:** [https://notingen.com](https://notingen.com) · **App:** [https://notingen.com/login](https://notingen.com/login)

Personal workspace (notes, passwords, daily toolkit) on the path to a **Universal Digital Workspace** (cards, native-first providers, MCP for humans and AI). Product assessment and phased backlog: [`docs/UNIVERSAL_WORKSPACE.md`](docs/UNIVERSAL_WORKSPACE.md). Roadmap: [`docs/ROADMAP.md`](docs/ROADMAP.md). NOTINGEN ops: [`docs/NOTINGEN.md`](docs/NOTINGEN.md).

Hard rules: private-by-default; passwords never shareable and never sent to AI context; device-only vault stays in the browser.

**Current priority:** secure `vault_request` / Onaylar. **Future (not building yet):** [Universal Human Gateway](docs/roadmap/universal-human-gateway.md) — builds on Card/Capability, vault approval, MCP, audit, Control Center.

## Develop

* Run `mix setup` then `mix phx.server` (or `iex -S mix phx.server`)
* Visit [`localhost:4000`](http://localhost:4000) or production [`notingen.com`](https://notingen.com)
* Before finishing changes: `mix precommit`

## MCP (AI tools)

Authenticated JSON-RPC at `POST /mcp` with `Authorization: Bearer <api_token>`. Tools include `card_*`, `note_save`, `bookmark_save`, `task_create`/`task_complete`, `reminder_create`, `memory_save`/`memory_recall`, `vault_request` (approval only), `provider_list`, `capability_list`. See `docs/UNIVERSAL_WORKSPACE.md`.
