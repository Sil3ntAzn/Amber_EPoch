class_name MoveLearnPopup
extends CanvasLayer

signal decision_made(replaced_index: int)

var _member: Dictionary
var _new_move_id: String
var _font: Font
var _preview_label: Label


func _init(member: Dictionary, new_move_id: String, pixel_font: Font = null) -> void:
	_member = member
	_new_move_id = new_move_id
	_font = pixel_font
	layer = 96 # Above Paleodex/Pause menus, just below Shiny Charm reward banner
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		decision_made.emit(-1)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.04, 0.08, 0.76)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(350, 0)
	panel.add_theme_stylebox_override(
		"panel",
		_make_box_style(Color(0.09, 0.11, 0.16, 0.98), Color(0.42, 0.86, 1.0), 2, 7)
	)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	# Header
	var mon_name := str(_member.get("display_name", _member.get("species_id", "???"))).to_upper()
	var new_move := MoveDatabase.get_move(_new_move_id)
	var new_name := new_move.display_name.to_upper() if new_move else _new_move_id.replace("_", " ").to_upper()

	var title := Label.new()
	title.text = "%s WANTS TO LEARN %s!" % [mon_name, new_name]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(title, 9, Color(1.0, 0.90, 0.38))
	vbox.add_child(title)

	# New Move Info Card
	var new_card := PanelContainer.new()
	new_card.add_theme_stylebox_override(
		"panel",
		_make_box_style(Color(0.11, 0.15, 0.22), Color(0.95, 0.78, 0.32), 1, 5)
	)
	vbox.add_child(new_card)

	var new_lbl := Label.new()
	new_lbl.text = "NEW: %s" % _format_move_summary(_new_move_id)
	new_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(new_lbl, 7, Color(0.95, 0.96, 1.0))
	new_card.add_child(new_lbl)

	# Prompt
	var prompt := Label.new()
	prompt.text = "SELECT A MOVE TO REPLACE:"
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(prompt, 7, Color(0.68, 0.78, 0.92))
	vbox.add_child(prompt)

	# Existing 4 Moves List
	var moves_box := VBoxContainer.new()
	moves_box.add_theme_constant_override("separation", 3)
	vbox.add_child(moves_box)

	var current_moves: Array = _member.get("moves", [])
	var first_btn: Button = null
	for i in range(current_moves.size()):
		var old_id := str(current_moves[i])
		var old_move := MoveDatabase.get_move(old_id)
		var old_name := old_move.display_name.to_upper() if old_move else old_id.replace("_", " ").to_upper()
		var old_type := old_move.element_type.to_upper() if old_move else "NORMAL"
		var pwr_str := str(old_move.power) if (old_move and old_move.power > 0) else "--"

		var btn := _make_button("%d. %s  [%s | PWR %s]" % [i + 1, old_name, old_type, pwr_str])
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var captured_idx: int = i
		btn.pressed.connect(func() -> void: decision_made.emit(captured_idx))
		btn.focus_entered.connect(_show_move_preview.bind(old_id))
		btn.mouse_entered.connect(_show_move_preview.bind(old_id))
		moves_box.add_child(btn)

		if first_btn == null:
			first_btn = btn

	# Hovered/Focused Move Comparison Footer
	_preview_label = Label.new()
	_preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_preview_label, 7, Color(0.60, 0.88, 0.85))
	vbox.add_child(_preview_label)

	# Cancel / Keep Existing Moves
	var skip_btn := _make_button("DON'T LEARN %s" % new_name)
	skip_btn.add_theme_color_override("font_color", Color(0.95, 0.55, 0.52))
	skip_btn.pressed.connect(func() -> void: decision_made.emit(-1))
	vbox.add_child(skip_btn)

	if first_btn:
		first_btn.grab_focus()
		if not current_moves.is_empty():
			_show_move_preview(str(current_moves[0]))
	else:
		skip_btn.grab_focus()


func _show_move_preview(move_id: String) -> void:
	_preview_label.text = "SELECTED: %s" % _format_move_summary(move_id)


func _format_move_summary(move_id: String) -> String:
	var m := MoveDatabase.get_move(move_id)
	if m == null:
		return move_id.replace("_", " ").to_upper()

	var cat := "STATUS"
	match m.category:
		MoveVFXData.Category.PHYSICAL:
			cat = "PHYS"
		MoveVFXData.Category.SPECIAL:
			cat = "SPEC"

	var pwr := str(m.power) if m.power > 0 else "--"
	var acc := "%d%%" % int(round(m.accuracy * 100.0)) if m.accuracy > 0.0 else "SURE"
	return "%s (%s / %s)  PWR:%s  ACC:%s  CD:%.1fs" % [
		m.display_name.to_upper(),
		m.element_type.to_upper(),
		cat,
		pwr,
		acc,
		m.cooldown,
	]


func _make_button(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	if _font:
		btn.add_theme_font_override("font", _font)
	btn.add_theme_font_size_override("font_size", 8)
	btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.14, 0.17, 0.24), Color(0.45, 0.50, 0.60), 1, 3))
	btn.add_theme_stylebox_override("hover", _make_box_style(Color(0.20, 0.25, 0.36), Color(0.42, 0.86, 1.0), 1, 3))
	btn.add_theme_stylebox_override("focus", _make_box_style(Color(0.20, 0.25, 0.36), Color(0.42, 0.86, 1.0), 1, 3))
	btn.add_theme_color_override("font_color", Color(0.96, 0.97, 1.0))
	return btn


func _make_box_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.anti_aliasing = false
	style.set_border_width_all(border_w)
	style.set_content_margin_all(pad)
	return style


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if _font:
		lbl.add_theme_font_override("font", _font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
