class_name TyranidSpeciesDB
extends RefCounted

## Single Source of Truth for all 37 Operation Synapse Bio-Forms (#081–#117)
## loaded dynamically from res://data/pokemon_data.json.
## Handles Paleodex metadata, Hive Fleet Leviathan / Behemoth sprites,
## learnsets, abilities (including Synapse Link & Swarm Schooling),
## and all level / night / item / level+item branching evolutions.

const POKEMON_DATA_PATH: String = "res://data/pokemon_data.json"
const SPRITE_DIR: String = "res://assets/pokemon/tyranids/"
const MIN_DEX_ID: int = 81
const MAX_DEX_ID: int = 117
const TOTAL_BIOFORMS: int = 37

const EVOLUTION_ITEM_IDS: Array[String] = [
	"sky_stone",
	"fire_stone",
	"dusk_stone",
	"synapse_shard",
	"deep_core_stone",
	"shadow_mantle",
]

static var _loaded: bool = false
static var _by_id: Dictionary = {}       # species_id -> raw dict
static var _ordered_ids: Array[String] = []


static func reload() -> void:
	_loaded = false
	_ensure_loaded()


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_by_id.clear()
	_ordered_ids.clear()

	if not FileAccess.file_exists(POKEMON_DATA_PATH):
		return
	var raw_txt := FileAccess.get_file_as_string(POKEMON_DATA_PATH)
	if raw_txt.strip_edges().is_empty():
		return
	var parsed: Variant = JSON.parse_string(raw_txt)
	if not (parsed is Dictionary):
		return

	var rows: Array[Dictionary] = []
	for k in (parsed as Dictionary).keys():
		var v: Variant = (parsed as Dictionary)[k]
		if not (v is Dictionary):
			continue
		var d := v as Dictionary
		var dex_i := int(d.get("dex_id", int(str(k)) if str(k).is_valid_int() else 0))
		var is_syn := str(d.get("expansion", "")).strip_edges().to_lower() == "operation_synapse"
		if is_syn or (dex_i >= MIN_DEX_ID and dex_i <= MAX_DEX_ID):
			var sid := str(d.get("species_id", "")).strip_edges().to_lower()
			if sid.is_empty():
				sid = str(d.get("name", "")).strip_edges().to_lower().replace(" ", "_").replace("-", "_")
			if not sid.is_empty():
				var copy_d := d.duplicate(true)
				copy_d["dex_id"] = dex_i
				copy_d["species_id"] = sid
				rows.append(copy_d)

	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("dex_id", 0)) < int(b.get("dex_id", 0))
	)
	for r in rows:
		var sid := str(r.get("species_id", ""))
		_by_id[sid] = r
		_ordered_ids.append(sid)


static func is_tyranid(species_id: String) -> bool:
	_ensure_loaded()
	return _by_id.has(species_id.strip_edges().to_lower())


static func get_all_species_ids() -> Array[String]:
	_ensure_loaded()
	return _ordered_ids.duplicate()


static func get_raw_entry(species_id: String) -> Dictionary:
	_ensure_loaded()
	var key := species_id.strip_edges().to_lower()
	return (_by_id.get(key, {}) as Dictionary).duplicate(true)


static func is_tyranid_evolution_item(item_id: String) -> bool:
	return EVOLUTION_ITEM_IDS.has(item_id.strip_edges().to_lower())


static func _norm_tok(raw: String) -> String:
	return raw.strip_edges().to_lower().replace(" ", "_").replace("-", "_")


static func get_standard_abilities(species_id: String) -> Array[String]:
	var d := get_raw_entry(species_id)
	var out: Array[String] = []
	var ab_str := str(d.get("ability", "")).strip_edges()
	if not ab_str.is_empty():
		for part in ab_str.split("/"):
			var tok := _norm_tok(part)
			if not tok.is_empty() and not out.has(tok):
				out.append(tok)
	if out.is_empty():
		out = ["synapse_link"]
	return out


static func get_hidden_ability(species_id: String) -> String:
	var d := get_raw_entry(species_id)
	var ha := _norm_tok(str(d.get("hidden_ability", "synapse_link")))
	return ha if not ha.is_empty() else "synapse_link"


static func get_sprites(species_id: String) -> Dictionary:
	var key := species_id.strip_edges().to_lower()
	var d := get_raw_entry(key)
	var sp: Dictionary = d.get("sprites", {}) as Dictionary
	var def_front := "%s%s.png" % [SPRITE_DIR, key]
	var def_shiny := "%s%s_shiny.png" % [SPRITE_DIR, key]
	return {
		"front_default": str(sp.get("front_default", def_front)),
		"front_shiny": str(sp.get("front_shiny", def_shiny)),
		"overworld": str(sp.get("overworld", def_front)),
	}


static func get_signature_move(species_id: String) -> String:
	var d := get_raw_entry(species_id)
	return str(d.get("signature_move", "")).strip_edges().to_lower()


# The authored four-move arrays are adult builds, not level-one moves.
# Hatchlings start with a basic attack, then learn a secondary-type move,
# coverage and finally their adult techniques.
const JUVENILE_MOVES := {
	"Dark": ["scratch", "bite"], "Ground": ["tackle", "mud_shot"],
	"Poison": ["acid_spray", "venoshock"], "Flying": ["quick_attack", "aerial_ace"],
	"Fire": ["ember", "flame_charge"], "Ghost": ["shadow_sneak", "shadow_claw"],
	"Psychic": ["pound", "psybeam"], "Dragon": ["scratch", "dragon_claw"],
	"Steel": ["bullet_punch", "iron_defense"], "Rock": ["rock_throw", "rock_slide"],
	"Normal": ["quick_attack", "bite"],
}


static func get_learnset(species_id: String) -> Array:
	var d := get_raw_entry(species_id)
	if d.is_empty():
		return []
	var types: Array = d.get("type", [])
	var pair: Array = JUVENILE_MOVES.get(types.back() if types.size() > 1 else "", ["tackle", "bite"])
	var schedule := {pair[0]: 1, "leer": 1, "bug_bite": 10, pair[1]: 18}
	var sig := get_signature_move(species_id)
	var level := 22
	for move in d.get("moves", []):
		if schedule.has(move) or move == sig:
			continue
		var data := MoveDatabase.get_move(move)
		if data == null:
			continue
		level = maxi(level, 36 if data.power > 95 else (26 if data.power > 80 else 22))
		schedule[move] = level
		level += 6
	if not sig.is_empty():
		schedule[sig] = maxi(56, level)
	var result: Array = []
	for move in schedule:
		result.append({"level": schedule[move], "move_id": move})
	return result


static func get_evolutions(species_id: String) -> Array[Dictionary]:
	var d := get_raw_entry(species_id)
	var out: Array[Dictionary] = []
	var raw: Variant = d.get("evolutions", [])
	if raw is Array:
		for e in (raw as Array):
			if e is Dictionary:
				out.append((e as Dictionary).duplicate(true))
	return out


static func get_item_evolution(species_id: String, item_id: String, current_level: int = 1) -> Dictionary:
	## Checks item & level+item branching evolutions (Sky Stone, Fire Stone, Dusk Stone,
	## Synapse Shard, Deep Core Stone Lv.40+, Shadow Mantle Lv.50+).
	var clean_item := item_id.strip_edges().to_lower()
	for evo in get_evolutions(species_id):
		var method := str(evo.get("method", "")).strip_edges().to_lower()
		var req_item := str(evo.get("item", "")).strip_edges().to_lower()
		if req_item != clean_item:
			continue
		if method == "item":
			return _build_evo_result(evo)
		elif method == "level_item":
			var req_lv := int(evo.get("level", 1))
			if current_level >= req_lv:
				return _build_evo_result(evo)
	return {}


static func get_level_evolution(member: Dictionary, is_night: bool = false) -> Dictionary:
	## Checks level & night-level evolutions for a Tyranid party member.
	var sid := str(member.get("species_id", "")).strip_edges().to_lower()
	var lv := int(member.get("level", 1))
	var held := str(member.get("held_item", member.get("item", ""))).strip_edges().to_lower()
	for evo in get_evolutions(sid):
		var method := str(evo.get("method", "")).strip_edges().to_lower()
		var req_lv := int(evo.get("level", 999))
		if lv < req_lv:
			continue
		if method == "level":
			return _build_evo_result(evo)
		elif method == "level_night" and is_night:
			return _build_evo_result(evo)
		elif method == "level_item":
			var req_item := str(evo.get("item", "")).strip_edges().to_lower()
			if not req_item.is_empty() and held == req_item:
				return _build_evo_result(evo)
	return {}


static func get_evolution_summary_text(species_id: String) -> String:
	var evos := get_evolutions(species_id)
	if evos.is_empty():
		return "Final Bio-Form"
	var parts: PackedStringArray = PackedStringArray()
	for e in evos:
		var tgt_id := str(e.get("into", ""))
		var tgt_name := str(get_raw_entry(tgt_id).get("name", tgt_id.capitalize()))
		var m := str(e.get("method", ""))
		var lv := int(e.get("level", 0))
		var it := str(e.get("item", "")).replace("_", " ").capitalize()
		match m:
			"level":
				parts.append("%s (Lv.%d)" % [tgt_name, lv])
			"level_night":
				parts.append("%s (Night Lv.%d)" % [tgt_name, lv])
			"item":
				parts.append("%s (%s)" % [tgt_name, it])
			"level_item":
				parts.append("%s (Lv.%d + %s)" % [tgt_name, lv, it])
	return " -> ".join(parts)


static func _build_evo_result(evo: Dictionary) -> Dictionary:
	var into_id := str(evo.get("into", "")).strip_edges().to_lower()
	if into_id.is_empty():
		return {}
	var tgt := build_species_base_entry(into_id)
	if tgt.is_empty():
		return {}
	return {
		"into": into_id,
		"level": int(evo.get("level", 1)),
		"item": str(evo.get("item", "")),
		"method": str(evo.get("method", "")),
		"display_name": str(tgt.get("display_name", into_id.capitalize())),
		"base_stats": (tgt.get("base_stats", {}) as Dictionary).duplicate(true),
		"signature_move": get_signature_move(into_id),
	}


static func get_registered_swarm_count(paleodex_dict: Dictionary) -> int:
	_ensure_loaded()
	var count := 0
	for sid in _ordered_ids:
		var rec: Variant = paleodex_dict.get(sid, {})
		if rec is Dictionary and (bool((rec as Dictionary).get("caught", false)) or bool((rec as Dictionary).get("seen", false))):
			count += 1
	return count


static func get_caught_swarm_count(paleodex_dict: Dictionary) -> int:
	_ensure_loaded()
	var count := 0
	for sid in _ordered_ids:
		var rec: Variant = paleodex_dict.get(sid, {})
		if rec is Dictionary and bool((rec as Dictionary).get("caught", false)):
			count += 1
	return count


static func build_species_base_entry(species_id: String) -> Dictionary:
	var key := species_id.strip_edges().to_lower()
	var d := get_raw_entry(key)
	if d.is_empty():
		return {}

	var raw_stats: Dictionary = d.get("base_stats", {}) as Dictionary
	var bs := {
		"hp": int(raw_stats.get("hp", 80)),
		"atk": int(raw_stats.get("atk", 90)),
		"def": int(raw_stats.get("def", 80)),
		"sp_atk": int(raw_stats.get("sp_atk", 80)),
		"sp_def": int(raw_stats.get("sp_def", 80)),
		"spd": int(raw_stats.get("spd", 80)),
	}
	var raw_types: Array = d.get("type", ["Bug", "Dark"]) as Array
	var types_disp: Array[String] = []
	for t in raw_types:
		var clean_t := str(t).strip_edges().to_lower().capitalize()
		if not clean_t.is_empty():
			types_disp.append(clean_t)
	if types_disp.is_empty():
		types_disp = ["Bug", "Dark"]

	var std_abs := get_standard_abilities(key)
	var ha := get_hidden_ability(key)
	var sprites := get_sprites(key)
	var zones: Array = d.get("anomaly_zones", ["basalt_chasm"]) as Array
	var zone_labels: PackedStringArray = PackedStringArray()
	for z in zones:
		zone_labels.append(str(z).replace("_", " ").capitalize())
	var hab_str := "Synapse Anomaly: %s" % ", ".join(zone_labels)
	var blurb := str(d.get("description", ""))
	var is_leg := bool(d.get("is_legendary", false))
	var is_myth := bool(d.get("is_mythical", false))

	return {
		"species_id": key,
		"dex_id": int(d.get("dex_id", 81)),
		"display_name": str(d.get("name", key.capitalize())),
		"species": str(d.get("species", "Swarm Bio-Form")),
		"species_title": str(d.get("species", "Swarm Bio-Form")),
		"types": types_disp,
		"base_stats": bs,
		"abilities": std_abs,
		"ability": std_abs[0],
		"ability_id": std_abs[0],
		"hidden_ability": ha,
		"signature_move": get_signature_move(key),
		"moves": (d.get("moves", ["x_scissor", "crunch"]) as Array).duplicate(),
		"learnset": get_learnset(key),
		"evolutions": get_evolutions(key),
		"evolution_summary": get_evolution_summary_text(key),
		"wave": int(d.get("wave", 1)),
		"tier": str(d.get("tier", "vanguard")),
		"expansion": "operation_synapse",
		"is_swarm_expansion": true,
		"is_legendary": is_leg,
		"is_mythical": is_myth,
		"era_tag": "Swarm",
		"habitat": hab_str,
		"anomaly_zones": zones.duplicate(),
		"sprite_path": str(sprites["front_default"]),
		"shiny_sprite_path": str(sprites["front_shiny"]),
		"overworld_sprite_path": str(sprites["overworld"]),
		"sprites": sprites,
		"blurb": blurb,
		"lore": blurb,
		"catch_rate": 3 if (is_leg or is_myth) else (25 if str(d.get("tier", "")) in ["heavy_crusher", "apex_boss"] else 65),
		"base_exp": 320 if (is_leg or is_myth) else (245 if str(d.get("tier", "")) in ["heavy_crusher", "apex_boss"] else 165),
	}
