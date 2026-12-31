class_name AmbientBarkBubble
extends Node3D

## Sleek HD-2D Floating Ambient Bark Pill (res://overworld/ambient_bark_bubble.gd).
## Matches amber_hd2d_theme.tres:
##  - Dark-obsidian pill (#14161D, alpha = 0.90)
##  - Crisp 1px hammered-amber border (#C89B4B)
##  - Warm-ivory pixel text (#F5EFE6) with 1px dark drop shadow
## Screen-Space Viewport Clamping & High Render Priority:
##  - Projects the NPC's 3D head position onto a dedicated screen-space CanvasLayer (layer = 18)
##    strictly above 3D world props (streetlamps, trees, roofs) and clamps within SCREEN_MARGIN_PX (12px)
##    so ambient villager chatter NEVER clips off the viewport edges or gets hidden behind props!
## Proximity & Cooldown State Machine:
##  - Fades in ONLY when OverworldPlayer is within PROXIMITY_RADIUS_M (4.5m)
##  - Stays visible for DISPLAY_DURATION_SEC (3.0s)
##  - Fades out cleanly and waits COOLDOWN_SEC (10.0s) before triggering again
##  - Re-queries DialogueDatabase.get_bark(dialogue_id) on every trigger so StoryFlags update live!

enum BarkState {
	IDLE,
	FADING_IN,
	VISIBLE,
	FADING_OUT,
	COOLDOWN,
}

const PROXIMITY_RADIUS_M: float = 4.5
const EXIT_HYSTERESIS_M: float = 6.0
const DISPLAY_DURATION_SEC: float = 3.0
const COOLDOWN_SEC: float = 10.0
const FADE_DURATION_SEC: float = 0.24
const SCREEN_MARGIN_PX: float = 12.0

const BG_COLOR: Color = Color(0.078431, 0.086275, 0.113725, 0.90)      # #14161D @ 0.90
const BORDER_COLOR: Color = Color(0.784314, 0.607843, 0.294118, 0.96)  # #C89B4B
const TEXT_COLOR: Color = Color(0.960784, 0.937255, 0.901961, 1.0)     # #F5EFE6

var dialogue_id: String = ""
var base_y: float = 1.82
var state: BarkState = BarkState.IDLE
var state_timer: float = 0.0
var cooldown_remaining: float = 0.0
var current_alpha: float = 0.0
var current_text: String = ""

var _hud_layer: CanvasLayer = null
var _pill_panel: PanelContainer = null
var _label: Label = null
var _pill_size := Vector2(56.0, 16.0)
var _caret_tex_rect: TextureRect = null
var _bob_phase: float = 0.0
var _last_screen_rect: Rect2 = Rect2()
var _last_viewport_size: Vector2 = Vector2(384.0, 240.0)
var _last_owner_pos_3d: Vector3 = Vector3.ZERO
var _has_owner_pos: bool = false
var _last_bob_offset_y: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	# Hide immediately whenever Pause Menu, modal UI, or Dialogue pauses the scene tree!
	var paused_or_ui: bool = (
		(get_tree() != null and get_tree().paused)
		or (GameState != null and GameState.is_pause_menu_open)
		or MesozoicUIStyle.is_any_dialogue_open()
	)
	if paused_or_ui and (visible or (is_instance_valid(_hud_layer) and _hud_layer.visible)):
		force_hide_now()


func _exit_tree() -> void:
	if is_instance_valid(_hud_layer):
		_hud_layer.visible = false


func configure(p_dialogue_id: String, p_base_y: float = 1.82, p_bob_phase: float = 0.0) -> void:
	dialogue_id = p_dialogue_id.strip_edges().to_lower()
	base_y = p_base_y
	_bob_phase = p_bob_phase
	position = Vector3(0.0, base_y, 0.0)
	_ensure_visuals()
	var initial_text := resolve_live_bark_text()
	if not initial_text.is_empty():
		_apply_text(initial_text)
	state = BarkState.IDLE
	state_timer = 0.0
	cooldown_remaining = 0.0
	_set_visual_alpha(0.0)
	visible = false
	if is_instance_valid(_hud_layer):
		_hud_layer.visible = false


func resolve_live_bark_text() -> String:
	if dialogue_id.is_empty():
		return ""
	if not DialogueDatabase.allows_ambient_bark(dialogue_id):
		return ""
	return DialogueDatabase.get_bark(dialogue_id)


func reset_cooldown() -> void:
	cooldown_remaining = 0.0
	if state == BarkState.COOLDOWN:
		state = BarkState.IDLE
		state_timer = 0.0


func force_hide_now() -> void:
	state = BarkState.IDLE
	state_timer = 0.0
	_set_visual_alpha(0.0)
	visible = false
	if is_instance_valid(_hud_layer):
		_hud_layer.visible = false


func get_clamped_screen_rect() -> Rect2:
	return _last_screen_rect


func is_clamped_within_viewport(margin_px: float = SCREEN_MARGIN_PX) -> bool:
	if _last_screen_rect.size.x <= 0.0 or _last_viewport_size.x <= 0.0:
		return true
	var m := minf(margin_px, maxf(0.0, (_last_viewport_size.x - _last_screen_rect.size.x) * 0.5))
	var my := minf(margin_px, maxf(0.0, (_last_viewport_size.y - _last_screen_rect.size.y) * 0.5))
	return (
		_last_screen_rect.position.x >= m - 0.5
		and _last_screen_rect.position.y >= my - 0.5
		and (_last_screen_rect.position.x + _last_screen_rect.size.x) <= (_last_viewport_size.x - m + 0.5)
		and (_last_screen_rect.position.y + _last_screen_rect.size.y) <= (_last_viewport_size.y - my + 0.5)
	)


func update_proximity(delta: float, player_pos_3d: Vector3, owner_pos_3d: Vector3, anim_t: float, suppress: bool = false) -> void:
	_ensure_visuals()
	var safe_dt := maxf(0.0, delta)
	_last_owner_pos_3d = owner_pos_3d
	_has_owner_pos = true

	# Immediately suppress while paused, talking, or in cutscenes so barks never overlap UI.
	if suppress:
		if state == BarkState.FADING_IN or state == BarkState.VISIBLE or state == BarkState.FADING_OUT:
			state = BarkState.COOLDOWN
			cooldown_remaining = minf(COOLDOWN_SEC, maxf(cooldown_remaining, 2.5))
		_set_visual_alpha(0.0)
		visible = false
		if is_instance_valid(_hud_layer):
			_hud_layer.visible = false
		return

	var horiz_dist := Vector2(player_pos_3d.x - owner_pos_3d.x, player_pos_3d.z - owner_pos_3d.z).length()

	match state:
		BarkState.IDLE:
			if horiz_dist <= PROXIMITY_RADIUS_M:
				var live_txt := resolve_live_bark_text()
				if not live_txt.is_empty():
					_apply_text(live_txt)
					state = BarkState.FADING_IN
					state_timer = 0.0
					visible = true
					_set_visual_alpha(0.0)

		BarkState.FADING_IN:
			state_timer += safe_dt
			var t := clampf(state_timer / maxf(0.01, FADE_DURATION_SEC), 0.0, 1.0)
			var eased := 1.0 - pow(1.0 - t, 2.0)
			_set_visual_alpha(eased)
			_last_bob_offset_y = -(1.0 - eased) * 0.08 + sin(anim_t * 3.0 + _bob_phase) * 0.025
			position.y = base_y + _last_bob_offset_y
			if state_timer >= FADE_DURATION_SEC:
				state = BarkState.VISIBLE
				state_timer = 0.0
				_set_visual_alpha(1.0)

		BarkState.VISIBLE:
			state_timer += safe_dt
			# Refresh text live if a StoryFlag flipped while standing nearby
			var live_txt := resolve_live_bark_text()
			if live_txt.is_empty():
				state = BarkState.FADING_OUT
				state_timer = 0.0
			else:
				if live_txt != current_text:
					_apply_text(live_txt)
				_set_visual_alpha(1.0)
				_last_bob_offset_y = sin(anim_t * 3.0 + _bob_phase) * 0.025
				position.y = base_y + _last_bob_offset_y
				if state_timer >= DISPLAY_DURATION_SEC or horiz_dist > EXIT_HYSTERESIS_M:
					state = BarkState.FADING_OUT
					state_timer = 0.0

		BarkState.FADING_OUT:
			state_timer += safe_dt
			var t := clampf(state_timer / maxf(0.01, FADE_DURATION_SEC), 0.0, 1.0)
			var inv := 1.0 - t
			_set_visual_alpha(inv)
			_last_bob_offset_y = (1.0 - inv) * 0.04
			position.y = base_y + _last_bob_offset_y
			if state_timer >= FADE_DURATION_SEC:
				state = BarkState.COOLDOWN
				state_timer = 0.0
				cooldown_remaining = COOLDOWN_SEC
				_set_visual_alpha(0.0)
				visible = false

		BarkState.COOLDOWN:
			cooldown_remaining = maxf(0.0, cooldown_remaining - safe_dt)
			visible = false
			if cooldown_remaining <= 0.0:
				state = BarkState.IDLE
				state_timer = 0.0

	_sync_screen_space_position()


func _sync_screen_space_position() -> void:
	if not is_instance_valid(_hud_layer) or not is_instance_valid(_pill_panel):
		return
	if not visible or current_alpha <= 0.005:
		_hud_layer.visible = false
		return

	var vp := get_viewport()
	if vp == null:
		_hud_layer.visible = false
		return
	var cam := vp.get_camera_3d()
	if cam == null or not is_instance_valid(cam):
		_hud_layer.visible = false
		return

	var world_anchor := (_last_owner_pos_3d if _has_owner_pos else global_position) + Vector3(0.0, base_y + _last_bob_offset_y + 0.16, 0.0)
	if cam.is_position_behind(world_anchor):
		_hud_layer.visible = false
		return

	var vp_rect := vp.get_visible_rect()
	var vp_sz := vp_rect.size
	if vp_sz.x <= 1.0 or vp_sz.y <= 1.0:
		vp_sz = Vector2(384.0, 240.0)
	_last_viewport_size = vp_sz

	# Account for canvas_items logical coordinate space (384x240 base) vs physical viewport
	var raw_proj := cam.unproject_position(world_anchor)
	var logical_sz := Vector2(384.0, 240.0)
	var scale_to_logical := Vector2(logical_sz.x / vp_sz.x, logical_sz.y / vp_sz.y)
	var screen_pt := Vector2(raw_proj.x * scale_to_logical.x, raw_proj.y * scale_to_logical.y)
	_last_viewport_size = logical_sz

	# Never clamp off-screen NPC bark bubbles onto the top HUD/location banner!
	if screen_pt.y < 14.0 or screen_pt.y > logical_sz.y - 8.0 or screen_pt.x < -8.0 or screen_pt.x > logical_sz.x + 8.0:
		_hud_layer.visible = false
		return

	_pill_panel.size = _pill_size
	var pill_sz := _pill_panel.size

	# Scale 12px physical margin cleanly to logical canvas_items coords
	var margin_x := minf(SCREEN_MARGIN_PX, maxf(0.0, (logical_sz.x - pill_sz.x) * 0.5))
	var margin_y := minf(SCREEN_MARGIN_PX, maxf(0.0, (logical_sz.y - pill_sz.y) * 0.5))

	const BUBBLE_VERTICAL_LIFT_PX: float = 16.0
	var px := clampf(screen_pt.x - pill_sz.x * 0.5, margin_x, logical_sz.x - pill_sz.x - margin_x)
	var py := clampf(screen_pt.y - pill_sz.y - BUBBLE_VERTICAL_LIFT_PX, margin_y, logical_sz.y - pill_sz.y - margin_y)

	# Protect top-left ZoneBannerRibbon & top-right Objective Tracker from bark overlap
	var pill_rect := Rect2(Vector2(px, py), pill_sz)
	var banner_safe := Rect2(0.0, 0.0, 186.0, 46.0)
	var tracker_safe := Rect2(246.0, 0.0, 138.0, 48.0)
	if pill_rect.intersects(banner_safe):
		if screen_pt.y < 52.0:
			_hud_layer.visible = false
			return
		py = maxf(py, banner_safe.end.y + 2.0)
	elif pill_rect.intersects(tracker_safe):
		if screen_pt.y < 54.0:
			_hud_layer.visible = false
			return
		py = maxf(py, tracker_safe.end.y + 2.0)

	# Reserve the trainer's silhouette and let earlier speakers finish
	# before another nearby walker covers the same screen space.
	var candidate := Rect2(Vector2(px, py), pill_sz)
	if candidate.intersects(Rect2(173, 96, 38, 41)):
		py = 90.0 - pill_sz.y
		candidate.position.y = py
	if is_inside_tree():
		for other in get_tree().get_nodes_in_group("visible_bark_bubbles"):
			if other == self or not is_instance_valid(other._hud_layer) or not other._hud_layer.visible:
				continue
			if candidate.grow(4).intersects(other.get_clamped_screen_rect()):
				_hud_layer.visible = false
				return
		if not is_in_group("visible_bark_bubbles"):
			add_to_group("visible_bark_bubbles")
	_pill_panel.position = Vector2(roundf(px), roundf(py))
	_last_screen_rect = Rect2(_pill_panel.position, pill_sz)

	if is_instance_valid(_caret_tex_rect):
		var caret_x := clampf(screen_pt.x - _pill_panel.position.x - 3.5, 6.0, maxf(6.0, pill_sz.x - 13.0))
		_caret_tex_rect.position = Vector2(roundf(_pill_panel.position.x + caret_x), roundf(_pill_panel.position.y + pill_sz.y - 1.0))
	_hud_layer.visible = true


func _compute_pill_size() -> Vector2:
	var font := _label.get_theme_font("font")
	var font_size := _label.get_theme_font_size("font_size")
	var font_width := font.get_string_size(current_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var width := clampf(ceilf(font_width) + 14.0, 56.0, 260.0)
	var lines := TextParagraph.new()
	lines.width = width - 12.0
	lines.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	lines.add_string(current_text, font, font_size)
	var line_count := clampi(lines.get_line_count(), 1, _label.max_lines_visible)
	var height := line_count * font.get_height(font_size) + (line_count - 1) * _label.get_theme_constant("line_spacing") + 4.0
	return Vector2(width, maxf(16.0, ceilf(height)))


func _ensure_visuals() -> void:
	if is_instance_valid(_hud_layer) and is_instance_valid(_pill_panel) and is_instance_valid(_label):
		return

	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "ClampedBarkHUDLayer"
	_hud_layer.layer = 18 # Strictly above 3D world props/lamps/trees, cleanly below Pause Menu & Dialogue Box!
	_hud_layer.visible = false
	add_child(_hud_layer)

	_pill_panel = PanelContainer.new()
	_pill_panel.name = "ObsidianAmberPill"
	_pill_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pill_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb := StyleBoxFlat.new()
	sb.bg_color = BG_COLOR
	sb.border_color = BORDER_COLOR
	sb.anti_aliasing = false
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	_pill_panel.add_theme_stylebox_override("panel", sb)
	_hud_layer.add_child(_pill_panel)

	_label = Label.new()
	_label.name = "BarkText"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.max_lines_visible = 3
	_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font", ZoneBannerRibbon.get_subtitle_font())
	_label.add_theme_font_size_override("font_size", 9)
	_label.add_theme_color_override("font_color", TEXT_COLOR)
	_label.add_theme_color_override("font_shadow_color", Color(0.03, 0.04, 0.07, 0.96))
	_label.add_theme_constant_override("shadow_offset_x", 1)
	_label.add_theme_constant_override("shadow_offset_y", 1)
	_pill_panel.add_child(_label)

	# Tiny downward obsidian+gold pointer caret anchored right under the clamped pill!
	_caret_tex_rect = TextureRect.new()
	_caret_tex_rect.name = "PillCaret"
	_caret_tex_rect.texture = _build_caret_texture()
	_caret_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_caret_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caret_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP
	_hud_layer.add_child(_caret_tex_rect)


func _apply_text(text: String) -> void:
	current_text = text
	_ensure_visuals()
	_label.text = text
	_pill_size = _compute_pill_size()
	_pill_panel.size = _pill_size


func _set_visual_alpha(alpha: float) -> void:
	current_alpha = clampf(alpha, 0.0, 1.0)
	if is_instance_valid(_pill_panel):
		_pill_panel.modulate.a = current_alpha
	if is_instance_valid(_caret_tex_rect):
		_caret_tex_rect.modulate.a = current_alpha


static func _build_caret_texture() -> ImageTexture:
	var img := Image.create(7, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for row in range(4):
		var span := 3 - row
		for dx in range(-span, span + 1):
			var px := 3 + dx
			if abs(dx) == span:
				img.set_pixel(px, row, BORDER_COLOR)
			else:
				img.set_pixel(px, row, BG_COLOR)
	return ImageTexture.create_from_image(img)
