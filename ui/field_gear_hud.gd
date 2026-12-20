class_name FieldGearHUD
extends CanvasLayer

## Lightweight Gen 5 Paleo-Tech HUD overlay for Field Traversal Gear:
##  1. Contextual Action Pill (bottom-center): appears when OverworldPlayer's InteractRay
##     detects a BreakableBasaltWall, ThermalLiquidZone shoreline, or ConduitGrappleAnchor
##     ([E] SONIC BREAKER / [E] THERMAL SKIMMER / [E] CONDUIT GRAPPLE — dimmed with lock icon if locked).
##  2. Unlock Toast (top-center slide-in): listens to GameState.field_gear_unlocked and slides in
##     a storm-glass banner ("FIELD GEAR UNLOCKED: THERMAL SKIMMER") with icon badge & usage tip.

signal pill_updated(is_visible: bool, gear_id: String, unlocked: bool)
signal unlock_toast_shown(gear_id: String, display_name: String)

@export var interact_key_label: String = "E"
@export var toast_hold_sec: float = 3.2
@export var pixel_font: Font

var _player: OverworldPlayer = null
var _root: Control = null

var _pill_panel: PanelContainer = null
var _pill_prompt: InputPromptPill = null
var _pill_label: Label = null
var _pill_gear_id: String = ""
var _pill_unlocked: bool = false

var _toast_panel: PanelContainer = null
var _toast_icon: _GearIconBadge = null
var _toast_title_lbl: Label = null
var _toast_tip_lbl: Label = null
var _toast_queue: Array[Dictionary] = []
var _is_showing_toast: bool = false
var _toast_tween: Tween = null


func _ready() -> void:
	layer = 55 # Above overworld & battle overlays, cleanly below OverworldPauseMenu (layer 60)
	process_mode = Node.PROCESS_MODE_ALWAYS
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	if not is_in_group("field_gear_huds"):
		add_to_group("field_gear_huds")

	_build_ui()
	_resolve_and_bind_player()

	if not GameState.field_gear_unlocked.is_connected(_on_field_gear_unlocked):
		GameState.field_gear_unlocked.connect(_on_field_gear_unlocked)
	if not GameState.pause_menu_visibility_changed.is_connected(_on_pause_visibility_changed):
		GameState.pause_menu_visibility_changed.connect(_on_pause_visibility_changed)
	if is_instance_valid(_root):
		_root.visible = not GameState.is_pause_menu_open

	refresh_contextual_pill()


func _exit_tree() -> void:
	if GameState.field_gear_unlocked.is_connected(_on_field_gear_unlocked):
		GameState.field_gear_unlocked.disconnect(_on_field_gear_unlocked)
	if GameState.pause_menu_visibility_changed.is_connected(_on_pause_visibility_changed):
		GameState.pause_menu_visibility_changed.disconnect(_on_pause_visibility_changed)
	_unbind_player()
	if is_instance_valid(_toast_tween):
		_toast_tween.kill()


func _on_pause_visibility_changed(is_open: bool) -> void:
	if is_instance_valid(_root):
		_root.visible = not is_open


func bind_player(p_player: OverworldPlayer) -> void:
	_unbind_player()
	_player = p_player
	if is_instance_valid(_player):
		if not _player.contextual_interactable_changed.is_connected(_on_contextual_target_changed):
			_player.contextual_interactable_changed.connect(_on_contextual_target_changed)
	refresh_contextual_pill()


func _unbind_player() -> void:
	if is_instance_valid(_player):
		if _player.contextual_interactable_changed.is_connected(_on_contextual_target_changed):
			_player.contextual_interactable_changed.disconnect(_on_contextual_target_changed)
	_player = null


func _resolve_and_bind_player() -> void:
	if is_instance_valid(_player):
		return
	if is_inside_tree() and get_tree() != null:
		var found := get_tree().get_first_node_in_group("player")
		if found is OverworldPlayer:
			bind_player(found as OverworldPlayer)


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "FieldGearRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)

	# 1. Bottom-Center Contextual Action Pill
	var pill_holder := CenterContainer.new()
	pill_holder.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	pill_holder.offset_top = -34.0
	pill_holder.offset_bottom = -8.0
	pill_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(pill_holder)

	_pill_panel = PanelContainer.new()
	_pill_panel.name = "ContextualActionPill"
	_pill_panel.visible = false
	_pill_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pill_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.06, 0.08, 0.13, 0.94), Color(0.20, 0.94, 1.0), 2, 5))
	pill_holder.add_child(_pill_panel)

	var pill_row := HBoxContainer.new()
	pill_row.alignment = BoxContainer.ALIGNMENT_CENTER
	pill_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill_row.add_theme_constant_override("separation", 4)
	_pill_panel.add_child(pill_row)

	_pill_prompt = InputPromptPill.new()
	_pill_prompt.name = "InteractPromptPill"
	_pill_prompt.configure("interact", "", Color(0.20, 0.94, 1.0), interact_key_label, "A", false, pixel_font)
	pill_row.add_child(_pill_prompt)

	_pill_label = Label.new()
	_pill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_pill_label, 8, Color(0.96, 0.98, 1.0))
	pill_row.add_child(_pill_label)

	# 2. Top-Center Slide-In Unlock Toast
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "GearUnlockToast"
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_toast_panel.offset_left = 36.0
	_toast_panel.offset_right = -36.0
	_toast_panel.offset_top = -64.0
	_toast_panel.offset_bottom = -8.0
	_toast_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.06, 0.09, 0.14, 0.97), Color(1.0, 0.78, 0.24), 2, 7))
	_root.add_child(_toast_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	_toast_panel.add_child(hbox)

	_toast_icon = _GearIconBadge.new()
	_toast_icon.custom_minimum_size = Vector2(26.0, 26.0)
	_toast_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hbox.add_child(_toast_icon)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 2)
	hbox.add_child(text_col)

	_toast_title_lbl = Label.new()
	_style_label(_toast_title_lbl, 8, Color(1.0, 0.90, 0.42))
	text_col.add_child(_toast_title_lbl)

	_toast_tip_lbl = Label.new()
	_toast_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_toast_tip_lbl, 7, Color(0.84, 0.92, 0.98))
	text_col.add_child(_toast_tip_lbl)


func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		_resolve_and_bind_player()


func _on_contextual_target_changed(target: Object) -> void:
	_apply_pill_for_target(target)


func refresh_contextual_pill() -> void:
	if not is_instance_valid(_player):
		_resolve_and_bind_player()
	var target: Object = _player.get_detected_interactable() if is_instance_valid(_player) else null
	_apply_pill_for_target(target)


func _apply_pill_for_target(target: Object) -> void:
	if not is_instance_valid(_pill_panel) or not is_instance_valid(_pill_label):
		return

	if target == null or not is_instance_valid(target) or not target.has_method("get_field_gear_prompt_info"):
		var was_vis := _pill_panel.visible
		_pill_panel.visible = false
		_pill_gear_id = ""
		_pill_unlocked = false
		if was_vis:
			pill_updated.emit(false, "", false)
		return

	var info_raw: Variant = target.call("get_field_gear_prompt_info")
	if not (info_raw is Dictionary) or (info_raw as Dictionary).is_empty():
		_pill_panel.visible = false
		_pill_gear_id = ""
		_pill_unlocked = false
		return

	var info: Dictionary = info_raw as Dictionary
	var gear_id: String = str(info.get("gear_id", "")).strip_edges().to_lower()
	var action_label: String = str(info.get("action_label", gear_id.replace("_", " ").to_upper()))
	var unlocked: bool = bool(info.get("unlocked", GameState.has_field_gear(gear_id)))
	var meta: Dictionary = GameState.get_field_gear_data(gear_id)
	var accent: Color = meta.get("accent_color", Color(0.20, 0.94, 1.0)) as Color

	_pill_gear_id = gear_id
	_pill_unlocked = unlocked
	_pill_panel.visible = true

	if unlocked:
		if is_instance_valid(_pill_prompt):
			_pill_prompt.visible = true
			_pill_prompt.accent_color = accent
			_pill_prompt.refresh()
		_pill_label.text = action_label
		_pill_label.add_theme_color_override("font_color", Color(0.98, 0.98, 1.0))
		_pill_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.06, 0.10, 0.16, 0.96), accent, 2, 5))
		_pill_panel.modulate = Color.WHITE
	else:
		if is_instance_valid(_pill_prompt):
			_pill_prompt.visible = false
		_pill_label.text = "🔒 %s (LOCKED)" % action_label
		_pill_label.add_theme_color_override("font_color", Color(0.70, 0.74, 0.80))
		_pill_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.08, 0.09, 0.12, 0.90), Color(0.42, 0.46, 0.54), 1, 5))
		_pill_panel.modulate = Color(0.86, 0.86, 0.90, 0.78)

	pill_updated.emit(true, gear_id, unlocked)


func _on_field_gear_unlocked(gear_id: String, display_name: String) -> void:
	refresh_contextual_pill()
	_toast_queue.append({
		"gear_id": gear_id.strip_edges().to_lower(),
		"display_name": display_name,
	})
	if not _is_showing_toast:
		_show_next_unlock_toast()


func _show_next_unlock_toast() -> void:
	if _toast_queue.is_empty():
		_is_showing_toast = false
		return
	if not is_instance_valid(_toast_panel):
		_toast_queue.clear()
		_is_showing_toast = false
		return

	_is_showing_toast = true
	var req: Dictionary = _toast_queue.pop_front() as Dictionary
	var gear_id: String = str(req["gear_id"])
	var display_name: String = str(req["display_name"]).to_upper()
	var meta: Dictionary = GameState.get_field_gear_data(gear_id)
	var accent: Color = meta.get("accent_color", Color(1.0, 0.78, 0.24)) as Color
	var tip: String = str(meta.get("usage_tip", "Equipped automatically to your Trainer Utility Rig."))

	_toast_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.06, 0.09, 0.15, 0.98), accent, 2, 7))
	_toast_icon.configure(gear_id, accent)
	_toast_title_lbl.text = "FIELD GEAR UNLOCKED: %s" % display_name
	_toast_title_lbl.add_theme_color_override("font_color", accent.lightened(0.28))
	_toast_tip_lbl.text = tip
	_toast_panel.visible = true
	_toast_panel.offset_top = -64.0
	_toast_panel.offset_bottom = -8.0

	BattleSFX.play_cue("evolve", self)
	unlock_toast_shown.emit(gear_id, display_name)

	if is_instance_valid(_toast_tween):
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_toast_tween.set_parallel(true)
	_toast_tween.tween_property(_toast_panel, "offset_top", 10.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_property(_toast_panel, "offset_bottom", 66.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tween.chain().tween_interval(maxf(0.4, toast_hold_sec))
	_toast_tween.chain().set_parallel(true)
	_toast_tween.tween_property(_toast_panel, "offset_top", -64.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_toast_tween.tween_property(_toast_panel, "offset_bottom", -8.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_toast_tween.chain().tween_callback(func() -> void:
		if is_instance_valid(_toast_panel):
			_toast_panel.visible = false
		_show_next_unlock_toast()
	)


func is_pill_visible() -> bool:
	return is_instance_valid(_pill_panel) and _pill_panel.visible


func get_pill_text() -> String:
	if _pill_unlocked and is_instance_valid(_pill_prompt) and is_instance_valid(_pill_label):
		return "%s %s" % [_pill_prompt.get_formatted_text(), _pill_label.text]
	return _pill_label.text if is_instance_valid(_pill_label) else ""


func get_prompt_pill() -> InputPromptPill:
	return _pill_prompt


func is_pill_locked() -> bool:
	return is_pill_visible() and not _pill_unlocked


func is_toast_visible() -> bool:
	return is_instance_valid(_toast_panel) and _toast_panel.visible


func get_toast_title() -> String:
	return _toast_title_lbl.text if is_instance_valid(_toast_title_lbl) else ""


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


class _GearIconBadge extends Control:
	var _gear_id: String = "sonic_breaker"
	var _accent: Color = Color(0.20, 0.94, 1.0)

	func configure(gear_id: String, accent: Color) -> void:
		_gear_id = gear_id
		_accent = accent
		queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.10, 0.13, 0.20))
		draw_rect(Rect2(Vector2.ZERO, size), _accent, false, 1.5)
		match _gear_id:
			"thermal_skimmer":
				var board := PackedVector2Array([c + Vector2(-8, 1), c + Vector2(0, -5), c + Vector2(8, 1), c + Vector2(0, 6)])
				draw_colored_polygon(board, _accent)
				draw_line(c + Vector2(-8, 7), c + Vector2(8, 7), Color(0.24, 0.94, 1.0), 1.4)
			"conduit_grapple":
				draw_line(c + Vector2(-7, 7), c + Vector2(5, -5), _accent, 2.0)
				draw_circle(c + Vector2(5, -5), 3.0, Color(0.24, 0.94, 1.0))
				draw_arc(c + Vector2(5, -5), 5.0, 0.0, TAU, 14, _accent, 1.2)
			_: # sonic_breaker
				draw_arc(c, 8.0, 0.0, TAU, 20, _accent, 1.8)
				draw_arc(c, 4.5, 0.0, TAU, 16, Color(0.84, 1.0, 1.0), 1.2)
				draw_circle(c, 1.8, _accent)
