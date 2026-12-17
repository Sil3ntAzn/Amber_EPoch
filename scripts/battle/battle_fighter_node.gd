class_name BattleFighterNode
extends CharacterBody3D

## PB Ranked Real-Time 3D Arena Fighter (`CharacterBody3D` moving on the bounded XZ plane).
## Owns the explicit 9-state real-time combat state machine, per-slot Guard/Dodge/Switch timers,
## multi-tick Guard attack-ID locking (65% reduction for the entire duration of a guarded attack),
## queued next move (max 1, honoring TrainerSettings.dont_queue_presses), and HD-2D Sprite3D visual rig.

enum FighterState {
	IDLE_MOVE,
	WINDUP,
	ACTIVE_ATTACK,
	RECOVERY,
	DODGING,
	GUARDING,
	STAGGERED,
	SLEEPING,
	FAINTED,
}

signal state_changed(fighter: BattleFighterNode, old_state: int, new_state: int)

const COLLIDER_RADIUS_M: float = 0.46
const COLLIDER_HEIGHT_M: float = 1.60

var side: int = 0 # 0 = Player, 1 = Enemy
var slot_index: int = 0 # 0 or 1 in 2v2 Doubles
var battler: ArenaBattler = null
var party_index: int = -1
var roster_index: int = 0

var fighter_state: int = FighterState.IDLE_MOVE
var state_timer: float = 0.0
var windup_move: MoveVFXData = null
var windup_target_slot: int = 0
var active_attack_uid: int = -1
var queued_move: MoveVFXData = null

var arena_pos_xz: Vector2 = Vector2.ZERO
var arena_vel_xz: Vector2 = Vector2.ZERO
var facing_xz: Vector2 = Vector2.RIGHT

var dodge_cd: float = 0.0
var dodge_iframe: float = 0.0
var dodge_dir_xz: Vector2 = Vector2.ZERO

var guard_timer: float = 0.0
var guard_cd: float = 0.0
var guard_caught_hit: bool = false
var guard_was_manual: bool = false
var guarded_attack_uids: Dictionary = {} # atk_uid -> true (stays guarded for entire multi-tick attack!)

var switch_cd: float = 0.0
var hit_stun_timer: float = 0.0
var hp_trail: float = 100.0

var ai_strafe_sign: float = 1.0
var ai_think_timer: float = 0.55

# 3D HD-2D Visual Rig attached directly to this CharacterBody3D
var billboard: HD2DSpriteBillboard = null
var guard_dome: MeshInstance3D = null
var focus_ring: MeshInstance3D = null
var target_reticle: MeshInstance3D = null
var reach_ring: MeshInstance3D = null
var primal_ring: MeshInstance3D = null
var windup_light: OmniLight3D = null
var _col_shape: CollisionShape3D = null


func _init(p_side: int = 0, p_slot: int = 0) -> void:
	side = p_side
	slot_index = p_slot
	ai_strafe_sign = 1.0 if ((p_side + p_slot) % 2 == 0) else -1.0
	facing_xz = Vector2.RIGHT if p_side == 0 else Vector2.LEFT
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 0
	collision_mask = 0
	_build_3d_components()


func _build_3d_components() -> void:
	_col_shape = CollisionShape3D.new()
	_col_shape.name = "FighterCollider"
	var cyl := CylinderShape3D.new()
	cyl.radius = COLLIDER_RADIUS_M
	cyl.height = COLLIDER_HEIGHT_M
	_col_shape.shape = cyl
	_col_shape.position = Vector3(0.0, COLLIDER_HEIGHT_M * 0.5, 0.0)
	add_child(_col_shape)

	billboard = HD2DSpriteBillboard.new()
	billboard.name = "FighterBillboard"
	add_child(billboard)

	var shield_col := Color(0.18, 0.88, 1.0, 0.18) if side == 0 else Color(1.0, 0.62, 0.18, 0.18)
	guard_dome = _make_shield_dome(shield_col)
	add_child(guard_dome)

	# Active Amber Focus Ring (highlights the controlled player fighter in 1v1 & 2v2!)
	focus_ring = _make_ground_ring(0.86, Color(1.0, 0.78, 0.18, 0.92), 0.08)
	focus_ring.name = "AmberFocusRing"
	focus_ring.visible = false
	add_child(focus_ring)

	# Crisp Crimson/Amber Target-Lock Ground Reticle (under targeted enemy!)
	target_reticle = _make_target_reticle(0.92, Color(1.0, 0.30, 0.24, 0.94))
	target_reticle.name = "TargetLockReticle"
	target_reticle.visible = false
	add_child(target_reticle)

	# Subtle tactical cyan reach ring beneath controlled player fighter
	reach_ring = _make_ground_ring(2.35, Color(0.22, 0.92, 1.0, 0.28), 0.04)
	reach_ring.name = "ReachRing"
	reach_ring.visible = false
	add_child(reach_ring)

	# Golden Primal Awakening overclock ring
	primal_ring = _make_ground_ring(1.12, Color(1.0, 0.80, 0.20, 0.86), 0.07)
	primal_ring.name = "PrimalRing"
	primal_ring.visible = false
	add_child(primal_ring)

	windup_light = HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 0.95, 0.0), Color(1.0, 0.86, 0.34), 0.0, 3.6)


func bind_battler(b: ArenaBattler, p_party_idx: int = -1, p_roster_idx: int = 0) -> void:
	battler = b
	party_index = p_party_idx
	roster_index = p_roster_idx
	if is_instance_valid(battler):
		battler.pb_ranked_rules_enabled = true
		hp_trail = float(battler.hp)
		if battler.hp <= 0 or battler.state == ArenaBattler.State.FAINT:
			set_fighter_state(FighterState.FAINTED)
		elif battler.status == ArenaBattler.StatusCondition.SLEEP:
			set_fighter_state(FighterState.SLEEPING)
		else:
			set_fighter_state(FighterState.IDLE_MOVE)


func reset_for_match(start_xz: Vector2) -> void:
	arena_pos_xz = start_xz
	arena_vel_xz = Vector2.ZERO
	facing_xz = Vector2.RIGHT if side == 0 else Vector2.LEFT
	position = Vector3(start_xz.x, 0.0, start_xz.y)
	velocity = Vector3.ZERO
	fighter_state = FighterState.IDLE_MOVE
	state_timer = 0.0
	windup_move = null
	windup_target_slot = 0
	active_attack_uid = -1
	queued_move = null
	dodge_cd = 0.0
	dodge_iframe = 0.0
	dodge_dir_xz = Vector2.ZERO
	guard_timer = 0.0
	guard_cd = 0.0
	guard_caught_hit = false
	guard_was_manual = false
	guarded_attack_uids.clear()
	switch_cd = 0.0
	hit_stun_timer = 0.0
	ai_think_timer = 0.45 if side == 0 else 0.72
	if is_instance_valid(battler):
		battler.pb_ranked_rules_enabled = true
		battler.reset_pb_ranked_battle_counters()
		hp_trail = float(battler.hp)
		if battler.hp <= 0 or battler.state == ArenaBattler.State.FAINT:
			fighter_state = FighterState.FAINTED
	visible = is_alive()


func set_fighter_state(new_state: int, duration: float = 0.0) -> void:
	var old_state := fighter_state
	fighter_state = new_state
	state_timer = maxf(0.0, duration)
	if old_state != new_state:
		state_changed.emit(self, old_state, new_state)


func is_player() -> bool:
	return side == 0


func is_alive() -> bool:
	return is_instance_valid(battler) and battler.hp > 0 and battler.state != ArenaBattler.State.FAINT and fighter_state != FighterState.FAINTED


func is_in_attack_phase() -> bool:
	return fighter_state == FighterState.WINDUP or fighter_state == FighterState.ACTIVE_ATTACK or fighter_state == FighterState.RECOVERY


func is_mid_attack() -> bool:
	return fighter_state == FighterState.WINDUP or fighter_state == FighterState.ACTIVE_ATTACK


func get_action_lock_remaining() -> float:
	return state_timer if is_in_attack_phase() else 0.0


func can_activate_guard() -> bool:
	if not is_alive():
		return false
	if guard_cd > 0.0 or guard_timer > 0.0:
		return false
	if hit_stun_timer > 0.0:
		return false
	if fighter_state in [FighterState.STAGGERED, FighterState.SLEEPING, FighterState.FAINTED, FighterState.WINDUP, FighterState.ACTIVE_ATTACK]:
		return false
	return true


func is_guarding_attack(atk_uid: int) -> bool:
	if guard_timer > 0.0:
		return true
	return atk_uid > 0 and guarded_attack_uids.has(atk_uid)


func register_guarded_attack(atk_uid: int) -> void:
	guard_caught_hit = true
	if atk_uid > 0:
		guarded_attack_uids[atk_uid] = true


func prune_guarded_attacks(live_uids: Dictionary) -> void:
	for k in guarded_attack_uids.keys():
		if not live_uids.has(k):
			guarded_attack_uids.erase(k)


func sync_pos_from_xz(pos_xz: Vector2) -> void:
	arena_pos_xz = pos_xz
	position = Vector3(pos_xz.x, 0.0, pos_xz.y)


func step_character_movement(delta: float, half_x: float, half_z: float) -> void:
	velocity = Vector3(arena_vel_xz.x, 0.0, arena_vel_xz.y)
	if is_inside_tree():
		move_and_slide()
		arena_pos_xz = Vector2(position.x, position.z)
	else:
		arena_pos_xz += arena_vel_xz * delta
	# Clamp cleanly inside the bounded 3D oval arena
	var nx := arena_pos_xz.x / maxf(0.1, half_x)
	var nz := arena_pos_xz.y / maxf(0.1, half_z)
	var norm_sq := nx * nx + nz * nz
	if norm_sq > 1.0:
		var inv := 1.0 / sqrt(norm_sq)
		arena_pos_xz.x = nx * inv * half_x
		arena_pos_xz.y = nz * inv * half_z
	arena_pos_xz.x = clampf(arena_pos_xz.x, -half_x, half_x)
	arena_pos_xz.y = clampf(arena_pos_xz.y, -half_z, half_z)
	position = Vector3(arena_pos_xz.x, 0.0, arena_pos_xz.y)


func update_visuals(delta: float, anim_t: float, is_focused: bool, is_targeted: bool, look_target_xz: Vector2) -> void:
	visible = is_alive()
	if not visible:
		return

	if is_instance_valid(billboard) and billboard.sprite != null:
		billboard.sprite.flip_h = look_target_xz.x < arena_pos_xz.x
		match fighter_state:
			FighterState.DODGING:
				billboard.base_modulate = Color(0.55, 0.96, 1.0, 0.72) if is_player() else Color(1.0, 0.82, 0.55, 0.72)
			FighterState.SLEEPING:
				billboard.base_modulate = Color(0.70, 0.76, 0.94, 0.92)
			FighterState.STAGGERED:
				billboard.base_modulate = Color(1.0, 0.64, 0.54, 1.0)
			FighterState.WINDUP:
				var pulse := 1.08 + 0.14 * sin(anim_t * 32.0)
				billboard.base_modulate = Color(pulse, pulse, 1.0, 1.0)
			_:
				billboard.base_modulate = Color.WHITE

	if is_instance_valid(guard_dome):
		guard_dome.visible = guard_timer > 0.0
		if guard_dome.visible:
			guard_dome.rotation.y += delta * (2.6 if is_player() else -2.6)

	if is_instance_valid(focus_ring):
		focus_ring.visible = is_player() and is_focused
		if focus_ring.visible:
			var sc := 1.0 + sin(anim_t * 6.0) * 0.06
			focus_ring.scale = Vector3(sc, 0.16, sc)
			focus_ring.rotation.y += delta * 1.8

	if is_instance_valid(reach_ring):
		reach_ring.visible = is_player() and is_focused

	if is_instance_valid(target_reticle):
		target_reticle.visible = (not is_player()) and is_targeted
		if target_reticle.visible:
			var tsc := 1.0 + sin(anim_t * 8.0) * 0.08
			target_reticle.scale = Vector3(tsc, 1.0, tsc)
			target_reticle.rotation.y -= delta * 2.5

	if is_instance_valid(primal_ring) and is_instance_valid(battler):
		primal_ring.visible = battler.is_primal_awakened
		if primal_ring.visible:
			primal_ring.rotation.y -= delta * 3.2

	if is_instance_valid(windup_light):
		windup_light.light_energy = 2.6 if fighter_state == FighterState.WINDUP else 0.0


func set_sprite_texture(tex: Texture2D, height_m: float = 1.66) -> void:
	if is_instance_valid(billboard) and tex != null:
		billboard.set_creature_texture(tex, height_m, not is_player(), true)


func _make_shield_dome(col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.94
	sph.height = 1.88
	sph.radial_segments = 12
	sph.rings = 6
	mi.mesh = sph
	mi.position = Vector3(0.0, 0.84, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = Color(col.r, col.g, col.b)
	mat.emission_energy_multiplier = 0.78
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	return mi


func _make_ground_ring(radius_m: float, col: Color, thickness: float = 0.05) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = maxf(0.1, radius_m - thickness)
	tor.outer_radius = radius_m
	tor.rings = 28
	tor.ring_segments = 6
	mi.mesh = tor
	mi.scale = Vector3(1.0, 0.14, 1.0)
	mi.position = Vector3(0.0, 0.055, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = Color(col.r, col.g, col.b)
	mat.emission_energy_multiplier = 2.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_target_reticle(radius_m: float, col: Color) -> MeshInstance3D:
	var root_ring := _make_ground_ring(radius_m, col, 0.075)
	var tick_mat := StandardMaterial3D.new()
	tick_mat.albedo_color = col
	tick_mat.emission_enabled = true
	tick_mat.emission = Color(col.r, col.g, col.b)
	tick_mat.emission_energy_multiplier = 2.4
	tick_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for a_idx in range(4):
		var ang := float(a_idx) * (PI * 0.5)
		var tick := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.32, 0.03, 0.10)
		tick.mesh = box
		tick.position = Vector3(cos(ang) * radius_m, 0.0, sin(ang) * radius_m)
		tick.rotation.y = -ang
		tick.material_override = tick_mat
		tick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root_ring.add_child(tick)
	return root_ring
