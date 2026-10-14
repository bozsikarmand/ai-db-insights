-- Transport dispatch lifecycle for the route planner
-- (NEW -> ACCEPTED -> DEPARTED -> PICKED_UP -> DELIVERED).
create table ai_transports (
  id            number generated always as identity primary key,
  created_by    number,
  status        varchar2(20) default 'NEW' not null,
  from_label    varchar2(200),
  to_label      varchar2(200),
  distance_km   number,
  animal_size   varchar2(10),
  vehicle       varchar2(400),
  created_at    date default sysdate not null,
  updated_at    date default sysdate not null
);
/
