class_name EconomySim
extends RefCounted

static var income_tax_rate: float = 0.18
static var corporate_tax_rate: float = 0.20
static var tariff_rate: float = 0.10
static var rd_funding_slider: float = 0.20
static var economic_law: String = "free_market"
static var crop_rotation_enabled: bool = false
static var sustainable_forestry_enabled: bool = false

static var last_gross_daily_rev: float = 0.0
static var last_net_daily_treasury: float = 0.0
static var last_daily_rp: float = 0.0

static func step_national_daily(nation: NationData) -> void:
	if nation == null:
		return

	# Sync total population from owned cities
	var pop_sum: int = 0
	var bldg_maint: float = 0.0
	var ind_output_val: float = 0.0
	var tourism_rev: float = 0.0
	var intel_gain: float = 0.0

	for city in GameState.cities_dict.values():
		if city.owner_nation_id != nation.nation_id:
			continue
		pop_sum += city.population
		var historic_count: int = 0
		for b in city.placed_buildings.values():
			var b_def: Dictionary = DataRegistry.get_building(b["building_id"])
			bldg_maint += float(b_def.get("maintenance_daily", 2.0))
			intel_gain += float(b_def.get("intel_daily", 0.0))
			if int(b.get("era_built", 1)) <= 2:
				historic_count += 1
			for res_id in b_def.get("outputs_daily", {}).keys():
				var out_q: float = float(b_def["outputs_daily"][res_id]) * maxf(0.0, city.logistics_efficiency_rating / 50.0)
				var res_def: Dictionary = DataRegistry.get_resource(res_id)
				ind_output_val += out_q * float(res_def.get("base_global_market_price", 10.0))

		for r_id in city.road_graph.road_tiles.values():
			var r_def: Dictionary = DataRegistry.get_road(r_id)
			bldg_maint += float(r_def.get("maintenance_daily_per_tile", 0.15))

		tourism_rev += float(historic_count) * 15.0 * maxf(0.0, city.logistics_efficiency_rating / 50.0) * (1.0 - (city.city_unrest / 100.0))

	nation.total_population = maxi(500, pop_sum)
	nation.intel_points += intel_gain + maxf(0.0, (rd_funding_slider - 0.10) * 1000.0)

	# Tax & Revenue Math (Vol 6.2)
	var adult_workers: float = float(nation.total_population) * 0.65
	var employment_rate: float = clampf(0.88, 0.0, 1.0)
	var income_rev: float = (float(nation.total_population) / 100.0) * (income_tax_rate * 12.0) * employment_rate
	var corp_rev: float = ind_output_val * corporate_tax_rate
	var trade_rev: float = ind_output_val * tariff_rate * 0.35

	last_gross_daily_rev = income_rev + corp_rev + trade_rev + tourism_rev

	# Food consumption & Priority Deduction (grain -> rations)
	var ration_mod: float = 1.0
	if economic_law == "war_economy":
		ration_mod = 0.85
	elif economic_law == "command_rationing":
		ration_mod = 0.70

	var food_demand: float = (float(nation.total_population) / 1000.0) * 1.25 * ration_mod
	var grain_avail: float = float(nation.stockpiles.get("grain", 0.0))
	var rations_avail: float = float(nation.stockpiles.get("rations", 0.0))
	var total_food: float = grain_avail + rations_avail
	if total_food >= food_demand:
		var from_grain: float = minf(grain_avail, food_demand)
		nation.stockpiles["grain"] = grain_avail - from_grain
		var rem: float = food_demand - from_grain
		if rem > 0.0:
			nation.stockpiles["rations"] = maxf(0.0, rations_avail - rem)
	else:
		nation.stockpiles["grain"] = 0.0
		nation.stockpiles["rations"] = 0.0

	# Storage Cap & Overflow Auto-Liquidation (40% market price)
	var storage_cap: float = 5000.0
	var liquidation_rev: float = 0.0
	for res_id in nation.stockpiles.keys():
		var res_def: Dictionary = DataRegistry.get_resource(res_id)
		var spoil: float = float(res_def.get("spoilage_rate_daily", 0.0))
		var amt: float = float(nation.stockpiles[res_id]) * (1.0 - spoil)
		if amt > storage_cap:
			var overflow: float = amt - storage_cap
			liquidation_rev += overflow * float(res_def.get("base_global_market_price", 10.0)) * 0.40
			amt = storage_cap
		nation.stockpiles[res_id] = amt

	# R&D Spending & Debt Interest
	var rd_spend: float = last_gross_daily_rev * rd_funding_slider
	var debt_interest: float = absf(nation.treasury) * 0.0025 if nation.treasury < 0.0 else 0.0
	last_net_daily_treasury = last_gross_daily_rev + liquidation_rev - bldg_maint - rd_spend - debt_interest
	nation.treasury += last_net_daily_treasury

	# Sovereign Default Check
	if nation.treasury < -1.0 * maxf(500.0, last_gross_daily_rev * 60.0):
		nation.default_days_count += 1
	else:
		nation.default_days_count = 0

	# Research Points (RP) Accumulation
	if nation.rd_freeze_ticks > 0:
		nation.rd_freeze_ticks -= 1
		last_daily_rp = 0.0
	elif nation.default_days_count > 0:
		last_daily_rp = 0.0
	else:
		var lit_rate: float = clampf(0.45 + (float(nation.current_era) * 0.07), 0.0, 1.0)
		var edu_mult: float = 0.75 + (lit_rate * 0.75)
		var staff_rp: float = (adult_workers * 0.015) * float(nation.current_era)
		last_daily_rp = ((rd_spend * 0.85) + staff_rp) * edu_mult
		_advance_active_tech(nation, last_daily_rp)

static func _advance_active_tech(nation: NationData, rp_gain: float) -> void:
	if nation.active_tech_id == "":
		# Auto-select first available tech in current era
		for t_id in DataRegistry.tech_tree.keys():
			if t_id in nation.unlocked_techs:
				continue
			var t_def: Dictionary = DataRegistry.get_tech(t_id)
			if int(t_def.get("era", 1)) <= nation.current_era and can_research_tech(nation, t_id):
				nation.active_tech_id = t_id
				break
	if nation.active_tech_id == "":
		return
	var active_def: Dictionary = DataRegistry.get_tech(nation.active_tech_id)
	var req_rp: float = float(active_def.get("research_point_cost", 100.0))
	nation.tech_progress_rp += rp_gain
	if nation.tech_progress_rp >= req_rp:
		nation.unlocked_techs.append(nation.active_tech_id)
		nation.tech_progress_rp = 0.0
		nation.active_tech_id = ""

static func can_research_tech(nation: NationData, tech_id: String) -> bool:
	if tech_id in nation.unlocked_techs:
		return false
	var t_def: Dictionary = DataRegistry.get_tech(tech_id)
	if t_def.is_empty() or int(t_def.get("era", 1)) > nation.current_era:
		return false
	for pre in t_def.get("prerequisites", []):
		if not (String(pre) in nation.unlocked_techs):
			return false
	return true

static func enact_sovereign_restructuring(nation: NationData) -> bool:
	if nation == null or nation.default_days_count < 30:
		return false
	nation.treasury = 0.0
	nation.default_days_count = 0
	nation.rd_freeze_ticks = 90
	nation.restructuring_recovery_ticks = 180
	for city in GameState.cities_dict.values():
		if city.owner_nation_id == nation.nation_id:
			LogisticsBridge.update_city_ler(city.city_id, city.logistics_efficiency_rating - 15.0)
	return true