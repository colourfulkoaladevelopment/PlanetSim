class_name SaveSerializer
extends RefCounted

const MIN_LER: float = -0.25
const MAX_LER: float = 100.0

static func clamp_ler(raw_val: float) -> float:
    return clampf(raw_val, MIN_LER, MAX_LER)

static func serialize_city(city: CityData) -> Dictionary:
    return {
        "city_id": city.city_id,
        "display_name": city.display_name,
        "province_id": city.province_id,
        "owner_nation_id": city.owner_nation_id,
        "grid_size": city.grid_size,
        "logistics_efficiency_rating": clamp_ler(city.logistics_efficiency_rating),
        "snapshot_ler": clamp_ler(city.snapshot_ler),
        "days_since_micro_exit": city.days_since_micro_exit,
        "city_unrest": clampf(city.city_unrest, 0.0, 100.0),
        "riot_immunity_ticks": city.riot_immunity_ticks,
        "strike_shock_cooldown_ticks": city.strike_shock_cooldown_ticks,
        "cyber_lockdown_ticks": city.cyber_lockdown_ticks,
        "power_factor": city.power_factor,
        "water_factor": city.water_factor,
        "population": city.population
    }

static func deserialize_city(data: Dictionary) -> CityData:
    var city := CityData.new()
    city.city_id = data.get("city_id", "")
    city.display_name = data.get("display_name", "Capital")
    city.province_id = data.get("province_id", "")
    city.owner_nation_id = data.get("owner_nation_id", "")
    city.grid_size = int(data.get("grid_size", 256))
    city.logistics_efficiency_rating = clamp_ler(float(data.get("logistics_efficiency_rating", 50.0)))
    city.snapshot_ler = clamp_ler(float(data.get("snapshot_ler", 50.0)))
    city.days_since_micro_exit = int(data.get("days_since_micro_exit", 0))
    city.city_unrest = clampf(float(data.get("city_unrest", 0.0)), 0.0, 100.0)
    city.riot_immunity_ticks = int(data.get("riot_immunity_ticks", 0))
    city.strike_shock_cooldown_ticks = int(data.get("strike_shock_cooldown_ticks", 0))
    city.cyber_lockdown_ticks = int(data.get("cyber_lockdown_ticks", 0))
    city.power_factor = float(data.get("power_factor", 1.0))
    city.water_factor = float(data.get("water_factor", 1.0))
    city.population = int(data.get("population", 2500))
    return city
