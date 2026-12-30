class_name MagnetBoulder
extends Node3D

## Floating Magnetized Amber Boulder Mechanic (res://scripts/world/mechanics/MagnetBoulder.gd).
## Used in Sparkcrag Storm-Glass Caverns: floats above a glowing magnetic rail path and slides
## smoothly along rail_points when struck or interacted with, locking into a chasm bridge socket
## to form a solid glowing crossing! Strictly TEXTURE_FILTER_NEAREST, ACES-safe emission.

signal boulder_moved(boulder_id: String, rail_index: int, is_bridged: bool)
signal boulder_locked_into_socket(boulder_id: String)

@export var boulder_id: String = "sparkcrag_boulder_01"
@export var poi_flag_prefix: String = "sparkcrag_boulder_"
@export var rail_points: PackedVector3Array = PackedVector3Array([
	Vector3(0.0, 0.0, 0.0),
	Vector3(0.0, 0.0, -3.2),
])
@export var start_rail_index: int = 0
@export var socket_rail_index: int = 1
@export var boulder_scale: float = 1.0

var current_rail_index: int = 0
var is_bridged: bool = false
var is_sliding: bool = false

var _boulder_body: Node3D = null
var _magnetic_ring_top: MeshInstance3D = null
var _magnetic_ring_bot: MeshInstance3D = null
var _core_mat: StandardMaterial3D = null
var _socket_ring_mat: StandardMaterial3D = null
var _hover_light: OmniLight3D = null
var _t: float = 0.0


func _ready() -> void:
	current_rail_index = clampi(start_rail_index, 0, maxi(0, rail_points.size() - 1))
	if QuestManager != null and bool(QuestManager.get_poi_flag(poi_flag_prefix + boulder_id, false)):
		current_rail_index = clampi(socket_rail_index, 0, maxi(0, rail_points.size() - 1))
		is_bridged = true
	_build_visuals()
	_snap_to_rail_index(current_rail_index)


func _process(delta: float) -> void:
	_t += delta
	if is_instance_valid(_boulder_body):
		var bob := sin(_t * 2.8 + float(hash(boulder_id) % 7)) * (0.05 if is_bridged else 0.14)
		var base_y := 0.24 if is_bridged else 0.92
		_boulder_body.position.y = base_y + bob
	if is_instance_valid(_magnetic_ring_top):
		_magnetic_ring_top.rotation.y = _t * (1.8 if is_bridged else 1.2)
	if is_instance_valid(_magnetic_ring_bot):
		_magnetic_ring_bot.rotation.y = -_t * (1.4 if is_bridged else 0.9)


func strike_or_interact(instant: bool = false) -> bool:
	## Advances the magnetized boulder along its magnetic rail into the next anchor / chasm socket!
	if is_sliding or is_bridged or rail_points.size() < 2:
		return false
	var next_idx := (current_rail_index + 1) % rail_points.size()
	if not is_bridged and socket_rail_index >= 0 and socket_rail_index < rail_points.size():
		next_idx = clampi(current_rail_index + 1, 0, socket_rail_index)
	return slide_to_rail_index(next_idx, instant)


func slide_to_rail_index(target_idx: int, instant: bool = false) -> bool:
	if rail_points.is_empty():
		return false
	var clamped := clampi(target_idx, 0, rail_points.size() - 1)
	if clamped == current_rail_index and not instant:
		return false
	var dest_pt := rail_points[clamped]
	current_rail_index = clamped
	is_bridged = (current_rail_index == socket_rail_index)
	if AudioManager != null:
		AudioManager.play_sfx("sfx_iron_clang", 0.04, -2.0)

	if instant or not is_inside_tree():
		_snap_to_rail_index(current_rail_index)
		_finalize_move_state()
		return true

	is_sliding = true
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_boulder_body, "position:x", dest_pt.x, 0.42)
	tw.parallel().tween_property(_boulder_body, "position:z", dest_pt.z, 0.42)
	tw.tween_callback(func() -> void:
		is_sliding = false
		_finalize_move_state()
	)
	return true


func _finalize_move_state() -> void:
	_refresh_bridge_glow()
	if is_bridged:
		if QuestManager != null:
			QuestManager.set_poi_flag(poi_flag_prefix + boulder_id, true)
		if AudioManager != null:
			AudioManager.play_sfx("sfx_shrine_awaken", 0.05, -2.5)
		boulder_locked_into_socket.emit(boulder_id)
	boulder_moved.emit(boulder_id, current_rail_index, is_bridged)


func _snap_to_rail_index(idx: int) -> void:
	if not is_instance_valid(_boulder_body) or rail_points.is_empty():
		return
	var p := rail_points[clampi(idx, 0, rail_points.size() - 1)]
	_boulder_body.position = Vector3(p.x, 0.24 if is_bridged else 0.92, p.z)
	_refresh_bridge_glow()


func _refresh_bridge_glow() -> void:
	var active_c := Color("#56F4FF") if is_bridged else Color("#F4A236")
	if _core_mat != null:
		_core_mat.albedo_texture = Pixel3DMaterials.get_surface_texture("crystal_faceted_cyan" if is_bridged else "crystal_faceted_amber")
		_core_mat.albedo_color = Color("#A8F8FF") if is_bridged else Color("#FFE082")
		_core_mat.emission = active_c
		_core_mat.emission_energy_multiplier = 1.25 if is_bridged else 0.95
	if _socket_ring_mat != null:
		_socket_ring_mat.albedo_color = Color("#72FAFF") if is_bridged else Color("#C89454")
		_socket_ring_mat.emission = Color("#42E8FF") if is_bridged else Color("#F4A236")
		_socket_ring_mat.emission_energy_multiplier = 1.45 if is_bridged else 0.72
	if is_instance_valid(_hover_light):
		_hover_light.light_color = active_c
		_hover_light.light_energy = 1.9 if is_bridged else 1.4


func _build_visuals() -> void:
	# 1. Glowing Faceted Magnetic Crystal Rail Segments connecting all rail_points!
	var rail_mat := Pixel3DMaterials.get_material("crystal_faceted_cyan", Color("#8CF6FF"), Vector3(1.0, 3.0, 1.0), false, Color("#24C6FF"), 1.15)
	rail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var bronze_mat := Pixel3DMaterials.get_material("bronze_riveted_band", Color("#E0BA84"), Vector3(3.0, 1.0, 1.0), true)

	for i in range(rail_points.size() - 1):
		var a := rail_points[i]
		var b := rail_points[i + 1]
		var diff := b - a
		var dist := diff.length()
		if dist < 0.05:
			continue
		var mid := (a + b) * 0.5
		var seg := MeshInstance3D.new()
		seg.name = "MagneticRailTrack_%d" % i
		var bm := BoxMesh.new()
		bm.size = Vector3(0.24, 0.08, dist)
		seg.mesh = bm
		seg.position = Vector3(mid.x, 0.05, mid.z)
		seg.rotation.y = atan2(diff.x, diff.z)
		seg.material_override = rail_mat
		add_child(seg)

	# 2. Chasm Bridge Socket Anchor Ring at socket_rail_index
	if socket_rail_index >= 0 and socket_rail_index < rail_points.size():
		var sp := rail_points[socket_rail_index]
		var sock := MeshInstance3D.new()
		sock.name = "ChasmBridgeSocketRing"
		var tm := TorusMesh.new()
		tm.inner_radius = 0.82 * boulder_scale
		tm.outer_radius = 0.98 * boulder_scale
		tm.rings = 24
		sock.mesh = tm
		sock.position = Vector3(sp.x, 0.08, sp.z)
		_socket_ring_mat = StandardMaterial3D.new()
		_socket_ring_mat.albedo_texture = Pixel3DMaterials.get_surface_texture("bronze_riveted_band")
		_socket_ring_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_socket_ring_mat.uv1_scale = Vector3(4.0, 1.0, 1.0)
		_socket_ring_mat.albedo_color = Color("#C89454")
		_socket_ring_mat.emission_enabled = true
		_socket_ring_mat.emission = Color("#F4A236")
		_socket_ring_mat.emission_energy_multiplier = 0.72
		Pixel3DMaterials.apply_cel_defaults(_socket_ring_mat, true)
		sock.material_override = _socket_ring_mat
		add_child(sock)

	# 3. Floating Magnetized Cracked-Slate Boulder with Riveted Bronze Bands (TEXTURE_FILTER_NEAREST!)
	_boulder_body = Node3D.new()
	_boulder_body.name = "FloatingAmberBoulder"
	_boulder_body.scale = Vector3.ONE * boulder_scale
	add_child(_boulder_body)

	var rock_mat := Pixel3DMaterials.get_material("boulder_magnetic_basalt", Color("#B4C0D8"), Vector3(2.5, 1.5, 1.0))

	_core_mat = StandardMaterial3D.new()
	_core_mat.albedo_texture = Pixel3DMaterials.get_surface_texture("crystal_faceted_amber")
	_core_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_core_mat.uv1_scale = Vector3(2.5, 1.0, 1.0)
	_core_mat.albedo_color = Color("#FFE082")
	_core_mat.emission_enabled = true
	_core_mat.emission = Color("#F4A236")
	_core_mat.emission_energy_multiplier = 0.95
	Pixel3DMaterials.apply_cel_defaults(_core_mat, false)

	# Faceted octagonal basalt block + flat stepped top cap (readable as bridge stepping stone!)
	var main_m := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.72
	cyl.bottom_radius = 0.56
	cyl.height = 0.88
	cyl.radial_segments = 8
	main_m.mesh = cyl
	main_m.material_override = rock_mat
	_boulder_body.add_child(main_m)

	# Riveted bronze top rim plate + lower riveted bronze clamping band + faceted crystal core seam!
	var cap_m := MeshInstance3D.new()
	var cap_cyl := CylinderMesh.new()
	cap_cyl.top_radius = 0.78
	cap_cyl.bottom_radius = 0.74
	cap_cyl.height = 0.16
	cap_cyl.radial_segments = 8
	cap_m.mesh = cap_cyl
	cap_m.position = Vector3(0.0, 0.43, 0.0)
	cap_m.material_override = bronze_mat
	_boulder_body.add_child(cap_m)

	var lower_band := MeshInstance3D.new()
	var lb_cyl := CylinderMesh.new()
	lb_cyl.top_radius = 0.66
	lb_cyl.bottom_radius = 0.62
	lb_cyl.height = 0.14
	lb_cyl.radial_segments = 8
	lower_band.mesh = lb_cyl
	lower_band.position = Vector3(0.0, -0.22, 0.0)
	lower_band.material_override = bronze_mat
	_boulder_body.add_child(lower_band)

	var seam := MeshInstance3D.new()
	var seam_cyl := CylinderMesh.new()
	seam_cyl.top_radius = 0.75
	seam_cyl.bottom_radius = 0.68
	seam_cyl.height = 0.16
	seam_cyl.radial_segments = 8
	seam.mesh = seam_cyl
	seam.position = Vector3(0.0, 0.08, 0.0)
	seam.material_override = _core_mat
	_boulder_body.add_child(seam)

	# Twin counter-rotating magnetic levitation rings
	_magnetic_ring_top = MeshInstance3D.new()
	var rt := TorusMesh.new()
	rt.inner_radius = 0.88
	rt.outer_radius = 0.94
	rt.rings = 24
	_magnetic_ring_top.mesh = rt
	_magnetic_ring_top.position = Vector3(0.0, 0.12, 0.0)
	_magnetic_ring_top.rotation_degrees = Vector3(12.0, 0.0, 8.0)
	_magnetic_ring_top.material_override = rail_mat
	_boulder_body.add_child(_magnetic_ring_top)

	_magnetic_ring_bot = MeshInstance3D.new()
	var rb := TorusMesh.new()
	rb.inner_radius = 0.68
	rb.outer_radius = 0.74
	rb.rings = 24
	_magnetic_ring_bot.mesh = rb
	_magnetic_ring_bot.position = Vector3(0.0, -0.34, 0.0)
	_magnetic_ring_bot.rotation_degrees = Vector3(-10.0, 0.0, -8.0)
	_magnetic_ring_bot.material_override = _core_mat
	_boulder_body.add_child(_magnetic_ring_bot)

	_hover_light = OmniLight3D.new()
	_hover_light.position = Vector3(0.0, 0.25, 0.0)
	_hover_light.light_color = Color("#F4A236")
	_hover_light.light_energy = 1.5
	_hover_light.omni_range = 4.6
	_boulder_body.add_child(_hover_light)
