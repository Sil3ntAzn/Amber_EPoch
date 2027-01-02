class_name BattleTowerManager
extends Node

## Endgame Paleo-Tech Battle Tower Manager.
## Features non-destructive Level-50 party normalization (via GameState.tower_party_backup),
## round-by-round streak tracking, Battle Points (BP) payouts, Frontier Boss milestones
## every 7th round, inter-round auto-saves, and full item/HP/level restoration on exit.

signal tower_run_started(initial_streak: int)
signal tower_round_prepared(round_number: int, battle_context: Dictionary)
signal tower_round_won(new_streak: int, bp_awarded: int)
signal tower_run_ended(final_streak: int, best_streak: int, reason: String)
signal factory_draft_ready(rental_pool: Array[Dictionary], pick_count: int)
signal factory_round_won(streak: int, bp_awarded: int, swapped_species: String)
signal warden_tournament_updated(round_index: int, bracket: Array[Dictionary])
signal warden_tournament_won(cups_won: int, bp_awarded: int, trophy_unlocked: String)

const TOWER_LEVEL: int = 50
const TOWER_TEAM_SIZE: int = 3
const BASE_BP_REWARD: int = 3
const BOSS_INTERVAL: int = 7
const BOSS_BP_BONUS: int = 12
const DEFAULT_RANKED_RATING: int = 1000
const TOWER_RULES_PATH: String = "res://data/battle_tower_rules.json"

const RANKED_TIERS: Array[Dictionary] = [
	{ "min_rp": 0,    "name": "BRONZE III",     "color": "#C9895B" },
	{ "min_rp": 950,  "name": "BRONZE II",      "color": "#D49566" },
	{ "min_rp": 1050, "name": "BRONZE I",       "color": "#E2A674" },
	{ "min_rp": 1150, "name": "SILVER III",     "color": "#B8C4D4" },
	{ "min_rp": 1225, "name": "SILVER II",      "color": "#C8D6E8" },
	{ "min_rp": 1300, "name": "SILVER I",       "color": "#DDE8F6" },
	{ "min_rp": 1375, "name": "GOLD III",       "color": "#E8B84B" },
	{ "min_rp": 1450, "name": "GOLD II",        "color": "#F5CC58" },
	{ "min_rp": 1550, "name": "GOLD I",         "color": "#FFE06A" },
	{ "min_rp": 1650, "name": "PLATINUM III",   "color": "#5CE0E6" },
	{ "min_rp": 1750, "name": "PLATINUM II",    "color": "#7AF0F4" },
	{ "min_rp": 1850, "name": "PLATINUM I",     "color": "#A6FAFF" },
	{ "min_rp": 2000, "name": "AMBER MASTER",   "color": "#FF9A3C" },
	{ "min_rp": 2200, "name": "APEX SOVEREIGN", "color": "#FF6488" },
]

static var _tower_rules_cache: Dictionary = {}

const TOWER_SPECIES_POOL: Array[String] = [
	"pyrodon",
	"tidalyx",
	"verdalo",
	"kindlony",
	"finnyx",
	"cycylo",
]

const TOWER_ITEMS_TIER_1: Array[String] = [
	"sitrus_berry",
	"lum_berry",
	"scope_lens",
	"eviolite",
]

const TOWER_ITEMS_TIER_2: Array[String] = [
	"leftovers",
	"focus_sash",
	"weakness_policy",
	"assault_vest",
	"heavy_duty_boots",
	"clear_amulet",
]

const TOWER_TRAINER_NAMES: Array[String] = [
	"Tower Ace Renn",
	"Chrono-Tactician Lira",
	"Basalt Ranger Dax",
	"Paleo-Analyst Miri",
	"Storm-Knight Conrad",
	"Amber Veteran Talia",
]

const TOWER_HAZARDS: Array[String] = [
	"",
	"tectonic_pulses",
	"canopy_spores",
	"storm_conduits",
	"caldera_vents",
]

# From floor three, each trainer brings a full team with a distinct lead.
# The fourth partner is used for doubles.
const TOWER_TEAMS := [
	["pyrodon", "spinosurge", "cycadwing", "ankylosteel"],
	["cryodon", "verdalo", "fulgurops", "pyrodon"],
	["tricerock", "pteravolt", "tidalyx", "verdalo"],
	["sapshell", "nectaraptor", "ashenmaw", "gildodon"],
	["fulgurops", "monsoodon", "archaoplume", "tricerock"],
	["spinosurge", "velorix", "gildodon", "tidalyx"],
]
const TOWER_LINES := [
	"Check the clock. Two minutes go fast up here.",
	"I count the seconds between attacks. There goes one.",
	"On the ridge we learn to keep a foot on solid rock.",
	"My notes say you'll switch first. Prove me wrong.",
	"Watch the floor when the air starts to crackle.",
	"I've worn out three pairs of boots climbing this tower.",
]

# Standard matches have one published rule set per court. The opener and
# Tycoon bouts start neutral. Moves and abilities can still change the weather.
const COURTS := [
	[FieldEffectManager.FIELD_NONE, "dojo", "triassic_stadium", "AFTERNOON_GOLDEN", "No type bonus. Watch for switches."],
	[FieldEffectManager.FIELD_NONE, "skyrail", "storm_glass_deck", "NIGHT_CITADEL", "No type bonus. Save a counter for the last slot."],
	[FieldEffectManager.FIELD_BASALT_STADIUM, "quarry", "triassic_stadium", "AFTERNOON_GOLDEN", "Rock and Fire x1.25. Quakes dislodge shale."],
	[FieldEffectManager.FIELD_GRASSY, "grove", "jurassic_canopy", "CANOPY_DAPPLED", "Grass x1.30. Heavy Fire attacks ignite the grass."],
	[FieldEffectManager.FIELD_GLITCH_LAB, "substation", "storm_glass_deck", "EVENING_STORM", "Electric, Psychic and Eclipse x1.30."],
	[FieldEffectManager.FIELD_WATER_SURFACE, "reef", "waterfront_shoreline", "DAYLIGHT_MORNING", "Water and Electric x1.30. Ice can freeze the pool."],
]
const TYCOON_COURT := [FieldEffectManager.FIELD_NONE, "summit", "epoch_observatory", "AFTERNOON_GOLDEN", "Neutral field. Expect Fire, Water and Grass."]
const CONCESSIONS := [
	"That was quick. I had a whole speech ready.",
	"I counted your moves and forgot to count mine.",
	"Good footing. You can keep the stone in your boot.",
	"My field notes just say ‘oh’ three times.",
	"That breaker usually trips before I do.",
	"Take the lift. Your team has earned the view.",
]


# After the second Tycoon win, the same six challengers remember their last bout.
const REMATCH_LINES := [
	["I trimmed my speech to two words. Let's go!", "Still too long, huh?"],
	["I put the clock away. This time I'm watching your feet.", "I blinked. What did I miss?"],
	["Still got that stone? It came off the first ridge I ever climbed.", "Keep it. You're climbing higher than I did."],
	["I brought a fresh notebook. Try to give me time to write.", "First page done. I drew your team."],
	["The lights held up last time. I wired them myself.", "Hear that hum? Best sound in the tower."],
	["Fourth pair of boots. Same old team. Race you to the top!", "I'll save you a seat by the window."],
]


# Every floor from 50 on is a Tycoon fight.
const STANDARD_MILESTONES := [7, 14, 21, 28, 35, 42, 49, 50]

# Indexed by trainer, like TOWER_TEAMS. The fourth circuit starts with Miri.
const FOURTH_CIRCUIT_LINES := [
	["You timed me last round. My turn. Ready?", "One second left on my watch. It's broken."],
	["See the frost on the glass? Cryodon knows when you're coming.", "Look. A little nose print."],
	["My ridge looks tiny from up here. See that notch?", "That's where I found my first fossil."],
	["Page two. Can you get past Sapshell without a scratch?", "Hold still. I owe you a portrait."],
	["See the lights blink? That's Fulgurops saying hello.", "Two blinks. That's a good game."],
	["I saved you that window seat. One match for the view?", "See the coast? That's home."],
]


static func is_tycoon_floor(number: int) -> bool:
	return number > 0 and (number % BOSS_INTERVAL == 0 or number >= 50)


static func next_tycoon_floor(number: int) -> int:
	var floor_num := maxi(1, number)
	while not is_tycoon_floor(floor_num):
		floor_num += 1
	return floor_num


static func _tycoon_lines(number: int) -> Array[String]:
	if number == BOSS_INTERVAL:
		return ["Seven floors. Three old friends. One more test.", "Keep the lift. I'll take the stairs."]
	if number == 2 * BOSS_INTERVAL:
		return ["I took the stairs. Pyrodon beat me by two flights. Ready for another round?",
			"Twice now. Hold that lift for me, will you?"]
	if number == 3 * BOSS_INTERVAL:
		return ["Thanks for holding the lift. Hear that? They're chanting your name down on seven.",
			"Three for three. I'll hold the lift this time."]
	if number == 4 * BOSS_INTERVAL:
		return ["I held the lift. Pyrodon took the stairs again. Guess who got here first?",
			"Four wins. Next time, you hold the lift for both of us."]
	return ["I saved you a place on the court.", "You know this tower better than I do."]


static func shard_reward(number: int) -> int:
	return 5 if is_tycoon_floor(number) else 2


static func standard_floor(number: int) -> Dictionary:
	var boss := is_tycoon_floor(number)
	var index := (number - 1) % TOWER_TEAMS.size()
	var court: Array = TYCOON_COURT if boss else COURTS[index]
	var lines: Array = [TOWER_LINES[index], CONCESSIONS[index]]
	if boss:
		lines = _tycoon_lines(number)
	elif number > 3 * BOSS_INTERVAL and number < 4 * BOSS_INTERVAL:
		lines = FOURTH_CIRCUIT_LINES[index]
	elif number > 2 * BOSS_INTERVAL:
		lines = REMATCH_LINES[index]
	return {
		"trainer_name": "Tower Tycoon Kronos" if boss else TOWER_TRAINER_NAMES[index],
		"opening_line": lines[0],
		"in_battle_defeat_line": lines[1],
		"weather": GameState.Weather.NONE,
		"overworld_weather": "clear",
		"field_effect_id": court[0],
		"tower_venue": [court[1], court[2], court[3]],
		"court_hint": court[4],
		"hazard_preset_id": "",
		"bp_reward": BASE_BP_REWARD + floori(float(number) / BOSS_INTERVAL) + (BOSS_BP_BONUS if boss else 0),
		"shard_reward": shard_reward(number),
	}


var _selected_backup_indices: Array[int] = []
var _active_round_context: Dictionary = {}
var selected_battle_format: String = "singles_1v1" # "singles_1v1" | "doubles_2v2"
var active_tower_mode: String = "standard" # "standard" | "sudden_death" | "draft_rental"


static func load_tower_rules() -> Dictionary:
	if not _tower_rules_cache.is_empty():
		return _tower_rules_cache
	if FileAccess.file_exists(TOWER_RULES_PATH):
		var raw := FileAccess.get_file_as_string(TOWER_RULES_PATH)
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary:
			_tower_rules_cache = parsed as Dictionary
	return _tower_rules_cache


static func get_mode_rules(mode_id: String) -> Dictionary:
	var rules := load_tower_rules()
	var modes: Dictionary = rules.get("modes", {}) as Dictionary
	return (modes.get(mode_id.strip_edges().to_lower(), {}) as Dictionary).duplicate(true)


static func get_extinction_rules() -> Dictionary:
	var rules := load_tower_rules()
	return (rules.get("extinction_mode", {}) as Dictionary).duplicate(true)


static func get_ranked_tier_info(rating: int) -> Dictionary:
	var best: Dictionary = RANKED_TIERS[0]
	for t in RANKED_TIERS:
		if rating >= int(t.get("min_rp", 0)):
			best = t
		else:
			break
	return best.duplicate(true)


func get_current_ranked_rating() -> int:
	if GameState != null and GameState.tower_run is Dictionary:
		var rp := int(GameState.tower_run.get("ranked_rating", DEFAULT_RANKED_RATING))
		if rp > 0:
			return rp
	return DEFAULT_RANKED_RATING


# The result panel opens before the desk awards RP. Keep its preview side-effect free.
static func ranked_delta(cur_rp: int, won: bool, telemetry: Dictionary, is_boss: bool) -> int:
	var parries := int(telemetry.get("parries_landed", 0))
	var tag_ins := int(telemetry.get("tag_ins", 0))
	var kos_suffered := int(telemetry.get("player_kos", 0))
	var delta_rp := 0
	if won:
		delta_rp = 22
		delta_rp += mini(18, parries * 6)
		delta_rp += mini(8, tag_ins * 4)
		if is_boss:
			delta_rp += 12
		if kos_suffered <= 0:
			delta_rp += 8
	else:
		delta_rp = -16 + mini(6, parries * 3)
	return maxi(600 - cur_rp, delta_rp)


func evaluate_ranked_match_result(won: bool, telemetry: Dictionary = {}, is_boss: bool = false) -> Dictionary:
	var cur_rp := get_current_ranked_rating()
	var peak_rp := maxi(cur_rp, int(GameState.tower_run.get("ranked_peak_rating", cur_rp))) if (GameState != null and GameState.tower_run is Dictionary) else cur_rp
	var delta_rp := ranked_delta(cur_rp, won, telemetry, is_boss)
	var new_rp := cur_rp + delta_rp
	peak_rp = maxi(peak_rp, new_rp)
	var tier := get_ranked_tier_info(new_rp)
	if GameState != null and GameState.tower_run is Dictionary:
		GameState.tower_run["ranked_rating"] = new_rp
		GameState.tower_run["ranked_peak_rating"] = peak_rp
		GameState.tower_run["ranked_tier"] = str(tier.get("name", "BRONZE II"))
		if not telemetry.is_empty():
			GameState.tower_run["last_match_telemetry"] = telemetry.duplicate(true)
	return {
		"ranked_rating": new_rp,
		"ranked_peak_rating": peak_rp,
		"ranked_delta": delta_rp,
		"ranked_tier": str(tier.get("name", "BRONZE II")),
		"ranked_tier_color": str(tier.get("color", "#F5CC58")),
	}


func _streak_milestones(rules: Dictionary) -> Array:
	if active_tower_mode == "standard":
		return STANDARD_MILESTONES
	return rules.get("streak_milestones", [7, 14, 21, 50]) as Array


func _sync_tower_run_telemetry(mode_id: String, active: bool, floor_num: int, streak_num: int, bp_delta: int = 0, swapped: bool = false, milestones: Array = []) -> void:
	var best_map: Dictionary = {}
	if GameState.tower_run.get("best_streaks", null) is Dictionary:
		best_map = (GameState.tower_run["best_streaks"] as Dictionary).duplicate(true)
	if not best_map.has("sudden_death"):
		best_map["sudden_death"] = 0
	if not best_map.has("draft_rental"):
		best_map["draft_rental"] = 0
	if best_map.has(mode_id):
		best_map[mode_id] = maxi(int(best_map[mode_id]), streak_num)
	var mode_cfg := get_mode_rules(mode_id)
	var prev_bp := int(GameState.tower_run.get("bp_earned", 0)) if (active and str(GameState.tower_run.get("mode", "")) == mode_id) else 0
	var prev_swaps := int(GameState.tower_run.get("swaps_made", 0)) if (active and str(GameState.tower_run.get("mode", "")) == mode_id) else 0
	var prev_rp := int(GameState.tower_run.get("ranked_rating", DEFAULT_RANKED_RATING))
	if prev_rp <= 0:
		prev_rp = DEFAULT_RANKED_RATING
	var prev_peak := maxi(prev_rp, int(GameState.tower_run.get("ranked_peak_rating", prev_rp)))
	var prev_telem: Dictionary = (GameState.tower_run.get("last_match_telemetry", {}) as Dictionary).duplicate(true) if (GameState.tower_run.get("last_match_telemetry", null) is Dictionary) else {}
	var tier_info := get_ranked_tier_info(prev_rp)
	var hit_ms: Array = []
	for m in milestones:
		if streak_num >= int(m):
			hit_ms.append(int(m))
	GameState.tower_run = {
		"mode": mode_id,
		"label": str(mode_cfg.get("label", mode_id.capitalize())),
		"active": active,
		"floor": floor_num,
		"streak": streak_num,
		"bp_earned": prev_bp + bp_delta,
		"swaps_made": prev_swaps + (1 if swapped else 0),
		"allow_items": bool(mode_cfg.get("allow_items", false)),
		"heal_between_floors_pct": float(mode_cfg.get("heal_between_floors_pct", 1.0)),
		"milestones_hit": hit_ms,
		"best_streaks": best_map,
		"ranked_rating": prev_rp,
		"ranked_peak_rating": prev_peak,
		"ranked_tier": str(tier_info.get("name", "BRONZE II")),
		"last_match_telemetry": prev_telem,
	}


func start_sudden_death_run(selected_indices: Array[int] = [], auto_save: bool = false, battle_format: String = "singles_1v1") -> Dictionary:
	var rules := get_mode_rules("sudden_death")
	var ok := start_tower_run(selected_indices, false, battle_format)
	if not ok:
		return { "ok": false, "reason": "empty_party" }
	active_tower_mode = "sudden_death"
	var lv_cap := int(rules.get("level_cap", TOWER_LEVEL))
	for mon in GameState.party:
		mon["level"] = lv_cap
		GameState._recalculate_member_stats(mon)
		mon["hp"] = int(mon.get("max_hp", 100))
	_sync_tower_run_telemetry("sudden_death", true, 1, 0, 0, false, rules.get("streak_milestones", [7, 14, 21, 50]) as Array)
	if auto_save:
		GameState.save_game()
	return {
		"ok": true,
		"mode": "sudden_death",
		"rules": rules,
		"tower_run": GameState.tower_run.duplicate(true),
	}


func start_draft_rental_run(battle_format: String = "singles_1v1", seed_offset: int = 0) -> Dictionary:
	var rules := get_mode_rules("draft_rental")
	active_tower_mode = "draft_rental"
	var draft_res := start_battle_factory_draft(battle_format, seed_offset)
	_sync_tower_run_telemetry("draft_rental", false, 0, 0, 0, false, rules.get("streak_milestones", [7, 14, 21]) as Array)
	draft_res["mode"] = "draft_rental"
	draft_res["rules"] = rules
	return draft_res


func is_run_active() -> bool:
	return GameState.is_tower_run_active and not GameState.tower_party_backup.is_empty()


func start_tower_run(selected_indices: Array[int] = [], auto_save: bool = true, battle_format: String = "singles_1v1") -> bool:
	if GameState.party.is_empty():
		return false
	selected_battle_format = "doubles_2v2" if battle_format.strip_edges().to_lower() == "doubles_2v2" else "singles_1v1"
	var team_sz: int = 4 if selected_battle_format == "doubles_2v2" else TOWER_TEAM_SIZE

	# Snapshot original party non-destructively before normalizing to Lv.50
	if not is_run_active():
		GameState.snapshot_tower_party_backup()

	_selected_backup_indices.clear()
	if not selected_indices.is_empty():
		for idx in selected_indices:
			if idx >= 0 and idx < GameState.tower_party_backup.size() and not _selected_backup_indices.has(idx):
				if bool((GameState.tower_party_backup[idx] as Dictionary).get("is_egg", false)):
					continue
				_selected_backup_indices.append(idx)
				if _selected_backup_indices.size() >= team_sz:
					break
	if _selected_backup_indices.is_empty():
		for i in range(GameState.tower_party_backup.size()):
			if bool((GameState.tower_party_backup[i] as Dictionary).get("is_egg", false)):
				continue
			_selected_backup_indices.append(i)
			if _selected_backup_indices.size() >= team_sz:
				break
	if _selected_backup_indices.is_empty():
		GameState.restore_tower_party_backup()
		return false

	_install_normalized_tower_party()
	active_tower_mode = "standard"
	GameState.is_tower_run_active = true
	# Each desk visit creates a new manager. Resume only a banked desk win.
	var streak := int(GameState.tower_run.get("desk_streak", 0))
	GameState.tower_current_streak = streak
	_sync_tower_run_telemetry("standard", true, streak + 1, streak, 0, false, STANDARD_MILESTONES)
	GameState.tower_streak_changed.emit(GameState.tower_current_streak, GameState.tower_best_streak)
	tower_run_started.emit(GameState.tower_current_streak)

	if auto_save:
		GameState.save_game()
	return true


func _install_normalized_tower_party() -> void:
	var normalized_team: Array[Dictionary] = []
	for idx in _selected_backup_indices:
		if idx < 0 or idx >= GameState.tower_party_backup.size():
			continue
		if bool((GameState.tower_party_backup[idx] as Dictionary).get("is_egg", false)):
			continue
		var copy: Dictionary = (GameState.tower_party_backup[idx] as Dictionary).duplicate(true)
		copy["level"] = TOWER_LEVEL
		copy["exp"] = 0
		copy["status"] = ""
		copy["move_cooldowns"] = {}
		GameState._recalculate_member_stats(copy)
		copy["hp"] = int(copy.get("max_hp", 100))
		normalized_team.append(copy)

	if normalized_team.is_empty() and not GameState.tower_party_backup.is_empty():
		for raw_fb in GameState.tower_party_backup:
			if raw_fb is Dictionary and not bool((raw_fb as Dictionary).get("is_egg", false)):
				var fallback: Dictionary = (raw_fb as Dictionary).duplicate(true)
				fallback["level"] = TOWER_LEVEL
				fallback["status"] = ""
				fallback["move_cooldowns"] = {}
				GameState._recalculate_member_stats(fallback)
				fallback["hp"] = int(fallback.get("max_hp", 100))
				normalized_team.append(fallback)
				break

	GameState.party = normalized_team
	GameState.party_changed.emit()


static func get_ai_tier_for_floor(floor_num: int, is_boss: bool = false) -> String:
	if floor_num >= 21 or is_boss:
		return "superboss_apex"
	return "warden_tactical"


static func _uses_status_move(mon: Dictionary) -> bool:
	for move_id in mon.moves:
		var move := MoveDatabase.get_move(move_id)
		if move != null and move.category == MoveVFXData.Category.STATUS:
			return true
	return false


# The rotating item pool can lock a trainer out of its own setup or recovery.
# Keep the rolled items by trading the vest to a four-attack teammate if possible.
static func _fit_tower_vest(roster: Array[Dictionary]) -> void:
	for holder in roster:
		if holder.held_item != "assault_vest" or not _uses_status_move(holder):
			continue
		for partner in roster:
			if not _uses_status_move(partner):
				holder.held_item = partner.held_item
				partner.held_item = "assault_vest"
				return
		for item in TOWER_ITEMS_TIER_2:
			if item != "assault_vest" and not roster.any(func(mon: Dictionary) -> bool: return mon.held_item == item):
				holder.held_item = item
				return


func prepare_next_round_context() -> Dictionary:
	if not is_run_active():
		if not start_tower_run([], false):
			return {}

	var round_num: int = GameState.tower_current_streak + 1
	var is_boss: bool = is_tycoon_floor(round_num)
	var ai_tier: String = get_ai_tier_for_floor(round_num, is_boss)
	var mode_rules := get_mode_rules(active_tower_mode)
	var is_sudden_death := (active_tower_mode == "sudden_death")
	var bp_reward: int = int(mode_rules.get("reward_bp_per_win", BASE_BP_REWARD + (round_num / BOSS_INTERVAL))) + (BOSS_BP_BONUS if is_boss else 0)
	if not is_sudden_death:
		bp_reward = BASE_BP_REWARD + (round_num / BOSS_INTERVAL) + (BOSS_BP_BONUS if is_boss else 0)
	var trainer_label: String = "Tower Tycoon Kronos" if is_boss else TOWER_TRAINER_NAMES[(round_num - 1) % TOWER_TRAINER_NAMES.size()]

	var roster: Array[Dictionary] = []
	var item_pool: Array[String] = TOWER_ITEMS_TIER_2 if (is_boss or round_num >= 4) else TOWER_ITEMS_TIER_1
	var trainer_index := (round_num - 1) % TOWER_TEAMS.size()

	var opp_team_sz: int = 4 if selected_battle_format == "doubles_2v2" else TOWER_TEAM_SIZE
	for slot in range(opp_team_sz):
		var sp_id := TOWER_SPECIES_POOL[(round_num * 2 + slot) % TOWER_SPECIES_POOL.size()]
		if is_boss:
			sp_id = ["pyrodon", "tidalyx", "verdalo", "gildodon"][slot]
		elif round_num >= 3:
			sp_id = TOWER_TEAMS[trainer_index][slot]
		var mon: Dictionary = GameState.create_creature(sp_id, TOWER_LEVEL)
		mon["moves"] = GameState.get_default_moves_for_level(sp_id, TOWER_LEVEL)
		mon["held_item"] = item_pool[(round_num + slot) % item_pool.size()]
		# Give boss opponents competitive EV spreads
		if is_boss:
			mon["evs"] = { "hp": 84, "atk": 168, "def": 0, "sp_atk": 168, "sp_def": 0, "spd": 90 }
			GameState._recalculate_member_stats(mon)
			mon["hp"] = int(mon.get("max_hp", 100))
		roster.append(mon)

	if active_tower_mode == "standard":
		_fit_tower_vest(roster)

	var hazard_preset: String = TOWER_HAZARDS[round_num % TOWER_HAZARDS.size()] if (is_boss or round_num >= 5) else ""
	var ctx: Dictionary = {
		"mode": "trainer",
		"is_simulated_bout": true,
		"is_battle_tower": true,
		"tower_mode": active_tower_mode,
		"allow_items": bool(mode_rules.get("allow_items", false)),
		"heal_between_floors_pct": float(mode_rules.get("heal_between_floors_pct", 0.0 if is_sudden_death else 1.0)),
		"is_doubles": selected_battle_format == "doubles_2v2",
		"battle_format": selected_battle_format,
		"no_story_side_effects": true,
		"tower_round": round_num,
		"is_tower_boss": is_boss,
		"ai_tier": ai_tier,
		"match_duration_sec": 90.0 if is_sudden_death else 120.0,
		"trainer_id": "tower_round_%d" % round_num,
		"trainer_name": trainer_label,
		"opening_line": "Seven floors. Three old friends. One more test." if is_boss else TOWER_LINES[trainer_index],
		"party_roster": roster,
		"bp_reward": bp_reward,
		"prize_money": 0,
		"habitat_id": "obsidian_peak" if is_boss else "basalt_caldera",
		"hazard_preset_id": hazard_preset,
	}
	if active_tower_mode == "standard":
		ctx.merge(standard_floor(round_num), true)
	_active_round_context = ctx.duplicate(true)
	tower_round_prepared.emit(round_num, ctx)
	return ctx


# The desk's manager is freed on scene change. Settle the actual round
# through the same reward path as a continuous run, then restore the party.
func settle_desk_round(context: Dictionary, won: bool) -> void:
	if not is_run_active() or int(context.get("tower_round", 0)) != GameState.tower_current_streak + 1:
		return
	if not won:
		var stats: Dictionary = GameState.get_meta("last_battle_telemetry", {})
		evaluate_ranked_match_result(false, stats)
		end_tower_run("lost", false)
		return
	_active_round_context = context
	on_round_won(false, true)
	GameState.tower_run["desk_streak"] = GameState.tower_current_streak
	GameState.tower_run["active"] = false
	GameState.restore_tower_party_backup()


func on_round_won(auto_save: bool = true, returning_to_desk: bool = false) -> Dictionary:
	if not is_run_active():
		return { "ok": false, "reason": "no_active_run" }

	GameState.tower_current_streak += 1
	GameState.tower_total_wins += 1
	if GameState.tower_current_streak > GameState.tower_best_streak:
		GameState.tower_best_streak = GameState.tower_current_streak

	var is_boss: bool = is_tycoon_floor(GameState.tower_current_streak)
	var ai_tier: String = get_ai_tier_for_floor(GameState.tower_current_streak, is_boss)
	var mode_rules := get_mode_rules(active_tower_mode)
	var bp_awarded: int = int(_active_round_context.get(
		"bp_reward",
		int(mode_rules.get("reward_bp_per_win", BASE_BP_REWARD + (GameState.tower_current_streak / BOSS_INTERVAL))) + (BOSS_BP_BONUS if is_boss else 0)
	))
	var shards_awarded := shard_reward(GameState.tower_current_streak)
	GameState.add_battle_points(bp_awarded, false)
	var total_shards: int = GameState.add_relic_shards(shards_awarded, false)

	# Honor mode heal_between_floors_pct (Sudden Death = 0.0 -> ZERO between-floor heal!)
	var heal_pct: float = float(mode_rules.get("heal_between_floors_pct", 0.0 if active_tower_mode == "sudden_death" else 1.0))
	if returning_to_desk:
		# The next registration makes a fresh team from the saved originals.
		pass
	elif heal_pct >= 0.99:
		_install_normalized_tower_party()
	elif heal_pct > 0.0:
		for mon in GameState.party:
			var cur_hp := int(mon.get("hp", 0))
			var max_hp := maxi(1, int(mon.get("max_hp", 100)))
			if cur_hp > 0:
				mon["hp"] = mini(max_hp, cur_hp + int(round(float(max_hp) * heal_pct)))
		GameState.party_changed.emit()
	else:
		# Sudden Death: carry exact surviving HP & fainted state forward!
		GameState.party_changed.emit()
	_sync_tower_run_telemetry(active_tower_mode, true, GameState.tower_current_streak + 1, GameState.tower_current_streak, bp_awarded, false, _streak_milestones(mode_rules))
	var last_telem: Dictionary = {}
	if GameState != null and GameState.has_meta("last_battle_telemetry"):
		var raw_t: Variant = GameState.get_meta("last_battle_telemetry")
		if raw_t is Dictionary:
			last_telem = (raw_t as Dictionary).duplicate(true)
	var ranked_res := evaluate_ranked_match_result(true, last_telem, is_boss)
	GameState.tower_streak_changed.emit(GameState.tower_current_streak, GameState.tower_best_streak)
	if GameState.tower_best_streak >= 10:
		EpochMedalManager.evaluate_all_medals(true)
	tower_round_won.emit(GameState.tower_current_streak, bp_awarded)

	if auto_save:
		GameState.save_game()

	return {
		"ok": true,
		"floor": GameState.tower_current_streak,
		"streak": GameState.tower_current_streak,
		"best_streak": GameState.tower_best_streak,
		"bp_awarded": bp_awarded,
		"total_bp": GameState.battle_points,
		"relic_shards_awarded": shards_awarded,
		"total_relic_shards": total_shards,
		"ai_tier_label": ai_tier.to_upper(),
		"mode_label": str(mode_rules.get("label", active_tower_mode.replace("_", " ").to_upper())),
		"was_boss": is_boss,
		"ranked_rating": int(ranked_res.get("ranked_rating", DEFAULT_RANKED_RATING)),
		"ranked_delta": int(ranked_res.get("ranked_delta", 22)),
		"ranked_tier": str(ranked_res.get("ranked_tier", "BRONZE II")),
		"ranked_tier_color": str(ranked_res.get("ranked_tier_color", "#F5CC58")),
		"telemetry": last_telem,
	}


func open_streak_reward_modal(parent: Node, win_result: Dictionary) -> BattleTowerStreakModal:
	if parent == null:
		return null
	var ps := load("res://ui/BattleTowerStreakModal.tscn") as PackedScene
	var modal := (ps.instantiate() as BattleTowerStreakModal) if ps != null else BattleTowerStreakModal.new()
	parent.add_child(modal)
	modal.show_streak_reward(win_result)
	return modal


func end_tower_run(reason: String = "completed", auto_save: bool = true) -> Dictionary:
	var final_streak: int = GameState.tower_current_streak
	var best_streak: int = GameState.tower_best_streak
	var restored: bool = GameState.restore_tower_party_backup()

	GameState.tower_current_streak = 0
	GameState.is_tower_run_active = false
	_sync_tower_run_telemetry(active_tower_mode, false, 0, final_streak, 0, false, _streak_milestones(get_mode_rules(active_tower_mode)))
	active_tower_mode = "standard"
	_selected_backup_indices.clear()
	_active_round_context.clear()

	GameState.tower_streak_changed.emit(0, best_streak)
	tower_run_ended.emit(final_streak, best_streak, reason)

	if auto_save:
		GameState.save_game()

	return {
		"ok": true,
		"restored_party": restored,
		"final_streak": final_streak,
		"best_streak": best_streak,
		"reason": reason,
	}


# ==============================================================================
# BATTLE FACTORY — RENTAL DRAFT & POST-WIN SWAP MODE
# ==============================================================================

const FACTORY_RENTAL_ARCHETYPES: Array[Dictionary] = [
	{ "species_id": "tricerock", "item": "weakness_policy", "is_fused": false, "title": "Caldera Sweeper" },
	{ "species_id": "spinosurge", "item": "leftovers", "is_fused": false, "title": "Tidal Bulwark" },
	{ "species_id": "cycadwing", "item": "assault_vest", "is_fused": false, "title": "Canopy Bruiser" },
	{ "species_id": "ashenmaw", "item": "focus_sash", "is_fused": false, "title": "Ashfall Striker" },
	{ "species_id": "fulgurops", "item": "scope_lens", "is_fused": false, "title": "Storm Lancer" },
	{ "species_id": "monsoodon", "item": "sitrus_berry", "is_fused": false, "title": "Monsoon Tank" },
	{ "species_id": "gildodon", "item": "leftovers", "is_fused": false, "title": "Gilded Sentinel" },
	{ "species_id": "resinmaw", "item": "clear_amulet", "is_fused": false, "title": "Resin Juggernaut" },
	{ "species_id": "ashenmaw", "head_id": "ashenmaw", "body_id": "tyranitar", "item": "focus_sash", "is_fused": true, "title": "Magma-Rex Fusion" },
	{ "species_id": "spinosurge", "head_id": "spinosurge", "body_id": "aerodactyl", "item": "scope_lens", "is_fused": true, "title": "Aero-Tide Fusion" },
	{ "species_id": "cycadwing", "head_id": "cycadwing", "body_id": "scizor", "item": "assault_vest", "is_fused": true, "title": "Steel-Fern Fusion" },
	{ "species_id": "fulgurops", "head_id": "fulgurops", "body_id": "metagross", "item": "weakness_policy", "is_fused": true, "title": "Volt-Core Fusion" },
]

var factory_run_active: bool = false
var factory_current_streak: int = 0
var factory_draft_pool: Array[Dictionary] = []
var factory_rental_team: Array[Dictionary] = []
var _active_factory_context: Dictionary = {}


func _build_factory_rental_mon(arch: Dictionary) -> Dictionary:
	var sp_id: String = str(arch.get("species_id", "ashenmaw"))
	var mon: Dictionary = GameState.create_creature(sp_id, TOWER_LEVEL)
	mon["moves"] = GameState.get_default_moves_for_level(sp_id, TOWER_LEVEL)
	mon["held_item"] = str(arch.get("item", "sitrus_berry"))
	mon["is_rental"] = true
	mon["rental_title"] = str(arch.get("title", "Factory Build"))
	mon["evs"] = { "hp": 84, "atk": 168, "def": 0, "sp_atk": 168, "sp_def": 0, "spd": 90 }
	if bool(arch.get("is_fused", false)):
		var h_id: String = str(arch.get("head_id", sp_id))
		var b_id: String = str(arch.get("body_id", "tyranitar"))
		mon["is_fused"] = true
		mon["head_species_id"] = h_id
		mon["body_species_id"] = b_id
		mon["display_name"] = "%s/%s" % [h_id.capitalize().left(5), b_id.capitalize().left(5)]
	GameState._recalculate_member_stats(mon)
	mon["hp"] = int(mon.get("max_hp", 140))
	return mon


func start_battle_factory_draft(battle_format: String = "singles_1v1", seed_offset: int = 0) -> Dictionary:
	selected_battle_format = "doubles_2v2" if battle_format.strip_edges().to_lower() == "doubles_2v2" else "singles_1v1"
	var pick_count: int = 4 if selected_battle_format == "doubles_2v2" else 3
	factory_draft_pool.clear()

	# Draft 6 distinct tuned rental builds (guaranteeing at least 2 Fusion builds in every pool!)
	var pure_archs: Array[Dictionary] = []
	var fused_archs: Array[Dictionary] = []
	for arch in FACTORY_RENTAL_ARCHETYPES:
		if bool(arch.get("is_fused", false)):
			fused_archs.append(arch)
		else:
			pure_archs.append(arch)

	for i in range(4):
		var p_arch: Dictionary = pure_archs[(i + seed_offset) % pure_archs.size()]
		factory_draft_pool.append(_build_factory_rental_mon(p_arch))
	for j in range(2):
		var f_arch: Dictionary = fused_archs[(j + seed_offset) % fused_archs.size()]
		factory_draft_pool.append(_build_factory_rental_mon(f_arch))

	factory_draft_ready.emit(factory_draft_pool, pick_count)
	return {
		"ok": true,
		"battle_format": selected_battle_format,
		"pick_count": pick_count,
		"pool_size": factory_draft_pool.size(),
		"rental_pool": factory_draft_pool.duplicate(true),
	}


func confirm_factory_draft(picked_indices: Array[int], auto_save: bool = false) -> Dictionary:
	if factory_draft_pool.is_empty():
		return { "ok": false, "reason": "no_draft_pool" }
	var pick_count: int = 4 if selected_battle_format == "doubles_2v2" else 3
	var chosen: Array[Dictionary] = []
	var seen: Dictionary = {}
	for idx in picked_indices:
		if idx >= 0 and idx < factory_draft_pool.size() and not seen.has(idx):
			seen[idx] = true
			chosen.append((factory_draft_pool[idx] as Dictionary).duplicate(true))
			if chosen.size() >= pick_count:
				break
	if chosen.size() < pick_count:
		for i in range(factory_draft_pool.size()):
			if not seen.has(i):
				seen[i] = true
				chosen.append((factory_draft_pool[i] as Dictionary).duplicate(true))
				if chosen.size() >= pick_count:
					break

	if not is_run_active() and not factory_run_active:
		GameState.snapshot_tower_party_backup()
	factory_rental_team = chosen
	GameState.party = factory_rental_team.duplicate(true)
	GameState.is_tower_run_active = true
	GameState.party_changed.emit()
	factory_run_active = true
	factory_current_streak = 0
	active_tower_mode = "draft_rental"
	_sync_tower_run_telemetry("draft_rental", true, 1, 0, 0, false, get_mode_rules("draft_rental").get("streak_milestones", [7, 14, 21]) as Array)
	if auto_save:
		GameState.save_game()
	return {
		"ok": true,
		"team_size": factory_rental_team.size(),
		"battle_format": selected_battle_format,
	}


func prepare_factory_round_context() -> Dictionary:
	if not factory_run_active or factory_rental_team.is_empty():
		return {}
	var round_num: int = factory_current_streak + 1
	var is_boss: bool = (round_num % BOSS_INTERVAL) == 0
	var opp_team_sz: int = 4 if selected_battle_format == "doubles_2v2" else 3
	var opp_roster: Array[Dictionary] = []
	for slot in range(opp_team_sz):
		var arch: Dictionary = FACTORY_RENTAL_ARCHETYPES[(round_num * 3 + slot) % FACTORY_RENTAL_ARCHETYPES.size()]
		opp_roster.append(_build_factory_rental_mon(arch))

	var draft_rules := get_mode_rules("draft_rental")
	var bp_reward: int = int(draft_rules.get("reward_bp_per_win", 12)) + (BOSS_BP_BONUS if is_boss else 0)
	_active_factory_context = {
		"mode": "trainer",
		"is_simulated_bout": true,
		"is_battle_tower": true,
		"is_battle_factory": true,
		"is_doubles": selected_battle_format == "doubles_2v2",
		"battle_format": selected_battle_format,
		"no_story_side_effects": true,
		"factory_round": round_num,
		"trainer_id": "factory_round_%d" % round_num,
		"trainer_name": "Factory Head Nolan" if is_boss else TOWER_TRAINER_NAMES[(round_num + 1) % TOWER_TRAINER_NAMES.size()],
		"party_roster": opp_roster,
		"bp_reward": bp_reward,
		"prize_money": 0,
		"habitat_id": "obsidian_peak" if is_boss else "basalt_caldera",
	}
	return _active_factory_context.duplicate(true)


func on_factory_round_won(swap_out_idx: int = -1, swap_in_opp_idx: int = -1, auto_save: bool = false) -> Dictionary:
	if not factory_run_active:
		return { "ok": false, "reason": "no_active_factory_run" }
	factory_current_streak += 1
	if factory_current_streak > GameState.factory_best_streak:
		GameState.factory_best_streak = factory_current_streak
	var bp_awarded: int = int(_active_factory_context.get("bp_reward", BASE_BP_REWARD + 1))
	GameState.add_battle_points(bp_awarded, false)

	var swapped_species: String = ""
	var opp_roster: Array = _active_factory_context.get("party_roster", []) as Array
	if swap_out_idx >= 0 and swap_out_idx < factory_rental_team.size() and swap_in_opp_idx >= 0 and swap_in_opp_idx < opp_roster.size():
		var incoming: Dictionary = (opp_roster[swap_in_opp_idx] as Dictionary).duplicate(true)
		incoming["hp"] = int(incoming.get("max_hp", 140))
		incoming["status"] = ""
		factory_rental_team[swap_out_idx] = incoming
		swapped_species = str(incoming.get("species_id", ""))

	# Fully restore rental team HP & items for next Factory bout
	for mon in factory_rental_team:
		mon["hp"] = int(mon.get("max_hp", 140))
		mon["status"] = ""
	GameState.party = factory_rental_team.duplicate(true)
	GameState.party_changed.emit()
	_sync_tower_run_telemetry("draft_rental", true, factory_current_streak + 1, factory_current_streak, bp_awarded, not swapped_species.is_empty(), get_mode_rules("draft_rental").get("streak_milestones", [7, 14, 21]) as Array)

	factory_round_won.emit(factory_current_streak, bp_awarded, swapped_species)
	if auto_save:
		GameState.save_game()
	return {
		"ok": true,
		"streak": factory_current_streak,
		"best_streak": GameState.factory_best_streak,
		"bp_awarded": bp_awarded,
		"swapped_species": swapped_species,
	}


func end_factory_run(reason: String = "completed", auto_save: bool = false) -> Dictionary:
	var streak := factory_current_streak
	var restored := GameState.restore_tower_party_backup()
	factory_run_active = false
	factory_current_streak = 0
	factory_draft_pool.clear()
	factory_rental_team.clear()
	_active_factory_context.clear()
	GameState.is_tower_run_active = false
	_sync_tower_run_telemetry("draft_rental", false, 0, streak, 0, false, get_mode_rules("draft_rental").get("streak_milestones", [7, 14, 21]) as Array)
	active_tower_mode = "standard"
	if auto_save:
		GameState.save_game()
	return {
		"ok": true,
		"restored_party": restored,
		"final_streak": streak,
		"best_streak": GameState.factory_best_streak,
		"reason": reason,
	}


# ==============================================================================
# WARDEN TOURNAMENT — 8-TRAINER, 3-ROUND PWT KNOCKOUT CUP
# ==============================================================================

const WARDEN_TOURNAMENT_ROSTER: Array[Dictionary] = [
	{ "id": "warden_taro", "name": "Warden Monty", "title": "Ochre Town Basalt Warden", "ace": "tricerock", "team": ["sapshell", "trilobug", "tricerock"], "postgame": false },
	{ "id": "warden_mirei", "name": "Warden Winnie", "title": "Fernhollow Volt Warden", "ace": "fulgurops", "team": ["pteravolt", "ankylith", "fulgurops"], "postgame": false },
	{ "id": "warden_garrick", "name": "Warden Hector", "title": "Kilnwick Caldera Warden", "ace": "ashenmaw", "team": ["velorix", "tricerock", "ashenmaw"], "postgame": false },
	{ "id": "warden_soren", "name": "Warden Agatha", "title": "Bogstilt Mire Warden", "ace": "resinmaw", "team": ["sapshell", "tentacruel", "resinmaw"], "postgame": false },
	{ "id": "warden_yara", "name": "Warden Marina", "title": "Nautilus Reef Warden", "ace": "monsoodon", "team": ["lutrickle", "nautilore", "monsoodon"], "postgame": false },
	{ "id": "warden_cael", "name": "Warden Ingrid", "title": "Whitecap Village Glacier Warden", "ace": "cryodon", "team": ["cryobreon", "weavile", "cryodon"], "postgame": false },
	{ "id": "warden_orin", "name": "Warden Basil", "title": "Cycadia Canopy Warden", "ace": "cycadwing", "team": ["amberglow", "cradily", "cycadwing"], "postgame": false },
	{ "id": "warden_draka", "name": "Warden Ramona", "title": "Pteros Peak Warden", "ace": "spinosurge", "team": ["aggron", "haxorus", "spinosurge"], "postgame": false },
	{ "id": "warden_aurelius", "name": "Grand Warden Ernest", "title": "Geyserwind Elder", "ace": "gildodon", "team": ["gildodon", "spinosurge", "aerodactyl"], "postgame": false },
	{ "id": "rival_vex", "name": "Rival Rory", "title": "Kindle Isles Challenger", "ace": "spinosurge", "team": ["aerodactyl", "fulgurops", "spinosurge"], "postgame": false },
	{ "id": "guest_vespera", "name": "Dr. March", "title": "Post-Game Champion Guest", "ace": "tyranitar", "team": ["tyranitar", "gildodon", "ashenmaw"], "postgame": true },
	{ "id": "guest_kronos", "name": "Tycoon Kronos", "title": "Battle Tower Champion Guest", "ace": "haxorus", "team": ["haxorus", "fulgurops", "monsoodon"], "postgame": true },
]

var tournament_active: bool = false
var tournament_round: int = 0 # 1 = Quarterfinals, 2 = Semifinals, 3 = Grand Finals
var tournament_entrants: Array[Dictionary] = [] # Remaining active seeds (8 -> 4 -> 2 -> 1)
var tournament_initial_bracket: Array[Dictionary] = [] # Original 8 QF seeds preserved for full bracket display
var tournament_format: String = "singles_1v1"
var is_catch_evolve_mode: bool = false
var catch_evolve_roster_log: Array[String] = []


const CATCH_EVOLVE_STARTER_POOL: Array[Dictionary] = [
	{ "id": "ce_taro",    "name": "Warden Monty",    "title": "Basalt Seed #2", "starter": "trilobug",  "evolved": "tricerock",  "ace": "tricerock" },
	{ "id": "ce_mirei",   "name": "Warden Winnie",   "title": "Volt Seed #3",   "starter": "pteravolt", "evolved": "fulgurops",  "ace": "fulgurops" },
	{ "id": "ce_garrick", "name": "Warden Hector", "title": "Caldera Seed #4","starter": "velorix",   "evolved": "ashenmaw",   "ace": "ashenmaw" },
	{ "id": "ce_vex",     "name": "Rival Rory",      "title": "Circuit Seed #5","starter": "ankylith",  "evolved": "spinosurge", "ace": "spinosurge" },
	{ "id": "ce_soren",   "name": "Warden Agatha",   "title": "Mire Seed #6",   "starter": "sapshell",  "evolved": "resinmaw",   "ace": "resinmaw" },
	{ "id": "ce_yara",    "name": "Warden Marina",    "title": "Reef Seed #7",   "starter": "ottebble",  "evolved": "enhydrug",   "ace": "monsoodon" },
	{ "id": "ce_cael",    "name": "Warden Ingrid",    "title": "Glacier Seed #8","starter": "ambree",    "evolved": "cryobreon",  "ace": "cryodon" },
]


const CUP_STARTERS := ["kindlony", "finnyx", "cycylo"]


func start_catch_and_evolve_tournament(battle_format: String = "singles_1v1", auto_save: bool = false, starter: String = "") -> Dictionary:
	## 8-Trainer Single-Elimination Catch & Evolve Knockout Bracket:
	## Each entrant starts with a Lv.50 base Mesozoic starter; each round victory lets
	## the player draft 1 defeated opponent species and evolve 1 team member!
	## Strictly non-destructive via GameState.snapshot_tower_party_backup().
	if GameState.party.is_empty():
		return { "ok": false, "reason": "empty_party" }
	tournament_format = "doubles_2v2" if battle_format.strip_edges().to_lower() == "doubles_2v2" else "singles_1v1"
	if not is_run_active() and not factory_run_active and not tournament_active:
		GameState.snapshot_tower_party_backup()

	is_catch_evolve_mode = true
	catch_evolve_roster_log.clear()
	tournament_entrants.clear()
	var p_starter := starter if starter in CUP_STARTERS else GameState.player_starter_id
	if not p_starter in CUP_STARTERS:
		p_starter = "kindlony"
	var p_mon := GameState.create_creature(p_starter, TOWER_LEVEL)
	p_mon["moves"] = GameState.get_default_moves_for_level(p_starter, TOWER_LEVEL)
	p_mon["held_item"] = "eviolite"
	GameState._recalculate_member_stats(p_mon)
	p_mon["hp"] = int(p_mon.get("max_hp", 130))
	GameState.party = [p_mon]
	GameState.is_tower_run_active = true
	GameState.party_changed.emit()

	tournament_entrants.append({
		"id": "player",
		"name": GameState.trainer_name,
		"title": "Seed #1 · Challenger",
		"starter": p_starter,
		"ace": p_starter,
		"is_player": true,
	})
	for entry in CATCH_EVOLVE_STARTER_POOL:
		var npc: Dictionary = entry.duplicate(true)
		npc["is_player"] = false
		npc["team"] = [str(entry["starter"]), str(entry["evolved"])]
		tournament_entrants.append(npc)

	tournament_initial_bracket = tournament_entrants.duplicate(true)
	tournament_active = true
	tournament_round = 1
	warden_tournament_updated.emit(tournament_round, tournament_entrants)
	if auto_save:
		GameState.save_game()
	return {
		"ok": true,
		"mode": "catch_and_evolve",
		"round": tournament_round,
		"round_name": "Quarterfinals",
		"entrants_count": tournament_entrants.size(),
		"opponent": tournament_entrants[1].duplicate(true),
	}


func abort_warden_tournament(auto_save: bool = false) -> Dictionary:
	var restored: bool = GameState.restore_tower_party_backup()
	tournament_active = false
	is_catch_evolve_mode = false
	tournament_round = 0
	tournament_entrants.clear()
	catch_evolve_roster_log.clear()
	GameState.is_tower_run_active = false
	if auto_save:
		GameState.save_game()
	return { "ok": true, "restored_party": restored }


func start_warden_tournament(include_postgame_guests: bool = false, battle_format: String = "singles_1v1", auto_save: bool = false) -> Dictionary:
	if GameState.party.is_empty():
		return { "ok": false, "reason": "empty_party" }
	tournament_format = "doubles_2v2" if battle_format.strip_edges().to_lower() == "doubles_2v2" else "singles_1v1"
	var allow_guests: bool = include_postgame_guests or bool(GameState.get_flag(StoryFlags.EPOCH_COUNCIL_CLEARED, false)) or bool(GameState.get_flag(StoryFlags.ACT3_APEX_CUP_CHAMPION, false))

	var pool: Array[Dictionary] = []
	for entry in WARDEN_TOURNAMENT_ROSTER:
		if not bool(entry.get("postgame", false)) or allow_guests:
			pool.append(entry)

	tournament_entrants.clear()
	# Seat 0 is always the Player
	tournament_entrants.append({
		"id": "player",
		"name": GameState.trainer_name,
		"title": "Challenger",
		"is_player": true,
	})
	for i in range(7):
		var npc: Dictionary = (pool[i % pool.size()] as Dictionary).duplicate(true)
		npc["is_player"] = false
		tournament_entrants.append(npc)

	if not is_run_active() and not factory_run_active and not tournament_active:
		GameState.snapshot_tower_party_backup()
	selected_battle_format = tournament_format
	_selected_backup_indices.clear()
	var team_sz: int = 4 if tournament_format == "doubles_2v2" else TOWER_TEAM_SIZE
	for idx in range(mini(team_sz, GameState.tower_party_backup.size())):
		_selected_backup_indices.append(idx)
	_install_normalized_tower_party()

	tournament_initial_bracket = tournament_entrants.duplicate(true)
	GameState.is_tower_run_active = true
	tournament_active = true
	tournament_round = 1
	warden_tournament_updated.emit(tournament_round, tournament_entrants)
	if auto_save:
		GameState.save_game()
	return {
		"ok": true,
		"round": tournament_round,
		"round_name": "Quarterfinals",
		"entrants_count": tournament_entrants.size(),
		"postgame_guests_enabled": allow_guests,
		"opponent": tournament_entrants[1].duplicate(true),
	}


# The desk and its manager leave the scene before the bout. Keep the bracket
# in the save slot between rounds, separate from the player's travelling party.
static func cup_key(catch_evolve: bool, format_id: String) -> String:
	return ("catch_" if catch_evolve else "warden_") + format_id


static func cup_status(catch_evolve: bool, format_id: String) -> String:
	var bracket: Dictionary = GameState.cup_brackets.get(cup_key(catch_evolve, format_id), {})
	var entrants: Array = bracket.get("seeds", [])
	var pool := CATCH_EVOLVE_STARTER_POOL if catch_evolve else WARDEN_TOURNAMENT_ROSTER
	if entrants.size() < 2:
		return "Quarterfinal vs " + str(pool[0].name)
	return ("Final vs " if entrants.size() == 2 else "Semifinal vs ") + str(entrants[1].name)


func enter_cup_round(catch_evolve: bool, format_id: String, starter: String = "") -> Dictionary:
	var state: Dictionary = GameState.cup_brackets.get(cup_key(catch_evolve, format_id), {})
	var reg := start_catch_and_evolve_tournament(format_id, false, starter) if catch_evolve else start_warden_tournament(false, format_id)
	if not reg.get("ok", false):
		return {}
	if not state.is_empty():
		tournament_entrants.assign(state.seeds.duplicate(true))
		tournament_round = 3 if tournament_entrants.size() == 2 else 2
		if catch_evolve:
			GameState.party.clear()
			for member: Dictionary in state.rentals:
				GameState.party.append(GameState._normalize_creature_dict(member.duplicate(true)))
			GameState.party_changed.emit()
	var ctx := prepare_warden_tournament_round()
	if ctx.is_empty() or GameState.party.is_empty():
		abort_warden_tournament()
		return {}
	# An indoor cup should never inherit the weather outside the Colosseum.
	var courts := {
		"warden_taro": "trial_01_taro", "ce_taro": "trial_01_taro",
		"warden_mirei": "trial_02_mirei", "ce_mirei": "trial_02_mirei",
		"warden_soren": "trial_04_soren", "ce_vex": "trial_08_draka",
	}
	FieldEffectManager.configure_gym(ctx, courts.get(ctx.trainer_id, "trial_01_taro"))
	var greetings := {
		"ce_taro": "Trilobug fell asleep in my lunch tin. I brought the tin.",
		"ce_mirei": "Trilobug knows my whistle. Let’s see if it listens to you instead.",
		"ce_vex": "We each started with one. Show me what you taught the other two.",
	}
	if greetings.has(ctx.trainer_id):
		ctx.opening_line = greetings[ctx.trainer_id]
	var concessions := {
		"ce_taro": "Keep an eye on your lunch. Trilobug’s coming with you.",
		"ce_mirei": "It heard you over my whistle. Take Pteravolt to the final.",
		"ce_vex": "You beat me with a team you met today. Tomorrow, we swap starters.",
	}
	if concessions.has(ctx.trainer_id):
		ctx.in_battle_defeat_line = concessions[ctx.trainer_id]
	ctx.cup_seeds = tournament_entrants.duplicate(true)
	ctx.cup_format = tournament_format
	return ctx


func settle_cup_round(ctx: Dictionary, won: bool) -> void:
	if GameState.tower_party_backup.is_empty():
		return
	tournament_format = str(ctx.cup_format)
	is_catch_evolve_mode = bool(ctx.is_catch_evolve)
	var key := cup_key(is_catch_evolve_mode, tournament_format)
	tournament_entrants.assign(ctx.cup_seeds.duplicate(true))
	tournament_round = int(ctx.tournament_round)
	tournament_active = true
	var result := advance_warden_tournament_round(won, false, false)
	if not won or result.get("champion", false):
		GameState.cup_brackets.erase(key)
		return
	var next := {"seeds": tournament_entrants.duplicate(true)}
	if is_catch_evolve_mode:
		next.rentals = GameState._serialize_creature_array(GameState.party)
	GameState.cup_brackets[key] = next
	# resolve_battle_exit restores the field party before the autosave.


func prepare_warden_tournament_round() -> Dictionary:
	if not tournament_active or tournament_entrants.size() < 2:
		return {}
	var opp: Dictionary = tournament_entrants[1]
	var round_names: Array[String] = ["", "Quarterfinals", "Semifinals", "Grand Finals"]
	var round_label: String = round_names[clampi(tournament_round, 1, 3)]
	var team_ids: Array = opp.get("team", ["ashenmaw", "monsoodon", "fulgurops"]) as Array
	var team_sz: int = 4 if tournament_format == "doubles_2v2" else 3
	if is_catch_evolve_mode:
		# The draft begins with one partner. Match the opponent's numbers.
		team_sz = tournament_round
		team_ids = [opp.starter, opp.evolved, CATCH_EVOLVE_STARTER_POOL[4].starter]
	var roster: Array[Dictionary] = []
	for slot in range(team_sz):
		var sp_id: String = str(team_ids[slot % team_ids.size()])
		var mon: Dictionary = GameState.create_creature(sp_id, TOWER_LEVEL)
		mon["moves"] = GameState.get_default_moves_for_level(sp_id, TOWER_LEVEL)
		mon["held_item"] = TOWER_ITEMS_TIER_2[(tournament_round + slot) % TOWER_ITEMS_TIER_2.size()]
		# Rentals use the same untrained stats as the player's draft.
		if not is_catch_evolve_mode:
			mon["evs"] = { "hp": 84, "atk": 168, "def": 0, "sp_atk": 168, "sp_def": 0, "spd": 90 }
		GameState._recalculate_member_stats(mon)
		mon["hp"] = int(mon.get("max_hp", 145))
		roster.append(mon)

	var round_bp: int = 5 if tournament_round == 1 else (8 if tournament_round == 2 else 20)
	return {
		"mode": "trainer",
		"is_simulated_bout": true,
		"is_battle_tower": true,
		"is_warden_tournament": true,
		"is_catch_evolve": is_catch_evolve_mode,
		"is_doubles": team_sz > 1 and tournament_format == "doubles_2v2",
		"battle_format": tournament_format if team_sz > 1 else "singles_1v1",
		"no_story_side_effects": true,
		"tournament_round": tournament_round,
		"tournament_round_name": round_label,
		"tournament_remaining": tournament_entrants.size(),
		"trainer_id": str(opp.get("id", "warden")),
		"trainer_name": "%s (%s)" % [str(opp.get("name", "Warden")), round_label],
		"party_roster": roster,
		"bp_reward": round_bp,
		"prize_money": 0,
		"habitat_id": "obsidian_peak",
		"show_spectators": true,
	}


func advance_warden_tournament_round(player_won: bool = true, auto_save: bool = false, reinstall_team: bool = true) -> Dictionary:
	if not tournament_active:
		return { "ok": false, "reason": "no_active_tournament" }

	if not player_won:
		var eliminated_round := tournament_round
		var restored := GameState.restore_tower_party_backup()
		tournament_active = false
		is_catch_evolve_mode = false
		tournament_round = 0
		tournament_entrants.clear()
		catch_evolve_roster_log.clear()
		GameState.is_tower_run_active = false
		if auto_save:
			GameState.save_game()
		return {
			"ok": true,
			"champion": false,
			"eliminated_in_round": eliminated_round,
			"restored_party": restored,
		}

	var bp_awarded: int = 5 if tournament_round == 1 else (8 if tournament_round == 2 else 20)
	GameState.add_battle_points(bp_awarded, false)

	# Snapshot the opponent we just defeated BEFORE trimming the bracket!
	var defeated_opp: Dictionary = (tournament_entrants[1] as Dictionary).duplicate(true) if tournament_entrants.size() > 1 else {}
	# Advance bracket pairs: player beats seat 1; simulate remaining NPC pairs deterministically
	var next_entrants: Array[Dictionary] = [tournament_entrants[0]]
	var idx: int = 2
	while idx + 1 < tournament_entrants.size():
		next_entrants.append(tournament_entrants[idx])
		idx += 2
	tournament_entrants = next_entrants

	if tournament_round >= 3 or tournament_entrants.size() <= 1:
		GameState.warden_cups_won += 1
		SecretBaseManager.unlock_decoration("warden_cup_trophy", 1, false)
		var restored_win := GameState.restore_tower_party_backup()
		tournament_active = false
		is_catch_evolve_mode = false
		tournament_round = 0
		tournament_entrants.clear()
		catch_evolve_roster_log.clear()
		GameState.is_tower_run_active = false
		warden_tournament_won.emit(GameState.warden_cups_won, bp_awarded, "warden_cup_trophy")
		if auto_save:
			GameState.save_game()
		return {
			"ok": true,
			"champion": true,
			"bp_awarded": bp_awarded,
			"warden_cups_won": GameState.warden_cups_won,
			"trophy_unlocked": "warden_cup_trophy",
			"restored_party": restored_win,
		}

	tournament_round += 1
	if is_catch_evolve_mode:
		# Catch & Evolve rule: recruit 1 species from the opponent you just defeated & evolve your lead!
		var opp_team: Variant = defeated_opp.get("team", [])
		var caught_sp: String = str(defeated_opp.get("starter", "")).strip_edges().to_lower()
		if caught_sp.is_empty() and opp_team is Array and not (opp_team as Array).is_empty():
			caught_sp = str((opp_team as Array)[0]).strip_edges().to_lower()
		if caught_sp.is_empty() or not GameState.has_species(caught_sp):
			caught_sp = "finnyx" if tournament_round == 2 else "cycylo"
		var recruited := GameState.create_creature(caught_sp, TOWER_LEVEL)
		recruited["moves"] = GameState.get_default_moves_for_level(caught_sp, TOWER_LEVEL)
		recruited["held_item"] = "sitrus_berry"
		GameState._recalculate_member_stats(recruited)
		recruited["hp"] = int(recruited.get("max_hp", 130))
		if GameState.party.size() < 3:
			GameState.party.append(recruited)
		# Heal & evolve slot 0 if an evolution stage exists
		for mon in GameState.party:
			mon["hp"] = int(mon.get("max_hp", 130))
			mon["status"] = ""
		if not GameState.party.is_empty():
			var lead_sp := str(GameState.party[0].get("species_id", ""))
			var evo_map: Dictionary = { "kindlony": "pyrodon", "finnyx": "tidalyx", "cycylo": "verdalo" }
			if evo_map.has(lead_sp):
				var ev_sp := str(evo_map[lead_sp])
				var ev_mon := GameState.create_creature(ev_sp, TOWER_LEVEL)
				ev_mon["moves"] = GameState.get_default_moves_for_level(ev_sp, TOWER_LEVEL)
				ev_mon["held_item"] = "leftovers"
				GameState._recalculate_member_stats(ev_mon)
				ev_mon["hp"] = int(ev_mon.get("max_hp", 150))
				GameState.party[0] = ev_mon
				catch_evolve_roster_log.append("Evolved -> %s + Caught %s" % [ev_sp.capitalize(), caught_sp.capitalize()])
		GameState.party_changed.emit()
	elif reinstall_team:
		_install_normalized_tower_party()
	warden_tournament_updated.emit(tournament_round, tournament_entrants)
	if auto_save:
		GameState.save_game()
	return {
		"ok": true,
		"champion": false,
		"next_round": tournament_round,
		"bp_awarded": bp_awarded,
		"remaining_entrants": tournament_entrants.size(),
		"next_opponent": tournament_entrants[1].duplicate(true) if tournament_entrants.size() > 1 else {},
	}
