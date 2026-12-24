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
    var era_raw := _read_json("res://data/eras.json")
    for item in era_raw.get("eras", []):
        eras[int(item["id"])] = item

    var res_raw := _read_json("res://data/resources.json")
    for item in res_raw.get("resources", []):
        resources[String(item["id"])] = item

func _read_json(path: String) -> Dictionary:
    if not FileAccess.file_exists(path):
        return {}
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        return {}
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    if parsed is Dictionary:
        return parsed
    return {}

func _compute_manifest_hash() -> void:
    var ctx := HashingContext.new()
    ctx.start(HashingContext.HASH_SHA256)
    ctx.update(str(DEMONSTRATION_MODE).to_utf8_buffer())
    ctx.update(JSON.stringify(eras).to_utf8_buffer())
    ctx.update(JSON.stringify(resources).to_utf8_buffer())
    data_manifest_hash = ctx.finish().hex_encode()

func get_era(era_id: int) -> Dictionary:
    return eras.get(era_id, {})

func get_resource(res_id: String) -> Dictionary:
    return resources.get(res_id, {})
