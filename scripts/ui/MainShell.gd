extends Control

@onready var tab_buttons: Array[Button] = [
    $TabNavigationStrip/BtnTab1,
    $TabNavigationStrip/BtnTab2,
    $TabNavigationStrip/BtnTab3,
    $TabNavigationStrip/BtnTab4
]
@onready var btn_referendum: Button = $TabNavigationStrip/BtnReferendum
@onready var tab_views: Array[Control] = [
    $TabViewportContainer/TabWorldMap,
    $TabViewportContainer/TabNationalDash,
    $TabViewportContainer/TabProvinceLogistics,
    $TabViewportContainer/TabCityBuilder
]

var active_tab_index: int = 0

func _ready() -> void:
    for i in range(tab_buttons.size()):
        var idx: int = i
        tab_buttons[i].pressed.connect(func() -> void: switch_tab(idx))
    TickEngine.micro_logic_tick.connect(_on_logic_tick)
    switch_tab(0)
    _update_tab_labels()

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        match event.keycode:
            KEY_F1:
                switch_tab(0)
            KEY_F2:
                switch_tab(1)
            KEY_F3:
                switch_tab(2)
            KEY_F4:
                switch_tab(3)
            KEY_SPACE:
                TickEngine.toggle_pause()
            KEY_1:
                TickEngine.set_speed(1)
            KEY_2:
                TickEngine.set_speed(2)
            KEY_3:
                TickEngine.set_speed(3)
            KEY_4:
                TickEngine.set_speed(4)

func switch_tab(index: int) -> void:
    active_tab_index = clampi(index, 0, tab_views.size() - 1)
    for i in range(tab_views.size()):
        tab_views[i].visible = (i == active_tab_index)
        tab_buttons[i].button_pressed = (i == active_tab_index)

func _on_logic_tick(_tick: int) -> void:
    _update_tab_labels()

func _update_tab_labels() -> void:
    var city: CityData = GameState.get_active_city()
    if city != null:
        var is_steam_deck: bool = DisplayServer.window_get_size().x < 1440
        if is_steam_deck:
            tab_buttons[3].text = "[F4] %s (LER %.1f)" % [city.display_name.left(4).to_upper(), city.logistics_efficiency_rating]
        else:
            tab_buttons[3].text = "[F4] CITY: %s (LER: %.1f)" % [city.display_name.to_upper(), city.logistics_efficiency_rating]
    btn_referendum.visible = (GameState.alliances_dict.size() == 1 and GameState.nations_dict.size() >= 2)
