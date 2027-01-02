extends Node

## Chrono-Rift & Ultra Beast Manager (res://autoload/chrono_rift_manager.gd).
##
## Central runtime manager for:
##   1. All 11 Ultra Beasts (res://data/ultra_beasts.json) cycling through Worldhearth
##      Observatory's Post-Game Ultra Rift breaches with Beast Boost & Beast Orb support.
##   2. All 40 remaining mainline Legendaries & Sub-Legendaries (res://data/chrono_rift_legendaries.json)
##      grouped into 4 elemental rift tiers accessible via Obsidian Ossuary's Chrono-Rift Archway.

signal ultra_beast_encounter_prepared(species_id: String, battle_context: Dictionary)
signal chrono_rift_encounter_prepared(species_id: String, tier_id: String, battle_context: Dictionary)
signal rift_legendary_caught(species_id: String)

const ULTRA_BEASTS_JSON := "res://data/ultra_beasts.json"
const CHRONO_RIFT_JSON := "res://data/chrono_rift_legendaries.json"
const CANON_DOMAINS_JSON := "res://data/legendary_canon_domains.json"

const CANON_DOMAIN_EXCLUDED_IDS: PackedStringArray = [
	# Non-legendary regular/static encounters (already have dedicated overworld spawns)
	"rotom",
	"dragonite",
	# PokéAPI default-form aliases (base forms already appear in Chrono-Rift tiers)
	"keldeo_ordinary",
	"thundurus_incarnate",
	"tornadus_incarnate",
	"landorus_incarnate",
	"enamorus_incarnate",
	"shaymin_land",
	"urshifu_single_strike",
	"zygarde_50",
	# Original Amber Epoch & Story Fossil Legendaries (dedicated overworld shrines & roamer radar)
	"accordia",
	"aetherwing",
	"ambrix",
	"bronzolith",
	"chicxulux",
	"conduit_fossil",
	"extinction_fossil",
	"fulguiraptor",
	"glaciopleur",
	"ignition_fossil",
	"kretaclaw",
	"mireloth",
	"ochregeist",
	"pyrotitan",
	"sylvasaur",
	"zephyrodon",
]

var _ub_by_id: Dictionary = {}
var _ub_order: Array[String] = []
var _tiers: Array[Dictionary] = []
var _tiers_by_id: Dictionary = {}
var _rift_tiers: Dictionary = {} # tier_id -> Array[Dictionary] of raw tier entries
var _rift_by_species: Dictionary = {}
var _canon_domains_by_id: Dictionary = {}
var _loaded: bool = false
var _ub_cycle_cursor: int = 0


func _ready() -> void:
	reload_data()
	if GameState != null and GameState.has_signal("paleodex_updated"):
		if not GameState.paleodex_updated.is_connected(_on_paleodex_updated):
			GameState.paleodex_updated.connect(_on_paleodex_updated)


func reload_data() -> void:
	_ub_by_id.clear()
	_ub_order.clear()
	_tiers.clear()
	_tiers_by_id.clear()
	_rift_tiers.clear()
	_rift_by_species.clear()

	if FileAccess.file_exists(ULTRA_BEASTS_JSON):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ULTRA_BEASTS_JSON))
		if parsed is Dictionary:
			for raw_ub in ((parsed as Dictionary).get("ultra_beasts", []) as Array):
				if not (raw_ub is Dictionary):
					continue
				var ub := (raw_ub as Dictionary).duplicate(true)
				var sp := str(ub.get("species_id", "")).strip_edges().to_lower()
				if sp.is_empty():
					continue
				ub["species_id"] = sp
				ub["is_ultra_beast"] = true
				_ub_by_id[sp] = ub
				_ub_order.append(sp)

	if FileAccess.file_exists(CHRONO_RIFT_JSON):
		var parsed2: Variant = JSON.parse_string(FileAccess.get_file_as_string(CHRONO_RIFT_JSON))
		if parsed2 is Dictionary:
			for raw_t in ((parsed2 as Dictionary).get("tiers", []) as Array):
				if not (raw_t is Dictionary):
					continue
				var t := (raw_t as Dictionary).duplicate(true)
				var tid := str(t.get("tier_id", "")).strip_edges().to_lower()
				if tid.is_empty():
					continue
				t["tier_id"] = tid
				var clean_entries: Array[Dictionary] = []
				for raw_e in (t.get("entries", []) as Array):
					if not (raw_e is Dictionary):
						continue
					var e := (raw_e as Dictionary).duplicate(true)
					var sp := str(e.get("species_id", "")).strip_edges().to_lower()
					if sp.is_empty():
						continue
					e["species_id"] = sp
					e["tier_id"] = tid
					e["arena_theme"] = str(e.get("arena_theme", t.get("arena_theme", "obsidian_peak")))
					e["battle_bgm"] = str(e.get("battle_bgm", t.get("battle_bgm", "bgm_battle_legendary_temporal")))
					clean_entries.append(e)
					_rift_by_species[sp] = e
				t["entries"] = clean_entries
				_tiers.append(t)
				_tiers_by_id[tid] = t
				_rift_tiers[tid] = clean_entries

	# 6th Tier ("canon_domains_rift"): Auto-populated from res://data/legendary_canon_domains.json
	# so EVERY Wave 2-5 Legendary, Mythical, Ultra Beast & Paradox pocket domain is live-playable!
	_canon_domains_by_id.clear()
	if FileAccess.file_exists(CANON_DOMAINS_JSON):
		var parsed_cd: Variant = JSON.parse_string(FileAccess.get_file_as_string(CANON_DOMAINS_JSON))
		if parsed_cd is Dictionary:
			var cd_dict := parsed_cd as Dictionary
			var cd_keys: Array = cd_dict.keys()
			cd_keys.sort()
			var domain_entries: Array[Dictionary] = []
			for raw_k in cd_keys:
				var sp := str(raw_k).strip_edges().to_lower()
				if sp.is_empty():
					continue
				var bp_v: Variant = cd_dict[raw_k]
				if not (bp_v is Dictionary):
					continue
				var bp := bp_v as Dictionary
				_canon_domains_by_id[sp] = bp.duplicate(true)
				if _rift_by_species.has(sp) or CANON_DOMAIN_EXCLUDED_IDS.has(sp) or ElementalRegiDB.is_elemental_regi(sp):
					continue
				var d_name := sp.replace("_", " ").capitalize()
				var d_types: Array = ["Psychic"]
				if GameState != null:
					PortedDexLoader.ensure_loaded()
					if GameState.has_species(sp):
						var sdata: Dictionary = GameState.get_species_data(sp)
						if not str(sdata.get("display_name", "")).is_empty():
							d_name = str(sdata["display_name"])
						if sdata.get("types") is Array and not (sdata["types"] as Array).is_empty():
							d_types = (sdata["types"] as Array).duplicate()
				var audio_d: Dictionary = (bp.get("audio", {}) as Dictionary) if (bp.get("audio") is Dictionary) else {}
				var e := {
					"species_id": sp,
					"display_name": d_name,
					"tier_id": "canon_domains_rift",
					"level": 75,
					"types": d_types,
					"ability_id": "pressure",
					"arena_theme": str(bp.get("battle_habitat", "obsidian_peak")),
					"battle_bgm": str(audio_d.get("battle_bgm", "legendary_battle_default")),
					"domain_name": str(bp.get("domain_name", "Canon Legendary Domain")),
					"enter_canon_domain": true,
					"bonus_shiny_rolls": 2,
				}
				domain_entries.append(e)
				_rift_by_species[sp] = e
			var cd_tier := {
				"tier_id": "canon_domains_rift",
				"display_name": "CANON LEGENDARY DOMAINS",
				"short_name": "DOMAINS",
				"subtitle": "Step directly into 1-for-1 HD-2D Legendary & Mythical sanctuaries.",
				"accent_color": "#FFE278",
				"arena_theme": "obsidian_peak",
				"battle_bgm": "legendary_battle_default",
				"entries": domain_entries,
			}
			_tiers.append(cd_tier)
			_tiers_by_id["canon_domains_rift"] = cd_tier
			_rift_tiers["canon_domains_rift"] = domain_entries
	_loaded = true


func has_canon_domain(species_id: String) -> bool:
	if not _loaded:
		reload_data()
	return _canon_domains_by_id.has(species_id.strip_edges().to_lower())


func get_canon_domain_blueprint(species_id: String) -> Dictionary:
	if not _loaded:
		reload_data()
	var sp := species_id.strip_edges().to_lower()
	return (_canon_domains_by_id[sp] as Dictionary).duplicate(true) if _canon_domains_by_id.has(sp) else {}


func _has_valid_ported_sprite(species_id: String) -> bool:
	var sid := species_id.strip_edges().to_lower()
	if sid.is_empty():
		return false
	var path: String = SpriteRegistry.get_battle_sprite_path(sid)
	return not path.is_empty() and ResourceLoader.exists(path)


func has_valid_ported_sprite(species_id: String) -> bool:
	return _has_valid_ported_sprite(species_id)


func is_rift_entry_unlocked(entry: Dictionary) -> bool:
	## Evaluates optional `unlock_requirements` on apex Chrono-Rift encounters (e.g. Arceus).
	var reqs: Variant = entry.get("unlock_requirements", [])
	if not (reqs is Array) or (reqs as Array).is_empty():
		return true
	if GameState == null:
		return false
	for raw_req in (reqs as Array):
		var req := str(raw_req).strip_edges().to_lower()
		match req:
			"all_10_accord_seals":
				var seals: int = maxi(
					GameState.get_accord_fusion_seal_count() if GameState.has_method("get_accord_fusion_seal_count") else 0,
					GameState.get_cleared_triple_boss_count() if GameState.has_method("get_cleared_triple_boss_count") else 0
				)
				if seals < 10:
					return false
			"fractured_sky_complete":
				if int(GameState.side_story_progress.get("fractured_sky", 0)) < 4:
					return false
			"echoes_of_the_accord_complete":
				if int(GameState.side_story_progress.get("echoes_of_the_accord", 0)) < 4:
					return false
			_:
				if not req.is_empty() and not bool(GameState.get_flag(req, false)):
					return false
	return true


# Filters Chrono-Rift tiers so unported Gen 8/9 species stay hidden in ChronoRiftUI.tscn
func get_available_rift_species(tier_id: String, emit_warnings: bool = true) -> Array[Dictionary]:
	if not _loaded:
		reload_data()
	var tid := tier_id.strip_edges().to_lower()
	var valid_entries: Array[Dictionary] = []
	for raw_entry in (_rift_tiers.get(tid, []) as Array):
		if not (raw_entry is Dictionary):
			continue
		var entry := (raw_entry as Dictionary).duplicate(true)
		var sid: String = str(entry.get("species_id", "")).strip_edges().to_lower()
		if _has_valid_ported_sprite(sid):
			entry["is_caught"] = is_rift_legendary_caught(sid)
			entry["is_unlocked"] = is_rift_entry_unlocked(entry)
			valid_entries.append(entry)
		elif emit_warnings:
			push_warning("[ChronoRiftManager] Hiding '%s' — no ported battle sprite found." % sid)
	return valid_entries


# Reusable filter for Worldhearth Descent / Rimwatch Ascent Paradox wild & static spawns
func filter_paradox_encounters(encounter_table: Array[Dictionary], emit_warnings: bool = true) -> Array[Dictionary]:
	var valid_table: Array[Dictionary] = []
	for entry in encounter_table:
		var sid: String = str(entry.get("species_id", "")).strip_edges().to_lower()
		if _has_valid_ported_sprite(sid):
			valid_table.append(entry.duplicate(true))
		elif emit_warnings:
			push_warning("[ChronoRiftManager] Skipping Paradox spawn '%s' — missing sprite." % sid)
	return valid_table


func _on_paleodex_updated(species_id: String, entry: Dictionary) -> void:
	var sp := species_id.strip_edges().to_lower()
	if bool(entry.get("caught", false)) and (_rift_by_species.has(sp) or _ub_by_id.has(sp)):
		mark_rift_legendary_caught(sp, false)


# ==============================================================================
# ULTRA BEASTS API
# ==============================================================================

func is_ultra_beast(species_id: String) -> bool:
	if not _loaded:
		reload_data()
	return _ub_by_id.has(species_id.strip_edges().to_lower())


func get_all_ultra_beast_ids() -> Array[String]:
	if not _loaded:
		reload_data()
	return _ub_order.duplicate()


func get_ultra_beast_def(species_id: String) -> Dictionary:
	if not _loaded:
		reload_data()
	var sp := species_id.strip_edges().to_lower()
	if _ub_by_id.has(sp):
		return (_ub_by_id[sp] as Dictionary).duplicate(true)
	return {}


func is_ultra_beast_caught(species_id: String) -> bool:
	var sp := species_id.strip_edges().to_lower()
	if GameState == null:
		return false
	return GameState.is_species_caught(sp) or bool(GameState.chrono_rift_caught.get(sp, false))


func get_uncaught_ultra_beasts() -> Array[String]:
	if not _loaded:
		reload_data()
	var out: Array[String] = []
	for sp in _ub_order:
		if _has_valid_ported_sprite(sp) and not is_ultra_beast_caught(sp):
			out.append(sp)
	return out


func get_next_uncaught_ultra_beast(advance_cursor: bool = true) -> String:
	if not _loaded:
		reload_data()
	var uncaught := get_uncaught_ultra_beasts()
	var ported_pool: Array[String] = []
	for sp in _ub_order:
		if _has_valid_ported_sprite(sp):
			ported_pool.append(sp)
	var pool: Array[String] = uncaught if not uncaught.is_empty() else (ported_pool if not ported_pool.is_empty() else _ub_order)
	if pool.is_empty():
		return "nihilego"
	var chosen := pool[posmod(_ub_cycle_cursor, pool.size())]
	if advance_cursor:
		_ub_cycle_cursor = posmod(_ub_cycle_cursor + 1, maxi(1, pool.size()))
	return chosen


func build_ultra_beast_battle_context(species_id: String = "", level_override: int = 70) -> Dictionary:
	if not _loaded:
		reload_data()
	var sp := species_id.strip_edges().to_lower()
	if sp.is_empty() or not _ub_by_id.has(sp):
		sp = get_next_uncaught_ultra_beast(true)
	var def: Dictionary = _ub_by_id.get(sp, {}) as Dictionary
	var lv := maxi(1, level_override)
	var enc := GameState.create_creature(sp, lv) if GameState != null else {}
	enc["species_id"] = sp
	enc["display_name"] = str(def.get("display_name", sp.capitalize()))
	enc["level"] = lv
	enc["is_ultra_beast"] = true
	enc["ability"] = "beast_boost"
	enc["ability_id"] = "beast_boost"
	if def.get("moves") is Array and not (def["moves"] as Array).is_empty():
		enc["moves"] = (def["moves"] as Array).duplicate()
	if def.get("types") is Array:
		enc["types"] = (def["types"] as Array).duplicate()
	var ub_shiny_locked: bool = bool(def.get("shiny_locked", false))
	var ub_bonus_rolls: int = int(def.get("bonus_shiny_rolls", 1))
	enc["shiny_locked"] = ub_shiny_locked
	enc["bonus_shiny_rolls"] = ub_bonus_rolls
	if not def.has("is_shiny"):
		enc.erase("is_shiny")

	var ctx := {
		"mode": "wild",
		"is_legendary": true,
		"is_legendary_encounter": true,
		"is_ultra_beast": true,
		"shiny_locked": ub_shiny_locked,
		"bonus_shiny_rolls": ub_bonus_rolls,
		"rift_source": "ultra_rift",
		"codename": str(def.get("codename", "ULTRA BEAST")),
		"enemy_species_id": sp,
		"enemy_level": lv,
		"encounter": enc,
		"habitat_id": "obsidian_peak",
		"arena_theme": "obsidian_peak",
		"battle_bgm": "bgm_battle_legendary_psychic",
		"no_intro": true,
	}
	var venue := preload("res://scripts/hd2d/battle_venue.gd")
	ctx.field_effect_id = venue.domain_field(venue.observatory_trail(sp))
	ultra_beast_encounter_prepared.emit(sp, ctx.duplicate(true))
	return ctx


# ==============================================================================
# CHRONO-RIFT 4-TIER LEGENDARY PORTAL API
# ==============================================================================

func get_rift_tiers() -> Array[Dictionary]:
	if not _loaded:
		reload_data()
	var out: Array[Dictionary] = []
	for t in _tiers:
		out.append(t.duplicate(true))
	return out


func get_rift_tier(tier_id: String) -> Dictionary:
	if not _loaded:
		reload_data()
	var tid := tier_id.strip_edges().to_lower()
	if _tiers_by_id.has(tid):
		return (_tiers_by_id[tid] as Dictionary).duplicate(true)
	return {}


func get_tier_legendaries(tier_id: String) -> Array[Dictionary]:
	var t := get_rift_tier(tier_id)
	var out: Array[Dictionary] = []
	for raw_e in (t.get("entries", []) as Array):
		if raw_e is Dictionary:
			var d := (raw_e as Dictionary).duplicate(true)
			d["is_caught"] = is_rift_legendary_caught(str(d.get("species_id", "")))
			out.append(d)
	return out


func get_all_rift_legendaries() -> Array[Dictionary]:
	if not _loaded:
		reload_data()
	var out: Array[Dictionary] = []
	for t in _tiers:
		for raw_e in (t.get("entries", []) as Array):
			if raw_e is Dictionary:
				var d := (raw_e as Dictionary).duplicate(true)
				d["is_caught"] = is_rift_legendary_caught(str(d.get("species_id", "")))
				out.append(d)
	return out


# The field guide indexes forms independently. A caught alternate form must
# never turn a first encounter with the base entry into an uncatchable rematch.
func is_rift_legendary_caught(species_id: String) -> bool:
	var sp := species_id.strip_edges().to_lower()
	if GameState == null or sp.is_empty():
		return false
	return GameState.is_species_caught(sp) or bool(GameState.chrono_rift_caught.get(sp, false))


func mark_rift_legendary_caught(species_id: String, auto_save: bool = false) -> void:
	var sp := species_id.strip_edges().to_lower()
	if GameState == null or sp.is_empty():
		return
	if not bool(GameState.chrono_rift_caught.get(sp, false)):
		GameState.chrono_rift_caught[sp] = true
		rift_legendary_caught.emit(sp)
		if auto_save:
			GameState.save_game()


func get_uncaught_count_in_tier(tier_id: String) -> int:
	var cnt := 0
	for e in get_available_rift_species(tier_id, false):
		if not bool(e.get("is_caught", false)):
			cnt += 1
	return cnt


func get_total_rift_counts() -> Dictionary:
	if not _loaded:
		reload_data()
	var total := 0
	var caught := 0
	for t in _tiers:
		var tid := str(t.get("tier_id", ""))
		for e in get_available_rift_species(tid, false):
			total += 1
			if bool(e.get("is_caught", false)):
				caught += 1
	return { "caught": caught, "total": total, "remaining": total - caught }


func is_postgame_unlocked() -> bool:
	if GameState == null:
		return false
	return bool(GameState.get_flag("champion_defeated", false)) \
		or bool(GameState.get_flag("postgame_unlocked", false)) \
		or bool(GameState.get_flag("worldhearth_summit_cleared", false))


func build_rift_battle_context(species_id: String, tier_id_override: String = "") -> Dictionary:
	if not _loaded:
		reload_data()
	var sp := species_id.strip_edges().to_lower()
	var def: Dictionary = _rift_by_species.get(sp, {}) as Dictionary
	if def.is_empty():
		return {}
	var tid := tier_id_override if not tier_id_override.is_empty() else str(def.get("tier_id", "tectonic_rift"))
	var lv := maxi(1, int(def.get("level", 72)))
	var enc := GameState.create_creature(sp, lv) if GameState != null else {}
	enc["species_id"] = sp
	enc["display_name"] = str(def.get("display_name", sp.capitalize()))
	enc["level"] = lv
	var is_sh := bool(def.get("is_shadow", false)) or ExclusiveAnomaliesDB.is_shadow_species(sp)
	enc["is_legendary"] = true
	enc["is_shadow"] = is_sh
	var ab_id := str(def.get("ability_id", def.get("ability", "pressure")))
	enc["ability"] = ab_id
	enc["ability_id"] = ab_id
	var move_list: Variant = def.get("moves", def.get("moveset", []))
	if move_list is Array and not (move_list as Array).is_empty():
		enc["moves"] = (move_list as Array).duplicate()
	if def.get("types") is Array:
		enc["types"] = (def["types"] as Array).duplicate()
	var rift_shiny_locked: bool = bool(def.get("shiny_locked", false))
	var rift_bonus_rolls: int = int(def.get("bonus_shiny_rolls", 1))
	enc["shiny_locked"] = rift_shiny_locked
	enc["bonus_shiny_rolls"] = rift_bonus_rolls
	if not def.has("is_shiny"):
		enc.erase("is_shiny")

	var already_caught := is_rift_legendary_caught(sp)
	var ctx := {
		"mode": "wild",
		"is_legendary": true,
		"is_legendary_encounter": true,
		"is_boss": bool(def.get("is_boss", false)) or (tid == "corrupted_rift"),
		"is_shadow": is_sh,
		"already_caught_rematch": already_caught,
		"uncatchable": already_caught,
		"shiny_locked": rift_shiny_locked,
		"bonus_shiny_rolls": rift_bonus_rolls,
		"is_corrupted_rift": (tid == "corrupted_rift"),
		"enter_canon_domain": (tid != "corrupted_rift") and (bool(def.get("enter_canon_domain", false)) or has_canon_domain(sp)),
		"canon_domain_name": str(def.get("domain_name", (_canon_domains_by_id.get(sp, {}) as Dictionary).get("domain_name", ""))),
		"rift_source": "chrono_rift",
		"rift_tier_id": tid,
		"enemy_species_id": sp,
		"enemy_level": lv,
		"encounter": enc,
		"habitat_id": _map_rift_habitat(str(def.get("arena_theme", "obsidian_peak"))),
		"arena_theme": _map_rift_habitat(str(def.get("arena_theme", "obsidian_peak"))),
		"battle_bgm": str(def.get("battle_bgm", "bgm_battle_legendary_temporal")),
		"no_intro": true,
	}
	# The corrupted tier goes straight from the trail to combat. Supply the
	# domain details normally set when leaving the overworld encounter room.
	if tid == "corrupted_rift":
		var domain := get_canon_domain_blueprint(sp)
		var trail := str(domain.get("trail", ""))
		if not trail.is_empty():
			ctx.canon_domain_species = sp
			ctx.domain_trail = trail
			ctx.weather = GameState.Weather.NONE
			ctx.overworld_weather = "clear"
			ctx.habitat_id = domain.get("battle_habitat", ctx.habitat_id)
			ctx.field_effect_id = preload("res://scripts/hd2d/battle_venue.gd").domain_field(trail)
	chrono_rift_encounter_prepared.emit(sp, tid, ctx.duplicate(true))
	return ctx


func _map_rift_habitat(raw_theme: String) -> String:
	match raw_theme.strip_edges().to_lower():
		"volcanic_cavern", "basalt_caldera":
			return "basalt_caldera"
		"sunlit_canopy", "fernwood_canopy", "forest_shrine":
			return "sunlit_canopy"
		"tideglass_coast", "abyssal_trench":
			return "amber_marsh"
		_:
			return "obsidian_peak"
