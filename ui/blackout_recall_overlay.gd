class_name BlackoutRecallOverlay
extends CanvasLayer

## Gen 5 Paleo-Tech Emergency Conduit Recall & Extinction Memorial Overlay.
## Fades screen to obsidian black with procedural cyan/amber conduit scanlines,
## glitch-line static, and conduit-recall rings (_draw()), displays Prof. Von Valencius's
## 2-line emergency comms readout + recovery fee, handles Total Extinction memorial cards,
## and plays a cyan conduit-arrival flash once respawn completes.

signal recall_ready_for_respawn
signal recall_completed(outcome: String) # "respawn" | "title_screen"

@export var fade_in_sec: float = 0.35
@export var auto_advance_sec: float = 2.4
@export var arrival_flash_sec: float = 0.42
@export var pixel_font: Font

var details: Dictionary = {}
var is_total_extinction: bool = false

var _root: Control = null
var _canvas: _ConduitRecallCanvas = null
var _card_panel: PanelContainer = null
var _title_lbl: Label = null
var _body_lbl: Label = null
var _fee_lbl: Label = null
var _memorial_lbl: Label = null
var _action_btn: Button = null

var _fade_alpha: float = 0.0
var _arrival_flash: float = 0.0
var _anim_t: float = 0.0
var _awaiting_confirm: bool = false
var _confirmed: bool = false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "BlackoutRecallRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)

	_canvas = _ConduitRecallCanvas.new()
	_canvas.name = "ConduitRecallCanvas"
	_canvas.owner_overlay = self
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.add_child(_canvas)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)

	_card_panel = PanelContainer.new()
	_card_panel.name = "EmergencyCommsCard"
	_card_panel.visible = false
	_card_panel.custom_minimum_size = Vector2(316.0, 0.0)
	_card_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.05, 0.07, 0.12, 0.97), Color(0.20, 0.92, 1.0), 2, 10))
	center.add_child(_card_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_card_panel.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_title_lbl, 9, Color(0.32, 0.96, 1.0))
	vbox.add_child(_title_lbl)

	_body_lbl = Label.new()
	_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_body_lbl, 8, Color(0.96, 0.95, 0.88))
	vbox.add_child(_body_lbl)

	_fee_lbl = Label.new()
	_fee_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fee_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_fee_lbl, 7, Color(1.0, 0.80, 0.28))
	vbox.add_child(_fee_lbl)

	_memorial_lbl = Label.new()
	_memorial_lbl.visible = false
	_memorial_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_memorial_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_memorial_lbl, 7, Color(0.95, 0.62, 0.62))
	vbox.add_child(_memorial_lbl)

	_action_btn = Button.new()
	_action_btn.name = "ConfirmRecallButton"
	_action_btn.pressed.connect(confirm_finish)
	vbox.add_child(_action_btn)


func start_sequence(blackout_details: Dictionary) -> void:
	details = blackout_details.duplicate(true)
	is_total_extinction = bool(details.get("is_total_extinction", false))
	_confirmed = false
	_awaiting_confirm = false

	if AudioManager != null:
		AudioManager.play_sfx("blackout_alarm" if is_total_extinction else "conduit_recall", 0.02, -1.0)
		AudioManager.play_sfx("glitch", 0.04, -5.0)

	# 1. Fade to obsidian black with cyan/amber conduit scanlines & rings
	if is_inside_tree() and fade_in_sec > 0.01:
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(self, "_fade_alpha", 1.0, fade_in_sec).set_trans(Tween.TRANS_SINE)
		await tw.finished
	else:
		_fade_alpha = 1.0

	# 2. Populate Prof. Von Valencius Automated Comms or Total Extinction Memorial Card
	_populate_card()
	_card_panel.visible = true
	_awaiting_confirm = true
	_action_btn.grab_focus()

	if not is_total_extinction and auto_advance_sec > 0.0 and is_inside_tree() and get_tree() != null:
		var self_ref: WeakRef = weakref(self)
		get_tree().create_timer(auto_advance_sec, true).timeout.connect(func() -> void:
			var node: Variant = self_ref.get_ref()
			if node is BlackoutRecallOverlay and is_instance_valid(node):
				(node as BlackoutRecallOverlay).confirm_finish()
		, CONNECT_ONE_SHOT)


func _populate_card() -> void:
	var fee: int = int(details.get("fee_deducted", 0))
	var hub_name: String = str(details.get("hub_name", "BASALT HAVEN")).to_upper()
	var pulled_backup: String = str(details.get("pulled_backup_name", ""))
	var archived_count: int = int(details.get("archived_fallen_count", 0))

	if is_total_extinction:
		_card_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.08, 0.04, 0.06, 0.98), Color(0.98, 0.30, 0.34), 2, 10))
		_title_lbl.text = "TOTAL EXTINCTION — EXPEDITION TERMINATED"
		_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.38, 0.40))
		_body_lbl.text = "PROF. VON VALENCIUS: All party vitals critical and no living backups remain in AmberBox."
		_fee_lbl.text = "EXTINCTION MODE MEMORIAL: %d FALLEN PARTNER(S) ARCHIVED" % GameState.extinction_memorial.size()

		var lines: Array[String] = []
		var start_i: int = maxi(0, GameState.extinction_memorial.size() - 5)
		for i in range(start_i, GameState.extinction_memorial.size()):
			var rec: Dictionary = GameState.extinction_memorial[i] as Dictionary
			lines.append("† %s (Lv.%d — %s)" % [
				str(rec.get("display_name", "???")).to_upper(),
				int(rec.get("level", 1)),
				str(rec.get("fallen_zone", "unknown")).replace("_", " ").to_upper(),
			])
		if not lines.is_empty():
			_memorial_lbl.text = "\n".join(lines)
			_memorial_lbl.visible = true
		_action_btn.text = "RETURN TO TITLE SCREEN"
		_style_button(_action_btn, Color(0.28, 0.10, 0.12), Color(0.98, 0.34, 0.38))
	else:
		_card_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.05, 0.07, 0.12, 0.97), Color(0.20, 0.92, 1.0), 2, 10))
		_title_lbl.text = "PROF. VON VALENCIUS — EMERGENCY COMMS"
		_title_lbl.add_theme_color_override("font_color", Color(0.32, 0.96, 1.0))
		_body_lbl.text = "All party vitals critical! Initiating Emergency Conduit Recall to %s..." % hub_name
		_fee_lbl.text = "Credit recovery fee deducted: %dG" % fee
		if archived_count > 0 or not pulled_backup.is_empty():
			var ext_msg := ""
			if archived_count > 0:
				ext_msg += "EXTINCTION: %d fallen partner(s) archived to Memorial. " % archived_count
			if not pulled_backup.is_empty():
				ext_msg += "Deployed %s from AmberBox!" % pulled_backup.to_upper()
			_memorial_lbl.text = ext_msg.strip_edges()
			_memorial_lbl.visible = true
		else:
			_memorial_lbl.visible = false
		_action_btn.text = "ENGAGE CONDUIT RECALL"
		_style_button(_action_btn, Color(0.10, 0.24, 0.30), Color(0.20, 0.92, 1.0))


func _unhandled_input(event: InputEvent) -> void:
	if not _awaiting_confirm or _confirmed:
		return
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		confirm_finish()


func confirm_finish() -> void:
	if _confirmed:
		return
	_confirmed = true
	_awaiting_confirm = false
	if is_instance_valid(_card_panel):
		_card_panel.visible = false
	if is_total_extinction:
		recall_completed.emit("title_screen")
	else:
		recall_ready_for_respawn.emit()


func play_arrival_flash_and_close() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("conduit_arrive", 0.02, 0.0)
	_arrival_flash = 1.0
	if is_inside_tree() and arrival_flash_sec > 0.01:
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.set_parallel(true)
		tw.tween_property(self, "_arrival_flash", 0.0, arrival_flash_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "_fade_alpha", 0.0, arrival_flash_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		await tw.finished
	else:
		_arrival_flash = 0.0
		_fade_alpha = 0.0
	recall_completed.emit("respawn")
	queue_free()


func get_headline_text() -> String:
	return _title_lbl.text if is_instance_valid(_title_lbl) else ""


func get_body_text() -> String:
	return _body_lbl.text if is_instance_valid(_body_lbl) else ""


func get_fee_text() -> String:
	return _fee_lbl.text if is_instance_valid(_fee_lbl) else ""


func _process(delta: float) -> void:
	_anim_t += delta
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func _make_box_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(pad)
	return sb


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)


func _style_button(btn: Button, bg: Color, border: Color) -> void:
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 8)
	btn.add_theme_stylebox_override("normal", _make_box_style(bg, border.darkened(0.25), 1, 5))
	btn.add_theme_stylebox_override("hover", _make_box_style(bg.lightened(0.16), border, 2, 5))
	btn.add_theme_stylebox_override("focus", _make_box_style(bg.lightened(0.18), border, 2, 5))
	btn.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))


class _ConduitRecallCanvas extends Control:
	var owner_overlay: BlackoutRecallOverlay = null

	func _draw() -> void:
		if owner_overlay == null:
			return
		var a: float = clampf(float(owner_overlay._fade_alpha), 0.0, 1.0)
		var flash: float = clampf(float(owner_overlay._arrival_flash), 0.0, 1.0)
		var t: float = float(owner_overlay._anim_t)
		var ext: bool = bool(owner_overlay.is_total_extinction)

		# 1. Obsidian storm-glass fade backdrop
		if a > 0.005:
			var bg := Color(0.04, 0.02, 0.03, a * 0.96) if ext else Color(0.02, 0.03, 0.06, a * 0.95)
			draw_rect(Rect2(Vector2.ZERO, size), bg)

			# Subtle horizontal cyan/amber conduit scanlines
			var line_col := Color(0.95, 0.28, 0.32, a * 0.14) if ext else Color(0.20, 0.92, 1.0, a * 0.12)
			var y: float = 0.0
			while y < size.y:
				draw_line(Vector2(0.0, y), Vector2(size.x, y), line_col, 1.0)
				y += 4.0

			# Procedural glitch-line static sweeps
			for g in range(3):
				var gy: float = fmod((t * (42.0 + float(g) * 19.0) + float(g) * 71.0), maxf(1.0, size.y))
				var g_col := Color(1.0, 0.72, 0.22, a * 0.22) if (g % 2 == 0 and not ext) else Color(0.24, 0.94, 1.0, a * 0.20)
				if ext:
					g_col = Color(0.96, 0.26, 0.30, a * 0.24)
				draw_rect(Rect2(0.0, gy, size.x, 2.0), g_col)

			# Concentric conduit-recall teleport rings
			var c: Vector2 = size * 0.5
			var ring_r: float = lerpf(24.0, 118.0, fmod(t * 0.7, 1.0))
			var ring_col := Color(0.96, 0.30, 0.34, a * 0.35) if ext else Color(0.20, 0.94, 1.0, a * 0.35)
			draw_arc(c, ring_r, 0.0, TAU, 40, ring_col, 1.8)
			draw_arc(c, maxf(10.0, 128.0 - ring_r), 0.0, TAU, 36, Color(1.0, 0.78, 0.24, a * 0.28), 1.2)

		# 2. Cyan Conduit-Arrival Flash Ring on Respawn
		if flash > 0.01:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.32, 0.96, 1.0, flash * 0.58))
			var c2: Vector2 = size * 0.5
			var expand_r: float = lerpf(16.0, maxf(size.x, size.y) * 0.65, 1.0 - flash)
			draw_arc(c2, expand_r, 0.0, TAU, 48, Color(0.85, 1.0, 1.0, flash * 0.92), 3.0)
