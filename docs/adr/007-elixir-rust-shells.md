# ADR 007 — Elixir SSOT + Rust shells (desktop, CLI, mobile path)

Status: Accepted  
Date: 2026-12-17  
Related: `ARCHITECTURE.md`, `CLI.md`, `PRODUCT_VISION.md`

## Context

Owner preference: advance projects with **Elixir and/or Rust** wherever practical. NOTINGEN UI is Phoenix LiveView; Android already uses Capacitor. Need desktop, optional browser capture, and terminal access without rewriting the product in JS frameworks.

## Decision

1. **SSOT & domain:** Elixir (Phoenix, MCP, `/api`, Hub, expenses later).
2. **Desktop:** Tauri 2 (Rust) wrapping LiveView URL; native bridges for files/tray/updater.
3. **CLI:** Rust binary `notingen` (`native/notingen-cli`) → HTTPS `/api` (and later MCP).
4. **Mobile now:** Capacitor Android stays; **mobile later:** evaluate Tauri Mobile once desktop Rust plugins mature (not blocking).
5. **Chrome extension:** optional thin MV3 JS → same API; not required for bookmark/note if CLI/desktop clipboard flow is enough. Classic Chrome Apps are dead.
6. **Avoid:** Electron as default, Flutter/RN UI rewrite, putting business rules in the extension.

## Consequences

- One mental model across products: Elixir core, Rust at the edge.
- CLI ships earlier than Tauri (smaller surface).
- Capacitor remains the pragmatic Android path until Tauri Mobile DX matches needs (push, share, autofill).
