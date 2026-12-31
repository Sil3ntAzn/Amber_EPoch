class_name AmberBoxTerminal
extends StaticBody2D

## Authentic Pokemon-Style PC Terminal (res://scripts/world/amber_box_terminal.gd).
## Features:
##  - Dynamic Pokemon PC title: "SOMEONE'S PC" until you obtain your starter / meet Prof. von Valencius,
##    then "VALENCIUS'S PC" (classic Pokemon Bill's / Lanette's / Amanita's PC touch!).
##  - Authentic vertical Pokemon PC Menu (Carved Aged-Bronze 9-slice, ZERO StyleBoxFlat):
##      1. MOVE CREATURES     (Organize, pick up, drag & swap across 16 Boxes & Party)
##      2. WITHDRAW CREATURE  (Pull stored creatures directly into your Party)
##      3. DEPOSIT CREATURE   (Store Party creatures directly into your active PC Box)
##      4. HALL OF FAME       (Browse Champion Hall of Epochs induction teams & playtimes)
##      5. PALEODEX EVAL      (Live Prof. von Valencius Paleodex rank evaluation)
##      6. LOG OFF            (Shut down terminal & restore movement)
##  - Full Keyboard (W/S/Up/Down, E/Enter, ESC), Gamepad (D-Pad, A, B), and Mouse support.

signal terminal_opened
signal terminal_closed

@export var terminal_name: String = "AMBERBOX TERMINAL"
@export var pixel_font: Font

var _active_popup: StorageBoxPopup = null
var _prompt_layer: CanvasLayer = null
var _sub_modal_layer: CanvasLayer = null
var _interacting_player: OverworldPlayer = null
var _menu_buttons: Array[Button] = []
var _menu_entries: Array[Dictionary] = []
var _menu_cursor: int = 0
var _caption_lbl: Label = null
var _hof_page: int = 0
var _boot_opened_msec: int = 0


func _ready() -> void:
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("amber_box_terminals"):
		add_to_group("amber_box_terminals")


func _exit_tree() -> void:
	if is_instance_valid(_active_popup):
		MesozoicUIStyle.pop_modal_overlay(_active_popup)
		_active_popup.queue_free()
		_active_popup = null
	if is_instance_valid(_sub_modal_layer):
		MesozoicUIStyle.pop_modal_overlay(_sub_modal_layer)
	if is_instance_valid(_prompt_layer):
		MesozoicUIStyle.pop_modal_overlay(_prompt_layer)
	MesozoicUIStyle.pop_modal_overlay(self)
	if is_instance_valid(_interacting_player):
		_interacting_player.set_movement_locked(false)
		_interacting_player = null


func get_pc_system_owner_title() -> String:
	var knows_prof := false
	if GameState != null:
		knows_prof = (
			not GameState.party.is_empty()
			or not GameState.player_starter_id.strip_edges().is_empty()
			or bool(GameState.get_flag("has_paleodex", false))
			or bool(GameState.get_flag("pokedex_obtained", false))
		)
	return "VALENCIUS'S PC" if knows_prof else "SOMEONE'S PC"


func interact(player: OverworldPlayer = null) -> void:
	if is_instance_valid(_active_popup) or is_instance_valid(_prompt_layer) or is_instance_valid(_sub_modal_layer):
		return
	_interacting_player = player
	if is_instance_valid(_interacting_player):
		_interacting_player.set_movement_locked(true)

	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		_launch_storage_popup("quick")
		return

	open_pc_boot_menu()


func open_pc_boot_menu() -> void:
	if is_instance_valid(_prompt_layer):
		MesozoicUIStyle.pop_modal_overlay(_prompt_layer)
		_prompt_layer.queue_free()
		_prompt_layer = null
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	if GameState != null:
		GameState.ensure_pc_box_layout()
	if AudioManager != null:
		AudioManager.play_world_sfx("pc_boot")

	var player_name: String = GameState.trainer_name.strip_edges().to_upper() if (GameState != null and not GameState.trainer_name.strip_edges().is_empty()) else "SCOUT"
	var owner_pc: String = get_pc_system_owner_title()
	var stored_cnt: int = GameState.storage_box.size() if GameState != null else 0
	var hof_cnt: int = GameState.hall_of_epochs_records.size() if GameState != null else 0
	var dex_stats: Dictionary = _count_paleodex_stats()
	var caught_cnt: int = int(dex_stats.get("caught", 0))

	_menu_entries = [
		{
			"id": "move",
			"label": "MOVE CREATURES",
			"tag": "%d IN PC" % stored_cnt,
			"caption": "%s — Organize, pick up, drag & move creatures across 16 PC Boxes and your Party!" % owner_pc,
		},
		{
			"id": "withdraw",
			"label": "WITHDRAW CREATURE",
			"tag": "PARTY %d/6" % (GameState.party.size() if GameState != null else 0),
			"caption": "Move a creature stored in any PC Box directly into your active Party.",
		},
		{
			"id": "deposit",
			"label": "DEPOSIT CREATURE",
			"tag": GameState.get_pc_box_name(GameState.pc_active_box) if GameState != null else "BOX 1",
			"caption": "Deposit a creature from your Party into your active PC Box.",
		},
		{
			"id": "hall_of_fame",
			"label": "HALL OF FAME",
			"tag": "%d ENTRY" % hof_cnt if hof_cnt == 1 else "%d ENTRIES" % hof_cnt,
			"caption": "%s's PC — View your inducted Champion Hall of Epochs teams & records." % player_name,
		},
		{
			"id": "paleodex_eval",
			"label": "PALEODEX EVAL",
			"tag": "%d CAUGHT" % caught_cnt,
			"caption": "Connect to Prof. von Valencius's Lab for a live Paleodex completion evaluation.",
		},
		{
			"id": "log_off",
			"label": "LOG OFF",
			"tag": "[ESC]",
			"caption": "Shut down the PC Terminal and return to the room.",
		},
	]
	_menu_cursor = 0
	_boot_opened_msec = Time.get_ticks_msec()

	_prompt_layer = CanvasLayer.new()
	_prompt_layer.name = "PokemonPCBootMenuLayer"
	_prompt_layer.layer = 82
	add_child(_prompt_layer)

	var root := Control.new()
	root.name = "PokemonPCBootRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	MesozoicUIStyle.apply_theme(root)
	_prompt_layer.add_child(root)
	MesozoicUIStyle.attach_modal_scrim(root, _prompt_layer, 0.56)

	# Left/Top Vertical Pokemon PC Menu Box (Carved Aged-Bronze 9-slice, ZERO StyleBoxFlat!)
	var menu_card := PanelContainer.new()
	menu_card.name = "PokemonPCMenuCard"
	menu_card.position = Vector2(16.0, 14.0)
	menu_card.size = Vector2(212.0, 152.0)
	menu_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	menu_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	root.add_child(menu_card)

	var mvb := VBoxContainer.new()
	mvb.add_theme_constant_override("separation", 3)
	menu_card.add_child(mvb)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 4)
	mvb.add_child(hdr_row)

	var orb_ic := TextureRect.new()
	orb_ic.texture = MesozoicUIStyle.make_amber_spark4_icon(9)
	orb_ic.custom_minimum_size = Vector2(9.0, 9.0)
	orb_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	orb_ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	orb_ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr_row.add_child(orb_ic)

	var hdr_lbl := Label.new()
	hdr_lbl.name = "PCOwnerTitleLabel"
	hdr_lbl.text = "%s · AMBERBOX LINK" % owner_pc
	hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_lbl.clip_text = true
	_style_lbl(hdr_lbl, 6, Color("#FFE28A"))
	hdr_row.add_child(hdr_lbl)

	_menu_buttons.clear()
	for i in range(_menu_entries.size()):
		var entry: Dictionary = _menu_entries[i]
		var btn := _make_pc_menu_row_btn(str(entry["label"]), str(entry["tag"]))
		btn.name = "PCMenuBtn_%s" % str(entry["id"])
		var cap_i := i
		btn.mouse_entered.connect(func() -> void:
			_menu_cursor = cap_i
			_refresh_pc_menu_selection()
		)
		btn.pressed.connect(func() -> void:
			_menu_cursor = cap_i
			_activate_pc_menu_option(str(entry["id"]))
		)
		mvb.add_child(btn)
		_menu_buttons.append(btn)

	# Right-Side Compact AMBERBOX LINK Status & Live Active Box Monitor Plaque
	var status_card := PanelContainer.new()
	status_card.name = "PokemonPCStatusCard"
	status_card.position = Vector2(234.0, 14.0)
	status_card.size = Vector2(134.0, 152.0)
	status_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	status_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9.0, 8.0, 9.0, 8.0))
	root.add_child(status_card)

	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 3)
	status_card.add_child(svb)

	var sys_hdr_row := HBoxContainer.new()
	sys_hdr_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sys_hdr_row.add_theme_constant_override("separation", 3)
	svb.add_child(sys_hdr_row)

	var sys_spark := TextureRect.new()
	sys_spark.texture = MesozoicUIStyle.make_amber_spark4_icon(7)
	sys_spark.custom_minimum_size = Vector2(7.0, 7.0)
	sys_spark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sys_spark.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	sys_spark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sys_hdr_row.add_child(sys_spark)

	var sys_hdr := Label.new()
	sys_hdr.text = "AMBERBOX LINK"
	sys_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_lbl(sys_hdr, 6, Color("#FFE28A"))
	sys_hdr_row.add_child(sys_hdr)

	var active_box_idx: int = clampi(GameState.pc_active_box, 0, GameState.PC_BOX_COUNT - 1) if GameState != null else 0
	var active_box_wp: int = GameState.get_pc_box_wallpaper(active_box_idx) if GameState != null else 0
	var active_box_name: String = GameState.get_pc_box_name(active_box_idx) if GameState != null else "BOX 1"
	var active_box_cnt: int = GameState.get_pc_box_count(active_box_idx) if GameState != null else 0

	# Live Miniature Active Box Monitor (Real pixel-art biome wallpaper + 6x5 occupied slot radar pips!)
	var mon_frame := PanelContainer.new()
	mon_frame.name = "ActiveBoxLiveMonitor"
	mon_frame.custom_minimum_size = Vector2(0.0, 52.0)
	mon_frame.clip_contents = true
	mon_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mon_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 3.0, 3.0, 3.0, 3.0))
	svb.add_child(mon_frame)

	var mon_inner := Control.new()
	mon_inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	mon_inner.clip_contents = true
	mon_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mon_frame.add_child(mon_inner)

	var mon_bg := TextureRect.new()
	mon_bg.name = "ActiveBoxMonitorWallpaper"
	mon_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	mon_bg.texture = StorageBoxPopup.get_wallpaper_texture(active_box_wp)
	mon_bg.clip_contents = true
	mon_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mon_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mon_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mon_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mon_inner.add_child(mon_bg)

	var slot_states: Array[int] = []
	for sl_i in range(30):
		var m_sl := GameState.get_pc_slot_creature(active_box_idx, sl_i) if GameState != null else {}
		if m_sl.is_empty():
			slot_states.append(0)
		elif bool(m_sl.get("is_shiny", false)):
			slot_states.append(2)
		else:
			slot_states.append(1)

	var dots_ov := _ActiveBoxMonitorOverlay.new()
	dots_ov.name = "ActiveBoxSlotDots"
	dots_ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	dots_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dots_ov.slot_states = slot_states
	mon_inner.add_child(dots_ov)

	var mon_cap := Label.new()
	mon_cap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	mon_cap.offset_top = -10.0
	mon_cap.offset_bottom = -1.0
	mon_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mon_cap.text = "%s (%d/30)" % [active_box_name.to_upper().left(11), active_box_cnt]
	mon_cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_lbl(mon_cap, 4, Color("#FFF4D4"))
	mon_inner.add_child(mon_cap)

	var stat_lines: Array[String] = [
		"LINK:   %s" % player_name.left(10),
		"STORED: %d / %d" % [stored_cnt, GameState.PC_BOX_COUNT * GameState.PC_BOX_SLOTS if GameState != null else 480],
		"PARTY:  %d / 6" % (GameState.party.size() if GameState != null else 0),
		"HOF:    %d RECORD(S)" % hof_cnt,
	]
	for sl_txt in stat_lines:
		var sl_box := PanelContainer.new()
		sl_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sl_box.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 2.0, 5.0, 2.0))
		var sl := Label.new()
		sl.text = sl_txt
		sl.clip_text = true
		_style_lbl(sl, 5, Color("#EFE6D2"))
		sl_box.add_child(sl)
		svb.add_child(sl_box)

	# Bottom Carved-Bronze Paleo-Link Caption Box
	var cap_panel := PanelContainer.new()
	cap_panel.name = "PokemonPCCaptionBox"
	cap_panel.position = Vector2(16.0, 172.0)
	cap_panel.size = Vector2(352.0, 56.0)
	cap_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cap_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 11.0, 8.0, 11.0, 8.0))
	root.add_child(cap_panel)

	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 3)
	cap_panel.add_child(cvb)

	var c_hdr := Label.new()
	c_hdr.text = "AMBERBOX PALEO-LINK ONLINE — SELECT A MODULE:"
	_style_lbl(c_hdr, 5, Color("#FFD26A"))
	cvb.add_child(c_hdr)

	_caption_lbl = Label.new()
	_caption_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_lbl(_caption_lbl, 5, Color("#F6EFE2"))
	cvb.add_child(_caption_lbl)

	var hint_lbl := Label.new()
	hint_lbl.text = "[W/S] SELECT   [E/ENTER] ACCESS   [ESC] LOG OFF"
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_lbl(hint_lbl, 4, Color("#C6BA9E"))
	cvb.add_child(hint_lbl)

	_refresh_pc_menu_selection()
	terminal_opened.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_active_popup):
		return
	if is_instance_valid(_sub_modal_layer):
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_close_sub_modal()
			return
		if event is InputEventKey:
			var sk := event as InputEventKey
			if sk.pressed and not sk.echo:
				if sk.keycode in [KEY_ESCAPE, KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
					get_viewport().set_input_as_handled()
					_close_sub_modal()
					return
				elif sk.keycode in [KEY_A, KEY_LEFT, KEY_Q]:
					get_viewport().set_input_as_handled()
					_step_hof_page(-1)
					return
				elif sk.keycode in [KEY_D, KEY_RIGHT]:
					get_viewport().set_input_as_handled()
					_step_hof_page(1)
					return
		elif event is InputEventJoypadButton:
			var sjb := event as InputEventJoypadButton
			if sjb.pressed:
				if sjb.button_index in [JOY_BUTTON_B, JOY_BUTTON_A]:
					get_viewport().set_input_as_handled()
					_close_sub_modal()
					return
				elif sjb.button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER]:
					get_viewport().set_input_as_handled()
					_step_hof_page(-1)
					return
				elif sjb.button_index in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER]:
					get_viewport().set_input_as_handled()
					_step_hof_page(1)
					return
		return

	if not is_instance_valid(_prompt_layer):
		return
	if Time.get_ticks_msec() - _boot_opened_msec < 110:
		return

	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		log_off_pc()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.keycode:
				KEY_W, KEY_UP:
					get_viewport().set_input_as_handled()
					_menu_cursor = posmod(_menu_cursor - 1, _menu_entries.size())
					if AudioManager != null:
						AudioManager.play_sfx("ui_cursor", 0.02, -5.0)
					_refresh_pc_menu_selection()
				KEY_S, KEY_DOWN:
					get_viewport().set_input_as_handled()
					_menu_cursor = posmod(_menu_cursor + 1, _menu_entries.size())
					if AudioManager != null:
						AudioManager.play_sfx("ui_cursor", 0.02, -5.0)
					_refresh_pc_menu_selection()
				KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					get_viewport().set_input_as_handled()
					if _menu_cursor >= 0 and _menu_cursor < _menu_entries.size():
						_activate_pc_menu_option(str(_menu_entries[_menu_cursor]["id"]))
				KEY_ESCAPE:
					get_viewport().set_input_as_handled()
					log_off_pc()
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			match jb.button_index:
				JOY_BUTTON_DPAD_UP:
					get_viewport().set_input_as_handled()
					_menu_cursor = posmod(_menu_cursor - 1, _menu_entries.size())
					_refresh_pc_menu_selection()
				JOY_BUTTON_DPAD_DOWN:
					get_viewport().set_input_as_handled()
					_menu_cursor = posmod(_menu_cursor + 1, _menu_entries.size())
					_refresh_pc_menu_selection()
				JOY_BUTTON_A:
					get_viewport().set_input_as_handled()
					if _menu_cursor >= 0 and _menu_cursor < _menu_entries.size():
						_activate_pc_menu_option(str(_menu_entries[_menu_cursor]["id"]))
				JOY_BUTTON_B:
					get_viewport().set_input_as_handled()
					log_off_pc()


func _refresh_pc_menu_selection() -> void:
	for i in range(_menu_buttons.size()):
		var b := _menu_buttons[i]
		if not is_instance_valid(b):
			continue
		var sel := (i == _menu_cursor)
		var entry: Dictionary = _menu_entries[i]
		var stem := "plaque_amber_selected" if sel else "plaque_slate_row"
		b.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox(stem, 6.0, 2.0, 6.0, 2.0))
		b.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 2.0, 6.0, 2.0))
		b.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 2.0, 6.0, 2.0))
		var arr_ico := b.get_node_or_null("RowHB/RowCursorArrow") as TextureRect
		var left_lbl := b.get_node_or_null("RowHB/RowLabel") as Label
		var right_lbl := b.get_node_or_null("RowHB/RowTag") as Label
		if is_instance_valid(arr_ico):
			arr_ico.modulate.a = 1.0 if sel else 0.0
		if is_instance_valid(left_lbl):
			left_lbl.text = str(entry["label"])
			left_lbl.add_theme_color_override("font_color", Color("#FFF8DC") if sel else Color("#EAE2D0"))
		if is_instance_valid(right_lbl):
			right_lbl.add_theme_color_override("font_color", Color("#FFE278") if sel else Color("#A8B4C4"))
	if is_instance_valid(_caption_lbl) and _menu_cursor >= 0 and _menu_cursor < _menu_entries.size():
		_caption_lbl.text = str(_menu_entries[_menu_cursor]["caption"])


func _activate_pc_menu_option(opt_id: String) -> void:
	match opt_id:
		"move":
			_open_box_from_menu("quick")
		"withdraw":
			_open_box_from_menu("withdraw")
		"deposit":
			_open_box_from_menu("deposit")
		"hall_of_fame":
			_open_hall_of_fame_viewer()
		"paleodex_eval":
			_open_paleodex_eval_modal()
		_:
			log_off_pc()


func _open_box_from_menu(box_mode: String) -> void:
	if is_instance_valid(_prompt_layer):
		_prompt_layer.visible = false
	_launch_storage_popup(box_mode, true)


func log_off_pc() -> void:
	if AudioManager != null:
		AudioManager.play_ui_sfx("cancel")
	if is_instance_valid(_active_popup):
		MesozoicUIStyle.pop_modal_overlay(_active_popup)
		_active_popup.queue_free()
		_active_popup = null
	_close_sub_modal()
	if is_instance_valid(_prompt_layer):
		MesozoicUIStyle.pop_modal_overlay(_prompt_layer)
		_prompt_layer.queue_free()
		_prompt_layer = null
	MesozoicUIStyle.pop_modal_overlay(self)
	_on_popup_closed()


func _close_sub_modal() -> void:
	if is_instance_valid(_sub_modal_layer):
		MesozoicUIStyle.pop_modal_overlay(_sub_modal_layer)
		_sub_modal_layer.queue_free()
		_sub_modal_layer = null


func _step_hof_page(delta: int) -> void:
	if GameState == null or GameState.hall_of_epochs_records.size() <= 1:
		return
	if not is_instance_valid(_sub_modal_layer) or _sub_modal_layer.name != "PCHallOfFameLayer":
		return
	_hof_page = posmod(_hof_page + delta, GameState.hall_of_epochs_records.size())
	_open_hall_of_fame_viewer(false)


func _open_hall_of_fame_viewer(reset_page: bool = true) -> void:
	_close_sub_modal()
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
	var records: Array[Dictionary] = GameState.hall_of_epochs_records if GameState != null else []
	if reset_page:
		_hof_page = maxi(0, records.size() - 1)
	_sub_modal_layer = CanvasLayer.new()
	_sub_modal_layer.name = "PCHallOfFameLayer"
	_sub_modal_layer.layer = 88
	add_child(_sub_modal_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	MesozoicUIStyle.apply_theme(root)
	_sub_modal_layer.add_child(root)
	MesozoicUIStyle.attach_modal_scrim(root, _sub_modal_layer, 0.72)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(316.0, 166.0)
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 12.0, 9.0, 12.0, 9.0))
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = "HALL OF FAME — CHAMPION ARCHIVE"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_lbl(hdr, 7, Color("#FFE47C"))
	vb.add_child(hdr)

	if records.is_empty():
		var emp := Label.new()
		emp.text = "No Hall of Fame inductions recorded yet!\nDefeat the Epoch Citadel League & Champion to record your squad in the Hall of Epochs."
		emp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		emp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		emp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		emp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_style_lbl(emp, 6, Color("#DDD4C2"))
		vb.add_child(emp)
	else:
		var idx := clampi(_hof_page, 0, records.size() - 1)
		var rec: Dictionary = records[idx]
		var pt_str := GameState.format_playtime(float(rec.get("playtime_seconds", 0.0)))
		var mode_tag := "  ·  EXTINCTION" if bool(rec.get("is_extinction_mode", false)) else ""
		var sub := Label.new()
		sub.text = "INDUCTION #%d OF %d   |   PLAYTIME: %s%s" % [idx + 1, records.size(), pt_str, mode_tag]
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_lbl(sub, 5, Color("#7CE8FF"))
		vb.add_child(sub)

		var grid := GridContainer.new()
		grid.columns = 3
		grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 5)
		vb.add_child(grid)

		var snap: Array = rec.get("party_snapshot", []) as Array
		for si in range(6):
			var slot := PanelContainer.new()
			slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
			slot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			slot.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 3.0, 5.0, 3.0))
			grid.add_child(slot)
			if si < snap.size() and snap[si] is Dictionary:
				var m: Dictionary = snap[si] as Dictionary
				var hb := HBoxContainer.new()
				hb.add_theme_constant_override("separation", 4)
				slot.add_child(hb)
				var spr := TextureRect.new()
				spr.custom_minimum_size = Vector2(24.0, 24.0)
				spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				FusionSpriteBuilder.apply_creature_icon(spr, m)
				hb.add_child(spr)
				var col := VBoxContainer.new()
				col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				col.add_theme_constant_override("separation", 1)
				hb.add_child(col)
				var nl := Label.new()
				nl.text = str(m.get("display_name", str(m.get("species_id", "???")).capitalize())).left(11)
				nl.clip_text = true
				_style_lbl(nl, 5, Color("#FFF6E0"))
				col.add_child(nl)
				var lv_row := HBoxContainer.new()
				lv_row.add_theme_constant_override("separation", 3)
				col.add_child(lv_row)
				var ll := Label.new()
				ll.text = "Lv.%d" % maxi(1, int(m.get("level", 1)))
				_style_lbl(ll, 4, Color("#FFD26A"))
				lv_row.add_child(ll)
				if bool(m.get("is_shiny", false)):
					var h_star := TextureRect.new()
					h_star.texture = StorageBoxPopup._get_mini_shiny_sparkle_tex()
					h_star.custom_minimum_size = Vector2(6.0, 6.0)
					h_star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
					h_star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					h_star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					h_star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
					lv_row.add_child(h_star)

	var ftr := Label.new()
	ftr.text = ("[A/D] PREV/NEXT   " if records.size() > 1 else "") + "[E / ESC] BACK TO PC MENU"
	ftr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_lbl(ftr, 4, Color("#D6C6A4"))
	vb.add_child(ftr)


func _count_paleodex_stats() -> Dictionary:
	var seen := 0
	var caught := 0
	if GameState != null:
		for raw_entry in GameState.paleodex.values():
			if raw_entry is Dictionary:
				var e: Dictionary = raw_entry as Dictionary
				if bool(e.get("caught", false)):
					caught += 1
					seen += 1
				elif bool(e.get("seen", false)):
					seen += 1
	return { "seen": seen, "caught": caught }


func _open_paleodex_eval_modal() -> void:
	_close_sub_modal()
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
	var dex_stats: Dictionary = _count_paleodex_stats()
	var caught: int = int(dex_stats.get("caught", 0))
	var seen: int = int(dex_stats.get("seen", 0))
	var total: int = PaleodexDB.get_total_species_count()
	var rating := ""
	if caught >= total and total > 0:
		rating = "UNBELIEVABLE! A 100% COMPLETE PALEODEX! You are a true Paleo-Master of the Amber Epoch — visit Archivist Basil in Kindle Museum if you haven't claimed your Shiny Charm!"
	elif caught >= 120:
		rating = "Astounding field archive! You've catalogued rare apexes and legends from across eras. Keep hunting shrines and Chrono-Rifts!"
	elif caught >= 60:
		rating = "Marvelous progress! Your Paleodex is brimming with prehistoric and fused species. Try exploring Hidden Grottos and revivals!"
	elif caught >= 20:
		rating = "Promising start, scout! Keep catching new species in tall grass, caves, and fishing spots to fill out your Paleodex!"
	else:
		rating = "Your journey has only just begun! Toss Poké Balls at wild creatures across Route 1 and beyond to expand your Paleodex!"

	_sub_modal_layer = CanvasLayer.new()
	_sub_modal_layer.name = "PCPaleodexEvalLayer"
	_sub_modal_layer.layer = 88
	add_child(_sub_modal_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	MesozoicUIStyle.apply_theme(root)
	_sub_modal_layer.add_child(root)
	MesozoicUIStyle.attach_modal_scrim(root, _sub_modal_layer, 0.72)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(292.0, 128.0)
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 12.0, 9.0, 12.0, 9.0))
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = "PROF. VON VALENCIUS — PALEODEX EVALUATION"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_lbl(hdr, 6, Color("#FFE47C"))
	vb.add_child(hdr)

	var counts := Label.new()
	counts.text = "SEEN: %d   ·   CAUGHT: %d / %d" % [seen, caught, total]
	counts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_lbl(counts, 6, Color("#7AE8FF"))
	vb.add_child(counts)

	var body_row := HBoxContainer.new()
	body_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_row.add_theme_constant_override("separation", 8)
	vb.add_child(body_row)

	var prof_tex := BW2CharacterSprite.load_portrait("valencius")
	if prof_tex != null:
		var por_bezel := PanelContainer.new()
		por_bezel.name = "ValenciusPortraitBezel"
		por_bezel.custom_minimum_size = Vector2(46.0, 46.0)
		por_bezel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		por_bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		por_bezel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_bronze", 4.0, 4.0, 4.0, 4.0))
		body_row.add_child(por_bezel)
		var por_tr := TextureRect.new()
		por_tr.texture = prof_tex
		por_tr.custom_minimum_size = Vector2(38.0, 38.0)
		por_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		por_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		por_tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		por_bezel.add_child(por_tr)

	var body := Label.new()
	body.text = rating
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_lbl(body, 5, Color("#F6EFE2"))
	body_row.add_child(body)

	var ftr := Label.new()
	ftr.text = "[E / ESC] BACK TO PC MENU"
	ftr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_lbl(ftr, 4, Color("#D6C6A4"))
	vb.add_child(ftr)


func _make_pc_menu_row_btn(label_txt: String, tag_txt: String) -> Button:
	var b := Button.new()
	b.text = ""
	b.custom_minimum_size = Vector2(0.0, 18.0)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 6.0, 2.0, 6.0, 2.0))
	b.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 2.0, 6.0, 2.0))
	b.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 2.0, 6.0, 2.0))
	b.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 2.0, 6.0, 2.0))

	var hb := HBoxContainer.new()
	hb.name = "RowHB"
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 8.0
	hb.offset_right = -8.0
	hb.add_theme_constant_override("separation", 4)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(hb)

	var arr := TextureRect.new()
	arr.name = "RowCursorArrow"
	arr.texture = MesozoicUIStyle.make_pixel_arrow_icon(7)
	arr.custom_minimum_size = Vector2(7.0, 7.0)
	arr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	arr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arr.modulate.a = 0.0
	hb.add_child(arr)

	var ll := Label.new()
	ll.name = "RowLabel"
	ll.text = label_txt
	ll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ll.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_lbl(ll, 6, Color("#EAE2D0"))
	hb.add_child(ll)

	var rl := Label.new()
	rl.name = "RowTag"
	rl.text = tag_txt
	rl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_lbl(rl, 4, Color("#A8B4C4"))
	hb.add_child(rl)
	return b


func _style_lbl(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color("#08090D"))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


func _launch_storage_popup(initial_mode: String = "quick", return_to_boot_menu: bool = false) -> void:
	if is_instance_valid(_active_popup):
		MesozoicUIStyle.pop_modal_overlay(_active_popup)
		_active_popup.queue_free()
		_active_popup = null
	BattleSFX.play_cue("confirm", self)
	var popup := StorageBoxPopup.new()
	popup.pixel_font = pixel_font
	popup.initial_mode = initial_mode
	if return_to_boot_menu:
		popup.closed.connect(_on_storage_popup_return_to_pc)
	else:
		popup.closed.connect(_on_popup_closed)
	_active_popup = popup
	add_child(popup)
	if not return_to_boot_menu:
		terminal_opened.emit()


func _on_storage_popup_return_to_pc() -> void:
	_active_popup = null
	if is_instance_valid(_prompt_layer):
		# Refresh live stored / party counts when returning to the Pokemon PC Menu!
		open_pc_boot_menu()
	else:
		_on_popup_closed()


func _on_popup_closed() -> void:
	_active_popup = null
	if is_instance_valid(_interacting_player):
		_interacting_player.set_movement_locked(false)
		_interacting_player = null
	terminal_closed.emit()


func deposit_to_box(party_index: int, auto_save: bool = true) -> bool:
	return GameState.deposit_to_box(party_index, auto_save)


func withdraw_from_box(box_index: int, auto_save: bool = true) -> bool:
	return GameState.withdraw_from_box(box_index, auto_save)


func swap_party_and_box(party_index: int, box_index: int, auto_save: bool = true) -> bool:
	return GameState.swap_party_and_box(party_index, box_index, auto_save)


class _ActiveBoxMonitorOverlay extends Control:
	## Draws a crisp 6x5 pixel-art occupancy radar over the active Box's biome wallpaper on the PC Boot Menu.
	var slot_states: Array[int] = [] # 0 = empty, 1 = occupied, 2 = shiny

	func _draw() -> void:
		# Bottom caption shadow band so Box Name / Count pops sharply against any wallpaper
		draw_rect(Rect2(0.0, size.y - 11.0, size.x, 11.0), Color(0.05, 0.05, 0.08, 0.76))
		# Crisp aged-bronze corner targeting ticks inside the monitor glass
		var tc := Color("#FFE28A")
		draw_rect(Rect2(1.0, 1.0, 4.0, 1.0), tc)
		draw_rect(Rect2(1.0, 1.0, 1.0, 4.0), tc)
		draw_rect(Rect2(size.x - 5.0, 1.0, 4.0, 1.0), tc)
		draw_rect(Rect2(size.x - 2.0, 1.0, 1.0, 4.0), tc)

		# 6x5 active-box occupancy radar pips centered in upper monitor area
		var cols := 6
		var rows := 5
		var cell_w := 14.0
		var cell_h := 6.0
		var grid_w := float(cols - 1) * cell_w + 5.0
		var grid_h := float(rows - 1) * cell_h + 4.0
		var ox := floorf((size.x - grid_w) * 0.5)
		var oy := floorf(((size.y - 11.0) - grid_h) * 0.5) + 1.0
		for r in range(rows):
			for c in range(cols):
				var idx := r * cols + c
				var st := slot_states[idx] if idx < slot_states.size() else 0
				var px := ox + float(c) * cell_w
				var py := oy + float(r) * cell_h
				if st == 2:
					# Shiny occupant: bright golden-cyan halo dot
					draw_rect(Rect2(px - 1.0, py - 1.0, 7.0, 6.0), Color(0.05, 0.05, 0.08, 0.72))
					draw_rect(Rect2(px, py, 5.0, 4.0), Color("#6CE6FF"))
					draw_rect(Rect2(px + 1.0, py + 1.0, 3.0, 2.0), Color("#FFFCE0"))
				elif st == 1:
					# Occupied slot: glowing amber crystal pip
					draw_rect(Rect2(px - 1.0, py - 1.0, 7.0, 6.0), Color(0.05, 0.05, 0.08, 0.72))
					draw_rect(Rect2(px, py, 5.0, 4.0), Color("#E89A28"))
					draw_rect(Rect2(px + 1.0, py + 1.0, 3.0, 2.0), Color("#FFF2A8"))
				else:
					# Empty slot: subtle recessed dot
					draw_rect(Rect2(px + 1.0, py + 1.0, 3.0, 2.0), Color(0.08, 0.09, 0.13, 0.58))
