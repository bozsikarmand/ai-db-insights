-- RBAC seed: permissions, roles, mappings, demo users, tenant, settings,
-- email template. Idempotent: every block guards on existence.
declare
  l_tenant number;
  l_admin  number;
  l_viewer number;
  l_analyst number;
  l_perm_admin number;
  l_perm_ask number;
  l_perm_lab number;
  l_demo number;
  l_viewer_user number;
  l_tpl number;
  procedure ins_perm(p_name varchar2, p_label varchar2) is
  begin
    insert into lib_permissions (name, display_name, module, guard_name)
    select p_name, p_label, 'ai-db-insights', p_name from dual
     where not exists (select 1 from lib_permissions where name = p_name)
    returning id into l_perm_admin;
  exception when others then
    select id into l_perm_admin from lib_permissions where name = p_name;
  end;
begin
  -- tenant
  select id into l_tenant from lib_tenants where slug = 'demo-corp';
exception when no_data_found then
  begin
    l_tenant := lib_tenant_pkg.create_tenant('Demo Corp', 'demo-corp');
  exception when others then
    insert into lib_tenants (name, slug, is_active)
    values ('Demo Corp', 'demo-corp', 1)
    returning id into l_tenant;
  end;
  commit;
end;
/
declare
  l_tenant number;
begin
  select id into l_tenant from lib_tenants where slug = 'demo-corp';
  lib_settings_pkg.set_setting(l_tenant, 'dashboard.subtitle',
    'Sales analytics on the CENTRAL sample datasets - powered by the LIB package library');
  lib_settings_pkg.set_setting(l_tenant, 'reports.recipient', 'demo@ai-db-insights.dev');
end;
/
declare
  l_admin number; l_analyst number; l_viewer number;
  procedure ins_role(p_name varchar2, p_label varchar2, p_id out number) is
  begin
    select id into p_id from lib_roles where name = p_name;
  exception when no_data_found then
    insert into lib_roles (name, display_name, guard_name)
    values (p_name, p_label, p_name) returning id into p_id;
  end;
begin
  ins_role('admin',  'Administrator', l_admin);
  ins_role('analyst','Analyst',       l_analyst);
  ins_role('viewer', 'Viewer',        l_viewer);
end;
/
declare
  l_admin number; l_analyst number; l_viewer number;
  l_perm  number;
  procedure map(p_role varchar2, p_perm varchar2) is
  begin
    insert into lib_role_permissions (role_id, permission_id)
    select r.id, p.id from lib_roles r, lib_permissions p
     where r.name = p_role and p.name = p_perm
       and not exists (select 1 from lib_role_permissions rp
                        where rp.role_id = r.id and rp.permission_id = p.id);
  end;
begin
  select id into l_admin from lib_roles where name = 'admin';
  insert into lib_permissions (name, display_name, module, guard_name)
    select 'admin.access', 'Access administration', 'admin', 'admin.access' from dual
     where not exists (select 1 from lib_permissions where name = 'admin.access');
  insert into lib_permissions (name, display_name, module, guard_name)
    select 'ask.use', 'Ask the Data', 'app', 'ask.use' from dual
     where not exists (select 1 from lib_permissions where name = 'ask.use');
  insert into lib_permissions (name, display_name, module, guard_name)
    select 'lab.use', 'Security Lab', 'app', 'lab.use' from dual
     where not exists (select 1 from lib_permissions where name = 'lab.use');
  map('admin', 'admin.access'); map('admin', 'ask.use'); map('admin', 'lab.use');
  map('analyst', 'ask.use'); map('analyst', 'lab.use');
  map('viewer', 'ask.use');
end;
/
declare
  l_viewer number; l_demo number;
begin
  select id into l_demo from lib_users where email_address = 'demo@ai-db-insights.dev';
  insert into lib_user_roles (user_id, role_id)
    select l_demo, id from lib_roles where name = 'admin'
     and not exists (select 1 from lib_user_roles where user_id = l_demo);
  -- second demo user: viewer (sees no Admin menu)
  select id into l_viewer from lib_users where email_address = 'viewer@ai-db-insights.dev';
exception when no_data_found then
  insert into lib_users (email_address, password, first_name, last_name)
  values ('viewer@ai-db-insights.dev', lib_crypto_pkg.hash('CHANGE_ME_BEFORE_INSTALL'),
          'View', 'Only') returning id into l_viewer;
end;
/
declare
  l_viewer number;
begin
  select id into l_viewer from lib_users where email_address = 'viewer@ai-db-insights.dev';
  insert into lib_user_roles (user_id, role_id)
    select l_viewer, id from lib_roles where name = 'viewer'
     and not exists (select 1 from lib_user_roles ur
                      where ur.user_id = l_viewer and ur.role_id = lib_roles.id);
end;
/
declare
  l_tpl number;
begin
  select id into l_tpl from lib_email_templates where name = 'sales-report';
exception when no_data_found then
  insert into lib_email_templates
    (tenant_id, module, name, subject, body, variables, status, is_system, system_key, locale)
  values
    (null, 'reports', 'sales-report',
     'Your AI Database Insights report',
     'Hello {{first_name}},' || chr(10) || chr(10) ||
     'Here is your requested sales summary:' || chr(10) ||
     '- Total revenue: {{revenue}}' || chr(10) ||
     '- Orders: {{orders}}' || chr(10) ||
     '- Customers: {{customers}}' || chr(10) || chr(10) ||
     'Generated by the LIB mail + template packages ({{raw_generated_at}}).',
     '["first_name","revenue","orders","customers","generated_at"]',
     'active', 0, null, 'en');
end;
/
-- minimal GeoIP dataset so lib_geoip_pkg answers for demo IPs
merge into lib_geoip_locations g using (select 1 geoname_id from dual) s
on (g.geoname_id = s.geoname_id) when not matched then
insert (geoname_id, locale_code, continent_code, continent_name, country_iso_code,
        country_name, city_name, time_zone)
values (1, 'en', 'EU', 'Europe', 'HU', 'Hungary', 'Budapest', 'Europe/Budapest');
merge into lib_geoip_blocks_v4 b using (select 1 start_ip, 4294967295 end_ip from dual) s
on (b.start_ip = s.start_ip) when not matched then
insert (network, start_ip, end_ip, geoname_id)
values ('0.0.0.0/0', 1, 4294967295, 1);
commit;