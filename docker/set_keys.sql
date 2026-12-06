-- docker/set_keys.sql - optional Groq key from .env (run as CENTRAL).
-- Without a key "Ask the Data" uses the deterministic keyword fallback.
-- The key value is never printed.
set verify off define on serveroutput on feedback off
declare
  l_groq varchar2(400) := trim('&1');
begin
  if l_groq is not null then
    apex_util.set_workspace(p_workspace => 'CENTRAL');
    apex_credential.set_persistent_credentials(
      p_credential_static_id => 'credentials-for-groq',
      p_key   => 'Authorization',
      p_value => 'Bearer ' || l_groq);
    commit;
    dbms_output.put_line('Groq credential set.');
  else
    dbms_output.put_line('GROQ_API_KEY not set: Ask the Data uses the keyword fallback (optional).');
  end if;
end;
/
