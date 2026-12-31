class_name FishingSystem
extends RefCounted

## Unified 3-Tier Amber Rod Fishing & Aquatic Encounter API (res://systems/fishing_system.gd).
## Wraps FishingManager with canonical Kindle Isles 3-tier Amber Rod progression:
##  - KEY_OLD_AMBER_ROD   (Early-game dock NPC — common aquatic prehistoric spawns)
##  - KEY_GOOD_AMBER_ROD  (Mid-game Bogstilt — mid-tier aquatic & fossil swimmers)
##  - KEY_SUPER_AMBER_ROD (Late-game Pteros Peak — rare aquatic apexes + boosted Shiny & Crystal Anomaly odds)

const KEY_OLD_AMBER_ROD: String = "old_amber_rod"
const KEY_GOOD_AMBER_ROD: String = "good_amber_rod"
const KEY_SUPER_AMBER_ROD: String = "super_amber_rod"

const ROD_TIER_SPECS: Dictionary = {
	"old_paleo_rod": {
		"key_id": KEY_OLD_AMBER_ROD,
		"canonical_id": "old_paleo_rod",
		"display_name": "Old Amber Rod",
		"tier": 1,
		"source_location": "Basalt Haven Pier (Early Dock NPC)",
		"shiny_mult": 1.0,
		"anomaly_chance": 0.0,
		"bite_wait_min": 1.0,
		"bite_wait_max": 2.5,
		"reel_window_sec": 0.60,
	},
	"good_paleo_rod": {
		"key_id": KEY_GOOD_AMBER_ROD,
		"canonical_id": "good_paleo_rod",
		"display_name": "Good Amber Rod",
		"tier": 2,
		"source_location": "Bogstilt Stilted Docks (Mid-Game)",
		"shiny_mult": 2.0,
		"anomaly_chance": 0.03,
		"bite_wait_min": 1.0,
		"bite_wait_max": 2.5,
		"reel_window_sec": 0.60,
	},
	"super_paleo_rod": {
		"key_id": KEY_SUPER_AMBER_ROD,
		"canonical_id": "super_paleo_rod",
		"display_name": "Super Amber Rod",
		"tier": 3,
		"source_location": "Pteros Peak Breakwater (Late-Game)",
		"shiny_mult": 3.5,
		"anomaly_chance": 0.12,
		"bite_wait_min": 1.0,
		"bite_wait_max": 2.5,
		"reel_window_sec": 0.60,
	},
}


static func normalize_rod_id(raw_id: String) -> String:
	var k := raw_id.strip_edges().to_lower()
	match k:
		"old_amber_rod", "key_old_amber_rod", "old_rod", "old_paleo_rod":
			return "old_paleo_rod"
		"good_amber_rod", "key_good_amber_rod", "good_rod", "good_paleo_rod":
			return "good_paleo_rod"
		"super_amber_rod", "key_super_amber_rod", "super_rod", "super_paleo_rod":
			return "super_paleo_rod"
		_:
			return k


static func get_rod_spec(rod_id: String) -> Dictionary:
	var norm := normalize_rod_id(rod_id)
	return (ROD_TIER_SPECS.get(norm, {}) as Dictionary).duplicate(true)


static func grant_rod(rod_id: String, auto_save: bool = false) -> bool:
	if GameState == null:
		return false
	return GameState.grant_fishing_rod(normalize_rod_id(rod_id), auto_save)


static func has_rod(rod_id: String = "") -> bool:
	if GameState == null:
		return false
	return GameState.has_fishing_rod(normalize_rod_id(rod_id) if not rod_id.is_empty() else "")


static func get_best_rod_tier() -> int:
	if GameState == null:
		return 0
	var best := GameState.get_best_fishing_rod_id()
	if best.is_empty():
		return 0
	return int((ROD_TIER_SPECS.get(best, {}) as Dictionary).get("tier", 0))


static func roll_aquatic_encounter(
	zone_id: String,
	rod_id: String,
	force_anomaly_roll: float = -1.0,
	time_hours_override: float = -1.0
) -> Dictionary:
	var norm := normalize_rod_id(rod_id)
	if norm.is_empty():
		norm = "old_paleo_rod"
	var res := FishingManager.roll_aquatic_encounter(zone_id, norm, false, time_hours_override)
	var enc: Dictionary = res.get("encounter", {}) as Dictionary
	var spec := get_rod_spec(norm)
	var anom_chance := float(spec.get("anomaly_chance", 0.0))
	if GameState != null and GameState.is_amber_lure_active():
		anom_chance *= 2.0
	var roll_v := force_anomaly_roll if force_anomaly_roll >= 0.0 else randf()
	if anom_chance > 0.0 and roll_v < anom_chance and not enc.is_empty():
		# Super / Good Amber Rod rare aquatic Crystal Anomaly surge!
		AnomalyVariantDB.apply_variant_to_creature_dict(enc, AnomalyVariantDB.VARIANT_CRYSTAL, true)
		if GameState != null:
			GameState._recalculate_member_stats(enc)
			enc["hp"] = int(enc.get("max_hp", enc.get("hp", 20)))
		res["is_anomaly"] = true
	res["rod_tier"] = int(spec.get("tier", 1))
	res["rod_key_id"] = str(spec.get("key_id", KEY_OLD_AMBER_ROD))
	return res


static func cast_from_player(player: OverworldPlayer, zone: Node2D, rod_id: String = "") -> Dictionary:
	if zone != null and zone.has_method("try_start_fishing_from_player"):
		return zone.call("try_start_fishing_from_player", player, normalize_rod_id(rod_id)) as Dictionary
	return { "ok": false, "reason": "no_zone_fishing" }
