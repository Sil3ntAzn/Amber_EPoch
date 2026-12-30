class_name NurseryManager
extends RefCounted

## Paleo-Tech Fossil Nursery & Egg Incubator System (res://systems/nursery_manager.gd).
## Supports up to 2 compatible parents (same species/line, same Egg Group, or universal
## Ditto / Amber-Clone pairing; rejects fused creatures until unfused), 3-IV / 5-IV
## Destiny Knot / Conduit Knot inheritance, Everstone / Amber Anchor Nature lock,
## Egg Move inheritance, Shiny Charm + Masuda-style cross-origin Shiny boost,
## 256-step Egg spawning, and 2x Fire-type / Flame Body incubation acceleration.

const MAX_PARENTS: int = 2
const EGG_SPAWN_STEPS: int = 256
const DEFAULT_HATCH_STEPS: int = 256

const IV_KEYS: Array[String] = ["hp", "atk", "def", "sp_atk", "sp_def", "spd"]
const KNOT_RELICS: Array[String] = ["destiny_knot", "conduit_knot"]
const NATURE_RELICS: Array[String] = ["everstone", "amber_anchor"]
const UNIVERSAL_BREEDERS: Array[String] = ["ditto", "amber_clone"]
const FLAME_BODY_ABILITIES: Array[String] = ["flame_body", "magma_armor", "steam_engine", "thermal_core"]

const UNBREEDABLE_SPECIES: Array[String] = [
	"ignition_fossil",
	"conduit_fossil",
	"extinction_fossil",
	"ignisaur",
	"voltyr",
	"kpg_apex",
	"mewtwo",
	"mew",
	"articuno",
	"zapdos",
	"moltres",
	"raikou",
	"entei",
	"suicune",
	"lugia",
	"ho_oh",
	"celebi",
	"regirock",
	"regice",
	"registeel",
	"latias",
	"latios",
	"kyogre",
	"groudon",
	"rayquaza",
	"jirachi",
	"deoxys",
	"dialga",
	"palkia",
	"giratina",
	"darkrai",
	"arceus",
	"reshiram",
	"zekrom",
	"kyurem",
]

const EXPLICIT_EGG_GROUPS: Dictionary = {
	# Universal breeders
	"ditto": ["ditto"],
	"amber_clone": ["ditto"],

	# Mesozoic Starters & Lines
	"kindlony": ["monster", "dragon"],
	"pyrodon": ["monster", "dragon"],
	"ignirex": ["monster", "dragon"],
	"finnyx": ["water_1", "monster"],
	"tidalyx": ["water_1", "monster"],
	"abyssalon": ["water_1", "monster"],
	"cycylo": ["grass", "monster"],
	"verdalo": ["grass", "monster"],
	"canopex": ["grass", "monster"],

	# Iconic Ported Lines
	"bulbasaur": ["monster", "grass"],
	"ivysaur": ["monster", "grass"],
	"venusaur": ["monster", "grass"],
	"charmander": ["monster", "dragon"],
	"charmeleon": ["monster", "dragon"],
	"charizard": ["monster", "dragon"],
	"squirtle": ["monster", "water_1"],
	"wartortle": ["monster", "water_1"],
	"blastoise": ["monster", "water_1"],
	"pikachu": ["field", "fairy"],
	"raichu": ["field", "fairy"],
	"eevee": ["field"],
	"aerodactyl": ["flying", "monster"],
	"snorlax": ["monster"],
	"dratini": ["water_1", "dragon"],
	"dragonair": ["water_1", "dragon"],
	"dragonite": ["water_1", "dragon"],
	"larvitar": ["monster"],
	"pupitar": ["monster"],
	"tyranitar": ["monster"],
	"gible": ["monster", "dragon"],
	"gabite": ["monster", "dragon"],
	"garchomp": ["monster", "dragon"],
	"larvesta": ["bug"],
	"volcarona": ["bug"],
	"rotom": ["amorphous"],
}


static func is_universal_breeder(species_id: String) -> bool:
	return UNIVERSAL_BREEDERS.has(species_id.strip_edges().to_lower())


static func get_species_egg_groups(species_id: String) -> Array[String]:
	var key := species_id.strip_edges().to_lower()
	if key.is_empty():
		return ["undiscovered"]
	if UNBREEDABLE_SPECIES.has(key) or (GameState != null and GameState.is_legendary_species(key)):
		return ["undiscovered"]
	if EXPLICIT_EGG_GROUPS.has(key):
		var out: Array[String] = []
		for g in (EXPLICIT_EGG_GROUPS[key] as Array):
			out.append(str(g))
		return out

	# Derive intuitive Egg Groups from elemental types so all Mesozoic & Ported species work seamlessly
	var sp: Dictionary = GameState.get_species_data(key) if GameState != null else {}
	var raw_types: Variant = sp.get("types", ["Normal"])
	var groups: Array[String] = []
	if raw_types is Array:
		for raw_t in (raw_types as Array):
			match str(raw_t).strip_edges().to_lower():
				"fire", "dragon":
					_append_unique(groups, "monster")
					_append_unique(groups, "dragon")
				"water", "ice":
					_append_unique(groups, "water_1")
					_append_unique(groups, "monster")
				"grass":
					_append_unique(groups, "grass")
					_append_unique(groups, "monster")
				"flying":
					_append_unique(groups, "flying")
					_append_unique(groups, "field")
				"rock", "steel", "ground":
					_append_unique(groups, "mineral")
					_append_unique(groups, "monster")
				"bug":
					_append_unique(groups, "bug")
				"electric", "normal", "dark", "fighting":
					_append_unique(groups, "field")
					_append_unique(groups, "monster")
				"psychic", "ghost", "poison":
					_append_unique(groups, "amorphous")
				"fairy":
					_append_unique(groups, "fairy")
					_append_unique(groups, "field")
	if groups.is_empty():
		groups.append("field")
	return groups


static func get_base_hatch_species(species_id: String) -> String:
	var cur := species_id.strip_edges().to_lower()
	if GameState == null or cur.is_empty():
		return cur
	if GameState.has_method("get_base_evolution_species"):
		var resolved := GameState.get_base_evolution_species(cur)
		if not resolved.is_empty():
			return resolved
	# Fallback: walk backward manually (up to 4 hops to prevent cycles)
	for _hop in range(4):
		var prev := _find_pre_evolution(cur)
		if prev.is_empty() or prev == cur:
			break
		cur = prev
	return cur


static func _find_pre_evolution(target_sp: String) -> String:
	if GameState == null:
		return ""
	# Check GameState.SPECIES_EVOLUTIONS if present, plus SPECIES_BASE_DATA evolves_to
	var base_db: Dictionary = GameState.SPECIES_BASE_DATA
	for raw_k in base_db.keys():
		var entry: Variant = base_db[raw_k]
		if entry is Dictionary:
			var evo_to := str((entry as Dictionary).get("evolves_to", "")).strip_edges().to_lower()
			if evo_to == target_sp:
				return str(raw_k).strip_edges().to_lower()
	for raw_k in GameState.ported_species_db.keys():
		var entry: Variant = GameState.ported_species_db[raw_k]
		if entry is Dictionary:
			var evo_to := str((entry as Dictionary).get("evolves_to", "")).strip_edges().to_lower()
			if evo_to == target_sp:
				return str(raw_k).strip_edges().to_lower()
	return ""


static func _is_species_ported(species_id: String) -> bool:
	if GameState == null:
		return false
	var key := species_id.strip_edges().to_lower()
	return GameState.ported_species_db.has(key) and not GameState.SPECIES_BASE_DATA.has(key)


static func check_compatibility(parent_a: Dictionary, parent_b: Dictionary) -> Dictionary:
	if parent_a.is_empty() or parent_b.is_empty():
		return {
			"compatible": false,
			"reason": "need_two_parents",
			"message": "Deposit 2 compatible creatures to begin Fossil Incubation.",
		}

	if bool(parent_a.get("is_egg", false)) or bool(parent_b.get("is_egg", false)):
		return {
			"compatible": false,
			"reason": "eggs_cannot_breed",
			"message": "Eggs cannot be paired inside the Fossil Nursery!",
		}

	if bool(parent_a.get("is_fused", false)) or bool(parent_a.get("is_triple_fused", false)) \
		or bool(parent_b.get("is_fused", false)) or bool(parent_b.get("is_triple_fused", false)):
		return {
			"compatible": false,
			"reason": "fused_must_unfuse",
			"message": "Fused creatures must be unfused at the Crucible before breeding!",
		}

	var sp_a := str(parent_a.get("species_id", "")).strip_edges().to_lower()
	var sp_b := str(parent_b.get("species_id", "")).strip_edges().to_lower()
	var groups_a := get_species_egg_groups(sp_a)
	var groups_b := get_species_egg_groups(sp_b)

	if groups_a.has("undiscovered") or groups_b.has("undiscovered"):
		return {
			"compatible": false,
			"reason": "undiscovered_group",
			"message": "Ancient Legendary species cannot produce Eggs in the Nursery.",
		}

	var univ_a := is_universal_breeder(sp_a)
	var univ_b := is_universal_breeder(sp_b)
	if univ_a and univ_b:
		return {
			"compatible": false,
			"reason": "both_universal",
			"message": "Two Ditto / Amber-Clone units cannot produce an Egg together.",
		}

	var base_a := get_base_hatch_species(sp_a)
	var base_b := get_base_hatch_species(sp_b)
	var shared: Array[String] = []
	for g in groups_a:
		if groups_b.has(g):
			shared.append(g)

	var compatible := false
	var compat_level := "INCOMPATIBLE"
	var offspring_sp := base_a

	if univ_a or univ_b:
		compatible = true
		compat_level = "CLONE SYNC"
		offspring_sp = base_b if univ_a else base_a
	elif base_a == base_b:
		compatible = true
		compat_level = "HIGH (SAME LINE)"
		offspring_sp = base_a
	elif not shared.is_empty():
		compatible = true
		compat_level = "COMPATIBLE (%s)" % shared[0].to_upper()
		offspring_sp = base_a

	if not compatible:
		return {
			"compatible": false,
			"reason": "egg_group_mismatch",
			"message": "%s & %s do not share an Egg Group." % [
				str(parent_a.get("display_name", sp_a.capitalize())),
				str(parent_b.get("display_name", sp_b.capitalize())),
			],
		}

	var item_a := str(parent_a.get("held_item", "")).strip_edges().to_lower()
	var item_b := str(parent_b.get("held_item", "")).strip_edges().to_lower()
	var iv_count: int = 5 if (KNOT_RELICS.has(item_a) or KNOT_RELICS.has(item_b)) else 3

	var locked_nature := ""
	if NATURE_RELICS.has(item_a) and NATURE_RELICS.has(item_b):
		locked_nature = "%s / %s" % [str(parent_a.get("nature", "hardy")).capitalize(), str(parent_b.get("nature", "hardy")).capitalize()]
	elif NATURE_RELICS.has(item_a):
		locked_nature = str(parent_a.get("nature", "hardy")).capitalize()
	elif NATURE_RELICS.has(item_b):
		locked_nature = str(parent_b.get("nature", "hardy")).capitalize()

	var is_masuda: bool = _is_masuda_pair(parent_a, parent_b)
	var off_name := str(GameState.get_species_data(offspring_sp).get("display_name", offspring_sp.capitalize())) if GameState != null else offspring_sp.capitalize()
	var msg := "%s! Offspring: %s (%d IVs%s%s)" % [
		compat_level,
		off_name,
		iv_count,
		(", Nature: " + locked_nature) if not locked_nature.is_empty() else "",
		", Masuda Shiny x4!" if is_masuda else "",
	]

	return {
		"compatible": true,
		"level": compat_level,
		"offspring_species_id": offspring_sp,
		"offspring_display_name": off_name,
		"shared_groups": shared,
		"iv_inherit_count": iv_count,
		"locked_nature": locked_nature,
		"is_masuda": is_masuda,
		"message": msg,
	}


static func _is_masuda_pair(parent_a: Dictionary, parent_b: Dictionary) -> bool:
	var sp_a := str(parent_a.get("species_id", "")).strip_edges().to_lower()
	var sp_b := str(parent_b.get("species_id", "")).strip_edges().to_lower()
	var ported_a := _is_species_ported(sp_a)
	var ported_b := _is_species_ported(sp_b)
	if ported_a != ported_b:
		return true
	var zone_a := str(parent_a.get("origin_zone", "")).strip_edges().to_lower()
	var zone_b := str(parent_b.get("origin_zone", "")).strip_edges().to_lower()
	if not zone_a.is_empty() and not zone_b.is_empty() and zone_a != zone_b:
		var a_fusion := zone_a.begins_with("fusion_") or zone_a.contains("splice") or zone_a.contains("rift")
		var b_fusion := zone_b.begins_with("fusion_") or zone_b.contains("splice") or zone_b.contains("rift")
		if a_fusion != b_fusion:
			return true
	return false


static func deposit_parent(party_index: int, auto_save: bool = true) -> Dictionary:
	if GameState == null:
		return { "ok": false, "reason": "no_game_state" }
	if GameState.nursery_parents.size() >= MAX_PARENTS:
		return { "ok": false, "reason": "nursery_full", "message": "Nursery already holds 2 parents." }
	if party_index < 0 or party_index >= GameState.party.size():
		return { "ok": false, "reason": "invalid_index", "message": "Invalid party slot." }

	var mon: Dictionary = GameState.party[party_index]
	if bool(mon.get("is_egg", false)):
		return { "ok": false, "reason": "is_egg", "message": "Eggs cannot be deposited as Nursery parents." }
	if bool(mon.get("is_fused", false)) or bool(mon.get("is_triple_fused", false)):
		return { "ok": false, "reason": "fused_must_unfuse", "message": "Unfuse this creature at the Crucible before breeding!" }

	# Prevent depositing the last healthy battle-ready creature in the party
	var other_ready := 0
	for i in range(GameState.party.size()):
		if i == party_index:
			continue
		var m := GameState.party[i]
		if not bool(m.get("is_egg", false)) and int(m.get("hp", 0)) > 0:
			other_ready += 1
	if other_ready <= 0:
		return { "ok": false, "reason": "last_healthy_battler", "message": "You must keep at least 1 healthy battler in your party!" }

	var deposited := mon.duplicate(true)
	GameState.party.remove_at(party_index)
	GameState.nursery_parents.append(deposited)
	GameState.nursery_step_counter = 0

	GameState.party_changed.emit()
	GameState.nursery_changed.emit()
	if auto_save:
		GameState.save_game()

	var compat := {}
	if GameState.nursery_parents.size() == 2:
		compat = check_compatibility(GameState.nursery_parents[0], GameState.nursery_parents[1])

	return {
		"ok": true,
		"deposited": deposited,
		"parent_count": GameState.nursery_parents.size(),
		"compatibility": compat,
		"message": "%s placed in the Fossil Nursery!" % str(deposited.get("display_name", "Creature")),
	}


static func withdraw_parent(nursery_slot: int, auto_save: bool = true) -> Dictionary:
	if GameState == null:
		return { "ok": false, "reason": "no_game_state" }
	if nursery_slot < 0 or nursery_slot >= GameState.nursery_parents.size():
		return { "ok": false, "reason": "invalid_slot", "message": "No parent in that Nursery slot." }

	var mon: Dictionary = GameState.nursery_parents[nursery_slot].duplicate(true)
	GameState.nursery_parents.remove_at(nursery_slot)
	GameState.nursery_step_counter = 0

	var dest := "party"
	if GameState.party.size() < GameState.MAX_PARTY_SIZE:
		GameState.party.append(mon)
		GameState.party_changed.emit()
	else:
		var free_slot := GameState.find_first_empty_pc_slot(GameState.pc_active_box)
		mon["pc_box"] = int(free_slot["box"])
		mon["pc_slot"] = int(free_slot["slot"])
		GameState.storage_box.append(mon)
		dest = "amber_box"
		GameState.storage_box_changed.emit()

	GameState.nursery_changed.emit()
	if auto_save:
		GameState.save_game()

	return {
		"ok": true,
		"withdrawn": mon,
		"destination": dest,
		"message": "%s returned to your %s." % [str(mon.get("display_name", "Creature")), "Party" if dest == "party" else "AmberBox"],
	}


static func _read_parent_ivs(parent: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var raw_ivs: Variant = parent.get("ivs", {})
	for k in IV_KEYS:
		if raw_ivs is Dictionary and (raw_ivs as Dictionary).has(k):
			out[k] = clampi(int((raw_ivs as Dictionary)[k]), 0, 31)
		else:
			out[k] = 15
	return out


static func generate_egg_from_parents(parent_a: Dictionary, parent_b: Dictionary, force_shiny: bool = false) -> Dictionary:
	var compat := check_compatibility(parent_a, parent_b)
	if not bool(compat.get("compatible", false)):
		return {}

	var offspring_sp: String = str(compat["offspring_species_id"])
	var sp_meta: Dictionary = GameState.get_species_data(offspring_sp) if GameState != null else {}
	var offspring_types: Array[String] = []
	for t in (sp_meta.get("types", ["Normal"]) as Array):
		offspring_types.append(str(t))

	# 1. IV Inheritance (3 random IVs, or 5 with Destiny Knot / Conduit Knot)
	var iv_count: int = int(compat.get("iv_inherit_count", 3))
	var ivs_a := _read_parent_ivs(parent_a)
	var ivs_b := _read_parent_ivs(parent_b)
	var shuffled_keys: Array[String] = IV_KEYS.duplicate()
	shuffled_keys.shuffle()
	var inherited_keys: Array[String] = []
	var final_ivs: Dictionary = {}
	for i in range(shuffled_keys.size()):
		var k: String = shuffled_keys[i]
		if i < iv_count:
			inherited_keys.append(k)
			final_ivs[k] = ivs_a[k] if (randi() % 2 == 0) else ivs_b[k]
		else:
			final_ivs[k] = randi_range(0, 31)

	# 2. Nature Inheritance (Everstone / Amber Anchor)
	var item_a := str(parent_a.get("held_item", "")).strip_edges().to_lower()
	var item_b := str(parent_b.get("held_item", "")).strip_edges().to_lower()
	var nat_a := str(parent_a.get("nature", "hardy")).strip_edges().to_lower()
	var nat_b := str(parent_b.get("nature", "hardy")).strip_edges().to_lower()
	var inherited_nature: String = GameState.get_random_nature() if GameState != null else "hardy"
	if NATURE_RELICS.has(item_a) and NATURE_RELICS.has(item_b):
		inherited_nature = nat_a if (randi() % 2 == 0) else nat_b
	elif NATURE_RELICS.has(item_a):
		inherited_nature = nat_a
	elif NATURE_RELICS.has(item_b):
		inherited_nature = nat_b

	# 3. Egg Moves Inheritance
	var base_moves: Array[String] = []
	if GameState != null:
		for mv in GameState.get_default_moves_for_level(offspring_sp, 1):
			_append_unique(base_moves, str(mv).strip_edges().to_lower())
	var bonus_egg_moves: Array[String] = []
	var learnset_ids: Array[String] = _collect_species_learnset_move_ids(offspring_sp)
	var parent_move_pool: Array[String] = []
	for p in [parent_a, parent_b]:
		var raw_mv: Variant = p.get("moves", [])
		if raw_mv is Array:
			for raw_m in (raw_mv as Array):
				_append_unique(parent_move_pool, str(raw_m).strip_edges().to_lower())

	var lower_types: Array[String] = []
	for ot in offspring_types:
		lower_types.append(ot.to_lower())

	for pm in parent_move_pool:
		if pm.is_empty() or base_moves.has(pm) or not MoveDatabase.has_move(pm):
			continue
		var mv_data := MoveDatabase.get_move(pm)
		if mv_data == null:
			continue
		var valid_egg_move := learnset_ids.has(pm) or lower_types.has(mv_data.element_type.strip_edges().to_lower())
		if valid_egg_move:
			bonus_egg_moves.append(pm)
			if base_moves.size() < GameState.MAX_MOVES:
				base_moves.append(pm)
			else:
				# Replace oldest filler move so inherited Egg Move shines at Lv.1
				base_moves.remove_at(0)
				base_moves.append(pm)
			if bonus_egg_moves.size() >= 2:
				break

	# 4. Authentic Modern Pokemon Breeding Shiny Roll (1/4096 base, +2 Shiny Charm -> ~1/1365, +5 Masuda -> ~1/683, both -> 1/512!)
	var is_masuda: bool = bool(compat.get("is_masuda", false))
	var base_denom: int = GameState.BASE_SHINY_ODDS if GameState != null else 4096
	var total_rolls: int = 1
	if GameState != null and GameState.has_shiny_charm():
		total_rolls += GameState.SHINY_CHARM_EXTRA_ROLLS
	if is_masuda:
		total_rolls += 5
	var is_shiny: bool = force_shiny
	if not is_shiny:
		for _sr in range(total_rolls):
			if randi_range(0, maxi(1, base_denom) - 1) == 0:
				is_shiny = true
				break

	var accent_col := _pick_egg_accent_color(offspring_types)
	# Inherit parent Poké Ball (canonical Gen 6+: Master Ball / Cherish Ball / Prime Amber Orb fall back to Poke Ball)
	var inherited_ball := "poke_ball"
	var ball_donor: Dictionary = parent_b if is_universal_breeder(str(parent_a.get("species_id", ""))) else parent_a
	var donor_ball := PokeBallDatabase.normalize_ball_id(str(ball_donor.get("caught_ball_id", "poke_ball")))
	if donor_ball not in ["master_ball", "cherish_ball", "prime_amber_orb"]:
		inherited_ball = donor_ball
	var egg_dict: Dictionary = {
		"is_egg": true,
		"species_id": offspring_sp,
		"egg_species_id": offspring_sp,
		"display_name": "Fossil Egg",
		"is_nicknamed": false,
		"caught_ball_id": inherited_ball,
		"types": offspring_types,
		"level": 1,
		"exp": 0,
		"hp": 0,
		"max_hp": 1,
		"status": "",
		"nature": inherited_nature,
		"ivs": final_ivs,
		"egg_inherited_iv_keys": inherited_keys,
		"moves": base_moves,
		"egg_moves": bonus_egg_moves,
		"is_shiny": is_shiny,
		"egg_is_masuda": is_masuda,
		"egg_parent_a_species": str(parent_a.get("species_id", "")),
		"egg_parent_b_species": str(parent_b.get("species_id", "")),
		"hatch_steps_remaining": DEFAULT_HATCH_STEPS,
		"hatch_steps_total": DEFAULT_HATCH_STEPS,
		"egg_accent_hex": accent_col.to_html(false),
		"origin_zone": "fossil_nursery",
	}
	return egg_dict


static func claim_ready_egg(auto_save: bool = true) -> Dictionary:
	if GameState == null:
		return { "ok": false, "reason": "no_game_state" }
	if GameState.nursery_egg_ready.is_empty():
		return { "ok": false, "reason": "no_egg_ready", "message": "No Egg is ready in the incubator yet." }
	if GameState.party.size() >= GameState.MAX_PARTY_SIZE:
		return { "ok": false, "reason": "party_full", "message": "Party is full! Free a slot in the AmberBox to carry this Egg." }

	var egg := GameState.nursery_egg_ready.duplicate(true)
	GameState.nursery_egg_ready = {}
	GameState.party.append(egg)
	var idx := GameState.party.size() - 1
	GameState.party_changed.emit()
	GameState.nursery_changed.emit()
	if auto_save:
		GameState.save_game()

	return {
		"ok": true,
		"party_index": idx,
		"egg": egg,
		"message": "Received a warm Fossil Egg! Walk around to incubate it.",
	}


static func has_hatch_accelerator_in_party() -> bool:
	if GameState == null:
		return false
	for mon in GameState.party:
		if bool(mon.get("is_egg", false)):
			continue
		var ab := str(mon.get("ability", "")).strip_edges().to_lower()
		if FLAME_BODY_ABILITIES.has(ab):
			return true
		var raw_types: Variant = mon.get("types", [])
		if raw_types is Array:
			for raw_t in (raw_types as Array):
				if str(raw_t).strip_edges().to_lower() == "fire":
					return true
	return false


static func on_overworld_step(steps: int = 1) -> Dictionary:
	var result: Dictionary = {
		"egg_spawned": false,
		"flame_boost_active": false,
		"effective_hatch_steps": 0,
		"ready_to_hatch_indices": [] as Array[int],
	}
	if GameState == null or steps <= 0:
		return result

	# 1. Nursery parent breeding step counter
	if GameState.nursery_parents.size() == MAX_PARENTS and GameState.nursery_egg_ready.is_empty():
		var compat := check_compatibility(GameState.nursery_parents[0], GameState.nursery_parents[1])
		if bool(compat.get("compatible", false)):
			GameState.nursery_step_counter += steps
			if GameState.nursery_step_counter >= EGG_SPAWN_STEPS:
				GameState.nursery_step_counter -= EGG_SPAWN_STEPS
				var new_egg := generate_egg_from_parents(GameState.nursery_parents[0], GameState.nursery_parents[1])
				if not new_egg.is_empty():
					GameState.nursery_egg_ready = new_egg
					result["egg_spawned"] = true
					GameState.nursery_egg_spawned.emit(new_egg.duplicate(true))
					GameState.nursery_changed.emit()

	# 2. Party Egg incubation (2x speed if a Fire-type or Flame Body creature is in party)
	var flame_boost: bool = has_hatch_accelerator_in_party()
	var hatch_delta: int = steps * (2 if flame_boost else 1)
	result["flame_boost_active"] = flame_boost
	result["effective_hatch_steps"] = hatch_delta

	var ready_indices: Array[int] = []
	for i in range(GameState.party.size()):
		var mon: Dictionary = GameState.party[i]
		if not bool(mon.get("is_egg", false)):
			continue
		var prev_steps: int = int(mon.get("hatch_steps_remaining", DEFAULT_HATCH_STEPS))
		var next_steps: int = maxi(0, prev_steps - hatch_delta)
		mon["hatch_steps_remaining"] = next_steps
		# Trigger on 0 even if prev_steps was already 0 (recovers eggs whose hatch popup was interrupted by a warp/battle!)
		if next_steps <= 0:
			ready_indices.append(i)

	result["ready_to_hatch_indices"] = ready_indices
	for idx in ready_indices:
		GameState.party_egg_ready_to_hatch.emit(idx, GameState.party[idx].duplicate(true))

	return result


static func hatch_egg_in_party(party_index: int, auto_save: bool = true) -> Dictionary:
	if GameState == null:
		return { "ok": false, "reason": "no_game_state" }
	if party_index < 0 or party_index >= GameState.party.size():
		return { "ok": false, "reason": "invalid_index" }

	var egg: Dictionary = GameState.party[party_index]
	if not bool(egg.get("is_egg", false)):
		return { "ok": false, "reason": "not_an_egg" }

	var sp_id := str(egg.get("egg_species_id", egg.get("species_id", "kindlony"))).strip_edges().to_lower()
	var nat := str(egg.get("nature", "hardy")).strip_edges().to_lower()
	var hatchling: Dictionary = GameState.create_creature(sp_id, 1, nat)
	hatchling["is_egg"] = false
	hatchling["is_shiny"] = bool(egg.get("is_shiny", false))
	hatchling["origin_zone"] = "fossil_nursery"
	var egg_ball := PokeBallDatabase.normalize_ball_id(str(egg.get("caught_ball_id", "poke_ball")))
	if egg_ball not in ["master_ball", "cherish_ball", "prime_amber_orb"]:
		hatchling["caught_ball_id"] = egg_ball

	var raw_ivs: Variant = egg.get("ivs", {})
	if raw_ivs is Dictionary and not (raw_ivs as Dictionary).is_empty():
		var clean_ivs: Dictionary = {}
		for k in IV_KEYS:
			clean_ivs[k] = clampi(int((raw_ivs as Dictionary).get(k, 15)), 0, 31)
		hatchling["ivs"] = clean_ivs

	var raw_moves: Variant = egg.get("moves", [])
	if raw_moves is Array and not (raw_moves as Array).is_empty():
		var m_list: Array[String] = []
		for mv in (raw_moves as Array):
			var ms := str(mv).strip_edges().to_lower()
			if not ms.is_empty() and MoveDatabase.has_move(ms) and not m_list.has(ms):
				m_list.append(ms)
		if not m_list.is_empty():
			hatchling["moves"] = m_list
			var h_learned: Array[String] = []
			for existing_lm in (hatchling.get("learned_moves", []) as Array):
				var elms := str(existing_lm).strip_edges().to_lower()
				if not elms.is_empty() and not h_learned.has(elms):
					h_learned.append(elms)
			for hm in m_list:
				if not h_learned.has(hm):
					h_learned.append(hm)
			hatchling["learned_moves"] = h_learned
			hatchling["learned_move_history"] = h_learned.duplicate()

	GameState._recalculate_member_stats(hatchling)
	hatchling["hp"] = int(hatchling.get("max_hp", 12))
	GameState.party[party_index] = hatchling

	GameState.mark_species_caught(sp_id, bool(hatchling.get("is_shiny", false)), false)
	EpochMedalManager.notify_event("egg_hatched", {
		"species_id": sp_id,
		"is_shiny": bool(hatchling.get("is_shiny", false)),
	})

	GameState.party_changed.emit()
	if auto_save:
		GameState.save_game()

	return {
		"ok": true,
		"party_index": party_index,
		"hatchling": hatchling.duplicate(true),
		"species_id": sp_id,
		"display_name": str(hatchling.get("display_name", sp_id.capitalize())),
		"is_shiny": bool(hatchling.get("is_shiny", false)),
		"egg_moves": (egg.get("egg_moves", []) as Array).duplicate(),
	}


static func _collect_species_learnset_move_ids(species_id: String) -> Array[String]:
	var out: Array[String] = []
	if GameState == null:
		return out
	var key := species_id.strip_edges().to_lower()
	if GameState.SPECIES_LEARNSETS.has(key):
		for entry in (GameState.SPECIES_LEARNSETS[key] as Array):
			if entry is Dictionary:
				_append_unique(out, str((entry as Dictionary).get("move_id", "")).strip_edges().to_lower())
	return out


static func _pick_egg_accent_color(types: Array[String]) -> Color:
	var primary := types[0].strip_edges().to_lower() if not types.is_empty() else "normal"
	match primary:
		"fire":
			return Color("#FFB020")
		"water":
			return Color("#00E5FF")
		"grass":
			return Color(0.32, 0.94, 0.56)
		"electric":
			return Color(1.0, 0.92, 0.28)
		"dragon", "psychic":
			return Color(0.84, 0.48, 1.0)
		"rock", "ground", "steel":
			return Color(0.86, 0.72, 0.46)
		"ice":
			return Color(0.62, 0.94, 1.0)
		_:
			return Color("#FFB020")


static func _append_unique(arr: Array[String], val: String) -> void:
	if not val.is_empty() and not arr.has(val):
		arr.append(val)
