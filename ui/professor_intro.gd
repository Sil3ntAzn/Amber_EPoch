class_name ProfessorIntro
extends Node2D

## Atmospheric HD-2D Spotlight Theater — New Journey Intro Cinematic (Professor von Valencius).
## Features:
##  - Strict Audio Isolation: stops all lingering SFX/ambient/weather/battle channels on _ready(),
##    fades in the warm Intro Theme smoothly on BGM (1.2s at -4 dB), and fires ONLY curated
##    intro cues (soft UI advance chime, single Capture Orb pop on SFX_UI, partner's authentic
##    cry on SFX_CRY) with zero random/harsh per-letter typewriter beeps.
##  - HD-2D Theater Stage: deep warm obsidian-to-amber radial spotlight backdrop, slowly rotating
##    translucent Amber-Helix & Fossil Ammonite Crest watermark, real 3D GPUParticles3D golden
##    amber dust motes, warm elliptical floor spotlight pool, and smooth cinematic letterbox bars.
##  - Crisp Integer-Scaled Pixel-Art Presentation: Professor von Valencius (128x128 @ 1.0x) and
##    ArchaeoPlume (96x96 @ 1.0x) with TEXTURE_FILTER_NEAREST, 1px dark outlines, zero halos.
##  - Ornate Hammered-Gold Filigree NinePatchRect Dialogue Box with speaker nameplate & bobbing ▾.
##  - 6-Beat Punchy Script + sleek Obsidian & Gold Trainer Name & Avatar Picker (pre-filled "Aurora").

signal beat_changed(beat_index: int)
signal trainer_id_confirmed(trainer_name: String, trainer_style: String, ruleset_mode: String)
signal rival_name_confirmed(rival_name: String)
signal intro_completed(target_scene: String)

const VIEW_W: float = 384.0
const VIEW_H: float = 240.0
const LETTERBOX_H: float = 12.0 # Scales cleanly to 36px at 720p (3x integer scale)
const SHOWCASE_PARTNER_ID: String = "archaoplume"

const FILIGREE_9PATCH_PATH: String = "res://assets/ui/dialogue_filigree_9patch.png"
const WATERMARK_CREST_PATH: String = "res://assets/ui/amber_helix_crest_watermark.png"

# Unified Obsidian & Hammered-Gold Palette (matching amber_hd2d_theme.tres)
const COL_OBSIDIAN_BG: Color = Color("#0e1b30")
const COL_HAMMERED_GOLD: Color = Color(0.784, 0.608, 0.294, 0.95)
const COL_AMBER_FOCUS: Color = Color(1.0, 0.755, 0.320, 1.0)
const COL_IVORY_TEXT: Color = Color(0.965, 0.942, 0.885, 1.0)
const COL_MUTED_IVORY: Color = Color(0.825, 0.795, 0.735, 0.92)
const COL_MUTED_GOLD: Color = Color(0.905, 0.755, 0.445, 0.95)

const AVATAR_STYLES: Array[Dictionary] = [
	{
		"id": "scout_a",
		"gender": "male",
		"label": "MALE",
		"subtitle": "PALEO SCOUT",
		"default_name": "Kai",
		"overworld_role": "player_male",
		"default_tex": "res://assets/ui/intro_trainer_a.png",
		"fallback_tex": "res://assets/characters/main_characters/trainers/player_a.png",
	},
	{
		"id": "scout_b",
		"gender": "female",
		"label": "FEMALE",
		"subtitle": "TRAIL RANGER",
		"default_name": "Aurora",
		"overworld_role": "player_female",
		"default_tex": "res://assets/ui/intro_trainer_b.png",
		"fallback_tex": "res://assets/characters/main_characters/trainers/player_b.png",
	},
]

const QUICK_NAME_PRESETS: Array[String] = ["Kai", "Bram", "Aurora", "Wren"]
const QUICK_RIVAL_PRESETS: Array[String] = ["Rory", "Blue", "Silver", "Briggs"]

# 7 Strong, Concise Pokémon-Style Opening Beats (with Paleodex mission & Rival Naming!)
const SCRIPT_BEAT_1: String = "Hello there! Welcome to the Kindle Isles. Did you hear those three knocks? I nearly dropped my tea."
const SCRIPT_BEAT_2: String = "I'm Professor von Valencius. I study fossils. Until last night, I'd never had one ask to come out."
const SCRIPT_BEAT_3: String = "Meet my partner! A Pokémon can spend ages in amber. This one won't spend five minutes in a Poké Ball."
const SCRIPT_BEAT_4: String = "Eight Wardens watch over these islands. Take my Paleodex to each one. Let's find out what woke the mountain."
const SCRIPT_BEAT_5: String = "Before we head out, I'll need your name and a picture for your field pass. Hold still... There!"
const SCRIPT_BEAT_6_RIVAL: String = "Your friend left a note. ‘First one to the lab gets first pick!’ There's jam on the signature. Who wrote it?"
const SCRIPT_BEAT_6_FMT: String = "%s, if you hear a cry on Route 1, go see who's calling. Ah! He signed it ‘Rival %s’. Underlined ‘Rival’ twice."

@export_group("Flow & Transitions")
@export_file("*.tscn") var target_lab_scene_path: String = "res://scenes/interiors/player_bedroom_interior.tscn"
@export var auto_start: bool = true
@export var perform_scene_change: bool = true
@export var auto_save_on_complete: bool = true
@export var pixel_font: Font

@export_group("Custom Pixel-Art Texture Overrides")
@export var valencius_texture: Texture2D
@export var partner_texture: Texture2D
@export var player_textures: Array[Texture2D] = []

var stage_camera: Camera2D = null
var theater_backdrop: _SpotlightTheaterBackdrop = null
var _motes_3d_stage: Node3D = null
var _motes_gpu_3d: GPUParticles3D = null
var intro_ui: CanvasLayer = null

var _valencius: _CrispStageActor = null
var _partner: _CrispStageActor = null
var _player_actor: _CrispStageActor = null
var _rival_actor: _CrispStageActor = null
var _orb_vfx: _AmberCaptureOrbVFX = null
var _orb_burst: CPUParticles2D = null
var _radial_wipe: _WarmAmberIrisWipe = null

var _top_letterbox: ColorRect = null
var _bot_letterbox: ColorRect = null
var _orb_flash_rect: ColorRect = null
var _fade_rect: ColorRect = null

var _dialogue_holder: Control = null
var _dialogue_frame: NinePatchRect = null
var _nameplate_panel: PanelContainer = null
var _speaker_label: Label = null
var _dialogue_label: Label = null
var _advance_chevron: Label = null

var _id_holder: Control = null
var _id_frame: NinePatchRect = null
var _avatar_style_label: Label = null
var _prev_style_btn: Button = null
var _next_style_btn: Button = null
var _male_btn: Button = null
var _female_btn: Button = null
var _overworld_preview_panel: PanelContainer = null
var _overworld_preview_sprite: BW2CharacterSprite = null
var _name_input: LineEdit = null
var _ruleset_btn: Button = null
var _ruleset_desc_label: Label = null
var _confirm_id_btn: Button = null

var _rival_holder: Control = null
var _rival_frame: NinePatchRect = null
var _rival_name_input: LineEdit = null
var _confirm_rival_btn: Button = null

var _current_beat: int = 0
var _active_full_line: String = ""
var _visible_chars_f: float = 0.0
var _is_typing: bool = false
var _waiting_for_dialogue_advance: bool = false
var _dialogue_done_callback: Callable = Callable()

var _selected_style_idx: int = 1 # Default index 1 = Female (matches initial pre-filled "Aurora" 1:1!)
var _selected_ruleset: String = "standard"
var _is_id_setup_active: bool = false
var _is_rival_setup_active: bool = false
var _chosen_player_name: String = "Aurora"
var _is_completing: bool = false
var _elapsed: float = 0.0
var _screen_pulse_amp: float = 0.0
var _intro_audio_log: Array[Dictionary] = []
var _active_tweens: Array[Tween] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	_selected_ruleset = "extinction" if GameState.is_extinction_mode else "standard"
	if GameState.ng_plus_cycle > 0:
		_selected_style_idx = 1 if GameState.trainer_gender == "female" else 0
	_intro_audio_log.clear()
	_ensure_structure()
	if GameState.ng_plus_cycle > 0 and is_instance_valid(_name_input):
		var carried_name := GameState.trainer_name.strip_edges()
		if not carried_name.is_empty() and carried_name.to_upper() != "SCOUT":
			_name_input.text = carried_name
	if GameState.ng_plus_cycle > 0 and is_instance_valid(_rival_name_input):
		var carried_rival := GameState.get_rival_name()
		if not carried_rival.is_empty():
			_rival_name_input.text = carried_rival
	_sync_trainer_id_preview()
	# 1. Strict Audio Isolation: silence all stray/lingering channels & fade in Intro Theme (1.2s at -4 dB)
	if AudioManager != null:
		AudioManager.enter_isolated_intro_audio(1.2, -4.0)
		_log_audio_cue("BGM", "bgm_professor_intro", "BGM")
	if auto_start:
		start_intro()


func _exit_tree() -> void:
	# Re-allow weather audio cleanly when transitioning back to the live overworld
	if AudioManager != null:
		AudioManager.set_weather_audio_muted(false)


func _track_tween(tw: Tween) -> Tween:
	_active_tweens.append(tw)
	return tw


func _kill_active_tweens() -> void:
	for tw in _active_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_active_tweens.clear()


func _log_audio_cue(kind: String, cue_id: String, bus_name: String) -> void:
	_intro_audio_log.append({
		"kind": kind,
		"id": cue_id,
		"bus": bus_name,
	})


func get_intro_audio_log() -> Array[Dictionary]:
	return _intro_audio_log.duplicate(true)


func _play_intro_ui_advance() -> void:
	if AudioManager != null:
		AudioManager.play_ui_sfx("confirm", -6.0)
		_log_audio_cue("SFX", "ui_confirm", "SFX_UI")


func _play_intro_ui_tick() -> void:
	if AudioManager != null:
		AudioManager.play_ui_sfx("cursor", -7.5)
		_log_audio_cue("SFX", "ui_cursor", "SFX_UI")


func _play_intro_orb_pop() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("orb_pop", 0.0, -3.5, "SFX_UI")
		_log_audio_cue("SFX", "orb_pop", "SFX_UI")


func _play_intro_partner_cry() -> void:
	if AudioManager != null:
		AudioManager.play_cry(SHOWCASE_PARTNER_ID, 1.0)
		_log_audio_cue("CRY", SHOWCASE_PARTNER_ID, "SFX_CRY")


func _ensure_structure() -> void:
	# 1. Stage Camera (supports subtle screen-pulse when Capture Orb bursts open)
	stage_camera = get_node_or_null("StageCamera") as Camera2D
	if stage_camera == null:
		stage_camera = Camera2D.new()
		stage_camera.name = "StageCamera"
		add_child(stage_camera)
	stage_camera.position = Vector2(VIEW_W * 0.5, VIEW_H * 0.5)
	stage_camera.enabled = true
	stage_camera.make_current()

	# 2. Atmospheric Obsidian-to-Amber Radial Spotlight Backdrop + Rotating Amber-Helix Crest
	var existing_bg := get_node_or_null("SpotlightTheaterBackdrop")
	if existing_bg is _SpotlightTheaterBackdrop:
		theater_backdrop = existing_bg as _SpotlightTheaterBackdrop
	else:
		if existing_bg != null:
			existing_bg.queue_free()
		theater_backdrop = _SpotlightTheaterBackdrop.new()
		theater_backdrop.name = "SpotlightTheaterBackdrop"
		add_child(theater_backdrop)
	theater_backdrop.z_index = -6
	if ResourceLoader.exists(WATERMARK_CREST_PATH):
		theater_backdrop.crest_texture = ResourceLoader.load(WATERMARK_CREST_PATH) as Texture2D

	# 3. Genuine 3D GPUParticles3D Drifting Golden Amber Dust Motes + Subtle 2D Foreground Motes
	_build_3d_amber_motes_stage()
	_build_ambient_mote_layer()

	# 4. Crisp Integer-Scaled Pixel-Art Stage Actors (ZERO blurry fractional scaling!)
	var actors := get_node_or_null("StageActors") as Node2D
	if actors == null:
		actors = Node2D.new()
		actors.name = "StageActors"
		add_child(actors)
	actors.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	actors.z_index = 2

	_valencius = _create_crisp_actor(actors, "ValenciusActor", _resolve_valencius_tex(), 1.0, false, 60.0)
	_valencius.position = Vector2(VIEW_W * 0.5, 92.0)
	_valencius.visible = false

	_partner = _create_crisp_actor(actors, "PartnerActor", _resolve_partner_tex(), 1.0, true, 44.0)
	_partner.position = Vector2(246.0, 108.0)
	_partner.visible = false

	_player_actor = _create_crisp_actor(actors, "PlayerActor", _resolve_player_tex(_selected_style_idx), 1.0, false, 59.0)
	_player_actor.position = Vector2(74.0, 92.0)
	_player_actor.visible = false

	_rival_actor = _create_crisp_actor(actors, "RivalActor", _resolve_rival_tex(), 1.0, false, 59.0)
	_rival_actor.position = Vector2(-46.0, 92.0)
	_rival_actor.visible = false

	# Gleaming Amber Capture Orb Parabolic Toss & Flash Ring VFX
	_orb_vfx = _AmberCaptureOrbVFX.new()
	_orb_vfx.name = "AmberCaptureOrbVFX"
	_orb_vfx.z_index = 8
	actors.add_child(_orb_vfx)

	_orb_burst = CPUParticles2D.new()
	_orb_burst.name = "OrbBurstParticles"
	_orb_burst.z_index = 9
	_orb_burst.one_shot = true
	_orb_burst.explosiveness = 0.94
	_orb_burst.amount = 32
	_orb_burst.lifetime = 0.58
	_orb_burst.spread = 180.0
	_orb_burst.gravity = Vector2(0.0, 26.0)
	_orb_burst.initial_velocity_min = 34.0
	_orb_burst.initial_velocity_max = 98.0
	_orb_burst.scale_amount_min = 1.8
	_orb_burst.scale_amount_max = 3.2
	_orb_burst.color = Color(1.0, 0.82, 0.34, 0.98)
	_orb_burst.emitting = false
	actors.add_child(_orb_burst)

	# 5. UI CanvasLayer (Letterbox Bars, Ornate Gold-Filigree Dialogue Box, Name/Avatar Picker, Iris Wipe)
	intro_ui = get_node_or_null("IntroUI") as CanvasLayer
	if intro_ui == null:
		intro_ui = CanvasLayer.new()
		intro_ui.name = "IntroUI"
		add_child(intro_ui)
	intro_ui.layer = 10

	var ui_root := intro_ui.get_node_or_null("UIRoot") as Control
	if ui_root == null:
		ui_root = Control.new()
		ui_root.name = "UIRoot"
		ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
		ui_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		intro_ui.add_child(ui_root)
	if ResourceLoader.exists("res://ui/amber_hd2d_theme.tres"):
		ui_root.theme = load("res://ui/amber_hd2d_theme.tres") as Theme

	_build_letterbox_bars(ui_root)
	_build_filigree_dialogue_box(ui_root)
	_build_trainer_picker_panel(ui_root)
	_build_rival_picker_panel(ui_root)

	# Warm golden orb-reveal flash overlay
	_orb_flash_rect = ColorRect.new()
	_orb_flash_rect.name = "OrbRevealFlash"
	_orb_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_orb_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_orb_flash_rect.color = Color(1.0, 0.90, 0.62, 0.0)
	_orb_flash_rect.z_index = 26
	ui_root.add_child(_orb_flash_rect)

	# Warm-amber iris transition wipe into gameplay
	_radial_wipe = _WarmAmberIrisWipe.new()
	_radial_wipe.name = "WarmAmberIrisWipe"
	_radial_wipe.set_anchors_preset(Control.PRESET_FULL_RECT)
	_radial_wipe.visible = false
	_radial_wipe.z_index = 35
	ui_root.add_child(_radial_wipe)

	# Smooth dark entry fade
	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeOverlay"
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.color = Color(0.02, 0.025, 0.04, 1.0)
	_fade_rect.z_index = 40
	ui_root.add_child(_fade_rect)


func _build_3d_amber_motes_stage() -> void:
	## Lightweight 3D theater rig driving genuine GPUParticles3D golden amber dust motes
	## floating softly through the HD-2D spotlight space!
	_motes_3d_stage = get_node_or_null("HD2DTheaterMotes3D") as Node3D
	if _motes_3d_stage != null:
		return
	_motes_3d_stage = Node3D.new()
	_motes_3d_stage.name = "HD2DTheaterMotes3D"
	add_child(_motes_3d_stage)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.035, 0.038, 0.058, 1.0)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.30
	env.glow_hdr_threshold = 1.18
	var we := WorldEnvironment.new()
	we.name = "TheaterEnv3D"
	we.environment = env
	_motes_3d_stage.add_child(we)

	var cam := Camera3D.new()
	cam.name = "TheaterMotesCamera"
	cam.fov = 36.0
	cam.position = Vector3(0.0, 0.0, 8.0)
	_motes_3d_stage.add_child(cam)
	cam.make_current()

	_motes_gpu_3d = GPUParticles3D.new()
	_motes_gpu_3d.name = "IntroAmberDustGPUParticles"
	_motes_gpu_3d.position = Vector3(0.0, -0.5, 0.0)
	_motes_gpu_3d.amount = 54
	_motes_gpu_3d.lifetime = 5.4
	_motes_gpu_3d.preprocess = 2.8
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(4.8, 2.6, 2.2)
	pm.direction = Vector3(0.16, 1.0, 0.0)
	pm.spread = 28.0
	pm.gravity = Vector3(0.04, 0.12, 0.0)
	pm.initial_velocity_min = 0.18
	pm.initial_velocity_max = 0.52
	pm.scale_min = 0.55
	pm.scale_max = 1.25
	pm.color = Color(1.0, 0.80, 0.34, 0.88)
	_motes_gpu_3d.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(0.075, 0.075)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(1.0, 0.86, 0.44, 0.86)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.72, 0.24)
	mat.emission_energy_multiplier = 2.2
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = mat
	_motes_gpu_3d.draw_pass_1 = qm
	_motes_gpu_3d.emitting = true
	_motes_3d_stage.add_child(_motes_gpu_3d)


func _build_ambient_mote_layer() -> void:
	## Subtle golden dust motes drifting across the warm spotlight cone in front of the radial backdrop
	var dust := get_node_or_null("GoldenDustForeground") as CPUParticles2D
	if dust == null:
		dust = CPUParticles2D.new()
		dust.name = "GoldenDustForeground"
		add_child(dust)
	dust.position = Vector2(VIEW_W * 0.5, 108.0)
	dust.z_index = 4
	dust.amount = 28
	dust.lifetime = 4.6
	dust.preprocess = 2.5
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(168.0, 44.0)
	dust.direction = Vector2(0.18, -1.0)
	dust.spread = 24.0
	dust.gravity = Vector2(0.0, -4.5)
	dust.initial_velocity_min = 6.0
	dust.initial_velocity_max = 18.0
	dust.scale_amount_min = 1.0
	dust.scale_amount_max = 2.2
	dust.color = Color(1.0, 0.82, 0.38, 0.62)
	dust.emitting = true


func _build_letterbox_bars(parent: Control) -> void:
	_top_letterbox = ColorRect.new()
	_top_letterbox.name = "TopLetterboxBar"
	_top_letterbox.position = Vector2(0.0, -LETTERBOX_H)
	_top_letterbox.size = Vector2(VIEW_W, LETTERBOX_H)
	_top_letterbox.color = Color(0.02, 0.022, 0.032, 1.0)
	_top_letterbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_letterbox.z_index = 22
	parent.add_child(_top_letterbox)

	_bot_letterbox = ColorRect.new()
	_bot_letterbox.name = "BottomLetterboxBar"
	_bot_letterbox.position = Vector2(0.0, VIEW_H)
	_bot_letterbox.size = Vector2(VIEW_W, LETTERBOX_H)
	_bot_letterbox.color = Color(0.02, 0.022, 0.032, 1.0)
	_bot_letterbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bot_letterbox.z_index = 22
	parent.add_child(_bot_letterbox)


func _set_letterbox(active: bool, duration: float = 0.42) -> void:
	if not is_instance_valid(_top_letterbox) or not is_instance_valid(_bot_letterbox):
		return
	var top_y := 0.0 if active else -LETTERBOX_H
	var bot_y := (VIEW_H - LETTERBOX_H) if active else VIEW_H
	if duration <= 0.01 or not is_inside_tree():
		_top_letterbox.position.y = top_y
		_bot_letterbox.position.y = bot_y
		return
	var tw := _track_tween(create_tween().set_parallel(true))
	tw.tween_property(_top_letterbox, "position:y", top_y, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_bot_letterbox, "position:y", bot_y, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _build_filigree_dialogue_box(parent: Control) -> void:
	## Ornate hammered-gold filigree NinePatchRect dialogue box + speaker nameplate + bobbing ▾ chevron
	_dialogue_holder = Control.new()
	_dialogue_holder.name = "DialogueHolder"
	_dialogue_holder.position = Vector2(14.0, 166.0)
	_dialogue_holder.size = Vector2(356.0, 56.0)
	_dialogue_holder.z_index = 18
	_dialogue_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(_dialogue_holder)

	_dialogue_frame = NinePatchRect.new()
	_dialogue_frame.name = "GoldFiligreeDialogueFrame"
	_dialogue_frame.position = Vector2.ZERO
	_dialogue_frame.size = _dialogue_holder.size
	_dialogue_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(FILIGREE_9PATCH_PATH):
		_dialogue_frame.texture = ResourceLoader.load(FILIGREE_9PATCH_PATH) as Texture2D
		_dialogue_frame.patch_margin_left = 14
		_dialogue_frame.patch_margin_top = 14
		_dialogue_frame.patch_margin_right = 14
		_dialogue_frame.patch_margin_bottom = 14
	_dialogue_holder.add_child(_dialogue_frame)

	# Crisp obsidian & hammered-gold speaker nameplate perched cleanly on the top-left lip
	_nameplate_panel = PanelContainer.new()
	_nameplate_panel.name = "SpeakerNameplate"
	_nameplate_panel.position = Vector2(12.0, -10.0)
	_nameplate_panel.add_theme_stylebox_override("panel", _make_obsidian_style(2, 3, COL_HAMMERED_GOLD, 8))
	_dialogue_holder.add_child(_nameplate_panel)

	_speaker_label = Label.new()
	_speaker_label.name = "SpeakerLabel"
	_speaker_label.text = "PROF. VON VALENCIUS"
	_style_label(_speaker_label, 7, COL_AMBER_FOCUS, Color(0.03, 0.03, 0.05, 0.95), 1)
	_nameplate_panel.add_child(_speaker_label)

	# Crisp warm-ivory narrative dialogue text inside filigree margins
	_dialogue_label = Label.new()
	_dialogue_label.name = "DialogueBody"
	_dialogue_label.position = Vector2(15.0, 12.0)
	_dialogue_label.size = Vector2(316.0, 36.0)
	_dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_style_label(_dialogue_label, 8, COL_IVORY_TEXT, Color(0.03, 0.03, 0.05, 0.92), 1)
	_dialogue_holder.add_child(_dialogue_label)

	# Gently bobbing warm-gold continue chevron (▾)
	_advance_chevron = Label.new()
	_advance_chevron.name = "ContinueChevron"
	_advance_chevron.text = "▾"
	_advance_chevron.position = Vector2(332.0, 35.0)
	_advance_chevron.size = Vector2(14.0, 14.0)
	_advance_chevron.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_advance_chevron.visible = false
	_style_label(_advance_chevron, 10, COL_AMBER_FOCUS, Color(0.04, 0.03, 0.05, 0.95), 2)
	_dialogue_holder.add_child(_advance_chevron)


func _build_trainer_picker_panel(parent: Control) -> void:
	## Sleek Obsidian & Hammered-Gold Trainer Name & Avatar Picker (pre-filled with "Aurora")
	_id_holder = Control.new()
	_id_holder.name = "TrainerPickerHolder"
	_id_holder.position = Vector2(142.0, 14.0)
	_id_holder.size = Vector2(228.0, 138.0)
	_id_holder.visible = false
	_id_holder.z_index = 20
	parent.add_child(_id_holder)

	_id_frame = NinePatchRect.new()
	_id_frame.name = "PickerFiligreeFrame"
	_id_frame.position = Vector2.ZERO
	_id_frame.size = _id_holder.size
	_id_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(FILIGREE_9PATCH_PATH):
		_id_frame.texture = ResourceLoader.load(FILIGREE_9PATCH_PATH) as Texture2D
		_id_frame.patch_margin_left = 14
		_id_frame.patch_margin_top = 14
		_id_frame.patch_margin_right = 14
		_id_frame.patch_margin_bottom = 14
	_id_holder.add_child(_id_frame)

	var margin := MarginContainer.new()
	margin.position = Vector2.ZERO
	margin.size = _id_holder.size
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	_id_holder.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	margin.add_child(vbox)

	var header := Label.new()
	header.text = "01    /    TRAINER FIELD PASS"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(header, 8, COL_AMBER_FOCUS, Color(0.03, 0.03, 0.05, 0.95), 1)
	vbox.add_child(header)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0.0, 1.0)
	rule.color = Color(0.784, 0.608, 0.294, 0.55)
	vbox.add_child(rule)

	# 1. Explicit Male / Female Trainer Selector (1:1 synced with portrait + live overworld sprite!)
	var style_row := HBoxContainer.new()
	style_row.add_theme_constant_override("separation", 5)
	vbox.add_child(style_row)

	_male_btn = _make_gold_button("MALE", false)
	_male_btn.name = "SelectMaleButton"
	_male_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_male_btn.custom_minimum_size = Vector2(0.0, 14.0)
	_male_btn.pressed.connect(select_gender.bind("male", true))
	style_row.add_child(_male_btn)
	_prev_style_btn = _male_btn

	_female_btn = _make_gold_button("FEMALE", false)
	_female_btn.name = "SelectFemaleButton"
	_female_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_female_btn.custom_minimum_size = Vector2(0.0, 14.0)
	_female_btn.pressed.connect(select_gender.bind("female", true))
	style_row.add_child(_female_btn)
	_next_style_btn = _female_btn

	_avatar_style_label = Label.new()
	_avatar_style_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_avatar_style_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_avatar_style_label, 5, COL_MUTED_GOLD, Color(0.03, 0.03, 0.05, 0.92), 1)
	vbox.add_child(_avatar_style_label)

	# Live Overworld Walk Sprite Preview Badge (clear above nameplate & beside spotlight!)
	_overworld_preview_panel = PanelContainer.new()
	_overworld_preview_panel.name = "OverworldSpritePreviewBadge"
	_overworld_preview_panel.position = Vector2(94.0, 102.0)
	_overworld_preview_panel.custom_minimum_size = Vector2(40.0, 44.0)
	_overworld_preview_panel.visible = false
	_overworld_preview_panel.z_index = 22
	_overworld_preview_panel.add_theme_stylebox_override("panel", _make_obsidian_style(2, 3, COL_HAMMERED_GOLD, 3))
	parent.add_child(_overworld_preview_panel)

	var ow_vb := VBoxContainer.new()
	ow_vb.add_theme_constant_override("separation", 1)
	_overworld_preview_panel.add_child(ow_vb)

	var ow_tag := Label.new()
	ow_tag.text = "FIELD"
	ow_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(ow_tag, 4, COL_MUTED_GOLD, Color(0.02, 0.02, 0.04, 0.92), 1)
	ow_vb.add_child(ow_tag)

	var ow_holder := Control.new()
	ow_holder.custom_minimum_size = Vector2(32.0, 30.0)
	ow_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ow_vb.add_child(ow_holder)

	_overworld_preview_sprite = BW2CharacterSprite.new()
	_overworld_preview_sprite.name = "OverworldPreviewWalkSprite"
	# Exact 1:1 physical texel ratio at 1152x720 (80px frame * (1/3) logical * 3x window = 80px physical!)
	_overworld_preview_sprite.target_height_px = 80.0 / 3.0
	_overworld_preview_sprite.position = Vector2(16.0, 26.0)
	_overworld_preview_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ow_holder.add_child(_overworld_preview_sprite)

	# 2. Trainer Name LineEdit (pre-filled with "Aurora" for quick confirm!)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 5)
	vbox.add_child(name_row)

	var name_tag := Label.new()
	name_tag.text = "NAME"
	name_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(name_tag, 6, COL_MUTED_GOLD, Color(0.03, 0.03, 0.05, 0.92), 1)
	name_row.add_child(name_tag)

	_name_input = LineEdit.new()
	_name_input.name = "TrainerNameInput"
	_name_input.text = "Aurora"
	_name_input.max_length = 12
	_name_input.placeholder_text = "Enter Name"
	_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_input.custom_minimum_size = Vector2(0.0, 16.0)
	if pixel_font != null:
		_name_input.add_theme_font_override("font", pixel_font)
	_name_input.add_theme_font_size_override("font_size", 8)
	_name_input.add_theme_stylebox_override("normal", _make_obsidian_style(2, 3, Color(0.56, 0.44, 0.25, 0.72), 5))
	_name_input.add_theme_stylebox_override("focus", _make_obsidian_style(2, 3, COL_AMBER_FOCUS, 5))
	_name_input.add_theme_color_override("font_color", COL_IVORY_TEXT)
	_name_input.text_submitted.connect(func(_t: String) -> void:
		if is_instance_valid(_confirm_id_btn):
			_confirm_id_btn.grab_focus()
	)
	name_row.add_child(_name_input)

	# 3. Quick Name Presets
	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 3)
	vbox.add_child(preset_row)
	for preset_name in QUICK_NAME_PRESETS:
		var p_btn := _make_gold_button(preset_name, false)
		p_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p_btn.custom_minimum_size = Vector2(0.0, 13.0)
		p_btn.pressed.connect(_apply_quick_name.bind(preset_name))
		preset_row.add_child(p_btn)

	# 4. Compact Ruleset Toggle
	_ruleset_btn = _make_gold_button("STANDARD MODE", false)
	_ruleset_btn.custom_minimum_size = Vector2(0.0, 14.0)
	_ruleset_btn.pressed.connect(_toggle_ruleset)
	vbox.add_child(_ruleset_btn)

	_ruleset_desc_label = Label.new()
	_ruleset_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_ruleset_desc_label, 5, COL_MUTED_IVORY, Color(0.03, 0.03, 0.05, 0.90), 1)
	vbox.add_child(_ruleset_desc_label)

	# 5. Primary Hammered-Gold Confirm Button
	_confirm_id_btn = _make_gold_button("MEET YOUR RIVAL  ▶", true)
	_confirm_id_btn.custom_minimum_size = Vector2(0.0, 16.0)
	_confirm_id_btn.pressed.connect(confirm_trainer_id)
	vbox.add_child(_confirm_id_btn)

	_sync_trainer_id_preview()


func _build_rival_picker_panel(parent: Control) -> void:
	## Sleek Obsidian & Hammered-Gold Rival Naming Panel (pre-filled with "Rory" + classic quick presets!)
	_rival_holder = Control.new()
	_rival_holder.name = "RivalPickerHolder"
	_rival_holder.position = Vector2(142.0, 22.0)
	_rival_holder.size = Vector2(228.0, 122.0)
	_rival_holder.visible = false
	_rival_holder.z_index = 20
	parent.add_child(_rival_holder)

	_rival_frame = NinePatchRect.new()
	_rival_frame.name = "RivalFiligreeFrame"
	_rival_frame.position = Vector2.ZERO
	_rival_frame.size = _rival_holder.size
	_rival_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(FILIGREE_9PATCH_PATH):
		_rival_frame.texture = ResourceLoader.load(FILIGREE_9PATCH_PATH) as Texture2D
		_rival_frame.patch_margin_left = 14
		_rival_frame.patch_margin_top = 14
		_rival_frame.patch_margin_right = 14
		_rival_frame.patch_margin_bottom = 14
	_rival_holder.add_child(_rival_frame)

	var margin := MarginContainer.new()
	margin.position = Vector2.ZERO
	margin.size = _rival_holder.size
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	_rival_holder.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	margin.add_child(vbox)

	var header := Label.new()
	header.text = "02    /    YOUR RIVAL"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(header, 8, COL_AMBER_FOCUS, Color(0.03, 0.03, 0.05, 0.95), 1)
	vbox.add_child(header)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0.0, 1.0)
	rule.color = Color(0.784, 0.608, 0.294, 0.55)
	vbox.add_child(rule)

	var sub_lbl := Label.new()
	sub_lbl.text = "BASALT HAVEN    /    NEXT DOOR"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(sub_lbl, 5, COL_MUTED_GOLD, Color(0.03, 0.03, 0.05, 0.92), 1)
	vbox.add_child(sub_lbl)

	# Rival Name LineEdit (pre-filled with "Rory" for quick confirm or custom entry!)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 5)
	vbox.add_child(name_row)

	var name_tag := Label.new()
	name_tag.text = "NAME"
	name_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(name_tag, 6, COL_MUTED_GOLD, Color(0.03, 0.03, 0.05, 0.92), 1)
	name_row.add_child(name_tag)

	_rival_name_input = LineEdit.new()
	_rival_name_input.name = "RivalNameInput"
	_rival_name_input.text = "Rory"
	_rival_name_input.max_length = 12
	_rival_name_input.placeholder_text = "Enter Rival Name"
	_rival_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rival_name_input.custom_minimum_size = Vector2(0.0, 17.0)
	if pixel_font != null:
		_rival_name_input.add_theme_font_override("font", pixel_font)
	_rival_name_input.add_theme_font_size_override("font_size", 8)
	_rival_name_input.add_theme_stylebox_override("normal", _make_obsidian_style(2, 3, Color(0.56, 0.44, 0.25, 0.72), 5))
	_rival_name_input.add_theme_stylebox_override("focus", _make_obsidian_style(2, 3, COL_AMBER_FOCUS, 5))
	_rival_name_input.add_theme_color_override("font_color", COL_IVORY_TEXT)
	_rival_name_input.text_submitted.connect(func(_t: String) -> void:
		if is_instance_valid(_confirm_rival_btn):
			_confirm_rival_btn.grab_focus()
	)
	name_row.add_child(_rival_name_input)

	# Quick Rival Name Presets
	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 3)
	vbox.add_child(preset_row)
	for preset_name in QUICK_RIVAL_PRESETS:
		var p_btn := _make_gold_button(preset_name, false)
		p_btn.name = "RivalPreset_" + preset_name
		p_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p_btn.custom_minimum_size = Vector2(0.0, 14.0)
		p_btn.pressed.connect(_apply_quick_rival_name.bind(preset_name))
		preset_row.add_child(p_btn)

	# Confirm Rival Button
	_confirm_rival_btn = _make_gold_button("BEGIN JOURNEY  ▶", true)
	_confirm_rival_btn.name = "ConfirmRivalButton"
	_confirm_rival_btn.custom_minimum_size = Vector2(0.0, 17.0)
	_confirm_rival_btn.pressed.connect(confirm_rival_name)
	vbox.add_child(_confirm_rival_btn)


func _create_crisp_actor(
	parent: Node2D,
	actor_name: String,
	tex: Texture2D,
	int_scale: float,
	hop: bool,
	shadow_y: float
) -> _CrispStageActor:
	var a := _CrispStageActor.new()
	a.name = actor_name
	a.integer_scale = maxf(1.0, floor(int_scale))
	a.hop_mode = hop
	a.shadow_offset_y = shadow_y
	parent.add_child(a)
	a.set_actor_texture(tex)
	return a


func _resolve_valencius_tex() -> Texture2D:
	if valencius_texture != null:
		return valencius_texture
	var tex := BW2SpriteAtlas.load_tex("res://assets/ui/intro_professor_portrait.png")
	if tex == null:
		tex = BW2SpriteAtlas.load_tex("res://assets/characters/main_characters/trainers/professor_von_valencius.png")
	return tex


func _resolve_partner_tex() -> Texture2D:
	if partner_texture != null:
		return partner_texture
	var cutout_p := "res://assets/sprites/cutouts/%s.png" % SHOWCASE_PARTNER_ID
	if ResourceLoader.exists(cutout_p):
		var ct := ResourceLoader.load(cutout_p) as Texture2D
		if ct != null:
			return ct
	return BW2SpriteAtlas.get_species_texture(SHOWCASE_PARTNER_ID)


func _resolve_player_tex(style_idx: int) -> Texture2D:
	if style_idx >= 0 and style_idx < player_textures.size() and player_textures[style_idx] != null:
		return player_textures[style_idx]
	var clamped := clampi(style_idx, 0, AVATAR_STYLES.size() - 1)
	var p := str(AVATAR_STYLES[clamped]["default_tex"])
	var tex := BW2SpriteAtlas.load_tex(p)
	if tex == null:
		tex = BW2SpriteAtlas.load_tex(str(AVATAR_STYLES[clamped]["fallback_tex"]))
	return tex


func _resolve_rival_tex() -> Texture2D:
	var tex := BW2SpriteAtlas.load_tex("res://assets/characters/bw2/vex_trainer.png")
	if tex == null:
		tex = BW2SpriteAtlas.load_tex("res://assets/characters/bw2/portraits/vex_portrait.png")
	return tex


# ==============================================================================
# 7-Beat Charismatic Professor von Valencius Choreography
# ==============================================================================

func start_intro() -> void:
	_kill_active_tweens()
	_is_completing = false
	_is_id_setup_active = false
	_is_rival_setup_active = false
	_id_holder.visible = false
	if is_instance_valid(_rival_holder):
		_rival_holder.visible = false
	_partner.visible = false
	_player_actor.visible = false
	if is_instance_valid(_rival_actor):
		_rival_actor.visible = false
	_radial_wipe.visible = false
	_orb_flash_rect.color.a = 0.0
	_dialogue_holder.modulate.a = 1.0
	_dialogue_holder.visible = true

	_set_letterbox(true, 0.45)
	_begin_beat_1()


func set_showcase_preview_beat_3() -> void:
	## Deterministic crisp frame helper for capturing 00c_intro_professor_showcase.png!
	_kill_active_tweens()
	_is_completing = false
	_is_id_setup_active = false
	_current_beat = 3
	_fade_rect.color.a = 0.0
	_orb_flash_rect.color.a = 0.0
	_id_holder.visible = false
	_player_actor.visible = false
	_set_letterbox(true, 0.0)

	theater_backdrop.spotlight_strength = 1.0
	theater_backdrop.spotlight_center_x = VIEW_W * 0.5
	theater_backdrop.spotlight_radius_x = 128.0

	_valencius.visible = true
	_valencius.modulate = Color.WHITE
	_valencius.scale = Vector2.ONE
	_valencius.position = Vector2(142.0, 92.0)

	_partner.visible = true
	_partner.modulate = Color.WHITE
	_partner.scale = Vector2.ONE
	_partner.position = Vector2(246.0, 108.0)

	_speaker_label.text = "PROF. VON VALENCIUS"
	_dialogue_holder.visible = true
	_dialogue_holder.modulate.a = 1.0
	_active_full_line = SCRIPT_BEAT_3
	_dialogue_label.text = SCRIPT_BEAT_3
	_dialogue_label.visible_characters = -1
	_is_typing = false
	_waiting_for_dialogue_advance = true
	_advance_chevron.visible = true


func _begin_beat_1() -> void:
	_current_beat = 1
	beat_changed.emit(1)
	_speaker_label.text = "PROF. VON VALENCIUS"
	_valencius.visible = true
	_valencius.position = Vector2(VIEW_W * 0.5, 98.0)
	_valencius.modulate.a = 0.0
	theater_backdrop.spotlight_strength = 0.0
	theater_backdrop.spotlight_center_x = VIEW_W * 0.5
	theater_backdrop.spotlight_radius_x = 104.0

	var t := _track_tween(create_tween().set_parallel(true))
	t.tween_property(_fade_rect, "color:a", 0.0, 0.55).set_trans(Tween.TRANS_SINE)
	t.tween_property(theater_backdrop, "spotlight_strength", 1.0, 0.72).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_valencius, "position:y", 92.0, 0.58).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_valencius, "modulate:a", 1.0, 0.45)
	t.chain().tween_callback(func() -> void:
		_start_single_line(SCRIPT_BEAT_1, _begin_beat_2)
	)


func _begin_beat_2() -> void:
	_current_beat = 2
	beat_changed.emit(2)
	_speaker_label.text = "PROF. VON VALENCIUS"
	_start_single_line(SCRIPT_BEAT_2, _begin_beat_3)


func _begin_beat_3() -> void:
	_current_beat = 3
	beat_changed.emit(3)
	_speaker_label.text = "PROF. VON VALENCIUS"
	_waiting_for_dialogue_advance = false
	_advance_chevron.visible = false

	# Smoothly widen spotlight & shift Professor slightly left before tossing the Amber Capture Orb
	var t := _track_tween(create_tween().set_parallel(true))
	t.tween_property(_valencius, "position:x", 142.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(theater_backdrop, "spotlight_radius_x", 128.0, 0.38).set_trans(Tween.TRANS_CUBIC)
	t.chain().tween_callback(_launch_amber_orb_showcase)


func _launch_amber_orb_showcase() -> void:
	var start_pos := _valencius.position + Vector2(28.0, -18.0)
	var land_pos := Vector2(246.0, 108.0)
	_orb_vfx.play_toss(start_pos, land_pos, 0.42, _on_amber_orb_opened.bind(land_pos))


func _on_amber_orb_opened(land_pos: Vector2) -> void:
	# Curated audio ONLY: single orb release pop (SFX_UI) + partner's authentic cry (SFX_CRY)!
	_play_intro_orb_pop()
	_play_intro_partner_cry()

	# Crisp golden flash + subtle screen pulse
	_screen_pulse_amp = 2.0
	_orb_flash_rect.color = Color(1.0, 0.90, 0.62, 0.56)
	var ft := _track_tween(create_tween())
	ft.tween_property(_orb_flash_rect, "color:a", 0.0, 0.34).set_trans(Tween.TRANS_SINE)

	_orb_burst.position = land_pos
	_orb_burst.restart()
	_orb_burst.emitting = true

	_partner.visible = true
	_partner.position = land_pos
	_partner.scale = Vector2(0.25, 0.25)
	_partner.modulate = Color(1.9, 1.65, 1.1, 1.0)
	_partner.trigger_cheerful_hop()

	var pop_t := _track_tween(create_tween().set_parallel(true))
	pop_t.tween_property(_partner, "scale", Vector2.ONE, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop_t.tween_property(_partner, "modulate", Color.WHITE, 0.32).set_trans(Tween.TRANS_SINE)
	pop_t.chain().tween_callback(func() -> void:
		_start_single_line(SCRIPT_BEAT_3, _begin_beat_4)
	)


func _begin_beat_4() -> void:
	_current_beat = 4
	beat_changed.emit(4)
	_speaker_label.text = "PROF. VON VALENCIUS"
	_start_single_line(SCRIPT_BEAT_4, _begin_beat_5)


func _begin_beat_5() -> void:
	_current_beat = 5
	beat_changed.emit(5)
	_is_id_setup_active = true
	_waiting_for_dialogue_advance = false
	_advance_chevron.visible = false
	_speaker_label.text = "PROF. VON VALENCIUS"
	_active_full_line = SCRIPT_BEAT_5
	_dialogue_label.text = SCRIPT_BEAT_5
	_dialogue_label.visible_characters = -1
	_is_typing = false

	# Smoothly glide partner off & ease Professor slightly right (subtle vignette fade) while spotlighting Player avatar!
	_player_actor.visible = true
	_player_actor.position = Vector2(-46.0, 92.0)
	_player_actor.scale = Vector2.ONE
	_player_actor.modulate = Color.WHITE
	_sync_trainer_id_preview()

	_id_holder.visible = true
	_id_holder.modulate.a = 0.0
	if is_instance_valid(_overworld_preview_panel):
		_overworld_preview_panel.visible = true
		_overworld_preview_panel.modulate.a = 0.0

	var t := _track_tween(create_tween().set_parallel(true))
	t.tween_property(_partner, "modulate:a", 0.0, 0.24)
	t.tween_property(_valencius, "position:x", 342.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_valencius, "modulate:a", 0.22, 0.32)
	t.tween_property(theater_backdrop, "spotlight_center_x", 66.0, 0.40).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(theater_backdrop, "spotlight_radius_x", 84.0, 0.40).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(_player_actor, "position:x", 54.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_id_holder, "modulate:a", 1.0, 0.30).set_trans(Tween.TRANS_SINE)
	if is_instance_valid(_overworld_preview_panel):
		t.tween_property(_overworld_preview_panel, "modulate:a", 1.0, 0.32).set_trans(Tween.TRANS_SINE)
	t.chain().tween_callback(func() -> void:
		_partner.visible = false
		if is_instance_valid(_confirm_id_btn):
			_confirm_id_btn.grab_focus()
	)


func select_gender(gender_id: String, sync_default_name: bool = true) -> void:
	var g := gender_id.strip_edges().to_lower()
	var target_idx := 1 if (g in ["female", "girl", "f", "scout_b", "player_female"]) else 0
	var prev_idx := _selected_style_idx
	_selected_style_idx = target_idx
	if sync_default_name and is_instance_valid(_name_input):
		var cur_txt := _name_input.text.strip_edges()
		if cur_txt.is_empty() or cur_txt == "Kai" or cur_txt == "Aurora":
			_name_input.text = str(AVATAR_STYLES[_selected_style_idx].get("default_name", "Kai"))
	_sync_trainer_id_preview()
	if prev_idx != target_idx:
		_play_intro_ui_tick()


func _cycle_avatar_style(delta_idx: int) -> void:
	var next_idx := posmod(_selected_style_idx + delta_idx, AVATAR_STYLES.size())
	select_gender(str(AVATAR_STYLES[next_idx].get("gender", "male")), true)


func _apply_quick_name(preset_name: String) -> void:
	if is_instance_valid(_name_input):
		_name_input.text = preset_name
	_play_intro_ui_tick()
	if is_instance_valid(_confirm_id_btn):
		_confirm_id_btn.grab_focus()


func _apply_quick_rival_name(preset_name: String) -> void:
	if is_instance_valid(_rival_name_input):
		_rival_name_input.text = preset_name
	_play_intro_ui_tick()
	if is_instance_valid(_confirm_rival_btn):
		_confirm_rival_btn.grab_focus()


func _toggle_ruleset() -> void:
	_selected_ruleset = "extinction" if _selected_ruleset == "standard" else "standard"
	_sync_trainer_id_preview()
	_play_intro_ui_tick()


func _sync_trainer_id_preview() -> void:
	var st: Dictionary = AVATAR_STYLES[_selected_style_idx]
	var is_male := str(st.get("gender", "male")) == "male"
	if is_instance_valid(_male_btn):
		_male_btn.text = "▶ MALE" if is_male else "MALE"
		_male_btn.add_theme_stylebox_override("normal", _make_obsidian_style(2, 3, COL_AMBER_FOCUS if is_male else Color(0.56, 0.44, 0.25, 0.68), 6))
		_male_btn.add_theme_color_override("font_color", COL_AMBER_FOCUS if is_male else COL_MUTED_IVORY)
	if is_instance_valid(_female_btn):
		_female_btn.text = "▶ FEMALE" if not is_male else "FEMALE"
		_female_btn.add_theme_stylebox_override("normal", _make_obsidian_style(2, 3, COL_AMBER_FOCUS if not is_male else Color(0.56, 0.44, 0.25, 0.68), 6))
		_female_btn.add_theme_color_override("font_color", COL_AMBER_FOCUS if not is_male else COL_MUTED_IVORY)
	if is_instance_valid(_avatar_style_label):
		_avatar_style_label.text = "%s TRAINER · %s" % [str(st["label"]), str(st.get("subtitle", ""))]
	if is_instance_valid(_player_actor):
		_player_actor.set_actor_texture(_resolve_player_tex(_selected_style_idx))
	if is_instance_valid(_overworld_preview_sprite):
		var ow_role := str(st.get("overworld_role", "player_male"))
		_overworld_preview_sprite.set_character_role(ow_role)
		_overworld_preview_sprite.set_facing_dir(Vector2.DOWN)
	if is_instance_valid(_ruleset_btn):
		if _selected_ruleset == "extinction":
			_ruleset_btn.text = "EXTINCTION MODE"
			_ruleset_btn.add_theme_color_override("font_color", Color(1.0, 0.56, 0.38))
			_ruleset_desc_label.text = "Permanent fainting and one catch per route"
		else:
			_ruleset_btn.text = "STANDARD MODE"
			_ruleset_btn.add_theme_color_override("font_color", COL_AMBER_FOCUS)
			_ruleset_desc_label.text = "Fainted partners recover at a Med-Bay"


func confirm_trainer_id() -> void:
	if not _is_id_setup_active:
		return
	_is_id_setup_active = false

	var st: Dictionary = AVATAR_STYLES[_selected_style_idx]
	var raw_name := _name_input.text.strip_edges() if is_instance_valid(_name_input) else str(st.get("default_name", "Aurora"))
	if raw_name.is_empty():
		raw_name = str(st.get("default_name", "Aurora"))
	var chosen_style := str(st["id"])
	var chosen_gender := str(st.get("gender", "male"))

	GameState.trainer_name = raw_name
	_chosen_player_name = raw_name
	GameState.trainer_style = chosen_style
	GameState.trainer_gender = chosen_gender
	if TrainerSettings != null:
		TrainerSettings.set_active_player_style(chosen_style, true)
	GameState.ruleset_mode = _selected_ruleset
	GameState.is_extinction_mode = (_selected_ruleset == "extinction")
	_play_intro_ui_advance()
	trainer_id_confirmed.emit(raw_name, chosen_style, _selected_ruleset)

	var out_t := _track_tween(create_tween().set_parallel(true))
	out_t.tween_property(_id_holder, "modulate:a", 0.0, 0.22)
	out_t.tween_property(_player_actor, "position:x", -46.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if is_instance_valid(_overworld_preview_panel):
		out_t.tween_property(_overworld_preview_panel, "modulate:a", 0.0, 0.18)
	out_t.chain().tween_callback(func() -> void:
		_id_holder.visible = false
		_player_actor.visible = false
		_begin_beat_6(raw_name)
	)


func _begin_beat_6(chosen_name: String) -> void:
	## Beat 6: Classic Pokémon Childhood Rival Naming Spotlight!
	_current_beat = 6
	_chosen_player_name = chosen_name
	beat_changed.emit(6)
	_is_rival_setup_active = true
	_waiting_for_dialogue_advance = false
	_advance_chevron.visible = false
	_speaker_label.text = "PROF. VON VALENCIUS"
	_active_full_line = SCRIPT_BEAT_6_RIVAL
	_dialogue_label.text = SCRIPT_BEAT_6_RIVAL
	_dialogue_label.visible_characters = -1
	_is_typing = false

	if is_instance_valid(_rival_actor):
		_rival_actor.set_actor_texture(_resolve_rival_tex())
		_rival_actor.visible = true
		_rival_actor.position = Vector2(-46.0, 92.0)
		_rival_actor.scale = Vector2.ONE
		_rival_actor.modulate = Color.WHITE
	if is_instance_valid(_overworld_preview_sprite):
		_overworld_preview_sprite.set_character_role("rival")
		_overworld_preview_sprite.set_facing_dir(Vector2.DOWN)
	if is_instance_valid(_overworld_preview_panel):
		_overworld_preview_panel.visible = true
		_overworld_preview_panel.modulate.a = 0.0
	if is_instance_valid(_rival_holder):
		_rival_holder.visible = true
		_rival_holder.modulate.a = 0.0

	var t := _track_tween(create_tween().set_parallel(true))
	t.tween_property(theater_backdrop, "spotlight_center_x", 66.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(theater_backdrop, "spotlight_radius_x", 84.0, 0.34).set_trans(Tween.TRANS_CUBIC)
	if is_instance_valid(_rival_actor):
		t.tween_property(_rival_actor, "position:x", 54.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if is_instance_valid(_rival_holder):
		t.tween_property(_rival_holder, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_SINE)
	if is_instance_valid(_overworld_preview_panel):
		t.tween_property(_overworld_preview_panel, "modulate:a", 1.0, 0.30).set_trans(Tween.TRANS_SINE)
	t.chain().tween_callback(func() -> void:
		if is_instance_valid(_confirm_rival_btn):
			_confirm_rival_btn.grab_focus()
	)


func confirm_rival_name() -> void:
	if not _is_rival_setup_active:
		return
	_is_rival_setup_active = false
	var raw_rival := _rival_name_input.text.strip_edges() if is_instance_valid(_rival_name_input) else "Rory"
	var chosen_rival := GameState.set_rival_name(raw_rival)
	_play_intro_ui_advance()
	rival_name_confirmed.emit(chosen_rival)

	var out_t := _track_tween(create_tween().set_parallel(true))
	if is_instance_valid(_rival_holder):
		out_t.tween_property(_rival_holder, "modulate:a", 0.0, 0.22)
	if is_instance_valid(_rival_actor):
		out_t.tween_property(_rival_actor, "position:x", -46.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if is_instance_valid(_overworld_preview_panel):
		out_t.tween_property(_overworld_preview_panel, "modulate:a", 0.0, 0.20)
	out_t.chain().tween_callback(func() -> void:
		if is_instance_valid(_rival_holder):
			_rival_holder.visible = false
		if is_instance_valid(_rival_actor):
			_rival_actor.visible = false
		if is_instance_valid(_overworld_preview_panel):
			_overworld_preview_panel.visible = false
		_begin_beat_7(_chosen_player_name, chosen_rival)
	)


func _begin_beat_7(chosen_name: String, chosen_rival: String) -> void:
	_current_beat = 7
	beat_changed.emit(7)
	_speaker_label.text = "PROF. VON VALENCIUS"

	_valencius.visible = true
	_player_actor.visible = true
	_player_actor.position = Vector2(390.0, 92.0)
	_player_actor.modulate = Color.WHITE
	var t := _track_tween(create_tween().set_parallel(true))
	t.tween_property(theater_backdrop, "spotlight_center_x", VIEW_W * 0.5, 0.36).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(theater_backdrop, "spotlight_radius_x", 122.0, 0.36).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(_valencius, "position:x", 136.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_valencius, "modulate:a", 1.0, 0.32)
	t.tween_property(_player_actor, "position:x", 248.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.chain().tween_callback(func() -> void:
		var line7 := SCRIPT_BEAT_6_FMT % [chosen_name, chosen_rival]
		if GameState.ng_plus_cycle > 0:
			var ng_lbl := ("New Game+%d" % GameState.ng_plus_cycle) if GameState.ng_plus_cycle > 1 else "New Game+"
			line7 = "%s! Welcome back for %s! Rival %s is already waiting—your Lv.5 carried-over partners are resting safely in your AmberBox!" % [chosen_name, ng_lbl, chosen_rival]
		_start_single_line(line7, _execute_amber_iris_handoff)
	)


func set_showcase_preview_beat_6_rival(sample_name: String = "Blue") -> void:
	## Deterministic frame helper for visual QC of the Rival Naming step!
	_kill_active_tweens()
	_is_completing = false
	_is_id_setup_active = false
	_is_rival_setup_active = true
	_current_beat = 6
	_fade_rect.color.a = 0.0
	_orb_flash_rect.color.a = 0.0
	_id_holder.visible = false
	_partner.visible = false
	_player_actor.visible = false
	_set_letterbox(true, 0.0)
	_valencius.visible = true
	_valencius.position = Vector2(342.0, 92.0)
	_valencius.modulate = Color(1.0, 1.0, 1.0, 0.22)
	theater_backdrop.spotlight_strength = 1.0
	theater_backdrop.spotlight_center_x = 66.0
	theater_backdrop.spotlight_radius_x = 84.0
	if is_instance_valid(_rival_actor):
		_rival_actor.set_actor_texture(_resolve_rival_tex())
		_rival_actor.visible = true
		_rival_actor.position = Vector2(54.0, 92.0)
		_rival_actor.scale = Vector2.ONE
		_rival_actor.modulate = Color.WHITE
	if is_instance_valid(_overworld_preview_sprite):
		_overworld_preview_sprite.set_character_role("rival")
		_overworld_preview_sprite.set_facing_dir(Vector2.DOWN)
	if is_instance_valid(_overworld_preview_panel):
		_overworld_preview_panel.visible = true
		_overworld_preview_panel.modulate.a = 1.0
	if is_instance_valid(_rival_holder):
		_rival_holder.visible = true
		_rival_holder.modulate.a = 1.0
	if is_instance_valid(_rival_name_input):
		_rival_name_input.text = sample_name
	_speaker_label.text = "PROF. VON VALENCIUS"
	_dialogue_holder.visible = true
	_dialogue_holder.modulate.a = 1.0
	_active_full_line = SCRIPT_BEAT_6_RIVAL
	_dialogue_label.text = SCRIPT_BEAT_6_RIVAL
	_dialogue_label.visible_characters = -1
	_is_typing = false
	_waiting_for_dialogue_advance = false
	_advance_chevron.visible = false


func _execute_amber_iris_handoff() -> void:
	if _is_completing:
		return
	_is_completing = true
	_waiting_for_dialogue_advance = false
	_advance_chevron.visible = false
	_set_letterbox(false, 0.42)

	_radial_wipe.visible = true
	_radial_wipe.progress = 0.0

	var t := _track_tween(create_tween())
	t.set_parallel(true)
	t.tween_property(_dialogue_holder, "modulate:a", 0.0, 0.24)
	t.tween_property(_valencius, "modulate:a", 0.0, 0.28)
	t.tween_property(_player_actor, "position", Vector2(VIEW_W * 0.5, 96.0), 0.32).set_trans(Tween.TRANS_SINE)
	t.chain()
	t.set_parallel(true)
	t.tween_property(_player_actor, "scale", Vector2(0.10, 0.10), 0.46).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_property(_player_actor, "modulate:a", 0.0, 0.44)
	t.tween_property(_radial_wipe, "progress", 1.0, 0.58).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(_finalize_to_lab)


func _finalize_to_lab() -> void:
	GameState.set_flag("intro_complete", true, false)
	GameState.set_flag("prof_valencia_intro_done", true, false)
	GameState.last_saved_scene_path = target_lab_scene_path
	if auto_save_on_complete:
		GameState.save_game()

	intro_completed.emit(target_lab_scene_path)
	if perform_scene_change and not target_lab_scene_path.is_empty() and is_inside_tree() and get_tree() != null:
		await GameState.transition_to_scene(target_lab_scene_path, "", 0.30)


# ==============================================================================
# Smooth Silent Text Reveal & Clean [Enter] / [Space] / Click Advancement
# ==============================================================================

func _start_single_line(line_text: String, on_done: Callable) -> void:
	_active_full_line = line_text
	_dialogue_done_callback = on_done
	_dialogue_label.text = _active_full_line
	_waiting_for_dialogue_advance = true

	var cps := GameState.get_typewriter_cps()
	if cps <= 0.0:
		_dialogue_label.visible_characters = -1
		_is_typing = false
		_advance_chevron.visible = true
	else:
		_visible_chars_f = 0.0
		_dialogue_label.visible_characters = 0
		_is_typing = true
		_advance_chevron.visible = false


func advance_dialogue() -> void:
	if not _waiting_for_dialogue_advance or _is_id_setup_active or _is_rival_setup_active or _is_completing:
		return
	if _is_typing:
		_is_typing = false
		_dialogue_label.visible_characters = -1
		_advance_chevron.visible = true
		return
	_waiting_for_dialogue_advance = false
	_advance_chevron.visible = false
	_play_intro_ui_advance()
	if _dialogue_done_callback.is_valid():
		var cb := _dialogue_done_callback
		_dialogue_done_callback = Callable()
		cb.call()


func _unhandled_input(event: InputEvent) -> void:
	# Use shoulder buttons to preview either appearance without moving input focus.
	if _is_id_setup_active and not _is_completing and not _name_input.has_focus():
		if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
			_cycle_avatar_style(-1 if event.button_index == JOY_BUTTON_LEFT_SHOULDER else 1)
			get_viewport().set_input_as_handled()

	if _is_id_setup_active or _is_rival_setup_active or _is_completing:
		return
	var pressed := event.is_action_pressed("ui_accept")
	if not pressed and InputMap.has_action("interact"):
		pressed = event.is_action_pressed("interact")
	if not pressed and event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		pressed = jb.pressed and jb.button_index in [JOY_BUTTON_A, JOY_BUTTON_START]
	if not pressed and event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E, KEY_Z]:
			pressed = true
	if not pressed and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		pressed = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	if pressed and _waiting_for_dialogue_advance:
		get_viewport().set_input_as_handled()
		advance_dialogue()


func _process(delta: float) -> void:
	_elapsed += delta
	if is_instance_valid(_overworld_preview_panel) and _overworld_preview_panel.visible and is_instance_valid(_overworld_preview_sprite):
		_overworld_preview_sprite.update_locomotion(Vector2.DOWN, true, false, delta)

	# Smooth silent text reveal (zero harsh per-letter typewriter beeps!)
	if _is_typing:
		var cps := GameState.get_typewriter_cps()
		if cps <= 0.0:
			_is_typing = false
			_dialogue_label.visible_characters = -1
			_advance_chevron.visible = true
		else:
			_visible_chars_f += maxf(34.0, cps) * delta
			var count := mini(_active_full_line.length(), int(floor(_visible_chars_f)))
			_dialogue_label.visible_characters = count
			if count >= _active_full_line.length():
				_is_typing = false
				_dialogue_label.visible_characters = -1
				_advance_chevron.visible = true

	# Gentle bobbing warm-gold continue chevron (▾)
	if is_instance_valid(_advance_chevron) and _advance_chevron.visible:
		_advance_chevron.position.y = 35.0 + sin(_elapsed * 5.2) * 2.0
		_advance_chevron.modulate.a = 0.65 + 0.35 * absf(sin(_elapsed * 4.0))

	# Subtle screen-pulse on Capture Orb reveal (integer-snapped to keep sprites razor-sharp!)
	if is_instance_valid(stage_camera):
		if _screen_pulse_amp > 0.04 and TrainerSettings.screen_shake_enabled:
			_screen_pulse_amp = maxf(0.0, _screen_pulse_amp - delta * 8.5)
			stage_camera.position = Vector2(VIEW_W * 0.5, VIEW_H * 0.5) + Vector2(
				roundf(randf_range(-_screen_pulse_amp, _screen_pulse_amp)),
				roundf(randf_range(-_screen_pulse_amp, _screen_pulse_amp))
			)
		else:
			_screen_pulse_amp = 0.0
			stage_camera.position = Vector2(VIEW_W * 0.5, VIEW_H * 0.5)


func get_current_beat() -> int:
	return _current_beat


func is_id_setup_active() -> bool:
	return _is_id_setup_active


func is_rival_setup_active() -> bool:
	return _is_rival_setup_active


func _make_gold_button(text: String, is_primary: bool) -> Button:
	var btn := Button.new()
	btn.text = text
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 7)
	var bg := Color("#145366") if is_primary else Color("#16263b")
	var border := COL_HAMMERED_GOLD if is_primary else Color(0.56, 0.44, 0.25, 0.68)
	btn.add_theme_stylebox_override("normal", _make_obsidian_style(3, 2, border, 5, bg))
	btn.add_theme_stylebox_override("hover", _make_obsidian_style(3, 2, COL_AMBER_FOCUS, 5, bg.lightened(0.14)))
	btn.add_theme_stylebox_override("focus", _make_obsidian_style(3, 2, COL_AMBER_FOCUS, 5, bg.lightened(0.18)))
	btn.add_theme_color_override("font_color", COL_AMBER_FOCUS if is_primary else COL_IVORY_TEXT)
	btn.add_theme_color_override("font_focus_color", COL_AMBER_FOCUS)
	return btn


func _make_obsidian_style(
	radius: int = 3,
	pad_v: int = 3,
	border_col: Color = COL_HAMMERED_GOLD,
	pad_h: int = 6,
	bg_col: Color = COL_OBSIDIAN_BG
) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg_col
	s.border_color = border_col
	s.anti_aliasing = false
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = float(pad_h)
	s.content_margin_right = float(pad_h)
	s.content_margin_top = float(pad_v)
	s.content_margin_bottom = float(pad_v)
	return s


func _style_label(
	lbl: Label,
	size: int,
	color: Color,
	outline_col: Color = Color(0.02, 0.03, 0.05, 0.94),
	outline_px: int = 1
) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", outline_col)
	lbl.add_theme_constant_override("outline_size", outline_px)


# ==============================================================================
# HD-2D Spotlight Theater Backdrop, Integer-Scaled Actors, Orb VFX & Warm Iris
# ==============================================================================

class _SpotlightTheaterBackdrop extends Node2D:
	var spotlight_strength: float = 0.0
	var spotlight_center_x: float = VIEW_W * 0.5
	var spotlight_radius_x: float = 112.0
	var crest_texture: Texture2D = null
	var _radial_glow_tex: GradientTexture2D = null
	var vista: Texture2D
	var _t: float = 0.0

	func _ready() -> void:
		vista = HD2DEnvironment.load_pixel_tex(HD2DFrontendStage.TITLE_SUNSET_PANORAMA_TEX_PATH)
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.24, 0.52, 0.78, 1.0])
		g.colors = PackedColorArray([
			Color(0.76, 0.48, 0.17, 0.72),
			Color(0.52, 0.32, 0.13, 0.56),
			Color(0.26, 0.16, 0.085, 0.36),
			Color(0.10, 0.075, 0.065, 0.16),
			Color(0.038, 0.040, 0.062, 0.0),
		])
		_radial_glow_tex = GradientTexture2D.new()
		_radial_glow_tex.gradient = g
		_radial_glow_tex.width = 256
		_radial_glow_tex.height = 256
		_radial_glow_tex.fill = GradientTexture2D.FILL_RADIAL
		_radial_glow_tex.fill_from = Vector2(0.5, 0.5)
		_radial_glow_tex.fill_to = Vector2(1.0, 0.5)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.90 + 0.10 * sin(_t * 1.9)
		var sx := spotlight_center_x

		# Observation deck. The same caldera and rail line lead into the field pass.
		draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color("#0c1729"))
		if vista:
			draw_texture_rect(vista, Rect2(0, -37, VIEW_W, 193), false, Color("#beb3cb"))
		draw_rect(Rect2(0, 0, VIEW_W, 132), Color("#0c183a56"))
		for x in [8, 90, 290, 372]:
			draw_rect(Rect2(x, 0, 5, 132), Color("#192538"))
			draw_rect(Rect2(x + 1, 0, 1, 132), Color("#a47352"))
			draw_rect(Rect2(x + 3, 0, 1, 132), Color("#508899"))
		for rail in [[122, 3, "#151832"], [123, 1, "#ffd691"], [127, 15, "#23384a"], [128, 1, "#5cb7bf"], [142, 1, "#866449"]]:
			draw_rect(Rect2(0, rail[0], VIEW_W, rail[1]), Color(rail[2]))
		for x in range(3, 384, 16):
			draw_rect(Rect2(x, 132, 10, 3), Color("#101b2d"))
			draw_rect(Rect2(x, 132, 6, 1), Color("#6be3dd") if x % 48 == 3 else Color("#577281"))

		if _radial_glow_tex != null and spotlight_strength > 0.01:
			var gw := 420.0
			var gh := 310.0
			var grect := Rect2(sx - gw * 0.5, 96.0 - gh * 0.5, gw, gh)
			draw_texture_rect(_radial_glow_tex, grect, false, Color(1.0, 1.0, 1.0, spotlight_strength * pulse))

		# 2. Slowly Rotating Translucent Amber-Helix / Fossil Ammonite Crest Watermark
		if crest_texture != null and spotlight_strength > 0.02:
			draw_set_transform(Vector2(sx, 94.0), _t * 0.065, Vector2(0.82, 0.82))
			var sz := crest_texture.get_size()
			draw_texture(crest_texture, -sz * 0.5, Color(1.0, 0.84, 0.48, 0.145 * spotlight_strength))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 3. Soft Overhead Golden Theater Spotlight Cone
		if spotlight_strength > 0.02:
			var top_hw := 26.0 * spotlight_strength
			var bot_hw := spotlight_radius_x * 1.05 * spotlight_strength
			draw_colored_polygon(PackedVector2Array([
				Vector2(sx - top_hw, 0.0),
				Vector2(sx + top_hw, 0.0),
				Vector2(sx + bot_hw, 158.0),
				Vector2(sx - bot_hw, 158.0),
			]), Color(1.0, 0.78, 0.36, 0.085 * spotlight_strength * pulse))

		# 4. Warm Obsidian Stage Floor & Illuminated Elliptical Floor Spotlight Pool
		draw_rect(Rect2(0.0, 144.0, VIEW_W, 96.0), Color(0.045, 0.044, 0.062, 0.92))
		draw_line(Vector2(0.0, 144.0), Vector2(VIEW_W, 144.0), Color(0.784, 0.608, 0.294, 0.26 * spotlight_strength), 1.0)

		if spotlight_strength > 0.02:
			var floor_c := Vector2(sx, 148.0)
			for layer in [
				[spotlight_radius_x * 1.12, 24.0, Color(0.68, 0.44, 0.16, 0.20 * spotlight_strength)],
				[spotlight_radius_x * 0.86, 17.5, Color(0.92, 0.64, 0.24, 0.26 * spotlight_strength * pulse)],
				[spotlight_radius_x * 0.54, 11.0, Color(1.0, 0.82, 0.42, 0.22 * spotlight_strength * pulse)],
			]:
				var rx := float(layer[0])
				var ry := float(layer[1])
				var col := layer[2] as Color
				var pts := PackedVector2Array()
				for i in range(36):
					var a := float(i) * (TAU / 36.0)
					pts.append(floor_c + Vector2(cos(a) * rx, sin(a) * ry))
				draw_colored_polygon(pts, col)

			# Delicate hammered-gold concentric spotlight floor rim
			var rim_pts := PackedVector2Array()
			for i in range(41):
				var a := float(i) * (TAU / 40.0)
				rim_pts.append(floor_c + Vector2(cos(a) * spotlight_radius_x * 0.90, sin(a) * 18.2))
			draw_polyline(rim_pts, Color(0.92, 0.72, 0.34, 0.38 * spotlight_strength), 1.0)


class _CrispStageActor extends Node2D:
	var integer_scale: float = 1.0
	var hop_mode: bool = false
	var shadow_offset_y: float = 58.0

	var _sprite: Sprite2D = null
	var _t: float = 0.0
	var _cheer_hop_t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite = Sprite2D.new()
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_sprite)

	func set_actor_texture(tex: Texture2D) -> void:
		if not is_instance_valid(_sprite):
			return
		_sprite.texture = tex
		var sc := maxf(1.0, floor(integer_scale))
		_sprite.scale = Vector2(sc, sc)
		_sprite.visible = tex != null
		queue_redraw()

	func trigger_cheerful_hop() -> void:
		_cheer_hop_t = 0.55

	func _process(delta: float) -> void:
		_t += delta
		var y_off := 0.0
		if _cheer_hop_t > 0.0:
			_cheer_hop_t = maxf(0.0, _cheer_hop_t - delta)
			var u := 1.0 - (_cheer_hop_t / 0.55)
			y_off = roundf(-absf(sin(u * PI * 2.0)) * 9.0)
		elif hop_mode:
			# Lively prehistoric partner breathing + periodic cheerful micro-hop (strictly pixel-snapped!)
			var cycle := fmod(_t * 0.34, 1.0)
			if cycle < 0.14:
				y_off = roundf(-sin((cycle / 0.14) * PI) * 6.0)
			else:
				y_off = roundf(sin(_t * 3.2) * 1.0)
		else:
			# Grounded subtle pixel-snapped idle breathing for Professor & Trainer
			y_off = roundf(sin(_t * 2.2) * 1.0)

		if is_instance_valid(_sprite) and _sprite.visible:
			# Compensate any mid-tween fractional actor coordinates so sprite ALWAYS renders on exact integer pixels!
			_sprite.position = Vector2(roundf(position.x) - position.x, roundf(position.y + y_off) - position.y)
		queue_redraw()

	func _draw() -> void:
		# Soft grounded elliptical theater shadow directly beneath feet
		var sh_pts := PackedVector2Array()
		var rx := 24.0 if not hop_mode else 21.0
		var ry := 6.0 if not hop_mode else 5.0
		for i in range(24):
			var a := float(i) * (TAU / 24.0)
			sh_pts.append(Vector2(cos(a) * rx, shadow_offset_y + sin(a) * ry))
		draw_colored_polygon(sh_pts, Color(0.015, 0.018, 0.030, 0.56))


class _AmberCaptureOrbVFX extends Node2D:
	var _active_toss: bool = false
	var _active_ring: bool = false
	var _start_pos: Vector2 = Vector2.ZERO
	var _end_pos: Vector2 = Vector2.ZERO
	var _duration: float = 0.42
	var _t: float = 0.0
	var _ring_t: float = 0.0
	var _on_pop: Callable = Callable()

	func play_toss(from_pos: Vector2, to_pos: Vector2, duration: float, on_pop_cb: Callable) -> void:
		_start_pos = from_pos
		_end_pos = to_pos
		_duration = maxf(0.12, duration)
		_t = 0.0
		_active_toss = true
		_active_ring = false
		_on_pop = on_pop_cb
		queue_redraw()

	func _process(delta: float) -> void:
		if _active_toss:
			_t += delta / _duration
			if _t >= 1.0:
				_t = 1.0
				_active_toss = false
				_active_ring = true
				_ring_t = 0.0
				if _on_pop.is_valid():
					var cb := _on_pop
					_on_pop = Callable()
					cb.call()
			queue_redraw()
		elif _active_ring:
			_ring_t += delta * 2.4
			if _ring_t >= 1.0:
				_active_ring = false
			queue_redraw()

	func _draw() -> void:
		if _active_toss:
			var p := _start_pos.lerp(_end_pos, _t)
			p.y -= sin(_t * PI) * 42.0
			# Gleaming Golden-Amber Capture Orb + trailing light motes
			for tr in [0.06, 0.12]:
				var tu := maxf(0.0, _t - tr)
				var tp := _start_pos.lerp(_end_pos, tu)
				tp.y -= sin(tu * PI) * 42.0
				draw_circle(tp, 3.0 * (1.0 - tr * 4.0), Color(1.0, 0.78, 0.30, 0.36))
			draw_circle(p, 7.8, Color(1.0, 0.80, 0.30, 0.28))
			draw_circle(p, 5.8, Color(0.08, 0.07, 0.10))
			draw_circle(p, 4.8, Color(0.96, 0.94, 0.89))
			var top_poly := PackedVector2Array()
			top_poly.append(p + Vector2(-4.8, 0.0))
			for pi in range(9):
				var ang := PI + (float(pi) / 8.0) * PI
				top_poly.append(p + Vector2(cos(ang) * 4.8, sin(ang) * 4.8))
			top_poly.append(p + Vector2(4.8, 0.0))
			draw_colored_polygon(top_poly, Color(0.92, 0.54, 0.14))
			draw_rect(Rect2(p.x - 5.0, p.y - 0.85, 10.0, 1.7), Color(0.08, 0.07, 0.10))
			draw_circle(p, 2.0, Color(0.08, 0.07, 0.10))
			draw_circle(p, 1.2, Color(1.0, 0.92, 0.56))
		if _active_ring:
			var r := lerpf(8.0, 52.0, _ring_t)
			var a := (1.0 - _ring_t) * 0.92
			draw_circle(_end_pos, r * 0.58, Color(1.0, 0.90, 0.58, a * 0.42))
			draw_arc(_end_pos, r, 0.0, TAU, 36, Color(1.0, 0.78, 0.28, a), lerpf(3.2, 1.0, _ring_t))
			draw_arc(_end_pos, r * 0.72, 0.0, TAU, 28, Color(1.0, 0.94, 0.70, a * 0.85), 1.5)


class _WarmAmberIrisWipe extends Control:
	var progress: float = 0.0

	func _process(_delta: float) -> void:
		if visible:
			queue_redraw()

	func _draw() -> void:
		var center := Vector2(VIEW_W * 0.5, 108.0)
		var r := lerpf(6.0, 270.0, progress)
		draw_circle(center, r, Color(0.98, 0.90, 0.72, clampf(progress * 1.22, 0.0, 1.0)))
		draw_arc(center, r, 0.0, TAU, 48, Color(0.96, 0.68, 0.22, 1.0 - progress * 0.35), 4.0)
		draw_arc(center, maxf(2.0, r - 9.0), 0.0, TAU, 44, Color(1.0, 0.92, 0.66, 1.0 - progress * 0.45), 2.0)
