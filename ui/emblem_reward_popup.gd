class_name EmblemRewardPopup
extends CanvasLayer

## Gen 5 Paleo-Tech Warden Trial Emblem Award & Level-Cap Unlock Ceremony Overlay.
## Procedurally draws a geometric metallic Emblem in the trial's emblem_color with
## a rotating holographic halo, diagonal shine sweep, animated Level-Cap ticker
## ("LEVEL CAP UNLOCKED: LV. 15 -> LV. 22"), and currency/relic reward strip.

signal dismissed

const _TrophyCrestArt = preload("res://ui/trophy_crest_art.gd")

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


func configure(reward_payload: Dictionary, font: Font = null) -> void:
	_payload = reward_payload.duplicate(true)
	if font != null:
		pixel_font = font


func _resolve_trial_number() -> int:
	if _payload.has("trial_number"):
		return clampi(int(_payload["trial_number"]), 1, 8)
	var txt := (str(_payload.get("trial_id", "")) + " " + str(_payload.get("emblem_name", "")) + " " + str(_payload.get("trial_name", ""))).to_lower()
	if txt.contains("08") or txt.contains("draka") or txt.contains("apex_8") or txt.contains("worldhearth"):
		return 8
	if txt.contains("07") or txt.contains("orin") or txt.contains("kane") or txt.contains("canopy"):
		return 7
	if txt.contains("06") or txt.contains("cael") or txt.contains("frost") or txt.contains("glacier"):
		return 6
	if txt.contains("05") or txt.contains("yara") or txt.contains("bog") or txt.contains("marsh"):
		return 5
	if txt.contains("04") or txt.contains("soren") or txt.contains("volt") or txt.contains("spark"):
		return 4
	if txt.contains("03") or txt.contains("garrick") or txt.contains("caldera") or txt.contains("ash"):
		return 3
	if txt.contains("02") or txt.contains("mirei") or txt.contains("moss") or txt.contains("tide"):
		return 2
	return 1


func _ready() -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_title_font()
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

	var emblem_col: Color = _payload.get("emblem_color", _payload.get("accent_color", MesozoicUIStyle.COL_AMBER_GOLD)) as Color
	var trial_num: int = _resolve_trial_number()
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(314.0, 0.0)
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(10, 8, true))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	panel.add_child(vbox)

	var header := Label.new()
	header.text = "★  WARDEN TRIAL CLEARED!  ★"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(header, 10, MesozoicUIStyle.COL_AMBER_BRIGHT)
	vbox.add_child(header)

	var emblem_lbl := Label.new()
	emblem_lbl.text = str(_payload.get("emblem_name", _payload.get("emblem", "BASALT EMBLEM"))).to_upper()
	emblem_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(emblem_lbl, 8, emblem_col.lightened(0.24))
	vbox.add_child(emblem_lbl)

	# Recessed Spotlight Pedestal Showcase featuring the ACTUAL Unique Pixel-Art Apex Crest!
	var stage_box := PanelContainer.new()
	stage_box.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(4, 3, MesozoicUIStyle.COL_BRONZE_BORDER))
	vbox.add_child(stage_box)

	_emblem_canvas = _MetallicEmblemCanvas.new()
	_emblem_canvas.emblem_color = emblem_col
	_emblem_canvas.crest_texture = _TrophyCrestArt.get_crest_texture(trial_num, true)
	_emblem_canvas.custom_minimum_size = Vector2(140.0, 74.0)
	stage_box.add_child(_emblem_canvas)

	# Animated Level Cap Ticker
	var prev_cap: int = int(_payload.get("prev_level_cap", GameState.BASE_LEVEL_CAP))
	var new_cap: int = int(_payload.get("new_level_cap", _payload.get("level_cap", GameState.get_current_level_cap())))
	_display_cap = float(prev_cap)

	_cap_label = Label.new()
	_cap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cap_label.text = "LEVEL CAP UNLOCKED: LV. %d -> LV. %d" % [prev_cap, prev_cap]
	_style_label(_cap_label, 8, MesozoicUIStyle.COL_AMBER_BRIGHT)
	vbox.add_child(_cap_label)

	# Currency & TM/Relic Reward Strip
	var curr: int = int(_payload.get("reward_currency", 0))
	var item_id: String = str(_payload.get("reward_item_id", "")).replace("_", " ").to_upper()
	var reward_parts: PackedStringArray = []
	if curr > 0:
		reward_parts.append("+%s" % GameState.format_pokedollars(curr))
	if not item_id.is_empty():
		reward_parts.append("REWARD: %s" % item_id)
	var reward_lbl := Label.new()
	reward_lbl.text = "   |   ".join(reward_parts) if not reward_parts.is_empty() else "EMBLEM RECORDED IN TROPHY ROOM"
	reward_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(reward_lbl, 7, MesozoicUIStyle.COL_MUTED_SAND)
	vbox.add_child(reward_lbl)

	_dismiss_btn = Button.new()
	_dismiss_btn.text = "CONTINUE  ▶"
	_dismiss_btn.custom_minimum_size = Vector2(0.0, 20.0)
	MesozoicUIStyle.style_bronze_button(_dismiss_btn, pixel_font, 8, true)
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


func _make_style(_bg: Color, _border: Color, _border_w: int, pad: int) -> StyleBoxTexture:
	var p := float(maxi(4, pad))
	return MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", p, p, p, p)


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)


class _MetallicEmblemCanvas extends Control:
	var emblem_color: Color = Color("#F4A236")
	var crest_texture: Texture2D = null
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var pulse := 0.76 + 0.24 * sin(_t * 3.8)
		var gold := Color("#FFE28A")
		var amber := Color("#F4A236")

		# Warm radial museum-spotlight glow + carved aged-bronze halo rings
		for ri in range(4, 0, -1):
			draw_circle(center, 12.0 + float(ri) * 10.5, Color(amber.r, amber.g, amber.b, 0.055 * pulse))
		draw_arc(center, 31.0, _t * 0.9, _t * 0.9 + PI * 1.45, 32, Color(gold.r, gold.g, gold.b, 0.72), 1.6)
		draw_arc(center, 25.0, -_t * 1.3, -_t * 1.3 + PI * 1.30, 28, Color(emblem_color.r, emblem_color.g, emblem_color.b, 0.82), 1.3)

		# Crisp Pixel-Art Trophy Room Apex Crest floating gently in the center!
		var bob_y := sin(_t * 3.2) * 1.8
		if crest_texture != null:
			var csz := Vector2(44.0, 44.0)
			draw_texture_rect(crest_texture, Rect2(center - csz * 0.5 + Vector2(0.0, bob_y), csz), false, Color.WHITE)
		else:
			var outer := PackedVector2Array()
			for i in range(6):
				var ang := float(i) * (TAU / 6.0) - PI * 0.5
				outer.append(center + Vector2(cos(ang), sin(ang)) * 18.0)
			draw_colored_polygon(outer, emblem_color)

		# Subtle twinkling golden sparks around the crest
		for si in range(6):
			var sa := float(si) * (TAU / 6.0) + _t * 0.75
			var sp := center + Vector2(cos(sa) * 28.0, sin(sa) * 22.0)
			var tw := 0.45 + 0.55 * sin(_t * 6.0 + float(si) * 1.3)
			draw_rect(Rect2(sp.round() - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), Color(1.0, 0.94, 0.70, tw * 0.85))

		# Periodic warm gold metallic glint sweep across the crest
		var sweep := fmod(_t * 0.55, 1.0)
		if sweep < 0.30:
			var p := sweep / 0.30
			var sx := lerpf(center.x - 24.0, center.x + 24.0, p)
			draw_line(Vector2(sx - 6.0, center.y + 18.0), Vector2(sx + 6.0, center.y - 18.0), Color(1.0, 0.98, 0.86, 0.55), 2.5)
