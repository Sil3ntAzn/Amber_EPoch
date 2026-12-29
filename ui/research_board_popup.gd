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
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.push_modal_overlay(self)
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
	root.name = "ResearchBoardBasaltRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	MesozoicUIStyle.apply_theme(root)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	MesozoicUIStyle.attach_modal_scrim(root, self, 0.78)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	root.add_child(margin)

	var panel := PanelContainer.new()
	panel.name = "ResearchBoardBasaltFrame"
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	margin.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	vbox.add_child(header)

	var title := Label.new()
	title.text = "PROF. VON VALENCIUS'S RESEARCH BOARD"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 8, MesozoicUIStyle.COL_AMBER_BRIGHT)
	header.add_child(title)

	_summary_lbl = Label.new()
	_style_label(_summary_lbl, 6, MesozoicUIStyle.COL_AMBER_GOLD)
	header.add_child(_summary_lbl)

	var close_btn := _make_btn("CLOSE", Color("#331919"), MesozoicUIStyle.COL_DANGER_CRIMSON)
	MesozoicUIStyle.style_bronze_button(close_btn, pixel_font, 6, false, true)
	close_btn.pressed.connect(close_popup)
	header.add_child(close_btn)

	# Filter tabs
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 3)
	vbox.add_child(filter_row)
	for i in range(FILTERS.size()):
		var b := _make_btn(FILTERS[i], MesozoicUIStyle.COL_BASALT_RAISED, MesozoicUIStyle.COL_BRONZE_BORDER)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fi := i
		b.pressed.connect(func() -> void: set_filter(fi))
		filter_row.add_child(b)
		_filter_btns.append(b)

	# Recessed carved-basalt pinboard tray holding pinned parchment bounty cards
	var pinboard_tray := PanelContainer.new()
	pinboard_tray.name = "BasaltPinboardTray"
	pinboard_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pinboard_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pinboard_tray.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(5, 5, MesozoicUIStyle.COL_BRONZE_DIM))
	vbox.add_child(pinboard_tray)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(scroll)
	pinboard_tray.add_child(scroll)

	var list_pad := MarginContainer.new()
	list_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_pad.add_theme_constant_override("margin_right", 4)
	scroll.add_child(list_pad)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 4)
	list_pad.add_child(_list_box)

	_feedback_lbl = Label.new()
	_feedback_lbl.text = "Complete Paleodex milestones & field bounties to claim rare Paleo-Tech rewards!"
	_style_label(_feedback_lbl, 6, MesozoicUIStyle.COL_MUTED_SAND)
	vbox.add_child(_feedback_lbl)


func _refresh_board() -> void:
	for i in range(_filter_btns.size()):
		MesozoicUIStyle.style_bronze_button(_filter_btns[i], pixel_font, 6, i == _filter_idx)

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

		# Pinned warm parchment bounty card mounted onto the dark carved-basalt board
		var card := PanelContainer.new()
		card.name = "ParchmentBountyCard_%s" % m_id
		card.add_theme_stylebox_override("panel", MesozoicUIStyle.make_parchment_card_9slice(8, 5, claimable))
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
		_style_parchment_label(head, 7, Color("#7A3E00") if claimable else (Color("#1B5A34") if claimed else MesozoicUIStyle.COL_PARCHMENT_INK))
		info.add_child(head)

		var desc := Label.new()
		desc.text = "%s  |  REWARD: %s" % [str(st["description"]), str(st["reward_label"])]
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_parchment_label(desc, 6, MesozoicUIStyle.COL_PARCHMENT_INK_SUB)
		info.add_child(desc)

		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = float(tgt_v)
		bar.value = clampf(float(cur_v), 0.0, float(tgt_v))
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0.0, 5.0)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color("#342619")
		bg.border_color = Color("#7A552F")
		bg.set_border_width_all(1)
		bg.anti_aliasing = false
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("#E8921E") if claimable else (Color("#2E8B52") if claimed else Color("#9C6E34"))
		fill.anti_aliasing = false
		bar.add_theme_stylebox_override("background", bg)
		bar.add_theme_stylebox_override("fill", fill)
		info.add_child(bar)

		var btn := Button.new()
		btn.text = "CLAIMED" if claimed else ("CLAIM!" if claimable else "IN PROG")
		MesozoicUIStyle.style_bronze_button(btn, pixel_font, 6, claimable, false)
		btn.custom_minimum_size = Vector2(54.0, 18.0)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.disabled = not claimable
		btn.pressed.connect(func() -> void: _on_claim_pressed(m_id))
		hbox.add_child(btn)


func _style_parchment_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))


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
