extends Node

signal speed_changed(new_speed: int)
signal micro_logic_tick(logic_tick: int)
signal macro_daily_tick(daily_tick: int)
signal macro_monthly_tick(monthly_tick: int)

const PHYSICS_TICKS_PER_LOGIC_TICK: int = 60
const LOGIC_TICKS_PER_DAILY_TICK: int = 24
const DAILY_TICKS_PER_MONTHLY_TICK: int = 30

var speed_multiplier: int = 1

func set_speed(mult: int) -> void:
    speed_multiplier = clampi(mult, 0, 4)
    speed_changed.emit(speed_multiplier)

func toggle_pause() -> void:
    if speed_multiplier == 0:
        set_speed(1)
    else:
        set_speed(0)

func _physics_process(_delta: float) -> void:
    if speed_multiplier <= 0:
        return
    for _step in range(speed_multiplier):
        GameState.current_physics_tick += 1
        if GameState.current_physics_tick % PHYSICS_TICKS_PER_LOGIC_TICK == 0:
            GameState.current_logic_tick += 1
            micro_logic_tick.emit(GameState.current_logic_tick)
            if GameState.current_logic_tick % LOGIC_TICKS_PER_DAILY_TICK == 0:
                GameState.current_daily_tick += 1
                macro_daily_tick.emit(GameState.current_daily_tick)
                if GameState.current_daily_tick % DAILY_TICKS_PER_MONTHLY_TICK == 0:
                    GameState.current_monthly_tick += 1
                    macro_monthly_tick.emit(GameState.current_monthly_tick)

func get_formatted_date() -> String:
    var nation: NationData = GameState.get_player_nation()
    var era_data: Dictionary = DataRegistry.get_era(nation.current_era if nation else 1)
    var start_year: int = int(era_data.get("year_start", -3000))
    var total_days: int = GameState.current_daily_tick
    var year: int = start_year + int(total_days / 360)
    var day_of_year: int = total_days % 360
    var month: int = int(day_of_year / 30) + 1
    var day: int = (day_of_year % 30) + 1
    if year < 0:
        return "%d BCE-%02d-%02d" % [abs(year), month, day]
    return "%04d-%02d-%02d" % [year, month, day]
