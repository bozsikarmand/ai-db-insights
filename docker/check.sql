-- docker/check.sql - short post-install summary (run as CENTRAL).
set feedback off pagesize 100 linesize 200
column item format a40
column value format a20
select 'Invalid objects (CENTRAL)' as item, to_char(count(*)) as value from user_objects
 where status = 'INVALID' and object_type not like 'JAVA%'
union all
select 'Java class lib_crypto', max(status) from user_objects where object_name = 'lib_crypto' and object_type = 'JAVA CLASS'
union all
select 'APEX app 104 pages', to_char(count(*)) from apex_application_pages where application_id = 104
union all
select 'Demo users (lib_users)', to_char(count(*)) from lib_users
 where email_address in ('demo@ai-db-insights.dev', 'viewer@ai-db-insights.dev')
union all
select 'Orders (sample data)', to_char(count(*)) from orders;
prompt Invalid objects, if any:
select object_type, object_name from user_objects
 where status = 'INVALID' and object_type not like 'JAVA%' order by 1, 2;
