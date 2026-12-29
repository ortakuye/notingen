# NOTINGEN pull-only deployer

This package lets the live host `37.187.132.73` (`notingen.com`) deploy only after İlker taps **Onayla ve Canlıya Al** in NOTINGEN. The host polls HTTPS. Inbound SSH is not required for a deploy.

The deployer never receives a ticket until a registered admin session approves a request bound to one 40-character `commit_sha`. The ticket is HMAC-SHA256, single-use, and expires 15 minutes after approval.

## One-time install on 37.187.132.73

Do not put secrets in git, shell history files you commit, or this README.

1. Copy this folder to the host:

```bash
sudo mkdir -p /opt/notingen-deployer
sudo cp deployer.sh notingen-deployer.service /opt/notingen-deployer/
sudo chmod 750 /opt/notingen-deployer/deployer.sh
```

2. Create `/etc/notingen-deployer.env` with mode `600`. Fill values from the server secret store:

```bash
NOTINGEN_URL=https://notingen.com
NOTINGEN_DEPLOYER_TOKEN=
NOTINGEN_DEPLOY_GATE_SECRET=
DATABASE_URL=
DEPLOY_STACK_DIR=/mnt/data/stacks/e-any-panel
DEPLOY_WORKTREE=/mnt/data/stacks/e-any-panel-deploy
DEPLOY_BACKUP_DIR=/mnt/data/stacks/e-any-panel/tmp/deploy-backup
DEPLOY_IMAGE_NAME=e-any-panel
DEPLOY_CONTAINER=e-any-panel
DEPLOY_HEALTH_URL=https://notingen.com/login
POLL_INTERVAL=15
```

`NOTINGEN_DEPLOY_GATE_SECRET` must match the Phoenix app env of the same name. `NOTINGEN_DEPLOYER_TOKEN` must match `NOTINGEN_DEPLOYER_TOKEN` on the app. The Phoenix container also needs `NOTINGEN_DEPLOY_API_TOKEN` if bots will open requests without a personal `eany_` admin token.

3. Install the unit:

```bash
sudo cp /opt/notingen-deployer/notingen-deployer.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now notingen-deployer.service
sudo systemctl status notingen-deployer.service
```

4. Confirm the process only makes outbound HTTPS calls to `notingen.com`. Do not open a new inbound SSH port for deploys.

## What one claimed ticket does

Fixed steps only:

1. `pg_dump` gzip backup, then `gzip -t`
2. Tag the current running image as the rollback tag
3. Check out the exact approved `commit_sha` in the deploy worktree
4. `docker build`
5. Update compose and restart
6. `bin/e_any_panel eval "EAnyPanel.Release.migrate()"`
7. HTTP healthcheck; on failure, roll back to the previous image

Status is reported to `POST /api/deploy/requests/:id/report`.

## Dry-run from the phone

`/admin/notingen/deploy` can create a **Kuru deneme** request. Approving it records history. The claim endpoint skips `requested_by=deneme`, so a dry-run cannot restart production.

## Manual poll

```bash
sudo --preserve-env=NOTINGEN_URL,NOTINGEN_DEPLOYER_TOKEN,NOTINGEN_DEPLOY_GATE_SECRET \
  /opt/notingen-deployer/deployer.sh --once
```
