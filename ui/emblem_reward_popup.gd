class_name EmblemRewardPopup
extends CanvasLayer

## Gen 5 Paleo-Tech Apex Trial Emblem Award & Level-Cap Unlock Ceremony Overlay.
## Procedurally draws a geometric metallic Emblem in the trial's emblem_color with
## a rotating holographic halo, diagonal shine sweep, animated Level-Cap ticker
## ("LEVEL CAP UNLOCKED: LV. 15 -> LV. 22"), and currency/relic reward strip.

signal dismissed

@export var pixel_font: Font

var _payload: Dictionary = {}
var _cap_label: Label = null
var _display_cap: float = 15.0
var _emblem_canvas: _MetallicEmblemCanvas = null
var _dismiss_btn: Button = null


func _init(reward_payload: Dictionary = {}, font: Font = null) -> void:
	_payload = reward_payload.duplicate(true)
	pixel_font = font
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_ui()
	_animate_level_cap_ticker()
	BattleSFX.play_cue("level_up", self)
	if is_instance_valid(_dismiss_btn):
		_dismiss_btn.grab_focus()


func dismiss() -> void:
	BattleSFX.play_cue("confirm", self)
	dismissed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	var pressed := event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")
	if not pressed and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		pressed = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	if pressed:
		get_viewport().set_input_as_handled()
		dismiss()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.80)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var emblem_col: Color = _payload.get("emblem_color", Color(0.28, 0.92, 0.46)) as Color
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(304.0, 0.0)
	panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.09, 0.16, 0.98), emblem_col, 2, 8))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	panel.add_child(vbox)

	var header := Label.new()
	header.text = "★  APEX TRIAL CLEARED!  ★"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(header, 10, Color(1.0, 0.90, 0.40))
	vbox.add_child(header)

	var emblem_lbl := Label.new()
	emblem_lbl.text = str(_payload.get("emblem_name", _payload.get("emblem", "APEX EMBLEM"))).to_upper()
	emblem_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(emblem_lbl, 9, emblem_col.lightened(0.22))
	vbox.add_child(emblem_lbl)

	# Procedural Geometric Metallic Emblem + Rotating Halo + Diagonal Shine
	_emblem_canvas = _MetallicEmblemCanvas.new()
	_emblem_canvas.emblem_color = emblem_col
	_emblem_canvas.custom_minimum_size = Vector2(120.0, 72.0)
	vbox.add_child(_emblem_canvas)

	# Animated Level Cap Ticker
	var prev_cap: int = int(_payload.get("prev_level_cap", GameState.BASE_LEVEL_CAP))
	var new_cap: int = int(_payload.get("new_level_cap", _payload.get("level_cap", GameState.get_current_level_cap())))
	_display_cap = float(prev_cap)

	_cap_label = Label.new()
	_cap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cap_label.text = "LEVEL CAP UNLOCKED: LV. %d -> LV. %d" % [prev_cap, prev_cap]
	_style_label(_cap_label, 8, Color(0.42, 0.96, 1.0))
	vbox.add_child(_cap_label)

	# Currency & TM/Relic Reward Strip
	var curr: int = int(_payload.get("reward_currency", 0))
	var item_id: String = str(_payload.get("reward_item_id", "")).replace("_", " ").to_upper()
	var reward_parts: PackedStringArray = []
	if curr > 0:
		reward_parts.append("+%dG" % curr)
	if not item_id.is_empty():
		reward_parts.append("REWARD: %s" % item_id)
	var reward_lbl := Label.new()
	reward_lbl.text = "   |   ".join(reward_parts) if not reward_parts.is_empty() else "EMBLEM RECORDED IN TRAINER CASE"
	reward_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(reward_lbl, 7, Color(0.95, 0.88, 0.56))
	vbox.add_child(reward_lbl)

	_dismiss_btn = Button.new()
	_dismiss_btn.text = "CONTINUE  ▶"
	_dismiss_btn.custom_minimum_size = Vector2(0.0, 20.0)
	if pixel_font != null:
		_dismiss_btn.add_theme_font_override("font", pixel_font)
	_dismiss_btn.add_theme_font_size_override("font_size", 8)
	_dismiss_btn.add_theme_stylebox_override("normal", _make_style(Color(0.11, 0.18, 0.28), emblem_col, 1, 3))
	_dismiss_btn.add_theme_stylebox_override("focus", _make_style(Color(0.18, 0.28, 0.42), Color(1.0, 0.88, 0.32), 2, 3))
	_dismiss_btn.pressed.connect(dismiss)
	vbox.add_child(_dismiss_btn)


func _animate_level_cap_ticker() -> void:
	var prev_cap: int = int(_payload.get("prev_level_cap", GameState.BASE_LEVEL_CAP))
	var new_cap: int = int(_payload.get("new_level_cap", _payload.get("level_cap", GameState.get_current_level_cap())))
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_method(func(v: float) -> void:
		if is_instance_valid(_cap_label):
			_cap_label.text = "LEVEL CAP UNLOCKED: LV. %d -> LV. %d" % [prev_cap, int(round(v))]
	, float(prev_cap), float(new_cap), 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _make_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.anti_aliasing = false
	s.set_border_width_all(border_w)
	s.set_content_margin_all(pad)
	return s


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)


class _MetallicEmblemCanvas extends Control:
	var emblem_color: Color = Color(0.28, 0.92, 0.46)
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var pulse := 0.70 + 0.30 * sin(_t * 4.0)
		var cyan := Color(0.22, 0.94, 1.0)

		# Rotating holographic halo behind emblem
		draw_circle(center, 28.0, Color(emblem_color.r, emblem_color.g, emblem_color.b, 0.16 * pulse))
		draw_arc(center, 31.0, _t * 1.1, _t * 1.1 + PI * 1.45, 32, Color(cyan.r, cyan.g, cyan.b, 0.78), 1.8)
		draw_arc(center, 24.0, -_t * 1.6, -_t * 1.6 + PI * 1.25, 26, Color(emblem_color.r, emblem_color.g, emblem_color.b, 0.85), 1.4)

		# Geometric metallic octagonal fossil emblem
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		for i in range(6):
			var ang := float(i) * (TAU / 6.0) - PI * 0.5
			outer.append(center + Vector2(cos(ang), sin(ang)) * 18.0)
			inner.append(center + Vector2(cos(ang), sin(ang)) * 11.0)
		draw_colored_polygon(outer, emblem_color.darkened(0.25))
		draw_colored_polygon(inner, emblem_color.lightened(0.28))
		draw_circle(center, 4.5, Color(1.0, 0.96, 0.74))

		# Periodic diagonal shine sweep across emblem
		var sweep := fmod(_t * 0.65, 1.0)
		if sweep < 0.35:
			var p := sweep / 0.35
			var sx := lerpf(center.x - 22.0, center.x + 22.0, p)
			draw_line(Vector2(sx - 6.0, center.y + 18.0), Vector2(sx + 6.0, center.y - 18.0), Color(1.0, 0.98, 0.86, 0.85), 3.0)
