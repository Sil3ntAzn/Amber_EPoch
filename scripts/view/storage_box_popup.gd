class_name StorageBoxPopup
extends CanvasLayer

## Thematic Amber Containment Matrix PC Storage UI (res://scripts/view/storage_box_popup.gd).
## Carved basalt-stone & glowing raw-amber chassis matching the Kindle Isles Expedition Archive:
##  - 4 Switchable Thematic Box Wallpapers:
##      0: Volcanic Basalt   1: Cycad Canopy   2: Tidal Reef   3: Amber Cavern
##  - Top Compact Active Party Strip (6 clickable slots)
##  - 5x4 (20-slot) Containment Matrix Grid with multi-box paging & crisp TEXTURE_FILTER_NEAREST sprites
##  - Right-Hand Quick-Inspect Card: holographic amber viewport, sprite, level, full Type pills,
##    Nature, Held Relic, and 6 stats with miniature fill bars
##  - Fast 1-button DEPOSIT / WITHDRAW, 1-for-1 SWAP (Party <-> Box), and SUMMARY with zero clipping!

signal closed

@export var pixel_font: Font

const BOX_COLS: int = 6
const BOX_ROWS: int = 5
const SLOTS_PER_BOX: int = 30

const WALLPAPERS: Array[Dictionary] = [
	{
		"id": "volcanic_basalt",
		"name": "VOLCANIC BASALT",
		"bg_top": Color("#1D1A22"),
		"bg_bot": Color("#2A1D1B"),
		"grid_col": Color(0.84, 0.56, 0.24, 0.22),
		"accent": Color("#F08B32"),
		"cell_bg": Color(0.11, 0.10, 0.14, 0.88),
	},
	{
		"id": "cycad_canopy",
		"name": "CYCAD CANOPY",
		"bg_top": Color("#15241D"),
		"bg_bot": Color("#1E3324"),
		"grid_col": Color(0.46, 0.78, 0.44, 0.24),
		"accent": Color("#6ED46E"),
		"cell_bg": Color(0.08, 0.14, 0.11, 0.88),
	},
	{
		"id": "tidal_reef",
		"name": "TIDAL REEF",
		"bg_top": Color("#13202E"),
		"bg_bot": Color("#183242"),
		"grid_col": Color(0.36, 0.78, 0.94, 0.24),
		"accent": Color("#4CC2F0"),
		"cell_bg": Color(0.08, 0.12, 0.18, 0.88),
	},
	{
		"id": "amber_cavern",
		"name": "AMBER CAVERN",
		"bg_top": Color("#241B12"),
		"bg_bot": Color("#362514"),
		"grid_col": Color(1.0, 0.78, 0.30, 0.26),
		"accent": Color("#FFC448"),
		"cell_bg": Color(0.14, 0.11, 0.08, 0.88),
	},
]

const TYPE_COLORS: Dictionary = {
	"FIRE": Color("#D84A28"), "WATER": Color("#2E7AD8"), "GRASS": Color("#389648"),
	"ELECTRIC": Color("#CFA018"), "ROCK": Color("#8A7242"), "GROUND": Color("#A87E3C"),
	"BUG": Color("#7A9824"), "FLYING": Color("#5C78C4"), "POISON": Color("#8A3E98"),
	"ICE": Color("#3E9EB8"), "DRAGON": Color("#5846C4"), "DARK": Color("#483C34"),
	"STEEL": Color("#687488"), "PSYCHIC": Color("#C84478"), "GHOST": Color("#5A4284"),
	"FIGHTING": Color("#A83428"), "FAIRY": Color("#C46898"), "NORMAL": Color("#76726A"), "AMBER": Color("#D68920"),
}

var current_box_page: int = 0
var wallpaper_index: int = 0

## Selection cursor: { "zone": "party" | "box", "index": int }
var _sel_zone: String = "party"
var _sel_index: int = 0
## Armed 1-for-1 swap source: { "zone": "", "index": -1 }
var _swap_arm_zone: String = ""
var _swap_arm_index: int = -1

# Legacy compat mirror for any external script reading _selected_party_swap_index
var _selected_party_swap_index: int = -1

var _box_title_lbl: Label = null
var _party_hdr_lbl: Label = null
var _status_lbl: Label = null
var _party_row: HBoxContainer = null
var _box_grid: GridContainer = null
var _wallpaper_canvas: _ContainmentWallpaperCanvas = null
var _close_btn: Button = null

# Right-hand quick-inspect card widgets
var _insp_sprite: TextureRect = null
var _insp_ball_icon: TextureRect = null
var _insp_name_lbl: Label = null
var _insp_lv_lbl: Label = null
var _insp_types_hb: HBoxContainer = null
var _insp_nature_lbl: Label = null
var _insp_held_lbl: Label = null
var _insp_stat_rows: Array[Dictionary] = []
var _act_primary_btn: Button = null
var _act_swap_btn: Button = null
var _act_summary_btn: Button = null
var _inspected_level: int = 0
var _rendered_tile_levels: Dictionary = {} # "party:0" / "box:3" -> int


static func resolve_creature_level(mon: Dictionary) -> int:
	## Single authoritative creature level getter shared by Party Strip, Box Grid tiles & Quick-Inspect panel.
	if mon.is_empty():
		return 0
	return maxi(1, int(mon.get("level", mon.get("lv", 1))))


func get_selected_member() -> Dictionary:
	return _get_member_at(_sel_zone, _sel_index)


func get_inspected_level() -> int:
	return _inspected_level


func get_rendered_tile_level(zone: String, idx: int) -> int:
	return int(_rendered_tile_levels.get("%s:%d" % [zone, idx], 0))


func _ready() -> void:
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	layer = 85
	process_mode = Node.PROCESS_MODE_ALWAYS
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	_build_ui()

	if not GameState.party_changed.is_connected(_refresh_all):
		GameState.party_changed.connect(_refresh_all)
	if not GameState.storage_box_changed.is_connected(_refresh_all):
		GameState.storage_box_changed.connect(_refresh_all)

	_refresh_all()


func _exit_tree() -> void:
	if GameState.party_changed.is_connected(_refresh_all):
		GameState.party_changed.disconnect(_refresh_all)
	if GameState.storage_box_changed.is_connected(_refresh_all):
		GameState.storage_box_changed.disconnect(_refresh_all)


func set_wallpaper_index(idx: int) -> void:
	wallpaper_index = posmod(idx, WALLPAPERS.size())
	_refresh_all()


func cycle_wallpaper(step: int = 1) -> void:
	set_wallpaper_index(wallpaper_index + step)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.03, -4.0)


func get_active_wallpaper() -> Dictionary:
	return WALLPAPERS[posmod(wallpaper_index, WALLPAPERS.size())]


func select_entry(zone: String, idx: int) -> void:
	_sel_zone = zone
	_sel_index = maxi(0, idx)
	if _sel_zone == "box":
		current_box_page = int(floor(float(_sel_index) / float(SLOTS_PER_BOX)))
	_refresh_all()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if not _swap_arm_zone.is_empty():
			_clear_swap_arm()
			_refresh_all()
			return
		close()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.keycode:
				KEY_Q, KEY_PAGEUP, KEY_BRACKETLEFT:
					get_viewport().set_input_as_handled()
					_change_box_page(-1)
				KEY_TAB, KEY_PAGEDOWN, KEY_BRACKETRIGHT:
					get_viewport().set_input_as_handled()
					_change_box_page(1)
				KEY_R:
					get_viewport().set_input_as_handled()
					cycle_wallpaper(1)
				KEY_X:
					get_viewport().set_input_as_handled()
					_on_swap_button_pressed()
				KEY_E, KEY_ENTER, KEY_KP_ENTER:
					get_viewport().set_input_as_handled()
					_on_primary_action_pressed()
				KEY_W, KEY_UP:
					get_viewport().set_input_as_handled()
					_move_cursor(0, -1)
				KEY_S, KEY_DOWN:
					get_viewport().set_input_as_handled()
					_move_cursor(0, 1)
				KEY_A, KEY_LEFT:
					get_viewport().set_input_as_handled()
					_move_cursor(-1, 0)
				KEY_D, KEY_RIGHT:
					get_viewport().set_input_as_handled()
					_move_cursor(1, 0)
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			match jb.button_index:
				JOY_BUTTON_B:
					get_viewport().set_input_as_handled()
					if not _swap_arm_zone.is_empty():
						_clear_swap_arm()
						_refresh_all()
					else:
						close()
				JOY_BUTTON_A:
					get_viewport().set_input_as_handled()
					_on_primary_action_pressed()
				JOY_BUTTON_X:
					get_viewport().set_input_as_handled()
					_on_swap_button_pressed()
				JOY_BUTTON_Y:
					get_viewport().set_input_as_handled()
					cycle_wallpaper(1)
				JOY_BUTTON_LEFT_SHOULDER:
					get_viewport().set_input_as_handled()
					_change_box_page(-1)
				JOY_BUTTON_RIGHT_SHOULDER:
					get_viewport().set_input_as_handled()
					_change_box_page(1)
				JOY_BUTTON_DPAD_UP:
					get_viewport().set_input_as_handled()
					_move_cursor(0, -1)
				JOY_BUTTON_DPAD_DOWN:
					get_viewport().set_input_as_handled()
					_move_cursor(0, 1)
				JOY_BUTTON_DPAD_LEFT:
					get_viewport().set_input_as_handled()
					_move_cursor(-1, 0)
				JOY_BUTTON_DPAD_RIGHT:
					get_viewport().set_input_as_handled()
					_move_cursor(1, 0)


func close() -> void:
	closed.emit()
	queue_free()


func get_total_box_pages() -> int:
	return maxi(2, int(ceil(float(GameState.storage_box.size() + 1) / float(SLOTS_PER_BOX))))


func change_box_page(delta: int) -> void:
	_change_box_page(delta)


func _change_box_page(delta: int) -> void:
	var total_pages := get_total_box_pages()
	var old_local := posmod(_sel_index, SLOTS_PER_BOX)
	current_box_page = posmod(current_box_page + delta, total_pages)
	wallpaper_index = posmod(current_box_page, WALLPAPERS.size())
	if _sel_zone == "box":
		_sel_index = current_box_page * SLOTS_PER_BOX + old_local
	_refresh_all()


func _clear_swap_arm() -> void:
	_swap_arm_zone = ""
	_swap_arm_index = -1
	_selected_party_swap_index = -1


func _move_cursor(dx: int, dy: int) -> void:
	if _sel_zone == "party":
		if dy > 0:
			_sel_zone = "box"
			_sel_index = current_box_page * SLOTS_PER_BOX + mini(_sel_index, BOX_COLS - 1)
		elif dx != 0:
			_sel_index = posmod(_sel_index + dx, GameState.MAX_PARTY_SIZE)
	else:
		var local_i := _sel_index - current_box_page * SLOTS_PER_BOX
		var col := posmod(local_i, BOX_COLS)
		var row := int(floor(float(local_i) / float(BOX_COLS)))
		if dy < 0 and row == 0:
			_sel_zone = "party"
			_sel_index = mini(col, GameState.MAX_PARTY_SIZE - 1)
		else:
			col = posmod(col + dx, BOX_COLS)
			row = clampi(row + dy, 0, BOX_ROWS - 1)
			_sel_index = current_box_page * SLOTS_PER_BOX + row * BOX_COLS + col
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -6.0)
	_refresh_all()


func _build_ui() -> void:
	var root := Control.new()
	root.name = "AmberBoxMatrixRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	MesozoicUIStyle.apply_theme(root)
	add_child(root)

	MesozoicUIStyle.attach_modal_scrim(root, self, 0.78)

	# Carved Aged-Bronze & Dark-Basalt 9-Slice Outer Chassis (frame_bronze_outer.png, x: 4..380, y: 4..236)
	var chassis := PanelContainer.new()
	chassis.name = "AmberMatrixBasaltChassis"
	chassis.position = Vector2(4.0, 4.0)
	chassis.size = Vector2(376.0, 232.0)
	chassis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chassis.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	chassis.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	root.add_child(chassis)

	# 1. Top Recessed Bronze & Amber Header Bar (y: 10..27)
	var hdr := HBoxContainer.new()
	hdr.position = Vector2(14.0, 10.0)
	hdr.size = Vector2(356.0, 16.0)
	hdr.add_theme_constant_override("separation", 4)
	root.add_child(hdr)

	var orb_ico := TextureRect.new()
	orb_ico.texture = PaleodexNewEntryUI._make_mini_capture_orb_icon()
	orb_ico.custom_minimum_size = Vector2(9.0, 9.0)
	orb_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	orb_ico.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	orb_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_child(orb_ico)

	var title_lbl := Label.new()
	title_lbl.text = "AMBERBOX MATRIX"
	_style_label(title_lbl, 7, Color("#FFE28A"))
	hdr.add_child(title_lbl)

	var prev_btn := _make_btn("<", Color(0.16, 0.14, 0.18), Color("#C89B4B"), 14.0)
	prev_btn.pressed.connect(func() -> void: _change_box_page(-1))
	hdr.add_child(prev_btn)

	_box_title_lbl = Label.new()
	_box_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_box_title_lbl, 6, Color("#F6E7C8"))
	hdr.add_child(_box_title_lbl)

	var next_btn := _make_btn(">", Color(0.16, 0.14, 0.18), Color("#C89B4B"), 14.0)
	next_btn.pressed.connect(func() -> void: _change_box_page(1))
	hdr.add_child(next_btn)

	var theme_btn := _make_btn("THEME", Color(0.20, 0.15, 0.10), Color("#FFB84D"), 34.0)
	theme_btn.pressed.connect(func() -> void: cycle_wallpaper(1))
	hdr.add_child(theme_btn)

	_close_btn = _make_btn("CLOSE", Color(0.28, 0.13, 0.14), Color("#D86858"), 34.0)
	_close_btn.pressed.connect(close)
	hdr.add_child(_close_btn)

	# 2. Left Column: Compact 6-Slot Active Party Strip (y: 29..69, w: 226)
	var party_frame := PanelContainer.new()
	party_frame.name = "MatrixPartyStrip"
	party_frame.position = Vector2(12.0, 29.0)
	party_frame.size = Vector2(226.0, 40.0)
	party_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(4, 2, MesozoicUIStyle.COL_BRONZE_BORDER))
	root.add_child(party_frame)

	var p_vb := VBoxContainer.new()
	p_vb.add_theme_constant_override("separation", 2)
	party_frame.add_child(p_vb)

	_party_hdr_lbl = Label.new()
	_party_hdr_lbl.text = "ACTIVE PARTY (0/6)"
	_style_label(_party_hdr_lbl, 5, Color("#FFD278"))
	p_vb.add_child(_party_hdr_lbl)

	_party_row = HBoxContainer.new()
	_party_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_party_row.add_theme_constant_override("separation", 3)
	p_vb.add_child(_party_row)

	# 3. Left-Bottom: Carved-Basalt 6x5 Recessed Stone Box Grid (30 cells) over Thematic Wallpaper (y: 72..212, w: 226)
	var matrix_frame := PanelContainer.new()
	matrix_frame.name = "AmberContainmentGridPanel"
	matrix_frame.position = Vector2(12.0, 72.0)
	matrix_frame.size = Vector2(226.0, 140.0)
	matrix_frame.clip_contents = true
	matrix_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(4, 4, MesozoicUIStyle.COL_BRONZE_BORDER))
	root.add_child(matrix_frame)

	_wallpaper_canvas = _ContainmentWallpaperCanvas.new()
	_wallpaper_canvas.name = "BoxWallpaperBackdrop"
	_wallpaper_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wallpaper_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	matrix_frame.add_child(_wallpaper_canvas)

	_box_grid = GridContainer.new()
	_box_grid.name = "ContainmentCellsGrid"
	_box_grid.columns = BOX_COLS
	_box_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box_grid.add_theme_constant_override("h_separation", 2)
	_box_grid.add_theme_constant_override("v_separation", 2)
	matrix_frame.add_child(_box_grid)

	# 4. Right Column: Quick-Inspect Card (x: 242..372, w: 130, y: 29..212, h: 183)
	var insp_panel := PanelContainer.new()
	insp_panel.name = "QuickInspectCard"
	insp_panel.position = Vector2(242.0, 29.0)
	insp_panel.size = Vector2(130.0, 183.0)
	insp_panel.clip_contents = true
	insp_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(5, 4, MesozoicUIStyle.COL_BRONZE_BORDER))
	root.add_child(insp_panel)

	var ivb := VBoxContainer.new()
	ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ivb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ivb.add_theme_constant_override("separation", 2)
	insp_panel.add_child(ivb)

	# Scanner viewport + warm amber-gold radial spotlight + recessed stone pedestal ring + sprite
	var scan_box := PanelContainer.new()
	scan_box.name = "InspectorPreviewViewport"
	scan_box.custom_minimum_size = Vector2(0.0, 52.0)
	scan_box.clip_contents = true
	scan_box.add_theme_stylebox_override("panel", _make_sb(Color(0.07, 0.06, 0.07, 0.98), Color("#B8893E"), 1, 3, 1, 1))
	ivb.add_child(scan_box)

	var scan_bg := _MiniHoloScannerBg.new()
	scan_bg.name = "InspectorSpotlightPedestal"
	scan_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	scan_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scan_box.add_child(scan_bg)

	var scan_cc := CenterContainer.new()
	scan_cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	scan_cc.offset_bottom = -3.0
	scan_box.add_child(scan_cc)

	_insp_sprite = TextureRect.new()
	_insp_sprite.custom_minimum_size = Vector2(44.0, 44.0)
	_insp_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_insp_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_insp_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scan_cc.add_child(_insp_sprite)

	# Name & Level Row with exact Caught Poké Ball Sprite
	var nm_row := HBoxContainer.new()
	nm_row.add_theme_constant_override("separation", 3)
	ivb.add_child(nm_row)

	_insp_ball_icon = TextureRect.new()
	_insp_ball_icon.name = "InspectorCaughtBallIcon"
	_insp_ball_icon.custom_minimum_size = Vector2(11.0, 11.0)
	_insp_ball_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_insp_ball_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_insp_ball_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_insp_ball_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	nm_row.add_child(_insp_ball_icon)

	_insp_name_lbl = Label.new()
	_insp_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_insp_name_lbl.clip_text = true
	_style_label(_insp_name_lbl, 7, Color("#FFF6E0"))
	nm_row.add_child(_insp_name_lbl)

	_insp_lv_lbl = Label.new()
	_style_label(_insp_lv_lbl, 6, Color("#FFD26A"))
	nm_row.add_child(_insp_lv_lbl)

	# Types row
	_insp_types_hb = HBoxContainer.new()
	_insp_types_hb.add_theme_constant_override("separation", 3)
	ivb.add_child(_insp_types_hb)

	# Nature & Held Item lines
	_insp_nature_lbl = Label.new()
	_insp_nature_lbl.clip_text = true
	_style_label(_insp_nature_lbl, 5, Color("#D8CEBC"))
	ivb.add_child(_insp_nature_lbl)

	_insp_held_lbl = Label.new()
	_insp_held_lbl.clip_text = true
	_style_label(_insp_held_lbl, 5, Color("#F2C268"))
	ivb.add_child(_insp_held_lbl)

	# 6-Stat Mini Bars
	var stats_vb := VBoxContainer.new()
	stats_vb.add_theme_constant_override("separation", 1)
	ivb.add_child(stats_vb)
	_insp_stat_rows.clear()
	for s_spec in [
		{ "key": "max_hp", "label": "HP",  "col": Color("#5ED87A") },
		{ "key": "atk",    "label": "ATK", "col": Color("#F07846") },
		{ "key": "def",    "label": "DEF", "col": Color("#E6B848") },
		{ "key": "spa",    "label": "SPA", "col": Color("#5AA8F8") },
		{ "key": "spd",    "label": "SPD", "col": Color("#70D4B8") },
		{ "key": "spe",    "label": "SPE", "col": Color("#D872D8") },
	]:
		var sr := HBoxContainer.new()
		sr.add_theme_constant_override("separation", 3)
		stats_vb.add_child(sr)
		var sl := Label.new()
		sl.text = str(s_spec["label"])
		sl.custom_minimum_size = Vector2(18.0, 0.0)
		_style_label(sl, 5, Color("#B8B0A0"))
		sr.add_child(sl)
		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 140.0
		bar.value = 0.0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0.0, 4.0)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var bg_bar := StyleBoxFlat.new()
		bg_bar.bg_color = Color(0.07, 0.075, 0.11, 1.0)
		bg_bar.border_color = Color("#5A462C")
		bg_bar.set_border_width_all(1)
		bg_bar.anti_aliasing = false
		var fg_bar := StyleBoxFlat.new()
		fg_bar.bg_color = s_spec["col"] as Color
		fg_bar.anti_aliasing = false
		bar.add_theme_stylebox_override("background", bg_bar)
		bar.add_theme_stylebox_override("fill", fg_bar)
		sr.add_child(bar)
		var sv := Label.new()
		sv.text = "--"
		sv.custom_minimum_size = Vector2(18.0, 0.0)
		sv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_style_label(sv, 5, Color("#F6EFE2"))
		sr.add_child(sv)
		_insp_stat_rows.append({ "key": str(s_spec["key"]), "bar": bar, "val": sv })

	var spc := Control.new()
	spc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ivb.add_child(spc)

	# Fast 1-Button Actions (DEPOSIT/WITHDRAW + SWAP + INFO)
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 3)
	ivb.add_child(act_row)

	_act_primary_btn = _make_btn("DEPOSIT", Color(0.16, 0.24, 0.18), Color("#6ED48A"), 44.0)
	_act_primary_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_act_primary_btn.pressed.connect(_on_primary_action_pressed)
	act_row.add_child(_act_primary_btn)

	_act_swap_btn = _make_btn("SWAP", Color(0.26, 0.20, 0.10), Color("#FFB84D"), 34.0)
	_act_swap_btn.pressed.connect(_on_swap_button_pressed)
	act_row.add_child(_act_swap_btn)

	_act_summary_btn = _make_btn("INFO", Color(0.12, 0.20, 0.28), Color("#58C4E8"), 28.0)
	_act_summary_btn.pressed.connect(_on_summary_pressed)
	act_row.add_child(_act_summary_btn)

	# 5. Bottom Status & Hotkey Strip (y: 216..230)
	_status_lbl = Label.new()
	_status_lbl.position = Vector2(14.0, 216.0)
	_status_lbl.size = Vector2(356.0, 14.0)
	_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_status_lbl, 5, Color("#F2CA78"))
	root.add_child(_status_lbl)


func _get_member_at(zone: String, idx: int) -> Dictionary:
	if zone == "party":
		if idx >= 0 and idx < GameState.party.size():
			return GameState.party[idx]
	elif zone == "box":
		if idx >= 0 and idx < GameState.storage_box.size():
			return GameState.storage_box[idx]
	return {}


func _on_slot_clicked(zone: String, idx: int) -> void:
	# If Swap is armed from the opposite zone, immediately execute 1-for-1 party <-> box swap!
	if not _swap_arm_zone.is_empty():
		if _swap_arm_zone == "party" and zone == "box" and idx < GameState.storage_box.size() and _swap_arm_index < GameState.party.size():
			var p_i := _swap_arm_index
			_clear_swap_arm()
			GameState.swap_party_and_box(p_i, idx)
			if AudioManager != null:
				AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
			_sel_zone = "party"
			_sel_index = p_i
			_refresh_all()
			return
		elif _swap_arm_zone == "box" and zone == "party" and idx < GameState.party.size() and _swap_arm_index < GameState.storage_box.size():
			var b_i := _swap_arm_index
			_clear_swap_arm()
			GameState.swap_party_and_box(idx, b_i)
			if AudioManager != null:
				AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
			_sel_zone = "party"
			_sel_index = idx
			_refresh_all()
			return
		elif _swap_arm_zone == zone and _swap_arm_index == idx:
			_clear_swap_arm()
			_refresh_all()
			return
	_sel_zone = zone
	_sel_index = idx
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -5.0)
	_refresh_all()


func _on_primary_action_pressed() -> void:
	var mon := _get_member_at(_sel_zone, _sel_index)
	if mon.is_empty():
		return
	if _sel_zone == "party":
		if GameState.party.size() <= 1:
			return
		_clear_swap_arm()
		GameState.deposit_party_member(_sel_index)
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
		_sel_index = clampi(_sel_index, 0, maxi(0, GameState.party.size() - 1))
	else:
		if GameState.party.size() >= GameState.MAX_PARTY_SIZE:
			return
		_clear_swap_arm()
		GameState.withdraw_box_member(_sel_index)
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
		if _sel_index >= GameState.storage_box.size() and GameState.storage_box.size() > 0:
			_sel_index = GameState.storage_box.size() - 1
	_refresh_all()


func _on_swap_button_pressed() -> void:
	var mon := _get_member_at(_sel_zone, _sel_index)
	if mon.is_empty() or GameState.storage_box.is_empty() or GameState.party.is_empty():
		return
	if _swap_arm_zone == _sel_zone and _swap_arm_index == _sel_index:
		_clear_swap_arm()
	else:
		_swap_arm_zone = _sel_zone
		_swap_arm_index = _sel_index
		_selected_party_swap_index = _sel_index if _sel_zone == "party" else -1
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_all()


func _on_summary_pressed() -> void:
	var mon := _get_member_at(_sel_zone, _sel_index)
	if mon.is_empty():
		return
	var pop := CreatureSummaryPopup.new()
	pop.setup(_sel_index, pixel_font, _sel_zone == "box", false)
	add_child(pop)


func _refresh_all() -> void:
	var total_pages := get_total_box_pages()
	current_box_page = clampi(current_box_page, 0, total_pages - 1)
	if _selected_party_swap_index >= GameState.party.size():
		_selected_party_swap_index = -1
	_rendered_tile_levels.clear()
	var wp := get_active_wallpaper()
	if is_instance_valid(_wallpaper_canvas):
		_wallpaper_canvas.wallpaper = wp
		_wallpaper_canvas.queue_redraw()
	if is_instance_valid(_box_title_lbl):
		_box_title_lbl.text = "BOX %d: %s (%d)" % [current_box_page + 1, str(wp["name"]), GameState.storage_box.size()]
	_refresh_party_strip()
	_refresh_matrix_grid(wp)
	_refresh_quick_inspect()
	_refresh_status_hint()


func _refresh_party_strip() -> void:
	if not is_instance_valid(_party_row):
		return
	for ch in _party_row.get_children():
		_party_row.remove_child(ch)
		ch.queue_free()
	if is_instance_valid(_party_hdr_lbl):
		_party_hdr_lbl.text = "ACTIVE PARTY (%d/%d)  -  CLICK OR [WASD] TO INSPECT / SWAP" % [GameState.party.size(), GameState.MAX_PARTY_SIZE]

	for i in range(GameState.MAX_PARTY_SIZE):
		var has_mon := i < GameState.party.size()
		var is_sel := (_sel_zone == "party" and _sel_index == i)
		var is_arm := (_swap_arm_zone == "party" and _swap_arm_index == i)
		var border := Color("#46E2FF") if is_arm else (Color("#FFE28A") if is_sel else (Color("#C89B4B") if i == 0 else Color(0.50, 0.42, 0.27, 0.78)))
		var bg := Color(0.18, 0.27, 0.31, 0.96) if is_arm else (Color(0.32, 0.26, 0.17, 0.97) if is_sel else (Color(0.155, 0.160, 0.200, 0.93) if has_mon else Color(0.10, 0.11, 0.145, 0.88)))

		var slot_btn := Button.new()
		slot_btn.name = "PartySlot_%d" % i
		slot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		slot_btn.custom_minimum_size = Vector2(32.0, 24.0)
		slot_btn.text = ""
		slot_btn.add_theme_stylebox_override("normal", _make_sb(bg, border, 2 if (is_sel or is_arm) else 1, 2, 1, 1))
		slot_btn.add_theme_stylebox_override("hover", _make_sb(bg.lightened(0.18), Color("#FFE28A"), 1, 2, 1, 1))
		slot_btn.add_theme_stylebox_override("focus", _make_sb(bg.lightened(0.18), Color("#FFE28A"), 2, 2, 1, 1))
		var cap_i := i
		slot_btn.pressed.connect(func() -> void: _on_slot_clicked("party", cap_i))
		_party_row.add_child(slot_btn)

		if has_mon:
			var mon: Dictionary = GameState.party[i]
			var lv := resolve_creature_level(mon)
			_rendered_tile_levels["party:%d" % i] = lv

			if is_sel or is_arm:
				var glow_bg := _CellSpotlightBackdrop.new()
				glow_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
				glow_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
				glow_bg.accent_color = Color("#5CE6FF") if is_arm else Color("#FFD26A")
				slot_btn.add_child(glow_bg)

			var spr := TextureRect.new()
			spr.set_anchors_preset(Control.PRESET_FULL_RECT)
			spr.offset_left = 2.0
			spr.offset_right = -2.0
			spr.offset_top = 1.0
			spr.offset_bottom = -1.0
			spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			FusionSpriteBuilder.apply_creature_icon(spr, mon)
			slot_btn.add_child(spr)

			var lv_tag := Label.new()
			lv_tag.text = "Lv.%d" % lv
			lv_tag.position = Vector2(2.0, 14.0)
			lv_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lv_tag.set_meta("creature_level", lv)
			_style_tile_label(lv_tag, 4, Color("#FFE69A"))
			slot_btn.add_child(lv_tag)

			var p_ball_id := PokeBallDatabase.normalize_ball_id(str(mon.get("caught_ball_id", "")))
			var pb_ico := TextureRect.new()
			pb_ico.name = "PartyStripBallIcon"
			pb_ico.texture = PokeBallDatabase.get_ball_icon(p_ball_id, 16, false)
			pb_ico.position = Vector2(25.0, 15.0)
			pb_ico.custom_minimum_size = Vector2(7.0, 7.0)
			pb_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pb_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pb_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			pb_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot_btn.add_child(pb_ico)
		else:
			var dash := Label.new()
			dash.text = "--"
			dash.set_anchors_preset(Control.PRESET_FULL_RECT)
			dash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			dash.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			dash.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_style_label(dash, 5, Color(0.45, 0.43, 0.38, 0.65))
			slot_btn.add_child(dash)


func _refresh_matrix_grid(wp: Dictionary) -> void:
	if not is_instance_valid(_box_grid):
		return
	for ch in _box_grid.get_children():
		_box_grid.remove_child(ch)
		ch.queue_free()

	var base_idx := current_box_page * SLOTS_PER_BOX
	var cell_bg: Color = wp.get("cell_bg", Color(0.10, 0.11, 0.14, 0.86)) as Color
	var wp_acc: Color = wp.get("accent", Color("#FFB84D")) as Color

	for local_i in range(SLOTS_PER_BOX):
		var box_idx := base_idx + local_i
		var has_mon := box_idx < GameState.storage_box.size()
		var is_sel := (_sel_zone == "box" and _sel_index == box_idx)
		var is_arm := (_swap_arm_zone == "box" and _swap_arm_index == box_idx)
		var border := Color("#46E2FF") if is_arm else (Color("#FFE28A") if is_sel else Color(wp_acc.r, wp_acc.g, wp_acc.b, 0.52 if has_mon else 0.22))
		var occ_bg := cell_bg.lightened(0.08)
		occ_bg.a = 0.92
		var bg := Color(0.18, 0.27, 0.31, 0.96) if is_arm else (Color(0.32, 0.26, 0.17, 0.97) if is_sel else (occ_bg if has_mon else cell_bg))

		var cell := Button.new()
		cell.name = "BoxCell_%d" % box_idx
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cell.custom_minimum_size = Vector2(32.0, 23.0)
		cell.text = ""
		cell.add_theme_stylebox_override("normal", _make_sb(bg, border, 2 if (is_sel or is_arm) else 1, 2, 1, 1))
		cell.add_theme_stylebox_override("hover", _make_sb(bg.lightened(0.18), MesozoicUIStyle.COL_AMBER_GOLD, 1, 2, 1, 1))
		cell.add_theme_stylebox_override("focus", _make_sb(bg.lightened(0.18), MesozoicUIStyle.COL_AMBER_GOLD, 2, 2, 1, 1))
		var cap_b := box_idx
		cell.pressed.connect(func() -> void: _on_slot_clicked("box", cap_b))
		_box_grid.add_child(cell)

		if has_mon:
			var mon: Dictionary = GameState.storage_box[box_idx]
			var lv := resolve_creature_level(mon)
			_rendered_tile_levels["box:%d" % box_idx] = lv

			if is_sel or is_arm:
				var glow_bg := _CellSpotlightBackdrop.new()
				glow_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
				glow_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
				glow_bg.accent_color = Color("#5CE6FF") if is_arm else Color("#FFD26A")
				cell.add_child(glow_bg)

			var spr := TextureRect.new()
			spr.set_anchors_preset(Control.PRESET_FULL_RECT)
			spr.offset_left = 3.0
			spr.offset_right = -3.0
			spr.offset_top = 1.0
			spr.offset_bottom = -2.0
			spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			FusionSpriteBuilder.apply_creature_icon(spr, mon)
			var cell_sp_id := str(mon.get("species_id", "")).strip_edges().to_lower()
			if GameState != null and GameState.is_legendary_species(cell_sp_id) and not GameState.is_species_caught(cell_sp_id):
				spr.material = null
				spr.modulate = Color(0.02, 0.03, 0.05, 0.96)
			cell.add_child(spr)

			var lv_lbl := Label.new()
			lv_lbl.text = "Lv.%d" % lv
			lv_lbl.position = Vector2(2.0, 14.0)
			lv_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lv_lbl.set_meta("creature_level", lv)
			_style_tile_label(lv_lbl, 4, Color("#FFE69A"))
			cell.add_child(lv_lbl)

			var cell_ball_id := PokeBallDatabase.normalize_ball_id(str(mon.get("caught_ball_id", "")))
			var b_ico := TextureRect.new()
			b_ico.name = "BoxCellBallIcon"
			b_ico.texture = PokeBallDatabase.get_ball_icon(cell_ball_id, 16, false)
			b_ico.position = Vector2(24.0, 14.0)
			b_ico.custom_minimum_size = Vector2(7.0, 7.0)
			b_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			b_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			b_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			b_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.add_child(b_ico)

			if bool(mon.get("is_fused", false)):
				var ftag := Label.new()
				ftag.name = "BoxCellFusionPip"
				var is_ref := str(mon.get("fusion_sprite_variant", "")).to_lower() == "reference"
				ftag.text = "R" if is_ref else "F"
				ftag.position = Vector2(2.0, 0.0)
				ftag.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_style_tile_label(ftag, 4, Color("#54C4F0") if is_ref else MesozoicUIStyle.COL_AMBER_GOLD)
				cell.add_child(ftag)

			if bool(mon.get("is_shiny", false)):
				var star := TextureRect.new()
				star.texture = PaleodexNewEntryUI._make_gold_star_icon()
				star.position = Vector2(24.0, 1.0)
				star.custom_minimum_size = Vector2(6.0, 6.0)
				star.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
				star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				star.mouse_filter = Control.MOUSE_FILTER_IGNORE
				cell.add_child(star)


func _refresh_quick_inspect() -> void:
	var mon := _get_member_at(_sel_zone, _sel_index)
	for ch in _insp_types_hb.get_children():
		_insp_types_hb.remove_child(ch)
		ch.queue_free()

	if mon.is_empty():
		_inspected_level = 0
		_insp_sprite.texture = null
		if is_instance_valid(_insp_ball_icon):
			_insp_ball_icon.visible = false
		_insp_name_lbl.text = "EMPTY CELL"
		_insp_lv_lbl.text = ""
		_insp_nature_lbl.text = "Select a creature"
		_insp_held_lbl.text = "Held: --"
		for sr in _insp_stat_rows:
			(sr["bar"] as ProgressBar).value = 0.0
			(sr["val"] as Label).text = "--"
		_act_primary_btn.text = "DEPOSIT" if _sel_zone == "party" else "WITHDRAW"
		_act_primary_btn.disabled = true
		_act_swap_btn.disabled = true
		_act_summary_btn.disabled = true
		return

	FusionSpriteBuilder.apply_creature_visual(_insp_sprite, mon)
	var insp_sp_id := str(mon.get("species_id", "kindlony")).strip_edges().to_lower()
	var insp_sil := GameState != null and GameState.is_legendary_species(insp_sp_id) and not GameState.is_species_caught(insp_sp_id)
	if insp_sil:
		_insp_sprite.material = null
		_insp_sprite.modulate = Color(0.02, 0.03, 0.05, 0.96)
	else:
		_insp_sprite.modulate = Color.WHITE
		SpriteIdleAnimator.apply_to_canvas_item(_insp_sprite, mon)
	if is_instance_valid(_insp_ball_icon):
		_insp_ball_icon.visible = true
		var mb_id := PokeBallDatabase.normalize_ball_id(str(mon.get("caught_ball_id", "")))
		_insp_ball_icon.texture = PokeBallDatabase.get_ball_icon(mb_id, 16, false)
		_insp_ball_icon.tooltip_text = PokeBallDatabase.get_display_name(mb_id)
		_insp_ball_icon.set_meta("caught_ball_id", mb_id)
	var sp_id := str(mon.get("species_id", "kindlony")).strip_edges().to_lower()
	var d_name := str(mon.get("display_name", sp_id.capitalize())).to_upper()
	var lv := resolve_creature_level(mon)
	_inspected_level = lv
	_insp_name_lbl.text = d_name.left(11)
	_insp_lv_lbl.text = "Lv.%d" % lv

	# Colored Type pills + Fusion Variant badge (BADASS / REF)
	var types := OverworldPauseMenu._resolve_member_types(mon)
	for t_s in types:
		var tu := str(t_s).to_upper()
		var bg: Color = TYPE_COLORS.get(tu, Color("#6A6860")) as Color
		var tp := PanelContainer.new()
		tp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tp.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 2.0, 6.0, 2.0))
		var tl := Label.new()
		tl.text = tu
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_style_label(tl, 5, Color("#FFFDF6"))
		tl.add_theme_constant_override("outline_size", 0)
		tp.add_child(tl)
		_insp_types_hb.add_child(tp)
	var fus_pill := MesozoicUIStyle.make_fusion_variant_badge(mon, pixel_font, true)
	if fus_pill != null:
		_insp_types_hb.add_child(fus_pill)

	var nat_str := GameState.get_nature_summary(str(mon.get("nature", "hardy")))
	_insp_nature_lbl.text = nat_str
	var held_id := str(mon.get("held_item", "")).strip_edges()
	_insp_held_lbl.text = "Relic: %s" % (held_id.replace("_", " ").capitalize() if not held_id.is_empty() else "None")

	# Populate 6 stats (falling back cleanly to base species stats if needed)
	var sd: Dictionary = GameState.get_species_data(sp_id)
	var stat_map := {
		"max_hp": int(mon.get("max_hp", sd.get("hp", 45))),
		"atk": int(mon.get("atk", mon.get("attack", sd.get("atk", 45)))),
		"def": int(mon.get("def", mon.get("defense", sd.get("def", 45)))),
		"spa": int(mon.get("spa", mon.get("sp_atk", sd.get("spa", 45)))),
		"spd": int(mon.get("spd", mon.get("sp_def", sd.get("spd", 45)))),
		"spe": int(mon.get("spe", mon.get("speed", sd.get("spe", 45)))),
	}
	for sr in _insp_stat_rows:
		var k := str(sr["key"])
		var v: int = maxi(1, int(stat_map.get(k, 20)))
		(sr["bar"] as ProgressBar).value = clampf(float(v), 0.0, 140.0)
		(sr["val"] as Label).text = str(v)

	# 1-button contextual Deposit / Withdraw + Swap + Summary
	if _sel_zone == "party":
		_act_primary_btn.text = "DEPOSIT"
		_act_primary_btn.disabled = GameState.party.size() <= 1
	else:
		_act_primary_btn.text = "WITHDRAW"
		_act_primary_btn.disabled = GameState.party.size() >= GameState.MAX_PARTY_SIZE

	var swap_active := (_swap_arm_zone == _sel_zone and _swap_arm_index == _sel_index)
	_act_swap_btn.text = "ARMED" if swap_active else "SWAP"
	_act_swap_btn.disabled = GameState.storage_box.is_empty() or GameState.party.is_empty()
	_act_summary_btn.disabled = false


func _refresh_status_hint() -> void:
	if not is_instance_valid(_status_lbl):
		return
	if not _swap_arm_zone.is_empty():
		var armed := _get_member_at(_swap_arm_zone, _swap_arm_index)
		var aname := str(armed.get("display_name", "CREATURE")).to_upper()
		var target_side := "CONTAINMENT MATRIX" if _swap_arm_zone == "party" else "ACTIVE PARTY"
		_status_lbl.text = "SWAP ARMED: %s -> Click any %s slot to trade 1-for-1! [ESC] Cancel" % [aname, target_side]
		_status_lbl.add_theme_color_override("font_color", Color("#6CE6FF"))
	else:
		_status_lbl.text = "[WASD] Move  [E/ENTER] Deposit/Withdraw  [X] Swap  [Q/R] Box/Theme  [ESC] Close"
		_status_lbl.add_theme_color_override("font_color", Color("#F2CA78"))


func _style_label(lbl: Label, font_size: int, color: Color) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)


func _style_tile_label(lbl: Label, font_size: int, color: Color) -> void:
	_style_label(lbl, font_size, color)
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.06, 0.96))
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.04, 0.95))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


func _make_btn(label_txt: String, bg: Color, border: Color, min_w: float = 36.0) -> Button:
	var btn := Button.new()
	btn.text = label_txt
	btn.custom_minimum_size = Vector2(min_w, 14.0)
	btn.add_theme_font_size_override("font_size", 5)
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_stylebox_override("normal", _make_sb(bg, border, 1, 2, 3, 1))
	btn.add_theme_stylebox_override("hover", _make_sb(bg.lightened(0.14), Color("#FFE28A"), 1, 2, 3, 1))
	btn.add_theme_stylebox_override("focus", _make_sb(bg.lightened(0.14), Color("#FFE28A"), 1, 2, 3, 1))
	btn.add_theme_stylebox_override("pressed", _make_sb(bg.darkened(0.14), border, 1, 2, 3, 1))
	btn.add_theme_stylebox_override("disabled", _make_sb(Color(0.10, 0.11, 0.14), Color(0.28, 0.28, 0.32), 1, 2, 3, 1))
	btn.add_theme_color_override("font_color", Color("#FFF8EA"))
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.47, 0.52))
	return btn


func _make_sb(bg: Color, border: Color, _bw: int, _rad: int, pad_h: int, pad_v: int) -> StyleBoxTexture:
	var stem := "plaque_slate_row"
	if border.r > 0.85 and border.g > 0.65 and border.b < 0.45:
		stem = "plaque_amber_selected"
	elif bg.r > 0.30 and bg.g < 0.18 and bg.b < 0.22:
		stem = "btn_crimson_bronze"
	elif bg.r < 0.12 and bg.g < 0.12 and bg.b < 0.16:
		stem = "recessed_slate_pill"
	return MesozoicUIStyle.load_paleo_tech_stylebox(stem, float(maxi(2, pad_h)), float(maxi(1, pad_v)), float(maxi(2, pad_h)), float(maxi(1, pad_v)))


class _MatrixBasaltChassis extends Control:
	## Weathered carved basalt-stone outer chassis with hammered amber-gold trim & 4 raw-amber corner crystals!
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color("#15161E"))
		draw_rect(r.grow(-2.0), Color("#1D1E28"))
		# Subtle carved basalt masonry joints along top & bottom edges
		for bx in range(20, int(size.x) - 16, 28):
			draw_line(Vector2(float(bx), 2.0), Vector2(float(bx), 6.0), Color("#0E0F15"), 1.0)
			draw_line(Vector2(float(bx), size.y - 6.0), Vector2(float(bx), size.y - 2.0), Color("#0E0F15"), 1.0)
		draw_rect(r, Color("#C89B4B"), false, 2.0)
		draw_rect(r.grow(-3.0), Color(0.84, 0.64, 0.28, 0.36), false, 1.0)
		# Header band recessed bronze strip
		draw_rect(Rect2(6.0, 4.0, size.x - 12.0, 18.0), Color(0.15, 0.11, 0.07, 0.94))
		draw_line(Vector2(6.0, 22.0), Vector2(size.x - 6.0, 22.0), Color("#C89B4B"), 1.0)
		# 4 Glowing raw-amber corner crystals
		for c in [Vector2(5.0, 5.0), Vector2(size.x - 5.0, 5.0), Vector2(5.0, size.y - 5.0), Vector2(size.x - 5.0, size.y - 5.0)]:
			draw_rect(Rect2(c - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), Color("#18151B"))
			var pts := PackedVector2Array([
				c + Vector2(0.0, -3.5), c + Vector2(3.5, 0.0),
				c + Vector2(0.0, 3.5), c + Vector2(-3.5, 0.0),
			])
			draw_colored_polygon(pts, Color("#E89624"))
			draw_rect(Rect2(c - Vector2(1.0, 1.5), Vector2(2.0, 2.0)), Color("#FFF2AA"))


class _ContainmentWallpaperCanvas extends Control:
	var wallpaper: Dictionary = {}

	func _draw() -> void:
		var bg_top: Color = wallpaper.get("bg_top", Color("#1D1A22")) as Color
		var bg_bot: Color = wallpaper.get("bg_bot", Color("#2A1D1B")) as Color
		var g_col: Color = wallpaper.get("grid_col", Color(0.84, 0.56, 0.24, 0.22)) as Color
		var wid: String = str(wallpaper.get("id", "volcanic_basalt"))
		# Smooth horizontal-banded gradient backdrop
		var bands := 8
		var bh := size.y / float(bands)
		for bi in range(bands):
			var c := bg_top.lerp(bg_bot, float(bi) / float(bands - 1))
			draw_rect(Rect2(0.0, float(bi) * bh, size.x, bh + 1.0), c)
		# Thematic prehistoric geometric motif per box wallpaper!
		if wid == "volcanic_basalt":
			for i in range(0, int(size.x) + 40, 24):
				draw_line(Vector2(float(i), 0.0), Vector2(float(i) - 24.0, size.y), g_col, 1.0)
			draw_line(Vector2(0.0, size.y * 0.72), Vector2(size.x, size.y * 0.60), Color(0.95, 0.45, 0.16, 0.24), 2.0)
		elif wid == "cycad_canopy":
			for y in range(12, int(size.y), 22):
				for x in range(12, int(size.x), 28):
					draw_line(Vector2(float(x) - 6.0, float(y) + 4.0), Vector2(float(x), float(y) - 4.0), g_col, 1.2)
					draw_line(Vector2(float(x), float(y) - 4.0), Vector2(float(x) + 6.0, float(y) + 4.0), g_col, 1.2)
		elif wid == "tidal_reef":
			for wy in range(14, int(size.y), 18):
				var pts := PackedVector2Array()
				for wx in range(0, int(size.x) + 12, 12):
					pts.append(Vector2(float(wx), float(wy) + sin(float(wx) * 0.08 + float(wy)) * 3.0))
				draw_polyline(pts, g_col, 1.2)
		else:
			# Amber Cavern hexagonal amber matrix shimmer
			for y in range(10, int(size.y), 20):
				for x in range(10, int(size.x), 24):
					var c := Vector2(float(x), float(y))
					draw_arc(c, 7.0, 0.0, TAU, 6, g_col, 1.0)


class _CellSpotlightBackdrop extends Control:
	## Soft warm radial backlight inside selected/armed AmberBox cells so dark sprites pop cleanly!
	var accent_color: Color = Color("#FFD26A")

	func _draw() -> void:
		var c := size * 0.5
		var rad := minf(size.x, size.y) * 0.62
		draw_circle(c, rad, Color(accent_color.r, accent_color.g, accent_color.b, 0.14))
		draw_circle(c, rad * 0.65, Color(1.0, 0.92, 0.68, 0.16))


class _MiniHoloScannerBg extends Control:
	## Warm Amber-Gold Radial Spotlight + Recessed Stone Pedestal Ring matching PaleodexNewEntryUI
	## so dark-carapace sprites (Trilobug, Tricerock, Ankylith) pop crisply against the basalt grid!
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		# Deep warm amber-obsidian backdrop glass
		draw_rect(r, Color("#18130E"))

		# Subtle holographic amber grid lines
		var gc := Color(0.94, 0.70, 0.28, 0.13)
		for x in range(10, int(size.x), 11):
			draw_line(Vector2(float(x), 1.0), Vector2(float(x), size.y - 1.0), gc, 1.0)
		for y in range(9, int(size.y), 11):
			draw_line(Vector2(1.0, float(y)), Vector2(size.x - 1.0, float(y)), gc, 1.0)

		# Layered warm amber-gold radial spotlight centered behind the creature silhouette
		var spot_c := Vector2(size.x * 0.5, size.y * 0.44)
		draw_circle(spot_c, 38.0, Color(0.96, 0.66, 0.20, 0.08))
		draw_circle(spot_c, 29.0, Color(1.00, 0.76, 0.28, 0.11))
		draw_circle(spot_c, 21.0, Color(1.00, 0.84, 0.42, 0.14))
		draw_circle(spot_c, 13.5, Color(1.00, 0.92, 0.64, 0.16))

		# Recessed carved-stone pedestal & luminous amber ring beneath the creature's feet
		var ped_c := Vector2(size.x * 0.5, size.y - 8.5)
		# Subtle upward holographic pedestal light cone behind dark silhouettes
		var beam := PackedVector2Array([
			ped_c + Vector2(-21.0, -1.5),
			ped_c + Vector2(21.0, -1.5),
			ped_c + Vector2(27.0, -39.0),
			ped_c + Vector2(-27.0, -39.0),
		])
		draw_colored_polygon(beam, Color(1.0, 0.80, 0.34, 0.075))
		# Outer recessed basalt stone plinth & carved bronze rim
		_draw_ellipse_filled(ped_c + Vector2(0.0, 1.2), 33.5, 7.6, Color(0.05, 0.04, 0.04, 0.85))
		_draw_ellipse_filled(ped_c, 31.5, 7.0, Color("#2A231D"))
		_draw_ellipse_outline(ped_c, 31.5, 7.0, Color("#C89238"), 1.3)
		# Inner glowing amber-gold energy ring (matching Paleodex pedestal)
		_draw_ellipse_filled(ped_c, 22.5, 4.9, Color(1.0, 0.76, 0.26, 0.26))
		_draw_ellipse_outline(ped_c, 22.5, 4.9, Color(1.0, 0.88, 0.48, 0.82), 1.0)
		_draw_ellipse_filled(ped_c, 13.0, 2.6, Color(1.0, 0.95, 0.74, 0.24))

		# Crisp bright amber corner targeting brackets cleanly inside the clipped viewport
		var bc := Color("#FFC252")
		draw_line(Vector2(3, 3), Vector2(9, 3), bc, 1.2)
		draw_line(Vector2(3, 3), Vector2(3, 9), bc, 1.2)
		draw_line(Vector2(size.x - 9, 3), Vector2(size.x - 3, 3), bc, 1.2)
		draw_line(Vector2(size.x - 3, 3), Vector2(size.x - 3, 9), bc, 1.2)
		draw_line(Vector2(3, size.y - 3), Vector2(9, size.y - 3), bc, 1.2)
		draw_line(Vector2(3, size.y - 9), Vector2(3, size.y - 3), bc, 1.2)
		draw_line(Vector2(size.x - 9, size.y - 3), Vector2(size.x - 3, size.y - 3), bc, 1.2)
		draw_line(Vector2(size.x - 3, size.y - 9), Vector2(size.x - 3, size.y - 3), bc, 1.2)

	func _draw_ellipse_filled(center: Vector2, rx: float, ry: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in range(28):
			var a := float(i) * TAU / 28.0
			pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		draw_colored_polygon(pts, col)

	func _draw_ellipse_outline(center: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
		var pts := PackedVector2Array()
		for i in range(29):
			var a := float(i) * TAU / 28.0
			pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		draw_polyline(pts, col, width)
