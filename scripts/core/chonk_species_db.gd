class_name ChonkSpeciesDB
extends RefCounted

## Single Source of Truth for Chonk 2.0 (`chonk_2_0` — #480, Normal/Fairy, Cinnamon Roll Pokémon)
## loaded dynamically from res://data/pokemon_data.json ("480") and res://data/chonk_2_0.json.

const POKEMON_DATA_PATH: String = "res://data/pokemon_data.json"
const DATA_PATH: String = "res://data/chonk_2_0.json"
const SPECIES_ID: String = "chonk_2_0"
const DEX_ID: int = 480
const FRONT_SPRITE_PATH: String = "res://assets/pokemon/chonk/chonk_2_0_front.png"
const SHINY_SPRITE_PATH: String = "res://assets/pokemon/chonk/chonk_2_0_shiny.png"
const OVERWORLD_SPRITE_PATH: String = "res://assets/pokemon/chonk/chonk_2_0_overworld.png"
const STATIC_SHINY_CHANCE: float = 0.50

static var _loaded: bool = false
static var _entry: Dictionary = {}
static var _pokemon_data_entry: Dictionary = {}


static func roll_static_shiny() -> bool:
	## Static Chonk 2.0 encounters roll a dedicated 50% shiny chance.
	return randf() < STATIC_SHINY_CHANCE


static func reload() -> void:
	_loaded = false
	_ensure_loaded()


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_entry.clear()
	_pokemon_data_entry.clear()

	if FileAccess.file_exists(DATA_PATH):
		var raw := FileAccess.get_file_as_string(DATA_PATH)
		if not raw.strip_edges().is_empty():
			var parsed: Variant = JSON.parse_string(raw)
			if parsed is Dictionary:
				_entry = (parsed as Dictionary).duplicate(true)

	if FileAccess.file_exists(POKEMON_DATA_PATH):
		var p_raw := FileAccess.get_file_as_string(POKEMON_DATA_PATH)
		if not p_raw.strip_edges().is_empty():
			var p_parsed: Variant = JSON.parse_string(p_raw)
			if p_parsed is Dictionary:
				var root_d := p_parsed as Dictionary
				var row_v: Variant = root_d.get(str(DEX_ID), root_d.get(SPECIES_ID, {}))
				if row_v is Dictionary:
					_pokemon_data_entry = (row_v as Dictionary).duplicate(true)


static func is_chonk(species_id: String) -> bool:
	var k := species_id.strip_edges().to_lower()
	return k == SPECIES_ID or k == "chonk_2" or k == "chonk2"


static func get_raw_entry() -> Dictionary:
	_ensure_loaded()
	return _entry.duplicate(true)


static func get_pokemon_data_entry() -> Dictionary:
	_ensure_loaded()
	return _pokemon_data_entry.duplicate(true)


static func get_weight_kg() -> float:
	_ensure_loaded()
	return float(_entry.get("weight_kg", 999.9))


static func _normalize_ability_token(raw_ab: String) -> String:
	return raw_ab.strip_edges().to_lower().replace(" ", "_").replace("-", "_")


static func get_standard_abilities() -> Array[String]:
	_ensure_loaded()
	var out: Array[String] = []
	var pd_ab := str(_pokemon_data_entry.get("ability", "")).strip_edges()
	if not pd_ab.is_empty():
		for part in pd_ab.split("/"):
			var tok := _normalize_ability_token(part)
			if not tok.is_empty() and not out.has(tok):
				out.append(tok)
	if out.is_empty():
		var raw_arr: Variant = _entry.get("abilities", [])
		if raw_arr is Array:
			for a in (raw_arr as Array):
				var tok := _normalize_ability_token(str(a))
				if not tok.is_empty() and not out.has(tok):
					out.append(tok)
	if out.is_empty():
		var single := _normalize_ability_token(str(_entry.get("ability", "gluttony")))
		if not single.is_empty():
			out.append(single)
	if out.is_empty():
		out = ["gluttony", "thick_fat"]
	return out


static func get_hidden_ability() -> String:
	_ensure_loaded()
	var ha := _normalize_ability_token(str(_entry.get("hidden_ability", "unaware")))
	return ha if not ha.is_empty() else "unaware"


static func get_sprites() -> Dictionary:
	_ensure_loaded()
	var sp_map: Dictionary = _pokemon_data_entry.get("sprites", _entry.get("sprites", {})) as Dictionary
	return {
		"front_default": str(sp_map.get("front_default", FRONT_SPRITE_PATH)),
		"front_shiny": str(sp_map.get("front_shiny", SHINY_SPRITE_PATH)),
		"overworld": str(sp_map.get("overworld", OVERWORLD_SPRITE_PATH)),
	}


static func get_learnset() -> Array:
	_ensure_loaded()
	var ls: Array = []
	var core_moves: Array = _entry.get("moves", ["tectonic_belly_flop", "play_rough", "heavy_slam", "slack_off"]) as Array
	for m in core_moves:
		ls.append({ "level": 1, "move_id": str(m).strip_edges().to_lower() })
	return ls


static func build_species_base_entry() -> Dictionary:
	_ensure_loaded()
	var pd_stats: Dictionary = _pokemon_data_entry.get("base_stats", {}) as Dictionary
	var raw_stats: Dictionary = _entry.get("base_stats", {}) as Dictionary
	var bs := {
		"hp": int(pd_stats.get("hp", raw_stats.get("hp", 160))),
		"atk": int(pd_stats.get("atk", raw_stats.get("attack", raw_stats.get("atk", 110)))),
		"def": int(pd_stats.get("def", raw_stats.get("defense", raw_stats.get("def", 95)))),
		"sp_atk": int(pd_stats.get("sp_atk", raw_stats.get("special_attack", raw_stats.get("sp_atk", 45)))),
		"sp_def": int(pd_stats.get("sp_def", raw_stats.get("special_defense", raw_stats.get("sp_def", 105)))),
		"spd": int(pd_stats.get("spd", raw_stats.get("speed", raw_stats.get("spd", 35)))),
	}

	var raw_types: Array = _pokemon_data_entry.get("type", _entry.get("types", ["Normal", "Fairy"])) as Array
	var types_disp: Array[String] = []
	for t in raw_types:
		var clean_t := str(t).strip_edges().to_lower().capitalize()
		if not clean_t.is_empty():
			types_disp.append(clean_t)
	if types_disp.is_empty():
		types_disp = ["Normal", "Fairy"]

	var std_abs := get_standard_abilities()
	var ha := get_hidden_ability()
	var default_desc := "A colossal, ancient creature that loves napping in cool breezes. It guards its prized strawberry fiercely and only wakes for the sweet melody of the Amber Flute."
	var blurb := str(_pokemon_data_entry.get("description", _entry.get("paleodex_entry", default_desc)))
	var species_title := str(_pokemon_data_entry.get("species", _entry.get("species", "Cinnamon Roll Pokémon")))
	var sig_item := str(_pokemon_data_entry.get("signature_item", _entry.get("signature_item", "Sweet Strawberry")))
	var held_item_label := str(_pokemon_data_entry.get("held_item", "Berry / Sweet Strawberry"))
	var sprites := get_sprites()
	var sig_dict: Dictionary = _entry.get("signature_move", {}) as Dictionary
	var sig_id := str(sig_dict.get("id", "tectonic_belly_flop")).strip_edges().to_lower()
	var disp_name := str(_pokemon_data_entry.get("name", _entry.get("display_name", "Chonk 2.0")))

	return {
		"species_id": SPECIES_ID,
		"dex_id": DEX_ID,
		"display_name": disp_name,
		"species": species_title,
		"species_title": species_title,
		"types": types_disp,
		"base_stats": bs,
		"weight_kg": get_weight_kg(),
		"abilities": std_abs,
		"ability": std_abs[0],
		"ability_id": std_abs[0],
		"hidden_ability": ha,
		"signature_item": sig_item,
		"held_item": "sweet_strawberry",
		"held_item_label": held_item_label,
		"signature_move": sig_id,
		"moves": (_entry.get("moves", ["tectonic_belly_flop", "play_rough", "heavy_slam", "slack_off"]) as Array).duplicate(),
		"learnset": get_learnset(),
		"is_legendary": false,
		"is_mythical": false,
		"is_gag_prototype": true,
		"era_tag": "Ancient",
		"habitat": "Route 1 Bridge & Kindle Isles",
		"sprite_path": str(sprites.get("front_default", FRONT_SPRITE_PATH)),
		"shiny_sprite_path": str(sprites.get("front_shiny", SHINY_SPRITE_PATH)),
		"overworld_sprite_path": str(sprites.get("overworld", OVERWORLD_SPRITE_PATH)),
		"sprites": sprites,
		"blurb": blurb,
		"lore": blurb,
		"catch_rate": 45,
		"base_exp": 215,
	}
