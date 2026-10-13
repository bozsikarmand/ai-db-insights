declare
  l_cols  integer;
  l_dtype varchar2(30);
begin
  select count(*) into l_cols
    from user_tab_columns
   where table_name = 'QUERY_LOG' and column_name = 'ID';

  if l_cols = 0 then
    execute immediate q'[create table query_log (
      id            number generated always as identity primary key,
      asked_on      timestamp default systimestamp,
      asked_by      varchar2(100),
      question      varchar2(500),
      sql_text      varchar2(4000),
      result_source varchar2(100),
      row_count     number
    )]';
  else
    -- add asked_by if missing
    select count(*) into l_cols
      from user_tab_columns
     where table_name = 'QUERY_LOG' and column_name = 'ASKED_BY';
    if l_cols = 0 then
      execute immediate 'alter table query_log add (asked_by varchar2(100))';
    end if;

    -- convert asked_on DATE to TIMESTAMP if needed
    select data_type into l_dtype
      from user_tab_columns
     where table_name = 'QUERY_LOG' and column_name = 'ASKED_ON';
    if l_dtype = 'DATE' then
      execute immediate 'alter table query_log add (asked_on_ts timestamp default systimestamp)';
      execute immediate 'update query_log set asked_on_ts = asked_on';
      execute immediate 'alter table query_log drop column asked_on';
      execute immediate 'alter table query_log rename column asked_on_ts to asked_on';
    end if;
  end if;
exception
  when others then null;
end;
/