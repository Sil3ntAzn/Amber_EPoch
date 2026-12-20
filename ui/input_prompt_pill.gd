class_name InputPromptPill
extends Control

## Dynamic Gen 5 Paleo-Tech Input Prompt Pill (res://ui/input_prompt_pill.gd).
## Replaces hardcoded "[E]", "[TAB]", "[R]", and "[1-4]" prompt text across BattleHUD,
## FieldGearHUD, OverworldPlayer, and UI popups.
## - Listens automatically to TrainerSettings.input_device_changed & controls_changed.
## - Reads live bindings from InputMap.action_get_events(action_name).
## - Procedurally draws a crisp storm-glass keycap on keyboard or a circular/bumper
##   gamepad button badge on controller, using CanvasItem.TEXTURE_FILTER_NEAREST.

signal prompt_refreshed(device: String, glyph: String)

@export var action_name: String = "interact":
	set(value):
		action_name = value
		refresh()

@export var caption: String = "":
	set(value):
		caption = value
		refresh()

@export var fallback_key_label: String = "":
	set(value):
		fallback_key_label = value
		refresh()

@export var fallback_gamepad_label: String = "":
	set(value):
		fallback_gamepad_label = value
		refresh()

@export var accent_color: Color = Color("#C89B4B"):
	set(value):
		accent_color = value
		queue_redraw()

@export var caption_color: Color = Color("#F5EFE6"):
	set(value):
		caption_color = value
		queue_redraw()

@export var compact_mode: bool = false:
	set(value):
		compact_mode = value
		refresh()

@export var pixel_font: Font

var _resolved_device: String = "keyboard"
var _resolved_glyph: String = "E"
var _resolved_shape: String = "keycap" # "keycap" | "circle" | "bumper"
var _resolved_color: Color = Color("#C89B4B")


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_connect_settings()
	refresh()


func _exit_tree() -> void:
	if TrainerSettings != null:
		if TrainerSettings.input_device_changed.is_connected(_on_input_device_changed):
			TrainerSettings.input_device_changed.disconnect(_on_input_device_changed)
		if TrainerSettings.controls_changed.is_connected(_on_controls_changed):
			TrainerSettings.controls_changed.disconnect(_on_controls_changed)


func _connect_settings() -> void:
	if TrainerSettings == null:
		return
	if not TrainerSettings.input_device_changed.is_connected(_on_input_device_changed):
		TrainerSettings.input_device_changed.connect(_on_input_device_changed)
	if not TrainerSettings.controls_changed.is_connected(_on_controls_changed):
		TrainerSettings.controls_changed.connect(_on_controls_changed)


func configure(
	p_action_name: String,
	p_caption: String = "",
	p_accent: Color = Color("#C89B4B"),
	p_fallback_key: String = "",
	p_fallback_pad: String = "",
	p_compact: bool = false,
	p_font: Font = null
) -> InputPromptPill:
	action_name = p_action_name
	caption = p_caption
	accent_color = p_accent
	fallback_key_label = p_fallback_key
	fallback_gamepad_label = p_fallback_pad
	compact_mode = p_compact
	if p_font != null:
		pixel_font = p_font
	refresh()
	return self


func get_displayed_glyph() -> String:
	return _resolved_glyph


func get_active_device() -> String:
	return _resolved_device


func get_formatted_text() -> String:
	var badge := "(%s)" % _resolved_glyph if _resolved_device == "gamepad" else "[%s]" % _resolved_glyph
	if caption.is_empty():
		return badge
	return "%s %s" % [badge, caption]


func _on_input_device_changed(_device: String) -> void:
	refresh()


func _on_controls_changed(changed_action: String) -> void:
	if changed_action == action_name or changed_action.is_empty():
		refresh()


func refresh() -> void:
	var info: Dictionary = {}
	if TrainerSettings != null:
		info = TrainerSettings.get_action_prompt_info(action_name)
	else:
		info = { "device": "keyboard", "label": "", "shape": "keycap", "color": accent_color }

	_resolved_device = str(info.get("device", "keyboard"))
	_resolved_glyph = str(info.get("label", "")).strip_edges().to_upper()
	_resolved_shape = str(info.get("shape", "circle" if _resolved_device == "gamepad" else "keycap"))

	if _resolved_glyph.is_empty():
		if _resolved_device == "gamepad":
			_resolved_glyph = fallback_gamepad_label.strip_edges().to_upper() if not fallback_gamepad_label.is_empty() else "A"
			_resolved_shape = "circle" if _resolved_glyph.length() <= 1 else "bumper"
		else:
			_resolved_glyph = fallback_key_label.strip_edges().to_upper() if not fallback_key_label.is_empty() else action_name.substr(0, 3).to_upper()
			_resolved_shape = "keycap"

	if _resolved_device == "gamepad":
		_resolved_color = info.get("color", accent_color) as Color
	else:
		# Remap legacy neon-cyan keycap tints cleanly onto the unified carved-basalt aged-bronze/amber palette
		if accent_color.r < 0.30 and accent_color.g > 0.80 and accent_color.b > 0.90:
			_resolved_color = Color("#C89B4B")
		else:
			_resolved_color = accent_color

	_update_min_size()
	queue_redraw()
	prompt_refreshed.emit(_resolved_device, _resolved_glyph)


func _active_font() -> Font:
	if pixel_font != null:
		return pixel_font
	return MesozoicUIStyle.get_pixel_font()


func _update_min_size() -> void:
	var h: float = 12.0 if compact_mode else 15.0
	var glyph_w: float = maxf(h, float(_resolved_glyph.length()) * (5.2 if compact_mode else 6.0) + (6.0 if compact_mode else 8.0))
	var cap_w: float = 0.0
	if not caption.is_empty():
		cap_w = 4.0 + float(caption.length()) * (5.2 if compact_mode else 5.8)
	custom_minimum_size = Vector2(ceilf(glyph_w + cap_w), h)


func _draw() -> void:
	var f: Font = _active_font()
	var font_sz: int = 6 if compact_mode else 7
	var h: float = maxf(12.0 if compact_mode else 15.0, size.y)
	var badge_h: float = 11.0 if compact_mode else 14.0
	var badge_y: float = floorf((h - badge_h) * 0.5)
	var badge_w: float = maxf(badge_h, float(_resolved_glyph.length()) * (5.2 if compact_mode else 6.0) + (6.0 if compact_mode else 8.0))
	var rect := Rect2(Vector2(0.0, badge_y), Vector2(badge_w, badge_h))

	if _resolved_device == "gamepad" and _resolved_shape == "circle":
		# Crisp circular gamepad face button (A / B / X / Y)
		var r: float = badge_h * 0.5
		var center := Vector2(r, badge_y + r)
		draw_circle(center, r, Color(0.05, 0.07, 0.12, 0.96))
		draw_circle(center, maxf(2.0, r - 1.5), _resolved_color.darkened(0.62))
		draw_arc(center, r - 0.5, 0.0, TAU, 20, _resolved_color, 1.3, false)
		badge_w = badge_h
		rect = Rect2(Vector2(0.0, badge_y), Vector2(badge_w, badge_h))
	elif _resolved_device == "gamepad":
		# Storm-glass shoulder / trigger pill (LB / RB / LT / RT / VIEW / MENU)
		draw_rect(rect, Color(0.06, 0.09, 0.15, 0.96), true)
		draw_line(Vector2(rect.position.x + 2.0, rect.position.y + 1.0), Vector2(rect.end.x - 2.0, rect.position.y + 1.0), _resolved_color.lightened(0.28), 1.0)
		draw_rect(rect, _resolved_color, false, 1.2)
	else:
		# Raised beveled carved-basalt & aged-bronze keycap badge ([ENT], [ESC], [E], [TAB])
		var br_hi := _resolved_color.lightened(0.28)
		var br_lo := _resolved_color.darkened(0.45)
		# Drop shadow + raised keycap body
		draw_rect(Rect2(rect.position + Vector2(0.0, 1.0), rect.size), Color(0.03, 0.03, 0.05, 0.72), true)
		draw_rect(rect, Color("#1D1F28"), true)
		# Upper metallic keycap sheen & raised 3D bottom lip
		draw_rect(Rect2(rect.position.x + 1.0, rect.position.y + 1.0, rect.size.x - 2.0, 2.0), Color(1.0, 0.92, 0.72, 0.14), true)
		draw_rect(Rect2(rect.position.x + 1.0, rect.end.y - 2.5, rect.size.x - 2.0, 2.0), br_lo, true)
		# Chamfered aged-bronze outer bevel rim (bright top/left, shadowed bottom/right)
		draw_line(Vector2(rect.position.x + 1.0, rect.position.y), Vector2(rect.end.x - 1.0, rect.position.y), br_hi, 1.0)
		draw_line(Vector2(rect.position.x, rect.position.y + 1.0), Vector2(rect.position.x, rect.end.y - 1.0), br_hi.darkened(0.10), 1.0)
		draw_line(Vector2(rect.position.x + 1.0, rect.end.y), Vector2(rect.end.x - 1.0, rect.end.y), br_lo, 1.0)
		draw_line(Vector2(rect.end.x, rect.position.y + 1.0), Vector2(rect.end.x, rect.end.y - 1.0), _resolved_color.darkened(0.22), 1.0)

	# Centered glyph text inside badge
	if f != null:
		var text_col: Color = _resolved_color.lightened(0.32) if _resolved_device == "gamepad" else Color(0.96, 0.98, 1.0)
		var glyph_size: Vector2 = f.get_string_size(_resolved_glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz)
		var gx: float = floorf(rect.position.x + (rect.size.x - glyph_size.x) * 0.5)
		var gy: float = floorf(rect.position.y + (rect.size.y + glyph_size.y * 0.62) * 0.5)
		draw_string(f, Vector2(gx, gy), _resolved_glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, text_col)

		if not caption.is_empty():
			var cap_sz: int = 6 if compact_mode else 7
			var cap_size: Vector2 = f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, cap_sz)
			var cx: float = floorf(rect.end.x + 4.0)
			var cy: float = floorf(badge_y + (badge_h + cap_size.y * 0.62) * 0.5)
			draw_string(f, Vector2(cx, cy), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, cap_sz, caption_color)
