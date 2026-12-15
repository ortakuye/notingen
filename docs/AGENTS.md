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
- `adr/` — architecture decision records (004 markdown storage, 005 calendar dates)
- `roadmap/` — Human Gateway and long-horizon visions (Later; do not implement early)
- `briefs/` — sürümlü ajan brifleri, değerlendirmeler, IA/görünüm sözleşmeleri (v1.0 silinmez; revizyon v1.1+)
