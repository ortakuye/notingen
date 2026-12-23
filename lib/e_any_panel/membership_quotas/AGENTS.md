# Domain — membership quotas

## Purpose
Track remaining Cursor, ChatGPT, and Google Antigravity membership quota and reset times. Keep developer API billing out of this meter.

## Ownership
- `EAnyPanel.MembershipQuotas` + windows/provider status
- Official CLI adapter: `MembershipQuotas.AntigravityCli`
- UI: `MembershipQuotasLive` at `/admin/notingen/kotalar`

## Local Contracts
- Store a remaining value only from manual entry or a successful official Antigravity CLI read
- Cursor and ChatGPT personal membership quota have no supported public API; mark unsupported
- Never treat OpenAI API rate limits, Cursor Admin/Cloud Agents usage, or Gemini API keys as membership quota
- Failed refresh keeps the previous value; do not invent a replacement
- No passwords, cookies, session tokens, or API keys in rows, logs, or UI
- Do not install provider CLIs from the app

## Work Guidance
- Keep Notes home free of quota chrome
- Approaching included-usage resets may surface on Gelen
- Manual update stays available for every window

## Verification
- `mix test test/e_any_panel/membership_quotas_test.exs test/e_any_panel_web/membership_quotas_live_test.exs`

## Child DOX Index
- (none)
