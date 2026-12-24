extends Control

@onready var canvas: Control = $WorldCanvas
@onready var drawer_title: Label = $LeftDrawer/VBox/TitleLabel
@onready var drawer_info: Label = $LeftDrawer/VBox/InfoLabel
@onready var btn_war: Button = $LeftDrawer/VBox/BtnDeclareWar
@onready var btn_recruit_inf: Button = $LeftDrawer/VBox/BtnRecruitInf
@onready var btn_recruit_armor: Button = $LeftDrawer/VBox/BtnRecruitArmor
@onready var btn_move_div: Button = $LeftDrawer/VBox/BtnMoveDiv
@onready var btn_cyber: Button = $LeftDrawer/VBox/BtnCyberStrike
@onready var btn_orbital: Button = $LeftDrawer/VBox/BtnOrbitalStrike
@onready var log_label: Label = $LeftDrawer/VBox/EventLogLabel

@onready var stellar_info: Label = $RightStellarDrawer/VBox/StellarInfoLabel
@onready var btn_advance_stellar: Button = $RightStellarDrawer/VBox/BtnAdvanceStellar
@onready var btn_launch_vanguard: Button = $RightStellarDrawer/VBox/BtnLaunchVanguard
@onready var btn_launch_colony: Button = $RightStellarDrawer/VBox/BtnLaunchColony
@onready var btn_form_alliance: Button = $RightStellarDrawer/VBox/BtnFormGlobalAlliance

var prov_polygons: Dictionary = {
	"prov_01": PackedVector2Array([Vector2(470, 120), Vector2(800, 120), Vector2(800, 440), Vector2(470, 440)]),
	"prov_02": PackedVector2Array([Vector2(815, 120), Vector2(1145, 120), Vector2(1145, 440), Vector2(815, 440)]),
	"prov_03": PackedVector2Array([Vector2(470, 455), Vector2(800, 455), Vector2(800, 775), Vector2(470, 775)]),
	"prov_04": PackedVector2Array([Vector2(815, 455), Vector2(1145, 455), Vector2(1145, 775), Vector2(815, 775)]),
	"prov_05": PackedVector2Array([Vector2(1160, 455), Vector2(1490, 455), Vector2(1490, 775), Vector2(1160, 775)]),
	"prov_06": PackedVector2Array([Vector2(1160, 120), Vector2(1490, 120), Vector2(1490, 440), Vector2(1160, 440)])
}

var selected_prov_id: String = "prov_01"
var move_source_prov_id: String = ""

func _ready() -> void:
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_on_canvas_draw)
	TickEngine.macro_daily_tick.connect(_on_daily_tick)
	btn_war.pressed.connect(_on_war_pressed)
	btn_recruit_inf.pressed.connect(func() -> void: _recruit("militia_infantry"))
	btn_recruit_armor.pressed.connect(func() -> void: _recruit("armored_brigade"))
	btn_move_div.pressed.connect(_on_move_mode_pressed)
	btn_cyber.pressed.connect(_on_cyber_pressed)
	btn_orbital.pressed.connect(_on_orbital_pressed)

	btn_advance_stellar.pressed.connect(_on_advance_stellar_pressed)
	btn_launch_vanguard.pressed.connect(_on_vanguard_pressed)
	btn_launch_colony.pressed.connect(_on_colony_pressed)
	btn_form_alliance.pressed.connect(_on_form_alliance_pressed)
	_refresh_drawer()

func _on_daily_tick(_day: int) -> void:
	WarfareSim.step_warfare_daily()
	AIController.step_all_ai_daily()
	StellarSim.step_stellar_daily()
	if visible:
		_refresh_drawer()
		canvas.queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for p_id in prov_polygons.keys():
			if Geometry2D.is_point_in_polygon(event.position, prov_polygons[p_id]):
				AudioManager.play_sfx("click")
				if move_source_prov_id != "" and move_source_prov_id != p_id:
					_execute_move_to(p_id)
					move_source_prov_id = ""
				else:
					selected_prov_id = p_id
				_refresh_drawer()
				canvas.queue_redraw()
				break

func _on_advance_stellar_pressed() -> void:
	var player: NationData = GameState.get_player_nation()
	if player == null:
		return
	if player.current_era < 8:
		player.current_era = 8
		player.treasury += 120000.0
		AudioManager.play_sfx("era_up")
		log_label.text = "Graduated to ERA 8: STELLAR ERA! Orbital Ring unlocked."
	else:
		StellarSim.boost_orbital_ring_test(player.nation_id, 35000.0)
		AudioManager.play_sfx("build")
		log_label.text = "Delivered +35,000 Orbital Ring components to orbit!"
	_refresh_drawer()
	canvas.queue_redraw()

func _on_vanguard_pressed() -> void:
	AudioManager.play_sfx("alert")
	log_label.text = StellarSim.launch_robotic_vanguard(GameState.player_nation_id)
	_refresh_drawer()

func _on_colony_pressed() -> void:
	AudioManager.play_sfx("era_up")
	log_label.text = StellarSim.launch_human_colony_expedition(GameState.player_nation_id)
	_refresh_drawer()

func _on_form_alliance_pressed() -> void:
	AudioManager.play_sfx("era_up")
	VictoryManager.form_test_global_alliance()
	log_label.text = "Formed Terran Concordat Global Alliance! Click [ALLIANCE REFERENDUM] at top-right."
	_refresh_drawer()
	canvas.queue_redraw()

func _on_war_pressed() -> void:
	var prov: ProvinceData = GameState.provinces_dict.get(selected_prov_id, null)
	if prov == null or prov.owner_nation_id == GameState.player_nation_id:
		return
	if WarfareSim.is_at_war(GameState.player_nation_id, prov.owner_nation_id):
		WarfareSim.offer_peace(GameState.player_nation_id, prov.owner_nation_id)
		AudioManager.play_sfx("era_up")
		log_label.text = "Signed Peace Treaty with %s!" % prov.owner_nation_id
	else:
		WarfareSim.declare_war(GameState.player_nation_id, prov.owner_nation_id)
		AudioManager.play_sfx("alert")
		log_label.text = "DECLARED WAR on %s!" % prov.owner_nation_id
	_refresh_drawer()
	canvas.queue_redraw()

func _recruit(unit_id: String) -> void:
	var div := WarfareSim.recruit_division(GameState.player_nation_id, selected_prov_id, unit_id)
	if div != null:
		AudioManager.play_sfx("build")
		log_label.text = "Recruited %s in %s!" % [div.display_name, selected_prov_id]
	else:
		log_label.text = "Cannot recruit here (need owned province & treasury)."
	_refresh_drawer()
	canvas.queue_redraw()

func _on_move_mode_pressed() -> void:
	AudioManager.play_sfx("click")
	move_source_prov_id = selected_prov_id
	log_label.text = "MOVE MODE: Click an adjacent province on the map to advance!"

func _execute_move_to(target_id: String) -> void:
	var src: ProvinceData = GameState.provinces_dict.get(move_source_prov_id, null)
	if src == null:
		return
	var moved: int = 0
	for d_id in src.stationed_division_ids.duplicate():
		var d: DivisionData = GameState.divisions_dict.get(d_id, null)
		if d != null and d.owner_nation_id == GameState.player_nation_id:
			if WarfareSim.move_division(d_id, target_id):
				moved += 1
	selected_prov_id = target_id
	AudioManager.play_sfx("build")
	log_label.text = "Advanced %d division(s) into %s!" % [moved, target_id]

func _on_cyber_pressed() -> void:
	var prov: ProvinceData = GameState.provinces_dict.get(selected_prov_id, null)
	if prov != null and not prov.city_ids.is_empty():
		AudioManager.play_sfx("alert")
		log_label.text = WarfareSim.launch_cyber_blackout(GameState.player_nation_id, prov.city_ids[0])
		_refresh_drawer()

func _on_orbital_pressed() -> void:
	var prov: ProvinceData = GameState.provinces_dict.get(selected_prov_id, null)
	if prov != null and not prov.city_ids.is_empty():
		AudioManager.play_sfx("alert")
		log_label.text = WarfareSim.launch_orbital_strike(GameState.player_nation_id, prov.city_ids[0])
		_refresh_drawer()

func _refresh_drawer() -> void:
	var prov: ProvinceData = GameState.provinces_dict.get(selected_prov_id, null)
	if prov == null:
		return
	var owner_n: NationData = GameState.nations_dict.get(prov.owner_nation_id, null)
	var owner_name: String = owner_n.display_name if owner_n else prov.owner_nation_id
	var is_mine: bool = (prov.owner_nation_id == GameState.player_nation_id)
	var at_war: bool = WarfareSim.is_at_war(GameState.player_nation_id, prov.owner_nation_id)

	drawer_title.text = "PROVINCE: %s" % prov.display_name.to_upper()
	var div_summary := ""
	for d_id in prov.stationed_division_ids:
		var d: DivisionData = GameState.divisions_dict.get(d_id, null)
		if d != null:
			div_summary += "\n- %s (Org: %d%% | Sup: %d%% | Fuel: %d%%)" % [d.display_name, int(d.organization), int(d.supply_readiness * 100.0), int(d.fuel_readiness * 100.0)]

	var city_info := "\nCities: None"
	if not prov.city_ids.is_empty():
		var c: CityData = GameState.cities_dict.get(prov.city_ids[0], null)
		if c != null:
			city_info = "\nCity: %s (LER: %.2f | Unrest: %.1f%%)" % [c.display_name, c.logistics_efficiency_rating, c.city_unrest]

	drawer_info.text = "Owner: %s\nTerrain: %s | Infra: %d%%\nStatus: %s%s\n\nStationed Divisions:%s" % [
		owner_name,
		prov.terrain_type.to_upper(),
		int(prov.infrastructure_integrity * 100.0),
		"AT WAR" if at_war else ("OWNED" if is_mine else "NEUTRAL"),
		city_info,
		div_summary if div_summary != "" else "\n(None)"
	]

	btn_war.visible = not is_mine
	btn_war.text = "OFFER PEACE" if at_war else "DECLARE WAR"
	btn_recruit_inf.visible = is_mine
	btn_recruit_armor.visible = is_mine
	btn_move_div.visible = is_mine and not prov.stationed_division_ids.is_empty()
	btn_cyber.visible = not is_mine and not prov.city_ids.is_empty()
	btn_orbital.visible = not is_mine and not prov.city_ids.is_empty()

	var p_id: String = GameState.player_nation_id
	var player: NationData = GameState.get_player_nation()
	var ring_pct: float = StellarSim.get_ring_percent(p_id)
	var van_pct: float = StellarSim.get_vanguard_percent(p_id)
	var chance_pct: int = int(StellarSim.compute_expedition_success_chance(player) * 100.0)
	var landings: int = player.human_landings_count if player else 0
	var elo: float = player.elo_rating if player else 1000.0

	stellar_info.text = "ERA 8 STELLAR & ENDGAME\n\nRanked ELO: %.1f\nTruce Remaining: %d days\n\nOrbital Ring: %.1f%%\nRobotic Vanguard: %.1f%%\nLaunch Success Chance: %d%%\nExoplanet Landings: %d / 5" % [
		elo,
		GameState.truce_daily_ticks_remaining,
		ring_pct,
		van_pct,
		chance_pct,
		landings
	]
	btn_advance_stellar.text = "Advance to Era 8 (Test)" if (player and player.current_era < 8) else "Deliver Ring Cargo (+35k)"

func _on_canvas_draw() -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), Color(0.05, 0.08, 0.13, 1.0), true)
	var font: Font = ThemeDB.fallback_font

	for p_id in prov_polygons.keys():
		var poly: PackedVector2Array = prov_polygons[p_id]
		var prov: ProvinceData = GameState.provinces_dict.get(p_id, null)
		if prov == null:
			continue
		var fill_col := Color(0.14, 0.36, 0.64, 1.0)
		if prov.owner_nation_id == "nation_aurelia":
			fill_col = Color(0.64, 0.20, 0.24, 1.0)
		elif prov.owner_nation_id == "nation_nordic":
			fill_col = Color(0.18, 0.50, 0.36, 1.0)
		if p_id == selected_prov_id:
			fill_col = fill_col.lightened(0.20)

		canvas.draw_colored_polygon(poly, fill_col)
		var border_col := Color(1.0, 0.88, 0.25, 1.0) if p_id == selected_prov_id else Color(0.75, 0.85, 0.95, 0.7)
		for i in range(poly.size()):
			canvas.draw_line(poly[i], poly[(i + 1) % poly.size()], border_col, 3.0 if p_id == selected_prov_id else 1.5)

		var center: Vector2 = (poly[0] + poly[2]) * 0.5
		canvas.draw_string(font, center + Vector2(-88, -50), prov.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
		canvas.draw_string(font, center + Vector2(-88, -32), "[%s | Infra %d%%]" % [prov.terrain_type, int(prov.infrastructure_integrity * 100.0)], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.85, 0.92, 1.0, 0.85))

		# Draw City Skyline Sprite
		if not prov.city_ids.is_empty():
			var c: CityData = GameState.cities_dict.get(prov.city_ids[0], null)
			var owner_n: NationData = GameState.nations_dict.get(prov.owner_nation_id, null)
			var era_v: int = owner_n.current_era if owner_n else 1
			if c != null:
				var city_tex: Texture2D = IconFactory.get_city_icon(era_v)
				canvas.draw_texture_rect(city_tex, Rect2(center + Vector2(-88, -14), Vector2(28, 28)), false)
				canvas.draw_string(font, center + Vector2(-54, 4), "%s (LER %.1f)" % [c.display_name, c.logistics_efficiency_rating], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.95, 0.7, 1.0))

		# Draw Military Division Shield Badge
		if not prov.stationed_division_ids.is_empty():
			var unit_tex: Texture2D = IconFactory.get_unit_icon("land")
			canvas.draw_texture_rect(unit_tex, Rect2(center + Vector2(-88, 24), Vector2(26, 26)), false)
			canvas.draw_rect(Rect2(center + Vector2(-58, 25), Vector2(120, 24)), Color(0.08, 0.11, 0.16, 0.90), true)
			canvas.draw_string(font, center + Vector2(-50, 41), "DIVISIONS: %d" % prov.stationed_division_ids.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.4, 1.0, 0.5, 1.0))