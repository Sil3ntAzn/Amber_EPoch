class_name BedInteractable
extends StaticBody2D

## Pokémon-style Interactive Bed for Player's Bedroom 2F and route Rest Cabins.
##  - [E] opens the unified HD-2D bronze-and-navy `RestBedDialog` (res://ui/rest_bed_dialog.tscn):
##      Header: `Rest in bed? (10:00 - DAY)`
##      Options: `[ Rest until Morning (08:00) ]`, `[ Rest until Night (20:30) ]`, `[ Cancel ]`
##  - On Morning / Night: hops OverworldPlayer onto the bed/quilt, fades smoothly to black
##    via `res://ui/fade_transition.tscn`, plays the gentle heal chime, fully heals the party
##    (HP + statuses), shifts TimeOfDayManager clock (triggering live ambient lighting crossfade),
##    advances Berry Tree regrowth by +1 step, fades back in, hops safely beside the bed,
##    and displays a refreshed wake banner.

signal sleep_prompt_opened(bed: BedInteractable)
signal sleep_completed(bed: BedInteractable, regrown_trees: int)

@export var bed_id: String = "bed_default"
@export var bed_title: String = "COZY BED"
@export var bed_size: Vector2 = Vector2(54.0, 36.0)
@export var sleep_pos_offset: Vector2 = Vector2(0.0, -2.0)
@export var wake_pos_offset: Vector2 = Vector2(36.0, 2.0)
@export var draw_2d_bed: bool = false
@export var pixel_font: Font
@export var bottom_hint_text: String = "[WASD] Move · [E] Interact · [STAIRS ->] 1F · [ESC] Menu"

var _col: CollisionShape2D = null
var _rest_dialog: RestBedDialog = null
var _fade_transition: FadeTransition = null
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


func get_active_rest_dialog() -> RestBedDialog:
	return _rest_dialog if is_instance_valid(_rest_dialog) else null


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
	_close_choice_prompt()
	var dlg := RestBedDialog.instantiate_in(self, pixel_font)
	if bed_title == "STAFF SOFA":
		dlg.rest_prompt = "Rest on the sofa?"
	dlg.bottom_hint_text = bottom_hint_text
	dlg.refresh_header_clock()
	dlg.morning_selected.connect(func() -> void:
		_close_choice_prompt()
		execute_sleep_sequence(_active_player, false, 8.0)
	)
	dlg.night_selected.connect(func() -> void:
		_close_choice_prompt()
		execute_sleep_sequence(_active_player, false, 20.5)
	)
	dlg.cancelled.connect(func() -> void:
		_close_choice_prompt()
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -4.0)
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(false)
	)
	_rest_dialog = dlg


func _close_choice_prompt() -> void:
	if is_instance_valid(_rest_dialog):
		_rest_dialog.queue_free()
		_rest_dialog = null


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

	# Smooth fade-to-black via reusable res://ui/fade_transition.tscn
	if is_inside_tree() and not instant_for_qa:
		if is_instance_valid(_fade_transition):
			_fade_transition.queue_free()
		_fade_transition = FadeTransition.instantiate_in(self)
		await _fade_transition.fade_to_black(0.42)

	if AudioManager != null:
		AudioManager.play_jingle("heal_party")

	# Fully heal party HP + status conditions, advance Berry Tree regrowth, & shift world clock!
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
		await get_tree().create_timer(0.65).timeout
		if is_instance_valid(_fade_transition):
			await _fade_transition.fade_from_black(0.42)
			_fade_transition.queue_free()
			_fade_transition = null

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
	panel.position = Vector2(26.0, 178.0)
	panel.size = Vector2(332.0, 42.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override(
		"panel",
		RestBedDialog._make_9patch_style(
			RestBedDialog.PANEL_TEX_PATH,
			12, 12, 8,
			Color("#101A33"), Color("#D6A24C")
		)
	)
	_banner_layer.add_child(panel)

	var lbl := Label.new()
	lbl.text = message
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", Color("#FFF6DC"))
	var fnt := pixel_font if pixel_font != null else (MesozoicUIStyle.get_pixel_font() if MesozoicUIStyle != null else null)
	if fnt != null:
		lbl.add_theme_font_override("font", fnt)
	panel.add_child(lbl)

	var banner_ref := _banner_layer
	var close_banner := func() -> void:
		if is_instance_valid(banner_ref):
			banner_ref.queue_free()
		if _banner_layer == banner_ref:
			_banner_layer = null
	var tw := create_tween()
	tw.tween_interval(2.4)
	tw.tween_property(panel, "modulate:a", 0.0, 0.25)
	tw.tween_callback(close_banner)
	HD2DDialogueBox.attach_dismiss_on_confirm(banner_ref, tw, close_banner)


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
