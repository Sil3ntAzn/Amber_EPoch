class_name AmbushItemBall
extends Area3D

## Reusable Overworld Ambush Item Ball (Foongus / Electrode classic homage).
## Renders a crisp Poké Ball Sprite3D (BILLBOARD_FIXED_Y, TEXTURE_FILTER_NEAREST) inside an Area3D.
## Auto-hides whenever `ambush_id` is in `GameState.ambush_balls_resolved`.

signal ambush_triggered(ambush_id: String, battle_payload: Dictionary)

@export var ambush_id: String = "r5_foongus"
@export var species_id: String = "foongus"
@export var level: int = 32
@export var habitat: String = "coastal_lagoon"
@export var return_scene_path: String = ""
@export var perform_scene_change: bool = true

var ball_sprite: Sprite3D = null
var _player_in_range: bool = false
var _triggered: bool = false
var _base_sprite_pos: Vector3 = Vector3.ZERO
var _last_toast: String = ""


func _ready() -> void:
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("ambush_item_balls"):
		add_to_group("ambush_item_balls")

	if get_node_or_null("CollisionShape3D") == null:
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var shp := SphereShape3D.new()
		shp.radius = 1.15
		col.shape = shp
		add_child(col)

	ball_sprite = get_node_or_null("BallSprite") as Sprite3D
	if ball_sprite == null:
		ball_sprite = Sprite3D.new()
		ball_sprite.name = "BallSprite"
		add_child(ball_sprite)
	if ball_sprite.texture == null:
		ball_sprite.texture = ClassicHomagePayloads.make_pokeball_sprite_tex()
	ball_sprite.set_meta("no_contact_shadow", true)
	ball_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	ball_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	ball_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	ball_sprite.shaded = false
	ball_sprite.pixel_size = 0.022 if (ball_sprite.texture != null and ball_sprite.texture.get_width() >= 24) else 0.036
	ball_sprite.position = Vector3(0.0, 0.34, 0.0)
	_base_sprite_pos = ball_sprite.position

	if get_node_or_null("BallContactShadow") == null:
		var sh_img := Image.create(16, 12, false, Image.FORMAT_RGBA8)
		sh_img.fill(Color(0, 0, 0, 0))
		for sy in range(12):
			for sx in range(16):
				var ddx := (float(sx) - 7.5) / 6.5
				var ddy := (float(sy) - 5.5) / 4.5
				var dd := ddx * ddx + ddy * ddy
				if dd <= 0.65:
					sh_img.set_pixel(sx, sy, Color(0.04, 0.03, 0.06, 0.48))
				elif dd <= 0.96:
					sh_img.set_pixel(sx, sy, Color(0.04, 0.03, 0.06, 0.22))
		var sh_sp := Sprite3D.new()
		sh_sp.name = "BallContactShadow"
		sh_sp.texture = ImageTexture.create_from_image(sh_img)
		sh_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sh_sp.axis = Vector3.AXIS_Y
		sh_sp.shaded = false
		sh_sp.pixel_size = 0.044
		sh_sp.position = Vector3(0.0, 0.025, 0.0)
		sh_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sh_sp)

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


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") or body.name == "OverworldPlayer":
		_player_in_range = true


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player") or body.name == "OverworldPlayer":
		_player_in_range = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _player_in_range or _triggered:
		return
	var pressed := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if not pressed and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_E:
			pressed = true
	if pressed:
		get_viewport().set_input_as_handled()
		interact()


func get_last_toast() -> String:
	return _last_toast


func interact(skip_delay: bool = false) -> Dictionary:
	if is_resolved() or _triggered:
		return {}
	_triggered = true

	var sp_clean := species_id.strip_edges().to_lower()
	var sp_data: Dictionary = GameState.get_species_data(sp_clean) if GameState != null else {}
	var disp_name := str(sp_data.get("display_name", sp_clean.capitalize()))

	# 1. Crisp stepped pixel shake on the Poké Ball Sprite3D
	if is_instance_valid(ball_sprite) and is_inside_tree() and not skip_delay:
		var tw := create_tween()
		tw.tween_property(ball_sprite, "position:x", _base_sprite_pos.x - 0.12, 0.05)
		tw.tween_property(ball_sprite, "position:x", _base_sprite_pos.x + 0.12, 0.05)
		tw.tween_property(ball_sprite, "position:x", _base_sprite_pos.x - 0.10, 0.05)
		tw.tween_property(ball_sprite, "position:x", _base_sprite_pos.x, 0.05)
		await tw.finished

	# 2. Play official species cry & show ambush toast
	ClassicHomagePayloads.play_official_cry(sp_clean)
	_last_toast = "Whoa! It's not an item—it's a wild %s!" % disp_name
	if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
		HUDToastManager.show_toast(_last_toast)

	var ret_path := return_scene_path
	if ret_path.is_empty() and is_inside_tree() and get_tree().current_scene != null:
		ret_path = get_tree().current_scene.scene_file_path
	var payload := ClassicHomagePayloads.build_ambush_ball_payload(ambush_id, sp_clean, level, habitat, ret_path)
	ambush_triggered.emit(ambush_id, payload)
	ClassicHomagePayloads.dispatch_battle(self, payload, perform_scene_change)
	_triggered = false
	return payload
