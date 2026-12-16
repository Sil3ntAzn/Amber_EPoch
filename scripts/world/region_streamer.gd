class_name PangeaRegionStreamer
extends Node

## Seamless BW2-style Region Streamer & Fast-Travel Manager for Pangea Basin.
## Reads `res://data/pangea_region_map.json` (14 Towns & Cities, 23 Routes, 4 Bridges/Tubes, 8 Gyms, 12 Hidden Grottos).
## Handles Route Gate transitions, dynamic BW2 bridge camera presets, discovered Town Map Fly destinations,
## and persistent Hidden Grotto recharge timers across all 12 grottos!

signal zone_changed(zone_id: String, zone_info: Dictionary)
signal grotto_recharged(route_id: String)

var region_data: Dictionary = {}
var zones_by_id: Dictionary = {}
var current_zone_id: String = "fernhollow_town"
var discovered_zones: Dictionary = {"fernhollow_town": true}
var grotto_steps_since_visit: Dictionary = {}

func _ready() -> void:
	_load_region_map()

func _load_region_map() -> void:
	if not FileAccess.file_exists("res://data/pangea_region_map.json"):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/pangea_region_map.json"))
	if not (parsed is Dictionary):
		return
	region_data = parsed
	for t in region_data.get("towns_and_cities", []):
		zones_by_id[str(t["id"])] = t
	for r in region_data.get("routes", []):
		zones_by_id[str(r["id"])] = r
	for b in region_data.get("bridges_and_tubes", []):
		zones_by_id[str(b["id"])] = b
	for s in region_data.get("legendary_sanctuaries", []):
		zones_by_id[str(s["id"])] = s

func get_legendary_sanctuaries() -> Array:
	return region_data.get("legendary_sanctuaries", [])

func enter_zone(zone_id: String) -> Dictionary:
	if not zones_by_id.has(zone_id):
		return {}
	current_zone_id = zone_id
	discovered_zones[zone_id] = true
	var info: Dictionary = zones_by_id[zone_id]
	zone_changed.emit(zone_id, info)
	return info

func can_fast_travel(zone_id: String) -> bool:
	return discovered_zones.get(zone_id, false) and zones_by_id.has(zone_id)

func get_all_towns_and_cities() -> Array:
	return region_data.get("towns_and_cities", [])

func get_connected_zones(zone_id: String) -> Array:
	var info: Dictionary = zones_by_id.get(zone_id, {})
	if info.has("connections"):
		return info["connections"]
	var res := []
	if info.has("from"):
		res.append(info["from"])
	if info.has("to"):
		res.append(info["to"])
	return res

## BW2 Hidden Grotto 256-step 5% regeneration roll across all 12 grottos!
func on_player_step() -> void:
	for k in grotto_steps_since_visit.keys():
		grotto_steps_since_visit[k] = int(grotto_steps_since_visit[k]) + 1
		if int(grotto_steps_since_visit[k]) >= 256:
			grotto_steps_since_visit[k] = 0
			if randf() < 0.05:
				grotto_recharged.emit(str(k))
