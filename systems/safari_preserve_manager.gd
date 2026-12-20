class_name SafariPreserveManager
extends RefCounted

## Prehistoric Safari Preserve (Classic Safari Zone / Great Marsh — Kindle Isles Amber Preserve).
##
## - Entry Fee: 500G -> 30 Preserve Orbs + 500 Steps across multi-biome wildlife zones.
## - Multi-Biome Wildlife Zones housing rare preserve-exclusive species (zero starters!).
## - Classic No-Battle Safari Encounter Flow:
##     * Throw Preserve Orb (consumes 1 orb; catches directly into Party or AmberBox)
##     * Throw Bait         (calms creature: lowers flee chance, slightly lowers catch rate)
##     * Throw Pebble       (agitates creature: boosts catch rate, increases flee chance)
##     * Run                (exits encounter cleanly)
## - Automatic Exit Chime & Warp to Preserve Gate when steps run out, orbs run out,
##   or the player steps out of bounds.

const ENTRY_FEE_GOLD: int = 500
const STARTING_ORBS: int = 30
const STARTING_STEPS: int = 500
const EXIT_WARP_ZONE_ID: String = "amber_preserve_lobby"
const EXIT_WARP_SCENE_PATH: String = "res://overworld/amber_preserve_lobby.tscn"

const BIOME_POOLS: Dictionary = {
	"triassic_fernlands": {
		"display_name": "Triassic Fernlands",
		"species": [
			{ "species_id": "cycadwing", "min_lv": 22, "max_lv": 27, "weight": 26, "base_catch": 0.42, "base_flee": 0.22 },
			{ "species_id": "nectaraptor", "min_lv": 23, "max_lv": 28, "weight": 26, "base_catch": 0.40, "base_flee": 0.25 },
			{ "species_id": "amberglow", "min_lv": 21, "max_lv": 26, "weight": 24, "base_catch": 0.48, "base_flee": 0.18 },
			{ "species_id": "scizor", "min_lv": 25, "max_lv": 30, "weight": 12, "base_catch": 0.28, "base_flee": 0.30 },
			{ "species_id": "gildodon", "min_lv": 27, "max_lv": 32, "weight": 12, "base_catch": 0.24, "base_flee": 0.34 },
		],
	},
	"jurassic_lagoon": {
		"display_name": "Jurassic Lagoon",
		"species": [
			{ "species_id": "nautilore", "min_lv": 24, "max_lv": 29, "weight": 28, "base_catch": 0.44, "base_flee": 0.20 },
			{ "species_id": "thalassor", "min_lv": 26, "max_lv": 31, "weight": 24, "base_catch": 0.34, "base_flee": 0.26 },
			{ "species_id": "monsoodon", "min_lv": 26, "max_lv": 32, "weight": 22, "base_catch": 0.32, "base_flee": 0.28 },
			{ "species_id": "lapras", "min_lv": 27, "max_lv": 33, "weight": 14, "base_catch": 0.26, "base_flee": 0.30 },
			{ "species_id": "dratini", "min_lv": 25, "max_lv": 30, "weight": 12, "base_catch": 0.28, "base_flee": 0.32 },
		],
	},
	"cretaceous_badlands": {
		"display_name": "Cretaceous Badlands",
		"species": [
			{ "species_id": "resinmaw", "min_lv": 28, "max_lv": 34, "weight": 26, "base_catch": 0.35, "base_flee": 0.26 },
			{ "species_id": "ashenmaw", "min_lv": 29, "max_lv": 35, "weight": 24, "base_catch": 0.32, "base_flee": 0.28 },
			{ "species_id": "fulgurops", "min_lv": 29, "max_lv": 35, "weight": 22, "base_catch": 0.30, "base_flee": 0.30 },
			{ "species_id": "aerodactyl", "min_lv": 30, "max_lv": 36, "weight": 16, "base_catch": 0.26, "base_flee": 0.32 },
			{ "species_id": "tyrantrum", "min_lv": 31, "max_lv": 37, "weight": 12, "base_catch": 0.22, "base_flee": 0.36 },
		],
	},
}

static var active_encounter: Dictionary = {}


static func is_active() -> bool:
	return bool(GameState.safari_preserve_state.get("active", false))


static func get_state() -> Dictionary:
	return GameState.safari_preserve_state.duplicate(true)


static func enter_preserve(initial_biome: String = "triassic_fernlands", auto_save: bool = false) -> Dictionary:
	if is_active():
		return { "ok": false, "reason": "already_inside_preserve", "state": get_state() }
	if GameState.wallet < ENTRY_FEE_GOLD:
		return {
			"ok": false,
			"reason": "insufficient_gold",
			"need": ENTRY_FEE_GOLD,
			"have": GameState.wallet,
		}

	var biome_id: String = initial_biome.strip_edges().to_lower()
	if not BIOME_POOLS.has(biome_id):
		biome_id = "triassic_fernlands"

	GameState.wallet = maxi(0, GameState.wallet - ENTRY_FEE_GOLD)
	GameState.wallet_changed.emit(GameState.wallet)
	GameState.safari_preserve_state = {
		"active": true,
		"orbs_left": STARTING_ORBS,
		"steps_left": STARTING_STEPS,
		"biome_id": biome_id,
		"caught_species": [],
		"encounters_seen": 0,
	}
	# Keep legacy preserve HUD counters synced cleanly
	GameState.preserve_active = true
	GameState.preserve_orbs_left = STARTING_ORBS
	active_encounter.clear()
	if auto_save:
		GameState.save_game()
	return {
		"ok": true,
		"fee_paid": ENTRY_FEE_GOLD,
		"orbs_left": STARTING_ORBS,
		"steps_left": STARTING_STEPS,
		"biome_id": biome_id,
	}


static func set_biome(biome_id: String) -> bool:
	var key := biome_id.strip_edges().to_lower()
	if not is_active() or not BIOME_POOLS.has(key):
		return false
	GameState.safari_preserve_state["biome_id"] = key
	return true


static func advance_steps(step_count: int = 1, auto_save: bool = false) -> Dictionary:
	if not is_active():
		return { "ok": false, "reason": "not_in_preserve" }
	var cur_steps: int = int(GameState.safari_preserve_state.get("steps_left", 0))
	cur_steps = maxi(0, cur_steps - maxi(1, step_count))
	GameState.safari_preserve_state["steps_left"] = cur_steps
	if cur_steps <= 0:
		var exit_res := exit_preserve("out_of_steps", auto_save)
		exit_res["auto_exited"] = true
		return exit_res
	return {
		"ok": true,
		"steps_left": cur_steps,
		"orbs_left": int(GameState.safari_preserve_state.get("orbs_left", 0)),
		"auto_exited": false,
	}


static func step_out_of_bounds(auto_save: bool = false) -> Dictionary:
	if not is_active():
		return { "ok": false, "reason": "not_in_preserve" }
	var res := exit_preserve("out_of_bounds", auto_save)
	res["auto_exited"] = true
	return res


static func start_safari_encounter(biome_override: String = "", force_species_id: String = "") -> Dictionary:
	if not is_active():
		return { "ok": false, "reason": "not_in_preserve" }
	var biome_id: String = biome_override.strip_edges().to_lower()
	if biome_id.is_empty() or not BIOME_POOLS.has(biome_id):
		biome_id = str(GameState.safari_preserve_state.get("biome_id", "triassic_fernlands"))
	if not BIOME_POOLS.has(biome_id):
		biome_id = "triassic_fernlands"

	var pool_dict: Dictionary = BIOME_POOLS[biome_id] as Dictionary
	var entries: Array = pool_dict.get("species", []) as Array
	var chosen: Dictionary = {}
	if not force_species_id.strip_edges().is_empty():
		var want := force_species_id.strip_edges().to_lower()
		for raw_e in entries:
			if raw_e is Dictionary and str((raw_e as Dictionary).get("species_id", "")) == want:
				chosen = (raw_e as Dictionary).duplicate(true)
				break
	if chosen.is_empty():
		var total_w: int = 0
		for raw_e in entries:
			if raw_e is Dictionary:
				total_w += maxi(1, int((raw_e as Dictionary).get("weight", 10)))
		var roll: int = randi_range(1, maxi(1, total_w))
		var acc: int = 0
		for raw_e in entries:
			if raw_e is Dictionary:
				acc += maxi(1, int((raw_e as Dictionary).get("weight", 10)))
				if roll <= acc:
					chosen = (raw_e as Dictionary).duplicate(true)
					break
	if chosen.is_empty() and not entries.is_empty():
		chosen = (entries[0] as Dictionary).duplicate(true)

	var sp_id: String = str(chosen.get("species_id", "cycadwing"))
	var lv: int = randi_range(int(chosen.get("min_lv", 22)), int(chosen.get("max_lv", 28)))
	var mon: Dictionary = GameState.create_creature(sp_id, lv)
	mon["origin_zone"] = "safari_%s" % biome_id
	mon["caught_in_safari"] = true
	var is_shiny: bool = GameState.roll_is_shiny(GameState.BASE_SHINY_ODDS, true, false, sp_id)
	if is_shiny:
		mon["is_shiny"] = true

	GameState.safari_preserve_state["encounters_seen"] = int(GameState.safari_preserve_state.get("encounters_seen", 0)) + 1
	active_encounter = {
		"active": true,
		"biome_id": biome_id,
		"species_id": sp_id,
		"level": lv,
		"creature": mon,
		"catch_rate": clampf(float(chosen.get("base_catch", 0.36)), 0.12, 0.78),
		"flee_rate": clampf(float(chosen.get("base_flee", 0.24)), 0.08, 0.65),
		"bait_turns": 0,
		"pebble_agitation": 0,
		"turn": 1,
		"no_battle_mode": true,
	}
	return {
		"ok": true,
		"encounter": active_encounter.duplicate(true),
		"orbs_left": int(GameState.safari_preserve_state.get("orbs_left", 0)),
		"steps_left": int(GameState.safari_preserve_state.get("steps_left", 0)),
	}


static func throw_bait(force_flee_roll: float = -1.0) -> Dictionary:
	if not bool(active_encounter.get("active", false)):
		return { "ok": false, "reason": "no_active_encounter" }
	active_encounter["bait_turns"] = mini(4, int(active_encounter.get("bait_turns", 0)) + 2)
	active_encounter["flee_rate"] = clampf(float(active_encounter.get("flee_rate", 0.24)) * 0.62, 0.04, 0.75)
	active_encounter["catch_rate"] = clampf(float(active_encounter.get("catch_rate", 0.36)) * 0.88, 0.10, 0.90)
	active_encounter["turn"] = int(active_encounter.get("turn", 1)) + 1
	var fled: bool = _check_flee(force_flee_roll)
	return {
		"ok": true,
		"action": "bait",
		"fled": fled,
		"catch_rate": float(active_encounter.get("catch_rate", 0.0)),
		"flee_rate": float(active_encounter.get("flee_rate", 0.0)),
		"message": "You tossed Aromatic Bait! It calmly nibbles the treat." if not fled else "It ignored the bait and bolted into the fern canopy!",
	}


static func throw_pebble(force_flee_roll: float = -1.0) -> Dictionary:
	if not bool(active_encounter.get("active", false)):
		return { "ok": false, "reason": "no_active_encounter" }
	active_encounter["pebble_agitation"] = mini(3, int(active_encounter.get("pebble_agitation", 0)) + 1)
	active_encounter["catch_rate"] = clampf(float(active_encounter.get("catch_rate", 0.36)) * 1.45, 0.15, 0.92)
	active_encounter["flee_rate"] = clampf(float(active_encounter.get("flee_rate", 0.24)) + 0.14, 0.10, 0.82)
	active_encounter["turn"] = int(active_encounter.get("turn", 1)) + 1
	var fled: bool = _check_flee(force_flee_roll)
	return {
		"ok": true,
		"action": "pebble",
		"fled": fled,
		"catch_rate": float(active_encounter.get("catch_rate", 0.0)),
		"flee_rate": float(active_encounter.get("flee_rate", 0.0)),
		"message": "The wild creature bristled angrily—easier to catch, but poised to flee!" if not fled else "Startled by the pebble, it darted away!",
	}


static func throw_preserve_orb(force_catch_roll: float = -1.0, force_flee_roll: float = -1.0, auto_save: bool = false) -> Dictionary:
	if not is_active():
		return { "ok": false, "reason": "not_in_preserve" }
	if not bool(active_encounter.get("active", false)):
		return { "ok": false, "reason": "no_active_encounter" }
	var orbs: int = int(GameState.safari_preserve_state.get("orbs_left", 0))
	if orbs <= 0:
		var exit_now := exit_preserve("out_of_orbs", auto_save)
		exit_now["auto_exited"] = true
		return exit_now

	orbs -= 1
	GameState.safari_preserve_state["orbs_left"] = orbs
	GameState.preserve_orbs_left = orbs

	var catch_prob: float = clampf(float(active_encounter.get("catch_rate", 0.36)), 0.10, 0.95)
	var roll: float = force_catch_roll if force_catch_roll >= 0.0 else randf()
	var caught: bool = roll <= catch_prob
	var destination: String = ""
	var sp_id: String = str(active_encounter.get("species_id", ""))
	if caught:
		var mon: Dictionary = (active_encounter.get("creature", {}) as Dictionary).duplicate(true)
		var add_res: Dictionary = GameState.add_caught_creature(mon, false)
		destination = str(add_res.get("destination", "party"))
		var caught_list: Array = GameState.safari_preserve_state.get("caught_species", []) as Array
		caught_list.append(sp_id)
		GameState.safari_preserve_state["caught_species"] = caught_list
		active_encounter.clear()
		if auto_save:
			GameState.save_game()

	var fled: bool = false
	if not caught:
		active_encounter["turn"] = int(active_encounter.get("turn", 1)) + 1
		fled = _check_flee(force_flee_roll)

	var auto_exited: bool = false
	var exit_summary: Dictionary = {}
	if orbs <= 0:
		auto_exited = true
		exit_summary = exit_preserve("out_of_orbs", auto_save)

	return {
		"ok": true,
		"action": "throw_orb",
		"caught": caught,
		"fled": fled,
		"species_id": sp_id,
		"destination": destination,
		"orbs_left": orbs,
		"auto_exited": auto_exited,
		"exit_summary": exit_summary,
	}


static func run_away() -> Dictionary:
	if not bool(active_encounter.get("active", false)):
		return { "ok": false, "reason": "no_active_encounter" }
	active_encounter.clear()
	return { "ok": true, "action": "run", "message": "Backed away safely along the Preserve trail." }


static func exit_preserve(reason: String = "manual_exit", auto_save: bool = false) -> Dictionary:
	var prev: Dictionary = GameState.safari_preserve_state.duplicate(true)
	var caught_list: Array = prev.get("caught_species", []) as Array
	active_encounter.clear()
	GameState.safari_preserve_state = {
		"active": false,
		"orbs_left": 0,
		"steps_left": 0,
		"biome_id": str(prev.get("biome_id", "triassic_fernlands")),
		"caught_species": [],
		"encounters_seen": 0,
	}
	GameState.preserve_active = false
	GameState.preserve_orbs_left = 0
	if AudioManager != null:
		AudioManager.play_ui_sfx("chime")
	if auto_save:
		GameState.save_game()
	return {
		"ok": true,
		"reason": reason,
		"chime_played": true,
		"warp_zone_id": EXIT_WARP_ZONE_ID,
		"warp_scene_path": EXIT_WARP_SCENE_PATH,
		"caught_count": caught_list.size(),
		"caught_species": caught_list.duplicate(),
		"message": "DING-DONG! Preserve Expedition over (%s)! Returning to the Amber Preserve Gate." % reason.replace("_", " ").capitalize(),
	}


static func _check_flee(force_flee_roll: float) -> bool:
	var f_rate: float = clampf(float(active_encounter.get("flee_rate", 0.24)), 0.04, 0.85)
	var roll: float = force_flee_roll if force_flee_roll >= 0.0 else randf()
	if roll < f_rate:
		active_encounter.clear()
		return true
	return false
