extends Node

const DEMONSTRATION_MODE: bool = false

var eras: Dictionary = {}
var resources: Dictionary = {}
var buildings: Dictionary = {}
var roads_transit: Dictionary = {}
var units: Dictionary = {}
var tech_tree: Dictionary = {}
var data_manifest_hash: String = ""

func _ready() -> void:
	_load_all_data()
	_compute_manifest_hash()

func _load_all_data() -> void:
	for item in _read_json("res://data/eras.json").get("eras", []):
		eras[int(item["id"])] = item
	for item in _read_json("res://data/resources.json").get("resources", []):
		resources[String(item["id"])] = item
	for item in _read_json("res://data/buildings.json").get("buildings", []):
		buildings[String(item["id"])] = item
	for item in _read_json("res://data/roads_transit.json").get("roads", []):
		roads_transit[String(item["id"])] = item
	for item in _read_json("res://data/tech_tree.json").get("technologies", []):
		tech_tree[String(item["id"])] = item
	for item in _read_json("res://data/units.json").get("units", []):
		units[String(item["id"])] = item

func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed if parsed is Dictionary else {}

func _compute_manifest_hash() -> void:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(str(DEMONSTRATION_MODE).to_utf8_buffer())
	ctx.update(JSON.stringify(eras).to_utf8_buffer())
	ctx.update(JSON.stringify(resources).to_utf8_buffer())
	ctx.update(JSON.stringify(buildings).to_utf8_buffer())
	ctx.update(JSON.stringify(roads_transit).to_utf8_buffer())
	ctx.update(JSON.stringify(tech_tree).to_utf8_buffer())
	ctx.update(JSON.stringify(units).to_utf8_buffer())
	data_manifest_hash = ctx.finish().hex_encode()

func get_era(era_id: int) -> Dictionary:
	return eras.get(era_id, {})

func get_resource(res_id: String) -> Dictionary:
	return resources.get(res_id, {})

func get_building(b_id: String) -> Dictionary:
	return buildings.get(b_id, {})

func get_road(r_id: String) -> Dictionary:
	return roads_transit.get(r_id, {})

func get_tech(t_id: String) -> Dictionary:
	return tech_tree.get(t_id, {})

func get_unit(u_id: String) -> Dictionary:
	return units.get(u_id, {})