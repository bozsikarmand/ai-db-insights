-- Per-session planned route, rendered by the Route Planner map layer.
create table ai_route_current (
  apex_session_id number not null,
  geometry        sdo_geometry,
  distance_m      number,
  hops            number,
  via_names       varchar2(2000),
  updated_date    date default sysdate not null,
  constraint ai_route_current_pk primary key (apex_session_id)
);
/
