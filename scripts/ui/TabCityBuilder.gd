extends Control

const TILE_PX: float = 24.0

@onready var canvas: Control = $MapViewport/CityCanvas
@onready var cat_tabs: Array[Button] = [
	$BottomDock/VBox/CategoryBar/CatRoads,
	$BottomDock/VBox/CategoryBar/CatZones,
	$BottomDock/VBox/CategoryBar/CatBuildings,
	$BottomDock/VBox/CategoryBar/CatTools
]
@onready var item_row: HBoxContainer = $BottomDock/VBox/ItemRow
@onready var heatmap_btn: Button = $BottomDock/VBox/CategoryBar/BtnHeatmap
@onready var inspector_title: Label = $InspectorCard/VBox/TitleLabel
@onready var inspector_body: Label = $InspectorCard/VBox/BodyLabel

var cam_offset: Vector2 = Vector2(-2100.0, -2600.0)
var cam_zoom: float = 1.0
var is_panning: bool = false
var is_painting: bool = false
var heatmap_traffic: bool = false

var active_cat: int = 0
var tool_mode: String = "road"
var tool_param: String = "dirt_path"
var tool_display: String = "Dirt Path ($10/tile)"
var hover_tile: Vector2i = Vector2i(128, 128)

const CATALOG_BY_CAT := [
	[
		{"mode": "road", "param": "dirt_path", "label": "Dirt Path ($10)", "icon": "caravan_gate"},
		{"mode": "road", "param": "cobblestone_street", "label": "Cobblestone ($25)", "icon": "stone_quarry"},
		{"mode": "road", "param": "brick_avenue", "label": "Brick Avenue ($60)", "icon": "elder_council"},
		{"mode": "road", "param": "freight_rail_track", "label": "Freight Rail ($120)", "icon": "freight_railhead"},
		{"mode": "road", "param": "paved_highway", "label": "Highway ($150)", "icon": "highway_interchange"}
	],
	[
		{"mode": "zone", "param": "residential", "label": "Residential Zone", "icon": "elder_council"},
		{"mode": "zone", "param": "commercial", "label": "Commercial Zone", "icon": "market_square"},
		{"mode": "zone", "param": "industrial", "label": "Industrial Zone", "icon": "steel_foundry"},
		{"mode": "zone", "param": "agriculture", "label": "Agriculture Zone", "icon": "subsistence_farm"}
	],
	[
		{"mode": "building", "param": "subsistence_farm", "label": "Farm ($150)", "icon": "subsistence_farm"},
		{"mode": "building", "param": "timber_camp", "label": "Timber Camp ($120)", "icon": "timber_camp"},
		{"mode": "building", "param": "stone_quarry", "label": "Quarry ($180)", "icon": "stone_quarry"},
		{"mode": "building", "param": "village_well", "label": "Well ($80)", "icon": "village_well"},
		{"mode": "building", "param": "granary", "label": "Granary ($200)", "icon": "granary"},
		{"mode": "building", "param": "caravan_gate", "label": "Export Gate ($300)", "icon": "caravan_gate"},
		{"mode": "building", "param": "steel_foundry", "label": "Steel Foundry ($2.5k)", "icon": "steel_foundry"},
		{"mode": "building", "param": "orbital_ring_tether", "label": "Orbital Tether ($400k)", "icon": "orbital_ring_tether"}
	],
	[
		{"mode": "inspect", "param": "", "label": "Inspect Tile", "icon": "elder_council"},
		{"mode": "bulldoze", "param": "", "label": "Bulldoze / Clear", "icon": "barracks"}
	]
]

func _ready() -> void:
	$MapViewport.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var city: CityData = GameState.get_active_city()
	if city != null:
		MicroCitySim.bootstrap_starter_city(city)
	TickEngine.micro_logic_tick.connect(_on_logic_tick)
	TickEngine.macro_daily_tick.connect(_on_daily_tick)

	for i in range(cat_tabs.size()):
		var idx: int = i
		cat_tabs[i].pressed.connect(func() -> void: _switch_category(idx))
	heatmap_btn.pressed.connect(_toggle_heatmap)
	canvas.draw.connect(_on_canvas_draw)
	_switch_category(0)
	_update_inspector()

func _switch_category(cat_idx: int) -> void:
	AudioManager.play_sfx("click")
	active_cat = cat_idx
	for i in range(cat_tabs.size()):
		cat_tabs[i].button_pressed = (i == cat_idx)

	for child in item_row.get_children():
		child.queue_free()

	var entries: Array = CATALOG_BY_CAT[cat_idx]
	for entry in entries:
		var btn := Button.new()
		btn.text = String(entry["label"])
		btn.icon = IconFactory.get_building_icon(String(entry["icon"]))
		btn.custom_minimum_size = Vector2(165, 42)
		var m: String = String(entry["mode"])
		var p: String = String(entry["param"])
		var lbl: String = String(entry["label"])
		btn.pressed.connect(func() -> void: _select_tool(m, p, lbl))
		item_row.add_child(btn)

	if not entries.is_empty():
		var first: Dictionary = entries[0]
		_select_tool(String(first["mode"]), String(first["param"]), String(first["label"]))

func _select_tool(mode: String, param: String, label_txt: String) -> void:
	AudioManager.play_sfx("click")
	tool_mode = mode
	tool_param = param
	tool_display = label_txt
	_update_inspector()

func _toggle_heatmap() -> void:
	AudioManager.play_sfx("click")
	heatmap_traffic = not heatmap_traffic
	heatmap_btn.text = "Traffic Overlay: ON" if heatmap_traffic else "Traffic Overlay: OFF"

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
		_update_inspector()
		if is_painting:
			_apply_tool_at(hover_tile)

func _update_inspector() -> void:
	var city: CityData = GameState.get_active_city()
	if city == null:
		return
	inspector_title.text = "TOOL: %s" % tool_display.to_upper()
	if not city.road_graph.is_valid_coord(hover_tile):
		inspector_body.text = "Cursor: Out of 256x256 bounds\nWASD / Right-Drag: Pan | Wheel: Zoom"
		return

	var lines := "Tile (%d, %d) — %s\n" % [hover_tile.x, hover_tile.y, city.display_name]
	if not city.grid_tiles.is_empty():
		var t_cell: Dictionary = city.grid_tiles[hover_tile.y * city.grid_size + hover_tile.x]
		lines += "Terrain: %s | Fertility: %d%%\n" % [String(t_cell.get("terrain", "flat_land")).capitalize(), int(float(t_cell.get("soil_fertility", 0.6)) * 100.0)]

	if city.road_graph.has_road(hover_tile):
		var r_id: String = city.road_graph.road_tiles[hover_tile]
		var cong: int = int(city.road_graph.get_congestion_ratio(hover_tile) * 100.0)
		lines += "Road: %s (Congestion: %d%%)\n" % [r_id.capitalize(), cong]
	elif city.occupied_tiles.has(hover_tile):
		var uid: int = city.occupied_tiles[hover_tile]
		var b: Dictionary = city.placed_buildings.get(uid, {})
		var b_def: Dictionary = DataRegistry.get_building(String(b.get("building_id", "")))
		lines += "Building: %s\nBuffer: %.1f u\n" % [String(b_def.get("display_name", "Structure")), float(b.get("output_buffer", 0.0))]
	elif city.zones.has(hover_tile):
		lines += "Zone: %s (Awaiting growth)\n" % String(city.zones[hover_tile]).capitalize()
	else:
		lines += "Status: Empty Land\n"

	lines += "City LER: %.2f | Unrest: %.1f%% | Pop: %d" % [city.logistics_efficiency_rating, city.city_unrest, city.population]
	inspector_body.text = lines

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
			AudioManager.play_sfx("build")
	elif tool_mode == "zone":
		if not city.road_graph.has_road(coord) and not city.occupied_tiles.has(coord):
			city.zones[coord] = tool_param
			AudioManager.play_sfx("click")
	elif tool_mode == "building":
		if MicroCitySim.place_building(city, tool_param, coord, nation.current_era, false):
			AudioManager.play_sfx("build")
	elif tool_mode == "bulldoze":
		if city.road_graph.has_road(coord):
			city.road_graph.remove_road_tile(coord)
			AudioManager.play_sfx("build")
		elif city.occupied_tiles.has(coord):
			var uid: int = city.occupied_tiles[coord]
			var b: Dictionary = city.placed_buildings.get(uid, {})
			var orig: Vector2i = b.get("origin", coord)
			var sz: Vector2i = b.get("size", Vector2i.ONE)
			for dx in range(sz.x):
				for dy in range(sz.y):
					city.occupied_tiles.erase(orig + Vector2i(dx, dy))
			city.placed_buildings.erase(uid)
			AudioManager.play_sfx("build")
		elif city.zones.has(coord):
			city.zones.erase(coord)
	_update_inspector()

func _on_canvas_draw() -> void:
	var city: CityData = GameState.get_active_city()
	if city == null:
		return
	var step: float = TILE_PX * cam_zoom

	var grid_rect := Rect2(cam_offset, Vector2(256.0 * step, 256.0 * step))
	canvas.draw_rect(grid_rect, Color(0.11, 0.16, 0.12, 1.0), true)

	var min_x: int = clampi(int(floor(-cam_offset.x / step)) - 1, 0, 255)
	var max_x: int = clampi(int(ceil((canvas.size.x - cam_offset.x) / step)) + 1, 0, 255)
	var min_y: int = clampi(int(floor(-cam_offset.y / step)) - 1, 0, 255)
	var max_y: int = clampi(int(ceil((canvas.size.y - cam_offset.y) / step)) + 1, 0, 255)

	if not city.grid_tiles.is_empty():
		for y in range(min_y, max_y + 1):
			for x in range(min_x, max_x + 1):
				var t_cell: Dictionary = city.grid_tiles[y * city.grid_size + x]
				var t_name: String = String(t_cell.get("terrain", "flat_land"))
				var fert: float = float(t_cell.get("soil_fertility", 0.6))
				var forest: float = float(t_cell.get("forest_density", 0.2))
				var t_col := Color(0.12, 0.18, 0.13, 1.0)
				if t_name == "river":
					t_col = Color(0.12, 0.42, 0.72, 1.0)
				elif t_name == "mineral_deposit":
					t_col = Color(0.32, 0.28, 0.36, 1.0)
				elif t_name == "hill":
					t_col = Color(0.24, 0.25, 0.21, 1.0)
				elif fert > 0.85:
					t_col = Color(0.16, 0.24, 0.14, 1.0)
				elif forest > 0.70:
					t_col = Color(0.08, 0.15, 0.09, 1.0)
				canvas.draw_rect(Rect2(cam_offset + Vector2(x, y) * step, Vector2(step, step)), t_col, true)

	canvas.draw_rect(grid_rect, Color(0.28, 0.42, 0.30, 1.0), false, 2.0)

	for coord in city.zones.keys():
		var z_type: String = city.zones[coord]
		var z_col := Color(0.2, 0.75, 0.35, 0.45)
		if z_type == "commercial":
			z_col = Color(0.2, 0.55, 0.90, 0.45)
		elif z_type == "industrial":
			z_col = Color(0.85, 0.60, 0.15, 0.45)
		elif z_type == "agriculture":
			z_col = Color(0.65, 0.80, 0.20, 0.45)
		canvas.draw_rect(Rect2(cam_offset + Vector2(coord) * step, Vector2(step, step)), z_col, true)

	for coord in city.road_graph.road_tiles.keys():
		var r_id: String = city.road_graph.road_tiles[coord]
		var r_col := Color(0.45, 0.38, 0.30, 1.0)
		if r_id == "cobblestone_street":
			r_col = Color(0.55, 0.55, 0.60, 1.0)
		elif r_id == "brick_avenue":
			r_col = Color(0.62, 0.34, 0.28, 1.0)
		elif r_id == "freight_rail_track":
			r_col = Color(0.25, 0.48, 0.68, 1.0)
		elif r_id == "paved_highway":
			r_col = Color(0.22, 0.24, 0.28, 1.0)
		if heatmap_traffic:
			var cong: float = clampf(city.road_graph.get_congestion_ratio(coord), 0.0, 1.0)
			r_col = Color(0.15, 0.85, 0.25, 1.0).lerp(Color(0.95, 0.15, 0.15, 1.0), cong)
		canvas.draw_rect(Rect2(cam_offset + Vector2(coord) * step, Vector2(step, step)), r_col, true)

	# Draw Unique Per-Building 32x32 Sprites with Drop Shadows
	for b in city.placed_buildings.values():
		var orig: Vector2i = b["origin"]
		var sz: Vector2i = b["size"]
		var b_id: String = String(b["building_id"])
		var b_def: Dictionary = DataRegistry.get_building(b_id)
		var cat: String = String(b_def.get("category", "civic"))
		var tex: Texture2D = IconFactory.get_building_icon(b_id, cat)
		var rect := Rect2(cam_offset + Vector2(orig) * step + Vector2(1, 1), Vector2(sz) * step - Vector2(2, 2))
		canvas.draw_rect(Rect2(rect.position + Vector2(3, 3), rect.size), Color(0, 0, 0, 0.45), true)
		canvas.draw_texture_rect(tex, rect, false)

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
		canvas.draw_rect(h_rect, Color(1.0, 1.0, 1.0, 0.9), false, 2.0)