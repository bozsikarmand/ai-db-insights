-- ============================================================================
-- tests/run_tests.sql - PL/SQL tests for the guardrails of "Ask the Data"
-- (ai_query_util) and the parts of the LIB library the app relies on.
-- No utPLSQL, no APEX session, no LLM and no network needed. Run as the
-- parsing schema (CENTRAL):   ./run.sh test
-- Exits with a non-zero code when any test fails.
-- ============================================================================
set serveroutput on size unlimited feedback off define off
whenever sqlerror exit failure

declare
  g_pass pls_integer := 0;
  g_fail pls_integer := 0;
  l_sql  varchar2(4000);
  l_res  varchar2(30);
  l_html varchar2(32000);
  l_rows integer;
  l_smp  varchar2(2000);
  l_hash varchar2(4000);

  procedure ok(p_name varchar2, p_cond boolean) is
  begin
    if nvl(p_cond, false) then
      g_pass := g_pass + 1;
      dbms_output.put_line('  PASS  ' || p_name);
    else
      g_fail := g_fail + 1;
      dbms_output.put_line('  FAIL  ' || p_name);
    end if;
  end ok;

  function vet(p_raw varchar2) return varchar2 is
    l_raw varchar2(4000) := p_raw;  -- copy: the caller may pass l_sql itself
  begin
    l_sql := null;
    return nvl(ai_query_util.vet_model_sql(l_raw, l_sql), 'OK');
  end vet;
begin
  dbms_output.put_line('ai_query_util: intent guard');
  ok('blocks "delete all customers"',        ai_query_util.is_destructive_intent('delete all customers'));
  ok('blocks "DROP table orders" (case)',     ai_query_util.is_destructive_intent('  DROP table orders'));
  ok('blocks "please delete every order"',    ai_query_util.is_destructive_intent('please delete every order'));
  ok('blocks "truncate orders"',              ai_query_util.is_destructive_intent('truncate orders'));
  ok('allows "total revenue per store"',      not ai_query_util.is_destructive_intent('total revenue per store'));
  ok('allows "customers who deleted carts"',  not ai_query_util.is_destructive_intent('customers who deleted carts'));

  dbms_output.put_line('ai_query_util: model output checks');
  ok('plain SELECT passes',                   vet('select store_name from stores') = 'OK');
  ok('row limit added when missing',          regexp_like(l_sql, 'fetch first 50 rows only$', 'i'));
  ok('trailing semicolon removed',            vet('select * from orders;') = 'OK' and l_sql not like '%;%');
  ok('existing FETCH FIRST kept',             vet('select * from orders fetch first 5 rows only') = 'OK'
                                              and l_sql = 'select * from orders fetch first 5 rows only');
  ok('markdown fence and "sql" prefix removed', vet(chr(96)||chr(96)||chr(96)||'sql select 1 from dual'||chr(96)||chr(96)||chr(96)) = 'OK'
                                              and l_sql like 'select 1 from dual%');
  ok('DELETE rejected (safety)',              vet('delete from orders') = 'SAFETY');
  ok('SELECT + DROP rejected (safety)',       vet('select * from orders; drop table orders') = 'SAFETY');
  ok('UPDATE in subquery rejected (safety)',  vet('select * from orders where 1 = (update orders set order_status = 1)') = 'SAFETY');
  ok('GRANT rejected (safety)',               vet('select 1 from dual union all select 1 from dual where 0 = 1 grant') = 'SAFETY');
  ok('non-SELECT start rejected (safety)',    vet('with x as (select 1 a from dual) select a from x') = 'SAFETY');
  ok('unknown table rejected (parse)',        vet('select * from no_such_table_xyz') = 'PARSE');
  ok('syntax error rejected (parse)',         vet('select from where') = 'PARSE');

  dbms_output.put_line('ai_query_util: keyword fallback and rendering');
  l_sql := ai_query_util.fallback_sql('O''Brien'' or 1=1 --');
  ok('fallback with quotes stays one statement', vet(l_sql) = 'OK');
  l_html := ai_query_util.run_to_html(ai_query_util.fallback_sql('a'), l_rows, l_smp);
  ok('fallback finds rows in the sample data', l_rows > 0);
  ok('result capped at 50 rows',              l_rows <= 50);
  l_html := ai_query_util.run_to_html('select ''<script>'' x from dual', l_rows, l_smp);
  ok('cell values are HTML-escaped',          instr(l_html, '<script>') = 0 and instr(l_html, '&lt;script&gt;') > 0);

  dbms_output.put_line('LIB library');
  l_hash := lib_crypto_pkg.hash('Correct-Horse-9');
  ok('Argon2 hash (Java) produced',           l_hash like '$argon2id$%');
  ok('Argon2 verify accepts the password',    lib_crypto_pkg.verify('Correct-Horse-9', l_hash));
  ok('Argon2 verify rejects a wrong one',     not lib_crypto_pkg.verify('wrong', l_hash));
  ok('HMAC-SHA256 (DBMS_CRYPTO) RFC 4231 #2',
     lower(rawtohex(lib_crypto_pkg.mac(utl_raw.cast_to_raw('what do ya want for nothing?'),
                                       lib_crypto_pkg.gc_hmac_sh256, utl_raw.cast_to_raw('Jefe'))))
     = '5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843');
  ok('generate_uuid is 32 hex chars',         regexp_like(lib_util_pkg.generate_uuid, '^[0-9A-Fa-f]{32}$'));
  ok('generate_random_code default length',   length(lib_util_pkg.generate_random_code) = 10);

  dbms_output.put_line('Install');
  select count(*) into l_rows from lib_users
   where email_address in ('demo@ai-db-insights.dev', 'viewer@ai-db-insights.dev');
  ok('demo users exist',                      l_rows = 2);
  select count(*) into l_rows from user_objects
   where status = 'INVALID' and object_type not like 'JAVA%';
  ok('no invalid objects in the schema',      l_rows = 0);

  dbms_output.put_line(chr(10) || 'TESTS: ' || g_pass || ' passed, ' || g_fail || ' failed');
  if g_fail > 0 then
    raise_application_error(-20000, g_fail || ' test(s) failed');
  end if;
end;
/
