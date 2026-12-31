class_name BattleCameraJuice
extends Node

## Paleo-Tech Battle Camera Juice & Hit-Stop controller (res://battle/battle_camera_juice.gd).
## Centralizes damped camera trauma/screen-shake (respecting TrainerSettings.screen_shake_enabled)
## and crisp impact hit-stop freeze frames (always restoring Engine.time_scale to
## TrainerSettings.get_base_time_scale() so 2.0x speed-up is never clobbered).

signal shake_started(intensity: float, duration: float)
signal hit_stop_started(duration: float)
signal hit_stop_ended

const HIT_STOP_TIME_SCALE: float = 0.08

@export var target_camera_path: NodePath

var target_camera: Camera2D = null
var _base_offset: Vector2 = Vector2.ZERO
var _shake_intensity: float = 0.0
var _shake_duration: float = 0.0
var _shake_timer: float = 0.0
var _is_shaking: bool = false

var _hit_stop_active: bool = false
var _hit_stop_timer: float = 0.0
var _owns_hit_stop_scale: bool = false
var _suppress_time_restore_cb: Callable = Callable()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not target_camera_path.is_empty():
		var cam := get_node_or_null(target_camera_path) as Camera2D
		if cam != null:
			bind_camera(cam)


func _exit_tree() -> void:
	clear_shake()
	clear_hit_stop()


func bind_camera(cam: Camera2D) -> void:
	if is_instance_valid(target_camera) and _is_shaking:
		target_camera.offset = _base_offset
	target_camera = cam
	if is_instance_valid(target_camera):
		_base_offset = target_camera.offset
	_is_shaking = false
	_shake_timer = 0.0
	_shake_duration = 0.0
	_shake_intensity = 0.0


func set_suppress_time_restore_callback(cb: Callable) -> void:
	_suppress_time_restore_cb = cb


func is_shaking() -> bool:
	return _is_shaking and _shake_timer > 0.0


func is_hit_stop_active() -> bool:
	return _hit_stop_active


func add_shake(intensity: float = 4.5, duration: float = 0.22) -> bool:
	if intensity <= 0.0 or duration <= 0.0:
		return false
	if TrainerSettings != null and not TrainerSettings.screen_shake_enabled:
		clear_shake()
		return false

	var cam := _resolve_camera()
	if not is_instance_valid(cam):
		return false

	if not _is_shaking:
		_base_offset = cam.offset
	_is_shaking = true
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_duration = maxf(_shake_duration, duration)
	_shake_timer = maxf(_shake_timer, duration)
	shake_started.emit(_shake_intensity, _shake_duration)
	return true


func clear_shake() -> void:
	_shake_timer = 0.0
	_shake_duration = 0.0
	_shake_intensity = 0.0
	if _is_shaking:
		_is_shaking = false
		if is_instance_valid(target_camera):
			target_camera.offset = _base_offset


func trigger_hit_stop(duration: float = 0.055) -> void:
	if duration <= 0.0 or _is_time_restore_suppressed() or (TrainerSettings != null and not TrainerSettings.battle_animations_enabled):
		return
	_hit_stop_timer = maxf(_hit_stop_timer, duration)
	if not _hit_stop_active:
		_hit_stop_active = true
		_owns_hit_stop_scale = true
		Engine.time_scale = HIT_STOP_TIME_SCALE
		hit_stop_started.emit(duration)


func clear_hit_stop() -> void:
	_hit_stop_timer = 0.0
	if _hit_stop_active:
		_hit_stop_active = false
		if _owns_hit_stop_scale and is_equal_approx(Engine.time_scale, HIT_STOP_TIME_SCALE):
			Engine.time_scale = _get_base_time_scale()
		_owns_hit_stop_scale = false
		hit_stop_ended.emit()


func _process(delta: float) -> void:
	# Unscaled real-time delta so hit-stop duration and shake decay feel identical at 1x and 2x
	var safe_scale: float = maxf(0.01, Engine.time_scale)
	var real_delta: float = delta / safe_scale

	if _hit_stop_active:
		_hit_stop_timer -= real_delta
		if _hit_stop_timer <= 0.0:
			clear_hit_stop()

	if _is_shaking:
		if TrainerSettings != null and not TrainerSettings.screen_shake_enabled:
			clear_shake()
			return
		var cam := _resolve_camera()
		if not is_instance_valid(cam):
			clear_shake()
			return
		_shake_timer -= real_delta
		if _shake_timer <= 0.0:
			clear_shake()
		else:
			var ratio: float = clampf(_shake_timer / maxf(0.01, _shake_duration), 0.0, 1.0)
			var mag: float = _shake_intensity * ratio
			cam.offset = _base_offset + Vector2(randf_range(-mag, mag), randf_range(-mag, mag)).round()


func _resolve_camera() -> Camera2D:
	if is_instance_valid(target_camera):
		return target_camera
	if is_inside_tree() and get_viewport() != null:
		var active_cam := get_viewport().get_camera_2d()
		if is_instance_valid(active_cam):
			target_camera = active_cam
			_base_offset = active_cam.offset
			return target_camera
	return null


func _is_time_restore_suppressed() -> bool:
	if _suppress_time_restore_cb.is_valid():
		return bool(_suppress_time_restore_cb.call())
	return false


func _get_base_time_scale() -> float:
	if TrainerSettings != null and TrainerSettings.has_method("get_base_time_scale"):
		return TrainerSettings.get_base_time_scale()
	return 1.0
