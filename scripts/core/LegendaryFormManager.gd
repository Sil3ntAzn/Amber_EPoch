class_name LegendaryFormManager
extends RefCounted

## Unified Legendary & Mythical Form-Change Architecture (res://scripts/core/LegendaryFormManager.gd).
## Data-driven by res://data/legendary_forms.json (plus DeoxysFormDB).
## Handles all 7 trigger types while preserving is_shiny, IVs, EVs, level, bond, and HP%:
##   1. held_relic      — Dialga/Palkia/Giratina Origin forms + all 17 Arceus Multitype Plates
##   2. key_item_toggle — Gracidea (Shaymin), Prison Bottle (Hoopa), Reveal Glass (Forces of Nature), Cosmic Meteorite (Deoxys)
##   3. fusion          — DNA Splicers (Kyurem), N-Solarizer/N-Lunarizer (Necrozma), Reins of Unity (Calyrex) + clean Separation
##   4. battle_entry    — Primal Groudon (Red Orb -> Desolate Land) & Primal Kyogre (Blue Orb -> Primordial Sea)
##   5. prml_transform  — Mega Rayquaza (Dragon Ascent), Mega Mewtwo X/Y, Ultra Necrozma
##   6. in_battle_move  — Meloetta casting Relic Song (Aria <-> Pirouette)
##   7. in_battle_hp    — Zygarde (Power Construct) < 50% HP -> Zygarde-Complete (+Max HP boost)

const DATA_PATH: String = "res://data/legendary_forms.json"

const VALID_TRIGGER_TYPES: PackedStringArray = [
	"held_relic",
	"key_item_toggle",
	"fusion",
	"battle_entry",
	"prml_transform",
	"in_battle_move",
	"in_battle_hp",
]

static var _loaded: bool = false
static var _base_species: Dictionary = {}
static var _forms: Dictionary = {}
static var _arceus_plates: Dictionary = {}
static var _fusion_recipes: Dictionary = {}
static var _capture_rewards: Dictionary = {}


static func reload() -> void:
	_loaded = false
	_ensure_loaded()


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_base_species.clear()
	_forms.clear()
	_arceus_plates.clear()
	_fusion_recipes.clear()
	_capture_rewards.clear()

	if not FileAccess.file_exists(DATA_PATH):
		return
	var raw_txt := FileAccess.get_file_as_string(DATA_PATH)
	if raw_txt.strip_edges().is_empty():
		return
	var parsed: Variant = JSON.parse_string(raw_txt)
	if not (parsed is Dictionary):
		return
	var root := parsed as Dictionary
	if root.get("base_species") is Dictionary:
		_base_species = (root["base_species"] as Dictionary).duplicate(true)
	if root.get("forms") is Dictionary:
		_forms = (root["forms"] as Dictionary).duplicate(true)
	if root.get("arceus_plates") is Dictionary:
		_arceus_plates = (root["arceus_plates"] as Dictionary).duplicate(true)
	if root.get("fusion_recipes") is Dictionary:
		_fusion_recipes = (root["fusion_recipes"] as Dictionary).duplicate(true)
	if root.get("capture_item_rewards") is Dictionary:
		_capture_rewards = (root["capture_item_rewards"] as Dictionary).duplicate(true)


static func _get_game_state(gs_override: Node = null) -> Node:
	if is_instance_valid(gs_override):
		return gs_override
	if Engine.get_main_loop() is SceneTree:
		return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("GameState")
	return null


# ==============================================================================
# DATA QUERIES (FORMS, BASE SPECIES, PLATES, RECIPES)
# ==============================================================================

static func has_base_species(species_id: String) -> bool:
	_ensure_loaded()
	return _base_species.has(species_id.strip_edges().to_lower())


static func get_base_species_data(species_id: String) -> Dictionary:
	_ensure_loaded()
	var k := species_id.strip_edges().to_lower()
	if _base_species.has(k):
		return (_base_species[k] as Dictionary).duplicate(true)
	return {}


static func get_all_base_species_ids() -> Array[String]:
	_ensure_loaded()
	var out: Array[String] = []
	for k in _base_species.keys():
		out.append(str(k))
	return out


static func _normalize_form_id(form_id: String) -> String:
	var k := form_id.strip_edges().to_lower()
	if k == "kyuzekram":
		return "kyurem_original"
	return k


static func has_form(form_id: String) -> bool:
	_ensure_loaded()
	var k := _normalize_form_id(form_id)
	return _forms.has(k) or DeoxysFormDB.FORM_ORDER.has(k)


static func get_form_data(form_id: String) -> Dictionary:
	_ensure_loaded()
	var k := _normalize_form_id(form_id)
	if _forms.has(k):
		return (_forms[k] as Dictionary).duplicate(true)
	if DeoxysFormDB.FORM_ORDER.has(k):
		return DeoxysFormDB.get_form_data(k)
	return {}


static func get_all_form_ids() -> Array[String]:
	_ensure_loaded()
	var out: Array[String] = []
	for k in _forms.keys():
		out.append(str(k))
	return out


static func get_arceus_plates() -> Dictionary:
	_ensure_loaded()
	return _arceus_plates.duplicate(true)


static func get_all_arceus_plate_ids() -> Array[String]:
	_ensure_loaded()
	var out: Array[String] = []
	for k in _arceus_plates.keys():
		out.append(str(k))
	return out


static func is_arceus_plate(item_id: String) -> bool:
	_ensure_loaded()
	return _arceus_plates.has(item_id.strip_edges().to_lower())


static func get_arceus_plate_data(item_id: String) -> Dictionary:
	_ensure_loaded()
	var k := item_id.strip_edges().to_lower()
	if _arceus_plates.has(k):
		return (_arceus_plates[k] as Dictionary).duplicate(true)
	return {}


static func get_fusion_recipes() -> Dictionary:
	_ensure_loaded()
	return _fusion_recipes.duplicate(true)


static func get_fusion_recipe(item_id: String) -> Dictionary:
	_ensure_loaded()
	var k := item_id.strip_edges().to_lower()
	if _fusion_recipes.has(k):
		return (_fusion_recipes[k] as Dictionary).duplicate(true)
	return {}


static func is_fusion_key_item(item_id: String) -> bool:
	_ensure_loaded()
	return _fusion_recipes.has(item_id.strip_edges().to_lower())


static func is_triple_fusion_recipe(item_id: String) -> bool:
	_ensure_loaded()
	var rec := get_fusion_recipe(item_id)
	return bool(rec.get("is_triple", false))


static func supports_triple_fusion_recipe(item_id: String) -> bool:
	_ensure_loaded()
	var rec := get_fusion_recipe(item_id)
	return bool(rec.get("is_triple", false)) or bool(rec.get("supports_triple", false))


static func get_capture_rewards_table() -> Dictionary:
	_ensure_loaded()
	return _capture_rewards.duplicate(true)


static func build_species_entry_for_form(form_id: String, base_entry: Dictionary = {}) -> Dictionary:
	_ensure_loaded()
	var fid := form_id.strip_edges().to_lower()
	if DeoxysFormDB.FORM_ORDER.has(fid):
		return DeoxysFormDB.build_species_entry_for_form(fid, base_entry)
	if not _forms.has(fid):
		return base_entry.duplicate(true)
	var fd: Dictionary = _forms[fid] as Dictionary
	var out: Dictionary = base_entry.duplicate(true)
	out["species_id"] = fid
	out["base_species_id"] = str(fd.get("base_species_id", fid))
	out["current_form_id"] = fid
	out["display_name"] = str(fd.get("display_name", fid.capitalize()))
	out["types"] = (fd.get("types", ["Normal"]) as Array).duplicate()
	out["base_stats"] = (fd.get("base_stats", {}) as Dictionary).duplicate(true)
	var ab := str(fd.get("ability_id", "")).strip_edges().to_lower()
	if not ab.is_empty():
		out["abilities"] = [ab]
	out["sprite_path"] = str(fd.get("sprite_path", ""))
	out["era_tag"] = str(out.get("era_tag", "Post-Game"))
	out["is_legendary"] = bool(fd.get("is_legendary", base_entry.get("is_legendary", false)))
	return out


static func get_mega_forms_for_species(species_id: String) -> Array[Dictionary]:
	## Returns all canonical Mega Evolution form definitions for `species_id` (e.g., Charizard -> [Mega X, Mega Y]).
	_ensure_loaded()
	var sp := species_id.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	if sp.is_empty():
		return out
	for fid_raw in _forms.keys():
		var fid := str(fid_raw).strip_edges().to_lower()
		if not (fid.ends_with("_mega") or fid.contains("_mega_")):
			continue
		var fd: Dictionary = _forms[fid_raw] as Dictionary
		if str(fd.get("base_species_id", "")).strip_edges().to_lower() == sp:
			out.append(fd.duplicate(true))
	return out


static func resolve_effective_visual_species_id(mon: Dictionary) -> String:
	## Single unified visual sprite lookup slug for ALL alternate forms (Deoxys + all Legendary/Mythical forms).
	if mon.is_empty():
		return "kindlony"
	if DeoxysFormDB.is_deoxys_member(mon):
		return DeoxysFormDB.get_member_form_id(mon)
	var fid := str(mon.get("current_form_id", "")).strip_edges().to_lower()
	if not fid.is_empty() and has_form(fid):
		return fid
	return str(mon.get("species_id", "kindlony")).strip_edges().to_lower()


static func resolve_arceus_plate_shader_params(mon: Dictionary) -> Dictionary:
	## Returns nearest-neighbor palette-swap shader parameters when Arceus holds any of the 17 Plates.
	if mon.is_empty():
		return {}
	var sp := str(mon.get("species_id", "")).strip_edges().to_lower()
	if sp != "arceus":
		return {}
	var held := str(mon.get("held_item", "")).strip_edges().to_lower()
	if not is_arceus_plate(held):
		return {}
	return get_arceus_plate_data(held)


static func make_arceus_plate_material_2d(mon: Dictionary) -> ShaderMaterial:
	var pdata := resolve_arceus_plate_shader_params(mon)
	if pdata.is_empty():
		return null
	var sh := load("res://shaders/shiny_palette_swap_2d.gdshader") as Shader
	if sh == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var col := Color(str(pdata.get("color", "#FFE262")))
	mat.set_shader_parameter("hue_shift", float(pdata.get("hue_shift", 0.0)))
	mat.set_shader_parameter("sat_mult", float(pdata.get("sat_mult", 1.20)))
	mat.set_shader_parameter("val_mult", 1.06)
	mat.set_shader_parameter("accent_tint", col)
	mat.set_shader_parameter("accent_mix", float(pdata.get("accent_mix", 0.44)))
	mat.set_shader_parameter("shimmer_strength", 0.14 if bool(mon.get("is_shiny", false)) else 0.05)
	return mat


static func make_arceus_plate_material_3d(mon: Dictionary, tex: Texture2D, flip_h: bool = false) -> ShaderMaterial:
	var pdata := resolve_arceus_plate_shader_params(mon)
	if pdata.is_empty() or tex == null:
		return null
	var sh := load("res://shaders/ShinyPaletteSwap.gdshader") as Shader
	if sh == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var col := Color(str(pdata.get("color", "#FFE262")))
	mat.set_shader_parameter("albedo_tex", tex)
	mat.set_shader_parameter("hue_shift", float(pdata.get("hue_shift", 0.0)))
	mat.set_shader_parameter("sat_mult", float(pdata.get("sat_mult", 1.20)))
	mat.set_shader_parameter("val_mult", 1.06)
	mat.set_shader_parameter("accent_tint", col)
	mat.set_shader_parameter("accent_mix", float(pdata.get("accent_mix", 0.44)))
	mat.set_shader_parameter("flip_x", 1.0 if flip_h else 0.0)
	mat.set_shader_parameter("shimmer_strength", 0.16 if bool(mon.get("is_shiny", false)) else 0.06)
	mat.set_shader_parameter("modulate_color", Color.WHITE)
	return mat


# ==============================================================================
# STAT RECALCULATION HELPER (STRICTLY PRESERVES HP%, SHINY, IVs, EVs, BOND, LEVEL)
# ==============================================================================

static func apply_form_to_member_dict(
	mon: Dictionary,
	target_form_id: String,
	gs_override: Node = null,
	keep_hp_pct: bool = true,
	boost_max_hp_delta: bool = false
) -> Dictionary:
	## Mutates `mon` cleanly into `target_form_id` (or "" to revert to base species),
	## immediately recalculating stats while strictly preserving is_shiny, IVs, EVs,
	## level, friendship/bond, nickname, and HP% (or adding Max HP gain for Zygarde Complete!).
	_ensure_loaded()
	var gs := _get_game_state(gs_override)
	var base_sp := str(mon.get("species_id", "kindlony")).strip_edges().to_lower()
	var old_form := str(mon.get("current_form_id", "")).strip_edges().to_lower()
	var new_form := _normalize_form_id(target_form_id)

	var old_hp := int(mon.get("hp", 1))
	var old_max_hp := maxi(1, int(mon.get("max_hp", 1)))
	var hp_pct := clampf(float(old_hp) / float(old_max_hp), 0.0, 1.0)
	var preserved_shiny := bool(mon.get("is_shiny", mon.get("shiny", false)))
	var preserved_friendship := int(mon.get("friendship", 70))
	var preserved_lv := int(mon.get("level", 1))
	var preserved_evs: Dictionary = (mon["evs"] as Dictionary).duplicate(true) if (mon.get("evs") is Dictionary) else {}
	var preserved_ivs: Dictionary = (mon["ivs"] as Dictionary).duplicate(true) if (mon.get("ivs") is Dictionary) else {}
	var is_nick := bool(mon.get("is_nicknamed", false)) or not str(mon.get("nickname", "")).strip_edges().is_empty()

	if new_form.is_empty():
		# Revert to base species stats/types/ability
		var base_sp_data: Dictionary = gs.call("get_species_data", base_sp) if (gs != null and gs.has_method("get_species_data")) else get_base_species_data(base_sp)
		mon["current_form_id"] = ""
		if base_sp_data.get("base_stats") is Dictionary:
			mon["base_stats"] = (base_sp_data["base_stats"] as Dictionary).duplicate(true)
		if base_sp_data.get("types") is Array and not (base_sp_data["types"] as Array).is_empty():
			mon["types"] = (base_sp_data["types"] as Array).duplicate()
		var prev_ab := str(mon.get("pre_form_ability", "")).strip_edges().to_lower()
		if not prev_ab.is_empty():
			mon["ability"] = prev_ab
			mon.erase("pre_form_ability")
		elif base_sp_data.get("abilities") is Array and not (base_sp_data["abilities"] as Array).is_empty():
			mon["ability"] = str((base_sp_data["abilities"] as Array)[0]).strip_edges().to_lower()
		mon["is_shadow"] = bool(base_sp_data.get("is_shadow", false))
		if not is_nick:
			mon["display_name"] = str(base_sp_data.get("display_name", base_sp.capitalize()))
	else:
		var fd := get_form_data(new_form)
		if fd.is_empty():
			return { "ok": false, "reason": "unknown_form" }
		if str(mon.get("pre_form_ability", "")).is_empty():
			mon["pre_form_ability"] = str(mon.get("ability", ""))
		mon["current_form_id"] = new_form
		mon["is_shadow"] = bool(fd.get("is_shadow", false))
		if fd.get("base_stats") is Dictionary:
			mon["base_stats"] = (fd["base_stats"] as Dictionary).duplicate(true)
		if fd.get("types") is Array and not (fd["types"] as Array).is_empty():
			mon["types"] = (fd["types"] as Array).duplicate()
		var form_ab := str(fd.get("ability_id", fd.get("ability", ""))).strip_edges().to_lower()
		if not form_ab.is_empty():
			mon["ability"] = form_ab
		if not is_nick:
			mon["display_name"] = str(fd.get("display_name", base_sp.capitalize()))

	mon["level"] = preserved_lv
	mon["friendship"] = preserved_friendship
	mon["is_shiny"] = preserved_shiny
	if not preserved_evs.is_empty():
		mon["evs"] = preserved_evs
	if not preserved_ivs.is_empty():
		mon["ivs"] = preserved_ivs

	if gs != null and gs.has_method("_recalculate_member_stats"):
		gs.call("_recalculate_member_stats", mon)

	var new_max_hp := maxi(1, int(mon.get("max_hp", old_max_hp)))
	if old_hp <= 0:
		mon["hp"] = 0
	elif boost_max_hp_delta and new_max_hp > old_max_hp:
		# Zygarde Complete Power Construct grants the full Max HP delta immediately!
		mon["hp"] = clampi(old_hp + (new_max_hp - old_max_hp), 1, new_max_hp)
	elif keep_hp_pct:
		mon["hp"] = clampi(int(roundf(hp_pct * float(new_max_hp))), 1, new_max_hp)
	else:
		mon["hp"] = clampi(old_hp, 1, new_max_hp)

	return {
		"ok": true,
		"old_form_id": old_form,
		"new_form_id": new_form,
		"display_name": str(mon.get("display_name", base_sp.capitalize())),
		"hp": int(mon.get("hp", 0)),
		"max_hp": new_max_hp,
		"is_shiny": bool(mon.get("is_shiny", false)),
	}


# ==============================================================================
# 1. HELD RELIC & ARCEUS MULTITYPE PLATE HOOKS (IMMEDIATE ON EQUIP / UNEQUIP)
# ==============================================================================

static func on_held_item_changed(mon: Dictionary, new_item_id: String, prev_item_id: String, gs_override: Node = null) -> Dictionary:
	## Called immediately from GameState.equip_held_item_from_bag / unequip_held_item_to_bag!
	## Handles:
	##  - Dialga + adamant_crystal -> dialga_origin (and revert on unequip)
	##  - Palkia + lustrous_globe  -> palkia_origin (and revert on unequip)
	##  - Giratina + griseous_core -> giratina_origin (and revert on unequip)
	##  - Arceus + any of the 17 Elemental Plates -> Multitype types swap + palette shader + Judgment tint
	_ensure_loaded()
	if mon.is_empty():
		return { "changed": false }
	var sp := str(mon.get("species_id", "")).strip_edges().to_lower()
	var item_k := new_item_id.strip_edges().to_lower()
	var prev_k := prev_item_id.strip_edges().to_lower()

	# A. Arceus Multitype (17 Elemental Plates)
	if sp == "arceus":
		if is_arceus_plate(item_k):
			var pdata := get_arceus_plate_data(item_k)
			var elem := str(pdata.get("element", "Normal"))
			mon["types"] = [elem]
			mon["ability"] = "multitype"
			mon["current_form_id"] = "arceus_%s" % elem.to_lower()
			return {
				"changed": true,
				"kind": "arceus_plate",
				"element": elem,
				"plate_id": item_k,
				"display_name": "Arceus (%s)" % elem,
			}
		elif is_arceus_plate(prev_k):
			mon["types"] = ["Normal"]
			mon["current_form_id"] = ""
			return {
				"changed": true,
				"kind": "arceus_plate_revert",
				"element": "Normal",
			}
		return { "changed": false }

	# B. Immediate Held-Relic Form Swaps (Dialga / Palkia / Giratina Origin, Armored Mewtwo, Shadow Core)
	var gs := _get_game_state(gs_override)
	for fid_raw in _forms.keys():
		var fd: Dictionary = _forms[fid_raw] as Dictionary
		if str(fd.get("trigger_type", "")) != "held_relic":
			continue
		if str(fd.get("base_species_id", "")) != sp:
			continue
		var req_item := str(fd.get("required_item_id", "")).strip_edges().to_lower()
		if item_k == req_item:
			if bool(fd.get("requires_corrupted_rift_defeat", false)):
				if gs == null or not gs.has_method("is_corrupted_rift_boss_defeated") or not bool(gs.call("is_corrupted_rift_boss_defeated", str(fid_raw))):
					return { "changed": false, "reason": "corrupted_rift_boss_not_defeated", "form_id": str(fid_raw) }
			var res := apply_form_to_member_dict(mon, str(fid_raw), gs_override, true, false)
			res["changed"] = true
			res["kind"] = "held_relic_form"
			return res
		elif prev_k == req_item and str(mon.get("current_form_id", "")) == str(fid_raw):
			var rev := apply_form_to_member_dict(mon, "", gs_override, true, false)
			rev["changed"] = true
			rev["kind"] = "held_relic_revert"
			return rev

	return { "changed": false }


# ==============================================================================
# 2. KEY ITEM FORM TOGGLES (GRACIDEA, PRISON BOTTLE, REVEAL GLASS, COSMIC METEORITE)
# ==============================================================================

static func get_toggle_target_for_key_item(mon: Dictionary, key_item_id: String) -> Dictionary:
	## Checks if `mon` can toggle forms via `gracidea`, `prison_bottle`, `reveal_glass`,
	## `zygarde_cube`, or `cosmic_meteorite` (Deoxys 4-Forme cycle).
	_ensure_loaded()
	if mon.is_empty() or bool(mon.get("is_egg", false)):
		return {}
	var sp := str(mon.get("species_id", "")).strip_edges().to_lower()
	var item_k := key_item_id.strip_edges().to_lower()
	var cur_f := str(mon.get("current_form_id", "")).strip_edges().to_lower()

	# Cosmic Meteorite cycles Deoxys through Normal -> Attack -> Defense -> Speed -> Normal.
	if item_k == DeoxysFormDB.KEY_ITEM_ID and DeoxysFormDB.is_deoxys_member(mon):
		var cur_dx := DeoxysFormDB.get_member_form_id(mon)
		var cur_idx := DeoxysFormDB.FORM_ORDER.find(cur_dx)
		var next_idx := (cur_idx + 1) % DeoxysFormDB.FORM_ORDER.size() if cur_idx >= 0 else 1
		var target_dx := DeoxysFormDB.FORM_ORDER[next_idx]
		var dx_fd := DeoxysFormDB.get_form_data(target_dx)
		return {
			"form_id": target_dx,
			"target_form_id": target_dx,
			"is_reverting": target_dx == DeoxysFormDB.DEFAULT_FORM_ID,
			"is_deoxys": true,
			"form_data": dx_fd,
		}

	for fid_raw in _forms.keys():
		var fd: Dictionary = _forms[fid_raw] as Dictionary
		var trig := str(fd.get("trigger_type", ""))
		var req_item := str(fd.get("required_item_id", "")).strip_edges().to_lower()
		var alt_item := str(fd.get("alt_key_item_toggle_id", "")).strip_edges().to_lower()
		var matches_key_item := (trig == "key_item_toggle" and req_item == item_k) or (not alt_item.is_empty() and alt_item == item_k)
		if not matches_key_item:
			continue
		if str(fd.get("base_species_id", "")) != sp:
			continue
		var target_f := "" if cur_f == str(fid_raw) else str(fid_raw)
		return {
			"form_id": str(fid_raw),
			"target_form_id": target_f,
			"is_reverting": target_f.is_empty(),
			"form_data": fd.duplicate(true),
		}
	return {}


static func toggle_party_member_with_key_item(party_index: int, key_item_id: String, auto_save: bool = false, gs_override: Node = null) -> Dictionary:
	var gs := _get_game_state(gs_override)
	if gs == null or party_index < 0 or party_index >= (gs.get("party") as Array).size():
		return { "ok": false, "reason": "invalid_party_index" }
	var party_arr: Array = gs.get("party") as Array
	var mon: Dictionary = party_arr[party_index] as Dictionary
	var info := get_toggle_target_for_key_item(mon, key_item_id)
	if info.is_empty():
		return { "ok": false, "reason": "incompatible_species" }
	var target_f := str(info.get("target_form_id", ""))
	var res: Dictionary = {}
	if bool(info.get("is_deoxys", false)) and gs.has_method("swap_deoxys_form"):
		res = gs.call("swap_deoxys_form", party_index, target_f, auto_save) as Dictionary
		if bool(res.get("ok", false)):
			res["key_item_id"] = key_item_id
			res["vfx_color"] = str((info["form_data"] as Dictionary).get("accent_color", "#F862F0"))
		return res
	res = apply_form_to_member_dict(mon, target_f, gs, true, false)
	if bool(res.get("ok", false)):
		party_arr[party_index] = mon
		if gs.has_signal("party_changed"):
			gs.emit_signal("party_changed")
		if auto_save and gs.has_method("save_game"):
			gs.call("save_game")
		res["party_index"] = party_index
		res["key_item_id"] = key_item_id
		res["vfx_color"] = str((info["form_data"] as Dictionary).get("vfx_color", "#F4A236"))
	return res


static func find_party_indices_for_toggle_item(key_item_id: String, gs_override: Node = null) -> Array[int]:
	var gs := _get_game_state(gs_override)
	var out: Array[int] = []
	if gs == null:
		return out
	var party_arr: Array = gs.get("party") as Array
	for i in range(party_arr.size()):
		if party_arr[i] is Dictionary and not get_toggle_target_for_key_item(party_arr[i] as Dictionary, key_item_id).is_empty():
			out.append(i)
	return out


# ==============================================================================
# 3. LEGENDARY FUSION & SEPARATION (DNA SPLICERS, N-SOLARIZER/LUNARIZER, REINS OF UNITY)
# ==============================================================================

static func find_fusion_candidates(key_item_id: String, gs_override: Node = null) -> Dictionary:
	## Scans GameState.party for eligible Host + Donor(s) OR already-fused Host for separation!
	## Supports:
	##   - 2-slot recipes (N-Solarizer, N-Lunarizer, Reins of Unity)
	##   - Pure 3-slot recipes (Tri-Core Splicer -> K-Pg Apex Sovereign)
	##   - Hybrid 2-slot + 3-slot recipes (DNA Splicers -> White/Black Kyurem OR Original Dragon,
	##     including 2-way Black/White Kyurem -> 3-way Original Dragon upgrade!)
	_ensure_loaded()
	var gs := _get_game_state(gs_override)
	var recipe := get_fusion_recipe(key_item_id)
	if gs == null or recipe.is_empty():
		return { "ok": false, "recipe": {} }

	var is_pure_triple := bool(recipe.get("is_triple", false))
	var supports_triple := is_pure_triple or bool(recipe.get("supports_triple", false))
	var host_sp := str(recipe.get("host_species_id", "")).strip_edges().to_lower()
	var donors_map: Dictionary = recipe.get("donors", {}) as Dictionary
	var req_donors_raw: Variant = recipe.get("required_donors", [])
	var req_donors: Array[String] = []
	if req_donors_raw is Array:
		for rd in (req_donors_raw as Array):
			req_donors.append(str(rd).strip_edges().to_lower())
	var triple_result_fid := str(recipe.get("triple_result_form_id", recipe.get("result_form_id", ""))).strip_edges().to_lower()
	var trio_id := str(recipe.get("trio_id", "")).strip_edges().to_lower()
	var party_arr: Array = gs.get("party") as Array

	var unfused_hosts: Array[int] = []
	var pair_fused_hosts: Array[int] = []
	var triple_fused_hosts: Array[int] = []
	var donor_slots: Array[Dictionary] = []

	for i in range(party_arr.size()):
		if not (party_arr[i] is Dictionary):
			continue
		var mon: Dictionary = party_arr[i] as Dictionary
		if bool(mon.get("is_egg", false)):
			continue
		var sp := str(mon.get("species_id", "")).strip_edges().to_lower()
		var cur_f := _normalize_form_id(str(mon.get("current_form_id", "")))
		var partner: Variant = mon.get("fused_partner_data", {})
		var has_partner := (partner is Dictionary and not (partner as Dictionary).is_empty())
		var partners_arr: Variant = mon.get("fused_partners_data", [])
		var has_triple_partners := (partners_arr is Array and (partners_arr as Array).size() == 2)
		var is_tri := bool(mon.get("is_triple_fused", false))

		if supports_triple and (is_tri or has_triple_partners) and (cur_f == triple_result_fid or str(mon.get("triple_trio_id", "")).to_lower() == trio_id):
			triple_fused_hosts.append(i)
		elif sp == host_sp:
			if not is_pure_triple and has_partner and donors_map.values().has(cur_f):
				pair_fused_hosts.append(i)
			elif not has_partner and not has_triple_partners and not is_tri:
				unfused_hosts.append(i)
		elif not is_tri and not has_partner and not has_triple_partners:
			if is_pure_triple and req_donors.has(sp):
				donor_slots.append({
					"party_index": i,
					"species_id": sp,
					"result_form_id": triple_result_fid,
				})
			elif not is_pure_triple and donors_map.has(sp):
				donor_slots.append({
					"party_index": i,
					"species_id": sp,
					"result_form_id": str(donors_map[sp]),
				})

	var ready_donor_indices: Array[int] = []
	if supports_triple and req_donors.size() == 2:
		for req_sp in req_donors:
			for ds in donor_slots:
				if str(ds.get("species_id", "")) == req_sp and not ready_donor_indices.has(int(ds.get("party_index", -1))):
					ready_donor_indices.append(int(ds["party_index"]))
					break

	# Detect 2-Way -> 3-Way Upgrade eligibility (e.g., White Kyurem + Zekrom OR Black Kyurem + Reshiram!)
	var triple_upgrade_host_idx := -1
	var triple_upgrade_donor_idx := -1
	var triple_upgrade_donor_sp := ""
	if supports_triple and not is_pure_triple and not pair_fused_hosts.is_empty() and req_donors.size() == 2:
		for p_hidx in pair_fused_hosts:
			var p_mon: Dictionary = party_arr[p_hidx] as Dictionary
			var stored_p: Dictionary = p_mon.get("fused_partner_data", {}) as Dictionary
			var stored_sp := str(stored_p.get("species_id", "")).strip_edges().to_lower()
			var missing_sp := ""
			if stored_sp == req_donors[0]:
				missing_sp = req_donors[1]
			elif stored_sp == req_donors[1]:
				missing_sp = req_donors[0]
			if missing_sp.is_empty():
				continue
			for ds in donor_slots:
				if str(ds.get("species_id", "")) == missing_sp:
					triple_upgrade_host_idx = p_hidx
					triple_upgrade_donor_idx = int(ds["party_index"])
					triple_upgrade_donor_sp = missing_sp
					break
			if triple_upgrade_host_idx >= 0:
				break

	var fused_hosts: Array[int] = []
	fused_hosts.append_array(triple_fused_hosts)
	fused_hosts.append_array(pair_fused_hosts)

	return {
		"ok": true,
		"is_triple": is_pure_triple,
		"supports_triple": supports_triple,
		"recipe": recipe,
		"unfused_hosts": unfused_hosts,
		"fused_hosts": fused_hosts,
		"pair_fused_hosts": pair_fused_hosts,
		"triple_fused_hosts": triple_fused_hosts,
		"donors": donor_slots,
		"required_donors": req_donors,
		"ready_donor_indices": ready_donor_indices,
		"triple_result_form_id": triple_result_fid,
		"triple_ready": supports_triple and not unfused_hosts.is_empty() and ready_donor_indices.size() == 2,
		"triple_upgrade_ready": triple_upgrade_host_idx >= 0 and triple_upgrade_donor_idx >= 0,
		"triple_upgrade_host_idx": triple_upgrade_host_idx,
		"triple_upgrade_donor_idx": triple_upgrade_donor_idx,
		"triple_upgrade_donor_species": triple_upgrade_donor_sp,
	}


static func preview_fusion_result(host_mon: Dictionary, donor_mon: Dictionary, result_form_id: String, gs_override: Node = null) -> Dictionary:
	var sim: Dictionary = host_mon.duplicate(true)
	apply_form_to_member_dict(sim, result_form_id, gs_override, true, false)
	var fd := get_form_data(result_form_id)
	var move_swaps: Dictionary = fd.get("signature_move_swap", {}) as Dictionary
	return {
		"form_id": result_form_id,
		"display_name": str(fd.get("display_name", result_form_id.capitalize())),
		"types": (fd.get("types", ["Dragon"]) as Array).duplicate(),
		"ability_id": str(fd.get("ability_id", "")),
		"sprite_path": str(fd.get("sprite_path", "")),
		"move_swaps": move_swaps.duplicate(true),
		"base_stats": (fd.get("base_stats", {}) as Dictionary).duplicate(true),
		"stats": {
			"hp": int(sim.get("max_hp", 100)),
			"atk": int(sim.get("atk", 50)),
			"def": int(sim.get("def", 50)),
			"sp_atk": int(sim.get("sp_atk", 50)),
			"sp_def": int(sim.get("sp_def", 50)),
			"spd": int(sim.get("spd", 50)),
		},
		"donor_name": str(donor_mon.get("display_name", "")),
		"is_shiny": bool(host_mon.get("is_shiny", false)),
	}


static func fuse_legendary_pair(
	host_party_index: int,
	donor_party_index: int,
	key_item_id: String,
	auto_save: bool = false,
	gs_override: Node = null
) -> Dictionary:
	## Fuses Host + Donor (e.g., Kyurem + Reshiram -> White Kyurem) using `key_item_id`:
	##  - Stores Donor's FULL serialized data in `host["fused_partner_data"]`
	##  - Removes Donor from GameState.party
	##  - Updates Host `current_form_id`, stats (preserving HP%, IVs, EVs, level, bond, is_shiny)
	##  - Swaps signature moves cleanly (e.g., glaciate -> ice_burn / freeze_shock) and records rollback map!
	_ensure_loaded()
	var gs := _get_game_state(gs_override)
	var recipe := get_fusion_recipe(key_item_id)
	if gs == null or recipe.is_empty():
		return { "ok": false, "reason": "invalid_recipe" }
	var party_arr: Array = gs.get("party") as Array
	if host_party_index < 0 or host_party_index >= party_arr.size() or donor_party_index < 0 or donor_party_index >= party_arr.size() or host_party_index == donor_party_index:
		return { "ok": false, "reason": "invalid_indices" }

	var host_mon: Dictionary = party_arr[host_party_index] as Dictionary
	var donor_mon: Dictionary = party_arr[donor_party_index] as Dictionary
	if bool(host_mon.get("is_egg", false)) or bool(donor_mon.get("is_egg", false)):
		return { "ok": false, "reason": "is_egg" }
	var host_sp := str(host_mon.get("species_id", "")).strip_edges().to_lower()
	var donor_sp := str(donor_mon.get("species_id", "")).strip_edges().to_lower()
	if host_sp != str(recipe.get("host_species_id", "")):
		return { "ok": false, "reason": "host_mismatch" }
	var donors_map: Dictionary = recipe.get("donors", {}) as Dictionary
	if not donors_map.has(donor_sp):
		return { "ok": false, "reason": "donor_mismatch" }
	if host_mon.get("fused_partner_data") is Dictionary and not (host_mon["fused_partner_data"] as Dictionary).is_empty():
		return { "ok": false, "reason": "host_already_fused" }

	var result_form_id := str(donors_map[donor_sp])
	var serialized_host: Dictionary = gs.call("_serialize_creature_dict", host_mon) if gs.has_method("_serialize_creature_dict") else host_mon.duplicate(true)
	var serialized_donor: Dictionary = gs.call("_serialize_creature_dict", donor_mon) if gs.has_method("_serialize_creature_dict") else donor_mon.duplicate(true)
	var donor_held := str(donor_mon.get("held_item", "")).strip_edges().to_lower()
	if not donor_held.is_empty():
		var bag_ref: Variant = gs.get("bag")
		if bag_ref is Dictionary:
			(bag_ref as Dictionary)[donor_held] = int((bag_ref as Dictionary).get(donor_held, 0)) + 1
		serialized_donor["held_item"] = ""

	# Swap signature moves (recording exact swap pairs for lossless revert on separation!)
	var fd := get_form_data(result_form_id)
	var swap_rules: Dictionary = fd.get("signature_move_swap", {}) as Dictionary
	var swapped_moves_log: Dictionary = {}
	var moves_arr: Array = (host_mon.get("moves", []) as Array).duplicate()
	for from_mv_raw in swap_rules.keys():
		var from_mv := str(from_mv_raw).strip_edges().to_lower()
		var to_mv := str(swap_rules[from_mv_raw]).strip_edges().to_lower()
		var m_idx := moves_arr.find(from_mv)
		if m_idx >= 0:
			moves_arr[m_idx] = to_mv
			swapped_moves_log[to_mv] = from_mv
		elif not moves_arr.has(to_mv):
			# Ensure host always receives its fused signature move, recording any replaced slot for lossless revert!
			if moves_arr.size() < 4:
				moves_arr.append(to_mv)
				swapped_moves_log[to_mv] = ""
			else:
				var replaced_mv := str(moves_arr[3]).strip_edges().to_lower()
				moves_arr[3] = to_mv
				swapped_moves_log[to_mv] = replaced_mv
	host_mon["moves"] = moves_arr
	host_mon["fused_partner_data"] = serialized_donor
	host_mon["original_host_snapshot"] = serialized_host
	host_mon["fusion_item_id"] = key_item_id.strip_edges().to_lower()
	host_mon["fusion_swapped_moves"] = swapped_moves_log

	var form_res := apply_form_to_member_dict(host_mon, result_form_id, gs, true, false)
	if not bool(form_res.get("ok", false)):
		return form_res

	# Remove donor from party cleanly (adjusting host index if donor was before host)
	party_arr.remove_at(donor_party_index)
	var final_host_idx := host_party_index - (1 if donor_party_index < host_party_index else 0)
	party_arr[final_host_idx] = host_mon

	if gs.has_signal("party_changed"):
		gs.emit_signal("party_changed")
	if auto_save and gs.has_method("save_game"):
		gs.call("save_game")
	if AudioManager != null:
		AudioManager.play_cry(result_form_id, 1.0)

	return {
		"ok": true,
		"host_party_index": final_host_idx,
		"form_id": result_form_id,
		"display_name": str(host_mon.get("display_name", result_form_id)),
		"donor_species_id": donor_sp,
		"swapped_moves": swapped_moves_log.duplicate(true),
		"is_shiny": bool(host_mon.get("is_shiny", false)),
	}


static func separate_legendary_fusion(
	fused_party_index: int,
	auto_save: bool = false,
	gs_override: Node = null
) -> Dictionary:
	## Reverses a Legendary Fusion cleanly:
	##  - Restores full serialized Donor creature (shiny, IVs, EVs, level, bond, HP, moves)
	##    to GameState.party (or storage_box / AmberBox if party is full!)
	##  - Reverts Host to base species form & original signature moves while preserving HP%, IVs, EVs, is_shiny!
	_ensure_loaded()
	var gs := _get_game_state(gs_override)
	if gs == null:
		return { "ok": false, "reason": "no_game_state" }
	var party_arr: Array = gs.get("party") as Array
	if fused_party_index < 0 or fused_party_index >= party_arr.size():
		return { "ok": false, "reason": "invalid_index" }

	var host_mon: Dictionary = party_arr[fused_party_index] as Dictionary
	var partners_raw: Variant = host_mon.get("fused_partners_data", [])
	if bool(host_mon.get("is_triple_fused", false)) or (partners_raw is Array and not (partners_raw as Array).is_empty()):
		return separate_legendary_trio(fused_party_index, auto_save, gs_override)
	var partner_raw: Variant = host_mon.get("fused_partner_data", {})
	if not (partner_raw is Dictionary) or (partner_raw as Dictionary).is_empty():
		return { "ok": false, "reason": "not_fused" }

	var donor_restored: Dictionary = (partner_raw as Dictionary).duplicate(true)
	if gs.has_method("_normalize_creature_dict"):
		donor_restored = gs.call("_normalize_creature_dict", donor_restored) as Dictionary

	# Revert swapped signature moves cleanly
	var swapped_log: Variant = host_mon.get("fusion_swapped_moves", {})
	if swapped_log is Dictionary and not (swapped_log as Dictionary).is_empty():
		var moves_arr: Array = (host_mon.get("moves", []) as Array).duplicate()
		for to_mv_raw in (swapped_log as Dictionary).keys():
			var to_mv := str(to_mv_raw).strip_edges().to_lower()
			var orig_mv := str((swapped_log as Dictionary)[to_mv_raw]).strip_edges().to_lower()
			var idx := moves_arr.find(to_mv)
			if idx >= 0:
				if orig_mv.is_empty():
					moves_arr.remove_at(idx)
				else:
					moves_arr[idx] = orig_mv
		host_mon["moves"] = moves_arr

	host_mon["fused_partner_data"] = {}
	host_mon.erase("original_host_snapshot")
	host_mon.erase("fusion_item_id")
	host_mon.erase("fusion_swapped_moves")
	apply_form_to_member_dict(host_mon, "", gs, true, false)
	party_arr[fused_party_index] = host_mon

	# Restore Donor to active party or AmberBox (storage_box) if party is full!
	var dest := "party"
	var max_party := int(gs.get("MAX_PARTY_SIZE")) if "MAX_PARTY_SIZE" in gs else 6
	if party_arr.size() < max_party:
		party_arr.append(donor_restored)
		dest = "party"
	else:
		var box_arr: Array = gs.get("storage_box") as Array
		box_arr.append(donor_restored)
		dest = "storage_box"
		if gs.has_signal("storage_box_changed"):
			gs.emit_signal("storage_box_changed")

	if gs.has_signal("party_changed"):
		gs.emit_signal("party_changed")
	if auto_save and gs.has_method("save_game"):
		gs.call("save_game")
	if AudioManager != null:
		AudioManager.play_cry(str(host_mon.get("species_id", "")), 1.0)

	return {
		"ok": true,
		"host_species_id": str(host_mon.get("species_id", "")),
		"donor_species_id": str(donor_restored.get("species_id", "")),
		"donor_destination": dest,
		"donor_is_shiny": bool(donor_restored.get("is_shiny", false)),
		"host_is_shiny": bool(host_mon.get("is_shiny", false)),
	}


static func fuse_with_amber_box_donor(
	host_party_index: int,
	donor_box_index: int,
	key_item_id: String,
	auto_save: bool = false,
	gs_override: Node = null
) -> Dictionary:
	## Fuses a party Host (e.g., Necrozma) directly with a compatible Donor stored in AmberBox
	## (`GameState.storage_box`, e.g., Solgaleo or Lunala) without requiring an empty party slot!
	_ensure_loaded()
	var gs := _get_game_state(gs_override)
	var recipe := get_fusion_recipe(key_item_id)
	if gs == null or recipe.is_empty():
		return { "ok": false, "reason": "invalid_recipe" }
	var party_arr: Array = gs.get("party") as Array
	var box_arr: Array = gs.get("storage_box") as Array
	if host_party_index < 0 or host_party_index >= party_arr.size() or donor_box_index < 0 or donor_box_index >= box_arr.size():
		return { "ok": false, "reason": "invalid_indices" }
	var donor_mon: Dictionary = (box_arr[donor_box_index] as Dictionary).duplicate(true)
	var host_mon: Dictionary = party_arr[host_party_index] as Dictionary
	var host_sp := str(host_mon.get("species_id", "")).strip_edges().to_lower()
	var donor_sp := str(donor_mon.get("species_id", "")).strip_edges().to_lower()
	var donors_map: Dictionary = recipe.get("donors", {}) as Dictionary
	if host_sp != str(recipe.get("host_species_id", "")) or not donors_map.has(donor_sp):
		return { "ok": false, "reason": "species_mismatch" }
	box_arr.remove_at(donor_box_index)
	party_arr.append(donor_mon)
	var temp_donor_idx := party_arr.size() - 1
	var res := fuse_legendary_pair(host_party_index, temp_donor_idx, key_item_id, auto_save, gs)
	if not bool(res.get("ok", false)):
		party_arr.remove_at(temp_donor_idx)
		box_arr.insert(donor_box_index, donor_mon)
		return res
	if gs.has_signal("storage_box_changed"):
		gs.emit_signal("storage_box_changed")
	res["donor_source"] = "storage_box"
	return res


static func _apply_triple_signature_moves(host_mon: Dictionary, fd: Dictionary) -> Dictionary:
	var swap_rules: Dictionary = fd.get("signature_move_swap", {}) as Dictionary
	var swapped_moves_log: Dictionary = (host_mon.get("fusion_swapped_moves", {}) as Dictionary).duplicate(true) if (host_mon.get("fusion_swapped_moves") is Dictionary) else {}
	var moves_arr: Array = (host_mon.get("moves", []) as Array).duplicate()
	var applied_target := ""
	for from_mv_raw in swap_rules.keys():
		var from_mv := str(from_mv_raw).strip_edges().to_lower()
		var to_mv := str(swap_rules[from_mv_raw]).strip_edges().to_lower()
		var m_idx := moves_arr.find(from_mv)
		if m_idx >= 0:
			moves_arr[m_idx] = to_mv
			# Chain rollback cleanly back to base Kyurem's original move (e.g. ice_burn -> glaciate)
			var root_orig := str(swapped_moves_log.get(from_mv, from_mv))
			swapped_moves_log.erase(from_mv)
			swapped_moves_log[to_mv] = root_orig
			applied_target = to_mv
			break
	if applied_target.is_empty() and not swap_rules.is_empty():
		var fallback_to := str(swap_rules.values()[0]).strip_edges().to_lower()
		if not fallback_to.is_empty() and not moves_arr.has(fallback_to):
			if moves_arr.size() < 4:
				moves_arr.append(fallback_to)
				swapped_moves_log[fallback_to] = ""
			else:
				var rep := str(moves_arr[3]).strip_edges().to_lower()
				moves_arr[3] = fallback_to
				swapped_moves_log[fallback_to] = str(swapped_moves_log.get(rep, rep))
	host_mon["moves"] = moves_arr

	# Keep bonus learnset moves (e.g., blue_flare, bolt_strike, primordial_tri_flare) accessible in learned_moves!
	var bonus_mvs: Variant = fd.get("bonus_learnset_moves", [])
	if bonus_mvs is Array and not (bonus_mvs as Array).is_empty():
		var lm: Array = (host_mon.get("learned_moves", []) as Array).duplicate() if (host_mon.get("learned_moves") is Array) else []
		for mv_a in moves_arr:
			var m_s := str(mv_a).strip_edges().to_lower()
			if not m_s.is_empty() and not lm.has(m_s):
				lm.append(m_s)
		for bm in (bonus_mvs as Array):
			var b_s := str(bm).strip_edges().to_lower()
			if not b_s.is_empty() and not lm.has(b_s):
				lm.append(b_s)
		host_mon["learned_moves"] = lm
		host_mon["learned_move_history"] = lm.duplicate()
	host_mon["fusion_swapped_moves"] = swapped_moves_log
	return swapped_moves_log


static func preview_triple_fusion_result(
	host_mon: Dictionary,
	donor1_mon: Dictionary,
	donor2_mon: Dictionary,
	result_form_id: String = "fossil_tricore_sovereign",
	gs_override: Node = null
) -> Dictionary:
	var gs := _get_game_state(gs_override)
	var sim: Dictionary = host_mon.duplicate(true)
	apply_form_to_member_dict(sim, result_form_id, gs, true, false)
	var fd := get_form_data(result_form_id)
	var any_shiny := bool(host_mon.get("is_shiny", false)) or bool(donor1_mon.get("is_shiny", false)) or bool(donor2_mon.get("is_shiny", false))
	return {
		"form_id": _normalize_form_id(result_form_id),
		"display_name": str(fd.get("display_name", "Tri-Core Sovereign")),
		"types": (fd.get("types", ["Dragon", "Ice"]) as Array).duplicate(),
		"ability_id": str(fd.get("ability_id", "tao_equilibrium")),
		"sprite_path": str(fd.get("sprite_path", "")),
		"move_swaps": (fd.get("signature_move_swap", {}) as Dictionary).duplicate(true),
		"bonus_learnset_moves": (fd.get("bonus_learnset_moves", []) as Array).duplicate(),
		"base_stats": (fd.get("base_stats", {}) as Dictionary).duplicate(true),
		"stats": {
			"hp": int(sim.get("max_hp", 100)),
			"atk": int(sim.get("atk", 50)),
			"def": int(sim.get("def", 50)),
			"sp_atk": int(sim.get("sp_atk", 50)),
			"sp_def": int(sim.get("sp_def", 50)),
			"spd": int(sim.get("spd", 50)),
		},
		"donor_names": [str(donor1_mon.get("display_name", "")), str(donor2_mon.get("display_name", ""))],
		"is_shiny": any_shiny,
	}


static func fuse_legendary_trio(
	host_party_index: int,
	donor1_party_index: int,
	donor2_party_index: int,
	key_item_id: String = "tricore_splicer",
	auto_save: bool = false,
	gs_override: Node = null
) -> Dictionary:
	## Executes a direct 3-slot Triple Fusion (Fossil Legendaries via Tri-Core Splicer OR
	## Kyurem + Reshiram + Zekrom -> Original Dragon via DNA Splicers), storing BOTH serialized
	## donor creatures in `host["fused_partners_data"]` (`Array[Dictionary]` of size 2) alongside
	## `original_host_snapshot` so separation restores all 3 with exact is_shiny/IVs/EVs/level/moves!
	_ensure_loaded()
	var gs := _get_game_state(gs_override)
	var recipe := get_fusion_recipe(key_item_id)
	if gs == null or recipe.is_empty() or not (bool(recipe.get("is_triple", false)) or bool(recipe.get("supports_triple", false))):
		return { "ok": false, "reason": "invalid_triple_recipe" }
	var party_arr: Array = gs.get("party") as Array
	var idxs: Array[int] = [host_party_index, donor1_party_index, donor2_party_index]
	var seen_i: Dictionary = {}
	for i in idxs:
		if i < 0 or i >= party_arr.size() or seen_i.has(i):
			return { "ok": false, "reason": "invalid_indices" }
		seen_i[i] = true

	var req_host := str(recipe.get("host_species_id", "ignition_fossil")).strip_edges().to_lower()
	var req_donors_raw: Variant = recipe.get("required_donors", ["conduit_fossil", "extinction_fossil"])
	var req_donors: Array[String] = []
	for rd in (req_donors_raw as Array):
		req_donors.append(str(rd).strip_edges().to_lower())
	if req_donors.size() != 2:
		return { "ok": false, "reason": "invalid_donor_spec" }

	# Match all 3 selected party slots to [host, donor1, donor2] cleanly regardless of selection order
	var by_sp: Dictionary = {}
	for pi in idxs:
		var m: Dictionary = party_arr[pi] as Dictionary
		if bool(m.get("is_egg", false)) or bool(m.get("is_fused", false)) or bool(m.get("is_triple_fused", false)):
			return { "ok": false, "reason": "invalid_member_state" }
		if m.get("fused_partners_data") is Array and not (m["fused_partners_data"] as Array).is_empty():
			return { "ok": false, "reason": "already_triple_fused" }
		by_sp[str(m.get("species_id", "")).strip_edges().to_lower()] = pi

	if not by_sp.has(req_host) or not by_sp.has(req_donors[0]) or not by_sp.has(req_donors[1]):
		return { "ok": false, "reason": "trio_species_mismatch" }

	var h_idx: int = int(by_sp[req_host])
	var d1_idx: int = int(by_sp[req_donors[0]])
	var d2_idx: int = int(by_sp[req_donors[1]])
	var host_mon: Dictionary = (party_arr[h_idx] as Dictionary).duplicate(true)
	var donor1_mon: Dictionary = (party_arr[d1_idx] as Dictionary).duplicate(true)
	var donor2_mon: Dictionary = (party_arr[d2_idx] as Dictionary).duplicate(true)

	var ser_host: Dictionary = gs.call("_serialize_creature_dict", host_mon) if gs.has_method("_serialize_creature_dict") else host_mon.duplicate(true)
	var ser_d1: Dictionary = gs.call("_serialize_creature_dict", donor1_mon) if gs.has_method("_serialize_creature_dict") else donor1_mon.duplicate(true)
	var ser_d2: Dictionary = gs.call("_serialize_creature_dict", donor2_mon) if gs.has_method("_serialize_creature_dict") else donor2_mon.duplicate(true)
	for pair_d in [[donor1_mon, ser_d1], [donor2_mon, ser_d2]]:
		var d_held := str((pair_d[0] as Dictionary).get("held_item", "")).strip_edges().to_lower()
		if not d_held.is_empty():
			var bag_t: Variant = gs.get("bag")
			if bag_t is Dictionary:
				(bag_t as Dictionary)[d_held] = int((bag_t as Dictionary).get(d_held, 0)) + 1
			(pair_d[1] as Dictionary)["held_item"] = ""

	var result_fid := str(recipe.get("triple_result_form_id", recipe.get("result_form_id", "fossil_tricore_sovereign"))).strip_edges().to_lower()
	var trio_id := str(recipe.get("trio_id", "legendary_fossils")).strip_edges().to_lower()

	# Strictly gate every Triple Fusion recipe behind defeating its corresponding 3-Head Boss!
	var boss_fid := TriCoreRegistry.resolve_triple_fusion_id(result_fid)
	if boss_fid.is_empty():
		boss_fid = TriCoreRegistry.resolve_triple_fusion_id(trio_id)
	if not boss_fid.is_empty() and gs.has_method("is_triple_fusion_unlocked") and not bool(gs.call("is_triple_fusion_unlocked", boss_fid)):
		var lock_hint: String = str(gs.call("get_triple_boss_unlock_hint", boss_fid)) if gs.has_method("get_triple_boss_unlock_hint") else "DEFEAT 3-HEAD BOSS TO UNLOCK"
		return {
			"ok": false,
			"locked": true,
			"fusion_id": boss_fid,
			"unlock_hint": lock_hint,
			"reason": lock_hint,
		}
	var any_shiny := bool(host_mon.get("is_shiny", false)) or bool(donor1_mon.get("is_shiny", false)) or bool(donor2_mon.get("is_shiny", false))

	var fd := get_form_data(result_fid)
	var swapped_log := _apply_triple_signature_moves(host_mon, fd)

	host_mon["is_fused"] = true
	host_mon["is_triple_fused"] = true
	host_mon["triple_trio_id"] = trio_id
	host_mon["triple_species_ids"] = [req_host, req_donors[0], req_donors[1]]
	host_mon["head_species_id"] = req_host
	host_mon["body_species_id"] = req_donors[0]
	host_mon["head_id"] = req_host
	host_mon["body_id"] = req_donors[0]
	host_mon["fusion_item_id"] = key_item_id.strip_edges().to_lower()
	host_mon["fused_partners_data"] = [ser_d1, ser_d2]
	host_mon.erase("fused_partner_data")
	host_mon["original_host_snapshot"] = ser_host
	host_mon["original_parent_snapshots"] = [ser_host.duplicate(true), ser_d1.duplicate(true), ser_d2.duplicate(true)]
	host_mon["is_shiny"] = any_shiny

	var form_res := apply_form_to_member_dict(host_mon, result_fid, gs, true, false)
	if not bool(form_res.get("ok", false)):
		return form_res

	# Remove donor slots cleanly (highest index first) while tracking host's final slot index!
	var remove_idxs: Array[int] = [d1_idx, d2_idx]
	remove_idxs.sort()
	var final_host_idx := h_idx
	if remove_idxs[1] < final_host_idx:
		final_host_idx -= 1
	if remove_idxs[0] < final_host_idx:
		final_host_idx -= 1
	party_arr.remove_at(remove_idxs[1])
	party_arr.remove_at(remove_idxs[0])
	party_arr[final_host_idx] = host_mon

	if gs.has_signal("party_changed"):
		gs.emit_signal("party_changed")
	if auto_save and gs.has_method("save_game"):
		gs.call("save_game")

	return {
		"ok": true,
		"is_triple": true,
		"host_party_index": final_host_idx,
		"form_id": result_fid,
		"trio_id": trio_id,
		"display_name": str(host_mon.get("display_name", str(fd.get("display_name", result_fid)))),
		"donor_species_ids": [req_donors[0], req_donors[1]],
		"stored_partners_count": (host_mon["fused_partners_data"] as Array).size(),
		"swapped_moves": swapped_log.duplicate(true),
		"is_shiny": bool(host_mon.get("is_shiny", false)),
	}


static func upgrade_pair_fusion_to_trio(
	pair_fused_host_index: int,
	third_donor_party_index: int,
	key_item_id: String = "dna_splicers",
	auto_save: bool = false,
	gs_override: Node = null
) -> Dictionary:
	## Upgrades an existing 2-Way Legendary Fusion (White Kyurem holding Reshiram, or
	## Black Kyurem holding Zekrom) + the missing third dragon in party directly into the
	## 3-Way Original Dragon (`kyurem_original`), storing BOTH Reshiram & Zekrom in
	## `fused_partners_data` while preserving exact is_shiny, IVs, EVs, level & movesets!
	_ensure_loaded()
	var gs := _get_game_state(gs_override)
	var recipe := get_fusion_recipe(key_item_id)
	if gs == null or recipe.is_empty() or not bool(recipe.get("supports_triple", false)):
		return { "ok": false, "reason": "invalid_upgrade_recipe" }
	var party_arr: Array = gs.get("party") as Array
	if pair_fused_host_index < 0 or pair_fused_host_index >= party_arr.size() or third_donor_party_index < 0 or third_donor_party_index >= party_arr.size() or pair_fused_host_index == third_donor_party_index:
		return { "ok": false, "reason": "invalid_indices" }

	var host_mon: Dictionary = (party_arr[pair_fused_host_index] as Dictionary).duplicate(true)
	var third_mon: Dictionary = (party_arr[third_donor_party_index] as Dictionary).duplicate(true)
	if bool(host_mon.get("is_egg", false)) or bool(third_mon.get("is_egg", false)):
		return { "ok": false, "reason": "is_egg" }
	var req_host := str(recipe.get("host_species_id", "kyurem")).strip_edges().to_lower()
	var req_donors_raw: Variant = recipe.get("required_donors", ["reshiram", "zekrom"])
	var req_donors: Array[String] = []
	for rd in (req_donors_raw as Array):
		req_donors.append(str(rd).strip_edges().to_lower())
	if str(host_mon.get("species_id", "")).strip_edges().to_lower() != req_host or req_donors.size() != 2:
		return { "ok": false, "reason": "host_mismatch" }

	var stored_partner_raw: Variant = host_mon.get("fused_partner_data", {})
	if not (stored_partner_raw is Dictionary) or (stored_partner_raw as Dictionary).is_empty():
		return { "ok": false, "reason": "host_not_pair_fused" }
	var stored_d1: Dictionary = (stored_partner_raw as Dictionary).duplicate(true)
	var stored_sp := str(stored_d1.get("species_id", "")).strip_edges().to_lower()
	var third_sp := str(third_mon.get("species_id", "")).strip_edges().to_lower()
	if not ((stored_sp == req_donors[0] and third_sp == req_donors[1]) or (stored_sp == req_donors[1] and third_sp == req_donors[0])):
		return { "ok": false, "reason": "missing_donor_mismatch" }

	var upg_result_fid := str(recipe.get("triple_result_form_id", "kyurem_original")).strip_edges().to_lower()
	var upg_boss_fid := TriCoreRegistry.resolve_triple_fusion_id(upg_result_fid)
	if not upg_boss_fid.is_empty() and gs.has_method("is_triple_fusion_unlocked") and not bool(gs.call("is_triple_fusion_unlocked", upg_boss_fid)):
		var upg_hint: String = str(gs.call("get_triple_boss_unlock_hint", upg_boss_fid)) if gs.has_method("get_triple_boss_unlock_hint") else "DEFEAT 3-HEAD BOSS TO UNLOCK"
		return {
			"ok": false,
			"locked": true,
			"fusion_id": upg_boss_fid,
			"unlock_hint": upg_hint,
			"reason": upg_hint,
		}

	var ser_third: Dictionary = gs.call("_serialize_creature_dict", third_mon) if gs.has_method("_serialize_creature_dict") else third_mon.duplicate(true)
	var third_held := str(third_mon.get("held_item", "")).strip_edges().to_lower()
	if not third_held.is_empty():
		var bag_u: Variant = gs.get("bag")
		if bag_u is Dictionary:
			(bag_u as Dictionary)[third_held] = int((bag_u as Dictionary).get(third_held, 0)) + 1
		ser_third["held_item"] = ""
	# Keep canonical donor order [reshiram, zekrom] inside fused_partners_data!
	var ordered_donors: Array[Dictionary] = []
	if stored_sp == req_donors[0]:
		ordered_donors = [stored_d1, ser_third]
	else:
		ordered_donors = [ser_third, stored_d1]

	# Preserve clean pre-pair base Host snapshot (if older pair fusion didn't store original_host_snapshot, synthesize cleanly!)
	var base_host_snap: Dictionary = {}
	if host_mon.get("original_host_snapshot") is Dictionary and not (host_mon["original_host_snapshot"] as Dictionary).is_empty():
		base_host_snap = (host_mon["original_host_snapshot"] as Dictionary).duplicate(true)
	else:
		base_host_snap = gs.call("_serialize_creature_dict", host_mon) if gs.has_method("_serialize_creature_dict") else host_mon.duplicate(true)
		base_host_snap["current_form_id"] = ""
		base_host_snap.erase("fused_partner_data")
		var sw_prev: Variant = host_mon.get("fusion_swapped_moves", {})
		if sw_prev is Dictionary and not (sw_prev as Dictionary).is_empty():
			var rev_mvs: Array = (base_host_snap.get("moves", []) as Array).duplicate()
			for to_m in (sw_prev as Dictionary).keys():
				var idx_m := rev_mvs.find(str(to_m))
				if idx_m >= 0:
					var orig_m := str((sw_prev as Dictionary)[to_m])
					if orig_m.is_empty():
						rev_mvs.remove_at(idx_m)
					else:
						rev_mvs[idx_m] = orig_m
			base_host_snap["moves"] = rev_mvs

	var result_fid := str(recipe.get("triple_result_form_id", "kyurem_original")).strip_edges().to_lower()
	var trio_id := str(recipe.get("trio_id", "tao_trio")).strip_edges().to_lower()
	var fd := get_form_data(result_fid)
	var swapped_log := _apply_triple_signature_moves(host_mon, fd)
	var any_shiny := bool(host_mon.get("is_shiny", false)) or bool(ordered_donors[0].get("is_shiny", false)) or bool(ordered_donors[1].get("is_shiny", false))

	host_mon["is_fused"] = true
	host_mon["is_triple_fused"] = true
	host_mon["triple_trio_id"] = trio_id
	host_mon["triple_species_ids"] = [req_host, req_donors[0], req_donors[1]]
	host_mon["head_species_id"] = req_host
	host_mon["body_species_id"] = req_donors[0]
	host_mon["head_id"] = req_host
	host_mon["body_id"] = req_donors[0]
	host_mon["fusion_item_id"] = key_item_id.strip_edges().to_lower()
	host_mon["fused_partners_data"] = ordered_donors
	host_mon.erase("fused_partner_data")
	host_mon["original_host_snapshot"] = base_host_snap
	host_mon["original_parent_snapshots"] = [base_host_snap.duplicate(true), ordered_donors[0].duplicate(true), ordered_donors[1].duplicate(true)]
	host_mon["is_shiny"] = any_shiny

	var form_res := apply_form_to_member_dict(host_mon, result_fid, gs, true, false)
	if not bool(form_res.get("ok", false)):
		return form_res

	party_arr.remove_at(third_donor_party_index)
	var final_host_idx := pair_fused_host_index - (1 if third_donor_party_index < pair_fused_host_index else 0)
	party_arr[final_host_idx] = host_mon

	if gs.has_signal("party_changed"):
		gs.emit_signal("party_changed")
	if auto_save and gs.has_method("save_game"):
		gs.call("save_game")

	return {
		"ok": true,
		"is_triple": true,
		"upgraded_from_pair": true,
		"host_party_index": final_host_idx,
		"form_id": result_fid,
		"trio_id": trio_id,
		"display_name": str(host_mon.get("display_name", "Original Dragon")),
		"donor_species_ids": [req_donors[0], req_donors[1]],
		"stored_partners_count": 2,
		"swapped_moves": swapped_log.duplicate(true),
		"is_shiny": bool(host_mon.get("is_shiny", false)),
	}


static func separate_legendary_trio(
	fused_party_index: int,
	auto_save: bool = false,
	gs_override: Node = null
) -> Dictionary:
	## Reverses a 3-slot Legendary Triple Fusion cleanly:
	##  - Restores Host from `original_host_snapshot` (or `original_parent_snapshots[0]`)
	##  - Restores BOTH donor creatures from `fused_partners_data` (up to 2 stored donors)
	##    back into GameState.party or AmberBox (storage_box) if party is full!
	##  - Strictly preserves is_shiny, IVs, EVs, level, and movesets for ALL THREE creatures!
	_ensure_loaded()
	var gs := _get_game_state(gs_override)
	if gs == null:
		return { "ok": false, "reason": "no_game_state" }
	var party_arr: Array = gs.get("party") as Array
	if fused_party_index < 0 or fused_party_index >= party_arr.size():
		return { "ok": false, "reason": "invalid_index" }

	var fused_mon: Dictionary = party_arr[fused_party_index] as Dictionary
	var raw_partners: Array = (fused_mon.get("fused_partners_data", []) as Array) if (fused_mon.get("fused_partners_data") is Array) else []
	var raw_snaps: Array = (fused_mon.get("original_parent_snapshots", []) as Array) if (fused_mon.get("original_parent_snapshots") is Array) else []
	if raw_partners.is_empty() and raw_snaps.size() >= 3:
		raw_partners = [raw_snaps[1], raw_snaps[2]]
	if raw_partners.size() < 2:
		return { "ok": false, "reason": "not_triple_fused" }

	var host_snap: Dictionary = {}
	if fused_mon.get("original_host_snapshot") is Dictionary and not (fused_mon["original_host_snapshot"] as Dictionary).is_empty():
		host_snap = (fused_mon["original_host_snapshot"] as Dictionary).duplicate(true)
	elif raw_snaps.size() >= 1 and raw_snaps[0] is Dictionary:
		host_snap = (raw_snaps[0] as Dictionary).duplicate(true)

	var fused_hp := int(fused_mon.get("hp", 1))
	var fused_max_hp := maxi(1, int(fused_mon.get("max_hp", 1)))
	var hp_pct := clampf(float(fused_hp) / float(fused_max_hp), 0.0, 1.0)

	# 1. Restore Host cleanly (reverting form, base stats, ability, display_name, and any swapped/bonus moves!)
	var host_restored: Dictionary = host_snap.duplicate(true) if not host_snap.is_empty() else fused_mon.duplicate(true)
	if host_snap.is_empty():
		var t_ids: Array = fused_mon.get("triple_species_ids", []) as Array
		if not t_ids.is_empty():
			host_restored["species_id"] = str(t_ids[0]).strip_edges().to_lower()
		var sw_log: Variant = fused_mon.get("fusion_swapped_moves", {})
		if sw_log is Dictionary and not (sw_log as Dictionary).is_empty():
			var rev_mvs: Array = (host_restored.get("moves", []) as Array).duplicate()
			for to_mv_raw in (sw_log as Dictionary).keys():
				var to_mv := str(to_mv_raw).strip_edges().to_lower()
				var orig_mv := str((sw_log as Dictionary)[to_mv_raw]).strip_edges().to_lower()
				var idx_m := rev_mvs.find(to_mv)
				if idx_m >= 0:
					if orig_mv.is_empty():
						rev_mvs.remove_at(idx_m)
					else:
						rev_mvs[idx_m] = orig_mv
			host_restored["moves"] = rev_mvs
	if gs.has_method("_normalize_creature_dict"):
		host_restored = gs.call("_normalize_creature_dict", host_restored) as Dictionary
	for fk in ["is_fused", "is_triple_fused", "triple_trio_id", "triple_species_ids", "fused_partners_data", "fused_partner_data", "original_host_snapshot", "original_parent_snapshots", "fusion_item_id", "fusion_swapped_moves", "head_species_id", "body_species_id", "head_id", "body_id"]:
		host_restored.erase(fk)
	host_restored["is_fused"] = false
	host_restored["is_triple_fused"] = false
	var target_host_form := str(host_snap.get("current_form_id", "")).strip_edges().to_lower()
	apply_form_to_member_dict(host_restored, target_host_form, gs, false, false)
	if host_snap.has("is_shiny"):
		host_restored["is_shiny"] = bool(host_snap["is_shiny"])
	if host_snap.get("ivs") is Dictionary and not (host_snap["ivs"] as Dictionary).is_empty():
		host_restored["ivs"] = (host_snap["ivs"] as Dictionary).duplicate(true)
	if fused_mon.get("evs") is Dictionary and not (fused_mon["evs"] as Dictionary).is_empty():
		host_restored["evs"] = (fused_mon["evs"] as Dictionary).duplicate(true)
	elif host_snap.get("evs") is Dictionary and not (host_snap["evs"] as Dictionary).is_empty():
		host_restored["evs"] = (host_snap["evs"] as Dictionary).duplicate(true)
	if fused_mon.get("hyper_trained_stats") is Array and not (fused_mon["hyper_trained_stats"] as Array).is_empty():
		host_restored["hyper_trained_stats"] = (fused_mon["hyper_trained_stats"] as Array).duplicate(true)
		if host_restored.get("ivs") is Dictionary:
			var hr_ivs: Dictionary = host_restored["ivs"] as Dictionary
			for htk in (host_restored["hyper_trained_stats"] as Array):
				hr_ivs[str(htk)] = 31
			host_restored["ivs"] = hr_ivs
	if not str(fused_mon.get("nature_stat_override", "")).strip_edges().is_empty():
		host_restored["nature_stat_override"] = str(fused_mon.get("nature_stat_override", "")).strip_edges().to_lower()
	host_restored["friendship"] = maxi(int(host_restored.get("friendship", 70)), int(fused_mon.get("friendship", 70)))
	# Preserve the live held item from the fused mon (preventing item loss or stale-snapshot duplication!)
	host_restored["held_item"] = str(fused_mon.get("held_item", "")).strip_edges().to_lower()
	if host_snap.get("moves") is Array and not (host_snap["moves"] as Array).is_empty():
		host_restored["moves"] = (host_snap["moves"] as Array).duplicate(true)
	if host_snap.get("learned_moves") is Array and not (host_snap["learned_moves"] as Array).is_empty():
		host_restored["learned_moves"] = (host_snap["learned_moves"] as Array).duplicate(true)
		host_restored["learned_move_history"] = (host_snap["learned_moves"] as Array).duplicate(true)
	if host_snap.has("level"):
		host_restored["level"] = maxi(int(host_snap["level"]), int(fused_mon.get("level", int(host_snap["level"]))))
	if gs.has_method("_recalculate_member_stats"):
		gs.call("_recalculate_member_stats", host_restored)
	var h_max := maxi(1, int(host_restored.get("max_hp", 20)))
	host_restored["hp"] = 0 if fused_hp <= 0 else clampi(int(roundf(hp_pct * float(h_max))), 1, h_max)
	party_arr[fused_party_index] = host_restored

	# 2. Restore BOTH stored donor fossils cleanly into party (or AmberBox / storage_box if full!)
	var max_party := int(gs.get("MAX_PARTY_SIZE")) if "MAX_PARTY_SIZE" in gs else 6
	var box_arr: Array = gs.get("storage_box") as Array
	var restored_donors: Array[Dictionary] = []
	var donor_species_ids: Array[String] = []
	var donor_destinations: Array[String] = []
	var overflow_count: int = 0

	for di in range(2):
		var d_raw: Dictionary = (raw_partners[di] as Dictionary).duplicate(true)
		var d_restored: Dictionary = d_raw.duplicate(true)
		if gs.has_method("_normalize_creature_dict"):
			d_restored = gs.call("_normalize_creature_dict", d_restored) as Dictionary
		for fk in ["is_fused", "is_triple_fused", "triple_trio_id", "triple_species_ids", "fused_partners_data", "fused_partner_data", "original_host_snapshot", "original_parent_snapshots", "fusion_item_id", "fusion_swapped_moves"]:
			d_restored.erase(fk)
		d_restored["is_fused"] = false
		d_restored["is_triple_fused"] = false
		if d_raw.has("is_shiny"):
			d_restored["is_shiny"] = bool(d_raw["is_shiny"])
		if d_raw.get("ivs") is Dictionary and not (d_raw["ivs"] as Dictionary).is_empty():
			d_restored["ivs"] = (d_raw["ivs"] as Dictionary).duplicate(true)
		if d_raw.get("evs") is Dictionary and not (d_raw["evs"] as Dictionary).is_empty():
			d_restored["evs"] = (d_raw["evs"] as Dictionary).duplicate(true)
		if d_raw.get("moves") is Array and not (d_raw["moves"] as Array).is_empty():
			d_restored["moves"] = (d_raw["moves"] as Array).duplicate(true)
		if d_raw.has("level"):
			d_restored["level"] = int(d_raw["level"])
		if gs.has_method("_recalculate_member_stats"):
			gs.call("_recalculate_member_stats", d_restored)
		if d_raw.has("hp"):
			d_restored["hp"] = clampi(int(d_raw["hp"]), 0, maxi(1, int(d_restored.get("max_hp", 20))))
		restored_donors.append(d_restored)
		donor_species_ids.append(str(d_restored.get("species_id", "")))

		if party_arr.size() < max_party:
			party_arr.append(d_restored)
			donor_destinations.append("party")
		else:
			box_arr.append(d_restored)
			donor_destinations.append("storage_box")
			overflow_count += 1

	if overflow_count > 0 and gs.has_signal("storage_box_changed"):
		gs.emit_signal("storage_box_changed")
	if gs.has_signal("party_changed"):
		gs.emit_signal("party_changed")
	if auto_save and gs.has_method("save_game"):
		gs.call("save_game")

	return {
		"ok": true,
		"is_triple": true,
		"host_species_id": str(host_restored.get("species_id", "")),
		"donor_species_id": ", ".join(donor_species_ids),
		"donor_species_ids": donor_species_ids,
		"donor_destinations": donor_destinations,
		"overflow_count": overflow_count,
		"restored_creatures": [host_restored, restored_donors[0], restored_donors[1]],
		"host_is_shiny": bool(host_restored.get("is_shiny", false)),
	}


# ==============================================================================
# 4. BATTLE-ENTRY, PRML, IN-BATTLE MOVE & IN-BATTLE HP TRANSFORM TRIGGERS
# ==============================================================================

static func _item_matches_form_requirement(fd: Dictionary, held_item: String) -> bool:
	var held_k := held_item.strip_edges().to_lower()
	var req_ids: Variant = fd.get("required_item_ids", [])
	if req_ids is Array and not (req_ids as Array).is_empty():
		for raw_id in (req_ids as Array):
			if str(raw_id).strip_edges().to_lower() == held_k:
				return true
		return false
	var req_item := str(fd.get("required_item_id", "")).strip_edges().to_lower()
	if req_item.is_empty():
		return true
	return held_k == req_item


static func check_battle_entry_transform(battler: ArenaBattler) -> Dictionary:
	## Checks Primal Groudon (Red Orb -> Desolate Land), Primal Kyogre (Blue Orb -> Primordial Sea),
	## AND Ultra Necrozma (Dusk Mane / Dawn Wings holding Ultranecrozium Z or Ultranecrozium Relic)
	## on BattleArena entry or switch-in!
	_ensure_loaded()
	if not is_instance_valid(battler):
		return {}
	var sp := battler.species_id.strip_edges().to_lower()
	var cur_f := battler.current_form_id.strip_edges().to_lower()
	var held := battler.held_item.strip_edges().to_lower()
	for fid_raw in _forms.keys():
		var fd: Dictionary = _forms[fid_raw] as Dictionary
		var trig := str(fd.get("trigger_type", ""))
		if trig != "battle_entry" and not bool(fd.get("allow_battle_entry", false)):
			continue
		if str(fd.get("base_species_id", "")) != sp:
			continue
		if cur_f == str(fid_raw):
			continue
		var allowed_src: Variant = fd.get("allowed_source_forms", [])
		if allowed_src is Array and not (allowed_src as Array).is_empty():
			if not (allowed_src as Array).has(cur_f):
				continue
		if not _item_matches_form_requirement(fd, held):
			continue
		return fd.duplicate(true)
	return {}


static func check_prml_transform(battler: ArenaBattler) -> Dictionary:
	## Checks Mega Rayquaza (knows dragon_ascent, no held item required),
	## Mega Mewtwo X/Y (mewtwonite_x / mewtwonite_y), and Ultra Necrozma
	## (necrozma_dusk_mane / necrozma_dawn_wings holding ultranecrozium_z / ultranecrozium_relic) when PRML is pressed!
	_ensure_loaded()
	if not is_instance_valid(battler):
		return {}
	var sp := battler.species_id.strip_edges().to_lower()
	var cur_f := battler.current_form_id.strip_edges().to_lower()
	var held := battler.held_item.strip_edges().to_lower()

	for fid_raw in _forms.keys():
		var fd: Dictionary = _forms[fid_raw] as Dictionary
		if str(fd.get("trigger_type", "")) != "prml_transform":
			continue
		if str(fd.get("base_species_id", "")) != sp:
			continue
		if cur_f == str(fid_raw):
			continue
		var allowed_src: Variant = fd.get("allowed_source_forms", [])
		if allowed_src is Array and not (allowed_src as Array).is_empty():
			if not (allowed_src as Array).has(cur_f):
				continue
		if not _item_matches_form_requirement(fd, held):
			continue
		var req_move := str(fd.get("required_move_id", "")).strip_edges().to_lower()
		if not req_move.is_empty():
			var has_mv := false
			for m in battler.moves:
				if m != null and m.move_id.strip_edges().to_lower() == req_move:
					has_mv = true
					break
			if not has_mv:
				continue
		return fd.duplicate(true)
	return {}


static func check_in_battle_move_transform(battler: ArenaBattler, move_id: String) -> Dictionary:
	## Meloetta casting `relic_song` swaps `meloetta_aria` <-> `meloetta_pirouette`!
	_ensure_loaded()
	if not is_instance_valid(battler):
		return {}
	var sp := battler.species_id.strip_edges().to_lower()
	var mid := move_id.strip_edges().to_lower()
	if sp == "meloetta" and mid == "relic_song":
		var next_f := "meloetta_aria" if battler.current_form_id == "meloetta_pirouette" else "meloetta_pirouette"
		return get_form_data(next_f)
	return {}


static func check_in_battle_hp_transform(battler: ArenaBattler) -> Dictionary:
	## Zygarde with `power_construct` dropping below 50% HP transforms into `zygarde_complete`!
	_ensure_loaded()
	if not is_instance_valid(battler) or battler.hp <= 0 or battler.max_hp <= 0:
		return {}
	var sp := battler.species_id.strip_edges().to_lower()
	if sp != "zygarde" or battler.current_form_id == "zygarde_complete":
		return {}
	if AbilityManager.normalize_id(battler.ability) != "power_construct":
		return {}
	var hp_ratio := float(battler.hp) / float(maxi(1, battler.max_hp))
	if hp_ratio < 0.50:
		return get_form_data("zygarde_complete")
	return {}


static func get_prml_stat_boosts(species_id: String) -> Dictionary:
	## Returns the canonical 6-stat flat base-stat additions for PRML Awakening
	## from res://data/original_legendaries.json (or legendary_forms.json fallback).
	_ensure_loaded()
	var sp := species_id.strip_edges().to_lower()
	var orig := OriginalLegendariesDB.get_prml_stat_boosts(sp)
	if not orig.is_empty():
		return orig
	for fid_raw in _forms.keys():
		var fd: Dictionary = _forms[fid_raw] as Dictionary
		if str(fd.get("trigger_type", "")) == "prml_transform" and str(fd.get("base_species_id", "")) == sp:
			if fd.get("prml_stat_boosts") is Dictionary:
				return (fd["prml_stat_boosts"] as Dictionary).duplicate(true)
	return {}


static func snapshot_pre_prml_state(battler: ArenaBattler) -> void:
	## Captures exact pre-PRML live stats/form once so PRML end or battle end reverts losslessly.
	if not is_instance_valid(battler):
		return
	if not battler._pre_prml_snapshot.is_empty():
		return
	var move_ids_snap: Array[String] = []
	for mv in battler.moves:
		if mv != null:
			move_ids_snap.append(str(mv.move_id))
	battler._pre_prml_snapshot = {
		"current_form_id": battler.current_form_id,
		"display_name": battler.display_name,
		"max_hp": battler.max_hp,
		"atk": battler.atk,
		"def": battler.def,
		"sp_atk": battler.sp_atk,
		"sp_def": battler.sp_def,
		"spd": battler.spd,
		"types": battler.get_form_types(),
		"ability": battler.ability,
		"move_ids": move_ids_snap,
	}


static func _populate_battler_calc_metadata(battler: ArenaBattler, tmp_mon: Dictionary, gs: Node) -> void:
	if gs != null and battler.is_player and battler.party_index >= 0 and battler.party_index < (gs.get("party") as Array).size():
		var src_p: Dictionary = (gs.get("party") as Array)[battler.party_index] as Dictionary
		if src_p.get("evs") is Dictionary:
			tmp_mon["evs"] = (src_p["evs"] as Dictionary).duplicate(true)
		if src_p.get("ivs") is Dictionary:
			tmp_mon["ivs"] = (src_p["ivs"] as Dictionary).duplicate(true)
		tmp_mon["nature"] = str(src_p.get("nature", "hardy"))
		tmp_mon["nature_stat_override"] = str(src_p.get("nature_stat_override", ""))
		return
	if not battler._source_evs.is_empty():
		tmp_mon["evs"] = battler._source_evs.duplicate(true)
	if not battler._source_ivs.is_empty():
		tmp_mon["ivs"] = battler._source_ivs.duplicate(true)
	if not battler._source_nature.is_empty():
		tmp_mon["nature"] = battler._source_nature
	if not battler._source_nature_override.is_empty():
		tmp_mon["nature_stat_override"] = battler._source_nature_override


static func apply_prml_flat_stat_boosts(battler: ArenaBattler, gs_override: Node = null) -> Dictionary:
	## Applies flat base-stat additions (`prml_stat_boosts`) for Original Legendaries during PRML
	## without mutating GameState.party permanently. Reverted losslessly by revert_prml_state().
	_ensure_loaded()
	if not is_instance_valid(battler):
		return { "ok": false }
	var sp := battler.species_id.strip_edges().to_lower()
	var boosts := get_prml_stat_boosts(sp)
	if boosts.is_empty():
		return { "ok": false, "reason": "no_prml_boosts" }
	var total_boost: int = 0
	for sk in ["hp", "atk", "def", "sp_atk", "sp_def", "spd"]:
		total_boost += int(boosts.get(sk, 0))
	if total_boost <= 0:
		return { "ok": false, "reason": "zero_boost" }

	snapshot_pre_prml_state(battler)
	var gs := _get_game_state(gs_override)
	var boosted_base := OriginalLegendariesDB.get_prml_boosted_base_stats(sp)
	if boosted_base.is_empty():
		var base_sp_data: Dictionary = gs.call("get_species_data", sp) if (gs != null and gs.has_method("get_species_data")) else get_base_species_data(sp)
		var base_s: Dictionary = (base_sp_data.get("base_stats", {}) as Dictionary)
		for sk in ["hp", "atk", "def", "sp_atk", "sp_def", "spd"]:
			boosted_base[sk] = int(base_s.get(sk, 60)) + int(boosts.get(sk, 0))

	var old_hp := battler.hp
	var old_max_hp := maxi(1, battler.max_hp)
	var hp_pct := clampf(float(old_hp) / float(old_max_hp), 0.0, 1.0)
	var tmp_mon: Dictionary = {
		"species_id": sp,
		"display_name": battler.display_name,
		"level": battler.level,
		"hp": battler.hp,
		"max_hp": battler.max_hp,
		"is_shiny": battler.is_shiny,
		"ability": battler.ability,
		"held_item": battler.held_item,
		"friendship": battler.friendship,
		"base_stats": boosted_base.duplicate(true),
		"anomaly_variant": battler.anomaly_variant,
	}
	_populate_battler_calc_metadata(battler, tmp_mon, gs)
	if gs != null and gs.has_method("_recalculate_member_stats"):
		gs.call("_recalculate_member_stats", tmp_mon)

	var new_max_hp := maxi(1, int(tmp_mon.get("max_hp", old_max_hp)))
	battler.max_hp = new_max_hp
	if old_hp <= 0:
		battler.hp = 0
	elif new_max_hp != old_max_hp:
		battler.hp = clampi(int(roundf(hp_pct * float(new_max_hp))), 1, new_max_hp)
	else:
		battler.hp = clampi(old_hp, 1, new_max_hp)
	battler.atk = maxi(1, int(tmp_mon.get("atk", battler.atk)))
	battler.def = maxi(1, int(tmp_mon.get("def", battler.def)))
	battler.sp_atk = maxi(1, int(tmp_mon.get("sp_atk", battler.sp_atk)))
	battler.sp_def = maxi(1, int(tmp_mon.get("sp_def", battler.sp_def)))
	battler.spd = maxi(1, int(tmp_mon.get("spd", battler.spd)))
	battler._prml_flat_boosts_applied = boosts.duplicate(true)
	battler.hp_changed.emit(battler.hp, battler.max_hp)

	return {
		"ok": true,
		"species_id": sp,
		"boosts": boosts,
		"boosted_base_stats": boosted_base,
		"atk": battler.atk,
		"def": battler.def,
		"sp_atk": battler.sp_atk,
		"sp_def": battler.sp_def,
		"spd": battler.spd,
		"max_hp": battler.max_hp,
	}


static func revert_prml_state(battler: ArenaBattler, _gs_override: Node = null) -> Dictionary:
	## Reverts temporary PRML form & flat base-stat boosts cleanly back to pre-PRML live stats
	## when PRML expires or the battle concludes.
	if not is_instance_valid(battler) or battler._pre_prml_snapshot.is_empty():
		return { "ok": false, "reverted": false }
	var snap: Dictionary = battler._pre_prml_snapshot.duplicate(true)
	var cur_hp := battler.hp
	var cur_max := maxi(1, battler.max_hp)
	var hp_pct := clampf(float(cur_hp) / float(cur_max), 0.0, 1.0)
	var rest_max := maxi(1, int(snap.get("max_hp", cur_max)))

	battler.current_form_id = str(snap.get("current_form_id", ""))
	battler.display_name = str(snap.get("display_name", battler.display_name))
	battler.max_hp = rest_max
	if cur_hp <= 0:
		battler.hp = 0
	elif rest_max != cur_max:
		battler.hp = clampi(int(roundf(hp_pct * float(rest_max))), 1, rest_max)
	else:
		battler.hp = clampi(cur_hp, 1, rest_max)
	battler.atk = maxi(1, int(snap.get("atk", battler.atk)))
	battler.def = maxi(1, int(snap.get("def", battler.def)))
	battler.sp_atk = maxi(1, int(snap.get("sp_atk", battler.sp_atk)))
	battler.sp_def = maxi(1, int(snap.get("sp_def", battler.sp_def)))
	battler.spd = maxi(1, int(snap.get("spd", battler.spd)))
	var rest_types: Variant = snap.get("types", [])
	if rest_types is Array and not (rest_types as Array).is_empty():
		battler.types.clear()
		for t in (rest_types as Array):
			battler.types.append(str(t))
	var previous_ability := battler.ability
	var rest_ab := str(snap.get("ability", ""))
	if not rest_ab.is_empty():
		battler.ability = rest_ab
	battler.refresh_ability_after_form_change(previous_ability)
	var rest_move_ids: Variant = snap.get("move_ids", [])
	if rest_move_ids is Array and not (rest_move_ids as Array).is_empty():
		var restored_moves: Array[MoveVFXData] = []
		for raw_mid in (rest_move_ids as Array):
			var mv_r := MoveDatabase.get_move(str(raw_mid))
			if mv_r != null:
				restored_moves.append(mv_r)
		if not restored_moves.is_empty():
			battler.moves = restored_moves

	battler._pre_prml_snapshot.clear()
	battler._prml_flat_boosts_applied.clear()
	battler.hp_changed.emit(battler.hp, battler.max_hp)
	return {
		"ok": true,
		"reverted": true,
		"display_name": battler.display_name,
		"current_form_id": battler.current_form_id,
		"atk": battler.atk,
		"def": battler.def,
		"sp_atk": battler.sp_atk,
		"sp_def": battler.sp_def,
		"spd": battler.spd,
		"max_hp": battler.max_hp,
	}


static func apply_live_battle_form_transform(battler: ArenaBattler, form_data: Dictionary, gs_override: Node = null) -> Dictionary:
	## Applies a live in-battle transformation onto an active ArenaBattler without mutating
	## the permanent saved GameState.party entry (preserving is_shiny, IVs, EVs, moveset, & HP%!).
	if not is_instance_valid(battler) or form_data.is_empty():
		return { "ok": false }
	var gs := _get_game_state(gs_override)
	var fid := str(form_data.get("form_id", "")).strip_edges().to_lower()
	var trig_type := str(form_data.get("trigger_type", ""))
	var is_hp_boost := (trig_type == "in_battle_hp")
	if trig_type == "prml_transform" or bool(form_data.get("temporary_battle_form", false)):
		snapshot_pre_prml_state(battler)

	# Build temp stat-calc dictionary from battler + party/source EVs/IVs/Nature
	var tmp_mon: Dictionary = {
		"species_id": battler.species_id,
		"display_name": battler.display_name,
		"level": battler.level,
		"hp": battler.hp,
		"max_hp": battler.max_hp,
		"is_shiny": battler.is_shiny,
		"ability": battler.ability,
		"held_item": battler.held_item,
		"friendship": battler.friendship,
		"current_form_id": battler.current_form_id,
		"anomaly_variant": battler.anomaly_variant,
	}
	_populate_battler_calc_metadata(battler, tmp_mon, gs)

	var old_hp := battler.hp
	var old_max_hp := battler.max_hp
	var res := apply_form_to_member_dict(tmp_mon, fid, gs, not is_hp_boost, is_hp_boost)
	if not bool(res.get("ok", false)):
		return res

	battler.current_form_id = fid
	battler.display_name = str(form_data.get("display_name", battler.display_name))
	battler.max_hp = maxi(1, int(tmp_mon.get("max_hp", old_max_hp)))
	battler.hp = clampi(int(tmp_mon.get("hp", old_hp)), 1, battler.max_hp)
	battler.atk = maxi(1, int(tmp_mon.get("atk", battler.atk)))
	battler.def = maxi(1, int(tmp_mon.get("def", battler.def)))
	battler.sp_atk = maxi(1, int(tmp_mon.get("sp_atk", battler.sp_atk)))
	battler.sp_def = maxi(1, int(tmp_mon.get("sp_def", battler.sp_def)))
	battler.spd = maxi(1, int(tmp_mon.get("spd", battler.spd)))
	var f_types: Variant = form_data.get("types", [])
	if f_types is Array and not (f_types as Array).is_empty():
		battler.types.clear()
		for t in (f_types as Array):
			battler.types.append(str(t))
	var previous_ability := battler.ability
	var f_ab := str(form_data.get("ability_id", "")).strip_edges().to_lower()
	if not f_ab.is_empty():
		battler.ability = f_ab
	battler.refresh_ability_after_form_change(previous_ability)
	var swap_rules: Variant = form_data.get("signature_move_swap", {})
	if swap_rules is Dictionary and not (swap_rules as Dictionary).is_empty() and not battler.moves.is_empty():
		var swapped_any := false
		for i_mv in range(battler.moves.size()):
			var cur_mv := battler.moves[i_mv]
			if cur_mv == null:
				continue
			var cur_id := cur_mv.move_id.strip_edges().to_lower()
			if (swap_rules as Dictionary).has(cur_id):
				var new_mv_id := str((swap_rules as Dictionary)[cur_id]).strip_edges().to_lower()
				var new_mv := MoveDatabase.get_move(new_mv_id)
				if new_mv != null:
					battler.moves[i_mv] = new_mv
					swapped_any = true
					break
		if not swapped_any and fid == "necrozma_ultra":
			var ltbs := MoveDatabase.get_move("light_that_burns_the_sky")
			if ltbs != null:
				var has_ltbs := false
				for m_chk in battler.moves:
					if m_chk != null and m_chk.move_id == "light_that_burns_the_sky":
						has_ltbs = true
						break
				if not has_ltbs:
					if battler.moves.size() < 4:
						battler.moves.append(ltbs)
					else:
						battler.moves[0] = ltbs
	var f_boosts: Variant = form_data.get("prml_stat_boosts", {})
	if f_boosts is Dictionary and not (f_boosts as Dictionary).is_empty():
		battler._prml_flat_boosts_applied = (f_boosts as Dictionary).duplicate(true)
	battler.hp_changed.emit(battler.hp, battler.max_hp)

	return {
		"ok": true,
		"form_id": fid,
		"display_name": battler.display_name,
		"ability_id": battler.ability,
		"weather_id": str(form_data.get("weather_id", "")),
		"vfx_color": Color(str(form_data.get("vfx_color", "#F4A236"))),
		"rune_glow_color": Color(str(form_data.get("rune_glow_color", form_data.get("vfx_color", "#F4A236")))),
		"vfx_boost": float(form_data.get("vfx_boost", 1.0)),
		"hp_gained": maxi(0, battler.max_hp - old_max_hp),
		"old_max_hp": old_max_hp,
		"new_max_hp": battler.max_hp,
	}


static func get_primal_vfx_boost(battler: Node) -> float:
	## Returns 1.35x VFX scale/intensity boost for Primal Awakening Era Sovereigns & Accordia!
	_ensure_loaded()
	if battler == null or not is_instance_valid(battler):
		return 1.0
	var cf := str(battler.get("current_form_id")).strip_edges().to_lower() if "current_form_id" in battler else ""
	if not cf.is_empty() and _forms.has(cf):
		return maxf(1.0, float((_forms[cf] as Dictionary).get("vfx_boost", 1.0)))
	return OriginalLegendariesDB.get_primal_vfx_boost_for_battler(battler)


# ==============================================================================
# 5. AUTOMATIC CAPTURE REWARDS & KINDLE MUSEUM RELIC ANTIQUARIAN
# ==============================================================================

static func grant_rewards_for_captured_species(species_id: String, gs_override: Node = null) -> Array[String]:
	## Automatically awards the matching Legendary Relic(s), Plate(s), or Key Item(s)
	## when a Legendary/Mythical is captured (or claimed from the Relic Antiquarian in KindleMuseum)!
	_ensure_loaded()
	var gs := _get_game_state(gs_override)
	var granted: Array[String] = []
	if gs == null:
		return granted
	var sp := species_id.strip_edges().to_lower()
	if DeoxysFormDB.is_deoxys_species_id(sp):
		sp = "deoxys"
	if sp == "necrozma":
		# Strictly gate N-Solarizer, N-Lunarizer, and Ultranecrozium Z behind defeating Ultra Necrozma!
		if not gs.has_method("get_flag") or not bool(gs.call("get_flag", "ultra_necrozma_defeated", false)):
			return granted
	if not _capture_rewards.has(sp):
		return granted

	var spec: Dictionary = _capture_rewards[sp] as Dictionary
	var is_key := bool(spec.get("is_key_item", false))
	var extra_relics: Array = spec.get("extra_relics", []) as Array
	var bag_dict: Dictionary = gs.get("bag") as Dictionary
	for raw_item in (spec.get("items", []) as Array):
		var iid := str(raw_item).strip_edges().to_lower()
		if iid.is_empty():
			continue
		var item_is_key := is_key and not extra_relics.has(iid)
		var already_owned := int(bag_dict.get(iid, 0)) > 0
		if not already_owned:
			# Check if a party member already holds it
			for pm in (gs.get("party") as Array):
				if pm is Dictionary and str((pm as Dictionary).get("held_item", "")).strip_edges().to_lower() == iid:
					already_owned = true
					break
		if item_is_key and gs.has_method("get_flag"):
			var kmeta: Dictionary = (gs.get("KEY_ITEMS_CATALOG") as Dictionary).get(iid, {}) as Dictionary
			var flag_name := str(kmeta.get("flag", "has_%s" % iid))
			if bool(gs.call("get_flag", flag_name, false)):
				already_owned = true
			if not already_owned:
				bag_dict[iid] = 1
				if gs.has_method("set_flag"):
					gs.call("set_flag", flag_name, true, false)
				granted.append(iid)
		elif not already_owned:
			bag_dict[iid] = int(bag_dict.get(iid, 0)) + 1
			granted.append(iid)
	return granted


static func claim_all_antiquarian_relics(gs_override: Node = null) -> Dictionary:
	## Called by the Relic Antiquarian NPC in KindleMuseum.tscn:
	## Scans every Paleodex-registered caught Legendary/Mythical and awards any missing Relics/Key Items!
	_ensure_loaded()
	var gs := _get_game_state(gs_override)
	if gs == null:
		return { "ok": false, "granted": [] }
	var total_granted: Array[String] = []
	for sp_raw in _capture_rewards.keys():
		var sp := str(sp_raw)
		var is_reg := bool(gs.call("is_species_caught", sp)) if gs.has_method("is_species_caught") else false
		if not is_reg:
			# Also allow if currently in party or storage_box
			for arr_name in ["party", "storage_box"]:
				for pm in (gs.get(arr_name) as Array):
					if pm is Dictionary and str((pm as Dictionary).get("species_id", "")).strip_edges().to_lower() == sp:
						is_reg = true
						break
		if is_reg:
			var g := grant_rewards_for_captured_species(sp, gs)
			total_granted.append_array(g)
	return {
		"ok": true,
		"granted": total_granted,
		"count": total_granted.size(),
	}


static func has_registered_necrozma_trio(gs_override: Node = null) -> bool:
	## Returns true once the player has registered Necrozma, Solgaleo, and Lunala
	## (in the Paleodex OR currently owned in Party / AmberBox).
	var gs := _get_game_state(gs_override)
	if gs == null:
		return false
	for req_sp: String in ["necrozma", "solgaleo", "lunala"]:
		var has_it := bool(gs.call("is_species_caught", req_sp)) if gs.has_method("is_species_caught") else false
		if not has_it:
			for arr_name: String in ["party", "storage_box"]:
				var arr_v: Variant = gs.get(arr_name)
				if arr_v is Array:
					for pm in (arr_v as Array):
						if pm is Dictionary and str((pm as Dictionary).get("species_id", "")).strip_edges().to_lower() == req_sp:
							has_it = true
							break
				if has_it:
					break
		if not has_it:
			return false
	return true


static func award_necrozma_prism_kit(gs_override: Node = null) -> Array[String]:
	## Awards N-Solarizer, N-Lunarizer, and Ultranecrozium Z strictly AFTER defeating Ultra Necrozma
	## at Megalo Tower Summit (`GameState.flags["ultra_necrozma_defeated"] == true`).
	var gs := _get_game_state(gs_override)
	if gs == null or not gs.has_method("get_flag") or not bool(gs.call("get_flag", "ultra_necrozma_defeated", false)):
		return []
	return grant_rewards_for_captured_species("necrozma", gs)
