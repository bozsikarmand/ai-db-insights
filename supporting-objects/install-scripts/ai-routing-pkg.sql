create or replace package ai_routing_pkg as
  /**
   * Floyd-Warshall route planner over the REGISTERED HELPER SEGMENT network,
   * returning up to 3 alternative chains (Yen-style edge exclusion), per-leg
   * ETA, cage-capacity notes and availability checks.
   *
   * Graph: the geolocated stores are the registered help points (nodes); an
   * edge exists between two nodes when at least one VERIFIED, ADMIN-APPROVED
   * and AVAILABLE helper covers that point-to-point segment
   * (ai_helper_routes). Edge weight is the haversine distance in metres.
   * Floyd-Warshall (O(n^3)) runs in pure PL/SQL collections; the next-hop
   * matrix is walked to reconstruct the best chain from the node nearest the
   * reported incident (or animal pickup) to the selected help point. Each
   * leg is assigned its covering helper with the smallest trunk that fits
   * the animal. Baselines are persisted per APEX session and variant as
   * SDO_GEOMETRY LineStrings for the map layer.
   */

  type t_path is table of pls_integer;

  -- internal graph context types (shared by the planners)
  type t_ints is table of number        index by pls_integer;
  type t_nums is table of number        index by pls_integer;
  type t_txts is table of varchar2(200) index by pls_integer;
  type t_mat  is table of number        index by varchar2(20);
  type t_flag is table of number        index by varchar2(4000);

  function haversine_m(
    p_lat1 in number, p_lng1 in number,
    p_lat2 in number, p_lng2 in number
  ) return number;

  -- legacy single-variant planner (stores variant 0), kept for compatibility
  function plan_route(
    p_lat         in number,
    p_lng         in number,
    p_target_id   in number,
    p_animal_size in varchar2
  ) return varchar2;

  -- plans up to 3 alternative chains, stores variants + baselines per
  -- session, mirrors variant 0 into P24_PLAN; returns all summaries plus
  -- the legs of variant 0 for the road-snapping step
  function plan_alternatives(
    p_lat         in number,
    p_lng         in number,
    p_target_id   in number,
    p_animal_size in varchar2
  ) return clob;

  -- selects an alternative: mirrors its stored summary into P24_PLAN and
  -- returns its legs for snapping
  function select_variant(p_variant in number) return varchar2;

  -- 'Y' when the helper network connects the two help points
  function has_route(p_from_id in number, p_to_id in number) return varchar2;
end ai_routing_pkg;
/

create or replace package body ai_routing_pkg as
  gc_inf constant number := 1e15;
  gc_pi  constant number := 3.14159265358979;

  -- graph context shared by the planners (node indexes 1..n)
  g_id   t_ints;
  g_name t_txts;
  g_lat  t_nums;
  g_lng  t_nums;
  g_h    t_mat;
  g_dist t_mat;
  g_next t_mat;
  g_n    pls_integer;
  -- edge list (node index pairs + km) for the alternative-path Dijkstra
  g_ea   t_ints;
  g_eb   t_ints;
  g_ekm  t_nums;
  g_edges pls_integer;


  function haversine_m(
    p_lat1 in number, p_lng1 in number,
    p_lat2 in number, p_lng2 in number
  ) return number is
    l_dlat number := (p_lat2 - p_lat1) * gc_pi / 180;
    l_dlng number := (p_lng2 - p_lng1) * gc_pi / 180;
    l_a    number;
  begin
    l_a := sin(l_dlat / 2) * sin(l_dlat / 2)
         + cos(p_lat1 * gc_pi / 180) * cos(p_lat2 * gc_pi / 180)
         * sin(l_dlng / 2) * sin(l_dlng / 2);
    return 6371000 * 2 * atan2(sqrt(l_a), sqrt(1 - l_a));
  end haversine_m;

  function g_idx(p_id in number) return pls_integer is
  begin
    for i in 1 .. g_n loop
      if g_id(i) = p_id then return i; end if;
    end loop;
    return null;
  end g_idx;

  procedure g_load is
  begin
    select store_id, store_name, latitude, longitude
      bulk collect into g_id, g_name, g_lat, g_lng
      from stores
     where latitude is not null and longitude is not null
     order by store_id;
    g_n := g_id.count;

    for i in 1 .. g_n loop
      for j in 1 .. g_n loop
        g_h(i || ':' || j) := case when i = j then 0
          else haversine_m(g_lat(i), g_lng(i), g_lat(j), g_lng(j)) end;
      end loop;
    end loop;

    g_edges := 0;
    for r in (
      select distinct least(r.from_store_id, r.to_store_id) a,
                      greatest(r.from_store_id, r.to_store_id) b,
                      round(haversine_m(s1.latitude, s1.longitude,
                                        s2.latitude, s2.longitude) / 1000, 1) km
        from ai_helper_routes r
        join ai_helpers h on h.id = r.helper_id
        join stores s1 on s1.store_id = least(r.from_store_id, r.to_store_id)
        join stores s2 on s2.store_id = greatest(r.from_store_id, r.to_store_id)
       where h.verified and h.approved and h.is_available
    ) loop
      declare
        i pls_integer := g_idx(r.a);
        j pls_integer := g_idx(r.b);
      begin
        if i is not null and j is not null then
          g_edges := g_edges + 1;
          g_ea(g_edges) := i;
          g_eb(g_edges) := j;
          g_ekm(g_edges) := r.km;
        end if;
      end;
    end loop;

    -- Floyd-Warshall over the eligibility-filtered edge set
    for i in 1 .. g_n loop
      for j in 1 .. g_n loop
        if i = j then
          g_dist(i || ':' || j) := 0;
          g_next(i || ':' || j) := j;
        else
          g_dist(i || ':' || j) := gc_inf;
          g_next(i || ':' || j) := -1;
        end if;
      end loop;
    end loop;
    for e in 1 .. g_edges loop
      if g_ekm(e) * 1000 < g_dist(g_ea(e) || ':' || g_eb(e)) then
        g_dist(g_ea(e) || ':' || g_eb(e)) := g_ekm(e) * 1000;
        g_dist(g_eb(e) || ':' || g_ea(e)) := g_ekm(e) * 1000;
        g_next(g_ea(e) || ':' || g_eb(e)) := g_eb(e);
        g_next(g_eb(e) || ':' || g_ea(e)) := g_ea(e);
      end if;
    end loop;
    for k in 1 .. g_n loop
      for i in 1 .. g_n loop
        if g_dist(i || ':' || k) < gc_inf then
          for j in 1 .. g_n loop
            if g_dist(k || ':' || j) < gc_inf
               and g_dist(i || ':' || k) + g_dist(k || ':' || j) < g_dist(i || ':' || j) then
              g_dist(i || ':' || j) := g_dist(i || ':' || k) + g_dist(k || ':' || j);
              g_next(i || ':' || j) := g_next(i || ':' || k);
            end if;
          end loop;
        end if;
      end loop;
    end loop;
  end g_load;

  -- Dijkstra with one optional excluded undirected edge (Yen-style)
  function g_dijkstra(
    p_src    in pls_integer,
    p_tgt    in pls_integer,
    p_excl_a in pls_integer default null,
    p_excl_b in pls_integer default null
  ) return t_path is
    l_d    t_nums;
    l_prev t_ints;
    l_done t_ints;
    l_path t_path := t_path();
    u      pls_integer;
    best   number;
    i      pls_integer;
  begin
    for i in 1 .. g_n loop
      l_d(i) := gc_inf;
      l_done(i) := 0;
    end loop;
    l_d(p_src) := 0;
    loop
      u := null; best := gc_inf;
      for i in 1 .. g_n loop
        if l_done(i) = 0 and l_d(i) < best then best := l_d(i); u := i; end if;
      end loop;
      exit when u is null or u = p_tgt or best >= gc_inf / 2;
      l_done(u) := 1;
      for e in 1 .. g_edges loop
        declare
          v pls_integer;
        begin
          if g_ea(e) = u then v := g_eb(e);
          elsif g_eb(e) = u then v := g_ea(e);
          else v := null; end if;
          if v is not null and l_done(v) = 0
             and not (p_excl_a is not null
                      and ((u = p_excl_a and v = p_excl_b)
                           or (u = p_excl_b and v = p_excl_a)))
             and l_d(u) + g_ekm(e) * 1000 < l_d(v) then
            l_d(v) := l_d(u) + g_ekm(e) * 1000;
            l_prev(v) := u;
          end if;
        end;
      end loop;
    end loop;
    if l_d(p_tgt) >= gc_inf / 2 then
      return l_path;
    end if;
    i := p_tgt;
    while i is not null and i != p_src loop
      l_path := t_path(i) multiset union l_path;
      i := l_prev(i);
    end loop;
    l_path := t_path(p_src) multiset union l_path;
    return l_path;
  end g_dijkstra;

  -- walks the FW next-hop matrix into a node-index path
  function g_fw_path(p_src in pls_integer, p_tgt in pls_integer) return t_path is
    l_path t_path := t_path();
    l_node pls_integer := p_src;
  begin
    if g_dist(p_src || ':' || p_tgt) >= gc_inf / 2 then return l_path; end if;
    l_path := t_path(l_node);
    while l_node != p_tgt loop
      l_node := g_next(l_node || ':' || p_tgt);
      exit when l_node is null or l_node = -1;
      l_path.extend; l_path(l_path.count) := l_node;
    end loop;
    if l_path(l_path.count) != p_tgt then return t_path(); end if;
    return l_path;
  end g_fw_path;

  /**
   * Builds the per-variant artifacts from a node-index path: leg assignment
   * (smallest sufficient verified/approved/available trunk, amber + upgrade
   * request otherwise), per-leg ETA (65 km/h + 10 min handover) and cage
   * capacity note (70% packing efficiency, dog-cage reference).
   */
  procedure g_build_path(
    p_path    in t_path,
    p_req     in number,
    p_size    in varchar2,
    p_lat     in number,
    p_lng     in number,
    p_via     out varchar2,
    p_legs    out varchar2,
    p_ord     out sdo_ordinate_array,
    p_total_m out number,
    p_hops    out number,
    p_eta_min out number
  ) is
    l_legs varchar2(12000) := '[';
    l_ord  sdo_ordinate_array := sdo_ordinate_array();
    l_eta  number := 0;
  begin
    p_via := g_name(p_path(1));
    p_hops := p_path.count;
    l_ord.extend(2); l_ord(1) := p_lng; l_ord(2) := p_lat;
    l_ord.extend(2); l_ord(3) := g_lng(p_path(1)); l_ord(4) := g_lat(p_path(1));
    for i in 2 .. p_path.count loop
      declare
        a pls_integer := p_path(i - 1);
        b pls_integer := p_path(i);
        l_helper    varchar2(400);
        l_helper_id number;
        l_trunk     number;
        l_fitflg    varchar2(1) := 'Y';
        l_leg_km    number;
        l_leg_eta   number;
        l_cages     number;
      begin
        p_via := p_via || ' -> ' || g_name(b);
        l_ord.extend(2);
        l_ord(l_ord.count - 1) := g_lng(b);
        l_ord(l_ord.count)     := g_lat(b);
        begin
          select q.helper_name || ' - ' || q.vehicle_type || ' (' || q.trunk_size_cm || ' cm)',
                 q.id, q.trunk_size_cm
            into l_helper, l_helper_id, l_trunk
            from (
              select h.id, h.helper_name, h.vehicle_type, h.trunk_size_cm
                from ai_helper_routes r
                join ai_helpers h on h.id = r.helper_id
               where h.verified and h.approved and h.is_available
                 and least(r.from_store_id, r.to_store_id) = least(g_id(a), g_id(b))
                 and greatest(r.from_store_id, r.to_store_id) = greatest(g_id(a), g_id(b))
               order by case when trunk_size_cm >= p_req then 0 else 1 end, trunk_size_cm
            ) q
           where rownum = 1;
          l_fitflg := case when l_trunk >= p_req then 'Y' else 'N' end;
        exception
          when no_data_found then
            l_helper := 'no verified helper';
            l_helper_id := null;
            l_fitflg := 'N';
        end;
        if l_fitflg = 'N' and l_helper_id is not null then
          insert into ai_helper_upgrades (helper_id, required_trunk_cm, leg_label)
          select l_helper_id, p_req, g_name(a) || ' -> ' || g_name(b)
            from dual
           where not exists (select 1 from ai_helper_upgrades
                              where helper_id = l_helper_id and status = 'PENDING');
        end if;
        select max(floor(ct.cargo_volume_liters * 0.7 / c.volume_liters))
          into l_cages
          from ai_helper_vehicles v
          join ai_car_types ct on ct.id = v.car_type_id
          join ai_cage_types c on c.animal_type = 'dog' and c.size_name = p_size
         where v.helper_id = l_helper_id;
        l_leg_km  := round(g_h(a || ':' || b) / 1000, 1);
        l_leg_eta := round(l_leg_km / 65 * 60 + 10);
        l_eta     := l_eta + l_leg_eta;
        if i > 2 then l_legs := l_legs || ','; end if;
        l_legs := l_legs || json_object(
          'from'      value g_name(a),
          'to'        value g_name(b),
          'km'        value l_leg_km,
          'eta_min'   value l_leg_eta,
          'cages'     value l_cages,
          'by'        value l_helper,
          'helper_id' value l_helper_id,
          'fits'      value l_fitflg,
          'from_lng'  value g_lng(a),
          'from_lat'  value g_lat(a),
          'to_lng'    value g_lng(b),
          'to_lat'    value g_lat(b));
      end;
    end loop;
    l_legs := l_legs || ']';
    p_legs := l_legs;
    p_ord  := l_ord;
    p_total_m := g_h(p_path(1) || ':' || p_path(p_path.count));
    p_eta_min := round(l_eta);
  end g_build_path;

  -- session items top out at 4000 chars: keep the summary fields but drop
  -- the per-leg coordinates (they only matter for the snapping step, which
  -- reads the full JSON straight from the callback response / variant table)
  function g_compact_plan(p_full in varchar2) return varchar2 is
    l_legs varchar2(12000);
    l_out  varchar2(8000);
  begin
    select json_arrayagg(
             json_object('from' value j.from_name, 'to' value j.to_name,
                         'km' value j.km, 'eta_min' value j.eta_min,
                         'cages' value j.cages, 'by' value j.helper_by,
                         'helper_id' value j.helper_id, 'fits' value j.fits)
             order by j.rn)
      into l_legs
      from json_table(p_full, '$.legs[*]' columns (
             rn for ordinality,
             from_name varchar2(200) path '$.from',
             to_name   varchar2(200) path '$.to',
             km        number path '$.km',
             eta_min   number path '$.eta_min',
             cages     number path '$.cages',
             helper_by varchar2(400) path '$.by',
             helper_id number path '$.helper_id',
             fits      varchar2(1) path '$.fits')) j;
    select json_object(
             'ok' value 'Y',
             'variant' value json_value(p_full, '$.variant'),
             'distance_km' value json_value(p_full, '$.distance_km'),
             'hops' value json_value(p_full, '$.hops'),
             'via' value json_value(p_full, '$.via'),
             'legs' value json_query(l_legs, '$'),
             'direct_km' value json_value(p_full, '$.direct_km'),
             'eta_min' value json_value(p_full, '$.eta_min'),
             'nodes' value json_value(p_full, '$.nodes'))
      into l_out
      from dual;
    return l_out;
  end g_compact_plan;

  function has_route(p_from_id in number, p_to_id in number) return varchar2 is
    i pls_integer;
    j pls_integer;
  begin
    if g_n is null then g_load; end if;
    i := g_idx(p_from_id);
    j := g_idx(p_to_id);
    if i is null or j is null then return 'N'; end if;
    return case when g_dist(i || ':' || j) < gc_inf / 2 then 'Y' else 'N' end;
  end has_route;

  function plan_alternatives(
    p_lat         in number,
    p_lng         in number,
    p_target_id   in number,
    p_animal_size in varchar2
  ) return clob is
    l_src  pls_integer;
    l_tgt  pls_integer;
    l_best number;
    l_req  number;
    l_direct number;
    l_paths t_path := t_path(); -- dummy init, real ones below
    type t_paths is table of t_path;
    l_list t_paths := t_paths();
    l_seen t_flag;

    procedure add_path(p in t_path) is
      l_key varchar2(4000) := 'x';
    begin
      if p.count = 0 then return; end if;
      for i in 1 .. p.count loop l_key := l_key || '-' || p(i); end loop;
      if l_seen.exists(l_key) then return; end if;
      l_seen(l_key) := 1;
      l_list.extend; l_list(l_list.count) := p;
    end add_path;
  begin
    if p_lat is null or p_lng is null or p_target_id is null then
      return json_object('error' value 'Report an incident on the map or pick a registered animal first.');
    end if;
    g_load;
    l_tgt := g_idx(p_target_id);
    if l_tgt is null then
      return json_object('error' value 'Target help point has no coordinates.');
    end if;
    l_best := gc_inf;
    for i in 1 .. g_n loop
      declare d number := haversine_m(p_lat, p_lng, g_lat(i), g_lng(i));
      begin
        if d < l_best then l_best := d; l_src := i; end if;
      end;
    end loop;
    l_req := case upper(p_animal_size)
               when 'S' then 50
               when 'M' then 100
               when 'L' then 160
               else 100 end;
    l_direct := haversine_m(p_lat, p_lng, g_lat(l_tgt), g_lng(l_tgt));

    if g_dist(l_src || ':' || l_tgt) >= gc_inf / 2 then
      return json_object('error' value 'No route in the helper network - helpers need to register connecting segments.');
    end if;

    -- variant 0: the FW optimum; alternatives exclude one edge of it
    declare l_p0 t_path := g_fw_path(l_src, l_tgt);
    begin
      add_path(l_p0);
      for i in 2 .. least(l_p0.count, 8) loop
        add_path(g_dijkstra(l_src, l_tgt, p_excl_a => l_p0(i - 1), p_excl_b => l_p0(i)));
      end loop;
    end;

    -- build the variants
    if v('APP_SESSION') is not null then
      delete from ai_route_variants  where apex_session_id = to_number(v('APP_SESSION'));
      delete from ai_route_current   where apex_session_id = to_number(v('APP_SESSION'));
    end if;

    declare
      l_summaries clob := '[';
      l_first_legs varchar2(12000);
      l_first_summary varchar2(12000);
    begin
      for vi in 1 .. least(l_list.count, 3) loop
        declare
          l_via varchar2(2000); l_legs varchar2(12000);
          l_ord sdo_ordinate_array; l_total_m number; l_hops number; l_eta number;
          l_summary varchar2(12000);
        begin
          g_build_path(l_list(vi), l_req, upper(p_animal_size), p_lat, p_lng,
                       l_via, l_legs, l_ord, l_total_m, l_hops, l_eta);
          l_total_m := l_best + g_dist(l_src || ':' || l_tgt);
          l_summary := json_object(
            'ok' value 'Y', 'variant' value (vi - 1),
            'distance_km' value round(l_total_m / 1000, 1),
            'hops' value l_hops, 'via' value l_via,
            'legs' value json_query(l_legs, '$'),
            'direct_km' value round(l_direct / 1000, 1),
            'eta_min' value l_eta,
            'nodes' value g_n);
          if v('APP_SESSION') is not null then
            insert into ai_route_variants (apex_session_id, variant, plan_json)
            values (to_number(v('APP_SESSION')), vi - 1, l_summary);
            insert into ai_route_current (apex_session_id, variant, leg_no, geometry, distance_m, hops, via_names)
            values (to_number(v('APP_SESSION')), vi - 1, 0,
                    sdo_geometry(2002, 4326, null, sdo_elem_info_array(1, 2, 1), l_ord),
                    round(l_total_m), l_hops, l_via);
          end if;
          if vi > 1 then l_summaries := l_summaries || ','; end if;
          l_summaries := l_summaries || l_summary;
          if vi = 1 then
            l_first_legs := l_legs;
            l_first_summary := g_compact_plan(l_summary);
          end if;
        end;
      end loop;
      l_summaries := l_summaries || ']';
      apex_util.set_session_state('P24_PLAN', l_first_summary, p_commit => false);
      apex_util.set_session_state('P24_VARIANT', '0', p_commit => false);
      return json_object(
        'ok' value 'Y',
        'variants' value json_query(l_summaries, '$'),
        'legs'     value json_query(l_first_legs, '$'),
        'incident_lng' value p_lng,
        'incident_lat' value p_lat);
    end;
  end plan_alternatives;

  function select_variant(p_variant in number) return varchar2 is
    l_json clob;
  begin
    select plan_json into l_json
      from ai_route_variants
     where apex_session_id = to_number(v('APP_SESSION'))
       and variant = p_variant;
    apex_util.set_session_state('P24_PLAN', g_compact_plan(dbms_lob.substr(l_json, 12000, 1)), p_commit => false);
    apex_util.set_session_state('P24_VARIANT', to_char(p_variant), p_commit => false);
    return json_object(
      'ok' value 'Y', 'variant' value p_variant,
      'legs' value json_query(dbms_lob.substr(l_json, 12000, 1), '$.legs'));
  exception
    when no_data_found then
      return json_object('error' value 'Variant not found - plan again.');
  end select_variant;

  function plan_route(
    p_lat         in number,
    p_lng         in number,
    p_target_id   in number,
    p_animal_size in varchar2
  ) return varchar2 is
  begin
    -- legacy single-variant entry point: variant 0 of the alternatives
    declare
      l_full clob := plan_alternatives(p_lat, p_lng, p_target_id, p_animal_size);
      l_err varchar2(400);
    begin
      select json_value(l_full, '$.error') into l_err from dual;
      if l_err is not null then return json_object('error' value l_err); end if;
      return json_query(l_full, '$.variants[0]');
    end;
  end plan_route;
end ai_routing_pkg;
/
