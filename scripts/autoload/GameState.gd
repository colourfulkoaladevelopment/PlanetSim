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

	# 1. Player Nation
	var player := _create_nation(player_nation_id, "United Sovereign Republic", false, "sovereign", starting_era, 15000.0, 600.0)
	# 2. AI Rival 1: Aurelian Empire
	var ai_1 := _create_nation("nation_aurelia", "Aurelian Empire", true, "sovereign", starting_era, 14000.0, 500.0)
	# 3. AI Rival 2: Nordic Combine
	var ai_2 := _create_nation("nation_nordic", "Nordic Combine", true, "hegemon", starting_era, 14500.0, 500.0)

	# 6-Province World Map Graph
	_add_province("prov_01", "Heartland Province", player.nation_id, "plains", ["prov_02", "prov_03"], ["city_capital"])
	_add_province("prov_02", "Eastern Coast", player.nation_id, "plains", ["prov_01", "prov_04"], ["city_port"])
	_add_province("prov_03", "Iron Mountains", ai_1.nation_id, "mountains", ["prov_01", "prov_04", "prov_05"], ["city_ironhold"])
	_add_province("prov_04", "Aurelian Delta", ai_1.nation_id, "urban_city", ["prov_02", "prov_03", "prov_06"], ["city_aurelia_cap"])
	_add_province("prov_05", "Frostwatch Hills", ai_2.nation_id, "hills", ["prov_03", "prov_06"], [])
	_add_province("prov_06", "Nordic Fjord", ai_2.nation_id, "forest", ["prov_04", "prov_05"], ["city_nordic_cap"])

	_add_city("city_capital", "New Alexandria", "prov_01", player.nation_id, 50.0, 2500)
	_add_city("city_port", "Port Aurelia", "prov_02", player.nation_id, 54.0, 2200)
	_add_city("city_ironhold", "Ironhold", "prov_03", ai_1.nation_id, 48.0, 2100)
	_add_city("city_aurelia_cap", "Nova Roma", "prov_04", ai_1.nation_id, 55.0, 2800)
	_add_city("city_nordic_cap", "Valhalla Prime", "prov_06", ai_2.nation_id, 52.0, 2600)

	# Starter Divisions
	WarfareSim.recruit_division(player.nation_id, "prov_01", "militia_infantry")
	WarfareSim.recruit_division(ai_1.nation_id, "prov_03", "militia_infantry")
	WarfareSim.recruit_division(ai_2.nation_id, "prov_06", "militia_infantry")

	active_city_id = "city_capital"
	LogisticsBridge.init_default_network()
	state_initialized.emit()

func _create_nation(id: String, n_name: String, is_ai_flag: bool, diff: String, era: int, cash: float, intel: float) -> NationData:
	var n := NationData.new()
	n.nation_id = id
	n.display_name = n_name
	n.owner_peer_id = 0 if is_ai_flag else 1
	n.is_ai = is_ai_flag
	n.ai_difficulty = diff
	n.current_era = clampi(era, 1, 8)
	n.treasury = cash
	n.intel_points = intel
	n.total_population = 4700
	n.stockpiles = {"grain": 1200.0, "rations": 400.0, "consumer_goods": 300.0, "timber": 800.0, "stone": 600.0, "refined_fuel": 250.0, "microchips": 50.0, "heavy_munitions": 200.0}
	nations_dict[id] = n
	return n

func _add_province(id: String, p_name: String, owner_id: String, terrain: String, neighbors: Array[String], cities: Array[String]) -> void:
	var p := ProvinceData.new()
	p.province_id = id
	p.display_name = p_name
	p.owner_nation_id = owner_id
	p.terrain_type = terrain
	p.neighbor_province_ids = neighbors
	p.city_ids = cities
	provinces_dict[id] = p

func _add_city(id: String, c_name: String, prov_id: String, owner_id: String, ler: float, pop: int) -> void:
	var c := CityData.new()
	c.city_id = id
	c.display_name = c_name
	c.province_id = prov_id
	c.owner_nation_id = owner_id
	c.logistics_efficiency_rating = ler
	c.snapshot_ler = ler
	c.population = pop
	MicroCitySim.bootstrap_starter_city(c)
	cities_dict[id] = c

func get_player_nation() -> NationData:
	return nations_dict.get(player_nation_id, null)

func get_active_city() -> CityData:
	return cities_dict.get(active_city_id, null)