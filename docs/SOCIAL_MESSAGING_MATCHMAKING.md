# Social + Messaging + Matchmaking model

Privacy rule (hard): notes, lists, links, files, prices and similar personal
items are **private by default** and stay private until the owner explicitly
shares that single item. Existing rows are private. Passwords have **no**
visibility and can never be shared.

## Shared concepts

| Concept | Table(s) | Notes |
| --- | --- | --- |
| User | `users` | Existing panel accounts |
| Personal note | `hub_entries` (kind=note) | Body Cloak-encrypted; `visibility` default `private` |
| Share grant | `item_shares` | Per-item explicit share: target audience + optional public slug |
| Conversation | `conversations`, `conversation_members`, `messages` | Member-only; attachments reference shareable item ids, never passwords |
| Social post | `posts` | Created only from an explicit share of a note/list/link |
| Follow | `follows` | Follower graph for feed |
| Block/report | `user_blocks`, `reports` | Blocks hide content and block matchmaking/chat |
| Match profile | `match_profiles` | Separate offer/seek fields only; never copies note/password bodies |
| Match action | `match_actions` | like/pass/connect; mutual connect opens a conversation |

## Visibility

Allowed values on shareable items / posts: `private` | `followers` | `public`.

- Default and migration default: `private`
- Changing away from private requires an explicit confirm action in the UI and
  writes an `item_shares` / `posts` row with `shared_at`
- Unshare sets visibility back to `private`, deletes/closes public slug access
  immediately, and revokes feed visibility
- Passwords (`personal_passwords`, panel `secrets`) omit visibility; policy
  modules reject any share/post/attach/export-to-other-user path

## Authorization checklist

Every LiveView, controller, API and public URL that loads an item must call
`EAnyPanel.Privacy.authorize_read!/2` or `authorize_share!/2`. Non-owners reading
private items get 404/403. Matchmaking scorers may only read `match_profiles`.

## Device-only tier

`Sadece bu cihazda` items live in IndexedDB as AES-GCM ciphertext. The passphrase
never leaves the browser. LiveView events from the vault may send counts/ids only —
never plaintext bodies. Device-only items have no share/post/chat actions.
