# ADR 006 — NOTINGEN as SSOT and AI coordination center

Status: Accepted  
Date: 2026-12-16  
Updated: 2026-12-16 (expense/billing domain)  
Product brief: `docs/briefs/NOTINGEN-VIZYON-SSOT-AI-v1.1.md` (supersedes v1.0)  
Expense brief: `docs/briefs/NOTINGEN-MASRAF-HAKEDIS-v1.0.md`

## Context

NOTINGEN grew from notes + vault + activities into MCP approvals and multi-target Markdown. Without an explicit product contract, feature sprawl (social, matchmaking, shopping, price watch, chat) competes with the core job: keep İlker’s work memory and AI access under one controlled surface. For a multi-customer traveling consultant, **expense + billing (hakediş)** is part of that core, not a side module.

## Decision

1. **SSOT:** Customer/area facts, work status, decisions, expenses, receivables, and access policy live in NOTINGEN (structured records + DOX: `AGENTS.md` / `DURUM.md` / `KARARLAR.md`). Devices hold selected copies; providers are adapters, not the source of truth.
2. **AI coordination, not embedded mega-model:** External AIs (ChatGPT, Claude, Codex, …) work through MCP/Bağla with scoped tokens. Prefer **brokered timed operations** over revealing secrets into model context (`docs/NOTINGEN_MCP_VAULT.md`). Receipt OCR may propose fields; **never invent unread or ambiguous values**.
3. **Target IA:** five primary entries — Bugün · Alanlar · ＋ · Kasa · Ben. **Masraf** lives under ＋ and per-area Masraflar/Hakediş — no sixth primary tab. Freeze new work on messaging/social/matchmaking; keep code, fold UI under Daha / optional modules. WhatsApp expense intake = share sheet or authorized connector, not an in-app WhatsApp clone.
4. **Activity × expense × hakediş:** time spent, billable expenses, invoiced and collected amounts are linked per customer/period.
5. **Phasing:** V1 personal workspace (+ manual/photo expense) → V2 multi-device storage → V3 AI memory/tasks + OCR/MCP expenses → V4 vault ops matrix → V5 teams (expense approval) → V6 external ecosystems / SAP FI Later. Priority index remains `docs/ROADMAP.md`.

## Consequences

- Roadmap Now items must map to a V-phase; “nice to have” modules do not block V1–V4.
- New AI capabilities require approval/TTL/audit design before plaintext credentials.
- Expense duplicates across channels must be deduped; lifecycle and audit are mandatory.
- Universal Workspace / Human Gateway docs remain Later visions; this ADR is the near-term product north star.
- UI migration to five tabs is incremental; do not break existing Bugün / Notlar / Şifreler / Onaylar until Alanlar / ＋ / Ben have acceptance criteria.

## Non-goals (now)

Building an in-app LLM chat product, full ERP/FI suite, marketplace, or WhatsApp-class messenger.
