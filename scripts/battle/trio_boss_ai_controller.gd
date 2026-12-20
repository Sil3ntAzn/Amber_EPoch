class_name TrioBossAIController
extends RefCounted

## Coordinated Shared AI Controller for Story-Only 1v3 Trio Fusion Boss Encounters.
##
## Synchronizes the 3 independent Trio Fusion boss nodes (slot_0 Left Head,
## slot_1 Center Core, slot_2 Right Head) so each retains its own HP bar,
## cooldowns, and role-flavored attack pattern WITHOUT overlapping unfairly into
## unavoidable stun-locks:
##  - Strict global attack-token pacing (at most 1 primary windup/strike at a time,
##    minimum stagger cadence between attacks).
##  - Post-hitstun breathing window (`POST_HITSTUN_BREATHER_SEC`) whenever the player
##    just took unguarded hitstun, giving fair reaction time to Dodge or Balanced Guard.
##  - Role-distinct formation positioning (Left Head flanks north, Center Core anchors
##    center-mid, Right Head flanks south) with smooth rotating aggression.

const MIN_GLOBAL_ATTACK_CADENCE_SEC: float = 0.95
const ENRAGED_ATTACK_CADENCE_SEC: float = 0.72
const POST_HITSTUN_BREATHER_SEC: float = 0.85
const MAX_CONCURRENT_STRIKERS: int = 1

## Unified Colossal Chimera Body Part Anchors (XZ offset from shared boss center, Y socket lift)
## Anchors LEFT HEAD, CENTER CORE, and RIGHT HEAD directly onto the 3 molten collars of
## the colossal fused Apex Fossil Triad torso so all 3 parts move and read as ONE massive monster!
const UNIFIED_PART_XZ_OFFSETS: Array[Vector2] = [
	Vector2(-1.42, -0.14), # Slot 0: Left Head (left shoulder molten collar)
	Vector2(-0.18, 0.24),  # Slot 1: Center Core (central tall molten collar)
	Vector2(1.12, 0.16),   # Slot 2: Right Head (right shoulder molten collar)
]
const UNIFIED_PART_Y_LIFTS: Array[float] = [
	2.15, # Left Head socket lift
	2.58, # Center Core towering crown lift
	2.15, # Right Head socket lift
]

var active_striker_slot: int = 1 # Center Core opens, then rotates smoothly
var global_attack_cooldown: float = 0.75
var hitstun_breather_timer: float = 0.0
var unified_boss_center_xz: Vector2 = Vector2(4.55, 0.25)
var _rotation_cursor: int = 0
var _attacks_dispatched: int = 0
var _stunlock_blocks: int = 0


static func get_unified_part_offset_xz(slot_index: int) -> Vector2:
	if slot_index >= 0 and slot_index < UNIFIED_PART_XZ_OFFSETS.size():
		return UNIFIED_PART_XZ_OFFSETS[slot_index]
	return Vector2.ZERO


static func get_unified_part_y_lift(slot_index: int) -> float:
	if slot_index >= 0 and slot_index < UNIFIED_PART_Y_LIFTS.size():
		return UNIFIED_PART_Y_LIFTS[slot_index]
	return 1.85


func reset() -> void:
	active_striker_slot = 1
	global_attack_cooldown = 0.75
	hitstun_breather_timer = 0.0
	unified_boss_center_xz = Vector2(4.55, 0.25)
	_rotation_cursor = 0
	_attacks_dispatched = 0
	_stunlock_blocks = 0


func tick(delta: float, player_fighter: BattleFighterNode, boss_nodes: Array[BattleFighterNode]) -> void:
	global_attack_cooldown = maxf(0.0, global_attack_cooldown - delta)
	hitstun_breather_timer = maxf(0.0, hitstun_breather_timer - delta)
	if is_instance_valid(player_fighter) and player_fighter.hit_stun_timer > 0.05:
		hitstun_breather_timer = maxf(hitstun_breather_timer, POST_HITSTUN_BREATHER_SEC)

	# Keep active_striker_slot aimed at a living boss head
	if active_striker_slot < 0 or active_striker_slot >= boss_nodes.size() or not is_instance_valid(boss_nodes[active_striker_slot]) or not boss_nodes[active_striker_slot].is_alive():
		_advance_striker_slot(boss_nodes)


func notify_player_hit(was_mitigated: bool) -> void:
	if not was_mitigated:
		hitstun_breather_timer = maxf(hitstun_breather_timer, POST_HITSTUN_BREATHER_SEC)


func count_active_attackers(boss_nodes: Array[BattleFighterNode]) -> int:
	var n: int = 0
	for b in boss_nodes:
		if is_instance_valid(b) and b.is_alive() and b.is_in_attack_phase():
			n += 1
	return n


func can_node_initiate_attack(
	node: BattleFighterNode,
	boss_nodes: Array[BattleFighterNode],
	player_fighter: BattleFighterNode
) -> bool:
	if not is_instance_valid(node) or not node.is_alive():
		return false
	if node.fighter_state != BattleFighterNode.FighterState.IDLE_MOVE:
		return false

	# Never overlap strikes during player hitstun or post-hitstun breather!
	if hitstun_breather_timer > 0.0 or (is_instance_valid(player_fighter) and player_fighter.hit_stun_timer > 0.0):
		_stunlock_blocks += 1
		return false

	# Never allow simultaneous overlapping windups/attacks across multiple boss parts
	if count_active_attackers(boss_nodes) >= MAX_CONCURRENT_STRIKERS:
		_stunlock_blocks += 1
		return false

	if global_attack_cooldown > 0.0:
		return false

	# Prioritize the currently scheduled striker slot; allow another living part if current slot is recovering/staggered
	var alive_count := _count_alive(boss_nodes)
	if alive_count > 1 and node.slot_index != active_striker_slot:
		var sched: BattleFighterNode = boss_nodes[active_striker_slot] if (active_striker_slot >= 0 and active_striker_slot < boss_nodes.size()) else null
		if is_instance_valid(sched) and sched.is_alive() and sched.fighter_state == BattleFighterNode.FighterState.IDLE_MOVE:
			return false

	return true


func notify_node_attack_started(node: BattleFighterNode, boss_nodes: Array[BattleFighterNode]) -> void:
	_attacks_dispatched += 1
	var alive_count := _count_alive(boss_nodes)
	var cadence := ENRAGED_ATTACK_CADENCE_SEC if alive_count == 1 else MIN_GLOBAL_ATTACK_CADENCE_SEC
	global_attack_cooldown = cadence
	_advance_striker_slot(boss_nodes, node.slot_index if is_instance_valid(node) else -1)


func get_unified_boss_center_target_xz(
	player_fighter: BattleFighterNode,
	anim_time: float,
	half_x: float,
	half_z: float
) -> Vector2:
	## Computes the single commanding prowling position for the unified colossal Apex Fossil Triad body.
	var p_pos := player_fighter.arena_pos_xz if is_instance_valid(player_fighter) else Vector2(-4.4, 0.0)
	var slow_sway := sin(anim_time * 0.72) * 0.85
	var desired_x := clampf(maxf(2.4, p_pos.x + 6.4), -half_x + 3.2, half_x - 2.2)
	var desired_z := clampf(p_pos.y * 0.35 + 0.20 + slow_sway, -half_z + 2.2, half_z - 2.2)
	return Vector2(desired_x, desired_z)


func get_formation_target_xz(
	node: BattleFighterNode,
	player_fighter: BattleFighterNode,
	anim_time: float,
	half_x: float,
	half_z: float
) -> Vector2:
	## Anchors LEFT HEAD, CENTER CORE, and RIGHT HEAD strictly onto the unified colossal chimera body!
	var center := unified_boss_center_xz
	if center.length_squared() < 0.001:
		center = get_unified_boss_center_target_xz(player_fighter, anim_time, half_x, half_z)
	var off := get_unified_part_offset_xz(node.slot_index)
	return Vector2(
		clampf(center.x + off.x, -half_x + 1.1, half_x - 1.1),
		clampf(center.y + off.y, -half_z + 1.1, half_z - 1.1)
	)


func get_debug_stats() -> Dictionary:
	return {
		"active_striker_slot": active_striker_slot,
		"global_attack_cooldown": global_attack_cooldown,
		"hitstun_breather_timer": hitstun_breather_timer,
		"attacks_dispatched": _attacks_dispatched,
		"stunlock_blocks": _stunlock_blocks,
	}


func _count_alive(boss_nodes: Array[BattleFighterNode]) -> int:
	var c: int = 0
	for b in boss_nodes:
		if is_instance_valid(b) and b.is_alive():
			c += 1
	return c


func _advance_striker_slot(boss_nodes: Array[BattleFighterNode], exclude_slot: int = -1) -> void:
	if boss_nodes.is_empty():
		active_striker_slot = 0
		return
	var order: Array[int] = [1, 0, 2]
	for step_i in range(1, order.size() + 1):
		var idx := order[(_rotation_cursor + step_i) % order.size()]
		if idx >= 0 and idx < boss_nodes.size() and is_instance_valid(boss_nodes[idx]) and boss_nodes[idx].is_alive():
			if idx != exclude_slot or _count_alive(boss_nodes) <= 1:
				_rotation_cursor = (_rotation_cursor + step_i) % order.size()
				active_striker_slot = idx
				return
	for i in range(boss_nodes.size()):
		if is_instance_valid(boss_nodes[i]) and boss_nodes[i].is_alive():
			active_striker_slot = i
			return
