-- Per-session planned route legs, rendered by the Route Planner map layer
-- (one row per leg: leg 0 is the straight baseline, snapped legs overwrite
-- their row with road-following geometry).
drop table ai_route_current;
create table ai_route_current (
  apex_session_id number not null,
  leg_no          number default 0 not null,
  geometry        sdo_geometry,
  distance_m      number,
  hops            number,
  via_names       varchar2(2000),
  updated_date    date default sysdate not null,
  constraint ai_route_current_pk primary key (apex_session_id, leg_no)
);
/
