-- Per-installation secrets (never stored in the repository).
-- The ALTCHA HMAC key is generated randomly on first use, so every
-- installation gets its own key and reinstalling rotates it.
begin
  execute immediate q'[
    create table ai_app_secrets (
      secret_name   varchar2(64) not null,
      secret_value  varchar2(200) not null,
      created_date  date default sysdate not null,
      constraint ai_app_secrets_pk primary key (secret_name)
    )]';
exception
  when others then
    if sqlcode != -955 then raise; end if;  -- table already exists
end;
/

create or replace function ai_app_secret(p_name in varchar2) return varchar2
is
  pragma autonomous_transaction;
  l_value ai_app_secrets.secret_value%type;
begin
  begin
    select secret_value into l_value
      from ai_app_secrets
     where secret_name = p_name;
  exception
    when no_data_found then
      l_value := lower(rawtohex(dbms_crypto.randombytes(32)));
      begin
        insert into ai_app_secrets (secret_name, secret_value)
        values (p_name, l_value);
      exception
        when dup_val_on_index then  -- a concurrent session created it first
          select secret_value into l_value
            from ai_app_secrets
           where secret_name = p_name;
      end;
  end;
  commit;
  return l_value;
end ai_app_secret;
/
