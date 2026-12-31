class_name PostgameEncounterManager
extends RefCounted

## Post-Game Second Region Encounter & Outbreak Manager (res://systems/postgame_encounter_manager.gd).
## Drives:
##  1. Fusion Archipelago wild encounters (Lv. 65-95) from res://assets/ported_dex/habitats.json:
##     unfused ported Pokémon by default, with an optional 5% wild-fusion anomaly roll in Distortion Zones.
##  2. Post-game Rival Fusion Master teams mixing dual-fused aces and unfused ported classics.
##  3. Rotating Mesozoic Basin Temporal Rift Outbreaks scattering unfused ported species across
##     original routes once the Fusion Region is unlocked (highlighted on WorldMapPopup).

const DEFAULT_HABITATS_PATH: String = "res://assets/ported_dex/habitats.json"
const DEFAULT_DISTORTION_ANOMALY_CHANCE: float = 0.05

const FUSION_MASTER_ROSTERS: Dictionary = {
	"master_helix": {
		"trainer_id": "fusion_master_helix",
		"display_name": "Fusion Master Helix",
		"title": "SPLICE ARCHITECT",
		"base_level": 76,
		"arena_theme": "coastal",
		"reward_currency": 6500,
		"team": [
			{ "fused": false, "species_id": "lapras",    "level_offset": -2, "held_item": "leftovers" },
			{ "fused": true,  "head_id": "scizor",       "body_id": "metagross", "level_offset": 0, "held_item": "life_orb" },
			{ "fused": false, "species_id": "blastoise", "level_offset": 1,  "held_item": "chrono_capacitor" },
			{ "fused": true,  "head_id": "charizard",    "body_id": "dragonite", "level_offset": 3, "held_item": "primal_fang" },
		],
	},
	"master_umbra": {
		"trainer_id": "fusion_master_umbra",
		"display_name": "Fusion Master Umbra",
		"title": "DISTORTION SEER",
		"base_level": 84,
		"arena_theme": "ruins",
		"reward_currency": 8200,
		"team": [
			{ "fused": false, "species_id": "gengar",    "level_offset": -2, "held_item": "focus_sash" },
			{ "fused": true,  "head_id": "gengar",       "body_id": "tyranitar", "level_offset": 0, "held_item": "life_orb" },
			{ "fused": false, "species_id": "venusaur",  "level_offset": 1,  "held_item": "leftovers" },
			{ "fused": true,  "head_id": "metagross",    "body_id": "dragonite", "level_offset": 4, "held_item": "resonance_amp" },
		],
	},
	"master_vex_apex": {
		"trainer_id": "fusion_master_vex_apex",
		"display_name": "Sovereign Rival Rory",
		"title": "ARCHIPELAGO APEX",
		"base_level": 91,
		"arena_theme": "volcanic",
		"reward_currency": 12000,
		"team": [
			{ "fused": false, "species_id": "scizor",    "level_offset": -3, "held_item": "life_orb" },
			{ "fused": true,  "head_id": "charizard",    "body_id": "blastoise", "level_offset": -1, "held_item": "amber_heart" },
			{ "fused": false, "species_id": "tyranitar", "level_offset": 0,  "held_item": "leftovers" },
			{ "fused": true,  "head_id": "dragonite",    "body_id": "metagross", "level_offset": 2, "held_item": "primal_fang" },
			{ "fused": true,  "head_id": "gengar",       "body_id": "charizard", "level_offset": 4, "held_item": "focus_sash" },
		],
	},
}

static var _loaded: bool = false
static var _fusion_habitats: Dictionary = {}
static var _mesozoic_outbreak_pools: Dictionary = {}


static func _get_game_state() -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("GameState")
	return null


static func reset_manager() -> void:
	_loaded = false
	_fusion_habitats.clear()
	_mesozoic_outbreak_pools.clear()


static func load_habitats(json_path: String = DEFAULT_HABITATS_PATH) -> bool:
	_fusion_habitats.clear()
	_mesozoic_outbreak_pools.clear()
	_loaded = true

	if not FileAccess.file_exists(json_path):
		return false
	var raw_text: String = FileAccess.get_file_as_string(json_path)
	if raw_text.strip_edges().is_empty():
		return false

	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		return false

	var root: Dictionary = parsed as Dictionary
	var raw_fh: Variant = root.get("fusion_region_habitats", {})
	if raw_fh is Dictionary:
		for raw_k in (raw_fh as Dictionary).keys():
			var val: Variant = (raw_fh as Dictionary)[raw_k]
			if val is Dictionary:
				_fusion_habitats[str(raw_k).strip_edges().to_lower()] = (val as Dictionary).duplicate(true)

	var raw_ob: Variant = root.get("mesozoic_rift_outbreaks", {})
	if raw_ob is Dictionary:
		for raw_k in (raw_ob as Dictionary).keys():
			var val: Variant = (raw_ob as Dictionary)[raw_k]
			if val is Dictionary:
				_mesozoic_outbreak_pools[str(raw_k).strip_edges().to_lower()] = (val as Dictionary).duplicate(true)

	return not _fusion_habitats.is_empty()


static func ensure_loaded() -> void:
	if not _loaded:
		load_habitats(DEFAULT_HABITATS_PATH)


static func get_habitat_table(zone_id: String) -> Dictionary:
	ensure_loaded()
	var key := zone_id.strip_edges().to_lower()
	if _fusion_habitats.has(key):
		return (_fusion_habitats[key] as Dictionary).duplicate(true)
	return {}


static func get_all_fusion_habitat_ids() -> Array[String]:
	ensure_loaded()
	var out: Array[String] = []
	for k in _fusion_habitats.keys():
		out.append(str(k))
	return out


static func get_all_outbreak_pool_zones() -> Array[String]:
	ensure_loaded()
	var out: Array[String] = []
	for k in _mesozoic_outbreak_pools.keys():
		out.append(str(k))
	return out


static func roll_fusion_region_encounter(
	zone_id: String,
	force_anomaly: bool = false,
	force_shiny: bool = false
) -> Dictionary:
	ensure_loaded()
	PortedDexLoader.ensure_loaded()

	var key := zone_id.strip_edges().to_lower()
	var table: Dictionary = _fusion_habitats.get(key, {}) as Dictionary
	if table.is_empty():
		if _fusion_habitats.has("splice_port"):
			key = "splice_port"
			table = _fusion_habitats[key] as Dictionary
		else:
			return {}

	var pool: Array = table.get("pool", []) as Array
	if pool.is_empty():
		return {}

	var min_lvl: int = clampi(int(table.get("min_lvl", 65)), 65, 95)
	var max_lvl: int = clampi(int(table.get("max_lvl", 75)), min_lvl, 95)
	var rolled_lvl: int = randi_range(min_lvl, max_lvl)

	var primary_species: String = _pick_weighted_species(pool, "")
	if primary_species.is_empty():
		return {}

	var gs := _get_game_state()
	var is_shiny: bool = force_shiny or (gs != null and gs.has_method("roll_is_shiny") and bool(gs.call("roll_is_shiny")))

	var anomaly_chance: float = clampf(float(table.get("distortion_anomaly_chance", 0.0)), 0.0, 1.0)
	var is_anomaly: bool = force_anomaly or (anomaly_chance > 0.0 and randf() < anomaly_chance)

	var encounter_mon: Dictionary = {}
	if is_anomaly and pool.size() >= 2:
		var secondary_species: String = _pick_weighted_species(pool, primary_species)
		if not secondary_species.is_empty() and secondary_species != primary_species:
			encounter_mon = create_fused_creature(primary_species, secondary_species, rolled_lvl, is_shiny, true)

	if encounter_mon.is_empty():
		# Keep distortion odds and the hand-picked fusion donors unchanged.
		var residents := preload("res://systems/field_species.gd").residents(key)
		if not residents.is_empty() and randf() < 0.50:
			primary_species = residents.pick_random()
		encounter_mon = _build_unfused_creature(primary_species, rolled_lvl, is_shiny)

	encounter_mon["origin_zone"] = key
	encounter_mon["region_id"] = "fusion_region"
	encounter_mon["arena_theme"] = str(table.get("arena_theme", "coastal"))
	return encounter_mon


static func roll_fusion_region_dual_variant_encounter(
	zone_id: String,
	preferred_variant: String = "",
	force_shiny: bool = false
) -> Dictionary:
	## Rolls a guaranteed wild Dual-Variant Fused Creature encounter in the Post-Game Fusion Region,
	## assigning either BADASS or REFERENCE sprite variants (respecting FusionSpriteBuilder).
	var enc := roll_fusion_region_encounter(zone_id, true, force_shiny)
	if enc.is_empty():
		return enc
	var chosen_var := preferred_variant.strip_edges().to_lower()
	if chosen_var != FusionSpriteBuilder.VARIANT_BADASS and chosen_var != FusionSpriteBuilder.VARIANT_REFERENCE:
		chosen_var = FusionSpriteBuilder.VARIANT_BADASS if (randi() % 2 == 0) else FusionSpriteBuilder.VARIANT_REFERENCE
	enc["fusion_sprite_variant"] = chosen_var
	enc["fusion_sprite_index"] = 0 if chosen_var == FusionSpriteBuilder.VARIANT_BADASS else 1
	return enc


static func create_fused_creature(
	head_species_id: String,
	body_species_id: String,
	level: int = 75,
	is_shiny: bool = false,
	is_wild_anomaly: bool = false,
	variant_override: String = ""
) -> Dictionary:
	PortedDexLoader.ensure_loaded()
	var clean_lvl: int = clampi(level, 1, 100)
	var head_base: Dictionary = _build_unfused_creature(head_species_id, clean_lvl, is_shiny)
	var body_base: Dictionary = _build_unfused_creature(body_species_id, clean_lvl, false)

	var h_input: Dictionary = _to_fusion_system_input(head_base)
	var b_input: Dictionary = _to_fusion_system_input(body_base)
	var spliced: Dictionary = FusionSystem.splice_monsters(h_input, b_input, true)

	var raw_stats: Dictionary = spliced.get("base_stats", {}) as Dictionary
	var norm_stats: Dictionary = {
		"hp":     maxi(1, int(raw_stats.get("hp", 75))),
		"atk":    maxi(1, int(raw_stats.get("atk", 75))),
		"def":    maxi(1, int(raw_stats.get("def", 75))),
		"sp_atk": maxi(1, int(raw_stats.get("spa", 75))),
		"sp_def": maxi(1, int(raw_stats.get("spd", 75))),
		"spd":    maxi(1, int(raw_stats.get("spe", 75))),
	}

	var clean_head: String = str(head_base.get("species_id", head_species_id)).strip_edges().to_lower()
	var clean_body: String = str(body_base.get("species_id", body_species_id)).strip_edges().to_lower()
	var chosen_variant := variant_override.strip_edges().to_lower()
	if chosen_variant != FusionSpriteBuilder.VARIANT_BADASS and chosen_variant != FusionSpriteBuilder.VARIANT_REFERENCE:
		if is_wild_anomaly:
			chosen_variant = FusionSpriteBuilder.VARIANT_BADASS if (randi() % 2 == 0) else FusionSpriteBuilder.VARIANT_REFERENCE
		else:
			chosen_variant = FusionSpriteBuilder.VARIANT_BADASS
	var gs := _get_game_state()
	var fused_dict: Dictionary = {
		"species_id": "%s_%s" % [clean_head, clean_body],
		"display_name": str(spliced.get("name", "%s%s" % [clean_head.left(4).capitalize(), clean_body.right(4)])),
		"is_nicknamed": false,
		"is_fused": true,
		"is_wild_fusion_anomaly": is_wild_anomaly,
		"head_id": clean_head,
		"body_id": clean_body,
		"head_species_id": clean_head,
		"body_species_id": clean_body,
		"head_dex_id": PortedDexLoader.get_dex_id_for_species(clean_head),
		"body_dex_id": PortedDexLoader.get_dex_id_for_species(clean_body),
		"fusion_sprite_variant": chosen_variant,
		"fusion_sprite_index": 0 if chosen_variant == FusionSpriteBuilder.VARIANT_BADASS else 1,
		"original_head_snapshot": head_base.duplicate(true),
		"original_body_snapshot": body_base.duplicate(true),
		"types": (spliced.get("types", ["Normal"]) as Array).duplicate(),
		"level": clean_lvl,
		"exp": 0,
		"nature": str(head_base.get("nature", "hardy")),
		"base_stats": norm_stats,
		"moves": (spliced.get("moves", ["tackle"]) as Array).duplicate(),
		"evs": { "hp": 0, "atk": 0, "def": 0, "sp_atk": 0, "sp_def": 0, "spd": 0 },
		"held_item": "",
		"status": "",
		"ability": str(spliced.get("active_ability", head_base.get("ability", ""))),
		"is_shiny": is_shiny or bool(spliced.get("shiny", false)),
		"move_cooldowns": {},
	}
	if gs != null and gs.has_method("_normalize_creature_dict"):
		var normalized: Dictionary = gs.call("_normalize_creature_dict", fused_dict)
		normalized["is_fused"] = true
		normalized["is_wild_fusion_anomaly"] = is_wild_anomaly
		normalized["head_id"] = clean_head
		normalized["body_id"] = clean_body
		normalized["head_dex_id"] = PortedDexLoader.get_dex_id_for_species(clean_head)
		normalized["body_dex_id"] = PortedDexLoader.get_dex_id_for_species(clean_body)
		return normalized
	return fused_dict


static func get_all_fusion_master_ids() -> Array[String]:
	var out: Array[String] = []
	for k in FUSION_MASTER_ROSTERS.keys():
		out.append(str(k))
	return out


static func get_fusion_master_metadata(master_id: String) -> Dictionary:
	var key := master_id.strip_edges().to_lower()
	if FUSION_MASTER_ROSTERS.has(key):
		return (FUSION_MASTER_ROSTERS[key] as Dictionary).duplicate(true)
	return (FUSION_MASTER_ROSTERS["master_helix"] as Dictionary).duplicate(true)


static func build_fusion_master_roster(master_id: String, level_override: int = -1) -> Array[Dictionary]:
	PortedDexLoader.ensure_loaded()
	var meta := get_fusion_master_metadata(master_id)
	var base_lvl: int = clampi(level_override if level_override > 0 else int(meta.get("base_level", 80)), 65, 95)
	var roster: Array[Dictionary] = []

	for raw_slot in (meta.get("team", []) as Array):
		if not (raw_slot is Dictionary):
			continue
		var slot: Dictionary = raw_slot as Dictionary
		var mon_lvl: int = clampi(base_lvl + int(slot.get("level_offset", 0)), 65, 95)
		var mon: Dictionary = {}
		if bool(slot.get("fused", false)):
			mon = create_fused_creature(
				str(slot.get("head_id", "charizard")),
				str(slot.get("body_id", "dragonite")),
				mon_lvl,
				false,
				false
			)
		else:
			mon = _build_unfused_creature(str(slot.get("species_id", "lapras")), mon_lvl, false)
		var held := str(slot.get("held_item", "")).strip_edges().to_lower()
		if not held.is_empty():
			mon["held_item"] = held
		roster.append(mon)

	return roster


static func rotate_temporal_outbreaks(outbreak_count: int = 3, auto_save: bool = false) -> Dictionary:
	ensure_loaded()
	PortedDexLoader.ensure_loaded()
	var gs := _get_game_state()
	if gs == null or not bool(gs.call("is_fusion_region_unlocked")):
		return {}

	var candidates: Array[String] = []
	for raw_zone in _mesozoic_outbreak_pools.keys():
		var z_id := str(raw_zone).strip_edges().to_lower()
		# Prefer zones represented on WorldMapPopup when available, while still supporting all routes
		if not z_id.is_empty():
			candidates.append(z_id)

	if candidates.is_empty():
		return {}

	candidates.shuffle()
	var target_n: int = mini(maxi(1, outbreak_count), candidates.size())
	var chosen: Dictionary = {}
	var now_unix: int = int(Time.get_unix_time_from_system())

	# Guarantee at least one WorldMapPopup Mesozoic node is included so map markers are immediately visible
	var map_candidates: Array[String] = []
	var other_candidates: Array[String] = []
	for z_id in candidates:
		var node: Dictionary = gs.call("get_world_map_node", z_id)
		if not node.is_empty() and str(node.get("region_id", "")) == "mesozoic_basin":
			map_candidates.append(z_id)
		else:
			other_candidates.append(z_id)

	var ordered: Array[String] = []
	ordered.append_array(map_candidates)
	ordered.append_array(other_candidates)

	for i in range(mini(target_n, ordered.size())):
		var zone_key: String = ordered[i]
		var cfg: Dictionary = _mesozoic_outbreak_pools[zone_key] as Dictionary
		var sp_list: Array = cfg.get("species", []) as Array
		if sp_list.is_empty():
			continue
		var picked_sp: String = str(sp_list[randi() % sp_list.size()]).strip_edges().to_lower()
		var sp_meta: Dictionary = gs.call("get_species_data", picked_sp)
		chosen[zone_key] = {
			"zone_id": zone_key,
			"region_id": "mesozoic_basin",
			"species_id": picked_sp,
			"display_name": str(sp_meta.get("display_name", picked_sp.capitalize())),
			"dex_id": PortedDexLoader.get_dex_id_for_species(picked_sp),
			"min_lvl": clampi(int(cfg.get("min_lvl", 65)), 65, 95),
			"max_lvl": clampi(int(cfg.get("max_lvl", 78)), 65, 95),
			"rotated_at_unix": now_unix,
		}

	gs.call("set_active_rift_outbreaks", chosen, auto_save)
	return chosen


static func roll_outbreak_encounter(zone_id: String, force_shiny: bool = false) -> Dictionary:
	ensure_loaded()
	PortedDexLoader.ensure_loaded()
	var gs := _get_game_state()
	if gs == null or not bool(gs.call("is_fusion_region_unlocked")):
		return {}

	var outbreak: Dictionary = gs.call("get_outbreak_for_zone", zone_id)
	if outbreak.is_empty():
		return {}

	var sp_id: String = str(outbreak.get("species_id", "")).strip_edges().to_lower()
	if sp_id.is_empty():
		return {}
	var lo: int = clampi(int(outbreak.get("min_lvl", 65)), 65, 95)
	var hi: int = clampi(int(outbreak.get("max_lvl", 78)), lo, 95)
	var lvl: int = randi_range(lo, hi)
	var is_shiny: bool = force_shiny or (gs.has_method("roll_is_shiny") and bool(gs.call("roll_is_shiny")))

	var mon := _build_unfused_creature(sp_id, lvl, is_shiny)
	mon["origin_zone"] = zone_id.strip_edges().to_lower()
	mon["is_outbreak_encounter"] = true
	mon["region_id"] = "mesozoic_basin"
	return mon


static func _build_unfused_creature(species_id: String, level: int, is_shiny: bool) -> Dictionary:
	var gs := _get_game_state()
	var mon: Dictionary = {}
	if gs != null and gs.has_method("create_creature"):
		mon = gs.call("create_creature", species_id, level)
	else:
		mon = {
			"species_id": species_id.strip_edges().to_lower(),
			"display_name": species_id.capitalize(),
			"types": ["Normal"],
			"level": level,
			"base_stats": { "hp": 80, "atk": 80, "def": 80, "sp_atk": 80, "sp_def": 80, "spd": 80 },
			"moves": ["tackle"],
			"ability": "",
			"hp": 180,
			"max_hp": 180,
		}
	mon["is_fused"] = false
	mon["is_shiny"] = is_shiny
	return mon


static func _to_fusion_system_input(mon: Dictionary) -> Dictionary:
	var bs: Dictionary = mon.get("base_stats", {}) as Dictionary
	var sp_id: String = str(mon.get("species_id", "kindlony")).strip_edges().to_lower()
	var disp: String = str(mon.get("display_name", sp_id.capitalize()))
	return {
		"id": sp_id,
		"name": disp,
		"types": (mon.get("types", ["Normal"]) as Array).duplicate(),
		"level": int(mon.get("level", 70)),
		"base_stats": {
			"hp":  int(bs.get("hp", 75)),
			"atk": int(bs.get("atk", 75)),
			"def": int(bs.get("def", 75)),
			"spa": int(bs.get("sp_atk", bs.get("spa", 75))),
			"spd": int(bs.get("sp_def", bs.get("spd", 75))),
			"spe": int(bs.get("spd", bs.get("spe", 75))),
		},
		"moves": (mon.get("moves", ["tackle"]) as Array).duplicate(),
		"ability": str(mon.get("ability", "")),
		"shiny": bool(mon.get("is_shiny", false)),
	}


static func _pick_weighted_species(pool: Array, exclude_species: String) -> String:
	var total_weight: int = 0
	var eligible: Array[Dictionary] = []
	for item in pool:
		if not (item is Dictionary):
			continue
		var d := item as Dictionary
		var sp := str(d.get("species_id", "")).strip_edges().to_lower()
		if sp.is_empty() or sp == exclude_species:
			continue
		var w := maxi(1, int(d.get("weight", 10)))
		eligible.append({ "species_id": sp, "weight": w })
		total_weight += w
	if eligible.is_empty():
		return ""
	var roll: int = randi_range(1, total_weight)
	var acc: int = 0
	for entry in eligible:
		acc += int(entry["weight"])
		if roll <= acc:
			return str(entry["species_id"])
	return str(eligible[0]["species_id"])
