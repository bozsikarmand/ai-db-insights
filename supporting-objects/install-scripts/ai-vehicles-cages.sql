-- Helper vehicles: a helper may own several; the largest is the primary
-- (carrying capability) and is mirrored onto ai_helpers for the planner.
begin
  execute immediate q'[create table ai_helper_vehicles (
    id          number generated always as identity primary key,
  helper_id   number not null references ai_helpers(id),
  car_type_id number not null,
  created_date date default sysdate not null
)]';
exception
  when others then null; -- already installed
end;
/

delete from ai_helper_vehicles
 where helper_id in (select id from ai_helpers where user_id is null);

-- repair dangling references (the catalog reseeded with fresh identity ids
-- once): point orphaned vehicle rows at the catalog row matching the
-- helper's trunk size
update ai_helper_vehicles v
   set v.car_type_id = (select min(ct.id) from ai_car_types ct
                         where ct.trunk_size_cm = (select h.trunk_size_cm
                                                     from ai_helpers h
                                                    where h.id = v.helper_id))
 where not exists (select 1 from ai_car_types ct where ct.id = v.car_type_id);

-- backfill: helpers registered before the fleet feature get their stored
-- car mirrored into the vehicles table (keeps the shuttle required-check
-- satisfiable)
insert into ai_helper_vehicles (helper_id, car_type_id)
select h.id, h.car_type_id
  from ai_helpers h
 where h.car_type_id is not null
   and not exists (select 1 from ai_helper_vehicles v where v.helper_id = h.id);

-- mirror the seeded network helpers' single car onto the vehicles table
insert into ai_helper_vehicles (helper_id, car_type_id)
select h.id, ct.id
  from ai_helpers h
  join ai_car_types ct
    on ct.car_type = case h.vehicle_type
                       when 'small car'     then 'Suzuki Swift (small hatchback)'
                       when 'station wagon' then 'Skoda Octavia Combi (station wagon)'
                       when 'van'           then 'VW Transporter (van)'
                       when 'box truck'     then 'Ford Transit (box van)'
                       else ct.car_type
                     end
 where h.user_id is null;
commit;
/

-- Cage catalog for the capacity estimator (70% packing efficiency in the
-- calculation, matching the original service).
begin
  execute immediate q'[create table ai_cage_types (
  id            number generated always as identity primary key,
  animal_type   varchar2(100) not null,
  size_name     varchar2(20) not null,
  volume_liters number not null
)]';
exception
  when others then null; -- already installed
end;
/

delete from ai_cage_types;

insert into ai_cage_types (animal_type, size_name, volume_liters) values ('dog', 'S', 150);
insert into ai_cage_types (animal_type, size_name, volume_liters) values ('dog', 'M', 300);
insert into ai_cage_types (animal_type, size_name, volume_liters) values ('dog', 'L', 450);
insert into ai_cage_types (animal_type, size_name, volume_liters) values ('cat', 'S', 60);
insert into ai_cage_types (animal_type, size_name, volume_liters) values ('cat', 'M', 100);
insert into ai_cage_types (animal_type, size_name, volume_liters) values ('bird', 'S', 40);
commit;
/
