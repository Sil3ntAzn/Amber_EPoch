class_name ChonkEncounter
extends Area2D

## Static Overworld Gag Prototype Encounter for Chonk 2.0 (`chonk_2_0`).
## - Performs slow, heavy "chonky breathing" squash-and-stretch (`sin(t * 2.2) * 0.06`).
## - Poking Chonk 2.0 triggers a toast, 0.55s ominous jiggle pause, shiny roll (+1 bonus roll),
##   and launches a Lv. 25 Thick Fat static encounter that persists via `capture_flag`.

signal chonk_encounter_started(payload: Dictionary)

@export var encounter_level: int = 25
@export var capture_flag: String = "chonk_2_0_caught"
@export var sprite_node_path: NodePath

var _player_in_range: bool = false
var _player_ref: Node = null
var _encounter_active: bool = false
var _squish_time: float = 0.0
var _sprite: Node2D = null
var _last_interact_msec: int = -1000


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position = position.round()
	for child in get_children():
		if child is CollisionShape2D:
			(child as CollisionShape2D).position = (child as CollisionShape2D).position.round()
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var shp := RectangleShape2D.new()
		shp.size = Vector2(30, 26)
		col.shape = shp
		add_child(col)
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	if GameState != null and GameState.has_signal("story_flag_changed"):
		if not GameState.story_flag_changed.is_connected(_on_story_flag_changed):
			GameState.story_flag_changed.connect(_on_story_flag_changed)
	if not sprite_node_path.is_empty():
		_sprite = get_node_or_null(sprite_node_path) as Node2D
	if _sprite == null:
		_sprite = _build_default_chonk_visual()
	_refresh_state()


func _exit_tree() -> void:
	if GameState != null and GameState.has_signal("story_flag_changed"):
		if GameState.story_flag_changed.is_connected(_on_story_flag_changed):
			GameState.story_flag_changed.disconnect(_on_story_flag_changed)


func _on_story_flag_changed(flag_key: String, _val: Variant) -> void:
	if flag_key == capture_flag:
		_refresh_state()


func _process(delta: float) -> void:
	if not visible or _sprite == null:
		return
	# Slow, heavy "chonky breathing" squish
	_squish_time += delta * 2.2
	var s := sin(_squish_time) * 0.06
	_sprite.scale = Vector2(1.0 + s, 1.0 - s)


func get_current_squish() -> float:
	return sin(_squish_time) * 0.06


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") or body.name == "OverworldPlayer":
		_player_in_range = true
		_player_ref = body


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player") or body.name == "OverworldPlayer":
		_player_in_range = false
		if _player_ref == body:
			_player_ref = null


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _player_in_range or _encounter_active:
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
		interact(_player_ref)


func interact(actor: Node = null) -> void:
	if not visible or _encounter_active:
		return
	if actor != null and Time.get_ticks_msec() - _last_interact_msec < 160:
		return
	_last_interact_msec = Time.get_ticks_msec()
	if is_instance_valid(actor):
		_player_ref = actor
	await _poke_chonk()


func _poke_chonk() -> void:
	if _is_caught() or _encounter_active:
		return

	_encounter_active = true
	if is_instance_valid(_player_ref) and _player_ref.has_method("set_movement_locked"):
		_player_ref.call("set_movement_locked", true)
	if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
		HUDToastManager.show_toast("You poked Chonk 2.0. It jiggled ominously... and woke up!")

	await get_tree().create_timer(0.55).timeout

	# Authentic Pokemon shiny chance (1/4096 base, 3/4096 with Shiny Charm).
	var shiny: bool = GameState.roll_shiny_odds(0, true, GameState.SHINY_BASE_ODDS) if GameState != null else ((randi() % 4096) == 0)

	var ret_path := get_tree().current_scene.scene_file_path if (is_inside_tree() and get_tree().current_scene != null) else ""
	var payload := {
		"species_id": "chonk_2_0",
		"level": encounter_level,
		"ability": "gluttony",
		"held_item": "sweet_strawberry",
		"signature_item": "sweet_strawberry",
		"is_static": true,
		"is_shiny": shiny,
		"flag_on_capture": capture_flag,
		"return_scene_path": ret_path,
		"habitat_id": GameState.current_habitat_id if GameState != null else "triassic_basin",
		"source": "gag_chonk_2_0",
	}

	chonk_encounter_started.emit(payload)

	var scene := get_tree().current_scene if get_tree() != null else null
	if scene != null and scene.has_method("start_battle"):
		scene.call("start_battle", payload)
	elif ZoneManager != null and ZoneManager.has_method("start_battle"):
		ZoneManager.start_battle(payload, _player_ref)
	elif GameState != null and GameState.has_method("launch_battle"):
		GameState.launch_battle(payload, _player_ref)

	if is_instance_valid(_player_ref) and _player_ref.has_method("set_movement_locked"):
		_player_ref.call("set_movement_locked", false)
	_encounter_active = false
	_refresh_state()


func _is_caught() -> bool:
	return GameState != null and GameState.has_method("has_flag") and GameState.has_flag(capture_flag)


func _refresh_state() -> void:
	var alive := not _is_caught()
	visible = alive
	monitoring = alive


func _build_default_chonk_visual() -> Node2D:
	var existing := get_node_or_null("ChonkPivot") as Node2D
	if existing != null:
		return existing

	var sh_img := Image.create(28, 10, false, Image.FORMAT_RGBA8)
	sh_img.fill(Color(0, 0, 0, 0))
	for sy in range(10):
		for sx in range(28):
			var nx := (float(sx) - 13.5) / 13.0
			var ny := (float(sy) - 4.5) / 4.2
			if nx * nx + ny * ny <= 1.0:
				sh_img.set_pixel(sx, sy, Color(0.06, 0.05, 0.08, 0.42))
	var shadow := Sprite2D.new()
	shadow.name = "GroundShadow"
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shadow.position = Vector2(0, 8)
	shadow.texture = ImageTexture.create_from_image(sh_img)
	add_child(shadow)

	var pivot := Node2D.new()
	pivot.name = "ChonkPivot"
	pivot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pivot.position = Vector2(0, 8)
	add_child(pivot)

	var sp := Sprite2D.new()
	sp.name = "ChonkSprite"
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.texture = BW2SpriteAtlas.get_species_texture("chonk_2_0")
	sp.scale = Vector2(0.38, 0.38)
	sp.position = Vector2(0, -14)
	pivot.add_child(sp)
	return pivot
