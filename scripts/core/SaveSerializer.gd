class_name SaveSerializer
extends RefCounted

const MIN_LER: float = -0.25
const MAX_LER: float = 100.0
const SAVE_DIR: String = "user://saves"

static func clamp_ler(raw_val: float) -> float:
	return clampf(raw_val, MIN_LER, MAX_LER)

static func ensure_save_dir() -> void:
	if not DirAccess.dir_exists_absolute(SAVE_DIR):
		DirAccess.make_dir_recursive_absolute(SAVE_DIR)

static func save_game(slot_name: String) -> String:
	ensure_save_dir()
	var clean_name: String = slot_name.strip_edges().replace(" ", "_")
	if clean_name == "":
		clean_name = "quicksave"
	if not clean_name.ends_with(".psim"):
		clean_name += ".psim"

	var cities_payload: Dictionary = {}
	for c_id in GameState.cities_dict.keys():
		cities_payload[c_id] = serialize_city(GameState.cities_dict[c_id])

	var nations_payload: Dictionary = {}
	for n_id in GameState.nations_dict.keys():
		var n: NationData = GameState.nations_dict[n_id]
		nations_payload[n_id] = {
			"nation_id": n.nation_id,
			"display_name": n.display_name,
			"is_ai": n.is_ai,
			"current_era": n.current_era,
			"treasury": n.treasury,
			"intel_points": n.intel_points,
			"stockpiles": n.stockpiles.duplicate(true),
			"unlocked_techs": n.unlocked_techs.duplicate(),
			"active_tech_id": n.active_tech_id,
			"tech_progress_rp": n.tech_progress_rp,
			"human_landings_count": n.human_landings_count,
			"elo_rating": n.elo_rating,
			"total_population": n.total_population
		}

	var root_dict: Dictionary = {
		"header": {
			"version": "3.1",
			"data_manifest_hash": DataRegistry.data_manifest_hash,
			"current_physics_tick": GameState.current_physics_tick,
			"current_logic_tick": GameState.current_logic_tick,
			"current_daily_tick": GameState.current_daily_tick
		},
		"active_city_id": GameState.active_city_id,
		"player_nation_id": GameState.player_nation_id,
		"nations": nations_payload,
		"cities": cities_payload
	}

	var file := FileAccess.open(SAVE_DIR + "/" + clean_name, FileAccess.WRITE)
	if file == null:
		return "Error writing " + clean_name
	file.store_string(JSON.stringify(root_dict))
	file.close()
	return "Saved match to %s!" % clean_name

static func load_game(file_name: String) -> String:
	var full_path: String = SAVE_DIR + "/" + file_name
	if not FileAccess.file_exists(full_path):
		return "Save file not found: " + file_name
	var file := FileAccess.open(full_path, FileAccess.READ)
	if file == null:
		return "Could not open " + file_name
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		return "Corrupted .psim save file!"

	var header: Dictionary = parsed.get("header", {})
	GameState.current_physics_tick = int(header.get("current_physics_tick", 0))
	GameState.current_logic_tick = int(header.get("current_logic_tick", 0))
	GameState.current_daily_tick = int(header.get("current_daily_tick", 0))
	GameState.active_city_id = String(parsed.get("active_city_id", "city_capital"))

	var nations_in: Dictionary = parsed.get("nations", {})
	for n_id in nations_in.keys():
		var nd: Dictionary = nations_in[n_id]
		var n: NationData = GameState.nations_dict.get(n_id, NationData.new())
		n.nation_id = String(nd.get("nation_id", n_id))
		n.display_name = String(nd.get("display_name", n_id))
		n.is_ai = bool(nd.get("is_ai", false))
		n.current_era = int(nd.get("current_era", 1))
		n.treasury = float(nd.get("treasury", 5000.0))
		n.intel_points = float(nd.get("intel_points", 100.0))
		n.stockpiles = nd.get("stockpiles", {}).duplicate(true)
		n.unlocked_techs.assign(nd.get("unlocked_techs", []))
		n.active_tech_id = String(nd.get("active_tech_id", ""))
		n.tech_progress_rp = float(nd.get("tech_progress_rp", 0.0))
		n.human_landings_count = int(nd.get("human_landings_count", 0))
		n.elo_rating = float(nd.get("elo_rating", 1000.0))
		n.total_population = int(nd.get("total_population", 2500))
		GameState.nations_dict[n_id] = n

	var cities_in: Dictionary = parsed.get("cities", {})
	for c_id in cities_in.keys():
		GameState.cities_dict[c_id] = deserialize_city(cities_in[c_id])

	return "Loaded %s (Day %d)!" % [file_name, GameState.current_daily_tick]

static func serialize_city(city: CityData) -> Dictionary:
	var roads_out: Array = []
	for coord in city.road_graph.road_tiles.keys():
		roads_out.append({"x": coord.x, "y": coord.y, "type": city.road_graph.road_tiles[coord], "era": city.road_graph.historic_eras.get(coord, 1)})
	var bldgs_out: Array = []
	for b in city.placed_buildings.values():
		var orig: Vector2i = b["origin"]
		bldgs_out.append({"building_id": b["building_id"], "x": orig.x, "y": orig.y, "era_built": b.get("era_built", 1), "output_buffer": b.get("output_buffer", 0.0)})
	return {
		"city_id": city.city_id,
		"display_name": city.display_name,
		"province_id": city.province_id,
		"owner_nation_id": city.owner_nation_id,
		"grid_size": city.grid_size,
		"logistics_efficiency_rating": clamp_ler(city.logistics_efficiency_rating),
		"snapshot_ler": clamp_ler(city.snapshot_ler),
		"days_since_micro_exit": city.days_since_micro_exit,
		"city_unrest": clampf(city.city_unrest, 0.0, 100.0),
		"riot_immunity_ticks": city.riot_immunity_ticks,
		"strike_shock_cooldown_ticks": city.strike_shock_cooldown_ticks,
		"cyber_lockdown_ticks": city.cyber_lockdown_ticks,
		"power_factor": city.power_factor,
		"water_factor": city.water_factor,
		"population": city.population,
		"roads": roads_out,
		"buildings": bldgs_out
	}

static func deserialize_city(data: Dictionary) -> CityData:
	var city := CityData.new()
	city.city_id = data.get("city_id", "")
	city.display_name = data.get("display_name", "Capital")
	city.province_id = data.get("province_id", "")
	city.owner_nation_id = data.get("owner_nation_id", "")
	city.grid_size = int(data.get("grid_size", 256))
	city.logistics_efficiency_rating = clamp_ler(float(data.get("logistics_efficiency_rating", 50.0)))
	city.snapshot_ler = clamp_ler(float(data.get("snapshot_ler", 50.0)))
	city.days_since_micro_exit = int(data.get("days_since_micro_exit", 0))
	city.city_unrest = clampf(float(data.get("city_unrest", 0.0)), 0.0, 100.0)
	city.riot_immunity_ticks = int(data.get("riot_immunity_ticks", 0))
	city.strike_shock_cooldown_ticks = int(data.get("strike_shock_cooldown_ticks", 0))
	city.cyber_lockdown_ticks = int(data.get("cyber_lockdown_ticks", 0))
	city.power_factor = float(data.get("power_factor", 1.0))
	city.water_factor = float(data.get("water_factor", 1.0))
	city.population = int(data.get("population", 2500))
	WorldGen.generate_city_terrain(city)
	for r in data.get("roads", []):
		city.road_graph.add_road_tile(Vector2i(int(r["x"]), int(r["y"])), String(r["type"]), int(r.get("era", 1)))
	for b in data.get("buildings", []):
		MicroCitySim.place_building(city, String(b["building_id"]), Vector2i(int(b["x"]), int(b["y"])), int(b.get("era_built", 1)), true)
	return city