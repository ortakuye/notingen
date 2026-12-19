# Storage and sync

**Owner:** `lib/e_any_panel/notes/` · ADR 004 · ROADMAP Faz 3 / V2  
**Status:** Partial — MdNotes server/desktop/mobile/GitHub; Drive/OneDrive/P2P Later

## Contracts

- Multi-target Markdown; if `server` target off, body not stored in DB.
- Devices hold selected copies; NOTINGEN (or explicit file root) is SSOT per target policy.
- No silent overwrite of OneNote / hub / DURUM; import on-demand with conflicts listed.
- PWA: network-only for auth/notes; never cache secrets.
