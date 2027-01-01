class_name AmberPreserveDome
extends Node2D

## Playable Rotating Bio-Dome for The Amber Preserve (Paleo-Tech Safari Zone).
## - Dynamically adapts ambient palette, geodesic dome VFX, weather/era particle layer,
##   wild encounter table, and 3 rare repeatable FossilDigSpot veins based on
##   GameState.preserve_active_era and GameState.preserve_active_weather.
## - Top-right Gen 5 storm-glass Expedition HUD displays Active Dome Era, Live MM:SS
##   countdown (pulsing amber under 00:30), Remaining Preserve Orbs (x20), and RECALL [ESC].
## - Countdown pauses cleanly inside BattleArena / menus; triggers cyan conduit-recall
##   flash + chime back to amber_preserve_lobby.tscn when time or orbs hit 0.

signal biome_applied(era: String, weather: String, dig_spots_enabled: int)
signal wild_encounter_triggered(battle_context: Dictionary)
signal recall_started(reason: String, target_scene: String)

const DOME_SIZE: Vector2 = Vector2(520.0, 360.0)

const ERA_VISUALS: Dictionary = {
	"Triassic": {
		"floor_a": Color(0.24, 0.14, 0.11),
		"floor_b": Color(0.30, 0.17, 0.13),
		"accent": Color(1.0, 0.46, 0.18),
		"tint": Color(1.0, 0.72, 0.56, 0.12),
		"particle_col": Color(1.0, 0.54, 0.18, 0.85),
		"particle_dir": Vector2(-0.18, -1.0),
		"habitat_id": "basalt_caldera",
		"fossils": ["amber_claw_fossil", "tectonic_plate_fossil", "amber_claw_fossil"],
	},
	"Jurassic": {
		"floor_a": Color(0.11, 0.22, 0.15),
		"floor_b": Color(0.14, 0.28, 0.18),
		"accent": Color(0.28, 0.92, 0.48),
		"tint": Color(0.56, 1.0, 0.68, 0.10),
		"particle_col": Color(0.42, 0.98, 0.56, 0.80),
		"particle_dir": Vector2(0.22, -0.85),
		"habitat_id": "sunlit_canopy",
		"fossils": ["basalt_crest_fossil", "storm_wing_fossil", "basalt_crest_fossil"],
	},
	"Cretaceous": {
		"floor_a": Color(0.10, 0.15, 0.24),
		"floor_b": Color(0.13, 0.20, 0.30),
		"accent": Color(0.20, 0.90, 1.0),
		"tint": Color(0.45, 0.84, 1.0, 0.12),
		"particle_col": Color(0.40, 0.92, 1.0, 0.85),
		"particle_dir": Vector2(-0.35, 1.0),
		"habitat_id": "obsidian_peak",
		"fossils": ["storm_wing_fossil", "tectonic_plate_fossil", "storm_wing_fossil"],
	},
}

@export_file("*.tscn") var lobby_scene_path: String = "res://overworld/amber_preserve_lobby.tscn"
@export_file("*.tscn") var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var perform_scene_change: bool = true
@export var auto_launch_battle: bool = true
@export var pixel_font: Font

var player: OverworldPlayer = null
var follower: OverworldFollowerDinosaur = null
var active_camera: Camera2D = null
var entities_layer: Node2D = null
var dig_spots: Array[FossilDigSpot] = []
var habitat_patches: Array[_PreserveHabitatPatch] = []

var _dome_visual: _BioDomeBackdrop = null
var hd2d_stage: HD2DInteriorStage = null
var _ambient_particles: CPUParticles2D = null
var _hud_layer: CanvasLayer = null
var _era_label: Label = null
var _timer_label: Label = null
var _orbs_label: Label = null
var _tint_rect: ColorRect = null
var _recall_flash_rect: ColorRect = null
var _is_recalling: bool = false
var _encounter_cooldown: float = 0.0
var _anim_time: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_dome_world()
	_build_expedition_hud()
	apply_preserve_biome()
	_mount_hd2d_dome_stage()

	if not GameState.preserve_state_updated.is_connected(_on_preserve_state_updated):
		GameState.preserve_state_updated.connect(_on_preserve_state_updated)
	if not GameState.preserve_expedition_ended.is_connected(_on_preserve_expedition_ended):
		GameState.preserve_expedition_ended.connect(_on_preserve_expedition_ended)

	_refresh_hud_readout()


func _exit_tree() -> void:
	if GameState.preserve_state_updated.is_connected(_on_preserve_state_updated):
		GameState.preserve_state_updated.disconnect(_on_preserve_state_updated)
	if GameState.preserve_expedition_ended.is_connected(_on_preserve_expedition_ended):
		GameState.preserve_expedition_ended.disconnect(_on_preserve_expedition_ended)


func _build_dome_world() -> void:
	_dome_visual = _BioDomeBackdrop.new()
	_dome_visual.name = "BioDomeBackdrop"
	_dome_visual.dome_size = DOME_SIZE
	_dome_visual.z_index = -10
	add_child(_dome_visual)

	# Perimeter collision walls
	var walls := StaticBody2D.new()
	walls.name = "DomeWalls"
	add_child(walls)
	var half := DOME_SIZE * 0.5
	var t := 20.0
	for r: Rect2 in [
		Rect2(-half.x - t, -half.y - t, DOME_SIZE.x + t * 2.0, t),
		Rect2(-half.x - t, half.y, DOME_SIZE.x + t * 2.0, t),
		Rect2(-half.x - t, -half.y, t, DOME_SIZE.y),
		Rect2(half.x, -half.y, t, DOME_SIZE.y),
	]:
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = r.size
		col.shape = sh
		col.position = r.position + r.size * 0.5
		walls.add_child(col)

	entities_layer = Node2D.new()
	entities_layer.name = "Entities"
	entities_layer.y_sort_enabled = true
	entities_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(entities_layer)

	# 3 Wild Habitat Tall-Grass / Conduit Zones
	habitat_patches.clear()
	var patch_positions: Array[Vector2] = [
		Vector2(-132.0, -48.0),
		Vector2(128.0, -52.0),
		Vector2(0.0, 56.0),
	]
	for i in range(patch_positions.size()):
		var patch := _PreserveHabitatPatch.new()
		patch.name = "HabitatPatch_%d" % i
		patch.position = patch_positions[i]
		patch.owner_dome = self
		entities_layer.add_child(patch)
		habitat_patches.append(patch)

	# 3 Rare Repeatable Expedition FossilDigSpots
	dig_spots.clear()
	var dig_positions: Array[Vector2] = [
		Vector2(-168.0, 88.0),
		Vector2(0.0, -112.0),
		Vector2(174.0, 84.0),
	]
	for i in range(dig_positions.size()):
		var spot := FossilDigSpot.new()
		spot.name = "PreserveFossilVein_%d" % i
		spot.dig_spot_id = "preserve_vein_%d" % i
		spot.is_preserve_vein = true
		spot.auto_save_on_dig = false
		spot.position = dig_positions[i]
		entities_layer.add_child(spot)
		dig_spots.append(spot)

	# Player & Clamped Camera2D
	player = OverworldPlayer.new()
	player.name = "OverworldPlayer"
	var p_col := CollisionShape2D.new()
	var p_sh := RectangleShape2D.new()
	p_sh.size = Vector2(12.0, 10.0)
	p_col.shape = p_sh
	player.add_child(p_col)
	var p_vis := BuildingInterior._SimpleRangerSprite.new()
	player.add_child(p_vis)
	entities_layer.add_child(player)
	if player.global_position.is_zero_approx():
		player.global_position = Vector2(0.0, 128.0)

	active_camera = Camera2D.new()
	active_camera.name = "DomeCamera"
	active_camera.enabled = true
	active_camera.limit_left = int(-half.x - 16.0)
	active_camera.limit_top = int(-half.y - 16.0)
	active_camera.limit_right = int(half.x + 16.0)
	active_camera.limit_bottom = int(half.y + 16.0)
	player.add_child(active_camera)
	active_camera.make_current()

	# Era / Weather particle emitter
	_ambient_particles = CPUParticles2D.new()
	_ambient_particles.name = "DomeBiomeParticles"
	_ambient_particles.z_index = 8
	_ambient_particles.position = Vector2.ZERO
	_ambient_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_ambient_particles.emission_rect_extents = DOME_SIZE * 0.5
	_ambient_particles.amount = 36
	_ambient_particles.lifetime = 2.4
	_ambient_particles.preprocess = 1.0
	_ambient_particles.spread = 22.0
	_ambient_particles.initial_velocity_min = 16.0
	_ambient_particles.initial_velocity_max = 38.0
	_ambient_particles.scale_amount_min = 1.5
	_ambient_particles.scale_amount_max = 3.0
	add_child(_ambient_particles)


func _mount_hd2d_dome_stage() -> void:
	if is_instance_valid(hd2d_stage):
		hd2d_stage.queue_free()
	if is_instance_valid(_dome_visual):
		_dome_visual.visible = false
	if is_instance_valid(_ambient_particles):
		_ambient_particles.visible = false
	if is_instance_valid(entities_layer):
		entities_layer.modulate.a = 0.0
	if is_instance_valid(active_camera):
		active_camera.enabled = false
	hd2d_stage = HD2DInteriorStage.new()
	hd2d_stage.name = "HD2DInteriorStage_amber_preserve_dome"
	add_child(hd2d_stage)
	hd2d_stage.setup_room("amber_preserve_dome", player, null, {
		"follower": follower,
		"era": GameState.preserve_active_era if GameState != null else "Triassic",
	})


func _build_expedition_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "PreserveExpeditionHUD"
	_hud_layer.layer = 72
	add_child(_hud_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hud_layer.add_child(root)

	_tint_rect = ColorRect.new()
	_tint_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tint_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	root.add_child(_tint_rect)

	# Top-right Carved Aged-Bronze Expedition Telemetry Pill
	var pill := PanelContainer.new()
	pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	pill.grow_vertical = Control.GROW_DIRECTION_END
	pill.offset_left = -132
	pill.offset_top = 6
	pill.offset_right = -6
	pill.offset_bottom = 0
	pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 8.0, 4.0, 8.0, 4.0))
	root.add_child(pill)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	pill.add_child(vbox)

	_era_label = Label.new()
	_era_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_hud_lbl(_era_label, 7, Color(1.0, 0.86, 0.34))
	vbox.add_child(_era_label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	vbox.add_child(row)

	_timer_label = Label.new()
	_timer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_hud_lbl(_timer_label, 8, Color(0.45, 0.98, 1.0))
	row.add_child(_timer_label)

	_orbs_label = Label.new()
	_orbs_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_hud_lbl(_orbs_label, 8, Color(1.0, 0.80, 0.28))
	row.add_child(_orbs_label)

	var recall_btn := Button.new()
	recall_btn.text = "RECALL [ESC]"
	recall_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var rfnt: Font = pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.style_bronze_button(recall_btn, rfnt, 5, false, true)
	recall_btn.pressed.connect(request_recall.bind("manual_recall"))
	vbox.add_child(recall_btn)

	# Fullscreen Cyan Conduit-Recall Flash Overlay
	_recall_flash_rect = ColorRect.new()
	_recall_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_recall_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_recall_flash_rect.color = Color(0.20, 0.94, 1.0, 0.0)
	root.add_child(_recall_flash_rect)


func apply_preserve_biome() -> void:
	var era: String = GameState.preserve_active_era
	var weather: String = GameState.preserve_active_weather
	var vis: Dictionary = ERA_VISUALS.get(era, ERA_VISUALS["Triassic"]) as Dictionary
	var accent: Color = vis["accent"] as Color

	if is_instance_valid(_dome_visual):
		_dome_visual.floor_a = vis["floor_a"] as Color
		_dome_visual.floor_b = vis["floor_b"] as Color
		_dome_visual.accent = accent
		_dome_visual.queue_redraw()

	if is_instance_valid(_tint_rect):
		var tint_col: Color = vis["tint"] as Color
		if weather == "sun":
			tint_col = Color(1.0, 0.68, 0.22, 0.14)
		elif weather == "rain":
			tint_col = Color(0.18, 0.44, 0.82, 0.16)
		elif weather == "sandstorm":
			tint_col = Color(0.84, 0.64, 0.28, 0.16)
		_tint_rect.color = tint_col

	if is_instance_valid(_ambient_particles):
		_ambient_particles.color = vis["particle_col"] as Color
		_ambient_particles.direction = vis["particle_dir"] as Vector2
		if weather == "rain":
			_ambient_particles.color = Color(0.55, 0.86, 1.0, 0.85)
			_ambient_particles.direction = Vector2(-0.30, 1.0)
			_ambient_particles.initial_velocity_min = 95.0
			_ambient_particles.initial_velocity_max = 150.0
		elif weather == "sun":
			_ambient_particles.color = Color(1.0, 0.86, 0.36, 0.80)
			_ambient_particles.direction = Vector2(0.10, -1.0)
			_ambient_particles.initial_velocity_min = 14.0
			_ambient_particles.initial_velocity_max = 30.0
		_ambient_particles.emitting = true

	var fossil_pool: Array = vis["fossils"] as Array
	var enabled_spots: int = 0
	for i in range(dig_spots.size()):
		var spot: FossilDigSpot = dig_spots[i]
		spot.fossil_item_id = str(fossil_pool[i % fossil_pool.size()])
		spot.glint_color = accent
		spot.is_preserve_vein = true
		spot.refresh_spot_state()
		if spot.visible:
			enabled_spots += 1

	for patch in habitat_patches:
		patch.accent = accent
		patch.queue_redraw()

	GameState.set_current_habitat(str(vis["habitat_id"]), GameState.get_preserve_weather_enum())
	_refresh_hud_readout()
	biome_applied.emit(era, weather, enabled_spots)


func format_countdown(secs: float) -> String:
	var clamped: int = maxi(0, int(ceil(secs)))
	var mins: int = clamped / 60
	var rem: int = clamped % 60
	return "%02d:%02d" % [mins, rem]


func get_hud_timer_text() -> String:
	return _timer_label.text if is_instance_valid(_timer_label) else ""


func get_hud_orbs_text() -> String:
	return _orbs_label.text if is_instance_valid(_orbs_label) else ""


func _refresh_hud_readout() -> void:
	if is_instance_valid(_era_label):
		_era_label.text = "%s DOME" % GameState.preserve_active_era.to_upper()
	if is_instance_valid(_timer_label):
		_timer_label.text = format_countdown(GameState.preserve_time_left)
		if GameState.preserve_time_left <= 30.0:
			var warn_p := 0.55 + 0.45 * absf(sin(_anim_time * 7.0))
			_timer_label.add_theme_color_override("font_color", Color(1.0, 0.54 + 0.30 * warn_p, 0.16))
		else:
			_timer_label.add_theme_color_override("font_color", Color(0.45, 0.98, 1.0))
	if is_instance_valid(_orbs_label):
		_orbs_label.text = "BALLS x%d" % GameState.preserve_orbs_left


func _on_preserve_state_updated(_orbs_left: int, _time_left: float) -> void:
	_refresh_hud_readout()


func _on_preserve_expedition_ended(reason: String) -> void:
	if not _is_recalling:
		_execute_conduit_recall(reason)


func _process(delta: float) -> void:
	_anim_time += delta
	if _encounter_cooldown > 0.0:
		_encounter_cooldown = maxf(0.0, _encounter_cooldown - delta)

	if _is_recalling or not GameState.preserve_active:
		return
	if is_inside_tree() and get_tree() != null and get_tree().paused:
		return

	GameState.tick_preserve_timer(delta)
	_refresh_hud_readout()


func _unhandled_input(event: InputEvent) -> void:
	if _is_recalling:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		request_recall("manual_recall")


func trigger_wild_encounter(force_shiny: bool = false, patch_index: int = -1) -> Dictionary:
	if _is_recalling or not GameState.preserve_active or _encounter_cooldown > 0.0:
		return {}
	_encounter_cooldown = 1.6

	var enc: Dictionary = GameState.roll_preserve_encounter(force_shiny, patch_index)
	var vis: Dictionary = ERA_VISUALS.get(GameState.preserve_active_era, ERA_VISUALS["Triassic"]) as Dictionary
	var ctx: Dictionary = {
		"mode": "wild",
		"is_preserve_capture": true,
		"preserve_era": GameState.preserve_active_era,
		"preserve_weather": GameState.preserve_active_weather,
		"habitat_id": str(vis["habitat_id"]),
		"weather": GameState.get_preserve_weather_enum(),
		"encounter": enc,
		"return_dome_scene": "res://overworld/amber_preserve_dome.tscn",
	}
	wild_encounter_triggered.emit(ctx)

	if auto_launch_battle and not battle_scene_path.is_empty():
		await GameState.launch_battle(ctx, player, battle_scene_path)
	else:
		GameState.pending_battle_context = ctx.duplicate(true)
	return ctx


func request_recall(reason: String = "manual_recall") -> void:
	if _is_recalling:
		return
	if GameState.preserve_active:
		GameState.end_preserve_expedition(reason, true)
	else:
		_execute_conduit_recall(reason)


func _execute_conduit_recall(reason: String) -> void:
	if _is_recalling:
		return
	_is_recalling = true
	if is_instance_valid(player):
		player.set_movement_locked(true)

	BattleSFX.play_cue("door_slide", self)
	BattleSFX.play_cue("evolve", self)
	recall_started.emit(reason, lobby_scene_path)

	if is_instance_valid(_recall_flash_rect):
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(_recall_flash_rect, "color:a", 0.90, 0.22).set_trans(Tween.TRANS_SINE)
		await tw.finished

	if perform_scene_change and not lobby_scene_path.is_empty():
		await GameState.transition_to_scene(lobby_scene_path, "", 0.24)
	else:
		_is_recalling = false
		if is_instance_valid(_recall_flash_rect):
			_recall_flash_rect.color.a = 0.0
		if is_instance_valid(player):
			player.set_movement_locked(false)


func _style_hud_lbl(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)


# ==============================================================================
# Procedural Geodesic Bio-Dome Backdrop & Wild Habitat Encounter Patches
# ==============================================================================

class _BioDomeBackdrop extends Node2D:
	var dome_size: Vector2 = Vector2(520.0, 360.0)
	var floor_a: Color = Color(0.24, 0.14, 0.11)
	var floor_b: Color = Color(0.30, 0.17, 0.13)
	var accent: Color = Color(1.0, 0.46, 0.18)

	func _draw() -> void:
		var half := dome_size * 0.5
		draw_rect(Rect2(-half.x - 160.0, -half.y - 120.0, dome_size.x + 320.0, dome_size.y + 240.0), Color(0.03, 0.04, 0.07))
		draw_rect(Rect2(-half, dome_size), floor_a)
		var tile := 24.0
		var cols := int(ceil(dome_size.x / tile))
		var rows := int(ceil(dome_size.y / tile))
		for r in range(rows):
			for c in range(cols):
				if (r + c) % 2 == 0:
					draw_rect(Rect2(-half.x + float(c) * tile, -half.y + float(r) * tile, tile, tile), floor_b)
		# Geodesic storm-glass dome boundary ribs & central conduit ring
		draw_rect(Rect2(-half, dome_size), accent, false, 3.0)
		draw_arc(Vector2.ZERO, 96.0, 0.0, TAU, 40, Color(accent.r, accent.g, accent.b, 0.35), 2.0)
		draw_line(Vector2(-half.x, 0.0), Vector2(half.x, 0.0), Color(accent.r, accent.g, accent.b, 0.22), 1.5)
		draw_line(Vector2(0.0, -half.y), Vector2(0.0, half.y), Color(accent.r, accent.g, accent.b, 0.22), 1.5)


class _PreserveHabitatPatch extends Area2D:
	var owner_dome: AmberPreserveDome = null
	var accent: Color = Color(1.0, 0.46, 0.18)

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		monitoring = true
		monitorable = true
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(92.0, 56.0)
		col.shape = sh
		add_child(col)
		body_entered.connect(_on_body_entered)

	func _on_body_entered(body: Node) -> void:
		# Returning from a throw restores the ranger inside the same patch.
		# Ignore the spawn overlap. Only walking back in starts a new hunt.
		if body is CharacterBody2D and body.velocity.is_zero_approx():
			return
		if body is Node2D and body.is_in_group("player") and is_instance_valid(owner_dome):
			owner_dome.trigger_wild_encounter(false, owner_dome.habitat_patches.find(self))

	func _draw() -> void:
		draw_rect(Rect2(-46.0, -28.0, 92.0, 56.0), Color(accent.r * 0.35, accent.g * 0.35, accent.b * 0.35, 0.48))
		draw_rect(Rect2(-46.0, -28.0, 92.0, 56.0), Color(accent.r, accent.g, accent.b, 0.72), false, 1.5)
		for gx in range(-36, 40, 16):
			for gy in range(-18, 22, 16):
				draw_line(Vector2(float(gx), float(gy)), Vector2(float(gx) - 3.0, float(gy) - 7.0), accent.lightened(0.25), 1.5)
				draw_line(Vector2(float(gx), float(gy)), Vector2(float(gx) + 3.0, float(gy) - 7.0), accent.lightened(0.25), 1.5)
