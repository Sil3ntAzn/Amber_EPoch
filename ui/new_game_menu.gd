class_name NewGameMenu
extends CanvasLayer

## New Game Replayability Mode Selector (res://ui/new_game_menu.gd).
## Sleek Obsidian & Hammered-Gold (amber_hd2d_theme.tres) overlay launched from TitleScreen
## when starting a New Journey, letting players select:
##  - CLASSIC (Hand-crafted Kindle Isles Mesozoic progression & encounter tables)
##  - REMIX_WILD_FUSIONS (Expanded route pools with natural Wild Fusions & remixed Wardens)
##  - RANDOMIZER (Seeded randomizer with granular toggles + strict Key Item/Boss protection)
##  - Plus existing EXTINCTION MODE (permadeath Nuzlocke ruleset) toggle!

signal mode_confirmed(config: Dictionary)
signal cancelled

const MODE_CARDS: Array[Dictionary] = [
	{
		"id": GameModeConfig.MODE_CLASSIC,
		"title": "CLASSIC",
		"badge": "RECOMMENDED",
		"desc": "Hand-crafted Kindle Isles Mesozoic progression, balanced wild pools & original Warden teams.",
		"accent": Color("#FFB84D"),
	},
	{
		"id": GameModeConfig.MODE_REMIX_WILD_FUSIONS,
		"title": "REMIX: WILD FUSIONS",
		"badge": "INFINITE FUSION",
		"desc": "Expanded route pools with natural Wild Fusions in tall grass & remixed Apex Warden squads.",
		"accent": Color(0.76, 0.48, 1.0),
	},
	{
		"id": GameModeConfig.MODE_RANDOMIZER,
		"title": "RANDOMIZER",
		"badge": "SEEDED REPLAY",
		"desc": "Seeded shuffles for Wilds, Starters, Gifts & Pickups — Key Items & Story Bosses always safe.",
		"accent": Color(0.24, 0.90, 1.0),
	},
]

var _config: Dictionary = GameModeConfig.default_config()
var _mode_buttons: Dictionary = {} # mode_id -> Button
var _rand_panel: PanelContainer = null
var _seed_edit: LineEdit = null
var _rand_checks: Dictionary = {} # key -> CheckButton
var _extinction_check: CheckButton = null
var _hard_mode_check: CheckButton = null
var _difficulty_btn: Button = null
var _soft_cap_check: CheckButton = null
var _minimal_grind_check: CheckButton = null
var _desc_lbl: Label = null
var _start_btn: Button = null
var _back_btn: Button = null


func _ready() -> void:
	layer = 92
	process_mode = Node.PROCESS_MODE_ALWAYS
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


func set_randomizer_option(key: String, enabled: bool) -> void:
	if _config.has(key):
		_config[key] = enabled
	if _rand_checks.has(key) and is_instance_valid(_rand_checks[key]):
		(_rand_checks[key] as CheckButton).button_pressed = enabled


func set_extinction_enabled(enabled: bool) -> void:
	_config["extinction_mode"] = enabled
	if is_instance_valid(_extinction_check):
		_extinction_check.button_pressed = enabled


func set_difficulty_mode(mode: String) -> void:
	var clean := DifficultyManager.sanitize_difficulty(mode)
	_config["difficulty_mode"] = clean
	if is_instance_valid(_hard_mode_check):
		_hard_mode_check.button_pressed = (clean == DifficultyManager.DIFFICULTY_HARD)
	_sync_difficulty_button()


func _sync_difficulty_button() -> void:
	if not is_instance_valid(_difficulty_btn):
		return
	var cur := DifficultyManager.sanitize_difficulty(str(_config.get("difficulty_mode", DifficultyManager.DIFFICULTY_STANDARD)))
	match cur:
		DifficultyManager.DIFFICULTY_STORY:
			_difficulty_btn.text = "DIFFICULTY: STORY (RELAXED)"
			_difficulty_btn.add_theme_color_override("font_color", Color("#76F0A8"))
		DifficultyManager.DIFFICULTY_HARD:
			_difficulty_btn.text = "DIFFICULTY: HARD MODE"
			_difficulty_btn.add_theme_color_override("font_color", Color("#FF9A8A"))
		_:
			_difficulty_btn.text = "DIFFICULTY: STANDARD"
			_difficulty_btn.add_theme_color_override("font_color", Color("#FFE49B"))


func set_soft_level_caps_enabled(enabled: bool) -> void:
	_config["soft_level_caps_enabled"] = enabled
	if is_instance_valid(_soft_cap_check):
		_soft_cap_check.button_pressed = enabled


func set_minimal_grinding_enabled(enabled: bool) -> void:
	_config["minimal_grinding_enabled"] = enabled
	if is_instance_valid(_minimal_grind_check):
		_minimal_grind_check.button_pressed = enabled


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


func _make_sb(bg: Color, border: Color, bw: int = 1, rad: int = 4, pad_h: int = 6, pad_v: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


func _build_ui() -> void:
	var title_font := ZoneBannerRibbon.get_title_font()
	var body_font := ZoneBannerRibbon.get_subtitle_font()

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.04, 0.07, 0.68)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(cc)

	var frame := PanelContainer.new()
	frame.name = "NewGameModeFrame"
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.custom_minimum_size = Vector2(354.0, 214.0)
	frame.add_theme_stylebox_override("panel", _make_sb(Color(0.075, 0.086, 0.118, 0.96), Color("#C89B4B"), 2, 5, 8, 6))
	cc.add_child(frame)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	frame.add_child(vbox)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 5)
	vbox.add_child(hdr)

	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(2.0, 12.0)
	bar.color = Color("#FFB84D")
	hdr.add_child(bar)

	var ttl := Label.new()
	ttl.text = "NEW JOURNEY — SELECT GAMEPLAY MODE"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.add_theme_font_override("font", title_font)
	ttl.add_theme_font_size_override("font_size", 9)
	ttl.add_theme_color_override("font_color", Color("#F5EFE6"))
	hdr.add_child(ttl)

	var sub_tag := Label.new()
	sub_tag.text = "PER-SAVE SLOT"
	sub_tag.add_theme_font_override("font", body_font)
	sub_tag.add_theme_font_size_override("font_size", 6)
	sub_tag.add_theme_color_override("font_color", Color("#C9B99B"))
	hdr.add_child(sub_tag)

	# 3 Mode Cards Row
	var cards_row := HBoxContainer.new()
	cards_row.name = "ModeCardsRow"
	cards_row.add_theme_constant_override("separation", 5)
	vbox.add_child(cards_row)

	_mode_buttons.clear()
	for spec in MODE_CARDS:
		var mid := str(spec["id"])
		var btn := Button.new()
		btn.name = "ModeBtn_" + mid
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 34.0)
		btn.text = "%s\n[%s]" % [str(spec["title"]), str(spec["badge"])]
		btn.add_theme_font_override("font", title_font)
		btn.add_theme_font_size_override("font_size", 7)
		var cap_id := mid
		btn.pressed.connect(func() -> void: select_mode(cap_id))
		cards_row.add_child(btn)
		_mode_buttons[mid] = btn

	# Active Mode Description Strip
	var desc_pnl := PanelContainer.new()
	desc_pnl.add_theme_stylebox_override("panel", _make_sb(Color(0.055, 0.065, 0.095, 0.94), Color("#7B6032"), 1, 3, 6, 3))
	vbox.add_child(desc_pnl)

	_desc_lbl = Label.new()
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.add_theme_font_override("font", body_font)
	_desc_lbl.add_theme_font_size_override("font_size", 7)
	_desc_lbl.add_theme_color_override("font_color", Color("#E6DFD2"))
	desc_pnl.add_child(_desc_lbl)

	# Randomizer Seed & Granular Options Panel
	_rand_panel = PanelContainer.new()
	_rand_panel.name = "RandomizerOptionsPanel"
	_rand_panel.add_theme_stylebox_override("panel", _make_sb(Color(0.06, 0.09, 0.14, 0.94), Color(0.24, 0.88, 1.0, 0.72), 1, 4, 6, 4))
	vbox.add_child(_rand_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 3)
	_rand_panel.add_child(rv)

	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 5)
	rv.add_child(seed_row)

	var s_lbl := Label.new()
	s_lbl.text = "SEED:"
	s_lbl.add_theme_font_override("font", title_font)
	s_lbl.add_theme_font_size_override("font_size", 7)
	s_lbl.add_theme_color_override("font_color", Color(0.46, 0.94, 1.0))
	seed_row.add_child(s_lbl)

	_seed_edit = LineEdit.new()
	_seed_edit.name = "RandomizerSeedInput"
	_seed_edit.text = str(int(_config["seed"]))
	_seed_edit.custom_minimum_size = Vector2(92.0, 16.0)
	_seed_edit.add_theme_font_override("font", body_font)
	_seed_edit.add_theme_font_size_override("font_size", 7)
	seed_row.add_child(_seed_edit)

	var roll_btn := Button.new()
	roll_btn.text = "ROLL SEED"
	roll_btn.add_theme_font_override("font", title_font)
	roll_btn.add_theme_font_size_override("font_size", 6)
	roll_btn.pressed.connect(func() -> void: set_seed_value(randi_range(100000, 99999999)))
	seed_row.add_child(roll_btn)

	var safe_lbl := Label.new()
	safe_lbl.text = "Key Items & Bosses Protected"
	safe_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	safe_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	safe_lbl.add_theme_font_override("font", body_font)
	safe_lbl.add_theme_font_size_override("font_size", 6)
	safe_lbl.add_theme_color_override("font_color", Color(0.56, 0.96, 0.66))
	seed_row.add_child(safe_lbl)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 2)
	rv.add_child(grid)

	var rand_defs := [
		["randomize_wild_encounters", "Wild Encounters"],
		["randomize_starters", "Starters"],
		["randomize_gifts_statics", "Gift / Static Creatures"],
		["randomize_item_pickups", "Item Pickups"],
	]
	_rand_checks.clear()
	for rd in rand_defs:
		var k := str(rd[0])
		var cb := CheckButton.new()
		cb.name = "RandCheck_" + k
		cb.text = str(rd[1])
		cb.button_pressed = bool(_config.get(k, false))
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.add_theme_font_override("font", body_font)
		cb.add_theme_font_size_override("font_size", 7)
		var cap_k := k
		cb.toggled.connect(func(on: bool) -> void: _config[cap_k] = on)
		grid.add_child(cb)
		_rand_checks[k] = cb

	# Existing Extinction Mode (Nuzlocke Ruleset) Row
	var ext_pnl := PanelContainer.new()
	ext_pnl.add_theme_stylebox_override("panel", _make_sb(Color(0.14, 0.06, 0.08, 0.90), Color(0.86, 0.34, 0.36, 0.72), 1, 3, 6, 2))
	vbox.add_child(ext_pnl)

	var ext_row := HBoxContainer.new()
	ext_pnl.add_child(ext_row)

	var ext_lbl := Label.new()
	ext_lbl.text = "EXTINCTION MODE (Permadeath • First-Catch Per Zone)"
	ext_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ext_lbl.add_theme_font_override("font", body_font)
	ext_lbl.add_theme_font_size_override("font_size", 7)
	ext_lbl.add_theme_color_override("font_color", Color(1.0, 0.80, 0.78))
	ext_row.add_child(ext_lbl)

	_extinction_check = CheckButton.new()
	_extinction_check.name = "ExtinctionModeCheck"
	_extinction_check.button_pressed = bool(_config.get("extinction_mode", false))
	_extinction_check.toggled.connect(func(on: bool) -> void: _config["extinction_mode"] = on)
	ext_row.add_child(_extinction_check)

	# Difficulty & Challenge Row (Hard Mode + Soft Level Caps)
	var diff_pnl := PanelContainer.new()
	diff_pnl.add_theme_stylebox_override("panel", _make_sb(Color(0.11, 0.09, 0.14, 0.90), Color("#C89B4B"), 1, 3, 6, 2))
	vbox.add_child(diff_pnl)

	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 8)
	diff_pnl.add_child(diff_row)

	_difficulty_btn = Button.new()
	_difficulty_btn.name = "DifficultyTierCycleBtn"
	_difficulty_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_difficulty_btn.add_theme_font_override("font", body_font)
	_difficulty_btn.add_theme_font_size_override("font_size", 6)
	_difficulty_btn.add_theme_stylebox_override("normal", _make_sb(Color(0.14, 0.13, 0.20, 0.96), Color("#C89B4B"), 1, 3, 5, 2))
	_difficulty_btn.pressed.connect(func() -> void:
		var order: Array[String] = [DifficultyManager.DIFFICULTY_STORY, DifficultyManager.DIFFICULTY_STANDARD, DifficultyManager.DIFFICULTY_HARD]
		var cur := DifficultyManager.sanitize_difficulty(str(_config.get("difficulty_mode", DifficultyManager.DIFFICULTY_STANDARD)))
		var next_i := (maxi(0, order.find(cur)) + 1) % order.size()
		set_difficulty_mode(order[next_i])
		if AudioManager != null:
			AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	)
	diff_row.add_child(_difficulty_btn)
	_sync_difficulty_button()

	_hard_mode_check = CheckButton.new()
	_hard_mode_check.name = "HardModeCheck"
	_hard_mode_check.visible = false
	_hard_mode_check.button_pressed = (str(_config.get("difficulty_mode", "STANDARD")) == DifficultyManager.DIFFICULTY_HARD)
	_hard_mode_check.toggled.connect(func(on: bool) -> void:
		set_difficulty_mode(DifficultyManager.DIFFICULTY_HARD if on else DifficultyManager.DIFFICULTY_STANDARD)
	)
	diff_row.add_child(_hard_mode_check)

	_soft_cap_check = CheckButton.new()
	_soft_cap_check.name = "SoftLevelCapCheck"
	_soft_cap_check.text = "SOFT LEVEL CAPS"
	_soft_cap_check.add_theme_font_override("font", body_font)
	_soft_cap_check.add_theme_font_size_override("font_size", 6)
	_soft_cap_check.button_pressed = bool(_config.get("soft_level_caps_enabled", false))
	_soft_cap_check.toggled.connect(func(on: bool) -> void: _config["soft_level_caps_enabled"] = on)
	diff_row.add_child(_soft_cap_check)

	_minimal_grind_check = CheckButton.new()
	_minimal_grind_check.name = "MinimalGrindingCheck"
	_minimal_grind_check.text = "MIN GRIND (31 IVs • 0 EVs)"
	_minimal_grind_check.add_theme_font_override("font", body_font)
	_minimal_grind_check.add_theme_font_size_override("font_size", 6)
	_minimal_grind_check.button_pressed = bool(_config.get("minimal_grinding_enabled", DifficultyManager.is_minimal_grinding_enabled()))
	_minimal_grind_check.toggled.connect(func(on: bool) -> void: _config["minimal_grinding_enabled"] = on)
	diff_row.add_child(_minimal_grind_check)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	# Footer Action Buttons
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	vbox.add_child(foot)

	_back_btn = Button.new()
	_back_btn.name = "NewGameModeBackBtn"
	_back_btn.text = "BACK [ESC]"
	_back_btn.custom_minimum_size = Vector2(88.0, 20.0)
	_back_btn.add_theme_font_override("font", title_font)
	_back_btn.add_theme_font_size_override("font_size", 7)
	_back_btn.add_theme_stylebox_override("normal", _make_sb(Color(0.14, 0.14, 0.18), Color("#8B6D38"), 1, 3, 6, 2))
	_back_btn.pressed.connect(cancel_menu)
	foot.add_child(_back_btn)

	_start_btn = Button.new()
	_start_btn.name = "NewGameModeStartBtn"
	_start_btn.text = "BEGIN JOURNEY ->"
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn.custom_minimum_size = Vector2(0.0, 20.0)
	_start_btn.add_theme_font_override("font", title_font)
	_start_btn.add_theme_font_size_override("font_size", 8)
	_start_btn.add_theme_stylebox_override("normal", _make_sb(Color(0.24, 0.16, 0.06), Color("#FFB84D"), 2, 3, 8, 2))
	_start_btn.add_theme_color_override("font_color", Color("#FFF2C8"))
	_start_btn.pressed.connect(confirm_selection)
	foot.add_child(_start_btn)
	_start_btn.grab_focus()


func _refresh_visuals() -> void:
	var active_mode := str(_config.get("mode", GameModeConfig.MODE_CLASSIC))
	for spec in MODE_CARDS:
		var mid := str(spec["id"])
		var btn: Button = _mode_buttons.get(mid, null) as Button
		var accent: Color = spec["accent"] as Color
		var is_sel := (mid == active_mode)
		if is_instance_valid(btn):
			btn.add_theme_stylebox_override(
				"normal",
				_make_sb(accent.darkened(0.72) if is_sel else Color(0.10, 0.11, 0.15), accent if is_sel else Color("#6E5A36"), 2 if is_sel else 1, 4, 4, 3)
			)
			btn.add_theme_color_override("font_color", accent.lightened(0.32) if is_sel else Color("#D2C8B8"))
		if is_sel and is_instance_valid(_desc_lbl):
			_desc_lbl.text = str(spec["desc"])
	if is_instance_valid(_rand_panel):
		_rand_panel.visible = (active_mode == GameModeConfig.MODE_RANDOMIZER)
