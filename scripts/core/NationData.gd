class_name NationData
extends RefCounted

var nation_id: String = ""
var display_name: String = ""
var owner_peer_id: int = 1
var is_ai: bool = false
var ai_difficulty: String = "sovereign"
var ai_personality: String = "balanced"

var current_era: int = 1
var treasury: float = 5000.0
var intel_points: float = 100.0
var stockpiles: Dictionary = {}

var unlocked_techs: Array[String] = []
var active_tech_id: String = ""
var tech_progress_rp: float = 0.0

var default_days_count: int = 0
var restructuring_recovery_ticks: int = 0
var rd_freeze_ticks: int = 0
var is_major_economy: bool = false

var alliance_id: String = ""
var human_landings_count: int = 0
var contributed_colonists: int = 0
var elo_rating: float = 1000.0

var active_espionage_op: Dictionary = {}
var espionage_cooldowns: Dictionary = {}
var ex_ally_embargoes: Dictionary = {}

var total_population: int = 2500
var surplus_colonist_pool: int = 0
