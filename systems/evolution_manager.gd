class_name EvolutionManager
extends RefCounted

## Unified Evolution Pipeline for Amber Epoch (res://systems/evolution_manager.gd).
##
## Supports all 4 evolution paths:
##  1. Level-Up Evolution       (post-battle check, respects Everstone & Soft Level Caps)
##  2. Evolution Stone / Relic  (immediate from Bag; CANNOT be canceled!)
##  3. Friendship Evolution     (level-up / bonding when friendship >= 220)
##  4. Fusion Half-Evolution    (evolves Head or Body half seamlessly, regenerating sprite,
##                               stats & moveset while strictly preserving anomaly_variant!)
##
## Commits cleanly to GameState.party, recalculates stats, updates Paleodex, refreshes
## OverworldFollowerDinosaur, and returns any newly unlocked Evolution-Level Moves!

const STONE_EVOLUTIONS: Dictionary = {
	"ember_relic":   { "kindlony": "pyrodon", "eevee": "flareon", "vulpix": "ninetales", "growlithe": "arcanine" },
	"fire_stone":    { "kindlony": "pyrodon", "eevee": "flareon", "vulpix": "ninetales", "growlithe": "arcanine" },
	"tidal_relic":   { "finnyx": "tidalyx", "eevee": "vaporeon", "staryu": "starmie", "shellder": "cloyster" },
	"water_stone":   { "finnyx": "tidalyx", "eevee": "vaporeon", "staryu": "starmie", "shellder": "cloyster" },
	"canopy_relic":  { "cycylo": "verdalo", "eevee": "leafeon", "gloom": "vileplume", "exeggcute": "exeggutor" },
	"leaf_stone":    { "cycylo": "verdalo", "eevee": "leafeon", "gloom": "vileplume", "exeggcute": "exeggutor" },
	"thunder_stone": { "pikachu": "raichu", "eevee": "jolteon", "magneton": "magnezone" },
	"moon_stone":    { "clefairy": "clefable", "jigglypuff": "wigglytuff", "nidorino": "nidoking" },
	"sun_stone":     { "gloom": "bellossom", "sunkern": "sunflora" },
	"dusk_stone":    { "murkrow": "honchkrow", "misdreavus": "mismagius", "lampent": "chandelure" },
}

const EVOLUTION_SIGNATURE_MOVES: Dictionary = {
	"pyrodon":   "fire_fang",
	"tidalyx":   "water_pulse",
	"verdalo":   "razor_leaf",
	"lucario":   "aura_sphere",
	"espeon":    "psychic",
	"umbreon":   "dark_pulse",
	"blissey":   "recover",
	"crobat":    "poison_jab",
	"flareon":   "flare_blitz",
	"vaporeon":  "scald",
	"jolteon":   "thunderbolt",
}


static func _check_single_species_evolution(
	species_id: String,
	level: int,
	friendship: int,
	stone_id: String = "",
	held_item: String = "",
	member_ref: Dictionary = {},
	context: Dictionary = {}
) -> Dictionary:
	var sp := species_id.strip_edges().to_lower()
	var clean_stone := stone_id.strip_edges().to_lower()
	var clean_held := held_item.strip_edges().to_lower()

	# 0. #494 Ambree — Full 18-Evolution Engine (Plates, Stones/Fossils/Cores, LevelWithItem, Time/Zone, Friendship+Fairy, Worldhearth)
	if sp == AmbreeEvolutionDB.BASE_SPECIES_ID:
		var probe: Dictionary = member_ref.duplicate() if not member_ref.is_empty() else {}
		probe["species_id"] = sp
		probe["level"] = level
		probe["friendship"] = friendship
		probe["held_item"] = clean_held
		var ctx := context.duplicate()
		ctx["level"] = level
		var a_evo := AmbreeEvolutionDB.get_evolution_for_member(probe, clean_stone, ctx)
		if not a_evo.is_empty():
			var trig := str(a_evo.get("trigger", "item"))
			var is_direct := not clean_stone.is_empty()
			return {
				"can_evolve": true,
				"trigger": trig,
				"can_cancel": not is_direct,
				"stone_id": clean_stone if is_direct else "",
				"from_species": sp,
				"to_species": str(a_evo["into"]),
				"condition": str(a_evo.get("condition", "")),
			}
		return { "can_evolve": false }

	if not clean_stone.is_empty():
		var table: Dictionary = STONE_EVOLUTIONS.get(clean_stone, {}) as Dictionary
		if table.has(sp):
			return {
				"can_evolve": true,
				"trigger": "stone",
				"can_cancel": false,
				"stone_id": clean_stone,
				"from_species": sp,
				"to_species": str(table[sp]),
			}
		return { "can_evolve": false }

	# 1. Level-Up Evolution via GameState evolution table
	if GameState != null:
		var evo_entry: Dictionary = GameState.get_species_evolution_entry(sp)
		if not evo_entry.is_empty():
			var req_lv: int = int(evo_entry.get("level", evo_entry.get("min_level", 999)))
			var target_sp: String = str(evo_entry.get("into", evo_entry.get("evolves_to", evo_entry.get("target_species_id", "")))).strip_edges().to_lower()
			if not target_sp.is_empty() and level >= req_lv:
				return {
					"can_evolve": true,
					"trigger": "level_up",
					"can_cancel": true,
					"from_species": sp,
					"to_species": target_sp,
				}

	# 2. Friendship Evolution (>= 220)
	if CampBondingUI.FRIENDSHIP_EVOLUTIONS.has(sp):
		var f_rule: Dictionary = CampBondingUI.FRIENDSHIP_EVOLUTIONS[sp] as Dictionary
		var need_fr: int = int(f_rule.get("threshold", CampBondingUI.FRIENDSHIP_EVO_THRESHOLD))
		if friendship >= need_fr:
			var is_night: bool = (TimeOfDayManager != null and TimeOfDayManager.current_phase == "night")
			var target_f := str(f_rule.get("night", f_rule.get("day", ""))) if is_night else str(f_rule.get("day", ""))
			if not target_f.is_empty():
				return {
					"can_evolve": true,
					"trigger": "friendship",
					"can_cancel": true,
					"from_species": sp,
					"to_species": target_f,
				}
	return { "can_evolve": false }


static func evaluate_party_evolution(party_index: int, stone_id: String = "", context: Dictionary = {}) -> Dictionary:
	if GameState == null or party_index < 0 or party_index >= GameState.party.size():
		return { "can_evolve": false, "reason": "invalid_index" }
	var mon: Dictionary = GameState.party[party_index]
	if bool(mon.get("is_egg", false)):
		return { "can_evolve": false, "reason": "is_egg" }

	var clean_stone := stone_id.strip_edges().to_lower()
	# Everstone & Amber Anchor block level-up & friendship evolutions (not explicit stone use)
	if clean_stone.is_empty() and GameState.has_everstone(party_index):
		return { "can_evolve": false, "reason": "everstone" }

	var lv: int = int(mon.get("level", 1))
	var fr: int = int(mon.get("friendship", 70))
	var held := str(mon.get("held_item", "")).strip_edges().to_lower()

	# Fusion Half-Evolution support (Head or Body!)
	if bool(mon.get("is_fused", false)) and not bool(mon.get("is_triple_fused", false)):
		var old_h := str(mon.get("head_species_id", mon.get("head_id", ""))).strip_edges().to_lower()
		var old_b := str(mon.get("body_species_id", mon.get("body_id", ""))).strip_edges().to_lower()
		var h_chk := _check_single_species_evolution(old_h, lv, fr, clean_stone, held, mon, context)
		var b_chk := _check_single_species_evolution(old_b, lv, fr, clean_stone, held, mon, context)
		var new_h: String = str(h_chk["to_species"]) if bool(h_chk.get("can_evolve", false)) else old_h
		var new_b: String = str(b_chk["to_species"]) if bool(b_chk.get("can_evolve", false)) else old_b
		if new_h != old_h or new_b != old_b:
			var trig := str(h_chk.get("trigger", b_chk.get("trigger", "level_up"))) if bool(h_chk.get("can_evolve", false)) else str(b_chk.get("trigger", "level_up"))
			return {
				"can_evolve": true,
				"party_index": party_index,
				"is_fused": true,
				"trigger": trig,
				"can_cancel": trig != "stone" and trig != "plate" and trig != "item" and trig != "special",
				"stone_id": clean_stone,
				"old_head": old_h,
				"old_body": old_b,
				"new_head": new_h,
				"new_body": new_b,
				"from_species": "%s_%s" % [old_h, old_b],
				"to_species": "%s_%s" % [new_h, new_b],
				"old_name": str(mon.get("display_name", old_h.capitalize())),
				"new_name": str(GameState.compute_fusion_stats(new_h, new_b, lv).get("display_name", "%s/%s" % [new_h.capitalize(), new_b.capitalize()])),
				"anomaly_variant": str(mon.get("anomaly_variant", "")),
				"is_shiny": bool(mon.get("is_shiny", false)),
			}
		return { "can_evolve": false, "reason": "conditions_not_met" }

	var sp_id := str(mon.get("species_id", "")).strip_edges().to_lower()
	var chk := _check_single_species_evolution(sp_id, lv, fr, clean_stone, held, mon, context)
	if not bool(chk.get("can_evolve", false)):
		return { "can_evolve": false, "reason": "conditions_not_met" }

	var to_sp := str(chk["to_species"])
	var to_meta := GameState.get_species_data(to_sp)
	return {
		"can_evolve": true,
		"party_index": party_index,
		"is_fused": false,
		"trigger": str(chk["trigger"]),
		"can_cancel": bool(chk["can_cancel"]),
		"stone_id": clean_stone,
		"from_species": sp_id,
		"to_species": to_sp,
		"old_name": str(mon.get("display_name", sp_id.capitalize())),
		"new_name": str(to_meta.get("display_name", to_sp.capitalize())),
		"anomaly_variant": str(mon.get("anomaly_variant", "")),
		"is_shiny": bool(mon.get("is_shiny", false)),
	}


static func commit_evolution(plan: Dictionary, follower_node: Node = null, auto_save: bool = false) -> Dictionary:
	if GameState == null or not bool(plan.get("can_evolve", false)):
		return { "ok": false, "reason": "invalid_plan" }
	var idx: int = int(plan.get("party_index", -1))
	if idx < 0 or idx >= GameState.party.size():
		return { "ok": false, "reason": "invalid_party_index" }

	var mon: Dictionary = GameState.party[idx]
	var pre_stats := {
		"max_hp": int(mon.get("max_hp", 0)),
		"atk": int(mon.get("atk", 0)),
		"def": int(mon.get("def", 0)),
		"sp_atk": int(mon.get("sp_atk", 0)),
		"sp_def": int(mon.get("sp_def", 0)),
		"spd": int(mon.get("spd", 0)),
	}
	var kept_anom := str(mon.get("anomaly_variant", ""))
	var kept_shiny := bool(mon.get("is_shiny", false))
	var kept_evs: Dictionary = (mon.get("evs", {}) as Dictionary).duplicate(true)
	var kept_fr: int = int(mon.get("friendship", 70))

	# Consume stone if triggered via Evolution Stone / Relic (Arceus Plates & Key Resonance Cores are non-consuming!)
	var stone_id := str(plan.get("stone_id", "")).strip_edges().to_lower()
	if not stone_id.is_empty() and not AmbreeEvolutionDB.is_non_consuming_item(stone_id) and int(GameState.bag.get(stone_id, 0)) > 0:
		GameState.bag[stone_id] = maxi(0, int(GameState.bag[stone_id]) - 1)
		if int(GameState.bag[stone_id]) <= 0:
			GameState.bag.erase(stone_id)

	var new_moves_learned: Array[String] = []
	var auto_equipped_moves: Array[String] = []
	var final_sp := ""

	if bool(plan.get("is_fused", false)):
		var new_h := str(plan["new_head"])
		var old_sp_fused := str(mon.get("species_id", "")).strip_edges().to_lower()
		var new_b := str(plan["new_body"])
		var lv := int(mon.get("level", 1))
		if mon.get("original_head_snapshot") is Dictionary:
			var h_snap := (mon["original_head_snapshot"] as Dictionary).duplicate(true)
			var h_meta := GameState.get_species_data(new_h)
			h_snap["species_id"] = new_h
			h_snap["display_name"] = str(h_meta.get("display_name", new_h.capitalize()))
			if h_meta.has("base_stats"):
				h_snap["base_stats"] = (h_meta["base_stats"] as Dictionary).duplicate(true)
			if h_meta.has("types"):
				h_snap["types"] = (h_meta["types"] as Array).duplicate()
			mon["original_head_snapshot"] = h_snap
		if mon.get("original_body_snapshot") is Dictionary:
			var b_snap := (mon["original_body_snapshot"] as Dictionary).duplicate(true)
			var b_meta := GameState.get_species_data(new_b)
			b_snap["species_id"] = new_b
			b_snap["display_name"] = str(b_meta.get("display_name", new_b.capitalize()))
			if b_meta.has("base_stats"):
				b_snap["base_stats"] = (b_meta["base_stats"] as Dictionary).duplicate(true)
			if b_meta.has("types"):
				b_snap["types"] = (b_meta["types"] as Array).duplicate()
			mon["original_body_snapshot"] = b_snap
		var calc := GameState.compute_fusion_stats(new_h, new_b, lv, mon.get("original_head_snapshot", {}) as Dictionary, mon.get("original_body_snapshot", {}) as Dictionary)
		mon["head_species_id"] = new_h
		mon["body_species_id"] = new_b
		mon["head_id"] = new_h
		mon["body_id"] = new_b
		mon["head_dex_id"] = int(calc.get("head_dex_id", 0))
		mon["body_dex_id"] = int(calc.get("body_dex_id", 0))
		mon["is_self_fusion"] = (new_h == new_b)
		mon["species_id"] = str(calc.get("species_id", "%s_%s" % [new_h, new_b]))
		if not bool(mon.get("is_nicknamed", false)):
			mon["display_name"] = str(calc.get("display_name", plan["new_name"]))
		mon["types"] = (calc.get("types", mon.get("types", ["Normal"])) as Array).duplicate()
		mon["base_stats"] = (calc.get("base_stats", mon.get("base_stats", {})) as Dictionary).duplicate(true)
		mon["fusion_sprite_index"] = 0
		mon["sprite_alt_index"] = 0
		if GameState.has_method("_refresh_fused_member_sprite_keys"):
			GameState._refresh_fused_member_sprite_keys(mon, new_h, new_b)
		mon["anomaly_variant"] = kept_anom
		mon["is_shiny"] = kept_shiny
		mon["evs"] = kept_evs
		mon["friendship"] = kept_fr
		final_sp = str(mon["species_id"])
		GameState._recalculate_member_stats(mon)
		mon["hp"] = int(mon.get("max_hp", mon.get("hp", 50)))
		GameState.mark_fusion_registered(new_h, new_b, kept_shiny, false)
		for half_sp in [new_h, new_b]:
			var sig_m := str(EVOLUTION_SIGNATURE_MOVES.get(half_sp, ""))
			if sig_m.is_empty() and AmbreeEvolutionDB.is_ambree_evolution(half_sp):
				sig_m = AmbreeEvolutionDB.get_signature_move(half_sp)
			if not sig_m.is_empty():
				_grant_evo_move(mon, sig_m, new_moves_learned, auto_equipped_moves)
		GameState.party_evolved.emit(idx, old_sp_fused, final_sp)
	else:
		var old_sp := str(plan["from_species"])
		var to_sp := str(plan["to_species"])
		final_sp = to_sp
		var to_meta := GameState.get_species_data(to_sp)
		mon["species_id"] = to_sp
		if not bool(mon.get("is_nicknamed", false)):
			mon["display_name"] = str(to_meta.get("display_name", to_sp.capitalize()))
		if to_meta.get("types") is Array and not (to_meta["types"] as Array).is_empty():
			mon["types"] = (to_meta["types"] as Array).duplicate()
		if to_meta.get("base_stats") is Dictionary and not (to_meta["base_stats"] as Dictionary).is_empty():
			mon["base_stats"] = (to_meta["base_stats"] as Dictionary).duplicate(true)
		var resolved_ab := GameState.resolve_evolved_ability(mon, old_sp, to_sp)
		if not resolved_ab.is_empty():
			mon["ability"] = resolved_ab
			mon["ability_id"] = resolved_ab
		mon["anomaly_variant"] = kept_anom
		mon["is_shiny"] = kept_shiny
		mon["evs"] = kept_evs
		mon["friendship"] = kept_fr
		GameState._recalculate_member_stats(mon)
		mon["hp"] = int(mon.get("max_hp", mon.get("hp", 50)))
		GameState.mark_species_seen(to_sp, kept_shiny, false)
		GameState.mark_species_caught(to_sp, kept_shiny, false)
		var sig_m := str(EVOLUTION_SIGNATURE_MOVES.get(to_sp, ""))
		if sig_m.is_empty() and AmbreeEvolutionDB.is_ambree_evolution(to_sp):
			sig_m = AmbreeEvolutionDB.get_signature_move(to_sp)
		if not sig_m.is_empty():
			_grant_evo_move(mon, sig_m, new_moves_learned, auto_equipped_moves)
		GameState.party_evolved.emit(idx, old_sp, to_sp)

	var stat_gains := {
		"max_hp": maxi(0, int(mon.get("max_hp", 0)) - int(pre_stats["max_hp"])),
		"atk": maxi(0, int(mon.get("atk", 0)) - int(pre_stats["atk"])),
		"def": maxi(0, int(mon.get("def", 0)) - int(pre_stats["def"])),
		"sp_atk": maxi(0, int(mon.get("sp_atk", 0)) - int(pre_stats["sp_atk"])),
		"sp_def": maxi(0, int(mon.get("sp_def", 0)) - int(pre_stats["sp_def"])),
		"spd": maxi(0, int(mon.get("spd", 0)) - int(pre_stats["spd"])),
	}

	var learned_move_banners: Array[String] = GameState.flush_deferred_evolution_move_banners(idx, true)
	var final_disp := str(mon.get("display_name", final_sp.capitalize()))
	for mid in new_moves_learned:
		var mv_obj := MoveDatabase.get_move(mid)
		var mv_disp := mv_obj.display_name if (mv_obj != null and not mv_obj.display_name.is_empty()) else mid.replace("_", " ").capitalize()
		var was_eq := auto_equipped_moves.has(mid)
		var b_line := ("%s learned %s!" % [final_disp, mv_disp]) if was_eq else ("%s learned %s! Swap it in anytime from the Summary screen." % [final_disp, mv_disp])
		if not learned_move_banners.has(b_line):
			learned_move_banners.append(b_line)
	GameState.party_changed.emit()
	if is_instance_valid(follower_node) and follower_node.has_method("sync_with_lead_party_member"):
		follower_node.call("sync_with_lead_party_member")
	if auto_save:
		GameState.save_game()

	return {
		"ok": true,
		"party_index": idx,
		"final_species": final_sp,
		"display_name": final_disp,
		"stat_gains": stat_gains,
		"new_moves": new_moves_learned,
		"learned_move_banners": learned_move_banners,
		"anomaly_variant": str(mon.get("anomaly_variant", "")),
	}


static func _grant_evo_move(mon: Dictionary, move_id: String, out_list: Array[String], auto_eq_out: Array[String] = []) -> void:
	if move_id.is_empty() or not MoveDatabase.has_move(move_id):
		return
	if int(mon.get("level", 1)) < GameState.move_training_level(move_id):
		return
	var mvs: Array = (mon.get("moves", []) as Array).duplicate()
	var learned: Array = (mon.get("learned_moves", mvs) as Array).duplicate()
	if not learned.has(move_id):
		learned.append(move_id)
		mon["learned_moves"] = learned
	if not mvs.has(move_id):
		if mvs.size() < 4:
			mvs.append(move_id)
			mon["moves"] = mvs
			auto_eq_out.append(move_id)
		out_list.append(move_id)


static func launch_evolution_cutscene(
	host_node: Node,
	plan: Dictionary,
	follower_node: Node = null,
	fast_mode: bool = false
) -> EvolutionCutscene:
	var ps := load("res://ui/EvolutionCutscene.tscn") as PackedScene
	var cut: EvolutionCutscene = (ps.instantiate() as EvolutionCutscene) if ps != null else EvolutionCutscene.new()
	cut.configure(plan, follower_node, fast_mode)
	if is_instance_valid(host_node):
		host_node.add_child(cut)
	return cut
