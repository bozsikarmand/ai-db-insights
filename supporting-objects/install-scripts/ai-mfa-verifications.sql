-- Recent MFA verifications per user (the guard accepts a verification from
-- the last few minutes - robust against APEX session-id rotation at login).
create table ai_mfa_verifications (
  user_id      number not null,
  verified_at  timestamp not null
);
/
create index ai_mfa_ver_ix on ai_mfa_verifications (user_id, verified_at);
/
