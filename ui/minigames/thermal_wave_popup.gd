class_name ThermalWavePopup
extends CanvasLayer

## Gen 5 Paleo-Tech Minigame: THERMAL WAVE RUSH (res://ui/minigames/thermal_wave_popup.gd).
## Inspired by Mantine Surf (USUM):
##  - 3-lane arcade runner where your mini Thermal Skimmer rockets across a volcanic magma/ocean wave.
##  - Up/Down switches lanes to dodge basalt boulders.
##  - Hitting glowing cyan Geyser Ramps launches you airborne—tap [SPACE] / ui_accept / Gamepad A
##    near the peak to chain Apex Tricks (Spin, Flip, Overclock) for stacking score multipliers that
##    convert directly into GameState.game_tokens!
##  - Wired with UIFocusHelper & InputPromptPill.

signal run_started
signal lane_changed(new_lane: int)
signal ramp_launched(lane: int)
signal trick_landed(trick_name: String, chain_count: int, multiplier: float)
signal boulder_hit(shields_left: int)
signal run_finished(score: int, max_chain: int, tokens_awarded: int)
signal closed

const RUN_DURATION_SEC: float = 35.0
const VIEW_W: float = 252.0
const VIEW_H: float = 148.0
const PLAYER_X: float = 52.0
const LANE_YS: Array[float] = [44.0, 78.0, 112.0]
const TRICK_NAMES: Array[String] = ["APEX SPIN", "SOLAR FLIP", "OVERCLOCK"]

const COLOR_OBSIDIAN: Color = Color("#1A1B20")
const COLOR_CARD: Color = Color("#14151B")
const COLOR_AMBER: Color = Color("#F4A236")
const COLOR_CYAN: Color = Color("#C89B4B")
const COLOR_EMERALD: Color = Color(0.38, 0.88, 0.56, 1.0)
const COLOR_RED: Color = Color(0.92, 0.34, 0.36, 1.0)

@export var pixel_font: Font
@export var auto_save_on_finish: bool = true

var is_running: bool = false
var time_left: float = RUN_DURATION_SEC
var current_lane: int = 1
var score: int = 0
var trick_chain: int = 0
var max_trick_chain: int = 0
var score_multiplier: float = 1.0
var shields: int = 3
var last_tokens_awarded: int = 0

var is_airborne: bool = false
var air_timer: float = 0.0
var air_duration: float = 1.05
var air_height: float = 0.0
var tricks_in_this_jump: int = 0
var scroll_x: float = 0.0
var scroll_speed: float = 128.0

var obstacles: Array[Dictionary] = [] # { "kind": "boulder" | "ramp", "lane": int, "x": float, "triggered": bool }
var _spawn_timer: float = 0.75
var _hit_flash: float = 0.0
var _trick_spin_angle: float = 0.0

var _root: Control = null
var _panel: PanelContainer = null
var _wave_view: _ThermalWaveCanvas = null
var _timer_lbl: Label = null
var _score_lbl: Label = null
var _mult_lbl: Label = null
var _shield_lbl: Label = null
var _status_lbl: Label = null
var _start_btn: Button = null
var _close_btn: Button = null
var _spark_particles: CPUParticles2D = null


func _init(font: Font = null) -> void:
	pixel_font = font
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.push_modal_overlay(self)
	_build_ui()
	start_run()
	_wire_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
		return
	if not is_running:
		return

	if event.is_action_pressed("ui_up") or event.is_action_pressed("move_up"):
		get_viewport().set_input_as_handled()
		change_lane(-1)
		return
	if event.is_action_pressed("ui_down") or event.is_action_pressed("move_down"):
		get_viewport().set_input_as_handled()
		change_lane(1)
		return

	var trick_hit := event.is_action_pressed("ui_accept")
	if not trick_hit and event is InputEventKey:
		var k := event as InputEventKey
		trick_hit = k.pressed and not k.echo and k.keycode == KEY_SPACE
	if trick_hit and is_airborne:
		get_viewport().set_input_as_handled()
		perform_air_trick()


func start_run() -> void:
	is_running = true
	time_left = RUN_DURATION_SEC
	current_lane = 1
	score = 0
	trick_chain = 0
	max_trick_chain = 0
	score_multiplier = 1.0
	shields = 3
	last_tokens_awarded = 0
	is_airborne = false
	air_timer = 0.0
	air_height = 0.0
	tricks_in_this_jump = 0
	scroll_x = 0.0
	obstacles.clear()
	_spawn_timer = 0.65
	_hit_flash = 0.0

	if is_instance_valid(_start_btn):
		_start_btn.visible = false
		_start_btn.release_focus()
	_wire_focus()
	_set_status("Dodge basalt boulders! Hit Cyan Geyser Ramps & tap [SPACE] for Apex Tricks!", COLOR_CYAN)
	_refresh_hud()
	if is_instance_valid(_wave_view):
		_wave_view.queue_redraw()
	run_started.emit()


func change_lane(delta_lane: int) -> int:
	if not is_running or is_airborne:
		return current_lane
	var next_lane := clampi(current_lane + delta_lane, 0, 2)
	if next_lane != current_lane:
		current_lane = next_lane
		if AudioManager != null:
			AudioManager.play_sfx("ui_cursor", 0.0, 1.08)
		lane_changed.emit(current_lane)
		if is_instance_valid(_wave_view):
			_wave_view.queue_redraw()
	return current_lane


func spawn_obstacle(kind: String = "", lane: int = -1, x_pos: float = VIEW_W + 18.0) -> Dictionary:
	var obs_kind := kind if kind in ["boulder", "ramp"] else ("ramp" if randf() < 0.42 else "boulder")
	var obs_lane := clampi(lane, 0, 2) if lane >= 0 else (randi() % 3)
	var obs := { "kind": obs_kind, "lane": obs_lane, "x": x_pos, "triggered": false }
	obstacles.append(obs)
	return obs


func perform_air_trick() -> Dictionary:
	if not is_running or not is_airborne:
		return { "ok": false, "reason": "not_airborne" }
	if tricks_in_this_jump >= 3:
		return { "ok": false, "reason": "max_tricks_per_jump" }

	# Peak window check (0.15..0.88 of arc yields crisp Apex Trick)
	var progress: float = clampf(air_timer / maxf(0.1, air_duration), 0.0, 1.0)
	if progress < 0.08 or progress > 0.94:
		return { "ok": false, "reason": "outside_peak_window" }

	var trick_name: String = TRICK_NAMES[tricks_in_this_jump % TRICK_NAMES.size()]
	tricks_in_this_jump += 1
	trick_chain += 1
	max_trick_chain = maxi(max_trick_chain, trick_chain)
	score_multiplier = minf(4.0, 1.0 + float(trick_chain) * 0.25)
	var pts: int = int(round(35.0 * score_multiplier))
	score += pts
	_trick_spin_angle = TAU

	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.0, 1.15 + float(tricks_in_this_jump) * 0.14)
	_trigger_sparks(Vector2(PLAYER_X, LANE_YS[current_lane] - air_height), COLOR_AMBER)
	_set_status("%s! +%d PTS (x%.2f Chain %d)" % [trick_name, pts, score_multiplier, trick_chain], COLOR_AMBER)
	_refresh_hud()
	trick_landed.emit(trick_name, trick_chain, score_multiplier)
	return { "ok": true, "trick": trick_name, "points": pts, "multiplier": score_multiplier }


func _process(delta: float) -> void:
	if not is_running:
		return
	step_simulation(delta)


func step_simulation(delta: float) -> void:
	if not is_running or delta <= 0.0:
		return

	time_left = maxf(0.0, time_left - delta)
	scroll_x += scroll_speed * delta
	score += int(round(delta * 10.0 * score_multiplier))
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 3.0)
	if _trick_spin_angle > 0.0:
		_trick_spin_angle = maxf(0.0, _trick_spin_angle - delta * 18.0)

	# Airborne parabolic arc
	if is_airborne:
		air_timer += delta
		var p: float = clampf(air_timer / air_duration, 0.0, 1.0)
		air_height = sin(p * PI) * 34.0
		if air_timer >= air_duration:
			is_airborne = false
			air_timer = 0.0
			air_height = 0.0
			tricks_in_this_jump = 0

	# Spawn boulders & geyser ramps
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = randf_range(0.68, 1.08)
		spawn_obstacle()

	# Move obstacles & check collisions
	for i in range(obstacles.size() - 1, -1, -1):
		var obs: Dictionary = obstacles[i]
		obs["x"] = float(obs["x"]) - scroll_speed * delta
		if float(obs["x"]) < -24.0:
			obstacles.remove_at(i)
			continue

		if not bool(obs["triggered"]) and int(obs["lane"]) == current_lane and absf(float(obs["x"]) - PLAYER_X) <= 14.0:
			if str(obs["kind"]) == "ramp" and not is_airborne:
				obs["triggered"] = true
				is_airborne = true
				air_timer = 0.0
				tricks_in_this_jump = 0
				score += int(round(20.0 * score_multiplier))
				if AudioManager != null:
					AudioManager.play_sfx("stat_up", 0.0, 1.25)
				_trigger_sparks(Vector2(PLAYER_X, LANE_YS[current_lane]), COLOR_CYAN)
				_set_status("GEYSER LAUNCH! Tap [SPACE / A] to chain Apex Tricks!", COLOR_CYAN)
				ramp_launched.emit(current_lane)
			elif str(obs["kind"]) == "boulder" and not is_airborne:
				obs["triggered"] = true
				shields = maxi(0, shields - 1)
				trick_chain = 0
				score_multiplier = 1.0
				_hit_flash = 1.0
				if AudioManager != null:
					AudioManager.play_sfx("hit_super_effective", 0.0, 0.85)
				_set_status("BASALT HIT! Multiplier reset! Shields left: %d" % shields, COLOR_RED)
				boulder_hit.emit(shields)
				if shields <= 0:
					finish_run()
					return

	if time_left <= 0.0:
		finish_run()
	else:
		_refresh_hud()
	if is_instance_valid(_wave_view):
		_wave_view.queue_redraw()


func finish_run() -> int:
	if not is_running:
		return last_tokens_awarded
	is_running = false
	var tokens_earned: int = maxi(4, int(round(float(score) * 0.18))) if score > 0 else 0
	last_tokens_awarded = tokens_earned
	if tokens_earned > 0 and GameState != null:
		GameState.add_tokens(tokens_earned, auto_save_on_finish)
		if AudioManager != null:
			AudioManager.play_jingle("item_get")
	_set_status("WAVE COMPLETE! Score %d | Best Chain %d -> +%d TOKENS!" % [score, max_trick_chain, tokens_earned], COLOR_EMERALD)
	if is_instance_valid(_start_btn):
		_start_btn.visible = true
		_start_btn.text = "SURF AGAIN"
	_refresh_hud()
	_wire_focus()
	run_finished.emit(score, max_trick_chain, tokens_earned)
	return tokens_earned


func close() -> void:
	is_running = false
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel")
	closed.emit()
	queue_free()


func _trigger_sparks(local_pos: Vector2, col: Color) -> void:
	if not is_instance_valid(_spark_particles) or not is_instance_valid(_wave_view):
		return
	_spark_particles.global_position = _wave_view.global_position + local_pos
	_spark_particles.color = col
	_spark_particles.restart()
	_spark_particles.emitting = true


func _refresh_hud() -> void:
	if is_instance_valid(_timer_lbl):
		_timer_lbl.text = "TIME: %04.1fs" % time_left
	if is_instance_valid(_score_lbl):
		_score_lbl.text = "SCORE: %d" % score
	if is_instance_valid(_mult_lbl):
		_mult_lbl.text = "MULT: x%.2f\nCHAIN: %d" % [score_multiplier, trick_chain]
	if is_instance_valid(_shield_lbl):
		_shield_lbl.text = "HULL: " + "◆".repeat(shields) + "◇".repeat(maxi(0, 3 - shields))


func _set_status(msg: String, col: Color) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)


func _wire_focus() -> void:
	var btns: Array[Control] = []
	if is_instance_valid(_start_btn) and _start_btn.visible:
		btns.append(_start_btn)
	if is_instance_valid(_close_btn):
		# Keep EXIT unfocused during active surfing so [SPACE]/[ENTER] Air Tricks never exit the cabinet!
		_close_btn.focus_mode = Control.FOCUS_NONE if is_running else Control.FOCUS_ALL
		if is_running:
			_close_btn.release_focus()
		else:
			btns.append(_close_btn)
	if not btns.is_empty():
		UIFocusHelper.ensure_focus_mode_all(btns)
		UIFocusHelper.wire_vertical_list(btns, true)
	if not is_running and not btns.is_empty():
		btns[0].grab_focus()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "ThermalWaveRoot"
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.78)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "ThermalWaveCabinet"
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.custom_minimum_size = Vector2(368.0, 222.0)
	_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(10, 8, true))
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "THERMAL WAVE RUSH — SKIMMER RUNNER"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 8, COLOR_AMBER)
	hdr.add_child(title)

	_timer_lbl = Label.new()
	_style_label(_timer_lbl, 8, COLOR_AMBER)
	hdr.add_child(_timer_lbl)

	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 6)
	vbox.add_child(mid)

	_wave_view = _ThermalWaveCanvas.new()
	_wave_view.owner_popup = self
	_wave_view.custom_minimum_size = Vector2(VIEW_W, VIEW_H)
	mid.add_child(_wave_view)

	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 4)
	mid.add_child(side)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(5, 4, Color("#8C6239")))
	side.add_child(card)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 3)
	card.add_child(cv)

	_score_lbl = Label.new()
	_style_label(_score_lbl, 7, COLOR_AMBER)
	cv.add_child(_score_lbl)

	_mult_lbl = Label.new()
	_style_label(_mult_lbl, 6, COLOR_CYAN)
	cv.add_child(_mult_lbl)

	_shield_lbl = Label.new()
	_style_label(_shield_lbl, 6, COLOR_EMERALD)
	cv.add_child(_shield_lbl)

	_start_btn = Button.new()
	_start_btn.text = "SURF AGAIN"
	_start_btn.visible = false
	_start_btn.custom_minimum_size = Vector2(0.0, 18.0)
	MesozoicUIStyle.style_bronze_button(_start_btn, pixel_font, 6, true)
	_start_btn.pressed.connect(start_run)
	side.add_child(_start_btn)

	_close_btn = Button.new()
	_close_btn.text = "EXIT"
	_close_btn.custom_minimum_size = Vector2(0.0, 18.0)
	MesozoicUIStyle.style_bronze_button(_close_btn, pixel_font, 6, false, true)
	_close_btn.pressed.connect(close)
	side.add_child(_close_btn)

	var lane_pill := InputPromptPill.new()
	lane_pill.configure("ui_up", "LANE", COLOR_CYAN, "UP/DN", "D-PAD", true, pixel_font)
	side.add_child(lane_pill)

	var trick_pill := InputPromptPill.new()
	trick_pill.configure("ui_accept", "TRICK", COLOR_AMBER, "SPACE", "A", true, pixel_font)
	side.add_child(trick_pill)

	_status_lbl = Label.new()
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_status_lbl, 6, COLOR_CYAN)
	vbox.add_child(_status_lbl)

	_spark_particles = CPUParticles2D.new()
	_spark_particles.one_shot = true
	_spark_particles.explosiveness = 0.85
	_spark_particles.emitting = false
	_spark_particles.amount = 20
	_spark_particles.lifetime = 0.45
	_spark_particles.spread = 180.0
	_spark_particles.gravity = Vector2(0.0, 80.0)
	_spark_particles.initial_velocity_min = 34.0
	_spark_particles.initial_velocity_max = 92.0
	_spark_particles.scale_amount_min = 1.5
	_spark_particles.scale_amount_max = 3.0
	_root.add_child(_spark_particles)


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
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_stylebox_override("normal", _make_box(bg, border.darkened(0.25), 1, 2))
	btn.add_theme_stylebox_override("hover", _make_box(bg.lightened(0.10), COLOR_AMBER, 2, 2))
	btn.add_theme_stylebox_override("focus", _make_box(bg.lightened(0.14), COLOR_CYAN, 2, 2))


func _make_box(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = false
	return sb


class _ThermalWaveCanvas extends Control:
	var owner_popup: ThermalWavePopup = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if owner_popup == null:
			return
		# Twilight volcanic sky + thermal magma/ocean wave bands
		draw_rect(Rect2(0, 0, size.x, 26), Color(0.12, 0.06, 0.14))
		draw_rect(Rect2(0, 26, size.x, size.y - 26), Color(0.18, 0.08, 0.06))
		# 3 Glowing Thermal Lanes
		for i in range(3):
			var ly: float = ThermalWavePopup.LANE_YS[i]
			var lane_col := Color(0.26, 0.12, 0.08, 0.95) if i != 1 else Color(0.32, 0.14, 0.07, 0.95)
			draw_rect(Rect2(0, ly - 15, size.x, 30), lane_col)
			draw_line(Vector2(0, ly + 15), Vector2(size.x, ly + 15), Color(1.0, 0.50, 0.16, 0.35), 1.0)
			# Scrolling wave streaks
			var off: float = fmod(owner_popup.scroll_x * (0.85 + float(i) * 0.1), 44.0)
			for wx in range(-44, int(size.x) + 44, 44):
				draw_line(Vector2(float(wx) - off, ly + 4), Vector2(float(wx) - off + 18.0, ly + 4), Color(1.0, 0.68, 0.22, 0.28), 1.5)

		# Obstacles (Basalt Boulders & Cyan Geyser Ramps)
		for obs in owner_popup.obstacles:
			var ox: float = float(obs["x"])
			var oy: float = ThermalWavePopup.LANE_YS[int(obs["lane"])]
			if str(obs["kind"]) == "boulder":
				var rock := PackedVector2Array([
					Vector2(ox - 10, oy + 7), Vector2(ox - 7, oy - 7),
					Vector2(ox + 2, oy - 9), Vector2(ox + 10, oy - 2), Vector2(ox + 9, oy + 7),
				])
				draw_colored_polygon(rock, Color(0.24, 0.22, 0.28))
				draw_polyline(rock + PackedVector2Array([rock[0]]), Color(0.66, 0.56, 0.52), 1.0)
			else:
				var ramp := PackedVector2Array([
					Vector2(ox - 12, oy + 8), Vector2(ox + 10, oy - 9), Vector2(ox + 12, oy + 8),
				])
				draw_colored_polygon(ramp, Color(0.0, 0.85, 1.0, 0.86))
				draw_polyline(ramp + PackedVector2Array([ramp[0]]), Color(0.84, 0.98, 1.0), 1.5)

		# Player Thermal Skimmer + Shadow + Wake
		var py_base: float = ThermalWavePopup.LANE_YS[owner_popup.current_lane]
		var py: float = py_base - owner_popup.air_height
		draw_circle(Vector2(ThermalWavePopup.PLAYER_X, py_base + 5), 10.0, Color(0.0, 0.0, 0.0, 0.42))
		# Wake
		if not owner_popup.is_airborne:
			draw_line(Vector2(ThermalWavePopup.PLAYER_X - 24, py + 3), Vector2(ThermalWavePopup.PLAYER_X - 8, py + 3), Color(0.0, 0.90, 1.0, 0.78), 2.5)
		var hull_col := Color(1.0, 0.30, 0.30) if owner_popup._hit_flash > 0.2 else Color(0.0, 0.92, 1.0)
		var board := PackedVector2Array([
			Vector2(ThermalWavePopup.PLAYER_X - 11, py + 4),
			Vector2(ThermalWavePopup.PLAYER_X + 12, py + 1),
			Vector2(ThermalWavePopup.PLAYER_X + 6, py - 4),
			Vector2(ThermalWavePopup.PLAYER_X - 9, py - 2),
		])
		draw_colored_polygon(board, hull_col)
		draw_circle(Vector2(ThermalWavePopup.PLAYER_X, py - 7), 4.0, Color(1.0, 0.78, 0.24))
		if owner_popup.is_airborne:
			draw_arc(Vector2(ThermalWavePopup.PLAYER_X, py - 2), 14.0, owner_popup._trick_spin_angle, owner_popup._trick_spin_angle + PI * 1.3, 18, Color(1.0, 0.84, 0.24, 0.9), 2.0)

		draw_rect(Rect2(Vector2.ZERO, size), Color("#8C6239"), false, 2.0)
