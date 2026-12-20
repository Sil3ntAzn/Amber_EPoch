class_name LegendaryFossilEncounter
extends CharacterBody2D

## Interactable Overworld Boss Node for the 3 Legendary Fossils:
##  - ignition_fossil (Act 1 — caldera_vents)
##  - conduit_fossil (Act 2 — storm_conduits)
##  - extinction_fossil (Act 3 — tectonic_pulses + 50% HP Overclocked Tech Phase-Shift)
## Auto-hides when caught/calmed or gated by required_story_flag, and auto-reappears
## when GameState.respawn_defeated_legendaries() runs after clearing the Epoch Council.

signal encounter_triggered(fossil_id: String, battle_context: Dictionary)
signal visibility_state_changed(is_available: bool)

@export_group("Legendary Identity & Gating")
@export_enum("ignition_fossil", "conduit_fossil", "extinction_fossil") var fossil_id: String = "ignition_fossil"
@export var species_id: String = ""
@export var boss_display_name: String = "IGNITION FOSSIL"
@export var boss_level: int = 32
@export var required_story_flag: String = ""
@export var completion_flag: String = ""

@export_group("Arena Mechanics & Capture")
@export_enum("caldera_vents", "storm_conduits", "tectonic_pulses", "canopy_spores") var hazard_preset_id: String = "caldera_vents"
@export var allow_capture: bool = true
@export var enables_phase_shift: bool = false
@export var win_legendary_state: String = "defeated" # "calmed" or "defeated" when KO'd rather than caught
@export_file("*.tscn") var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true

@export_group("Visual Overrides")
@export var boss_texture: Texture2D
@export var primary_color: Color = Color(1.0, 0.46, 0.16)
@export var secondary_color: Color = Color(0.20, 0.94, 1.0)

var _col: CollisionShape2D = null
var _sprite: Sprite2D = null
var _is_triggering: bool = false
var _flash_t: float = 0.0
var _t: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("legendary_fossils"):
		add_to_group("legendary_fossils")

	_ensure_structure()
	if not GameState.story_flag_changed.is_connected(_on_world_state_changed):
		GameState.story_flag_changed.connect(_on_world_state_changed)
	if not GameState.legendary_state_changed.is_connected(_on_legendary_state_changed):
		GameState.legendary_state_changed.connect(_on_legendary_state_changed)

	refresh_availability()
	call_deferred("evaluate_soft_reset_deja_vu")


func evaluate_soft_reset_deja_vu(distance_tiles_override: float = -1.0) -> int:
	if GagEncounterManager == null:
		return 0
	var avail := is_available()
	var dist_tiles := distance_tiles_override
	if dist_tiles < 0.0:
		var p_node: Node2D = get_tree().get_first_node_in_group("player") as Node2D if is_inside_tree() else null
		if is_instance_valid(p_node):
			dist_tiles = global_position.distance_to(p_node.global_position) / 16.0
		else:
			dist_tiles = 99.0
	var zid := GameState.current_zone_id if GameState != null else ""
	return GagEncounterManager.record_load_near_static_encounter(fossil_id, dist_tiles, avail, zid)


func _exit_tree() -> void:
	if GameState.story_flag_changed.is_connected(_on_world_state_changed):
		GameState.story_flag_changed.disconnect(_on_world_state_changed)
	if GameState.legendary_state_changed.is_connected(_on_legendary_state_changed):
		GameState.legendary_state_changed.disconnect(_on_legendary_state_changed)


func _resolve_species_id() -> String:
	var sp := species_id.strip_edges().to_lower()
	if not sp.is_empty():
		return sp
	return fossil_id.strip_edges().to_lower()


func _ensure_structure() -> void:
	_col = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _col == null:
		_col = CollisionShape2D.new()
		_col.name = "CollisionShape2D"
		var shape := CircleShape2D.new()
		shape.radius = 16.0
		_col.shape = shape
		add_child(_col)

	_sprite = get_node_or_null("BossSprite") as Sprite2D
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "BossSprite"
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_sprite)

	var tex := boss_texture if boss_texture != null else BW2SpriteAtlas.get_species_texture(_resolve_species_id())
	_sprite.texture = tex
	if tex != null:
		var sc := clampf(40.0 / maxf(1.0, tex.get_size().y), 0.35, 1.2)
		_sprite.scale = Vector2(sc, sc)
		_sprite.position = Vector2(0.0, -14.0)


func is_available() -> bool:
	var st := GameState.get_legendary_state(fossil_id)
	if st == "caught" or st == "calmed":
		return false
	if not required_story_flag.strip_edges().is_empty():
		if not bool(GameState.get_flag(required_story_flag, false)):
			return false
	return true


func refresh_availability() -> void:
	var avail := is_available()
	visible = avail
	if is_instance_valid(_col):
		_col.set_deferred("disabled", not avail)
		_col.disabled = not avail
	visibility_state_changed.emit(avail)


func _on_world_state_changed(_key: String, _val: Variant) -> void:
	refresh_availability()


func _on_legendary_state_changed(changed_fossil_id: String, _new_state: String) -> void:
	if changed_fossil_id == fossil_id.strip_edges().to_lower():
		refresh_availability()
		if not is_available() and GagEncounterManager != null:
			GagEncounterManager.clear_soft_reset_counter(fossil_id)


func build_encounter_context() -> Dictionary:
	var resolved_sp := _resolve_species_id()
	var boss_mon := GameState.create_creature(resolved_sp, clampi(boss_level, 1, GameState.MAX_LEVEL), "hardy")
	boss_mon["display_name"] = boss_display_name
	boss_mon["moves"] = GameState.get_default_moves_for_level(resolved_sp, boss_level)
	boss_mon["is_shiny"] = GameState.roll_legendary_shiny(resolved_sp, 2) if GameState.has_method("roll_legendary_shiny") else false
	return {
		"mode": "wild" if allow_capture else "boss",
		"is_legendary": true,
		"fossil_id": fossil_id.strip_edges().to_lower(),
		"species_id": resolved_sp,
		"display_name": boss_display_name,
		"level": boss_level,
		"enemy_creature": boss_mon,
		"allow_capture": allow_capture,
		"enables_phase_shift": enables_phase_shift,
		"hazard_preset_id": hazard_preset_id,
		"completion_flag": completion_flag,
		"win_legendary_state": win_legendary_state,
		"habitat_id": GameState.current_habitat_id,
		"weather": GameState.current_overworld_weather,
	}


func interact(player_node: OverworldPlayer = null) -> void:
	if _is_triggering or not is_available():
		return
	_is_triggering = true

	if is_instance_valid(player_node):
		player_node.set_movement_locked(true)

	# Dramatic Gen 5 screen shake + elemental cry + amber/cyan flash ring
	_flash_t = 1.0
	BattleSFX.play_cue("creature_cry", self)
	BattleSFX.play_cue("evolve", self)
	await _play_screen_shake(0.32)

	var ctx := build_encounter_context()
	encounter_triggered.emit(fossil_id, ctx)

	if auto_launch_battle and not battle_scene_path.is_empty():
		await GameState.launch_battle(ctx, player_node, battle_scene_path)
	else:
		if is_instance_valid(player_node):
			player_node.set_movement_locked(false)
	_is_triggering = false


func _play_screen_shake(duration: float) -> void:
	if TrainerSettings != null and not TrainerSettings.screen_shake_enabled:
		return
	var cam := get_viewport().get_camera_2d() if is_inside_tree() and get_viewport() != null else null
	if cam == null:
		if is_inside_tree() and get_tree() != null:
			await get_tree().create_timer(duration).timeout
		return
	var orig_offset := cam.offset
	var tw := create_tween()
	for i in range(6):
		var mag := 5.0 * (1.0 - float(i) / 6.0)
		tw.tween_property(cam, "offset", orig_offset + Vector2(randf_range(-mag, mag), randf_range(-mag, mag)), duration / 6.0)
	tw.tween_property(cam, "offset", orig_offset, 0.04)
	await tw.finished


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - delta * 2.5)
	if is_instance_valid(_sprite):
		_sprite.position.y = -14.0 + sin(_t * 3.0) * 2.5
	queue_redraw()


func _draw() -> void:
	var pulse := 0.65 + 0.35 * sin(_t * 4.2)
	# Ancient amber monolith pedestal + crackling elemental aura
	draw_circle(Vector2(0.0, 6.0), 18.0, Color(0.02, 0.03, 0.06, 0.42))
	draw_arc(Vector2(0.0, 2.0), 22.0, _t * 1.1, _t * 1.1 + PI * 1.45, 28, Color(primary_color.r, primary_color.g, primary_color.b, 0.78 * pulse), 2.0)
	draw_arc(Vector2(0.0, 2.0), 16.0, -_t * 1.6, -_t * 1.6 + PI * 1.2, 24, Color(secondary_color.r, secondary_color.g, secondary_color.b, 0.72), 1.2)
	if _flash_t > 0.0:
		var r := lerpf(10.0, 56.0, 1.0 - _flash_t)
		draw_circle(Vector2(0.0, -10.0), r * 0.45, Color(1.0, 0.94, 0.72, _flash_t * 0.48))
		draw_arc(Vector2(0.0, -10.0), r, 0.0, TAU, 32, Color(secondary_color.r, secondary_color.g, secondary_color.b, _flash_t), 3.0)
