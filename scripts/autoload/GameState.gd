extends Node

signal state_initialized

var current_physics_tick: int = 0
var current_logic_tick: int = 0
var current_daily_tick: int = 0
var current_monthly_tick: int = 0

var truce_daily_ticks_remaining: int = 0
var referendum_cooldown_daily_ticks: int = 0

var player_nation_id: String = "nation_player"
var active_city_id: String = "city_capital"

var nations_dict: Dictionary = {}
var provinces_dict: Dictionary = {}
var cities_dict: Dictionary = {}
var divisions_dict: Dictionary = {}
var alliances_dict: Dictionary = {}

func _ready() -> void:
	init_new_match(1)

func init_new_match(starting_era: int = 1) -> void:
	current_physics_tick = 0
	current_logic_tick = 0
	current_daily_tick = 0
	current_monthly_tick = 0
	truce_daily_ticks_remaining = 0
	referendum_cooldown_daily_ticks = 0

	nations_dict.clear()
	provinces_dict.clear()
	cities_dict.clear()
	divisions_dict.clear()
	alliances_dict.clear()

	var player := NationData.new()
	player.nation_id = player_nation_id
	player.display_name = "United Sovereign Republic"
	player.owner_peer_id = 1
	player.is_ai = false
	player.current_era = clampi(starting_era, 1, 8)
	player.treasury = 15000.0
	player.intel_points = 100.0
	player.total_population = 4700
	player.stockpiles = {
		"grain": 1200.0,
		"rations": 400.0,
		"consumer_goods": 300.0,
		"timber": 800.0,
		"stone": 600.0,
		"refined_fuel": 0.0,
		"microchips": 0.0,
		"heavy_munitions": 0.0
	}
	nations_dict[player.nation_id] = player

	var prov1 := ProvinceData.new()
	prov1.province_id = "prov_01"
	prov1.display_name = "Heartland Province"
	prov1.owner_nation_id = player.nation_id
	prov1.terrain_type = "plains"
	prov1.neighbor_province_ids = ["prov_02"]
	prov1.city_ids = ["city_capital"]
	provinces_dict[prov1.province_id] = prov1

	var prov2 := ProvinceData.new()
	prov2.province_id = "prov_02"
	prov2.display_name = "Eastern Coast Province"
	prov2.owner_nation_id = player.nation_id
	prov2.terrain_type = "plains"
	prov2.neighbor_province_ids = ["prov_01"]
	prov2.city_ids = ["city_port"]
	provinces_dict[prov2.province_id] = prov2

	var cap := CityData.new()
	cap.city_id = "city_capital"
	cap.display_name = "New Alexandria"
	cap.province_id = prov1.province_id
	cap.owner_nation_id = player.nation_id
	cap.grid_size = 256
	cap.logistics_efficiency_rating = 50.0
	cap.snapshot_ler = 50.0
	cap.population = 2500
	cities_dict[cap.city_id] = cap

	var port_city := CityData.new()
	port_city.city_id = "city_port"
	port_city.display_name = "Port Aurelia"
	port_city.province_id = prov2.province_id
	port_city.owner_nation_id = player.nation_id
	port_city.grid_size = 256
	port_city.logistics_efficiency_rating = 54.0
	port_city.snapshot_ler = 54.0
	port_city.population = 2200
	MicroCitySim.bootstrap_starter_city(port_city)
	cities_dict[port_city.city_id] = port_city

	active_city_id = "city_capital"
	LogisticsBridge.init_default_network()
	state_initialized.emit()

func get_player_nation() -> NationData:
	return nations_dict.get(player_nation_id, null)

func get_active_city() -> CityData:
	return cities_dict.get(active_city_id, null)