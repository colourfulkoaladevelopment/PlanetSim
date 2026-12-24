extends Node

signal nation_era_advanced(nation_id: String, new_era_id: int)

func can_graduate_era(nation_id: String) -> bool:
    var nation: NationData = GameState.nations_dict.get(nation_id, null)
    if nation == null or nation.current_era >= 8:
        return false
    var next_era_data: Dictionary = DataRegistry.get_era(nation.current_era + 1)
    if next_era_data.is_empty():
        return false
    var req_techs: int = int(next_era_data.get("required_tech_count", 0))
    if DataRegistry.DEMONSTRATION_MODE:
        req_techs = ceili(float(req_techs) * 0.5)
    var cost: float = float(next_era_data.get("era_graduation_cost", 0.0))
    return nation.unlocked_techs.size() >= req_techs and nation.treasury >= cost

func graduate_era(nation_id: String) -> bool:
    if not can_graduate_era(nation_id):
        return false
    var nation: NationData = GameState.nations_dict[nation_id]
    var next_era_data: Dictionary = DataRegistry.get_era(nation.current_era + 1)
    nation.treasury -= float(next_era_data.get("era_graduation_cost", 0.0))
    nation.current_era += 1
    nation_era_advanced.emit(nation_id, nation.current_era)
    return true
