extends Control

@onready var income_slider: HSlider = $HBox/LeftCol/VBox/IncomeSlider
@onready var corp_slider: HSlider = $HBox/LeftCol/VBox/CorpSlider
@onready var tariff_slider: HSlider = $HBox/LeftCol/VBox/TariffSlider
@onready var rd_slider: HSlider = $HBox/LeftCol/VBox/RdSlider
@onready var fiscal_summary: Label = $HBox/LeftCol/VBox/FiscalSummary
@onready var btn_crop_rot: CheckButton = $HBox/LeftCol/VBox/BtnCropRotation
@onready var btn_forestry: CheckButton = $HBox/LeftCol/VBox/BtnForestry
@onready var btn_restructure: Button = $HBox/LeftCol/VBox/BtnRestructure

@onready var era_banner_label: Label = $HBox/CenterCol/VBox/EraBanner/HBox/EraProgressLabel
@onready var btn_graduate: Button = $HBox/CenterCol/VBox/EraBanner/HBox/BtnGraduateEra
@onready var tech_grid: GridContainer = $HBox/CenterCol/VBox/TechScroll/TechGrid

@onready var demo_label: Label = $HBox/RightCol/VBox/DemographicsLabel

func _ready() -> void:
	TickEngine.macro_daily_tick.connect(_on_daily_tick)
	income_slider.value_changed.connect(func(v: float) -> void: EconomySim.income_tax_rate = v / 100.0; _refresh_ui())
	corp_slider.value_changed.connect(func(v: float) -> void: EconomySim.corporate_tax_rate = v / 100.0; _refresh_ui())
	tariff_slider.value_changed.connect(func(v: float) -> void: EconomySim.tariff_rate = v / 100.0; _refresh_ui())
	rd_slider.value_changed.connect(func(v: float) -> void: EconomySim.rd_funding_slider = v / 100.0; _refresh_ui())
	btn_crop_rot.toggled.connect(func(on: bool) -> void: EconomySim.crop_rotation_enabled = on)
	btn_forestry.toggled.connect(func(on: bool) -> void: EconomySim.sustainable_forestry_enabled = on)
	btn_restructure.pressed.connect(_on_restructure_pressed)
	btn_graduate.pressed.connect(_on_graduate_pressed)
	_build_tech_buttons()
	_refresh_ui()

func _on_daily_tick(_daily_tick: int) -> void:
	var nation: NationData = GameState.get_player_nation()
	if nation != null:
		EconomySim.step_national_daily(nation)
	if visible:
		_refresh_ui()

func _build_tech_buttons() -> void:
	for child in tech_grid.get_children():
		child.queue_free()
	var sorted_ids: Array = DataRegistry.tech_tree.keys()
	sorted_ids.sort_custom(func(a: String, b: String) -> bool:
		return int(DataRegistry.get_tech(a).get("era", 1)) < int(DataRegistry.get_tech(b).get("era", 1))
	)
	for t_id in sorted_ids:
		var t_def: Dictionary = DataRegistry.get_tech(t_id)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(215, 64)
		btn.clip_text = true
		btn.pressed.connect(func() -> void: _select_tech(t_id))
		btn.name = "TechBtn_" + t_id
		tech_grid.add_child(btn)

func _select_tech(tech_id: String) -> void:
	var nation: NationData = GameState.get_player_nation()
	if nation != null and EconomySim.can_research_tech(nation, tech_id):
		nation.active_tech_id = tech_id
		nation.tech_progress_rp = 0.0
		_refresh_ui()

func _on_graduate_pressed() -> void:
	if EraManager.graduate_era(GameState.player_nation_id):
		_refresh_ui()

func _on_restructure_pressed() -> void:
	var nation: NationData = GameState.get_player_nation()
	if EconomySim.enact_sovereign_restructuring(nation):
		_refresh_ui()

func _refresh_ui() -> void:
	var nation: NationData = GameState.get_player_nation()
	if nation == null:
		return

	fiscal_summary.text = "Income Tax: %d%% | Corp Tax: %d%% | Tariff: %d%% | R&D: %d%%\nGross Rev: $%.1f/d | Net Treasury: $%.1f/d | R&D: +%.1f RP/d" % [
		int(EconomySim.income_tax_rate * 100.0),
		int(EconomySim.corporate_tax_rate * 100.0),
		int(EconomySim.tariff_rate * 100.0),
		int(EconomySim.rd_funding_slider * 100.0),
		EconomySim.last_gross_daily_rev,
		EconomySim.last_net_daily_treasury,
		EconomySim.last_daily_rp
	]

	btn_restructure.visible = (nation.default_days_count >= 30)

	# Update Pinned Era Progression Banner
	var next_era_data: Dictionary = DataRegistry.get_era(nation.current_era + 1)
	if next_era_data.is_empty():
		era_banner_label.text = "ERA 8: STELLAR ERA REACHED (MAX ERA)"
		btn_graduate.disabled = true
		btn_graduate.text = "MAX ERA"
	else:
		var req_t: int = int(next_era_data.get("required_tech_count", 0))
		var cost: float = float(next_era_data.get("era_graduation_cost", 0.0))
		era_banner_label.text = "Current: Era %d | Techs Unlocked: %d / %d | Next Era Cost: $%d" % [
			nation.current_era, nation.unlocked_techs.size(), req_t, int(cost)
		]
		btn_graduate.disabled = not EraManager.can_graduate_era(nation.nation_id)
		btn_graduate.text = "GRADUATE TO ERA %d ($%d)" % [nation.current_era + 1, int(cost)]

	# Update Tech Buttons
	for btn in tech_grid.get_children():
		if not (btn is Button):
			continue
		var t_id: String = btn.name.replace("TechBtn_", "")
		var t_def: Dictionary = DataRegistry.get_tech(t_id)
		var era_num: int = int(t_def.get("era", 1))
		var title: String = String(t_def.get("display_name", t_id))
		var cost_rp: float = float(t_def.get("research_point_cost", 100.0))
		if t_id in nation.unlocked_techs:
			btn.text = "[E%d] %s\n[UNLOCKED]" % [era_num, title]
			btn.modulate = Color("#22c55e")
		elif t_id == nation.active_tech_id:
			var pct: int = int((nation.tech_progress_rp / maxf(1.0, cost_rp)) * 100.0)
			btn.text = "[E%d] %s\nRESEARCHING (%d%%)" % [era_num, title, pct]
			btn.modulate = Color("#38bdf8")
		elif EconomySim.can_research_tech(nation, t_id):
			btn.text = "[E%d] %s\n(%d RP)" % [era_num, title, int(cost_rp)]
			btn.modulate = Color.WHITE
		else:
			btn.text = "[E%d] %s\n[LOCKED]" % [era_num, title]
			btn.modulate = Color(0.55, 0.55, 0.60, 1.0)

	# Update Demographics & Ledger
	var cap: CityData = GameState.cities_dict.get("city_capital", null)
	var port: CityData = GameState.cities_dict.get("city_port", null)
	var cap_unrest: float = cap.city_unrest if cap else 0.0
	var port_unrest: float = port.city_unrest if port else 0.0
	demo_label.text = "NATIONAL DEMOGRAPHICS & CIVIC HEALTH\n\nTotal Population: %d\nAdult Workforce (65%%): %d\nIntel Points: %d\nSovereign Default Days: %d\n\nCITY UNREST STATUS:\n- New Alexandria Unrest: %.1f%%\n- Port Aurelia Unrest: %.1f%%\n\nTip: Widening Era 1-2 Dirt/Cobble roads\nin Era 4+ multiplies cost & adds +0.8 unrest/tile!" % [
		nation.total_population,
		int(float(nation.total_population) * 0.65),
		int(nation.intel_points),
		nation.default_days_count,
		cap_unrest,
		port_unrest
	]