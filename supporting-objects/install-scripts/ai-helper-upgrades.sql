-- Upgrade requests raised by the planner: when a leg's assigned helper's
-- trunk is too small for the animal, the helper is asked to upgrade the
-- vehicle (the original concept: never "this person is unsuitable", always
-- "upgrade your car"). One pending request per helper at a time.
begin
  execute immediate q'[create table ai_helper_upgrades (
  id                 number generated always as identity primary key,
  helper_id          number not null,
  required_trunk_cm  number not null,
  leg_label          varchar2(400),
  status             varchar2(10) default 'PENDING' not null,
  created_at         date default sysdate not null,
  resolved_at        date
)]';
exception
  when others then null; -- already installed
end;
/

delete from ai_helper_upgrades;
commit;
/
