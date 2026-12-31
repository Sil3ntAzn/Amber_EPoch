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
signal line_completed(line_index: int)
signal line_advanced(line_index: int)
signal choice_selected(choice_index: int, choice_label: String)

const ADVANCE_DEBOUNCE_SEC: float = 0.12
const INPUT_LOCKOUT_SEC: float = ADVANCE_DEBOUNCE_SEC
const FAST_FORWARD_MULT: float = 2.5
const DEFAULT_NORMAL_CPS: float = 38.0

@export var text_speed_cps: int = 1 # 1=Normal (38 cps via TrainerSettings), 2=Fast, 9999=Instant
@export var click_sfx: AudioStream

var characters: Dictionary = {}
var tokens: Dictionary = {
	"player": "Scout",
	"rival": "Rory",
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
var _ff_lbl: Label
var _arrow: Label
var _choice_panel: PanelContainer = null
var _choice_buttons: Array[Button] = []
var _audio: AudioStreamPlayer

var _is_open: bool = false
var _is_typing: bool = false
var advance_debounce_timer: float = 0.0
var _input_lockout: float = 0.0
var _pause_timer: float = 0.0
var _char_accum: float = 0.0
var _talk_step: int = 0
var _current_pitch: float = 1.0
var _active_arch_id: String = ""
var _active_mood: String = "neutral"
var _active_parsed_line: Dictionary = {}
var _queued_lines: Array[Dictionary] = []
var _pending_choices: Array[String] = []
var _choice_open: bool = false
var _selected_choice_idx: int = 0
var _line_index: int = 0
var _active_pages: Array[String] = []
var _page_index: int = 0
var _chevron_bob_t: float = 0.0
var _arrow_base_y: float = 666.0
var _arrow_tween: Tween

static var active_dialogue_count: int = 0


static func is_any_dialogue_open() -> bool:
	return active_dialogue_count > 0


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
	_audio.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
	if click_sfx:
		_audio.stream = click_sfx
	add_child(_audio)

	_scrim = ColorRect.new()
	_scrim.position = Vector2(0, 152)
	_scrim.size = Vector2(384, 88)
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrim.color = Color(0.02, 0.03, 0.06, 0.0)
	add_child(_scrim)

	_box = PanelContainer.new()
	_box.position = Vector2(10, 174)
	_box.custom_minimum_size = Vector2(364, 62)
	_box.size = Vector2(364, 62)
	_box.clip_contents = true
	_box.modulate.a = 0.0
	_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_box)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	_box.add_child(hbox)

	_por_frame = Panel.new()
	_por_frame.custom_minimum_size = Vector2(46, 46)
	_por_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_por_frame.clip_contents = true
	hbox.add_child(_por_frame)

	_por_shadow = TextureRect.new()
	_por_shadow.position = Vector2(2, 4)
	_por_shadow.size = Vector2(42, 42)
	_por_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_por_shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_por_shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_por_shadow.modulate = Color(0.02, 0.03, 0.06, 0.45)
	_por_frame.add_child(_por_shadow)

	_por = TextureRect.new()
	_por.position = Vector2(2, 2.0)
	_por.size = Vector2(42, 42)
	_por.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_por.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_por.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_por_frame.add_child(_por)

	_expr_box = Panel.new()
	_expr_box.position = Vector2(32, 2)
	_expr_box.size = Vector2(12, 10)
	_expr_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_expr_box.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 1.0, 1.0, 1.0, 1.0))
	_por_frame.add_child(_expr_box)

	_expr_lbl = Label.new()
	_expr_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_expr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_expr_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_expr_lbl.add_theme_color_override("font_color", Color("#FFE28A"))
	_expr_lbl.add_theme_font_size_override("font_size", 6)
	_expr_box.add_child(_expr_lbl)

	_body = RichTextLabel.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_body.bbcode_enabled = false
	_body.scroll_active = false
	var spaced_font: Font = ZoneBannerRibbon.get_dialogue_body_font()
	_body.add_theme_font_override("normal_font", spaced_font)
	_body.add_theme_font_size_override("normal_font_size", 7)
	_body.add_theme_color_override("default_color", Color("#f6f4ec"))
	_body.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.72))
	_body.add_theme_constant_override("shadow_offset_x", 1)
	_body.add_theme_constant_override("shadow_offset_y", 1)
	_body.add_theme_constant_override("line_separation", 2)
	hbox.add_child(_body)

	_plate = PanelContainer.new()
	_plate.position = Vector2(16, 152)
	_plate.custom_minimum_size = Vector2(68, 15)
	_plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_plate)

	var pbox := HBoxContainer.new()
	pbox.add_theme_constant_override("separation", 4)
	_plate.add_child(pbox)

	_plate_name = Label.new()
	_plate_name.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	_plate_name.add_theme_font_size_override("font_size", 7)
	pbox.add_child(_plate_name)

	_plate_role = Label.new()
	_plate_role.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	_plate_role.add_theme_font_size_override("font_size", 6)
	_plate_role.add_theme_color_override("font_color", Color("#cfd6f0"))
	pbox.add_child(_plate_role)

	_page_lbl = Label.new()
	_page_lbl.position = Vector2(290, 218)
	_page_lbl.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	_page_lbl.add_theme_font_size_override("font_size", 6)
	_page_lbl.add_theme_color_override("font_color", Color("#9aa4c8"))
	add_child(_page_lbl)

	var arrow_host := Control.new()
	arrow_host.name = "DialogueArrowHost"
	arrow_host.set_anchors_preset(Control.PRESET_FULL_RECT)
	arrow_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow_host.z_index = 6
	_box.add_child(arrow_host)

	_ff_lbl = Label.new()
	_ff_lbl.name = "DialogueFastForwardBadge"
	_ff_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_ff_lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_ff_lbl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_ff_lbl.offset_left = -44.0
	_ff_lbl.offset_right = -6.0
	_ff_lbl.offset_top = -14.0
	_ff_lbl.offset_bottom = -4.0
	_ff_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ff_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_ff_lbl.text = "» 2.5×"
	_ff_lbl.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	_ff_lbl.add_theme_font_size_override("font_size", 6)
	_ff_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT)
	_ff_lbl.visible = false
	arrow_host.add_child(_ff_lbl)

	_arrow = Label.new()
	_arrow.name = "DialogueContinueCaret"
	_arrow.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_arrow.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_arrow.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_arrow.offset_left = -46.0
	_arrow.offset_right = -6.0
	_arrow.offset_top = -14.0
	_arrow.offset_bottom = -4.0
	_arrow_base_y = -4.0
	_arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_arrow.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_arrow.text = "[E] ▾"
	_arrow.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	_arrow.add_theme_font_size_override("font_size", 6)
	_arrow.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_GOLD)
	_arrow.add_theme_color_override("font_shadow_color", Color(0.03, 0.03, 0.05, 0.94))
	_arrow.add_theme_constant_override("shadow_offset_x", 1)
	_arrow.add_theme_constant_override("shadow_offset_y", 1)
	_arrow.visible = false
	arrow_host.add_child(_arrow)

func _apply_speaker_theme(char_id: String, expr_hint: String, line_text: String) -> Dictionary:
	var c: Dictionary = characters.get(char_id, {"name": char_id.capitalize(), "role": "", "color": "#d8a84a", "voice_pitch": 1.0, "portrait": ""})
	var accent := Color(str(c.get("color", "#d8a84a")))

	MesozoicUIStyle.apply_carved_basalt_dialogue_frame(_box, 8.0, 6.0, MesozoicUIStyle.COL_AMBER_GOLD)
	_plate.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar", 6.0, 2.0, 6.0, 2.0))

	MesozoicUIStyle.apply_carved_basalt_portrait_frame(_por_frame, 2.0, MesozoicUIStyle.COL_AMBER_GOLD)

	var is_narrator := (char_id == "narrator" or str(c.get("name", "")) == "")
	_por_frame.visible = not is_narrator
	_plate.visible = not is_narrator
	_plate.position = Vector2(16.0 if is_narrator else 64.0, 152.0)
	var raw_spk_name := str(c.get("name", ""))
	var formatted_spk := GameState.format_story_text(raw_spk_name) if GameState != null else raw_spk_name
	_plate_name.text = formatted_spk
	_plate_name.add_theme_color_override("font_color", accent)
	_plate_role.text = str(c.get("role", ""))
	_plate_role.visible = not _plate_role.text.is_empty()

	var por_name := str(c.get("portrait", ""))
	var por_path := "res://assets/portraits/%s.png" % por_name
	var arch_id := CharacterArchetypeRegistry.resolve_archetype_id(char_id, "", str(c.get("name", "")))
	_active_arch_id = arch_id
	var tex: Texture2D = null
	if not is_narrator:
		if not arch_id.is_empty():
			tex = CharacterArchetypeRegistry.load_portrait(arch_id, _active_mood)
		if tex == null:
			tex = BW2CharacterSprite.load_portrait(char_id, _active_mood)
		if tex == null and not por_name.is_empty() and ResourceLoader.exists(por_path):
			tex = load(por_path) as Texture2D
	_por.texture = tex
	_por_shadow.texture = tex
	if not is_narrator and not arch_id.is_empty():
		c = c.duplicate()
		c["voice_pitch"] = CharacterArchetypeRegistry.get_voice_blip_pitch(arch_id)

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
	if GameState != null:
		tokens["player"] = GameState.get_player_display_name()
		tokens["rival"] = GameState.get_rival_name()
	var out := raw
	for k in tokens.keys():
		out = out.replace("{%s}" % k, str(tokens[k]))
	if GameState != null:
		out = GameState.format_story_text(out)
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

func is_open() -> bool:
	return _is_open


func is_typing() -> bool:
	return _is_typing


func get_current_line_index() -> int:
	return _line_index


func get_current_page_index() -> int:
	return _page_index


func get_lockout_remaining() -> float:
	return advance_debounce_timer


func is_chevron_visible() -> bool:
	return is_instance_valid(_arrow) and _arrow.visible


func open_lines_with_choices(lines: Array, choices: Array[String], animate_intro: bool = true) -> void:
	_pending_choices = choices.duplicate()
	_choice_open = false
	_clear_choice_panel()
	open_lines(lines, animate_intro)


func open_lines(lines: Array, animate_intro: bool = true) -> void:
	## Non-blocking manual-advance dialogue open. NEVER auto-advances on a timer.
	_queued_lines.clear()
	for entry in lines:
		if entry is Dictionary:
			_queued_lines.append((entry as Dictionary).duplicate(true))
		else:
			_queued_lines.append({ "s": "narrator", "t": str(entry), "expr": "" })
	if _queued_lines.is_empty():
		return

	visible = true
	if not _is_open:
		active_dialogue_count += 1
	_is_open = true
	if MesozoicUIStyle != null:
		MesozoicUIStyle.register_active_dialogue(self)
	var vp := get_viewport()
	if vp != null:
		vp.gui_release_focus()
	_choice_open = false
	_clear_choice_panel()
	_line_index = 0
	_page_index = 0
	advance_debounce_timer = ADVANCE_DEBOUNCE_SEC
	_input_lockout = ADVANCE_DEBOUNCE_SEC

	if animate_intro and is_inside_tree():
		_scrim.color.a = 0.0
		_box.position.y = 176.0
		_box.modulate.a = 0.0
		var intro_tw := create_tween().set_parallel(true)
		intro_tw.tween_property(_scrim, "color:a", 0.38, 0.16)
		intro_tw.tween_property(_box, "position:y", 170.0, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		intro_tw.tween_property(_box, "modulate:a", 1.0, 0.12)
	else:
		_scrim.color.a = 0.38
		_box.position.y = 170.0
		_box.modulate.a = 1.0

	_load_current_line()


func play_scene(lines: Array) -> void:
	open_lines(lines, true)
	if not _is_open:
		dialogue_finished.emit()
		return
	await dialogue_finished


func say(char_id: String, raw_text: String, expr_hint: String = "") -> void:
	await play_scene([{ "s": char_id, "t": raw_text, "expr": expr_hint }])


func _swap_expression_mood(new_mood: String) -> void:
	var m := new_mood.strip_edges().to_lower()
	if not CharacterArchetypeRegistry.VALID_MOODS.has(m) or m == _active_mood:
		return
	_active_mood = m
	if _active_arch_id.is_empty():
		return
	var tex := CharacterArchetypeRegistry.load_portrait(_active_arch_id, m)
	if tex != null and is_instance_valid(_por):
		_por.texture = tex
		if is_instance_valid(_por_shadow):
			_por_shadow.texture = tex
		_por.position.y = 2.0


func get_current_mood() -> String:
	return _active_mood


func _load_current_line() -> void:
	if _line_index < 0 or _line_index >= _queued_lines.size():
		_close_dialogue()
		return
	var entry: Dictionary = _queued_lines[_line_index]
	var char_id := str(entry.get("s", entry.get("speaker", "narrator")))
	var raw_text := str(entry.get("t", entry.get("text", "")))
	var expr_hint := str(entry.get("expr", ""))
	var sub_text := _substitute_tokens(raw_text)
	_active_parsed_line = CharacterArchetypeRegistry.parse_mood_tags(sub_text)
	var text := str(_active_parsed_line.get("clean_text", sub_text))
	_active_mood = str(_active_parsed_line.get("initial_mood", "neutral"))
	var c := _apply_speaker_theme(char_id, expr_hint, text)
	var custom_name := str(entry.get("name", "")).strip_edges()
	if not custom_name.is_empty() and is_instance_valid(_plate_name):
		_plate_name.text = GameState.format_story_text(custom_name) if GameState != null else custom_name
	_current_pitch = float(c.get("voice_pitch", 1.0))
	_active_pages = _paginate_text(text)
	_page_index = 0
	_begin_current_page()


func _begin_current_page() -> void:
	if _page_index < 0 or _page_index >= _active_pages.size():
		_line_index += 1
		if _line_index < _queued_lines.size():
			line_advanced.emit(_line_index)
			_load_current_line()
		elif not _pending_choices.is_empty():
			_open_choice_modal()
		else:
			_close_dialogue()
		return

	var page: String = _active_pages[_page_index]
	_page_lbl.text = "%d / %d" % [_page_index + 1, _active_pages.size()] if _active_pages.size() > 1 else ""
	_body.text = page
	_pause_timer = 0.0
	_char_accum = 0.0
	_talk_step = 0
	if _arrow_tween:
		_arrow_tween.kill()
		_arrow_tween = null

	var cps := _resolve_base_cps()
	if cps <= 0.0 or page.is_empty():
		# Instant Text mode (or empty line): reveal entire line immediately + arm 0.12s advance debounce!
		_body.visible_characters = -1
		_is_typing = false
		_stop_typewriter_bleeps()
		_swap_expression_mood(CharacterArchetypeRegistry.get_mood_for_char_count(_active_parsed_line, -1))
		_por.position.y = 2.0
		advance_debounce_timer = BalanceConfig.get_active().dialogue_advance_debounce_sec
		_input_lockout = advance_debounce_timer
		if is_instance_valid(_ff_lbl):
			_ff_lbl.visible = false
		_show_continue_chevron()
		line_completed.emit(_line_index)
	else:
		_body.visible_characters = 0
		_is_typing = true
		advance_debounce_timer = 0.0
		_input_lockout = 0.0
		_arrow.visible = false


func get_active_text_speed_cps() -> float:
	return _resolve_effective_cps()


func is_fast_forwarding() -> bool:
	if not _is_typing:
		return false
	if TrainerSettings != null:
		return TrainerSettings.is_dialogue_fast_forward_held()
	return Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_ESCAPE) or Input.is_key_pressed(KEY_X)


func _resolve_base_cps() -> float:
	if text_speed_cps >= 9999:
		return 0.0
	if TrainerSettings != null:
		if TrainerSettings.is_instant_text_active():
			return 0.0
		var ts_cps: float = TrainerSettings.get_typewriter_cps()
		if ts_cps <= 0.0:
			return 0.0
		if text_speed_cps >= 2:
			return maxf(ts_cps, 74.0)
		return ts_cps
	return 74.0 if text_speed_cps >= 2 else DEFAULT_NORMAL_CPS


func _resolve_effective_cps() -> float:
	var base := _resolve_base_cps()
	if base <= 0.0:
		return 0.0
	var ff_mult := BalanceConfig.get_active().dialogue_fast_forward_mult
	return base * (ff_mult if is_fast_forwarding() else 1.0)


func _stop_typewriter_bleeps() -> void:
	if is_instance_valid(_audio) and _audio.playing:
		_audio.stop()
	if AudioManager != null and AudioManager.has_method("stop_dialogue_bleeps"):
		AudioManager.stop_dialogue_bleeps()


func _finish_current_page_instantly() -> void:
	_is_typing = false
	_pause_timer = 0.0
	_char_accum = 0.0
	_body.visible_characters = -1
	_stop_typewriter_bleeps()
	_swap_expression_mood(CharacterArchetypeRegistry.get_mood_for_char_count(_active_parsed_line, -1))
	_por.position.y = 2.0
	if is_instance_valid(_ff_lbl):
		_ff_lbl.visible = false
	# Arm brief 0.12s advance_debounce_timer so a fast double-tap never accidentally skips the next line!
	advance_debounce_timer = BalanceConfig.get_active().dialogue_advance_debounce_sec
	_input_lockout = advance_debounce_timer
	_show_continue_chevron()
	line_completed.emit(_line_index)


func _clear_choice_panel() -> void:
	_choice_buttons.clear()
	if is_instance_valid(_choice_panel):
		_choice_panel.queue_free()
		_choice_panel = null


func _open_choice_modal() -> void:
	_clear_choice_panel()
	_choice_open = true
	_selected_choice_idx = 0
	_arrow.visible = false
	_choice_panel = PanelContainer.new()
	_choice_panel.name = "DialogueChoiceModal"
	_choice_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_choice_panel.position = Vector2(246.0, maxf(18.0, 162.0 - float(_pending_choices.size()) * 20.0))
	_choice_panel.custom_minimum_size = Vector2(126.0, 22.0)
	_choice_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_carved_bronze_outer_frame_9slice(6, 5))
	add_child(_choice_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	_choice_panel.add_child(vb)
	for ci in range(_pending_choices.size()):
		var b := Button.new()
		b.text = _pending_choices[ci]
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
		b.add_theme_font_size_override("font_size", 7)
		var cap_ci := ci
		b.mouse_entered.connect(func() -> void:
			if _choice_open and _selected_choice_idx != cap_ci:
				_selected_choice_idx = cap_ci
				_refresh_choice_highlights()
				if AudioManager != null:
					AudioManager.play_sfx("ui_cursor", 0.01, -5.0, "SFX_UI")
		)
		b.pressed.connect(func() -> void: _confirm_choice(cap_ci))
		vb.add_child(b)
		_choice_buttons.append(b)
	_refresh_choice_highlights()


func _refresh_choice_highlights() -> void:
	var sel_sb := MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 10.0, 6.0, 10.0, 6.0)
	var idle_sb := MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 10.0, 6.0, 10.0, 6.0)
	for i in range(_choice_buttons.size()):
		var b := _choice_buttons[i]
		b.add_theme_stylebox_override("normal", sel_sb if i == _selected_choice_idx else idle_sb)
		b.add_theme_stylebox_override("hover", sel_sb)
		b.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT if i == _selected_choice_idx else MesozoicUIStyle.COL_CREAM_TEXT)


func _confirm_choice(idx: int) -> void:
	var clamped := clampi(idx, 0, maxi(0, _pending_choices.size() - 1))
	var chosen_txt := _pending_choices[clamped] if clamped < _pending_choices.size() else ""
	_pending_choices.clear()
	_choice_open = false
	_clear_choice_panel()
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.0, -4.0, "SFX_UI")
	choice_selected.emit(clamped, chosen_txt)
	_close_dialogue()


func _show_continue_chevron() -> void:
	_arrow.visible = true
	_chevron_bob_t = 0.0
	_arrow.offset_bottom = _arrow_base_y
	_arrow.offset_top = _arrow_base_y - 10.0
	_arrow.modulate.a = 1.0


func _exit_tree() -> void:
	if MesozoicUIStyle != null:
		MesozoicUIStyle.unregister_active_dialogue(self)
	if _is_open:
		_is_open = false
		active_dialogue_count = maxi(0, active_dialogue_count - 1)


func _close_dialogue() -> void:
	if _arrow_tween:
		_arrow_tween.kill()
		_arrow_tween = null
	_is_typing = false
	_choice_open = false
	_pending_choices.clear()
	_clear_choice_panel()
	_stop_typewriter_bleeps()
	if is_instance_valid(_ff_lbl):
		_ff_lbl.visible = false
	if MesozoicUIStyle != null:
		MesozoicUIStyle.unregister_active_dialogue(self)
	if _is_open:
		active_dialogue_count = maxi(0, active_dialogue_count - 1)
	_is_open = false
	_arrow.visible = false
	visible = false
	dialogue_finished.emit()


func step_time_for_test(dt: float) -> void:
	## Deterministic clock step helper for automated QA tests (no timer auto-advance!).
	var remaining := maxf(0.0, dt)
	while remaining > 0.0:
		var slice := minf(remaining, 0.05)
		_process(slice)
		remaining -= slice


func _process(delta: float) -> void:
	if not _is_open:
		return
	if advance_debounce_timer > 0.0:
		advance_debounce_timer = maxf(0.0, advance_debounce_timer - delta)
		_input_lockout = advance_debounce_timer

	if _is_typing:
		if _page_index < 0 or _page_index >= _active_pages.size():
			_finish_current_page_instantly()
			return
		var page: String = _active_pages[_page_index]
		var ff_active := is_fast_forwarding()
		if is_instance_valid(_ff_lbl):
			_ff_lbl.visible = ff_active
		var ff_mult := FAST_FORWARD_MULT if ff_active else 1.0
		if _pause_timer > 0.0:
			_pause_timer = maxf(0.0, _pause_timer - delta * ff_mult)
			return
		var cps := _resolve_effective_cps()
		if cps <= 0.0:
			_finish_current_page_instantly()
			return
		_char_accum += delta * cps
		var step_chars := int(floor(_char_accum))
		if step_chars <= 0:
			return
		_char_accum -= float(step_chars)
		var next_vis := mini(page.length(), _body.visible_characters + step_chars)
		_body.visible_characters = next_vis
		_swap_expression_mood(CharacterArchetypeRegistry.get_mood_for_char_count(_active_parsed_line, next_vis))
		_talk_step += 1
		_por.position.y = 1.0 if (_talk_step % 4 < 2) else 2.0
		var ch := page[maxi(0, next_vis - 1)]
		if _talk_step % 3 == 1 and ch != " ":
			if is_instance_valid(_audio) and _audio.stream != null:
				_audio.pitch_scale = clampf(_current_pitch + randf_range(-0.04, 0.04), 0.70, 1.45)
				_audio.volume_db = -24.0
				_audio.play()
			elif AudioManager != null:
				AudioManager.play_dialogue_bleep(_current_pitch, "dialogue_blip", -8.0)
		if next_vis >= page.length():
			_finish_current_page_instantly()
		elif ch in [",", ";", ":"]:
			_pause_timer = 0.07
		elif ch in [".", "!", "?"]:
			_pause_timer = 0.15
	else:
		if is_instance_valid(_ff_lbl):
			_ff_lbl.visible = false
		# Gently bob & pulse golden amber ▾ advance triangle ONLY once the current line is fully revealed
		if is_instance_valid(_arrow) and _arrow.visible:
			_chevron_bob_t += delta
			var bob := sin(_chevron_bob_t * 5.6) * 1.2
			_arrow.offset_bottom = _arrow_base_y + bob
			_arrow.offset_top = _arrow_base_y - 10.0 + bob
			_arrow.modulate.a = 0.72 + 0.28 * (0.5 + 0.5 * sin(_chevron_bob_t * 5.6))


func simulate_confirm_input() -> String:
	## Classic Pokémon snappy manual-confirm handler:
	##  1) While typing (_is_typing == true): immediately reveals full line (visible_characters = -1),
	##     stops typewriter bleeps, shows amber ▾, and arms 0.12s advance_debounce_timer.
	##  2) When complete & debounce finished: plays crisp UI confirm tick and advances (or opens choices / closes).
	if not _is_open:
		return "inactive"
	if _choice_open:
		_confirm_choice(_selected_choice_idx)
		return "choice_confirmed"
	if _is_typing:
		_finish_current_page_instantly()
		return "completed_line"
	if advance_debounce_timer > 0.0:
		return "ignored_lockout"
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.0, -4.0, "SFX_UI")
	elif is_instance_valid(_audio) and _audio.stream != null:
		_audio.pitch_scale = 1.0
		_audio.volume_db = -12.0
		_audio.play()
	_page_index += 1
	_begin_current_page()
	if _choice_open:
		return "choices_opened"
	return "advanced" if _is_open else "closed"


func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if _choice_open and event is InputEventKey:
		var ck := event as InputEventKey
		if ck.pressed and not ck.echo:
			if ck.keycode in [KEY_UP, KEY_W]:
				get_viewport().set_input_as_handled()
				_selected_choice_idx = posmod(_selected_choice_idx - 1, maxi(1, _choice_buttons.size()))
				_refresh_choice_highlights()
				if AudioManager != null:
					AudioManager.play_sfx("ui_cursor", 0.01, -5.0, "SFX_UI")
				return
			elif ck.keycode in [KEY_DOWN, KEY_S]:
				get_viewport().set_input_as_handled()
				_selected_choice_idx = posmod(_selected_choice_idx + 1, maxi(1, _choice_buttons.size()))
				_refresh_choice_highlights()
				if AudioManager != null:
					AudioManager.play_sfx("ui_cursor", 0.01, -5.0, "SFX_UI")
				return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return
	var is_pressed: bool = event.is_action_pressed("ui_accept")
	if not is_pressed and InputMap.has_action("interact") and event.is_action_pressed("interact"):
		is_pressed = true
	if not is_pressed and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if _choice_open:
				# Let Godot GUI deliver clicks directly to the hovered choice Button (or hit-test explicitly)!
				for bi in range(_choice_buttons.size()):
					var cb := _choice_buttons[bi]
					if is_instance_valid(cb) and cb.get_global_rect().has_point(mb.position):
						get_viewport().set_input_as_handled()
						_confirm_choice(bi)
						return
				return
			is_pressed = true
	if not is_pressed and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z]:
			is_pressed = true
	if not is_pressed:
		return
	get_viewport().set_input_as_handled()
	simulate_confirm_input()
