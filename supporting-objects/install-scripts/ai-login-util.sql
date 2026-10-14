create or replace package ai_login_util as
  /**
   * Login-flow helpers for the multi-step, multi-scheme sign-in.
   *
   * Flows:
   *   standard    email (9999) -> password (9998) -> login under lib-custom ->
   *               ai_post_auth sends MFA-enrolled users to the TOTP challenge
   *               (9997); lib_mfa_pkg.is_session_mfa_verified gates the app.
   *   simplified  email (9999) -> TOTP challenge (9997) with no password page;
   *               the app-level authentication configuration procedure
   *               (ai_auth_config) selects the lib-mfa-challenge scheme, whose
   *               authenticate function treats the 6-digit code as the password.
   *
   * The active scheme is chosen per session by ai_auth_config (app Security
   * attribute) from the G_LOGIN_MODE session item - no URL-request switching.
   */

  -- plaintext MFA encryption key (same one lib_mfa_pkg uses for secrets)
  function get_mfa_key return varchar2;

  -- does this account exist with MFA switched on?
  function user_has_mfa(p_username in varchar2) return boolean;

  -- 1 = TOTP valid for the user's enrolled authenticator, else 0
  function validate_totp(p_username in varchar2, p_code in varchar2) return number;

  -- authenticate function of the lib-mfa-challenge scheme; p_password carries
  -- the 6-digit TOTP code
  function authenticate_mfa_challenge(p_username in varchar2, p_password in varchar2) return boolean;

  -- per-user passwordless sign-in opt-in (ai_user_prefs); passwordless is
  -- only offered to accounts with MFA on - the TOTP is the single factor
  function passwordless_enabled(p_user_id in number) return boolean;
  procedure set_passwordless(p_user_id in number, p_on in boolean);

  -- session-level MFA verification (lib_mfa_pkg wrappers, apex session based)
  procedure mark_session_verified;
  function session_verified return boolean;

  -- the account the MFA challenge should validate against: the pending
  -- passwordless user, or the already signed-in step-up user
  function mfa_subject return varchar2;
end ai_login_util;
/

create or replace package body ai_login_util as

  function get_mfa_key return varchar2 is
    l_key varchar2(64);
  begin
    select config_value into l_key
      from lib.lib_config
     where config_key = 'MFA_ENCRYPTION_KEY';
    return l_key;
  end get_mfa_key;

  function user_has_mfa(p_username in varchar2) return boolean is
    l_n number;
  begin
    select count(*) into l_n
      from lib_users
     where email_address = lower(p_username)
       and is_mfa_active;
    return l_n > 0;
  end user_has_mfa;

  function validate_totp(p_username in varchar2, p_code in varchar2) return number is
    l_secret varchar2(200);
  begin
    if p_username is null or p_code is null or not regexp_like(p_code, '^\d{6}$') then
      return 0;
    end if;
    select lib_crypto_pkg.decrypt(a.secret, get_mfa_key())
      into l_secret
      from lib.lib_authenticator a
      join lib_users u on u.id = a.user_id
     where u.email_address = lower(p_username)
     order by a.id
     fetch first 1 row only;
    return lib_mfa_pkg.validate_otp(l_secret, to_number(p_code));
  exception
    when no_data_found then
      return 0;
  end validate_totp;

  function authenticate_mfa_challenge(p_username in varchar2, p_password in varchar2) return boolean is
  begin
    if not user_has_mfa(p_username) then
      return false;
    end if;
    return validate_totp(p_username, p_password) = 1;
  end authenticate_mfa_challenge;

  function passwordless_enabled(p_user_id in number) return boolean is
    l_v varchar2(10);
  begin
    select pref_value into l_v
      from ai_user_prefs
     where user_id = p_user_id
       and pref_key = 'login.passwordless';
    return l_v = 'Y';
  exception
    when no_data_found then
      return false;
  end passwordless_enabled;

  procedure set_passwordless(p_user_id in number, p_on in boolean) is
  begin
    merge into ai_user_prefs t
    using (select p_user_id user_id, 'login.passwordless' pref_key from dual) s
       on (t.user_id = s.user_id and t.pref_key = s.pref_key)
     when matched then
       update set pref_value = case when p_on then 'Y' else null end,
                  updated_date = sysdate
     when not matched then
       insert (user_id, pref_key, pref_value, updated_date)
       values (p_user_id, 'login.passwordless', case when p_on then 'Y' else null end, sysdate);
  end set_passwordless;

  procedure mark_session_verified is
    -- autonomous: a redirect (apex_util.redirect_url) rolls the page
    -- transaction back - the verification must survive it
    pragma autonomous_transaction;
  begin
    lib_mfa_pkg.mark_session_mfa_verified(to_number(v('APP_SESSION')));
    commit;
  end mark_session_verified;

  function session_verified return boolean is
  begin
    return lib_mfa_pkg.is_session_mfa_verified(to_number(v('APP_SESSION')));
  end session_verified;

  function mfa_subject return varchar2 is
  begin
    -- passwordless flow carries the pending user; step-up flow is already
    -- signed in so APP_USER is the subject
    return nvl(v('G_MFA_USER'), v('APP_USER'));
  end mfa_subject;

end ai_login_util;
/

-- Application-level authentication configuration procedure (app Security
-- attribute). Runs when APEX needs the session's scheme: the passwordless
-- mode selects the MFA-challenge scheme, everything else the app default.
-- Must return a consistent value for the lifetime of a session, hence
-- G_LOGIN_MODE is kept for the whole session (cleared only at logout).
create or replace procedure ai_auth_config(
  p_conf in out nocopy apex_authentication.t_configuration
) is
begin
  if v('G_LOGIN_MODE') = 'passwordless' then
    -- note: authentication_name takes the scheme NAME, not the static id
    p_conf.authentication_name := 'LIB MFA Challenge';
  end if;
end ai_auth_config;
/
