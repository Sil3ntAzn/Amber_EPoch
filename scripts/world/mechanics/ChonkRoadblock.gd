class_name ChonkRoadblock
extends Area2D

## Cinnamoroll-inspired Chonk 2.0 Overworld Roadblock Event.
## - Default animation: `sleeping` (rotund snow-white Chonk snoozing on the shortcut
##   bridge with tiny rising `Zzz` particles and its Sweet Strawberry tucked in paw).
## - Blocks player passage with a massive ~64x48 elliptical StaticBody2D collider
##   and grounded soft elliptical contact shadow, fully Y-sorted.
## - Playing the Amber Flute (`[E] PLAY AMBER FLUTE`) triggers the `waking` sequence:
##   ears perk up, eyes open into happy blue curves, tummy bounces, inspects the
##   player & strawberry, then launches the Chonk 2.0 boss battle (or moves aside).

signal roadblock_interacted(message: String)
signal roadblock_woke(species_id: String)
signal roadblock_battle_started(payload: Dictionary)
signal roadblock_moved_aside()

const OVERWORLD_SHEET_PATH: String = "res://assets/pokemon/chonk/chonk_2_0_overworld.png"
const FRAME_SIZE: Vector2i = Vector2i(64, 64)
const FRAME_COUNT: int = 4

@export var encounter_level: int = 35
@export var resolve_flag: String = "sleeping_snorlax_resolved"
@export var capture_flag: String = "chonk_2_0_caught"
@export var homage_event_id: String = "sleeping_snorlax"
@export var habitat_id: String = "triassic_basin"
@export var return_scene_path: String = "res://scenes/overworld/route_1.tscn"
@export var perform_scene_change: bool = true

var _player_in_range: bool = false
var _player_ref: Node = null
var _busy: bool = false
var _waking_active: bool = false
var _anim_t: float = 0.0
var _bounce_y_px: float = 0.0
var _scale_mul: Vector2 = Vector2.ONE
var _current_frame_idx: int = 0
var _last_toast: String = ""
var _last_payload: Dictionary = {}
var _active_choice_modal: CanvasLayer = null
var _linked_3d_root: Node3D = null
var _last_interact_msec: int = -1000

@onready var roadblock_chonk: AnimatedSprite2D = get_node_or_null("RoadblockChonk") as AnimatedSprite2D
@onready var roadblock_blocker: StaticBody2D = get_node_or_null("RoadblockBlocker") as StaticBody2D
@onready var blocker_shape: CollisionShape2D = get_node_or_null("RoadblockBlocker/CollisionShape2D") as CollisionShape2D
@onready var ground_shadow: Polygon2D = get_node_or_null("GroundShadow") as Polygon2D
@onready var snore_particles: CPUParticles2D = get_node_or_null("SnoreZzzParticles") as CPUParticles2D
@onready var prompt_label: Label = get_node_or_null("InteractPrompt") as Label

static var _zzz_tex_cache: ImageTexture = null
static var _zzz_label_tex_cache: ImageTexture = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	y_sort_enabled = true
	position = position.round()

	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("chonk_roadblocks"):
		add_to_group("chonk_roadblocks")
	if not is_in_group("classic_homage_events"):
		add_to_group("classic_homage_events")

	_ensure_nodes_built()
	_configure_sprite_frames()
	_configure_snore_particles()
	_configure_prompt_label()

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	if GameState != null:
		if GameState.has_signal("homage_event_resolved") and not GameState.homage_event_resolved.is_connected(_on_homage_resolved):
			GameState.homage_event_resolved.connect(_on_homage_resolved)
		if GameState.has_signal("story_flag_changed") and not GameState.story_flag_changed.is_connected(_on_story_flag_changed):
			GameState.story_flag_changed.connect(_on_story_flag_changed)

	_enter_sleeping_state()
	refresh_visibility()


func _exit_tree() -> void:
	if is_instance_valid(_active_choice_modal):
		_active_choice_modal.queue_free()
		_active_choice_modal = null
	if GameState != null:
		if GameState.has_signal("homage_event_resolved") and GameState.homage_event_resolved.is_connected(_on_homage_resolved):
			GameState.homage_event_resolved.disconnect(_on_homage_resolved)
		if GameState.has_signal("story_flag_changed") and GameState.story_flag_changed.is_connected(_on_story_flag_changed):
			GameState.story_flag_changed.disconnect(_on_story_flag_changed)


func link_3d_visual(node_3d: Node3D) -> void:
	_linked_3d_root = node_3d
	refresh_visibility()


func _on_homage_resolved(eid: String, _outcome: String, _summary: Dictionary) -> void:
	if eid == homage_event_id or eid == "sleeping_snorlax":
		refresh_visibility()


func _on_story_flag_changed(flag_key: String, _val: Variant) -> void:
	if flag_key == resolve_flag or flag_key == capture_flag or flag_key == "has_amber_flute":
		refresh_visibility()
		_update_prompt_text()


func is_resolved() -> bool:
	if GameState == null:
		return false
	if GameState.sleeping_snorlax_resolved:
		return true
	if not resolve_flag.is_empty() and GameState.has_method("has_flag") and GameState.has_flag(resolve_flag):
		return true
	if not capture_flag.is_empty() and GameState.has_method("has_flag") and GameState.has_flag(capture_flag):
		return true
	return false


func should_be_visible() -> bool:
	return not is_resolved()


func refresh_visibility() -> void:
	var vis := should_be_visible()
	visible = vis
	monitoring = vis
	monitorable = vis
	if is_instance_valid(blocker_shape):
		blocker_shape.set_deferred("disabled", not vis)
	if is_instance_valid(snore_particles):
		snore_particles.emitting = vis and not _waking_active
	if is_instance_valid(prompt_label):
		prompt_label.visible = vis and _player_in_range and not _busy and not _waking_active
	if is_instance_valid(_linked_3d_root):
		_linked_3d_root.visible = vis


func _process(delta: float) -> void:
	if not visible:
		return
	_anim_t += delta
	if is_instance_valid(roadblock_chonk):
		if _waking_active:
			roadblock_chonk.scale = _scale_mul
			roadblock_chonk.position = Vector2(0.0, roundf(-8.0 - _bounce_y_px))
			_current_frame_idx = _resolve_sheet_frame_index()
		else:
			# Soft rotund sleeping breath cycle (strawberry tucked in paw)
			var s := sin(_anim_t * 2.15) * 0.045
			_scale_mul = Vector2(1.0 + s, 1.0 - s)
			roadblock_chonk.scale = _scale_mul
			roadblock_chonk.position = Vector2(0.0, -8.0)
			_current_frame_idx = _resolve_sheet_frame_index()
	if is_instance_valid(ground_shadow):
		var sh_s := clampf(1.0 - (_bounce_y_px / 32.0) * 0.25, 0.72, 1.06)
		ground_shadow.scale = Vector2(sh_s * (1.0 + (_scale_mul.x - 1.0) * 0.5), sh_s)


func _resolve_sheet_frame_index() -> int:
	if not is_instance_valid(roadblock_chonk):
		return 0
	var anim_name := str(roadblock_chonk.animation)
	var f := roadblock_chonk.frame
	match anim_name:
		"sleeping":
			return clampi(f, 0, 1)
		"waking":
			return clampi(2 + f, 2, 3)
		"idle_awake":
			return 3
	return 0


func get_visual_state_for_3d() -> Dictionary:
	return {
		"visible": visible,
		"frame": _current_frame_idx,
		"waking": _waking_active,
		"scale_x": _scale_mul.x,
		"scale_y": _scale_mul.y,
		"bounce_y_px": _bounce_y_px,
		"snoring": visible and not _waking_active,
	}


func get_current_animation() -> String:
	return str(roadblock_chonk.animation) if is_instance_valid(roadblock_chonk) else ""


func get_last_toast() -> String:
	return _last_toast


func get_last_payload() -> Dictionary:
	return _last_payload.duplicate(true)


func get_roadblock_ellipse_size() -> Vector2:
	if is_instance_valid(blocker_shape) and blocker_shape.shape is CapsuleShape2D:
		var cap := blocker_shape.shape as CapsuleShape2D
		# Rotated 90 degrees -> width = height (64), height = radius * 2 (48)
		return Vector2(cap.height, cap.radius * 2.0)
	return Vector2.ZERO


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") or body.name == "OverworldPlayer":
		_player_in_range = true
		_player_ref = body
		_update_prompt_text()
		if is_instance_valid(prompt_label):
			prompt_label.visible = visible and not _busy and not _waking_active


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player") or body.name == "OverworldPlayer":
		_player_in_range = false
		if _player_ref == body:
			_player_ref = null
		if is_instance_valid(prompt_label):
			prompt_label.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _player_in_range or _busy or is_instance_valid(_active_choice_modal):
		return
	if MesozoicUIStyle != null and (MesozoicUIStyle.is_any_dialogue_open() or MesozoicUIStyle.get_active_modal_count() > 0):
		return
	var pressed := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if not pressed and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_E:
			pressed = true
	if pressed:
		if Time.get_ticks_msec() - _last_interact_msec < 200:
			return
		get_viewport().set_input_as_handled()
		interact(_player_ref)


func interact(actor: Node = null, auto_choice: String = "") -> Dictionary:
	## Interacts with Chonk 2.0 on the shortcut bridge.
	## `auto_choice`: "" (live choice modal), "accept" (play Amber Flute -> wake & battle),
	## "move_aside" (play Amber Flute -> wake & gently clear the bridge), "decline" (let it nap).
	if not should_be_visible() or _busy:
		return { "ok": false, "reason": "inactive" }
	if auto_choice.is_empty() and actor != null and Time.get_ticks_msec() - _last_interact_msec < 160:
		return { "ok": false, "reason": "debounced" }
	_last_interact_msec = Time.get_ticks_msec()
	if is_instance_valid(actor):
		_player_ref = actor

	if GameState == null or not GameState.has_amber_flute:
		var snooze_msg := "A colossal, fluffy Chonk 2.0 is snoozing across the bridge, hugging its Sweet Strawberry... The sweet melody of the AMBER FLUTE might wake it! (Hint: Search the glowing Amber Shrine in Route 1's northwest clearing to find the Amber Flute!)"
		_play_sleepy_wiggle()
		if MissionManager != null and MissionManager.has_method("discover_chonk_hint_mission"):
			MissionManager.discover_chonk_hint_mission(false)
		if auto_choice.is_empty() and DisplayServer.get_name() != "headless" and is_inside_tree():
			_last_toast = snooze_msg
			roadblock_interacted.emit(snooze_msg)
			ClassicHomagePayloads.show_dialogue_lines(
				self,
				"SLEEPING CHONK 2.0",
				PackedStringArray([
					"A colossal, fluffy Chonk 2.0 is snoozing across the shortcut bridge, hugging its prized Sweet Strawberry!",
					"Only the sweet melody of the AMBER FLUTE can wake it. (Hint: Search the glowing Amber Shrine in Route 1's northwest clearing!)",
				])
			)
		else:
			_emit_toast(snooze_msg)
		return { "ok": false, "blocked_by_flute": true, "message": snooze_msg }

	var dlg := "Chonk 2.0 is snoozing across the bridge, clutching its prized Sweet Strawberry. Play the AMBER FLUTE to wake it?"

	var accept_fn := func(immediate: bool = false) -> Dictionary:
		return _execute_amber_flute_wake(false, immediate)

	var move_aside_fn := func(immediate: bool = false) -> Dictionary:
		return _execute_amber_flute_wake(true, immediate)

	var decline_fn := func() -> Dictionary:
		_emit_toast("You let Chonk 2.0 keep napping with its Sweet Strawberry.")
		return { "ok": true, "woke_snorlax": false, "woke_chonk": false, "started_battle": false }

	if auto_choice == "accept":
		return accept_fn.call(true)
	if auto_choice == "move_aside":
		return move_aside_fn.call(true)
	if auto_choice == "decline":
		return decline_fn.call()

	_active_choice_modal = ClassicHomagePayloads.show_choice_modal(
		self,
		"CHONK 2.0 · BRIDGE ROADBLOCK",
		"[E] PLAY AMBER FLUTE",
		dlg,
		"PLAY AMBER FLUTE",
		"LET IT NAP",
		func() -> void: accept_fn.call(false),
		func() -> void: decline_fn.call()
	)
	return { "ok": true, "choice": "prompted" }


func _execute_amber_flute_wake(move_aside_only: bool, immediate: bool) -> Dictionary:
	_busy = true
	_waking_active = true
	if is_instance_valid(prompt_label):
		prompt_label.visible = false
	if is_instance_valid(snore_particles):
		snore_particles.emitting = false

	if AudioManager != null and AudioManager.has_method("play_jingle"):
		AudioManager.play_jingle("item_get")
	ClassicHomagePayloads.play_official_cry("chonk_2_0")

	_trigger_waking_animation()
	roadblock_woke.emit("chonk_2_0")

	if move_aside_only:
		_emit_toast("The Amber Flute's sweet melody echoed! Chonk 2.0's ears perked up, its happy blue eyes beamed, and it waddled aside with its Sweet Strawberry!")
		_finish_move_aside()
		_busy = false
		return {
			"ok": true,
			"woke_snorlax": true,
			"woke_chonk": true,
			"moved_aside": true,
			"started_battle": false,
		}

	_emit_toast("The Amber Flute's sweet melody echoed! Chonk 2.0's ears perked up, its tummy bounced, and it fiercely guarded its Sweet Strawberry!")
	var payload := ClassicHomagePayloads.build_chonk_roadblock_payload(return_scene_path, encounter_level)
	_last_payload = payload.duplicate(true)

	if immediate or not is_inside_tree():
		roadblock_battle_started.emit(payload)
		ClassicHomagePayloads.dispatch_battle(self, payload, perform_scene_change)
		_busy = false
		return {
			"ok": true,
			"woke_snorlax": true,
			"woke_chonk": true,
			"started_battle": true,
			"animation": get_current_animation(),
			"payload": payload,
		}

	# Live gameplay: let the ears-perk -> happy blue curves -> tummy bounce -> strawberry inspection play out!
	_run_live_wake_then_battle(payload)
	return {
		"ok": true,
		"woke_snorlax": true,
		"woke_chonk": true,
		"started_battle": true,
		"animation": get_current_animation(),
		"payload": payload,
	}


func _run_live_wake_then_battle(payload: Dictionary) -> void:
	await get_tree().create_timer(0.95).timeout
	if not is_inside_tree():
		_busy = false
		return
	if is_instance_valid(roadblock_chonk):
		roadblock_chonk.play("idle_awake")
		_current_frame_idx = 3
	await get_tree().create_timer(0.35).timeout
	if not is_inside_tree():
		_busy = false
		return
	roadblock_battle_started.emit(payload)
	ClassicHomagePayloads.dispatch_battle(self, payload, perform_scene_change)
	_busy = false


func _finish_move_aside() -> void:
	if GameState != null:
		GameState.sleeping_snorlax_resolved = true
		GameState.set_flag(resolve_flag, true, false)
	roadblock_moved_aside.emit()
	refresh_visibility()


func _enter_sleeping_state() -> void:
	_waking_active = false
	_bounce_y_px = 0.0
	_scale_mul = Vector2.ONE
	_current_frame_idx = 0
	if is_instance_valid(roadblock_chonk):
		roadblock_chonk.play("sleeping")
	if is_instance_valid(snore_particles):
		snore_particles.emitting = should_be_visible()


func _trigger_waking_animation() -> void:
	if is_instance_valid(roadblock_chonk):
		roadblock_chonk.play("waking")
		roadblock_chonk.frame = 0
	_current_frame_idx = 2
	if not is_inside_tree():
		return
	# Playful tummy bounce + ear-perk squash-and-stretch while inspecting player & strawberry
	var tw := create_tween()
	tw.tween_property(self, "_scale_mul", Vector2(1.14, 0.86), 0.11).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(self, "_bounce_y_px", 0.0, 0.11)
	tw.tween_property(self, "_scale_mul", Vector2(0.92, 1.12), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_bounce_y_px", 10.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_scale_mul", Vector2(1.08, 0.92), 0.14).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_bounce_y_px", 0.0, 0.14).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_scale_mul", Vector2(1.0, 1.0), 0.12)


func _play_sleepy_wiggle() -> void:
	if not is_inside_tree():
		return
	var tw := create_tween()
	tw.tween_property(self, "_scale_mul", Vector2(1.08, 0.93), 0.10)
	tw.tween_property(self, "_scale_mul", Vector2(0.97, 1.03), 0.10)
	tw.tween_property(self, "_scale_mul", Vector2(1.0, 1.0), 0.10)


func _emit_toast(msg: String) -> void:
	_last_toast = msg
	roadblock_interacted.emit(msg)
	if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
		HUDToastManager.show_toast(msg)


func _ensure_nodes_built() -> void:
	if get_node_or_null("InteractCollision") == null:
		var icol := CollisionShape2D.new()
		icol.name = "InteractCollision"
		var icap := CapsuleShape2D.new()
		icap.radius = 30.0
		icap.height = 76.0
		icol.shape = icap
		icol.rotation = PI * 0.5
		icol.position = Vector2(0, 4)
		add_child(icol)

	if roadblock_blocker == null:
		roadblock_blocker = StaticBody2D.new()
		roadblock_blocker.name = "RoadblockBlocker"
		roadblock_blocker.y_sort_enabled = true
		roadblock_blocker.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(roadblock_blocker)

	if blocker_shape == null:
		blocker_shape = CollisionShape2D.new()
		blocker_shape.name = "CollisionShape2D"
		var cap := CapsuleShape2D.new()
		cap.radius = 24.0
		cap.height = 64.0
		blocker_shape.shape = cap
		blocker_shape.rotation = PI * 0.5
		blocker_shape.position = Vector2(0, 4)
		roadblock_blocker.add_child(blocker_shape)

	if ground_shadow == null:
		ground_shadow = Polygon2D.new()
		ground_shadow.name = "GroundShadow"
		ground_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ground_shadow.z_index = -1
		ground_shadow.position = Vector2(0, 12)
		ground_shadow.color = Color(0.05, 0.04, 0.09, 0.36)
		ground_shadow.polygon = _make_ellipse_polygon(31.0, 14.0, 16)
		add_child(ground_shadow)

	if roadblock_chonk == null:
		roadblock_chonk = AnimatedSprite2D.new()
		roadblock_chonk.name = "RoadblockChonk"
		roadblock_chonk.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		roadblock_chonk.position = Vector2(0, -8)
		add_child(roadblock_chonk)

	if snore_particles == null:
		snore_particles = CPUParticles2D.new()
		snore_particles.name = "SnoreZzzParticles"
		snore_particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		snore_particles.position = Vector2(12, -22)
		add_child(snore_particles)

	if prompt_label == null:
		prompt_label = Label.new()
		prompt_label.name = "InteractPrompt"
		prompt_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		prompt_label.position = Vector2(-46, -42)
		prompt_label.visible = false
		add_child(prompt_label)


func _configure_sprite_frames() -> void:
	if not is_instance_valid(roadblock_chonk):
		return
	roadblock_chonk.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sheet: Texture2D = null
	if ResourceLoader.exists(OVERWORLD_SHEET_PATH):
		sheet = load(OVERWORLD_SHEET_PATH) as Texture2D
	if sheet == null:
		return

	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")

	var slices: Array[AtlasTexture] = []
	for i in range(FRAME_COUNT):
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(float(i * FRAME_SIZE.x), 0.0, float(FRAME_SIZE.x), float(FRAME_SIZE.y))
		slices.append(at)

	# 1. sleeping: Frames 0 & 1 (snoozing on side, strawberry tucked in paw)
	frames.add_animation("sleeping")
	frames.set_animation_loop("sleeping", true)
	frames.set_animation_speed("sleeping", 1.7)
	frames.add_frame("sleeping", slices[0])
	frames.add_frame("sleeping", slices[1])

	# 2. waking: Frame 2 (ears perk up, happy curved blue eyes) -> Frame 3 (alert inspecting player & strawberry)
	frames.add_animation("waking")
	frames.set_animation_loop("waking", false)
	frames.set_animation_speed("waking", 2.1)
	frames.add_frame("waking", slices[2])
	frames.add_frame("waking", slices[3])

	# 3. idle_awake: Frame 3 (upright alert holding strawberry)
	frames.add_animation("idle_awake")
	frames.set_animation_loop("idle_awake", true)
	frames.set_animation_speed("idle_awake", 2.0)
	frames.add_frame("idle_awake", slices[3])

	roadblock_chonk.sprite_frames = frames
	roadblock_chonk.play("sleeping")


func _configure_snore_particles() -> void:
	if not is_instance_valid(snore_particles):
		return
	snore_particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	snore_particles.texture = get_pixel_z_texture()
	snore_particles.amount = 3
	snore_particles.lifetime = 2.1
	snore_particles.preprocess = 0.6
	snore_particles.explosiveness = 0.0
	snore_particles.local_coords = true
	snore_particles.direction = Vector2(0.42, -1.0).normalized()
	snore_particles.spread = 16.0
	snore_particles.gravity = Vector2(0.0, -3.5)
	snore_particles.initial_velocity_min = 9.0
	snore_particles.initial_velocity_max = 14.0
	snore_particles.scale_amount_min = 0.75
	snore_particles.scale_amount_max = 1.25
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.80, 1.0])
	grad.colors = PackedColorArray([
		Color(0.75, 0.94, 1.0, 0.0),
		Color(0.84, 0.96, 1.0, 0.95),
		Color(0.68, 0.88, 1.0, 0.80),
		Color(0.60, 0.82, 1.0, 0.0),
	])
	snore_particles.color_ramp = grad


func _configure_prompt_label() -> void:
	if not is_instance_valid(prompt_label):
		return
	prompt_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.custom_minimum_size = Vector2(92.0, 12.0)
	if MesozoicUIStyle != null:
		prompt_label.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	prompt_label.add_theme_font_size_override("font_size", 5)
	prompt_label.add_theme_color_override("font_color", Color("#FFF3C4"))
	prompt_label.add_theme_color_override("font_outline_color", Color("#1C1524"))
	prompt_label.add_theme_constant_override("outline_size", 2)
	_update_prompt_text()


func _update_prompt_text() -> void:
	if not is_instance_valid(prompt_label):
		return
	if GameState != null and GameState.has_amber_flute:
		prompt_label.text = "[E] PLAY AMBER FLUTE"
	else:
		prompt_label.text = "[E] SNOOZING CHONK"


static func _make_ellipse_polygon(rx: float, ry: float, segments: int = 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segments):
		var a := (TAU * float(i)) / float(segments)
		pts.append(Vector2(roundf(cos(a) * rx), roundf(sin(a) * ry)))
	return pts


static func get_pixel_z_texture() -> ImageTexture:
	if _zzz_tex_cache != null:
		return _zzz_tex_cache
	var pattern: PackedStringArray = [
		".........",
		".OOOOOOO.",
		".OZZZZZO.",
		".OOOOOZO.",
		"....OZO..",
		"...OZO...",
		"..OZO....",
		".OZZZZZO.",
		".OOOOOOO.",
	]
	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(9):
		var row := pattern[y]
		for x in range(9):
			var ch := row[x]
			if ch == "O":
				img.set_pixel(x, y, Color("#24304A"))
			elif ch == "Z":
				img.set_pixel(x, y, Color("#B4F0FF"))
	_zzz_tex_cache = ImageTexture.create_from_image(img)
	return _zzz_tex_cache


static func get_pixel_zzz_3d_texture() -> ImageTexture:
	if _zzz_label_tex_cache != null:
		return _zzz_label_tex_cache
	var img := Image.create(24, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var z_small := get_pixel_z_texture().get_image()
	# Stamp three rising Z glyphs (Z z z) for crisp 3D billboard snore cue
	for py in range(9):
		for px in range(9):
			var c := z_small.get_pixel(px, py)
			if c.a > 0.1:
				img.set_pixel(px, 6 + py, c)
				if px < 8 and py < 8:
					img.set_pixel(8 + px, 3 + py, c)
				if px < 7 and py < 7:
					img.set_pixel(16 + px, py, c)
	_zzz_label_tex_cache = ImageTexture.create_from_image(img)
	return _zzz_label_tex_cache
