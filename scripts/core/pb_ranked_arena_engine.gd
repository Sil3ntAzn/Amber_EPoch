class_name PBRankedArenaEngine
extends Node

## Complete 1:1 PB Ranked (pbranked.com) Real-Time 1v1 (Singles) & 2v2 (Doubles) Combat Engine.
## Drives CharacterBody3D BattleFighterNode state machines (IDLE_MOVE, WINDUP, ACTIVE_ATTACK,
## RECOVERY, DODGING, STAGGERED, SLEEPING, FAINTED), strict anti-spam queueing
## (honoring TrainerSettings.dont_queue_presses), power-scaled cooldowns, CLOSE/MID/LONG reach
## gating, Auto / Auto-No-Atk / Manual control modes with instant manual move override,
## Speed-governed movement & Auto-dodge (Speed / 260), traveling projectiles, sustained multi-tick
## beams, close lunges, wide Doubles Spread AoE (0.75x scaling), Double Team physical decoys,
## Beam-vs-Beam & Lunge-vs-Lunge Clashes, strictly move-based Protection & Screens (Protect,
## Detect, Spiky Shield, Endure, Reflect, Light Screen), Utility Caps (Heal 30% x2, Boost
## x2/switch-in, Protect 7s -> 10s -> 13s), PB Ranked Statuses & 18s Weather, and Sudden Death (up to 4.0x).

enum BattleFormat {
	SINGLES_1V1 = BattleConfig.BattleFormat.SINGLES_1V1,
	DOUBLES_2V2 = BattleConfig.BattleFormat.DOUBLES_2V2,
	STORY_TRIO_BOSS_1V3 = BattleConfig.BattleFormat.STORY_TRIO_BOSS_1V3,
}

enum ControlMode {
	AUTO,
	MANUAL,
}

signal move_launched(is_player: bool, move_data: MoveVFXData, attack_kind: String, origin_xz: Vector2, dir_xz: Vector2)
signal fighter_move_launched(fighter: BattleFighterNode, move_data: MoveVFXData, attack_kind: String, origin_xz: Vector2, dir_xz: Vector2)
signal attack_landed(attacker_is_player: bool, move_data: MoveVFXData, result: Dictionary, impact_xz: Vector2, was_shielded: bool)
signal fighter_attack_landed(attacker: BattleFighterNode, defender: BattleFighterNode, move_data: MoveVFXData, result: Dictionary, impact_xz: Vector2, was_shielded: bool)
signal attack_missed(attacker_is_player: bool, move_data: MoveVFXData, pos_xz: Vector2, reason: String)
signal decoy_intercepted(is_player_decoy: bool, pos_xz: Vector2, move_data: MoveVFXData)
signal beam_clash_started(clash_xz: Vector2, player_power: float, enemy_power: float)
signal beam_clash_resolved(winner_is_player: bool, clash_xz: Vector2)
signal lunge_clash_triggered(clash_xz: Vector2)
signal dodge_triggered(is_player: bool, dir_xz: Vector2)
signal dodge_triggered_ex(is_player: bool, dir_xz: Vector2, is_fatigued: bool)
signal guard_state_changed(is_player: bool, is_active: bool)
signal perfect_guard_triggered(is_player: bool)
signal fighter_perfect_guard_triggered(attacker: BattleFighterNode, defender: BattleFighterNode)
signal guard_break_triggered(is_player: bool, pos_xz: Vector2)
signal whiff_counter_hit_triggered(is_player: bool, pos_xz: Vector2, damage: int)
signal heavy_telegraph_started(fighter: BattleFighterNode, move_data: MoveVFXData, attack_kind: String, origin_xz: Vector2, aim_dir: Vector2, target_xz: Vector2, windup_sec: float, is_unblockable: bool)
signal tag_in_momentum_triggered(fighter: BattleFighterNode, is_advantage: bool, primal_gain: float, cd_refund_pct: float)
signal focus_slot_changed(slot_index: int)
signal target_slot_changed(slot_index: int)
signal sudden_death_started
signal sudden_death_hazard_pulse(pos_xz: Vector2, damage: int, element_type: String)
signal ai_tactical_swap_requested(target_roster_index: int, reason: String)
signal match_timeout_resolved(player_won: bool, player_hp_pct: float, enemy_hp_pct: float)
signal control_mode_changed(mode: int, auto_attacks: bool)
signal log_event(message: String)

const ARENA_HALF_X_SINGLES: float = 15.6
const ARENA_HALF_Z_SINGLES: float = 8.40
const ARENA_HALF_X_DOUBLES: float = 17.6
const ARENA_HALF_Z_DOUBLES: float = 10.20
const GUARD_WINDOW_SEC: float = 0.50
const PARRY_COOLDOWN: float = 3.50
const PARRY_PERFECT_COOLDOWN: float = 1.50
const GUARD_WHIFF_COOLDOWN_SEC: float = PARRY_COOLDOWN
const PERFECT_PARRY_WINDOW: float = 0.18
const PERFECT_PARRY_WINDOW_SEC: float = PERFECT_PARRY_WINDOW
const PARRY_WHIFF_RECOVERY: float = 0.45
const PARRY_WHIFF_COUNTER_MULT: float = 1.15
const PARRY_ATTACKER_STAGGER_SEC: float = 0.60
const PARRY_STAGGER_IMMUNE_SEC: float = 6.00
const PARRY_COOLDOWN_REFUND_PCT: float = 0.20
const GUARD_STRAIN_MAX: float = 100.0
const GUARD_STRAIN_DECAY_DELAY_SEC: float = 3.00
const GUARD_STRAIN_DECAY_PER_SEC: float = 28.0
const GUARD_BREAK_STAGGER_SEC: float = 1.00
const SUDDEN_DEATH_CLOCK_SEC: float = 30.0
const SUDDEN_DEATH_MIN_MULT: float = 1.50
const SUDDEN_DEATH_HAZARD_INTERVAL_SEC: float = 5.50
const DODGE_COOLDOWN: float = 4.00
const DODGE_COOLDOWN_SEC: float = DODGE_COOLDOWN
const DODGE_MAX_CHARGES: int = 2
const DODGE_CHARGE_RECHARGE_SEC: float = 4.50
const DODGE_IFRAMES: float = 0.22
const DODGE_IFRAME_SEC: float = DODGE_IFRAMES
const DODGE_ENDLAG: float = 0.20
const DODGE_FATIGUE_WINDOW_SEC: float = 3.00
const DODGE_FATIGUE_IFRAME_MULT: float = 0.50
const DODGE_FATIGUE_DIST_MULT: float = 0.70
const DODGE_DASH_SPEED: float = 8.8
const SWITCH_COOLDOWN_SEC: float = 2.50
const ENEMY_ATTACK_GRACE_SEC: float = 2.00
const HIT_RADIUS_M: float = 0.72
const BEAM_CLASH_RADIUS_M: float = 1.35
const BEAM_CLASH_DURATION_SEC: float = 0.80
const LUNGE_CLASH_RADIUS_M: float = 1.45
const DEFAULT_MATCH_DURATION_SEC: float = 240.0
const MATCH_DURATION_3V3_SEC: float = 240.0
const MATCH_DURATION_6V6_SEC: float = 420.0
const MATCH_DURATION_WILD_SEC: float = 600.0
const DECOY_DURATION_SEC: float = 8.0
const DECOY_RADIUS_M: float = 0.68
const MAX_DECOYS_PER_FIGHTER: int = 3

var battle_format: int = BattleFormat.SINGLES_1V1
var control_mode: int = ControlMode.AUTO
# The encounter owns this gate. Disabling an assist alone must still allow manual orders.
var exchange_locked := false:
	set(value):
		exchange_locked = value
		if value:
			for f in get_all_fighters():
				if is_instance_valid(f):
					f.queued_move = null

var auto_attacks_enabled: bool = false
var auto_guard_enabled: bool = false
var is_wild_relaxed_timer: bool = false

var player_fighters: Array[BattleFighterNode] = []
var enemy_fighters: Array[BattleFighterNode] = []
var focused_player_slot: int = 0
var targeted_enemy_slot: int = 0
var manual_target_locked: bool = false
var trio_boss_ai: TrioBossAIController = null
var triple_boss_controller: TripleFusionBossController = null
var _trio_anim_time: float = 0.0
var _auto_assist_steer_timer: float = 0.0

var match_duration_sec: float = DEFAULT_MATCH_DURATION_SEC
var match_time_left: float = DEFAULT_MATCH_DURATION_SEC
var is_sudden_death: bool = false
var sudden_death_multiplier: float = 1.0
var enemy_ai_profile: BossAIProfile = BossAIProfile.new()
var enemy_roster_ref: Array[Dictionary] = []
var active_enemy_roster_index: int = 0
var _battle_elapsed_sec: float = 0.0
var _enemy_swap_cd: float = 0.0
var _sudden_death_hazard_cd: float = 0.0
var battle_active: bool = false
var timeout_triggered: bool = false

# Active physical attacks (projectiles, sustained multi-tick beams, lunges, spread AoE),
# mid-air beam clashes, and Double Team physical pixel decoys
var active_attacks: Array[Dictionary] = []
var active_beam_clash: Dictionary = {}
var active_decoys: Array[Dictionary] = []

var _next_attack_uid: int = 1
# A forced replacement cannot inherit a blow ordered against the fainted partner.
# Voluntary tactical switches retain their existing short window of protection.
var _first_valid_attack: Dictionary = {}
var _next_decoy_uid: int = 1
var _ai_strafe_timer: float = 1.6
var _internal_fighters_holder: Node3D = null

# ==============================================================================
# Backwards-Compatible Single-Fighter Property Aliases (delegate to Focused/Targeted Slots)
# ==============================================================================

var player_battler: ArenaBattler:
	get:
		var f := get_focused_player_fighter()
		return f.battler if is_instance_valid(f) else null
	set(v):
		var f := get_focused_player_fighter()
		if is_instance_valid(f):
			f.battler = v

var enemy_battler: ArenaBattler:
	get:
		var f := get_targeted_enemy_fighter()
		return f.battler if is_instance_valid(f) else null
	set(v):
		var f := get_targeted_enemy_fighter()
		if is_instance_valid(f):
			f.battler = v

var player_pos: Vector2:
	get:
		var f := get_focused_player_fighter()
		return f.arena_pos_xz if is_instance_valid(f) else Vector2(-3.45, 0.35)
	set(v):
		var f := get_focused_player_fighter()
		if is_instance_valid(f):
			f.sync_pos_from_xz(v)

var enemy_pos: Vector2:
	get:
		var f := get_targeted_enemy_fighter()
		return f.arena_pos_xz if is_instance_valid(f) else Vector2(3.45, -0.35)
	set(v):
		var f := get_targeted_enemy_fighter()
		if is_instance_valid(f):
			f.sync_pos_from_xz(v)

var player_vel: Vector2:
	get:
		var f := get_focused_player_fighter()
		return f.arena_vel_xz if is_instance_valid(f) else Vector2.ZERO
	set(v):
		var f := get_focused_player_fighter()
		if is_instance_valid(f):
			f.arena_vel_xz = v

var enemy_vel: Vector2:
	get:
		var f := get_targeted_enemy_fighter()
		return f.arena_vel_xz if is_instance_valid(f) else Vector2.ZERO
	set(v):
		var f := get_targeted_enemy_fighter()
		if is_instance_valid(f):
			f.arena_vel_xz = v

var player_facing: Vector2:
	get:
		var f := get_focused_player_fighter()
		return f.facing_xz if is_instance_valid(f) else Vector2.RIGHT
	set(v):
		var f := get_focused_player_fighter()
		if is_instance_valid(f):
			f.facing_xz = v

var enemy_facing: Vector2:
	get:
		var f := get_targeted_enemy_fighter()
		return f.facing_xz if is_instance_valid(f) else Vector2.LEFT
	set(v):
		var f := get_targeted_enemy_fighter()
		if is_instance_valid(f):
			f.facing_xz = v

var player_action_lock: float:
	get:
		var f := get_focused_player_fighter()
		return f.get_action_lock_remaining() if is_instance_valid(f) else 0.0
	set(v):
		var f := get_focused_player_fighter()
		if is_instance_valid(f):
			f.state_timer = maxf(0.0, v)
			if v <= 0.0 and f.is_in_attack_phase():
				f.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE)

var enemy_action_lock: float:
	get:
		var f := get_targeted_enemy_fighter()
		return f.get_action_lock_remaining() if is_instance_valid(f) else 0.0
	set(v):
		var f := get_targeted_enemy_fighter()
		if is_instance_valid(f):
			f.state_timer = maxf(0.0, v)
			if v <= 0.0 and f.is_in_attack_phase():
				f.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE)

var queued_player_move: MoveVFXData:
	get:
		var f := get_focused_player_fighter()
		return f.queued_move if is_instance_valid(f) else null
	set(v):
		var f := get_focused_player_fighter()
		if is_instance_valid(f):
			f.queued_move = v

var queued_enemy_move: MoveVFXData:
	get:
		var f := get_targeted_enemy_fighter()
		return f.queued_move if is_instance_valid(f) else null
	set(v):
		var f := get_targeted_enemy_fighter()
		if is_instance_valid(f):
			f.queued_move = v

var player_dodge_cd: float:
	get:
		var f := get_focused_player_fighter()
		return f.dodge_cd if is_instance_valid(f) else 0.0
	set(v):
		var f := get_focused_player_fighter()
		if is_instance_valid(f):
			f.dodge_cd = maxf(0.0, v)

var enemy_dodge_cd: float:
	get:
		var f := get_targeted_enemy_fighter()
		return f.dodge_cd if is_instance_valid(f) else 0.0
	set(v):
		var f := get_targeted_enemy_fighter()
		if is_instance_valid(f):
			f.dodge_cd = maxf(0.0, v)

var player_dodge_iframe: float:
	get:
		var f := get_focused_player_fighter()
		return f.dodge_iframe if is_instance_valid(f) else 0.0
	set(v):
		var f := get_focused_player_fighter()
		if is_instance_valid(f):
			f.dodge_iframe = maxf(0.0, v)

var enemy_dodge_iframe: float:
	get:
		var f := get_targeted_enemy_fighter()
		return f.dodge_iframe if is_instance_valid(f) else 0.0
	set(v):
		var f := get_targeted_enemy_fighter()
		if is_instance_valid(f):
			f.dodge_iframe = maxf(0.0, v)

var player_guard_timer: float:
	get:
		var f := get_focused_player_fighter()
		return f.guard_timer if is_instance_valid(f) else 0.0
	set(v):
		var f := get_focused_player_fighter()
		if is_instance_valid(f):
			f.guard_timer = maxf(0.0, v)

var enemy_guard_timer: float:
	get:
		var f := get_targeted_enemy_fighter()
		return f.guard_timer if is_instance_valid(f) else 0.0
	set(v):
		var f := get_targeted_enemy_fighter()
		if is_instance_valid(f):
			f.guard_timer = maxf(0.0, v)

var player_guard_cd: float:
	get:
		var f := get_focused_player_fighter()
		return f.guard_cd if is_instance_valid(f) else 0.0
	set(v):
		var f := get_focused_player_fighter()
		if is_instance_valid(f):
			f.guard_cd = maxf(0.0, v)

var enemy_guard_cd: float:
	get:
		var f := get_targeted_enemy_fighter()
		return f.guard_cd if is_instance_valid(f) else 0.0
	set(v):
		var f := get_targeted_enemy_fighter()
		if is_instance_valid(f):
			f.guard_cd = maxf(0.0, v)


# ==============================================================================
# Match Setup & Format Management
# ==============================================================================

static func resolve_match_duration(team_size: int, is_wild: bool) -> float:
	if is_wild:
		return MATCH_DURATION_WILD_SEC
	return MATCH_DURATION_6V6_SEC if team_size >= 4 else MATCH_DURATION_3V3_SEC


func get_sudden_death_multiplier() -> float:
	if is_wild_relaxed_timer and not is_sudden_death:
		return 1.0
	var sd_threshold := minf(SUDDEN_DEATH_CLOCK_SEC, match_duration_sec * 0.25)
	if sd_threshold <= 0.01 or (match_time_left > sd_threshold and not is_sudden_death):
		return 1.0
	var sd_progress := clampf(1.0 - (match_time_left / sd_threshold), 0.0, 1.0)
	return lerpf(SUDDEN_DEATH_MIN_MULT, 2.5, sd_progress)


func get_arena_half_x() -> float:
	return ARENA_HALF_X_DOUBLES if is_multi_enemy_format() else ARENA_HALF_X_SINGLES


func get_arena_half_z() -> float:
	return ARENA_HALF_Z_DOUBLES if is_multi_enemy_format() else ARENA_HALF_Z_SINGLES


func is_doubles() -> bool:
	return battle_format == BattleFormat.DOUBLES_2V2


func is_story_trio_boss() -> bool:
	return battle_format == BattleFormat.STORY_TRIO_BOSS_1V3


func is_multi_enemy_format() -> bool:
	return battle_format == BattleFormat.DOUBLES_2V2 or battle_format == BattleFormat.STORY_TRIO_BOSS_1V3


func get_focused_player_fighter() -> BattleFighterNode:
	if player_fighters.is_empty():
		return null
	if focused_player_slot >= 0 and focused_player_slot < player_fighters.size() and is_instance_valid(player_fighters[focused_player_slot]):
		return player_fighters[focused_player_slot]
	return player_fighters[0]


func get_targeted_enemy_fighter() -> BattleFighterNode:
	if enemy_fighters.is_empty():
		return null
	if targeted_enemy_slot >= 0 and targeted_enemy_slot < enemy_fighters.size() and is_instance_valid(enemy_fighters[targeted_enemy_slot]):
		return enemy_fighters[targeted_enemy_slot]
	return enemy_fighters[0]


func get_all_fighters() -> Array[BattleFighterNode]:
	var all: Array[BattleFighterNode] = []
	for pf in player_fighters:
		if is_instance_valid(pf):
			all.append(pf)
	for ef in enemy_fighters:
		if is_instance_valid(ef):
			all.append(ef)
	return all


func setup_match(p_battler: ArenaBattler, e_battler: ArenaBattler, duration_sec: float = DEFAULT_MATCH_DURATION_SEC) -> void:
	var p_arr: Array[ArenaBattler] = []
	var e_arr: Array[ArenaBattler] = []
	if is_instance_valid(p_battler):
		p_arr.append(p_battler)
	if is_instance_valid(e_battler):
		e_arr.append(e_battler)
	var existing_p: Array[BattleFighterNode] = []
	var existing_e: Array[BattleFighterNode] = []
	if not player_fighters.is_empty() and is_instance_valid(player_fighters[0]):
		existing_p.append(player_fighters[0])
	if not enemy_fighters.is_empty() and is_instance_valid(enemy_fighters[0]):
		existing_e.append(enemy_fighters[0])
	setup_format_match(p_arr, e_arr, BattleFormat.SINGLES_1V1, duration_sec, existing_p, existing_e, false)


func setup_format_match(
	p_battlers: Array[ArenaBattler],
	e_battlers: Array[ArenaBattler],
	format: int = BattleFormat.SINGLES_1V1,
	duration_sec: float = DEFAULT_MATCH_DURATION_SEC,
	external_p_fighters: Array[BattleFighterNode] = [],
	external_e_fighters: Array[BattleFighterNode] = [],
	wild_relaxed: bool = false
) -> void:
	exchange_locked = false
	_first_valid_attack.clear()
	if format == BattleFormat.STORY_TRIO_BOSS_1V3 and p_battlers.size() >= 1 and e_battlers.size() >= 3:
		battle_format = BattleFormat.STORY_TRIO_BOSS_1V3
	elif format == BattleFormat.DOUBLES_2V2 and p_battlers.size() >= 2 and e_battlers.size() >= 2:
		battle_format = BattleFormat.DOUBLES_2V2
	else:
		battle_format = BattleFormat.SINGLES_1V1
	is_wild_relaxed_timer = wild_relaxed
	match_duration_sec = maxf(10.0, duration_sec)
	match_time_left = match_duration_sec
	is_sudden_death = false
	sudden_death_multiplier = 1.0
	_battle_elapsed_sec = 0.0
	_enemy_swap_cd = 3.5
	_sudden_death_hazard_cd = 2.0
	timeout_triggered = false
	manual_target_locked = false
	_trio_anim_time = 0.0
	_auto_assist_steer_timer = 0.0

	# Sync user defaults from TrainerSettings
	if TrainerSettings != null:
		auto_attacks_enabled = TrainerSettings.auto_attacks_enabled
		auto_guard_enabled = TrainerSettings.auto_guard_enabled
		control_mode = ControlMode.MANUAL if TrainerSettings.start_in_manual else ControlMode.AUTO

	var p_slots: int = 2 if battle_format == BattleFormat.DOUBLES_2V2 else 1
	var e_slots: int = 3 if battle_format == BattleFormat.STORY_TRIO_BOSS_1V3 else (2 if battle_format == BattleFormat.DOUBLES_2V2 else 1)
	player_fighters.clear()
	enemy_fighters.clear()

	var p_spawns: Array[Vector2] = []
	var e_spawns: Array[Vector2] = []
	if battle_format == BattleFormat.STORY_TRIO_BOSS_1V3:
		trio_boss_ai = TrioBossAIController.new()
		trio_boss_ai.reset()
		p_spawns = [Vector2(-4.85, 0.20)]
		var bc := trio_boss_ai.unified_boss_center_xz
		e_spawns = [
			bc + TrioBossAIController.get_unified_part_offset_xz(0),
			bc + TrioBossAIController.get_unified_part_offset_xz(1),
			bc + TrioBossAIController.get_unified_part_offset_xz(2),
		]
	elif battle_format == BattleFormat.DOUBLES_2V2:
		p_spawns = [Vector2(-4.85, -2.35), Vector2(-3.90, 2.35)]
		e_spawns = [Vector2(4.15, -2.35), Vector2(4.85, 2.35)]
		trio_boss_ai = null
	else:
		p_spawns = [Vector2(-4.40, 0.35)]
		e_spawns = [Vector2(4.40, -0.35)]
		trio_boss_ai = null

	var is_doubles_mode := (battle_format == BattleFormat.DOUBLES_2V2)
	for si in range(p_slots):
		var pf: BattleFighterNode = external_p_fighters[si] if (si < external_p_fighters.size() and is_instance_valid(external_p_fighters[si])) else _make_internal_fighter(0, si)
		pf.side = 0
		pf.slot_index = si
		if si < p_battlers.size() and is_instance_valid(p_battlers[si]):
			pf.bind_battler(p_battlers[si], p_battlers[si].party_index, si)
		pf.reset_for_match(p_spawns[si])
		pf.configure_unified_trio_part(false)
		pf.configure_doubles_hp_anchor(is_doubles_mode, is_doubles_mode and si == 1)
		player_fighters.append(pf)

	var is_trio_mode := (battle_format == BattleFormat.STORY_TRIO_BOSS_1V3)
	for si in range(e_slots):
		var ef: BattleFighterNode = external_e_fighters[si] if (si < external_e_fighters.size() and is_instance_valid(external_e_fighters[si])) else _make_internal_fighter(1, si)
		ef.side = 1
		ef.slot_index = si
		if si < e_battlers.size() and is_instance_valid(e_battlers[si]):
			ef.bind_battler(e_battlers[si], -1, si)
		ef.reset_for_match(e_spawns[si])
		ef.configure_unified_trio_part(is_trio_mode, si, TrioBossAIController.get_unified_part_y_lift(si) if is_trio_mode else 0.0)
		ef.configure_doubles_hp_anchor(is_doubles_mode, is_doubles_mode and si == 1)
		enemy_fighters.append(ef)

	focused_player_slot = 0
	targeted_enemy_slot = 1 if battle_format == BattleFormat.STORY_TRIO_BOSS_1V3 else 0
	active_attacks.clear()
	active_beam_clash.clear()
	active_decoys.clear()
	apply_enemy_attack_grace(ENEMY_ATTACK_GRACE_SEC)
	battle_active = true
	control_mode_changed.emit(control_mode, auto_attacks_enabled)


func apply_enemy_attack_grace(duration_sec: float = ENEMY_ATTACK_GRACE_SEC) -> void:
	## Gives the player a fair breathing window at battle start and after any switch-in
	## so opposing Pokémon never insta-hit before the player can react!
	var grace: float = maxf(0.0, duration_sec)
	for ef in enemy_fighters:
		if is_instance_valid(ef):
			ef.ai_think_timer = maxf(ef.ai_think_timer, grace)


func _make_internal_fighter(p_side: int, p_slot: int) -> BattleFighterNode:
	if not is_instance_valid(_internal_fighters_holder):
		_internal_fighters_holder = Node3D.new()
		_internal_fighters_holder.name = "InternalFightersHolder"
		add_child(_internal_fighters_holder)
	var f := BattleFighterNode.new(p_side, p_slot)
	f.name = "%sFighter_%d" % ["Player" if p_side == 0 else "Enemy", p_slot]
	_internal_fighters_holder.add_child(f)
	return f


func set_control_mode(mode: int) -> void:
	control_mode = ControlMode.MANUAL if mode == ControlMode.MANUAL else ControlMode.AUTO
	control_mode_changed.emit(control_mode, auto_attacks_enabled)


func toggle_control_mode() -> int:
	set_control_mode(ControlMode.MANUAL if control_mode == ControlMode.AUTO else ControlMode.AUTO)
	return control_mode


func set_auto_attacks_enabled(enabled: bool) -> void:
	auto_attacks_enabled = enabled
	if TrainerSettings != null:
		TrainerSettings.set_auto_attacks_enabled(enabled, false)
	control_mode_changed.emit(control_mode, auto_attacks_enabled)


func toggle_auto_attacks() -> bool:
	set_auto_attacks_enabled(not auto_attacks_enabled)
	return auto_attacks_enabled


func set_auto_guard_enabled(enabled: bool) -> void:
	auto_guard_enabled = enabled
	if TrainerSettings != null:
		TrainerSettings.set_auto_guard_enabled(enabled, false)
	control_mode_changed.emit(control_mode, auto_attacks_enabled)


func toggle_auto_guard() -> bool:
	set_auto_guard_enabled(not auto_guard_enabled)
	return auto_guard_enabled


# ==============================================================================
# 2v2 Partner Focus Swap (Q / Click / LB) & Target Lock (E / Click / RB)
# ==============================================================================

func swap_player_focus(target_slot: int = -1) -> int:
	if player_fighters.size() <= 1:
		return focused_player_slot
	var next_slot: int = target_slot
	if next_slot < 0 or next_slot >= player_fighters.size():
		next_slot = (focused_player_slot + 1) % player_fighters.size()
	if not is_instance_valid(player_fighters[next_slot]) or not player_fighters[next_slot].is_alive():
		return focused_player_slot
	if next_slot != focused_player_slot:
		focused_player_slot = next_slot
		focus_slot_changed.emit(focused_player_slot)
	return focused_player_slot


func cycle_enemy_target(target_slot: int = -1) -> int:
	if enemy_fighters.size() <= 1:
		return targeted_enemy_slot
	var next_slot: int = -1
	if target_slot >= 0 and target_slot < enemy_fighters.size():
		if is_instance_valid(enemy_fighters[target_slot]) and enemy_fighters[target_slot].is_alive():
			next_slot = target_slot
	else:
		for step_i in range(1, enemy_fighters.size() + 1):
			var cand := (targeted_enemy_slot + step_i) % enemy_fighters.size()
			if is_instance_valid(enemy_fighters[cand]) and enemy_fighters[cand].is_alive():
				next_slot = cand
				break
	if next_slot < 0:
		return targeted_enemy_slot
	manual_target_locked = true
	if next_slot != targeted_enemy_slot:
		targeted_enemy_slot = next_slot
		target_slot_changed.emit(targeted_enemy_slot)
	return targeted_enemy_slot


func _ensure_valid_focus_and_target() -> void:
	var cur_p := get_focused_player_fighter()
	if cur_p == null or not cur_p.is_alive():
		for i in range(player_fighters.size()):
			if is_instance_valid(player_fighters[i]) and player_fighters[i].is_alive():
				focused_player_slot = i
				focus_slot_changed.emit(focused_player_slot)
				break
	var cur_e := get_targeted_enemy_fighter()
	if cur_e == null or not cur_e.is_alive():
		manual_target_locked = false
		var p_ref := get_focused_player_fighter()
		var best_idx: int = -1
		var best_dist: float = INF
		for i in range(enemy_fighters.size()):
			var ef := enemy_fighters[i]
			if is_instance_valid(ef) and ef.is_alive():
				var d := p_ref.arena_pos_xz.distance_to(ef.arena_pos_xz) if is_instance_valid(p_ref) else float(i)
				if d < best_dist:
					best_dist = d
					best_idx = i
		if best_idx >= 0:
			targeted_enemy_slot = best_idx
			target_slot_changed.emit(targeted_enemy_slot)


func notify_slot_fainted(is_player_side: bool, slot: int) -> void:
	var side := player_fighters if is_player_side else enemy_fighters
	if slot >= 0 and slot < side.size() and is_instance_valid(side[slot]):
		_first_valid_attack[side[slot].get_instance_id()] = _next_attack_uid


func _can_receive_cast(fighter: BattleFighterNode, uid: int) -> bool:
	return uid < 0 or uid >= int(_first_valid_attack.get(fighter.get_instance_id(), 0))


func _get_opponents_for(fighter: BattleFighterNode, uid: int = -1) -> Array[BattleFighterNode]:
	var src_list: Array[BattleFighterNode] = enemy_fighters if fighter.is_player() else player_fighters
	var out: Array[BattleFighterNode] = []
	for opp in src_list:
		if is_instance_valid(opp) and opp.is_alive() and _can_receive_cast(opp, uid):
			out.append(opp)
	return out


func _get_primary_target_for(fighter: BattleFighterNode) -> BattleFighterNode:
	if fighter == null:
		return null
	if fighter.is_player() and fighter.slot_index == focused_player_slot and manual_target_locked:
		var locked := get_targeted_enemy_fighter()
		if is_instance_valid(locked) and locked.is_alive():
			return locked
	var opps := _get_opponents_for(fighter)
	if opps.is_empty():
		return null
	var nearest := opps[0]
	var best_d := fighter.arena_pos_xz.distance_to(nearest.arena_pos_xz)
	for i in range(1, opps.size()):
		var d := fighter.arena_pos_xz.distance_to(opps[i].arena_pos_xz)
		if d < best_d:
			best_d = d
			nearest = opps[i]
	if fighter.is_player() and fighter.slot_index == focused_player_slot and not manual_target_locked:
		if nearest.slot_index != targeted_enemy_slot:
			targeted_enemy_slot = nearest.slot_index
			target_slot_changed.emit(targeted_enemy_slot)
	return nearest


# ==============================================================================
# Reach Gating, Anti-Spam Lock & Move Execution
# ==============================================================================

func get_fighter_distance_m() -> float:
	var p := get_focused_player_fighter()
	var e := get_targeted_enemy_fighter()
	if not is_instance_valid(p) or not is_instance_valid(e):
		return 0.0
	return p.arena_pos_xz.distance_to(e.arena_pos_xz)


func is_fighter_move_in_reach(fighter: BattleFighterNode, move_data: MoveVFXData, target_override: BattleFighterNode = null) -> bool:
	if not is_instance_valid(fighter) or move_data == null:
		return false
	var band := ArenaBattler.get_move_reach_band(move_data)
	if band == "SELF":
		return true
	var tgt := target_override if is_instance_valid(target_override) else _get_primary_target_for(fighter)
	if not is_instance_valid(tgt):
		return false
	var reach_m := ArenaBattler.get_move_reach_meters(move_data)
	var dist_m := fighter.arena_pos_xz.distance_to(tgt.arena_pos_xz)
	return dist_m <= (reach_m + (0.35 if band == "CLOSE" else 0.0))


func is_move_in_reach(is_player: bool, move_data: MoveVFXData) -> bool:
	var f := get_focused_player_fighter() if is_player else get_targeted_enemy_fighter()
	return is_fighter_move_in_reach(f, move_data)


func is_fighter_closing_to_reach(fighter: BattleFighterNode) -> bool:
	if not is_instance_valid(fighter) or not fighter.is_alive() or fighter.queued_move == null:
		return false
	return not is_fighter_move_in_reach(fighter, fighter.queued_move)


func can_fighter_fire_move_now(fighter: BattleFighterNode, move_data: MoveVFXData, check_reach: bool = true) -> bool:
	if exchange_locked:
		return false
	if not is_instance_valid(fighter) or not fighter.is_alive() or move_data == null:
		return false
	if fighter.dodge_endlag_timer > 0.0 or fighter.guard_whiff_recovery_timer > 0.0:
		return false
	if fighter.fighter_state in [BattleFighterNode.FighterState.SLEEPING, BattleFighterNode.FighterState.STAGGERED, BattleFighterNode.FighterState.FAINTED, BattleFighterNode.FighterState.DODGING]:
		return false
	if not fighter.battler.can_use_move(move_data):
		return false
	if not fighter.battler.get_pb_ranked_block_reason(move_data).is_empty():
		return false
	if check_reach and not is_fighter_move_in_reach(fighter, move_data):
		return false
	return true


func can_fire_move_now(is_player: bool, move_data: MoveVFXData, check_reach: bool = true) -> bool:
	var f := get_focused_player_fighter() if is_player else get_targeted_enemy_fighter()
	return can_fighter_fire_move_now(f, move_data, check_reach)


func request_player_move(move_data: MoveVFXData, strict_reach: bool = false) -> Dictionary:
	return request_fighter_move(get_focused_player_fighter(), move_data, strict_reach)


func request_enemy_move(move_data: MoveVFXData, strict_reach: bool = false) -> Dictionary:
	return request_fighter_move(get_targeted_enemy_fighter(), move_data, strict_reach)


func request_fighter_move(fighter: BattleFighterNode, move_data: MoveVFXData, strict_reach: bool = false) -> Dictionary:
	if exchange_locked:
		return { "ok": false, "reason": "switching" }
	if not battle_active or move_data == null or not is_instance_valid(fighter):
		return { "ok": false, "reason": "inactive" }
	if not fighter.is_alive():
		return { "ok": false, "reason": "fainted" }
	if fighter.battler.status == ArenaBattler.StatusCondition.FREEZE:
		return { "ok": false, "reason": "frozen" }
	if fighter.fighter_state == BattleFighterNode.FighterState.SLEEPING or fighter.battler.status == ArenaBattler.StatusCondition.SLEEP:
		return { "ok": false, "reason": "sleeping" }
	if fighter.fighter_state == BattleFighterNode.FighterState.STAGGERED:
		return { "ok": false, "reason": "staggered" }
	# Section 1B Dodge End-Lag & Whiff Recovery lock: NO move inputs during dodge end-lag or parry whiff recovery!
	if fighter.dodge_endlag_timer > 0.0 or fighter.fighter_state == BattleFighterNode.FighterState.DODGING:
		return { "ok": false, "reason": "dodge_endlag" }
	if fighter.guard_whiff_recovery_timer > 0.0:
		return { "ok": false, "reason": "parry_whiff_recovery" }

	var actor := fighter.battler
	# Anti-spam: reject immediately if on cooldown or utility-capped
	var block_reason := actor.get_pb_ranked_block_reason(move_data)
	if not block_reason.is_empty():
		return { "ok": false, "reason": block_reason }
	if not actor.can_use_move(move_data):
		return { "ok": false, "reason": "blocked" }

	# Instant manual override while AUTO is ON: delay the AI's next auto-pick slightly
	# so the player's chosen move fires immediately without toggling AUTO off.
	if fighter.is_player() and control_mode == ControlMode.AUTO:
		fighter.ai_think_timer = maxf(fighter.ai_think_timer, 0.72)

	var no_queue: bool = fighter.is_player() and TrainerSettings != null and TrainerSettings.dont_queue_presses

	# Strict anti-spam lock: while in WINDUP, ACTIVE_ATTACK, RECOVERY, or switch cooldown, NEVER fire immediately!
	if fighter.is_in_attack_phase() or fighter.switch_cd > 0.0:
		if no_queue:
			return { "ok": false, "queued": false, "reason": "queue_disabled" }
		fighter.queued_move = move_data
		return { "ok": true, "queued": true, "reason": "queued" }

	# Reach gating: CLOSE / MID / LONG moves require target physically inside reach.
	# PB Ranked AoE / Spread moves (Earthquake, Surf, Discharge, Blizzard, etc.) in Manual mode cast
	# immediately in an area right around the caster's position instead of auto-targeting/chasing the foe!
	var is_manual_aoe := fighter.is_player() and control_mode == ControlMode.MANUAL and not strict_reach and ArenaBattler.is_spread_move(move_data)
	if not is_manual_aoe and not is_fighter_move_in_reach(fighter, move_data):
		if strict_reach:
			return { "ok": false, "reason": "out_of_reach" }
		if no_queue:
			return { "ok": false, "queued": false, "reason": "out_of_reach" }
		fighter.queued_move = move_data
		return { "ok": true, "queued": true, "reason": "closing_to_reach" }

	return _begin_move_windup(fighter, move_data)


func _begin_move_windup(fighter: BattleFighterNode, move_data: MoveVFXData) -> Dictionary:
	var actor := fighter.battler
	var target := _get_primary_target_for(fighter)
	if not is_instance_valid(actor) or not is_instance_valid(target):
		return { "ok": false, "reason": "invalid_battler" }

	# Paralysis 1-in-5 (20%) move fail check!
	if actor.status == ArenaBattler.StatusCondition.PARALYSIS and randf() < 0.20:
		fighter.queued_move = null
		fighter.set_fighter_state(BattleFighterNode.FighterState.STAGGERED, 0.36)
		log_event.emit("⚡ %s is paralyzed! It can't move!" % actor.display_name)
		return { "ok": false, "reason": "paralyzed" }

	# Enforce Choice Band / Specs / Scarf lock and Encore lock in Real-Time mode!
	if move_data.move_id != "struggle" and not actor._choice_locked_move_id.is_empty() and move_data.move_id != actor._choice_locked_move_id:
		fighter.queued_move = null
		actor.show_callout("CHOICE LOCKED!", Color("#FFB020"))
		return { "ok": false, "reason": "choice_locked" }
	if move_data.move_id != "struggle" and actor.is_encored() and move_data.move_id != actor._encore_move_id:
		fighter.queued_move = null
		actor.show_callout("ENCORE LOCKED!", Color("#9AE6FF"))
		return { "ok": false, "reason": "encore_locked" }

	# Enforce Fake Out (fresh switch-in window), Sucker Punch (target winding up), and Aurora Veil (Snowscape)!
	if move_data.requires_fresh_switch_in_sec > 0.0 and actor._time_since_switch_in > move_data.requires_fresh_switch_in_sec:
		fighter.queued_move = null
		actor.show_callout("FAKE OUT FAILED!", Color(0.88, 0.45, 0.45))
		return { "ok": false, "reason": "fake_out_expired" }
	if move_data.requires_target_winding_up and not (is_instance_valid(target) and is_instance_valid(target.battler) and (target.battler.is_winding_up_attack() or target.fighter_state == BattleFighterNode.FighterState.WINDUP)):
		fighter.queued_move = null
		actor.show_callout("SUCKER PUNCH FAILED!", Color(0.88, 0.45, 0.45))
		return { "ok": false, "reason": "target_not_winding_up" }
	if move_data.sets_screen == "aurora_veil" and GameState != null and GameState.active_weather != GameState.Weather.SNOW:
		fighter.queued_move = null
		actor.show_callout("NEEDS SNOWSCAPE!", Color(0.70, 0.86, 1.0))
		return { "ok": false, "reason": "requires_snow" }

	# Enforce stat-boost cap (max 2 per stay on field; resets on switch)
	if actor.pb_ranked_rules_enabled and ArenaBattler.is_stat_boost_move(move_data):
		if actor.pb_stat_boost_uses_this_switch >= ArenaBattler.PB_MAX_STAT_BOOST_USES_PER_SWITCH:
			return { "ok": false, "reason": "BOOST CAP 2/2" }
		actor.pb_stat_boost_uses_this_switch += 1

	# Enforce heal cap (30% max HP, max 2 per fighter per battle)
	if actor.pb_ranked_rules_enabled and ArenaBattler.is_heal_move(move_data):
		if actor.pb_heal_uses_this_battle >= ArenaBattler.PB_MAX_HEAL_USES_PER_BATTLE:
			return { "ok": false, "reason": "HEAL CAP 2/2" }

	# Lock in power-scaled cooldown immediately so zero double-firing is possible during WINDUP!
	actor.start_move_cooldown(move_data)
	fighter.queued_move = null

	var aim_dir := fighter.arena_pos_xz.direction_to(target.arena_pos_xz)
	if aim_dir.length_squared() < 0.001:
		aim_dir = Vector2.RIGHT if fighter.is_player() else Vector2.LEFT
	fighter.facing_xz = aim_dir

	var kind := ArenaBattler.get_move_attack_kind(move_data)
	var is_unblockable: bool = (
		move_data.bypasses_protect
		or (move_data.is_contact and actor.has_ability("unseen_fist"))
		or (actor.is_primal_awakened and move_data.power >= 95)
		or move_data.power >= 120
	)
	var is_heavy_or_sig: bool = (
		kind not in ["self", "decoy"]
		and (
			is_unblockable
			or (kind in ["beam", "spread"] and move_data.power >= 75)
			or (kind == "lunge" and move_data.power >= 90 and move_data.priority <= 0)
			or move_data.power >= 100
		)
	)
	var windup_dur: float = 0.10
	match kind:
		"lunge":
			windup_dur = 0.025 if move_data.priority > 0 else 0.04
		"beam":
			windup_dur = 0.10
		"spread":
			windup_dur = 0.14
		"self", "decoy":
			windup_dur = 0.06
		_:
			windup_dur = 0.08
	if is_unblockable and kind not in ["self", "decoy"]:
		windup_dur = maxf(windup_dur, 0.43)
	elif is_heavy_or_sig:
		windup_dur = maxf(windup_dur, 0.34)

	# Two-stage untargetable vanish moves (Fly / Dig / Dive / Phantom Force): become semi-invulnerable during windup!
	if move_data.untargetable_duration > 0.0:
		var vanish_dur := clampf(move_data.untargetable_duration, 0.45, 0.85)
		windup_dur = maxf(windup_dur, vanish_dur)
		actor._untargetable_timer = windup_dur
		actor._untargetable_move_id = move_data.move_id.strip_edges().to_lower()
		actor._two_turn_vanished = true
		var vanish_lbl := "VANISHED!"
		match actor._untargetable_move_id:
			"dig": vanish_lbl = "DUG UNDERGROUND!"
			"fly": vanish_lbl = "FLEW UP HIGH!"
			"dive": vanish_lbl = "DOVE UNDERWATER!"
			"phantom_force", "shadow_force": vanish_lbl = "PHANTOM PHASE!"
		actor.show_callout(vanish_lbl, Color(0.76, 0.58, 1.0))

	# Mark offensive windup on ArenaBattler so Sucker Punch & Thunderclap 1.4x windup interrupt work in Real-Time!
	if move_data.category != MoveVFXData.Category.STATUS:
		actor._is_winding_up_attack = true
		actor._windup_timer = windup_dur

	# Reserve the ID at command time, before a KO can occur during the windup.
	fighter.windup_attack_uid = _next_attack_uid
	_next_attack_uid += 1
	fighter.windup_move = move_data
	fighter.set_last_cast_from_move(move_data)
	fighter.windup_target_slot = target.slot_index
	fighter.set_fighter_state(BattleFighterNode.FighterState.WINDUP, windup_dur)
	if is_heavy_or_sig:
		heavy_telegraph_started.emit(fighter, move_data, kind, fighter.arena_pos_xz, aim_dir, target.arena_pos_xz, windup_dur, is_unblockable)
	return { "ok": true, "kind": kind, "state": "WINDUP", "telegraphed": is_heavy_or_sig, "unblockable": is_unblockable }


func trigger_tag_in_momentum(fighter: BattleFighterNode, target_enemy: BattleFighterNode = null) -> Dictionary:
	## PB Ranked Bench Tag-In Momentum swap:
	## Clears stale guard state, sheds Guard Strain (-35), grants 0.35s entry grace i-frames,
	## knocks back crowding melee opponents within 3.2m, and rewards type-advantage tag-ins with
	## +18 Primal Charge & -20% opening move cooldown tempo burst!
	if not is_instance_valid(fighter) or not fighter.is_alive() or not is_instance_valid(fighter.battler):
		return { "ok": false }
	fighter.guard_timer = 0.0
	fighter.guard_elapsed = 0.0
	fighter.guard_caught_hit = false
	fighter.guard_was_manual = false
	fighter.guard_was_perfect = false
	fighter.guard_whiff_recovery_timer = 0.0
	fighter.guard_strain = maxf(0.0, fighter.guard_strain - 35.0)
	fighter.dodge_iframe = maxf(fighter.dodge_iframe, 0.35)
	apply_enemy_attack_grace(ENEMY_ATTACK_GRACE_SEC)
	if is_instance_valid(fighter.protect_barrier):
		fighter.protect_barrier.visible = false

	var opp := target_enemy if is_instance_valid(target_enemy) else _get_primary_target_for(fighter)
	var is_advantage := false
	if is_instance_valid(opp) and is_instance_valid(opp.battler):
		for mv in fighter.battler.moves:
			if mv != null and mv.power > 0:
				var eff_elem := fighter.battler.get_effective_move_type(mv)
				if float(fighter.battler.get_type_effectiveness(eff_elem, opp.battler.types)) >= 2.0:
					is_advantage = true
					break
		if not is_advantage and not opp.battler.types.is_empty():
			var opp_t := str(opp.battler.types[0])
			if float(opp.battler.get_type_effectiveness(opp_t, fighter.battler.types)) <= 0.5:
				is_advantage = true

	# Momentum shockwave: push nearby crowding foes back cleanly so tag-in resets neutral spacing
	var opps := _get_opponents_for(fighter)
	var half_x := get_arena_half_x()
	var half_z := get_arena_half_z()
	for fo in opps:
		if is_instance_valid(fo) and fo.is_alive():
			var delta_v := fo.arena_pos_xz - fighter.arena_pos_xz
			var dist := delta_v.length()
			if dist < 3.20:
				var push_dir := delta_v.normalized() if dist > 0.05 else (Vector2.RIGHT if fighter.is_player() else Vector2.LEFT)
				fo.arena_pos_xz = Vector2(
					clampf(fo.arena_pos_xz.x + push_dir.x * 0.85, -half_x + 0.6, half_x - 0.6),
					clampf(fo.arena_pos_xz.y + push_dir.y * 0.65, -half_z + 0.6, half_z - 0.6)
				)
				fo.trigger_hit_knockback(push_dir, 0.28)

	var primal_gain: float = 18.0 if is_advantage else 8.0
	var cd_refund_pct: float = 0.20 if is_advantage else 0.0
	fighter.battler.primal_charge = minf(100.0, fighter.battler.primal_charge + primal_gain)
	if cd_refund_pct > 0.0 and fighter.battler.has_method("refund_active_cooldowns_pct"):
		fighter.battler.refund_active_cooldowns_pct(cd_refund_pct)
	tag_in_momentum_triggered.emit(fighter, is_advantage, primal_gain, cd_refund_pct)
	return {
		"ok": true,
		"is_advantage": is_advantage,
		"primal_gain": primal_gain,
		"cd_refund_pct": cd_refund_pct,
	}


func _execute_windup_release(fighter: BattleFighterNode) -> void:
	var move_data := fighter.windup_move
	var atk_uid := fighter.windup_attack_uid
	fighter.windup_attack_uid = -1
	if move_data != null:
		fighter.set_last_cast_from_move(move_data)
	fighter.windup_move = null
	if move_data == null or not fighter.is_alive():
		fighter.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE)
		return

	var actor := fighter.battler
	actor._is_winding_up_attack = false
	actor._windup_timer = 0.0
	if actor._two_turn_vanished:
		actor._two_turn_vanished = false
		actor._untargetable_timer = 0.0
		actor._untargetable_move_id = ""
	if move_data.move_id != "struggle":
		actor._last_used_move_id = move_data.move_id
		if RelicManager.is_choice_item(actor.held_item) and actor._choice_locked_move_id.is_empty():
			actor._choice_locked_move_id = move_data.move_id
			actor.choice_lock_changed.emit(actor._choice_locked_move_id)
	if not move_data.grants_protect:
		actor.on_non_protect_move_used()
	if move_data.move_id == "magnet_rise":
		actor._magnet_rise_timer = 12.0
		actor.show_callout("MAGNET RISE!", Color(0.32, 0.92, 1.0))
	var kind := ArenaBattler.get_move_attack_kind(move_data)
	var opps := _get_opponents_for(fighter, -1 if kind in ["self", "decoy"] else atk_uid)
	if opps.is_empty():
		fighter.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE)
		return

	var target: BattleFighterNode = null
	var opp_list: Array[BattleFighterNode] = enemy_fighters if fighter.is_player() else player_fighters
	if fighter.windup_target_slot >= 0 and fighter.windup_target_slot < opp_list.size() and opps.has(opp_list[fighter.windup_target_slot]):
		target = opp_list[fighter.windup_target_slot]
	else:
		target = opps[0]
	if not is_instance_valid(target):
		fighter.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE)
		return

	AbilityManager.try_apply_protean(actor, move_data)
	var origin := fighter.arena_pos_xz
	var aim_dir := origin.direction_to(target.arena_pos_xz)
	if aim_dir.length_squared() < 0.001:
		aim_dir = Vector2.RIGHT if fighter.is_player() else Vector2.LEFT
	fighter.facing_xz = aim_dir

	var active_dur: float = 0.16
	match kind:
		"beam":
			active_dur = 0.34
		"lunge":
			active_dur = 0.22
		"spread":
			active_dur = 0.26
		"self", "decoy":
			active_dur = 0.10
		_:
			active_dur = 0.14

	fighter.set_fighter_state(BattleFighterNode.FighterState.ACTIVE_ATTACK, active_dur)
	move_launched.emit(fighter.is_player(), move_data, kind, origin, aim_dir)
	fighter_move_launched.emit(fighter, move_data, kind, origin, aim_dir)
	log_event.emit("%s used %s!" % [actor.display_name, move_data.display_name])

	# Double Team / Evasion: spawns physical pixel decoys that intercept incoming shots/beams!
	if kind == "decoy":
		_spawn_evasion_decoys(fighter, move_data)
		return

	# Self-targeted / Protect / Substitute / Weather / Field moves resolve at caster
	if kind == "self":
		if move_data.grants_protect:
			actor.try_activate_protect(move_data)
			return
		if move_data.creates_substitute:
			actor.try_create_substitute()
			return
		var self_res := actor.resolve_pb_ranked_hit(move_data, target.battler)
		attack_landed.emit(fighter.is_player(), move_data, self_res, origin, false)
		fighter_attack_landed.emit(fighter, target, move_data, self_res, origin, false)
		return

	# Spawn physical traveling attack entity (lunge / projectile / sustained multi-tick beam / spread AoE)
	var eff_elem := actor.get_effective_move_type(move_data)
	var shifted_elem := eff_elem.strip_edges().to_lower() != move_data.element_type.strip_edges().to_lower()
	var col: Color = (MoveDatabase.TYPE_COLORS.get(eff_elem, Color("#FFB020")) as Color) if shifted_elem else move_data.vfx_color
	if col == Color.WHITE or col.a < 0.1:
		col = MoveDatabase.TYPE_COLORS.get(eff_elem, Color("#FFB020")) as Color
	var undodgeable := ArenaBattler.is_move_undodgeable(move_data) or move_data.cant_be_dodged or actor.has_ability("no_guard")
	var rain_for_actor := (GameState != null and GameState.active_battle_overworld_weather == "tropical_rain") or RelicManager.has_damp_amber_shard(actor)
	if not undodgeable and GameState != null:
		if GameState.active_weather == GameState.Weather.RAIN and move_data.move_id in ["thunder", "hurricane", "bleakwind_storm", "wildbolt_storm", "sandsear_storm"]:
			undodgeable = true
		elif GameState.active_weather == GameState.Weather.SNOW and move_data.move_id == "blizzard":
			undodgeable = true
	if not undodgeable and rain_for_actor:
		var elem_l := eff_elem.strip_edges().to_lower()
		if move_data.move_id == "thunder" or move_data.move_id == "amber_lantern" or (elem_l == "electric" and kind == "projectile"):
			undodgeable = true
	var reach_m := ArenaBattler.get_move_reach_meters(move_data)
	var spd_mps: float = 12.2 if kind == "projectile" else (16.0 if kind == "beam" else (12.2 if kind == "lunge" else 7.8))
	var max_life: float = 0.24 if kind == "lunge" else (0.64 if kind == "beam" else (0.46 if kind == "spread" else clampf((reach_m + 2.4) / spd_mps, 0.40, 1.55)))
	var stat_val := float(actor.sp_atk if move_data.category == MoveVFXData.Category.SPECIAL else actor.atk)
	var eff_power: float = maxf(25.0, float(move_data.power)) * (1.0 + stat_val * 0.008)

	if kind == "lunge":
		var lunge_slide_mult := 1.10 if rain_for_actor else 1.0
		fighter.arena_vel_xz = aim_dir * (8.6 * lunge_slide_mult)

	if atk_uid < 0:
		atk_uid = _next_attack_uid
		_next_attack_uid += 1
	fighter.active_attack_uid = atk_uid

	var is_spread := (kind == "spread")
	var is_unblockable: bool = (
		move_data.bypasses_protect
		or (move_data.is_contact and actor.has_ability("unseen_fist"))
		or (actor.is_primal_awakened and move_data.power >= 95)
		or move_data.power >= 120
	)
	var atk_entry := {
		"uid": atk_uid,
		"is_player": fighter.is_player(),
		"attacker": fighter,
		"source_generation": fighter.field_generation,
		"attacker_slot": fighter.slot_index,
		"target_fighter": target,
		"kind": kind,
		"is_spread": is_spread,
		"is_sustained": (kind == "beam"),
		"beam_ticks_total": 3 if kind == "beam" else 1,
		"beam_tick_interval": 0.11,
		"beam_hits_per_target": {}, # target_id -> { "ticks": int, "cd": float }
		"hit_targets": {},          # target_id -> true (for single-hit spread / projectile / lunge)
		"move": move_data,
		"origin": origin,
		"pos": origin if is_spread else (origin + aim_dir * 0.45),
		"dir": aim_dir,
		"speed": spd_mps,
		"radius": 0.80 if kind == "lunge" else (0.64 if kind == "beam" else (0.90 if is_spread else 0.56)),
		"max_radius": (3.85 if is_doubles() else 3.35) if is_spread else 0.80,
		"life": max_life,
		"max_life": max_life,
		"power": eff_power,
		"base_power": float(maxi(10, move_data.power)),
		"color": col,
		"undodgeable": undodgeable,
		"unblockable": is_unblockable,
	}
	active_attacks.append(atk_entry)


## Launches a staggered 3-Head Boss move or Tri-Convergence ultimate directly from the active boss fighter.
## Tri-Convergence attacks are marked unblockable (bypassing Late Guard) yet dodgeable & perfect-parryable,
## rewarding crisp GRD Perfect Parry or DDG Dodge with a 2.5s Tri-Break Stagger (1.5x damage taken).
func fire_triple_boss_move(move_data: MoveVFXData, is_tri_convergence: bool = false, head_name: String = "") -> bool:
	if exchange_locked:
		return false
	if move_data == null or not battle_active:
		return false
	var ef := get_targeted_enemy_fighter()
	if not is_instance_valid(ef) or not ef.is_alive() or not is_instance_valid(ef.battler):
		return false
	var target := _get_primary_target_for(ef)
	if not is_instance_valid(target):
		return false

	var origin := ef.arena_pos_xz
	var aim_dir := origin.direction_to(target.arena_pos_xz)
	if aim_dir.length_squared() < 0.001:
		aim_dir = Vector2.LEFT
	ef.facing_xz = aim_dir

	var kind := "projectile" if is_tri_convergence else ArenaBattler.get_move_attack_kind(move_data)
	if kind == "self" or kind == "decoy":
		kind = "projectile"
	ef.set_fighter_state(BattleFighterNode.FighterState.ACTIVE_ATTACK, 0.28 if is_tri_convergence else 0.16)
	move_launched.emit(false, move_data, kind, origin, aim_dir)
	fighter_move_launched.emit(ef, move_data, kind, origin, aim_dir)
	if is_tri_convergence:
		log_event.emit("⚡ TRI-CONVERGENCE: %s unleashed %s!" % [ef.battler.display_name, move_data.display_name])
	elif not head_name.is_empty():
		log_event.emit("%s Head used %s!" % [head_name, move_data.display_name])
	else:
		log_event.emit("%s used %s!" % [ef.battler.display_name, move_data.display_name])

	var col: Color = move_data.vfx_color
	if col == Color.WHITE or col.a < 0.1:
		col = MoveDatabase.TYPE_COLORS.get(move_data.element_type, Color("#FF7A2E")) as Color
	var atk_uid := _next_attack_uid
	_next_attack_uid += 1
	ef.active_attack_uid = atk_uid
	var spd_mps: float = 11.4 if is_tri_convergence else (12.2 if kind == "projectile" else 14.5)
	var eff_power: float = maxf(45.0, float(move_data.power)) * (1.28 if is_tri_convergence else 1.0)
	var atk_entry := {
		"uid": atk_uid,
		"is_player": false,
		"attacker": ef,
		"source_generation": ef.field_generation,
		"attacker_slot": ef.slot_index,
		"target_fighter": target,
		"kind": kind,
		"is_spread": (kind == "spread"),
		"is_sustained": (kind == "beam"),
		"beam_ticks_total": 3 if kind == "beam" else 1,
		"beam_tick_interval": 0.11,
		"beam_hits_per_target": {},
		"hit_targets": {},
		"move": move_data,
		"origin": origin,
		"pos": origin + aim_dir * 0.45,
		"dir": aim_dir,
		"speed": spd_mps,
		"radius": 0.92 if is_tri_convergence else (0.76 if kind == "lunge" else 0.58),
		"max_radius": 2.45 if kind == "spread" else 0.92,
		"life": 1.35 if is_tri_convergence else 0.95,
		"max_life": 1.35 if is_tri_convergence else 0.95,
		"power": eff_power,
		"base_power": float(maxi(20, move_data.power)),
		"color": col,
		"undodgeable": false,
		"unblockable": is_tri_convergence or move_data.bypasses_protect or move_data.power >= 120,
		"is_tri_convergence": is_tri_convergence,
	}
	active_attacks.append(atk_entry)
	return true


func _spawn_evasion_decoys(fighter: BattleFighterNode, _move_data: MoveVFXData) -> void:
	# Cap active decoys per fighter
	var existing_cnt := 0
	for d in active_decoys:
		if d.get("owner") == fighter:
			existing_cnt += 1
	var to_spawn := mini(2, MAX_DECOYS_PER_FIGHTER - existing_cnt)
	if to_spawn <= 0:
		# Refresh existing decoy lifetimes
		for d in active_decoys:
			if d.get("owner") == fighter:
				d["life"] = DECOY_DURATION_SEC
		log_event.emit("✨ %s refreshed its Double Team decoys!" % fighter.battler.display_name)
		return

	var fwd := fighter.facing_xz.normalized() if fighter.facing_xz.length_squared() > 0.01 else Vector2.RIGHT
	var side_v := Vector2(-fwd.y, fwd.x)
	var half_x := get_arena_half_x()
	var half_z := get_arena_half_z()
	for i in range(to_spawn):
		var sgn := 1.0 if (i % 2 == 0) else -1.0
		var dpos := fighter.arena_pos_xz + fwd * 0.65 + side_v * (sgn * 0.95)
		dpos.x = clampf(dpos.x, -half_x, half_x)
		dpos.y = clampf(dpos.y, -half_z, half_z)
		active_decoys.append({
			"uid": _next_decoy_uid,
			"owner": fighter,
			"is_player": fighter.is_player(),
			"species_id": fighter.battler.species_id,
			"pos": dpos,
			"radius": DECOY_RADIUS_M,
			"life": DECOY_DURATION_SEC,
			"max_life": DECOY_DURATION_SEC,
		})
		_next_decoy_uid += 1
	log_event.emit("✨ %s created physical Double Team decoys!" % fighter.battler.display_name)


# ==============================================================================
# Dodge Dash (1.5s CD) & Flinch Stagger
# ==============================================================================

func trigger_dodge(is_player: bool, input_dir_xz: Vector2 = Vector2.ZERO) -> bool:
	if exchange_locked:
		return false
	var f := get_focused_player_fighter() if is_player else get_targeted_enemy_fighter()
	return trigger_dodge_for_fighter(f, input_dir_xz)


func trigger_dodge_for_fighter(fighter: BattleFighterNode, input_dir_xz: Vector2 = Vector2.ZERO) -> bool:
	if exchange_locked:
		return false
	if not battle_active or not is_instance_valid(fighter):
		return false
	# Enforce Section 1B anti-abuse guardrails: charges > 0, no cancel out of GRD whiff recovery or DDG end-lag!
	if not fighter.can_activate_dodge():
		return false

	var dir := input_dir_xz
	if dir.length_squared() < 0.01:
		var tgt := _get_primary_target_for(fighter)
		var to_opp := (tgt.arena_pos_xz - fighter.arena_pos_xz) if is_instance_valid(tgt) else Vector2.RIGHT
		var perp := Vector2(-to_opp.y, to_opp.x).normalized()
		if perp.length_squared() < 0.01:
			perp = Vector2(0.0, 1.0)
		dir = perp * fighter.ai_strafe_sign
	else:
		dir = dir.normalized()

	# Dodge Fatigue: second dodge within 3.0s halves i-frames (0.11s) and cuts dash distance by 30%!
	var bal := BalanceConfig.get_active()
	var is_fatigued: bool = fighter.dodge_fatigue_timer > 0.0
	var eff_iframes: float = bal.dodge_iframes_sec * (bal.dodge_fatigue_iframe_mult if is_fatigued else 1.0)
	var fatigue_dist_mult: float = bal.dodge_fatigue_dist_mult if is_fatigued else 1.0

	fighter.dodge_charges = maxi(0, fighter.dodge_charges - 1)
	if fighter.dodge_charge_timer <= 0.0:
		fighter.dodge_charge_timer = bal.dodge_charge_recharge_sec
	fighter.dodge_cd = fighter.dodge_charge_timer if fighter.dodge_charges <= 0 else 0.0
	fighter.dodge_fatigue_timer = bal.dodge_fatigue_window_sec
	fighter.last_dodge_was_fatigued = is_fatigued
	fighter.dodge_iframe = eff_iframes
	fighter.dodge_endlag_timer = 0.0
	fighter.dodge_dir_xz = dir
	var rain_for_dodge := (GameState != null and GameState.active_battle_overworld_weather == "tropical_rain") or RelicManager.has_damp_amber_shard(fighter.battler)
	var proto_dash_mult: float = fighter.battler.get_dash_velocity_multiplier() if is_instance_valid(fighter.battler) else 1.0
	var dodge_slide_mult := (1.10 if rain_for_dodge else 1.0) * fatigue_dist_mult * proto_dash_mult
	fighter.arena_vel_xz = dir * (DODGE_DASH_SPEED * dodge_slide_mult)
	fighter.windup_move = null
	fighter.queued_move = null
	fighter.set_fighter_state(BattleFighterNode.FighterState.DODGING, eff_iframes)
	dodge_triggered.emit(fighter.is_player(), dir)
	dodge_triggered_ex.emit(fighter.is_player(), dir, is_fatigued)
	return true


func trigger_guard(is_player: bool, is_manual_override: int = -1) -> bool:
	if exchange_locked:
		return false
	var f := get_focused_player_fighter() if is_player else get_targeted_enemy_fighter()
	# Player-triggered [G]/[E]/GRD presses always count as manual input (enabling Perfect Parry even in AUTO mode);
	# AI auto-guard calls trigger_guard_for_fighter(f, false) directly.
	var is_manual := is_player if is_manual_override < 0 else (is_manual_override > 0)
	return trigger_guard_for_fighter(f, is_manual)


func trigger_guard_for_fighter(fighter: BattleFighterNode, is_manual_input: bool) -> bool:
	if exchange_locked:
		return false
	if not battle_active or not is_instance_valid(fighter):
		return false
	if not fighter.can_activate_guard():
		return false

	fighter.guard_timer = GUARD_WINDOW_SEC
	fighter.guard_elapsed = 0.0
	fighter.guard_caught_hit = false
	fighter.guard_was_perfect = false
	fighter.guard_was_manual = is_manual_input
	fighter.guard_whiff_recovery_timer = 0.0
	fighter.battler.pb_guard_active = true
	fighter.set_fighter_state(BattleFighterNode.FighterState.GUARDING, GUARD_WINDOW_SEC)
	guard_state_changed.emit(fighter.is_player(), true)
	return true


func set_enemy_ai_profile(profile: BossAIProfile, roster: Array[Dictionary] = [], active_idx: int = 0) -> void:
	enemy_ai_profile = profile if profile != null else BossAIProfile.new()
	enemy_roster_ref = roster
	active_enemy_roster_index = active_idx


func force_sudden_death_state(seconds_left: float = 28.0) -> void:
	match_time_left = clampf(seconds_left, 1.0, SUDDEN_DEATH_CLOCK_SEC)
	var was_sd := is_sudden_death
	is_sudden_death = true
	sudden_death_multiplier = maxf(SUDDEN_DEATH_MIN_MULT, sudden_death_multiplier)
	for f in get_all_fighters():
		if is_instance_valid(f.battler):
			f.battler.pb_damage_multiplier = sudden_death_multiplier
	if not was_sd:
		sudden_death_started.emit()
		log_event.emit("⚡ SUDDEN DEATH — +50% DAMAGE! Arena hazards surging!")


func apply_flinch_to_fighter(fighter: BattleFighterNode, duration: float = 0.65) -> bool:
	if not is_instance_valid(fighter) or not fighter.is_alive():
		return false
	# Exact PB Ranked rule: Flinch triggers brief stagger ONLY if target is NOT mid-attack!
	if fighter.is_mid_attack():
		return false
	if fighter.fighter_state in [BattleFighterNode.FighterState.SLEEPING, BattleFighterNode.FighterState.FAINTED]:
		return false
	fighter.set_fighter_state(BattleFighterNode.FighterState.STAGGERED, maxf(0.25, duration))
	fighter.hit_stun_timer = maxf(fighter.hit_stun_timer, 0.30)
	log_event.emit("💫 %s flinched!" % fighter.battler.display_name)
	return true


func start_slot_switch_cooldown(fighter: BattleFighterNode) -> void:
	if is_instance_valid(fighter):
		fighter.switch_cd = SWITCH_COOLDOWN_SEC
		fighter.queued_move = null
		fighter.windup_move = null
		fighter.guarded_attack_uids.clear()
		fighter.perfect_parried_attack_uids.clear()
		fighter.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE)


# ==============================================================================
# Real-Time Simulation Step
# ==============================================================================

func step(delta: float, manual_move_input: Vector2 = Vector2.ZERO) -> void:
	if exchange_locked:
		return
	if not battle_active:
		return
	# Defense-in-depth: if a fighter slot was reloaded with a live battler (e.g. trainer next send-out),
	# never leave it trapped in FighterState.FAINTED!
	for f_rev in get_all_fighters():
		if is_instance_valid(f_rev) and f_rev.fighter_state == BattleFighterNode.FighterState.FAINTED and is_instance_valid(f_rev.battler) and f_rev.battler.hp > 0 and f_rev.battler.state != ArenaBattler.State.FAINT:
			f_rev.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE)
	_ensure_valid_focus_and_target()

	var any_p_alive := false
	for pf in player_fighters:
		if is_instance_valid(pf) and pf.is_alive():
			any_p_alive = true
			break
	var any_e_alive := false
	for ef in enemy_fighters:
		if is_instance_valid(ef) and ef.is_alive():
			any_e_alive = true
			break
	if not any_p_alive or not any_e_alive:
		return

	# 1. Match Timer & Sudden Death (triggers at 00:30 remaining -> +50% base damage ramping up + arena hazard pulses)
	_battle_elapsed_sec += delta
	_enemy_swap_cd = maxf(0.0, _enemy_swap_cd - delta)
	if not is_wild_relaxed_timer:
		match_time_left = maxf(0.0, match_time_left - delta)
	else:
		match_time_left = maxf(1.0, match_time_left - delta)

	var sd_threshold := minf(SUDDEN_DEATH_CLOCK_SEC, match_duration_sec * 0.25)
	var sd_allowed := (not is_wild_relaxed_timer) or is_sudden_death
	if sd_allowed and (match_time_left <= sd_threshold or is_sudden_death):
		if not is_sudden_death:
			is_sudden_death = true
			_sudden_death_hazard_cd = 1.8
			sudden_death_started.emit()
			log_event.emit("⚡ SUDDEN DEATH — +50% DAMAGE! Arena hazards surging!")
		var sd_progress := clampf(1.0 - (match_time_left / maxf(0.01, sd_threshold)), 0.0, 1.0)
		sudden_death_multiplier = lerpf(SUDDEN_DEATH_MIN_MULT, 2.5, sd_progress)
		_sudden_death_hazard_cd -= delta
		if _sudden_death_hazard_cd <= 0.0:
			_sudden_death_hazard_cd = SUDDEN_DEATH_HAZARD_INTERVAL_SEC
			_trigger_sudden_death_hazard_pulse()
	else:
		sudden_death_multiplier = 1.0

	for f in get_all_fighters():
		if is_instance_valid(f.battler):
			f.battler.pb_damage_multiplier = sudden_death_multiplier

	# Timeout resolution at 0:00 (higher total remaining HP% wins)
	if match_time_left <= 0.0 and not timeout_triggered and not is_wild_relaxed_timer:
		timeout_triggered = true
		battle_active = false
		var p_pct := _compute_side_hp_pct(true)
		var e_pct := _compute_side_hp_pct(false)
		match_timeout_resolved.emit(p_pct >= e_pct, p_pct, e_pct)
		return

	# 2. Tick fighter timers & state machines
	_ai_strafe_timer -= delta
	if _ai_strafe_timer <= 0.0:
		_ai_strafe_timer = randf_range(1.4, 2.5)
		for f in get_all_fighters():
			f.ai_strafe_sign = -f.ai_strafe_sign

	for f in get_all_fighters():
		_tick_fighter_state_and_timers(f, delta)

	# 3. Simultaneous Real-Time Movement & AI Decision Making (1v1 or 2v2!)
	if _auto_assist_steer_timer > 0.0:
		_auto_assist_steer_timer = maxf(0.0, _auto_assist_steer_timer - delta)
	var has_player_steer := manual_move_input.length_squared() > 0.04
	if control_mode == ControlMode.AUTO and has_player_steer:
		_auto_assist_steer_timer = 0.45

	for pf in player_fighters:
		if not is_instance_valid(pf) or not pf.is_alive():
			continue
		if pf.fighter_state in [BattleFighterNode.FighterState.SLEEPING, BattleFighterNode.FighterState.STAGGERED]:
			pf.arena_vel_xz = pf.arena_vel_xz.move_toward(Vector2.ZERO, 16.0 * delta)
			continue
		if pf.slot_index == focused_player_slot and control_mode == ControlMode.MANUAL:
			_step_manual_fighter_movement(pf, delta, manual_move_input)
		elif pf.slot_index == focused_player_slot and control_mode == ControlMode.AUTO and _auto_assist_steer_timer > 0.0:
			# Hybrid Assist-Steer: WASD/Arrows/Click-Move seamlessly reposition your Pokémon even in AUTO mode!
			_step_manual_fighter_movement(pf, delta, manual_move_input)
		else:
			# Off-focus partners keep moving but respect both assist settings.
			_step_ai_fighter(pf, delta, auto_attacks_enabled, auto_guard_enabled)

	if is_story_trio_boss() and trio_boss_ai != null:
		_trio_anim_time += delta
		var focused_p_trio := get_focused_player_fighter()
		trio_boss_ai.tick(delta, focused_p_trio, enemy_fighters)
		# Move the ONE unified colossal boss body smoothly as a single massive monster!
		var target_center := trio_boss_ai.get_unified_boss_center_target_xz(focused_p_trio, _trio_anim_time, get_arena_half_x(), get_arena_half_z())
		trio_boss_ai.unified_boss_center_xz = trio_boss_ai.unified_boss_center_xz.move_toward(target_center, 1.85 * delta)
		for ef in enemy_fighters:
			if not is_instance_valid(ef) or not ef.is_alive():
				continue
			if ef.fighter_state in [BattleFighterNode.FighterState.SLEEPING, BattleFighterNode.FighterState.STAGGERED]:
				ef.arena_vel_xz = ef.arena_vel_xz.move_toward(Vector2.ZERO, 16.0 * delta)
				continue
			_step_trio_boss_node_ai(ef, delta)
	else:
		var use_triple_boss_ctrl := is_instance_valid(triple_boss_controller) and triple_boss_controller.is_active()
		for ef in enemy_fighters:
			if not is_instance_valid(ef) or not ef.is_alive():
				continue
			if ef.fighter_state in [BattleFighterNode.FighterState.SLEEPING, BattleFighterNode.FighterState.STAGGERED]:
				ef.arena_vel_xz = ef.arena_vel_xz.move_toward(Vector2.ZERO, 16.0 * delta)
				continue
			_step_ai_fighter(ef, delta, not use_triple_boss_ctrl, not use_triple_boss_ctrl)
			if exchange_locked:
				return

	# 4. CharacterBody3D physics movement + anti-overlap separation inside oval arena
	_integrate_all_fighters(delta)

	# 5. Update Double Team decoys, Mid-Air Beam Clashes, and traveling/sustained/spread attacks
	_step_decoys(delta)
	_step_beam_clash(delta)
	_step_attacks(delta)


func _tick_fighter_state_and_timers(f: BattleFighterNode, delta: float) -> void:
	if not is_instance_valid(f) or not is_instance_valid(f.battler):
		return
	if f.battler.hp <= 0 or f.battler.state == ArenaBattler.State.FAINT:
		if f.fighter_state != BattleFighterNode.FighterState.FAINTED:
			f.set_fighter_state(BattleFighterNode.FighterState.FAINTED)
			f.windup_move = null
			f.queued_move = null
			f.guard_timer = 0.0
			f.battler.pb_guard_active = false
		return
	elif f.fighter_state == BattleFighterNode.FighterState.FAINTED:
		f.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE)

	# Sync HP trail
	if float(f.battler.hp) < f.hp_trail:
		f.hp_trail = move_toward(f.hp_trail, float(f.battler.hp), maxf(24.0, float(f.battler.max_hp) * 1.1) * delta)
	else:
		f.hp_trail = float(f.battler.hp)

	# Sync Sleep & Freeze statuses into explicit immobilized SLEEPING state
	if f.battler.status == ArenaBattler.StatusCondition.SLEEP or f.battler.status == ArenaBattler.StatusCondition.FREEZE:
		if f.fighter_state != BattleFighterNode.FighterState.SLEEPING:
			f.windup_move = null
			f.set_fighter_state(BattleFighterNode.FighterState.SLEEPING)
	elif f.fighter_state == BattleFighterNode.FighterState.SLEEPING:
		f.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE)

	var storm_rec_mult := 1.15 if (GameState != null and GameState.active_battle_overworld_weather == "amber_storm") else 1.0
	if is_instance_valid(f.battler) and f.battler._magnet_rise_timer > 0.0:
		storm_rec_mult *= 1.25
	var bal := BalanceConfig.get_active()
	var max_ddg_charges: int = maxi(1, bal.dodge_max_charges)
	var ddg_recharge: float = bal.dodge_charge_recharge_sec
	# Dodge charges (max 2, 4.5s recharge per charge), fatigue (3.0s) & end-lag (0.20s)
	if f.dodge_charges < max_ddg_charges:
		if f.dodge_charge_timer <= 0.0:
			f.dodge_charge_timer = ddg_recharge
		f.dodge_charge_timer = maxf(0.0, f.dodge_charge_timer - delta * storm_rec_mult)
		if f.dodge_charge_timer <= 0.0:
			f.dodge_charges = mini(max_ddg_charges, f.dodge_charges + 1)
			if f.dodge_charges < max_ddg_charges:
				f.dodge_charge_timer = ddg_recharge
	else:
		f.dodge_charge_timer = 0.0
	f.dodge_cd = f.dodge_charge_timer if f.dodge_charges <= 0 else 0.0
	f.dodge_iframe = maxf(0.0, f.dodge_iframe - delta)
	f.dodge_endlag_timer = maxf(0.0, f.dodge_endlag_timer - delta)
	f.dodge_fatigue_timer = maxf(0.0, f.dodge_fatigue_timer - delta)
	if f.dodge_fatigue_timer <= 0.0:
		f.last_dodge_was_fatigued = false

	# Guard cooldown, whiff recovery (0.45s), stagger immunity (6.0s), and guard strain decay (after 3.0s)
	f.guard_cd = maxf(0.0, f.guard_cd - delta * storm_rec_mult)
	f.guard_whiff_recovery_timer = maxf(0.0, f.guard_whiff_recovery_timer - delta)
	f.stagger_immune_timer = maxf(0.0, f.stagger_immune_timer - delta)
	if f.guard_strain > 0.0:
		if f.guard_strain_decay_delay > 0.0:
			f.guard_strain_decay_delay = maxf(0.0, f.guard_strain_decay_delay - delta)
		else:
			f.guard_strain = maxf(0.0, f.guard_strain - GUARD_STRAIN_DECAY_PER_SEC * delta)
	f.switch_cd = maxf(0.0, f.switch_cd - delta)
	f.hit_stun_timer = maxf(0.0, f.hit_stun_timer - delta)

	# Tick Balanced Guard brace window (0.50s) + enforce Section 1B anti-abuse cooldown & whiff recovery!
	if f.guard_timer > 0.0:
		f.guard_elapsed += delta
		f.guard_timer = maxf(0.0, f.guard_timer - delta)
		if f.guard_timer == 0.0:
			f.guard_elapsed = 0.0
			f.battler.pb_guard_active = false
			if not f.guard_caught_hit:
				# Parry Whiff: 0.45s vulnerable recovery (1.15x counter-hit) + full 3.5s base cooldown!
				f.guard_whiff_recovery_timer = bal.parry_whiff_recovery_sec
				f.guard_cd = bal.parry_cooldown_sec
				if f.fighter_state == BattleFighterNode.FighterState.GUARDING:
					f.set_fighter_state(BattleFighterNode.FighterState.RECOVERY, bal.parry_whiff_recovery_sec)
			else:
				if f.fighter_state == BattleFighterNode.FighterState.GUARDING:
					f.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE)
				# Perfect Parry keeps 1.5s refunded CD (never 0.0s); late guard / auto-guard gets full 3.5s CD
				if f.guard_was_perfect:
					f.guard_cd = maxf(f.guard_cd, bal.parry_perfect_cooldown_sec)
				else:
					f.guard_cd = bal.parry_cooldown_sec
			guard_state_changed.emit(f.is_player(), false)

	# Tick explicit state machine transitions
	if f.state_timer > 0.0:
		f.state_timer = maxf(0.0, f.state_timer - delta)
		if f.state_timer == 0.0:
			match f.fighter_state:
				BattleFighterNode.FighterState.WINDUP:
					_execute_windup_release(f)
				BattleFighterNode.FighterState.ACTIVE_ATTACK:
					f.set_fighter_state(BattleFighterNode.FighterState.RECOVERY, 0.14)
				BattleFighterNode.FighterState.DODGING:
					# Transition directly into 0.20s Dodge End-Lag (no move inputs or GRD cancels!)
					f.dodge_endlag_timer = bal.dodge_endlag_sec
					f.arena_vel_xz *= 0.28
					f.set_fighter_state(BattleFighterNode.FighterState.RECOVERY, bal.dodge_endlag_sec)
				BattleFighterNode.FighterState.RECOVERY, BattleFighterNode.FighterState.STAGGERED:
					f.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE)

	# Flush queued move the instant recovery & switch cooldown finish and reach allows!
	if f.fighter_state == BattleFighterNode.FighterState.IDLE_MOVE and f.switch_cd <= 0.0 and f.queued_move != null:
		if can_fighter_fire_move_now(f, f.queued_move, true):
			var qm := f.queued_move
			f.queued_move = null
			_begin_move_windup(f, qm)
		elif not f.battler.can_use_move(f.queued_move) or not f.battler.get_pb_ranked_block_reason(f.queued_move).is_empty():
			f.queued_move = null


func _step_manual_fighter_movement(f: BattleFighterNode, delta: float, move_input: Vector2) -> void:
	if f.dodge_iframe > 0.0:
		return
	var max_spd := f.battler.get_pb_ranked_move_speed_mps()
	if f.guard_timer > 0.0:
		max_spd *= 0.25
	elif f.is_in_attack_phase():
		max_spd *= 0.40
	var effective_input := move_input
	if effective_input.length_squared() > 0.04:
		# Manual steering always wins immediately (and cancels any idle auto-chase if moving away)
		if f.queued_move != null and not is_fighter_move_in_reach(f, f.queued_move):
			var tgt_m := _get_primary_target_for(f)
			if is_instance_valid(tgt_m):
				var toward_t := f.arena_pos_xz.direction_to(tgt_m.arena_pos_xz)
				if effective_input.normalized().dot(toward_t) < -0.25:
					f.queued_move = null
	elif f.queued_move != null and f.guard_timer <= 0.0 and not is_fighter_move_in_reach(f, f.queued_move):
		# Smart Auto-Approach: smoothly hustle in to fire the player's queued move automatically!
		var tgt_q := _get_primary_target_for(f)
		if is_instance_valid(tgt_q):
			effective_input = f.arena_pos_xz.direction_to(tgt_q.arena_pos_xz)
			max_spd *= 1.15
	var desired_vel := effective_input.limit_length(1.0) * max_spd
	f.arena_vel_xz = f.arena_vel_xz.move_toward(desired_vel, 18.0 * delta)
	if effective_input.length_squared() > 0.04:
		f.facing_xz = effective_input.normalized()
	else:
		var tgt := _get_primary_target_for(f)
		if is_instance_valid(tgt):
			f.facing_xz = f.arena_pos_xz.direction_to(tgt.arena_pos_xz)


# Over-speed opponents should still be catchable between attacks. Only limit
# retreat and circling against manual players. Pursuit and dodges keep full speed.
static func ai_spacing_speed(speed: float, manual_opponent: bool, approaching: bool, recovering: bool) -> float:
	if not manual_opponent or approaching:
		return speed
	return minf(speed, 2.8 if recovering else 4.75)


# Head casts are scheduled independently of the proxy battler's four moves.
# Keep the body in mid range, with an opening for short attacks in Overdrive.
static func guardian_spacing(controller: TripleFusionBossController, manual: bool) -> float:
	if not manual or not is_instance_valid(controller) or not controller.is_active():
		return 0.0
	return 3.0 if controller.is_apex_overdrive else 4.6


func _step_ai_fighter(f: BattleFighterNode, delta: float, allow_auto_attacks: bool, allow_auto_guard: bool) -> void:
	var actor := f.battler
	var tgt := _get_primary_target_for(f)
	if not is_instance_valid(tgt):
		return

	var ai_prof: BossAIProfile = enemy_ai_profile if (not f.is_player() and enemy_ai_profile != null) else null

	# 0. Tactical bench-swap out of 2x/4x type disadvantages (WARDEN_TACTICAL & SUPERBOSS_APEX)
	if ai_prof != null and ai_prof.allows_tactical_swap and _enemy_swap_cd <= 0.0 and not is_doubles() and f.fighter_state == BattleFighterNode.FighterState.IDLE_MOVE:
		var swap_idx := ai_prof.evaluate_tactical_bench_swap(actor, tgt.battler, enemy_roster_ref, active_enemy_roster_index)
		if swap_idx >= 0 and swap_idx != active_enemy_roster_index:
			_enemy_swap_cd = 11.0
			ai_tactical_swap_requested.emit(swap_idx, "type_disadvantage")
			return

	# 1. Reactive Dodge / Perfect Parry / Auto-Guard against incoming threats (100% AI Parity — rolled ONCE per attack UID!)
	if f.dodge_iframe <= 0.0 and f.guard_timer <= 0.0 and not f.is_in_defensive_recovery() and not f.is_mid_attack():
		for atk in active_attacks:
			if bool(atk["is_player"]) == f.is_player():
				continue
			var atk_uid: int = int(atk.get("uid", -1))
			if not _can_receive_cast(f, atk_uid):
				continue
			var atk_pos: Vector2 = atk["pos"] as Vector2
			var atk_dir: Vector2 = atk["dir"] as Vector2
			var to_me := f.arena_pos_xz - atk_pos
			var dist := to_me.length()
			var threat_dist := 2.8 if bool(atk.get("is_spread", false)) else 2.4
			if dist < threat_dist and (bool(atk.get("is_spread", false)) or to_me.normalized().dot(atk_dir) > 0.62):
				# SUPERBOSS_APEX reactive Perfect Parry (evaluated at most ONCE per attack UID — never re-rolled 60x/sec!)
				if ai_prof != null and dist < 1.65 and allow_auto_guard and f.can_activate_guard() and not f.ai_parry_evaluated_uids.has(atk_uid):
					f.ai_parry_evaluated_uids[atk_uid] = true
					if ai_prof.should_reactive_parry(atk):
						f.ai_evaluated_attack_uids[atk_uid] = true
						trigger_guard_for_fighter(f, true)
						return
				# Standard Dodge / Auto-Guard decision (evaluated at most ONCE per attack UID!)
				if f.ai_evaluated_attack_uids.has(atk_uid):
					continue
				f.ai_evaluated_attack_uids[atk_uid] = true
				var wants_dodge := ai_prof.should_dodge_incoming_attack(atk, actor) if ai_prof != null else (not bool(atk["undodgeable"]) and randf() < actor.get_pb_ranked_auto_dodge_chance())
				# Avoid wasteful fatigued double-dodges unless facing an unblockable threat
				if f.dodge_fatigue_timer > 0.0 and not bool(atk.get("unblockable", false)) and randf() < 0.65:
					wants_dodge = false
				if not bool(atk["undodgeable"]) and f.can_activate_dodge() and wants_dodge:
					var evade_dir := Vector2(-atk_dir.y, atk_dir.x) * f.ai_strafe_sign
					trigger_dodge_for_fighter(f, evade_dir)
					return
				var guard_prob := ai_prof.auto_guard_chance if ai_prof != null else 0.32
				# Respect guard strain & unblockable moves (don't blindly late-guard unblockables)
				if bool(atk.get("unblockable", false)) or f.guard_strain >= 80.0:
					guard_prob *= 0.15
				if allow_auto_guard and f.can_activate_guard() and randf() < guard_prob:
					trigger_guard_for_fighter(f, false)
					return

	# 2. Pick preferred engagement range based on queued move or best ready move (spacious 2.25x stadium arena)
	var desired_range: float = 5.20
	var desired_move: MoveVFXData = f.queued_move
	var head_range := guardian_spacing(triple_boss_controller, not f.is_player() and control_mode == ControlMode.MANUAL)
	if head_range > 0.0:
		if triple_boss_controller.is_tri_broken:
			f.arena_vel_xz = f.arena_vel_xz.move_toward(Vector2.ZERO, 16.0 * delta)
			return
		desired_range = head_range
		desired_move = null
	elif desired_move == null:
		desired_move = _pick_best_ai_move(f, tgt)
	if desired_move != null:
		if ArenaBattler.is_spread_move(desired_move):
			desired_range = 2.40
		else:
			var band := ArenaBattler.get_move_reach_band(desired_move)
			match band:
				"CLOSE":
					desired_range = 2.15
				"MID":
					desired_range = 5.40
				"LONG":
					desired_range = 9.20
				_:
					desired_range = 5.20

	# 3. Smooth arena steering (approach/kite + lateral strafe)
	if f.dodge_iframe <= 0.0:
		var to_opp := tgt.arena_pos_xz - f.arena_pos_xz
		var dist := maxf(0.01, to_opp.length())
		var fwd := to_opp / dist
		var side_v := Vector2(-fwd.y, fwd.x) * f.ai_strafe_sign
		var steer := Vector2.ZERO
		if dist > desired_range + 0.35:
			steer = (fwd * 0.85 + side_v * 0.45).normalized()
		elif dist < desired_range - 0.65:
			steer = (-fwd * 0.65 + side_v * 0.75).normalized()
		else:
			steer = side_v * 0.72
		# Weight lateral movement by body type. Near a boundary, bend the
		# approach inward rather than continually steering into the wall.
		var agility:=1.18 if actor.has_type("Flying") else (0.76 if actor.has_type("Rock") or actor.has_type("Steel") else 1.0)
		if actor.has_type("Water") and GameState.active_weather==GameState.Weather.RAIN:agility=1.14
		steer+=side_v*steer.dot(side_v)*(agility-1.0)
		var bounds:=Vector2(get_arena_half_x(),get_arena_half_z())
		var room:=bounds-f.arena_pos_xz.abs()
		for axis in 2:
			if room[axis]<1.62 and steer[axis]*f.arena_pos_xz[axis]>0.0:
				steer[axis]=-signf(f.arena_pos_xz[axis])*0.47
		steer=steer.limit_length()
		var base_speed := actor.get_pb_ranked_move_speed_mps()
		var spd_mps := base_speed * (0.25 if f.guard_timer > 0.0 else (0.45 if f.is_in_attack_phase() else 0.88))
		if base_speed > 5.40 or head_range > 0.0:
			spd_mps = ai_spacing_speed(spd_mps, not f.is_player() and control_mode == ControlMode.MANUAL,
					dist > desired_range + 0.35, desired_move == null or f.is_in_attack_phase())
		f.arena_vel_xz = f.arena_vel_xz.move_toward(steer * spd_mps, 14.0 * delta)
		f.facing_xz = fwd

	# 4. Auto-Attack firing when allowed and ready move is inside reach
	if not allow_auto_attacks:
		return
	f.ai_think_timer -= delta
	if f.ai_think_timer > 0.0:
		return
	if f.is_player():
		f.ai_think_timer = randf_range(0.35, 0.72)
	elif ai_prof != null:
		f.ai_think_timer = randf_range(ai_prof.think_min_sec * 1.15, ai_prof.think_max_sec * 1.18)
	else:
		f.ai_think_timer = randf_range(0.62, 1.12)

	if f.fighter_state == BattleFighterNode.FighterState.IDLE_MOVE and desired_move != null and can_fighter_fire_move_now(f, desired_move, true):
		_begin_move_windup(f, desired_move)


func _step_trio_boss_node_ai(f: BattleFighterNode, delta: float) -> void:
	## Coordinated AI step for each of the 3 Story-Only Trio Fusion boss nodes.
	## Each part keeps independent HP/cooldowns/positioning while TrioBossAIController
	## enforces attack-token pacing & post-hitstun breathers to prevent unavoidable stun-locks.
	var actor := f.battler
	var tgt := _get_primary_target_for(f)
	if not is_instance_valid(actor) or not is_instance_valid(tgt) or trio_boss_ai == null:
		return

	# 1. Keep every Trio Boss part tightly anchored onto its unified colossal body socket (facing player)
	if f.dodge_iframe <= 0.0:
		var form_pos := trio_boss_ai.get_formation_target_xz(f, tgt, _trio_anim_time, get_arena_half_x(), get_arena_half_z())
		f.arena_vel_xz = Vector2.ZERO
		f.sync_pos_from_xz(form_pos)
		var to_player := tgt.arena_pos_xz - f.arena_pos_xz
		if to_player.length_squared() > 0.01:
			f.facing_xz = to_player.normalized()

	# 2. Coordinated attack dispatch (strictly gated by TrioBossAIController!)
	f.ai_think_timer -= delta
	if f.ai_think_timer > 0.0:
		return
	f.ai_think_timer = randf_range(0.32, 0.58)
	if not trio_boss_ai.can_node_initiate_attack(f, enemy_fighters, tgt):
		return

	var desired_move := _pick_best_ai_move(f, tgt)
	if desired_move != null and can_fighter_fire_move_now(f, desired_move, true):
		_begin_move_windup(f, desired_move)
		trio_boss_ai.notify_node_attack_started(f, enemy_fighters)
	elif desired_move != null and can_fighter_fire_move_now(f, desired_move, false):
		# Nudge the unified boss body forward toward the player if only melee moves are ready!
		var to_p := (tgt.arena_pos_xz - trio_boss_ai.unified_boss_center_xz).normalized()
		trio_boss_ai.unified_boss_center_xz += to_p * (actor.get_pb_ranked_move_speed_mps() * 0.45 * delta)


func _pick_best_ai_move(fighter: BattleFighterNode, target: BattleFighterNode) -> MoveVFXData:
	var actor := fighter.battler
	if not is_instance_valid(actor) or actor.moves.is_empty():
		return null
	var opp := target.battler if is_instance_valid(target) else null
	var dist := fighter.arena_pos_xz.distance_to(target.arena_pos_xz) if is_instance_valid(target) else 3.0
	var opps_alive := _get_opponents_for(fighter).size()
	var best_mv: MoveVFXData = null
	var best_score: float = -9999.0

	for i in range(actor.moves.size()):
		var mv: MoveVFXData = actor.moves[i]
		if mv == null or not actor.can_use_move(mv) or not actor.get_pb_ranked_block_reason(mv).is_empty():
			continue
		# Don't spend the gaps between attacks repeatedly refreshing Tailwind
		# or defensive screens. A teammate may have set it up in doubles.
		if mv.category == MoveVFXData.Category.STATUS and not mv.sets_screen.is_empty():
			if GameState.has_side_screen(actor.get_battle_side(), mv.sets_screen):
				continue
			if mv.sets_screen == "aurora_veil" and GameState.active_weather != GameState.Weather.SNOW:
				continue
		var score: float = 0.0
		if mv.category != MoveVFXData.Category.STATUS:
			var eff_pwr: float = float(maxi(20, mv.power))
			if mv.is_multi_hit:
				var exp_hits: float = 3.15 if (mv.min_hits == 2 and mv.max_hits == 5) else (float(maxi(1, mv.min_hits) + maxi(1, mv.max_hits)) * 0.5)
				eff_pwr *= exp_hits
			score = 24.0 + eff_pwr * 0.55
			var eff_elem: String = str(actor.get_effective_move_type(mv))
			var is_stab: bool = false
			for t in actor.types:
				if str(t).to_lower() == eff_elem.to_lower():
					is_stab = true
					break
			if is_stab:
				score *= 1.28
			var off_stat: float = float(actor.atk if mv.category == MoveVFXData.Category.PHYSICAL else actor.sp_atk)
			var alt_stat: float = float(actor.sp_atk if mv.category == MoveVFXData.Category.PHYSICAL else actor.atk)
			score *= clampf(off_stat / maxf(1.0, (off_stat + alt_stat) * 0.5), 0.88, 1.14)
			if is_instance_valid(opp):
				var eff: float = float(actor.get_type_effectiveness(eff_elem, opp, mv.move_id))
				# A selected head may have changed since the previous hit. Keep manual orders intact.
				if fighter.is_player() and is_instance_valid(triple_boss_controller) and triple_boss_controller.is_active():
					eff = actor.get_type_effectiveness(eff_elem, [triple_boss_controller.get_active_head_element_type()], mv.move_id)
				if fighter.is_player() and eff <= 0.0:
					continue
				score = -90.0 if eff <= 0.0 else (score * eff)
				if is_doubles() and opps_alive >= 2 and ArenaBattler.is_spread_move(mv):
					score *= 1.35 # Spread AoE shines in 2v2 Doubles!
		elif ArenaBattler.is_heal_move(mv):
			score = 95.0 if float(actor.hp) / float(maxi(1, actor.max_hp)) < 0.48 else -45.0
		elif ArenaBattler.is_evasion_decoy_move(mv):
			score = 38.0 if active_decoys.size() < 2 else -25.0
		elif mv.grants_protect:
			score = 22.0 if not active_attacks.is_empty() else -35.0
		elif ArenaBattler.is_stat_boost_move(mv):
			score = 48.0 if actor.pb_stat_boost_uses_this_switch == 0 else 16.0
		elif not mv.timed_target_debuff.is_empty() and is_instance_valid(opp):
			var d_stat: String = str(mv.timed_target_debuff.get("stat", "atk")).strip_edges().to_lower()
			var stage_ok: bool = int(opp.get_stat_stage(d_stat)) > -2
			score = 26.0 if (not opp.has_timed_stat_debuff(d_stat) and stage_ok) else -35.0
		elif not mv.target_stat_changes.is_empty() and is_instance_valid(opp):
			var can_drop: bool = false
			for sk in mv.target_stat_changes.keys():
				var st_key: String = str(sk).strip_edges().to_lower()
				if int(mv.target_stat_changes[sk]) < 0 and int(opp.get_stat_stage(st_key)) > -2:
					can_drop = true
					break
			score = 26.0 if can_drop else -35.0
		elif mv.inflicts_status != ArenaBattler.StatusCondition.NONE and is_instance_valid(opp):
			score = 34.0 if opp.status == ArenaBattler.StatusCondition.NONE else -40.0
		else:
			score = 18.0
		# Only reward immediate reach for positive-value offensive moves so AI never spams useless mid-range debuffs
		var reach := ArenaBattler.get_move_reach_meters(mv)
		if mv.category != MoveVFXData.Category.STATUS and score > 0.0 and dist <= reach:
			score += 10.0
		if not fighter.is_player() and enemy_ai_profile != null:
			var cur_w := int(GameState.active_weather) if GameState != null else 0
			score += enemy_ai_profile.score_move_tactical_bonus(actor, opp, mv, target, _battle_elapsed_sec, cur_w)
		score += randf_range(-5.0, 5.0)
		if score > best_score:
			best_score = score
			best_mv = mv
	return best_mv


func _integrate_all_fighters(delta: float) -> void:
	var half_x := get_arena_half_x()
	var half_z := get_arena_half_z()
	var alive_fighters: Array[BattleFighterNode] = []
	for f in get_all_fighters():
		if f.is_alive():
			f.step_character_movement(delta, half_x, half_z)
			if f.dodge_iframe > 0.0:
				f.arena_vel_xz *= pow(0.35, delta)
			alive_fighters.append(f)

	# Lock all 3 Trio Boss parts (including shattered 0% HP heads!) rigidly onto their unified body sockets
	if is_story_trio_boss() and trio_boss_ai != null:
		var bc := trio_boss_ai.unified_boss_center_xz
		for ef in enemy_fighters:
			if is_instance_valid(ef):
				var off := TrioBossAIController.get_unified_part_offset_xz(ef.slot_index)
				ef.sync_pos_from_xz(Vector2(clampf(bc.x + off.x, -half_x + 1.0, half_x - 1.0), clampf(bc.y + off.y, -half_z + 1.0, half_z - 1.0)))

	# Soft anti-overlap separation between all active fighters (2 in 1v1, up to 4 in 2v2; skip enemy-enemy push inside unified 1v3 boss!)
	for i in range(alive_fighters.size()):
		for j in range(i + 1, alive_fighters.size()):
			var a := alive_fighters[i]
			var b := alive_fighters[j]
			if is_story_trio_boss() and a.side == 1 and b.side == 1:
				continue
			var sep := b.arena_pos_xz - a.arena_pos_xz
			var d := sep.length()
			var min_d := 1.05 if (a.side == b.side) else (1.85 if is_story_trio_boss() else 0.95)
			if d < min_d:
				var push_dir := (sep / d) if d > 0.001 else Vector2.RIGHT
				var push_amt := (min_d - d) * 0.5
				if is_story_trio_boss() and (a.side == 1 or b.side == 1):
					# Keep colossal boss anchored; deflect player gently around boss hitbox
					var pf_n := a if a.side == 0 else b
					var away := -push_dir if a.side == 0 else push_dir
					pf_n.sync_pos_from_xz(Vector2(clampf(pf_n.arena_pos_xz.x + away.x * (min_d - d), -half_x, half_x), clampf(pf_n.arena_pos_xz.y + away.y * (min_d - d), -half_z, half_z)))
				else:
					a.sync_pos_from_xz(Vector2(clampf(a.arena_pos_xz.x - push_dir.x * push_amt, -half_x, half_x), clampf(a.arena_pos_xz.y - push_dir.y * push_amt, -half_z, half_z)))
					b.sync_pos_from_xz(Vector2(clampf(b.arena_pos_xz.x + push_dir.x * push_amt, -half_x, half_x), clampf(b.arena_pos_xz.y + push_dir.y * push_amt, -half_z, half_z)))


func _step_decoys(delta: float) -> void:
	for i in range(active_decoys.size() - 1, -1, -1):
		var d: Dictionary = active_decoys[i]
		d["life"] = float(d["life"]) - delta
		var owner := d.get("owner") as BattleFighterNode
		if float(d["life"]) <= 0.0 or not is_instance_valid(owner) or not owner.is_alive():
			active_decoys.remove_at(i)


func _step_beam_clash(delta: float) -> void:
	if active_beam_clash.is_empty():
		return
	var p_pow: float = float(active_beam_clash["player_power"])
	var e_pow: float = float(active_beam_clash["enemy_power"])
	var total: float = maxf(1.0, p_pow + e_pow)
	var p_fighter: BattleFighterNode = active_beam_clash.get("player_fighter") as BattleFighterNode
	var e_fighter: BattleFighterNode = active_beam_clash.get("enemy_fighter") as BattleFighterNode
	if not is_instance_valid(p_fighter) or not is_instance_valid(e_fighter) \
			or p_fighter.field_generation != int(active_beam_clash.get("player_generation", p_fighter.field_generation)) \
			or e_fighter.field_generation != int(active_beam_clash.get("enemy_generation", e_fighter.field_generation)):
		active_beam_clash.clear()
		return
	var p_origin: Vector2 = p_fighter.arena_pos_xz if is_instance_valid(p_fighter) else player_pos
	var e_origin: Vector2 = e_fighter.arena_pos_xz if is_instance_valid(e_fighter) else enemy_pos

	# Higher Base Power beam pushes the glowing clash core toward the weaker fighter!
	var push_bias: float = (p_pow - e_pow) / total
	var pos: Vector2 = active_beam_clash["pos"] as Vector2
	var axis := p_origin.direction_to(e_origin)
	pos += axis * (push_bias * 4.5 * delta)
	active_beam_clash["pos"] = pos
	active_beam_clash["timer"] = float(active_beam_clash["timer"]) - delta

	if float(active_beam_clash["timer"]) <= 0.0:
		var winner_is_player: bool = p_pow >= e_pow
		var win_mv: MoveVFXData = active_beam_clash["player_move"] if winner_is_player else active_beam_clash["enemy_move"]
		var win_f: BattleFighterNode = p_fighter if winner_is_player else e_fighter
		var lose_f: BattleFighterNode = e_fighter if winner_is_player else p_fighter
		var win_pos := lose_f.arena_pos_xz if is_instance_valid(lose_f) else pos
		active_beam_clash.clear()
		beam_clash_resolved.emit(winner_is_player, pos)
		if is_instance_valid(win_f) and is_instance_valid(lose_f) and win_f.is_alive() and lose_f.is_alive() and win_mv != null:
			var clash_scale := 1.15 * _get_enemy_damage_scale(win_f, lose_f)
			var clash_res := win_f.battler.resolve_pb_ranked_hit(win_mv, lose_f.battler, clash_scale)
			var kb_dir := (e_origin - p_origin).normalized() * (1.0 if winner_is_player else -1.0)
			lose_f.arena_vel_xz += kb_dir * 4.8
			lose_f.hit_stun_timer = maxf(lose_f.hit_stun_timer, 0.25)
			attack_landed.emit(winner_is_player, win_mv, clash_res, win_pos, false)
			fighter_attack_landed.emit(win_f, lose_f, win_mv, clash_res, win_pos, false)
			log_event.emit("⚡ BEAM CLASH! %s overwhelmed the clash!" % win_f.battler.display_name)


func _step_attacks(delta: float) -> void:
	# A switch cancels the outgoing caster's remaining ticks and projectiles.
	# Cull spent casts before resolving clashes, without mutating the array inside a hit callback.
	for index in range(active_attacks.size() - 1, -1, -1):
		var pending := active_attacks[index]
		var source := pending.get("attacker") as BattleFighterNode
		if not is_instance_valid(source) or source.field_generation != int(pending.get("source_generation", source.field_generation)):
			active_attacks.remove_at(index)
			continue
		if not _first_valid_attack.is_empty():
			var targets := _get_opponents_for(source, int(pending.get("uid", -1)))
			if targets.is_empty():
				active_attacks.remove_at(index)
			elif not targets.has(pending.get("target_fighter")):
				pending["target_fighter"] = targets[0]
	if active_attacks.is_empty():
		for f in get_all_fighters():
			f.guarded_attack_uids.clear()
			f.perfect_parried_attack_uids.clear()
			f.ai_evaluated_attack_uids.clear()
			f.ai_parry_evaluated_uids.clear()
		return

	# 1. Check opposing Beam-vs-Beam Clashes & head-on Lunge-vs-Lunge Bounce Clashes!
	var consumed: Dictionary = {}
	for i in range(active_attacks.size()):
		if consumed.has(i):
			continue
		var a: Dictionary = active_attacks[i]
		for j in range(i + 1, active_attacks.size()):
			if consumed.has(j):
				continue
			var b: Dictionary = active_attacks[j]
			if bool(a["is_player"]) == bool(b["is_player"]):
				continue
			var pos_a: Vector2 = a["pos"] as Vector2
			var pos_b: Vector2 = b["pos"] as Vector2
			var dist := pos_a.distance_to(pos_b)

			# BEAM vs BEAM -> Dramatic Mid-Air Beam Clash (neither damages target while clashing!)
			if str(a["kind"]) == "beam" and str(b["kind"]) == "beam" and dist <= BEAM_CLASH_RADIUS_M and active_beam_clash.is_empty():
				var mid := (pos_a + pos_b) * 0.5
				var p_atk := a if bool(a["is_player"]) else b
				var e_atk := b if bool(a["is_player"]) else a
				active_beam_clash = {
					"pos": mid,
					"player_fighter": p_atk["attacker"],
					"enemy_fighter": e_atk["attacker"],
					"player_generation": p_atk["attacker"].field_generation,
					"enemy_generation": e_atk["attacker"].field_generation,
					"player_power": float(p_atk["base_power"]),
					"enemy_power": float(e_atk["base_power"]),
					"player_move": p_atk["move"],
					"enemy_move": e_atk["move"],
					"player_color": p_atk["color"],
					"enemy_color": e_atk["color"],
					"timer": BEAM_CLASH_DURATION_SEC,
					"max_timer": BEAM_CLASH_DURATION_SEC,
				}
				consumed[i] = true
				consumed[j] = true
				beam_clash_started.emit(mid, float(p_atk["base_power"]), float(e_atk["base_power"]))
				log_event.emit("⚡ BEAM CLASH! Higher Base Power pushes the clash!")
				break

			# LUNGE vs LUNGE -> Head-on Bounce Clash with ZERO damage, sparks & metallic clang!
			if str(a["kind"]) == "lunge" and str(b["kind"]) == "lunge" and dist <= LUNGE_CLASH_RADIUS_M:
				var fa: BattleFighterNode = a["attacker"] as BattleFighterNode
				var fb: BattleFighterNode = b["attacker"] as BattleFighterNode
				var mid_l := (pos_a + pos_b) * 0.5
				var push_axis := (fb.arena_pos_xz - fa.arena_pos_xz).normalized() if (is_instance_valid(fa) and is_instance_valid(fb)) else Vector2.RIGHT
				if push_axis.length_squared() < 0.01:
					push_axis = Vector2.RIGHT
				if is_instance_valid(fa):
					fa.arena_vel_xz = -push_axis * 5.8
					fa.set_fighter_state(BattleFighterNode.FighterState.RECOVERY, 0.22)
				if is_instance_valid(fb):
					fb.arena_vel_xz = push_axis * 5.8
					fb.set_fighter_state(BattleFighterNode.FighterState.RECOVERY, 0.22)
				consumed[i] = true
				consumed[j] = true
				lunge_clash_triggered.emit(mid_l)
				log_event.emit("⚔ CLASH! Both close lunges bounced back (0 damage)!")
				break

	var half_x := get_arena_half_x()
	var half_z := get_arena_half_z()

	# 2. Advance surviving attacks & check physical Decoy / Fighter collisions
	for i in range(active_attacks.size() - 1, -1, -1):
		if consumed.has(i):
			active_attacks.remove_at(i)
			continue
		var atk: Dictionary = active_attacks[i]
		var uid: int = int(atk["uid"])
		var is_p: bool = bool(atk["is_player"])
		var kind: String = str(atk["kind"])
		var is_spread: bool = bool(atk.get("is_spread", false))
		var is_sustained: bool = bool(atk.get("is_sustained", false))
		var mv: MoveVFXData = atk["move"] as MoveVFXData
		var src_f: BattleFighterNode = atk.get("attacker") as BattleFighterNode
		if not is_instance_valid(src_f) or not src_f.is_alive():
			active_attacks.remove_at(i)
			continue

		var primary_tgt: BattleFighterNode = atk.get("target_fighter") as BattleFighterNode
		if not is_instance_valid(primary_tgt) or not primary_tgt.is_alive():
			primary_tgt = _get_primary_target_for(src_f)
			atk["target_fighter"] = primary_tgt

		# Move hitbox according to attack archetype
		var before_step:Vector2=atk["pos"]
		if kind == "lunge":
			atk["pos"] = src_f.arena_pos_xz + (atk["dir"] as Vector2) * 0.55
		elif is_spread:
			# PB Ranked radial AoE shockwave: expands cleanly around the caster's origin area (zero homing onto enemy!)
			var prog := clampf(1.0 - (float(atk["life"]) / maxf(0.01, float(atk["max_life"]))), 0.0, 1.0)
			atk["pos"] = atk["origin"] as Vector2
			atk["radius"] = lerpf(0.90, float(atk["max_radius"]), prog)
		else:
			if bool(atk["undodgeable"]) and is_instance_valid(primary_tgt):
				var home_dir := (atk["pos"] as Vector2).direction_to(primary_tgt.arena_pos_xz)
				if home_dir.length_squared() > 0.001:
					atk["dir"] = home_dir
			atk["pos"] = (atk["pos"] as Vector2) + (atk["dir"] as Vector2) * float(atk["speed"]) * delta

		atk["life"] = float(atk["life"]) - delta

		# 2a. Check Double Team physical pixel decoy interception (shots & beams!)
		if not is_spread and not bool(atk["undodgeable"]) and kind in ["projectile", "beam"]:
			var blocked_by_decoy := false
			for di in range(active_decoys.size() - 1, -1, -1):
				var dec: Dictionary = active_decoys[di]
				if bool(dec["is_player"]) == is_p:
					continue
				var dec_pos: Vector2 = dec["pos"] as Vector2
				if _point_to_segment_dist(dec_pos,before_step,atk["pos"]) <= (float(atk["radius"]) + float(dec["radius"])):
					active_decoys.remove_at(di)
					decoy_intercepted.emit(bool(dec["is_player"]), dec_pos, mv)
					attack_missed.emit(is_p, mv, dec_pos, "decoy")
					log_event.emit("✨ A Double Team decoy intercepted %s!" % mv.display_name)
					blocked_by_decoy = true
					break
			if blocked_by_decoy:
				active_attacks.remove_at(i)
				continue

		# 2b. Evaluate hits against candidate opposing fighters
		var opps := _get_opponents_for(src_f, uid)
		var spread_mult: float = ArenaBattler.PB_DOUBLES_SPREAD_MULT if (is_spread and is_multi_enemy_format() and opps.size() >= 2) else 1.0
		var remove_atk := false

		for def_f in opps:
			var def_key := def_f.get_instance_id()
			var atk_pos: Vector2 = atk["pos"] as Vector2
			var hit_check_dist: float
			if is_sustained:
				# Sustained beam checks distance from defender to beam line segment (origin -> current beam tip)
				hit_check_dist = _point_to_segment_dist(def_f.arena_pos_xz, atk["origin"] as Vector2, atk_pos)
			elif not is_spread:
				hit_check_dist = _point_to_segment_dist(def_f.arena_pos_xz,before_step,atk_pos)
			else:
				hit_check_dist = atk_pos.distance_to(def_f.arena_pos_xz)

			var eff_hit_rad: float = float(atk["radius"]) + HIT_RADIUS_M * 0.5
			# Ash Veil: -20% enemy projectile tracking / effective hit window in Volcanic Ashfall
			if kind == "projectile" and is_instance_valid(def_f.battler) and def_f.battler.has_ability("ash_veil") and GameState != null and GameState.active_battle_overworld_weather == "volcanic_ashfall":
				eff_hit_rad *= float(AbilityManager.get_ability_data("ash_veil").get("enemy_proj_tracking_mult", 0.80))
			if hit_check_dist > eff_hit_rad:
				continue

			# Dodge invulnerability frames
			if def_f.dodge_iframe > 0.0 and not bool(atk["undodgeable"]):
				if not is_p and def_f.is_player() and bool(atk.get("is_tri_convergence", false)) and is_instance_valid(triple_boss_controller) and triple_boss_controller.is_active():
					triple_boss_controller.notify_tri_convergence_countered("dodge")
					if is_instance_valid(src_f) and src_f.is_alive():
						src_f.windup_move = null
						src_f.set_fighter_state(BattleFighterNode.FighterState.STAGGERED, TripleFusionBossController.TRI_BREAK_STAGGER_DURATION)
						src_f.hit_stun_timer = maxf(src_f.hit_stun_timer, TripleFusionBossController.TRI_BREAK_STAGGER_DURATION)
					attack_missed.emit(is_p, mv, atk_pos, "dodged")
					log_event.emit("⚡ TRI-CONVERGENCE DODGED! Boss TRI-BROKEN 2.5s (1.5× DMG)!")
					remove_atk = true
					break
				if not is_spread and not is_sustained:
					attack_missed.emit(is_p, mv, atk_pos, "dodged")
					log_event.emit("%s dodged %s!" % [def_f.battler.display_name, mv.display_name])
					remove_atk = true
					break
				continue

			# Sustained Multi-Tick Beam: tick up to 3 times across beam lifetime
			# Tick #1 triggers normal procs/Life Orb/Focus Sash; ticks #2-#3 only deal split damage so 1 beam never triple-procs!
			if is_sustained:
				var tick_map: Dictionary = atk["beam_hits_per_target"] as Dictionary
				var st: Dictionary = tick_map.get(def_key, { "ticks": 0, "cd": 0.0 }) as Dictionary
				st["cd"] = maxf(0.0, float(st["cd"]) - delta)
				if int(st["ticks"]) >= int(atk["beam_ticks_total"]) or float(st["cd"]) > 0.0:
					tick_map[def_key] = st
					continue
				st["ticks"] = int(st["ticks"]) + 1
				st["cd"] = float(atk["beam_tick_interval"])
				tick_map[def_key] = st
				var tick_mult := 1.0 / float(maxi(1, int(atk["beam_ticks_total"])))
				var is_followup_tick := int(st["ticks"]) > 1
				_apply_attack_hit(src_f, def_f, atk, tick_mult, is_followup_tick)
				continue

			# Single-hit projectile / lunge / spread AoE
			var hit_map: Dictionary = atk["hit_targets"] as Dictionary
			if hit_map.has(def_key):
				continue
			hit_map[def_key] = true
			_apply_attack_hit(src_f, def_f, atk, spread_mult)
			if not is_spread:
				remove_atk = true
				break

		if remove_atk:
			active_attacks.remove_at(i)
			continue

		if float(atk["life"]) <= 0.0 or absf((atk["pos"] as Vector2).x) > half_x + 1.6 or absf((atk["pos"] as Vector2).y) > half_z + 1.6:
			if (atk["hit_targets"] as Dictionary).is_empty() and (atk["beam_hits_per_target"] as Dictionary).is_empty():
				attack_missed.emit(is_p, mv, atk["pos"] as Vector2, "missed")
			active_attacks.remove_at(i)

	# Prune expired attack UIDs from fighters' multi-tick Guard lock dictionaries
	var live_uids: Dictionary = {}
	for atk in active_attacks:
		live_uids[int(atk["uid"])] = true
	for f in get_all_fighters():
		f.prune_guarded_attacks(live_uids)


static func is_attack_unblockable(atk: Dictionary, src_f: BattleFighterNode, mv: MoveVFXData) -> bool:
	if bool(atk.get("unblockable", false)):
		return true
	if mv != null and (mv.bypasses_protect or mv.power >= 120):
		return true
	if is_instance_valid(src_f) and is_instance_valid(src_f.battler) and mv != null:
		if mv.is_contact and src_f.battler.has_ability("unseen_fist"):
			return true
		if src_f.battler.is_primal_awakened and mv.power >= 95:
			return true
	return false


func _get_enemy_damage_scale(src_f: BattleFighterNode, def_f: BattleFighterNode, mv: MoveVFXData = null) -> float:
	if not is_instance_valid(src_f) or not is_instance_valid(def_f):
		return 1.0
	if not is_instance_valid(src_f.battler) or not is_instance_valid(def_f.battler):
		return 1.0

	var src_lv: int = maxi(1, src_f.battler.level)
	var def_lv: int = maxi(1, def_f.battler.level)
	var is_hard: bool = DifficultyManager.is_hard_mode()

	# 1. Player Attacking Enemy: reward level advantage (+4.5%/level up to 1.45x) and crisp type-advantage dominance!
	if src_f.is_player() and not def_f.is_player():
		var p_mult: float = 1.0
		if src_lv > def_lv:
			var lv_gain: float = float(src_lv - def_lv)
			p_mult *= clampf(1.0 + lv_gain * (0.025 if is_hard else 0.048), 1.0, 1.48)
		if (not is_hard) and mv != null and mv.category != MoveVFXData.Category.STATUS and mv.power > 0:
			var eff: float = src_f.battler.get_type_effectiveness(src_f.battler.get_effective_move_type(mv), def_f.battler, mv.move_id)
			if eff >= 2.0:
				p_mult *= 1.25
		return p_mult

	if src_f.is_player() or not def_f.is_player():
		return 1.0

	# 2. Enemy Attacking Player: smooth fair pacing + strong level-superiority protection so lower-level foes
	#    (e.g. 6 levels below the player) NEVER shred a higher-level Pokemon!
	var is_super_tier := enemy_ai_profile != null and enemy_ai_profile.tier >= BossAIProfile.Tier.SUPERBOSS_APEX
	var is_boss_tier := enemy_ai_profile != null and enemy_ai_profile.tier >= BossAIProfile.Tier.WARDEN_TACTICAL
	var is_alpha_foe := src_f.battler.is_alpha
	var is_standard_wild := is_wild_relaxed_timer and (not is_boss_tier) and (not is_alpha_foe)
	var mult := DifficultyManager.get_enemy_damage_multiplier(is_boss_tier, is_standard_wild)

	if is_standard_wild:
		mult *= DifficultyManager.get_wild_level_damage_scale(def_lv)
	elif not is_hard:
		if is_super_tier:
			mult *= 0.90
		elif is_boss_tier:
			# Smooth Warden progression cushion (0.50x in early Act 1 -> 0.78x by Act 3) so same-level type advantage wins cleanly!
			var t_w := clampf(float(def_lv - 10) / 45.0, 0.0, 1.0)
			mult *= lerpf(0.50, 0.78, t_w)
		elif not is_alpha_foe:
			# Standard Gym / Route Trainers: fair 0.58x early -> 0.78x mid/late
			var t_tr := clampf(float(def_lv - 10) / 26.0, 0.0, 1.0)
			mult *= lerpf(0.58, 0.78, t_tr)

	# Level-advantage defense cushion: when player's Pokemon outlevels the foe, enemy damage falls off sharply!
	if def_lv > src_lv:
		var lv_adv: float = float(def_lv - src_lv)
		if is_hard:
			mult *= clampf(1.0 - lv_adv * 0.035, 0.62, 1.0)
		else:
			mult *= clampf(1.0 - lv_adv * 0.068, 0.40, 1.0)
	return mult


func _apply_attack_hit(src_f: BattleFighterNode, def_f: BattleFighterNode, atk: Dictionary, damage_scale: float, is_followup_beam_tick: bool = false) -> void:
	var uid: int = int(atk["uid"])
	var mv: MoveVFXData = atk["move"] as MoveVFXData
	var bal := BalanceConfig.get_active()
	var is_unblockable: bool = is_attack_unblockable(atk, src_f, mv)
	var was_guarding_raw: bool = def_f.is_guarding_attack(uid)
	var is_parry_continuation: bool = is_followup_beam_tick and def_f.is_perfect_parried_attack(uid)
	var is_perfect_parry: bool = (
		was_guarding_raw
		and not is_parry_continuation
		and not def_f.guard_caught_hit
		and def_f.guard_was_manual
		and def_f.guard_elapsed <= bal.perfect_parry_window_sec
	)
	var any_perfect_parry: bool = is_perfect_parry or is_parry_continuation
	var is_late_guard: bool = was_guarding_raw and (not any_perfect_parry) and (not is_unblockable)
	var guard_bypassed_unblockable: bool = was_guarding_raw and (not any_perfect_parry) and is_unblockable
	var is_whiff_counter: bool = (not was_guarding_raw) and (not is_parry_continuation) and def_f.guard_whiff_recovery_timer > 0.0

	var prev_guard_flag := def_f.battler.pb_guard_active
	var prev_perfect_flag := def_f.battler.pb_perfect_parry_active
	var prev_counter_flag := def_f.battler.pb_whiff_counter_active
	def_f.battler.pb_perfect_parry_active = any_perfect_parry
	def_f.battler.pb_guard_active = is_late_guard
	def_f.battler.pb_whiff_counter_active = is_whiff_counter

	var is_triple_boss_target: bool = (
		src_f.is_player()
		and not def_f.is_player()
		and is_instance_valid(triple_boss_controller)
		and triple_boss_controller.is_active()
	)
	if is_triple_boss_target:
		def_f.battler.types = [triple_boss_controller.get_active_head_element_type()]

	var eff_damage_scale := damage_scale * _get_enemy_damage_scale(src_f, def_f, mv)

	var prev_tb_supp := def_f.battler._suppress_faint_for_triple_boss
	def_f.battler._suppress_faint_for_triple_boss = is_triple_boss_target
	var res := src_f.battler.resolve_pb_ranked_hit(mv, def_f.battler, eff_damage_scale, is_followup_beam_tick, uid)
	def_f.battler._suppress_faint_for_triple_boss = prev_tb_supp
	def_f.battler.pb_guard_active = prev_guard_flag
	def_f.battler.pb_perfect_parry_active = prev_perfect_flag
	def_f.battler.pb_whiff_counter_active = prev_counter_flag

	if is_triple_boss_target:
		var raw_dealt: int = int(res.get("damage", 0))
		if raw_dealt > 0:
			var hres := triple_boss_controller.apply_damage_to_targeted_head(raw_dealt, mv)
			res["damage"] = int(hres.get("damage", raw_dealt))
			res["head_index"] = int(hres.get("head_index", triple_boss_controller.active_target_index))
			res["head_broken"] = bool(hres.get("head_broken", false))
			res["was_tri_broken"] = bool(hres.get("was_tri_broken", false))
			res["apex_overdrive"] = bool(hres.get("apex_overdrive", false))
		def_f.battler.max_hp = triple_boss_controller.get_total_max_hp()
		def_f.battler.hp = triple_boss_controller.get_total_hp()
		if def_f.battler.hp > 0:
			if def_f.battler.state == ArenaBattler.State.FAINT:
				def_f.battler.state = ArenaBattler.State.IDLE
			def_f.battler.types = [triple_boss_controller.get_active_head_element_type()]
			def_f.battler.hp_changed.emit(def_f.battler.hp, def_f.battler.max_hp)
		else:
			def_f.battler.hp_changed.emit(0, def_f.battler.max_hp)
			def_f.battler._handle_faint(src_f.battler)

	var was_protected: bool = bool(res.get("blocked_by_protect", false))
	res["perfect_parry"] = any_perfect_parry
	res["late_guard"] = is_late_guard
	res["whiff_counter_hit"] = is_whiff_counter
	res["unblockable_bypassed"] = guard_bypassed_unblockable
	res["guard_broken"] = false

	var kb_mult: float = 0.0 if any_perfect_parry else (0.25 if (is_late_guard or was_protected) else (1.20 if is_whiff_counter else 1.0))
	var kb_dir: Vector2 = (atk["dir"] as Vector2).normalized()
	if kb_dir.length_squared() < 0.01:
		kb_dir = src_f.arena_pos_xz.direction_to(def_f.arena_pos_xz)
	def_f.arena_vel_xz += kb_dir * (3.2 * kb_mult)

	if is_perfect_parry:
		# Section 1B Perfect Parry (<= 0.18s): refund CD down to 1.5s (NEVER 0.0s!), refund 20% move CDs,
		# stagger attacker 0.6s UNLESS attacker has 6.0s stagger_immune_timer active!
		def_f.register_perfect_parried_attack(uid)
		def_f.guard_was_perfect = true
		def_f.guard_cd = bal.parry_perfect_cooldown_sec
		var attacker_staggered := false
		if is_instance_valid(src_f) and src_f.is_alive():
			if not src_f.is_player() and def_f.is_player() and bool(atk.get("is_tri_convergence", false)) and is_instance_valid(triple_boss_controller) and triple_boss_controller.is_active():
				triple_boss_controller.notify_tri_convergence_countered("parry")
				src_f.windup_move = null
				src_f.set_fighter_state(BattleFighterNode.FighterState.STAGGERED, TripleFusionBossController.TRI_BREAK_STAGGER_DURATION)
				src_f.hit_stun_timer = maxf(src_f.hit_stun_timer, TripleFusionBossController.TRI_BREAK_STAGGER_DURATION)
				src_f.arena_vel_xz = -kb_dir * 4.8
				attacker_staggered = true
			elif src_f.stagger_immune_timer <= 0.0:
				src_f.windup_move = null
				src_f.set_fighter_state(BattleFighterNode.FighterState.STAGGERED, bal.parry_attacker_stagger_sec)
				src_f.hit_stun_timer = maxf(src_f.hit_stun_timer, bal.parry_attacker_stagger_sec)
				src_f.stagger_immune_timer = bal.parry_stagger_immune_sec
				src_f.arena_vel_xz = -kb_dir * 4.4
				attacker_staggered = true
			else:
				src_f.arena_vel_xz = -kb_dir * 2.0
		if is_instance_valid(def_f.battler):
			def_f.battler.refund_active_cooldowns_pct(bal.parry_cooldown_refund_pct)
		res["attacker_staggered"] = attacker_staggered
		perfect_guard_triggered.emit(def_f.is_player())
		fighter_perfect_guard_triggered.emit(src_f, def_f)
		var effect := "%.1fs stagger" % bal.parry_attacker_stagger_sec if attacker_staggered else "Stagger resisted"
		log_event.emit("⚡ %s · PERFECT PARRY! %s · -%d%% CD" % [
			("Ally " if def_f.is_player() else "Foe ") + def_f.battler.display_name, effect, roundi(100.0 * bal.parry_cooldown_refund_pct)])
	elif is_parry_continuation:
		# Follow-up ticks of an already Perfect-Parried sustained beam stay fully negated (0 dmg, 0 strain, CD preserved)
		pass
	elif is_late_guard:
		# Late Guard: 65% mitigation (35% chip) + builds guard_strain (100 max -> 1.0s Guard-Break!)
		def_f.register_guarded_attack(uid)
		var strain_gain: float = clampf(24.0 + float(mv.power if mv != null else 50) * 0.32, 26.0, 58.0) * clampf(damage_scale, 0.35, 1.5)
		def_f.guard_strain = minf(bal.guard_strain_max, def_f.guard_strain + strain_gain)
		def_f.guard_strain_decay_delay = bal.guard_strain_decay_delay_sec
		if def_f.guard_strain >= bal.guard_strain_max:
			# GUARD-BREAK! 1.0s stagger + full 3.5s parry cooldown + shatter SFX/HUD flash
			def_f.guard_strain = 0.0
			def_f.guard_timer = 0.0
			def_f.guard_elapsed = 0.0
			def_f.battler.pb_guard_active = false
			def_f.guard_cd = bal.parry_cooldown_sec
			def_f.windup_move = null
			def_f.set_fighter_state(BattleFighterNode.FighterState.STAGGERED, bal.guard_break_stagger_sec)
			def_f.hit_stun_timer = maxf(def_f.hit_stun_timer, bal.guard_break_stagger_sec)
			res["guard_broken"] = true
			guard_state_changed.emit(def_f.is_player(), false)
			guard_break_triggered.emit(def_f.is_player(), def_f.arena_pos_xz)
			log_event.emit("💥 GUARD-BREAK! %s's guard shattered (1.0s stagger)!" % def_f.battler.display_name)
		else:
			log_event.emit("🛡 %s · LATE GUARD! -%d%% DMG · Strain %d/%d" % [
				("Ally " if def_f.is_player() else "Foe ") + def_f.battler.display_name, roundi(100.0 * (1.0 - ArenaBattler.PB_GUARD_DAMAGE_MULT)),
				floori(def_f.guard_strain), ceili(bal.guard_strain_max)])
	elif guard_bypassed_unblockable:
		# Unblockable / Primal Red-Telegraph bypassed standard Late Guard!
		def_f.guard_timer = 0.0
		def_f.guard_elapsed = 0.0
		def_f.battler.pb_guard_active = false
		def_f.guard_cd = bal.parry_cooldown_sec
		def_f.hit_stun_timer = maxf(def_f.hit_stun_timer, 0.35)
		guard_state_changed.emit(def_f.is_player(), false)
		log_event.emit("🔥 UNBLOCKABLE! %s shattered standard Guard!" % (mv.display_name if mv != null else "Primal Strike"))
	elif was_protected:
		log_event.emit("🛡 SHIELDED! %s blocked %s!" % [def_f.battler.display_name, mv.display_name])
	else:
		if is_whiff_counter:
			def_f.guard_whiff_recovery_timer = 0.0
			whiff_counter_hit_triggered.emit(def_f.is_player(), def_f.arena_pos_xz, int(res.get("damage", 0)))
			log_event.emit("⚠ COUNTER-HIT (1.15×)! Punished %s's Parry whiff!" % def_f.battler.display_name)
		# Strict PB Ranked hitstun lockout: target cannot activate Guard while taking hits!
		def_f.hit_stun_timer = maxf(def_f.hit_stun_timer, 0.25)
		# Flinch check: applies stagger ONLY when ArenaBattler's canon flinch roll succeeded (respects flinch_chance, Inner Focus, Sheer Force, Mold Breaker)!
		if mv != null and mv.flinch_duration > 0.0 and def_f.battler.is_flinched():
			apply_flinch_to_fighter(def_f, minf(0.85, mv.flinch_duration))

	if def_f.battler.hp <= 0:
		def_f.set_fighter_state(BattleFighterNode.FighterState.FAINTED)

	var mitigated := is_perfect_parry or is_late_guard or was_protected
	if is_story_trio_boss() and trio_boss_ai != null and def_f.is_player():
		trio_boss_ai.notify_player_hit(mitigated)
	attack_landed.emit(src_f.is_player(), mv, res, def_f.arena_pos_xz, mitigated)
	fighter_attack_landed.emit(src_f, def_f, mv, res, def_f.arena_pos_xz, mitigated)


func _trigger_sudden_death_hazard_pulse() -> void:
	## Periodic volcanic / elemental arena pulse during Sudden Death to force decisive finishes.
	var living: Array[BattleFighterNode] = []
	for f in get_all_fighters():
		if is_instance_valid(f) and f.is_alive() and is_instance_valid(f.battler):
			living.append(f)
	if living.is_empty():
		return
	for f in living:
		var dmg := f.battler.apply_residual_damage(maxi(1, roundi(f.battler.residual_max_hp() * 0.06)))
		if f.battler.hp <= 0:
			f.set_fighter_state(BattleFighterNode.FighterState.FAINTED)
		f.battler.hp_changed.emit(f.battler.hp, f.battler.max_hp)
		sudden_death_hazard_pulse.emit(f.arena_pos_xz, dmg, "Fire")
	log_event.emit("🔥 SUDDEN DEATH VOLCANIC SURGE! Arena pulse scorches all fighters!")


func _compute_side_hp_pct(is_player_side: bool) -> float:
	var fighters: Array[BattleFighterNode] = player_fighters if is_player_side else enemy_fighters
	var cur_sum: float = 0.0
	var max_sum: float = 0.0
	for f in fighters:
		if is_instance_valid(f) and is_instance_valid(f.battler):
			cur_sum += float(maxi(0, f.battler.hp))
			max_sum += float(maxi(1, f.battler.max_hp))
	return clampf(cur_sum / maxf(1.0, max_sum), 0.0, 1.0)


static func _point_to_segment_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq <= 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)
