-- Per-user preference store for the app (LIB has tenant settings only).
-- Currently stores the passwordless sign-in opt-in per user.
create table ai_user_prefs (
  user_id       number not null,
  pref_key      varchar2(100) not null,
  pref_value    varchar2(4000),
  updated_date  date default sysdate not null,
  constraint ai_user_prefs_pk primary key (user_id, pref_key)
);
/
