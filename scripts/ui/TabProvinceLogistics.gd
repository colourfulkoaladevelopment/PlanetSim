extends Control

@onready var canvas: Control = $LogisticsCanvas
@onready var status_label: Label = $BottomBar/HBox/StatusLabel
@onready var btn_enter_cap: Button = $BottomBar/HBox/BtnEnterCapital
@onready var btn_enter_port: Button = $BottomBar/HBox/BtnEnterPort
@onready var btn_upgrade_spline: Button = $BottomBar/HBox/BtnUpgradeSpline
@onready var btn_test_negative: Button = $BottomBar/HBox/BtnTestNegative

var node_positions: Dictionary = {
	"city_capital": Vector2(440, 560),
	"city_port": Vector2(1380, 620),
	"depot_north": Vector2(910, 230)
}
var anim_phase: float = 0.0

func _ready() -> void:
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_on_canvas_draw)
	btn_enter_cap.pressed.connect(func() -> void: _jump_to_city("city_capital"))
	btn_enter_port.pressed.connect(func() -> void: _jump_to_city("city_port"))
	btn_upgrade_spline.pressed.connect(_upgrade_all_splines)
	btn_test_negative.pressed.connect(_simulate_port_crisis)

func _process(delta: float) -> void:
	if not visible:
		return
	if TickEngine.speed_multiplier > 0:
		anim_phase = fmod(anim_phase + delta * 0.45 * float(TickEngine.speed_multiplier), 1.0)
	_update_status()
	canvas.queue_redraw()

func _jump_to_city(city_id: String) -> void:
	LogisticsBridge.switch_active_city(city_id)
	var main_shell: Node = get_tree().current_scene
	if main_shell != null and main_shell.has_method("switch_tab"):
		main_shell.switch_tab(3)

func _upgrade_all_splines() -> void:
	var nation: NationData = GameState.get_player_nation()
	if nation == null or nation.treasury < 500.0:
		status_label.text = "Need $500 Treasury to upgrade regional splines!"
		return
	nation.treasury -= 500.0
	AudioManager.play_sfx("build")
	for sp in LogisticsBridge.regional_splines:
		sp["level"] = int(sp["level"]) + 1
		sp["capacity"] = float(sp["capacity"]) * 1.5
		sp["is_sabotaged"] = false
	status_label.text = "Upgraded all Regional Highways, Rail & Power Grids (+50% Capacity)!"

func _simulate_port_crisis() -> void:
	var port: CityData = GameState.cities_dict.get("city_port", null)
	if port != null:
		if port.logistics_efficiency_rating >= 0.0:
			AudioManager.play_sfx("alert")
			LogisticsBridge.update_city_ler("city_port", -0.25)
			status_label.text = "Port Aurelia hit -0.25 LER crisis! Watch background drain on daily ticks."
		else:
			AudioManager.play_sfx("era_up")
			LogisticsBridge.update_city_ler("city_port", 62.0)
			status_label.text = "Port Aurelia recovered to +62.0 LER!"

func _update_status() -> void:
	var cap: CityData = GameState.cities_dict.get("city_capital", null)
	var port: CityData = GameState.cities_dict.get("city_port", null)
	if cap != null and port != null:
		var cap_mode := "MICRO ACTIVE" if GameState.active_city_id == cap.city_id else "MACRO (%dd)" % cap.days_since_micro_exit
		var port_mode := "MICRO ACTIVE" if GameState.active_city_id == port.city_id else "MACRO (%dd)" % port.days_since_micro_exit
		status_label.text = "New Alexandria: LER %.2f [%s]  |  Port Aurelia: LER %.2f [%s]" % [cap.logistics_efficiency_rating, cap_mode, port.logistics_efficiency_rating, port_mode]

func _on_canvas_draw() -> void:
	var w: float = canvas.size.x
	var h: float = canvas.size.y

	# 1. Base Fertile Heartland Plains
	canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), Color(0.11, 0.21, 0.14, 1.0), true)

	# 2. Northern Highland Foothills & Mountain Ridge (around Northern Border Depot)
	var ridge := PackedVector2Array([
		Vector2(0, 0), Vector2(w * 0.85, 0), Vector2(w * 0.72, h * 0.36),
		Vector2(w * 0.45, h * 0.42), Vector2(w * 0.22, h * 0.32), Vector2(0, h * 0.28)
	])
	canvas.draw_colored_polygon(ridge, Color(0.18, 0.20, 0.19, 1.0))

	# 3. Forest Groves in West & Central Plains
	canvas.draw_circle(Vector2(280, 420), 140.0, Color(0.08, 0.17, 0.10, 0.85))
	canvas.draw_circle(Vector2(760, 660), 170.0, Color(0.08, 0.17, 0.10, 0.85))

	# 4. Eastern Sandy Coastline & Deep Ocean (around Port Aurelia)
	var beach := PackedVector2Array([
		Vector2(w * 0.74, 0), Vector2(w, 0), Vector2(w, h), Vector2(w * 0.68, h),
		Vector2(w * 0.71, h * 0.65), Vector2(w * 0.76, h * 0.35)
	])
	canvas.draw_colored_polygon(beach, Color(0.28, 0.27, 0.20, 1.0))

	var ocean := PackedVector2Array([
		Vector2(w * 0.78, 0), Vector2(w, 0), Vector2(w, h), Vector2(w * 0.72, h),
		Vector2(w * 0.75, h * 0.65), Vector2(w * 0.80, h * 0.35)
	])
	canvas.draw_colored_polygon(ocean, Color(0.07, 0.22, 0.38, 1.0))

	# 5. Winding Regional River from Northern Hills to the Sea
	var river_pts := PackedVector2Array([
		Vector2(620, 120), Vector2(650, 340), Vector2(560, 560),
		Vector2(880, 680), Vector2(1280, 630), Vector2(w * 0.78, 610)
	])
	canvas.draw_polyline(river_pts, Color(0.12, 0.42, 0.68, 0.90), 16.0)

	# 6. Subtle Topographic Grid Overlay
	for gx in range(0, int(w), 96):
		canvas.draw_line(Vector2(gx, 0), Vector2(gx, h), Color(1, 1, 1, 0.04), 1.0)
	for gy in range(0, int(h), 96):
		canvas.draw_line(Vector2(0, gy), Vector2(w, gy), Color(1, 1, 1, 0.04), 1.0)

	# 7. Regional Splines & Animated Cargo Flow Chevrons
	for sp in LogisticsBridge.regional_splines:
		var p1: Vector2 = node_positions.get(sp["from_id"], Vector2.ZERO)
		var p2: Vector2 = node_positions.get(sp["to_id"], Vector2.ZERO)
		var sp_type: String = String(sp["type"])
		var col := Color(0.65, 0.70, 0.75, 1.0)
		if sp_type == "rail":
			col = Color(0.30, 0.75, 0.98, 1.0)
		elif sp_type == "power":
			col = Color(0.98, 0.82, 0.18, 1.0)
		if bool(sp.get("is_sabotaged", false)):
			col = Color(0.95, 0.20, 0.20, 1.0)

		canvas.draw_line(p1, p2, Color(0, 0, 0, 0.55), 8.0 + float(sp["level"]))
		canvas.draw_line(p1, p2, col, 4.0 + float(sp["level"]))
		for i in range(4):
			var t: float = fmod(anim_phase + float(i) * 0.25, 1.0)
			var pos: Vector2 = p1.lerp(p2, t)
			canvas.draw_circle(pos, 5.0, Color.WHITE)

	# 8. City Hubs & Border Supply Depot
	_draw_hub("city_capital", "NEW ALEXANDRIA (Capital)", Color(0.20, 0.65, 0.90, 1.0))
	_draw_hub("city_port", "PORT AURELIA (Coastal Hub)", Color(0.15, 0.78, 0.60, 1.0))
	_draw_depot("depot_north", "NORTHERN BORDER DEPOT")

func _draw_hub(city_id: String, title: String, base_col: Color) -> void:
	var pos: Vector2 = node_positions[city_id]
	var city: CityData = GameState.cities_dict.get(city_id, null)
	var player: NationData = GameState.get_player_nation()
	var is_active: bool = (GameState.active_city_id == city_id)
	var ring_col := Color(1.0, 0.85, 0.20, 1.0) if is_active else Color(0.85, 0.90, 0.95, 0.85)
	if city != null and city.logistics_efficiency_rating < 0.0:
		base_col = Color(0.85, 0.15, 0.15, 1.0)

	canvas.draw_circle(pos, 44.0, ring_col)
	canvas.draw_circle(pos, 38.0, base_col)
	var city_tex: Texture2D = IconFactory.get_city_icon(player.current_era if player else 1)
	canvas.draw_texture_rect(city_tex, Rect2(pos - Vector2(20, 26), Vector2(40, 40)), false)

	var font: Font = ThemeDB.fallback_font
	var ler_val: float = city.logistics_efficiency_rating if city != null else 50.0
	var mode_tag: String = " [ACTIVE MICRO]" if is_active else " [BACKGROUND MACRO]"
	var label_w: float = 285.0
	canvas.draw_rect(Rect2(pos + Vector2(-label_w * 0.5, -74), Vector2(label_w, 22)), Color(0.06, 0.09, 0.14, 0.85), true)
	canvas.draw_string(font, pos + Vector2(-label_w * 0.5 + 8, -58), title + mode_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	canvas.draw_string(font, pos + Vector2(-34, 28), "LER %.1f" % ler_val, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)

func _draw_depot(depot_id: String, title: String) -> void:
	var pos: Vector2 = node_positions[depot_id]
	var gate_tex: Texture2D = IconFactory.get_building_icon("caravan_gate")
	canvas.draw_texture_rect(gate_tex, Rect2(pos - Vector2(24, 24), Vector2(48, 48)), false)
	var font: Font = ThemeDB.fallback_font
	canvas.draw_rect(Rect2(pos + Vector2(-95, -52), Vector2(190, 22)), Color(0.06, 0.09, 0.14, 0.85), true)
	canvas.draw_string(font, pos + Vector2(-86, -36), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.85, 0.55, 1.0))