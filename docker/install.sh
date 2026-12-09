#!/usr/bin/env bash
# ============================================================================
# docker/install.sh <db|app> - local install, run inside the sqlcl tool
# container by ./run.sh install (between the two phases run.sh loads the
# Java classes with loadjava in the database container).
#   db : LIB migrations (LIB, LIB_LOG, CENTRAL schemas), grants, ACLs, APEX
#        workspace CENTRAL
#   app: LIB packages into CENTRAL, sample datasets, app 104 import (its
#        supporting objects create the app tables and demo users), Groq key
# Idempotent: reruns reinstall code and the app; data is kept.
# ============================================================================
set -euo pipefail
cd /work
S=docker/sqlcl.sh
: "${CENTRAL_PASSWORD:?}" "${LIB_PASSWORD:?}" "${LIB_LOG_PASSWORD:?}" "${APEX_ADMIN_PASSWORD:?}" "${DEMO_PASSWORD:?}"
t0=$SECONDS
step() { echo; echo "== $* ($(( SECONDS - t0 ))s)"; }

case "${1:?usage: install.sh <db|app>}" in
db)
  step "1/2 LIB library migrations (db/lib/migration, as SYS)"
  docker/lib_migrations.sh
  step "2/2 Grants, network ACLs, APEX workspace CENTRAL"
  $S sys @docker/sys_setup.sql "\"${APEX_ADMIN_PASSWORD}\""
  ;;
app)
  step "1/6 LIB packages into CENTRAL (db/lib/pkgs)"
  {
    echo "set define off serveroutput on feedback off"
    echo "alter session set current_schema = CENTRAL;"
    for f in db/lib/pkgs/*.pks db/lib/pkgs/*.pkb; do echo "prompt ${f##*/}"; echo "@${f}"; done
    echo "exec dbms_utility.compile_schema(schema => 'CENTRAL', compile_all => false)"
  } > /tmp/lib_pkgs.sql
  $S sys @/tmp/lib_pkgs.sql | grep -E 'ORA-|PLS-|^Errors|Warning' || true

  step "2/6 Sample datasets (customers, stores, products, orders, projects, EMP/DEPT)"
  $S central @db/sample-datasets.sql | tail -14

  step "3/6 App 104 import (APEXlang)"
  rm -rf /tmp/app && mkdir -p /tmp/app
  cp -r application.apx page-groups.apx pages shared-components supporting-objects workspace-components deployments /tmp/app/
  mkdir -p /tmp/app/.apex && cp .apex/apexlang.json /tmp/app/.apex/
  # demo user passwords: install-time value from .env instead of the placeholder
  pw=${DEMO_PASSWORD//\'/\'\'}
  sed -i "s|CHANGE_ME_BEFORE_INSTALL|${pw//|/\\|}|g" /tmp/app/supporting-objects/install-scripts/*.sql
  $S central "apex import -input /tmp/app -id 104" | tee /tmp/import.log
  if grep -qiE 'Compile Errors|^ORA-|Error:' /tmp/import.log; then
    echo "ERROR: app import failed (see above)." >&2; exit 1
  fi

  step "4/6 Supporting objects (app tables, packages, demo users) in sequence order"
  # The APEXlang import registers the install scripts but does not run them.
  awk '/^installScript /{seq=""} /sequence:/{seq=$2} /contentFile:/{print seq, $2}' \
      supporting-objects/install-scripts.apx | sort -n | while read -r seq file; do
    echo "-- ${seq} ${file}"
    $S central "set define off serveroutput on feedback off
@/tmp/app/supporting-objects/install-scripts/${file}" 2>&1 \
      | grep -E 'ORA-|PLS-|SP2-|Errors' | grep -vE 'ORA-00955|ORA-01430|ORA-02260|ORA-02275|ORA-01408|ORA-00001' || true
  done
  $S central "exec dbms_utility.compile_schema(schema => user, compile_all => false)" >/dev/null

  step "4b Hungarian translation (seed, translate, publish)"
  $S central @db/translations/hu.sql

  step "5/6 Optional Groq key"
  $S central @docker/set_keys.sql "\"${GROQ_API_KEY:-}\""

  step "6/6 Check"
  $S central @docker/check.sql
  ;;
esac
echo "Done in $(( SECONDS - t0 ))s."
