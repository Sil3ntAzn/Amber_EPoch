class_name ShinyAmbreeEncounter
extends Area2D

## Early-Game Guaranteed-Shiny Static Ambree Side-Quest Encounter ("The Gilded Kit")
## (res://scripts/world/mechanics/ShinyAmbreeEncounter.gd).
## - Hidden until `quest_start_flag` is set (updates live via GameState.story_flag_changed).
## - Renders Ambree's nearest-neighbor Shiny sprite with a 0.22s blinking #FFE14D 4-point star.
## - Launches a Lv. 7 guaranteed-Shiny Adaptability Ambree with 2.0x early-game catch boost,
##   and hides permanently once `capture_flag` is set via ArenaBattleScene's `flag_on_capture`.

signal shiny_ambree_started(payload: Dictionary)

@export var encounter_level: int = 7
@export var require_quest_started: bool = true
@export var quest_start_flag: String = "quest_shiny_ambree_started"
@export var capture_flag: String = "shiny_ambree_caught"

var _player_in_range: bool = false
var _player_ref: Node = null
var _encounter_active: bool = false
var _sparkle_timer: float = 0.0
var _sparkle_star: Sprite2D = null
var _ambree_sprite: Sprite2D = null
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
		shp.size = Vector2(24, 22)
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
	_build_overworld_sprite()
	_build_sparkle_star()
	_refresh_visibility()


func _exit_tree() -> void:
	if GameState != null and GameState.has_signal("story_flag_changed"):
		if GameState.story_flag_changed.is_connected(_on_story_flag_changed):
			GameState.story_flag_changed.disconnect(_on_story_flag_changed)


func _on_story_flag_changed(flag_key: String, _val: Variant) -> void:
	if flag_key == quest_start_flag or flag_key == capture_flag:
		_refresh_visibility()


func _process(delta: float) -> void:
	if not visible or _sparkle_star == null:
		return
	_sparkle_timer += delta
	if _sparkle_timer >= 0.22:
		_sparkle_timer = 0.0
		_sparkle_star.visible = not _sparkle_star.visible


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
	await _trigger_encounter()


func _trigger_encounter() -> void:
	if _is_caught() or _encounter_active:
		return

	_encounter_active = true
	if is_instance_valid(_player_ref) and _player_ref.has_method("set_movement_locked"):
		_player_ref.call("set_movement_locked", true)
	if AudioManager != null:
		AudioManager.play_shiny_chime(0.45)
	if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
		HUDToastManager.show_toast("✦ A shimmering Shiny Ambree chirps curiously!")

	await get_tree().create_timer(0.4).timeout

	var ret_path := get_tree().current_scene.scene_file_path if (is_inside_tree() and get_tree().current_scene != null) else ""
	var payload := {
		"species_id": "ambree",
		"level": encounter_level,
		"ability": "adaptability",
		"is_static": true,
		"is_shiny": true, # Guaranteed Shiny
		"catch_rate_multiplier": 2.0, # Friendly early-game capture
		"flag_on_capture": capture_flag,
		"return_scene_path": ret_path,
		"habitat_id": GameState.current_habitat_id if GameState != null else "triassic_basin",
		"source": "side_quest_gilded_kit",
	}

	shiny_ambree_started.emit(payload)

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
	_refresh_visibility()


func _is_caught() -> bool:
	return GameState != null and GameState.has_method("has_flag") and GameState.has_flag(capture_flag)


func _refresh_visibility() -> void:
	if _is_caught():
		visible = false
		monitoring = false
		return

	var unlocked := not require_quest_started or (
		GameState != null and GameState.has_method("has_flag") and GameState.has_flag(quest_start_flag)
	)
	visible = unlocked
	monitoring = unlocked


func _build_overworld_sprite() -> void:
	if is_instance_valid(_ambree_sprite):
		return
	var tex := BW2SpriteAtlas.get_species_texture("ambree")
	if tex == null:
		return
	_ambree_sprite = Sprite2D.new()
	_ambree_sprite.name = "ShinyAmbreeSprite"
	_ambree_sprite.texture = tex
	_ambree_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ambree_sprite.scale = Vector2(0.28, 0.28)
	_ambree_sprite.position = Vector2(0, -4)
	_ambree_sprite.modulate = Color("#D6E0FA") # Crisp Silver-Frost & Pale Amber shiny hue
	add_child(_ambree_sprite)


func _build_sparkle_star() -> void:
	if is_instance_valid(_sparkle_star):
		return
	_sparkle_star = Sprite2D.new()
	_sparkle_star.name = "ShinySparkleStar"
	_sparkle_star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sparkle_star.texture = MesozoicUIStyle.make_amber_spark4_icon(9)
	_sparkle_star.modulate = Color("#FFE14D", 0.95)
	_sparkle_star.position = Vector2(0, -14)
	add_child(_sparkle_star)
