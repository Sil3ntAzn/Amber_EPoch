class_name ResearchBoardPopup
extends CanvasLayer

## Gen 5 Paleo-Tech Von Valencius's Research Board (res://ui/research_board_popup.gd).
## Accessible from Prof. Von Valencius's Lab and OverworldPauseMenu.
## Tracks Paleodex Milestones (10, 25, 40, Full Basin -> Shiny Charm) and Field Bounties
## (Revive 3 Fossils, 5+ Preserve Catches, Discover 3 Amber Hollows, 10 Battle Tower Wins),
## awarding Credits, BP, Relics, TMs, and Shiny Charm via GameState.claim_research_reward().

signal closed
signal reward_claimed(milestone_id: String, summary: String)

@export var pixel_font: Font

const FILTERS: Array[String] = ["ALL", "PALEODEX", "FIELD BOUNTIES"]

var _filter_idx: int = 0
var _filter_btns: Array[Button] = []
var _list_box: VBoxContainer = null
var _summary_lbl: Label = null
var _feedback_lbl: Label = null


func _ready() -> void:
	layer = 78
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_refresh_board()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_popup()
	elif event.is_action_pressed("ui_left"):
		get_viewport().set_input_as_handled()
		set_filter((_filter_idx - 1 + FILTERS.size()) % FILTERS.size())
	elif event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		set_filter((_filter_idx + 1) % FILTERS.size())


func set_filter(idx: int) -> void:
	_filter_idx = clampi(idx, 0, FILTERS.size() - 1)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_board()


func close_popup() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	closed.emit()
	queue_free()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.07, 0.80)
	root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	root.add_child(margin)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.06, 0.08, 0.13, 0.98), Color(0.24, 0.94, 0.86), 2, 6))
	margin.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	vbox.add_child(header)

	var title := Label.new()
	title.text = "VON VALENCIUS RESEARCH BOARD"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 9, Color(0.32, 0.96, 0.90))
	header.add_child(title)

	_summary_lbl = Label.new()
	_style_label(_summary_lbl, 7, Color(1.0, 0.86, 0.34))
	header.add_child(_summary_lbl)

	var close_btn := _make_btn("CLOSE", Color(0.28, 0.12, 0.14), Color(0.92, 0.38, 0.42))
	close_btn.pressed.connect(close_popup)
	header.add_child(close_btn)

	# Filter tabs
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 4)
	vbox.add_child(filter_row)
	for i in range(FILTERS.size()):
		var b := _make_btn(FILTERS[i], Color(0.10, 0.13, 0.20), Color(0.36, 0.48, 0.62))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fi := i
		b.pressed.connect(func() -> void: set_filter(fi))
		filter_row.add_child(b)
		_filter_btns.append(b)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_list_box)

	_feedback_lbl = Label.new()
	_feedback_lbl.text = "Complete Paleodex milestones & field bounties to claim rare Paleo-Tech rewards!"
	_style_label(_feedback_lbl, 6, Color(0.74, 0.88, 0.96))
	vbox.add_child(_feedback_lbl)


func _refresh_board() -> void:
	for i in range(_filter_btns.size()):
		var active := (i == _filter_idx)
		_style_btn(_filter_btns[i], Color(0.08, 0.24, 0.28) if active else Color(0.10, 0.13, 0.20), Color(0.24, 0.94, 1.0) if active else Color(0.36, 0.46, 0.60))

	var statuses: Array[Dictionary] = GameState.get_all_research_milestone_statuses()
	var claimed_cnt := 0
	var claimable_cnt := 0
	for s in statuses:
		if bool(s["claimed"]):
			claimed_cnt += 1
		elif bool(s["claimable"]):
			claimable_cnt += 1
	if is_instance_valid(_summary_lbl):
		_summary_lbl.text = "CLAIMED %d/%d%s" % [claimed_cnt, statuses.size(), "  (★ %d READY!)" % claimable_cnt if claimable_cnt > 0 else ""]

	if _list_box == null:
		return
	for ch in _list_box.get_children():
		ch.queue_free()

	for st in statuses:
		var cat := str(st.get("category", "paleodex"))
		if _filter_idx == 1 and cat != "paleodex":
			continue
		if _filter_idx == 2 and cat != "bounty":
			continue

		var m_id := str(st["id"])
		var cur_v: int = int(st["current"])
		var tgt_v: int = maxi(1, int(st["target"]))
		var claimed: bool = bool(st["claimed"])
		var claimable: bool = bool(st["claimable"])

		var card := PanelContainer.new()
		var border := Color(1.0, 0.84, 0.28) if claimable else (Color(0.32, 0.84, 0.56) if claimed else Color(0.28, 0.42, 0.58))
		card.add_theme_stylebox_override("panel", _make_box_style(Color(0.10, 0.13, 0.20), border, 1, 5))
		_list_box.add_child(card)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 6)
		card.add_child(hbox)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		hbox.add_child(info)

		var head := Label.new()
		var badge := "[DEX] " if cat == "paleodex" else "[BOUNTY] "
		head.text = "%s%s  (%d / %d)" % [badge, str(st["title"]).to_upper(), cur_v, tgt_v]
		_style_label(head, 7, Color(1.0, 0.90, 0.36) if claimable else (Color(0.52, 0.96, 0.68) if claimed else Color(0.96, 0.96, 0.92)))
		info.add_child(head)

		var desc := Label.new()
		desc.text = "%s  |  REWARD: %s" % [str(st["description"]), str(st["reward_label"])]
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(desc, 6, Color(0.72, 0.84, 0.94))
		info.add_child(desc)

		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = float(tgt_v)
		bar.value = clampf(float(cur_v), 0.0, float(tgt_v))
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0.0, 5.0)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.08, 0.10, 0.16)
		bg.anti_aliasing = false
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(1.0, 0.84, 0.24) if claimable else (Color(0.32, 0.90, 0.56) if claimed else Color(0.24, 0.84, 0.98))
		fill.anti_aliasing = false
		bar.add_theme_stylebox_override("background", bg)
		bar.add_theme_stylebox_override("fill", fill)
		info.add_child(bar)

		var btn := _make_btn(
			"CLAIMED" if claimed else ("CLAIM!" if claimable else "IN PROG"),
			Color(0.28, 0.20, 0.06) if claimable else (Color(0.10, 0.22, 0.16) if claimed else Color(0.12, 0.14, 0.18)),
			Color(1.0, 0.84, 0.26) if claimable else (Color(0.36, 0.86, 0.58) if claimed else Color(0.38, 0.44, 0.54))
		)
		btn.disabled = not claimable
		btn.pressed.connect(func() -> void: _on_claim_pressed(m_id))
		hbox.add_child(btn)


func _on_claim_pressed(milestone_id: String) -> void:
	var res := GameState.claim_research_reward(milestone_id, true)
	if bool(res.get("ok", false)):
		var summ := str(res.get("reward_summary", "REWARD"))
		_feedback_lbl.text = "★ CLAIMED: %s!" % summ
		reward_claimed.emit(milestone_id, summ)
		_refresh_board()


func _make_btn(label_text: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = label_text
	_style_btn(btn, bg, border)
	return btn


func _style_btn(btn: Button, bg: Color, border: Color) -> void:
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 7)
	btn.add_theme_stylebox_override("normal", _make_box_style(bg, border.darkened(0.25), 1, 3))
	btn.add_theme_stylebox_override("hover", _make_box_style(bg.lightened(0.14), border, 1, 3))
	btn.add_theme_stylebox_override("focus", _make_box_style(bg.lightened(0.14), border, 1, 3))
	btn.add_theme_stylebox_override("disabled", _make_box_style(Color(0.09, 0.10, 0.14), Color(0.26, 0.28, 0.34), 1, 3))
	btn.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92))
	btn.add_theme_color_override("font_disabled_color", Color(0.54, 0.60, 0.66))


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)


func _make_box_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(pad)
	return sb
