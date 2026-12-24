extends Node

var building_textures: Dictionary = {}
var city_textures: Dictionary = {}
var unit_textures: Dictionary = {}

func _ready() -> void:
	# Unique 32x32 Building Sprites
	building_textures["subsistence_farm"] = _draw_farm()
	building_textures["timber_camp"] = _draw_timber_camp()
	building_textures["stone_quarry"] = _draw_stone_quarry()
	building_textures["village_well"] = _draw_well()
	building_textures["granary"] = _draw_granary()
	building_textures["elder_council"] = _draw_civic_hall()
	building_textures["barracks"] = _draw_barracks()
	building_textures["caravan_gate"] = _draw_caravan_gate()
	building_textures["watermill_bakery"] = _draw_bakery()
	building_textures["guild_blacksmith"] = _draw_foundry(Color("#78350f"), Color("#f97316"))
	building_textures["market_square"] = _draw_market()
	building_textures["stone_aqueduct"] = _draw_well()
	building_textures["coal_power_plant"] = _draw_power_plant(Color("#374151"), Color("#ef4444"))
	building_textures["steel_foundry"] = _draw_foundry(Color("#334155"), Color("#38bdf8"))
	building_textures["freight_railhead"] = _draw_railhead()
	building_textures["oil_refinery"] = _draw_refinery()
	building_textures["highway_interchange"] = _draw_railhead()
	building_textures["semiconductor_fab"] = _draw_chip_fab()
	building_textures["container_seaport"] = _draw_seaport()
	building_textures["orbital_ring_tether"] = _draw_orbital_tether()

	# City Skyline Icons (Era-scaled)
	city_textures["city_ancient"] = _draw_city_skyline(Color("#d97706"), false)
	city_textures["city_modern"] = _draw_city_skyline(Color("#38bdf8"), true)

	# Military Division Icons
	unit_textures["land"] = _draw_unit_badge(Color("#1d4ed8"), "shield")
	unit_textures["naval"] = _draw_unit_badge(Color("#0e7490"), "anchor")
	unit_textures["air"] = _draw_unit_badge(Color("#6d28d9"), "wing")

func get_building_icon(building_id: String, category: String = "civic") -> Texture2D:
	if building_textures.has(building_id):
		return building_textures[building_id]
	if category == "agriculture":
		return building_textures["subsistence_farm"]
	elif category == "industrial":
		return building_textures["steel_foundry"]
	elif category == "utility":
		return building_textures["village_well"]
	elif category == "edge_node":
		return building_textures["caravan_gate"]
	return building_textures["elder_council"]

func get_city_icon(era: int) -> Texture2D:
	return city_textures["city_modern"] if era >= 4 else city_textures["city_ancient"]

func get_unit_icon(domain: String) -> Texture2D:
	return unit_textures.get(domain, unit_textures["land"])

func _base_img(bg: Color, border: Color) -> Image:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(bg)
	for i in range(32):
		img.set_pixel(i, 0, border)
		img.set_pixel(i, 31, border.darkened(0.35))
		img.set_pixel(0, i, border)
		img.set_pixel(31, i, border.darkened(0.35))
	return img

func _fill_rect(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	for x in range(clampi(x0, 0, 31), clampi(x0 + w, 0, 32)):
		for y in range(clampi(y0, 0, 31), clampi(y0 + h, 0, 32)):
			img.set_pixel(x, y, col)

func _draw_farm() -> ImageTexture:
	var img := _base_img(Color("#3f6212"), Color("#a3e635"))
	for row in range(4, 28, 4):
		_fill_rect(img, 3, row, 26, 2, Color("#eab308"))
	_fill_rect(img, 4, 4, 8, 8, Color("#dc2626"))
	_fill_rect(img, 5, 5, 6, 2, Color("#fef08a"))
	return ImageTexture.create_from_image(img)

func _draw_timber_camp() -> ImageTexture:
	var img := _base_img(Color("#365314"), Color("#84cc16"))
	for i in range(3):
		_fill_rect(img, 4, 18 + i * 3, 14, 2, Color("#92400e"))
		_fill_rect(img, 18, 18 + i * 3, 2, 2, Color("#fde68a"))
	_fill_rect(img, 18, 5, 10, 10, Color("#15803d"))
	_fill_rect(img, 22, 15, 2, 4, Color("#78350f"))
	return ImageTexture.create_from_image(img)

func _draw_stone_quarry() -> ImageTexture:
	var img := _base_img(Color("#44403c"), Color("#a8a29e"))
	_fill_rect(img, 5, 6, 10, 8, Color("#78716c"))
	_fill_rect(img, 16, 10, 11, 10, Color("#57534e"))
	_fill_rect(img, 7, 17, 12, 9, Color("#d6d3d1"))
	return ImageTexture.create_from_image(img)

func _draw_well() -> ImageTexture:
	var img := _base_img(Color("#1e293b"), Color("#38bdf8"))
	_fill_rect(img, 7, 7, 18, 18, Color("#94a3b8"))
	_fill_rect(img, 10, 10, 12, 12, Color("#0284c7"))
	_fill_rect(img, 12, 12, 5, 5, Color("#bae6fd"))
	return ImageTexture.create_from_image(img)

func _draw_granary() -> ImageTexture:
	var img := _base_img(Color("#713f12"), Color("#facc15"))
	_fill_rect(img, 6, 8, 9, 18, Color("#d97706"))
	_fill_rect(img, 17, 8, 9, 18, Color("#b45309"))
	_fill_rect(img, 6, 6, 9, 2, Color("#fef08a"))
	_fill_rect(img, 17, 6, 9, 2, Color("#fef08a"))
	return ImageTexture.create_from_image(img)

func _draw_civic_hall() -> ImageTexture:
	var img := _base_img(Color("#1e3a8a"), Color("#60a5fa"))
	_fill_rect(img, 5, 6, 22, 4, Color("#dbeafe"))
	for col_x in [7, 12, 18, 23]:
		_fill_rect(img, col_x, 10, 2, 14, Color("#f8fafc"))
	_fill_rect(img, 4, 24, 24, 3, Color("#93c5fd"))
	return ImageTexture.create_from_image(img)

func _draw_barracks() -> ImageTexture:
	var img := _base_img(Color("#7f1d1d"), Color("#f87171"))
	_fill_rect(img, 5, 8, 22, 16, Color("#991b1b"))
	_fill_rect(img, 13, 12, 6, 8, Color("#fbbf24"))
	return ImageTexture.create_from_image(img)

func _draw_caravan_gate() -> ImageTexture:
	var img := _base_img(Color("#881337"), Color("#fb7185"))
	_fill_rect(img, 4, 6, 6, 20, Color("#f43f5e"))
	_fill_rect(img, 22, 6, 6, 20, Color("#f43f5e"))
	_fill_rect(img, 4, 6, 24, 5, Color("#ffe4e6"))
	return ImageTexture.create_from_image(img)

func _draw_bakery() -> ImageTexture:
	var img := _base_img(Color("#78350f"), Color("#fbbf24"))
	_fill_rect(img, 6, 8, 14, 16, Color("#b45309"))
	_fill_rect(img, 21, 10, 5, 12, Color("#38bdf8"))
	return ImageTexture.create_from_image(img)

func _draw_market() -> ImageTexture:
	var img := _base_img(Color("#065f46"), Color("#34d399"))
	_fill_rect(img, 5, 7, 10, 8, Color("#f59e0b"))
	_fill_rect(img, 17, 7, 10, 8, Color("#ec4899"))
	_fill_rect(img, 10, 17, 12, 8, Color("#3b82f6"))
	return ImageTexture.create_from_image(img)

func _draw_power_plant(bg: Color, glow: Color) -> ImageTexture:
	var img := _base_img(bg, glow)
	_fill_rect(img, 5, 12, 22, 14, Color("#1f2937"))
	_fill_rect(img, 8, 4, 4, 8, Color("#9ca3af"))
	_fill_rect(img, 18, 4, 4, 8, Color("#9ca3af"))
	_fill_rect(img, 10, 16, 12, 4, glow)
	return ImageTexture.create_from_image(img)

func _draw_foundry(bg: Color, glow: Color) -> ImageTexture:
	var img := _base_img(bg, glow)
	_fill_rect(img, 5, 9, 22, 17, Color("#1e293b"))
	_fill_rect(img, 11, 14, 10, 10, glow)
	return ImageTexture.create_from_image(img)

func _draw_railhead() -> ImageTexture:
	var img := _base_img(Color("#1e293b"), Color("#38bdf8"))
	_fill_rect(img, 3, 10, 26, 3, Color("#94a3b8"))
	_fill_rect(img, 3, 19, 26, 3, Color("#94a3b8"))
	_fill_rect(img, 8, 8, 16, 16, Color("#0284c7"))
	return ImageTexture.create_from_image(img)

func _draw_refinery() -> ImageTexture:
	var img := _base_img(Color("#312e81"), Color("#a78bfa"))
	_fill_rect(img, 6, 8, 8, 18, Color("#cbd5e1"))
	_fill_rect(img, 18, 10, 8, 16, Color("#94a3b8"))
	return ImageTexture.create_from_image(img)

func _draw_chip_fab() -> ImageTexture:
	var img := _base_img(Color("#0f172a"), Color("#22d3ee"))
	_fill_rect(img, 8, 8, 16, 16, Color("#0891b2"))
	_fill_rect(img, 11, 11, 10, 10, Color("#cffafe"))
	return ImageTexture.create_from_image(img)

func _draw_seaport() -> ImageTexture:
	var img := _base_img(Color("#0c4a6e"), Color("#38bdf8"))
	_fill_rect(img, 4, 18, 24, 8, Color("#0284c7"))
	_fill_rect(img, 8, 8, 5, 10, Color("#f97316"))
	_fill_rect(img, 16, 10, 8, 8, Color("#eab308"))
	return ImageTexture.create_from_image(img)

func _draw_orbital_tether() -> ImageTexture:
	var img := _base_img(Color("#3b0764"), Color("#e879f9"))
	_fill_rect(img, 6, 22, 20, 5, Color("#a855f7"))
	_fill_rect(img, 14, 3, 4, 20, Color("#f5d0fe"))
	return ImageTexture.create_from_image(img)

func _draw_city_skyline(accent: Color, modern: bool) -> ImageTexture:
	var img := _base_img(Color("#0f172a"), accent)
	if modern:
		_fill_rect(img, 5, 12, 5, 16, Color("#64748b"))
		_fill_rect(img, 12, 5, 7, 23, Color("#94a3b8"))
		_fill_rect(img, 21, 9, 6, 19, Color("#475569"))
		_fill_rect(img, 14, 8, 3, 2, Color("#38bdf8"))
		_fill_rect(img, 14, 13, 3, 2, Color("#38bdf8"))
	else:
		_fill_rect(img, 5, 15, 7, 13, Color("#b45309"))
		_fill_rect(img, 13, 10, 8, 18, Color("#d97706"))
		_fill_rect(img, 22, 16, 5, 12, Color("#92400e"))
	return ImageTexture.create_from_image(img)

func _draw_unit_badge(bg: Color, glyph: String) -> ImageTexture:
	var img := _base_img(bg, Color.WHITE)
	if glyph == "shield":
		_fill_rect(img, 10, 8, 12, 14, Color("#fde047"))
	elif glyph == "anchor":
		_fill_rect(img, 14, 7, 4, 16, Color("#bae6fd"))
		_fill_rect(img, 9, 18, 14, 3, Color("#bae6fd"))
	else:
		_fill_rect(img, 6, 13, 20, 4, Color("#f3e8ff"))
	return ImageTexture.create_from_image(img)