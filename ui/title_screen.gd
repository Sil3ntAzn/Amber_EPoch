class_name TitleScreen
extends Node2D

## Overhauled HD-2D Volcanic Dusk Title Screen (res://ui/title_screen.gd).
##  - Full-bleed HD-2D dusk panorama of the volcanic Kindle Isles (title_kindle_isles_dusk.png)
##    with subtle drifting ember GPUParticles2D and FastNoiseLite volcano crater glow flicker.
##  - Centered carved-basalt & molten-amber AMBER EPOCH crest in the upper half with a gentle
##    ±3px sine-wave vertical idle float and refined metallic bevel glint sweep.
##  - Single centered carved-basalt (#1A1B20) & aged-bronze (#8C6239) riveted menu container
##    with CONTINUE (auto-disabled if no save exists), NEW GAME, EXTINCTION MODE, and SETTINGS.
##  - Crisp pixel typography (pokemon_bw2_bold/regular with antialiasing=0, subpixel_positioning=0).

signal start_prompt_confirmed
signal menu_opened
signal menu_closed
signal continue_selected(target_scene: String)
signal new_game_started(target_scene: String)
signal settings_opened
signal quit_requested

const VIEW_W: float = 384.0
const VIEW_H: float = 240.0
const LOGO_SHINE_SHADER_PATH: String = "res://ui/logo_shine.gdshader"
const DUSK_PANORAMA_PATH: String = "res://assets/ui/title_kindle_isles_dusk.png"
const EMPTY_ORB_ICON_PATH: String = "res://assets/ui/title_capture_orb_empty.png"
const CURSOR_TRIANGLE_ICON_PATH: String = "res://assets/ui/title_cursor_triangle.png"

const LOGO_POS_STAGE1: Vector2 = Vector2(192.0, 44.0)
const LOGO_SCALE_STAGE1: Vector2 = Vector2(1.0, 1.0)
const LOGO_POS_STAGE2: Vector2 = Vector2(192.0, 32.0)
const LOGO_SCALE_STAGE2: Vector2 = Vector2(0.88, 0.88)
const LOGO_FLOAT_AMPLITUDE_PX: float = 2.5
const VOLCANO_CRATER_POS: Vector2 = Vector2(192.2, 78.2)
const CLIFF_CRYSTAL_SPOTS: Array[Dictionary] = [
	{ "name": "CrystalGlow_MidLeft", "pos": Vector2(30.8, 150.4), "scale": Vector2(0.28, 0.30), "phase": 0.0, "base_alpha": 0.28 },
	{ "name": "CrystalGlow_BotLeft", "pos": Vector2(17.3, 202.9), "scale": Vector2(0.42, 0.46), "phase": 1.8, "base_alpha": 0.36 },
	{ "name": "CrystalGlow_BotRight", "pos": Vector2(370.6, 201.7), "scale": Vector2(0.42, 0.46), "phase": 3.4, "base_alpha": 0.36 },
]

# Carved-Basalt & Aged-Bronze Palette (matching MesozoicBasaltTheme.tres)
const COL_BASALT_BG: Color = Color("#1A1B20")
const COL_BASALT_DEEP: Color = Color("#111216")
const COL_BRONZE_BORDER: Color = Color("#8C6239")
const COL_AMBER_FOCUS: Color = Color("#F4A236")
const COL_AMBER_BRIGHT: Color = Color("#FFE28A")
const COL_EXTINCTION_EMBER: Color = Color("#E85A3C")
const COL_IVORY_TEXT: Color = Color("#F2EAD3")
const COL_MUTED_IVORY: Color = Color("#C2B89E")
const COL_DISABLED_TEXT: Color = Color("#6A6459")
const COL_MUTED_GOLD: Color = Color("#D8B064")

enum ScreenState { PRESS_START, MAIN_MENU, CONFIRM_OVERWRITE, MODE_SELECT, SAVE_SLOTS_OPEN, SETTINGS_OPEN, TRANSITIONING }

@export_group("Scene & Save Wiring")
@export var save_file_path: String = GameState.SAVE_PATH
@export_file("*.tscn") var new_game_scene_path: String = "res://ui/professor_intro.tscn"
@export_file("*.tscn") var default_continue_scene_path: String = "res://scenes/overworld/basalt_haven.tscn"
@export var perform_scene_change: bool = true
@export var allow_process_quit: bool = true
@export var start_in_main_menu: bool = false
@export var scroll_speed: float = 14.0
@export var pixel_font: Font

@export_group("Custom Pixel-Art Texture Overrides")
@export var logo_texture: Texture2D
@export var mascot_texture: Texture2D
@export var sky_backdrop_texture: Texture2D
@export var towers_backdrop_texture: Texture2D

var title_camera: Camera2D = null
var title_parallax: ParallaxBackground = null
var mascot_stage: _MascotHaloStage = null
var hd2d_stage: HD2DFrontendStage = null
var dusk_backdrop_layer: CanvasLayer = null
var _dusk_panorama_rect: TextureRect = null
var _volcano_glow_sprite: Sprite2D = null
var _volcano_halo_sprite: Sprite2D = null
var _ember_gpu: GPUParticles2D = null
var _caldera_ember_gpu: GPUParticles2D = null
var _crystal_glow_sprites: Array[Sprite2D] = []
var _cursor_glow_sprite: TextureRect = null
var title_ui: CanvasLayer = null

var _logo_anchor: Control = null
var _logo_crest_plate: TextureRect = null
var _logo_bronze_left: TextureRect = null
var _logo_bronze_right: TextureRect = null
var _logo_rect: TextureRect = null
var _logo_subtitle: Label = null
var _logo_dedication: Label = null
var _logo_shader_mat: ShaderMaterial = null
var _press_start_pill: PanelContainer = null
var _press_start_label: Label = null
var _bottom_prompt_scrim: TextureRect = null
var _left_vignette: TextureRect = null
var _menu_overlay: Control = null
var _menu_panel_holder: Control = null
var _menu_card: PanelContainer = null
var _menu_rule_bar: TextureRect = null
var _menu_footer_pill: PanelContainer = null
var _menu_footer_label: Label = null
var _focus_cursor: TextureRect = null
var _title_pixel_font: Font = null
var _body_pixel_font: Font = null
var _menu_active_grad_tex: ImageTexture = null
var _menu_pressed_grad_tex: ImageTexture = null
var _menu_extinction_grad_tex: ImageTexture = null
var _empty_orb_tex: Texture2D = null

var _continue_card: PanelContainer = null
var _continue_btn: Button = null
var _new_game_btn: Button = null
var _extinction_btn: Button = null
var _settings_btn: Button = null
var _quit_btn: Button = null # Legacy hidden compat reference
var _menu_buttons: Array[Button] = []

var _overwrite_dialog: PanelContainer = null
var _overwrite_sub_lbl: Label = null
var _overwrite_confirm_btn: Button = null
var _overwrite_cancel_btn: Button = null
var _entry_flash: ColorRect = null
var _sovereign_banner: PanelContainer = null
var _has_prime_sovereign_star: bool = false
var _has_fusion_helix_aura: bool = false
var _active_settings: OptionsMenu = null
var _active_mode_menu: NewGameMenu = null
var _active_save_slots_modal: SaveSlotsModal = null
var _selected_slot: int = 0
var _pending_ng_plus_payload: Dictionary = {}
var _pending_delete_save_on_new_game: bool = false
var _pending_extinction_mode: bool = false

var _state: ScreenState = ScreenState.PRESS_START
var _elapsed: float = 0.0
var _shake_strength: float = 0.0
var _base_cam_pos: Vector2 = Vector2(192.0, 120.0)
var _logo_base_pos: Vector2 = LOGO_POS_STAGE1
var _transition_tween: Tween = null
var _preview_tween: Tween = null
var _flash_tween: Tween = null
var _suppress_cursor_sfx: bool = false
var _save_preview_desired: bool = false
var _volcano_noise: FastNoiseLite = FastNoiseLite.new()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_volcano_noise.seed = 7331
	_volcano_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_volcano_noise.frequency = 0.12
	_init_selected_slot_from_saves()
	_ensure_structure()
	refresh_diorama_from_save()
	if AudioManager != null:
		AudioManager.enter_scenario("TITLE_SCREEN", 0.35)
	if start_in_main_menu:
		_entry_flash.color.a = 0.0
		_logo_base_pos = LOGO_POS_STAGE2
		_logo_anchor.position = LOGO_POS_STAGE2
		_logo_anchor.scale = LOGO_SCALE_STAGE2
		_logo_anchor.modulate.a = 1.0
		if is_instance_valid(hd2d_stage):
			hd2d_stage.set_menu_stage_active(true, true)
		confirm_press_start(true)
	else:
		_play_entry_sequence()


func _exit_tree() -> void:
	if _transition_tween != null and _transition_tween.is_valid():
		_transition_tween.kill()
	_transition_tween = null
	if _preview_tween != null and _preview_tween.is_valid():
		_preview_tween.kill()
	_preview_tween = null
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = null


func _ensure_structure() -> void:
	# 0. Resolve crisp Pokémon BW2 pixel fonts (antialiasing=0, hinting=0, subpixel_positioning=0)
	_title_pixel_font = _build_clean_bold_pixel_font()
	_body_pixel_font = _build_clean_body_pixel_font()
	if pixel_font == null:
		pixel_font = _body_pixel_font
	if _empty_orb_tex == null and ResourceLoader.exists(EMPTY_ORB_ICON_PATH):
		_empty_orb_tex = ResourceLoader.load(EMPTY_ORB_ICON_PATH) as Texture2D

	# 1. Camera2D for subtle entry feel
	title_camera = get_node_or_null("TitleCamera") as Camera2D
	if title_camera == null:
		title_camera = Camera2D.new()
		title_camera.name = "TitleCamera"
		add_child(title_camera)
	title_camera.position = _base_cam_pos
	title_camera.enabled = true
	title_camera.make_current()

	# 2. Legacy 2D parallax & mascot stage kept valid (hidden) for QA compatibility
	title_parallax = get_node_or_null("TitleParallax") as ParallaxBackground
	if title_parallax == null:
		title_parallax = ParallaxBackground.new()
		title_parallax.name = "TitleParallax"
		add_child(title_parallax)
	title_parallax.layer = -10
	title_parallax.visible = false

	var existing_stage := get_node_or_null("MascotStage")
	if existing_stage is _MascotHaloStage:
		mascot_stage = existing_stage as _MascotHaloStage
	else:
		if existing_stage != null:
			existing_stage.queue_free()
		mascot_stage = _MascotHaloStage.new()
		mascot_stage.name = "MascotStage"
		add_child(mascot_stage)
	mascot_stage.position = Vector2(VIEW_W * 0.5, 152.0)
	mascot_stage.visible = false

	# 3. Mounted 3D HD-2D stage kept synchronized behind the dusk panorama for QA compatibility
	if not is_instance_valid(hd2d_stage):
		hd2d_stage = HD2DFrontendStage.new()
		hd2d_stage.name = "HD2DTitleStage"
		add_child(hd2d_stage)
		hd2d_stage.setup_stage("title")

	# 4. Keep legacy DuskBackdropLayer instantiated for QA compat, but HIDDEN so the live 3D HD-2D stage shines full-bleed!
	_build_dusk_volcanic_backdrop()
	if is_instance_valid(dusk_backdrop_layer):
		dusk_backdrop_layer.visible = false
	if is_instance_valid(_ember_gpu):
		_ember_gpu.emitting = false
	if is_instance_valid(_caldera_ember_gpu):
		_caldera_ember_gpu.emitting = false

	# 5. Title & Main Menu UI CanvasLayer
	title_ui = get_node_or_null("TitleUI") as CanvasLayer
	if title_ui == null:
		title_ui = CanvasLayer.new()
		title_ui.name = "TitleUI"
		add_child(title_ui)
	title_ui.layer = 10

	var ui_root := title_ui.get_node_or_null("UIRoot") as Control
	if ui_root == null:
		ui_root = Control.new()
		ui_root.name = "UIRoot"
		ui_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		title_ui.add_child(ui_root)
	ui_root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	ui_root.position = Vector2.ZERO
	ui_root.size = Vector2(VIEW_W, VIEW_H)
	MesozoicUIStyle.apply_theme(ui_root)

	_build_left_vignette(ui_root)
	_build_logo_block(ui_root)
	_build_press_start_prompt(ui_root)
	_build_sovereign_compat_node(ui_root)
	_build_main_menu_overlay(ui_root)
	_sync_postgame_title_decor()
	_build_overwrite_confirm_dialog(ui_root)

	# 6. Entry White Flash Overlay
	_entry_flash = ui_root.get_node_or_null("EntryFlashRect") as ColorRect
	if _entry_flash == null:
		_entry_flash = ColorRect.new()
		_entry_flash.name = "EntryFlashRect"
		ui_root.add_child(_entry_flash)
	_entry_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_entry_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_entry_flash.z_index = 50
	_entry_flash.color = Color(1.0, 1.0, 1.0, 1.0 if GameState.title_entry_white_flash else 0.0)


func _build_dusk_volcanic_backdrop() -> void:
	dusk_backdrop_layer = get_node_or_null("DuskBackdropLayer") as CanvasLayer
	if dusk_backdrop_layer == null:
		dusk_backdrop_layer = CanvasLayer.new()
		dusk_backdrop_layer.name = "DuskBackdropLayer"
		add_child(dusk_backdrop_layer)
	dusk_backdrop_layer.layer = 5

	_dusk_panorama_rect = dusk_backdrop_layer.get_node_or_null("DuskPanorama") as TextureRect
	if _dusk_panorama_rect == null:
		_dusk_panorama_rect = TextureRect.new()
		_dusk_panorama_rect.name = "DuskPanorama"
		dusk_backdrop_layer.add_child(_dusk_panorama_rect)
	_dusk_panorama_rect.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_dusk_panorama_rect.position = Vector2.ZERO
	_dusk_panorama_rect.size = Vector2(VIEW_W, VIEW_H)
	_dusk_panorama_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dusk_panorama_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dusk_panorama_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_dusk_panorama_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dusk_panorama_rect.z_index = 0

	var bg_tex: Texture2D = sky_backdrop_texture
	if bg_tex == null and ResourceLoader.exists(DUSK_PANORAMA_PATH):
		bg_tex = ResourceLoader.load(DUSK_PANORAMA_PATH) as Texture2D
	if bg_tex == null and FileAccess.file_exists(DUSK_PANORAMA_PATH):
		var im := Image.load_from_file(ProjectSettings.globalize_path(DUSK_PANORAMA_PATH))
		if im != null and not im.is_empty():
			bg_tex = ImageTexture.create_from_image(im)
	_dusk_panorama_rect.texture = bg_tex if bg_tex != null else _build_fallback_dusk_tex()

	# Additive flickering volcano crater glow + warm caldera atmosphere bloom
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var glow_tex := _build_volcano_glow_tex()

	_volcano_halo_sprite = dusk_backdrop_layer.get_node_or_null("VolcanoHaloGlow") as Sprite2D
	if _volcano_halo_sprite == null:
		_volcano_halo_sprite = Sprite2D.new()
		_volcano_halo_sprite.name = "VolcanoHaloGlow"
		dusk_backdrop_layer.add_child(_volcano_halo_sprite)
	_volcano_halo_sprite.texture = glow_tex
	_volcano_halo_sprite.material = add_mat
	_volcano_halo_sprite.position = VOLCANO_CRATER_POS + Vector2(0.0, 6.0)
	_volcano_halo_sprite.scale = Vector2(1.45, 0.92)
	_volcano_halo_sprite.modulate = Color(1.0, 0.48, 0.14, 0.28)
	_volcano_halo_sprite.z_index = 2

	_volcano_glow_sprite = dusk_backdrop_layer.get_node_or_null("VolcanoCraterGlow") as Sprite2D
	if _volcano_glow_sprite == null:
		_volcano_glow_sprite = Sprite2D.new()
		_volcano_glow_sprite.name = "VolcanoCraterGlow"
		dusk_backdrop_layer.add_child(_volcano_glow_sprite)
	_volcano_glow_sprite.texture = glow_tex
	_volcano_glow_sprite.material = add_mat
	_volcano_glow_sprite.position = VOLCANO_CRATER_POS
	_volcano_glow_sprite.scale = Vector2(0.56, 0.42)
	_volcano_glow_sprite.modulate = Color(1.0, 0.72, 0.24, 0.46)
	_volcano_glow_sprite.z_index = 3

	# Subtle Drifting Ember GPUParticles2D across the dusk panorama
	_ember_gpu = dusk_backdrop_layer.get_node_or_null("EmberGPUParticles") as GPUParticles2D
	if _ember_gpu == null:
		_ember_gpu = GPUParticles2D.new()
		_ember_gpu.name = "EmberGPUParticles"
		dusk_backdrop_layer.add_child(_ember_gpu)
	_ember_gpu.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ember_gpu.material = add_mat
	_ember_gpu.z_index = 4
	_ember_gpu.position = Vector2(VIEW_W * 0.5, VIEW_H - 6.0)
	_ember_gpu.amount = 34
	_ember_gpu.lifetime = 5.4
	_ember_gpu.preprocess = 2.6
	_ember_gpu.visibility_rect = Rect2(-220.0, -240.0, 440.0, 280.0)
	_ember_gpu.texture = _build_ember_spark_tex()

	var em_mat := ParticleProcessMaterial.new()
	em_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	em_mat.emission_box_extents = Vector3(186.0, 24.0, 0.0)
	em_mat.direction = Vector3(0.18, -1.0, 0.0)
	em_mat.spread = 22.0
	em_mat.initial_velocity_min = 14.0
	em_mat.initial_velocity_max = 32.0
	em_mat.gravity = Vector3(4.0, -5.0, 0.0)
	em_mat.turbulence_enabled = true
	em_mat.turbulence_noise_strength = 4.0
	em_mat.turbulence_noise_scale = 2.2
	em_mat.scale_min = 0.55
	em_mat.scale_max = 1.25
	var em_grad := Gradient.new()
	em_grad.offsets = PackedFloat32Array([0.0, 0.22, 0.72, 1.0])
	em_grad.colors = PackedColorArray([
		Color(1.0, 0.92, 0.58, 0.0),
		Color(1.0, 0.78, 0.30, 0.92),
		Color(0.98, 0.44, 0.14, 0.76),
		Color(0.85, 0.22, 0.06, 0.0),
	])
	var em_gtex := GradientTexture1D.new()
	em_gtex.gradient = em_grad
	em_mat.color_ramp = em_gtex
	_ember_gpu.process_material = em_mat
	_ember_gpu.emitting = true
	_ember_gpu.restart()

	# Slow-drifting pixel ember plume rising gently straight from the volcano caldera!
	_caldera_ember_gpu = dusk_backdrop_layer.get_node_or_null("CalderaEmberParticles") as GPUParticles2D
	if _caldera_ember_gpu == null:
		_caldera_ember_gpu = GPUParticles2D.new()
		_caldera_ember_gpu.name = "CalderaEmberParticles"
		dusk_backdrop_layer.add_child(_caldera_ember_gpu)
	_caldera_ember_gpu.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_caldera_ember_gpu.material = add_mat
	_caldera_ember_gpu.z_index = 4
	_caldera_ember_gpu.position = VOLCANO_CRATER_POS + Vector2(0.0, -3.0)
	_caldera_ember_gpu.amount = 22
	_caldera_ember_gpu.lifetime = 5.6
	_caldera_ember_gpu.preprocess = 3.8
	_caldera_ember_gpu.visibility_rect = Rect2(-140.0, -120.0, 280.0, 150.0)
	_caldera_ember_gpu.texture = _build_caldera_ember_dot_tex()

	var cal_mat := ParticleProcessMaterial.new()
	cal_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	cal_mat.emission_box_extents = Vector3(18.0, 4.0, 0.0)
	cal_mat.direction = Vector3(0.18, -1.0, 0.0)
	cal_mat.spread = 46.0
	cal_mat.initial_velocity_min = 10.0
	cal_mat.initial_velocity_max = 22.0
	cal_mat.gravity = Vector3(3.2, -2.4, 0.0)
	cal_mat.turbulence_enabled = true
	cal_mat.turbulence_noise_strength = 4.2
	cal_mat.turbulence_noise_scale = 2.4
	cal_mat.scale_min = 0.55
	cal_mat.scale_max = 1.0
	var cal_grad := Gradient.new()
	cal_grad.offsets = PackedFloat32Array([0.0, 0.16, 0.72, 1.0])
	cal_grad.colors = PackedColorArray([
		Color(1.0, 0.94, 0.68, 0.0),
		Color(1.0, 0.82, 0.36, 0.92),
		Color(0.98, 0.46, 0.14, 0.74),
		Color(0.86, 0.22, 0.06, 0.0),
	])
	var cal_gtex := GradientTexture1D.new()
	cal_gtex.gradient = cal_grad
	cal_mat.color_ramp = cal_gtex
	_caldera_ember_gpu.process_material = cal_mat
	_caldera_ember_gpu.emitting = true
	_caldera_ember_gpu.restart()

	# Soft low-frequency emissive pulse glows anchored directly over the foreground cliffside amber crystals
	_crystal_glow_sprites.clear()
	for spec in CLIFF_CRYSTAL_SPOTS:
		var cname := str(spec["name"])
		var cspr := dusk_backdrop_layer.get_node_or_null(cname) as Sprite2D
		if cspr == null:
			cspr = Sprite2D.new()
			cspr.name = cname
			dusk_backdrop_layer.add_child(cspr)
		cspr.texture = glow_tex
		cspr.material = add_mat
		cspr.position = spec["pos"] as Vector2
		cspr.scale = spec["scale"] as Vector2
		cspr.modulate = Color(1.0, 0.70, 0.24, float(spec["base_alpha"]))
		cspr.z_index = 4
		cspr.set_meta("crystal_phase", float(spec["phase"]))
		cspr.set_meta("crystal_base_alpha", float(spec["base_alpha"]))
		cspr.set_meta("crystal_base_scale", spec["scale"] as Vector2)
		_crystal_glow_sprites.append(cspr)


func _build_left_vignette(parent: Control) -> void:
	## Subtle radial edge dusk vignette to frame the centered basalt menu panel without muting the volcano.
	_left_vignette = parent.get_node_or_null("LeftObsidianVignette") as TextureRect
	if _left_vignette == null:
		_left_vignette = TextureRect.new()
		_left_vignette.name = "LeftObsidianVignette"
		parent.add_child(_left_vignette)
	_left_vignette.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_left_vignette.position = Vector2.ZERO
	_left_vignette.size = Vector2(VIEW_W, VIEW_H)
	_left_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_left_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_left_vignette.z_index = 5

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([
		Color(0.03, 0.03, 0.05, 0.0),
		Color(0.03, 0.03, 0.05, 0.14),
		Color(0.02, 0.02, 0.04, 0.52),
	])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.width = 128
	gtex.height = 80
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.45)
	gtex.fill_to = Vector2(0.5, 0.0)
	_left_vignette.texture = gtex
	_left_vignette.visible = false
	_left_vignette.modulate.a = 0.0


func _build_logo_block(parent: Control) -> void:
	_logo_anchor = parent.get_node_or_null("LogoAnchor") as Control
	if _logo_anchor == null:
		_logo_anchor = Control.new()
		_logo_anchor.name = "LogoAnchor"
		parent.add_child(_logo_anchor)
	_logo_base_pos = LOGO_POS_STAGE1
	_logo_anchor.position = _logo_base_pos
	_logo_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo_anchor.z_index = 12

	# Subtle carved-basalt & molten-amber radial aura behind the centered AMBER EPOCH crest
	_logo_crest_plate = _logo_anchor.get_node_or_null("LogoCrestAura") as TextureRect
	if _logo_crest_plate == null:
		_logo_crest_plate = TextureRect.new()
		_logo_crest_plate.name = "LogoCrestAura"
		_logo_anchor.add_child(_logo_crest_plate)
	_logo_crest_plate.texture = _build_logo_crest_aura_tex()
	_logo_crest_plate.size = Vector2(276.0, 74.0)
	_logo_crest_plate.position = -_logo_crest_plate.size * 0.5
	_logo_crest_plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo_crest_plate.stretch_mode = TextureRect.STRETCH_SCALE
	_logo_crest_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_logo_rect = _logo_anchor.get_node_or_null("LogoSprite") as TextureRect
	if _logo_rect == null:
		_logo_rect = TextureRect.new()
		_logo_rect.name = "LogoSprite"
		_logo_anchor.add_child(_logo_rect)
	_logo_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var default_logo := logo_texture
	if default_logo == null and ResourceLoader.exists("res://assets/ui/logo_amber_epoch.png"):
		default_logo = ResourceLoader.load("res://assets/ui/logo_amber_epoch.png") as Texture2D
	_logo_rect.texture = default_logo if default_logo != null else _generate_procedural_logo_texture()
	_logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var logo_sz := Vector2(248.0, 68.0)
	_logo_rect.size = logo_sz
	_logo_rect.position = -logo_sz * 0.5
	_logo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Refined diagonal metallic bevel glint across the AMBER EPOCH crest
	var shine_shader := load(LOGO_SHINE_SHADER_PATH) as Shader
	if shine_shader != null:
		_logo_shader_mat = ShaderMaterial.new()
		_logo_shader_mat.shader = shine_shader
		_logo_shader_mat.set_shader_parameter("sweep_period", 4.2)
		_logo_shader_mat.set_shader_parameter("sweep_duration", 0.78)
		_logo_shader_mat.set_shader_parameter("band_width", 0.058)
		_logo_shader_mat.set_shader_parameter("shine_strength", 0.40)
		_logo_shader_mat.set_shader_parameter("shine_color", Color(1.0, 0.965, 0.839, 1.0))
		_logo_shader_mat.set_shader_parameter("metallic_rim", 0.10)
		_logo_rect.material = _logo_shader_mat

	# Crisp pixel-art carved-bronze flanking accents framing the beveled AMBER EPOCH crest
	var wing_tex := _build_bronze_flank_wing_tex()
	_logo_bronze_left = _logo_anchor.get_node_or_null("LogoBronzeWingLeft") as TextureRect
	if _logo_bronze_left == null:
		_logo_bronze_left = TextureRect.new()
		_logo_bronze_left.name = "LogoBronzeWingLeft"
		_logo_anchor.add_child(_logo_bronze_left)
	_logo_bronze_left.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_logo_bronze_left.texture = wing_tex
	_logo_bronze_left.size = Vector2(28.0, 20.0)
	_logo_bronze_left.position = Vector2(-146.0, -10.0)
	_logo_bronze_left.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo_bronze_left.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo_bronze_left.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_logo_bronze_right = _logo_anchor.get_node_or_null("LogoBronzeWingRight") as TextureRect
	if _logo_bronze_right == null:
		_logo_bronze_right = TextureRect.new()
		_logo_bronze_right.name = "LogoBronzeWingRight"
		_logo_anchor.add_child(_logo_bronze_right)
	_logo_bronze_right.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_logo_bronze_right.texture = wing_tex
	_logo_bronze_right.flip_h = true
	_logo_bronze_right.size = Vector2(28.0, 20.0)
	_logo_bronze_right.position = Vector2(118.0, -10.0)
	_logo_bronze_right.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo_bronze_right.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo_bronze_right.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Crisp pixel-font molten-gold subtitle directly beneath the crest
	_logo_subtitle = _logo_anchor.get_node_or_null("LogoSubtitle") as Label
	if _logo_subtitle == null:
		_logo_subtitle = Label.new()
		_logo_subtitle.name = "LogoSubtitle"
		_logo_anchor.add_child(_logo_subtitle)
	_logo_subtitle.text = "T H E   K I N D L E   I S L E S"
	_logo_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_logo_subtitle.position = Vector2(-152.0, 23.0)
	_logo_subtitle.size = Vector2(304.0, 14.0)
	_logo_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(_logo_subtitle, 6, Color("#F6CF82"), Color(0.04, 0.03, 0.06, 0.96), 2, true)
	_logo_subtitle.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.04, 0.88))
	_logo_subtitle.add_theme_constant_override("shadow_offset_x", 0)
	_logo_subtitle.add_theme_constant_override("shadow_offset_y", 1)

	# Warm ivory dedication line centered cleanly beneath the subtitle
	_logo_dedication = parent.get_node_or_null("LogoDedication") as Label
	if _logo_dedication == null:
		_logo_dedication = Label.new()
		_logo_dedication.name = "LogoDedication"
		parent.add_child(_logo_dedication)
	_logo_dedication.text = 'Dedicated to Mary who said "I love herms"'
	_logo_dedication.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_logo_dedication.position = Vector2(16.0, 226.0)
	_logo_dedication.z_index = 5
	_logo_dedication.size = Vector2(352.0, 14.0)
	_logo_dedication.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo_dedication.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_style_label(_logo_dedication, 6, Color("#FFF4DC"), Color(0.04, 0.03, 0.06, 0.96), 2, true)
	_logo_dedication.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.04, 0.88))
	_logo_dedication.add_theme_constant_override("shadow_offset_x", 0)
	_logo_dedication.add_theme_constant_override("shadow_offset_y", 1)


func _build_press_start_prompt(parent: Control) -> void:
	_bottom_prompt_scrim = parent.get_node_or_null("BottomPromptScrim") as TextureRect
	if _bottom_prompt_scrim == null:
		_bottom_prompt_scrim = TextureRect.new()
		_bottom_prompt_scrim.name = "BottomPromptScrim"
		parent.add_child(_bottom_prompt_scrim)
	_bottom_prompt_scrim.position = Vector2(0.0, VIEW_H - 42.0)
	_bottom_prompt_scrim.size = Vector2(VIEW_W, 42.0)
	_bottom_prompt_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_prompt_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bottom_prompt_scrim.stretch_mode = TextureRect.STRETCH_SCALE
	_bottom_prompt_scrim.z_index = 4
	var bgrad := Gradient.new()
	bgrad.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
	bgrad.colors = PackedColorArray([
		Color(0.025, 0.030, 0.048, 0.0),
		Color(0.025, 0.030, 0.048, 0.50),
		Color(0.025, 0.030, 0.048, 0.78),
	])
	var btex := GradientTexture2D.new()
	btex.gradient = bgrad
	btex.width = 8
	btex.height = 64
	btex.fill = GradientTexture2D.FILL_LINEAR
	btex.fill_from = Vector2(0.5, 0.0)
	btex.fill_to = Vector2(0.5, 1.0)
	_bottom_prompt_scrim.texture = btex

	_press_start_pill = parent.get_node_or_null("PressStartPill") as PanelContainer
	if _press_start_pill == null:
		_press_start_pill = PanelContainer.new()
		_press_start_pill.name = "PressStartPill"
		parent.add_child(_press_start_pill)
	_press_start_pill.position = Vector2(120.0, 202.0)
	_press_start_pill.size = Vector2(144.0, 22.0)
	_press_start_pill.z_index = 14
	_press_start_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_press_start_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Ornate carved-basalt & aged-bronze beveled 9-slice paleo-tech plaque (real PNG StyleBoxTexture!)
	_press_start_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 16.0, 4.0, 16.0, 4.0))

	_press_start_label = _press_start_pill.get_node_or_null("PressStartLabel") as Label
	if _press_start_label == null:
		_press_start_label = Label.new()
		_press_start_label.name = "PressStartLabel"
		_press_start_pill.add_child(_press_start_label)
	_press_start_label.text = "PRESS ANY KEY"
	_press_start_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_press_start_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_press_start_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(_press_start_label, 8, Color(1.0, 0.965, 0.855, 1.0), Color(0.03, 0.025, 0.045, 0.98), 2, true)
	_press_start_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.015, 0.03, 0.92))
	_press_start_label.add_theme_constant_override("shadow_offset_x", 0)
	_press_start_label.add_theme_constant_override("shadow_offset_y", 1)


func _build_sovereign_compat_node(parent: Control) -> void:
	_sovereign_banner = parent.get_node_or_null("PrimeSovereignBadge") as PanelContainer
	if _sovereign_banner == null:
		_sovereign_banner = PanelContainer.new()
		_sovereign_banner.name = "PrimeSovereignBadge"
		parent.add_child(_sovereign_banner)
	_sovereign_banner.visible = false


func _build_main_menu_overlay(parent: Control) -> void:
	_menu_overlay = parent.get_node_or_null("MainMenuOverlay") as Control
	if _menu_overlay == null:
		_menu_overlay = Control.new()
		_menu_overlay.name = "MainMenuOverlay"
		parent.add_child(_menu_overlay)
	_menu_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_overlay.visible = false
	_menu_overlay.modulate.a = 0.0
	_menu_overlay.z_index = 10

	_menu_panel_holder = Control.new()
	_menu_panel_holder.name = "CenteredMenuHolder"
	_menu_panel_holder.position = Vector2.ZERO
	_menu_panel_holder.size = Vector2(VIEW_W, VIEW_H)
	_menu_panel_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_overlay.add_child(_menu_panel_holder)

	# Thick Carved Aged-Bronze & Dark-Basalt 9-Slice Outer Frame (frame_bronze_outer.png — zero StyleBoxFlat!)
	# Repositions smoothly: left column alongside prominent B2W2 Save Card when a save exists, or centered when no save!
	_menu_card = PanelContainer.new()
	_menu_card.name = "TitleMenuPanel"
	_menu_card.position = Vector2(6.0, 114.0)
	_menu_card.custom_minimum_size = Vector2(138.0, 100.0)
	_menu_card.size = Vector2(138.0, 100.0)
	_menu_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_menu_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 10.0, 10.0, 10.0))
	_menu_panel_holder.add_child(_menu_card)

	var card_vb := VBoxContainer.new()
	card_vb.name = "CommandButtons"
	card_vb.add_theme_constant_override("separation", 3)
	_menu_card.add_child(card_vb)

	_continue_btn = _make_riveted_menu_button("CONTINUE", false)
	_continue_btn.pressed.connect(_on_continue_pressed)
	card_vb.add_child(_continue_btn)

	_new_game_btn = _make_riveted_menu_button("NEW GAME", false)
	_new_game_btn.pressed.connect(_on_new_game_pressed)
	card_vb.add_child(_new_game_btn)

	_extinction_btn = _make_riveted_menu_button("EXTINCTION MODE", true)
	_extinction_btn.pressed.connect(_on_extinction_mode_pressed)
	card_vb.add_child(_extinction_btn)

	_settings_btn = _make_riveted_menu_button("SETTINGS", false)
	_settings_btn.pressed.connect(_on_settings_pressed)
	card_vb.add_child(_settings_btn)

	# Hidden compatibility reference so legacy code referencing _quit_btn never nulls
	_quit_btn = Button.new()
	_quit_btn.name = "Btn_QUIT_Compat"
	_quit_btn.text = "QUIT"
	_quit_btn.visible = false
	_quit_btn.pressed.connect(_on_quit_pressed)
	_menu_panel_holder.add_child(_quit_btn)

	_menu_buttons = [_continue_btn, _new_game_btn, _extinction_btn, _settings_btn]
	for btn in _menu_buttons:
		btn.focus_entered.connect(_on_menu_button_focused.bind(btn))
		btn.mouse_entered.connect(_on_menu_button_hovered.bind(btn))

	# Prominent Carved Aged-Bronze & Dark-Basalt B2W2 Continue Save Card (frame_bronze_outer.png!)
	_continue_card = PanelContainer.new()
	_continue_card.name = "ContinueCard"
	_continue_card.position = Vector2(147.0, 114.0)
	_continue_card.custom_minimum_size = Vector2(231.0, 100.0)
	_continue_card.size = Vector2(231.0, 100.0)
	_continue_card.visible = false
	_continue_card.modulate.a = 0.0
	_continue_card.mouse_filter = Control.MOUSE_FILTER_PASS
	_continue_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_continue_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 10.0, 10.0, 10.0))
	_menu_panel_holder.add_child(_continue_card)

	# Soft additive amber glow halo behind the bobbing active selection cursor
	_cursor_glow_sprite = TextureRect.new()
	_cursor_glow_sprite.name = "MenuCursorGlow"
	_cursor_glow_sprite.texture = _build_volcano_glow_tex()
	var cglow_mat := CanvasItemMaterial.new()
	cglow_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_cursor_glow_sprite.material = cglow_mat
	_cursor_glow_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cursor_glow_sprite.stretch_mode = TextureRect.STRETCH_SCALE
	_cursor_glow_sprite.size = Vector2(18.0, 18.0)
	_cursor_glow_sprite.modulate = Color(1.0, 0.78, 0.28, 0.42)
	_cursor_glow_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor_glow_sprite.z_index = 24
	_cursor_glow_sprite.visible = false
	_menu_panel_holder.add_child(_cursor_glow_sprite)

	# Crisp pixel-art glowing ▸ pointer nestled inside a carved amber bracket!
	_focus_cursor = TextureRect.new()
	_focus_cursor.name = "MenuCursorArrow"
	_focus_cursor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_focus_cursor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_focus_cursor.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_focus_cursor.size = Vector2(11.0, 11.0)
	_focus_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_focus_cursor.z_index = 25
	_focus_cursor.texture = _build_bracketed_amber_cursor_tex()
	_menu_panel_holder.add_child(_focus_cursor)

	# Compact beveled dark-basalt bottom control strip with inset notched corners & bronze rivets
	var foot_cc := CenterContainer.new()
	foot_cc.position = Vector2(0.0, 217.0)
	foot_cc.size = Vector2(VIEW_W, 20.0)
	foot_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_panel_holder.add_child(foot_cc)

	_menu_footer_pill = PanelContainer.new()
	_menu_footer_pill.name = "MenuFooterBackdrop"
	_menu_footer_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_footer_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_menu_footer_pill.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 11.0, 3.0, 11.0, 3.0)
	)
	foot_cc.add_child(_menu_footer_pill)

	_menu_footer_label = Label.new()
	_menu_footer_label.name = "MenuFooterHint"
	_menu_footer_label.text = "[W/S] MENU · [A/D] SLOT · [F] SLOTS/NG+ · [E] OK · [ESC] VISTA" if not _is_custom_test_save_path() else "[W/S] SELECT · [ENTER/E] CONFIRM · [ESC] VISTA"
	_menu_footer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(_menu_footer_label, 5 if not _is_custom_test_save_path() else 6, COL_IVORY_TEXT, Color(0.02, 0.02, 0.04, 0.96), 1, false)
	_menu_footer_pill.add_child(_menu_footer_label)


func _build_overwrite_confirm_dialog(parent: Control) -> void:
	_overwrite_dialog = PanelContainer.new()
	_overwrite_dialog.name = "OverwriteConfirmPopup"
	_overwrite_dialog.visible = false
	_overwrite_dialog.z_index = 35
	_overwrite_dialog.position = Vector2(82.0, 80.0)
	_overwrite_dialog.size = Vector2(220.0, 84.0)
	_overwrite_dialog.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 12.0, 10.0, 12.0, 10.0))
	parent.add_child(_overwrite_dialog)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_overwrite_dialog.add_child(vbox)

	var warn_lbl := Label.new()
	warn_lbl.text = "BEGIN A NEW JOURNEY?"
	warn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(warn_lbl, 8, COL_AMBER_FOCUS, Color(0.04, 0.04, 0.06, 0.95), 2, true)
	vbox.add_child(warn_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "Existing save progress and Paleodex data will be overwritten."
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(sub_lbl, 6, COL_MUTED_IVORY, Color(0.03, 0.03, 0.05, 0.90), 1, false)
	vbox.add_child(sub_lbl)
	_overwrite_sub_lbl = sub_lbl

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	vbox.add_child(btn_row)

	_overwrite_confirm_btn = _make_dialog_button("OVERWRITE", true)
	_overwrite_confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overwrite_confirm_btn.pressed.connect(_confirm_overwrite_new_game)
	btn_row.add_child(_overwrite_confirm_btn)

	_overwrite_cancel_btn = _make_dialog_button("CANCEL", false)
	_overwrite_cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overwrite_cancel_btn.pressed.connect(_cancel_overwrite_dialog)
	btn_row.add_child(_overwrite_cancel_btn)


func _play_entry_sequence() -> void:
	_logo_base_pos = LOGO_POS_STAGE1
	_logo_anchor.position = _logo_base_pos + Vector2(0.0, -8.0)
	_logo_anchor.scale = Vector2(1.12, 1.12)
	_logo_anchor.modulate.a = 0.0
	if is_instance_valid(_press_start_pill):
		_press_start_pill.visible = true
		_press_start_pill.modulate = Color(1.0, 1.0, 1.0, 0.0)
	if is_instance_valid(_press_start_label):
		_press_start_label.visible = true
		_press_start_label.modulate = Color(1.0, 1.0, 1.0, 1.0)

	if _transition_tween != null and _transition_tween.is_valid():
		_transition_tween.kill()
	_transition_tween = create_tween()

	if GameState.title_entry_white_flash:
		GameState.title_entry_white_flash = false
		_entry_flash.color = Color(1.0, 0.95, 0.80, 1.0)
		_transition_tween.tween_property(_entry_flash, "color:a", 0.0, 0.48).set_trans(Tween.TRANS_SINE)

	_transition_tween.parallel().tween_property(_logo_anchor, "modulate:a", 1.0, 0.42).set_trans(Tween.TRANS_SINE)
	_transition_tween.parallel().tween_property(_logo_anchor, "position", LOGO_POS_STAGE1, 0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_transition_tween.parallel().tween_property(_logo_anchor, "scale", LOGO_SCALE_STAGE1, 0.52).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_instance_valid(_press_start_pill):
		_transition_tween.tween_property(_press_start_pill, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_SINE)


func _is_custom_test_save_path() -> bool:
	return save_file_path != GameState.SAVE_PATH and GameState._slot_index_from_path(save_file_path) < 0


func _get_active_slot_path() -> String:
	if _is_custom_test_save_path():
		return save_file_path
	return GameState.get_save_slot_path(_selected_slot)


func _init_selected_slot_from_saves() -> void:
	if _is_custom_test_save_path():
		return
	var explicit_idx := GameState._slot_index_from_path(save_file_path)
	if explicit_idx > 0 and GameState.has_save_file(GameState.get_save_slot_path(explicit_idx)):
		_selected_slot = explicit_idx
		return
	_selected_slot = clampi(GameState.active_save_slot, 0, GameState.SAVE_SLOT_COUNT - 1)
	if not GameState.has_save_file(GameState.get_save_slot_path(_selected_slot)):
		for i in range(GameState.SAVE_SLOT_COUNT):
			if GameState.has_save_file(GameState.get_save_slot_path(i)):
				_selected_slot = i
				break
	save_file_path = GameState.get_save_slot_path(_selected_slot)


func select_save_slot(slot_idx: int) -> void:
	if _is_custom_test_save_path():
		return
	var next_idx := clampi(slot_idx, 0, GameState.SAVE_SLOT_COUNT - 1)
	var changed := (next_idx != _selected_slot)
	_selected_slot = next_idx
	save_file_path = GameState.get_save_slot_path(_selected_slot)
	if changed and AudioManager != null:
		AudioManager.play_sfx("menu_move", 0.02, -3.5, "SFX_UI")
	_refresh_continue_card()
	if _state == ScreenState.MAIN_MENU:
		_suppress_cursor_sfx = true
		if not _continue_btn.disabled:
			_continue_btn.grab_focus()
		elif is_instance_valid(_new_game_btn):
			_new_game_btn.grab_focus()
		_suppress_cursor_sfx = false
		_set_save_preview_visible(true, true)


func _make_slot_tab_button(label_text: String, variant: String = "slate", min_w: float = 22.0, font_sz: int = 5) -> Button:
	var b := Button.new()
	b.text = label_text
	b.custom_minimum_size = Vector2(min_w, 13.0)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.focus_mode = Control.FOCUS_NONE
	var f: Font = _title_pixel_font if _title_pixel_font != null else pixel_font
	if f != null:
		b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", Color("#FFF8D4") if variant == "amber" else (COL_IVORY_TEXT if variant == "slate" else Color("#9C9486")))
	b.add_theme_color_override("font_hover_color", COL_AMBER_BRIGHT)
	b.add_theme_color_override("font_pressed_color", Color("#FFF8D4"))
	b.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.02, 0.94))
	b.add_theme_constant_override("outline_size", 1)
	var norm_stem := "plaque_amber_selected" if variant == "amber" else ("plaque_slate_row" if variant == "slate" else "recessed_slate_pill")
	var hov_stem := "header_bronze_bar" if variant == "amber" else "plaque_slate_hover"
	b.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox(norm_stem, 7.0, 1.5, 7.0, 1.5))
	b.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox(hov_stem, 7.0, 1.5, 7.0, 1.5))
	b.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 7.0, 1.5, 7.0, 1.5))
	b.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 7.0, 1.5, 7.0, 1.5))
	b.add_theme_stylebox_override("disabled", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 7.0, 1.5, 7.0, 1.5))
	return b


func refresh_diorama_from_save() -> void:
	_sync_postgame_title_decor()
	if not is_instance_valid(hd2d_stage):
		return
	var active_path := _get_active_slot_path()
	var has_save := GameState.has_save_file(active_path)
	if not has_save:
		hd2d_stage.set_featured_creatures(["kindlony", "finnyx", "cycylo"])
		return
	var preview: Dictionary = GameState.get_save_preview(active_path)
	var party_list: Array = preview.get("party_species", [])
	var featured: Array[String] = []
	if not party_list.is_empty():
		var lead_entry: Dictionary = party_list[0] as Dictionary
		var lead_id := str(lead_entry.get("species_id", "")).strip_edges().to_lower()
		if not lead_id.is_empty():
			featured.append(lead_id)
	if featured.is_empty():
		featured = ["kindlony", "finnyx", "cycylo"]
	hd2d_stage.set_featured_creatures(featured)


func _sync_postgame_title_decor() -> void:
	var preview: Dictionary = GameState.get_save_preview(_get_active_slot_path())
	var is_sov: bool = GameState.is_prime_sovereign or bool(preview.get("is_prime_sovereign", false))
	var has_helix: bool = is_sov or GameState.is_fusion_region_unlocked() or bool(preview.get("fusion_region_unlocked", false))
	_has_prime_sovereign_star = is_sov
	_has_fusion_helix_aura = has_helix
	if is_instance_valid(_logo_subtitle):
		if is_sov:
			_logo_subtitle.text = "★ EPOCH CHAMPION · FUSION HELIX ★"
			_logo_subtitle.add_theme_color_override("font_color", COL_AMBER_BRIGHT)
		else:
			_logo_subtitle.text = "T H E   K I N D L E   I S L E S"
			_logo_subtitle.add_theme_color_override("font_color", Color("#F6CF82"))
	if is_instance_valid(mascot_stage):
		mascot_stage.prime_sovereign_active = is_sov
		mascot_stage.fusion_helix_active = has_helix


func has_prime_sovereign_badge() -> bool:
	return _has_prime_sovereign_star


func has_fusion_helix_aura() -> bool:
	return _has_fusion_helix_aura


func _refresh_continue_card() -> void:
	refresh_diorama_from_save()
	for child in _continue_card.get_children():
		child.queue_free()

	var is_custom_path := _is_custom_test_save_path()
	var active_path := _get_active_slot_path()
	var has_save := GameState.has_save_file(active_path)
	var any_slot_save := has_save if is_custom_path else GameState.has_any_save_slot()
	var ng_unlocked := (not is_custom_path) and GameState.has_any_ng_plus_eligible_slot()

	# CONTINUE remains inside the riveted menu panel, auto-disabled when selected slot has no save
	_continue_btn.visible = true
	_continue_btn.disabled = not has_save
	_continue_btn.focus_mode = Control.FOCUS_ALL if has_save else Control.FOCUS_NONE

	# Position menu cleanly: paired left of the prominent B2W2 Save Card when a save exists, centered when no save!
	if any_slot_save:
		_menu_card.position = Vector2(6.0, 114.0)
		_menu_card.custom_minimum_size = Vector2(138.0, 100.0)
		_menu_card.size = Vector2(138.0, 100.0)
		if is_custom_path:
			_continue_card.position = Vector2(147.0, 114.0)
			_continue_card.custom_minimum_size = Vector2(231.0, 100.0)
			_continue_card.size = Vector2(231.0, 100.0)
			_continue_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 10.0, 10.0, 10.0))
		else:
			_continue_card.position = Vector2(147.0, 100.0)
			_continue_card.custom_minimum_size = Vector2(231.0, 114.0)
			_continue_card.size = Vector2(231.0, 114.0)
			_continue_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9.0, 7.0, 9.0, 7.0))
	else:
		_menu_card.position = Vector2(123.0, 114.0)
		_menu_card.custom_minimum_size = Vector2(138.0, 100.0)
		_menu_card.size = Vector2(138.0, 100.0)
		_continue_card.visible = false
		_continue_card.modulate.a = 0.0
		return

	var card_vbox := VBoxContainer.new()
	card_vbox.name = "SaveCardLayout"
	card_vbox.add_theme_constant_override("separation", 2 if not is_custom_path else 3)
	_continue_card.add_child(card_vbox)

	# Row 0 (Multi-Slot Mode): 4-Slot Selector Tabs (S1..S4) + ★ NG+ & SLOTS [F] controls (100% StyleBoxTexture!)
	if not is_custom_path:
		var slot_strip := HBoxContainer.new()
		slot_strip.name = "SaveSlotStripRow"
		slot_strip.add_theme_constant_override("separation", 2)
		card_vbox.add_child(slot_strip)

		var all_previews := GameState.get_all_save_slot_previews()
		for si in range(GameState.SAVE_SLOT_COUNT):
			var sp: Dictionary = all_previews[si] if si < all_previews.size() else {}
			var s_exists := bool(sp.get("exists", false))
			var s_ng := int(sp.get("ng_plus_cycle", 0))
			var is_sel := (si == _selected_slot)
			var tab_txt := "S%d%s" % [si + 1, "★" if s_ng > 0 else ("•" if s_exists else "")]
			var tab_var := "amber" if is_sel else ("slate" if s_exists else "empty")
			var tab_btn := _make_slot_tab_button(tab_txt, tab_var, 27.0, 5)
			tab_btn.name = "SlotTabBtn_%d" % si
			tab_btn.pressed.connect(select_save_slot.bind(si))
			slot_strip.add_child(tab_btn)

		var strip_spacer := Control.new()
		strip_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		strip_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_strip.add_child(strip_spacer)

		if ng_unlocked:
			var ng_btn := _make_slot_tab_button("★ NG+", "amber", 42.0, 5)
			ng_btn.name = "TitleNewGamePlusBtn"
			ng_btn.pressed.connect(func() -> void: open_save_slots_modal("ng_plus_setup"))
			slot_strip.add_child(ng_btn)

		var manage_btn := _make_slot_tab_button("SLOTS [F]" if ng_unlocked else "SLOTS/NG+ [F]", "slate", 48.0 if ng_unlocked else 68.0, 5)
		manage_btn.name = "TitleManageSlotsBtn"
		manage_btn.pressed.connect(func() -> void: open_save_slots_modal("title_manage"))
		slot_strip.add_child(manage_btn)

	# Empty Slot Card view when user switches to an empty slot while another slot has a save!
	if not has_save:
		var empty_box := PanelContainer.new()
		empty_box.name = "EmptySlotCardBody"
		empty_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		empty_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		empty_box.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 8.0, 6.0, 8.0, 6.0))
		card_vbox.add_child(empty_box)

		var evb := VBoxContainer.new()
		evb.alignment = BoxContainer.ALIGNMENT_CENTER
		evb.add_theme_constant_override("separation", 5)
		empty_box.add_child(evb)

		var etitle := Label.new()
		etitle.name = "SaveLocationLabel"
		etitle.text = "SLOT %d — EMPTY SAVE FILE" % (_selected_slot + 1)
		etitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_label(etitle, 7, COL_AMBER_BRIGHT, Color(0.03, 0.03, 0.05, 0.94), 1, true)
		evb.add_child(etitle)

		var esub := Label.new()
		esub.text = "Start a fresh journey here or carry over your cleared roster into New Game+!"
		esub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		esub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(esub, 5, COL_MUTED_IVORY, Color(0.03, 0.03, 0.05, 0.90), 1, false)
		evb.add_child(esub)

		var ebtn_row := HBoxContainer.new()
		ebtn_row.alignment = BoxContainer.ALIGNMENT_CENTER
		ebtn_row.add_theme_constant_override("separation", 6)
		evb.add_child(ebtn_row)

		var new_here_btn := _make_slot_tab_button("NEW GAME HERE", "slate", 76.0, 5)
		new_here_btn.pressed.connect(_on_new_game_pressed)
		ebtn_row.add_child(new_here_btn)

		if ng_unlocked:
			var ng_here_btn := _make_slot_tab_button("★ NEW GAME+ HERE", "amber", 84.0, 5)
			ng_here_btn.pressed.connect(func() -> void: open_save_slots_modal("ng_plus_setup"))
			ebtn_row.add_child(ng_here_btn)
		return

	var preview: Dictionary = GameState.get_save_preview(active_path)

	# Row 1: Sculpted Carved-Bronze Header Banner (header_bronze_bar.png) housing Aurora's red-capped
	# pixel avatar, golden AURORA name, optional NG+/EXT badges, and a recessed dark-slate TIME pill!
	var header_tray := PanelContainer.new()
	header_tray.name = "TrainerHeaderTray"
	header_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	header_tray.custom_minimum_size = Vector2(0.0, 18.0 if not is_custom_path else 20.0)
	var is_ext_save := bool(preview.get("is_extinction_mode", false))
	header_tray.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze" if is_ext_save else "header_bronze_bar", 6.0, 2.0, 5.0, 2.0)
	)
	card_vbox.add_child(header_tray)

	var top_row := HBoxContainer.new()
	top_row.name = "TrainerHeaderRow"
	top_row.add_theme_constant_override("separation", 4)
	header_tray.add_child(top_row)

	var avatar_icon := TextureRect.new()
	avatar_icon.name = "TrainerCardAvatarIcon"
	avatar_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	avatar_icon.texture = _load_aurora_redcap_avatar()
	avatar_icon.custom_minimum_size = Vector2(14.0, 14.0)
	avatar_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	avatar_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top_row.add_child(avatar_icon)

	var name_lbl := Label.new()
	name_lbl.name = "TrainerNameLabel"
	var sov_star := "★ " if bool(preview.get("is_prime_sovereign", false)) else ""
	var trainer_name := str(preview.get("trainer_name", "AURORA")).to_upper()
	name_lbl.text = "%s%s" % [sov_star, trainer_name]
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_label(name_lbl, 7 if not is_custom_path else 8, COL_AMBER_BRIGHT, Color(0.06, 0.03, 0.01, 0.96), 1, true)
	top_row.add_child(name_lbl)

	var ng_cycle_val := int(preview.get("ng_plus_cycle", 0))
	if ng_cycle_val > 0:
		var ng_pill := PanelContainer.new()
		ng_pill.name = "NewGamePlusSaveCardPill"
		ng_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ng_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 4.0, 1.0, 4.0, 1.0))
		var ng_tag := Label.new()
		ng_tag.name = "NewGamePlusBadgeLabel"
		ng_tag.text = ("NG+%d" % ng_cycle_val) if ng_cycle_val > 1 else "NG+"
		ng_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_style_label(ng_tag, 5, Color("#FFF8D4"), Color(0.05, 0.03, 0.01, 0.96), 1, true)
		ng_pill.add_child(ng_tag)
		top_row.add_child(ng_pill)

	if bool(preview.get("is_extinction_mode", false)):
		var ext_pill := PanelContainer.new()
		ext_pill.name = "ExtinctionSaveCardPill"
		ext_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ext_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 4.0, 1.0, 4.0, 1.0))
		var ext_tag := Label.new()
		ext_tag.name = "ExtinctionBadgeLabel"
		ext_tag.text = "[EXT]"
		ext_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_style_label(ext_tag, 5, Color("#FFE4D4"), Color(0.03, 0.01, 0.01, 0.96), 1, true)
		ext_pill.add_child(ext_tag)
		top_row.add_child(ext_pill)

	var time_pill := PanelContainer.new()
	time_pill.name = "PlaytimeRecessedPill"
	time_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	time_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	time_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	time_pill.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 2.0, 6.0, 2.0)
	)
	top_row.add_child(time_pill)

	var time_lbl := Label.new()
	time_lbl.name = "PlaytimeLabel"
	time_lbl.text = "TIME %s" % str(preview.get("playtime_formatted", "00:00"))
	_style_label(time_lbl, 6, COL_IVORY_TEXT, Color(0.03, 0.03, 0.05, 0.94), 1, false)
	time_pill.add_child(time_lbl)

	# Row 2: BASALT HAVEN (left) + Ornamental Amber Diamond Separator (center) + CRESTS 3/8 · DEX 24 (right)
	var mid_row := HBoxContainer.new()
	mid_row.name = "SaveMetaRow"
	mid_row.add_theme_constant_override("separation", 4)
	card_vbox.add_child(mid_row)

	var raw_loc := str(preview.get("location_name", "Basalt Haven")).strip_edges().to_upper()
	if raw_loc.is_empty():
		raw_loc = "BASALT HAVEN"
	if raw_loc.contains("—"):
		raw_loc = raw_loc.split("—")[0].strip_edges()

	var loc_lbl := Label.new()
	loc_lbl.name = "SaveLocationLabel"
	loc_lbl.text = raw_loc
	loc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loc_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_label(loc_lbl, 6, Color(0.95, 0.91, 0.83, 0.98), Color(0.03, 0.03, 0.05, 0.92), 1, false)
	mid_row.add_child(loc_lbl)

	var diamond_sep := TextureRect.new()
	diamond_sep.name = "SubheaderAmberDiamond"
	diamond_sep.texture = _build_ornamental_amber_diamond_tex()
	diamond_sep.custom_minimum_size = Vector2(9.0, 9.0)
	diamond_sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	diamond_sep.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	diamond_sep.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	diamond_sep.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mid_row.add_child(diamond_sep)

	var stats_lbl := Label.new()
	stats_lbl.name = "SaveProgressLabel"
	stats_lbl.text = "CRESTS %d/%d · DEX %d" % [
		int(preview.get("trials_cleared", preview.get("cleared_trials", 0))),
		int(preview.get("total_trials", 8)),
		int(preview.get("paleodex_caught", 0)),
	]
	stats_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(stats_lbl, 6, COL_AMBER_FOCUS, Color(0.03, 0.03, 0.05, 0.92), 1, true)
	mid_row.add_child(stats_lbl)

	# Row 3: 6 Horizontally Arranged Recessed Dark-Stone Party Slots (portrait_bezel_bronze / portrait_bezel_amber)
	var party_row := HBoxContainer.new()
	party_row.name = "SavePartyRow"
	party_row.add_theme_constant_override("separation", 3)
	party_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	party_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card_vbox.add_child(party_row)

	var party_list: Array = preview.get("party_species", [])
	var has_any_shiny := false
	for pe in party_list:
		if pe is Dictionary and not bool((pe as Dictionary).get("is_egg", false)) and bool((pe as Dictionary).get("is_shiny", false)):
			has_any_shiny = true
			break
	for idx in range(6):
		var slot_box := PanelContainer.new()
		slot_box.name = "SavePartySlot_%d" % idx
		slot_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_box.custom_minimum_size = Vector2(31.0, 38.0 if not is_custom_path else 42.0)
		slot_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

		if idx < party_list.size():
			var entry: Dictionary = party_list[idx] as Dictionary
			var is_egg := bool(entry.get("is_egg", false))
			var sp_id := str(entry.get("species_id", "kindlony"))
			var mon_lv := clampi(int(entry.get("level", 5)), 1, 100)
			var shiny := (not is_egg) and bool(entry.get("is_shiny", false))
			var is_gold_slot := (not is_egg) and (shiny or ((not has_any_shiny) and idx == 2))
			slot_box.add_theme_stylebox_override(
				"panel",
				MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber" if is_gold_slot else "portrait_bezel_bronze", 2.0, 2.0, 2.0, 2.0)
			)

			var slot_vb := VBoxContainer.new()
			slot_vb.add_theme_constant_override("separation", 1)
			slot_vb.alignment = BoxContainer.ALIGNMENT_CENTER
			slot_box.add_child(slot_vb)

			var icon := TextureRect.new()
			icon.name = "PartySprite"
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon.custom_minimum_size = Vector2(22.0, 22.0) if not is_custom_path else Vector2(24.0, 24.0)
			icon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			var ts_vis_id := sp_id if is_egg else (DeoxysFormDB.resolve_effective_visual_species_id(entry) if DeoxysFormDB.is_deoxys_member(entry) else sp_id)
			var ts_vis: Dictionary = entry.duplicate()
			if not is_egg and ts_vis_id != sp_id:
				ts_vis["species_id"] = ts_vis_id
			FusionSpriteBuilder.apply_creature_icon(icon, ts_vis)
			if icon.texture == null:
				icon.texture = FusionSpriteBuilder.normalize_full_body_icon_texture(BW2SpriteAtlas.get_species_texture(ts_vis_id))
			slot_vb.add_child(icon)

			var lv_lbl := Label.new()
			lv_lbl.name = "PartyLevelLabel"
			lv_lbl.text = "EGG" if is_egg else ("Lv.%d" % mon_lv)
			lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_style_label(lv_lbl, 6, COL_AMBER_BRIGHT if is_gold_slot else COL_IVORY_TEXT, Color(0.02, 0.02, 0.04, 0.96), 1, false)
			slot_vb.add_child(lv_lbl)
		else:
			slot_box.add_theme_stylebox_override(
				"panel",
				MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 2.0, 2.0, 2.0, 2.0)
			)
			var cc := CenterContainer.new()
			slot_box.add_child(cc)

			var orb_icon := TextureRect.new()
			orb_icon.name = "EmptyOrbEmblem"
			orb_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			orb_icon.texture = _empty_orb_tex if _empty_orb_tex != null else _generate_fallback_empty_orb_tex()
			orb_icon.custom_minimum_size = Vector2(12.0, 12.0)
			orb_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			orb_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			orb_icon.modulate = Color(1.0, 1.0, 1.0, 0.56)
			cc.add_child(orb_icon)

		party_row.add_child(slot_box)


func is_save_preview_active() -> bool:
	return _save_preview_desired


func _set_save_preview_visible(show_pill: bool, immediate: bool = false) -> void:
	if not is_instance_valid(_continue_card):
		_save_preview_desired = false
		return
	var can_show_card := (not _continue_btn.disabled) if _is_custom_test_save_path() else GameState.has_any_save_slot()
	var should_show := show_pill and can_show_card and _state == ScreenState.MAIN_MENU
	_save_preview_desired = should_show
	if _preview_tween != null and _preview_tween.is_valid():
		_preview_tween.kill()
		_preview_tween = null
	if immediate or not is_inside_tree():
		_continue_card.visible = should_show
		_continue_card.modulate.a = 1.0 if should_show else 0.0
		return
	if should_show:
		_continue_card.visible = true
		_preview_tween = create_tween()
		_preview_tween.tween_property(_continue_card, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE)
	else:
		if not _continue_card.visible:
			return
		_preview_tween = create_tween()
		_preview_tween.tween_property(_continue_card, "modulate:a", 0.0, 0.14).set_trans(Tween.TRANS_SINE)
		_preview_tween.tween_callback(func() -> void:
			if is_instance_valid(_continue_card) and not _save_preview_desired:
				_continue_card.visible = false
		)


func _on_menu_button_focused(btn: Button) -> void:
	if _state != ScreenState.MAIN_MENU:
		return
	if not _suppress_cursor_sfx and AudioManager != null:
		AudioManager.play_sfx("menu_move", 0.02, -3.0, "SFX_UI")
	var show_card := (btn == _continue_btn)
	if not _is_custom_test_save_path() and GameState.has_any_save_slot() and btn in [_continue_btn, _new_game_btn, _extinction_btn]:
		show_card = true
	_set_save_preview_visible(show_card, false)


func _on_menu_button_hovered(btn: Button) -> void:
	if _state != ScreenState.MAIN_MENU:
		return
	if btn.visible and not btn.disabled and not btn.has_focus():
		btn.grab_focus()


func _is_any_key_start_trigger(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_accept"):
		return true
	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo:
			var kc: Key = kev.keycode
			if kc in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK, KEY_NUMLOCK, KEY_SCROLLLOCK, KEY_PRINT]:
				return false
			return true
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		return mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		return jb.pressed
	return false


func _input(event: InputEvent) -> void:
	# Allow immediate Mouse Click anywhere on the Title Vista (PRESS_START) even while _menu_overlay fades out!
	if _state == ScreenState.PRESS_START and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			confirm_press_start(false)


func _unhandled_input(event: InputEvent) -> void:
	if _state == ScreenState.PRESS_START:
		if _is_any_key_start_trigger(event):
			get_viewport().set_input_as_handled()
			confirm_press_start(false)
	elif _state == ScreenState.MAIN_MENU:
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_ESCAPE):
			get_viewport().set_input_as_handled()
			return_to_press_start()
		elif event is InputEventKey:
			var mk := event as InputEventKey
			if mk.pressed and not mk.echo:
				if mk.keycode in [KEY_W, KEY_UP]:
					get_viewport().set_input_as_handled()
					_step_menu_focus(-1)
				elif mk.keycode in [KEY_S, KEY_DOWN]:
					get_viewport().set_input_as_handled()
					_step_menu_focus(1)
				elif mk.keycode in [KEY_A, KEY_LEFT] and not _is_custom_test_save_path() and GameState.has_any_save_slot():
					get_viewport().set_input_as_handled()
					select_save_slot(posmod(_selected_slot - 1, GameState.SAVE_SLOT_COUNT))
				elif mk.keycode in [KEY_D, KEY_RIGHT] and not _is_custom_test_save_path() and GameState.has_any_save_slot():
					get_viewport().set_input_as_handled()
					select_save_slot(posmod(_selected_slot + 1, GameState.SAVE_SLOT_COUNT))
				elif mk.keycode == KEY_F and not _is_custom_test_save_path():
					get_viewport().set_input_as_handled()
					open_save_slots_modal("title_manage")
				elif mk.keycode == KEY_E:
					# Focused Button already handles KEY_ENTER / ui_accept natively; only KEY_E needs manual emit!
					var fo := get_viewport().gui_get_focus_owner()
					if fo is Button and _menu_overlay.is_ancestor_of(fo) and fo.visible and not fo.disabled:
						get_viewport().set_input_as_handled()
						(fo as Button).pressed.emit()
	elif _state == ScreenState.CONFIRM_OVERWRITE:
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_ESCAPE):
			get_viewport().set_input_as_handled()
			_cancel_overwrite_dialog()


func _step_menu_focus(delta: int) -> void:
	var enabled: Array[Button] = []
	for b: Button in _menu_buttons:
		if is_instance_valid(b) and b.visible and not b.disabled:
			enabled.append(b)
	if enabled.is_empty():
		return
	var cur := get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	var idx := enabled.find(cur)
	if idx == -1:
		enabled[0].grab_focus()
		return
	var next_idx := posmod(idx + delta, enabled.size())
	enabled[next_idx].grab_focus()


func get_focused_menu_index() -> int:
	var cur := get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	for i in range(_menu_buttons.size()):
		if _menu_buttons[i] == cur:
			return i
	return -1


func confirm_press_start(immediate: bool = false) -> void:
	if _state != ScreenState.PRESS_START:
		return
	_state = ScreenState.MAIN_MENU
	if not immediate:
		_play_amber_start_chime()
	start_prompt_confirmed.emit()

	_refresh_continue_card()
	if is_instance_valid(hd2d_stage):
		hd2d_stage.set_menu_stage_active(true, immediate)

	if _transition_tween != null and _transition_tween.is_valid():
		_transition_tween.kill()
		_transition_tween = null

	_logo_base_pos = LOGO_POS_STAGE2
	_left_vignette.visible = true
	_menu_overlay.visible = true

	if immediate or not is_inside_tree():
		if is_instance_valid(_press_start_pill):
			_press_start_pill.visible = false
			_press_start_pill.modulate.a = 0.0
		_press_start_label.visible = false
		_press_start_label.modulate.a = 0.0
		if is_instance_valid(_bottom_prompt_scrim):
			_bottom_prompt_scrim.visible = false
			_bottom_prompt_scrim.modulate.a = 0.0
		_logo_anchor.modulate.a = 1.0
		_logo_anchor.position = LOGO_POS_STAGE2
		_logo_anchor.scale = LOGO_SCALE_STAGE2
		_left_vignette.modulate.a = 1.0
		_menu_overlay.modulate.a = 1.0
		_menu_panel_holder.position.y = 0.0
		_focus_initial_menu_button(true)
		menu_opened.emit()
		return

	# Brief crisp molten-amber flash pulse on Press Start confirm!
	if is_instance_valid(_entry_flash):
		if _flash_tween != null and _flash_tween.is_valid():
			_flash_tween.kill()
		_entry_flash.color = Color(1.0, 0.84, 0.36, 0.62)
		_flash_tween = create_tween()
		_flash_tween.tween_property(_entry_flash, "color:a", 0.0, 0.28).set_trans(Tween.TRANS_SINE)

	_left_vignette.modulate.a = 0.0
	_menu_overlay.modulate.a = 0.0
	_menu_panel_holder.position.y = 10.0
	_focus_initial_menu_button(true)

	_transition_tween = create_tween()
	if is_instance_valid(_press_start_pill):
		_transition_tween.tween_property(_press_start_pill, "modulate", Color(1.5, 1.35, 0.92, 1.0), 0.05)
		_transition_tween.tween_property(_press_start_pill, "modulate:a", 0.0, 0.14)
	if is_instance_valid(_bottom_prompt_scrim):
		_transition_tween.parallel().tween_property(_bottom_prompt_scrim, "modulate:a", 0.0, 0.18)
	_transition_tween.parallel().tween_property(_logo_anchor, "modulate:a", 1.0, 0.16)
	_transition_tween.parallel().tween_property(_logo_anchor, "position", LOGO_POS_STAGE2, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_transition_tween.parallel().tween_property(_logo_anchor, "scale", LOGO_SCALE_STAGE2, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_transition_tween.parallel().tween_property(_left_vignette, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_SINE)
	_transition_tween.parallel().tween_property(_menu_overlay, "modulate:a", 1.0, 0.26).set_trans(Tween.TRANS_SINE)
	_transition_tween.parallel().tween_property(_menu_panel_holder, "position:y", 0.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_transition_tween.tween_callback(func() -> void:
		if _state != ScreenState.MAIN_MENU:
			return
		if is_instance_valid(_press_start_pill):
			_press_start_pill.visible = false
		_press_start_label.visible = false
		if is_instance_valid(_bottom_prompt_scrim):
			_bottom_prompt_scrim.visible = false
		menu_opened.emit()
	)


func return_to_press_start(immediate: bool = false) -> void:
	if _state != ScreenState.MAIN_MENU:
		return
	_state = ScreenState.PRESS_START
	if not immediate and AudioManager != null:
		AudioManager.play_ui_sfx("cancel")
	_set_save_preview_visible(false, true)
	if is_inside_tree() and get_viewport() != null:
		var fo := get_viewport().gui_get_focus_owner()
		if fo != null:
			fo.release_focus()
	if is_instance_valid(hd2d_stage):
		hd2d_stage.set_menu_stage_active(false, immediate)

	if _transition_tween != null and _transition_tween.is_valid():
		_transition_tween.kill()
		_transition_tween = null

	_logo_base_pos = LOGO_POS_STAGE1
	if is_instance_valid(_press_start_pill):
		_press_start_pill.visible = true
		_press_start_pill.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_press_start_label.visible = true
	_press_start_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
	if is_instance_valid(_bottom_prompt_scrim):
		_bottom_prompt_scrim.visible = true
		_bottom_prompt_scrim.modulate.a = 0.0

	if immediate or not is_inside_tree():
		_menu_overlay.visible = false
		_menu_overlay.modulate.a = 0.0
		_left_vignette.visible = false
		_left_vignette.modulate.a = 0.0
		_logo_anchor.modulate.a = 1.0
		_logo_anchor.position = LOGO_POS_STAGE1
		_logo_anchor.scale = LOGO_SCALE_STAGE1
		if is_instance_valid(_press_start_pill):
			_press_start_pill.modulate.a = 1.0
		if is_instance_valid(_bottom_prompt_scrim):
			_bottom_prompt_scrim.modulate.a = 1.0
		menu_closed.emit()
		return

	_transition_tween = create_tween()
	_transition_tween.parallel().tween_property(_menu_overlay, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_SINE)
	_transition_tween.parallel().tween_property(_menu_panel_holder, "position:y", 10.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_transition_tween.parallel().tween_property(_left_vignette, "modulate:a", 0.0, 0.26).set_trans(Tween.TRANS_SINE)
	_transition_tween.parallel().tween_property(_logo_anchor, "position", LOGO_POS_STAGE1, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_transition_tween.parallel().tween_property(_logo_anchor, "scale", LOGO_SCALE_STAGE1, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if is_instance_valid(_bottom_prompt_scrim):
		_transition_tween.parallel().tween_property(_bottom_prompt_scrim, "modulate:a", 1.0, 0.26).set_trans(Tween.TRANS_SINE)
	if is_instance_valid(_press_start_pill):
		_transition_tween.parallel().tween_property(_press_start_pill, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_SINE)
	_transition_tween.tween_callback(func() -> void:
		if _state != ScreenState.PRESS_START:
			return
		_menu_overlay.visible = false
		_left_vignette.visible = false
		menu_closed.emit()
	)


func _focus_initial_menu_button(immediate_preview: bool) -> void:
	_suppress_cursor_sfx = true
	if not _continue_btn.disabled:
		_continue_btn.grab_focus()
		_set_save_preview_visible(true, immediate_preview)
	else:
		_new_game_btn.grab_focus()
		_set_save_preview_visible(false, true)
	_suppress_cursor_sfx = false


func _play_amber_start_chime() -> void:
	if AudioManager == null:
		return
	AudioManager.play_sfx("title_confirm", 0.0, -1.0, "SFX_UI")
	var cry_species := "kindlony"
	if is_instance_valid(hd2d_stage):
		var fids := hd2d_stage.get_featured_creature_ids()
		if not fids.is_empty():
			cry_species = fids[0]
	AudioManager.play_cry(cry_species, 1.04)


func _on_continue_pressed() -> void:
	if _state != ScreenState.MAIN_MENU or _continue_btn.disabled:
		return
	var target_path := _get_active_slot_path()
	if not GameState.load_game(target_path):
		return
	_state = ScreenState.TRANSITIONING
	if AudioManager != null:
		AudioManager.play_sfx("menu_confirm", 0.0, -2.0, "SFX_UI")

	var target_scene := GameState.last_saved_scene_path
	if target_scene.is_empty() or not ResourceLoader.exists(target_scene):
		target_scene = GameState.resolve_scene_path_for_zone(GameState.current_zone_id)
	if target_scene.is_empty():
		target_scene = default_continue_scene_path
	GameState.pending_warp_spawn_id = ""
	if not GameState.last_saved_position.is_zero_approx():
		var fdir := GameState.player_facing if GameState.player_facing.length_squared() > 0.01 else Vector2.DOWN
		GameState.snapshot_overworld_return_state(target_scene, GameState.last_saved_position, fdir)

	continue_selected.emit(target_scene)
	if perform_scene_change:
		await GameState.transition_to_scene(target_scene, "", 0.26)


func _on_new_game_pressed() -> void:
	if _state != ScreenState.MAIN_MENU:
		return
	_pending_ng_plus_payload.clear()
	_pending_extinction_mode = false
	if AudioManager != null:
		AudioManager.play_sfx("menu_confirm", 0.0, -2.0, "SFX_UI")
	if GameState.has_save_file(_get_active_slot_path()):
		_state = ScreenState.CONFIRM_OVERWRITE
		_set_save_preview_visible(false, true)
		if is_instance_valid(_overwrite_sub_lbl):
			_overwrite_sub_lbl.text = "Slot %d already has a save file. Existing progress in Slot %d will be overwritten." % [_selected_slot + 1, _selected_slot + 1] if not _is_custom_test_save_path() else "Existing save progress and Paleodex data will be overwritten."
		_overwrite_dialog.visible = true
		_overwrite_cancel_btn.grab_focus()
		return
	open_new_game_mode_selector(false, false)


func _on_extinction_mode_pressed() -> void:
	if _state != ScreenState.MAIN_MENU:
		return
	_pending_ng_plus_payload.clear()
	_pending_extinction_mode = true
	if AudioManager != null:
		AudioManager.play_sfx("menu_confirm", 0.0, -2.0, "SFX_UI")
	if GameState.has_save_file(_get_active_slot_path()):
		_state = ScreenState.CONFIRM_OVERWRITE
		_set_save_preview_visible(false, true)
		if is_instance_valid(_overwrite_sub_lbl):
			_overwrite_sub_lbl.text = "Slot %d already has a save file. Existing progress in Slot %d will be overwritten." % [_selected_slot + 1, _selected_slot + 1] if not _is_custom_test_save_path() else "Existing save progress and Paleodex data will be overwritten."
		_overwrite_dialog.visible = true
		_overwrite_cancel_btn.grab_focus()
		return
	open_new_game_mode_selector(false, true)


func open_save_slots_modal(modal_mode: String = "title_manage") -> SaveSlotsModal:
	if is_instance_valid(_active_save_slots_modal):
		return _active_save_slots_modal
	if _state != ScreenState.MAIN_MENU:
		return null
	_state = ScreenState.SAVE_SLOTS_OPEN
	_set_save_preview_visible(false, true)
	if AudioManager != null:
		AudioManager.play_sfx("menu_confirm", 0.0, -2.5, "SFX_UI")
	var modal := SaveSlotsModal.new()
	modal.configure(modal_mode, _selected_slot)
	modal.closed.connect(_on_save_slots_modal_closed)
	modal.slot_changed.connect(func(si: int) -> void:
		_selected_slot = clampi(si, 0, GameState.SAVE_SLOT_COUNT - 1)
		save_file_path = GameState.get_save_slot_path(_selected_slot)
	)
	modal.load_slot_requested.connect(_on_modal_load_slot)
	modal.new_game_slot_requested.connect(_on_modal_new_game_slot)
	modal.ng_plus_confirmed.connect(_on_modal_ng_plus_confirmed)
	_active_save_slots_modal = modal
	add_child(modal)
	return modal


func _on_save_slots_modal_closed() -> void:
	_active_save_slots_modal = null
	_state = ScreenState.MAIN_MENU
	_refresh_continue_card()
	_focus_initial_menu_button(true)
	if not _is_custom_test_save_path() and GameState.has_any_save_slot():
		_set_save_preview_visible(true, true)


func _on_modal_load_slot(slot_idx: int) -> void:
	_active_save_slots_modal = null
	if slot_idx == GameState.AUTOSAVE_SLOT_INDEX:
		save_file_path = GameState.AUTOSAVE_PATH
		_state = ScreenState.MAIN_MENU
		if not GameState.load_autosave():
			_refresh_continue_card()
			return
		_state = ScreenState.TRANSITIONING
		if AudioManager != null:
			AudioManager.play_sfx("menu_confirm", 0.0, -2.0, "SFX_UI")
		var auto_scene := GameState.last_saved_scene_path
		if auto_scene.is_empty() or not ResourceLoader.exists(auto_scene):
			auto_scene = GameState.resolve_scene_path_for_zone(GameState.current_zone_id)
		if auto_scene.is_empty():
			auto_scene = default_continue_scene_path
		GameState.pending_warp_spawn_id = ""
		if not GameState.last_saved_position.is_zero_approx():
			var fdir := GameState.player_facing if GameState.player_facing.length_squared() > 0.01 else Vector2.DOWN
			GameState.snapshot_overworld_return_state(auto_scene, GameState.last_saved_position, fdir)
		continue_selected.emit(auto_scene)
		if perform_scene_change:
			await GameState.transition_to_scene(auto_scene, "", 0.26)
		return
	_selected_slot = clampi(slot_idx, 0, GameState.SAVE_SLOT_COUNT - 1)
	save_file_path = GameState.get_save_slot_path(_selected_slot)
	_state = ScreenState.MAIN_MENU
	_refresh_continue_card()
	_on_continue_pressed()


func _on_modal_new_game_slot(slot_idx: int, overwrite_existing: bool) -> void:
	_active_save_slots_modal = null
	_pending_ng_plus_payload.clear()
	_pending_extinction_mode = false
	_selected_slot = clampi(slot_idx, 0, GameState.SAVE_SLOT_COUNT - 1)
	save_file_path = GameState.get_save_slot_path(_selected_slot)
	_state = ScreenState.MAIN_MENU
	open_new_game_mode_selector(overwrite_existing, false)


func _on_modal_ng_plus_confirmed(source_slot: int, target_slot: int, opts: Dictionary) -> void:
	_active_save_slots_modal = null
	_pending_extinction_mode = false
	_selected_slot = clampi(target_slot, 0, GameState.SAVE_SLOT_COUNT - 1)
	save_file_path = GameState.get_save_slot_path(_selected_slot)
	_pending_ng_plus_payload = {
		"source_slot": source_slot,
		"target_slot": target_slot,
		"options": opts.duplicate(true),
	}
	_state = ScreenState.MAIN_MENU
	open_new_game_mode_selector(false, false)


func _confirm_overwrite_new_game() -> void:
	if _state != ScreenState.CONFIRM_OVERWRITE:
		return
	_overwrite_dialog.visible = false
	open_new_game_mode_selector(true, _pending_extinction_mode)


func open_new_game_mode_selector(delete_existing_save: bool, preselect_extinction: bool = false) -> NewGameMenu:
	if is_instance_valid(_active_mode_menu):
		return _active_mode_menu
	_pending_delete_save_on_new_game = delete_existing_save
	_state = ScreenState.MODE_SELECT
	_set_save_preview_visible(false, true)
	var packed := ResourceLoader.load("res://ui/new_game_menu.tscn") as PackedScene
	_active_mode_menu = (packed.instantiate() as NewGameMenu) if packed != null else NewGameMenu.new()
	_active_mode_menu.mode_confirmed.connect(_on_new_game_mode_confirmed)
	_active_mode_menu.cancelled.connect(_on_new_game_mode_cancelled)
	add_child(_active_mode_menu)
	if preselect_extinction and _active_mode_menu.has_method("set_extinction_enabled"):
		_active_mode_menu.set_extinction_enabled(true)
	return _active_mode_menu


func _on_new_game_mode_confirmed(cfg: Dictionary) -> void:
	_active_mode_menu = null
	if not _pending_ng_plus_payload.is_empty():
		var payload := _pending_ng_plus_payload.duplicate(true)
		_pending_ng_plus_payload.clear()
		_launch_new_game_plus(payload, cfg)
		return
	_launch_new_game(_pending_delete_save_on_new_game, cfg)


func _on_new_game_mode_cancelled() -> void:
	_active_mode_menu = null
	_pending_ng_plus_payload.clear()
	_state = ScreenState.MAIN_MENU
	var target_btn := _extinction_btn if _pending_extinction_mode else _new_game_btn
	if is_instance_valid(target_btn):
		_suppress_cursor_sfx = true
		target_btn.grab_focus()
		_suppress_cursor_sfx = false
	if not _is_custom_test_save_path() and GameState.has_any_save_slot():
		_set_save_preview_visible(true, true)


func _cancel_overwrite_dialog() -> void:
	if _state != ScreenState.CONFIRM_OVERWRITE:
		return
	if AudioManager != null:
		AudioManager.play_ui_sfx("cancel")
	_overwrite_dialog.visible = false
	_state = ScreenState.MAIN_MENU
	var target_btn := _extinction_btn if _pending_extinction_mode else _new_game_btn
	if is_instance_valid(target_btn):
		_suppress_cursor_sfx = true
		target_btn.grab_focus()
		_suppress_cursor_sfx = false
	if not _is_custom_test_save_path() and GameState.has_any_save_slot():
		_set_save_preview_visible(true, true)


func _launch_new_game(delete_existing_save: bool, mode_cfg: Dictionary = {}) -> void:
	_state = ScreenState.TRANSITIONING
	if AudioManager != null:
		AudioManager.play_sfx("menu_confirm", 0.0, -2.0, "SFX_UI")
	var target_path := _get_active_slot_path()
	if not _is_custom_test_save_path():
		GameState.set_active_save_slot(_selected_slot, true)
	GameState.reset_for_new_game(delete_existing_save, target_path)
	if not mode_cfg.is_empty():
		GameState.set_game_mode_config(mode_cfg, false)
	new_game_started.emit(new_game_scene_path)
	if perform_scene_change and not new_game_scene_path.is_empty():
		await GameState.transition_to_scene(new_game_scene_path, "", 0.28)


func _launch_new_game_plus(payload: Dictionary, mode_cfg: Dictionary = {}) -> void:
	_state = ScreenState.TRANSITIONING
	if AudioManager != null:
		AudioManager.play_sfx("menu_confirm", 0.0, -1.5, "SFX_UI")
	var src_slot := int(payload.get("source_slot", 0))
	var dst_slot := int(payload.get("target_slot", _selected_slot))
	var opts: Dictionary = payload.get("options", {}) as Dictionary
	var result := GameState.start_new_game_plus(src_slot, dst_slot, opts, mode_cfg)
	if not result.get("ok", false):
		_selected_slot = GameState.active_save_slot
		save_file_path = GameState.get_save_slot_path(_selected_slot)
		_refresh_continue_card()
		_on_new_game_mode_cancelled()
		var notice := AcceptDialog.new()
		notice.title = "New Game+"
		notice.dialog_text = "Choose a save that has beaten the Champion."
		if result.get("reason") == "save_failed":
			notice.dialog_text = "Could not write slot %d. Check available space and try again." % (dst_slot + 1)
		add_child(notice)
		notice.close_requested.connect(notice.queue_free)
		notice.confirmed.connect(notice.queue_free)
		notice.popup_centered()
		return
	new_game_started.emit(new_game_scene_path)
	if perform_scene_change and not new_game_scene_path.is_empty():
		await GameState.transition_to_scene(new_game_scene_path, "", 0.28)


func _on_settings_pressed() -> void:
	if _state != ScreenState.MAIN_MENU or is_instance_valid(_active_settings):
		return
	_state = ScreenState.SETTINGS_OPEN
	if AudioManager != null:
		AudioManager.play_sfx("menu_confirm", 0.0, -2.0, "SFX_UI")
	var opt_ps := ResourceLoader.load("res://ui/options_menu.tscn") as PackedScene
	_active_settings = (opt_ps.instantiate() as OptionsMenu) if opt_ps != null else OptionsMenu.new()
	_active_settings.closed.connect(_on_settings_closed)
	add_child(_active_settings)
	settings_opened.emit()


func _on_settings_closed() -> void:
	_active_settings = null
	_state = ScreenState.MAIN_MENU
	if is_instance_valid(_settings_btn):
		_suppress_cursor_sfx = true
		_settings_btn.grab_focus()
		_suppress_cursor_sfx = false


func _on_quit_pressed() -> void:
	if _state != ScreenState.MAIN_MENU:
		return
	if AudioManager != null:
		AudioManager.play_ui_sfx("cancel")
	quit_requested.emit()
	if allow_process_quit and is_inside_tree() and get_tree() != null:
		get_tree().quit()


func get_screen_state() -> ScreenState:
	return _state


func get_primary_menu_buttons() -> Array[Button]:
	return _menu_buttons.duplicate()


func _process(delta: float) -> void:
	if is_instance_valid(_logo_dedication):
		_logo_dedication.visible = _press_start_pill.visible
		_logo_dedication.modulate.a = _press_start_pill.modulate.a
	_elapsed += delta

	# Gentle ±3px sine-wave vertical idle float on the centered AMBER EPOCH crest
	if is_instance_valid(_logo_anchor) and (_state == ScreenState.PRESS_START or _state == ScreenState.MAIN_MENU):
		if _transition_tween == null or not _transition_tween.is_valid():
			_logo_anchor.position = _logo_base_pos + Vector2(0.0, sin(_elapsed * 1.75) * LOGO_FLOAT_AMPLITUDE_PX)

	# Gentle organic volcano glow flicker driven by FastNoiseLite + slow breath
	var vn := _volcano_noise.get_noise_1d(_elapsed * 22.0)
	var breath := 0.5 + 0.5 * sin(_elapsed * 2.1)
	if is_instance_valid(_volcano_glow_sprite):
		var ga := clampf(0.42 + vn * 0.14 + breath * 0.10, 0.24, 0.68)
		_volcano_glow_sprite.modulate = Color(1.0, clampf(0.68 + vn * 0.08, 0.52, 0.82), 0.22, ga)
		var gsc := 1.0 + vn * 0.08 + breath * 0.05
		_volcano_glow_sprite.scale = Vector2(0.56 * gsc, 0.42 * gsc)
	if is_instance_valid(_volcano_halo_sprite):
		var ha := clampf(0.24 + vn * 0.08 + breath * 0.07, 0.14, 0.42)
		_volcano_halo_sprite.modulate = Color(1.0, 0.48, 0.14, ha)

	# Soft low-frequency emissive pulse on the foreground cliffside amber crystals
	for cspr in _crystal_glow_sprites:
		if not is_instance_valid(cspr):
			continue
		var ph := float(cspr.get_meta("crystal_phase", 0.0))
		var base_a := float(cspr.get_meta("crystal_base_alpha", 0.34))
		var base_sc := cspr.get_meta("crystal_base_scale", Vector2(0.36, 0.38)) as Vector2
		var cpulse := 0.5 + 0.5 * sin(_elapsed * 1.15 + ph)
		var ca := base_a * (0.68 + 0.62 * cpulse)
		var csc := 0.94 + 0.14 * cpulse
		cspr.modulate = Color(1.0, lerpf(0.64, 0.80, cpulse), lerpf(0.20, 0.36, cpulse), ca)
		cspr.scale = base_sc * csc

	# Breathing golden-white pulse on "PRESS ANY KEY" pill
	if _state == ScreenState.PRESS_START and is_instance_valid(_press_start_pill):
		if _transition_tween == null or not _transition_tween.is_valid():
			var pulse := 0.5 + 0.5 * sin(_elapsed * 2.8)
			var warm_tint := Color(1.0, 0.90, 0.68, 1.0).lerp(Color(1.0, 0.99, 0.92, 1.0), pulse)
			_press_start_pill.modulate = Color(1.0, 1.0, 1.0, 0.84 + 0.16 * pulse)
			if is_instance_valid(_press_start_label):
				_press_start_label.modulate = warm_tint

	# Track focused button smoothly with a gentle horizontal bob & warm glow pulse on the active selection cursor
	if _state == ScreenState.MAIN_MENU and is_instance_valid(_focus_cursor) and is_inside_tree():
		var focused := get_viewport().gui_get_focus_owner()
		if focused is Button and _menu_overlay.is_ancestor_of(focused) and focused.visible and not focused.disabled:
			_focus_cursor.visible = true
			var r := focused.get_global_rect()
			var bob_x := roundf(sin(_elapsed * 3.8) * 1.2)
			var glow_p := 0.5 + 0.5 * sin(_elapsed * 3.8)
			_focus_cursor.position = Vector2(
				roundf(r.position.x + 7.0) + bob_x,
				roundf(r.position.y + (r.size.y - _focus_cursor.size.y) * 0.5)
			)
			_focus_cursor.modulate = Color(
				lerpf(1.0, 1.24, glow_p),
				lerpf(0.95, 1.14, glow_p),
				lerpf(0.84, 0.96, glow_p),
				1.0
			)
			if is_instance_valid(_cursor_glow_sprite):
				_cursor_glow_sprite.visible = true
				_cursor_glow_sprite.position = _focus_cursor.position + Vector2(-5.5, -5.0)
				_cursor_glow_sprite.modulate = Color(1.0, 0.80, 0.30, lerpf(0.24, 0.58, glow_p))
		else:
			_focus_cursor.visible = false
			if is_instance_valid(_cursor_glow_sprite):
				_cursor_glow_sprite.visible = false
	elif is_instance_valid(_focus_cursor):
		_focus_cursor.visible = false
		if is_instance_valid(_cursor_glow_sprite):
			_cursor_glow_sprite.visible = false

	if is_instance_valid(title_camera):
		if _shake_strength > 0.05 and TrainerSettings.screen_shake_enabled:
			_shake_strength = maxf(0.0, _shake_strength - delta * 22.0)
			title_camera.position = _base_cam_pos + Vector2(
				randf_range(-_shake_strength, _shake_strength),
				randf_range(-_shake_strength, _shake_strength)
			)
		else:
			_shake_strength = 0.0
			title_camera.position = _base_cam_pos


func _make_riveted_menu_button(label_text: String, is_extinction: bool = false) -> Button:
	var btn := Button.new()
	btn.name = "Btn_%s" % label_text.replace(" ", "_")
	btn.text = label_text
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.custom_minimum_size = Vector2(114.0, 18.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var btn_font: Font = _title_pixel_font if _title_pixel_font != null else pixel_font
	if btn_font != null:
		btn.add_theme_font_override("font", btn_font)
	btn.add_theme_font_size_override("font_size", 6)

	var norm_sb := MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze" if is_extinction else "plaque_slate_row", 16.0, 2.0, 8.0, 2.0)
	var dis_sb := MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 16.0, 2.0, 8.0, 2.0)
	var hov_sb := MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus" if is_extinction else "plaque_slate_hover", 16.0, 2.0, 8.0, 2.0)
	var active_sb := MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus" if is_extinction else "plaque_amber_selected", 16.0, 2.0, 8.0, 2.0)
	var pressed_sb := MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus" if is_extinction else "plaque_amber_selected", 16.0, 3.0, 8.0, 1.0)

	btn.add_theme_stylebox_override("normal", norm_sb)
	btn.add_theme_stylebox_override("disabled", dis_sb)
	btn.add_theme_stylebox_override("hover", hov_sb)
	btn.add_theme_stylebox_override("focus", active_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_color_override("font_color", Color("#F6C8BA") if is_extinction else COL_IVORY_TEXT)
	btn.add_theme_color_override("font_disabled_color", COL_DISABLED_TEXT)
	btn.add_theme_color_override("font_hover_color", Color("#FFE4D0") if is_extinction else COL_AMBER_BRIGHT)
	btn.add_theme_color_override("font_focus_color", Color("#FFE4D0") if is_extinction else Color("#FFF8D4"))
	btn.add_theme_color_override("font_pressed_color", COL_IVORY_TEXT)
	btn.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.02, 0.96))
	btn.add_theme_constant_override("outline_size", 1)
	return btn


static func _load_aurora_redcap_avatar() -> Texture2D:
	const AVATAR_PATH := "res://assets/ui/paleo_tech/avatar_aurora_redcap.png"
	if ResourceLoader.exists(AVATAR_PATH):
		return ResourceLoader.load(AVATAR_PATH) as Texture2D
	return _load_classic_pokeball_icon()


static func _build_bracketed_amber_cursor_tex() -> ImageTexture:
	## Crisp 11x11 pixel-art glowing ▸ pointer nested cleanly inside an engraved amber-gold bracket!
	var rows := PackedStringArray([
		"01111011110",
		"12332023321",
		"12110001121",
		"12101100121",
		"12001310021",
		"12001321021",
		"12001310021",
		"12101100121",
		"12110001121",
		"12222022221",
		"01111011110",
	])
	var pal := {
		"1": Color("#1C0E04"), # dark obsidian bracket ink
		"2": Color("#F4A236"), # warm amber gold
		"3": Color("#FFF8C8"), # glowing bright gold core
	}
	var img := Image.create(11, 11, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(11):
		for x in range(11):
			var ch := rows[y][x]
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch] as Color)
	return ImageTexture.create_from_image(img)


static func _build_ornamental_amber_diamond_tex() -> ImageTexture:
	## 9x9 carved bronze-set glowing amber diamond separator for the Save Card sub-header!
	var rows := PackedStringArray([
		"000010000",
		"000121000",
		"001232100",
		"012343210",
		"123444321",
		"012332210",
		"001222100",
		"000121000",
		"000010000",
	])
	var pal := {
		"1": Color("#2E1908"),
		"2": Color("#B87628"),
		"3": Color("#F4A236"),
		"4": Color("#FFF8CC"),
	}
	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(9):
		for x in range(9):
			var ch := rows[y][x]
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch] as Color)
	return ImageTexture.create_from_image(img)


static func _build_bronze_flank_wing_tex() -> ImageTexture:
	## Crisp pixel-art carved-bronze & molten-amber filigree wing flanking the AMBER EPOCH crest.
	var w: int = 28
	var h: int = 20
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var dark := Color("#14151A")
	var bronze := Color("#8C6239")
	var bronze_hi := Color("#BA8750")
	var amber := Color("#F4A236")
	var glint := Color("#FFE28A")
	# Tapered horizontal spearhead + top/bottom carved scroll fins pointing outward left
	for x in range(2, w):
		var cy: int = 10
		# Main central bronze rib
		img.set_pixel(x, cy - 2, dark)
		img.set_pixel(x, cy + 2, dark)
		img.set_pixel(x, cy - 1, bronze_hi if x > 10 else bronze)
		img.set_pixel(x, cy, amber if x > 14 else bronze)
		img.set_pixel(x, cy + 1, bronze.darkened(0.25))
	# Glowing amber diamond gem at inner anchor (right side of left wing)
	for dy in range(-3, 4):
		var span := 3 - absi(dy)
		for dx in range(-span, span + 1):
			var px := 23 + dx
			var py := 10 + dy
			if px >= 0 and px < w and py >= 0 and py < h:
				if absi(dx) == span or absi(dy) == 3:
					img.set_pixel(px, py, dark)
				elif dy < 0:
					img.set_pixel(px, py, glint)
				else:
					img.set_pixel(px, py, amber)
	# Swept upper & lower bronze feather barbs
	for step in range(9):
		var px := 18 - step
		var py_top := 6 - int(step / 3)
		var py_bot := 14 + int(step / 3)
		if px >= 4:
			img.set_pixel(px, py_top, bronze_hi)
			img.set_pixel(px, py_top - 1, dark)
			img.set_pixel(px, py_bot, bronze)
			img.set_pixel(px, py_bot + 1, dark)
	# Outer spear tip glint
	img.set_pixel(1, 10, dark)
	img.set_pixel(2, 10, glint)
	return ImageTexture.create_from_image(img)


static func _load_classic_pokeball_icon() -> Texture2D:
	var pb_tex := PokeBallDatabase.get_ball_icon("poke_ball", 12, false)
	if pb_tex != null:
		return pb_tex
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(12):
		for x in range(12):
			var d := Vector2(float(x) - 5.5, float(y) - 5.5).length()
			if d <= 5.2:
				if d > 4.2 or absi(y - 5) <= 0 and (d > 1.8):
					img.set_pixel(x, y, Color("#14151A"))
				elif d <= 1.6:
					img.set_pixel(x, y, Color("#FFF7E4"))
				elif y < 5:
					img.set_pixel(x, y, Color("#E04538"))
				else:
					img.set_pixel(x, y, Color("#F2EAD3"))
	return ImageTexture.create_from_image(img)


static func _build_menu_amber_gradient_tex(border_col: Color, fill_col: Color) -> ImageTexture:
	var w: int = 146
	var h: int = 17
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var hi_col := border_col.lightened(0.28)
	var lo_col := border_col.darkened(0.36)
	for y in range(h):
		for x in range(w):
			var dx := mini(x, w - 1 - x)
			var dy := mini(y, h - 1 - y)
			if dx + dy == 0:
				continue # 1px chamfered corner cut
			if dx + dy == 1 or x == 0 or x == w - 1 or y == 0 or y == h - 1:
				img.set_pixel(x, y, hi_col if (y == 0 or x == 0) else (lo_col if y == h - 1 else border_col))
			elif x == 1 or x == w - 2:
				img.set_pixel(x, y, border_col.darkened(0.28))
			else:
				var center_glow := 1.0 - absf(float(x) / float(w - 1) - 0.5) * 1.15
				var c := fill_col.lerp(border_col, clampf(center_glow * 0.28, 0.0, 0.34))
				if y == 1:
					c = c.lightened(0.16)
				elif y == h - 2:
					c = c.darkened(0.22)
				img.set_pixel(x, y, c)
	# Glowing left & right hammered bronze rivet pips
	img.set_pixel(2, h / 2, hi_col)
	img.set_pixel(w - 3, h / 2, hi_col)
	return ImageTexture.create_from_image(img)


static func _build_volcano_glow_tex() -> GradientTexture2D:
	var gtex := GradientTexture2D.new()
	gtex.width = 128
	gtex.height = 128
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(0.5, 0.0)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.30, 0.65, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.94, 0.68, 1.0),
		Color(1.0, 0.62, 0.22, 0.58),
		Color(0.92, 0.32, 0.08, 0.18),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	gtex.gradient = grad
	return gtex


static func _build_logo_crest_aura_tex() -> GradientTexture2D:
	var gtex := GradientTexture2D.new()
	gtex.width = 128
	gtex.height = 64
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(0.5, 0.0)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 0.85, 1.0])
	grad.colors = PackedColorArray([
		Color(0.08, 0.07, 0.10, 0.42),
		Color(0.14, 0.09, 0.08, 0.24),
		Color(0.04, 0.04, 0.07, 0.06),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	gtex.gradient = grad
	return gtex


static func _build_caldera_ember_dot_tex() -> ImageTexture:
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.set_pixel(0, 0, Color(1.0, 0.98, 0.82, 1.0))
	img.set_pixel(1, 0, Color(1.0, 0.82, 0.36, 0.85))
	img.set_pixel(0, 1, Color(1.0, 0.76, 0.30, 0.85))
	img.set_pixel(1, 1, Color(0.96, 0.46, 0.14, 0.62))
	return ImageTexture.create_from_image(img)


static func _build_ember_spark_tex() -> ImageTexture:
	var img := Image.create(3, 3, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	img.set_pixel(1, 0, Color(1.0, 0.88, 0.48, 0.72))
	img.set_pixel(0, 1, Color(1.0, 0.88, 0.48, 0.72))
	img.set_pixel(1, 1, Color(1.0, 0.98, 0.85, 1.0))
	img.set_pixel(2, 1, Color(1.0, 0.88, 0.48, 0.72))
	img.set_pixel(1, 2, Color(1.0, 0.65, 0.25, 0.72))
	return ImageTexture.create_from_image(img)


static func _build_fallback_dusk_tex() -> ImageTexture:
	var img := Image.create(384, 240, false, Image.FORMAT_RGBA8)
	for y in range(240):
		var t := float(y) / 239.0
		var col := Color("#1B1932").lerp(Color("#9A4A38"), clampf(t * 1.4, 0.0, 1.0)) if y < 126 else Color("#24243B").lerp(Color("#12131C"), (t - 0.5) * 2.0)
		for x in range(384):
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _generate_fallback_cursor_tex() -> ImageTexture:
	var img := Image.create(8, 9, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y in range(1, 8):
		var span := mini(y, 8 - y)
		for x in range(1, mini(7, 1 + span * 2)):
			img.set_pixel(x, y, COL_AMBER_FOCUS)
	return ImageTexture.create_from_image(img)


static func _generate_fallback_empty_orb_tex() -> ImageTexture:
	var img := Image.create(14, 14, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y in range(14):
		for x in range(14):
			var d := Vector2(float(x) - 6.5, float(y) - 6.5).length()
			if d <= 5.5:
				if d <= 1.8:
					img.set_pixel(x, y, Color(0.68, 0.56, 0.36, 0.85))
				elif absf(float(y) - 6.5) <= 0.8:
					img.set_pixel(x, y, Color(0.10, 0.11, 0.15, 0.90))
				elif y < 7:
					img.set_pixel(x, y, Color(0.45, 0.38, 0.26, 0.75))
				else:
					img.set_pixel(x, y, Color(0.25, 0.27, 0.34, 0.70))
	return ImageTexture.create_from_image(img)


func _make_dialog_button(label_text: String, is_primary: bool) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(0.0, 20.0)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var btn_font: Font = _title_pixel_font if _title_pixel_font != null else pixel_font
	if btn_font != null:
		btn.add_theme_font_override("font", btn_font)
	btn.add_theme_font_size_override("font_size", 7)
	btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze" if is_primary else "plaque_slate_row", 8.0, 3.0, 8.0, 3.0))
	btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus" if is_primary else "plaque_slate_hover", 8.0, 3.0, 8.0, 3.0))
	btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus" if is_primary else "plaque_amber_selected", 8.0, 3.0, 8.0, 3.0))
	btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus" if is_primary else "plaque_amber_selected", 8.0, 4.0, 8.0, 2.0))
	btn.add_theme_color_override("font_color", COL_IVORY_TEXT)
	btn.add_theme_color_override("font_focus_color", COL_AMBER_BRIGHT)
	return btn


func _make_style(bg: Color, border: Color, border_w: int, pad: int, radius: int = 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.anti_aliasing = false
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s


func _style_label(
	lbl: Label,
	size: int,
	color: Color,
	outline_col: Color = Color(0.02, 0.03, 0.06, 0.92),
	outline_px: int = 2,
	use_bold_title_font: bool = false
) -> void:
	var target_font: Font = _title_pixel_font if (use_bold_title_font and _title_pixel_font != null) else (_body_pixel_font if _body_pixel_font != null else pixel_font)
	if target_font != null:
		lbl.add_theme_font_override("font", target_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", outline_col)
	lbl.add_theme_constant_override("outline_size", outline_px)


static func _build_clean_bold_pixel_font() -> Font:
	## Uncompressed crisp pixel-sharp bold font (wdth=100, variation_embolden=0.0) for uniform kerning.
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


static func _build_clean_body_pixel_font() -> Font:
	## Uncompressed crisp pixel-sharp body font (wdth=100, variation_embolden=0.0) for uniform kerning.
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


static func _generate_procedural_logo_texture() -> ImageTexture:
	var w: int = 236
	var h: int = 54
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y in range(4, h - 4):
		var t := float(y - 4) / float(h - 8)
		var inset := absi(y - h / 2) / 3
		for x in range(8 + inset, w - 8 - inset):
			var is_border := (y <= 6 or y >= h - 7 or x <= 10 + inset or x >= w - 11 - inset)
			if is_border:
				img.set_pixel(x, y, Color(0.92, 0.72, 0.30) if (y < h / 2) else Color(0.76, 0.54, 0.22))
			else:
				img.set_pixel(x, y, Color(0.11, 0.12, 0.17).lerp(Color(0.06, 0.07, 0.10), t))
	return ImageTexture.create_from_image(img)


class _MascotHaloStage extends Node2D:
	var prime_sovereign_active: bool = false
	var fusion_helix_active: bool = false

	func set_mascot_texture(_tex: Texture2D) -> void:
		pass


class _PaleoTechPlaqueTrim extends Node2D:
	## Ornate carved-bronze flanking diamond finials & inner gilded trim for the PRESS ANY KEY plaque.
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
		if w < 30.0 or h < 12.0:
			return
		var cy: float = floorf(h * 0.5)
		var gold := Color("#F4A236")
		var glint := Color("#FFE28A")
		var bronze := Color("#8C6239")
		var dark := Color("#2B1C0E")
		# Top & bottom subtle gilded center accent bars hugging the outer 9-slice rim
		draw_line(Vector2(18.0, 2.5), Vector2(w - 18.0, 2.5), Color(1.0, 0.88, 0.56, 0.36), 1.0)
		draw_line(Vector2(18.0, h - 2.5), Vector2(w - 18.0, h - 2.5), Color(0.55, 0.38, 0.22, 0.52), 1.0)
		# Left & right hammered amber diamond studs flanking the prompt text cleanly inside the side margin
		for sx: float in [8.5, w - 8.5]:
			var pts := PackedVector2Array([
				Vector2(sx, cy - 3.0),
				Vector2(sx + 3.0, cy),
				Vector2(sx, cy + 3.0),
				Vector2(sx - 3.0, cy),
			])
			draw_colored_polygon(pts, dark)
			var inner := PackedVector2Array([
				Vector2(sx, cy - 2.0),
				Vector2(sx + 2.0, cy),
				Vector2(sx, cy + 2.0),
				Vector2(sx - 2.0, cy),
			])
			draw_colored_polygon(inner, gold)
			draw_rect(Rect2(sx - 0.5, cy - 1.0, 1.0, 1.0), glint)
			var dir := 1.0 if sx < w * 0.5 else -1.0
			draw_line(Vector2(sx + dir * 4.0, cy), Vector2(sx + dir * 6.0, cy), bronze, 1.0)


class _PaleoTechFrameFiligree extends Node2D:
	## Etched bronze L-brackets, subtle paleo-tech tick notches & corner glint studs over 9-slice panels.
	var accent_gold: bool = false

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
		if w < 36.0 or h < 28.0:
			return
		var trim := Color("#F4A236") if accent_gold else Color("#B8894F")
		var hi := Color("#FFE28A")
		var dim := Color(0.549, 0.384, 0.224, 0.65)
		# Etched outer-corner L-brackets hugging right inside the 2px chamfer
		var arm := 11.0
		for br: Array in [
			[Vector2(3.5, 3.5), Vector2(3.5 + arm, 3.5), Vector2(3.5, 3.5 + arm)],
			[Vector2(w - 3.5, 3.5), Vector2(w - 3.5 - arm, 3.5), Vector2(w - 3.5, 3.5 + arm)],
			[Vector2(3.5, h - 3.5), Vector2(3.5 + arm, h - 3.5), Vector2(3.5, h - 3.5 - arm)],
			[Vector2(w - 3.5, h - 3.5), Vector2(w - 3.5 - arm, h - 3.5), Vector2(w - 3.5, h - 3.5 - arm)],
		]:
			draw_line(br[0] as Vector2, br[1] as Vector2, trim, 1.0)
			draw_line(br[0] as Vector2, br[2] as Vector2, trim, 1.0)
		# Centered top & bottom gilded notch pip
		var cx: float = floorf(w * 0.5)
		draw_line(Vector2(cx - 10.0, 2.5), Vector2(cx + 10.0, 2.5), dim, 1.0)
		draw_rect(Rect2(cx - 1.0, 1.5, 2.0, 2.0), hi if accent_gold else trim)
		draw_line(Vector2(cx - 10.0, h - 2.5), Vector2(cx + 10.0, h - 2.5), dim, 1.0)
		draw_rect(Rect2(cx - 1.0, h - 3.5, 2.0, 2.0), trim)


class _PaleoTechDividerBar extends Control:
	## Carved bronze horizontal separator with glowing central amber diamond gem & end rivets.
	func _draw() -> void:
		var w := size.x
		var cy: float = floorf(size.y * 0.5)
		if w < 24.0:
			return
		var cx: float = floorf(w * 0.5)
		var bronze := Color("#8C6239")
		var bronze_hi := Color("#B8894F")
		var amber := Color("#F4A236")
		var glint := Color("#FFE28A")
		draw_line(Vector2(2.0, cy), Vector2(cx - 5.0, cy), bronze, 1.0)
		draw_line(Vector2(cx + 5.0, cy), Vector2(w - 2.0, cy), bronze, 1.0)
		draw_line(Vector2(6.0, cy - 1.0), Vector2(cx - 6.0, cy - 1.0), Color(bronze_hi.r, bronze_hi.g, bronze_hi.b, 0.35), 1.0)
		draw_line(Vector2(cx + 6.0, cy - 1.0), Vector2(w - 6.0, cy - 1.0), Color(bronze_hi.r, bronze_hi.g, bronze_hi.b, 0.35), 1.0)
		# End bronze pins
		draw_rect(Rect2(1.0, cy - 1.0, 2.0, 2.0), bronze_hi)
		draw_rect(Rect2(w - 3.0, cy - 1.0, 2.0, 2.0), bronze_hi)
		# Central glowing amber diamond gem
		var dpts := PackedVector2Array([
			Vector2(cx, cy - 2.5),
			Vector2(cx + 3.0, cy),
			Vector2(cx, cy + 2.5),
			Vector2(cx - 3.0, cy),
		])
		draw_colored_polygon(dpts, amber)
		draw_rect(Rect2(cx - 0.5, cy - 1.0, 1.0, 1.0), glint)
