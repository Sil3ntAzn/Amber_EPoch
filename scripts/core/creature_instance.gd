class_name CreatureInstance
extends RefCounted

## Lightweight strongly-typed CreatureInstance wrapper synchronized 1:1 with GameState's
## creature dictionaries and SaveManager JSON persistence (preserving is_shiny cleanly).

enum PokerusState {
	NONE = 0,
	ACTIVE = 1,
	CURED = 2,
}

var uid: String = ""
var species_id: String = "kindlony"
var current_form_id: String = ""
var display_name: String = "Kindlony"
var nickname: String = ""
var level: int = 5
var hp: int = 20
var max_hp: int = 20
var is_shiny: bool = false
var is_alpha: bool = false
var anomaly_variant: String = ""
var purified_eclipse: bool = false
var has_hidden_ability: bool = false
var rare_egg_move: String = ""
var alpha_loot_item: String = ""
var pokerus_state: int = PokerusState.NONE
var pokerus_days_remaining: int = 0
var nature: String = "hardy"
var ability: String = ""
var held_item: String = ""
var moves: Array[String] = []
var ivs: Dictionary = {}
var evs: Dictionary = {}
var fused_partner_data: Dictionary = {}
var fused_partners_data: Array[Dictionary] = [] # Up to 2 stored donor creatures alongside host for 3-slot Triple Fusion
var is_triple_fused: bool = false
var triple_trio_id: String = ""
var triple_species_ids: Array[String] = []
var sprite_alt_index: int = 0


static func from_dict(d: Dictionary) -> CreatureInstance:
	var inst := CreatureInstance.new()
	inst.uid = str(d.get("uid", ""))
	inst.species_id = str(d.get("species_id", "kindlony")).strip_edges().to_lower()
	inst.current_form_id = str(d.get("current_form_id", "")).strip_edges().to_lower()
	if inst.current_form_id.is_empty() and DeoxysFormDB.is_deoxys_species_id(inst.species_id):
		inst.current_form_id = DeoxysFormDB.normalize_form_id(inst.species_id)
	inst.display_name = str(d.get("display_name", inst.species_id.capitalize()))
	inst.nickname = str(d.get("nickname", ""))
	inst.level = int(d.get("level", 5))
	inst.hp = int(d.get("hp", 20))
	inst.max_hp = int(d.get("max_hp", 20))
	inst.is_shiny = bool(d.get("is_shiny", d.get("shiny", false)))
	inst.is_alpha = bool(d.get("is_alpha", false))
	inst.anomaly_variant = AnomalyVariantDB.resolve_effective_variant(d)
	inst.purified_eclipse = bool(d.get("purified_eclipse", false))
	inst.has_hidden_ability = bool(d.get("has_hidden_ability", false))
	inst.rare_egg_move = str(d.get("rare_egg_move", ""))
	inst.alpha_loot_item = str(d.get("alpha_loot_item", ""))
	inst.pokerus_state = clampi(int(d.get("pokerus_state", PokerusState.NONE)), PokerusState.NONE, PokerusState.CURED)
	inst.pokerus_days_remaining = maxi(0, int(d.get("pokerus_days_remaining", 0)))
	inst.nature = str(d.get("nature", "hardy"))
	inst.ability = str(d.get("ability", ""))
	inst.held_item = str(d.get("held_item", ""))
	var raw_moves: Variant = d.get("moves", [])
	if raw_moves is Array:
		for m in (raw_moves as Array):
			inst.moves.append(str(m))
	if d.get("ivs") is Dictionary:
		inst.ivs = (d["ivs"] as Dictionary).duplicate(true)
	if d.get("evs") is Dictionary:
		inst.evs = (d["evs"] as Dictionary).duplicate(true)
	if d.get("fused_partner_data") is Dictionary:
		inst.fused_partner_data = (d["fused_partner_data"] as Dictionary).duplicate(true)
	inst.is_triple_fused = bool(d.get("is_triple_fused", false))
	inst.triple_trio_id = str(d.get("triple_trio_id", "")).strip_edges().to_lower()
	inst.sprite_alt_index = maxi(0, int(d.get("sprite_alt_index", d.get("fusion_sprite_index", 0))))
	var raw_tids: Variant = d.get("triple_species_ids", [])
	if raw_tids is Array:
		for raw_ts in (raw_tids as Array):
			var ts := str(raw_ts).strip_edges().to_lower()
			if not ts.is_empty():
				inst.triple_species_ids.append(ts)
	var raw_partners: Variant = d.get("fused_partners_data", [])
	if raw_partners is Array and not (raw_partners as Array).is_empty():
		for raw_p in (raw_partners as Array):
			if raw_p is Dictionary and not (raw_p as Dictionary).is_empty() and inst.fused_partners_data.size() < 2:
				inst.fused_partners_data.append((raw_p as Dictionary).duplicate(true))
	elif inst.is_triple_fused and d.get("original_parent_snapshots") is Array:
		var snaps: Array = d["original_parent_snapshots"] as Array
		for si in range(1, mini(3, snaps.size())):
			if snaps[si] is Dictionary and not (snaps[si] as Dictionary).is_empty():
				inst.fused_partners_data.append((snaps[si] as Dictionary).duplicate(true))
	return inst


func get_stored_donor_count() -> int:
	if not fused_partners_data.is_empty():
		return fused_partners_data.size()
	return 1 if not fused_partner_data.is_empty() else 0


func is_three_slot_triple_fusion() -> bool:
	return is_triple_fused and fused_partners_data.size() == 2


func has_pokerus_ev_boost() -> bool:
	return pokerus_state >= PokerusState.ACTIVE


func apply_form_swap(target_form_id: String) -> Dictionary:
	## Swaps Deoxys form in-place on this CreatureInstance while strictly preserving
	## HP percentage, EVs, IVs, moveset, nature, ability, and is_shiny!
	if not DeoxysFormDB.is_deoxys_species_id(species_id) and not DeoxysFormDB.FORM_ORDER.has(current_form_id):
		return { "ok": false, "reason": "not_deoxys" }
	var old_form := current_form_id if not current_form_id.is_empty() else DeoxysFormDB.DEFAULT_FORM_ID
	var new_form := DeoxysFormDB.normalize_form_id(target_form_id)
	var hp_ratio := clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	current_form_id = new_form
	var fd := DeoxysFormDB.get_form_data(new_form)
	if nickname.is_empty():
		display_name = str(fd.get("display_name", "Deoxys"))
	var gs: Node = null
	if Engine.get_main_loop() is SceneTree:
		gs = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("GameState")
	if is_instance_valid(gs) and gs.has_method("_recalculate_member_stats"):
		var tmp := to_dict({})
		tmp["base_stats"] = DeoxysFormDB.get_form_base_stats(new_form)
		gs.call("_recalculate_member_stats", tmp)
		max_hp = maxi(1, int(tmp.get("max_hp", max_hp)))
	if hp > 0:
		hp = clampi(int(roundf(hp_ratio * float(max_hp))), 1, max_hp)
	else:
		hp = 0
	return { "ok": true, "old_form_id": old_form, "new_form_id": new_form, "is_shiny": is_shiny }


func to_dict(base_dict: Dictionary = {}) -> Dictionary:
	var out: Dictionary = base_dict.duplicate(true)
	if not uid.is_empty():
		out["uid"] = uid
	out["species_id"] = species_id
	if not current_form_id.is_empty():
		out["current_form_id"] = current_form_id
	elif out.has("current_form_id"):
		out.erase("current_form_id")
	out["display_name"] = display_name
	if not nickname.is_empty():
		out["nickname"] = nickname
	out["level"] = level
	out["hp"] = hp
	out["max_hp"] = max_hp
	out["is_shiny"] = is_shiny
	out["is_alpha"] = is_alpha
	var eff_var := AnomalyVariantDB.sanitize_variant(anomaly_variant)
	if held_item.strip_edges().to_lower() == AnomalyVariantDB.SUPPRESSOR_PLATE_ITEM_ID:
		eff_var = AnomalyVariantDB.VARIANT_ARMORED
	if not eff_var.is_empty():
		out["anomaly_variant"] = eff_var
	elif out.has("anomaly_variant"):
		out.erase("anomaly_variant")
	if purified_eclipse:
		out["purified_eclipse"] = true
	out["has_hidden_ability"] = has_hidden_ability
	if not rare_egg_move.is_empty():
		out["rare_egg_move"] = rare_egg_move
	if not alpha_loot_item.is_empty():
		out["alpha_loot_item"] = alpha_loot_item
	out["pokerus_state"] = clampi(pokerus_state, PokerusState.NONE, PokerusState.CURED)
	out["pokerus_days_remaining"] = maxi(0, pokerus_days_remaining)
	out["nature"] = nature
	out["ability"] = ability
	out["held_item"] = held_item
	if not moves.is_empty():
		out["moves"] = moves.duplicate()
	if not ivs.is_empty():
		out["ivs"] = ivs.duplicate(true)
	if not evs.is_empty():
		out["evs"] = evs.duplicate(true)
	if not fused_partner_data.is_empty():
		out["fused_partner_data"] = fused_partner_data.duplicate(true)
	elif out.has("fused_partner_data"):
		out.erase("fused_partner_data")
	if not fused_partners_data.is_empty():
		var clean_partners: Array[Dictionary] = []
		for p_dict in fused_partners_data:
			if p_dict is Dictionary and not (p_dict as Dictionary).is_empty() and clean_partners.size() < 2:
				clean_partners.append((p_dict as Dictionary).duplicate(true))
		if not clean_partners.is_empty():
			out["fused_partners_data"] = clean_partners
	elif out.has("fused_partners_data"):
		out.erase("fused_partners_data")
	if is_triple_fused:
		out["is_fused"] = true
		out["is_triple_fused"] = true
		if not triple_trio_id.is_empty():
			out["triple_trio_id"] = triple_trio_id
		if not triple_species_ids.is_empty():
			out["triple_species_ids"] = triple_species_ids.duplicate()
	out["sprite_alt_index"] = maxi(0, sprite_alt_index)
	if bool(out.get("is_fused", false)) or is_triple_fused or out.has("fusion_sprite_index"):
		out["fusion_sprite_index"] = maxi(0, sprite_alt_index)
	return out
