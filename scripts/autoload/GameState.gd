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

    var prov := ProvinceData.new()
    prov.province_id = "prov_01"
    prov.display_name = "Heartland Province"
    prov.owner_nation_id = player.nation_id
    prov.terrain_type = "plains"
    prov.city_ids = [active_city_id]
    provinces_dict[prov.province_id] = prov

    var cap := CityData.new()
    cap.city_id = active_city_id
    cap.display_name = "New Alexandria"
    cap.province_id = prov.province_id
    cap.owner_nation_id = player.nation_id
    cap.grid_size = 256
    cap.logistics_efficiency_rating = 50.0
    cap.snapshot_ler = 50.0
    cap.population = 2500
    cities_dict[cap.city_id] = cap

    state_initialized.emit()

func get_player_nation() -> NationData:
    return nations_dict.get(player_nation_id, null)

func get_active_city() -> CityData:
    return cities_dict.get(active_city_id, null)
