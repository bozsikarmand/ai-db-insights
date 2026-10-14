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

  -- Multi-step sign-in bookkeeping: accounts with MFA on must pass the TOTP
  -- challenge before using the app. Passwordless logins (lib-mfa-challenge
  -- scheme) are verified by the code itself - mark them straight away.
  -- NOTE: a redirect here would abort the login before APEX commits the
  -- session (verified empirically); unverified users are routed to the
  -- challenge page by the app-level "Enforce MFA verification" process
  -- instead, so the session is fully established by then.
  if ai_login_util.user_has_mfa(v('APP_USER'))
     and v('G_LOGIN_MODE') = 'passwordless' then
    ai_login_util.mark_session_verified;
  end if;

  -- login-flow scratch items (G_LOGIN_MODE intentionally survives: the auth
  -- configuration procedure must return a consistent scheme per session)
  apex_util.set_session_state('G_LOGIN_USER', null, p_commit => false);
  apex_util.set_session_state('G_MFA_USER', null, p_commit => false);
exception
  when others then null;
end;
/
