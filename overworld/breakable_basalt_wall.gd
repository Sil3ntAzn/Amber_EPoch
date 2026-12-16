class_name BreakableBasaltWall
extends StaticBody2D

## Drop-in Breakable Basalt / Overgrown Prehistoric Fern barrier cleared with the Sonic Breaker
## (unlocked after Apex Trial 1 — Warden Taro).
## Permanently records cleared obstacle_id in GameState.collected_pickups unless
## respawn_on_zone_reload is true. Emits an expanding cyan _draw() sonic ring + shattering
## basalt/fern particle burst + SFX on shatter.

signal prompt_opened(obstacle_id: String)
signal obstacle_shattered(obstacle_id: String, obstacle_type: String)

@export_group("Obstacle Identity")
@export var obstacle_id: String = ""
@export_enum("basalt", "ferns") var obstacle_type: String = "basalt"
@export var respawn_on_zone_reload: bool = false
@export var auto_confirm_on_interact: bool = false
@export var auto_save_on_shatter: bool = true

@export_group("Visual Overrides")
@export var obstacle_size: Vector2 = Vector2(22.0, 20.0)
@export var obstacle_texture: Texture2D
@export var pixel_font: Font

var _col: CollisionShape2D = null
var _sprite: Sprite2D = null
var _prompt_layer: CanvasLayer = null
var _active_player: OverworldPlayer = null
var _anim_t: float = 0.0
var _is_shattering: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("breakable_obstacles"):
		add_to_group("breakable_obstacles")

	var clean_id := obstacle_id.strip_edges().to_lower()
	if not respawn_on_zone_reload and not clean_id.is_empty() and GameState.is_pickup_collected(clean_id):
		queue_free()
		return

	_ensure_structure()


func _exit_tree() -> void:
	_close_prompt(false)


func _ensure_structure() -> void:
	_col = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _col == null:
		_col = CollisionShape2D.new()
		_col.name = "CollisionShape2D"
		var shape := RectangleShape2D.new()
		shape.size = obstacle_size
		_col.shape = shape
		add_child(_col)

	if obstacle_texture != null:
		_sprite = get_node_or_null("ObstacleSprite") as Sprite2D
		if _sprite == null:
			_sprite = Sprite2D.new()
			_sprite.name = "ObstacleSprite"
			_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			add_child(_sprite)
		_sprite.texture = obstacle_texture


func get_field_gear_prompt_info() -> Dictionary:
	return {
		"gear_id": "sonic_breaker",
		"action_label": "SONIC BREAKER",
		"unlocked": GameState.has_field_gear("sonic_breaker"),
	}


func interact(player: OverworldPlayer = null) -> void:
	if _is_shattering or is_instance_valid(_prompt_layer):
		return

	if not GameState.has_field_gear("sonic_breaker"):
		BattleSFX.play_cue("cancel", self)
		var hint := (
			"Dense prehistoric ferns block the path. A Sonic Breaker could clear this."
			if obstacle_type == "ferns"
			else "Cracked basalt blocks the path. A Sonic Breaker could shatter this."
		)
		_show_hint_banner(hint, Color(0.88, 0.46, 0.42))
		return

	_active_player = player
	if auto_confirm_on_interact:
		shatter(player)
		return

	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)
	BattleSFX.play_cue("select", self)
	_open_confirm_prompt()
	prompt_opened.emit(obstacle_id.strip_edges().to_lower())


func _open_confirm_prompt() -> void:
	_close_prompt(false)

	var layer := CanvasLayer.new()
	layer.name = "SonicBreakerPrompt"
	layer.layer = 86
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	_prompt_layer = layer

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(root)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 28.0
	panel.offset_right = -28.0
	panel.offset_top = -78.0
	panel.offset_bottom = -12.0
	panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.06, 0.08, 0.13, 0.97), Color(0.20, 0.94, 1.0), 2, 8))
	root.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var lbl := Label.new()
	lbl.text = (
		"Use Sonic Breaker to clear these overgrown prehistoric ferns?"
		if obstacle_type == "ferns"
		else "Use Sonic Breaker to shatter this cracked basalt wall?"
	)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(lbl, 8, Color(0.97, 0.96, 0.90))
	vbox.add_child(lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	vbox.add_child(row)

	var yes_btn := Button.new()
	yes_btn.text = "YES"
	_style_button(yes_btn, Color(0.10, 0.24, 0.30), Color(0.20, 0.94, 1.0))
	yes_btn.pressed.connect(func() -> void: shatter(_active_player))
	row.add_child(yes_btn)

	var no_btn := Button.new()
	no_btn.text = "NO"
	_style_button(no_btn, Color(0.22, 0.12, 0.14), Color(0.78, 0.42, 0.44))
	no_btn.pressed.connect(cancel_prompt)
	row.add_child(no_btn)

	yes_btn.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(_prompt_layer):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel_prompt()


func cancel_prompt() -> void:
	BattleSFX.play_cue("cancel", self)
	_close_prompt(true)


func shatter(player: OverworldPlayer = null) -> void:
	if _is_shattering:
		return
	_is_shattering = true
	var actor := player if is_instance_valid(player) else _active_player
	_close_prompt(false)
	if is_instance_valid(actor):
		actor.set_movement_locked(false)

	var clean_id := obstacle_id.strip_edges().to_lower()
	if not respawn_on_zone_reload and not clean_id.is_empty():
		GameState.collected_pickups[clean_id] = true
		if auto_save_on_shatter:
			GameState.save_game()

	BattleSFX.play_cue("parry", self)
	BattleSFX.play_cue("hit", self)
	_spawn_sonic_ring_and_chunks()

	obstacle_shattered.emit(clean_id, obstacle_type)
	queue_free()


func _close_prompt(unlock_player: bool) -> void:
	if is_instance_valid(_prompt_layer):
		_prompt_layer.queue_free()
	_prompt_layer = null
	if unlock_player and is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
		_active_player = null


func _spawn_sonic_ring_and_chunks() -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	var host := get_parent()

	# 1. Expanding cyan _draw() sonic shockwave ring
	var ring := _SonicRingBurst.new()
	ring.global_position = global_position
	ring.z_index = 12
	host.add_child(ring)

	# 2. Shattering basalt / fern chunk particle burst
	var chunks := CPUParticles2D.new()
	chunks.global_position = global_position
	chunks.z_index = 11
	chunks.one_shot = true
	chunks.explosiveness = 0.94
	chunks.amount = 22
	chunks.lifetime = 0.55
	chunks.direction = Vector2(0.0, -1.0)
	chunks.spread = 145.0
	chunks.gravity = Vector2(0.0, 140.0)
	chunks.initial_velocity_min = 32.0
	chunks.initial_velocity_max = 78.0
	chunks.scale_amount_min = 2.0
	chunks.scale_amount_max = 4.0
	chunks.color = Color(0.24, 0.72, 0.36) if obstacle_type == "ferns" else Color(0.32, 0.34, 0.42)
	host.add_child(chunks)
	chunks.emitting = true

	if get_tree() != null:
		var chunks_ref: WeakRef = weakref(chunks)
		get_tree().create_timer(0.75).timeout.connect(func() -> void:
			var node: Variant = chunks_ref.get_ref()
			if node is Node and is_instance_valid(node):
				(node as Node).queue_free()
		, CONNECT_ONE_SHOT)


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
	panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.06, 0.08, 0.13, 0.96), border_col, 2, 6))
	layer.add_child(panel)

	var lbl := Label.new()
	lbl.text = msg
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(lbl, 8, Color(0.98, 0.94, 0.86))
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
	queue_redraw()


func _draw() -> void:
	if obstacle_texture != null:
		return
	var hw := obstacle_size.x * 0.5
	var hh := obstacle_size.y * 0.5
	var pulse := 0.55 + 0.45 * sin(_anim_t * 3.8)

	if obstacle_type == "ferns":
		# Dense tangled prehistoric fern barrier with subtle amber pollen flecks
		draw_circle(Vector2(0.0, 2.0), hw, Color(0.08, 0.28, 0.16))
		var frond_l := PackedVector2Array([Vector2(-hw, hh * 0.5), Vector2(-hw * 0.6, -hh), Vector2(0.0, -hh * 0.2), Vector2(-2.0, hh)])
		var frond_r := PackedVector2Array([Vector2(hw, hh * 0.5), Vector2(hw * 0.6, -hh), Vector2(0.0, -hh * 0.2), Vector2(2.0, hh)])
		draw_colored_polygon(frond_l, Color(0.16, 0.48, 0.26))
		draw_colored_polygon(frond_r, Color(0.18, 0.54, 0.30))
		draw_polyline(frond_l, Color(0.36, 0.84, 0.46), 1.1, true)
		draw_polyline(frond_r, Color(0.36, 0.84, 0.46), 1.1, true)
		draw_line(Vector2(-hw * 0.5, 0.0), Vector2(hw * 0.5, -3.0), Color(0.22, 0.94, 1.0, 0.35 * pulse), 1.2)
	else:
		# Cracked volcanic basalt monolith with glowing sonic fracture lines
		var rock := PackedVector2Array([
			Vector2(-hw, hh), Vector2(-hw * 0.92, -hh * 0.65), Vector2(-hw * 0.2, -hh),
			Vector2(hw * 0.65, -hh * 0.82), Vector2(hw, -hh * 0.1), Vector2(hw * 0.88, hh),
		])
		draw_colored_polygon(rock, Color(0.20, 0.21, 0.27))
		draw_polyline(rock, Color(0.38, 0.42, 0.52), 1.2, true)
		# Resonant fracture crack lines
		var crack_col := Color(0.22, 0.94, 1.0, 0.45 + 0.40 * pulse) if GameState.has_field_gear("sonic_breaker") else Color(0.06, 0.07, 0.10, 0.95)
		draw_line(Vector2(-hw * 0.4, -hh * 0.6), Vector2(1.0, 0.0), crack_col, 1.5)
		draw_line(Vector2(1.0, 0.0), Vector2(hw * 0.45, hh * 0.55), crack_col, 1.5)
		draw_line(Vector2(1.0, 0.0), Vector2(-hw * 0.35, hh * 0.5), crack_col, 1.2)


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
	btn.add_theme_stylebox_override("hover", _make_box_style(bg.lightened(0.16), border, 2, 4))
	btn.add_theme_stylebox_override("focus", _make_box_style(bg.lightened(0.18), border, 2, 4))
	btn.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))


class _SonicRingBurst extends Node2D:
	var _elapsed: float = 0.0
	const DURATION: float = 0.38

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= DURATION:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var prog: float = clampf(_elapsed / DURATION, 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - prog, 2.0)
		var rad: float = lerpf(6.0, 42.0, eased)
		var alpha: float = (1.0 - prog) * 0.92
		draw_arc(Vector2.ZERO, rad, 0.0, TAU, 36, Color(0.20, 0.94, 1.0, alpha), lerpf(3.2, 1.0, prog))
		draw_arc(Vector2.ZERO, maxf(2.0, rad * 0.62), 0.0, TAU, 28, Color(0.84, 1.0, 1.0, alpha * 0.72), 1.4)
