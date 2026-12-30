class_name BattleDojoConsole
extends CanvasLayer

## Carved-Basalt & Aged-Bronze Battle Dojo Console (res://ui/battle_dojo_console.gd).
## Unifies all Dojo training, Warden rematches, and Move-Splicing / Relearn services:
##  - Tab 0: EV / EXP DRILLS  (7 repeatable non-lethal drills with bonus EVs & EXP)
##  - Tab 1: WARDEN REMATCHES (8 Apex Wardens, Rival Vex, Epoch Council & Superboss)
##  - Tab 2: MOVE SPLICING    (Inspect party movesets, splice via Resonance Splicer, or relearn moves)
##  - Supports 1v1 Singles / 2v2 Doubles toggle and full [WASD]/Arrows + [E/Enter] + [ESC] navigation.

signal closed
signal bout_selected(battle_context: Dictionary)
signal move_splicer_requested

const TAB_NAMES: PackedStringArray = ["EV / EXP DRILLS", "WARDEN REMATCHES", "MOVE SPLICING"]

@export var pixel_font: Font
@export var title_font: Font

var active_tab: int = 0
var battle_format: String = "singles_1v1" # "singles_1v1" | "doubles_2v2"
var selected_party_index: int = 0

var _tab_btns: Array[Button] = []
var _fmt_btn: Button = null
var _list_box: VBoxContainer = null
var _list_scroll: ScrollContainer = null
var _action_btns: Array[Button] = []
var _selected_row_idx: int = 0
var _status_lbl: Label = null
var _header_meta_lbl: Label = null


func _ready() -> void:
	layer = 84
	process_mode = Node.PROCESS_MODE_ALWAYS
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	if title_font == null:
		title_font = MesozoicUIStyle.get_title_font()
	MesozoicUIStyle.push_modal_overlay(self)
	_build_ui()
	select_tab(active_tab, false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_console()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.keycode:
				KEY_Q, KEY_A, KEY_LEFT:
					get_viewport().set_input_as_handled()
					select_tab((active_tab - 1 + TAB_NAMES.size()) % TAB_NAMES.size(), true)
				KEY_D, KEY_RIGHT:
					get_viewport().set_input_as_handled()
					select_tab((active_tab + 1) % TAB_NAMES.size(), true)
				KEY_W, KEY_UP:
					get_viewport().set_input_as_handled()
					_step_row(-1)
				KEY_S, KEY_DOWN:
					get_viewport().set_input_as_handled()
					_step_row(1)
				KEY_TAB:
					get_viewport().set_input_as_handled()
					toggle_format()
				KEY_E, KEY_ENTER, KEY_KP_ENTER:
					if _selected_row_idx >= 0 and _selected_row_idx < _action_btns.size():
						var b := _action_btns[_selected_row_idx]
						if is_instance_valid(b) and not b.disabled:
							get_viewport().set_input_as_handled()
							b.pressed.emit()
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			match jb.button_index:
				JOY_BUTTON_B:
					get_viewport().set_input_as_handled()
					close_console()
				JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_DPAD_LEFT:
					get_viewport().set_input_as_handled()
					select_tab((active_tab - 1 + TAB_NAMES.size()) % TAB_NAMES.size(), true)
				JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_RIGHT:
					get_viewport().set_input_as_handled()
					select_tab((active_tab + 1) % TAB_NAMES.size(), true)
				JOY_BUTTON_DPAD_UP:
					get_viewport().set_input_as_handled()
					_step_row(-1)
				JOY_BUTTON_DPAD_DOWN:
					get_viewport().set_input_as_handled()
					_step_row(1)
				JOY_BUTTON_Y:
					get_viewport().set_input_as_handled()
					toggle_format()
				JOY_BUTTON_A:
					if _selected_row_idx >= 0 and _selected_row_idx < _action_btns.size():
						var b_pad := _action_btns[_selected_row_idx]
						if is_instance_valid(b_pad) and not b_pad.disabled:
							get_viewport().set_input_as_handled()
							b_pad.pressed.emit()


func close_console() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	closed.emit()
	queue_free()


func select_tab(tab_idx: int, play_sfx: bool = true) -> void:
	active_tab = clampi(tab_idx, 0, TAB_NAMES.size() - 1)
	_selected_row_idx = 0
	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_all()


func toggle_format() -> void:
	battle_format = "doubles_2v2" if battle_format == "singles_1v1" else "singles_1v1"
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_all()


func _step_row(delta: int) -> void:
	if _action_btns.is_empty():
		return
	_selected_row_idx = posmod(_selected_row_idx + delta, _action_btns.size())
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -5.0)
	var b := _action_btns[_selected_row_idx]
	if is_instance_valid(b):
		b.grab_focus()
		if is_instance_valid(_list_scroll) and b.get_parent() != null and b.get_parent().get_parent() is Control:
			_list_scroll.ensure_control_visible(b.get_parent().get_parent() as Control)


func _build_ui() -> void:
	var root := Control.new()
	root.name = "BattleDojoConsoleRoot"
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
	panel.name = "BattleDojoFrame"
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(7, 6, false))
	margin.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 5)
	vb.add_child(hdr)

	var accent := ColorRect.new()
	accent.custom_minimum_size = Vector2(2.0, 12.0)
	accent.color = MesozoicUIStyle.COL_AMBER_GOLD
	hdr.add_child(accent)

	var title := Label.new()
	title.text = "PALEO BATTLE DOJO · TRAINING & MOVE SPLICING"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_lbl(title, 7, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	hdr.add_child(title)

	_header_meta_lbl = Label.new()
	_style_lbl(_header_meta_lbl, 6, MesozoicUIStyle.COL_EMERALD_OK, false)
	hdr.add_child(_header_meta_lbl)

	_fmt_btn = Button.new()
	_fmt_btn.name = "DojoFormatToggleBtn"
	_fmt_btn.custom_minimum_size = Vector2(60.0, 14.0)
	_fmt_btn.pressed.connect(toggle_format)
	hdr.add_child(_fmt_btn)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	MesozoicUIStyle.style_bronze_button(close_btn, pixel_font, 5, false, true)
	close_btn.pressed.connect(close_console)
	hdr.add_child(close_btn)

	# Tabs
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 3)
	vb.add_child(tab_row)
	_tab_btns.clear()
	for ti in range(TAB_NAMES.size()):
		var tb := Button.new()
		tb.name = "DojoTab_%d" % ti
		tb.text = TAB_NAMES[ti]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap_ti := ti
		tb.pressed.connect(func() -> void: select_tab(cap_ti, true))
		tab_row.add_child(tb)
		_tab_btns.append(tb)

	# Recessed Content Tray
	var tray := PanelContainer.new()
	tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tray.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(4, 4, MesozoicUIStyle.COL_BRONZE_DIM))
	vb.add_child(tray)

	_list_scroll = ScrollContainer.new()
	_list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(_list_scroll)
	tray.add_child(_list_scroll)

	var list_pad := MarginContainer.new()
	list_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_pad.add_theme_constant_override("margin_right", 5)
	_list_scroll.add_child(list_pad)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 2)
	list_pad.add_child(_list_box)

	_status_lbl = Label.new()
	_status_lbl.text = "[W/S] Select  •  [A/D] Tabs  •  [TAB] 1v1/2v2  •  [E/Enter] Launch  •  Non-Lethal Simulated Bouts"
	_style_lbl(_status_lbl, 5, MesozoicUIStyle.COL_MUTED_SAND, false)
	vb.add_child(_status_lbl)


func _refresh_all() -> void:
	var lv_cap := GameState.get_current_level_cap() if GameState != null else 15
	var bp := GameState.battle_points if GameState != null else 0
	if is_instance_valid(_header_meta_lbl):
		_header_meta_lbl.text = "LV.CAP %d · %d BP" % [lv_cap, bp]
	if is_instance_valid(_fmt_btn):
		_fmt_btn.text = "2v2 DOUBLES" if battle_format == "doubles_2v2" else "1v1 SINGLES"
		MesozoicUIStyle.style_bronze_button(_fmt_btn, pixel_font, 5, battle_format == "doubles_2v2")

	for i in range(_tab_btns.size()):
		MesozoicUIStyle.style_bronze_button(_tab_btns[i], title_font, 6, i == active_tab)

	if not is_instance_valid(_list_box):
		return
	for ch in _list_box.get_children():
		ch.queue_free()
	_action_btns.clear()

	var dojo := BattleDojo.new()
	match active_tab:
		0:
			_populate_drills(dojo)
		1:
			_populate_rematches(dojo)
		2:
			_populate_move_splicing()
	dojo.free()


func _populate_drills(dojo: BattleDojo) -> void:
	for drill in dojo.get_training_drills():
		var did := str(drill["drill_id"])
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(Color("#1B1C22"), MesozoicUIStyle.COL_BRONZE_BORDER, 1, 2, 5, 2))
		_list_box.add_child(row)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 5)
		row.add_child(hb)

		var evs: Dictionary = drill.get("bonus_ev_yield", {}) as Dictionary
		var ev_label := str(evs.keys()[0]).to_upper().replace("_", ".") if not evs.is_empty() else ""
		var badge_txt := "2.25x EXP" if evs.is_empty() else "+8 %s EV" % ev_label
		var badge_col := MesozoicUIStyle.COL_AMBER_GOLD if evs.is_empty() else MesozoicUIStyle.COL_EMERALD_OK

		var badge := PanelContainer.new()
		badge.custom_minimum_size = Vector2(48.0, 16.0)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(badge_col.darkened(0.76), badge_col, 1, 2, 4, 2))
		var bl := Label.new()
		bl.text = badge_txt
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_lbl(bl, 5, badge_col.lightened(0.35), true)
		badge.add_child(bl)
		hb.add_child(badge)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		hb.add_child(info)

		var nm := Label.new()
		nm.text = "%s  (LV.%d · SIMULATED)" % [str(drill["display_name"]).to_upper(), int(drill["scaled_level"])]
		_style_lbl(nm, 6, MesozoicUIStyle.COL_CREAM_TEXT, true)
		info.add_child(nm)

		var desc := Label.new()
		desc.text = str(drill["description"])
		_style_lbl(desc, 5, MesozoicUIStyle.COL_MUTED_SAND, false)
		info.add_child(desc)

		var btn := Button.new()
		btn.text = "START DRILL"
		btn.custom_minimum_size = Vector2(58.0, 16.0)
		MesozoicUIStyle.style_bronze_button(btn, pixel_font, 5, true)
		var cap_did := did
		btn.pressed.connect(func() -> void: _launch_drill(cap_did))
		hb.add_child(btn)
		_action_btns.append(btn)


func _populate_rematches(dojo: BattleDojo) -> void:
	for entry in dojo.get_rematch_catalog():
		var oid := str(entry["opponent_id"])
		var unlocked := bool(entry.get("unlocked", false))
		var cleared := bool(entry.get("defeated_in_dojo", false))
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(
			Color("#1B1C22") if unlocked else Color("#121318"),
			MesozoicUIStyle.COL_AMBER_GOLD if cleared else (MesozoicUIStyle.COL_BRONZE_BORDER if unlocked else Color("#3A3229")),
			1, 2, 5, 3
		))
		_list_box.add_child(row)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 5)
		row.add_child(hb)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		hb.add_child(info)

		var nm := Label.new()
		var mark := "★ " if cleared else ""
		nm.text = "%s%s  (LV.%d)" % [mark, str(entry["display_name"]).to_upper(), int(entry["scaled_level"])]
		_style_lbl(nm, 6, MesozoicUIStyle.COL_CREAM_TEXT if unlocked else Color("#6C707C"), true)
		info.add_child(nm)

		var sub := Label.new()
		sub.text = "%s · REWARD: +%d BP · %s" % [str(entry.get("emblem_name", "")).to_upper(), int(entry.get("bp_reward", 5)), GameState.format_pokedollars(int(entry.get("prize_money", 2000)))]
		_style_lbl(sub, 5, MesozoicUIStyle.COL_MUTED_SAND if unlocked else Color("#6E5050"), false)
		info.add_child(sub)

		var btn := Button.new()
		btn.text = "REMATCH" if unlocked else "LOCKED"
		btn.custom_minimum_size = Vector2(56.0, 16.0)
		btn.disabled = not unlocked
		MesozoicUIStyle.style_bronze_button(btn, pixel_font, 5, unlocked)
		var cap_oid := oid
		btn.pressed.connect(func() -> void: _launch_rematch(cap_oid))
		hb.add_child(btn)
		_action_btns.append(btn)


func _populate_move_splicing() -> void:
	if GameState == null or GameState.party.is_empty():
		var empty := Label.new()
		empty.text = "No active party creatures available for move splicing."
		_style_lbl(empty, 6, MesozoicUIStyle.COL_MUTED_SAND, false)
		_list_box.add_child(empty)
		return

	# Top Quick-Launch Resonance Splicer / DNA Reverser bar
	var splice_bar := PanelContainer.new()
	splice_bar.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(Color("#231C14"), MesozoicUIStyle.COL_AMBER_GOLD, 1, 2, 6, 4))
	_list_box.add_child(splice_bar)
	var shb := HBoxContainer.new()
	shb.add_theme_constant_override("separation", 6)
	splice_bar.add_child(shb)

	var slbl := Label.new()
	slbl.text = "RESONANCE MOVE-SPLICING BAY · Fuse Head+Body movesets or relearn forgotten techniques."
	slbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_lbl(slbl, 5, MesozoicUIStyle.COL_AMBER_BRIGHT, false)
	shb.add_child(slbl)

	var open_spl := Button.new()
	open_spl.name = "DojoOpenSplicerBtn"
	open_spl.text = "OPEN SPLICER"
	open_spl.custom_minimum_size = Vector2(64.0, 16.0)
	MesozoicUIStyle.style_bronze_button(open_spl, pixel_font, 5, true)
	open_spl.pressed.connect(func() -> void:
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
		move_splicer_requested.emit()
		var spl_ps := ResourceLoader.load("res://ui/ResonanceSplicerUI.tscn") as PackedScene
		if spl_ps != null:
			var spl := spl_ps.instantiate()
			add_child(spl)
	)
	shb.add_child(open_spl)
	_action_btns.append(open_spl)

	# Party Move-Relearn & Splice Cards
	for i in range(GameState.party.size()):
		var mon: Dictionary = GameState.party[i]
		if bool(mon.get("is_egg", false)):
			continue
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(Color("#1B1C22"), MesozoicUIStyle.COL_BRONZE_BORDER, 1, 2, 5, 3))
		_list_box.add_child(card)

		var chb := HBoxContainer.new()
		chb.add_theme_constant_override("separation", 6)
		card.add_child(chb)

		var spr := TextureRect.new()
		spr.custom_minimum_size = Vector2(22.0, 22.0)
		spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		FusionSpriteBuilder.apply_creature_visual(spr, mon)
		chb.add_child(spr)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		chb.add_child(info)

		var nm := Label.new()
		var ftag := " [FUSED]" if bool(mon.get("is_fused", false)) else ""
		nm.text = "%s  LV.%d%s" % [str(mon.get("display_name", "?")).to_upper(), int(mon.get("level", 1)), ftag]
		_style_lbl(nm, 6, MesozoicUIStyle.COL_CREAM_TEXT, true)
		info.add_child(nm)

		var mnames: Array[String] = []
		for raw_m in (mon.get("moves", []) as Array):
			var mv := MoveDatabase.get_move(str(raw_m))
			mnames.append(mv.display_name if mv != null else str(raw_m).replace("_", " ").capitalize())
		var mlbl := Label.new()
		mlbl.text = "MOVES: " + (" · ".join(mnames) if not mnames.is_empty() else "None")
		_style_lbl(mlbl, 5, MesozoicUIStyle.COL_MUTED_SAND, false)
		info.add_child(mlbl)

		var relearn_btn := Button.new()
		relearn_btn.text = "RELEARN"
		relearn_btn.custom_minimum_size = Vector2(54.0, 16.0)
		MesozoicUIStyle.style_bronze_button(relearn_btn, pixel_font, 5, false)
		var cap_i := i
		relearn_btn.pressed.connect(func() -> void:
			var rem := OverworldPauseMenu.MoveReminderPopup.new(cap_i, pixel_font)
			add_child(rem)
		)
		chb.add_child(relearn_btn)
		_action_btns.append(relearn_btn)


func _launch_drill(drill_id: String) -> void:
	var dojo := BattleDojo.new()
	var ctx := dojo.build_training_bout_context(drill_id, battle_format)
	dojo.free()
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
	bout_selected.emit(ctx)


func _launch_rematch(opponent_id: String) -> void:
	var dojo := BattleDojo.new()
	var ctx := dojo.build_rematch_context(opponent_id, battle_format)
	dojo.free()
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
	bout_selected.emit(ctx)


func _style_lbl(lbl: Label, sz: int, col: Color, is_title: bool) -> void:
	lbl.add_theme_font_override("font", title_font if is_title else pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.04, 0.88))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
