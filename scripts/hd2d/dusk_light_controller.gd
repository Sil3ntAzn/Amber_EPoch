class_name DuskLightController
extends Node

## Reusable Automatic Dusk Lantern, Window & Amber-Glow Controller (res://scripts/hd2d/dusk_light_controller.gd).
## Joins group "dusk_lights" and connects to TimeOfDayManager.dusk_lights_toggled:
##  - Starting at 18:00 (Dusk), smoothly tweens registered OmniLight3D lanterns from 0.0 -> warm target energy (1.2-1.8)
##    and registered window/lantern/sign StandardMaterial3D emissions from 0.3 -> 1.5 over 1.5s,
##    with a slight staggered random delay (0.0s - 0.4s) so town lights flicker on organically!
##  - Also exposes apply_immediate(is_on) for instant state restoration, resting, and screenshot/QA verification.

signal lights_state_applied(is_on: bool)

@export var ramp_duration_sec: float = 1.5
@export var max_stagger_delay_sec: float = 0.40
@export var enable_warm_flicker: bool = true

# Each entry: { "light": Light3D, "day_energy": float, "night_energy": float, "flicker_amp": float, "phase": float }
var _light_entries: Array[Dictionary] = []
# Each entry: { "mat": StandardMaterial3D, "day_emission": float, "night_emission": float }
var _material_entries: Array[Dictionary] = []

var is_lit: bool = false
var _blend_factor: float = 0.0
var _ramp_tween: Tween = null
var _stagger_delay: float = 0.0
var _anim_t: float = 0.0


func _ready() -> void:
	if not is_in_group("dusk_lights"):
		add_to_group("dusk_lights")
	_stagger_delay = randf_range(0.0, maxf(0.0, max_stagger_delay_sec))
	if TimeOfDayManager != null:
		if not TimeOfDayManager.dusk_lights_toggled.is_connected(_on_dusk_lights_toggled):
			TimeOfDayManager.dusk_lights_toggled.connect(_on_dusk_lights_toggled)
		apply_immediate(TimeOfDayManager.is_dusk_lights_on)
	else:
		apply_immediate(false)


func _exit_tree() -> void:
	if TimeOfDayManager != null and TimeOfDayManager.dusk_lights_toggled.is_connected(_on_dusk_lights_toggled):
		TimeOfDayManager.dusk_lights_toggled.disconnect(_on_dusk_lights_toggled)


func register_light(
	light: Light3D,
	night_energy: float = 1.45,
	day_energy: float = 0.0,
	flicker_amp: float = 0.06
) -> void:
	if not is_instance_valid(light):
		return
	var entry := {
		"light": light,
		"day_energy": maxf(0.0, day_energy),
		"night_energy": maxf(0.0, night_energy),
		"flicker_amp": maxf(0.0, flicker_amp),
		"phase": randf() * TAU,
	}
	_light_entries.append(entry)
	light.light_energy = lerpf(day_energy, night_energy, _blend_factor)


func register_emissive_material(
	mat: StandardMaterial3D,
	day_emission: float = 0.30,
	night_emission: float = 1.50
) -> void:
	if mat == null:
		return
	mat.emission_enabled = true
	_material_entries.append({
		"mat": mat,
		"day_emission": maxf(0.0, day_emission),
		"night_emission": maxf(0.0, night_emission),
	})
	mat.emission_energy_multiplier = lerpf(day_emission, night_emission, _blend_factor)


func _on_dusk_lights_toggled(turn_on: bool) -> void:
	transition_to(turn_on, true)


func transition_to(turn_on: bool, use_stagger: bool = true) -> void:
	is_lit = turn_on
	if is_instance_valid(_ramp_tween):
		_ramp_tween.kill()
	var target := 1.0 if turn_on else 0.0
	if not is_inside_tree():
		_apply_blend(target)
		lights_state_applied.emit(is_lit)
		return
	_ramp_tween = create_tween()
	if use_stagger and _stagger_delay > 0.005:
		_ramp_tween.tween_interval(_stagger_delay)
	_ramp_tween.tween_method(_apply_blend, _blend_factor, target, maxf(0.05, ramp_duration_sec)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_ramp_tween.tween_callback(func() -> void:
		lights_state_applied.emit(is_lit)
	)


func apply_immediate(turn_on: bool) -> void:
	is_lit = turn_on
	if is_instance_valid(_ramp_tween):
		_ramp_tween.kill()
	_apply_blend(1.0 if turn_on else 0.0)
	lights_state_applied.emit(is_lit)


func get_blend_factor() -> float:
	return _blend_factor


func get_registered_light_count() -> int:
	return _light_entries.size()


func get_registered_material_count() -> int:
	return _material_entries.size()


func _apply_blend(val: float) -> void:
	_blend_factor = clampf(val, 0.0, 1.0)
	for entry in _light_entries:
		var lt := entry["light"] as Light3D
		if is_instance_valid(lt):
			lt.light_energy = lerpf(float(entry["day_energy"]), float(entry["night_energy"]), _blend_factor)
	for m_entry in _material_entries:
		var mat := m_entry["mat"] as StandardMaterial3D
		if mat != null:
			mat.emission_energy_multiplier = lerpf(float(m_entry["day_emission"]), float(m_entry["night_emission"]), _blend_factor)


func _process(delta: float) -> void:
	if not enable_warm_flicker or _blend_factor <= 0.02 or _light_entries.is_empty():
		return
	_anim_t += delta
	for entry in _light_entries:
		var lt := entry["light"] as Light3D
		var amp: float = float(entry["flicker_amp"])
		if is_instance_valid(lt) and amp > 0.001:
			var base_e := lerpf(float(entry["day_energy"]), float(entry["night_energy"]), _blend_factor)
			lt.light_energy = maxf(0.0, base_e + sin(_anim_t * 2.6 + float(entry["phase"])) * amp * _blend_factor)
