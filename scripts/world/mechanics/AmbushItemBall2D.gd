class_name AmbushItemBall2D
extends Area2D

## 2D OverworldZone2D anchor for AmbushItemBall (Foongus / Electrode).
## Automatically binds to a genuine 3D AmbushItemBall.tscn prop in HD2DOverworldStage
## and auto-hides whenever `ambush_id` is in `GameState.ambush_balls_resolved`.

signal ambush_triggered(ambush_id: String, battle_payload: Dictionary)

@export var ambush_id: String = "r5_foongus"
@export var species_id: String = "foongus"
@export var level: int = 32
@export var habitat: String = "coastal_lagoon"
@export var perform_scene_change: bool = true

var _player_in_range: bool = false
var _triggered: bool = false
var _sprite_2d: Sprite2D = null
var _linked_3d: AmbushItemBall = null
var _last_toast: String = ""
var _last_interact_msec: int = -1000


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position = position.round()
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("ambush_item_balls"):
		add_to_group("ambush_item_balls")

	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var shp := RectangleShape2D.new()
		shp.size = Vector2(22, 20)
		col.shape = shp
		add_child(col)

	_sprite_2d = Sprite2D.new()
	_sprite_2d.name = "PokeballSprite2D"
	_sprite_2d.texture = ClassicHomagePayloads.make_pokeball_sprite_tex()
	_sprite_2d.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite_2d)

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	if GameState != null and not GameState.homage_event_resolved.is_connected(_on_homage_resolved):
		GameState.homage_event_resolved.connect(_on_homage_resolved)

	refresh_resolved_state()


func _exit_tree() -> void:
	if GameState != null and GameState.homage_event_resolved.is_connected(_on_homage_resolved):
		GameState.homage_event_resolved.disconnect(_on_homage_resolved)


func link_3d_ball(ball_3d: AmbushItemBall) -> void:
	_linked_3d = ball_3d
	refresh_resolved_state()


func _on_homage_resolved(event_id: String, _outcome: String, _summary: Dictionary) -> void:
	if event_id == "ambush_item_ball":
		refresh_resolved_state()


func is_resolved() -> bool:
	return GameState != null and GameState.is_ambush_ball_resolved(ambush_id)


func refresh_resolved_state() -> void:
	var done := is_resolved()
	visible = not done
	monitoring = not done
	monitorable = not done
	if is_instance_valid(_linked_3d):
		_linked_3d.refresh_resolved_state()


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") or body.name == "OverworldPlayer":
		_player_in_range = true


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player") or body.name == "OverworldPlayer":
		_player_in_range = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _player_in_range or _triggered:
		return
	if MesozoicUIStyle != null and (MesozoicUIStyle.is_any_dialogue_open() or MesozoicUIStyle.get_active_modal_count() > 0):
		return
	var pressed := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if not pressed and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_E:
			pressed = true
	if pressed:
		if Time.get_ticks_msec() - _last_interact_msec < 200:
			return
		get_viewport().set_input_as_handled()
		interact()


func get_last_toast() -> String:
	return _last_toast


func interact(actor: Node = null, skip_delay: bool = false) -> Dictionary:
	if is_resolved() or _triggered:
		return {}
	if actor != null and Time.get_ticks_msec() - _last_interact_msec < 160:
		return {}
	_last_interact_msec = Time.get_ticks_msec()
	_triggered = true
	if is_instance_valid(actor) and actor.has_method("set_movement_locked"):
		actor.call("set_movement_locked", true)

	var sp_clean := species_id.strip_edges().to_lower()
	var sp_data: Dictionary = GameState.get_species_data(sp_clean) if GameState != null else {}
	var disp_name := str(sp_data.get("display_name", sp_clean.capitalize()))

	if is_instance_valid(_linked_3d) and is_instance_valid(_linked_3d.ball_sprite) and is_inside_tree() and not skip_delay:
		var bx := _linked_3d.ball_sprite.position.x
		var tw3 := create_tween()
		tw3.tween_property(_linked_3d.ball_sprite, "position:x", bx - 0.12, 0.05)
		tw3.tween_property(_linked_3d.ball_sprite, "position:x", bx + 0.12, 0.05)
		tw3.tween_property(_linked_3d.ball_sprite, "position:x", bx, 0.05)
		await tw3.finished
	elif is_instance_valid(_sprite_2d) and is_inside_tree() and not skip_delay:
		var tw2 := create_tween()
		tw2.tween_property(_sprite_2d, "position:x", -2.0, 0.05)
		tw2.tween_property(_sprite_2d, "position:x", 2.0, 0.05)
		tw2.tween_property(_sprite_2d, "position:x", 0.0, 0.05)
		await tw2.finished

	ClassicHomagePayloads.play_official_cry(sp_clean)
	_last_toast = "Whoa! It's not an item—it's a wild %s!" % disp_name
	if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
		HUDToastManager.show_toast(_last_toast)

	var ret_path := get_tree().current_scene.scene_file_path if (is_inside_tree() and get_tree().current_scene != null) else ""
	var payload := ClassicHomagePayloads.build_ambush_ball_payload(ambush_id, sp_clean, level, habitat, ret_path)
	ambush_triggered.emit(ambush_id, payload)
	ClassicHomagePayloads.dispatch_battle(self, payload, perform_scene_change)
	if is_instance_valid(actor) and actor.has_method("set_movement_locked"):
		actor.call("set_movement_locked", false)
	_triggered = false
	return payload
