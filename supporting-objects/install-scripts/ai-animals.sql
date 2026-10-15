-- Registered animals awaiting transport. Registered separately from the
-- planning flow; the planner picks one and plans from where the animal is
-- to where it must go.
begin
  execute immediate q'[create table ai_animals (
    id            number generated always as identity primary key,
    name          varchar2(200) not null,
    species       varchar2(200),
    size_code     varchar2(1) not null,
    from_store_id number not null,
    to_store_id   number not null,
    status        varchar2(20) default 'WAITING' not null,
    created_by    number,
    created_at    date default sysdate not null,
    constraint ai_animals_size_ck check (size_code in ('S','M','L')),
    constraint ai_animals_diff_ck check (from_store_id != to_store_id)
  )]';
exception
  when others then null; -- already installed
end;
/

-- keep user-registered animals across re-imports; only the demo row reseeds
delete from ai_animals where name = 'Balu' and species = 'brown bear';

insert into ai_animals (name, species, size_code, from_store_id, to_store_id, status, created_by)
select 'Balu', 'brown bear', 'L',
       (select store_id from stores where store_name = 'San Francisco'),
       (select store_id from stores where store_name = 'Sydney'),
       'WAITING', (select id from lib_users where email_address = 'demo@ai-db-insights.dev')
  from dual;
commit;
/
