class_name ExpeditionManager
extends RefCounted

## Solo Dynamax-Adventures-Style Roguelite Raid Controller (res://systems/expedition_manager.gd).
## Deep-Core Expeditions:
##  - Safely isolates GameState.party into GameState.expedition_party_backup until run end.
##  - 3-Round Solo Rental Draft (3 choices/round at Lv. 65 from Mesozoic + PortedDexLoader pools).
##  - 4-Floor Branching Underground Map leading to a Final Legendary/Mythical Apex Lair.
##  - 4 Shared Expedition Lives (Amber Hearts) with carryover HP and next-floor auto-revive.
##  - 4 Utility Side-Nodes (Field Medic, Relic Scavenger, Rogue Scientist, Amber Splicer).
##  - Guaranteed 100% Expedition Catch + Floor 1-3 Instant Rental Swap.
##  - Post-Run Boosted Shiny Reveal (1/100 base, 1/25 Shiny Charm), Keep-One transfer,
##    One-Capture-Per-Legendary lock, Saved Legendary Routes (up to 3), and Expedition Ore + BP.

signal expedition_started(target_legendary_id: String, map_nodes: Array)
signal draft_updated(round_index: int, drafted_count: int)
signal lives_changed(lives_left: int, max_lives: int)
signal squad_updated(rental_squad: Array)
signal floor_advanced(new_floor: int)
signal utility_applied(utility_id: String, summary: String)
signal expedition_ready_for_rewards(summary: Dictionary)
signal expedition_completed(result: Dictionary)

const RENTAL_LEVEL: int = 65
const BOSS_LEVEL_BY_FLOOR: Array[int] = [65, 67, 69, 72]
const MAX_LIVES: int = 4
const SQUAD_SLOTS: int = 3
const TOTAL_FLOORS: int = 4

const COMPETITIVE_RELIC_POOL: Array[String] = [
	"focus_sash",
	"leftovers",
	"life_orb",
	"choice_scarf",
	"rocky_helmet",
]

const UTILITY_DEFS: Dictionary = {
	"field_medic": {
		"id": "field_medic",
		"name": "FIELD MEDIC",
		"short": "MEDIC +50%",
		"color": Color(0.32, 0.96, 0.60),
		"desc": "Berry Cache restores 50% Max HP to all 3 rental slots.",
	},
	"relic_scavenger": {
		"id": "relic_scavenger",
		"name": "RELIC SCAVENGER",
		"short": "RELIC CACHE",
		"color": Color(1.0, 0.690, 0.125),
		"desc": "Choose 1 of 3 competitive Held Relics to equip onto any rental slot.",
	},
	"rogue_scientist": {
		"id": "rogue_scientist",
		"name": "ROGUE SCIENTIST",
		"short": "MYSTERY SWAP",
		"color": Color(0.76, 0.52, 1.0),
		"desc": "Blind mystery rental swap — high-tier classic or rare Fused rental!",
	},
	"amber_splicer": {
		"id": "amber_splicer",
		"name": "AMBER SPLICER",
		"short": "DNA SPLICE",
		"color": Color(0.0, 0.898, 1.0),
		"desc": "One-time option to fuse 2 of your rental slots together for the rest of the run!",
	},
}

# Curated Lv. 65 Rental Blueprints (Original Mesozoic + PortedDexLoader classics)
const RENTAL_BLUEPRINTS: Array[Dictionary] = [
	{ "species_id": "pyrodon",     "role": "STRIKER", "ability": "blaze",             "moves": ["flamethrower", "close_combat", "u_turn", "protect"] },
	{ "species_id": "tidalyx",     "role": "TANK",    "ability": "torrent",           "moves": ["scald", "ice_beam", "recover", "haze"] },
	{ "species_id": "verdalo",     "role": "SUPPORT", "ability": "overgrow",          "moves": ["giga_drain", "leaf_blade", "synthesis", "light_screen"] },
	{ "species_id": "velorix",     "role": "PIVOT",   "ability": "tectonic_momentum", "moves": ["flare_blitz", "u_turn", "quick_attack", "swords_dance"] },
	{ "species_id": "ankylith",    "role": "TANK",    "ability": "amber_carapace",    "moves": ["earthquake", "rock_slide", "stealth_rock", "protect"] },
	{ "species_id": "pteravolt",   "role": "PIVOT",   "ability": "conduit_overclock", "moves": ["thunderbolt", "volt_switch", "air_slash", "tailwind"] },
	{ "species_id": "tricerock",   "role": "TANK",    "ability": "sturdy",            "moves": ["iron_head", "rock_slide", "body_slam", "reflect"] },
	{ "species_id": "spinosurge",  "role": "STRIKER", "ability": "apex_predator",     "moves": ["liquidation", "dragon_claw", "aqua_jet", "dragon_dance"] },
	{ "species_id": "cryodon",     "role": "SUPPORT", "ability": "snow_warning",      "moves": ["ice_beam", "flash_cannon", "aurora_veil", "recover"] },
	# PortedDexLoader Classics
	{ "species_id": "venusaur",    "role": "SUPPORT", "ability": "chlorophyll",       "moves": ["giga_drain", "sludge_bomb", "earth_power", "synthesis"] },
	{ "species_id": "charizard",   "role": "STRIKER", "ability": "drought",           "moves": ["flamethrower", "air_slash", "dragon_claw", "roost"] },
	{ "species_id": "blastoise",   "role": "TANK",    "ability": "rain_dish",         "moves": ["scald", "ice_beam", "rapid_spin", "protect"] },
	{ "species_id": "gengar",      "role": "STRIKER", "ability": "infiltrator",       "moves": ["shadow_ball", "sludge_bomb", "thunderbolt", "taunt"] },
	{ "species_id": "lapras",      "role": "TANK",    "ability": "water_absorb",      "moves": ["ice_beam", "scald", "thunderbolt", "perish_song"] },
	{ "species_id": "dragonite",   "role": "STRIKER", "ability": "multiscale",        "moves": ["dragon_claw", "earthquake", "extreme_speed", "dragon_dance"] },
	{ "species_id": "scizor",      "role": "PIVOT",   "ability": "technician",        "moves": ["bullet_punch", "u_turn", "close_combat", "swords_dance"] },
	{ "species_id": "tyranitar",   "role": "TANK",    "ability": "sand_stream",       "moves": ["rock_slide", "crunch", "earthquake", "stealth_rock"] },
	{ "species_id": "metagross",   "role": "STRIKER", "ability": "clear_body",        "moves": ["iron_head", "psychic", "earthquake", "bullet_punch"] },
]

# Floor 4 Final Legendary / Mythical Apex Lair Boss Pool
const LEGENDARY_TARGETS: Array[Dictionary] = [
	{
		"species_id": "ignition_fossil",
		"display_name": "Ignisaur Prime",
		"primary_type": "Fire",
		"habitat_id": "obsidian_peak",
		"arena_hazard_preset": "caldera_vents",
		"ability": "drought",
		"moves": ["flamethrower", "dragon_claw", "earth_power", "sunny_day"],
	},
	{
		"species_id": "conduit_fossil",
		"display_name": "Voltrax Prime",
		"primary_type": "Electric",
		"habitat_id": "storm_glass_lattice",
		"arena_hazard_preset": "storm_conduits",
		"ability": "conduit_overclock",
		"moves": ["thunderbolt", "flash_cannon", "volt_switch", "tailwind"],
	},
	{
		"species_id": "extinction_fossil",
		"display_name": "K-Pg Apex",
		"primary_type": "Dragon",
		"habitat_id": "obsidian_peak",
		"arena_hazard_preset": "tectonic_pulses",
		"ability": "apex_predator",
		"moves": ["dragon_claw", "crunch", "earthquake", "dragon_dance"],
	},
	{
		"species_id": "mewtwo",
		"display_name": "Mewtwo",
		"primary_type": "Psychic",
		"habitat_id": "storm_glass_lattice",
		"arena_hazard_preset": "storm_conduits",
		"ability": "magic_bounce",
		"moves": ["psychic", "ice_beam", "thunderbolt", "recover"],
	},
	{
		"species_id": "rayquaza",
		"display_name": "Rayquaza",
		"primary_type": "Dragon",
		"habitat_id": "obsidian_peak",
		"arena_hazard_preset": "caldera_vents",
		"ability": "multiscale",
		"moves": ["dragon_claw", "air_slash", "extreme_speed", "dragon_dance"],
	},
	{
		"species_id": "jirachi",
		"display_name": "Jirachi",
		"primary_type": "Steel",
		"habitat_id": "fernwood_canopy",
		"arena_hazard_preset": "canopy_spores",
		"ability": "magic_guard",
		"moves": ["iron_head", "psychic", "wish", "thunderbolt"],
	},
]

const BIOME_PRESETS_BY_TYPE: Dictionary = {
	"fire":     { "habitat_id": "caldera_flats",       "hazard": "caldera_vents" },
	"rock":     { "habitat_id": "caldera_flats",       "hazard": "tectonic_pulses" },
	"ground":   { "habitat_id": "caldera_flats",       "hazard": "tectonic_pulses" },
	"electric": { "habitat_id": "storm_glass_lattice", "hazard": "storm_conduits" },
	"steel":    { "habitat_id": "storm_glass_lattice", "hazard": "storm_conduits" },
	"flying":   { "habitat_id": "storm_glass_lattice", "hazard": "storm_conduits" },
	"grass":    { "habitat_id": "fernwood_canopy",     "hazard": "canopy_spores" },
	"bug":      { "habitat_id": "fernwood_canopy",     "hazard": "canopy_spores" },
	"poison":   { "habitat_id": "fernwood_canopy",     "hazard": "canopy_spores" },
	"water":    { "habitat_id": "fernwood_canopy",     "hazard": "canopy_spores" },
	"ice":      { "habitat_id": "obsidian_peak",       "hazard": "tectonic_pulses" },
	"dragon":   { "habitat_id": "obsidian_peak",       "hazard": "caldera_vents" },
	"ghost":    { "habitat_id": "obsidian_peak",       "hazard": "tectonic_pulses" },
	"psychic":  { "habitat_id": "storm_glass_lattice", "hazard": "storm_conduits" },
}

var run_active: bool = false
var current_floor: int = 0                 # 0 = Draft, 1..4 = Active floors
var last_selected_node_idx: int = -1
var lives_left: int = MAX_LIVES
var target_legendary_id: String = ""
var target_legendary_meta: Dictionary = {}
var splicer_used_this_run: bool = false
var floors_cleared: int = 0
var boss_defeated: bool = false
var ended_early_zero_lives: bool = false

var draft_rounds: Array[Array] = []        # 3 rounds x 3 rental dicts
var rental_squad: Array[Dictionary] = []   # 3 active solo rental slots
var ko_slots_pending_revive: Array[int] = []
var map_nodes: Array[Array] = []           # 4 floors of node dictionaries
var caught_pool: Array[Dictionary] = []    # 0..4 caught expedition creatures
var pending_utility_node: Dictionary = {}
var reward_summary: Dictionary = {}


func begin_expedition(forced_legendary_id: String = "") -> Dictionary:
	PortedDexLoader.ensure_loaded()
	if GameState != null:
		GameState.snapshot_expedition_party_backup()

	run_active = true
	current_floor = 0
	last_selected_node_idx = -1
	lives_left = MAX_LIVES
	splicer_used_this_run = false
	floors_cleared = 0
	boss_defeated = false
	ended_early_zero_lives = false
	rental_squad.clear()
	ko_slots_pending_revive.clear()
	caught_pool.clear()
	pending_utility_node.clear()
	reward_summary.clear()

	# Pick Final Floor 4 Legendary / Mythical Target
	target_legendary_meta = _pick_target_legendary(forced_legendary_id)
	target_legendary_id = str(target_legendary_meta["species_id"])

	# Build 3 rounds of 3 unique Lv. 65 rentals & 4-floor branching underground map
	_generate_draft_rounds()
	_generate_branching_map()

	expedition_started.emit(target_legendary_id, map_nodes)
	return {
		"target_legendary_id": target_legendary_id,
		"target_legendary_meta": target_legendary_meta.duplicate(true),
		"draft_rounds": draft_rounds,
		"map_nodes": map_nodes,
	}


func get_draft_choices(round_idx: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if round_idx < 0 or round_idx >= draft_rounds.size():
		return out
	for entry in draft_rounds[round_idx]:
		out.append((entry as Dictionary).duplicate(true))
	return out


func select_draft_rental(round_idx: int, choice_idx: int) -> Dictionary:
	if not run_active or round_idx < 0 or round_idx >= draft_rounds.size():
		return { "ok": false, "reason": "invalid_round" }
	var round_list: Array = draft_rounds[round_idx]
	if choice_idx < 0 or choice_idx >= round_list.size():
		return { "ok": false, "reason": "invalid_choice" }
	if rental_squad.size() > round_idx:
		return { "ok": false, "reason": "round_already_picked" }

	var chosen: Dictionary = (round_list[choice_idx] as Dictionary).duplicate(true)
	rental_squad.append(chosen)
	draft_updated.emit(round_idx, rental_squad.size())

	if rental_squad.size() >= SQUAD_SLOTS:
		current_floor = 1
		_push_rental_squad_to_game_state()
		floor_advanced.emit(current_floor)

	squad_updated.emit(rental_squad.duplicate(true))
	return { "ok": true, "creature": chosen, "draft_complete": rental_squad.size() >= SQUAD_SLOTS }


func get_selectable_node_indices() -> Array[int]:
	var out: Array[int] = []
	if not run_active or current_floor < 1 or current_floor > TOTAL_FLOORS:
		return out
	var floor_arr: Array = map_nodes[current_floor - 1]
	if current_floor == 1 or last_selected_node_idx < 0:
		for i in range(floor_arr.size()):
			out.append(i)
		return out
	var prev_floor: Array = map_nodes[current_floor - 2]
	if last_selected_node_idx < prev_floor.size():
		var prev_node: Dictionary = prev_floor[last_selected_node_idx] as Dictionary
		for ni in prev_node.get("next_indices", []):
			var idx: int = int(ni)
			if idx >= 0 and idx < floor_arr.size() and not out.has(idx):
				out.append(idx)
	if out.is_empty():
		for i in range(floor_arr.size()):
			out.append(i)
	return out


func select_map_node(floor_num: int, node_idx: int) -> Dictionary:
	if not run_active or floor_num != current_floor:
		return { "ok": false, "reason": "wrong_floor" }
	var allowed := get_selectable_node_indices()
	if not allowed.has(node_idx):
		return { "ok": false, "reason": "unreachable_node" }

	var node: Dictionary = (map_nodes[floor_num - 1][node_idx] as Dictionary)
	node["visited"] = true
	last_selected_node_idx = node_idx

	_push_rental_squad_to_game_state()
	var battle_ctx: Dictionary = build_node_battle_context(node)
	return {
		"ok": true,
		"node": node.duplicate(true),
		"battle_context": battle_ctx,
	}


func build_node_battle_context(node: Dictionary) -> Dictionary:
	var fl: int = int(node.get("floor", current_floor))
	var boss_mon: Dictionary = (node.get("boss_creature", {}) as Dictionary).duplicate(true)
	var is_final: bool = (fl >= TOTAL_FLOORS)
	var hazard: String = str(node.get("arena_hazard_preset", "caldera_vents"))
	var habitat: String = str(node.get("habitat_id", "obsidian_peak"))
	return {
		"mode": "wild",
		"is_expedition_battle": true,
		"is_simulated_bout": true,
		"is_legendary": is_final,
		"no_story_side_effects": true,
		"expedition_floor": fl,
		"expedition_total_floors": TOTAL_FLOORS,
		"expedition_lives_left": lives_left,
		"expedition_max_lives": MAX_LIVES,
		"expedition_node_id": str(node.get("node_id", "f%d" % fl)),
		"enemy_creature": boss_mon,
		"encounter": boss_mon,
		"habitat_id": habitat,
		"hazard_preset_id": hazard,
		"arena_hazard_preset": hazard,
		"enables_boss_shield": is_final,
		"boss_shield_hp_threshold": 0.50,
		"boss_shield_bars": 3 if is_final else 0,
		"guaranteed_expedition_catch": true,
	}


func record_player_ko(slot_idx: int) -> Dictionary:
	if not run_active:
		return { "lives_left": lives_left, "run_ended": true }
	lives_left = maxi(0, lives_left - 1)
	if slot_idx >= 0 and slot_idx < rental_squad.size():
		rental_squad[slot_idx]["hp"] = 0
		if not ko_slots_pending_revive.has(slot_idx):
			ko_slots_pending_revive.append(slot_idx)
	lives_changed.emit(lives_left, MAX_LIVES)
	if lives_left <= 0:
		ended_early_zero_lives = true
		var summary := finalize_expedition_rewards()
		return { "lives_left": 0, "run_ended": true, "reward_summary": summary }
	return { "lives_left": lives_left, "run_ended": false }


func sync_squad_hp_from_party() -> void:
	if GameState == null:
		return
	for i in range(mini(rental_squad.size(), GameState.party.size())):
		rental_squad[i]["hp"] = int(GameState.party[i].get("hp", rental_squad[i].get("hp", 1)))
		rental_squad[i]["status"] = str(GameState.party[i].get("status", ""))
		rental_squad[i]["held_item"] = str(GameState.party[i].get("held_item", rental_squad[i].get("held_item", "")))
	squad_updated.emit(rental_squad.duplicate(true))


func auto_revive_ko_slots_for_next_floor() -> int:
	var revived := 0
	for i in range(rental_squad.size()):
		if int(rental_squad[i].get("hp", 0)) <= 0 or ko_slots_pending_revive.has(i):
			var max_h: int = maxi(1, int(rental_squad[i].get("max_hp", 120)))
			rental_squad[i]["hp"] = maxi(1, int(round(float(max_h) * 0.50)))
			rental_squad[i]["status"] = ""
			revived += 1
	ko_slots_pending_revive.clear()
	_push_rental_squad_to_game_state()
	squad_updated.emit(rental_squad.duplicate(true))
	return revived


func catch_floor_boss(node: Dictionary, swap_into_slot: int = -1) -> Dictionary:
	if not run_active:
		return { "ok": false, "reason": "run_inactive" }
	var fl: int = int(node.get("floor", current_floor))
	var src: Dictionary = (node.get("boss_creature", {}) as Dictionary).duplicate(true)
	if src.is_empty():
		return { "ok": false, "reason": "missing_boss" }

	src["hp"] = int(src.get("max_hp", 140))
	src["status"] = ""
	src["is_shiny"] = false # Shiny reveal is deferred to the Post-Run Reward Screen!
	src["expedition_floor_caught"] = fl
	src["is_expedition_legendary"] = (fl >= TOTAL_FLOORS)
	src["origin_zone"] = "deep_core_expedition"
	caught_pool.append(src)

	var swapped := false
	if fl < TOTAL_FLOORS and swap_into_slot >= 0 and swap_into_slot < rental_squad.size():
		swap_caught_into_rental_slot(src, swap_into_slot)
		swapped = true

	sync_squad_hp_from_party()
	floors_cleared = maxi(floors_cleared, fl)

	if fl >= TOTAL_FLOORS:
		boss_defeated = true
		var summary := finalize_expedition_rewards()
		return { "ok": true, "caught": src, "swapped": false, "run_finished": true, "reward_summary": summary }

	# Queue utility stop attached to this floor branch, then advance floor
	var util_id: String = str(node.get("utility_id", "field_medic"))
	pending_utility_node = _build_utility_offer(util_id)
	auto_revive_ko_slots_for_next_floor()
	current_floor = mini(TOTAL_FLOORS, current_floor + 1)
	floor_advanced.emit(current_floor)
	return {
		"ok": true,
		"caught": src,
		"swapped": swapped,
		"run_finished": false,
		"utility_offer": pending_utility_node.duplicate(true),
		"next_floor": current_floor,
	}


func swap_caught_into_rental_slot(caught_creature: Dictionary, slot_idx: int) -> Dictionary:
	if slot_idx < 0 or slot_idx >= rental_squad.size():
		return { "ok": false, "reason": "invalid_slot" }
	var fresh: Dictionary = caught_creature.duplicate(true)
	fresh["hp"] = int(fresh.get("max_hp", 140))
	fresh["status"] = ""
	rental_squad[slot_idx] = fresh
	ko_slots_pending_revive.erase(slot_idx)
	_push_rental_squad_to_game_state()
	squad_updated.emit(rental_squad.duplicate(true))
	return { "ok": true, "slot_idx": slot_idx, "creature": fresh }


func apply_utility_node(utility_id: String, params: Dictionary = {}) -> Dictionary:
	if not run_active:
		return { "ok": false, "reason": "run_inactive" }
	var uid := utility_id.strip_edges().to_lower()
	var res: Dictionary = { "ok": false, "utility_id": uid, "summary": "" }

	match uid:
		"field_medic":
			var healed_total := 0
			for i in range(rental_squad.size()):
				var m: Dictionary = rental_squad[i]
				var max_h: int = maxi(1, int(m.get("max_hp", 140)))
				var cur_h: int = int(m.get("hp", max_h))
				var add_h: int = maxi(1, int(round(float(max_h) * 0.50)))
				m["hp"] = mini(max_h, cur_h + add_h)
				m["status"] = ""
				healed_total += m["hp"] - cur_h
			_push_rental_squad_to_game_state()
			res["ok"] = true
			res["healed_total"] = healed_total
			res["summary"] = "Field Medic restored 50%% HP across all 3 rentals (+%d total HP)!" % healed_total

		"relic_scavenger":
			var relic_id := str(params.get("relic_id", "leftovers")).strip_edges().to_lower()
			var slot_idx := clampi(int(params.get("slot_idx", 0)), 0, maxi(0, rental_squad.size() - 1))
			if not RelicManager.has_relic_def(relic_id):
				relic_id = "leftovers"
			rental_squad[slot_idx]["held_item"] = relic_id
			_push_rental_squad_to_game_state()
			res["ok"] = true
			res["relic_id"] = relic_id
			res["slot_idx"] = slot_idx
			res["summary"] = "Equipped %s onto %s!" % [relic_id.replace("_", " ").to_upper(), str(rental_squad[slot_idx].get("display_name", "Rental"))]

		"rogue_scientist":
			var slot_idx := clampi(int(params.get("slot_idx", 0)), 0, maxi(0, rental_squad.size() - 1))
			var force_fused: bool = bool(params.get("force_fused", false))
			var mystery: Dictionary = _create_mystery_scientist_rental(force_fused)
			rental_squad[slot_idx] = mystery
			_push_rental_squad_to_game_state()
			res["ok"] = true
			res["slot_idx"] = slot_idx
			res["creature"] = mystery
			res["summary"] = "Rogue Scientist swapped Slot %d -> %s!" % [slot_idx + 1, str(mystery.get("display_name", "Mystery"))]

		"amber_splicer":
			if splicer_used_this_run:
				res["reason"] = "already_used"
				return res
			var head_slot := clampi(int(params.get("head_slot", 0)), 0, maxi(0, rental_squad.size() - 1))
			var body_slot := clampi(int(params.get("body_slot", 1)), 0, maxi(0, rental_squad.size() - 1))
			if head_slot == body_slot or rental_squad.size() < 2:
				res["reason"] = "need_two_distinct_slots"
				return res
			var fused: Dictionary = _build_fused_rental(rental_squad[head_slot], rental_squad[body_slot])
			rental_squad[head_slot] = fused
			# Replace body_slot with a fresh reserve backup rental so solo player stays at 3 slots!
			rental_squad[body_slot] = _create_rental_from_blueprint(RENTAL_BLUEPRINTS[randi() % RENTAL_BLUEPRINTS.size()])
			splicer_used_this_run = true
			_push_rental_squad_to_game_state()
			res["ok"] = true
			res["fused_creature"] = fused
			res["head_slot"] = head_slot
			res["summary"] = "Amber Splicer fused %s into Slot %d!" % [str(fused.get("display_name", "Fusion")), head_slot + 1]

	if bool(res["ok"]):
		pending_utility_node.clear()
		squad_updated.emit(rental_squad.duplicate(true))
		utility_applied.emit(uid, str(res["summary"]))
	return res


func finalize_expedition_rewards(force_shiny_indices: Array[int] = []) -> Dictionary:
	var shiny_odds: int = GameState.EXPEDITION_SHINY_ODDS_CHARM if (GameState != null and GameState.has_shiny_charm()) else GameState.EXPEDITION_SHINY_ODDS_BASE
	var reveal_list: Array[Dictionary] = []

	for i in range(caught_pool.size()):
		var mon: Dictionary = caught_pool[i].duplicate(true)
		var is_sh: bool = force_shiny_indices.has(i) or (GameState.roll_expedition_shiny() if GameState != null else false)
		mon["is_shiny"] = is_sh
		var sp_id: String = str(mon.get("species_id", "")).strip_edges().to_lower()
		var is_leg: bool = bool(mon.get("is_expedition_legendary", false))
		var locked_leg: bool = is_leg and GameState != null and GameState.has_captured_expedition_legendary(sp_id)
		mon["can_keep"] = not locked_leg
		mon["lock_reason"] = "ALREADY CAPTURED PERMANENTLY" if locked_leg else ""
		caught_pool[i] = mon
		reveal_list.append(mon)

	var ore_earned: int = 3 + floors_cleared * 4 + (10 if boss_defeated else 0)
	var bp_earned: int = floors_cleared * 5 + (15 if boss_defeated else 0)
	var already_saved: bool = GameState != null and GameState.saved_expedition_routes.has(target_legendary_id)
	var can_save_route: bool = (not boss_defeated or not (GameState != null and GameState.has_captured_expedition_legendary(target_legendary_id))) and not already_saved

	reward_summary = {
		"victory": boss_defeated,
		"ended_early": ended_early_zero_lives,
		"floors_cleared": floors_cleared,
		"lives_left": lives_left,
		"target_legendary_id": target_legendary_id,
		"target_legendary_name": str(target_legendary_meta.get("display_name", target_legendary_id.capitalize())),
		"shiny_odds_denominator": shiny_odds,
		"caught_creatures": reveal_list,
		"ore_earned": ore_earned,
		"bp_earned": bp_earned,
		"can_save_route": can_save_route,
		"route_already_saved": already_saved,
	}
	expedition_ready_for_rewards.emit(reward_summary.duplicate(true))
	if boss_defeated:
		EpochMedalManager.notify_event("expedition_cleared", {
			"victory": true,
			"lives_left": lives_left,
			"max_lives": MAX_LIVES,
		})
	return reward_summary


func claim_reward_and_exit(chosen_caught_index: int = -1, save_route: bool = false, replace_route_slot: int = -1, auto_save: bool = true) -> Dictionary:
	if reward_summary.is_empty():
		finalize_expedition_rewards()

	# 1. Restore the player's real party FIRST so the kept creature transfers cleanly into it / AmberBox!
	if GameState != null:
		GameState.restore_expedition_party_backup()

	var kept_creature: Dictionary = {}
	var keep_dest: String = ""
	if chosen_caught_index >= 0 and chosen_caught_index < caught_pool.size():
		var candidate: Dictionary = caught_pool[chosen_caught_index].duplicate(true)
		var sp_id: String = str(candidate.get("species_id", "")).strip_edges().to_lower()
		var is_leg: bool = bool(candidate.get("is_expedition_legendary", false))
		var locked: bool = is_leg and GameState != null and GameState.has_captured_expedition_legendary(sp_id)
		if not locked:
			candidate.erase("can_keep")
			candidate.erase("lock_reason")
			candidate.erase("expedition_role")
			if GameState != null:
				var add_res := GameState.add_caught_creature(candidate, false)
				keep_dest = str(add_res.get("destination", "party"))
				if is_leg:
					GameState.mark_expedition_legendary_captured(sp_id, false)
					GameState.remove_expedition_route(sp_id, false)
			kept_creature = candidate

	var route_saved := false
	if save_route and GameState != null and not target_legendary_id.is_empty():
		if not GameState.has_captured_expedition_legendary(target_legendary_id):
			if replace_route_slot >= 0:
				route_saved = GameState.replace_expedition_route(replace_route_slot, target_legendary_id, false)
			else:
				route_saved = GameState.save_expedition_route(target_legendary_id, false)

	var ore_award: int = int(reward_summary.get("ore_earned", 0))
	var bp_award: int = int(reward_summary.get("bp_earned", 0))
	if GameState != null:
		if ore_award > 0:
			GameState.add_expedition_ore(ore_award, false)
		if bp_award > 0:
			GameState.add_battle_points(bp_award, false)
		if auto_save:
			GameState.save_game()

	run_active = false
	var out := {
		"ok": true,
		"kept_creature": kept_creature,
		"destination": keep_dest,
		"ore_awarded": ore_award,
		"bp_awarded": bp_award,
		"route_saved": route_saved,
		"party_restored": true,
	}
	expedition_completed.emit(out)
	return out


func _push_rental_squad_to_game_state() -> void:
	if GameState == null or rental_squad.is_empty():
		return
	GameState.party.clear()
	for m in rental_squad:
		GameState.party.append(m.duplicate(true))
	GameState.party_changed.emit()


func _pick_target_legendary(forced_id: String) -> Dictionary:
	var clean := forced_id.strip_edges().to_lower()
	if not clean.is_empty():
		for entry in LEGENDARY_TARGETS:
			if str(entry["species_id"]) == clean:
				return entry.duplicate(true)
	# Prefer uncaptured Legendaries when rolling randomly
	var uncaptured: Array[Dictionary] = []
	for entry in LEGENDARY_TARGETS:
		if GameState == null or not GameState.has_captured_expedition_legendary(str(entry["species_id"])):
			uncaptured.append(entry)
	var pool: Array[Dictionary] = uncaptured if not uncaptured.is_empty() else LEGENDARY_TARGETS
	return pool[randi() % pool.size()].duplicate(true)


func _generate_draft_rounds() -> void:
	draft_rounds.clear()
	var shuffled: Array[Dictionary] = []
	for bp in RENTAL_BLUEPRINTS:
		shuffled.append(bp)
	shuffled.shuffle()
	var cursor: int = 0
	for _r in range(SQUAD_SLOTS):
		var round_opts: Array = []
		for _c in range(3):
			var bp: Dictionary = shuffled[cursor % shuffled.size()]
			cursor += 1
			round_opts.append(_create_rental_from_blueprint(bp))
		draft_rounds.append(round_opts)


func _create_rental_from_blueprint(bp: Dictionary, lv: int = RENTAL_LEVEL) -> Dictionary:
	var sp_id: String = str(bp.get("species_id", "pyrodon")).strip_edges().to_lower()
	var mon: Dictionary = GameState.create_creature(sp_id, lv) if GameState != null else { "species_id": sp_id, "level": lv, "max_hp": 180, "hp": 180 }
	mon["ability"] = str(bp.get("ability", mon.get("ability", "")))
	var valid_moves: Array[String] = []
	for m_id in bp.get("moves", []):
		if MoveDatabase.get_move(str(m_id)) != null:
			valid_moves.append(str(m_id))
	if not valid_moves.is_empty():
		mon["moves"] = valid_moves
	mon["expedition_role"] = str(bp.get("role", "STRIKER"))
	mon["is_shiny"] = false
	mon["hp"] = int(mon.get("max_hp", 180))
	return mon


func _create_mystery_scientist_rental(force_fused: bool = false) -> Dictionary:
	var make_fused: bool = force_fused or (randf() < 0.55)
	if make_fused:
		var a_bp: Dictionary = RENTAL_BLUEPRINTS[randi() % RENTAL_BLUEPRINTS.size()]
		var b_bp: Dictionary = RENTAL_BLUEPRINTS[randi() % RENTAL_BLUEPRINTS.size()]
		while str(b_bp["species_id"]) == str(a_bp["species_id"]):
			b_bp = RENTAL_BLUEPRINTS[randi() % RENTAL_BLUEPRINTS.size()]
		var head_m := _create_rental_from_blueprint(a_bp)
		var body_m := _create_rental_from_blueprint(b_bp)
		var fused := _build_fused_rental(head_m, body_m)
		fused["expedition_role"] = "FUSION"
		return fused
	var hi_pool: Array[String] = ["dragonite", "metagross", "tyranitar", "scizor", "spinosurge", "gengar"]
	var pick_id: String = hi_pool[randi() % hi_pool.size()]
	for bp in RENTAL_BLUEPRINTS:
		if str(bp["species_id"]) == pick_id:
			var m := _create_rental_from_blueprint(bp, RENTAL_LEVEL + 2)
			m["held_item"] = "life_orb"
			return m
	return _create_rental_from_blueprint(RENTAL_BLUEPRINTS[0], RENTAL_LEVEL + 2)


func _build_fused_rental(head_mon: Dictionary, body_mon: Dictionary) -> Dictionary:
	var head_id: String = str(head_mon.get("head_species_id", head_mon.get("species_id", "pyrodon")))
	var body_id: String = str(body_mon.get("body_species_id", body_mon.get("species_id", "tidalyx")))
	var f_data: Dictionary = GameState.compute_fusion_stats(head_id, body_id, RENTAL_LEVEL) if GameState != null else {}
	var fused: Dictionary = head_mon.duplicate(true)
	fused["is_fused"] = true
	fused["head_species_id"] = head_id
	fused["body_species_id"] = body_id
	fused["fusion_variant"] = "badass"
	fused["fusion_variant_index"] = 0
	fused["display_name"] = str(f_data.get("display_name", "%s/%s" % [head_id.capitalize(), body_id.capitalize()]))
	if f_data.get("types") is Array and not (f_data["types"] as Array).is_empty():
		fused["types"] = (f_data["types"] as Array).duplicate()
	if f_data.get("stats") is Dictionary:
		var st: Dictionary = f_data["stats"] as Dictionary
		fused["max_hp"] = maxi(1, int(st.get("hp", fused.get("max_hp", 200))))
		fused["hp"] = fused["max_hp"]
		fused["atk"] = maxi(1, int(st.get("atk", fused.get("atk", 100))))
		fused["def"] = maxi(1, int(st.get("def", fused.get("def", 100))))
		fused["sp_atk"] = maxi(1, int(st.get("sp_atk", fused.get("sp_atk", 100))))
		fused["sp_def"] = maxi(1, int(st.get("sp_def", fused.get("sp_def", 100))))
		fused["spd"] = maxi(1, int(st.get("spd", fused.get("spd", 100))))
	# Blend 2 moves from Head + 2 moves from Body
	var blended_moves: Array[String] = []
	for mv in head_mon.get("moves", []):
		if blended_moves.size() < 2 and not blended_moves.has(str(mv)):
			blended_moves.append(str(mv))
	for mv in body_mon.get("moves", []):
		if blended_moves.size() < 4 and not blended_moves.has(str(mv)):
			blended_moves.append(str(mv))
	if not blended_moves.is_empty():
		fused["moves"] = blended_moves
	fused["expedition_role"] = "FUSION"
	return fused


func _generate_branching_map() -> void:
	map_nodes.clear()
	var pool: Array[Dictionary] = []
	for bp in RENTAL_BLUEPRINTS:
		pool.append(bp)
	pool.shuffle()
	var cursor: int = 0
	var util_ids: Array[String] = ["field_medic", "relic_scavenger", "rogue_scientist", "amber_splicer"]

	# Floor 1: 2 nodes -> connect to Floor 2 (3 nodes) -> connect to Floor 3 (3 nodes) -> Floor 4 (1 Final Lair)
	var f1: Array = []
	for i in range(2):
		var bp: Dictionary = pool[cursor % pool.size()]
		cursor += 1
		var next_arr: Array[int] = []
		if i == 0:
			next_arr.append_array([0, 1])
		else:
			next_arr.append_array([1, 2])
		f1.append(_make_floor_node(1, i, bp, next_arr, util_ids[randi() % util_ids.size()]))

	var f2: Array = []
	for i in range(3):
		var bp: Dictionary = pool[cursor % pool.size()]
		cursor += 1
		var next_arr: Array[int] = []
		if i == 0:
			next_arr.append_array([0, 1])
		elif i == 1:
			next_arr.append_array([0, 1, 2])
		else:
			next_arr.append_array([1, 2])
		f2.append(_make_floor_node(2, i, bp, next_arr, util_ids[randi() % util_ids.size()]))

	var f3: Array = []
	for i in range(3):
		var bp: Dictionary = pool[cursor % pool.size()]
		cursor += 1
		var next_f3: Array[int] = [0]
		f3.append(_make_floor_node(3, i, bp, next_f3, util_ids[randi() % util_ids.size()]))

	# Floor 4: Final Legendary / Mythical Apex Lair
	var leg_mon: Dictionary = _create_rental_from_blueprint(target_legendary_meta, BOSS_LEVEL_BY_FLOOR[3])
	leg_mon["display_name"] = str(target_legendary_meta.get("display_name", target_legendary_id.capitalize()))
	leg_mon["max_hp"] = int(round(float(leg_mon.get("max_hp", 240)) * 1.45)) # Raid Boss HP pool
	leg_mon["hp"] = leg_mon["max_hp"]
	var f4: Array = [{
		"node_id": "f4_apex_lair",
		"floor": 4,
		"index": 0,
		"species_id": target_legendary_id,
		"display_name": str(leg_mon["display_name"]),
		"primary_type": str(target_legendary_meta.get("primary_type", "Dragon")),
		"habitat_id": str(target_legendary_meta.get("habitat_id", "obsidian_peak")),
		"arena_hazard_preset": str(target_legendary_meta.get("arena_hazard_preset", "caldera_vents")),
		"utility_id": "",
		"next_indices": [],
		"visited": false,
		"is_final_boss": true,
		"boss_creature": leg_mon,
	}]

	map_nodes.append(f1)
	map_nodes.append(f2)
	map_nodes.append(f3)
	map_nodes.append(f4)


func _make_floor_node(fl: int, idx: int, bp: Dictionary, next_indices: Array[int], util_id: String) -> Dictionary:
	var lv: int = BOSS_LEVEL_BY_FLOOR[clampi(fl - 1, 0, BOSS_LEVEL_BY_FLOOR.size() - 1)]
	var mon: Dictionary = _create_rental_from_blueprint(bp, lv)
	var types_arr: Array = mon.get("types", ["Normal"])
	var p_type: String = str(types_arr[0]) if not types_arr.is_empty() else "Normal"
	var biome: Dictionary = BIOME_PRESETS_BY_TYPE.get(p_type.to_lower(), { "habitat_id": "caldera_flats", "hazard": "caldera_vents" })
	return {
		"node_id": "f%d_n%d" % [fl, idx],
		"floor": fl,
		"index": idx,
		"species_id": str(mon["species_id"]),
		"display_name": str(mon.get("display_name", str(mon["species_id"]).capitalize())),
		"primary_type": p_type,
		"habitat_id": str(biome["habitat_id"]),
		"arena_hazard_preset": str(biome["hazard"]),
		"utility_id": util_id,
		"next_indices": next_indices,
		"visited": false,
		"is_final_boss": false,
		"boss_creature": mon,
	}


func _build_utility_offer(util_id: String) -> Dictionary:
	var clean_id := util_id
	if clean_id == "amber_splicer" and splicer_used_this_run:
		clean_id = "field_medic"
	var base: Dictionary = (UTILITY_DEFS.get(clean_id, UTILITY_DEFS["field_medic"]) as Dictionary).duplicate(true)
	if clean_id == "relic_scavenger":
		var pool := COMPETITIVE_RELIC_POOL.duplicate()
		pool.shuffle()
		base["relic_choices"] = [pool[0], pool[1], pool[2]]
	return base
