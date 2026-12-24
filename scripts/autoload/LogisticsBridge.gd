extends Node

signal ler_updated(city_id: String, new_ler: float)

func update_city_ler(city_id: String, raw_ler: float) -> float:
    var city: CityData = GameState.cities_dict.get(city_id, null)
    if city == null:
        return 50.0
    city.logistics_efficiency_rating = SaveSerializer.clamp_ler(raw_ler)
    ler_updated.emit(city_id, city.logistics_efficiency_rating)
    return city.logistics_efficiency_rating

func get_national_average_ler(nation_id: String) -> float:
    var total: float = 0.0
    var count: int = 0
    for city in GameState.cities_dict.values():
        if city.owner_nation_id == nation_id:
            total += city.logistics_efficiency_rating
            count += 1
    if count == 0:
        return 50.0
    return SaveSerializer.clamp_ler(total / float(count))
