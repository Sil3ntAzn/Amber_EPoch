class_name AmberFlipPopup
extends CanvasLayer

## Gen 5 Paleo-Tech Logic Minigame: AMBER FLIP (res://ui/minigames/amber_flip_popup.gd).
## Voltorb Flip–inspired 5x5 storm-glass grid puzzle:
##  - Tiles hide Amber Shards (1x, 2x, 3x) or unstable Volcanic Mines (0).
##  - Split Amber/Red edge readouts show (A) Total Amber Points & (B) Volcanic Mine Count per row/col.
##  - Controls: ui_accept / Left-Click flips focused tile; M / Right-Click / Gamepad X cycles
##    Memo Pins (Mine, 1, 2, 3) on unflipped tiles.
##  - Risk/Reward: 2x/3x multiply round pot; Volcanic Mine shakes + flashes red, forfeits unbanked pot,
##    and drops amber_flip_level if < 3 tiles were flipped. Clearing all 2x/3x tiles banks the pot
##    into GameState.game_tokens, plays AudioManager.play_jingle("item_get"), and advances level (1–8).
##  - BANK & QUIT available after flipping >= 1 safe tile.

signal round_started(level: int, target_multipliers: int)
signal tile_flipped(row: int, col: int, value: int, current_pot: int)
signal memo_cycled(row: int, col: int, memo_state: int)
signal round_won(level: int, tokens_awarded: int, next_level: int)
signal round_lost(level: int, lost_pot: int, next_level: int)
signal tokens_banked(tokens_awarded: int)
signal closed

enum MemoState { NONE, MINE, ONE, TWO, THREE }

const GRID_SIZE: int = 5
const COLOR_OBSIDIAN: Color = Color("#1A1B20")
const COLOR_CARD: Color = Color("#14151B")
const COLOR_AMBER: Color = Color("#F4A236")
const COLOR_CYAN: Color = Color("#C89B4B")
const COLOR_RED: Color = Color(0.92, 0.32, 0.34, 1.0)
const COLOR_EMERALD: Color = Color(0.38, 0.88, 0.56, 1.0)

# Level 1–8 board blueprints: mines, count of 2x shards, count of 3x shards (rest are 1x)
const LEVEL_CONFIGS: Array[Dictionary] = [
	{ "mines": 6,  "twos": 3, "threes": 1 }, # Lv. 1 (24)
	{ "mines": 7,  "twos": 4, "threes": 2 }, # Lv. 2 (144)
	{ "mines": 8,  "twos": 5, "threes": 2 }, # Lv. 3 (288)
	{ "mines": 8,  "twos": 3, "threes": 4 }, # Lv. 4 (648)
	{ "mines": 10, "twos": 4, "threes": 4 }, # Lv. 5 (1296)
	{ "mines": 10, "twos": 2, "threes": 6 }, # Lv. 6 (2916)
	{ "mines": 10, "twos": 4, "threes": 5 }, # Lv. 7 (3888)
	{ "mines": 10, "twos": 3, "threes": 6 }, # Lv. 8 (5832)
]

@export var pixel_font: Font
@export var auto_save_on_bank: bool = true

var current_level: int = 1
var round_pot: int = 0
var tiles_flipped: int = 0
var multipliers_remaining: int = 0
var round_active: bool = false

var _board: Array[int] = []            # 25 ints: 0 (mine), 1, 2, 3
var _flipped: Array[bool] = []         # 25 bools
var _memos: Array[int] = []            # 25 MemoState ints
var _focused_idx: int = 0

var _root: Control = null
var _panel: PanelContainer = null
var _flash_overlay: ColorRect = null
var _burst_particles: CPUParticles2D = null
var _level_lbl: Label = null
var _pot_lbl: Label = null
var _total_tokens_lbl: Label = null
var _rem_lbl: Label = null
var _status_lbl: Label = null
var _bank_btn: Button = null
var _next_btn: Button = null
var _quit_btn: Button = null
var _tile_nodes: Array[_AmberFlipTile] = []
var _row_readouts: Array[_EdgeReadout] = []
var _col_readouts: Array[_EdgeReadout] = []
var _panel_base_pos: Vector2 = Vector2.ZERO
var _shake_time: float = 0.0


func _init(font: Font = null) -> void:
	pixel_font = font
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.push_modal_overlay(self)
	_build_ui()
	if GameState != null and not GameState.tokens_changed.is_connected(_on_tokens_changed):
		GameState.tokens_changed.connect(_on_tokens_changed)
	start_round()


func _exit_tree() -> void:
	if GameState != null and GameState.tokens_changed.is_connected(_on_tokens_changed):
		GameState.tokens_changed.disconnect(_on_tokens_changed)


func _process(delta: float) -> void:
	if _shake_time > 0.0 and is_instance_valid(_panel):
		if TrainerSettings != null and not TrainerSettings.screen_shake_enabled:
			_shake_time = 0.0
			_panel.position = _panel_base_pos
			return
		_shake_time = maxf(0.0, _shake_time - delta)
		if _shake_time > 0.0:
			var mag: float = _shake_time * 18.0
			_panel.position = _panel_base_pos + Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
		else:
			_panel.position = _panel_base_pos


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
		return

	# Memo pin cycling: Keyboard M or Gamepad X
	var memo_pressed := false
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_M:
			memo_pressed = true
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed and jb.button_index == JOY_BUTTON_X:
			memo_pressed = true

	if memo_pressed and round_active:
		get_viewport().set_input_as_handled()
		var r: int = _focused_idx / GRID_SIZE
		var c: int = _focused_idx % GRID_SIZE
		cycle_memo(r, c)


func start_round(level_override: int = -1, forced_board: Array[int] = []) -> void:
	var lv: int = level_override if level_override > 0 else (GameState.amber_flip_level if GameState != null else 1)
	current_level = clampi(lv, 1, LEVEL_CONFIGS.size())
	round_pot = 0
	tiles_flipped = 0
	round_active = true

	_board.clear()
	_flipped.clear()
	_memos.clear()

	if forced_board.size() == GRID_SIZE * GRID_SIZE:
		for v in forced_board:
			_board.append(clampi(v, 0, 3))
	else:
		var cfg: Dictionary = LEVEL_CONFIGS[current_level - 1]
		var mines: int = int(cfg["mines"])
		var twos: int = int(cfg["twos"])
		var threes: int = int(cfg["threes"])
		var ones: int = maxi(0, GRID_SIZE * GRID_SIZE - mines - twos - threes)
		for _i in range(mines):
			_board.append(0)
		for _i in range(twos):
			_board.append(2)
		for _i in range(threes):
			_board.append(3)
		for _i in range(ones):
			_board.append(1)
		_board.shuffle()

	multipliers_remaining = 0
	for i in range(GRID_SIZE * GRID_SIZE):
		_flipped.append(false)
		_memos.append(MemoState.NONE)
		if _board[i] >= 2:
			multipliers_remaining += 1

	_refresh_grid_and_readouts()
	_refresh_hud()
	_set_status("Deduce safe Amber Shards! Avoid Volcanic Mines (loses round pot!).", COLOR_CYAN)
	if is_instance_valid(_next_btn):
		_next_btn.visible = false
	_wire_focus()
	round_started.emit(current_level, multipliers_remaining)


func get_board_values() -> Array[int]:
	return _board.duplicate()


func get_row_summary(row: int) -> Dictionary:
	var pts: int = 0
	var mines: int = 0
	if row >= 0 and row < GRID_SIZE:
		for col in range(GRID_SIZE):
			var v: int = _board[row * GRID_SIZE + col]
			if v == 0:
				mines += 1
			else:
				pts += v
	return { "points": pts, "mines": mines }


func get_col_summary(col: int) -> Dictionary:
	var pts: int = 0
	var mines: int = 0
	if col >= 0 and col < GRID_SIZE:
		for row in range(GRID_SIZE):
			var v: int = _board[row * GRID_SIZE + col]
			if v == 0:
				mines += 1
			else:
				pts += v
	return { "points": pts, "mines": mines }


func cycle_memo(row: int, col: int) -> int:
	if not round_active or row < 0 or row >= GRID_SIZE or col < 0 or col >= GRID_SIZE:
		return MemoState.NONE
	var idx: int = row * GRID_SIZE + col
	if _flipped[idx]:
		return MemoState.NONE
	_memos[idx] = (_memos[idx] + 1) % 5
	if idx < _tile_nodes.size():
		_tile_nodes[idx].set_tile_state(false, _board[idx], _memos[idx])
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.0, 1.18)
	memo_cycled.emit(row, col, _memos[idx])
	return _memos[idx]


func flip_tile(row: int, col: int) -> Dictionary:
	if not round_active or row < 0 or row >= GRID_SIZE or col < 0 or col >= GRID_SIZE:
		return { "ok": false, "reason": "inactive_or_oob" }
	var idx: int = row * GRID_SIZE + col
	if _flipped[idx]:
		return { "ok": false, "reason": "already_flipped" }

	_flipped[idx] = true
	_memos[idx] = MemoState.NONE
	var val: int = _board[idx]
	if idx < _tile_nodes.size():
		_tile_nodes[idx].set_tile_state(true, val, MemoState.NONE)
		_tile_nodes[idx].play_flip_tween()

	if val == 0:
		# Hit Volcanic Mine!
		round_active = false
		var lost_pot: int = round_pot
		round_pot = 0
		var next_lv: int = current_level
		if tiles_flipped < 3:
			next_lv = clampi(maxi(1, tiles_flipped), 1, current_level)
		if GameState != null:
			GameState.set_amber_flip_level(next_lv, auto_save_on_bank)
		_reveal_entire_board()
		_trigger_mine_fx()
		if AudioManager != null:
			AudioManager.play_sfx("hit_super_effective", 0.0, 0.78)
		_set_status("VOLCANIC MINE! Lost %d pot. Level -> Lv.%d" % [lost_pot, next_lv], COLOR_RED)
		if is_instance_valid(_next_btn):
			_next_btn.visible = true
			_next_btn.text = "PLAY LV.%d" % next_lv
		_refresh_hud()
		_wire_focus()
		if is_instance_valid(_next_btn):
			_next_btn.grab_focus()
		tile_flipped.emit(row, col, 0, 0)
		round_lost.emit(current_level, lost_pot, next_lv)
		return { "ok": true, "value": 0, "outcome": "mine", "pot": 0, "next_level": next_lv }

	# Safe Amber Shard (1x, 2x, 3x)
	tiles_flipped += 1
	round_pot = val if round_pot <= 0 else (round_pot * val)
	if val >= 2:
		multipliers_remaining = maxi(0, multipliers_remaining - 1)

	if AudioManager != null:
		var pitch := 1.0 if val == 1 else (1.16 if val == 2 else 1.32)
		AudioManager.play_sfx("ui_confirm", 0.0, pitch)

	tile_flipped.emit(row, col, val, round_pot)

	if multipliers_remaining <= 0:
		# Cleared all 2x/3x tiles — Round Clear!
		round_active = false
		var payout: int = round_pot
		var next_lv: int = clampi(current_level + 1, 1, LEVEL_CONFIGS.size())
		if GameState != null:
			GameState.add_tokens(payout, false)
			GameState.set_amber_flip_level(next_lv, auto_save_on_bank)
		_reveal_entire_board()
		_trigger_win_fx()
		if AudioManager != null:
			AudioManager.play_jingle("item_get")
		_set_status("BOARD CLEAR! Banked +%d TOKENS! Advanced to Lv.%d!" % [payout, next_lv], COLOR_EMERALD)
		if is_instance_valid(_next_btn):
			_next_btn.visible = true
			_next_btn.text = "NEXT LV.%d" % next_lv
		_refresh_hud()
		_wire_focus()
		if is_instance_valid(_next_btn):
			_next_btn.grab_focus()
		round_won.emit(current_level, payout, next_lv)
		return { "ok": true, "value": val, "outcome": "won", "pot": payout, "next_level": next_lv }

	_set_status("AMBER x%d! Pot: %d TKN  (%d bonus shards left)" % [val, round_pot, multipliers_remaining], COLOR_AMBER if val >= 2 else COLOR_CYAN)
	_refresh_hud()
	return { "ok": true, "value": val, "outcome": "safe", "pot": round_pot }


func bank_and_quit() -> int:
	if not round_active or tiles_flipped <= 0 or round_pot <= 0:
		return 0
	var payout: int = round_pot
	round_active = false
	round_pot = 0
	if GameState != null:
		GameState.add_tokens(payout, auto_save_on_bank)
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.0, 1.25)
	tokens_banked.emit(payout)
	closed.emit()
	queue_free()
	return payout


func close() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel")
	closed.emit()
	queue_free()


func _reveal_entire_board() -> void:
	for i in range(GRID_SIZE * GRID_SIZE):
		if i < _tile_nodes.size():
			_tile_nodes[i].set_tile_state(true, _board[i], MemoState.NONE, not _flipped[i])


func _trigger_mine_fx() -> void:
	if is_instance_valid(_panel):
		_panel_base_pos = _panel.position
		_shake_time = 0.28
	if is_instance_valid(_flash_overlay):
		_flash_overlay.color = Color(1.0, 0.16, 0.18, 0.42)
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(_flash_overlay, "color:a", 0.0, 0.34).set_trans(Tween.TRANS_SINE)
	if is_instance_valid(_burst_particles):
		_burst_particles.color = COLOR_RED
		_burst_particles.restart()
		_burst_particles.emitting = true


func _trigger_win_fx() -> void:
	if is_instance_valid(_flash_overlay):
		_flash_overlay.color = Color(1.0, 0.78, 0.22, 0.28)
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(_flash_overlay, "color:a", 0.0, 0.38).set_trans(Tween.TRANS_SINE)
	if is_instance_valid(_burst_particles):
		_burst_particles.color = COLOR_AMBER
		_burst_particles.restart()
		_burst_particles.emitting = true


func _on_tokens_changed(_new_total: int) -> void:
	_refresh_hud()


func _refresh_grid_and_readouts() -> void:
	for i in range(mini(_tile_nodes.size(), GRID_SIZE * GRID_SIZE)):
		_tile_nodes[i].set_tile_state(_flipped[i], _board[i], _memos[i])
	for r in range(GRID_SIZE):
		if r < _row_readouts.size():
			var s := get_row_summary(r)
			_row_readouts[r].set_counts(int(s["points"]), int(s["mines"]))
	for c in range(GRID_SIZE):
		if c < _col_readouts.size():
			var s := get_col_summary(c)
			_col_readouts[c].set_counts(int(s["points"]), int(s["mines"]))


func _refresh_hud() -> void:
	if is_instance_valid(_level_lbl):
		_level_lbl.text = "AMBER FLIP — LV.%d" % current_level
	if is_instance_valid(_pot_lbl):
		_pot_lbl.text = "ROUND POT: %d" % round_pot
	if is_instance_valid(_total_tokens_lbl):
		var total_t: int = GameState.game_tokens if GameState != null else 0
		_total_tokens_lbl.text = "TOKENS: %d" % total_t
	if is_instance_valid(_rem_lbl):
		_rem_lbl.text = "2x/3x LEFT: %d" % multipliers_remaining
	if is_instance_valid(_bank_btn):
		var was_disabled: bool = _bank_btn.disabled
		var can_bank: bool = round_active and tiles_flipped >= 1 and round_pot > 0
		_bank_btn.disabled = not can_bank
		_bank_btn.text = "BANK +%d & QUIT" % round_pot if can_bank else "BANK & QUIT"
		if was_disabled != _bank_btn.disabled:
			_wire_focus()


func _set_status(msg: String, col: Color) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)


func _wire_focus() -> void:
	var grid_ctrls: Array[Control] = []
	for t in _tile_nodes:
		grid_ctrls.append(t)
	UIFocusHelper.ensure_focus_mode_all(grid_ctrls)
	UIFocusHelper.wire_grid(grid_ctrls, GRID_SIZE, false)

	var side_ctrls: Array[Control] = []
	if is_instance_valid(_next_btn) and _next_btn.visible:
		side_ctrls.append(_next_btn)
	if is_instance_valid(_bank_btn) and not _bank_btn.disabled:
		side_ctrls.append(_bank_btn)
	if is_instance_valid(_quit_btn):
		side_ctrls.append(_quit_btn)
	UIFocusHelper.ensure_focus_mode_all(side_ctrls)
	UIFocusHelper.wire_vertical_list(side_ctrls, true)

	# Connect right column of grid <-> side action buttons cleanly
	if not side_ctrls.is_empty():
		var first_side: Control = side_ctrls[0]
		for r in range(GRID_SIZE):
			var right_tile: Control = _tile_nodes[r * GRID_SIZE + (GRID_SIZE - 1)]
			right_tile.focus_neighbor_right = first_side.get_path()
		for sb in side_ctrls:
			sb.focus_neighbor_left = _tile_nodes[GRID_SIZE - 1].get_path()

	if round_active and not _tile_nodes.is_empty():
		_tile_nodes[clampi(_focused_idx, 0, _tile_nodes.size() - 1)].grab_focus()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "AmberFlipRoot"
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.02, 0.03, 0.05, 0.78)
	_root.add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "AmberFlipCabinet"
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.custom_minimum_size = Vector2(368.0, 224.0)
	_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(10, 8, true))
	center.add_child(_panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 3)
	_panel.add_child(outer)

	# Header Row
	var header := HBoxContainer.new()
	outer.add_child(header)

	_level_lbl = Label.new()
	_level_lbl.name = "LevelLabel"
	_level_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(_level_lbl, 8, COLOR_AMBER)
	header.add_child(_level_lbl)

	_total_tokens_lbl = Label.new()
	_total_tokens_lbl.name = "TotalTokensLabel"
	_total_tokens_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(_total_tokens_lbl, 7, COLOR_CYAN)
	header.add_child(_total_tokens_lbl)

	# Main Split: 6x6 Grid (left) + Side HUD & Actions (right)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	outer.add_child(body)

	var grid := GridContainer.new()
	grid.columns = GRID_SIZE + 1
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	body.add_child(grid)

	_tile_nodes.clear()
	_row_readouts.clear()
	_col_readouts.clear()

	for r in range(GRID_SIZE):
		for c in range(GRID_SIZE):
			var tile := _AmberFlipTile.new()
			tile.name = "Tile_%d_%d" % [r, c]
			tile.custom_minimum_size = Vector2(25.0, 25.0)
			tile.pixel_font = pixel_font
			var cr := r
			var cc := c
			tile.pressed.connect(func() -> void: flip_tile(cr, cc))
			tile.right_clicked.connect(func() -> void: cycle_memo(cr, cc))
			tile.focus_entered.connect(func() -> void:
				_focused_idx = cr * GRID_SIZE + cc
				if AudioManager != null:
					AudioManager.play_sfx("ui_cursor", 0.0, 1.02)
			)
			grid.add_child(tile)
			_tile_nodes.append(tile)

		var row_r := _EdgeReadout.new()
		row_r.name = "RowReadout_%d" % r
		row_r.custom_minimum_size = Vector2(25.0, 25.0)
		row_r.pixel_font = pixel_font
		grid.add_child(row_r)
		_row_readouts.append(row_r)

	for c in range(GRID_SIZE):
		var col_r := _EdgeReadout.new()
		col_r.name = "ColReadout_%d" % c
		col_r.custom_minimum_size = Vector2(25.0, 25.0)
		col_r.pixel_font = pixel_font
		grid.add_child(col_r)
		_col_readouts.append(col_r)

	# Bottom-right corner badge (Amber/Mine legend)
	var corner := PanelContainer.new()
	corner.custom_minimum_size = Vector2(25.0, 25.0)
	corner.add_theme_stylebox_override("panel", _make_box(COLOR_CARD, COLOR_CYAN.darkened(0.45), 1, 2))
	var c_lbl := Label.new()
	c_lbl.text = "◆PTS\n✕MINE"
	c_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(c_lbl, 5, Color(0.76, 0.88, 0.96))
	corner.add_child(c_lbl)
	grid.add_child(corner)

	# Right Side Panel: Pot, Remaining, Actions, Prompts
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 5)
	body.add_child(side)

	var stats_panel := PanelContainer.new()
	stats_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(6, 5, Color("#8C6239")))
	side.add_child(stats_panel)

	var st_vbox := VBoxContainer.new()
	st_vbox.add_theme_constant_override("separation", 3)
	stats_panel.add_child(st_vbox)

	_pot_lbl = Label.new()
	_pot_lbl.name = "PotLabel"
	_style_label(_pot_lbl, 8, COLOR_AMBER)
	st_vbox.add_child(_pot_lbl)

	_rem_lbl = Label.new()
	_rem_lbl.name = "RemainingLabel"
	_style_label(_rem_lbl, 6, COLOR_EMERALD)
	st_vbox.add_child(_rem_lbl)

	var rule_lbl := Label.new()
	rule_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule_lbl.text = "2x & 3x multiply pot.\nClear all bonus shards to level up!"
	_style_label(rule_lbl, 6, Color(0.76, 0.84, 0.92))
	st_vbox.add_child(rule_lbl)

	_next_btn = Button.new()
	_next_btn.name = "NextRoundButton"
	_next_btn.text = "NEXT BOARD"
	_next_btn.custom_minimum_size = Vector2(0.0, 20.0)
	_next_btn.visible = false
	MesozoicUIStyle.style_bronze_button(_next_btn, pixel_font, 7, true)
	_next_btn.pressed.connect(func() -> void: start_round())
	side.add_child(_next_btn)

	_bank_btn = Button.new()
	_bank_btn.name = "BankQuitButton"
	_bank_btn.text = "BANK & QUIT"
	_bank_btn.custom_minimum_size = Vector2(0.0, 20.0)
	MesozoicUIStyle.style_bronze_button(_bank_btn, pixel_font, 7, true)
	_bank_btn.pressed.connect(bank_and_quit)
	side.add_child(_bank_btn)

	_quit_btn = Button.new()
	_quit_btn.name = "QuitButton"
	_quit_btn.text = "EXIT CABINET"
	_quit_btn.custom_minimum_size = Vector2(0.0, 18.0)
	MesozoicUIStyle.style_bronze_button(_quit_btn, pixel_font, 7, false, true)
	_quit_btn.pressed.connect(close)
	side.add_child(_quit_btn)

	# Prompt Pills
	var pills := VBoxContainer.new()
	pills.add_theme_constant_override("separation", 2)
	side.add_child(pills)

	var flip_pill := InputPromptPill.new()
	flip_pill.configure("ui_accept", "FLIP TILE", COLOR_AMBER, "ENTER", "A", true, pixel_font)
	pills.add_child(flip_pill)

	var memo_pill := InputPromptPill.new()
	memo_pill.configure("open_map", "MEMO PIN", COLOR_CYAN, "M / R-CLK", "X", true, pixel_font)
	pills.add_child(memo_pill)

	# Status Footer
	_status_lbl = Label.new()
	_status_lbl.name = "StatusLabel"
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_status_lbl, 6, COLOR_CYAN)
	outer.add_child(_status_lbl)

	# Flash & Particle FX Overlay
	_flash_overlay = ColorRect.new()
	_flash_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_overlay.color = Color(1.0, 0.0, 0.0, 0.0)
	_root.add_child(_flash_overlay)

	_burst_particles = CPUParticles2D.new()
	_burst_particles.position = Vector2(192.0, 120.0)
	_burst_particles.one_shot = true
	_burst_particles.explosiveness = 0.90
	_burst_particles.emitting = false
	_burst_particles.amount = 28
	_burst_particles.lifetime = 0.55
	_burst_particles.spread = 180.0
	_burst_particles.gravity = Vector2(0.0, 120.0)
	_burst_particles.initial_velocity_min = 42.0
	_burst_particles.initial_velocity_max = 115.0
	_burst_particles.scale_amount_min = 2.0
	_burst_particles.scale_amount_max = 3.5
	_burst_particles.color = COLOR_AMBER
	_root.add_child(_burst_particles)


func _style_label(lbl: Label, size: int, col: Color) -> void:
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)


func _style_button(btn: Button, bg: Color, border: Color) -> void:
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.add_theme_font_size_override("font_size", 6)
	btn.add_theme_color_override("font_color", Color(0.96, 0.97, 1.0))
	btn.add_theme_color_override("font_hover_color", COLOR_AMBER)
	btn.add_theme_color_override("font_focus_color", COLOR_AMBER)
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_stylebox_override("normal", _make_box(bg, border.darkened(0.25), 1, 3))
	btn.add_theme_stylebox_override("hover", _make_box(bg.lightened(0.10), COLOR_AMBER, 2, 3))
	btn.add_theme_stylebox_override("focus", _make_box(bg.lightened(0.14), COLOR_CYAN, 2, 3))
	btn.add_theme_stylebox_override("pressed", _make_box(bg.darkened(0.14), COLOR_AMBER, 2, 3))
	btn.add_theme_stylebox_override("disabled", _make_box(Color(0.08, 0.09, 0.12, 0.65), Color(0.24, 0.28, 0.34), 1, 3))


func _make_box(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = false
	return sb


class _AmberFlipTile extends Button:
	signal right_clicked

	var is_flipped: bool = false
	var value: int = 1
	var memo: int = 0
	var dimmed: bool = false
	var pixel_font: Font

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		flat = true
		text = ""
		focus_mode = Control.FOCUS_ALL

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
				accept_event()
				right_clicked.emit()

	func set_tile_state(p_flipped: bool, p_value: int, p_memo: int, p_dimmed: bool = false) -> void:
		is_flipped = p_flipped
		value = p_value
		memo = p_memo
		dimmed = p_dimmed
		queue_redraw()

	func play_flip_tween() -> void:
		pivot_offset = size * 0.5
		scale = Vector2(0.15, 1.0)
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(self, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		var font := pixel_font if pixel_font != null else ThemeDB.fallback_font
		var focused := has_focus() or is_hovered()
		var alpha := 0.55 if dimmed else 1.0

		if not is_flipped:
			# Carved basalt-and-bronze stone tablet with beveled rim & etched amber diamond inlay
			draw_rect(rect, Color("#171E2B"))
			draw_rect(rect.grow(-2.0), Color("#1E2838"))
			draw_line(Vector2(1, 1), Vector2(size.x - 2, 1), Color("#364B66"), 1.0)
			draw_line(Vector2(1, 1), Vector2(1, size.y - 2), Color("#364B66"), 1.0)
			draw_line(Vector2(1, size.y - 2), Vector2(size.x - 2, size.y - 2), Color("#0C1018"), 1.0)
			draw_line(Vector2(size.x - 2, 1), Vector2(size.x - 2, size.y - 2), Color("#0C1018"), 1.0)
			var bcol := Color("#F4A236") if focused else Color("#7A5B36")
			draw_rect(rect, bcol, false, 2.0 if focused else 1.0)

			# Memo Pin Badge (Mine, 1, 2, 3)
			if memo != 0:
				var m_txt := "✕" if memo == 1 else str(memo - 1)
				var m_col := Color(1.0, 0.34, 0.38) if memo == 1 else (Color(0.68, 0.90, 1.0) if memo == 2 else Color(1.0, 0.78, 0.24))
				draw_rect(Rect2(4, 4, size.x - 8, size.y - 8), Color(m_col.r, m_col.g, m_col.b, 0.20))
				draw_string(font, Vector2(0, size.y * 0.68), m_txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, 9, m_col)
			else:
				var c := size * 0.5
				var inlay := PackedVector2Array([
					c + Vector2(0, -4.5), c + Vector2(4.5, 0), c + Vector2(0, 4.5), c + Vector2(-4.5, 0),
				])
				draw_colored_polygon(inlay, Color(0.88, 0.64, 0.28, 0.24 if not focused else 0.42))
				draw_polyline(inlay + PackedVector2Array([inlay[0]]), Color(0.95, 0.74, 0.36, 0.45 if not focused else 0.85), 1.0)
				draw_rect(Rect2(c.x - 1.0, c.y - 1.0, 2.0, 2.0), Color("#FFE288") if focused else Color("#7A6848"))
			return

		# Flipped Tile
		if value == 0:
			draw_rect(rect, Color(0.26, 0.06, 0.08, alpha))
			draw_rect(rect, Color(1.0, 0.28, 0.32, alpha), false, 1.5)
			var c := size * 0.5
			draw_circle(c, 6.5, Color(1.0, 0.26, 0.24, alpha))
			draw_circle(c, 3.0, Color(1.0, 0.82, 0.30, alpha))
			for a_i in range(4):
				var ang := float(a_i) * PI * 0.5
				draw_line(c + Vector2(cos(ang), sin(ang)) * 5.0, c + Vector2(cos(ang), sin(ang)) * 9.0, Color(1.0, 0.55, 0.32, alpha), 1.5)
		else:
			var bg := Color(0.08, 0.15, 0.22, alpha) if value == 1 else (Color(0.20, 0.16, 0.06, alpha) if value == 2 else Color(0.28, 0.14, 0.04, alpha))
			var border := Color(0.32, 0.84, 0.96, alpha) if value == 1 else (Color(1.0, 0.72, 0.18, alpha) if value == 2 else Color(1.0, 0.92, 0.36, alpha))
			draw_rect(rect, bg)
			draw_rect(rect, border, false, 2.0 if value >= 2 else 1.0)
			# Procedural Amber Crystal facet behind number
			var c := size * 0.5
			var diamond := PackedVector2Array([
				c + Vector2(0, -8), c + Vector2(7, 0), c + Vector2(0, 8), c + Vector2(-7, 0)
			])
			draw_colored_polygon(diamond, Color(border.r, border.g, border.b, 0.22 * alpha))
			draw_string(font, Vector2(0, size.y * 0.70), "x%d" % value, HORIZONTAL_ALIGNMENT_CENTER, size.x, 8, border)


class _EdgeReadout extends Control:
	var points: int = 0
	var mines: int = 0
	var pixel_font: Font

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_counts(p_points: int, p_mines: int) -> void:
		points = p_points
		mines = p_mines
		queue_redraw()

	func _draw() -> void:
		var font := pixel_font if pixel_font != null else ThemeDB.fallback_font
		var half_h := size.y * 0.5
		# Top half: Total Amber Points
		draw_rect(Rect2(0, 0, size.x, half_h), Color(0.18, 0.13, 0.05, 0.96))
		draw_rect(Rect2(0, 0, size.x, half_h), Color(1.0, 0.69, 0.125, 0.9), false, 1.0)
		draw_string(font, Vector2(0, half_h - 2.0), "%02d" % points, HORIZONTAL_ALIGNMENT_CENTER, size.x, 7, Color(1.0, 0.86, 0.36))
		# Bottom half: Volcanic Mine Count with crisp pixel bomb/mine emblem
		draw_rect(Rect2(0, half_h, size.x, half_h), Color(0.22, 0.06, 0.08, 0.96))
		draw_rect(Rect2(0, half_h, size.x, half_h), Color(0.98, 0.32, 0.36, 0.9), false, 1.0)
		var mc := Vector2(6.5, half_h + half_h * 0.5 + 0.5)
		draw_circle(mc, 3.0, Color("#241214"))
		draw_circle(mc, 2.2, Color("#E63838"))
		draw_rect(Rect2(mc.x - 0.8, mc.y - 0.8, 1.6, 1.6), Color("#FFD25C"))
		draw_rect(Rect2(mc.x - 0.5, mc.y - 4.0, 1.5, 1.5), Color("#FFF2A0"))
		draw_string(font, Vector2(10.0, size.y - 2.5), str(mines), HORIZONTAL_ALIGNMENT_CENTER, size.x - 10.0, 7, Color(1.0, 0.72, 0.72))
