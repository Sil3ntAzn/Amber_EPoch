class_name IntroSequence
extends Node2D

## Letterboxed 2.35:1 HD-2D Starting Intro Sequence for Amber Epoch.
## Plays a golden-hour 3D telephoto diorama pan across the Kindle Isles (Three Eras
## & the Amber Grid) using CutsceneDirector, then hands off seamlessly into
## ProfessorIntro (von Valencius spotlight + Poké Ball send-out + real cry +
## Digital Trainer ID -> Aurora's Bedroom 2F).

signal intro_beat_changed(beat_index: int)
signal intro_sequence_finished(next_scene: String)

const NEXT_SCENE_PATH: String = "res://ui/professor_intro.tscn"

const STORY_CAPTIONS: Array[Dictionary] = [
	{
		"era": "TRIASSIC DAWN • THE KINDLE ISLES",
		"text": "Three ancient eras survive side by side—Triassic basalt, Jurassic canopy, and Cretaceous spires.",
		"cam_pos": Vector3(-1.6, 2.45, 9.2),
		"cam_look": Vector3(-0.8, 0.95, -8.5),
		"beat": 1,
	},
	{
		"era": "THE AMBER CONDUIT GRID",
		"text": "Bound by resonant fossil spires, primal creatures and modern trainers walk the same horizon.",
		"cam_pos": Vector3(1.25, 2.16, 8.65),
		"cam_look": Vector3(0.65, 0.72, -8.5),
		"beat": 2,
	},
	{
		"era": "BASALT HAVEN • PALEO-LAB",
		"text": "Today, Professor von Valencius awaits a new Scout to claim their first partner.",
		"cam_pos": Vector3(0.0, 2.05, 8.2),
		"cam_look": Vector3(0.0, 0.90, -8.5),
		"beat": 3,
	},
]

@export var auto_start: bool = true
@export var perform_scene_change: bool = true
@export var beat_duration_sec: float = 3.2

var hd2d_stage: HD2DFrontendStage = null
var director: CutsceneDirector = null
var _ui_layer: CanvasLayer = null
var _caption_card: PanelContainer = null
var _era_label: Label = null
var _body_label: Label = null
var _skip_label: Label = null
var _fade_rect: ColorRect = null
var _camera_pan: Tween = null

var _beat_index: int = 0
var _beat_timer: float = 0.0
var _is_finished: bool = false
var _preview_frozen: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_structure()
	if AudioManager != null:
		AudioManager.enter_isolated_intro_audio(1.2, -4.0)
	if auto_start:
		start_sequence()


func _ensure_structure() -> void:
	hd2d_stage = get_node_or_null("HD2DIntroStage") as HD2DFrontendStage
	if hd2d_stage == null:
		hd2d_stage = HD2DFrontendStage.new()
		hd2d_stage.name = "HD2DIntroStage"
		add_child(hd2d_stage)
		hd2d_stage.setup_stage("cinematic")
	hd2d_stage.external_camera_control = true
	if is_instance_valid(hd2d_stage.camera):
		hd2d_stage.camera.fov = 30.0

	director = get_node_or_null("CutsceneDirector") as CutsceneDirector
	if director == null:
		director = CutsceneDirector.new()
		director.name = "CutsceneDirector"
		add_child(director)

	_ui_layer = get_node_or_null("IntroCaptionsLayer") as CanvasLayer
	if _ui_layer == null:
		_ui_layer = CanvasLayer.new()
		_ui_layer.name = "IntroCaptionsLayer"
		_ui_layer.layer = director.layer + 1
		add_child(_ui_layer)

	var root := Control.new()
	root.name = "CaptionRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://ui/amber_hd2d_theme.tres"):
		root.theme = load("res://ui/amber_hd2d_theme.tres") as Theme
	_ui_layer.add_child(root)

	# Sleek translucent obsidian caption plate nestled cleanly above the lower 2.35:1 bar
	_caption_card = PanelContainer.new()
	_caption_card.name = "StoryCaptionCard"
	_caption_card.position = Vector2(24.0, 154.0)
	_caption_card.size = Vector2(336.0, 52.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.11, 0.86)
	style.border_color = Color(0.84, 0.69, 0.36, 0.88)
	style.set_border_width_all(1)
	style.border_width_left = 3
	style.set_corner_radius_all(3)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	style.anti_aliasing = false
	_caption_card.add_theme_stylebox_override("panel", style)
	root.add_child(_caption_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	_caption_card.add_child(vbox)

	_era_label = Label.new()
	_era_label.name = "EraLabel"
	_era_label.add_theme_font_size_override("font_size", 7)
	_era_label.add_theme_color_override("font_color", Color(0.95, 0.79, 0.42))
	_era_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_era_label.add_theme_constant_override("shadow_offset_x", 1)
	_era_label.add_theme_constant_override("shadow_offset_y", 1)
	vbox.add_child(_era_label)

	_body_label = Label.new()
	_body_label.name = "BodyLabel"
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.add_theme_font_size_override("font_size", 8)
	_body_label.add_theme_color_override("font_color", Color(0.96, 0.94, 0.89))
	_body_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_body_label.add_theme_constant_override("shadow_offset_x", 1)
	_body_label.add_theme_constant_override("shadow_offset_y", 1)
	vbox.add_child(_body_label)

	_skip_label = Label.new()
	_skip_label.name = "SkipHint"
	_skip_label.text = "[ENTER / E] CONTINUE"
	_skip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_label.position = Vector2(236.0, 222.0)
	_skip_label.size = Vector2(138.0, 14.0)
	_skip_label.add_theme_font_size_override("font_size", 6)
	_skip_label.add_theme_color_override("font_color", Color(0.86, 0.79, 0.62, 0.85))
	root.add_child(_skip_label)

	_fade_rect = ColorRect.new()
	_fade_rect.name = "IntroFadeRect"
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	root.add_child(_fade_rect)


func start_sequence() -> void:
	_is_finished = false
	_beat_index = 0
	_beat_timer = 0.0
	if is_instance_valid(director):
		director.set_letterbox(true, 0.0)
	_apply_beat(0, true)
	_caption_card.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)


func set_preview_frame(beat_idx: int = 1) -> void:
	## Deterministic crisp frame helper for automated visual captures!
	_preview_frozen = true
	if is_instance_valid(director):
		director.set_letterbox(true, 0.0)
	if is_instance_valid(_fade_rect):
		_fade_rect.color.a = 0.0
	_apply_beat(clampi(beat_idx, 0, STORY_CAPTIONS.size() - 1), true)
	if is_instance_valid(_caption_card):
		_caption_card.modulate.a = 1.0


func _apply_beat(idx: int, instant_cam: bool = false) -> void:
	_beat_index = idx
	_beat_timer = 0.0
	var info: Dictionary = STORY_CAPTIONS[idx]
	if is_instance_valid(_era_label):
		_era_label.text = str(info["era"])
	if is_instance_valid(_body_label):
		_body_label.text = str(info["text"])
	if is_instance_valid(hd2d_stage):
		hd2d_stage.set_cinematic_beat(int(info["beat"]))
		if is_instance_valid(hd2d_stage.camera):
			var c_pos: Vector3 = info["cam_pos"] as Vector3
			var c_look: Vector3 = info["cam_look"] as Vector3
			var camera_pose := Transform3D(Basis.IDENTITY, c_pos).looking_at(c_look, Vector3.UP)
			if is_instance_valid(_camera_pan):
				_camera_pan.kill()
			if instant_cam:
				hd2d_stage.camera.global_transform = camera_pose
			else:
				_camera_pan = create_tween()
				_camera_pan.tween_property(hd2d_stage.camera, "global_transform", camera_pose, maxf(1.2, beat_duration_sec * 0.82)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if not instant_cam and is_instance_valid(_caption_card):
		_caption_card.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_caption_card, "modulate:a", 1.0, 0.30).set_trans(Tween.TRANS_SINE)
	intro_beat_changed.emit(idx)


func _process(delta: float) -> void:
	if _is_finished or _preview_frozen:
		return
	_beat_timer += delta
	if _beat_timer >= beat_duration_sec:
		_advance_or_finish()


func _unhandled_input(event: InputEvent) -> void:
	if _is_finished:
		return
	var triggered := event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")
	if not triggered and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_Z]:
			triggered = true
	if not triggered and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			triggered = true
	if triggered:
		get_viewport().set_input_as_handled()
		if AudioManager != null:
			AudioManager.play_ui_sfx("confirm", -6.0)
		_advance_or_finish()


func _advance_or_finish() -> void:
	if _is_finished:
		return
	if _beat_index + 1 < STORY_CAPTIONS.size():
		_apply_beat(_beat_index + 1)
	else:
		finish_intro()


func finish_intro() -> void:
	if _is_finished:
		return
	_is_finished = true
	intro_sequence_finished.emit(NEXT_SCENE_PATH)
	if perform_scene_change and is_inside_tree():
		var tw := create_tween()
		tw.tween_property(_fade_rect, "color:a", 1.0, 0.35)
		await tw.finished
		await GameState.transition_to_scene(NEXT_SCENE_PATH, "", 0.22)
