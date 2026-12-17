class_name TitleScreen
extends Node2D

## Gen 5 (Black 2 & White 2) Paleo-Tech Animated Title Screen & Main Menu Overlay.
## Features continuous 2.5D volcanic/storm-glass parallax, rotating holographic mascot HUD ring,
## TRANS_BACK logo slam + micro-shake, 3.5s metallic diagonal shine shader (logo_shine.gdshader),
## Press Start pulse + DS/sci-fi chime, Holographic Continue Card, New Game confirmation dialog,
## and TrainerSettings overlay integration.

signal start_prompt_confirmed
signal menu_opened
signal continue_selected(target_scene: String)
signal new_game_started(target_scene: String)
signal settings_opened
signal quit_requested

const VIEW_W: float = 384.0
const VIEW_H: float = 240.0
const LOGO_SHINE_SHADER_PATH: String = "res://ui/logo_shine.gdshader"

enum ScreenState { PRESS_START, MAIN_MENU, CONFIRM_OVERWRITE, SETTINGS_OPEN, TRANSITIONING }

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
var _focus_cursor: Label = null
var title_ui: CanvasLayer = null

var _logo_anchor: Control = null
var _logo_rect: TextureRect = null
var _logo_shader_mat: ShaderMaterial = null
var _press_start_label: Label = null
var _menu_overlay: Control = null
var _continue_card: PanelContainer = null
var _continue_btn: Button = null
var _new_game_btn: Button = null
var _settings_btn: Button = null
var _medals_btn: Button = null
var _how_to_play_btn: Button = null
var _quit_btn: Button = null
var _overwrite_dialog: PanelContainer = null
var _overwrite_confirm_btn: Button = null
var _overwrite_cancel_btn: Button = null
var _entry_flash: ColorRect = null
var _sovereign_banner: PanelContainer = null
var _has_prime_sovereign_star: bool = false
var _has_fusion_helix_aura: bool = false
var _active_settings: TrainerSettingsPopup = null
var _active_manual: BattleManualPopup = null
var _active_medals: EpochMedalsPopup = null

var _state: ScreenState = ScreenState.PRESS_START
var _elapsed: float = 0.0
var _shake_strength: float = 0.0
var _base_cam_pos: Vector2 = Vector2(192.0, 120.0)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_structure()
	if AudioManager != null:
		AudioManager.enter_scenario("TITLE_SCREEN")
	if start_in_main_menu:
		_entry_flash.color.a = 0.0
		_logo_anchor.modulate.a = 1.0
		_logo_anchor.scale = Vector2(0.74, 0.74)
		_logo_anchor.position.y = 32.0
		confirm_press_start()
	else:
		_play_entry_sequence()


func _ensure_structure() -> void:
	# 1. Camera2D for micro-shake on logo slam
	title_camera = get_node_or_null("TitleCamera") as Camera2D
	if title_camera == null:
		title_camera = Camera2D.new()
		title_camera.name = "TitleCamera"
		add_child(title_camera)
	title_camera.position = _base_cam_pos
	title_camera.enabled = true
	title_camera.make_current()

	# 2. Continuous slow-scrolling 2.5D volcanic & storm-glass parallax (uses key art title_backdrop.png)
	var default_backdrop := sky_backdrop_texture
	if default_backdrop == null and ResourceLoader.exists("res://assets/ui/title_backdrop.png"):
		default_backdrop = ResourceLoader.load("res://assets/ui/title_backdrop.png") as Texture2D

	title_parallax = get_node_or_null("TitleParallax") as ParallaxBackground
	if title_parallax == null:
		title_parallax = ParallaxBackground.new()
		title_parallax.name = "TitleParallax"
		add_child(title_parallax)
	title_parallax.layer = -10
	_ensure_scrolling_layer("VolcanicSkyLayer", Vector2(0.18, 0.0), "sky", default_backdrop)
	if default_backdrop == null:
		_ensure_scrolling_layer("StormTowersLayer", Vector2(0.55, 0.0), "towers", towers_backdrop_texture)
		_ensure_scrolling_layer("BasaltRidgeLayer", Vector2(1.0, 0.0), "ridge", null)

	# 3. Drifting Volcanic Embers + Cyan Holographic Data Motes
	_ensure_particles("EmberParticles", Vector2(192.0, 236.0), Color(1.0, 0.54, 0.16, 0.90), 28, Vector2(-0.25, -1.0))
	_ensure_particles("DataMoteParticles", Vector2(192.0, 228.0), Color(0.20, 0.94, 1.0, 0.72), 22, Vector2(0.0, -1.0))

	# 4. Centerpiece Animated Legendary Art + Rotating Holographic HUD Ring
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
	mascot_stage.z_index = 4
	var default_mascot := mascot_texture
	if default_mascot == null and ResourceLoader.exists("res://assets/ui/title_legendary_art.png"):
		default_mascot = ResourceLoader.load("res://assets/ui/title_legendary_art.png") as Texture2D
	if default_mascot == null:
		default_mascot = BW2SpriteAtlas.get_species_texture("ignition_fossil")
	mascot_stage.set_mascot_texture(default_mascot)

	# Mount live 3D HD-2D Orbiting Backdrop Stage (keep legacy nodes valid but hidden so 3D shines through)
	title_parallax.visible = false
	mascot_stage.visible = false
	for p_n in ["EmberParticles", "DataMoteParticles"]:
		var pn := get_node_or_null(p_n)
		if pn is CanvasItem:
			(pn as CanvasItem).visible = false
	if not is_instance_valid(hd2d_stage):
		hd2d_stage = HD2DFrontendStage.new()
		hd2d_stage.name = "HD2DTitleStage"
		add_child(hd2d_stage)
		hd2d_stage.setup_stage("title")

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
		ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
		ui_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		title_ui.add_child(ui_root)

	_build_logo_block(ui_root)
	_build_press_start_prompt(ui_root)
	_build_sovereign_banner(ui_root)
	_build_main_menu_overlay(ui_root)
	_sync_postgame_title_decor()
	_build_overwrite_confirm_dialog(ui_root)

	# Entry White Flash Overlay
	_entry_flash = ui_root.get_node_or_null("EntryFlashRect") as ColorRect
	if _entry_flash == null:
		_entry_flash = ColorRect.new()
		_entry_flash.name = "EntryFlashRect"
		ui_root.add_child(_entry_flash)
	_entry_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_entry_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_entry_flash.z_index = 50
	_entry_flash.color = Color(1.0, 1.0, 1.0, 1.0 if GameState.title_entry_white_flash else 0.0)


func _ensure_scrolling_layer(layer_name: String, scale_vec: Vector2, kind: String, tex_override: Texture2D) -> ParallaxLayer:
	var layer := title_parallax.get_node_or_null(layer_name) as ParallaxLayer
	if layer == null:
		layer = ParallaxLayer.new()
		layer.name = layer_name
		title_parallax.add_child(layer)
	layer.motion_scale = scale_vec
	layer.motion_mirroring = Vector2(384.0, 0.0)
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var vis := layer.get_node_or_null("Visual") as _TitleParallaxPlane
	if vis == null:
		vis = _TitleParallaxPlane.new()
		vis.name = "Visual"
		layer.add_child(vis)
	vis.plane_kind = kind
	vis.override_texture = tex_override
	vis.sync_override()
	return layer


func _ensure_particles(p_name: String, pos: Vector2, col: Color, amount: int, dir: Vector2) -> void:
	var p := get_node_or_null(p_name) as CPUParticles2D
	if p == null:
		p = CPUParticles2D.new()
		p.name = p_name
		add_child(p)
	p.position = pos
	p.z_index = 3
	p.amount = amount
	p.lifetime = 3.2
	p.preprocess = 1.4
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(200.0, 8.0)
	p.direction = dir
	p.spread = 16.0
	p.gravity = Vector2(0.0, -12.0)
	p.initial_velocity_min = 14.0
	p.initial_velocity_max = 36.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 2.8
	p.color = col
	p.emitting = true


func _build_logo_block(parent: Control) -> void:
	_logo_anchor = parent.get_node_or_null("LogoAnchor") as Control
	if _logo_anchor == null:
		_logo_anchor = Control.new()
		_logo_anchor.name = "LogoAnchor"
		parent.add_child(_logo_anchor)
	_logo_anchor.position = Vector2(VIEW_W * 0.5, 48.0)
	_logo_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE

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
	var logo_sz := Vector2(256.0, 72.0)
	_logo_rect.size = logo_sz
	_logo_rect.position = -logo_sz * 0.5
	_logo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Periodic 3.5s Metallic Diagonal Specular Shine ShaderMaterial
	var shine_shader := load(LOGO_SHINE_SHADER_PATH) as Shader
	if shine_shader != null:
		_logo_shader_mat = ShaderMaterial.new()
		_logo_shader_mat.shader = shine_shader
		_logo_shader_mat.set_shader_parameter("sweep_period", 3.5)
		_logo_shader_mat.set_shader_parameter("sweep_duration", 0.68)
		_logo_shader_mat.set_shader_parameter("shine_color", Color(1.0, 0.94, 0.72, 1.0))
		_logo_rect.material = _logo_shader_mat

	# Crisp pixel subtitle beneath emblem
	var sub := _logo_anchor.get_node_or_null("LogoSubtitle") as Label
	if sub == null:
		sub = Label.new()
		sub.name = "LogoSubtitle"
		_logo_anchor.add_child(sub)
	sub.text = "MESOZOIC PALEO-TECH EDITION"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.position = Vector2(-110.0, 26.0)
	sub.size = Vector2(220.0, 14.0)
	_style_label(sub, 6, Color(0.75, 0.96, 1.0))


func _build_press_start_prompt(parent: Control) -> void:
	_press_start_label = parent.get_node_or_null("PressStartLabel") as Label
	if _press_start_label == null:
		_press_start_label = Label.new()
		_press_start_label.name = "PressStartLabel"
		parent.add_child(_press_start_label)
	_press_start_label.text = "PRESS START / ENTER"
	_press_start_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_press_start_label.position = Vector2(42.0, 212.0)
	_press_start_label.size = Vector2(300.0, 18.0)
	_style_label(_press_start_label, 10, Color(1.0, 0.92, 0.44))


func _build_main_menu_overlay(parent: Control) -> void:
	_menu_overlay = parent.get_node_or_null("MainMenuOverlay") as Control
	if _menu_overlay == null:
		_menu_overlay = Control.new()
		_menu_overlay.name = "MainMenuOverlay"
		parent.add_child(_menu_overlay)
	_menu_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_overlay.visible = false
	_menu_overlay.modulate.a = 0.0

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.08, 0.48)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_overlay.add_child(dim)

	var menu_vbox := VBoxContainer.new()
	menu_vbox.name = "MenuStack"
	menu_vbox.position = Vector2(30.0, 68.0)
	menu_vbox.size = Vector2(324.0, 162.0)
	menu_vbox.add_theme_constant_override("separation", 5)
	_menu_overlay.add_child(menu_vbox)

	# 1. Holographic Continue Card (populated dynamically if GameState.has_save_file())
	_continue_card = PanelContainer.new()
	_continue_card.name = "ContinueCard"
	_continue_card.add_theme_stylebox_override(
		"panel",
		_make_style(Color(0.06, 0.10, 0.17, 0.94), Color(0.18, 0.92, 0.98), 2, 6)
	)
	menu_vbox.add_child(_continue_card)

	# 2. Vertical Gen 5 Command Buttons
	var btn_stack := VBoxContainer.new()
	btn_stack.name = "CommandButtons"
	btn_stack.add_theme_constant_override("separation", 4)
	menu_vbox.add_child(btn_stack)

	_continue_btn = _make_menu_button("▶  CONTINUE ADVENTURE", Color(0.10, 0.20, 0.30), Color(0.20, 0.94, 1.0))
	_continue_btn.pressed.connect(_on_continue_pressed)
	btn_stack.add_child(_continue_btn)

	_new_game_btn = _make_menu_button("NEW GAME", Color(0.12, 0.15, 0.24), Color(0.98, 0.72, 0.24))
	_new_game_btn.pressed.connect(_on_new_game_pressed)
	btn_stack.add_child(_new_game_btn)

	var lower_row := HBoxContainer.new()
	lower_row.add_theme_constant_override("separation", 4)
	btn_stack.add_child(lower_row)

	_medals_btn = _make_menu_button("MEDALS", Color(0.16, 0.13, 0.08), Color(1.0, 0.78, 0.24))
	_medals_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_medals_btn.pressed.connect(_on_medals_pressed)
	lower_row.add_child(_medals_btn)

	_how_to_play_btn = _make_menu_button("GUIDE", Color(0.10, 0.20, 0.28), Color(0.22, 0.94, 0.92))
	_how_to_play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_how_to_play_btn.pressed.connect(_on_how_to_play_pressed)
	lower_row.add_child(_how_to_play_btn)

	_settings_btn = _make_menu_button("OPTIONS", Color(0.11, 0.15, 0.22), Color(0.45, 0.76, 0.96))
	_settings_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_btn.pressed.connect(_on_settings_pressed)
	lower_row.add_child(_settings_btn)

	_quit_btn = _make_menu_button("QUIT", Color(0.20, 0.11, 0.14), Color(0.92, 0.36, 0.40))
	_quit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quit_btn.pressed.connect(_on_quit_pressed)
	lower_row.add_child(_quit_btn)

	# Animated golden BW2 focus cursor arrow tracking active Main Menu card
	_focus_cursor = Label.new()
	_focus_cursor.name = "MenuCursorArrow"
	_focus_cursor.text = "▶"
	_focus_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_focus_cursor.z_index = 25
	_style_label(_focus_cursor, 9, Color(1.0, 0.88, 0.28))
	_menu_overlay.add_child(_focus_cursor)


func _build_overwrite_confirm_dialog(parent: Control) -> void:
	_overwrite_dialog = PanelContainer.new()
	_overwrite_dialog.name = "OverwriteConfirmPopup"
	_overwrite_dialog.visible = false
	_overwrite_dialog.z_index = 35
	_overwrite_dialog.position = Vector2(72.0, 82.0)
	_overwrite_dialog.size = Vector2(240.0, 84.0)
	_overwrite_dialog.add_theme_stylebox_override(
		"panel",
		_make_style(Color(0.08, 0.09, 0.15, 0.98), Color(1.0, 0.56, 0.24), 2, 8)
	)
	parent.add_child(_overwrite_dialog)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_overwrite_dialog.add_child(vbox)

	var warn_lbl := Label.new()
	warn_lbl.text = "OVERWRITE EXISTING SAVE?"
	warn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(warn_lbl, 9, Color(1.0, 0.76, 0.30))
	vbox.add_child(warn_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "Current trainer progress & Paleodex data will be cleared."
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(sub_lbl, 7, Color(0.84, 0.90, 0.98))
	vbox.add_child(sub_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	vbox.add_child(btn_row)

	_overwrite_confirm_btn = _make_menu_button("OVERWRITE", Color(0.32, 0.12, 0.14), Color(1.0, 0.42, 0.36))
	_overwrite_confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overwrite_confirm_btn.pressed.connect(_confirm_overwrite_new_game)
	btn_row.add_child(_overwrite_confirm_btn)

	_overwrite_cancel_btn = _make_menu_button("CANCEL", Color(0.12, 0.16, 0.24), Color(0.45, 0.85, 0.98))
	_overwrite_cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overwrite_cancel_btn.pressed.connect(_cancel_overwrite_dialog)
	btn_row.add_child(_overwrite_cancel_btn)


func _play_entry_sequence() -> void:
	# Logo slam with TRANS_BACK scale bounce + micro-camera shake
	_logo_anchor.scale = Vector2(1.55, 1.55)
	_logo_anchor.modulate.a = 0.0
	var entry_tween := create_tween()

	if GameState.title_entry_white_flash:
		GameState.title_entry_white_flash = false
		_entry_flash.color = Color(1.0, 1.0, 1.0, 1.0)
		entry_tween.tween_property(_entry_flash, "color:a", 0.0, 0.42).set_trans(Tween.TRANS_SINE)

	entry_tween.parallel().tween_property(_logo_anchor, "modulate:a", 1.0, 0.18)
	entry_tween.parallel().tween_property(_logo_anchor, "scale", Vector2.ONE, 0.44).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	entry_tween.tween_callback(func() -> void:
		_shake_strength = 4.5
		BattleSFX.play_cue("parry", self)
	)


func _build_sovereign_banner(parent: Control) -> void:
	_sovereign_banner = parent.get_node_or_null("PrimeSovereignBadge") as PanelContainer
	if _sovereign_banner == null:
		_sovereign_banner = PanelContainer.new()
		_sovereign_banner.name = "PrimeSovereignBadge"
		_sovereign_banner.position = Vector2(104.0, 4.0)
		_sovereign_banner.size = Vector2(176.0, 15.0)
		_sovereign_banner.add_theme_stylebox_override("panel", _make_style(Color(0.14, 0.10, 0.04, 0.94), Color(1.0, 0.84, 0.24), 1, 2))
		var lbl := Label.new()
		lbl.name = "SovereignLabel"
		lbl.text = "★ PRIME SOVEREIGN • FUSION HELIX ★"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_label(lbl, 6, Color(1.0, 0.92, 0.42))
		_sovereign_banner.add_child(lbl)
		parent.add_child(_sovereign_banner)
	_sovereign_banner.visible = false


func _sync_postgame_title_decor() -> void:
	var preview: Dictionary = GameState.get_save_preview(save_file_path)
	var is_sov: bool = GameState.is_prime_sovereign or bool(preview.get("is_prime_sovereign", false))
	var has_helix: bool = is_sov or GameState.is_fusion_region_unlocked() or bool(preview.get("fusion_region_unlocked", false))
	_has_prime_sovereign_star = is_sov
	_has_fusion_helix_aura = has_helix
	if is_instance_valid(_sovereign_banner):
		_sovereign_banner.visible = is_sov
	if is_instance_valid(mascot_stage):
		mascot_stage.prime_sovereign_active = is_sov
		mascot_stage.fusion_helix_active = has_helix
		mascot_stage.queue_redraw()


func has_prime_sovereign_badge() -> bool:
	return _has_prime_sovereign_star


func has_fusion_helix_aura() -> bool:
	return _has_fusion_helix_aura


func _refresh_continue_card() -> void:
	_sync_postgame_title_decor()
	for child in _continue_card.get_children():
		child.queue_free()

	var has_save := GameState.has_save_file(save_file_path)
	_continue_card.visible = has_save
	_continue_btn.visible = has_save

	if not has_save:
		return

	var preview: Dictionary = GameState.get_save_preview(save_file_path)
	var card_vbox := VBoxContainer.new()
	card_vbox.add_theme_constant_override("separation", 3)
	_continue_card.add_child(card_vbox)

	# Subtle top inner highlight accent line
	var highlight_bar := ColorRect.new()
	highlight_bar.custom_minimum_size = Vector2(0.0, 1.5)
	highlight_bar.color = Color(1.0, 0.78, 0.26, 0.85)
	card_vbox.add_child(highlight_bar)

	# Header Row: Trainer Name + Playtime
	var top_row := HBoxContainer.new()
	card_vbox.add_child(top_row)

	var name_lbl := Label.new()
	var sov_star := "★ " if bool(preview.get("is_prime_sovereign", false)) else ""
	var mode_tag := "  [EXTINCTION]" if bool(preview.get("is_extinction_mode", false)) else ""
	name_lbl.text = "%sTRAINER: %s%s" % [sov_star, str(preview.get("trainer_name", "SCOUT")).to_upper(), mode_tag]
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(name_lbl, 8, Color(1.0, 0.54, 0.36) if bool(preview.get("is_extinction_mode", false)) else Color(1.0, 0.90, 0.42))
	top_row.add_child(name_lbl)

	var time_lbl := Label.new()
	time_lbl.text = "TIME %s" % str(preview.get("playtime_formatted", "00:00"))
	_style_label(time_lbl, 8, Color(0.45, 0.96, 1.0))
	top_row.add_child(time_lbl)

	# Stats Row: Cleared Emblems (X/8) + Paleodex Caught
	var stats_lbl := Label.new()
	stats_lbl.text = "EMBLEMS: %d / %d    |    PALEODEX CAUGHT: %d" % [
		int(preview.get("trials_cleared", preview.get("cleared_trials", 0))),
		int(preview.get("total_trials", 8)),
		int(preview.get("paleodex_caught", 0)),
	]
	_style_label(stats_lbl, 7, Color(0.86, 0.93, 1.0))
	card_vbox.add_child(stats_lbl)

	# Mini Party Species Badges/Icons Row
	var party_row := HBoxContainer.new()
	party_row.add_theme_constant_override("separation", 4)
	card_vbox.add_child(party_row)

	var party_list: Array = preview.get("party_species", [])
	for idx in range(mini(6, party_list.size())):
		var entry: Dictionary = party_list[idx] as Dictionary
		var sp_id := str(entry.get("species_id", "kindlony"))
		var lv := int(entry.get("level", 1))
		var shiny := bool(entry.get("is_shiny", false))

		var pill := PanelContainer.new()
		var border_col := Color(1.0, 0.84, 0.30) if shiny else Color(0.24, 0.72, 0.88)
		pill.add_theme_stylebox_override("panel", _make_style(Color(0.10, 0.14, 0.22), border_col, 1, 2))
		party_row.add_child(pill)

		var p_hbox := HBoxContainer.new()
		p_hbox.add_theme_constant_override("separation", 2)
		pill.add_child(p_hbox)

		var icon := TextureRect.new()
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.texture = BW2SpriteAtlas.get_species_texture(sp_id)
		icon.custom_minimum_size = Vector2(20.0, 20.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		p_hbox.add_child(icon)

		var lv_lbl := Label.new()
		lv_lbl.text = "%s%d" % ["★" if shiny else "L", lv]
		_style_label(lv_lbl, 6, Color(1.0, 0.90, 0.44) if shiny else Color(0.84, 0.94, 1.0))
		p_hbox.add_child(lv_lbl)


func _unhandled_input(event: InputEvent) -> void:
	if _state == ScreenState.PRESS_START:
		var pressed := event.is_action_pressed("ui_accept")
		if not pressed and event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			pressed = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
		if pressed:
			get_viewport().set_input_as_handled()
			confirm_press_start()
	elif _state == ScreenState.CONFIRM_OVERWRITE:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_cancel_overwrite_dialog()


func confirm_press_start() -> void:
	if _state != ScreenState.PRESS_START:
		return
	_state = ScreenState.MAIN_MENU
	_play_start_chime()
	start_prompt_confirmed.emit()

	# Flash prompt briskly, slide logo upward, soften HD-2D DoF blur, and reveal Gen 5 Main Menu
	_refresh_continue_card()
	if is_instance_valid(hd2d_stage):
		hd2d_stage.set_menu_blur(true)
	if is_instance_valid(_logo_anchor):
		var sub_lbl := _logo_anchor.get_node_or_null("LogoSubtitle") as Label
		if sub_lbl != null:
			sub_lbl.visible = false
	_menu_overlay.visible = true
	_menu_overlay.modulate.a = 0.0

	var tween := create_tween()
	tween.tween_property(_press_start_label, "modulate", Color(2.0, 2.0, 2.0, 1.0), 0.06)
	tween.tween_property(_press_start_label, "modulate:a", 0.0, 0.14)
	tween.parallel().tween_property(_logo_anchor, "position:y", 34.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_logo_anchor, "scale", Vector2(0.76, 0.76), 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_menu_overlay, "modulate:a", 1.0, 0.26).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void:
		_press_start_label.visible = false
		if _continue_btn.visible:
			_continue_btn.grab_focus()
		else:
			_new_game_btn.grab_focus()
		menu_opened.emit()
	)


func _play_start_chime() -> void:
	if is_inside_tree():
		BattleSFX.play_cue("level_up", self)
		return
	# Fallback procedural AudioStreamGenerator DS-chime when BattleSFX host isn't ready
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.15
	var ap := AudioStreamPlayer.new()
	ap.stream = gen
	add_child(ap)
	ap.play()


func _on_continue_pressed() -> void:
	if _state != ScreenState.MAIN_MENU:
		return
	if not GameState.load_game(save_file_path):
		return
	_state = ScreenState.TRANSITIONING
	BattleSFX.play_cue("confirm", self)

	var target_scene := GameState.last_saved_scene_path
	if target_scene.is_empty():
		target_scene = default_continue_scene_path
	if not GameState.last_saved_position.is_zero_approx():
		GameState.snapshot_overworld_return_state(target_scene, GameState.last_saved_position, Vector2.DOWN)

	continue_selected.emit(target_scene)
	if perform_scene_change:
		await GameState.transition_to_scene(target_scene, "", 0.26)


func _on_new_game_pressed() -> void:
	if _state != ScreenState.MAIN_MENU:
		return
	BattleSFX.play_cue("confirm", self)
	if GameState.has_save_file(save_file_path):
		_state = ScreenState.CONFIRM_OVERWRITE
		_overwrite_dialog.visible = true
		_overwrite_cancel_btn.grab_focus()
		return
	_launch_new_game(false)


func _confirm_overwrite_new_game() -> void:
	if _state != ScreenState.CONFIRM_OVERWRITE:
		return
	_overwrite_dialog.visible = false
	_launch_new_game(true)


func _cancel_overwrite_dialog() -> void:
	if _state != ScreenState.CONFIRM_OVERWRITE:
		return
	BattleSFX.play_cue("cancel", self)
	_overwrite_dialog.visible = false
	_state = ScreenState.MAIN_MENU
	_new_game_btn.grab_focus()


func _launch_new_game(delete_existing_save: bool) -> void:
	_state = ScreenState.TRANSITIONING
	BattleSFX.play_cue("confirm", self)
	GameState.reset_for_new_game(delete_existing_save, save_file_path)
	new_game_started.emit(new_game_scene_path)
	if perform_scene_change and not new_game_scene_path.is_empty():
		await GameState.transition_to_scene(new_game_scene_path, "", 0.28)


func _on_settings_pressed() -> void:
	if _state != ScreenState.MAIN_MENU or is_instance_valid(_active_settings):
		return
	_state = ScreenState.SETTINGS_OPEN
	BattleSFX.play_cue("confirm", self)
	_active_settings = TrainerSettingsPopup.new(pixel_font)
	_active_settings.closed.connect(_on_settings_closed)
	add_child(_active_settings)
	settings_opened.emit()


func _on_settings_closed() -> void:
	_active_settings = null
	_state = ScreenState.MAIN_MENU
	if is_instance_valid(_settings_btn):
		_settings_btn.grab_focus()


func _on_medals_pressed() -> void:
	if _state != ScreenState.MAIN_MENU or is_instance_valid(_active_medals):
		return
	_state = ScreenState.SETTINGS_OPEN
	BattleSFX.play_cue("confirm", self)
	_active_medals = EpochMedalsPopup.new()
	if pixel_font != null:
		_active_medals.pixel_font = pixel_font
	_active_medals.closed.connect(_on_medals_closed)
	add_child(_active_medals)


func _on_medals_closed() -> void:
	_active_medals = null
	_state = ScreenState.MAIN_MENU
	if is_instance_valid(_medals_btn):
		_medals_btn.grab_focus()


func _on_how_to_play_pressed() -> void:
	if _state != ScreenState.MAIN_MENU or is_instance_valid(_active_manual):
		return
	_state = ScreenState.SETTINGS_OPEN
	BattleSFX.play_cue("confirm", self)
	_active_manual = BattleManualPopup.new(0, pixel_font)
	_active_manual.closed.connect(_on_how_to_play_closed)
	add_child(_active_manual)


func _on_how_to_play_closed() -> void:
	_active_manual = null
	_state = ScreenState.MAIN_MENU
	if is_instance_valid(_how_to_play_btn):
		_how_to_play_btn.grab_focus()


func _on_quit_pressed() -> void:
	if _state != ScreenState.MAIN_MENU:
		return
	BattleSFX.play_cue("cancel", self)
	quit_requested.emit()
	if allow_process_quit and is_inside_tree() and get_tree() != null:
		get_tree().quit()


func get_screen_state() -> ScreenState:
	return _state


func _process(delta: float) -> void:
	_elapsed += delta
	if is_instance_valid(title_parallax):
		title_parallax.scroll_base_offset.x -= scroll_speed * delta

	if _state == ScreenState.PRESS_START and is_instance_valid(_press_start_label):
		_press_start_label.modulate.a = 0.35 + 0.65 * absf(sin(_elapsed * 3.0))

	if _state == ScreenState.MAIN_MENU and is_instance_valid(_focus_cursor) and is_inside_tree():
		var focused := get_viewport().gui_get_focus_owner()
		if focused is Button and _menu_overlay.is_ancestor_of(focused):
			_focus_cursor.visible = true
			var r := focused.get_global_rect()
			_focus_cursor.position = Vector2(r.position.x - 10.0 + sin(_elapsed * 8.0) * 2.0, r.position.y + r.size.y * 0.5 - 6.0)
		else:
			_focus_cursor.visible = false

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


func _make_menu_button(text: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0.0, 20.0)
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 8)
	btn.add_theme_stylebox_override("normal", _make_style(bg, border.darkened(0.25), 1, 3))
	btn.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.14), border, 2, 3))
	btn.add_theme_stylebox_override("focus", _make_style(bg.lightened(0.20), Color(1.0, 0.88, 0.32), 2, 3))
	btn.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	return btn


func _make_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.anti_aliasing = false
	s.set_border_width_all(border_w)
	s.set_content_margin_all(pad)
	return s


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06))
	lbl.add_theme_constant_override("outline_size", 2)


# ==============================================================================
# Crisp Procedural Pixel-Art "AMBER EPOCH" Metallic Logo Texture (Shader-Ready)
# ==============================================================================

static func _generate_procedural_logo_texture() -> ImageTexture:
	var w: int = 236
	var h: int = 54
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	# Outer beveled metallic basalt-titanium crest banner
	for y in range(4, h - 4):
		var t := float(y - 4) / float(h - 8)
		var inset := absi(y - h / 2) / 3
		for x in range(8 + inset, w - 8 - inset):
			var is_border := (y <= 6 or y >= h - 7 or x <= 10 + inset or x >= w - 11 - inset)
			if is_border:
				var rim := Color(0.22, 0.90, 0.98) if (y < h / 2) else Color(1.0, 0.72, 0.20)
				img.set_pixel(x, y, rim)
			else:
				var body := Color(0.14, 0.17, 0.26).lerp(Color(0.07, 0.09, 0.15), t)
				img.set_pixel(x, y, body)

	# Block-pixel 5x7 font rendering of "AMBER EPOCH" in gold-amber metallic gradient
	var glyphs: Dictionary = {
		"A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
		"M": ["10001", "11011", "10101", "10001", "10001", "10001", "10001"],
		"B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
		"E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
		"R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
		"P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
		"O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
		"C": ["01111", "10000", "10000", "10000", "10000", "10000", "01111"],
		"H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
		" ": ["00000", "00000", "00000", "00000", "00000", "00000", "00000"],
	}
	var text := "AMBER EPOCH"
	var scale_px := 3
	var total_w := text.length() * (6 * scale_px) - scale_px
	var start_x := (w - total_w) / 2
	var start_y := 16

	for ci in range(text.length()):
		var ch := text.substr(ci, 1)
		var rows: Array = glyphs.get(ch, glyphs[" "]) as Array
		var is_second_word := ci >= 6
		for ry in range(rows.size()):
			var row_str := str(rows[ry])
			var grad := float(ry) / 6.0
			var col := (Color(0.55, 0.96, 1.0).lerp(Color(0.18, 0.68, 0.96), grad)) if is_second_word else (Color(1.0, 0.92, 0.44).lerp(Color(0.96, 0.48, 0.16), grad))
			for rx in range(row_str.length()):
				if row_str.substr(rx, 1) == "1":
					for sy in range(scale_px):
						for sx in range(scale_px):
							var px := start_x + ci * (6 * scale_px) + rx * scale_px + sx
							var py := start_y + ry * scale_px + sy
							if px >= 0 and px < w and py >= 0 and py < h:
								img.set_pixel(px, py, col)
								if py + 1 < h and sy == scale_px - 1:
									img.set_pixel(px, py + 1, Color(0.04, 0.05, 0.08))

	return ImageTexture.create_from_image(img)


# ==============================================================================
# Live Backdrop Parallax & Rotating Mascot HUD Ring Sub-Nodes
# ==============================================================================

class _TitleParallaxPlane extends Node2D:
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
				var sx := 384.0 / sz.x
				var sy := 240.0 / sz.y
				var sc := maxf(sx, sy)
				_sprite.scale = Vector2(sc, sc)
				_sprite.position = Vector2(0.0, (240.0 - sz.y * sc) * 0.5)
			_sprite.modulate = Color(0.84, 0.86, 0.92, 1.0)
			_sprite.visible = true
		elif is_instance_valid(_sprite):
			_sprite.visible = false

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		if is_instance_valid(_sprite) and _sprite.visible:
			return
		var pulse := 0.65 + 0.35 * sin(_t * 3.0)
		match plane_kind:
			"sky":
				for y in range(0, 240, 4):
					var f := float(y) / 240.0
					var col := Color(0.04, 0.06, 0.13).lerp(Color(0.24, 0.12, 0.17), f * f)
					draw_rect(Rect2(0.0, float(y), 384.0, 5.0), col)
				# Distant volcanic ridge silhouette (seamless 384px tile)
				draw_colored_polygon(PackedVector2Array([
					Vector2(0.0, 240.0), Vector2(0.0, 152.0), Vector2(78.0, 114.0),
					Vector2(144.0, 134.0), Vector2(218.0, 96.0), Vector2(286.0, 128.0),
					Vector2(384.0, 152.0), Vector2(384.0, 240.0),
				]), Color(0.10, 0.09, 0.16))
				draw_line(Vector2(204.0, 102.0), Vector2(232.0, 102.0), Color(1.0, 0.60, 0.18, 0.80 * pulse), 2.0)
			"towers":
				for tx: float in [34.0, 124.0, 232.0, 318.0]:
					var th := 92.0 + fmod(tx * 0.7, 38.0)
					var ty := 224.0 - th
					draw_rect(Rect2(tx, ty, 30.0, th), Color(0.11, 0.15, 0.24))
					draw_rect(Rect2(tx + 3.0, ty + 4.0, 24.0, th - 8.0), Color(0.15, 0.22, 0.32))
					draw_line(Vector2(tx + 15.0, ty + 6.0), Vector2(tx + 15.0, 224.0), Color(1.0, 0.68, 0.20, 0.80 * pulse), 2.0)
					for wy in range(int(ty) + 12, 210, 14):
						draw_rect(Rect2(tx + 5.0, float(wy), 20.0, 2.5), Color(0.18, 0.92, 0.98, 0.42 * pulse))
					draw_line(Vector2(tx + 15.0, ty), Vector2(tx + 15.0, ty - 14.0), Color(0.56, 0.64, 0.74), 1.0)
					draw_circle(Vector2(tx + 15.0, ty - 14.0), 2.0, Color(0.22, 0.94, 1.0, pulse))
			"ridge":
				draw_colored_polygon(PackedVector2Array([
					Vector2(0.0, 240.0), Vector2(0.0, 206.0), Vector2(96.0, 198.0),
					Vector2(192.0, 210.0), Vector2(288.0, 196.0), Vector2(384.0, 206.0), Vector2(384.0, 240.0),
				]), Color(0.04, 0.05, 0.08))
				draw_line(Vector2(0.0, 206.0), Vector2(96.0, 198.0), Color(0.18, 0.90, 0.98, 0.45 * pulse), 1.5)
				draw_line(Vector2(192.0, 210.0), Vector2(288.0, 196.0), Color(1.0, 0.68, 0.20, 0.55 * pulse), 1.5)


class _MascotHaloStage extends Node2D:
	var _sprite: Sprite2D = null
	var _t: float = 0.0
	var prime_sovereign_active: bool = false
	var fusion_helix_active: bool = false

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite = Sprite2D.new()
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.scale = Vector2(1.45, 1.45)
		add_child(_sprite)

	func set_mascot_texture(tex: Texture2D) -> void:
		if is_instance_valid(_sprite):
			_sprite.texture = tex
			if tex != null:
				var max_dim := maxf(float(tex.get_width()), float(tex.get_height()))
				var sc := clampf(114.0 / maxf(1.0, max_dim), 0.35, 2.0)
				_sprite.scale = Vector2(sc, sc)

	func _process(delta: float) -> void:
		_t += delta
		if is_instance_valid(_sprite):
			_sprite.position.y = sin(_t * 2.4) * 3.5
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.65 + 0.35 * sin(_t * 3.0)
		var cyan := Color(0.18, 0.92, 0.98, 0.58 * pulse)
		var amber := Color(1.0, 0.72, 0.22, 0.72 * pulse)

		# Soft amber/cyan aura wash behind mascot
		draw_circle(Vector2.ZERO, 44.0, Color(0.16, 0.86, 0.98, 0.09 * pulse))
		draw_circle(Vector2.ZERO, 30.0, Color(1.0, 0.68, 0.20, 0.11 * pulse))

		# Outer slow-rotating procedural holographic HUD ring
		draw_arc(Vector2.ZERO, 52.0, _t * 0.45, _t * 0.45 + PI * 1.45, 40, cyan, 1.8)
		draw_arc(Vector2.ZERO, 52.0, _t * 0.45 + PI * 1.62, _t * 0.45 + PI * 1.92, 16, amber, 2.0)

		# Inner counter-rotating dashed telemetry ring
		draw_arc(Vector2.ZERO, 40.0, -_t * 0.85, -_t * 0.85 + PI * 1.2, 32, amber, 1.2)
		for i in range(12):
			var ang := float(i) * (TAU / 12.0) + _t * 0.3
			var p1 := Vector2(cos(ang), sin(ang)) * 45.0
			var p2 := Vector2(cos(ang), sin(ang)) * (50.0 if (i % 3 == 0) else 48.0)
			draw_line(p1, p2, cyan if (i % 2 == 0) else amber, 1.2)

		# Post-Game Fusion Helix Aura & Prime Sovereign Gold Star Crest
		if fusion_helix_active:
			var helix_cyan := Color(0.0, 0.92, 1.0, 0.72 * pulse)
			var helix_amber := Color(1.0, 0.70, 0.14, 0.78 * pulse)
			for s in range(18):
				var t0 := float(s) / 18.0
				var t1 := float(s + 1) / 18.0
				var a0 := t0 * TAU + _t * 1.15
				var a1 := t1 * TAU + _t * 1.15
				var r_a0 := 58.0 + sin(a0 * 2.0) * 5.0
				var r_a1 := 58.0 + sin(a1 * 2.0) * 5.0
				var r_b0 := 58.0 - sin(a0 * 2.0) * 5.0
				var r_b1 := 58.0 - sin(a1 * 2.0) * 5.0
				draw_line(Vector2(cos(a0), sin(a0)) * r_a0, Vector2(cos(a1), sin(a1)) * r_a1, helix_cyan, 1.6)
				draw_line(Vector2(cos(a0), sin(a0)) * r_b0, Vector2(cos(a1), sin(a1)) * r_b1, helix_amber, 1.6)
		if prime_sovereign_active:
			var star_c := Vector2(0.0, -56.0)
			var gold := Color(1.0, 0.88, 0.24, 0.95)
			draw_circle(star_c, 6.5, Color(1.0, 0.78, 0.18, 0.25 * pulse))
			draw_line(star_c + Vector2(-5.0, 0.0), star_c + Vector2(5.0, 0.0), gold, 1.5)
			draw_line(star_c + Vector2(0.0, -5.0), star_c + Vector2(0.0, 5.0), gold, 1.5)
			draw_line(star_c + Vector2(-3.0, -3.0), star_c + Vector2(3.0, 3.0), gold, 1.2)
			draw_line(star_c + Vector2(3.0, -3.0), star_c + Vector2(-3.0, 3.0), gold, 1.2)
