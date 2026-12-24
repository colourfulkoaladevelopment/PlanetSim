extends Control

@onready var canvas: Control = $LogisticsCanvas
@onready var status_label: Label = $BottomBar/HBox/StatusLabel
@onready var btn_enter_cap: Button = $BottomBar/HBox/BtnEnterCapital
@onready var btn_enter_port: Button = $BottomBar/HBox/BtnEnterPort
@onready var btn_upgrade_spline: Button = $BottomBar/HBox/BtnUpgradeSpline
@onready var btn_test_negative: Button = $BottomBar/HBox/BtnTestNegative

var node_positions: Dictionary = {
	"city_capital": Vector2(460, 420),
	"city_port": Vector2(1180, 460),
	"depot_north": Vector2(820, 210)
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
	for sp in LogisticsBridge.regional_splines:
		sp["level"] = int(sp["level"]) + 1
		sp["capacity"] = float(sp["capacity"]) * 1.5
		sp["is_sabotaged"] = false
	status_label.text = "Upgraded all Regional Highways, Rail & Power Grids (+50% Capacity)!"

func _simulate_port_crisis() -> void:
	var port: CityData = GameState.cities_dict.get("city_port", null)
	if port != null:
		if port.logistics_efficiency_rating >= 0.0:
			LogisticsBridge.update_city_ler("city_port", -0.25)
			status_label.text = "Port Aurelia hit -0.25 LER crisis! Watch background drain on daily ticks."
		else:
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
	# Background regional terrain grid
	canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), Color(0.08, 0.11, 0.10, 1.0), true)

	# Draw Regional Splines & Animated Cargo Flow Chevrons
	for sp in LogisticsBridge.regional_splines:
		var p1: Vector2 = node_positions.get(sp["from_id"], Vector2.ZERO)
		var p2: Vector2 = node_positions.get(sp["to_id"], Vector2.ZERO)
		var sp_type: String = String(sp["type"])
		var col := Color(0.55, 0.60, 0.65, 1.0)
		if sp_type == "rail":
			col = Color(0.30, 0.70, 0.95, 1.0)
		elif sp_type == "power":
			col = Color(0.95, 0.80, 0.15, 1.0)
		if bool(sp.get("is_sabotaged", false)):
			col = Color(0.95, 0.20, 0.20, 1.0)

		canvas.draw_line(p1, p2, col, 4.0 + float(sp["level"]))
		for i in range(4):
			var t: float = fmod(anim_phase + float(i) * 0.25, 1.0)
			var pos: Vector2 = p1.lerp(p2, t)
			canvas.draw_circle(pos, 5.0, Color.WHITE)

	# Draw City Hubs & Border Supply Depot
	_draw_hub("city_capital", "NEW ALEXANDRIA (Capital)", Color(0.20, 0.65, 0.90, 1.0))
	_draw_hub("city_port", "PORT AURELIA (Coastal Hub)", Color(0.15, 0.78, 0.60, 1.0))
	_draw_depot("depot_north", "NORTHERN BORDER DEPOT")

func _draw_hub(city_id: String, title: String, base_col: Color) -> void:
	var pos: Vector2 = node_positions[city_id]
	var city: CityData = GameState.cities_dict.get(city_id, null)
	var is_active: bool = (GameState.active_city_id == city_id)
	var ring_col := Color(1.0, 0.85, 0.20, 1.0) if is_active else Color(0.85, 0.90, 0.95, 0.8)
	if city != null and city.logistics_efficiency_rating < 0.0:
		base_col = Color(0.85, 0.15, 0.15, 1.0)

	canvas.draw_circle(pos, 38.0, ring_col)
	canvas.draw_circle(pos, 33.0, base_col)

	var font: Font = ThemeDB.fallback_font
	var ler_val: float = city.logistics_efficiency_rating if city != null else 50.0
	var mode_tag: String = " [ACTIVE MICRO]" if is_active else " [BACKGROUND MACRO]"
	canvas.draw_string(font, pos + Vector2(-95, -48), title + mode_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	canvas.draw_string(font, pos + Vector2(-34, 5), "LER %.1f" % ler_val, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)

func _draw_depot(depot_id: String, title: String) -> void:
	var pos: Vector2 = node_positions[depot_id]
	canvas.draw_rect(Rect2(pos - Vector2(26, 20), Vector2(52, 40)), Color(0.85, 0.50, 0.15, 1.0), true)
	canvas.draw_rect(Rect2(pos - Vector2(26, 20), Vector2(52, 40)), Color.WHITE, false, 2.0)
	var font: Font = ThemeDB.fallback_font
	canvas.draw_string(font, pos + Vector2(-80, -30), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.85, 0.55, 1.0))