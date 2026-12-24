extends Node

var textures: Dictionary = {}

func _ready() -> void:
	textures["agriculture"] = _make_icon(Color("#65a30d"), "farm")
	textures["industrial"] = _make_icon(Color("#d97706"), "gear")
	textures["utility"] = _make_icon(Color("#0891b2"), "drop")
	textures["edge_node"] = _make_icon(Color("#e11d48"), "gate")
	textures["civic"] = _make_icon(Color("#2563eb"), "civic")
	textures["military"] = _make_icon(Color("#dc2626"), "shield")
	textures["megaproject"] = _make_icon(Color("#9333ea"), "orbit")

func get_icon(category: String) -> Texture2D:
	return textures.get(category, textures["civic"])

func _make_icon(base_col: Color, glyph: String) -> ImageTexture:
	var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	img.fill(base_col)
	for x in range(24):
		img.set_pixel(x, 0, Color.WHITE)
		img.set_pixel(x, 23, Color.WHITE)
	for y in range(24):
		img.set_pixel(0, y, Color.WHITE)
		img.set_pixel(23, y, Color.WHITE)
	for x in range(7, 17):
		for y in range(7, 17):
			if glyph == "farm" and (x + y) % 2 == 0:
				img.set_pixel(x, y, Color("#fef08a"))
			elif glyph == "gear" and (x == 11 or x == 12 or y == 11 or y == 12):
				img.set_pixel(x, y, Color.WHITE)
			elif glyph == "drop" and abs(x - 12) + abs(y - 12) <= 4:
				img.set_pixel(x, y, Color("#cffafe"))
			elif glyph == "gate" and (x <= 8 or x >= 15 or y <= 8):
				img.set_pixel(x, y, Color("#ffe4e6"))
			elif glyph == "orbit" and (abs(x - 12) + abs(y - 12) == 4):
				img.set_pixel(x, y, Color("#f3e8ff"))
			elif glyph == "civic" and (x == 9 or x == 14):
				img.set_pixel(x, y, Color("#dbeafe"))
	return ImageTexture.create_from_image(img)