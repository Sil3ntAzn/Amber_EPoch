class_name ConduitSlotsPopup
extends CanvasLayer

## Gen 5 Paleo-Tech 3-Reel Pixel Slot Machine: CONDUIT SLOTS (res://ui/minigames/conduit_slots_popup.gd).
## Features:
##  - 5 distinct procedurally drawn Paleo-Tech pixel symbols (_draw()):
##      0: Amber Shard, 1: Cyan Conduit, 2: Fossil Skull, 3: Starter Crest, 4: 777 Apex
##  - 3 independent scrolling vertical reels with crisp mechanical stop clicks + bounce tweens.
##  - Betting 1 / 2 / 3 Tokens highlighting 1 center line, 3 horizontal lines, or 3 horizontal + 2 diagonals.
##  - Timing-based stops via ui_accept (sequential) or keys 1 / 2 / 3 (direct reel stop).
##  - Triple 777 Apex triggers PRIMAL FEVER MODE: 5 free high-odds spins, 1.5x payouts, and pulsing border.
##  - Wired with UIFocusHelper and InputPromptPill.

signal spin_started(bet: int, is_fever_spin: bool)
signal reel_stopped(reel_index: int, center_symbol: int)
signal spin_resolved(payout: int, winning_lines: Array[int], triggered_fever: bool)
signal fever_mode_changed(active: bool, spins_left: int)
signal closed

enum SymbolId { AMBER_SHARD, CYAN_CONDUIT, FOSSIL_SKULL, STARTER_CREST, APEX_777 }

const COLOR_OBSIDIAN: Color = Color("#1A1B20")
const COLOR_CARD: Color = Color("#14151B")
const COLOR_AMBER: Color = Color("#F4A236")
const COLOR_CYAN: Color = Color("#C89B4B")
const COLOR_EMERALD: Color = Color(0.38, 0.88, 0.56, 1.0)
const COLOR_RED: Color = Color(0.92, 0.34, 0.36, 1.0)

const REEL_STRIPS: Array[Array] = [
	[0, 1, 2, 0, 3, 1, 4, 0, 2, 1, 3, 2],
	[1, 0, 3, 2, 0, 4, 1, 2, 0, 3, 1, 0],
	[2, 1, 0, 4, 1, 3, 0, 2, 1, 0, 3, 2],
]

# Base 3-of-a-kind token payouts per winning line
const PAYOUTS_3_OF_KIND: Dictionary = {
	SymbolId.AMBER_SHARD:   12,
	SymbolId.CYAN_CONDUIT:  20,
	SymbolId.FOSSIL_SKULL:  35,
	SymbolId.STARTER_CREST: 60,
	SymbolId.APEX_777:      150,
}

# Payline definitions: 3 entries of row offset (-1 = top, 0 = center, +1 = bottom)
# Line 0: Center (Bet >= 1)
# Line 1: Top    (Bet >= 2)
# Line 2: Bottom (Bet >= 2)
# Line 3: Diag \ (Bet >= 3)
# Line 4: Diag / (Bet >= 3)
const PAYLINE_OFFSETS: Array[Array] = [
	[0, 0, 0],
	[-1, -1, -1],
	[1, 1, 1],
	[-1, 0, 1],
	[1, 0, -1],
]

const FEVER_FREE_SPINS: int = 5
const FEVER_PAYOUT_MULT: float = 1.5

@export var pixel_font: Font
@export var auto_save_on_payout: bool = true

var current_bet: int = 1
var is_spinning: bool = false
var fever_spins_left: int = 0
var last_payout: int = 0

var _reel_spinning: Array[bool] = [false, false, false]
var _reel_positions: Array[float] = [0.0, 2.0, 4.0]  # Continuous index into REEL_STRIPS[i]
var _reel_speeds: Array[float] = [13.5, 15.2, 17.0]
var _reel_bounce: Array[float] = [0.0, 0.0, 0.0]
var _forced_stops: Array[int] = []                   # Optional deterministic center strip indices
var _winning_lines: Array[int] = []
var _is_current_spin_fever: bool = false
var _fever_pulse_t: float = 0.0

var _root: Control = null
var _panel: PanelContainer = null
var _cabinet_border_sb: StyleBoxFlat = null
var _reels_view: _SlotsReelViewport = null
var _tokens_lbl: Label = null
var _bet_lbl: Label = null
var _fever_lbl: Label = null
var _status_lbl: Label = null
var _spin_btn: Button = null
var _bet_buttons: Array[Button] = []
var _stop_buttons: Array[Button] = []
var _close_btn: Button = null
var _win_particles: CPUParticles2D = null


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
	set_bet(1, false)
	_refresh_hud()
	_wire_focus()


func _exit_tree() -> void:
	if GameState != null and GameState.tokens_changed.is_connected(_on_tokens_changed):
		GameState.tokens_changed.disconnect(_on_tokens_changed)


func _process(delta: float) -> void:
	var dirty := false
	for i in range(3):
		if _reel_spinning[i]:
			var strip_len: float = float(REEL_STRIPS[i].size())
			_reel_positions[i] = fmod(_reel_positions[i] + _reel_speeds[i] * delta, strip_len)
			dirty = true
		if absf(_reel_bounce[i]) > 0.01:
			_reel_bounce[i] = move_toward(_reel_bounce[i], 0.0, delta * 24.0)
			dirty = true

	if fever_spins_left > 0 or _is_current_spin_fever:
		_fever_pulse_t += delta * 6.5
		if _cabinet_border_sb != null:
			var mix_f: float = 0.5 + 0.5 * sin(_fever_pulse_t)
			_cabinet_border_sb.border_color = COLOR_AMBER.lerp(COLOR_CYAN, mix_f)
		dirty = true

	if dirty and is_instance_valid(_reels_view):
		_reels_view.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
		return

	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_1 and _reel_spinning[0]:
				get_viewport().set_input_as_handled()
				stop_reel(0)
				return
			if k.keycode == KEY_2 and _reel_spinning[1]:
				get_viewport().set_input_as_handled()
				stop_reel(1)
				return
			if k.keycode == KEY_3 and _reel_spinning[2]:
				get_viewport().set_input_as_handled()
				stop_reel(2)
				return
			if k.keycode == KEY_SPACE:
				get_viewport().set_input_as_handled()
				if is_spinning:
					stop_next_reel()
				else:
					spin()
				return


func set_bet(amount: int, play_sfx: bool = true) -> void:
	if is_spinning:
		return
	current_bet = clampi(amount, 1, 3)
	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.0, 1.0 + float(current_bet) * 0.08)
	_refresh_hud()
	if is_instance_valid(_reels_view):
		_reels_view.queue_redraw()


func get_active_payline_count() -> int:
	if current_bet <= 1:
		return 1
	if current_bet == 2:
		return 3
	return 5


func get_symbol_at(reel_idx: int, row_offset: int) -> int:
	var strip: Array = REEL_STRIPS[clampi(reel_idx, 0, 2)]
	var sz: int = strip.size()
	var center_idx: int = int(round(_reel_positions[reel_idx])) % sz
	var target_idx: int = (center_idx + row_offset + sz) % sz
	return int(strip[target_idx])


func spin(forced_stops: Array[int] = []) -> bool:
	if is_spinning:
		return stop_next_reel()

	var is_fever: bool = fever_spins_left > 0
	if is_fever:
		fever_spins_left -= 1
		current_bet = 3 # Fever spins unlock all 5 paylines for free!
		fever_mode_changed.emit(fever_spins_left > 0, fever_spins_left)
	else:
		if GameState != null and not GameState.spend_tokens(current_bet, false):
			if AudioManager != null:
				AudioManager.play_sfx("ui_cancel")
			_set_status("NEED %d TOKEN(S) TO SPIN! Visit the Token Desk." % current_bet, COLOR_RED)
			return false

	_is_current_spin_fever = is_fever
	_winning_lines.clear()
	last_payout = 0
	_forced_stops = forced_stops.duplicate()
	is_spinning = true
	for i in range(3):
		_reel_spinning[i] = true
		_reel_bounce[i] = 0.0

	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.0, 1.18 if is_fever else 0.95)
	_set_status(
		"PRIMAL FEVER FREE SPIN! Press [ENTER] or [1/2/3] to lock reels!" if is_fever else "REELS SPINNING! Press [ENTER] or [1/2/3] to stop!",
		COLOR_AMBER if is_fever else COLOR_CYAN
	)
	_refresh_hud()
	if is_instance_valid(_reels_view):
		_reels_view.queue_redraw()
	spin_started.emit(current_bet, is_fever)
	return true


func stop_next_reel() -> bool:
	for i in range(3):
		if _reel_spinning[i]:
			return stop_reel(i)
	return false


func stop_reel(reel_idx: int) -> bool:
	if reel_idx < 0 or reel_idx > 2 or not _reel_spinning[reel_idx]:
		return false

	_reel_spinning[reel_idx] = false
	var strip: Array = REEL_STRIPS[reel_idx]
	var sz: int = strip.size()

	if reel_idx < _forced_stops.size() and _forced_stops[reel_idx] >= 0:
		_reel_positions[reel_idx] = float(_forced_stops[reel_idx] % sz)
	else:
		var snapped: int = int(round(_reel_positions[reel_idx])) % sz
		# High-odds nudge during Primal Fever Mode toward matching earlier stopped reel or 777
		if _is_current_spin_fever and randf() < 0.42:
			var desired_sym: int = get_symbol_at(0, 0) if reel_idx > 0 else SymbolId.APEX_777
			for off in [0, 1, -1, 2]:
				var cand: int = (snapped + off + sz) % sz
				if int(strip[cand]) == desired_sym:
					snapped = cand
					break
		_reel_positions[reel_idx] = float(snapped)

	_reel_bounce[reel_idx] = 5.0
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.0, 0.96 + float(reel_idx) * 0.14)

	var center_sym: int = get_symbol_at(reel_idx, 0)
	reel_stopped.emit(reel_idx, center_sym)
	if is_instance_valid(_reels_view):
		_reels_view.queue_redraw()

	if not _reel_spinning[0] and not _reel_spinning[1] and not _reel_spinning[2]:
		_finish_spin()
	else:
		_refresh_hud()
	return true


func evaluate_paylines() -> Dictionary:
	var active_count: int = get_active_payline_count()
	var total_payout: int = 0
	var win_lines: Array[int] = []
	var hit_apex_777: bool = false

	for line_idx in range(active_count):
		var offsets: Array = PAYLINE_OFFSETS[line_idx]
		var s0: int = get_symbol_at(0, int(offsets[0]))
		var s1: int = get_symbol_at(1, int(offsets[1]))
		var s2: int = get_symbol_at(2, int(offsets[2]))
		if s0 == s1 and s1 == s2:
			var line_pay: int = int(PAYOUTS_3_OF_KIND.get(s0, 10))
			if _is_current_spin_fever:
				line_pay = int(round(float(line_pay) * FEVER_PAYOUT_MULT))
			total_payout += line_pay
			win_lines.append(line_idx)
			if s0 == SymbolId.APEX_777:
				hit_apex_777 = true
		elif s0 == SymbolId.AMBER_SHARD and s1 == SymbolId.AMBER_SHARD:
			# Friendly 2-Amber-Shard consolation match
			var mini_pay: int = 4 if not _is_current_spin_fever else 6
			total_payout += mini_pay
			win_lines.append(line_idx)

	return {
		"payout": total_payout,
		"winning_lines": win_lines,
		"triggered_fever": hit_apex_777,
	}


func close() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel")
	closed.emit()
	queue_free()


func _finish_spin() -> void:
	is_spinning = false
	var eval: Dictionary = evaluate_paylines()
	var payout: int = int(eval["payout"])
	var win_lines: Array[int] = eval["winning_lines"] as Array[int]
	var triggered_fever: bool = bool(eval["triggered_fever"])

	_winning_lines = win_lines
	last_payout = payout

	if triggered_fever:
		fever_spins_left += FEVER_FREE_SPINS
		fever_mode_changed.emit(true, fever_spins_left)
		EpochMedalManager.notify_event("slots_777", { "payout": payout })

	if payout > 0 and GameState != null:
		GameState.add_tokens(payout, auto_save_on_payout)

	if triggered_fever:
		if AudioManager != null:
			AudioManager.play_jingle("level_up")
		_trigger_win_particles(true)
		_set_status("★ 777 APEX JACKPOT! +%d TKN & PRIMAL FEVER (%d FREE SPINS)!" % [payout, fever_spins_left], COLOR_AMBER)
	elif payout > 0:
		if AudioManager != null:
			AudioManager.play_jingle("item_get")
		_trigger_win_particles(false)
		_set_status("CONDUIT MATCH! Won +%d TOKENS across %d line(s)!" % [payout, win_lines.size()], COLOR_EMERALD)
	else:
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, 0.88)
		_set_status("No match this spin. Adjust bet or spin again!", Color(0.74, 0.82, 0.90))

	if fever_spins_left <= 0:
		_is_current_spin_fever = false
		if _cabinet_border_sb != null:
			_cabinet_border_sb.border_color = COLOR_CYAN

	_refresh_hud()
	if is_instance_valid(_reels_view):
		_reels_view.queue_redraw()
	spin_resolved.emit(payout, win_lines, triggered_fever)


func _trigger_win_particles(is_jackpot: bool) -> void:
	if not is_instance_valid(_win_particles):
		return
	_win_particles.amount = 38 if is_jackpot else 20
	_win_particles.color = COLOR_AMBER if is_jackpot else COLOR_CYAN
	_win_particles.restart()
	_win_particles.emitting = true


func _on_tokens_changed(_new_total: int) -> void:
	_refresh_hud()


func _refresh_hud() -> void:
	var total_t: int = GameState.game_tokens if GameState != null else 0
	if is_instance_valid(_tokens_lbl):
		_tokens_lbl.text = "◆ TOKENS: %d" % total_t
	if is_instance_valid(_bet_lbl):
		_bet_lbl.text = "BET: %d TKN (%d LINE%s)" % [current_bet, get_active_payline_count(), "S" if get_active_payline_count() > 1 else ""]
	if is_instance_valid(_fever_lbl):
		var in_fever := fever_spins_left > 0 or _is_current_spin_fever
		_fever_lbl.visible = in_fever
		_fever_lbl.text = "✦ PRIMAL FEVER: %d FREE SPINS (1.5x PAYOUT!)" % fever_spins_left
	if is_instance_valid(_spin_btn):
		if is_spinning:
			_spin_btn.text = "STOP REEL"
		elif fever_spins_left > 0:
			_spin_btn.text = "FEVER SPIN (FREE)"
		else:
			_spin_btn.text = "SPIN (-%d TKN)" % current_bet

	for i in range(_bet_buttons.size()):
		var b: Button = _bet_buttons[i]
		if not is_instance_valid(b):
			continue
		var selected: bool = (i + 1 == current_bet)
		b.disabled = is_spinning
		b.add_theme_stylebox_override("normal", _make_box(
			Color(0.24, 0.17, 0.05) if selected else COLOR_CARD,
			COLOR_AMBER if selected else COLOR_CYAN.darkened(0.45),
			2 if selected else 1, 2
		))

	for i in range(_stop_buttons.size()):
		var sb: Button = _stop_buttons[i]
		if is_instance_valid(sb):
			sb.disabled = not _reel_spinning[i]


func _set_status(msg: String, col: Color) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)


func _wire_focus() -> void:
	var top_row: Array[Control] = []
	for b in _bet_buttons:
		top_row.append(b)
	var action_row: Array[Control] = []
	if is_instance_valid(_spin_btn):
		action_row.append(_spin_btn)
	for sb in _stop_buttons:
		action_row.append(sb)
	if is_instance_valid(_close_btn):
		action_row.append(_close_btn)

	UIFocusHelper.ensure_focus_mode_all(top_row)
	UIFocusHelper.ensure_focus_mode_all(action_row)
	UIFocusHelper.wire_horizontal_row(top_row, true)
	UIFocusHelper.wire_horizontal_row(action_row, true)
	if not top_row.is_empty() and not action_row.is_empty():
		for b in top_row:
			b.focus_neighbor_bottom = action_row[0].get_path()
		for a in action_row:
			a.focus_neighbor_top = top_row[0].get_path()
	if is_instance_valid(_spin_btn):
		_spin_btn.grab_focus()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "ConduitSlotsRoot"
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
	_panel.name = "ConduitSlotsCabinet"
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.custom_minimum_size = Vector2(356.0, 222.0)
	_cabinet_border_sb = null
	_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(10, 8, true))
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_panel.add_child(vbox)

	# Header
	var header := HBoxContainer.new()
	vbox.add_child(header)

	var title := Label.new()
	title.text = "CONDUIT SLOTS — PALEO-TECH 777"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 8, COLOR_AMBER)
	header.add_child(title)

	_tokens_lbl = Label.new()
	_tokens_lbl.name = "TokensLabel"
	_style_label(_tokens_lbl, 8, COLOR_CYAN)
	header.add_child(_tokens_lbl)

	# Fever Banner
	_fever_lbl = Label.new()
	_fever_lbl.name = "FeverLabel"
	_fever_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fever_lbl.visible = false
	_style_label(_fever_lbl, 7, COLOR_AMBER)
	vbox.add_child(_fever_lbl)

	# Main Middle: 3-Reel Procedural Viewport (left) + Payout Table (right)
	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 6)
	vbox.add_child(mid)

	_reels_view = _SlotsReelViewport.new()
	_reels_view.name = "SlotsReelViewport"
	_reels_view.owner_popup = self
	_reels_view.pixel_font = pixel_font
	_reels_view.custom_minimum_size = Vector2(214.0, 114.0)
	_reels_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(_reels_view)

	var pay_panel := PanelContainer.new()
	pay_panel.custom_minimum_size = Vector2(118.0, 0.0)
	pay_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(5, 4, Color("#8C6239")))
	mid.add_child(pay_panel)

	var pay_vbox := VBoxContainer.new()
	pay_vbox.add_theme_constant_override("separation", 2)
	pay_panel.add_child(pay_vbox)

	var pay_hdr := Label.new()
	pay_hdr.text = "PAYOUT TABLE"
	_style_label(pay_hdr, 7, COLOR_AMBER)
	pay_vbox.add_child(pay_hdr)

	var pay_lines := Label.new()
	pay_lines.text = "777 APEX x3 : 150 + FEVER\nCREST x3    : 60 TKN\nSKULL x3    : 35 TKN\nCONDUIT x3  : 20 TKN\nAMBER x3/x2 : 12 / 4\n\nFEVER: 5 FREE (1.5x)"
	_style_label(pay_lines, 6, Color(0.84, 0.92, 0.98))
	pay_vbox.add_child(pay_lines)

	# Bet Row
	var bet_row := HBoxContainer.new()
	bet_row.add_theme_constant_override("separation", 4)
	vbox.add_child(bet_row)

	_bet_lbl = Label.new()
	_bet_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(_bet_lbl, 7, COLOR_AMBER)
	bet_row.add_child(_bet_lbl)

	_bet_buttons.clear()
	for amt in [1, 2, 3]:
		var bb := Button.new()
		bb.name = "BetBtn_%d" % amt
		bb.text = "BET %d" % amt
		bb.custom_minimum_size = Vector2(46.0, 16.0)
		MesozoicUIStyle.style_bronze_button(bb, pixel_font, 6, false)
		var captured_amt: int = amt
		bb.pressed.connect(func() -> void: set_bet(captured_amt))
		bet_row.add_child(bb)
		_bet_buttons.append(bb)

	# Action Row (Spin + Stop 1/2/3 + Exit)
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 4)
	vbox.add_child(act_row)

	_spin_btn = Button.new()
	_spin_btn.name = "SpinButton"
	_spin_btn.text = "SPIN (-1 TKN)"
	_spin_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spin_btn.custom_minimum_size = Vector2(96.0, 20.0)
	MesozoicUIStyle.style_bronze_button(_spin_btn, pixel_font, 6, true)
	_spin_btn.pressed.connect(func() -> void: spin())
	act_row.add_child(_spin_btn)

	_stop_buttons.clear()
	for r_idx in range(3):
		var sb := Button.new()
		sb.name = "StopReelBtn_%d" % r_idx
		sb.text = "STOP %d" % (r_idx + 1)
		sb.custom_minimum_size = Vector2(48.0, 20.0)
		MesozoicUIStyle.style_bronze_button(sb, pixel_font, 6, false)
		var ci := r_idx
		sb.pressed.connect(func() -> void: stop_reel(ci))
		act_row.add_child(sb)
		_stop_buttons.append(sb)

	_close_btn = Button.new()
	_close_btn.name = "CloseButton"
	_close_btn.text = "EXIT"
	_close_btn.custom_minimum_size = Vector2(44.0, 20.0)
	MesozoicUIStyle.style_bronze_button(_close_btn, pixel_font, 6, false, true)
	_close_btn.pressed.connect(close)
	act_row.add_child(_close_btn)

	# Status + InputPromptPills
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	vbox.add_child(foot)

	var spin_pill := InputPromptPill.new()
	spin_pill.configure("ui_accept", "SPIN/STOP", COLOR_AMBER, "ENTER", "A", true, pixel_font)
	foot.add_child(spin_pill)

	_status_lbl = Label.new()
	_status_lbl.name = "StatusLabel"
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_lbl.text = "Select 1–3 Tokens and hit SPIN!"
	_style_label(_status_lbl, 6, COLOR_CYAN)
	foot.add_child(_status_lbl)

	# Celebratory Particles
	_win_particles = CPUParticles2D.new()
	_win_particles.position = Vector2(140.0, 108.0)
	_win_particles.one_shot = true
	_win_particles.explosiveness = 0.85
	_win_particles.emitting = false
	_win_particles.amount = 24
	_win_particles.lifetime = 0.65
	_win_particles.spread = 180.0
	_win_particles.gravity = Vector2(0.0, 110.0)
	_win_particles.initial_velocity_min = 45.0
	_win_particles.initial_velocity_max = 120.0
	_win_particles.scale_amount_min = 2.0
	_win_particles.scale_amount_max = 3.5
	_win_particles.color = COLOR_AMBER
	_root.add_child(_win_particles)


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
	btn.add_theme_stylebox_override("normal", _make_box(bg, border.darkened(0.25), 1, 2))
	btn.add_theme_stylebox_override("hover", _make_box(bg.lightened(0.10), COLOR_AMBER, 2, 2))
	btn.add_theme_stylebox_override("focus", _make_box(bg.lightened(0.14), COLOR_CYAN, 2, 2))
	btn.add_theme_stylebox_override("pressed", _make_box(bg.darkened(0.14), COLOR_AMBER, 2, 2))
	btn.add_theme_stylebox_override("disabled", _make_box(Color(0.08, 0.09, 0.12, 0.65), Color(0.22, 0.26, 0.32), 1, 2))


func _make_box(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = false
	return sb


class _SlotsReelViewport extends Control:
	var owner_popup: ConduitSlotsPopup = null
	var pixel_font: Font

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if owner_popup == null:
			return
		var rect := Rect2(Vector2.ZERO, size)
		draw_rect(rect, Color("#111218"))
		draw_rect(rect, Color("#8C6239"), false, 2.0)

		var pad_x: float = 12.0
		var pad_y: float = 6.0
		var inner_w: float = size.x - pad_x * 2.0
		var inner_h: float = size.y - pad_y * 2.0
		var reel_w: float = (inner_w - 8.0) / 3.0
		var cell_h: float = inner_h / 3.0
		var font := pixel_font if pixel_font != null else ThemeDB.fallback_font

		# Draw 3 independent curved-drum reels
		for r in range(3):
			var rx: float = pad_x + float(r) * (reel_w + 4.0)
			var r_rect := Rect2(rx, pad_y, reel_w, inner_h)
			# Curved arcade drum shading: brighter cream-slate center, deeper shadow top & bottom
			draw_rect(r_rect, Color("#111722"))
			draw_rect(Rect2(rx + 1.0, pad_y + cell_h * 0.72, reel_w - 2.0, cell_h * 1.56), Color("#192232"))
			draw_rect(Rect2(rx + 1.0, pad_y + cell_h * 1.05, reel_w - 2.0, cell_h * 0.90), Color("#1F2A3D"))

			var strip: Array = ConduitSlotsPopup.REEL_STRIPS[r]
			var sz: int = strip.size()
			var pos_f: float = owner_popup._reel_positions[r]
			var base_idx: int = int(floor(pos_f))
			var frac: float = pos_f - floor(pos_f)
			var bounce_y: float = sin(owner_popup._reel_bounce[r] * 1.4) * owner_popup._reel_bounce[r] * 0.7

			for row_off in [-2, -1, 0, 1, 2]:
				var sym_idx: int = (base_idx + row_off + sz * 4) % sz
				var sym_id: int = int(strip[sym_idx])
				var cy: float = pad_y + cell_h * (1.5 + float(row_off) - frac) + bounce_y
				if cy < pad_y - cell_h * 0.5 or cy > pad_y + inner_h + cell_h * 0.5:
					continue
				_draw_symbol(Vector2(rx + reel_w * 0.5, cy), sym_id, font)

			# Top & bottom drum-curvature shadow bands + brass drum frame
			draw_rect(Rect2(rx, pad_y, reel_w, 12.0), Color(0.02, 0.03, 0.05, 0.55))
			draw_rect(Rect2(rx, pad_y + inner_h - 12.0, reel_w, 12.0), Color(0.02, 0.03, 0.05, 0.55))
			draw_rect(r_rect, Color("#7A5834"), false, 1.2)
			draw_line(Vector2(rx + 1.0, pad_y + 1.0), Vector2(rx + reel_w - 1.0, pad_y + 1.0), Color("#C99B52"), 1.0)

		# Active & Winning Payline Bars
		var active_lines: int = owner_popup.get_active_payline_count()
		for l_idx in range(active_lines):
			var offsets: Array = ConduitSlotsPopup.PAYLINE_OFFSETS[l_idx]
			var is_win: bool = owner_popup._winning_lines.has(l_idx)
			var col: Color = Color(1.0, 0.84, 0.22, 0.95) if is_win else Color(0.32, 0.88, 1.0, 0.34)
			var width: float = 2.5 if is_win else 1.0
			var y0: float = pad_y + cell_h * (1.5 + float(int(offsets[0])))
			var y2: float = pad_y + cell_h * (1.5 + float(int(offsets[2])))
			draw_line(Vector2(4.0, y0), Vector2(size.x - 4.0, y2), col, width)
			draw_circle(Vector2(6.0, y0), 2.5 if is_win else 1.8, col)
			draw_circle(Vector2(size.x - 6.0, y2), 2.5 if is_win else 1.8, col)

	func _draw_symbol(center: Vector2, sym_id: int, font: Font) -> void:
		match sym_id:
			ConduitSlotsPopup.SymbolId.AMBER_SHARD:
				# Multi-faceted golden-amber gemstone with warm bevel shading & inner sparkle
				var outer := PackedVector2Array([
					center + Vector2(0, -12), center + Vector2(9, -3), center + Vector2(7, 8),
					center + Vector2(0, 12), center + Vector2(-7, 8), center + Vector2(-9, -3),
				])
				draw_colored_polygon(outer, Color("#3B1B06"))
				var body := PackedVector2Array([
					center + Vector2(0, -11), center + Vector2(8, -3), center + Vector2(6, 7),
					center + Vector2(0, 11), center + Vector2(-6, 7), center + Vector2(-8, -3),
				])
				draw_colored_polygon(body, Color("#F0931E"))
				# Upper-left lit facet & lower-right deep amber facet
				draw_colored_polygon(PackedVector2Array([
					center + Vector2(0, -11), center + Vector2(-8, -3), center + Vector2(0, 0),
				]), Color("#FFD154"))
				draw_colored_polygon(PackedVector2Array([
					center + Vector2(8, -3), center + Vector2(6, 7), center + Vector2(0, 11), center + Vector2(0, 0),
				]), Color("#C45D0E"))
				draw_polyline(body + PackedVector2Array([body[0]]), Color("#FFF1A8"), 1.0)
				draw_rect(Rect2(center.x - 3.5, center.y - 5.5, 2.5, 2.5), Color("#FFFCE0"))

			ConduitSlotsPopup.SymbolId.CYAN_CONDUIT:
				# Paleo-Tech storm-glass capacitor orb with bronze collar & plasma glow
				draw_rect(Rect2(center.x - 11, center.y - 3, 22, 6), Color("#5E3E1E"))
				draw_rect(Rect2(center.x - 11, center.y - 3, 22, 6), Color("#D8A658"), false, 1.0)
				draw_circle(center, 10.0, Color("#0E2230"))
				draw_circle(center, 8.5, Color("#125B78"))
				draw_circle(center, 5.5, Color("#3AD8F4"))
				draw_circle(center - Vector2(2.0, 2.0), 2.4, Color("#D8FCFF"))
				draw_arc(center, 9.5, 0.0, TAU, 20, Color("#78F2FF"), 1.5)
				draw_line(center + Vector2(-8, 0), center + Vector2(-4, -2), Color("#B8FFFF"), 1.0)
				draw_line(center + Vector2(4, 2), center + Vector2(8, 0), Color("#B8FFFF"), 1.0)

			ConduitSlotsPopup.SymbolId.FOSSIL_SKULL:
				# Shaded prehistoric dinosaur skull with brow ridges, glowing amber sockets & jaw
				draw_rect(Rect2(center.x - 10, center.y - 9, 20, 12), Color("#261F18"))
				draw_rect(Rect2(center.x - 9, center.y - 8, 18, 10), Color("#E6DEC8"))
				draw_rect(Rect2(center.x - 9, center.y - 8, 18, 3), Color("#FAF5E6"))
				draw_rect(Rect2(center.x - 7, center.y + 2, 14, 6), Color("#C9BEA4"))
				draw_rect(Rect2(center.x - 7, center.y + 2, 14, 6), Color("#261F18"), false, 1.0)
				# Eye sockets with warm amber gleam
				draw_rect(Rect2(center.x - 6, center.y - 4, 4, 4), Color("#151214"))
				draw_rect(Rect2(center.x + 2, center.y - 4, 4, 4), Color("#151214"))
				draw_rect(Rect2(center.x - 5, center.y - 3, 2, 2), Color("#F4A236"))
				draw_rect(Rect2(center.x + 3, center.y - 3, 2, 2), Color("#F4A236"))
				# Nasal notch & carved fangs
				draw_rect(Rect2(center.x - 1, center.y, 2, 2), Color("#382E26"))
				for tx in [-4.0, -1.0, 2.0, 5.0]:
					draw_line(center + Vector2(tx, 3), center + Vector2(tx, 7.5), Color("#2B231C"), 1.0)

			ConduitSlotsPopup.SymbolId.STARTER_CREST:
				# Ornate tri-elemental heraldic shield crest (Flame / Wave / Leaf)
				var shield := PackedVector2Array([
					center + Vector2(0, -11), center + Vector2(10, -7), center + Vector2(9, 4),
					center + Vector2(0, 11), center + Vector2(-9, 4), center + Vector2(-10, -7),
				])
				draw_colored_polygon(shield, Color("#241910"))
				# Top Flame panel
				draw_colored_polygon(PackedVector2Array([
					center + Vector2(0, -10), center + Vector2(9, -6), center + Vector2(0, 0), center + Vector2(-9, -6),
				]), Color("#E85428"))
				# Bottom-left Wave panel
				draw_colored_polygon(PackedVector2Array([
					center + Vector2(-9, -6), center + Vector2(0, 0), center + Vector2(0, 10), center + Vector2(-8, 3),
				]), Color("#229CE6"))
				# Bottom-right Leaf panel
				draw_colored_polygon(PackedVector2Array([
					center + Vector2(9, -6), center + Vector2(8, 3), center + Vector2(0, 10), center + Vector2(0, 0),
				]), Color("#34B864"))
				# Gold shield frame & center star boss
				draw_polyline(shield + PackedVector2Array([shield[0]]), Color("#FFD868"), 1.5)
				draw_line(center + Vector2(-9, -6), center, Color("#FFD868"), 1.0)
				draw_line(center + Vector2(9, -6), center, Color("#FFD868"), 1.0)
				draw_line(center, center + Vector2(0, 10), Color("#FFD868"), 1.0)
				draw_circle(center, 3.0, Color("#FFF3B0"))
				draw_circle(center, 1.5, Color("#E68A1E"))

			ConduitSlotsPopup.SymbolId.APEX_777:
				# Gleaming beveled crimson-and-gold jackpot plaque
				var rc := Rect2(center.x - 18, center.y - 11, 36, 22)
				draw_rect(rc, Color("#1D0A06"))
				draw_rect(rc.grow(-1.0), Color("#5E1812"))
				draw_rect(Rect2(rc.position.x + 2, rc.position.y + 2, rc.size.x - 4, 8), Color("#7D2218"))
				draw_rect(rc, Color("#FFD868"), false, 1.5)
				draw_rect(rc.grow(-2.5), Color("#B87624"), false, 1.0)
				draw_string(font, Vector2(center.x - 17, center.y + 5), "777", HORIZONTAL_ALIGNMENT_CENTER, 36.0, 10, Color("#240C04"))
				draw_string(font, Vector2(center.x - 18, center.y + 4), "777", HORIZONTAL_ALIGNMENT_CENTER, 36.0, 10, Color("#FFE266"))
				draw_rect(Rect2(center.x - 15, center.y - 8, 2, 2), Color("#FFF7C4"))
				draw_rect(Rect2(center.x + 13, center.y - 8, 2, 2), Color("#FFF7C4"))
