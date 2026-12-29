class_name ConduitSpinnerPopup
extends CanvasLayer

## Gen 5 Paleo-Tech Minigame: CONDUIT CORE SPINNER (res://ui/minigames/conduit_spinner_popup.gd).
## Inspired by Berry Blender (RSE/ORAS):
##  - 20-second circular rhythm-timing cabinet.
##  - Glowing cyan needle orbits a storm-glass ring with shrinking Amber Sweet-Spot zones.
##  - Press ui_accept inside the Sweet-Spot to spike RPM (+15 RPM per Perfect hit, CPUParticles2D
##    spark burst, rising pitch AudioManager.play_sfx()).
##  - Reaching 150+ RPM before the 20s timer ends triggers a CORE OVERCLOCK JACKPOT!
##  - Wired with UIFocusHelper & InputPromptPill; pays out into GameState.add_tokens().

signal session_started
signal timing_struck(grade: String, new_rpm: float, perfect_streak: int)
signal overclock_jackpot_reached(peak_rpm: float)
signal session_finished(peak_rpm: float, perfect_hits: int, overclocked: bool, tokens_awarded: int)
signal closed

const ROUND_DURATION_SEC: float = 20.0
const OVERCLOCK_RPM_TARGET: float = 150.0
const PERFECT_RPM_GAIN: float = 15.0
const GOOD_RPM_GAIN: float = 7.0
const MISS_RPM_LOSS: float = 8.0

const COLOR_OBSIDIAN: Color = Color("#1A1B20")
const COLOR_CARD: Color = Color("#14151B")
const COLOR_AMBER: Color = Color("#F4A236")
const COLOR_CYAN: Color = Color("#C89B4B")
const COLOR_EMERALD: Color = Color(0.38, 0.88, 0.56, 1.0)
const COLOR_RED: Color = Color(0.92, 0.34, 0.36, 1.0)

@export var pixel_font: Font
@export var auto_save_on_finish: bool = true

var is_running: bool = false
var time_left: float = ROUND_DURATION_SEC
var current_rpm: float = 30.0
var peak_rpm: float = 30.0
var perfect_hits: int = 0
var perfect_streak: int = 0
var overclock_triggered: bool = false
var last_tokens_awarded: int = 0

var needle_angle: float = 0.0
var sweet_spot_center: float = PI * 0.5
var sweet_spot_half_arc: float = 0.42 # Shrinks as RPM climbs (min 0.18 rad)

var _ring_view: _SpinnerRingCanvas = null
var _root: Control = null
var _panel: PanelContainer = null
var _timer_lbl: Label = null
var _rpm_lbl: Label = null
var _streak_lbl: Label = null
var _status_lbl: Label = null
var _strike_btn: Button = null
var _restart_btn: Button = null
var _close_btn: Button = null
var _spark_particles: CPUParticles2D = null
var _flash_alpha: float = 0.0


func _init(font: Font = null) -> void:
	pixel_font = font
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.push_modal_overlay(self)
	_build_ui()
	_wire_focus()
	start_session()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
		return
	if is_running and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		attempt_strike()


func start_session() -> void:
	is_running = true
	time_left = ROUND_DURATION_SEC
	current_rpm = 30.0
	peak_rpm = 30.0
	perfect_hits = 0
	perfect_streak = 0
	overclock_triggered = false
	last_tokens_awarded = 0
	needle_angle = 0.0
	sweet_spot_center = PI * 0.5
	sweet_spot_half_arc = 0.42
	_flash_alpha = 0.0

	if is_instance_valid(_restart_btn):
		_restart_btn.visible = false
	if is_instance_valid(_strike_btn):
		_strike_btn.disabled = false
	_set_status("Tap [ENTER / A] inside the Amber Sweet-Spot! Hit 150+ RPM for Overclock!", COLOR_CYAN)
	_refresh_hud()
	_wire_focus()
	if is_instance_valid(_ring_view):
		_ring_view.queue_redraw()
	session_started.emit()


func _process(delta: float) -> void:
	if not is_running:
		return
	step_simulation(delta)


func step_simulation(delta: float) -> void:
	if not is_running or delta <= 0.0:
		return
	time_left = maxf(0.0, time_left - delta)
	# Angular speed scales directly with RPM
	var rad_per_sec: float = (current_rpm / 60.0) * TAU * 0.65
	needle_angle = fposmod(needle_angle + rad_per_sec * delta, TAU)
	# Gentle aerodynamic drag
	current_rpm = maxf(24.0, current_rpm - delta * 2.2)
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 3.5)

	if time_left <= 0.0:
		finish_session()
	else:
		_refresh_hud()
	if is_instance_valid(_ring_view):
		_ring_view.queue_redraw()


func _angular_distance(a: float, b: float) -> float:
	var diff := fposmod(a - b + PI, TAU) - PI
	return absf(diff)


func attempt_strike() -> Dictionary:
	if not is_running:
		return { "ok": false, "grade": "inactive" }

	var dist: float = _angular_distance(needle_angle, sweet_spot_center)
	var grade: String = "miss"
	if dist <= sweet_spot_half_arc * 0.65:
		grade = "perfect"
		current_rpm += PERFECT_RPM_GAIN
		perfect_hits += 1
		perfect_streak += 1
		_flash_alpha = 1.0
		if AudioManager != null:
			var pitch: float = clampf(0.95 + float(perfect_streak) * 0.07, 0.95, 1.85)
			AudioManager.play_sfx("ui_confirm", 0.0, pitch)
		_trigger_sparks(COLOR_AMBER)
		_set_status("PERFECT! +15 RPM (Streak %d)" % perfect_streak, COLOR_AMBER)
	elif dist <= sweet_spot_half_arc * 1.15:
		grade = "good"
		current_rpm += GOOD_RPM_GAIN
		perfect_streak = 0
		if AudioManager != null:
			AudioManager.play_sfx("ui_cursor", 0.0, 1.15)
		_trigger_sparks(COLOR_CYAN)
		_set_status("GOOD TIMING! +7 RPM", COLOR_CYAN)
	else:
		grade = "miss"
		current_rpm = maxf(20.0, current_rpm - MISS_RPM_LOSS)
		perfect_streak = 0
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, 0.85)
		_set_status("MISSED ZONE! -8 RPM", COLOR_RED)

	peak_rpm = maxf(peak_rpm, current_rpm)
	# Relocate and shrink Sweet-Spot as RPM escalates
	sweet_spot_center = fposmod(sweet_spot_center + randf_range(1.4, 4.2), TAU)
	var shrink_ratio: float = clampf((current_rpm - 30.0) / 140.0, 0.0, 1.0)
	sweet_spot_half_arc = lerpf(0.42, 0.18, shrink_ratio)

	if not overclock_triggered and current_rpm >= OVERCLOCK_RPM_TARGET:
		overclock_triggered = true
		if AudioManager != null:
			AudioManager.play_jingle("level_up")
		_trigger_sparks(COLOR_EMERALD)
		_set_status("✦ CORE OVERCLOCK JACKPOT (150+ RPM) REACHED!", COLOR_EMERALD)
		overclock_jackpot_reached.emit(peak_rpm)

	_refresh_hud()
	if is_instance_valid(_ring_view):
		_ring_view.queue_redraw()
	timing_struck.emit(grade, current_rpm, perfect_streak)
	return { "ok": true, "grade": grade, "rpm": current_rpm, "overclocked": overclock_triggered }


func finish_session() -> int:
	if not is_running:
		return last_tokens_awarded
	is_running = false
	var tokens: int = int(round(peak_rpm * 0.45)) + perfect_hits * 6
	if overclock_triggered:
		tokens += 120 # Core Overclock Jackpot Bonus!
	last_tokens_awarded = tokens
	if tokens > 0 and GameState != null:
		GameState.add_tokens(tokens, auto_save_on_finish)
		if AudioManager != null:
			AudioManager.play_jingle("item_get")
	if is_instance_valid(_strike_btn):
		_strike_btn.disabled = true
	if is_instance_valid(_restart_btn):
		_restart_btn.visible = true
	var oc_tag := " [OVERCLOCK JACKPOT!]" if overclock_triggered else ""
	_set_status("DONE! Peak %.0f RPM%s -> +%d TOKENS!" % [peak_rpm, oc_tag, tokens], COLOR_EMERALD if overclock_triggered else COLOR_AMBER)
	_refresh_hud()
	_wire_focus()
	session_finished.emit(peak_rpm, perfect_hits, overclock_triggered, tokens)
	return tokens


func close() -> void:
	is_running = false
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel")
	closed.emit()
	queue_free()


func _trigger_sparks(col: Color) -> void:
	if not is_instance_valid(_spark_particles):
		return
	_spark_particles.color = col
	_spark_particles.restart()
	_spark_particles.emitting = true


func _refresh_hud() -> void:
	if is_instance_valid(_timer_lbl):
		_timer_lbl.text = "TIME: %04.1fs" % time_left
	if is_instance_valid(_rpm_lbl):
		_rpm_lbl.text = "RPM: %03d / 150\nPEAK: %03d" % [int(round(current_rpm)), int(round(peak_rpm))]
		_rpm_lbl.add_theme_color_override("font_color", COLOR_EMERALD if overclock_triggered else COLOR_AMBER)
	if is_instance_valid(_streak_lbl):
		_streak_lbl.text = "PERFECTS: %d\nSTREAK: %d" % [perfect_hits, perfect_streak]


func _set_status(msg: String, col: Color) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)


func _wire_focus() -> void:
	var btns: Array[Control] = []
	if is_instance_valid(_strike_btn) and not _strike_btn.disabled:
		btns.append(_strike_btn)
	if is_instance_valid(_restart_btn) and _restart_btn.visible:
		btns.append(_restart_btn)
	if is_instance_valid(_close_btn):
		btns.append(_close_btn)
	UIFocusHelper.ensure_focus_mode_all(btns)
	UIFocusHelper.wire_vertical_list(btns, true)
	UIFocusHelper.focus_first_valid(btns, 0)


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "ConduitSpinnerRoot"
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
	_panel.name = "ConduitSpinnerCabinet"
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.custom_minimum_size = Vector2(342.0, 218.0)
	_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(10, 8, true))
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "CONDUIT CORE SPINNER — 150 RPM OVERCLOCK"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 8, COLOR_AMBER)
	hdr.add_child(title)

	_timer_lbl = Label.new()
	_style_label(_timer_lbl, 8, COLOR_AMBER)
	hdr.add_child(_timer_lbl)

	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 8)
	vbox.add_child(mid)

	_ring_view = _SpinnerRingCanvas.new()
	_ring_view.owner_popup = self
	_ring_view.pixel_font = pixel_font
	_ring_view.custom_minimum_size = Vector2(180.0, 148.0)
	mid.add_child(_ring_view)

	_spark_particles = CPUParticles2D.new()
	_spark_particles.position = Vector2(90.0, 74.0)
	_spark_particles.one_shot = true
	_spark_particles.explosiveness = 0.88
	_spark_particles.emitting = false
	_spark_particles.amount = 24
	_spark_particles.lifetime = 0.45
	_spark_particles.spread = 180.0
	_spark_particles.gravity = Vector2.ZERO
	_spark_particles.initial_velocity_min = 42.0
	_spark_particles.initial_velocity_max = 105.0
	_spark_particles.scale_amount_min = 1.8
	_spark_particles.scale_amount_max = 3.2
	_ring_view.add_child(_spark_particles)

	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 5)
	mid.add_child(side)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(6, 5, Color("#8C6239")))
	side.add_child(card)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 4)
	card.add_child(cv)

	_rpm_lbl = Label.new()
	_style_label(_rpm_lbl, 8, COLOR_AMBER)
	cv.add_child(_rpm_lbl)

	_streak_lbl = Label.new()
	_style_label(_streak_lbl, 6, COLOR_CYAN)
	cv.add_child(_streak_lbl)

	_strike_btn = Button.new()
	_strike_btn.text = "STRIKE ZONE!"
	_strike_btn.custom_minimum_size = Vector2(0.0, 22.0)
	MesozoicUIStyle.style_bronze_button(_strike_btn, pixel_font, 6, true)
	_strike_btn.pressed.connect(attempt_strike)
	side.add_child(_strike_btn)

	_restart_btn = Button.new()
	_restart_btn.text = "SPIN AGAIN"
	_restart_btn.visible = false
	_restart_btn.custom_minimum_size = Vector2(0.0, 20.0)
	MesozoicUIStyle.style_bronze_button(_restart_btn, pixel_font, 6, true)
	_restart_btn.pressed.connect(start_session)
	side.add_child(_restart_btn)

	_close_btn = Button.new()
	_close_btn.text = "EXIT"
	_close_btn.custom_minimum_size = Vector2(0.0, 18.0)
	MesozoicUIStyle.style_bronze_button(_close_btn, pixel_font, 6, false, true)
	_close_btn.pressed.connect(close)
	side.add_child(_close_btn)

	var pill := InputPromptPill.new()
	pill.configure("ui_accept", "STRIKE", COLOR_AMBER, "ENTER", "A", true, pixel_font)
	side.add_child(pill)

	_status_lbl = Label.new()
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_status_lbl, 6, COLOR_CYAN)
	vbox.add_child(_status_lbl)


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
	btn.add_theme_stylebox_override("normal", _make_box(bg, border.darkened(0.25), 1, 3))
	btn.add_theme_stylebox_override("hover", _make_box(bg.lightened(0.10), COLOR_AMBER, 2, 3))
	btn.add_theme_stylebox_override("focus", _make_box(bg.lightened(0.14), COLOR_CYAN, 2, 3))


func _make_box(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = false
	return sb


class _SpinnerRingCanvas extends Control:
	var owner_popup: ConduitSpinnerPopup = null
	var pixel_font: Font

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if owner_popup == null:
			return
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.40
		var font := pixel_font if pixel_font != null else ThemeDB.fallback_font

		draw_rect(Rect2(Vector2.ZERO, size), Color("#111218"))
		draw_rect(Rect2(Vector2.ZERO, size), Color("#8C6239"), false, 1.5)

		# Storm-glass track ring
		draw_circle(c, r + 6.0, Color(0.08, 0.12, 0.18, 0.85))
		var track_col := Color(0.32, 0.96, 0.60, 0.85) if owner_popup.overclock_triggered else Color(0.18, 0.42, 0.56, 0.85)
		draw_arc(c, r, 0.0, TAU, 48, track_col, 7.0)

		# Amber Sweet-Spot arc
		var a0: float = owner_popup.sweet_spot_center - owner_popup.sweet_spot_half_arc
		var a1: float = owner_popup.sweet_spot_center + owner_popup.sweet_spot_half_arc
		draw_arc(c, r, a0, a1, 24, Color(1.0, 0.69, 0.125, 0.95), 9.0)
		var p0: float = owner_popup.sweet_spot_center - owner_popup.sweet_spot_half_arc * 0.65
		var p1: float = owner_popup.sweet_spot_center + owner_popup.sweet_spot_half_arc * 0.65
		draw_arc(c, r, p0, p1, 16, Color(1.0, 0.95, 0.52, 1.0), 5.0)

		# Orbiting Cyan Needle
		var tip: Vector2 = c + Vector2(cos(owner_popup.needle_angle), sin(owner_popup.needle_angle)) * (r + 5.0)
		draw_line(c, tip, Color(0.0, 0.92, 1.0, 1.0), 2.5)
		draw_circle(tip, 4.0, Color(0.76, 1.0, 1.0))

		# Center Core Readout
		draw_circle(c, 22.0, Color(0.05, 0.07, 0.11, 0.98))
		draw_arc(c, 22.0, 0.0, TAU, 28, Color(1.0, 0.72, 0.18, 0.85 + owner_popup._flash_alpha * 0.15), 2.0)
		draw_string(font, Vector2(c.x - 22.0, c.y + 4.0), "%d" % int(round(owner_popup.current_rpm)), HORIZONTAL_ALIGNMENT_CENTER, 44.0, 10, Color(1.0, 0.90, 0.36))
		draw_string(font, Vector2(c.x - 22.0, c.y + 13.0), "RPM", HORIZONTAL_ALIGNMENT_CENTER, 44.0, 6, Color(0.0, 0.90, 1.0))
