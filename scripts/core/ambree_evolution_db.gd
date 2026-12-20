class_name AmbreeEvolutionDB
extends RefCounted

## Single Source of Truth for Amber Epoch's Amber-Resonance Eeveelution Line:
##   - Base Species: `ambree` (Normal, Adaptability, 325 BST)
##   - 17 Arceus Elemental Plate Evolutions (Flame..Pixie Plate -> Pyrobreon..Sylphbreon)
##   - 1 High-Friendship Evolution (`friendship >= 220` -> Primebreon, Normal, Hyper Voice)
## Loaded dynamically from res://data/ambree_evolutions.json.

const DATA_PATH: String = "res://data/ambree_evolutions.json"
const BASE_SPECIES_ID: String = "ambree"
const FRIENDSHIP_THRESHOLD: int = 220

const EVOLUTION_ORDER: Array[String] = [
	"flame_plate",
	"splash_plate",
	"zap_plate",
	"meadow_plate",
	"icicle_plate",
	"fist_plate",
	"toxic_plate",
	"earth_plate",
	"sky_plate",
	"mind_plate",
	"insect_plate",
	"stone_plate",
	"spooky_plate",
	"draco_plate",
	"dread_plate",
	"iron_plate",
	"pixie_plate",
	"friendship",
]

const ELEMENTAL_ABILITIES: Dictionary = {
	"ambree":      { "std": ["adaptability"], "ha": "adaptability" },
	"pyrobreon":   { "std": ["flash_fire", "adaptability"], "ha": "drought" },
	"maribreon":   { "std": ["water_absorb", "adaptability"], "ha": "drizzle" },
	"voltabreon":  { "std": ["volt_absorb", "adaptability"], "ha": "quick_feet" },
	"florabreon":  { "std": ["chlorophyll", "adaptability"], "ha": "cycad_bloom" },
	"cryobreon":   { "std": ["ice_body", "adaptability"], "ha": "snow_warning" },
	"brawbreon":   { "std": ["guts", "adaptability"], "ha": "iron_fist" },
	"venobreon":   { "std": ["poison_point", "adaptability"], "ha": "merciless" },
	"terrabreon":  { "std": ["sand_rush", "adaptability"], "ha": "sand_force" },
	"aerobreon":   { "std": ["gale_wings", "adaptability"], "ha": "aerilate" },
	"psibreon":    { "std": ["magic_bounce", "adaptability"], "ha": "synchronize" },
	"chitinbreon": { "std": ["tinted_lens", "adaptability"], "ha": "technician" },
	"lithobreon":  { "std": ["sturdy", "adaptability"], "ha": "solid_rock" },
	"spectbreon":  { "std": ["infiltrator", "adaptability"], "ha": "cursed_body" },
	"dracobreon":  { "std": ["multiscale", "adaptability"], "ha": "sheer_force" },
	"umbrabreon":  { "std": ["synchronize", "adaptability"], "ha": "inner_focus" },
	"ferrobreon":  { "std": ["clear_body", "adaptability"], "ha": "battle_armor" },
	"sylphbreon":  { "std": ["pixilate", "adaptability"], "ha": "cute_charm" },
	"primebreon":  { "std": ["adaptability"], "ha": "scrappy" },
}

const ELEMENTAL_COVERAGE_MOVES: Dictionary = {
	"fire":     ["ember", "flame_charge", "heat_wave", "flare_blitz"],
	"water":    ["water_gun", "water_pulse", "aqua_jet", "hydro_pump"],
	"electric": ["thunder_shock", "spark_dash", "discharge", "volt_switch"],
	"grass":    ["vine_whip", "razor_leaf", "energy_ball", "giga_drain"],
	"ice":      ["ice_shard", "frost_breath", "icicle_crash", "blizzard"],
	"fighting": ["mach_punch", "brick_break", "aura_sphere", "drain_punch"],
	"poison":   ["venoshock", "toxic", "poison_jab", "gunk_shot"],
	"ground":   ["mud_shot", "dig", "earth_power", "spikes"],
	"flying":   ["aerial_ace", "tailwind", "roost", "hurricane"],
	"psychic":  ["psybeam", "calm_mind", "psyshock", "agility"],
	"bug":      ["bug_bite", "signal_beam", "u_turn", "bug_buzz"],
	"rock":     ["rock_throw", "power_gem", "stealth_rock", "stone_edge"],
	"ghost":    ["shadow_sneak", "shadow_claw", "phantom_force", "poltergeist"],
	"dragon":   ["dragon_claw", "dragon_dance", "dragon_rush", "draco_meteor"],
	"dark":     ["bite", "crunch", "sucker_punch", "knock_off"],
	"steel":    ["bullet_punch", "iron_head", "iron_defense", "meteor_mash"],
	"fairy":    ["disarming_voice", "dazzling_gleam", "moonlight", "play_rough"],
	"normal":   ["quick_attack", "body_slam", "wish", "extreme_speed"],
}

static var _loaded: bool = false
static var _base: Dictionary = {}
static var _evos_by_trigger: Dictionary = {}
static var _entries_by_species: Dictionary = {}
static var _all_ids: Array[String] = []


static func reload() -> void:
	_loaded = false
	_ensure_loaded()


static func _normalize_stats(raw_stats: Dictionary) -> Dictionary:
	return {
		"hp": int(raw_stats.get("hp", 55)),
		"atk": int(raw_stats.get("attack", raw_stats.get("atk", 55))),
		"def": int(raw_stats.get("defense", raw_stats.get("def", 50))),
		"sp_atk": int(raw_stats.get("special_attack", raw_stats.get("sp_atk", 45))),
		"sp_def": int(raw_stats.get("special_defense", raw_stats.get("sp_def", 65))),
		"spd": int(raw_stats.get("speed", raw_stats.get("spd", 55))),
	}


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_base.clear()
	_evos_by_trigger.clear()
	_entries_by_species.clear()
	_all_ids.clear()

	if not FileAccess.file_exists(DATA_PATH):
		return
	var raw := FileAccess.get_file_as_string(DATA_PATH)
	if raw.strip_edges().is_empty():
		return
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var root := parsed as Dictionary

	# 1. Base species: Ambree
	var b_raw: Dictionary = root.get("base", {}) as Dictionary
	var b_id := str(b_raw.get("species_id", BASE_SPECIES_ID)).strip_edges().to_lower()
	var b_type := str(b_raw.get("type", "normal")).strip_edges().to_lower().capitalize()
	var b_ab := str(b_raw.get("ability", "adaptability")).strip_edges().to_lower()
	_base = {
		"species_id": b_id,
		"display_name": str(b_raw.get("display_name", "Ambree")),
		"type_lower": b_type.to_lower(),
		"types": [b_type],
		"ability": b_ab,
		"base_stats": _normalize_stats(b_raw.get("base_stats", {}) as Dictionary),
		"palette": ["#8A4B08", "#F4A236", "#FFF6C4"],
		"move": "quick_attack",
		"trigger": "",
		"is_evolution": false,
		"blurb": "An amber-crested prehistoric fox-pup whose unstable fossil resonance adapts to any Elemental Plate or deep Trainer bond.",
	}
	_entries_by_species[b_id] = _base
	_all_ids.append(b_id)

	# 2. All 18 Evolutions (17 Plates + Friendship)
	var ev_raw: Dictionary = root.get("evolutions", {}) as Dictionary
	var ordered_keys: Array[String] = []
	for k in EVOLUTION_ORDER:
		if ev_raw.has(k):
			ordered_keys.append(k)
	for k_any in ev_raw.keys():
		var ks := str(k_any).strip_edges().to_lower()
		if not ordered_keys.has(ks):
			ordered_keys.append(ks)

	for trig in ordered_keys:
		var raw_entry: Dictionary = ev_raw[trig] as Dictionary
		var sid := str(raw_entry.get("species_id", "")).strip_edges().to_lower()
		if sid.is_empty():
			continue
		var dname := str(raw_entry.get("name", sid.capitalize()))
		var t_lower := str(raw_entry.get("type", "normal")).strip_edges().to_lower()
		var t_disp := t_lower.capitalize()
		var sig_move := str(raw_entry.get("move", "hyper_voice")).strip_edges().to_lower()
		var pal_arr: Array[String] = []
		for hex_v in (raw_entry.get("palette", ["#8A4B08", "#FFBE3B", "#FFF6C4"]) as Array):
			pal_arr.append(str(hex_v))
		var stats_norm := _normalize_stats(raw_entry.get("stats", {}) as Dictionary)
		var blurb := (
			"Ambree's apex bond evolution, radiating pure Mesozoic amber light and echoing with Hyper Voice."
			if trig == "friendship" else
			"Evolved from Ambree by resonating with the %s. Channels pure %s-type energy into %s." % [
				trig.replace("_", " ").capitalize(),
				t_disp,
				sig_move.replace("_", " ").capitalize(),
			]
		)
		var entry := {
			"species_id": sid,
			"display_name": dname,
			"name": dname,
			"type_lower": t_lower,
			"types": [t_disp],
			"move": sig_move,
			"signature_move": sig_move,
			"palette": pal_arr,
			"base_stats": stats_norm,
			"trigger": trig,
			"is_plate_evolution": trig != "friendship",
			"is_evolution": true,
			"blurb": blurb,
		}
		_evos_by_trigger[trig] = entry
		_entries_by_species[sid] = entry
		_all_ids.append(sid)


static func get_all_species_ids() -> Array[String]:
	_ensure_loaded()
	return _all_ids.duplicate()


static func get_all_evolution_species_ids() -> Array[String]:
	_ensure_loaded()
	var out: Array[String] = []
	for sid in _all_ids:
		if sid != BASE_SPECIES_ID:
			out.append(sid)
	return out


static func is_ambree_line(species_id: String) -> bool:
	_ensure_loaded()
	return _entries_by_species.has(species_id.strip_edges().to_lower())


static func is_ambree_evolution(species_id: String) -> bool:
	_ensure_loaded()
	var k := species_id.strip_edges().to_lower()
	return k != BASE_SPECIES_ID and _entries_by_species.has(k)


static func is_ambree_plate(item_id: String) -> bool:
	_ensure_loaded()
	var k := item_id.strip_edges().to_lower()
	return k != "friendship" and _evos_by_trigger.has(k)


static func get_entry(species_id: String) -> Dictionary:
	_ensure_loaded()
	var k := species_id.strip_edges().to_lower()
	if _entries_by_species.has(k):
		return (_entries_by_species[k] as Dictionary).duplicate(true)
	return {}


static func get_plate_evolution(plate_item_id: String) -> Dictionary:
	_ensure_loaded()
	var k := plate_item_id.strip_edges().to_lower()
	if k != "friendship" and _evos_by_trigger.has(k):
		return (_evos_by_trigger[k] as Dictionary).duplicate(true)
	return {}


static func get_friendship_evolution() -> Dictionary:
	_ensure_loaded()
	if _evos_by_trigger.has("friendship"):
		return (_evos_by_trigger["friendship"] as Dictionary).duplicate(true)
	return {}


static func get_evolution_for_member(member: Dictionary, plate_override: String = "") -> Dictionary:
	## Resolves the target evolution for an Ambree party member:
	##  1. Explicit Plate use (`plate_override`) -> immediate Plate evolution
	##  2. Held Elemental Plate (`member["held_item"]`) -> evolves on level-up
	##  3. High Friendship (`friendship >= 220`, no Plate held) -> Primebreon
	_ensure_loaded()
	var sp := str(member.get("species_id", "")).strip_edges().to_lower()
	if sp != BASE_SPECIES_ID:
		return {}

	var p_ov := plate_override.strip_edges().to_lower()
	if not p_ov.is_empty():
		var pev := get_plate_evolution(p_ov)
		if not pev.is_empty():
			return _to_evo_descriptor(pev, "plate", p_ov)
		return {}

	var held := str(member.get("held_item", "")).strip_edges().to_lower()
	if held == "everstone":
		return {}
	if is_ambree_plate(held):
		var h_ev := get_plate_evolution(held)
		if not h_ev.is_empty():
			return _to_evo_descriptor(h_ev, "held_plate", held)

	var fr := int(member.get("friendship", 70))
	if fr >= FRIENDSHIP_THRESHOLD:
		var fev := get_friendship_evolution()
		if not fev.is_empty():
			return _to_evo_descriptor(fev, "friendship", "friendship")
	return {}


static func _to_evo_descriptor(ev: Dictionary, trigger_kind: String, trigger_id: String) -> Dictionary:
	return {
		"into": str(ev["species_id"]),
		"display_name": str(ev["display_name"]),
		"level": 1,
		"trigger": trigger_kind,
		"trigger_id": trigger_id,
		"signature_move": str(ev.get("move", "")),
		"base_stats": (ev.get("base_stats", {}) as Dictionary).duplicate(true),
		"types": (ev.get("types", ["Normal"]) as Array).duplicate(),
	}


static func get_signature_move(species_id: String) -> String:
	_ensure_loaded()
	var k := species_id.strip_edges().to_lower()
	if _entries_by_species.has(k):
		return str((_entries_by_species[k] as Dictionary).get("move", "")).strip_edges().to_lower()
	return ""


static func get_palette_colors(species_id: String) -> Array[Color]:
	_ensure_loaded()
	var out: Array[Color] = []
	var k := species_id.strip_edges().to_lower()
	if _entries_by_species.has(k):
		for h in ((_entries_by_species[k] as Dictionary).get("palette", []) as Array):
			out.append(Color(str(h)))
	return out


static func get_standard_abilities(species_id: String) -> Array[String]:
	var k := species_id.strip_edges().to_lower()
	var out: Array[String] = []
	if ELEMENTAL_ABILITIES.has(k):
		for ab in ((ELEMENTAL_ABILITIES[k] as Dictionary).get("std", ["adaptability"]) as Array):
			out.append(str(ab))
	else:
		out.append("adaptability")
	return out


static func get_hidden_ability(species_id: String) -> String:
	var k := species_id.strip_edges().to_lower()
	if ELEMENTAL_ABILITIES.has(k):
		return str((ELEMENTAL_ABILITIES[k] as Dictionary).get("ha", "adaptability"))
	return "adaptability"


static func get_learnset_for_species(species_id: String) -> Array:
	_ensure_loaded()
	var k := species_id.strip_edges().to_lower()
	if not _entries_by_species.has(k):
		return []
	if k == BASE_SPECIES_ID:
		return [
			{ "level": 1, "move_id": "tackle" },
			{ "level": 1, "move_id": "tail_whip" },
			{ "level": 6, "move_id": "quick_attack" },
			{ "level": 12, "move_id": "bite" },
			{ "level": 18, "move_id": "focus_energy" },
			{ "level": 24, "move_id": "body_slam" },
			{ "level": 32, "move_id": "hyper_voice" },
		]
	var e: Dictionary = _entries_by_species[k] as Dictionary
	var sig := str(e.get("move", "hyper_voice"))
	var t_low := str(e.get("type_lower", "normal"))
	var cov: Array = ELEMENTAL_COVERAGE_MOVES.get(t_low, ELEMENTAL_COVERAGE_MOVES["normal"]) as Array
	var ls: Array = [
		{ "level": 1, "move_id": sig },
		{ "level": 1, "move_id": "quick_attack" },
		{ "level": 1, "move_id": "bite" },
	]
	var lv_marks: Array[int] = [10, 20, 32, 46]
	for i in range(mini(cov.size(), lv_marks.size())):
		var mv_id := str(cov[i])
		if mv_id != sig:
			ls.append({ "level": lv_marks[i], "move_id": mv_id })
	return ls


static func build_species_base_entry(species_id: String) -> Dictionary:
	_ensure_loaded()
	var k := species_id.strip_edges().to_lower()
	if not _entries_by_species.has(k):
		return {}
	var e: Dictionary = _entries_by_species[k] as Dictionary
	var std_abs := get_standard_abilities(k)
	var ha := get_hidden_ability(k)
	var is_evo := bool(e.get("is_evolution", false))
	var sig := str(e.get("move", "quick_attack"))
	var ls := get_learnset_for_species(k)
	var idx_pos := maxi(0, _all_ids.find(k))
	return {
		"species_id": k,
		"dex_id": 190 + idx_pos,
		"display_name": str(e.get("display_name", k.capitalize())),
		"types": (e.get("types", ["Normal"]) as Array).duplicate(),
		"base_stats": (e.get("base_stats", {}) as Dictionary).duplicate(true),
		"abilities": std_abs,
		"ability": std_abs[0] if not std_abs.is_empty() else "adaptability",
		"ability_id": std_abs[0] if not std_abs.is_empty() else "adaptability",
		"hidden_ability": ha,
		"signature_move": sig,
		"learnset": ls,
		"is_ambree_line": true,
		"is_legendary": false,
		"is_mythical": false,
		"era_tag": "Amber Lineage",
		"habitat": "Fernhollow & Kindle Isles",
		"sprite_path": "res://assets/sprites/cutouts/%s.png" % k,
		"blurb": str(e.get("blurb", "")),
		"lore": str(e.get("blurb", "")),
		"catch_rate": 45,
		"base_exp": 184 if is_evo else 65,
	}
