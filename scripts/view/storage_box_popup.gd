class_name StorageBoxPopup
extends CanvasLayer

## Two-column PC Storage Box popup for depositing, withdrawing, and 1-for-1 swapping
## creatures between GameState.party (1-6) and GameState.storage_box.

signal closed

@export var pixel_font: Font

var _selected_party_swap_index: int = -1
var _party_header: Label
var _box_header: Label
var _status_label: Label
var _party_list: VBoxContainer
var _box_list: VBoxContainer
var _close_button: Button

const BG_PANEL := Color(0.08, 0.09, 0.13, 0.98)
const BORDER_PANEL := Color(0.88, 0.66, 0.20, 1.0)
const BG_COL := Color(0.11, 0.13, 0.18, 1.0)
const BORDER_COL := Color(0.35, 0.42, 0.54, 1.0)
const BG_ROW := Color(0.14, 0.16, 0.22, 1.0)
const BG_ROW_SELECTED := Color(0.24, 0.22, 0.12, 1.0)
const BORDER_SELECTED := Color(0.98, 0.80, 0.24, 1.0)


func _ready() -> void:
	layer = 85
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

	if not GameState.party_changed.is_connected(_refresh_all):
		GameState.party_changed.connect(_refresh_all)
	if not GameState.storage_box_changed.is_connected(_refresh_all):
		GameState.storage_box_changed.connect(_refresh_all)

	_refresh_all()


func _exit_tree() -> void:
	if GameState.party_changed.is_connected(_refresh_all):
		GameState.party_changed.disconnect(_refresh_all)
	if GameState.storage_box_changed.is_connected(_refresh_all):
		GameState.storage_box_changed.disconnect(_refresh_all)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	closed.emit()
	queue_free()


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.0, 0.0, 0.0, 0.65)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_box_style(BG_PANEL, BORDER_PANEL, 2, 6))
	margin.add_child(panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 4)
	panel.add_child(root_vbox)

	# Header bar
	var header_hbox := HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 6)
	root_vbox.add_child(header_hbox)

	var title := Label.new()
	title.text = "STORAGE BOX PC"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 10, Color(1.0, 0.88, 0.42))
	header_hbox.add_child(title)

	_close_button = _make_button("CLOSE", Color(0.28, 0.13, 0.14), Color(0.88, 0.36, 0.36))
	_close_button.pressed.connect(close)
	header_hbox.add_child(_close_button)

	# Status / Swap hint line
	_status_label = Label.new()
	_status_label.text = "Select SWAP on a party member to trade 1-for-1 with the box."
	_style_label(_status_label, 7, Color(0.75, 0.84, 0.94))
	root_vbox.add_child(_status_label)

	# Two columns
	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 6)
	root_vbox.add_child(cols)

	# Left column: PARTY 1-6
	var party_panel := PanelContainer.new()
	party_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	party_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	party_panel.add_theme_stylebox_override("panel", _make_box_style(BG_COL, BORDER_COL, 1, 4))
	cols.add_child(party_panel)

	var party_vbox := VBoxContainer.new()
	party_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	party_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	party_vbox.add_theme_constant_override("separation", 3)
	party_panel.add_child(party_vbox)

	_party_header = Label.new()
	_party_header.text = "PARTY 1-6"
	_style_label(_party_header, 8, Color(0.58, 0.94, 0.72))
	party_vbox.add_child(_party_header)

	var party_scroll := ScrollContainer.new()
	party_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	party_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	party_vbox.add_child(party_scroll)

	_party_list = VBoxContainer.new()
	_party_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_list.add_theme_constant_override("separation", 3)
	party_scroll.add_child(_party_list)

	# Right column: STORAGE BOX
	var box_panel := PanelContainer.new()
	box_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box_panel.add_theme_stylebox_override("panel", _make_box_style(BG_COL, BORDER_COL, 1, 4))
	cols.add_child(box_panel)

	var box_vbox := VBoxContainer.new()
	box_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box_vbox.add_theme_constant_override("separation", 3)
	box_panel.add_child(box_vbox)

	_box_header = Label.new()
	_box_header.text = "STORAGE BOX"
	_style_label(_box_header, 8, Color(0.60, 0.84, 1.0))
	box_vbox.add_child(_box_header)

	var box_scroll := ScrollContainer.new()
	box_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box_vbox.add_child(box_scroll)

	_box_list = VBoxContainer.new()
	_box_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box_list.add_theme_constant_override("separation", 3)
	box_scroll.add_child(_box_list)


func _refresh_all() -> void:
	if _selected_party_swap_index >= GameState.party.size():
		_selected_party_swap_index = -1
	_refresh_party_column()
	_refresh_box_column()
	_update_status_hint()


func _update_status_hint() -> void:
	if _selected_party_swap_index >= 0 and _selected_party_swap_index < GameState.party.size():
		var name_str := str(GameState.party[_selected_party_swap_index].get("display_name", "CREATURE"))
		_status_label.text = "SWAP SELECTED: %s — click SWAP on any Storage Box creature." % name_str.to_upper()
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	else:
		_status_label.text = "Deposit, Withdraw, or pick SWAP on a party member to trade 1-for-1."
		_status_label.add_theme_color_override("font_color", Color(0.75, 0.84, 0.94))


func _refresh_party_column() -> void:
	for child in _party_list.get_children():
		child.queue_free()

	_party_header.text = "PARTY (%d/%d)" % [GameState.party.size(), GameState.MAX_PARTY_SIZE]
	var can_deposit: bool = GameState.party.size() > 1

	for i in range(GameState.party.size()):
		var member: Dictionary = GameState.party[i]
		var is_selected: bool = (i == _selected_party_swap_index)
		var row_panel := PanelContainer.new()
		row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_panel.add_theme_stylebox_override(
			"panel",
			_make_box_style(
				BG_ROW_SELECTED if is_selected else BG_ROW,
				BORDER_SELECTED if is_selected else Color(0.28, 0.34, 0.44),
				1,
				3
			)
		)
		_party_list.add_child(row_panel)

		var row_vbox := VBoxContainer.new()
		row_vbox.add_theme_constant_override("separation", 2)
		row_panel.add_child(row_vbox)

		var top_hbox := HBoxContainer.new()
		top_hbox.add_theme_constant_override("separation", 4)
		row_vbox.add_child(top_hbox)

		var p_icon := TextureRect.new()
		p_icon.custom_minimum_size = Vector2(24, 24)
		p_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		p_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		FusionSpriteBuilder.apply_creature_visual(p_icon, member)
		if p_icon.texture != null:
			top_hbox.add_child(p_icon)
		else:
			p_icon.free()

		var info_lbl := Label.new()
		info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var display_name := str(member.get("display_name", str(member.get("species_id", "???")).capitalize()))
		var lv := int(member.get("level", 1))
		var cur_hp := int(member.get("hp", 0))
		var max_hp := int(member.get("max_hp", 1))
		var nat_summary := GameState.get_nature_summary(str(member.get("nature", "hardy")))
		info_lbl.text = "%s  Lv.%d  HP %d/%d\n%s" % [display_name, lv, cur_hp, max_hp, nat_summary]
		info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(info_lbl, 7, Color(0.96, 0.95, 0.90))
		top_hbox.add_child(info_lbl)

		var btn_hbox := HBoxContainer.new()
		btn_hbox.add_theme_constant_override("separation", 4)
		row_vbox.add_child(btn_hbox)

		var deposit_btn := _make_button("DEPOSIT", Color(0.18, 0.22, 0.30), Color(0.54, 0.68, 0.88))
		deposit_btn.disabled = not can_deposit
		var idx := i
		deposit_btn.pressed.connect(func() -> void:
			if _selected_party_swap_index == idx:
				_selected_party_swap_index = -1
			GameState.deposit_party_member(idx)
		)
		btn_hbox.add_child(deposit_btn)

		var swap_btn := _make_button(
			"SWAPPING" if is_selected else "SWAP",
			Color(0.36, 0.28, 0.10) if is_selected else Color(0.22, 0.20, 0.14),
			BORDER_SELECTED if is_selected else Color(0.84, 0.68, 0.28)
		)
		swap_btn.disabled = GameState.storage_box.is_empty()
		swap_btn.pressed.connect(func() -> void:
			_selected_party_swap_index = -1 if _selected_party_swap_index == idx else idx
			_refresh_all()
		)
		btn_hbox.add_child(swap_btn)


func _refresh_box_column() -> void:
	for child in _box_list.get_children():
		child.queue_free()

	_box_header.text = "STORAGE BOX (%d)" % GameState.storage_box.size()

	if GameState.storage_box.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No creatures stored."
		_style_label(empty_lbl, 8, Color(0.60, 0.64, 0.72))
		_box_list.add_child(empty_lbl)
		return

	var can_withdraw: bool = GameState.party.size() < GameState.MAX_PARTY_SIZE
	var swap_ready: bool = _selected_party_swap_index >= 0 and _selected_party_swap_index < GameState.party.size()

	for j in range(GameState.storage_box.size()):
		var member: Dictionary = GameState.storage_box[j]
		var row_panel := PanelContainer.new()
		row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_panel.add_theme_stylebox_override("panel", _make_box_style(BG_ROW, Color(0.28, 0.34, 0.44), 1, 3))
		_box_list.add_child(row_panel)

		var row_vbox := VBoxContainer.new()
		row_vbox.add_theme_constant_override("separation", 2)
		row_panel.add_child(row_vbox)

		var box_top_hbox := HBoxContainer.new()
		box_top_hbox.add_theme_constant_override("separation", 4)
		row_vbox.add_child(box_top_hbox)

		var b_icon := TextureRect.new()
		b_icon.custom_minimum_size = Vector2(24, 24)
		b_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		b_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		b_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		FusionSpriteBuilder.apply_creature_visual(b_icon, member)
		if b_icon.texture != null:
			box_top_hbox.add_child(b_icon)
		else:
			b_icon.free()

		var info_lbl := Label.new()
		info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var display_name := str(member.get("display_name", str(member.get("species_id", "???")).capitalize()))
		var lv := int(member.get("level", 1))
		var cur_hp := int(member.get("hp", 0))
		var max_hp := int(member.get("max_hp", 1))
		var nat_summary := GameState.get_nature_summary(str(member.get("nature", "hardy")))
		info_lbl.text = "%s  Lv.%d  HP %d/%d\n%s" % [display_name, lv, cur_hp, max_hp, nat_summary]
		info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(info_lbl, 7, Color(0.92, 0.94, 0.98))
		box_top_hbox.add_child(info_lbl)

		var btn_hbox := HBoxContainer.new()
		btn_hbox.add_theme_constant_override("separation", 4)
		row_vbox.add_child(btn_hbox)

		var withdraw_btn := _make_button("WITHDRAW", Color(0.14, 0.26, 0.20), Color(0.45, 0.85, 0.62))
		withdraw_btn.disabled = not can_withdraw
		var box_idx := j
		withdraw_btn.pressed.connect(func() -> void:
			GameState.withdraw_box_member(box_idx)
		)
		btn_hbox.add_child(withdraw_btn)

		var swap_btn := _make_button("SWAP", Color(0.26, 0.22, 0.12), Color(0.92, 0.74, 0.28))
		swap_btn.disabled = not swap_ready
		swap_btn.pressed.connect(func() -> void:
			if _selected_party_swap_index >= 0 and _selected_party_swap_index < GameState.party.size():
				var p_idx := _selected_party_swap_index
				_selected_party_swap_index = -1
				GameState.swap_party_and_box(p_idx, box_idx)
		)
		btn_hbox.add_child(swap_btn)


func _style_label(lbl: Label, font_size: int, color: Color) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)


func _make_button(label_text: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.add_theme_font_size_override("font_size", 7)
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_stylebox_override("normal", _make_box_style(bg, border, 1, 3))
	btn.add_theme_stylebox_override("hover", _make_box_style(bg.lightened(0.15), border.lightened(0.15), 1, 3))
	btn.add_theme_stylebox_override("focus", _make_box_style(bg.lightened(0.15), Color(0.0, 0.90, 1.0), 1, 3))
	btn.add_theme_stylebox_override("pressed", _make_box_style(bg.darkened(0.15), border, 1, 3))
	btn.add_theme_stylebox_override("disabled", _make_box_style(Color(0.10, 0.11, 0.14), Color(0.26, 0.28, 0.32), 1, 3))
	btn.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92))
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.47, 0.52))
	return btn


func _make_box_style(bg: Color, border: Color, border_width: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(0)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = maxi(2, pad - 1)
	sb.content_margin_bottom = maxi(2, pad - 1)
	return sb
