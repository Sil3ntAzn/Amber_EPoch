class_name AmberLaserBarrier
extends Node3D

## Toggleable Amber Laser Security Barrier (res://scripts/world/mechanics/AmberLaserBarrier.gd).
## Twin carved bronze-and-obsidian paleo-tech emitter pylons projecting crackling amber beams
## across Ashcradle Geothermal Foundry corridors. Links cleanly to PressureValve nodes and
## persists open/closed status in QuestManager.poi_state_flags.

signal barrier_state_changed(barrier_id: String, is_active: bool)

@export var barrier_id: String = "foundry_barrier_01"
@export var poi_flag_prefix: String = "ashcradle_barrier_disabled_"
@export var span_width: float = 3.2
@export var starts_active: bool = true
@export var required_valve_ids: PackedStringArray = PackedStringArray()

var is_active: bool = true

var _beam_meshes: Array[MeshInstance3D] = []
var _pylon_gem_mats: Array[StandardMaterial3D] = []
var _blocker_body: StaticBody3D = null
var _blocker_shape: CollisionShape3D = null
var _barrier_light: OmniLight3D = null
var _t: float = 0.0


func _ready() -> void:
	is_active = starts_active
	if QuestManager != null and bool(QuestManager.get_poi_flag(poi_flag_prefix + barrier_id, false)):
		is_active = false
	_build_visuals()
	_apply_state()


func _process(delta: float) -> void:
	_t += delta
	if is_active:
		var flicker := 1.0 + sin(_t * 18.0) * 0.14
		for i in range(_beam_meshes.size()):
			if is_instance_valid(_beam_meshes[i]):
				_beam_meshes[i].scale.y = flicker


func set_barrier_active(active: bool) -> void:
	is_active = active
	if QuestManager != null:
		QuestManager.set_poi_flag(poi_flag_prefix + barrier_id, not is_active)
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm" if not is_active else "ui_cancel", 0.04, -2.5)
	_apply_state()
	barrier_state_changed.emit(barrier_id, is_active)


func toggle_barrier() -> bool:
	set_barrier_active(not is_active)
	return is_active


func evaluate_linked_valves(valve_states: Dictionary) -> void:
	## Automatically drops the laser barrier once all required_valve_ids are depressurized!
	if required_valve_ids.is_empty():
		return
	var all_clear := true
	for vid in required_valve_ids:
		if not bool(valve_states.get(str(vid), false)):
			all_clear = false
			break
	if all_clear and is_active:
		set_barrier_active(false)


func _apply_state() -> void:
	for bm in _beam_meshes:
		if is_instance_valid(bm):
			bm.visible = is_active
	if is_instance_valid(_blocker_shape):
		_blocker_shape.disabled = not is_active
	var gem_col := Color("#FF8E24") if is_active else Color("#46E88A")
	for gm in _pylon_gem_mats:
		gm.albedo_color = gem_col
		gm.emission = gem_col
		gm.emission_energy_multiplier = 2.0 if is_active else 1.2
	if is_instance_valid(_barrier_light):
		_barrier_light.light_color = gem_col
		_barrier_light.light_energy = 1.9 if is_active else 0.7


func _build_visuals() -> void:
	var half_w := span_width * 0.5
	var basalt_mat := StandardMaterial3D.new()
	basalt_mat.albedo_color = Color("#1F2128")
	basalt_mat.roughness = 0.85

	var bronze_mat := StandardMaterial3D.new()
	bronze_mat.albedo_color = Color("#8C6239")
	bronze_mat.metallic = 0.58
	bronze_mat.roughness = 0.40

	# Twin Emitter Pylons
	for side: float in [-1.0, 1.0]:
		var px := side * half_w
		var base := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.46, 1.75, 0.46)
		base.mesh = bm
		base.position = Vector3(px, 0.88, 0.0)
		base.material_override = basalt_mat
		add_child(base)

		var trim := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.54, 0.16, 0.54)
		trim.mesh = tm
		trim.position = Vector3(px, 1.78, 0.0)
		trim.material_override = bronze_mat
		add_child(trim)

		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Color("#FF8E24")
		gmat.emission_enabled = true
		gmat.emission = Color("#FF8E24")
		gmat.emission_energy_multiplier = 2.0
		gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_pylon_gem_mats.append(gmat)

		var gem := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.32
		gem.mesh = sm
		gem.position = Vector3(px, 2.02, 0.0)
		gem.material_override = gmat
		add_child(gem)

	# 3 Horizontal Crackling Amber Laser Beams
	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(1.0, 0.68, 0.22, 0.90)
	beam_mat.emission_enabled = true
	beam_mat.emission = Color("#FF8E24")
	beam_mat.emission_energy_multiplier = 2.2
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for y_off: float in [0.45, 0.95, 1.45]:
		var beam := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(span_width - 0.35, 0.09, 0.09)
		beam.mesh = bmesh
		beam.position = Vector3(0.0, y_off, 0.0)
		beam.material_override = beam_mat
		add_child(beam)
		_beam_meshes.append(beam)

	_blocker_body = StaticBody3D.new()
	_blocker_body.name = "LaserBarrierBlocker"
	_blocker_shape = CollisionShape3D.new()
	var cbox := BoxShape3D.new()
	cbox.size = Vector3(span_width, 1.8, 0.4)
	_blocker_shape.shape = cbox
	_blocker_shape.position = Vector3(0.0, 0.9, 0.0)
	_blocker_body.add_child(_blocker_shape)
	add_child(_blocker_body)

	_barrier_light = OmniLight3D.new()
	_barrier_light.position = Vector3(0.0, 1.1, 0.5)
	_barrier_light.light_color = Color("#FF8E24")
	_barrier_light.light_energy = 1.9
	_barrier_light.omni_range = 5.5
	add_child(_barrier_light)
