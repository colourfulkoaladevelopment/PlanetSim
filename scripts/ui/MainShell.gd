extends Control

@onready var tab_buttons: Array[Button] = [
	$TabNavigationStrip/BtnTab1,
	$TabNavigationStrip/BtnTab2,
	$TabNavigationStrip/BtnTab3,
	$TabNavigationStrip/BtnTab4
]
@onready var btn_save: Button = $TabNavigationStrip/BtnSaveGame
@onready var btn_load: Button = $TabNavigationStrip/BtnLoadGame
@onready var btn_referendum: Button = $TabNavigationStrip/BtnReferendum
@onready var tab_views: Array[Control] = [
	$TabViewportContainer/TabWorldMap,
	$TabViewportContainer/TabNationalDash,
	$TabViewportContainer/TabProvinceLogistics,
	$TabViewportContainer/TabCityBuilder
]
@onready var ref_modal: PanelContainer = $ModalOverlayLayer/ReferendumModal
@onready var ref_body: Label = $ModalOverlayLayer/ReferendumModal/VBox/BodyLabel
@onready var btn_vote_peace: Button = $ModalOverlayLayer/ReferendumModal/VBox/HBox/BtnVotePeace
@onready var btn_vote_war: Button = $ModalOverlayLayer/ReferendumModal/VBox/HBox/BtnVoteContinue

var active_tab_index: int = 0

func _ready() -> void:
	for i in range(tab_buttons.size()):
		var idx: int = i
		tab_buttons[i].pressed.connect(func() -> void: switch_tab(idx))
	btn_save.pressed.connect(_on_quick_save)
	btn_load.pressed.connect(_on_quick_load)
	btn_referendum.pressed.connect(func() -> void: VictoryManager.initiate_referendum())
	VictoryManager.referendum_triggered.connect(_on_referendum_triggered)
	VictoryManager.match_ended.connect(_on_match_ended)
	EraManager.nation_era_advanced.connect(func(_n: String, _e: int) -> void: AudioManager.play_sfx("era_up"))
	btn_vote_peace.pressed.connect(func() -> void: _cast_ref_vote(true))
	btn_vote_war.pressed.connect(func() -> void: _cast_ref_vote(false))
	TickEngine.micro_logic_tick.connect(_on_logic_tick)
	switch_tab(0)
	_update_tab_labels()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.ctrl_pressed and event.keycode == KEY_S:
			_on_quick_save()
			return
		elif event.ctrl_pressed and event.keycode == KEY_L:
			_on_quick_load()
			return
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

func _on_quick_save() -> void:
	var msg: String = SaveSerializer.save_game("quicksave")
	AudioManager.play_sfx("era_up")
	btn_save.text = "SAVED!"
	await get_tree().create_timer(1.5).timeout
	btn_save.text = "SAVE [Ctrl+S]"
	print(msg)

func _on_quick_load() -> void:
	var msg: String = SaveSerializer.load_game("quicksave.psim")
	AudioManager.play_sfx("click")
	btn_load.text = "LOADED!"
	_update_tab_labels()
	await get_tree().create_timer(1.5).timeout
	btn_load.text = "LOAD [Ctrl+L]"
	print(msg)

func switch_tab(index: int) -> void:
	AudioManager.play_sfx("click")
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

func _on_referendum_triggered(_alliance_id: String) -> void:
	AudioManager.play_sfx("alert")
	ref_body.text = "GLOBAL ALLIANCE REFERENDUM\n\nAll surviving nations belong to a single alliance.\nVote anonymously to ratify permanent peace or shatter the alliance:\n\n- RATIFY PEACE (Requires > 50.0%): +50% Max ELO Shared Victory\n- DISSOLVE ALLIANCE (>= 50.0%): 30-Day Truce, Border Redeployment & Free-For-All!"
	btn_vote_peace.visible = true
	btn_vote_war.visible = true
	ref_modal.visible = true

func _cast_ref_vote(peace: bool) -> void:
	var result_txt: String = VictoryManager.resolve_referendum(peace)
	AudioManager.play_sfx("era_up" if peace else "alert")
	ref_body.text = result_txt
	btn_vote_peace.visible = false
	btn_vote_war.text = "CONTINUE"
	btn_vote_war.visible = true
	if not VictoryManager.match_over:
		await get_tree().create_timer(2.5).timeout
		ref_modal.visible = false

func _on_match_ended(_v_type: String, _winner: String, _delta: float, summary: String) -> void:
	AudioManager.play_sfx("era_up")
	ref_body.text = summary
	btn_vote_peace.visible = false
	btn_vote_war.visible = false
	ref_modal.visible = true