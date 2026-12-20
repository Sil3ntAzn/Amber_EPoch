class_name ExclusiveAnomaliesDB
extends RefCounted

## Shadow & Spin-Off Exclusive Anomalies Registry Loader
## (res://scripts/core/exclusive_anomalies_db.gd)
##
## Single source of truth loaded from res://data/exclusive_anomalies.json for:
##   1. shadow_lugia   (XD001 — Psychic/Flying, is_shadow=true, shadow_blast)
##   2. shadow_ho_oh   (Fire/Flying, is_shadow=true, sacred_fire_plus)
##   3. primal_dialga  (Steel/Dragon, is_shadow=true, roar_of_time_dark)
##   4. armored_mewtwo (Psychic/Steel, Mewtwo + suppressor_armor Held Relic form)
##   5. crystal_onix   (Ice/Rock, water_absorb, static spawn in SparkcragCaverns.tscn)

const DATA_PATH: String = "res://data/exclusive_anomalies.json"
const SHADOW_OUTGOING_DAMAGE_MULT: float = 1.20
const SHADOW_DEFENSE_MULT: float = 0.90
const SHADOW_FLAME_PRIMARY: Color = Color("#4A0E4E")
const SHADOW_FLAME_SECONDARY: Color = Color("#E63946")

static var _loaded: bool = false
static var _by_id: Dictionary = {}
static var _order: Array[String] = []
static var _shadow_aura_cfg: Dictionary = {}


static func reload() -> void:
	_loaded = false
	_ensure_loaded()


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_by_id.clear()
	_order.clear()
	_shadow_aura_cfg.clear()

	if not FileAccess.file_exists(DATA_PATH):
		return
	var raw := FileAccess.get_file_as_string(DATA_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var root := parsed as Dictionary
	if root.get("shadow_aura") is Dictionary:
		_shadow_aura_cfg = (root["shadow_aura"] as Dictionary).duplicate(true)
	for raw_e in (root.get("anomalies", []) as Array):
		if not (raw_e is Dictionary):
			continue
		var d := (raw_e as Dictionary).duplicate(true)
		var sid := str(d.get("species_id", "")).strip_edges().to_lower()
		if sid.is_empty():
			continue
		d["species_id"] = sid
		d["is_exclusive_anomaly"] = true
		d["is_shadow"] = bool(d.get("is_shadow", false))
		_by_id[sid] = d
		_order.append(sid)


static func is_exclusive_anomaly(species_id: String) -> bool:
	_ensure_loaded()
	return _by_id.has(species_id.strip_edges().to_lower())


static func is_shadow_species(species_id: String) -> bool:
	_ensure_loaded()
	var k := species_id.strip_edges().to_lower()
	if _by_id.has(k):
		return bool((_by_id[k] as Dictionary).get("is_shadow", false))
	return false


static func get_all_ids() -> Array[String]:
	_ensure_loaded()
	return _order.duplicate()


static func get_entry(species_id: String) -> Dictionary:
	_ensure_loaded()
	var k := species_id.strip_edges().to_lower()
	if _by_id.has(k):
		return (_by_id[k] as Dictionary).duplicate(true)
	return {}


static func get_corrupted_rift_entries() -> Array[Dictionary]:
	_ensure_loaded()
	var out: Array[Dictionary] = []
	for sid in _order:
		var d: Dictionary = _by_id[sid] as Dictionary
		if bool(d.get("corrupted_rift_boss", false)):
			out.append(d.duplicate(true))
	return out


static func get_shadow_form_for_base_species(base_species_id: String) -> String:
	_ensure_loaded()
	var b := base_species_id.strip_edges().to_lower()
	for sid in _order:
		var d: Dictionary = _by_id[sid] as Dictionary
		if str(d.get("required_relic", "")) == "shadow_core" and str(d.get("base_species_id", "")) == b:
			return sid
	return ""


static func get_shadow_aura_config() -> Dictionary:
	_ensure_loaded()
	return _shadow_aura_cfg.duplicate(true)


static func build_species_base_entry(species_id: String) -> Dictionary:
	var e := get_entry(species_id)
	if e.is_empty():
		return {}
	var ab := str(e.get("ability_id", "pressure")).strip_edges().to_lower()
	var bs: Dictionary = (e.get("base_stats", {}) as Dictionary).duplicate(true)
	return {
		"species_id": str(e["species_id"]),
		"dex_id": int(e.get("dex_id", 10000)),
		"display_name": str(e.get("display_name", str(e["species_id"]).capitalize())),
		"base_species_id": str(e.get("base_species_id", e["species_id"])),
		"types": (e.get("types", ["Psychic"]) as Array).duplicate(),
		"base_stats": bs,
		"abilities": [ab],
		"ability": ab,
		"ability_id": ab,
		"hidden_ability": ab,
		"signature_move": str(e.get("signature_move", "")),
		"moves": (e.get("moves", []) as Array).duplicate(),
		"learnset": (e.get("learnset", []) as Array).duplicate(true),
		"is_shadow": bool(e.get("is_shadow", false)),
		"is_legendary": bool(e.get("is_legendary", false)),
		"is_exclusive_anomaly": true,
		"era_tag": str(e.get("era_tag", "Anomaly")),
		"habitat": str(e.get("habitat", "Kindle Isles")),
		"sprite_path": str(e.get("sprite_path", "")),
		"lore": str(e.get("lore", "")),
	}


static func get_learnset_for_species(species_id: String) -> Array:
	var e := get_entry(species_id)
	if e.is_empty():
		return []
	return (e.get("learnset", []) as Array).duplicate(true)
