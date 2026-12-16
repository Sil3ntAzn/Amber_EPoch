class_name CreditsRollPopup
extends CanvasLayer

## Gen 5 Paleo-Tech Scrolling Credits Roll Popup (res://ui/credits_roll_popup.gd).
## Triggered after HallOfEpochsPopup ceremony (or directly via QA/Champion replay).
## Renders a dark storm-glass starfield, scrolling credits with Prime Sovereign banner,
## crisp TEXTURE_FILTER_NEAREST styling, and instant skip via ui_accept / ui_cancel.

signal credits_finished

@export var pixel_font: Font
@export var scroll_speed: float = 34.0

var is_finished: bool = false
var _scroll_container: VBoxContainer = null
var _scroll_y: float = 240.0
var _end_y: float = -220.0
var _skip_btn: Button = null

const CREDIT_SECTIONS: Array[Dictionary] = [
	{ "header": "POKÉMON: AMBER EPOCH", "lines": ["GEN 5 PALEO-TECH EDITION", "MESOZOIC BASIN & FUSION ARCHIPELAGO"] },
	{ "header": "DIRECTOR & WORLD ARCHITECTURE", "lines": ["PROF. VON VALENCIUS RESEARCH ARCHIVES", "EPOCH CITADEL & AMBER SYNDICATE SAGA"] },
	{ "header": "REAL-TIME ARENA ENGINE", "lines": ["COOLDOWN COMBAT, PARRY & PRIMAL AWAKENING", "TACTICAL SLOW-MO SWAP & HAZARD ZONES"] },
	{ "header": "DNA SPLICING & PORTED DEX", "lines": ["INFINITE FUSION 2 MULTI-VARIANT PIPELINE", "UNIVERSAL SPRITE PICKER & BOUNDED LRU CACHE"] },
	{ "header": "POST-GAME & MINI-SYSTEMS", "lines": ["DEEP-CORE EXPEDITIONS & APEX LAIR SHIELDS", "THE AMBER ARCADE, BATTLE TOWER & DOJO"] },
	{ "header": "SPECIAL THANKS", "lines": ["EVERY MESOZOIC SCOUT & PRIME SOVEREIGN", "THANK YOU FOR PLAYING AMBER EPOCH!"] },
]


func _ready() -> void:
	layer = 104
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	if AudioManager != null:
		AudioManager.play_bgm("title", 0.6, false)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.03, 0.07, 0.98)
	root.add_child(bg)

	var frame := PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 10
	frame.offset_top = 8
	frame.offset_right = -10
	frame.offset_bottom = -8
	frame.clip_contents = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.11, 0.96)
	sb.border_color = Color(1.0, 0.78, 0.24)
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_content_margin_all(6)
	frame.add_theme_stylebox_override("panel", sb)
	root.add_child(frame)

	var clip_area := Control.new()
	clip_area.set_anchors_preset(Control.PRESET_FULL_RECT)
	clip_area.clip_contents = true
	frame.add_child(clip_area)

	_scroll_container = VBoxContainer.new()
	_scroll_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_container.custom_minimum_size = Vector2(348.0, 0.0)
	_scroll_container.add_theme_constant_override("separation", 6)
	_scroll_container.position = Vector2(0.0, 210.0)
	clip_area.add_child(_scroll_container)

	var champ_hdr := Label.new()
	champ_hdr.text = "★ PRIME SOVEREIGN: %s ★" % GameState.trainer_name.to_upper()
	champ_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(champ_hdr, 9, Color(1.0, 0.86, 0.28))
	_scroll_container.add_child(champ_hdr)

	for sec in CREDIT_SECTIONS:
		var h := Label.new()
		h.text = "— %s —" % str(sec["header"])
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_label(h, 7, Color(0.24, 0.94, 1.0))
		_scroll_container.add_child(h)

		for line in (sec["lines"] as Array):
			var l := Label.new()
			l.text = str(line)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_style_label(l, 6, Color(0.92, 0.95, 1.0))
			_scroll_container.add_child(l)

	_scroll_y = 210.0
	_end_y = -float(CREDIT_SECTIONS.size() * 44 + 80)

	_skip_btn = Button.new()
	_skip_btn.text = "SKIP CREDITS [ENTER / ESC]"
	_skip_btn.anchor_left = 1.0
	_skip_btn.anchor_right = 1.0
	_skip_btn.anchor_top = 1.0
	_skip_btn.anchor_bottom = 1.0
	_skip_btn.offset_left = -132
	_skip_btn.offset_right = -14
	_skip_btn.offset_top = -28
	_skip_btn.offset_bottom = -12
	if pixel_font != null:
		_skip_btn.add_theme_font_override("font", pixel_font)
	_skip_btn.add_theme_font_size_override("font_size", 6)
	var btn_sb := StyleBoxFlat.new()
	btn_sb.bg_color = Color(0.10, 0.16, 0.26)
	btn_sb.border_color = Color(0.24, 0.94, 1.0)
	btn_sb.anti_aliasing = false
	btn_sb.set_border_width_all(1)
	btn_sb.set_content_margin_all(3)
	_skip_btn.add_theme_stylebox_override("normal", btn_sb)
	_skip_btn.add_theme_stylebox_override("hover", btn_sb)
	_skip_btn.add_theme_stylebox_override("focus", btn_sb)
	_skip_btn.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	_skip_btn.pressed.connect(finish_credits)
	root.add_child(_skip_btn)
	_skip_btn.grab_focus()


func _process(delta: float) -> void:
	if is_finished or _scroll_container == null:
		return
	_scroll_y -= scroll_speed * delta
	_scroll_container.position.y = _scroll_y
	if _scroll_y <= _end_y:
		finish_credits()


func _unhandled_input(event: InputEvent) -> void:
	if is_finished:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		finish_credits()


func finish_credits() -> void:
	if is_finished:
		return
	is_finished = true
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
	credits_finished.emit()
	queue_free()


func _style_label(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
