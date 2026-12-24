class_name ProvinceData
extends RefCounted

var province_id: String = ""
var display_name: String = ""
var owner_nation_id: String = ""
var terrain_type: String = "plains"
var infrastructure_integrity: float = 1.0
var neighbor_province_ids: Array[String] = []
var city_ids: Array[String] = []
var stationed_division_ids: Array[String] = []
