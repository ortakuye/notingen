# Docs

## Purpose
Durable product/architecture contracts for humans and agents (not diary).

## Ownership
- Product/architecture markdown under `docs/`
- Roadmap acceptance lives in `ROADMAP.md`; ADRs in `adr/`

## Local Contracts
- Prefer ADRs for durable decisions; update nearest ADR when contracts change
- `ROADMAP.md` is the single priority index (Now/Next/Later)
- Do not invent paid services or irreversible migrations in docs without owner ask

## Work Guidance
- Keep Turkish summaries where İlker-facing; English OK for ADR body
- Link code owners by path, not vague “the backend”

## Verification
- Doc-only changes: no mix required; if contracts affect code, run related tests

## Child DOX Index
- `PRODUCT_VISION.md` — canonical product north star
- `EXPENSE_MANAGEMENT.md` · `AI_WORKSPACE.md` · `STORAGE_SYNC.md` · `CALENDAR.md` · `ACCESS_MANAGEMENT.md`
- `ERP_INTEGRATIONS.md` · `SAP_INTEGRATION.md` · `LRP_INTEGRATION.md` (prep only; no live ERP)
- `adr/` — 004 markdown, 005 calendar, 006 SSOT/AI, 007 Elixir+Rust shells
- `CLI.md` — Rust `notingen` terminal client
- `bots-mcp-cli.md` — bots use MCP, CLI, REST, Skill
- `DOMAINLER.md` — domain as a note variant, vault link, public checks, import
- `NODEINGEN_CAPABILITIES.md` — opt-in modules, guest signatures, ERP webhook, hash anchors, Gelişim Yolu
- `SKILL_PATH.md` — pack engine, Futbol MVP, note-simple UX, group notebook, activity submissions; açıkken ana menüde Futbol / Fitness
- `self-host-and-module-isolation.md` — tam self-host, modül bazlı hibrit kurulum, düğüm sağlık ucu
- `AKIS.md` — optional Akış, RSS, universal pin, Ortak Akış
- `roadmap/` — Human Gateway (Later)
- `briefs/` — sürümlü TR brifler (v1.0 silinmez); `NOTINGEN-VIZYON-SSOT-AI-v1.1.md`, `NOTINGEN-MASRAF-HAKEDIS-v1.0.md`
- `../native/AGENTS.md` — Rust CLI / future Tauri
