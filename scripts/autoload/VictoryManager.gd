extends Node

signal referendum_triggered(alliance_id: String)
signal match_ended(victory_type: String, winner_name: String, elo_delta: float, summary_text: String)

const K_MAX: float = 40.0
var match_over: bool = false

func _ready() -> void:
	TickEngine.macro_daily_tick.connect(_on_macro_daily_tick)

func _on_macro_daily_tick(_daily_tick: int) -> void:
	if match_over:
		return

	# Decrement truce, referendum cooldown, and boarding windows
	if GameState.truce_daily_ticks_remaining > 0:
		GameState.truce_daily_ticks_remaining -= 1
	if GameState.referendum_cooldown_daily_ticks > 0:
		GameState.referendum_cooldown_daily_ticks -= 1
	for alliance in GameState.alliances_dict.values():
		if alliance.boarding_window_remaining > 0:
			alliance.boarding_window_remaining -= 1

	evaluate_victory_conditions()

func form_test_global_alliance() -> void:
	var all_ids: Array[String] = []
	for n_id in GameState.nations_dict.keys():
		all_ids.append(String(n_id))
	var al := AllianceData.new()
	al.alliance_id = "alliance_global"
	al.display_name = "Terran Concordat"
	al.leader_nation_id = GameState.player_nation_id
	al.member_nation_ids = all_ids
	al.colonist_contributions = {
		GameState.player_nation_id: 2500,
		"nation_aurelia": 1250,
		"nation_nordic": 500
	}
	GameState.alliances_dict[al.alliance_id] = al
	for n in GameState.nations_dict.values():
		n.alliance_id = al.alliance_id
	WarfareSim.wars.clear()

func trigger_boarding_window_if_needed(lead_nation_id: String) -> void:
	var lead: NationData = GameState.nations_dict.get(lead_nation_id, null)
	if lead == null or lead.alliance_id == "":
		return
	var al: AllianceData = GameState.alliances_dict.get(lead.alliance_id, null)
	if al == null:
		return
	for m_id in al.member_nation_ids:
		if m_id == lead_nation_id:
			continue
		var ally: NationData = GameState.nations_dict.get(m_id, null)
		if ally != null and ally.total_population >= 2500 and int(al.colonist_contributions.get(m_id, 0)) < 1000:
			al.boarding_window_remaining = 180
			break

func can_launch_fifth_expedition(lead_nation_id: String) -> bool:
	var lead: NationData = GameState.nations_dict.get(lead_nation_id, null)
	if lead == null or lead.alliance_id == "":
		return true
	var al: AllianceData = GameState.alliances_dict.get(lead.alliance_id, null)
	if al == null or al.boarding_window_remaining <= 0:
		return true
	for m_id in al.member_nation_ids:
		if m_id == lead_nation_id:
			continue
		if int(al.colonist_contributions.get(m_id, 0)) < 1000:
			return false
	return true

func initiate_referendum() -> void:
	if GameState.alliances_dict.size() != 1 or GameState.referendum_cooldown_daily_ticks > 0:
		return
	TickEngine.set_speed(0)
	var al_id: String = String(GameState.alliances_dict.keys()[0])
	referendum_triggered.emit(al_id)

func resolve_referendum(player_voted_peace: bool) -> String:
	if GameState.alliances_dict.is_empty():
		return ""
	var al_id: String = String(GameState.alliances_dict.keys()[0])
	var al: AllianceData = GameState.alliances_dict[al_id]
	var total_nations: int = GameState.nations_dict.size()
	var votes_peace: int = 1 if player_voted_peace else 0

	# AI Voting Logic (Vol 9.3)
	for n in GameState.nations_dict.values():
		if not n.is_ai:
			continue
		if n.human_landings_count >= 3:
			pass
		else:
			votes_peace += 1

	var pct_end: float = (float(votes_peace) / maxf(1.0, float(total_nations))) * 100.0
	if pct_end > 50.0:
		# Case A: Strict Majority Peace Ratified (+50% Max ELO)
		var player: NationData = GameState.get_player_nation()
		var delta: float = compute_elo_delta(player, "peace")
		player.elo_rating += delta
		SteamManager.upload_ranked_elo(player.elo_rating)
		match_over = true
		TickEngine.set_speed(0)
		var summary := "DIPLOMATIC PEACE RATIFIED (%d%% Peace Vote)!\nAllied ELO Gain: +%.1f (New ELO: %.1f)" % [int(pct_end), delta, player.elo_rating]
		match_ended.emit("VICTORY_DIPLOMATIC_PEACE", al.display_name, delta, summary)
		return summary
	else:
		# Case B: Alliance Shattered (pct_continue >= 50.0) -> 30-day truce + border redeployment
		GameState.alliances_dict.erase(al_id)
		for n in GameState.nations_dict.values():
			n.alliance_id = ""
		for a_id in GameState.nations_dict.keys():
			for b_id in GameState.nations_dict.keys():
				if a_id != b_id:
					WarfareSim.declare_war(String(a_id), String(b_id))
		GameState.truce_daily_ticks_remaining = 30
		GameState.referendum_cooldown_daily_ticks = 180
		_redeploy_divisions_to_friendly_borders()
		TickEngine.set_speed(1)
		return "51%% BETRAYAL! Alliance Dissolved! 30-Day Truce active & divisions redeployed to borders."

func _redeploy_divisions_to_friendly_borders() -> void:
	for div in GameState.divisions_dict.values():
		var prov: ProvinceData = GameState.provinces_dict.get(div.province_id, null)
		if prov != null and prov.owner_nation_id != div.owner_nation_id:
			prov.stationed_division_ids.erase(div.division_id)
			for p in GameState.provinces_dict.values():
				if p.owner_nation_id == div.owner_nation_id:
					div.province_id = p.province_id
					div.organization = 100.0
					p.stationed_division_ids.append(div.division_id)
					break

func evaluate_victory_conditions() -> void:
	# Priority 1: Colonization Victory (>= 5 landings)
	for nation in GameState.nations_dict.values():
		if nation.human_landings_count >= 5:
			match_over = true
			TickEngine.set_speed(0)
			var delta: float = compute_elo_delta(nation, "colonization")
			nation.elo_rating += delta
			SteamManager.upload_ranked_elo(nation.elo_rating)
			if nation.alliance_id != "":
				SteamManager.unlock_achievement("ACH_STELLAR_ALLIANCE")
			var summary := "COLONIZATION VICTORY: %s completed 5 Exoplanet Landings!\nELO Delta: +%.1f (New ELO: %.1f)" % [nation.display_name, delta, nation.elo_rating]
			match_ended.emit("VICTORY_COLONIZATION", nation.display_name, delta, summary)
			return

	# Priority 2: Solo Conquest Victory (1 surviving sovereign nation)
	var active_owners: Dictionary = {}
	for prov in GameState.provinces_dict.values():
		active_owners[prov.owner_nation_id] = true
	if active_owners.size() == 1:
		var winner_id: String = String(active_owners.keys()[0])
		var winner: NationData = GameState.nations_dict.get(winner_id, null)
		if winner != null:
			match_over = true
			TickEngine.set_speed(0)
			var delta: float = compute_elo_delta(winner, "conquest")
			winner.elo_rating += delta
			SteamManager.upload_ranked_elo(winner.elo_rating)
			if winner_id == GameState.player_nation_id:
				SteamManager.unlock_achievement("ACH_SOLO_CONQUEST")
			var summary := "SOLO CONQUEST VICTORY: %s unified the planet!\nELO Delta: +%.1f (New ELO: %.1f)" % [winner.display_name, delta, winner.elo_rating]
			match_ended.emit("VICTORY_CONQUEST", winner.display_name, delta, summary)

func compute_elo_delta(nation: NationData, win_mode: String) -> float:
	if nation == null:
		return 0.0
	var r_lobby: float = 1000.0
	var expected: float = 1.0 / (1.0 + pow(10.0, (r_lobby - nation.elo_rating) / 400.0))
	var max_gain: float = clampf(K_MAX * (1.0 - expected), 12.0, 40.0)
	if win_mode == "conquest":
		return 1.00 * max_gain
	elif win_mode == "colonization":
		return 0.75 * max_gain
	elif win_mode == "peace":
		return 0.50 * max_gain
	return 0.0