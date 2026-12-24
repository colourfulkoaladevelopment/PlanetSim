class_name MicroCitySim
extends RefCounted

static func bootstrap_starter_city(city: CityData) -> void:
    if not city.road_graph.road_tiles.is_empty():
        return
    # Starter main street + cross street around center (128, 128)
    for x in range(118, 139):
        city.road_graph.add_road_tile(Vector2i(x, 128), "dirt_path", 1)
    for y in range(120, 136):
        city.road_graph.add_road_tile(Vector2i(128, y), "dirt_path", 1)

    # Starter Well, Farm, and Caravan Export Gate
    place_building(city, "village_well", Vector2i(126, 127), 1, true)
    place_building(city, "subsistence_farm", Vector2i(121, 124), 1, true)
    place_building(city, "caravan_gate", Vector2i(137, 126), 1, true)

    # Starter Residential & Industrial Zones
    for x in range(122, 127):
        city.zones[Vector2i(x, 129)] = "residential"
    for x in range(130, 134):
        city.zones[Vector2i(x, 129)] = "industrial"

static func place_building(city: CityData, building_id: String, origin: Vector2i, era: int, free_setup: bool = false) -> bool:
    var b_def: Dictionary = DataRegistry.get_building(building_id)
    if b_def.is_empty():
        return false
    var fp: Array = b_def.get("footprint_tiles", [1, 1])
    var w: int = int(fp[0])
    var h: int = int(fp[1])
    for dx in range(w):
        for dy in range(h):
            var tile := origin + Vector2i(dx, dy)
            if not city.road_graph.is_valid_coord(tile):
                return false
            if city.road_graph.has_road(tile) or city.occupied_tiles.has(tile):
                return false

    var nation: NationData = GameState.nations_dict.get(city.owner_nation_id, null)
    var cost: float = float(b_def.get("build_cost_treasury", 100.0))
    if not free_setup and nation != null:
        if nation.treasury < cost:
            return false
        nation.treasury -= cost

    var uid: int = city.next_building_uid
    city.next_building_uid += 1
    city.placed_buildings[uid] = {
        "uid": uid,
        "building_id": building_id,
        "origin": origin,
        "size": Vector2i(w, h),
        "era_built": era,
        "output_buffer": 0.0,
        "output_resource": _get_primary_output(b_def)
    }
    for dx in range(w):
        for dy in range(h):
            var tile := origin + Vector2i(dx, dy)
            city.occupied_tiles[tile] = uid
            city.zones.erase(tile)
    return true

static func _get_primary_output(b_def: Dictionary) -> String:
    var outputs: Dictionary = b_def.get("outputs_daily", {})
    for key in outputs.keys():
        return String(key)
    return ""

static func step_physics(city: CityData) -> void:
    # Move commuter agents along paths (1 physics step = 1.0 game minute at 1x)
    for i in range(city.commuters.size() - 1, -1, -1):
        var agent: Dictionary = city.commuters[i]
        var path: PackedVector2Array = agent["path"]
        var idx: int = int(agent["path_idx"])
        if idx >= path.size():
            city.commuters.remove_at(i)
            continue
        var tile := Vector2i(int(path[idx].x), int(path[idx].y))
        var road_id: String = city.road_graph.road_tiles.get(tile, "dirt_path")
        var road_def: Dictionary = DataRegistry.get_road(road_id)
        var base_min: float = float(road_def.get("base_minutes_per_tile", 1.0))
        var slowdown: float = clampf(1.0 - (city.road_graph.get_congestion_ratio(tile) * 0.70), 0.15, 1.0)
        var speed_tiles_per_min: float = slowdown / maxf(0.05, base_min)
        agent["progress"] = float(agent["progress"]) + speed_tiles_per_min
        agent["elapsed_min"] = float(agent["elapsed_min"]) + 1.0
        while float(agent["progress"]) >= 1.0 and idx < path.size():
            city.road_graph.add_vehicle_load(tile, -0.25)
            agent["progress"] = float(agent["progress"]) - 1.0
            idx += 1
            agent["path_idx"] = idx
            if idx < path.size():
                var next_tile := Vector2i(int(path[idx].x), int(path[idx].y))
                city.road_graph.add_vehicle_load(next_tile, 0.25)

    # Move freight vehicles along paths
    for i in range(city.freight_vehicles.size() - 1, -1, -1):
        var veh: Dictionary = city.freight_vehicles[i]
        var path: PackedVector2Array = veh["path"]
        var idx: int = int(veh["path_idx"])
        if idx >= path.size():
            _complete_freight_delivery(city, veh)
            city.freight_vehicles.remove_at(i)
            continue
        var tile := Vector2i(int(path[idx].x), int(path[idx].y))
        var road_id: String = city.road_graph.road_tiles.get(tile, "dirt_path")
        var road_def: Dictionary = DataRegistry.get_road(road_id)
        var base_min: float = float(road_def.get("base_minutes_per_tile", 1.0))
        var slowdown: float = clampf(1.0 - (city.road_graph.get_congestion_ratio(tile) * 0.70), 0.15, 1.0)
        var speed_tiles_per_min: float = slowdown / maxf(0.05, base_min)
        veh["progress"] = float(veh["progress"]) + speed_tiles_per_min
        veh["actual_min"] = float(veh["actual_min"]) + 1.0
        while float(veh["progress"]) >= 1.0 and idx < path.size():
            city.road_graph.add_vehicle_load(tile, -0.60)
            veh["progress"] = float(veh["progress"]) - 1.0
            idx += 1
            veh["path_idx"] = idx
            if idx < path.size():
                var next_tile := Vector2i(int(path[idx].x), int(path[idx].y))
                city.road_graph.add_vehicle_load(next_tile, 0.60)

static func _complete_freight_delivery(city: CityData, veh: Dictionary) -> void:
    var nation: NationData = GameState.nations_dict.get(city.owner_nation_id, null)
    var res_id: String = String(veh["resource_id"])
    var payload: float = float(veh["payload"])
    if nation != null and res_id != "":
        nation.stockpiles[res_id] = float(nation.stockpiles.get(res_id, 0.0)) + payload
    var ideal: float = float(veh["ideal_min"])
    var actual: float = maxf(1.0, float(veh["actual_min"]))
    var eff: float = clampf(ideal / actual, 0.05, 1.0)
    city.trip_efficiency_samples.append(eff)
    if city.trip_efficiency_samples.size() > 64:
        city.trip_efficiency_samples.pop_front()

static func step_logic_hour(city: CityData, logic_tick: int) -> void:
    var hour: int = logic_tick % 24
    # Grow empty zoned tiles adjacent to roads
    if hour % 6 == 0:
        for coord in city.zones.keys():
            if city.occupied_tiles.has(coord) or city.road_graph.has_road(coord):
                continue
            if city.road_graph.find_nearest_road_tile(coord, 3).x >= 0:
                var z_type: String = city.zones[coord]
                var b_map := {
                    "residential": "elder_council",
                    "industrial": "timber_camp",
                    "commercial": "granary",
                    "agriculture": "subsistence_farm"
                }
                var auto_id: String = b_map.get(z_type, "")
                if auto_id != "":
                    place_building(city, auto_id, coord, 1, true)
                    if z_type == "residential":
                        city.population += 100
                    break

    # Spawn morning commuters at 07:00
    if hour == 7:
        _spawn_commuters(city)

    # Hourly factory production & freight vehicle dispatch
    var edge_nodes: Array[Vector2i] = []
    for b in city.placed_buildings.values():
        var b_def: Dictionary = DataRegistry.get_building(b["building_id"])
        if b_def.get("category", "") == "edge_node":
            edge_nodes.append(b["origin"])

    for b in city.placed_buildings.values():
        var b_def: Dictionary = DataRegistry.get_building(b["building_id"])
        var out_res: String = String(b["output_resource"])
        if out_res == "":
            continue
        var daily_out: float = float(b_def.get("outputs_daily", {}).get(out_res, 0.0))
        b["output_buffer"] = float(b["output_buffer"]) + (daily_out / 24.0)
        var spawn_thresh: float = maxf(1.0, minf(10.0, daily_out * 0.8))
        if float(b["output_buffer"]) >= spawn_thresh and not edge_nodes.is_empty() and city.freight_vehicles.size() < 80:
            var target_edge: Vector2i = edge_nodes[0]
            var path := city.road_graph.get_path_coords(b["origin"], target_edge)
            if path.size() >= 2:
                var ideal_min: float = _calc_ideal_minutes(city, path)
                var payload: float = minf(float(b["output_buffer"]), 10.0)
                b["output_buffer"] = float(b["output_buffer"]) - payload
                var start_tile := Vector2i(int(path[0].x), int(path[0].y))
                city.road_graph.add_vehicle_load(start_tile, 0.60)
                city.freight_vehicles.append({
                    "resource_id": out_res,
                    "payload": payload,
                    "path": path,
                    "path_idx": 0,
                    "progress": 0.0,
                    "ideal_min": ideal_min,
                    "actual_min": 0.0
                })

static func _spawn_commuters(city: CityData) -> void:
    var homes: Array[Vector2i] = []
    var jobs: Array[Vector2i] = []
    for b in city.placed_buildings.values():
        var b_def: Dictionary = DataRegistry.get_building(b["building_id"])
        var cat: String = b_def.get("category", "")
        if cat == "civic":
            homes.append(b["origin"])
        elif cat == "industrial" or cat == "agriculture" or cat == "commercial":
            jobs.append(b["origin"])
    if homes.is_empty() or jobs.is_empty():
        return
    for i in range(mini(12, homes.size() * 2)):
        if city.commuters.size() >= 120:
            break
        var h: Vector2i = homes[i % homes.size()]
        var j: Vector2i = jobs[i % jobs.size()]
        var path := city.road_graph.get_path_coords(h, j)
        if path.size() >= 2:
            var start_tile := Vector2i(int(path[0].x), int(path[0].y))
            city.road_graph.add_vehicle_load(start_tile, 0.25)
            city.commuters.append({
                "path": path,
                "path_idx": 0,
                "progress": 0.0,
                "elapsed_min": 0.0
            })

static func _calc_ideal_minutes(city: CityData, path: PackedVector2Array) -> float:
    var total: float = 0.0
    for p in path:
        var coord := Vector2i(int(p.x), int(p.y))
        var road_id: String = city.road_graph.road_tiles.get(coord, "dirt_path")
        var road_def: Dictionary = DataRegistry.get_road(road_id)
        total += float(road_def.get("base_minutes_per_tile", 1.0))
    return maxf(1.0, total)

static func step_daily_ler(city: CityData) -> void:
    var mean_eff: float = 0.70
    if not city.trip_efficiency_samples.is_empty():
        var sum_eff: float = 0.0
        for v in city.trip_efficiency_samples:
            sum_eff += v
        mean_eff = sum_eff / float(city.trip_efficiency_samples.size())
    var base_flow: float = mean_eff * 72.0
    var utility_score: float = ((city.power_factor * 0.5) + (city.water_factor * 0.3) + 0.2) * 20.0
    var raw_ler: float = base_flow + utility_score
    LogisticsBridge.update_city_ler(city.city_id, raw_ler)