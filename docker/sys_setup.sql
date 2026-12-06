-- ============================================================================
-- docker/sys_setup.sql - SYS part of the local install (idempotent).
--   @docker/sys_setup.sql <apex_admin_pw>
-- Grants and network ACLs the app needs, and the APEX workspace CENTRAL with
-- the workspace admin CENTRAL_ADMIN. Run after the LIB migrations (which
-- create the CENTRAL schema).
-- ============================================================================
set verify off define on serveroutput on
whenever sqlerror exit failure

grant execute on sys.dbms_crypto to central;
grant execute on sys.utl_http to central;
grant create job, create materialized view to central;

-- password4j (Argon2, lib_crypto) registers a JVM shutdown hook on first use
begin
  dbms_java.grant_permission('CENTRAL', 'SYS:java.lang.RuntimePermission', 'shutdownHooks', '');
end;
/

-- outbound HTTPS: LLM (Groq), breach check (HIBP), road routing (OSRM)
begin
  for h in (select column_value as host
              from table(sys.odcivarchar2list(
                     'api.groq.com', 'api.pwnedpasswords.com', 'router.project-osrm.org'))) loop
    dbms_network_acl_admin.append_host_ace(
      host       => h.host,   -- no port range: 'resolve' does not accept one
      ace        => xs$ace_type(privilege_list => xs$name_list('connect', 'resolve', 'http'),
                                principal_name => 'CENTRAL',
                                principal_type => xs_acl.ptype_db));
  end loop;
end;
/
commit;

declare
  l_ws number;
begin
  begin
    l_ws := apex_util.find_security_group_id(p_workspace => 'CENTRAL');
  exception when others then l_ws := null;
  end;
  if l_ws is null or l_ws = 0 then
    apex_instance_admin.add_workspace(p_workspace => 'CENTRAL', p_primary_schema => 'CENTRAL');
    dbms_output.put_line('Workspace CENTRAL created.');
  end if;
  apex_util.set_workspace(p_workspace => 'CENTRAL');
  if apex_util.get_user_id('CENTRAL_ADMIN') is null then
    apex_util.create_user(
      p_user_name                    => 'CENTRAL_ADMIN',
      p_web_password                 => '&1',
      p_developer_privs              => 'ADMIN:CREATE:DATA_LOADER:EDIT:HELP:MONITOR:SQL',
      p_default_schema               => 'CENTRAL',
      p_change_password_on_first_use => 'N');
    dbms_output.put_line('Workspace admin CENTRAL_ADMIN created.');
  end if;
  commit;
end;
/
