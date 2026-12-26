#!/usr/bin/env bash
# Pull-only NOTINGEN deployer. No inbound SSH. Polls the approval gate,
# verifies the HMAC ticket, then runs a fixed deploy sequence.
set -euo pipefail

NOTINGEN_URL="${NOTINGEN_URL:-https://notingen.com}"
POLL_INTERVAL="${POLL_INTERVAL:-15}"
STACK_DIR="${DEPLOY_STACK_DIR:-/mnt/data/stacks/e-any-panel}"
WORKTREE="${DEPLOY_WORKTREE:-/mnt/data/stacks/e-any-panel-deploy}"
BACKUP_DIR="${DEPLOY_BACKUP_DIR:-${STACK_DIR}/tmp/deploy-backup}"
IMAGE_NAME="${DEPLOY_IMAGE_NAME:-e-any-panel}"
CONTAINER_NAME="${DEPLOY_CONTAINER:-e-any-panel}"
COMPOSE_FILE="${DEPLOY_COMPOSE_FILE:-${STACK_DIR}/docker-compose.yml}"
HEALTH_URL="${DEPLOY_HEALTH_URL:-${NOTINGEN_URL}/login}"
HEALTH_RETRIES="${DEPLOY_HEALTH_RETRIES:-20}"
HEALTH_SLEEP="${DEPLOY_HEALTH_SLEEP:-3}"
PG_DUMP_CMD="${DEPLOY_PG_DUMP_CMD:-}"

log() {
  printf '%s %s\n' "$(date -u +'%Y-%m-%dT%H:%M:%SZ')" "$*"
}

need() {
  local name="$1"
  if [[ -z "${!name:-}" ]]; then
    log "missing required env ${name}"
    exit 1
  fi
}

need NOTINGEN_DEPLOYER_TOKEN
need NOTINGEN_DEPLOY_GATE_SECRET

auth_header() {
  printf 'Authorization: Bearer %s' "${NOTINGEN_DEPLOYER_TOKEN}"
}

api_post() {
  local path="$1"
  local body="$2"
  curl -sS -X POST "${NOTINGEN_URL}${path}" \
    -H "$(auth_header)" \
    -H "Content-Type: application/json" \
    -H "Accept: application/json" \
    --data "${body}"
}

report() {
  local id="$1"
  local status="$2"
  local backup_path="${3:-}"
  local rollback_image="${4:-}"
  local result_log="${5:-}"
  local payload
  payload="$(python3 - "$id" "$status" "$backup_path" "$rollback_image" "$result_log" <<'PY'
import json, sys
print(json.dumps({
  "status": sys.argv[2],
  "backup_path": sys.argv[3],
  "rollback_image": sys.argv[4],
  "result_log": sys.argv[5][:8000],
}))
PY
)"
  api_post "/api/deploy/requests/${id}/report" "${payload}" >/dev/null || true
}

b64url_decode() {
  python3 - "$1" <<'PY'
import base64, sys
s = sys.argv[1]
pad = "=" * ((4 - len(s) % 4) % 4)
sys.stdout.buffer.write(base64.urlsafe_b64decode(s + pad))
PY
}

verify_ticket() {
  local ticket="$1"
  local expected_sha="$2"
  python3 - "$ticket" "$expected_sha" "${NOTINGEN_DEPLOY_GATE_SECRET}" <<'PY'
import base64, hashlib, hmac, sys, time

ticket, expected_sha, secret = sys.argv[1], sys.argv[2].lower(), sys.argv[3]
parts = ticket.split(".")
if len(parts) != 3 or parts[0] != "v1":
    raise SystemExit("invalid ticket format")

def b64d(text):
    pad = "=" * ((4 - len(text) % 4) % 4)
    return base64.urlsafe_b64decode(text + pad)

payload = b64d(parts[1])
mac = b64d(parts[2])
expected_mac = hmac.new(secret.encode(), payload, hashlib.sha256).digest()
if not hmac.compare_digest(mac, expected_mac):
    raise SystemExit("bad ticket signature")

lines = payload.decode().split("\n")
if len(lines) != 6:
    raise SystemExit("invalid ticket payload")
_jti, _rid, sha, _branch, _app, exp = lines
if sha != expected_sha:
    raise SystemExit("ticket sha mismatch")
if int(exp) <= int(time.time()):
    raise SystemExit("ticket expired")
print("ok")
PY
}

claim() {
  local response http_code
  response="$(mktemp)"
  http_code="$(
    curl -sS -o "${response}" -w '%{http_code}' -X POST "${NOTINGEN_URL}/api/deploy/claim" \
      -H "$(auth_header)" \
      -H "Content-Type: application/json" \
      -H "Accept: application/json" \
      --data '{}'
  )"
  if [[ "${http_code}" == "404" ]]; then
    rm -f "${response}"
    return 1
  fi
  if [[ "${http_code}" != "200" ]]; then
    log "claim failed http=${http_code} body=$(tr '\n' ' ' < "${response}")"
    rm -f "${response}"
    return 1
  fi
  cat "${response}"
  rm -f "${response}"
}

json_field() {
  python3 - "$1" "$2" <<'PY'
import json, sys
data = json.loads(sys.argv[1])
print(data.get(sys.argv[2], "") or "")
PY
}

backup_db() {
  local stamp="$1"
  mkdir -p "${BACKUP_DIR}"
  chmod 700 "${BACKUP_DIR}" || true
  local path="${BACKUP_DIR}/before-${stamp}.sql.gz"
  if [[ -n "${PG_DUMP_CMD}" ]]; then
    bash -lc "${PG_DUMP_CMD}" | gzip -c > "${path}"
  elif [[ -n "${DATABASE_URL:-}" ]]; then
    pg_dump "${DATABASE_URL}" | gzip -c > "${path}"
  else
    log "DATABASE_URL or DEPLOY_PG_DUMP_CMD required for backup"
    return 1
  fi
  gzip -t "${path}"
  printf '%s' "${path}"
}

current_image() {
  docker inspect --format '{{.Config.Image}}' "${CONTAINER_NAME}" 2>/dev/null || true
}

healthcheck() {
  local i
  for i in $(seq 1 "${HEALTH_RETRIES}"); do
    if curl -fsS -o /dev/null -w '' --max-time 8 "${HEALTH_URL}"; then
      return 0
    fi
    sleep "${HEALTH_SLEEP}"
  done
  return 1
}

rollback() {
  local rollback_image="$1"
  if [[ -z "${rollback_image}" ]]; then
    log "no rollback image"
    return 1
  fi
  log "rolling back to ${rollback_image}"
  docker tag "${rollback_image}" "${IMAGE_NAME}:current" || true
  IMAGE_TAG="${rollback_image}" docker compose -f "${COMPOSE_FILE}" up -d --no-build --force-recreate
}

deploy_claimed() {
  local claim_json="$1"
  local request_id commit_sha branch ticket stamp backup_path rollback_tag new_tag running_image logbuf
  request_id="$(json_field "${claim_json}" request_id)"
  commit_sha="$(json_field "${claim_json}" commit_sha)"
  branch="$(json_field "${claim_json}" branch)"
  ticket="$(json_field "${claim_json}" ticket)"
  stamp="$(date -u +'%Y%m%dT%H%M%SZ')-${commit_sha:0:7}"
  logbuf=""

  append() { logbuf="${logbuf}$1"$'\n'; log "$1"; }

  if [[ ! "${commit_sha}" =~ ^[0-9a-f]{40}$ ]]; then
    report "${request_id}" "failed" "" "" "invalid commit_sha"
    return 1
  fi

  if ! verify_ticket "${ticket}" "${commit_sha}"; then
    report "${request_id}" "failed" "" "" "ticket verification failed"
    return 1
  fi

  report "${request_id}" "running" "" "" "started ${commit_sha}"

  if ! backup_path="$(backup_db "${stamp}")"; then
    report "${request_id}" "failed" "" "" "pg_dump or gzip -t failed"
    return 1
  fi
  append "backup ${backup_path}"

  running_image="$(current_image)"
  rollback_tag="${IMAGE_NAME}:before-${stamp}"
  if [[ -n "${running_image}" ]]; then
    docker tag "${running_image}" "${rollback_tag}"
    append "tagged rollback ${rollback_tag}"
  fi

  mkdir -p "${WORKTREE}"
  if [[ ! -d "${WORKTREE}/.git" ]]; then
    git clone --no-checkout "${STACK_DIR}" "${WORKTREE}"
  fi
  git -C "${WORKTREE}" fetch --all --tags --prune
  git -C "${WORKTREE}" checkout --force "${commit_sha}"
  local checked
  checked="$(git -C "${WORKTREE}" rev-parse HEAD)"
  if [[ "${checked}" != "${commit_sha}" ]]; then
    report "${request_id}" "failed" "${backup_path}" "${rollback_tag}" "checked out ${checked}, expected ${commit_sha}"
    return 1
  fi
  append "checked out ${commit_sha} from ${branch}"

  new_tag="${IMAGE_NAME}:${commit_sha:0:12}"
  docker build -t "${new_tag}" "${WORKTREE}"
  docker tag "${new_tag}" "${IMAGE_NAME}:current"
  append "built ${new_tag}"

  (
    cd "${STACK_DIR}"
    IMAGE_TAG="${new_tag}" docker compose -f "${COMPOSE_FILE}" up -d --no-build --force-recreate
  )
  append "compose restarted"

  docker exec "${CONTAINER_NAME}" bin/e_any_panel eval "EAnyPanel.Release.migrate()"
  append "migrated"

  if healthcheck; then
    report "${request_id}" "succeeded" "${backup_path}" "${rollback_tag}" "${logbuf}health ok"
    append "health ok"
    return 0
  fi

  append "healthcheck failed, rolling back"
  rollback "${rollback_tag}" || true
  report "${request_id}" "rolled_back" "${backup_path}" "${rollback_tag}" "${logbuf}health failed"
  return 1
}

loop_once() {
  local claim_json
  if claim_json="$(claim)"; then
    deploy_claimed "${claim_json}" || true
  fi
}

if [[ "${1:-}" == "--once" ]]; then
  loop_once
  exit 0
fi

log "notingen-deployer polling ${NOTINGEN_URL} every ${POLL_INTERVAL}s"
while true; do
  loop_once
  sleep "${POLL_INTERVAL}"
done
