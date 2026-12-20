class_name CatchComboManager
extends RefCounted

## Pokémon: Let's Go!-inspired Catch Combo Progression Manager backed by GameState.
## Catching the same species consecutively builds a Catch Combo (persisted in Save/Load);
## catching a different species resets the chain to 1 for the new species; letting a target
## flee or running from a wild battle breaks the chain cleanly.
##
## Milestones:
##  - 11+: 2x Shiny roll, 2 guaranteed max IVs, 1.25x EXP
##  - 21+: 3x Shiny roll, 3 guaranteed max IVs, 1.50x EXP, unlocks Rare Route Spawns
##  - 31+: 4x Shiny roll, 4 guaranteed max IVs, 2.00x EXP

const RARE_COMBO_SPECIES: PackedStringArray = [
	"eevee", "riolu", "gible", "archaoplume", "gildodon", "chansey", "audino", "velorix",
]


static func get_combo_species() -> String:
	return GameState.catch_combo_species if GameState != null else ""


static func get_combo_count() -> int:
	return maxi(0, GameState.catch_combo_count) if GameState != null else 0


static func get_shiny_roll_multiplier(count_override: int = -1) -> int:
	var c: int = get_combo_count() if count_override < 0 else maxi(0, count_override)
	if c >= 31:
		return 4
	if c >= 21:
		return 3
	if c >= 11:
		return 2
	return 1


static func get_guaranteed_max_ivs(count_override: int = -1) -> int:
	var c: int = get_combo_count() if count_override < 0 else maxi(0, count_override)
	if c >= 31:
		return 4
	if c >= 21:
		return 3
	if c >= 11:
		return 2
	return 0


static func get_exp_multiplier(count_override: int = -1) -> float:
	var c: int = get_combo_count() if count_override < 0 else maxi(0, count_override)
	if c >= 31:
		return 2.0
	if c >= 21:
		return 1.5
	if c >= 11:
		return 1.25
	return 1.0


static func are_rare_spawns_unlocked(count_override: int = -1) -> bool:
	var c: int = get_combo_count() if count_override < 0 else maxi(0, count_override)
	return c >= 21


static func get_milestone_summary(count_override: int = -1) -> Dictionary:
	var c: int = get_combo_count() if count_override < 0 else maxi(0, count_override)
	return {
		"species_id": get_combo_species(),
		"count": c,
		"shiny_mult": get_shiny_roll_multiplier(c),
		"guaranteed_ivs": get_guaranteed_max_ivs(c),
		"exp_mult": get_exp_multiplier(c),
		"rare_spawns_unlocked": are_rare_spawns_unlocked(c),
	}


static func on_species_caught(species_id: String) -> Dictionary:
	if GameState == null:
		return {}
	var key := species_id.strip_edges().to_lower()
	if key.is_empty():
		return get_milestone_summary()
	var broke_prev := false
	if GameState.catch_combo_species == key:
		GameState.catch_combo_count += 1
	else:
		broke_prev = GameState.catch_combo_count > 0
		GameState.catch_combo_species = key
		GameState.catch_combo_count = 1
	GameState.catch_combo_changed.emit(GameState.catch_combo_species, GameState.catch_combo_count, broke_prev)
	return get_milestone_summary()


static func on_target_fled() -> void:
	if GameState == null:
		return
	if GameState.catch_combo_count > 0 or not GameState.catch_combo_species.is_empty():
		GameState.catch_combo_species = ""
		GameState.catch_combo_count = 0
		GameState.catch_combo_changed.emit("", 0, true)


static func reset_combo() -> void:
	on_target_fled()


static func apply_guaranteed_ivs(enc: Dictionary, min_max_ivs: int) -> int:
	if min_max_ivs <= 0:
		return 0
	var ivs: Dictionary = (enc.get("ivs", {}) as Dictionary).duplicate(true)
	var stat_keys: Array[String] = ["hp", "atk", "def", "sp_atk", "sp_def", "spd"]
	stat_keys.shuffle()
	var maxed: int = 0
	for sk in stat_keys:
		if int(ivs.get(sk, 0)) >= 31:
			maxed += 1
	for sk in stat_keys:
		if maxed >= min_max_ivs:
			break
		if int(ivs.get(sk, 0)) < 31:
			ivs[sk] = 31
			maxed += 1
	enc["ivs"] = ivs
	if GameState != null and GameState.has_method("_recalculate_member_stats"):
		GameState._recalculate_member_stats(enc)
		enc["hp"] = int(enc.get("max_hp", enc.get("hp", 20)))
	return maxed
