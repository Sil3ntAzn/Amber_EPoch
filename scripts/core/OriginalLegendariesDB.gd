class_name OriginalLegendariesDB
extends RefCounted

## Single Source of Truth for Amber Epoch's 13 Standardized Original Legendaries & Mythicals
## (res://data/original_legendaries.json).
## Tiers:
##   - Era Sovereigns (670-680 BST)  : pyrotitan, zephyrodon, kretaclaw  (+ PRML Primal Awakening)
##   - Biome Guardians (580-600 BST) : glaciopleur, fulguiraptor, mireloth, sylvasaur
##   - Accord Constructs (580-600)   : bronzolith, aetherwing, ochregeist
##   - Mythical Anomalies (600-680)  : ambrix, chicxulux, accordia       (accordia + PRML Primal Awakening)

const DATA_PATH: String = "res://data/original_legendaries.json"
const PRIMAL_CAPABLE_IDS: PackedStringArray = [
	"pyrotitan",
	"zephyrodon",
	"kretaclaw",
	"accordia",
]

static var _loaded: bool = false
static var _order: Array[String] = []
static var _entries: Dictionary = {}
static var _by_shrine_id: Dictionary = {}
static var _by_plaque_id: Dictionary = {}
static var _by_sig_move: Dictionary = {}


static func reload() -> void:
	_loaded = false
	_ensure_loaded()


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_order.clear()
	_entries.clear()
	_by_shrine_id.clear()
	_by_plaque_id.clear()
	_by_sig_move.clear()

	if not FileAccess.file_exists(DATA_PATH):
		return
	var raw := FileAccess.get_file_as_string(DATA_PATH)
	if raw.strip_edges().is_empty():
		return
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var root := parsed as Dictionary
	var leg_dict: Variant = root.get("legendaries", {})
	if not (leg_dict is Dictionary):
		return
	var ord_raw: Variant = root.get("legendary_order", [])
	if ord_raw is Array and not (ord_raw as Array).is_empty():
		for item in (ord_raw as Array):
			var sid := str(item).strip_edges().to_lower()
			if (leg_dict as Dictionary).has(sid):
				_order.append(sid)
	for k_raw in (leg_dict as Dictionary).keys():
		var sid := str(k_raw).strip_edges().to_lower()
		var entry: Dictionary = ((leg_dict as Dictionary)[k_raw] as Dictionary).duplicate(true)
		_entries[sid] = entry
		if not _order.has(sid):
			_order.append(sid)
		var sh_id := str(entry.get("shrine_id", "")).strip_edges().to_lower()
		if not sh_id.is_empty():
			_by_shrine_id[sh_id] = sid
		var pq_id := str(entry.get("trophy_plaque_id", "")).strip_edges().to_lower()
		if not pq_id.is_empty():
			_by_plaque_id[pq_id] = sid
		var sm_id := str(entry.get("signature_move_id", "")).strip_edges().to_lower()
		if not sm_id.is_empty():
			_by_sig_move[sm_id] = sid


static func get_all_ids() -> Array[String]:
	_ensure_loaded()
	return _order.duplicate()


static func is_original_legendary(species_id: String) -> bool:
	_ensure_loaded()
	return _entries.has(species_id.strip_edges().to_lower())


static func get_entry(species_id: String) -> Dictionary:
	_ensure_loaded()
	var k := species_id.strip_edges().to_lower()
	if _entries.has(k):
		return (_entries[k] as Dictionary).duplicate(true)
	return {}


static func get_entry_by_shrine_id(shrine_id: String) -> Dictionary:
	_ensure_loaded()
	var k := shrine_id.strip_edges().to_lower()
	if _by_shrine_id.has(k):
		return get_entry(str(_by_shrine_id[k]))
	return {}


static func get_entry_by_plaque_id(plaque_id: String) -> Dictionary:
	_ensure_loaded()
	var k := plaque_id.strip_edges().to_lower()
	if _by_plaque_id.has(k):
		return get_entry(str(_by_plaque_id[k]))
	return {}


static func get_species_id_for_signature_move(move_id: String) -> String:
	_ensure_loaded()
	return str(_by_sig_move.get(move_id.strip_edges().to_lower(), ""))


static func get_all_signature_move_ids() -> Array[String]:
	_ensure_loaded()
	var out: Array[String] = []
	for sid in _order:
		var m := str((_entries[sid] as Dictionary).get("signature_move_id", "")).strip_edges().to_lower()
		if not m.is_empty():
			out.append(m)
	return out


static func get_all_ability_ids() -> Array[String]:
	_ensure_loaded()
	var out: Array[String] = []
	for sid in _order:
		var a := str((_entries[sid] as Dictionary).get("ability_id", "")).strip_edges().to_lower()
		if not a.is_empty():
			out.append(a)
	return out


static func get_all_trophy_plaques() -> Array[Dictionary]:
	_ensure_loaded()
	var out: Array[Dictionary] = []
	for sid in _order:
		var e: Dictionary = _entries[sid] as Dictionary
		out.append({
			"plaque_id": str(e.get("trophy_plaque_id", "plaque_orig_%s" % sid)),
			"species_id": sid,
			"display_name": str(e.get("display_name", sid.capitalize())),
			"title": str(e.get("trophy_plaque_title", sid.to_upper())),
			"tier": str(e.get("tier", "")),
			"location": str(e.get("shrine_title", e.get("habitat", "Kindle Isles"))),
			"icon_path": str(e.get("trophy_icon_path", "res://assets/ui/icons/plaque_orig_%s.png" % sid)),
			"accent_color": str(e.get("accent_color", "#F4A236")),
		})
	return out


static func build_species_base_entry(species_id: String) -> Dictionary:
	var e := get_entry(species_id)
	if e.is_empty():
		return {}
	return {
		"species_id": str(e["species_id"]),
		"dex_id": int(e.get("dex_id", 152)),
		"display_name": str(e.get("display_name", species_id.capitalize())),
		"types": (e.get("types", ["Dragon"]) as Array).duplicate(),
		"base_stats": (e.get("base_stats", {}) as Dictionary).duplicate(true),
		"prml_stat_boosts": (e.get("prml_stat_boosts", {}) as Dictionary).duplicate(true),
		"abilities": [str(e.get("ability_id", "pressure"))],
		"hidden_ability": str(e.get("hidden_ability_id", e.get("ability_id", "pressure"))),
		"era_tag": str(e.get("era_tag", "Post-Game")),
		"category": str(e.get("category", "Legendary")),
		"tier": str(e.get("tier", "era_sovereign")),
		"is_legendary": true,
		"is_mythical": str(e.get("category", "")).to_lower() == "mythical",
		"is_original_legendary": true,
		"primal_form_id": str(e.get("primal_form_id", "")),
		"signature_move_id": str(e.get("signature_move_id", "")),
		"sprite_path": str(e.get("sprite_path", "res://assets/sprites/%s.png" % species_id)),
		"lore": str(e.get("lore", "")),
		"blurb": str(e.get("lore", "")),
		"habitat": str(e.get("habitat", "Kindle Isles")),
		"catch_rate": 3,
		"base_exp": 300 if int(e.get("bst", 600)) >= 660 else 270,
	}


static func get_learnset_for_species(species_id: String) -> Array:
	var e := get_entry(species_id)
	if e.is_empty():
		return []
	var raw_ls: Variant = e.get("learnset", [])
	return (raw_ls as Array).duplicate(true) if raw_ls is Array else []


static func has_primal_form(species_id: String) -> bool:
	var e := get_entry(species_id)
	return not str(e.get("primal_form_id", "")).strip_edges().is_empty()


static func get_prml_stat_boosts(species_id: String) -> Dictionary:
	var e := get_entry(species_id)
	if e.is_empty():
		return {}
	var raw: Variant = e.get("prml_stat_boosts", {})
	if not (raw is Dictionary) or (raw as Dictionary).is_empty():
		return {}
	var d := raw as Dictionary
	return {
		"hp": int(d.get("hp", 0)),
		"atk": int(d.get("atk", 0)),
		"def": int(d.get("def", 0)),
		"sp_atk": int(d.get("sp_atk", 0)),
		"sp_def": int(d.get("sp_def", 0)),
		"spd": int(d.get("spd", 0)),
	}


static func get_prml_boosted_base_stats(species_id: String) -> Dictionary:
	var e := get_entry(species_id)
	if e.is_empty():
		return {}
	var base: Dictionary = (e.get("base_stats", {}) as Dictionary)
	var boosts := get_prml_stat_boosts(species_id)
	var out: Dictionary = {}
	for sk in ["hp", "atk", "def", "sp_atk", "sp_def", "spd"]:
		out[sk] = int(base.get(sk, 60)) + int(boosts.get(sk, 0))
	return out


static func get_primal_vfx_boost_for_battler(battler: Node) -> float:
	## Grants a 1.35x VFX scale/intensity boost when a Primal Awakening Sovereign or Accordia is active!
	if battler == null or not is_instance_valid(battler):
		return 1.0
	var cf := str(battler.get("current_form_id")).strip_edges().to_lower() if "current_form_id" in battler else ""
	if cf in ["pyrotitan_primal", "zephyrodon_primal", "kretaclaw_primal", "accordia_primal"]:
		return 1.35
	var is_prml := bool(battler.get("is_primal_awakened")) if "is_primal_awakened" in battler else false
	var sp := str(battler.get("species_id")).strip_edges().to_lower() if "species_id" in battler else ""
	if is_prml and PRIMAL_CAPABLE_IDS.has(sp):
		return 1.35
	return 1.0
