class_name WorldGen
extends RefCounted

static func generate_city_terrain(city: CityData, match_seed: int = 1337) -> void:
	if not city.grid_tiles.is_empty():
		return
	var noise := FastNoiseLite.new()
	noise.seed = match_seed + city.city_id.hash()
	noise.frequency = 0.035

	city.grid_tiles.resize(city.grid_size * city.grid_size)
	for y in range(city.grid_size):
		var river_center: int = 112 + int(sin(float(y) * 0.09) * 4.0)
		for x in range(city.grid_size):
			var idx: int = y * city.grid_size + x
			var t_type: String = "flat_land"
			var fert: float = 0.65
			var forest: float = 0.25
			var n_val: float = noise.get_noise_2d(float(x), float(y))

			if abs(x - river_center) <= 1:
				t_type = "river"
				fert = 0.0
				forest = 0.0
			elif abs(x - river_center) <= 14:
				t_type = "flat_land"
				fert = 0.92
				forest = 0.15
			elif n_val > 0.42:
				t_type = "mineral_deposit"
				fert = 0.25
				forest = 0.10
			elif n_val > 0.26:
				t_type = "hill"
				fert = 0.35
				forest = 0.30
			elif n_val < -0.25:
				t_type = "flat_land"
				fert = 0.55
				forest = 0.85

			city.grid_tiles[idx] = {
				"terrain": t_type,
				"soil_fertility": fert,
				"forest_density": forest
			}