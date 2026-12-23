class_name DifficultyManager
extends RefCounted

## Difficulty Tiers & Soft Level Cap Director (res://systems/difficulty_manager.gd).
##
## - Difficulty Tiers (persisted in TrainerSettings & GameState save):
##     * STORY     — Relaxed exploration: calmer AI, 0.82x enemy damage, +25% XP, -1 Warden Lv.
##     * STANDARD  — Balanced classic Kindle Isles progression (default).
##     * HARD_MODE — Smarter Warden/Boss AI (sharper dodging, guarding & type-switching),
##                   1.08x enemy boss pressure, +2 Warden Lv, no Trainer bag heals, and
##                   fully EV-trained (510 EV) competitive boss squads (unless Minimal Grinding is ON).
## - Soft Level Caps (On / Off, toggleable anytime in OptionsMenu or NewGameMenu):
##     * Dynamically caps creature XP gain to 1 XP per battle once a party member reaches
##       the current next Apex Warden's ace level (e.g., Lv. 16 for Warden Taro),
##       automatically raising the cap the moment that Trial is cleared!

const DIFFICULTY_STORY: String = "STORY"
const DIFFICULTY_STANDARD: String = "STANDARD"
const DIFFICULTY_HARD: String = "HARD_MODE"

## Current next Apex Warden's Ace Level by cleared trials count (0..8 + Champion Lv. 100):
##   0 cleared -> Lv. 16 (Warden Taro)
##   1 cleared -> Lv. 22 (Warden Mirei)
##   2 cleared -> Lv. 30 (Warden Garrick)
##   3 cleared -> Lv. 38 (Warden Soren)
##   4 cleared -> Lv. 46 (Warden Yara)
##   5 cleared -> Lv. 54 (Warden Cael)
##   6 cleared -> Lv. 62 (Warden Orin)
##   7 cleared -> Lv. 70 (Warden Draka)
##   8 cleared -> Lv. 80 (Epoch Council / Rimwatch Apex Cup)
##   Champion  -> Lv. 100
const WARDEN_ACE_LEVEL_CAPS: Array[int] = [16, 22, 30, 38, 46, 54, 62, 70, 80]


static func sanitize_difficulty(raw: String) -> String:
	var clean := raw.strip_edges().to_upper()
	if clean == DIFFICULTY_HARD or clean == "HARD":
		return DIFFICULTY_HARD
	if clean == DIFFICULTY_STORY or clean == "CASUAL" or clean == "RELAXED" or clean == "EASY":
		return DIFFICULTY_STORY
	return DIFFICULTY_STANDARD


static func get_difficulty_mode() -> String:
	if GameState != null and not str(GameState.difficulty_mode).is_empty():
		return sanitize_difficulty(GameState.difficulty_mode)
	if TrainerSettings != null:
		return sanitize_difficulty(TrainerSettings.difficulty_mode)
	return DIFFICULTY_STANDARD


static func is_story_mode() -> bool:
	return get_difficulty_mode() == DIFFICULTY_STORY


static func is_hard_mode() -> bool:
	return get_difficulty_mode() == DIFFICULTY_HARD


static func get_enemy_damage_multiplier(is_boss_or_trainer: bool = false, is_wild_encounter: bool = false) -> float:
	if is_wild_encounter and not is_boss_or_trainer:
		if is_story_mode():
			return 0.60
		if is_hard_mode():
			return 0.86
		return 0.72
	if is_story_mode():
		return 0.82
	if is_hard_mode():
		return 1.08 if is_boss_or_trainer else 1.04
	return 1.0


static func get_wild_level_damage_scale(defender_level: int) -> float:
	## Smooth early-game starter HP cushion for standard wild encounters (Lv. <= 10 -> 0.68x,
	## tapering linearly to 1.00x by Lv. 22) so low-HP starters feel fair and never get 1-shot.
	if defender_level <= 10:
		return 0.68
	if defender_level >= 22:
		return 1.0
	return lerpf(0.68, 1.0, float(defender_level - 10) / 12.0)


static func get_xp_bonus_multiplier() -> float:
	if is_story_mode():
		return 1.25
	return 1.0


static func get_warden_level_offset() -> int:
	if is_story_mode():
		return -1
	if is_hard_mode():
		return 2
	return 0


static func set_difficulty_mode(mode: String, auto_save: bool = false) -> String:
	var clean := sanitize_difficulty(mode)
	if GameState != null:
		GameState.difficulty_mode = clean
	if TrainerSettings != null:
		TrainerSettings.set_difficulty_mode(clean, auto_save)
	if auto_save and GameState != null:
		GameState.save_game()
	return clean


static func is_soft_level_cap_enabled() -> bool:
	if GameState != null:
		return bool(GameState.soft_level_caps_enabled)
	if TrainerSettings != null:
		return bool(TrainerSettings.soft_level_caps_enabled)
	return false


static func set_soft_level_cap_enabled(enabled: bool, auto_save: bool = false) -> void:
	if GameState != null:
		GameState.soft_level_caps_enabled = enabled
	if TrainerSettings != null:
		TrainerSettings.set_soft_level_caps_enabled(enabled, auto_save)
	if auto_save and GameState != null:
		GameState.save_game()


static func is_minimal_grinding_enabled() -> bool:
	if GameState != null and bool(GameState.minimal_grinding_enabled):
		return true
	if TrainerSettings != null:
		return bool(TrainerSettings.minimal_grinding_enabled)
	return false


static func set_minimal_grinding_enabled(enabled: bool, auto_save: bool = false) -> void:
	if GameState != null:
		GameState.minimal_grinding_enabled = enabled
	if TrainerSettings != null:
		TrainerSettings.set_minimal_grinding_enabled(enabled, auto_save)
	elif GameState != null and GameState.has_method("recalculate_all_owned_stats"):
		GameState.recalculate_all_owned_stats()
	if auto_save and GameState != null:
		GameState.save_game()


static func get_active_soft_level_cap() -> int:
	if GameState == null:
		return WARDEN_ACE_LEVEL_CAPS[0]
	if GameState.is_prime_sovereign or bool(GameState.get_flag(StoryFlags.ACT3_APEX_CUP_CHAMPION, false)):
		return 100
	var cleared := clampi(GameState.cleared_apex_trials.size(), 0, WARDEN_ACE_LEVEL_CAPS.size() - 1)
	return WARDEN_ACE_LEVEL_CAPS[cleared]


static func get_effective_exp_gain(cur_level: int, raw_exp: int) -> Dictionary:
	var clean_exp := maxi(0, raw_exp)
	var cap := get_active_soft_level_cap()
	if is_soft_level_cap_enabled() and cur_level >= cap and clean_exp > 0:
		return {
			"exp": 1,
			"soft_capped": true,
			"soft_cap_level": cap,
			"notice": "SOFT CAP LV.%d (1 XP)" % cap,
		}
	return {
		"exp": clean_exp,
		"soft_capped": false,
		"soft_cap_level": cap,
		"notice": "",
	}


static func can_use_bag_heal_in_battle(battle_context: Dictionary) -> Dictionary:
	var mode_str := str(battle_context.get("mode", "wild")).strip_edges().to_lower()
	var is_trainer_or_warden: bool = (
		mode_str == "trainer"
		or bool(battle_context.get("is_warden", false))
		or bool(battle_context.get("is_boss", false))
		or bool(battle_context.get("is_superboss", false))
	)
	if is_hard_mode() and is_trainer_or_warden:
		return {
			"allowed": false,
			"reason": "hard_mode_no_bag_heals",
			"notice": "HARD MODE: Bag healing items are disabled in Trainer & Warden battles!",
		}
	return { "allowed": true, "reason": "ok", "notice": "" }


static func get_ai_tactical_profile(battle_context: Dictionary = {}) -> Dictionary:
	var is_super := bool(battle_context.get("is_superboss", false))
	if is_story_mode():
		return {
			"tier": DIFFICULTY_STORY,
			"dodge_reaction_mult": 0.80 if is_super else 0.65,
			"guard_reaction_mult": 0.80 if is_super else 0.65,
			"think_interval_mult": 1.08 if is_super else 1.22,
			"type_switch_smartness": 0.55 if is_super else 0.35,
			"ev_trained_boss_squad": false,
			"bag_heals_blocked": false,
		}
	if is_hard_mode():
		return {
			"tier": DIFFICULTY_HARD,
			"dodge_reaction_mult": 1.45 if is_super else 1.30,
			"guard_reaction_mult": 1.40 if is_super else 1.28,
			"think_interval_mult": 0.82 if is_super else 0.85,
			"type_switch_smartness": 0.96 if is_super else 0.90,
			"ev_trained_boss_squad": not is_minimal_grinding_enabled(),
			"bag_heals_blocked": true,
		}
	if is_super:
		return {
			"tier": DIFFICULTY_STANDARD,
			"dodge_reaction_mult": 1.18,
			"guard_reaction_mult": 1.15,
			"think_interval_mult": 0.90,
			"type_switch_smartness": 0.82,
			"ev_trained_boss_squad": not is_minimal_grinding_enabled(),
			"bag_heals_blocked": false,
		}
	return {
		"tier": DIFFICULTY_STANDARD,
		"dodge_reaction_mult": 1.0,
		"guard_reaction_mult": 1.0,
		"think_interval_mult": 1.0,
		"type_switch_smartness": 0.55,
		"ev_trained_boss_squad": false,
		"bag_heals_blocked": false,
	}


static func apply_hard_mode_ev_spread(mon: Dictionary, role: String = "balanced") -> Dictionary:
	if is_minimal_grinding_enabled():
		mon["evs"] = { "hp": 0, "atk": 0, "def": 0, "sp_atk": 0, "sp_def": 0, "spd": 0 }
		if GameState != null:
			GameState._recalculate_member_stats(mon)
			mon["hp"] = int(mon.get("max_hp", mon.get("hp", 100)))
		return mon
	var evs: Dictionary = { "hp": 6, "atk": 252, "def": 0, "sp_atk": 0, "sp_def": 0, "spd": 252 }
	match role.strip_edges().to_lower():
		"special":
			evs = { "hp": 6, "atk": 0, "def": 0, "sp_atk": 252, "sp_def": 0, "spd": 252 }
		"bulky":
			evs = { "hp": 252, "atk": 128, "def": 64, "sp_atk": 0, "sp_def": 66, "spd": 0 }
		"mixed":
			evs = { "hp": 84, "atk": 168, "def": 0, "sp_atk": 168, "sp_def": 0, "spd": 90 }
	mon["evs"] = evs
	if GameState != null:
		GameState._recalculate_member_stats(mon)
		mon["hp"] = int(mon.get("max_hp", mon.get("hp", 100)))
	return mon
