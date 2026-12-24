extends Node

signal ler_updated(city_id: String, new_ler: float)
signal active_city_changed(new_city_id: String)

var regional_splines: Array[Dictionary] = []

func _ready() -> void:
	TickEngine.macro_daily_tick.connect(_on_macro_daily_tick)

func init_default_network() -> void:
	regional_splines = [
		{
			"id": "spline_01",
			"from_id": "city_capital",
			"to_id": "city_port",
			"type": "highway",
			"level": 1,
			"capacity": 400.0,
			"load": 140.0,
			"is_sabotaged": false
		},
		{
			"id": "spline_02",
			"from_id": "city_capital",
			"to_id": "depot_north",
			"type": "rail",
			"level": 1,
			"capacity": 800.0,
			"load": 210.0,
			"is_sabotaged": false
		},
		{
			"id": "spline_03",
			"from_id": "city_port",
			"to_id": "depot_north",
			"type": "power",
			"level": 1,
			"capacity": 500.0,
			"load": 180.0,
			"is_sabotaged": false
		}
	]

func switch_active_city(target_city_id: String) -> void:
	if not GameState.cities_dict.has(target_city_id):
		return
	var old_city: CityData = GameState.get_active_city()
	if old_city != null and old_city.city_id != target_city_id:
		# Step 1: Micro -> Macro Freeze (return in-transit freight cargo & free visual agents)
		old_city.snapshot_ler = SaveSerializer.clamp_ler(old_city.logistics_efficiency_rating)
		old_city.days_since_micro_exit = 0
		for veh in old_city.freight_vehicles:
			var res_id: String = String(veh.get("resource_id", ""))
			var payload: float = float(veh.get("payload", 0.0))
			for b in old_city.placed_buildings.values():
				if b.get("output_resource", "") == res_id:
					b["output_buffer"] = float(b.get("output_buffer", 0.0)) + payload
					break
		old_city.freight_vehicles.clear()
		old_city.commuters.clear()

	GameState.active_city_id = target_city_id
	var new_city: CityData = GameState.get_active_city()
	if new_city != null:
		# Step 2: Macro -> Micro Warmup (ensure starter layout + 60-step warmup burst)
		MicroCitySim.bootstrap_starter_city(new_city)
		for step in range(60):
			if step == 0:
				MicroCitySim.step_logic_hour(new_city, GameState.current_logic_tick)
			MicroCitySim.step_physics(new_city)

	active_city_changed.emit(target_city_id)

func _on_macro_daily_tick(_daily_tick: int) -> void:
	for city in GameState.cities_dict.values():
		if city.city_id != GameState.active_city_id:
			MacroCitySim.step_background_daily(city)

func update_city_ler(city_id: String, raw_ler: float) -> float:
	var city: CityData = GameState.cities_dict.get(city_id, null)
	if city == null:
		return 50.0
	city.logistics_efficiency_rating = SaveSerializer.clamp_ler(raw_ler)
	ler_updated.emit(city_id, city.logistics_efficiency_rating)
	return city.logistics_efficiency_rating

func get_national_average_ler(nation_id: String) -> float:
	var total: float = 0.0
	var count: int = 0
	for city in GameState.cities_dict.values():
		if city.owner_nation_id == nation_id:
			total += city.logistics_efficiency_rating
			count += 1
	if count == 0:
		return 50.0
	return SaveSerializer.clamp_ler(total / float(count))