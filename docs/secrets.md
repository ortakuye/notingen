# E-ANY Secrets (Infisical Cloud)

## Status

The panel has a backend adapter for Infisical Cloud Universal Auth and DB migrations for metadata references/audit. Infisical credentials and project ID are NOT configured yet; no secret CRUD is exposed through the UI until the integration is completed and verified.

## Architecture

Browser → authenticated E-ANY Phoenix/LiveView backend → `EAnyPanel.SecretsService` → Infisical Cloud REST API v4. Secret values are not returned by metadata listing (`viewSecretValue=false`). Reveal is an explicit backend call. The E-ANY PostgreSQL database stores metadata references only for externally managed secrets; existing Cloak-encrypted local secrets remain for backward compatibility.

## Runtime configuration

Keep these only in the untracked deployment `.env`/secret manager, never Git:

- `INFISICAL_API_URL=https://us.infisical.com` (or the tenant's correct region)
- `INFISICAL_PROJECT_ID=<project UUID>`
- `INFISICAL_CLIENT_ID=<Universal Auth machine identity client ID>`
- `INFISICAL_CLIENT_SECRET=<Universal Auth client secret>`

Machine identity should have project-level access only to required environment(s) and secret paths. Prefer short-lived Universal Auth access tokens; the backend exchanges client ID/secret at `/api/v1/auth/universal-auth/login`.

## API adapter

`EAnyPanel.SecretsService` uses documented Infisical API v4 endpoints (`GET /api/v4/secrets`, `GET/POST/PATCH/DELETE /api/v4/secrets/{secretName}`). Calls use projectId, environment and secretPath. Metadata listing uses `viewSecretValue=false`. Do not log request bodies, response values, bearer tokens or client secrets.

## Migrations

`20261002000100_create_secret_audit_logs.exs` adds metadata-only audit records. `20261002000101_add_infisical_fields_to_secrets.exs` adds Infisical reference fields. Verify using `mix ecto.migrate` and PostgreSQL schema before deployment.

## Permissions and agents

Current adapter is backend-only; it does not yet implement agent identity authorization, READ/USE split, MCP tools, or the admin UI integration. Do not expose these endpoints until server-side policy checks and per-action audit are added.

## Health, backup, restore

A healthcheck method exists in the adapter. Add it to panel status UI after credentials are configured. Infisical Cloud manages its own persistence/backup; E-ANY metadata/audit live in `core-postgres` and follow its existing backup procedure. Test restore before treating this as production-ready.

## Security response

A machine token was pasted into chat during setup. Revoke/rotate it in Infisical before using this integration; use new Universal Auth credentials and inject them as runtime environment variables.
