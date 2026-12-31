class_name HiddenGrottoEntrance
extends Area2D

## Gen 5 Paleo-Tech Hidden Grotto ("Amber Hollows") overworld entrance.
## Placed between basalt pillars, twin prehistoric ferns, or cracked storm-glass panels.
## Hints its presence with subtle pulsing amber dust motes and a soft proximity chime
## that subtly intensifies whenever the grotto is currently occupied.
## On interact(): shows the classic Gen 5 YES/NO squeeze-through prompt, bookmarks
## GameState.last_building_exit, sets GameState.active_grotto_id, fades, and loads the interior.

signal prompt_opened(grotto_id: String)
signal grotto_entered(grotto_id: String, scene_path: String)
signal proximity_chime_played(grotto_id: String)

@export_group("Grotto Routing & Gating")
@export var grotto_id: String = "grotto_triassic_ridge"
@export_file("*.tscn") var grotto_scene_path: String = "res://overworld/hidden_grotto_interior.tscn"
@export var required_story_flag: String = ""
@export var exit_return_offset: Vector2 = Vector2(0.0, 20.0)
@export var fallback_overworld_scene: String = "res://scenes/overworld/basalt_haven.tscn"
@export var fade_duration: float = 0.22
@export var perform_scene_change: bool = true

@export_group("Visual & Audio Clues")
@export_enum("basalt_fissure", "fern_arch", "storm_glass_crack") var entrance_style: String = "basalt_fissure"
@export var proximity_radius_px: float = 42.0
@export var chime_cooldown_sec: float = 4.5
@export var entrance_texture: Texture2D
@export var pixel_font: Font

var _col: CollisionShape2D = null
var _sprite: Sprite2D = null
var _motes: CPUParticles2D = null
var _prompt_layer: CanvasLayer = null
var _toast_layer: CanvasLayer = null
var _active_player: OverworldPlayer = null

var _anim_t: float = 0.0
var _player_near: bool = false
var _chime_cooldown: float = 0.0
var _is_entering: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	monitoring = true
	monitorable = true
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("hidden_grotto_entrances"):
		add_to_group("hidden_grotto_entrances")

	_ensure_structure()
	if not GameState.grotto_regenerated.is_connected(_on_grotto_state_changed):
		GameState.grotto_regenerated.connect(_on_grotto_state_changed)
	if not GameState.grotto_cleared.is_connected(_on_grotto_cleared):
		GameState.grotto_cleared.connect(_on_grotto_cleared)
	_refresh_mote_intensity()


func _exit_tree() -> void:
	if GameState.grotto_regenerated.is_connected(_on_grotto_state_changed):
		GameState.grotto_regenerated.disconnect(_on_grotto_state_changed)
	if GameState.grotto_cleared.is_connected(_on_grotto_cleared):
		GameState.grotto_cleared.disconnect(_on_grotto_cleared)
	_close_prompt(false)
	if is_instance_valid(_toast_layer):
		_toast_layer.queue_free()


func _ensure_structure() -> void:
	_col = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _col == null:
		_col = CollisionShape2D.new()
		_col.name = "CollisionShape2D"
		var shape := RectangleShape2D.new()
		shape.size = Vector2(22.0, 18.0)
		_col.shape = shape
		add_child(_col)

	if entrance_texture != null:
		_sprite = get_node_or_null("EntranceSprite") as Sprite2D
		if _sprite == null:
			_sprite = Sprite2D.new()
			_sprite.name = "EntranceSprite"
			_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			add_child(_sprite)
		_sprite.texture = entrance_texture

	_motes = get_node_or_null("AmberMotes") as CPUParticles2D
	if _motes == null:
		_motes = CPUParticles2D.new()
		_motes.name = "AmberMotes"
		_motes.position = Vector2(0.0, -4.0)
		_motes.z_index = 2
		_motes.amount = 6
		_motes.lifetime = 1.6
		_motes.preprocess = 0.5
		_motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		_motes.emission_rect_extents = Vector2(7.0, 6.0)
		_motes.direction = Vector2(0.0, -1.0)
		_motes.spread = 28.0
		_motes.gravity = Vector2(0.0, -4.0)
		_motes.initial_velocity_min = 4.0
		_motes.initial_velocity_max = 11.0
		_motes.scale_amount_min = 1.0
		_motes.scale_amount_max = 2.0
		_motes.color = Color(1.0, 0.78, 0.28, 0.55)
		add_child(_motes)


func is_unlocked() -> bool:
	var req := required_story_flag.strip_edges()
	if req.is_empty():
		return true
	return bool(GameState.get_flag(req, false))


func is_occupied() -> bool:
	return GameState.is_grotto_occupied(grotto_id)


func _on_grotto_state_changed(changed_id: String, _state: Dictionary) -> void:
	if changed_id == grotto_id.strip_edges().to_lower():
		_refresh_mote_intensity()


func _on_grotto_cleared(changed_id: String) -> void:
	if changed_id == grotto_id.strip_edges().to_lower():
		_refresh_mote_intensity()


func _refresh_mote_intensity() -> void:
	if not is_instance_valid(_motes):
		return
	var occ := is_occupied()
	var unlocked := is_unlocked()
	_motes.emitting = unlocked
	if occ:
		_motes.amount = 10 if _player_near else 7
		_motes.color = Color(1.0, 0.82, 0.30, 0.85 if _player_near else 0.62)
	else:
		_motes.amount = 4
		_motes.color = Color(0.74, 0.64, 0.42, 0.36 if _player_near else 0.22)
	queue_redraw()


func _process(delta: float) -> void:
	_anim_t += delta
	if _chime_cooldown > 0.0:
		_chime_cooldown = maxf(0.0, _chime_cooldown - delta)

	# Proximity hint check for OverworldPlayer
	var was_near := _player_near
	_player_near = false
	if is_inside_tree() and get_tree() != null and is_unlocked():
		var pl := get_tree().get_first_node_in_group("player")
		if pl is Node2D:
			var dist := global_position.distance_to((pl as Node2D).global_position)
			if dist <= maxf(16.0, proximity_radius_px):
				_player_near = true
				if not was_near and _chime_cooldown <= 0.0:
					_chime_cooldown = chime_cooldown_sec
					BattleSFX.play_cue("focus" if is_occupied() else "select", self)
					proximity_chime_played.emit(grotto_id.strip_edges().to_lower())
	if was_near != _player_near:
		_refresh_mote_intensity()

	queue_redraw()


func interact(player: OverworldPlayer = null) -> void:
	if _is_entering or is_instance_valid(_prompt_layer):
		return

	if not is_unlocked():
		BattleSFX.play_cue("cancel", self)
		_show_locked_toast("Dense basalt rubble blocks this fissure for now...")
		return

	_active_player = player
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)

	BattleSFX.play_cue("select", self)
	_open_entry_prompt()
	prompt_opened.emit(grotto_id.strip_edges().to_lower())


func _open_entry_prompt() -> void:
	_close_prompt(false)

	var layer := CanvasLayer.new()
	layer.name = "GrottoEntryPrompt"
	layer.layer = 86
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	_prompt_layer = layer

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 24.0
	panel.offset_right = -24.0
	panel.offset_top = -80.0
	panel.offset_bottom = -12.0
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	root.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var fnt: Font = pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font()
	var prompt_lbl := Label.new()
	var clue_suffix := " (A faint amber shimmer drifts from inside!)" if is_occupied() else ""
	prompt_lbl.text = "There's a narrow fissure between the rocks... Squeeze through?%s" % clue_suffix
	prompt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt_lbl.add_theme_font_override("font", fnt)
	prompt_lbl.add_theme_font_size_override("font_size", 7)
	prompt_lbl.add_theme_color_override("font_color", Color("#FFF6E0"))
	vbox.add_child(prompt_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 8)
	vbox.add_child(btn_row)

	var yes_btn := Button.new()
	yes_btn.name = "YesButton"
	yes_btn.text = "YES [E]"
	yes_btn.custom_minimum_size = Vector2(72.0, 18.0)
	yes_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(yes_btn, fnt, 6, true, false)
	yes_btn.pressed.connect(func() -> void: confirm_enter_grotto(_active_player))
	btn_row.add_child(yes_btn)

	var no_btn := Button.new()
	no_btn.name = "NoButton"
	no_btn.text = "NO [ESC]"
	no_btn.custom_minimum_size = Vector2(76.0, 18.0)
	no_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(no_btn, fnt, 6, false, true)
	no_btn.pressed.connect(cancel_prompt)
	btn_row.add_child(no_btn)

	yes_btn.grab_focus()


func _input(event: InputEvent) -> void:
	if not is_instance_valid(_prompt_layer) or _is_entering:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		get_viewport().set_input_as_handled()
		var selected := get_viewport().gui_get_focus_owner()
		if is_instance_valid(selected) and selected.name == &"NoButton":
			cancel_prompt()
		else:
			confirm_enter_grotto()
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel_prompt()


func cancel_prompt() -> void:
	BattleSFX.play_cue("cancel", self)
	_close_prompt(true)


func confirm_enter_grotto(player_node: OverworldPlayer = null) -> void:
	if _is_entering:
		return
	_is_entering = true
	var actor := player_node if is_instance_valid(player_node) else _active_player
	_close_prompt(false)

	if is_instance_valid(actor):
		actor.set_movement_locked(true)

	var clean_gid := grotto_id.strip_edges().to_lower()
	if clean_gid.is_empty():
		clean_gid = "grotto_triassic_ridge"

	# Bookmark exact exterior exit point so leaving the Hollow restores this fissure cleanly
	var cur_scene_path := fallback_overworld_scene
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		var sp := get_tree().current_scene.scene_file_path
		if not sp.is_empty():
			cur_scene_path = sp
	var exit_pos := global_position + exit_return_offset
	GameState.set_last_building_exit(cur_scene_path, exit_pos, Vector2.DOWN, clean_gid, false)
	GameState.active_grotto_id = clean_gid

	BattleSFX.play_cue("door_enter", self)
	grotto_entered.emit(clean_gid, grotto_scene_path)

	if perform_scene_change and not grotto_scene_path.is_empty():
		await GameState.transition_to_scene(grotto_scene_path, "", fade_duration)
	else:
		if is_instance_valid(actor):
			actor.set_movement_locked(false)
	_is_entering = false


func _close_prompt(unlock_player: bool) -> void:
	if is_instance_valid(_prompt_layer):
		_prompt_layer.queue_free()
	_prompt_layer = null
	if unlock_player and is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
		_active_player = null


func _show_locked_toast(msg: String) -> void:
	if is_instance_valid(_toast_layer):
		_toast_layer.queue_free()
	var layer := CanvasLayer.new()
	layer.layer = 85
	add_child(layer)
	_toast_layer = layer

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 36.0
	panel.offset_right = -36.0
	panel.offset_top = -54.0
	panel.offset_bottom = -16.0
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 6.0, 10.0, 6.0))
	layer.add_child(panel)

	var lbl := Label.new()
	lbl.text = msg
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(lbl, 8, Color(0.98, 0.90, 0.84))
	panel.add_child(lbl)

	if is_inside_tree() and is_instance_valid(layer):
		var close_toast := func() -> void:
			if is_instance_valid(layer):
				layer.queue_free()
			if _toast_layer == layer:
				_toast_layer = null
		var l_tw := layer.create_tween()
		l_tw.tween_interval(2.0)
		l_tw.tween_callback(close_toast)
		HD2DDialogueBox.attach_dismiss_on_confirm(layer, l_tw, close_toast)


func _draw() -> void:
	if entrance_texture != null:
		_draw_amber_glint_overlay()
		return

	var occ := is_occupied()
	var pulse := 0.55 + 0.45 * sin(_anim_t * (4.4 if occ else 2.2))
	var glow_alpha := (0.68 if _player_near else 0.42) * pulse if occ else 0.16 * pulse

	# Dark recessed shadow cavity (narrow Gen 5 hidden cleft)
	draw_rect(Rect2(-12.0, -14.0, 24.0, 24.0), Color(0.04, 0.04, 0.06, 0.92))
	draw_rect(Rect2(-5.0, -12.0, 10.0, 20.0), Color(0.01, 0.01, 0.02, 1.0))

	match entrance_style:
		"fern_arch":
			# Twin prehistoric emerald fern pillars flanking the narrow dark cleft
			var left_fern := PackedVector2Array([Vector2(-15, 10), Vector2(-13, -14), Vector2(-4, -12), Vector2(-5, 10)])
			var right_fern := PackedVector2Array([Vector2(5, 10), Vector2(4, -12), Vector2(13, -14), Vector2(15, 10)])
			draw_colored_polygon(left_fern, Color(0.11, 0.34, 0.22))
			draw_colored_polygon(right_fern, Color(0.11, 0.34, 0.22))
			draw_polyline(left_fern, Color(0.30, 0.72, 0.44), 1.0, true)
			draw_polyline(right_fern, Color(0.30, 0.72, 0.44), 1.0, true)
		"storm_glass_crack":
			# Cracked titanium & cyan storm-glass research panels framing the breach
			draw_rect(Rect2(-15.0, -14.0, 10.0, 24.0), Color(0.14, 0.22, 0.30))
			draw_rect(Rect2(5.0, -14.0, 10.0, 24.0), Color(0.14, 0.22, 0.30))
			draw_rect(Rect2(-15.0, -14.0, 10.0, 24.0), Color(0.24, 0.86, 0.98, 0.75), false, 1.0)
			draw_rect(Rect2(5.0, -14.0, 10.0, 24.0), Color(0.24, 0.86, 0.98, 0.75), false, 1.0)
			draw_line(Vector2(-13.0, -8.0), Vector2(-6.0, -2.0), Color(0.55, 0.95, 1.0, 0.7), 1.0)
			draw_line(Vector2(12.0, -6.0), Vector2(6.0, 2.0), Color(0.55, 0.95, 1.0, 0.7), 1.0)
		_: # basalt_fissure
			# Carved volcanic basalt pillars flanking the narrow fissure
			var left_rock := PackedVector2Array([Vector2(-15, 10), Vector2(-14, -14), Vector2(-5, -13), Vector2(-4, 10)])
			var right_rock := PackedVector2Array([Vector2(4, 10), Vector2(5, -13), Vector2(14, -14), Vector2(15, 10)])
			draw_colored_polygon(left_rock, Color(0.18, 0.19, 0.24))
			draw_colored_polygon(right_rock, Color(0.18, 0.19, 0.24))
			draw_line(Vector2(-10.0, -10.0), Vector2(-8.0, 6.0), Color(0.95, 0.62, 0.18, 0.45 + glow_alpha * 0.4), 1.2)
			draw_line(Vector2(10.0, -10.0), Vector2(8.0, 6.0), Color(0.95, 0.62, 0.18, 0.45 + glow_alpha * 0.4), 1.2)
			draw_polyline(left_rock, Color(0.32, 0.35, 0.44), 1.0, true)
			draw_polyline(right_rock, Color(0.32, 0.35, 0.44), 1.0, true)

	_draw_amber_glint_overlay()


func _draw_amber_glint_overlay() -> void:
	if not is_unlocked():
		draw_line(Vector2(-8, -6), Vector2(8, 6), Color(0.45, 0.40, 0.44), 2.0)
		draw_line(Vector2(8, -6), Vector2(-8, 6), Color(0.45, 0.40, 0.44), 2.0)
		return
	var occ := is_occupied()
	var pulse := 0.55 + 0.45 * sin(_anim_t * (4.6 if occ else 2.2))
	var glow_a := (0.72 if _player_near else 0.40) * pulse if occ else 0.14 * pulse
	draw_circle(Vector2(0.0, -2.0), 5.0 if occ else 3.0, Color(1.0, 0.78, 0.26, glow_a))
	if occ and (_player_near or pulse > 0.75):
		var s := 4.5 * pulse
		draw_line(Vector2(-s, -3.0), Vector2(s, -3.0), Color(1.0, 0.94, 0.68, glow_a + 0.2), 1.2)
		draw_line(Vector2(0.0, -3.0 - s), Vector2(0.0, -3.0 + s), Color(1.0, 0.94, 0.68, glow_a + 0.2), 1.2)


func _make_box_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(pad)
	return sb


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)


func _style_button(btn: Button, bg: Color, border: Color) -> void:
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 8)
	btn.add_theme_stylebox_override("normal", _make_box_style(bg, border.darkened(0.25), 1, 4))
	btn.add_theme_stylebox_override("hover", _make_box_style(bg.lightened(0.15), border, 2, 4))
	btn.add_theme_stylebox_override("focus", _make_box_style(bg.lightened(0.18), border, 2, 4))
	btn.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
