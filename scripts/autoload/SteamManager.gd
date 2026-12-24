extends Node

signal achievement_unlocked(ach_id: String)

var steam_initialized: bool = false
var unlocked_achievements: Dictionary = {}

func _ready() -> void:
	if Engine.has_singleton("Steam"):
		var steam_obj: Object = Engine.get_singleton("Steam")
		var init_res: Dictionary = steam_obj.call("steamInitEx", false, 480)
		steam_initialized = (int(init_res.get("status", 1)) == 0)

func unlock_achievement(ach_id: String) -> void:
	if unlocked_achievements.has(ach_id):
		return
	unlocked_achievements[ach_id] = true
	achievement_unlocked.emit(ach_id)
	if steam_initialized and Engine.has_singleton("Steam"):
		var steam_obj: Object = Engine.get_singleton("Steam")
		steam_obj.call("setAchievement", ach_id)
		steam_obj.call("storeStats")

func upload_ranked_elo(new_elo: float) -> void:
	if DataRegistry.DEMONSTRATION_MODE:
		return
	if steam_initialized and Engine.has_singleton("Steam"):
		var steam_obj: Object = Engine.get_singleton("Steam")
		steam_obj.call("uploadLeaderboardScore", int(roundf(new_elo)), true)