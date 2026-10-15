-- Registered helper road segments: the transport network. Each verified
-- helper covers specific point-to-point segments; a transport is a chain of
-- such segments from the incident to the destination help point. Floyd-
-- Warshall picks the best chain. Segments covered ONLY by unverified helpers
-- do not count (they would be shortcuts otherwise).
begin
  execute immediate q'[create table ai_helper_routes (
    id             number generated always as identity primary key,
    helper_id      number not null references ai_helpers(id),
    from_store_id  number not null,
    to_store_id    number not null,
    created_date   date default sysdate not null,
    constraint ai_helper_routes_ck check (from_store_id != to_store_id),
    constraint ai_helper_routes_uk unique (helper_id, from_store_id, to_store_id)
  )]';
exception when others then null;
end;
/

delete from ai_helper_routes
 where helper_id in (select id from ai_helpers where user_id is null);

-- Backbone: connect the geolocated stores west-to-east so the network is
-- connected. Covered cyclically by the VERIFIED helpers (Toth Bea is skipped).
insert into ai_helper_routes (helper_id, from_store_id, to_store_id)
select (select min(id) from ai_helpers where helper_name = 'Kiss Peter'),
       from_id, to_id
from (
  select store_id from_id,
         lead(store_id) over (order by longitude) to_id,
         row_number() over (order by longitude) rn
    from stores
   where latitude is not null and longitude is not null
)
where to_id is not null and mod(rn, 4) = 1;

insert into ai_helper_routes (helper_id, from_store_id, to_store_id)
select (select min(id) from ai_helpers where helper_name = 'Nagy Anna'),
       from_id, to_id
from (
  select store_id from_id,
         lead(store_id) over (order by longitude) to_id,
         row_number() over (order by longitude) rn
    from stores
   where latitude is not null and longitude is not null
)
where to_id is not null and mod(rn, 4) = 2;

insert into ai_helper_routes (helper_id, from_store_id, to_store_id)
select (select min(id) from ai_helpers where helper_name = 'Kovacs Laszlo'),
       from_id, to_id
from (
  select store_id from_id,
         lead(store_id) over (order by longitude) to_id,
         row_number() over (order by longitude) rn
    from stores
   where latitude is not null and longitude is not null
)
where to_id is not null and mod(rn, 4) = 3;

insert into ai_helper_routes (helper_id, from_store_id, to_store_id)
select (select min(id) from ai_helpers where helper_name = 'Szabo Dani'),
       from_id, to_id
from (
  select store_id from_id,
         lead(store_id) over (order by longitude) to_id,
         row_number() over (order by longitude) rn
    from stores
   where latitude is not null and longitude is not null
)
where to_id is not null and mod(rn, 4) = 0;

-- Extra registered segments (more choice on busy corridors).
insert into ai_helper_routes (helper_id, from_store_id, to_store_id)
select (select min(id) from ai_helpers where helper_name = x.helper_name), f.store_id, t.store_id
from (select 'Kiss Peter' helper_name, 'San Francisco' from_n, 'Seattle' to_n from dual union all
      select 'Kiss Peter', 'Mexico City', 'Chicago' from dual union all
      select 'Nagy Anna', 'New York City', 'London' from dual union all
      select 'Nagy Anna', 'Tokyo', 'Beijing' from dual union all
      select 'Kovacs Laszlo', 'Sydney', 'Tokyo' from dual union all
      select 'Kovacs Laszlo', 'Mumbai', 'New Delhi' from dual union all
      select 'Szabo Dani', 'Sao Paulo', 'Buenos Aires' from dual union all
      select 'Szabo Dani', 'London', 'Berlin' from dual) x
join stores f on f.store_name = x.from_n
join stores t on t.store_name = x.to_n;

-- Toth Bea (unverified) registered a tempting shortcut that does NOT count.
insert into ai_helper_routes (helper_id, from_store_id, to_store_id)
select (select min(id) from ai_helpers where helper_name = 'Toth Bea'), f.store_id, t.store_id
from stores f, stores t
where f.store_name = 'Lagos' and t.store_name = 'Tel Aviv';

commit;
/
