#!/usr/bin/env bash
# ============================================================================
# run.sh - local Docker/Podman stack for reviewers (see README, Quick start).
#
#   ./run.sh up        start Oracle Free + ORDS; first run downloads and
#                      installs APEX 26.2 (15-30 min), later runs are fast
#   ./run.sh install   LIB library, CENTRAL schema, sample data, APEX
#                      workspace and app 104 (idempotent)
#   ./run.sh demo      reload the sample datasets, print demo logins
#   ./run.sh test      run the PL/SQL test suite
#   ./run.sh status    container status and app URL
#   ./run.sh sql       interactive SQLcl session as CENTRAL
#   ./run.sh down      stop containers (data is kept)
#   ./run.sh clean     stop containers and delete all volumes
#
# Settings come from .env (created from .env.example on first run, with
# random passwords). COMPOSE can override the compose command.
# ============================================================================
set -euo pipefail
cd "$(dirname "$0")"

if [[ -z "${COMPOSE:-}" ]]; then
  if docker compose version >/dev/null 2>&1; then COMPOSE="docker compose"
  elif podman compose version >/dev/null 2>&1; then COMPOSE="podman compose"
  elif command -v docker-compose >/dev/null 2>&1; then COMPOSE="docker-compose"
  else echo "ERROR: docker compose (or podman compose) is required." >&2; exit 1; fi
fi

randpw() { echo "Aidb$(LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 16)9"; }

ensure_env() {
  [[ -f .env ]] || { cp .env.example .env; echo "Created .env from .env.example"; }
  local var
  for var in ORACLE_PWD CENTRAL_PASSWORD LIB_PASSWORD LIB_LOG_PASSWORD APEX_ADMIN_PASSWORD DEMO_PASSWORD; do
    if ! grep -qE "^${var}=.+" .env; then
      sed -i "/^${var}=\$/d" .env
      echo "${var}=$(randpw)" >> .env
      echo "Generated ${var} in .env"
    fi
  done
  set -a; . ./.env; set +a
}

dc() { ${COMPOSE} "$@"; }
tool() { dc run --rm -T sqlcl "$@"; }

wait_ords() {
  local start=$SECONDS state
  echo "Waiting for ORDS/APEX (first start installs APEX: 15-30 min; 'docker logs -f aidb-ords' shows progress) ..."
  while :; do
    state=$(docker inspect -f '{{.State.Health.Status}}' aidb-ords 2>/dev/null || podman inspect -f '{{.State.Health.Status}}' aidb-ords 2>/dev/null || echo missing)
    case "${state}" in
      healthy) echo "ORDS is ready after $(( SECONDS - start ))s."; return 0 ;;
      unhealthy|missing) if ! dc ps --status running ords 2>/dev/null | grep -q aidb-ords; then
          echo "ERROR: the ORDS container is not running. Last log lines:" >&2
          dc logs --tail 40 ords >&2 || true; return 1; fi ;;
    esac
    sleep 20
  done
}

app_url() { echo "http://localhost:${ORDS_PORT:-8192}/ords/r/central/ai-db-insights/"; }

cmd="${1:-help}"; shift || true
case "${cmd}" in
  up)
    ensure_env
    dc up -d db apex-files sqlcl-files ords
    wait_ords
    echo "APEX is up: http://localhost:${ORDS_PORT:-8192}/ords/apex  (next: ./run.sh install)"
    ;;
  install)
    ensure_env
    tool docker/install.sh db
    echo "== Java classes (password4j/Argon2) via loadjava in the database container"
    dc exec -T -e CENTRAL_PASSWORD="${CENTRAL_PASSWORD}" db bash -s < docker/loadjava.sh
    tool docker/install.sh app
    echo "App: $(app_url)"
    ;;
  demo)
    ensure_env
    tool docker/sqlcl.sh central @db/sample-datasets.sql
    echo "App: $(app_url)"
    echo "Sign in as demo@ai-db-insights.dev (admin role) or viewer@ai-db-insights.dev,"
    echo "password = DEMO_PASSWORD in .env. App Builder: workspace CENTRAL, user CENTRAL_ADMIN,"
    echo "password = APEX_ADMIN_PASSWORD (http://localhost:${ORDS_PORT:-8192}/ords/apex)."
    ;;
  test)
    ensure_env
    tool docker/sqlcl.sh central @tests/run_tests.sql
    ;;
  sql)
    ensure_env
    dc run --rm sqlcl docker/sqlcl.sh "${1:-central}"
    ;;
  status)
    ensure_env
    dc ps
    echo "App: $(app_url)"
    ;;
  logs) ensure_env; dc logs --tail 100 "${@:-ords}" ;;
  down) ensure_env; dc down ;;
  clean) ensure_env; dc down -v ;;
  *) awk 'NR > 2 && /^# =+$/ { exit } NR > 2' "$0" | sed 's/^# \{0,1\}//'; [[ "${cmd}" == help ]] ;;
esac
