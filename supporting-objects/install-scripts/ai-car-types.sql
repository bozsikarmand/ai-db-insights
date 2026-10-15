-- Vehicle catalog: the trunk-size reference the helper registration picks
-- from. Trunk sizes in cm; the planner requires 50/100/160 cm for animal
-- sizes S/M/L, so the catalog spans the whole range and an upgrade is
-- always a concrete next car class.
begin
  execute immediate q'[create table ai_car_types (
  id            number generated always as identity primary key,
  car_type      varchar2(200) not null,
  trunk_size_cm number not null,
  cargo_volume_liters number
)]';
exception
  when others then null; -- already installed
end;
/

begin
  execute immediate 'alter table ai_car_types add (cargo_volume_liters number)';
exception when others then null;
end;
/

-- stable ids: merge by name (helper vehicles reference these rows)
delete from ai_car_types
 where car_type not in ('Suzuki Swift (small hatchback)','VW Golf (compact)',
                        'Dacia Logan MCV','Skoda Octavia Combi (station wagon)',
                        'VW Transporter (van)','Ford Transit (box van)',
                        'Fiat Ducato L4H2','Iveco Daily 35C');

merge into ai_car_types t
using (select 'Suzuki Swift (small hatchback)' car_type, 60 trunk_size_cm, 210 cargo_volume_liters from dual union all
       select 'VW Golf (compact)', 85, 380 from dual union all
       select 'Dacia Logan MCV', 105, 510 from dual union all
       select 'Skoda Octavia Combi (station wagon)', 120, 610 from dual union all
       select 'VW Transporter (van)', 170, 5800 from dual union all
       select 'Ford Transit (box van)', 210, 6800 from dual union all
       select 'Fiat Ducato L4H2', 260, 8500 from dual union all
       select 'Iveco Daily 35C', 300, 11000 from dual) s
   on (t.car_type = s.car_type)
 when matched then
   update set t.trunk_size_cm = s.trunk_size_cm, t.cargo_volume_liters = s.cargo_volume_liters
 when not matched then
   insert (car_type, trunk_size_cm, cargo_volume_liters)
   values (s.car_type, s.trunk_size_cm, s.cargo_volume_liters);

commit;
/
