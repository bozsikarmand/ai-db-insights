-- Post-login processing, split by scheme so each scheme owns its own
-- bookkeeping:
--
--   ai_post_auth            (LIB Authentication / default): establish the
--                           LIB session record and the G_USER_ID contract
--                           item. MFA-enrolled users are routed to the
--                           challenge page by the app-level "Enforce MFA
--                           verification" process - a redirect here would
--                           abort the login before APEX commits the session
--                           (verified empirically).
--
--   ai_post_auth_challenge  (LIB MFA Challenge): the authenticate function
--                           already validated an MFA code (TOTP, emailed
--                           short code, or a one-time recovery code), so the
--                           session is MFA-verified the moment it exists.
create or replace procedure ai_post_auth is
  l_user_id number;
  l_ok      boolean;
begin
  select id into l_user_id from lib_users
   where email_address = lower(v('APP_USER'));
  -- Global user id item used by lib_profile_pkg and friends
  apex_util.set_session_state('G_USER_ID', to_char(l_user_id), p_commit => false);
  -- LIB session record: idempotent on apex_session_id; powers lib_rbac_pkg
  -- current_* lookups and lib_log_pkg session events.
  l_ok := lib_authentication_pkg.post_authentication(
    p_user_id         => l_user_id,
    p_ip_address      => owa_util.get_cgi_env('REMOTE_ADDR'),
    p_user_agent      => owa_util.get_cgi_env('HTTP_USER_AGENT'),
    p_apex_session_id => to_number(v('APP_SESSION')));
exception
  when others then null;
end;
/

create or replace procedure ai_post_auth_challenge is
begin
  ai_post_auth;
  ai_login_util.mark_session_verified;
exception
  when others then null;
end;
/
