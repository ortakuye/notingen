# Domain — node isolation

## Purpose
Runtime identity for this NOTINGEN process and per-user routing of modules to a company server or laptop.

## Ownership
- `EAnyPanel.Node`, `Node.ModuleRoute`, `Node.Probe`
- UI lives in `NodeIsolationLive`; HTTP in `NodeInfoController` + `ModuleGate`

## Local Contracts
- Defaults: `full` + `all`. Existing installs stay unchanged
- Public `/api/node/info` and `/healthz` never include secrets or user data
- Isolated / modular nodes serve only `NOTINGEN_ENABLED_MODULES`
- Remote probes allow LAN / laptop URLs; metadata hosts and credential URLs stay blocked
- Probe sends no cookies or tokens
- Notes home stays free of isolation chrome

## Work Guidance
- Keep module ids stable: `all`, `notes`, `onay`, `messages`, `passwords`, `activities`
- Isolation settings stay on the local node even when `all` is mapped remote

## Verification
- `mix test test/e_any_panel/node_test.exs test/e_any_panel_web/node_info_controller_test.exs test/e_any_panel_web/node_isolation_live_test.exs`

## Child DOX Index
- (none)
