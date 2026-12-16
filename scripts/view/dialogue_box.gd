class_name AmberDialogueBox
extends CanvasLayer

## Implements DIALOGUE_SYSTEM_EXPORT.md (1280x720 reference layout):
##  - Soft bottom scrim rgba(5,8,15,0.38) fading in over 0.18s
##  - Slide-up rounded dark-navy box rgba(15,20,36,0.95) from y=514 -> 500 over 0.16s (TRANS_CUBIC / EASE_OUT)
##  - Floating speaker nameplate rgba(25,33,56,0.98) with Display Name (20px) + Role Subtitle (12px)
##  - Framed 166x166 pixel-art portrait with drop shadow + talking bounce (3.5px <-> 6.0px) + cream emote pill (36x28)
##  - Typewriter reveal with punctuation pauses (0.018s / 0.07s / 0.16s), per-character pitched blips (+/-0.04),
##    instant page skip on press, dynamic token substitution ({player}, {rival}, {pip}, {rival_pip}),
##    auto-pagination (1 / 2), and bouncing gold "▼ Space" continue prompt!

signal dialogue_finished

@export var text_speed_cps: int = 1 # 1=Normal, 2=Fast, 9999=Instant
@export var click_sfx: AudioStream

var characters: Dictionary = {}
var tokens: Dictionary = {
	"player": "Scout",
	"rival": "Kael",
	"pip": "Pyroraptor",
	"rival_pip": "Voltraptor",
}

var _scrim: ColorRect
var _box: PanelContainer
var _plate: PanelContainer
var _plate_name: Label
var _plate_role: Label
var _por_frame: Panel
var _por_shadow: TextureRect
var _por: TextureRect
var _expr_box: Panel
var _expr_lbl: Label
var _body: RichTextLabel
var _page_lbl: Label
var _arrow: Label
var _audio: AudioStreamPlayer

var _is_open: bool = false
var _is_typing: bool = false
var _skip_requested: bool = false
var _advance_requested: bool = false
var _arrow_tween: Tween

func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_characters()
	_build_ui()
	visible = false

func _load_characters() -> void:
	if FileAccess.file_exists("res://story/characters.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://story/characters.json"))
		if parsed is Dictionary:
			characters = parsed

func _build_ui() -> void:
	_audio = AudioStreamPlayer.new()
	_audio.bus = "Master"
	if click_sfx:
		_audio.stream = click_sfx
	add_child(_audio)

	_scrim = ColorRect.new()
	_scrim.position = Vector2(0, 448)
	_scrim.size = Vector2(1280, 272)
	_scrim.color = Color(0.02, 0.03, 0.06, 0.0)
	add_child(_scrim)

	_box = PanelContainer.new()
	_box.position = Vector2(68, 514)
	_box.size = Vector2(1144, 198)
	_box.modulate.a = 0.0
	_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_box)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	_box.add_child(hbox)

	_por_frame = Panel.new()
	_por_frame.custom_minimum_size = Vector2(166, 166)
	_por_frame.clip_contents = true
	hbox.add_child(_por_frame)

	_por_shadow = TextureRect.new()
	_por_shadow.position = Vector2(4, 14)
	_por_shadow.size = Vector2(166, 162)
	_por_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_por_shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_por_shadow.modulate = Color(0.02, 0.03, 0.06, 0.45)
	_por_frame.add_child(_por_shadow)

	_por = TextureRect.new()
	_por.position = Vector2(0, 6.0)
	_por.size = Vector2(166, 162)
	_por.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_por.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_por_frame.add_child(_por)

	_expr_box = Panel.new()
	_expr_box.position = Vector2(122, 6)
	_expr_box.size = Vector2(36, 28)
	var expr_style := StyleBoxFlat.new()
	expr_style.bg_color = Color("#faf7eb")
	expr_style.border_color = Color("#283044")
	expr_style.set_border_width_all(2)
	expr_style.set_corner_radius_all(12)
	expr_style.anti_aliasing = false
	_expr_box.add_theme_stylebox_override("panel", expr_style)
	_por_frame.add_child(_expr_box)

	_expr_lbl = Label.new()
	_expr_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_expr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_expr_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_expr_lbl.add_theme_color_override("font_color", Color("#1b2234"))
	_expr_lbl.add_theme_font_size_override("font_size", 15)
	_expr_box.add_child(_expr_lbl)

	_body = RichTextLabel.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.bbcode_enabled = false
	_body.scroll_active = false
	_body.add_theme_font_size_override("normal_font_size", 23)
	_body.add_theme_color_override("default_color", Color("#f6f4ec"))
	_body.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	_body.add_theme_constant_override("shadow_offset_x", 1)
	_body.add_theme_constant_override("shadow_offset_y", 2)
	_body.add_theme_constant_override("line_separation", 8)
	hbox.add_child(_body)

	_plate = PanelContainer.new()
	_plate.position = Vector2(266, 460)
	_plate.custom_minimum_size = Vector2(180, 40)
	_plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_plate)

	var pbox := HBoxContainer.new()
	pbox.add_theme_constant_override("separation", 10)
	_plate.add_child(pbox)

	_plate_name = Label.new()
	_plate_name.add_theme_font_size_override("font_size", 20)
	pbox.add_child(_plate_name)

	_plate_role = Label.new()
	_plate_role.add_theme_font_size_override("font_size", 12)
	_plate_role.add_theme_color_override("font_color", Color("#cfd6f0"))
	pbox.add_child(_plate_role)

	_page_lbl = Label.new()
	_page_lbl.position = Vector2(1018, 668)
	_page_lbl.add_theme_font_size_override("font_size", 12)
	_page_lbl.add_theme_color_override("font_color", Color("#9aa4c8"))
	add_child(_page_lbl)

	_arrow = Label.new()
	_arrow.position = Vector2(1108, 666)
	_arrow.text = "▼  Space"
	_arrow.add_theme_font_size_override("font_size", 15)
	_arrow.add_theme_color_override("font_color", Color("#ffd55c"))
	_arrow.visible = false
	add_child(_arrow)

func _apply_speaker_theme(char_id: String, expr_hint: String, line_text: String) -> Dictionary:
	var c: Dictionary = characters.get(char_id, {"name": char_id.capitalize(), "role": "", "color": "#d8a84a", "voice_pitch": 1.0, "portrait": ""})
	var accent := Color(str(c.get("color", "#d8a84a")))

	var box_style := StyleBoxFlat.new()
	box_style.bg_color = Color(0.06, 0.08, 0.14, 0.95)
	box_style.border_color = accent
	box_style.border_width_left = 2
	box_style.border_width_right = 2
	box_style.border_width_bottom = 2
	box_style.border_width_top = 4
	box_style.set_corner_radius_all(16)
	box_style.anti_aliasing = false
	box_style.shadow_color = Color(0, 0, 0, 0.65)
	box_style.shadow_size = 14
	box_style.shadow_offset = Vector2(0, 6)
	box_style.content_margin_left = 20
	box_style.content_margin_right = 26
	box_style.content_margin_top = 16
	box_style.content_margin_bottom = 16
	_box.add_theme_stylebox_override("panel", box_style)

	var plate_style := StyleBoxFlat.new()
	plate_style.bg_color = Color(25.0 / 255.0, 33.0 / 255.0, 56.0 / 255.0, 0.98)
	plate_style.border_color = accent
	plate_style.border_width_left = 2
	plate_style.border_width_right = 2
	plate_style.border_width_top = 2
	plate_style.border_width_bottom = 0
	plate_style.corner_radius_top_left = 12
	plate_style.corner_radius_top_right = 12
	plate_style.anti_aliasing = false
	plate_style.content_margin_left = 14
	plate_style.content_margin_right = 14
	plate_style.content_margin_top = 6
	plate_style.content_margin_bottom = 6
	_plate.add_theme_stylebox_override("panel", plate_style)

	var por_style := StyleBoxFlat.new()
	por_style.bg_color = Color(0.08, 0.11, 0.20, 1.0)
	por_style.border_color = accent
	por_style.set_border_width_all(2)
	por_style.set_corner_radius_all(12)
	por_style.anti_aliasing = false
	_por_frame.add_theme_stylebox_override("panel", por_style)

	var is_narrator := (char_id == "narrator" or str(c.get("name", "")) == "")
	_por_frame.visible = not is_narrator
	_plate.visible = not is_narrator
	_plate.position.x = 84.0 if is_narrator else 266.0
	_plate_name.text = str(c.get("name", ""))
	_plate_name.add_theme_color_override("font_color", accent)
	_plate_role.text = str(c.get("role", ""))
	_plate_role.visible = not _plate_role.text.is_empty()

	var por_name := str(c.get("portrait", ""))
	var por_path := "res://assets/portraits/%s.png" % por_name
	var tex: Texture2D = load(por_path) if (not por_name.is_empty() and ResourceLoader.exists(por_path)) else null
	_por.texture = tex
	_por_shadow.texture = tex

	var emote := expr_hint
	if emote.is_empty():
		if line_text.ends_with("!"):
			emote = "!"
		elif line_text.ends_with("?"):
			emote = "?"
		elif "..." in line_text:
			emote = "..."
	_expr_box.visible = (not is_narrator) and (not emote.is_empty())
	_expr_lbl.text = emote
	return c

func _substitute_tokens(raw: String) -> String:
	var out := raw
	for k in tokens.keys():
		out = out.replace("{%s}" % k, str(tokens[k]))
	return out

func _paginate_text(full_text: String, max_chars: int = 165) -> Array[String]:
	var words := full_text.split(" ")
	var pages: Array[String] = []
	var cur := ""
	for w in words:
		if cur.length() + w.length() + 1 > max_chars and not cur.is_empty():
			pages.append(cur)
			cur = w
		else:
			cur = w if cur.is_empty() else (cur + " " + w)
	if not cur.is_empty():
		pages.append(cur)
	return pages if not pages.is_empty() else [full_text]

func play_scene(lines: Array) -> void:
	visible = true
	_is_open = true
	var intro_tw := create_tween().set_parallel(true)
	intro_tw.tween_property(_scrim, "color:a", 0.38, 0.18)
	intro_tw.tween_property(_box, "position:y", 500.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro_tw.tween_property(_box, "modulate:a", 1.0, 0.14)
	await intro_tw.finished

	for entry in lines:
		await say(str(entry.get("s", "narrator")), str(entry.get("t", "")), str(entry.get("expr", "")))

	_is_open = false
	visible = false
	dialogue_finished.emit()

func say(char_id: String, raw_text: String, expr_hint: String = "") -> void:
	var text := _substitute_tokens(raw_text)
	var c := _apply_speaker_theme(char_id, expr_hint, text)
	var pitch := float(c.get("voice_pitch", 1.0))
	var pages := _paginate_text(text)

	for p_idx in range(pages.size()):
		var page := pages[p_idx]
		_page_lbl.text = "%d / %d" % [p_idx + 1, pages.size()] if pages.size() > 1 else ""
		_body.text = page
		_arrow.visible = false
		_skip_requested = false
		_advance_requested = false

		var instant_mode: bool = text_speed_cps >= 9999 or (TrainerSettings != null and TrainerSettings.is_instant_text_active())
		if instant_mode:
			_body.visible_characters = -1
		else:
			_is_typing = true
			_body.visible_characters = 0
			var eff_step: int = maxi(1, text_speed_cps)
			if TrainerSettings != null and TrainerSettings.text_speed == "fast":
				eff_step = maxi(eff_step, 2)
			var talk_step := 0
			while _body.visible_characters < page.length():
				if _skip_requested:
					_body.visible_characters = -1
					break
				_body.visible_characters = mini(page.length(), _body.visible_characters + eff_step)
				talk_step += 1
				_por.position.y = 3.5 if (talk_step % 4 < 2) else 6.0
				var ch := page[maxi(0, _body.visible_characters - 1)]
				if talk_step % 3 == 1 and ch != " " and _audio.stream:
					_audio.pitch_scale = pitch + randf_range(-0.04, 0.04)
					_audio.volume_db = -24.0
					_audio.play()
				var delay := 0.018
				if ch in [",", ";", ":"]:
					delay = 0.07
				elif ch in [".", "!", "?"]:
					delay = 0.16
				await get_tree().create_timer(delay).timeout
			_por.position.y = 6.0
			_is_typing = false

		_arrow.visible = true
		_start_arrow_bounce()
		while not _advance_requested:
			await get_tree().process_frame
		if _audio.stream:
			_audio.pitch_scale = 1.0
			_audio.volume_db = -12.0
			_audio.play()
		if _arrow_tween:
			_arrow_tween.kill()

func _start_arrow_bounce() -> void:
	if _arrow_tween:
		_arrow_tween.kill()
	_arrow.position.y = 666.0
	_arrow_tween = create_tween().set_loops()
	_arrow_tween.tween_property(_arrow, "position:y", 672.0, 0.32)
	_arrow_tween.tween_property(_arrow, "position:y", 666.0, 0.32)

func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	var is_pressed: bool = event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed) or (event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_E)
	if not is_pressed:
		return
	get_viewport().set_input_as_handled()
	if _is_typing:
		_skip_requested = true
	else:
		_advance_requested = true
