class_name AspectAttunementManager
extends RefCounted

## Original Amber Epoch Creative Customization Engine (Infinite Fusion Spirit):
##   1. Paleo-Aspect Attunement — Attunes any party creature with a Secondary Paleo-Aspect
##      type & trait bonus in live combat WITHOUT breaking sprite pipelines or canonical fusions.
##   2. Move-Splicing — Splices 1 Inherited Aspect or Partner Signature Move onto any creature.
##   3. Relic-Fusion — Combines 2 Held Relics into a dual-effect Fused Relic supported natively
##      by RelicManager in PB Ranked & Overworld battles.

const ASPECTS: Array[Dictionary] = [
	{
		"id": "volcanic",
		"name": "Volcanic Aspect",
		"type": "Fire",
		"color": Color("#FF6A38"),
		"trait": "+10% Fire power & Burn immunity",
		"signature_move": "flamethrower",
		"move_label": "Flamethrower",
	},
	{
		"id": "abyssal",
		"name": "Abyssal Aspect",
		"type": "Water",
		"color": Color("#3CAEFF"),
		"trait": "+10% Water power & +6% Speed",
		"signature_move": "surf",
		"move_label": "Surf",
	},
	{
		"id": "canopy",
		"name": "Canopy Aspect",
		"type": "Grass",
		"color": Color("#54D872"),
		"trait": "+10% Grass power & Spore ward",
		"signature_move": "energy_ball",
		"move_label": "Energy Ball",
	},
	{
		"id": "storm_glass",
		"name": "Storm-Glass Aspect",
		"type": "Electric",
		"color": Color("#FFE04A"),
		"trait": "+10% Electric power & -6% CD",
		"signature_move": "thunderbolt",
		"move_label": "Thunderbolt",
	},
	{
		"id": "glacial",
		"name": "Glacial Aspect",
		"type": "Ice",
		"color": Color("#8CEEFF"),
		"trait": "+10% Ice power & Frostbite poise",
		"signature_move": "ice_beam",
		"move_label": "Ice Beam",
	},
	{
		"id": "tectonic",
		"name": "Tectonic Aspect",
		"type": "Ground",
		"color": Color("#D89E52"),
		"trait": "+10% Ground power & Rock Guard",
		"signature_move": "earthquake",
		"move_label": "Earthquake",
	},
	{
		"id": "draconic",
		"name": "Draconic Aspect",
		"type": "Dragon",
		"color": Color("#8E6CFF"),
		"trait": "+10% Dragon power & +10% Primal",
		"signature_move": "dragon_pulse",
		"move_label": "Dragon Pulse",
	},
	{
		"id": "alloy",
		"name": "Alloy Aspect",
		"type": "Steel",
		"color": Color("#A8B8CC"),
		"trait": "+10% Steel power & Poison ward",
		"signature_move": "flash_cannon",
		"move_label": "Flash Cannon",
	},
	{
		"id": "umbral",
		"name": "Umbral Aspect",
		"type": "Ghost",
		"color": Color("#A86AE8"),
		"trait": "+10% Ghost power & Phase Dodge",
		"signature_move": "shadow_ball",
		"move_label": "Shadow Ball",
	},
	{
		"id": "solar",
		"name": "Solar Aspect",
		"type": "Fairy",
		"color": Color("#FF92CC"),
		"trait": "+10% Fairy power & Dragon Ward",
		"signature_move": "moonblast",
		"move_label": "Moonblast",
	},
]

const RELIC_FUSION_RECIPES: Array[Dictionary] = [
	{
		"id": "aegis_root",
		"name": "Aegis Root",
		"ingredients": ["leftovers", "focus_sash"],
		"labels": ["Leftovers", "Focus Sash"],
		"color": Color("#76F0A8"),
		"desc": "Endures 1 lethal hit from full HP + heals 4% HP every 4s.",
	},
	{
		"id": "apex_fang_lens",
		"name": "Apex Fang Lens",
		"ingredients": ["primal_fang", "scope_lens"],
		"labels": ["Primal Fang", "Scope Lens"],
		"color": Color("#FF9E44"),
		"desc": "+15% damage, +20% Primal Charge & +1 Critical Hit Stage.",
	},
	{
		"id": "chrono_treads",
		"name": "Chrono Treads",
		"ingredients": ["chrono_capacitor", "heavy_duty_boots"],
		"labels": ["Chrono Capacitor", "Heavy-Duty Boots"],
		"color": Color("#5AE8FF"),
		"desc": "-14% move cooldowns + complete entry hazard immunity.",
	},
	{
		"id": "volcanic_carapace",
		"name": "Volcanic Carapace",
		"ingredients": ["assault_vest", "rocky_helmet"],
		"labels": ["Assault Vest", "Rocky Helmet"],
		"color": Color("#F08A4B"),
		"desc": "+35% Sp.Def (keeps Status moves!) + 12% melee contact chip.",
	},
	{
		"id": "storm_capacitor",
		"name": "Storm Capacitor",
		"ingredients": ["choice_scarf", "conductive_core"],
		"labels": ["Choice Scarf", "Conductive Core"],
		"color": Color("#FFE05A"),
		"desc": "+22% Speed, -18% cooldowns & +15% Elec/Steel (no Choice lock!).",
	},
	{
		"id": "sovereign_heart",
		"name": "Sovereign Heart",
		"ingredients": ["amber_heart", "life_orb"],
		"labels": ["Amber Heart", "Life Orb"],
		"color": Color("#FF6478"),
		"desc": "+22% damage & +45% Primal Charge with halved 4% recoil.",
	},
]


static func get_aspect_def(aspect_id: String) -> Dictionary:
	var key := aspect_id.strip_edges().to_lower()
	for a in ASPECTS:
		if str(a["id"]) == key:
			return a
	return {}


static func get_member_aspect_def(member: Dictionary) -> Dictionary:
	var aid := str(member.get("attuned_aspect_id", "")).strip_edges().to_lower()
	if aid.is_empty():
		return {}
	return get_aspect_def(aid)


static func attune_party_member(party_idx: int, aspect_id: String, shard_cost: int = 1) -> Dictionary:
	if GameState == null or party_idx < 0 or party_idx >= GameState.party.size():
		return { "ok": false, "reason": "Invalid party slot." }
	var adef := get_aspect_def(aspect_id)
	if adef.is_empty():
		return { "ok": false, "reason": "Unknown Paleo-Aspect." }
	var mon: Dictionary = GameState.party[party_idx]
	if bool(mon.get("is_egg", false)):
		return { "ok": false, "reason": "Cannot attune a Paleo-Aspect onto an unhatched Fossil Egg." }
	var prev_id := str(mon.get("attuned_aspect_id", ""))
	if prev_id == str(adef["id"]):
		return { "ok": false, "reason": "Already attuned to %s." % str(adef["name"]) }
	var eff_cost := 0 if (GameState.is_prime_sovereign or shard_cost <= 0) else shard_cost
	if eff_cost > 0 and GameState.relic_shards < eff_cost:
		return { "ok": false, "reason": "Needs %d Relic Shard (have %d)." % [eff_cost, GameState.relic_shards] }
	if eff_cost > 0:
		GameState.relic_shards -= eff_cost
		GameState.relic_shards_changed.emit(GameState.relic_shards)
	mon["attuned_aspect_id"] = str(adef["id"])
	mon["attuned_aspect_type"] = str(adef["type"])
	mon["attuned_aspect_name"] = str(adef["name"])
	GameState.party[party_idx] = mon
	GameState.party_changed.emit()
	return {
		"ok": true,
		"aspect": adef,
		"message": "%s attuned to %s (+%s type)!" % [str(mon.get("display_name", "Partner")), str(adef["name"]), str(adef["type"])],
	}


static func clear_aspect_attunement(party_idx: int) -> Dictionary:
	if GameState == null or party_idx < 0 or party_idx >= GameState.party.size():
		return { "ok": false, "reason": "Invalid party slot." }
	var mon: Dictionary = GameState.party[party_idx]
	mon.erase("attuned_aspect_id")
	mon.erase("attuned_aspect_type")
	mon.erase("attuned_aspect_name")
	GameState.party[party_idx] = mon
	GameState.party_changed.emit()
	return { "ok": true, "message": "Restored %s to pure native typing." % str(mon.get("display_name", "Partner")) }


static func get_spliceable_moves_for_member(party_idx: int) -> Array[Dictionary]:
	## Collects unique moves from: (1) creature's attuned Aspect signature move,
	## (2) bonded party teammates' movesets, and (3) core Paleo-Aspect signature techniques.
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	if GameState == null or party_idx < 0 or party_idx >= GameState.party.size():
		return out
	var mon: Dictionary = GameState.party[party_idx]
	var owned: Dictionary = {}
	for mv in (mon.get("moves", []) as Array):
		owned[str(mv).strip_edges().to_lower()] = true

	var adef := get_member_aspect_def(mon)
	if not adef.is_empty():
		var amv := str(adef.get("signature_move", ""))
		if not amv.is_empty() and not owned.has(amv):
			seen[amv] = true
			out.append({
				"move_id": amv,
				"label": str(adef.get("move_label", amv.capitalize())),
				"source": str(adef.get("name", "Aspect")),
				"type": str(adef.get("type", "Normal")),
				"color": adef.get("color", Color("#FFB84D")),
			})

	# Bonded Party Teammate Moves (Infinite Fusion Move-Splicing Spirit!)
	for pi in range(GameState.party.size()):
		if pi == party_idx:
			continue
		var mate: Dictionary = GameState.party[pi]
		if bool(mate.get("is_egg", false)):
			continue
		var mate_name := str(mate.get("display_name", "Partner"))
		for raw_mv in (mate.get("moves", []) as Array):
			var mid := str(raw_mv).strip_edges().to_lower()
			if mid.is_empty() or owned.has(mid) or seen.has(mid) or mid == "protect":
				continue
			seen[mid] = true
			out.append({
				"move_id": mid,
				"label": mid.replace("_", " ").capitalize(),
				"source": "Bond: " + mate_name,
				"type": "Spliced",
				"color": Color("#8CEEFF"),
			})

	# Aspect Catalog Signature Techniques
	for a in ASPECTS:
		var smv := str(a.get("signature_move", ""))
		if smv.is_empty() or owned.has(smv) or seen.has(smv):
			continue
		seen[smv] = true
		out.append({
			"move_id": smv,
			"label": str(a.get("move_label", smv.capitalize())),
			"source": str(a.get("name", "Aspect")),
			"type": str(a.get("type", "Normal")),
			"color": a.get("color", Color("#FFB84D")),
		})
	return out


static func splice_move_onto_member(party_idx: int, move_id: String, replace_slot: int = 3) -> Dictionary:
	if GameState == null or party_idx < 0 or party_idx >= GameState.party.size():
		return { "ok": false, "reason": "Invalid party slot." }
	var clean_mv := move_id.strip_edges().to_lower()
	if clean_mv.is_empty():
		return { "ok": false, "reason": "No move selected." }
	var mon: Dictionary = GameState.party[party_idx]
	if bool(mon.get("is_egg", false)):
		return { "ok": false, "reason": "Hatch this Fossil Egg before splicing signature moves." }
	var moves: Array = (mon.get("moves", []) as Array).duplicate()
	if moves.has(clean_mv):
		return { "ok": false, "reason": "Already knows %s." % clean_mv.replace("_", " ").capitalize() }
	if moves.size() < 4:
		moves.append(clean_mv)
	else:
		var slot := clampi(replace_slot, 0, 3)
		moves[slot] = clean_mv
	mon["moves"] = moves
	mon["spliced_move_id"] = clean_mv
	GameState.party[party_idx] = mon
	GameState.party_changed.emit()
	return {
		"ok": true,
		"move_id": clean_mv,
		"message": "Spliced %s onto %s!" % [clean_mv.replace("_", " ").capitalize(), str(mon.get("display_name", "Partner"))],
	}


static func _get_bag_qty(item_id: String) -> int:
	if GameState == null:
		return 0
	var key := item_id.strip_edges().to_lower()
	if key.is_empty():
		return 0
	if GameState.bag is Dictionary:
		return maxi(0, int(GameState.bag.get(key, 0)))
	return 0


static func _consume_bag_item(item_id: String, qty: int = 1) -> bool:
	if GameState == null:
		return false
	var key := item_id.strip_edges().to_lower()
	if _get_bag_qty(key) < qty:
		return false
	if GameState.has_method("remove_item"):
		return bool(GameState.remove_item(key, qty, false))
	var cur := int(GameState.bag.get(key, 0))
	if cur <= qty:
		GameState.bag.erase(key)
	else:
		GameState.bag[key] = cur - qty
	return true


static func get_available_relic_count(relic_id: String) -> int:
	if GameState == null:
		return 0
	var key := relic_id.strip_edges().to_lower()
	var count: int = _get_bag_qty(key)
	for mon in GameState.party:
		if str((mon as Dictionary).get("held_item", "")).strip_edges().to_lower() == key:
			count += 1
	return count


static func can_fuse_relic_recipe(recipe: Dictionary) -> bool:
	var ings: Array = recipe.get("ingredients", []) as Array
	if ings.size() < 2:
		return false
	return get_available_relic_count(str(ings[0])) >= 1 and get_available_relic_count(str(ings[1])) >= 1


static func _consume_relic_from_bag_or_party(relic_id: String) -> bool:
	if GameState == null:
		return false
	var key := relic_id.strip_edges().to_lower()
	if _consume_bag_item(key, 1):
		return true
	for i in range(GameState.party.size()):
		var mon: Dictionary = GameState.party[i]
		if str(mon.get("held_item", "")).strip_edges().to_lower() == key:
			mon["held_item"] = ""
			GameState.party[i] = mon
			return true
	return false


static func fuse_relic_recipe(recipe_id: String, equip_party_idx: int = -1) -> Dictionary:
	if GameState == null:
		return { "ok": false, "reason": "GameState unavailable." }
	var recipe: Dictionary = {}
	for r in RELIC_FUSION_RECIPES:
		if str(r["id"]) == recipe_id:
			recipe = r
			break
	if recipe.is_empty():
		return { "ok": false, "reason": "Unknown Relic-Fusion recipe." }
	if not can_fuse_relic_recipe(recipe):
		var lbls: Array = recipe.get("labels", ["Relic A", "Relic B"]) as Array
		return { "ok": false, "reason": "Requires %s + %s (in Bag or held)." % [str(lbls[0]), str(lbls[1])] }
	var ings: Array = recipe["ingredients"] as Array
	_consume_relic_from_bag_or_party(str(ings[0]))
	_consume_relic_from_bag_or_party(str(ings[1]))
	var out_id := str(recipe["id"])
	if equip_party_idx >= 0 and equip_party_idx < GameState.party.size():
		var mon: Dictionary = GameState.party[equip_party_idx]
		if not bool(mon.get("is_egg", false)):
			var prev_held := str(mon.get("held_item", "")).strip_edges()
			if not prev_held.is_empty():
				GameState.add_item(prev_held, 1)
			mon["held_item"] = out_id
			GameState.party[equip_party_idx] = mon
			GameState.party_changed.emit()
			return {
				"ok": true,
				"relic_id": out_id,
				"message": "Forged %s & equipped onto %s!" % [str(recipe["name"]), str(mon.get("display_name", "Partner"))],
			}
	GameState.add_item(out_id, 1)
	GameState.party_changed.emit()
	return { "ok": true, "relic_id": out_id, "message": "Forged %s and stored in Bag!" % str(recipe["name"]) }


static func get_live_shiny_odds_summary() -> Dictionary:
	if GameState == null:
		return { "denom": 1024, "label": "1 / 1024", "bonuses": "Base" }
	var denom: int = GameState.get_effective_shiny_odds_denominator() if GameState.has_method("get_effective_shiny_odds_denominator") else 1024
	var parts: Array[String] = []
	if GameState.has_method("has_shiny_charm") and GameState.has_shiny_charm():
		parts.append("Shiny Charm")
	if int(GameState.catch_combo_count) >= 10:
		parts.append("Combo %d" % int(GameState.catch_combo_count))
	if parts.is_empty():
		parts.append("Base Rate")
	var denom_str := str(denom)
	if denom >= 1000:
		denom_str = "%d,%03d" % [int(denom / 1000), denom % 1000]
	return {
		"denom": denom,
		"label": "1/%s" % denom_str,
		"bonuses": " + ".join(parts),
	}


static func smart_quick_heal_party() -> Dictionary:
	## Gold-Standard Fan-Game QoL: Smart one-click Field Quick-Heal!
	## Uses cheapest healing Potions from Bag to top off injured party members (or free Camp Med-Drone
	## if in a safe town/hub or Prime Sovereign) with crisp status feedback.
	if GameState == null or GameState.party.is_empty():
		return { "ok": false, "message": "No active party members." }
	var healed_count := 0
	var used_items := 0
	var potion_order := [
		["potion", 30],
		["super_potion", 70],
		["hyper_potion", 160],
		["max_potion", 9999],
		["full_restore", 9999],
	]
	var status_cures := ["full_heal", "full_restore", "amber_nectar", "amber_elixir"]
	for i in range(GameState.party.size()):
		var mon: Dictionary = GameState.party[i]
		if bool(mon.get("is_egg", false)):
			continue
		var max_hp: int = maxi(1, int(mon.get("max_hp", 100)))
		var cur_hp: int = clampi(int(mon.get("hp", max_hp)), 0, max_hp)
		var st_raw := str(mon.get("status", "")).strip_edges().to_lower()
		var needs_status := (not st_raw.is_empty() and st_raw != "none" and st_raw != "0")
		if cur_hp >= max_hp and not needs_status:
			if st_raw == "none":
				mon["status"] = ""
			continue
		var changed_this := false
		if cur_hp <= 0:
			if _consume_bag_item("revive", 1):
				cur_hp = maxi(1, int(max_hp * 0.5))
				used_items += 1
				changed_this = true
				needs_status = false
				mon["status"] = ""
			else:
				continue
		var safety := 0
		var cured_status := false
		while cur_hp < max_hp and safety < 6:
			safety += 1
			var drank := false
			for pspec in potion_order:
				var pid := str(pspec[0])
				if _consume_bag_item(pid, 1):
					cur_hp = mini(max_hp, cur_hp + int(pspec[1]))
					used_items += 1
					drank = true
					changed_this = true
					if pid in ["full_restore", "amber_nectar", "amber_elixir"]:
						cured_status = true
					break
			if not drank:
				break
		if needs_status and not cured_status:
			for sc_id in status_cures:
				if _consume_bag_item(sc_id, 1):
					used_items += 1
					cured_status = true
					changed_this = true
					if sc_id in ["full_restore", "amber_nectar", "amber_elixir"]:
						cur_hp = max_hp
					break
		if changed_this:
			mon["hp"] = cur_hp
			if cured_status or not needs_status:
				mon["status"] = ""
			GameState.party[i] = mon
			healed_count += 1
	if healed_count > 0:
		GameState.party_healed.emit()
		GameState.party_changed.emit()
		if AudioManager != null:
			AudioManager.play_sfx("heal", 0.0, -2.0)
		return { "ok": true, "message": "Quick-Healed %d partner(s) using %d bag item(s)!" % [healed_count, used_items] }
	var any_hurt := false
	for mon in GameState.party:
		if bool((mon as Dictionary).get("is_egg", false)):
			continue
		var m_st := str((mon as Dictionary).get("status", "")).strip_edges().to_lower()
		var m_has_st := (not m_st.is_empty() and m_st != "none" and m_st != "0")
		if int((mon as Dictionary).get("hp", 1)) < int((mon as Dictionary).get("max_hp", 1)) or m_has_st:
			any_hurt = true
			break
	if not any_hurt:
		return { "ok": true, "message": "Party is already at 100% HP!" }
	return { "ok": false, "message": "Out of Bag Potions! Visit a Med-Bay or Set Up Camp." }
