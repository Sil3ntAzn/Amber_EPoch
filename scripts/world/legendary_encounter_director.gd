class_name LegendaryEncounterDirector
extends Node

## Modern Switch-Era Legendary Encounter & Overworld Cinematic Sequencer
## (res://scripts/world/legendary_encounter_director.gd).
##
## Blends Gen 3–5 overworld legendary events with Switch-era cinematic direction:
##   Beat 1: Low-Angle "Hero Scale" Camera Swoop (wide-FOV over-the-shoulder upward framing)
##   Beat 2: Physical Seal-Breaking & World Takeover (RESONANCE_SURGE / MONOLITH_AWAKENING /
##           APEX_DESCENT / WORLD_SHIFT_PATH + high-contrast elemental lighting shift)
##   Beat 3: Signature Power-Flex & Aura Burst (official cry, 2-frame white-gold silhouette flare,
##           screen-space radial heat/energy distortion shader pulse, 0.35s heavy shake, player brace)
##   Beat 4: Carved Aged-Bronze & Dark-Basalt Dialogue Beat (holding dramatic low-angle framing)
##   Beat 5: Seamless Roar-to-Battle Element-Tinted Radial Flash-Wipe (0.30s directly into
##           matching BattleArena environment & encounter BGM — zero cut to black void!)
##
## Strictly preserves TEXTURE_FILTER_NEAREST pixel-art crispness and ZERO blurry DOF.

signal cutscene_started(legendary_id: String, spec: Dictionary)
signal cutscene_finished(legendary_id: String)
signal beat_changed(beat_index: int, beat_name: String)
signal shiny_rolled(legendary_id: String, is_shiny: bool, roll_info: Dictionary)
signal shiny_sparkle_triggered(legendary_id: String)
signal dialogue_ready(data: Resource)
signal dialogue_confirmed(data: Resource)
signal battle_transition_started(battle_context: Dictionary)
signal encounter_completed(result: Dictionary)

const EncounterDataScript = preload("res://scripts/world/legendary_encounter_data.gd")
const POWER_FLEX_SHADER_PATH := "res://shaders/shrine/legendary_power_flex_pulse.gdshader"
const FLASH_WIPE_SHADER_PATH := "res://shaders/shrine/legendary_flash_wipe.gdshader"

@export var sound_manager: AmberSoundManager
@export var camera: DSCameraController
@export var battle_scene_path: String = "res://scenes/arena_battle.tscn"

var _encounters: Dictionary = {}
var _is_playing: bool = false
var _waiting_dialogue_confirm: bool = false
var _active_data: Resource = null
var _active_stage: HD2DLegendaryShrineStage = null
var _active_player: OverworldPlayer = null
var _active_chamber: Node = null
var _active_interactable: Node = null
var _camera_snapshot: Dictionary = {}
var _hidden_hud_layers: Array[CanvasLayer] = []
var _hidden_prompt_items: Array[CanvasItem] = []
var _last_battle_context: Dictionary = {}
var _active_is_shiny: bool = false
var _last_shiny_roll: Dictionary = {}
var _shiny_sparkles_fired: int = 0

# Managed Cinematic Overlay Layers (strictly TEXTURE_FILTER_NEAREST, zero blur)
var _letterbox_layer: CanvasLayer = null
var _top_bar: ColorRect = null
var _bot_bar: ColorRect = null
var _pulse_layer: CanvasLayer = null
var _pulse_mat: ShaderMaterial = null
var _dialogue_layer: CanvasLayer = null
var _wipe_layer: CanvasLayer = null
var _wipe_mat: ShaderMaterial = null

# Cinematic Low-Angle Hero Camera Target (wide FOV behind player's shoulder tilting UPWARD)
const HERO_CAM_POS := Vector3(-0.78, 1.72, 6.25)
const HERO_CAM_ROT := Vector3(5.6, -4.2, 0.0)
const HERO_CAM_FOV := 48.0
const HERO_PLAYER_POS := Vector3(-1.46, 1.08, 2.85)


func _ready() -> void:
	if FileAccess.file_exists("res://data/legendary_scenes.json"):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/legendary_scenes.json"))
		if parsed is Dictionary:
			_encounters = (parsed as Dictionary).get("legendary_encounters", {})


func _exit_tree() -> void:
	_waiting_dialogue_confirm = false
	_is_playing = false
	_cleanup_local_layers()
	_restore_overworld_huds()
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
		_active_player = null


func get_encounter_spec(legendary_id: String) -> Dictionary:
	return _encounters.get(legendary_id, {})


func is_playing() -> bool:
	return _is_playing


func is_dialogue_open() -> bool:
	return is_instance_valid(_dialogue_layer)


func get_last_battle_context() -> Dictionary:
	return _last_battle_context.duplicate(true)


func is_active_encounter_shiny() -> bool:
	return _active_is_shiny


func get_last_shiny_roll() -> Dictionary:
	return _last_shiny_roll.duplicate(true)


func get_shiny_sparkles_fired() -> int:
	return _shiny_sparkles_fired


func trigger_legendary_arrival(legendary_id: String) -> void:
	## Backwards-compatible entry point for legacy callers referencing data/legendary_scenes.json.
	var spec: Dictionary = _encounters.get(legendary_id, {})
	if spec.is_empty():
		return
	cutscene_started.emit(legendary_id, spec)
	if camera:
		camera.set_camera_zone(16.0, -14.0, 6.4)
	if sound_manager and spec.has("theme_song"):
		sound_manager.play_legendary_theme(legendary_id, spec["theme_song"])
	for beat in spec.get("visual_beats", []):
		print("[LEGENDARY CUTSCENE — %s] %s" % [str(spec.get("name", legendary_id)), str(beat)])
		await get_tree().create_timer(1.1).timeout
	if camera:
		camera.reset_camera_zone()
	cutscene_finished.emit(legendary_id)


func _unhandled_input(event: InputEvent) -> void:
	if not _waiting_dialogue_confirm or not is_instance_valid(_dialogue_layer):
		return
	var confirm := false
	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			confirm = true
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed and jb.button_index == JOY_BUTTON_A:
			confirm = true
	if not confirm and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		confirm = true
	if confirm:
		advance_dialogue()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func advance_dialogue() -> bool:
	if not is_instance_valid(_dialogue_layer):
		return false
	_waiting_dialogue_confirm = false
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -3.5)
	_dialogue_layer.queue_free()
	_dialogue_layer = null
	dialogue_confirmed.emit(_active_data)
	return true


# ==============================================================================
# 5-BEAT MODERN SWITCH-ERA LEGENDARY ENCOUNTER SEQUENCER
# ==============================================================================

func play_static_encounter(data: Resource, context: Dictionary = {}) -> Dictionary:
	if _is_playing or data == null:
		return { "ok": false, "reason": "busy_or_null" }

	_is_playing = true
	_active_data = data
	_active_chamber = context.get("chamber", null) as Node
	_active_stage = context.get("stage_3d", null) as HD2DLegendaryShrineStage
	_active_interactable = context.get("interactable", null) as Node
	_active_player = context.get("player", null) as OverworldPlayer
	var perform_scene_change: bool = bool(context.get("perform_scene_change", true))
	var auto_confirm_dialogue: bool = bool(context.get("auto_confirm_dialogue", false))
	var fast_mode: bool = bool(context.get("fast_mode", false))
	var t_scale: float = 0.25 if fast_mode else 1.0

	var sp_id: String = str(data.get("species_id")).strip_edges().to_lower()
	var disp_name: String = str(data.call("get_resolved_display_name"))
	var title_tag: String = str(data.call("get_resolved_title_tag"))
	var style_name: String = str(data.call("get_cinematic_style_name"))
	var elem_col: Color = data.get("element_color") as Color
	var sec_col: Color = data.get("secondary_color") as Color
	var mood: String = str(data.get("lighting_mood"))
	var cry_id: String = str(data.call("get_resolved_cry_id"))
	var roar_line: String = str(data.call("get_resolved_roar_line"))
	var req_key: String = str(data.get("required_key_item")).strip_edges()

	# Roll shininess fresh on interaction (soft-reset friendly — NEVER baked into save data!)
	var force_shiny_ctx: bool = bool(context.get("force_shiny", false))
	if data.has_method("roll_encounter_shiny"):
		_last_shiny_roll = (data.call("roll_encounter_shiny", null, force_shiny_ctx) as Dictionary).duplicate(true)
	else:
		_last_shiny_roll = { "is_shiny": force_shiny_ctx, "forced": force_shiny_ctx, "rolls_used": 1, "odds_denominator": 256 }
	_active_is_shiny = bool(_last_shiny_roll.get("is_shiny", false))
	shiny_rolled.emit(sp_id, _active_is_shiny, _last_shiny_roll.duplicate(true))

	cutscene_started.emit(sp_id, {
		"species_id": sp_id,
		"display_name": disp_name,
		"cinematic_style": style_name,
		"title_tag": title_tag,
		"is_shiny": _active_is_shiny,
		"shiny_roll": _last_shiny_roll.duplicate(true),
	})

	# Pre-Cutscene: Lock movement, suppress HUDs, swap to Shiny form BEFORE reveal, tween in letterbox
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)
		_active_player.set_facing(Vector2.UP)
	_suppress_overworld_huds()
	if is_instance_valid(_active_stage):
		_camera_snapshot = _active_stage.capture_cinematic_snapshot()
		_active_stage.enforce_zero_dof()
		_active_stage.set_boss_shiny_state(_active_is_shiny, data)
		_active_stage.set_cinematic_player_pose(HERO_PLAYER_POS, true)

	if AudioManager != null:
		AudioManager.fade_out_bgm(0.32 * t_scale)
		if not req_key.is_empty():
			AudioManager.play_sfx("sfx_relic_pedestal", 0.0, -1.0)

	await _tween_letterbox_in(0.25 * t_scale)

	# ==========================================================================
	# BEAT 1: Low-Angle "Hero Scale" Camera Swoop (behind player's shoulder, wide FOV)
	# ==========================================================================
	beat_changed.emit(1, "LOW_ANGLE_SWOOP")
	if is_instance_valid(_active_stage):
		if style_name in ["RESONANCE_SURGE", "WORLD_SHIFT_PATH", "MONOLITH_AWAKENING", "APEX_DESCENT"]:
			if _active_stage._seal_rune_rings.is_empty() and not is_instance_valid(_active_stage._monolith_prism_root) and _active_stage._world_shift_steps.is_empty():
				_active_stage.setup_sealed_state_for_style(style_name, elem_col, sec_col)
		var start_pos: Vector3 = _camera_snapshot.get("cam_pos", Vector3(0.0, 7.6, 11.4)) as Vector3
		var start_rot: Vector3 = _camera_snapshot.get("cam_rot", Vector3(-31.0, 0.0, 0.0)) as Vector3
		var start_fov: float = float(_camera_snapshot.get("cam_fov", 31.5))
		_active_stage.set_cinematic_camera(start_pos, start_rot, start_fov, true)
		var swoop_dur := 0.78 * t_scale
		if is_inside_tree() and swoop_dur > 0.01:
			var tw1 := create_tween()
			tw1.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			tw1.tween_method(
				func(u: float) -> void:
					if is_instance_valid(_active_stage):
						_active_stage.set_cinematic_camera(
							start_pos.lerp(HERO_CAM_POS, u),
							start_rot.lerp(HERO_CAM_ROT, u),
							lerpf(start_fov, HERO_CAM_FOV, u),
							true
						),
				0.0,
				1.0,
				swoop_dur
			)
			await tw1.finished
		else:
			_active_stage.set_cinematic_camera(HERO_CAM_POS, HERO_CAM_ROT, HERO_CAM_FOV, true)

	# ==========================================================================
	# BEAT 2: Physical Seal-Breaking & High-Contrast World Takeover
	# ==========================================================================
	beat_changed.emit(2, "SEAL_BREAK_WORLD_TAKEOVER")
	if AudioManager != null:
		AudioManager.play_sfx("sfx_shrine_awaken", 0.0, -1.0)
	if is_instance_valid(_active_stage):
		# Simultaneously shift WorldEnvironment / directional lighting into elemental mood
		if is_inside_tree() and not fast_mode:
			var ltw := create_tween()
			ltw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			ltw.tween_method(
				func(u: float) -> void:
					if is_instance_valid(_active_stage):
						_active_stage.apply_elemental_lighting_mood(mood, u, elem_col),
				0.0,
				1.0,
				0.55
			)
		else:
			_active_stage.apply_elemental_lighting_mood(mood, 1.0, elem_col)

		await _active_stage.animate_seal_break_style(style_name, elem_col, sec_col, fast_mode)

	if is_instance_valid(_active_interactable) and _active_interactable.has_method("set_sealed_state"):
		_active_interactable.call("set_sealed_state", false)

	# ==========================================================================
	# BEAT 3: Signature Power-Flex & Aura Burst
	#   * Official Cry SFX + 2-frame white-gold silhouette flare
	#   * Screen-space radial heat/energy distortion shader pulse (zero blur!)
	#   * Heavy camera shake (0.35s) + 1-step player knockback/brace
	# ==========================================================================
	beat_changed.emit(3, "POWER_FLEX_BURST")
	if AudioManager != null:
		AudioManager.play_cry(cry_id, 0.92)
		AudioManager.play_sfx("combat_primal_awaken", 0.02, -3.0)

	var focal_uv := _active_stage.get_boss_screen_uv() if is_instance_valid(_active_stage) else Vector2(0.50, 0.42)
	_mount_power_flex_pulse(focal_uv, elem_col, sec_col)

	if is_instance_valid(_active_stage):
		_active_stage.add_camera_shake(1.0)
		_active_stage.trigger_awakening_pulse(9.5)
		_active_stage.play_player_knockback_brace(fast_mode)
		# Crisp 2-frame pure white-gold silhouette power-flare!
		_active_stage.set_boss_power_flare(1.0, 1.0, elem_col, Color("#FFF7CC"))
		_active_stage._boss_anim_scale = 1.12
		if is_inside_tree():
			await get_tree().process_frame
			await get_tree().process_frame
		# Transition from pure white-gold silhouette into crackling elemental rim aura
		if is_instance_valid(_active_stage):
			_active_stage.set_boss_power_flare(0.0, 0.88, elem_col, sec_col)
			# Shiny Legendary Climax: Expanding 4pt & 8pt Golden Star-Burst VFX + Metallic Shiny Chime SFX (loop=false, user://custom_sfx/ override priority)!
			if _active_is_shiny:
				_active_stage.spawn_legendary_shiny_starburst(false)
				_shiny_sparkles_fired += 1
				shiny_sparkle_triggered.emit(sp_id)
				MesozoicVFXManager.play_shiny_chime_sfx(0.0, self)

	# Drive screen-space radial shockwave & heavy 0.35s camera tremor!
	var flex_dur := 0.42 * t_scale
	if is_inside_tree() and _pulse_mat != null:
		var ftw := create_tween()
		ftw.tween_method(
			func(u: float) -> void:
				if _pulse_mat != null:
					_pulse_mat.set_shader_parameter("pulse_progress", lerpf(0.04, 1.25, u))
					var env_s := sin(minf(1.0, u * 1.15) * PI)
					_pulse_mat.set_shader_parameter("pulse_strength", 0.028 * env_s)
					_pulse_mat.set_shader_parameter("heat_ripple", clampf(1.0 - u * 0.72, 0.25, 1.0))
				if is_instance_valid(_active_stage) and u < 0.82:
					_active_stage.add_camera_shake(0.32),
			0.0,
			1.0,
			flex_dur
		)
		if is_instance_valid(_active_stage):
			ftw.parallel().tween_property(_active_stage, "_boss_anim_scale", 1.04, flex_dur)
		await ftw.finished

	if _pulse_mat != null:
		_pulse_mat.set_shader_parameter("pulse_strength", 0.0)
		_pulse_mat.set_shader_parameter("heat_ripple", 0.22)

	# ==========================================================================
	# BEAT 4: Carved Aged-Bronze & Dark-Basalt Dialogue Beat (holding low-angle shot)
	# ==========================================================================
	beat_changed.emit(4, "CARVED_BRONZE_DIALOGUE")
	_show_carved_bronze_dialogue(disp_name, sp_id, int(data.get("level")), title_tag, roar_line, _active_is_shiny, data)
	dialogue_ready.emit(data)

	if auto_confirm_dialogue:
		if is_inside_tree():
			await get_tree().create_timer(0.18 if fast_mode else 0.95).timeout
		advance_dialogue()
	else:
		while _waiting_dialogue_confirm and is_instance_valid(_dialogue_layer) and is_inside_tree():
			await get_tree().process_frame

	# ==========================================================================
	# BEAT 5: Seamless Roar-to-Battle Element-Tinted Radial Flash-Wipe (0.30s)
	# ==========================================================================
	beat_changed.emit(5, "SEAMLESS_BATTLE_WIPE")
	var bctx: Dictionary = data.call("build_battle_context", _last_shiny_roll) as Dictionary
	_last_battle_context = bctx.duplicate(true)
	if GameState != null:
		GameState.pending_battle_context = bctx.duplicate(true)
		if is_instance_valid(_active_player) and is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
			var cur_scene := get_tree().current_scene.scene_file_path
			if not cur_scene.is_empty():
				GameState.snapshot_overworld_return_state(cur_scene, _active_player.global_position, _active_player.facing_dir)

	if AudioManager != null:
		AudioManager.play_cry(cry_id, 0.98)
		AudioManager.play_sfx("exclamation_alert", 0.02, -1.0)

	# Punch camera forward on final roar flash!
	if is_instance_valid(_active_stage):
		_active_stage.set_boss_power_flare(0.85, 1.0, elem_col, Color("#FFF8D4"))
		_active_stage.add_camera_shake(0.85)
		var punch_pos := HERO_CAM_POS + Vector3(0.22, 0.24, -1.15)
		var punch_fov := HERO_CAM_FOV - 5.0
		if is_inside_tree() and not fast_mode:
			var ptw := create_tween()
			ptw.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			ptw.tween_method(
				func(u: float) -> void:
					if is_instance_valid(_active_stage):
						_active_stage.set_cinematic_camera(
							HERO_CAM_POS.lerp(punch_pos, u),
							HERO_CAM_ROT,
							lerpf(HERO_CAM_FOV, punch_fov, u),
							true
						),
				0.0,
				1.0,
				0.14
			)
			await ptw.finished
		else:
			_active_stage.set_cinematic_camera(punch_pos, HERO_CAM_ROT, punch_fov, true)

	battle_transition_started.emit(bctx.duplicate(true))

	# Element-tinted radial flash-wipe (0.30s) mounted on root so it survives scene change!
	var wipe_focal := _active_stage.get_boss_screen_uv() if is_instance_valid(_active_stage) else Vector2(0.50, 0.44)
	var wipe_elem := Color("#FFD24D") if _active_is_shiny else elem_col
	var wipe_core := Color("#78F4FF") if _active_is_shiny else sec_col
	var persist_wipe := _create_persistent_flash_wipe(wipe_focal, wipe_elem, wipe_core)
	var wipe_mat := persist_wipe.get_meta("wipe_mat") as ShaderMaterial
	var wipe_in_dur := 0.30 * t_scale
	if is_inside_tree() and wipe_mat != null:
		var wtw := persist_wipe.create_tween()
		wtw.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		wtw.tween_method(
			func(u: float) -> void:
				if wipe_mat != null:
					wipe_mat.set_shader_parameter("wipe_progress", u),
			0.0,
			1.0,
			wipe_in_dur
		)
		await wtw.finished
	elif wipe_mat != null:
		wipe_mat.set_shader_parameter("wipe_progress", 1.0)

	if perform_scene_change and not battle_scene_path.is_empty() and is_inside_tree():
		# Directly load BattleArena under the glowing elemental flash (ZERO cut to black void!)
		# Attach the iris-reveal dissolve & autoload-HUD restore directly onto persist_wipe (root child)
		# BEFORE change_scene_to_file() frees LegendaryEncounterDirector so persist_wipe ALWAYS clears!
		var tree := get_tree()
		var hud_refs: Array[WeakRef] = []
		for cl in _hidden_hud_layers:
			if is_instance_valid(cl):
				hud_refs.append(weakref(cl))
		_hidden_hud_layers.clear()
		for ci in _hidden_prompt_items:
			if is_instance_valid(ci):
				ci.visible = false
		_hidden_prompt_items.clear()
		if is_instance_valid(persist_wipe):
			var out_tw := persist_wipe.create_tween()
			out_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			out_tw.tween_interval(0.08)
			out_tw.tween_callback(func() -> void:
				for wr in hud_refs:
					var ref_obj: Variant = wr.get_ref()
					if ref_obj is CanvasLayer and is_instance_valid(ref_obj):
						(ref_obj as CanvasLayer).visible = true
				if wipe_mat != null:
					wipe_mat.set_shader_parameter("focal_uv", Vector2(0.50, 0.50))
					wipe_mat.set_shader_parameter("reveal_iris_mode", true)
			)
			out_tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			if wipe_mat != null:
				out_tw.tween_method(
					func(u: float) -> void:
						if wipe_mat != null:
							wipe_mat.set_shader_parameter("wipe_progress", lerpf(0.05, 1.05, u))
							wipe_mat.set_shader_parameter("global_alpha", clampf(1.0 - u * 0.92, 0.0, 1.0)),
					0.0,
					1.0,
					0.34
				)
			else:
				out_tw.tween_interval(0.18)
			out_tw.tween_callback(persist_wipe.queue_free)
		_cleanup_local_layers()
		tree.paused = false
		_is_playing = false
		tree.change_scene_to_file(battle_scene_path)
	else:
		# Non-scene-changing verification/preview mode: keep wipe clean, then fade or restore!
		if is_instance_valid(persist_wipe):
			persist_wipe.queue_free()
		restore_overworld_state()
		_is_playing = false

	var res := { "ok": true, "battle_context": bctx }
	cutscene_finished.emit(sp_id)
	encounter_completed.emit(res)
	return res


func restore_overworld_state() -> void:
	## Cleanly restores default camera, lighting, HUD, letterbox, and player movement (capture/flee/cancel).
	_waiting_dialogue_confirm = false
	_cleanup_local_layers()
	if is_instance_valid(_active_stage):
		_active_stage.restore_cinematic_snapshot(_camera_snapshot)
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
	_restore_overworld_huds()


# ==============================================================================
# DETERMINISTIC SHOWCASE SNAPSHOT API (FOR EXACT MID-BEAT VISUAL VERIFICATION!)
# ==============================================================================

func set_showcase_beat(beat_name: String, data: Resource, context: Dictionary = {}) -> void:
	## Poses the live 3D shrine, lighting, camera, shaders, letterbox & carved bronze dialogue
	## cleanly at any exact cinematic beat for frame-accurate visual verification!
	_active_data = data
	_active_chamber = context.get("chamber", null) as Node
	_active_stage = context.get("stage_3d", null) as HD2DLegendaryShrineStage
	_active_player = context.get("player", null) as OverworldPlayer

	var sp_id: String = str(data.get("species_id")).strip_edges().to_lower()
	var disp_name: String = str(data.call("get_resolved_display_name"))
	var title_tag: String = str(data.call("get_resolved_title_tag"))
	var style_name: String = str(data.call("get_cinematic_style_name"))
	var elem_col: Color = data.get("element_color") as Color
	var sec_col: Color = data.get("secondary_color") as Color
	var mood: String = str(data.get("lighting_mood"))
	var roar_line: String = str(data.call("get_resolved_roar_line"))
	var want_shiny: bool = bool(context.get("force_shiny", false)) or bool(data.get("debug_force_shiny"))
	_active_is_shiny = want_shiny

	_cleanup_local_layers()
	_suppress_overworld_huds()
	_mount_letterbox_instant()

	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)
		_active_player.set_facing(Vector2.UP)
		var p_pill := _active_player.get_interact_prompt_pill()
		if is_instance_valid(p_pill):
			p_pill.visible = false
	if is_instance_valid(_active_stage):
		if _camera_snapshot.is_empty():
			_camera_snapshot = _active_stage.capture_cinematic_snapshot()
		_active_stage.enforce_zero_dof()
		_active_stage.set_boss_shiny_state(want_shiny, data)
		_active_stage.set_cinematic_player_pose(HERO_PLAYER_POS, true)
		_active_stage.set_cinematic_camera(HERO_CAM_POS, HERO_CAM_ROT, HERO_CAM_FOV, true)

	match beat_name.strip_edges().to_lower():
		"shiny_power_flex":
			_active_is_shiny = true
			if is_instance_valid(_active_stage):
				_active_stage.set_boss_shiny_state(true, data)
				_active_stage.stage_rearing_chain_shatter_moment(elem_col, Color("#FFE278"))
				_active_stage.apply_elemental_lighting_mood(mood, 0.80, elem_col)
				_active_stage.set_relic_inserted(true)
				_active_stage.set_boss_power_flare(0.0, 0.36, Color("#FFD84E"), Color("#70F4FF"))
				_active_stage._boss_anim_scale = 1.05
				_active_stage.trigger_awakening_pulse(3.4)
				_active_stage.play_player_knockback_brace(true)
				_active_stage.spawn_legendary_shiny_starburst(true)
				_active_stage._sync_actors_from_2d(0.0)
				_active_stage._update_visual_animations(0.0)
				_active_stage._update_camera(0.0)
			var suv := _active_stage.get_boss_screen_uv() if is_instance_valid(_active_stage) else Vector2(0.50, 0.44)
			_mount_power_flex_pulse(suv, Color("#FFD24D"), Color("#76F5FF"))
			if _pulse_mat != null:
				_pulse_mat.set_shader_parameter("pulse_progress", 0.34)
				_pulse_mat.set_shader_parameter("pulse_strength", 0.012)
				_pulse_mat.set_shader_parameter("heat_ripple", 0.38)

		"shiny_dialogue":
			_active_is_shiny = true
			if is_instance_valid(_active_stage):
				_active_stage.set_boss_shiny_state(true, data)
				_active_stage.clear_cinematic_vfx()
				_active_stage.set_boss_visible(true)
				if sp_id == "groudon":
					_active_stage.set_boss_rearing_cinematic_pose(true)
				_active_stage.apply_elemental_lighting_mood(mood, 0.72, elem_col)
				_active_stage.set_boss_power_flare(0.0, 0.28, Color("#FFD84E"), Color("#70F4FF"))
				_active_stage.spawn_legendary_shiny_starburst(true)
				_active_stage._boss_anim_scale = 1.02
				_active_stage._update_visual_animations(0.0)
				_active_stage._update_camera(0.0)
			_show_carved_bronze_dialogue(disp_name, sp_id, int(data.get("level")), title_tag, roar_line, true, data)

		"rearing_chain_shatter":
			if is_instance_valid(_active_stage):
				_active_stage.stage_rearing_chain_shatter_moment(elem_col, sec_col)
				_active_stage.apply_elemental_lighting_mood(mood, 0.78, elem_col)
				_active_stage.set_relic_inserted(true)
				_active_stage.set_boss_power_flare(0.0, 0.34, elem_col, Color("#FFF6C4"))
				_active_stage._boss_anim_scale = 1.04
				_active_stage.trigger_awakening_pulse(5.2)
				_active_stage.play_player_knockback_brace(true)
				_active_stage._sync_actors_from_2d(0.0)
				_active_stage._update_visual_animations(0.0)
				_active_stage._update_camera(0.0)
			var ruv := _active_stage.get_boss_screen_uv() if is_instance_valid(_active_stage) else Vector2(0.50, 0.44)
			_mount_power_flex_pulse(ruv, elem_col, sec_col)
			if _pulse_mat != null:
				_pulse_mat.set_shader_parameter("pulse_progress", 0.36)
				_pulse_mat.set_shader_parameter("pulse_strength", 0.014)
				_pulse_mat.set_shader_parameter("heat_ripple", 0.45)

		"low_angle_swoop":
			if is_instance_valid(_active_stage):
				_active_stage.setup_sealed_state_for_style(style_name, elem_col, sec_col)
				_active_stage.apply_elemental_lighting_mood(mood, 0.55, elem_col)
				_active_stage.set_relic_inserted(true)
				_active_stage.set_boss_power_flare(0.0, 0.0, elem_col, sec_col)
				_active_stage._player_knockback_offset = Vector3.ZERO
				_active_stage._player_brace_scale = Vector3.ONE
				_active_stage._sync_actors_from_2d(0.0)
				_active_stage._update_visual_animations(0.0)
				_active_stage._update_camera(0.0)

		"power_flex":
			if is_instance_valid(_active_stage):
				_active_stage.setup_sealed_state_for_style(style_name, elem_col, sec_col)
				_active_stage.animate_seal_break_style(style_name, elem_col, sec_col, true)
				_active_stage.apply_elemental_lighting_mood(mood, 0.92, elem_col)
				_active_stage.set_boss_power_flare(0.12, 1.0, elem_col, Color("#FFF7CC"))
				_active_stage._boss_anim_scale = 1.10
				_active_stage.trigger_awakening_pulse(6.5)
				_active_stage.play_player_knockback_brace(true)
				_active_stage._sync_actors_from_2d(0.0)
				_active_stage._update_visual_animations(0.0)
				_active_stage._update_camera(0.0)
			var fuv := _active_stage.get_boss_screen_uv() if is_instance_valid(_active_stage) else Vector2(0.50, 0.42)
			_mount_power_flex_pulse(fuv, elem_col, sec_col)
			if _pulse_mat != null:
				_pulse_mat.set_shader_parameter("pulse_progress", 0.42)
				_pulse_mat.set_shader_parameter("pulse_strength", 0.022)
				_pulse_mat.set_shader_parameter("heat_ripple", 0.78)

		"dialogue":
			if is_instance_valid(_active_stage):
				_active_stage.clear_cinematic_vfx()
				_active_stage.set_boss_visible(true)
				if sp_id == "groudon":
					_active_stage.set_boss_rearing_cinematic_pose(true)
				_active_stage.apply_elemental_lighting_mood(mood, 0.72, elem_col)
				_active_stage.set_boss_power_flare(0.0, 0.28, elem_col, sec_col)
				_active_stage._boss_anim_scale = 1.02
				_active_stage._update_visual_animations(0.0)
				_active_stage._update_camera(0.0)
			_show_carved_bronze_dialogue(disp_name, sp_id, int(data.get("level")), title_tag, roar_line, want_shiny, data)

		"battle_wipe":
			if is_instance_valid(_active_stage):
				_active_stage.apply_elemental_lighting_mood(mood, 1.0, elem_col)
				_active_stage.set_boss_power_flare(0.82, 1.0, elem_col, Color("#FFF8D4"))
				_active_stage.set_cinematic_camera(HERO_CAM_POS + Vector3(0.20, 0.22, -0.95), HERO_CAM_ROT, HERO_CAM_FOV - 4.0, true)
			var wuv := _active_stage.get_boss_screen_uv() if is_instance_valid(_active_stage) else Vector2(0.50, 0.44)
			_wipe_layer = _create_local_flash_wipe(wuv, elem_col, sec_col, 0.52, 0.96)


# ==============================================================================
# OVERLAY BUILDERS (LETTERBOX, SHADER PULSES, CARVED BRONZE DIALOGUE, FLASH WIPE)
# ==============================================================================

func _build_letterbox_nodes() -> void:
	if is_instance_valid(_letterbox_layer):
		return
	_letterbox_layer = CanvasLayer.new()
	_letterbox_layer.name = "CinematicLetterboxLayer"
	_letterbox_layer.layer = 76
	add_child(_letterbox_layer)

	_top_bar = ColorRect.new()
	_top_bar.name = "LetterboxTop"
	_top_bar.color = Color("#09090D")
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.offset_top = 0.0
	_top_bar.offset_bottom = 0.0
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letterbox_layer.add_child(_top_bar)

	var top_trim := ColorRect.new()
	top_trim.color = Color("#8C6239")
	top_trim.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	top_trim.offset_top = -1.0
	top_trim.offset_bottom = 0.0
	top_trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(top_trim)

	_bot_bar = ColorRect.new()
	_bot_bar.name = "LetterboxBottom"
	_bot_bar.color = Color("#09090D")
	_bot_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bot_bar.offset_top = 0.0
	_bot_bar.offset_bottom = 0.0
	_bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letterbox_layer.add_child(_bot_bar)

	var bot_trim := ColorRect.new()
	bot_trim.color = Color("#8C6239")
	bot_trim.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bot_trim.offset_top = 0.0
	bot_trim.offset_bottom = 1.0
	bot_trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bot_bar.add_child(bot_trim)


func _mount_letterbox_instant(bar_h: float = 18.0) -> void:
	_build_letterbox_nodes()
	if is_instance_valid(_top_bar):
		_top_bar.offset_bottom = bar_h
	if is_instance_valid(_bot_bar):
		_bot_bar.offset_top = -bar_h


func _tween_letterbox_in(dur: float = 0.25, bar_h: float = 18.0) -> void:
	_build_letterbox_nodes()
	if not is_inside_tree() or dur <= 0.01:
		_mount_letterbox_instant(bar_h)
		return
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_top_bar, "offset_bottom", bar_h, dur)
	tw.parallel().tween_property(_bot_bar, "offset_top", -bar_h, dur)
	await tw.finished


func _mount_power_flex_pulse(focal_uv: Vector2, elem_col: Color, core_col: Color) -> void:
	if is_instance_valid(_pulse_layer):
		_pulse_layer.queue_free()
	var sh := ResourceLoader.load(POWER_FLEX_SHADER_PATH) as Shader
	if sh == null:
		return
	_pulse_layer = CanvasLayer.new()
	_pulse_layer.name = "LegendaryPowerFlexPulseLayer"
	_pulse_layer.layer = 74 # Strictly below letterbox (76) and dialogue (82)!
	add_child(_pulse_layer)

	var rect := ColorRect.new()
	rect.name = "PowerFlexDistortionRect"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pulse_mat = ShaderMaterial.new()
	_pulse_mat.shader = sh
	_pulse_mat.set_shader_parameter("focal_uv", focal_uv)
	_pulse_mat.set_shader_parameter("pulse_progress", 0.05)
	_pulse_mat.set_shader_parameter("pulse_strength", 0.0)
	_pulse_mat.set_shader_parameter("element_color", elem_col)
	_pulse_mat.set_shader_parameter("core_color", core_col)
	_pulse_mat.set_shader_parameter("heat_ripple", 0.0)
	rect.material = _pulse_mat
	_pulse_layer.add_child(rect)


func _create_persistent_flash_wipe(focal_uv: Vector2, elem_col: Color, core_col: Color) -> CanvasLayer:
	var cl := CanvasLayer.new()
	cl.name = "LegendarySeamlessFlashWipe"
	cl.layer = 110
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := ResourceLoader.load(FLASH_WIPE_SHADER_PATH) as Shader
	var mat := ShaderMaterial.new()
	if sh != null:
		mat.shader = sh
		mat.set_shader_parameter("focal_uv", focal_uv)
		mat.set_shader_parameter("wipe_progress", 0.0)
		mat.set_shader_parameter("element_color", elem_col)
		mat.set_shader_parameter("core_color", core_col)
		mat.set_shader_parameter("global_alpha", 1.0)
		rect.material = mat
	else:
		rect.color = elem_col
	cl.set_meta("wipe_mat", mat)
	cl.add_child(rect)
	if is_inside_tree() and get_tree() != null and get_tree().root != null:
		get_tree().root.add_child(cl)
	else:
		add_child(cl)
	return cl


func _create_local_flash_wipe(focal_uv: Vector2, elem_col: Color, core_col: Color, progress: float, alpha_val: float) -> CanvasLayer:
	var cl := CanvasLayer.new()
	cl.name = "LegendaryFlashWipePreview"
	cl.layer = 94
	add_child(cl)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := ResourceLoader.load(FLASH_WIPE_SHADER_PATH) as Shader
	if sh != null:
		_wipe_mat = ShaderMaterial.new()
		_wipe_mat.shader = sh
		_wipe_mat.set_shader_parameter("focal_uv", focal_uv)
		_wipe_mat.set_shader_parameter("wipe_progress", progress)
		_wipe_mat.set_shader_parameter("element_color", elem_col)
		_wipe_mat.set_shader_parameter("core_color", core_col)
		_wipe_mat.set_shader_parameter("global_alpha", alpha_val)
		rect.material = _wipe_mat
	else:
		rect.color = Color(elem_col.r, elem_col.g, elem_col.b, alpha_val)
	cl.add_child(rect)
	return cl


func _show_carved_bronze_dialogue(disp_name: String, sp_key: String, boss_lv: int, title_tag: String, line_text: String, is_shiny: bool = false, data: Resource = null) -> void:
	## Unified Carved Aged-Bronze & Dark-Basalt Legendary Dialogue Box matching Task 77 + Shiny Badge!
	if is_instance_valid(_dialogue_layer):
		_dialogue_layer.queue_free()
	_waiting_dialogue_confirm = true
	_dialogue_layer = CanvasLayer.new()
	_dialogue_layer.name = "LegendaryDirectorDialogueLayer"
	_dialogue_layer.layer = 84
	add_child(_dialogue_layer)
	if MesozoicUIStyle != null:
		MesozoicUIStyle.register_active_dialogue(_dialogue_layer)

	var fnt := MesozoicUIStyle.get_pixel_font()
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	margin.offset_top = -70.0
	margin.offset_bottom = -6.0
	margin.offset_left = 10.0
	margin.offset_right = -10.0
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_layer.add_child(margin)

	var panel := PanelContainer.new()
	panel.name = "LegendaryCryPanel"
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 13.0, 10.0, 13.0, 10.0))
	margin.add_child(panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 9)
	panel.add_child(hb)

	var p_frame := PanelContainer.new()
	p_frame.name = "BossPortraitBezel"
	p_frame.custom_minimum_size = Vector2(42.0, 42.0)
	p_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p_frame.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber" if is_shiny else "portrait_bezel_bronze", 4.0, 4.0, 4.0, 4.0)
	)
	hb.add_child(p_frame)

	var ptr := TextureRect.new()
	ptr.name = "BossPortraitSprite"
	var sp_tex: Texture2D = null
	var apply_shiny_2d_shader := false
	var clean_sp := sp_key.strip_edges().to_lower()
	if is_shiny:
		if data != null and data.has_method("resolve_shiny_portrait_texture"):
			sp_tex = data.call("resolve_shiny_portrait_texture") as Texture2D
		if sp_tex == null:
			var sh_port_path := "res://assets/sprites/legendaries/%s_portrait_roar_shiny.png" % clean_sp
			if ResourceLoader.exists(sh_port_path):
				sp_tex = ResourceLoader.load(sh_port_path) as Texture2D
		if sp_tex == null:
			sp_tex = ShinyVisuals.load_dedicated_shiny_texture(clean_sp)
		if sp_tex == null:
			apply_shiny_2d_shader = true
	if sp_tex == null:
		var roar_port_path := "res://assets/sprites/legendaries/%s_portrait_roar.png" % clean_sp
		if ResourceLoader.exists(roar_port_path):
			sp_tex = ResourceLoader.load(roar_port_path) as Texture2D
	if sp_tex == null:
		PortedDexLoader.ensure_loaded()
		sp_tex = PortedDexLoader.get_base_sprite(clean_sp)
	if sp_tex == null:
		sp_tex = BW2SpriteAtlas.get_species_texture(clean_sp)
	ptr.texture = sp_tex
	ptr.custom_minimum_size = Vector2(34.0, 34.0)
	ptr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ptr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ptr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if apply_shiny_2d_shader:
		ptr.material = ShinyVisuals.make_shiny_material_2d(clean_sp)
	p_frame.add_child(ptr)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.add_theme_constant_override("separation", 3)
	hb.add_child(vb)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 4)
	vb.add_child(top_row)

	var spark_icon := TextureRect.new()
	spark_icon.name = "BossSparkIcon"
	spark_icon.texture = ShinyVisuals.get_star_8pt_particle_texture() if is_shiny else MesozoicUIStyle.make_amber_spark4_icon(9)
	spark_icon.custom_minimum_size = Vector2(10.0, 10.0) if is_shiny else Vector2(9.0, 9.0)
	spark_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spark_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spark_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spark_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top_row.add_child(spark_icon)

	var spk := Label.new()
	spk.name = "BossSpeakerLabel"
	spk.text = ("%s" % disp_name.to_upper()) if is_shiny else ("%s  LV.%d" % [disp_name.to_upper(), boss_lv])
	spk.add_theme_font_override("font", fnt)
	spk.add_theme_font_size_override("font_size", 8)
	spk.add_theme_color_override("font_color", Color("#FFE876") if is_shiny else Color("#FFD872"))
	spk.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	spk.add_theme_constant_override("shadow_offset_x", 1)
	spk.add_theme_constant_override("shadow_offset_y", 1)
	top_row.add_child(spk)

	if is_shiny:
		var sh_star := TextureRect.new()
		sh_star.name = "BossShinyStarBadge"
		sh_star.texture = ShinyVisuals.get_star_particle_texture()
		sh_star.custom_minimum_size = Vector2(9.0, 9.0)
		sh_star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sh_star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sh_star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sh_star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sh_star.modulate = Color(0.68, 0.97, 1.0, 1.0)
		top_row.add_child(sh_star)

		var lv_lbl := Label.new()
		lv_lbl.name = "BossShinyLevelLabel"
		lv_lbl.text = "LV.%d" % boss_lv
		lv_lbl.add_theme_font_override("font", fnt)
		lv_lbl.add_theme_font_size_override("font_size", 8)
		lv_lbl.add_theme_color_override("font_color", Color("#76F4FF"))
		lv_lbl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
		lv_lbl.add_theme_constant_override("shadow_offset_x", 1)
		lv_lbl.add_theme_constant_override("shadow_offset_y", 1)
		top_row.add_child(lv_lbl)

	var tag := Label.new()
	tag.name = "BossSubtitleTag"
	tag.text = title_tag
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tag.add_theme_font_override("font", fnt)
	tag.add_theme_font_size_override("font_size", 6)
	tag.add_theme_color_override("font_color", Color("#A8F4FF") if is_shiny else Color("#E6C68C"))
	tag.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	tag.add_theme_constant_override("shadow_offset_x", 1)
	tag.add_theme_constant_override("shadow_offset_y", 1)
	top_row.add_child(tag)

	var body_pad := MarginContainer.new()
	body_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_pad.add_theme_constant_override("margin_right", 14)
	vb.add_child(body_pad)

	var body := Label.new()
	body.name = "BossCryBodyLabel"
	body.text = line_text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_override("font", fnt)
	body.add_theme_font_size_override("font_size", 6)
	body.add_theme_color_override("font_color", Color("#F6F0E4"))
	body.add_theme_color_override("font_shadow_color", Color("#090A0E"))
	body.add_theme_constant_override("shadow_offset_x", 1)
	body.add_theme_constant_override("shadow_offset_y", 1)
	body.add_theme_constant_override("line_spacing", 2)
	body_pad.add_child(body)

	var chev_holder := Control.new()
	chev_holder.name = "AmberChevronHolder"
	chev_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	chev_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(chev_holder)

	var chev := _DirectorAmberChevron.new()
	chev.name = "BossDialogChevron"
	chev.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	chev.offset_left = -20.0
	chev.offset_top = -17.0
	chev.offset_right = -10.0
	chev.offset_bottom = -9.0
	chev_holder.add_child(chev)


func _cleanup_local_layers() -> void:
	if is_instance_valid(_letterbox_layer):
		if _letterbox_layer.get_parent() != null:
			_letterbox_layer.get_parent().remove_child(_letterbox_layer)
		_letterbox_layer.queue_free()
		_letterbox_layer = null
	_top_bar = null
	_bot_bar = null
	if is_instance_valid(_pulse_layer):
		if _pulse_layer.get_parent() != null:
			_pulse_layer.get_parent().remove_child(_pulse_layer)
		_pulse_layer.queue_free()
		_pulse_layer = null
	_pulse_mat = null
	if is_instance_valid(_dialogue_layer):
		if _dialogue_layer.get_parent() != null:
			_dialogue_layer.get_parent().remove_child(_dialogue_layer)
		_dialogue_layer.queue_free()
		_dialogue_layer = null
	if is_instance_valid(_wipe_layer):
		if _wipe_layer.get_parent() != null:
			_wipe_layer.get_parent().remove_child(_wipe_layer)
		_wipe_layer.queue_free()
		_wipe_layer = null
	_wipe_mat = null


func _suppress_overworld_huds() -> void:
	## Hides ALL non-cutscene background HUD CanvasLayers (including side-edge toggles, ribbons,
	## encounter banners, speed pills, and toast layers) plus any 2D top-level interact prompt pills
	## for the entire duration of the Ancient Awakening / legendary boss intro cutscene.
	if not is_inside_tree() or get_tree() == null or get_tree().root == null:
		return
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is CanvasLayer:
			var cl := cur as CanvasLayer
			if cl.visible and cl != _letterbox_layer and cl != _pulse_layer and cl != _dialogue_layer and cl != _wipe_layer:
				var nm := cl.name.to_lower()
				var is_cutscene_layer := (
					nm.contains("shimmer")
					or nm.contains("cinematic")
					or nm.contains("powerflex")
					or nm.contains("director")
					or nm.contains("flashwipe")
					or nm.contains("pixelfade")
				)
				if not is_cutscene_layer:
					cl.visible = false
					if not _hidden_hud_layers.has(cl):
						_hidden_hud_layers.append(cl)
		elif cur is Control and cur.name == "InteractPromptPill":
			var pill := cur as Control
			if pill.visible:
				pill.visible = false
				if not _hidden_prompt_items.has(pill):
					_hidden_prompt_items.append(pill)
		for ch in cur.get_children():
			stack.append(ch)
	if is_instance_valid(_active_player):
		var p_pill := _active_player.get_interact_prompt_pill()
		if is_instance_valid(p_pill) and p_pill.visible:
			p_pill.visible = false
			if not _hidden_prompt_items.has(p_pill):
				_hidden_prompt_items.append(p_pill)


func _restore_overworld_huds() -> void:
	for cl in _hidden_hud_layers:
		if is_instance_valid(cl):
			cl.visible = true
	_hidden_hud_layers.clear()
	for ci in _hidden_prompt_items:
		if is_instance_valid(ci):
			ci.visible = false
	_hidden_prompt_items.clear()


class _DirectorAmberChevron extends Control:
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var bob := roundf(sin(_t * 5.4) * 1.2)
		var alpha := 0.76 + 0.24 * sin(_t * 6.8)
		var ox := 1.0
		var oy := 1.0 + bob
		var sh_pts := PackedVector2Array([
			Vector2(ox, oy + 1.0),
			Vector2(ox + 8.0, oy + 1.0),
			Vector2(ox + 4.0, oy + 6.0),
		])
		draw_colored_polygon(sh_pts, Color(0.05, 0.04, 0.04, 0.9 * alpha))
		var pts := PackedVector2Array([
			Vector2(ox, oy),
			Vector2(ox + 8.0, oy),
			Vector2(ox + 4.0, oy + 5.0),
		])
		draw_colored_polygon(pts, Color(0.96, 0.64, 0.21, alpha))
		draw_line(Vector2(ox + 1.0, oy + 0.5), Vector2(ox + 7.0, oy + 0.5), Color(1.0, 0.92, 0.58, alpha), 1.0)
