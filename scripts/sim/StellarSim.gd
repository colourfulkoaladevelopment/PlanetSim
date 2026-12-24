class_name StellarSim
extends RefCounted

const RING_REQUIRED_UNITS: float = 98000.0

static var ring_delivered_units: Dictionary = {}   # nation_id -> float (0..98000)
static var vanguard_progress: Dictionary = {}	  # nation_id -> float (0..100)
static var active_vanguards: Dictionary = {}	   # nation_id -> Array[int] (remaining construction days)
static var active_expeditions: Dictionary = {}	 # nation_id -> Array[Dictionary]

static func get_ring_percent(nation_id: String) -> float:
	return clampf((float(ring_delivered_units.get(nation_id, 0.0)) / RING_REQUIRED_UNITS) * 100.0, 0.0, 100.0)

static func get_vanguard_percent(nation_id: String) -> float:
	return clampf(float(vanguard_progress.get(nation_id, 0.0)), 0.0, 100.0)

static func get_launch_window_bonus() -> float:
	return sin((float(GameState.current_daily_tick) / 180.0) * TAU) * 0.10

static func compute_expedition_success_chance(nation: NationData) -> float:
	if nation == null:
		return 0.65
	var base_tech: float = 0.65
	for t_id in ["antimatter_ion_drive", "closed_ecology_domes", "magnetic_radiation_shielding"]:
		if t_id in nation.unlocked_techs:
			base_tech += 0.08
	var avg_ler: float = LogisticsBridge.get_national_average_ler(nation.nation_id)
	var quality_factor: float = clampf(0.70 + (avg_ler / 250.0), 0.70, 1.10)
	var window_bonus: float = get_launch_window_bonus()
	return clampf((base_tech * quality_factor) + window_bonus, 0.15, 0.98)

static func boost_orbital_ring_test(nation_id: String, add_units: float = 25000.0) -> void:
	var cur: float = float(ring_delivered_units.get(nation_id, 0.0))
	ring_delivered_units[nation_id] = minf(RING_REQUIRED_UNITS, cur + add_units)
	if get_ring_percent(nation_id) >= 100.0:
		SteamManager.unlock_achievement("ACH_ORBITAL_RING")

static func launch_robotic_vanguard(nation_id: String) -> String:
	var nation: NationData = GameState.nations_dict.get(nation_id, null)
	if nation == null or nation.current_era < 8:
		return "Requires Era 8 (Stellar)!"
	if get_ring_percent(nation_id) < 100.0:
		return "Orbital Ring must reach 100% first!"
	if nation.treasury < 5000.0:
		return "Need $5,000 Treasury for Robotic Vanguard launch!"
	nation.treasury -= 5000.0
	if not active_vanguards.has(nation_id):
		active_vanguards[nation_id] = []
	active_vanguards[nation_id].append(30)
	return "Robotic Vanguard Fleet launched! Arrives at exoplanet in 30 days (+34% subsystems)."

static func launch_human_colony_expedition(nation_id: String) -> String:
	var nation: NationData = GameState.nations_dict.get(nation_id, null)
	if nation == null or nation.current_era < 8:
		return "Requires Era 8 (Stellar)!"
	if get_vanguard_percent(nation_id) < 100.0:
		return "Robotic Vanguard subsystems must reach 100% first!"
	if nation.human_landings_count == 4 and not VictoryManager.can_launch_fifth_expedition(nation_id):
		return "Allied Boarding Window active! Wait for allies (>= 1,000 pop) or window expiry."
	if nation.treasury < 15000.0:
		return "Need $15,000 Treasury for Human Colony Expedition!"

	nation.treasury -= 15000.0
	var chance: float = compute_expedition_success_chance(nation)
	if not active_expeditions.has(nation_id):
		active_expeditions[nation_id] = []
	active_expeditions[nation_id].append({
		"days_left": 15,
		"success_chance": chance
	})
	return "Human Colony Ship launched! Touchdown in 15 days (Success Chance: %d%%)." % int(chance * 100.0)

static func step_stellar_daily() -> void:
	for nation in GameState.nations_dict.values():
		var n_id: String = nation.nation_id
		if nation.current_era >= 8:
			# Passive tether lift from active cities
			for city in GameState.cities_dict.values():
				if city.owner_nation_id == n_id and city.logistics_efficiency_rating > 0.0:
					var lift: float = 500.0 * clampf(city.logistics_efficiency_rating / 50.0, 0.0, 1.5)
					ring_delivered_units[n_id] = minf(RING_REQUIRED_UNITS, float(ring_delivered_units.get(n_id, 0.0)) + lift)

		# Advance Robotic Vanguards
		if active_vanguards.has(n_id):
			var fleets: Array = active_vanguards[n_id]
			for i in range(fleets.size() - 1, -1, -1):
				fleets[i] = int(fleets[i]) - 1
				if int(fleets[i]) <= 0:
					fleets.remove_at(i)
					var next_v: float = minf(100.0, float(vanguard_progress.get(n_id, 0.0)) + 34.0)
					vanguard_progress[n_id] = next_v
					if next_v >= 100.0:
						SteamManager.unlock_achievement("ACH_ROBOT_VANGUARD")

		# Advance Human Colony Expeditions
		if active_expeditions.has(n_id):
			var exps: Array = active_expeditions[n_id]
			for i in range(exps.size() - 1, -1, -1):
				var exp_data: Dictionary = exps[i]
				exp_data["days_left"] = int(exp_data["days_left"]) - 1
				if int(exp_data["days_left"]) <= 0:
					exps.remove_at(i)
					if randf() <= float(exp_data["success_chance"]):
						nation.human_landings_count += 1
						if nation.human_landings_count == 4:
							VictoryManager.trigger_boarding_window_if_needed(n_id)
					else:
						for city in GameState.cities_dict.values():
							if city.owner_nation_id == n_id:
								city.city_unrest = clampf(city.city_unrest + 20.0, 0.0, 100.0)