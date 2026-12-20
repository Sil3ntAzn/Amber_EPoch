class_name ChonkSpeciesDB
extends RefCounted

## Single Source of Truth for Chonk 2.0 (`chonk_2_0` — Normal/Rock, 999.9 kg, Maximum Orb)
## loaded dynamically from res://data/chonk_2_0.json.

const DATA_PATH: String = "res://data/chonk_2_0.json"
const SPECIES_ID: String = "chonk_2_0"

static var _loaded: bool = false
static var _entry: Dictionary = {}


static func reload() -> void:
	_loaded = false
	_ensure_loaded()


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_entry.clear()
	if not FileAccess.file_exists(DATA_PATH):
		return
	var raw := FileAccess.get_file_as_string(DATA_PATH)
	if raw.strip_edges().is_empty():
		return
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		_entry = (parsed as Dictionary).duplicate(true)


static func is_chonk(species_id: String) -> bool:
	var k := species_id.strip_edges().to_lower()
	return k == SPECIES_ID or k == "chonk_2" or k == "chonk2"


static func get_raw_entry() -> Dictionary:
	_ensure_loaded()
	return _entry.duplicate(true)


static func get_weight_kg() -> float:
	_ensure_loaded()
	return float(_entry.get("weight_kg", 999.9))


static func get_standard_abilities() -> Array[String]:
	_ensure_loaded()
	var ab := str(_entry.get("ability", "thick_fat")).strip_edges().to_lower()
	return [ab if not ab.is_empty() else "thick_fat"]


static func get_hidden_ability() -> String:
	_ensure_loaded()
	var ha := str(_entry.get("hidden_ability", "unaware")).strip_edges().to_lower()
	return ha if not ha.is_empty() else "unaware"


static func get_learnset() -> Array:
	_ensure_loaded()
	var ls: Array = []
	var core_moves: Array = _entry.get("moves", ["tectonic_belly_flop", "heavy_slam", "slack_off", "earthquake"]) as Array
	for m in core_moves:
		ls.append({ "level": 1, "move_id": str(m).strip_edges().to_lower() })
	return ls


static func build_species_base_entry() -> Dictionary:
	_ensure_loaded()
	var raw_stats: Dictionary = _entry.get("base_stats", {}) as Dictionary
	var bs := {
		"hp": int(raw_stats.get("hp", 165)),
		"atk": int(raw_stats.get("attack", raw_stats.get("atk", 110))),
		"def": int(raw_stats.get("defense", raw_stats.get("def", 130))),
		"sp_atk": int(raw_stats.get("special_attack", raw_stats.get("sp_atk", 30))),
		"sp_def": int(raw_stats.get("special_defense", raw_stats.get("sp_def", 70))),
		"spd": int(raw_stats.get("speed", raw_stats.get("spd", 10))),
	}
	var types_disp: Array[String] = []
	for t in (_entry.get("types", ["normal", "rock"]) as Array):
		types_disp.append(str(t).strip_edges().to_lower().capitalize())
	if types_disp.is_empty():
		types_disp = ["Normal", "Rock"]

	var std_abs := get_standard_abilities()
	var ha := get_hidden_ability()
	var blurb := str(_entry.get("paleodex_entry", "Achieved maximum orb."))
	var sig_dict: Dictionary = _entry.get("signature_move", {}) as Dictionary
	var sig_id := str(sig_dict.get("id", "tectonic_belly_flop")).strip_edges().to_lower()

	return {
		"species_id": SPECIES_ID,
		"dex_id": 210,
		"display_name": str(_entry.get("display_name", "Chonk 2.0")),
		"types": types_disp,
		"base_stats": bs,
		"weight_kg": get_weight_kg(),
		"abilities": std_abs,
		"ability": std_abs[0],
		"ability_id": std_abs[0],
		"hidden_ability": ha,
		"signature_move": sig_id,
		"moves": (_entry.get("moves", ["tectonic_belly_flop", "heavy_slam", "slack_off", "earthquake"]) as Array).duplicate(),
		"learnset": get_learnset(),
		"is_legendary": false,
		"is_mythical": false,
		"is_gag_prototype": true,
		"era_tag": "Lab Prototype",
		"habitat": "Valencius Lab & Kindle Isles",
		"sprite_path": "res://assets/sprites/cutouts/chonk_2_0.png",
		"blurb": blurb,
		"lore": blurb,
		"catch_rate": 45,
		"base_exp": 215,
	}
