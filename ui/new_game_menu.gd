class_name NewGameMenu
extends CanvasLayer

## New Game Replayability & Challenge Ruleset Selector (res://ui/new_game_menu.gd).
## Carved Aged-Bronze & Dark-Basalt 9-Slice HD-2D Modal (0 StyleBoxFlat, TEXTURE_FILTER_NEAREST!)
## Fits cleanly inside 384x240 with zero footer clipping and supports:
##  - CLASSIC / REMIX: WILD FUSIONS / SEEDED RANDOMIZER (with granular toggles + Key Item/Boss safety)
##  - DIFFICULTY TIER: STORY / STANDARD / CHALLENGE (HARD)
##  - EXTINCTION (NUZLOCKE) MODE, LEVEL CAPS, and MINIMAL GRINDING (31 IVs / 0 EVs)!

signal mode_confirmed(config: Dictionary)
signal cancelled

const MODE_CARDS: Array[Dictionary] = [
	{
		"id": GameModeConfig.MODE_CLASSIC,
		"title": "CLASSIC",
		"badge": "CANON",
		"desc": "Hand-crafted Kindle Isles Mesozoic campaign, balanced wild pools & original Warden trials.",
		"accent": Color("#FFB84D"),
	},
	{
		"id": GameModeConfig.MODE_REMIX_WILD_FUSIONS,
		"title": "REMIX FUSIONS",
		"badge": "INFINITE",
		"desc": "Wild Fusions roam tall grass + remixed Apex Warden squads with dual-species synergy.",
		"accent": Color(0.76, 0.56, 1.0),
	},
	{
		"id": GameModeConfig.MODE_RANDOMIZER,
		"title": "RANDOMIZER",
		"badge": "SEEDED",
		"desc": "Seeded shuffles for Wilds, Starters, Gifts & Pickups — Key Items & Story Bosses always safe.",
		"accent": Color(0.32, 0.90, 1.0),
	},
]

var _config: Dictionary = GameModeConfig.default_config()
var _mode_buttons: Dictionary = {} # mode_id -> Button
var _rand_panel: PanelContainer = null
var _seed_edit: LineEdit = null
var _rand_checks: Dictionary = {} # key -> Button (toggle)
var _extinction_check: Button = null
var _hard_mode_check: CheckButton = null
var _difficulty_btn: Button = null
var _soft_cap_check: Button = null
var _minimal_grind_check: Button = null
var _desc_lbl: Label = null
var _summary_lbl: Label = null
var _start_btn: Button = null
var _back_btn: Button = null
var _font: Font = null
var _title_font: Font = null


func _ready() -> void:
	layer = 92
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = MesozoicUIStyle.get_pixel_font()
	_title_font = MesozoicUIStyle.get_title_font()
	_build_ui()
	_refresh_visuals()


func get_selected_config() -> Dictionary:
	return GameModeConfig.normalize_config(_config)


func select_mode(mode_id: String) -> void:
	_config["mode"] = GameModeConfig.sanitize_mode(mode_id)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_visuals()


func set_seed_value(seed_val: int) -> void:
	_config["seed"] = maxi(1, absi(seed_val))
	if is_instance_valid(_seed_edit):
		_seed_edit.text = str(int(_config["seed"]))
	_refresh_summary_bar()


func set_randomizer_option(key: String, enabled: bool) -> void:
	if _config.has(key):
		_config[key] = enabled
	_refresh_visuals()


func set_extinction_enabled(enabled: bool) -> void:
	_config["extinction_mode"] = enabled
	_refresh_visuals()


func set_difficulty_mode(mode: String) -> void:
	var clean := DifficultyManager.sanitize_difficulty(mode)
	_config["difficulty_mode"] = clean
	if is_instance_valid(_hard_mode_check):
		_hard_mode_check.button_pressed = (clean == DifficultyManager.DIFFICULTY_HARD)
	_refresh_visuals()


func set_soft_level_caps_enabled(enabled: bool) -> void:
	_config["soft_level_caps_enabled"] = enabled
	_refresh_visuals()


func set_minimal_grinding_enabled(enabled: bool) -> void:
	_config["minimal_grinding_enabled"] = enabled
	_refresh_visuals()


func confirm_selection() -> void:
	if is_instance_valid(_seed_edit):
		var parsed := _seed_edit.text.strip_edges().to_int()
		if parsed > 0:
			_config["seed"] = parsed
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.0, -2.0)
	var final_cfg := get_selected_config()
	final_cfg["difficulty_mode"] = DifficultyManager.sanitize_difficulty(str(_config.get("difficulty_mode", DifficultyManager.DIFFICULTY_STANDARD)))
	final_cfg["soft_level_caps_enabled"] = bool(_config.get("soft_level_caps_enabled", false))
	final_cfg["minimal_grinding_enabled"] = bool(_config.get("minimal_grinding_enabled", DifficultyManager.is_minimal_grinding_enabled()))
	DifficultyManager.set_difficulty_mode(str(final_cfg["difficulty_mode"]), false)
	DifficultyManager.set_soft_level_cap_enabled(bool(final_cfg["soft_level_caps_enabled"]), false)
	DifficultyManager.set_minimal_grinding_enabled(bool(final_cfg["minimal_grinding_enabled"]), false)
	mode_confirmed.emit(final_cfg)
	queue_free()


func cancel_menu() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.0, -3.0)
	cancelled.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel_menu()


func _style_lbl(lbl: Label, sz: int, col: Color, use_title: bool = false) -> void:
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var f := _title_font if (use_title and _title_font != null) else _font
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
	frame.name = "NewGameModeFrame"
	frame.position = Vector2(10.0, 6.0)
	frame.size = Vector2(364.0, 228.0)
	frame.custom_minimum_size = Vector2(364.0, 228.0)
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_theme_stylebox_override("panel", MesozoicUIStyle.make_carved_bronze_outer_frame_9slice(9, 7))
	add_child(frame)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 3)
	frame.add_child(vbox)

	# 1. Header Strip
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 5)
	vbox.add_child(hdr)

	var ico := TextureRect.new()
	ico.texture = MesozoicUIStyle.make_amber_spark4_icon(10)
	ico.custom_minimum_size = Vector2(10.0, 10.0)
	ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_child(ico)

	var ttl := Label.new()
	ttl.text = "NEW JOURNEY — CAMPAIGN & CHALLENGE RULESET"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_lbl(ttl, 8, Color("#FFE68E"), true)
	hdr.add_child(ttl)

	var sub_tag := Label.new()
	sub_tag.text = "PER-SAVE SLOT"
	sub_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_lbl(sub_tag, 5, Color("#C9B99B"))
	hdr.add_child(sub_tag)

	vbox.add_child(MesozoicUIStyle.make_beveled_bronze_divider())

	# 2. Mode Cards Row (CLASSIC / REMIX FUSIONS / RANDOMIZER)
	var cards_row := HBoxContainer.new()
	cards_row.name = "ModeCardsRow"
	cards_row.add_theme_constant_override("separation", 4)
	vbox.add_child(cards_row)

	_mode_buttons.clear()
	for spec in MODE_CARDS:
		var mid := str(spec["id"])
		var btn := Button.new()
		btn.name = "ModeBtn_" + mid
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 26.0)
		btn.text = "%s\n[%s]" % [str(spec["title"]), str(spec["badge"])]
		var cap_id := mid
		btn.pressed.connect(func() -> void: select_mode(cap_id))
		cards_row.add_child(btn)
		_mode_buttons[mid] = btn

	# Active Mode Description Strip
	var desc_pnl := PanelContainer.new()
	desc_pnl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	desc_pnl.add_theme_stylebox_override("panel", MesozoicUIStyle.make_beveled_stone_plaque_9slice("empty", 5, 3, 2))
	vbox.add_child(desc_pnl)

	_desc_lbl = Label.new()
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_lbl(_desc_lbl, 6, Color("#E6DFD2"))
	desc_pnl.add_child(_desc_lbl)

	# 3. Seeded Randomizer Sub-Panel (compact carved-stone grid)
	_rand_panel = PanelContainer.new()
	_rand_panel.name = "RandomizerOptionsPanel"
	_rand_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rand_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_beveled_stone_plaque_9slice("normal", 5, 4, 3))
	vbox.add_child(_rand_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 3)
	_rand_panel.add_child(rv)

	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 4)
	rv.add_child(seed_row)

	var s_lbl := Label.new()
	s_lbl.text = "SEED:"
	s_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_lbl(s_lbl, 6, Color("#7CF2FF"), true)
	seed_row.add_child(s_lbl)

	_seed_edit = LineEdit.new()
	_seed_edit.name = "RandomizerSeedInput"
	_seed_edit.text = str(int(_config["seed"]))
	_seed_edit.custom_minimum_size = Vector2(78.0, 14.0)
	_seed_edit.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _font != null:
		_seed_edit.add_theme_font_override("font", _font)
	_seed_edit.add_theme_font_size_override("font_size", 6)
	_seed_edit.add_theme_stylebox_override("normal", MesozoicUIStyle.make_beveled_stone_plaque_9slice("empty", 4, 2, 2))
	_seed_edit.text_changed.connect(func(_t: String) -> void: _refresh_summary_bar())
	seed_row.add_child(_seed_edit)

	var roll_btn := Button.new()
	roll_btn.text = "ROLL"
	roll_btn.custom_minimum_size = Vector2(36.0, 14.0)
	MesozoicUIStyle.style_bronze_button(roll_btn, _font, 5, false, false)
	roll_btn.pressed.connect(func() -> void: set_seed_value(randi_range(100000, 99999999)))
	seed_row.add_child(roll_btn)

	var safe_lbl := Label.new()
	safe_lbl.text = "KEY ITEMS & BOSSES SAFE"
	safe_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	safe_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	safe_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_lbl(safe_lbl, 5, Color("#76F0A8"))
	seed_row.add_child(safe_lbl)

	var rgrid := GridContainer.new()
	rgrid.columns = 2
	rgrid.add_theme_constant_override("h_separation", 4)
	rgrid.add_theme_constant_override("v_separation", 2)
	rv.add_child(rgrid)

	var rand_defs := [
		["randomize_wild_encounters", "WILD ENCOUNTERS"],
		["randomize_starters", "STARTERS"],
		["randomize_gifts_statics", "GIFTS / STATICS"],
		["randomize_item_pickups", "ITEM PICKUPS"],
	]
	_rand_checks.clear()
	for rd in rand_defs:
		var k := str(rd[0])
		var tb := Button.new()
		tb.name = "RandCheck_" + k
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0.0, 14.0)
		var cap_k := k
		tb.pressed.connect(func() -> void:
			_config[cap_k] = not bool(_config.get(cap_k, false))
			if AudioManager != null:
				AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
			_refresh_visuals()
		)
		rgrid.add_child(tb)
		_rand_checks[k] = tb

	# 4. Challenge & Fan-Game QoL Modifiers Grid (2x2 clean carved-stone toggles!)
	var mod_pnl := PanelContainer.new()
	mod_pnl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mod_pnl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mod_pnl.add_theme_stylebox_override("panel", MesozoicUIStyle.make_beveled_stone_plaque_9slice("empty", 5, 4, 3))
	vbox.add_child(mod_pnl)

	var mod_vb := VBoxContainer.new()
	mod_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mod_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mod_vb.add_theme_constant_override("separation", 3)
	mod_pnl.add_child(mod_vb)

	var mod_hdr := Label.new()
	mod_hdr.text = "CHALLENGE & QOL MODIFIERS (TOGGLEABLE PER SAVE):"
	_style_lbl(mod_hdr, 5, Color("#E4D2AA"))
	mod_vb.add_child(mod_hdr)

	var mod_grid := GridContainer.new()
	mod_grid.columns = 2
	mod_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mod_grid.add_theme_constant_override("h_separation", 5)
	mod_grid.add_theme_constant_override("v_separation", 4)
	mod_vb.add_child(mod_grid)

	_difficulty_btn = Button.new()
	_difficulty_btn.name = "DifficultyTierCycleBtn"
	_difficulty_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_difficulty_btn.custom_minimum_size = Vector2(0.0, 17.0)
	_difficulty_btn.pressed.connect(func() -> void:
		var order: Array[String] = [DifficultyManager.DIFFICULTY_STORY, DifficultyManager.DIFFICULTY_STANDARD, DifficultyManager.DIFFICULTY_HARD]
		var cur := DifficultyManager.sanitize_difficulty(str(_config.get("difficulty_mode", DifficultyManager.DIFFICULTY_STANDARD)))
		var next_i := (maxi(0, order.find(cur)) + 1) % order.size()
		set_difficulty_mode(order[next_i])
		if AudioManager != null:
			AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	)
	mod_grid.add_child(_difficulty_btn)

	_extinction_check = Button.new()
	_extinction_check.name = "ExtinctionModeCheck"
	_extinction_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_extinction_check.custom_minimum_size = Vector2(0.0, 17.0)
	_extinction_check.pressed.connect(func() -> void:
		_config["extinction_mode"] = not bool(_config.get("extinction_mode", false))
		if AudioManager != null:
			AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
		_refresh_visuals()
	)
	mod_grid.add_child(_extinction_check)

	_soft_cap_check = Button.new()
	_soft_cap_check.name = "SoftLevelCapCheck"
	_soft_cap_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_soft_cap_check.custom_minimum_size = Vector2(0.0, 17.0)
	_soft_cap_check.pressed.connect(func() -> void:
		_config["soft_level_caps_enabled"] = not bool(_config.get("soft_level_caps_enabled", false))
		if AudioManager != null:
			AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
		_refresh_visuals()
	)
	mod_grid.add_child(_soft_cap_check)

	_minimal_grind_check = Button.new()
	_minimal_grind_check.name = "MinimalGrindingCheck"
	_minimal_grind_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_minimal_grind_check.custom_minimum_size = Vector2(0.0, 17.0)
	_minimal_grind_check.pressed.connect(func() -> void:
		_config["minimal_grinding_enabled"] = not bool(_config.get("minimal_grinding_enabled", false))
		if AudioManager != null:
			AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
		_refresh_visuals()
	)
	mod_grid.add_child(_minimal_grind_check)

	# Keep hidden compatibility node for callers checking HardModeCheck
	_hard_mode_check = CheckButton.new()
	_hard_mode_check.name = "HardModeCheck"
	_hard_mode_check.visible = false
	vbox.add_child(_hard_mode_check)

	# 5. Live Active Ruleset Summary Bar + Clean Unclipped Action Footer
	var sum_pnl := PanelContainer.new()
	sum_pnl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sum_pnl.add_theme_stylebox_override("panel", MesozoicUIStyle.make_beveled_stone_plaque_9slice("normal", 5, 2, 2))
	vbox.add_child(sum_pnl)

	_summary_lbl = Label.new()
	_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_lbl(_summary_lbl, 5, Color("#FFE288"))
	sum_pnl.add_child(_summary_lbl)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	vbox.add_child(foot)

	_back_btn = Button.new()
	_back_btn.name = "NewGameModeBackBtn"
	_back_btn.text = "BACK [ESC]"
	_back_btn.custom_minimum_size = Vector2(82.0, 18.0)
	MesozoicUIStyle.style_bronze_button(_back_btn, _font, 6, false, false)
	_back_btn.pressed.connect(cancel_menu)
	foot.add_child(_back_btn)

	_start_btn = Button.new()
	_start_btn.name = "NewGameModeStartBtn"
	_start_btn.text = "BEGIN JOURNEY ->"
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn.custom_minimum_size = Vector2(0.0, 18.0)
	MesozoicUIStyle.style_bronze_button(_start_btn, _font, 7, true, false)
	_start_btn.pressed.connect(confirm_selection)
	foot.add_child(_start_btn)
	_start_btn.grab_focus()


func _refresh_visuals() -> void:
	var active_mode := str(_config.get("mode", GameModeConfig.MODE_CLASSIC))
	for spec in MODE_CARDS:
		var mid := str(spec["id"])
		var btn: Button = _mode_buttons.get(mid, null) as Button
		var is_sel := (mid == active_mode)
		if is_instance_valid(btn):
			MesozoicUIStyle.style_bronze_button(btn, _font, 6, is_sel, false)
		if is_sel and is_instance_valid(_desc_lbl):
			_desc_lbl.text = str(spec["desc"])
	if is_instance_valid(_rand_panel):
		_rand_panel.visible = (active_mode == GameModeConfig.MODE_RANDOMIZER)

	var rand_labels := {
		"randomize_wild_encounters": "WILD ENCOUNTERS",
		"randomize_starters": "STARTERS",
		"randomize_gifts_statics": "GIFTS / STATICS",
		"randomize_item_pickups": "ITEM PICKUPS",
	}
	for rk in _rand_checks.keys():
		var rb := _rand_checks[rk] as Button
		var on := bool(_config.get(rk, false))
		if is_instance_valid(rb):
			rb.text = "%s: %s" % [str(rand_labels.get(rk, rk)), "ON" if on else "OFF"]
			MesozoicUIStyle.style_bronze_button(rb, _font, 5, on, false)

	var diff := DifficultyManager.sanitize_difficulty(str(_config.get("difficulty_mode", DifficultyManager.DIFFICULTY_STANDARD)))
	if is_instance_valid(_difficulty_btn):
		var dlabel := "DIFFICULTY: STANDARD"
		var is_ch := false
		if diff == DifficultyManager.DIFFICULTY_STORY:
			dlabel = "DIFFICULTY: STORY"
		elif diff == DifficultyManager.DIFFICULTY_HARD:
			dlabel = "CHALLENGE MODE: ON"
			is_ch = true
		_difficulty_btn.text = dlabel
		MesozoicUIStyle.style_bronze_button(_difficulty_btn, _font, 5, is_ch, false)

	var ext_on := bool(_config.get("extinction_mode", false))
	if is_instance_valid(_extinction_check):
		_extinction_check.text = "NUZLOCKE / EXTINCTION: %s" % ("ON" if ext_on else "OFF")
		MesozoicUIStyle.style_bronze_button(_extinction_check, _font, 5, ext_on, ext_on)

	var cap_on := bool(_config.get("soft_level_caps_enabled", false))
	if is_instance_valid(_soft_cap_check):
		_soft_cap_check.text = "WARDEN LEVEL CAPS: %s" % ("ON" if cap_on else "OFF")
		MesozoicUIStyle.style_bronze_button(_soft_cap_check, _font, 5, cap_on, false)

	var mg_on := bool(_config.get("minimal_grinding_enabled", false))
	if is_instance_valid(_minimal_grind_check):
		_minimal_grind_check.text = "MIN GRIND (31 IV/0 EV): %s" % ("ON" if mg_on else "OFF")
		MesozoicUIStyle.style_bronze_button(_minimal_grind_check, _font, 5, mg_on, false)

	_refresh_summary_bar()


func _refresh_summary_bar() -> void:
	if not is_instance_valid(_summary_lbl):
		return
	var tags: Array[String] = []
	var m := str(_config.get("mode", GameModeConfig.MODE_CLASSIC))
	if m == GameModeConfig.MODE_RANDOMIZER:
		var seed_s := _seed_edit.text.strip_edges() if is_instance_valid(_seed_edit) else str(int(_config.get("seed", 20260401)))
		tags.append("RANDOMIZER #%s" % seed_s)
	elif m == GameModeConfig.MODE_REMIX_WILD_FUSIONS:
		tags.append("REMIX WILD FUSIONS")
	else:
		tags.append("CLASSIC CAMPAIGN")
	var diff := DifficultyManager.sanitize_difficulty(str(_config.get("difficulty_mode", DifficultyManager.DIFFICULTY_STANDARD)))
	if diff == DifficultyManager.DIFFICULTY_HARD:
		tags.append("CHALLENGE")
	elif diff == DifficultyManager.DIFFICULTY_STORY:
		tags.append("STORY")
	if bool(_config.get("extinction_mode", false)):
		tags.append("NUZLOCKE")
	if bool(_config.get("soft_level_caps_enabled", false)):
		tags.append("LVL CAP")
	if bool(_config.get("minimal_grinding_enabled", false)):
		tags.append("MIN GRIND")
	_summary_lbl.text = "ACTIVE RULESET: " + " · ".join(tags)
