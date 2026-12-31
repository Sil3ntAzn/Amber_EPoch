class_name MoveLearnPopup
extends CanvasLayer

## Sleek Side-by-Side Move Replacement Comparison Modal (res://scripts/view/move_learn_popup.gd).
## Left column shows the New Move (Type badge, Category, Power, Accuracy, Cooldown, Description);
## Right column shows the creature's existing 4 Moves + live comparison preview + Decline option.

signal decision_made(replaced_index: int)

var _options: Array[Button] = []
var _member: Dictionary
var _new_move_id: String
var _font: Font
var _preview_label: Label
var _preview_desc_label: Label


func _init(member: Dictionary, new_move_id: String, pixel_font: Font = null) -> void:
	_member = member
	_new_move_id = new_move_id
	_font = pixel_font
	layer = 96
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_ui()


func _active_font() -> Font:
	if _font != null:
		return _font
	return BattleHUD.get_display_font()


func _input(event: InputEvent) -> void:
	if is_queued_for_deletion() or _options.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var index := _options.find(get_viewport().gui_get_focus_owner() as Button)
		match event.keycode:
			KEY_W, KEY_S:
				var delta_index := -1 if event.keycode == KEY_W else 1
				_options[wrapi(index + delta_index, 0, _options.size())].grab_focus()
				get_viewport().set_input_as_handled()
			KEY_E:
				if index >= 0:
					get_viewport().set_input_as_handled()
					_options[index].pressed.emit()
					return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		decision_made.emit(-1)


func _build_ui() -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	var root := Control.new()
	root.name = "MoveLearnComparisonRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.04, 0.08, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "MoveLearnModalPanel"
	panel.custom_minimum_size = Vector2(362.0, 0.0)
	panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.make_basalt_frame_9slice(9, 7, true)
	)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	panel.add_child(vbox)

	var mon_name := str(_member.get("display_name", _member.get("species_id", "???"))).to_upper()
	var new_move := MoveDatabase.get_move(_new_move_id)
	var new_name := new_move.display_name.to_upper() if new_move else _new_move_id.replace("_", " ").to_upper()

	var title := Label.new()
	title.text = "%s WANTS TO LEARN %s!" % [mon_name, new_name]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(title, 8, MesozoicUIStyle.COL_AMBER_BRIGHT)
	vbox.add_child(title)

	# Side-by-Side Comparison Columns (Left: NEW MOVE | Right: CURRENT 4 MOVES)
	var split := HBoxContainer.new()
	split.name = "SideBySideComparisonRow"
	split.add_theme_constant_override("separation", 6)
	vbox.add_child(split)

	# --- LEFT COLUMN: NEW MOVE CARD ---
	var new_card := PanelContainer.new()
	new_card.name = "NewMoveCard"
	new_card.custom_minimum_size = Vector2(150.0, 0.0)
	var new_t_col: Color = MoveDatabase.TYPE_COLORS.get(new_move.element_type if new_move else "Normal", MesozoicUIStyle.COL_AMBER_GOLD) as Color
	new_card.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(6, 5, new_t_col))
	split.add_child(new_card)

	var n_vb := VBoxContainer.new()
	n_vb.add_theme_constant_override("separation", 3)
	new_card.add_child(n_vb)

	var new_tag := Label.new()
	new_tag.text = "NEW MOVE"
	_style_label(new_tag, 6, Color(1.0, 0.84, 0.36))
	n_vb.add_child(new_tag)

	var new_title := Label.new()
	new_title.text = new_name
	_style_label(new_title, 8, Color(0.98, 0.97, 0.92))
	n_vb.add_child(new_title)

	var new_meta_lbl := Label.new()
	new_meta_lbl.text = _format_move_stats_block(_new_move_id)
	new_meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(new_meta_lbl, 6, new_t_col.lightened(0.28))
	n_vb.add_child(new_meta_lbl)

	var new_desc_lbl := Label.new()
	new_desc_lbl.text = _describe_move(_new_move_id)
	new_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(new_desc_lbl, 6, Color(0.86, 0.88, 0.92))
	n_vb.add_child(new_desc_lbl)

	# --- RIGHT COLUMN: EXISTING 4 MOVES + SELECTED COMPARISON ---
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 3)
	split.add_child(right_col)

	var prompt := Label.new()
	prompt.text = "SELECT A MOVE TO REPLACE:"
	_style_label(prompt, 6, MesozoicUIStyle.COL_MUTED_SAND)
	right_col.add_child(prompt)

	var current_moves: Array = _member.get("moves", [])
	var first_btn: Button = null
	for i in range(current_moves.size()):
		var old_id := str(current_moves[i])
		var old_move := MoveDatabase.get_move(old_id)
		var old_name := old_move.display_name.to_upper() if old_move else old_id.replace("_", " ").to_upper()
		var old_type := old_move.element_type.to_upper() if old_move else "NORMAL"
		var pwr_str := str(old_move.power) if (old_move and old_move.power > 0) else "--"
		var cd_str := "%.1fs" % old_move.cooldown if old_move else "3.0s"

		var btn := _make_button("%d. %s [%s | %s | %s]" % [i + 1, old_name, old_type.left(3), pwr_str, cd_str])
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var captured_idx: int = i
		btn.pressed.connect(func() -> void: decision_made.emit(captured_idx))
		btn.focus_entered.connect(_show_move_preview.bind(old_id))
		btn.mouse_entered.connect(_show_move_preview.bind(old_id))
		right_col.add_child(btn)
		_options.append(btn)
		if first_btn == null:
			first_btn = btn

	var cmp_box := PanelContainer.new()
	cmp_box.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(5, 4, MesozoicUIStyle.COL_BRONZE_DIM))
	right_col.add_child(cmp_box)

	var cmp_vb := VBoxContainer.new()
	cmp_vb.add_theme_constant_override("separation", 2)
	cmp_box.add_child(cmp_vb)

	_preview_label = Label.new()
	_preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_preview_label, 6, MesozoicUIStyle.COL_AMBER_GOLD)
	cmp_vb.add_child(_preview_label)

	_preview_desc_label = Label.new()
	_preview_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_preview_desc_label, 5, MesozoicUIStyle.COL_CREAM_TEXT)
	cmp_vb.add_child(_preview_desc_label)

	var skip_btn := _make_button("DON'T LEARN %s" % new_name)
	MesozoicUIStyle.style_bronze_button(skip_btn, _active_font(), 6, false, true)
	skip_btn.pressed.connect(func() -> void: decision_made.emit(-1))
	vbox.add_child(skip_btn)
	_options.append(skip_btn)

	if first_btn:
		first_btn.grab_focus()
		if not current_moves.is_empty():
			_show_move_preview(str(current_moves[0]))
	else:
		skip_btn.grab_focus()


func _show_move_preview(move_id: String) -> void:
	_preview_label.text = "SELECTED: %s" % _format_move_summary(move_id)
	if is_instance_valid(_preview_desc_label):
		_preview_desc_label.text = _describe_move(move_id)


func _format_move_stats_block(move_id: String) -> String:
	var m := MoveDatabase.get_move(move_id)
	if m == null:
		return "NORMAL • STATUS"
	var cat := "STATUS"
	match m.category:
		MoveVFXData.Category.PHYSICAL:
			cat = "PHYSICAL"
		MoveVFXData.Category.SPECIAL:
			cat = "SPECIAL"
	var pwr := str(m.power) if m.power > 0 else "--"
	var acc := "%d%%" % int(round(m.accuracy * 100.0)) if m.accuracy > 0.0 else "SURE"
	return "TYPE: %s (%s)\nPWR: %s  |  ACC: %s  |  CD: %.1fs" % [
		m.element_type.to_upper(), cat, pwr, acc, m.cooldown
	]


func _describe_move(move_id: String) -> String:
	var m := MoveDatabase.get_move(move_id)
	if m == null:
		return "A combat technique."
	if m.grants_protect:
		if move_id == "spiky_shield":
			return "Blocks incoming strikes and reflects 1/8 max HP damage on contact."
		if move_id == "endure":
			return "Braces to survive any lethal strike with 1 HP remaining."
		return "Raises a protective barrier blocking incoming enemy strikes."
	if m.resets_all_stat_stages:
		return "Clears stat boosts and drops on both sides of the field."
	if m.creates_substitute:
		return "Spend a quarter of your HP to make a decoy that takes hits for you."
	if m.applies_taunt:
		return "Keeps the target from using status moves."
	if m.cures_party_status:
		return "Cures status conditions across your party."
	if m.sets_hazard != "":
		match m.sets_hazard:
			"stealth_rock": return "Incoming foes take damage based on their weakness to Rock."
			"spikes": return "Scatters spikes that hurt grounded foes as they switch in."
			"toxic_spikes": return "Poisons grounded foes as they switch in."
			"sticky_web": return "Slows grounded foes as they switch in."
	if not m.description.is_empty():
		return m.description
	if m.heal_percent > 0.0:
		return "Restores the user's HP."
	if m.category == MoveVFXData.Category.STATUS:
		if m.inflicts_status > 0:
			return "Can inflict %s on the target." % str(ArenaBattler.StatusCondition.keys()[m.inflicts_status]).to_lower().replace("_", " ")
		if not m.self_stat_changes.is_empty():
			return _stat_text("User", m.self_stat_changes)
		if not m.target_stat_changes.is_empty():
			return _stat_text("Target", m.target_stat_changes)
		return "A non-damaging %s technique." % m.element_type
	var reach := ArenaBattler.get_move_reach_band(m)
	var category := "physical" if m.category == MoveVFXData.Category.PHYSICAL else "special"
	var detail := "%s-range %s attack." % [reach.capitalize(), category]
	if m.inflicts_status > 0:
		detail += " %d%% chance of %s." % [roundi(m.status_chance * 100.0), str(ArenaBattler.StatusCondition.keys()[m.inflicts_status]).to_lower().replace("_", " ")]
	elif m.triggers_pivot_switch:
		detail += " Switch out after a hit."
	return detail


func _stat_text(subject: String, changes: Dictionary) -> String:
	var names := {"atk": "Attack", "def": "Defense", "sp_atk": "Sp. Atk", "sp_def": "Sp. Def", "spd": "Speed"}
	var parts: PackedStringArray = []
	for stat in changes:
		parts.append("%s %+d" % [names.get(stat, str(stat).capitalize()), int(changes[stat])])
	return subject + "  " + ", ".join(parts)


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
	return "%s (%s / %s) PWR:%s ACC:%s CD:%.1fs" % [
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
	btn.add_theme_font_override("font", _active_font())
	btn.add_theme_font_size_override("font_size", 6)
	btn.add_theme_stylebox_override("normal", _make_box_style(Color("#1A1B20"), MesozoicUIStyle.COL_BRONZE_DIM, 1, 3))
	btn.add_theme_stylebox_override("hover", _make_box_style(Color("#271F14"), MesozoicUIStyle.COL_AMBER_GOLD, 1, 3))
	btn.add_theme_stylebox_override("focus", _make_box_style(Color("#2D2212"), MesozoicUIStyle.COL_AMBER_BRIGHT, 1, 3))
	btn.add_theme_color_override("font_color", MesozoicUIStyle.COL_CREAM_TEXT)
	return btn


func _make_box_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_corner_radius_all(2)
	style.anti_aliasing = false
	style.set_border_width_all(border_w)
	style.set_content_margin_all(pad)
	return style


func _style_label(lbl: Label, size: int, color: Color) -> void:
	lbl.add_theme_font_override("font", _active_font())
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
