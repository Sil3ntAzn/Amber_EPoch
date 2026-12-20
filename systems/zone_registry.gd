class_name ZoneRegistry
extends RefCounted

## Scalable World Expansion Registry (res://systems/zone_registry.gd).
## Single data-driven catalog unifying:
##  - All live World Map zones (GameState.WORLD_MAP_NODES) + runtime-registered expansion zones (Routes 2+)
##  - Three Eras biome hubs (Triassic / Jurassic / Cretaceous) + Endgame Citadel + Post-Game Fusion Region
##  - Apex Trials 1-8, Amber Syndicate climax sites, the 3 Legendary Fossils, and the Post-Game Battle Tower
## Dropping a new .tscn zone + calling register_zone() immediately exposes it to TownMapUI,
## AudioManager scenario routing, HabitatEncounterTables, and WeatherManager with zero engine rewrites.

const THREE_ERAS: Array[String] = ["Triassic", "Jurassic", "Cretaceous"]

const LEGENDARY_FOSSIL_SITES: Array[Dictionary] = [
	{
		"species_id": "ignition_fossil",
		"display_name": "Ignition Fossil",
		"era": "Triassic",
		"zone_id": "caldera_flats",
		"sanctuary_scene": "res://overworld/sanctuaries/sanctuary_caldera_arch.tscn",
		"required_trials": 3,
	},
	{
		"species_id": "conduit_fossil",
		"display_name": "Conduit Fossil",
		"era": "Jurassic",
		"zone_id": "stormcrest_highlands",
		"sanctuary_scene": "res://overworld/sanctuaries/sanctuary_distortion_spire.tscn",
		"required_trials": 5,
	},
	{
		"species_id": "extinction_fossil",
		"display_name": "Extinction Fossil",
		"era": "Cretaceous",
		"zone_id": "drakeperch_summit",
		"sanctuary_scene": "res://overworld/sanctuaries/sanctuary_umbra_crypt.tscn",
		"required_trials": 7,
	},
]

const ENDGAME_FACILITIES: Dictionary = {
	"battle_tower": {
		"facility_id": "battle_tower",
		"display_name": "Amber Battle Tower",
		"era": "Post-Game",
		"zone_id": "epoch_citadel_approach",
		"required_flag": "epoch_citadel_unlocked",
	},
	"syndicate_climax": {
		"facility_id": "syndicate_climax",
		"display_name": "Epoch Citadel — Syndicate Climax",
		"era": "Endgame",
		"zone_id": "epoch_citadel_approach",
		"scene_path": "res://overworld/epoch_citadel_hub.tscn",
		"required_trials": 8,
	},
}

static var _custom_zones: Array[Dictionary] = []
static var _custom_trials: Array[Dictionary] = []


static func clear_custom_registrations() -> void:
	_custom_zones.clear()
	_custom_trials.clear()


static func register_zone(zone_def: Dictionary) -> Dictionary:
	var zid := str(zone_def.get("zone_id", "")).strip_edges().to_lower()
	if zid.is_empty():
		return { "ok": false, "reason": "missing_zone_id" }
	var normalized: Dictionary = {
		"zone_id": zid,
		"region_id": str(zone_def.get("region_id", "mesozoic_basin")).strip_edges().to_lower(),
		"display_name": str(zone_def.get("display_name", zid.replace("_", " ").capitalize())),
		"era": str(zone_def.get("era", "Triassic")),
		"map_pos": zone_def.get("map_pos", Vector2(0.5, 0.5)),
		"scene_path": str(zone_def.get("scene_path", "")),
		"fast_travel_spawn_id": str(zone_def.get("fast_travel_spawn_id", zid.capitalize() + "Spawn")),
		"can_fast_travel": bool(zone_def.get("can_fast_travel", true)),
		"linked_trial_id": str(zone_def.get("linked_trial_id", "")),
		"connected_ids": zone_def.get("connected_ids", []),
		"skybridge_ids": zone_def.get("skybridge_ids", []),
		"facilities": zone_def.get("facilities", []),
		"legendary_id": str(zone_def.get("legendary_id", "")),
		"legendary_required_flag": str(zone_def.get("legendary_required_flag", "")),
		"bgm_scenario": str(zone_def.get("bgm_scenario", "ROUTE_EARLY")),
		"habitat_id": str(zone_def.get("habitat_id", zid)),
	}
	for i in range(_custom_zones.size()):
		if str(_custom_zones[i]["zone_id"]) == zid:
			_custom_zones[i] = normalized
			return { "ok": true, "replaced": true, "zone": normalized }
	_custom_zones.append(normalized)
	return { "ok": true, "replaced": false, "zone": normalized }


static func register_trial(trial_def: Dictionary) -> Dictionary:
	var tid := str(trial_def.get("trial_id", "")).strip_edges().to_lower()
	if tid.is_empty():
		return { "ok": false, "reason": "missing_trial_id" }
	for i in range(_custom_trials.size()):
		if str(_custom_trials[i]["trial_id"]) == tid:
			_custom_trials[i] = trial_def.duplicate(true)
			return { "ok": true, "replaced": true }
	_custom_trials.append(trial_def.duplicate(true))
	return { "ok": true, "replaced": false }


static func get_all_zones() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	for base_node in GameState.WORLD_MAP_NODES:
		var zid := str(base_node.get("zone_id", "")).to_lower()
		seen[zid] = true
		out.append(base_node)
	for cz in _custom_zones:
		var zid := str(cz.get("zone_id", "")).to_lower()
		if not seen.has(zid):
			seen[zid] = true
			out.append(cz)
	return out


static func get_zones_for_region(region_id: String) -> Array[Dictionary]:
	var clean_reg := region_id.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for z in get_all_zones():
		if str(z.get("region_id", "mesozoic_basin")).to_lower() == clean_reg:
			out.append(z)
	return out


static func get_zone(zone_id: String) -> Dictionary:
	var key := zone_id.strip_edges().to_lower()
	for z in get_all_zones():
		if str(z.get("zone_id", "")).to_lower() == key:
			return z
	if GameState != null:
		var canon := GameState._canonical_map_zone_id(key)
		for z in get_all_zones():
			if str(z.get("zone_id", "")).to_lower() == canon:
				return z
	return {}


static func get_era_hubs(era_name: String) -> Array[Dictionary]:
	var clean_era := era_name.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for z in get_all_zones():
		if str(z.get("era", "")).strip_edges().to_lower() == clean_era:
			out.append(z)
	return out


static func get_all_trials() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t in GameState.APEX_TRIALS:
		out.append(t)
	for ct in _custom_trials:
		out.append(ct)
	return out


static func get_expansion_manifest() -> Dictionary:
	return {
		"total_zones": get_all_zones().size(),
		"triassic_zones": get_era_hubs("Triassic").size(),
		"jurassic_zones": get_era_hubs("Jurassic").size(),
		"cretaceous_zones": get_era_hubs("Cretaceous").size(),
		"total_trials": get_all_trials().size(),
		"legendary_fossils": LEGENDARY_FOSSIL_SITES.size(),
		"endgame_facilities": ENDGAME_FACILITIES.keys(),
		"custom_registered_zones": _custom_zones.size(),
	}


static func validate_registered_zones() -> Dictionary:
	var total := 0
	var missing_scenes: Array[String] = []
	for z in get_all_zones():
		total += 1
		var sp := str(z.get("scene_path", ""))
		if sp.is_empty() or not ResourceLoader.exists(sp):
			missing_scenes.append("%s (%s)" % [str(z.get("zone_id", "?")), sp])
	return {
		"ok": missing_scenes.is_empty() and total >= 16,
		"total_zones": total,
		"missing_scenes": missing_scenes,
	}
