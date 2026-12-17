class_name OverworldPauseMenu
extends CanvasLayer

## Pixel-crisp overworld pause menu displaying the active party with live refreshes
## on healing, leveling, evolution, and party changes, plus a per-member MINT button
## that launches the inner MintItemPopup (layer 75).

signal opened
signal closed

@export var toggle_action: String = "ui_cancel"
@export var pixel_font: Font

var _is_open: bool = false
var _mint_popup: MintItemPopup = null
var _vitamin_popup: VitaminItemPopup = null
var _move_reminder_popup: MoveReminderPopup = null
var _paleodex_popup: PaleodexPopup = null
var _battle_manual_popup: BattleManualPopup = null
var _world_map_popup: WorldMapPopup = null
var _summary_popup: CreatureSummaryPopup = null
var _bag_popup: BagPopup = null
var _shop_popup: TradingPostShopPopup = null
var _research_popup: ResearchBoardPopup = null
var _medals_popup: EpochMedalsPopup = null
var _settings_popup: TrainerSettingsPopup = null
var _dev_console: DevDebugConsole = null
var _expanded_ev_index: int = 0
var _root_control: Control
var _party_list: VBoxContainer
var _wallet_label: Label
var _dex_label: Label
var _gear_label: Label
var _status_label: Label

const BG_PANEL := Color(0.08, 0.09, 0.13, 0.98)
const BORDER_PANEL := Color(0.88, 0.66, 0.20, 1.0)
const BG_ROW := Color(0.13, 0.15, 0.21, 1.0)


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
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

	_refresh_party()
	_refresh_dex_summary()
	_refresh_gear_summary()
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
	if _is_open and get_tree() != null:
		get_tree().paused = false
		_is_open = false


func _unhandled_input(event: InputEvent) -> void:
	if _mint_popup != null and is_instance_valid(_mint_popup):
		return
	if _vitamin_popup != null and is_instance_valid(_vitamin_popup):
		return
	if is_instance_valid(_move_reminder_popup):
		return
	if _paleodex_popup != null and is_instance_valid(_paleodex_popup):
		return
	if _battle_manual_popup != null and is_instance_valid(_battle_manual_popup):
		return
	if _world_map_popup != null and is_instance_valid(_world_map_popup):
		return
	if is_instance_valid(_summary_popup) or is_instance_valid(_bag_popup) or is_instance_valid(_shop_popup) or is_instance_valid(_research_popup) or is_instance_valid(_medals_popup) or is_instance_valid(_settings_popup):
		return
	if is_instance_valid(_dev_console) and _dev_console.is_open:
		return
	if InputMap.has_action("open_map") and event.is_action_pressed("open_map"):
		get_viewport().set_input_as_handled()
		_open_world_map()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_M:
			get_viewport().set_input_as_handled()
			_open_world_map()
			return
	if event.is_action_pressed(toggle_action):
		get_viewport().set_input_as_handled()
		if _is_open:
			close_menu()
		else:
			open_menu()


func open_menu() -> void:
	if _is_open:
		return
	_is_open = true
	_root_control.visible = true
	if AudioManager != null:
		AudioManager.play_ui_sfx("menu_open")
	if get_tree() != null:
		get_tree().paused = true
	_refresh_party()
	_refresh_dex_summary()
	_refresh_gear_summary()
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
	if _mint_popup != null and is_instance_valid(_mint_popup):
		_mint_popup.close()
		_mint_popup = null
	if _vitamin_popup != null and is_instance_valid(_vitamin_popup):
		_vitamin_popup.queue_free()
		_vitamin_popup = null
	if is_instance_valid(_move_reminder_popup):
		_move_reminder_popup.queue_free()
		_move_reminder_popup = null
	if _paleodex_popup != null and is_instance_valid(_paleodex_popup):
		_paleodex_popup.queue_free()
		_paleodex_popup = null
	if _battle_manual_popup != null and is_instance_valid(_battle_manual_popup):
		_battle_manual_popup.queue_free()
		_battle_manual_popup = null
	if _world_map_popup != null and is_instance_valid(_world_map_popup):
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
	if is_instance_valid(_medals_popup):
		_medals_popup.queue_free()
		_medals_popup = null
	if is_instance_valid(_settings_popup):
		_settings_popup.queue_free()
		_settings_popup = null
	_is_open = false
	_root_control.visible = false
	if get_tree() != null:
		get_tree().paused = false
	closed.emit()


func _on_party_leveled_up(_party_index: int, _new_level: int, _stat_gains: Dictionary) -> void:
	_refresh_party()


func _on_party_evolved(_party_index: int, _old_species_id: String, _new_species_id: String) -> void:
	_refresh_party()


func _on_wallet_changed(new_balance: int) -> void:
	if _wallet_label != null:
		_wallet_label.text = "WALLET: %dG" % new_balance


func _on_paleodex_updated(_species_id: String, _entry: Dictionary) -> void:
	_refresh_dex_summary()


func _on_party_evs_changed(_party_index: int, _evs: Dictionary) -> void:
	_refresh_party()


func _refresh_dex_summary() -> void:
	if _dex_label == null:
		return
	var counts: Dictionary = GameState.get_paleodex_counts()
	_dex_label.text = "DEX %d/%d ★%d" % [int(counts["caught"]), int(counts["seen"]), int(counts["shiny"])]


func _on_field_gear_unlocked(_gear_id: String, _display_name: String) -> void:
	_refresh_gear_summary()


func _refresh_gear_summary() -> void:
	if _gear_label == null:
		return
	var tags: Array[String] = []
	for gid in ["sonic_breaker", "thermal_skimmer", "conduit_grapple"]:
		var meta: Dictionary = GameState.get_field_gear_data(gid)
		var glyph := str(meta.get("icon_glyph", "•"))
		var label := str(meta.get("short_label", gid.to_upper()))
		if GameState.has_field_gear(gid):
			tags.append("%s %s" % [glyph, label])
		else:
			tags.append("🔒 %s" % label)
	_gear_label.text = "RIG: " + "  |  ".join(tags)


func _build_ui() -> void:
	_root_control = Control.new()
	_root_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root_control)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.0, 0.0, 0.0, 0.58)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_root_control.add_child(backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	_root_control.add_child(margin)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_box_style(BG_PANEL, BORDER_PANEL, 2, 6))
	margin.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	vbox.add_child(header)

	var title := Label.new()
	title.text = "PARTY & MENU"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 10, Color(1.0, 0.88, 0.42))
	header.add_child(title)

	_wallet_label = Label.new()
	_wallet_label.text = "WALLET: %dG" % GameState.wallet
	_style_label(_wallet_label, 8, Color(0.55, 0.96, 0.68))
	header.add_child(_wallet_label)

	_dex_label = Label.new()
	_dex_label.text = "DEX 0/0 ★0"
	_style_label(_dex_label, 7, Color(1.0, 0.86, 0.42))
	header.add_child(_dex_label)

	var dex_btn := _make_button("DEX", Color(0.24, 0.18, 0.34), Color(0.76, 0.58, 0.96))
	dex_btn.pressed.connect(_open_paleodex)
	header.add_child(dex_btn)

	var guide_btn := _make_button("GUIDE", Color(0.10, 0.22, 0.30), Color(0.20, 0.92, 0.98))
	guide_btn.pressed.connect(_open_battle_manual)
	header.add_child(guide_btn)

	var map_btn := _make_button("MAP", Color(0.22, 0.16, 0.08), Color(1.0, 0.78, 0.24))
	map_btn.pressed.connect(_open_world_map)
	header.add_child(map_btn)

	var save_btn := _make_button("SAVE", Color(0.14, 0.24, 0.34), Color(0.48, 0.76, 0.98))
	save_btn.pressed.connect(func() -> void:
		if GameState.save_game():
			_status_label.text = "Game saved!"
	)
	header.add_child(save_btn)

	var resume_btn := _make_button("RESUME", Color(0.28, 0.13, 0.14), Color(0.88, 0.36, 0.36))
	resume_btn.pressed.connect(close_menu)
	header.add_child(resume_btn)

	# Secondary Paleo-Tech Menu Strip (Bag, Summary, Research Board, Trading Post)
	var quick_row := HBoxContainer.new()
	quick_row.add_theme_constant_override("separation", 4)
	vbox.add_child(quick_row)

	var bag_btn := _make_button("BAG", Color(0.24, 0.18, 0.08), Color(1.0, 0.78, 0.24))
	bag_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_btn.pressed.connect(open_bag)
	quick_row.add_child(bag_btn)

	var summary_btn := _make_button("SUMMARY", Color(0.08, 0.22, 0.28), Color(0.24, 0.94, 1.0))
	summary_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_btn.pressed.connect(func() -> void:
		var first_idx := GameState.get_first_battle_ready_party_index()
		open_summary(first_idx if first_idx >= 0 else 0)
	)
	quick_row.add_child(summary_btn)

	var research_btn := _make_button("RESEARCH", Color(0.08, 0.24, 0.22), Color(0.26, 0.96, 0.80))
	research_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	research_btn.pressed.connect(open_research_board)
	quick_row.add_child(research_btn)

	var shop_btn := _make_button("SHOP", Color(0.18, 0.16, 0.30), Color(0.68, 0.56, 1.0))
	shop_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_btn.pressed.connect(open_shop)
	quick_row.add_child(shop_btn)

	var medals_btn := _make_button("MEDALS", Color(0.24, 0.18, 0.06), Color("#FFB020"))
	medals_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	medals_btn.pressed.connect(open_medals)
	quick_row.add_child(medals_btn)

	var options_btn := _make_button("OPTIONS", Color(0.10, 0.18, 0.28), Color("#00E5FF"))
	options_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options_btn.pressed.connect(open_settings)
	quick_row.add_child(options_btn)

	# Utility Rig (Field Traversal Gear) status bar
	_gear_label = Label.new()
	_gear_label.text = "RIG: 🔒 SONIC BREAKER  |  🔒 THERMAL SKIMMER  |  🔒 CONDUIT GRAPPLE"
	_style_label(_gear_label, 6, Color(0.42, 0.90, 0.98))
	vbox.add_child(_gear_label)

	# Scrollable party rows
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_party_list = VBoxContainer.new()
	_party_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_list.add_theme_constant_override("separation", 3)
	scroll.add_child(_party_list)

	_status_label = Label.new()
	_status_label.text = "Use MINT for Natures, or EVs / VITAMINS to train Effort Values."
	_style_label(_status_label, 7, Color(0.75, 0.84, 0.94))
	vbox.add_child(_status_label)


func _refresh_party() -> void:
	if _party_list == null:
		return
	if _wallet_label != null:
		_wallet_label.text = "WALLET: %dG" % GameState.wallet

	for child in _party_list.get_children():
		child.queue_free()

	if GameState.party.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No creatures in party."
		_style_label(empty_lbl, 8, Color(0.65, 0.68, 0.75))
		_party_list.add_child(empty_lbl)
		return

	for i in range(GameState.party.size()):
		var member: Dictionary = GameState.party[i]
		var is_egg := bool(member.get("is_egg", false))
		var row_panel := PanelContainer.new()
		row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_panel.add_theme_stylebox_override("panel", _make_box_style(BG_ROW, Color("#FFB020") if is_egg else Color(0.30, 0.36, 0.48), 1, 4))
		_party_list.add_child(row_panel)

		var row_vbox := VBoxContainer.new()
		row_vbox.add_theme_constant_override("separation", 4)
		row_panel.add_child(row_vbox)

		var row_hbox := HBoxContainer.new()
		row_hbox.add_theme_constant_override("separation", 6)
		row_vbox.add_child(row_hbox)

		if is_egg:
			var egg_info := VBoxContainer.new()
			egg_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			egg_info.add_theme_constant_override("separation", 1)
			row_hbox.add_child(egg_info)

			var steps_left: int = maxi(0, int(member.get("hatch_steps_remaining", 0)))
			var steps_tot: int = maxi(1, int(member.get("hatch_steps_total", NurseryManager.DEFAULT_HATCH_STEPS)))
			var flame_tag := "  [🔥 2x INCUBATION]" if NurseryManager.has_hatch_accelerator_in_party() else ""
			var egg_top := Label.new()
			egg_top.text = "🥚 FOSSIL EGG  —  %d / %d STEPS LEFT%s" % [steps_left, steps_tot, flame_tag]
			_style_label(egg_top, 8, Color("#FFB020"))
			egg_info.add_child(egg_top)

			var egg_sub := Label.new()
			egg_sub.text = "Warming quietly in your party. Cannot enter battle until hatched."
			_style_label(egg_sub, 7, Color(0.74, 0.84, 0.94))
			egg_info.add_child(egg_sub)
			continue

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(28, 28)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		FusionSpriteBuilder.apply_creature_visual(icon, member)
		if icon.texture != null:
			row_hbox.add_child(icon)
		else:
			icon.free()

		var info_vbox := VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 1)
		row_hbox.add_child(info_vbox)

		var display_name := str(member.get("display_name", str(member.get("species_id", "???")).capitalize()))
		var lv := int(member.get("level", 1))
		var cur_hp := int(member.get("hp", 0))
		var max_hp := int(member.get("max_hp", 1))
		var status_str := str(member.get("status", ""))
		var item_str := str(member.get("held_item", ""))
		var nat_summary := GameState.get_nature_summary(str(member.get("nature", "hardy")))

		var top_line := "%s  Lv.%d  HP %d/%d" % [display_name, lv, cur_hp, max_hp]
		if not status_str.is_empty():
			top_line += "  [%s]" % status_str.to_upper()
		if not item_str.is_empty():
			top_line += "  (%s)" % item_str.replace("_", " ").to_upper()

		var top_lbl := Label.new()
		top_lbl.text = top_line
		_style_label(top_lbl, 8, Color(0.98, 0.95, 0.84) if cur_hp > 0 else Color(0.86, 0.44, 0.44))
		info_vbox.add_child(top_lbl)

		var total_evs: int = GameState.get_total_evs(member)
		var sub_lbl := Label.new()
		sub_lbl.text = "Nature: %s  |  EV %d/%d" % [nat_summary, total_evs, GameState.MAX_TOTAL_EV]
		_style_label(sub_lbl, 7, Color(0.74, 0.84, 0.94))
		info_vbox.add_child(sub_lbl)

		var p_idx := i
		var info_btn := _make_button("INFO", Color(0.08, 0.20, 0.28), Color(0.24, 0.92, 1.0))
		info_btn.custom_minimum_size = Vector2(32, 0)
		info_btn.pressed.connect(func() -> void: open_summary(p_idx))
		row_hbox.add_child(info_btn)

		var ev_toggle_btn := _make_button("EVs", Color(0.24, 0.20, 0.12), Color(0.95, 0.82, 0.36))
		ev_toggle_btn.custom_minimum_size = Vector2(32, 0)
		ev_toggle_btn.pressed.connect(func() -> void:
			_expanded_ev_index = -1 if _expanded_ev_index == p_idx else p_idx
			_refresh_party()
		)
		row_hbox.add_child(ev_toggle_btn)

		var mint_btn := _make_button("MINT", Color(0.14, 0.28, 0.22), Color(0.46, 0.90, 0.68))
		mint_btn.custom_minimum_size = Vector2(40, 0)
		mint_btn.pressed.connect(func() -> void: _open_mint_popup(p_idx))
		row_hbox.add_child(mint_btn)

		if i == _expanded_ev_index:
			_build_ev_summary_section(row_vbox, i, member)


func _build_ev_summary_section(parent: VBoxContainer, party_index: int, member: Dictionary) -> void:
	var evs := GameState._ensure_member_evs(member)
	var total_evs := GameState.get_total_evs(member)
	var remaining := maxi(0, GameState.MAX_TOTAL_EV - total_evs)

	var header_row := HBoxContainer.new()
	parent.add_child(header_row)

	var ev_header := Label.new()
	ev_header.text = "EVs  %d/%d  (REM: %d)" % [total_evs, GameState.MAX_TOTAL_EV, remaining]
	ev_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(ev_header, 8, Color(0.95, 0.84, 0.42))
	header_row.add_child(ev_header)

	var vit_btn := _make_button("VITAMINS")
	vit_btn.disabled = remaining <= 0 or GameState.get_usable_vitamin_item_ids().is_empty()
	vit_btn.pressed.connect(_open_vitamin_popup.bind(party_index))
	header_row.add_child(vit_btn)

	var relearn_btn := _make_button("RELEARN MOVE", Color(0.14, 0.22, 0.34), Color(0.42, 0.86, 1.0))
	relearn_btn.disabled = GameState.get_relearnable_moves(party_index).is_empty()
	relearn_btn.pressed.connect(_open_move_reminder_popup.bind(party_index))
	header_row.add_child(relearn_btn)

	var stat_rows: Array = [
		["HP",  "hp",     Color(0.35, 0.88, 0.45)],
		["ATK", "atk",    Color(0.95, 0.45, 0.35)],
		["DEF", "def",    Color(0.95, 0.75, 0.30)],
		["SPA", "sp_atk", Color(0.45, 0.72, 1.0)],
		["SPD", "sp_def", Color(0.65, 0.55, 0.95)],
		["SPE", "spd",    Color(0.35, 0.92, 0.85)],
	]

	for row_def in stat_rows:
		var stat_lbl: String = str(row_def[0])
		var stat_key: String = str(row_def[1])
		var bar_col: Color = row_def[2] as Color
		var val: int = int(evs.get(stat_key, 0))
		parent.add_child(_make_ev_bar_row(stat_lbl, val, bar_col))


func _make_ev_bar_row(stat_label: String, ev_val: int, fill_color: Color) -> HBoxContainer:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)

	var lbl := Label.new()
	lbl.text = "%-3s %3d" % [stat_label, ev_val]
	lbl.custom_minimum_size = Vector2(56, 0)
	_style_label(lbl, 7, Color(0.86, 0.90, 0.98))
	hbox.add_child(lbl)

	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = GameState.MAX_EV_PER_STAT
	bar.value = ev_val
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(110, 7)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.14, 0.17, 0.24)
	bg.anti_aliasing = false
	bar.add_theme_stylebox_override("background", bg)

	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.anti_aliasing = false
	bar.add_theme_stylebox_override("fill", fill)

	hbox.add_child(bar)
	return hbox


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
	_refresh_dex_summary()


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
	_world_map_popup = WorldMapPopup.new(pixel_font)
	add_child(_world_map_popup)
	await _world_map_popup.closed
	_world_map_popup = null
	if not _is_open and not was_paused and get_tree() != null:
		get_tree().paused = false


func open_summary(party_idx: int = 0) -> CreatureSummaryPopup:
	if is_instance_valid(_summary_popup):
		return _summary_popup
	_summary_popup = CreatureSummaryPopup.new()
	_summary_popup.setup(party_idx, pixel_font)
	_summary_popup.closed.connect(func() -> void:
		_summary_popup = null
		_refresh_party()
	)
	add_child(_summary_popup)
	return _summary_popup


func open_bag() -> BagPopup:
	if is_instance_valid(_bag_popup):
		return _bag_popup
	_bag_popup = BagPopup.new()
	_bag_popup.pixel_font = pixel_font
	_bag_popup.closed.connect(func() -> void:
		_bag_popup = null
		_refresh_party()
		_refresh_gear_summary()
	)
	add_child(_bag_popup)
	return _bag_popup


func open_shop() -> TradingPostShopPopup:
	if is_instance_valid(_shop_popup):
		return _shop_popup
	_shop_popup = TradingPostShopPopup.new()
	_shop_popup.pixel_font = pixel_font
	_shop_popup.closed.connect(func() -> void:
		_shop_popup = null
		_refresh_party()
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
		_refresh_dex_summary()
	)
	add_child(_research_popup)
	return _research_popup


func open_medals() -> EpochMedalsPopup:
	if is_instance_valid(_medals_popup):
		return _medals_popup
	_medals_popup = EpochMedalsPopup.new(pixel_font)
	_medals_popup.closed.connect(func() -> void:
		_medals_popup = null
	)
	add_child(_medals_popup)
	return _medals_popup


func open_settings() -> TrainerSettingsPopup:
	if is_instance_valid(_settings_popup):
		return _settings_popup
	_settings_popup = TrainerSettingsPopup.new(pixel_font)
	_settings_popup.closed.connect(func() -> void:
		_settings_popup = null
	)
	add_child(_settings_popup)
	return _settings_popup


func get_dev_console() -> DevDebugConsole:
	return _dev_console if is_instance_valid(_dev_console) else null


func _style_label(lbl: Label, font_size: int, color: Color) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)


func _make_button(
	label_text: String,
	bg: Color = Color(0.14, 0.24, 0.34),
	border: Color = Color(0.45, 0.92, 0.70)
) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.add_theme_font_size_override("font_size", 7)
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_stylebox_override("normal", _make_box_style(bg, border, 1, 3))
	btn.add_theme_stylebox_override("hover", _make_box_style(bg.lightened(0.15), border.lightened(0.15), 1, 3))
	btn.add_theme_stylebox_override("pressed", _make_box_style(bg.darkened(0.15), border, 1, 3))
	btn.add_theme_stylebox_override("disabled", _make_box_style(Color(0.10, 0.11, 0.14), Color(0.26, 0.28, 0.32), 1, 3))
	btn.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92))
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.47, 0.52))
	return btn


func _make_box_style(bg: Color, border: Color, border_width: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(0)
	sb.anti_aliasing = false
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = maxi(2, pad - 1)
	sb.content_margin_bottom = maxi(2, pad - 1)
	return sb


# ==============================================================================
# Inner Class: MintItemPopup (Layer 75)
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
		backdrop.color = Color(0.0, 0.0, 0.0, 0.62)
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
		panel.add_theme_stylebox_override("panel", _style_box(Color(0.08, 0.10, 0.14, 0.98), Color(0.46, 0.90, 0.68), 2, 6))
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
		_apply_lbl(_member_header, 9, Color(0.55, 0.98, 0.78))
		header.add_child(_member_header)

		var close_btn := _make_btn("CLOSE", Color(0.28, 0.13, 0.14), Color(0.88, 0.36, 0.36))
		close_btn.pressed.connect(close)
		header.add_child(close_btn)

		_nature_label = Label.new()
		_nature_label.text = "Current Nature: Hardy (Neutral)"
		_apply_lbl(_nature_label, 8, Color(1.0, 0.90, 0.45))
		vbox.add_child(_nature_label)

		var scroll := ScrollContainer.new()
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vbox.add_child(scroll)

		_mint_list = VBoxContainer.new()
		_mint_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_mint_list.add_theme_constant_override("separation", 3)
		scroll.add_child(_mint_list)

		_feedback_label = Label.new()
		_feedback_label.text = "Choose a Mint to reshape stats immediately."
		_apply_lbl(_feedback_label, 7, Color(0.76, 0.85, 0.94))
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
			none_lbl.text = "No Nature Mints in your bag. Visit a Shop to buy Mints!"
			none_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_apply_lbl(none_lbl, 8, Color(0.66, 0.70, 0.78))
			_mint_list.add_child(none_lbl)
			return

		for item_id in mint_ids:
			var mint_nat: String = GameState.get_mint_nature_id(item_id)
			var qty: int = int(GameState.bag.get(item_id, 0))
			var summary: String = GameState.get_nature_summary(mint_nat)
			var can_use: bool = GameState.can_use_nature_mint(_party_index, item_id)

			var row := PanelContainer.new()
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_theme_stylebox_override("panel", _style_box(Color(0.13, 0.16, 0.22), Color(0.30, 0.38, 0.48), 1, 4))
			_mint_list.add_child(row)

			var hbox := HBoxContainer.new()
			hbox.add_theme_constant_override("separation", 6)
			row.add_child(hbox)

			var lbl := Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.text = "%s Mint  x%d\n%s" % [mint_nat.capitalize(), qty, summary]
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_apply_lbl(lbl, 7, Color(0.95, 0.96, 0.92) if can_use else Color(0.55, 0.58, 0.64))
			hbox.add_child(lbl)

			var use_btn := _make_btn(
				"ACTIVE" if not can_use else "USE",
				Color(0.14, 0.28, 0.20),
				Color(0.46, 0.90, 0.68)
			)
			use_btn.disabled = not can_use
			var captured_item := item_id
			var captured_nat := mint_nat
			use_btn.pressed.connect(func() -> void:
				var res := GameState.use_nature_mint(_party_index, captured_item, true)
				if bool(res.get("ok", false)):
					BattleSFX.play_cue("confirm", self)
					_feedback_label.text = "%s is now %s!" % [member_name, GameState.get_nature_summary(captured_nat)]
					_feedback_label.add_theme_color_override("font_color", Color(0.55, 0.98, 0.74))
					_refresh_mints()
			)
			hbox.add_child(use_btn)

	func _apply_lbl(lbl: Label, sz: int, col: Color) -> void:
		lbl.add_theme_font_size_override("font_size", sz)
		lbl.add_theme_color_override("font_color", col)
		if _font != null:
			lbl.add_theme_font_override("font", _font)

	func _make_btn(label_text: String, bg: Color, border: Color) -> Button:
		var btn := Button.new()
		btn.text = label_text
		btn.add_theme_font_size_override("font_size", 7)
		if _font != null:
			btn.add_theme_font_override("font", _font)
		btn.add_theme_stylebox_override("normal", _style_box(bg, border, 1, 3))
		btn.add_theme_stylebox_override("hover", _style_box(bg.lightened(0.15), border.lightened(0.15), 1, 3))
		btn.add_theme_stylebox_override("disabled", _style_box(Color(0.10, 0.11, 0.14), Color(0.26, 0.28, 0.32), 1, 3))
		btn.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92))
		btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.47, 0.52))
		return btn

	func _style_box(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = border
		sb.set_border_width_all(border_w)
		sb.set_corner_radius_all(0)
		sb.anti_aliasing = false
		sb.content_margin_left = pad
		sb.content_margin_right = pad
		sb.content_margin_top = maxi(2, pad - 1)
		sb.content_margin_bottom = maxi(2, pad - 1)
		return sb


# ==============================================================================
# Inner Class: VitaminItemPopup (Layer 75)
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
		dim.color = Color(0.03, 0.04, 0.07, 0.72)
		dim.mouse_filter = Control.MOUSE_FILTER_STOP
		root.add_child(dim)

		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(center)

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(310, 0)
		panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.09, 0.11, 0.16, 0.98), Color(0.45, 0.92, 0.70), 2, 8))
		center.add_child(panel)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 5)
		panel.add_child(vbox)

		_header_label = Label.new()
		_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_label(_header_label, 9, Color(0.95, 0.88, 0.42))
		vbox.add_child(_header_label)

		_feedback_label = Label.new()
		_feedback_label.text = "Select a Vitamin to boost EVs (+10)."
		_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_label(_feedback_label, 7, Color(0.55, 0.95, 0.80))
		vbox.add_child(_feedback_label)

		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(290, 124)
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
		_header_label.text = "%s  —  EVs %d/510 (REM: %d)" % [
			str(member.get("display_name", "???")).to_upper(), total, rem
		]

		var owned := GameState.get_usable_vitamin_item_ids()
		if owned.is_empty():
			var empty_lbl := Label.new()
			empty_lbl.text = "NO VITAMINS IN BAG. VISIT THE SHOP!"
			empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_style_label(empty_lbl, 7, Color(0.68, 0.72, 0.82))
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
			row.add_theme_stylebox_override("panel", _make_box_style(Color(0.13, 0.16, 0.22), Color(0.30, 0.38, 0.48), 1, 4))
			_list_box.add_child(row)

			var hbox := HBoxContainer.new()
			hbox.add_theme_constant_override("separation", 6)
			row.add_child(hbox)

			var lbl := Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.text = "%s (+10 %s) x%d  [%d/252]" % [label_str, short_str, qty, cur_ev]
			_style_label(lbl, 7, Color(0.95, 0.96, 0.92) if can_use else Color(0.55, 0.58, 0.64))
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
					_feedback_label.add_theme_color_override("font_color", Color(0.55, 0.98, 0.74))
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
		btn.add_theme_font_size_override("font_size", 7)
		if _font != null:
			btn.add_theme_font_override("font", _font)
		btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.14, 0.28, 0.20), Color(0.45, 0.92, 0.70), 1, 3))
		btn.add_theme_stylebox_override("hover", _make_box_style(Color(0.20, 0.36, 0.28), Color(0.65, 0.98, 0.80), 1, 3))
		btn.add_theme_stylebox_override("disabled", _make_box_style(Color(0.10, 0.11, 0.14), Color(0.26, 0.28, 0.32), 1, 3))
		btn.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92))
		btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.47, 0.52))
		return btn

	func _make_box_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = border
		sb.set_border_width_all(border_w)
		sb.set_corner_radius_all(0)
		sb.anti_aliasing = false
		sb.content_margin_left = pad
		sb.content_margin_right = pad
		sb.content_margin_top = maxi(2, pad - 1)
		sb.content_margin_bottom = maxi(2, pad - 1)
		return sb


# ==============================================================================
# Inner Class: MoveReminderPopup (Layer 75)
# ==============================================================================

class MoveReminderPopup extends CanvasLayer:
	signal closed

	var _party_index: int
	var _font: Font
	var _header_label: Label
	var _feedback_label: Label
	var _preview_label: Label
	var _list_box: VBoxContainer
	var _busy: bool = false

	func _init(party_index: int, font: Font = null) -> void:
		_party_index = party_index
		_font = font
		layer = 75
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _ready() -> void:
		_build_ui()
		_refresh_list()

	func _unhandled_input(event: InputEvent) -> void:
		if _busy:
			return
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
		dim.color = Color(0.03, 0.04, 0.07, 0.72)
		dim.mouse_filter = Control.MOUSE_FILTER_STOP
		root.add_child(dim)

		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(center)

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(340, 0)
		panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.09, 0.11, 0.16, 0.98), Color(0.42, 0.86, 1.0), 2, 8))
		center.add_child(panel)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 5)
		panel.add_child(vbox)

		_header_label = Label.new()
		_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_label(_header_label, 9, Color(1.0, 0.90, 0.38))
		vbox.add_child(_header_label)

		_feedback_label = Label.new()
		_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_label(_feedback_label, 7, Color(0.55, 0.95, 0.80))
		vbox.add_child(_feedback_label)

		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(0, 110)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		vbox.add_child(scroll)

		_list_box = VBoxContainer.new()
		_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_list_box.add_theme_constant_override("separation", 3)
		scroll.add_child(_list_box)

		_preview_label = Label.new()
		_preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(_preview_label, 7, Color(0.60, 0.88, 0.85))
		vbox.add_child(_preview_label)

		var close_btn := _make_button("CLOSE")
		close_btn.pressed.connect(func() -> void:
			if not _busy:
				closed.emit()
		)
		vbox.add_child(close_btn)

	func _refresh_list() -> void:
		for child in _list_box.get_children():
			_list_box.remove_child(child)
			child.queue_free()

		if _party_index < 0 or _party_index >= GameState.party.size():
			return

		var member: Dictionary = GameState.party[_party_index]
		_header_label.text = "%s  —  MOVE REMINDER" % str(member.get("display_name", "???")).to_upper()

		var relearnable := GameState.get_relearnable_moves(_party_index)
		if relearnable.is_empty():
			var empty_lbl := Label.new()
			empty_lbl.text = "NO EARLIER MOVES TO RELEARN"
			empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_style_label(empty_lbl, 8, Color(0.55, 0.60, 0.68))
			_list_box.add_child(empty_lbl)
			_preview_label.text = ""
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
		if _font:
			btn.add_theme_font_override("font", _font)
		btn.add_theme_font_size_override("font_size", 8)
		btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.14, 0.17, 0.24), Color(0.45, 0.50, 0.60), 1, 4))
		btn.add_theme_stylebox_override("hover", _make_box_style(Color(0.20, 0.25, 0.36), Color(0.42, 0.86, 1.0), 1, 4))
		btn.add_theme_stylebox_override("focus", _make_box_style(Color(0.20, 0.25, 0.36), Color(0.42, 0.86, 1.0), 1, 4))
		btn.add_theme_color_override("font_color", Color(0.96, 0.97, 1.0))
		return btn

	func _make_box_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
		var style := StyleBoxFlat.new()
		style.bg_color = bg
		style.border_color = border
		style.anti_aliasing = false
		style.set_border_width_all(border_w)
		style.set_content_margin_all(pad)
		return style

	func _style_label(lbl: Label, size: int, color: Color) -> void:
		if _font:
			lbl.add_theme_font_override("font", _font)
		lbl.add_theme_font_size_override("font_size", size)
		lbl.add_theme_color_override("font_color", color)
