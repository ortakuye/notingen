# notingen.com

## Purpose
Serve the public site and forward application traffic to Phoenix.

## Ownership
- Static pages and assets in html/, nginx.conf and docker-compose.yml.
- Phoenix owns authentication and the guest approval contract.

## Local Contracts
- Forward /g/:token to Phoenix for opt-in guest approvals. Never serve the landing page for guest links.
- Forward public blog paths, including `/<handle>.txt` and `/<handle>/<post>.md`, to Phoenix.
- Keep /api, /admin and LiveView traffic on the panel upstream.

## Work Guidance
- Back up the mounted configuration before reload. Do not use real approval links in smoke tests.

## Verification
- Run nginx -t inside notingen-site before reload.
- An invalid /g/ token shows the invalid-link page. The root still serves the public landing page.

## Child DOX Index
- None.
