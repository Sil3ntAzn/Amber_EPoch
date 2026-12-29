class_name TrainerSettingsPopup
extends CanvasLayer

## Gen 5 Paleo-Tech TrainerSettings overlay (audio sliders, text speed, gameplay toggles,
## and custom InputMap controls). Wired directly to the global TrainerSettings autoload
## (user://trainer_settings.cfg) with full keyboard/gamepad navigation and saves on close.

signal closed

const TEXT_SPEEDS: Array[String] = ["slow", "normal", "fast", "instant"]

@export var pixel_font: Font

var _master_slider: HSlider = null
var _bgm_slider: HSlider = null
var _sfx_slider: HSlider = null
var _master_val_lbl: Label = null
var _bgm_val_lbl: Label = null
var _sfx_val_lbl: Label = null
var _speed_btn: Button = null
var _game_speed_btn: Button = null
var _instant_text_btn: Button = null
var _shake_btn: Button = null
var _autosave_btn: Button = null
var _tutorial_btn: Button = null
var _start_manual_btn: Button = null
var _battle_style_btn: Button = null
var _no_queue_btn: Button = null
var _cam_mode_btn: Button = null
var _calm_cam_btn: Button = null
var _min_grind_btn: Button = null
var _preset_btn: Button = null
var _ctrl_lbl: Label = null
var _close_btn: Button = null
var _current_speed_idx: int = 1


func _init(font: Font = null) -> void:
	pixel_font = font
	layer = 92
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.push_modal_overlay(self)
	var cur_speed := TrainerSettings.text_speed.to_lower()
	_current_speed_idx = maxi(0, TEXT_SPEEDS.find(cur_speed))
	_build_ui()
	_sync_from_autoload()
	if is_instance_valid(_master_slider):
		_master_slider.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	_commit_settings(true)
	BattleSFX.play_cue("cancel", self)
	closed.emit()
	queue_free()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(354.0, 0.0)
	panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 7.0, 10.0, 7.0)
	)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	panel.add_child(vbox)

	var header := Label.new()
	header.text = "OPTIONS & BATTLE GUIDE"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(header, 8, Color("#FFE28A"))
	vbox.add_child(header)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 1.0)
	sep.color = Color("#8C6239")
	vbox.add_child(sep)

	# [audio] sliders
	var m_row := _make_slider_row("MASTER VOL")
	_master_slider = m_row["slider"] as HSlider
	_master_val_lbl = m_row["value"] as Label
	_master_slider.value_changed.connect(_on_slider_changed)
	vbox.add_child(m_row["row"] as HBoxContainer)

	var b_row := _make_slider_row("BGM VOLUME")
	_bgm_slider = b_row["slider"] as HSlider
	_bgm_val_lbl = b_row["value"] as Label
	_bgm_slider.value_changed.connect(_on_slider_changed)
	vbox.add_child(b_row["row"] as HBoxContainer)

	var s_row := _make_slider_row("SFX VOLUME")
	_sfx_slider = s_row["slider"] as HSlider
	_sfx_val_lbl = s_row["value"] as Label
	_sfx_slider.value_changed.connect(_on_slider_changed)
	vbox.add_child(s_row["row"] as HBoxContainer)

	# [gameplay] toggles
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 5)
	vbox.add_child(row1)

	_speed_btn = _make_button("TEXT: NORMAL")
	_speed_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speed_btn.pressed.connect(_cycle_text_speed)
	row1.add_child(_speed_btn)

	_shake_btn = _make_button("SHAKE: ON")
	_shake_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shake_btn.pressed.connect(func() -> void:
		TrainerSettings.set_screen_shake_enabled(not TrainerSettings.screen_shake_enabled, false)
		_update_labels()
		BattleSFX.play_cue("confirm", self)
	)
	row1.add_child(_shake_btn)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 5)
	vbox.add_child(row2)

	_autosave_btn = _make_button("AUTOSAVE: ON")
	_autosave_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_autosave_btn.pressed.connect(func() -> void:
		TrainerSettings.set_auto_save_enabled(not TrainerSettings.auto_save_enabled, false)
		_update_labels()
		BattleSFX.play_cue("confirm", self)
	)
	row2.add_child(_autosave_btn)

	_tutorial_btn = _make_button("TUTORIALS: ON")
	_tutorial_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tutorial_btn.pressed.connect(func() -> void:
		TrainerSettings.set_battle_tutorial_prompts(not TrainerSettings.battle_tutorial_prompts, false)
		_update_labels()
		BattleSFX.play_cue("confirm", self)
	)
	row2.add_child(_tutorial_btn)

	var row3 := HBoxContainer.new()
	row3.add_theme_constant_override("separation", 5)
	vbox.add_child(row3)

	_game_speed_btn = _make_button("SPEED: 1.0x [F2]")
	_game_speed_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_game_speed_btn.pressed.connect(func() -> void:
		TrainerSettings.toggle_game_speed(false)
		_update_labels()
		BattleSFX.play_cue("confirm", self)
	)
	row3.add_child(_game_speed_btn)

	_instant_text_btn = _make_button("INSTANT TEXT: OFF")
	_instant_text_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_instant_text_btn.pressed.connect(func() -> void:
		TrainerSettings.set_instant_text_enabled(not TrainerSettings.instant_text_enabled, false)
		_update_labels()
		BattleSFX.play_cue("confirm", self)
	)
	row3.add_child(_instant_text_btn)

	# [battle] Battle Style & PB Ranked control/camera toggles
	var row_style := HBoxContainer.new()
	row_style.add_theme_constant_override("separation", 5)
	vbox.add_child(row_style)

	_battle_style_btn = _make_button("BATTLE STYLE: REAL-TIME", true)
	_battle_style_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_battle_style_btn.tooltip_text = "Toggle between Real-Time Arena and Classic Pokémon Turn-Based battles"
	_battle_style_btn.pressed.connect(func() -> void:
		TrainerSettings.toggle_battle_style(true)
		_update_labels()
		BattleSFX.play_cue("confirm", self)
	)
	row_style.add_child(_battle_style_btn)

	var row4 := HBoxContainer.new()
	row4.add_theme_constant_override("separation", 5)
	vbox.add_child(row4)

	_start_manual_btn = _make_button("START MANUAL: OFF")
	_start_manual_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_manual_btn.pressed.connect(func() -> void:
		TrainerSettings.set_start_in_manual(not TrainerSettings.start_in_manual, false)
		_update_labels()
		BattleSFX.play_cue("confirm", self)
	)
	row4.add_child(_start_manual_btn)

	_no_queue_btn = _make_button("NO-QUEUE: OFF")
	_no_queue_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_no_queue_btn.pressed.connect(func() -> void:
		TrainerSettings.set_dont_queue_presses(not TrainerSettings.dont_queue_presses, false)
		_update_labels()
		BattleSFX.play_cue("confirm", self)
	)
	row4.add_child(_no_queue_btn)

	var row5 := HBoxContainer.new()
	row5.add_theme_constant_override("separation", 5)
	vbox.add_child(row5)

	_cam_mode_btn = _make_button("CAM: SIDE VIEW")
	_cam_mode_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cam_mode_btn.pressed.connect(func() -> void:
		TrainerSettings.toggle_battle_camera_mode(false)
		_update_labels()
		BattleSFX.play_cue("confirm", self)
	)
	row5.add_child(_cam_mode_btn)

	_calm_cam_btn = _make_button("CALM CAM: OFF")
	_calm_cam_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_calm_cam_btn.pressed.connect(func() -> void:
		TrainerSettings.set_calm_camera(not TrainerSettings.calm_camera, false)
		_update_labels()
		BattleSFX.play_cue("confirm", self)
	)
	row5.add_child(_calm_cam_btn)

	var row6 := HBoxContainer.new()
	row6.add_theme_constant_override("separation", 5)
	vbox.add_child(row6)

	_min_grind_btn = _make_button("MIN GRIND (31 IVs): OFF")
	_min_grind_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_min_grind_btn.tooltip_text = "All creatures have perfect 31 IVs & 0 EVs (no EV training needed)"
	_min_grind_btn.pressed.connect(func() -> void:
		DifficultyManager.set_minimal_grinding_enabled(not DifficultyManager.is_minimal_grinding_enabled(), false)
		_update_labels()
		BattleSFX.play_cue("confirm", self)
	)
	row6.add_child(_min_grind_btn)

	_preset_btn = _make_button("KEYS: STANDARD")
	_preset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preset_btn.tooltip_text = "Switch between Standard, Right-Hand Arrows (Arrows+QWER), and Right-Hand Two-Hand (WASD+JKLI)"
	_preset_btn.pressed.connect(func() -> void:
		TrainerSettings.cycle_control_preset(true)
		_update_labels()
		BattleSFX.play_cue("confirm", self)
	)
	row6.add_child(_preset_btn)

	# [controls] live binding readout + reset
	var ctrl_panel := PanelContainer.new()
	ctrl_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.make_recessed_tray_9slice(11, 3, Color("#8C6239"))
	)
	vbox.add_child(ctrl_panel)

	_ctrl_lbl = Label.new()
	_ctrl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ctrl_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_ctrl_lbl, 5, Color("#F2EAD3"))
	ctrl_panel.add_child(_ctrl_lbl)

	# Bottom actions
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 4)
	vbox.add_child(btn_row)

	var guide_btn := _make_button("GUIDE")
	guide_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guide_btn.tooltip_text = "Open the Tactical Field Guide & Combat Reference"
	guide_btn.pressed.connect(func() -> void:
		var manual := BattleManualPopup.new(0, pixel_font)
		add_child(manual)
	)
	btn_row.add_child(guide_btn)

	var reset_ctrl_btn := _make_button("RESET KEYS", false, true)
	reset_ctrl_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_ctrl_btn.pressed.connect(func() -> void:
		TrainerSettings.reset_controls_to_default(false)
		_update_labels()
		BattleSFX.play_cue("parry", self)
	)
	btn_row.add_child(reset_ctrl_btn)

	var test_sfx_btn := _make_button("TEST SFX")
	test_sfx_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	test_sfx_btn.tooltip_text = "Preview the Shiny Chime audio volume"
	test_sfx_btn.pressed.connect(func() -> void:
		_commit_settings(false)
		MesozoicVFXManager.play_shiny_chime_sfx(0.0, self)
	)
	btn_row.add_child(test_sfx_btn)

	var import_pif_btn := _make_button("IMPORT PIF")
	import_pif_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	import_pif_btn.tooltip_text = "Import Shiny chime, SFX, cries & BGM from a local Infinite Fusion folder"
	import_pif_btn.pressed.connect(_open_pif_import_dialog)
	btn_row.add_child(import_pif_btn)

	_close_btn = _make_button("SAVE & CLOSE", true)
	_close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_close_btn.pressed.connect(close)
	btn_row.add_child(_close_btn)


func _open_pif_import_dialog() -> void:
	var dlg := FileDialog.new()
	dlg.title = "Select Pokemon Infinite Fusion Folder"
	dlg.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	dlg.access = FileDialog.ACCESS_FILESYSTEM
	dlg.use_native_dialog = true
	dlg.dir_selected.connect(func(dir_path: String) -> void:
		var sync_mgr := get_node_or_null("/root/AssetSyncManager")
		if is_instance_valid(sync_mgr) and sync_mgr.has_method("import_from_local_pif_folder"):
			var summary: Dictionary = sync_mgr.call("import_from_local_pif_folder", dir_path)
			if is_instance_valid(_ctrl_lbl):
				if bool(summary.get("ok", false)):
					_ctrl_lbl.text = "PIF SYNCED: %d SFX | %d CRIES | %d BGM%s" % [
						int(summary.get("sfx_copied", 0)),
						int(summary.get("cries_copied", 0)),
						int(summary.get("bgm_copied", 0)),
						" | SHINY OK" if bool(summary.get("shiny_chime_imported", false)) else "",
					]
				else:
					_ctrl_lbl.text = "PIF IMPORT FAILED — CHECK FOLDER PATH"
			if bool(summary.get("shiny_chime_imported", false)):
				MesozoicVFXManager.play_shiny_chime_sfx(0.0, self)
			else:
				BattleSFX.play_cue("confirm", self)
		dlg.queue_free()
	)
	dlg.canceled.connect(dlg.queue_free)
	add_child(dlg)
	dlg.popup_centered_ratio(0.75)


func _make_slider_row(label_text: String) -> Dictionary:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(76.0, 0.0)
	_style_label(lbl, 6, Color("#F2EAD3"))
	hbox.add_child(lbl)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 5.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(slider)

	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(30.0, 0.0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(val_lbl, 6, Color("#FFE28A"))
	hbox.add_child(val_lbl)

	return { "row": hbox, "slider": slider, "value": val_lbl }


func _sync_from_autoload() -> void:
	_master_slider.set_value_no_signal(round(TrainerSettings.master_volume * 100.0))
	_bgm_slider.set_value_no_signal(round(TrainerSettings.bgm_volume * 100.0))
	_sfx_slider.set_value_no_signal(round(TrainerSettings.sfx_volume * 100.0))
	_current_speed_idx = maxi(0, TEXT_SPEEDS.find(TrainerSettings.text_speed))
	_update_labels()


func _on_slider_changed(_val: float) -> void:
	_update_labels()
	_commit_settings(false)


func _cycle_text_speed() -> void:
	_current_speed_idx = (_current_speed_idx + 1) % TEXT_SPEEDS.size()
	_update_labels()
	_commit_settings(false)
	BattleSFX.play_cue("confirm", self)


func _update_labels() -> void:
	_master_val_lbl.text = "%d%%" % int(_master_slider.value)
	_bgm_val_lbl.text = "%d%%" % int(_bgm_slider.value)
	_sfx_val_lbl.text = "%d%%" % int(_sfx_slider.value)
	_speed_btn.text = "TEXT: %s" % TEXT_SPEEDS[_current_speed_idx].to_upper()
	_shake_btn.text = "SHAKE: %s" % ("ON" if TrainerSettings.screen_shake_enabled else "OFF")
	_autosave_btn.text = "AUTOSAVE: %s" % ("ON" if TrainerSettings.auto_save_enabled else "OFF")
	_tutorial_btn.text = "TUTORIALS: %s" % ("ON" if TrainerSettings.battle_tutorial_prompts else "OFF")
	if is_instance_valid(_game_speed_btn):
		var spd_tag := "2.0x >>" if TrainerSettings.get_base_time_scale() >= 1.5 else "1.0x"
		_game_speed_btn.text = "SPEED: %s [F2]" % spd_tag
	if is_instance_valid(_instant_text_btn):
		_instant_text_btn.text = "INSTANT TEXT: %s" % ("ON" if TrainerSettings.instant_text_enabled else "OFF")
	if is_instance_valid(_battle_style_btn):
		_battle_style_btn.text = "BATTLE STYLE: %s" % ("CLASSIC TURN-BASED" if TrainerSettings.is_turn_based_battle() else "REAL-TIME ARENA")
	if is_instance_valid(_start_manual_btn):
		_start_manual_btn.text = "START MANUAL: %s" % ("ON" if TrainerSettings.start_in_manual else "OFF")
	if is_instance_valid(_no_queue_btn):
		_no_queue_btn.text = "NO-QUEUE: %s" % ("ON" if TrainerSettings.dont_queue_presses else "OFF")
	if is_instance_valid(_cam_mode_btn):
		_cam_mode_btn.text = "CAM: %s" % ("BEHIND 3D" if TrainerSettings.battle_camera_mode == "behind" else "SIDE VIEW")
	if is_instance_valid(_calm_cam_btn):
		_calm_cam_btn.text = "CALM CAM: %s" % ("ON" if TrainerSettings.calm_camera else "OFF")
	if is_instance_valid(_min_grind_btn):
		_min_grind_btn.text = "MIN GRIND (31 IVs): %s" % ("ON" if DifficultyManager.is_minimal_grinding_enabled() else "OFF")
	if is_instance_valid(_preset_btn):
		_preset_btn.text = "KEYS: %s" % TrainerSettings.get_control_preset_label()
	_ctrl_lbl.text = "PRESET: %s  |  INTERACT: %s  |  MOVES: %s/%s/%s/%s  |  BUG REPORT: F9" % [
		TrainerSettings.get_control_preset_label(),
		TrainerSettings.get_action_binding_label("interact"),
		TrainerSettings.get_action_binding_label("move_1"),
		TrainerSettings.get_action_binding_label("move_2"),
		TrainerSettings.get_action_binding_label("move_3"),
		TrainerSettings.get_action_binding_label("move_4"),
	]


func _commit_settings(save_to_disk: bool) -> void:
	TrainerSettings.apply_from_dict({
		"master_volume": _master_slider.value / 100.0,
		"bgm_volume": _bgm_slider.value / 100.0,
		"sfx_volume": _sfx_slider.value / 100.0,
		"text_speed": TEXT_SPEEDS[_current_speed_idx],
	}, save_to_disk)


func _make_button(text: String, primary: bool = false, danger: bool = false) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.custom_minimum_size = Vector2(0.0, 14.0)
	var f := MesozoicUIStyle.get_pixel_font(pixel_font)
	if f != null:
		btn.add_theme_font_override("font", f)
	btn.add_theme_font_size_override("font_size", 6)
	if danger:
		btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 6.0, 2.0, 6.0, 2.0))
		btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 6.0, 2.0, 6.0, 2.0))
		btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 6.0, 2.0, 6.0, 2.0))
		btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 6.0, 2.0, 6.0, 2.0))
		btn.add_theme_color_override("font_color", Color("#FFE8D8"))
	elif primary:
		btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 2.0, 6.0, 2.0))
		btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 2.0, 6.0, 2.0))
		btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 2.0, 6.0, 2.0))
		btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 2.0, 6.0, 2.0))
		btn.add_theme_color_override("font_color", Color("#FFF3D0"))
	else:
		btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 8.0, 2.0, 8.0, 2.0))
		btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_hover", 8.0, 2.0, 8.0, 2.0))
		btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 8.0, 2.0, 8.0, 2.0))
		btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 8.0, 2.0, 8.0, 2.0))
		btn.add_theme_color_override("font_color", Color("#F2EAD3"))
	btn.add_theme_color_override("font_hover_color", Color("#FFE28A"))
	btn.add_theme_color_override("font_focus_color", Color("#FFE28A"))
	return btn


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
