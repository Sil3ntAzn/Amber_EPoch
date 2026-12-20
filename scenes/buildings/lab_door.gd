class_name LabDoor
extends Node3D

## Responsive Paleo-Tech Sliding Glass Doors for ValenciusLabExterior.
##  - Dual brushed-bronze framed translucent glass panels etched with a split Amber-Crest motif
##    that joins seamlessly at center when closed and glides apart cleanly on approach.
##  - Warm sunlit interior lab glow plane seated behind the doors that brightens smoothly as doors open.
##  - Proximity Area3D trigger: slides outward (0.22s ease-out) + door_open SFX on approach;
##    slides shut (0.25s ease-in) + door_close SFX on leave.
##  - Clean warp & exterior return bookmark handoff to valencius_lab_interior.tscn!

signal door_opened
signal door_closed
signal warp_requested(interior_scene_path: String)

const LEFT_DOOR_TEX_PATH: String = "res://assets/props/lab_sliding_glass_door.png"
const RIGHT_DOOR_TEX_PATH: String = "res://assets/props/lab_sliding_glass_door_right.png"
const DEFAULT_INTERIOR_PATH: String = "res://overworld/valencius_lab_interior.tscn"

@export var interior_scene_path: String = DEFAULT_INTERIOR_PATH
@export var building_id: String = "basalt_valencius_lab"
@export var open_slide_offset_m: float = 0.58
@export var open_duration: float = 0.22
@export var close_duration: float = 0.25
@export var auto_warp_on_3d_body: bool = false

var left_door_panel: MeshInstance3D = null
var right_door_panel: MeshInstance3D = null
var interior_glow_plane: MeshInstance3D = null
var interior_glow_mat: StandardMaterial3D = null
var proximity_area: Area3D = null
var warp_area: Area3D = null

var is_open: bool = false
var open_ratio: float = 0.0
var _left_closed_x: float = -0.35
var _right_closed_x: float = 0.35
var _door_tween: Tween = null
var _is_warping: bool = false


func _ready() -> void:
	_ensure_structure()
	_apply_open_ratio(0.0)


func _ensure_structure() -> void:
	left_door_panel = get_node_or_null("LeftLabDoor") as MeshInstance3D
	right_door_panel = get_node_or_null("RightLabDoor") as MeshInstance3D
	interior_glow_plane = get_node_or_null("InteriorLabGlow") as MeshInstance3D
	proximity_area = get_node_or_null("DoorProximityArea3D") as Area3D
	warp_area = get_node_or_null("DoorWarpArea3D") as Area3D

	var bronze_mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/stone_ruin_bw2.png",
		Color(0.38, 0.28, 0.17),
		Vector3.ONE,
		0.52,
		true
	)
	bronze_mat.metallic = 0.44

	var header_amber := HD2DEnvironment.make_emissive_mat(Color("#FFA826"), 1.35)

	# Hammered-bronze portal jambs, recessed sill & paleo-tech header bar with subtle amber status strip
	if get_node_or_null("BronzeHeader") == null:
		HD2DEnvironment.add_box(self, Vector3(1.66, 0.14, 0.22), Vector3(0.0, 1.54, 0.0), bronze_mat, true).name = "BronzeHeader"
		HD2DEnvironment.add_box(self, Vector3(1.16, 0.036, 0.04), Vector3(0.0, 1.54, 0.11), header_amber, false).name = "HeaderAmberStrip"
		HD2DEnvironment.add_box(self, Vector3(0.12, 1.56, 0.22), Vector3(-0.78, 0.78, 0.0), bronze_mat, true).name = "BronzeJambLeft"
		HD2DEnvironment.add_box(self, Vector3(0.12, 1.56, 0.22), Vector3(0.78, 0.78, 0.0), bronze_mat, true).name = "BronzeJambRight"
		HD2DEnvironment.add_box(self, Vector3(1.64, 0.05, 0.24), Vector3(0.0, 0.025, 0.02), bronze_mat, false).name = "BronzeThreshold"

	# Warm sunlit laboratory foyer glow plane recessed behind the sliding glass panels
	if interior_glow_plane == null:
		interior_glow_plane = MeshInstance3D.new()
		interior_glow_plane.name = "InteriorLabGlow"
		var qm := QuadMesh.new()
		qm.size = Vector2(1.46, 1.48)
		interior_glow_plane.mesh = qm
		interior_glow_plane.position = Vector3(0.0, 0.76, -0.07)
		interior_glow_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(interior_glow_plane)

	interior_glow_mat = StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/props/lab_observation_window.png"):
		interior_glow_mat.albedo_texture = ResourceLoader.load("res://assets/props/lab_observation_window.png") as Texture2D
		interior_glow_mat.emission_texture = interior_glow_mat.albedo_texture
	interior_glow_mat.albedo_color = Color(0.95, 0.80, 0.54, 1.0)
	interior_glow_mat.emission_enabled = true
	interior_glow_mat.emission = Color("#FFB84D")
	interior_glow_mat.emission_energy_multiplier = 0.34
	interior_glow_mat.roughness = 0.88
	interior_glow_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	interior_glow_plane.material_override = interior_glow_mat

	# Left & Right Translucent Brushed-Bronze Sliding Glass Panels (etched split Amber-Crest motif!)
	var left_mat := _make_door_glass_mat(LEFT_DOOR_TEX_PATH)
	var right_mat := _make_door_glass_mat(RIGHT_DOOR_TEX_PATH)

	if left_door_panel == null:
		left_door_panel = MeshInstance3D.new()
		left_door_panel.name = "LeftLabDoor"
		var lbox := BoxMesh.new()
		lbox.size = Vector3(0.70, 1.46, 0.045)
		left_door_panel.mesh = lbox
		left_door_panel.position = Vector3(_left_closed_x, 0.76, 0.0)
		left_door_panel.material_override = left_mat
		left_door_panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(left_door_panel)

	if right_door_panel == null:
		right_door_panel = MeshInstance3D.new()
		right_door_panel.name = "RightLabDoor"
		var rbox := BoxMesh.new()
		rbox.size = Vector3(0.70, 1.46, 0.045)
		right_door_panel.mesh = rbox
		right_door_panel.position = Vector3(_right_closed_x, 0.76, 0.0)
		right_door_panel.material_override = right_mat
		right_door_panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(right_door_panel)

	# 3D Proximity Area3D covering the basalt porch steps in front of the lab entrance
	if proximity_area == null:
		proximity_area = Area3D.new()
		proximity_area.name = "DoorProximityArea3D"
		proximity_area.monitoring = true
		proximity_area.monitorable = true
		var pcol := CollisionShape3D.new()
		var pbox := BoxShape3D.new()
		pbox.size = Vector3(2.35, 1.85, 1.95)
		pcol.shape = pbox
		pcol.position = Vector3(0.0, 0.92, 1.08)
		proximity_area.add_child(pcol)
		add_child(proximity_area)
	if not proximity_area.body_entered.is_connected(_on_proximity_body_entered):
		proximity_area.body_entered.connect(_on_proximity_body_entered)
	if not proximity_area.body_exited.is_connected(_on_proximity_body_exited):
		proximity_area.body_exited.connect(_on_proximity_body_exited)

	# 3D Warp Threshold Area3D inside the recessed doorway
	if warp_area == null:
		warp_area = Area3D.new()
		warp_area.name = "DoorWarpArea3D"
		warp_area.monitoring = true
		warp_area.monitorable = true
		var wcol := CollisionShape3D.new()
		var wbox := BoxShape3D.new()
		wbox.size = Vector3(1.30, 1.55, 0.55)
		wcol.shape = wbox
		wcol.position = Vector3(0.0, 0.78, 0.16)
		warp_area.add_child(wcol)
		add_child(warp_area)
	if not warp_area.body_entered.is_connected(_on_warp_body_entered):
		warp_area.body_entered.connect(_on_warp_body_entered)


func _make_door_glass_mat(tex_path: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if ResourceLoader.exists(tex_path):
		mat.albedo_texture = ResourceLoader.load(tex_path) as Texture2D
		mat.albedo_color = Color(1.0, 1.0, 1.0, 0.95)
	else:
		mat.albedo_color = Color(0.54, 0.74, 0.80, 0.56)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.24
	mat.metallic = 0.16
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func open_doors(play_sfx: bool = true) -> void:
	set_open(true, play_sfx)


func close_doors(play_sfx: bool = true) -> void:
	set_open(false, play_sfx)


func set_open(open: bool, play_sfx: bool = true) -> void:
	if is_open == open:
		return
	is_open = open
	if is_instance_valid(_door_tween):
		_door_tween.kill()

	var target := 1.0 if open else 0.0
	var dur := open_duration if open else close_duration
	var ease_mode := Tween.EASE_OUT if open else Tween.EASE_IN

	if is_inside_tree():
		_door_tween = create_tween()
		_door_tween.tween_method(_apply_open_ratio, open_ratio, target, dur).set_trans(Tween.TRANS_CUBIC).set_ease(ease_mode)
	else:
		_apply_open_ratio(target)

	if play_sfx and AudioManager != null:
		AudioManager.play_world_sfx("door_open" if open else "door_close")
	if open:
		door_opened.emit()
	else:
		door_closed.emit()


func _apply_open_ratio(val: float) -> void:
	open_ratio = clampf(val, 0.0, 1.0)
	if is_instance_valid(left_door_panel):
		left_door_panel.position.x = _left_closed_x - open_ratio * open_slide_offset_m
	if is_instance_valid(right_door_panel):
		right_door_panel.position.x = _right_closed_x + open_ratio * open_slide_offset_m
	if interior_glow_mat != null:
		interior_glow_mat.emission_energy_multiplier = lerpf(0.34, 0.78, open_ratio)


func trigger_warp_to_lab(exterior_return_pos_2d: Vector2, perform_scene_change: bool = true) -> void:
	if _is_warping:
		return
	_is_warping = true
	open_doors(true)
	if GameState != null:
		var cur_scene := get_tree().current_scene.scene_file_path if (is_inside_tree() and get_tree().current_scene != null) else ""
		GameState.set_last_building_exit(cur_scene, exterior_return_pos_2d, Vector2.DOWN, building_id, false)
	warp_requested.emit(interior_scene_path)
	if perform_scene_change and GameState != null and not interior_scene_path.is_empty():
		await GameState.transition_to_scene(interior_scene_path, "", 0.22)
	_is_warping = false


func _on_proximity_body_entered(body: Node3D) -> void:
	if body != null and body.is_in_group("player"):
		open_doors(true)


func _on_proximity_body_exited(body: Node3D) -> void:
	if body != null and body.is_in_group("player"):
		close_doors(true)


func _on_warp_body_entered(body: Node3D) -> void:
	if not auto_warp_on_3d_body or body == null or not body.is_in_group("player"):
		return
	var exit_2d := Vector2(global_position.x * 16.0, (global_position.z + 1.45) * 16.0)
	trigger_warp_to_lab(exit_2d, true)
