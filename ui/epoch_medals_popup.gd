class_name EpochMedalsPopup
extends CanvasLayer

## BW2-Style Epoch Medal Case Popup (res://ui/epoch_medals_popup.gd).
## Displays all 22 Paleo-Tech Epoch Medals categorized into Adventure, Battle,
## and Fusion/Expeditions/Arcade tabs with procedural pixel medal emblems,
## completion progress bar, locked hints, and full keyboard/gamepad navigation.

signal closed

const TAB_ORDER: Array[String] = ["all", "adventure", "battle", "fusion_extra"]

const COL_BG: Color = Color(0.05, 0.08, 0.14, 0.98)
const COL_CARD: Color = Color(0.09, 0.13, 0.21, 0.96)
const COL_CARD_LOCKED: Color = Color(0.06, 0.08, 0.13, 0.94)
const COL_AMBER: Color = Color("#FFB020")
const COL_CYAN: Color = Color("#00E5FF")

@export var pixel_font: Font

var _active_tab: String = "all"
var _tab_buttons: Dictionary = {}
var _summary_lbl: Label = null
var _progress_fill: ColorRect = null
var _list_box: VBoxContainer = null
var _detail_lbl: Label = null
var _close_btn: Button = null


func _init(font: Font = null) -> void:
	pixel_font = font
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	EpochMedalManager.evaluate_all_medals(false)
	_build_ui()
	_refresh_view()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_Q:
				_cycle_tab(-1)
				get_viewport().set_input_as_handled()
			elif k.keycode == KEY_E:
				_cycle_tab(1)
				get_viewport().set_input_as_handled()


func close() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	else:
		BattleSFX.play_cue("cancel", self)
	closed.emit()
	queue_free()


func select_tab(tab_id: String) -> void:
	var key := tab_id.strip_edges().to_lower()
	if not TAB_ORDER.has(key):
		return
	_active_tab = key
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_view()


func _cycle_tab(dir: int) -> void:
	var idx := TAB_ORDER.find(_active_tab)
	if idx < 0:
		idx = 0
	var next_idx := posmod(idx + dir, TAB_ORDER.size())
	select_tab(TAB_ORDER[next_idx])


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.82)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(362.0, 224.0)
	panel.add_theme_stylebox_override("panel", _make_style(COL_BG, COL_AMBER, 2, 6))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	# Header Row
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 6)
	vbox.add_child(header_row)

	var title_lbl := Label.new()
	title_lbl.text = "★ EPOCH MEDAL CASE"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title_lbl, 9, COL_AMBER)
	header_row.add_child(title_lbl)

	_summary_lbl = Label.new()
	_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(_summary_lbl, 7, COL_CYAN)
	header_row.add_child(_summary_lbl)

	# Completion Bar
	var bar_bg := Control.new()
	bar_bg.custom_minimum_size = Vector2(0.0, 5.0)
	bar_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(bar_bg)

	var bar_track := ColorRect.new()
	bar_track.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar_track.color = Color(0.11, 0.15, 0.24)
	bar_bg.add_child(bar_track)

	_progress_fill = ColorRect.new()
	_progress_fill.anchor_left = 0.0
	_progress_fill.anchor_top = 0.0
	_progress_fill.anchor_bottom = 1.0
	_progress_fill.anchor_right = 0.0
	_progress_fill.color = COL_AMBER
	bar_bg.add_child(_progress_fill)

	# Category Tabs Row
	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 4)
	vbox.add_child(tabs_row)

	var tab_btn_list: Array[Control] = []
	for tid in TAB_ORDER:
		var lbl_txt := str(EpochMedalManager.CATEGORY_LABELS.get(tid, tid.to_upper()))
		var tbtn := _make_button(lbl_txt, 6)
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var captured := tid
		tbtn.pressed.connect(func() -> void: select_tab(captured))
		tabs_row.add_child(tbtn)
		_tab_buttons[tid] = tbtn
		tab_btn_list.append(tbtn)
	UIFocusHelper.wire_horizontal_row(tab_btn_list, true)

	# Scrollable Medal List
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 3)
	scroll.add_child(_list_box)

	# Detail / Hint Footer Box
	var detail_panel := PanelContainer.new()
	detail_panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.10, 0.18), Color(0.24, 0.56, 0.72), 1, 4))
	vbox.add_child(detail_panel)

	_detail_lbl = Label.new()
	_detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_lbl.custom_minimum_size = Vector2(0.0, 18.0)
	_style_label(_detail_lbl, 6, Color(0.84, 0.92, 0.98))
	detail_panel.add_child(_detail_lbl)

	# Footer Controls Row
	var foot_row := HBoxContainer.new()
	foot_row.add_theme_constant_override("separation", 6)
	vbox.add_child(foot_row)

	var pill_close := InputPromptPill.new()
	pill_close.action_name = "ui_cancel"
	pill_close.caption = "CLOSE"
	foot_row.add_child(pill_close)

	var hint_tabs := Label.new()
	hint_tabs.text = "[Q/E] CATEGORY"
	hint_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_tabs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(hint_tabs, 6, Color(0.62, 0.74, 0.86))
	foot_row.add_child(hint_tabs)

	_close_btn = _make_button("CLOSE", 7)
	_close_btn.custom_minimum_size = Vector2(64.0, 0.0)
	_close_btn.pressed.connect(close)
	foot_row.add_child(_close_btn)


func _refresh_view() -> void:
	var summary := EpochMedalManager.get_completion_summary()
	var unlocked_count: int = int(summary["unlocked"])
	var total_count: int = int(summary["total"])
	var pct: float = float(summary["percent"])
	if is_instance_valid(_summary_lbl):
		_summary_lbl.text = "%d / %d  (%d%%)" % [unlocked_count, total_count, int(round(pct))]
	if is_instance_valid(_progress_fill):
		_progress_fill.anchor_right = clampf(pct / 100.0, 0.0, 1.0)

	for tid in TAB_ORDER:
		var btn: Button = _tab_buttons.get(tid) as Button
		if not is_instance_valid(btn):
			continue
		var active := (tid == _active_tab)
		var bg := Color(0.18, 0.24, 0.36) if active else Color(0.09, 0.12, 0.19)
		var border := COL_AMBER if active else Color(0.28, 0.40, 0.56)
		btn.add_theme_stylebox_override("normal", _make_style(bg, border, 2 if active else 1, 3))
		btn.add_theme_color_override("font_color", COL_AMBER if active else Color(0.76, 0.84, 0.94))

	if not is_instance_valid(_list_box):
		return
	for ch in _list_box.get_children():
		_list_box.remove_child(ch)
		ch.queue_free()

	var medals := EpochMedalManager.get_medals_by_category(_active_tab)
	var focusables: Array[Control] = []
	for entry in medals:
		var card_btn := _build_medal_row(entry)
		_list_box.add_child(card_btn)
		focusables.append(card_btn)

	if not focusables.is_empty():
		UIFocusHelper.wire_vertical_list(focusables, false)
		UIFocusHelper.focus_first_valid(focusables, 0)
		_show_medal_detail(medals[0])
	elif is_instance_valid(_close_btn):
		UIFocusHelper.focus_first_valid([_close_btn], 0)


func _build_medal_row(meta: Dictionary) -> Button:
	var mid := str(meta["id"])
	var tier := str(meta.get("tier", "bronze"))
	var emblem := str(meta.get("emblem", "star"))
	var prog := EpochMedalManager.get_medal_progress_info(mid)
	var is_unlocked := bool(prog["unlocked"])
	var cur := int(prog["current"])
	var target := int(prog["target"])
	var tier_col := EpochMedalManager.get_tier_color(tier)

	var row_btn := Button.new()
	row_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_btn.custom_minimum_size = Vector2(0.0, 30.0)
	row_btn.text = ""
	var bg := COL_CARD if is_unlocked else COL_CARD_LOCKED
	var border := tier_col if is_unlocked else Color(0.22, 0.28, 0.38)
	row_btn.add_theme_stylebox_override("normal", _make_style(bg, border, 1, 3))
	row_btn.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.08), COL_CYAN, 2, 3))
	row_btn.add_theme_stylebox_override("focus", _make_style(bg.lightened(0.10), COL_AMBER, 2, 3))

	var hbox := HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	hbox.offset_left = 4
	hbox.offset_right = -4
	hbox.offset_top = 2
	hbox.offset_bottom = -2
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 6)
	row_btn.add_child(hbox)

	var icon := EpochMedalManager.MedalEmblemBadge.new()
	icon.configure(tier, emblem, is_unlocked)
	hbox.add_child(icon)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_theme_constant_override("separation", 1)
	hbox.add_child(info)

	var name_lbl := Label.new()
	name_lbl.text = str(meta["name"]).to_upper()
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(name_lbl, 7, Color(0.97, 0.98, 1.0) if is_unlocked else Color(0.58, 0.64, 0.74))
	info.add_child(name_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = str(meta["description"]) if is_unlocked else ("LOCKED — " + str(meta["hint"]))
	sub_lbl.clip_text = true
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(sub_lbl, 6, Color(0.76, 0.88, 0.96) if is_unlocked else Color(0.46, 0.52, 0.62))
	info.add_child(sub_lbl)

	var right_lbl := Label.new()
	right_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if is_unlocked:
		right_lbl.text = "[%s]\nEARNED" % tier.to_upper()
		_style_label(right_lbl, 6, tier_col)
	elif target > 1:
		right_lbl.text = "[%s]\n%d/%d" % [tier.to_upper(), cur, target]
		_style_label(right_lbl, 6, Color(0.62, 0.70, 0.80))
	else:
		right_lbl.text = "[%s]\nLOCKED" % tier.to_upper()
		_style_label(right_lbl, 6, Color(0.46, 0.52, 0.62))
	hbox.add_child(right_lbl)

	row_btn.focus_entered.connect(func() -> void: _show_medal_detail(meta))
	row_btn.mouse_entered.connect(func() -> void: _show_medal_detail(meta))
	return row_btn


func _show_medal_detail(meta: Dictionary) -> void:
	if not is_instance_valid(_detail_lbl):
		return
	var mid := str(meta["id"])
	var prog := EpochMedalManager.get_medal_progress_info(mid)
	var unlocked := bool(prog["unlocked"])
	var tier := str(meta.get("tier", "bronze")).to_upper()
	if unlocked:
		_detail_lbl.text = "[%s] %s — %s" % [tier, str(meta["name"]).to_upper(), str(meta["description"])]
		_detail_lbl.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	else:
		var prog_str := " (%d/%d)" % [int(prog["current"]), int(prog["target"])] if int(prog["target"]) > 1 else ""
		_detail_lbl.text = "[%s HINT%s] %s" % [tier, prog_str, str(meta["hint"])]
		_detail_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.96))


func _make_button(text: String, font_sz: int = 7) -> Button:
	var btn := Button.new()
	btn.text = text
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_stylebox_override("normal", _make_style(Color(0.11, 0.15, 0.24), Color(0.32, 0.50, 0.68), 1, 3))
	btn.add_theme_stylebox_override("hover", _make_style(Color(0.18, 0.25, 0.38), COL_CYAN, 1, 3))
	btn.add_theme_stylebox_override("focus", _make_style(Color(0.20, 0.28, 0.42), COL_AMBER, 2, 3))
	btn.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	return btn


func _make_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.anti_aliasing = false
	s.set_border_width_all(border_w)
	s.set_content_margin_all(pad)
	return s


func _style_label(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
