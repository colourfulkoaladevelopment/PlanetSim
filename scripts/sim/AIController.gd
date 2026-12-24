class_name AIController
extends RefCounted

static func step_all_ai_daily() -> void:
	for nation in GameState.nations_dict.values():
		if not nation.is_ai:
			continue
		EconomySim.step_national_daily(nation)
		if EraManager.can_graduate_era(nation.nation_id):
			var next_e: Dictionary = DataRegistry.get_era(nation.current_era + 1)
			if nation.treasury >= float(next_e.get("era_graduation_cost", 0.0)) * 1.25:
				EraManager.graduate_era(nation.nation_id)

		# Recruit defense divisions if at war
		var at_war_with_player: bool = WarfareSim.is_at_war(nation.nation_id, GameState.player_nation_id)
		if at_war_with_player and nation.treasury >= 600.0:
			for prov in GameState.provinces_dict.values():
				if prov.owner_nation_id == nation.nation_id and prov.stationed_division_ids.size() < 2:
					WarfareSim.recruit_division(nation.nation_id, prov.province_id, "militia_infantry")
					break