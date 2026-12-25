class_name ElementalRegiDB
extends RefCounted

## Single Source of Truth for Amber Epoch's 12 Elemental Regi Titans covering every
## canonical Pokemon type that lacked a Regi:
##   Fire (Regipyre), Water (Regitide), Grass (Regiflora), Fighting (Regibrawl),
##   Poison (Regivenom), Ground (Regiterra), Flying (Regigale), Psychic (Regipsyche),
##   Bug (Regichitin), Ghost (Regiwraith), Dark (Regiumbra), Fairy (Regifae).
## Loaded dynamically from res://data/elemental_regis.json.

const DATA_PATH: String = "res://data/elemental_regis.json"

const SPECIES_ORDER: PackedStringArray = [
	"regipyre",
	"regitide",
	"regiflora",
	"regibrawl",
	"regivenom",
	"regiterra",
	"regigale",
	"regipsyche",
	"regichitin",
	"regiwraith",
	"regiumbra",
	"regifae",
]

static var _loaded: bool = false
static var _entries: Dictionary = {}


static func reload() -> void:
	_loaded = false
	_ensure_loaded()


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_entries.clear()
	if not FileAccess.file_exists(DATA_PATH):
		return
	var raw := FileAccess.get_file_as_string(DATA_PATH)
	if raw.strip_edges().is_empty():
		return
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var regis_v: Variant = (parsed as Dictionary).get("regis", {})
	if not (regis_v is Dictionary):
		return
	var regis_d := regis_v as Dictionary
	for k in regis_d.keys():
		var row_v: Variant = regis_d[k]
		if row_v is Dictionary:
			_entries[str(k).strip_edges().to_lower()] = (row_v as Dictionary).duplicate(true)


static func is_elemental_regi(species_id: String) -> bool:
	var key := species_id.strip_edges().to_lower()
	return SPECIES_ORDER.has(key)


static func get_all_species_ids() -> Array[String]:
	var out: Array[String] = []
	for s in SPECIES_ORDER:
		out.append(s)
	return out


static func get_raw_entry(species_id: String) -> Dictionary:
	_ensure_loaded()
	var key := species_id.strip_edges().to_lower()
	if not _entries.has(key):
		return {}
	return (_entries[key] as Dictionary).duplicate(true)


static func get_standard_abilities(species_id: String) -> Array[String]:
	var raw := get_raw_entry(species_id)
	var out: Array[String] = []
	var arr_v: Variant = raw.get("abilities", [])
	if arr_v is Array:
		for a in (arr_v as Array):
			var tok := str(a).strip_edges().to_lower()
			if not tok.is_empty() and not out.has(tok):
				out.append(tok)
	if out.is_empty():
		out.append("clear_body")
	return out


static func get_hidden_ability(species_id: String) -> String:
	var raw := get_raw_entry(species_id)
	var ha := str(raw.get("hidden_ability", "")).strip_edges().to_lower()
	return ha if not ha.is_empty() else "clear_body"


static func get_signature_move(species_id: String) -> String:
	var raw := get_raw_entry(species_id)
	return str(raw.get("signature_move", "")).strip_edges().to_lower()


static func get_sprites(species_id: String) -> Dictionary:
	var key := species_id.strip_edges().to_lower()
	return {
		"front_default": "res://assets/sprites/cutouts/%s.png" % key,
		"front_shiny": "res://assets/sprites/shiny/%s.png" % key,
	}


static func get_learnset(species_id: String) -> Array:
	var raw := get_raw_entry(species_id)
	var ls_v: Variant = raw.get("learnset", [])
	if ls_v is Array:
		return (ls_v as Array).duplicate(true)
	return [
		{ "level": 1, "move_id": "ancient_power" },
		{ "level": 30, "move_id": "iron_defense" },
		{ "level": 60, "move_id": "superpower" },
		{ "level": 75, "move_id": "hyper_beam" },
	]


static func build_species_base_entry(species_id: String) -> Dictionary:
	var key := species_id.strip_edges().to_lower()
	var raw := get_raw_entry(key)
	if raw.is_empty():
		return {}
	var st_raw: Dictionary = raw.get("base_stats", {}) as Dictionary
	var hp: int = int(st_raw.get("hp", 80))
	var atk: int = int(st_raw.get("atk", 100))
	var def_s: int = int(st_raw.get("def", 100))
	var spa: int = int(st_raw.get("sp_atk", 100))
	var spd_d: int = int(st_raw.get("sp_def", 100))
	var spe: int = int(st_raw.get("spd", 100))
	var types_arr: Array = (raw.get("types", ["Rock"]) as Array).duplicate()
	var spr := get_sprites(key)
	return {
		"species_id": key,
		"dex_id": int(raw.get("dex_id", 10901)),
		"display_name": str(raw.get("display_name", key.capitalize())),
		"species": str(raw.get("species", "Ancient Titan Pokémon")),
		"types": types_arr,
		"is_legendary": true,
		"is_elemental_regi": true,
		"era_tag": str(raw.get("era_tag", "Ancient Titan")),
		"habitat": str(raw.get("habitat", "Braille Monolith Vault")),
		"blurb": str(raw.get("lore", "")),
		"lore": str(raw.get("lore", "")),
		"signature_move": get_signature_move(key),
		"abilities": get_standard_abilities(key),
		"hidden_ability": get_hidden_ability(key),
		"sprite_path": str(spr["front_default"]),
		"sprites": spr,
		"cry_path": "res://assets/audio/cries/%s.wav" % key,
		"catch_rate": 3,
		"base_exp": 290,
		"base_stats": {
			"hp": hp,
			"atk": atk,
			"def": def_s,
			"sp_atk": spa,
			"sp_def": spd_d,
			"spd": spe,
		},
		"hp": hp,
		"atk": atk,
		"def": def_s,
		"sp_atk": spa,
		"sp_def": spd_d,
		"spd": spe,
	}
