class_name CityData
extends RefCounted

var city_id: String = ""
var display_name: String = ""
var province_id: String = ""
var owner_nation_id: String = ""
var grid_size: int = 256

var logistics_efficiency_rating: float = 50.0
var snapshot_ler: float = 50.0
var days_since_micro_exit: int = 0

var city_unrest: float = 0.0
var riot_immunity_ticks: int = 0
var strike_shock_cooldown_ticks: int = 0
var cyber_lockdown_ticks: int = 0

var power_factor: float = 1.0
var water_factor: float = 1.0
var population: int = 2500
var grid_tiles: Array = []
var buildings: Dictionary = {}

var road_graph: RoadGraph = RoadGraph.new()
var zones: Dictionary = {}              # Vector2i -> String ("residential", "commercial", "industrial", "agriculture")
var placed_buildings: Dictionary = {}   # int -> Dictionary (instance data)
var occupied_tiles: Dictionary = {}     # Vector2i -> int (building instance id)
var next_building_uid: int = 1

var commuters: Array[Dictionary] = []
var freight_vehicles: Array[Dictionary] = []
var trip_efficiency_samples: Array[float] = []