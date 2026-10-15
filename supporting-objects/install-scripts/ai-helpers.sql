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

delete from ai_helpers;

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
