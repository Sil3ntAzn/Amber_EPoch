class_name PokemonSystemsManager
extends Node

## Complete Core Pokemon + Infinite Fusion 2 Progression Manager for Godot 4:
##  - 24 PC Boxes (720 capacity) + Quick-Fuse from Box + Fallen Memorial Box (Nuzlocke)
##  - All 25 Natures (+10% / -10%), IVs (0-31) + Perfect 31 IVs Toggle (zero grinding!)
##  - Nuzlocke Mode (1st encounter per zone + Shiny Clause + faint -> Fallen Box)
##  - New Game+ (Carry over Pokédex, Shinies, Splicers & Lv. 5 Hatchling pack into harder NG+ cycles!)
##  - IF2 Field Gear Tools (no HM slaves!), Catch Rate math & Multi-slot JSON Save/Load

const SAVE_PATH_FMT := "user://amber_epoch_slot_%d.json"

var core_cfg: Dictionary = {}
var party: Array[Dictionary] = []
var pc_boxes: Array = [] # 24 boxes of 30 slots
var fallen_box: Array[Dictionary] = [] # Nuzlocke memorial box
var bag: Dictionary = {
	"amber_relic": 10, "prime_amber": 3, "epoch_orb": 1,
	"amber_splicer": 5, "prime_splicer": 2, "helix_reverser": 3,
	"jungle_herb": 6, "full_restore": 2
}
var badges: Array[String] = []
var field_gear: Dictionary = {}
var pokedex_seen: Dictionary = {}
var pokedex_caught: Dictionary = {}
var pokedex_shiny: Dictionary = {}

# Player-requested Options & Modes!
var game_mode: String = "classic" # classic | modern | randomizer
var perfect_ivs_enabled: bool = false
var nuzlocke_enabled: bool = false
var nuzlocke_claimed_zones: Dictionary = {}
var new_game_plus_cycle: int = 0

func _ready() -> void:
	if FileAccess.file_exists("res://data/pokemon_core_systems.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/pokemon_core_systems.json"))
		if parsed is Dictionary:
			core_cfg = parsed.get("core_pokemon_and_if2_systems", {})
	pc_boxes.resize(24)
	for i in range(24):
		pc_boxes[i] = []

## Perfect IVs option: returns 31/31/31/31/31/31 immediately with zero grinding when enabled!
func roll_ivs() -> Dictionary:
	if perfect_ivs_enabled:
		return {"hp": 31, "atk": 31, "def": 31, "spa": 31, "spd": 31, "spe": 31}
	return {
		"hp": randi() % 32, "atk": randi() % 32, "def": randi() % 32,
		"spa": randi() % 32, "spd": randi() % 32, "spe": randi() % 32
	}

func apply_perfect_ivs_to_existing_party() -> void:
	perfect_ivs_enabled = true
	var max_iv := {"hp": 31, "atk": 31, "def": 31, "spa": 31, "spd": 31, "spe": 31}
	for m in party:
		m["ivs"] = max_iv.duplicate()

func roll_nature() -> String:
	var natures: Dictionary = core_cfg.get("natures", {})
	if natures.is_empty():
		return "Hardy"
	var keys := natures.keys()
	return str(keys[randi() % keys.size()])

func get_nature_multiplier(nature_name: String, stat_key: String) -> float:
	var n: Dictionary = core_cfg.get("natures", {}).get(nature_name, {})
	if str(n.get("up", "")) == stat_key:
		return 1.1
	if str(n.get("down", "")) == stat_key:
		return 0.9
	return 1.0

## Nuzlocke Rule: 1st encounter per zone (with Shiny Clause exception!)
func can_capture_in_zone(zone_id: String, is_shiny: bool = false) -> bool:
	if not nuzlocke_enabled:
		return true
	if is_shiny:
		return true # Shiny Clause always allows capturing a wild Shiny!
	return not nuzlocke_claimed_zones.get(zone_id, false)

func mark_zone_encounter_used(zone_id: String) -> void:
	if nuzlocke_enabled:
		nuzlocke_claimed_zones[zone_id] = true

## Nuzlocke Rule: Fainted creatures move to the Fallen Memorial Box and cannot be healed.
func on_creature_fainted(party_idx: int) -> void:
	if not nuzlocke_enabled:
		return
	if party_idx >= 0 and party_idx < party.size():
		var fallen := party[party_idx]
		fallen["fallen"] = true
		fallen_box.append(fallen)
		party.remove_at(party_idx)

## New Game+: Carry over Pokédex, Shinies, Field Gear & reset current pack to Lv. 5 Epoch Hatchlings!
func start_new_game_plus() -> Dictionary:
	new_game_plus_cycle += 1
	badges.clear()
	nuzlocke_claimed_zones.clear()
	fallen_box.clear()
	for m in party:
		m["level"] = 5
		m["xp"] = 0
		m["fallen"] = false
		if perfect_ivs_enabled:
			m["ivs"] = {"hp": 31, "atk": 31, "def": 31, "spa": 31, "spd": 31, "spe": 31}
	bag["prime_splicer"] = int(bag.get("prime_splicer", 0)) + 5
	bag["epoch_orb"] = int(bag.get("epoch_orb", 0)) + 3
	return {
		"ng_plus_cycle": new_game_plus_cycle,
		"enemy_level_bonus": 4 * new_game_plus_cycle,
		"enemy_stat_mult": 1.0 + 0.2 * float(new_game_plus_cycle)
	}

func add_caught_creature(mon: Dictionary, zone_id: String = "") -> String:
	if nuzlocke_enabled and not zone_id.is_empty():
		mark_zone_encounter_used(zone_id)
	var sid := str(mon.get("head_id", mon.get("id", "unknown")))
	pokedex_seen[sid] = true
	pokedex_caught[sid] = true
	if mon.get("shiny", false):
		pokedex_shiny[sid] = true
	if party.size() < 6:
		party.append(mon)
		return "party"
	for b_idx in range(pc_boxes.size()):
		if pc_boxes[b_idx].size() < 30:
			pc_boxes[b_idx].append(mon)
			return "box_%d" % (b_idx + 1)
	return "full"

func compute_catch_probability(max_hp: int, cur_hp: int, base_catch_rate: float, orb_mult: float, has_status: bool = false) -> float:
	var hp_factor := clampf((3.0 * float(max_hp) - 2.0 * float(cur_hp)) / maxf(1.0, 3.0 * float(max_hp)), 0.05, 1.0)
	var status_bonus := 1.45 if has_status else 1.0
	return clampf(hp_factor * base_catch_rate * orb_mult * status_bonus, 0.03, 0.98)

func grant_badge(badge_name: String) -> void:
	if not badges.has(badge_name):
		badges.append(badge_name)
	for tool in core_cfg.get("field_gear_replacing_hms", []):
		if str(tool.get("unlock_badge", "")) == badge_name:
			field_gear[str(tool["id"])] = true

func has_field_gear(gear_id: String) -> bool:
	return bool(field_gear.get(gear_id, false))

func save_game(slot: int = 1, player_pos: Vector3 = Vector3.ZERO, zone_id: String = "fernhollow_town") -> bool:
	var payload := {
		"version": 2,
		"zone_id": zone_id,
		"player_pos": [player_pos.x, player_pos.y, player_pos.z],
		"game_mode": game_mode,
		"perfect_ivs_enabled": perfect_ivs_enabled,
		"nuzlocke_enabled": nuzlocke_enabled,
		"nuzlocke_claimed_zones": nuzlocke_claimed_zones,
		"new_game_plus_cycle": new_game_plus_cycle,
		"badges": badges,
		"field_gear": field_gear,
		"bag": bag,
		"party": party,
		"pc_boxes": pc_boxes,
		"fallen_box": fallen_box,
		"pokedex_seen": pokedex_seen,
		"pokedex_caught": pokedex_caught,
		"pokedex_shiny": pokedex_shiny,
	}
	var f := FileAccess.open(SAVE_PATH_FMT % slot, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return true

func load_game(slot: int = 1) -> Dictionary:
	var p := SAVE_PATH_FMT % slot
	if not FileAccess.file_exists(p):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(p))
	if not (parsed is Dictionary):
		return {}
	party.clear()
	for m in parsed.get("party", []):
		if m is Dictionary:
			party.append(m)
	pc_boxes = parsed.get("pc_boxes", pc_boxes)
	fallen_box = []
	for fm in parsed.get("fallen_box", []):
		if fm is Dictionary:
			fallen_box.append(fm)
	bag = parsed.get("bag", bag)
	badges = []
	for b in parsed.get("badges", []):
		badges.append(str(b))
	field_gear = parsed.get("field_gear", {})
	pokedex_seen = parsed.get("pokedex_seen", {})
	pokedex_caught = parsed.get("pokedex_caught", {})
	pokedex_shiny = parsed.get("pokedex_shiny", {})
	game_mode = str(parsed.get("game_mode", "classic"))
	perfect_ivs_enabled = bool(parsed.get("perfect_ivs_enabled", false))
	nuzlocke_enabled = bool(parsed.get("nuzlocke_enabled", false))
	nuzlocke_claimed_zones = parsed.get("nuzlocke_claimed_zones", {})
	new_game_plus_cycle = int(parsed.get("new_game_plus_cycle", 0))
	return parsed
