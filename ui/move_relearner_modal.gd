class_name MoveRelearnerModal
extends CanvasLayer

## Elder Morris's Carved-Bronze Move Relearner Picker (res://ui/move_relearner_modal.gd).
## Allows any party member to relearn moves from its level-up moveset cleanly.

signal closed
signal move_relearned(party_index: int, move_id: String)

var selected_party_idx: int = 0
var _pending_move_id: String = ""

var _party_box: VBoxContainer = null
var _moves_box: VBoxContainer = null
var _replace_box: HBoxContainer = null
var _status_lbl: Label = null
var _close_btn: Button = null
var _party_btns: Array[Button] = []
var _party_btn_by_idx: Dictionary = {}
var _move_btns: Array[Button] = []
var _replace_btns: Array[Button] = []
var _focus_moves_next: bool = false


func _init() -> void:
	layer = 86
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	_build_ui()
	_refresh_lists()


func _exit_tree() -> void:
	MesozoicUIStyle.pop_modal_overlay(self)


func _unhandled_input(event: InputEvent) -> void:
	var is_joy_b := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if event.is_action_pressed("ui_cancel") or is_joy_b:
		get_viewport().set_input_as_handled()
		if is_instance_valid(_replace_box) and _replace_box.visible:
			_replace_box.visible = false
			_pending_move_id = ""
			_replace_btns.clear()
			if not _move_btns.is_empty():
				_move_btns[0].call_deferred("grab_focus")
			elif _party_btn_by_idx.has(selected_party_idx) and is_instance_valid(_party_btn_by_idx[selected_party_idx]):
				(_party_btn_by_idx[selected_party_idx] as Button).call_deferred("grab_focus")
			elif not _party_btns.is_empty():
				_party_btns[0].call_deferred("grab_focus")
			return
		close_modal()


func close_modal() -> void:
	MesozoicUIStyle.pop_modal_overlay(self)
	closed.emit()
	queue_free()


func _build_ui() -> void:
	var fnt := MesozoicUIStyle.get_pixel_font()
	var tfnt := MesozoicUIStyle.get_title_font()

	var root := Control.new()
	root.name = "MoveRelearnerModalRoot"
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
	panel.custom_minimum_size = Vector2(344, 208)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	cc.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)

	var hdr := PanelContainer.new()
	hdr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar", 6.0, 3.0, 6.0, 3.0))
	vb.add_child(hdr)

	var hhb := HBoxContainer.new()
	hdr.add_child(hhb)

	var title := Label.new()
	title.text = "ELDER MORRIS · MOVE RELEARNER"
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

	# Left pane: Party members
	var left_tray := PanelContainer.new()
	left_tray.custom_minimum_size = Vector2(118, 0)
	left_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	left_tray.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 5.0, 6.0, 5.0))
	body.add_child(left_tray)

	var left_scroll := ScrollContainer.new()
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(left_scroll)
	left_tray.add_child(left_scroll)
	_party_box = VBoxContainer.new()
	_party_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_box.add_theme_constant_override("separation", 3)
	left_scroll.add_child(_party_box)

	# Right pane: Relearnable moves
	var right_tray := PanelContainer.new()
	right_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	right_tray.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 5.0, 6.0, 5.0))
	body.add_child(right_tray)

	var right_scroll := ScrollContainer.new()
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(right_scroll)
	right_tray.add_child(right_scroll)
	var right_pad := MarginContainer.new()
	right_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_pad.add_theme_constant_override("margin_right", 4)
	right_scroll.add_child(right_pad)
	_moves_box = VBoxContainer.new()
	_moves_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_moves_box.add_theme_constant_override("separation", 3)
	right_pad.add_child(_moves_box)

	# Optional inline slot replacement bar (appears when party member has 4 moves)
	_replace_box = HBoxContainer.new()
	_replace_box.visible = false
	_replace_box.add_theme_constant_override("separation", 4)
	vb.add_child(_replace_box)

	_status_lbl = Label.new()
	_status_lbl.text = "Choose a party member to recall forgotten level-up techniques."
	_status_lbl.add_theme_font_override("font", fnt)
	_status_lbl.add_theme_font_size_override("font_size", 5)
	_status_lbl.add_theme_color_override("font_color", Color("#D8CEB6"))
	vb.add_child(_status_lbl)


func _refresh_lists() -> void:
	var fnt := MesozoicUIStyle.get_pixel_font()
	for ch in _party_box.get_children():
		ch.queue_free()
	for ch in _moves_box.get_children():
		ch.queue_free()
	_party_btns.clear()
	_party_btn_by_idx.clear()
	_move_btns.clear()
	_replace_btns.clear()
	_replace_box.visible = false
	_pending_move_id = ""

	if GameState == null or GameState.party.is_empty():
		var emp := Label.new()
		emp.text = "No party members available."
		emp.add_theme_font_override("font", fnt)
		emp.add_theme_font_size_override("font_size", 5)
		_party_box.add_child(emp)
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
		var btn := Button.new()
		var dname := "FOSSIL EGG" if is_egg else str(mon.get("display_name", str(mon.get("species_id", "???")).capitalize()))
		var lv := int(mon.get("level", 1))
		btn.text = "FOSSIL EGG" if is_egg else ("%s Lv.%d" % [dname.left(10), lv])
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.disabled = is_egg
		MesozoicUIStyle.style_bronze_button(btn, fnt, 5, (i == selected_party_idx) and not is_egg)
		var idx_copy := i
		btn.pressed.connect(func() -> void:
			selected_party_idx = idx_copy
			_focus_moves_next = true
			_refresh_lists()
		)
		_party_box.add_child(btn)
		if not is_egg:
			_party_btns.append(btn)
			_party_btn_by_idx[i] = btn

	var sel_is_egg := bool((GameState.party[selected_party_idx] as Dictionary).get("is_egg", false))
	var relearnable: Array[String] = [] if sel_is_egg else GameState.get_relearnable_moves(selected_party_idx)
	if relearnable.is_empty():
		var none_lbl := Label.new()
		none_lbl.text = "No forgotten level-up moves to relearn right now."
		none_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none_lbl.add_theme_font_override("font", fnt)
		none_lbl.add_theme_font_size_override("font_size", 5)
		none_lbl.add_theme_color_override("font_color", Color("#C8BEA8"))
		_moves_box.add_child(none_lbl)
	else:
		for mid in relearnable:
			var mv := MoveDatabase.get_move(mid)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 4)
			_moves_box.add_child(row)

			var lbl := Label.new()
			var m_name := mv.display_name if mv != null else mid.replace("_", " ").capitalize()
			var m_type := mv.element_type.to_upper() if mv != null else "NORMAL"
			var m_cat := "STAT"
			if mv != null:
				match mv.category:
					MoveVFXData.Category.PHYSICAL: m_cat = "PHYS"
					MoveVFXData.Category.SPECIAL: m_cat = "SPEC"
					_: m_cat = "STAT"
			var m_pow := str(mv.power) if (mv != null and mv.power > 0) else "--"
			lbl.text = "%s [%s·%s] %s" % [m_name, m_type, m_cat, m_pow]
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.add_theme_font_override("font", fnt)
			lbl.add_theme_font_size_override("font_size", 5)
			var t_col: Color = MoveDatabase.TYPE_COLORS.get(mv.element_type if mv != null else "Normal", Color("#FFE28A")) as Color
			lbl.add_theme_color_override("font_color", t_col.lightened(0.32))
			row.add_child(lbl)

			var learn_btn := Button.new()
			learn_btn.text = "LEARN"
			MesozoicUIStyle.style_bronze_button(learn_btn, fnt, 5, true)
			var mid_copy := mid
			learn_btn.pressed.connect(func() -> void: _request_relearn(mid_copy))
			row.add_child(learn_btn)
			_move_btns.append(learn_btn)

	UIFocusHelper.ensure_focus_mode_all(_party_btns)
	UIFocusHelper.ensure_focus_mode_all(_move_btns)
	UIFocusHelper.wire_vertical_list(_party_btns, true)
	UIFocusHelper.wire_vertical_list(_move_btns, true)
	var sel_btn: Button = _party_btn_by_idx.get(selected_party_idx, null) as Button
	if not is_instance_valid(sel_btn) and not _party_btns.is_empty():
		sel_btn = _party_btns[0]
	if is_instance_valid(sel_btn) and not _move_btns.is_empty():
		for pb in _party_btns:
			pb.focus_neighbor_right = _move_btns[0].get_path()
		for mb in _move_btns:
			mb.focus_neighbor_left = sel_btn.get_path()
	if is_instance_valid(_close_btn) and not _party_btns.is_empty():
		_close_btn.focus_neighbor_bottom = _party_btns[0].get_path()
	var focus_target: Control = null
	if _focus_moves_next and not _move_btns.is_empty():
		focus_target = _move_btns[0]
	elif is_instance_valid(sel_btn):
		focus_target = sel_btn
	elif is_instance_valid(_close_btn):
		focus_target = _close_btn
	_focus_moves_next = false
	if is_instance_valid(focus_target):
		focus_target.call_deferred("grab_focus")


func _request_relearn(move_id: String) -> void:
	if GameState == null or selected_party_idx < 0 or selected_party_idx >= GameState.party.size():
		return
	var mon: Dictionary = GameState.party[selected_party_idx]
	var moves: Array = (mon.get("moves", []) as Array).duplicate()
	if moves.size() < GameState.MAX_MOVES:
		moves.append(move_id)
		mon["moves"] = moves
		GameState._record_learned_move_history(mon, move_id)
		GameState.party[selected_party_idx] = mon
		GameState.party_move_learned.emit(selected_party_idx, move_id, "")
		GameState.party_changed.emit()
		GameState.save_game()
		move_relearned.emit(selected_party_idx, move_id)
		_status_lbl.text = "Elder Morris restored %s cleanly!" % move_id.replace("_", " ").capitalize()
		_refresh_lists()
		return

	# Show inline 4-slot replacement picker
	_pending_move_id = move_id
	for ch in _replace_box.get_children():
		ch.queue_free()
	var fnt := MesozoicUIStyle.get_pixel_font()
	var prompt := Label.new()
	prompt.text = "REPLACE:"
	prompt.add_theme_font_override("font", fnt)
	prompt.add_theme_font_size_override("font_size", 5)
	prompt.add_theme_color_override("font_color", Color("#FFBE3B"))
	_replace_box.add_child(prompt)
	_replace_btns.clear()
	for slot in range(moves.size()):
		var old_id := str(moves[slot])
		var slot_btn := Button.new()
		slot_btn.text = old_id.replace("_", " ").capitalize().left(11)
		MesozoicUIStyle.style_bronze_button(slot_btn, fnt, 5, false)
		var slot_copy := slot
		slot_btn.pressed.connect(func() -> void: _commit_replace(slot_copy))
		_replace_box.add_child(slot_btn)
		_replace_btns.append(slot_btn)
	_replace_box.visible = true
	UIFocusHelper.ensure_focus_mode_all(_replace_btns)
	UIFocusHelper.wire_horizontal_row(_replace_btns, true)
	if not _replace_btns.is_empty():
		_replace_btns[0].call_deferred("grab_focus")
	_status_lbl.text = "Pick which move slot to replace with %s." % move_id.replace("_", " ").capitalize()


func _commit_replace(slot_idx: int) -> void:
	if _pending_move_id.is_empty() or GameState == null:
		return
	var mon: Dictionary = GameState.party[selected_party_idx]
	var moves: Array = (mon.get("moves", []) as Array).duplicate()
	if slot_idx < 0 or slot_idx >= moves.size():
		return
	var old_id := str(moves[slot_idx])
	moves[slot_idx] = _pending_move_id
	mon["moves"] = moves
	GameState._record_learned_move_history(mon, old_id)
	GameState._record_learned_move_history(mon, _pending_move_id)
	GameState.party[selected_party_idx] = mon
	GameState.party_move_learned.emit(selected_party_idx, _pending_move_id, old_id)
	GameState.party_changed.emit()
	GameState.save_game()
	var learned := _pending_move_id
	move_relearned.emit(selected_party_idx, learned)
	_status_lbl.text = "Replaced %s with %s!" % [old_id.replace("_", " ").capitalize(), learned.replace("_", " ").capitalize()]
	_refresh_lists()
