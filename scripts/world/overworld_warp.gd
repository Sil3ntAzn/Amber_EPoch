class_name OverworldWarp
extends Area2D

## Door, route, and warp portal Area2D that fades to black via GameState's global
## transition layer, loads target_scene_path, and places OverworldPlayer (and follower)
## at the matching Marker2D spawn node.

signal warp_triggered(target_scene_path: String, target_spawn_id: String)

@export var target_scene_path: String = ""
@export var target_spawn_id: String = ""
@export var target_habitat_id: String = ""
@export var facing_direction: Vector2 = Vector2.ZERO
@export var require_interact: bool = false
@export var fade_duration: float = 0.18
@export var show_debug_rect: bool = false

var _is_warping: bool = false
var _spawn_grace_timer: float = 0.35


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position = position.round()
	for child in get_children():
		if child is CollisionShape2D:
			(child as CollisionShape2D).position = (child as CollisionShape2D).position.round()
	monitoring = true
	_spawn_grace_timer = 0.35
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _spawn_grace_timer > 0.0:
		_spawn_grace_timer = maxf(0.0, _spawn_grace_timer - delta)


func _draw() -> void:
	if not show_debug_rect:
		return
	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	var sz := Vector2(28.0, 20.0)
	if col != null and col.shape is RectangleShape2D:
		sz = (col.shape as RectangleShape2D).size
	var half := sz * 0.5
	draw_rect(Rect2(-half, sz), Color(0.0, 0.90, 1.0, 0.16), true)
	draw_rect(Rect2(-half, sz), Color(1.0, 0.72, 0.18, 0.72), false, 1.0)


func _on_body_entered(body: Node) -> void:
	if require_interact or _is_warping or _spawn_grace_timer > 0.0:
		return
	if body is Node2D and body.is_in_group("player"):
		trigger_warp(body)


func interact(player: OverworldPlayer = null) -> void:
	if _is_warping:
		return
	trigger_warp(player)


func trigger_warp(player: Node = null) -> void:
	if _is_warping or target_scene_path.is_empty():
		return
	if GameState != null and GameState._is_transitioning:
		return
	_is_warping = true

	if is_instance_valid(player) and player.has_method("set_movement_locked"):
		player.call("set_movement_locked", true)

	if not target_habitat_id.is_empty():
		GameState.set_current_habitat(target_habitat_id)

	var is_route_gate_warp := target_scene_path.to_lower().contains("route_")
	if is_route_gate_warp and AudioManager != null and AudioManager.has_method("play_route_fanfare"):
		AudioManager.call("play_route_fanfare")
	else:
		BattleSFX.play_cue("confirm", self)
	warp_triggered.emit(target_scene_path, target_spawn_id)
	if ZoneManager != null:
		await ZoneManager.transition_to_zone(target_scene_path, target_spawn_id, facing_direction, target_habitat_id)
	else:
		await GameState.transition_to_scene(target_scene_path, target_spawn_id, fade_duration)
	_is_warping = false
	if is_instance_valid(player) and player.has_method("set_movement_locked"):
		player.call("set_movement_locked", false)


static func place_player_at_spawn(root: Node, player: Node2D, spawn_id: String) -> bool:
	if root == null or not is_instance_valid(player):
		return false
	var clean_id := spawn_id.strip_edges().to_lower()
	if clean_id.is_empty():
		return false

	if clean_id.begins_with("taxi/"):
		for building in root.find_children("*", "StaticBody2D", true, false):
			if building is OverworldBuilding and building.building_preset == "med_bay":
				player.global_position = building.get_exit_world_position().round()
				if player.has_method("set_facing"):
					player.call("set_facing", Vector2.UP)
				if player.has_method("snap_follower_to_player"):
					player.call("snap_follower_to_player")
				return true
		clean_id = clean_id.trim_prefix("taxi/")
	var marker := _find_spawn_marker(root, clean_id)
	if marker == null:
		return false

	player.global_position = marker.global_position.round()
	if marker.has_meta("facing_dir"):
		var f_val: Variant = marker.get_meta("facing_dir")
		if f_val is Vector2 and player.has_method("set_facing"):
			player.call("set_facing", f_val)
		elif f_val is Vector2 and "facing_dir" in player:
			player.set("facing_dir", f_val)
	if player.has_method("snap_follower_to_player"):
		player.call("snap_follower_to_player")
	return true


static func _find_spawn_marker(node: Node, target_id_lower: String) -> Marker2D:
	if node is Marker2D:
		var m := node as Marker2D
		if m.name.to_lower() == target_id_lower:
			return m
		if m.has_meta("spawn_id") and str(m.get_meta("spawn_id")).strip_edges().to_lower() == target_id_lower:
			return m
	for child in node.get_children():
		var found := _find_spawn_marker(child, target_id_lower)
		if found != null:
			return found
	return null
