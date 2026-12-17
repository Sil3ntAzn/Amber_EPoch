class_name CinematicIntro
extends Node2D

## Skippable Gen 5 (Black 2 & White 2) Paleo-Tech Opening Cinematic (10.0s timeline).
## Beat 1 (0.0s–3.5s): 2.5D Triassic Basin & Storm-Glass Tower vista pan + telemetry HUD
## Beat 2 (3.5s–7.5s): Rapid diagonal panel wipes (Kindlony, Finnyx, Cycylo) + Rival Vex glitch
## Beat 3 (7.5s–10.0s): Apex silhouette lock-on rings, glowing eyes, energy surge & white flash
## Instant Skip: ui_accept / ui_cancel / left-click triggers 0.25s white flash -> TitleScreen

signal beat_started(beat_index: int)
signal intro_skipped
signal intro_finished(target_scene: String)

const VIEW_W: float = 384.0
const VIEW_H: float = 240.0

@export_group("Flow & Transitions")
@export_file("*.tscn") var title_screen_scene_path: String = "res://ui/title_screen.tscn"
@export var auto_start: bool = true
@export var perform_scene_change: bool = true
@export var skip_flash_duration: float = 0.25
@export var pixel_font: Font

@export_group("Custom Pixel-Art Texture Overrides")
@export var sky_caldera_texture: Texture2D
@export var storm_towers_texture: Texture2D
@export var prehistoric_ferns_texture: Texture2D
@export var foreground_basalt_texture: Texture2D
@export var kindlony_texture: Texture2D
@export var finnyx_texture: Texture2D
@export var cycylo_texture: Texture2D
@export var rival_vex_texture: Texture2D
@export var apex_silhouette_texture: Texture2D

var intro_camera: Camera2D = null
var vista_parallax: ParallaxBackground = null
var hd2d_stage: HD2DFrontendStage = null
var ember_particles: CPUParticles2D = null
var data_mote_particles: CPUParticles2D = null
var cinema_hud: CanvasLayer = null

var _diagonal_showcase: _DiagonalShowcaseLayer = null
var _apex_surge: _ApexSurgeLayer = null
var _telemetry_ring: _TelemetryCornerRing = null
var _letterbox_top: ColorRect = null
var _letterbox_bottom: ColorRect = null
var _caption_label: Label = null
var _skip_hint: Label = null
var _flash_overlay: ColorRect = null

var _timeline_tween: Tween = null
var _skip_tween: Tween = null
var _current_beat: int = 0
var _is_skipping: bool = false
var _is_finished: bool = false
var _elapsed: float = 0.0
var _shake_trauma: float = 0.0
var _base_cam_pos: Vector2 = Vector2(192.0, 120.0)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_scene_structure()
	if AudioManager != null:
		AudioManager.enter_scenario("OPENING_CINEMATIC")
	if auto_start:
		start_cinematic()


func _ensure_scene_structure() -> void:
	# 1. Camera2D for smooth pan, zoom, and Beat 3 trauma shake
	intro_camera = get_node_or_null("IntroCamera") as Camera2D
	if intro_camera == null:
		intro_camera = Camera2D.new()
		intro_camera.name = "IntroCamera"
		add_child(intro_camera)
	intro_camera.position = _base_cam_pos
	intro_camera.zoom = Vector2.ONE
	intro_camera.enabled = true
	intro_camera.make_current()

	# 2. 2.5D Triassic Basin + Storm-Glass Horizon ParallaxBackground (backed by title_backdrop.png)
	var default_sky := sky_caldera_texture
	if default_sky == null and ResourceLoader.exists("res://assets/ui/title_backdrop.png"):
		default_sky = ResourceLoader.load("res://assets/ui/title_backdrop.png") as Texture2D

	vista_parallax = get_node_or_null("VistaParallax") as ParallaxBackground
	if vista_parallax == null:
		vista_parallax = ParallaxBackground.new()
		vista_parallax.name = "VistaParallax"
		add_child(vista_parallax)
	vista_parallax.layer = -10
	_ensure_parallax_layer("SkyCalderaLayer", Vector2(0.16, 0.08), "sky", default_sky)
	if default_sky == null:
		_ensure_parallax_layer("StormGlassTowerLayer", Vector2(0.42, 0.22), "towers", storm_towers_texture)
		_ensure_parallax_layer("PrehistoricFernLayer", Vector2(0.74, 0.42), "ferns", prehistoric_ferns_texture)
		_ensure_parallax_layer("ForegroundBasaltLayer", Vector2(1.06, 0.60), "foreground", foreground_basalt_texture)

	# 3. Drifting Volcanic Embers + Rising Cyan Data Motes
	ember_particles = get_node_or_null("EmberParticles") as CPUParticles2D
	if ember_particles == null:
		ember_particles = CPUParticles2D.new()
		ember_particles.name = "EmberParticles"
		add_child(ember_particles)
	ember_particles.position = Vector2(220.0, 232.0)
	ember_particles.z_index = 2
	ember_particles.amount = 34
	ember_particles.lifetime = 3.2
	ember_particles.preprocess = 1.6
	ember_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	ember_particles.emission_rect_extents = Vector2(230.0, 10.0)
	ember_particles.direction = Vector2(-0.35, -1.0)
	ember_particles.spread = 22.0
	ember_particles.gravity = Vector2(6.0, -14.0)
	ember_particles.initial_velocity_min = 18.0
	ember_particles.initial_velocity_max = 46.0
	ember_particles.scale_amount_min = 1.5
	ember_particles.scale_amount_max = 3.0
	ember_particles.color = Color(1.0, 0.56, 0.16, 0.92)
	ember_particles.emitting = true

	data_mote_particles = get_node_or_null("DataMoteParticles") as CPUParticles2D
	if data_mote_particles == null:
		data_mote_particles = CPUParticles2D.new()
		data_mote_particles.name = "DataMoteParticles"
		add_child(data_mote_particles)
	data_mote_particles.position = Vector2(220.0, 224.0)
	data_mote_particles.z_index = 3
	data_mote_particles.amount = 26
	data_mote_particles.lifetime = 3.6
	data_mote_particles.preprocess = 1.4
	data_mote_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	data_mote_particles.emission_rect_extents = Vector2(220.0, 12.0)
	data_mote_particles.direction = Vector2(0.0, -1.0)
	data_mote_particles.spread = 8.0
	data_mote_particles.gravity = Vector2(0.0, -10.0)
	data_mote_particles.initial_velocity_min = 16.0
	data_mote_particles.initial_velocity_max = 38.0
	data_mote_particles.scale_amount_min = 1.5
	data_mote_particles.scale_amount_max = 2.5
	data_mote_particles.color = Color(0.22, 0.94, 1.0, 0.72)
	data_mote_particles.emitting = true

	# Mount live 3D HD-2D Volcanic-Amber Flyover Stage (hide legacy flat 2D backdrop)
	vista_parallax.visible = false
	ember_particles.visible = false
	data_mote_particles.visible = false
	hd2d_stage = HD2DFrontendStage.new()
	hd2d_stage.name = "HD2DCinematicStage"
	add_child(hd2d_stage)
	hd2d_stage.setup_stage("cinematic")

	# 4. Cinema HUD CanvasLayer
	cinema_hud = get_node_or_null("CinemaHUD") as CanvasLayer
	if cinema_hud == null:
		cinema_hud = CanvasLayer.new()
		cinema_hud.name = "CinemaHUD"
		add_child(cinema_hud)
	cinema_hud.layer = 10

	var ui_root := cinema_hud.get_node_or_null("UIRoot") as Control
	if ui_root == null:
		ui_root = Control.new()
		ui_root.name = "UIRoot"
		ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
		ui_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cinema_hud.add_child(ui_root)

	# Beat 2 Diagonal Panel Cuts
	_diagonal_showcase = ui_root.get_node_or_null("DiagonalShowcase") as _DiagonalShowcaseLayer
	if _diagonal_showcase == null:
		_diagonal_showcase = _DiagonalShowcaseLayer.new()
		_diagonal_showcase.name = "DiagonalShowcase"
		ui_root.add_child(_diagonal_showcase)
	_diagonal_showcase.set_anchors_preset(Control.PRESET_FULL_RECT)
	_diagonal_showcase.owner_intro = self
	_diagonal_showcase.visible = false

	# Beat 3 Apex Silhouette & Energy Surge
	_apex_surge = ui_root.get_node_or_null("ApexSurgeLayer") as _ApexSurgeLayer
	if _apex_surge == null:
		_apex_surge = _ApexSurgeLayer.new()
		_apex_surge.name = "ApexSurgeLayer"
		ui_root.add_child(_apex_surge)
	_apex_surge.set_anchors_preset(Control.PRESET_FULL_RECT)
	_apex_surge.owner_intro = self
	_apex_surge.visible = false

	# Corner Telemetry Holographic HUD Ring
	_telemetry_ring = ui_root.get_node_or_null("TelemetryCornerRing") as _TelemetryCornerRing
	if _telemetry_ring == null:
		_telemetry_ring = _TelemetryCornerRing.new()
		_telemetry_ring.name = "TelemetryCornerRing"
		ui_root.add_child(_telemetry_ring)
	_telemetry_ring.position = Vector2(VIEW_W - 32.0, 44.0)

	# Cinema Letterboxing Bars
	_letterbox_top = _ensure_color_rect(ui_root, "LetterboxTop", Color(0.02, 0.02, 0.04, 1.0))
	_letterbox_top.position = Vector2(0.0, 0.0)
	_letterbox_top.size = Vector2(VIEW_W, 20.0)

	_letterbox_bottom = _ensure_color_rect(ui_root, "LetterboxBottom", Color(0.02, 0.02, 0.04, 1.0))
	_letterbox_bottom.position = Vector2(0.0, VIEW_H - 22.0)
	_letterbox_bottom.size = Vector2(VIEW_W, 22.0)

	# Subtitle Caption inside Bottom Letterbox
	_caption_label = ui_root.get_node_or_null("CaptionLabel") as Label
	if _caption_label == null:
		_caption_label = Label.new()
		_caption_label.name = "CaptionLabel"
		ui_root.add_child(_caption_label)
	_caption_label.position = Vector2(10.0, VIEW_H - 18.0)
	_caption_label.size = Vector2(VIEW_W - 110.0, 16.0)
	_style_label(_caption_label, 8, Color(0.92, 0.96, 1.0))

	# Subtle Skip Prompt
	_skip_hint = ui_root.get_node_or_null("SkipHintLabel") as Label
	if _skip_hint == null:
		_skip_hint = Label.new()
		_skip_hint.name = "SkipHintLabel"
		ui_root.add_child(_skip_hint)
	_skip_hint.text = "[ENTER / CLICK] SKIP"
	_skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_hint.position = Vector2(VIEW_W - 118.0, VIEW_H - 17.0)
	_skip_hint.size = Vector2(110.0, 14.0)
	_style_label(_skip_hint, 7, Color(0.45, 0.90, 0.96, 0.80))

	# Fullscreen Fade / White Flash Overlay
	_flash_overlay = _ensure_color_rect(ui_root, "FlashOverlay", Color(0.0, 0.0, 0.0, 1.0))
	_flash_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_overlay.z_index = 40


func _ensure_parallax_layer(layer_name: String, scale_vec: Vector2, kind: String, tex_override: Texture2D) -> ParallaxLayer:
	var layer := vista_parallax.get_node_or_null(layer_name) as ParallaxLayer
	if layer == null:
		layer = ParallaxLayer.new()
		layer.name = layer_name
		vista_parallax.add_child(layer)
	layer.motion_scale = scale_vec
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var vis := layer.get_node_or_null("Visual") as _VistaPlaneVisual
	if vis == null:
		vis = _VistaPlaneVisual.new()
		vis.name = "Visual"
		layer.add_child(vis)
	vis.plane_kind = kind
	vis.override_texture = tex_override
	vis.sync_override()
	return layer


func _ensure_color_rect(parent: Node, rect_name: String, col: Color) -> ColorRect:
	var r := parent.get_node_or_null(rect_name) as ColorRect
	if r == null:
		r = ColorRect.new()
		r.name = rect_name
		parent.add_child(r)
	r.color = col
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06))
	lbl.add_theme_constant_override("outline_size", 2)


func get_current_beat() -> int:
	return _current_beat


func is_skipping() -> bool:
	return _is_skipping


func start_cinematic() -> void:
	if is_instance_valid(_timeline_tween):
		_timeline_tween.kill()
	_is_skipping = false
	_is_finished = false
	_current_beat = 1
	_shake_trauma = 0.0
	_base_cam_pos = Vector2(192.0, 120.0)
	intro_camera.position = _base_cam_pos
	intro_camera.zoom = Vector2.ONE
	_diagonal_showcase.visible = false
	_apex_surge.visible = false
	_telemetry_ring.visible = true
	_flash_overlay.color = Color(0.0, 0.0, 0.0, 1.0)
	_caption_label.text = "TRIASSIC BASIN — SECTOR 07 // PALEO-TECH FRONTIER"
	if is_instance_valid(hd2d_stage):
		hd2d_stage.set_cinematic_beat(1)
	beat_started.emit(1)

	# Single unified 10.0s Tween timeline spanning Beats 1, 2, and 3
	_timeline_tween = create_tween()

	# === BEAT 1: Paleo-Tech Vista Pan (0.0s -> 3.5s) ===
	_timeline_tween.tween_property(_flash_overlay, "color:a", 0.0, 0.85).set_trans(Tween.TRANS_SINE)
	_timeline_tween.parallel().tween_property(self, "_base_cam_pos", Vector2(276.0, 112.0), 3.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_timeline_tween.parallel().tween_property(intro_camera, "zoom", Vector2(1.13, 1.13), 3.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# === BEAT 2: Starter & Rival Diagonal Cuts (3.5s -> 7.5s) ===
	_timeline_tween.tween_callback(_begin_beat_2)
	# Cut 1: Kindlony (3.5s -> 4.6s)
	_timeline_tween.tween_callback(_show_starter_cut.bind("kindlony", "KINDLONY // BLAZE RAPTOR", Color(1.0, 0.36, 0.18), Color(1.0, 0.80, 0.24), 1))
	_timeline_tween.tween_interval(1.10)
	# Cut 2: Finnyx (4.6s -> 5.7s)
	_timeline_tween.tween_callback(_show_starter_cut.bind("finnyx", "FINNYX // TIDE FIN", Color(0.16, 0.78, 1.0), Color(0.68, 0.96, 1.0), -1))
	_timeline_tween.tween_interval(1.10)
	# Cut 3: Cycylo (5.7s -> 6.8s)
	_timeline_tween.tween_callback(_show_starter_cut.bind("cycylo", "CYCYLO // CANOPY HORN", Color(0.26, 0.90, 0.44), Color(0.96, 0.82, 0.26), 1))
	_timeline_tween.tween_interval(1.10)
	# Cut 4: Rival Vex Glitch Flash (6.8s -> 7.5s)
	_timeline_tween.tween_callback(_show_rival_vex_cut)
	_timeline_tween.tween_interval(0.70)

	# === BEAT 3: Apex Silhouette & Energy Surge (7.5s -> 10.0s) ===
	_timeline_tween.tween_callback(_begin_beat_3)
	_timeline_tween.tween_property(_apex_surge, "surge_progress", 1.0, 1.95).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_timeline_tween.parallel().tween_property(self, "_shake_trauma", 9.0, 1.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_timeline_tween.parallel().tween_property(intro_camera, "zoom", Vector2(1.22, 1.22), 1.95).set_trans(Tween.TRANS_CUBIC)
	# Climactic full-screen white flash handoff (9.45s -> 10.0s)
	_timeline_tween.tween_callback(func() -> void:
		_flash_overlay.color = Color(1.0, 1.0, 1.0, 0.0)
		BattleSFX.play_cue("level_up", self)
	)
	_timeline_tween.tween_property(_flash_overlay, "color:a", 1.0, 0.55).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_timeline_tween.tween_callback(_complete_to_title_screen)


func _begin_beat_2() -> void:
	_current_beat = 2
	_telemetry_ring.visible = false
	_diagonal_showcase.visible = not is_instance_valid(hd2d_stage)
	if is_instance_valid(hd2d_stage):
		hd2d_stage.set_cinematic_beat(2)
	beat_started.emit(2)


func _show_starter_cut(species_id: String, title_text: String, primary: Color, secondary: Color, dir: int) -> void:
	var tex := _resolve_species_override(species_id)
	_diagonal_showcase.show_cut(title_text, primary, secondary, tex, dir, false)
	_caption_label.text = title_text
	BattleSFX.play_cue("parry", self)


func _show_rival_vex_cut() -> void:
	var tex := rival_vex_texture
	if tex == null:
		tex = BW2SpriteAtlas.load_tex("res://assets/characters/rival_kael.png")
	_diagonal_showcase.show_cut("RIVAL VEX // APEX CHALLENGER", Color(0.14, 0.88, 0.98), Color(1.0, 0.68, 0.18), tex, -1, true)
	_caption_label.text = "RIVAL VEX // \"LET'S SEE WHAT YOUR PARTNER CAN DO!\""
	BattleSFX.play_cue("door_slide", self)


func _begin_beat_3() -> void:
	_current_beat = 3
	_diagonal_showcase.visible = false
	_apex_surge.visible = not is_instance_valid(hd2d_stage)
	_apex_surge.surge_progress = 0.0
	if is_instance_valid(hd2d_stage):
		hd2d_stage.set_cinematic_beat(3)
	var leg_tex := apex_silhouette_texture
	if leg_tex == null and ResourceLoader.exists("res://assets/ui/title_legendary_art.png"):
		leg_tex = ResourceLoader.load("res://assets/ui/title_legendary_art.png") as Texture2D
	if leg_tex == null:
		leg_tex = BW2SpriteAtlas.get_species_texture("ignition_fossil")
	_apex_surge.apex_tex = leg_tex
	_caption_label.text = "EPOCH AMBER RESONANCE DETECTED — APEX SIGNAL LOCKED!"
	if AudioManager != null:
		AudioManager.play_cry("ignition_fossil", 0.92)
	BattleSFX.play_cue("evolve", self)
	beat_started.emit(3)


func _resolve_species_override(species_id: String) -> Texture2D:
	match species_id:
		"kindlony":
			if kindlony_texture != null:
				return kindlony_texture
		"finnyx":
			if finnyx_texture != null:
				return finnyx_texture
		"cycylo":
			if cycylo_texture != null:
				return cycylo_texture
	return BW2SpriteAtlas.get_species_texture(species_id)


func _input(event: InputEvent) -> void:
	if _is_skipping or _is_finished:
		return
	var wants_skip := event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")
	if not wants_skip and event is InputEventKey:
		var k := event as InputEventKey
		wants_skip = k.pressed and not k.echo and (k.keycode == KEY_Z or k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER or k.keycode == KEY_SPACE)
	if not wants_skip and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		wants_skip = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	if wants_skip:
		get_viewport().set_input_as_handled()
		skip_intro()


func skip_intro() -> void:
	if _is_skipping or _is_finished:
		return
	_is_skipping = true
	if is_instance_valid(_timeline_tween):
		_timeline_tween.kill()
	if is_instance_valid(_skip_tween):
		_skip_tween.kill()

	intro_skipped.emit()
	BattleSFX.play_cue("confirm", self)
	_flash_overlay.color = Color(1.0, 1.0, 1.0, 0.0)
	_skip_tween = create_tween()
	_skip_tween.tween_property(_flash_overlay, "color:a", 1.0, maxf(0.05, skip_flash_duration)).set_trans(Tween.TRANS_SINE)
	_skip_tween.tween_callback(_complete_to_title_screen)


func _complete_to_title_screen() -> void:
	if _is_finished:
		return
	_is_finished = true
	GameState.title_entry_white_flash = true
	intro_finished.emit(title_screen_scene_path)
	if perform_scene_change and not title_screen_scene_path.is_empty() and is_inside_tree() and get_tree() != null:
		get_tree().change_scene_to_file(title_screen_scene_path)


func _process(delta: float) -> void:
	_elapsed += delta
	if is_instance_valid(_skip_hint):
		_skip_hint.modulate.a = 0.45 + 0.55 * absf(sin(_elapsed * 3.4))

	if is_instance_valid(intro_camera):
		var shake_offset := Vector2.ZERO
		if _shake_trauma > 0.05:
			shake_offset = Vector2(
				randf_range(-_shake_trauma, _shake_trauma),
				randf_range(-_shake_trauma, _shake_trauma)
			)
		intro_camera.position = _base_cam_pos + shake_offset

	if is_instance_valid(_telemetry_ring) and _telemetry_ring.visible:
		_telemetry_ring.queue_redraw()
	if is_instance_valid(_diagonal_showcase) and _diagonal_showcase.visible:
		_diagonal_showcase.advance(delta)
	if is_instance_valid(_apex_surge) and _apex_surge.visible:
		_apex_surge.advance(delta)


# ==============================================================================
# Procedural Visual Layers (Zero Placeholder Stubs)
# ==============================================================================

class _VistaPlaneVisual extends Node2D:
	var plane_kind: String = "sky"
	var override_texture: Texture2D = null
	var _sprite: Sprite2D = null
	var _t: float = 0.0

	func sync_override() -> void:
		if override_texture != null:
			if not is_instance_valid(_sprite):
				_sprite = Sprite2D.new()
				_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				_sprite.centered = false
				add_child(_sprite)
			_sprite.texture = override_texture
			var sz := override_texture.get_size()
			if sz.x > 0.0 and sz.y > 0.0:
				var sc := maxf(460.0 / sz.x, 260.0 / sz.y)
				_sprite.scale = Vector2(sc, sc)
				_sprite.position = Vector2(-36.0, -10.0)
			_sprite.visible = true
		elif is_instance_valid(_sprite):
			_sprite.visible = false

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		if is_instance_valid(_sprite) and _sprite.visible:
			return
		var pulse := 0.65 + 0.35 * sin(_t * 3.2)
		match plane_kind:
			"sky":
				# Volcanic twilight gradient sky + Triassic caldera skyline
				for y in range(0, 260, 4):
					var f := clampf(float(y) / 240.0, 0.0, 1.0)
					var col := Color(0.05, 0.07, 0.14).lerp(Color(0.28, 0.12, 0.14), f * f)
					if f > 0.62:
						col = col.lerp(Color(0.68, 0.30, 0.14), (f - 0.62) / 0.38)
					draw_rect(Rect2(-60.0, float(y) - 10.0, 620.0, 5.0), col)
				# Distant glowing volcanic caldera peak + magma plume glow
				draw_circle(Vector2(215.0, 108.0), 44.0, Color(1.0, 0.48, 0.14, 0.18 * pulse))
				draw_colored_polygon(PackedVector2Array([
					Vector2(-40.0, 220.0), Vector2(95.0, 126.0), Vector2(182.0, 88.0),
					Vector2(246.0, 88.0), Vector2(342.0, 134.0), Vector2(540.0, 220.0),
				]), Color(0.11, 0.09, 0.15))
				# Magma fissure rim glow inside caldera
				draw_line(Vector2(186.0, 89.0), Vector2(242.0, 89.0), Color(1.0, 0.62, 0.18, 0.85 * pulse), 2.5)
				# Subtle paleo-tech horizon scanlines
				for sy in range(18, 224, 6):
					draw_line(Vector2(-40.0, float(sy)), Vector2(540.0, float(sy)), Color(0.18, 0.90, 0.98, 0.03), 1.0)
			"towers":
				# Sleek Gen 5 storm-glass research towers with pulsing amber & cyan conduits
				var towers: Array[Rect2] = [
					Rect2(58.0, 96.0, 34.0, 140.0),
					Rect2(138.0, 74.0, 42.0, 162.0),
					Rect2(274.0, 82.0, 38.0, 154.0),
					Rect2(354.0, 98.0, 36.0, 138.0),
				]
				for idx in range(towers.size()):
					var r: Rect2 = towers[idx]
					draw_rect(r, Color(0.12, 0.16, 0.24))
					draw_rect(Rect2(r.position.x + 3.0, r.position.y + 4.0, r.size.x - 6.0, r.size.y - 8.0), Color(0.16, 0.24, 0.34))
					# Brushed titanium ribs
					draw_rect(Rect2(r.position.x, r.position.y, 2.5, r.size.y), Color(0.46, 0.54, 0.64))
					draw_rect(Rect2(r.end.x - 2.5, r.position.y, 2.5, r.size.y), Color(0.46, 0.54, 0.64))
					# Pulsing vertical amber energy conduit
					var cx := r.position.x + r.size.x * 0.5
					draw_line(Vector2(cx, r.position.y + 8.0), Vector2(cx, r.end.y), Color(1.0, 0.68, 0.20, 0.85 * pulse), 2.0)
					# Glowing cyan window bands
					for wy in range(int(r.position.y) + 14, int(r.end.y) - 18, 12):
						draw_rect(Rect2(r.position.x + 5.0, float(wy), r.size.x - 10.0, 3.0), Color(0.20, 0.90, 0.98, 0.45 * pulse))
					# Antenna spire + beacon
					draw_line(Vector2(cx, r.position.y), Vector2(cx, r.position.y - 16.0), Color(0.56, 0.64, 0.74), 1.5)
					draw_circle(Vector2(cx, r.position.y - 16.0), 2.2, Color(0.22, 0.94, 1.0, pulse))
			"ferns":
				# Prehistoric giant fern silhouettes & Triassic canopy
				draw_rect(Rect2(-40.0, 178.0, 620.0, 72.0), Color(0.07, 0.10, 0.13))
				for fx: float in [24.0, 96.0, 188.0, 260.0, 338.0, 424.0]:
					var stem_h := 36.0 + fmod(fx, 19.0)
					var top := Vector2(fx, 184.0 - stem_h)
					draw_line(Vector2(fx, 188.0), top, Color(0.06, 0.13, 0.14), 3.0)
					for frond_dir: float in [-1.0, 1.0]:
						draw_colored_polygon(PackedVector2Array([
							top,
							top + Vector2(frond_dir * 26.0, -5.0),
							top + Vector2(frond_dir * 34.0, 8.0),
							top + Vector2(frond_dir * 12.0, 6.0),
						]), Color(0.07, 0.16, 0.16))
			"foreground":
				# Dark volcanic basalt foreground cliffs + glowing amber conduits
				draw_colored_polygon(PackedVector2Array([
					Vector2(-40.0, 250.0), Vector2(-40.0, 198.0), Vector2(88.0, 212.0),
					Vector2(210.0, 206.0), Vector2(360.0, 194.0), Vector2(540.0, 210.0), Vector2(540.0, 250.0),
				]), Color(0.04, 0.05, 0.08))
				draw_line(Vector2(-40.0, 200.0), Vector2(88.0, 214.0), Color(1.0, 0.64, 0.20, 0.60 * pulse), 1.5)
				draw_line(Vector2(210.0, 208.0), Vector2(360.0, 196.0), Color(0.18, 0.90, 0.98, 0.55 * pulse), 1.5)


class _TelemetryCornerRing extends Node2D:
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta

	func _draw() -> void:
		var c := Color(0.20, 0.92, 0.98, 0.45)
		var a := Color(1.0, 0.72, 0.24, 0.55)
		draw_arc(Vector2.ZERO, 14.0, _t * 1.4, _t * 1.4 + PI * 1.35, 24, c, 1.5)
		draw_arc(Vector2.ZERO, 9.0, -_t * 2.2, -_t * 2.2 + PI * 1.1, 18, a, 1.0)
		draw_circle(Vector2.ZERO, 2.0, c)


class _DiagonalShowcaseLayer extends Control:
	var owner_intro: CinematicIntro = null
	var _title: String = ""
	var _primary: Color = Color(1.0, 0.4, 0.2)
	var _secondary: Color = Color(1.0, 0.85, 0.3)
	var _dir: int = 1
	var _glitch_mode: bool = false
	var _slide_t: float = 0.0
	var _time: float = 0.0
	var _sprite: Sprite2D = null
	var _label: Label = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sprite = Sprite2D.new()
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.position = Vector2(VIEW_W * 0.5, VIEW_H * 0.5)
		_sprite.scale = Vector2(1.85, 1.85)
		add_child(_sprite)

		_label = Label.new()
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.position = Vector2(16.0, 26.0)
		_label.size = Vector2(VIEW_W - 32.0, 20.0)
		_label.add_theme_font_size_override("font_size", 11)
		_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06))
		_label.add_theme_constant_override("outline_size", 3)
		add_child(_label)

	func show_cut(title: String, primary: Color, secondary: Color, tex: Texture2D, dir: int, is_glitch: bool) -> void:
		_title = title
		_primary = primary
		_secondary = secondary
		_dir = dir
		_glitch_mode = is_glitch
		_slide_t = 0.0
		_sprite.texture = tex
		_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
		var target_px := 92.0 if is_glitch else 112.0
		var max_dim := maxf(float(tex.get_width()), float(tex.get_height())) if tex != null else 64.0
		var sc := clampf(target_px / maxf(1.0, max_dim), 0.40, 2.25)
		_sprite.scale = Vector2(sc, sc)
		_label.text = title
		_label.add_theme_color_override("font_color", secondary)
		if owner_intro != null and owner_intro.pixel_font != null:
			_label.add_theme_font_override("font", owner_intro.pixel_font)
		queue_redraw()

	func advance(delta: float) -> void:
		_time += delta
		_slide_t = minf(1.0, _slide_t + delta * 5.2)
		var ease_t := 1.0 - pow(1.0 - _slide_t, 3.0)
		var offset_x := (1.0 - ease_t) * float(_dir) * 140.0
		if _glitch_mode:
			offset_x += sin(_time * 48.0) * 4.0
		_sprite.position = Vector2(VIEW_W * 0.5 + offset_x, VIEW_H * 0.52)
		queue_redraw()

	func _draw() -> void:
		# Darkened tactical slate backdrop
		draw_rect(Rect2(0.0, 0.0, VIEW_W, VIEW_H), Color(0.03, 0.05, 0.09, 0.88))

		var ease_t := 1.0 - pow(1.0 - _slide_t, 3.0)
		var shift := (1.0 - ease_t) * float(_dir) * 160.0

		# Gen 5 diagonal slash panel polygon
		var slant := 48.0 * float(_dir)
		var slash_poly := PackedVector2Array([
			Vector2(62.0 + slant + shift, 20.0),
			Vector2(322.0 + slant + shift, 20.0),
			Vector2(322.0 - slant + shift, VIEW_H - 22.0),
			Vector2(62.0 - slant + shift, VIEW_H - 22.0),
		])
		draw_colored_polygon(slash_poly, _primary.darkened(0.55))

		# Crisp outer diagonal energy frame lines
		draw_line(slash_poly[0], slash_poly[3], _secondary, 3.0)
		draw_line(slash_poly[1], slash_poly[2], _secondary, 3.0)

		# Holographic hex-grid lattice accents inside slash
		var hex_col := Color(_secondary.r, _secondary.g, _secondary.b, 0.20)
		for hx in range(96, 300, 28):
			for hy in range(52, 196, 24):
				draw_arc(Vector2(float(hx) + shift * 0.3, float(hy)), 9.0, 0.0, TAU, 6, hex_col, 1.0)

		# Animated speedlines racing across the slash
		for i in range(12):
			var ly := 34.0 + float(i) * 15.0
			var speed_x := fmod(_time * 420.0 + float(i) * 53.0, VIEW_W + 90.0) - 45.0
			var line_col := Color(_secondary.r, _secondary.g, _secondary.b, 0.55) if (i % 2 == 0) else Color(1.0, 1.0, 1.0, 0.35)
			draw_line(Vector2(speed_x, ly), Vector2(speed_x + 48.0 * float(_dir), ly), line_col, 1.5)

		# Rival Vex cyan/amber glitch-line shift bands
		if _glitch_mode:
			for g in range(7):
				var gy := fmod(_time * 260.0 + float(g) * 31.0, VIEW_H - 44.0) + 22.0
				var gw := 90.0 + fmod(float(g) * 47.0, 160.0)
				var gx := fmod(float(g) * 89.0 + _time * 180.0, VIEW_W - gw)
				var gcol := Color(0.18, 0.94, 1.0, 0.65) if (g % 2 == 0) else Color(1.0, 0.66, 0.18, 0.65)
				draw_rect(Rect2(gx, gy, gw, 3.0), gcol)


class _ApexSurgeLayer extends Control:
	var owner_intro: CinematicIntro = null
	var surge_progress: float = 0.0
	var apex_tex: Texture2D = null
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func advance(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var center := Vector2(VIEW_W * 0.5, VIEW_H * 0.5)
		# Dark obsidian surge backdrop
		draw_rect(Rect2(0.0, 0.0, VIEW_W, VIEW_H), Color(0.02, 0.02, 0.05, clampf(0.55 + surge_progress * 0.42, 0.0, 0.96)))

		# Concentric holographic HUD lock-on rings contracting & rotating
		var r1 := lerpf(118.0, 56.0, surge_progress)
		var r2 := lerpf(86.0, 38.0, surge_progress)
		var cyan := Color(0.20, 0.92, 1.0, 0.65)
		var amber := Color(1.0, 0.72, 0.20, 0.85)
		draw_arc(center, r1, _t * 1.8, _t * 1.8 + PI * 1.5, 36, cyan, 2.0)
		draw_arc(center, r2, -_t * 2.6, -_t * 2.6 + PI * 1.35, 30, amber, 1.5)
		# Reticle lock brackets
		for angle_idx in range(4):
			var ang := float(angle_idx) * (PI * 0.5) + PI * 0.25
			var p_in := center + Vector2(cos(ang), sin(ang)) * (r2 - 6.0)
			var p_out := center + Vector2(cos(ang), sin(ang)) * (r1 + 8.0)
			draw_line(p_in, p_out, cyan, 1.5)

		# Primal Apex silhouette emerging in center
		if apex_tex != null:
			var sc := lerpf(1.45, 2.05, surge_progress)
			var sz := apex_tex.get_size() * sc
			draw_texture_rect(apex_tex, Rect2(center - sz * 0.5, sz), false, Color(0.04, 0.04, 0.08, 0.94))
		else:
			draw_circle(center, 30.0 * (0.9 + surge_progress * 0.3), Color(0.04, 0.04, 0.08, 0.95))

		# Twin glowing primal amber eyes piercing the dark silhouette
		var eye_glow := clampf(surge_progress * 1.6, 0.0, 1.0)
		var eye_col := Color(1.0, 0.78, 0.22, eye_glow)
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(-14.0, -8.0), center + Vector2(-4.0, -4.0), center + Vector2(-10.0, -2.0)
		]), eye_col)
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(14.0, -8.0), center + Vector2(4.0, -4.0), center + Vector2(10.0, -2.0)
		]), eye_col)

		# Expanding primal amber-energy shockwave arcs
		for wave in range(3):
			var w_t := fmod(surge_progress * 2.4 + float(wave) * 0.33, 1.0)
			var wr := lerpf(18.0, 168.0, w_t)
			var wa := (1.0 - w_t) * 0.75 * clampf(surge_progress * 2.0, 0.2, 1.0)
			draw_arc(center, wr, 0.0, TAU, 40, Color(1.0, 0.64, 0.18, wa), lerpf(3.0, 1.0, w_t))
