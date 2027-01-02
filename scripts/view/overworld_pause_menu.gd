class_name OverworldPauseMenu
extends CanvasLayer

## Modern Pokémon BW2/SV × Octopath Traveler HD-2D Split Pause Menu.
##  - Translucent Obsidian (#14161D @ 0.90) & Hammered-Gold (#C89B4B) styling (zero rainbow neon)
##  - Live HD-2D world stays clearly visible through a soft dark vignette center window
##  - Left Column: Compact 6-Slot Party Strip with animated HP bars, thin EXP bars, Status/Held badges,
##    empty amber-hex slots, and a tactile Quick-Action Popover (Summary, Swap, Give/Take Item, Heal)
##  - Right Column: Trainer Header Strip (Name, Credits, Dex, 8 Emblem icons) + 8 Primary Drawer Buttons
##  - Automatically hides overworld ControlHintRibbon & FieldGearHUD pills while open, replacing them
##    with an integrated menu footer bar.

signal opened
signal closed
signal title_menu_requested(saved_before_exit: bool)
signal save_slot_loaded(slot_index: int, target_scene: String)

@export var toggle_action: String = "ui_cancel"
@export var pixel_font: Font
@export var perform_scene_transitions: bool = true

var _is_open: bool = false
var _mint_popup: MintItemPopup = null
var _vitamin_popup: VitaminItemPopup = null
var _move_reminder_popup: MoveReminderPopup = null
var _paleodex_popup: PaleodexPopup = null
var _battle_manual_popup: BattleManualPopup = null
var _world_map_popup: CanvasLayer = null
var _summary_popup: CreatureSummaryPopup = null
var _bag_popup: BagPopup = null
var _shop_popup: TradingPostShopPopup = null
var _research_popup: ResearchBoardPopup = null
var _mission_log_popup: MissionLogUI = null
var _medals_popup: EpochMedalsPopup = null
var _settings_popup: OptionsMenu = null
var _camp_popup: CampBondingUI = null
var _save_slots_popup: SaveSlotsModal = null
var _aspect_forge_popup: AspectAttunementModal = null
var _portable_box_popup: AmberBoxUI = null
var _trainer_card_layer: CanvasLayer = null
var _title_confirm_layer: CanvasLayer = null
var _dev_console: DevDebugConsole = null
var _qol_telemetry_lbl: Label = null

var _root_control: Control = null
var _vignette_rect: TextureRect = null
var _left_strip_panel: PanelContainer = null
var _right_drawer_panel: PanelContainer = null
var _footer_panel: PanelContainer = null
var _party_list: VBoxContainer = null
var _party_count_lbl: Label = null
var _trainer_name_lbl: Label = null
var _wallet_label: Label = null
var _dex_label: Label = null
var _emblem_row: HBoxContainer = null
var _footer_status_lbl: Label = null

var _drawer_buttons: Array[Button] = []
var _drawer_arrows: Array[Control] = []
var _drawer_labels: Array[Label] = []
var _party_card_buttons: Array[Button] = []
var _missions_alert_lbl: Label = null
var _left_basalt_frame: Control = null
var _right_basalt_frame: Control = null

var _popover_panel: PanelContainer = null
var _popover_party_idx: int = -1
var _swap_source_idx: int = -1
var _item_move_source_idx: int = -1
var _slide_tween: Tween = null


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	_build_ui()
	_root_control.visible = false

	if not GameState.party_healed.is_connected(_refresh_party):
		GameState.party_healed.connect(_refresh_party)
	if not GameState.party_leveled_up.is_connected(_on_party_leveled_up):
		GameState.party_leveled_up.connect(_on_party_leveled_up)
	if not GameState.party_evolved.is_connected(_on_party_evolved):
		GameState.party_evolved.connect(_on_party_evolved)
	if not GameState.party_changed.is_connected(_refresh_party):
		GameState.party_changed.connect(_refresh_party)
	if not GameState.wallet_changed.is_connected(_on_wallet_changed):
		GameState.wallet_changed.connect(_on_wallet_changed)
	if not GameState.paleodex_updated.is_connected(_on_paleodex_updated):
		GameState.paleodex_updated.connect(_on_paleodex_updated)
	if not GameState.party_evs_changed.is_connected(_on_party_evs_changed):
		GameState.party_evs_changed.connect(_on_party_evs_changed)
	if not GameState.field_gear_unlocked.is_connected(_on_field_gear_unlocked):
		GameState.field_gear_unlocked.connect(_on_field_gear_unlocked)

	_refresh_header()
	_refresh_party()
	if OS.is_debug_build() and not is_instance_valid(_dev_console):
		_dev_console = DevDebugConsole.new()
		_dev_console.name = "DevDebugConsole"
		_dev_console.pixel_font = pixel_font
		add_child(_dev_console)


func _exit_tree() -> void:
	if GameState.party_healed.is_connected(_refresh_party):
		GameState.party_healed.disconnect(_refresh_party)
	if GameState.party_leveled_up.is_connected(_on_party_leveled_up):
		GameState.party_leveled_up.disconnect(_on_party_leveled_up)
	if GameState.party_evolved.is_connected(_on_party_evolved):
		GameState.party_evolved.disconnect(_on_party_evolved)
	if GameState.party_changed.is_connected(_refresh_party):
		GameState.party_changed.disconnect(_refresh_party)
	if GameState.wallet_changed.is_connected(_on_wallet_changed):
		GameState.wallet_changed.disconnect(_on_wallet_changed)
	if GameState.paleodex_updated.is_connected(_on_paleodex_updated):
		GameState.paleodex_updated.disconnect(_on_paleodex_updated)
	if GameState.party_evs_changed.is_connected(_on_party_evs_changed):
		GameState.party_evs_changed.disconnect(_on_party_evs_changed)
	if GameState.field_gear_unlocked.is_connected(_on_field_gear_unlocked):
		GameState.field_gear_unlocked.disconnect(_on_field_gear_unlocked)
	if _is_open:
		_is_open = false
		if GameState != null:
			GameState.set_pause_menu_open(false)
		if get_tree() != null:
			get_tree().paused = false


func is_menu_open() -> bool:
	return _is_open


func _has_blocking_subpopup() -> bool:
	return (
		is_instance_valid(_mint_popup)
		or is_instance_valid(_vitamin_popup)
		or is_instance_valid(_move_reminder_popup)
		or is_instance_valid(_paleodex_popup)
		or is_instance_valid(_battle_manual_popup)
		or is_instance_valid(_world_map_popup)
		or is_instance_valid(_summary_popup)
		or is_instance_valid(_bag_popup)
		or is_instance_valid(_shop_popup)
		or is_instance_valid(_research_popup)
		or is_instance_valid(_mission_log_popup)
		or is_instance_valid(_medals_popup)
		or is_instance_valid(_settings_popup)
		or is_instance_valid(_camp_popup)
		or is_instance_valid(_save_slots_popup)
		or is_instance_valid(_aspect_forge_popup)
		or is_instance_valid(_portable_box_popup)
		or is_instance_valid(_trainer_card_layer)
		or is_instance_valid(_title_confirm_layer)
		or TownNoticeBoard.is_any_open()
		or (BugReporter != null and BugReporter.is_open())
		or ((not _is_open) and MesozoicUIStyle != null and MesozoicUIStyle.get_active_modal_count() > 0)
	)


func _input(event: InputEvent) -> void:
	if not _is_open or _has_blocking_subpopup():
		return
	if is_instance_valid(_dev_console) and _dev_console.is_open:
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_TAB:
			# Intercept [TAB] before Godot's built-in ui_focus_next consumes it so [TAB] cleanly switches columns!
			get_viewport().set_input_as_handled()
			_toggle_column_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _has_blocking_subpopup():
		if is_instance_valid(_title_confirm_layer) and event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_close_title_confirm()
		elif is_instance_valid(_trainer_card_layer) and event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_close_trainer_card()
		return
	if is_instance_valid(_dev_console) and _dev_console.is_open:
		return
	if not _is_open:
		if MesozoicUIStyle.is_any_dialogue_open() or MesozoicUIStyle.get_active_modal_count() > 0:
			return
		if SyndicateStoryDirector != null and (SyndicateStoryDirector.is_playing() or SyndicateStoryDirector.is_dialogue_open()):
			return
		var par := get_parent()
		if par != null and par.has_method("is_blocking_pause_menu") and bool(par.call("is_blocking_pause_menu")):
			return
	if InputMap.has_action("open_map") and event.is_action_pressed("open_map"):
		# When outdoors and Pause Menu is closed, let parent OverworldZone2D handle open_map cleanly!
		if (not _is_open) and (get_parent() is OverworldZone2D):
			return
		get_viewport().set_input_as_handled()
		_open_world_map()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_M:
				get_viewport().set_input_as_handled()
				_open_world_map()
				return
			elif k.keycode == KEY_J:
				get_viewport().set_input_as_handled()
				open_mission_log()
				return
			elif _is_open and k.keycode == KEY_TAB:
				get_viewport().set_input_as_handled()
				_toggle_column_focus()
				return
			elif _is_open and k.keycode in [KEY_W, KEY_S, KEY_A, KEY_D, KEY_E]:
				if _handle_wasd_e_navigation(k.keycode):
					get_viewport().set_input_as_handled()
					return
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			if jb.button_index == JOY_BUTTON_START:
				get_viewport().set_input_as_handled()
				if _is_open:
					close_menu()
				else:
					open_menu()
				return
			elif _is_open and (jb.button_index == JOY_BUTTON_LEFT_SHOULDER or jb.button_index == JOY_BUTTON_RIGHT_SHOULDER):
				get_viewport().set_input_as_handled()
				_toggle_column_focus()
				return
			elif jb.button_index == JOY_BUTTON_B:
				# [B] ONLY closes an already-open pause menu — NEVER opens it while sprinting in the overworld!
				if _is_open:
					get_viewport().set_input_as_handled()
					if is_instance_valid(_popover_panel) and _popover_panel.visible:
						_close_party_popover()
						return
					if _swap_source_idx >= 0 or _item_move_source_idx >= 0:
						_swap_source_idx = -1
						_item_move_source_idx = -1
						_set_footer_status("")
						_refresh_party()
						return
					close_menu()
				return
	if event.is_action_pressed(toggle_action):
		# Guard against Gamepad [B] (which shares ui_cancel and sprint) opening the Pause Menu outdoors!
		if (not _is_open) and (event is InputEventJoypadButton):
			return
		get_viewport().set_input_as_handled()
		if _is_open:
			if is_instance_valid(_popover_panel) and _popover_panel.visible:
				_close_party_popover()
				return
			if _swap_source_idx >= 0 or _item_move_source_idx >= 0:
				_swap_source_idx = -1
				_item_move_source_idx = -1
				_set_footer_status("")
				_refresh_party()
				return
			close_menu()
		else:
			open_menu()


func open_menu(animate: bool = true) -> void:
	if _is_open:
		return
	_is_open = true
	_swap_source_idx = -1
	_item_move_source_idx = -1
	_close_party_popover()
	_root_control.visible = true
	EpochMedalManager.dismiss_active_toast()
	if GameState != null:
		GameState.set_pause_menu_open(true)
	if AudioManager != null:
		AudioManager.play_ui_sfx("menu_open")
	if get_tree() != null:
		get_tree().paused = true
	_refresh_header()
	_refresh_party()
	_set_footer_status("")

	if is_instance_valid(_slide_tween):
		_slide_tween.kill()
	if animate and is_inside_tree():
		_left_strip_panel.position = Vector2(-180.0, 6.0)
		_right_drawer_panel.position = Vector2(394.0, 6.0)
		_footer_panel.modulate.a = 0.0
		_vignette_rect.modulate.a = 0.0
		_slide_tween = create_tween()
		_slide_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_slide_tween.set_parallel(true)
		_slide_tween.tween_property(_left_strip_panel, "position:x", 6.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slide_tween.tween_property(_right_drawer_panel, "position:x", 244.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slide_tween.tween_property(_footer_panel, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE)
		_slide_tween.tween_property(_vignette_rect, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE)
	else:
		_left_strip_panel.position = Vector2(6.0, 6.0)
		_right_drawer_panel.position = Vector2(244.0, 6.0)
		_footer_panel.modulate.a = 1.0
		_vignette_rect.modulate.a = 1.0

	if not _drawer_buttons.is_empty():
		_drawer_buttons[0].grab_focus()
		_update_drawer_focus_arrows(0)

	if OS.is_debug_build() and not is_instance_valid(_dev_console):
		_dev_console = DevDebugConsole.new()
		_dev_console.name = "DevDebugConsole"
		_dev_console.pixel_font = pixel_font
		add_child(_dev_console)
	opened.emit()


func close_menu() -> void:
	if not _is_open:
		return
	if AudioManager != null:
		AudioManager.play_ui_sfx("menu_close")
	if is_instance_valid(_slide_tween):
		_slide_tween.kill()
	_close_party_popover()
	_close_trainer_card()
	_close_title_confirm()
	_swap_source_idx = -1
	_item_move_source_idx = -1
	if is_instance_valid(_save_slots_popup):
		_save_slots_popup.queue_free()
		_save_slots_popup = null
	if is_instance_valid(_mint_popup):
		_mint_popup.close()
		_mint_popup = null
	if is_instance_valid(_vitamin_popup):
		_vitamin_popup.queue_free()
		_vitamin_popup = null
	if is_instance_valid(_move_reminder_popup):
		_move_reminder_popup.queue_free()
		_move_reminder_popup = null
	if is_instance_valid(_paleodex_popup):
		_paleodex_popup.queue_free()
		_paleodex_popup = null
	if is_instance_valid(_battle_manual_popup):
		_battle_manual_popup.queue_free()
		_battle_manual_popup = null
	if is_instance_valid(_world_map_popup):
		_world_map_popup.queue_free()
		_world_map_popup = null
	if is_instance_valid(_summary_popup):
		_summary_popup.queue_free()
		_summary_popup = null
	if is_instance_valid(_bag_popup):
		_bag_popup.queue_free()
		_bag_popup = null
	if is_instance_valid(_shop_popup):
		_shop_popup.queue_free()
		_shop_popup = null
	if is_instance_valid(_research_popup):
		_research_popup.queue_free()
		_research_popup = null
	if is_instance_valid(_mission_log_popup):
		_mission_log_popup.queue_free()
		_mission_log_popup = null
	if is_instance_valid(_medals_popup):
		_medals_popup.queue_free()
		_medals_popup = null
	if is_instance_valid(_settings_popup):
		_settings_popup.queue_free()
		_settings_popup = null
	if is_instance_valid(_camp_popup):
		_camp_popup.queue_free()
		_camp_popup = null
	if is_instance_valid(_aspect_forge_popup):
		_aspect_forge_popup.queue_free()
		_aspect_forge_popup = null
	if is_instance_valid(_portable_box_popup):
		_portable_box_popup.queue_free()
		_portable_box_popup = null
	_is_open = false
	_root_control.visible = false
	if GameState != null:
		GameState.set_pause_menu_open(false)
	if get_tree() != null:
		get_tree().paused = false
	closed.emit()


func _on_party_leveled_up(_party_index: int, _new_level: int, _stat_gains: Dictionary) -> void:
	_refresh_party()


func _on_party_evolved(_party_index: int, _old_species_id: String, _new_species_id: String) -> void:
	_refresh_party()


func _on_wallet_changed(_new_balance: int) -> void:
	_refresh_header()


func _on_paleodex_updated(_species_id: String, _entry: Dictionary) -> void:
	_refresh_header()


func _on_party_evs_changed(_party_index: int, _evs: Dictionary) -> void:
	_refresh_party()


func _on_field_gear_unlocked(_gear_id: String, _display_name: String) -> void:
	_refresh_header()


func _field_panel(bg: Color, rim: Color, inset: int, radius: int) -> StyleBoxFlat:
	var card := StyleBoxFlat.new()
	card.bg_color = bg
	card.border_color = rim
	card.border_width_left = 2
	card.border_width_bottom = 1
	card.corner_radius_top_left = radius
	card.corner_radius_bottom_right = radius
	card.anti_aliasing = false
	card.content_margin_left = inset
	card.content_margin_right = inset
	card.content_margin_top = 1
	card.content_margin_bottom = 1
	return card


func _build_ui() -> void:
	_root_control = Control.new()
	_root_control.name = "PauseMenuRoot"
	_root_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	MesozoicUIStyle.apply_theme(_root_control)
	add_child(_root_control)

	# 1. Soft dark vignette backdrop keeping the live HD-2D world alive behind the split menu!
	_vignette_rect = TextureRect.new()
	_vignette_rect.name = "SoftVignetteBackdrop"
	_vignette_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette_rect.texture = HD2DMenuIcons.make_vignette_texture()
	_vignette_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_vignette_rect.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			if is_instance_valid(_popover_panel) and _popover_panel.visible:
				_close_party_popover()
	)
	_root_control.add_child(_vignette_rect)

	# 2. LEFT COLUMN — Thick Carved Aged-Bronze & Dark-Basalt 6-Slot Active Party Panel (x: 6..196, w: 190, y: 6..214, h: 208)
	_left_strip_panel = PanelContainer.new()
	_left_strip_panel.name = "PartyStripPanel"
	_left_strip_panel.position = Vector2(6.0, 6.0)
	_left_strip_panel.size = Vector2(190.0, 208.0)
	_left_strip_panel.custom_minimum_size = Vector2(190.0, 208.0)
	_left_strip_panel.clip_contents = false
	_left_strip_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_left_strip_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_carved_bronze_outer_frame_9slice(9, 8))
	_root_control.add_child(_left_strip_panel)

	var left_vb := VBoxContainer.new()
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_theme_constant_override("separation", 2)
	_left_strip_panel.add_child(left_vb)

	var left_hdr := HBoxContainer.new()
	left_hdr.add_theme_constant_override("separation", 4)
	left_vb.add_child(left_hdr)

	var party_ico := TextureRect.new()
	party_ico.name = "ActivePartySparkIcon"
	party_ico.texture = MesozoicUIStyle.make_amber_spark4_icon(11)
	party_ico.custom_minimum_size = Vector2(11.0, 11.0)
	party_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	party_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	party_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	party_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	left_hdr.add_child(party_ico)

	var left_title := Label.new()
	left_title.text = "ACTIVE PARTY"
	left_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(left_title, 8, Color("#FFE68E"))
	left_hdr.add_child(left_title)

	_party_count_lbl = Label.new()
	_party_count_lbl.text = "0 / 6"
	_party_count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_party_count_lbl, 6, Color("#E4D2AA"))
	left_hdr.add_child(_party_count_lbl)

	var hdr_pad_r := Control.new()
	hdr_pad_r.custom_minimum_size = Vector2(2.0, 0.0)
	left_hdr.add_child(hdr_pad_r)

	left_vb.add_child(MesozoicUIStyle.make_beveled_bronze_divider())

	_party_list = VBoxContainer.new()
	_party_list.name = "PartySlotCards"
	_party_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_party_list.add_theme_constant_override("separation", 2)
	left_vb.add_child(_party_list)

	# 3. RIGHT COLUMN — Thick Carved Aged-Bronze & Dark-Basalt Command Drawer (x: 244..378, w: 134, y: 6..214, h: 208)
	_right_drawer_panel = PanelContainer.new()
	_right_drawer_panel.name = "RightMenuDrawer"
	_right_drawer_panel.position = Vector2(244.0, 6.0)
	_right_drawer_panel.size = Vector2(134.0, 208.0)
	_right_drawer_panel.custom_minimum_size = Vector2(134.0, 208.0)
	_right_drawer_panel.clip_contents = false
	_right_drawer_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_right_drawer_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_carved_bronze_outer_frame_9slice(9, 8))
	_root_control.add_child(_right_drawer_panel)

	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_theme_constant_override("separation", 1)
	_right_drawer_panel.add_child(right_vb)

	# Recessed Beveled Trainer Header Plaque (Name, Pokédollars, Paleodex, 8 Carved Mini Crests)
	var hdr_card := PanelContainer.new()
	hdr_card.name = "TrainerSummaryHeaderCard"
	hdr_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr_card.add_theme_stylebox_override("panel", MesozoicUIStyle.make_beveled_stone_plaque_9slice("empty", 5, 3, 3))
	right_vb.add_child(hdr_card)

	var hdr_vb := VBoxContainer.new()
	hdr_vb.add_theme_constant_override("separation", 2)
	hdr_card.add_child(hdr_vb)

	var hdr_top := HBoxContainer.new()
	hdr_top.add_theme_constant_override("separation", 4)
	hdr_vb.add_child(hdr_top)

	_trainer_name_lbl = Label.new()
	_trainer_name_lbl.text = "AURORA"
	_trainer_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trainer_name_lbl.clip_text = true
	_style_label(_trainer_name_lbl, 6, Color("#F6EFE0"))
	hdr_top.add_child(_trainer_name_lbl)

	_wallet_label = Label.new()
	_wallet_label.text = "₽1,000"
	_style_label(_wallet_label, 6, Color("#FFD66B"))
	hdr_top.add_child(_wallet_label)

	var hdr_mid := HBoxContainer.new()
	hdr_mid.add_theme_constant_override("separation", 3)
	hdr_vb.add_child(hdr_mid)

	_dex_label = Label.new()
	_dex_label.text = "DEX 0/0"
	_dex_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dex_label.clip_text = true
	_style_label(_dex_label, 5, Color("#B8AB92"))
	hdr_mid.add_child(_dex_label)

	_emblem_row = HBoxContainer.new()
	_emblem_row.name = "CarvedCrestsRow"
	_emblem_row.add_theme_constant_override("separation", 1)
	hdr_mid.add_child(_emblem_row)

	right_vb.add_child(MesozoicUIStyle.make_beveled_bronze_divider())

	# 9 Tactile Beveled Dark-Slate Stone Command Plaques (glowing burnished-amber on focus!)
	_drawer_buttons.clear()
	_drawer_arrows.clear()
	_drawer_labels.clear()
	var drawer_specs: Array[Dictionary] = [
		{ "id": "party",        "label": "PARTY",        "icon": "party",        "cb": Callable(self, "_focus_party_strip") },
		{ "id": "bag",          "label": "BAG",          "icon": "bag",          "cb": Callable(self, "open_bag") },
		{ "id": "paleodex",     "label": "PALEODEX",     "icon": "paleodex",     "cb": Callable(self, "_open_paleodex") },
		{ "id": "town_map",     "label": "TOWN MAP",     "icon": "map",          "cb": Callable(self, "_open_world_map") },
		{ "id": "missions",     "label": "MISSIONS",     "icon": "missions",     "cb": Callable(self, "open_mission_log") },
		{ "id": "camp",         "label": "SET UP CAMP",  "icon": "campfire",     "cb": Callable(self, "open_camp") },
		{ "id": "trainer_card", "label": "TRAINER CARD", "icon": "trainer_card", "cb": Callable(self, "open_trainer_card") },
		{ "id": "save_game",    "label": "SAVE / LOAD",  "icon": "save",         "cb": Callable(self, "open_save_slots_modal") },
		{ "id": "options",      "label": "OPTIONS",      "icon": "options",      "cb": Callable(self, "open_settings") },
	]
	var sb_cmd_norm := _field_panel(Color("#172d40"), Color("#365467"), 3, 4)
	var sb_cmd_hov := _field_panel(Color("#275260"), Color("#81edd0"), 3, 4)
	var sb_cmd_foc := _field_panel(Color("#754124"), Color("#ffcf70"), 3, 4)
	var sb_cmd_prs := _field_panel(Color("#18504e"), Color("#a9f9de"), 3, 4)
	var arrow_tex := MesozoicUIStyle.make_pixel_arrow_icon(7)

	var btn_controls: Array[Control] = []
	for di in range(drawer_specs.size()):
		var spec := drawer_specs[di]
		var btn_idx := di
		var btn := Button.new()
		btn.name = "DrawerBtn_%s" % str(spec["id"])
		btn.custom_minimum_size = Vector2(0.0, 12.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = ""
		btn.add_theme_stylebox_override("normal", sb_cmd_norm)
		btn.add_theme_stylebox_override("hover", sb_cmd_hov)
		btn.add_theme_stylebox_override("focus", sb_cmd_foc)
		btn.add_theme_stylebox_override("pressed", sb_cmd_prs)

		var row_hb := HBoxContainer.new()
		row_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		row_hb.offset_left = 5.0
		row_hb.offset_right = -5.0
		row_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.add_theme_constant_override("separation", 4)
		btn.add_child(row_hb)

		var ptr := TextureRect.new()
		ptr.name = "FocusArrow"
		ptr.texture = arrow_tex
		ptr.custom_minimum_size = Vector2(7.0, 7.0)
		ptr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ptr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ptr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ptr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ptr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ptr.modulate.a = 0.0
		row_hb.add_child(ptr)
		_drawer_arrows.append(ptr)

		var ico := TextureRect.new()
		ico.texture = HD2DMenuIcons.get_menu_icon(str(spec["icon"]), HD2DMenuIcons.COL_AMBER_FOCUS)
		ico.custom_minimum_size = Vector2(9.0, 9.0)
		ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.add_child(ico)

		var lbl := Label.new()
		lbl.text = str(spec["label"])
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(lbl, 8, Color("#f9f1da"))
		row_hb.add_child(lbl)
		_drawer_labels.append(lbl)

		if str(spec["id"]) == "missions":
			_missions_alert_lbl = Label.new()
			_missions_alert_lbl.text = "!"
			_missions_alert_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_missions_alert_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_style_label(_missions_alert_lbl, 6, HD2DMenuIcons.COL_AMBER_FOCUS)
			_missions_alert_lbl.visible = false
			row_hb.add_child(_missions_alert_lbl)

		btn.pressed.connect(func() -> void:
			_close_party_popover()
			var cb: Callable = spec["cb"] as Callable
			if cb.is_valid():
				cb.call()
		)
		btn.focus_entered.connect(func() -> void: _update_drawer_focus_arrows(btn_idx))
		btn.mouse_entered.connect(func() -> void: _update_drawer_focus_arrows(btn_idx))
		right_vb.add_child(btn)
		_drawer_buttons.append(btn)
		btn_controls.append(btn)

	# Phase 5 Gold-Standard Fan-Game QoL Strip: Aspect/Relic Forge, Portable AmberBox PC & Quick-Heal!
	var qol_row := HBoxContainer.new()
	qol_row.name = "PauseMenuQoLQuickRow"
	qol_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qol_row.add_theme_constant_override("separation", 2)
	right_vb.add_child(qol_row)

	var forge_btn := Button.new()
	forge_btn.name = "DrawerBtn_aspect_forge"
	forge_btn.text = "FORGE"
	forge_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	forge_btn.custom_minimum_size = Vector2(36.0, 12.0)
	forge_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(forge_btn, pixel_font, 5, true, false)
	forge_btn.pressed.connect(open_aspect_forge)
	forge_btn.focus_entered.connect(func() -> void: _update_drawer_focus_arrows(-1))
	qol_row.add_child(forge_btn)

	var box_btn := Button.new()
	box_btn.name = "DrawerBtn_portable_box"
	box_btn.text = "PC BOX"
	box_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box_btn.custom_minimum_size = Vector2(38.0, 12.0)
	box_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(box_btn, pixel_font, 5, false, false)
	box_btn.pressed.connect(open_portable_amberbox)
	box_btn.focus_entered.connect(func() -> void: _update_drawer_focus_arrows(-1))
	qol_row.add_child(box_btn)

	var heal_btn := Button.new()
	heal_btn.name = "DrawerBtn_quick_heal"
	heal_btn.text = "HEAL"
	heal_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heal_btn.custom_minimum_size = Vector2(34.0, 12.0)
	heal_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(heal_btn, pixel_font, 5, false, false)
	heal_btn.pressed.connect(_trigger_quick_heal)
	heal_btn.focus_entered.connect(func() -> void: _update_drawer_focus_arrows(-1))
	qol_row.add_child(heal_btn)

	# Compact dual bottom row: crimson-bronze TITLE MENU + bronze BACK [ESC]
	var bottom_row := HBoxContainer.new()
	bottom_row.name = "DrawerBottomActionRow"
	bottom_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_row.add_theme_constant_override("separation", 3)
	right_vb.add_child(bottom_row)

	var title_btn := Button.new()
	title_btn.name = "DrawerBtn_title_menu"
	title_btn.text = "TITLE MENU"
	title_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_btn.custom_minimum_size = Vector2(54.0, 12.0)
	title_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(title_btn, pixel_font, 5, false, true)
	title_btn.pressed.connect(open_return_to_title_confirm)
	title_btn.focus_entered.connect(func() -> void: _update_drawer_focus_arrows(-1))
	bottom_row.add_child(title_btn)

	var ret_btn := Button.new()
	ret_btn.name = "DrawerBtn_return"
	ret_btn.text = "BACK [ESC]"
	ret_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ret_btn.custom_minimum_size = Vector2(54.0, 12.0)
	ret_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(ret_btn, pixel_font, 5, false, false)
	ret_btn.pressed.connect(close_menu)
	ret_btn.focus_entered.connect(func() -> void: _update_drawer_focus_arrows(-1))
	bottom_row.add_child(ret_btn)
	btn_controls.append(forge_btn)
	btn_controls.append(title_btn)

	# Live QoL Telemetry Bar: Shiny Odds + Level Cap + PB Ranked Frontier Tier!
	var tele_pnl := PanelContainer.new()
	tele_pnl.name = "PauseQoLTelemetryCard"
	tele_pnl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tele_pnl.add_theme_stylebox_override("panel", MesozoicUIStyle.make_beveled_stone_plaque_9slice("empty", 3, 1, 1))
	right_vb.add_child(tele_pnl)

	_qol_telemetry_lbl = Label.new()
	_qol_telemetry_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_qol_telemetry_lbl.clip_text = true
	_style_label(_qol_telemetry_lbl, 6, Color("#FFE288"))
	tele_pnl.add_child(_qol_telemetry_lbl)
	_refresh_qol_telemetry()

	UIFocusHelper.ensure_focus_mode_all(btn_controls)
	UIFocusHelper.ensure_focus_mode_all([box_btn, heal_btn, ret_btn])
	UIFocusHelper.wire_vertical_list(btn_controls, true)
	forge_btn.focus_neighbor_right = forge_btn.get_path_to(box_btn)
	box_btn.focus_neighbor_left = box_btn.get_path_to(forge_btn)
	box_btn.focus_neighbor_right = box_btn.get_path_to(heal_btn)
	box_btn.focus_neighbor_top = box_btn.get_path_to(_drawer_buttons[_drawer_buttons.size() - 1])
	box_btn.focus_neighbor_bottom = box_btn.get_path_to(title_btn)
	heal_btn.focus_neighbor_left = heal_btn.get_path_to(box_btn)
	heal_btn.focus_neighbor_top = heal_btn.get_path_to(_drawer_buttons[_drawer_buttons.size() - 1])
	heal_btn.focus_neighbor_bottom = heal_btn.get_path_to(ret_btn)
	title_btn.focus_neighbor_right = title_btn.get_path_to(ret_btn)
	ret_btn.focus_neighbor_left = ret_btn.get_path_to(title_btn)
	ret_btn.focus_neighbor_top = ret_btn.get_path_to(heal_btn)
	ret_btn.focus_neighbor_bottom = ret_btn.get_path_to(_drawer_buttons[0])

	# 4. INTEGRATED BEVELED DARK-BASALT FOOTER CONTROL BAR
	_footer_panel = PanelContainer.new()
	_footer_panel.name = "PauseMenuFooter"
	_footer_panel.position = Vector2(6.0, 217.0)
	_footer_panel.size = Vector2(372.0, 18.0)
	_footer_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_footer_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_beveled_stone_plaque_9slice("normal", 8, 2, 2))
	_root_control.add_child(_footer_panel)

	var foot_hb := HBoxContainer.new()
	foot_hb.add_theme_constant_override("separation", 6)
	_footer_panel.add_child(foot_hb)

	var foot_hint := Label.new()
	foot_hint.text = "[WASD/ARROWS] Select · [E/ENTER] Act · [TAB] Switch · [F9] Report Bug · [ESC] Back"
	foot_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(foot_hint, 5, Color("#F4CF7C"))
	foot_hb.add_child(foot_hint)

	var bug_foot_btn := Button.new()
	bug_foot_btn.name = "PauseBugReportBtn"
	bug_foot_btn.text = "REPORT [F9]"
	bug_foot_btn.focus_mode = Control.FOCUS_NONE
	bug_foot_btn.custom_minimum_size = Vector2(56.0, 12.0)
	bug_foot_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(bug_foot_btn, pixel_font, 5, false, false)
	bug_foot_btn.pressed.connect(func() -> void:
		if BugReporter != null:
			BugReporter.open_reporter()
	)
	foot_hb.add_child(bug_foot_btn)

	_footer_status_lbl = Label.new()
	_footer_status_lbl.text = ""
	_footer_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_footer_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_footer_status_lbl, 5, HD2DMenuIcons.COL_AMBER_FOCUS)
	foot_hb.add_child(_footer_status_lbl)

	# 5. Compact Party Quick-Action Popover (Carved Bronze & Basalt 9-slice!)
	_popover_panel = PanelContainer.new()
	_popover_panel.name = "PartyQuickActionPopover"
	_popover_panel.visible = false
	_popover_panel.z_index = 25
	_popover_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_popover_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_carved_bronze_outer_frame_9slice(7, 6))
	_root_control.add_child(_popover_panel)


func _update_drawer_focus_arrows(active_idx: int) -> void:
	for i in range(_drawer_arrows.size()):
		var is_act := (i == active_idx)
		if is_instance_valid(_drawer_arrows[i]):
			_drawer_arrows[i].modulate.a = 1.0 if is_act else 0.0
		if i < _drawer_labels.size() and is_instance_valid(_drawer_labels[i]):
			_drawer_labels[i].add_theme_color_override("font_color", Color("#FFF6D4") if is_act else Color("#EAE1CD"))


func _toggle_column_focus() -> void:
	var focus_owner := get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	var in_party := focus_owner != null and _party_card_buttons.has(focus_owner)
	if in_party and not _drawer_buttons.is_empty():
		_drawer_buttons[0].grab_focus()
		_update_drawer_focus_arrows(0)
	else:
		_focus_party_strip()


func _focus_party_strip() -> void:
	if not _party_card_buttons.is_empty() and is_instance_valid(_party_card_buttons[0]):
		_party_card_buttons[0].grab_focus()
		_update_drawer_focus_arrows(-1)
		_set_footer_status("Select a partner for actions")
	else:
		_set_footer_status("Visit Prof. von Valencius's Lab!")


func _set_footer_status(msg: String) -> void:
	if is_instance_valid(_footer_status_lbl):
		_footer_status_lbl.text = msg


func _format_credits(val: int) -> String:
	return GameState.format_pokedollars(maxi(0, val))


func _refresh_header() -> void:
	if is_instance_valid(_trainer_name_lbl):
		var tn := str(GameState.trainer_name).strip_edges().to_upper()
		if tn.is_empty() or tn == "SCOUT":
			tn = "AURORA"
		var slot_tag := "S%d" % (clampi(GameState.active_save_slot, 0, GameState.SAVE_SLOT_COUNT - 1) + 1)
		if GameState.ng_plus_cycle > 0:
			slot_tag += "★"
		_trainer_name_lbl.text = "%s · %s" % [tn.left(7), slot_tag]
	if is_instance_valid(_wallet_label):
		_wallet_label.text = _format_credits(GameState.wallet)
	if is_instance_valid(_dex_label):
		var counts: Dictionary = GameState.get_paleodex_counts()
		var caught_n: int = int(counts["caught"])
		var basin_total: int = GameState.get_basin_paleodex_catalog().size()
		_dex_label.text = "DEX %d/%d" % [caught_n, maxi(basin_total, caught_n)]
	if is_instance_valid(_emblem_row):
		for ch in _emblem_row.get_children():
			_emblem_row.remove_child(ch)
			ch.queue_free()
		var cleared_cnt := GameState.cleared_apex_trials.size()
		for ei in range(8):
			var crest := TextureRect.new()
			crest.name = "MiniCrest_%d" % ei
			crest.texture = MesozoicUIStyle.make_mini_crest_icon(ei, ei < cleared_cnt)
			crest.custom_minimum_size = Vector2(7.0, 7.0)
			crest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			crest.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_emblem_row.add_child(crest)
	if is_instance_valid(_right_drawer_panel):
		_right_drawer_panel.size = Vector2(134.0, 208.0)
	if is_instance_valid(_missions_alert_lbl):
		_missions_alert_lbl.visible = MissionManager != null and MissionManager.has_clerk_alert()
	_refresh_qol_telemetry()


func _refresh_party() -> void:
	if not is_instance_valid(_party_list):
		return
	_refresh_header()
	if is_instance_valid(_party_count_lbl):
		_party_count_lbl.text = "%d / %d" % [GameState.party.size(), GameState.MAX_PARTY_SIZE]

	for ch in _party_list.get_children():
		_party_list.remove_child(ch)
		ch.queue_free()
	_party_card_buttons.clear()

	# Pre-starter clean guidance card instead of a giant blank void!
	if GameState.party.is_empty():
		var guide_card := PanelContainer.new()
		guide_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		guide_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		guide_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 6.0, 6.0, 6.0, 6.0))
		var gvb := VBoxContainer.new()
		gvb.add_theme_constant_override("separation", 3)
		guide_card.add_child(gvb)

		var g_hdr := HBoxContainer.new()
		g_hdr.add_theme_constant_override("separation", 4)
		gvb.add_child(g_hdr)
		var g_ico := TextureRect.new()
		g_ico.texture = HD2DMenuIcons.get_menu_icon("party", HD2DMenuIcons.COL_AMBER_FOCUS)
		g_ico.custom_minimum_size = Vector2(12.0, 12.0)
		g_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		g_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		g_hdr.add_child(g_ico)
		var g_t := Label.new()
		g_t.text = "NO PARTNER YET"
		_style_label(g_t, 6, HD2DMenuIcons.COL_AMBER_FOCUS)
		g_hdr.add_child(g_t)

		var g_msg := Label.new()
		g_msg.text = "Visit Professor von Valencius's Lab to choose your partner!"
		g_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(g_msg, 5, HD2DMenuIcons.COL_IVORY)
		gvb.add_child(g_msg)
		_party_list.add_child(guide_card)

		for _ei in range(4):
			_party_list.add_child(_build_empty_party_slot())
		return

	var card_controls: Array[Control] = []
	for slot_idx in range(GameState.MAX_PARTY_SIZE):
		if slot_idx >= GameState.party.size():
			_party_list.add_child(_build_empty_party_slot())
			continue

		var member: Dictionary = GameState.party[slot_idx]
		var card_btn := _build_filled_party_card(slot_idx, member)
		_party_list.add_child(card_btn)
		_party_card_buttons.append(card_btn)
		card_controls.append(card_btn)

	if not card_controls.is_empty():
		UIFocusHelper.ensure_focus_mode_all(card_controls)
		UIFocusHelper.wire_vertical_list(card_controls, true)
	if is_instance_valid(_left_strip_panel):
		_left_strip_panel.size = Vector2(190.0, 208.0)
	if is_instance_valid(_right_drawer_panel):
		_right_drawer_panel.size = Vector2(134.0, 208.0)


func _build_empty_party_slot() -> PanelContainer:
	var slot := PanelContainer.new()
	slot.name = "EmptyPartySlotPlaque"
	slot.custom_minimum_size = Vector2(0.0, 25.0)
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	slot.add_theme_stylebox_override("panel", MesozoicUIStyle.make_beveled_stone_plaque_9slice("empty", 6, 2, 2))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	slot.add_child(hb)

	var hex_ico := TextureRect.new()
	hex_ico.texture = HD2DMenuIcons.get_menu_icon("empty_hex")
	hex_ico.custom_minimum_size = Vector2(11.0, 11.0)
	hex_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hex_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hex_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hex_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hex_ico.modulate = Color(0.68, 0.56, 0.40, 0.58)
	hb.add_child(hex_ico)

	var lbl := Label.new()
	lbl.text = "EMPTY SLOT"
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(lbl, 5, Color(0.56, 0.52, 0.45, 0.64))
	hb.add_child(lbl)
	return slot


func _build_filled_party_card(slot_idx: int, member: Dictionary) -> Button:
	var is_egg := bool(member.get("is_egg", false))
	var is_shiny_mon := (not is_egg) and bool(member.get("is_shiny", member.get("shiny", false)))
	var is_swap_src := (_swap_source_idx == slot_idx or _item_move_source_idx == slot_idx)
	var is_lead := (slot_idx == 0)
	var rim := Color("#ffd878") if is_lead or is_swap_src else Color("#609fa3")

	var btn := Button.new()
	btn.name = "PartyCard_%d" % slot_idx
	btn.custom_minimum_size = Vector2(0.0, 28.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.text = ""
	btn.add_theme_stylebox_override("normal", _field_panel(Color("#543724") if is_lead or is_swap_src else Color("#162c40"),rim,4,6))
	btn.add_theme_stylebox_override("hover", _field_panel(Color("#234856"),Color("#7cf5ce"),4,6))
	btn.add_theme_stylebox_override("focus", _field_panel(Color("#6a3f25"),Color("#ffcf70"),4,6))
	btn.add_theme_stylebox_override("pressed", _field_panel(Color("#1a504e"),Color("#7cf5ce"),4,6))

	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 4.0
	hb.offset_right = -5.0
	hb.offset_top = 2.0
	hb.offset_bottom = -2.0
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 4)
	btn.add_child(hb)

	# Recessed carved-bronze portrait frame with subtle warm backlight so dark sprites read crisply!
	var icon_box := PanelContainer.new()
	icon_box.name = "PartyPortraitSocket"
	icon_box.custom_minimum_size = Vector2(22.0, 22.0)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sock_sb_norm := MesozoicUIStyle.make_chamfered_card_9slice(
		Color("#2B2210") if is_shiny_mon else (Color("#251B11") if is_swap_src else (Color("#1D1712") if is_lead else Color("#121319"))),
		Color("#FFE47A") if is_shiny_mon else (Color("#F4B242") if (is_swap_src or is_lead) else Color("#8C6239")),
		1, 1, 1, true
	)
	var sock_sb_hi := MesozoicUIStyle.make_chamfered_card_9slice(
		Color("#2D2114"), Color("#FFE28A"), 1, 1, 1, true
	)
	icon_box.add_theme_stylebox_override("panel", sock_sb_norm)
	hb.add_child(icon_box)

	var sock_glow := _PartyPortraitGlow.new()
	sock_glow.name = "PartyPortraitGlow"
	sock_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	sock_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sock_glow.highlighted = is_swap_src
	icon_box.add_child(sock_glow)

	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(19.0, 19.0)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FusionSpriteBuilder.apply_creature_icon(icon, member)
	icon_box.add_child(icon)

	btn.set_meta("sock_sb_norm", sock_sb_norm)
	btn.set_meta("sock_sb_hi", sock_sb_hi)
	btn.set_meta("is_swap_src", is_swap_src)
	btn.focus_entered.connect(_on_party_card_highlight.bind(btn, true))
	btn.focus_exited.connect(_on_party_card_highlight.bind(btn, false))
	btn.mouse_entered.connect(_on_party_card_highlight.bind(btn, true))
	btn.mouse_exited.connect(_on_party_card_mouse_exited.bind(btn))

	var info_vb := VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vb.add_theme_constant_override("separation", 1)
	hb.add_child(info_vb)

	if is_egg:
		var steps_left: int = maxi(0, int(member.get("hatch_steps_remaining", 0)))
		var steps_tot: int = maxi(1, int(member.get("hatch_steps_total", NurseryManager.DEFAULT_HATCH_STEPS)))
		var etop := Label.new()
		etop.text = "FOSSIL EGG"
		etop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(etop, 6, HD2DMenuIcons.COL_AMBER_FOCUS)
		info_vb.add_child(etop)
		var esub := Label.new()
		esub.text = "%d / %d STEPS" % [steps_left, steps_tot]
		esub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(esub, 5, HD2DMenuIcons.COL_MUTED_TEXT)
		info_vb.add_child(esub)
	else:
		var d_name := str(member.get("display_name", str(member.get("species_id", "???")).capitalize())).left(14)
		var lv := maxi(1, int(member.get("level", member.get("lv", 1))))
		var cur_hp := int(member.get("hp", 0))
		var max_hp := maxi(1, int(member.get("max_hp", 1)))
		var parsed_st_pm := ArenaBattler.parse_status_value(member.get("status", 0))
		var status_str := ArenaBattler.status_to_string(parsed_st_pm).strip_edges().to_upper()
		var held_str := str(member.get("held_item", "")).strip_edges().to_lower()
		var types_arr := _resolve_member_types(member)
		var ball_id := PokeBallDatabase.normalize_ball_id(str(member.get("caught_ball_id", "")))

		# Held Relic / Berry micro-badge tucked cleanly on bottom-right corner of the portrait socket!
		if not held_str.is_empty():
			var hi_wrap := Control.new()
			hi_wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
			hi_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon_box.add_child(hi_wrap)
			var hi := TextureRect.new()
			hi.name = "PartyHeldItemBadge"
			var relic_ico := RelicManager.get_relic_icon_texture(held_str)
			if relic_ico != null:
				hi.texture = relic_ico
				hi.position = Vector2(11.0, 11.0)
				hi.custom_minimum_size = Vector2(9.0, 9.0)
			else:
				hi.texture = HD2DMenuIcons.get_menu_icon("berry" if held_str.contains("berry") else "held_badge", HD2DMenuIcons.COL_AMBER_FOCUS)
				hi.position = Vector2(13.0, 13.0)
				hi.custom_minimum_size = Vector2(7.0, 7.0)
			hi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			hi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			hi.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			hi.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hi_wrap.add_child(hi)

		# Row 1: Canonical Caught Poké Ball Icon + Shiny Star + Name + Full Type Pill(s) + 7px Gap + Lv. Readout
		var top_r := HBoxContainer.new()
		top_r.name = "PartyCardTopRow"
		top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_theme_constant_override("separation", 2)
		info_vb.add_child(top_r)

		var ball_ico := TextureRect.new()
		ball_ico.name = "PartyCaughtBallIcon"
		ball_ico.texture = PokeBallDatabase.get_ball_icon(ball_id, 16, cur_hp <= 0)
		ball_ico.custom_minimum_size = Vector2(10.0, 10.0)
		ball_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ball_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ball_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ball_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ball_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ball_ico.tooltip_text = PokeBallDatabase.get_display_name(ball_id)
		ball_ico.set_meta("caught_ball_id", ball_id)
		top_r.add_child(ball_ico)

		if is_shiny_mon:
			var shiny_ico := TextureRect.new()
			shiny_ico.name = "ShinyStarBadge"
			shiny_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			shiny_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			shiny_ico.custom_minimum_size = Vector2(6.0, 6.0)
			shiny_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			shiny_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			shiny_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
			shiny_ico.texture = StorageBoxPopup._get_mini_shiny_sparkle_tex()
			top_r.add_child(shiny_ico)

		var nm_lbl := Label.new()
		nm_lbl.text = d_name
		nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_lbl.clip_text = true
		nm_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(nm_lbl, 7, HD2DMenuIcons.COL_IVORY if cur_hp > 0 else Color("#ffaaa0"))
		top_r.add_child(nm_lbl)

		# Dual-Type Pills grouped cleanly with 7px horizontal gap before the Lv. readout!
		var types_hb := HBoxContainer.new()
		types_hb.name = "PartyTypePillsRow"
		types_hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		types_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		types_hb.add_theme_constant_override("separation", 2)
		for ti in range(mini(2, types_arr.size())):
			var t_str := str(types_arr[ti]).strip_edges().to_upper()
			if t_str.is_empty():
				continue
			types_hb.add_child(_make_type_micro_pill(t_str))
		top_r.add_child(types_hb)

		# 3px spacer + 2px separation on each side = 7px clean horizontal gap between dual-type pills and Lv. readout!
		var type_lv_spacer := Control.new()
		type_lv_spacer.name = "TypeToLevelSpacer"
		type_lv_spacer.custom_minimum_size = Vector2(3.0, 0.0)
		type_lv_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_child(type_lv_spacer)

		var lv_lbl := Label.new()
		lv_lbl.name = "PartyLevelLabel"
		lv_lbl.text = "Lv.%d" % lv
		lv_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(lv_lbl, 6, Color("#FFD978"))
		top_r.add_child(lv_lbl)

		# Row 2: Colored HP Bar + numeric HP + Status badge + Pokérus badge
		var hp_r := HBoxContainer.new()
		hp_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_r.add_theme_constant_override("separation", 3)
		info_vb.add_child(hp_r)

		var hp_ratio := clampf(float(cur_hp) / float(max_hp), 0.0, 1.0)
		var hp_col := HD2DMenuIcons.COL_HP_GREEN if hp_ratio > 0.50 else (HD2DMenuIcons.COL_HP_YELLOW if hp_ratio > 0.20 else HD2DMenuIcons.COL_HP_RED)
		var hp_bar := ProgressBar.new()
		hp_bar.min_value = 0.0
		hp_bar.max_value = float(max_hp)
		hp_bar.value = float(cur_hp)
		hp_bar.show_percentage = false
		hp_bar.custom_minimum_size = Vector2(54.0, 5.0)
		hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_bar.add_theme_stylebox_override("background", MesozoicUIStyle.make_chamfered_card_9slice(Color("#0A0B0F"), Color("#6A4B2B"), 0, 0, 0, true))
		var hp_fill_sb := StyleBoxFlat.new()
		hp_fill_sb.bg_color = hp_col
		hp_fill_sb.border_color = hp_col.lightened(0.30)
		hp_fill_sb.border_width_top = 1
		hp_fill_sb.border_width_bottom = 0
		hp_fill_sb.border_width_left = 0
		hp_fill_sb.border_width_right = 0
		hp_fill_sb.anti_aliasing = false
		hp_bar.add_theme_stylebox_override("fill", hp_fill_sb)
		hp_r.add_child(hp_bar)

		var hp_txt := Label.new()
		hp_txt.text = "%d/%d" % [cur_hp, max_hp]
		hp_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(hp_txt, 6, Color("#f5eedc"))
		hp_r.add_child(hp_txt)

		if cur_hp <= 0 or not status_str.is_empty():
			var st_badge := HD2DMenuIcons.make_status_badge_node("FNT" if cur_hp <= 0 else status_str, pixel_font, true)
			if st_badge != null:
				hp_r.add_child(st_badge)

		var pkrs_st := int(member.get("pokerus_state", 0))
		var pkrs_badge := HD2DMenuIcons.make_pokerus_badge_node(pkrs_st, pixel_font, true)
		if pkrs_badge != null:
			hp_r.add_child(pkrs_badge)

		# Fusion & Dual-Variant (BADASS / REF) micro-badge on fused party cards
		var fus_badge := MesozoicUIStyle.make_fusion_variant_badge(member, pixel_font, true)
		if fus_badge != null:
			hp_r.add_child(fus_badge)

		# Row 3: Thin blue EXP bar
		var next_exp := maxi(1, GameState.get_exp_for_next_level(lv))
		var cur_exp := clampi(int(member.get("exp", 0)), 0, next_exp)
		var exp_bar := ProgressBar.new()
		exp_bar.min_value = 0.0
		exp_bar.max_value = float(next_exp)
		exp_bar.value = float(cur_exp)
		exp_bar.show_percentage = false
		exp_bar.custom_minimum_size = Vector2(0.0, 2.0)
		exp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		exp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		exp_bar.add_theme_stylebox_override("background", HD2DMenuIcons.make_panel_style(Color(0.05, 0.06, 0.09, 0.90), Color(0, 0, 0, 0), 0, 0, 0, 0, false))
		exp_bar.add_theme_stylebox_override("fill", HD2DMenuIcons.make_panel_style(HD2DMenuIcons.COL_EXP_BLUE, Color(0, 0, 0, 0), 0, 0, 0, 0, false))
		info_vb.add_child(exp_bar)

	var idx_cap := slot_idx
	btn.pressed.connect(func() -> void: _on_party_card_clicked(idx_cap, btn))
	return btn


func _on_party_card_highlight(card_btn: Button, active: bool) -> void:
	if not is_instance_valid(card_btn) or card_btn.is_queued_for_deletion() or not card_btn.is_inside_tree():
		return
	var is_swap := bool(card_btn.get_meta("is_swap_src", false))
	var want_hi := active or is_swap
	var icon_box := card_btn.find_child("PartyPortraitSocket", true, false) as PanelContainer
	if is_instance_valid(icon_box):
		var sb := (card_btn.get_meta("sock_sb_hi") if want_hi else card_btn.get_meta("sock_sb_norm")) as StyleBox
		if sb != null:
			icon_box.add_theme_stylebox_override("panel", sb)
	var sock_glow := card_btn.find_child("PartyPortraitGlow", true, false) as _PartyPortraitGlow
	if is_instance_valid(sock_glow):
		sock_glow.highlighted = want_hi
		sock_glow.queue_redraw()


func _on_party_card_mouse_exited(card_btn: Button) -> void:
	if not is_instance_valid(card_btn) or card_btn.is_queued_for_deletion() or not card_btn.is_inside_tree():
		return
	_on_party_card_highlight(card_btn, card_btn.has_focus())


func _on_party_card_clicked(slot_idx: int, card_btn: Button) -> void:
	if slot_idx < 0 or slot_idx >= GameState.party.size():
		return
	if _item_move_source_idx >= 0:
		var m_src := _item_move_source_idx
		_item_move_source_idx = -1
		if m_src != slot_idx:
			var m_res := GameState.move_party_held_item(m_src, slot_idx, true)
			if bool(m_res.get("ok", false)):
				if AudioManager != null:
					AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
				var mv_nm := str(m_res.get("moved_item", "")).replace("_", " ").capitalize()
				var sw_nm := str(m_res.get("swapped_item", "")).replace("_", " ").capitalize()
				_set_footer_status(("Swapped %s <-> %s!" % [mv_nm, sw_nm]) if not sw_nm.is_empty() else ("Moved %s to %s!" % [mv_nm, str(m_res.get("to_name", "Partner"))]))
			else:
				_set_footer_status("Could not move item to that slot.")
		else:
			_set_footer_status("")
		_refresh_party()
		return
	if _swap_source_idx >= 0:
		var src := _swap_source_idx
		_swap_source_idx = -1
		if src != slot_idx and GameState.swap_party_positions(src, slot_idx, false):
			if AudioManager != null:
				AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
			_set_footer_status("Swapped party order!")
		else:
			_set_footer_status("")
		_refresh_party()
		return
	_open_party_popover(slot_idx, card_btn)


func _can_split_partner(member: Dictionary) -> bool:
	# Event creatures without stored parents must not generate free partners.
	if member.get("is_triple_fused", false):
		var parents: Variant = member.get("original_parent_snapshots")
		return parents is Array and parents.size() == 3 and parents.all(
			func(p: Variant) -> bool: return p is Dictionary and not p.is_empty())
	return bool(member.get("is_fused", false)) \
		and member.get("original_head_snapshot") is Dictionary and not member.original_head_snapshot.is_empty() \
		and member.get("original_body_snapshot") is Dictionary and not member.original_body_snapshot.is_empty()


func _open_party_popover(slot_idx: int, anchor_btn: Button, confirm_split: bool = false) -> void:
	if not is_instance_valid(_popover_panel) or slot_idx < 0 or slot_idx >= GameState.party.size():
		return
	var member: Dictionary = GameState.party[slot_idx]
	if bool(member.get("is_egg", false)):
		_set_footer_status("Egg is warming in your party.")
		return
	_popover_party_idx = slot_idx
	for ch in _popover_panel.get_children():
		_popover_panel.remove_child(ch)
		ch.queue_free()

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	_popover_panel.add_child(vb)

	var d_name := str(member.get("display_name", "PARTNER")).to_upper().left(12)
	var hdr := Label.new()
	hdr.text = d_name
	_style_label(hdr, 6, HD2DMenuIcons.COL_AMBER_FOCUS)
	vb.add_child(hdr)

	var held_item := str(member.get("held_item", "")).strip_edges().to_lower()
	var item_label := "TAKE ITEM" if not held_item.is_empty() else "GIVE ITEM"
	var idx_c := slot_idx
	var cb_summary := func() -> void:
		_close_party_popover()
		open_summary(idx_c)
	var cb_swap := func() -> void:
		_close_party_popover()
		_swap_source_idx = idx_c
		_set_footer_status("Pick slot to swap with %s" % d_name)
		_refresh_party()
	var cb_item := func() -> void:
		_close_party_popover()
		if not held_item.is_empty():
			var taken := GameState.unequip_held_item_to_bag(idx_c, false)
			if not taken.is_empty():
				if AudioManager != null:
					AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
				_set_footer_status("Took %s!" % taken.replace("_", " ").capitalize())
				_refresh_party()
		else:
			var bp := open_bag()
			bp.selected_party_index = idx_c
			bp.set_pocket(3)
	var cb_heal := func() -> void:
		_close_party_popover()
		_quick_heal_or_open_bag(idx_c)
	var cb_lead := func() -> void:
		_close_party_popover()
		if idx_c > 0 and GameState.swap_party_positions(idx_c, 0, false):
			if AudioManager != null:
				AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
			_set_footer_status("%s is now Party Lead!" % d_name)
			_refresh_party()
	var cb_move_item := func() -> void:
		_close_party_popover()
		_item_move_source_idx = idx_c
		_set_footer_status("Pick partner to receive %s's item" % d_name)
		_refresh_party()
	var actions: Array[Dictionary] = [
		{ "label": "SUMMARY", "cb": cb_summary },
	]
	if slot_idx > 0:
		actions.append({ "label": "SET AS LEAD", "cb": cb_lead })
	actions.append({ "label": "SWAP POSITION", "cb": cb_swap })
	actions.append({ "label": item_label, "cb": cb_item })
	if not held_item.is_empty() and GameState.party.size() >= 2:
		actions.append({ "label": "MOVE ITEM", "cb": cb_move_item })
	actions.append({ "label": "HEAL", "cb": cb_heal })
	if _can_split_partner(member):
		if confirm_split:
			hdr.text = "SPLIT " + d_name.left(9) + "?"
			var split_note := Label.new()
			split_note.text = "Extra partners\ngo to AmberBox\nif party is full."
			_style_label(split_note, 5, HD2DMenuIcons.COL_AMBER_FOCUS)
			vb.add_child(split_note)
			var cb_split := func() -> void:
				_close_party_popover()
				if idx_c >= GameState.party.size() or not is_same(GameState.party[idx_c], member) or not _can_split_partner(member):
					_set_footer_status("Party changed. Select the fusion again.")
					return
				var result := GameState.unfuse_party_member(idx_c)
				_refresh_party()
				_set_footer_status("Partners separated." if result.get("ok", false) else "Could not restore partners.")
			actions.clear()
			actions.append({ "label": "CANCEL", "cb": _close_party_popover })
			actions.append({ "label": "CONFIRM SPLIT", "cb": cb_split })
		else:
			var cb_ask_split := func() -> void:
				_open_party_popover(idx_c, anchor_btn, true)
			actions.append({ "label": "SPLIT FUSION", "cb": cb_ask_split })
	var pop_btns: Array[Control] = []
	for act in actions:
		var ab := Button.new()
		ab.text = str(act["label"])
		ab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		ab.custom_minimum_size = Vector2(80.0, 14.0)
		ab.add_theme_font_size_override("font_size", 5)
		if pixel_font != null:
			ab.add_theme_font_override("font", pixel_font)
		ab.pressed.connect(act["cb"] as Callable)
		vb.add_child(ab)
		pop_btns.append(ab)

	UIFocusHelper.ensure_focus_mode_all(pop_btns)
	UIFocusHelper.wire_vertical_list(pop_btns, true)

	var pop_h := clampf(28.0 + float(actions.size()) * 16.5, 92.0, 148.0)
	var anchor_y := anchor_btn.global_position.y if is_instance_valid(anchor_btn) else (32.0 + float(slot_idx) * 28.0)
	_popover_panel.position = Vector2(184.0, clampf(anchor_y, 10.0, 214.0 - pop_h))
	_popover_panel.size = Vector2(86.0, pop_h)
	_popover_panel.visible = true
	if not pop_btns.is_empty():
		(pop_btns[0] as Button).grab_focus()


func _close_party_popover() -> void:
	_popover_party_idx = -1
	if is_instance_valid(_popover_panel):
		_popover_panel.visible = false


func _quick_heal_or_open_bag(party_idx: int) -> void:
	if party_idx < 0 or party_idx >= GameState.party.size():
		return
	var mon: Dictionary = GameState.party[party_idx]
	var cur_hp := int(mon.get("hp", 0))
	var max_hp := maxi(1, int(mon.get("max_hp", 1)))
	var cur_st := str(mon.get("status", "")).strip_edges().to_lower()
	if cur_hp >= max_hp and cur_st.is_empty():
		_set_footer_status("%s is already healthy!" % str(mon.get("display_name", "Partner")))
		return
	# Smart Pokémon quick-heal: cure status ailments first if statused, or revive if fainted, else Potion!
	if cur_hp > 0 and not cur_st.is_empty():
		for cure_id in ["antidote", "full_heal", "full_restore", "amber_nectar"]:
			if int(GameState.bag.get(cure_id, 0)) > 0:
				var cres := GameState.use_recovery_item(party_idx, cure_id, true)
				if bool(cres.get("ok", false)):
					if AudioManager != null:
						AudioManager.play_sfx("stat_up", 0.02, -2.0)
					_set_footer_status("Cured with %s!" % cure_id.replace("_", " ").capitalize())
					_refresh_party()
					return
		for b_id in ["pecha_berry", "lum_berry"]:
			if int(GameState.bag.get(b_id, 0)) > 0:
				var bres := GameState.use_berry_item(party_idx, b_id, true)
				if bool(bres.get("ok", false)):
					if AudioManager != null:
						AudioManager.play_sfx("stat_up", 0.02, -2.0)
					_set_footer_status("Cured with %s!" % b_id.replace("_", " ").capitalize())
					_refresh_party()
					return
	for med_id in ["potion", "super_potion", "hyper_potion", "amber_nectar", "full_restore", "revive", "max_revive"]:
		if int(GameState.bag.get(med_id, 0)) > 0:
			var res := GameState.use_recovery_item(party_idx, med_id, true)
			if bool(res.get("ok", false)):
				if AudioManager != null:
					AudioManager.play_sfx("stat_up", 0.02, -2.0)
				_set_footer_status("Used %s!" % med_id.replace("_", " ").capitalize())
				_refresh_party()
				return
	var bp := open_bag()
	bp.selected_party_index = party_idx
	bp.set_pocket(0)


func _quick_save_game() -> void:
	if GameState.save_game():
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.0, -1.0)
		_set_footer_status("★ SAVED TO SLOT %d!" % (GameState.active_save_slot + 1))
	else:
		_set_footer_status("Save failed.")


func open_save_slots_modal() -> SaveSlotsModal:
	if is_instance_valid(_save_slots_popup):
		return _save_slots_popup
	_close_party_popover()
	if AudioManager != null:
		AudioManager.play_ui_sfx("confirm")
	var modal := SaveSlotsModal.new()
	modal.configure("pause_save_load", GameState.active_save_slot)
	modal.slot_saved.connect(func(slot_idx: int) -> void:
		_refresh_header()
		_set_footer_status("★ SAVED TO SLOT %d!" % (slot_idx + 1))
	)
	modal.load_slot_requested.connect(_on_load_slot_from_pause)
	modal.closed.connect(func() -> void:
		_save_slots_popup = null
		_refresh_header()
		var save_btn := _root_control.find_child("DrawerBtn_save_game", true, false) as Button if is_instance_valid(_root_control) else null
		if is_instance_valid(save_btn):
			save_btn.grab_focus()
	)
	_save_slots_popup = modal
	add_child(modal)
	return modal


func _on_load_slot_from_pause(slot_idx: int) -> void:
	_save_slots_popup = null
	var loaded_ok := GameState.load_autosave() if slot_idx == GameState.AUTOSAVE_SLOT_INDEX else GameState.load_game(GameState.get_save_slot_path(slot_idx))
	if not loaded_ok:
		_set_footer_status("Could not load Auto-Save." if slot_idx == GameState.AUTOSAVE_SLOT_INDEX else ("Could not load Slot %d." % (slot_idx + 1)))
		return
	var target_scene := GameState.last_saved_scene_path
	if target_scene.is_empty() or not ResourceLoader.exists(target_scene):
		target_scene = GameState.resolve_scene_path_for_zone(GameState.current_zone_id)
	if target_scene.is_empty():
		target_scene = "res://scenes/overworld/basalt_haven.tscn"
	GameState.pending_warp_spawn_id = ""
	if not GameState.last_saved_position.is_zero_approx():
		var fdir := GameState.player_facing if GameState.player_facing.length_squared() > 0.01 else Vector2.DOWN
		GameState.snapshot_overworld_return_state(target_scene, GameState.last_saved_position, fdir)
	close_menu()
	save_slot_loaded.emit(slot_idx, target_scene)
	if perform_scene_transitions:
		await GameState.transition_to_scene(target_scene, "", 0.26)


func open_return_to_title_confirm() -> CanvasLayer:
	if is_instance_valid(_title_confirm_layer):
		return _title_confirm_layer
	_close_party_popover()
	if AudioManager != null:
		AudioManager.play_ui_sfx("confirm")

	var cl := CanvasLayer.new()
	cl.name = "ReturnToTitleConfirmPopup"
	cl.layer = 92
	cl.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(cl)
	_title_confirm_layer = cl

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	cl.add_child(root)

	MesozoicUIStyle.attach_modal_scrim(root, cl, 0.72)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "ReturnToTitleFrame"
	panel.custom_minimum_size = Vector2(256.0, 96.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 9.0, 10.0, 9.0))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	panel.add_child(vb)

	var hdr := PanelContainer.new()
	hdr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar", 8.0, 2.5, 8.0, 2.5))
	vb.add_child(hdr)

	var title_lbl := Label.new()
	title_lbl.text = "RETURN TO TITLE SCREEN?"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title_lbl, 7, MesozoicUIStyle.COL_AMBER_BRIGHT)
	hdr.add_child(title_lbl)

	var ng_tag := (" · NG+%d" % GameState.ng_plus_cycle) if GameState.ng_plus_cycle > 1 else (" · NG+" if GameState.ng_plus_cycle == 1 else "")
	var desc := Label.new()
	desc.text = "Active Save: SLOT %d%s\nSave your progress before returning to the Title Screen?" % [GameState.active_save_slot + 1, ng_tag]
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(desc, 5, Color("#EFE6D2"))
	vb.add_child(desc)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 4)
	vb.add_child(btn_row)

	var save_exit_btn := Button.new()
	save_exit_btn.name = "BtnSaveAndTitle"
	save_exit_btn.text = "SAVE & TITLE"
	save_exit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_exit_btn.custom_minimum_size = Vector2(74.0, 18.0)
	save_exit_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(save_exit_btn, pixel_font, 5, true, false)
	save_exit_btn.pressed.connect(func() -> void: _execute_return_to_title(true))
	btn_row.add_child(save_exit_btn)

	var exit_nosave_btn := Button.new()
	exit_nosave_btn.name = "BtnTitleNoSave"
	exit_nosave_btn.text = "NO SAVE"
	exit_nosave_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exit_nosave_btn.custom_minimum_size = Vector2(66.0, 18.0)
	exit_nosave_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(exit_nosave_btn, pixel_font, 5, false, true)
	exit_nosave_btn.pressed.connect(func() -> void: _execute_return_to_title(false))
	btn_row.add_child(exit_nosave_btn)

	var cancel_btn := Button.new()
	cancel_btn.name = "BtnCancelTitle"
	cancel_btn.text = "CANCEL"
	cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_btn.custom_minimum_size = Vector2(56.0, 18.0)
	cancel_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(cancel_btn, pixel_font, 5, false, false)
	cancel_btn.pressed.connect(_close_title_confirm)
	btn_row.add_child(cancel_btn)

	var row_btns: Array[Control] = [save_exit_btn, exit_nosave_btn, cancel_btn]
	UIFocusHelper.ensure_focus_mode_all(row_btns)
	UIFocusHelper.wire_horizontal_row(row_btns, true)
	save_exit_btn.grab_focus()
	return cl


func _close_title_confirm() -> void:
	if is_instance_valid(_title_confirm_layer):
		_title_confirm_layer.queue_free()
	_title_confirm_layer = null
	if _is_open and is_instance_valid(_root_control):
		var tb := _root_control.find_child("DrawerBtn_title_menu", true, false) as Button
		if is_instance_valid(tb):
			tb.grab_focus()


func _execute_return_to_title(save_first: bool) -> void:
	if save_first:
		GameState.save_game()
	_close_title_confirm()
	close_menu()
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.0, -2.0)
	title_menu_requested.emit(save_first)
	if perform_scene_transitions:
		await GameState.transition_to_scene("res://ui/title_screen.tscn", "", 0.28)


func open_trainer_card() -> CanvasLayer:
	if is_instance_valid(_trainer_card_layer):
		return _trainer_card_layer
	var cl := CanvasLayer.new()
	cl.name = "TrainerCardPopup"
	cl.layer = 76
	cl.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(cl)
	_trainer_card_layer = cl

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var th := HD2DMenuIcons.load_hd2d_theme()
	if th != null:
		root.theme = th
	cl.add_child(root)

	var dim := TextureRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.texture = HD2DMenuIcons.make_vignette_texture()
	dim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dim.stretch_mode = TextureRect.STRETCH_SCALE
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(316.0, 178.0)
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(9, 7, true))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var title := Label.new()
	var tn := str(GameState.trainer_name).strip_edges().to_upper()
	if tn.is_empty() or tn == "SCOUT":
		tn = "AURORA"
	title.text = "TRAINER CARD  —  %s" % tn
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 8, HD2DMenuIcons.COL_AMBER_FOCUS)
	hdr.add_child(title)
	var close_b := Button.new()
	close_b.text = "BACK [ESC]"
	close_b.add_theme_font_size_override("font_size", 5)
	close_b.pressed.connect(_close_trainer_card)
	hdr.add_child(close_b)

	var counts: Dictionary = GameState.get_paleodex_counts()
	var medals_s: Dictionary = EpochMedalManager.get_completion_summary()
	var mission_cnt: int = MissionManager.get_total_completed_count() if MissionManager != null else 0
	var card_body := HBoxContainer.new()
	card_body.add_theme_constant_override("separation", 8)
	vb.add_child(card_body)

	var portrait_frame := PanelContainer.new()
	portrait_frame.custom_minimum_size = Vector2(48.0, 54.0)
	portrait_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_bronze", 4.0, 4.0, 4.0, 4.0))
	card_body.add_child(portrait_frame)
	var p_tex := BW2SpriteAtlas.load_tex(GameState.get_trainer_portrait_path())
	var p_rect := TextureRect.new()
	p_rect.name = "TrainerCardPortrait"
	p_rect.texture = p_tex
	p_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p_rect.custom_minimum_size = Vector2(42.0, 48.0)
	portrait_frame.add_child(p_rect)

	var ng_card_tag := (" · NG+%d" % GameState.ng_plus_cycle) if GameState.ng_plus_cycle > 1 else (" · NEW GAME+" if GameState.ng_plus_cycle == 1 else "")
	var stats := Label.new()
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.text = "Trainer: %s (%s)   |   File: SLOT %d%s\nPokédollars: %s   |   Paleodex: %d Caught / %d Seen (★%d Shiny)\nApex Emblems: %d / %d   |   Epoch Medals: %d / %d   |   Guild Missions: %d" % [
		tn,
		GameState.trainer_gender.to_upper(),
		GameState.active_save_slot + 1,
		ng_card_tag,
		_format_credits(GameState.wallet),
		int(counts["caught"]), int(counts["seen"]), int(counts["shiny"]),
		GameState.cleared_apex_trials.size(), GameState.APEX_TRIALS.size(),
		int(medals_s["unlocked"]), int(medals_s["total"]),
		mission_cnt,
	]
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(stats, 6, HD2DMenuIcons.COL_IVORY)
	card_body.add_child(stats)

	# Unlocked Field Traversal Rig Gear Section
	var rig_panel := PanelContainer.new()
	rig_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rig_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 4.0, 6.0, 4.0))
	vb.add_child(rig_panel)
	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 2)
	rig_panel.add_child(rvb)
	var r_hdr := Label.new()
	r_hdr.text = "FIELD TRAVERSAL RIG GEAR"
	_style_label(r_hdr, 6, HD2DMenuIcons.COL_AMBER_FOCUS)
	rvb.add_child(r_hdr)
	for gid in ["sonic_breaker", "thermal_skimmer", "conduit_grapple"]:
		var meta: Dictionary = GameState.get_field_gear_data(gid)
		var unlocked := GameState.has_field_gear(gid)
		var gl := Label.new()
		gl.text = "%s %s — %s" % [
			"◆" if unlocked else "◇",
			str(meta.get("display_name", gid)).to_upper(),
			"UNLOCKED" if unlocked else "LOCKED",
		]
		_style_label(gl, 5, HD2DMenuIcons.COL_IVORY if unlocked else HD2DMenuIcons.COL_MUTED_TEXT)
		rvb.add_child(gl)

	# Sub-launches: Epoch Medals, Research Board & Battle Guide!
	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 5)
	vb.add_child(sub_row)

	var medals_b := Button.new()
	medals_b.text = "EPOCH MEDALS"
	medals_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	medals_b.add_theme_font_size_override("font_size", 6)
	medals_b.pressed.connect(func() -> void:
		_close_trainer_card()
		open_medals()
	)
	sub_row.add_child(medals_b)

	var res_b := Button.new()
	res_b.text = "RESEARCH BOARD"
	res_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res_b.add_theme_font_size_override("font_size", 6)
	res_b.pressed.connect(func() -> void:
		_close_trainer_card()
		open_research_board()
	)
	sub_row.add_child(res_b)

	var guide_b := Button.new()
	guide_b.text = "BATTLE GUIDE"
	guide_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guide_b.add_theme_font_size_override("font_size", 6)
	guide_b.pressed.connect(func() -> void:
		_close_trainer_card()
		_open_battle_manual(0)
	)
	sub_row.add_child(guide_b)

	var row_ctrl: Array[Control] = [medals_b, res_b, guide_b, close_b]
	UIFocusHelper.ensure_focus_mode_all(row_ctrl)
	UIFocusHelper.wire_horizontal_row(row_ctrl, true)
	medals_b.grab_focus()
	return cl


func _close_trainer_card() -> void:
	if is_instance_valid(_trainer_card_layer):
		_trainer_card_layer.queue_free()
	_trainer_card_layer = null


func _open_vitamin_popup(party_index: int) -> void:
	if is_instance_valid(_vitamin_popup):
		return
	if party_index < 0 or party_index >= GameState.party.size():
		return
	var popup := VitaminItemPopup.new(party_index, pixel_font)
	_vitamin_popup = popup
	add_child(popup)
	await popup.closed
	if is_instance_valid(popup):
		popup.queue_free()
	if _vitamin_popup == popup:
		_vitamin_popup = null
	_refresh_party()


func _open_move_reminder_popup(party_index: int) -> void:
	if is_instance_valid(_move_reminder_popup):
		return
	if party_index < 0 or party_index >= GameState.party.size():
		return
	var popup := MoveReminderPopup.new(party_index, pixel_font)
	_move_reminder_popup = popup
	add_child(popup)
	await popup.closed
	if is_instance_valid(popup):
		popup.queue_free()
	if _move_reminder_popup == popup:
		_move_reminder_popup = null
	_refresh_party()


func _open_mint_popup(party_index: int) -> void:
	if _mint_popup != null and is_instance_valid(_mint_popup):
		return
	if party_index < 0 or party_index >= GameState.party.size():
		return
	var popup := MintItemPopup.new()
	popup.setup(party_index, pixel_font)
	popup.closed.connect(_on_mint_popup_closed)
	_mint_popup = popup
	add_child(popup)


func _on_mint_popup_closed() -> void:
	_mint_popup = null
	_refresh_party()


func _open_paleodex() -> void:
	if is_instance_valid(_paleodex_popup):
		return
	var popup := PaleodexPopup.new(pixel_font)
	_paleodex_popup = popup
	add_child(popup)
	await popup.closed
	if is_instance_valid(popup):
		popup.queue_free()
	if _paleodex_popup == popup:
		_paleodex_popup = null
	_refresh_header()


func _open_battle_manual(start_tab: int = 0) -> void:
	if is_instance_valid(_battle_manual_popup):
		return
	_battle_manual_popup = BattleManualPopup.new(start_tab, pixel_font)
	add_child(_battle_manual_popup)
	await _battle_manual_popup.closed
	_battle_manual_popup = null


func _open_world_map() -> void:
	if is_instance_valid(_world_map_popup):
		return
	var was_paused := get_tree() != null and get_tree().paused
	if get_tree() != null:
		get_tree().paused = true
	if ResourceLoader.exists("res://ui/WorldMapUI.tscn"):
		var map_ps := ResourceLoader.load("res://ui/WorldMapUI.tscn") as PackedScene
		_world_map_popup = (map_ps.instantiate() as CanvasLayer) if map_ps != null else WorldMapUI.new()
	else:
		_world_map_popup = WorldMapUI.new()
	add_child(_world_map_popup)
	await _world_map_popup.closed
	_world_map_popup = null
	if not _is_open and not was_paused and get_tree() != null:
		get_tree().paused = false


func open_summary(party_idx: int = 0) -> CreatureSummaryPopup:
	if is_instance_valid(_summary_popup):
		return _summary_popup
	_summary_popup = SummaryScreen.new()
	_summary_popup.setup(party_idx, pixel_font)
	_summary_popup.closed.connect(func() -> void:
		_summary_popup = null
		_refresh_party()
		_restore_pause_focus()
	)
	add_child(_summary_popup)
	return _summary_popup


func open_bag() -> BagPopup:
	if is_instance_valid(_bag_popup):
		return _bag_popup
	if is_instance_valid(_root_control):
		_root_control.visible = false
	_bag_popup = BagUI.new()
	_bag_popup.pixel_font = pixel_font
	_bag_popup.closed.connect(func() -> void:
		_bag_popup = null
		if _is_open and is_instance_valid(_root_control):
			_root_control.visible = true
		_refresh_party()
		_refresh_header()
		_restore_pause_focus()
	)
	add_child(_bag_popup)
	return _bag_popup


func open_shop() -> TradingPostShopPopup:
	if is_instance_valid(_shop_popup):
		return _shop_popup
	if is_instance_valid(_root_control):
		_root_control.visible = false
	_shop_popup = TradingPostShopPopup.new()
	_shop_popup.pixel_font = pixel_font
	_shop_popup.closed.connect(func() -> void:
		_shop_popup = null
		if _is_open and is_instance_valid(_root_control):
			_root_control.visible = true
		_refresh_party()
		_refresh_header()
		_restore_pause_focus()
	)
	add_child(_shop_popup)
	return _shop_popup


func open_research_board() -> ResearchBoardPopup:
	if is_instance_valid(_research_popup):
		return _research_popup
	_research_popup = ResearchBoardPopup.new()
	_research_popup.pixel_font = pixel_font
	_research_popup.closed.connect(func() -> void:
		_research_popup = null
		_refresh_party()
		_refresh_header()
		_restore_pause_focus()
	)
	add_child(_research_popup)
	return _research_popup


func open_mission_log() -> MissionLogUI:
	if is_instance_valid(_mission_log_popup):
		return _mission_log_popup
	_mission_log_popup = MissionLogUI.new()
	_mission_log_popup.pixel_font = pixel_font
	var was_paused := get_tree() != null and get_tree().paused
	if get_tree() != null:
		get_tree().paused = true
	_mission_log_popup.closed.connect(func() -> void:
		_mission_log_popup = null
		_refresh_header()
		if _is_open:
			_restore_pause_focus()
		elif not was_paused and get_tree() != null:
			get_tree().paused = false
	)
	add_child(_mission_log_popup)
	return _mission_log_popup


func open_medals() -> EpochMedalsPopup:
	if is_instance_valid(_medals_popup):
		return _medals_popup
	_medals_popup = EpochMedalsPopup.new(pixel_font)
	_medals_popup.closed.connect(func() -> void:
		_medals_popup = null
		_restore_pause_focus()
	)
	add_child(_medals_popup)
	return _medals_popup


func open_settings() -> OptionsMenu:
	if is_instance_valid(_settings_popup):
		return _settings_popup
	if is_instance_valid(_root_control):
		_root_control.visible = false
	var opt_ps := ResourceLoader.load("res://ui/options_menu.tscn") as PackedScene
	_settings_popup = (opt_ps.instantiate() as OptionsMenu) if opt_ps != null else OptionsMenu.new()
	_settings_popup.closed.connect(func() -> void:
		_settings_popup = null
		if _is_open and is_instance_valid(_root_control):
			_root_control.visible = true
		_refresh_header()
		_restore_pause_focus()
	)
	add_child(_settings_popup)
	return _settings_popup


func _restore_pause_focus() -> void:
	if not _is_open or not is_instance_valid(_root_control) or not _root_control.visible:
		return
	if not _drawer_buttons.is_empty() and is_instance_valid(_drawer_buttons[0]):
		_drawer_buttons[0].grab_focus()
		_update_drawer_focus_arrows(0)


func _is_parent_indoor_scene() -> bool:
	var par := get_parent()
	if par == null:
		return false
	if par.is_in_group("building_interiors"):
		return true
	return (par is BuildingInterior) or (par is HubInteriorBase)


func open_camp(force_allow: bool = false) -> CampBondingUI:
	if is_instance_valid(_camp_popup):
		return _camp_popup
	if not force_allow:
		if _is_parent_indoor_scene():
			_set_footer_status("Cannot set up camp indoors!")
			return null
		if not CampBondingUI.can_camp_in_zone(GameState.current_zone_id):
			_set_footer_status("Camp only on outdoor routes!")
			return null
	if GameState.party.is_empty():
		_set_footer_status("You need a partner before setting up camp!")
		return null
	var camp_ps := ResourceLoader.load("res://ui/camp_bonding_ui.tscn") as PackedScene
	_camp_popup = (camp_ps.instantiate() as CampBondingUI) if camp_ps != null else CampBondingUI.new()
	_camp_popup.pixel_font = pixel_font
	_camp_popup.camp_closed.connect(func() -> void:
		_camp_popup = null
		_refresh_party()
	)
	add_child(_camp_popup)
	return _camp_popup


func open_aspect_forge(party_idx: int = 0, start_tab: int = 0) -> AspectAttunementModal:
	if is_instance_valid(_aspect_forge_popup):
		return _aspect_forge_popup
	if GameState == null or GameState.party.is_empty():
		_set_footer_status("Obtain a partner before opening the Aspect Forge!")
		return null
	if is_instance_valid(_root_control):
		_root_control.visible = false
	_aspect_forge_popup = AspectAttunementModal.new()
	_aspect_forge_popup.setup(party_idx, start_tab)
	_aspect_forge_popup.customization_applied.connect(func(summary: String) -> void:
		_refresh_party()
		_set_footer_status(summary)
	)
	_aspect_forge_popup.closed.connect(func() -> void:
		_aspect_forge_popup = null
		if _is_open and is_instance_valid(_root_control):
			_root_control.visible = true
		_refresh_party()
		_refresh_header()
		_restore_pause_focus()
	)
	add_child(_aspect_forge_popup)
	return _aspect_forge_popup


func open_portable_amberbox() -> AmberBoxUI:
	if is_instance_valid(_portable_box_popup):
		return _portable_box_popup
	if is_instance_valid(_root_control):
		_root_control.visible = false
	var box := AmberBoxUI.new()
	box.pixel_font = pixel_font
	box.initial_mode = "quick"
	_portable_box_popup = box
	box.closed.connect(func() -> void:
		if is_instance_valid(box):
			box.queue_free()
		if _portable_box_popup == box:
			_portable_box_popup = null
		if _is_open and is_instance_valid(_root_control):
			_root_control.visible = true
		_refresh_party()
		_refresh_header()
		_restore_pause_focus()
	)
	add_child(box)
	return box


func _trigger_quick_heal() -> void:
	var res: Dictionary = AspectAttunementManager.smart_quick_heal_party()
	var msg := str(res.get("message", "Party already at full HP!"))
	if AudioManager != null:
		AudioManager.play_ui_sfx("heal" if bool(res.get("ok", false)) else "menu_select")
	_refresh_party()
	_set_footer_status(msg)


func _refresh_qol_telemetry() -> void:
	if not is_instance_valid(_qol_telemetry_lbl):
		return
	var cap_lv: int = DifficultyManager.get_active_soft_level_cap()
	var rp: int = BattleTowerManager.DEFAULT_RANKED_RATING
	if GameState != null and GameState.tower_run is Dictionary:
		rp = maxi(BattleTowerManager.DEFAULT_RANKED_RATING, int(GameState.tower_run.get("ranked_rating", BattleTowerManager.DEFAULT_RANKED_RATING)))
	var tier_name := str(BattleTowerManager.get_ranked_tier_info(rp).get("name", "BRONZE II"))
	var short_tier := tier_name.replace("BRONZE ", "BRZ ").replace("SILVER ", "SLV ").replace("GOLD ", "GLD ").replace("PLATINUM ", "PLT ").replace("AMBER MASTER", "MASTER").replace("APEX SOVEREIGN", "APEX")
	var crests: int = GameState.cleared_apex_trials.size() if GameState != null else 0
	if GameState != null and GameState.has_shiny_charm():
		_qol_telemetry_lbl.text = "✦ SHINY CHARM · CAP %d · %s" % [cap_lv, short_tier]
	else:
		_qol_telemetry_lbl.text = "✦ CAP %d · %s · %d/8 CRESTS" % [cap_lv, short_tier, crests]


func get_dev_console() -> DevDebugConsole:
	return _dev_console if is_instance_valid(_dev_console) else null


func _style_label(lbl: Label, font_size: int, color: Color) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.04, 0.85))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)


# ==============================================================================
# Inner Class: MintItemPopup (Layer 75) — Preserved for Legacy Callers
# ==============================================================================

class MintItemPopup extends CanvasLayer:
	signal closed

	var _party_index: int = -1
	var _font: Font = null
	var _member_header: Label
	var _nature_label: Label
	var _mint_list: VBoxContainer
	var _feedback_label: Label

	func setup(party_index: int, font_res: Font = null) -> void:
		_party_index = party_index
		_font = font_res

	func _ready() -> void:
		layer = 75
		process_mode = Node.PROCESS_MODE_ALWAYS
		_build_ui()
		_refresh_mints()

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
		backdrop.color = Color(0.0, 0.0, 0.0, 0.56)
		backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(backdrop)

		var margin := MarginContainer.new()
		margin.set_anchors_preset(Control.PRESET_FULL_RECT)
		margin.add_theme_constant_override("margin_left", 24)
		margin.add_theme_constant_override("margin_right", 24)
		margin.add_theme_constant_override("margin_top", 16)
		margin.add_theme_constant_override("margin_bottom", 16)
		add_child(margin)

		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 8.0, 6.0, 8.0, 6.0))
		margin.add_child(panel)

		var vbox := VBoxContainer.new()
		vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vbox.add_theme_constant_override("separation", 4)
		panel.add_child(vbox)

		var header := HBoxContainer.new()
		header.add_theme_constant_override("separation", 6)
		vbox.add_child(header)

		_member_header = Label.new()
		_member_header.text = "NATURE MINTS"
		_member_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_apply_lbl(_member_header, 9, HD2DMenuIcons.COL_AMBER_FOCUS)
		header.add_child(_member_header)

		var close_btn := _make_btn("CLOSE")
		close_btn.pressed.connect(close)
		header.add_child(close_btn)

		_nature_label = Label.new()
		_nature_label.text = "Current Nature: Hardy (Neutral)"
		_apply_lbl(_nature_label, 8, HD2DMenuIcons.COL_IVORY)
		vbox.add_child(_nature_label)

		var scroll := ScrollContainer.new()
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		MesozoicUIStyle.style_scroll_container(scroll)
		vbox.add_child(scroll)

		_mint_list = VBoxContainer.new()
		_mint_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_mint_list.add_theme_constant_override("separation", 3)
		scroll.add_child(_mint_list)

		_feedback_label = Label.new()
		_feedback_label.text = "Choose a Mint to reshape stats immediately."
		_apply_lbl(_feedback_label, 7, HD2DMenuIcons.COL_MUTED_TEXT)
		vbox.add_child(_feedback_label)

	func _refresh_mints() -> void:
		if _party_index < 0 or _party_index >= GameState.party.size():
			return
		var member: Dictionary = GameState.party[_party_index]
		var member_name := str(member.get("display_name", "CREATURE"))
		var cur_nature := str(member.get("nature", "hardy")).to_lower()
		_member_header.text = "NATURE MINTS — %s" % member_name.to_upper()
		_nature_label.text = "Current Nature: %s" % GameState.get_nature_summary(cur_nature)

		for child in _mint_list.get_children():
			child.queue_free()

		var mint_ids: Array[String] = GameState.get_usable_mint_item_ids()
		if mint_ids.is_empty():
			var none_lbl := Label.new()
			none_lbl.text = "No Nature Mints in your bag."
			none_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_apply_lbl(none_lbl, 8, HD2DMenuIcons.COL_MUTED_TEXT)
			_mint_list.add_child(none_lbl)
			return

		for item_id in mint_ids:
			var mint_nat: String = GameState.get_mint_nature_id(item_id)
			var qty: int = int(GameState.bag.get(item_id, 0))
			var summary: String = GameState.get_nature_summary(mint_nat)
			var can_use: bool = GameState.can_use_nature_mint(_party_index, item_id)

			var row := PanelContainer.new()
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			row.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 5.0, 3.0, 5.0, 3.0))
			_mint_list.add_child(row)

			var hbox := HBoxContainer.new()
			hbox.add_theme_constant_override("separation", 6)
			row.add_child(hbox)

			var lbl := Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.text = "%s Mint  x%d\n%s" % [mint_nat.capitalize(), qty, summary]
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_apply_lbl(lbl, 7, HD2DMenuIcons.COL_IVORY if can_use else HD2DMenuIcons.COL_MUTED_TEXT)
			hbox.add_child(lbl)

			var use_btn := _make_btn("ACTIVE" if not can_use else "USE")
			use_btn.disabled = not can_use
			var captured_item := item_id
			var captured_nat := mint_nat
			use_btn.pressed.connect(func() -> void:
				var res := GameState.use_nature_mint(_party_index, captured_item, true)
				if bool(res.get("ok", false)):
					BattleSFX.play_cue("confirm", self)
					_feedback_label.text = "%s is now %s!" % [member_name, GameState.get_nature_summary(captured_nat)]
					_refresh_mints()
			)
			hbox.add_child(use_btn)

	func _apply_lbl(lbl: Label, sz: int, col: Color) -> void:
		lbl.add_theme_font_size_override("font_size", sz)
		lbl.add_theme_color_override("font_color", col)
		if _font != null:
			lbl.add_theme_font_override("font", _font)

	func _make_btn(label_text: String) -> Button:
		var btn := Button.new()
		btn.text = label_text
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		MesozoicUIStyle.style_bronze_button(btn, _font, 7, false, label_text == "CLOSE")
		return btn


# ==============================================================================
# Inner Class: VitaminItemPopup (Layer 75) — Preserved for Legacy Callers
# ==============================================================================

class VitaminItemPopup extends CanvasLayer:
	signal closed

	var _party_index: int
	var _font: Font
	var _header_label: Label
	var _feedback_label: Label
	var _list_box: VBoxContainer

	func _init(party_index: int, font: Font = null) -> void:
		_party_index = party_index
		_font = font
		layer = 75
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _ready() -> void:
		_build_ui()
		_refresh_list()

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			closed.emit()

	func _build_ui() -> void:
		var root := Control.new()
		root.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(root)

		var dim := ColorRect.new()
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.color = Color(0.03, 0.04, 0.07, 0.65)
		dim.mouse_filter = Control.MOUSE_FILTER_STOP
		root.add_child(dim)

		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(center)

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(310, 0)
		panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 8.0, 6.0, 8.0, 6.0))
		center.add_child(panel)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 5)
		panel.add_child(vbox)

		_header_label = Label.new()
		_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_label(_header_label, 9, HD2DMenuIcons.COL_AMBER_FOCUS)
		vbox.add_child(_header_label)

		_feedback_label = Label.new()
		_feedback_label.text = "Select a Vitamin to boost EVs (+10)."
		_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_label(_feedback_label, 7, HD2DMenuIcons.COL_IVORY)
		vbox.add_child(_feedback_label)

		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(290, 124)
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		MesozoicUIStyle.style_scroll_container(scroll)
		vbox.add_child(scroll)

		_list_box = VBoxContainer.new()
		_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_list_box.add_theme_constant_override("separation", 3)
		scroll.add_child(_list_box)

		var close_btn := _make_button("CLOSE")
		close_btn.pressed.connect(func() -> void: closed.emit())
		vbox.add_child(close_btn)

	func _refresh_list() -> void:
		for child in _list_box.get_children():
			_list_box.remove_child(child)
			child.queue_free()
		if _party_index < 0 or _party_index >= GameState.party.size():
			return
		var member: Dictionary = GameState.party[_party_index]
		var evs := GameState._ensure_member_evs(member)
		var total := GameState.get_total_evs(member)
		var rem := maxi(0, GameState.MAX_TOTAL_EV - total)
		_header_label.text = "%s  —  EVs %d/510 (REM: %d)" % [str(member.get("display_name", "???")).to_upper(), total, rem]

		var owned := GameState.get_usable_vitamin_item_ids()
		if owned.is_empty():
			var empty_lbl := Label.new()
			empty_lbl.text = "NO VITAMINS IN BAG."
			empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_style_label(empty_lbl, 7, HD2DMenuIcons.COL_MUTED_TEXT)
			_list_box.add_child(empty_lbl)
			return
		for item_id in owned:
			var meta: Dictionary = GameState.VITAMINS[item_id]
			var stat_key: String = str(meta["stat"])
			var label_str: String = str(meta["label"])
			var short_str: String = str(meta["short"])
			var qty: int = int(GameState.bag.get(item_id, 0))
			var cur_ev: int = int(evs.get(stat_key, 0))
			var can_use: bool = GameState.can_use_vitamin(_party_index, item_id)
			var row := PanelContainer.new()
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			row.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 5.0, 3.0, 5.0, 3.0))
			_list_box.add_child(row)
			var hbox := HBoxContainer.new()
			hbox.add_theme_constant_override("separation", 6)
			row.add_child(hbox)
			var lbl := Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.text = "%s (+10 %s) x%d  [%d/252]" % [label_str, short_str, qty, cur_ev]
			_style_label(lbl, 7, HD2DMenuIcons.COL_IVORY if can_use else HD2DMenuIcons.COL_MUTED_TEXT)
			hbox.add_child(lbl)
			var use_btn := _make_button("MAX" if not can_use else "USE")
			use_btn.disabled = not can_use
			var captured_id := item_id
			var captured_short := short_str
			use_btn.pressed.connect(func() -> void:
				var res := GameState.use_vitamin(_party_index, captured_id, true)
				if bool(res.get("ok", false)):
					BattleSFX.play_cue("confirm", self)
					_feedback_label.text = "+%d %s EV APPLIED!" % [int(res.get("gained", 0)), captured_short]
					_refresh_list()
			)
			hbox.add_child(use_btn)

	func _style_label(lbl: Label, sz: int, col: Color) -> void:
		lbl.add_theme_font_size_override("font_size", sz)
		lbl.add_theme_color_override("font_color", col)
		if _font != null:
			lbl.add_theme_font_override("font", _font)

	func _make_button(label_text: String) -> Button:
		var btn := Button.new()
		btn.text = label_text
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		MesozoicUIStyle.style_bronze_button(btn, _font, 7, false, label_text == "CLOSE")
		return btn


# ==============================================================================
# Inner Class: MoveReminderPopup (Layer 75) — Preserved for BuildingInterior
# ==============================================================================

class MoveReminderPopup extends CanvasLayer:
	signal closed

	var _party_index: int
	var _font: Font
	var _header_label: Label
	var _feedback_label: Label
	var _preview_label: Label
	var _list_box: VBoxContainer
	var _close_btn: Button
	var _busy: bool = false

	func _init(party_index: int, font: Font = null) -> void:
		_party_index = party_index
		_font = font
		layer = 75
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _ready() -> void:
		MesozoicUIStyle.push_modal_overlay(self)
		_build_ui()
		_refresh_list()

	func _exit_tree() -> void:
		MesozoicUIStyle.pop_modal_overlay(self)

	func _unhandled_input(event: InputEvent) -> void:
		if _busy:
			return
		var is_joy_b := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
		if event.is_action_pressed("ui_cancel") or is_joy_b:
			get_viewport().set_input_as_handled()
			closed.emit()

	func _build_ui() -> void:
		var root := Control.new()
		root.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(root)

		var dim := ColorRect.new()
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.color = Color(0.03, 0.04, 0.07, 0.65)
		dim.mouse_filter = Control.MOUSE_FILTER_STOP
		root.add_child(dim)

		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(center)

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(340, 0)
		panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 8.0, 6.0, 8.0, 6.0))
		center.add_child(panel)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 5)
		panel.add_child(vbox)

		_header_label = Label.new()
		_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_label(_header_label, 9, HD2DMenuIcons.COL_AMBER_FOCUS)
		vbox.add_child(_header_label)

		_feedback_label = Label.new()
		_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_label(_feedback_label, 7, HD2DMenuIcons.COL_IVORY)
		vbox.add_child(_feedback_label)

		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(0, 110)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		MesozoicUIStyle.style_scroll_container(scroll)
		vbox.add_child(scroll)

		_list_box = VBoxContainer.new()
		_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_list_box.add_theme_constant_override("separation", 3)
		scroll.add_child(_list_box)

		_preview_label = Label.new()
		_preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(_preview_label, 7, HD2DMenuIcons.COL_MUTED_TEXT)
		vbox.add_child(_preview_label)

		_close_btn = _make_button("CLOSE")
		_close_btn.pressed.connect(func() -> void:
			if not _busy:
				closed.emit()
		)
		vbox.add_child(_close_btn)

	func _refresh_list() -> void:
		for child in _list_box.get_children():
			_list_box.remove_child(child)
			child.queue_free()
		if _party_index < 0 or _party_index >= GameState.party.size():
			_header_label.text = "MOVE REMINDER"
			var empty_party_lbl := Label.new()
			empty_party_lbl.text = "NO PARTY MEMBERS YET"
			empty_party_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_style_label(empty_party_lbl, 8, HD2DMenuIcons.COL_MUTED_TEXT)
			_list_box.add_child(empty_party_lbl)
			_preview_label.text = ""
			if is_instance_valid(_close_btn):
				_close_btn.call_deferred("grab_focus")
			return
		var member: Dictionary = GameState.party[_party_index]
		_header_label.text = "%s  —  MOVE REMINDER" % str(member.get("display_name", "???")).to_upper()
		var relearnable := GameState.get_relearnable_moves(_party_index)
		if relearnable.is_empty():
			var empty_lbl := Label.new()
			empty_lbl.text = "NO EARLIER MOVES TO RELEARN"
			empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_style_label(empty_lbl, 8, HD2DMenuIcons.COL_MUTED_TEXT)
			_list_box.add_child(empty_lbl)
			_preview_label.text = ""
			if is_instance_valid(_close_btn):
				_close_btn.call_deferred("grab_focus")
			return
		var first_btn: Button = null
		for move_id in relearnable:
			var m := MoveDatabase.get_move(move_id)
			var m_name := m.display_name.to_upper() if m else move_id.replace("_", " ").to_upper()
			var m_type := m.element_type.to_upper() if m else "NORMAL"
			var pwr_str := str(m.power) if (m and m.power > 0) else "--"
			var btn := _make_button("%s  [%s | PWR %s]" % [m_name, m_type, pwr_str])
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.pressed.connect(_on_select_move.bind(move_id))
			btn.focus_entered.connect(_show_move_preview.bind(move_id))
			btn.mouse_entered.connect(_show_move_preview.bind(move_id))
			_list_box.add_child(btn)
			if first_btn == null:
				first_btn = btn
		if first_btn:
			first_btn.grab_focus()
			_show_move_preview(relearnable[0])

	func _on_select_move(move_id: String) -> void:
		if _busy:
			return
		_busy = true
		var learned := await GameState.relearn_party_move(_party_index, move_id, _font)
		_busy = false
		if learned:
			var m := MoveDatabase.get_move(move_id)
			var m_name := m.display_name.to_upper() if m else move_id.replace("_", " ").to_upper()
			_feedback_label.text = "RELEARNED %s!" % m_name
		_refresh_list()

	func _show_move_preview(move_id: String) -> void:
		var m := MoveDatabase.get_move(move_id)
		if m == null:
			_preview_label.text = move_id.replace("_", " ").to_upper()
			return
		var cat := "STATUS"
		match m.category:
			MoveVFXData.Category.PHYSICAL:
				cat = "PHYS"
			MoveVFXData.Category.SPECIAL:
				cat = "SPEC"
		var pwr := str(m.power) if m.power > 0 else "--"
		var acc := "%d%%" % int(round(m.accuracy * 100.0)) if m.accuracy > 0.0 else "SURE"
		_preview_label.text = "%s (%s / %s)  PWR:%s  ACC:%s  CD:%.1fs" % [
			m.display_name.to_upper(), m.element_type.to_upper(), cat, pwr, acc, m.cooldown
		]

	func _make_button(text: String) -> Button:
		var btn := Button.new()
		btn.text = text
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		MesozoicUIStyle.style_bronze_button(btn, _font, 8, false, text == "CLOSE")
		return btn

	func _style_label(lbl: Label, size: int, color: Color) -> void:
		if _font:
			lbl.add_theme_font_override("font", _font)
		lbl.add_theme_font_size_override("font_size", size)
		lbl.add_theme_color_override("font_color", color)


# ==============================================================================
# Carved-Basalt & Amber Type Pills, WASD/E Keyboard Navigation & Corner Decor
# ==============================================================================

func _handle_wasd_e_navigation(keycode: int) -> bool:
	var vp := get_viewport()
	if vp == null:
		return false
	var cur := vp.gui_get_focus_owner()
	if keycode == KEY_E:
		if cur is Button and not (cur as Button).disabled:
			(cur as Button).pressed.emit()
			return true
		return false
	if is_instance_valid(_popover_panel) and _popover_panel.visible:
		var p_btns: Array[Button] = []
		for ch in _popover_panel.find_children("*", "Button", true, false):
			if ch is Button:
				p_btns.append(ch as Button)
		if not p_btns.is_empty():
			var idx := p_btns.find(cur)
			if keycode == KEY_W:
				p_btns[posmod(idx - 1, p_btns.size())].grab_focus()
				return true
			elif keycode == KEY_S:
				p_btns[posmod(idx + 1, p_btns.size())].grab_focus()
				return true
			elif keycode == KEY_A:
				_close_party_popover()
				_focus_party_strip()
				return true
		return false
	var in_party := cur != null and _party_card_buttons.has(cur)
	if keycode == KEY_A:
		_focus_party_strip()
		return true
	elif keycode == KEY_D:
		if not _drawer_buttons.is_empty():
			_drawer_buttons[0].grab_focus()
			_update_drawer_focus_arrows(0)
		return true
	elif keycode == KEY_W or keycode == KEY_S:
		var delta_idx := -1 if keycode == KEY_W else 1
		var list: Array[Button] = _party_card_buttons if in_party else _drawer_buttons
		if not list.is_empty():
			var idx := list.find(cur)
			if idx < 0:
				idx = 0
			var nxt := posmod(idx + delta_idx, list.size())
			list[nxt].grab_focus()
			if not in_party:
				_update_drawer_focus_arrows(nxt)
			return true
	return false


static func _resolve_member_types(member: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var raw_t: Variant = member.get("types", null)
	if raw_t is Array:
		for tv in (raw_t as Array):
			var s := str(tv).strip_edges().capitalize()
			if not s.is_empty() and not out.has(s):
				out.append(s)
	if out.is_empty() and GameState != null:
		var sp_id := str(member.get("species_id", "")).strip_edges().to_lower()
		var sd: Dictionary = GameState.get_species_data(sp_id)
		var st: Variant = sd.get("types", null)
		if st is Array:
			for tv in (st as Array):
				var s := str(tv).strip_edges().capitalize()
				if not s.is_empty() and not out.has(s):
					out.append(s)
		elif sd.has("type"):
			var s := str(sd.get("type", "")).strip_edges().capitalize()
			if not s.is_empty():
				out.append(s)
		elif sd.has("type_1"):
			var s1 := str(sd.get("type_1", "")).strip_edges().capitalize()
			var s2 := str(sd.get("type_2", "")).strip_edges().capitalize()
			if not s1.is_empty():
				out.append(s1)
			if not s2.is_empty() and s2 != s1:
				out.append(s2)
	if out.is_empty():
		out.append("Normal")
	var asp_t := str(member.get("attuned_aspect_type", "")).strip_edges().capitalize()
	if not asp_t.is_empty() and not out.has(asp_t):
		if out.size() >= 2:
			out[1] = asp_t
		else:
			out.append(asp_t)
	return out


func _make_type_micro_pill(type_upper: String) -> PanelContainer:
	const TYPE_COLS: Dictionary = {
		"FIRE": Color("#D84A28"), "WATER": Color("#2E7AD8"), "GRASS": Color("#389648"),
		"ELECTRIC": Color("#CFA018"), "ROCK": Color("#8A7242"), "GROUND": Color("#A87E3C"),
		"BUG": Color("#7A9824"), "FLYING": Color("#5C78C4"), "POISON": Color("#8A3E98"),
		"ICE": Color("#3E9EB8"), "DRAGON": Color("#5846C4"), "DARK": Color("#483C34"),
		"STEEL": Color("#687488"), "PSYCHIC": Color("#C84478"), "GHOST": Color("#5A4284"),
		"FIGHTING": Color("#A83428"), "FAIRY": Color("#C46898"), "NORMAL": Color("#76726A"), "AMBER": Color("#D68920"),
	}
	var bg: Color = TYPE_COLS.get(type_upper, Color("#6A6860")) as Color
	var pill := PanelContainer.new()
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_card_9slice(bg, bg.lightened(0.32), 4, 1, 1, false))

	var lbl := Label.new()
	lbl.text = type_upper
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", 4)
	lbl.add_theme_color_override("font_color", Color("#FFFDF6"))
	lbl.add_theme_color_override("font_shadow_color", Color(0.04, 0.04, 0.06, 0.85))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	lbl.add_theme_constant_override("outline_size", 0)
	pill.add_child(lbl)
	return pill


class _PartyPortraitGlow extends Control:
	## Subtle warm backlight inside Active Party portrait sockets so dark sprites pop cleanly!
	var highlighted: bool = false

	func _draw() -> void:
		var c := size * 0.5
		var rad := minf(size.x, size.y) * 0.46
		if highlighted:
			draw_circle(c, rad, Color(1.0, 0.78, 0.30, 0.24))
			draw_circle(c, rad * 0.62, Color(1.0, 0.93, 0.70, 0.22))
		else:
			draw_circle(c, rad, Color(0.95, 0.80, 0.48, 0.11))


class _BasaltAmberFrameOverlay extends Control:
	## Draws weathered carved basalt bevel corners + 4 glowing raw-amber corner crystals
	## + subtle fossil-spiral rivets matching the Kindle Isles Expedition Archive Paleodex modal!
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 12.0 or r.size.y < 12.0:
			return
		# Subtle inner hammered-gold hairline inset
		draw_rect(r.grow(-3.0), Color(0.84, 0.64, 0.28, 0.34), false, 1.0)
		# 4 glowing raw-amber corner crystals tucked cleanly on the outer beveled corners!
		var corners: Array[Vector2] = [
			Vector2(2.5, 2.5),
			Vector2(r.size.x - 2.5, 2.5),
			Vector2(2.5, r.size.y - 2.5),
			Vector2(r.size.x - 2.5, r.size.y - 2.5),
		]
		for c in corners:
			draw_rect(Rect2(c - Vector2(2.5, 2.5), Vector2(5.0, 5.0)), Color("#1C1A1E"))
			var pts := PackedVector2Array([
				c + Vector2(0.0, -2.5), c + Vector2(2.5, 0.0),
				c + Vector2(0.0, 2.5), c + Vector2(-2.5, 0.0),
			])
			draw_colored_polygon(pts, Color("#E89624"))
			draw_rect(Rect2(c - Vector2(0.8, 1.0), Vector2(1.6, 1.6)), Color("#FFF0A4"))

