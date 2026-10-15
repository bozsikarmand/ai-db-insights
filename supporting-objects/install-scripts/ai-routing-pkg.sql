create or replace package ai_routing_pkg as
  /**
   * Floyd-Warshall route planner over the REGISTERED HELPER SEGMENT network.
   *
   * Graph: the geolocated stores are the registered help points (nodes); an
   * edge exists between two nodes when at least one VERIFIED helper covers
   * that point-to-point segment (ai_helper_routes). Edge weight is the
   * haversine distance in metres. Floyd-Warshall (O(n^3)) runs in pure PL/SQL
   * collections; the next-hop matrix is walked to reconstruct the best chain
   * from the node nearest the reported incident to the selected help point.
   * Each leg is assigned its covering helper with the smallest trunk that
   * fits the animal. The path is persisted per APEX session as an
   * SDO_GEOMETRY LineString for the map layer.
   */

  function haversine_m(
    p_lat1 in number, p_lng1 in number,
    p_lat2 in number, p_lng2 in number
  ) return number;

  -- plans and stores the route; returns a JSON summary (ok/error)
  function plan_route(
    p_lat         in number,
    p_lng         in number,
    p_target_id   in number,
    p_animal_size in varchar2
  ) return varchar2;
end ai_routing_pkg;
/

create or replace package body ai_routing_pkg as
  gc_inf constant number := 1e15;
  gc_pi  constant number := 3.14159265358979;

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

  function plan_route(
    p_lat         in number,
    p_lng         in number,
    p_target_id   in number,
    p_animal_size in varchar2
  ) return varchar2 is
    type t_ints is table of number        index by pls_integer;
    type t_txts is table of varchar2(200) index by pls_integer;
    type t_nums is table of number        index by pls_integer;
    type t_mat  is table of number        index by varchar2(20);
    type t_flag is table of boolean       index by varchar2(20);

    l_id   t_ints;
    l_name t_txts;
    l_lat  t_nums;
    l_lng  t_nums;
    l_h    t_mat;
    l_dist t_mat;
    l_next t_mat;
    l_edge t_flag;
    l_n      number;
    l_src    pls_integer;
    l_tgt    pls_integer;
    l_best   number;
    l_node   pls_integer;
    l_total  number;
    l_direct number;
    l_req    number;
    l_via    varchar2(2000);
    l_legs   varchar2(4000) := '[]';
    l_geom   sdo_geometry;
    l_ord    sdo_ordinate_array := sdo_ordinate_array();
    l_steps  pls_integer := 0;
    l_fit    boolean;

    function idx(p_id in number) return pls_integer is
    begin
      for i in 1 .. l_n loop
        if l_id(i) = p_id then return i; end if;
      end loop;
      return null;
    end idx;
  begin
    if p_lat is null or p_lng is null or p_target_id is null then
      return json_object('error' value 'Report an incident on the map and pick a help point first.');
    end if;

    select store_id, store_name, latitude, longitude
      bulk collect into l_id, l_name, l_lat, l_lng
      from stores
     where latitude is not null and longitude is not null
     order by store_id;
    l_n := l_id.count;
    l_tgt := idx(p_target_id);
    if l_tgt is null then
      return json_object('error' value 'Target help point has no coordinates.');
    end if;

    -- nearest node to the reported incident
    l_best := gc_inf;
    for i in 1 .. l_n loop
      declare d number := haversine_m(p_lat, p_lng, l_lat(i), l_lng(i));
      begin
        if d < l_best then l_best := d; l_src := i; end if;
      end;
    end loop;

    -- full haversine matrix
    for i in 1 .. l_n loop
      for j in 1 .. l_n loop
        l_h(i || ':' || j) := case when i = j then 0
                                   else haversine_m(l_lat(i), l_lng(i), l_lat(j), l_lng(j)) end;
      end loop;
    end loop;

    -- edges: segments covered by VERIFIED helpers (undirected)
    for r in (
      select distinct least(r.from_store_id, r.to_store_id) a,
                      greatest(r.from_store_id, r.to_store_id) b
        from ai_helper_routes r
        join ai_helpers h on h.id = r.helper_id
       where h.verified
    ) loop
      declare
        i pls_integer := idx(r.a);
        j pls_integer := idx(r.b);
      begin
        if i is not null and j is not null then
          l_edge(i || ':' || j) := true;
          l_edge(j || ':' || i) := true;
        end if;
      end;
    end loop;

    -- working matrix: edge = distance, non-edge = infinity (-1 sentinel keys)
    for i in 1 .. l_n loop
      for j in 1 .. l_n loop
        if i = j then
          l_dist(i || ':' || j) := 0;
          l_next(i || ':' || j) := j;
        elsif l_edge.exists(i || ':' || j) then
          l_dist(i || ':' || j) := l_h(i || ':' || j);
          l_next(i || ':' || j) := j;
        else
          l_dist(i || ':' || j) := gc_inf;
          l_next(i || ':' || j) := -1;
        end if;
      end loop;
    end loop;

    -- Floyd-Warshall core
    for k in 1 .. l_n loop
      for i in 1 .. l_n loop
        if l_dist(i || ':' || k) < gc_inf then
          for j in 1 .. l_n loop
            if l_dist(k || ':' || j) < gc_inf
               and l_dist(i || ':' || k) + l_dist(k || ':' || j) < l_dist(i || ':' || j) then
              l_dist(i || ':' || j) := l_dist(i || ':' || k) + l_dist(k || ':' || j);
              l_next(i || ':' || j) := l_next(i || ':' || k);
            end if;
          end loop;
        end if;
      end loop;
    end loop;

    if l_dist(l_src || ':' || l_tgt) >= gc_inf / 2 then
      return json_object('error' value 'No route in the helper network - helpers need to register connecting segments.');
    end if;

    -- reconstruct the chain, building legs with per-leg helper assignment
    l_req := case upper(p_animal_size)
               when 'S' then 50
               when 'M' then 100
               when 'L' then 160
               else 100 end;
    l_via := l_name(l_src);
    l_legs := '[';
    l_ord.extend(2); l_ord(1) := p_lng; l_ord(2) := p_lat;
    l_ord.extend(2); l_ord(3) := l_lng(l_src); l_ord(4) := l_lat(l_src);
    l_steps := 1;
    l_node := l_src;
    while l_node != l_tgt loop
      declare
        l_prev   pls_integer := l_node;
        l_leg_km number;
        l_helper    varchar2(400);
        l_helper_id number;
        l_fitflg    varchar2(1) := 'Y';
      begin
        l_node := l_next(l_prev || ':' || l_tgt);
        exit when l_node is null or l_node = -1;
        l_steps := l_steps + 1;
        l_via := l_via || ' -> ' || l_name(l_node);
        l_ord.extend(2);
        l_ord(l_ord.count - 1) := l_lng(l_node);
        l_ord(l_ord.count)     := l_lat(l_node);

        -- the helper for the prev->current leg: smallest verified trunk that
        -- fits the animal; fall back to the smallest trunk with a warning flag
        declare l_trunk number;
        begin
          select helper_name || ' - ' || vehicle_type || ' (' || trunk_size_cm || ' cm)',
                 id,
                 trunk_size_cm
            into l_helper, l_helper_id, l_trunk
            from (
              select h.id, h.helper_name, h.vehicle_type, h.trunk_size_cm
                from ai_helper_routes r
                join ai_helpers h on h.id = r.helper_id
               where h.verified
                 and least(r.from_store_id, r.to_store_id) = least(l_id(l_prev), l_id(l_node))
                 and greatest(r.from_store_id, r.to_store_id) = greatest(l_id(l_prev), l_id(l_node))
               order by case when trunk_size_cm >= l_req then 0 else 1 end, trunk_size_cm
            )
           where rownum = 1;
          l_fitflg := case when l_trunk >= l_req then 'Y' else 'N' end;
        exception
          when no_data_found then
            l_helper := 'no verified helper';
            l_helper_id := null;
            l_fitflg := 'N';
        end;

        -- the helper covering this leg is asked to upgrade instead of being
        -- dropped: one pending request per helper at a time
        if l_fitflg = 'N' and l_helper_id is not null then
          insert into ai_helper_upgrades (helper_id, required_trunk_cm, leg_label)
          select l_helper_id, l_req, l_name(l_prev) || ' -> ' || l_name(l_node)
            from dual
           where not exists (select 1 from ai_helper_upgrades
                              where helper_id = l_helper_id
                                and status = 'PENDING');
        end if;
        l_leg_km := round(l_h(l_prev || ':' || l_node) / 1000, 1);
        if l_steps > 2 then l_legs := l_legs || ','; end if;
        l_legs := l_legs || json_object(
          'from'      value l_name(l_prev),
          'to'        value l_name(l_node),
          'km'        value l_leg_km,
          'by'        value l_helper,
          'helper_id' value l_helper_id,
          'fits'      value l_fitflg,
          'from_lng'  value l_lng(l_prev),
          'from_lat'  value l_lat(l_prev),
          'to_lng'    value l_lng(l_node),
          'to_lat'    value l_lat(l_node));
      end;
    end loop;
    l_legs := l_legs || ']';
    l_total := l_best + l_dist(l_src || ':' || l_tgt);
    l_direct := haversine_m(p_lat, p_lng, l_lat(l_tgt), l_lng(l_tgt));

    l_geom := sdo_geometry(2002, 4326, null, sdo_elem_info_array(1, 2, 1), l_ord);

    if v('APP_SESSION') is not null then
      -- leg 0: straight baseline, replaced leg-by-leg by the road-snapping
      delete from ai_route_current where apex_session_id = to_number(v('APP_SESSION'));
      insert into ai_route_current (apex_session_id, leg_no, geometry, distance_m, hops, via_names)
      values (to_number(v('APP_SESSION')), 0, l_geom, round(l_total), l_steps, l_via);
    end if;

    return json_object(
      'ok'          value 'Y',
      'distance_km' value round(l_total / 1000, 1),
      'hops'        value l_steps,
      'via'         value l_via,
      'legs'        value json_query(l_legs, '$'),
      'direct_km'   value round(l_direct / 1000, 1),
      'incident_lng' value p_lng,
      'incident_lat' value p_lat,
      'nodes'       value l_n);
  end plan_route;
end ai_routing_pkg;
/
