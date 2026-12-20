class_name TMDistributionDB
extends RefCounted

## Centralized TM & Move Manual Distribution Registry Loader
## (res://scripts/core/tm_distribution_db.gd)
##
## Single source of truth reading res://data/tm_distribution.json for:
##  - All 35 reusable TMs across Acts 1-3, Wardens, Dungeon Capsules, Side-POIs & Post-Game BP Shop
##  - Dynamic progression gating via GameState.crest_count & GameState.main_story_act
##  - Source queries (warden, overworld_capsule, poi_reward, shop, bp_exchange)

const DISTRIBUTION_JSON_PATH: String = "res://data/tm_distribution.json"
const VALID_SOURCE_TYPES: PackedStringArray = [
	"warden",
	"overworld_capsule",
	"poi_reward",
	"shop",
	"bp_exchange",
]

static var _loaded: bool = false
static var _entries_list: Array[Dictionary] = []
static var _entries_by_id: Dictionary = {}
static var _reusable_tms: bool = true


static func ensure_loaded() -> void:
	if _loaded:
		return
	reload()


static func reload() -> void:
	_loaded = true
	_entries_list.clear()
	_entries_by_id.clear()
	_reusable_tms = true
	if not FileAccess.file_exists(DISTRIBUTION_JSON_PATH):
		return
	var raw := FileAccess.get_file_as_string(DISTRIBUTION_JSON_PATH)
	if raw.strip_edges().is_empty():
		return
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var d := parsed as Dictionary
	_reusable_tms = bool(d.get("reusable_tms", true))
	var arr_v: Variant = d.get("tms", [])
	if arr_v is Array:
		for item_v in (arr_v as Array):
			if item_v is Dictionary:
				var row := (item_v as Dictionary).duplicate(true)
				var tid := str(row.get("tm_id", "")).strip_edges().to_lower()
				if tid.is_empty():
					continue
				row["tm_id"] = tid
				row["move_id"] = str(row.get("move_id", "")).strip_edges().to_lower()
				row["code"] = str(row.get("code", "TM")).strip_edges().to_upper()
				row["source_type"] = str(row.get("source_type", "shop")).strip_edges().to_lower()
				row["source_id"] = str(row.get("source_id", "")).strip_edges().to_lower()
				row["power_tier"] = clampi(int(row.get("power_tier", 1)), 1, 4)
				row["unlock_act"] = clampi(int(row.get("unlock_act", 1)), 1, 3)
				row["required_crests"] = maxi(0, int(row.get("required_crests", 0)))
				row["price_currency"] = maxi(0, int(row.get("price_currency", 0)))
				row["price_bp"] = maxi(0, int(row.get("price_bp", 0)))
				_entries_list.append(row)
				_entries_by_id[tid] = row


static func are_tms_reusable() -> bool:
	ensure_loaded()
	return _reusable_tms


static func get_all_entries() -> Array[Dictionary]:
	ensure_loaded()
	var out: Array[Dictionary] = []
	for e in _entries_list:
		out.append(e.duplicate(true))
	return out


static func get_entry(tm_id: String) -> Dictionary:
	ensure_loaded()
	var clean := tm_id.strip_edges().to_lower()
	if _entries_by_id.has(clean):
		return (_entries_by_id[clean] as Dictionary).duplicate(true)
	return {}


static func has_entry(tm_id: String) -> bool:
	ensure_loaded()
	return _entries_by_id.has(tm_id.strip_edges().to_lower())


static func get_entries_by_source(source_type: String) -> Array[Dictionary]:
	ensure_loaded()
	var st := source_type.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for e in _entries_list:
		if str(e.get("source_type", "")) == st:
			out.append(e.duplicate(true))
	return out


static func get_tm_for_dungeon(dungeon_id: String) -> Dictionary:
	ensure_loaded()
	var did := dungeon_id.strip_edges().to_lower()
	for e in _entries_list:
		if str(e.get("source_type", "")) == "overworld_capsule" and str(e.get("source_id", "")) == did:
			return e.duplicate(true)
	return {}


static func get_tm_for_poi_quest(quest_id: String) -> Dictionary:
	ensure_loaded()
	var qid := quest_id.strip_edges().to_lower()
	for e in _entries_list:
		if str(e.get("source_type", "")) == "poi_reward" and str(e.get("source_id", "")) == qid:
			return e.duplicate(true)
	return {}


static func is_tm_unlocked(entry: Dictionary, current_act: int, current_crests: int) -> bool:
	var req_act := int(entry.get("unlock_act", 1))
	var req_crests := int(entry.get("required_crests", 0))
	return current_act >= req_act and current_crests >= req_crests


static func format_lock_reason(entry: Dictionary, current_act: int, current_crests: int) -> String:
	var req_act := int(entry.get("unlock_act", 1))
	var req_crests := int(entry.get("required_crests", 0))
	var parts: Array[String] = []
	if current_act < req_act:
		var era_lbl := "TRIASSIC" if req_act <= 1 else ("JURASSIC" if req_act == 2 else "CRETACEOUS")
		parts.append("%s ERA" % era_lbl)
	if current_crests < req_crests:
		parts.append("%d CREST%s" % [req_crests, "" if req_crests == 1 else "S"])
	if parts.is_empty():
		return "UNLOCKED"
	return "LOCKED · %s" % " & ".join(parts)


static func get_shop_tm_entries(include_locked: bool = true, current_act: int = -1, current_crests: int = -1) -> Array[Dictionary]:
	ensure_loaded()
	var eff_act := current_act if current_act >= 1 else (GameState.main_story_act if GameState != null else 1)
	var eff_crests := current_crests if current_crests >= 0 else (GameState.crest_count if GameState != null else 0)
	var out: Array[Dictionary] = []
	for e in _entries_list:
		if str(e.get("source_type", "")) != "shop":
			continue
		if int(e.get("price_currency", 0)) <= 0:
			continue
		var unlocked := is_tm_unlocked(e, eff_act, eff_crests)
		if include_locked or unlocked:
			var row := e.duplicate(true)
			row["unlocked"] = unlocked
			row["lock_reason"] = format_lock_reason(e, eff_act, eff_crests)
			out.append(row)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["unlock_act"]) != int(b["unlock_act"]):
			return int(a["unlock_act"]) < int(b["unlock_act"])
		if int(a["required_crests"]) != int(b["required_crests"]):
			return int(a["required_crests"]) < int(b["required_crests"])
		return str(a["code"]) < str(b["code"])
	)
	return out


static func get_bp_exchange_tm_entries(include_locked: bool = true, current_act: int = -1, current_crests: int = -1) -> Array[Dictionary]:
	ensure_loaded()
	var eff_act := current_act if current_act >= 1 else (GameState.main_story_act if GameState != null else 1)
	var eff_crests := current_crests if current_crests >= 0 else (GameState.crest_count if GameState != null else 0)
	var out: Array[Dictionary] = []
	for e in _entries_list:
		var st := str(e.get("source_type", ""))
		if int(e.get("price_bp", 0)) <= 0:
			continue
		# Battle Tower BP Exchange carries all bp_exchange TMs plus high-tier competitive TMs (tier >= 3)
		if st != "bp_exchange" and int(e.get("power_tier", 1)) < 3:
			continue
		var unlocked := is_tm_unlocked(e, eff_act, eff_crests)
		if include_locked or unlocked:
			var row := e.duplicate(true)
			row["unlocked"] = unlocked
			row["lock_reason"] = format_lock_reason(e, eff_act, eff_crests)
			out.append(row)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_bp_ex := 0 if str(a["source_type"]) == "bp_exchange" else 1
		var b_bp_ex := 0 if str(b["source_type"]) == "bp_exchange" else 1
		if a_bp_ex != b_bp_ex:
			return a_bp_ex < b_bp_ex
		if int(a["required_crests"]) != int(b["required_crests"]):
			return int(a["required_crests"]) < int(b["required_crests"])
		return int(a["price_bp"]) < int(b["price_bp"])
	)
	return out


static func format_tm_display_title(entry: Dictionary) -> String:
	var code := str(entry.get("code", "TM")).to_upper()
	var mid := str(entry.get("move_id", "")).strip_edges().to_lower()
	var mv := MoveDatabase.get_move(mid) if MoveDatabase != null else null
	var mv_name := mv.display_name if mv != null else mid.replace("_", " ").capitalize()
	return "%s %s" % [code, mv_name]
