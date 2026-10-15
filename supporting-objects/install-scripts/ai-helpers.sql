-- Registered transport helpers: identity-verified, with vehicle data and
-- trunk size - the planner assigns the smallest sufficient verified vehicle.
create table ai_helpers (
  id             number generated always as identity primary key,
  helper_name    varchar2(200) not null,
  vehicle_type   varchar2(100) not null,
  trunk_size_cm  number not null,
  verified       boolean not null,
  created_date   date default sysdate not null
);
/

-- child rows first (ai_helper_routes references ai_helpers)
delete from ai_helper_routes;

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

-- helper self-registration (page 25): the helper IS an app user; the row
-- exists (unverified) from the moment registration starts, and the app
-- gate keeps them on the onboarding page until the profile is complete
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
end;
/
