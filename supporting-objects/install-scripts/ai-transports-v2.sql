-- Rich animal reports (the original Report): condition, address, reporter
-- contact and multiple photos on top of the size/location pair.
declare
  procedure add_col(p_ddl in varchar2) is
  begin
    execute immediate p_ddl;
  exception
    when others then
      if sqlcode != -1430 then raise; end if;
  end;
begin
  add_col('alter table ai_animals add (condition_description varchar2(2000))');
  add_col('alter table ai_animals add (address varchar2(400))');
  add_col('alter table ai_animals add (reporter_name varchar2(200))');
  add_col('alter table ai_animals add (reporter_phone varchar2(40))');
end;
/

begin
  execute immediate q'[create table ai_animal_photos (
  id          number generated always as identity primary key,
  animal_id   number not null,
  photo_blob  blob,
  photo_mime  varchar2(100),
  created_date date default sysdate not null
)]';
exception
  when others then null; -- already installed
end;
/

-- transport = one leg of a plan for an animal; a planning run groups its
-- legs by run_id (original: report has many transports with segment_order)
begin
  execute immediate 'drop table ai_transports';
exception when others then null;
end;
/

create table ai_transports (
  id            number generated always as identity primary key,
  run_id        number not null,
  animal_id     number not null,
  segment_order number not null,
  helper_id     number,
  from_store_id number,
  to_store_id   number,
  distance_km   number,
  status        varchar2(20) default 'PENDING' not null,
  notes         varchar2(2000),
  created_by    number,
  accepted_at   date,
  completed_at  date,
  created_at    date default sysdate not null,
  updated_at    date default sysdate not null
);
/

-- planned route variants (up to 3 alternatives) per session; the chosen
-- variant's summary is mirrored into the P24_PLAN item for the result region
begin
  execute immediate 'drop table ai_route_variants';
exception when others then null;
end;
/

create table ai_route_variants (
  apex_session_id number not null,
  variant         number not null,
  plan_json       clob,
  updated_date    date default sysdate not null,
  constraint ai_route_variants_pk primary key (apex_session_id, variant)
);
/

-- ai_route_current gains the variant column (0 = primary)
declare
  procedure add_col2(p_ddl in varchar2) is
  begin
    execute immediate p_ddl;
  exception
    when others then
      if sqlcode not in (-1430, -1442) then raise; end if;
  end;
begin
  add_col2('alter table ai_route_current add (variant number default 0 not null)');
end;
/

begin
  execute immediate 'create sequence ai_transport_run_seq start with 1000 nocache';
exception when others then null; -- already installed
end;
/
