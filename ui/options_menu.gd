class_name OptionsMenu
extends CanvasLayer

## Classic Pokémon × Octopath Traveler HD-2D Options Menu (res://ui/options_menu.gd).
## Accessible from Title Screen, [ESC] Pause Menu, and Battle HUD gear icon.
## Organizes settings across 4 crisp tabs (Audio, Gameplay, Battle, Display & Controls),
## previews AudioServer sliders live (UI blip on SFX, Kindlony cry on Cries),
## supports full keyboard/controller navigation + keybind remapping + Reset to Defaults,
## and persists immediately to user://settings.cfg via TrainerSettings.

signal closed
signal tab_changed(tab_index: int)
signal option_changed(option_key: String, value: Variant)

enum Tab { AUDIO = 0, GAMEPLAY = 1, BATTLE = 2, DISPLAY_CONTROLS = 3 }

const TAB_NAMES: PackedStringArray = ["AUDIO", "GAMEPLAY", "BATTLE", "DISPLAY & CONTROLS"]
const CONTROL_ROWS: Array[Dictionary] = [
	{ "action": "move_up",            "label": "Move Up" },
	{ "action": "move_down",          "label": "Move Down" },
	{ "action": "move_left",          "label": "Move Left" },
	{ "action": "move_right",         "label": "Move Right" },
	{ "action": "interact",           "label": "Interact / Confirm" },
	{ "action": "ui_cancel",          "label": "Menu / Cancel" },
	{ "action": "sprint",             "label": "Run / Sprint" },
	{ "action": "sneak",              "label": "Sneak / Stealth" },
	{ "action": "bike_toggle",        "label": "Paleo-Bike" },
	{ "action": "move_1",             "label": "Battle Move 1" },
	{ "action": "move_2",             "label": "Battle Move 2" },
	{ "action": "move_3",             "label": "Battle Move 3" },
	{ "action": "move_4",             "label": "Battle Move 4" },
	{ "action": "primal_awaken",      "label": "Primal Awakening" },
	{ "action": "dodge",              "label": "Battle Dodge Roll" },
	{ "action": "guard",              "label": "Battle Guard / Parry" },
	{ "action": "throw_ball",         "label": "Throw Pokéball" },
	{ "action": "bench_1",            "label": "Quick Switch Bench 1" },
	{ "action": "bench_2",            "label": "Quick Switch Bench 2" },
	{ "action": "bench_3",            "label": "Quick Switch Bench 3" },
	{ "action": "battle_switch",      "label": "Switch Wheel / 2v2 Focus" },
	{ "action": "battle_toggle_auto", "label": "Auto / Manual Mode" },
]

var active_tab: int = Tab.AUDIO
var _selected_row_idx: int = 0
var _capture_action: String = ""
var _confirm_reset_open: bool = false

var _dim_bg: ColorRect = null
var _tab_buttons: Array[Button] = []
var _content_box: VBoxContainer = null
var _scroll_container: ScrollContainer = null
var _status_lbl: Label = null
var _row_entries: Array[Dictionary] = []
var _reset_confirm_overlay: Control = null

static var _open_count: int = 0
static var _grabber_tex: ImageTexture = null
static var _grabber_hi_tex: ImageTexture = null


static func is_any_open() -> bool:
	return _open_count > 0


static func _get_slider_grabber_tex(highlighted: bool) -> ImageTexture:
	if highlighted and _grabber_hi_tex != null:
		return _grabber_hi_tex
	if not highlighted and _grabber_tex != null:
		return _grabber_tex
	var img := Image.create(7, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var edge := Color("#24190E")
	var rim := Color("#FFF0B8") if highlighted else Color("#E6B85C")
	var core := Color("#FFD26E") if highlighted else Color("#FFB84D")
	var shade := Color("#C9862C") if highlighted else Color("#A86B22")
	for y in range(12):
		for x in range(7):
			if (x == 0 or x == 6) and (y == 0 or y == 11):
				continue
			if x == 0 or x == 6 or y == 0 or y == 11:
				img.set_pixel(x, y, edge)
			elif x == 1 or y == 1:
				img.set_pixel(x, y, rim)
			elif x == 5 or y == 10:
				img.set_pixel(x, y, shade)
			else:
				img.set_pixel(x, y, core)
	var tex := ImageTexture.create_from_image(img)
	if highlighted:
		_grabber_hi_tex = tex
	else:
		_grabber_tex = tex
	return tex


func _ready() -> void:
	layer = 96
	process_mode = Node.PROCESS_MODE_ALWAYS
	_open_count += 1
	MesozoicUIStyle.push_modal_overlay(self)
	_build_ui()
	select_tab(active_tab, false)


func _exit_tree() -> void:
	_open_count = maxi(0, _open_count - 1)


func open_on_tab(tab_idx: int) -> void:
	active_tab = clampi(tab_idx, 0, TAB_NAMES.size() - 1)
	if is_node_ready():
		select_tab(active_tab, false)


func close_and_save() -> void:
	if TrainerSettings != null:
		TrainerSettings.save_settings()
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.0, -4.0)
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if not visible:
		return

	# 1. Interactive Keybind / Controller Capture Mode
	if not _capture_action.is_empty():
		if event is InputEventKey:
			var k := event as InputEventKey
			if k.pressed and not k.echo:
				get_viewport().set_input_as_handled()
				if k.keycode == KEY_ESCAPE:
					_capture_action = ""
					_set_status("Rebind cancelled.")
					_rebuild_tab_rows()
					return
				var act := _capture_action
				_capture_action = ""
				if TrainerSettings != null:
					TrainerSettings.rebind_action(act, k, false, true)
				_play_ui_confirm()
				_set_status("Bound '%s' -> %s (saved)" % [act, TrainerSettings.format_key_short_label(k.keycode)])
				option_changed.emit("control_" + act, int(k.keycode))
				_rebuild_tab_rows()
		elif event is InputEventJoypadButton:
			var jb := event as InputEventJoypadButton
			if jb.pressed:
				get_viewport().set_input_as_handled()
				var act := _capture_action
				_capture_action = ""
				if TrainerSettings != null:
					TrainerSettings.rebind_action(act, jb, false, true)
				_play_ui_confirm()
				_set_status("Bound '%s' -> Gamepad B%d (saved)" % [act, int(jb.button_index)])
				option_changed.emit("control_" + act, int(jb.button_index))
				_rebuild_tab_rows()
		return

	# 2. Reset Confirmation Modal Navigation
	if _confirm_reset_open:
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var kc := (event as InputEventKey).keycode
			if kc == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				_hide_reset_confirmation()
			elif kc == KEY_ENTER or kc == KEY_KP_ENTER or kc == KEY_E:
				get_viewport().set_input_as_handled()
				_confirm_reset_defaults()
		elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
			var jb_rst := event as InputEventJoypadButton
			if jb_rst.button_index == JOY_BUTTON_B:
				get_viewport().set_input_as_handled()
				_hide_reset_confirmation()
			elif jb_rst.button_index == JOY_BUTTON_A:
				get_viewport().set_input_as_handled()
				_confirm_reset_defaults()
		return

	# 3. Full Keyboard & Controller Menu Navigation (WASD/Arrows, Q/R tabs, E/Enter, ESC save & close)
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed:
			return
		match k.keycode:
			KEY_ESCAPE:
				if not k.echo:
					get_viewport().set_input_as_handled()
					close_and_save()
			KEY_Q, KEY_PAGEUP:
				if not k.echo:
					get_viewport().set_input_as_handled()
					select_tab((active_tab + TAB_NAMES.size() - 1) % TAB_NAMES.size(), true)
			KEY_TAB, KEY_PAGEDOWN:
				if not k.echo:
					get_viewport().set_input_as_handled()
					select_tab((active_tab + 1) % TAB_NAMES.size(), true)
			KEY_UP, KEY_W:
				get_viewport().set_input_as_handled()
				_move_row_selection(-1)
			KEY_DOWN, KEY_S:
				get_viewport().set_input_as_handled()
				_move_row_selection(1)
			KEY_LEFT, KEY_A:
				get_viewport().set_input_as_handled()
				_adjust_selected_row(-1)
			KEY_RIGHT, KEY_D:
				get_viewport().set_input_as_handled()
				_adjust_selected_row(1)
			KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_SPACE:
				if not k.echo:
					get_viewport().set_input_as_handled()
					_activate_selected_row()
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if not jb.pressed:
			return
		match jb.button_index:
			JOY_BUTTON_B:
				get_viewport().set_input_as_handled()
				close_and_save()
			JOY_BUTTON_LEFT_SHOULDER:
				get_viewport().set_input_as_handled()
				select_tab((active_tab + TAB_NAMES.size() - 1) % TAB_NAMES.size(), true)
			JOY_BUTTON_RIGHT_SHOULDER:
				get_viewport().set_input_as_handled()
				select_tab((active_tab + 1) % TAB_NAMES.size(), true)
			JOY_BUTTON_DPAD_UP:
				get_viewport().set_input_as_handled()
				_move_row_selection(-1)
			JOY_BUTTON_DPAD_DOWN:
				get_viewport().set_input_as_handled()
				_move_row_selection(1)
			JOY_BUTTON_DPAD_LEFT:
				get_viewport().set_input_as_handled()
				_adjust_selected_row(-1)
			JOY_BUTTON_DPAD_RIGHT:
				get_viewport().set_input_as_handled()
				_adjust_selected_row(1)
			JOY_BUTTON_A:
				get_viewport().set_input_as_handled()
				_activate_selected_row()


func _pt_sb(asset_stem: String, pad_h: float = 6.0, pad_v: float = 3.0) -> StyleBoxTexture:
	return MesozoicUIStyle.load_paleo_tech_stylebox(asset_stem, pad_h, pad_v, pad_h, pad_v)


func _build_ui() -> void:
	var title_font := MesozoicUIStyle.get_title_font()
	var body_font := MesozoicUIStyle.get_pixel_font()

	# Translucent vignette backdrop keeping the HD-2D game alive behind Options!
	_dim_bg = ColorRect.new()
	_dim_bg.name = "OptionsDimBackdrop"
	_dim_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim_bg.color = Color(0.03, 0.035, 0.055, 0.62)
	add_child(_dim_bg)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(cc)

	var frame := PanelContainer.new()
	frame.name = "OptionsMenuFrame"
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.custom_minimum_size = Vector2(362.0, 222.0)
	frame.add_theme_stylebox_override("panel", MesozoicUIStyle.make_carved_bronze_outer_frame_9slice(9, 7))
	cc.add_child(frame)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	frame.add_child(vbox)

	# 1. Top Header Bar (Carved Bronze Header Plaque + Live Extinction Status + Save Status)
	var hdr_bar := PanelContainer.new()
	hdr_bar.name = "OptionsHeaderBar"
	hdr_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr_bar.add_theme_stylebox_override("panel", _pt_sb("header_bronze_bar", 9.0, 3.0))
	vbox.add_child(hdr_bar)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 5)
	hdr_bar.add_child(hdr)

	var accent_bar := ColorRect.new()
	accent_bar.custom_minimum_size = Vector2(2.0, 11.0)
	accent_bar.color = MesozoicUIStyle.COL_AMBER_GOLD
	hdr.add_child(accent_bar)

	var ttl := Label.new()
	ttl.text = "TRAINER SETTINGS"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.add_theme_font_override("font", title_font)
	ttl.add_theme_font_size_override("font_size", 9)
	ttl.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT)
	hdr.add_child(ttl)

	var is_ext: bool = GameState != null and GameState.is_extinction_mode
	var ext_pill := PanelContainer.new()
	ext_pill.name = "ExtinctionModeStatusBadge"
	ext_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ext_pill.add_theme_stylebox_override("panel", _pt_sb("btn_crimson_bronze" if is_ext else "recessed_slate_pill", 5.0, 1.5))
	var ext_lbl := Label.new()
	if is_ext:
		var fallen_cnt: int = GameState.extinction_memorial.size() if GameState != null else 0
		ext_lbl.text = "EXTINCTION: ONE-LIFE · FALLEN %d" % fallen_cnt
	else:
		ext_lbl.text = "STANDARD RUN · SAFE REVIVES"
	ext_lbl.add_theme_font_override("font", title_font)
	ext_lbl.add_theme_font_size_override("font_size", 5)
	ext_lbl.add_theme_color_override("font_color", Color("#FF9A8A") if is_ext else MesozoicUIStyle.COL_CREAM_TEXT)
	ext_pill.add_child(ext_lbl)
	hdr.add_child(ext_pill)

	_status_lbl = Label.new()
	_status_lbl.text = "Saved"
	_status_lbl.add_theme_font_override("font", body_font)
	_status_lbl.add_theme_font_size_override("font_size", 6)
	_status_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_MUTED_SAND)
	hdr.add_child(_status_lbl)

	# 2. Tab Selector Row (Audio | Gameplay | Battle | Display & Controls)
	var tabs_row := HBoxContainer.new()
	tabs_row.name = "OptionsTabBar"
	tabs_row.add_theme_constant_override("separation", 4)
	vbox.add_child(tabs_row)

	_tab_buttons.clear()
	for ti in range(TAB_NAMES.size()):
		var tb := Button.new()
		tb.name = "TabBtn_%d" % ti
		tb.text = TAB_NAMES[ti]
		tb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tb.focus_mode = Control.FOCUS_NONE
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.size_flags_stretch_ratio = 1.72 if ti == 3 else 1.0
		tb.add_theme_font_override("font", title_font)
		tb.add_theme_font_size_override("font_size", 7)
		var cap_ti := ti
		tb.pressed.connect(func() -> void:
			select_tab(cap_ti, true)
		)
		tabs_row.add_child(tb)
		_tab_buttons.append(tb)

	var hair := ColorRect.new()
	hair.custom_minimum_size = Vector2(0.0, 1.0)
	hair.color = Color(0.78, 0.61, 0.29, 0.45)
	vbox.add_child(hair)

	# 3. Scrollable Tab Content Area
	_scroll_container = ScrollContainer.new()
	_scroll_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(_scroll_container)
	vbox.add_child(_scroll_container)

	var scroll_pad := MarginContainer.new()
	scroll_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_pad.add_theme_constant_override("margin_right", 8)
	_scroll_container.add_child(scroll_pad)

	_content_box = VBoxContainer.new()
	_content_box.name = "OptionsRowsBox"
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 4)
	scroll_pad.add_child(_content_box)

	var hair2 := ColorRect.new()
	hair2.custom_minimum_size = Vector2(0.0, 1.0)
	hair2.color = Color(0.78, 0.61, 0.29, 0.35)
	vbox.add_child(hair2)

	# 4. Footer Bar (Reset Defaults + Navigation Hints + Save & Close)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 5)
	vbox.add_child(foot)

	var reset_btn := _make_action_btn("RESET DEFAULTS", "crimson", title_font)
	reset_btn.name = "ResetDefaultsButton"
	reset_btn.pressed.connect(_show_reset_confirmation)
	foot.add_child(reset_btn)

	var hint_lbl := Label.new()
	hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.text = "[WASD/Arrows] Adjust  •  [Q/Tab] Tabs  •  [ESC] Save"
	hint_lbl.add_theme_font_override("font", body_font)
	hint_lbl.add_theme_font_size_override("font_size", 6)
	hint_lbl.add_theme_color_override("font_color", Color("#AEA494"))
	foot.add_child(hint_lbl)

	var done_btn := _make_action_btn("SAVE & CLOSE", "amber", title_font)
	done_btn.name = "SaveCloseButton"
	done_btn.pressed.connect(close_and_save)
	foot.add_child(done_btn)

	# 5. Reset-to-Defaults Confirmation Overlay (hidden until triggered)
	_build_reset_confirm_overlay(title_font, body_font)


func _build_reset_confirm_overlay(title_font: Font, body_font: Font) -> void:
	_reset_confirm_overlay = ColorRect.new()
	_reset_confirm_overlay.name = "ResetConfirmOverlay"
	_reset_confirm_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reset_confirm_overlay.color = Color(0.02, 0.03, 0.05, 0.72)
	_reset_confirm_overlay.visible = false
	add_child(_reset_confirm_overlay)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reset_confirm_overlay.add_child(cc)

	var box := PanelContainer.new()
	box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.custom_minimum_size = Vector2(244.0, 88.0)
	box.add_theme_stylebox_override("panel", MesozoicUIStyle.make_carved_bronze_outer_frame_9slice(10, 8))
	cc.add_child(box)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	box.add_child(vb)

	var t := Label.new()
	t.text = "RESET ALL OPTIONS TO DEFAULTS?"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_override("font", title_font)
	t.add_theme_font_size_override("font_size", 8)
	t.add_theme_color_override("font_color", Color("#FFB84D"))
	vb.add_child(t)

	var d := Label.new()
	d.text = "Restores Audio volumes, Gameplay, PB Ranked Battle, Display, and all custom keybinds."
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.add_theme_font_override("font", body_font)
	d.add_theme_font_size_override("font_size", 7)
	d.add_theme_color_override("font_color", Color("#E6DCCB"))
	vb.add_child(d)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)
	vb.add_child(btn_row)

	var confirm_btn := _make_action_btn("CONFIRM RESET", "crimson", title_font)
	confirm_btn.name = "ConfirmResetYesButton"
	confirm_btn.pressed.connect(_confirm_reset_defaults)
	btn_row.add_child(confirm_btn)

	var cancel_btn := _make_action_btn("CANCEL", "slate", title_font)
	cancel_btn.name = "ConfirmResetCancelButton"
	cancel_btn.pressed.connect(_hide_reset_confirmation)
	btn_row.add_child(cancel_btn)


func _make_action_btn(label_txt: String, style_variant: String, font_ref: Font) -> Button:
	var b := Button.new()
	b.text = label_txt
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font_ref)
	b.add_theme_font_size_override("font_size", 7)
	b.add_theme_color_override("font_color", Color("#FFF3D8") if style_variant != "slate" else MesozoicUIStyle.COL_CREAM_TEXT)
	b.add_theme_color_override("font_hover_color", MesozoicUIStyle.COL_AMBER_BRIGHT)
	match style_variant:
		"crimson":
			b.add_theme_stylebox_override("normal", _pt_sb("btn_crimson_bronze", 11.0, 2.5))
			b.add_theme_stylebox_override("hover", _pt_sb("btn_crimson_bronze_focus", 11.0, 2.5))
			b.add_theme_stylebox_override("pressed", _pt_sb("btn_crimson_bronze_focus", 11.0, 2.5))
		"amber":
			b.add_theme_stylebox_override("normal", _pt_sb("plaque_amber_selected", 11.0, 2.5))
			b.add_theme_stylebox_override("hover", _pt_sb("plaque_amber_selected", 11.0, 2.5))
			b.add_theme_stylebox_override("pressed", _pt_sb("header_bronze_bar", 11.0, 2.5))
		_:
			b.add_theme_stylebox_override("normal", _pt_sb("plaque_slate_row", 6.0, 2.5))
			b.add_theme_stylebox_override("hover", _pt_sb("plaque_slate_hover", 6.0, 2.5))
			b.add_theme_stylebox_override("pressed", _pt_sb("plaque_amber_selected", 6.0, 2.5))
	return b


func select_tab(tab_idx: int, play_sfx: bool = true) -> void:
	active_tab = clampi(tab_idx, 0, TAB_NAMES.size() - 1)
	_selected_row_idx = 0
	_capture_action = ""
	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_tab_styles()
	_rebuild_tab_rows()
	tab_changed.emit(active_tab)


func _refresh_tab_styles() -> void:
	var active_sb := _pt_sb("plaque_amber_selected", 6.0, 3.0)
	var idle_sb := _pt_sb("plaque_slate_row", 6.0, 3.0)
	var hover_sb := _pt_sb("plaque_slate_hover", 6.0, 3.0)
	for i in range(_tab_buttons.size()):
		var b := _tab_buttons[i]
		b.add_theme_stylebox_override("normal", active_sb if i == active_tab else idle_sb)
		b.add_theme_stylebox_override("hover", active_sb if i == active_tab else hover_sb)
		b.add_theme_stylebox_override("pressed", active_sb)
		b.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT if i == active_tab else MesozoicUIStyle.COL_CREAM_TEXT)


func _rebuild_tab_rows() -> void:
	if _content_box == null:
		return
	for ch in _content_box.get_children():
		ch.queue_free()
	_row_entries.clear()

	match active_tab:
		Tab.AUDIO:
			_add_slider_row("master_volume", "Master Volume", "Scales all game audio buses cleanly", func() -> float: return TrainerSettings.master_volume, func(v: float) -> void:
				TrainerSettings.set_master_volume(v, true)
				option_changed.emit("master_volume", v)
			)
			_add_slider_row("bgm_volume", "Music (BGM) Volume", "Overworld, town, lab & battle music", func() -> float: return TrainerSettings.bgm_volume, func(v: float) -> void:
				TrainerSettings.set_bgm_volume(v, true)
				option_changed.emit("bgm_volume", v)
			)
			_add_slider_row("sfx_volume", "Sound Effects (SFX) Volume", "UI clicks, doors, footsteps & battle hits", func() -> float: return TrainerSettings.sfx_volume, func(v: float) -> void:
				TrainerSettings.set_sfx_volume(v, true)
				if AudioManager != null:
					AudioManager.play_sfx("ui_cursor", 0.0, -3.0)
				option_changed.emit("sfx_volume", v)
			)
			_add_slider_row("cries_volume", "Creature Cries Volume", "Plays Kindlony's cry live at new volume", func() -> float: return TrainerSettings.cries_volume, func(v: float) -> void:
				TrainerSettings.set_cries_volume(v, true)
				if AudioManager != null:
					AudioManager.play_cry("kindlony", 1.0)
				option_changed.emit("cries_volume", v)
			)
		Tab.GAMEPLAY:
			_add_extinction_status_row()
			_add_cycle_row("battle_style", "Battle Style", "Real-Time Arena (PB Ranked) or Classic Pokémon Turn-Based (FIGHT / BAG / POKéMON / RUN)", ["Real-Time", "Classic Turn-Based"], func() -> int:
				return 1 if TrainerSettings.is_turn_based_battle() else 0
			, func(idx: int) -> void:
				var bs := "turn_based" if idx == 1 else "realtime"
				TrainerSettings.set_battle_style(bs, true)
				option_changed.emit("battle_style", bs)
			)
			_add_toggle_row("minimal_grinding", "Minimal Grinding Mode", "All creatures get perfect 31 IVs & 0 EVs (no EV grind — instant fair stats!)", func() -> bool: return DifficultyManager.is_minimal_grinding_enabled(), func(v: bool) -> void:
				DifficultyManager.set_minimal_grinding_enabled(v, true)
				option_changed.emit("minimal_grinding", v)
			)
			_add_cycle_row("difficulty_mode", "Difficulty Tier", "Story: relaxed (0.82x dmg, +25% XP) · Standard · Hard: smarter AI", ["Story", "Standard", "Hard Mode"], func() -> int:
				if DifficultyManager.is_story_mode():
					return 0
				return 2 if DifficultyManager.is_hard_mode() else 1
			, func(idx: int) -> void:
				var tier := DifficultyManager.DIFFICULTY_STORY if idx == 0 else (DifficultyManager.DIFFICULTY_HARD if idx == 2 else DifficultyManager.DIFFICULTY_STANDARD)
				DifficultyManager.set_difficulty_mode(tier, true)
				option_changed.emit("difficulty_mode", tier)
			)
			_add_toggle_row("soft_level_caps", "Soft Level Caps", "Caps XP to 1 at next Apex Warden's ace level (raises on Trial clear)", func() -> bool: return DifficultyManager.is_soft_level_cap_enabled(), func(v: bool) -> void:
				DifficultyManager.set_soft_level_cap_enabled(v, true)
				option_changed.emit("soft_level_caps", v)
			)
			_add_cycle_row("trainer_gender", "Trainer Avatar", "Switch Male / Female trainer sprite live across overworld & battles", ["Male", "Female"], func() -> int:
				return 1 if (GameState != null and GameState.trainer_gender == "female") else 0
			, func(idx: int) -> void:
				var chosen_style := "scout_b" if idx == 1 else "scout_a"
				if GameState != null:
					GameState.trainer_style = chosen_style
				if TrainerSettings != null:
					TrainerSettings.set_active_player_style(chosen_style, true)
				option_changed.emit("trainer_gender", "female" if idx == 1 else "male")
			)
			_add_cycle_row("text_speed", "Dialogue Speed", "Slow / Normal / Fast / Instant (immediate full-line reveal)", ["Slow", "Normal", "Fast", "Instant"], func() -> int:
				return maxi(0, TrainerSettings.VALID_TEXT_SPEEDS.find(TrainerSettings.text_speed))
			, func(idx: int) -> void:
				var spd := TrainerSettings.VALID_TEXT_SPEEDS[clampi(idx, 0, 3)]
				TrainerSettings.set_text_speed(spd, true)
				TrainerSettings.set_instant_text_enabled(spd == "instant", true)
				option_changed.emit("text_speed", spd)
			)
			_add_toggle_row("screen_shake", "Screen Shake", "Camera impact micro-shake on heavy crits, parries & Primal Awakening", func() -> bool: return TrainerSettings.screen_shake_enabled, func(v: bool) -> void:
				TrainerSettings.set_screen_shake_enabled(v, true)
				option_changed.emit("screen_shake", v)
			)
			_add_toggle_row("auto_save", "Auto-Save", "Save automatically on healing & area warps", func() -> bool: return TrainerSettings.auto_save_enabled, func(v: bool) -> void:
				TrainerSettings.set_auto_save_enabled(v, true)
				option_changed.emit("auto_save", v)
			)
			_add_toggle_row("nickname_prompt", "Nickname Prompt", "Ask to nickname newly caught creatures", func() -> bool: return TrainerSettings.nickname_prompt_enabled, func(v: bool) -> void:
				TrainerSettings.set_nickname_prompt_enabled(v, true)
				option_changed.emit("nickname_prompt", v)
			)
			_add_cycle_row("send_to_amberbox", "Send to AmberBox", "When your 6-slot active party is full", ["Manual", "Automatic"], func() -> int:
				return 1 if TrainerSettings.send_to_amberbox_mode == "automatic" else 0
			, func(idx: int) -> void:
				var m := "automatic" if idx == 1 else "manual"
				TrainerSettings.set_send_to_amberbox_mode(m, true)
				option_changed.emit("send_to_amberbox", m)
			)
			_add_toggle_row("follow_partner", "Follow Partner", "Show lead dinosaur walking beside you", func() -> bool: return TrainerSettings.follow_partner_enabled, func(v: bool) -> void:
				TrainerSettings.set_follow_partner_enabled(v, true)
				option_changed.emit("follow_partner", v)
			)
			_add_toggle_row("auto_run", "Auto-Run (Running Shoes)", "Sprint automatically once Running Shoes are unlocked (hold Shift to walk, CapsLock toggles)", func() -> bool: return TrainerSettings.auto_run_enabled, func(v: bool) -> void:
				TrainerSettings.set_auto_run_enabled(v, true)
				option_changed.emit("auto_run", v)
			)
			_add_toggle_row("exp_share", "Exp. Share (Party-Wide)", "All non-fainted party members earn 50% XP after battle", func() -> bool: return TrainerSettings.exp_share_enabled, func(v: bool) -> void:
				TrainerSettings.set_exp_share_enabled(v, true)
				option_changed.emit("exp_share", v)
			)
		Tab.BATTLE:
			_add_cycle_row("battle_style_tab", "Battle Style", "Switch between Real-Time Arena and Classic Pokémon Turn-Based battles (can also toggle in battle!)", ["Real-Time", "Classic Turn-Based"], func() -> int:
				return 1 if TrainerSettings.is_turn_based_battle() else 0
			, func(idx: int) -> void:
				var bs := "turn_based" if idx == 1 else "realtime"
				TrainerSettings.set_battle_style(bs, true)
				option_changed.emit("battle_style", bs)
			)
			_add_toggle_row("battle_animations", "Battle Animations", "Full move VFX, elemental sparks & impact flashes in combat", func() -> bool: return TrainerSettings.battle_animations_enabled, func(v: bool) -> void:
				TrainerSettings.set_battle_animations_enabled(v, true)
				option_changed.emit("battle_animations", v)
			)
			_add_toggle_row("start_in_manual", "Start Battles in Manual", "Begin PB Ranked fights in Manual steering", func() -> bool: return TrainerSettings.start_in_manual, func(v: bool) -> void:
				TrainerSettings.set_start_in_manual(v, true)
				option_changed.emit("start_in_manual", v)
			)
			_add_toggle_row("auto_attacks", "Auto Attacks for Me", "Partner casts ready moves automatically", func() -> bool: return TrainerSettings.auto_attacks_enabled, func(v: bool) -> void:
				TrainerSettings.set_auto_attacks_enabled(v, true)
				option_changed.emit("auto_attacks", v)
			)
			_add_toggle_row("auto_guard", "Auto Guard for Me", "AI triggers timed Guard vs incoming hits", func() -> bool: return TrainerSettings.auto_guard_enabled, func(v: bool) -> void:
				TrainerSettings.set_auto_guard_enabled(v, true)
				option_changed.emit("auto_guard", v)
			)
			_add_toggle_row("dont_queue", "Don't Queue Presses", "Ignore move presses while on cooldown", func() -> bool: return TrainerSettings.dont_queue_presses, func(v: bool) -> void:
				TrainerSettings.set_dont_queue_presses(v, true)
				option_changed.emit("dont_queue", v)
			)
			_add_toggle_row("calm_camera", "Calm Camera (No Shake/Zoom)", "Disable hit-stop, screen shake & battle zoom", func() -> bool: return TrainerSettings.calm_camera, func(v: bool) -> void:
				TrainerSettings.set_calm_camera(v, true)
				option_changed.emit("calm_camera", v)
			)
		Tab.DISPLAY_CONTROLS:
			_add_cycle_row("window_mode", "Window Mode", "Fullscreen, Borderless, or Windowed", ["Fullscreen", "Borderless", "Windowed"], func() -> int:
				return maxi(0, TrainerSettings.VALID_WINDOW_MODES.find(TrainerSettings.window_mode))
			, func(idx: int) -> void:
				var wm := TrainerSettings.VALID_WINDOW_MODES[clampi(idx, 0, 2)]
				TrainerSettings.set_window_mode(wm, true)
				option_changed.emit("window_mode", wm)
			)
			_add_toggle_row("vsync", "VSync", "Sync frame output to eliminate screen tearing", func() -> bool: return TrainerSettings.vsync_enabled, func(v: bool) -> void:
				TrainerSettings.set_vsync_enabled(v, true)
				option_changed.emit("vsync", v)
			)
			_add_toggle_row("show_control_bar", "Show Control Bar", "Toggle bottom Move / Interact / Map hint bar", func() -> bool: return TrainerSettings.show_control_bar, func(v: bool) -> void:
				TrainerSettings.set_show_control_bar(v, true)
				option_changed.emit("show_control_bar", v)
			)
			var get_preset_idx := func() -> int:
				if TrainerSettings == null:
					return 0
				return maxi(0, TrainerSettings.VALID_CONTROL_PRESETS.find(TrainerSettings.control_preset))
			var set_preset_idx := func(idx: int) -> void:
				if TrainerSettings != null:
					var chosen := TrainerSettings.VALID_CONTROL_PRESETS[clampi(idx, 0, TrainerSettings.VALID_CONTROL_PRESETS.size() - 1)]
					TrainerSettings.apply_control_preset(chosen, true)
					option_changed.emit("control_preset", chosen)
					_set_status("Preset: %s (applied & saved)" % TrainerSettings.get_control_preset_label(chosen))
					call_deferred("_rebuild_tab_rows")
			_add_cycle_row(
				"control_preset",
				"Keybind Layout Preset",
				TrainerSettings.get_control_preset_description() if TrainerSettings != null else "Choose Standard or Right-Handed alternate controls",
				["Standard", "RH Arrows", "RH JKLI"],
				get_preset_idx,
				set_preset_idx
			)
			var sec_lbl := Label.new()
			sec_lbl.text = "KEYBIND / CONTROLLER REMAPPING (Click or [E] to Rebind)"
			sec_lbl.add_theme_font_override("font", ZoneBannerRibbon.get_title_font())
			sec_lbl.add_theme_font_size_override("font_size", 7)
			sec_lbl.add_theme_color_override("font_color", Color("#FFB84D"))
			_content_box.add_child(sec_lbl)
			for spec in CONTROL_ROWS:
				_add_rebind_row(str(spec["action"]), str(spec["label"]))

	_selected_row_idx = clampi(_selected_row_idx, 0, maxi(0, _row_entries.size() - 1))
	_highlight_selected_row()


func _add_extinction_status_row() -> void:
	var is_ext: bool = GameState != null and GameState.is_extinction_mode
	var fallen: int = GameState.extinction_memorial.size() if GameState != null else 0
	var zones_used: int = GameState.extinction_zone_catches.size() if GameState != null else 0
	var idx := _row_entries.size()
	var sub_txt := ("One-Life Permadeath · No Revives · Fallen: %d · Zones Claimed: %d" % [fallen, zones_used]) if is_ext else "Locked per save file (enable Extinction Mode when starting a New Game)"
	var shell := _create_row_shell(idx, "Extinction Mode / One-Life Rules", sub_txt)
	var hbox: HBoxContainer = shell["hbox"] as HBoxContainer
	var title_font := MesozoicUIStyle.get_title_font()

	var badge := PanelContainer.new()
	badge.name = "ExtinctionRowBadge"
	badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	badge.custom_minimum_size = Vector2(114.0, 16.0)
	badge.add_theme_stylebox_override("panel", _pt_sb("btn_crimson_bronze" if is_ext else "recessed_slate_pill", 6.0, 2.0))
	var bl := Label.new()
	bl.text = "ONE-LIFE ACTIVE" if is_ext else "STANDARD RULES"
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bl.add_theme_font_override("font", title_font)
	bl.add_theme_font_size_override("font_size", 6)
	bl.add_theme_color_override("font_color", Color("#FF9A8A") if is_ext else MesozoicUIStyle.COL_AMBER_GOLD)
	badge.add_child(bl)
	hbox.add_child(badge)

	_row_entries.append({
		"key": "extinction_mode_status",
		"panel": shell["panel"],
		"adjust": func(_dir: int) -> void: _set_status("Ruleset is locked per save slot."),
		"activate": func() -> void: _set_status("Ruleset is locked per save slot."),
	})


func _create_row_shell(row_idx: int, label_txt: String, sub_txt: String) -> Dictionary:
	var title_font := MesozoicUIStyle.get_title_font()
	var body_font := MesozoicUIStyle.get_pixel_font()

	var pnl := PanelContainer.new()
	pnl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pnl.add_theme_stylebox_override("panel", _pt_sb("plaque_slate_row", 9.0, 3.0))
	_content_box.add_child(pnl)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	pnl.add_child(hbox)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 0)
	hbox.add_child(left)

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.add_theme_font_override("font", title_font)
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_CREAM_TEXT)
	left.add_child(lbl)

	if not sub_txt.is_empty():
		var sl := Label.new()
		sl.text = sub_txt
		sl.clip_text = true
		sl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.add_theme_font_override("font", body_font)
		sl.add_theme_font_size_override("font_size", 5)
		sl.add_theme_color_override("font_color", MesozoicUIStyle.COL_MUTED_SAND)
		left.add_child(sl)

	var cap_idx := row_idx
	pnl.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_selected_row_idx = cap_idx
			_highlight_selected_row()
	)
	return { "panel": pnl, "hbox": hbox }


func _add_slider_row(key: String, label_txt: String, sub_txt: String, getter: Callable, setter: Callable) -> void:
	var idx := _row_entries.size()
	var shell := _create_row_shell(idx, label_txt, sub_txt)
	var hbox: HBoxContainer = shell["hbox"] as HBoxContainer
	var title_font := ZoneBannerRibbon.get_title_font()

	var minus_btn := _make_action_btn("-", "slate", title_font)
	minus_btn.custom_minimum_size = Vector2(20.0, 16.0)
	minus_btn.add_theme_stylebox_override("normal", _pt_sb("recessed_slate_pill", 3.0, 1.5))
	hbox.add_child(minus_btn)

	var slider := HSlider.new()
	slider.name = "Slider_" + key
	slider.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 5.0
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size = Vector2(94.0, 16.0)
	var track_sb := _pt_sb("recessed_slate_pill", 0.0, 2.5)
	var fill_sb := _pt_sb("plaque_amber_selected", 0.0, 2.5)
	var fill_hi_sb := _pt_sb("header_bronze_bar", 0.0, 2.5)
	slider.add_theme_stylebox_override("slider", track_sb)
	slider.add_theme_stylebox_override("grabber_area", fill_sb)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_hi_sb)
	slider.add_theme_icon_override("grabber", _get_slider_grabber_tex(false))
	slider.add_theme_icon_override("grabber_highlight", _get_slider_grabber_tex(true))
	var cur_pct := roundf(float(getter.call()) * 20.0) * 5.0
	slider.value = cur_pct
	hbox.add_child(slider)

	var plus_btn := _make_action_btn("+", "slate", title_font)
	plus_btn.custom_minimum_size = Vector2(20.0, 16.0)
	plus_btn.add_theme_stylebox_override("normal", _pt_sb("recessed_slate_pill", 3.0, 1.5))
	hbox.add_child(plus_btn)

	var pct_lbl := Label.new()
	pct_lbl.custom_minimum_size = Vector2(34.0, 16.0)
	pct_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pct_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pct_lbl.text = "MUTE" if cur_pct <= 0.1 else "%d%%" % int(cur_pct)
	pct_lbl.add_theme_font_override("font", title_font)
	pct_lbl.add_theme_font_size_override("font_size", 8)
	pct_lbl.add_theme_color_override("font_color", Color("#FFB84D"))
	hbox.add_child(pct_lbl)

	var apply_pct := func(new_pct: float) -> void:
		var snapped := clampf(roundf(new_pct / 5.0) * 5.0, 0.0, 100.0)
		slider.set_value_no_signal(snapped)
		pct_lbl.text = "MUTE" if snapped <= 0.1 else "%d%%" % int(snapped)
		setter.call(snapped / 100.0)
		_set_status("%s: %s (saved)" % [label_txt, pct_lbl.text])

	slider.value_changed.connect(func(v: float) -> void:
		_selected_row_idx = idx
		_highlight_selected_row()
		apply_pct.call(v)
	)
	minus_btn.pressed.connect(func() -> void:
		_selected_row_idx = idx
		_highlight_selected_row()
		apply_pct.call(slider.value - 5.0)
	)
	plus_btn.pressed.connect(func() -> void:
		_selected_row_idx = idx
		_highlight_selected_row()
		apply_pct.call(slider.value + 5.0)
	)

	_row_entries.append({
		"key": key,
		"panel": shell["panel"],
		"adjust": func(dir: int) -> void: apply_pct.call(slider.value + float(dir) * 5.0),
		"activate": func() -> void: apply_pct.call(slider.value + 5.0 if slider.value < 100.0 else 0.0),
	})


func _add_toggle_row(key: String, label_txt: String, sub_txt: String, getter: Callable, setter: Callable) -> void:
	_add_cycle_row(key, label_txt, sub_txt, ["OFF", "ON"], func() -> int:
		return 1 if bool(getter.call()) else 0
	, func(i: int) -> void:
		setter.call(i == 1)
	)


func _add_cycle_row(key: String, label_txt: String, sub_txt: String, choices: Array[String], get_idx: Callable, set_idx: Callable) -> void:
	var idx := _row_entries.size()
	var shell := _create_row_shell(idx, label_txt, sub_txt)
	var hbox: HBoxContainer = shell["hbox"] as HBoxContainer
	var title_font := ZoneBannerRibbon.get_title_font()

	var left_btn := _make_action_btn("<", "slate", title_font)
	left_btn.custom_minimum_size = Vector2(18.0, 16.0)
	hbox.add_child(left_btn)

	var val_btn := _make_action_btn("", "slate", title_font)
	val_btn.name = "Cycle_" + key
	val_btn.custom_minimum_size = Vector2(76.0, 16.0)
	hbox.add_child(val_btn)

	var right_btn := _make_action_btn(">", "slate", title_font)
	right_btn.custom_minimum_size = Vector2(18.0, 16.0)
	hbox.add_child(right_btn)

	var sync_lbl := func() -> void:
		var ci := clampi(int(get_idx.call()), 0, choices.size() - 1)
		val_btn.text = choices[ci].to_upper()
		var is_on := val_btn.text == "ON" or val_btn.text == "INSTANT" or val_btn.text == "AUTOMATIC" or val_btn.text == "HARD MODE" or val_btn.text == "RH ARROWS" or val_btn.text == "RH JKLI" or val_btn.text == "STORY"
		val_btn.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT if is_on else MesozoicUIStyle.COL_CREAM_TEXT)
		val_btn.add_theme_stylebox_override("normal", _pt_sb("plaque_amber_selected" if is_on else "recessed_slate_pill", 6.0, 2.0))

	sync_lbl.call()

	var step_fn := func(dir: int) -> void:
		_selected_row_idx = idx
		_highlight_selected_row()
		var cur := int(get_idx.call())
		var nxt := (cur + dir + choices.size()) % choices.size()
		set_idx.call(nxt)
		sync_lbl.call()
		_play_ui_confirm()
		_set_status("%s: %s (saved)" % [label_txt, choices[nxt]])

	left_btn.pressed.connect(func() -> void: step_fn.call(-1))
	right_btn.pressed.connect(func() -> void: step_fn.call(1))
	val_btn.pressed.connect(func() -> void: step_fn.call(1))

	_row_entries.append({
		"key": key,
		"panel": shell["panel"],
		"adjust": step_fn,
		"activate": func() -> void: step_fn.call(1),
	})


func _add_rebind_row(action_name: String, label_txt: String) -> void:
	var idx := _row_entries.size()
	var shell := _create_row_shell(idx, label_txt, "")
	var hbox: HBoxContainer = shell["hbox"] as HBoxContainer
	var title_font := ZoneBannerRibbon.get_title_font()

	var is_capturing := (_capture_action == action_name)
	var bind_txt := "PRESS KEY / BTN..." if is_capturing else (TrainerSettings.get_action_binding_label(action_name) if TrainerSettings != null else "?")
	var btn := _make_action_btn(
		bind_txt,
		"amber" if is_capturing else "slate",
		title_font
	)
	btn.name = "Rebind_" + action_name
	btn.custom_minimum_size = Vector2(112.0, 16.0)
	hbox.add_child(btn)

	var begin_capture := func() -> void:
		_selected_row_idx = idx
		_capture_action = action_name
		_play_ui_confirm()
		_set_status("Listening for '%s'... Press any key or button (ESC cancels)" % label_txt)
		_rebuild_tab_rows()

	btn.pressed.connect(begin_capture)
	_row_entries.append({
		"key": "control_" + action_name,
		"panel": shell["panel"],
		"adjust": func(_dir: int) -> void: pass,
		"activate": begin_capture,
	})


func _move_row_selection(delta: int) -> void:
	if _row_entries.is_empty():
		return
	_selected_row_idx = (_selected_row_idx + delta + _row_entries.size()) % _row_entries.size()
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -5.0)
	_highlight_selected_row()


func _adjust_selected_row(dir: int) -> void:
	if _selected_row_idx < 0 or _selected_row_idx >= _row_entries.size():
		return
	var fn: Callable = _row_entries[_selected_row_idx]["adjust"] as Callable
	if fn.is_valid():
		fn.call(dir)


func _activate_selected_row() -> void:
	if _selected_row_idx < 0 or _selected_row_idx >= _row_entries.size():
		return
	var fn: Callable = _row_entries[_selected_row_idx]["activate"] as Callable
	if fn.is_valid():
		fn.call()


func _highlight_selected_row() -> void:
	var focus_sb := _pt_sb("plaque_amber_selected", 9.0, 3.0)
	var normal_sb := _pt_sb("plaque_slate_row", 9.0, 3.0)
	for i in range(_row_entries.size()):
		var p := _row_entries[i]["panel"] as PanelContainer
		if is_instance_valid(p):
			p.add_theme_stylebox_override("panel", focus_sb if i == _selected_row_idx else normal_sb)
			if i == _selected_row_idx and is_instance_valid(_scroll_container):
				_scroll_container.ensure_control_visible(p)


func _show_reset_confirmation() -> void:
	_confirm_reset_open = true
	if is_instance_valid(_reset_confirm_overlay):
		_reset_confirm_overlay.visible = true
	_play_ui_confirm()


func _hide_reset_confirmation() -> void:
	_confirm_reset_open = false
	if is_instance_valid(_reset_confirm_overlay):
		_reset_confirm_overlay.visible = false
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.0, -4.0)


func _confirm_reset_defaults() -> void:
	_confirm_reset_open = false
	if is_instance_valid(_reset_confirm_overlay):
		_reset_confirm_overlay.visible = false
	if TrainerSettings != null:
		TrainerSettings.reset_all_to_defaults(true)
	_play_ui_confirm()
	_set_status("All options & keybinds reset to defaults!")
	_rebuild_tab_rows()


func _set_status(msg: String) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = msg


func _play_ui_confirm() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.0, -4.0)
