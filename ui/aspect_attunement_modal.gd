class_name AspectAttunementModal
extends CanvasLayer

## Amber Epoch Signature Creative Customization Workshop (Infinite Fusion Spirit):
## Carved-Bronze & Dark-Basalt 9-Slice 3-Tab Forge (0 StyleBoxFlat, TEXTURE_FILTER_NEAREST):
##   - [1] ASPECT ATTUNE: Attune any party partner with a secondary Paleo-Aspect type & passive trait
##                        without ever breaking native sprites, Mega/Primal forms, or canonical fusions.
##   - [2] MOVE SPLICE:   Splice an Inherited Aspect or Bonded Teammate signature technique onto slot 4.
##   - [3] RELIC FUSION:  Fuse 2 Held Relics into dual-synergy Fused Relics supported natively in combat.
## Also displays live IV / EV / Nature stats, active Dual-Typing & Live Shiny Odds (1/N) breakdown!

signal closed
signal customization_applied(summary: String)

const TAB_LABELS: Array[String] = ["ASPECT ATTUNE", "MOVE SPLICE", "RELIC FUSION"]

var party_index: int = 0
var active_tab: int = 0
var pixel_font: Font = null
var title_font: Font = null

var _tab_btns: Array[Button] = []
var _close_btn: Button = null
var _prev_party_btn: Button = null
var _next_party_btn: Button = null
var _action_btns: Array[Button] = []
var _shard_lbl: Label = null
var _mon_name_lbl: Label = null
var _mon_type_lbl: Label = null
var _mon_aspect_lbl: Label = null
var _mon_stats_lbl: Label = null
var _mon_held_lbl: Label = null
var _shiny_odds_lbl: Label = null
var _mon_sprite: TextureRect = null
var _right_content: VBoxContainer = null
var _status_lbl: Label = null


func setup(p_party_idx: int = 0, start_tab: int = 0) -> void:
	if GameState != null and not GameState.party.is_empty():
		party_index = clampi(p_party_idx, 0, GameState.party.size() - 1)
	else:
		party_index = 0
	active_tab = clampi(start_tab, 0, TAB_LABELS.size() - 1)


func _ready() -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	layer = 84
	process_mode = Node.PROCESS_MODE_ALWAYS
	pixel_font = MesozoicUIStyle.get_pixel_font()
	title_font = MesozoicUIStyle.get_title_font()
	_build_ui()
	_refresh_all()


func _exit_tree() -> void:
	MesozoicUIStyle.pop_modal_overlay(self)


func _unhandled_input(event: InputEvent) -> void:
	var is_joy_b := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if event.is_action_pressed("ui_cancel") or is_joy_b:
		get_viewport().set_input_as_handled()
		close_modal()
		return
	if event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
		var jb := (event as InputEventJoypadButton).button_index
		if jb == JOY_BUTTON_LEFT_SHOULDER:
			set_active_tab((active_tab - 1 + TAB_LABELS.size()) % TAB_LABELS.size())
			get_viewport().set_input_as_handled()
			return
		elif jb == JOY_BUTTON_RIGHT_SHOULDER:
			set_active_tab((active_tab + 1) % TAB_LABELS.size())
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_Q:
			set_active_tab((active_tab - 1 + TAB_LABELS.size()) % TAB_LABELS.size())
			get_viewport().set_input_as_handled()
		elif kc == KEY_E:
			set_active_tab((active_tab + 1) % TAB_LABELS.size())
			get_viewport().set_input_as_handled()
		elif kc == KEY_LEFT:
			_cycle_party(-1)
			get_viewport().set_input_as_handled()
		elif kc == KEY_RIGHT:
			_cycle_party(1)
			get_viewport().set_input_as_handled()


func close_modal() -> void:
	MesozoicUIStyle.pop_modal_overlay(self)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.0, -3.0)
	closed.emit()
	queue_free()


func set_active_tab(idx: int) -> void:
	active_tab = clampi(idx, 0, TAB_LABELS.size() - 1)
	if AudioManager != null:
		AudioManager.play_sfx("ui_tab_switch", 0.0, -3.0)
	_refresh_all()


func _cycle_party(delta: int) -> void:
	if GameState == null or GameState.party.is_empty():
		return
	party_index = (party_index + delta + GameState.party.size()) % GameState.party.size()
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_all()


func _style_lbl(lbl: Label, sz: int, col: Color, is_title: bool = false) -> void:
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var f := title_font if (is_title and title_font != null) else pixel_font
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color("#080B12"))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.04, 0.07, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var frame := PanelContainer.new()
	frame.name = "AspectForgeOuterFrame"
	frame.position = Vector2(9.0, 7.0)
	frame.size = Vector2(366.0, 226.0)
	frame.custom_minimum_size = Vector2(366.0, 226.0)
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_theme_stylebox_override("panel", MesozoicUIStyle.make_carved_bronze_outer_frame_9slice(9, 7))
	add_child(frame)

	var root_vb := VBoxContainer.new()
	root_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_theme_constant_override("separation", 4)
	frame.add_child(root_vb)

	# 1. Header Bar
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 5)
	root_vb.add_child(hdr)

	var spark_ico := TextureRect.new()
	spark_ico.texture = MesozoicUIStyle.make_amber_spark4_icon(10)
	spark_ico.custom_minimum_size = Vector2(10.0, 10.0)
	spark_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spark_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_child(spark_ico)

	var ttl := Label.new()
	ttl.text = "AMBER ASPECT & RELIC FORGE"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_lbl(ttl, 8, Color("#FFE68E"), true)
	hdr.add_child(ttl)

	_shard_lbl = Label.new()
	_shard_lbl.text = "SHARDS: 0"
	_shard_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_lbl(_shard_lbl, 6, Color("#8CEEFF"))
	hdr.add_child(_shard_lbl)

	_close_btn = Button.new()
	_close_btn.name = "AspectForgeCloseBtn"
	_close_btn.text = "CLOSE [ESC]"
	_close_btn.custom_minimum_size = Vector2(56.0, 14.0)
	MesozoicUIStyle.style_bronze_button(_close_btn, pixel_font, 5, false, true)
	_close_btn.pressed.connect(close_modal)
	hdr.add_child(_close_btn)

	# 2. Tab Row ([Q] / [E])
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 4)
	root_vb.add_child(tab_row)
	_tab_btns.clear()
	for ti in range(TAB_LABELS.size()):
		var tb := Button.new()
		tb.name = "ForgeTab_%d" % ti
		tb.text = "[%d] %s" % [ti + 1, TAB_LABELS[ti]]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0.0, 15.0)
		var cap_t := ti
		tb.pressed.connect(func() -> void: set_active_tab(cap_t))
		tab_row.add_child(tb)
		_tab_btns.append(tb)

	root_vb.add_child(MesozoicUIStyle.make_beveled_bronze_divider())

	# 3. Main Split Body (Left: Creature Dossier & Live IV/EV/Shiny Odds | Right: Active Forge Tab)
	var body_hb := HBoxContainer.new()
	body_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hb.add_theme_constant_override("separation", 6)
	root_vb.add_child(body_hb)

	var left_pnl := PanelContainer.new()
	left_pnl.custom_minimum_size = Vector2(124.0, 0.0)
	left_pnl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_pnl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	left_pnl.add_theme_stylebox_override("panel", MesozoicUIStyle.make_beveled_stone_plaque_9slice("empty", 5, 4, 4))
	body_hb.add_child(left_pnl)

	var lvb := VBoxContainer.new()
	lvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lvb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lvb.add_theme_constant_override("separation", 2)
	left_pnl.add_child(lvb)

	# Party Selector Header
	var sel_row := HBoxContainer.new()
	sel_row.add_theme_constant_override("separation", 2)
	lvb.add_child(sel_row)

	_prev_party_btn = Button.new()
	_prev_party_btn.text = "<"
	_prev_party_btn.custom_minimum_size = Vector2(21.0, 14.0)
	MesozoicUIStyle.style_bronze_button(_prev_party_btn, pixel_font, 5, false, false)
	_prev_party_btn.pressed.connect(func() -> void: _cycle_party(-1))
	sel_row.add_child(_prev_party_btn)

	_mon_name_lbl = Label.new()
	_mon_name_lbl.text = "KINDLONY"
	_mon_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mon_name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mon_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mon_name_lbl.clip_text = true
	_style_lbl(_mon_name_lbl, 6, Color("#FFF0C4"), true)
	sel_row.add_child(_mon_name_lbl)

	_next_party_btn = Button.new()
	_next_party_btn.text = ">"
	_next_party_btn.custom_minimum_size = Vector2(21.0, 14.0)
	MesozoicUIStyle.style_bronze_button(_next_party_btn, pixel_font, 5, false, false)
	_next_party_btn.pressed.connect(func() -> void: _cycle_party(1))
	sel_row.add_child(_next_party_btn)

	# Sprite Display Box
	var sp_box := PanelContainer.new()
	sp_box.custom_minimum_size = Vector2(0.0, 56.0)
	sp_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp_box.add_theme_stylebox_override("panel", MesozoicUIStyle.make_beveled_stone_plaque_9slice("normal", 3, 2, 2))
	lvb.add_child(sp_box)

	_mon_sprite = TextureRect.new()
	_mon_sprite.custom_minimum_size = Vector2(48.0, 48.0)
	_mon_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mon_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_mon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp_box.add_child(_mon_sprite)

	_mon_type_lbl = Label.new()
	_mon_type_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_lbl(_mon_type_lbl, 5, Color("#FFE288"))
	lvb.add_child(_mon_type_lbl)

	_mon_aspect_lbl = Label.new()
	_mon_aspect_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mon_aspect_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_lbl(_mon_aspect_lbl, 5, Color("#8CEEFF"))
	lvb.add_child(_mon_aspect_lbl)

	_mon_held_lbl = Label.new()
	_mon_held_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mon_held_lbl.clip_text = true
	_style_lbl(_mon_held_lbl, 5, Color("#98F4A8"))
	lvb.add_child(_mon_held_lbl)

	lvb.add_child(MesozoicUIStyle.make_beveled_bronze_divider())

	_mon_stats_lbl = Label.new()
	_mon_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_lbl(_mon_stats_lbl, 5, Color("#DED3BE"))
	lvb.add_child(_mon_stats_lbl)

	var l_sp := Control.new()
	l_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lvb.add_child(l_sp)

	_shiny_odds_lbl = Label.new()
	_shiny_odds_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_lbl(_shiny_odds_lbl, 6, Color("#FFE658"))
	lvb.add_child(_shiny_odds_lbl)

	# Right Column: Active Forge Workspace
	var right_pnl := PanelContainer.new()
	right_pnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_pnl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_pnl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	right_pnl.add_theme_stylebox_override("panel", MesozoicUIStyle.make_beveled_stone_plaque_9slice("empty", 5, 4, 4))
	body_hb.add_child(right_pnl)

	_right_content = VBoxContainer.new()
	_right_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_content.add_theme_constant_override("separation", 3)
	right_pnl.add_child(_right_content)

	# 4. Footer Telemetry & Feedback Strip
	var foot_pnl := PanelContainer.new()
	foot_pnl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	foot_pnl.add_theme_stylebox_override("panel", MesozoicUIStyle.make_beveled_stone_plaque_9slice("normal", 10, 2, 2))
	root_vb.add_child(foot_pnl)

	_status_lbl = Label.new()
	_status_lbl.text = "Attune Paleo-Aspects, Splice Moves, or Fuse Held Relics · [Q/E] Tabs · [<-/->] Partner"
	_status_lbl.clip_text = true
	_style_lbl(_status_lbl, 5, Color("#F4CF7C"))
	foot_pnl.add_child(_status_lbl)


func _refresh_all() -> void:
	for ti in range(_tab_btns.size()):
		var is_cur := (ti == active_tab)
		MesozoicUIStyle.style_bronze_button(_tab_btns[ti], pixel_font, 6, is_cur, false)

	var shards := GameState.relic_shards if GameState != null else 0
	if is_instance_valid(_shard_lbl):
		_shard_lbl.text = "RELIC SHARDS: %d" % shards

	var shiny_info := AspectAttunementManager.get_live_shiny_odds_summary()
	if is_instance_valid(_shiny_odds_lbl):
		var bonus_txt := str(shiny_info.get("bonuses", "")).strip_edges()
		_shiny_odds_lbl.text = "✦ PRISMATIC RESONANCE: %s" % (bonus_txt if not bonus_txt.is_empty() else "ACTIVE")

	if GameState != null and not GameState.party.is_empty():
		party_index = clampi(party_index, 0, GameState.party.size() - 1)
		var mon: Dictionary = GameState.party[party_index]
		if bool(mon.get("is_egg", false)):
			_mon_name_lbl.text = "FOSSIL EGG"
			_mon_sprite.texture = HD2DMenuIcons.get_menu_icon("treasure", MesozoicUIStyle.COL_AMBER_GOLD)
			_mon_sprite.modulate = Color.WHITE
			_mon_type_lbl.text = "TYPE: MYSTERY EGG"
			_mon_aspect_lbl.text = "ASPECT: UNHATCHED"
			_mon_aspect_lbl.add_theme_color_override("font_color", Color("#9C9486"))
			_mon_held_lbl.text = "RELIC: NONE"
			var rem_s := maxi(0, int(mon.get("hatch_steps_remaining", 0)))
			var tot_s := maxi(1, int(mon.get("hatch_steps_total", NurseryManager.DEFAULT_HATCH_STEPS)))
			_mon_stats_lbl.text = "INCUBATING...\nSTEPS LEFT: %d / %d\nHATCH TO ATTUNE!" % [rem_s, tot_s]
		else:
			var sp_id := str(mon.get("species_id", "kindlony")).to_lower()
			var disp := str(mon.get("display_name", sp_id.capitalize()))
			var lv := int(mon.get("level", 1))
			_mon_name_lbl.text = "%s Lv.%d" % [disp.to_upper(), lv]
			FusionSpriteBuilder.apply_creature_visual(_mon_sprite, mon)

			var t_arr: Array = (mon.get("types", ["Normal"]) as Array).duplicate()
			var asp_type := str(mon.get("attuned_aspect_type", "")).strip_edges()
			if not asp_type.is_empty() and not t_arr.has(asp_type):
				if t_arr.size() >= 2:
					t_arr[1] = asp_type
				else:
					t_arr.append(asp_type)
			var t_strs: Array[String] = []
			for t in t_arr:
				t_strs.append(str(t).to_upper())
			_mon_type_lbl.text = "TYPE: " + " / ".join(t_strs)

			var asp_name := str(mon.get("attuned_aspect_name", "")).strip_edges()
			_mon_aspect_lbl.text = ("✦ " + asp_name.to_upper()) if not asp_name.is_empty() else "ASPECT: NATIVE (NONE)"
			_mon_aspect_lbl.add_theme_color_override("font_color", Color("#7CF2FF") if not asp_name.is_empty() else Color("#9C9486"))

			var held_id := str(mon.get("held_item", "")).strip_edges()
			var held_name := "NONE"
			if not held_id.is_empty():
				var rdata := RelicManager.get_relic_data(held_id)
				held_name = str(rdata.get("name", held_id.replace("_", " ").capitalize()))
			_mon_held_lbl.text = "RELIC: " + held_name.to_upper()

			var ivs: Dictionary = mon.get("ivs", {}) as Dictionary
			var evs: Dictionary = mon.get("evs", {}) as Dictionary
			var iv_tot := int(ivs.get("hp", 15)) + int(ivs.get("atk", 15)) + int(ivs.get("def", 15)) + int(ivs.get("sp_atk", 15)) + int(ivs.get("sp_def", 15)) + int(ivs.get("spd", 15))
			var ev_tot := int(evs.get("hp", 0)) + int(evs.get("atk", 0)) + int(evs.get("def", 0)) + int(evs.get("sp_atk", 0)) + int(evs.get("sp_def", 0)) + int(evs.get("spd", 0))
			var nat := str(mon.get("nature", "hardy")).capitalize()
			var spliced_mv := str(mon.get("spliced_move_id", "")).strip_edges()
			var splice_line := ("\nSPLICE: " + spliced_mv.replace("_", " ").to_upper()) if not spliced_mv.is_empty() else ""
			_mon_stats_lbl.text = "NAT: %s · IV %d/186\nEV %d/510 · HP %d/%d%s" % [nat, iv_tot, ev_tot, int(mon.get("hp", 1)), int(mon.get("max_hp", 1)), splice_line]

	_rebuild_right_tab()


func _rebuild_right_tab() -> void:
	if not is_instance_valid(_right_content):
		return
	for ch in _right_content.get_children():
		ch.queue_free()
	_action_btns.clear()

	match active_tab:
		0:
			_build_aspect_attune_tab()
		1:
			_build_move_splice_tab()
		_:
			_build_relic_fusion_tab()
	_wire_gamepad_focus()


func _wire_gamepad_focus() -> void:
	var top_bar: Array = []
	for tb in _tab_btns:
		top_bar.append(tb)
	if is_instance_valid(_close_btn):
		top_bar.append(_close_btn)
	UIFocusHelper.ensure_focus_mode_all(top_bar)
	UIFocusHelper.wire_horizontal_row(top_bar, true)

	var party_btns: Array = []
	if is_instance_valid(_prev_party_btn):
		party_btns.append(_prev_party_btn)
	if is_instance_valid(_next_party_btn):
		party_btns.append(_next_party_btn)
	UIFocusHelper.ensure_focus_mode_all(party_btns)
	UIFocusHelper.wire_horizontal_row(party_btns, false)

	UIFocusHelper.ensure_focus_mode_all(_action_btns)
	var valid_actions := UIFocusHelper.get_focusable_controls(_action_btns)
	var active_tab_btn: Control = _tab_btns[active_tab] if (active_tab >= 0 and active_tab < _tab_btns.size()) else null

	if not valid_actions.is_empty():
		if active_tab == 0 or active_tab == 1:
			var grid_btns: Array[Control] = []
			var extra_btn: Control = null
			for b in valid_actions:
				if b.name == "ClearAttunementBtn":
					extra_btn = b
				else:
					grid_btns.append(b)
			UIFocusHelper.wire_grid(grid_btns, 2, false)
			for i in range(mini(2, grid_btns.size())):
				if active_tab_btn != null:
					grid_btns[i].focus_neighbor_top = active_tab_btn.get_path()
			for i in range(0, grid_btns.size(), 2):
				if is_instance_valid(_next_party_btn):
					grid_btns[i].focus_neighbor_left = _next_party_btn.get_path()
			if extra_btn != null and not grid_btns.is_empty():
				extra_btn.focus_neighbor_top = grid_btns[grid_btns.size() - 1].get_path()
				if is_instance_valid(_next_party_btn):
					extra_btn.focus_neighbor_left = _next_party_btn.get_path()
				for i in range(maxi(0, grid_btns.size() - 2), grid_btns.size()):
					grid_btns[i].focus_neighbor_bottom = extra_btn.get_path()
		else:
			UIFocusHelper.wire_vertical_list(valid_actions, false)
			if active_tab_btn != null:
				valid_actions[0].focus_neighbor_top = active_tab_btn.get_path()
			for b in valid_actions:
				if is_instance_valid(_next_party_btn):
					b.focus_neighbor_left = _next_party_btn.get_path()

		for tb in top_bar:
			if tb is Control:
				(tb as Control).focus_neighbor_bottom = valid_actions[0].get_path()
		if is_instance_valid(_next_party_btn):
			_next_party_btn.focus_neighbor_right = valid_actions[0].get_path()
	else:
		if is_instance_valid(_prev_party_btn):
			for tb in top_bar:
				if tb is Control:
					(tb as Control).focus_neighbor_bottom = _prev_party_btn.get_path()

	if active_tab_btn != null:
		if is_instance_valid(_prev_party_btn):
			_prev_party_btn.focus_neighbor_top = active_tab_btn.get_path()
		if is_instance_valid(_next_party_btn):
			_next_party_btn.focus_neighbor_top = active_tab_btn.get_path()

	var focus_target: Control = valid_actions[0] if not valid_actions.is_empty() else active_tab_btn
	if is_instance_valid(focus_target):
		focus_target.call_deferred("grab_focus")


func _build_aspect_attune_tab() -> void:
	var intro := Label.new()
	intro.text = "SELECT PALEO-ASPECT (1 SHARD · ADDS SECONDARY TYPE & TRAIT):"
	_style_lbl(intro, 5, Color("#E4D2AA"))
	_right_content.add_child(intro)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 3)
	_right_content.add_child(grid)

	var cur_aspect := ""
	var cur_is_egg := false
	if GameState != null and party_index >= 0 and party_index < GameState.party.size():
		var cur_m := GameState.party[party_index] as Dictionary
		cur_aspect = str(cur_m.get("attuned_aspect_id", ""))
		cur_is_egg = bool(cur_m.get("is_egg", false))

	for adef in AspectAttunementManager.ASPECTS:
		var aid := str(adef["id"])
		var is_active := (aid == cur_aspect)
		var btn := Button.new()
		btn.name = "AspectBtn_" + aid
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 21.0)
		btn.disabled = cur_is_egg
		btn.text = "%s [%s]%s" % [str(adef["name"]).replace(" Aspect", "").to_upper(), str(adef["type"]).to_upper(), " ★" if is_active else ""]
		MesozoicUIStyle.style_bronze_button(btn, pixel_font, 5, is_active and not cur_is_egg, false)
		var cap_id := aid
		btn.pressed.connect(func() -> void:
			if cur_is_egg:
				_set_feedback("Cannot attune a Paleo-Aspect onto an unhatched Fossil Egg!", false)
				return
			var res := AspectAttunementManager.attune_party_member(party_index, cap_id, 1)
			_set_feedback(str(res.get("message", res.get("reason", ""))), bool(res.get("ok", false)))
			if bool(res.get("ok", false)):
				if AudioManager != null:
					AudioManager.play_sfx("ui_confirm", 0.0, -2.0)
				customization_applied.emit(str(res.get("message", "")))
				_refresh_all()
		)
		grid.add_child(btn)
		_action_btns.append(btn)

	if not cur_aspect.is_empty():
		var clr_btn := Button.new()
		clr_btn.name = "ClearAttunementBtn"
		clr_btn.text = "CLEAR ATTUNEMENT (RESTORE PURE NATIVE TYPING)"
		clr_btn.custom_minimum_size = Vector2(0.0, 15.0)
		MesozoicUIStyle.style_bronze_button(clr_btn, pixel_font, 5, false, true)
		clr_btn.pressed.connect(func() -> void:
			var res := AspectAttunementManager.clear_aspect_attunement(party_index)
			_set_feedback(str(res.get("message", "")), true)
			_refresh_all()
		)
		_right_content.add_child(clr_btn)
		_action_btns.append(clr_btn)


func _build_move_splice_tab() -> void:
	var intro := Label.new()
	intro.text = "SPLICE INHERITED PARTNER OR ASPECT SIGNATURE MOVE (SLOT 4):"
	_style_lbl(intro, 5, Color("#E4D2AA"))
	_right_content.add_child(intro)

	var is_cur_egg := GameState != null and party_index >= 0 and party_index < GameState.party.size() and bool((GameState.party[party_index] as Dictionary).get("is_egg", false))
	var candidates := [] if is_cur_egg else AspectAttunementManager.get_spliceable_moves_for_member(party_index)
	if is_cur_egg:
		var egg_note := Label.new()
		egg_note.text = "Hatch this Fossil Egg before splicing signature moves!"
		_style_lbl(egg_note, 6, Color("#FF9482"))
		_right_content.add_child(egg_note)
		return
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 3)
	_right_content.add_child(grid)

	var shown := mini(candidates.size(), 10)
	for i in range(shown):
		var c: Dictionary = candidates[i]
		var mid := str(c["move_id"])
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 22.0)
		btn.text = "%s\n(%s)" % [str(c["label"]).to_upper(), str(c["source"])]
		MesozoicUIStyle.style_bronze_button(btn, pixel_font, 5, false, false)
		var cap_m := mid
		btn.pressed.connect(func() -> void:
			var res := AspectAttunementManager.splice_move_onto_member(party_index, cap_m, 3)
			_set_feedback(str(res.get("message", res.get("reason", ""))), bool(res.get("ok", false)))
			if bool(res.get("ok", false)):
				if AudioManager != null:
					AudioManager.play_sfx("ui_confirm", 0.0, -2.0)
				customization_applied.emit(str(res.get("message", "")))
				_refresh_all()
		)
		grid.add_child(btn)
		_action_btns.append(btn)


func _build_relic_fusion_tab() -> void:
	var intro := Label.new()
	intro.text = "FUSE TWO HELD RELICS INTO A DUAL-SYNERGY FUSED RELIC:"
	_style_lbl(intro, 5, Color("#E4D2AA"))
	_right_content.add_child(intro)

	for recipe in AspectAttunementManager.RELIC_FUSION_RECIPES:
		var rid := str(recipe["id"])
		var ready := AspectAttunementManager.can_fuse_relic_recipe(recipe)
		var lbls: Array = recipe["labels"] as Array
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		_right_content.add_child(row)

		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.add_theme_constant_override("separation", 0)
		row.add_child(info_vb)

		var ings: Array = recipe["ingredients"] as Array
		var have_a := 1 if AspectAttunementManager.get_available_relic_count(str(ings[0])) >= 1 else 0
		var have_b := 1 if AspectAttunementManager.get_available_relic_count(str(ings[1])) >= 1 else 0
		var r_title := Label.new()
		r_title.text = "%s (%s + %s) [%d/2]" % [str(recipe["name"]).to_upper(), str(lbls[0]), str(lbls[1]), have_a + have_b]
		r_title.clip_text = true
		_style_lbl(r_title, 5, recipe.get("color", Color("#FFE288")) as Color if ready else Color("#B8AC96"))
		info_vb.add_child(r_title)

		var r_desc := Label.new()
		r_desc.text = str(recipe["desc"])
		r_desc.clip_text = true
		_style_lbl(r_desc, 5, Color("#E8E0CE") if ready else Color("#8C8478"))
		info_vb.add_child(r_desc)

		var fbtn := Button.new()
		fbtn.name = "FuseRelicBtn_" + rid
		fbtn.text = "FUSE" if ready else "NEED %d" % (2 - (have_a + have_b))
		fbtn.custom_minimum_size = Vector2(48.0, 18.0)
		MesozoicUIStyle.style_bronze_button(fbtn, pixel_font, 5, ready, false)
		var cap_r := rid
		fbtn.pressed.connect(func() -> void:
			var res := AspectAttunementManager.fuse_relic_recipe(cap_r, party_index)
			_set_feedback(str(res.get("message", res.get("reason", ""))), bool(res.get("ok", false)))
			if bool(res.get("ok", false)):
				if AudioManager != null:
					AudioManager.play_sfx("ui_confirm", 0.0, -2.0)
				customization_applied.emit(str(res.get("message", "")))
				_refresh_all()
		)
		row.add_child(fbtn)
		_action_btns.append(fbtn)


func _set_feedback(msg: String, ok: bool) -> void:
	if not is_instance_valid(_status_lbl):
		return
	_status_lbl.text = msg
	_status_lbl.add_theme_color_override("font_color", Color("#76F0A8") if ok else Color("#FF8E78"))
