class_name PBRankedArenaEngine
extends Node

## Complete 1:1 PB Ranked (pbranked.com) Real-Time 1v1 (Singles) & 2v2 (Doubles) Combat Engine.
## Drives CharacterBody3D BattleFighterNode state machines (IDLE_MOVE, WINDUP, ACTIVE_ATTACK,
## RECOVERY, DODGING, GUARDING, STAGGERED, SLEEPING, FAINTED), strict anti-spam queueing
## (honoring TrainerSettings.dont_queue_presses), power-scaled cooldowns, CLOSE/MID/LONG reach
## gating, Auto / Auto-No-Atk / Auto-No-Guard / Manual control modes, Speed-governed movement
## & Auto-dodge (Speed / 260), traveling projectiles, sustained multi-tick beams, close lunges,
## wide Doubles Spread AoE (0.75x scaling), Double Team physical decoys, Beam-vs-Beam &
## Lunge-vs-Lunge Clashes, exact 0.5s Guard (-65% for full attack duration, Manual parry 0s
## reset vs 3.0s whiff, Auto 3.0s either way), Utility Caps (Heal 30% x2, Boost x2/switch-in,
## Protect 7s -> 10s -> 13s), PB Ranked Statuses & 18s Weather, and Sudden Death (up to 4.0x).

enum BattleFormat {
	SINGLES_1V1,
	DOUBLES_2V2,
}

enum ControlMode {
	AUTO,
	MANUAL,
}

signal move_launched(is_player: bool, move_data: MoveVFXData, attack_kind: String, origin_xz: Vector2, dir_xz: Vector2)
signal fighter_move_launched(fighter: BattleFighterNode, move_data: MoveVFXData, attack_kind: String, origin_xz: Vector2, dir_xz: Vector2)
signal attack_landed(attacker_is_player: bool, move_data: MoveVFXData, result: Dictionary, impact_xz: Vector2, was_guarded: bool)
signal fighter_attack_landed(attacker: BattleFighterNode, defender: BattleFighterNode, move_data: MoveVFXData, result: Dictionary, impact_xz: Vector2, was_guarded: bool)
signal attack_missed(attacker_is_player: bool, move_data: MoveVFXData, pos_xz: Vector2, reason: String)
signal decoy_intercepted(is_player_decoy: bool, pos_xz: Vector2, move_data: MoveVFXData)
signal beam_clash_started(clash_xz: Vector2, player_power: float, enemy_power: float)
signal beam_clash_resolved(winner_is_player: bool, clash_xz: Vector2)
signal lunge_clash_triggered(clash_xz: Vector2)
signal dodge_triggered(is_player: bool, dir_xz: Vector2)
signal guard_state_changed(is_player: bool, is_active: bool)
signal perfect_guard_triggered(is_player: bool)
signal focus_slot_changed(slot_index: int)
signal target_slot_changed(slot_index: int)
signal sudden_death_started
signal match_timeout_resolved(player_won: bool, player_hp_pct: float, enemy_hp_pct: float)
signal control_mode_changed(mode: int, auto_attacks: bool)
signal log_event(message: String)

const ARENA_HALF_X_SINGLES: float = 5.0
const ARENA_HALF_Z_SINGLES: float = 2.65
const ARENA_HALF_X_DOUBLES: float = 5.65
const ARENA_HALF_Z_DOUBLES: float = 3.25
const GUARD_WINDOW_SEC: float = 0.50
const GUARD_WHIFF_COOLDOWN_SEC: float = 3.00
const DODGE_COOLDOWN_SEC: float = 1.50
const DODGE_IFRAME_SEC: float = 0.28
const DODGE_DASH_SPEED: float = 8.8
const SWITCH_COOLDOWN_SEC: float = 2.50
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
var auto_attacks_enabled: bool = true
var auto_guard_enabled: bool = true
var is_wild_relaxed_timer: bool = false

var player_fighters: Array[BattleFighterNode] = []
var enemy_fighters: Array[BattleFighterNode] = []
var focused_player_slot: int = 0
var targeted_enemy_slot: int = 0

var match_duration_sec: float = DEFAULT_MATCH_DURATION_SEC
var match_time_left: float = DEFAULT_MATCH_DURATION_SEC
var is_sudden_death: bool = false
var sudden_death_multiplier: float = 1.0
var battle_active: bool = false
var timeout_triggered: bool = false

# Active physical attacks (projectiles, sustained multi-tick beams, lunges, spread AoE),
# mid-air beam clashes, and Double Team physical pixel decoys
var active_attacks: Array[Dictionary] = []
var active_beam_clash: Dictionary = {}
var active_decoys: Array[Dictionary] = []

var _next_attack_uid: int = 1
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
		return f.arena_pos_xz if is_instance_valid(f) else Vector2(-2.6, 0.25)
	set(v):
		var f := get_focused_player_fighter()
		if is_instance_valid(f):
			f.sync_pos_from_xz(v)

var enemy_pos: Vector2:
	get:
		var f := get_targeted_enemy_fighter()
		return f.arena_pos_xz if is_instance_valid(f) else Vector2(2.6, -0.25)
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


func get_arena_half_x() -> float:
	return ARENA_HALF_X_DOUBLES if battle_format == BattleFormat.DOUBLES_2V2 else ARENA_HALF_X_SINGLES


func get_arena_half_z() -> float:
	return ARENA_HALF_Z_DOUBLES if battle_format == BattleFormat.DOUBLES_2V2 else ARENA_HALF_Z_SINGLES


func is_doubles() -> bool:
	return battle_format == BattleFormat.DOUBLES_2V2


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
	battle_format = BattleFormat.DOUBLES_2V2 if (format == BattleFormat.DOUBLES_2V2 and p_battlers.size() >= 2 and e_battlers.size() >= 2) else BattleFormat.SINGLES_1V1
	is_wild_relaxed_timer = wild_relaxed
	match_duration_sec = maxf(10.0, duration_sec)
	match_time_left = match_duration_sec
	is_sudden_death = false
	sudden_death_multiplier = 1.0
	timeout_triggered = false

	# Sync user defaults from TrainerSettings
	if TrainerSettings != null:
		auto_attacks_enabled = TrainerSettings.auto_attacks_enabled
		auto_guard_enabled = TrainerSettings.auto_guard_enabled
		control_mode = ControlMode.MANUAL if TrainerSettings.start_in_manual else ControlMode.AUTO

	var slots_per_side: int = 2 if battle_format == BattleFormat.DOUBLES_2V2 else 1
	player_fighters.clear()
	enemy_fighters.clear()

	var p_spawns: Array[Vector2] = []
	var e_spawns: Array[Vector2] = []
	if slots_per_side == 1:
		p_spawns = [Vector2(-2.6, 0.25)]
		e_spawns = [Vector2(2.6, -0.25)]
	else:
		p_spawns = [Vector2(-3.55, -1.05), Vector2(-1.85, 1.15)]
		e_spawns = [Vector2(3.55, -1.05), Vector2(1.85, 1.15)]

	for si in range(slots_per_side):
		var pf: BattleFighterNode = external_p_fighters[si] if (si < external_p_fighters.size() and is_instance_valid(external_p_fighters[si])) else _make_internal_fighter(0, si)
		pf.side = 0
		pf.slot_index = si
		if si < p_battlers.size() and is_instance_valid(p_battlers[si]):
			pf.bind_battler(p_battlers[si], p_battlers[si].party_index, si)
		pf.reset_for_match(p_spawns[si])
		player_fighters.append(pf)

	for si in range(slots_per_side):
		var ef: BattleFighterNode = external_e_fighters[si] if (si < external_e_fighters.size() and is_instance_valid(external_e_fighters[si])) else _make_internal_fighter(1, si)
		ef.side = 1
		ef.slot_index = si
		if si < e_battlers.size() and is_instance_valid(e_battlers[si]):
			ef.bind_battler(e_battlers[si], -1, si)
		ef.reset_for_match(e_spawns[si])
		enemy_fighters.append(ef)

	focused_player_slot = 0
	targeted_enemy_slot = 0
	active_attacks.clear()
	active_beam_clash.clear()
	active_decoys.clear()
	battle_active = true
	control_mode_changed.emit(control_mode, auto_attacks_enabled)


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
	var next_slot: int = target_slot
	if next_slot < 0 or next_slot >= enemy_fighters.size():
		next_slot = (targeted_enemy_slot + 1) % enemy_fighters.size()
	if not is_instance_valid(enemy_fighters[next_slot]) or not enemy_fighters[next_slot].is_alive():
		return targeted_enemy_slot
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
		for i in range(enemy_fighters.size()):
			if is_instance_valid(enemy_fighters[i]) and enemy_fighters[i].is_alive():
				targeted_enemy_slot = i
				target_slot_changed.emit(targeted_enemy_slot)
				break


func _get_opponents_for(fighter: BattleFighterNode) -> Array[BattleFighterNode]:
	var src_list: Array[BattleFighterNode] = enemy_fighters if fighter.is_player() else player_fighters
	var out: Array[BattleFighterNode] = []
	for opp in src_list:
		if is_instance_valid(opp) and opp.is_alive():
			out.append(opp)
	return out


func _get_primary_target_for(fighter: BattleFighterNode) -> BattleFighterNode:
	if fighter == null:
		return null
	if fighter.is_player() and fighter.slot_index == focused_player_slot:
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


func can_fighter_fire_move_now(fighter: BattleFighterNode, move_data: MoveVFXData, check_reach: bool = true) -> bool:
	if not is_instance_valid(fighter) or not fighter.is_alive() or move_data == null:
		return false
	if fighter.fighter_state in [BattleFighterNode.FighterState.SLEEPING, BattleFighterNode.FighterState.STAGGERED, BattleFighterNode.FighterState.FAINTED]:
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
	if not battle_active or move_data == null or not is_instance_valid(fighter):
		return { "ok": false, "reason": "inactive" }
	if not fighter.is_alive():
		return { "ok": false, "reason": "fainted" }
	if fighter.fighter_state == BattleFighterNode.FighterState.SLEEPING or fighter.battler.status == ArenaBattler.StatusCondition.SLEEP:
		return { "ok": false, "reason": "sleeping" }
	if fighter.fighter_state == BattleFighterNode.FighterState.STAGGERED:
		return { "ok": false, "reason": "staggered" }

	var actor := fighter.battler
	# Anti-spam: reject immediately if on cooldown or utility-capped
	var block_reason := actor.get_pb_ranked_block_reason(move_data)
	if not block_reason.is_empty():
		return { "ok": false, "reason": block_reason }
	if not actor.can_use_move(move_data):
		return { "ok": false, "reason": "blocked" }

	var no_queue: bool = fighter.is_player() and TrainerSettings != null and TrainerSettings.dont_queue_presses

	# Strict anti-spam lock: while in WINDUP, ACTIVE_ATTACK, RECOVERY, or switch cooldown, NEVER fire immediately!
	if fighter.is_in_attack_phase() or fighter.switch_cd > 0.0:
		if no_queue:
			return { "ok": false, "queued": false, "reason": "queue_disabled" }
		fighter.queued_move = move_data
		return { "ok": true, "queued": true, "reason": "queued" }

	# Reach gating: CLOSE / MID / LONG moves require target physically inside reach
	if not is_fighter_move_in_reach(fighter, move_data):
		var is_manual_focused := fighter.is_player() and fighter.slot_index == focused_player_slot and control_mode == ControlMode.MANUAL
		if strict_reach or is_manual_focused:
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

	fighter.windup_move = move_data
	fighter.windup_target_slot = target.slot_index
	fighter.set_fighter_state(BattleFighterNode.FighterState.WINDUP, windup_dur)
	return { "ok": true, "kind": kind, "state": "WINDUP" }


func _execute_windup_release(fighter: BattleFighterNode) -> void:
	var move_data := fighter.windup_move
	fighter.windup_move = null
	if move_data == null or not fighter.is_alive():
		fighter.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE)
		return

	var actor := fighter.battler
	var opps := _get_opponents_for(fighter)
	if opps.is_empty():
		fighter.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE)
		return

	var target: BattleFighterNode = null
	var opp_list: Array[BattleFighterNode] = enemy_fighters if fighter.is_player() else player_fighters
	if fighter.windup_target_slot >= 0 and fighter.windup_target_slot < opp_list.size() and is_instance_valid(opp_list[fighter.windup_target_slot]) and opp_list[fighter.windup_target_slot].is_alive():
		target = opp_list[fighter.windup_target_slot]
	else:
		target = _get_primary_target_for(fighter)
	if not is_instance_valid(target):
		fighter.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE)
		return

	var origin := fighter.arena_pos_xz
	var aim_dir := origin.direction_to(target.arena_pos_xz)
	if aim_dir.length_squared() < 0.001:
		aim_dir = Vector2.RIGHT if fighter.is_player() else Vector2.LEFT
	fighter.facing_xz = aim_dir

	var kind := ArenaBattler.get_move_attack_kind(move_data)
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
	var col: Color = move_data.vfx_color
	if col == Color.WHITE or col.a < 0.1:
		col = MoveDatabase.TYPE_COLORS.get(move_data.element_type, Color("#FFB020")) as Color
	var undodgeable := ArenaBattler.is_move_undodgeable(move_data)
	var reach_m := ArenaBattler.get_move_reach_meters(move_data)
	var spd_mps: float = 10.6 if kind == "projectile" else (14.5 if kind == "beam" else (11.5 if kind == "lunge" else 7.2))
	var max_life: float = 0.24 if kind == "lunge" else (0.58 if kind == "beam" else (0.42 if kind == "spread" else clampf((reach_m + 1.8) / spd_mps, 0.36, 1.35)))
	var stat_val := float(actor.sp_atk if move_data.category == MoveVFXData.Category.SPECIAL else actor.atk)
	var eff_power: float = maxf(25.0, float(move_data.power)) * (1.0 + stat_val * 0.008)

	if kind == "lunge":
		fighter.arena_vel_xz = aim_dir * 8.6

	var atk_uid := _next_attack_uid
	_next_attack_uid += 1
	fighter.active_attack_uid = atk_uid

	var is_spread := (kind == "spread")
	var atk_entry := {
		"uid": atk_uid,
		"is_player": fighter.is_player(),
		"attacker": fighter,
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
		"pos": origin + aim_dir * (0.45 if not is_spread else 0.15),
		"dir": aim_dir,
		"speed": spd_mps,
		"radius": 0.80 if kind == "lunge" else (0.64 if kind == "beam" else (0.85 if is_spread else 0.56)),
		"max_radius": (3.15 if is_doubles() else 2.55) if is_spread else 0.80,
		"life": max_life,
		"max_life": max_life,
		"power": eff_power,
		"base_power": float(maxi(10, move_data.power)),
		"color": col,
		"undodgeable": undodgeable,
	}
	active_attacks.append(atk_entry)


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
# Dodge Dash (1.5s CD) & Exact PB Ranked Guard (0.5s Brace / Manual Parry Reset)
# ==============================================================================

func trigger_dodge(is_player: bool, input_dir_xz: Vector2 = Vector2.ZERO) -> bool:
	var f := get_focused_player_fighter() if is_player else get_targeted_enemy_fighter()
	return trigger_dodge_for_fighter(f, input_dir_xz)


func trigger_dodge_for_fighter(fighter: BattleFighterNode, input_dir_xz: Vector2 = Vector2.ZERO) -> bool:
	if not battle_active or not is_instance_valid(fighter) or not fighter.is_alive():
		return false
	if fighter.dodge_cd > 0.0:
		return false
	if fighter.fighter_state in [BattleFighterNode.FighterState.SLEEPING, BattleFighterNode.FighterState.FAINTED]:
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

	fighter.dodge_cd = DODGE_COOLDOWN_SEC
	fighter.dodge_iframe = DODGE_IFRAME_SEC
	fighter.dodge_dir_xz = dir
	fighter.arena_vel_xz = dir * DODGE_DASH_SPEED
	fighter.windup_move = null
	fighter.set_fighter_state(BattleFighterNode.FighterState.DODGING, DODGE_IFRAME_SEC)
	dodge_triggered.emit(fighter.is_player(), dir)
	return true


func trigger_guard(is_player: bool, is_manual_override: int = -1) -> bool:
	var f := get_focused_player_fighter() if is_player else get_targeted_enemy_fighter()
	var is_manual := (is_player and control_mode == ControlMode.MANUAL) if is_manual_override < 0 else (is_manual_override > 0)
	return trigger_guard_for_fighter(f, is_manual)


func trigger_guard_for_fighter(fighter: BattleFighterNode, is_manual_input: bool) -> bool:
	if not battle_active or not is_instance_valid(fighter):
		return false
	if not fighter.can_activate_guard():
		return false

	fighter.guard_timer = GUARD_WINDOW_SEC
	fighter.guard_caught_hit = false
	fighter.guard_was_manual = is_manual_input
	fighter.battler.pb_guard_active = true
	fighter.set_fighter_state(BattleFighterNode.FighterState.GUARDING, GUARD_WINDOW_SEC)
	guard_state_changed.emit(fighter.is_player(), true)
	return true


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
		fighter.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE)


# ==============================================================================
# Real-Time Simulation Step
# ==============================================================================

func step(delta: float, manual_move_input: Vector2 = Vector2.ZERO) -> void:
	if not battle_active:
		return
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

	# 1. Match Timer & Sudden Death Ramp (final 25% ramps all damage smoothly 1.0x -> 4.0x)
	if not is_wild_relaxed_timer:
		match_time_left = maxf(0.0, match_time_left - delta)
	else:
		match_time_left = maxf(1.0, match_time_left - delta)

	var sd_threshold := match_duration_sec * 0.25
	if match_time_left <= sd_threshold:
		if not is_sudden_death:
			is_sudden_death = true
			sudden_death_started.emit()
			log_event.emit("⚡ SUDDEN DEATH! All damage escalating up to 4.0x!")
		var sd_progress := clampf(1.0 - (match_time_left / maxf(0.01, sd_threshold)), 0.0, 1.0)
		sudden_death_multiplier = lerpf(1.0, 4.0, sd_progress)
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
	for pf in player_fighters:
		if not is_instance_valid(pf) or not pf.is_alive():
			continue
		if pf.fighter_state in [BattleFighterNode.FighterState.SLEEPING, BattleFighterNode.FighterState.STAGGERED]:
			pf.arena_vel_xz = pf.arena_vel_xz.move_toward(Vector2.ZERO, 16.0 * delta)
			continue
		if pf.slot_index == focused_player_slot and control_mode == ControlMode.MANUAL:
			_step_manual_fighter_movement(pf, delta, manual_move_input)
		else:
			# In 2v2, unfocused partner runs full PB Ranked Auto AI even if player is in Manual Mode!
			var allow_atk := true if (is_doubles() and pf.slot_index != focused_player_slot) else auto_attacks_enabled
			var allow_grd := true if (is_doubles() and pf.slot_index != focused_player_slot) else auto_guard_enabled
			_step_ai_fighter(pf, delta, allow_atk, allow_grd)

	for ef in enemy_fighters:
		if not is_instance_valid(ef) or not ef.is_alive():
			continue
		if ef.fighter_state in [BattleFighterNode.FighterState.SLEEPING, BattleFighterNode.FighterState.STAGGERED]:
			ef.arena_vel_xz = ef.arena_vel_xz.move_toward(Vector2.ZERO, 16.0 * delta)
			continue
		_step_ai_fighter(ef, delta, true, true)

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

	# Sync HP trail
	if float(f.battler.hp) < f.hp_trail:
		f.hp_trail = move_toward(f.hp_trail, float(f.battler.hp), maxf(24.0, float(f.battler.max_hp) * 1.1) * delta)
	else:
		f.hp_trail = float(f.battler.hp)

	# Sync Sleep status into explicit SLEEPING state
	if f.battler.status == ArenaBattler.StatusCondition.SLEEP:
		if f.fighter_state != BattleFighterNode.FighterState.SLEEPING:
			f.windup_move = null
			f.set_fighter_state(BattleFighterNode.FighterState.SLEEPING)
	elif f.fighter_state == BattleFighterNode.FighterState.SLEEPING:
		f.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE)

	f.dodge_cd = maxf(0.0, f.dodge_cd - delta)
	f.dodge_iframe = maxf(0.0, f.dodge_iframe - delta)
	f.guard_cd = maxf(0.0, f.guard_cd - delta)
	f.switch_cd = maxf(0.0, f.switch_cd - delta)
	f.hit_stun_timer = maxf(0.0, f.hit_stun_timer - delta)

	# Tick Guard brace window (0.50s)
	if f.guard_timer > 0.0:
		f.guard_timer = maxf(0.0, f.guard_timer - delta)
		if f.guard_timer == 0.0:
			f.battler.pb_guard_active = false
			if f.fighter_state == BattleFighterNode.FighterState.GUARDING:
				f.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE)
			# Exact PB Ranked rule: Manual Parry resets CD to 0s; Whiff OR Auto Mode triggers 3.0s CD!
			if (not f.guard_caught_hit) or (not f.guard_was_manual):
				f.guard_cd = GUARD_WHIFF_COOLDOWN_SEC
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
				BattleFighterNode.FighterState.RECOVERY, BattleFighterNode.FighterState.DODGING, BattleFighterNode.FighterState.STAGGERED:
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
	var desired_vel := move_input.limit_length(1.0) * max_spd
	f.arena_vel_xz = f.arena_vel_xz.move_toward(desired_vel, 18.0 * delta)
	if move_input.length_squared() > 0.04:
		f.facing_xz = move_input.normalized()
	else:
		var tgt := _get_primary_target_for(f)
		if is_instance_valid(tgt):
			f.facing_xz = f.arena_pos_xz.direction_to(tgt.arena_pos_xz)


func _step_ai_fighter(f: BattleFighterNode, delta: float, allow_auto_attacks: bool, allow_auto_guard: bool) -> void:
	var actor := f.battler
	var tgt := _get_primary_target_for(f)
	if not is_instance_valid(tgt):
		return

	# 1. Reactive Speed-based Auto-Dodge (Speed / 260) or Auto-Guard against incoming threats
	if f.dodge_iframe <= 0.0 and f.guard_timer <= 0.0 and not f.is_mid_attack():
		for atk in active_attacks:
			if bool(atk["is_player"]) == f.is_player():
				continue
			var atk_pos: Vector2 = atk["pos"] as Vector2
			var atk_dir: Vector2 = atk["dir"] as Vector2
			var to_me := f.arena_pos_xz - atk_pos
			var dist := to_me.length()
			var threat_dist := 2.6 if bool(atk.get("is_spread", false)) else 2.2
			if dist < threat_dist and (bool(atk.get("is_spread", false)) or to_me.normalized().dot(atk_dir) > 0.62):
				if not bool(atk["undodgeable"]) and f.dodge_cd <= 0.0 and randf() < actor.get_pb_ranked_auto_dodge_chance():
					var evade_dir := Vector2(-atk_dir.y, atk_dir.x) * f.ai_strafe_sign
					trigger_dodge_for_fighter(f, evade_dir)
					return
				if allow_auto_guard and f.can_activate_guard() and randf() < 0.34:
					trigger_guard_for_fighter(f, false)
					return

	# 2. Pick preferred engagement range based on queued move or best ready move
	var desired_range: float = 3.2
	var desired_move: MoveVFXData = f.queued_move
	if desired_move == null:
		desired_move = _pick_best_ai_move(f, tgt)
	if desired_move != null:
		var band := ArenaBattler.get_move_reach_band(desired_move)
		match band:
			"CLOSE":
				desired_range = 1.85
			"MID":
				desired_range = 3.65
			"LONG":
				desired_range = 5.40
			_:
				desired_range = 3.50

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
		var spd_mps := actor.get_pb_ranked_move_speed_mps() * (0.25 if f.guard_timer > 0.0 else (0.45 if f.is_in_attack_phase() else 0.88))
		f.arena_vel_xz = f.arena_vel_xz.move_toward(steer * spd_mps, 14.0 * delta)
		f.facing_xz = fwd

	# 4. Auto-Attack firing when allowed and ready move is inside reach
	if not allow_auto_attacks:
		return
	f.ai_think_timer -= delta
	if f.ai_think_timer > 0.0:
		return
	f.ai_think_timer = randf_range(0.35, 0.72) if f.is_player() else randf_range(0.48, 0.92)

	if f.fighter_state == BattleFighterNode.FighterState.IDLE_MOVE and desired_move != null and can_fighter_fire_move_now(f, desired_move, true):
		_begin_move_windup(f, desired_move)


func _pick_best_ai_move(fighter: BattleFighterNode, target: BattleFighterNode) -> MoveVFXData:
	var actor := fighter.battler
	if not is_instance_valid(actor) or actor.moves.is_empty():
		return null
	var opp := target.battler if is_instance_valid(target) else null
	var dist := fighter.arena_pos_xz.distance_to(target.arena_pos_xz) if is_instance_valid(target) else 3.0
	var opps_alive := _get_opponents_for(fighter).size()
	var best_mv: MoveVFXData = null
	var best_score: float = -9999.0

	for mv in actor.moves:
		if mv == null or not actor.can_use_move(mv) or not actor.get_pb_ranked_block_reason(mv).is_empty():
			continue
		var score: float = float(mv.power) * 0.45
		if mv.category != MoveVFXData.Category.STATUS and is_instance_valid(opp):
			var eff := actor.get_type_effectiveness(mv.element_type, opp.types)
			score *= eff
			if is_doubles() and opps_alive >= 2 and ArenaBattler.is_spread_move(mv):
				score *= 1.35 # Spread AoE shines in 2v2 Doubles!
		elif ArenaBattler.is_heal_move(mv):
			score = 95.0 if float(actor.hp) / float(maxi(1, actor.max_hp)) < 0.48 else -40.0
		elif ArenaBattler.is_evasion_decoy_move(mv):
			score = 38.0 if active_decoys.size() < 2 else -15.0
		elif mv.grants_protect:
			score = 18.0 if not active_attacks.is_empty() else -25.0
		elif ArenaBattler.is_stat_boost_move(mv):
			score = 46.0 if actor.pb_stat_boost_uses_this_switch == 0 else 18.0
		else:
			score = 22.0
		var reach := ArenaBattler.get_move_reach_meters(mv)
		if dist <= reach:
			score += 24.0
		score += randf_range(-6.0, 6.0)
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

	# Soft anti-overlap separation between all active fighters (2 in 1v1, up to 4 in 2v2)
	for i in range(alive_fighters.size()):
		for j in range(i + 1, alive_fighters.size()):
			var a := alive_fighters[i]
			var b := alive_fighters[j]
			var sep := b.arena_pos_xz - a.arena_pos_xz
			var d := sep.length()
			var min_d := 1.05 if (a.side == b.side) else 0.95
			if d < min_d:
				var push_dir := (sep / d) if d > 0.001 else Vector2.RIGHT
				var push_amt := (min_d - d) * 0.5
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
			var clash_res := win_f.battler.resolve_pb_ranked_hit(win_mv, lose_f.battler, 1.15)
			var kb_dir := (e_origin - p_origin).normalized() * (1.0 if winner_is_player else -1.0)
			lose_f.arena_vel_xz += kb_dir * 4.8
			lose_f.hit_stun_timer = maxf(lose_f.hit_stun_timer, 0.25)
			attack_landed.emit(winner_is_player, win_mv, clash_res, win_pos, false)
			fighter_attack_landed.emit(win_f, lose_f, win_mv, clash_res, win_pos, false)
			log_event.emit("⚡ BEAM CLASH! %s overwhelmed the clash!" % win_f.battler.display_name)


func _step_attacks(delta: float) -> void:
	if active_attacks.is_empty():
		for f in get_all_fighters():
			f.guarded_attack_uids.clear()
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
		if kind == "lunge":
			atk["pos"] = src_f.arena_pos_xz + (atk["dir"] as Vector2) * 0.55
		elif is_spread:
			var prog := clampf(1.0 - (float(atk["life"]) / maxf(0.01, float(atk["max_life"]))), 0.0, 1.0)
			atk["pos"] = (atk["pos"] as Vector2) + (atk["dir"] as Vector2) * (float(atk["speed"]) * 0.45 * delta)
			atk["radius"] = lerpf(0.85, float(atk["max_radius"]), prog)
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
				if (atk["pos"] as Vector2).distance_to(dec_pos) <= (float(atk["radius"]) + float(dec["radius"])):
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
		var opps := _get_opponents_for(src_f)
		var spread_mult: float = ArenaBattler.PB_DOUBLES_SPREAD_MULT if (is_spread and is_doubles() and opps.size() >= 2) else 1.0
		var remove_atk := false

		for def_f in opps:
			var def_key := def_f.get_instance_id()
			var atk_pos: Vector2 = atk["pos"] as Vector2
			var hit_check_dist: float
			if is_sustained:
				# Sustained beam checks distance from defender to beam line segment (origin -> current beam tip)
				hit_check_dist = _point_to_segment_dist(def_f.arena_pos_xz, atk["origin"] as Vector2, atk_pos)
			else:
				hit_check_dist = atk_pos.distance_to(def_f.arena_pos_xz)

			if hit_check_dist > (float(atk["radius"]) + HIT_RADIUS_M * 0.5):
				continue

			# Dodge invulnerability frames
			if def_f.dodge_iframe > 0.0 and not bool(atk["undodgeable"]):
				if not is_spread and not is_sustained:
					attack_missed.emit(is_p, mv, atk_pos, "dodged")
					log_event.emit("%s dodged %s!" % [def_f.battler.display_name, mv.display_name])
					remove_atk = true
					break
				continue

			# Sustained Multi-Tick Beam: tick up to 3 times across beam lifetime, preserving Guard across ALL ticks!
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
				_apply_attack_hit(src_f, def_f, atk, tick_mult)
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


func _apply_attack_hit(src_f: BattleFighterNode, def_f: BattleFighterNode, atk: Dictionary, damage_scale: float) -> void:
	var uid: int = int(atk["uid"])
	var mv: MoveVFXData = atk["move"] as MoveVFXData
	var was_guarded: bool = def_f.is_guarding_attack(uid)
	var prev_guard_flag := def_f.battler.pb_guard_active
	if was_guarded:
		def_f.battler.pb_guard_active = true

	var res := src_f.battler.resolve_pb_ranked_hit(mv, def_f.battler, damage_scale)
	def_f.battler.pb_guard_active = prev_guard_flag

	var kb_mult: float = 0.20 if was_guarded else 1.0
	var kb_dir: Vector2 = (atk["dir"] as Vector2).normalized()
	if kb_dir.length_squared() < 0.01:
		kb_dir = src_f.arena_pos_xz.direction_to(def_f.arena_pos_xz)
	def_f.arena_vel_xz += kb_dir * (3.2 * kb_mult)

	if was_guarded:
		var first_catch := not def_f.guard_caught_hit
		def_f.register_guarded_attack(uid)
		if first_catch:
			if def_f.guard_was_manual:
				# Manual Mode Parry reward: Guard cooldown resets to 0s immediately!
				def_f.guard_cd = 0.0
				perfect_guard_triggered.emit(def_f.is_player())
				log_event.emit("🛡 PERFECT GUARD! -65% dmg & Guard reset!")
			else:
				log_event.emit("🛡 GUARDED! Incoming damage reduced by 65%!")
	else:
		# Target is actively being hit -> cannot activate Guard during hit-stun!
		def_f.hit_stun_timer = maxf(def_f.hit_stun_timer, 0.22)
		# Flinch check: applies stagger ONLY if defender is NOT mid-attack!
		if mv.flinch_duration > 0.0:
			apply_flinch_to_fighter(def_f, minf(0.85, mv.flinch_duration))

	if def_f.battler.hp <= 0:
		def_f.set_fighter_state(BattleFighterNode.FighterState.FAINTED)

	attack_landed.emit(src_f.is_player(), mv, res, def_f.arena_pos_xz, was_guarded)
	fighter_attack_landed.emit(src_f, def_f, mv, res, def_f.arena_pos_xz, was_guarded)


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
