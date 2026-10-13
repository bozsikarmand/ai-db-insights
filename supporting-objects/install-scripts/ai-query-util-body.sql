create or replace package body ai_query_util as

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

    l_html := '<table class="a-Report-report"><thead><tr>';
    for i in 1 .. l_ncols loop
      l_html := l_html || '<th>' || apex_escape.html(l_cols(i).col_name) || '</th>';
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
        l_html := l_html || '<td>' || apex_escape.html(l_vc) || '</td>';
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

end ai_query_util;
/