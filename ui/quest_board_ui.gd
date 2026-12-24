class_name QuestBoardUI
extends CanvasLayer

## Infinite Fusion-Style Med-Bay Town Quest Board UI (res://ui/quest_board_ui.gd).
## Wired directly to WorldProgression autoload: displays per-town Kindle Isles contracts
## (plus an All Towns overview tab), tracks live progress, grants Resonance Splicers,
## Held Relics, rare Capture Orbs & currency, and reveals prehistoric town lore!

signal closed
signal quest_updated(quest_id: String, action: String)

var town_id: String = "basalt_haven"
var show_all_towns: bool = false

var _root_dim: ColorRect = null
var _title_lbl: Label = null
var _subtitle_lbl: Label = null
var _tab_local_btn: Button = null
var _tab_all_btn: Button = null
var _close_btn: Button = null
var _action_btns: Array[Button] = []
var _list_box: VBoxContainer = null
var _toast_lbl: Label = null
var _status_lbl: Label = null


func _ready() -> void:
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS
	MesozoicUIStyle.push_modal_overlay(self)
	_build_ui()
	refresh_board()


func setup_for_town(target_town_id: String) -> void:
	town_id = WorldProgression.resolve_town_id_for_zone(target_town_id) if WorldProgression != null else target_town_id
	show_all_towns = false
	if is_node_ready():
		refresh_board()


func _unhandled_input(event: InputEvent) -> void:
	var is_joy_b := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if event.is_action_pressed("ui_cancel") or is_joy_b:
		get_viewport().set_input_as_handled()
		close_board()
	elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
		var jb := (event as InputEventJoypadButton).button_index
		if jb == JOY_BUTTON_LEFT_SHOULDER or jb == JOY_BUTTON_RIGHT_SHOULDER:
			show_all_towns = not show_all_towns
			if AudioManager != null:
				AudioManager.play_sfx("ui_tab_switch", 0.0, -3.0)
			refresh_board()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_ESCAPE or kc == KEY_E:
			get_viewport().set_input_as_handled()
			close_board()


func close_board() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.0, -4.0)
	closed.emit()
	queue_free()


func _make_panel_sb(bg: Color, border: Color, bw: int = 1, rad: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	sb.set_content_margin_all(6)
	return sb


func _resolve_reward_item_name(item_id: String) -> String:
	var key := item_id.strip_edges().to_lower()
	if key == "master_amber_orb":
		return "Master Ball"
	if GameState != null:
		if GameState.CATCH_ORBS_CATALOG.has(key):
			return str((GameState.CATCH_ORBS_CATALOG[key] as Dictionary).get("display_name", key.capitalize()))
		if GameState.HELD_RELIC_CATALOG.has(key):
			return str((GameState.HELD_RELIC_CATALOG[key] as Dictionary).get("display_name", key.capitalize()))
	return key.replace("_", " ").capitalize()


func _build_ui() -> void:
	var title_font := MesozoicUIStyle.get_title_font()
	var body_font := MesozoicUIStyle.get_pixel_font()

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	_root_dim = ColorRect.new()
	_root_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_dim.color = Color(0.03, 0.035, 0.05, 0.74)
	_root_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_root_dim)

	# Locked margin frame so the quest board NEVER overflows the 384x240 viewport!
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	root.add_child(margin)

	var frame := PanelContainer.new()
	frame.name = "QuestBoardFrame"
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(8, 6, true))
	margin.add_child(frame)

	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 4)
	frame.add_child(outer)

	# Header Row
	var header := HBoxContainer.new()
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_theme_constant_override("separation", 4)
	outer.add_child(header)

	var h_left := VBoxContainer.new()
	h_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_left.add_theme_constant_override("separation", 1)
	header.add_child(h_left)

	_title_lbl = Label.new()
	_title_lbl.text = "TOWN QUEST BOARD"
	_title_lbl.clip_text = true
	_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title_lbl.add_theme_font_override("font", title_font)
	_title_lbl.add_theme_font_size_override("font_size", 8)
	_title_lbl.add_theme_color_override("font_color", Color("#F4A236"))
	h_left.add_child(_title_lbl)

	_subtitle_lbl = Label.new()
	_subtitle_lbl.text = "Kindle Isles Local Contracts & Field Lore"
	_subtitle_lbl.clip_text = true
	_subtitle_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_subtitle_lbl.add_theme_font_override("font", body_font)
	_subtitle_lbl.add_theme_font_size_override("font_size", 6)
	_subtitle_lbl.add_theme_color_override("font_color", Color("#D8CEBE"))
	h_left.add_child(_subtitle_lbl)

	_tab_local_btn = _make_small_btn("THIS TOWN", title_font)
	_tab_local_btn.custom_minimum_size = Vector2(52.0, 16.0)
	_tab_local_btn.pressed.connect(func() -> void:
		show_all_towns = false
		refresh_board()
	)
	header.add_child(_tab_local_btn)

	_tab_all_btn = _make_small_btn("ALL ISLES", title_font)
	_tab_all_btn.custom_minimum_size = Vector2(48.0, 16.0)
	_tab_all_btn.pressed.connect(func() -> void:
		show_all_towns = true
		refresh_board()
	)
	header.add_child(_tab_all_btn)

	_close_btn = _make_small_btn("CLOSE", title_font)
	_close_btn.custom_minimum_size = Vector2(36.0, 16.0)
	_close_btn.add_theme_stylebox_override("normal", _make_panel_sb(Color("#361B1D"), Color("#A84E4E"), 1, 2))
	_close_btn.pressed.connect(close_board)
	header.add_child(_close_btn)

	# Thin golden hairline divider
	var div := ColorRect.new()
	div.custom_minimum_size = Vector2(0.0, 1.0)
	div.color = Color("#8C6239")
	outer.add_child(div)

	# Scrollable Quest Cards List
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(scroll)
	outer.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_list_box)

	# Footer / Reward Feedback Bar
	var footer := HBoxContainer.new()
	footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_theme_constant_override("separation", 6)
	outer.add_child(footer)

	_toast_lbl = Label.new()
	_toast_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_toast_lbl.clip_text = true
	_toast_lbl.text = "Accept contracts to earn Splicers, Relics & rare Poké Balls."
	_toast_lbl.add_theme_font_override("font", body_font)
	_toast_lbl.add_theme_font_size_override("font_size", 6)
	_toast_lbl.add_theme_color_override("font_color", Color("#F2DEC0"))
	footer.add_child(_toast_lbl)

	_status_lbl = Label.new()
	_status_lbl.text = "[ESC] Close"
	_status_lbl.add_theme_font_override("font", body_font)
	_status_lbl.add_theme_font_size_override("font_size", 6)
	_status_lbl.add_theme_color_override("font_color", Color("#C4B295"))
	footer.add_child(_status_lbl)


func _make_small_btn(label_txt: String, font_ref: Font) -> Button:
	var btn := Button.new()
	btn.text = label_txt
	btn.add_theme_font_override("font", font_ref)
	btn.add_theme_font_size_override("font_size", 6)
	btn.add_theme_color_override("font_color", Color("#F5EFE6"))
	btn.add_theme_color_override("font_hover_color", Color("#FFD278"))
	btn.add_theme_stylebox_override("normal", _make_panel_sb(Color("#221E1A"), Color("#8C6239"), 1, 2))
	btn.add_theme_stylebox_override("hover", _make_panel_sb(Color("#32281D"), Color("#F4A236"), 1, 2))
	btn.add_theme_stylebox_override("focus", _make_panel_sb(Color("#32281D"), Color("#F4A236"), 1, 2))
	btn.add_theme_stylebox_override("pressed", _make_panel_sb(Color("#3D3020"), Color("#FFD278"), 1, 2))
	return btn


func refresh_board() -> void:
	if _list_box == null or WorldProgression == null:
		return
	for ch in _list_box.get_children():
		ch.queue_free()
	_action_btns.clear()

	var town_info := WorldProgression.get_town(town_id)
	var town_name := str(town_info.get("name", town_id.capitalize()))
	var town_era := str(town_info.get("era", "Triassic"))
	var act_num := WorldProgression.get_current_act()

	if show_all_towns:
		var era_lbl := "Triassic" if act_num <= 1 else ("Jurassic" if act_num == 2 else "Cretaceous")
		_title_lbl.text = "KINDLE ISLES QUEST BOARD"
		_subtitle_lbl.text = "%s Era • All Town Contracts" % era_lbl
	else:
		_title_lbl.text = "%s QUEST BOARD" % town_name.to_upper()
		_subtitle_lbl.text = "%s Era • %s" % [town_era, str(town_info.get("signature_utility", "Med-Bay Hub"))]

	var active_sb := _make_panel_sb(Color("#342514"), Color("#F4A236"), 1, 2)
	var idle_sb := _make_panel_sb(Color("#1A1B20"), Color("#6E5030"), 1, 2)
	_tab_local_btn.add_theme_stylebox_override("normal", idle_sb if show_all_towns else active_sb)
	_tab_all_btn.add_theme_stylebox_override("normal", active_sb if show_all_towns else idle_sb)

	var quests := WorldProgression.get_town_quests("" if show_all_towns else town_id)
	var title_font := MesozoicUIStyle.get_title_font()
	var body_font := MesozoicUIStyle.get_pixel_font()

	for q in quests:
		var qid := str(q.get("id", ""))
		var st := str(q.get("state", "available"))
		var cur := int(q.get("progress_current", 0))
		var tgt := int(q.get("progress_target", 1))
		var q_town := WorldProgression.get_town(str(q.get("town_id", "")))
		var q_town_name := str(q_town.get("name", str(q.get("town_id", ""))))

		var border_col := Color("#8C6239")
		if st == "ready" or (st == "available" and bool(q.get("is_ready", false))):
			border_col = Color("#F4A236")
		elif st == "claimed":
			border_col = Color("#5A7058")

		var card := PanelContainer.new()
		card.name = "QuestCard_" + qid
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(6, 5, border_col))
		_list_box.add_child(card)

		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 6)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		row.add_child(info)

		var hdr := Label.new()
		var prefix := "[%s] " % q_town_name if show_all_towns else ""
		var raw_hdr := "%s%s  (%s)" % [prefix, str(q.get("title", "")), str(q.get("giver", "Villager"))]
		hdr.text = GameState.format_story_text(raw_hdr) if GameState != null else raw_hdr
		hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hdr.add_theme_font_override("font", title_font)
		hdr.add_theme_font_size_override("font_size", 7)
		hdr.add_theme_color_override("font_color", Color("#98D48C") if st == "claimed" else Color("#F5EFE6"))
		info.add_child(hdr)

		var desc := Label.new()
		var raw_sum := str(q.get("summary", ""))
		desc.text = GameState.format_story_text(raw_sum) if GameState != null else raw_sum
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_override("font", body_font)
		desc.add_theme_font_size_override("font_size", 6)
		desc.add_theme_color_override("font_color", Color("#D2C8B8"))
		info.add_child(desc)

		# Reward summary & Lore line
		var r_parts: PackedStringArray = PackedStringArray()
		var r_gold := int(q.get("reward_currency", 0))
		if r_gold > 0:
			r_parts.append(GameState.format_pokedollars(r_gold))
		var r_items: Dictionary = q.get("reward_items", {})
		for ik in r_items.keys():
			r_parts.append("%dx %s" % [int(r_items[ik]), _resolve_reward_item_name(str(ik))])
		if q.get("reward_companion") is Dictionary:
			var cdef: Dictionary = q["reward_companion"] as Dictionary
			var variant_lbl := str(cdef.get("anomaly_variant", "MORPH")).replace("_", " ")
			r_parts.append("✦ %s (%s)" % [str(cdef.get("nickname", str(cdef.get("species_id", "Companion")).capitalize())), variant_lbl])
		if not str(q.get("unlock_flag", "")).is_empty() and not (q.get("reward_companion") is Dictionary):
			r_parts.append("❖ Unlocks Secret Anomaly Shrine")
		var rew_lbl := Label.new()
		rew_lbl.text = "Progress: %d/%d  |  Reward: %s" % [cur, tgt, ", ".join(r_parts)]
		rew_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rew_lbl.add_theme_font_override("font", body_font)
		rew_lbl.add_theme_font_size_override("font_size", 6)
		rew_lbl.add_theme_color_override("font_color", Color("#FFD278"))
		info.add_child(rew_lbl)

		if st == "claimed":
			var lore_lbl := Label.new()
			var raw_lore := "Lore: %s" % str(q.get("lore_note", ""))
			lore_lbl.text = GameState.format_story_text(raw_lore) if GameState != null else raw_lore
			lore_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lore_lbl.add_theme_font_override("font", body_font)
			lore_lbl.add_theme_font_size_override("font_size", 6)
			lore_lbl.add_theme_color_override("font_color", Color("#B6C8D2"))
			info.add_child(lore_lbl)

		# Action Button
		var btn_txt := "ACCEPT"
		var btn_disabled := false
		var btn_ready := false
		if st == "ready" or (st == "available" and bool(q.get("is_ready", false))):
			btn_txt = "CLAIM!"
			btn_ready = true
		elif st == "active":
			btn_txt = "ACTIVE"
			btn_disabled = true
		elif st == "claimed":
			btn_txt = "DONE"
			btn_disabled = true

		var act_btn := _make_small_btn(btn_txt, title_font)
		act_btn.custom_minimum_size = Vector2(48.0, 20.0)
		act_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		act_btn.disabled = btn_disabled
		if btn_ready:
			act_btn.add_theme_stylebox_override("normal", _make_panel_sb(Color("#3C2812"), Color("#F4A236"), 1, 2))
			act_btn.add_theme_color_override("font_color", Color("#FFE596"))
		var cap_qid := qid
		var cap_st := st
		var cap_ready := bool(q.get("is_ready", false))
		act_btn.pressed.connect(func() -> void:
			_on_quest_action(cap_qid, cap_st, cap_ready)
		)
		row.add_child(act_btn)
		_action_btns.append(act_btn)

	var top_tabs: Array = []
	if is_instance_valid(_tab_local_btn):
		top_tabs.append(_tab_local_btn)
	if is_instance_valid(_tab_all_btn):
		top_tabs.append(_tab_all_btn)
	if is_instance_valid(_close_btn):
		top_tabs.append(_close_btn)
	UIFocusHelper.ensure_focus_mode_all(top_tabs)
	UIFocusHelper.ensure_focus_mode_all(_action_btns)
	UIFocusHelper.wire_tab_bar_to_list(top_tabs, _action_btns, [], true, false)
	var valid_actions := UIFocusHelper.get_focusable_controls(_action_btns)
	var fallback_tab: Control = _tab_all_btn if show_all_towns else _tab_local_btn
	var focus_target: Control = valid_actions[0] if not valid_actions.is_empty() else fallback_tab
	if is_instance_valid(focus_target):
		focus_target.call_deferred("grab_focus")


func _on_quest_action(qid: String, current_state: String, is_ready: bool) -> void:
	if WorldProgression == null:
		return
	if current_state == "available" and not is_ready:
		if WorldProgression.accept_town_quest(qid):
			if AudioManager != null:
				AudioManager.play_sfx("ui_confirm", 0.0, -3.0)
			_toast_lbl.text = "Contract accepted! Check back at any Med-Bay once completed."
			quest_updated.emit(qid, "accepted")
			refresh_board()
	elif is_ready and current_state != "claimed":
		if current_state == "available":
			WorldProgression.accept_town_quest(qid)
		var res := WorldProgression.claim_town_quest_reward(qid)
		if bool(res.get("ok", false)):
			if res.get("companion_awarded") is Dictionary and not (res["companion_awarded"] as Dictionary).is_empty():
				var cmon: Dictionary = res["companion_awarded"] as Dictionary
				_toast_lbl.text = "Claimed +%s & %s joined your team!" % [GameState.format_pokedollars(int(res.get("currency", 0))), str(cmon.get("name", "Companion"))]
			elif not str(res.get("unlock_flag", "")).is_empty():
				_toast_lbl.text = "Claimed +%s & unlocked a Secret Anomaly Shrine!" % GameState.format_pokedollars(int(res.get("currency", 0)))
			else:
				_toast_lbl.text = "Claimed +%s & supplies! Lore archived." % GameState.format_pokedollars(int(res.get("currency", 0)))
			quest_updated.emit(qid, "claimed")
			refresh_board()
