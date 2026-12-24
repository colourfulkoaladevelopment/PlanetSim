extends Control

const TILE_PX: float = 24.0

@onready var canvas: Control = $MapViewport/CityCanvas
@onready var tool_label: Label = $BottomDock/HBox/SelectedToolLabel
@onready var hover_label: Label = $BottomDock/HBox/HoverInfoLabel
@onready var heatmap_btn: Button = $BottomDock/HBox/BtnHeatmap

var cam_offset: Vector2 = Vector2(-2100.0, -2600.0)
var cam_zoom: float = 1.0
var is_panning: bool = false
var is_painting: bool = false
var heatmap_traffic: bool = false

var tool_mode: String = "road"
var tool_param: String = "dirt_path"
var hover_tile: Vector2i = Vector2i(128, 128)

func _ready() -> void:
	$MapViewport.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var city: CityData = GameState.get_active_city()
	if city != null:
		MicroCitySim.bootstrap_starter_city(city)
	TickEngine.micro_logic_tick.connect(_on_logic_tick)
	TickEngine.macro_daily_tick.connect(_on_daily_tick)

	$BottomDock/HBox/BtnDirtRoad.pressed.connect(func() -> void: _select_tool("road", "dirt_path", "Dirt Path ($10/tile)"))
	$BottomDock/HBox/BtnCobbleRoad.pressed.connect(func() -> void: _select_tool("road", "cobblestone_street", "Cobblestone ($25/tile)"))
	$BottomDock/HBox/BtnHighway.pressed.connect(func() -> void: _select_tool("road", "paved_highway", "Highway ($150/tile + Legacy Check)"))
	$BottomDock/HBox/BtnZoneRes.pressed.connect(func() -> void: _select_tool("zone", "residential", "Zone: Residential"))
	$BottomDock/HBox/BtnZoneInd.pressed.connect(func() -> void: _select_tool("zone", "industrial", "Zone: Industrial"))
	$BottomDock/HBox/BtnFarm.pressed.connect(func() -> void: _select_tool("building", "subsistence_farm", "Build: Farm ($150)"))
	$BottomDock/HBox/BtnWell.pressed.connect(func() -> void: _select_tool("building", "village_well", "Build: Well ($80)"))
	$BottomDock/HBox/BtnGate.pressed.connect(func() -> void: _select_tool("building", "caravan_gate", "Build: Export Gate ($300)"))
	$BottomDock/HBox/BtnBulldoze.pressed.connect(func() -> void: _select_tool("bulldoze", "", "Bulldoze Tool"))
	heatmap_btn.pressed.connect(_toggle_heatmap)
	canvas.draw.connect(_on_canvas_draw)

func _select_tool(mode: String, param: String, label_txt: String) -> void:
	tool_mode = mode
	tool_param = param
	tool_label.text = "Active: " + label_txt

func _toggle_heatmap() -> void:
	heatmap_traffic = not heatmap_traffic
	heatmap_btn.text = "Traffic Map: ON" if heatmap_traffic else "Traffic Map: OFF"

func _physics_process(delta: float) -> void:
	if not visible:
		return
	var pan_vec := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		pan_vec.y += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		pan_vec.y -= 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		pan_vec.x += 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		pan_vec.x -= 1.0
	if pan_vec != Vector2.ZERO:
		cam_offset += pan_vec.normalized() * 650.0 * delta

	var city: CityData = GameState.get_active_city()
	if city != null and TickEngine.speed_multiplier > 0:
		for _s in range(TickEngine.speed_multiplier):
			MicroCitySim.step_physics(city)
	canvas.queue_redraw()

func _on_logic_tick(logic_tick: int) -> void:
	var city: CityData = GameState.get_active_city()
	if city != null:
		MicroCitySim.step_logic_hour(city, logic_tick)

func _on_daily_tick(_daily_tick: int) -> void:
	var city: CityData = GameState.get_active_city()
	if city != null:
		MicroCitySim.step_daily_ler(city)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			cam_zoom = clampf(cam_zoom * 1.15, 0.35, 3.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			cam_zoom = clampf(cam_zoom / 1.15, 0.35, 3.0)
		elif event.button_index == MOUSE_BUTTON_MIDDLE or event.button_index == MOUSE_BUTTON_RIGHT:
			is_panning = event.pressed
		elif event.button_index == MOUSE_BUTTON_LEFT:
			is_painting = event.pressed
			if is_painting:
				_apply_tool_at(hover_tile)
	elif event is InputEventMouseMotion:
		if is_panning:
			cam_offset += event.relative
		var world_pos: Vector2 = (event.position - cam_offset) / (TILE_PX * cam_zoom)
		hover_tile = Vector2i(int(floor(world_pos.x)), int(floor(world_pos.y)))
		_update_hover_label()
		if is_painting:
			_apply_tool_at(hover_tile)

func _update_hover_label() -> void:
	var city: CityData = GameState.get_active_city()
	if city == null or not city.road_graph.is_valid_coord(hover_tile):
		hover_label.text = "Out of Bounds"
		return
	var info := "Tile (%d, %d)" % [hover_tile.x, hover_tile.y]
	if city.road_graph.has_road(hover_tile):
		var r_id: String = city.road_graph.road_tiles[hover_tile]
		var orig_era: int = int(city.road_graph.historic_eras.get(hover_tile, 1))
		var cong: float = city.road_graph.get_congestion_ratio(hover_tile) * 100.0
		info += " | %s (Era %d, Cong: %d%%)" % [r_id, orig_era, int(cong)]
	elif city.occupied_tiles.has(hover_tile):
		var uid: int = city.occupied_tiles[hover_tile]
		var b: Dictionary = city.placed_buildings.get(uid, {})
		info += " | Building: %s" % String(b.get("building_id", ""))
	elif city.zones.has(hover_tile):
		info += " | Zone: %s" % String(city.zones[hover_tile])
	hover_label.text = info

func _apply_tool_at(coord: Vector2i) -> void:
	var city: CityData = GameState.get_active_city()
	var nation: NationData = GameState.get_player_nation()
	if city == null or nation == null or not city.road_graph.is_valid_coord(coord):
		return

	if tool_mode == "road":
		if city.occupied_tiles.has(coord):
			return
		var road_def: Dictionary = DataRegistry.get_road(tool_param)
		var base_cost: float = float(road_def.get("build_cost_per_tile", 10.0))
		var existing_road: String = city.road_graph.road_tiles.get(coord, "")
		if existing_road == tool_param:
			return

		# Urban Legacy Historic Road Widening Penalty (Vol 5.3)
		var actual_cost: float = base_cost
		var unrest_spike: float = 0.0
		if existing_road != "":
			var orig_era: int = int(city.road_graph.historic_eras.get(coord, 1))
			if orig_era <= 2 and nation.current_era >= 4:
				actual_cost = base_cost * (1.0 + (float(nation.current_era - orig_era) * 0.75))
				unrest_spike = 0.8

		if nation.treasury >= actual_cost:
			nation.treasury -= actual_cost
			city.city_unrest = clampf(city.city_unrest + unrest_spike, 0.0, 100.0)
			city.zones.erase(coord)
			city.road_graph.add_road_tile(coord, tool_param, nation.current_era)
			if unrest_spike > 0.0:
				hover_label.text = "LEGACY WIDENING: Paid $%d (+%.1f Unrest, City Unrest: %.1f%%)" % [int(actual_cost), unrest_spike, city.city_unrest]
	elif tool_mode == "zone":
		if not city.road_graph.has_road(coord) and not city.occupied_tiles.has(coord):
			city.zones[coord] = tool_param
	elif tool_mode == "building":
		MicroCitySim.place_building(city, tool_param, coord, nation.current_era, false)
	elif tool_mode == "bulldoze":
		if city.road_graph.has_road(coord):
			city.road_graph.remove_road_tile(coord)
		elif city.occupied_tiles.has(coord):
			var uid: int = city.occupied_tiles[coord]
			var b: Dictionary = city.placed_buildings.get(uid, {})
			var orig: Vector2i = b.get("origin", coord)
			var sz: Vector2i = b.get("size", Vector2i.ONE)
			for dx in range(sz.x):
				for dy in range(sz.y):
					city.occupied_tiles.erase(orig + Vector2i(dx, dy))
			city.placed_buildings.erase(uid)
		elif city.zones.has(coord):
			city.zones.erase(coord)

func _on_canvas_draw() -> void:
	var city: CityData = GameState.get_active_city()
	if city == null:
		return
	var step: float = TILE_PX * cam_zoom

	var grid_rect := Rect2(cam_offset, Vector2(256.0 * step, 256.0 * step))
	canvas.draw_rect(grid_rect, Color(0.11, 0.16, 0.12, 1.0), true)
	canvas.draw_rect(grid_rect, Color(0.28, 0.42, 0.30, 1.0), false, 2.0)

	for coord in city.zones.keys():
		var z_type: String = city.zones[coord]
		var z_col := Color(0.2, 0.7, 0.3, 0.45) if z_type == "residential" else Color(0.85, 0.65, 0.15, 0.45)
		canvas.draw_rect(Rect2(cam_offset + Vector2(coord) * step, Vector2(step, step)), z_col, true)

	for coord in city.road_graph.road_tiles.keys():
		var r_id: String = city.road_graph.road_tiles[coord]
		var r_col := Color(0.45, 0.38, 0.30, 1.0)
		if r_id == "cobblestone_street":
			r_col = Color(0.55, 0.55, 0.60, 1.0)
		elif r_id == "paved_highway":
			r_col = Color(0.22, 0.24, 0.28, 1.0)
		if heatmap_traffic:
			var cong: float = clampf(city.road_graph.get_congestion_ratio(coord), 0.0, 1.0)
			r_col = Color(0.15, 0.85, 0.25, 1.0).lerp(Color(0.95, 0.15, 0.15, 1.0), cong)
		canvas.draw_rect(Rect2(cam_offset + Vector2(coord) * step, Vector2(step, step)), r_col, true)

	for b in city.placed_buildings.values():
		var orig: Vector2i = b["origin"]
		var sz: Vector2i = b["size"]
		var b_def: Dictionary = DataRegistry.get_building(b["building_id"])
		var cat: String = b_def.get("category", "")
		var b_col := Color(0.30, 0.55, 0.85, 1.0)
		if cat == "agriculture":
			b_col = Color(0.45, 0.72, 0.22, 1.0)
		elif cat == "industrial":
			b_col = Color(0.85, 0.55, 0.15, 1.0)
		elif cat == "utility":
			b_col = Color(0.15, 0.75, 0.85, 1.0)
		elif cat == "edge_node":
			b_col = Color(0.85, 0.25, 0.45, 1.0)
		var rect := Rect2(cam_offset + Vector2(orig) * step + Vector2(2, 2), Vector2(sz) * step - Vector2(4, 4))
		canvas.draw_rect(rect, b_col, true)

	for agent in city.commuters:
		var path: PackedVector2Array = agent["path"]
		var idx: int = int(agent["path_idx"])
		if idx < path.size():
			var pos: Vector2 = cam_offset + (path[idx] + Vector2(0.5, 0.5)) * step
			canvas.draw_circle(pos, maxf(3.0, step * 0.22), Color(0.2, 0.95, 1.0, 1.0))

	for veh in city.freight_vehicles:
		var path: PackedVector2Array = veh["path"]
		var idx: int = int(veh["path_idx"])
		if idx < path.size():
			var pos: Vector2 = cam_offset + (path[idx] + Vector2(0.25, 0.25)) * step
			canvas.draw_rect(Rect2(pos, Vector2(step * 0.5, step * 0.5)), Color(1.0, 0.9, 0.1, 1.0), true)

	if city.road_graph.is_valid_coord(hover_tile):
		var h_rect := Rect2(cam_offset + Vector2(hover_tile) * step, Vector2(step, step))
		canvas.draw_rect(h_rect, Color(1.0, 1.0, 1.0, 0.85), false, 2.0)