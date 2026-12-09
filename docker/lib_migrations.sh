#!/usr/bin/env bash
# Runs the vendored LIB migrations (db/lib/migration) as SYS. Applied files
# are recorded in SYSTEM.LIB_MIGRATIONS, so reruns only apply new ones (the
# migrations themselves are not written to be rerun). Substitution variables
# as in the original installer. Needs APEX installed (42_* reads APEX views).
set -euo pipefail
cd /work
S=docker/sqlcl.sh
applied=$($S sys "$(cat <<'EOSQL'
set heading off pagesize 0 feedback off
declare l number; begin
  select count(*) into l from dba_tables where owner = 'SYSTEM' and table_name = 'LIB_MIGRATIONS';
  if l = 0 then execute immediate 'create table system.lib_migrations (name varchar2(200) primary key, applied_at timestamp default systimestamp)'; end if;
end;
/
select 'APPLIED:' || name from system.lib_migrations;
EOSQL
)" | tr -d '\r' | sed -n 's/^APPLIED:\([^[:space:]]*\).*/\1/p')
# SQLcl pads the column to its width: keep only the name, or grep -x never matches
esc() { local v="${1//\'/\'\'}"; printf '%s' "${v//&/\\&}"; }
n=0
for f in $(ls db/lib/migration/*.sql | sort -V); do
  name=${f##*/}
  grep -qx "${name}" <<< "${applied}" && continue
  echo "-- ${name}"
  w=$(mktemp /tmp/mig-XXXXXX.sql)
  cat > "${w}" <<EOSQL
set escape on verify off feedback off serveroutput on size unlimited
define lib_password = '$(esc "${LIB_PASSWORD}")'
define lib_log_password = '$(esc "${LIB_LOG_PASSWORD}")'
define workspace_password = '$(esc "${CENTRAL_PASSWORD}")'
define workspace_schema = 'CENTRAL'
define container_name = 'FREEPDB1'
whenever sqlerror exit failure
@/work/${f}
set escape off
alter session set container = FREEPDB1;
insert into system.lib_migrations (name) values ('${name}');
commit;
EOSQL
  if ! $S sys @"${w}" > /tmp/mig.log 2>&1; then
    cat /tmp/mig.log; rm -f "${w}"
    echo "ERROR: migration ${name} failed" >&2; exit 1
  fi
  rm -f "${w}"; n=$((n + 1))
done
echo "LIB migrations: ${n} applied now, $(grep -c . <<< "${applied}" || true) earlier."
