class_name WarfareSim
extends RefCounted

static var wars: Dictionary = {}			# "nationA|nationB" -> true
static var opinions: Dictionary = {}		# "nationA|nationB" -> int
static var next_div_uid: int = 1

static func _pair_key(a: String, b: String) -> String:
	return (a + "|" + b) if a < b else (b + "|" + a)

static func is_at_war(a: String, b: String) -> bool:
	if a == b or a == "" or b == "":
		return false
	if GameState.truce_daily_ticks_remaining > 0:
		return false
	return wars.get(_pair_key(a, b), false)

static func declare_war(attacker_id: String, defender_id: String) -> void:
	if attacker_id == defender_id or GameState.truce_daily_ticks_remaining > 0:
		return
	var att: NationData = GameState.nations_dict.get(attacker_id, null)
	var def_n: NationData = GameState.nations_dict.get(defender_id, null)
	if att != null and def_n != null and att.alliance_id != "" and att.alliance_id == def_n.alliance_id:
		return
	wars[_pair_key(attacker_id, defender_id)] = true
	opinions[_pair_key(attacker_id, defender_id)] = -100

static func offer_peace(a: String, b: String) -> void:
	wars.erase(_pair_key(a, b))
	opinions[_pair_key(a, b)] = 0

static func recruit_division(nation_id: String, province_id: String, unit_id: String) -> DivisionData:
	var nation: NationData = GameState.nations_dict.get(nation_id, null)
	var prov: ProvinceData = GameState.provinces_dict.get(province_id, null)
	var u_def: Dictionary = DataRegistry.get_unit(unit_id)
	if nation == null or prov == null or u_def.is_empty():
		return null
	if prov.owner_nation_id != nation_id:
		return null
	var cost: float = float(u_def.get("treasury_cost", 400.0))
	if nation.treasury < cost:
		return null
	nation.treasury -= cost

	var div := DivisionData.new()
	div.division_id = "div_%03d" % next_div_uid
	next_div_uid += 1
	div.display_name = "%s #%d" % [String(u_def.get("display_name", "Division")), next_div_uid - 1]
	div.owner_nation_id = nation_id
	div.province_id = province_id
	div.domain = String(u_def.get("domain", "land"))
	div.brigade_slots = [unit_id]
	var stats: Dictionary = u_def.get("stats", {})
	div.hardness = float(stats.get("hardness", 0.0))
	div.organization = 100.0
	div.hp = 100.0
	div.supply_readiness = 1.0
	div.fuel_readiness = 1.0
	GameState.divisions_dict[div.division_id] = div
	prov.stationed_division_ids.append(div.division_id)
	return div

static func move_division(div_id: String, target_province_id: String) -> bool:
	var div: DivisionData = GameState.divisions_dict.get(div_id, null)
	var target_prov: ProvinceData = GameState.provinces_dict.get(target_province_id, null)
	if div == null or target_prov == null:
		return false
	var cur_prov: ProvinceData = GameState.provinces_dict.get(div.province_id, null)
	if cur_prov == null or not (target_province_id in cur_prov.neighbor_province_ids):
		return false
	if div.fuel_readiness < 0.30 and div.domain != "land":
		return false

	# Check if friendly/allied or at war
	var target_owner: String = target_prov.owner_nation_id
	if target_owner != div.owner_nation_id and not is_at_war(div.owner_nation_id, target_owner):
		return false

	cur_prov.stationed_division_ids.erase(div_id)
	div.province_id = target_province_id
	target_prov.stationed_division_ids.append(div_id)

	# Unopposed province capture
	if target_owner != div.owner_nation_id and _get_enemy_divisions_in_province(target_prov, div.owner_nation_id).is_empty():
		_capture_province(target_prov, div.owner_nation_id)
	return true

static func _get_enemy_divisions_in_province(prov: ProvinceData, friendly_nation_id: String) -> Array[DivisionData]:
	var enemies: Array[DivisionData] = []
	for d_id in prov.stationed_division_ids:
		var d: DivisionData = GameState.divisions_dict.get(d_id, null)
		if d != null and is_at_war(friendly_nation_id, d.owner_nation_id):
			enemies.append(d)
	return enemies

static func _capture_province(prov: ProvinceData, new_owner_id: String) -> void:
	prov.owner_nation_id = new_owner_id
	for c_id in prov.city_ids:
		var city: CityData = GameState.cities_dict.get(c_id, null)
		if city != null:
			city.owner_nation_id = new_owner_id
			LogisticsBridge.update_city_ler(c_id, city.logistics_efficiency_rating - 20.0)

static func step_warfare_daily() -> void:
	# Update supply & fuel readiness for all divisions via BFS to nearest friendly city
	for div in GameState.divisions_dict.values():
		_update_division_supply(div)

	# Resolve combat in contested provinces
	for prov in GameState.provinces_dict.values():
		var by_nation: Dictionary = {}
		for d_id in prov.stationed_division_ids:
			var d: DivisionData = GameState.divisions_dict.get(d_id, null)
			if d != null:
				if not by_nation.has(d.owner_nation_id):
					by_nation[d.owner_nation_id] = []
				by_nation[d.owner_nation_id].append(d)

		if by_nation.size() >= 2:
			var factions: Array = by_nation.keys()
			var n_a: String = String(factions[0])
			var n_b: String = String(factions[1])
			if is_at_war(n_a, n_b):
				_resolve_province_battle(prov, by_nation[n_a], by_nation[n_b])

		# Passive infrastructure regeneration when peaceful
		if by_nation.size() <= 1 and prov.infrastructure_integrity < 1.0:
			prov.infrastructure_integrity = minf(1.0, prov.infrastructure_integrity + 0.01)

static func _update_division_supply(div: DivisionData) -> void:
	var best_city_ler: float = _find_nearest_supply_city_ler(div.province_id, div.owner_nation_id)
	var prov: ProvinceData = GameState.provinces_dict.get(div.province_id, null)
	var infra: float = prov.infrastructure_integrity if prov else 1.0
	var supply_ratio: float = clampf((best_city_ler / 50.0) * infra, 0.15, 1.0)
	div.supply_readiness = supply_ratio

	var nation: NationData = GameState.nations_dict.get(div.owner_nation_id, null)
	var u_def: Dictionary = DataRegistry.get_unit(div.brigade_slots[0]) if not div.brigade_slots.is_empty() else {}
	var fuel_req: float = float(u_def.get("daily_supply_consumption", {}).get("refined_fuel", 0.0))
	if fuel_req <= 0.0:
		div.fuel_readiness = 1.0
	elif nation != null:
		var fuel_avail: float = float(nation.stockpiles.get("refined_fuel", 0.0))
		if fuel_avail >= fuel_req:
			nation.stockpiles["refined_fuel"] = fuel_avail - fuel_req
			div.fuel_readiness = clampf(supply_ratio, 0.35, 1.0)
		else:
			div.fuel_readiness = 0.15
	if div.supply_readiness < 0.50:
		div.hp = maxf(10.0, div.hp - 2.5)
	elif div.organization < 100.0:
		div.organization = minf(100.0, div.organization + 8.0)

static func _find_nearest_supply_city_ler(start_prov_id: String, owner_id: String) -> float:
	var visited: Dictionary = {start_prov_id: true}
	var queue: Array[String] = [start_prov_id]
	while not queue.is_empty():
		var cur_id: String = queue.pop_front()
		var prov: ProvinceData = GameState.provinces_dict.get(cur_id, null)
		if prov == null or prov.owner_nation_id != owner_id:
			continue
		for c_id in prov.city_ids:
			var city: CityData = GameState.cities_dict.get(c_id, null)
			if city != null:
				return maxf(0.0, city.logistics_efficiency_rating)
		for nb in prov.neighbor_province_ids:
			if not visited.has(nb):
				visited[nb] = true
				queue.append(nb)
	return 10.0

static func _resolve_province_battle(prov: ProvinceData, group_a: Array, group_b: Array) -> void:
	prov.infrastructure_integrity = maxf(0.05, prov.infrastructure_integrity - 0.04)
	var atk_a: float = _sum_group_attack(group_a, group_b)
	var def_b: float = _sum_group_defense(group_b, prov.terrain_type)
	var atk_b: float = _sum_group_attack(group_b, group_a)
	var def_a: float = _sum_group_defense(group_a, prov.terrain_type)

	var hit_a: float = 4.0 if atk_a > def_b else 1.0
	var hit_b: float = 4.0 if atk_b > def_a else 1.0
	var dmg_to_b: float = (atk_a / maxf(10.0, def_b)) * hit_a * 6.5
	var dmg_to_a: float = (atk_b / maxf(10.0, def_a)) * hit_b * 6.5

	for d in group_b:
		d.organization = maxf(0.0, d.organization - dmg_to_b)
		d.hp = maxf(0.0, d.hp - (dmg_to_b * 0.25))
	for d in group_a:
		d.organization = maxf(0.0, d.organization - dmg_to_a)
		d.hp = maxf(0.0, d.hp - (dmg_to_a * 0.25))

	# Retreat broken divisions (< 10.0 org)
	_retreat_broken(prov, group_b, String(group_a[0].owner_nation_id))
	_retreat_broken(prov, group_a, String(group_b[0].owner_nation_id))

static func _sum_group_attack(attackers: Array, defenders: Array) -> float:
	var avg_hard: float = 0.0
	for d in defenders:
		avg_hard += d.hardness
	avg_hard /= maxf(1.0, float(defenders.size()))
	var total: float = 0.0
	for a in attackers:
		var u_def: Dictionary = DataRegistry.get_unit(a.brigade_slots[0])
		var stats: Dictionary = u_def.get("stats", {})
		var raw: float = (float(stats.get("soft_attack", 15.0)) * (1.0 - avg_hard)) + (float(stats.get("hard_attack", 10.0)) * avg_hard)
		total += raw * a.supply_readiness * (a.hp / 100.0)
	return total

static func _sum_group_defense(defenders: Array, terrain: String) -> float:
	var t_mod: float = 1.0
	if terrain == "urban_city":
		t_mod = 1.45
	elif terrain == "mountains":
		t_mod = 1.55
	elif terrain == "hills":
		t_mod = 1.30
	elif terrain == "forest":
		t_mod = 1.20
	var total: float = 0.0
	for d in defenders:
		var u_def: Dictionary = DataRegistry.get_unit(d.brigade_slots[0])
		var stats: Dictionary = u_def.get("stats", {})
		total += float(stats.get("defense", 20.0)) * t_mod * d.supply_readiness * (d.hp / 100.0)
	return total

static func _retreat_broken(prov: ProvinceData, group: Array, victor_nation_id: String) -> void:
	var all_broken: bool = true
	for d in group:
		if d.organization >= 10.0 and d.hp > 5.0:
			all_broken = false
			break
	if not all_broken:
		return
	var loser_id: String = String(group[0].owner_nation_id)
	var retreat_id: String = ""
	for nb in prov.neighbor_province_ids:
		var nb_p: ProvinceData = GameState.provinces_dict.get(nb, null)
		if nb_p != null and nb_p.owner_nation_id == loser_id:
			retreat_id = nb
			break
	for d in group.duplicate():
		prov.stationed_division_ids.erase(d.division_id)
		if retreat_id != "":
			d.province_id = retreat_id
			d.organization = 25.0
			GameState.provinces_dict[retreat_id].stationed_division_ids.append(d.division_id)
		else:
			GameState.divisions_dict.erase(d.division_id)
	if prov.owner_nation_id == loser_id:
		_capture_province(prov, victor_nation_id)

static func launch_cyber_blackout(attacker_id: String, target_city_id: String) -> String:
	var att: NationData = GameState.nations_dict.get(attacker_id, null)
	var city: CityData = GameState.cities_dict.get(target_city_id, null)
	if att == null or city == null:
		return "Invalid target."
	if att.intel_points < 500.0:
		return "Need 500 Intel Points for Power Grid Cyberattack!"
	if city.cyber_lockdown_ticks > 0:
		return "Target city has active Cyber Lockdown Immunity (%dd left)." % city.cyber_lockdown_ticks
	att.intel_points -= 500.0
	city.cyber_lockdown_ticks = 30
	LogisticsBridge.update_city_ler(target_city_id, city.logistics_efficiency_rating - 15.0)
	return "CYBER BLACKOUT HIT %s! (-15.0 LER, 30d lockdown active)" % city.display_name

static func launch_orbital_strike(attacker_id: String, target_city_id: String) -> String:
	var att: NationData = GameState.nations_dict.get(attacker_id, null)
	var city: CityData = GameState.cities_dict.get(target_city_id, null)
	if att == null or city == null:
		return "Invalid target."
	if att.treasury < 5000.0 or att.intel_points < 250.0:
		return "Need $5,000 Treasury & 250 Intel for Strategic Strike!"
	att.treasury -= 5000.0
	att.intel_points -= 250.0
	var prov: ProvinceData = GameState.provinces_dict.get(city.province_id, null)
	if prov != null:
		prov.infrastructure_integrity = 0.10
	if city.strike_shock_cooldown_ticks == 0:
		city.city_unrest = clampf(city.city_unrest + 25.0, 0.0, 100.0)
		city.strike_shock_cooldown_ticks = 30
		return "STRATEGIC STRIKE HIT %s! (+25.0 Unrest, Infra -> 10%%)" % city.display_name
	return "STRATEGIC STRIKE HIT %s! (Shock cooldown active: +0 Unrest)" % city.display_name