class_name ProgressionGate
extends StaticBody2D

## Reusable StaticBody2D barrier gated by GameState story flags and/or cleared Apex Trials.
## Automatically connects to GameState.story_flag_changed and GameState.apex_trial_cleared
## to disable collision and open the moment requirements are met.

signal gate_opened(gate_id: String)
signal gate_blocked(message: String)

@export var gate_id: String = ""
@export var required_flag: String = ""
@export var required_trials_count: int = 0
@export var blocked_message: String = "The path ahead is sealed until you earn more Apex Emblems!"
@export var callout_font: Font

var _was_unlocked: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Layer 2: Progression Barriers / Gates
	collision_layer = 2
	collision_mask = 0
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("progression_gates"):
		add_to_group("progression_gates")

	if not GameState.story_flag_changed.is_connected(_on_story_flag_changed):
		GameState.story_flag_changed.connect(_on_story_flag_changed)
	if not GameState.apex_trial_cleared.is_connected(_on_apex_trial_cleared):
		GameState.apex_trial_cleared.connect(_on_apex_trial_cleared)

	refresh_gate_state()
	queue_redraw()


func _draw() -> void:
	if get_child_count() > 1:
		return
	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	var sz := Vector2(64.0, 12.0)
	if col != null and col.shape is RectangleShape2D:
		sz = (col.shape as RectangleShape2D).size
	var half := sz * 0.5
	draw_rect(Rect2(-half, sz), Color(1.0, 0.34, 0.24, 0.34), true)
	draw_rect(Rect2(-half, sz), Color(1.0, 0.72, 0.22, 0.92), false, 1.5)
	draw_rect(Rect2(-half.x - 4.0, -half.y - 3.0, 6.0, sz.y + 6.0), Color(0.16, 0.20, 0.28), true)
	draw_rect(Rect2(half.x - 2.0, -half.y - 3.0, 6.0, sz.y + 6.0), Color(0.16, 0.20, 0.28), true)


func _exit_tree() -> void:
	if GameState.story_flag_changed.is_connected(_on_story_flag_changed):
		GameState.story_flag_changed.disconnect(_on_story_flag_changed)
	if GameState.apex_trial_cleared.is_connected(_on_apex_trial_cleared):
		GameState.apex_trial_cleared.disconnect(_on_apex_trial_cleared)


func _on_story_flag_changed(_key: String, _value: Variant) -> void:
	refresh_gate_state()


func _on_apex_trial_cleared(_trial_id: String, _emblem_name: String, _new_level_cap: int) -> void:
	refresh_gate_state()


func is_unlocked() -> bool:
	if not required_flag.strip_edges().is_empty():
		var val: Variant = GameState.get_flag(required_flag, false)
		if val is bool:
			if not bool(val):
				return false
		elif val == null or str(val).is_empty():
			return false

	if required_trials_count > 0 and GameState.get_cleared_trials_count() < required_trials_count:
		return false

	return true


func refresh_gate_state() -> void:
	var unlocked := is_unlocked()
	visible = not unlocked
	_set_collisions_disabled(unlocked)

	if unlocked and not _was_unlocked:
		_was_unlocked = true
		gate_opened.emit(gate_id)
	elif not unlocked:
		_was_unlocked = false


func _set_collisions_disabled(disabled_state: bool) -> void:
	for child in get_children():
		if child is CollisionShape2D:
			(child as CollisionShape2D).set_deferred("disabled", disabled_state)
		elif child is CollisionPolygon2D:
			(child as CollisionPolygon2D).set_deferred("disabled", disabled_state)


func interact(_player: OverworldPlayer = null) -> void:
	if is_unlocked():
		refresh_gate_state()
		return
	BattleSFX.play_cue("cancel", self)
	_spawn_callout(blocked_message, Color(1.0, 0.56, 0.36))
	gate_blocked.emit(blocked_message)


func _spawn_callout(text: String, color: Color) -> void:
	if not is_inside_tree():
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.position = Vector2(-84, -34)
	lbl.custom_minimum_size = Vector2(168, 0)
	lbl.z_index = 40
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.07))
	lbl.add_theme_constant_override("outline_size", 2)
	if callout_font != null:
		lbl.add_theme_font_override("font", callout_font)
	add_child(lbl)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "position:y", lbl.position.y - 16.0, 1.05)
	tween.tween_property(lbl, "modulate:a", 0.0, 1.05)
	tween.chain().tween_callback(lbl.queue_free)
