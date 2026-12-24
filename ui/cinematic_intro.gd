class_name CinematicIntro
extends Node2D

## Skippable Pokémon Black 2 & White 2 HD-2D 3D Cold Open (14.0s timeline).
## Beat 1 (0.0s–4.2s): The Ancient Spark — dark basalt (#0B0C10), drifting golden embers, pulsing Ammonite Fossil Seal.
## Beat 2 (4.2s–9.4s): Kindle Isles Pan — live tilted HD-2D 3D sweep over Worldhearth caldera, prehistoric canopy & Basalt Haven lanterns.
## Beat 3 (9.4s–14.0s): Starters & Apex Anomaly Tease — rapid silhouette->sprite cuts (Kindlony, Finnyx, Cycylo)
##                      followed by a towering Legendary silhouette with blazing amber eye-flare, camera shake,
##                      and a white-amber flash slamming directly into TitleScreen.
## Instant Skip: [E] / [Space] / [Enter] / click / joypad -> clean white-amber flash -> TitleScreen (zero stuck tweens / BGM overlap).

signal beat_started(beat_index: int)
signal intro_skipped
signal intro_finished(target_scene: String)

const VIEW_W: float = 384.0
const VIEW_H: float = 240.0

const COL_BASALT_DARK: Color = Color("#0B0C10")
const COL_BASALT_PANEL: Color = Color("#1A1B20")
const COL_BRONZE_BORDER: Color = Color("#8C6239")
const COL_AMBER_GOLD: Color = Color("#F4A236")
const COL_AMBER_BRIGHT: Color = Color("#FFE28A")
const COL_IVORY_TEXT: Color = Color("#F2EAD3")

const AMMONITE_SEAL_PATH: String = "res://assets/ui/ancient_amber_medallion.png"
const AMMONITE_SEAL_FALLBACK_PATH: String = "res://assets/tiles/legendary_shrines/altar_rune_medallion.png"
const MEDALLION_PULSE_SHADER_PATH: String = "res://shaders/vfx/ancient_medallion_pulse.gdshader"
const STARTER_SLASH_SHADER_PATH: String = "res://shaders/vfx/starter_slash_panel.gdshader"
const CREST_FLAME_PATH: String = "res://assets/ui/cinematic/crest_flame.png"
const CREST_WAVE_PATH: String = "res://assets/ui/cinematic/crest_wave.png"
const CREST_LEAF_PATH: String = "res://assets/ui/cinematic/crest_leaf.png"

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

var _ancient_spark_layer: _AncientSparkLayer = null
var _vista_overlay_layer: _VistaVignetteLayer = null
var _diagonal_showcase: _DiagonalShowcaseLayer = null
var _apex_surge: _ApexSurgeLayer = null
var _letterbox_top: ColorRect = null
var _letterbox_bottom: ColorRect = null
var _bronze_trim_top: ColorRect = null
var _bronze_trim_bottom: ColorRect = null
var _vista_badge: PanelContainer = null
var _vista_badge_label: Label = null
var _warning_icon: _WarningTriangleIcon = null
var _caption_label: Label = null
var _skip_hint: Label = null
var _flash_overlay: ColorRect = null
var _clean_bold_font: Font = null
var _clean_body_font: Font = null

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
	_clean_bold_font = _build_clean_bold_font()
	_clean_body_font = _build_clean_body_font()
	if pixel_font == null:
		pixel_font = _clean_body_font
	_ensure_scene_structure()
	if AudioManager != null:
		AudioManager.enter_scenario("OPENING_CINEMATIC", 0.25)
	if auto_start:
		start_cinematic()


func _exit_tree() -> void:
	_kill_all_tweens()


func _kill_all_tweens() -> void:
	if _timeline_tween != null and _timeline_tween.is_valid():
		_timeline_tween.kill()
	_timeline_tween = null
	if _skip_tween != null and _skip_tween.is_valid():
		_skip_tween.kill()
	_skip_tween = null


func _ensure_scene_structure() -> void:
	# 1. Camera2D kept valid for 2D overlay shake & QA compatibility
	intro_camera = get_node_or_null("IntroCamera") as Camera2D
	if intro_camera == null:
		intro_camera = Camera2D.new()
		intro_camera.name = "IntroCamera"
		add_child(intro_camera)
	intro_camera.position = _base_cam_pos
	intro_camera.zoom = Vector2.ONE
	intro_camera.enabled = true
	intro_camera.make_current()

	# 2. Legacy parallax/particles kept valid (hidden) for QA compatibility
	vista_parallax = get_node_or_null("VistaParallax") as ParallaxBackground
	if vista_parallax == null:
		vista_parallax = ParallaxBackground.new()
		vista_parallax.name = "VistaParallax"
		add_child(vista_parallax)
	vista_parallax.layer = -10
	vista_parallax.visible = false

	ember_particles = get_node_or_null("EmberParticles") as CPUParticles2D
	if ember_particles == null:
		ember_particles = CPUParticles2D.new()
		ember_particles.name = "EmberParticles"
		add_child(ember_particles)
	ember_particles.visible = false
	ember_particles.emitting = false

	data_mote_particles = get_node_or_null("DataMoteParticles") as CPUParticles2D
	if data_mote_particles == null:
		data_mote_particles = CPUParticles2D.new()
		data_mote_particles.name = "DataMoteParticles"
		add_child(data_mote_particles)
	data_mote_particles.visible = false
	data_mote_particles.emitting = false

	# 3. Live 3D HD-2D Kindle Isles Panoramic Stage (Worldhearth caldera, canopy & Basalt Haven lanterns)
	hd2d_stage = get_node_or_null("HD2DCinematicStage") as HD2DFrontendStage
	if hd2d_stage == null:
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

	# Soft cinematic corner vignette over the live 3D HD-2D vista
	_vista_overlay_layer = ui_root.get_node_or_null("VistaVignetteLayer") as _VistaVignetteLayer
	if _vista_overlay_layer == null:
		_vista_overlay_layer = _VistaVignetteLayer.new()
		_vista_overlay_layer.name = "VistaVignetteLayer"
		ui_root.add_child(_vista_overlay_layer)
	_vista_overlay_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vista_overlay_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Beat 1: The Ancient Spark (dark basalt backdrop + drifting embers + pulsing Ammonite Fossil Seal)
	_ancient_spark_layer = ui_root.get_node_or_null("AncientSparkLayer") as _AncientSparkLayer
	if _ancient_spark_layer == null:
		_ancient_spark_layer = _AncientSparkLayer.new()
		_ancient_spark_layer.name = "AncientSparkLayer"
		ui_root.add_child(_ancient_spark_layer)
	_ancient_spark_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ancient_spark_layer.owner_intro = self
	_ancient_spark_layer.setup_assets(_load_ammonite_seal_tex(), _clean_bold_font, _clean_body_font)
	_ancient_spark_layer.visible = true

	# Beat 3A: Quick Rhythmic Starter Cuts (Kindlony, Finnyx, Cycylo silhouette -> crisp sprite)
	_diagonal_showcase = ui_root.get_node_or_null("DiagonalShowcase") as _DiagonalShowcaseLayer
	if _diagonal_showcase == null:
		_diagonal_showcase = _DiagonalShowcaseLayer.new()
		_diagonal_showcase.name = "DiagonalShowcase"
		ui_root.add_child(_diagonal_showcase)
	_diagonal_showcase.set_anchors_preset(Control.PRESET_FULL_RECT)
	_diagonal_showcase.owner_intro = self
	_diagonal_showcase.visible = false

	# Beat 3B: Apex Anomaly Silhouette + Glowing Amber Eye-Flare + Resonance Rings
	_apex_surge = ui_root.get_node_or_null("ApexSurgeLayer") as _ApexSurgeLayer
	if _apex_surge == null:
		_apex_surge = _ApexSurgeLayer.new()
		_apex_surge.name = "ApexSurgeLayer"
		ui_root.add_child(_apex_surge)
	_apex_surge.set_anchors_preset(Control.PRESET_FULL_RECT)
	_apex_surge.owner_intro = self
	_apex_surge.visible = false

	# Scenic carved-basalt & beveled aged-bronze location badge shown during Beat 2 Kindle Isles Pan
	_vista_badge = ui_root.get_node_or_null("VistaLocationBadge") as PanelContainer
	if _vista_badge == null:
		_vista_badge = PanelContainer.new()
		_vista_badge.name = "VistaLocationBadge"
		ui_root.add_child(_vista_badge)
	_vista_badge.position = Vector2(232.0, 24.0)
	_vista_badge.size = Vector2(144.0, 17.0)
	_vista_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vista_badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_vista_badge.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.make_chamfered_card_9slice(Color(0.098, 0.102, 0.128, 0.92), COL_BRONZE_BORDER, 10, 3, 3, false)
	)
	_vista_badge.visible = false
	if _vista_badge.get_node_or_null("VistaBadgeTrim") == null:
		var vb_trim := _VistaBadgeTrim.new()
		vb_trim.name = "VistaBadgeTrim"
		vb_trim.z_index = 4
		_vista_badge.add_child(vb_trim)

	_vista_badge_label = _vista_badge.get_node_or_null("VistaBadgeLabel") as Label
	if _vista_badge_label == null:
		_vista_badge_label = Label.new()
		_vista_badge_label.name = "VistaBadgeLabel"
		_vista_badge.add_child(_vista_badge_label)
	_vista_badge_label.text = "KINDLE ISLES · WORLDHEARTH"
	_vista_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vista_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_vista_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(_vista_badge_label, 6, COL_AMBER_BRIGHT, true)

	# Carved-Basalt Cinema Letterbox Bars trimmed with Beveled Aged-Bronze & Amber-Gold Sheen
	_letterbox_top = _ensure_color_rect(ui_root, "LetterboxTop", COL_BASALT_PANEL)
	_letterbox_top.position = Vector2(0.0, 0.0)
	_letterbox_top.size = Vector2(VIEW_W, 18.0)

	var top_bevel_hi := _ensure_color_rect(ui_root, "BronzeBevelTopHi", Color(0.96, 0.72, 0.30, 0.45))
	top_bevel_hi.position = Vector2(0.0, 17.0)
	top_bevel_hi.size = Vector2(VIEW_W, 1.0)

	_bronze_trim_top = _ensure_color_rect(ui_root, "BronzeTrimTop", COL_BRONZE_BORDER)
	_bronze_trim_top.position = Vector2(0.0, 18.0)
	_bronze_trim_top.size = Vector2(VIEW_W, 1.0)

	var top_bevel_lo := _ensure_color_rect(ui_root, "BronzeBevelTopLo", Color(0.04, 0.03, 0.05, 0.85))
	top_bevel_lo.position = Vector2(0.0, 19.0)
	top_bevel_lo.size = Vector2(VIEW_W, 1.0)

	_letterbox_bottom = _ensure_color_rect(ui_root, "LetterboxBottom", COL_BASALT_PANEL)
	_letterbox_bottom.position = Vector2(0.0, VIEW_H - 20.0)
	_letterbox_bottom.size = Vector2(VIEW_W, 20.0)

	var bot_bevel_lo := _ensure_color_rect(ui_root, "BronzeBevelBotLo", Color(0.04, 0.03, 0.05, 0.85))
	bot_bevel_lo.position = Vector2(0.0, VIEW_H - 22.0)
	bot_bevel_lo.size = Vector2(VIEW_W, 1.0)

	_bronze_trim_bottom = _ensure_color_rect(ui_root, "BronzeTrimBottom", COL_BRONZE_BORDER)
	_bronze_trim_bottom.position = Vector2(0.0, VIEW_H - 21.0)
	_bronze_trim_bottom.size = Vector2(VIEW_W, 1.0)

	var bot_bevel_hi := _ensure_color_rect(ui_root, "BronzeBevelBotHi", Color(0.96, 0.72, 0.30, 0.48))
	bot_bevel_hi.position = Vector2(0.0, VIEW_H - 20.0)
	bot_bevel_hi.size = Vector2(VIEW_W, 1.0)

	# Crisp Golden Warning Triangle Icon (⚠) shown beside Apex Anomaly Awakening alert
	_warning_icon = ui_root.get_node_or_null("ApexWarningIcon") as _WarningTriangleIcon
	if _warning_icon == null:
		_warning_icon = _WarningTriangleIcon.new()
		_warning_icon.name = "ApexWarningIcon"
		ui_root.add_child(_warning_icon)
	_warning_icon.position = Vector2(7.0, VIEW_H - 16.0)
	_warning_icon.size = Vector2(12.0, 12.0)
	_warning_icon.visible = false

	# Subtitle Caption inside Bottom Letterbox
	_caption_label = ui_root.get_node_or_null("CaptionLabel") as Label
	if _caption_label == null:
		_caption_label = Label.new()
		_caption_label.name = "CaptionLabel"
		ui_root.add_child(_caption_label)
	_caption_label.position = Vector2(8.0, VIEW_H - 16.0)
	_caption_label.size = Vector2(246.0, 14.0)
	_caption_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_label(_caption_label, 6, COL_IVORY_TEXT, false)

	# Crisp Skip Prompt reflecting [E] / [SPACE] / [ENTER]
	_skip_hint = ui_root.get_node_or_null("SkipHintLabel") as Label
	if _skip_hint == null:
		_skip_hint = Label.new()
		_skip_hint.name = "SkipHintLabel"
		ui_root.add_child(_skip_hint)
	_skip_hint.text = "[E / SPACE / ENTER] SKIP"
	_skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_hint.position = Vector2(VIEW_W - 134.0, VIEW_H - 16.0)
	_skip_hint.size = Vector2(126.0, 14.0)
	_style_label(_skip_hint, 6, COL_AMBER_GOLD, true)

	# Fullscreen Fade / White-Amber Slam Flash Overlay
	_flash_overlay = _ensure_color_rect(ui_root, "FlashOverlay", Color(COL_BASALT_DARK.r, COL_BASALT_DARK.g, COL_BASALT_DARK.b, 1.0))
	_flash_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_overlay.z_index = 40


func _ensure_color_rect(parent: Node, rect_name: String, col: Color) -> ColorRect:
	var r := parent.get_node_or_null(rect_name) as ColorRect
	if r == null:
		r = ColorRect.new()
		r.name = rect_name
		parent.add_child(r)
	r.color = col
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _make_basalt_pill_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(COL_BASALT_PANEL.r, COL_BASALT_PANEL.g, COL_BASALT_PANEL.b, 0.88)
	sb.border_color = COL_BRONZE_BORDER
	sb.anti_aliasing = false
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	return sb


func _style_label(lbl: Label, size: int, color: Color, bold: bool = false) -> void:
	var fnt: Font = _clean_bold_font if (bold and _clean_bold_font != null) else (_clean_body_font if _clean_body_font != null else pixel_font)
	if fnt != null:
		lbl.add_theme_font_override("font", fnt)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.05, 0.96))
	lbl.add_theme_constant_override("outline_size", 1)


static func _build_clean_bold_font() -> Font:
	var base_f := HD2DMenuIcons.get_display_font()
	if base_f != null:
		var fv := FontVariation.new()
		fv.base_font = base_f
		fv.variation_embolden = 0.0
		fv.variation_opentype = { "wght": 660, "wdth": 100 }
		fv.spacing_glyph = 0
		fv.spacing_space = 1
		return fv
	return MesozoicUIStyle.get_title_font()


static func _build_clean_body_font() -> Font:
	var base_f := HD2DMenuIcons.get_display_font()
	if base_f != null:
		var fv := FontVariation.new()
		fv.base_font = base_f
		fv.variation_embolden = 0.0
		fv.variation_opentype = { "wght": 520, "wdth": 100 }
		fv.spacing_glyph = 0
		fv.spacing_space = 1
		return fv
	return MesozoicUIStyle.get_pixel_font()


func _load_ammonite_seal_tex() -> Texture2D:
	for p: String in [AMMONITE_SEAL_PATH, AMMONITE_SEAL_FALLBACK_PATH]:
		if ResourceLoader.exists(p):
			var t := ResourceLoader.load(p) as Texture2D
			if t != null:
				return t
		if FileAccess.file_exists(p):
			var im := Image.load_from_file(ProjectSettings.globalize_path(p))
			if im != null and not im.is_empty():
				return ImageTexture.create_from_image(im)
	return null


func _load_apex_legendary_tex() -> Texture2D:
	if apex_silhouette_texture != null:
		return apex_silhouette_texture
	if ResourceLoader.exists("res://assets/ui/title_legendary_art.png"):
		return ResourceLoader.load("res://assets/ui/title_legendary_art.png") as Texture2D
	return BW2SpriteAtlas.get_species_texture("ignition_fossil")


func get_current_beat() -> int:
	return _current_beat


func is_skipping() -> bool:
	return _is_skipping


func has_active_tweens() -> bool:
	return (_timeline_tween != null and _timeline_tween.is_valid()) or (_skip_tween != null and _skip_tween.is_valid())


func start_cinematic() -> void:
	_kill_all_tweens()
	_is_skipping = false
	_is_finished = false
	_current_beat = 1
	_shake_trauma = 0.0
	_base_cam_pos = Vector2(192.0, 120.0)
	intro_camera.position = _base_cam_pos
	intro_camera.zoom = Vector2.ONE

	_ancient_spark_layer.visible = true
	_ancient_spark_layer.modulate.a = 1.0
	_ancient_spark_layer.seal_progress = 0.0
	_vista_badge.visible = false
	_vista_badge.modulate.a = 0.0
	_diagonal_showcase.visible = false
	_apex_surge.visible = false
	_apex_surge.surge_progress = 0.0
	_set_apex_warning_visible(false)
	_flash_overlay.color = Color(COL_BASALT_DARK.r, COL_BASALT_DARK.g, COL_BASALT_DARK.b, 1.0)
	_caption_label.text = "BEFORE MEMORY, AN ANCIENT SPARK LIT THE AMBER..."

	if is_instance_valid(hd2d_stage):
		hd2d_stage.set_cinematic_beat(1)
	beat_started.emit(1)

	# Unified 14.0-second B2W2 Cold Open Timeline
	_timeline_tween = create_tween()

	# === BEAT 1: The Ancient Spark (0.0s -> 4.2s) ===
	_timeline_tween.tween_property(_flash_overlay, "color:a", 0.0, 0.85).set_trans(Tween.TRANS_SINE)
	_timeline_tween.parallel().tween_property(_ancient_spark_layer, "seal_progress", 1.0, 3.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_timeline_tween.tween_property(_ancient_spark_layer, "modulate:a", 0.0, 0.55).set_trans(Tween.TRANS_SINE)

	# === BEAT 2: Kindle Isles Pan (4.2s -> 9.4s) ===
	_timeline_tween.tween_callback(_begin_beat_2)
	_timeline_tween.tween_property(_vista_badge, "modulate:a", 1.0, 0.50).set_trans(Tween.TRANS_SINE)
	_timeline_tween.tween_interval(2.35)
	_timeline_tween.tween_callback(func() -> void:
		if is_instance_valid(_vista_badge_label):
			_vista_badge_label.text = "BASALT HAVEN · HARBOR LIGHTS"
		if is_instance_valid(_caption_label):
			_caption_label.text = "FROM WORLDHEARTH'S CALDERA TO BASALT HAVEN'S SHORES..."
	)
	_timeline_tween.tween_interval(1.90)
	_timeline_tween.tween_property(_vista_badge, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)

	# === BEAT 3: Starters & Apex Anomaly Tease (9.4s -> 14.0s) ===
	_timeline_tween.tween_callback(_begin_beat_3_starters)
	# Cut 1: Kindlony (9.40s -> 10.18s)
	_timeline_tween.tween_callback(_show_starter_cut.bind("kindlony", "KINDLONY  //  FLAME RAPTOR", Color("#E85A3C"), Color("#FFE28A"), 1))
	_timeline_tween.tween_interval(0.78)
	# Cut 2: Finnyx (10.18s -> 10.96s)
	_timeline_tween.tween_callback(_show_starter_cut.bind("finnyx", "FINNYX  //  TIDE FIN", Color("#26A6D8"), Color("#B8F2FF"), -1))
	_timeline_tween.tween_interval(0.78)
	# Cut 3: Cycylo (10.96s -> 11.74s)
	_timeline_tween.tween_callback(_show_starter_cut.bind("cycylo", "CYCYLO  //  CANOPY HORN", Color("#3EA858"), Color("#FFE28A"), 1))
	_timeline_tween.tween_interval(0.78)

	# Apex Anomaly Silhouette Reveal + Glowing Eye-Flare + Camera Shake (11.74s -> 13.52s)
	_timeline_tween.tween_callback(_begin_beat_3_apex)
	_timeline_tween.tween_property(_apex_surge, "surge_progress", 1.0, 1.78).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_timeline_tween.parallel().tween_property(self, "_shake_trauma", 7.5, 1.78).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# Climactic White-Amber Flash Slam directly into Title Screen (13.52s -> 14.00s)
	_timeline_tween.tween_callback(func() -> void:
		_flash_overlay.color = Color(1.0, 0.94, 0.78, 0.0)
		if AudioManager != null:
			AudioManager.play_sfx("title_confirm", 0.0, -2.5)
	)
	_timeline_tween.tween_property(_flash_overlay, "color:a", 1.0, 0.48).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_timeline_tween.tween_callback(_complete_to_title_screen)


func _begin_beat_2() -> void:
	_current_beat = 2
	_ancient_spark_layer.visible = false
	_vista_badge.visible = true
	_vista_badge.modulate.a = 0.0
	_vista_badge_label.text = "KINDLE ISLES · WORLDHEARTH"
	_caption_label.text = "KINDLE ISLES — WHERE VOLCANIC FIRE MEETS PREHISTORIC DAWN"
	if is_instance_valid(hd2d_stage):
		hd2d_stage.set_cinematic_beat(2)
	beat_started.emit(2)


func _begin_beat_3_starters() -> void:
	_current_beat = 3
	_vista_badge.visible = false
	_diagonal_showcase.visible = true
	_apex_surge.visible = false
	if is_instance_valid(hd2d_stage):
		hd2d_stage.set_cinematic_beat(3)
	beat_started.emit(3)


const STARTER_FLAVOR_CAPTIONS: Dictionary = {
	"kindlony": "BORN FROM THE CALDERA'S EMBERS...",
	"finnyx": "SWIFT AS THE TIDEGLASS CURRENT...",
	"cycylo": "ROOTED IN THE ANCIENT CANOPY...",
}


func _show_starter_cut(species_id: String, title_text: String, primary: Color, secondary: Color, dir: int) -> void:
	var tex := _resolve_species_override(species_id)
	_diagonal_showcase.show_cut(title_text, primary, secondary, tex, dir, species_id)
	_caption_label.text = str(STARTER_FLAVOR_CAPTIONS.get(species_id, title_text))
	if AudioManager != null:
		AudioManager.play_sfx("dodge_dash", 0.04, -5.5)


func _set_apex_warning_visible(show_warn: bool) -> void:
	if is_instance_valid(_warning_icon):
		_warning_icon.visible = show_warn
	if is_instance_valid(_caption_label):
		_caption_label.position.x = 21.0 if show_warn else 8.0
		_caption_label.size.x = 232.0 if show_warn else 246.0


func _begin_beat_3_apex() -> void:
	_diagonal_showcase.visible = false
	_apex_surge.visible = true
	_apex_surge.surge_progress = 0.0
	_apex_surge.set_apex_texture(_load_apex_legendary_tex())
	_set_apex_warning_visible(true)
	_caption_label.text = "APEX ANOMALY RESONANCE DETECTED — AWAKENING!"
	if is_instance_valid(hd2d_stage):
		hd2d_stage.trigger_legendary_roar(0.36)
	if AudioManager != null:
		AudioManager.play_cry("ignition_fossil", 0.90)
		AudioManager.play_sfx("primal_awaken", 0.0, -4.0)


func set_showcase_frame(beat_idx: int, sub_mode: String = "apex", progress: float = 0.78) -> void:
	## Deterministic visual-check helper to hold any beat cleanly for screenshot inspection.
	_kill_all_tweens()
	_shake_trauma = 0.0
	_flash_overlay.color.a = 0.0
	_current_beat = beat_idx
	var is_starter_mode := (beat_idx == 3 and sub_mode.begins_with("starter"))
	_ancient_spark_layer.visible = (beat_idx == 1)
	_vista_badge.visible = (beat_idx == 2)
	_diagonal_showcase.visible = is_starter_mode
	_apex_surge.visible = (beat_idx == 3 and not is_starter_mode)
	_set_apex_warning_visible(_apex_surge.visible)

	if beat_idx == 1:
		_ancient_spark_layer.modulate.a = 1.0
		_ancient_spark_layer.seal_progress = progress
		_ancient_spark_layer.advance(0.65)
		_caption_label.text = "BEFORE MEMORY, AN ANCIENT SPARK LIT THE AMBER..."
	elif beat_idx == 2:
		_vista_badge.modulate.a = 1.0
		_vista_badge_label.text = "KINDLE ISLES · WORLDHEARTH"
		_caption_label.text = "FROM WORLDHEARTH'S CALDERA TO BASALT HAVEN'S SHORES..."
	else:
		if is_starter_mode:
			if sub_mode == "starter_finnyx":
				_show_starter_cut("finnyx", "FINNYX  //  TIDE FIN", Color("#26A6D8"), Color("#B8F2FF"), -1)
			elif sub_mode == "starter_cycylo":
				_show_starter_cut("cycylo", "CYCYLO  //  CANOPY HORN", Color("#3EA858"), Color("#FFE28A"), 1)
			else:
				_show_starter_cut("kindlony", "KINDLONY  //  FLAME RAPTOR", Color("#E85A3C"), Color("#FFE28A"), 1)
			_diagonal_showcase.force_progress(progress)
		else:
			_apex_surge.set_apex_texture(_load_apex_legendary_tex())
			_apex_surge.surge_progress = progress
			_apex_surge.advance(0.016)
			_caption_label.text = "APEX ANOMALY RESONANCE DETECTED — AWAKENING!"

	if is_instance_valid(hd2d_stage):
		hd2d_stage.set_cinematic_showcase(beat_idx, progress)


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
	var cutout_path := "res://assets/sprites/cutouts/%s.png" % species_id
	if ResourceLoader.exists(cutout_path):
		var ctex := ResourceLoader.load(cutout_path) as Texture2D
		if ctex != null:
			return ctex
	return BW2SpriteAtlas.get_species_texture(species_id)


func _input(event: InputEvent) -> void:
	if _is_skipping or _is_finished:
		return
	var wants_skip := event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")
	if not wants_skip and event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		wants_skip = jb.pressed and jb.button_index in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_START]
	if not wants_skip and event is InputEventKey:
		var k := event as InputEventKey
		wants_skip = k.pressed and not k.echo and (
			k.keycode == KEY_E
			or k.keycode == KEY_SPACE
			or k.keycode == KEY_ENTER
			or k.keycode == KEY_KP_ENTER
			or k.keycode == KEY_Z
		)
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
	_shake_trauma = 0.0
	_kill_all_tweens()

	intro_skipped.emit()
	if AudioManager != null:
		AudioManager.play_sfx("title_confirm", 0.0, -1.5)

	_flash_overlay.color = Color(1.0, 0.94, 0.78, 0.0)
	_skip_tween = create_tween()
	_skip_tween.tween_property(_flash_overlay, "color:a", 1.0, maxf(0.05, skip_flash_duration)).set_trans(Tween.TRANS_SINE)
	_skip_tween.tween_callback(_complete_to_title_screen)


func _complete_to_title_screen() -> void:
	if _is_finished:
		return
	_is_finished = true
	_kill_all_tweens()
	GameState.title_entry_white_flash = true
	intro_finished.emit(title_screen_scene_path)
	if perform_scene_change and not title_screen_scene_path.is_empty() and is_inside_tree() and get_tree() != null:
		get_tree().change_scene_to_file(title_screen_scene_path)


func _process(delta: float) -> void:
	_elapsed += delta
	if is_instance_valid(_skip_hint):
		_skip_hint.modulate.a = 0.55 + 0.45 * absf(sin(_elapsed * 3.2))

	if is_instance_valid(intro_camera):
		var shake_offset := Vector2.ZERO
		if _shake_trauma > 0.05 and TrainerSettings.screen_shake_enabled:
			shake_offset = Vector2(
				roundf(randf_range(-_shake_trauma, _shake_trauma)),
				roundf(randf_range(-_shake_trauma, _shake_trauma))
			)
		intro_camera.position = _base_cam_pos + shake_offset

	if is_instance_valid(_ancient_spark_layer) and _ancient_spark_layer.visible:
		_ancient_spark_layer.advance(delta)
	if is_instance_valid(_diagonal_showcase) and _diagonal_showcase.visible:
		_diagonal_showcase.advance(delta)
	if is_instance_valid(_apex_surge) and _apex_surge.visible:
		_apex_surge.advance(delta)


# ==============================================================================
# Beat Visual Layers — Carved-Basalt & Molten-Amber B2W2 Cold Open
# ==============================================================================

class _VistaVignetteLayer extends Control:
	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		# Subtle dark-basalt cinematic framing bands beneath letterbox edges
		draw_rect(Rect2(0.0, 19.0, VIEW_W, 12.0), Color(0.04, 0.04, 0.06, 0.34))
		draw_rect(Rect2(0.0, VIEW_H - 33.0, VIEW_W, 12.0), Color(0.04, 0.04, 0.06, 0.38))
		# Warm bronze corner framing brackets
		var bc := Color(0.549, 0.384, 0.224, 0.65)
		var ac := Color(0.957, 0.635, 0.212, 0.85)
		var corners: Array[Vector2] = [
			Vector2(6.0, 24.0), Vector2(VIEW_W - 6.0, 24.0),
			Vector2(6.0, VIEW_H - 26.0), Vector2(VIEW_W - 6.0, VIEW_H - 26.0),
		]
		for idx in range(corners.size()):
			var c: Vector2 = corners[idx]
			var dx := 1.0 if (idx % 2 == 0) else -1.0
			var dy := 1.0 if (idx < 2) else -1.0
			draw_line(c, c + Vector2(dx * 10.0, 0.0), bc, 1.0)
			draw_line(c, c + Vector2(0.0, dy * 8.0), bc, 1.0)
			draw_rect(Rect2(c.x - 1.0, c.y - 1.0, 2.0, 2.0), ac)


class _VistaBadgeTrim extends Node2D:
	## Ornate flanking amber diamond pips & top bronze sheen for the Worldhearth location badge.
	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var p := get_parent() as Control
		if p != null and not p.resized.is_connected(queue_redraw):
			p.resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var p := get_parent() as Control
		if p == null:
			return
		var w := p.size.x
		var h := p.size.y
		if w < 24.0 or h < 10.0:
			return
		var cy: float = floorf(h * 0.5)
		draw_line(Vector2(10.0, 2.0), Vector2(w - 10.0, 2.0), Color(1.0, 0.88, 0.56, 0.34), 1.0)
		for sx: float in [6.0, w - 6.0]:
			var pts := PackedVector2Array([
				Vector2(sx, cy - 2.0),
				Vector2(sx + 2.0, cy),
				Vector2(sx, cy + 2.0),
				Vector2(sx - 2.0, cy),
			])
			draw_colored_polygon(pts, COL_AMBER_GOLD)
			draw_rect(Rect2(sx - 0.5, cy - 1.0, 1.0, 1.0), COL_AMBER_BRIGHT)


class _AncientSparkLayer extends Control:
	## Ornate Animated Ancient Amber Medallion:
	## - Sculpted 128x128 Fibonacci/Ammonite spiral & carved basalt/bronze rune ring with 4 cardinal amber gems
	## - Pulsing molten-amber emission shader (ancient_medallion_pulse.gdshader)
	## - 3 counter-rotating gold paleo-tech astrolabe halo rings with radial degree ticks & glowing arcs
	## - Soft volumetric radial golden rays behind the sigil
	## - Fine amber dust/sparks spiraling gently inward toward the glowing core
	var owner_intro: CinematicIntro = null
	var seal_progress: float = 0.0
	var _seal_tex: Texture2D = null
	var _medallion_rect: TextureRect = null
	var _medallion_mat: ShaderMaterial = null
	var _fg_sparks: _AncientSparkForeground = null
	var _title_lbl: Label = null
	var _sub_lbl: Label = null
	var _t: float = 0.0
	var _spiral_sparks: Array[Dictionary] = []
	var _outer_dust: Array[Dictionary] = []
	var _glow_tex: GradientTexture2D = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_glow_tex = _make_radial_amber_glow()

		# Centered sculpted Ancient Amber Medallion rendered at exact 1:1 native pixel resolution
		_medallion_rect = TextureRect.new()
		_medallion_rect.name = "AncientAmberMedallionSprite"
		_medallion_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_medallion_rect.expand_mode = TextureRect.EXPAND_KEEP_SIZE
		_medallion_rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		_medallion_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_medallion_rect.z_index = 2
		if ResourceLoader.exists(MEDALLION_PULSE_SHADER_PATH):
			var sh := ResourceLoader.load(MEDALLION_PULSE_SHADER_PATH) as Shader
			if sh != null:
				_medallion_mat = ShaderMaterial.new()
				_medallion_mat.shader = sh
				_medallion_rect.material = _medallion_mat
		add_child(_medallion_rect)

		# Foreground inward-spiraling sparks & subtle inner glow pips layered cleanly over the medallion
		_fg_sparks = _AncientSparkForeground.new()
		_fg_sparks.name = "AncientSparkInwardParticles"
		_fg_sparks.owner_spark = self
		_fg_sparks.set_anchors_preset(Control.PRESET_FULL_RECT)
		_fg_sparks.z_index = 3
		add_child(_fg_sparks)

		# 42 inward-spiraling fine amber spark motes orbiting gracefully toward the core
		for i in range(42):
			_spiral_sparks.append({
				"phase": float(i) / 42.0,
				"ang0": float(i) * 2.39996, # golden angle distribution
				"speed": 0.16 + fmod(float(i) * 0.037, 0.14),
				"r_max": 76.0 + fmod(float(i) * 19.3, 46.0),
				"sz": 1.0 if (i % 4 != 0) else 2.0,
				"twinkle": float(i) * 1.13,
			})
		# 26 ambient drifting outer gold dust specks across the dark basalt void
		for j in range(26):
			_outer_dust.append({
				"x": fmod(float(j) * 47.1 + 17.0, VIEW_W),
				"y": 22.0 + fmod(float(j) * 31.7 + 9.0, VIEW_H - 44.0),
				"vy": 6.0 + fmod(float(j) * 4.3, 12.0),
				"vx": -3.0 + fmod(float(j) * 3.1, 6.0),
				"sz": 1.0,
				"ph": float(j) * 0.85,
			})

	func setup_assets(seal_tex: Texture2D, bold_font: Font, body_font: Font) -> void:
		_seal_tex = seal_tex
		if is_instance_valid(_medallion_rect):
			_medallion_rect.texture = seal_tex
		_sync_medallion_layout()

		if _title_lbl == null:
			_title_lbl = Label.new()
			_title_lbl.name = "SparkCrestTitle"
			_title_lbl.text = "THE ANCIENT SPARK"
			_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_title_lbl.position = Vector2(42.0, 169.0)
			_title_lbl.size = Vector2(300.0, 16.0)
			_title_lbl.z_index = 4
			if bold_font != null:
				_title_lbl.add_theme_font_override("font", bold_font)
			_title_lbl.add_theme_font_size_override("font_size", 8)
			_title_lbl.add_theme_color_override("font_color", COL_AMBER_BRIGHT)
			_title_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.025, 0.05, 0.98))
			_title_lbl.add_theme_constant_override("outline_size", 2)
			_title_lbl.add_theme_color_override("font_shadow_color", Color(0.01, 0.01, 0.02, 0.92))
			_title_lbl.add_theme_constant_override("shadow_offset_x", 0)
			_title_lbl.add_theme_constant_override("shadow_offset_y", 2)
			add_child(_title_lbl)

		if _sub_lbl == null:
			_sub_lbl = Label.new()
			_sub_lbl.name = "SparkCrestSub"
			_sub_lbl.text = "KINDLE ISLES · CHRONICLES OF AMBER"
			_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_sub_lbl.position = Vector2(42.0, 183.0)
			_sub_lbl.size = Vector2(300.0, 14.0)
			_sub_lbl.z_index = 4
			if body_font != null:
				_sub_lbl.add_theme_font_override("font", body_font)
			_sub_lbl.add_theme_font_size_override("font_size", 6)
			_sub_lbl.add_theme_color_override("font_color", Color("#D2C29E"))
			_sub_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04, 0.96))
			_sub_lbl.add_theme_constant_override("outline_size", 1)
			_sub_lbl.add_theme_color_override("font_shadow_color", Color(0.01, 0.01, 0.02, 0.90))
			_sub_lbl.add_theme_constant_override("shadow_offset_x", 0)
			_sub_lbl.add_theme_constant_override("shadow_offset_y", 1)
			add_child(_sub_lbl)

	func _sync_medallion_layout() -> void:
		if not is_instance_valid(_medallion_rect):
			return
		var center := Vector2(VIEW_W * 0.5, 91.0)
		var tex_sz := _seal_tex.get_size() if _seal_tex != null else Vector2(96.0, 96.0)
		# Strict 1:1 native pixel scale with subtle integer-snapped float bob (zero fractional mixels!)
		var bob_y := roundf(sin(_t * 2.4) * 1.0)
		_medallion_rect.position = Vector2(roundf(center.x - tex_sz.x * 0.5), roundf(center.y - tex_sz.y * 0.5 + bob_y))
		_medallion_rect.size = tex_sz
		if _medallion_mat != null:
			_medallion_mat.set_shader_parameter("time_sec", _t)
			_medallion_mat.set_shader_parameter("reveal_progress", clampf(seal_progress, 0.0, 1.0))

	func advance(delta: float) -> void:
		_t += delta
		for d in _outer_dust:
			d["y"] = float(d["y"]) - float(d["vy"]) * delta
			d["x"] = float(d["x"]) + float(d["vx"]) * delta
			if float(d["y"]) < 20.0:
				d["y"] = VIEW_H - 22.0
				d["x"] = fmod(float(d["x"]) + 61.0, VIEW_W)
		if is_instance_valid(_title_lbl):
			_title_lbl.modulate.a = clampf((seal_progress - 0.10) * 3.2, 0.0, 1.0)
		if is_instance_valid(_sub_lbl):
			_sub_lbl.modulate.a = clampf((seal_progress - 0.24) * 3.2, 0.0, 0.96)
		_sync_medallion_layout()
		queue_redraw()
		if is_instance_valid(_fg_sparks):
			_fg_sparks.queue_redraw()

	func _draw() -> void:
		var center := Vector2(VIEW_W * 0.5, 91.0)
		var prog := clampf(seal_progress, 0.0, 1.0)
		var pulse := 0.5 + 0.5 * sin(_t * 3.0)

		# 1. Deep Obsidian-Basalt Void (#090A0E)
		draw_rect(Rect2(0.0, 0.0, VIEW_W, VIEW_H), Color("#090A0E"))

		# 2. Soft Feathered Volumetric Radial Golden Rays (zero hard polygon tips!)
		var ray_count := 12
		var vis_scale := clampf(prog * 1.6 + 0.2, 0.0, 1.0)
		for ri in range(ray_count):
			var base_ang := float(ri) * (TAU / float(ray_count)) + _t * 0.10
			var half_spread := 0.085 if (ri % 2 == 0) else 0.052
			var max_len := lerpf(88.0, 134.0, prog) * (1.0 if (ri % 2 == 0) else 0.78)
			var base_a := (0.048 if (ri % 2 == 0) else 0.030) * (0.76 + 0.24 * sin(_t * 2.2 + float(ri))) * vis_scale
			# Draw 4 concentric tapered ray rings with decreasing opacity so rays dissolve softly into dark basalt!
			for step_i in range(4):
				var frac := float(step_i + 1) / 4.0
				var rlen := max_len * frac
				var sa := base_a * (1.0 - frac * 0.72)
				var p1 := center + Vector2(cos(base_ang - half_spread), sin(base_ang - half_spread)) * rlen
				var p2 := center + Vector2(cos(base_ang + half_spread), sin(base_ang + half_spread)) * rlen
				draw_colored_polygon(
					PackedVector2Array([center, p1, p2]),
					Color(1.0, 0.72, 0.24, sa)
				)

		# 3. Warm Radial Molten-Amber Corona Glow Halo behind the medallion
		var glow_d := lerpf(156.0, 212.0, prog) + pulse * 12.0
		if _glow_tex != null:
			var grect := Rect2(center - Vector2(glow_d, glow_d) * 0.5, Vector2(glow_d, glow_d))
			draw_texture_rect(_glow_tex, grect, false, Color(1.0, 0.76, 0.30, 0.64 + pulse * 0.16))

		# 4. Kinetic Astrolabe Halo — 3 Counter-Rotating Thin Gold Paleo-Tech Rings with Degree Ticks!
		var col_gold_dim := Color(0.60, 0.43, 0.18, 0.52)
		var col_gold_mid := Color(0.957, 0.635, 0.212, 0.80)
		var col_gold_hi := Color(1.0, 0.88, 0.50, 0.92)

		# Ring 1 (Inner Calibration Ring, r = 51px, CW): 36 radial degree ticks + 4 bright glowing arcs
		var r1 := 51.0
		draw_arc(center, r1, 0.0, TAU, 56, Color(0.76, 0.52, 0.22, 0.42), 1.0)
		for ti in range(36):
			var a1 := float(ti) * (TAU / 36.0) + _t * 0.36
			var is_maj := (ti % 3 == 0)
			var tlen := 3.5 if is_maj else 1.8
			draw_line(
				center + Vector2(cos(a1), sin(a1)) * r1,
				center + Vector2(cos(a1), sin(a1)) * (r1 + tlen),
				col_gold_hi if is_maj else col_gold_dim,
				1.0
			)
		for s1 in range(4):
			var sa1 := _t * 0.58 + float(s1) * (PI * 0.5)
			draw_arc(center, r1 + 2.0, sa1, sa1 + 0.68, 18, col_gold_hi, 1.3)

		# Ring 2 (Mid Astrolabe Ring, r = 60px, CCW): thin hairline + 3 orbital arcs + 6 diamond nodes
		var r2 := 60.0
		draw_arc(center, r2, 0.0, TAU, 64, Color(0.96, 0.64, 0.20, 0.30), 1.0)
		for s2 in range(3):
			var sa2 := -_t * 0.44 + float(s2) * (TAU / 3.0)
			draw_arc(center, r2, sa2, sa2 + 1.15, 24, col_gold_mid, 1.3)
		for n2 in range(6):
			var na2 := -_t * 0.44 + float(n2) * (TAU / 6.0)
			var np := center + Vector2(cos(na2), sin(na2)) * r2
			draw_colored_polygon(PackedVector2Array([
				np + Vector2(0.0, -2.0), np + Vector2(2.0, 0.0), np + Vector2(0.0, 2.0), np + Vector2(-2.0, 0.0)
			]), col_gold_hi if (n2 % 2 == 0) else col_gold_mid)

		# Ring 3 (Outer Celestial Ring, r = 72px, slow CW): fine compass ring + 8 etched tick markers + soft pulse ripple
		var r3 := 72.0
		draw_arc(center, r3, 0.0, TAU, 72, Color(0.55, 0.38, 0.22, 0.36), 1.0)
		for k3 in range(24):
			var a3 := float(k3) * (TAU / 24.0) + _t * 0.14
			var is_card := (k3 % 6 == 0)
			var is_ord := (k3 % 3 == 0)
			var l3 := 4.5 if is_card else (2.5 if is_ord else 1.5)
			draw_line(
				center + Vector2(cos(a3), sin(a3)) * (r3 - 1.0),
				center + Vector2(cos(a3), sin(a3)) * (r3 + l3),
				col_gold_hi if is_card else col_gold_dim,
				1.2 if is_card else 1.0
			)
		# Gentle expanding resonance echo
		for w in range(2):
			var wt := fmod(_t * 0.36 + float(w) * 0.5, 1.0)
			var wr := lerpf(44.0, 98.0, wt)
			draw_arc(center, wr, 0.0, TAU, 48, Color(0.96, 0.64, 0.21, (1.0 - wt) * 0.32), 1.0)

		# 5. Subtle Flanking Gilded Ornament Rule Beneath Title
		if prog > 0.20:
			var rule_a := clampf((prog - 0.20) * 2.5, 0.0, 0.85)
			var rule_y := 181.0
			draw_line(Vector2(112.0, rule_y), Vector2(182.0, rule_y), Color(0.55, 0.38, 0.22, 0.65 * rule_a), 1.0)
			draw_line(Vector2(202.0, rule_y), Vector2(272.0, rule_y), Color(0.55, 0.38, 0.22, 0.65 * rule_a), 1.0)
			draw_colored_polygon(PackedVector2Array([
				Vector2(192.0, rule_y - 2.0), Vector2(194.5, rule_y), Vector2(192.0, rule_y + 2.0), Vector2(189.5, rule_y)
			]), Color(1.0, 0.82, 0.38, rule_a))

		# 6. Outer Ambient Golden Dust Specks
		for d in _outer_dust:
			var dx: float = float(d["x"])
			var dy: float = float(d["y"])
			var dp: float = 0.45 + 0.55 * sin(_t * 3.8 + float(d["ph"]))
			draw_rect(Rect2(floorf(dx), floorf(dy), 1.0, 1.0), Color(0.98, 0.72, 0.28, 0.62 * dp))

	static func _make_radial_amber_glow() -> GradientTexture2D:
		var gt := GradientTexture2D.new()
		gt.width = 128
		gt.height = 128
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(0.5, 0.0)
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.30, 0.66, 1.0])
		g.colors = PackedColorArray([
			Color(1.0, 0.90, 0.56, 0.94),
			Color(0.96, 0.56, 0.16, 0.46),
			Color(0.72, 0.28, 0.06, 0.14),
			Color(0.0, 0.0, 0.0, 0.0),
		])
		gt.gradient = g
		return gt


class _AncientSparkForeground extends Control:
	## Fine amber dust & sparks spiraling gently inward toward the medallion's glowing core.
	var owner_spark: _AncientSparkLayer = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if owner_spark == null:
			return
		var center := Vector2(VIEW_W * 0.5, 91.0)
		var t: float = owner_spark._t
		var prog: float = clampf(owner_spark.seal_progress, 0.0, 1.0)
		for sp in owner_spark._spiral_sparks:
			var u := fmod(t * float(sp["speed"]) + float(sp["phase"]), 1.0)
			# Spiral gracefully inward from outer halo toward the molten core
			var r := lerpf(float(sp["r_max"]), 4.0, pow(u, 0.85))
			var ang := float(sp["ang0"]) + u * 4.2 + t * 0.35
			var pos := center + Vector2(cos(ang), sin(ang)) * r
			# Smooth fade in at outer rim and brighten as it nears the core
			var alpha := sin(u * PI) * (0.65 + 0.35 * sin(t * 6.0 + float(sp["twinkle"]))) * clampf(prog * 1.5 + 0.25, 0.0, 1.0)
			var sz: float = float(sp["sz"])
			var col := COL_AMBER_BRIGHT if (u > 0.55 or sz > 1.5) else COL_AMBER_GOLD
			draw_rect(Rect2(floorf(pos.x), floorf(pos.y), sz, sz), Color(col.r, col.g, col.b, alpha))


class _DiagonalShowcaseLayer extends Control:
	## B2W2-Style Dynamic Elemental Starter Spotlight Slash (Kindlony, Finnyx, Cycylo):
	## - Diagonal elemental gradient + pixel halftone/scanlines + rotating elemental crest watermark
	## - Beveled metallic gold trim rails with animated light-sheen sweep
	## - Varying-length animated speed-lines + elemental particles (embers / bubbles / leaves & pollen)
	## - Snappy elastic scale-in entrance + battle-ready idle breathing animation
	## - Crisp beveled dark-basalt nameplate header so title pops cleanly off the gradient!
	var owner_intro: CinematicIntro = null
	var _species_id: String = "kindlony"
	var _title: String = ""
	var _primary: Color = Color("#E85A3C")
	var _secondary: Color = Color("#FFE28A")
	var _dir: int = 1
	var _slide_t: float = 0.0
	var _cut_elapsed: float = 0.0
	var _time: float = 0.0
	var _base_sprite_scale: float = 1.0
	var _slash_rect: ColorRect = null
	var _slash_mat: ShaderMaterial = null
	var _crest_cache: Dictionary = {}
	var _sprite: Sprite2D = null
	var _fg_vfx: _StarterSlashForegroundVFX = null
	var _header_plate: PanelContainer = null
	var _label: Label = null
	var _speed_lines: Array[Dictionary] = []
	var _elem_particles: Array[Dictionary] = []

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

		# 1. Elemental Angled Parallelogram Shader Panel (gradient + halftone + rotating crest + metallic sheen rails)
		_slash_rect = ColorRect.new()
		_slash_rect.name = "ElementalSlashShaderPanel"
		_slash_rect.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_slash_rect.position = Vector2.ZERO
		_slash_rect.size = Vector2(VIEW_W, VIEW_H)
		_slash_rect.color = Color(1.0, 1.0, 1.0, 1.0)
		_slash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_slash_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_slash_rect.z_index = 1
		if ResourceLoader.exists(STARTER_SLASH_SHADER_PATH):
			var sh := ResourceLoader.load(STARTER_SLASH_SHADER_PATH) as Shader
			if sh != null:
				_slash_mat = ShaderMaterial.new()
				_slash_mat.shader = sh
				_slash_rect.material = _slash_mat
		add_child(_slash_rect)

		# 1B. Action Speed-Lines Layer (behind starter sprite so faces stay 100% crisp & unobstructed!)
		var speed_vfx := _StarterSpeedLinesVFX.new()
		speed_vfx.name = "StarterSpeedLinesVFX"
		speed_vfx.owner_slash = self
		speed_vfx.position = Vector2.ZERO
		speed_vfx.size = Vector2(VIEW_W, VIEW_H)
		speed_vfx.z_index = 2
		add_child(speed_vfx)

		# 2. Starter Sprite with snappy scale-in entrance & battle-ready idle breathing
		_sprite = Sprite2D.new()
		_sprite.name = "StarterShowcaseSprite"
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.position = Vector2(VIEW_W * 0.5, VIEW_H * 0.54)
		_sprite.z_index = 3
		add_child(_sprite)

		# 3. Foreground Elemental Particles (Embers / Bubbles / Leaves & Pollen)
		_fg_vfx = _StarterSlashForegroundVFX.new()
		_fg_vfx.name = "StarterSlashForegroundVFX"
		_fg_vfx.owner_slash = self
		_fg_vfx.position = Vector2.ZERO
		_fg_vfx.size = Vector2(VIEW_W, VIEW_H)
		_fg_vfx.z_index = 4
		add_child(_fg_vfx)

		# 4. Crisp Beveled Basalt Header Nameplate ("KINDLONY  //  FLAME RAPTOR")
		var hdr_cc := CenterContainer.new()
		hdr_cc.name = "StarterHeaderCenter"
		hdr_cc.position = Vector2(0.0, 23.0)
		hdr_cc.size = Vector2(VIEW_W, 20.0)
		hdr_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hdr_cc.z_index = 6
		add_child(hdr_cc)

		_header_plate = PanelContainer.new()
		_header_plate.name = "StarterHeaderPlate"
		_header_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_header_plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hdr_cc.add_child(_header_plate)

		_label = Label.new()
		_label.name = "StarterHeaderLabel"
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_label.add_theme_font_size_override("font_size", 8)
		_label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04, 0.98))
		_label.add_theme_constant_override("outline_size", 2)
		_label.add_theme_color_override("font_shadow_color", Color(0.01, 0.01, 0.02, 0.92))
		_label.add_theme_constant_override("shadow_offset_x", 0)
		_label.add_theme_constant_override("shadow_offset_y", 1)
		_header_plate.add_child(_label)

		# Seed 26 crisp varying-length animated speed-lines
		for i in range(26):
			_speed_lines.append({
				"y": 24.0 + fmod(float(i) * 19.3 + 5.0, VIEW_H - 48.0),
				"len": 16.0 + fmod(float(i) * 29.7, 68.0),
				"speed": 260.0 + fmod(float(i) * 87.3, 340.0),
				"phase": fmod(float(i) * 43.1, VIEW_W + 120.0),
				"thick": 1.0 if (i % 3 != 0) else 2.0,
				"alpha": 0.24 + fmod(float(i) * 0.13, 0.42),
				"bright": (i % 2 == 0),
			})
		# Seed 36 elemental particles (embers / bubbles / drifting leaves + pollen)
		for p in range(36):
			_elem_particles.append({
				"u": fmod(float(p) * 0.193 + 0.07, 1.0), # horizontal position across slash (0..1)
				"v": fmod(float(p) * 0.271 + 0.11, 1.0), # vertical progress (0..1)
				"vy": 0.18 + fmod(float(p) * 0.067, 0.28),
				"sway": 4.0 + fmod(float(p) * 3.7, 10.0),
				"sz": 1.0 if (p % 3 == 0) else (2.0 if (p % 3 == 1) else 3.0),
				"ph": float(p) * 1.17,
				"kind": p % 3,
			})

	func _load_crest(species_id: String) -> Texture2D:
		if _crest_cache.has(species_id):
			return _crest_cache[species_id] as Texture2D
		var path := CREST_FLAME_PATH
		if species_id == "finnyx":
			path = CREST_WAVE_PATH
		elif species_id == "cycylo":
			path = CREST_LEAF_PATH
		var tex: Texture2D = null
		if ResourceLoader.exists(path):
			tex = ResourceLoader.load(path) as Texture2D
		elif FileAccess.file_exists(path):
			var im := Image.load_from_file(ProjectSettings.globalize_path(path))
			if im != null and not im.is_empty():
				tex = ImageTexture.create_from_image(im)
		_crest_cache[species_id] = tex
		return tex

	func _get_element_palette(species_id: String) -> Dictionary:
		if species_id == "finnyx":
			return {
				"dark": Color("#071936"),
				"mid": Color("#1260A8"),
				"bright": Color("#32D4F2"),
				"trim": Color("#B8F4FF"),
				"bronze": Color("#467CA8"),
				"plate_border": Color("#46C8F0"),
			}
		elif species_id == "cycylo":
			return {
				"dark": Color("#0A2616"),
				"mid": Color("#1E763D"),
				"bright": Color("#6AC244"),
				"trim": Color("#E4FA9C"),
				"bronze": Color("#5C863E"),
				"plate_border": Color("#6AC450"),
			}
		# Default: Kindlony (Fire — deep volcanic crimson-to-amber gradient)
		return {
			"dark": Color("#2E080D"),
			"mid": Color("#A82614"),
			"bright": Color("#F07E22"),
			"trim": Color("#FFE28A"),
			"bronze": Color("#9A6A38"),
			"plate_border": Color("#F4A236"),
		}

	func show_cut(title: String, primary: Color, secondary: Color, tex: Texture2D, dir: int, species_id: String = "kindlony") -> void:
		_species_id = species_id.strip_edges().to_lower()
		if _species_id.is_empty():
			_species_id = "kindlony"
		_title = title
		_primary = primary
		_secondary = secondary
		_dir = dir
		_slide_t = 0.0
		_cut_elapsed = 0.0
		_sprite.texture = tex
		var max_dim := maxf(float(tex.get_width()), float(tex.get_height())) if tex != null else 96.0
		# Strict integer scale (1x for 96px cutouts, 2x only for tiny <=56px sprites) -> zero mixels!
		_base_sprite_scale = 2.0 if max_dim <= 56.0 else 1.0
		_sprite.scale = Vector2(_base_sprite_scale, _base_sprite_scale)
		_sprite.modulate = Color(0.05, 0.05, 0.08, 1.0)

		var pal := _get_element_palette(_species_id)
		_label.text = title
		_label.add_theme_color_override("font_color", pal["trim"] as Color)
		if owner_intro != null and owner_intro._clean_bold_font != null:
			_label.add_theme_font_override("font", owner_intro._clean_bold_font)
		if is_instance_valid(_header_plate):
			_header_plate.add_theme_stylebox_override(
				"panel",
				MesozoicUIStyle.make_chamfered_card_9slice(Color(0.075, 0.080, 0.105, 0.92), pal["plate_border"] as Color, 12, 3, 3, false)
			)

		if _slash_mat != null:
			_slash_mat.set_shader_parameter("col_dark", pal["dark"] as Color)
			_slash_mat.set_shader_parameter("col_mid", pal["mid"] as Color)
			_slash_mat.set_shader_parameter("col_bright", pal["bright"] as Color)
			_slash_mat.set_shader_parameter("col_trim", pal["trim"] as Color)
			_slash_mat.set_shader_parameter("col_bronze", pal["bronze"] as Color)
			var ctex := _load_crest(_species_id)
			if ctex != null:
				_slash_mat.set_shader_parameter("crest_tex", ctex)
				_slash_mat.set_shader_parameter("has_crest", 1.0)
			else:
				_slash_mat.set_shader_parameter("has_crest", 0.0)

		_sync_slash_uniforms()
		queue_redraw()
		if is_instance_valid(_fg_vfx):
			_fg_vfx.queue_redraw()

	func force_progress(p: float) -> void:
		_slide_t = clampf(p, 0.0, 1.0)
		_cut_elapsed = maxf(0.32, p * 0.78)
		_time = 0.42 + p * 0.85
		_update_sprite_transform()
		_sync_slash_uniforms()
		queue_redraw()
		if is_instance_valid(_fg_vfx):
			_fg_vfx.queue_redraw()

	func advance(delta: float) -> void:
		_time += delta
		_cut_elapsed += delta
		_slide_t = minf(1.0, _slide_t + delta * 6.5)
		_update_sprite_transform()
		_sync_slash_uniforms()
		queue_redraw()
		if is_instance_valid(_fg_vfx):
			_fg_vfx.queue_redraw()

	func _sync_slash_uniforms() -> void:
		if is_instance_valid(_slash_rect):
			_slash_rect.position = Vector2.ZERO
			_slash_rect.size = Vector2(VIEW_W, VIEW_H)
		var sp_node := get_node_or_null("StarterSpeedLinesVFX") as Control
		if is_instance_valid(sp_node):
			sp_node.queue_redraw()
		if _slash_mat == null:
			return
		var ease_t := 1.0 - pow(1.0 - _slide_t, 3.0)
		var shift := (1.0 - ease_t) * float(_dir) * 155.0
		_slash_mat.set_shader_parameter("slant_px", 44.0 * float(_dir))
		_slash_mat.set_shader_parameter("shift_px", shift)
		_slash_mat.set_shader_parameter("time_sec", _time)

	func _update_sprite_transform() -> void:
		var ease_t := 1.0 - pow(1.0 - _slide_t, 3.0)
		var offset_x := (1.0 - ease_t) * float(_dir) * 135.0
		# Strict integer scale & integer-pixel snapped entrance hop (zero fractional squash/stretch blur!)
		var pop_t := clampf(_cut_elapsed / 0.24, 0.0, 1.0)
		var pop_hop := -sin(pop_t * PI) * 5.0
		var hop_y := -absf(sin(_time * 3.4)) * 3.0
		_sprite.scale = Vector2(_base_sprite_scale, _base_sprite_scale)
		_sprite.position = Vector2(roundf(VIEW_W * 0.5 + offset_x), roundf(VIEW_H * 0.54 + pop_hop + hop_y))
		# Dramatic backlit silhouette -> crisp luminous reveal flash -> vibrant battle colors!
		if _cut_elapsed < 0.15:
			_sprite.modulate = Color(0.05, 0.05, 0.08, 1.0)
		elif _cut_elapsed < 0.26:
			var ft := (_cut_elapsed - 0.15) / 0.11
			_sprite.modulate = Color(1.55, 1.45, 1.25, 1.0).lerp(Color(1.0, 1.0, 1.0, 1.0), ft)
		else:
			_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)

	func _draw() -> void:
		# Translucent dark-basalt veil so our crisp zero-blur Worldhearth vista glows softly behind the slash!
		draw_rect(Rect2(0.0, 19.0, VIEW_W, VIEW_H - 40.0), Color(0.05, 0.05, 0.08, 0.52))


class _StarterSpeedLinesVFX extends Control:
	## Crisp varying-length animated speed-lines + subtle grounded shadow ellipse behind the featured starter.
	var owner_slash: _DiagonalShowcaseLayer = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if owner_slash == null:
			return
		var t: float = owner_slash._time
		var dir_f: float = float(owner_slash._dir)
		var sp_id: String = owner_slash._species_id
		var pal: Dictionary = owner_slash._get_element_palette(sp_id)
		var trim_col: Color = pal["trim"] as Color

		# Crisp Varying-Length Animated Speed-Lines zipping cleanly behind the starter sprite
		for sl in owner_slash._speed_lines:
			var ly: float = float(sl["y"])
			var llen: float = float(sl["len"])
			var lspd: float = float(sl["speed"])
			var lph: float = float(sl["phase"])
			var lth: float = float(sl["thick"])
			var la: float = float(sl["alpha"])
			var travel := fmod(t * lspd + lph, VIEW_W + 140.0) - 70.0
			var sx := travel if dir_f > 0.0 else (VIEW_W - travel)
			var lcol := Color(trim_col.r, trim_col.g, trim_col.b, la) if bool(sl["bright"]) else Color(1.0, 0.98, 0.92, la * 0.72)
			draw_line(Vector2(sx, ly), Vector2(sx + llen * dir_f, ly), lcol, lth)

		# Subtle dark grounding shadow ellipse right beneath the starter's feet
		if is_instance_valid(owner_slash._sprite):
			var sp_pos := owner_slash._sprite.position
			var sh_pts := PackedVector2Array()
			for i in range(20):
				var a := float(i) * (TAU / 20.0)
				sh_pts.append(Vector2(sp_pos.x + cos(a) * 30.0, VIEW_H * 0.54 + 36.0 + sin(a) * 6.0))
			draw_colored_polygon(sh_pts, Color(0.03, 0.02, 0.05, 0.42))


class _StarterSlashForegroundVFX extends Control:
	## Animated elemental ambient particles (embers / water bubbles / leaves & pollen) clipped inside the slash!
	var owner_slash: _DiagonalShowcaseLayer = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if owner_slash == null:
			return
		var t: float = owner_slash._time
		var dir_f: float = float(owner_slash._dir)
		var ease_t: float = 1.0 - pow(1.0 - owner_slash._slide_t, 3.0)
		var shift: float = (1.0 - ease_t) * dir_f * 155.0
		var slant: float = 44.0 * dir_f
		var sp_id: String = owner_slash._species_id
		var pal: Dictionary = owner_slash._get_element_palette(sp_id)
		var bright_col: Color = pal["bright"] as Color

		# Elemental Ambient Particles clipped inside the diagonal slash silhouette!
		for ep in owner_slash._elem_particles:
			var u: float = float(ep["u"])
			var base_v: float = float(ep["v"])
			var vy: float = float(ep["vy"])
			var ph: float = float(ep["ph"])
			var sz: float = float(ep["sz"])
			var kind: int = int(ep["kind"])

			# Fire & Water rise upward; Grass leaves drift gently diagonally downward & pollen floats!
			var v := fmod(base_v - t * vy + 10.0, 1.0)
			if sp_id == "cycylo" and kind != 0:
				v = fmod(base_v + t * (vy * 0.65), 1.0)
			var py := lerpf(23.0, VIEW_H - 25.0, v)
			var x_off := lerpf(slant, -slant, v) + shift
			var x_l := 74.0 + x_off
			var x_r := 310.0 + x_off
			var sway_x := sin(t * 3.2 + ph) * float(ep["sway"])
			var px := clampf(lerpf(x_l + 6.0, x_r - 6.0, u) + sway_x, x_l + 4.0, x_r - 4.0)
			var fade := sin(v * PI)
			var pa := clampf(fade * (0.68 + 0.32 * sin(t * 5.0 + ph)), 0.0, 0.96)

			if sp_id == "finnyx":
				# Glistening pixel bubbles (hollow bright rim + specular glint dot) & water droplets!
				var r := 1.5 + sz * 0.8
				if kind == 0:
					draw_arc(Vector2(floorf(px), floorf(py)), r, 0.0, TAU, 10, Color(0.75, 0.96, 1.0, pa * 0.90), 1.0)
					draw_rect(Rect2(floorf(px - r * 0.45), floorf(py - r * 0.45), 1.0, 1.0), Color(1.0, 1.0, 1.0, pa))
				else:
					draw_rect(Rect2(floorf(px), floorf(py), maxf(1.0, sz - 1.0), sz), Color(0.55, 0.92, 1.0, pa * 0.85))
					draw_rect(Rect2(floorf(px), floorf(py), 1.0, 1.0), Color(1.0, 1.0, 1.0, pa))
			elif sp_id == "cycylo":
				# Fluttering pixel leaves (angled emerald diamonds) + glowing golden pollen motes!
				if kind == 0:
					draw_rect(Rect2(floorf(px), floorf(py), 1.5, 1.5), Color(1.0, 0.94, 0.56, pa * 0.92))
				else:
					var tilt := sin(t * 4.0 + ph) * 1.6
					var lpts := PackedVector2Array([
						Vector2(px - 2.5, py - tilt),
						Vector2(px, py - 1.5),
						Vector2(px + 2.5, py + tilt),
						Vector2(px, py + 1.5),
					])
					draw_colored_polygon(lpts, Color(0.44, 0.88, 0.36, pa * 0.92))
					draw_rect(Rect2(floorf(px), floorf(py), 1.0, 1.0), Color(0.86, 1.0, 0.62, pa))
			else:
				# Kindlony: Blazing rising pixel embers & white-gold spark flickers!
				var ecol := Color(1.0, 0.94, 0.62, pa) if kind == 0 else Color(bright_col.r, bright_col.g, bright_col.b, pa * 0.95)
				draw_rect(Rect2(floorf(px), floorf(py), sz, sz), ecol)
				if sz >= 2.0:
					draw_rect(Rect2(floorf(px), floorf(py), 1.0, 1.0), Color(1.0, 0.98, 0.86, pa))


class _WarningTriangleIcon extends Control:
	## Crisp pixel-art golden warning triangle icon (⚠) rendered inside the letterbox alert bar.
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if visible:
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var pulse := 0.82 + 0.18 * sin(_t * 7.5)
		var tri_out := PackedVector2Array([Vector2(5.5, 0.5), Vector2(11.0, 10.5), Vector2(0.0, 10.5)])
		var tri_in := PackedVector2Array([Vector2(5.5, 2.2), Vector2(9.6, 9.5), Vector2(1.4, 9.5)])
		draw_colored_polygon(tri_out, Color(0.06, 0.05, 0.04, 0.95))
		draw_colored_polygon(tri_in, Color(0.98, 0.68, 0.20, pulse))
		draw_polyline(PackedVector2Array([tri_out[0], tri_out[1], tri_out[2], tri_out[0]]), Color(1.0, 0.88, 0.48, pulse), 1.0)
		# Crisp exclamation mark inside warning triangle
		draw_rect(Rect2(5.0, 4.0, 1.2, 3.0), Color(0.10, 0.07, 0.04, 1.0))
		draw_rect(Rect2(5.0, 7.8, 1.2, 1.2), Color(0.10, 0.07, 0.04, 1.0))


class _ApexSurgeLayer extends Control:
	## Overhauled Tactical Paleo-Tech Scanner HUD + Layered Dusk Jungle Backdrop +
	## Molten-Veined Obsidian Apex Creature + Crackling Resonance Arcs & Eye-Flare!
	const DUSK_JUNGLE_BG_PATH := "res://assets/ui/apex_dusk_jungle_backdrop.png"
	const OBSIDIAN_SHADER_PATH := "res://shaders/vfx/apex_molten_obsidian.gdshader"

	var owner_intro: CinematicIntro = null
	var surge_progress: float = 0.0
	var apex_tex: Texture2D = null
	var _t: float = 0.0
	var _corona_tex: GradientTexture2D = null
	var _bg_tex: Texture2D = null
	var _creature_rect: TextureRect = null
	var _obsidian_mat: ShaderMaterial = null
	var _fg_vfx: _ApexForegroundVFX = null
	var _embers: Array[Dictionary] = []

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_corona_tex = _AncientSparkLayer._make_radial_amber_glow()

		# 1. Load Crisp Zero-Blur Layered Dusk Jungle Backdrop (drawn opaque in _draw behind reticle & creature!)
		if ResourceLoader.exists(DUSK_JUNGLE_BG_PATH):
			_bg_tex = ResourceLoader.load(DUSK_JUNGLE_BG_PATH) as Texture2D
		elif FileAccess.file_exists(DUSK_JUNGLE_BG_PATH):
			var im := Image.load_from_file(ProjectSettings.globalize_path(DUSK_JUNGLE_BG_PATH))
			if im != null and not im.is_empty():
				_bg_tex = ImageTexture.create_from_image(im)

		# 2. Molten-Veined Obsidian Creature Sprite rendered at exact 1:1 native pixel resolution!
		_creature_rect = TextureRect.new()
		_creature_rect.name = "ApexMoltenObsidianSprite"
		_creature_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_creature_rect.expand_mode = TextureRect.EXPAND_KEEP_SIZE
		_creature_rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		_creature_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_creature_rect.z_index = 2
		if ResourceLoader.exists(OBSIDIAN_SHADER_PATH):
			var sh := ResourceLoader.load(OBSIDIAN_SHADER_PATH) as Shader
			if sh != null:
				_obsidian_mat = ShaderMaterial.new()
				_obsidian_mat.shader = sh
				_creature_rect.material = _obsidian_mat
		add_child(_creature_rect)

		# 3. Foreground Resonance Lightning, Rising Embers, Eye-Flare & Outer Tactical HUD Brackets
		_fg_vfx = _ApexForegroundVFX.new()
		_fg_vfx.name = "ApexScannerForegroundVFX"
		_fg_vfx.owner_surge = self
		_fg_vfx.set_anchors_preset(Control.PRESET_FULL_RECT)
		_fg_vfx.z_index = 4
		add_child(_fg_vfx)

		for i in range(34):
			_embers.append({
				"x": fmod(float(i) * 37.3 + 19.0, VIEW_W),
				"y": 24.0 + fmod(float(i) * 23.7 + 7.0, VIEW_H - 48.0),
				"vy": 14.0 + fmod(float(i) * 8.3, 28.0),
				"vx": -6.0 + fmod(float(i) * 5.9, 14.0),
				"sz": 1.0 if (i % 3 != 0) else 2.0,
				"ph": float(i) * 0.9,
			})

	func set_apex_texture(tex: Texture2D) -> void:
		apex_tex = tex
		if is_instance_valid(_creature_rect):
			_creature_rect.texture = tex
		_sync_creature_layout()

	func get_creature_draw_rect() -> Rect2:
		var center := Vector2(VIEW_W * 0.5, 119.0)
		var tex_sz := apex_tex.get_size() if apex_tex != null else Vector2(192.0, 192.0)
		# Strict 1:1 native pixel size (zero fractional downscale!) with subtle integer-snapped surge lift
		var lift_y := roundf(lerpf(3.0, -2.0, clampf(surge_progress, 0.0, 1.0)))
		var pos := Vector2(roundf(center.x - tex_sz.x * 0.5 + 2.0), roundf(center.y - tex_sz.y * 0.5 + lift_y))
		return Rect2(pos, tex_sz)

	func _sync_creature_layout() -> void:
		if not is_instance_valid(_creature_rect):
			return
		var r := get_creature_draw_rect()
		_creature_rect.position = r.position
		_creature_rect.size = r.size
		if _obsidian_mat != null:
			_obsidian_mat.set_shader_parameter("surge_progress", clampf(surge_progress, 0.0, 1.0))
			_obsidian_mat.set_shader_parameter("time_sec", _t)

	func advance(delta: float) -> void:
		_t += delta
		for e in _embers:
			e["y"] = float(e["y"]) - float(e["vy"]) * delta
			e["x"] = float(e["x"]) + float(e["vx"]) * delta
			if float(e["y"]) < 20.0:
				e["y"] = VIEW_H - 22.0
				e["x"] = fmod(float(e["x"]) + 53.0, VIEW_W)
		_sync_creature_layout()
		queue_redraw()
		if is_instance_valid(_fg_vfx):
			_fg_vfx.queue_redraw()

	func _draw() -> void:
		var center := Vector2(VIEW_W * 0.5, VIEW_H * 0.515)
		var frame_rect := Rect2(0.0, 19.0, VIEW_W, VIEW_H - 40.0)
		# 0. Opaque Zero-Blur 16-bit Prehistoric Dusk Jungle Backdrop (cleanly replaces blocky 3D bg!)
		if _bg_tex != null:
			draw_texture_rect(_bg_tex, frame_rect, false, Color(0.92, 0.88, 0.94, 1.0))
		else:
			draw_rect(frame_rect, Color(0.06, 0.04, 0.08, 1.0))
		# Subtle dark atmospheric contrast wash so golden reticle & obsidian veins pop cleanly
		draw_rect(frame_rect, Color(0.04, 0.025, 0.06, 0.22))

		# Subtle horizontal paleo-tech scanner scanlines across viewport
		for sy in range(20, int(VIEW_H) - 21, 3):
			draw_line(Vector2(0.0, float(sy)), Vector2(VIEW_W, float(sy)), Color(0.04, 0.03, 0.02, 0.14), 1.0)

		# Warm pulsing golden-amber resonance corona behind the concentric reticle & creature
		var corona_d := lerpf(178.0, 248.0, surge_progress)
		if _corona_tex != null:
			var crect := Rect2(center - Vector2(corona_d, corona_d) * 0.5, Vector2(corona_d, corona_d))
			draw_texture_rect(_corona_tex, crect, false, Color(1.0, 0.72, 0.22, 0.52 + surge_progress * 0.28))

		# ======================================================================
		# PRECISION CONCENTRIC PALEO-TECH RETICLE (Multi-Layer Rotating HUD Rings)
		# ======================================================================
		var r_outer := lerpf(96.0, 86.0, surge_progress)
		var r_mid := r_outer - 13.0
		var r_inner := r_outer - 27.0
		var col_gold_dark := Color(0.62, 0.44, 0.18, 0.78)
		var col_gold_bright := Color(0.98, 0.68, 0.22, 0.90)
		var col_amber_hi := Color(1.0, 0.88, 0.48, 0.95)

		# Outer faint full hairline circle + 36 fine radial degree ticks (every 10 deg, major every 30 deg!)
		draw_arc(center, r_outer, 0.0, TAU, 64, Color(0.62, 0.44, 0.18, 0.42), 1.0)
		for deg_i in range(36):
			var a := float(deg_i) * (TAU / 36.0) + _t * 0.18
			var is_cardinal := (deg_i % 9 == 0)
			var is_major := (deg_i % 3 == 0)
			var t_len := 6.0 if is_cardinal else (4.0 if is_major else 2.0)
			var p0 := center + Vector2(cos(a), sin(a)) * (r_outer - 1.0)
			var p1 := center + Vector2(cos(a), sin(a)) * (r_outer + t_len)
			draw_line(p0, p1, col_amber_hi if is_cardinal else (col_gold_bright if is_major else col_gold_dark), 1.5 if is_cardinal else 1.0)

		# Rotating outer thick segmented amber arcs
		for seg in range(4):
			var a0 := _t * 0.55 + float(seg) * (PI * 0.5) + 0.12
			draw_arc(center, r_outer - 4.0, a0, a0 + 0.95, 24, col_gold_bright, 2.0)

		# Counter-rotating mid precision ring with fine sub-ticks & cardinal crosshair diamonds
		draw_arc(center, r_mid, 0.0, TAU, 56, Color(0.96, 0.64, 0.20, 0.32), 1.0)
		for seg2 in range(3):
			var b0 := -_t * 0.85 + float(seg2) * (TAU / 3.0)
			draw_arc(center, r_mid, b0, b0 + 1.15, 28, col_amber_hi, 1.2)
		for ci in range(4):
			var ca := float(ci) * (PI * 0.5)
			var dir_v := Vector2(cos(ca), sin(ca))
			var perp_v := Vector2(-dir_v.y, dir_v.x)
			# Cardinal crosshair bracket line
			draw_line(center + dir_v * (r_mid - 7.0), center + dir_v * (r_outer + 9.0), col_gold_bright, 1.2)
			# Small diamond marker on mid ring
			var dm_c := center + dir_v * r_mid
			draw_colored_polygon(PackedVector2Array([
				dm_c + dir_v * 3.0, dm_c + perp_v * 2.2,
				dm_c - dir_v * 3.0, dm_c - perp_v * 2.2,
			]), col_amber_hi)

		# Inner fast-rotating resonance ring + expanding shockwave pulses
		for seg3 in range(6):
			var c0 := _t * 1.35 + float(seg3) * (TAU / 6.0)
			draw_arc(center, r_inner, c0, c0 + 0.52, 16, Color(1.0, 0.78, 0.30, 0.68), 1.2)
		for wave in range(2):
			var wt := fmod(surge_progress * 1.9 + float(wave) * 0.5 + _t * 0.25, 1.0)
			var wr := lerpf(42.0, 148.0, wt)
			var wa := (1.0 - wt) * 0.45 * clampf(surge_progress * 1.4, 0.25, 1.0)
			draw_arc(center, wr, 0.0, TAU, 48, Color(1.0, 0.68, 0.20, wa), lerpf(1.8, 0.8, wt))


class _ApexForegroundVFX extends Control:
	var owner_surge: _ApexSurgeLayer = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if owner_surge == null:
			return
		var t: float = owner_surge._t
		var prog: float = clampf(owner_surge.surge_progress, 0.0, 1.0)
		var c_rect: Rect2 = owner_surge.get_creature_draw_rect()
		var center: Vector2 = c_rect.position + c_rect.size * 0.5

		# 1. Crackling Golden-Orange Resonance Lightning Arcs radiating outward from the body!
		var bolt_origins: Array[Array] = [
			[Vector2(0.32, 0.24), Vector2(-0.88, -0.45)],
			[Vector2(0.62, 0.28), Vector2(0.84, -0.52)],
			[Vector2(0.24, 0.56), Vector2(-0.92, 0.14)],
			[Vector2(0.74, 0.52), Vector2(0.95, 0.08)],
			[Vector2(0.34, 0.76), Vector2(-0.78, 0.62)],
			[Vector2(0.68, 0.74), Vector2(0.82, 0.58)],
		]
		for bi in range(bolt_origins.size()):
			var uv_start: Vector2 = bolt_origins[bi][0] as Vector2
			var out_dir: Vector2 = (bolt_origins[bi][1] as Vector2).normalized()
			var perp := Vector2(-out_dir.y, out_dir.x)
			var p0 := c_rect.position + Vector2(c_rect.size.x * uv_start.x, c_rect.size.y * uv_start.y)
			var bolt_len := lerpf(24.0, 56.0, prog) * (0.82 + 0.18 * sin(t * 9.0 + float(bi) * 2.1))
			var pts := PackedVector2Array([p0])
			var segs := 6
			var flick_step: float = floorf(t * 14.0) + float(bi) * 3.7
			for s in range(1, segs + 1):
				var u := float(s) / float(segs)
				var jag := sin(flick_step * 5.3 + float(s) * 4.1 + float(bi)) * (6.5 * sin(u * PI))
				pts.append(p0 + out_dir * (bolt_len * u) + perp * jag)
			var ba := clampf((0.45 + 0.55 * prog) * (0.72 + 0.28 * sin(t * 15.0 + float(bi) * 1.7)), 0.0, 1.0)
			# Outer fiery orange-amber glow stroke + crisp white-gold core bolt
			draw_polyline(pts, Color(1.0, 0.46, 0.08, 0.58 * ba), 2.8)
			draw_polyline(pts, Color(1.0, 0.88, 0.46, 0.96 * ba), 1.1)

		# 2. Drifting Rising Pixel Embers across foreground & jungle edges
		for e in owner_surge._embers:
			var ex: float = float(e["x"])
			var ey: float = float(e["y"])
			var esz: float = float(e["sz"])
			var ep: float = 0.55 + 0.45 * sin(t * 6.0 + float(e["ph"]))
			var ecol := COL_AMBER_BRIGHT if esz > 1.5 else COL_AMBER_GOLD
			draw_rect(Rect2(floor(ex), floor(ey), esz, esz), Color(ecol.r, ecol.g, ecol.b, 0.90 * ep))

		# 3. Crisp Horizontal Anamorphic Golden Eye-Flare anchored directly to the creature's eye!
		var eye_pos := c_rect.position + Vector2(c_rect.size.x * 0.242, c_rect.size.y * 0.162)
		var flare := clampf((prog - 0.08) * 1.45, 0.0, 1.0)
		if flare > 0.02:
			var beam_w := lerpf(22.0, 122.0, flare)
			var star_h := lerpf(8.0, 28.0, flare)
			if owner_surge._corona_tex != null:
				var eye_d := lerpf(18.0, 42.0, flare)
				draw_texture_rect(owner_surge._corona_tex, Rect2(eye_pos - Vector2(eye_d, eye_d) * 0.5, Vector2(eye_d, eye_d)), false, Color(1.0, 0.80, 0.28, 0.92 * flare))
			# Subtle outer amber beam halo
			draw_colored_polygon(PackedVector2Array([
				eye_pos + Vector2(-beam_w * 1.12, 0.0),
				eye_pos + Vector2(0.0, -4.6 * flare),
				eye_pos + Vector2(beam_w * 1.12, 0.0),
				eye_pos + Vector2(0.0, 4.6 * flare),
			]), Color(1.0, 0.58, 0.12, 0.42 * flare))
			# Razor-sharp golden horizontal anamorphic beam
			draw_colored_polygon(PackedVector2Array([
				eye_pos + Vector2(-beam_w, 0.0),
				eye_pos + Vector2(0.0, -2.2 * flare),
				eye_pos + Vector2(beam_w, 0.0),
				eye_pos + Vector2(0.0, 2.2 * flare),
			]), Color(1.0, 0.90, 0.48, 0.96 * flare))
			# Crisp vertical star spike + white-hot core
			draw_colored_polygon(PackedVector2Array([
				eye_pos + Vector2(0.0, -star_h),
				eye_pos + Vector2(2.0 * flare, 0.0),
				eye_pos + Vector2(0.0, star_h),
				eye_pos + Vector2(-2.0 * flare, 0.0),
			]), Color(1.0, 0.96, 0.76, 0.96 * flare))
			draw_circle(eye_pos, lerpf(1.6, 3.2, flare), Color(1.0, 0.99, 0.94, flare))

		# 4. TACTICAL PALEO-TECH OUTER VIEWPORT FRAME & FOUR CORNER TELEMETRY WIDGETS
		var x0 := 7.0
		var x1 := VIEW_W - 7.0
		var y0 := 23.0
		var y1 := VIEW_H - 25.0
		var ch := 8.0 # Corner chamfer size
		var col_wire := Color(0.62, 0.44, 0.18, 0.82)
		var col_hi := Color(0.98, 0.68, 0.22, 0.92)
		var col_dim := Color(0.55, 0.38, 0.16, 0.45)

		# Chamfered dark-gold outer viewport wireframe brackets (leaving graceful open gaps mid-edge)
		# Top-Left bracket
		draw_polyline(PackedVector2Array([Vector2(x0, y0 + 28.0), Vector2(x0, y0 + ch), Vector2(x0 + ch, y0), Vector2(x0 + 68.0, y0)]), col_wire, 1.2)
		draw_line(Vector2(x0 + ch, y0 + 2.0), Vector2(x0 + 28.0, y0 + 2.0), col_hi, 1.0)
		# Top-Right bracket
		draw_polyline(PackedVector2Array([Vector2(x1 - 68.0, y0), Vector2(x1 - ch, y0), Vector2(x1, y0 + ch), Vector2(x1, y0 + 28.0)]), col_wire, 1.2)
		draw_line(Vector2(x1 - 28.0, y0 + 2.0), Vector2(x1 - ch, y0 + 2.0), col_hi, 1.0)
		# Bottom-Left bracket
		draw_polyline(PackedVector2Array([Vector2(x0, y1 - 28.0), Vector2(x0, y1 - ch), Vector2(x0 + ch, y1), Vector2(x0 + 68.0, y1)]), col_wire, 1.2)
		draw_line(Vector2(x0 + ch, y1 - 2.0), Vector2(x0 + 28.0, y1 - 2.0), col_hi, 1.0)
		# Bottom-Right bracket
		draw_polyline(PackedVector2Array([Vector2(x1 - 68.0, y1), Vector2(x1 - ch, y1), Vector2(x1, y1 - ch), Vector2(x1, y1 - 28.0)]), col_wire, 1.2)
		draw_line(Vector2(x1 - 28.0, y1 - 2.0), Vector2(x1 - ch, y1 - 2.0), col_hi, 1.0)

		# Subtle edge calibration ruler tick-marks along top, bottom, left, and right mid-edges!
		for tx in range(96, int(VIEW_W) - 95, 8):
			var tl := 3.5 if (tx % 24 == 0) else 1.8
			draw_line(Vector2(float(tx), y0), Vector2(float(tx), y0 + tl), col_dim, 1.0)
			draw_line(Vector2(float(tx), y1), Vector2(float(tx), y1 - tl), col_dim, 1.0)
		for ty in range(62, int(VIEW_H) - 61, 8):
			var tl := 3.5 if (ty % 24 == 0) else 1.8
			draw_line(Vector2(x0, float(ty)), Vector2(x0 + tl, float(ty)), col_dim, 1.0)
			draw_line(Vector2(x1, float(ty)), Vector2(x1 - tl, float(ty)), col_dim, 1.0)

		# --- Corner Widget 1 (Top-Left): Animated Mini Seismic / Audio Waveform Bars ---
		var tl_box := Rect2(x0 + 8.0, y0 + 6.0, 46.0, 16.0)
		draw_rect(tl_box, Color(0.06, 0.05, 0.08, 0.64))
		draw_rect(tl_box, col_dim, false, 1.0)
		for bi in range(10):
			var bh := 2.0 + absf(sin(t * 7.2 + float(bi) * 0.85)) * (9.0 + prog * 3.0)
			var bx := tl_box.position.x + 3.0 + float(bi) * 4.0
			var bcol := col_hi if bh > 8.5 else col_wire
			draw_rect(Rect2(bx, tl_box.end.y - 2.0 - bh, 2.5, bh), bcol)

		# --- Corner Widget 2 (Top-Right): Pulsing Lock-On LED + Horizontal Resonance Telemetry Bars ---
		var tr_box := Rect2(x1 - 54.0, y0 + 6.0, 46.0, 16.0)
		draw_rect(tr_box, Color(0.06, 0.05, 0.08, 0.64))
		draw_rect(tr_box, col_dim, false, 1.0)
		var led_a := 0.45 + 0.55 * absf(sin(t * 8.0))
		draw_rect(Rect2(tr_box.end.x - 6.0, tr_box.position.y + 3.0, 3.0, 3.0), Color(1.0, 0.42, 0.14, led_a))
		for row_i in range(3):
			var rw := 10.0 + (0.45 + 0.55 * sin(t * 5.2 + float(row_i) * 1.9)) * 22.0
			var ry := tr_box.position.y + 3.0 + float(row_i) * 4.0
			draw_rect(Rect2(tr_box.position.x + 3.0, ry, rw, 2.2), col_hi if row_i == 0 else col_wire)

		# --- Corner Widget 3 (Bottom-Left): Live Oscilloscope Seismic Trace ---
		var bl_box := Rect2(x0 + 8.0, y1 - 22.0, 46.0, 16.0)
		draw_rect(bl_box, Color(0.06, 0.05, 0.08, 0.64))
		draw_rect(bl_box, col_dim, false, 1.0)
		draw_line(Vector2(bl_box.position.x + 2.0, bl_box.position.y + 8.0), Vector2(bl_box.end.x - 2.0, bl_box.position.y + 8.0), Color(0.55, 0.38, 0.16, 0.30), 1.0)
		var osc := PackedVector2Array()
		for oi in range(15):
			var ou := float(oi) / 14.0
			var ox := bl_box.position.x + 3.0 + ou * 40.0
			var oy := bl_box.position.y + 8.0 + sin(ou * 12.0 - t * 11.0) * (4.8 * sin(ou * PI)) * (0.6 + 0.4 * prog)
			osc.append(Vector2(ox, oy))
		draw_polyline(osc, col_hi, 1.1)

		# --- Corner Widget 4 (Bottom-Right): Thermal Core Cells + Pulsing Telemetry Scan Bars ---
		var br_box := Rect2(x1 - 54.0, y1 - 22.0, 46.0, 16.0)
		draw_rect(br_box, Color(0.06, 0.05, 0.08, 0.64))
		draw_rect(br_box, col_dim, false, 1.0)
		for ci in range(6):
			var lit := (float(ci) / 6.0) <= (0.55 + 0.45 * prog)
			var pulse_c := 0.72 + 0.28 * sin(t * 6.5 - float(ci) * 0.9)
			var c_fill := Color(0.98, 0.66, 0.20, 0.92 * pulse_c) if lit else Color(0.24, 0.18, 0.12, 0.55)
			draw_rect(Rect2(br_box.position.x + 3.0 + float(ci) * 6.8, br_box.position.y + 3.0, 5.0, 5.0), c_fill)
		var scan_w := 8.0 + (0.5 + 0.5 * sin(t * 4.8)) * 32.0
		draw_rect(Rect2(br_box.position.x + 3.0, br_box.end.y - 5.0, scan_w, 2.2), col_hi)
