drop package ai_query_util;
begin
  execute immediate 'drop table query_log';
exception
  when others then null;
end;
/
