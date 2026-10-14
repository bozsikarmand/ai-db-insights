create or replace package ai_routing_pkg as
  /**
   * Floyd-Warshall route planner over the rescue network.
   *
   * Graph: the 22 geolocated stores are the registered help points (nodes);
   * each node is connected to its k nearest neighbours (undirected), weighted
   * by haversine distance in metres. Floyd-Warshall (O(n^3)) computes all-pairs
   * shortest paths in pure PL/SQL collections; the next-hop matrix is walked
   * to reconstruct the route from the node nearest to the reported incident
   * to the selected help point. The path is persisted per APEX session as an
   * SDO_GEOMETRY LineString for the map layer, and the smallest verified
   * helper vehicle that fits the animal is assigned.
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
    p_animal_size in varchar2,
    p_k           in number default 3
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
    p_animal_size in varchar2,
    p_k           in number default 3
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
    l_h    t_mat;  -- raw haversine between every pair
    l_dist t_mat;  -- FW working matrix (kNN-masked)
    l_next t_mat;  -- next-hop matrix for reconstruction
    l_adj  t_flag;
    l_n      number;
    l_k      number := greatest(2, least(nvl(p_k, 3), 8));
    l_best   number;
    l_best_j pls_integer;
    l_src    pls_integer;
    l_tgt    pls_integer;
    l_total  number;
    l_via    varchar2(2000);
    l_geom   sdo_geometry;
    l_ord    sdo_ordinate_array := sdo_ordinate_array();
    l_steps  pls_integer := 0;
    l_node   pls_integer;
    l_req    number;
    l_vehicle varchar2(400);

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
        if i = j then
          l_h(i || ':' || j) := 0;
        else
          l_h(i || ':' || j) := haversine_m(l_lat(i), l_lng(i), l_lat(j), l_lng(j));
        end if;
      end loop;
    end loop;

    -- undirected k-nearest-neighbour adjacency (per node: k cheapest picks)
    for i in 1 .. l_n loop
      declare
        l_used t_flag;
      begin
        for pick in 1 .. least(l_k, l_n - 1) loop
          l_best := gc_inf; l_best_j := null;
          for j in 1 .. l_n loop
            if j != i and not l_used.exists(j) and l_h(i || ':' || j) < l_best then
              l_best := l_h(i || ':' || j); l_best_j := j;
            end if;
          end loop;
          exit when l_best_j is null;
          l_used(l_best_j) := true;
          l_adj(i || ':' || l_best_j) := true;
          l_adj(l_best_j || ':' || i) := true;  -- undirected
        end loop;
      end;
    end loop;

    -- initial working matrix: edge = haversine, non-edge = infinity
    for i in 1 .. l_n loop
      for j in 1 .. l_n loop
        if i = j then
          l_dist(i || ':' || j) := 0;
          l_next(i || ':' || j) := j;
        elsif l_adj.exists(i || ':' || j) then
          l_dist(i || ':' || j) := l_h(i || ':' || j);
          l_next(i || ':' || j) := j;
        else
          l_dist(i || ':' || j) := gc_inf;
          l_next(i || ':' || j) := -1;  -- null would delete the assoc-array key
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
      return json_object('error' value 'No route in the k-nearest network - raise connectivity (k).');
    end if;

    -- reconstruct the node path src -> tgt
    l_via := l_name(l_src);
    l_node := l_src;
    l_ord.extend(2); l_ord(1) := p_lng; l_ord(2) := p_lat;      -- incident first
    l_ord.extend(2); l_ord(3) := l_lng(l_src); l_ord(4) := l_lat(l_src);
    l_steps := 1;
    while l_node != l_tgt loop
      l_node := l_next(l_node || ':' || l_tgt);
      exit when l_node is null or l_node = -1;
      l_steps := l_steps + 1;
      l_via := l_via || ' -> ' || l_name(l_node);
      l_ord.extend(2);
      l_ord(l_ord.count - 1) := l_lng(l_node);
      l_ord(l_ord.count)     := l_lat(l_node);
    end loop;
    l_total := l_best + l_dist(l_src || ':' || l_tgt);

    l_geom := sdo_geometry(2002, 4326, null, sdo_elem_info_array(1, 2, 1), l_ord);

    -- smallest verified vehicle that fits the animal
    l_req := case upper(p_animal_size)
               when 'S' then 50
               when 'M' then 100
               when 'L' then 160
               else 100 end;
    begin
      select helper_name || ' - ' || vehicle_type || ' (' || trunk_size_cm || ' cm trunk)'
        into l_vehicle
        from ai_helpers
       where verified
         and trunk_size_cm >= l_req
       order by trunk_size_cm, helper_name
       fetch first 1 row only;
    exception
      when no_data_found then
        l_vehicle := 'No verified helper vehicle fits a ' || upper(p_animal_size) || '-sized animal';
    end;

    merge into ai_route_current t
    using (select to_number(v('APP_SESSION')) sid from dual) s
       on (t.apex_session_id = s.sid)
     when matched then
       update set geometry = l_geom, distance_m = round(l_total), hops = l_steps,
                  via_names = l_via, updated_date = sysdate
     when not matched then
       insert (apex_session_id, geometry, distance_m, hops, via_names)
       values (s.sid, l_geom, round(l_total), l_steps, l_via);

    return json_object(
      'ok'          value 'Y',
      'distance_km' value round(l_total / 1000, 1),
      'hops'        value l_steps,
      'via'         value l_via,
      'vehicle'     value l_vehicle,
      'nodes'       value l_n,
      'k'           value l_k);
  end plan_route;
end ai_routing_pkg;
/
