create or replace package ai_query_util as
  -- Runs a validated read-only SELECT and renders the first 50 rows as an
  -- HTML table. Used by the Ask the Data page (page 5).
  -- p_row_count receives the number of fetched rows; p_sample receives a
  -- compact text sample of the first rows (for the natural-language answer).
  function run_to_html(
    p_sql       in varchar2,
    p_row_count out integer,
    p_sample    out varchar2 ) return varchar2;

  -- Ask the Data pipeline (page 5 dynamic action). Reads P5_QUESTION from
  -- session state and writes P5_SQL / P5_HTML / P5_ERROR / P5_SOURCE /
  -- P5_ANSWER back via session state. Kept in the package because the
  -- dynamic action's inline PL/SQL box is limited to 4000 bytes.
  procedure ask;
end ai_query_util;
/