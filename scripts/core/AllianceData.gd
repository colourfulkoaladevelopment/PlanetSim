class_name AllianceData
extends RefCounted

var alliance_id: String = ""
var display_name: String = ""
var leader_nation_id: String = ""
var member_nation_ids: Array[String] = []
var boarding_window_remaining: int = 0
var committed_ally_ids: Array[String] = []
var colonist_contributions: Dictionary = {}
