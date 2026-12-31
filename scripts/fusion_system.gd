class_name FusionSystem
extends Node

const ITEM_DNA_REVERSER: String = "dna_reverser"
const ITEM_RESONANCE_SPLICER: String = "resonance_splicer"
const DNA_REVERSER_PRICE: int = 300

## Infinite Fusion 2-inspired Head + Body DNA Splicing Engine for Amber Epoch.
## Head contributes 2/3 HP, SpA, SpD + Primary Type + Head Palette/Crest.
## Body contributes 2/3 Atk, Def, Spd + Secondary Type + Silhouette/Tail.

static func splice_monsters(head_mon: Dictionary, body_mon: Dictionary, is_prime_splicer: bool = false) -> Dictionary:
	var h_stats: Dictionary = head_mon["base_stats"]
	var b_stats: Dictionary = body_mon["base_stats"]

	var fused_base := {
		"hp":  int((2 * h_stats["hp"]  + b_stats["hp"])  / 3),
		"spa": int((2 * h_stats["spa"] + b_stats["spa"]) / 3),
		"spd": int((2 * h_stats["spd"] + b_stats["spd"]) / 3),
		"atk": int((2 * b_stats["atk"] + h_stats["atk"]) / 3),
		"def": int((2 * b_stats["def"] + h_stats["def"]) / 3),
		"spe": int((2 * b_stats["spe"] + h_stats["spe"]) / 3),
	}

	var h_types: Array = head_mon["types"]
	var b_types: Array = body_mon["types"]
	var t1: String = h_types[0]
	var t2: String = b_types[1] if b_types.size() > 1 else b_types[0]
	if t2 == t1:
		t2 = b_types[0]
	var fused_types: Array = [t1] if t1 == t2 else [t1, t2]

	var level: int = maxi(head_mon["level"], body_mon["level"]) if is_prime_splicer else int((head_mon["level"] + body_mon["level"]) / 2)
	var fused_name: String = str(head_mon.get("prefix", head_mon["name"].left(4))) + str(body_mon.get("suffix", body_mon["name"].right(4)))

	var combined_moves: Array = []
	for mv in head_mon.get("moves", []):
		if not combined_moves.has(mv):
			combined_moves.append(mv)
	for mv in body_mon.get("moves", []):
		if not combined_moves.has(mv):
			combined_moves.append(mv)

	var is_head_shiny: bool = bool(head_mon.get("shiny", head_mon.get("is_shiny", false)))
	var is_body_shiny: bool = bool(body_mon.get("shiny", body_mon.get("is_shiny", false)))
	var is_double_shiny: bool = is_head_shiny and is_body_shiny
	if is_double_shiny:
		fused_base["atk"] += 1 # Double-Shiny DNA Fusion Bonus (SHINIES_HIDDEN_GRASS_EXPORT)

	var fused_anom_var := AnomalyVariantDB.resolve_fusion_variant(head_mon, body_mon)
	if not fused_anom_var.is_empty():
		for sm in AnomalyVariantDB.get_signature_moves(fused_anom_var):
			if not combined_moves.has(sm):
				combined_moves.insert(0, sm)
	var active_ab := str(head_mon.get("ability", ""))
	var anom_ab_ov := AnomalyVariantDB.get_ability_override(fused_anom_var)
	if not anom_ab_ov.is_empty():
		active_ab = anom_ab_ov

	return {
		"is_fused": true,
		"party_slots_used": 1,
		"health_bar_count": 1,
		"head_id": head_mon["id"],
		"body_id": body_mon["id"],
		"name": fused_name,
		"types": fused_types,
		"level": max(1, level),
		"base_stats": fused_base,
		"shiny": is_head_shiny or is_body_shiny,
		"is_shiny": is_head_shiny or is_body_shiny,
		"double_shiny": is_double_shiny,
		"anomaly_variant": fused_anom_var,
		"abilities": [head_mon.get("ability", ""), body_mon.get("ability", "")],
		"active_ability": active_ab,
		"ability": active_ab,
		"moves": combined_moves.slice(0, 4),
		"learned_moves": combined_moves.duplicate(),
		"parents": [head_mon.duplicate(true), body_mon.duplicate(true)],
	}

## Helix Reverser (DNA Reverser): swaps Head and Body without defusing,
## strictly preserving current moveset, EVs, IVs, chosen Ability, held item & Anomaly Variant!
static func reverse_fusion(fused_mon: Dictionary) -> Dictionary:
	if not fused_mon.get("is_fused", false) or not fused_mon.has("parents"):
		return fused_mon
	var parents: Array = fused_mon["parents"]
	var reversed := splice_monsters(parents[1], parents[0], false)
	reversed["level"] = fused_mon.get("level", reversed.get("level", 1))
	# Strictly preserve player-customized moveset, EVs, IVs, Ability, Friendship, Held Item & Variant
	if fused_mon.get("moves") is Array and not (fused_mon["moves"] as Array).is_empty():
		reversed["moves"] = (fused_mon["moves"] as Array).duplicate(true)
	if fused_mon.get("learned_moves") is Array and not (fused_mon["learned_moves"] as Array).is_empty():
		reversed["learned_moves"] = (fused_mon["learned_moves"] as Array).duplicate(true)
	if fused_mon.get("evs") is Dictionary:
		reversed["evs"] = (fused_mon["evs"] as Dictionary).duplicate(true)
	if fused_mon.get("ivs") is Dictionary:
		reversed["ivs"] = (fused_mon["ivs"] as Dictionary).duplicate(true)
	var kept_ab := str(fused_mon.get("ability", fused_mon.get("active_ability", "")))
	if not kept_ab.is_empty():
		reversed["ability"] = kept_ab
		reversed["active_ability"] = kept_ab
	if fused_mon.has("held_item"):
		reversed["held_item"] = str(fused_mon.get("held_item", ""))
	if fused_mon.has("friendship"):
		reversed["friendship"] = int(fused_mon.get("friendship", 70))
	if fused_mon.has("anomaly_variant"):
		reversed["anomaly_variant"] = str(fused_mon.get("anomaly_variant", ""))
	if fused_mon.has("is_shiny"):
		reversed["is_shiny"] = bool(fused_mon.get("is_shiny", false))
		reversed["shiny"] = bool(fused_mon.get("is_shiny", false))
	return reversed


static func build_side_by_side_preview(mon_a: Dictionary, mon_b: Dictionary) -> Dictionary:
	## Computes both A-Head/B-Body (forward) and B-Head/A-Body (reversed) outcomes side-by-side
	## using GameState.compute_fusion_stats, including selectable abilities, dual types, weighted
	## base stats, BST, sprites, and Anomaly Variant badge inheritance!
	var sp_a := str(mon_a.get("species_id", mon_a.get("id", "kindlony"))).strip_edges().to_lower()
	var sp_b := str(mon_b.get("species_id", mon_b.get("id", "finnyx"))).strip_edges().to_lower()
	var lv := clampi(int(round((float(int(mon_a.get("level", 10))) + float(int(mon_b.get("level", 10)))) * 0.5)), 1, 100)
	var calc_fwd := GameState.compute_fusion_stats(sp_a, sp_b, lv, mon_a, mon_b)
	var calc_rev := GameState.compute_fusion_stats(sp_b, sp_a, lv, mon_b, mon_a)
	var anom_var := AnomalyVariantDB.resolve_fusion_variant(mon_a, mon_b)
	var anom_ab := AnomalyVariantDB.get_ability_override(anom_var)
	var ab_a := str(mon_a.get("ability", calc_fwd.get("ability", ""))).strip_edges().to_lower()
	var ab_b := str(mon_b.get("ability", calc_rev.get("ability", ""))).strip_edges().to_lower()

	var fwd_abilities: Array[String] = []
	for ab in [ab_a, ab_b, anom_ab]:
		if not ab.is_empty() and not fwd_abilities.has(ab):
			fwd_abilities.append(ab)
	if fwd_abilities.is_empty():
		fwd_abilities.append("pressure")

	var rev_abilities: Array[String] = []
	for ab in [ab_b, ab_a, anom_ab]:
		if not ab.is_empty() and not rev_abilities.has(ab):
			rev_abilities.append(ab)
	if rev_abilities.is_empty():
		rev_abilities.append("pressure")

	var fwd_bs: Dictionary = calc_fwd.get("base_stats", {}) as Dictionary
	var rev_bs: Dictionary = calc_rev.get("base_stats", {}) as Dictionary
	var fwd_bst: int = int(fwd_bs.get("hp", 0)) + int(fwd_bs.get("atk", 0)) + int(fwd_bs.get("def", 0)) + int(fwd_bs.get("sp_atk", 0)) + int(fwd_bs.get("sp_def", 0)) + int(fwd_bs.get("spd", 0))
	var rev_bst: int = int(rev_bs.get("hp", 0)) + int(rev_bs.get("atk", 0)) + int(rev_bs.get("def", 0)) + int(rev_bs.get("sp_atk", 0)) + int(rev_bs.get("sp_def", 0)) + int(rev_bs.get("spd", 0))

	return {
		"forward": {
			"orientation": "forward",
			"head_species_id": sp_a,
			"body_species_id": sp_b,
			"display_name": str(calc_fwd.get("display_name", "%s/%s" % [sp_a.capitalize(), sp_b.capitalize()])),
			"types": (calc_fwd.get("types", ["Normal"]) as Array).duplicate(),
			"base_stats": fwd_bs.duplicate(true),
			"bst": fwd_bst,
			"selectable_abilities": fwd_abilities,
			"anomaly_variant": anom_var,
			"is_shiny": bool(mon_a.get("is_shiny", false)) or bool(mon_b.get("is_shiny", false)),
			"level": lv,
		},
		"reversed": {
			"orientation": "reversed",
			"head_species_id": sp_b,
			"body_species_id": sp_a,
			"display_name": str(calc_rev.get("display_name", "%s/%s" % [sp_b.capitalize(), sp_a.capitalize()])),
			"types": (calc_rev.get("types", ["Normal"]) as Array).duplicate(),
			"base_stats": rev_bs.duplicate(true),
			"bst": rev_bst,
			"selectable_abilities": rev_abilities,
			"anomaly_variant": anom_var,
			"is_shiny": bool(mon_a.get("is_shiny", false)) or bool(mon_b.get("is_shiny", false)),
			"level": lv,
		},
	}


static func buy_dna_reverser(qty: int = 1, auto_save: bool = false) -> Dictionary:
	var count := maxi(1, qty)
	var cost := DNA_REVERSER_PRICE * count
	if GameState.wallet < cost:
		return { "ok": false, "reason": "insufficient_gold", "cost": cost, "have": GameState.wallet }
	GameState.wallet = maxi(0, GameState.wallet - cost)
	GameState.wallet_changed.emit(GameState.wallet)
	GameState.bag[ITEM_DNA_REVERSER] = int(GameState.bag.get(ITEM_DNA_REVERSER, 0)) + count
	if auto_save:
		GameState.save_game()
	return {
		"ok": true,
		"item_id": ITEM_DNA_REVERSER,
		"qty": count,
		"cost": cost,
		"bag_total": int(GameState.bag.get(ITEM_DNA_REVERSER, 0)),
	}


static func use_dna_reverser_on_party(party_index: int, free_at_lab: bool = false, auto_save: bool = false) -> Dictionary:
	if party_index < 0 or party_index >= GameState.party.size():
		return { "ok": false, "reason": "invalid_index" }
	var before: Dictionary = GameState.party[party_index]
	var kept_moves: Array = (before.get("moves", []) as Array).duplicate(true)
	var kept_evs: Dictionary = (before.get("evs", {}) as Dictionary).duplicate(true)
	var kept_ability: String = str(before.get("ability", ""))
	var kept_variant: String = FusionSpriteBuilder.normalize_variant(str(before.get("fusion_sprite_variant", FusionSpriteBuilder.VARIANT_BADASS)))
	var res := GameState.reverse_party_fusion(party_index, free_at_lab, false)
	if not bool(res.get("ok", false)):
		return res
	var after: Dictionary = GameState.party[party_index]
	if not kept_moves.is_empty():
		after["moves"] = kept_moves
	if not kept_evs.is_empty():
		after["evs"] = kept_evs
		GameState._recalculate_member_stats(after)
	if not kept_ability.is_empty():
		after["ability"] = kept_ability
	# Preserve locked-in Badass / Reference variant seamlessly across A/B <-> B/A DNA Reversal!
	var rev_h := str(after.get("head_species_id", ""))
	var rev_b := str(after.get("body_species_id", ""))
	after["fusion_sprite_variant"] = kept_variant
	after["fusion_sprite_index"] = 0
	after["sprite_alt_index"] = 0
	GameState._refresh_fused_member_sprite_keys(after, rev_h, rev_b)
	if auto_save:
		GameState.save_game()
	var rev_vis := FusionSpriteBuilder.build_fusion_visual(rev_h, rev_b, bool(after.get("is_shiny", false)), "", kept_variant, 0)
	res["preserved_moves"] = (after.get("moves", []) as Array).duplicate()
	res["preserved_evs"] = (after.get("evs", {}) as Dictionary).duplicate(true)
	res["preserved_ability"] = str(after.get("ability", ""))
	res["preserved_variant"] = kept_variant
	res["resolved_sprite_path"] = str(rev_vis.get("source_path", ""))
	return res

## Resin Extractor: safely splits a fused creature back into both parents.
static func defuse_monster(fused_mon: Dictionary) -> Array:
	if not fused_mon.get("is_fused", false) or not fused_mon.has("parents"):
		return [fused_mon]
	return fused_mon["parents"]


# ==============================================================================
# Standard 1-Slot Trio Fusion Rules (Infinite Fusion 3-Way Extension)
# ==============================================================================
# Whenever a Trio Fusion is NOT in a STORY_TRIO_BOSS_1V3 encounter (e.g. owned
# by the player, used in 1v1/2v2, or fought in non-boss rematches), it is
# treated as 1 standard creature: 1 party slot, 1 arena fighter, 1 unified HP
# bar, 1 Guard/Dodge/Cooldown set, balanced 3-way weighted dominance stats
# (capped to TRIO_BST_CAP), strict Dual-Typing (never triple-typed, preventing
# broken 8x weaknesses), and combined 3-species movepool (4 active) + 1 ability.

const TRIO_BST_CAP: int = 660
const TRIO_MAX_TYPES: int = 2
const TRIO_MAX_ACTIVE_MOVES: int = 4


static func _read_stat(stats: Dictionary, primary_key: String, alt_key: String, fallback: int = 70) -> int:
	if stats.has(primary_key):
		return int(stats[primary_key])
	if not alt_key.is_empty() and stats.has(alt_key):
		return int(stats[alt_key])
	return fallback


static func compute_trio_base_stats(
	stats_a: Dictionary,
	stats_b: Dictionary,
	stats_c: Dictionary,
	bst_cap: int = TRIO_BST_CAP
) -> Dictionary:
	## Infinite Fusion 3-way weighted dominance:
	##  - Core / Body (B) dominates Physical Bulk (HP / ATK / DEF): 50% B + 25% A + 25% C
	##  - Primary Heads (A & C) dominate Special & Speed (SP_ATK / SP_DEF / SPD): 40% A + 40% C + 20% B
	##  - Proportionally capped to `bst_cap` so Legendary Trios remain balanced.
	var hp_a := float(_read_stat(stats_a, "hp", ""))
	var hp_b := float(_read_stat(stats_b, "hp", ""))
	var hp_c := float(_read_stat(stats_c, "hp", ""))

	var atk_a := float(_read_stat(stats_a, "atk", ""))
	var atk_b := float(_read_stat(stats_b, "atk", ""))
	var atk_c := float(_read_stat(stats_c, "atk", ""))

	var def_a := float(_read_stat(stats_a, "def", ""))
	var def_b := float(_read_stat(stats_b, "def", ""))
	var def_c := float(_read_stat(stats_c, "def", ""))

	var spa_a := float(_read_stat(stats_a, "sp_atk", "spa"))
	var spa_b := float(_read_stat(stats_b, "sp_atk", "spa"))
	var spa_c := float(_read_stat(stats_c, "sp_atk", "spa"))

	var spd_a := float(_read_stat(stats_a, "sp_def", "spd"))
	var spd_b := float(_read_stat(stats_b, "sp_def", "spd"))
	var spd_c := float(_read_stat(stats_c, "sp_def", "spd"))

	var spe_a := float(_read_stat(stats_a, "spd", "spe"))
	var spe_b := float(_read_stat(stats_b, "spd", "spe"))
	var spe_c := float(_read_stat(stats_c, "spd", "spe"))

	var raw := {
		"hp": 0.25 * hp_a + 0.50 * hp_b + 0.25 * hp_c,
		"atk": 0.25 * atk_a + 0.50 * atk_b + 0.25 * atk_c,
		"def": 0.25 * def_a + 0.50 * def_b + 0.25 * def_c,
		"sp_atk": 0.40 * spa_a + 0.20 * spa_b + 0.40 * spa_c,
		"sp_def": 0.40 * spd_a + 0.20 * spd_b + 0.40 * spd_c,
		"spd": 0.40 * spe_a + 0.20 * spe_b + 0.40 * spe_c,
	}

	var total_bst: float = 0.0
	for k in raw.keys():
		total_bst += float(raw[k])

	var scale: float = 1.0
	if bst_cap > 0 and total_bst > float(bst_cap):
		scale = float(bst_cap) / total_bst

	var out: Dictionary = {}
	for k in ["hp", "atk", "def", "sp_atk", "sp_def", "spd"]:
		out[k] = maxi(1, int(round(float(raw[k]) * scale)))

	# Ensure rounding never nudges BST above the hard cap
	if bst_cap > 0:
		var sum_i: int = int(out["hp"]) + int(out["atk"]) + int(out["def"]) + int(out["sp_atk"]) + int(out["sp_def"]) + int(out["spd"])
		while sum_i > bst_cap:
			var max_k := "hp"
			var max_v := int(out["hp"])
			for k in ["atk", "def", "sp_atk", "sp_def", "spd"]:
				if int(out[k]) > max_v:
					max_v = int(out[k])
					max_k = k
			out[max_k] = maxi(1, max_v - 1)
			sum_i -= 1
	return out


static func resolve_trio_dual_types(
	types_a: Array,
	types_b: Array,
	types_c: Array,
	registry_types: Array = []
) -> Array[String]:
	## Strictly resolves at most 2 types (dual-type max, NEVER triple-typed!)
	## so Trio Fusions never suffer broken 8x stacked weaknesses in standard 1-slot battles.
	var out: Array[String] = []
	var candidates: Array[String] = []

	# Primary type from Head A, secondary from Core B, then Head C, then any registry/secondary fallbacks
	if not types_a.is_empty():
		candidates.append(str(types_a[0]).strip_edges())
	if not types_b.is_empty():
		candidates.append(str(types_b[0]).strip_edges())
	if not types_c.is_empty():
		candidates.append(str(types_c[0]).strip_edges())
	if types_b.size() > 1:
		candidates.append(str(types_b[1]).strip_edges())
	if types_c.size() > 1:
		candidates.append(str(types_c[1]).strip_edges())
	if types_a.size() > 1:
		candidates.append(str(types_a[1]).strip_edges())
	for rt in registry_types:
		candidates.append(str(rt).strip_edges())

	for c in candidates:
		if c.is_empty():
			continue
		var dup := false
		for existing in out:
			if existing.to_lower() == c.to_lower():
				dup = true
				break
		if not dup:
			out.append(c)
			if out.size() >= TRIO_MAX_TYPES:
				break
	if out.is_empty():
		out.append("Normal")
	return out


static func splice_trio_monsters(
	mon_a: Dictionary,
	mon_b: Dictionary,
	mon_c: Dictionary,
	chosen_moves: Array = [],
	chosen_ability: String = "",
	display_name_override: String = ""
) -> Dictionary:
	## Standard 1-Slot Trio Fusion builder (Infinite Fusion 3-Way Rules):
	## Returns 1 unified creature dictionary (1 party slot, 1 HP bar, dual-type,
	## balanced 3-way weighted stats, combined 3-parent movepool capped at 4 & 1 ability).
	var default_bs := { "hp": 70, "atk": 70, "def": 70, "sp_atk": 70, "sp_def": 70, "spd": 70 }
	var bs_a: Dictionary = mon_a.get("base_stats", default_bs) as Dictionary
	var bs_b: Dictionary = mon_b.get("base_stats", default_bs) as Dictionary
	var bs_c: Dictionary = mon_c.get("base_stats", default_bs) as Dictionary
	var fused_base := compute_trio_base_stats(bs_a, bs_b, bs_c, TRIO_BST_CAP)

	var fused_types := resolve_trio_dual_types(
		mon_a.get("types", ["Normal"]) as Array,
		mon_b.get("types", ["Normal"]) as Array,
		mon_c.get("types", ["Normal"]) as Array
	)

	var lv: int = maxi(1, int(round((float(int(mon_a.get("level", 1))) + float(int(mon_b.get("level", 1))) + float(int(mon_c.get("level", 1)))) / 3.0)))
	var combined_moves: Array[String] = []
	for m in [mon_a, mon_b, mon_c]:
		for raw_mv in (m.get("moves", []) as Array):
			var mv_id := str(raw_mv).strip_edges().to_lower()
			if MoveDatabase.has_move(mv_id) and GameState.move_training_level(mv_id) <= lv and not combined_moves.has(mv_id):
				combined_moves.append(mv_id)

	var ability_pool: Array[String] = []
	for m in [mon_a, mon_b, mon_c]:
		var ab := str(m.get("ability", "")).strip_edges().to_lower()
		if not ab.is_empty() and not ability_pool.has(ab):
			ability_pool.append(ab)
		for raw_a in (m.get("abilities", []) as Array):
			var aid := str(raw_a).strip_edges().to_lower()
			if not aid.is_empty() and not ability_pool.has(aid):
				ability_pool.append(aid)
	if ability_pool.is_empty():
		ability_pool.append("pressure")

	var id_a := str(mon_a.get("species_id", mon_a.get("id", "kindlony"))).strip_edges().to_lower()
	var id_b := str(mon_b.get("species_id", mon_b.get("id", "finnyx"))).strip_edges().to_lower()
	var id_c := str(mon_c.get("species_id", mon_c.get("id", "cycylo"))).strip_edges().to_lower()
	var trio := TriCoreRegistry.find_trio([id_a, id_b, id_c])
	preload("res://systems/trio_skills.gd").add_choices(str(trio.get("trio_id", "")), lv, combined_moves, ability_pool)
	var active_moves: Array[String] = []
	for raw_c in chosen_moves:
		var mv_id := str(raw_c).strip_edges().to_lower()
		if combined_moves.has(mv_id) and not active_moves.has(mv_id):
			active_moves.append(mv_id)
			if active_moves.size() >= TRIO_MAX_ACTIVE_MOVES:
				break
	for mv_id in combined_moves:
		if active_moves.size() >= TRIO_MAX_ACTIVE_MOVES:
			break
		if not active_moves.has(mv_id):
			active_moves.append(mv_id)
	if active_moves.is_empty():
		active_moves.append("tackle")

	var active_ab := chosen_ability.strip_edges().to_lower()
	if active_ab.is_empty() or not ability_pool.has(active_ab):
		active_ab = ability_pool[0]

	var name_out := display_name_override if not display_name_override.is_empty() else ("%s%s%s" % [id_a.left(3).capitalize(), id_b.left(3).to_lower(), id_c.right(3).to_lower()])
	var any_shiny: bool = bool(mon_a.get("is_shiny", mon_a.get("shiny", false))) or bool(mon_b.get("is_shiny", mon_b.get("shiny", false))) or bool(mon_c.get("is_shiny", mon_c.get("shiny", false)))
	var trio_anom := AnomalyVariantDB.resolve_fusion_variant(mon_a, mon_b)
	if trio_anom.is_empty():
		trio_anom = AnomalyVariantDB.resolve_effective_variant(mon_c)
	if not trio_anom.is_empty():
		for sm in AnomalyVariantDB.get_signature_moves(trio_anom):
			if MoveDatabase.has_move(sm) and GameState.move_training_level(sm) <= lv and not combined_moves.has(sm):
				combined_moves.append(sm)

	return {
		"is_fused": true,
		"is_triple_fused": true,
		"party_slots_used": 1,
		"health_bar_count": 1,
		"species_id": "tricore_%s_%s_%s" % [id_a, id_b, id_c],
		"triple_species_ids": [id_a, id_b, id_c],
		"head_species_id": id_a,
		"body_species_id": id_b,
		"display_name": name_out,
		"name": name_out,
		"types": fused_types,
		"level": lv,
		"base_stats": fused_base,
		"moves": active_moves,
		"move_pool": combined_moves,
		"ability": active_ab,
		"active_ability": active_ab,
		"abilities": ability_pool,
		"ability_pool": ability_pool,
		"is_shiny": any_shiny,
		"shiny": any_shiny,
		"anomaly_variant": trio_anom,
		"parents": [mon_a.duplicate(true), mon_b.duplicate(true), mon_c.duplicate(true)],
	}
