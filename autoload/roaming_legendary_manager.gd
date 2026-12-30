extends Node

## Roaming Legendary Manager Autoload (res://autoload/roaming_legendary_manager.gd).
##
## Manages the 9 Kindle Isles Roaming Legendaries (raikou, entei, suicune, latios, latias,
## mew, mesprit, cresselia, fulguiraptor):
##  - Persistent registry in GameState.roaming_legendaries (HP, status, shininess, IVs, route, caught/unlocked)
##  - Route-hopping connected to OverworldManager.route_changed(new_route_id, used_fast_travel):
##      * Normal transition -> move each active uncaught roamer to a random adjacent route
##      * Fast Travel       -> jump each active uncaught roamer to any random route in allowed_routes
##  - Overworld environmental cues (nearest-neighbor particles + carved-bronze notification banner)
##  - 35% wild encounter roll on routes containing an active roamer
##  - Real-time BattleArena escape persistence, route hop on flee, and capture cleanup!

signal roamers_updated
signal roamer_moved(species_id: String, old_route_id: String, new_route_id: String, used_fast_travel: bool)
signal roamer_unlocked(species_id: String, route_id: String)
signal roamer_caught(species_id: String)
signal overworld_cue_triggered(species_id: String, cue_type: String, route_id: String, message: String)
signal roamer_weather_override_applied(species_id: String, weather_preset: String, route_id: String)
signal pinned_roamer_changed(species_id: String)

const DATA_PATH: String = "res://data/roaming_legendaries.json"
const ROAMER_ENCOUNTER_CHANCE: float = 0.35
const ESCAPE_COOLDOWN_SEC: float = 15.0
const ESCAPE_CANCEL_RESET_SEC: float = 18.0
const ESCAPE_TELEGRAPH_SEC: float = 2.5

var _loaded: bool = false
var _roamer_defs: Dictionary = {}       # species_id -> def dict
var _roamer_order: Array[String] = []
var _route_graph: Dictionary = {}       # route_id -> { display_name, short_name, from_id, to_id, adjacent, zone_aliases }
var _alias_to_route: Dictionary = {}    # alias -> canonical route_id
var _cue_layer: CanvasLayer = null
var _cue_tween: Tween = null
var pinned_roamer_id: String = ""
var _last_weather_override_route: String = ""


func _ready() -> void:
	reload_data()
	if OverworldManager != null and OverworldManager.has_signal("route_changed"):
		if not OverworldManager.route_changed.is_connected(on_route_changed):
			OverworldManager.route_changed.connect(on_route_changed)
	if GameState != null:
		if GameState.has_signal("story_flag_changed") and not GameState.story_flag_changed.is_connected(_on_story_flag_changed):
			GameState.story_flag_changed.connect(_on_story_flag_changed)
		if GameState.has_signal("game_loaded") and not GameState.game_loaded.is_connected(_on_game_loaded):
			GameState.game_loaded.connect(_on_game_loaded)
		if GameState.has_signal("paleodex_updated") and not GameState.paleodex_updated.is_connected(_on_paleodex_updated):
			GameState.paleodex_updated.connect(_on_paleodex_updated)
	ensure_initialized()


func _exit_tree() -> void:
	if is_instance_valid(_cue_tween):
		_cue_tween.kill()
		_cue_tween = null
	if is_instance_valid(_cue_layer):
		_cue_layer.queue_free()
		_cue_layer = null


func reload_data() -> bool:
	_loaded = false
	_roamer_defs.clear()
	_roamer_order.clear()
	_route_graph.clear()
	_alias_to_route.clear()

	if not FileAccess.file_exists(DATA_PATH):
		push_error("[RoamingLegendaryManager] Missing %s" % DATA_PATH)
		return false
	var raw := FileAccess.get_file_as_string(DATA_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		push_error("[RoamingLegendaryManager] Invalid JSON root in %s" % DATA_PATH)
		return false
	var root := parsed as Dictionary

	var rg_v: Variant = root.get("route_graph", {})
	if rg_v is Dictionary:
		for raw_rk in (rg_v as Dictionary).keys():
			var rk := str(raw_rk).strip_edges().to_lower()
			var r_v: Variant = (rg_v as Dictionary)[raw_rk]
			if not (r_v is Dictionary):
				continue
			var rd := (r_v as Dictionary).duplicate(true)
			rd["route_id"] = rk
			_route_graph[rk] = rd
			_alias_to_route[rk] = rk
			for raw_al in (rd.get("zone_aliases", []) as Array):
				var al := str(raw_al).strip_edges().to_lower()
				if not al.is_empty():
					_alias_to_route[al] = rk

	var roamers_v: Variant = root.get("roamers", [])
	if roamers_v is Array:
		for raw_r in (roamers_v as Array):
			if not (raw_r is Dictionary):
				continue
			var d := (raw_r as Dictionary).duplicate(true)
			var sp := str(d.get("species_id", "")).strip_edges().to_lower()
			if sp.is_empty():
				continue
			d["species_id"] = sp
			d["level"] = maxi(1, int(d.get("level", 50)))
			_roamer_defs[sp] = d
			_roamer_order.append(sp)

	_loaded = true
	return true


func ensure_initialized() -> void:
	if not _loaded:
		reload_data()
	if GameState == null:
		return
	for sp in _roamer_order:
		if not GameState.roaming_legendaries.has(sp):
			GameState.roaming_legendaries[sp] = _create_default_roamer_state(sp)
		else:
			_normalize_existing_state(sp)
	sync_unlocks_from_flags(false)


func _create_default_roamer_state(species_id: String) -> Dictionary:
	var def: Dictionary = _roamer_defs.get(species_id, {}) as Dictionary
	var lv: int = maxi(1, int(def.get("level", 50)))
	var allowed: Array = def.get("allowed_routes", ["route_1"]) as Array
	var init_route := str(allowed[randi() % allowed.size()]) if not allowed.is_empty() else "route_1"

	var max_hp_val: int = 160
	var ivs_dict: Dictionary = { "hp": 31, "atk": 31, "def": 31, "sp_atk": 31, "sp_def": 31, "spd": 31 }
	if GameState != null and GameState.has_species(species_id):
		var c := GameState.create_creature(species_id, lv)
		max_hp_val = maxi(40, int(c.get("max_hp", 160)))
		if c.get("ivs") is Dictionary:
			ivs_dict = (c["ivs"] as Dictionary).duplicate(true)
	else:
		# Guaranteed 3x31 Legendary IVs fallback
		ivs_dict = {
			"hp": 31,
			"atk": randi_range(20, 31),
			"def": randi_range(20, 31),
			"sp_atk": 31,
			"sp_def": randi_range(20, 31),
			"spd": 31,
		}

	var is_sh := false
	if GameState != null:
		is_sh = GameState.roll_legendary_shiny(species_id, 0)

	return {
		"species_id": species_id,
		"current_route_id": init_route,
		"level": lv,
		"current_hp": max_hp_val,
		"max_hp": max_hp_val,
		"status_id": "",
		"is_shiny": is_sh,
		"ivs": ivs_dict,
		"is_caught": false,
		"is_unlocked": false,
		"has_been_seen": false,
	}


func _normalize_existing_state(species_id: String) -> void:
	if GameState == null or not GameState.roaming_legendaries.has(species_id):
		return
	var st_v: Variant = GameState.roaming_legendaries[species_id]
	if not (st_v is Dictionary):
		GameState.roaming_legendaries[species_id] = _create_default_roamer_state(species_id)
		return
	var st := st_v as Dictionary
	var def: Dictionary = _roamer_defs.get(species_id, {}) as Dictionary
	st["species_id"] = species_id
	if not st.has("level") or int(st["level"]) <= 0:
		st["level"] = maxi(1, int(def.get("level", 50)))
	if not st.has("max_hp") or int(st["max_hp"]) <= 0:
		var c := GameState.create_creature(species_id, int(st["level"]))
		st["max_hp"] = maxi(40, int(c.get("max_hp", 160)))
	if not st.has("current_hp"):
		st["current_hp"] = int(st["max_hp"])
	st["current_hp"] = clampi(int(st["current_hp"]), 1, maxi(1, int(st["max_hp"])))
	if not st.has("status_id"):
		st["status_id"] = ""
	if not st.has("is_shiny"):
		st["is_shiny"] = false
	if not (st.get("ivs", null) is Dictionary):
		st["ivs"] = { "hp": 31, "atk": 31, "def": 31, "sp_atk": 31, "sp_def": 31, "spd": 31 }
	if not st.has("is_caught"):
		st["is_caught"] = false
	if GameState != null and GameState.is_species_caught(species_id):
		st["is_caught"] = true
		st["current_route_id"] = ""
	if species_id == "fulguiraptor" and GameState != null and GameState.roaming_fulguiraptor_caught:
		st["is_caught"] = true
		st["current_route_id"] = ""
	if not st.has("is_unlocked"):
		st["is_unlocked"] = false
	if not st.has("has_been_seen"):
		st["has_been_seen"] = false
	var allowed: Array = def.get("allowed_routes", []) as Array
	var cur_r := str(st.get("current_route_id", "")).strip_edges().to_lower()
	if not bool(st["is_caught"]) and (cur_r.is_empty() or (not allowed.is_empty() and not allowed.has(cur_r))):
		st["current_route_id"] = str(allowed[0]) if not allowed.is_empty() else "route_1"


func _on_story_flag_changed(_key: String, _value: Variant) -> void:
	sync_unlocks_from_flags(false)


func _on_game_loaded(_path: String) -> void:
	ensure_initialized()
	roamers_updated.emit()


func _on_paleodex_updated(species_id: String, entry: Dictionary) -> void:
	var sp := species_id.strip_edges().to_lower()
	if bool(entry.get("caught", false)) and _roamer_defs.has(sp):
		mark_roamer_caught(sp, false)


func sync_unlocks_from_flags(emit_updates: bool = true) -> int:
	if not _loaded:
		reload_data()
	if GameState == null:
		return 0
	var newly_unlocked := 0
	for sp in _roamer_order:
		if not GameState.roaming_legendaries.has(sp):
			GameState.roaming_legendaries[sp] = _create_default_roamer_state(sp)
		var st: Dictionary = GameState.roaming_legendaries[sp] as Dictionary
		if bool(st.get("is_unlocked", false)) or bool(st.get("is_caught", false)):
			continue
		var def: Dictionary = _roamer_defs[sp] as Dictionary
		var flag_name := str(def.get("unlock_flag", "")).strip_edges()
		var unlocked_by_flag := not flag_name.is_empty() and bool(GameState.get_flag(flag_name, false))
		if not unlocked_by_flag and flag_name == "geyserwind_hall_cleared":
			unlocked_by_flag = bool(GameState.get_flag("champion_defeated", false)) or bool(GameState.get_flag("worldhearth_summit_cleared", false))
		if unlocked_by_flag:
			st["is_unlocked"] = true
			newly_unlocked += 1
			roamer_unlocked.emit(sp, str(st.get("current_route_id", "")))
	if newly_unlocked > 0 and emit_updates:
		roamers_updated.emit()
	return newly_unlocked


func unlock_roamer(species_id: String, force_shiny: bool = false, start_route_override: String = "", auto_save: bool = false) -> Dictionary:
	ensure_initialized()
	var sp := species_id.strip_edges().to_lower()
	if GameState == null or not _roamer_defs.has(sp):
		return {}
	var st: Dictionary = GameState.roaming_legendaries[sp] as Dictionary
	var def: Dictionary = _roamer_defs[sp] as Dictionary
	st["is_unlocked"] = true
	st["is_caught"] = false
	if force_shiny:
		st["is_shiny"] = true
	var allowed: Array = def.get("allowed_routes", []) as Array
	var clean_r := canonicalize_route_id(start_route_override)
	if not clean_r.is_empty() and (allowed.is_empty() or allowed.has(clean_r)):
		st["current_route_id"] = clean_r
	elif str(st.get("current_route_id", "")).is_empty() and not allowed.is_empty():
		st["current_route_id"] = str(allowed[randi() % allowed.size()])
	var flag_name := str(def.get("unlock_flag", "")).strip_edges()
	if not flag_name.is_empty():
		GameState.set_flag(flag_name, true, false)
	roamer_unlocked.emit(sp, str(st["current_route_id"]))
	roamers_updated.emit()
	if auto_save:
		GameState.save_game()
	return st.duplicate(true)


func get_all_roamer_ids() -> Array[String]:
	if not _loaded:
		reload_data()
	return _roamer_order.duplicate()


func get_roamer_def(species_id: String) -> Dictionary:
	if not _loaded:
		reload_data()
	var sp := species_id.strip_edges().to_lower()
	if _roamer_defs.has(sp):
		return (_roamer_defs[sp] as Dictionary).duplicate(true)
	return {}


func get_roamer_state(species_id: String) -> Dictionary:
	ensure_initialized()
	var sp := species_id.strip_edges().to_lower()
	if GameState != null and GameState.roaming_legendaries.has(sp):
		return (GameState.roaming_legendaries[sp] as Dictionary).duplicate(true)
	return {}


func get_active_roamers() -> Array[Dictionary]:
	## Returns all currently unlocked, uncaught Roaming Legendaries enriched with their static defs.
	ensure_initialized()
	var out: Array[Dictionary] = []
	if GameState == null:
		return out
	for sp in _roamer_order:
		if not GameState.roaming_legendaries.has(sp):
			continue
		var st: Dictionary = GameState.roaming_legendaries[sp] as Dictionary
		if GameState.is_species_caught(sp) or (sp == "fulguiraptor" and GameState.roaming_fulguiraptor_caught):
			st["is_caught"] = true
			st["current_route_id"] = ""
			continue
		if not bool(st.get("is_unlocked", false)) or bool(st.get("is_caught", false)):
			continue
		var merged := (_roamer_defs.get(sp, {}) as Dictionary).duplicate(true)
		for k in st.keys():
			merged[k] = st[k]
		out.append(merged)
	return out


func set_pinned_roamer(species_id: String) -> String:
	var sp := species_id.strip_edges().to_lower()
	if not sp.is_empty():
		var st := get_roamer_state(sp)
		if st.is_empty() or not bool(st.get("is_unlocked", false)) or bool(st.get("is_caught", false)):
			sp = ""
	if pinned_roamer_id != sp:
		pinned_roamer_id = sp
		pinned_roamer_changed.emit(pinned_roamer_id)
		roamers_updated.emit()
	return pinned_roamer_id


func get_pinned_roamer() -> String:
	if not pinned_roamer_id.is_empty():
		var st := get_roamer_state(pinned_roamer_id)
		if st.is_empty() or not bool(st.get("is_unlocked", false)) or bool(st.get("is_caught", false)):
			pinned_roamer_id = ""
	return pinned_roamer_id


func apply_route_weather_override_for_route(route_or_zone_id: String, immediate: bool = false) -> Dictionary:
	## Applies Gen 5 BW temporary route weather overrides when Tornadus (sudden_gale -> tropical_rain)
	## or Thundurus (storm_lightning -> amber_storm) is present on the route; restores natural weather otherwise!
	var canon_r := canonicalize_route_id(route_or_zone_id)
	var present: Array[Dictionary] = []
	if not canon_r.is_empty():
		present = get_roamers_on_route(canon_r)
	var weather_roamer: Dictionary = {}
	for r in present:
		var ov := str(r.get("overworld_weather_override", "")).strip_edges().to_lower()
		if not ov.is_empty():
			if weather_roamer.is_empty() or ov == "amber_storm":
				weather_roamer = r
	if not weather_roamer.is_empty():
		var sp := str(weather_roamer.get("species_id", ""))
		var preset := str(weather_roamer.get("overworld_weather_override", ""))
		_last_weather_override_route = canon_r
		if WeatherManager != null and WeatherManager.has_method("set_roamer_weather_override"):
			WeatherManager.set_roamer_weather_override(preset, sp, immediate)
		roamer_weather_override_applied.emit(sp, preset, canon_r)
		return { "active": true, "species_id": sp, "weather": preset, "route_id": canon_r }

	if WeatherManager != null and WeatherManager.has_method("is_roamer_weather_override_active") and WeatherManager.is_roamer_weather_override_active():
		WeatherManager.clear_roamer_weather_override(immediate)
		_last_weather_override_route = ""
		roamer_weather_override_applied.emit("", WeatherManager.current_weather, canon_r)
	return { "active": false, "species_id": "", "weather": WeatherManager.current_weather if WeatherManager != null else "clear", "route_id": canon_r }


func canonicalize_route_id(route_or_zone_id: String) -> String:
	if not _loaded:
		reload_data()
	var key := route_or_zone_id.strip_edges().to_lower()
	if _alias_to_route.has(key):
		return str(_alias_to_route[key])
	return ""


func get_route_info(route_id: String) -> Dictionary:
	if not _loaded:
		reload_data()
	var rk := canonicalize_route_id(route_id)
	if rk.is_empty():
		rk = route_id.strip_edges().to_lower()
	if _route_graph.has(rk):
		return (_route_graph[rk] as Dictionary).duplicate(true)
	return {}


func get_route_display_name(route_id: String) -> String:
	var info := get_route_info(route_id)
	if not info.is_empty():
		return str(info.get("display_name", route_id.replace("_", " ").capitalize()))
	return route_id.replace("_", " ").capitalize()


const CROSS_ISLAND_ROAMERS: Array[String] = [
	"articuno", "zapdos", "moltres", "latios", "latias",
	"tornadus", "thundurus", "mew", "mesprit", "cresselia", "suicune",
]
const GROUNDED_ROAMERS: Array[String] = [
	"raikou", "entei", "fulguiraptor",
]


func is_cross_island_roamer(species_id: String) -> bool:
	var sp := species_id.strip_edges().to_lower()
	if GROUNDED_ROAMERS.has(sp):
		return false
	if CROSS_ISLAND_ROAMERS.has(sp):
		return true
	var def: Dictionary = _roamer_defs.get(sp, {}) as Dictionary
	return str(def.get("movement_mode", "grounded")).strip_edges().to_lower() == "cross_island"


func get_adjacent_routes(route_id: String) -> Array[String]:
	var info := get_route_info(route_id)
	var out: Array[String] = []
	for raw_a in (info.get("adjacent", []) as Array):
		var a := str(raw_a).strip_edges().to_lower()
		if not a.is_empty():
			out.append(a)
	return out


func get_adjacent_routes_for_species(route_id: String, species_id: String) -> Array[String]:
	## Enforces 5-Island Archipelago travel physics from res://data/world_map_graph.json:
	##  - Cross-island roamers (flying/aquatic/teleporting): land + bridge + sea_channel edges across all 5 islands!
	##  - Grounded roamers (raikou, entei, fulguiraptor): land + basalt bridge edges ONLY (never open sea channels)!
	var rk := canonicalize_route_id(route_id)
	if rk.is_empty():
		rk = route_id.strip_edges().to_lower()
	var can_cross_sea := is_cross_island_roamer(species_id)
	var out: Array[String] = []
	if OverworldManager != null:
		var graph := OverworldManager.get_roamer_route_graph()
		if graph.has(rk) and graph[rk] is Dictionary:
			var entry: Dictionary = graph[rk] as Dictionary
			for raw_l in (entry.get("land_adjacent", []) as Array):
				var s := str(raw_l).strip_edges().to_lower()
				if not s.is_empty() and not out.has(s):
					out.append(s)
			for raw_b in (entry.get("bridge_adjacent", []) as Array):
				var s := str(raw_b).strip_edges().to_lower()
				if not s.is_empty() and not out.has(s):
					out.append(s)
			if can_cross_sea:
				for raw_sc in (entry.get("sea_channel_adjacent", []) as Array):
					var s := str(raw_sc).strip_edges().to_lower()
					if not s.is_empty() and not out.has(s):
						out.append(s)
			return out
	# Fallback to static route_graph if OverworldManager graph unavailable
	for a in get_adjacent_routes(rk):
		if can_cross_sea or not (a in ["route_12_storm_atoll", "route_14_fernhollow_cay"]):
			out.append(a)
	return out


func get_route_archipelago_pos(route_id: String) -> Vector2:
	var rk := canonicalize_route_id(route_id)
	if rk.is_empty():
		rk = route_id.strip_edges().to_lower()
	if OverworldManager != null:
		var graph := OverworldManager.get_roamer_route_graph()
		if graph.has(rk):
			return OverworldManager.get_roamer_route_pos(rk)
	return Vector2(226.0, 172.0)


func get_route_map_norm_pos(route_id: String) -> Vector2:
	## Computes the normalized [0..1] map coordinate on the Kindle Isles Volcanic Ring map
	## by taking the midpoint between the route's from_id and to_id settlements!
	var info := get_route_info(route_id)
	if info.is_empty() or GameState == null:
		return Vector2(0.5, 0.5)
	var from_n := GameState.get_world_map_node(str(info.get("from_id", "")))
	var to_n := GameState.get_world_map_node(str(info.get("to_id", "")))
	if not from_n.is_empty() and not to_n.is_empty():
		var p1: Vector2 = from_n["map_pos"] as Vector2
		var p2: Vector2 = to_n["map_pos"] as Vector2
		return (p1 + p2) * 0.5
	if not from_n.is_empty():
		return from_n["map_pos"] as Vector2
	if not to_n.is_empty():
		return to_n["map_pos"] as Vector2
	return Vector2(0.5, 0.5)


func get_roamers_on_route(route_or_zone_id: String) -> Array[Dictionary]:
	var canon_r := canonicalize_route_id(route_or_zone_id)
	if canon_r.is_empty():
		return []
	var out: Array[Dictionary] = []
	for r in get_active_roamers():
		if str(r.get("current_route_id", "")).strip_edges().to_lower() == canon_r:
			out.append(r)
	return out


func on_route_changed(new_route_id: String, used_fast_travel: bool = false) -> Array[Dictionary]:
	## Connected to OverworldManager.route_changed:
	##  - Normal transition: moves every uncaught, unlocked roamer to a random adjacent route
	##  - Fast Travel      : jumps every uncaught, unlocked roamer to any random route in allowed_routes
	##  - Entering a route containing an active roamer fires its subtle overworld environmental cue!
	ensure_initialized()
	var moved_summary: Array[Dictionary] = []
	if GameState == null:
		return moved_summary

	for sp in _roamer_order:
		if not GameState.roaming_legendaries.has(sp):
			continue
		var st: Dictionary = GameState.roaming_legendaries[sp] as Dictionary
		if GameState.is_species_caught(sp) or (sp == "fulguiraptor" and GameState.roaming_fulguiraptor_caught):
			st["is_caught"] = true
			st["current_route_id"] = ""
			continue
		if not bool(st.get("is_unlocked", false)) or bool(st.get("is_caught", false)):
			continue
		var def: Dictionary = _roamer_defs[sp] as Dictionary
		var allowed_raw: Array = def.get("allowed_routes", []) as Array
		var allowed: Array[String] = []
		for ar in allowed_raw:
			allowed.append(str(ar).strip_edges().to_lower())
		if allowed.is_empty():
			continue

		var old_r := str(st.get("current_route_id", "")).strip_edges().to_lower()
		var next_r := old_r
		if used_fast_travel:
			# Fast Travel jump: pick any random route in allowed_routes (preferring a different one!)
			var pool: Array[String] = []
			for ar in allowed:
				if ar != old_r:
					pool.append(ar)
			if pool.is_empty():
				pool = allowed
			next_r = pool[randi() % pool.size()]
		else:
			# Normal transition: pick a random ADJACENT route obeying grounded (land+bridge) vs. cross-island (sea_channel)!
			var adj := get_adjacent_routes_for_species(old_r, sp)
			var valid_adj: Array[String] = []
			for a in adj:
				if allowed.has(a):
					valid_adj.append(a)
			if not valid_adj.is_empty():
				next_r = valid_adj[randi() % valid_adj.size()]
			elif not adj.is_empty():
				next_r = adj[randi() % adj.size()]
			else:
				next_r = allowed[randi() % allowed.size()]

		st["current_route_id"] = next_r
		if next_r != old_r:
			roamer_moved.emit(sp, old_r, next_r, used_fast_travel)
			moved_summary.append({ "species_id": sp, "from": old_r, "to": next_r, "fast_travel": used_fast_travel })

	if not moved_summary.is_empty():
		roamers_updated.emit()

	# Check if the player's entered route contains any active roamer -> apply weather override & environmental cue!
	apply_route_weather_override_for_route(new_route_id, false)
	var present := get_roamers_on_route(new_route_id)
	if not present.is_empty():
		var lead_roamer: Dictionary = present[0]
		for pr in present:
			if not str(pr.get("overworld_weather_override", "")).is_empty():
				lead_roamer = pr
				break
		trigger_overworld_cue(lead_roamer, canonicalize_route_id(new_route_id))

	return moved_summary


func trigger_overworld_cue(roamer_data: Dictionary, route_id: String, show_visual_banner: bool = true) -> void:
	var sp := str(roamer_data.get("species_id", "")).strip_edges().to_lower()
	var def: Dictionary = _roamer_defs.get(sp, {}) as Dictionary
	var cue_type := str(roamer_data.get("overworld_cue_type", def.get("overworld_cue_type", "thunderclap")))
	var msg := str(roamer_data.get("cue_message", def.get("cue_message", "A mysterious legendary presence ripples through the route!")))
	var sfx_id := str(roamer_data.get("cue_sfx", def.get("cue_sfx", "shiny_twinkle")))
	var col := Color(str(roamer_data.get("accent_color", def.get("accent_color", "#F4A236"))))

	if AudioManager != null and not sfx_id.is_empty():
		AudioManager.play_sfx(sfx_id, 0.04, -3.5)

	overworld_cue_triggered.emit(sp, cue_type, route_id, msg)

	if show_visual_banner and is_inside_tree():
		_show_overworld_cue_overlay(cue_type, msg, col)


func _show_overworld_cue_overlay(cue_type: String, message: String, accent_col: Color) -> void:
	if is_instance_valid(_cue_tween):
		_cue_tween.kill()
		_cue_tween = null
	if is_instance_valid(_cue_layer):
		_cue_layer.queue_free()
		_cue_layer = null

	_cue_layer = CanvasLayer.new()
	_cue_layer.name = "RoamerOverworldCueLayer"
	_cue_layer.layer = 74
	_cue_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_cue_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cue_layer.add_child(root)

	# Subtle environmental tint flash / cue particles (strictly TEXTURE_FILTER_NEAREST!)
	var flash := ColorRect.new()
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.color = Color(accent_col.r, accent_col.g, accent_col.b, 0.24 if cue_type == "thunderclap" else 0.14)
	root.add_child(flash)

	var cue_particles := CPUParticles2D.new()
	cue_particles.name = "RoamerCueParticles"
	cue_particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cue_particles.position = Vector2(192.0, 20.0 if cue_type == "overhead_shadow" else 110.0)
	cue_particles.amount = 18
	cue_particles.lifetime = 1.6
	cue_particles.one_shot = true
	cue_particles.explosiveness = 0.55
	cue_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	cue_particles.emission_rect_extents = Vector2(170.0, 48.0)
	cue_particles.gravity = Vector2(0.0, 22.0 if cue_type == "lunar_shimmer" else -14.0)
	cue_particles.initial_velocity_min = 12.0
	cue_particles.initial_velocity_max = 36.0
	cue_particles.scale_amount_min = 2.0
	cue_particles.scale_amount_max = 3.0
	cue_particles.color = accent_col
	root.add_child(cue_particles)
	cue_particles.emitting = true

	# Carved Aged-Bronze & Dark-Basalt 9-slice Environmental Cue Toast (0 StyleBoxFlat!)
	var card := PanelContainer.new()
	card.name = "RoamerCueBanner"
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.0
	card.anchor_bottom = 0.0
	card.offset_left = -148.0
	card.offset_right = 148.0
	card.offset_top = 26.0
	card.offset_bottom = 52.0
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9.0, 5.0, 9.0, 5.0))
	root.add_child(card)

	var lbl := Label.new()
	lbl.text = message
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	lbl.add_theme_font_size_override("font_size", 5)
	lbl.add_theme_color_override("font_color", accent_col.lerp(Color("#FFF6DC"), 0.58))
	card.add_child(lbl)

	var layer_ref := _cue_layer
	_cue_tween = create_tween()
	_cue_tween.set_parallel(true)
	_cue_tween.tween_property(flash, "color:a", 0.0, 0.55)
	_cue_tween.chain().tween_interval(2.6)
	_cue_tween.chain().tween_property(card, "modulate:a", 0.0, 0.35)
	_cue_tween.chain().tween_callback(func() -> void:
		if is_instance_valid(layer_ref):
			layer_ref.queue_free()
		if _cue_layer == layer_ref:
			_cue_layer = null
		_cue_tween = null
	)


func roll_wild_encounter_roamer(route_or_zone_id: String, force_roamer: bool = false) -> Dictionary:
	## Called on wild encounter rolls: gives a 35% chance on a route containing an active roamer
	## to spawn that roamer with its exact persisted HP, status, IVs, and shiny state!
	var present := get_roamers_on_route(route_or_zone_id)
	if present.is_empty():
		return {}
	if not force_roamer and randf() >= ROAMER_ENCOUNTER_CHANCE:
		return {}
	var chosen: Dictionary = present[randi() % present.size()]
	return build_roamer_encounter_dict(str(chosen["species_id"]))


func build_roamer_encounter_dict(species_id: String) -> Dictionary:
	ensure_initialized()
	var sp := species_id.strip_edges().to_lower()
	if GameState == null or not GameState.roaming_legendaries.has(sp):
		return {}
	var st: Dictionary = GameState.roaming_legendaries[sp] as Dictionary
	var def: Dictionary = _roamer_defs.get(sp, {}) as Dictionary
	var lv: int = maxi(1, int(st.get("level", def.get("level", 50))))
	var enc := GameState.create_creature(sp, lv)
	enc["species_id"] = sp
	enc["display_name"] = str(def.get("display_name", enc.get("display_name", sp.capitalize())))
	enc["level"] = lv
	enc["max_hp"] = maxi(1, int(st.get("max_hp", enc.get("max_hp", 160))))
	enc["hp"] = clampi(int(st.get("current_hp", enc["max_hp"])), 1, int(enc["max_hp"]))
	if sp == "fulguiraptor" and GameState.roaming_fulguiraptor_hp_ratio < 0.999:
		var ratio_hp := clampi(int(roundf(float(enc["max_hp"]) * GameState.roaming_fulguiraptor_hp_ratio)), 1, int(enc["max_hp"]))
		enc["hp"] = mini(int(enc["hp"]), ratio_hp)
	enc["hp_ratio"] = clampf(float(enc["hp"]) / float(maxi(1, int(enc["max_hp"]))), 0.01, 1.0)
	enc["status"] = str(st.get("status_id", ""))
	enc["is_shiny"] = bool(st.get("is_shiny", false))
	if st.get("ivs") is Dictionary:
		enc["ivs"] = (st["ivs"] as Dictionary).duplicate(true)
	enc["moves"] = GameState.get_default_moves_for_level(sp, lv)
	enc["is_roamer"] = true
	enc["is_legendary"] = true
	enc["roamer_route_id"] = str(st.get("current_route_id", ""))
	enc["roamer_title_tag"] = str(def.get("title_tag", "ROAMING LEGENDARY"))
	return enc


func mark_roamer_seen(species_id: String) -> void:
	ensure_initialized()
	var sp := species_id.strip_edges().to_lower()
	if GameState == null or not GameState.roaming_legendaries.has(sp):
		return
	var st: Dictionary = GameState.roaming_legendaries[sp] as Dictionary
	if not bool(st.get("has_been_seen", false)):
		st["has_been_seen"] = true
		if GameState.has_method("mark_species_seen"):
			GameState.mark_species_seen(sp)
		roamers_updated.emit()


func save_roamer_battle_state(
	species_id: String,
	current_hp: int,
	max_hp_val: int,
	status_id: String,
	is_shiny: bool,
	hop_to_new_route: bool = true,
	auto_save: bool = false
) -> Dictionary:
	## Persists exact HP, status, and shininess back into GameState.roaming_legendaries
	## when a roamer escapes or battle ends without capture/faint, and optionally hops it to a new route!
	ensure_initialized()
	var sp := species_id.strip_edges().to_lower()
	if GameState == null or not GameState.roaming_legendaries.has(sp):
		return {}
	var st: Dictionary = GameState.roaming_legendaries[sp] as Dictionary
	var def: Dictionary = _roamer_defs.get(sp, {}) as Dictionary
	var mhp := maxi(1, max_hp_val)
	st["max_hp"] = mhp
	st["current_hp"] = clampi(current_hp, 1, mhp)
	st["status_id"] = status_id.strip_edges().to_lower()
	st["is_shiny"] = is_shiny
	st["has_been_seen"] = true
	if sp == "fulguiraptor":
		GameState.roaming_fulguiraptor_hp_ratio = clampf(float(st["current_hp"]) / float(mhp), 0.01, 1.0)

	var old_route := str(st.get("current_route_id", "")).strip_edges().to_lower()
	var next_route := old_route
	if hop_to_new_route and not bool(st.get("is_caught", false)):
		var allowed_raw: Array = def.get("allowed_routes", []) as Array
		var allowed: Array[String] = []
		for ar in allowed_raw:
			allowed.append(str(ar).strip_edges().to_lower())
		var adj := get_adjacent_routes_for_species(old_route, sp)
		var valid_adj: Array[String] = []
		for a in adj:
			if allowed.has(a) and a != old_route:
				valid_adj.append(a)
		if not valid_adj.is_empty():
			next_route = valid_adj[randi() % valid_adj.size()]
		else:
			var other_allowed: Array[String] = []
			for a2 in allowed:
				if a2 != old_route:
					other_allowed.append(a2)
			if not other_allowed.is_empty():
				next_route = other_allowed[randi() % other_allowed.size()]
		st["current_route_id"] = next_route
		if sp == "fulguiraptor" and not next_route.is_empty():
			GameState.roaming_fulguiraptor_zone = next_route
			GameState.roamer_moved.emit(next_route)
		if next_route != old_route:
			roamer_moved.emit(sp, old_route, next_route, false)
		if WeatherManager != null and WeatherManager.has_method("is_roamer_weather_override_active") and WeatherManager.roamer_weather_override_source == sp:
			WeatherManager.clear_roamer_weather_override(false)

	roamers_updated.emit()
	if auto_save:
		GameState.save_game()
	return st.duplicate(true)


func mark_roamer_caught(species_id: String, auto_save: bool = false) -> bool:
	ensure_initialized()
	var sp := species_id.strip_edges().to_lower()
	if GameState == null or not GameState.roaming_legendaries.has(sp):
		return false
	var st: Dictionary = GameState.roaming_legendaries[sp] as Dictionary
	st["is_caught"] = true
	st["has_been_seen"] = true
	st["current_route_id"] = ""
	if sp == "fulguiraptor":
		GameState.roaming_fulguiraptor_caught = true
		if GameState.has_method("set_legendary_state"):
			GameState.set_legendary_state("shrine_orig_fulguiraptor", "caught", false)
	if pinned_roamer_id == sp:
		pinned_roamer_id = ""
		pinned_roamer_changed.emit("")
	if WeatherManager != null and WeatherManager.has_method("is_roamer_weather_override_active") and WeatherManager.roamer_weather_override_source == sp:
		WeatherManager.clear_roamer_weather_override(false)
	roamer_caught.emit(sp)
	roamers_updated.emit()
	if auto_save:
		GameState.save_game()
	return true
