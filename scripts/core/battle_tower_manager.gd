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

const TOWER_LEVEL: int = 50
const TOWER_TEAM_SIZE: int = 3
const BASE_BP_REWARD: int = 3
const BOSS_INTERVAL: int = 7
const BOSS_BP_BONUS: int = 12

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
	"Storm-Knight Orin",
	"Amber Veteran Talia",
]

const TOWER_HAZARDS: Array[String] = [
	"",
	"tectonic_pulses",
	"canopy_spores",
	"storm_conduits",
	"caldera_vents",
]

var _selected_backup_indices: Array[int] = []
var _active_round_context: Dictionary = {}
var selected_battle_format: String = "singles_1v1" # "singles_1v1" | "doubles_2v2"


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
				_selected_backup_indices.append(idx)
				if _selected_backup_indices.size() >= team_sz:
					break
	if _selected_backup_indices.is_empty():
		var count: int = mini(team_sz, GameState.tower_party_backup.size())
		for i in range(count):
			_selected_backup_indices.append(i)

	_install_normalized_tower_party()
	GameState.is_tower_run_active = true
	GameState.tower_current_streak = 0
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
		var copy: Dictionary = (GameState.tower_party_backup[idx] as Dictionary).duplicate(true)
		copy["level"] = TOWER_LEVEL
		copy["status"] = ""
		copy["move_cooldowns"] = {}
		GameState._recalculate_member_stats(copy)
		copy["hp"] = int(copy.get("max_hp", 100))
		normalized_team.append(copy)

	if normalized_team.is_empty() and not GameState.tower_party_backup.is_empty():
		var fallback: Dictionary = (GameState.tower_party_backup[0] as Dictionary).duplicate(true)
		fallback["level"] = TOWER_LEVEL
		fallback["status"] = ""
		fallback["move_cooldowns"] = {}
		GameState._recalculate_member_stats(fallback)
		fallback["hp"] = int(fallback.get("max_hp", 100))
		normalized_team.append(fallback)

	GameState.party = normalized_team
	GameState.party_changed.emit()


func prepare_next_round_context() -> Dictionary:
	if not is_run_active():
		if not start_tower_run([], false):
			return {}

	var round_num: int = GameState.tower_current_streak + 1
	var is_boss: bool = (round_num % BOSS_INTERVAL) == 0
	var bp_reward: int = BASE_BP_REWARD + (round_num / BOSS_INTERVAL) + (BOSS_BP_BONUS if is_boss else 0)
	var trainer_label: String = "Tower Tycoon Kronos" if is_boss else TOWER_TRAINER_NAMES[(round_num - 1) % TOWER_TRAINER_NAMES.size()]

	var roster: Array[Dictionary] = []
	var item_pool: Array[String] = TOWER_ITEMS_TIER_2 if (is_boss or round_num >= 4) else TOWER_ITEMS_TIER_1
	var sp_pool_size: int = 3 if (is_boss or round_num >= 3) else TOWER_SPECIES_POOL.size()

	var opp_team_sz: int = 4 if selected_battle_format == "doubles_2v2" else TOWER_TEAM_SIZE
	for slot in range(opp_team_sz):
		var sp_idx: int = (round_num * 2 + slot) % sp_pool_size
		var sp_id: String = TOWER_SPECIES_POOL[sp_idx]
		var mon: Dictionary = GameState.create_creature(sp_id, TOWER_LEVEL)
		mon["moves"] = GameState.get_default_moves_for_level(sp_id, TOWER_LEVEL)
		mon["held_item"] = item_pool[(round_num + slot) % item_pool.size()]
		# Give boss opponents competitive EV spreads
		if is_boss:
			mon["evs"] = { "hp": 84, "atk": 168, "def": 0, "sp_atk": 168, "sp_def": 0, "spd": 90 }
			GameState._recalculate_member_stats(mon)
			mon["hp"] = int(mon.get("max_hp", 100))
		roster.append(mon)

	var hazard_preset: String = TOWER_HAZARDS[round_num % TOWER_HAZARDS.size()] if (is_boss or round_num >= 5) else ""
	var ctx: Dictionary = {
		"mode": "trainer",
		"is_simulated_bout": true,
		"is_battle_tower": true,
		"is_doubles": selected_battle_format == "doubles_2v2",
		"battle_format": selected_battle_format,
		"no_story_side_effects": true,
		"tower_round": round_num,
		"is_tower_boss": is_boss,
		"trainer_id": "tower_round_%d" % round_num,
		"trainer_name": trainer_label,
		"party_roster": roster,
		"bp_reward": bp_reward,
		"prize_money": 0,
		"habitat_id": "obsidian_peak" if is_boss else "basalt_caldera",
		"hazard_preset_id": hazard_preset,
	}
	_active_round_context = ctx
	tower_round_prepared.emit(round_num, ctx)
	return ctx


func on_round_won(auto_save: bool = true) -> Dictionary:
	if not is_run_active():
		return { "ok": false, "reason": "no_active_run" }

	GameState.tower_current_streak += 1
	GameState.tower_total_wins += 1
	if GameState.tower_current_streak > GameState.tower_best_streak:
		GameState.tower_best_streak = GameState.tower_current_streak

	var is_boss: bool = (GameState.tower_current_streak % BOSS_INTERVAL) == 0
	var bp_awarded: int = int(_active_round_context.get(
		"bp_reward",
		BASE_BP_REWARD + (GameState.tower_current_streak / BOSS_INTERVAL) + (BOSS_BP_BONUS if is_boss else 0)
	))
	GameState.add_battle_points(bp_awarded, false)

	# Restore Lv.50 normalized HP, status, and consumed berries/items between Tower rounds
	_install_normalized_tower_party()
	GameState.tower_streak_changed.emit(GameState.tower_current_streak, GameState.tower_best_streak)
	if GameState.tower_best_streak >= 10:
		EpochMedalManager.evaluate_all_medals(true)
	tower_round_won.emit(GameState.tower_current_streak, bp_awarded)

	if auto_save:
		GameState.save_game()

	return {
		"ok": true,
		"streak": GameState.tower_current_streak,
		"best_streak": GameState.tower_best_streak,
		"bp_awarded": bp_awarded,
		"total_bp": GameState.battle_points,
		"was_boss": is_boss,
	}


func end_tower_run(reason: String = "completed", auto_save: bool = true) -> Dictionary:
	var final_streak: int = GameState.tower_current_streak
	var best_streak: int = GameState.tower_best_streak
	var restored: bool = GameState.restore_tower_party_backup()

	GameState.tower_current_streak = 0
	GameState.is_tower_run_active = false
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
