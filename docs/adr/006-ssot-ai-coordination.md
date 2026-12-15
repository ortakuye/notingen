# ADR 006 — NOTINGEN as SSOT and AI coordination center

Status: Accepted  
Date: 2026-12-16  
Product brief: `docs/briefs/NOTINGEN-VIZYON-SSOT-AI-v1.0.md`

## Context

NOTINGEN grew from notes + vault + activities into MCP approvals and multi-target Markdown. Without an explicit product contract, feature sprawl (social, matchmaking, shopping, price watch, chat) competes with the core job: keep İlker’s work memory and AI access under one controlled surface.

## Decision

1. **SSOT:** Customer/area facts, work status, decisions, and access policy live in NOTINGEN (structured records + DOX: `AGENTS.md` / `DURUM.md` / `KARARLAR.md`). Devices hold selected copies; providers are adapters, not the source of truth.
2. **AI coordination, not embedded mega-model:** External AIs (ChatGPT, Claude, Codex, …) work through MCP/Bağla with scoped tokens. Prefer **brokered timed operations** over revealing secrets into model context (`docs/NOTINGEN_MCP_VAULT.md`).
3. **Target IA:** five primary entries — Bugün · Alanlar · ＋ · Kasa · Ben. Freeze new work on messaging/social/matchmaking; keep code, fold UI under Daha / optional modules.
4. **Phasing:** V1 personal workspace → V2 multi-device storage → V3 AI memory/tasks → V4 vault ops matrix → V5 teams → V6 external ecosystems. Priority index remains `docs/ROADMAP.md`.

## Consequences

- Roadmap Now items must map to a V-phase; “nice to have” modules do not block V1–V4.
- New AI capabilities require approval/TTL/audit design before plaintext credentials.
- Universal Workspace / Human Gateway docs remain Later visions; this ADR is the near-term product north star.
- UI migration to five tabs is incremental; do not break existing Bugün / Notlar / Şifreler / Onaylar until Alanlar / ＋ / Ben have acceptance criteria.

## Non-goals (now)

Building an in-app LLM chat product, ERP suite, marketplace, or WhatsApp-class messenger.
