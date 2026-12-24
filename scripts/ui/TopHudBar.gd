extends PanelContainer

@onready var nation_label: Label = $HBox/NationEraBox/NationLabel
@onready var era_label: Label = $HBox/NationEraBox/EraLabel
@onready var treasury_label: Label = $HBox/PillarStrip/TreasuryPill
@onready var energy_label: Label = $HBox/PillarStrip/EnergyPill
@onready var military_label: Label = $HBox/PillarStrip/MilitaryPill
@onready var pop_label: Label = $HBox/PillarStrip/PopPill
@onready var ler_label: Label = $HBox/LerPill/LerLabel
@onready var date_label: Label = $HBox/ClockBox/DateLabel
@onready var speed_buttons: Array[Button] = [
    $HBox/ClockBox/BtnPause,
    $HBox/ClockBox/Btn1x,
    $HBox/ClockBox/Btn2x,
    $HBox/ClockBox/Btn3x,
    $HBox/ClockBox/Btn4x
]

func _ready() -> void:
    TickEngine.micro_logic_tick.connect(_on_tick)
    TickEngine.speed_changed.connect(_on_speed_changed)
    speed_buttons[0].pressed.connect(func() -> void: TickEngine.set_speed(0))
    speed_buttons[1].pressed.connect(func() -> void: TickEngine.set_speed(1))
    speed_buttons[2].pressed.connect(func() -> void: TickEngine.set_speed(2))
    speed_buttons[3].pressed.connect(func() -> void: TickEngine.set_speed(3))
    speed_buttons[4].pressed.connect(func() -> void: TickEngine.set_speed(4))
    _refresh_all()
    _on_speed_changed(TickEngine.speed_multiplier)

func _on_tick(_tick: int) -> void:
    _refresh_all()

func _on_speed_changed(new_speed: int) -> void:
    for i in range(speed_buttons.size()):
        speed_buttons[i].button_pressed = (i == new_speed)

func _refresh_all() -> void:
    var nation: NationData = GameState.get_player_nation()
    if nation == null:
        return
    var era_data: Dictionary = DataRegistry.get_era(nation.current_era)
    nation_label.text = nation.display_name
    era_label.text = "[ERA %d: %s]" % [nation.current_era, String(era_data.get("display_name", "Ancient")).to_upper()]

    var food: float = float(nation.stockpiles.get("grain", 0.0)) + float(nation.stockpiles.get("rations", 0.0))
    treasury_label.text = "Treasury: $%d | Food: %d" % [int(nation.treasury), int(food)]

    var energy: float = float(nation.stockpiles.get("timber", 0.0)) + float(nation.stockpiles.get("refined_fuel", 0.0))
    energy_label.text = "Energy/Raw: %d u" % int(energy)

    var mil: float = float(nation.stockpiles.get("heavy_munitions", 0.0)) + float(nation.stockpiles.get("microchips", 0.0))
    military_label.text = "Mfg/Mil: %d u" % int(mil)

    pop_label.text = "Pop: %d | Intel: %d" % [nation.total_population, int(nation.intel_points)]

    var avg_ler: float = LogisticsBridge.get_national_average_ler(nation.nation_id)
    ler_label.text = "LER: %.2f" % avg_ler
    if avg_ler < 0.0:
        ler_label.modulate = Color("#ef4444")
    elif avg_ler < 40.0:
        ler_label.modulate = Color("#f59e0b")
    elif avg_ler < 80.0:
        ler_label.modulate = Color("#3b82f6")
    else:
        ler_label.modulate = Color("#10b981")

    date_label.text = TickEngine.get_formatted_date()
