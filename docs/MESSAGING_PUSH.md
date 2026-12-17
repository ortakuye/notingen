# Capacitor / FCM push (prepared, not enabled)

In-app + browser `Notification` API are live in `ChatThread`.

Capacitor FCM wiring is **documented only** until Ilker approves a paid push service:

1. Add `@capacitor/push-notifications` to the Android shell.
2. Register device token after login; POST to a future `/api/devices` endpoint (not shipped).
3. Server: store tokens per user; on `broadcast_inbox` also enqueue FCM data messages when the user is offline and the conversation is not muted.
4. Do **not** put vault secrets, passwords, or note bodies in push payloads — title + short preview only.

No FCM/APNs credentials are committed. Enable only with explicit approval.
