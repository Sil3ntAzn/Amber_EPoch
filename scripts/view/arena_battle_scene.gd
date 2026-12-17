class_name ArenaBattleScene
extends Node2D

signal expedition_boss_shield_activated(bars: int)
signal expedition_player_ko(party_index: int)
signal expedition_catch_completed(caught_creature: Dictionary, swapped_slot: int)
signal enemy_stunned_for_catch(duration: float)

## Playable 2D BW2-styled Arena Battle scene wiring BattleController, ArenaBattler,
## BattleHUD (move disabling, weather badge, entry hazard badges), transparent Gen 5 sprites
## from BW2SpriteAtlas, tiled BW2 battleground, weather VFX, HP lag trails, and Paleodex.

const HELD_ITEM_CYCLE: Array[String] = [
	"",
	"amulet_coin",
	"lucky_egg",
	"eviolite",
	"focus_sash",
	"weakness_policy",
	"assault_vest",
	"heavy_duty_boots",
	"heat_rock",
	"damp_rock",
	"smooth_rock",
	"terrain_extender",
	"macho_brace",
	"clear_amulet",
	"scope_lens",
	"razor_claw",
	"shed_shell",
	"everstone",
	"lum_berry",
	"sitrus_berry",
]

const ENEMY_PRESETS: Array[Dictionary] = [
	{ "species_id": "finnyx", "name": "Wild Finnyx", "types": ["Water"], "held_item": "eviolite", "ability": "" },
	{ "species_id": "cycylo", "name": "Wild Cycylo", "types": ["Grass"], "held_item": "focus_sash", "ability": "" },
	{ "species_id": "kindlony", "name": "Wild Kindlony", "types": ["Fire"], "held_item": "weakness_policy", "ability": "" },
	{ "species_id": "pyrodon", "name": "Alpha Pyrodon", "types": ["Fire"], "held_item": "assault_vest", "ability": "" },
	{ "species_id": "tidalyx", "name": "Alpha Tidalyx", "types": ["Water"], "held_item": "heavy_duty_boots", "ability": "" },
	{ "species_id": "verdalo", "name": "Alpha Verdalo", "types": ["Grass"], "held_item": "sitrus_berry", "ability": "" },
]

var battle_controller: BattleController
var player_battler: ArenaBattler
var enemy_battler: ArenaBattler
var battle_hud: BattleHUD
var arena_environment: ArenaEnvironment
var battle_tutorial: BattleTutorialOverlay = null
var battle_tutorial_controller: BattleTutorialController = null
var tactical_swap_wheel: TacticalSwapWheel = null
var camera_juice: BattleCameraJuice = null
var battle_camera: Camera2D = null
var preserve_capture_mode: PreserveCaptureMode = null
var blackout_perform_scene_change: bool = true
@export var enable_stun_to_catch: bool = true
@export var stun_to_catch_duration: float = 4.0
var is_enemy_stunned_for_catch: bool = false
var stun_to_catch_timer: float = 0.0
var _hit_stop_timer: float = 0.0
var _hit_stop_active: bool = false
var _battle_context: Dictionary = {}
var _active_enemy_dict: Dictionary = {}
var _trainer_roster: Array[Dictionary] = []
var _trainer_roster_idx: int = 0
var _boss_phase_shifted: bool = false
var _boss_shield_triggered: bool = false
var _boss_shield_shockwave_t: float = -1.0
var is_expedition_battle: bool = false
var _expedition_catch_panel: PanelContainer = null
var _expedition_catch_vbox: VBoxContainer = null
var _battle_exit_outcome: String = "win"
var _battle_exit_resolved: bool = false
var _catch_btn: Button = null
var _used_tactical_swap_this_battle: bool = false
var _player_kos_this_battle: int = 0

var player_animator: BattleSpriteAnimator = null
var enemy_animator: BattleSpriteAnimator = null
var player_battlers: Array[ArenaBattler] = []
var enemy_battlers: Array[ArenaBattler] = []
var _battlers_2d_holder: Node2D = null
var _enemy_slot_dicts: Array[Dictionary] = []
var _trainer_next_reserve_idx: int = 1
var pb_engine: PBRankedArenaEngine = null
var hd2d_stage: HD2DBattleStage = null
var _mode_btn: Button = null
var _auto_atk_btn: Button = null
var _auto_grd_btn: Button = null
var _cam_btn: Button = null
var _calm_btn: Button = null
var _guard_btn: Button = null
var _dodge_btn: Button = null
var _focus_btn: Button = null
var _target_btn: Button = null
var _drag_active: bool = false
var _drag_origin: Vector2 = Vector2.ZERO
var _drag_move_vec: Vector2 = Vector2.ZERO
var _player_sprite: Sprite2D
var _enemy_sprite: Sprite2D
var _tex_grass: Texture2D
var _tex_stone: Texture2D
var _tex_cliff: Texture2D
var _tex_fern: Texture2D
var _tex_battle_bg: Texture2D = null
var _tools_layer: CanvasLayer
var _victory_panel: PanelContainer
var _victory_label: Label
var _log_label: Label
var _active_party_idx: int = 0
var _enemy_ai_timer: float = 2.4
var _anim_time: float = 0.0
var _battle_over: bool = false
var _player_lunge: float = 0.0
var _enemy_lunge: float = 0.0
var _player_hp_trail: float = 100.0
var _enemy_hp_trail: float = 100.0
var _primal_freeze_timer: float = 0.0
var _primal_shockwave_t: float = -1.0
var _swap_conduit_t: float = -1.0

var _weather_layer: CanvasLayer
var _weather_tint: ColorRect
var _weather_particles: CPUParticles2D = null
var _weather_tint_tween: Tween = null

var _terrain_layer: CanvasLayer
var _terrain_glow: TextureRect
var _terrain_particles: CPUParticles2D = null
var _terrain_glow_tween: Tween = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tex_grass = BW2SpriteAtlas.load_tex("res://assets/tiles/grass_bw2.png")
	_tex_stone = BW2SpriteAtlas.load_tex("res://assets/tiles/stone_ruin_bw2.png")
	_tex_cliff = BW2SpriteAtlas.load_tex("res://assets/tiles/cliff_rock_bw2.png")
	_tex_fern = BW2SpriteAtlas.load_tex("res://assets/buildings/bw2_fern_prop.png")

	if GameState.party.is_empty():
		GameState.add_caught_creature(GameState.create_creature("kindlony", 5), false)

	_active_party_idx = _find_first_alive_party_index()
	if _active_party_idx < 0:
		GameState.heal_full_party(false)
		_active_party_idx = 0

	# Mount 2D ArenaBattlers inside a hidden container so on_switch_in() never leaks 2D ghost sprites over the HD-2D 3D stage
	_battlers_2d_holder = Node2D.new()
	_battlers_2d_holder.name = "Hidden2DBattlers"
	_battlers_2d_holder.modulate.a = 0.0
	add_child(_battlers_2d_holder)

	player_battler = ArenaBattler.new()
	player_battler.name = "PlayerBattler"
	player_battler.is_player = true
	player_battler.party_index = _active_party_idx
	player_battler.position = Vector2(104, 134)
	_battlers_2d_holder.add_child(player_battler)

	player_animator = BattleSpriteAnimator.new()
	player_animator.name = "PlayerSpriteAnimator"
	player_animator.position = Vector2(0.0, 20.0)
	player_animator.base_scale = Vector2(0.88, 0.88)
	player_animator.set_flip_h(false)
	player_battler.add_child(player_animator)
	_player_sprite = player_animator.get_sprite_2d()

	enemy_battler = ArenaBattler.new()
	enemy_battler.name = "EnemyBattler"
	enemy_battler.is_player = false
	enemy_battler.position = Vector2(266, 108)
	_battlers_2d_holder.add_child(enemy_battler)

	enemy_animator = BattleSpriteAnimator.new()
	enemy_animator.name = "EnemySpriteAnimator"
	enemy_animator.position = Vector2(0.0, 18.0)
	enemy_animator.base_scale = Vector2(0.86, 0.86)
	enemy_animator.set_flip_h(true)
	enemy_battler.add_child(enemy_animator)
	_enemy_sprite = enemy_animator.get_sprite_2d()

	# Pre-create slot 1 ArenaBattlers for 2v2 Doubles (kept dormant in 1v1 Singles)
	var p_slot1 := ArenaBattler.new()
	p_slot1.name = "PlayerBattlerSlot1"
	p_slot1.is_player = true
	p_slot1.party_index = -1
	p_slot1.position = Vector2(92, 148)
	_battlers_2d_holder.add_child(p_slot1)

	var e_slot1 := ArenaBattler.new()
	e_slot1.name = "EnemyBattlerSlot1"
	e_slot1.is_player = false
	e_slot1.position = Vector2(280, 122)
	_battlers_2d_holder.add_child(e_slot1)

	player_battlers = [player_battler, p_slot1]
	enemy_battlers = [enemy_battler, e_slot1]
	p_slot1.fainted.connect(_on_doubles_slot_fainted.bind(true, 1))
	e_slot1.fainted.connect(_on_doubles_slot_fainted.bind(false, 1))
	player_battler.fainted.connect(_on_doubles_slot_fainted.bind(true, 0))
	enemy_battler.fainted.connect(_on_doubles_slot_fainted.bind(false, 0))

	player_battler.move_executed.connect(_on_battler_move_executed.bind(true))
	enemy_battler.move_executed.connect(_on_battler_move_executed.bind(false))

	# BattleSFX grouped instance for weather ability audio feedback
	var battle_sfx := BattleSFX.new()
	battle_sfx.name = "BattleSFX"
	add_child(battle_sfx)

	# ArenaEnvironment syncing GameState habitat & overworld weather
	arena_environment = ArenaEnvironment.new()
	arena_environment.name = "ArenaEnvironment"
	add_child(arena_environment)
	player_battler.hazard_clear_ring_requested.connect(arena_environment.spawn_hazard_clear_ring)
	enemy_battler.hazard_clear_ring_requested.connect(arena_environment.spawn_hazard_clear_ring)

	# BattleHUD (move disabling, weather badge, entry hazard badges, live type-effectiveness pills)
	battle_hud = BattleHUD.new()
	battle_hud.name = "BattleHUD"
	battle_hud.move_selected.connect(_on_player_move_feedback)
	battle_hud.primal_awaken_requested.connect(_on_primal_awaken_requested)
	battle_hud.swap_wheel_requested.connect(_open_tactical_swap_wheel)
	add_child(battle_hud)

	# BattleCameraJuice + dedicated Camera2D (respects TrainerSettings.screen_shake_enabled & 2x speed)
	battle_camera = Camera2D.new()
	battle_camera.name = "BattleCamera2D"
	battle_camera.position = Vector2(192.0, 120.0)
	battle_camera.enabled = true
	add_child(battle_camera)
	battle_camera.make_current()

	camera_juice = BattleCameraJuice.new()
	camera_juice.name = "BattleCameraJuice"
	camera_juice.bind_camera(battle_camera)
	camera_juice.set_suppress_time_restore_callback(func() -> bool:
		return is_instance_valid(tactical_swap_wheel) and tactical_swap_wheel.is_open
	)
	add_child(camera_juice)
	if is_instance_valid(player_animator):
		player_animator.bind_camera_juice(camera_juice)
	if is_instance_valid(enemy_animator):
		enemy_animator.bind_camera_juice(camera_juice)

	# Tactical Slow-Mo Bench Swap Wheel ([TAB] hold or BattleHUD Swap button)
	tactical_swap_wheel = TacticalSwapWheel.new()
	tactical_swap_wheel.name = "TacticalSwapWheel"
	tactical_swap_wheel.swap_selected.connect(_on_tactical_swap_selected)
	add_child(tactical_swap_wheel)

	# First-Battle Onboarding Tutorial (Rival Vex first fight only)
	battle_tutorial_controller = BattleTutorialController.new()
	battle_tutorial_controller.name = "BattleTutorialController"
	add_child(battle_tutorial_controller)

	# BattleController
	battle_controller = BattleController.new()
	battle_controller.name = "BattleController"
	battle_controller.route_moves_through_pb_engine = true
	battle_controller.fallback_scene_path = "res://scenes/overworld.tscn"
	battle_controller.battle_victory.connect(_on_battle_victory)
	battle_controller.battle_defeat.connect(_on_battle_defeat)
	battle_controller.baton_pass_completed.connect(_on_baton_pass_completed)
	battle_controller.pivot_switch_completed.connect(_on_pivot_switch_completed)
	battle_controller.manual_switch_completed.connect(_on_manual_switch_completed)
	battle_controller.forced_switch_completed.connect(_on_forced_switch_completed)
	add_child(battle_controller)

	# PB Ranked Real-Time 1v1 & 2v2 Arena Engine
	pb_engine = PBRankedArenaEngine.new()
	pb_engine.name = "PBRankedArenaEngine"
	pb_engine.move_launched.connect(_on_pb_move_launched)
	pb_engine.attack_landed.connect(_on_pb_attack_landed)
	pb_engine.fighter_attack_landed.connect(_on_pb_fighter_attack_landed)
	pb_engine.attack_missed.connect(_on_pb_attack_missed)
	pb_engine.decoy_intercepted.connect(_on_pb_decoy_intercepted)
	pb_engine.beam_clash_started.connect(_on_pb_beam_clash_started)
	pb_engine.beam_clash_resolved.connect(_on_pb_beam_clash_resolved)
	pb_engine.lunge_clash_triggered.connect(_on_pb_lunge_clash_triggered)
	pb_engine.dodge_triggered.connect(_on_pb_dodge_triggered)
	pb_engine.perfect_guard_triggered.connect(_on_pb_perfect_guard)
	pb_engine.focus_slot_changed.connect(_on_pb_focus_slot_changed)
	pb_engine.target_slot_changed.connect(_on_pb_target_slot_changed)
	pb_engine.match_timeout_resolved.connect(_on_pb_match_timeout_resolved)
	pb_engine.control_mode_changed.connect(_on_pb_control_mode_changed)
	pb_engine.log_event.connect(_set_log)
	add_child(pb_engine)
	if is_instance_valid(battle_hud):
		battle_hud.bind_pb_engine(pb_engine)

	# True 3D HD-2D Battle Arena Stage (shaded Sprite3D fighters + directional shadows + bloom + tilt-shift DoF)
	hd2d_stage = HD2DBattleStage.new()
	hd2d_stage.name = "HD2DBattleStage"
	add_child(hd2d_stage)
	hd2d_stage.setup_stage(GameState.current_habitat_id, pb_engine)
	player_battler.modulate.a = 0.0
	enemy_battler.modulate.a = 0.0

	_setup_terrain_overlay()
	_setup_weather_overlay()
	if not GameState.weather_changed.is_connected(_on_weather_changed):
		GameState.weather_changed.connect(_on_weather_changed)
	if not GameState.terrain_changed.is_connected(_on_terrain_changed):
		GameState.terrain_changed.connect(_on_terrain_changed)
	if TrainerSettings != null and not TrainerSettings.settings_changed.is_connected(_refresh_pb_control_buttons):
		TrainerSettings.settings_changed.connect(_refresh_pb_control_buttons)

	_build_utility_overlay()
	_start_new_encounter()
	_on_weather_changed(GameState.active_weather, 0.0)
	_on_terrain_changed(GameState.active_terrain, 0.0)
	var rival_tut_active := is_instance_valid(battle_tutorial_controller) and battle_tutorial_controller.is_active
	var any_tut_done := bool(GameState.get_flag("battle_tutorial_complete", false)) or bool(GameState.get_flag("battle_tutorial_completed", false))
	if not rival_tut_active and preserve_capture_mode == null and TrainerSettings.battle_tutorial_prompts and not any_tut_done:
		battle_tutorial = BattleTutorialOverlay.new()
		add_child(battle_tutorial)
		battle_tutorial.attach_to_arena(player_battler, enemy_battler, battle_hud)


func _exit_tree() -> void:
	_clear_hit_stop()
	if is_instance_valid(camera_juice):
		camera_juice.clear_shake()
		camera_juice.clear_hit_stop()
	if is_instance_valid(tactical_swap_wheel) and tactical_swap_wheel.is_open:
		tactical_swap_wheel.close_wheel(true)
	var base_scale: float = TrainerSettings.get_base_time_scale() if TrainerSettings != null else 1.0
	if absf(Engine.time_scale - base_scale) > 0.01:
		Engine.time_scale = base_scale
	if AudioManager != null:
		AudioManager.set_low_hp_alert(false)
		AudioManager.set_battle_intensity("normal")
	if GameState.weather_changed.is_connected(_on_weather_changed):
		GameState.weather_changed.disconnect(_on_weather_changed)
	if GameState.terrain_changed.is_connected(_on_terrain_changed):
		GameState.terrain_changed.disconnect(_on_terrain_changed)
	if TrainerSettings != null and TrainerSettings.settings_changed.is_connected(_refresh_pb_control_buttons):
		TrainerSettings.settings_changed.disconnect(_refresh_pb_control_buttons)


func add_camera_shake(intensity: float = 4.5, duration: float = 0.22) -> bool:
	if is_instance_valid(camera_juice):
		return camera_juice.add_shake(intensity, duration)
	return false


func trigger_hit_stop(duration: float = 0.055) -> void:
	if duration <= 0.0:
		return
	if is_instance_valid(camera_juice):
		camera_juice.trigger_hit_stop(duration)
	_hit_stop_timer = maxf(_hit_stop_timer, duration)
	if not _hit_stop_active:
		_hit_stop_active = true
		if not (is_instance_valid(tactical_swap_wheel) and tactical_swap_wheel.is_open):
			Engine.time_scale = BattleCameraJuice.HIT_STOP_TIME_SCALE


func _clear_hit_stop() -> void:
	_hit_stop_timer = 0.0
	if is_instance_valid(camera_juice) and camera_juice.is_hit_stop_active():
		camera_juice.clear_hit_stop()
	if _hit_stop_active:
		_hit_stop_active = false
		if not (is_instance_valid(tactical_swap_wheel) and tactical_swap_wheel.is_open):
			Engine.time_scale = TrainerSettings.get_base_time_scale() if TrainerSettings != null else 1.0


func _setup_terrain_overlay() -> void:
	_terrain_layer = CanvasLayer.new()
	_terrain_layer.layer = 14 # Sits just below _weather_layer (15) and BattleHUD
	add_child(_terrain_layer)

	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.22)])
	grad.offsets = PackedFloat32Array([0.0, 1.0])

	var grad_tex := GradientTexture2D.new()
	grad_tex.gradient = grad
	grad_tex.fill_from = Vector2(0.5, 0.0)
	grad_tex.fill_to = Vector2(0.5, 1.0)
	grad_tex.width = 64
	grad_tex.height = 64

	_terrain_glow = TextureRect.new()
	_terrain_glow.texture = grad_tex
	_terrain_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_terrain_glow.stretch_mode = TextureRect.STRETCH_SCALE
	_terrain_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain_glow.anchor_left = 0.0
	_terrain_glow.anchor_right = 1.0
	_terrain_glow.anchor_top = 0.52 # Bottom-half ground aura only
	_terrain_glow.anchor_bottom = 1.0
	_terrain_glow.modulate = Color(1, 1, 1, 0.0)
	_terrain_layer.add_child(_terrain_glow)


func _on_terrain_changed(new_terrain: int, _duration: float) -> void:
	_tween_terrain_glow(_get_terrain_glow_color(new_terrain))
	_replace_terrain_particles(new_terrain)


func _get_terrain_glow_color(terrain: int) -> Color:
	match terrain:
		GameState.Terrain.ELECTRIC:
			return Color(1.0, 0.90, 0.25, 0.85)
		GameState.Terrain.GRASSY:
			return Color(0.32, 0.88, 0.42, 0.85)
		GameState.Terrain.PSYCHIC:
			return Color(0.92, 0.35, 0.82, 0.85)
		GameState.Terrain.MISTY:
			return Color(0.98, 0.68, 0.88, 0.85)
		_:
			return Color(1.0, 1.0, 1.0, 0.0)


func _tween_terrain_glow(target_color: Color) -> void:
	if _terrain_glow == null:
		return
	if is_instance_valid(_terrain_glow_tween):
		_terrain_glow_tween.kill()

	_terrain_glow_tween = create_tween()
	_terrain_glow_tween.tween_property(_terrain_glow, "modulate", target_color, 0.40) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_OUT)


func _replace_terrain_particles(terrain: int) -> void:
	if is_instance_valid(_terrain_particles):
		var old_p := _terrain_particles
		_terrain_particles = null
		old_p.emitting = false
		if is_inside_tree() and get_tree() != null:
			get_tree().create_timer(old_p.lifetime + 0.1).timeout.connect(old_p.queue_free, CONNECT_ONE_SHOT)
		else:
			old_p.queue_free()

	if terrain == GameState.Terrain.NONE or _terrain_layer == null:
		return

	var vp_size := get_viewport_rect().size
	var p := CPUParticles2D.new()
	p.preprocess = 0.5
	p.position = Vector2(vp_size.x * 0.5, vp_size.y * 0.82)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(vp_size.x * 0.48, vp_size.y * 0.16)
	p.gravity = Vector2.ZERO

	match terrain:
		GameState.Terrain.ELECTRIC:
			# Snappy rising static sparks
			p.amount = 34
			p.lifetime = 0.65
			p.direction = Vector2(0.0, -1.0)
			p.spread = 35.0
			p.initial_velocity_min = 35.0
			p.initial_velocity_max = 75.0
			p.scale_amount_min = 1.5
			p.scale_amount_max = 2.8
			p.color = Color(1.0, 0.94, 0.35, 0.85)

		GameState.Terrain.GRASSY:
			# Gentle drifting leaf/pollen motes
			p.amount = 30
			p.lifetime = 2.0
			p.direction = Vector2(0.25, -1.0)
			p.spread = 40.0
			p.initial_velocity_min = 12.0
			p.initial_velocity_max = 26.0
			p.scale_amount_min = 2.0
			p.scale_amount_max = 3.5
			p.color = Color(0.45, 0.96, 0.52, 0.78)

		GameState.Terrain.PSYCHIC:
			# Floating violet-magenta orbs
			p.amount = 26
			p.lifetime = 1.8
			p.direction = Vector2(0.0, -1.0)
			p.spread = 20.0
			p.initial_velocity_min = 16.0
			p.initial_velocity_max = 34.0
			p.scale_amount_min = 2.0
			p.scale_amount_max = 4.0
			p.color = Color(0.95, 0.45, 0.88, 0.78)

		GameState.Terrain.MISTY:
			# Slow lateral drifting pink mist puffs
			p.amount = 36
			p.lifetime = 2.4
			p.direction = Vector2(1.0, -0.15)
			p.spread = 18.0
			p.initial_velocity_min = 14.0
			p.initial_velocity_max = 28.0
			p.scale_amount_min = 3.0
			p.scale_amount_max = 5.5
			p.color = Color(0.98, 0.76, 0.92, 0.45)

	_terrain_layer.add_child(p)
	p.emitting = true
	_terrain_particles = p


func _setup_weather_overlay() -> void:
	_weather_layer = CanvasLayer.new()
	_weather_layer.layer = 15 # Renders above the arena sprites, below BattleHUD
	add_child(_weather_layer)

	_weather_tint = ColorRect.new()
	_weather_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_weather_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weather_tint.color = Color(0.0, 0.0, 0.0, 0.0)
	_weather_layer.add_child(_weather_tint)


func _on_weather_changed(new_weather: int, _duration: float) -> void:
	_tween_weather_tint(_get_weather_tint_color(new_weather))
	_replace_weather_particles(new_weather)


func _get_weather_tint_color(weather: int) -> Color:
	match weather:
		GameState.Weather.SUN:
			return Color(1.0, 0.72, 0.22, 0.14) # Warm solar glow
		GameState.Weather.RAIN:
			return Color(0.18, 0.36, 0.68, 0.18) # Cool storm wash
		GameState.Weather.SANDSTORM:
			return Color(0.76, 0.58, 0.28, 0.20) # Dusty ochre haze
		GameState.Weather.SNOW:
			return Color(0.68, 0.88, 1.0, 0.16) # Crisp frosty snowscape tint
		_:
			return Color(0.0, 0.0, 0.0, 0.0)


func _tween_weather_tint(target_color: Color) -> void:
	if _weather_tint == null:
		return
	if is_instance_valid(_weather_tint_tween):
		_weather_tint_tween.kill()

	_weather_tint_tween = create_tween()
	_weather_tint_tween.tween_property(_weather_tint, "color", target_color, 0.45) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_OUT)


func _replace_weather_particles(weather: int) -> void:
	# Gracefully retire the previous emitter
	if is_instance_valid(_weather_particles):
		var old_p := _weather_particles
		_weather_particles = null
		old_p.emitting = false
		if is_inside_tree() and get_tree() != null:
			get_tree().create_timer(old_p.lifetime + 0.1).timeout.connect(old_p.queue_free, CONNECT_ONE_SHOT)
		else:
			old_p.queue_free()

	if weather == GameState.Weather.NONE or _weather_layer == null:
		return

	var vp_size := get_viewport_rect().size
	var p := CPUParticles2D.new()
	p.preprocess = 0.6
	p.z_index = 5

	match weather:
		GameState.Weather.SUN:
			# Floating golden heat motes drifting gently upward
			p.position = Vector2(vp_size.x * 0.5, vp_size.y * 0.55)
			p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
			p.emission_rect_extents = Vector2(vp_size.x * 0.55, vp_size.y * 0.5)
			p.amount = 28
			p.lifetime = 2.4
			p.direction = Vector2(0.15, -1.0)
			p.spread = 28.0
			p.gravity = Vector2.ZERO
			p.initial_velocity_min = 12.0
			p.initial_velocity_max = 26.0
			p.scale_amount_min = 1.5
			p.scale_amount_max = 3.5
			p.color = Color(1.0, 0.90, 0.45, 0.65)

		GameState.Weather.RAIN:
			# Fast diagonal rain droplets sweeping across the arena
			p.position = Vector2(vp_size.x * 0.6, -12.0)
			p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
			p.emission_rect_extents = Vector2(vp_size.x * 0.75, 4.0)
			p.amount = 90
			p.lifetime = 0.85
			p.direction = Vector2(-0.32, 1.0)
			p.spread = 4.0
			p.gravity = Vector2(-40.0, 320.0)
			p.initial_velocity_min = 280.0
			p.initial_velocity_max = 380.0
			p.scale_amount_min = 1.5
			p.scale_amount_max = 2.5
			p.color = Color(0.62, 0.84, 1.0, 0.75)

		GameState.Weather.SANDSTORM:
			# Wind-driven sand grit blowing right-to-left across the field
			p.position = Vector2(vp_size.x + 12.0, vp_size.y * 0.5)
			p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
			p.emission_rect_extents = Vector2(6.0, vp_size.y * 0.55)
			p.amount = 85
			p.lifetime = 1.15
			p.direction = Vector2(-1.0, 0.16)
			p.spread = 10.0
			p.gravity = Vector2(-120.0, 20.0)
			p.initial_velocity_min = 260.0
			p.initial_velocity_max = 400.0
			p.scale_amount_min = 1.5
			p.scale_amount_max = 3.5
			p.color = Color(0.90, 0.76, 0.48, 0.78)

		GameState.Weather.SNOW:
			# Crisp gently drifting pixel snow flakes
			p.position = Vector2(vp_size.x * 0.5, -10.0)
			p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
			p.emission_rect_extents = Vector2(vp_size.x * 0.65, 4.0)
			p.amount = 72
			p.lifetime = 2.8
			p.direction = Vector2(-0.22, 1.0)
			p.spread = 20.0
			p.gravity = Vector2(-10.0, 32.0)
			p.initial_velocity_min = 32.0
			p.initial_velocity_max = 68.0
			p.scale_amount_min = 1.5
			p.scale_amount_max = 3.0
			p.color = Color(0.86, 0.96, 1.0, 0.85)

	_weather_layer.add_child(p)
	p.emitting = true
	_weather_particles = p


func _process(delta: float) -> void:
	var unscaled_dt: float = delta / maxf(0.05, Engine.time_scale)
	if _hit_stop_active:
		_hit_stop_timer = maxf(0.0, _hit_stop_timer - unscaled_dt)
		if _hit_stop_timer <= 0.0:
			_clear_hit_stop()
		else:
			queue_redraw()
			return

	if is_enemy_stunned_for_catch:
		stun_to_catch_timer = maxf(0.0, stun_to_catch_timer - unscaled_dt)
		if is_instance_valid(_catch_btn):
			_catch_btn.text = "STUN-CATCH (%.1fs)" % stun_to_catch_timer
		if stun_to_catch_timer <= 0.0:
			is_enemy_stunned_for_catch = false
			if is_instance_valid(_catch_btn):
				_catch_btn.text = "CATCH ORB"
				_catch_btn.disabled = true

	_anim_time += delta
	if _primal_shockwave_t >= 0.0:
		_primal_shockwave_t += delta
		if _primal_shockwave_t >= 0.60:
			_primal_shockwave_t = -1.0
	if _swap_conduit_t >= 0.0:
		_swap_conduit_t += delta
		if _swap_conduit_t >= 0.40:
			_swap_conduit_t = -1.0
	if _boss_shield_shockwave_t >= 0.0:
		_boss_shield_shockwave_t += delta
		if _boss_shield_shockwave_t >= 0.65:
			_boss_shield_shockwave_t = -1.0

	if _primal_freeze_timer > 0.0:
		_primal_freeze_timer = maxf(0.0, _primal_freeze_timer - delta)
		queue_redraw()
		return

	if is_instance_valid(player_animator) and player_battler != null:
		player_animator.set_hp_ratio(float(player_battler.hp) / float(maxi(1, player_battler.max_hp)))
		player_animator.set_primal_awakened(player_battler.is_primal_awakened)
		player_animator.set_status(ArenaBattler.status_to_string(player_battler.status))
		player_animator.visible = player_battler.hp > 0 or player_animator.is_fainted
	if is_instance_valid(enemy_animator) and enemy_battler != null:
		enemy_animator.set_hp_ratio(float(enemy_battler.hp) / float(maxi(1, enemy_battler.max_hp)))
		enemy_animator.set_stunned(is_enemy_stunned_for_catch)
		enemy_animator.set_status(ArenaBattler.status_to_string(enemy_battler.status))
		enemy_animator.visible = enemy_battler.hp > 0 or is_enemy_stunned_for_catch or enemy_animator.is_fainted

	# Smooth warm-white HP lag trails
	if player_battler != null:
		if float(player_battler.hp) < _player_hp_trail:
			_player_hp_trail = move_toward(_player_hp_trail, float(player_battler.hp), maxf(24.0, float(player_battler.max_hp) * 1.1) * delta)
		else:
			_player_hp_trail = float(player_battler.hp)
	if enemy_battler != null:
		if float(enemy_battler.hp) < _enemy_hp_trail:
			_enemy_hp_trail = move_toward(_enemy_hp_trail, float(enemy_battler.hp), maxf(24.0, float(enemy_battler.max_hp) * 1.1) * delta)
		else:
			_enemy_hp_trail = float(enemy_battler.hp)

	if not _battle_over and is_instance_valid(pb_engine) and pb_engine.battle_active:
		var manual_inp := Vector2.ZERO
		if pb_engine.control_mode == PBRankedArenaEngine.ControlMode.MANUAL:
			manual_inp = Vector2(
				(1.0 if Input.is_action_pressed("move_right") else 0.0) - (1.0 if Input.is_action_pressed("move_left") else 0.0),
				(1.0 if Input.is_action_pressed("move_down") else 0.0) - (1.0 if Input.is_action_pressed("move_up") else 0.0)
			)
			if manual_inp.length_squared() < 0.01 and _drag_active:
				manual_inp = _drag_move_vec
		pb_engine.step(delta, manual_inp)
		_refresh_pb_control_buttons()

	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _battle_over or not is_instance_valid(pb_engine):
		return

	# Mouse controls: Click 2v2 HP plaques to Focus Swap / Target Lock; Right-Click to Guard; Drag to Move in Manual Mode
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if pb_engine.trigger_guard(true):
				get_viewport().set_input_as_handled()
				_refresh_pb_control_buttons()
				return
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var mpos := get_local_mouse_position()
				if pb_engine.is_doubles() and _try_click_doubles_plaque(mpos):
					get_viewport().set_input_as_handled()
					return
				if pb_engine.control_mode == PBRankedArenaEngine.ControlMode.MANUAL and mpos.y >= 46.0 and mpos.y <= 164.0:
					_drag_active = true
					_drag_origin = mpos
					_drag_move_vec = Vector2.ZERO
			else:
				_drag_active = false
				_drag_move_vec = Vector2.ZERO
	elif event is InputEventMouseMotion and _drag_active:
		var delta_v := get_local_mouse_position() - _drag_origin
		_drag_move_vec = (delta_v / 26.0).limit_length(1.0) if delta_v.length() > 4.0 else Vector2.ZERO

	# Gamepad LT (Guard) / LB (Focus Swap in 2v2) / RB (Target Lock in 2v2)
	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if jm.axis == JOY_AXIS_TRIGGER_LEFT and jm.axis_value >= 0.55:
			if pb_engine.trigger_guard(true):
				get_viewport().set_input_as_handled()
				_refresh_pb_control_buttons()
				return
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed and pb_engine.is_doubles():
			if jb.button_index == JOY_BUTTON_LEFT_SHOULDER:
				pb_engine.swap_player_focus()
				get_viewport().set_input_as_handled()
				return
			elif jb.button_index == JOY_BUTTON_RIGHT_SHOULDER:
				pb_engine.cycle_enemy_target()
				get_viewport().set_input_as_handled()
				return

	if InputMap.has_action("guard") and event.is_action_pressed("guard"):
		if pb_engine.trigger_guard(true):
			get_viewport().set_input_as_handled()
			_refresh_pb_control_buttons()
			return
	if InputMap.has_action("dodge") and event.is_action_pressed("dodge"):
		var dir := Vector2(
			(1.0 if Input.is_action_pressed("move_right") else 0.0) - (1.0 if Input.is_action_pressed("move_left") else 0.0),
			(1.0 if Input.is_action_pressed("move_down") else 0.0) - (1.0 if Input.is_action_pressed("move_up") else 0.0)
		)
		if pb_engine.trigger_dodge(true, dir):
			get_viewport().set_input_as_handled()
			_refresh_pb_control_buttons()
			return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_G:
				if pb_engine.trigger_guard(true):
					get_viewport().set_input_as_handled()
					_refresh_pb_control_buttons()
			elif k.keycode == KEY_SPACE or k.keycode == KEY_SHIFT:
				var dir := Vector2(
					(1.0 if Input.is_action_pressed("move_right") else 0.0) - (1.0 if Input.is_action_pressed("move_left") else 0.0),
					(1.0 if Input.is_action_pressed("move_down") else 0.0) - (1.0 if Input.is_action_pressed("move_up") else 0.0)
				)
				if pb_engine.trigger_dodge(true, dir):
					get_viewport().set_input_as_handled()
					_refresh_pb_control_buttons()
			elif k.keycode == KEY_Q and pb_engine.is_doubles():
				pb_engine.swap_player_focus()
				get_viewport().set_input_as_handled()
			elif k.keycode == KEY_E and pb_engine.is_doubles():
				pb_engine.cycle_enemy_target()
				get_viewport().set_input_as_handled()
			elif k.keycode == KEY_V:
				pb_engine.toggle_control_mode()
				get_viewport().set_input_as_handled()
			elif k.keycode == KEY_C:
				if TrainerSettings != null:
					TrainerSettings.toggle_battle_camera_mode(false)
					_refresh_pb_control_buttons()
				get_viewport().set_input_as_handled()


func _try_click_doubles_plaque(pos: Vector2) -> bool:
	# Left stacked player plaques: slot_0 (y=15..37), slot_1 (y=39..61)
	if pos.x >= 6.0 and pos.x <= 144.0:
		if pos.y >= 15.0 and pos.y <= 37.0:
			pb_engine.swap_player_focus(0)
			return true
		if pos.y >= 39.0 and pos.y <= 61.0:
			pb_engine.swap_player_focus(1)
			return true
	# Right stacked enemy plaques: slot_0 (y=15..37), slot_1 (y=39..61)
	if pos.x >= 240.0 and pos.x <= 378.0:
		if pos.y >= 15.0 and pos.y <= 37.0:
			pb_engine.cycle_enemy_target(0)
			return true
		if pos.y >= 39.0 and pos.y <= 61.0:
			pb_engine.cycle_enemy_target(1)
			return true
	return false


func _on_player_move_feedback(mv: MoveVFXData) -> void:
	if _battle_over or mv == null or not is_instance_valid(pb_engine):
		return
	var res := pb_engine.request_player_move(mv)
	if not bool(res.get("ok", false)):
		var rsn := str(res.get("reason", ""))
		if rsn == "out_of_reach":
			_set_log("%s is out of %s reach!" % [mv.display_name, ArenaBattler.get_move_reach_band(mv)])
	elif bool(res.get("queued", false)):
		_set_log("Queued %s!" % mv.display_name)
	if is_instance_valid(battle_hud):
		battle_hud.refresh_move_buttons()


func _on_pb_move_launched(is_player: bool, move_data: MoveVFXData, attack_kind: String, _origin_xz: Vector2, _dir_xz: Vector2) -> void:
	var atk_anim: BattleSpriteAnimator = player_animator if is_player else enemy_animator
	if is_instance_valid(atk_anim) and not atk_anim.is_fainted:
		if attack_kind == "lunge":
			atk_anim.play_physical_attack(atk_anim.global_position + Vector2(atk_anim.facing_sign * 42.0, 0.0))
		else:
			var rim_col: Color = MoveDatabase.TYPE_COLORS.get(move_data.element_type, Color("#00E5FF") if is_player else Color("#FFB020")) as Color
			atk_anim.play_special_attack(rim_col)


func _on_pb_attack_landed(attacker_is_player: bool, move_data: MoveVFXData, result: Dictionary, impact_xz: Vector2, was_guarded: bool) -> void:
	var dealt: int = int(result.get("damage", 0))
	var col: Color = MoveDatabase.TYPE_COLORS.get(move_data.element_type, Color("#FFB020")) as Color
	if is_instance_valid(hd2d_stage):
		hd2d_stage.spawn_impact_burst(impact_xz, Color(0.24, 0.94, 1.0) if was_guarded else col, 0.85 if dealt > 0 else 0.50)
		if dealt > 0:
			var is_crit_h := bool(result.get("crit", false))
			hd2d_stage.add_shake(0.18 if is_crit_h else 0.09)
			if is_crit_h or float(result.get("effectiveness", 1.0)) >= 2.0:
				hd2d_stage.add_impact_zoom(0.45)
	if dealt > 0:
		var def_anim: BattleSpriteAnimator = enemy_animator if attacker_is_player else player_animator
		var is_crit := bool(result.get("crit", false))
		var eff := float(result.get("effectiveness", 1.0))
		if is_instance_valid(def_anim):
			def_anim.play_hit_reaction(is_crit, eff > 1.05)
		if AudioManager != null:
			if was_guarded:
				AudioManager.play_combat_sfx("guard_block")
			elif is_crit:
				AudioManager.play_combat_sfx("hit_crit")
			elif eff > 1.05:
				AudioManager.play_combat_sfx("hit_super_effective")
			elif eff < 0.95:
				AudioManager.play_combat_sfx("hit_not_very_effective")
			else:
				AudioManager.play_combat_sfx("hit_normal")


func _on_pb_fighter_attack_landed(_attacker: BattleFighterNode, defender: BattleFighterNode, _move_data: MoveVFXData, result: Dictionary, _impact_xz: Vector2, was_guarded: bool) -> void:
	if int(result.get("damage", 0)) > 0 and is_instance_valid(defender) and is_instance_valid(defender.billboard):
		defender.billboard.trigger_flash(Color(1.0, 0.45, 0.35) if not was_guarded else Color(0.45, 0.94, 1.0), 0.16)


func _on_pb_decoy_intercepted(is_player_decoy: bool, pos_xz: Vector2, _move_data: MoveVFXData) -> void:
	if is_instance_valid(hd2d_stage):
		hd2d_stage.spawn_impact_burst(pos_xz, Color(0.38, 0.94, 1.0) if is_player_decoy else Color(1.0, 0.76, 0.32), 0.65)
	if AudioManager != null:
		AudioManager.play_combat_sfx("dodge_dash")


func _on_pb_focus_slot_changed(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= player_battlers.size():
		return
	player_battler = player_battlers[slot_index]
	if is_instance_valid(player_battler) and player_battler.party_index >= 0:
		_active_party_idx = player_battler.party_index
	if is_instance_valid(battle_controller):
		battle_controller.player_battler = player_battler
	if is_instance_valid(battle_hud):
		battle_hud.bind_battlers(player_battler, enemy_battler)
	if is_instance_valid(tactical_swap_wheel):
		tactical_swap_wheel.bind_context(player_battler, enemy_battler, _active_party_idx)
	if AudioManager != null:
		AudioManager.play_ui_sfx("cursor")
	_refresh_pb_control_buttons()
	queue_redraw()


func _on_pb_target_slot_changed(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= enemy_battlers.size():
		return
	enemy_battler = enemy_battlers[slot_index]
	if is_instance_valid(battle_controller):
		battle_controller.enemy_battler = enemy_battler
	if is_instance_valid(battle_hud):
		battle_hud.bind_battlers(player_battler, enemy_battler)
	if AudioManager != null:
		AudioManager.play_ui_sfx("cursor")
	_refresh_pb_control_buttons()
	queue_redraw()


func _on_pb_match_timeout_resolved(player_won: bool, player_hp_pct: float, enemy_hp_pct: float) -> void:
	if _battle_over:
		return
	_set_log("⏱ TIME UP! Team HP: You %d%% vs Foe %d%%!" % [int(round(player_hp_pct * 100.0)), int(round(enemy_hp_pct * 100.0))])
	if player_won:
		battle_controller.enemy_roster_remaining = 0
		battle_controller.handle_victory()
	else:
		battle_controller.handle_defeat()


func _on_pb_attack_missed(_attacker_is_player: bool, _move_data: MoveVFXData, pos_xz: Vector2, reason: String) -> void:
	if reason == "dodged" and is_instance_valid(hd2d_stage):
		hd2d_stage.spawn_impact_burst(pos_xz, Color(0.55, 0.94, 1.0), 0.42)


func _on_pb_beam_clash_started(clash_xz: Vector2, _p_pow: float, _e_pow: float) -> void:
	if is_instance_valid(hd2d_stage):
		hd2d_stage.add_shake(0.24)
		hd2d_stage.spawn_impact_burst(clash_xz, Color(1.0, 0.90, 0.44), 1.1)
	if AudioManager != null:
		AudioManager.play_combat_sfx("beam_clash")
	else:
		BattleSFX.play_cue("parry", self)


func _on_pb_beam_clash_resolved(_winner_is_player: bool, clash_xz: Vector2) -> void:
	if is_instance_valid(hd2d_stage):
		hd2d_stage.add_shake(0.32)
		hd2d_stage.spawn_impact_burst(clash_xz, Color(1.0, 0.72, 0.22), 1.35)


func _on_pb_lunge_clash_triggered(clash_xz: Vector2) -> void:
	if is_instance_valid(hd2d_stage):
		hd2d_stage.add_shake(0.22)
		hd2d_stage.spawn_impact_burst(clash_xz, Color(1.0, 0.96, 0.72), 0.95)
	BattleSFX.play_cue("parry", self)


func _on_pb_dodge_triggered(is_player: bool, _dir_xz: Vector2) -> void:
	if is_instance_valid(hd2d_stage):
		var pos := pb_engine.player_pos if is_player else pb_engine.enemy_pos
		hd2d_stage.spawn_impact_burst(pos, Color(0.30, 0.92, 1.0), 0.48)
	BattleSFX.play_cue("dodge_dash", self)


func _on_pb_perfect_guard(_is_player: bool) -> void:
	if is_instance_valid(hd2d_stage):
		hd2d_stage.add_shake(0.16)
	BattleSFX.play_cue("parry", self)


func _on_pb_control_mode_changed(_mode: int, _auto_atk: bool) -> void:
	_refresh_pb_control_buttons()


func _refresh_pb_control_buttons() -> void:
	if not is_instance_valid(pb_engine):
		return
	var is_manual := pb_engine.control_mode == PBRankedArenaEngine.ControlMode.MANUAL
	if is_instance_valid(_mode_btn):
		_mode_btn.text = "MANUAL" if is_manual else "AUTO"
	if is_instance_valid(_auto_atk_btn):
		_auto_atk_btn.text = "ATK:ON" if pb_engine.auto_attacks_enabled else "ATK:OFF"
	if is_instance_valid(_auto_grd_btn):
		_auto_grd_btn.text = "GRD:ON" if pb_engine.auto_guard_enabled else "GRD:OFF"
	if is_instance_valid(_cam_btn) and TrainerSettings != null:
		_cam_btn.text = "CAM:3D" if TrainerSettings.battle_camera_mode == "behind" else "CAM:SIDE"
	if is_instance_valid(_calm_btn) and TrainerSettings != null:
		_calm_btn.text = "CALM:ON" if TrainerSettings.calm_camera else "CALM"
	if is_instance_valid(_focus_btn):
		_focus_btn.visible = pb_engine.is_doubles()
		_focus_btn.text = "Q:P%d" % (pb_engine.focused_player_slot + 1)
	if is_instance_valid(_target_btn):
		_target_btn.visible = pb_engine.is_doubles()
		_target_btn.text = "E:F%d" % (pb_engine.targeted_enemy_slot + 1)
	if is_instance_valid(_guard_btn):
		if pb_engine.player_guard_timer > 0.0:
			_guard_btn.text = "GUARD!"
		elif pb_engine.player_guard_cd > 0.05:
			_guard_btn.text = "GRD %.1f" % pb_engine.player_guard_cd
		else:
			_guard_btn.text = "GUARD"
		_guard_btn.disabled = pb_engine.player_guard_cd > 0.05 and pb_engine.player_guard_timer <= 0.0
	if is_instance_valid(_dodge_btn):
		if pb_engine.player_dodge_cd > 0.05:
			_dodge_btn.text = "DDG %.1f" % pb_engine.player_dodge_cd
		else:
			_dodge_btn.text = "DODGE"
		_dodge_btn.disabled = pb_engine.player_dodge_cd > 0.05


func _on_battler_move_executed(move_data: MoveVFXData, _target: ArenaBattler, result: Dictionary, is_player_attacker: bool) -> void:
	if move_data == null:
		return
	var atk_anim: BattleSpriteAnimator = player_animator if is_player_attacker else enemy_animator
	var def_anim: BattleSpriteAnimator = enemy_animator if is_player_attacker else player_animator

	if is_instance_valid(atk_anim) and not atk_anim.is_fainted:
		if move_data.category == MoveVFXData.Category.PHYSICAL:
			var dst_pos: Vector2 = def_anim.global_position if is_instance_valid(def_anim) else (atk_anim.global_position + Vector2(atk_anim.facing_sign * 48.0, 0.0))
			atk_anim.play_physical_attack(dst_pos)
		else:
			var rim_col: Color = MoveDatabase.TYPE_COLORS.get(move_data.element_type, Color("#00E5FF") if is_player_attacker else Color("#FFB020")) as Color
			atk_anim.play_special_attack(rim_col)

	var dealt: int = int(result.get("damage", 0))
	if dealt > 0 and is_instance_valid(def_anim):
		var is_crit: bool = bool(result.get("crit", false))
		var is_super: bool = float(result.get("effectiveness", 1.0)) > 1.05
		def_anim.play_hit_reaction(is_crit, is_super)


func _on_primal_awaken_requested() -> void:
	trigger_primal_awakening()


func trigger_primal_awakening() -> bool:
	if _battle_over or not is_instance_valid(player_battler):
		return false
	if not player_battler.activate_primal_awakening():
		return false
	_primal_freeze_timer = 0.45
	_primal_shockwave_t = 0.0
	add_camera_shake(5.5, 0.24)
	EpochMedalManager.notify_event("primal_awakening", { "species_id": player_battler.species_id })
	if AudioManager != null:
		AudioManager.play_combat_sfx("primal_awaken", 0.5)
		var cry_payload: Variant = GameState.party[player_battler.party_index] if (player_battler.party_index >= 0 and player_battler.party_index < GameState.party.size()) else player_battler.species_id
		AudioManager.play_cry(cry_payload, 0.92)
	if is_instance_valid(enemy_battler) and enemy_battler.boss_shield_active:
		enemy_battler.break_boss_shield_bars(1)
	_set_log("⚡ PRIMAL AWAKENING! %s surged to 1.25x Paleo-Tech Overclock!" % player_battler.display_name.to_upper())
	queue_redraw()
	return true


func _start_new_encounter() -> void:
	_battle_over = false
	_used_tactical_swap_this_battle = false
	_player_kos_this_battle = 0
	_enemy_ai_timer = 2.4
	if _victory_panel != null:
		_victory_panel.visible = false

	_active_party_idx = _find_first_alive_party_index()
	if _active_party_idx < 0:
		_active_party_idx = 0

	# Reset active slot pointers back to slot 0 for encounter init
	player_battler = player_battlers[0]
	enemy_battler = enemy_battlers[0]
	player_battler.party_index = _active_party_idx
	player_battler.sync_from_party(_active_party_idx)
	player_battler.reset_move_cooldowns()
	player_battler.reset_primal_awakening()
	enemy_battler.reset_primal_awakening()
	enemy_battler.reset_boss_shield()
	_enemy_slot_dicts = [{}, {}]
	_trainer_next_reserve_idx = 1
	_primal_freeze_timer = 0.0
	_primal_shockwave_t = -1.0
	_boss_shield_triggered = false
	_boss_shield_shockwave_t = -1.0
	if is_instance_valid(_expedition_catch_panel):
		_expedition_catch_panel.visible = false
	player_battler.moves = _build_moves_for_battler(player_battler)
	_player_hp_trail = float(player_battler.hp)

	# Load pending overworld wild / trainer / legendary battle context if provided, then consume it
	_battle_context = GameState.pending_battle_context.duplicate(true)
	GameState.pending_battle_context.clear()
	is_expedition_battle = bool(_battle_context.get("is_expedition_battle", false))
	_active_enemy_dict = {}
	_trainer_roster.clear()
	_trainer_roster_idx = 0
	_boss_phase_shifted = false
	_battle_exit_outcome = "win"
	_battle_exit_resolved = false
	battle_controller.enemy_roster_remaining = 0

	var ctx_habitat := str(_battle_context.get("habitat_id", GameState.current_habitat_id))
	var ctx_weather := int(_battle_context.get("weather", GameState.current_overworld_weather))
	var mode := str(_battle_context.get("mode", "wild"))

	# 4-line Preserve Capture Mode Hook: route wild Preserve encounters into Lure & Orb Mode
	if GameState.preserve_active and mode == "wild":
		_launch_preserve_capture_mode(_battle_context)
		return

	var is_legendary_ctx := bool(_battle_context.get("is_legendary", false)) or bool(_battle_context.get("is_legendary_encounter", false))
	if is_legendary_ctx and (_battle_context.get("enemy_creature") is Dictionary):
		var leg_dict: Dictionary = _battle_context["enemy_creature"] as Dictionary
		_load_enemy_from_dict(leg_dict, "")
		battle_controller.base_exp_reward = maxi(160, enemy_battler.level * 40)
		battle_controller.base_prize_money = maxi(500, enemy_battler.level * 60)
	elif mode == "trainer" and (_battle_context.get("party_roster") is Array) and not (_battle_context["party_roster"] as Array).is_empty():
		for r_mon in (_battle_context["party_roster"] as Array):
			if r_mon is Dictionary:
				_trainer_roster.append((r_mon as Dictionary).duplicate(true))
		battle_controller.enemy_roster_remaining = maxi(0, _trainer_roster.size() - 1)
		_load_enemy_from_dict(_trainer_roster[0], "")
		battle_controller.base_exp_reward = maxi(80, enemy_battler.level * 30)
		battle_controller.base_prize_money = maxi(200, int(_battle_context.get("prize_money", enemy_battler.level * 60)))
	elif mode == "wild" and (_battle_context.get("encounter") is Dictionary) and not (_battle_context["encounter"] as Dictionary).is_empty():
		var enc_dict: Dictionary = _battle_context["encounter"] as Dictionary
		_load_enemy_from_dict(enc_dict, "Wild")
		battle_controller.base_exp_reward = maxi(65, enemy_battler.level * 26)
		battle_controller.base_prize_money = maxi(150, enemy_battler.level * 45)
	else:
		var preset: Dictionary = ENEMY_PRESETS[randi() % ENEMY_PRESETS.size()]
		var player_lv: int = maxi(4, player_battler.level)
		var enemy_lv: int = clampi(player_lv + randi_range(-1, 2), 3, 95)
		var enemy_mon: Dictionary = GameState.prepare_wild_encounter(str(preset["species_id"]), enemy_lv)
		enemy_mon["held_item"] = str(preset.get("held_item", ""))
		enemy_mon["ability"] = str(preset.get("ability", ""))
		enemy_mon["display_name"] = str(preset["name"])
		_load_enemy_from_dict(enemy_mon, "")
		battle_controller.base_exp_reward = maxi(65, enemy_lv * 26)
		battle_controller.base_prize_money = maxi(150, enemy_lv * 45)

	# 3-line Hidden Grotto Hook: apply guaranteed Hidden Ability and bonus Egg/Tutor move
	if bool(_battle_context.get("is_hidden_grotto_encounter", false)):
		enemy_battler.ability = GameState.get_species_hidden_ability(enemy_battler.species_id) if bool(_battle_context.get("guaranteed_hidden_ability", false)) else enemy_battler.ability
		_inject_bonus_move(enemy_battler, str(_battle_context.get("bonus_move_id", "")))

	battle_controller.is_simulated_bout = GameState.is_simulated_battle(_battle_context)
	enemy_battler.ai_profile = str(_battle_context.get("ai_profile", "")).strip_edges().to_lower()
	if bool(_battle_context.get("is_dojo_training", false)):
		var exp_mult: float = maxf(0.1, float(_battle_context.get("bonus_exp_multiplier", 1.0)))
		battle_controller.base_exp_reward = int(round(float(battle_controller.base_exp_reward) * exp_mult))
		battle_controller.base_prize_money = 0
	elif battle_controller.is_simulated_bout and bool(_battle_context.get("is_battle_tower", false)):
		battle_controller.base_exp_reward = 0
		battle_controller.base_prize_money = 0

	# Extinction Mode: First-Encounter-Per-Zone catch eligibility tracking
	var is_wild_or_leg := (mode == "wild" or is_legendary_ctx)
	if is_wild_or_leg and not battle_controller.is_simulated_bout:
		var enc_zone := str(_battle_context.get("extinction_zone_id", _battle_context.get("zone_id", ctx_habitat))).strip_edges().to_lower()
		if enc_zone.is_empty():
			enc_zone = GameState.current_zone_id
		_battle_context["extinction_zone_id"] = enc_zone
		if GameState.is_extinction_mode:
			var is_first_enc := GameState.register_extinction_wild_encounter(enc_zone, false)
			_battle_context["extinction_catch_allowed"] = is_first_enc

	# Detect 1v1 Singles vs 2v2 Doubles format
	var raw_fmt: Variant = _battle_context.get("battle_format", "singles_1v1")
	var wants_doubles: bool = bool(_battle_context.get("is_doubles", false))
	if raw_fmt is int:
		wants_doubles = wants_doubles or (int(raw_fmt) == PBRankedArenaEngine.BattleFormat.DOUBLES_2V2)
	else:
		wants_doubles = wants_doubles or (str(raw_fmt).strip_edges().to_lower() == "doubles_2v2")

	var second_player_idx: int = _find_next_alive_party_index([_active_party_idx])
	var can_run_doubles: bool = wants_doubles and second_player_idx >= 0 and _trainer_roster.size() >= 2

	battle_controller.suppress_auto_faint_end = can_run_doubles
	battle_controller.start_battle(player_battler, enemy_battler, battle_hud)

	var active_p_list: Array[ArenaBattler] = [player_battler]
	var active_e_list: Array[ArenaBattler] = [enemy_battler]
	if can_run_doubles:
		var p1 := player_battlers[1]
		p1.party_index = second_player_idx
		p1.sync_from_party(second_player_idx)
		p1.reset_move_cooldowns()
		p1.reset_primal_awakening()
		p1.moves = _build_moves_for_battler(p1)
		if not p1.is_in_group("player_battlers"):
			p1.add_to_group("player_battlers")
		p1.on_switch_in()
		active_p_list.append(p1)

		var e1 := enemy_battlers[1]
		e1.reset_primal_awakening()
		e1.reset_boss_shield()
		var d1 := _load_enemy_into_battler(e1, _trainer_roster[1], "")
		_enemy_slot_dicts[1] = d1
		if not e1.is_in_group("enemy_battlers"):
			e1.add_to_group("enemy_battlers")
		e1.on_switch_in()
		active_e_list.append(e1)
		_trainer_next_reserve_idx = 2
		battle_controller.enemy_roster_remaining = maxi(0, _trainer_roster.size() - 2)
	else:
		_trainer_next_reserve_idx = 1

	if is_instance_valid(pb_engine):
		var slots_cnt: int = 2 if can_run_doubles else 1
		var p_rigs: Array[BattleFighterNode] = hd2d_stage.get_fighter_rigs(true, slots_cnt) if is_instance_valid(hd2d_stage) else []
		var e_rigs: Array[BattleFighterNode] = hd2d_stage.get_fighter_rigs(false, slots_cnt) if is_instance_valid(hd2d_stage) else []
		var team_sz: int = maxi(GameState.party.size(), maxi(1, _trainer_roster.size()))
		var is_wild_timer: bool = (mode == "wild" and not is_legendary_ctx)
		var match_dur: float = float(_battle_context.get("match_duration_sec", PBRankedArenaEngine.resolve_match_duration(team_sz, is_wild_timer)))
		var fmt_enum: int = PBRankedArenaEngine.BattleFormat.DOUBLES_2V2 if can_run_doubles else PBRankedArenaEngine.BattleFormat.SINGLES_1V1
		pb_engine.setup_format_match(active_p_list, active_e_list, fmt_enum, match_dur, p_rigs, e_rigs, is_wild_timer)
		_refresh_pb_control_buttons()
	if not enemy_battler.hp_changed.is_connected(_on_enemy_hp_changed_phase_check):
		enemy_battler.hp_changed.connect(_on_enemy_hp_changed_phase_check)
	if not player_battler.hp_changed.is_connected(_on_player_hp_changed_audio_check):
		player_battler.hp_changed.connect(_on_player_hp_changed_audio_check)
	if AudioManager != null:
		AudioManager.enter_battle_audio(_battle_context)
	_on_player_hp_changed_audio_check(player_battler.hp, player_battler.max_hp)
	if is_instance_valid(arena_environment):
		arena_environment.apply_habitat(ctx_habitat, ctx_weather, GameState.active_weather == GameState.Weather.NONE)
		_activate_arena_hazards_from_context()
	_tex_battle_bg = _resolve_battle_bg_texture(ctx_habitat)

	_refresh_sprites()
	_refresh_extinction_catch_ui()
	if is_instance_valid(tactical_swap_wheel):
		tactical_swap_wheel.bind_context(player_battler, enemy_battler, _active_party_idx)
	if is_instance_valid(battle_tutorial_controller):
		battle_tutorial_controller.attach_to_battle(_battle_context, player_battler, enemy_battler, battle_hud, arena_environment)
	var shiny_tag := " ★SHINY" if enemy_battler.is_shiny else ""
	var intro_msg: String
	if mode == "trainer":
		var t_name := str(_battle_context.get("trainer_name", "Trainer"))
		if can_run_doubles:
			intro_msg = "%s challenged you to a 2v2! (%s & %s)" % [t_name, enemy_battlers[0].display_name, enemy_battlers[1].display_name]
		else:
			intro_msg = "%s sent out %s (Lv.%d)!" % [t_name, enemy_battler.display_name, enemy_battler.level]
	else:
		intro_msg = "%s%s (Lv.%d) appeared!" % ["Wild" + shiny_tag + " " if not enemy_battler.display_name.begins_with("Wild") else "", enemy_battler.display_name, enemy_battler.level]
	var catch_state := GameState.can_use_catch_orb_in_battle(_battle_context)
	if not str(catch_state.get("notice", "")).is_empty():
		intro_msg += "  [%s]" % str(catch_state["notice"])
	_set_log(intro_msg)


func _resolve_battle_bg_texture(habitat_id: String) -> Texture2D:
	var h := ("%s %s" % [habitat_id, GameState.current_zone_id]).to_lower()
	var bg_path := "res://assets/battle_bg/basalt_haven.png"
	if h.contains("citadel") or h.contains("observatory") or h.contains("council") or h.contains("sanctuary") or h.contains("spire") or h.contains("apex"):
		bg_path = "res://assets/battle_bg/epoch_citadel.png"
	elif h.contains("caldera") or h.contains("volcan") or h.contains("magma") or h.contains("lava") or h.contains("sparkcrag") or h.contains("drakeperch"):
		bg_path = "res://assets/battle_bg/caldera.png"
	elif h.contains("route") or h.contains("cycad") or h.contains("canopy") or h.contains("fern") or h.contains("verdant") or h.contains("marsh"):
		bg_path = "res://assets/battle_bg/route_1.png"
	if ResourceLoader.exists(bg_path):
		return ResourceLoader.load(bg_path) as Texture2D
	return null


func _load_enemy_from_dict(mon: Dictionary, prefix: String) -> void:
	var hydrated := _load_enemy_into_battler(enemy_battlers[0], mon, prefix)
	_active_enemy_dict = hydrated
	if _enemy_slot_dicts.size() < 2:
		_enemy_slot_dicts = [{}, {}]
	_enemy_slot_dicts[0] = hydrated
	_enemy_hp_trail = float(enemy_battlers[0].hp)


func _load_enemy_into_battler(target_b: ArenaBattler, mon: Dictionary, prefix: String) -> Dictionary:
	var hydrated: Dictionary = mon.duplicate(true)
	var sp_id := str(hydrated.get("species_id", "cycylo")).to_lower()
	var lv := clampi(int(hydrated.get("level", 5)), 1, GameState.MAX_LEVEL)
	if not hydrated.has("max_hp") or not hydrated.has("types"):
		var base_mon := GameState.create_creature(sp_id, lv)
		for k in base_mon.keys():
			if not hydrated.has(k):
				hydrated[k] = base_mon[k]
	target_b.species_id = sp_id
	var base_name := str(hydrated.get("display_name", target_b.species_id.capitalize()))
	target_b.display_name = ("%s %s" % [prefix, base_name]).strip_edges() if not prefix.is_empty() and not base_name.begins_with(prefix) else base_name
	target_b.level = lv
	target_b.max_hp = maxi(1, int(hydrated.get("max_hp", 40)))
	target_b.hp = target_b.max_hp
	target_b.atk = maxi(1, int(hydrated.get("atk", 20)))
	target_b.def = maxi(1, int(hydrated.get("def", 20)))
	target_b.sp_atk = maxi(1, int(hydrated.get("sp_atk", 20)))
	target_b.sp_def = maxi(1, int(hydrated.get("sp_def", 20)))
	target_b.spd = maxi(1, int(hydrated.get("spd", 20)))
	target_b.is_shiny = bool(hydrated.get("is_shiny", false))
	target_b.is_triple_fused = bool(hydrated.get("is_triple_fused", false))
	target_b.is_unstable_chimera = bool(hydrated.get("is_unstable_chimera", false))
	target_b.boss_hp_segments = maxi(1, int(hydrated.get("boss_hp_segments", 3 if target_b.is_unstable_chimera else 1)))
	target_b.types.clear()
	for t in hydrated.get("types", ["Normal"]):
		target_b.types.append(str(t))
	target_b.held_item = str(hydrated.get("held_item", ""))
	target_b.ability = str(hydrated.get("ability", ""))
	target_b.status = ArenaBattler.StatusCondition.NONE
	target_b.state = ArenaBattler.State.IDLE
	target_b.reset_move_cooldowns()
	var loaded_moves: Array[MoveVFXData] = []
	for raw_mid in hydrated.get("moves", []):
		var mv := MoveDatabase.get_move(str(raw_mid))
		if mv != null:
			loaded_moves.append(mv)
	target_b.moves = loaded_moves if not loaded_moves.is_empty() else _build_enemy_moves(target_b)
	return hydrated


func _on_doubles_slot_fainted(fainted_b: ArenaBattler, is_player_side: bool, slot_idx: int) -> void:
	if AudioManager != null:
		AudioManager.play_combat_sfx("faint_drop")
	if _battle_over or not is_instance_valid(pb_engine) or not pb_engine.is_doubles():
		return

	if is_player_side:
		_player_kos_this_battle += 1
		if is_instance_valid(fainted_b) and fainted_b.party_index >= 0 and fainted_b.party_index < GameState.party.size():
			GameState.party[fainted_b.party_index]["hp"] = 0
		# Collect currently active alive party indices so we never send out a duplicate slot
		var exclude_idxs: Array[int] = []
		for pf in pb_engine.player_fighters:
			if is_instance_valid(pf) and pf.is_alive() and is_instance_valid(pf.battler):
				exclude_idxs.append(pf.battler.party_index)
		var next_p := _find_next_alive_party_index(exclude_idxs)
		if next_p >= 0:
			fainted_b.party_index = next_p
			fainted_b.sync_from_party(next_p)
			fainted_b.reset_move_cooldowns()
			fainted_b.moves = _build_moves_for_battler(fainted_b)
			fainted_b.on_switch_in()
			if slot_idx < pb_engine.player_fighters.size():
				pb_engine.player_fighters[slot_idx].bind_battler(fainted_b, next_p, slot_idx)
				pb_engine.start_slot_switch_cooldown(pb_engine.player_fighters[slot_idx])
			_refresh_sprites()
			if pb_engine.focused_player_slot == slot_idx:
				_on_pb_focus_slot_changed(slot_idx)
			_set_log("Go! %s stepped into Slot %d!" % [fainted_b.display_name, slot_idx + 1])
			return
		# Check if partner slot is still alive; if all wiped -> defeat
		var any_p_alive := false
		for pf in pb_engine.player_fighters:
			if is_instance_valid(pf) and pf.is_alive():
				any_p_alive = true
				break
		if not any_p_alive:
			battle_controller.handle_defeat()
		else:
			pb_engine.swap_player_focus()
	else:
		# Enemy slot fainted in 2v2: send next reserve from trainer roster if any remain
		if _trainer_next_reserve_idx < _trainer_roster.size():
			var next_mon: Dictionary = _trainer_roster[_trainer_next_reserve_idx]
			_trainer_next_reserve_idx += 1
			battle_controller.enemy_roster_remaining = maxi(0, _trainer_roster.size() - _trainer_next_reserve_idx)
			var hydrated := _load_enemy_into_battler(fainted_b, next_mon, "")
			if slot_idx < _enemy_slot_dicts.size():
				_enemy_slot_dicts[slot_idx] = hydrated
			fainted_b.on_switch_in()
			if slot_idx < pb_engine.enemy_fighters.size():
				pb_engine.enemy_fighters[slot_idx].bind_battler(fainted_b, -1, slot_idx)
				pb_engine.start_slot_switch_cooldown(pb_engine.enemy_fighters[slot_idx])
			_refresh_sprites()
			if _is_major_boss_battle() and _trainer_next_reserve_idx >= _trainer_roster.size():
				if AudioManager != null:
					AudioManager.set_battle_intensity("final_creature")
			_set_log("%s sent out %s!" % [str(_battle_context.get("trainer_name", "Trainer")), fainted_b.display_name])
			return
		var alive_enemies := 0
		for ef in pb_engine.enemy_fighters:
			if is_instance_valid(ef) and ef.is_alive():
				alive_enemies += 1
		if alive_enemies == 1 and _is_major_boss_battle() and AudioManager != null:
			AudioManager.set_battle_intensity("final_creature")
		if alive_enemies <= 0:
			battle_controller.enemy_roster_remaining = 0
			battle_controller.handle_victory()
		else:
			pb_engine.cycle_enemy_target()


func _run_enemy_ai_turn() -> void:
	var chosen: MoveVFXData = enemy_battler.choose_best_move(player_battler)
	if chosen == null:
		return
	if is_instance_valid(battle_tutorial_controller):
		battle_tutorial_controller.notify_enemy_telegraph()
	var res: Dictionary = enemy_battler.use_move(chosen, player_battler)
	if is_instance_valid(battle_tutorial):
		battle_tutorial.notify_enemy_attack()
	var dmg: int = int(res.get("damage", 0))
	if dmg > 0:
		add_camera_shake(3.0, 0.14)
		_set_log("%s used %s for %d dmg!" % [enemy_battler.display_name, chosen.display_name, dmg])
	else:
		_set_log("%s used %s!" % [enemy_battler.display_name, chosen.display_name])


func _on_battle_victory(exp_res: Dictionary, prize_res: Dictionary) -> void:
	# Award Dojo training bonus EVs on each knocked-out sparring partner
	if bool(_battle_context.get("is_dojo_training", false)):
		var bonus_evs: Variant = _battle_context.get("bonus_ev_yield", {})
		if bonus_evs is Dictionary and not (bonus_evs as Dictionary).is_empty():
			GameState.award_party_evs(_active_party_idx, bonus_evs as Dictionary, false)

	# If fighting a multi-creature trainer, send out the next trainer creature before ending
	if not _trainer_roster.is_empty() and _trainer_roster_idx + 1 < _trainer_roster.size():
		_trainer_roster_idx += 1
		battle_controller.enemy_roster_remaining = maxi(0, _trainer_roster.size() - 1 - _trainer_roster_idx)
		battle_controller._battle_ended = false
		_load_enemy_from_dict(_trainer_roster[_trainer_roster_idx], "")
		enemy_battler.on_switch_in()
		battle_hud.bind_battlers(player_battler, enemy_battler)
		_refresh_sprites()
		if is_instance_valid(enemy_animator):
			enemy_animator.play_switch_in(Color("#FFB020"))
		if _is_major_boss_battle() and _trainer_roster_idx == _trainer_roster.size() - 1:
			AudioManager.set_battle_intensity("final_creature")
		_set_log("%s sent out %s!" % [str(_battle_context.get("trainer_name", "Trainer")), enemy_battler.display_name])
		return

	_battle_over = true
	_clear_hit_stop()
	if is_instance_valid(tactical_swap_wheel) and tactical_swap_wheel.is_open:
		tactical_swap_wheel.close_wheel(true)
	AudioManager.set_low_hp_alert(false)
	AudioManager.set_battle_intensity("normal")
	if AudioManager != null:
		var v_jingle := "victory_boss" if _is_major_boss_battle() else ("victory_trainer" if str(_battle_context.get("mode", "wild")) == "trainer" else "victory_wild")
		AudioManager.play_jingle(v_jingle)
	var simulated := GameState.is_simulated_battle(_battle_context)
	var no_story := bool(_battle_context.get("no_story_side_effects", false))
	if not simulated and not no_story and str(_battle_context.get("mode", "")) == "trainer":
		var t_id := str(_battle_context.get("trainer_id", ""))
		var t_name := str(_battle_context.get("trainer_name", "")).strip_edges().to_lower()
		if not t_id.is_empty():
			GameState.mark_trainer_defeated(t_id, false)
		if t_id.to_lower().contains("rival_vex") or t_name.contains("rival vex"):
			EpochMedalManager.notify_event("rival_vex_win", { "trainer_id": t_id })
		if bool(_battle_context.get("is_apex_trial", false)) and GameState.active_trial_id.is_empty():
			var tr_id := str(_battle_context.get("trial_id", ""))
			if not tr_id.is_empty():
				GameState.complete_apex_trial(tr_id, true)
	if _used_tactical_swap_this_battle and _player_kos_this_battle == 0:
		EpochMedalManager.notify_event("perfect_pivot_win", {
			"used_tactical_swap": true,
			"player_kos": 0,
		})
	if not simulated and not no_story and bool(_battle_context.get("is_hidden_grotto_encounter", false)):
		var gid := str(_battle_context.get("grotto_id", "")).strip_edges().to_lower()
		if not gid.is_empty():
			GameState.clear_grotto(gid, true)

	_refresh_sprites()
	if is_expedition_battle:
		_show_expedition_catch_and_swap_bar()
		return

	# Stun-to-Catch at 0 HP for catchable wild / legendary encounters
	var catch_check := GameState.can_use_catch_orb_in_battle(_battle_context)
	if enable_stun_to_catch and not simulated and bool(catch_check.get("allowed", false)):
		is_enemy_stunned_for_catch = true
		stun_to_catch_timer = maxf(0.5, stun_to_catch_duration)
		if is_instance_valid(_catch_btn):
			_catch_btn.visible = true
			_catch_btn.disabled = false
			_catch_btn.text = "STUN-CATCH (%.1fs)" % stun_to_catch_timer
		enemy_stunned_for_catch.emit(stun_to_catch_timer)
	elif is_instance_valid(enemy_animator):
		enemy_animator.play_faint()

	var exp_total: int = int(exp_res.get("total", 0))
	var prize_total: int = int(prize_res.get("total", 0))
	var msg := "VICTORY! +%d EXP  |  +%dG" % [exp_total, prize_total]
	if is_enemy_stunned_for_catch:
		msg += "  |  STUNNED — THROW CATCH ORB!"
	if bool(exp_res.get("boosted", false)):
		msg += " (Lucky Egg!)"
	if bool(prize_res.get("doubled", false)):
		msg += " (Amulet Coin x2!)"
	_set_log(msg)
	if _victory_label != null:
		_victory_label.text = msg
	if _victory_panel != null:
		_victory_panel.visible = true


func _on_battle_defeat(wiped: bool) -> void:
	_player_kos_this_battle += 1
	if is_instance_valid(player_animator):
		player_animator.play_faint()
	_clear_hit_stop()
	if wiped and is_instance_valid(tactical_swap_wheel) and tactical_swap_wheel.is_open:
		tactical_swap_wheel.close_wheel(true)
	var simulated := GameState.is_simulated_battle(_battle_context)
	if is_expedition_battle:
		expedition_player_ko.emit(_active_party_idx)
	# Extinction Mode Permadeath Hook: record fallen creature for archive & removal on battle exit
	if GameState.is_extinction_mode and not simulated:
		var fallen_zone := str(_battle_context.get("habitat_id", GameState.current_zone_id))
		var rec := GameState.record_extinction_fallen(_active_party_idx, fallen_zone, _battle_context)
		if not rec.is_empty():
			_set_log("EXTINCTION: %s (Lv.%d) fell and will be memorialized!" % [str(rec["display_name"]), int(rec["level"])])

	if wiped:
		_battle_over = true
		AudioManager.set_low_hp_alert(false)
		if simulated:
			_set_log("Simulated bout ended! Your party returns unharmed.")
		else:
			_set_log("All party vitals critical! Initiating Emergency Conduit Recall...")
			GameState.handle_party_blackout(_battle_context, blackout_perform_scene_change)
		return

	var next_idx := _find_first_alive_party_index()
	if next_idx >= 0:
		_battle_over = false
		battle_controller._battle_ended = false
		_switch_to_party_member(next_idx)


func _switch_to_party_member(new_idx: int) -> void:
	if new_idx < 0 or new_idx >= GameState.party.size():
		return
	_active_party_idx = new_idx
	player_battler.party_index = new_idx
	player_battler.sync_from_party(new_idx)
	player_battler.reset_move_cooldowns()
	player_battler.moves = _build_moves_for_battler(player_battler)
	player_battler.on_switch_in()
	_player_hp_trail = float(player_battler.hp)
	battle_hud.bind_player_battler(player_battler)
	if is_instance_valid(tactical_swap_wheel):
		tactical_swap_wheel.bind_context(player_battler, enemy_battler, _active_party_idx)
	_on_player_hp_changed_audio_check(player_battler.hp, player_battler.max_hp)
	_refresh_sprites()
	if is_instance_valid(player_animator):
		player_animator.play_switch_in(Color("#00E5FF"))
	_set_log("Go! %s!" % player_battler.display_name)


func _on_baton_pass_completed(is_player: bool, new_party_index: int) -> void:
	if not is_player:
		return
	_active_party_idx = new_party_index
	player_battler.moves = _build_moves_for_battler(player_battler)
	_player_hp_trail = float(player_battler.hp)
	battle_hud.bind_battlers(player_battler, enemy_battler)
	if is_instance_valid(tactical_swap_wheel):
		tactical_swap_wheel.bind_context(player_battler, enemy_battler, _active_party_idx)
	_refresh_sprites()
	if is_instance_valid(player_animator):
		player_animator.play_switch_in(Color("#FFB020"))
	_set_log("Baton Pass! Go, %s!" % player_battler.display_name)


func _on_pivot_switch_completed(is_player: bool, new_party_index: int) -> void:
	if not is_player:
		return
	_active_party_idx = new_party_index
	player_battler.moves = _build_moves_for_battler(player_battler)
	_player_hp_trail = float(player_battler.hp)
	battle_hud.bind_battlers(player_battler, enemy_battler)
	if is_instance_valid(tactical_swap_wheel):
		tactical_swap_wheel.bind_context(player_battler, enemy_battler, _active_party_idx)
	_refresh_sprites()
	if is_instance_valid(player_animator):
		player_animator.play_switch_in(Color("#00E5FF"))
	_set_log("Pivot Switch! Go, %s!" % player_battler.display_name)


func _on_forced_switch_completed(is_player: bool, new_party_index: int) -> void:
	if not is_player:
		return
	_active_party_idx = new_party_index
	player_battler.moves = _build_moves_for_battler(player_battler)
	_player_hp_trail = float(player_battler.hp)
	battle_hud.bind_battlers(player_battler, enemy_battler)
	if is_instance_valid(tactical_swap_wheel):
		tactical_swap_wheel.bind_context(player_battler, enemy_battler, _active_party_idx)
	_refresh_sprites()
	if is_instance_valid(player_animator):
		player_animator.play_switch_in(Color(0.96, 0.44, 0.42))
	_set_log("Forced switch! %s was dragged onto the field!" % player_battler.display_name)


func _on_manual_switch_completed(is_player: bool, new_party_index: int) -> void:
	if not is_player:
		return
	_active_party_idx = new_party_index
	player_battler.moves = _build_moves_for_battler(player_battler)
	_player_hp_trail = float(player_battler.hp)
	_swap_conduit_t = 0.0
	if is_instance_valid(pb_engine):
		var focused_f := pb_engine.get_focused_player_fighter()
		if is_instance_valid(focused_f):
			focused_f.bind_battler(player_battler, new_party_index, focused_f.slot_index)
			pb_engine.start_slot_switch_cooldown(focused_f)
	battle_hud.bind_battlers(player_battler, enemy_battler)
	if is_instance_valid(tactical_swap_wheel):
		tactical_swap_wheel.bind_context(player_battler, enemy_battler, _active_party_idx)
	_refresh_sprites()
	if is_instance_valid(player_animator):
		player_animator.play_switch_in(Color("#00E5FF"))
	_set_log("Conduit Swap! Go, %s! (0.4s Phase Guard)" % player_battler.display_name)


func _open_tactical_swap_wheel() -> void:
	if _battle_over or not is_instance_valid(tactical_swap_wheel):
		return
	if GameState.party.size() <= 1:
		_set_log("No other party members available to switch!")
		return
	tactical_swap_wheel.open_wheel(_active_party_idx, enemy_battler)


func _on_tactical_swap_selected(target_idx: int) -> void:
	if _battle_over:
		return
	if not battle_controller.request_manual_switch(true, target_idx):
		_set_log("Can't switch! %s is trapped!" % player_battler.display_name)
	else:
		_used_tactical_swap_this_battle = true


func _on_switch_pressed() -> void:
	if _battle_over or GameState.party.size() <= 1:
		_set_log("No other party members available to switch!")
		return
	if is_instance_valid(tactical_swap_wheel):
		tactical_swap_wheel.open_wheel(_active_party_idx, enemy_battler)
		return
	for offset in range(1, GameState.party.size()):
		var candidate := (_active_party_idx + offset) % GameState.party.size()
		if bool(GameState.party[candidate].get("is_egg", false)):
			continue
		if int(GameState.party[candidate].get("hp", 0)) > 0:
			if not battle_controller.request_manual_switch(true, candidate):
				_set_log("Can't switch! %s is trapped!" % player_battler.display_name)
			return
	_set_log("No other healthy party members!")


func _on_cycle_item_pressed() -> void:
	if _battle_over or _active_party_idx < 0 or _active_party_idx >= GameState.party.size():
		return
	var cur := player_battler.held_item
	var idx := HELD_ITEM_CYCLE.find(cur)
	var next_item: String = HELD_ITEM_CYCLE[(idx + 1) % HELD_ITEM_CYCLE.size()]
	player_battler.held_item = next_item
	GameState.party[_active_party_idx]["held_item"] = next_item
	player_battler.held_item_changed.emit(next_item)
	if next_item == "amulet_coin":
		player_battler.check_amulet_coin_participation()
	battle_hud.refresh_move_buttons()
	var item_lbl := "NONE" if next_item.is_empty() else next_item.replace("_", " ").to_upper()
	_set_log("Equipped %s on %s!" % [item_lbl, player_battler.display_name])


func _on_cycle_weather_pressed() -> void:
	if _battle_over:
		return
	match GameState.active_weather:
		GameState.Weather.NONE:
			GameState.set_weather(GameState.Weather.SUN, 15.0)
			_set_log("Harsh Sunlight began!")
		GameState.Weather.SUN:
			GameState.set_weather(GameState.Weather.RAIN, 15.0)
			_set_log("Heavy Rain started to fall!")
		GameState.Weather.RAIN:
			GameState.set_weather(GameState.Weather.SANDSTORM, 18.0)
			_set_log("A Sandstorm kicked up!")
		GameState.Weather.SANDSTORM:
			GameState.set_weather(GameState.Weather.SNOW, 18.0)
			_set_log("Snowscape chilled the arena!")
		_:
			GameState.clear_weather()
			_set_log("The weather cleared.")


func _on_cycle_terrain_pressed() -> void:
	if _battle_over:
		return
	match GameState.active_terrain:
		GameState.Terrain.NONE:
			GameState.set_terrain(GameState.Terrain.ELECTRIC, 15.0)
			_set_log("An electric current ran across the battlefield!")
		GameState.Terrain.ELECTRIC:
			GameState.set_terrain(GameState.Terrain.GRASSY, 15.0)
			_set_log("Grass grew to cover the battlefield!")
		GameState.Terrain.GRASSY:
			GameState.set_terrain(GameState.Terrain.PSYCHIC, 15.0)
			_set_log("The battlefield got weird! (Psychic Terrain)")
		GameState.Terrain.PSYCHIC:
			GameState.set_terrain(GameState.Terrain.MISTY, 15.0)
			_set_log("Mist swirled around the battlefield!")
		_:
			GameState.clear_terrain()
			_set_log("The terrain returned to normal.")


func _find_first_alive_party_index() -> int:
	return _find_next_alive_party_index([])


func _find_next_alive_party_index(exclude: Array[int]) -> int:
	for i in range(GameState.party.size()):
		if exclude.has(i):
			continue
		if bool(GameState.party[i].get("is_egg", false)):
			continue
		if int(GameState.party[i].get("hp", 0)) > 0:
			return i
	return -1


func _resolve_battler_texture(b: ArenaBattler, custom_dict: Dictionary = {}) -> Texture2D:
	if not is_instance_valid(b):
		return null
	var d := custom_dict
	if d.is_empty() and b.is_player and b.party_index >= 0 and b.party_index < GameState.party.size():
		d = GameState.party[b.party_index]
	if not d.is_empty():
		if bool(d.get("is_triple_fused", false)):
			var t_ids: Array = d.get("triple_species_ids", []) as Array
			var vis_t := FusionSpriteBuilder.build_triple_fusion_visual(t_ids, bool(d.get("is_shiny", false)), int(d.get("fusion_sprite_index", 0)), bool(d.get("is_unstable_chimera", false)))
			var tex_t: Texture2D = vis_t.get("texture") as Texture2D
			if tex_t != null:
				return tex_t
		elif bool(d.get("is_fused", false)):
			var h_id := str(d.get("head_species_id", d.get("head_id", ""))).strip_edges().to_lower()
			var b_id := str(d.get("body_species_id", d.get("body_id", ""))).strip_edges().to_lower()
			var variant := FusionSpriteBuilder.normalize_variant(str(d.get("fusion_sprite_variant", FusionSpriteBuilder.VARIANT_BADASS)))
			var vis_f := FusionSpriteBuilder.build_fusion_visual(h_id, b_id, bool(d.get("is_shiny", false)), "", variant, int(d.get("fusion_sprite_index", 0)))
			var tex_f: Texture2D = vis_f.get("texture") as Texture2D
			if tex_f != null:
				return tex_f
		var sp_tex := FusionSpriteBuilder._resolve_base_texture(str(d.get("species_id", b.species_id)))
		if sp_tex != null:
			return sp_tex
	return BW2SpriteAtlas.get_species_texture(b.species_id)


func _refresh_sprites() -> void:
	if is_instance_valid(player_animator):
		var player_visual_dict: Dictionary = {}
		if player_battler.party_index >= 0 and player_battler.party_index < GameState.party.size():
			player_visual_dict = GameState.party[player_battler.party_index]
		else:
			player_visual_dict = {
				"species_id": player_battler.species_id,
				"types": player_battler.types,
				"ability": player_battler.ability,
				"is_shiny": player_battler.is_shiny,
				"is_fused": false,
			}
		player_animator.apply_creature_visual(player_visual_dict)
		player_animator.set_hp_ratio(float(player_battler.hp) / float(maxi(1, player_battler.max_hp)))

	if is_instance_valid(enemy_animator):
		var enemy_visual_dict: Dictionary = _active_enemy_dict
		if enemy_visual_dict.is_empty():
			enemy_visual_dict = {
				"species_id": enemy_battler.species_id,
				"types": enemy_battler.types,
				"ability": enemy_battler.ability,
				"is_shiny": enemy_battler.is_shiny,
				"is_fused": false,
			}
		enemy_animator.apply_creature_visual(enemy_visual_dict)
		enemy_animator.set_hp_ratio(float(enemy_battler.hp) / float(maxi(1, enemy_battler.max_hp)))

	if is_instance_valid(hd2d_stage):
		var p_tex_list: Array[Texture2D] = []
		var e_tex_list: Array[Texture2D] = []
		var slots := 2 if (is_instance_valid(pb_engine) and pb_engine.is_doubles()) else 1
		for si in range(slots):
			var pb_slot := player_battlers[si] if si < player_battlers.size() else player_battler
			var pt := _player_sprite.texture if (si == 0 and pb_slot == player_battler and is_instance_valid(_player_sprite) and _player_sprite.texture != null) else _resolve_battler_texture(pb_slot)
			p_tex_list.append(pt)
			var eb_slot := enemy_battlers[si] if si < enemy_battlers.size() else enemy_battler
			var ed: Dictionary = _enemy_slot_dicts[si] if si < _enemy_slot_dicts.size() else _active_enemy_dict
			var et := _enemy_sprite.texture if (si == 0 and eb_slot == enemy_battler and is_instance_valid(_enemy_sprite) and _enemy_sprite.texture != null) else _resolve_battler_texture(eb_slot, ed)
			e_tex_list.append(et)
		hd2d_stage.sync_all_fighter_visuals(p_tex_list, e_tex_list)


func _build_moves_for_battler(b: ArenaBattler) -> Array[MoveVFXData]:
	var result: Array[MoveVFXData] = []
	if b.party_index >= 0 and b.party_index < GameState.party.size():
		var known: Array = GameState.party[b.party_index].get("moves", [])
		for raw_id in known:
			var mv := MoveDatabase.get_move(str(raw_id))
			if mv != null:
				result.append(mv)
	if not result.is_empty():
		return result

	var primary_type: String = b.types[0] if not b.types.is_empty() else "Normal"
	var m1: MoveVFXData
	if primary_type.to_lower() == "fire":
		m1 = MoveDatabase.get_move("flamethrower")
	elif primary_type.to_lower() == "water":
		m1 = MoveDatabase.get_move("scald")
	elif primary_type.to_lower() == "grass":
		m1 = MoveDatabase.get_move("leaf_blade")
	else:
		m1 = MoveDatabase.get_move("slash")

	return [
		m1,
		MoveDatabase.get_move("knock_off"),
		MoveDatabase.get_move("rapid_spin"),
		MoveDatabase.get_move("stealth_rock"),
	]


func _build_enemy_moves(b: ArenaBattler) -> Array[MoveVFXData]:
	var primary_type: String = b.types[0] if not b.types.is_empty() else "Normal"
	var atk_mv: MoveVFXData
	match primary_type.to_lower():
		"fire":
			atk_mv = MoveDatabase.get_move("ember")
		"water":
			atk_mv = MoveDatabase.get_move("water_gun")
		"grass":
			atk_mv = MoveDatabase.get_move("giga_drain")
		_:
			atk_mv = MoveDatabase.get_move("tackle")
	return [
		atk_mv,
		MoveDatabase.get_move("spikes"),
		MoveDatabase.get_move("toxic_spikes"),
		MoveDatabase.get_move("defog"),
	]


func _build_utility_overlay() -> void:
	_tools_layer = CanvasLayer.new()
	_tools_layer.layer = 35
	add_child(_tools_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tools_layer.add_child(root)

	var log_bg := PanelContainer.new()
	log_bg.name = "BattleLogPill"
	log_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_bg.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	log_bg.offset_left = 48
	log_bg.offset_right = -48
	log_bg.offset_top = -90
	log_bg.offset_bottom = -77
	var log_sb := StyleBoxFlat.new()
	log_sb.bg_color = Color(0.04, 0.06, 0.11, 0.84)
	log_sb.border_color = Color(0.92, 0.70, 0.24, 0.72)
	log_sb.set_border_width_all(1)
	log_sb.anti_aliasing = false
	log_sb.content_margin_left = 6
	log_sb.content_margin_right = 6
	log_sb.content_margin_top = 1
	log_sb.content_margin_bottom = 1
	log_bg.add_theme_stylebox_override("panel", log_sb)
	root.add_child(log_bg)

	_log_label = Label.new()
	_log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_log_label.add_theme_font_size_override("font_size", 6)
	_log_label.add_theme_color_override("font_color", Color(0.98, 0.95, 0.80))
	_log_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.09))
	_log_label.add_theme_constant_override("outline_size", 1)
	log_bg.add_child(_log_label)

	# Top-Right Quick Toggles (Auto Attacks, Auto Guard, Camera Mode, Calm Camera — saved in TrainerSettings)
	var top_right_hbox := HBoxContainer.new()
	top_right_hbox.name = "TopRightQuickToggles"
	top_right_hbox.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right_hbox.offset_left = -152
	top_right_hbox.offset_right = -4
	top_right_hbox.offset_top = 2
	top_right_hbox.offset_bottom = 14
	top_right_hbox.alignment = BoxContainer.ALIGNMENT_END
	top_right_hbox.add_theme_constant_override("separation", 2)
	root.add_child(top_right_hbox)

	_auto_atk_btn = _make_util_btn("ATK:ON", Color(0.10, 0.22, 0.14), Color(0.45, 0.92, 0.56))
	_auto_atk_btn.add_theme_font_size_override("font_size", 5)
	_auto_atk_btn.pressed.connect(func() -> void:
		if is_instance_valid(pb_engine):
			pb_engine.toggle_auto_attacks()
	)
	top_right_hbox.add_child(_auto_atk_btn)

	_auto_grd_btn = _make_util_btn("GRD:ON", Color(0.08, 0.18, 0.28), Color(0.24, 0.90, 1.0))
	_auto_grd_btn.add_theme_font_size_override("font_size", 5)
	_auto_grd_btn.pressed.connect(func() -> void:
		if is_instance_valid(pb_engine):
			pb_engine.toggle_auto_guard()
	)
	top_right_hbox.add_child(_auto_grd_btn)

	_cam_btn = _make_util_btn("CAM:SIDE", Color(0.18, 0.14, 0.08), Color(1.0, 0.78, 0.24))
	_cam_btn.add_theme_font_size_override("font_size", 5)
	_cam_btn.pressed.connect(func() -> void:
		if TrainerSettings != null:
			TrainerSettings.toggle_battle_camera_mode(false)
			_refresh_pb_control_buttons()
	)
	top_right_hbox.add_child(_cam_btn)

	_calm_btn = _make_util_btn("CALM", Color(0.12, 0.14, 0.20), Color(0.68, 0.78, 0.90))
	_calm_btn.add_theme_font_size_override("font_size", 5)
	_calm_btn.pressed.connect(func() -> void:
		if TrainerSettings != null:
			TrainerSettings.set_calm_camera(not TrainerSettings.calm_camera, false)
			_refresh_pb_control_buttons()
	)
	top_right_hbox.add_child(_calm_btn)

	var util_hbox := HBoxContainer.new()
	util_hbox.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	util_hbox.offset_top = -75
	util_hbox.offset_bottom = -60
	util_hbox.offset_left = 4
	util_hbox.offset_right = -4
	util_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	util_hbox.add_theme_constant_override("separation", 3)
	root.add_child(util_hbox)

	_mode_btn = _make_util_btn("AUTO", Color(0.08, 0.22, 0.30), Color(0.24, 0.92, 1.0))
	_mode_btn.pressed.connect(func() -> void:
		if is_instance_valid(pb_engine):
			pb_engine.toggle_control_mode()
	)
	util_hbox.add_child(_mode_btn)

	_focus_btn = _make_util_btn("Q:P1", Color(0.28, 0.20, 0.06), Color(1.0, 0.80, 0.22))
	_focus_btn.visible = false
	_focus_btn.pressed.connect(func() -> void:
		if is_instance_valid(pb_engine):
			pb_engine.swap_player_focus()
	)
	util_hbox.add_child(_focus_btn)

	_target_btn = _make_util_btn("E:F1", Color(0.30, 0.10, 0.10), Color(1.0, 0.36, 0.28))
	_target_btn.visible = false
	_target_btn.pressed.connect(func() -> void:
		if is_instance_valid(pb_engine):
			pb_engine.cycle_enemy_target()
	)
	util_hbox.add_child(_target_btn)

	_guard_btn = _make_util_btn("GUARD", Color(0.10, 0.20, 0.32), Color(0.34, 0.88, 1.0))
	_guard_btn.pressed.connect(func() -> void:
		if is_instance_valid(pb_engine):
			pb_engine.trigger_guard(true)
			_refresh_pb_control_buttons()
	)
	util_hbox.add_child(_guard_btn)

	_dodge_btn = _make_util_btn("DODGE", Color(0.20, 0.18, 0.30), Color(0.76, 0.62, 1.0))
	_dodge_btn.pressed.connect(func() -> void:
		if is_instance_valid(pb_engine):
			pb_engine.trigger_dodge(true)
			_refresh_pb_control_buttons()
	)
	util_hbox.add_child(_dodge_btn)

	var switch_btn := _make_util_btn("SWITCH", Color(0.14, 0.24, 0.34), Color(0.48, 0.76, 0.98))
	switch_btn.pressed.connect(_on_switch_pressed)
	util_hbox.add_child(switch_btn)
	if battle_hud != null:
		battle_hud.switch_button = switch_btn
		battle_hud.refresh_trapped_state()

	_catch_btn = _make_util_btn("ORB", Color(0.28, 0.16, 0.08), Color(1.0, 0.74, 0.24))
	_catch_btn.pressed.connect(_on_catch_orb_pressed)
	util_hbox.add_child(_catch_btn)

	var flee_btn := _make_util_btn("RUN", Color(0.28, 0.13, 0.14), Color(0.88, 0.36, 0.36))
	flee_btn.pressed.connect(_finish_and_exit_battle.bind("flee"))
	util_hbox.add_child(flee_btn)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)

	_victory_panel = PanelContainer.new()
	_victory_panel.visible = false
	var v_sb := StyleBoxFlat.new()
	v_sb.bg_color = Color(0.08, 0.10, 0.14, 0.96)
	v_sb.border_color = Color(0.95, 0.78, 0.24)
	v_sb.set_border_width_all(2)
	v_sb.anti_aliasing = false
	v_sb.content_margin_left = 10
	v_sb.content_margin_right = 10
	v_sb.content_margin_top = 8
	v_sb.content_margin_bottom = 8
	_victory_panel.add_theme_stylebox_override("panel", v_sb)
	center.add_child(_victory_panel)

	var v_vbox := VBoxContainer.new()
	v_vbox.add_theme_constant_override("separation", 6)
	_victory_panel.add_child(v_vbox)

	_victory_label = Label.new()
	_victory_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_victory_label.add_theme_font_size_override("font_size", 8)
	_victory_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	v_vbox.add_child(_victory_label)

	var v_btns := HBoxContainer.new()
	v_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	v_btns.add_theme_constant_override("separation", 6)
	v_vbox.add_child(v_btns)

	var next_btn := _make_util_btn("NEXT BATTLE", Color(0.14, 0.28, 0.20), Color(0.45, 0.88, 0.62))
	next_btn.pressed.connect(_start_new_encounter)
	v_btns.add_child(next_btn)

	var camp_btn := _make_util_btn("RETURN TO CAMP", Color(0.16, 0.22, 0.34), Color(0.50, 0.78, 0.98))
	camp_btn.pressed.connect(func() -> void: _finish_and_exit_battle(_battle_exit_outcome))
	v_btns.add_child(camp_btn)

	# Guaranteed Expedition Catch & Swap Rental Bar (Deep-Core Expeditions)
	_expedition_catch_panel = PanelContainer.new()
	_expedition_catch_panel.name = "ExpeditionCatchSwapPanel"
	_expedition_catch_panel.visible = false
	var ec_sb := StyleBoxFlat.new()
	ec_sb.bg_color = Color(0.051, 0.067, 0.090, 0.96)
	ec_sb.border_color = Color(0.0, 0.898, 1.0)
	ec_sb.set_border_width_all(2)
	ec_sb.set_content_margin_all(8)
	ec_sb.anti_aliasing = false
	_expedition_catch_panel.add_theme_stylebox_override("panel", ec_sb)
	center.add_child(_expedition_catch_panel)

	_expedition_catch_vbox = VBoxContainer.new()
	_expedition_catch_vbox.add_theme_constant_override("separation", 5)
	_expedition_catch_panel.add_child(_expedition_catch_vbox)


func _activate_arena_hazards_from_context() -> void:
	if not is_instance_valid(arena_environment):
		return
	var battlers: Array[ArenaBattler] = [player_battler, enemy_battler]
	var alt: Variant = _battle_context.get("alternating_hazards", PackedStringArray())
	if alt is PackedStringArray and not (alt as PackedStringArray).is_empty():
		arena_environment.trigger_alternating_hazards(alt as PackedStringArray, battlers)
		return
	var preset := str(_battle_context.get("hazard_preset_id", _battle_context.get("arena_hazard_preset", "")))
	if preset.is_empty() and not GameState.active_trial_id.is_empty():
		var t_meta := GameState.get_trial_data(GameState.active_trial_id)
		preset = str(t_meta.get("hazard_preset_id", ""))
	if not preset.is_empty():
		arena_environment.trigger_trial_hazard_preset(preset, battlers)
	else:
		arena_environment.clear_trial_hazards()


func _on_enemy_hp_changed_phase_check(cur_hp: int, max_hp_val: int) -> void:
	if cur_hp <= 0 or max_hp_val <= 0:
		return
	var hp_ratio := float(cur_hp) / float(max_hp_val)

	# Deep-Core Expedition Floor 4 Boss Shield / Primal Overclock Phase (50% HP)
	if not _boss_shield_triggered and bool(_battle_context.get("enables_boss_shield", false)):
		var thresh: float = float(_battle_context.get("boss_shield_hp_threshold", 0.50))
		if hp_ratio <= thresh:
			_boss_shield_triggered = true
			_boss_shield_shockwave_t = 0.0
			var bars: int = maxi(1, int(_battle_context.get("boss_shield_bars", 3)))
			enemy_battler.activate_boss_shield(bars)
			enemy_battler.modify_stat_stage("atk", 1, false)
			enemy_battler.modify_stat_stage("sp_atk", 1, false)
			if is_instance_valid(_enemy_sprite):
				_enemy_sprite.modulate = Color(0.60, 1.32, 1.42, 1.0)
			if AudioManager != null:
				AudioManager.play_sfx("stat_up", 0.0, 0.72)
			_set_log("⚡ %s DEPLOYED PRIMAL OVERCLOCK SHIELD (%d BARS)! Break with Super-Effective or Primal Awakening!" % [enemy_battler.display_name.to_upper(), bars])
			expedition_boss_shield_activated.emit(bars)

	if _boss_phase_shifted:
		return
	if not bool(_battle_context.get("enables_phase_shift", false)):
		return
	if hp_ratio <= 0.50:
		_boss_phase_shifted = true
		enemy_battler.modify_stat_stage("atk", 1, false)
		enemy_battler.modify_stat_stage("sp_atk", 1, false)
		enemy_battler.modify_stat_stage("spd", 1, false)
		if is_instance_valid(_enemy_sprite):
			_enemy_sprite.modulate = Color(0.55, 1.28, 1.35, 1.0)
		BattleSFX.play_cue("evolve", self)
		_set_log("%s shifted into OVERCLOCKED TECH FORM! (+ATK/+SPA/+SPE)" % enemy_battler.display_name)


func _show_expedition_catch_and_swap_bar() -> void:
	if not is_instance_valid(_expedition_catch_panel) or not is_instance_valid(_expedition_catch_vbox):
		return
	for ch in _expedition_catch_vbox.get_children():
		_expedition_catch_vbox.remove_child(ch)
		ch.queue_free()

	var fl: int = int(_battle_context.get("expedition_floor", 1))
	var boss_name: String = enemy_battler.display_name.to_upper()
	var is_final: bool = fl >= ExpeditionManager.TOTAL_FLOORS

	var title := Label.new()
	title.text = "★ EXPEDITION BOSS DEFEATED — 100%% GUARANTEED CATCH!" if not is_final else "★ APEX LAIR CLEARED — 100%% LEGENDARY CATCH!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 7)
	title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.24))
	_expedition_catch_vbox.add_child(title)

	var sub := Label.new()
	sub.text = "Captured %s (100%% HP)! %s" % [boss_name, "Ready for Keep-One Shiny Reveal!" if is_final else "Swap into a Rental Slot or Keep Current Squad?"]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 6)
	sub.add_theme_color_override("font_color", Color(0.76, 0.94, 1.0))
	_expedition_catch_vbox.add_child(sub)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	_expedition_catch_vbox.add_child(row)

	var focus_btns: Array[Control] = []
	if not is_final:
		for si in range(mini(3, GameState.party.size())):
			var slot_name: String = str(GameState.party[si].get("display_name", "SLOT %d" % (si + 1))).left(8).to_upper()
			var b := _make_util_btn("SWAP [%d] %s" % [si + 1, slot_name], Color(0.08, 0.22, 0.28), Color(0.0, 0.90, 1.0))
			var csi := si
			b.pressed.connect(func() -> void: complete_expedition_catch(csi))
			row.add_child(b)
			focus_btns.append(b)

	var keep_btn := _make_util_btn("CLAIM LEGENDARY" if is_final else "KEEP SQUAD", Color(0.24, 0.16, 0.04), Color(1.0, 0.72, 0.18))
	keep_btn.pressed.connect(func() -> void: complete_expedition_catch(-1))
	row.add_child(keep_btn)
	focus_btns.append(keep_btn)

	_expedition_catch_panel.visible = true
	UIFocusHelper.ensure_focus_mode_all(focus_btns)
	UIFocusHelper.wire_horizontal_row(focus_btns, true)
	UIFocusHelper.focus_first_valid(focus_btns, 0)
	_set_log("100%% Expedition Catch ready for %s!" % boss_name)


func complete_expedition_catch(swap_into_slot: int = -1) -> Dictionary:
	var caught: Dictionary = _active_enemy_dict.duplicate(true)
	if caught.is_empty():
		caught = GameState.create_creature(enemy_battler.species_id, enemy_battler.level)
	caught["hp"] = int(caught.get("max_hp", enemy_battler.max_hp))
	caught["status"] = ""
	if swap_into_slot >= 0 and swap_into_slot < GameState.party.size():
		GameState.party[swap_into_slot] = caught.duplicate(true)
		GameState.party_changed.emit()
	if AudioManager != null:
		AudioManager.play_jingle("catch_success")
	if is_instance_valid(_expedition_catch_panel):
		_expedition_catch_panel.visible = false
	_battle_exit_outcome = "catch"
	_battle_exit_resolved = true
	expedition_catch_completed.emit(caught, swap_into_slot)
	return { "ok": true, "caught": caught, "swapped_slot": swap_into_slot }


func _refresh_extinction_catch_ui() -> void:
	var catch_state := GameState.can_use_catch_orb_in_battle(_battle_context)
	var allowed := bool(catch_state.get("allowed", false))
	var reason := str(catch_state.get("reason", ""))
	var notice := str(catch_state.get("notice", ""))

	if is_instance_valid(_catch_btn):
		var mode := str(_battle_context.get("mode", "wild")).strip_edges().to_lower()
		var is_leg := bool(_battle_context.get("is_legendary", false)) or bool(_battle_context.get("is_legendary_encounter", false))
		var show_btn := (mode == "wild" or is_leg) and not GameState.is_simulated_battle(_battle_context)
		_catch_btn.visible = show_btn
		_catch_btn.disabled = not allowed
		_catch_btn.tooltip_text = notice if not notice.is_empty() else "Throw an Amber Catch Orb"

	if is_instance_valid(battle_hud):
		battle_hud.set_extinction_catch_notice(reason == "extinction_zone_used", notice)


func _on_catch_orb_pressed() -> void:
	var can_stun_catch := is_enemy_stunned_for_catch and stun_to_catch_timer > 0.0 and enemy_battler != null
	if enemy_battler == null or (not can_stun_catch and (_battle_over or enemy_battler.hp <= 0)):
		return
	var catch_state := GameState.can_use_catch_orb_in_battle(_battle_context)
	if not bool(catch_state.get("allowed", false)):
		var notice := str(catch_state.get("notice", "Cannot catch this opponent!"))
		_set_log(notice)
		BattleSFX.play_cue("cancel", self)
		return
	is_enemy_stunned_for_catch = false
	stun_to_catch_timer = 0.0
	if is_instance_valid(_catch_btn):
		_catch_btn.text = "CATCH ORB"
		_catch_btn.disabled = true

	var used_orb_id := "amber_orb"
	for orb_candidate in ["amber_orb", "great_orb", "chrono_orb", "ultra_orb", "apex_orb", "dusk_orb"]:
		if int(GameState.bag.get(orb_candidate, 0)) > 0:
			used_orb_id = orb_candidate
			GameState.bag[orb_candidate] = maxi(0, int(GameState.bag[orb_candidate]) - 1)
			if int(GameState.bag[orb_candidate]) == 0:
				GameState.bag.erase(orb_candidate)
			break
	if AudioManager != null:
		AudioManager.play_sfx("orb_throw")

	var caught_mon: Dictionary
	if not _active_enemy_dict.is_empty() and bool(_active_enemy_dict.get("is_fused", false)):
		caught_mon = _active_enemy_dict.duplicate(true)
	else:
		caught_mon = GameState.create_creature(enemy_battler.species_id, enemy_battler.level)
	caught_mon["display_name"] = enemy_battler.display_name.replace("Wild ", "")
	if _battle_context.get("encounter") is Dictionary:
		var enc_src: Dictionary = _battle_context["encounter"] as Dictionary
		if enc_src.get("ivs") is Dictionary and not (enc_src["ivs"] as Dictionary).is_empty():
			caught_mon["ivs"] = (enc_src["ivs"] as Dictionary).duplicate(true)
			GameState._recalculate_member_stats(caught_mon)
		if bool(enc_src.get("is_fused", false)):
			caught_mon["is_fused"] = true
			caught_mon["head_species_id"] = str(enc_src.get("head_species_id", caught_mon.get("head_species_id", "")))
			caught_mon["body_species_id"] = str(enc_src.get("body_species_id", caught_mon.get("body_species_id", "")))
			caught_mon["fusion_variant"] = str(enc_src.get("fusion_variant", "badass"))
			caught_mon["fusion_variant_index"] = int(enc_src.get("fusion_variant_index", 0))
			if enc_src.has("selected_sprite_key"):
				caught_mon["selected_sprite_key"] = str(enc_src["selected_sprite_key"])
			if enc_src.get("types") is Array and not (enc_src["types"] as Array).is_empty():
				caught_mon["types"] = (enc_src["types"] as Array).duplicate()
	caught_mon["hp"] = clampi(enemy_battler.hp, 1, int(caught_mon.get("max_hp", enemy_battler.max_hp)))
	caught_mon["held_item"] = enemy_battler.held_item
	caught_mon["ability"] = enemy_battler.ability
	caught_mon["is_shiny"] = enemy_battler.is_shiny
	caught_mon["origin_zone"] = str(_battle_context.get("extinction_zone_id", GameState.current_zone_id))
	var caught_moves: Array[String] = []
	for mv in enemy_battler.moves:
		if mv != null:
			caught_moves.append(mv.move_id)
	if not caught_moves.is_empty():
		caught_mon["moves"] = caught_moves

	var res := GameState.add_caught_creature(caught_mon, false)
	_battle_over = true
	_battle_exit_outcome = "catch"
	_battle_exit_resolved = true
	AudioManager.set_low_hp_alert(false)
	AudioManager.set_battle_intensity("normal")
	if AudioManager != null:
		var v_jingle := "victory_boss" if _is_major_boss_battle() else ("victory_trainer" if str(_battle_context.get("mode", "wild")) == "trainer" else "victory_wild")
		AudioManager.play_jingle(v_jingle)
	battle_controller._battle_ended = true
	BattleSFX.play_cue("orb_pop", self)
	var dest_txt := "PARTY" if str(res.get("destination", "party")) == "party" else "AMBERBOX"
	var orb_lbl := used_orb_id.replace("_", " ").to_upper()
	var msg := "CAUGHT %s (%s)! Sent to %s!" % [str(caught_mon["display_name"]).to_upper(), orb_lbl, dest_txt]
	_set_log(msg)
	if _victory_label != null:
		_victory_label.text = msg
	if _victory_panel != null:
		_victory_panel.visible = true
	GameState.resolve_battle_exit("catch", _battle_context)


func _inject_bonus_move(b: ArenaBattler, bonus_move_id: String) -> void:
	var key := bonus_move_id.strip_edges().to_lower()
	if b == null or key.is_empty():
		return
	var bonus_mv := MoveDatabase.get_move(key)
	if bonus_mv == null:
		return
	for existing in b.moves:
		if existing != null and existing.move_id == bonus_mv.move_id:
			return
	if b.moves.size() < GameState.MAX_MOVES:
		b.moves.append(bonus_mv)
	else:
		b.moves[b.moves.size() - 1] = bonus_mv


func _launch_preserve_capture_mode(ctx: Dictionary) -> void:
	_battle_over = true
	if is_instance_valid(player_battler):
		player_battler.visible = false
	if is_instance_valid(enemy_battler):
		enemy_battler.visible = false
	if is_instance_valid(battle_hud):
		battle_hud.visible = false
	if is_instance_valid(_tools_layer):
		_tools_layer.visible = false
	if is_instance_valid(preserve_capture_mode):
		preserve_capture_mode.queue_free()
	preserve_capture_mode = PreserveCaptureMode.new()
	preserve_capture_mode.name = "PreserveCaptureMode"
	preserve_capture_mode.setup(ctx)
	add_child(preserve_capture_mode)


func _on_player_hp_changed_audio_check(cur_hp: int, max_hp_val: int) -> void:
	if AudioManager == null:
		return
	var is_low: bool = not _battle_over and cur_hp > 0 and float(cur_hp) / float(maxi(1, max_hp_val)) < 0.25
	AudioManager.set_low_hp_alert(is_low)


func _is_major_boss_battle() -> bool:
	if (
		bool(_battle_context.get("is_apex_trial", false))
		or bool(_battle_context.get("is_syndicate_boss", false))
		or bool(_battle_context.get("is_epoch_councilor", false))
		or bool(_battle_context.get("is_champion_battle", false))
	):
		return true
	var t_name := str(_battle_context.get("trainer_name", "")).to_lower()
	var t_id := str(_battle_context.get("trainer_id", "")).to_lower()
	var combined := t_name + " " + t_id
	for kw in ["warden", "admin", "vespera", "councilor", "champion", "vex", "council_"]:
		if combined.contains(kw):
			return true
	return false


func _resolve_battle_bgm_id() -> String:
	if AudioManager != null:
		return AudioManager.get_scenario_bgm_id(AudioManager.resolve_battle_scenario(_battle_context))
	if bool(_battle_context.get("is_champion_battle", false)):
		return "battle_champion"
	if bool(_battle_context.get("is_legendary", false)) or bool(_battle_context.get("is_legendary_encounter", false)):
		return "battle_legendary"
	if bool(_battle_context.get("is_apex_trial", false)) or bool(_battle_context.get("is_epoch_councilor", false)):
		return "battle_apex_warden"
	if bool(_battle_context.get("is_syndicate_boss", false)):
		return "battle_syndicate"
	if str(_battle_context.get("mode", "wild")) == "trainer":
		return "battle_trainer"
	return "battle_wild"


func _finish_and_exit_battle(outcome: String) -> void:
	if AudioManager != null:
		AudioManager.set_low_hp_alert(false)
		AudioManager.set_battle_intensity("normal")
		if outcome != "blackout":
			AudioManager.resume_overworld_bgm()
	if is_instance_valid(arena_environment):
		arena_environment.clear_trial_hazards()
	if not _battle_exit_resolved:
		_battle_exit_resolved = true
		GameState.resolve_battle_exit(outcome, _battle_context)
	GameState.return_from_battle(outcome, "res://scenes/overworld.tscn")


func _make_util_btn(label_text: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.add_theme_font_size_override("font_size", 6)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.anti_aliasing = false
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92))
	return btn


func _set_log(msg: String) -> void:
	if _log_label != null:
		_log_label.text = msg


func _draw() -> void:
	# 1. BW2 Sky & Weather Gradient (synced from ArenaEnvironment habitat palette)
	var sky_top := arena_environment.sky_top_color if is_instance_valid(arena_environment) else Color(0.14, 0.36, 0.56)
	var sky_hor := arena_environment.sky_horizon_color if is_instance_valid(arena_environment) else Color(0.44, 0.68, 0.66)
	var tint := arena_environment.ground_tint if is_instance_valid(arena_environment) else Color.WHITE
	if GameState.active_weather == GameState.Weather.SUN:
		sky_top = Color(0.48, 0.22, 0.08)
		sky_hor = Color(0.88, 0.56, 0.20)
		tint = Color(1.08, 0.96, 0.84)
	elif GameState.active_weather == GameState.Weather.RAIN:
		sky_top = Color(0.08, 0.16, 0.30)
		sky_hor = Color(0.20, 0.34, 0.48)
		tint = Color(0.82, 0.88, 1.0)
	elif GameState.active_weather == GameState.Weather.SANDSTORM:
		sky_top = Color(0.38, 0.28, 0.14)
		sky_hor = Color(0.68, 0.54, 0.30)
		tint = Color(1.0, 0.92, 0.74)
	elif GameState.active_weather == GameState.Weather.SNOW:
		sky_top = Color(0.18, 0.28, 0.42)
		sky_hor = Color(0.54, 0.74, 0.90)
		tint = Color(0.88, 0.95, 1.0)

	if is_instance_valid(hd2d_stage):
		# HD-2D 3D Battle Arena renders behind the transparent upper viewport!
		# Draw crisp bottom HUD deck, top team orb icons, and 1v1 or 2v2 stacked angled obsidian/amber HP plaques!
		draw_rect(Rect2(0, 164, 384, 76), Color(0.05, 0.07, 0.11, 0.96))
		draw_line(Vector2(0, 164), Vector2(384, 164), Color(0.92, 0.68, 0.20), 1.5)
		var hd_font := ThemeDB.fallback_font
		_draw_team_orb_icons()
		if is_instance_valid(pb_engine) and pb_engine.is_doubles():
			for si in range(mini(2, pb_engine.player_fighters.size())):
				var pf := pb_engine.player_fighters[si]
				if is_instance_valid(pf) and is_instance_valid(pf.battler):
					_draw_compact_doubles_bar(hd_font, pf.battler, pf.hp_trail, 6.0, 15.0 + float(si) * 24.0, true, si == pb_engine.focused_player_slot)
			for si in range(mini(2, pb_engine.enemy_fighters.size())):
				var ef := pb_engine.enemy_fighters[si]
				if is_instance_valid(ef) and is_instance_valid(ef.battler):
					_draw_compact_doubles_bar(hd_font, ef.battler, ef.hp_trail, 240.0, 15.0 + float(si) * 24.0, false, si == pb_engine.targeted_enemy_slot)
		else:
			if player_battler != null:
				_draw_battler_bar(hd_font, player_battler, _player_hp_trail, 6.0, 16.0)
			if enemy_battler != null:
				_draw_battler_bar(hd_font, enemy_battler, _enemy_hp_trail, 240.0, 16.0)
		return

	if _tex_battle_bg != null:
		draw_texture_rect(_tex_battle_bg, Rect2(0, 0, 384, 174), false, tint)
	else:
		draw_rect(Rect2(0, 0, 384, 62), sky_top)
		draw_rect(Rect2(0, 62, 384, 34), sky_hor)

		# 2. Distant BW2 cliff ridge + tiled grass & stone arena floor
		for cx in range(0, 384, 64):
			if _tex_cliff != null:
				draw_texture_rect(_tex_cliff, Rect2(cx, 66, 64, 32), false, tint * Color(0.75, 0.80, 0.78))
			if _tex_grass != null:
				draw_texture_rect(_tex_grass, Rect2(cx, 94, 64, 64), false, tint)
				draw_texture_rect(_tex_grass, Rect2(cx, 158, 64, 64), false, tint * Color(0.85, 0.88, 0.85))
			else:
				draw_rect(Rect2(cx, 94, 64, 128), Color(0.18, 0.40, 0.22))

		# Stone battle arena courtyard tiles
		for sx in range(32, 352, 64):
			if _tex_stone != null:
				draw_texture_rect(_tex_stone, Rect2(sx, 108, 64, 54), false, Color(tint.r, tint.g, tint.b, 0.58))

		# BW2 Fern framing props at arena edges
		if _tex_fern != null:
			draw_texture_rect(_tex_fern, Rect2(-8, 76, 46, 42), false, tint)
			draw_texture_rect(_tex_fern, Rect2(346, 74, 46, 42), false, tint)

	# 3. Classic BW2 Battle Turf Platforms (only when procedural fallback) + Active Auras
	if player_battler != null:
		if _tex_battle_bg == null:
			_draw_battle_platform(player_battler.position + Vector2(0, 26), 44.0, 12.0)
		if player_battler.is_triple_fused and player_battler.hp > 0:
			var tr_r: float = 30.0 + sin(_anim_time * 5.0) * 2.5
			draw_arc(player_battler.position, tr_r, _anim_time * 2.2, _anim_time * 2.2 + PI * 1.6, 30, Color(1.0, 0.84, 0.24, 0.65), 1.6)
			draw_arc(player_battler.position, tr_r + 5.0, -_anim_time * 2.8, -_anim_time * 2.8 + PI * 1.5, 30, Color(0.18, 0.94, 1.0, 0.58), 1.4)
			draw_arc(player_battler.position, tr_r + 10.0, _anim_time * 1.6, _anim_time * 1.6 + PI * 1.2, 28, Color(1.0, 0.92, 0.48, 0.42), 1.1)
		if player_battler.is_primal_awakened and player_battler.hp > 0:
			var aura_r: float = 34.0 + sin(_anim_time * 7.0) * 3.0
			draw_arc(player_battler.position, aura_r, 0.0, TAU, 32, Color(1.0, 0.72, 0.16, 0.72), 2.0)
			draw_arc(player_battler.position, aura_r + 5.0, _anim_time * 3.2, _anim_time * 3.2 + PI * 1.4, 28, Color(0.20, 0.94, 1.0, 0.65), 1.5)
	if _primal_shockwave_t >= 0.0 and player_battler != null:
		var prog: float = clampf(_primal_shockwave_t / 0.60, 0.0, 1.0)
		var r1: float = lerpf(16.0, 220.0, prog)
		var r2: float = lerpf(8.0, 160.0, prog)
		var a: float = (1.0 - prog)
		draw_circle(player_battler.position, r1 * 0.45, Color(1.0, 0.78, 0.24, a * 0.24))
		draw_arc(player_battler.position, r1, 0.0, TAU, 44, Color(1.0, 0.74, 0.18, a * 0.92), 3.0)
		draw_arc(player_battler.position, r2, 0.0, TAU, 36, Color(0.20, 0.96, 1.0, a * 0.85), 2.0)
	if _swap_conduit_t >= 0.0 and player_battler != null:
		var sp: float = clampf(_swap_conduit_t / 0.40, 0.0, 1.0)
		var sa: float = (1.0 - sp)
		var bw: float = lerpf(32.0, 6.0, sp)
		var bx: float = player_battler.position.x - bw * 0.5
		draw_rect(Rect2(bx, 0.0, bw, player_battler.position.y + 26.0), Color(0.24, 0.96, 1.0, sa * 0.42))
		draw_arc(player_battler.position, lerpf(12.0, 44.0, sp), 0.0, TAU, 28, Color(0.32, 0.98, 1.0, sa * 0.88), 2.0)
	if enemy_battler != null:
		if _tex_battle_bg == null:
			_draw_battle_platform(enemy_battler.position + Vector2(0, 24), 40.0, 11.0)
		if _boss_shield_shockwave_t >= 0.0:
			var bp: float = clampf(_boss_shield_shockwave_t / 0.65, 0.0, 1.0)
			var ba: float = 1.0 - bp
			draw_arc(enemy_battler.position, lerpf(14.0, 195.0, bp), 0.0, TAU, 40, Color(0.0, 0.92, 1.0, ba * 0.90), 3.0)
			draw_arc(enemy_battler.position, lerpf(8.0, 140.0, bp), 0.0, TAU, 32, Color(1.0, 0.72, 0.18, ba * 0.85), 2.0)
		if enemy_battler.boss_shield_active and enemy_battler.hp > 0:
			draw_arc(enemy_battler.position, 32.0 + sin(_anim_time * 6.0) * 2.5, 0.0, TAU, 28, Color(0.0, 0.90, 1.0, 0.82), 2.0)
		if enemy_battler.is_unstable_chimera and enemy_battler.hp > 0:
			# Pulsing amber/red destabilization aura for Director Vespera's Act 3 Tri-Core Chimera
			var destab_p := 0.5 + 0.5 * sin(_anim_time * 9.0)
			var c_r: float = 30.0 + sin(_anim_time * 7.5) * 3.5
			draw_circle(enemy_battler.position, c_r * 0.72, Color(1.0, 0.22, 0.16, 0.14 + 0.10 * destab_p))
			draw_arc(enemy_battler.position, c_r, 0.0, TAU, 32, Color(1.0, 0.24, 0.20, 0.82), 2.2)
			draw_arc(enemy_battler.position, c_r + 6.0, _anim_time * 4.0, _anim_time * 4.0 + PI * 1.45, 28, Color(1.0, 0.70, 0.16, 0.78), 1.6)
			draw_arc(enemy_battler.position, c_r + 11.0, -_anim_time * 3.4, -_anim_time * 3.4 + PI * 1.25, 24, Color(1.0, 0.36, 0.22, 0.55), 1.2)
		elif enemy_battler.is_triple_fused and enemy_battler.hp > 0:
			var et_r: float = 29.0 + sin(_anim_time * 5.0) * 2.5
			draw_arc(enemy_battler.position, et_r, _anim_time * 2.0, _anim_time * 2.0 + PI * 1.5, 28, Color(1.0, 0.84, 0.24, 0.65), 1.6)
			draw_arc(enemy_battler.position, et_r + 5.0, -_anim_time * 2.5, -_anim_time * 2.5 + PI * 1.5, 28, Color(0.18, 0.94, 1.0, 0.58), 1.4)
		if enemy_battler.is_shiny and enemy_battler.hp > 0:
			for si in range(4):
				var ang := _anim_time * 3.0 + float(si) * (TAU * 0.25)
				var sp := enemy_battler.position + Vector2(cos(ang) * 32.0, sin(ang) * 18.0)
				draw_circle(sp, 2.2, Color(1.0, 0.90, 0.30))

	# Bottom HUD deck separator (crisp non-overlapping 76px deck for Actions + Primal + 4 Moves)
	draw_rect(Rect2(0, 164, 384, 76), Color(0.05, 0.07, 0.11, 0.96))
	draw_line(Vector2(0, 164), Vector2(384, 164), Color(0.92, 0.68, 0.20), 1.5)

	# 4. Top BW2 Beveled Status Plaques (elevated cleanly for ample sprite headroom)
	var font := ThemeDB.fallback_font
	if player_battler != null:
		_draw_battler_bar(font, player_battler, _player_hp_trail, 6.0, 16.0)
	if enemy_battler != null:
		_draw_battler_bar(font, enemy_battler, _enemy_hp_trail, 240.0, 16.0)


func _draw_battle_platform(center: Vector2, rx: float, ry: float) -> void:
	var pts := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in range(24):
		var a := float(i) * TAU / 24.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		inner.append(center + Vector2(cos(a) * (rx * 0.84), sin(a) * (ry * 0.78)))
	draw_colored_polygon(pts, Color(0.14, 0.24, 0.16, 0.78))
	draw_colored_polygon(inner, Color(0.28, 0.46, 0.26, 0.72))
	draw_polyline(pts, Color(0.88, 0.78, 0.44, 0.55), 1.0, true)


func _draw_battler_bar(font: Font, b: ArenaBattler, trail_hp: float, x: float, y: float) -> void:
	# Bold Angled Gen 5 Pokémon BW2 Obsidian & Amber HUD Plaque (chamfered parallelogram!)
	var is_player := (b == player_battler)
	var w: float = 142.0
	var h: float = 37.0 if is_player else 34.0
	var slant: float = 9.0
	var accent_col := Color(0.14, 0.92, 1.0) if is_player else Color(1.0, 0.42, 0.22)
	var border_col := Color(1.0, 0.78, 0.22) if is_player else Color(0.96, 0.56, 0.20)

	# Outer chamfered polygon (player leans right-upward, enemy leans left-upward like BW2!)
	var bg_pts: PackedVector2Array
	var accent_pts: PackedVector2Array
	if is_player:
		bg_pts = PackedVector2Array([
			Vector2(x, y),
			Vector2(x + w, y),
			Vector2(x + w - slant, y + h),
			Vector2(x, y + h),
		])
		accent_pts = PackedVector2Array([
			Vector2(x, y),
			Vector2(x + 5.0, y),
			Vector2(x + 5.0, y + h),
			Vector2(x, y + h),
		])
	else:
		bg_pts = PackedVector2Array([
			Vector2(x + slant, y),
			Vector2(x + w, y),
			Vector2(x + w, y + h),
			Vector2(x, y + h),
		])
		accent_pts = PackedVector2Array([
			Vector2(x + w - 5.0, y),
			Vector2(x + w, y),
			Vector2(x + w, y + h),
			Vector2(x + w - 5.0, y + h),
		])

	# Crisp drop shadow + obsidian storm-glass body + glossy upper bevel strip + glowing border
	var sh_pts := PackedVector2Array()
	for pt in bg_pts:
		sh_pts.append(pt + Vector2(2.0, 2.0))
	draw_colored_polygon(sh_pts, Color(0.01, 0.02, 0.05, 0.62))
	draw_colored_polygon(bg_pts, Color(0.06, 0.08, 0.14, 0.95))
	draw_colored_polygon(accent_pts, Color(1.0, 0.84, 0.26) if b.is_shiny else accent_col)

	var outline_pts := bg_pts.duplicate()
	outline_pts.append(bg_pts[0])
	draw_polyline(outline_pts, border_col, 1.6, false)

	var lx := x + (8.0 if is_player else 12.0)
	var title := "%s%s" % ["★" if b.is_shiny else "", b.display_name.to_upper()]
	draw_string(font, Vector2(lx, y + 10.0), title, HORIZONTAL_ALIGNMENT_LEFT, 82, 8, Color(1.0, 0.94, 0.56) if b.is_shiny else Color(0.99, 0.97, 0.90))
	draw_string(font, Vector2(lx + 78.0, y + 10.0), "Lv.%d" % b.level, HORIZONTAL_ALIGNMENT_RIGHT, 42, 8, Color(1.0, 0.82, 0.30))

	# Bold Gen 5 HP Bar with "HP" amber badge, white frame, lag trail & green->yellow->red fill
	var max_v := maxf(1.0, float(b.max_hp))
	var ratio := clampf(float(b.hp) / max_v, 0.0, 1.0)
	var trail_r := clampf(trail_hp / max_v, 0.0, 1.0)
	var hp_col := Color(0.18, 0.88, 0.40) if ratio > 0.5 else (Color(0.98, 0.76, 0.14) if ratio > 0.22 else Color(0.96, 0.24, 0.24))
	draw_rect(Rect2(lx, y + 13.0, 16.0, 7.0), Color(0.96, 0.68, 0.16))
	draw_string(font, Vector2(lx + 2.0, y + 19.0), "HP", HORIZONTAL_ALIGNMENT_LEFT, 14, 6, Color(0.06, 0.08, 0.12))
	var bar_x := lx + 17.0
	var bar_w := 103.0
	draw_rect(Rect2(bar_x, y + 13.0, bar_w, 7.0), Color(0.12, 0.14, 0.20))
	draw_rect(Rect2(bar_x, y + 13.0, bar_w * trail_r, 7.0), Color(0.98, 0.94, 0.84))
	draw_rect(Rect2(bar_x, y + 13.0, bar_w * ratio, 7.0), Color(1.0, 0.30, 0.20) if b.is_unstable_chimera else hp_col)
	draw_rect(Rect2(bar_x, y + 13.0, bar_w * ratio, 2.0), Color(1.0, 1.0, 1.0, 0.30))
	draw_rect(Rect2(bar_x - 0.5, y + 12.5, bar_w + 1.0, 8.0), Color(0.86, 0.90, 0.96, 0.85), false, 1.0)

	# Multi-segment HP Bar dividers for Tri-Core Chimera & multi-phase bosses
	if b.boss_hp_segments > 1:
		for seg_i in range(1, b.boss_hp_segments):
			var notch_x: float = bar_x + (bar_w * float(seg_i) / float(b.boss_hp_segments))
			draw_line(Vector2(notch_x, y + 12.5), Vector2(notch_x, y + 20.5), Color(0.05, 0.05, 0.09, 0.96), 1.5)
	# Multi-segment Boss Shield bar overlay (Expedition Floor 4 Primal Overclock)
	if b.boss_shield_active and b.boss_shield_max_bars > 0:
		var seg_count: int = b.boss_shield_max_bars
		var seg_gap: float = 3.0
		var seg_w: float = (bar_w - seg_gap * float(seg_count - 1)) / float(seg_count)
		for si in range(seg_count):
			var sx: float = bar_x + float(si) * (seg_w + seg_gap)
			var filled := si < b.boss_shield_bars
			draw_rect(Rect2(sx, y + 21.0, seg_w, 3.0), Color(0.0, 0.92, 1.0, 0.95) if filled else Color(0.18, 0.22, 0.28, 0.7))
			draw_rect(Rect2(sx, y + 21.0, seg_w, 3.0), Color(1.0, 0.78, 0.22, 0.85), false, 0.8)

	var meta := "%d / %d" % [b.hp, b.max_hp]
	var st_str := ArenaBattler.status_to_string(b.status)
	if not st_str.is_empty():
		meta += " [%s]" % st_str.to_upper()
	if not b.held_item.is_empty():
		meta += " (%s)" % b.held_item.replace("_", " ").to_upper()
	draw_string(font, Vector2(lx, y + 29.5), meta, HORIZONTAL_ALIGNMENT_LEFT, 120, 7, Color(0.84, 0.92, 1.0))

	# Crisp Gen 5 Cyan EXP Bar along the bottom edge of the Player HUD Plate!
	if is_player:
		var exp_ratio := 0.35
		if GameState != null and not GameState.party.is_empty():
			var lead_d: Dictionary = GameState.party[clampi(_active_party_idx, 0, GameState.party.size() - 1)]
			var cur_exp := float(lead_d.get("exp", 0))
			var lv := maxi(1, int(lead_d.get("level", b.level)))
			var base_e := float(lv * lv * lv)
			var next_e := float((lv + 1) * (lv + 1) * (lv + 1))
			exp_ratio = clampf((cur_exp - base_e) / maxf(1.0, next_e - base_e), 0.06, 1.0)
		draw_rect(Rect2(lx, y + 32.5, 120.0, 2.5), Color(0.10, 0.14, 0.22))
		draw_rect(Rect2(lx, y + 32.5, 120.0 * exp_ratio, 2.5), Color(0.16, 0.90, 1.0))


func _draw_team_orb_icons() -> void:
	# Top-left Player Team Amber-Orb icons (alive = glowing cyan/amber, KO = dark crimson)
	var px: float = 10.0
	var py: float = 8.0
	var p_cnt: int = mini(6, GameState.party.size())
	for i in range(p_cnt):
		var m: Dictionary = GameState.party[i]
		var alive: bool = int(m.get("hp", 0)) > 0 and not bool(m.get("is_egg", false))
		var col := Color(0.18, 0.94, 1.0) if alive else Color(0.32, 0.14, 0.16)
		draw_circle(Vector2(px + float(i) * 9.0, py), 3.3, Color(0.05, 0.07, 0.11))
		draw_circle(Vector2(px + float(i) * 9.0, py), 2.4, col)
		if alive:
			draw_circle(Vector2(px + float(i) * 9.0 - 0.6, py - 0.6), 0.8, Color(0.95, 1.0, 1.0))

	# Enemy Team Orb icons right next to the countdown clock (x=200..232)
	var total_e: int = maxi(1, _trainer_roster.size())
	var alive_e: int = 0
	if is_instance_valid(pb_engine):
		for ef in pb_engine.enemy_fighters:
			if is_instance_valid(ef) and ef.is_alive():
				alive_e += 1
	alive_e += maxi(0, battle_controller.enemy_roster_remaining)
	var ex: float = 196.0
	for j in range(mini(6, total_e)):
		var e_alive := j < alive_e
		var ecol := Color(1.0, 0.54, 0.18) if e_alive else Color(0.28, 0.12, 0.14)
		draw_circle(Vector2(ex + float(j) * 8.5, py), 3.1, Color(0.05, 0.07, 0.11))
		draw_circle(Vector2(ex + float(j) * 8.5, py), 2.2, ecol)


func _draw_compact_doubles_bar(font: Font, b: ArenaBattler, trail_hp: float, x: float, y: float, is_player_side: bool, is_highlighted: bool) -> void:
	# Compact 22px stacked angled obsidian/amber HP plaque for 2v2 Doubles!
	var w: float = 138.0
	var h: float = 22.0
	var slant: float = 7.0
	var accent_col: Color
	var border_col: Color
	if is_player_side:
		accent_col = Color(1.0, 0.80, 0.18) if is_highlighted else Color(0.18, 0.72, 0.86)
		border_col = Color(1.0, 0.84, 0.24) if is_highlighted else Color(0.32, 0.44, 0.56)
	else:
		accent_col = Color(1.0, 0.30, 0.24) if is_highlighted else Color(0.76, 0.42, 0.20)
		border_col = Color(1.0, 0.36, 0.28) if is_highlighted else Color(0.46, 0.34, 0.28)

	var bg_pts: PackedVector2Array
	if is_player_side:
		bg_pts = PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w - slant, y + h), Vector2(x, y + h)])
	else:
		bg_pts = PackedVector2Array([Vector2(x + slant, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)])

	var is_ko := (b.hp <= 0 or b.state == ArenaBattler.State.FAINT)
	var body_col := Color(0.08, 0.05, 0.07, 0.82) if is_ko else (Color(0.08, 0.11, 0.18, 0.96) if is_highlighted else Color(0.05, 0.07, 0.12, 0.90))
	draw_colored_polygon(bg_pts, body_col)
	var strip_x := x if is_player_side else (x + w - 4.0)
	draw_rect(Rect2(strip_x, y, 4.0, h), accent_col)
	var outline_pts := bg_pts.duplicate()
	outline_pts.append(bg_pts[0])
	draw_polyline(outline_pts, border_col, 1.8 if is_highlighted else 1.0, false)

	var lx := x + (7.0 if is_player_side else 10.0)
	var tag := ("▶ " if is_highlighted else "[Q] ") if is_player_side else ("◎ " if is_highlighted else "[E] ")
	var name_txt := "%s%s" % [tag, b.display_name.left(10).to_upper()]
	draw_string(font, Vector2(lx, y + 9.0), name_txt, HORIZONTAL_ALIGNMENT_LEFT, 86, 7, Color(1.0, 0.94, 0.62) if is_highlighted else Color(0.86, 0.92, 0.98))
	draw_string(font, Vector2(lx + 78.0, y + 9.0), "Lv.%d" % b.level, HORIZONTAL_ALIGNMENT_RIGHT, 40, 7, Color(1.0, 0.82, 0.30))

	var max_v := maxf(1.0, float(b.max_hp))
	var ratio := clampf(float(b.hp) / max_v, 0.0, 1.0)
	var trail_r := clampf(trail_hp / max_v, 0.0, 1.0)
	var hp_col := Color(0.18, 0.88, 0.40) if ratio > 0.5 else (Color(0.98, 0.76, 0.14) if ratio > 0.22 else Color(0.96, 0.24, 0.24))
	var bar_w := 84.0
	draw_rect(Rect2(lx, y + 12.0, bar_w, 6.0), Color(0.12, 0.14, 0.20))
	draw_rect(Rect2(lx, y + 12.0, bar_w * trail_r, 6.0), Color(0.98, 0.94, 0.84))
	draw_rect(Rect2(lx, y + 12.0, bar_w * ratio, 6.0), hp_col)
	draw_rect(Rect2(lx - 0.5, y + 11.5, bar_w + 1.0, 7.0), Color(0.84, 0.88, 0.95, 0.80), false, 0.8)
	draw_string(font, Vector2(lx + bar_w + 3.0, y + 17.5), "%d/%d" % [b.hp, b.max_hp], HORIZONTAL_ALIGNMENT_LEFT, 36, 6, Color(0.86, 0.92, 1.0))


func _hud_type_color(type_name: String) -> Color:
	match type_name.strip_edges().to_lower():
		"fire": return Color(0.92, 0.34, 0.16)
		"water": return Color(0.18, 0.58, 0.94)
		"grass": return Color(0.22, 0.72, 0.30)
		"electric": return Color(0.90, 0.72, 0.12)
		"rock": return Color(0.64, 0.52, 0.30)
		"ground": return Color(0.76, 0.58, 0.28)
		"dragon": return Color(0.44, 0.28, 0.88)
		"steel": return Color(0.48, 0.56, 0.66)
		"dark": return Color(0.28, 0.24, 0.34)
		"ice": return Color(0.26, 0.78, 0.88)
		"flying": return Color(0.46, 0.62, 0.90)
		"fighting": return Color(0.78, 0.24, 0.22)
		"poison": return Color(0.62, 0.26, 0.74)
		"psychic": return Color(0.90, 0.32, 0.56)
		_: return Color(0.44, 0.48, 0.56)
