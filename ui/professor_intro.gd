class_name ProfessorIntro
extends Node2D

## Upgraded Gen 5 (Black 2 & White 2) Professor Von Valencius Intro Scene.
## 5-Beat Choreography on a 2.5D Paleo-Tech Triassic Basin Research Stage:
##   Beat 1: Holographic spotlight reveal & Professor Von Valencius greeting
##   Beat 2: Parabolic Amber-Tech Orb toss + flash ring + lively companion showcase
##   Beat 3: Holographic Digital Trainer ID setup (Avatar Style, Name + Presets, Ruleset)
##   Beat 4: Cyan/amber glitch-line flash & Rival Vex teaser
##   Beat 5: Send-off line, classic Gen 5 player shrink + amber/white radial wipe -> Paleo-Lab

signal beat_changed(beat_index: int)
signal trainer_id_confirmed(trainer_name: String, trainer_style: String, ruleset_mode: String)
signal intro_completed(target_scene: String)

const VIEW_W: float = 384.0
const VIEW_H: float = 240.0

const AVATAR_STYLES: Array[Dictionary] = [
	{
		"id": "scout_a",
		"label": "FIELD SCOUT",
		"default_tex": "res://assets/characters/main_characters/trainers/player_a.png",
		"accent": Color(0.22, 0.92, 0.98),
	},
	{
		"id": "scout_b",
		"label": "TRAIL RANGER",
		"default_tex": "res://assets/characters/main_characters/trainers/player_b.png",
		"accent": Color(1.0, 0.72, 0.22),
	},
	{
		"id": "chrono_tech",
		"label": "CHRONO TECH",
		"default_tex": "res://assets/characters/main_characters/trainers/wren.png",
		"accent": Color(0.46, 0.96, 0.64),
	},
]

const QUICK_NAME_PRESETS: Array[String] = ["AURORA", "BRAM", "WREN", "KAI"]

const BEAT_1_LINES: Array[String] = [
	"Welcome to the Triassic Basin! I am Professor Von Valencius.",
	"Here, ancient prehistoric creatures thrive alongside modern paleo-tech!",
	"Trainers from across the basin rise to challenge the Eight Apex Trials.",
]

const BEAT_2_LINES: Array[String] = [
	"Meet Voltraptor—one of the spirited creatures you will train and battle alongside!",
	"Through fierce battles, creatures evolve and awaken primal amber energy.",
]

const BEAT_4_LINES: Array[String] = [
	"Ah—your rival Vex has already rushed ahead to my Paleo-Research Lab!",
	"Vex is eager to claim a partner first, so don't keep your rival waiting.",
]

const BEAT_5_LINES: Array[String] = [
	"Everything is registered on your Digital Trainer ID, %s!",
	"Your own legend in the Triassic Basin is about to begin!",
]

@export_group("Flow & Transitions")
@export_file("*.tscn") var target_lab_scene_path: String = "res://scenes/interiors/player_bedroom_interior.tscn"
@export var auto_start: bool = true
@export var perform_scene_change: bool = true
@export var auto_save_on_complete: bool = true
@export var pixel_font: Font

@export_group("Custom Pixel-Art Texture Overrides")
@export var valencius_texture: Texture2D
@export var partner_texture: Texture2D
@export var vex_texture: Texture2D
@export var player_textures: Array[Texture2D] = []

var stage_camera: Camera2D = null
var paleo_stage: _PaleoStageBackdrop = null
var amber_dust: CPUParticles2D = null
var data_motes: CPUParticles2D = null
var intro_ui: CanvasLayer = null

var _valencius: _StageCharacterActor = null
var _partner: _StageCharacterActor = null
var _player_actor: _StageCharacterActor = null
var _vex: _StageCharacterActor = null
var _orb_vfx: _AmberOrbVFX = null
var _orb_burst: CPUParticles2D = null
var _glitch_vfx: _GlitchBandOverlay = null
var _radial_wipe: _RadialWipeOverlay = null

var _dialogue_panel: PanelContainer = null
var _speaker_label: Label = null
var _dialogue_label: Label = null
var _advance_arrow: Label = null
var _fade_rect: ColorRect = null

var _id_panel: PanelContainer = null
var _avatar_style_label: Label = null
var _prev_style_btn: Button = null
var _next_style_btn: Button = null
var _name_input: LineEdit = null
var _ruleset_btn: Button = null
var _ruleset_desc_label: Label = null
var _confirm_id_btn: Button = null

var _current_beat: int = 0
var _line_queue: Array[String] = []
var _active_full_line: String = ""
var _visible_chars_f: float = 0.0
var _is_typing: bool = false
var _waiting_for_dialogue_advance: bool = false
var _last_blip_char: int = -1
var _dialogue_done_callback: Callable = Callable()

var _selected_style_idx: int = 0
var _selected_ruleset: String = "standard"
var _is_id_setup_active: bool = false
var _is_completing: bool = false
var _elapsed: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_structure()
	if AudioManager != null:
		AudioManager.enter_scenario("PROFESSOR_INTRO")
	if auto_start:
		start_intro()


func _ensure_structure() -> void:
	# 1. Stage Camera
	stage_camera = get_node_or_null("StageCamera") as Camera2D
	if stage_camera == null:
		stage_camera = Camera2D.new()
		stage_camera.name = "StageCamera"
		add_child(stage_camera)
	stage_camera.position = Vector2(VIEW_W * 0.5, VIEW_H * 0.5)
	stage_camera.enabled = true
	stage_camera.make_current()

	# 2. Lit 2.5D Paleo-Tech Research Stage Backdrop
	var existing_stage := get_node_or_null("PaleoStage")
	if existing_stage is _PaleoStageBackdrop:
		paleo_stage = existing_stage as _PaleoStageBackdrop
	else:
		if existing_stage != null:
			existing_stage.queue_free()
		paleo_stage = _PaleoStageBackdrop.new()
		paleo_stage.name = "PaleoStage"
		add_child(paleo_stage)
	paleo_stage.z_index = -5

	# 3. Ambient Amber Dust + Cyan Data Motes
	amber_dust = _ensure_particles("AmberDustParticles", Vector2(VIEW_W * 0.5, 224.0), Color(1.0, 0.72, 0.24, 0.65), 24, Vector2(-0.18, -1.0))
	data_motes = _ensure_particles("DataMoteParticles", Vector2(VIEW_W * 0.5, 220.0), Color(0.20, 0.94, 1.0, 0.60), 20, Vector2(0.0, -1.0))

	# 4. Stage Actors Container
	var actors := get_node_or_null("StageActors") as Node2D
	if actors == null:
		actors = Node2D.new()
		actors.name = "StageActors"
		add_child(actors)
	actors.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	actors.z_index = 2

	_valencius = _create_actor(actors, "ValenciusActor", _resolve_valencius_tex(), Color(0.92, 0.94, 0.98), Color(0.18, 0.90, 0.98), 76.0)
	_valencius.position = Vector2(-64.0, 110.0)
	_valencius.visible = false

	_partner = _create_actor(actors, "PartnerActor", _resolve_partner_tex(), Color(1.0, 0.74, 0.22), Color(0.22, 0.94, 1.0), 58.0)
	_partner.position = Vector2(246.0, 122.0)
	_partner.hop_mode = true
	_partner.visible = false

	_player_actor = _create_actor(actors, "PlayerActor", _resolve_player_tex(0), Color(0.22, 0.56, 0.92), Color(1.0, 0.74, 0.24), 72.0)
	_player_actor.position = Vector2(72.0, 112.0)
	_player_actor.visible = false

	_vex = _create_actor(actors, "VexActor", _resolve_vex_tex(), Color(0.16, 0.20, 0.30), Color(1.0, 0.44, 0.22), 76.0)
	_vex.position = Vector2(VIEW_W + 64.0, 110.0)
	_vex.visible = false

	# Kinetic Amber-Tech Orb Toss & Flash Burst VFX
	_orb_vfx = _AmberOrbVFX.new()
	_orb_vfx.name = "AmberOrbVFX"
	_orb_vfx.z_index = 6
	actors.add_child(_orb_vfx)

	_orb_burst = CPUParticles2D.new()
	_orb_burst.name = "OrbBurstParticles"
	_orb_burst.z_index = 7
	_orb_burst.one_shot = true
	_orb_burst.explosiveness = 0.92
	_orb_burst.amount = 28
	_orb_burst.lifetime = 0.55
	_orb_burst.spread = 180.0
	_orb_burst.gravity = Vector2(0.0, 30.0)
	_orb_burst.initial_velocity_min = 38.0
	_orb_burst.initial_velocity_max = 104.0
	_orb_burst.scale_amount_min = 2.0
	_orb_burst.scale_amount_max = 3.5
	_orb_burst.color = Color(1.0, 0.80, 0.30, 0.98)
	_orb_burst.emitting = false
	actors.add_child(_orb_burst)

	# 5. UI CanvasLayer (Dialogue, Digital Trainer ID, Glitch, Radial Wipe)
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

	_glitch_vfx = _GlitchBandOverlay.new()
	_glitch_vfx.name = "GlitchBandOverlay"
	_glitch_vfx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glitch_vfx.visible = false
	_glitch_vfx.z_index = 15
	ui_root.add_child(_glitch_vfx)

	_build_dialogue_box(ui_root)
	_build_trainer_id_panel(ui_root)

	_radial_wipe = _RadialWipeOverlay.new()
	_radial_wipe.name = "RadialWipeOverlay"
	_radial_wipe.set_anchors_preset(Control.PRESET_FULL_RECT)
	_radial_wipe.visible = false
	_radial_wipe.z_index = 35
	ui_root.add_child(_radial_wipe)

	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeOverlay"
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_fade_rect.z_index = 40
	ui_root.add_child(_fade_rect)


func _ensure_particles(p_name: String, pos: Vector2, col: Color, amount: int, dir: Vector2) -> CPUParticles2D:
	var p := get_node_or_null(p_name) as CPUParticles2D
	if p == null:
		p = CPUParticles2D.new()
		p.name = p_name
		add_child(p)
	p.position = pos
	p.z_index = -1
	p.amount = amount
	p.lifetime = 3.4
	p.preprocess = 1.5
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(190.0, 12.0)
	p.direction = dir
	p.spread = 18.0
	p.gravity = Vector2(0.0, -8.0)
	p.initial_velocity_min = 10.0
	p.initial_velocity_max = 26.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 2.6
	p.color = col
	p.emitting = true
	return p


func _create_actor(parent: Node2D, actor_name: String, tex: Texture2D, body_col: Color, trim_col: Color, target_h: float) -> _StageCharacterActor:
	var a := _StageCharacterActor.new()
	a.name = actor_name
	a.fallback_body_color = body_col
	a.fallback_trim_color = trim_col
	a.target_height = target_h
	parent.add_child(a)
	a.set_actor_texture(tex)
	return a


func _resolve_valencius_tex() -> Texture2D:
	if valencius_texture != null:
		return valencius_texture
	var tex := BW2SpriteAtlas.load_tex("res://assets/ui/intro_professor_portrait.png")
	if tex == null:
		tex = BW2SpriteAtlas.load_tex("res://assets/characters/main_characters/trainers/professor_von_valencius.png")
	if tex == null:
		tex = BW2SpriteAtlas.load_tex("res://assets/characters/prof_von_valencius.png")
	return tex


func _resolve_partner_tex() -> Texture2D:
	if partner_texture != null:
		return partner_texture
	return BW2SpriteAtlas.get_species_texture("voltraptor")


func _resolve_vex_tex() -> Texture2D:
	if vex_texture != null:
		return vex_texture
	return BW2SpriteAtlas.load_tex("res://assets/characters/rival_kael.png")


func _resolve_player_tex(style_idx: int) -> Texture2D:
	if style_idx >= 0 and style_idx < player_textures.size() and player_textures[style_idx] != null:
		return player_textures[style_idx]
	var clamped := clampi(style_idx, 0, AVATAR_STYLES.size() - 1)
	return BW2SpriteAtlas.load_tex(str(AVATAR_STYLES[clamped]["default_tex"]))


func _build_dialogue_box(parent: Control) -> void:
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.name = "DialoguePanel"
	_dialogue_panel.position = Vector2(10.0, 174.0)
	_dialogue_panel.size = Vector2(364.0, 58.0)
	_dialogue_panel.add_theme_stylebox_override(
		"panel",
		_make_style(Color(0.06, 0.09, 0.15, 0.96), Color(0.18, 0.92, 0.98), 2, 7)
	)
	parent.add_child(_dialogue_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	_dialogue_panel.add_child(vbox)

	var top_row := HBoxContainer.new()
	vbox.add_child(top_row)

	_speaker_label = Label.new()
	_speaker_label.text = "PROF. VON VALENCIUS"
	_speaker_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(_speaker_label, 8, Color(1.0, 0.84, 0.34))
	top_row.add_child(_speaker_label)

	_advance_arrow = Label.new()
	_advance_arrow.text = "▼"
	_advance_arrow.visible = false
	_style_label(_advance_arrow, 8, Color(0.24, 0.96, 1.0))
	top_row.add_child(_advance_arrow)

	_dialogue_label = Label.new()
	_dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_label(_dialogue_label, 8, Color(0.95, 0.97, 1.0))
	vbox.add_child(_dialogue_label)


func _build_trainer_id_panel(parent: Control) -> void:
	_id_panel = PanelContainer.new()
	_id_panel.name = "TrainerIDPanel"
	_id_panel.visible = false
	_id_panel.position = Vector2(126.0, 12.0)
	_id_panel.size = Vector2(246.0, 156.0)
	_id_panel.add_theme_stylebox_override(
		"panel",
		_make_style(Color(0.06, 0.10, 0.17, 0.96), Color(0.18, 0.92, 0.98), 2, 7)
	)
	parent.add_child(_id_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_id_panel.add_child(vbox)

	var header := Label.new()
	header.text = "DIGITAL TRAINER ID // REGISTRY"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(header, 8, Color(1.0, 0.88, 0.38))
	vbox.add_child(header)

	var accent_bar := ColorRect.new()
	accent_bar.custom_minimum_size = Vector2(0.0, 1.5)
	accent_bar.color = Color(1.0, 0.72, 0.22, 0.85)
	vbox.add_child(accent_bar)

	# 1. Avatar Style Selector Row
	var style_row := HBoxContainer.new()
	style_row.add_theme_constant_override("separation", 4)
	vbox.add_child(style_row)

	_prev_style_btn = _make_button("◀")
	_prev_style_btn.custom_minimum_size = Vector2(24.0, 18.0)
	_prev_style_btn.pressed.connect(_cycle_avatar_style.bind(-1))
	style_row.add_child(_prev_style_btn)

	_avatar_style_label = Label.new()
	_avatar_style_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_avatar_style_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_avatar_style_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_avatar_style_label, 8, Color(0.42, 0.96, 1.0))
	style_row.add_child(_avatar_style_label)

	_next_style_btn = _make_button("▶")
	_next_style_btn.custom_minimum_size = Vector2(24.0, 18.0)
	_next_style_btn.pressed.connect(_cycle_avatar_style.bind(1))
	style_row.add_child(_next_style_btn)

	# 2. Trainer Name LineEdit (max 12 chars)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 4)
	vbox.add_child(name_row)

	var name_tag := Label.new()
	name_tag.text = "NAME:"
	name_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(name_tag, 7, Color(0.84, 0.92, 1.0))
	name_row.add_child(name_tag)

	_name_input = LineEdit.new()
	_name_input.name = "TrainerNameInput"
	_name_input.text = "AURORA"
	_name_input.max_length = 12
	_name_input.placeholder_text = "ENTER NAME"
	_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_input.custom_minimum_size = Vector2(0.0, 19.0)
	if pixel_font != null:
		_name_input.add_theme_font_override("font", pixel_font)
	_name_input.add_theme_font_size_override("font_size", 8)
	_name_input.add_theme_stylebox_override("normal", _make_style(Color(0.10, 0.14, 0.22), Color(0.32, 0.72, 0.88), 1, 3))
	_name_input.add_theme_stylebox_override("focus", _make_style(Color(0.14, 0.20, 0.30), Color(1.0, 0.84, 0.30), 2, 3))
	_name_input.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
	_name_input.text_submitted.connect(func(_t: String) -> void:
		if is_instance_valid(_confirm_id_btn):
			_confirm_id_btn.grab_focus()
	)
	name_row.add_child(_name_input)

	# 3. Quick-Pick Name Preset Row
	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 3)
	vbox.add_child(preset_row)

	for preset_name in QUICK_NAME_PRESETS:
		var p_btn := _make_button(preset_name)
		p_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p_btn.custom_minimum_size = Vector2(0.0, 16.0)
		p_btn.pressed.connect(_apply_quick_name.bind(preset_name))
		preset_row.add_child(p_btn)

	# 4. Optional Ruleset Mode Toggle (Standard vs Extinction Mode)
	var rule_row := HBoxContainer.new()
	rule_row.add_theme_constant_override("separation", 4)
	vbox.add_child(rule_row)

	_ruleset_btn = _make_button("RULESET: STANDARD")
	_ruleset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ruleset_btn.custom_minimum_size = Vector2(0.0, 18.0)
	_ruleset_btn.pressed.connect(_toggle_ruleset)
	rule_row.add_child(_ruleset_btn)

	_ruleset_desc_label = Label.new()
	_ruleset_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_ruleset_desc_label, 6, Color(0.76, 0.88, 0.96))
	vbox.add_child(_ruleset_desc_label)

	# 5. Confirm Digital Trainer ID Button
	_confirm_id_btn = _make_button("CONFIRM TRAINER ID  ▶")
	_confirm_id_btn.custom_minimum_size = Vector2(0.0, 20.0)
	_confirm_id_btn.add_theme_stylebox_override("normal", _make_style(Color(0.10, 0.24, 0.32), Color(0.20, 0.94, 1.0), 1, 3))
	_confirm_id_btn.add_theme_stylebox_override("focus", _make_style(Color(0.16, 0.34, 0.42), Color(1.0, 0.86, 0.30), 2, 3))
	_confirm_id_btn.pressed.connect(confirm_trainer_id)
	vbox.add_child(_confirm_id_btn)

	_sync_trainer_id_preview()


# ==============================================================================
# 5-Beat Choreography
# ==============================================================================

func start_intro() -> void:
	_is_completing = false
	_is_id_setup_active = false
	_id_panel.visible = false
	_partner.visible = false
	_player_actor.visible = false
	_vex.visible = false
	_glitch_vfx.visible = false
	_radial_wipe.visible = false

	_begin_beat_1()


func _begin_beat_1() -> void:
	_current_beat = 1
	beat_changed.emit(1)
	_speaker_label.text = "PROF. VON VALENCIUS"
	_valencius.visible = true
	_valencius.position = Vector2(-56.0, 112.0)
	_valencius.modulate.a = 0.0
	paleo_stage.spotlight_width = 0.0

	var t := create_tween().set_parallel(true)
	t.tween_property(_fade_rect, "color:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
	t.tween_property(paleo_stage, "spotlight_width", 1.0, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_valencius, "position:x", VIEW_W * 0.5, 0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_valencius, "modulate:a", 1.0, 0.35)
	t.chain().tween_callback(func() -> void:
		_play_dialogue_lines(BEAT_1_LINES, _begin_beat_2)
	)


func _begin_beat_2() -> void:
	_current_beat = 2
	beat_changed.emit(2)
	_speaker_label.text = "PROF. VON VALENCIUS"
	_waiting_for_dialogue_advance = false
	_dialogue_label.text = "Let me introduce you to a partner from the Triassic Basin..."

	# Slide Von Valencius slightly left, toss Amber-Tech Orb in parabolic arc -> pop -> Voltraptor!
	var step_t := create_tween()
	step_t.tween_property(_valencius, "position:x", 136.0, 0.30).set_trans(Tween.TRANS_SINE)
	step_t.tween_callback(_launch_companion_orb_release)


func _launch_companion_orb_release() -> void:
	var start_pos := _valencius.position + Vector2(22.0, -14.0)
	var land_pos := Vector2(246.0, 124.0)
	BattleSFX.play_cue("orb_toss", self)
	_orb_vfx.play_toss(start_pos, land_pos, 0.42, _on_orb_popped.bind(land_pos))


func _on_orb_popped(land_pos: Vector2) -> void:
	BattleSFX.play_cue("orb_pop", self)
	BattleSFX.play_cue("creature_cry", self)

	_orb_burst.position = land_pos
	_orb_burst.restart()
	_orb_burst.emitting = true

	_partner.visible = true
	_partner.position = land_pos
	_partner.scale = Vector2(0.15, 0.15)
	_partner.modulate = Color(2.0, 1.8, 1.2, 1.0)

	var pop_t := create_tween().set_parallel(true)
	pop_t.tween_property(_partner, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop_t.tween_property(_partner, "modulate", Color.WHITE, 0.30).set_trans(Tween.TRANS_SINE)
	pop_t.chain().tween_callback(func() -> void:
		_play_dialogue_lines(BEAT_2_LINES, _begin_beat_3)
	)


func _begin_beat_3() -> void:
	_current_beat = 3
	beat_changed.emit(3)
	_is_id_setup_active = true
	_waiting_for_dialogue_advance = false
	_speaker_label.text = "PALEO-LINK REGISTRY"
	_dialogue_label.text = "Configure your Digital Trainer ID, then press CONFIRM."
	_advance_arrow.visible = false

	# Slide Von Valencius & partner gracefully offstage while presenting Player Avatar + ID Card
	var slide_t := create_tween().set_parallel(true)
	slide_t.tween_property(_valencius, "position:x", -72.0, 0.30).set_trans(Tween.TRANS_CUBIC)
	slide_t.tween_property(_partner, "position:x", VIEW_W + 72.0, 0.30).set_trans(Tween.TRANS_CUBIC)
	slide_t.chain().tween_callback(func() -> void:
		_valencius.visible = false
		_partner.visible = false
	)

	_player_actor.visible = true
	_player_actor.position = Vector2(-48.0, 112.0)
	_player_actor.scale = Vector2.ONE
	_sync_trainer_id_preview()

	_id_panel.visible = true
	_id_panel.modulate.a = 0.0
	var in_t := create_tween().set_parallel(true)
	in_t.tween_property(_player_actor, "position:x", 66.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	in_t.tween_property(_id_panel, "modulate:a", 1.0, 0.26).set_trans(Tween.TRANS_SINE)
	in_t.chain().tween_callback(func() -> void:
		if is_instance_valid(_next_style_btn):
			_next_style_btn.grab_focus()
	)


func _cycle_avatar_style(delta_idx: int) -> void:
	_selected_style_idx = posmod(_selected_style_idx + delta_idx, AVATAR_STYLES.size())
	_sync_trainer_id_preview()
	BattleSFX.play_cue("confirm", self)


func _apply_quick_name(preset_name: String) -> void:
	if is_instance_valid(_name_input):
		_name_input.text = preset_name
	BattleSFX.play_cue("confirm", self)
	if is_instance_valid(_confirm_id_btn):
		_confirm_id_btn.grab_focus()


func _toggle_ruleset() -> void:
	_selected_ruleset = "extinction" if _selected_ruleset == "standard" else "standard"
	_sync_trainer_id_preview()
	BattleSFX.play_cue("parry", self)


func _sync_trainer_id_preview() -> void:
	var st: Dictionary = AVATAR_STYLES[_selected_style_idx]
	if is_instance_valid(_avatar_style_label):
		_avatar_style_label.text = "%s (%d/%d)" % [str(st["label"]), _selected_style_idx + 1, AVATAR_STYLES.size()]
		_avatar_style_label.add_theme_color_override("font_color", st["accent"] as Color)
	if is_instance_valid(_player_actor):
		_player_actor.fallback_trim_color = st["accent"] as Color
		_player_actor.set_actor_texture(_resolve_player_tex(_selected_style_idx))
	if is_instance_valid(_ruleset_btn):
		if _selected_ruleset == "extinction":
			_ruleset_btn.text = "RULESET: EXTINCTION MODE"
			_ruleset_btn.add_theme_color_override("font_color", Color(1.0, 0.48, 0.34))
			_ruleset_desc_label.text = "EXTINCTION: Permadeath on 0 HP & 1st wild catch per zone"
		else:
			_ruleset_btn.text = "RULESET: STANDARD"
			_ruleset_btn.add_theme_color_override("font_color", Color(0.45, 0.96, 0.84))
			_ruleset_desc_label.text = "STANDARD: Balanced Mesozoic exploration & Trials"


func confirm_trainer_id() -> void:
	if not _is_id_setup_active:
		return
	_is_id_setup_active = false

	var chosen_name := _name_input.text.strip_edges().to_upper() if is_instance_valid(_name_input) else "SCOUT"
	if chosen_name.is_empty():
		chosen_name = "SCOUT"
	var chosen_style := str(AVATAR_STYLES[_selected_style_idx]["id"])

	GameState.trainer_name = chosen_name
	GameState.trainer_style = chosen_style
	GameState.is_extinction_mode = (_selected_ruleset == "extinction")
	BattleSFX.play_cue("level_up", self)
	trainer_id_confirmed.emit(chosen_name, chosen_style, _selected_ruleset)

	var out_t := create_tween().set_parallel(true)
	out_t.tween_property(_id_panel, "modulate:a", 0.0, 0.20)
	out_t.tween_property(_player_actor, "position:x", -56.0, 0.24)
	out_t.chain().tween_callback(func() -> void:
		_id_panel.visible = false
		_player_actor.visible = false
		_begin_beat_4()
	)


func _begin_beat_4() -> void:
	_current_beat = 4
	beat_changed.emit(4)
	_speaker_label.text = "PROF. VON VALENCIUS"
	BattleSFX.play_cue("glitch", self)

	# Brief cyan/amber glitch-line flash & Rival Vex slide-in
	_glitch_vfx.trigger_flash(0.32)
	_valencius.visible = true
	_valencius.position = Vector2(-56.0, 112.0)
	_vex.visible = true
	_vex.position = Vector2(VIEW_W + 56.0, 112.0)

	var t := create_tween().set_parallel(true)
	t.tween_property(_valencius, "position:x", 122.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_vex, "position:x", 262.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.chain().tween_callback(func() -> void:
		_play_dialogue_lines(BEAT_4_LINES, _begin_beat_5)
	)


func _begin_beat_5() -> void:
	_current_beat = 5
	beat_changed.emit(5)
	_speaker_label.text = "PROF. VON VALENCIUS"

	# Slide Vex out, bring Player Avatar center-stage beside Von Valencius for send-off
	_player_actor.visible = true
	_player_actor.position = Vector2(VIEW_W + 56.0, 112.0)
	_player_actor.scale = Vector2.ONE

	var t := create_tween().set_parallel(true)
	t.tween_property(_vex, "position:x", VIEW_W + 72.0, 0.26)
	t.tween_property(_valencius, "position:x", 112.0, 0.28)
	t.tween_property(_player_actor, "position:x", VIEW_W * 0.5 + 32.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.chain().tween_callback(func() -> void:
		_vex.visible = false
		var sendoff_lines: Array[String] = [
			BEAT_5_LINES[0] % GameState.trainer_name,
			BEAT_5_LINES[1],
		]
		_play_dialogue_lines(sendoff_lines, _execute_shrink_handoff)
	)


func _execute_shrink_handoff() -> void:
	if _is_completing:
		return
	_is_completing = true
	_waiting_for_dialogue_advance = false
	_advance_arrow.visible = false
	BattleSFX.play_cue("evolve", self)

	# Classic Gen 5 player-sprite shrink tween + glowing amber/white radial wipe
	_radial_wipe.visible = true
	_radial_wipe.progress = 0.0

	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(_dialogue_panel, "modulate:a", 0.0, 0.22)
	t.tween_property(_valencius, "modulate:a", 0.0, 0.26)
	t.tween_property(_player_actor, "position", Vector2(VIEW_W * 0.5, 118.0), 0.32).set_trans(Tween.TRANS_SINE)
	t.chain()
	t.set_parallel(true)
	t.tween_property(_player_actor, "scale", Vector2(0.08, 0.08), 0.52).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_property(_player_actor, "modulate:a", 0.0, 0.48)
	t.tween_property(_radial_wipe, "progress", 1.0, 0.62).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(_finalize_to_lab)


func _finalize_to_lab() -> void:
	GameState.set_flag("intro_complete", true, false)
	GameState.set_flag("prof_valencia_intro_done", true, false)
	GameState.last_saved_scene_path = target_lab_scene_path
	if auto_save_on_complete:
		GameState.save_game()

	intro_completed.emit(target_lab_scene_path)
	if perform_scene_change and not target_lab_scene_path.is_empty() and is_inside_tree() and get_tree() != null:
		get_tree().change_scene_to_file(target_lab_scene_path)


# ==============================================================================
# Snappy Typewriter Dialogue Engine (Driven by TrainerSettings Text Speed)
# ==============================================================================

func _play_dialogue_lines(lines: Array[String], on_done: Callable) -> void:
	_line_queue = lines.duplicate()
	_dialogue_done_callback = on_done
	_start_next_line()


func _start_next_line() -> void:
	if _line_queue.is_empty():
		_waiting_for_dialogue_advance = false
		_advance_arrow.visible = false
		if _dialogue_done_callback.is_valid():
			var cb := _dialogue_done_callback
			_dialogue_done_callback = Callable()
			cb.call()
		return

	_active_full_line = _line_queue.pop_front()
	_dialogue_label.text = _active_full_line
	_last_blip_char = -1
	_waiting_for_dialogue_advance = true

	var cps := GameState.get_typewriter_cps()
	if cps <= 0.0:
		_dialogue_label.visible_characters = -1
		_is_typing = false
		_advance_arrow.visible = true
	else:
		_visible_chars_f = 0.0
		_dialogue_label.visible_characters = 0
		_is_typing = true
		_advance_arrow.visible = false


func advance_dialogue() -> void:
	if not _waiting_for_dialogue_advance or _is_id_setup_active or _is_completing:
		return
	if _is_typing:
		# Tap-to-finish-line immediately
		_is_typing = false
		_dialogue_label.visible_characters = -1
		_advance_arrow.visible = true
		return
	BattleSFX.play_cue("confirm", self)
	_start_next_line()


func _unhandled_input(event: InputEvent) -> void:
	if _is_id_setup_active or _is_completing:
		return
	var pressed := event.is_action_pressed("ui_accept")
	if not pressed and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		pressed = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	if pressed and _waiting_for_dialogue_advance:
		get_viewport().set_input_as_handled()
		advance_dialogue()


func _process(delta: float) -> void:
	_elapsed += delta
	if _is_typing:
		var cps := GameState.get_typewriter_cps()
		if cps <= 0.0:
			_is_typing = false
			_dialogue_label.visible_characters = -1
			_advance_arrow.visible = true
		else:
			_visible_chars_f += cps * delta
			var count := mini(_active_full_line.length(), int(floor(_visible_chars_f)))
			_dialogue_label.visible_characters = count
			if count >= _last_blip_char + 3 and count < _active_full_line.length():
				_last_blip_char = count
				var ch := _active_full_line.substr(count, 1)
				if ch != " ":
					BattleSFX.play_text_blip(self, randf_range(0.92, 1.14))
			if count >= _active_full_line.length():
				_is_typing = false
				_dialogue_label.visible_characters = -1
				_advance_arrow.visible = true

	if is_instance_valid(_advance_arrow) and _advance_arrow.visible:
		_advance_arrow.modulate.a = 0.45 + 0.55 * absf(sin(_elapsed * 6.0))


func get_current_beat() -> int:
	return _current_beat


func is_id_setup_active() -> bool:
	return _is_id_setup_active


func _make_button(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 7)
	btn.add_theme_stylebox_override("normal", _make_style(Color(0.12, 0.16, 0.24), Color(0.36, 0.56, 0.74), 1, 2))
	btn.add_theme_stylebox_override("hover", _make_style(Color(0.18, 0.26, 0.38), Color(0.18, 0.92, 0.98), 1, 2))
	btn.add_theme_stylebox_override("focus", _make_style(Color(0.20, 0.30, 0.42), Color(1.0, 0.84, 0.30), 2, 2))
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
# Procedural 2.5D Paleo-Tech Stage, Actors, Orb Toss, Glitch & Radial Wipe VFX
# ==============================================================================

class _PaleoStageBackdrop extends Node2D:
	var spotlight_width: float = 0.0
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.68 + 0.32 * sin(_t * 3.0)
		var cyan := Color(0.18, 0.92, 0.98)
		var amber := Color(1.0, 0.70, 0.20)

		# Deep lit laboratory sky-dome gradient (replaces flat void)
		for y in range(0, 240, 4):
			var f := float(y) / 240.0
			var col := Color(0.05, 0.08, 0.15).lerp(Color(0.12, 0.16, 0.25), f)
			draw_rect(Rect2(0.0, float(y), VIEW_W, 5.0), col)

		# Layered storm-glass panoramic observation windows
		for side: float in [-1.0, 1.0]:
			var wx := 14.0 if side < 0.0 else (VIEW_W - 108.0)
			draw_rect(Rect2(wx, 18.0, 94.0, 118.0), Color(0.16, 0.22, 0.32))
			draw_rect(Rect2(wx + 3.0, 21.0, 88.0, 112.0), Color(0.07, 0.14, 0.22).lerp(cyan, 0.12 * pulse))
			# Distant basalt & volcanic horizon glow through storm-glass
			draw_colored_polygon(PackedVector2Array([
				Vector2(wx + 3.0, 133.0), Vector2(wx + 24.0, 96.0),
				Vector2(wx + 62.0, 108.0), Vector2(wx + 91.0, 133.0),
			]), Color(0.12, 0.10, 0.18))
			# Vertical pulsing amber/cyan energy conduits framing panels
			var cx := (wx + 99.0) if side < 0.0 else (wx - 5.0)
			draw_rect(Rect2(cx, 12.0, 3.0, 146.0), Color(amber.r, amber.g, amber.b, 0.75 * pulse))
			draw_rect(Rect2(wx + 3.0, 131.0, 88.0, 2.0), Color(cyan.r, cyan.g, cyan.b, 0.65 * pulse))

		# Research platform floor deck
		draw_rect(Rect2(0.0, 138.0, VIEW_W, 102.0), Color(0.09, 0.12, 0.18))
		draw_line(Vector2(0.0, 138.0), Vector2(VIEW_W, 138.0), Color(cyan.r, cyan.g, cyan.b, 0.45), 2.0)

		# Subtle rotating holographic floor projection grid (2.5D perspective ellipse)
		var floor_center := Vector2(VIEW_W * 0.5, 148.0)
		var ring_radii: Array[float] = [96.0, 68.0, 40.0]
		for ri in range(ring_radii.size()):
			var rx := ring_radii[ri]
			var ry := rx * 0.26
			var pts := PackedVector2Array()
			for step in range(33):
				var ang := float(step) * (TAU / 32.0)
				pts.append(floor_center + Vector2(cos(ang) * rx, sin(ang) * ry))
			var col := Color(cyan.r, cyan.g, cyan.b, 0.34 * pulse) if (ri != 1) else Color(amber.r, amber.g, amber.b, 0.42 * pulse)
			draw_polyline(pts, col, 1.2)

		for spoke in range(8):
			var ang := float(spoke) * (TAU / 8.0) + _t * 0.28
			var edge := floor_center + Vector2(cos(ang) * 96.0, sin(ang) * 25.0)
			draw_line(floor_center, edge, Color(cyan.r, cyan.g, cyan.b, 0.22), 1.0)

		# Holographic spotlight beam widening from overhead emitter
		if spotlight_width > 0.02:
			var half_top := 18.0 * spotlight_width
			var half_bot := 92.0 * spotlight_width
			draw_colored_polygon(PackedVector2Array([
				Vector2(VIEW_W * 0.5 - half_top, 0.0),
				Vector2(VIEW_W * 0.5 + half_top, 0.0),
				Vector2(VIEW_W * 0.5 + half_bot, 154.0),
				Vector2(VIEW_W * 0.5 - half_bot, 154.0),
			]), Color(cyan.r, cyan.g, cyan.b, 0.09 * pulse))


class _StageCharacterActor extends Node2D:
	var fallback_body_color: Color = Color(0.85, 0.90, 0.96)
	var fallback_trim_color: Color = Color(0.20, 0.92, 0.98)
	var target_height: float = 72.0
	var hop_mode: bool = false

	var _sprite: Sprite2D = null
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite = Sprite2D.new()
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_sprite)

	func set_actor_texture(tex: Texture2D) -> void:
		if not is_instance_valid(_sprite):
			return
		_sprite.texture = tex
		if tex != null:
			var h := maxf(1.0, tex.get_size().y)
			var sc := clampf(target_height / h, 0.25, 2.2)
			_sprite.scale = Vector2(sc, sc)
			_sprite.visible = true
		else:
			_sprite.visible = false
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		var y_bob := (-absf(sin(_t * 5.2)) * 7.5) if hop_mode else (sin(_t * 2.6) * 1.8)
		if is_instance_valid(_sprite) and _sprite.visible:
			_sprite.position.y = y_bob
		queue_redraw()

	func _draw() -> void:
		# Crisp ground shadow disc under actor
		draw_circle(Vector2(0.0, target_height * 0.44), 18.0, Color(0.02, 0.04, 0.08, 0.42))
		if is_instance_valid(_sprite) and _sprite.visible:
			return
		# Crisp procedural paleo-tech silhouette fallback if no custom texture provided
		var y_off := (-absf(sin(_t * 5.2)) * 7.5) if hop_mode else (sin(_t * 2.6) * 1.8)
		draw_rect(Rect2(-12.0, -14.0 + y_off, 24.0, 36.0), fallback_body_color)
		draw_rect(Rect2(-12.0, 2.0 + y_off, 24.0, 4.0), fallback_trim_color)
		draw_circle(Vector2(0.0, -24.0 + y_off), 10.0, Color(0.94, 0.80, 0.66))
		draw_rect(Rect2(-10.0, -34.0 + y_off, 20.0, 5.0), fallback_trim_color)


class _AmberOrbVFX extends Node2D:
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
		_duration = maxf(0.10, duration)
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
			_ring_t += delta * 2.6
			if _ring_t >= 1.0:
				_active_ring = false
			queue_redraw()

	func _draw() -> void:
		if _active_toss:
			var p := _start_pos.lerp(_end_pos, _t)
			p.y -= sin(_t * PI) * 44.0
			# Amber-Tech Stasis Orb + glowing energy trail
			draw_circle(p, 7.0, Color(1.0, 0.72, 0.22, 0.28))
			draw_circle(p, 4.8, Color(0.98, 0.62, 0.16))
			draw_rect(Rect2(p.x - 4.8, p.y - 0.8, 9.6, 1.6), Color(0.08, 0.12, 0.18))
			draw_circle(p, 1.8, Color(0.32, 0.96, 1.0))
		if _active_ring:
			var r := lerpf(8.0, 48.0, _ring_t)
			var a := (1.0 - _ring_t) * 0.92
			draw_circle(_end_pos, r * 0.55, Color(1.0, 0.94, 0.72, a * 0.40))
			draw_arc(_end_pos, r, 0.0, TAU, 32, Color(0.24, 0.96, 1.0, a), lerpf(3.5, 1.0, _ring_t))
			draw_arc(_end_pos, r * 0.72, 0.0, TAU, 28, Color(1.0, 0.78, 0.24, a), 1.5)


class _GlitchBandOverlay extends Control:
	var _time_left: float = 0.0

	func trigger_flash(duration: float = 0.30) -> void:
		_time_left = duration
		visible = true
		queue_redraw()

	func _process(delta: float) -> void:
		if _time_left <= 0.0:
			return
		_time_left = maxf(0.0, _time_left - delta)
		if _time_left <= 0.0:
			visible = false
		queue_redraw()

	func _draw() -> void:
		if _time_left <= 0.0:
			return
		var a := clampf(_time_left * 3.0, 0.0, 0.85)
		for i in range(8):
			var gy := fmod(float(i) * 29.0 + _time_left * 420.0, VIEW_H)
			var col := Color(0.18, 0.94, 1.0, a) if (i % 2 == 0) else Color(1.0, 0.68, 0.18, a)
			draw_rect(Rect2(0.0, gy, VIEW_W, 3.0), col)


class _RadialWipeOverlay extends Control:
	var progress: float = 0.0

	func _process(_delta: float) -> void:
		if visible:
			queue_redraw()

	func _draw() -> void:
		var center := Vector2(VIEW_W * 0.5, 118.0)
		var max_r := 260.0
		var r := lerpf(6.0, max_r, progress)
		# Expanding glowing amber/white radial handoff iris
		draw_circle(center, r, Color(1.0, 0.96, 0.86, clampf(progress * 1.25, 0.0, 1.0)))
		draw_arc(center, r, 0.0, TAU, 44, Color(1.0, 0.74, 0.22, 1.0 - progress * 0.4), 4.0)
		draw_arc(center, maxf(2.0, r - 8.0), 0.0, TAU, 40, Color(0.24, 0.96, 1.0, 1.0 - progress * 0.5), 2.0)
