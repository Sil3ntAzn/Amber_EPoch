class_name PressureValve
extends Node3D

## Toggleable Geothermal Pressure Valve Mechanic (res://scripts/world/mechanics/PressureValve.gd).
## Used in Ashcradle Geothermal Foundry: turning the carved bronze handwheel suppresses roaring
## geothermal steam vents and sends a relay pulse to linked AmberLaserBarrier gates.
## Persists cleanly via QuestManager.set_poi_flag().

signal valve_toggled(valve_id: String, is_depressurized: bool)

@export var valve_id: String = "foundry_valve_01"
@export var poi_flag_prefix: String = "ashcradle_valve_"
@export var starts_depressurized: bool = false
@export var linked_barrier_ids: PackedStringArray = PackedStringArray()
@export var steam_vent_offset: Vector3 = Vector3(0.0, 0.2, -1.6)

var is_depressurized: bool = false

var _wheel_node: Node3D = null
var _gauge_mat: StandardMaterial3D = null
var _steam_gpu: GPUParticles3D = null
var _vent_light: OmniLight3D = null


func _ready() -> void:
	is_depressurized = starts_depressurized
	if QuestManager != null and bool(QuestManager.get_poi_flag(poi_flag_prefix + valve_id, false)):
		is_depressurized = true
	_build_visuals()
	_apply_visual_state(true)


func toggle_valve(instant: bool = false) -> bool:
	is_depressurized = not is_depressurized
	if QuestManager != null:
		QuestManager.set_poi_flag(poi_flag_prefix + valve_id, is_depressurized)
	if AudioManager != null:
		AudioManager.play_sfx("sfx_iron_clang", 0.05, -2.5)
	_apply_visual_state(instant)
	valve_toggled.emit(valve_id, is_depressurized)
	return is_depressurized


func set_depressurized(depressurized: bool, instant: bool = true) -> void:
	is_depressurized = depressurized
	if QuestManager != null:
		QuestManager.set_poi_flag(poi_flag_prefix + valve_id, is_depressurized)
	_apply_visual_state(instant)
	valve_toggled.emit(valve_id, is_depressurized)


func _apply_visual_state(instant: bool) -> void:
	var target_rot_z := 180.0 if is_depressurized else 0.0
	if is_instance_valid(_wheel_node):
		if instant or not is_inside_tree():
			_wheel_node.rotation_degrees.z = target_rot_z
		else:
			var tw := create_tween()
			tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(_wheel_node, "rotation_degrees:z", target_rot_z, 0.36)
	var col := Color("#46E88A") if is_depressurized else Color("#FF462A")
	if _gauge_mat != null:
		_gauge_mat.albedo_color = col
		_gauge_mat.emission = col
	if is_instance_valid(_steam_gpu):
		_steam_gpu.emitting = not is_depressurized
		_steam_gpu.visible = not is_depressurized
	if is_instance_valid(_vent_light):
		_vent_light.light_color = col
		_vent_light.light_energy = 1.0 if is_depressurized else 1.8


func _build_visuals() -> void:
	var bronze_mat := StandardMaterial3D.new()
	bronze_mat.albedo_color = Color("#9A6D40")
	bronze_mat.metallic = 0.60
	bronze_mat.roughness = 0.38

	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color("#2C303A")
	iron_mat.metallic = 0.45
	iron_mat.roughness = 0.65

	# Vertical pressurized bronze manifold pipe
	var pipe := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.24
	pm.bottom_radius = 0.28
	pm.height = 1.25
	pm.radial_segments = 10
	pipe.mesh = pm
	pipe.position = Vector3(0.0, 0.62, 0.0)
	pipe.material_override = iron_mat
	add_child(pipe)

	# Status pressure gauge orb atop pipe (Crimson = active hazard, Emerald = safe/depressurized)
	_gauge_mat = StandardMaterial3D.new()
	_gauge_mat.albedo_color = Color("#FF462A")
	_gauge_mat.emission_enabled = true
	_gauge_mat.emission = Color("#FF462A")
	_gauge_mat.emission_energy_multiplier = 1.9
	_gauge_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var gauge := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 0.16
	gm.height = 0.32
	gauge.mesh = gm
	gauge.position = Vector3(0.0, 1.38, 0.0)
	gauge.material_override = _gauge_mat
	add_child(gauge)

	# Rotating Aged-Bronze Handwheel mounted on front of pipe
	_wheel_node = Node3D.new()
	_wheel_node.name = "ValveHandwheel"
	_wheel_node.position = Vector3(0.0, 0.78, 0.30)
	add_child(_wheel_node)

	var rim := MeshInstance3D.new()
	var rtm := TorusMesh.new()
	rtm.inner_radius = 0.24
	rtm.outer_radius = 0.32
	rtm.rings = 16
	rim.mesh = rtm
	rim.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	rim.material_override = bronze_mat
	_wheel_node.add_child(rim)

	for spoke_ang in [0.0, 90.0]:
		var spk := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.56, 0.07, 0.07)
		spk.mesh = sm
		spk.rotation_degrees.z = spoke_ang
		spk.material_override = bronze_mat
		_wheel_node.add_child(spk)

	# Roaring Geothermal Steam-Vent Jet GPUParticles3D (pixel-art soft circular puff — zero flat white squares!)
	var puff_img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	puff_img.fill(Color(0, 0, 0, 0))
	for py in range(12):
		for px in range(12):
			var d := Vector2(float(px) - 5.5, float(py) - 5.5).length()
			if d <= 5.2:
				var a := 0.82 if d <= 2.6 else (0.48 if d <= 4.1 else 0.18)
				puff_img.set_pixel(px, py, Color(0.96, 0.92, 0.86, a))
	var puff_tex := ImageTexture.create_from_image(puff_img)

	_steam_gpu = GPUParticles3D.new()
	_steam_gpu.name = "GeothermalSteamVent"
	_steam_gpu.position = steam_vent_offset
	_steam_gpu.amount = 22
	_steam_gpu.lifetime = 0.85
	var spm := ParticleProcessMaterial.new()
	spm.direction = Vector3(0.0, 1.0, 0.0)
	spm.spread = 18.0
	spm.initial_velocity_min = 2.0
	spm.initial_velocity_max = 3.4
	spm.gravity = Vector3(0.0, 0.5, 0.0)
	spm.scale_min = 0.7
	spm.scale_max = 1.35
	_steam_gpu.process_material = spm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.38, 0.38)
	var qmat := StandardMaterial3D.new()
	qmat.albedo_texture = puff_tex
	qmat.albedo_color = Color(0.95, 0.90, 0.84, 0.72)
	qmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = qmat
	_steam_gpu.draw_pass_1 = qm
	add_child(_steam_gpu)

	_vent_light = OmniLight3D.new()
	_vent_light.position = Vector3(0.0, 1.4, 0.3)
	_vent_light.light_color = Color("#FF462A")
	_vent_light.light_energy = 1.6
	_vent_light.omni_range = 4.2
	add_child(_vent_light)
