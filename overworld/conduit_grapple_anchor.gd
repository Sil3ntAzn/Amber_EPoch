class_name ConduitGrappleAnchor
extends CharacterBody2D

## Drop-in Paleo-Tech Conduit Grapple target (unlocked after Apex Trial 5).
## Supports two modes:
##  - "cliff_zip": Paired with a Marker2D target_node_path to zip OverworldPlayer up/down
##    cliffside amber rails or across chasm gaps in 0.35s (TRANS_QUAD) and snap the follower.
##  - "pull_block": Heavy ancient ruins block (CharacterBody2D) that slides 1 tile toward the
##    player with a crackling amber tether beam, snapping to the tile grid and activating
##    optional Area2D floor pressure switches.

signal cliff_zip_triggered(player: OverworldPlayer, landing_pos: Vector2)
signal block_pulled(old_pos: Vector2, new_pos: Vector2)
signal floor_switch_toggled(switch_area: Area2D, pressed: bool)

@export_group("Grapple Behavior")
@export_enum("cliff_zip", "pull_block") var mode: String = "cliff_zip"
@export var target_node_path: NodePath
@export var fallback_zip_offset: Vector2 = Vector2(0.0, -64.0)
@export var zip_duration_sec: float = 0.35
@export var tile_size_px: float = 16.0
@export var pull_duration_sec: float = 0.22

@export_group("Visual Overrides")
@export var anchor_texture: Texture2D
@export var pixel_font: Font

var _col: CollisionShape2D = null
var _switch_sensor: Area2D = null
var _sprite: Sprite2D = null
var _pressed_switches: Array[Area2D] = []
var _is_busy: bool = false
var _anim_t: float = 0.0
var _glow_flash: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("conduit_grapple_anchors"):
		add_to_group("conduit_grapple_anchors")
	if mode == "pull_block" and not is_in_group("ruins_pull_blocks"):
		add_to_group("ruins_pull_blocks")

	_ensure_structure()


func _ensure_structure() -> void:
	_col = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _col == null:
		_col = CollisionShape2D.new()
		_col.name = "CollisionShape2D"
		var shape := RectangleShape2D.new()
		shape.size = Vector2(16.0, 16.0)
		_col.shape = shape
		add_child(_col)

	if mode == "pull_block":
		_switch_sensor = get_node_or_null("SwitchSensor") as Area2D
		if _switch_sensor == null:
			_switch_sensor = Area2D.new()
			_switch_sensor.name = "SwitchSensor"
			_switch_sensor.monitoring = true
			_switch_sensor.monitorable = true
			var s_col := CollisionShape2D.new()
			var s_shape := RectangleShape2D.new()
			s_shape.size = Vector2(12.0, 12.0)
			s_col.shape = s_shape
			_switch_sensor.add_child(s_col)
			add_child(_switch_sensor)

	if anchor_texture != null:
		_sprite = get_node_or_null("AnchorSprite") as Sprite2D
		if _sprite == null:
			_sprite = Sprite2D.new()
			_sprite.name = "AnchorSprite"
			_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			add_child(_sprite)
		_sprite.texture = anchor_texture


func get_field_gear_prompt_info() -> Dictionary:
	return {
		"gear_id": "conduit_grapple",
		"action_label": "CONDUIT GRAPPLE",
		"unlocked": GameState.has_field_gear("conduit_grapple"),
	}


func resolve_zip_destination() -> Vector2:
	if not target_node_path.is_empty():
		var target := get_node_or_null(target_node_path)
		if target is Node2D:
			return (target as Node2D).global_position
	return global_position + fallback_zip_offset


func interact(player: OverworldPlayer = null) -> void:
	if _is_busy:
		return

	if not GameState.has_field_gear("conduit_grapple"):
		BattleSFX.play_cue("cancel", self)
		var hint := (
			"A heavy ancient ruins block with an amber latch. A Conduit Grapple could pull it."
			if mode == "pull_block"
			else "An amber cliffside conduit anchor gleams ahead. A Conduit Grapple could zip there."
		)
		_show_hint_banner(hint, Color(1.0, 0.80, 0.24))
		return

	if not is_instance_valid(player):
		return

	if mode == "cliff_zip":
		await _execute_cliff_zip(player)
	else:
		await _execute_pull_block(player)


func _execute_cliff_zip(player: OverworldPlayer) -> void:
	_is_busy = true
	_glow_flash = 1.0
	var dest := resolve_zip_destination()
	cliff_zip_triggered.emit(player, dest)
	await player.start_conduit_grapple(dest, zip_duration_sec)
	_is_busy = false


func _execute_pull_block(player: OverworldPlayer) -> void:
	_is_busy = true
	var to_player := player.global_position - global_position
	if to_player.length_squared() <= 0.01:
		_is_busy = false
		return

	# Pull strictly 1 cardinal tile toward the player
	var pull_dir := Vector2.ZERO
	if absf(to_player.x) >= absf(to_player.y):
		pull_dir = Vector2(signf(to_player.x), 0.0)
	else:
		pull_dir = Vector2(0.0, signf(to_player.y))

	var step_px := maxf(8.0, tile_size_px)
	var step_vec := pull_dir * step_px
	var old_pos := global_position

	# If player stands right in the target tile, step player back 1 tile smoothly so the pull never jams
	var candidate_pos := old_pos + step_vec
	var snapped_pos := Vector2(
		roundf(candidate_pos.x / step_px) * step_px,
		roundf(candidate_pos.y / step_px) * step_px
	)
	var actual_delta := snapped_pos - old_pos

	player.set_movement_locked(true)
	if player.global_position.distance_to(snapped_pos) < step_px * 0.95:
		var player_back := player.global_position + pull_dir * step_px
		if not player.test_move(player.global_transform, pull_dir * step_px):
			var p_tw := create_tween()
			p_tw.tween_property(player, "global_position", player_back, pull_duration_sec * 0.85).set_trans(Tween.TRANS_QUAD)

	# Block collision check (walls/pillars prevent invalid pull)
	if test_move(global_transform, actual_delta):
		BattleSFX.play_cue("cancel", self)
		player.set_movement_locked(false)
		_is_busy = false
		return

	_glow_flash = 1.0
	player.show_tether_beam(global_position, pull_duration_sec + 0.06)
	BattleSFX.play_cue("parry", self)

	if is_inside_tree():
		var tw := create_tween()
		tw.tween_property(self, "global_position", snapped_pos, maxf(0.05, pull_duration_sec)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await tw.finished
	else:
		global_position = snapped_pos

	global_position = snapped_pos
	player.set_movement_locked(false)
	BattleSFX.play_cue("hit", self)
	block_pulled.emit(old_pos, snapped_pos)
	_refresh_floor_switches()
	_is_busy = false


func _refresh_floor_switches() -> void:
	if mode != "pull_block" or not is_inside_tree() or get_tree() == null:
		return

	var current_hits: Array[Area2D] = []
	if is_instance_valid(_switch_sensor):
		for area in _switch_sensor.get_overlapping_areas():
			if area is Area2D and _is_floor_switch(area as Area2D):
				current_hits.append(area as Area2D)

	# Also check proximity to any Area2D in group "floor_switches" (deterministic even before next physics tick)
	for node in get_tree().get_nodes_in_group("floor_switches"):
		if node is Area2D:
			var sw := node as Area2D
			if not current_hits.has(sw) and global_position.distance_to(sw.global_position) <= maxf(10.0, tile_size_px * 0.65):
				current_hits.append(sw)

	# Release any switches we slid off of
	for prev_sw in _pressed_switches:
		if is_instance_valid(prev_sw) and not current_hits.has(prev_sw):
			if prev_sw.has_method("set_switch_pressed"):
				prev_sw.call("set_switch_pressed", false)
			floor_switch_toggled.emit(prev_sw, false)

	# Activate newly pressed switches
	for hit_sw in current_hits:
		if not _pressed_switches.has(hit_sw):
			if hit_sw.has_method("set_switch_pressed"):
				hit_sw.call("set_switch_pressed", true)
			elif hit_sw.has_method("on_block_placed"):
				hit_sw.call("on_block_placed", self)
			BattleSFX.play_cue("buy", self)
			floor_switch_toggled.emit(hit_sw, true)

	_pressed_switches = current_hits


func _is_floor_switch(area: Area2D) -> bool:
	return area.is_in_group("floor_switches") or area.has_method("set_switch_pressed") or area.has_method("on_block_placed")


func get_active_floor_switches() -> Array[Area2D]:
	return _pressed_switches.duplicate()


func _show_hint_banner(msg: String, border_col: Color) -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 85
	get_parent().add_child(layer)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 28.0
	panel.offset_right = -28.0
	panel.offset_top = -54.0
	panel.offset_bottom = -14.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.13, 0.96)
	sb.border_color = border_col
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	layer.add_child(panel)

	var lbl := Label.new()
	lbl.text = msg
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86))
	panel.add_child(lbl)

	if get_tree() != null:
		var layer_ref: WeakRef = weakref(layer)
		get_tree().create_timer(2.2).timeout.connect(func() -> void:
			var node: Variant = layer_ref.get_ref()
			if node is Node and is_instance_valid(node):
				(node as Node).queue_free()
		, CONNECT_ONE_SHOT)


func _process(delta: float) -> void:
	_anim_t += delta
	if _glow_flash > 0.0:
		_glow_flash = maxf(0.0, _glow_flash - delta * 2.5)
	queue_redraw()


func _draw() -> void:
	if anchor_texture != null:
		return
	var pulse := 0.60 + 0.40 * sin(_anim_t * 4.2)
	var amber := Color(1.0, 0.78, 0.22, 0.82 + _glow_flash * 0.18)
	var cyan := Color(0.20, 0.94, 1.0, 0.75 * pulse)

	if mode == "pull_block":
		# Heavy carved ancient ruins cube with glowing amber grapple latch ring
		draw_rect(Rect2(-8.0, -8.0, 16.0, 16.0), Color(0.22, 0.21, 0.26))
		draw_rect(Rect2(-7.0, -7.0, 14.0, 14.0), Color(0.32, 0.30, 0.36), false, 1.5)
		draw_line(Vector2(-5.0, -5.0), Vector2(5.0, 5.0), Color(0.14, 0.14, 0.18), 1.2)
		draw_line(Vector2(5.0, -5.0), Vector2(-5.0, 5.0), Color(0.14, 0.14, 0.18), 1.2)
		draw_circle(Vector2.ZERO, 3.8, amber)
		draw_arc(Vector2.ZERO, 5.2, 0.0, TAU, 16, cyan, 1.2)
	else:
		# Cliffside amber-conduit grapple pylon + pulsing beacon ring
		draw_circle(Vector2(0.0, 4.0), 9.0, Color(0.03, 0.04, 0.07, 0.45))
		draw_rect(Rect2(-6.0, -9.0, 12.0, 15.0), Color(0.18, 0.22, 0.30))
		draw_rect(Rect2(-6.0, -9.0, 12.0, 15.0), Color(0.45, 0.56, 0.70), false, 1.2)
		draw_circle(Vector2(0.0, -3.0), 4.2, amber)
		draw_arc(Vector2(0.0, -3.0), 8.5 + pulse * 1.5, _anim_t * 2.0, _anim_t * 2.0 + PI * 1.4, 20, cyan, 1.5)
