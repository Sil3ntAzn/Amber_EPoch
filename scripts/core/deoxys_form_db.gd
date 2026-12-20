class_name DeoxysFormDB
extends RefCounted

## Deoxys 4-Forme Data Registry (res://data/species_deoxys.json).
## Provides canonical base stat profiles, sprite paths, form labels, battle cooldown/mobility
## modifiers, and shiny-safe stat recalculation preserving exact HP%, EVs, IVs, and moveset.

const DATA_PATH: String = "res://data/species_deoxys.json"
const BASE_SPECIES_ID: String = "deoxys"
const KEY_ITEM_ID: String = "cosmic_meteorite"
const DEFAULT_FORM_ID: String = "deoxys_normal"

const FORM_ORDER: Array[String] = [
	"deoxys_normal",
	"deoxys_attack",
	"deoxys_defense",
	"deoxys_speed",
]

const FALLBACK_FORMS: Dictionary = {
	"deoxys_normal": {
		"form_id": "deoxys_normal",
		"short_name": "Normal",
		"form_label": "Normal Forme",
		"display_name": "Deoxys",
		"role_tag": "BALANCED OFFENSE & SPEED",
		"description": "Balanced extraterrestrial resonance. High dual offenses and swift agility with zero extreme tradeoffs.",
		"accent_color": "#E86A50",
		"secondary_color": "#52C8DC",
		"types": ["Psychic"],
		"ability": "magic_guard",
		"hidden_ability": "psychic_surge",
		"sprite_path": "res://assets/sprites/deoxys_normal.png",
		"overworld_sprite_path": "res://assets/sprites/deoxys_normal.png",
		"cooldown_scale": 1.0,
		"move_speed_scale": 1.0,
		"base_stats": { "hp": 50, "atk": 150, "def": 50, "sp_atk": 150, "sp_def": 50, "spd": 150 },
	},
	"deoxys_attack": {
		"form_id": "deoxys_attack",
		"short_name": "Attack",
		"form_label": "Attack Forme",
		"display_name": "Deoxys-Attack",
		"role_tag": "GLASS-CANNON NUKE",
		"description": "Hyper-aggressive cosmic spike configuration. Shattering 180/180 offenses at the cost of fragile defenses.",
		"accent_color": "#FF4A5A",
		"secondary_color": "#FF9850",
		"types": ["Psychic"],
		"ability": "magic_guard",
		"hidden_ability": "psychic_surge",
		"sprite_path": "res://assets/sprites/deoxys_attack.png",
		"overworld_sprite_path": "res://assets/sprites/deoxys_attack.png",
		"cooldown_scale": 0.96,
		"move_speed_scale": 1.02,
		"base_stats": { "hp": 50, "atk": 180, "def": 20, "sp_atk": 180, "sp_def": 20, "spd": 150 },
	},
	"deoxys_defense": {
		"form_id": "deoxys_defense",
		"short_name": "Defense",
		"form_label": "Defense Forme",
		"display_name": "Deoxys-Defense",
		"role_tag": "HIGH-TOUGHNESS TANK",
		"description": "Heavy domed cosmic armor. Massive 160/160 defensive walls absorb punishing Apex strikes.",
		"accent_color": "#58B8F0",
		"secondary_color": "#90E8FF",
		"types": ["Psychic"],
		"ability": "magic_guard",
		"hidden_ability": "psychic_surge",
		"sprite_path": "res://assets/sprites/deoxys_defense.png",
		"overworld_sprite_path": "res://assets/sprites/deoxys_defense.png",
		"cooldown_scale": 1.08,
		"move_speed_scale": 0.90,
		"base_stats": { "hp": 50, "atk": 70, "def": 160, "sp_atk": 70, "sp_def": 160, "spd": 90 },
	},
	"deoxys_speed": {
		"form_id": "deoxys_speed",
		"short_name": "Speed",
		"form_label": "Speed Forme",
		"display_name": "Deoxys-Speed",
		"role_tag": "HYPER-FAST MOBILITY",
		"description": "Aerodynamic star-streaker frame. Blistering 180 Speed accelerates arena movement and move cooldowns.",
		"accent_color": "#E668FF",
		"secondary_color": "#56F2D8",
		"types": ["Psychic"],
		"ability": "magic_guard",
		"hidden_ability": "psychic_surge",
		"sprite_path": "res://assets/sprites/deoxys_speed.png",
		"overworld_sprite_path": "res://assets/sprites/deoxys_speed.png",
		"cooldown_scale": 0.84,
		"move_speed_scale": 1.22,
		"base_stats": { "hp": 50, "atk": 95, "def": 90, "sp_atk": 95, "sp_def": 90, "spd": 180 },
	},
}

static var _loaded: bool = false
static var _forms_cache: Dictionary = {}


static func _ensure_loaded() -> void:
	if _loaded and not _forms_cache.is_empty():
		return
	_loaded = true
	_forms_cache = FALLBACK_FORMS.duplicate(true)
	if not FileAccess.file_exists(DATA_PATH):
		return
	var raw_txt := FileAccess.get_file_as_string(DATA_PATH)
	if raw_txt.strip_edges().is_empty():
		return
	var parsed: Variant = JSON.parse_string(raw_txt)
	if parsed is Dictionary:
		var root := parsed as Dictionary
		if root.get("forms") is Dictionary:
			var fdict := root["forms"] as Dictionary
			for fid_raw in FORM_ORDER:
				if fdict.has(fid_raw) and fdict[fid_raw] is Dictionary:
					_forms_cache[fid_raw] = (fdict[fid_raw] as Dictionary).duplicate(true)


static func is_deoxys_species_id(species_id: String) -> bool:
	var k := species_id.strip_edges().to_lower()
	return k == BASE_SPECIES_ID or FORM_ORDER.has(k)


static func is_deoxys_member(mon: Dictionary) -> bool:
	if mon.is_empty() or bool(mon.get("is_egg", false)):
		return false
	var sp := str(mon.get("species_id", "")).strip_edges().to_lower()
	var fid := str(mon.get("current_form_id", "")).strip_edges().to_lower()
	return is_deoxys_species_id(sp) or FORM_ORDER.has(fid)


static func normalize_form_id(raw_id: String) -> String:
	var k := raw_id.strip_edges().to_lower()
	if FORM_ORDER.has(k):
		return k
	match k:
		"normal", "deoxys", "base", "":
			return "deoxys_normal"
		"attack", "atk", "deoxys-attack":
			return "deoxys_attack"
		"defense", "def", "defence", "deoxys-defense":
			return "deoxys_defense"
		"speed", "spe", "spd", "deoxys-speed":
			return "deoxys_speed"
		_:
			return DEFAULT_FORM_ID


static func get_all_form_ids() -> Array[String]:
	return FORM_ORDER.duplicate()


static func get_form_data(form_id: String) -> Dictionary:
	_ensure_loaded()
	var key := normalize_form_id(form_id)
	if _forms_cache.has(key):
		return (_forms_cache[key] as Dictionary).duplicate(true)
	return (FALLBACK_FORMS[DEFAULT_FORM_ID] as Dictionary).duplicate(true)


static func get_form_base_stats(form_id: String) -> Dictionary:
	var fd := get_form_data(form_id)
	var bs: Dictionary = fd.get("base_stats", {}) as Dictionary
	return {
		"hp": int(bs.get("hp", 50)),
		"atk": int(bs.get("atk", 150)),
		"def": int(bs.get("def", 50)),
		"sp_atk": int(bs.get("sp_atk", 150)),
		"sp_def": int(bs.get("sp_def", 50)),
		"spd": int(bs.get("spd", 150)),
	}


static func get_form_sprite_path(form_id: String) -> String:
	var fd := get_form_data(form_id)
	var p := str(fd.get("sprite_path", "")).strip_edges()
	if not p.is_empty():
		return p
	return "res://assets/sprites/%s.png" % normalize_form_id(form_id)


static func get_member_form_id(mon: Dictionary) -> String:
	if not is_deoxys_member(mon):
		return ""
	var raw_f := str(mon.get("current_form_id", "")).strip_edges().to_lower()
	if FORM_ORDER.has(raw_f):
		return raw_f
	var sp := str(mon.get("species_id", "")).strip_edges().to_lower()
	if FORM_ORDER.has(sp):
		return sp
	return DEFAULT_FORM_ID


static func resolve_effective_visual_species_id(mon: Dictionary) -> String:
	## Returns the form-specific sprite lookup slug (`deoxys_normal` / `deoxys_attack` /
	## `deoxys_defense` / `deoxys_speed`) for any Deoxys member dictionary, or `species_id` otherwise.
	if is_deoxys_member(mon):
		return get_member_form_id(mon)
	return str(mon.get("species_id", "kindlony")).strip_edges().to_lower()


static func get_cooldown_scale(form_id: String) -> float:
	if form_id.strip_edges().is_empty():
		return 1.0
	var fd := get_form_data(form_id)
	return float(fd.get("cooldown_scale", 1.0))


static func get_move_speed_scale(form_id: String) -> float:
	if form_id.strip_edges().is_empty():
		return 1.0
	var fd := get_form_data(form_id)
	return float(fd.get("move_speed_scale", 1.0))


static func build_species_entry_for_form(form_id: String, base_deoxys_entry: Dictionary = {}) -> Dictionary:
	## Synthesizes a complete species dictionary for `deoxys_normal` / `deoxys_attack` /
	## `deoxys_defense` / `deoxys_speed` compatible with GameState.get_species_data().
	var fid := normalize_form_id(form_id)
	var fd := get_form_data(fid)
	var out: Dictionary = base_deoxys_entry.duplicate(true)
	out["species_id"] = fid
	out["base_species_id"] = BASE_SPECIES_ID
	out["current_form_id"] = fid
	out["dex_id"] = int(out.get("dex_id", 380))
	out["display_name"] = str(fd.get("display_name", "Deoxys"))
	out["types"] = (fd.get("types", ["Psychic"]) as Array).duplicate()
	out["base_stats"] = get_form_base_stats(fid)
	out["abilities"] = [str(fd.get("ability", "magic_guard"))]
	out["hidden_ability"] = str(fd.get("hidden_ability", "psychic_surge"))
	out["era_tag"] = str(out.get("era_tag", "Post-Game"))
	out["is_mythical"] = true
	out["sprite_path"] = get_form_sprite_path(fid)
	if not out.has("learnset") or (out["learnset"] as Array).is_empty():
		out["learnset"] = [
			{ "level": 1, "move_id": "leer" },
			{ "level": 19, "move_id": "knock_off" },
			{ "level": 31, "move_id": "psychic" },
			{ "level": 49, "move_id": "zen_headbutt" },
			{ "level": 61, "move_id": "recover" },
			{ "level": 70, "move_id": "psycho_boost" },
		]
	return out


static func preview_stats_for_form(mon: Dictionary, target_form_id: String, gs: Node = null) -> Dictionary:
	## Computes exact resulting level-scaled stats if `mon` swaps to `target_form_id`
	## WITHOUT mutating `mon` (used for live stat-bar diff previews in DeoxysFormModal!).
	var sim: Dictionary = mon.duplicate(true)
	var fid := normalize_form_id(target_form_id)
	sim["current_form_id"] = fid
	sim["base_stats"] = get_form_base_stats(fid)
	var game_state: Node = gs if is_instance_valid(gs) else null
	if game_state == null and Engine.get_main_loop() is SceneTree:
		game_state = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("GameState")
	if is_instance_valid(game_state) and game_state.has_method("_recalculate_member_stats"):
		game_state.call("_recalculate_member_stats", sim)
	return {
		"hp": int(sim.get("max_hp", 100)),
		"atk": int(sim.get("atk", 50)),
		"def": int(sim.get("def", 50)),
		"sp_atk": int(sim.get("sp_atk", 50)),
		"sp_def": int(sim.get("sp_def", 50)),
		"spd": int(sim.get("spd", 50)),
		"base_stats": get_form_base_stats(fid),
	}
