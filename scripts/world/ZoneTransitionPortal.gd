class_name ZoneTransitionPortal
extends Area2D

## Seamless Overworld Area Transition Portal (res://scripts/world/ZoneTransitionPortal.gd).
## - Supports touch-to-transition (`require_interact = false`) or [E] / ui_accept proximity
##   entry (`require_interact = true`).
## - Supports optional display_name, habitat_subtitle, target_zone_id, and destination_bgm_path overrides.
## - Enforces TEXTURE_FILTER_NEAREST and integer pixel snapping on position & collision shapes.

signal portal_triggered(target_scene_path: String, target_spawn_id: String, facing_direction: Vector2)

@export_file("*.tscn") var target_scene_path: String = ""
@export var target_zone_id: String = ""
@export var target_spawn_id: String = "entry_default"
@export var zone_display_name: String = ""
@export var habitat_subtitle: String = ""
@export var facing_direction: Vector2 = Vector2.DOWN
@export var require_interact: bool = false
@export_file("*.ogg", "*.mp3", "*.wav") var destination_bgm_path: String = ""
@export var target_habitat_id: String = ""
@export var show_debug_rect: bool = false

var _player_in_range: bool = false
var _player_ref: Node = null
var _is_transitioning: bool = false
var _spawn_grace_timer: float = 0.35


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position = position.round()
	for child in get_children():
		if child is CollisionShape2D:
			(child as CollisionShape2D).position = (child as CollisionShape2D).position.round()
	monitoring = true
	_spawn_grace_timer = 0.35
	if not is_in_group("zone_transition_portals"):
		add_to_group("zone_transition_portals")
	if require_interact and not is_in_group("interactables"):
		add_to_group("interactables")
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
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
	var half := (sz * 0.5).round()
	draw_rect(Rect2(-half, sz), Color(0.18, 0.88, 1.0, 0.16), true)
	draw_rect(Rect2(-half, sz), Color("#FFBE3B"), false, 1.0)


func _on_body_entered(body: Node) -> void:
	if not _is_player(body):
		return
	_player_in_range = true
	_player_ref = body
	if not require_interact and _spawn_grace_timer <= 0.0 and not _is_transitioning:
		_trigger_transition(body)


func _on_body_exited(body: Node) -> void:
	if _is_player(body):
		_player_in_range = false
		if _player_ref == body:
			_player_ref = null


func _unhandled_input(event: InputEvent) -> void:
	if not require_interact or not _player_in_range or _is_transitioning:
		return
	if GameState != null and GameState.is_pause_menu_open:
		return
	if MesozoicUIStyle.is_any_dialogue_open() or MesozoicUIStyle.get_active_modal_count() > 0:
		return
	if is_instance_valid(_player_ref) and _player_ref.has_method("is_input_locked") and bool(_player_ref.call("is_input_locked")):
		return
	var pressed_interact := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if not pressed_interact and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		pressed_interact = true
	if pressed_interact:
		get_viewport().set_input_as_handled()
		_trigger_transition(_player_ref)


func interact(player: OverworldPlayer = null) -> void:
	if _is_transitioning:
		return
	_trigger_transition(player)


func trigger_transition(player: Node = null) -> void:
	await _trigger_transition(player)


func _trigger_transition(player: Node = null) -> void:
	if target_scene_path.strip_edges().is_empty():
		push_warning("[ZoneTransitionPortal] Missing target_scene_path on %s" % name)
		return
	if _is_transitioning:
		return
	if ZoneManager != null and ZoneManager.is_transitioning:
		return
	if GameState != null and GameState._is_transitioning:
		return

	_is_transitioning = true
	var actor := player if is_instance_valid(player) else _player_ref
	if is_instance_valid(actor):
		if actor.has_method("set_input_locked"):
			actor.call("set_input_locked", true)
		elif actor.has_method("set_movement_locked"):
			actor.call("set_movement_locked", true)

	portal_triggered.emit(target_scene_path, target_spawn_id, facing_direction)

	if ZoneManager != null:
		await ZoneManager.transition_to_zone({
			"scene_path": target_scene_path,
			"zone_id": target_zone_id,
			"spawn_id": target_spawn_id,
			"display_name": zone_display_name,
			"habitat_subtitle": habitat_subtitle,
			"facing": facing_direction,
			"bgm_path": destination_bgm_path,
			"habitat_id": target_habitat_id,
		})
	else:
		await GameState.transition_to_scene(target_scene_path, target_spawn_id, 0.18)

	_is_transitioning = false
	if is_instance_valid(actor):
		if actor.has_method("set_input_locked"):
			actor.call("set_input_locked", false)
		elif actor.has_method("set_movement_locked"):
			actor.call("set_movement_locked", false)


func _is_player(body: Node) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "OverworldPlayer")


static func find_spawn_marker(root: Node, spawn_id: String) -> Marker2D:
	if root == null:
		return null
	var clean_id := spawn_id.strip_edges().to_lower()
	if clean_id.is_empty():
		return null
	return OverworldWarp._find_spawn_marker(root, clean_id)
