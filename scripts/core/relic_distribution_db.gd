class_name RelicDistributionDB
extends RefCounted

## Centralized Held Relic Distribution Registry Loader
## (res://scripts/core/relic_distribution_db.gd)
##
## Single source of truth for Held Relic sourcing across Acts 1-3:
##   - overworld_chest : Act 1-3 dungeon RelicChest.tscn pickups (6 dungeons)
##   - poi_reward      : Side-POI & Superboss mastery relic rewards
##   - shop            : Progression-gated Tech-Mart stock (unlock_act + required_crests)
##   - bp_exchange     : Progression-gated Battle Tower / BP Exchange stock
##   - antiquarian     : Kindle Museum Relic Antiquarian (Relic Shards + Paleodex registration)

const DISTRIBUTION_JSON_PATH: String = "res://data/held_relics_distribution.json"

const VALID_CATEGORIES: PackedStringArray = [
	"type_boost",
	"sustain",
	"realtime_tech",
	"competitive",
	"legendary_form",
]

const VALID_SOURCE_TYPES: PackedStringArray = [
	"overworld_chest",
	"poi_reward",
	"shop",
	"bp_exchange",
	"antiquarian",
]

const REQUIRED_DUNGEON_IDS: PackedStringArray = [
	"basalt_haven_fuse_crucible",
	"sparkcrag_caverns",
	"drakeperch_spire",
	"ashcradle_foundry",
	"worldhearth_descent",
	"rimwatch_ascent",
]

static var _loaded: bool = false
static var _entries: Array[Dictionary] = []
static var _by_relic_id: Dictionary = {}
static var _by_dungeon_id: Dictionary = {}
static var _by_chest_id: Dictionary = {}


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_entries.clear()
	_by_relic_id.clear()
	_by_dungeon_id.clear()
	_by_chest_id.clear()

	if not FileAccess.file_exists(DISTRIBUTION_JSON_PATH):
		push_error("[RelicDistributionDB] Missing %s" % DISTRIBUTION_JSON_PATH)
		return
	var raw := FileAccess.get_file_as_string(DISTRIBUTION_JSON_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		push_error("[RelicDistributionDB] Invalid JSON root in %s" % DISTRIBUTION_JSON_PATH)
		return
	var root := parsed as Dictionary
	var rows_v: Variant = root.get("relics", [])
	if not (rows_v is Array):
		return

	for raw_row in (rows_v as Array):
		if not (raw_row is Dictionary):
			continue
		var d := (raw_row as Dictionary).duplicate(true)
		var rid := str(d.get("relic_id", "")).strip_edges().to_lower()
		if rid.is_empty():
			continue
		d["relic_id"] = rid
		d["display_name"] = str(d.get("display_name", rid.replace("_", " ").capitalize()))
		d["category"] = str(d.get("category", "competitive")).strip_edges().to_lower()
		d["source_type"] = str(d.get("source_type", "shop")).strip_edges().to_lower()
		d["source_id"] = str(d.get("source_id", "")).strip_edges().to_lower()
		d["chest_id"] = str(d.get("chest_id", "")).strip_edges().to_lower()
		d["source_label"] = str(d.get("source_label", ""))
		d["required_species_id"] = str(d.get("required_species_id", "")).strip_edges().to_lower()
		d["antiquarian_group"] = str(d.get("antiquarian_group", "")).strip_edges().to_lower()
		d["unlock_act"] = maxi(1, int(d.get("unlock_act", 1)))
		d["required_crests"] = maxi(0, int(d.get("required_crests", 0)))
		d["price_currency"] = maxi(0, int(d.get("price_currency", 0)))
		d["price_bp"] = maxi(0, int(d.get("price_bp", 0)))
		d["price_relic_shards"] = maxi(0, int(d.get("price_relic_shards", 0)))
		d["also_in_bp_exchange"] = bool(d.get("also_in_bp_exchange", false))
		d["bp_unlock_act"] = maxi(1, int(d.get("bp_unlock_act", d["unlock_act"])))
		d["bp_required_crests"] = maxi(0, int(d.get("bp_required_crests", d["required_crests"])))
		if not (d.get("stat_hooks", null) is Array):
			d["stat_hooks"] = []
		d["desc"] = str(d.get("desc", ""))

		_entries.append(d)
		_by_relic_id[rid] = d
		if str(d["source_type"]) == "overworld_chest":
			var sid := str(d["source_id"])
			if not sid.is_empty():
				_by_dungeon_id[sid] = d
			var cid := str(d["chest_id"])
			if not cid.is_empty():
				_by_chest_id[cid] = d


static func reload() -> void:
	_loaded = false
	_ensure_loaded()


static func get_all_entries() -> Array[Dictionary]:
	_ensure_loaded()
	var out: Array[Dictionary] = []
	for e in _entries:
		out.append(e.duplicate(true))
	return out


static func get_entry(relic_id: String) -> Dictionary:
	_ensure_loaded()
	var key := relic_id.strip_edges().to_lower().replace(" ", "_")
	if _by_relic_id.has(key):
		return (_by_relic_id[key] as Dictionary).duplicate(true)
	return {}


static func has_entry(relic_id: String) -> bool:
	_ensure_loaded()
	var key := relic_id.strip_edges().to_lower().replace(" ", "_")
	return _by_relic_id.has(key)


static func get_entries_by_source(source_type: String) -> Array[Dictionary]:
	_ensure_loaded()
	var st := source_type.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for e in _entries:
		if str(e.get("source_type", "")) == st:
			out.append(e.duplicate(true))
	return out


static func get_entries_by_category(category: String) -> Array[Dictionary]:
	_ensure_loaded()
	var cat := category.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for e in _entries:
		if str(e.get("category", "")) == cat:
			out.append(e.duplicate(true))
	return out


static func get_relic_for_dungeon(dungeon_id: String) -> Dictionary:
	_ensure_loaded()
	var key := dungeon_id.strip_edges().to_lower()
	if _by_dungeon_id.has(key):
		return (_by_dungeon_id[key] as Dictionary).duplicate(true)
	return {}


static func get_entry_by_chest_id(chest_id: String) -> Dictionary:
	_ensure_loaded()
	var key := chest_id.strip_edges().to_lower()
	if _by_chest_id.has(key):
		return (_by_chest_id[key] as Dictionary).duplicate(true)
	return {}


static func get_relics_for_poi_quest(quest_id: String) -> Array[Dictionary]:
	_ensure_loaded()
	var qid := quest_id.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for e in _entries:
		if str(e.get("source_type", "")) == "poi_reward" and str(e.get("source_id", "")) == qid:
			out.append(e.duplicate(true))
	return out


static func is_relic_unlocked(entry: Dictionary, current_act: int = -1, current_crests: int = -1, use_bp_gate: bool = false) -> bool:
	var act_n := current_act
	var crest_n := current_crests
	if act_n < 0:
		act_n = GameState.main_story_act if GameState != null else 1
	if crest_n < 0:
		crest_n = GameState.crest_count if GameState != null else 0
	var req_act: int = int(entry.get("bp_unlock_act", entry.get("unlock_act", 1))) if use_bp_gate else int(entry.get("unlock_act", 1))
	var req_crests: int = int(entry.get("bp_required_crests", entry.get("required_crests", 0))) if use_bp_gate else int(entry.get("required_crests", 0))
	return act_n >= req_act and crest_n >= req_crests


static func format_lock_reason(entry: Dictionary, current_act: int = -1, current_crests: int = -1, use_bp_gate: bool = false) -> String:
	var act_n := current_act
	var crest_n := current_crests
	if act_n < 0:
		act_n = GameState.main_story_act if GameState != null else 1
	if crest_n < 0:
		crest_n = GameState.crest_count if GameState != null else 0
	var req_act: int = int(entry.get("bp_unlock_act", entry.get("unlock_act", 1))) if use_bp_gate else int(entry.get("unlock_act", 1))
	var req_crests: int = int(entry.get("bp_required_crests", entry.get("required_crests", 0))) if use_bp_gate else int(entry.get("required_crests", 0))
	var parts: Array[String] = []
	if act_n < req_act:
		var era_lbl := "TRIASSIC" if req_act <= 1 else ("JURASSIC" if req_act == 2 else "CRETACEOUS")
		parts.append("%s ERA" % era_lbl)
	if crest_n < req_crests:
		parts.append("%d CRESTS" % req_crests)
	if parts.is_empty():
		return ""
	return "LOCKED · %s" % " / ".join(parts)


static func is_antiquarian_species_registered(species_id: String, gs_override: Node = null) -> bool:
	var sp := species_id.strip_edges().to_lower()
	if sp.is_empty():
		return true
	var gs: Node = gs_override if gs_override != null else GameState
	if gs == null:
		return false
	if gs.has_method("is_species_registered"):
		return bool(gs.call("is_species_registered", sp))
	if gs.has_method("is_species_caught") and bool(gs.call("is_species_caught", sp)):
		return true
	if gs.has_method("is_species_seen") and bool(gs.call("is_species_seen", sp)):
		return true
	# Also check active party and AmberBox storage_box for base or form species IDs
	for arr_name in ["party", "storage_box"]:
		var arr_v: Variant = gs.get(arr_name)
		if arr_v is Array:
			for pm in (arr_v as Array):
				if pm is Dictionary:
					var pid := str((pm as Dictionary).get("species_id", "")).strip_edges().to_lower()
					var base_id := str((pm as Dictionary).get("base_species_id", "")).strip_edges().to_lower()
					if pid == sp or base_id == sp or pid.begins_with(sp + "_"):
						return true
	return false


static func get_shop_relic_entries(include_locked: bool = true, current_act: int = -1, current_crests: int = -1) -> Array[Dictionary]:
	_ensure_loaded()
	var out: Array[Dictionary] = []
	for e in _entries:
		if str(e.get("source_type", "")) != "shop":
			continue
		if int(e.get("price_currency", 0)) <= 0:
			continue
		var unlocked := is_relic_unlocked(e, current_act, current_crests, false)
		if not include_locked and not unlocked:
			continue
		var row := e.duplicate(true)
		row["unlocked"] = unlocked
		row["lock_reason"] = "" if unlocked else format_lock_reason(e, current_act, current_crests, false)
		out.append(row)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_un := bool(a.get("unlocked", false))
		var b_un := bool(b.get("unlocked", false))
		if a_un != b_un:
			return a_un
		if int(a.get("unlock_act", 1)) != int(b.get("unlock_act", 1)):
			return int(a.get("unlock_act", 1)) < int(b.get("unlock_act", 1))
		if int(a.get("required_crests", 0)) != int(b.get("required_crests", 0)):
			return int(a.get("required_crests", 0)) < int(b.get("required_crests", 0))
		return int(a.get("price_currency", 0)) < int(b.get("price_currency", 0))
	)
	return out


static func get_bp_exchange_relic_entries(include_locked: bool = true, current_act: int = -1, current_crests: int = -1) -> Array[Dictionary]:
	_ensure_loaded()
	var out: Array[Dictionary] = []
	for e in _entries:
		var is_primary_bp := str(e.get("source_type", "")) == "bp_exchange"
		var is_secondary_bp := bool(e.get("also_in_bp_exchange", false)) and int(e.get("price_bp", 0)) > 0
		if not is_primary_bp and not is_secondary_bp:
			continue
		if int(e.get("price_bp", 0)) <= 0:
			continue
		var use_bp_gate := is_secondary_bp and not is_primary_bp
		var unlocked := is_relic_unlocked(e, current_act, current_crests, use_bp_gate)
		if not include_locked and not unlocked:
			continue
		var row := e.duplicate(true)
		row["unlocked"] = unlocked
		row["lock_reason"] = "" if unlocked else format_lock_reason(e, current_act, current_crests, use_bp_gate)
		out.append(row)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_un := bool(a.get("unlocked", false))
		var b_un := bool(b.get("unlocked", false))
		if a_un != b_un:
			return a_un
		var a_req_c := int(a.get("bp_required_crests", a.get("required_crests", 0)))
		var b_req_c := int(b.get("bp_required_crests", b.get("required_crests", 0)))
		if a_req_c != b_req_c:
			return a_req_c < b_req_c
		return int(a.get("price_bp", 0)) < int(b.get("price_bp", 0))
	)
	return out


static func get_antiquarian_relic_entries(group_filter: String = "ALL", include_locked: bool = true, gs_override: Node = null) -> Array[Dictionary]:
	_ensure_loaded()
	var gf := group_filter.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for e in _entries:
		if str(e.get("source_type", "")) != "antiquarian":
			continue
		if gf != "all" and not gf.is_empty():
			if str(e.get("antiquarian_group", "")) != gf:
				continue
		var req_sp := str(e.get("required_species_id", ""))
		var registered := is_antiquarian_species_registered(req_sp, gs_override)
		var lock_txt := "" if registered else ("REGISTER %s IN PALEODEX" % req_sp.replace("_", " ").to_upper())
		if bool(e.get("requires_corrupted_rift_unlock", false)):
			var gs_ref: Node = gs_override
			if not is_instance_valid(gs_ref) and Engine.get_main_loop() is SceneTree:
				gs_ref = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("GameState")
			var cr_open := false
			if is_instance_valid(gs_ref):
				if gs_ref.has_method("get_side_story_step") and int(gs_ref.call("get_side_story_step", "echoes_of_the_accord")) >= 4:
					cr_open = true
				elif gs_ref.has_method("has_defeated_any_corrupted_rift_boss") and bool(gs_ref.call("has_defeated_any_corrupted_rift_boss")):
					cr_open = true
			registered = cr_open
			lock_txt = "" if registered else "CLEAR ECHOES OF THE ACCORD / CORRUPTED RIFT"
		if not include_locked and not registered:
			continue
		var row := e.duplicate(true)
		row["species_registered"] = registered
		row["unlocked"] = registered
		row["lock_reason"] = lock_txt
		out.append(row)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_un := bool(a.get("unlocked", false))
		var b_un := bool(b.get("unlocked", false))
		if a_un != b_un:
			return a_un
		var a_grp_s := str(a.get("antiquarian_group", ""))
		var b_grp_s := str(b.get("antiquarian_group", ""))
		var a_grp := 0 if a_grp_s == "orbs_origin" else (1 if a_grp_s == "arceus_plates" else 2)
		var b_grp := 0 if b_grp_s == "orbs_origin" else (1 if b_grp_s == "arceus_plates" else 2)
		if a_grp != b_grp:
			return a_grp < b_grp
		return str(a.get("display_name", "")) < str(b.get("display_name", ""))
	)
	return out


static func format_category_badge(category: String) -> String:
	match category.strip_edges().to_lower():
		"type_boost":
			return "TYPE BOOST"
		"sustain":
			return "SUSTAIN"
		"realtime_tech":
			return "REAL-TIME TECH"
		"competitive":
			return "COMPETITIVE"
		"legendary_form":
			return "LEGENDARY FORM"
		_:
			return category.replace("_", " ").to_upper()
