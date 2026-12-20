class_name BedInteractable
extends StaticBody2D

## Pokémon-style Interactive Bed for Player's Bedroom 2F and route Rest Cabins.
##  - [E] opens a crisp Gen 5 obsidian-and-amber Yes / No prompt: "Rest in bed for a while?"
##  - On YES: hops OverworldPlayer onto the bed/blanket, fades smoothly to black,
##    plays the gentle Pokémon heal chime, fully heals the party (HP + statuses),
##    advances Berry Tree regrowth by +1 step, fades back in, hops beside the bed,
##    and displays "You and your team feel completely refreshed!".

signal sleep_prompt_opened(bed: BedInteractable)
signal sleep_completed(bed: BedInteractable, regrown_trees: int)

@export var bed_id: String = "bed_default"
@export var bed_title: String = "COZY BED"
@export var bed_size: Vector2 = Vector2(48.0, 34.0)
@export var sleep_pos_offset: Vector2 = Vector2(0.0, -2.0)
@export var wake_pos_offset: Vector2 = Vector2(36.0, 2.0)
@export var draw_2d_bed: bool = false
@export var pixel_font: Font

var _col: CollisionShape2D = null
var _prompt_layer: CanvasLayer = null
var _fade_layer: CanvasLayer = null
var _banner_layer: CanvasLayer = null
var _busy: bool = false
var _active_player: OverworldPlayer = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 2
	collision_mask = 0
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("beds"):
		add_to_group("beds")
	_ensure_collider()


func _ensure_collider() -> void:
	_col = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _col == null:
		_col = CollisionShape2D.new()
		_col.name = "CollisionShape2D"
		var shape := RectangleShape2D.new()
		shape.size = bed_size
		_col.shape = shape
		add_child(_col)


func get_safe_wake_world_pos() -> Vector2:
	return global_position + wake_pos_offset


func get_bed_world_rect() -> Rect2:
	return Rect2(global_position - bed_size * 0.5, bed_size)


func interact(player: OverworldPlayer = null) -> void:
	if _busy:
		return
	if player != null and is_instance_valid(player) and (player.is_sitting or player.is_sleeping):
		return
	_active_player = player
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -4.0)
	_open_choice_prompt()
	sleep_prompt_opened.emit(self)


func _open_choice_prompt() -> void:
	if is_instance_valid(_prompt_layer):
		_prompt_layer.queue_free()
	_prompt_layer = CanvasLayer.new()
	_prompt_layer.name = "BedRestPromptLayer"
	_prompt_layer.layer = 82
	add_child(_prompt_layer)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.35)
	_prompt_layer.add_child(dim)

	var panel := PanelContainer.new()
	panel.position = Vector2(36.0, 126.0)
	panel.size = Vector2(312.0, 96.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.14, 0.97)
	sb.border_color = Color(1.0, 0.78, 0.24)
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(7)
	panel.add_theme_stylebox_override("panel", sb)
	_prompt_layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)

	var clock_str := TimeOfDayManager.get_formatted_clock() if TimeOfDayManager != null else "10:00"
	var phase_str := TimeOfDayManager.get_phase_display_label() if TimeOfDayManager != null else "DAY"
	var lbl := Label.new()
	lbl.text = "Rest in bed?  (%s • %s)" % [clock_str, phase_str]
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.88))
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	vb.add_child(lbl)

	var morning_btn := _make_choice_btn("Rest until Morning (08:00)", Color(0.16, 0.26, 0.18), Color(1.0, 0.82, 0.34))
	var night_btn := _make_choice_btn("Rest until Night (20:30)", Color(0.13, 0.16, 0.30), Color(0.56, 0.72, 1.0))
	var cancel_btn := _make_choice_btn("Cancel", Color(0.22, 0.12, 0.14), Color(0.86, 0.38, 0.42))
	for b_c in [morning_btn, night_btn, cancel_btn]:
		b_c.custom_minimum_size = Vector2(228.0, 19.0)
		b_c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	morning_btn.pressed.connect(func() -> void:
		_close_choice_prompt()
		execute_sleep_sequence(_active_player, false, 8.0)
	)
	night_btn.pressed.connect(func() -> void:
		_close_choice_prompt()
		execute_sleep_sequence(_active_player, false, 20.5)
	)
	cancel_btn.pressed.connect(func() -> void:
		_close_choice_prompt()
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -4.0)
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(false)
	)
	vb.add_child(morning_btn)
	vb.add_child(night_btn)
	vb.add_child(cancel_btn)

	UIFocusHelper.ensure_focus_mode_all([morning_btn, night_btn, cancel_btn])
	UIFocusHelper.wire_vertical_list([morning_btn, night_btn, cancel_btn], true)
	UIFocusHelper.focus_first_valid([morning_btn, night_btn, cancel_btn], 0)


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_prompt_layer) and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_choice_prompt()
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -4.0)
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(false)


func _close_choice_prompt() -> void:
	if is_instance_valid(_prompt_layer):
		_prompt_layer.queue_free()
		_prompt_layer = null


func execute_sleep_sequence(player: OverworldPlayer = null, instant_for_qa: bool = false, target_hour: float = -1.0) -> int:
	if _busy:
		return 0
	_busy = true
	_close_choice_prompt()
	var pl := player if is_instance_valid(player) else _active_player
	var sleep_pos := global_position + sleep_pos_offset
	var wake_pos := get_safe_wake_world_pos()

	if is_instance_valid(_col):
		_col.set_deferred("disabled", true)
		_col.disabled = true

	if is_instance_valid(pl):
		pl.is_sleeping = true
		pl.set_movement_locked(true)
		pl.bed_sleep_changed.emit(true)
		if is_inside_tree() and not instant_for_qa:
			var mid := (pl.global_position + sleep_pos) * 0.5 + Vector2(0.0, -8.0)
			var hop_in := create_tween()
			hop_in.tween_property(pl, "global_position", mid, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			hop_in.tween_property(pl, "global_position", sleep_pos, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			await hop_in.finished
			pl.set_facing(Vector2.DOWN)
		else:
			pl.global_position = sleep_pos
			pl.set_facing(Vector2.DOWN)

	# Smooth fade-to-black + gentle Pokémon heal chime
	var fade_rect: ColorRect = null
	if is_inside_tree() and not instant_for_qa:
		_fade_layer = CanvasLayer.new()
		_fade_layer.name = "BedSleepFadeLayer"
		_fade_layer.layer = 96
		add_child(_fade_layer)
		fade_rect = ColorRect.new()
		fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		fade_rect.color = Color(0.02, 0.02, 0.05, 0.0)
		_fade_layer.add_child(fade_rect)
		var f_in := create_tween()
		f_in.tween_property(fade_rect, "color:a", 1.0, 0.42).set_trans(Tween.TRANS_SINE)
		await f_in.finished

	if AudioManager != null:
		AudioManager.play_jingle("heal_party")

	# Fully heal party HP + status conditions, advance Berry Tree regrowth, & shift world clock if requested!
	var regrown: int = 0
	if GameState != null:
		if not GameState.party.is_empty():
			GameState.heal_full_party(false)
		regrown = GameState.advance_berry_regrowth_step(1)
		GameState.medbay_2f_challengers_refreshed_at = -999
	if target_hour >= 0.0 and TimeOfDayManager != null:
		var prev_hour := TimeOfDayManager.get_world_time_hours()
		TimeOfDayManager.set_world_time(target_hour, true)
		if target_hour <= 12.0 and prev_hour >= target_hour and GameState != null:
			GameState.on_day_rollover_pokerus(false)
			TimeOfDayManager.day_rolled_over.emit()
	if WeatherManager != null:
		WeatherManager.on_player_rested()

	if is_inside_tree() and not instant_for_qa:
		await get_tree().create_timer(0.85).timeout
		if is_instance_valid(fade_rect):
			var f_out := create_tween()
			f_out.tween_property(fade_rect, "color:a", 0.0, 0.42).set_trans(Tween.TRANS_SINE)
			await f_out.finished
		if is_instance_valid(_fade_layer):
			_fade_layer.queue_free()
			_fade_layer = null

	# Hop safely beside the bed BEFORE re-enabling bed collision!
	if is_instance_valid(pl):
		if is_inside_tree() and not instant_for_qa:
			var mid_out := (pl.global_position + wake_pos) * 0.5 + Vector2(0.0, -7.0)
			var hop_out := create_tween()
			hop_out.tween_property(pl, "global_position", mid_out, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			hop_out.tween_property(pl, "global_position", wake_pos, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			await hop_out.finished
		else:
			pl.global_position = wake_pos
		pl.is_sleeping = false
		pl.bed_sleep_changed.emit(false)
		pl.set_movement_locked(false)

	if is_instance_valid(_col):
		_col.set_deferred("disabled", false)
		_col.disabled = false

	_busy = false
	if not instant_for_qa:
		var wake_msg := "You and your team feel completely refreshed!"
		if target_hour >= 19.5 or (target_hour >= 0.0 and target_hour < 5.5):
			wake_msg = "Night has fallen (20:30)! Your team is refreshed—nocturnal species are stirring outside."
		elif target_hour >= 5.5 and target_hour <= 10.0:
			wake_msg = "Good morning (08:00)! You and your team feel completely refreshed!"
		_show_wake_banner(wake_msg)
	sleep_completed.emit(self, regrown)
	return regrown


func _show_wake_banner(message: String) -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(_banner_layer):
		_banner_layer.queue_free()
	_banner_layer = CanvasLayer.new()
	_banner_layer.layer = 80
	add_child(_banner_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(26.0, 184.0)
	panel.size = Vector2(332.0, 42.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.14, 0.96)
	sb.border_color = Color(0.36, 0.94, 0.64)
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	_banner_layer.add_child(panel)

	var lbl := Label.new()
	lbl.text = message
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", Color(0.96, 0.98, 0.90))
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	panel.add_child(lbl)

	var tw := create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(panel, "modulate:a", 0.0, 0.25)
	tw.tween_callback(func() -> void:
		if is_instance_valid(_banner_layer):
			_banner_layer.queue_free()
	)


func _make_choice_btn(label_text: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(68.0, 22.0)
	btn.add_theme_font_size_override("font_size", 7)
	btn.add_theme_color_override("font_color", Color(0.98, 0.98, 0.94))
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	btn.add_theme_stylebox_override("normal", sb)
	var hsb := sb.duplicate() as StyleBoxFlat
	hsb.bg_color = bg.lightened(0.14)
	hsb.border_color = Color(1.0, 0.94, 0.56)
	btn.add_theme_stylebox_override("hover", hsb)
	btn.add_theme_stylebox_override("focus", hsb)
	return btn


func _draw() -> void:
	if not draw_2d_bed:
		return
	var hw := bed_size.x * 0.5
	var hh := bed_size.y * 0.5
	# Cozy 2D rest-cabin wooden bed with warm amber quilt & crisp pillow
	draw_rect(Rect2(-hw, -hh, bed_size.x, bed_size.y), Color(0.24, 0.15, 0.09), true)
	draw_rect(Rect2(-hw + 2.0, -hh + 2.0, bed_size.x - 4.0, bed_size.y - 4.0), Color(0.88, 0.84, 0.76), true)
	draw_rect(Rect2(-hw + 3.0, -hh + 3.0, bed_size.x - 6.0, 9.0), Color(0.96, 0.94, 0.88), true)
	draw_rect(Rect2(-hw + 2.0, -hh + 13.0, bed_size.x - 4.0, bed_size.y - 15.0), Color(0.76, 0.28, 0.18), true)
	draw_line(Vector2(-hw + 2.0, -hh + 13.0), Vector2(hw - 2.0, -hh + 13.0), Color(0.96, 0.78, 0.28), 2.0)
