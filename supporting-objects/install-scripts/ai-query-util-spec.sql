create or replace package ai_query_util as
  -- Runs a validated read-only SELECT and renders the first 50 rows as an
  -- HTML table. Used by the Ask the Data page (page 5).
  -- p_row_count receives the number of fetched rows; p_sample receives a
  -- compact text sample of the first rows (for the natural-language answer).
  function run_to_html(
    p_sql       in varchar2,
    p_row_count out integer,
    p_sample    out varchar2 ) return varchar2;
end ai_query_util;
/