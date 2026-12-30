class_name AmbreeEvolutionDB
extends RefCounted

## Single Source of Truth for Amber Epoch's Ancestor Pokémon (#494 Ambree) & All 18 Evolutions:
##   - Base Species: `ambree` (#494, Ancestor Pokémon, Normal / Amber, Adaptability, 325 BST)
##   - 6 Item Evolutions (Stones / Prehistoric Fossils / Cores — also resonant with matching Plates)
##   - 6 LevelWithItem Evolutions (Level 30 + Held Type Item — also resonant with matching Plates)
##   - 4 Time / Location Evolutions (Sky Reach Day, Astrolabe Tower, Night + Spell Tag, Night Lunar Chasm)
##   - 1 Friendship + Fairy Move Evolution (Sylphbreon)
##   - 1 Special Evolution (Primebreon — Amber Core Awakening at Worldhearth, plus >=220 Friendship fallback)
##   - All 17 Arceus Elemental Plates remain supported non-consumingly for backward compatibility.
## Loaded dynamically from res://data/ambree_evolutions.json.

const DATA_PATH: String = "res://data/ambree_evolutions.json"
const BASE_SPECIES_ID: String = "ambree"
const NATIONAL_DEX_ID: int = 494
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

const NON_CONSUMING_RESONANCE_ITEMS: Array[String] = [
	"molten_core",
	"cryo_shard",
	"storm_glass_prism",
	"amber_core",
	"prime_amber",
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
static var _dex_494_schema: Dictionary = {}
static var _base: Dictionary = {}
static var _evos_by_trigger: Dictionary = {}
static var _entries_by_species: Dictionary = {}
static var _direct_item_to_trigger: Dictionary = {}
static var _held_item_to_trigger: Dictionary = {}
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
	_dex_494_schema.clear()
	_base.clear()
	_evos_by_trigger.clear()
	_entries_by_species.clear()
	_direct_item_to_trigger.clear()
	_held_item_to_trigger.clear()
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
	if root.get("494") is Dictionary:
		_dex_494_schema = (root["494"] as Dictionary).duplicate(true)

	# 1. Base species: Ambree (#494 Ancestor Pokémon — Normal / Amber)
	var b_raw: Dictionary = root.get("base", {}) as Dictionary
	var b_id := str(b_raw.get("species_id", BASE_SPECIES_ID)).strip_edges().to_lower()
	var b_types: Array[String] = []
	var raw_types: Variant = b_raw.get("types", _dex_494_schema.get("type", ["Normal", "Amber"]))
	if raw_types is Array and not (raw_types as Array).is_empty():
		for t_any in (raw_types as Array):
			var ts := str(t_any).strip_edges().capitalize()
			if not ts.is_empty() and not b_types.has(ts):
				b_types.append(ts)
	if b_types.is_empty():
		b_types = [str(b_raw.get("type", "normal")).strip_edges().to_lower().capitalize()]
	var b_ab := str(b_raw.get("ability", "adaptability")).strip_edges().to_lower()
	var b_species_title := str(b_raw.get("species", _dex_494_schema.get("species", "Ancestor Pokémon")))
	_base = {
		"dex_id": int(b_raw.get("dex_id", NATIONAL_DEX_ID)),
		"species_id": b_id,
		"display_name": str(b_raw.get("display_name", _dex_494_schema.get("name", "Ambree"))),
		"species": b_species_title,
		"type_lower": b_types[0].to_lower(),
		"types": b_types,
		"base_form": bool(b_raw.get("base_form", true)),
		"ability": b_ab,
		"base_stats": _normalize_stats(b_raw.get("base_stats", {}) as Dictionary),
		"palette": ["#8A4B08", "#F4A236", "#FFF6C4"],
		"move": "quick_attack",
		"trigger": "",
		"method": "",
		"condition": "",
		"is_evolution": false,
		"blurb": "The Ancestor Pokémon — an amber-crested prehistoric dinosaur hatchling whose unstable fossil resonance branches into 18 dinosaur lineages via stones, held relics, time, friendship, and Worldhearth's Amber Core.",
	}
	_entries_by_species[b_id] = _base
	_all_ids.append(b_id)

	# 2. All 18 Evolutions (Item, LevelWithItem, Time, Friendship, Special + Plate Resonance)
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
		var method_str := str(raw_entry.get("method", "Item" if trig != "friendship" else "Special")).strip_edges()
		var cond_str := str(raw_entry.get("condition", trig.replace("_", " ").capitalize())).strip_edges()
		var min_lv := int(raw_entry.get("min_level", 0))
		var time_req := str(raw_entry.get("time_of_day", "")).strip_edges().to_lower()
		var req_move_type := str(raw_entry.get("requires_move_type", "")).strip_edges().to_lower()
		var req_fr := int(raw_entry.get("requires_friendship", 0))

		var items_arr: Array[String] = []
		for raw_it in (raw_entry.get("items", []) as Array):
			var it_id := str(raw_it).strip_edges().to_lower()
			if not it_id.is_empty() and not items_arr.has(it_id):
				items_arr.append(it_id)
		var zones_arr: Array[String] = []
		for raw_z in (raw_entry.get("zones", []) as Array):
			var zid := str(raw_z).strip_edges().to_lower()
			if not zid.is_empty() and not zones_arr.has(zid):
				zones_arr.append(zid)

		var pal_arr: Array[String] = []
		for hex_v in (raw_entry.get("palette", ["#8A4B08", "#FFBE3B", "#FFF6C4"]) as Array):
			pal_arr.append(str(hex_v))
		var stats_norm := _normalize_stats(raw_entry.get("stats", {}) as Dictionary)
		var blurb := (
			"Ambree's awakened apex form born of Worldhearth's Amber Core, radiating primordial Mesozoic light and Hyper Voice."
			if sid == "primebreon" else
			"Evolved from Ambree (%s). Channels pure %s-type fossil energy into %s." % [
				cond_str,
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
			"method": method_str,
			"condition": cond_str,
			"items": items_arr,
			"min_level": min_lv,
			"time_of_day": time_req,
			"zones": zones_arr,
			"requires_move_type": req_move_type,
			"requires_friendship": req_fr,
			"is_plate_evolution": trig != "friendship",
			"is_evolution": true,
			"blurb": blurb,
		}
		_evos_by_trigger[trig] = entry
		_entries_by_species[sid] = entry
		_all_ids.append(sid)

		if method_str == "Item" or method_str == "Special":
			for it_id in items_arr:
				_direct_item_to_trigger[it_id] = trig
		elif method_str == "LevelWithItem" or (method_str == "Time" and not items_arr.is_empty()):
			for it_id in items_arr:
				_held_item_to_trigger[it_id] = trig


static func get_dex_494_schema() -> Dictionary:
	_ensure_loaded()
	return _dex_494_schema.duplicate(true)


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


static func is_ambree_direct_item(item_id: String) -> bool:
	_ensure_loaded()
	var k := item_id.strip_edges().to_lower()
	return is_ambree_plate(k) or _direct_item_to_trigger.has(k)


static func is_ambree_held_level_item(item_id: String) -> bool:
	_ensure_loaded()
	var k := item_id.strip_edges().to_lower()
	return _held_item_to_trigger.has(k)


static func is_non_consuming_item(item_id: String) -> bool:
	_ensure_loaded()
	var k := item_id.strip_edges().to_lower()
	return is_ambree_plate(k) or NON_CONSUMING_RESONANCE_ITEMS.has(k)


static func get_entry(species_id: String) -> Dictionary:
	_ensure_loaded()
	var k := species_id.strip_edges().to_lower()
	if _entries_by_species.has(k):
		return (_entries_by_species[k] as Dictionary).duplicate(true)
	return {}


static func get_evolution_condition(species_id: String) -> String:
	var e := get_entry(species_id)
	return str(e.get("condition", ""))


static func get_evolution_method(species_id: String) -> String:
	var e := get_entry(species_id)
	return str(e.get("method", ""))


static func get_plate_evolution(plate_item_id: String) -> Dictionary:
	_ensure_loaded()
	var k := plate_item_id.strip_edges().to_lower()
	if k != "friendship" and _evos_by_trigger.has(k):
		return (_evos_by_trigger[k] as Dictionary).duplicate(true)
	return {}


static func get_item_evolution(item_id: String) -> Dictionary:
	## Resolves any direct-use Plate, Evolution Stone, Prehistoric Fossil/Core, or Amber Core!
	_ensure_loaded()
	var k := item_id.strip_edges().to_lower()
	if is_ambree_plate(k):
		return (_evos_by_trigger[k] as Dictionary).duplicate(true)
	if _direct_item_to_trigger.has(k):
		var trig := str(_direct_item_to_trigger[k])
		if _evos_by_trigger.has(trig):
			return (_evos_by_trigger[trig] as Dictionary).duplicate(true)
	return {}


static func get_friendship_evolution() -> Dictionary:
	_ensure_loaded()
	if _evos_by_trigger.has("friendship"):
		return (_evos_by_trigger["friendship"] as Dictionary).duplicate(true)
	return {}


static func member_knows_move_of_type(member: Dictionary, elem_type_lower: String) -> bool:
	var want := elem_type_lower.strip_edges().to_lower()
	if want.is_empty():
		return false
	var mvs: Variant = member.get("moves", [])
	if not (mvs is Array):
		return false
	for raw_mv in (mvs as Array):
		var mid := str(raw_mv).strip_edges().to_lower()
		if mid.is_empty():
			continue
		var mv_obj := MoveDatabase.get_move(mid)
		if mv_obj != null and mv_obj.element_type.strip_edges().to_lower() == want:
			return true
	return false


static func resolve_current_zone_id(context: Dictionary = {}) -> String:
	var ctx_z := str(context.get("zone_id", "")).strip_edges().to_lower()
	if not ctx_z.is_empty():
		return ctx_z
	if GameState != null:
		var gz := str(GameState.current_zone_id).strip_edges().to_lower()
		if not gz.is_empty():
			return gz
	return ""


static func resolve_time_bucket(context: Dictionary = {}) -> String:
	var raw_p := str(context.get("time_phase", "")).strip_edges().to_lower()
	if raw_p.is_empty() and TimeOfDayManager != null:
		raw_p = str(TimeOfDayManager.current_phase).strip_edges().to_lower()
	if raw_p in ["night", "dusk", "midnight"]:
		return "night"
	return "day"


static func _zone_matches(zone_id: String, allowed_zones: Array) -> bool:
	if zone_id.is_empty() or allowed_zones.is_empty():
		return false
	var clean_z := zone_id.strip_edges().to_lower()
	for raw_a in allowed_zones:
		var a := str(raw_a).strip_edges().to_lower()
		if a.is_empty():
			continue
		if clean_z == a or clean_z.contains(a) or a.contains(clean_z):
			return true
	return false


static func is_worldhearth_zone(zone_id: String) -> bool:
	_ensure_loaded()
	if not _evos_by_trigger.has("friendship"):
		return false
	var prime_ev: Dictionary = _evos_by_trigger["friendship"] as Dictionary
	return _zone_matches(zone_id, prime_ev.get("zones", []) as Array)


static func get_evolution_for_member(
	member: Dictionary,
	item_override: String = "",
	context: Dictionary = {}
) -> Dictionary:
	## Resolves the target evolution for an Ambree party member across all 18 canonical paths:
	##  1. Explicit direct item/plate use (`item_override`) -> Plate, Stone/Fossil/Core, or Amber Core
	##  2. Everstone guard (blocks automatic level-up / time / friendship / special evolutions)
	##  3. Held Arceus Elemental Plate -> Plate evolution on level-up
	##  4. Time + Held Item (Night Level 30 + Spell Tag -> Spectbreon)
	##  5. LevelWithItem (Level 30 + Black Belt / Poison Barb / Soft Sand / Silver Powder / Dragon Scale / Metal Coat)
	##  6. Special (Amber Core Awakening at Worldhearth -> Primebreon)
	##  7. Time / Location (Level 30 Astrolabe Tower -> Psibreon; Night Lunar Chasm -> Umbrabreon; Day Sky Reach -> Aerobreon)
	##  8. Friendship + Fairy Move (Friendship >= 220 + Fairy Move -> Sylphbreon)
	##  9. High Friendship Fallback (Friendship >= 220 without Fairy Move -> Primebreon)
	_ensure_loaded()
	var sp := str(member.get("species_id", "")).strip_edges().to_lower()
	if sp != BASE_SPECIES_ID:
		return {}

	var p_ov := item_override.strip_edges().to_lower()
	if not p_ov.is_empty():
		if is_ambree_plate(p_ov):
			var pev := get_plate_evolution(p_ov)
			if not pev.is_empty():
				return _to_evo_descriptor(pev, "plate", p_ov)
		var iev := get_item_evolution(p_ov)
		if not iev.is_empty():
			var t_kind := "special" if str(iev.get("method", "")) == "Special" else "item"
			return _to_evo_descriptor(iev, t_kind, p_ov)
		return {}

	var held := str(member.get("held_item", "")).strip_edges().to_lower()
	if held == "everstone" or held == "amber_anchor":
		return {}

	# 3. Held Arceus Plate (any level — backwards-compatible!)
	if is_ambree_plate(held):
		var h_pev := get_plate_evolution(held)
		if not h_pev.is_empty():
			return _to_evo_descriptor(h_pev, "held_plate", held)

	var lv: int = int(context.get("level", int(member.get("level", 1))))
	var time_bucket := resolve_time_bucket(context)
	var zone_id := resolve_current_zone_id(context)
	var fr := int(member.get("friendship", 70))

	# 4. Night Level 30 + Held Spell Tag -> Spectbreon
	if _held_item_to_trigger.has(held):
		var h_trig := str(_held_item_to_trigger[held])
		var h_entry: Dictionary = _evos_by_trigger.get(h_trig, {}) as Dictionary
		if not h_entry.is_empty():
			var need_lv := int(h_entry.get("min_level", 30))
			var need_time := str(h_entry.get("time_of_day", ""))
			if lv >= need_lv and (need_time.is_empty() or time_bucket == need_time):
				var kind := "time_item" if not need_time.is_empty() else "level_with_item"
				return _to_evo_descriptor(h_entry, kind, held)

	# 5. Special: Amber Core Awakening at Worldhearth -> Primebreon
	var prime_ev := get_friendship_evolution()
	if not prime_ev.is_empty():
		var force_awaken := bool(context.get("amber_core_awakening", false))
		var in_worldhearth := _zone_matches(zone_id, prime_ev.get("zones", []) as Array)
		var has_amber_core := (
			held in ["amber_core", "prime_amber"]
			or (GameState != null and (
				int(GameState.bag.get("amber_core", 0)) > 0
				or int(GameState.bag.get("prime_amber", 0)) > 0
				or bool(GameState.get_flag("act3_worldhearth_stabilized", false))
			))
		)
		if force_awaken or (in_worldhearth and (held in ["amber_core", "prime_amber"] or (lv >= 30 and has_amber_core))):
			return _to_evo_descriptor(prime_ev, "special", "worldhearth_amber_core")

	# 6. Time & Location Evolutions (Level 30+)
	for loc_trig in ["mind_plate", "dread_plate", "sky_plate"]:
		if not _evos_by_trigger.has(loc_trig):
			continue
		var loc_ev: Dictionary = _evos_by_trigger[loc_trig] as Dictionary
		var need_lv := int(loc_ev.get("min_level", 30))
		if lv < need_lv:
			continue
		var need_time := str(loc_ev.get("time_of_day", ""))
		if not need_time.is_empty() and time_bucket != need_time:
			continue
		if _zone_matches(zone_id, loc_ev.get("zones", []) as Array):
			return _to_evo_descriptor(loc_ev, "time_location", loc_trig)

	# 7. High Friendship + Fairy Move -> Sylphbreon
	if fr >= FRIENDSHIP_THRESHOLD and _evos_by_trigger.has("pixie_plate"):
		var sylph_ev: Dictionary = _evos_by_trigger["pixie_plate"] as Dictionary
		var req_mt := str(sylph_ev.get("requires_move_type", "fairy"))
		if member_knows_move_of_type(member, req_mt):
			return _to_evo_descriptor(sylph_ev, "friendship_fairy", "friendship_fairy")

	# 8. High Friendship Fallback (without Fairy Move) -> Primebreon
	if fr >= FRIENDSHIP_THRESHOLD and not prime_ev.is_empty():
		return _to_evo_descriptor(prime_ev, "friendship", "friendship")

	return {}


static func _to_evo_descriptor(ev: Dictionary, trigger_kind: String, trigger_id: String) -> Dictionary:
	return {
		"into": str(ev["species_id"]),
		"display_name": str(ev["display_name"]),
		"level": maxi(1, int(ev.get("min_level", 1))),
		"trigger": trigger_kind,
		"trigger_id": trigger_id,
		"method": str(ev.get("method", "")),
		"condition": str(ev.get("condition", "")),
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
			{ "level": 12, "move_id": "disarming_voice" },
			{ "level": 15, "move_id": "bite" },
			{ "level": 18, "move_id": "focus_energy" },
			{ "level": 21, "move_id": "wish" },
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
		"national_dex_id": NATIONAL_DEX_ID if k == BASE_SPECIES_ID else (NATIONAL_DEX_ID + idx_pos),
		"display_name": str(e.get("display_name", k.capitalize())),
		"species_category": str(e.get("species", "Amber Evolution" if is_evo else "Ancestor Pokémon")),
		"base_form": bool(e.get("base_form", not is_evo)),
		"types": (e.get("types", ["Normal"]) as Array).duplicate(),
		"base_stats": (e.get("base_stats", {}) as Dictionary).duplicate(true),
		"abilities": std_abs,
		"ability": std_abs[0] if not std_abs.is_empty() else "adaptability",
		"ability_id": std_abs[0] if not std_abs.is_empty() else "adaptability",
		"hidden_ability": ha,
		"signature_move": sig,
		"learnset": ls,
		"evolution_method": str(e.get("method", "")),
		"evolution_condition": str(e.get("condition", "")),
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
