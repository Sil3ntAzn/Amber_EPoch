extends Node

## Master Kindle Isles World & Progression Graph Autoload (res://autoload/world_progression.gd).
## Loads res://data/world_progression.json, syncs cleanly with StoryFlags & GameState,
## enforces the "One Identity Per Town" architectural contract, tracks Metroidvania-lite
## traversal Key Items, and powers the Infinite Fusion-style Med-Bay Town Quest Board.

signal progression_loaded(town_count: int, beat_count: int, quest_count: int)
signal story_beat_completed(beat_id: String, flag_name: String)
signal key_item_unlocked(key_item_id: String)
signal town_quest_accepted(quest_id: String, town_id: String)
signal town_quest_claimed(quest_id: String, town_id: String, rewards: Dictionary)

const DATA_PATH: String = "res://data/world_progression.json"
const QUEST_STATE_PREFIX: String = "qb_state_"

var raw_data: Dictionary = {}
var is_loaded: bool = false
var load_error: String = ""

var _towns_by_id: Dictionary = {}
var _routes_by_id: Dictionary = {}
var _shortcuts_by_id: Dictionary = {}
var _rest_houses_by_id: Dictionary = {}
var _mountain_paths_by_id: Dictionary = {}
var _landmarks_by_id: Dictionary = {}
var _beats_by_id: Dictionary = {}
var _quests_by_id: Dictionary = {}
var _key_items_by_id: Dictionary = {}
var _anomalies_by_id: Dictionary = {}

# Maps active overworld zone_ids onto canonical Kindle Isles town_ids for Med-Bay Quest Boards
const ZONE_TO_TOWN_MAP: Dictionary = {
	"basalt_haven": "basalt_haven",
	"route_1": "basalt_haven",
	"ochrebasin": "ochrebasin",
	"ochre_basin": "ochrebasin",
	"fernhollow": "fernhollow",
	"canopy_basin": "cycad_spire",
	"fernwood_canopy": "cycad_spire",
	"cycad_spire": "cycad_spire",
	"bogstilt": "bogstilt",
	"amberlink_hub": "bogstilt",
	"tideglass_cove": "tideglass_cove",
	"sparkcrag": "sparkcrag",
	"sparkcrag_city": "sparkcrag",
	"ashcradle": "ashcradle",
	"caldera_flats": "ashcradle",
	"frosthearth": "frosthearth",
	"stormcrest_highlands": "frosthearth",
	"storm_glass_lattice": "frosthearth",
	"drakeperch": "drakeperch",
	"drakeperch_summit": "drakeperch",
	"kpg_central_spire": "drakeperch",
	"rimwatch_camp": "rimwatch_camp",
	"epoch_citadel": "rimwatch_camp",
	"epoch_citadel_approach": "rimwatch_camp",
	"geyserwind_hall": "geyserwind_hall",
	"the_worldhearth": "geyserwind_hall",
}


func _ready() -> void:
	reload_data()


func reload_data() -> bool:
	is_loaded = false
	load_error = ""
	raw_data = {}
	_towns_by_id.clear()
	_routes_by_id.clear()
	_shortcuts_by_id.clear()
	_rest_houses_by_id.clear()
	_mountain_paths_by_id.clear()
	_landmarks_by_id.clear()
	_beats_by_id.clear()
	_quests_by_id.clear()
	_key_items_by_id.clear()
	_anomalies_by_id.clear()

	if not FileAccess.file_exists(DATA_PATH):
		load_error = "Missing %s" % DATA_PATH
		push_error("[WorldProgression] %s" % load_error)
		return false

	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		load_error = "Unable to open %s" % DATA_PATH
		push_error("[WorldProgression] %s" % load_error)
		return false

	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		load_error = "Invalid JSON root in %s" % DATA_PATH
		push_error("[WorldProgression] %s" % load_error)
		return false

	raw_data = parsed as Dictionary
	for td_v in raw_data.get("towns", []):
		if td_v is Dictionary:
			var td: Dictionary = td_v
			_towns_by_id[str(td.get("id", ""))] = td
	for rd_v in raw_data.get("routes", []):
		if rd_v is Dictionary:
			var rd: Dictionary = rd_v
			_routes_by_id[str(rd.get("id", ""))] = rd
	for sc_v in raw_data.get("shortcuts", []):
		if sc_v is Dictionary:
			var sc: Dictionary = sc_v
			_shortcuts_by_id[str(sc.get("id", ""))] = sc
	for rh_v in raw_data.get("rest_houses", []):
		if rh_v is Dictionary:
			var rh: Dictionary = rh_v
			_rest_houses_by_id[str(rh.get("id", ""))] = rh
	for mp_v in raw_data.get("mountain_paths", []):
		if mp_v is Dictionary:
			var mp: Dictionary = mp_v
			_mountain_paths_by_id[str(mp.get("id", ""))] = mp
	for ld_v in raw_data.get("landmarks", []):
		if ld_v is Dictionary:
			var ld: Dictionary = ld_v
			_landmarks_by_id[str(ld.get("id", ""))] = ld
	for bd_v in raw_data.get("story_beats", []):
		if bd_v is Dictionary:
			var bd: Dictionary = bd_v
			_beats_by_id[str(bd.get("id", ""))] = bd
	for qd_v in raw_data.get("town_quests", []):
		if qd_v is Dictionary:
			var qd: Dictionary = qd_v
			_quests_by_id[str(qd.get("id", ""))] = qd
	for kd_v in raw_data.get("traversal_key_items", []):
		if kd_v is Dictionary:
			var kd: Dictionary = kd_v
			_key_items_by_id[str(kd.get("id", ""))] = kd
	for ad_v in raw_data.get("anomaly_encounters", []):
		if ad_v is Dictionary:
			var ad: Dictionary = ad_v
			_anomalies_by_id[str(ad.get("id", ""))] = ad

	is_loaded = true
	progression_loaded.emit(_towns_by_id.size(), _beats_by_id.size(), _quests_by_id.size())
	return true


# ==============================================================================
# World Graph Queries (Towns, Routes 1–11, Landmarks, Traversal Key Items)
# ==============================================================================

func get_all_towns() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for td_v in raw_data.get("towns", []):
		if td_v is Dictionary:
			out.append((td_v as Dictionary).duplicate(true))
	return out


func get_town(town_id: String) -> Dictionary:
	if _towns_by_id.has(town_id):
		return (_towns_by_id[town_id] as Dictionary).duplicate(true)
	return {}


func resolve_town_id_for_zone(zone_id: String) -> String:
	var k := zone_id.strip_edges().to_lower()
	if _towns_by_id.has(k):
		return k
	if ZONE_TO_TOWN_MAP.has(k):
		return str(ZONE_TO_TOWN_MAP[k])
	return "basalt_haven"


func get_current_town_id() -> String:
	if GameState != null:
		var z_id := str(GameState.last_building_exit.get("zone_id", ""))
		if not z_id.is_empty():
			return resolve_town_id_for_zone(z_id)
		var scene_p := str(GameState.last_building_exit.get("scene_path", GameState.last_saved_scene_path))
		var base := scene_p.get_file().get_basename().to_lower()
		if ZONE_TO_TOWN_MAP.has(base):
			return str(ZONE_TO_TOWN_MAP[base])
		if not GameState.current_habitat_id.is_empty():
			return resolve_town_id_for_zone(GameState.current_habitat_id)
	return "basalt_haven"


func get_all_routes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rd_v in raw_data.get("routes", []):
		if rd_v is Dictionary:
			out.append((rd_v as Dictionary).duplicate(true))
	return out


func get_route(route_id: String) -> Dictionary:
	if _routes_by_id.has(route_id):
		return (_routes_by_id[route_id] as Dictionary).duplicate(true)
	return {}


func get_all_shortcuts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for sc_v in raw_data.get("shortcuts", []):
		if sc_v is Dictionary:
			out.append((sc_v as Dictionary).duplicate(true))
	return out


func get_all_rest_houses() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rh_v in raw_data.get("rest_houses", []):
		if rh_v is Dictionary:
			out.append((rh_v as Dictionary).duplicate(true))
	return out


func get_rest_house(rest_id: String) -> Dictionary:
	if _rest_houses_by_id.has(rest_id):
		return (_rest_houses_by_id[rest_id] as Dictionary).duplicate(true)
	return {}


func get_all_mountain_paths() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for mp_v in raw_data.get("mountain_paths", []):
		if mp_v is Dictionary:
			out.append((mp_v as Dictionary).duplicate(true))
	return out


func get_mountain_path(path_id: String) -> Dictionary:
	if _mountain_paths_by_id.has(path_id):
		return (_mountain_paths_by_id[path_id] as Dictionary).duplicate(true)
	return {}


func is_mountain_path_tier_unlocked(path_id: String, tier_id: String = "") -> bool:
	if not _mountain_paths_by_id.has(path_id) or GameState == null:
		return false
	var mp: Dictionary = _mountain_paths_by_id[path_id]
	var tiers: Array = mp.get("tiers", []) as Array
	if tiers.is_empty():
		for ki_v in mp.get("required_key_items", []):
			if not has_traversal_key_item(str(ki_v)):
				return false
		return true
	var chosen_tier: Dictionary = tiers[0] as Dictionary
	if not tier_id.is_empty():
		var found := false
		for tv in tiers:
			if tv is Dictionary and str((tv as Dictionary).get("id", "")) == tier_id:
				chosen_tier = tv as Dictionary
				found = true
				break
		if not found:
			return false
	for fl_v in chosen_tier.get("required_flags", []):
		if not bool(GameState.get_flag(str(fl_v), false)):
			return false
	for ki_v in chosen_tier.get("required_key_items", []):
		if not has_traversal_key_item(str(ki_v)):
			return false
	return true


func get_all_landmarks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ld_v in raw_data.get("landmarks", []):
		if ld_v is Dictionary:
			out.append((ld_v as Dictionary).duplicate(true))
	return out


func get_landmark(landmark_id: String) -> Dictionary:
	if _landmarks_by_id.has(landmark_id):
		return (_landmarks_by_id[landmark_id] as Dictionary).duplicate(true)
	return {}


func get_traversal_key_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for kd_v in raw_data.get("traversal_key_items", []):
		if kd_v is Dictionary:
			out.append((kd_v as Dictionary).duplicate(true))
	return out


func has_traversal_key_item(key_item_id: String) -> bool:
	if GameState == null:
		return false
	var kd: Dictionary = _key_items_by_id.get(key_item_id, {})
	if kd.is_empty():
		return false
	var fl := str(kd.get("flag", ""))
	if fl.is_empty():
		return false
	if key_item_id == "KEY_PALEO_BIKE":
		return GameState.has_bicycle() or bool(GameState.get_flag(fl, false))
	return bool(GameState.get_flag(fl, false))


func grant_traversal_key_item(key_item_id: String) -> bool:
	if GameState == null or not _key_items_by_id.has(key_item_id):
		return false
	var kd: Dictionary = _key_items_by_id[key_item_id]
	var fl := str(kd.get("flag", ""))
	if key_item_id == "KEY_PALEO_BIKE":
		GameState.grant_bicycle(false)
	elif not fl.is_empty():
		GameState.set_flag(fl, true, false)
	var item_id := str(kd.get("item_id", ""))
	if not item_id.is_empty():
		GameState.bag[item_id] = maxi(1, int(GameState.bag.get(item_id, 0)))
	key_item_unlocked.emit(key_item_id)
	return true


# ==============================================================================
# 3-Act Progression, Trials & Unlock Checks
# ==============================================================================

func get_trials_cleared_count() -> int:
	if GameState == null:
		return 0
	var flag_count := 0
	for fl in StoryFlags.get_trial_flags():
		if bool(GameState.get_flag(fl, false)):
			flag_count += 1
	return maxi(flag_count, GameState.cleared_apex_trials.size())


func get_current_act() -> int:
	if GameState == null:
		return 1
	if bool(GameState.get_flag(StoryFlags.ACT2_FUSE_CRUCIBLE_CLEARED, false)) or get_trials_cleared_count() >= 6:
		return 3
	if bool(GameState.get_flag(StoryFlags.APEX_TRIAL_2_CLEARED, false)) or bool(GameState.get_flag(StoryFlags.ACT1_TRIASSIC_COMPLETE, false)) or get_trials_cleared_count() >= 2:
		return 2
	return 1


# Pre-landmark saves recorded the corresponding Syndicate cutscene.
# Current saves can finish the actual job before that scene plays.
func _has_story_event(flag: String) -> bool:
	if GameState == null or flag.is_empty():
		return false
	if bool(GameState.get_flag(flag, false)):
		return true
	match flag:
		"act2_admin_korr_base_defeated":
			return GameState.completed_quests.has("msq_act1_sparkcrag_caverns")
		"act2_fuse_crucible_cleared":
			return GameState.completed_quests.has("msq_act1_fuse_crucible")
		"act3_worldhearth_stabilized":
			return bool(GameState.get_flag("act3_caldera_cleared", false))
	return false


func get_story_beats(act_filter: int = 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for bd_v in raw_data.get("story_beats", []):
		if bd_v is Dictionary:
			var bd: Dictionary = bd_v
			if act_filter <= 0 or int(bd.get("act", 0)) == act_filter:
				var copy := bd.duplicate(true)
				var fl := str(copy.get("flag", ""))
				copy["completed"] = _has_story_event(fl)
				out.append(copy)
	return out


func get_next_story_beat() -> Dictionary:
	for beat in get_story_beats():
		if not bool(beat.get("completed", false)):
			return beat
	return {}


func complete_story_beat(beat_id: String) -> bool:
	if GameState == null or not _beats_by_id.has(beat_id):
		return false
	var bd: Dictionary = _beats_by_id[beat_id]
	var fl := str(bd.get("flag", ""))
	if fl.is_empty():
		return false
	GameState.set_flag(fl, true, false)
	story_beat_completed.emit(beat_id, fl)
	return true


func is_town_unlocked(town_id: String) -> bool:
	if not _towns_by_id.has(town_id):
		return false
	var td: Dictionary = _towns_by_id[town_id]
	var req: Dictionary = td.get("unlock_requirements", {})
	if GameState == null:
		return int(req.get("trials_cleared", 0)) == 0
	if get_trials_cleared_count() < int(req.get("trials_cleared", 0)):
		return false
	for fl_v in req.get("flags", []):
		if not bool(GameState.get_flag(str(fl_v), false)):
			return false
	for ki_v in req.get("key_items", []):
		if not has_traversal_key_item(str(ki_v)):
			return false
	return true


func is_landmark_unlocked(landmark_id: String) -> bool:
	if not _landmarks_by_id.has(landmark_id):
		return false
	var ld: Dictionary = _landmarks_by_id[landmark_id]
	if GameState == null:
		return false
	for fl_v in ld.get("required_flags", []):
		if not bool(GameState.get_flag(str(fl_v), false)):
			return false
	for ki_v in ld.get("required_key_items", []):
		if not has_traversal_key_item(str(ki_v)):
			return false
	return true


# ==============================================================================
# Starting Town Architectural Audit ("One Identity Per Town")
# ==============================================================================

func audit_starting_town_scene(zone_node: Node) -> Dictionary:
	## Verifies Basalt Haven strictly obeys the Starting Town rule:
	##  - Required core buildings present: PlayerHouse, RivalVexHouse, Lab, NorthToRoute1 warp.
	##  - Strictly forbidden utilities absent: Warden Trial Arena, Basalt Wheelworks, standalone Tech-Mart, Battle Dojo, Fuse Crucible.
	var missing_required: Array[String] = []
	var forbidden_found: Array[String] = []
	if zone_node == null:
		return { "ok": false, "missing_required": ["zone_node"], "forbidden_found": [] }

	var ysort := zone_node.get_node_or_null("YSortEntities")
	var warps := zone_node.get_node_or_null("Warps")
	if ysort == null or ysort.get_node_or_null("PlayerHouse") == null:
		missing_required.append("PlayerHouse")
	if ysort == null or ysort.get_node_or_null("RivalVexHouse") == null:
		missing_required.append("RivalVexHouse")
	if ysort == null or ysort.get_node_or_null("ValenciusLabBuilding") == null:
		missing_required.append("ValenciusLabBuilding")
	if warps == null or warps.get_node_or_null("NorthToRoute1") == null:
		missing_required.append("NorthToRoute1")

	if ysort != null:
		for ch in ysort.get_children():
			var nm := str(ch.name).to_lower()
			var preset := str(ch.get("building_preset")).to_lower() if ch.get("building_preset") != null else ""
			if preset in ["trial_arena", "tech_mart", "battle_dojo", "wheelworks", "fuse_crucible"]:
				forbidden_found.append("%s(%s)" % [str(ch.name), preset])
			elif nm.contains("wheelwright") or nm.contains("wheelworks") or nm.contains("trial") or nm.contains("dojo") or nm.contains("techmart"):
				forbidden_found.append(str(ch.name))

	return {
		"ok": missing_required.is_empty() and forbidden_found.is_empty(),
		"missing_required": missing_required,
		"forbidden_found": forbidden_found,
	}


# ==============================================================================
# Infinite Fusion-Style Med-Bay Town Quest Board API
# ==============================================================================

func _quest_flag_key(quest_id: String) -> String:
	return QUEST_STATE_PREFIX + quest_id


func get_town_quest_raw_state(quest_id: String) -> String:
	if GameState == null:
		return "available"
	var st := str(GameState.story_flags.get(_quest_flag_key(quest_id), "available"))
	if st in ["available", "active", "claimed"]:
		return st
	return "available"


func compute_town_quest_progress(quest_def: Dictionary) -> Dictionary:
	var target: int = maxi(1, int(quest_def.get("target_count", 1)))
	var current: int = 0
	if GameState != null:
		var obj_type := str(quest_def.get("objective_type", "story_flag"))
		match obj_type:
			"caught_count":
				for raw_entry in GameState.paleodex.values():
					if raw_entry is Dictionary and bool((raw_entry as Dictionary).get("caught", false)):
						current += 1
				current = maxi(current, GameState.party.size())
			"species_caught":
				var tsp := str(quest_def.get("target_species_id", "")).strip_edges().to_lower()
				if not tsp.is_empty():
					var dex_e: Variant = GameState.paleodex.get(tsp, null)
					if dex_e is Dictionary and bool((dex_e as Dictionary).get("caught", false)):
						current = target
					else:
						for pm in GameState.party:
							if pm is Dictionary and str((pm as Dictionary).get("species_id", "")).strip_edges().to_lower() == tsp:
								current = target
								break
						if current < target:
							for bm in GameState.storage_box:
								if bm is Dictionary and str((bm as Dictionary).get("species_id", "")).strip_edges().to_lower() == tsp:
									current = target
									break
			"fossils_excavated":
				current = int(GameState.fossil_walls_excavated)
				if current <= 0:
					for fid in GameState.FOSSIL_CATALOG.keys():
						if int(GameState.bag.get(fid, 0)) > 0:
							current += int(GameState.bag.get(fid, 0))
			"battles_won":
				current = int(GameState.completed_battles_count)
			"trials_cleared":
				current = get_trials_cleared_count()
			"fusions_created":
				for mon in GameState.party:
					if mon is Dictionary:
						var md: Dictionary = mon as Dictionary
						if bool(md.get("is_fused", false)) or bool(md.get("is_triple_fused", false)) or bool(md.get("is_fusion", false)):
							current += 1
				for bmon in GameState.storage_box:
					if bmon is Dictionary:
						var bmd: Dictionary = bmon as Dictionary
						if bool(bmd.get("is_fused", false)) or bool(bmd.get("is_triple_fused", false)) or bool(bmd.get("is_fusion", false)):
							current += 1
				current = maxi(current, int(GameState.story_flags.get("total_fusions_created", 0)))
			"flag_or_item":
				var rfl := str(quest_def.get("required_flag", ""))
				var fitm := str(quest_def.get("fallback_item", ""))
				var flag_ok := not rfl.is_empty() and bool(GameState.get_flag(rfl, false))
				if not flag_ok and rfl == "has_watering_pail":
					flag_ok = GameState.has_amber_gourd_pail()
				elif not flag_ok and rfl == "own_paleo_bike":
					flag_ok = GameState.has_bicycle()
				if flag_ok or (not fitm.is_empty() and int(GameState.bag.get(fitm, 0)) >= target):
					current = target
			_:
				var req_fl := str(quest_def.get("required_flag", ""))
				var req_ok := _has_story_event(req_fl)
				if not req_ok and req_fl == "own_paleo_bike":
					req_ok = GameState.has_bicycle()
				elif not req_ok and req_fl == "act3_apex_cup_champion":
					req_ok = GameState.is_prime_sovereign
				if req_ok:
					current = target
	return {
		"current": mini(current, target),
		"target": target,
		"ready": current >= target,
	}


func get_town_quests(town_id: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for qd_v in raw_data.get("town_quests", []):
		if not (qd_v is Dictionary):
			continue
		var qd: Dictionary = qd_v
		if not town_id.is_empty() and str(qd.get("town_id", "")) != town_id:
			continue
		var entry := qd.duplicate(true)
		var qid := str(entry.get("id", ""))
		var raw_st := get_town_quest_raw_state(qid)
		var prog := compute_town_quest_progress(entry)
		var eff_state := raw_st
		if raw_st == "active" and bool(prog.get("ready", false)):
			eff_state = "ready"
		entry["state"] = eff_state
		entry["progress_current"] = int(prog.get("current", 0))
		entry["progress_target"] = int(prog.get("target", 1))
		entry["is_ready"] = bool(prog.get("ready", false))
		out.append(entry)
	return out


func accept_town_quest(quest_id: String) -> bool:
	if GameState == null or not _quests_by_id.has(quest_id):
		return false
	if get_town_quest_raw_state(quest_id) != "available":
		return false
	GameState.story_flags[_quest_flag_key(quest_id)] = "active"
	var tid := str((_quests_by_id[quest_id] as Dictionary).get("town_id", ""))
	town_quest_accepted.emit(quest_id, tid)
	return true


func claim_town_quest_reward(quest_id: String) -> Dictionary:
	if GameState == null or not _quests_by_id.has(quest_id):
		return { "ok": false, "reason": "unknown_quest" }
	var raw_st := get_town_quest_raw_state(quest_id)
	if raw_st == "claimed":
		return { "ok": false, "reason": "already_claimed" }
	var qd: Dictionary = _quests_by_id[quest_id]
	var prog := compute_town_quest_progress(qd)
	if not bool(prog.get("ready", false)):
		return { "ok": false, "reason": "incomplete", "progress": prog }

	# Grant reward items & currency cleanly!
	var items_awarded: Dictionary = {}
	var r_items: Dictionary = qd.get("reward_items", {})
	for item_id_v in r_items.keys():
		var item_id := str(item_id_v)
		var qty := maxi(1, int(r_items[item_id_v]))
		GameState.add_item(item_id, qty, false)
		items_awarded[item_id] = qty

	var gold := maxi(0, int(qd.get("reward_currency", 0)))
	if gold > 0:
		GameState.add_currency(gold)

	var unlock_fl := str(qd.get("unlock_flag", "")).strip_edges()
	if not unlock_fl.is_empty():
		GameState.set_flag(unlock_fl, true, false)

	var companion_awarded: Dictionary = {}
	if qd.get("reward_companion") is Dictionary:
		var comp_def: Dictionary = qd["reward_companion"] as Dictionary
		var csp := str(comp_def.get("species_id", "microrapt")).strip_edges().to_lower()
		var clv := maxi(5, int(comp_def.get("level", 25)))
		var cvar := AnomalyVariantDB.sanitize_variant(str(comp_def.get("anomaly_variant", AnomalyVariantDB.VARIANT_UNIQUE_MORPH)))
		var comp_mon := GameState.create_anomaly_creature(csp, clv, cvar, false)
		var nick := str(comp_def.get("nickname", "")).strip_edges()
		if not nick.is_empty():
			comp_mon["nickname"] = nick
			comp_mon["name"] = nick
		GameState.add_caught_creature(comp_mon, false)
		GameState.record_anomaly_encounter(csp, cvar, true, false, false)
		companion_awarded = comp_mon

	GameState.story_flags[_quest_flag_key(quest_id)] = "claimed"
	var tid := str(qd.get("town_id", ""))
	var res := {
		"ok": true,
		"quest_id": quest_id,
		"town_id": tid,
		"items": items_awarded,
		"currency": gold,
		"unlock_flag": unlock_fl,
		"companion_awarded": companion_awarded,
		"lore_note": str(qd.get("lore_note", "")),
	}
	if AudioManager != null:
		AudioManager.play_sfx("item_pickup", 0.0, -2.0)
	town_quest_claimed.emit(quest_id, tid, res)
	return res


# ==============================================================================
# Rare & Exclusive Anomaly Encounter Queries (Acts II, III & Secret Quest Chains)
# ==============================================================================

func get_anomaly_encounters(act_filter: int = 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ad_v in raw_data.get("anomaly_encounters", []):
		if ad_v is Dictionary:
			var ad: Dictionary = (ad_v as Dictionary).duplicate(true)
			if act_filter <= 0 or int(ad.get("act", 0)) == act_filter:
				ad["unlocked"] = is_anomaly_encounter_unlocked(str(ad.get("id", "")))
				out.append(ad)
	return out


func get_anomaly_encounter(encounter_id: String) -> Dictionary:
	if _anomalies_by_id.has(encounter_id):
		var copy := (_anomalies_by_id[encounter_id] as Dictionary).duplicate(true)
		copy["unlocked"] = is_anomaly_encounter_unlocked(encounter_id)
		return copy
	return {}


func is_anomaly_encounter_unlocked(encounter_id: String) -> bool:
	if not _anomalies_by_id.has(encounter_id) or GameState == null:
		return false
	var ad: Dictionary = _anomalies_by_id[encounter_id]
	for fl_v in ad.get("required_flags", []):
		if not bool(GameState.get_flag(str(fl_v), false)):
			return false
	return true


func build_anomaly_battle_context(encounter_id: String, arena_theme_override: String = "") -> Dictionary:
	## Constructs a clean, 1v1 capturable Anomaly Boss battle context ready for ArenaBattleScene!
	var ad: Dictionary = _anomalies_by_id.get(encounter_id, {})
	if ad.is_empty():
		return {}
	var sp := str(ad.get("species_id", "kindlony")).strip_edges().to_lower()
	var vk := AnomalyVariantDB.sanitize_variant(str(ad.get("variant", AnomalyVariantDB.VARIANT_ECLIPSE)))
	var lv := maxi(5, int(ad.get("level", 40)))
	var enemy_mon := GameState.create_anomaly_creature(sp, lv, vk, false) if GameState != null else {
		"species_id": sp,
		"level": lv,
		"anomaly_variant": vk,
	}
	var theme := arena_theme_override if not arena_theme_override.is_empty() else str(ad.get("arena_theme", "volcanic_cavern"))
	var capturable := bool(ad.get("is_capturable", true))
	return {
		"mode": "wild" if capturable else "trainer",
		"is_wild": capturable,
		"is_trainer_battle": not capturable,
		"is_anomaly_boss": bool(ad.get("is_boss", true)),
		"anomaly_encounter_id": encounter_id,
		"anomaly_variant": vk,
		"battle_format": str(ad.get("battle_format", "SINGLES_1V1")),
		"arena_theme": theme,
		"arena_mode": "natural",
		"show_spectators": false,
		"species_id": sp,
		"level": lv,
		"enemy_species": sp,
		"enemy_level": lv,
		"enemy_anomaly_variant": vk,
		"enemy_creature": enemy_mon,
		"encounter": enemy_mon,
		"party_roster": [enemy_mon],
		"enemy_name": str(ad.get("location_label", vk + " Anomaly")),
		"completion_flag": str(ad.get("completion_flag", "")),
	}


# ==============================================================================
# Schema & Integrity Validator (Called by BootValidator & QA Suite)
# ==============================================================================

func validate_integrity() -> Dictionary:
	var errors: Array[String] = []
	if not is_loaded:
		errors.append("world_progression.json failed to load: %s" % load_error)
		return { "ok": false, "errors": errors }

	if _towns_by_id.size() < 12:
		errors.append("Expected 12 Kindle Isles Volcanic Ring settlements, found %d" % _towns_by_id.size())
	if _routes_by_id.size() < 11:
		errors.append("Expected 11 Kindle Isles routes, found %d" % _routes_by_id.size())
	if _rest_houses_by_id.size() < 2:
		errors.append("Expected >= 2 mid-route Rest Houses, found %d" % _rest_houses_by_id.size())
	if _key_items_by_id.size() < 4:
		errors.append("Expected 4 traversal key items, found %d" % _key_items_by_id.size())
	if _landmarks_by_id.size() < 8:
		errors.append("Expected >= 8 landmarks, found %d" % _landmarks_by_id.size())
	if _mountain_paths_by_id.size() < 3:
		errors.append("Expected 3 classic mountain paths, found %d" % _mountain_paths_by_id.size())
	if _quests_by_id.size() < 18:
		errors.append("Expected >= 18 Med-Bay town quests, found %d" % _quests_by_id.size())

	# Validate all 3 classic mountain paths, their Key-Item gates, connected nodes & registered StoryFlags!
	var expected_mountains := ["amber_spine_pass", "worldhearth_ridge", "caldera_ascent"]
	for mp_id in expected_mountains:
		if not _mountain_paths_by_id.has(mp_id):
			errors.append("Missing required mountain_path: %s" % mp_id)
			continue
		var mp: Dictionary = _mountain_paths_by_id[mp_id]
		for conn_v in mp.get("connects", []):
			var cid := str(conn_v)
			if not _towns_by_id.has(cid) and not _landmarks_by_id.has(cid):
				errors.append("Mountain path '%s' connects to unknown node '%s'" % [mp_id, cid])
		for ki_v in mp.get("required_key_items", []):
			var kid := str(ki_v)
			if not _key_items_by_id.has(kid):
				errors.append("Mountain path '%s' references unknown key item '%s'" % [mp_id, kid])
		for mfl_v in mp.get("flags", []):
			var mfl := str(mfl_v)
			if not StoryFlags.is_registered(mfl):
				errors.append("Mountain path '%s' references unregistered StoryFlag '%s'" % [mp_id, mfl])
		for tier_v in mp.get("tiers", []):
			if tier_v is Dictionary:
				var td_m: Dictionary = tier_v
				var cfl := str(td_m.get("completion_flag", ""))
				if not cfl.is_empty() and not StoryFlags.is_registered(cfl):
					errors.append("Mountain tier '%s.%s' has unregistered completion_flag '%s'" % [mp_id, str(td_m.get("id", "")), cfl])
				for rfl_v in td_m.get("required_flags", []):
					if not StoryFlags.is_registered(str(rfl_v)):
						errors.append("Mountain tier '%s.%s' has unregistered required_flag '%s'" % [mp_id, str(td_m.get("id", "")), str(rfl_v)])
				for rki_v in td_m.get("required_key_items", []):
					if not _key_items_by_id.has(str(rki_v)):
						errors.append("Mountain tier '%s.%s' has unknown required_key_item '%s'" % [mp_id, str(td_m.get("id", "")), str(rki_v)])

	# Verify every required Volcanic Ring settlement exists & has distinct signature utility
	var expected_towns := [
		"fernhollow", "basalt_haven", "ochrebasin", "sparkcrag", "ashcradle",
		"bogstilt", "tideglass_cove", "frosthearth",
		"cycad_spire", "drakeperch", "rimwatch_camp", "geyserwind_hall"
	]
	var seen_utilities: Dictionary = {}
	for tid in expected_towns:
		if not _towns_by_id.has(tid):
			errors.append("Missing required town: %s" % tid)
			continue
		var td: Dictionary = _towns_by_id[tid]
		var util := str(td.get("signature_utility", "")).strip_edges()
		if util.is_empty():
			errors.append("Town %s missing signature_utility" % tid)
		elif seen_utilities.has(util):
			errors.append("Duplicate signature_utility '%s' across towns" % util)
		seen_utilities[util] = tid

	# Verify rest houses & shortcuts reference valid town_ids
	for rh_id in _rest_houses_by_id.keys():
		var rh: Dictionary = _rest_houses_by_id[rh_id] as Dictionary
		var rf := str(rh.get("from_id", ""))
		var rt := str(rh.get("to_id", ""))
		if not _towns_by_id.has(rf) or not _towns_by_id.has(rt):
			errors.append("Rest house '%s' references invalid endpoints '%s' -> '%s'" % [str(rh_id), rf, rt])
	for sc_id in _shortcuts_by_id.keys():
		var sc: Dictionary = _shortcuts_by_id[sc_id] as Dictionary
		var sf := str(sc.get("from_id", ""))
		var st := str(sc.get("to_id", ""))
		if not _towns_by_id.has(sf) or not _towns_by_id.has(st):
			errors.append("Shortcut '%s' references invalid endpoints '%s' -> '%s'" % [str(sc_id), sf, st])

	# Verify every story beat references a registered StoryFlags constant
	var acts_seen := { 1: 0, 2: 0, 3: 0 }
	var has_2v2_beat := false
	var has_1v3_trio_beat := false
	for beat in get_story_beats():
		var fl := str(beat.get("flag", ""))
		if not StoryFlags.is_registered(fl):
			errors.append("Story beat '%s' references unregistered StoryFlag '%s'" % [str(beat.get("id", "")), fl])
		var act_n := int(beat.get("act", 0))
		if acts_seen.has(act_n):
			acts_seen[act_n] = int(acts_seen[act_n]) + 1
		var fmt := str(beat.get("battle_format", ""))
		if fmt == "DOUBLES_2V2":
			has_2v2_beat = true
		elif fmt == "STORY_TRIO_BOSS_1V3":
			has_1v3_trio_beat = true

	for a_k in [1, 2, 3]:
		if int(acts_seen[a_k]) < 4:
			errors.append("Act %d has fewer than 4 story beats (%d)" % [a_k, int(acts_seen[a_k])])
	if not has_2v2_beat:
		errors.append("Missing Act II scripted DOUBLES_2V2 story beat")
	if not has_1v3_trio_beat:
		errors.append("Missing Act III STORY_TRIO_BOSS_1V3 Caldera climax beat")

	# Verify every town quest maps to a valid town_id
	for qd_v in raw_data.get("town_quests", []):
		if qd_v is Dictionary:
			var qd_c: Dictionary = qd_v as Dictionary
			var qt := str(qd_c.get("town_id", ""))
			if not _towns_by_id.has(qt):
				errors.append("Quest '%s' references invalid town_id '%s'" % [str(qd_c.get("id", "")), qt])
			var ufl := str(qd_c.get("unlock_flag", "")).strip_edges()
			if not ufl.is_empty() and not StoryFlags.is_registered(ufl):
				errors.append("Quest '%s' has unregistered unlock_flag '%s'" % [str(qd_c.get("id", "")), ufl])

	# Verify Rare & Exclusive Anomaly world encounters
	if _anomalies_by_id.size() < 6:
		errors.append("Expected >= 6 world-placed Anomaly encounters, found %d" % _anomalies_by_id.size())
	for ad_v in raw_data.get("anomaly_encounters", []):
		if ad_v is Dictionary:
			var ad_c: Dictionary = ad_v as Dictionary
			var aid := str(ad_c.get("id", ""))
			var av := str(ad_c.get("variant", ""))
			if not AnomalyVariantDB.is_valid_variant(av):
				errors.append("Anomaly encounter '%s' has invalid variant '%s'" % [aid, av])
			for rfl_v in ad_c.get("required_flags", []):
				if not StoryFlags.is_registered(str(rfl_v)):
					errors.append("Anomaly encounter '%s' references unregistered required_flag '%s'" % [aid, str(rfl_v)])
			var cfl_a := str(ad_c.get("completion_flag", "")).strip_edges()
			if not cfl_a.is_empty() and not StoryFlags.is_registered(cfl_a):
				errors.append("Anomaly encounter '%s' references unregistered completion_flag '%s'" % [aid, cfl_a])

	return {
		"ok": errors.is_empty(),
		"errors": errors,
		"town_count": _towns_by_id.size(),
		"route_count": _routes_by_id.size(),
		"mountain_path_count": _mountain_paths_by_id.size(),
		"landmark_count": _landmarks_by_id.size(),
		"story_beat_count": _beats_by_id.size(),
		"quest_count": _quests_by_id.size(),
		"anomaly_encounter_count": _anomalies_by_id.size(),
	}
