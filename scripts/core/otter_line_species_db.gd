class_name OtterLineSpeciesDB
extends RefCounted

## Single Source of Truth for the Prehistoric Amber Otter Line:
##   #052 Ottebble  (Water — Amber Pebble Pokémon)       -> Lv. 22 -> Lutrickle
##   #053 Lutrickle (Water/Fairy — Driftwood Friend)     -> Lv. 42 -> Enhydrug
##   #054 Enhydrug  (Water/Fairy — Gentle Giant Pokémon) -> Signature Move: Heart-Wave Splash
## Loaded dynamically from res://data/pokemon_data.json ("052", "053", "054").

const POKEMON_DATA_PATH: String = "res://data/pokemon_data.json"
const SPRITE_DIR: String = "res://assets/pokemon/otter_line/"

const SPECIES_ORDER: PackedStringArray = [
	"ottebble",
	"lutrickle",
	"enhydrug",
]

const DEX_KEY_MAP: Dictionary = {
	"ottebble": "052",
	"lutrickle": "053",
	"enhydrug": "054",
}

const DEX_NUM_TO_ID: Dictionary = {
	"052": "ottebble",
	"52": "ottebble",
	"053": "lutrickle",
	"53": "lutrickle",
	"054": "enhydrug",
	"54": "enhydrug",
}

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
	if not FileAccess.file_exists(POKEMON_DATA_PATH):
		return
	var raw := FileAccess.get_file_as_string(POKEMON_DATA_PATH)
	if raw.strip_edges().is_empty():
		return
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var root_d := parsed as Dictionary
	for sp_id in SPECIES_ORDER:
		var dex_key := str(DEX_KEY_MAP[sp_id])
		var row_v: Variant = root_d.get(dex_key, root_d.get(sp_id, {}))
		if row_v is Dictionary:
			_entries[sp_id] = (row_v as Dictionary).duplicate(true)


static func is_otter_line(species_id: String) -> bool:
	var k := species_id.strip_edges().to_lower()
	return SPECIES_ORDER.has(k) or DEX_NUM_TO_ID.has(k)


static func resolve_species_id(species_or_dex: String) -> String:
	var k := species_or_dex.strip_edges().to_lower()
	if SPECIES_ORDER.has(k):
		return k
	if DEX_NUM_TO_ID.has(k):
		return str(DEX_NUM_TO_ID[k])
	return ""


static func get_all_species_ids() -> Array[String]:
	var out: Array[String] = []
	for s in SPECIES_ORDER:
		out.append(s)
	return out


static func get_raw_entry(species_id: String) -> Dictionary:
	_ensure_loaded()
	var key := resolve_species_id(species_id)
	if key.is_empty() or not _entries.has(key):
		return {}
	return (_entries[key] as Dictionary).duplicate(true)


static func _normalize_token(raw_s: String) -> String:
	return raw_s.strip_edges().to_lower().replace(" ", "_").replace("-", "_")


static func get_standard_abilities(species_id: String) -> Array[String]:
	var raw := get_raw_entry(species_id)
	var out: Array[String] = []
	var arr_v: Variant = raw.get("abilities", [])
	if arr_v is Array:
		for a in (arr_v as Array):
			var tok := _normalize_token(str(a))
			if not tok.is_empty() and not out.has(tok):
				out.append(tok)
	if out.is_empty():
		var ab_str := str(raw.get("ability", "")).strip_edges()
		if not ab_str.is_empty():
			for part in ab_str.split("/"):
				var tok := _normalize_token(part)
				if not tok.is_empty() and not out.has(tok):
					out.append(tok)
	if out.is_empty():
		match resolve_species_id(species_id):
			"lutrickle": out = ["cute_charm", "natural_cure"]
			"enhydrug": out = ["fluffy", "friend_guard"]
			_: out = ["cute_charm", "pickup"]
	return out


static func get_hidden_ability(species_id: String) -> String:
	var raw := get_raw_entry(species_id)
	var ha := _normalize_token(str(raw.get("hidden_ability", "")))
	if not ha.is_empty():
		return ha
	return "thick_fat" if resolve_species_id(species_id) == "enhydrug" else "water_veil"


static func get_signature_move(species_id: String) -> String:
	var key := resolve_species_id(species_id)
	if key == "enhydrug":
		return "heart_wave_splash"
	var raw := get_raw_entry(key)
	var sig_id := _normalize_token(str(raw.get("signature_move_id", raw.get("signature_move", ""))))
	return sig_id


static func get_sprites(species_id: String) -> Dictionary:
	var key := resolve_species_id(species_id)
	var raw := get_raw_entry(key)
	var sp_map: Dictionary = raw.get("sprites", {}) as Dictionary
	var def_front := "%s%s.png" % [SPRITE_DIR, key]
	var def_shiny := "%s%s_shiny.png" % [SPRITE_DIR, key]
	return {
		"front_default": str(sp_map.get("front_default", def_front)),
		"front_shiny": str(sp_map.get("front_shiny", def_shiny)),
	}


static func get_learnset(species_id: String) -> Array:
	var key := resolve_species_id(species_id)
	match key:
		"ottebble":
			return [
				{ "level": 1, "move_id": "tackle" },
				{ "level": 1, "move_id": "water_gun" },
				{ "level": 8, "move_id": "aqua_jet" },
				{ "level": 15, "move_id": "scald" },
				{ "level": 20, "move_id": "surf" },
			]
		"lutrickle":
			return [
				{ "level": 1, "move_id": "water_gun" },
				{ "level": 1, "move_id": "aqua_jet" },
				{ "level": 1, "move_id": "dazzling_gleam" },
				{ "level": 22, "move_id": "scald" },
				{ "level": 28, "move_id": "surf" },
				{ "level": 34, "move_id": "play_rough" },
				{ "level": 40, "move_id": "moonblast" },
			]
		"enhydrug":
			return [
				{ "level": 1, "move_id": "heart_wave_splash" },
				{ "level": 1, "move_id": "play_rough" },
				{ "level": 1, "move_id": "moonblast" },
				{ "level": 1, "move_id": "surf" },
				{ "level": 42, "move_id": "heart_wave_splash" },
				{ "level": 50, "move_id": "hydro_pump" },
			]
	return []


static func get_evolution_spec(species_id: String) -> Dictionary:
	var key := resolve_species_id(species_id)
	var raw := get_raw_entry(key)
	var evo_v: Variant = raw.get("evolution", {})
	if not (evo_v is Dictionary) or (evo_v as Dictionary).is_empty():
		return {}
	var evo := evo_v as Dictionary
	var into_id := resolve_species_id(str(evo.get("into", evo.get("to", ""))))
	if into_id.is_empty():
		return {}
	var target_entry := build_species_base_entry(into_id)
	return {
		"into": into_id,
		"level": int(evo.get("level", 22)),
		"method": str(evo.get("method", "level")),
		"display_name": str(target_entry.get("display_name", into_id.capitalize())),
		"base_stats": (target_entry.get("base_stats", {}) as Dictionary).duplicate(true),
		"signature_move": get_signature_move(into_id),
	}


static func get_level_evolution(member: Dictionary) -> Dictionary:
	var sp_id := resolve_species_id(str(member.get("species_id", "")))
	if sp_id.is_empty():
		return {}
	var spec := get_evolution_spec(sp_id)
	if spec.is_empty():
		return {}
	if int(member.get("level", 1)) >= int(spec.get("level", 999)):
		return spec
	return {}


static func build_species_base_entry(species_id: String) -> Dictionary:
	var key := resolve_species_id(species_id)
	if key.is_empty():
		return {}
	var raw := get_raw_entry(key)
	var bs_raw: Dictionary = raw.get("base_stats", {}) as Dictionary
	var bs := {
		"hp": int(bs_raw.get("hp", 55)),
		"atk": int(bs_raw.get("atk", bs_raw.get("attack", 45))),
		"def": int(bs_raw.get("def", bs_raw.get("defense", 50))),
		"sp_atk": int(bs_raw.get("sp_atk", bs_raw.get("special_attack", 40))),
		"sp_def": int(bs_raw.get("sp_def", bs_raw.get("special_defense", 55))),
		"spd": int(bs_raw.get("spd", bs_raw.get("speed", 60))),
	}

	var raw_types: Array = raw.get("type", ["Water"]) as Array
	var types_disp: Array[String] = []
	for t in raw_types:
		var clean_t := str(t).strip_edges().to_lower().capitalize()
		if not clean_t.is_empty():
			types_disp.append(clean_t)
	if types_disp.is_empty():
		types_disp = ["Water"]

	var std_abs := get_standard_abilities(key)
	var ha := get_hidden_ability(key)
	var sprites := get_sprites(key)
	var sig_id := get_signature_move(key)
	var dex_id := int(raw.get("dex_id", int(str(DEX_KEY_MAP.get(key, "52")))))
	var disp_name := str(raw.get("name", key.capitalize()))
	var species_title := str(raw.get("category", raw.get("species", "Amber Otter Pokémon")))
	var blurb := str(raw.get("description", ""))
	var habitat := str(raw.get("habitat", "Lilypools"))
	var catch_r := int(raw.get("catch_rate", 120))
	var evo_summary := ""
	if key == "ottebble":
		evo_summary = "OTTEBBLE -> Lv.22 LUTRICKLE -> Lv.42 ENHYDRUG"
	elif key == "lutrickle":
		evo_summary = "LUTRICKLE -> Lv.42 ENHYDRUG"
	else:
		evo_summary = "FINAL STAGE · SIGNATURE: HEART-WAVE SPLASH"

	var default_moves: Array = raw.get("moves", ["water_gun", "aqua_jet", "scald", "surf"]) as Array
	return {
		"species_id": key,
		"dex_id": dex_id,
		"display_name": disp_name,
		"species": species_title,
		"species_title": species_title,
		"types": types_disp,
		"base_stats": bs,
		"abilities": std_abs,
		"ability": std_abs[0],
		"ability_id": std_abs[0],
		"hidden_ability": ha,
		"signature_move": sig_id,
		"moves": default_moves.duplicate(),
		"learnset": get_learnset(key),
		"catch_rate": catch_r,
		"is_legendary": false,
		"is_mythical": false,
		"era_tag": "Triassic",
		"habitat": habitat,
		"blurb": blurb,
		"evolution_summary": evo_summary,
		"sprites": sprites,
		"sprite_path": str(sprites["front_default"]),
		"shiny_sprite_path": str(sprites["front_shiny"]),
	}
