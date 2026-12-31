class_name CombatJuice
extends Node

## Unified Battle Combat Juice Controller (Hit-Flash, Hitstop ignoring Engine.time_scale,
## Trauma-Squared Camera Shake for 2D/3D cameras, and Apex Boss Rage Rim-Glow helpers).

const SHADER_2D_PATH := "res://shaders/combat_juice.gdshader"
const SHADER_3D_PATH := "res://shaders/combat_juice_3d.gdshader"

const HITSTOP_STANDARD: float = 0.0
const TRAUMA_STANDARD: float = 0.16
const HITSTOP_SIGNATURE: float = 0.035 # 35ms snappy signature freeze
const TRAUMA_SIGNATURE: float = 0.36
const HITSTOP_HEAVY: float = 0.048     # 48ms crit / super-effective freeze
const TRAUMA_HEAVY: float = 0.48
const HITSTOP_EPIC: float = 0.060      # 60ms Perfect Parry / Guard-Break / KO freeze
const TRAUMA_EPIC: float = 0.66

@export var battle_camera: Camera2D
@export var battle_camera_3d: BattleCamera
@export var max_shake_offset := Vector2(10.0, 8.0)
@export var shake_decay := 3.4
var camera_feedback: BattleCameraJuice = null
var _base_camera_offset: Vector2 = Vector2.ZERO
var _owns_camera_offset: bool = false

var _trauma: float = 0.0
var _impulse_dir: Vector2 = Vector2.ZERO
var _impulse_phase: float = 0.0
var _hitstop_active: bool = false
var _hitstop_remaining: float = 0.0
var _rng := RandomNumberGenerator.new()

static var _cached_shader_2d: Shader = null
static var _cached_shader_3d: Shader = null


func _ready() -> void:
	_rng.randomize()
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	clear_feedback()


func clear_feedback() -> void:
	_hitstop_active = false
	_hitstop_remaining = 0.0
	_trauma = 0.0
	_impulse_dir = Vector2.ZERO
	_restore_camera_offset()


func _restore_camera_offset() -> void:
	if _owns_camera_offset and is_instance_valid(battle_camera):
		battle_camera.offset = _base_camera_offset
	_owns_camera_offset = false


func _process(delta: float) -> void:
	if _hitstop_remaining > 0.0:
		_hitstop_remaining = maxf(0.0, _hitstop_remaining - delta)
		if _hitstop_remaining <= 0.0:
			_hitstop_active = false
	if _trauma <= 0.0:
		return
	if TrainerSettings != null and (not TrainerSettings.screen_shake_enabled or TrainerSettings.calm_camera):
		_trauma = 0.0
		_restore_camera_offset()
		return
	var unscaled_dt := delta / maxf(0.05, Engine.time_scale)
	_trauma = maxf(_trauma - shake_decay * unscaled_dt, 0.0)
	_impulse_phase += unscaled_dt * 42.0
	if _owns_camera_offset and is_instance_valid(battle_camera):
		var shake := _trauma * _trauma
		if _impulse_dir.length_squared() > 0.01:
			var kick := sin(_impulse_phase) * shake
			var directional := Vector2(
				_impulse_dir.x * max_shake_offset.x * 1.12 * kick,
				_impulse_dir.y * max_shake_offset.y * 0.85 * kick
			)
			var jitter := Vector2(
				_rng.randf_range(-0.45, 0.45) * max_shake_offset.x * shake,
				_rng.randf_range(-0.45, 0.45) * max_shake_offset.y * shake
			)
			battle_camera.offset = _base_camera_offset + (directional + jitter).round()
		else:
			battle_camera.offset = _base_camera_offset + Vector2(
				_rng.randf_range(-1.0, 1.0) * max_shake_offset.x * shake,
				_rng.randf_range(-1.0, 1.0) * max_shake_offset.y * shake
			).round()
	if _trauma == 0.0:
		_restore_camera_offset()
		_impulse_dir = Vector2.ZERO


func get_trauma() -> float:
	return _trauma


func get_impulse_dir() -> Vector2:
	return _impulse_dir


func is_hitstop_active() -> bool:
	return _hitstop_active


func impact(sprite: Object = null, hitstop_sec: float = 0.045, trauma_add: float = 0.35, impulse_dir: Vector2 = Vector2.ZERO) -> void:
	var calm := (TrainerSettings != null and TrainerSettings.calm_camera)
	var shake_allowed := (TrainerSettings == null or TrainerSettings.screen_shake_enabled) and (not calm)
	if shake_allowed:
		_trauma = minf(_trauma + maxf(0.0, trauma_add), 1.0)
		if is_instance_valid(camera_feedback):
			camera_feedback.add_shake(max_shake_offset.x * _trauma * _trauma, 0.12 + 0.14 * _trauma)
		elif is_instance_valid(battle_camera) and not _owns_camera_offset and _trauma > 0.0:
			_base_camera_offset = battle_camera.offset
			_owns_camera_offset = true
		if impulse_dir.length_squared() > 0.0001:
			_impulse_dir = impulse_dir.normalized()
			_impulse_phase = 0.0
		if is_instance_valid(battle_camera_3d):
			var intensity := clampf(trauma_add * 0.56, 0.06, 0.58)
			var dur := clampf(0.09 + trauma_add * 0.16, 0.09, 0.24)
			battle_camera_3d.trigger_micro_shake(intensity, dur, _impulse_dir)
	if sprite != null:
		_flash_sprite(sprite, 0.10)
	if hitstop_sec > 0.0 and not _hitstop_active and not calm and is_inside_tree():
		_trigger_hitstop(hitstop_sec)


func impact_standard(sprite: Object = null, impulse_dir: Vector2 = Vector2.ZERO) -> void:
	impact(sprite, HITSTOP_STANDARD, TRAUMA_STANDARD, impulse_dir)


func impact_signature(sprite: Object = null, impulse_dir: Vector2 = Vector2.ZERO) -> void:
	impact(sprite, HITSTOP_SIGNATURE, TRAUMA_SIGNATURE, impulse_dir)


func impact_super_or_crit(sprite: Object = null, impulse_dir: Vector2 = Vector2.ZERO) -> void:
	impact(sprite, HITSTOP_HEAVY, TRAUMA_HEAVY, impulse_dir)


func impact_parry_or_break(sprite: Object = null, impulse_dir: Vector2 = Vector2.ZERO) -> void:
	impact(sprite, HITSTOP_EPIC, TRAUMA_EPIC, impulse_dir)


func _flash_sprite(target: Object, duration: float) -> void:
	if not is_instance_valid(target):
		return
	var mat: ShaderMaterial = null
	if target is CanvasItem:
		var ci := target as CanvasItem
		if ci.material is ShaderMaterial:
			mat = ci.material as ShaderMaterial
	elif target is Sprite3D:
		var s3 := target as Sprite3D
		if s3.material_override is ShaderMaterial:
			mat = s3.material_override as ShaderMaterial
	elif target is BattleFighterNode:
		var fn := target as BattleFighterNode
		if is_instance_valid(fn.billboard) and is_instance_valid(fn.billboard.sprite):
			fn.billboard.trigger_flash(Color(1.0, 0.98, 0.92), duration)
		return

	if mat == null:
		return
	mat.set_shader_parameter("flash_amount", 1.0)
	if is_inside_tree():
		var tw := create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_property(mat, "shader_parameter/flash_amount", 0.0, duration).set_ease(Tween.EASE_OUT)


func _trigger_hitstop(duration: float) -> void:
	if TrainerSettings != null and not TrainerSettings.battle_animations_enabled:
		return
	## Localized combat hit-stop: pauses ONLY combat simulation/tweens in ArenaBattleScene
	## without altering Engine.time_scale so HUD inputs, buttons, and menus stay 100% responsive.
	_hitstop_active = true
	_hitstop_remaining = maxf(_hitstop_remaining, duration)


static func get_combat_juice_shader_2d() -> Shader:
	if _cached_shader_2d == null and ResourceLoader.exists(SHADER_2D_PATH):
		_cached_shader_2d = ResourceLoader.load(SHADER_2D_PATH) as Shader
	return _cached_shader_2d


static func get_combat_juice_shader_3d() -> Shader:
	if _cached_shader_3d == null and ResourceLoader.exists(SHADER_3D_PATH):
		_cached_shader_3d = ResourceLoader.load(SHADER_3D_PATH) as Shader
	return _cached_shader_3d


static func apply_2d_combat_shader(sprite: CanvasItem, rage_intensity: float = 0.0, enable_outline: bool = true) -> ShaderMaterial:
	if not is_instance_valid(sprite):
		return null
	var sh := get_combat_juice_shader_2d()
	if sh == null:
		return null
	var mat: ShaderMaterial = null
	if sprite.material is ShaderMaterial and (sprite.material as ShaderMaterial).shader == sh:
		mat = sprite.material as ShaderMaterial
	else:
		mat = ShaderMaterial.new()
		mat.shader = sh
		sprite.material = mat
	mat.set_shader_parameter("enable_outline", enable_outline)
	mat.set_shader_parameter("flash_amount", 0.0)
	mat.set_shader_parameter("rage_intensity", clampf(rage_intensity, 0.0, 1.0))
	return mat


static func apply_3d_combat_shader(sprite: Sprite3D, tex: Texture2D, flip_h: bool = false, rage_intensity: float = 0.0, enable_outline: bool = true) -> ShaderMaterial:
	if not is_instance_valid(sprite) or tex == null:
		return null
	var sh := get_combat_juice_shader_3d()
	if sh == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("sprite_tex", tex)
	mat.set_shader_parameter("flip_x", 1.0 if flip_h else 0.0)
	mat.set_shader_parameter("enable_outline", enable_outline)
	mat.set_shader_parameter("flash_amount", 0.0)
	mat.set_shader_parameter("rage_intensity", clampf(rage_intensity, 0.0, 1.0))
	sprite.material_override = mat
	return mat


static func set_rage_intensity(target: Object, intensity: float) -> void:
	if not is_instance_valid(target):
		return
	var clamped := clampf(intensity, 0.0, 1.0)
	if target is CanvasItem and (target as CanvasItem).material is ShaderMaterial:
		((target as CanvasItem).material as ShaderMaterial).set_shader_parameter("rage_intensity", clamped)
	elif target is Sprite3D and (target as Sprite3D).material_override is ShaderMaterial:
		var sm := (target as Sprite3D).material_override as ShaderMaterial
		if sm.shader != null and sm.shader.resource_path == SHADER_3D_PATH:
			sm.set_shader_parameter("rage_intensity", clamped)
	elif target is BattleFighterNode:
		var fn := target as BattleFighterNode
		if is_instance_valid(fn.billboard) and is_instance_valid(fn.billboard.sprite):
			set_rage_intensity(fn.billboard.sprite, clamped)
