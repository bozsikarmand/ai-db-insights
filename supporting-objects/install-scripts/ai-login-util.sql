-- Login-flow helpers. The sign-in is driven by the authentication schemes
-- and apex_authentication, not by page processes:
--
--   9999 (email) -> 9998 (credentials) -> apex_authentication.login ->
--   scheme chosen by ai_auth_config:
--     * default (LIB Authentication): the LIB validates the password; the
--       app-level guard sends MFA-enrolled users to the challenge (9997),
--       where any enrolled factor lifts the session requirement.
--     * LIB MFA Challenge: selected for passwordless-enabled accounts
--       (their credential is an MFA code). authenticate_mfa_challenge
--       validates the code; the scheme's post-login procedure marks the
--       session verified. Recovery codes work here too (single-use replay
--       is handled inside the authenticate function).
--
-- The scheme choice is derived from the account's own passwordless setting
-- (APP_USER for established sessions, the submitted login page's username
-- during the login request), so it is stable for the lifetime of a session
-- without any global scratch items. The configuration procedure is invoked
-- on every request (APEX switch-in-session behaviour), which this design
-- tolerates.

create or replace package ai_login_util as
  /**
   * Login-flow helpers for the scheme-driven multi-step sign-in.
   * See the file header above for the flows and the scheme selection.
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

  -- MFA verification for the current user: marked at the challenge, the app
  -- guard accepts it for a few minutes. User+time based (not APEX-session
  -- based) so session-id rotation at login cannot strand the verification;
  -- lib_session is still updated best-effort for the LIB demo.
  procedure mark_session_verified;
  function session_verified return boolean;

  -- clears the user's recent verification rows when a NEW sign-in starts:
  -- an explicit logout followed by a fresh login must always ask for 2FA
  -- again, instead of riding on the previous 5-minute window. The window
  -- still protects the verify -> session-rotation -> first-page seconds.
  -- Autonomous: the login flow's rollback must not resurrect old rows.
  procedure purge_user_verifications(p_user_id in number);

  -- lib user id for an email address (null when unknown)
  function user_id(p_email in varchar2) return number;

  -- current lib user id: G_USER_ID when present, else the APP_USER lookup
  -- (the step-up MFA challenge runs before the login completes)
  function current_user_id return number;

  -- marks a recovery code as just accepted (2-minute window): the 9996 page
  -- validates the single-use code itself, and the scheme's authenticate call
  -- must replay this acceptance instead of re-validating the consumed code
  procedure note_recovery_accepted(p_user_id in number, p_code in varchar2);

  -- validates a challenge entry against every enrolled factor:
  -- TOTP (authenticator), EMAIL short code, or a one-time recovery code.
  -- Returns 'TOTP' / 'EMAIL' / 'RECOVERY', or NULL when nothing matches.
  function validate_any_mfa(p_user_id in number, p_code in varchar2) return varchar2;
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

  function validate_any_mfa(p_user_id in number, p_code in varchar2) return varchar2 is
    l_email varchar2(400);
  begin
    if p_user_id is null or p_code is null then
      return null;
    end if;
    select email_address into l_email from lib_users where id = p_user_id;
    -- order matters: TOTP does not consume anything; the email code and the
    -- recovery code are single-use, so they are only checked afterwards
    if validate_totp(l_email, p_code) = 1 then
      return 'TOTP';
    end if;
    if lib_mfa_pkg.verify_mfa_email_code(p_code) = p_user_id then
      return 'EMAIL';
    end if;
    if lib_mfa_pkg.validate_recovery_code(p_user_id, p_code) then
      return 'RECOVERY';
    end if;
    return null;
  exception
    when no_data_found then
      return null;
  end validate_any_mfa;

  procedure note_recovery_accepted(p_user_id in number, p_code in varchar2) is
    pragma autonomous_transaction;
  begin
    insert into ai_recovery_accepted (user_id, code_hash, accepted_at)
    values (p_user_id, standard_hash(p_code, 'SHA256'), systimestamp);
    commit;
  end note_recovery_accepted;

  function recovery_recently_accepted(p_user_id in number, p_code in varchar2) return boolean is
    l_n number;
  begin
    select count(*) into l_n
      from ai_recovery_accepted
     where user_id = p_user_id
       and code_hash = standard_hash(p_code, 'SHA256')
       and accepted_at > systimestamp - interval '2' minute;
    return l_n > 0;
  end recovery_recently_accepted;

  function authenticate_mfa_challenge(p_username in varchar2, p_password in varchar2) return boolean is
    l_uid number;
    l_how varchar2(20);
  begin
    select id into l_uid
      from lib_users
     where email_address = lower(p_username)
       and is_mfa_active;
    -- APEX can call authenticate multiple times per login; a single-use
    -- recovery code must not fail the second invocation
    if recovery_recently_accepted(l_uid, p_password) then
      return true;
    end if;
    l_how := validate_any_mfa(l_uid, p_password);
    if l_how = 'RECOVERY' then
      note_recovery_accepted(l_uid, p_password);
    end if;
    return l_how is not null;
  exception
    when no_data_found then
      return false;
  end authenticate_mfa_challenge;

  function passwordless_enabled(p_user_id in number) return boolean is
    l_v varchar2(10);
  begin
    select pref_value into l_v
      from ai_user_prefs
     where user_id = p_user_id
       and pref_key = 'login.passwordless';
    -- never null: a disabled opt-in stores a null pref_value, and the
    -- callers use this in boolean logic (not x, server-side conditions)
    -- where null would silently behave as false in BOTH branches
    return l_v is not null and l_v = 'Y';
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

  function current_user_id return number is
    -- G_USER_ID is only set once a login completes; the step-up MFA
    -- challenge runs mid-sign-in, so fall back to the APP_USER lookup
    l_uid number;
  begin
    begin
      l_uid := to_number(v('G_USER_ID'));
    exception when others then
      l_uid := null;
    end;
    if l_uid is null then
      select id into l_uid from lib_users
       where email_address = lower(v('APP_USER'));
    end if;
    return l_uid;
  exception
    when no_data_found then
      return null;
  end current_user_id;

  procedure mark_session_verified is
    -- autonomous insert + commit: survives the rollback that comes with
    -- apex_util.redirect_url. Only this table is touched here - updating
    -- lib_session in the same autonomous transaction deadlocked with the
    -- LIB email-code path, which holds lib_session locks in the main tx.
    pragma autonomous_transaction;
    l_uid number := current_user_id;
  begin
    if l_uid is null then
      return;
    end if;
    insert into ai_mfa_verifications (user_id, verified_at)
    values (l_uid, systimestamp);
    commit;
  end mark_session_verified;

  procedure purge_user_verifications(p_user_id in number) is
    pragma autonomous_transaction;
  begin
    delete from ai_mfa_verifications where user_id = p_user_id;
    commit;
  end purge_user_verifications;

  function session_verified return boolean is
    l_n number;
    l_uid number := current_user_id;
  begin
    if l_uid is null then
      return false;
    end if;
    select count(*) into l_n
      from ai_mfa_verifications
     where user_id = l_uid
       and verified_at > systimestamp - interval '5' minute;
    if l_n > 0 then
      return true;
    end if;
    -- best-effort fallback: the LIB session flag (set by lib login flows)
    return lib_mfa_pkg.is_session_mfa_verified(to_number(v('APP_SESSION')));
  end session_verified;

  function user_id(p_email in varchar2) return number is
    l_id number;
  begin
    select id into l_id
      from lib_users
     where email_address = lower(p_email);
    return l_id;
  exception
    when no_data_found then
      return null;
  end user_id;

end ai_login_util;
/

-- Application-level authentication configuration procedure (app Security
-- attribute). Consulted on every request (APEX switch-in-session
-- behaviour); derives the scheme from the account itself, so it stays
-- consistent for the lifetime of a session without any scratch items.
create or replace procedure ai_auth_config(
  p_conf in out nocopy apex_authentication.t_configuration
) is
  l_user    varchar2(400) := lower(v('APP_USER'));
  l_pending varchar2(400);
begin
  if l_user is null or l_user in ('nobody', 'anonymous', 'public', 'apex_public_user') then
    -- Login request: the account being signed in is named by the login
    -- page's username item (persists in session state from page 9999).
    -- Passwordless accounts authenticate with an MFA code, so the
    -- challenge scheme handles their credential; everyone else keeps the
    -- app default, where the LIB validates the password.
    l_pending := lower(v('P9999_USERNAME'));
    if l_pending is not null
       and ai_login_util.passwordless_enabled(ai_login_util.user_id(l_pending)) then
      p_conf.authentication_name := 'LIB MFA Challenge';
    end if;
  else
    -- Established session: keep the choice stable. A passwordless-enabled
    -- account always signs in through the challenge scheme, so every one
    -- of its sessions runs under it; everyone else stays on the default.
    if ai_login_util.passwordless_enabled(ai_login_util.user_id(l_user)) then
      p_conf.authentication_name := 'LIB MFA Challenge';
    end if;
  end if;
end ai_auth_config;
/
