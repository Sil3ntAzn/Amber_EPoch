class_name DSCameraController
extends Camera3D

## Pokemon Black 2 & White 2 style angled 2.5D camera with dynamic zone sweeps
## (e.g., dropping low and rotating when crossing the Fossil-Arch Vine Bridge).

@export var target_path: NodePath
@export var default_pitch_deg: float = 38.0
@export var default_distance: float = 9.2
@export var default_yaw_deg: float = 0.0
@export var smooth_speed: float = 4.5

var _target: Node3D
var _goal_pitch_deg: float
var _goal_yaw_deg: float
var _goal_distance: float

func _ready() -> void:
	_goal_pitch_deg = default_pitch_deg
	_goal_yaw_deg = default_yaw_deg
	_goal_distance = default_distance
	if target_path != NodePath():
		_target = get_node_or_null(target_path)

func set_camera_zone(pitch_deg: float, yaw_deg: float, distance: float) -> void:
	_goal_pitch_deg = pitch_deg
	_goal_yaw_deg = yaw_deg
	_goal_distance = distance

func reset_camera_zone() -> void:
	_goal_pitch_deg = default_pitch_deg
	_goal_yaw_deg = default_yaw_deg
	_goal_distance = default_distance

func _physics_process(delta: float) -> void:
	if _target == null:
		return
	var pitch := deg_to_rad(_goal_pitch_deg)
	var yaw := deg_to_rad(_goal_yaw_deg)
	var horiz := cos(pitch) * _goal_distance
	var offset := Vector3(sin(yaw) * horiz, sin(pitch) * _goal_distance, cos(yaw) * horiz)
	var desired_pos := _target.global_position + Vector3(0.0, 0.6, 0.0) + offset
	global_position = global_position.lerp(desired_pos, clampf(delta * smooth_speed, 0.0, 1.0))
	look_at(_target.global_position + Vector3(0.0, 0.6, 0.0), Vector3.UP)
