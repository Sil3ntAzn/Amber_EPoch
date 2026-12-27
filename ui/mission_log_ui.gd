class_name MissionLogUI
extends CanvasLayer

## Infinite Fusion-Style Kindle Guild Mission Journal (res://ui/mission_log_ui.gd).
## Accessible anywhere via [J] hotkey or the Pause Menu "MISSIONS" tab.
## Styled with res://ui/amber_hd2d_theme.tres, TEXTURE_FILTER_NEAREST, and clean
## ACTIVE / READY TO TURN IN / COMPLETED tabs + cumulative Milestone bar.

signal closed

@export var pixel_font: Font

const TAB_NAMES: Array[String] = ["ACTIVE", "READY TO TURN IN", "COMPLETED"]

var active_tab: int = 0
var _tab_btns: Array[Button] = []
var _list_box: VBoxContainer = null
var _milestone_lbl: Label = null
var _milestone_bar: ProgressBar = null


func _ready() -> void:
	layer = 79
	process_mode = Node.PROCESS_MODE_ALWAYS
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.push_modal_overlay(self)
	_build_ui()
	if MissionManager != null:
		if not MissionManager.mission_progress_updated.is_connected(_on_mission_signal_3):
			MissionManager.mission_progress_updated.connect(_on_mission_signal_3)
		if not MissionManager.mission_completed.is_connected(_on_mission_signal_2):
			MissionManager.mission_completed.connect(_on_mission_signal_2)
		if not MissionManager.mission_accepted.is_connected(_on_mission_signal_1):
			MissionManager.mission_accepted.connect(_on_mission_signal_1)
	_refresh_view()


func _exit_tree() -> void:
	if MissionManager != null:
		if MissionManager.mission_progress_updated.is_connected(_on_mission_signal_3):
			MissionManager.mission_progress_updated.disconnect(_on_mission_signal_3)
		if MissionManager.mission_completed.is_connected(_on_mission_signal_2):
			MissionManager.mission_completed.disconnect(_on_mission_signal_2)
		if MissionManager.mission_accepted.is_connected(_on_mission_signal_1):
			MissionManager.mission_accepted.disconnect(_on_mission_signal_1)


func _on_mission_signal_1(_a: Variant = null) -> void:
	_refresh_view()


func _on_mission_signal_2(_a: Variant = null, _b: Variant = null) -> void:
	_refresh_view()


func _on_mission_signal_3(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void:
	_refresh_view()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_log()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_J:
				get_viewport().set_input_as_handled()
				close_log()
			elif k.keycode == KEY_Q or k.keycode == KEY_LEFT:
				get_viewport().set_input_as_handled()
				set_tab((active_tab - 1 + TAB_NAMES.size()) % TAB_NAMES.size())
			elif k.keycode == KEY_E or k.keycode == KEY_RIGHT:
				get_viewport().set_input_as_handled()
				set_tab((active_tab + 1) % TAB_NAMES.size())


func set_tab(idx: int) -> void:
	active_tab = clampi(idx, 0, TAB_NAMES.size() - 1)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_view()


func close_log() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	closed.emit()
	queue_free()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists("res://ui/amber_hd2d_theme.tres"):
		root.theme = ResourceLoader.load("res://ui/amber_hd2d_theme.tres") as Theme
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.78)
	root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	root.add_child(margin)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(8, 6, true))
	margin.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vb.add_child(hdr)

	var title := Label.new()
	title.text = "KINDLE GUILD MISSION LOG  [J]"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_lbl(title, 8, Color("#F4A236"))
	hdr.add_child(title)

	var close_btn := _make_btn("CLOSE", true)
	close_btn.pressed.connect(close_log)
	hdr.add_child(close_btn)

	# 3 Tabs: ACTIVE / READY TO TURN IN / COMPLETED
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	vb.add_child(tabs)
	_tab_btns.clear()
	for i in range(TAB_NAMES.size()):
		var tb := _make_btn(TAB_NAMES[i], false)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap_i := i
		tb.pressed.connect(func() -> void: set_tab(cap_i))
		tabs.add_child(tb)
		_tab_btns.append(tb)

	# Scrollable Mission List inside recessed basalt tray
	var list_tray := PanelContainer.new()
	list_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_tray.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(5, 4, Color("#6E5030")))
	vb.add_child(list_tray)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(scroll)
	list_tray.add_child(scroll)

	var list_pad := MarginContainer.new()
	list_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_pad.add_theme_constant_override("margin_right", 5)
	scroll.add_child(list_pad)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 4)
	list_pad.add_child(_list_box)

	# Bottom Cumulative Milestone Progress Strip
	var foot := PanelContainer.new()
	foot.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(6, 4, Color("#8C6239")))
	vb.add_child(foot)

	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 2)
	foot.add_child(fv)

	_milestone_lbl = Label.new()
	_style_lbl(_milestone_lbl, 6, Color("#FFD26A"))
	fv.add_child(_milestone_lbl)

	_milestone_bar = ProgressBar.new()
	_milestone_bar.min_value = 0.0
	_milestone_bar.max_value = 25.0
	_milestone_bar.show_percentage = false
	_milestone_bar.custom_minimum_size = Vector2(0.0, 6.0)
	_milestone_bar.add_theme_stylebox_override("background", MesozoicUIStyle.make_recessed_tray_9slice(2, 1, Color("#5C4328")))
	_milestone_bar.add_theme_stylebox_override("fill", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 2.0, 1.0, 2.0, 1.0))
	fv.add_child(_milestone_bar)


func _refresh_view() -> void:
	if MissionManager == null or _list_box == null:
		return
	var act_list := MissionManager.get_active_missions()
	var rdy_list := MissionManager.get_ready_missions()
	var cmp_list := MissionManager.get_completed_missions()
	var counts := [act_list.size(), rdy_list.size(), cmp_list.size()]

	for i in range(_tab_btns.size()):
		var is_cur := (i == active_tab)
		_tab_btns[i].text = "%s (%d)" % [TAB_NAMES[i], counts[i]]
		_style_tab_btn(_tab_btns[i], is_cur, i == 1 and rdy_list.size() > 0)

	for ch in _list_box.get_children():
		ch.queue_free()

	if active_tab == 0:
		_append_story_and_homage_chronicle_cards()

	var shown: Array[Dictionary] = act_list if active_tab == 0 else (rdy_list if active_tab == 1 else cmp_list)
	if shown.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.text = "No active Guild contracts yet. Visit any 2F Med-Bay Guild Clerk to accept contracts!" if active_tab == 0 else ("No missions ready to turn in yet." if active_tab == 1 else "No completed missions yet.")
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_lbl(empty_lbl, 6, Color("#C4B295"))
		_list_box.add_child(empty_lbl)
	else:
		for m in shown:
			var card := PanelContainer.new()
			var c_border := Color("#5EF2A8") if active_tab == 1 else (Color("#6EA474") if active_tab == 2 else Color("#8C6239"))
			card.add_theme_stylebox_override("panel", _make_card_box(c_border, active_tab == 1))
			_list_box.add_child(card)

			var cv := VBoxContainer.new()
			cv.add_theme_constant_override("separation", 2)
			card.add_child(cv)

			var top_row := HBoxContainer.new()
			cv.add_child(top_row)

			var name_l := Label.new()
			var raw_title := "[%s] %s" % [str(m.get("category", "GUILD")), str(m.get("title", "Mission"))]
			name_l.text = (GameState.format_story_text(raw_title) if GameState != null else raw_title).to_upper()
			name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_style_lbl(name_l, 7, Color("#FFD26A"))
			top_row.add_child(name_l)

			var prog_l := Label.new()
			var cur := int(m.get("current", 0))
			var tgt := maxi(1, int(m.get("target", 1)))
			prog_l.text = "READY!" if active_tab == 1 else ("DONE ✓" if active_tab == 2 else "%d/%d %s" % [cur, tgt, str(m.get("progress_label", ""))])
			_style_lbl(prog_l, 6, c_border)
			top_row.add_child(prog_l)

			var desc_l := Label.new()
			var raw_desc := "%s   |   Reward: %s" % [str(m.get("description", "")), str(m.get("reward_label", ""))]
			desc_l.text = GameState.format_story_text(raw_desc) if GameState != null else raw_desc
			desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_style_lbl(desc_l, 5, Color(0.84, 0.90, 0.96))
			cv.add_child(desc_l)

			var hint_txt := str(m.get("hint", "")).strip_edges()
			if not hint_txt.is_empty() and active_tab != 2:
				var hint_l := Label.new()
				hint_l.name = "MissionHintLabel"
				hint_l.text = GameState.format_story_text(hint_txt) if GameState != null else hint_txt
				hint_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				_style_lbl(hint_l, 5, Color("#8CEEFF"))
				cv.add_child(hint_l)

	var tot := MissionManager.get_total_completed_count()
	var next_m_txt := "ALL GUILD MILESTONES UNLOCKED!"
	for ms in MissionManager.MILESTONE_REWARDS:
		var th := int(ms.get("threshold", 25))
		if tot < th:
			next_m_txt = "Next Milestone (%d/%d): %s" % [tot, th, str(ms.get("title", ""))]
			break
	_milestone_lbl.text = "GUILD RANK: %d COMPLETED   •   %s" % [tot, next_m_txt]
	_milestone_bar.value = clampf(float(tot), 0.0, 25.0)


func _append_story_and_homage_chronicle_cards() -> void:
	if GameState == null or _list_box == null:
		return
	# 1. Live Story Horizon Card (Main Journey + Sparkcrag Syndicate HQ + Post-Game Expansions)
	var story_lines: PackedStringArray = PackedStringArray()
	var trials := GameState.cleared_apex_trials.size()
	if not bool(GameState.get_flag("starter_chosen", false)):
		story_lines.append("• Visit Prof. Von Valencius's Lab in Basalt Haven to choose Kindlony, Finnyx, or Cycylo.")
	elif not GameState.rift_capacitor_shattered:
		var syn_step := SyndicateStoryDirector.get_step() if SyndicateStoryDirector != null else 0
		var hq_note := " [HQ Executive cleared ✓]" if bool(GameState.get_flag("syndicate_hq_exec_cleared", false)) else " — Infiltrate Obsidian Syndicate HQ Tower in Sparkcrag City!"
		story_lines.append("• Apex Trials: %d/8 Crests · Syndicate Disruption: %d/6%s" % [trials, syn_step, hq_note])
		story_lines.append("• Climb toward Worldhearth Caldera & Epoch Citadel Plaza to challenge the Circuit Council.")
	else:
		var fs_st := SideStoryManager.get_step("fractured_sky") if SideStoryManager != null else 0
		var ea_st := SideStoryManager.get_step("echoes_of_the_accord") if SideStoryManager != null else 0
		var ultra_ok := bool(GameState.get_flag("ultra_necrozma_defeated", false))
		story_lines.append("• Fractured Sky (Observatory): %s   |   Accord & 154 Canon Domains (Ossuary): %s" % [
			"COMPLETE ✓" if fs_st >= 4 else "Stage %d/4" % fs_st,
			"COMPLETE ✓" if ea_st >= 4 else "Stage %d/4" % ea_st,
		])
		story_lines.append("• Megalo Spire Anomaly: %s" % (
			"CALMED ✓ (Radiant prism relics secured)" if ultra_ok
			else "A blinding prism rift shimmers beyond Obsidian Ossuary — investigate the spire's summit to uncover what waits there."
		))
		if OperationSynapseManager.is_unlocked():
			var op_act := OperationSynapseManager.get_current_act()
			if OperationSynapseManager.is_swarmlord_resolved():
				story_lines.append("• Operation Synapse: RESOLVED ✓ — Unexplained temporal echoes still ripple across the Kindle Isles (check your World Map [M]).")
			elif OperationSynapseManager.can_enter_chrono_rift():
				story_lines.append("• Operation Synapse: Dampener ready! Enter Basalt Chasm's Rift & silence %d/3 Spires." % OperationSynapseManager.get_severed_spires().size())
			else:
				story_lines.append("• Operation Synapse (Stage %d/4): Report to Basalt Haven Lab & log %d/10 unknown bio-forms." % [maxi(1, op_act), OperationSynapseManager.get_registered_swarm_count()])
	if SideStoryManager != null:
		var sp_st := SideStoryManager.get_step("sun_plume_covenant")
		if sp_st >= 4:
			story_lines.append("• The Sun-Plume Covenant (Cycad Spire): COMPLETE ✓ (Solar-Amber Ziggurat honored!)")
		elif sp_st >= 1:
			var sp_info := SideStoryManager.get_step_info("sun_plume_covenant", sp_st)
			story_lines.append("• The Sun-Plume Covenant (Stage %d/4): %s" % [sp_st, str(sp_info.get("objective", "Ascend Cycad Spire's Solar-Amber Ziggurat!"))])
		elif bool(GameState.get_flag("starter_chosen", false)):
			story_lines.append("• Cycad Spire Rumor: Speak with Sun-Chronicler Itzel on the sunlit northern terrace about an ancient sky temple.")

	var story_card := PanelContainer.new()
	story_card.name = "StoryChronicleCard"
	story_card.add_theme_stylebox_override("panel", _make_card_box(Color("#F4A236"), true))
	_list_box.add_child(story_card)
	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 2)
	story_card.add_child(svb)
	var shdr := Label.new()
	shdr.text = "CHRONICLE HORIZON — JOURNEY & RUMORS"
	_style_lbl(shdr, 6, Color("#FFF9E4"))
	svb.add_child(shdr)
	var sbody := Label.new()
	sbody.text = GameState.format_story_text("\n".join(story_lines)) if GameState != null else "\n".join(story_lines)
	sbody.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_lbl(sbody, 5, Color("#FFF4D6"))
	svb.add_child(sbody)

	# 2. Mysterious Pokémon-Style Field Rumors & Unexplained Sightings (NO spoilers, levels, or shiny odds!)
	var hints: PackedStringArray = PackedStringArray()
	if not GameState.sleeping_snorlax_resolved:
		hints.append("• ROUTE 1 EASTERN BRIDGE: Locals say a melody from the northwest Amber Shrine can stir the giant sleeper blocking the span...")
	if not GameState.red_gyarados_resolved:
		hints.append("• TIDEGLASS COVE LAGOON: Anglers whisper that the lagoon turns an eerie crimson when a furious shape breaks the surface.")
	if not GameState.alder_cottage_defeated:
		hints.append("• TIDEGLASS COVE SHORE: A quiet, unmarked beach cottage stands by the surf — rumors claim a famed traveler rests inside.")
	if not GameState.volo_sanctum_defeated and (GameState.is_prime_sovereign or bool(GameState.get_flag("epoch_council_cleared", false)) or trials >= 8):
		hints.append("• KINDLE MUSEUM EAST WING: A lone researcher has been gazing at the ancient myth plates, waiting for a trainer of rare resolve...")
	if not GameState.spiritomb_cairn_resolved:
		hints.append("• OBSIDIAN OSSUARY CAIRN: A hollow stone tower hums with distant voices. Some travelers spot an odd carved keystone in Caldera Flats.")
	if not GameState.shiny_haxorus_resolved:
		hints.append("• AMBER PRESERVE SANCTUARY: Rangers speak of a rare, dark-armored guardian said to dwell deep within the innermost clearing.")
	var regi_caught := RegiBrailleVault2D.count_caught_elemental_regis()
	if regi_caught < RegiBrailleVault2D.ELEMENTAL_REGI_ORDER.size():
		var regi_open := RegiBrailleVault2D.count_unsealed_elemental_regis()
		if bool(GameState.get_flag("regi_sealed_chamber_read", false)) or regi_open > 0:
			hints.append("• ANCIENT BRAILLE CAVES (%d/12 AWAKENED, %d UNSEALED): Sealed cliffside caves etched with raised dots lie tucked in the corners and cliff edges of the Kindle Isles. Revisit Basalt Haven's northern cliff stele to trace remaining whispers." % [regi_caught, regi_open])
		else:
			hints.append("• BASALT HAVEN NORTHERN CLIFFSIDE: Locals noticed an ancient moss-covered stone stele along the quiet northern cliff edge — its seven-dot markings point to hidden sealed caves across the region...")

	if not hints.is_empty():
		var tip_card := PanelContainer.new()
		tip_card.name = "HomageFieldHintsCard"
		tip_card.add_theme_stylebox_override("panel", _make_card_box(Color("#63E2FF").darkened(0.18), false))
		_list_box.add_child(tip_card)
		var hvb := VBoxContainer.new()
		hvb.add_theme_constant_override("separation", 2)
		tip_card.add_child(hvb)
		var hhdr := Label.new()
		hhdr.text = "FIELD LEADS & UNEXPLAINED RUMORS  (CHECK WORLD MAP [M])"
		_style_lbl(hhdr, 6, Color("#8CEEFF"))
		hvb.add_child(hhdr)
		var hbody := Label.new()
		hbody.text = "\n".join(hints)
		hbody.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_lbl(hbody, 5, Color("#D9F3FF"))
		hvb.add_child(hbody)


func _style_lbl(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.06, 0.04, 0.02, 0.90))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


func _make_btn(txt: String, is_crimson: bool = false) -> Button:
	var b := Button.new()
	b.text = txt
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if pixel_font != null:
		b.add_theme_font_override("font", pixel_font)
	b.add_theme_font_size_override("font_size", 6)
	if is_crimson:
		b.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 8.0, 3.0, 8.0, 3.0))
		b.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 3.0, 8.0, 3.0))
		b.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 3.0, 8.0, 3.0))
		b.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 3.0, 8.0, 3.0))
	else:
		_style_tab_btn(b, false, false)
	b.add_theme_color_override("font_color", Color("#F5EFE6"))
	b.add_theme_color_override("font_hover_color", Color("#FFE87A"))
	b.add_theme_color_override("font_focus_color", Color("#FFE87A"))
	return b


func _style_tab_btn(b: Button, is_selected: bool, highlight_ready: bool) -> void:
	if pixel_font != null:
		b.add_theme_font_override("font", pixel_font)
	b.add_theme_font_size_override("font_size", 6)
	var norm_key := "plaque_amber_selected" if is_selected else "plaque_slate_row"
	var hov_key := "plaque_amber_selected" if is_selected else "plaque_slate_hover"
	b.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox(norm_key, 7.0, 3.0, 7.0, 3.0))
	b.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox(hov_key, 7.0, 3.0, 7.0, 3.0))
	b.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox(hov_key, 7.0, 3.0, 7.0, 3.0))
	b.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 7.0, 3.0, 7.0, 3.0))
	b.add_theme_color_override("font_color", Color("#5EF2A8") if highlight_ready else (Color("#FFE87A") if is_selected else Color("#F5EFE6")))
	b.add_theme_color_override("font_hover_color", Color("#FFE87A"))
	b.add_theme_color_override("font_focus_color", Color("#FFE87A"))


func _make_card_box(border_col: Color, amber_frame: bool = false) -> StyleBoxTexture:
	if amber_frame:
		return MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 9.0, 6.0, 9.0, 7.0)
	return MesozoicUIStyle.make_recessed_tray_9slice(8, 7, border_col)
