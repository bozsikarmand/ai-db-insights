-- Vehicle catalog: the trunk-size reference the helper registration picks
-- from. Trunk sizes in cm; the planner requires 50/100/160 cm for animal
-- sizes S/M/L, so the catalog spans the whole range and an upgrade is
-- always a concrete next car class.
begin
  execute immediate q'[create table ai_car_types (
  id            number generated always as identity primary key,
  car_type      varchar2(200) not null,
  trunk_size_cm number not null
)]';
exception
  when others then null; -- already installed
end;
/

delete from ai_car_types;

insert into ai_car_types (car_type, trunk_size_cm) values ('Suzuki Swift (small hatchback)', 60);
insert into ai_car_types (car_type, trunk_size_cm) values ('VW Golf (compact)', 85);
insert into ai_car_types (car_type, trunk_size_cm) values ('Dacia Logan MCV', 105);
insert into ai_car_types (car_type, trunk_size_cm) values ('Skoda Octavia Combi (station wagon)', 120);
insert into ai_car_types (car_type, trunk_size_cm) values ('VW Transporter (van)', 170);
insert into ai_car_types (car_type, trunk_size_cm) values ('Ford Transit (box van)', 210);
insert into ai_car_types (car_type, trunk_size_cm) values ('Fiat Ducato L4H2', 260);
insert into ai_car_types (car_type, trunk_size_cm) values ('Iveco Daily 35C', 300);
commit;
/
