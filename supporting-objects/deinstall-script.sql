drop package ai_query_util;
begin
  execute immediate 'drop table query_log';
exception
  when others then null;
end;
/
drop function ai_app_secret;
begin
  execute immediate 'drop table ai_app_secrets';
exception
  when others then null;
end;
/
