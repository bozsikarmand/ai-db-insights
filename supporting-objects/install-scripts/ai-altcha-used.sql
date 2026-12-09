-- Replay protection for the ALTCHA item plug-in on the login page
-- (https://github.com/bozsikarmand/apex-altcha-plugin): each accepted
-- solution's signature is kept until its challenge expires.
begin
  execute immediate q'[
    create table altcha_used (
      signature  varchar2(64) not null,
      expires_at number       not null,
      used_at    timestamp    default systimestamp not null,
      constraint altcha_used_pk primary key (signature)
    )]';
exception
  when others then
    if sqlcode != -955 then raise; end if;  -- table already exists
end;
/

begin
  dbms_scheduler.create_job(
    job_name        => 'ALTCHA_USED_PURGE',
    job_type        => 'PLSQL_BLOCK',
    job_action      => q'[begin
                            delete from altcha_used
                             where expires_at < (cast(sys_extract_utc(systimestamp) as date) - date '1970-01-01') * 86400;
                            commit;
                          end;]',
    repeat_interval => 'FREQ=DAILY;BYHOUR=3',
    enabled         => true);
exception
  when others then
    if sqlcode != -27477 then raise; end if;  -- job already exists
end;
/
