class_name StorageBoxPopup
extends CanvasLayer

## Authentic Pokemon-Style 16-Box PC Storage System (res://scripts/view/storage_box_popup.gd).
## Carved aged-bronze & dark-basalt HD-2D framing (ZERO StyleBoxFlat on panels/buttons) featuring:
##  - 16 Persistent Sparse Boxes (6x5 = 30 slots each, 480 capacity) with custom names & wallpapers
##  - 8 Scenic Pixel-Art Box Wallpapers visible cleanly behind translucent grid cells
##  - 3 Iconic Pokemon Hand-Cursor Modes (Blue QUICK MOVE / Red MENU / Green MULTI-SELECT)
##    plus native Mouse Drag-and-Drop across slots, Party, and Box arrows!
##  - Floating Animated Pixel-Art Gloved Hand Cursor carrying picked-up sprite(s) across Boxes & Party
##  - Pokemon Action Popup (MOVE, WITHDRAW/DEPOSIT, SUMMARY, GIVE/TAKE ITEM, MARKINGS, RELEASE)
##  - Clickable Box Header Menu (4x4 JUMP TO BOX, 8 WALLPAPERS, RENAME BOX, SORT BOX)
##  - Rich Right-Hand Inspector Card (Pedestal Sprite, Ball, Shiny, Gender, Types, 6 Markings, Ability, Nature, Relic, 6 Stats)

signal closed

@export var pixel_font: Font
@export var initial_mode: String = "quick" # "quick" | "menu" | "multi" | "withdraw" | "deposit"

const BOX_COLS: int = 6
const BOX_ROWS: int = 5
const SLOTS_PER_BOX: int = 30

enum HandMode { QUICK = 0, MENU = 1, MULTI = 2 }

const MARKING_GLYPHS: Array[String] = ["●", "▲", "■", "♥", "★", "◆"]
const MARKING_COLORS: Array[Color] = [
	Color("#7CE8FF"), Color("#7BFFAE"), Color("#FFD866"),
	Color("#FF82A8"), Color("#FFE876"), Color("#C896FF"),
]

const WALLPAPERS: Array[Dictionary] = [
	{
		"id": "volcanic_basalt",
		"name": "VOLCANIC BASALT",
		"bg_top": Color("#2A181C"),
		"bg_bot": Color("#462018"),
		"grid_col": Color(0.96, 0.56, 0.24, 0.36),
		"accent": Color("#F08B32"),
		"cell_bg": Color(0.11, 0.09, 0.12, 0.24),
	},
	{
		"id": "cycad_canopy",
		"name": "CYCAD CANOPY",
		"bg_top": Color("#173624"),
		"bg_bot": Color("#244E30"),
		"grid_col": Color(0.56, 0.90, 0.48, 0.36),
		"accent": Color("#6ED46E"),
		"cell_bg": Color(0.08, 0.15, 0.10, 0.24),
	},
	{
		"id": "tidal_reef",
		"name": "TIDAL REEF",
		"bg_top": Color("#12304C"),
		"bg_bot": Color("#1A4E66"),
		"grid_col": Color(0.42, 0.86, 0.98, 0.36),
		"accent": Color("#4CC2F0"),
		"cell_bg": Color(0.07, 0.14, 0.20, 0.24),
	},
	{
		"id": "amber_cavern",
		"name": "AMBER CAVERN",
		"bg_top": Color("#342412"),
		"bg_bot": Color("#543616"),
		"grid_col": Color(1.0, 0.80, 0.32, 0.38),
		"accent": Color("#FFC448"),
		"cell_bg": Color(0.14, 0.10, 0.06, 0.24),
	},
	{
		"id": "obsidian_night",
		"name": "OBSIDIAN NIGHT",
		"bg_top": Color("#10142A"),
		"bg_bot": Color("#1E1A38"),
		"grid_col": Color(0.70, 0.68, 0.98, 0.36),
		"accent": Color("#9E8CFF"),
		"cell_bg": Color(0.08, 0.08, 0.14, 0.24),
	},
	{
		"id": "glacier_spire",
		"name": "GLACIER SPIRE",
		"bg_top": Color("#1A384A"),
		"bg_bot": Color("#2B586C"),
		"grid_col": Color(0.76, 0.96, 1.0, 0.38),
		"accent": Color("#8CF0FF"),
		"cell_bg": Color(0.09, 0.16, 0.22, 0.24),
	},
	{
		"id": "solar_ziggurat",
		"name": "SOLAR ZIGGURAT",
		"bg_top": Color("#4A3214"),
		"bg_bot": Color("#6B4A1C"),
		"grid_col": Color(1.0, 0.88, 0.44, 0.40),
		"accent": Color("#FFE066"),
		"cell_bg": Color(0.16, 0.12, 0.06, 0.24),
	},
	{
		"id": "chrono_rift",
		"name": "CHRONO RIFT",
		"bg_top": Color("#1E1236"),
		"bg_bot": Color("#38184E"),
		"grid_col": Color(0.84, 0.46, 1.0, 0.38),
		"accent": Color("#E070FF"),
		"cell_bg": Color(0.12, 0.08, 0.18, 0.24),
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
var hand_mode: HandMode = HandMode.QUICK
var _pc_action_mode: String = "quick" # "quick" | "menu" | "multi" | "withdraw" | "deposit"

## Selection cursor: { "zone": "party" | "box", "index": int (0..5 for party, 0..29 local slot for box) }
var _sel_zone: String = "party"
var _sel_index: int = 0

## Floating Held Creature State (Pokemon Hand Cursor Pick-Up!)
## { "active": bool, "zone": "party"|"box", "box": int, "slot": int, "party_idx": int, "mon": Dictionary }
var _held_single: Dictionary = {}
## Multi-Select Rectangle & Carried Batch
var _multi_anchor: Vector2i = Vector2i(-1, -1)
var _multi_held_items: Array[Dictionary] = [] # [{ "rel_col", "rel_row", "from_box", "from_slot", "mon" }]

## Mouse Drag Tracking
var _drag_press_active: bool = false
var _drag_started: bool = false
var _drag_press_pos: Vector2 = Vector2.ZERO
var _drag_press_zone: String = ""
var _drag_press_slot: int = -1
var _using_mouse_cursor: bool = false
var _mouse_pos_local: Vector2 = Vector2.ZERO

## Legacy compatibility mirrors
var _swap_arm_zone: String = ""
var _swap_arm_index: int = -1
var _selected_party_swap_index: int = -1

var _root_ctrl: Control = null
var _box_title_btn: Button = null
var _box_title_lbl: Label = null
var _mode_btn: Button = null
var _party_hdr_lbl: Label = null
var _status_lbl: Label = null
var _party_row: HBoxContainer = null
var _box_grid: GridContainer = null
var _wallpaper_canvas: _ContainmentWallpaperCanvas = null
var _hand_cursor: _PokemonHandCursor = null
var _close_btn: Button = null
var _prev_box_btn: Button = null
var _next_box_btn: Button = null
var _party_slot_btns: Array[Button] = []
var _box_cell_btns: Array[Button] = []

# Right-hand quick-inspect card widgets
var _insp_sprite: TextureRect = null
var _insp_ball_icon: TextureRect = null
var _insp_shiny_icon: TextureRect = null
var _insp_name_lbl: Label = null
var _insp_gender_lbl: Label = null
var _insp_lv_lbl: Label = null
var _insp_types_hb: HBoxContainer = null
var _insp_markings_hb: HBoxContainer = null
var _insp_ability_lbl: Label = null
var _insp_nature_lbl: Label = null
var _insp_held_lbl: Label = null
var _insp_stat_rows: Array[Dictionary] = []
var _act_primary_btn: Button = null
var _act_swap_btn: Button = null
var _act_summary_btn: Button = null
var _inspected_level: int = 0
var _rendered_tile_levels: Dictionary = {} # "party:0" / "box:3" -> int

# Active Sub-Modal Overlay (Action Menu / Box Options / Jump Grid / Wallpaper / Rename / Markings / Item / Release)
var _sub_overlay: Control = null
var _sub_kind: String = ""
var _sub_buttons: Array[Button] = []
var _sub_cursor: int = 0
var _status_flash_msg: String = ""
var _status_flash_timer: float = 0.0
var _opened_msec: int = 0


static func resolve_creature_level(mon: Dictionary) -> int:
	if mon.is_empty():
		return 0
	return maxi(1, int(mon.get("level", mon.get("lv", 1))))


func get_selected_member() -> Dictionary:
	return _get_member_at(_sel_zone, _sel_index)


func get_inspected_level() -> int:
	return _inspected_level


func get_rendered_tile_level(zone: String, idx: int) -> int:
	return int(_rendered_tile_levels.get("%s:%d" % [zone, idx], 0))


func is_holding_creature() -> bool:
	return bool(_held_single.get("active", false)) or not _multi_held_items.is_empty()


func _ready() -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	layer = 85
	process_mode = Node.PROCESS_MODE_ALWAYS
	_opened_msec = Time.get_ticks_msec()
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	if GameState != null:
		GameState.ensure_pc_box_layout()
		current_box_page = clampi(GameState.pc_active_box, 0, GameState.PC_BOX_COUNT - 1)
		wallpaper_index = GameState.get_pc_box_wallpaper(current_box_page)

	_pc_action_mode = initial_mode.strip_edges().to_lower()
	match _pc_action_mode:
		"menu":
			hand_mode = HandMode.MENU
			_sel_zone = "box"
			_sel_index = 0
		"multi":
			hand_mode = HandMode.MULTI
			_sel_zone = "box"
			_sel_index = 0
		"withdraw":
			hand_mode = HandMode.QUICK
			_sel_zone = "box"
			_sel_index = 0
		"deposit":
			hand_mode = HandMode.QUICK
			_sel_zone = "party"
			_sel_index = 0
		_:
			_pc_action_mode = "quick"
			hand_mode = HandMode.QUICK
			_sel_zone = "party" if not GameState.party.is_empty() else "box"
			_sel_index = 0

	_build_ui()

	if not GameState.party_changed.is_connected(_refresh_all):
		GameState.party_changed.connect(_refresh_all)
	if not GameState.storage_box_changed.is_connected(_refresh_all):
		GameState.storage_box_changed.connect(_refresh_all)

	_refresh_all()


func _exit_tree() -> void:
	if GameState != null:
		GameState.pc_active_box = clampi(current_box_page, 0, GameState.PC_BOX_COUNT - 1)
		if GameState.party_changed.is_connected(_refresh_all):
			GameState.party_changed.disconnect(_refresh_all)
		if GameState.storage_box_changed.is_connected(_refresh_all):
			GameState.storage_box_changed.disconnect(_refresh_all)


func _process(delta: float) -> void:
	if _status_flash_timer > 0.0:
		_status_flash_timer = maxf(0.0, _status_flash_timer - delta)
		if _status_flash_timer <= 0.0:
			_status_flash_msg = ""
			_refresh_status_hint()
	if is_instance_valid(_hand_cursor):
		_hand_cursor.anim_t += delta
		_sync_hand_cursor_visual()
		_hand_cursor.queue_redraw()


func set_hand_mode(mode: HandMode) -> void:
	_cancel_held()
	hand_mode = mode
	if mode == HandMode.MENU:
		_pc_action_mode = "menu"
	elif mode == HandMode.MULTI:
		_pc_action_mode = "multi"
	elif _pc_action_mode != "withdraw" and _pc_action_mode != "deposit":
		_pc_action_mode = "quick"
	if AudioManager != null:
		AudioManager.play_sfx("ui_tab_switch", 0.02, -4.0)
	_refresh_all()


func cycle_hand_mode() -> void:
	var nxt := (int(hand_mode) + 1) % 3
	set_hand_mode(nxt as HandMode)


func set_wallpaper_index(idx: int) -> void:
	wallpaper_index = posmod(idx, WALLPAPERS.size())
	if GameState != null:
		GameState.set_pc_box_wallpaper(current_box_page, wallpaper_index, false)
	_refresh_all()


func cycle_wallpaper(step: int = 1) -> void:
	set_wallpaper_index(wallpaper_index + step)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.03, -4.0)


func get_active_wallpaper() -> Dictionary:
	return WALLPAPERS[posmod(wallpaper_index, WALLPAPERS.size())]


func select_entry(zone: String, idx: int) -> void:
	_sel_zone = zone
	if _sel_zone == "box":
		var abs_i := maxi(0, idx)
		if abs_i >= SLOTS_PER_BOX:
			current_box_page = clampi(int(floor(float(abs_i) / float(SLOTS_PER_BOX))), 0, get_total_box_pages() - 1)
			wallpaper_index = GameState.get_pc_box_wallpaper(current_box_page)
			_sel_index = abs_i % SLOTS_PER_BOX
		else:
			_sel_index = clampi(abs_i, 0, SLOTS_PER_BOX - 1)
	else:
		_sel_index = clampi(idx, 0, GameState.MAX_PARTY_SIZE - 1)
	_using_mouse_cursor = false
	_refresh_all()


func get_total_box_pages() -> int:
	return GameState.PC_BOX_COUNT if GameState != null else 16


func jump_to_box(box_idx: int) -> void:
	current_box_page = posmod(box_idx, get_total_box_pages())
	if GameState != null:
		GameState.pc_active_box = current_box_page
		wallpaper_index = GameState.get_pc_box_wallpaper(current_box_page)
	_multi_anchor = Vector2i(-1, -1)
	if AudioManager != null:
		AudioManager.play_sfx("ui_tab_switch", 0.02, -4.0)
	_refresh_all()


func change_box_page(delta: int) -> void:
	_change_box_page(delta)


func _change_box_page(delta: int) -> void:
	jump_to_box(current_box_page + delta)


func _cancel_held() -> void:
	_held_single.clear()
	_multi_anchor = Vector2i(-1, -1)
	_multi_held_items.clear()
	_drag_press_active = false
	_drag_started = false
	_clear_swap_arm()


func _clear_swap_arm() -> void:
	_swap_arm_zone = ""
	_swap_arm_index = -1
	_selected_party_swap_index = -1


func _flash_status(msg: String, duration: float = 2.4) -> void:
	_status_flash_msg = msg
	_status_flash_timer = duration
	_refresh_status_hint()


func close() -> void:
	_close_sub_overlay()
	_cancel_held()
	MesozoicUIStyle.pop_modal_overlay(self)
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if is_instance_valid(_sub_overlay) or is_instance_valid(_active_summary_popup):
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_mouse_pos_local = mm.position
		if _drag_press_active and not _drag_started:
			if mm.position.distance_to(_drag_press_pos) >= 5.0:
				_drag_started = true
				_using_mouse_cursor = true
				_begin_drag_pickup(_drag_press_zone, _drag_press_slot)
		elif is_holding_creature():
			_using_mouse_cursor = true
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if is_holding_creature() or _multi_anchor.x >= 0:
				get_viewport().set_input_as_handled()
				_cancel_held()
				if AudioManager != null:
					AudioManager.play_sfx("ui_cancel", 0.0, -4.0)
				_refresh_all()
				return
		elif mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			if _drag_press_active:
				var was_drag := _drag_started
				_drag_press_active = false
				_drag_started = false
				if was_drag and is_holding_creature():
					_finish_mouse_drop(mb.position)
					get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_active_summary_popup):
		return
	# Only debounce confirm keys during the opening 90ms so LB/RB box switches, D-Pad & [B] work immediately!
	var in_open_grace: bool = (Time.get_ticks_msec() - _opened_msec) < 90
	if in_open_grace:
		if event is InputEventKey and (event as InputEventKey).keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			return
		if event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == JOY_BUTTON_A:
			return

	# Route input cleanly when a sub-menu / popup is active
	if is_instance_valid(_sub_overlay):
		if _sub_kind == "rename":
			if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
				if (event as InputEventKey).keycode == KEY_ESCAPE:
					get_viewport().set_input_as_handled()
					_close_sub_overlay()
			return
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_close_sub_overlay()
			return
		if event is InputEventKey:
			var sk := event as InputEventKey
			if sk.pressed and not sk.echo:
				match sk.keycode:
					KEY_ESCAPE:
						get_viewport().set_input_as_handled()
						_close_sub_overlay()
					KEY_W, KEY_UP:
						get_viewport().set_input_as_handled()
						_move_sub_cursor(-1)
					KEY_S, KEY_DOWN:
						get_viewport().set_input_as_handled()
						_move_sub_cursor(1)
					KEY_A, KEY_LEFT:
						get_viewport().set_input_as_handled()
						_move_sub_cursor(-1)
					KEY_D, KEY_RIGHT:
						get_viewport().set_input_as_handled()
						_move_sub_cursor(1)
					KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
						get_viewport().set_input_as_handled()
						if _sub_cursor >= 0 and _sub_cursor < _sub_buttons.size() and is_instance_valid(_sub_buttons[_sub_cursor]):
							_sub_buttons[_sub_cursor].pressed.emit()
		elif event is InputEventJoypadButton:
			var sjb := event as InputEventJoypadButton
			if sjb.pressed:
				match sjb.button_index:
					JOY_BUTTON_B:
						get_viewport().set_input_as_handled()
						_close_sub_overlay()
					JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT:
						get_viewport().set_input_as_handled()
						_move_sub_cursor(-1)
					JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT:
						get_viewport().set_input_as_handled()
						_move_sub_cursor(1)
					JOY_BUTTON_A:
						get_viewport().set_input_as_handled()
						if _sub_cursor >= 0 and _sub_cursor < _sub_buttons.size() and is_instance_valid(_sub_buttons[_sub_cursor]):
							_sub_buttons[_sub_cursor].pressed.emit()
		return

	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if is_holding_creature() or _multi_anchor.x >= 0:
			_cancel_held()
			if AudioManager != null:
				AudioManager.play_sfx("ui_cancel", 0.0, -4.0)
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
				KEY_PAGEDOWN, KEY_BRACKETRIGHT:
					get_viewport().set_input_as_handled()
					_change_box_page(1)
				KEY_TAB:
					get_viewport().set_input_as_handled()
					cycle_hand_mode()
				KEY_B:
					get_viewport().set_input_as_handled()
					open_box_jump_modal()
				KEY_O:
					get_viewport().set_input_as_handled()
					open_box_options_menu()
				KEY_R:
					get_viewport().set_input_as_handled()
					cycle_wallpaper(1)
				KEY_X:
					get_viewport().set_input_as_handled()
					_on_swap_button_pressed()
				KEY_I:
					get_viewport().set_input_as_handled()
					_on_summary_pressed()
				KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					get_viewport().set_input_as_handled()
					_activate_current_slot()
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
					if is_holding_creature() or _multi_anchor.x >= 0:
						_cancel_held()
						_refresh_all()
					else:
						close()
				JOY_BUTTON_A:
					get_viewport().set_input_as_handled()
					_activate_current_slot()
				JOY_BUTTON_X:
					get_viewport().set_input_as_handled()
					open_box_jump_modal()
				JOY_BUTTON_Y:
					get_viewport().set_input_as_handled()
					cycle_hand_mode()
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


func _move_cursor(dx: int, dy: int) -> void:
	_using_mouse_cursor = false
	if _sel_zone == "party":
		if dy > 0:
			_sel_zone = "box"
			_sel_index = clampi(_sel_index, 0, BOX_COLS - 1)
		elif dx != 0:
			_sel_index = posmod(_sel_index + dx, GameState.MAX_PARTY_SIZE)
	else:
		var col := posmod(_sel_index, BOX_COLS)
		var row := int(floor(float(_sel_index) / float(BOX_COLS)))
		if dy < 0 and row == 0:
			if _multi_anchor.x < 0 and _multi_held_items.is_empty():
				_sel_zone = "party"
				_sel_index = clampi(col, 0, GameState.MAX_PARTY_SIZE - 1)
		else:
			if dx < 0 and col == 0 and _multi_anchor.x < 0:
				_change_box_page(-1)
				_sel_index = row * BOX_COLS + (BOX_COLS - 1)
				return
			elif dx > 0 and col == BOX_COLS - 1 and _multi_anchor.x < 0:
				_change_box_page(1)
				_sel_index = row * BOX_COLS
				return
			col = clampi(col + dx, 0, BOX_COLS - 1)
			row = clampi(row + dy, 0, BOX_ROWS - 1)
			_sel_index = row * BOX_COLS + col
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -6.0)
	_refresh_all()


# ==============================================================================
# BUILD UI (CARVED AGED-BRONZE 9-SLICE + OPEN SCENIC BOX WALLPAPER, 0 STYLEBOXFLAT)
# ==============================================================================

func _build_ui() -> void:
	_root_ctrl = Control.new()
	_root_ctrl.name = "AmberBoxMatrixRoot"
	_root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	MesozoicUIStyle.apply_theme(_root_ctrl)
	add_child(_root_ctrl)

	MesozoicUIStyle.attach_modal_scrim(_root_ctrl, self, 0.78)

	# Carved Aged-Bronze & Dark-Basalt 9-Slice Outer Chassis (x: 4..380, y: 4..236)
	var chassis := PanelContainer.new()
	chassis.name = "AmberMatrixBasaltChassis"
	chassis.position = Vector2(4.0, 4.0)
	chassis.size = Vector2(376.0, 232.0)
	chassis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chassis.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	chassis.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	_root_ctrl.add_child(chassis)

	# 1. Top Header Bar (y: 9..24) — Brand + Hand-Mode Pill + Box List + Close
	var hdr := HBoxContainer.new()
	hdr.position = Vector2(12.0, 9.0)
	hdr.size = Vector2(360.0, 15.0)
	hdr.add_theme_constant_override("separation", 4)
	_root_ctrl.add_child(hdr)

	var orb_ico := TextureRect.new()
	orb_ico.texture = MesozoicUIStyle.make_amber_spark4_icon(9)
	orb_ico.custom_minimum_size = Vector2(9.0, 9.0)
	orb_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	orb_ico.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	orb_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_child(orb_ico)

	var title_lbl := Label.new()
	title_lbl.text = "AMBERBOX MATRIX · PC"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title_lbl, 6, Color("#FFE28A"))
	hdr.add_child(title_lbl)

	_mode_btn = _make_btn("QUICK [TAB]", Color(0.12, 0.22, 0.34), Color("#5CE6FF"), 78.0)
	_mode_btn.name = "PCHandModeButton"
	_mode_btn.icon = _get_mode_gem_tex(0)
	_mode_btn.add_theme_constant_override("h_separation", 4)
	_mode_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 8.0, 1.0, 7.0, 1.0))
	_mode_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 8.0, 1.0, 7.0, 1.0))
	_mode_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 8.0, 1.0, 7.0, 1.0))
	_mode_btn.pressed.connect(cycle_hand_mode)
	hdr.add_child(_mode_btn)

	var boxes_btn := _make_btn("BOX LIST [B]", Color(0.20, 0.16, 0.11), Color("#FFB84D"), 60.0)
	boxes_btn.name = "PCBoxListButton"
	boxes_btn.pressed.connect(open_box_jump_modal)
	hdr.add_child(boxes_btn)

	_close_btn = _make_btn("CLOSE", Color(0.28, 0.13, 0.14), Color("#D86858"), 36.0)
	_close_btn.pressed.connect(close)
	hdr.add_child(_close_btn)

	# 2. Left-Top Active Party Tray (x: 12..238, y: 25..66, h: 41)
	var party_frame := PanelContainer.new()
	party_frame.name = "MatrixPartyStrip"
	party_frame.position = Vector2(12.0, 25.0)
	party_frame.size = Vector2(226.0, 41.0)
	party_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(5, 4, MesozoicUIStyle.COL_BRONZE_BORDER))
	_root_ctrl.add_child(party_frame)

	var p_vb := VBoxContainer.new()
	p_vb.add_theme_constant_override("separation", 1)
	party_frame.add_child(p_vb)

	_party_hdr_lbl = Label.new()
	_party_hdr_lbl.text = "ACTIVE PARTY (0/6)"
	_party_hdr_lbl.clip_text = true
	_style_label(_party_hdr_lbl, 4, Color("#FFD278"))
	p_vb.add_child(_party_hdr_lbl)

	_party_row = HBoxContainer.new()
	_party_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_party_row.add_theme_constant_override("separation", 3)
	p_vb.add_child(_party_row)

	# 3. Left-Middle Authentic Clickable Pokemon Box Header Bar (x: 12..238, y: 67..83, h: 16)
	var box_hdr := HBoxContainer.new()
	box_hdr.name = "PokemonBoxHeaderBar"
	box_hdr.position = Vector2(12.0, 67.0)
	box_hdr.size = Vector2(226.0, 16.0)
	box_hdr.add_theme_constant_override("separation", 3)
	_root_ctrl.add_child(box_hdr)

	_prev_box_btn = _make_btn("", Color(0.16, 0.14, 0.18), Color("#C89B4B"), 18.0)
	_prev_box_btn.name = "PrevBoxBtn"
	_prev_box_btn.icon = _get_box_arrow_tex(true)
	_prev_box_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prev_box_btn.pressed.connect(func() -> void: _change_box_page(-1))
	box_hdr.add_child(_prev_box_btn)

	_box_title_btn = _make_btn("", Color(0.18, 0.14, 0.10), Color("#E8B858"), 120.0)
	_box_title_btn.name = "BoxNameHeaderButton"
	_box_title_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box_title_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar", 8.0, 2.0, 8.0, 2.0))
	_box_title_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 8.0, 2.0, 8.0, 2.0))
	_box_title_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 8.0, 2.0, 8.0, 2.0))
	_box_title_btn.pressed.connect(open_box_options_menu)
	box_hdr.add_child(_box_title_btn)

	_box_title_lbl = Label.new()
	_box_title_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_box_title_lbl.offset_left = 8.0
	_box_title_lbl.offset_right = -8.0
	_box_title_lbl.clip_text = true
	_box_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_box_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(_box_title_lbl, 5, Color("#FFF4D4"))
	_box_title_btn.add_child(_box_title_lbl)

	_next_box_btn = _make_btn("", Color(0.16, 0.14, 0.18), Color("#C89B4B"), 18.0)
	_next_box_btn.name = "NextBoxBtn"
	_next_box_btn.icon = _get_box_arrow_tex(false)
	_next_box_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next_box_btn.pressed.connect(func() -> void: _change_box_page(1))
	box_hdr.add_child(_next_box_btn)

	# 4. Left-Bottom Open Scenic 6x5 Box Canvas over Pixel-Art Wallpaper (x: 12..238, y: 84..214, h: 130)
	var matrix_frame := PanelContainer.new()
	matrix_frame.name = "AmberContainmentGridPanel"
	matrix_frame.position = Vector2(12.0, 84.0)
	matrix_frame.size = Vector2(226.0, 130.0)
	matrix_frame.clip_contents = true
	matrix_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(4, 3, MesozoicUIStyle.COL_BRONZE_BORDER))
	_root_ctrl.add_child(matrix_frame)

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
	_box_grid.add_theme_constant_override("v_separation", 1)
	matrix_frame.add_child(_box_grid)

	# 5. Right Column: Authentic Pokemon Quick-Inspect Card (x: 242..372, y: 26..214, w: 130, h: 188)
	var insp_panel := PanelContainer.new()
	insp_panel.name = "QuickInspectCard"
	insp_panel.position = Vector2(242.0, 26.0)
	insp_panel.size = Vector2(130.0, 188.0)
	insp_panel.clip_contents = true
	insp_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(5, 4, MesozoicUIStyle.COL_BRONZE_BORDER))
	_root_ctrl.add_child(insp_panel)

	var ivb := VBoxContainer.new()
	ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ivb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ivb.add_theme_constant_override("separation", 2)
	insp_panel.add_child(ivb)

	# Scenic Pedestal Viewport + Ball + Shiny Badge
	var scan_box := PanelContainer.new()
	scan_box.name = "InspectorPreviewViewport"
	scan_box.custom_minimum_size = Vector2(0.0, 48.0)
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
	scan_cc.offset_bottom = -2.0
	scan_box.add_child(scan_cc)

	_insp_sprite = TextureRect.new()
	_insp_sprite.custom_minimum_size = Vector2(42.0, 42.0)
	_insp_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_insp_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_insp_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scan_cc.add_child(_insp_sprite)

	# Name + Shiny Sparkle + Gender + Level + Caught Ball Row (strict inline 6x6 sizing — never stretched!)
	var nm_row := HBoxContainer.new()
	nm_row.add_theme_constant_override("separation", 2)
	ivb.add_child(nm_row)

	_insp_ball_icon = TextureRect.new()
	_insp_ball_icon.name = "InspectorCaughtBallIcon"
	_insp_ball_icon.custom_minimum_size = Vector2(10.0, 10.0)
	_insp_ball_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_insp_ball_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_insp_ball_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_insp_ball_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	nm_row.add_child(_insp_ball_icon)

	_insp_name_lbl = Label.new()
	_insp_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_insp_name_lbl.clip_text = true
	_style_label(_insp_name_lbl, 6, Color("#FFF6E0"))
	nm_row.add_child(_insp_name_lbl)

	_insp_shiny_icon = TextureRect.new()
	_insp_shiny_icon.name = "InspectorShinyStarIcon"
	_insp_shiny_icon.texture = _get_mini_shiny_sparkle_tex()
	_insp_shiny_icon.custom_minimum_size = Vector2(6.0, 6.0)
	_insp_shiny_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_insp_shiny_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_insp_shiny_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_insp_shiny_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_insp_shiny_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_insp_shiny_icon.visible = false
	nm_row.add_child(_insp_shiny_icon)

	_insp_gender_lbl = Label.new()
	_insp_gender_lbl.visible = false
	nm_row.add_child(_insp_gender_lbl)

	var gender_ico := TextureRect.new()
	gender_ico.name = "InspectorGenderIcon"
	gender_ico.custom_minimum_size = Vector2(7.0, 8.0)
	gender_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gender_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gender_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gender_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gender_ico.visible = false
	nm_row.add_child(gender_ico)

	_insp_lv_lbl = Label.new()
	_style_label(_insp_lv_lbl, 6, Color("#FFD26A"))
	nm_row.add_child(_insp_lv_lbl)

	# Types + 6 Markings Row
	var tm_row := HBoxContainer.new()
	tm_row.add_theme_constant_override("separation", 3)
	ivb.add_child(tm_row)

	_insp_types_hb = HBoxContainer.new()
	_insp_types_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_insp_types_hb.add_theme_constant_override("separation", 2)
	tm_row.add_child(_insp_types_hb)

	_insp_markings_hb = HBoxContainer.new()
	_insp_markings_hb.name = "InspectorMarkingsRow"
	_insp_markings_hb.add_theme_constant_override("separation", 1)
	tm_row.add_child(_insp_markings_hb)

	# Ability, Nature & Held Item
	_insp_ability_lbl = Label.new()
	_insp_ability_lbl.clip_text = true
	_style_label(_insp_ability_lbl, 5, Color("#A8E6CF"))
	ivb.add_child(_insp_ability_lbl)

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
		sr.add_theme_constant_override("separation", 2)
		stats_vb.add_child(sr)
		var sl := Label.new()
		sl.text = str(s_spec["label"])
		sl.custom_minimum_size = Vector2(16.0, 0.0)
		_style_label(sl, 4, Color("#B8B0A0"))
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
		sv.custom_minimum_size = Vector2(16.0, 0.0)
		sv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_style_label(sv, 4, Color("#F6EFE2"))
		sr.add_child(sv)
		_insp_stat_rows.append({ "key": str(s_spec["key"]), "bar": bar, "val": sv })

	var spc := Control.new()
	spc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ivb.add_child(spc)

	# Bottom 3 Action Buttons (DEPOSIT/WITHDRAW + MOVE + MENU/INFO)
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 2)
	ivb.add_child(act_row)

	_act_primary_btn = _make_btn("DEPOSIT", Color(0.16, 0.24, 0.18), Color("#6ED48A"), 42.0)
	_act_primary_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_act_primary_btn.add_theme_font_size_override("font_size", 4)
	_act_primary_btn.pressed.connect(_on_primary_action_pressed)
	act_row.add_child(_act_primary_btn)

	_act_swap_btn = _make_btn("MOVE", Color(0.24, 0.18, 0.10), Color("#FFB84D"), 40.0)
	_act_swap_btn.add_theme_font_size_override("font_size", 4)
	_act_swap_btn.pressed.connect(_on_swap_button_pressed)
	act_row.add_child(_act_swap_btn)

	_act_summary_btn = _make_btn("MENU", Color(0.12, 0.20, 0.28), Color("#58C4E8"), 32.0)
	_act_summary_btn.add_theme_font_size_override("font_size", 4)
	_act_summary_btn.pressed.connect(_on_context_menu_button_pressed)
	act_row.add_child(_act_summary_btn)

	# 6. Bottom Status & Hotkey Bar (y: 217..230)
	_status_lbl = Label.new()
	_status_lbl.position = Vector2(14.0, 217.0)
	_status_lbl.size = Vector2(356.0, 13.0)
	_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_status_lbl, 5, Color("#F2CA78"))
	_root_ctrl.add_child(_status_lbl)

	# 7. Floating Pixel-Art Pokemon Hand Cursor & Held-Sprite Layer (always above Party & Box!)
	_hand_cursor = _PokemonHandCursor.new()
	_hand_cursor.name = "PokemonHandCursorOverlay"
	_hand_cursor.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hand_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand_cursor.z_index = 20
	_root_ctrl.add_child(_hand_cursor)


# ==============================================================================
# POKEMON SLOT ACCESS, PICK-UP, DROP, DRAG, MULTI-SELECT & ACTION HANDLERS
# ==============================================================================

func _get_member_at(zone: String, idx: int) -> Dictionary:
	if zone == "party":
		if idx >= 0 and idx < GameState.party.size():
			return GameState.party[idx]
	elif zone == "box":
		return GameState.get_pc_slot_creature(current_box_page, idx)
	return {}


func _is_slot_held_source(zone: String, idx: int) -> bool:
	if bool(_held_single.get("active", false)):
		if zone == "party" and str(_held_single.get("zone", "")) == "party":
			return int(_held_single.get("party_idx", -1)) == idx
		if zone == "box" and str(_held_single.get("zone", "")) == "box":
			return int(_held_single.get("box", -1)) == current_box_page and int(_held_single.get("slot", -1)) == idx
	if zone == "box" and not _multi_held_items.is_empty():
		for item in _multi_held_items:
			if int(item["from_box"]) == current_box_page and int(item["from_slot"]) == idx:
				return true
	return false


func _get_multi_preview_rect() -> Rect2i:
	if _multi_anchor.x < 0 or _sel_zone != "box":
		return Rect2i(-1, -1, 0, 0)
	var cur_col := posmod(_sel_index, BOX_COLS)
	var cur_row := int(floor(float(_sel_index) / float(BOX_COLS)))
	var min_x := mini(_multi_anchor.x, cur_col)
	var max_x := maxi(_multi_anchor.x, cur_col)
	var min_y := mini(_multi_anchor.y, cur_row)
	var max_y := maxi(_multi_anchor.y, cur_row)
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


func pickup_creature_at(zone: String, idx: int) -> bool:
	var mon := _get_member_at(zone, idx)
	if mon.is_empty():
		return false
	_multi_anchor = Vector2i(-1, -1)
	_multi_held_items.clear()
	_held_single = {
		"active": true,
		"zone": zone,
		"box": current_box_page if zone == "box" else -1,
		"slot": idx if zone == "box" else -1,
		"party_idx": idx if zone == "party" else -1,
		"mon": mon.duplicate(true),
	}
	_swap_arm_zone = zone
	_swap_arm_index = idx
	_selected_party_swap_index = idx if zone == "party" else -1
	if AudioManager != null:
		AudioManager.play_sfx("ui_select", 0.04, -3.0)
	_refresh_all()
	return true


func drop_held_at(target_zone: String, target_idx: int) -> bool:
	if not _multi_held_items.is_empty():
		return _drop_multi_at(target_zone, target_idx)
	if not bool(_held_single.get("active", false)):
		return false

	var src_zone := str(_held_single.get("zone", ""))
	var src_box := int(_held_single.get("box", -1))
	var src_slot := int(_held_single.get("slot", -1))
	var src_party := int(_held_single.get("party_idx", -1))
	var ok := false

	if src_zone == "box" and target_zone == "box":
		if src_box == current_box_page and src_slot == target_idx:
			_cancel_held()
			_refresh_all()
			return true
		ok = GameState.move_pc_slot(src_box, src_slot, current_box_page, target_idx, true)
	elif src_zone == "party" and target_zone == "party":
		if src_party == target_idx:
			_cancel_held()
			_refresh_all()
			return true
		ok = GameState.move_party_slot(src_party, target_idx, true)
	elif src_zone == "party" and target_zone == "box":
		ok = GameState.deposit_party_to_pc_slot(src_party, current_box_page, target_idx, true)
		if not ok:
			_flash_status("Cannot deposit your last battle-ready creature!")
	elif src_zone == "box" and target_zone == "party":
		if target_idx < GameState.party.size():
			ok = GameState.withdraw_pc_slot_to_party(src_box, src_slot, target_idx, true)
		else:
			ok = GameState.withdraw_pc_slot_to_party(src_box, src_slot, -1, true)
		if not ok:
			_flash_status("Party is full or swap is blocked (must keep a non-Egg)!")

	if ok:
		_cancel_held()
		_sel_zone = target_zone
		_sel_index = mini(target_idx, maxi(0, GameState.party.size() - 1)) if target_zone == "party" else target_idx
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
	else:
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, -3.0)
	_refresh_all()
	return ok


func _drop_multi_at(target_zone: String, target_idx: int) -> bool:
	if target_zone != "box":
		_flash_status("Multi-select groups can only be placed into PC Box slots!")
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, -3.0)
		return false
	var dst_col := posmod(target_idx, BOX_COLS)
	var dst_row := int(floor(float(target_idx) / float(BOX_COLS)))
	var src_keys: Dictionary = {}
	for it in _multi_held_items:
		src_keys[int(it["from_box"]) * SLOTS_PER_BOX + int(it["from_slot"])] = true

	var planned: Array[Dictionary] = []
	for it in _multi_held_items:
		var tc := dst_col + int(it["rel_col"])
		var tr := dst_row + int(it["rel_row"])
		if tc < 0 or tc >= BOX_COLS or tr < 0 or tr >= BOX_ROWS:
			_flash_status("Group doesn't fit inside the 6x5 Box boundary!")
			if AudioManager != null:
				AudioManager.play_sfx("ui_cancel", 0.0, -3.0)
			return false
		var t_slot := tr * BOX_COLS + tc
		var t_key := current_box_page * SLOTS_PER_BOX + t_slot
		if not src_keys.has(t_key) and GameState.get_pc_slot_storage_index(current_box_page, t_slot) >= 0:
			_flash_status("Target area has an occupied slot! Choose open slots.")
			if AudioManager != null:
				AudioManager.play_sfx("ui_cancel", 0.0, -3.0)
			return false
		planned.append({ "from_box": int(it["from_box"]), "from_slot": int(it["from_slot"]), "to_slot": t_slot })

	# Resolve storage indices first so moves never collide with one another
	var resolved_indices: Array[int] = []
	for p in planned:
		resolved_indices.append(GameState.get_pc_slot_storage_index(int(p["from_box"]), int(p["from_slot"])))
	for i in range(planned.size()):
		var si := resolved_indices[i]
		if si >= 0 and si < GameState.storage_box.size():
			GameState.storage_box[si]["pc_box"] = current_box_page
			GameState.storage_box[si]["pc_slot"] = int(planned[i]["to_slot"])
	GameState.storage_box_changed.emit()
	GameState.save_game()
	_cancel_held()
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.03, -2.0)
	_flash_status("Moved %d creature(s) to %s!" % [planned.size(), GameState.get_pc_box_name(current_box_page)])
	_refresh_all()
	return true


func _activate_current_slot() -> void:
	if is_holding_creature():
		drop_held_at(_sel_zone, _sel_index)
		return

	if _pc_action_mode == "withdraw" and _sel_zone == "box":
		var mon := _get_member_at("box", _sel_index)
		if not mon.is_empty():
			if GameState.party.size() >= GameState.MAX_PARTY_SIZE:
				_flash_status("Your Party is full (6/6)! Switch to MOVE to swap.")
				if AudioManager != null:
					AudioManager.play_sfx("ui_cancel", 0.0, -3.0)
			elif GameState.withdraw_pc_slot_to_party(current_box_page, _sel_index, -1, true):
				if AudioManager != null:
					AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
				_flash_status("Withdrew %s to your Party!" % str(mon.get("display_name", "creature")))
				_refresh_all()
		return

	if _pc_action_mode == "deposit" and _sel_zone == "party":
		var mon := _get_member_at("party", _sel_index)
		if not mon.is_empty():
			var free_s := GameState.find_first_empty_pc_slot(current_box_page)
			if GameState.deposit_party_to_pc_slot(_sel_index, int(free_s["box"]), int(free_s["slot"]), true):
				if AudioManager != null:
					AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
				_sel_index = clampi(_sel_index, 0, maxi(0, GameState.party.size() - 1))
				_flash_status("Deposited %s into %s!" % [str(mon.get("display_name", "creature")), GameState.get_pc_box_name(int(free_s["box"]))])
				_refresh_all()
			else:
				_flash_status("You must keep at least 1 battle-ready creature in your Party!")
				if AudioManager != null:
					AudioManager.play_sfx("ui_cancel", 0.0, -3.0)
		return

	if hand_mode == HandMode.MULTI and _sel_zone == "box":
		var cur_col := posmod(_sel_index, BOX_COLS)
		var cur_row := int(floor(float(_sel_index) / float(BOX_COLS)))
		if _multi_anchor.x < 0:
			_multi_anchor = Vector2i(cur_col, cur_row)
			if AudioManager != null:
				AudioManager.play_sfx("ui_cursor", 0.05, -4.0)
			_refresh_all()
		else:
			var rect := _get_multi_preview_rect()
			_multi_held_items.clear()
			for r in range(rect.position.y, rect.position.y + rect.size.y):
				for c in range(rect.position.x, rect.position.x + rect.size.x):
					var sl := r * BOX_COLS + c
					var m := GameState.get_pc_slot_creature(current_box_page, sl)
					if not m.is_empty():
						_multi_held_items.append({
							"rel_col": c - rect.position.x,
							"rel_row": r - rect.position.y,
							"from_box": current_box_page,
							"from_slot": sl,
							"mon": m.duplicate(true),
						})
			_multi_anchor = Vector2i(-1, -1)
			if _multi_held_items.is_empty():
				_flash_status("No creatures inside selection box.")
			else:
				if AudioManager != null:
					AudioManager.play_sfx("ui_select", 0.05, -3.0)
				_flash_status("Picked up %d creature(s)! Navigate or change Boxes to drop." % _multi_held_items.size())
			_refresh_all()
		return

	var mon := _get_member_at(_sel_zone, _sel_index)
	if mon.is_empty():
		return
	if hand_mode == HandMode.MENU:
		open_creature_action_menu(_sel_zone, _sel_index)
	else:
		pickup_creature_at(_sel_zone, _sel_index)


func _on_slot_gui_input(ev: InputEvent, zone: String, idx: int) -> void:
	if is_instance_valid(_sub_overlay):
		return
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if not is_holding_creature() and hand_mode != HandMode.MULTI and not _get_member_at(zone, idx).is_empty():
				_drag_press_active = true
				_drag_started = false
				_drag_press_pos = get_viewport().get_mouse_position()
				_drag_press_zone = zone
				_drag_press_slot = idx


func _begin_drag_pickup(zone: String, idx: int) -> void:
	_sel_zone = zone
	_sel_index = idx
	pickup_creature_at(zone, idx)


func _finish_mouse_drop(global_mouse_pos: Vector2) -> void:
	if is_instance_valid(_prev_box_btn) and _prev_box_btn.get_global_rect().has_point(global_mouse_pos):
		_change_box_page(-1)
		return
	if is_instance_valid(_next_box_btn) and _next_box_btn.get_global_rect().has_point(global_mouse_pos):
		_change_box_page(1)
		return
	for pi in range(_party_slot_btns.size()):
		var pb := _party_slot_btns[pi]
		if is_instance_valid(pb) and pb.get_global_rect().has_point(global_mouse_pos):
			drop_held_at("party", pi)
			return
	for bi in range(_box_cell_btns.size()):
		var bb := _box_cell_btns[bi]
		if is_instance_valid(bb) and bb.get_global_rect().has_point(global_mouse_pos):
			drop_held_at("box", bi)
			return
	# Dropped outside any valid slot -> cleanly return creature to its original slot!
	_cancel_held()
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.0, -4.0)
	_refresh_all()


func _on_slot_clicked(zone: String, idx: int) -> void:
	if _drag_started:
		return
	_sel_zone = zone
	_sel_index = idx
	_using_mouse_cursor = false
	if is_holding_creature():
		drop_held_at(zone, idx)
		return
	if _pc_action_mode == "withdraw" or _pc_action_mode == "deposit" or hand_mode == HandMode.MULTI:
		_activate_current_slot()
		return
	var mon := _get_member_at(zone, idx)
	if mon.is_empty():
		if AudioManager != null:
			AudioManager.play_sfx("ui_cursor", 0.02, -5.0)
		_refresh_all()
		return
	if hand_mode == HandMode.MENU:
		_refresh_all()
		open_creature_action_menu(zone, idx)
	else:
		pickup_creature_at(zone, idx)


func _on_primary_action_pressed() -> void:
	if is_holding_creature():
		drop_held_at(_sel_zone, _sel_index)
		return
	var mon := _get_member_at(_sel_zone, _sel_index)
	if mon.is_empty():
		return
	if _sel_zone == "party":
		var free_s := GameState.find_first_empty_pc_slot(current_box_page)
		if GameState.deposit_party_to_pc_slot(_sel_index, int(free_s["box"]), int(free_s["slot"]), true):
			if AudioManager != null:
				AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
			_sel_index = clampi(_sel_index, 0, maxi(0, GameState.party.size() - 1))
			_flash_status("Deposited %s into %s!" % [str(mon.get("display_name", "creature")), GameState.get_pc_box_name(int(free_s["box"]))])
		else:
			_flash_status("You must keep at least 1 battle-ready creature in Party!")
	else:
		if GameState.party.size() >= GameState.MAX_PARTY_SIZE:
			_flash_status("Party is full (6/6)! Pick up & drop onto a Party slot to swap.")
			return
		if GameState.withdraw_pc_slot_to_party(current_box_page, _sel_index, -1, true):
			if AudioManager != null:
				AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
			_flash_status("Withdrew %s to your Party!" % str(mon.get("display_name", "creature")))
	_refresh_all()


func _on_swap_button_pressed() -> void:
	if is_holding_creature():
		_cancel_held()
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, -4.0)
		_refresh_all()
		return
	pickup_creature_at(_sel_zone, _sel_index)


func _on_context_menu_button_pressed() -> void:
	var mon := _get_member_at(_sel_zone, _sel_index)
	if mon.is_empty():
		return
	open_creature_action_menu(_sel_zone, _sel_index)


var _active_summary_popup: CreatureSummaryPopup = null


func _on_summary_pressed() -> void:
	if is_instance_valid(_active_summary_popup):
		return
	var mon := _get_member_at(_sel_zone, _sel_index)
	if mon.is_empty():
		return
	var pop := CreatureSummaryPopup.new()
	pop.overlay_layer_override = 88
	if _sel_zone == "box":
		var si := GameState.get_pc_slot_storage_index(current_box_page, _sel_index)
		if si < 0:
			pop.queue_free()
			return
		pop.setup(si, pixel_font, true, false)
	else:
		pop.setup(_sel_index, pixel_font, false, false)
	_active_summary_popup = pop
	pop.tree_exited.connect(func() -> void:
		if _active_summary_popup == pop:
			_active_summary_popup = null
		_refresh_all()
	, CONNECT_ONE_SHOT)
	add_child(pop)


# ==============================================================================
# AUTHENTIC POKEMON SUB-MENUS (ACTION MENU, BOX OPTIONS, JUMP GRID, WALLPAPER, RENAME, MARKINGS, RELEASE)
# ==============================================================================

func _close_sub_overlay() -> void:
	if is_instance_valid(_sub_overlay):
		_sub_overlay.queue_free()
		_sub_overlay = null
	_sub_kind = ""
	_sub_buttons.clear()
	_sub_cursor = 0


func _move_sub_cursor(delta: int) -> void:
	if _sub_buttons.is_empty():
		return
	_sub_cursor = posmod(_sub_cursor + delta, _sub_buttons.size())
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -5.0)
	_highlight_sub_buttons()


func _highlight_sub_buttons() -> void:
	for i in range(_sub_buttons.size()):
		var b := _sub_buttons[i]
		if not is_instance_valid(b):
			continue
		var sel := (i == _sub_cursor)
		var stem := "plaque_amber_selected" if sel else "plaque_slate_row"
		if bool(b.get_meta("is_danger", false)) and sel:
			stem = "btn_crimson_bronze_focus"
		elif bool(b.get_meta("is_danger", false)):
			stem = "btn_crimson_bronze"
		b.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox(stem, 6.0, 2.0, 6.0, 2.0))


func _create_sub_backdrop(kind: String, dim_alpha: float = 0.45) -> Control:
	_close_sub_overlay()
	_sub_kind = kind
	_sub_overlay = Control.new()
	_sub_overlay.name = "PCSubOverlay_%s" % kind
	_sub_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sub_overlay.z_index = 40
	MesozoicUIStyle.apply_theme(_sub_overlay)
	_root_ctrl.add_child(_sub_overlay)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.03, 0.06, dim_alpha)
	bg.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_close_sub_overlay()
	)
	_sub_overlay.add_child(bg)
	return _sub_overlay


func _add_sub_row_btn(parent: Container, txt: String, cb: Callable, is_danger: bool = false, min_w: float = 104.0) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(min_w, 16.0)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.set_meta("is_danger", is_danger)
	if pixel_font != null:
		b.add_theme_font_override("font", pixel_font)
	b.add_theme_font_size_override("font_size", 5)
	b.add_theme_color_override("font_color", Color("#FFF8EA"))
	var stem := "btn_crimson_bronze" if is_danger else "plaque_slate_row"
	var h_stem := "btn_crimson_bronze_focus" if is_danger else "plaque_amber_selected"
	b.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox(stem, 6.0, 2.0, 6.0, 2.0))
	b.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox(h_stem, 6.0, 2.0, 6.0, 2.0))
	b.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox(h_stem, 6.0, 2.0, 6.0, 2.0))
	b.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox(h_stem, 6.0, 2.0, 6.0, 2.0))
	var cap_idx := _sub_buttons.size()
	b.mouse_entered.connect(func() -> void:
		_sub_cursor = cap_idx
		_highlight_sub_buttons()
	)
	b.pressed.connect(cb)
	parent.add_child(b)
	_sub_buttons.append(b)
	return b


func open_creature_action_menu(zone: String, idx: int) -> void:
	var mon := _get_member_at(zone, idx)
	if mon.is_empty():
		return
	var host := _create_sub_backdrop("creature_menu", 0.42)
	var card := PanelContainer.new()
	card.name = "PokemonActionMenuCard"
	card.position = Vector2(126.0, 44.0)
	card.size = Vector2(118.0, 146.0)
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9.0, 7.0, 9.0, 7.0))
	host.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	card.add_child(vb)

	var nm := str(mon.get("display_name", str(mon.get("species_id", "???")).capitalize())).to_upper().left(13)
	var hdr := Label.new()
	hdr.text = nm
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(hdr, 6, Color("#FFE47C"))
	vb.add_child(hdr)

	var cap_z := zone
	var cap_i := idx
	var cap_b := current_box_page
	var has_held := not str(mon.get("held_item", "")).strip_edges().is_empty()

	_add_sub_row_btn(vb, "MOVE", func() -> void:
		_close_sub_overlay()
		pickup_creature_at(cap_z, cap_i)
	)
	if cap_z == "box":
		_add_sub_row_btn(vb, "WITHDRAW TO PARTY", func() -> void:
			_close_sub_overlay()
			_sel_zone = cap_z
			_sel_index = cap_i
			_on_primary_action_pressed()
		)
	else:
		_add_sub_row_btn(vb, "DEPOSIT TO BOX", func() -> void:
			_close_sub_overlay()
			_sel_zone = cap_z
			_sel_index = cap_i
			_on_primary_action_pressed()
		)
	_add_sub_row_btn(vb, "SUMMARY", func() -> void:
		_close_sub_overlay()
		_sel_zone = cap_z
		_sel_index = cap_i
		_on_summary_pressed()
	)
	_add_sub_row_btn(vb, "TAKE ITEM" if has_held else "GIVE ITEM", func() -> void:
		if has_held:
			var res := GameState.take_creature_held_item(cap_z, cap_i if cap_z == "party" else cap_b, -1 if cap_z == "party" else cap_i, true)
			_close_sub_overlay()
			if bool(res.get("ok", false)):
				if AudioManager != null:
					AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
				_flash_status("Took %s -> stored in Bag!" % str(res.get("item_id", "")).replace("_", " ").capitalize())
			_refresh_all()
		else:
			open_give_item_modal(cap_z, cap_b, cap_i)
	)
	_add_sub_row_btn(vb, "MARKINGS", func() -> void:
		open_markings_modal(cap_z, cap_b, cap_i)
	)
	_add_sub_row_btn(vb, "RELEASE", func() -> void:
		open_release_confirm_modal(cap_z, cap_b, cap_i)
	, true)
	_add_sub_row_btn(vb, "CANCEL", _close_sub_overlay)
	_sub_cursor = 0
	_highlight_sub_buttons()


func open_give_item_modal(zone: String, box_idx: int, slot_or_party: int) -> void:
	var target_mon: Dictionary = GameState.party[slot_or_party] if (zone == "party" and slot_or_party >= 0 and slot_or_party < GameState.party.size()) else GameState.get_pc_slot_creature(box_idx, slot_or_party)
	if bool(target_mon.get("is_egg", false)):
		_close_sub_overlay()
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -4.0)
		_flash_status("Fossil Eggs cannot hold items!")
		return
	var host := _create_sub_backdrop("give_item", 0.55)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(cc)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(210.0, 146.0)
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = "GIVE HELD ITEM / RELIC"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(hdr, 6, Color("#FFE47C"))
	vb.add_child(hdr)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(sc)
	vb.add_child(sc)

	var sc_pad := MarginContainer.new()
	sc_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc_pad.add_theme_constant_override("margin_right", 4)
	sc.add_child(sc_pad)

	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 2)
	sc_pad.add_child(list_vb)

	var equippable: Array[String] = []
	for raw_k in GameState.bag.keys():
		var k := str(raw_k).strip_edges().to_lower()
		if int(GameState.bag.get(k, 0)) <= 0:
			continue
		if RelicManager.has_relic_def(k) or GameState.HELD_RELIC_CATALOG.has(k) or GameState.is_berry_item(k):
			equippable.append(k)
	equippable.sort()

	if equippable.is_empty():
		var emp := Label.new()
		emp.text = "No equippable relics or berries in Bag."
		emp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_label(emp, 5, Color("#B8B0A0"))
		list_vb.add_child(emp)
	else:
		for cap_iid in equippable:
			var cnt: int = int(GameState.bag.get(cap_iid, 0))
			var pretty: String = cap_iid.replace("_", " ").capitalize()
			_add_sub_row_btn(list_vb, "%s  (x%d)" % [pretty, cnt], func() -> void:
				var res := GameState.give_creature_held_item(cap_iid, zone, slot_or_party if zone == "party" else box_idx, -1 if zone == "party" else slot_or_party, true)
				_close_sub_overlay()
				if bool(res.get("ok", false)):
					if AudioManager != null:
						AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
					_flash_status("Gave %s!" % pretty)
				elif str(res.get("reason", "")) == "is_egg":
					_flash_status("Fossil Eggs cannot hold items!")
				_refresh_all()
			, false, 160.0)

	_add_sub_row_btn(vb, "CANCEL", _close_sub_overlay)
	_sub_cursor = 0
	_highlight_sub_buttons()


func open_markings_modal(zone: String, box_idx: int, slot_or_party: int) -> void:
	var mon := GameState.party[slot_or_party] if (zone == "party" and slot_or_party < GameState.party.size()) else GameState.get_pc_slot_creature(box_idx, slot_or_party)
	if mon.is_empty():
		return
	var host := _create_sub_backdrop("markings", 0.55)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(cc)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(214.0, 92.0)
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = "MARKINGS — %s" % str(mon.get("display_name", "CREATURE")).to_upper().left(12)
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(hdr, 6, Color("#FFE47C"))
	vb.add_child(hdr)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	vb.add_child(row)

	var mask_state := { "mask": int(mon.get("pc_markings", 0)) & 63 }
	var glyph_btns: Array[Button] = []
	for mi in range(6):
		var cap_m := mi
		var gb := Button.new()
		gb.text = ""
		gb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gb.custom_minimum_size = Vector2(24.0, 22.0)
		gb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var is_on := (int(mask_state["mask"]) & (1 << mi)) != 0
		gb.icon = _get_marking_icon_tex(mi, is_on)
		gb.pressed.connect(func() -> void:
			mask_state["mask"] = int(mask_state["mask"]) ^ (1 << cap_m)
			if AudioManager != null:
				AudioManager.play_sfx("ui_cursor", 0.04, -4.0)
			for gi in range(6):
				var on := (int(mask_state["mask"]) & (1 << gi)) != 0
				glyph_btns[gi].icon = _get_marking_icon_tex(gi, on)
				glyph_btns[gi].add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if on else "recessed_slate_pill", 4.0, 2.0, 4.0, 2.0))
		)
		gb.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if is_on else "recessed_slate_pill", 4.0, 2.0, 4.0, 2.0))
		gb.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 4.0, 2.0, 4.0, 2.0))
		gb.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 4.0, 2.0, 4.0, 2.0))
		row.add_child(gb)
		glyph_btns.append(gb)
		_sub_buttons.append(gb)

	var btn_bar := HBoxContainer.new()
	btn_bar.add_theme_constant_override("separation", 6)
	vb.add_child(btn_bar)
	_add_sub_row_btn(btn_bar, "CONFIRM", func() -> void:
		GameState.set_creature_markings(zone, slot_or_party if zone == "party" else box_idx, -1 if zone == "party" else slot_or_party, int(mask_state["mask"]), true)
		_close_sub_overlay()
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
		_refresh_all()
	, false, 72.0)
	_add_sub_row_btn(btn_bar, "CANCEL", _close_sub_overlay, false, 72.0)
	_sub_cursor = 0
	_highlight_sub_buttons()


func open_release_confirm_modal(zone: String, box_idx: int, slot_or_party: int) -> void:
	var mon := GameState.party[slot_or_party] if (zone == "party" and slot_or_party < GameState.party.size()) else GameState.get_pc_slot_creature(box_idx, slot_or_party)
	if mon.is_empty():
		return
	var nm := str(mon.get("display_name", str(mon.get("species_id", "Creature")).capitalize())).to_upper()
	var host := _create_sub_backdrop("release_confirm", 0.62)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(cc)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(234.0, 98.0)
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 11.0, 9.0, 11.0, 9.0))
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = "RELEASE %s?" % nm
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(hdr, 6, Color("#FF9484"))
	vb.add_child(hdr)

	var body := Label.new()
	body.text = "Are you sure you want to release %s into the wild? It will be gone forever! (Any held item is returned to your Bag.)" % nm
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(body, 5, Color("#F6EFE2"))
	vb.add_child(body)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	vb.add_child(row)

	_add_sub_row_btn(row, "KEEP", _close_sub_overlay, false, 84.0)
	_add_sub_row_btn(row, "RELEASE", func() -> void:
		var res := GameState.release_party_creature(slot_or_party, true) if zone == "party" else GameState.release_pc_creature(box_idx, slot_or_party, true)
		_close_sub_overlay()
		if bool(res.get("ok", false)):
			if AudioManager != null:
				AudioManager.play_sfx("ui_cancel", -0.05, -2.0)
			if zone == "party":
				_sel_index = clampi(_sel_index, 0, maxi(0, GameState.party.size() - 1))
			_flash_status("Bye-bye, %s! Take care!" % str(res.get("name", nm)))
		else:
			_flash_status("Cannot release your last battle-ready creature!")
		_refresh_all()
	, true, 84.0)
	_sub_cursor = 0
	_highlight_sub_buttons()


func open_box_options_menu() -> void:
	var host := _create_sub_backdrop("box_options", 0.45)
	var card := PanelContainer.new()
	card.name = "PokemonBoxOptionsCard"
	card.position = Vector2(64.0, 56.0)
	card.size = Vector2(130.0, 114.0)
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9.0, 7.0, 9.0, 7.0))
	host.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = GameState.get_pc_box_name(current_box_page).to_upper()
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(hdr, 6, Color("#FFE47C"))
	vb.add_child(hdr)

	_add_sub_row_btn(vb, "JUMP TO BOX (1-16)", open_box_jump_modal)
	_add_sub_row_btn(vb, "WALLPAPER", open_wallpaper_picker_modal)
	_add_sub_row_btn(vb, "RENAME BOX", open_rename_box_modal)
	_add_sub_row_btn(vb, "SORT BOX", open_sort_box_modal)
	_add_sub_row_btn(vb, "CANCEL", _close_sub_overlay)
	_sub_cursor = 0
	_highlight_sub_buttons()


func open_box_jump_modal() -> void:
	var host := _create_sub_backdrop("box_jump", 0.58)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(cc)

	var card := PanelContainer.new()
	card.name = "PokemonBoxJumpOverview"
	card.custom_minimum_size = Vector2(328.0, 178.0)
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = "JUMP TO BOX — 16 STORAGE BOXES (%d / %d TOTAL)" % [GameState.storage_box.size(), GameState.PC_BOX_COUNT * SLOTS_PER_BOX]
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(hdr, 6, Color("#FFE47C"))
	vb.add_child(hdr)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	vb.add_child(grid)

	for bi in range(GameState.PC_BOX_COUNT):
		var cap_b := bi
		var bname := GameState.get_pc_box_name(bi)
		var bcnt := GameState.get_pc_box_count(bi)
		var bwp_idx: int = GameState.get_pc_box_wallpaper(bi)
		var b := Button.new()
		b.name = "BoxJumpCell_%d" % bi
		b.text = ""
		b.custom_minimum_size = Vector2(72.0, 30.0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var stem := "plaque_amber_selected" if bi == current_box_page else "plaque_slate_row"
		b.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox(stem, 4.0, 2.0, 4.0, 2.0))
		b.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 4.0, 2.0, 4.0, 2.0))
		b.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 4.0, 2.0, 4.0, 2.0))
		var bvb := VBoxContainer.new()
		bvb.set_anchors_preset(Control.PRESET_FULL_RECT)
		bvb.offset_left = 4.0
		bvb.offset_right = -4.0
		bvb.offset_top = 3.0
		bvb.offset_bottom = -3.0
		bvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bvb.add_theme_constant_override("separation", 1)
		b.add_child(bvb)

		var thumb := TextureRect.new()
		thumb.texture = get_wallpaper_texture(bwp_idx)
		thumb.custom_minimum_size = Vector2(0.0, 7.0)
		thumb.clip_contents = true
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		thumb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bvb.add_child(thumb)

		var nl := Label.new()
		nl.text = bname.left(10)
		nl.clip_text = true
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(nl, 5, Color("#FFF6E0"))
		bvb.add_child(nl)

		var cl := Label.new()
		cl.text = "%d / %d" % [bcnt, SLOTS_PER_BOX]
		cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(cl, 4, Color("#7BFFAE") if bcnt > 0 else Color("#8E96A4"))
		bvb.add_child(cl)

		var cap_idx := _sub_buttons.size()
		b.mouse_entered.connect(func() -> void:
			_sub_cursor = cap_idx
			_highlight_sub_buttons()
		)
		b.pressed.connect(func() -> void:
			_close_sub_overlay()
			jump_to_box(cap_b)
		)
		grid.add_child(b)
		_sub_buttons.append(b)

	var ftr := Label.new()
	ftr.text = "CLICK OR [WASD + E] TO JUMP (WORKS WHILE CARRYING A CREATURE!)   [ESC] BACK"
	ftr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(ftr, 4, Color("#D6C6A4"))
	vb.add_child(ftr)

	_sub_cursor = clampi(current_box_page, 0, _sub_buttons.size() - 1)
	_highlight_sub_buttons()


func open_wallpaper_picker_modal() -> void:
	var host := _create_sub_backdrop("wallpaper", 0.56)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(cc)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(276.0, 146.0)
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = "WALLPAPER — %s" % GameState.get_pc_box_name(current_box_page).to_upper()
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(hdr, 6, Color("#FFE47C"))
	vb.add_child(hdr)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	vb.add_child(grid)

	for wi in range(WALLPAPERS.size()):
		var cap_w := wi
		var wp: Dictionary = WALLPAPERS[wi]
		var wbtn := _add_sub_row_btn(grid, "  " + str(wp["name"]), func() -> void:
			set_wallpaper_index(cap_w)
			GameState.set_pc_box_wallpaper(current_box_page, cap_w, true)
			_close_sub_overlay()
			if AudioManager != null:
				AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
			_flash_status("Wallpaper set to %s!" % str(wp["name"]))
		, false, 122.0)
		wbtn.custom_minimum_size = Vector2(122.0, 22.0)
		wbtn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var preview_tr := TextureRect.new()
		preview_tr.name = "WallpaperSwatch_%d" % wi
		preview_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		preview_tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		preview_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview_tr.clip_contents = true
		preview_tr.position = Vector2(4.0, 3.0)
		preview_tr.size = Vector2(26.0, 16.0)
		preview_tr.custom_minimum_size = Vector2(26.0, 16.0)
		preview_tr.texture = get_wallpaper_texture(wi)
		wbtn.add_child(preview_tr)

	_add_sub_row_btn(vb, "CANCEL", _close_sub_overlay)
	_sub_cursor = clampi(wallpaper_index, 0, WALLPAPERS.size() - 1)
	_highlight_sub_buttons()


func open_rename_box_modal() -> void:
	var host := _create_sub_backdrop("rename", 0.62)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(cc)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(246.0, 122.0)
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = "RENAME BOX %d" % (current_box_page + 1)
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(hdr, 6, Color("#FFE47C"))
	vb.add_child(hdr)

	var le := LineEdit.new()
	le.name = "RenameBoxLineEdit"
	le.text = GameState.get_pc_box_name(current_box_page)
	le.max_length = 14
	le.select_all_on_focus = true
	if pixel_font != null:
		le.add_theme_font_override("font", pixel_font)
	le.add_theme_font_size_override("font_size", 6)
	le.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 3.0, 6.0, 3.0))
	le.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 3.0, 6.0, 3.0))
	vb.add_child(le)

	var commit_rename := func(txt: String) -> void:
		var clean := GameState.rename_pc_box(current_box_page, txt, true)
		_close_sub_overlay()
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
		_flash_status("Renamed box to '%s'!" % clean)
		_refresh_all()

	le.text_submitted.connect(commit_rename)

	# 1-Click Preset Box Name Chips
	var chips := HBoxContainer.new()
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("separation", 3)
	vb.add_child(chips)
	for preset in ["TEAM", "SHINIES", "LEGENDS", "FUSIONS", "EGGS"]:
		var cap_p: String = preset
		var cb := _make_btn(preset, Color(0.14, 0.16, 0.22), Color("#C89B4B"), 38.0)
		cb.pressed.connect(func() -> void: le.text = cap_p)
		chips.add_child(cb)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	vb.add_child(bar)
	_add_sub_row_btn(bar, "SAVE NAME", func() -> void: commit_rename.call(le.text), false, 88.0)
	_add_sub_row_btn(bar, "CANCEL", _close_sub_overlay, false, 72.0)
	le.call_deferred("grab_focus")


func open_sort_box_modal() -> void:
	var host := _create_sub_backdrop("sort_box", 0.52)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(cc)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(180.0, 120.0)
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = "SORT %s" % GameState.get_pc_box_name(current_box_page).to_upper()
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(hdr, 6, Color("#FFE47C"))
	vb.add_child(hdr)

	for spec in [
		["dex", "BY PALEODEX #"],
		["level", "BY LEVEL (HIGHEST)"],
		["shiny", "SHINIES FIRST"],
		["name", "BY NAME (A-Z)"],
	]:
		var cap_k: String = spec[0]
		var cap_lbl: String = spec[1]
		_add_sub_row_btn(vb, cap_lbl, func() -> void:
			GameState.sort_pc_box(current_box_page, cap_k, true)
			_close_sub_overlay()
			if AudioManager != null:
				AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
			_flash_status("Sorted %s (%s)!" % [GameState.get_pc_box_name(current_box_page), cap_lbl])
			_refresh_all()
		)
	_add_sub_row_btn(vb, "CANCEL", _close_sub_overlay)
	_sub_cursor = 0
	_highlight_sub_buttons()


# ==============================================================================
# REFRESH VISUALS (PARTY STRIP, OPEN SCENIC BOX GRID, INSPECTOR, HAND CURSOR)
# ==============================================================================

func _refresh_all() -> void:
	if GameState != null:
		GameState.ensure_pc_box_layout()
		current_box_page = clampi(current_box_page, 0, get_total_box_pages() - 1)
		wallpaper_index = GameState.get_pc_box_wallpaper(current_box_page)
	if _selected_party_swap_index >= GameState.party.size():
		_selected_party_swap_index = -1
	_rendered_tile_levels.clear()

	var wp := get_active_wallpaper()
	if is_instance_valid(_wallpaper_canvas):
		_wallpaper_canvas.wallpaper = wp
		_wallpaper_canvas.wallpaper_tex = get_wallpaper_texture(wallpaper_index)
		_wallpaper_canvas.queue_redraw()

	if is_instance_valid(_box_title_lbl):
		var bname := GameState.get_pc_box_name(current_box_page) if GameState != null else ("BOX %d" % (current_box_page + 1))
		var bcnt := GameState.get_pc_box_count(current_box_page) if GameState != null else 0
		_box_title_lbl.text = "%s · %s (%d/%d)" % [bname.to_upper(), str(wp["name"]).left(18), bcnt, SLOTS_PER_BOX]

	if is_instance_valid(_mode_btn):
		_mode_btn.icon = _get_mode_gem_tex(int(hand_mode))
		match hand_mode:
			HandMode.MENU:
				_mode_btn.text = "MENU [TAB]"
				_mode_btn.add_theme_color_override("font_color", Color("#FF9E94"))
			HandMode.MULTI:
				_mode_btn.text = "MULTI [TAB]"
				_mode_btn.add_theme_color_override("font_color", Color("#8CF0B8"))
			_:
				_mode_btn.text = "QUICK [TAB]"
				_mode_btn.add_theme_color_override("font_color", Color("#7CE8FF"))

	_refresh_party_strip()
	_refresh_matrix_grid(wp)
	_refresh_quick_inspect()
	_refresh_status_hint()
	_sync_hand_cursor_visual()


func _refresh_party_strip() -> void:
	if not is_instance_valid(_party_row):
		return
	for ch in _party_row.get_children():
		_party_row.remove_child(ch)
		ch.queue_free()
	_party_slot_btns.clear()

	if is_instance_valid(_party_hdr_lbl):
		if bool(_held_single.get("active", false)):
			var hmon: Dictionary = _held_single.get("mon", {}) as Dictionary
			_party_hdr_lbl.text = "HOLDING: %s  —  DROP ON ANY PARTY OR BOX SLOT!" % str(hmon.get("display_name", "CREATURE")).to_upper().left(12)
			_party_hdr_lbl.add_theme_color_override("font_color", Color("#7CE8FF"))
		elif not _multi_held_items.is_empty():
			_party_hdr_lbl.text = "HOLDING %d CREATURE(S)  —  PICK OPEN BOX SLOTS!" % _multi_held_items.size()
			_party_hdr_lbl.add_theme_color_override("font_color", Color("#8CF0B8"))
		else:
			_party_hdr_lbl.text = "ACTIVE PARTY (%d/%d)  ·  DRAG OR [E] TO MOVE" % [GameState.party.size(), GameState.MAX_PARTY_SIZE]
			_party_hdr_lbl.add_theme_color_override("font_color", Color("#FFD278"))

	for i in range(GameState.MAX_PARTY_SIZE):
		var has_mon := i < GameState.party.size()
		var is_sel := (_sel_zone == "party" and _sel_index == i)
		var is_held_src := _is_slot_held_source("party", i)
		var border := Color("#46E2FF") if is_held_src else (Color("#FFE28A") if is_sel else (Color("#C89B4B") if i == 0 else Color(0.50, 0.42, 0.27, 0.78)))
		var bg := Color(0.18, 0.27, 0.31, 0.96) if is_held_src else (Color(0.32, 0.26, 0.17, 0.97) if is_sel else (Color(0.155, 0.160, 0.200, 0.93) if has_mon else Color(0.10, 0.11, 0.145, 0.88)))

		var slot_btn := Button.new()
		slot_btn.name = "PartySlot_%d" % i
		slot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		slot_btn.custom_minimum_size = Vector2(32.0, 24.0)
		slot_btn.text = ""
		slot_btn.add_theme_stylebox_override("normal", _make_sb(bg, border, 2 if (is_sel or is_held_src) else 1, 2, 1, 1))
		slot_btn.add_theme_stylebox_override("hover", _make_sb(bg.lightened(0.18), Color("#FFE28A"), 1, 2, 1, 1))
		slot_btn.add_theme_stylebox_override("focus", _make_sb(bg.lightened(0.18), Color("#FFE28A"), 2, 2, 1, 1))
		var cap_i := i
		slot_btn.gui_input.connect(func(ev: InputEvent) -> void: _on_slot_gui_input(ev, "party", cap_i))
		slot_btn.mouse_entered.connect(func() -> void:
			if not is_instance_valid(_sub_overlay):
				_sel_zone = "party"
				_sel_index = cap_i
				_refresh_quick_inspect()
		)
		slot_btn.pressed.connect(func() -> void: _on_slot_clicked("party", cap_i))
		_party_row.add_child(slot_btn)
		_party_slot_btns.append(slot_btn)

		if has_mon:
			var mon: Dictionary = GameState.party[i]
			var lv := resolve_creature_level(mon)
			_rendered_tile_levels["party:%d" % i] = lv

			if is_sel or is_held_src:
				var glow_bg := _CellSpotlightBackdrop.new()
				glow_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
				glow_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
				glow_bg.accent_color = Color("#5CE6FF") if is_held_src else Color("#FFD26A")
				slot_btn.add_child(glow_bg)

			var spr := TextureRect.new()
			spr.set_anchors_preset(Control.PRESET_FULL_RECT)
			spr.offset_left = 2.0
			spr.offset_right = -2.0
			spr.offset_top = 0.0
			spr.offset_bottom = -3.0
			spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			FusionSpriteBuilder.apply_creature_icon(spr, mon)
			if is_held_src:
				spr.modulate.a = 0.34
			slot_btn.add_child(spr)

			# Live Pokemon PC Party HP Micro-Bar
			if not bool(mon.get("is_egg", false)):
				var max_hp := maxi(1, int(mon.get("max_hp", 1)))
				var cur_hp := clampi(int(mon.get("hp", max_hp)), 0, max_hp)
				var hp_bar := _MiniSlotHpBar.new()
				hp_bar.ratio = float(cur_hp) / float(max_hp)
				hp_bar.position = Vector2(3.0, 21.0)
				hp_bar.size = Vector2(28.0, 2.0)
				hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
				slot_btn.add_child(hp_bar)

			var lv_tag := Label.new()
			lv_tag.text = "EGG" if bool(mon.get("is_egg", false)) else ("Lv.%d" % lv)
			lv_tag.position = Vector2(2.0, 12.0)
			lv_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lv_tag.set_meta("creature_level", lv)
			_style_tile_label(lv_tag, 4, Color("#FFE69A"))
			slot_btn.add_child(lv_tag)

			if not bool(mon.get("is_egg", false)) and bool(mon.get("is_shiny", false)):
				var p_star := TextureRect.new()
				p_star.name = "PartyShinySparkle"
				p_star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				p_star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				p_star.custom_minimum_size = Vector2(6.0, 6.0)
				p_star.position = Vector2(26.0, 2.0)
				p_star.size = Vector2(6.0, 6.0)
				p_star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				p_star.mouse_filter = Control.MOUSE_FILTER_IGNORE
				p_star.texture = _get_mini_shiny_sparkle_tex()
				slot_btn.add_child(p_star)

			if not str(mon.get("held_item", "")).strip_edges().is_empty():
				var h_pip := TextureRect.new()
				h_pip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				h_pip.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				h_pip.custom_minimum_size = Vector2(7.0, 7.0)
				h_pip.position = Vector2(25.0, 12.0)
				h_pip.size = Vector2(7.0, 7.0)
				h_pip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				h_pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
				h_pip.texture = _get_held_item_icon_tex()
				slot_btn.add_child(h_pip)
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
	_box_cell_btns.clear()

	var wp_acc: Color = wp.get("accent", Color("#FFB84D")) as Color
	var multi_rect := _get_multi_preview_rect()
	var empty_sb := StyleBoxEmpty.new()

	for local_i in range(SLOTS_PER_BOX):
		var mon := GameState.get_pc_slot_creature(current_box_page, local_i)
		var has_mon := not mon.is_empty()
		var is_sel := (_sel_zone == "box" and _sel_index == local_i)
		var is_held_src := _is_slot_held_source("box", local_i)
		var col := posmod(local_i, BOX_COLS)
		var row := int(floor(float(local_i) / float(BOX_COLS)))
		var in_multi := multi_rect.size.x > 0 and multi_rect.has_point(Vector2i(col, row))

		var cell := Button.new()
		cell.name = "BoxCell_%d" % (current_box_page * SLOTS_PER_BOX + local_i)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cell.custom_minimum_size = Vector2(32.0, 23.0)
		cell.text = ""
		# Transparent StyleBoxEmpty lets the open scenic Pokemon Box Wallpaper shine right through!
		cell.add_theme_stylebox_override("normal", empty_sb)
		cell.add_theme_stylebox_override("hover", empty_sb)
		cell.add_theme_stylebox_override("focus", empty_sb)
		cell.add_theme_stylebox_override("pressed", empty_sb)
		var cap_local := local_i
		cell.gui_input.connect(func(ev: InputEvent) -> void: _on_slot_gui_input(ev, "box", cap_local))
		cell.mouse_entered.connect(func() -> void:
			if not is_instance_valid(_sub_overlay):
				_sel_zone = "box"
				_sel_index = cap_local
				_refresh_quick_inspect()
				if _multi_anchor.x >= 0:
					_refresh_matrix_grid(get_active_wallpaper())
		)
		cell.pressed.connect(func() -> void: _on_slot_clicked("box", cap_local))
		_box_grid.add_child(cell)
		_box_cell_btns.append(cell)

		# Subtle open-wallpaper slot visual (tiny corner brackets + ground oval shadow + selection ring)
		var slot_vis := _BoxCellVisual.new()
		slot_vis.set_anchors_preset(Control.PRESET_FULL_RECT)
		slot_vis.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_vis.has_mon = has_mon
		slot_vis.is_selected = is_sel
		slot_vis.is_held_source = is_held_src
		slot_vis.in_multi_rect = in_multi
		slot_vis.accent_col = wp_acc
		slot_vis.hand_mode = int(hand_mode)
		cell.add_child(slot_vis)

		if has_mon:
			var lv := resolve_creature_level(mon)
			_rendered_tile_levels["box:%d" % local_i] = lv
			_rendered_tile_levels["box:%d" % (current_box_page * SLOTS_PER_BOX + local_i)] = lv

			var spr := TextureRect.new()
			spr.set_anchors_preset(Control.PRESET_FULL_RECT)
			spr.offset_left = 3.0
			spr.offset_right = -3.0
			spr.offset_top = 0.0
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
			if is_held_src:
				spr.modulate.a = 0.32
			cell.add_child(spr)

			var lv_lbl := Label.new()
			lv_lbl.text = "EGG" if bool(mon.get("is_egg", false)) else ("Lv.%d" % lv)
			lv_lbl.position = Vector2(2.0, 14.0)
			lv_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lv_lbl.set_meta("creature_level", lv)
			_style_tile_label(lv_lbl, 4, Color("#FFE69A"))
			cell.add_child(lv_lbl)

			if not str(mon.get("held_item", "")).strip_edges().is_empty():
				var h_pip := TextureRect.new()
				h_pip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				h_pip.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				h_pip.custom_minimum_size = Vector2(7.0, 7.0)
				h_pip.position = Vector2(25.0, 14.0)
				h_pip.size = Vector2(7.0, 7.0)
				h_pip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				h_pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
				h_pip.texture = _get_held_item_icon_tex()
				cell.add_child(h_pip)
			else:
				var cell_ball_id := PokeBallDatabase.normalize_ball_id(str(mon.get("caught_ball_id", "")))
				var b_ico := TextureRect.new()
				b_ico.name = "BoxCellBallIcon"
				b_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				b_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				b_ico.custom_minimum_size = Vector2(7.0, 7.0)
				b_ico.position = Vector2(26.0, 14.0)
				b_ico.size = Vector2(7.0, 7.0)
				b_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				b_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
				b_ico.texture = PokeBallDatabase.get_ball_icon(cell_ball_id, 16, false)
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

			if not bool(mon.get("is_egg", false)) and bool(mon.get("is_shiny", false)):
				var star := TextureRect.new()
				star.name = "BoxCellShinySparkle"
				star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				star.custom_minimum_size = Vector2(6.0, 6.0)
				star.position = Vector2(26.0, 2.0)
				star.size = Vector2(6.0, 6.0)
				star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				star.mouse_filter = Control.MOUSE_FILTER_IGNORE
				star.texture = _get_mini_shiny_sparkle_tex()
				cell.add_child(star)


func _refresh_quick_inspect() -> void:
	var mon := _get_member_at(_sel_zone, _sel_index)
	if mon.is_empty() and bool(_held_single.get("active", false)):
		mon = _held_single.get("mon", {}) as Dictionary

	for ch in _insp_types_hb.get_children():
		_insp_types_hb.remove_child(ch)
		ch.queue_free()
	for ch in _insp_markings_hb.get_children():
		_insp_markings_hb.remove_child(ch)
		ch.queue_free()

	if mon.is_empty():
		_inspected_level = 0
		_insp_sprite.texture = null
		if is_instance_valid(_insp_ball_icon):
			_insp_ball_icon.visible = false
		if is_instance_valid(_insp_shiny_icon):
			_insp_shiny_icon.visible = false
		_insp_name_lbl.text = "EMPTY SLOT"
		_insp_gender_lbl.text = ""
		var empty_g_ico := _root_ctrl.find_child("InspectorGenderIcon", true, false) as TextureRect
		if is_instance_valid(empty_g_ico):
			empty_g_ico.visible = false
		_insp_lv_lbl.text = ""
		_insp_ability_lbl.text = "Ability: --"
		_insp_nature_lbl.text = "Nature: --"
		_insp_held_lbl.text = "Item: None"
		for sr in _insp_stat_rows:
			(sr["bar"] as ProgressBar).value = 0.0
			(sr["val"] as Label).text = "--"
		_act_primary_btn.text = "DROP" if is_holding_creature() else ("DEPOSIT" if _sel_zone == "party" else "WITHDRAW")
		_act_primary_btn.disabled = not is_holding_creature()
		_act_swap_btn.text = "CANCEL" if is_holding_creature() else "MOVE"
		_act_swap_btn.disabled = not is_holding_creature()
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

	if is_instance_valid(_insp_shiny_icon):
		_insp_shiny_icon.visible = bool(mon.get("is_shiny", false)) and not insp_sil
	if is_instance_valid(_insp_ball_icon):
		_insp_ball_icon.visible = true
		var mb_id := PokeBallDatabase.normalize_ball_id(str(mon.get("caught_ball_id", "")))
		_insp_ball_icon.texture = PokeBallDatabase.get_ball_icon(mb_id, 16, false)
		_insp_ball_icon.tooltip_text = PokeBallDatabase.get_display_name(mb_id)
		_insp_ball_icon.set_meta("caught_ball_id", mb_id)

	var d_name := str(mon.get("display_name", insp_sp_id.capitalize())).to_upper()
	var lv := resolve_creature_level(mon)
	_inspected_level = lv
	_insp_name_lbl.text = d_name.left(10)
	_insp_lv_lbl.text = "EGG" if bool(mon.get("is_egg", false)) else ("Lv.%d" % lv)

	# Authentic Pixel-Art Pokemon Gender Icon (Cyan Mars / Rose Venus, zero Unicode box fallback!)
	var g_str := str(mon.get("gender", "")).strip_edges().to_lower()
	var g_ico := _root_ctrl.find_child("InspectorGenderIcon", true, false) as TextureRect
	if is_instance_valid(g_ico):
		if g_str == "male" or g_str == "m":
			g_ico.texture = _get_gender_icon_tex(true)
			g_ico.visible = true
		elif g_str == "female" or g_str == "f":
			g_ico.texture = _get_gender_icon_tex(false)
			g_ico.visible = true
		else:
			g_ico.visible = false

	# Type Pills
	var types := OverworldPauseMenu._resolve_member_types(mon)
	for t_s in types:
		var tu := str(t_s).to_upper()
		var tp := PanelContainer.new()
		tp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tp.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 3.0, 1.0, 3.0, 1.0))
		var tl := Label.new()
		tl.text = tu.left(8)
		_style_label(tl, 4, Color("#FFFDF6"))
		tp.add_child(tl)
		_insp_types_hb.add_child(tp)
	var fus_pill := MesozoicUIStyle.make_fusion_variant_badge(mon, pixel_font, true)
	if fus_pill != null:
		_insp_types_hb.add_child(fus_pill)

	# 6 Crisp Pixel-Art Markings (● ▲ ■ ♥ ★ ◆ — ImageTexture, zero Unicode font mismatch!)
	var mark_mask := int(mon.get("pc_markings", 0)) & 63
	for mi in range(6):
		var lit := (mark_mask & (1 << mi)) != 0
		var mic := TextureRect.new()
		mic.texture = _get_marking_icon_tex(mi, lit)
		mic.custom_minimum_size = Vector2(6.0, 6.0)
		mic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_insp_markings_hb.add_child(mic)

	# Ability, Nature & Held Item
	var abil := str(mon.get("ability", "")).strip_edges().replace("_", " ").capitalize()
	if abil.is_empty():
		abil = "Primal Instinct"
	_insp_ability_lbl.text = "Ability: %s" % abil
	_insp_nature_lbl.text = GameState.get_nature_summary(str(mon.get("nature", "hardy")))
	var held_id := str(mon.get("held_item", "")).strip_edges()
	_insp_held_lbl.text = "Item: %s" % (held_id.replace("_", " ").capitalize() if not held_id.is_empty() else "None")

	var sd: Dictionary = GameState.get_species_data(insp_sp_id)
	var stat_map := {
		"max_hp": int(mon.get("max_hp", sd.get("hp", 45))),
		"atk": int(mon.get("atk", mon.get("attack", sd.get("atk", 45)))),
		"def": int(mon.get("def", mon.get("defense", sd.get("def", 45)))),
		"spa": int(mon.get("sp_atk", mon.get("spa", sd.get("sp_atk", sd.get("spa", 45))))),
		"spd": int(mon.get("sp_def", sd.get("sp_def", 45))),
		"spe": int(mon.get("spd", mon.get("spe", mon.get("speed", sd.get("spd", sd.get("spe", 45)))))),
	}
	var stat_bar_cap := 140.0
	for sv in stat_map.values():
		stat_bar_cap = maxf(stat_bar_cap, float(int(sv)))
	for sr in _insp_stat_rows:
		var k := str(sr["key"])
		var v: int = maxi(1, int(stat_map.get(k, 20)))
		var pbar := sr["bar"] as ProgressBar
		pbar.max_value = stat_bar_cap
		pbar.value = clampf(float(v), 0.0, stat_bar_cap)
		(sr["val"] as Label).text = str(v)

	if is_holding_creature():
		var hovered_empty := _get_member_at(_sel_zone, _sel_index).is_empty()
		_act_primary_btn.text = "DROP" if hovered_empty else "SWAP"
		_act_primary_btn.disabled = false
		_act_swap_btn.text = "CANCEL"
		_act_swap_btn.disabled = false
		_act_summary_btn.disabled = true
	else:
		if _sel_zone == "party":
			_act_primary_btn.text = "DEPOSIT"
			_act_primary_btn.disabled = GameState.party.size() <= 1
		else:
			_act_primary_btn.text = "WITHDRAW"
			_act_primary_btn.disabled = GameState.party.size() >= GameState.MAX_PARTY_SIZE
		_act_swap_btn.text = "MOVE"
		_act_swap_btn.disabled = false
		_act_summary_btn.disabled = false


func _refresh_status_hint() -> void:
	if not is_instance_valid(_status_lbl):
		return
	if not _status_flash_msg.is_empty():
		_status_lbl.text = _status_flash_msg
		_status_lbl.add_theme_color_override("font_color", Color("#7BFFAE"))
		return
	if bool(_held_single.get("active", false)):
		var hm: Dictionary = _held_single.get("mon", {}) as Dictionary
		_status_lbl.text = "CARRYING %s -> [E]/Click to Place/Swap  [Q]/[B] Switch Box  [ESC]/R-Click Cancel" % str(hm.get("display_name", "CREATURE")).to_upper().left(10)
		_status_lbl.add_theme_color_override("font_color", Color("#6CE6FF"))
	elif not _multi_held_items.is_empty():
		_status_lbl.text = "CARRYING %d CREATURES -> [E]/Click Open Area to Drop  [B] Jump Box  [ESC] Cancel" % _multi_held_items.size()
		_status_lbl.add_theme_color_override("font_color", Color("#8CF0B8"))
	elif _multi_anchor.x >= 0:
		_status_lbl.text = "MULTI-SELECT: Move [WASD] to expand box, press [E] to lift group! [ESC] Cancel"
		_status_lbl.add_theme_color_override("font_color", Color("#8CF0B8"))
	else:
		_status_lbl.text = "[WASD]/Mouse Move  [E]/Drag Pick  [Q/]] Box  [TAB] Hand  [B] Boxes  [O] Menu  [ESC] Close"
		_status_lbl.add_theme_color_override("font_color", Color("#F2CA78"))


func _sync_hand_cursor_visual() -> void:
	if not is_instance_valid(_hand_cursor):
		return
	_hand_cursor.visible = not is_instance_valid(_sub_overlay)
	if not _hand_cursor.visible:
		return
	_hand_cursor.hand_mode = int(hand_mode)
	_hand_cursor.is_holding = is_holding_creature()

	var held_mon: Dictionary = {}
	var held_cnt := 0
	if bool(_held_single.get("active", false)):
		held_mon = _held_single.get("mon", {}) as Dictionary
		held_cnt = 1
	elif not _multi_held_items.is_empty():
		held_mon = _multi_held_items[0].get("mon", {}) as Dictionary
		held_cnt = _multi_held_items.size()
	_hand_cursor.set_held_creature(held_mon, held_cnt)

	var target_pos := Vector2(120.0, 120.0)
	if _using_mouse_cursor and is_holding_creature():
		target_pos = _mouse_pos_local
	else:
		var anchor_btn: Button = null
		if _sel_zone == "party" and _sel_index >= 0 and _sel_index < _party_slot_btns.size():
			anchor_btn = _party_slot_btns[_sel_index]
		elif _sel_zone == "box" and _sel_index >= 0 and _sel_index < _box_cell_btns.size():
			anchor_btn = _box_cell_btns[_sel_index]
		if is_instance_valid(anchor_btn):
			var r := anchor_btn.get_global_rect()
			if _sel_zone == "party":
				# Keep gauntlet cuff cleanly above the lead sprite's head and below the "ACTIVE PARTY" header label
				target_pos = Vector2(r.position.x + r.size.x * 0.5, r.position.y + (13.0 if is_holding_creature() else 10.0))
			else:
				target_pos = Vector2(r.position.x + r.size.x * 0.5, r.position.y + 3.0)
	_hand_cursor.cursor_pos = target_pos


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


static var _gender_male_tex: ImageTexture = null
static var _gender_female_tex: ImageTexture = null
static var _mini_shiny_tex: ImageTexture = null
static var _held_item_tex: ImageTexture = null
static var _arrow_left_tex: ImageTexture = null
static var _arrow_right_tex: ImageTexture = null
static var _mode_gem_cache: Dictionary = {}
static var _marking_tex_cache: Dictionary = {}
static var _wallpaper_tex_cache: Dictionary = {}
static var _gauntlet_tex_cache: Dictionary = {}


static func _get_mini_shiny_sparkle_tex() -> ImageTexture:
	## Crisp 6x6 Gen 5 Amber-Gold Twin Sparkle (strictly compact, never stretches or clips cell borders!)
	if _mini_shiny_tex != null:
		return _mini_shiny_tex
	var img := Image.create(6, 6, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows: Array[String] = [
		"001000",
		"012100",
		"123210",
		"012101",
		"001012",
		"000001",
	]
	for y in range(6):
		for x in range(6):
			var ch: String = rows[y][x]
			if ch == "1":
				img.set_pixel(x, y, Color("#C47B18"))
			elif ch == "2":
				img.set_pixel(x, y, Color("#FFD658"))
			elif ch == "3":
				img.set_pixel(x, y, Color("#FFFCE0"))
	_mini_shiny_tex = ImageTexture.create_from_image(img)
	return _mini_shiny_tex


static func _get_held_item_icon_tex() -> ImageTexture:
	## Crisp 7x7 Amber Epoch strapped relic satchel / amber gem icon
	if _held_item_tex != null:
		return _held_item_tex
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows: Array[String] = [
		"0011100",
		"0123210",
		"1222221",
		"1245421",
		"1224221",
		"0122210",
		"0011100",
	]
	for y in range(7):
		for x in range(7):
			var ch: String = rows[y][x]
			if ch == "1": img.set_pixel(x, y, Color("#14100C"))
			elif ch == "2": img.set_pixel(x, y, Color("#B27636"))
			elif ch == "3": img.set_pixel(x, y, Color("#E6B868"))
			elif ch == "4": img.set_pixel(x, y, Color("#FFAA28"))
			elif ch == "5": img.set_pixel(x, y, Color("#FFF6B8"))
	_held_item_tex = ImageTexture.create_from_image(img)
	return _held_item_tex


static func _get_box_arrow_tex(point_left: bool) -> ImageTexture:
	if point_left and _arrow_left_tex != null:
		return _arrow_left_tex
	if not point_left and _arrow_right_tex != null:
		return _arrow_right_tex
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows: Array[String] = [
		"0110000",
		"0131000",
		"0132100",
		"0132210",
		"0132100",
		"0131000",
		"0110000",
	]
	for y in range(7):
		for x in range(7):
			var sx := (6 - x) if point_left else x
			var ch: String = rows[y][sx]
			if ch == "1": img.set_pixel(x, y, Color("#120E0A"))
			elif ch == "2": img.set_pixel(x, y, Color("#E8A438"))
			elif ch == "3": img.set_pixel(x, y, Color("#FFF2A8"))
	var tex := ImageTexture.create_from_image(img)
	if point_left:
		_arrow_left_tex = tex
	else:
		_arrow_right_tex = tex
	return tex


static func _get_mode_gem_tex(mode_i: int) -> ImageTexture:
	if _mode_gem_cache.has(mode_i):
		return _mode_gem_cache[mode_i] as ImageTexture
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var core := Color("#6CE6FF") if mode_i == 0 else (Color("#FF7468") if mode_i == 1 else Color("#6EE898"))
	var mid := core.darkened(0.28)
	var hi := core.lightened(0.45)
	var rows: Array[String] = [
		"0011100",
		"0143210",
		"1433321",
		"1333221",
		"1232221",
		"0122210",
		"0011100",
	]
	for y in range(7):
		for x in range(7):
			var ch: String = rows[y][x]
			if ch == "1": img.set_pixel(x, y, Color("#121014"))
			elif ch == "2": img.set_pixel(x, y, mid)
			elif ch == "3": img.set_pixel(x, y, core)
			elif ch == "4": img.set_pixel(x, y, hi)
	var tex := ImageTexture.create_from_image(img)
	_mode_gem_cache[mode_i] = tex
	return tex


static func _get_marking_icon_tex(idx: int, lit: bool) -> ImageTexture:
	var key := "%d_%d" % [idx, 1 if lit else 0]
	if _marking_tex_cache.has(key):
		return _marking_tex_cache[key] as ImageTexture
	var img := Image.create(6, 6, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var col: Color = MARKING_COLORS[clampi(idx, 0, 5)] if lit else Color(0.32, 0.34, 0.40, 0.78)
	var hi: Color = col.lightened(0.30) if lit else col
	var shapes: Array[Array] = [
		["011110", "122111", "121111", "111111", "111111", "011110"], # Circle
		["001100", "002100", "012110", "011110", "111111", "111111"], # Triangle
		["111111", "122111", "121111", "111111", "111111", "111111"], # Square
		["011011", "121111", "111111", "011110", "001100", "000000"], # Heart
		["001100", "002100", "112111", "011110", "010010", "100001"], # Star
		["001100", "012110", "121111", "111111", "011110", "001100"], # Diamond
	]
	var rows: Array = shapes[clampi(idx, 0, 5)]
	for y in range(6):
		var line: String = str(rows[y])
		for x in range(6):
			if line[x] == "1": img.set_pixel(x, y, col)
			elif line[x] == "2": img.set_pixel(x, y, hi)
	var tex := ImageTexture.create_from_image(img)
	_marking_tex_cache[key] = tex
	return tex


static func _get_paleo_gauntlet_tex(mode_i: int, closed: bool) -> ImageTexture:
	## 16x16 Hand-Crafted Pixel-Art Amber Epoch Brass-Cuffed Explorer Gauntlet Cursor!
	var key := "%d_%d" % [mode_i, 1 if closed else 0]
	if _gauntlet_tex_cache.has(key):
		return _gauntlet_tex_cache[key] as ImageTexture
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var gem := Color("#5CE6FF") if mode_i == 0 else (Color("#FF685C") if mode_i == 1 else Color("#5CE88A"))
	var gem_hi := gem.lightened(0.45)
	var rows: Array[String] = []
	if closed:
		rows = [
			"0000111111110000",
			"0001556776551000",
			"0001567887651000",
			"0001111111111000",
			"0012222222222100",
			"0123322332233210",
			"0123321232123210",
			"0122221222122210",
			"0142221222122410",
			"0014441444144100",
			"0001111111111000",
			"0000000000000000",
			"0000000000000000",
			"0000000000000000",
			"0000000000000000",
			"0000000000000000",
		]
	else:
		rows = [
			"0000111111110000",
			"0001556776551000",
			"0001567887651000",
			"0001111111111000",
			"0012222222222100",
			"0123332222244210",
			"0123322212214210",
			"0142222212214100",
			"0014422211111000",
			"0000123210000000",
			"0000123210000000",
			"0000124210000000",
			"0000014100000000",
			"0000001000000000",
			"0000000000000000",
			"0000000000000000",
		]
	for y in range(16):
		for x in range(16):
			var ch: String = rows[y][x]
			match ch:
				"1": img.set_pixel(x, y, Color("#120E0A"))
				"2": img.set_pixel(x, y, Color("#EFE6D2"))
				"3": img.set_pixel(x, y, Color("#FFFDF4"))
				"4": img.set_pixel(x, y, Color("#C4B69C"))
				"5": img.set_pixel(x, y, Color("#9A6A34"))
				"6": img.set_pixel(x, y, Color("#D8A24A"))
				"7": img.set_pixel(x, y, gem)
				"8": img.set_pixel(x, y, gem_hi)
	var tex := ImageTexture.create_from_image(img)
	_gauntlet_tex_cache[key] = tex
	return tex


static func get_wallpaper_texture(wp_idx: int) -> ImageTexture:
	## Hand-crafted 218x124 native pixel-art scenic biome backdrops (Bayer dithered, TEXTURE_FILTER_NEAREST)
	## matching Amber Epoch's Mesozoic HD-2D artstyle — reused across Box Grid, 4x4 Jump Grid & PC Boot Monitor!
	var idx := posmod(wp_idx, WALLPAPERS.size())
	if _wallpaper_tex_cache.has(idx):
		return _wallpaper_tex_cache[idx] as ImageTexture
	var w := 218
	var h := 124
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var wp: Dictionary = WALLPAPERS[idx]
	var wid: String = str(wp.get("id", "volcanic_basalt"))
	var top_c: Color = wp.get("bg_top", Color("#2A181C")) as Color
	var bot_c: Color = wp.get("bg_bot", Color("#462018")) as Color
	var acc_c: Color = wp.get("accent", Color("#F08B32")) as Color

	# 1. Crisp 2x2 Bayer-dithered pixel-art sky gradient (zero smooth banding!)
	var bayer: Array[int] = [0, 2, 3, 1]
	for y in range(h):
		var t := float(y) / float(h - 1)
		var q := t * 7.0
		var base_step := int(floorf(q))
		var frac := q - float(base_step)
		for x in range(w):
			var thresh := float(bayer[(y & 1) * 2 + (x & 1)]) * 0.25 + 0.125
			var step_i := clampi(base_step + (1 if frac > thresh else 0), 0, 7)
			img.set_pixel(x, y, top_c.lerp(bot_c, float(step_i) / 7.0))

	# 2. Biome-Specific Prehistoric Pixel-Art Scenery & Foreground Floor
	match wid:
		"volcanic_basalt":
			# Distant jagged caldera peaks + smoking volcano silhouette + glowing lava fissures
			for x in range(w):
				var peak1 := int(38.0 + sin(float(x) * 0.045) * 14.0 + absf(fmod(float(x) * 0.45, 24.0) - 12.0) * 0.8)
				var peak2 := int(62.0 + sin(float(x) * 0.065 + 1.4) * 10.0)
				for y in range(peak1, h):
					img.set_pixel(x, y, Color("#241418"))
				for y in range(peak2, h):
					var is_tile := ((x % 18 == 0 or y % 12 == 0) and y > 86)
					img.set_pixel(x, y, Color("#1A1014") if is_tile else Color("#2C1919"))
				# Glowing lava vein meandering across the basalt floor
				var ly := int(94.0 + sin(float(x) * 0.055) * 6.0)
				if ly >= 2 and ly < h - 2:
					img.set_pixel(x, ly - 1, Color("#B83C18"))
					img.set_pixel(x, ly, Color("#FF7A24"))
					img.set_pixel(x, ly + 1, Color("#FFD258") if ((x / 3) % 2 == 0) else Color("#E8581C"))
			# Floating volcanic pixel embers
			for ei in range(28):
				var ex := (ei * 31 + 13) % (w - 4) + 2
				var ey := (ei * 19 + 7) % 72 + 4
				img.set_pixel(ex, ey, Color("#FFE278") if ei % 3 == 0 else Color("#FF8828"))
		"cycad_canopy":
			# Warm sunlit prehistoric fern jungle: misty light rays + layered lush canopy + mossy stone floor
			for y in range(h):
				for x in range(w):
					var ray_v := sin(float(x + y * 0.45) * 0.09)
					if ray_v > 0.72 and y < 86:
						img.set_pixel(x, y, img.get_pixel(x, y).lightened(0.10))
			for x in range(w):
				var bush_y := int(54.0 + sin(float(x) * 0.07) * 9.0 + cos(float(x) * 0.17) * 4.0)
				var floor_y := int(88.0 + sin(float(x) * 0.04) * 3.0)
				for y in range(bush_y, floor_y):
					var leaf_d := ((x + y) % 5 == 0)
					img.set_pixel(x, y, Color("#245232") if leaf_d else Color("#1A3D26"))
				for y in range(floor_y, h):
					var moss := ((x * 3 + y * 7) % 11 == 0)
					img.set_pixel(x, y, Color("#346A38") if moss else Color("#1D3422"))
			# Crisp pixel-art giant cycad palm fronds framing left & right edges
			for cx: int in [16, 56, 162, 200]:
				for stem_y in range(44, 92):
					img.set_pixel(cx, stem_y, Color("#3B2B1E"))
					img.set_pixel(cx + 1, stem_y, Color("#523C28"))
				for fi in range(-14, 15):
					var fy := 44 + int(absf(float(fi)) * 0.35)
					var fx := clampi(cx + fi, 1, w - 2)
					img.set_pixel(fx, fy, Color("#6AD468"))
					img.set_pixel(fx, fy + 1, Color("#3B8E42"))
					if absf(float(fi)) < 11:
						img.set_pixel(fx, fy - 4, Color("#8AF07A"))
						img.set_pixel(fx, fy - 3, Color("#4AA84C"))
		"tidal_reef":
			# Sunlit coastal sky + glistening ocean horizon + underwater coral shelf & wave crests
			for y in range(46, h):
				for x in range(w):
					var wave := sin(float(x) * 0.08 + float(y) * 0.25)
					var base_w := Color("#164A66").lerp(Color("#0E2A3E"), float(y - 46) / float(h - 46))
					if y == 46 or y == 47:
						img.set_pixel(x, y, Color("#8CEEFF") if ((x / 2) % 3 != 0) else Color("#46B8DA"))
					elif wave > 0.78 and y < 96:
						img.set_pixel(x, y, Color("#52D6F4"))
					else:
						img.set_pixel(x, y, base_w)
			# Pixel-art sun reflection + warm coral silhouettes at bottom
			for sy in range(14, 30):
				for sx in range(170, 186):
					if (sx - 178) * (sx - 178) + (sy - 22) * (sy - 22) <= 48:
						img.set_pixel(sx, sy, Color("#FFF4B8"))
			for x in range(w):
				var reef_y := int(102.0 + sin(float(x) * 0.14) * 7.0 + cos(float(x) * 0.29) * 4.0)
				for y in range(reef_y, h):
					img.set_pixel(x, y, Color("#2A6870") if ((x + y) % 4 == 0) else Color("#183E4C"))
		"amber_cavern":
			# Ancient underground amber vault: stalactites, glowing faceted amber crystal spires, carved basalt floor
			for cx: int in [22, 68, 114, 166, 198]:
				var len_c: int = 16 + (cx % 14)
				for dy in range(len_c):
					var hw := maxi(1, int((1.0 - float(dy) / float(len_c)) * 7.0))
					for dx in range(-hw, hw + 1):
						var px := clampi(cx + dx, 0, w - 1)
						img.set_pixel(px, dy, Color("#FFB838") if dx < 0 else Color("#B86818"))
			for x in range(w):
				var floor_y := int(92.0 + sin(float(x) * 0.05) * 4.0)
				for y in range(floor_y, h):
					img.set_pixel(x, y, Color("#3B2816") if ((x % 16 == 0) or (y % 10 == 0)) else Color("#281A0E"))
			# Glowing faceted raw amber crystal clusters rising from cavern floor
			for kx: int in [28, 92, 148, 188]:
				for dy in range(24):
					var hw := maxi(1, int(float(dy) * 0.28))
					for dx in range(-hw, hw + 1):
						var px := clampi(kx + dx, 0, w - 1)
						var py := clampi(72 + dy, 0, h - 1)
						img.set_pixel(px, py, Color("#FFF2A0") if dx == -hw else (Color("#FFAE28") if dx <= 0 else Color("#C46C14")))
		"obsidian_night":
			# Starry nocturnal mesa + crescent moon + ancient obsidian standing stones
			for si in range(42):
				var sx := (si * 41 + 9) % (w - 4) + 2
				var sy := (si * 17 + 5) % 68 + 3
				img.set_pixel(sx, sy, Color("#FFF8D2") if si % 4 == 0 else Color("#A8B4EC"))
			for sy in range(10, 32):
				for sx in range(174, 196):
					var d1 := (sx - 184) * (sx - 184) + (sy - 21) * (sy - 21)
					var d2 := (sx - 189) * (sx - 189) + (sy - 19) * (sy - 19)
					if d1 <= 72 and d2 > 60:
						img.set_pixel(sx, sy, Color("#FFF6CC"))
			for mx: int in [24, 72, 138, 182]:
				var mh: int = 28 + (mx % 18)
				for py in range(96 - mh, 98):
					for px in range(mx - 6, mx + 7):
						if px >= 0 and px < w:
							img.set_pixel(px, py, Color("#24223C") if px < mx else Color("#18162C"))
			for y in range(92, h):
				for x in range(w):
					img.set_pixel(x, y, Color("#18162A") if ((x + y) % 7 != 0) else Color("#282444"))
		"glacier_spire":
			# Dancing pixel aurora borealis + crystalline snow-capped spires
			for x in range(w):
				var ay := int(24.0 + sin(float(x) * 0.055) * 9.0)
				for dy in range(-6, 7):
					var py := clampi(ay + dy, 2, h - 2)
					var fade := 1.0 - absf(float(dy)) / 7.0
					if fade > 0.25:
						img.set_pixel(x, py, img.get_pixel(x, py).lerp(Color("#68FFD8") if dy < 1 else Color("#6CE6FF"), fade * 0.55))
				var peak := int(64.0 - absf(sin(float(x) * 0.042)) * 28.0)
				for y in range(peak, h):
					img.set_pixel(x, y, Color("#A8E6F8") if y < peak + 4 else (Color("#2E5C76") if ((x + y) % 6 == 0) else Color("#20465E")))
		"solar_ziggurat":
			# Stepped ancient sun-temple silhouette + radiant pixel sunbeams + sandstone plaza
			var scx := w / 2
			for y in range(h):
				for x in range(w):
					var dx := float(x - scx)
					var dy := float(y - 22)
					var dist := sqrt(dx * dx + dy * dy)
					if dist <= 13.0:
						img.set_pixel(x, y, Color("#FFF6B8") if dist <= 8.0 else Color("#FFD658"))
					elif int(absf(atan2(dy, dx) * 9.0)) % 2 == 0 and y < 86:
						img.set_pixel(x, y, img.get_pixel(x, y).lightened(0.08))
			# Stepped Sandstone Ziggurat tiers
			for tier in range(3):
				var tw := 46 + tier * 32
				var ty := 54 + tier * 14
				for py in range(ty, ty + 14):
					for px in range(scx - tw / 2, scx + tw / 2):
						if px >= 0 and px < w and py < h:
							img.set_pixel(px, py, Color("#A8742E") if py == ty else Color("#4C3216"))
			for y in range(96, h):
				for x in range(w):
					img.set_pixel(x, y, Color("#3E2812") if ((x % 14 == 0) or (y % 9 == 0)) else Color("#563A1A"))
		_:
			# Chrono Rift: swirling pixel-art spacetime rings + floating basalt monolith shards
			var ccx := float(w) * 0.5
			var ccy := float(h) * 0.48
			for y in range(h):
				for x in range(w):
					var d := Vector2(float(x) - ccx, (float(y) - ccy) * 1.35).length()
					if absf(d - 46.0) < 1.8:
						img.set_pixel(x, y, Color("#63E2FF"))
					elif absf(d - 28.0) < 1.6:
						img.set_pixel(x, y, Color("#E066FF"))
					elif d < 12.0 and ((x + y) % 2 == 0):
						img.set_pixel(x, y, Color("#3B1C58"))
			for si in range(32):
				var sx := (si * 37 + 11) % (w - 4) + 2
				var sy := (si * 23 + 7) % (h - 4) + 2
				img.set_pixel(sx, sy, Color("#98F4FF") if si % 2 == 0 else Color("#F098FF"))

	# Subtle 1px aged-bronze inner vignette frame around the scenic backdrop
	for x in range(w):
		img.set_pixel(x, 0, Color(acc_c.r, acc_c.g, acc_c.b, 0.35).blend(img.get_pixel(x, 0)))
		img.set_pixel(x, h - 1, Color("#120E0A"))
	var tex := ImageTexture.create_from_image(img)
	_wallpaper_tex_cache[idx] = tex
	return tex


static func _get_gender_icon_tex(is_male: bool) -> ImageTexture:
	if is_male and _gender_male_tex != null:
		return _gender_male_tex
	if not is_male and _gender_female_tex != null:
		return _gender_female_tex
	var img := Image.create(7, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var col := Color("#5CE6FF") if is_male else Color("#FF7AB8")
	var rows: Array[String] = []
	if is_male:
		rows = [
			"0000111",
			"0000011",
			"0111101",
			"1000100",
			"1000100",
			"1000100",
			"0111000",
			"0000000",
		]
	else:
		rows = [
			"0011100",
			"0100010",
			"0100010",
			"0100010",
			"0011100",
			"0001000",
			"0111110",
			"0001000",
		]
	for y in range(rows.size()):
		for x in range(7):
			if rows[y][x] == "1":
				img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	if is_male:
		_gender_male_tex = tex
	else:
		_gender_female_tex = tex
	return tex


func _make_sb(bg: Color, border: Color, _bw: int, _rad: int, pad_h: int, pad_v: int) -> StyleBoxTexture:
	var stem := "plaque_slate_row"
	if border.r > 0.85 and border.g > 0.65 and border.b < 0.45:
		stem = "plaque_amber_selected"
	elif bg.r > 0.30 and bg.g < 0.18 and bg.b < 0.22:
		stem = "btn_crimson_bronze"
	elif bg.r < 0.12 and bg.g < 0.12 and bg.b < 0.16:
		stem = "recessed_slate_pill"
	return MesozoicUIStyle.load_paleo_tech_stylebox(stem, float(maxi(2, pad_h)), float(maxi(1, pad_v)), float(maxi(2, pad_h)), float(maxi(1, pad_v)))


# ==============================================================================
# CUSTOM PIXEL-ART VISUALS (8 SCENIC WALLPAPERS, OPEN SLOT RINGS, POKEMON HAND CURSOR)
# ==============================================================================

class _ContainmentWallpaperCanvas extends Control:
	var wallpaper: Dictionary = {}
	var wallpaper_tex: Texture2D = null

	func _draw() -> void:
		if wallpaper_tex != null:
			draw_texture_rect(wallpaper_tex, Rect2(Vector2.ZERO, size), false)
		else:
			var bg_top: Color = wallpaper.get("bg_top", Color("#2A181C")) as Color
			draw_rect(Rect2(Vector2.ZERO, size), bg_top)


class _BoxCellVisual extends Control:
	var has_mon: bool = false
	var is_selected: bool = false
	var is_held_source: bool = false
	var in_multi_rect: bool = false
	var accent_col: Color = Color("#FFB84D")
	var hand_mode: int = 0

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		# Crisp carved-amber corner reticles over open pixel-art biome wallpaper!
		if in_multi_rect:
			draw_rect(r.grow(-0.5), Color(0.24, 0.78, 0.48, 0.28))
			draw_rect(r.grow(-0.5), Color("#8CF0B8"), false, 1.5)
		elif is_held_source:
			draw_rect(r.grow(-0.5), Color(0.20, 0.70, 0.94, 0.24))
			draw_rect(r.grow(-0.5), Color("#5CE6FF"), false, 1.5)
		elif is_selected:
			var sel_col := Color("#FF8878") if hand_mode == 1 else (Color("#7BFFAE") if hand_mode == 2 else Color("#FFE278"))
			draw_rect(r.grow(-0.5), Color(sel_col.r, sel_col.g, sel_col.b, 0.18))
			# Carved corner L-brackets matching Paleo-Excavation & Paleodex targeting reticles!
			var cl := 6.0
			draw_line(Vector2(1, 1), Vector2(1 + cl, 1), sel_col, 1.5)
			draw_line(Vector2(1, 1), Vector2(1, 1 + cl), sel_col, 1.5)
			draw_line(Vector2(size.x - 1 - cl, 1), Vector2(size.x - 1, 1), sel_col, 1.5)
			draw_line(Vector2(size.x - 1, 1), Vector2(size.x - 1, 1 + cl), sel_col, 1.5)
			draw_line(Vector2(1, size.y - 1), Vector2(1 + cl, size.y - 1), sel_col, 1.5)
			draw_line(Vector2(1, size.y - 1 - cl), Vector2(1, size.y - 1), sel_col, 1.5)
			draw_line(Vector2(size.x - 1 - cl, size.y - 1), Vector2(size.x - 1, size.y - 1), sel_col, 1.5)
			draw_line(Vector2(size.x - 1, size.y - 1 - cl), Vector2(size.x - 1, size.y - 1), sel_col, 1.5)
		else:
			draw_rect(r.grow(-1.0), Color(0.05, 0.05, 0.07, 0.16 if has_mon else 0.10))
			var tick := Color(accent_col.r, accent_col.g, accent_col.b, 0.36 if has_mon else 0.22)
			draw_rect(Rect2(1.0, 1.0, 2.0, 1.0), tick)
			draw_rect(Rect2(1.0, 1.0, 1.0, 2.0), tick)
			draw_rect(Rect2(size.x - 3.0, 1.0, 2.0, 1.0), tick)
			draw_rect(Rect2(size.x - 2.0, 1.0, 1.0, 2.0), tick)
			draw_rect(Rect2(1.0, size.y - 2.0, 2.0, 1.0), tick)
			draw_rect(Rect2(size.x - 3.0, size.y - 2.0, 2.0, 1.0), tick)

		if has_mon:
			var sc := Vector2(size.x * 0.5, size.y - 4.5)
			var pts := PackedVector2Array()
			for i in range(14):
				var a := float(i) * TAU / 14.0
				pts.append(sc + Vector2(cos(a) * 9.5, sin(a) * 2.5))
			draw_colored_polygon(pts, Color(0.03, 0.03, 0.05, 0.45))


class _PokemonHandCursor extends Control:
	## Hand-crafted 16x16 Pixel-Art Amber Epoch Brass-Cuffed Explorer Gauntlet Cursor
	## (Cyan Gem = Quick Move, Crimson Gem = Menu, Emerald Gem = Multi-Select)!
	var cursor_pos: Vector2 = Vector2.ZERO
	var hand_mode: int = 0
	var is_holding: bool = false
	var held_count: int = 0
	var anim_t: float = 0.0
	var _held_spr: TextureRect = null
	var _held_key: String = ""

	func _ready() -> void:
		_held_spr = TextureRect.new()
		_held_spr.name = "HeldCreatureSprite"
		_held_spr.size = Vector2(24.0, 24.0)
		_held_spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_held_spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_held_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_held_spr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_held_spr.visible = false
		add_child(_held_spr)

	func set_held_creature(mon: Dictionary, count: int) -> void:
		held_count = count
		if not is_instance_valid(_held_spr):
			return
		if mon.is_empty() or count <= 0:
			_held_spr.visible = false
			_held_key = ""
			return
		var key := "%s|%s|%s|%s|%s|%s|%s|%s|%s" % [
			str(mon.get("uid", "")), str(mon.get("species_id", "")),
			str(mon.get("current_form_id", "")), str(mon.get("deoxys_form", "")),
			str(mon.get("head_species_id", "")), str(mon.get("body_species_id", "")),
			str(mon.get("sprite_alt_index", "")),
			str(mon.get("is_shiny", false)), str(mon.get("is_fused", false)),
		]
		if key != _held_key:
			_held_key = key
			FusionSpriteBuilder.apply_creature_icon(_held_spr, mon)
		_held_spr.visible = true

	func _draw() -> void:
		var bob := sin(anim_t * 6.5) * 1.5
		if is_holding and is_instance_valid(_held_spr) and _held_spr.visible:
			var drop_c := cursor_pos + Vector2(0.0, 14.0)
			var pts := PackedVector2Array()
			for i in range(14):
				var a := float(i) * TAU / 14.0
				pts.append(drop_c + Vector2(cos(a) * 9.0, sin(a) * 2.8))
			draw_colored_polygon(pts, Color(0.02, 0.02, 0.05, 0.52))
			_held_spr.position = cursor_pos + Vector2(-12.0, -7.0 + bob * 0.5)
			if held_count > 1:
				draw_rect(Rect2(cursor_pos + Vector2(6.0, 8.0), Vector2(12.0, 8.0)), Color(0.08, 0.14, 0.10, 0.94))
				draw_rect(Rect2(cursor_pos + Vector2(6.0, 8.0), Vector2(12.0, 8.0)), Color("#7BFFAE"), false, 1.0)

		var g_tex := StorageBoxPopup._get_paleo_gauntlet_tex(hand_mode, is_holding)
		var gx := roundf(cursor_pos.x - 8.0)
		var gy := roundf(cursor_pos.y - (16.0 if is_holding else 13.0) + bob)
		draw_texture_rect(g_tex, Rect2(gx, gy, 16.0, 16.0), false)


class _MiniSlotHpBar extends Control:
	var ratio: float = 1.0

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.07, 0.10, 0.92))
		var col := Color("#54E878") if ratio > 0.50 else (Color("#FFD24C") if ratio > 0.22 else Color("#F2524C"))
		var w := clampf(size.x * ratio, 0.0, size.x)
		if w > 0.0:
			draw_rect(Rect2(0.0, 0.0, w, size.y), col)


class _HeldItemPip extends Control:
	## Crisp 6x6 pixel-art golden held-item pouch icon matching Pokemon PC's held-item indicator!
	func _draw() -> void:
		draw_rect(Rect2(0.0, 1.0, 6.0, 5.0), Color("#100E0C"))
		draw_rect(Rect2(1.0, 2.0, 4.0, 3.0), Color("#FFB838"))
		draw_rect(Rect2(2.0, 0.0, 2.0, 2.0), Color("#FFE888"))


class _CellSpotlightBackdrop extends Control:
	var accent_color: Color = Color("#FFD26A")

	func _draw() -> void:
		var c := size * 0.5
		var rad := minf(size.x, size.y) * 0.62
		draw_circle(c, rad, Color(accent_color.r, accent_color.g, accent_color.b, 0.14))
		draw_circle(c, rad * 0.65, Color(1.0, 0.92, 0.68, 0.16))


class _MiniHoloScannerBg extends Control:
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color("#18130E"))
		var gc := Color(0.94, 0.70, 0.28, 0.13)
		for x in range(10, int(size.x), 11):
			draw_line(Vector2(float(x), 1.0), Vector2(float(x), size.y - 1.0), gc, 1.0)
		for y in range(9, int(size.y), 11):
			draw_line(Vector2(1.0, float(y)), Vector2(size.x - 1.0, float(y)), gc, 1.0)
		var spot_c := Vector2(size.x * 0.5, size.y * 0.44)
		draw_circle(spot_c, 36.0, Color(0.96, 0.66, 0.20, 0.08))
		draw_circle(spot_c, 26.0, Color(1.00, 0.76, 0.28, 0.11))
		draw_circle(spot_c, 16.0, Color(1.00, 0.88, 0.50, 0.15))
		var ped_c := Vector2(size.x * 0.5, size.y - 7.5)
		_draw_ellipse_filled(ped_c + Vector2(0.0, 1.0), 31.0, 6.8, Color(0.05, 0.04, 0.04, 0.85))
		_draw_ellipse_filled(ped_c, 29.0, 6.2, Color("#2A231D"))
		_draw_ellipse_outline(ped_c, 29.0, 6.2, Color("#C89238"), 1.2)
		_draw_ellipse_filled(ped_c, 20.0, 4.2, Color(1.0, 0.76, 0.26, 0.26))
		_draw_ellipse_outline(ped_c, 20.0, 4.2, Color(1.0, 0.88, 0.48, 0.82), 1.0)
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
