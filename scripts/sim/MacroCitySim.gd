class_name MacroCitySim
extends RefCounted

static func step_background_daily(city: CityData) -> void:
	if city.city_id == GameState.active_city_id:
		return

	city.days_since_micro_exit += 1
	# Weekly 7-day Macro Equilibrium anti-freeze calibration (Vol 4.4)
	if city.days_since_micro_exit >= 7 and city.days_since_micro_exit % 7 == 0:
		var macro_eq: float = compute_macro_equilibrium_ler(city)
		city.logistics_efficiency_rating = SaveSerializer.clamp_ler(lerpf(city.logistics_efficiency_rating, macro_eq, 0.25))

	var nation: NationData = GameState.nations_dict.get(city.owner_nation_id, null)
	if nation == null:
		return

	var ler: float = city.logistics_efficiency_rating
	if ler >= 0.0:
		var mult: float = (ler / 50.0) * city.power_factor
		for b in city.placed_buildings.values():
			var b_def: Dictionary = DataRegistry.get_building(b["building_id"])
			var outputs: Dictionary = b_def.get("outputs_daily", {})
			for res_id in outputs.keys():
				var amt: float = float(outputs[res_id]) * mult
				nation.stockpiles[res_id] = float(nation.stockpiles.get(res_id, 0.0)) + amt
	else:
		# Scoped Negative LER Drain (-0.25 to -0.01) across basic survival stockpiles
		var drain_units: float = absf(ler) * 10.0
		var treasury_drain: float = absf(ler) * 100.0 * float(nation.current_era)
		var paid_treasury: float = minf(nation.treasury, treasury_drain)
		nation.treasury = maxf(0.0, nation.treasury - paid_treasury)
		if paid_treasury < treasury_drain:
			city.city_unrest = clampf(city.city_unrest + 0.5, 0.0, 100.0)

		var food_avail: float = float(nation.stockpiles.get("grain", 0.0)) + float(nation.stockpiles.get("rations", 0.0))
		if food_avail >= drain_units:
			var from_grain: float = minf(float(nation.stockpiles.get("grain", 0.0)), drain_units)
			nation.stockpiles["grain"] = float(nation.stockpiles.get("grain", 0.0)) - from_grain
			var rem: float = drain_units - from_grain
			if rem > 0.0:
				nation.stockpiles["rations"] = maxf(0.0, float(nation.stockpiles.get("rations", 0.0)) - rem)
		else:
			nation.stockpiles["grain"] = 0.0
			nation.stockpiles["rations"] = 0.0
			city.city_unrest = clampf(city.city_unrest + 0.5, 0.0, 100.0)

		if nation.current_era >= 4:
			var fuel_avail: float = float(nation.stockpiles.get("refined_fuel", 0.0))
			if fuel_avail >= drain_units:
				nation.stockpiles["refined_fuel"] = fuel_avail - drain_units
			else:
				nation.stockpiles["refined_fuel"] = 0.0
				city.city_unrest = clampf(city.city_unrest + 0.5, 0.0, 100.0)

static func compute_macro_equilibrium_ler(city: CityData) -> float:
	var road_cap: float = 0.0
	for r_id in city.road_graph.road_tiles.values():
		var r_def: Dictionary = DataRegistry.get_road(r_id)
		road_cap += float(r_def.get("freight_capacity_weight", 0.35)) * 2.0

	var edge_cap: float = 0.0
	var active_demand: float = 0.0
	for b in city.placed_buildings.values():
		var b_def: Dictionary = DataRegistry.get_building(b["building_id"])
		var cat: String = b_def.get("category", "")
		if cat == "edge_node":
			edge_cap += float(b_def.get("max_daily_cap", 150.0))
		for v in b_def.get("outputs_daily", {}).values():
			active_demand += float(v)

	var total_freight_cap: float = road_cap + edge_cap
	var flow_ratio: float = clampf(total_freight_cap / maxf(1.0, active_demand), 0.0, 1.25)
	var base_flow: float = flow_ratio * 58.0
	var utility_score: float = ((city.power_factor * 0.5) + (city.water_factor * 0.3) + 0.2) * 20.0
	var riot_pen: float = 12.0 if city.city_unrest >= 80.0 else 0.0
	return SaveSerializer.clamp_ler(base_flow + utility_score - riot_pen)