class_name BossAIProfile
extends RefCounted

## 3-Tier Tactical Combat AI Profile for Amber Epoch Real-Time Arenas.
##
## Tiers:
##   - WILD_INSTINCT   : Standard wild creatures & casual trainers (basic cooldown usage)
##   - WARDEN_TACTICAL : All 8 Elemental Wardens & Tower Floors 1–20
##                       (early weather/hazard setup, dodges telegraphed heavy moves,
##                        bench-swaps out of 2x/4x type disadvantages)
##   - SUPERBOSS_APEX  : Red, Cynthia, Ash, Steven, N, Blue, Lance & Tower Floors 21+ / Tycoons
##                       (reactive Perfect Parrying, optimal move-splicing combos,
##                        tactical swaps, and holds PRML for their final ace)

enum Tier {
	WILD_INSTINCT = 0,
	WARDEN_TACTICAL = 1,
	SUPERBOSS_APEX = 2,
}

const WARDEN_TRIAL_IDS: Array[String] = [
	"trial_01_taro",
	"trial_02_mirei",
	"trial_03_garrick",
	"trial_04_soren",
	"trial_05_yara",
	"trial_06_cael",
	"trial_07_orin",
	"trial_08_draka",
	"trial_taro",
	"trial_sola",
	"trial_maren",
	"trial_kael",
	"trial_vesper",
	"trial_orin",
	"trial_astrid",
	"trial_vance",
]

const SUPERBOSS_IDS: Array[String] = [
	"red",
	"cynthia",
	"ash",
	"steven",
	"n",
	"blue",
	"lance",
	"alder",
	"volo",
]

var tier: int = Tier.WILD_INSTINCT
var profile_id: String = "wild_instinct"
var think_min_sec: float = 0.62
var think_max_sec: float = 1.02
var dodge_heavy_chance: float = 0.18
var reactive_parry_chance: float = 0.0
var auto_guard_chance: float = 0.20
var prefers_early_setup: bool = false
var allows_tactical_swap: bool = false
var swap_weakness_threshold: float = 2.0
var uses_combo_splicing: bool = false
var saves_primal_for_ace: bool = false


static func create_for_tier(p_tier: int, p_id: String = "") -> BossAIProfile:
	var p := BossAIProfile.new()
	p.tier = p_tier
	match p_tier:
		Tier.WARDEN_TACTICAL:
			p.profile_id = p_id if not p_id.is_empty() else "warden_tactical"
			p.think_min_sec = 0.72
			p.think_max_sec = 1.15
			p.dodge_heavy_chance = 0.22
			p.reactive_parry_chance = 0.0
			p.auto_guard_chance = 0.16
			p.prefers_early_setup = true
			p.allows_tactical_swap = false
			p.swap_weakness_threshold = 2.0
			p.uses_combo_splicing = false
			p.saves_primal_for_ace = false
		Tier.SUPERBOSS_APEX:
			p.profile_id = p_id if not p_id.is_empty() else "superboss_apex"
			p.think_min_sec = 0.36
			p.think_max_sec = 0.62
			p.dodge_heavy_chance = 0.56
			p.reactive_parry_chance = 0.48
			p.auto_guard_chance = 0.38
			p.prefers_early_setup = true
			p.allows_tactical_swap = true
			p.swap_weakness_threshold = 2.0
			p.uses_combo_splicing = true
			p.saves_primal_for_ace = true
		_:
			p.profile_id = p_id if not p_id.is_empty() else "wild_instinct"
			p.think_min_sec = 1.25
			p.think_max_sec = 1.85
			p.dodge_heavy_chance = 0.05
			p.reactive_parry_chance = 0.0
			p.auto_guard_chance = 0.05
			p.prefers_early_setup = false
			p.allows_tactical_swap = false
			p.swap_weakness_threshold = 99.0
			p.uses_combo_splicing = false
			p.saves_primal_for_ace = false
	return p


static func _apply_difficulty_scaling(prof: BossAIProfile, battle_context: Dictionary) -> BossAIProfile:
	if prof == null:
		return null
	# Give the Champion access to swaps and ace timing while leaving more
	# reaction time than a postgame Tower opponent on the first challenge.
	if battle_context.get("league_seat", "") == "champion" and not DifficultyManager.is_hard_mode():
		prof.think_min_sec = 0.54
		prof.think_max_sec = 0.88
		prof.dodge_heavy_chance = 0.32
		prof.reactive_parry_chance = 0.16
		prof.auto_guard_chance = 0.24
	var d_prof := DifficultyManager.get_ai_tactical_profile(battle_context)
	var ddg_m := float(d_prof.get("dodge_reaction_mult", 1.0))
	var grd_m := float(d_prof.get("guard_reaction_mult", 1.0))
	var thk_m := float(d_prof.get("think_interval_mult", 1.0))
	prof.think_min_sec = clampf(prof.think_min_sec * thk_m, 0.20, 1.45)
	prof.think_max_sec = clampf(prof.think_max_sec * thk_m, prof.think_min_sec + 0.14, 1.95)
	prof.dodge_heavy_chance = clampf(prof.dodge_heavy_chance * ddg_m, 0.05, 0.88)
	prof.auto_guard_chance = clampf(prof.auto_guard_chance * grd_m, 0.05, 0.72)
	if DifficultyManager.is_hard_mode() and prof.tier >= Tier.WARDEN_TACTICAL:
		prof.allows_tactical_swap = true
		var parry_add := 0.18 if prof.tier == Tier.WARDEN_TACTICAL else 0.12
		prof.reactive_parry_chance = clampf(prof.reactive_parry_chance + parry_add, 0.0, 0.62)
	elif DifficultyManager.is_story_mode():
		prof.reactive_parry_chance *= 0.40
	return prof


static func resolve_for_context(battle_context: Dictionary) -> BossAIProfile:
	if battle_context.is_empty():
		return _apply_difficulty_scaling(create_for_tier(Tier.WILD_INSTINCT), battle_context)

	var explicit_tier := str(battle_context.get("ai_tier", "")).strip_edges().to_lower()
	if explicit_tier == "superboss_apex":
		return _apply_difficulty_scaling(create_for_tier(Tier.SUPERBOSS_APEX, str(battle_context.get("trainer_id", "superboss_apex"))), battle_context)
	if explicit_tier == "warden_tactical":
		return _apply_difficulty_scaling(create_for_tier(Tier.WARDEN_TACTICAL, str(battle_context.get("trainer_id", "warden_tactical"))), battle_context)
	if explicit_tier == "wild_instinct":
		return _apply_difficulty_scaling(create_for_tier(Tier.WILD_INSTINCT), battle_context)

	var sb_key := str(battle_context.get("superboss_id", battle_context.get("superboss_key", ""))).strip_edges().to_lower()
	var tr_id := str(battle_context.get("trainer_id", "")).strip_edges().to_lower()
	var tr_name := str(battle_context.get("trainer_name", "")).strip_edges().to_lower()

	# 1. Superbosses (Red, Cynthia, Ash, Steven, N, Blue, Lance) -> SUPERBOSS_APEX
	if bool(battle_context.get("is_superboss", false)) or SUPERBOSS_IDS.has(sb_key):
		return _apply_difficulty_scaling(create_for_tier(Tier.SUPERBOSS_APEX, "superboss_" + (sb_key if not sb_key.is_empty() else tr_id)), battle_context)
	for sid in SUPERBOSS_IDS:
		if tr_id == sid or tr_id == ("superboss_" + sid) or tr_id.ends_with("_" + sid):
			return _apply_difficulty_scaling(create_for_tier(Tier.SUPERBOSS_APEX, "superboss_" + sid), battle_context)
		if tr_name == sid or tr_name.begins_with("champion " + sid) or tr_name.begins_with("legend " + sid):
			return _apply_difficulty_scaling(create_for_tier(Tier.SUPERBOSS_APEX, "superboss_" + sid), battle_context)

	# 2. Battle Tower scaling: Floors 1-20 WARDEN_TACTICAL -> Floors 21+ / Tycoon SUPERBOSS_APEX
	if bool(battle_context.get("is_battle_tower", false)):
		var floor_num := int(battle_context.get("tower_round", 1))
		if floor_num >= 21 or bool(battle_context.get("is_tower_boss", false)):
			return _apply_difficulty_scaling(create_for_tier(Tier.SUPERBOSS_APEX, "tower_floor_%d_apex" % floor_num), battle_context)
		return _apply_difficulty_scaling(create_for_tier(Tier.WARDEN_TACTICAL, "tower_floor_%d_tactical" % floor_num), battle_context)

	# 3. All 8 Elemental Wardens -> WARDEN_TACTICAL
	var trial_id := str(battle_context.get("trial_id", "")).strip_edges().to_lower()
	if bool(battle_context.get("is_apex_trial", false)) or bool(battle_context.get("is_trial_boss", false)) or str(battle_context.get("battle_type", "")).to_lower() == "trial" or WARDEN_TRIAL_IDS.has(trial_id):
		return _apply_difficulty_scaling(create_for_tier(Tier.WARDEN_TACTICAL, "warden_" + (trial_id if not trial_id.is_empty() else tr_id)), battle_context)
	for wid in WARDEN_TRIAL_IDS:
		if tr_id.find(wid) >= 0:
			return _apply_difficulty_scaling(create_for_tier(Tier.WARDEN_TACTICAL, "warden_" + wid), battle_context)

	return _apply_difficulty_scaling(create_for_tier(Tier.WILD_INSTINCT), battle_context)


func get_tier_label() -> String:
	match tier:
		Tier.WARDEN_TACTICAL:
			return "WARDEN_TACTICAL"
		Tier.SUPERBOSS_APEX:
			return "SUPERBOSS_APEX"
		_:
			return "WILD_INSTINCT"


func score_move_tactical_bonus(
	actor: ArenaBattler,
	opp: ArenaBattler,
	mv: MoveVFXData,
	opp_fighter: BattleFighterNode,
	battle_elapsed_sec: float,
	current_weather: int
) -> float:
	if mv == null or actor == null:
		return 0.0
	var bonus: float = 0.0

	# Early weather / hazard / status setup priority for WARDEN_TACTICAL & SUPERBOSS_APEX
	if prefers_early_setup and battle_elapsed_sec <= 12.0:
		if mv.category == MoveVFXData.Category.STATUS:
			if mv.sets_weather > 0 and current_weather == 0:
				bonus += 62.0
			elif not mv.sets_hazard.strip_edges().is_empty():
				bonus += 58.0
			elif ArenaBattler.is_stat_boost_move(mv) and actor.pb_stat_boost_uses_this_switch == 0:
				bonus += 32.0

	# SUPERBOSS_APEX move-splicing combo logic: punish staggered/recovering foes with heavy STAB or super-effective finishers
	if uses_combo_splicing and is_instance_valid(opp):
		var opp_vulnerable := is_instance_valid(opp_fighter) and opp_fighter.fighter_state in [
			BattleFighterNode.FighterState.STAGGERED,
			BattleFighterNode.FighterState.RECOVERY,
			BattleFighterNode.FighterState.SLEEPING,
		]
		if mv.category != MoveVFXData.Category.STATUS:
			var eff_type_boss := actor.get_effective_move_type(mv)
			var eff := actor.get_type_effectiveness(eff_type_boss, opp, mv.move_id)
			var is_stab := actor.has_type(eff_type_boss)
			if eff >= 2.0:
				bonus += 28.0 if opp_vulnerable else 16.0
			if is_stab and mv.power >= 80 and opp_vulnerable:
				bonus += 24.0
			elif not opp_vulnerable and mv.power > 0 and mv.power <= 65 and mv.cooldown <= 2.6:
				# Fast poke/opener to bait cooldowns and keep tempo pressure up
				bonus += 12.0
	return bonus


func should_dodge_incoming_attack(atk: Dictionary, actor: ArenaBattler) -> bool:
	if bool(atk.get("undodgeable", false)):
		return false
	var mv: MoveVFXData = atk.get("move") as MoveVFXData
	var is_heavy := (
		bool(atk.get("is_spread", false))
		or str(atk.get("kind", "")) == "beam"
		or (mv != null and mv.power >= 75)
	)
	var raw_spd_dodge := actor.get_pb_ranked_auto_dodge_chance() if actor != null else 0.12
	var eff_chance: float
	if tier == Tier.WILD_INSTINCT:
		# Wilds & casual trainers should NEVER input-read/dodge 30-55% of player attacks!
		eff_chance = minf(raw_spd_dodge * 0.22, dodge_heavy_chance)
	elif tier == Tier.WARDEN_TACTICAL:
		eff_chance = minf(raw_spd_dodge * 0.42, dodge_heavy_chance) if not is_heavy else dodge_heavy_chance
	else:
		eff_chance = maxf(raw_spd_dodge * 0.70, dodge_heavy_chance) if is_heavy else minf(raw_spd_dodge * 0.70, 0.36)
	# On Story & Standard (non-Superboss), don't let enemies constantly dodge the player's earned Super-Effective counters!
	if tier < Tier.SUPERBOSS_APEX and not DifficultyManager.is_hard_mode() and mv != null and actor != null:
		var src_f: BattleFighterNode = atk.get("attacker") as BattleFighterNode
		if is_instance_valid(src_f) and is_instance_valid(src_f.battler):
			var eff := src_f.battler.get_type_effectiveness(src_f.battler.get_effective_move_type(mv), actor, mv.move_id)
			if eff >= 2.0:
				eff_chance *= 0.45
	return randf() < clampf(eff_chance, 0.0, 0.75)


func should_reactive_parry(atk: Dictionary) -> bool:
	if reactive_parry_chance <= 0.0:
		return false
	var mv: MoveVFXData = atk.get("move") as MoveVFXData
	if mv != null and mv.category == MoveVFXData.Category.STATUS:
		return false
	return randf() < reactive_parry_chance


func should_trigger_primal(enemy_battler: ArenaBattler, remaining_bench_count: int) -> bool:
	if enemy_battler == null or enemy_battler.is_primal_awakened:
		return false
	if enemy_battler.primal_charge < 100.0:
		return false
	if saves_primal_for_ace:
		# SUPERBOSS_APEX saves PRML specifically for their final ace creature!
		if remaining_bench_count > 0:
			return false
		var hp_pct := float(enemy_battler.hp) / float(maxi(1, enemy_battler.max_hp))
		return hp_pct <= 0.75
	return true


func evaluate_tactical_bench_swap(
	active_battler: ArenaBattler,
	player_battler: ArenaBattler,
	roster: Array[Dictionary],
	active_roster_index: int
) -> int:
	if not allows_tactical_swap or active_battler == null or player_battler == null or roster.size() <= 1:
		return -1
	# Check if active enemy is facing a 2x/4x type disadvantage from the player's STAB / moves
	var worst_threat := _compute_max_incoming_effectiveness(player_battler, active_battler.types)
	if worst_threat < swap_weakness_threshold:
		return -1

	var best_idx := -1
	var best_score := -999.0
	for i in range(roster.size()):
		if i == active_roster_index:
			continue
		var cand: Dictionary = roster[i]
		if int(cand.get("hp", 0)) <= 0:
			continue
		var c_sp := str(cand.get("species_id", "")).strip_edges().to_lower()
		var c_types: Array[String] = []
		if cand.has("types") and cand["types"] is Array:
			for t in (cand["types"] as Array):
				c_types.append(str(t))
		elif GameState != null and GameState.SPECIES_BASE_DATA.has(c_sp):
			var sp_meta: Dictionary = GameState.SPECIES_BASE_DATA[c_sp] as Dictionary
			for t in (sp_meta.get("types", ["Normal"]) as Array):
				c_types.append(str(t))
		if c_types.is_empty():
			c_types = ["Normal"]
		var incoming := _compute_max_incoming_effectiveness(player_battler, c_types)
		if incoming >= worst_threat:
			continue
		var hp_frac := float(int(cand.get("hp", 1))) / float(maxi(1, int(cand.get("max_hp", 1))))
		var score := (worst_threat - incoming) * 40.0 + hp_frac * 20.0
		if score > best_score:
			best_score = score
			best_idx = i
	return best_idx


func _compute_max_incoming_effectiveness(attacker: ArenaBattler, defender_types: Array[String]) -> float:
	var worst := 1.0
	for t in attacker.types:
		worst = maxf(worst, attacker.get_type_effectiveness(t, defender_types))
	for mv in attacker.moves:
		if mv != null and mv.category != MoveVFXData.Category.STATUS and mv.power > 0:
			worst = maxf(worst, attacker.get_type_effectiveness(mv.element_type, defender_types))
	return worst
