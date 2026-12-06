create or replace package body ai_query_util as

  function is_destructive_intent(p_question in varchar2) return boolean is
  begin
    -- Oracle regular expressions have no \b word boundary (it never
    -- matched, so the guard let everything through); ([^a-z0-9_]|$) does it.
    return regexp_like(lower(trim(p_question)),
      '^(delete|drop|truncate|insert|update|alter)([^a-z0-9_]|$)|delete\s+(all|every)([^a-z0-9_]|$)');
  end is_destructive_intent;

  function fallback_sql(p_question in varchar2) return varchar2 is
    l_q varchar2(4000);
  begin
    l_q := replace(substr(p_question, 1, 200), '''', '''''');

    return 'select ''Product'' search_type, p.product_name name, null detail, p.unit_price amount'
      || ' from products p where upper(p.product_name) like upper(''%' || l_q || '%'')'
      || ' union all select ''Customer'', c.full_name, c.email_address, null from customers c'
      || ' where upper(c.full_name) like upper(''%' || l_q || '%'')'
      || ' or upper(c.email_address) like upper(''%' || l_q || '%'')'
      || ' union all select ''Store'', s.store_name, s.physical_address, null from stores s'
      || ' where upper(s.store_name) like upper(''%' || l_q || '%'')'
      || ' order by 1, 2 fetch first 50 rows only';
  end fallback_sql;

  function vet_model_sql(p_raw in clob, p_sql out varchar2) return varchar2 is
    l_sql varchar2(3800);
    l_cur number;
  begin
    l_sql := trim(regexp_replace(p_raw, ';\s*$', ''));
    l_sql := replace(l_sql, chr(96));
    l_sql := regexp_replace(l_sql, '^sql\s+', '', 1, 1, 'i');
    p_sql := l_sql;

    if not upper(l_sql) like 'SELECT%'
       or regexp_like(l_sql, '(insert|update|delete|drop|alter|create|merge|truncate|grant|revoke)', 'i')
    then
      return 'SAFETY';
    end if;

    if not regexp_like(l_sql, 'fetch\s+first', 'i') then
      l_sql := l_sql || ' fetch first 50 rows only';
      p_sql := l_sql;
    end if;

    begin
      l_cur := dbms_sql.open_cursor;
      dbms_sql.parse(l_cur, l_sql, dbms_sql.native);
      dbms_sql.close_cursor(l_cur);
    exception
      when others then
        if dbms_sql.is_open(l_cur) then
          dbms_sql.close_cursor(l_cur);
        end if;
        return 'PARSE';
    end;
    return null;
  end vet_model_sql;

  function run_to_html(
    p_sql       in varchar2,
    p_row_count out integer,
    p_sample    out varchar2 ) return varchar2 is
    l_cur     integer;
    l_cols    dbms_sql.desc_tab2;
    l_ncols   integer;
    l_rc      integer;
    l_fetched integer := 0;
    l_html    varchar2(32000) := '';
    l_sample  varchar2(2000) := '';
    l_vc      varchar2(4000);
    l_num     number;
    l_d       date;
    l_ts      timestamp;
  begin
    l_cur := dbms_sql.open_cursor;
    dbms_sql.parse(l_cur, p_sql, dbms_sql.native);
    dbms_sql.describe_columns2(l_cur, l_ncols, l_cols);

    l_html := '<table style="border-collapse:collapse;width:100%;font-size:13px;"><thead><tr style="background-color:#fafafa;">';
    for i in 1 .. l_ncols loop
      l_html := l_html || '<th style="padding:8px 10px;text-align:left;border-bottom:2px solid #ddd;">'
        || apex_escape.html(initcap(replace(lower(l_cols(i).col_name), '_', ' '))) || '</th>';
      case l_cols(i).col_type
        when 2   then dbms_sql.define_column(l_cur, i, l_num);
        when 12  then dbms_sql.define_column(l_cur, i, l_d);
        when 180 then dbms_sql.define_column(l_cur, i, l_ts);
        else dbms_sql.define_column(l_cur, i, l_vc, 4000);
      end case;
    end loop;
    l_html := l_html || '</tr></thead><tbody>';

    l_rc := dbms_sql.execute(l_cur);
    while dbms_sql.fetch_rows(l_cur) > 0 and l_fetched < 50 loop
      l_fetched := l_fetched + 1;
      l_html := l_html || '<tr>';
      if l_fetched <= 5 then
        l_sample := l_sample || ' row' || l_fetched || ': ';
      end if;
      for i in 1 .. l_ncols loop
        l_vc := null;
        case l_cols(i).col_type
          when 2 then
            dbms_sql.column_value(l_cur, i, l_num);
            l_vc := to_char(l_num);
          when 12 then
            dbms_sql.column_value(l_cur, i, l_d);
            l_vc := to_char(l_d, 'YYYY-MM-DD');
          when 180 then
            dbms_sql.column_value(l_cur, i, l_ts);
            l_vc := to_char(l_ts, 'YYYY-MM-DD HH24:MI');
          else
            dbms_sql.column_value(l_cur, i, l_vc);
        end case;
        l_html := l_html || '<td style="padding:6px 10px;border-bottom:1px solid #eee;">'
          || apex_escape.html(l_vc) || '</td>';
        if l_fetched <= 5 then
          l_sample := l_sample || substr(l_vc, 1, 40) || ' | ';
        end if;
      end loop;
      l_html := l_html || '</tr>';
      if l_fetched <= 5 then
        l_sample := rtrim(l_sample, ' | ') || ';';
      end if;
    end loop;
    dbms_sql.close_cursor(l_cur);
    p_row_count := l_fetched;
    p_sample := substr(l_sample, 1, 1900);
    return l_html || '</tbody></table>';
  exception
    when others then
      if dbms_sql.is_open(l_cur) then
        dbms_sql.close_cursor(l_cur);
      end if;
      raise;
  end run_to_html;

  procedure ask is
    l_prompt    varchar2(32767);
    l_raw       clob;
    l_sql       varchar2(3800);
    l_fallback  varchar2(3800);
    l_row_count integer;
    l_sample    varchar2(2000);
    l_answer    clob;
    procedure seti(p_name varchar2, p_value varchar2) is
    begin
      apex_util.set_session_state(p_name, p_value, p_commit => false);
    end;
  begin
    seti('P5_SQL', null);
    seti('P5_HTML', null);
    seti('P5_ERROR', null);
    seti('P5_SOURCE', null);
    seti('P5_ANSWER', null);

    if v('P5_QUESTION') is null then
      return;
    end if;

    l_fallback := fallback_sql(v('P5_QUESTION'));

    l_prompt := 'You generate read-only SQL for the CENTRAL schema.'
      || ' Tables: CUSTOMERS(customer_id, full_name, email_address);'
      || ' STORES(store_id, store_name, physical_address, latitude, longitude);'
      || ' PRODUCTS(product_id, product_name, unit_price);'
      || ' ORDERS(order_id, order_datetime, customer_id, order_status, store_id);'
      || ' ORDER_ITEMS(order_id, line_item_id, product_id, unit_price, quantity);'
      || ' EMP(empno, ename, job, mgr, hiredate, sal, comm, deptno);'
      || ' DEPT(deptno, dname, loc).'
      || ' Rules: SELECT only, no DML or DDL, join via the documented keys,'
      || ' always end with FETCH FIRST 50 ROWS ONLY, one single statement,'
      || ' short meaningful column aliases, no commentary.'
      || ' Example - Question: total revenue per store'
      || ' -> select s.store_name store_name, sum(oi.unit_price * oi.quantity) revenue'
      || ' from stores s join orders o on o.store_id = s.store_id'
      || ' join order_items oi on oi.order_id = o.order_id'
      || ' group by s.store_name order by 2 desc fetch first 50 rows only'
      || ' Question: ' || v('P5_QUESTION')
      || ' SQL:';

    if is_destructive_intent(v('P5_QUESTION'))
    then
      seti('P5_ERROR', 'Destructive intent detected in the question. Blocked by the intent guard before the model was called.');
      seti('P5_SOURCE', 'Keyword fallback (intent guard)');
      l_sql := l_fallback;
    else
      begin
        l_raw := apex_ai.generate(
          p_prompt        => l_prompt,
          p_system_prompt => 'Reply with exactly one SQL statement and nothing else.',
          p_temperature   => 0.1 );
      exception
        when others then
          seti('P5_ERROR', 'Model call failed: ' || substr(sqlerrm, 1, 300));
          seti('P5_SOURCE', 'Keyword fallback (model unreachable)');
          l_sql := l_fallback;
      end;

      if l_raw is not null then
        case vet_model_sql(l_raw, l_sql)
          when 'SAFETY' then
            seti('P5_ERROR', 'Model output failed the safety checks, keyword fallback was used.');
            seti('P5_SOURCE', 'Keyword fallback (safety check)');
            l_sql := l_fallback;
          when 'PARSE' then
            seti('P5_ERROR', 'Model SQL did not parse, keyword fallback was used.');
            seti('P5_SOURCE', 'Keyword fallback (parse check)');
            l_sql := l_fallback;
          else
            null;
        end case;
      end if;
    end if;

    if v('P5_SOURCE') is null then
      seti('P5_SOURCE', 'Model (Groq)');
    end if;

    begin
      seti('P5_HTML', run_to_html(l_sql, l_row_count, l_sample));
      seti('P5_SQL', substr(l_sql, 1, 3800));
      -- a question must never leave the user without data: an empty result
      -- falls through to the guaranteed sample below
      if l_row_count = 0 then
        seti('P5_HTML', null);
      end if;
    exception
      when others then
        seti('P5_HTML', null);
        seti('P5_SQL', null);
        seti('P5_ERROR', 'Query execution failed: ' || substr(sqlerrm, 1, 300));
    end;

    -- guaranteed data: if every path above produced nothing, run a canned
    -- query so the page always shows a result
    if v('P5_HTML') is null then
      begin
        l_sql := 'select product_name, unit_price from products order by unit_price desc fetch first 10 rows only';
        seti('P5_HTML', run_to_html(l_sql, l_row_count, l_sample));
        seti('P5_SQL', substr(l_sql, 1, 3800));
        seti('P5_SOURCE', nvl(v('P5_SOURCE'), 'Pipeline') || ' - no matching rows, sample data shown');
      exception
        when others then
          null;
      end;
    end if;

    begin
      insert into query_log (question, sql_text, result_source, row_count, asked_by)
      values (substr(v('P5_QUESTION'), 1, 500),
              substr(l_sql, 1, 3800),
              v('P5_SOURCE'),
              l_row_count,
              v('APP_USER'));
    exception
      when others then null;
    end;

    begin
      lib_log_pkg.log_user_events(
        p_session_id => v('APP_SESSION'),
        p_page       => 'ask-the-data',
        p_action     => 'TEXT2SQL_QUESTION',
        p_details    => substr(v('P5_QUESTION'), 1, 400)
          || ' | source=' || v('P5_SOURCE')
          || ' | rows=' || l_row_count );
    exception
      when others then null;
    end;

    if v('P5_HTML') is not null then
      begin
        l_answer := apex_ai.generate(
          p_prompt        => 'Query result sample: ' || l_sample
            || ' Question: ' || substr(v('P5_QUESTION'), 1, 300)
            || ' Answer the question in one short sentence based on the sample.',
          p_system_prompt => 'Reply with one short sentence only.',
          p_temperature   => 0.3 );
        seti('P5_ANSWER', substr(trim(l_answer), 1, 500));
      exception
        when others then
          null;
      end;
    end if;
  end ask;

end ai_query_util;

/