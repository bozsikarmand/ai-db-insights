-- Registered transport helpers: identity-verified, with vehicle data and
-- trunk size - the planner assigns the smallest sufficient verified,
-- admin-approved and available vehicle.
begin
  execute immediate q'[create table ai_helpers (
  id             number generated always as identity primary key,
  helper_name    varchar2(200) not null,
  vehicle_type   varchar2(100) not null,
  trunk_size_cm  number not null,
  verified       boolean not null,
  created_date   date default sysdate not null
)]';
exception
  when others then null; -- already installed
end;
/

-- helper self-registration (page 25): the helper IS an app user; the row
-- exists (unverified) from the moment registration starts, and the app
-- gate keeps them on the onboarding page until the profile is complete
-- and the admin (page 27) approves the account.
declare
  procedure add_col(p_ddl in varchar2) is
  begin
    execute immediate p_ddl;
  exception
    when others then
      if sqlcode != -1430 then raise; end if; -- column already exists
  end;
begin
  add_col('alter table ai_helpers add (user_id number)');
  add_col('alter table ai_helpers add (phone varchar2(40))');
  add_col('alter table ai_helpers add (photo_blob blob)');
  add_col('alter table ai_helpers add (photo_mime varchar2(100))');
  add_col('alter table ai_helpers add (car_type_id number)');
  add_col('alter table ai_helpers add (registered_date date)');
  add_col('alter table ai_helpers add (is_available boolean default true not null)');
  add_col('alter table ai_helpers add (approved boolean default false not null)');
end;
/

-- child rows first: every table that references ai_helpers(id) must be
-- cleared for the seeded rows, otherwise the FK blocks the reseed and the
-- inserts pile up duplicates on every import (ORA-02292)
-- (on a fresh install the child tables do not exist yet: ORA-00942 is ignored)
begin
  for t in (select column_value as tab
              from table(sys.odcivarchar2list('ai_helper_routes', 'ai_helper_vehicles', 'ai_helper_upgrades'))) loop
    begin
      execute immediate 'delete from ' || t.tab
        || ' where helper_id in (select id from ai_helpers where user_id is null)';
    exception
      when others then
        if sqlcode != -942 then raise; end if;
    end;
  end loop;
end;
/

delete from ai_helpers where user_id is null;

insert into ai_helpers (helper_name, vehicle_type, trunk_size_cm, verified) values
  ('Kiss Peter',       'small car',     90, true);
insert into ai_helpers (helper_name, vehicle_type, trunk_size_cm, verified) values
  ('Nagy Anna',        'station wagon', 120, true);
insert into ai_helpers (helper_name, vehicle_type, trunk_size_cm, verified) values
  ('Kovacs Laszlo',    'van',           180, true);
insert into ai_helpers (helper_name, vehicle_type, trunk_size_cm, verified) values
  ('Toth Bea',         'small car',     55, false);
insert into ai_helpers (helper_name, vehicle_type, trunk_size_cm, verified) values
  ('Szabo Dani',       'box truck',     240, true);
commit;
/

-- the seeded network is pre-approved and available; user-registered
-- helpers that were already verified before the approval workflow existed
-- keep their access, brand-new registrations wait for the admin
update ai_helpers set approved = true, is_available = true
 where user_id is null
    or (verified = true and registered_date < date '2026-10-15');
commit;
/
