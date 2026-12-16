class_name PlayerController25D
extends CharacterBody3D

## 2.5D BW2-style billboarded explorer controller supporting both Male (player_a)
## and Female (player_b) protagonists using the 4x4 walk cycle sheet format:
##   row 0 = down, row 1 = left, row 2 = right, row 3 = up
##   cols [0 = idle, 1 = stepA, 2 = idle, 3 = stepB]

@export_enum("player_a", "player_b") var protagonist_id: String = "player_a"
@export var walk_speed: float = 3.6
@export var sprint_speed: float = 5.6
@export var camera_node: DSCameraController
@onready var sprite: Sprite3D = $Sprite3D

var facing_dir: Vector2 = Vector2.DOWN
var _anim_t: float = 0.0
var _dir_row: int = 0

func _ready() -> void:
	if not is_in_group("player"):
		add_to_group("player")
	var saved_pid := str(GameState.flags.get("protagonist_id", ""))
	if saved_pid == "player_a" or saved_pid == "player_b":
		protagonist_id = saved_pid
	apply_protagonist_sprite(protagonist_id)
	var respawn_pos = GameState.consume_pending_respawn()
	if respawn_pos is Vector2:
		global_position = Vector3(respawn_pos.x, global_position.y, respawn_pos.y)

func apply_protagonist_sprite(pid: String) -> void:
	protagonist_id = pid
	if not sprite:
		return
	var walk_path := "res://assets/characters/main_characters/overworld/%s_walk.png" % pid
	if ResourceLoader.exists(walk_path):
		sprite.texture = load(walk_path)
		sprite.hframes = 4
		sprite.vframes = 4
		sprite.frame_coords = Vector2i(0, 0)
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sprite.pixel_size = 0.0085

func _physics_process(delta: float) -> void:
	var input_vec := Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_up", "move_down")
	)
	if input_vec.length() > 0.01:
		input_vec = input_vec.normalized()
		facing_dir = input_vec
		var spd := sprint_speed if Input.is_action_pressed("dodge") else walk_speed
		velocity.x = input_vec.x * spd
		velocity.z = input_vec.y * spd
		if absf(input_vec.x) > absf(input_vec.y):
			_dir_row = 1 if input_vec.x < 0.0 else 2
		else:
			_dir_row = 3 if input_vec.y < 0.0 else 0
		_anim_t += delta * (9.0 if spd > walk_speed else 6.5)
		if sprite and sprite.hframes == 4 and sprite.vframes == 4:
			sprite.frame_coords = Vector2i(int(floor(_anim_t)) % 4, _dir_row)
	else:
		velocity.x = move_toward(velocity.x, 0.0, walk_speed)
		velocity.z = move_toward(velocity.z, 0.0, walk_speed)
		if sprite and sprite.hframes == 4 and sprite.vframes == 4:
			sprite.frame_coords = Vector2i(0, _dir_row)

	move_and_slide()

	# Fossil-Arch Suspension Bridge dynamic BW2 camera sweep zone
	if camera_node:
		if global_position.x >= 6.0 and global_position.x <= 16.0:
			camera_node.set_camera_zone(19.0, -20.0, 7.4)
		else:
			camera_node.reset_camera_zone()
