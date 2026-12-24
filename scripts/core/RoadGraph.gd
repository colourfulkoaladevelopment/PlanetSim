class_name RoadGraph
extends RefCounted

const GRID_SIZE: int = 256

var astar: AStar2D = AStar2D.new()
var road_tiles: Dictionary = {}       # Vector2i -> road_type_id (String)
var edge_loads: Dictionary = {}       # Vector2i -> float (effective_vehicle_load)
var historic_eras: Dictionary = {}    # Vector2i -> int (era built)

func _coord_to_id(coord: Vector2i) -> int:
    return coord.y * GRID_SIZE + coord.x

func _id_to_coord(id: int) -> Vector2i:
    return Vector2i(id % GRID_SIZE, int(id / GRID_SIZE))

func is_valid_coord(coord: Vector2i) -> bool:
    return coord.x >= 0 and coord.x < GRID_SIZE and coord.y >= 0 and coord.y < GRID_SIZE

func has_road(coord: Vector2i) -> bool:
    return road_tiles.has(coord)

func add_road_tile(coord: Vector2i, road_type_id: String, era_built: int = 1) -> void:
    if not is_valid_coord(coord):
        return
    var id: int = _coord_to_id(coord)
    road_tiles[coord] = road_type_id
    if not historic_eras.has(coord):
        historic_eras[coord] = era_built
    if not edge_loads.has(coord):
        edge_loads[coord] = 0.0

    var road_def: Dictionary = DataRegistry.get_road(road_type_id)
    var base_min: float = float(road_def.get("base_minutes_per_tile", 1.0))
    if not astar.has_point(id):
        astar.add_point(id, Vector2(coord), base_min)
    else:
        astar.set_point_weight_scale(id, base_min)

    for dir in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
        var neighbor: Vector2i = coord + dir
        if road_tiles.has(neighbor):
            var n_id: int = _coord_to_id(neighbor)
            if not astar.are_points_connected(id, n_id):
                astar.connect_points(id, n_id, true)

func remove_road_tile(coord: Vector2i) -> void:
    if not road_tiles.has(coord):
        return
    var id: int = _coord_to_id(coord)
    road_tiles.erase(coord)
    edge_loads.erase(coord)
    historic_eras.erase(coord)
    if astar.has_point(id):
        astar.remove_point(id)

func add_vehicle_load(coord: Vector2i, delta: float) -> void:
    if edge_loads.has(coord):
        edge_loads[coord] = maxf(0.0, float(edge_loads[coord]) + delta)
        _update_tile_weight(coord)

func _update_tile_weight(coord: Vector2i) -> void:
    var road_type_id: String = road_tiles.get(coord, "dirt_path")
    var road_def: Dictionary = DataRegistry.get_road(road_type_id)
    var base_min: float = float(road_def.get("base_minutes_per_tile", 1.0))
    var lanes: float = float(road_def.get("lanes_per_direction", 1))
    var capacity: float = maxf(1.0, lanes * 1.25)
    var load_val: float = float(edge_loads.get(coord, 0.0))
    var congestion_ratio: float = load_val / capacity
    var slowdown: float = clampf(1.0 - (congestion_ratio * 0.70), 0.15, 1.0)
    var actual_min: float = base_min / slowdown
    var id: int = _coord_to_id(coord)
    if astar.has_point(id):
        astar.set_point_weight_scale(id, actual_min)

func get_congestion_ratio(coord: Vector2i) -> float:
    if not road_tiles.has(coord):
        return 0.0
    var road_def: Dictionary = DataRegistry.get_road(road_tiles[coord])
    var lanes: float = float(road_def.get("lanes_per_direction", 1))
    var capacity: float = maxf(1.0, lanes * 1.25)
    return float(edge_loads.get(coord, 0.0)) / capacity

func find_nearest_road_tile(origin: Vector2i, max_radius: int = 3) -> Vector2i:
    if road_tiles.has(origin):
        return origin
    for r in range(1, max_radius + 1):
        for dx in range(-r, r + 1):
            for dy in range(-r, r + 1):
                var candidate := origin + Vector2i(dx, dy)
                if road_tiles.has(candidate):
                    return candidate
    return Vector2i(-1, -1)

func get_path_coords(start_tile: Vector2i, end_tile: Vector2i) -> PackedVector2Array:
    var start_road := find_nearest_road_tile(start_tile, 3)
    var end_road := find_nearest_road_tile(end_tile, 3)
    if start_road.x < 0 or end_road.x < 0:
        return PackedVector2Array()
    var s_id := _coord_to_id(start_road)
    var e_id := _coord_to_id(end_road)
    if not astar.has_point(s_id) or not astar.has_point(e_id):
        return PackedVector2Array()
    return astar.get_point_path(s_id, e_id)