class_name Route1ProfessorIntercept
extends Area2D

## Classic Pokémon Route 1 Professor Intercept Sequence (Basalt Haven -> Cycad Trail).
## Places a real 3D Area3D trigger across the Route 1 tall-grass exit in HD2DOverworldStage
## (paired with this 2D Area2D collider in basalt_haven.tscn).
##
## When StoryFlags.HAS_STARTER == false:
##   1. Locks OverworldPlayer, pops '!' emote bubble via CutsceneDirector + alert SFX, pauses BGM briefly
##   2. Off-screen shout: "Hey! Wait! Don't go out into the tall grass!"
##   3. Spawns Professor Von Valencius (Sprite3D) hurrying up the cobblestone lane to the player
##   4. Warning dialogue: "It's unsafe! Wild Triassic creatures live in the cycad grass—
##      you need your own partner for protection. Come with me to my lab!"
##   5. Smooth Auto-Escort back to Von Valencius's Lab doorway -> fade to black ->
##      warp straight inside valencius_lab_interior.tscn in front of the 3 starter capsules!
##
## Permanently disables both Area3D & Area2D once StoryFlags.HAS_STARTER == true.

signal intercept_started
signal professor_arrived
signal escort_completed(target_scene: String)

const LAB_SCENE_PATH: String = "res://overworld/valencius_lab_interior.tscn"
const LAB_SPAWN_ID: String = "StarterTableFront"
const LAB_DOOR_POS_2D: Vector2 = Vector2(352.0, 226.0)
const LAB_EXIT_RETURN_POS_2D: Vector2 = Vector2(352.0, 240.0)
const PX_TO_M: float = 1.0 / 16.0

@export var auto_advance_for_qa: bool = false
@export var perform_scene_change: bool = true
@export var escort_speed_px: float = 108.0

var area_3d: Area3D = null
var _player_sensor_3d: Area3D = null
var _zone: OverworldZone2D = null
var _hd2d_stage: HD2DOverworldStage = null
var _director: CutsceneDirector = null
var _prof_billboard: HD2DSpriteBillboard = null
var _prof_2d_pos: Vector2 = Vector2(188.0, 224.0)

var _ui_layer: CanvasLayer = null
var _dlg_panel: PanelContainer = null
var _portrait_frame: PanelContainer = null
var _portrait_rect: TextureRect = null
var _speaker_lbl: Label = null
var _body_lbl: Label = null
var _prompt_lbl: Control = null
var _fade_rect: ColorRect = null

var _is_running: bool = false
var _is_completed: bool = false
var _waiting_for_ack: bool = false
var _bgm_was_paused: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0xFFFF
	monitoring = true
	monitorable = true

	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var rect := RectangleShape2D.new()
		rect.size = Vector2(240.0, 44.0)
		col.shape = rect
		add_child(col)

	if not body_entered.is_connected(_on_body_entered_2d):
		body_entered.connect(_on_body_entered_2d)

	if GameState != null and not GameState.story_flag_changed.is_connected(_on_story_flag_changed):
		GameState.story_flag_changed.connect(_on_story_flag_changed)

	call_deferred("_bind_zone_and_3d_gate")


func _exit_tree() -> void:
	if GameState != null and GameState.story_flag_changed.is_connected(_on_story_flag_changed):
		GameState.story_flag_changed.disconnect(_on_story_flag_changed)
	_restore_bgm_if_paused()


func _bind_zone_and_3d_gate() -> void:
	var p: Node = get_parent()
	while p != null:
		if p is OverworldZone2D:
			_zone = p as OverworldZone2D
			break
		p = p.get_parent()

	if is_instance_valid(_zone):
		_hd2d_stage = _zone.hd2d_stage

	_sync_gate_enabled()

	if is_instance_valid(_hd2d_stage) and area_3d == null:
		_mount_area_3d_gate()


func _mount_area_3d_gate() -> void:
	## Mounts an authentic invisible 3D Area3D across the Route 1 tall grass exit in HD2DOverworldStage
	## plus a lightweight 3D trigger sensor on player_billboard so 3D Area3D overlap fires natively!
	area_3d = Area3D.new()
	area_3d.name = "Route1InterceptArea3D"
	area_3d.position = Vector3(position.x * PX_TO_M, 0.75, position.y * PX_TO_M)
	area_3d.collision_layer = 16
	area_3d.collision_mask = 16
	var col3 := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(15.0, 2.2, 2.8)
	col3.shape = box
	area_3d.add_child(col3)
	area_3d.area_entered.connect(_on_area_entered_3d)
	_hd2d_stage.add_child(area_3d)

	if is_instance_valid(_hd2d_stage.player_billboard):
		_player_sensor_3d = _hd2d_stage.player_billboard.get_node_or_null("PlayerGateSensor3D") as Area3D
		if _player_sensor_3d == null:
			_player_sensor_3d = Area3D.new()
			_player_sensor_3d.name = "PlayerGateSensor3D"
			_player_sensor_3d.collision_layer = 16
			_player_sensor_3d.collision_mask = 16
			var pcol := CollisionShape3D.new()
			var psph := SphereShape3D.new()
			psph.radius = 0.42
			pcol.shape = psph
			pcol.position = Vector3(0.0, 0.65, 0.0)
			_player_sensor_3d.add_child(pcol)
			_hd2d_stage.player_billboard.add_child(_player_sensor_3d)

	_sync_gate_enabled()


func is_gate_active() -> bool:
	# Disabled during the Route 1 Birch-rescue opening so players freely walk north onto Route 1
	# to find Prof. Von Valencius being chased by the wild Velorix!
	return false


func _sync_gate_enabled() -> void:
	var active := is_gate_active()
	set_deferred("monitoring", active)
	set_deferred("monitorable", active)
	if is_instance_valid(area_3d):
		area_3d.set_deferred("monitoring", active)
		area_3d.set_deferred("monitorable", active)


func _on_story_flag_changed(flag_name: String, _value: Variant) -> void:
	if flag_name == GameState.StoryFlags.HAS_STARTER or flag_name == "starter_chosen":
		_sync_gate_enabled()


func _physics_process(_delta: float) -> void:
	if not is_gate_active() or _is_running:
		return
	if monitoring:
		for body in get_overlapping_bodies():
			if body is OverworldPlayer:
				var pl := body as OverworldPlayer
				if not pl.movement_locked:
					trigger_intercept(pl)
					return
	# Seal the entire NW Route 1 exit approach so players can never slip around the edges without a starter
	if is_instance_valid(_zone) and is_instance_valid(_zone.player):
		var zp := _zone.player
		if not zp.movement_locked and zp.global_position.y <= 112.0 and zp.global_position.x <= 296.0:
			trigger_intercept(zp)


func _on_body_entered_2d(body: Node) -> void:
	if not is_gate_active() or _is_running:
		return
	if body is OverworldPlayer:
		trigger_intercept(body as OverworldPlayer)


func _on_area_entered_3d(other: Area3D) -> void:
	if not is_gate_active() or _is_running:
		return
	if other == _player_sensor_3d and is_instance_valid(_zone) and is_instance_valid(_zone.player):
		trigger_intercept(_zone.player)


func trigger_intercept(player_node: OverworldPlayer = null) -> void:
	if _is_running or not is_gate_active():
		return
	var player: OverworldPlayer = player_node
	if player == null and is_instance_valid(_zone):
		player = _zone.player
	if not is_instance_valid(player):
		return

	_is_running = true
	intercept_started.emit()

	# 1. Lock movement, show 2.35:1 CutsceneDirector letterbox, pop '!' emote bubble + alert SFX & pause BGM briefly!
	player.set_movement_locked(true)
	player.velocity = Vector2.ZERO
	player.set_facing(Vector2.UP)

	_ensure_director_and_ui()
	if is_instance_valid(_director):
		_director.set_letterbox(true, 0.16 if auto_advance_for_qa else 0.28)
		if is_instance_valid(_hd2d_stage) and is_instance_valid(_hd2d_stage.player_billboard):
			_director.spawn_emote_above_3d(_hd2d_stage.player_billboard, "!", 0.95 if auto_advance_for_qa else 1.25, 1.88)

	_pause_bgm_briefly()
	if AudioManager != null:
		AudioManager.play_world_sfx("exclamation_alert")
	await _wait_sec(0.08 if auto_advance_for_qa else 0.65)

	# 2. Off-screen shout dialogue!
	await _show_dialogue_line(
		"???",
		"Hey! Wait! Don't go out into the tall grass!",
		false
	)
	player.set_facing(Vector2.DOWN)
	await _wait_sec(0.05 if auto_advance_for_qa else 0.25)

	# 3. Spawn Professor Von Valencius (Sprite3D) hurrying up from the town path toward the player!
	_restore_bgm_if_paused()
	_spawn_professor_actor(Vector2(186.0, maxf(player.global_position.y + 118.0, 210.0)))
	var stop_pos := Vector2(player.global_position.x, player.global_position.y + 24.0)
	var approach_waypoints: Array[Vector2] = [
		Vector2(180.0, maxf(stop_pos.y + 42.0, 146.0)),
		stop_pos,
	]
	await _walk_professor_along_path(approach_waypoints, 136.0)
	if is_instance_valid(_prof_billboard):
		_prof_billboard.update_walk(Vector2.UP, false, false, 0.0)
	professor_arrived.emit()

	# 4. Professor warning dialogue!
	await _show_dialogue_line(
		"PROF. VON VALENCIUS",
		"It's unsafe! A restless wild Velorix just bolted through the Route 1 cycad grass—you need your own partner for protection. Come with me to my lab!",
		true
	)

	# 5. Smooth Auto-Escort: walk Professor Von Valencius & OverworldPlayer together down the lane to the Lab doorway!
	var escort_waypoints: Array[Vector2] = [
		Vector2(176.0, 174.0),
		Vector2(188.0, 276.0),
		Vector2(352.0, 276.0),
		LAB_DOOR_POS_2D,
	]
	await _auto_escort_to_lab(player, escort_waypoints)

	# 6. Door SFX + Fade to Black + Warp directly inside valencius_lab_interior.tscn right in front of the 3 starter capsules!
	if AudioManager != null:
		AudioManager.play_world_sfx("door_open")
	if is_instance_valid(_fade_rect) and is_inside_tree():
		var ftw := create_tween()
		ftw.tween_property(_fade_rect, "color:a", 1.0, 0.08 if auto_advance_for_qa else 0.34).set_trans(Tween.TRANS_SINE)
		await ftw.finished

	if GameState != null:
		GameState.set_last_building_exit(
			"res://scenes/overworld/basalt_haven.tscn",
			LAB_EXIT_RETURN_POS_2D,
			Vector2.DOWN,
			"basalt_valencius_lab"
		)
		GameState.pending_warp_spawn_id = LAB_SPAWN_ID

	_is_completed = true
	_is_running = false
	_sync_gate_enabled()

	if is_instance_valid(_director):
		_director.set_letterbox(false, 0.0)
	if is_instance_valid(_prof_billboard):
		_prof_billboard.queue_free()
		_prof_billboard = null
	if is_instance_valid(_ui_layer):
		_ui_layer.queue_free()
		_ui_layer = null

	escort_completed.emit(LAB_SCENE_PATH)

	if perform_scene_change and is_inside_tree():
		await GameState.transition_to_scene(LAB_SCENE_PATH, LAB_SPAWN_ID, 0.24)
	else:
		# Ensure caller/QA never gets left with locked player input when perform_scene_change=false
		if is_instance_valid(player):
			player.set_movement_locked(false)


func _spawn_professor_actor(start_pos_2d: Vector2) -> void:
	_prof_2d_pos = start_pos_2d
	if not is_instance_valid(_hd2d_stage):
		return
	if is_instance_valid(_prof_billboard):
		_prof_billboard.queue_free()
	_prof_billboard = HD2DSpriteBillboard.new()
	_prof_billboard.name = "HD2DInterceptProfValencius"
	if not _prof_billboard.set_character_role("professor", 1.32):
		_prof_billboard.set_character_role("scientist", 1.32)
	_prof_billboard.position = Vector3(start_pos_2d.x * PX_TO_M, 0.0, start_pos_2d.y * PX_TO_M)
	_prof_billboard.set_facing_dir(Vector2.UP)
	_hd2d_stage.add_child(_prof_billboard)


func _walk_professor_along_path(waypoints: Array[Vector2], speed_px: float) -> void:
	if auto_advance_for_qa:
		if not waypoints.is_empty():
			_prof_2d_pos = waypoints[waypoints.size() - 1]
			if is_instance_valid(_prof_billboard):
				_prof_billboard.position = Vector3(_prof_2d_pos.x * PX_TO_M, 0.0, _prof_2d_pos.y * PX_TO_M)
		await _wait_sec(0.04)
		return
	for target_pt in waypoints:
		while is_inside_tree() and _prof_2d_pos.distance_to(target_pt) > 2.5:
			var dt := get_process_delta_time()
			var delta_v := target_pt - _prof_2d_pos
			var step_len := minf(delta_v.length(), speed_px * maxf(0.008, dt))
			var dir := delta_v.normalized()
			_prof_2d_pos += dir * step_len
			if is_instance_valid(_prof_billboard):
				_prof_billboard.position = Vector3(_prof_2d_pos.x * PX_TO_M, 0.0, _prof_2d_pos.y * PX_TO_M)
				_prof_billboard.update_walk(dir, true, true, dt)
			await get_tree().process_frame


func _auto_escort_to_lab(player: OverworldPlayer, waypoints: Array[Vector2]) -> void:
	if auto_advance_for_qa:
		player.global_position = LAB_DOOR_POS_2D
		player.set_facing(Vector2.UP)
		_prof_2d_pos = LAB_DOOR_POS_2D + Vector2(0.0, -14.0)
		if is_instance_valid(_prof_billboard):
			_prof_billboard.position = Vector3(_prof_2d_pos.x * PX_TO_M, 0.0, _prof_2d_pos.y * PX_TO_M)
		await _wait_sec(0.04)
		return

	var prof_trail: Array[Vector2] = [_prof_2d_pos]
	var spd := maxf(64.0, escort_speed_px)
	for target_pt in waypoints:
		while is_inside_tree() and _prof_2d_pos.distance_to(target_pt) > 3.0:
			var dt := get_process_delta_time()
			var delta_v := target_pt - _prof_2d_pos
			var dir := delta_v.normalized()
			var step_len := minf(delta_v.length(), spd * maxf(0.008, dt))
			_prof_2d_pos += dir * step_len
			prof_trail.append(_prof_2d_pos)
			if is_instance_valid(_prof_billboard):
				_prof_billboard.position = Vector3(_prof_2d_pos.x * PX_TO_M, 0.0, _prof_2d_pos.y * PX_TO_M)
				_prof_billboard.update_walk(dir, true, false, dt)

			# Trail OverworldPlayer smoothly behind Professor Von Valencius along the exact road!
			if is_instance_valid(player):
				var desired_p := _prof_2d_pos - dir * 22.0
				if prof_trail.size() > 14:
					desired_p = prof_trail[prof_trail.size() - 14]
				var p_delta := desired_p - player.global_position
				if p_delta.length() > 1.5:
					var p_dir := p_delta.normalized()
					var p_step := minf(p_delta.length(), spd * 1.05 * maxf(0.008, dt))
					player.global_position += p_dir * p_step
					player.set_facing(p_dir)
					player.velocity = p_dir * spd
				else:
					player.velocity = Vector2.ZERO
			await get_tree().process_frame

	if is_instance_valid(player):
		player.velocity = Vector2.ZERO
		player.set_facing(Vector2.UP)
	if is_instance_valid(_prof_billboard):
		_prof_billboard.update_walk(Vector2.UP, false, false, 0.0)


func _ensure_director_and_ui() -> void:
	if _director == null:
		_director = CutsceneDirector.new()
		_director.name = "Route1InterceptDirector"
		add_child(_director)

	if _ui_layer != null:
		return
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "Route1InterceptUI"
	_ui_layer.layer = 86
	add_child(_ui_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://ui/amber_hd2d_theme.tres"):
		root.theme = load("res://ui/amber_hd2d_theme.tres") as Theme
	_ui_layer.add_child(root)

	_dlg_panel = PanelContainer.new()
	_dlg_panel.name = "InterceptDialoguePanel"
	_dlg_panel.visible = false
	_dlg_panel.position = Vector2(10.0, 164.0)
	_dlg_panel.size = Vector2(364.0, 66.0)
	MesozoicUIStyle.apply_carved_basalt_dialogue_frame(_dlg_panel, 9.0, 7.0)
	MesozoicUIStyle.register_active_dialogue(_dlg_panel)
	root.add_child(_dlg_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	_dlg_panel.add_child(hbox)

	_portrait_frame = PanelContainer.new()
	_portrait_frame.visible = false
	_portrait_frame.custom_minimum_size = Vector2(48.0, 48.0)
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	MesozoicUIStyle.apply_carved_basalt_portrait_frame(_portrait_frame, 3.0)
	hbox.add_child(_portrait_frame)

	_portrait_rect = TextureRect.new()
	_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists("res://assets/characters/bw2/portraits/valencius_portrait.png"):
		_portrait_rect.texture = load("res://assets/characters/bw2/portraits/valencius_portrait.png") as Texture2D
	_portrait_frame.add_child(_portrait_rect)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 2)
	hbox.add_child(vbox)

	_speaker_lbl = Label.new()
	_speaker_lbl.add_theme_font_size_override("font_size", 8)
	_speaker_lbl.add_theme_color_override("font_color", Color("#FFE28A"))
	vbox.add_child(_speaker_lbl)

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_lbl.add_theme_font_size_override("font_size", 7)
	_body_lbl.add_theme_color_override("font_color", Color("#F2EAD3"))
	vbox.add_child(_body_lbl)

	_prompt_lbl = MesozoicUIStyle.attach_pulsing_continue_caret(_dlg_panel, null, "[E]", 7, 11.0, 6.0)
	_prompt_lbl.visible = false

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	root.add_child(_fade_rect)


var _line_typing: bool = false
var _ack_lockout: float = 0.0
const INTERCEPT_INPUT_LOCKOUT_SEC: float = 0.25


func _show_dialogue_line(speaker: String, text: String, show_portrait: bool) -> void:
	if is_instance_valid(_speaker_lbl):
		_speaker_lbl.text = speaker
	if is_instance_valid(_body_lbl):
		_body_lbl.text = text
	if is_instance_valid(_portrait_frame):
		_portrait_frame.visible = show_portrait and is_instance_valid(_portrait_rect) and _portrait_rect.texture != null
	if is_instance_valid(_prompt_lbl):
		_prompt_lbl.visible = false
	if is_instance_valid(_dlg_panel):
		_dlg_panel.visible = true
	if AudioManager != null:
		AudioManager.play_ui_sfx("dialogue")

	if auto_advance_for_qa:
		if is_instance_valid(_body_lbl):
			_body_lbl.visible_characters = -1
		await _wait_sec(0.05)
	else:
		_waiting_for_ack = true
		_ack_lockout = INTERCEPT_INPUT_LOCKOUT_SEC
		var instant_mode: bool = TrainerSettings != null and TrainerSettings.is_instant_text_active()
		var cps: float = TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0
		if not instant_mode and cps > 0.0 and cps < 500.0 and not text.is_empty() and is_instance_valid(_body_lbl):
			_line_typing = true
			_body_lbl.visible_characters = 0
			var shown: float = 0.0
			while _line_typing and _waiting_for_ack and is_inside_tree():
				await get_tree().process_frame
				var dt := maxf(0.001, get_process_delta_time())
				_ack_lockout = maxf(0.0, _ack_lockout - dt)
				shown += dt * cps
				if int(shown) >= text.length():
					_line_typing = false
					_body_lbl.visible_characters = -1
					_ack_lockout = maxf(_ack_lockout, INTERCEPT_INPUT_LOCKOUT_SEC)
					break
				_body_lbl.visible_characters = int(shown)
		else:
			_line_typing = false
			if is_instance_valid(_body_lbl):
				_body_lbl.visible_characters = -1
		if is_instance_valid(_prompt_lbl):
			_prompt_lbl.visible = true
		var bob_t := 0.0
		while _waiting_for_ack and is_inside_tree():
			await get_tree().process_frame
			var dt := maxf(0.001, get_process_delta_time())
			_ack_lockout = maxf(0.0, _ack_lockout - dt)
			bob_t += dt
			if is_instance_valid(_prompt_lbl):
				_prompt_lbl.modulate.a = 0.72 + 0.28 * sin(bob_t * 5.2)

	if is_instance_valid(_prompt_lbl):
		_prompt_lbl.visible = false
	if is_instance_valid(_dlg_panel):
		_dlg_panel.visible = false


func _input(event: InputEvent) -> void:
	if not _waiting_for_ack:
		return
	var ack := event.is_action_pressed("ui_accept")
	if not ack and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_Z]:
			ack = true
	if not ack and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			ack = true
	if not ack:
		return
	get_viewport().set_input_as_handled()
	if _ack_lockout > 0.0:
		return
	if _line_typing:
		_line_typing = false
		if is_instance_valid(_body_lbl):
			_body_lbl.visible_characters = -1
		if is_instance_valid(_prompt_lbl):
			_prompt_lbl.visible = true
		_ack_lockout = INTERCEPT_INPUT_LOCKOUT_SEC
		return
	_waiting_for_ack = false
	if AudioManager != null:
		AudioManager.play_ui_sfx("confirm")


func _pause_bgm_briefly() -> void:
	if AudioManager == null:
		return
	var act := AudioManager.get_active_bgm_deck()
	if is_instance_valid(act) and act.playing and not act.stream_paused:
		act.stream_paused = true
		_bgm_was_paused = true


func _restore_bgm_if_paused() -> void:
	if not _bgm_was_paused or AudioManager == null:
		return
	_bgm_was_paused = false
	var act := AudioManager.get_active_bgm_deck()
	if is_instance_valid(act):
		act.stream_paused = false


func _wait_sec(sec: float) -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	await get_tree().create_timer(maxf(0.01, sec)).timeout
