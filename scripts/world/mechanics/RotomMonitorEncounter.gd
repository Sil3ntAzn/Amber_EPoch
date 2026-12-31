class_name RotomMonitorEncounter
extends Area2D

## Gen 4/5 Old Chateau-style Preservation Society CRT Monitor Static Rotom Encounter
## (res://scripts/world/mechanics/RotomMonitorEncounter.gd).
## - Crisp 0.14s stepped #63E2FF static flicker while uncaught.
## - Grants +1 bonus shiny roll and persists capture via `capture_flag` (via BattleArena flag_on_capture).
## - Enforces TEXTURE_FILTER_NEAREST and integer-snapped positioning.

signal rotom_encounter_started(payload: Dictionary)

@export var encounter_level: int = 32
@export var bonus_shiny_rolls: int = 1
@export var capture_flag: String = "rotom_outpost_caught"
@export var monitor_screen_rect: Rect2 = Rect2(-6, -5, 12, 8)

var _player_in_range: bool = false
var _player_ref: Node = null
var _encounter_active: bool = false
var _flicker_timer: float = 0.0
var _screen_glow: Polygon2D = null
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
	_build_screen_glow()
	_refresh_monitor_state()
	queue_redraw()


func _process(delta: float) -> void:
	if _screen_glow == null or not _screen_glow.visible:
		return
	# Crisp Gen 5 stepped static flicker
	_flicker_timer += delta
	if _flicker_timer >= 0.14:
		_flicker_timer = 0.0
		_screen_glow.color = Color("#63E2FF", randf_range(0.45, 0.95))


func _draw() -> void:
	# Nearest-neighbor Preservation Society CRT console casing behind the flickering screen glow
	draw_rect(Rect2(-10, -9, 20, 18), Color("#1A1922"), true)
	draw_rect(Rect2(-10, -9, 20, 18), Color("#A67C46"), false, 1.0)
	draw_rect(Rect2(-8, -7, 16, 12), Color("#0C0E14"), true)
	draw_rect(Rect2(-6, 5, 12, 3), Color("#2C2E3A"), true)
	# Small red/amber power LED
	var led_col := Color("#3E3B42") if _is_already_caught() else Color("#E63946")
	draw_rect(Rect2(6, 5, 2, 2), led_col, true)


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
	if not _player_in_range or _encounter_active:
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
	if actor != null and Time.get_ticks_msec() - _last_interact_msec < 160:
		return
	_last_interact_msec = Time.get_ticks_msec()
	if is_instance_valid(actor):
		_player_ref = actor
	await _interact_monitor()


func _interact_monitor() -> void:
	if _encounter_active:
		return
	if _is_already_caught():
		if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
			HUDToastManager.show_toast("The Preservation Society monitor is dead silent.")
		if is_instance_valid(_player_ref) and DisplayServer.get_name() != "headless" and is_inside_tree():
			ClassicHomagePayloads.show_dialogue_lines(self, "SOCIETY MONITOR", PackedStringArray(["The Preservation Society monitor is dead silent."]))
		return

	_encounter_active = true
	if is_instance_valid(_player_ref) and _player_ref.has_method("set_movement_locked"):
		_player_ref.call("set_movement_locked", true)
	if AudioManager != null:
		AudioManager.play_sfx("glitch")
		AudioManager.play_cry(479)
	if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
		HUDToastManager.show_toast("BZZT—! Something surged out of the static!")

	# Brief dramatic pause so the static cue lands before battle transition
	await get_tree().create_timer(0.45).timeout

	var shiny: bool = (
		GameState.roll_is_shiny(bonus_shiny_rolls)
		if (GameState != null and GameState.has_method("roll_is_shiny"))
		else false
	)

	var ret_path := get_tree().current_scene.scene_file_path if (is_inside_tree() and get_tree().current_scene != null) else ""
	var payload := {
		"species_id": "rotom",
		"national_dex_id": 479,
		"level": encounter_level,
		"is_static": true,
		"is_shiny": shiny,
		"flag_on_capture": capture_flag,
		"return_scene_path": ret_path,
		"habitat_id": GameState.current_habitat_id if GameState != null else "amberlink_hub",
		"source": "talon_outpost_monitor",
	}

	rotom_encounter_started.emit(payload)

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
	_refresh_monitor_state()


func _is_already_caught() -> bool:
	if GameState != null and GameState.has_method("has_flag") and GameState.has_flag(capture_flag):
		return true
	return false


func _refresh_monitor_state() -> void:
	if is_instance_valid(_screen_glow):
		_screen_glow.visible = not _is_already_caught()
	queue_redraw()


func _build_screen_glow() -> void:
	if is_instance_valid(_screen_glow):
		return
	_screen_glow = Polygon2D.new()
	_screen_glow.name = "MonitorScreenGlow"
	_screen_glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var r := monitor_screen_rect
	_screen_glow.polygon = PackedVector2Array([
		r.position,
		Vector2(r.end.x, r.position.y),
		r.end,
		Vector2(r.position.x, r.end.y),
	])
	_screen_glow.color = Color("#63E2FF", 0.75)
	add_child(_screen_glow)
