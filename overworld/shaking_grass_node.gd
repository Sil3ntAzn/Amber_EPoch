class_name ShakingGrassNode
extends Area2D

## Gen 5 Pokémon Black 2 & White 2 Shaking Grass Phenomenon Tile.
## - Spawns periodically (every 20-30 steps, max 1 per route) inside a reachable tall-grass patch.
## - Vigorously shakes side-to-side, kicks up pixel-art grass blades, and plays a rhythmic
##   rustling-leaves spatial audio loop in HD2DOverworldStage so players can hunt it down.
## - Stepping in immediately launches a guaranteed Phenomenon Encounter (XP-pinata / rare pool,
##   >= 2 max IVs, 1/25 pre-Charm / 1/12 Charm Shiny roll, 1.5x+ EXP yield).
## - Automatically clears cleanly when entering a different battle or leaving the route.

signal phenomenon_triggered(node: ShakingGrassNode, encounter_data: Dictionary)
signal phenomenon_cleared(node: ShakingGrassNode)

@export var habitat_id: String = "cycad_trail"
@export var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true

var shake_time: float = 0.0
var is_active: bool = true
var rustle_audio_active: bool = false
var preview_encounter: Dictionary = {}
var _consumed: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	monitoring = true
	monitorable = false
	collision_layer = 0
	collision_mask = 1
	if not is_in_group("shaking_grass_phenomena"):
		add_to_group("shaking_grass_phenomena")
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var sh := RectangleShape2D.new()
		sh.size = Vector2(18.0, 18.0)
		col.shape = sh
		add_child(col)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	ensure_preview_encounter()


func ensure_preview_encounter(force_shiny: bool = false) -> Dictionary:
	if not preview_encounter.is_empty():
		return preview_encounter
	preview_encounter = HabitatEncounterTables.roll_shaking_grass_encounter(habitat_id, force_shiny)
	# Roll Hidden Ability (35%) and/or Rare Egg Move (40%) for high-value Paleodex Radar previews!
	if randf() < 0.35:
		preview_encounter["has_hidden_ability"] = true
		preview_encounter["hidden_ability_unlocked"] = true
	if randf() < 0.40 and GameState != null:
		var egg_mv := GameState.pick_rare_egg_move_for_species(str(preview_encounter.get("species_id", "audino")))
		preview_encounter["rare_egg_move"] = egg_mv
		var mv_arr: Array = (preview_encounter.get("moves", []) as Array).duplicate()
		if not mv_arr.has(egg_mv):
			if mv_arr.size() >= GameState.MAX_MOVES:
				mv_arr[mv_arr.size() - 1] = egg_mv
			else:
				mv_arr.append(egg_mv)
		preview_encounter["moves"] = mv_arr
	return preview_encounter


func get_radar_preview_data() -> Dictionary:
	var enc := ensure_preview_encounter()
	return {
		"species_id": str(enc.get("species_id", "audino")),
		"level": int(enc.get("level", 6)),
		"is_shiny": bool(enc.get("is_shiny", false)),
		"is_alpha": bool(enc.get("is_alpha", false)),
		"potential_stars": ShinyVisuals.compute_potential_stars(enc),
		"has_hidden_ability": bool(enc.get("has_hidden_ability", false)),
		"rare_egg_move": str(enc.get("rare_egg_move", "")),
		"source_type": "shaking_grass",
	}


func _process(delta: float) -> void:
	if not is_active or _consumed:
		return
	shake_time += delta
	queue_redraw()


func _draw() -> void:
	if not is_active or _consumed:
		return
	var sx := sin(shake_time * 30.0) * 2.5
	draw_rect(Rect2(-8.0 + sx, -6.0, 16.0, 12.0), Color(0.24, 0.78, 0.30, 0.92), true)
	draw_rect(Rect2(-6.0 - sx * 0.7, -9.0, 12.0, 7.0), Color(0.56, 0.94, 0.38, 0.96), true)


func _on_body_entered(body: Node) -> void:
	if _consumed or not is_active:
		return
	if body is Node2D and body.is_in_group("player"):
		if "movement_locked" in body and bool(body.get("movement_locked")):
			return
		trigger_phenomenon_encounter(body as Node2D)


func trigger_phenomenon_encounter(player_node: Node = null, force_shiny: bool = false, perform_scene_launch: bool = true) -> Dictionary:
	if _consumed or not is_active:
		return {}
	if GameState != null and GameState.party.is_empty():
		return {}
	_consumed = true
	is_active = false

	if is_instance_valid(player_node) and player_node.has_method("set_movement_locked"):
		player_node.call("set_movement_locked", true)

	var enc: Dictionary = ensure_preview_encounter(force_shiny).duplicate(true)
	if force_shiny:
		enc["is_shiny"] = true
	if AudioManager != null:
		AudioManager.play_world_sfx("shaking_grass_rustle")
		AudioManager.play_world_sfx("exclamation_alert")

	phenomenon_triggered.emit(self, enc)

	if perform_scene_launch and auto_launch_battle and not battle_scene_path.is_empty() and GameState != null:
		var context: Dictionary = {
			"mode": "wild",
			"encounter": enc,
			"is_shiny": bool(enc.get("is_shiny", false)),
			"habitat_id": habitat_id,
			"zone_id": GameState.current_zone_id,
			"spawn_pos": [position.x, position.y],
			"weather": int(enc.get("weather", GameState.current_overworld_weather)),
			"time_phase": str(enc.get("time_phase", TimeOfDayManager.current_phase if TimeOfDayManager != null else "day")),
			"is_shaking_grass_phenomenon": true,
			"bonus_exp_multiplier": float(enc.get("bonus_exp_multiplier", 1.5)),
		}
		GameState.launch_battle(context, player_node, battle_scene_path)
	else:
		if is_instance_valid(player_node) and player_node.has_method("set_movement_locked"):
			player_node.call("set_movement_locked", false)

	clear_phenomenon()
	return enc


func clear_phenomenon() -> void:
	if not is_active and _consumed:
		if not is_queued_for_deletion():
			phenomenon_cleared.emit(self)
			queue_free()
		return
	is_active = false
	_consumed = true
	phenomenon_cleared.emit(self)
	if not is_queued_for_deletion():
		queue_free()
