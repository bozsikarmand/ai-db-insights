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

  -- Guardrail building blocks used by ask (public so they can be tested
  -- without an APEX session or an LLM, see tests/).
  -- Intent guard: true for questions asking for destructive actions; such
  -- questions never reach the model.
  function is_destructive_intent(p_question in varchar2) return boolean;
  -- Deterministic keyword search over products, customers and stores
  -- (the fallback when the model is unavailable or its SQL is rejected).
  function fallback_sql(p_question in varchar2) return varchar2;
  -- Checks model output. Returns null when the SQL may run, 'SAFETY' when it
  -- is not a plain SELECT or contains DML/DDL/grant keywords, 'PARSE' when
  -- DBMS_SQL cannot parse it. p_sql receives the cleaned statement with a
  -- FETCH FIRST 50 ROWS ONLY limit added if missing.
  function vet_model_sql(p_raw in clob, p_sql out varchar2) return varchar2;
end ai_query_util;
/