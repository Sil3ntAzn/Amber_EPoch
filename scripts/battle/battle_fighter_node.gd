class_name BattleFighterNode
extends CharacterBody3D

## PB Ranked Real-Time 3D Arena Fighter (`CharacterBody3D` moving on the bounded XZ plane).
## Owns the explicit real-time combat state machine, per-slot Dodge/Switch timers,
## move-based Protect/Detect/Spiky Shield visual barrier,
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
# A slot can reuse both the fighter and ArenaBattler nodes across switches.
var field_generation: int = 0
var windup_move: MoveVFXData = null
var windup_target_slot: int = 0
var windup_attack_uid: int = -1
var active_attack_uid: int = -1
var queued_move: MoveVFXData = null
var last_cast_category: MoveVFXData.Category = MoveVFXData.Category.PHYSICAL
var last_cast_color: Color = Color(1.0, 0.86, 0.42)


func set_last_cast_from_move(mv: MoveVFXData) -> void:
	if mv == null:
		return
	last_cast_category = mv.category
	last_cast_color = MoveDatabase.TYPE_COLORS.get(mv.element_type, Color(1.0, 0.86, 0.42)) as Color

var arena_pos_xz: Vector2 = Vector2.ZERO
var arena_vel_xz: Vector2 = Vector2.ZERO
var facing_xz: Vector2 = Vector2.RIGHT

var dodge_cd: float = 0.0
var dodge_iframe: float = 0.0
var dodge_endlag_timer: float = 0.0
var dodge_charges: int = 2
var dodge_charge_timer: float = 0.0
var dodge_fatigue_timer: float = 0.0
var last_dodge_was_fatigued: bool = false
var dodge_dir_xz: Vector2 = Vector2.ZERO

var guard_timer: float = 0.0
var guard_elapsed: float = 0.0
var guard_cd: float = 0.0
var guard_caught_hit: bool = false
var guard_was_manual: bool = false
var guard_was_perfect: bool = false
var guard_whiff_recovery_timer: float = 0.0
var guard_strain: float = 0.0
var guard_strain_decay_delay: float = 0.0
var stagger_immune_timer: float = 0.0
var guarded_attack_uids: Dictionary = {}
var perfect_parried_attack_uids: Dictionary = {}
var ai_evaluated_attack_uids: Dictionary = {}
var ai_parry_evaluated_uids: Dictionary = {}

var switch_cd: float = 0.0
var hit_stun_timer: float = 0.0
var hp_trail: float = 100.0

var ai_strafe_sign: float = 1.0
var ai_think_timer: float = 0.55

const PLAYER_TEAM_RING_COLOR: Color = Color(0.18, 0.88, 1.0, 0.92)
const PLAYER_FOCUS_GOLD_COLOR: Color = Color(1.0, 0.80, 0.24, 0.94)
const ENEMY_TEAM_RING_COLOR: Color = Color(1.0, 0.28, 0.22, 0.92)
const MIRROR_ENEMY_RIM_COLOR: Color = Color(1.0, 0.24, 0.20, 0.94)
const SHINY_WARM_ARENA_LIFT: Color = Color(1.08, 1.08, 1.08, 1.0)
const WARM_OR_DARK_ARENA_THEMES: Array[String] = [
	"volcanic_cavern",
	"kpg_crater",
	"storm_glass_deck",
	"epoch_observatory",
	"amber_cavern",
	"volcanic_caldera",
]

static var _mirror_rim_tex_cache: Dictionary = {}
static var _sprite_opaque_bounds_cache: Dictionary = {}

# 3D HD-2D Visual Rig attached directly to this CharacterBody3D
var billboard: HD2DSpriteBillboard = null
var overhead_hp_bar: Sprite3D = null
var overhead_stat_bar: Sprite3D = null
var _oh_last_stat_sig: String = ""
var _oh_stat_tex: ImageTexture = null
var _oh_stat_rows: int = 0
var protect_barrier: Node3D = null
var team_ring: MeshInstance3D = null
var focus_ring: MeshInstance3D = null
var target_reticle: MeshInstance3D = null
var reach_ring: MeshInstance3D = null
var primal_ring: MeshInstance3D = null
var mirror_rim_sprite: Sprite3D = null
var is_mirror_match_enemy: bool = false
var is_using_back_sprite: bool = false
var is_dedicated_shiny_back: bool = false
var classic_turn_mode: bool = false
var _front_faces_left := false

# Original cutouts were drawn from both sides. Back artwork already looks
# up the field. Only mirror a front fallback if the supplied art needs it.
const LEFT_FRONT_ART := [
	"pyrodon", "tidalyx", "verdalo", "velorix", "ankylith", "pteravolt",
	"tricerock", "spinosurge", "cryodon", "microrapt", "trilobug",
	"archaoplume", "sapshell", "resinmaw", "cycadwing", "ashenmaw",
	"monsoodon", "fulgurops", "nautilore", "thalassor", "quetzalquaza",
	"calderex", "chicxulith", "gondwaroot", "voltaeryx", "aetheronyx",
	"chronofossil", "ambershell", "ankylosteel", "rexolith", "triceroot",
	"voltraptor", "ottebble", "torkoal", "trapinch"
]


func _face_left(want_left: bool) -> bool:
	if is_using_back_sprite:
		return false
	if classic_turn_mode:
		return _front_faces_left != (not is_player())
	return _front_faces_left != want_left


# Local composites keep their donor's orientation. Imported front sprites
# generally look left. Use the active recipe, not the synthetic fusion ID.
func _art_faces_left(hint: String, member: Dictionary) -> bool:
	if not is_instance_valid(battler):
		return hint in LEFT_FRONT_ART
	var donor := hint
	if battler.is_triple_fused:
		var parents: Array = member.get("triple_species_ids", [])
		donor = str(parents[0]) if parents.size() == 3 else battler.head_species_id
	elif battler.is_fused:
		var key := FusionSpriteBuilder.resolve_effective_sprite_key(member)
		if not key.begins_with("procedural_") and not FusionSpriteBuilder.is_jurassic_pair(battler.head_species_id, battler.body_species_id):
			return true
		donor = battler.body_species_id
	return donor in LEFT_FRONT_ART or (GameState.ported_species_db.has(donor) and not GameState.SPECIES_BASE_DATA.has(donor))


var absorbed_into_ball: bool = false
var vfx_vanished: bool = false
var windup_light: OmniLight3D = null
var visual_generation: int = 0
var _ability_rim_time: float = 0.0
var _ability_rim_color: Color = Color.WHITE
var _faint_visual_time: float = 0.0
var _windup_visual_duration: float = 0.25
const ABILITY_RIM_SEC: float = 0.34
const FAINT_VISUAL_SEC: float = 0.24
var _alpha_gpu: GPUParticles3D = null
var _alpha_eyes_3d: Sprite3D = null
var _alpha_light: OmniLight3D = null
var _shiny_aura_gpu: GPUParticles3D = null
var _primal_aura_gpu: GPUParticles3D = null
var _primal_aura_light: OmniLight3D = null
var _anomaly_aura_gpu: GPUParticles3D = null
var _anomaly_light: OmniLight3D = null
var _shadow_aura_gpu: GPUParticles3D = null
var _shadow_aura_light: OmniLight3D = null
var _proto_aura_gpu: GPUParticles3D = null
var _proto_aura_light: OmniLight3D = null
var _active_anomaly_variant: String = ""
var _col_shape: CollisionShape3D = null
var _step_dust: CPUParticles3D = null
var _step_dust_mat: StandardMaterial3D = null
var _active_footstep_theme: String = "meadow_clearing"
var _is_warm_or_dark_arena: bool = false
static var _step_puff_tex: ImageTexture = null
var _knockback_offset_xz: Vector2 = Vector2.ZERO
var _lunge_offset_xz: Vector2 = Vector2.ZERO
var _sprite_height_m: float = 2.15
var _visual_top_m: float = 1.25
var _visual_mid_y_m: float = 0.62
var _visual_cx_off_m: float = 0.0
var _is_doubles_mode: bool = false
var _anchor_hp_below_ring: bool = false
var _oh_hp_img: Image = null
var _idle_overdrive_forced: bool = false
var _idle_overdrive_applied: bool = false
var _idle_base_speed: float = 2.6
var _idle_base_fps: float = 8.0
var _oh_hp_tex: ImageTexture = null
var _oh_hp_trail: float = 100.0
var _oh_last_hp_q: int = -1
var _oh_last_trail_q: int = -1
var _raw_creature_tex: Texture2D = null

# Unified 1v3 Story Trio Fusion Boss Part State (anchors head/core onto shared colossal chimera body)
var is_unified_trio_part: bool = false
var trio_part_slot: int = -1
var trio_part_y_lift: float = 0.0
var trio_part_shattered: bool = false
var trio_crack_overlay: Sprite3D = null
var unified_anim_breath_y: float = 0.0
var unified_anim_lunge_x: float = 0.0
var unified_anim_hit_flash: float = 0.0
var _trio_prev_alive: bool = true
var _has_unified_head_world_pos: bool = false
var _unified_head_world_pos: Vector3 = Vector3.ZERO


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

	# Crisp Pixel-Art Mini Overhead HP Bar attached directly above this fighter's head!
	overhead_hp_bar = _make_overhead_hp_bar()
	add_child(overhead_hp_bar)

	# Crisp Pixel-Art Overhead Stat-Change Chips (hidden at neutral; auto-shown on buffs/debuffs like PB Ranked!)
	overhead_stat_bar = _make_overhead_stat_bar()
	add_child(overhead_stat_bar)

	# Crisp Pixel-Art Hexagonal Energy Barrier shown strictly during real defensive moves (Protect/Detect/Spiky Shield)
	protect_barrier = _make_pixel_protect_barrier(side == 0)
	add_child(protect_barrier)

	# Permanent Clear Team Ownership Ground Ring (Cyan/Gold for Player, Crimson/Red for Opponent!)
	var t_ring_col := PLAYER_TEAM_RING_COLOR if side == 0 else ENEMY_TEAM_RING_COLOR
	team_ring = _make_ground_ring(0.76, t_ring_col, 0.068)
	team_ring.name = "PlayerTeamGroundRing" if side == 0 else "OpponentTeamGroundRing"
	team_ring.visible = true
	add_child(team_ring)

	# Crisp Warm-Gold Active Focus Ring orbiting outside Player's Cyan team ring when focused!
	focus_ring = _make_ground_ring(0.90, PLAYER_FOCUS_GOLD_COLOR, 0.052)
	focus_ring.name = "AmberFocusRing"
	focus_ring.visible = false
	add_child(focus_ring)

	# Crisp Crimson Target-Lock Ground Reticle orbiting outside Opponent's Crimson team ring when targeted!
	target_reticle = _make_target_reticle(0.92, ENEMY_TEAM_RING_COLOR)
	target_reticle.name = "TargetLockReticle"
	target_reticle.visible = false
	add_child(target_reticle)

	# Soft Crimson Rim-Outline Sprite shown automatically on Enemy Fighter during Mirror Matches!
	mirror_rim_sprite = Sprite3D.new()
	mirror_rim_sprite.name = "MirrorMatchRimOutline"
	mirror_rim_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mirror_rim_sprite.shaded = false
	mirror_rim_sprite.double_sided = true
	mirror_rim_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	mirror_rim_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	mirror_rim_sprite.render_priority = 1
	mirror_rim_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mirror_rim_sprite.visible = false
	add_child(mirror_rim_sprite)

	# Reach ring kept dormant to avoid cluttered floor circles (API node preserved)
	reach_ring = _make_ground_ring(2.10, Color(0.22, 0.92, 1.0, 0.0), 0.02)
	reach_ring.name = "ReachRing"
	reach_ring.visible = false
	add_child(reach_ring)

	# Golden Primal Awakening overclock ring
	primal_ring = _make_ground_ring(0.96, Color(1.0, 0.80, 0.22, 0.78), 0.05)
	primal_ring.name = "PrimalRing"
	primal_ring.visible = false
	add_child(primal_ring)

	windup_light = HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 1.05, 0.0), Color(1.0, 0.86, 0.34), 0.0, 2.8)

	# Crisp pixel footstep dust/ember/splash puffs emitted while hopping across the arena
	_step_dust = CPUParticles3D.new()
	_step_dust.name = "FootstepDustParticles"
	_step_dust.position = Vector3(0.0, 0.06, 0.0)
	_step_dust.amount = 10
	_step_dust.lifetime = 0.34
	_step_dust.direction = Vector3(0.0, 0.65, 0.0)
	_step_dust.spread = 58.0
	_step_dust.gravity = Vector3(0.0, -0.6, 0.0)
	_step_dust.initial_velocity_min = 0.35
	_step_dust.initial_velocity_max = 0.95
	_step_dust.emitting = false
	var dqm := QuadMesh.new()
	dqm.size = Vector2(0.16, 0.16)
	_step_dust_mat = StandardMaterial3D.new()
	_step_dust_mat.albedo_texture = _get_footstep_puff_texture()
	_step_dust_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_step_dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_step_dust_mat.billboard_keep_scale = true
	_step_dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_step_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_step_dust_mat.albedo_color = Color(0.86, 0.80, 0.68, 0.66)
	_step_dust_mat.render_priority = 3
	dqm.material = _step_dust_mat
	_step_dust.mesh = dqm
	add_child(_step_dust)


static func _get_footstep_puff_texture() -> ImageTexture:
	if _step_puff_tex != null:
		return _step_puff_tex
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(8):
		for x in range(8):
			var d := Vector2(float(x) - 3.5, float(y) - 3.5).length()
			if d <= 2.1:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.96))
			elif d <= 3.2:
				img.set_pixel(x, y, Color(0.92, 0.92, 0.92, 0.62))
	_step_puff_tex = ImageTexture.create_from_image(img)
	return _step_puff_tex


func set_arena_footstep_theme(theme_id: String) -> void:
	_active_footstep_theme = theme_id.strip_edges().to_lower()
	_is_warm_or_dark_arena = WARM_OR_DARK_ARENA_THEMES.has(_active_footstep_theme)
	_apply_shiny_contrast_lift()
	if _step_dust_mat == null:
		return
	match _active_footstep_theme:
		"volcanic_cavern", "kpg_crater":
			_step_dust_mat.albedo_color = Color(1.0, 0.56, 0.20, 0.86)
			_step_dust_mat.emission_enabled = true
			_step_dust_mat.emission = Color(1.0, 0.44, 0.14)
			_step_dust_mat.emission_energy_multiplier = 1.35
		"waterfront_shoreline":
			_step_dust_mat.albedo_color = Color(0.68, 0.94, 1.0, 0.80)
			_step_dust_mat.emission_enabled = false
		"storm_glass_deck":
			_step_dust_mat.albedo_color = Color(0.38, 0.92, 1.0, 0.84)
			_step_dust_mat.emission_enabled = true
			_step_dust_mat.emission = Color(0.28, 0.86, 1.0)
			_step_dust_mat.emission_energy_multiplier = 1.25
		"jurassic_canopy", "meadow_clearing":
			_step_dust_mat.albedo_color = Color(0.80, 0.84, 0.64, 0.66)
			_step_dust_mat.emission_enabled = false
		_:
			_step_dust_mat.albedo_color = Color(0.90, 0.78, 0.58, 0.68)
			_step_dust_mat.emission_enabled = false


func bind_battler(b: ArenaBattler, p_party_idx: int = -1, p_roster_idx: int = 0) -> void:
	field_generation += 1
	_reset_visual_pose()
	battler = b
	party_index = p_party_idx
	roster_index = p_roster_idx
	# Clear transient faint/ball/guard/windup states cleanly so swapped-in fighters NEVER stay frozen or hidden!
	absorbed_into_ball = false
	vfx_vanished = false
	arena_vel_xz = Vector2.ZERO
	hit_stun_timer = 0.0
	active_attack_uid = -1
	dodge_iframe = 0.0
	dodge_endlag_timer = 0.0
	guard_timer = 0.0
	guard_elapsed = 0.0
	guard_caught_hit = false
	guard_was_manual = false
	guard_was_perfect = false
	guard_whiff_recovery_timer = 0.0
	windup_move = null
	windup_attack_uid = -1
	queued_move = null
	if is_instance_valid(protect_barrier):
		protect_barrier.visible = false
	if is_instance_valid(battler):
		battler.pb_ranked_rules_enabled = not battler.turn_based_mode
		hp_trail = float(battler.hp)
		_oh_hp_trail = float(battler.hp)
		_oh_last_hp_q = -1
		_oh_last_trail_q = -1
		_oh_last_stat_sig = "__force_refresh__"
		_update_overhead_hp_bar(0.0)
		if battler.hp <= 0 or battler.state == ArenaBattler.State.FAINT:
			set_fighter_state(FighterState.FAINTED)
		elif battler.status == ArenaBattler.StatusCondition.SLEEP:
			set_fighter_state(FighterState.SLEEPING)
		else:
			set_fighter_state(FighterState.IDLE_MOVE)
	visible = (not absorbed_into_ball) and (not vfx_vanished) and (is_alive() or is_unified_trio_part)


func reset_for_match(start_xz: Vector2) -> void:
	_reset_visual_pose()
	arena_pos_xz = start_xz
	arena_vel_xz = Vector2.ZERO
	absorbed_into_ball = false
	facing_xz = Vector2.RIGHT if side == 0 else Vector2.LEFT
	position = Vector3(start_xz.x, 0.0, start_xz.y)
	velocity = Vector3.ZERO
	fighter_state = FighterState.IDLE_MOVE
	state_timer = 0.0
	windup_move = null
	windup_attack_uid = -1
	windup_target_slot = 0
	active_attack_uid = -1
	queued_move = null
	dodge_cd = 0.0
	dodge_iframe = 0.0
	dodge_endlag_timer = 0.0
	dodge_charges = 2
	dodge_charge_timer = 0.0
	dodge_fatigue_timer = 0.0
	last_dodge_was_fatigued = false
	dodge_dir_xz = Vector2.ZERO
	guard_timer = 0.0
	guard_elapsed = 0.0
	guard_cd = 0.0
	guard_caught_hit = false
	guard_was_manual = false
	guard_was_perfect = false
	guard_whiff_recovery_timer = 0.0
	guard_strain = 0.0
	guard_strain_decay_delay = 0.0
	stagger_immune_timer = 0.0
	guarded_attack_uids.clear()
	perfect_parried_attack_uids.clear()
	ai_evaluated_attack_uids.clear()
	ai_parry_evaluated_uids.clear()
	switch_cd = 0.0
	hit_stun_timer = 0.0
	ai_think_timer = 0.45 if side == 0 else 0.72
	if is_instance_valid(battler):
		battler.pb_ranked_rules_enabled = not battler.turn_based_mode
		battler.reset_pb_ranked_battle_counters()
		hp_trail = float(battler.hp)
		_oh_hp_trail = float(battler.hp)
		_oh_last_hp_q = -1
		_oh_last_trail_q = -1
		_oh_last_stat_sig = "__force_refresh__"
		_update_overhead_hp_bar(0.0)
		if battler.hp <= 0 or battler.state == ArenaBattler.State.FAINT:
			fighter_state = FighterState.FAINTED
	visible = is_alive()


func set_fighter_state(new_state: int, duration: float = 0.0) -> void:
	var old_state := fighter_state
	var was_visible := visible
	fighter_state = new_state
	state_timer = maxf(0.0, duration)
	if new_state == FighterState.WINDUP:
		_windup_visual_duration = maxf(0.01, duration)
	if old_state != new_state:
		if old_state == FighterState.WINDUP and is_instance_valid(battler) and not battler.turn_based_mode:
			battler._is_winding_up_attack = false
			battler._windup_timer = 0.0
			if battler._two_turn_vanished:
				battler._two_turn_vanished = false
				battler._untargetable_timer = 0.0
				battler._untargetable_move_id = ""
		if new_state in [FighterState.STAGGERED, FighterState.DODGING, FighterState.SLEEPING, FighterState.FAINTED]:
			set_vfx_vanished(false)
			_lunge_offset_xz = Vector2.ZERO
			_clear_windup_light()
		if new_state == FighterState.FAINTED:
			if was_visible and not absorbed_into_ball and _animations_enabled():
				_faint_visual_time = FAINT_VISUAL_SEC
				visible = true
			MesozoicVFXManager.stop_shiny_ambient_glint(self)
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


func is_in_defensive_recovery() -> bool:
	## Shared defensive buffer lock: true during GRD whiff recovery or DDG end-lag.
	return guard_whiff_recovery_timer > 0.0 or dodge_endlag_timer > 0.0


func can_activate_dodge() -> bool:
	if classic_turn_mode or not is_alive() or battler.turn_based_mode:
		return false
	if dodge_charges <= 0:
		return false
	# Shared Defensive Buffer: cannot cancel from GRD whiff recovery, active GRD, or DDG end-lag into DDG
	if guard_whiff_recovery_timer > 0.0 or dodge_endlag_timer > 0.0 or guard_timer > 0.0:
		return false
	if fighter_state in [FighterState.SLEEPING, FighterState.FAINTED, FighterState.STAGGERED, FighterState.DODGING, FighterState.GUARDING]:
		return false
	return true


func can_activate_guard() -> bool:
	if classic_turn_mode or not is_alive() or battler.turn_based_mode:
		return false
	# Strict PB Ranked hitstun lockout: CANNOT activate Guard while already in hitstun / being hit!
	if hit_stun_timer > 0.0:
		return false
	# Shared Defensive Buffer: cannot cancel directly from DDG end-lag or GRD whiff recovery into GRD!
	if dodge_endlag_timer > 0.0 or guard_whiff_recovery_timer > 0.0:
		return false
	if guard_cd > 0.0 or guard_timer > 0.0:
		return false
	if fighter_state in [FighterState.STAGGERED, FighterState.SLEEPING, FighterState.FAINTED, FighterState.DODGING, FighterState.GUARDING]:
		return false
	return true


func is_guarding_attack(attack_uid: int) -> bool:
	if guard_timer > 0.0:
		return true
	if attack_uid >= 0 and guarded_attack_uids.has(attack_uid):
		return true
	return false


func register_guarded_attack(attack_uid: int) -> void:
	guard_caught_hit = true
	if attack_uid >= 0:
		guarded_attack_uids[attack_uid] = true


func is_perfect_parried_attack(attack_uid: int) -> bool:
	return attack_uid >= 0 and perfect_parried_attack_uids.has(attack_uid)


func register_perfect_parried_attack(attack_uid: int) -> void:
	register_guarded_attack(attack_uid)
	if attack_uid >= 0:
		perfect_parried_attack_uids[attack_uid] = true


func prune_guarded_attacks(live_uids: Dictionary) -> void:
	for uid_dict in [guarded_attack_uids, perfect_parried_attack_uids, ai_evaluated_attack_uids, ai_parry_evaluated_uids]:
		if uid_dict.is_empty():
			continue
		var stale: Array = []
		for uid in uid_dict.keys():
			if not live_uids.has(uid):
				stale.append(uid)
		for uid in stale:
			uid_dict.erase(uid)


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


var _juice_scale_mult: Vector2 = Vector2.ONE
var _juice_scale_tween: Tween = null


func trigger_attack_snap_tween(is_heavy: bool = false) -> void:
	## Snappy TRANS_CUBIC / TRANS_BACK 3D lunge stretch & spring rebound on move release!
	if not is_inside_tree():
		return
	if is_instance_valid(_juice_scale_tween):
		_juice_scale_tween.kill()
	var peak := Vector2(1.18, 0.86) if is_heavy else Vector2(1.11, 0.91)
	_juice_scale_tween = create_tween()
	_juice_scale_tween.tween_property(self, "_juice_scale_mult", peak, 0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_juice_scale_tween.tween_property(self, "_juice_scale_mult", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func trigger_hit_knockback(from_dir_xz: Vector2, strength: float = 0.38) -> void:
	var dir := from_dir_xz.normalized() if from_dir_xz.length_squared() > 0.0001 else Vector2(-facing_xz.x, -facing_xz.y)
	_knockback_offset_xz = dir * clampf(strength, 0.12, 0.65)
	if is_inside_tree():
		if is_instance_valid(_juice_scale_tween):
			_juice_scale_tween.kill()
		var heavy := strength >= 0.42
		var squash := Vector2(1.22, 0.80) if heavy else Vector2(1.13, 0.88)
		_juice_scale_tween = create_tween()
		_juice_scale_tween.tween_property(self, "_juice_scale_mult", squash, 0.055).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_juice_scale_tween.tween_property(self, "_juice_scale_mult", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_instance_valid(billboard):
		billboard.trigger_hit_feedback(dir)


func configure_unified_trio_part(enabled: bool, slot_idx: int = -1, y_lift: float = 0.0) -> void:
	is_unified_trio_part = enabled
	trio_part_slot = slot_idx if enabled else -1
	trio_part_y_lift = y_lift if enabled else 0.0
	trio_part_shattered = false
	_trio_prev_alive = true
	_has_unified_head_world_pos = false
	unified_anim_breath_y = 0.0
	unified_anim_lunge_x = 0.0
	unified_anim_hit_flash = 0.0
	if is_instance_valid(overhead_hp_bar):
		overhead_hp_bar.visible = not enabled
	if is_instance_valid(team_ring):
		team_ring.visible = not enabled
	if is_instance_valid(billboard):
		# The modular 3-headed Kaiju rig in HD2DBattleStage renders torso + 3 articulated heads directly!
		billboard.visible = not enabled
		if is_instance_valid(billboard.shadow_decal):
			billboard.shadow_decal.visible = not enabled
	if is_instance_valid(_step_dust) and enabled:
		_step_dust.emitting = false
	if enabled and not is_instance_valid(trio_crack_overlay):
		var cr := Sprite3D.new()
		cr.name = "TrioShatterCrackOverlay"
		cr.texture = HD2DEnvironment.load_pixel_tex("res://assets/battle/trio_part_shatter_cracks.png")
		cr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		cr.shaded = false
		cr.double_sided = true
		cr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		cr.pixel_size = 0.026
		cr.render_priority = 10
		cr.visible = false
		cr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cr)
		trio_crack_overlay = cr
	elif is_instance_valid(trio_crack_overlay):
		trio_crack_overlay.visible = false


func apply_unified_rig_motion(breath_y: float, lunge_x: float, hit_flash: float) -> void:
	unified_anim_breath_y = breath_y
	unified_anim_lunge_x = lunge_x
	unified_anim_hit_flash = hit_flash


func set_unified_head_world_pos(world_pos: Vector3) -> void:
	_has_unified_head_world_pos = true
	_unified_head_world_pos = world_pos


func get_target_focus_world_pos() -> Vector3:
	if is_unified_trio_part:
		if _has_unified_head_world_pos:
			return _unified_head_world_pos
		var droop := -0.22 if trio_part_shattered else 0.0
		var y_mid := trio_part_y_lift + _sprite_height_m * 0.48 + unified_anim_breath_y + droop
		return Vector3(arena_pos_xz.x + unified_anim_lunge_x, y_mid, arena_pos_xz.y)
	return Vector3(arena_pos_xz.x, _sprite_height_m * 0.50, arena_pos_xz.y)


func consume_just_shattered() -> bool:
	if not is_unified_trio_part:
		return false
	var alive_now := is_alive()
	if _trio_prev_alive and not alive_now:
		_trio_prev_alive = false
		return true
	_trio_prev_alive = alive_now
	return false


func _animations_enabled() -> bool:
	return TrainerSettings == null or TrainerSettings.battle_animations_enabled


func play_ability_proc(accent: Color) -> bool:
	if not is_alive() or not visible or not _animations_enabled():
		return false
	_ability_rim_color = accent
	_ability_rim_time = ABILITY_RIM_SEC
	billboard.set_cue_rim(accent, 1.5, Vector2(-0.55 * facing_xz.x, -0.7))
	return true


func _clear_windup_light() -> void:
	if is_instance_valid(windup_light):
		windup_light.light_energy = 0.0


func _reset_visual_pose() -> void:
	visual_generation += 1
	vfx_vanished = false
	_ability_rim_time = 0.0
	_faint_visual_time = 0.0
	_knockback_offset_xz = Vector2.ZERO
	_lunge_offset_xz = Vector2.ZERO
	if is_instance_valid(_juice_scale_tween):
		_juice_scale_tween.kill()
	_juice_scale_mult = Vector2.ONE
	_clear_windup_light()
	if is_instance_valid(billboard):
		billboard.position = Vector3.ZERO
		billboard.scale = Vector3.ONE
		billboard.pose_scale = Vector3.ONE
		billboard.base_modulate = Color.WHITE
		billboard.set_vertical_hop(0.0)
		billboard.clear_combat_feedback()


func set_absorbed_into_ball(absorbed: bool) -> void:
	absorbed_into_ball = absorbed
	if absorbed:
		_reset_visual_pose()
		visible = false
		if is_instance_valid(_step_dust):
			_step_dust.emitting = false
	else:
		visible = (not vfx_vanished) and (is_alive() or is_unified_trio_part)


func set_vfx_vanished(vanished: bool) -> void:
	vfx_vanished = vanished
	if vanished:
		visible = false
		if is_instance_valid(_step_dust):
			_step_dust.emitting = false
	else:
		visible = (not absorbed_into_ball) and (is_alive() or is_unified_trio_part)


func update_visuals(delta: float, anim_t: float, is_focused: bool, is_targeted: bool, look_target_xz: Vector2) -> void:
	if absorbed_into_ball or vfx_vanished:
		visible = false
		_clear_windup_light()
		if is_instance_valid(_step_dust):
			_step_dust.emitting = false
		return
	var alive_now := is_alive()
	var animate := _animations_enabled()
	_faint_visual_time = maxf(0.0, _faint_visual_time - delta) if animate and not alive_now else 0.0
	var faint_alpha := _faint_visual_time / FAINT_VISUAL_SEC
	if is_unified_trio_part:
		# Unified 1v3 Trio Boss parts NEVER disappear on KO — shattered heads remain visibly cracked & dimmed on the fused body!
		visible = true
		trio_part_shattered = not alive_now
	else:
		visible = alive_now or _faint_visual_time > 0.0
		trio_part_shattered = false
	if not visible:
		if is_instance_valid(_step_dust):
			_step_dust.emitting = false
		return

	var to_target := (look_target_xz - arena_pos_xz)
	var fwd_2d := to_target.normalized() if to_target.length_squared() > 0.001 else facing_xz
	_knockback_offset_xz = _knockback_offset_xz.lerp(Vector2.ZERO, clampf(delta * 14.0, 0.0, 1.0))

	var target_lunge := Vector2.ZERO
	var cast_hop_y := 0.0
	var is_casting := animate and alive_now and not trio_part_shattered
	if windup_move != null:
		set_last_cast_from_move(windup_move)
	var cast_cat := last_cast_category
	var cast_col := last_cast_color
	if is_casting:
		if fighter_state == FighterState.WINDUP:
			if cast_cat == MoveVFXData.Category.SPECIAL:
				# Focused elemental energy gather with subtle micro-tremble & hover lift
				target_lunge = -fwd_2d * 0.14 + Vector2(sin(anim_t * 68.0) * 0.03, cos(anim_t * 54.0) * 0.02)
				cast_hop_y = 0.09 + sin(anim_t * 32.0) * 0.02
			elif cast_cat == MoveVFXData.Category.STATUS:
				# Rising ceremonial cast anticipation
				target_lunge = Vector2.ZERO
				cast_hop_y = 0.12
			else:
				# Snappy coiled physical crouch-back anticipation before explosive strike!
				target_lunge = -fwd_2d * (0.20 if is_unified_trio_part else 0.28)
		elif fighter_state == FighterState.ACTIVE_ATTACK:
			if cast_cat == MoveVFXData.Category.SPECIAL:
				# Crisp beam/projectile launch recoil kickback!
				target_lunge = -fwd_2d * 0.20
				cast_hop_y = 0.06
			elif cast_cat == MoveVFXData.Category.STATUS:
				# Graceful cast peak hover!
				target_lunge = Vector2.ZERO
				cast_hop_y = 0.20
			else:
				# Dynamic forward snap-lunge with mini-leap arc!
				target_lunge = fwd_2d * (0.34 if is_unified_trio_part else 0.42)
				cast_hop_y = 0.16
	_lunge_offset_xz = _lunge_offset_xz.lerp(target_lunge, clampf(delta * 24.0, 0.0, 1.0))

	var is_moving := (not is_unified_trio_part) and arena_vel_xz.length_squared() > 0.16 and fighter_state in [FighterState.IDLE_MOVE, FighterState.DODGING]
	if is_instance_valid(_step_dust):
		_step_dust.emitting = is_moving

	if is_instance_valid(billboard) and billboard.sprite != null:
		billboard.visible = not is_unified_trio_part
		if is_unified_trio_part and is_instance_valid(billboard.shadow_decal):
			billboard.shadow_decal.visible = false
		var should_flip := _face_left(look_target_xz.x < arena_pos_xz.x)
		billboard.sprite.flip_h = should_flip
		if is_unified_trio_part:
			# Modular 3-headed Kaiju rig in HD2DBattleStage renders torso + articulated heads;
			# keep per-part fracture cracks anchored directly onto the exact shattered Kaiju head!
			if is_instance_valid(trio_crack_overlay):
				trio_crack_overlay.visible = trio_part_shattered
				if trio_part_shattered:
					var crack_w := get_target_focus_world_pos() + Vector3(0.0, 0.02, 0.16)
					if is_inside_tree():
						trio_crack_overlay.global_position = crack_w
					else:
						trio_crack_overlay.position = crack_w - position
					var crack_pulse := 0.78 + 0.20 * sin(anim_t * 5.2 + float(trio_part_slot))
					trio_crack_overlay.modulate = Color(1.0, 0.58, 0.34, crack_pulse)
		else:
			# Crisp BW2/PMD rhythmic idle breathing + hop-step + fluid category-aware squash/stretch anchored to feet
			var phase_off := float(side) * 1.9 + float(slot_index) * 1.2
			var sprite_time := floorf(anim_t * 16.0) / 16.0
			var breath := sin(sprite_time * 4.0 + phase_off) if animate else 0.0
			var hop_y := (absf(sin(sprite_time * 11.2 + phase_off)) * 0.10 if animate and is_moving else maxf(0.0, breath) * 0.032) + cast_hop_y
			var pixel := maxf(0.001, billboard.sprite.pixel_size)
			var total_off := (_knockback_offset_xz + _lunge_offset_xz).snapped(Vector2.ONE * pixel) if animate else Vector2.ZERO
			billboard.position = Vector3(total_off.x, 0.0, total_off.y)
			billboard.set_vertical_hop(hop_y)
			if is_instance_valid(battler):
				var hover := 0.12 if animate and not battler.is_grounded() and alive_now else 0.0
				billboard.hover_lift_m = hover
			var sy := 1.0 + breath * 0.036
			var sx := 1.0 - breath * 0.020
			if animate and fighter_state == FighterState.WINDUP:
				if cast_cat == MoveVFXData.Category.SPECIAL:
					sx = 0.94 + sin(anim_t * 42.0) * 0.03
					sy = 1.06 - sin(anim_t * 42.0) * 0.03
				elif cast_cat == MoveVFXData.Category.STATUS:
					sx = 0.92
					sy = 1.10
				else:
					sx = 1.14
					sy = 0.85
			elif animate and fighter_state == FighterState.ACTIVE_ATTACK:
				if cast_cat == MoveVFXData.Category.SPECIAL:
					sx = 1.11
					sy = 0.90
				elif cast_cat == MoveVFXData.Category.STATUS:
					sx = 0.90
					sy = 1.13
				else:
					sx = 0.88
					sy = 1.12
			if not alive_now:
				sx = lerpf(1.16, 1.0, faint_alpha)
				sy = lerpf(0.58, 1.0, faint_alpha)
			var juice_scale := _juice_scale_mult if animate else Vector2.ONE
			billboard.pose_scale = Vector3(sx * juice_scale.x, sy * juice_scale.y, 1.0)
			match fighter_state:
				FighterState.DODGING:
					billboard.base_modulate = Color(0.55, 0.96, 1.0, 0.72) if is_player() else Color(1.0, 0.82, 0.55, 0.72)
				FighterState.GUARDING:
					billboard.base_modulate = Color(0.66, 0.94, 1.0, 1.0)
				FighterState.SLEEPING:
					if is_instance_valid(battler) and battler.status == ArenaBattler.StatusCondition.FREEZE:
						billboard.base_modulate = Color(0.56, 0.90, 1.0, 0.96)
					else:
						billboard.base_modulate = Color(0.70, 0.76, 0.94, 0.92)
				FighterState.STAGGERED:
					billboard.base_modulate = Color(1.0, 0.64, 0.54, 1.0)
				FighterState.WINDUP:
					var pulse := 1.08 + 0.16 * sin(anim_t * 34.0)
					billboard.base_modulate = Color.WHITE.lerp(cast_col.lightened(0.35), 0.34) * Color(pulse, pulse, pulse, 1.0)
				FighterState.ACTIVE_ATTACK:
					billboard.base_modulate = Color.WHITE.lerp(cast_col.lightened(0.45), 0.24)
				_:
					# Subtle soft crimson highlight tint on enemy fighter during Mirror Matches,
					# or +8% unshaded brightness lift for Shiny battlers on warm/dark arenas!
					var idle_mod := SHINY_WARM_ARENA_LIFT if (is_instance_valid(battler) and battler.is_shiny and _is_warm_or_dark_arena) else Color.WHITE
					billboard.base_modulate = Color(1.06, 0.90, 0.88, 1.0) if (is_mirror_match_enemy and not is_player()) else idle_mod
			if is_instance_valid(battler) and (battler._two_turn_vanished or battler._untargetable_timer > 0.0):
				billboard.base_modulate.a = 0.22
			if not alive_now:
				billboard.base_modulate.a = faint_alpha
			if is_instance_valid(trio_crack_overlay):
				trio_crack_overlay.visible = false

	if is_instance_valid(mirror_rim_sprite):
		var show_rim := is_mirror_match_enemy and (not is_player()) and is_alive() and (not is_unified_trio_part) and mirror_rim_sprite.texture != null
		mirror_rim_sprite.visible = show_rim
		if show_rim and is_instance_valid(billboard) and billboard.sprite != null:
			mirror_rim_sprite.flip_h = billboard.sprite.flip_h
			mirror_rim_sprite.position = billboard.position + billboard.sprite.position + Vector3(0.0, 0.0, -0.025)
			mirror_rim_sprite.scale = billboard.sprite.scale * Vector3(1.02, 1.02, 1.0)
			var rim_pulse := 0.86 + 0.14 * sin(anim_t * 6.0)
			mirror_rim_sprite.modulate = Color(1.0, 0.96, 0.96, rim_pulse)

	if is_instance_valid(team_ring):
		team_ring.visible = (not classic_turn_mode) and (not is_unified_trio_part) and is_alive()
		if team_ring.visible:
			var t_pulse := 1.0 + sin(anim_t * 3.8 + float(side) * 1.5) * 0.025
			team_ring.scale = Vector3(t_pulse, 0.14, t_pulse)

	_ability_rim_time = maxf(0.0, _ability_rim_time - delta) if animate and alive_now else 0.0
	var windup := is_casting and fighter_state == FighterState.WINDUP
	var charge := 0.0
	if windup:
		charge = 0.35 + 0.65 * (1.0 - clampf(state_timer / _windup_visual_duration, 0.0, 1.0))
	if is_instance_valid(windup_light):
		windup_light.light_color = cast_col
		windup_light.light_energy = 1.55 * charge
	if is_instance_valid(billboard):
		var proc_weight := _ability_rim_time / ABILITY_RIM_SEC
		var rim_dir := Vector2(signf(fwd_2d.x), -0.65)
		var rim_col := _ability_rim_color if proc_weight > 0.0 else cast_col
		billboard.set_cue_rim(rim_col, maxf(1.5 * proc_weight, 0.9 * charge), rim_dir)

	if is_instance_valid(protect_barrier):
		protect_barrier.visible = guard_timer > 0.0 or (is_instance_valid(battler) and battler.is_protected())
		if protect_barrier.visible:
			var gsc := 1.0 + sin(anim_t * 14.0) * 0.04
			protect_barrier.scale = Vector3(gsc, gsc, gsc)

	if is_instance_valid(focus_ring):
		focus_ring.visible = is_player() and is_focused and ((not classic_turn_mode) or _is_doubles_mode)
		if focus_ring.visible:
			var sc := 1.0 + sin(anim_t * 5.0) * 0.04
			focus_ring.scale = Vector3(sc, 0.12, sc)
			focus_ring.rotation.y += delta * 1.4

	if is_instance_valid(reach_ring):
		reach_ring.visible = false

	if is_instance_valid(target_reticle):
		target_reticle.visible = (not is_player()) and is_targeted and is_alive() and (not is_unified_trio_part) and ((not classic_turn_mode) or _is_doubles_mode)
		if target_reticle.visible:
			var tsc := 1.0 + sin(anim_t * 8.0) * 0.08
			target_reticle.scale = Vector3(tsc, 1.0, tsc)
			target_reticle.rotation.y -= delta * 2.5

	if is_instance_valid(primal_ring) and is_instance_valid(battler):
		primal_ring.visible = battler.is_primal_awakened
		if primal_ring.visible:
			primal_ring.rotation.y -= delta * 3.2
		_sync_primal_aura(battler.is_primal_awakened, anim_t)
		var want_ov := _idle_overdrive_forced or battler.is_primal_awakened
		if want_ov != _idle_overdrive_applied:
			_apply_idle_overdrive_state(want_ov)

	_update_overhead_hp_bar(delta)


func _sync_primal_aura(active: bool, anim_t: float) -> void:
	if not active:
		if is_instance_valid(_primal_aura_gpu):
			_primal_aura_gpu.emitting = false
			_primal_aura_gpu.visible = false
		if is_instance_valid(_primal_aura_light):
			_primal_aura_light.visible = false
		return
	var elem_col := Color("#F4A236")
	if is_instance_valid(battler) and not battler.types.is_empty():
		elem_col = MoveDatabase.TYPE_COLORS.get(battler.types[0], elem_col) as Color
	if not is_instance_valid(_primal_aura_gpu):
		_primal_aura_gpu = GPUParticles3D.new()
		_primal_aura_gpu.name = "PrimalAwakenAuraParticles"
		_primal_aura_gpu.amount = 24
		_primal_aura_gpu.lifetime = 0.72
		_primal_aura_gpu.local_coords = true
		_primal_aura_gpu.position = Vector3(0.0, 0.28, 0.0)
		var pmat := ParticleProcessMaterial.new()
		pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pmat.emission_ring_radius = 0.82
		pmat.emission_ring_inner_radius = 0.44
		pmat.emission_ring_height = 0.25
		pmat.emission_ring_axis = Vector3.UP
		pmat.direction = Vector3(0.0, 1.0, 0.0)
		pmat.spread = 18.0
		pmat.gravity = Vector3(0.0, 0.4, 0.0)
		pmat.initial_velocity_min = 1.15
		pmat.initial_velocity_max = 2.15
		pmat.scale_min = 0.75
		pmat.scale_max = 1.45
		pmat.color = elem_col.lightened(0.18)
		_primal_aura_gpu.process_material = pmat
		var qm := QuadMesh.new()
		qm.size = Vector2(0.16, 0.16)
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sm.albedo_color = elem_col.lightened(0.25)
		sm.emission_enabled = true
		sm.emission = elem_col
		sm.emission_energy_multiplier = 2.4
		qm.material = sm
		_primal_aura_gpu.draw_pass_1 = qm
		add_child(_primal_aura_gpu)
	_primal_aura_gpu.visible = true
	_primal_aura_gpu.emitting = true
	if not is_instance_valid(_primal_aura_light):
		_primal_aura_light = OmniLight3D.new()
		_primal_aura_light.name = "PrimalAwakenLight"
		_primal_aura_light.position = Vector3(0.0, 1.05, 0.0)
		_primal_aura_light.omni_range = 3.8
		add_child(_primal_aura_light)
	_primal_aura_light.visible = true
	_primal_aura_light.light_color = elem_col
	_primal_aura_light.light_energy = 1.55 + 0.35 * sin(anim_t * 9.0)


func get_overhead_hp_ratio() -> float:
	if not is_instance_valid(battler) or battler.max_hp <= 0:
		return 0.0
	return clampf(float(battler.hp) / float(battler.max_hp), 0.0, 1.0)


func configure_doubles_hp_anchor(is_doubles: bool, below_ring: bool) -> void:
	_is_doubles_mode = is_doubles
	_anchor_hp_below_ring = is_doubles and below_ring
	_update_overhead_hp_bar(0.0)


func set_sprite_texture(tex: Texture2D, height_m: float = 1.66) -> void:
	var sp_hint: String = ""
	var member: Dictionary = {}
	if is_instance_valid(battler):
		if battler.is_player and battler.party_index >= 0 and battler.party_index < GameState.party.size():
			member = GameState.party[battler.party_index]
		var fid_h := battler.current_form_id.strip_edges().to_lower()
		if not fid_h.is_empty() and (LegendaryFormManager.has_form(fid_h) or DeoxysFormDB.FORM_ORDER.has(fid_h)):
			sp_hint = fid_h
		elif battler.is_triple_fused:
			var t_entry: Dictionary = {}
			if battler.is_player and battler.party_index >= 0 and battler.party_index < GameState.party.size():
				var pm: Dictionary = GameState.party[battler.party_index] as Dictionary
				t_entry = TriCoreRegistry.find_if_triple_entry_for_parents(pm.get("triple_species_ids", []) as Array)
			if t_entry.is_empty():
				t_entry = TriCoreRegistry.get_if_triple_entry_by_id(battler.species_id)
			sp_hint = str(t_entry.get("species_id", battler.species_id)) if not t_entry.is_empty() else ("triple_" + battler.species_id)
		else:
			sp_hint = battler.species_id
	var is_sh: bool = battler.is_shiny if is_instance_valid(battler) else false
	var anom_var: String = AnomalyVariantDB.sanitize_variant(battler.anomaly_variant) if is_instance_valid(battler) else ""
	var skin := FusionSpriteBuilder.resolve_effective_sprite_key(member)
	var custom_skin := skin not in ["", "base:default", "if_alt:0"]
	if is_sh and not custom_skin and anom_var.is_empty() and not is_using_back_sprite:
		var ded_sh := ShinyVisuals.load_dedicated_shiny_texture(sp_hint)
		if ded_sh != null:
			tex = ded_sh
	_raw_creature_tex = tex
	var is_alp: bool = battler.is_alpha if is_instance_valid(battler) else false
	var eff_h: float = height_m * (BalanceConfig.get_active().alpha_sprite_scale if is_alp else 1.0)
	_sprite_height_m = maxf(1.2, eff_h)
	_compute_visual_bounds_from_texture(tex, _sprite_height_m)
	if is_instance_valid(billboard) and tex != null:
		_front_faces_left = _art_faces_left(sp_hint, member)
		var init_flip := _face_left(not is_player())
		billboard.set_creature_texture(tex, eff_h, init_flip, true, sp_hint)
		if billboard.sprite != null:
			var arceus_plate_mat: ShaderMaterial = null
			if is_instance_valid(battler) and battler.species_id.strip_edges().to_lower() == "arceus" and LegendaryFormManager.is_arceus_plate(battler.held_item):
				arceus_plate_mat = LegendaryFormManager.make_arceus_plate_material_3d({ "species_id": "arceus", "held_item": battler.held_item, "is_shiny": is_sh }, tex, init_flip)
			if arceus_plate_mat != null:
				billboard.sprite.material_override = arceus_plate_mat
			elif not anom_var.is_empty():
				AnomalyVariantDB.apply_to_sprite_3d(billboard.sprite, anom_var, is_sh, init_flip)
			elif is_sh and not is_dedicated_shiny_back:
				if custom_skin:
					billboard.sprite.material_override = ShinyVisuals.make_shiny_material_3d(sp_hint, tex, init_flip)
				else:
					ShinyVisuals.apply_to_sprite_3d(billboard.sprite, sp_hint, is_sh, init_flip)
			else:
				var init_rage := 0.85 if (is_instance_valid(battler) and (battler.is_pure_primal_awakened() or battler.is_alpha)) else 0.0
				CombatJuice.apply_3d_combat_shader(billboard.sprite, tex, init_flip, init_rage, true)
			if billboard.sprite.material_override is ShaderMaterial:
				var idle_ctx: Dictionary = {
					"species_id": sp_hint,
					"types": battler.types if is_instance_valid(battler) else [],
					"ability": battler.ability if is_instance_valid(battler) else "",
					"is_triple_fused": battler.is_triple_fused if is_instance_valid(battler) else false,
				}
				var idle_params := SpriteIdleAnimator.get_motion_params(idle_ctx, 0.0 if is_player() else 1.73)
				_idle_base_speed = float(idle_params.get("speed", 2.6))
				_idle_base_fps = float(idle_params.get("fps_step", 8.0))
				SpriteIdleAnimator.apply_to_3d_material(billboard.sprite.material_override as ShaderMaterial, idle_ctx, 0.0 if is_player() else 1.73)
				var want_ov_init := _idle_overdrive_forced or (is_instance_valid(battler) and battler.is_primal_awakened)
				_apply_idle_overdrive_state(want_ov_init)
				if is_sh and is_inside_tree():
					SpriteIdleAnimator.play_shiny_sheen(billboard.sprite.material_override as ShaderMaterial, self, 0.58)
		_apply_shiny_contrast_lift()
		_sync_anomaly_aura_vfx(anom_var)
		_sync_shadow_aura_vfx(is_instance_valid(battler) and battler.is_shadow)
		_sync_protosynthesis_aura_vfx(is_instance_valid(battler) and battler.protosynthesis_active)
	_refresh_mirror_rim_sprite()
	if is_alp:
		if not is_instance_valid(_alpha_gpu):
			_alpha_gpu = ShinyVisuals.make_alpha_aura_particles_3d(0.84)
			_alpha_gpu.position = Vector3(0.0, 0.72, 0.0)
			add_child(_alpha_gpu)
		_alpha_gpu.emitting = true
		if not is_instance_valid(_alpha_eyes_3d):
			_alpha_eyes_3d = ShinyVisuals.make_alpha_crimson_eyes_3d(0.048)
			add_child(_alpha_eyes_3d)
		_alpha_eyes_3d.position = Vector3(_visual_cx_off_m, maxf(1.05, _visual_top_m * 0.74), 0.24)
		_alpha_eyes_3d.visible = true
		if not is_instance_valid(_alpha_light):
			_alpha_light = HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 1.15, 0.0), ShinyVisuals.ALPHA_GLOW_COLOR, 1.75, 3.6)
	else:
		if is_instance_valid(_alpha_gpu):
			_alpha_gpu.emitting = false
		if is_instance_valid(_alpha_eyes_3d):
			_alpha_eyes_3d.visible = false
	# Stack golden Shiny sparkle aura cleanly alongside crimson Alpha aura on Shiny Alphas!
	if is_sh:
		if not is_instance_valid(_shiny_aura_gpu):
			_shiny_aura_gpu = ShinyVisuals.make_shiny_sparkle_particles_3d(false, 0.92 if is_alp else 0.72)
			_shiny_aura_gpu.position = Vector3(0.0, 1.05 if is_alp else 0.88, 0.0)
			add_child(_shiny_aura_gpu)
		_shiny_aura_gpu.emitting = true
	elif is_instance_valid(_shiny_aura_gpu):
		_shiny_aura_gpu.emitting = false
		if is_instance_valid(_alpha_light):
			_alpha_light.light_energy = 0.0
	if is_instance_valid(overhead_hp_bar):
		overhead_hp_bar.position = Vector3(0.0, _visual_top_m + 0.24, 0.0)
	if is_instance_valid(protect_barrier):
		protect_barrier.position = Vector3(_visual_cx_off_m, get_vfx_center_y(), 0.0)
		var b_sp := protect_barrier.get_node_or_null("BarrierSprite") as Sprite3D
		if is_instance_valid(b_sp):
			b_sp.pixel_size = clampf(0.050 * get_vfx_radius_scale(), 0.044, 0.074)


func get_vfx_center_y() -> float:
	return maxf(0.86, _visual_mid_y_m)


func get_vfx_radius_scale() -> float:
	return clampf(_visual_top_m / 1.85, 0.85, 1.55)


func set_overdrive_intensity(active: bool) -> void:
	_idle_overdrive_forced = active
	_apply_idle_overdrive_state(_idle_overdrive_forced or (is_instance_valid(battler) and battler.is_primal_awakened))


func _apply_shiny_contrast_lift() -> void:
	## Keeps shiny battler gold & cyan accents vivid on warm/dark arenas (e.g. Amber Cavern /
	## Volcanic Caldera) by bypassing warm directional/ambient tinting and lifting brightness +8%.
	if not is_instance_valid(billboard) or billboard.sprite == null:
		return
	var is_sh: bool = is_instance_valid(battler) and battler.is_shiny
	var lift_active: bool = is_sh and _is_warm_or_dark_arena
	if billboard.sprite.material_override is ShaderMaterial:
		var sm := billboard.sprite.material_override as ShaderMaterial
		var fill := 0.72 if _is_warm_or_dark_arena else 0.56
		if sm.shader != null and sm.shader.resource_path.ends_with("combat_juice_3d.gdshader"):
			sm.set_shader_parameter("palette_fill", fill)
		elif sm.shader != null and sm.shader.resource_path.ends_with("ShinyPaletteSwap.gdshader"):
			sm.set_shader_parameter("unshaded_ambient_bypass", 1.0 if lift_active else fill)
			sm.set_shader_parameter("brightness_lift", 1.08 if lift_active else 1.0)
			sm.set_shader_parameter("modulate_color", Color.WHITE)
	else:
		billboard.sprite.shaded = not (lift_active or _is_warm_or_dark_arena)
	if fighter_state in [FighterState.IDLE_MOVE, FighterState.ACTIVE_ATTACK, FighterState.RECOVERY]:
		if is_mirror_match_enemy and not is_player():
			billboard.base_modulate = Color(1.06, 0.90, 0.88, 1.0)
		else:
			billboard.base_modulate = SHINY_WARM_ARENA_LIFT if lift_active else Color.WHITE


func set_idle_motion_mode(mode: int) -> void:
	var clamped := clampi(mode, 0, 2)
	if is_instance_valid(billboard) and is_instance_valid(billboard.sprite) and billboard.sprite.material_override is ShaderMaterial:
		var sm := billboard.sprite.material_override as ShaderMaterial
		sm.set_shader_parameter("motion_mode", clamped)
		sm.set_shader_parameter("strength_px", 1.5 if (is_instance_valid(battler) and battler.is_triple_fused) else 1.2)


func set_custom_shiny_hue_shift(custom_hue: float) -> void:
	if custom_hue < 0.0:
		return
	if is_instance_valid(billboard) and is_instance_valid(billboard.sprite) and billboard.sprite.material_override is ShaderMaterial:
		var sm := billboard.sprite.material_override as ShaderMaterial
		# Never clobber curated 3-zone palettes from shiny_palettes.json with raw hue shift
		if bool(sm.get_shader_parameter("use_curated_palette")):
			SpriteIdleAnimator.play_shiny_sheen(sm, self, 0.58)
			return
		sm.set_shader_parameter("is_shiny", true)
		sm.set_shader_parameter("hue_shift", fposmod(custom_hue, 1.0))
		sm.set_shader_parameter("shiny_hue_shift", fposmod(custom_hue, 1.0))
		SpriteIdleAnimator.play_shiny_sheen(sm, self, 0.58)


func _apply_idle_overdrive_state(active: bool) -> void:
	_idle_overdrive_applied = active
	if is_instance_valid(billboard) and is_instance_valid(billboard.sprite) and billboard.sprite.material_override is ShaderMaterial:
		SpriteIdleAnimator.set_overdrive_intensity(billboard.sprite.material_override as ShaderMaterial, active, _idle_base_speed, _idle_base_fps)


func _compute_visual_bounds_from_texture(tex: Texture2D, eff_h: float) -> void:
	_visual_top_m = eff_h * 0.72
	_visual_mid_y_m = eff_h * 0.36
	_visual_cx_off_m = 0.0
	if tex == null:
		return
	var rid_key: int = tex.get_rid().get_id()
	var norm_info: Dictionary = {}
	if _sprite_opaque_bounds_cache.has(rid_key):
		norm_info = _sprite_opaque_bounds_cache[rid_key] as Dictionary
	else:
		var src_img: Image = tex.get_image()
		if src_img != null and not src_img.is_empty():
			var w: int = src_img.get_width()
			var h: int = src_img.get_height()
			var min_x := w
			var max_x := -1
			var min_y := h
			var max_y := -1
			for py in range(h):
				for px in range(w):
					if src_img.get_pixel(px, py).a >= 0.45:
						if px < min_x: min_x = px
						if px > max_x: max_x = px
						if py < min_y: min_y = py
						if py > max_y: max_y = py
			if max_x >= min_x and max_y >= min_y and h > 0 and w > 0:
				# HD2DSpriteBillboard places sprite.offset.y = h * 0.48 (bottom at y = -0.02 * eff_h, row py maps to y = ((h - 1 - py) - 0.02*h) / h * eff_h)
				var top_norm: float = clampf((float(h - min_y) / float(h)) - 0.02, 0.28, 1.0)
				var bot_norm: float = clampf((float(h - 1 - max_y) / float(h)) - 0.02, 0.0, top_norm - 0.10)
				var cx_norm: float = (((float(min_x + max_x) * 0.5) - (float(w - 1) * 0.5)) / float(h))
				norm_info = { "top": top_norm, "bot": bot_norm, "cx": cx_norm }
		if _sprite_opaque_bounds_cache.size() >= 128:
			_sprite_opaque_bounds_cache.clear()
		_sprite_opaque_bounds_cache[rid_key] = norm_info
	if not norm_info.is_empty():
		var top_n: float = float(norm_info.get("top", 0.72))
		var bot_n: float = float(norm_info.get("bot", 0.02))
		var cx_n: float = float(norm_info.get("cx", 0.0))
		_visual_top_m = maxf(0.55, top_n * eff_h)
		_visual_mid_y_m = maxf(0.28, (top_n + bot_n) * 0.5 * eff_h)
		_visual_cx_off_m = cx_n * eff_h


func _sync_anomaly_aura_vfx(variant_id: String) -> void:
	var vk := AnomalyVariantDB.sanitize_variant(variant_id)
	if vk == _active_anomaly_variant and (vk.is_empty() or is_instance_valid(_anomaly_aura_gpu)):
		return
	_active_anomaly_variant = vk
	if is_instance_valid(_anomaly_aura_gpu):
		_anomaly_aura_gpu.queue_free()
		_anomaly_aura_gpu = null
	if is_instance_valid(_anomaly_light):
		_anomaly_light.queue_free()
		_anomaly_light = null
	if vk.is_empty():
		return
	_anomaly_aura_gpu = AnomalyVariantDB.make_anomaly_aura_particles_3d(vk, 0.82)
	if is_instance_valid(_anomaly_aura_gpu):
		_anomaly_aura_gpu.position = Vector3(0.0, 0.62, 0.0)
		add_child(_anomaly_aura_gpu)
	var aura_col := AnomalyVariantDB.get_variant_color(vk)
	_anomaly_light = HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 1.05, 0.0), aura_col, 1.35, 3.6)


func _sync_shadow_aura_vfx(is_shadow_active: bool) -> void:
	## Nearest-neighbor dark-violet (#4A0E4E) & crimson (#E63946) pixel flame aura around Shadow Anomalies on the 3D HD-2D stage!
	if not is_shadow_active:
		if is_instance_valid(_shadow_aura_gpu):
			_shadow_aura_gpu.emitting = false
			_shadow_aura_gpu.visible = false
		if is_instance_valid(_shadow_aura_light):
			_shadow_aura_light.visible = false
		return
	if not is_instance_valid(_shadow_aura_gpu):
		var gp := GPUParticles3D.new()
		gp.name = "ShadowAuraFlame3D"
		gp.amount = 24
		gp.lifetime = 0.85
		gp.preprocess = 0.85
		gp.local_coords = true
		gp.position = Vector3(0.0, 0.22, -0.06)
		var pmat := ParticleProcessMaterial.new()
		pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pmat.emission_ring_radius = 0.86
		pmat.emission_ring_inner_radius = 0.50
		pmat.emission_ring_height = 0.36
		pmat.emission_ring_axis = Vector3.UP
		pmat.direction = Vector3(0.0, 1.0, 0.0)
		pmat.spread = 14.0
		pmat.gravity = Vector3(0.0, 0.55, 0.0)
		pmat.initial_velocity_min = 0.44
		pmat.initial_velocity_max = 1.02
		pmat.scale_min = 0.72
		pmat.scale_max = 1.22
		var grad := Gradient.new()
		grad.colors = PackedColorArray([
			Color(1.0, 1.0, 1.0, 0.0),
			Color(1.0, 1.0, 1.0, 0.96),
			Color(0.92, 0.74, 1.0, 0.86),
			Color(0.62, 0.28, 0.76, 0.0),
		])
		grad.offsets = PackedFloat32Array([0.0, 0.14, 0.72, 1.0])
		var gtex := GradientTexture1D.new()
		gtex.gradient = grad
		pmat.color_ramp = gtex
		gp.process_material = pmat

		# Crisp 8x10 nearest-neighbor tapered dark-violet (#4A0E4E / #9C27B0) & crimson (#E63946) pixel flame
		var f_img := Image.create(8, 10, false, Image.FORMAT_RGBA8)
		f_img.fill(Color(0, 0, 0, 0))
		var dv_col := Color("#4A0E4E")
		var mv_col := Color("#9C27B0")
		var cr_col := Color("#E63946")
		var hi_col := Color("#FFC4D0")
		var rows := [
			"...1....",
			"..121...",
			"..1221..",
			".12321..",
			".123321.",
			"1234321.",
			"12344321",
			".123321.",
			"..1221..",
			"...11...",
		]
		for y in range(10):
			var row_s: String = rows[y]
			for x in range(8):
				var ch := row_s[x]
				match ch:
					"1": f_img.set_pixel(x, y, dv_col)
					"2": f_img.set_pixel(x, y, mv_col)
					"3": f_img.set_pixel(x, y, cr_col)
					"4": f_img.set_pixel(x, y, hi_col)
		var f_tex := ImageTexture.create_from_image(f_img)
		var qm := QuadMesh.new()
		qm.size = Vector2(0.24, 0.30)
		var sm := StandardMaterial3D.new()
		sm.albedo_texture = f_tex
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sm.vertex_color_use_as_albedo = true
		sm.render_priority = 4
		qm.material = sm
		gp.draw_pass_1 = qm
		add_child(gp)
		_shadow_aura_gpu = gp
	_shadow_aura_gpu.visible = true
	_shadow_aura_gpu.emitting = true
	if not is_instance_valid(_shadow_aura_light):
		_shadow_aura_light = HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 0.90, 0.0), Color("#A82266"), 1.65, 4.2)
	_shadow_aura_light.visible = true


func set_shadow_aura_visual(active: bool) -> void:
	_sync_shadow_aura_vfx(active)


func set_protosynthesis_aura_visual(active: bool) -> void:
	_sync_protosynthesis_aura_vfx(active)


func _sync_protosynthesis_aura_vfx(is_proto_active: bool) -> void:
	## Nearest-neighbor golden-amber solar-mote aura around Ancient Paradox Pokémon during Protosynthesis on the 3D HD-2D stage!
	if not is_proto_active:
		if is_instance_valid(_proto_aura_gpu):
			_proto_aura_gpu.emitting = false
			_proto_aura_gpu.visible = false
		if is_instance_valid(_proto_aura_light):
			_proto_aura_light.visible = false
		return
	if not is_instance_valid(_proto_aura_gpu):
		var gp := GPUParticles3D.new()
		gp.name = "ProtosynthesisAura3D"
		gp.amount = 22
		gp.lifetime = 0.95
		gp.preprocess = 0.95
		gp.local_coords = true
		gp.position = Vector3(0.0, 0.28, 0.0)
		var pmat := ParticleProcessMaterial.new()
		pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pmat.emission_ring_radius = 0.88
		pmat.emission_ring_inner_radius = 0.44
		pmat.emission_ring_height = 0.40
		pmat.emission_ring_axis = Vector3.UP
		pmat.direction = Vector3(0.0, 1.0, 0.0)
		pmat.spread = 16.0
		pmat.gravity = Vector3(0.0, 0.48, 0.0)
		pmat.initial_velocity_min = 0.42
		pmat.initial_velocity_max = 0.96
		pmat.scale_min = 0.70
		pmat.scale_max = 1.18
		var grad := Gradient.new()
		grad.colors = PackedColorArray([
			Color(1.0, 0.96, 0.72, 0.0),
			Color(1.0, 0.90, 0.42, 0.98),
			Color(0.96, 0.62, 0.18, 0.88),
			Color(1.0, 0.36, 0.12, 0.0),
		])
		grad.offsets = PackedFloat32Array([0.0, 0.16, 0.70, 1.0])
		var gtex := GradientTexture1D.new()
		gtex.gradient = grad
		pmat.color_ramp = gtex
		gp.process_material = pmat

		# Crisp 7x7 nearest-neighbor solar star/diamond mote (#FFF9CC core, #FFD046 mid, #F48C26 rim)
		var s_img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
		s_img.fill(Color(0, 0, 0, 0))
		var rim_c := Color("#F48C26")
		var mid_c := Color("#FFD046")
		var core_c := Color("#FFF9CC")
		var s_rows := [
			"...1...",
			"..121..",
			".12321.",
			"1233321",
			".12321.",
			"..121..",
			"...1...",
		]
		for y in range(7):
			var rs: String = s_rows[y]
			for x in range(7):
				match rs[x]:
					"1": s_img.set_pixel(x, y, rim_c)
					"2": s_img.set_pixel(x, y, mid_c)
					"3": s_img.set_pixel(x, y, core_c)
		var s_tex := ImageTexture.create_from_image(s_img)
		var qm := QuadMesh.new()
		qm.size = Vector2(0.22, 0.22)
		var sm := StandardMaterial3D.new()
		sm.albedo_texture = s_tex
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sm.vertex_color_use_as_albedo = true
		sm.render_priority = 4
		qm.material = sm
		gp.draw_pass_1 = qm
		add_child(gp)
		_proto_aura_gpu = gp
	_proto_aura_gpu.visible = true
	_proto_aura_gpu.emitting = true
	if not is_instance_valid(_proto_aura_light):
		_proto_aura_light = HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 0.95, 0.0), Color("#FFB43B"), 1.75, 4.4)
	_proto_aura_light.visible = true


func has_active_anomaly_aura() -> bool:
	return not _active_anomaly_variant.is_empty() and is_instance_valid(_anomaly_aura_gpu) and _anomaly_aura_gpu.emitting


func set_boss_rage_intensity(intensity: float) -> void:
	CombatJuice.set_rage_intensity(self, intensity)


func set_mirror_match_enemy(active: bool) -> void:
	var next_v := active and (not is_player())
	if is_mirror_match_enemy == next_v and (not next_v or (is_instance_valid(mirror_rim_sprite) and mirror_rim_sprite.texture != null)):
		return
	is_mirror_match_enemy = next_v
	_refresh_mirror_rim_sprite()


func get_team_ring_color() -> Color:
	return PLAYER_TEAM_RING_COLOR if side == 0 else ENEMY_TEAM_RING_COLOR


func get_overhead_team_accent_color() -> Color:
	return Color(0.22, 0.86, 1.0, 1.0) if side == 0 else Color(1.0, 0.34, 0.22, 1.0)


func _refresh_mirror_rim_sprite() -> void:
	if not is_instance_valid(mirror_rim_sprite):
		return
	if not is_mirror_match_enemy or is_player() or _raw_creature_tex == null:
		mirror_rim_sprite.visible = false
		return
	var rim_tex := _get_or_build_crimson_rim_texture(_raw_creature_tex)
	if rim_tex == null:
		mirror_rim_sprite.visible = false
		return
	mirror_rim_sprite.texture = rim_tex
	var th := maxf(1.0, float(_raw_creature_tex.get_height()))
	mirror_rim_sprite.pixel_size = _sprite_height_m / th
	mirror_rim_sprite.offset = Vector2(0.0, th * 0.48)
	if is_instance_valid(billboard) and billboard.sprite != null:
		mirror_rim_sprite.flip_h = billboard.sprite.flip_h
	mirror_rim_sprite.visible = is_alive()


static func _get_or_build_crimson_rim_texture(src_tex: Texture2D) -> Texture2D:
	if src_tex == null:
		return null
	var rid_key: int = src_tex.get_rid().get_id()
	if _mirror_rim_tex_cache.has(rid_key):
		return _mirror_rim_tex_cache[rid_key] as Texture2D
	var src_img: Image = src_tex.get_image()
	if src_img == null or src_img.is_empty():
		return null
	var img: Image = src_img.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w: int = img.get_width()
	var h: int = img.get_height()
	if w < 4 or h < 4 or w > 512 or h > 512:
		return null
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	var inner_rim := Color(1.0, 0.24, 0.20, 0.95)
	var outer_rim := Color(0.95, 0.14, 0.18, 0.54)
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a >= 0.45:
				continue
			var adj1 := false
			for off1 in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
				var nx: int = x + off1.x
				var ny: int = y + off1.y
				if nx >= 0 and nx < w and ny >= 0 and ny < h and img.get_pixel(nx, ny).a >= 0.50:
					adj1 = true
					break
			if adj1:
				out.set_pixel(x, y, inner_rim)
				continue
			var adj2 := false
			for off2 in [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2)]:
				var nx2: int = x + off2.x
				var ny2: int = y + off2.y
				if nx2 >= 0 and nx2 < w and ny2 >= 0 and ny2 < h and img.get_pixel(nx2, ny2).a >= 0.50:
					adj2 = true
					break
			if adj2:
				out.set_pixel(x, y, outer_rim)
	var rim_tex := ImageTexture.create_from_image(out)
	if _mirror_rim_tex_cache.size() >= 48:
		_mirror_rim_tex_cache.clear()
	_mirror_rim_tex_cache[rid_key] = rim_tex
	return rim_tex


func _make_overhead_hp_bar() -> Sprite3D:
	_oh_hp_img = Image.create(38, 6, false, Image.FORMAT_RGBA8)
	_oh_hp_img.fill(Color(0, 0, 0, 0))
	_oh_hp_tex = ImageTexture.create_from_image(_oh_hp_img)
	var sp := Sprite3D.new()
	sp.name = "OverheadHPBar"
	sp.texture = _oh_hp_tex
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.shaded = false
	sp.double_sided = true
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.no_depth_test = true
	sp.pixel_size = 0.036
	sp.render_priority = 20
	sp.position = Vector3(0.0, _visual_top_m + 0.24, 0.0)
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_redraw_overhead_hp_texture(1.0, 1.0)
	return sp


func _update_overhead_hp_bar(delta: float) -> void:
	if not is_instance_valid(overhead_hp_bar):
		return
	# Hide floating 3D mini HP bar in Classic Turn-Based Mode (top bronze HUD plates display full HP cleanly!)
	# and on 1v3 Story Trio Boss parts (tracked in the top-right Triad Boss HUD).
	if classic_turn_mode or is_unified_trio_part or not is_instance_valid(battler) or not is_alive():
		overhead_hp_bar.visible = false
		if is_instance_valid(overhead_stat_bar):
			overhead_stat_bar.visible = false
		return
	overhead_hp_bar.visible = true
	var max_v := maxf(1.0, float(battler.max_hp))
	var cur_hp := float(battler.hp)
	if cur_hp < _oh_hp_trail:
		var gap := _oh_hp_trail - cur_hp
		var eased_step := maxf(max_v * 0.45, gap * 5.8) * delta
		_oh_hp_trail = maxf(cur_hp, _oh_hp_trail - eased_step)
	else:
		_oh_hp_trail = cur_hp
	var ratio := clampf(cur_hp / max_v, 0.0, 1.0)
	var trail_r := clampf(_oh_hp_trail / max_v, ratio, 1.0)
	var hp_q := int(round(ratio * 32.0))
	var tr_q := int(round(trail_r * 32.0))
	if hp_q != _oh_last_hp_q or tr_q != _oh_last_trail_q:
		_oh_last_hp_q = hp_q
		_oh_last_trail_q = tr_q
		_redraw_overhead_hp_texture(ratio, trail_r)
	var total_off := _knockback_offset_xz + _lunge_offset_xz
	var flip_sign := -1.0 if (is_instance_valid(billboard) and billboard.sprite != null and billboard.sprite.flip_h) else 1.0
	var cx_off := _visual_cx_off_m * flip_sign
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null and is_inside_tree():
		var body_w := global_position + Vector3(total_off.x + cx_off, _visual_mid_y_m, total_off.y)
		var cam_local := cam.global_transform.affine_inverse() * body_w
		var z_depth := maxf(1.5, -cam_local.z)
		var sp_center := cam.unproject_position(body_w)
		var target_sp := sp_center
		if _anchor_hp_below_ring:
			# 2v2 Front-Lane: anchor sleek compact bar cleanly below the front edge of the selection ring
			# so front-lane HP bars NEVER overlap back-lane creatures!
			var ring_front_w := global_position + Vector3(total_off.x + cx_off, 0.055, total_off.y + 0.94)
			var sp_ring := cam.unproject_position(ring_front_w)
			target_sp = Vector2(sp_center.x, sp_ring.y + 2.8)
		else:
			# 1v1 & 2v2 Back-Lane: anchor snugly above the creature's actual opaque head, dead-centered horizontally!
			var top_w := global_position + Vector3(total_off.x + cx_off, _visual_top_m, total_off.y)
			var sp_top := cam.unproject_position(top_w)
			target_sp = Vector2(sp_center.x, sp_top.y - 6.5)
		overhead_hp_bar.global_position = cam.project_position(target_sp, z_depth)
		_update_overhead_stat_bar(cam, target_sp, z_depth, total_off, cx_off)
	else:
		var fallback_y := 0.14 if _anchor_hp_below_ring else (_visual_top_m + 0.24)
		var fallback_z := (total_off.y + 1.05) if _anchor_hp_below_ring else total_off.y
		overhead_hp_bar.position = Vector3(total_off.x + cx_off, fallback_y, fallback_z)
		_update_overhead_stat_bar(null, Vector2.ZERO, 0.0, total_off, cx_off)


const _OH_GLYPHS_3X5: Dictionary = {
	"A": [0b010, 0b101, 0b111, 0b101, 0b101],
	"B": [0b110, 0b101, 0b110, 0b101, 0b110],
	"C": [0b011, 0b100, 0b100, 0b100, 0b011],
	"D": [0b110, 0b101, 0b101, 0b101, 0b110],
	"E": [0b111, 0b100, 0b110, 0b100, 0b111],
	"F": [0b111, 0b100, 0b110, 0b100, 0b100],
	"G": [0b011, 0b100, 0b101, 0b101, 0b011],
	"H": [0b101, 0b101, 0b111, 0b101, 0b101],
	"I": [0b111, 0b010, 0b010, 0b010, 0b111],
	"K": [0b101, 0b101, 0b110, 0b101, 0b101],
	"L": [0b100, 0b100, 0b100, 0b100, 0b111],
	"M": [0b101, 0b111, 0b111, 0b101, 0b101],
	"N": [0b110, 0b101, 0b101, 0b101, 0b101],
	"O": [0b010, 0b101, 0b101, 0b101, 0b010],
	"P": [0b110, 0b101, 0b110, 0b100, 0b100],
	"Q": [0b010, 0b101, 0b101, 0b111, 0b011],
	"R": [0b110, 0b101, 0b110, 0b101, 0b101],
	"S": [0b011, 0b100, 0b010, 0b001, 0b110],
	"T": [0b111, 0b010, 0b010, 0b010, 0b010],
	"U": [0b101, 0b101, 0b101, 0b101, 0b111],
	"V": [0b101, 0b101, 0b101, 0b101, 0b010],
	"W": [0b101, 0b101, 0b111, 0b111, 0b101],
	"X": [0b101, 0b101, 0b010, 0b101, 0b101],
	"Y": [0b101, 0b101, 0b010, 0b010, 0b010],
	"Z": [0b111, 0b001, 0b010, 0b100, 0b111],
	"0": [0b111, 0b101, 0b101, 0b101, 0b111],
	"1": [0b010, 0b110, 0b010, 0b010, 0b111],
	"2": [0b110, 0b001, 0b010, 0b100, 0b111],
	"3": [0b110, 0b001, 0b010, 0b001, 0b110],
	"4": [0b101, 0b101, 0b111, 0b001, 0b001],
	"5": [0b111, 0b100, 0b110, 0b001, 0b110],
	"6": [0b011, 0b100, 0b111, 0b101, 0b111],
	"7": [0b111, 0b001, 0b010, 0b010, 0b010],
	"8": [0b111, 0b101, 0b111, 0b101, 0b111],
	"9": [0b111, 0b101, 0b111, 0b001, 0b110],
	"+": [0b000, 0b010, 0b111, 0b010, 0b000],
	"-": [0b000, 0b000, 0b111, 0b000, 0b000],
	"%": [0b101, 0b001, 0b010, 0b100, 0b101],
	"·": [0b000, 0b000, 0b010, 0b000, 0b000],
	" ": [0b000, 0b000, 0b000, 0b000, 0b000],
}


func _make_overhead_stat_bar() -> Sprite3D:
	var sp := Sprite3D.new()
	sp.name = "OverheadStatBar"
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.shaded = false
	sp.double_sided = true
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.no_depth_test = true
	sp.pixel_size = 0.025
	sp.render_priority = 21
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.visible = false
	return sp


func _draw_oh_pixel_glyph(img: Image, ch: String, ox: int, oy: int, col: Color) -> int:
	var rows: Array = _OH_GLYPHS_3X5.get(ch, _OH_GLYPHS_3X5[" "]) as Array
	var iw := img.get_width()
	var ih := img.get_height()
	for r in range(5):
		var bits: int = int(rows[r])
		for c in range(3):
			if (bits & (1 << (2 - c))) != 0:
				var px := ox + c
				var py := oy + r
				if px >= 0 and px < iw and py >= 0 and py < ih:
					img.set_pixel(px, py, col)
	return 4


func _draw_oh_arrow(img: Image, ox: int, oy: int, kind: String, is_up: bool, col: Color) -> void:
	var iw := img.get_width()
	var ih := img.get_height()
	var pts: Array[Vector2i] = []
	if kind == "paradox" or kind == "beast" or kind == "crit":
		pts = [Vector2i(1, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(1, 3)]
	elif is_up:
		pts = [Vector2i(1, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(1, 3)]
	else:
		pts = [Vector2i(1, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(1, 3)]
	if kind == "stage" or kind == "timed_debuff":
		if is_up:
			pts = [Vector2i(1, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(0, 3), Vector2i(2, 3)]
		else:
			pts = [Vector2i(0, 1), Vector2i(2, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(1, 3)]
	for pt in pts:
		var px := ox + pt.x
		var py := oy + pt.y
		if px >= 0 and px < iw and py >= 0 and py < ih:
			img.set_pixel(px, py, col)


func _rebuild_overhead_stat_texture(mods: Array[Dictionary]) -> void:
	if not is_instance_valid(overhead_stat_bar):
		return
	var shown: Array[Dictionary] = []
	for m in mods:
		if shown.size() >= 6:
			break
		shown.append(m)
	if shown.is_empty():
		overhead_stat_bar.visible = false
		_oh_stat_rows = 0
		return

	# Pack up to 3 crisp micro-chips per row so overhead width stays compact above the HP bar
	var per_row := 2 if shown.size() <= 4 else 3
	var rows: Array[Array] = []
	var row_widths: Array[int] = []
	var cur_row: Array = []
	var cur_w := 0
	for m in shown:
		var txt := str(m.get("compact", "")).to_upper()
		var chip_w := 2 + 3 + 1 + txt.length() * 4 + 1 # border+pad + 3px arrow + gap + chars + pad+border
		if cur_row.size() >= per_row:
			rows.append(cur_row)
			row_widths.append(cur_w)
			cur_row = []
			cur_w = 0
		cur_row.append({ "mod": m, "txt": txt, "w": chip_w })
		cur_w += chip_w + (2 if cur_row.size() > 1 else 0)
	if not cur_row.is_empty():
		rows.append(cur_row)
		row_widths.append(cur_w)

	var chip_h := 9
	var row_gap := 1
	var max_w := 1
	for rw in row_widths:
		max_w = maxi(max_w, rw)
	var total_h := rows.size() * chip_h + maxi(0, rows.size() - 1) * row_gap
	_oh_stat_rows = rows.size()

	var img := Image.create(max_w, total_h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	for ri in range(rows.size()):
		var r_items: Array = rows[ri]
		var ox := (max_w - row_widths[ri]) / 2
		var oy := ri * (chip_h + row_gap)
		for it_v in r_items:
			var it: Dictionary = it_v as Dictionary
			var m: Dictionary = it["mod"] as Dictionary
			var txt: String = str(it["txt"])
			var cw: int = int(it["w"])
			var kind := str(m.get("kind", "stage"))
			var is_up := bool(m.get("is_positive", true))
			var stg := int(m.get("stage", 0))
			var bg := Color(0.05, 0.18, 0.13, 0.94)
			var bd := Color(0.28, 0.95, 0.62, 0.98)
			var fg := Color(0.94, 1.0, 0.96, 1.0)
			if kind == "paradox" or kind == "crit":
				bg = Color(0.20, 0.14, 0.04, 0.94)
				bd = Color(1.0, 0.80, 0.28, 0.98)
				fg = Color(1.0, 0.97, 0.82, 1.0)
			elif kind == "beast":
				bg = Color(0.18, 0.06, 0.24, 0.94)
				bd = Color(0.90, 0.44, 1.0, 0.98)
				fg = Color(0.98, 0.92, 1.0, 1.0)
			elif kind == "timed_debuff":
				bg = Color(0.24, 0.10, 0.04, 0.94)
				bd = Color(1.0, 0.56, 0.26, 0.98)
				fg = Color(1.0, 0.94, 0.86, 1.0)
			elif is_up and stg >= 4:
				bg = Color(0.15, 0.22, 0.05, 0.94)
				bd = Color(1.0, 0.88, 0.30, 0.98)
				fg = Color(1.0, 0.98, 0.84, 1.0)
			elif not is_up:
				bg = Color(0.26, 0.07, 0.09, 0.94)
				bd = Color(1.0, 0.38, 0.34, 0.98)
				fg = Color(1.0, 0.92, 0.92, 1.0)

			for yy in range(chip_h):
				for xx in range(cw):
					if (xx == 0 or xx == cw - 1) and (yy == 0 or yy == chip_h - 1):
						continue
					var px := ox + xx
					var py := oy + yy
					if px < 0 or px >= max_w or py < 0 or py >= total_h:
						continue
					if xx == 0 or xx == cw - 1 or yy == 0 or yy == chip_h - 1:
						img.set_pixel(px, py, bd)
					else:
						img.set_pixel(px, py, bg)

			_draw_oh_arrow(img, ox + 2, oy + 2, kind, is_up, bd)
			var gx := ox + 6
			for ci in range(txt.length()):
				gx += _draw_oh_pixel_glyph(img, txt.substr(ci, 1), gx, oy + 2, fg)
			ox += cw + 2

	_oh_stat_tex = ImageTexture.create_from_image(img)
	overhead_stat_bar.texture = _oh_stat_tex
	overhead_stat_bar.visible = true


func _update_overhead_stat_bar(cam: Camera3D, hp_sp: Vector2, z_depth: float, total_off: Vector2, cx_off: float) -> void:
	if not is_instance_valid(overhead_stat_bar) or not is_instance_valid(battler):
		return
	var mods := battler.get_active_hud_stat_modifiers()
	var sig_parts: PackedStringArray = []
	for m in mods:
		sig_parts.append(str(m.get("compact", "")))
	var sig := "|".join(sig_parts)
	if sig != _oh_last_stat_sig:
		_oh_last_stat_sig = sig
		_rebuild_overhead_stat_texture(mods)
	if not overhead_stat_bar.visible:
		return
	var row_px := 5.5 + float(maxi(0, _oh_stat_rows - 1)) * 4.5
	if cam != null and is_inside_tree():
		var stat_sp := Vector2(hp_sp.x, hp_sp.y + (row_px + 2.5)) if _anchor_hp_below_ring else Vector2(hp_sp.x, hp_sp.y - (row_px + 2.5))
		overhead_stat_bar.global_position = cam.project_position(stat_sp, z_depth)
	else:
		var dy := -0.22 if _anchor_hp_below_ring else 0.24
		overhead_stat_bar.position = overhead_hp_bar.position + Vector3(0.0, dy, 0.0)


func _redraw_overhead_hp_texture(ratio: float, trail_r: float) -> void:
	if _oh_hp_img == null or _oh_hp_tex == null:
		return
	var w := 38
	var h := 6
	var border_col := Color(0.05, 0.06, 0.10, 0.96)
	var team_col := Color(0.22, 0.86, 1.0, 1.0) if side == 0 else Color(1.0, 0.34, 0.22, 1.0)
	var team_hi := Color(0.62, 0.96, 1.0, 1.0) if side == 0 else Color(1.0, 0.62, 0.36, 1.0)
	var team_rim := Color(0.20, 0.78, 0.98, 0.96) if side == 0 else Color(0.98, 0.34, 0.22, 0.96)
	var trough_col := Color(0.10, 0.12, 0.18, 0.94)
	var trail_col := Color(0.98, 0.82, 0.24, 0.96) if (trail_r - ratio) < 0.28 else Color(0.98, 0.38, 0.26, 0.96)
	var fill_col := Color(0.22, 0.88, 0.44, 1.0) if ratio > 0.50 else (Color(0.98, 0.76, 0.18, 1.0) if ratio > 0.22 else Color(0.95, 0.26, 0.24, 1.0))
	var fill_hi := fill_col.lightened(0.26)
	var fill_sh := fill_col.darkened(0.16)
	var bar_len := 32
	var fill_px := int(round(clampf(ratio, 0.0, 1.0) * float(bar_len)))
	var trail_px := int(round(clampf(trail_r, ratio, 1.0) * float(bar_len)))
	if ratio > 0.0 and fill_px < 1:
		fill_px = 1

	for y in range(h):
		for x in range(w):
			# Slim sleek 6px pixel-art frame with crisp team ownership rim & 3px team cap
			if (x == 0 or x == w - 1) and (y == 0 or y == h - 1):
				_oh_hp_img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif y == 0:
				_oh_hp_img.set_pixel(x, y, team_rim)
			elif x == 0 or x == w - 1 or y == h - 1:
				_oh_hp_img.set_pixel(x, y, border_col)
			elif x <= 4:
				if x == 4:
					_oh_hp_img.set_pixel(x, y, border_col)
				else:
					_oh_hp_img.set_pixel(x, y, team_hi if y == 1 or x == 1 else team_col)
			else:
				var bx := x - 5 # 0..31
				if bx < fill_px:
					_oh_hp_img.set_pixel(x, y, fill_hi if y == 1 else (fill_sh if y == h - 2 else fill_col))
				elif bx < trail_px:
					_oh_hp_img.set_pixel(x, y, trail_col)
				else:
					_oh_hp_img.set_pixel(x, y, trough_col)
	_oh_hp_tex.update(_oh_hp_img)


func _make_pixel_protect_barrier(is_p: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "PixelProtectBarrier"
	root.position = Vector3(0.0, 1.12, 0.0)
	var sp := Sprite3D.new()
	sp.name = "BarrierSprite"
	var hd_shield := PixelBattleVFX.get_hd2d_status_sheet("barrier_hex")
	if hd_shield != null:
		sp.texture = hd_shield
		sp.hframes = 4
		sp.vframes = 1
		sp.frame = 2
		sp.pixel_size = 0.050
		sp.modulate = Color(0.92, 0.99, 1.0, 0.56) if is_p else Color(1.0, 0.92, 0.80, 0.56)
	else:
		sp.texture = PixelBattleVFX.get_guard_hex_texture(is_p)
		sp.pixel_size = 0.044
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sp.shaded = false
	sp.double_sided = true
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.no_depth_test = true
	sp.render_priority = 11
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sp)
	root.visible = false
	return root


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
	mat.emission_energy_multiplier = 1.15
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.render_priority = 2
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_target_reticle(radius_m: float, col: Color) -> MeshInstance3D:
	var root_ring := _make_ground_ring(radius_m, col, 0.056)
	var tick_mat := StandardMaterial3D.new()
	tick_mat.albedo_color = col
	tick_mat.emission_enabled = true
	tick_mat.emission = Color(col.r, col.g, col.b)
	tick_mat.emission_energy_multiplier = 1.35
	tick_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for a_idx in range(4):
		var ang := float(a_idx) * (PI * 0.5)
		var tick := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.24, 0.025, 0.065)
		tick.mesh = box
		tick.position = Vector3(cos(ang) * radius_m, 0.0, sin(ang) * radius_m)
		tick.rotation.y = -ang
		tick.material_override = tick_mat
		tick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root_ring.add_child(tick)
	return root_ring
