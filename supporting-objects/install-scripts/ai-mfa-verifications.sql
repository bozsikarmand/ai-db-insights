-- Recent MFA verifications per user (the guard accepts a verification from
-- the last few minutes - robust against APEX session-id rotation at login).
create table ai_mfa_verifications (
  user_id      number not null,
  verified_at  timestamp not null
);
/
create index ai_mfa_ver_ix on ai_mfa_verifications (user_id, verified_at);
/

-- Recovery codes accepted within the last minutes: APEX can invoke the
-- authenticate function more than once per login, which would burn a
-- single-use code on the first call and fail the second.
create table ai_recovery_accepted (
  user_id      number not null,
  code_hash    varchar2(64) not null,
  accepted_at  timestamp not null
);
/
create index ai_recovery_acc_ix on ai_recovery_accepted (user_id, code_hash, accepted_at);
/
