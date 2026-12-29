class_name NameRaterModal
extends CanvasLayer

## Bram's Carved-Bronze Name Rater Modal (res://ui/name_rater_modal.gd).
## Renames any caught creature in GameState.party cleanly via GameState.rename_creature().

signal closed
signal creature_renamed(party_index: int, new_name: String)

var selected_party_idx: int = 0
var _party_box: VBoxContainer = null
var _name_input: LineEdit = null
var _current_lbl: Label = null
var _status_lbl: Label = null
var _close_btn: Button = null
var _apply_btn: Button = null
var _reset_btn: Button = null
var _party_btns: Array[Button] = []
var _party_btn_by_idx: Dictionary = {}


func _init() -> void:
	layer = 86
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	_build_ui()
	_refresh_party()


func _exit_tree() -> void:
	MesozoicUIStyle.pop_modal_overlay(self)


func _input(event: InputEvent) -> void:
	var is_joy_b := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if event.is_action_pressed("ui_cancel") or is_joy_b:
		get_viewport().set_input_as_handled()
		close_modal()


func close_modal() -> void:
	MesozoicUIStyle.pop_modal_overlay(self)
	closed.emit()
	queue_free()


func _build_ui() -> void:
	var fnt := MesozoicUIStyle.get_pixel_font()
	var tfnt := MesozoicUIStyle.get_title_font()

	var root := Control.new()
	root.name = "NameRaterModalRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.03, 0.03, 0.05, 0.72)
	root.add_child(scrim)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(328, 196)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	cc.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	panel.add_child(vb)

	var hdr := PanelContainer.new()
	hdr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar", 6.0, 3.0, 6.0, 3.0))
	vb.add_child(hdr)

	var hhb := HBoxContainer.new()
	hdr.add_child(hhb)

	var title := Label.new()
	title.text = "BRAM · NAME RATER"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", tfnt)
	title.add_theme_font_size_override("font_size", 7)
	title.add_theme_color_override("font_color", Color("#FFE28A"))
	hhb.add_child(title)

	_close_btn = Button.new()
	_close_btn.text = "ESC"
	MesozoicUIStyle.style_bronze_button(_close_btn, fnt, 5, false, true)
	_close_btn.pressed.connect(close_modal)
	hhb.add_child(_close_btn)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	vb.add_child(body)

	var left_tray := PanelContainer.new()
	left_tray.custom_minimum_size = Vector2(128, 0)
	left_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	left_tray.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 5.0, 6.0, 5.0))
	body.add_child(left_tray)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(scroll)
	left_tray.add_child(scroll)

	var l_pad := MarginContainer.new()
	l_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_pad.add_theme_constant_override("margin_right", 4)
	scroll.add_child(l_pad)

	_party_box = VBoxContainer.new()
	_party_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_box.add_theme_constant_override("separation", 3)
	l_pad.add_child(_party_box)

	var right_tray := PanelContainer.new()
	right_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	right_tray.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 5.0, 6.0, 5.0))
	body.add_child(right_tray)

	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 6)
	right_tray.add_child(rvb)

	_current_lbl = Label.new()
	_current_lbl.add_theme_font_override("font", fnt)
	_current_lbl.add_theme_font_size_override("font_size", 6)
	_current_lbl.add_theme_color_override("font_color", Color("#FFE28A"))
	rvb.add_child(_current_lbl)

	_name_input = LineEdit.new()
	_name_input.max_length = 14
	_name_input.placeholder_text = "Enter new nickname..."
	_name_input.add_theme_font_override("font", fnt)
	_name_input.add_theme_font_size_override("font_size", 6)
	_name_input.text_submitted.connect(func(_t: String) -> void: _on_apply_rename())
	rvb.add_child(_name_input)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 5)
	rvb.add_child(act_row)

	_apply_btn = Button.new()
	_apply_btn.text = "RENAME"
	_apply_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MesozoicUIStyle.style_bronze_button(_apply_btn, tfnt, 6, true)
	_apply_btn.pressed.connect(_on_apply_rename)
	act_row.add_child(_apply_btn)

	_reset_btn = Button.new()
	_reset_btn.text = "RESET"
	MesozoicUIStyle.style_bronze_button(_reset_btn, fnt, 5, false)
	_reset_btn.pressed.connect(_on_reset_name)
	act_row.add_child(_reset_btn)

	_status_lbl = Label.new()
	_status_lbl.text = "Pick a partner to bestow a fitting name!"
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_override("font", fnt)
	_status_lbl.add_theme_font_size_override("font_size", 5)
	_status_lbl.add_theme_color_override("font_color", Color("#D8CEB6"))
	vb.add_child(_status_lbl)


func _refresh_party() -> void:
	var fnt := MesozoicUIStyle.get_pixel_font()
	for ch in _party_box.get_children():
		ch.queue_free()
	_party_btns.clear()
	_party_btn_by_idx.clear()

	if GameState == null or GameState.party.is_empty():
		_current_lbl.text = "No party members."
		if is_instance_valid(_close_btn):
			_close_btn.call_deferred("grab_focus")
		return

	selected_party_idx = clampi(selected_party_idx, 0, GameState.party.size() - 1)
	if bool((GameState.party[selected_party_idx] as Dictionary).get("is_egg", false)):
		for fi in range(GameState.party.size()):
			if not bool((GameState.party[fi] as Dictionary).get("is_egg", false)):
				selected_party_idx = fi
				break
	for i in range(GameState.party.size()):
		var mon: Dictionary = GameState.party[i]
		var is_egg := bool(mon.get("is_egg", false))
		var dname := "FOSSIL EGG" if is_egg else str(mon.get("display_name", str(mon.get("species_id", "???")).capitalize()))
		var btn := Button.new()
		btn.text = "%d. %s" % [i + 1, dname.left(12)]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.disabled = is_egg
		MesozoicUIStyle.style_bronze_button(btn, fnt, 5, (i == selected_party_idx) and not is_egg)
		var idx_copy := i
		btn.pressed.connect(func() -> void:
			selected_party_idx = idx_copy
			_refresh_party()
		)
		_party_box.add_child(btn)
		if not is_egg:
			_party_btns.append(btn)
			_party_btn_by_idx[i] = btn

	var cur: Dictionary = GameState.party[selected_party_idx]
	var cur_is_egg := bool(cur.get("is_egg", false))
	var cur_name := "FOSSIL EGG" if cur_is_egg else str(cur.get("display_name", str(cur.get("species_id", "")).capitalize()))
	var sp_name := "UNHATCHED" if cur_is_egg else GameState.get_species_default_display_name(cur)
	_current_lbl.text = "%s (%s)" % [cur_name, sp_name]
	_name_input.text = "" if cur_is_egg else cur_name
	_name_input.editable = not cur_is_egg
	if is_instance_valid(_apply_btn):
		_apply_btn.disabled = cur_is_egg
	if is_instance_valid(_reset_btn):
		_reset_btn.disabled = cur_is_egg
	if _party_btns.is_empty():
		if is_instance_valid(_close_btn):
			_close_btn.call_deferred("grab_focus")
		return

	UIFocusHelper.ensure_focus_mode_all(_party_btns)
	UIFocusHelper.wire_vertical_list(_party_btns, true)
	var act_btns: Array = []
	if is_instance_valid(_apply_btn):
		act_btns.append(_apply_btn)
	if is_instance_valid(_reset_btn):
		act_btns.append(_reset_btn)
	UIFocusHelper.ensure_focus_mode_all(act_btns)
	UIFocusHelper.wire_horizontal_row(act_btns, true)

	var sel_btn: Button = _party_btn_by_idx.get(selected_party_idx, null) as Button
	if not is_instance_valid(sel_btn):
		sel_btn = _party_btns[0]
	if is_instance_valid(_apply_btn):
		for pb in _party_btns:
			pb.focus_neighbor_right = _apply_btn.get_path()
		_apply_btn.focus_neighbor_left = sel_btn.get_path()
		if is_instance_valid(_name_input):
			_apply_btn.focus_neighbor_top = _name_input.get_path()
			_name_input.focus_neighbor_bottom = _apply_btn.get_path()
			_name_input.focus_neighbor_left = sel_btn.get_path()
	if is_instance_valid(_reset_btn) and is_instance_valid(_name_input):
		_reset_btn.focus_neighbor_top = _name_input.get_path()
	if is_instance_valid(_close_btn) and is_instance_valid(_name_input):
		_name_input.focus_neighbor_top = _close_btn.get_path()
		_close_btn.focus_neighbor_bottom = _name_input.get_path()
	sel_btn.call_deferred("grab_focus")


func _on_apply_rename() -> void:
	if GameState == null or GameState.party.is_empty():
		return
	if selected_party_idx < 0 or selected_party_idx >= GameState.party.size() or bool((GameState.party[selected_party_idx] as Dictionary).get("is_egg", false)):
		_status_lbl.text = "Cannot rename an unhatched Fossil Egg!"
		return
	var res := GameState.rename_creature(selected_party_idx, _name_input.text, false, false)
	if bool(res.get("ok", false)):
		var final_name := str(res.get("display_name", ""))
		_status_lbl.text = "Bram beams: '%s'—a truly heroic name!" % final_name
		creature_renamed.emit(selected_party_idx, final_name)
		_refresh_party()
	else:
		_status_lbl.text = "Could not rename: %s" % str(res.get("reason", "unknown"))


func _on_reset_name() -> void:
	if GameState == null or GameState.party.is_empty():
		return
	if selected_party_idx < 0 or selected_party_idx >= GameState.party.size() or bool((GameState.party[selected_party_idx] as Dictionary).get("is_egg", false)):
		_status_lbl.text = "Cannot reset an unhatched Fossil Egg!"
		return
	var res := GameState.rename_creature(selected_party_idx, "", false, false)
	if bool(res.get("ok", false)):
		var final_name := str(res.get("display_name", ""))
		_status_lbl.text = "Restored original species name '%s'." % final_name
		creature_renamed.emit(selected_party_idx, final_name)
		_refresh_party()
