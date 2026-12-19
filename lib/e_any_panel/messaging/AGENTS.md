# Domain — messaging

## Purpose
WhatsApp-simple / Discord-fast Elixir messaging; also the **primary surface for human approvals** (vault_request cards).

## Ownership
- `Conversation`, `Member`, `Message`, `Messaging` context + PubSub topics
- Live UI owned by `lib/e_any_panel_web/` (`MessagesLive`)

## Local Contracts
- Kinds: `direct` | `group`
- `send_card_message/3`: body is human-readable, never secrets; may set `attachment_type` / `attachment_id`
- Approval cards: `attachment_type == "vault_request"`; thread UI is interactive (quorum, PIN, approve/reject)
- Unread/presence/receipts stay intact when adding card types

## Work Guidance
- Reuse `ensure_direct` / `ensure_group` for approval threads — do not invent parallel inboxes
- Broadcast on `msg:conv:*` and `msg:user:*` after inserts

## Verification
- `mix test test/e_any_panel/messaging_test.exs`
- `mix test test/e_any_panel_web/messages_live_test.exs`

## Child DOX Index
- (none)
