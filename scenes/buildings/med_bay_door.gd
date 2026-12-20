class_name MedBayDoor
extends Node3D

## Responsive Pokémon-Style Animated Sliding Glass Doors for AmberCoreMedBayExterior.
##  - Dual left/right tinted glass panels (alpha=0.55 + pixel specular reflection lines) in dark-bronze frame.
##  - Warm golden interior glow plane behind the doors that brightens smoothly as doors open.
##  - Proximity Area3D trigger: slides outward (0.22s ease-out) + door_open SFX on approach;
##    slides shut (0.25s ease-in) + door_close SFX on leave.
##  - Clean warp & exterior exit bookmark handoff to med_bay_interior.tscn!

signal door_opened
signal door_closed
signal warp_requested(interior_scene_path: String)

const GLASS_PANEL_TEX_PATH: String = "res://assets/props/medbay_sliding_glass_panel.png"
const DEFAULT_INTERIOR_PATH: String = "res://overworld/interiors/med_bay_interior.tscn"

@export var interior_scene_path: String = DEFAULT_INTERIOR_PATH
@export var building_id: String = "amber_core_med_bay"
@export var open_slide_offset_m: float = 0.56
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
var _left_closed_x: float = -0.34
var _right_closed_x: float = 0.34
var _door_tween: Tween = null
var _is_warping: bool = false


func _ready() -> void:
	_ensure_structure()
	_apply_open_ratio(0.0)


func _ensure_structure() -> void:
	left_door_panel = get_node_or_null("LeftGlassDoor") as MeshInstance3D
	right_door_panel = get_node_or_null("RightGlassDoor") as MeshInstance3D
	interior_glow_plane = get_node_or_null("InteriorWarmGlow") as MeshInstance3D
	proximity_area = get_node_or_null("DoorProximityArea3D") as Area3D
	warp_area = get_node_or_null("DoorWarpArea3D") as Area3D

	var bronze_mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/stone_ruin_bw2.png",
		Color(0.28, 0.20, 0.14),
		Vector3.ONE,
		0.58,
		true
	)
	bronze_mat.metallic = 0.36

	# Dark-bronze perimeter doorway jambs & header lintel
	if get_node_or_null("BronzeFrameTop") == null:
		HD2DEnvironment.add_box(self, Vector3(1.58, 0.12, 0.20), Vector3(0.0, 1.50, 0.0), bronze_mat, true).name = "BronzeFrameTop"
		HD2DEnvironment.add_box(self, Vector3(0.11, 1.52, 0.20), Vector3(-0.75, 0.76, 0.0), bronze_mat, true).name = "BronzeFrameLeft"
		HD2DEnvironment.add_box(self, Vector3(0.11, 1.52, 0.20), Vector3(0.75, 0.76, 0.0), bronze_mat, true).name = "BronzeFrameRight"
		# Recessed threshold sill
		HD2DEnvironment.add_box(self, Vector3(1.56, 0.05, 0.22), Vector3(0.0, 0.025, 0.02), bronze_mat, false).name = "BronzeSill"

	# Warm golden interior glow plane seated inside the recessed clinic entryway behind the sliding glass panels
	if interior_glow_plane == null:
		interior_glow_plane = MeshInstance3D.new()
		interior_glow_plane.name = "InteriorWarmGlow"
		var qm := QuadMesh.new()
		qm.size = Vector2(1.42, 1.44)
		interior_glow_plane.mesh = qm
		interior_glow_plane.position = Vector3(0.0, 0.74, -0.06)
		interior_glow_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(interior_glow_plane)

	interior_glow_mat = StandardMaterial3D.new()
	interior_glow_mat.albedo_color = Color(1.0, 0.88, 0.62, 1.0)
	interior_glow_mat.emission_enabled = true
	interior_glow_mat.emission = Color("#FFB84D")
	interior_glow_mat.emission_energy_multiplier = 0.52
	interior_glow_mat.roughness = 0.88
	interior_glow_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	interior_glow_plane.material_override = interior_glow_mat

	# Tinted Translucent Sliding Glass Material (alpha=0.55, crisp pixel specular reflections!)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.92)
	if ResourceLoader.exists(GLASS_PANEL_TEX_PATH):
		glass_mat.albedo_texture = ResourceLoader.load(GLASS_PANEL_TEX_PATH) as Texture2D
	else:
		glass_mat.albedo_color = Color(0.56, 0.78, 0.86, 0.55)
	glass_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	glass_mat.roughness = 0.24
	glass_mat.metallic = 0.14
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	if left_door_panel == null:
		left_door_panel = MeshInstance3D.new()
		left_door_panel.name = "LeftGlassDoor"
		var lbox := BoxMesh.new()
		lbox.size = Vector3(0.68, 1.42, 0.045)
		left_door_panel.mesh = lbox
		left_door_panel.position = Vector3(_left_closed_x, 0.74, 0.0)
		left_door_panel.material_override = glass_mat
		left_door_panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(left_door_panel)

	if right_door_panel == null:
		right_door_panel = MeshInstance3D.new()
		right_door_panel.name = "RightGlassDoor"
		var rbox := BoxMesh.new()
		rbox.size = Vector3(0.68, 1.42, 0.045)
		right_door_panel.mesh = rbox
		right_door_panel.position = Vector3(_right_closed_x, 0.74, 0.0)
		right_door_panel.material_override = glass_mat
		right_door_panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(right_door_panel)

	# 3D Proximity Area3D covering the welcome mat in front of the doorway
	if proximity_area == null:
		proximity_area = Area3D.new()
		proximity_area.name = "DoorProximityArea3D"
		proximity_area.monitoring = true
		proximity_area.monitorable = true
		var pcol := CollisionShape3D.new()
		var pbox := BoxShape3D.new()
		pbox.size = Vector3(2.2, 1.8, 1.8)
		pcol.shape = pbox
		pcol.position = Vector3(0.0, 0.9, 1.05)
		proximity_area.add_child(pcol)
		add_child(proximity_area)
	if not proximity_area.body_entered.is_connected(_on_proximity_body_entered):
		proximity_area.body_entered.connect(_on_proximity_body_entered)
	if not proximity_area.body_exited.is_connected(_on_proximity_body_exited):
		proximity_area.body_exited.connect(_on_proximity_body_exited)

	# 3D Warp Threshold Area3D inside the open doorway recess
	if warp_area == null:
		warp_area = Area3D.new()
		warp_area.name = "DoorWarpArea3D"
		warp_area.monitoring = true
		warp_area.monitorable = true
		var wcol := CollisionShape3D.new()
		var wbox := BoxShape3D.new()
		wbox.size = Vector3(1.25, 1.5, 0.55)
		wcol.shape = wbox
		wcol.position = Vector3(0.0, 0.75, 0.15)
		warp_area.add_child(wcol)
		add_child(warp_area)
	if not warp_area.body_entered.is_connected(_on_warp_body_entered):
		warp_area.body_entered.connect(_on_warp_body_entered)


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
		# Brightens warmly from subtle welcoming glow (0.55) to inviting sunlit amber (1.35) as doors slide open!
		interior_glow_mat.emission_energy_multiplier = lerpf(0.55, 1.35, open_ratio)


func trigger_warp_to_medbay(exterior_return_pos_2d: Vector2, perform_scene_change: bool = true) -> void:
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
	trigger_warp_to_medbay(exit_2d, true)
