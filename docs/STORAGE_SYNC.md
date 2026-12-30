# Storage and sync

**Owner:** `lib/e_any_panel/notes/` · ADR 004 · ROADMAP Faz 3 / V2  
**Status:** Partial — MdNotes server/desktop/mobile/GitHub; Drive/OneDrive/P2P Later

## Contracts

- Multi-target Markdown; if `server` target off, body not stored in DB.
- Devices hold selected copies; NOTINGEN (or explicit file root) is SSOT per target policy.
- No silent overwrite of OneNote / hub / DURUM; import on-demand with conflicts listed.
- PWA: network-only for auth/notes; never cache secrets.
- Hub notes stay in encrypted DB. Optional MD copy is off until the owner turns it on.
- When MD copy is on, the server writes `NOTINGEN_FILES_DIR/user-<id>/notlar/.../*.md` and DOX `AGENTS.md` contracts. Laptop copy uses a user-picked folder.
- Password blocks and vault secrets never enter the MD copy.
- MD copy runs only after a successful note save. A stale revision conflict leaves the file unchanged. A disk write error does not roll back the note.
