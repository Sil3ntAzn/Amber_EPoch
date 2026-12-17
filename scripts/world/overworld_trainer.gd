class_name OverworldTrainer
extends CharacterBody2D

## Overworld Trainer with RayCast2D sight-line detection, '!' alert callout,
## walk-up challenge sequence, persistent defeat tracking in GameState.defeated_trainers,
## optional rematch support, and Apex Trial integration.

signal sight_triggered(player: OverworldPlayer)
signal challenge_started(trainer_id: String, battle_context: Dictionary)
signal dialogue_requested(speaker_name: String, lines: Array[String])

@export var trainer_id: String = ""
@export var display_name: String = "Scout"
@export var sight_range_px: float = 96.0
@export var facing_dir: Vector2 = Vector2.DOWN
@export var walk_speed: float = 72.0
@export var stop_distance_px: float = 28.0
@export var party_roster: Array[Dictionary] = []
@export var prize_money: int = 400
@export var can_rematch: bool = false
@export var is_apex_trial: bool = false
@export var apex_trial_id: String = ""
@export var is_doubles_battle: bool = false
@export var intro_lines: Array[String] = ["Our eyes met! Let's battle!"]
@export var defeated_lines: Array[String] = ["That was a great battle!"]
@export var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true
@export var callout_font: Font

var _sight_ray: RayCast2D = null
var _char_sprite: BW2CharacterSprite = null
var _is_challenging: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("overworld_trainers"):
		add_to_group("overworld_trainers")
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var shape := RectangleShape2D.new()
		shape.size = Vector2(14.0, 12.0)
		col.shape = shape
		add_child(col)
	if get_node_or_null("Sprite2D") == null:
		_char_sprite = BW2CharacterSprite.new()
		_char_sprite.name = "TrainerCharacterSprite"
		_char_sprite.target_height_px = 28.0
		add_child(_char_sprite)
		_char_sprite.set_character_role("%s %s" % [display_name, trainer_id])
		_char_sprite.set_facing_dir(facing_dir)
	_ensure_sight_ray()
	queue_redraw()


func _draw() -> void:
	# Crisp Gen 5 character sprite is rendered by BW2CharacterSprite; fallback only if sheet missing
	if get_node_or_null("Sprite2D") != null or (is_instance_valid(_char_sprite) and _char_sprite.has_valid_sheet()):
		return
	var defeated := is_defeated()
	var coat := Color(0.42, 0.46, 0.54) if defeated else Color(0.78, 0.24, 0.28)
	var trim := Color(0.62, 0.68, 0.76) if defeated else Color(1.0, 0.72, 0.22)
	draw_circle(Vector2(0.0, 5.0), 6.0, Color(0.0, 0.0, 0.0, 0.34))
	draw_rect(Rect2(-5.0, -9.0, 10.0, 12.0), coat, true)
	draw_rect(Rect2(-5.0, -4.0, 10.0, 2.0), trim, true)
	draw_rect(Rect2(-4.0, -16.0, 8.0, 7.0), Color(0.95, 0.80, 0.66), true)
	draw_rect(Rect2(-5.0, -18.0, 10.0, 3.0), trim, true)
	if not defeated:
		draw_circle(Vector2(0.0, -22.0), 2.0, Color(1.0, 0.82, 0.22, 0.85))


func _ensure_sight_ray() -> void:
	if is_instance_valid(_sight_ray):
		_update_sight_ray()
		return
	_sight_ray = RayCast2D.new()
	_sight_ray.name = "SightRay"
	_sight_ray.enabled = true
	_sight_ray.collide_with_bodies = true
	_sight_ray.collide_with_areas = false
	add_child(_sight_ray)
	_update_sight_ray()


func _update_sight_ray() -> void:
	if not is_instance_valid(_sight_ray):
		return
	var dir := facing_dir.normalized() if facing_dir.length_squared() > 0.01 else Vector2.DOWN
	_sight_ray.target_position = dir * maxf(8.0, sight_range_px)


func is_defeated() -> bool:
	return GameState.is_trainer_defeated(trainer_id)


func _physics_process(_delta: float) -> void:
	if _is_challenging or is_defeated():
		return
	_update_sight_ray()
	if not is_instance_valid(_sight_ray):
		return
	_sight_ray.force_raycast_update()
	if not _sight_ray.is_colliding():
		return
	var collider: Object = _sight_ray.get_collider()
	if collider is OverworldPlayer:
		var player := collider as OverworldPlayer
		if not player.movement_locked:
			trigger_sight_challenge(player)


func interact(player: OverworldPlayer = null) -> void:
	if _is_challenging:
		return
	if is_instance_valid(player):
		var to_player := global_position.direction_to(player.global_position)
		if to_player.length_squared() > 0.01:
			facing_dir = to_player.normalized()
			if is_instance_valid(_char_sprite):
				_char_sprite.set_facing_dir(facing_dir)
			_update_sight_ray()

	if is_defeated() and not can_rematch:
		dialogue_requested.emit(display_name, defeated_lines)
		_spawn_callout(defeated_lines[0] if not defeated_lines.is_empty() else "Good battle!", Color(0.84, 0.90, 0.98))
		return

	_start_challenge_sequence(player, false)


func trigger_sight_challenge(player: OverworldPlayer) -> void:
	if _is_challenging or is_defeated():
		return
	sight_triggered.emit(player)
	_start_challenge_sequence(player, true)


func _start_challenge_sequence(player: OverworldPlayer, walk_up: bool) -> void:
	_is_challenging = true
	if is_instance_valid(player):
		player.set_movement_locked(true)

	if walk_up:
		_spawn_callout("!", Color(1.0, 0.30, 0.25))
		if AudioManager != null:
			AudioManager.trigger_trainer_sight()
		else:
			BattleSFX.play_cue("confirm", self)

		if is_instance_valid(player) and is_inside_tree():
			var dist := global_position.distance_to(player.global_position)
			if dist > stop_distance_px:
				var dir := global_position.direction_to(player.global_position)
				var dest := player.global_position - dir * stop_distance_px
				var travel_time := clampf(global_position.distance_to(dest) / maxf(24.0, walk_speed), 0.12, 1.2)
				var walk_tween := create_tween()
				walk_tween.tween_property(self, "global_position", dest, travel_time)
				await walk_tween.finished

	dialogue_requested.emit(display_name, intro_lines)
	if not intro_lines.is_empty():
		_spawn_callout(intro_lines[0], Color(1.0, 0.92, 0.48))

	var context: Dictionary = {
		"mode": "trainer",
		"trainer_id": trainer_id,
		"trainer_name": display_name,
		"party_roster": build_battle_roster(),
		"prize_money": prize_money,
		"is_apex_trial": is_apex_trial,
		"trial_id": apex_trial_id,
		"is_doubles": is_doubles_battle,
		"battle_format": "doubles_2v2" if is_doubles_battle else "singles_1v1",
		"habitat_id": GameState.current_habitat_id,
		"weather": GameState.current_overworld_weather,
	}
	challenge_started.emit(trainer_id, context)

	if auto_launch_battle and not battle_scene_path.is_empty():
		await GameState.launch_battle(context, player, battle_scene_path)
	else:
		if is_instance_valid(player):
			player.set_movement_locked(false)

	_is_challenging = false


func build_battle_roster() -> Array[Dictionary]:
	var built: Array[Dictionary] = []
	if party_roster.is_empty():
		var fallback := GameState.create_creature("cycylo", 5)
		fallback["moves"] = GameState.get_default_moves_for_level("cycylo", 5)
		built.append(fallback)
		return built

	for raw_entry in party_roster:
		var sp_id := str(raw_entry.get("species_id", "cycylo")).strip_edges().to_lower()
		var lv := clampi(int(raw_entry.get("level", 5)), 1, GameState.MAX_LEVEL)
		var nat := str(raw_entry.get("nature", ""))
		var mon := GameState.create_creature(sp_id, lv, nat)
		var custom_moves: Variant = raw_entry.get("moves", [])
		if custom_moves is Array and not (custom_moves as Array).is_empty():
			mon["moves"] = (custom_moves as Array).duplicate()
		else:
			mon["moves"] = GameState.get_default_moves_for_level(sp_id, lv)
		if raw_entry.has("held_item"):
			mon["held_item"] = str(raw_entry["held_item"])
		if raw_entry.has("ability"):
			mon["ability"] = str(raw_entry["ability"])
		if raw_entry.has("is_shiny"):
			mon["is_shiny"] = bool(raw_entry["is_shiny"])
		built.append(mon)
	return built


func mark_defeated(auto_save: bool = true) -> void:
	GameState.mark_trainer_defeated(trainer_id, false)
	if is_apex_trial and not apex_trial_id.is_empty():
		GameState.complete_apex_trial(apex_trial_id, false)
	if auto_save:
		GameState.save_game()


func _spawn_callout(text: String, color: Color) -> void:
	if not is_inside_tree():
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(-72, -34)
	lbl.custom_minimum_size = Vector2(144, 0)
	lbl.z_index = 40
	lbl.add_theme_font_size_override("font_size", 9 if text == "!" else 7)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.07))
	lbl.add_theme_constant_override("outline_size", 2)
	if callout_font != null:
		lbl.add_theme_font_override("font", callout_font)
	add_child(lbl)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "position:y", lbl.position.y - 18.0, 0.85)
	tween.tween_property(lbl, "modulate:a", 0.0, 0.85)
	tween.chain().tween_callback(lbl.queue_free)
