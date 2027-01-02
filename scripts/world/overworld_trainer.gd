class_name OverworldTrainer
extends CharacterBody2D

## Overworld Trainer with RayCast2D sight-line detection, '!' alert callout,
## walk-up challenge sequence, persistent defeat tracking in GameState.defeated_trainers,
## optional rematch support, and Apex Trial integration.

signal sight_triggered(player: OverworldPlayer)
signal challenge_started(trainer_id: String, battle_context: Dictionary)
signal dialogue_requested(speaker_name: String, lines: Array[String])

@export var trainer_id: String = ""
@export var display_name: String = "Scout"
@export var sight_range_px: float = 128.0
@export var sight_corridor_half_width_px: float = 20.0
@export var close_spot_radius_px: float = 28.0
@export var facing_dir: Vector2 = Vector2.DOWN
@export var walk_speed: float = 72.0
@export var stop_distance_px: float = 28.0
@export var party_roster: Array[Dictionary] = []
@export var prize_money: int = 400
@export var can_rematch: bool = false
@export var is_apex_trial: bool = false
@export var apex_trial_id: String = ""
var gym_trial_id: String = ""
@export var is_doubles_battle: bool = false
@export var trainer_archetype: String = ""
@export var intro_lines: Array[String] = ["Our eyes met! Let's battle!"]
@export var in_battle_defeat_line: String = ""
@export var defeated_lines: Array[String] = ["That was a great battle!"]
@export var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true
@export var callout_font: Font
@export_group("Pokémon Trainer Movement")
@export_enum("auto", "stationary", "look_around", "patrol") var movement_mode: String = "auto"
@export var patrol_distance_px: float = 26.0
@export var patrol_speed_px: float = 28.0
@export var look_interval_min: float = 2.0
@export var look_interval_max: float = 3.6

const MAJOR_TRAINER_SUBSTRINGS: Array = [
	"warden", "champion", "councilor", "aurelius", "vespera",
	"cynthia", "superboss", "syndicate_exec",
]
const MAJOR_TRAINER_TOKENS: Array = [
	"rival", "vex", "sera", "korr", "kael", "boss", "red", "blue",
	"steven", "lance", "volo", "alder", "ash",
]

var _sight_ray: RayCast2D = null
var _char_sprite: BW2CharacterSprite = null
var _is_challenging: bool = false
var is_walking_up: bool = false
var is_patrolling: bool = false
var is_walking: bool = false
var current_facing: Vector2 = Vector2.DOWN
var beacon_rematch_active: bool = false
var _beacon_trials_scale: int = 0
var _beacon_cue: _BeaconRematchCue2D = null

var _resolved_move_mode: String = "stationary"
var _home_pos: Vector2 = Vector2.ZERO
var _patrol_axis: Vector2 = Vector2.RIGHT
var _patrol_dir_sign: float = 1.0
var _move_pause_timer: float = 1.2
var _move_rng := RandomNumberGenerator.new()
var _look_dirs: Array[Vector2] = []
var _look_idx: int = 0
var _owner_zone: OverworldZone2D = null
var _active_dlg_layer: CanvasLayer = null
var _active_challenge_player: OverworldPlayer = null


func _exit_tree() -> void:
	if is_instance_valid(_active_dlg_layer):
		if MesozoicUIStyle != null:
			MesozoicUIStyle.unregister_active_dialogue(_active_dlg_layer)
		_active_dlg_layer.queue_free()
		_active_dlg_layer = null
	if is_instance_valid(_active_challenge_player):
		_active_challenge_player.set_movement_locked(false)
		_active_challenge_player = null
	_is_challenging = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Layer 3 (bit 4): Trainers collide with player & respect world/building layers
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("overworld_trainers"):
		add_to_group("overworld_trainers")
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var shape := RectangleShape2D.new()
		shape.size = Vector2(14.0, 12.0)
		col.shape = shape
		add_child(col)
	if get_node_or_null("Sprite2D") == null:
		_char_sprite = BW2CharacterSprite.new()
		_char_sprite.name = "TrainerCharacterSprite"
		_char_sprite.target_height_px = 28.0
		add_child(_char_sprite)
		_char_sprite.set_character_role(get_resolved_archetype_id())
		_char_sprite.set_facing_dir(facing_dir)
	_ensure_sight_ray()
	_init_pokemon_movement_behavior()
	queue_redraw()


static func _extract_alnum_tokens(raw_text: String) -> PackedStringArray:
	var tokens := PackedStringArray()
	var buf := ""
	var low := raw_text.to_lower()
	for i in range(low.length()):
		var ch := low.unicode_at(i)
		var is_alnum := (ch >= 97 and ch <= 122) or (ch >= 48 and ch <= 57)
		if is_alnum:
			buf += char(ch)
		elif not buf.is_empty():
			tokens.append(buf)
			buf = ""
	if not buf.is_empty():
		tokens.append(buf)
	return tokens


func is_major_trainer() -> bool:
	if is_apex_trial or not apex_trial_id.strip_edges().is_empty():
		return true
	var low := ("%s %s %s" % [trainer_id, display_name, name]).to_lower()
	for kw in MAJOR_TRAINER_SUBSTRINGS:
		if low.contains(kw):
			return true
	var toks := _extract_alnum_tokens(low)
	for kw in MAJOR_TRAINER_TOKENS:
		if toks.has(kw):
			return true
	return false


func _find_owner_zone() -> OverworldZone2D:
	var cur := get_parent()
	while cur != null:
		if cur is OverworldZone2D:
			return cur as OverworldZone2D
		cur = cur.get_parent()
	return null


func _is_inside_building_interior() -> bool:
	var cur := get_parent()
	while cur != null:
		if cur is BuildingInterior:
			return true
		cur = cur.get_parent()
	return false


func _init_pokemon_movement_behavior() -> void:
	_home_pos = position
	current_facing = _cardinal_dir(facing_dir)
	facing_dir = current_facing
	_owner_zone = _find_owner_zone()
	_move_rng.seed = absi((trainer_id + display_name + name + str(int(position.x))).hash()) + 7919

	if is_major_trainer():
		_resolved_move_mode = "stationary"
		return

	var req := movement_mode.strip_edges().to_lower()
	var in_interior := _is_inside_building_interior() or trainer_id.strip_edges().to_lower().begins_with("gym")
	if req == "auto":
		if in_interior:
			# Inside Gyms: mix classic Pokémon Gym spinners & short safe vertical-aisle patrollers!
			if position.x > 0.0:
				_resolved_move_mode = "patrol"
				patrol_distance_px = minf(patrol_distance_px, 20.0)
				_patrol_axis = Vector2.DOWN
			else:
				_resolved_move_mode = "look_around"
		else:
			# Route Trainers: ~45% pace a short lane back-and-forth, ~55% rotate look-around!
			_resolved_move_mode = "patrol" if (_move_rng.randi() % 100) < 45 else "look_around"
			# Patrol perpendicular to initial sightline so they sweep across a classic Pokémon road lane
			if absf(current_facing.x) > 0.5:
				_patrol_axis = Vector2.DOWN
			else:
				_patrol_axis = Vector2.RIGHT
	else:
		_resolved_move_mode = req
		_patrol_axis = Vector2.DOWN if absf(current_facing.x) > 0.5 else Vector2.RIGHT

	# Build classic cardinal look sequence anchored on base facing direction
	var base_d := current_facing
	var left_d := Vector2(base_d.y, -base_d.x)
	var right_d := Vector2(-base_d.y, base_d.x)
	if in_interior:
		_look_dirs = [base_d, Vector2.DOWN, base_d, Vector2.UP]
	elif (_move_rng.randi() % 2) == 0:
		_look_dirs = [base_d, left_d, -base_d, right_d]
	else:
		_look_dirs = [base_d, left_d, base_d, right_d]
	_move_pause_timer = _move_rng.randf_range(0.9, look_interval_max)


static func _cardinal_dir(v: Vector2) -> Vector2:
	if v.length_squared() < 0.001:
		return Vector2.DOWN
	if absf(v.x) >= absf(v.y):
		return Vector2.RIGHT if v.x >= 0.0 else Vector2.LEFT
	return Vector2.DOWN if v.y >= 0.0 else Vector2.UP


func _apply_facing(dir: Vector2) -> void:
	var c := _cardinal_dir(dir)
	facing_dir = c
	current_facing = c
	if is_instance_valid(_char_sprite):
		_char_sprite.set_facing_dir(c)
	_update_sight_ray()


func _tick_pokemon_idle_movement(delta: float, player: OverworldPlayer) -> void:
	if _resolved_move_mode == "stationary" or _is_challenging or not visible:
		is_patrolling = false
		is_walking = is_walking_up
		return

	var ui_paused: bool = (
		(GameState != null and GameState.is_pause_menu_open)
		or (MesozoicUIStyle != null and MesozoicUIStyle.is_any_dialogue_open())
		or (is_instance_valid(player) and player.movement_locked)
	)
	if ui_paused:
		is_patrolling = false
		is_walking = is_walking_up
		if is_instance_valid(_char_sprite):
			_char_sprite.update_locomotion(current_facing, is_walking, false, delta)
		return

	# Yield politely if player is standing right beside the trainer
	var player_close := is_instance_valid(player) and global_position.distance_to(player.global_position) <= 34.0
	if player_close:
		is_patrolling = false
		is_walking = is_walking_up
		if is_defeated():
			_apply_facing(player.global_position - global_position)
		if is_instance_valid(_char_sprite):
			_char_sprite.update_locomotion(current_facing, false, false, delta)
		return

	if _resolved_move_mode == "look_around":
		is_patrolling = false
		is_walking = is_walking_up
		_move_pause_timer -= delta
		if _move_pause_timer <= 0.0 and not _look_dirs.is_empty():
			_look_idx = (_look_idx + 1) % _look_dirs.size()
			_apply_facing(_look_dirs[_look_idx])
			_move_pause_timer = _move_rng.randf_range(look_interval_min, look_interval_max)
		if is_instance_valid(_char_sprite):
			_char_sprite.update_locomotion(current_facing, false, false, delta)
		return

	if _resolved_move_mode == "patrol":
		if _move_pause_timer > 0.0:
			_move_pause_timer -= delta
			is_patrolling = false
			is_walking = is_walking_up
			if is_instance_valid(_char_sprite):
				_char_sprite.update_locomotion(current_facing, false, false, delta)
			return

		var target := _home_pos + _patrol_axis * (_patrol_dir_sign * patrol_distance_px)
		var diff := target - position
		var dist := diff.length()
		if dist <= 2.5:
			position = target
			_patrol_dir_sign = -_patrol_dir_sign
			is_patrolling = false
			is_walking = is_walking_up
			# Pause at endpoint and look across the lane like classic Pokémon patrolling trainers!
			var scan_dir := Vector2(-_patrol_axis.y, _patrol_axis.x)
			if _is_inside_building_interior():
				scan_dir = Vector2.LEFT if position.x > 0.0 else Vector2.RIGHT
			_apply_facing(scan_dir)
			_move_pause_timer = _move_rng.randf_range(1.4, 2.8)
			if is_instance_valid(_char_sprite):
				_char_sprite.update_locomotion(current_facing, false, false, delta)
			return

		var step_dir := diff / maxf(0.001, dist)
		var step_vec := step_dir * minf(dist, patrol_speed_px * delta)
		var next_pos := position + step_vec

		# Bulletproof collision & terrain check — never clips walls, benches, pedestals, water, or player!
		var blocked := test_move(global_transform, step_vec)
		if not blocked and is_instance_valid(_owner_zone):
			blocked = _owner_zone.is_point_blocked_for_creature_spawn(next_pos, self, 4.0)
		if blocked:
			_patrol_dir_sign = -_patrol_dir_sign
			is_patrolling = false
			is_walking = is_walking_up
			_move_pause_timer = _move_rng.randf_range(1.0, 2.0)
			if is_instance_valid(_char_sprite):
				_char_sprite.update_locomotion(current_facing, false, false, delta)
			return

		position = next_pos
		is_patrolling = true
		is_walking = true
		_apply_facing(step_dir)
		if is_instance_valid(_char_sprite):
			_char_sprite.update_locomotion(current_facing, true, false, delta)


func _draw() -> void:
	# Crisp Gen 5 character sprite is rendered by BW2CharacterSprite; fallback only if sheet missing
	if get_node_or_null("Sprite2D") != null or (is_instance_valid(_char_sprite) and _char_sprite.has_valid_sheet()):
		return
	var defeated := is_defeated()
	var coat := Color(0.42, 0.46, 0.54) if defeated else Color(0.78, 0.24, 0.28)
	var trim := Color(0.62, 0.68, 0.76) if defeated else Color(1.0, 0.72, 0.22)
	draw_circle(Vector2(0.0, 5.0), 6.0, Color(0.0, 0.0, 0.0, 0.34))
	draw_rect(Rect2(-5.0, -9.0, 10.0, 12.0), coat, true)
	draw_rect(Rect2(-5.0, -4.0, 10.0, 2.0), trim, true)
	draw_rect(Rect2(-4.0, -16.0, 8.0, 7.0), Color(0.95, 0.80, 0.66), true)
	draw_rect(Rect2(-5.0, -18.0, 10.0, 3.0), trim, true)
	if not defeated:
		draw_circle(Vector2(0.0, -22.0), 2.0, Color(1.0, 0.82, 0.22, 0.85))


func _ensure_sight_ray() -> void:
	if is_instance_valid(_sight_ray):
		_update_sight_ray()
		return
	_sight_ray = RayCast2D.new()
	_sight_ray.name = "SightRay"
	_sight_ray.enabled = true
	_sight_ray.collide_with_bodies = true
	_sight_ray.collide_with_areas = false
	_sight_ray.collision_mask = 1 | 2 | 4
	add_child(_sight_ray)
	_update_sight_ray()


func _effective_sight_range_px() -> float:
	if sight_range_px <= 0.0:
		return 0.0
	if trainer_id.begins_with("trainer_r1_") or trainer_id.begins_with("gym"):
		return sight_range_px
	return maxf(sight_range_px, 112.0)


func _update_sight_ray() -> void:
	if not is_instance_valid(_sight_ray):
		return
	var dir := facing_dir.normalized() if facing_dir.length_squared() > 0.01 else Vector2.DOWN
	_sight_ray.target_position = dir * maxf(8.0, _effective_sight_range_px())


func _find_overworld_player() -> OverworldPlayer:
	if not is_inside_tree() or get_tree() == null:
		return null
	for p in get_tree().get_nodes_in_group("player"):
		if p is OverworldPlayer and is_instance_valid(p):
			return p as OverworldPlayer
	return null


func _has_clear_line_of_sight(target_pos: Vector2, player: OverworldPlayer) -> bool:
	var w2d := get_world_2d()
	if w2d == null:
		return true
	var dss := w2d.direct_space_state
	if dss == null:
		return true
	var query := PhysicsRayQueryParameters2D.create(global_position, target_pos, 1 | 2)
	var excl: Array[RID] = [get_rid()]
	if is_instance_valid(player):
		excl.append(player.get_rid())
	query.exclude = excl
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var hit := dss.intersect_ray(query)
	return hit.is_empty()


func _waiting_for_rescue() -> bool:
	return trainer_id.begins_with("trainer_r1_") and not GameState.get_flag(StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE, false) and GameState.get_cleared_trials_count() == 0


func can_spot_player(player: OverworldPlayer) -> bool:
	if _waiting_for_rescue() or not is_instance_valid(player) or player.movement_locked or not visible:
		return false
	if GameState != null and GameState.is_pause_menu_open:
		return false
	if MesozoicUIStyle.is_any_dialogue_open() or MesozoicUIStyle.get_active_modal_count() > 0:
		return false
	var eff_range := _effective_sight_range_px()
	if eff_range <= 0.0:
		return false
	var to_player := player.global_position - global_position
	var dist := to_player.length()
	if dist <= 1.0:
		return true
	var dir := facing_dir.normalized() if facing_dir.length_squared() > 0.01 else Vector2.DOWN
	var forward_dist := to_player.dot(dir)
	var lateral_dist := absf(to_player.x * (-dir.y) + to_player.y * dir.x)

	# 1. Authentic Pokémon sight-line corridor across the road lane (not a 1px hairline!)
	var in_corridor := (forward_dist >= -6.0 and forward_dist <= eff_range and lateral_dist <= maxf(14.0, sight_corridor_half_width_px))
	# 2. Close-quarters brush-past awareness so the player can't squeeze 1px off the trainer's shoulder
	var in_close_zone := (dist <= maxf(20.0, close_spot_radius_px) and (to_player / dist).dot(dir) >= -0.35)
	if not in_corridor and not in_close_zone:
		return false
	return _has_clear_line_of_sight(player.global_position, player)


func is_defeated() -> bool:
	return GameState.is_trainer_defeated(trainer_id)


func set_gym_role(role: String) -> void:
	set_meta("character_role", role)
	# Names like "Coil Ace" are titles. Use the actual actor's portrait.
	var aliases := {"scout_female":"storm_chaser","scout_male":"field_scout","scientist":"lab_assistant_m","ranger":"field_scout"}
	var actor := str(aliases.get(role, role))
	if actor in CharacterArchetypeRegistry.get_all_archetype_ids():
		trainer_archetype = actor


func get_resolved_archetype_id() -> String:
	var hint := trainer_archetype if not trainer_archetype.strip_edges().is_empty() else ("%s %s" % [display_name, trainer_id])
	return CharacterArchetypeRegistry.resolve_archetype_id(hint, "", display_name)


func resolve_3stage_dialogue() -> Dictionary:
	## Resolves distinct B2W2/Platinum 3-stage dialogue (pre_battle, in_battle_defeat, post_battle)
	## from data/battle_dialogue.json while preserving any custom non-default per-instance overrides.
	var db_entry := DialogueDatabase.get_trainer_3stage_dialogue(trainer_id, display_name, trainer_archetype)
	var use_custom_pre := (
		not intro_lines.is_empty()
		and not (intro_lines.size() == 1 and str(intro_lines[0]).strip_edges() == "Our eyes met! Let's battle!")
	)
	var use_custom_post := (
		not defeated_lines.is_empty()
		and not (defeated_lines.size() == 1 and str(defeated_lines[0]).strip_edges() == "That was a great battle!")
	)
	var pre_out: Array[String] = []
	if use_custom_pre:
		for l in intro_lines:
			pre_out.append(GameState.format_story_text(str(l)) if GameState != null else str(l))
	else:
		for l in (db_entry.get("pre_battle", PackedStringArray()) as PackedStringArray):
			pre_out.append(GameState.format_story_text(str(l)) if GameState != null else str(l))
	var defeat_out := in_battle_defeat_line.strip_edges()
	if defeat_out.is_empty():
		defeat_out = str(db_entry.get("in_battle_defeat", "Whoa—what a decisive finish!"))
	if GameState != null:
		defeat_out = GameState.format_story_text(defeat_out)
	var post_out: Array[String] = []
	const Cup = preload("res://scripts/quests/mover_cup.gd")
	if trainer_id == "trainer_r1_kian" and Cup.stage() == Cup.STAGES.size():
		post_out.append("I brought the last bit of Bea's trophy back to Route 1. Velorix buried it under the tree we practiced on.")
		post_out.append("He checks for a bread tree every morning.")
	elif trainer_id == "trainer_r1_kian" and Cup.stage() > 0:
		post_out.append("Bea told me you made it past the mill. I've still got our first battle slip. See you at the end of the line!")
	elif use_custom_post:
		for l in defeated_lines:
			post_out.append(GameState.format_story_text(str(l)) if GameState != null else str(l))
	else:
		for l in (db_entry.get("post_battle", PackedStringArray()) as PackedStringArray):
			post_out.append(GameState.format_story_text(str(l)) if GameState != null else str(l))
	return {
		"archetype": str(db_entry.get("archetype", "ruin_maniac")),
		"pre_battle": pre_out,
		"in_battle_defeat": defeat_out,
		"post_battle": post_out,
	}


func set_challenger_beacon_rematch(active: bool, trials_cleared: int = 0) -> void:
	beacon_rematch_active = active
	_beacon_trials_scale = clampi(trials_cleared, 0, 8)
	if active:
		if not is_instance_valid(_beacon_cue):
			_beacon_cue = _BeaconRematchCue2D.new()
			_beacon_cue.name = "ChallengerBeaconCue"
			_beacon_cue.position = Vector2(0.0, -34.0)
			add_child(_beacon_cue)
		_beacon_cue.visible = true
	elif is_instance_valid(_beacon_cue):
		_beacon_cue.visible = false
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _is_challenging or not visible:
		is_patrolling = false
		is_walking = is_walking_up
		current_facing = _cardinal_dir(facing_dir)
		if is_instance_valid(_char_sprite):
			_char_sprite.update_locomotion(current_facing, is_walking, false, delta)
		return
	var player := _find_overworld_player()
	_tick_pokemon_idle_movement(delta, player)
	if is_defeated():
		return
	_update_sight_ray()
	# Primary corridor + close-quarters line-of-sight check (immune to thin-ray misses or prop snags)
	if is_instance_valid(player) and can_spot_player(player):
		trigger_sight_challenge(player)
		return
	# The ray can touch a player collider outside the introductory sight range.
	if trainer_id.begins_with("trainer_r1_"):
		return
	# Fallback legacy RayCast2D hit check
	if not is_instance_valid(_sight_ray):
		return
	_sight_ray.force_raycast_update()
	if not _sight_ray.is_colliding():
		return
	var collider: Object = _sight_ray.get_collider()
	if collider is OverworldPlayer:
		var ray_player := collider as OverworldPlayer
		if not ray_player.movement_locked:
			trigger_sight_challenge(ray_player)


func interact(player: OverworldPlayer = null) -> void:
	if _waiting_for_rescue():
		var hint := "The Professor needs help! Follow the south path." if not GameState.party.is_empty() else "Find the Professor near the south entrance before we battle."
		_spawn_callout(hint, Color("#ffdb86"))
		return
	if _is_challenging:
		return
	if is_instance_valid(player):
		var to_player := global_position.direction_to(player.global_position)
		if to_player.length_squared() > 0.01:
			facing_dir = to_player.normalized()
			if is_instance_valid(_char_sprite):
				_char_sprite.set_facing_dir(facing_dir)
			_update_sight_ray()

	if is_defeated() and not can_rematch and not beacon_rematch_active:
		var stage3_post := resolve_3stage_dialogue()
		var post_lines: Array[String] = stage3_post.get("post_battle", defeated_lines) as Array[String]
		dialogue_requested.emit(display_name, post_lines)
		_spawn_callout(post_lines[0] if not post_lines.is_empty() else "Good battle!", Color(0.84, 0.90, 0.98))
		if DisplayServer.get_name() != "headless" and is_inside_tree() and not post_lines.is_empty():
			_active_challenge_player = player
			if is_instance_valid(player):
				player.set_movement_locked(true)
			await _show_trainer_dialogue_and_wait(display_name, post_lines)
			if is_instance_valid(player):
				player.set_movement_locked(false)
			_active_challenge_player = null
		return

	_start_challenge_sequence(player, false)


func trigger_sight_challenge(player: OverworldPlayer) -> void:
	if _is_challenging or is_defeated():
		return
	sight_triggered.emit(player)
	_start_challenge_sequence(player, true)


func _start_challenge_sequence(player: OverworldPlayer, walk_up: bool) -> void:
	_is_challenging = true
	_active_challenge_player = player
	is_patrolling = false
	is_walking = false
	if is_instance_valid(_char_sprite):
		_char_sprite.update_locomotion(current_facing, false, false, 0.0)
	if is_instance_valid(player):
		player.set_movement_locked(true)
		player.velocity = Vector2.ZERO
		var to_player := player.global_position - global_position
		if to_player.length_squared() > 1.0:
			var card_dir := Vector2.RIGHT if absf(to_player.x) >= absf(to_player.y) and to_player.x > 0.0 else (Vector2.LEFT if absf(to_player.x) >= absf(to_player.y) else (Vector2.DOWN if to_player.y >= 0.0 else Vector2.UP))
			facing_dir = card_dir
			if is_instance_valid(_char_sprite):
				_char_sprite.set_facing_dir(facing_dir)
			player.set_facing(-card_dir)
			_update_sight_ray()

	if walk_up:
		_spawn_callout("!", Color(1.0, 0.30, 0.25))
		_spawn_3d_exclamation_alert()
		if AudioManager != null:
			AudioManager.trigger_trainer_sight()
		else:
			BattleSFX.play_cue("confirm", self)

		if DisplayServer.get_name() != "headless" and is_inside_tree():
			await get_tree().create_timer(0.36).timeout

		if is_instance_valid(player) and is_inside_tree():
			var dist := global_position.distance_to(player.global_position)
			if dist > stop_distance_px:
				var dir := global_position.direction_to(player.global_position)
				var dest := player.global_position - dir * stop_distance_px
				var travel_time := clampf(global_position.distance_to(dest) / maxf(48.0, walk_speed), 0.14, 1.05)
				is_walking_up = true
				is_walking = true
				if is_instance_valid(_char_sprite):
					_char_sprite.update_locomotion(_cardinal_dir(facing_dir), true, false, 0.0)
				var walk_tween := create_tween()
				walk_tween.tween_property(self, "global_position", dest, travel_time)
				await walk_tween.finished
				is_walking_up = false
				is_walking = false
				if is_instance_valid(_char_sprite):
					_char_sprite.update_locomotion(_cardinal_dir(facing_dir), false, false, 0.0)
				var final_to_p := player.global_position - global_position
				if final_to_p.length_squared() > 1.0:
					var final_card := Vector2.RIGHT if absf(final_to_p.x) >= absf(final_to_p.y) and final_to_p.x > 0.0 else (Vector2.LEFT if absf(final_to_p.x) >= absf(final_to_p.y) else (Vector2.DOWN if final_to_p.y >= 0.0 else Vector2.UP))
					facing_dir = final_card
					if is_instance_valid(_char_sprite):
						_char_sprite.set_facing_dir(facing_dir)
					player.set_facing(-final_card)

	var stage3 := resolve_3stage_dialogue()
	var active_pre: Array[String] = stage3.get("pre_battle", intro_lines) as Array[String]
	var active_defeat: String = str(stage3.get("in_battle_defeat", ""))
	var active_post: Array[String] = stage3.get("post_battle", defeated_lines) as Array[String]
	dialogue_requested.emit(display_name, active_pre)
	if not active_pre.is_empty():
		_spawn_callout(active_pre[0], Color(1.0, 0.92, 0.48))
		if DisplayServer.get_name() != "headless" and is_inside_tree():
			await _show_trainer_dialogue_and_wait(display_name, active_pre)

	var effective_prize := prize_money
	var was_beacon_rematch := beacon_rematch_active
	if was_beacon_rematch:
		var scale_info := ChallengerBeacon.compute_rematch_scaling(10, prize_money, _beacon_trials_scale)
		effective_prize = int(scale_info.get("scaled_prize", prize_money))
	var roster_out := build_battle_roster()
	if is_apex_trial:
		roster_out = GameModeConfig.resolve_warden_roster_for_mode(apex_trial_id, roster_out)
	if was_beacon_rematch:
		set_challenger_beacon_rematch(false, 0)

	var eff_arch := get_resolved_archetype_id()
	var context: Dictionary = {
		"mode": "trainer",
		"trainer_id": trainer_id,
		"trainer_look": preload("res://scripts/expedition/cast.gd").identity(self),
		"trainer_name": display_name,
		"trainer_archetype": str(stage3.get("archetype", eff_arch)),
		"archetype_id": eff_arch,
		"trainer_battle_sprite": CharacterArchetypeRegistry.get_battle_sprite_path(eff_arch),
		"trainer_role": str(get_meta("character_role", "")),
		"trainer_intro_shown": not active_pre.is_empty(),
		"in_battle_defeat_line": active_defeat,
		"post_battle_lines": active_post,
		"party_roster": roster_out,
		"prize_money": effective_prize,
		"is_beacon_rematch": was_beacon_rematch,
		"is_apex_trial": is_apex_trial,
		"trial_id": apex_trial_id,
		"is_doubles": is_doubles_battle,
		"battle_format": "doubles_2v2" if is_doubles_battle else "singles_1v1",
		"habitat_id": GameState.current_habitat_id,
		"weather": GameState.current_overworld_weather,
	}
	if not gym_trial_id.is_empty():
		FieldEffectManager.configure_gym(context, gym_trial_id)
	challenge_started.emit(trainer_id, context)

	if auto_launch_battle and not battle_scene_path.is_empty():
		await GameState.launch_battle(context, player, battle_scene_path)
	else:
		if is_instance_valid(player):
			player.set_movement_locked(false)

	_active_challenge_player = null
	_is_challenging = false


func build_battle_roster() -> Array[Dictionary]:
	var built: Array[Dictionary] = []
	if party_roster.is_empty():
		var fallback := GameState.create_creature("cycylo", 5)
		fallback["moves"] = GameState.get_default_moves_for_level("cycylo", 5)
		built.append(fallback)
		return built

	for raw_entry in party_roster:
		var sp_id := str(raw_entry.get("species_id", "cycylo")).strip_edges().to_lower()
		var base_lv := clampi(int(raw_entry.get("level", 5)), 1, GameState.MAX_LEVEL)
		var lv := base_lv
		if beacon_rematch_active:
			var sc := ChallengerBeacon.compute_rematch_scaling(base_lv, prize_money, _beacon_trials_scale)
			lv = int(sc.get("scaled_level", base_lv))
		var nat := str(raw_entry.get("nature", ""))
		var mon := GameState.create_creature(sp_id, lv, nat)
		var custom_moves: Variant = raw_entry.get("moves", [])
		if custom_moves is Array and not (custom_moves as Array).is_empty():
			mon["moves"] = (custom_moves as Array).duplicate()
		else:
			mon["moves"] = GameState.get_default_moves_for_level(sp_id, lv)
		if raw_entry.has("held_item"):
			mon["held_item"] = str(raw_entry["held_item"])
		if raw_entry.has("ability"):
			mon["ability"] = str(raw_entry["ability"])
		if raw_entry.has("is_shiny"):
			mon["is_shiny"] = bool(raw_entry["is_shiny"])
		GameState.tier_opponent_moves(mon)
		built.append(mon)
	return built


func mark_defeated(auto_save: bool = true) -> void:
	GameState.mark_trainer_defeated(trainer_id, false)
	if is_apex_trial and not apex_trial_id.is_empty():
		GameState.complete_apex_trial(apex_trial_id, false)
	if auto_save:
		GameState.save_game()


func _spawn_3d_exclamation_alert() -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var z: Node = get_parent()
	while z != null and not (z is OverworldZone2D):
		z = z.get_parent()
	if not (z is OverworldZone2D):
		return
	var stage := (z as OverworldZone2D).hd2d_stage
	if not is_instance_valid(stage):
		return
	var bb := stage.get_node_or_null("HD2DTrainer_" + name) as Node3D
	if not is_instance_valid(bb):
		return
	var cd := (z as Node).get_node_or_null("CutsceneDirector") as CutsceneDirector
	if cd == null:
		cd = CutsceneDirector.new()
		cd.name = "CutsceneDirector"
		z.add_child(cd)
	cd.spawn_emote_above_3d(bb, "!", 0.85, 1.92)


func _spawn_callout(text: String, color: Color) -> void:
	if not is_inside_tree():
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(-72, -34)
	lbl.custom_minimum_size = Vector2(144, 0)
	lbl.z_index = 40
	lbl.add_theme_font_size_override("font_size", 9 if text == "!" else 7)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.07))
	lbl.add_theme_constant_override("outline_size", 2)
	if callout_font != null:
		lbl.add_theme_font_override("font", callout_font)
	add_child(lbl)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "position:y", lbl.position.y - 18.0, 0.85)
	tween.tween_property(lbl, "modulate:a", 0.0, 0.85)
	tween.chain().tween_callback(lbl.queue_free)


func _show_trainer_dialogue_and_wait(speaker: String, lines: Array[String]) -> void:
	if lines.is_empty() or not is_inside_tree() or get_tree() == null:
		return
	var layer := CanvasLayer.new()
	layer.name = "TrainerChallengeDialogueLayer"
	layer.layer = 68
	add_child(layer)
	_active_dlg_layer = layer
	if MesozoicUIStyle != null:
		MesozoicUIStyle.register_active_dialogue(layer)

	var fnt: Font = callout_font
	if fnt == null:
		var base_f: Font = HD2DMenuIcons.get_display_font()
		if base_f != null:
			var fv := FontVariation.new()
			fv.base_font = base_f
			fv.variation_embolden = 0.0
			fv.spacing_space = 2
			fnt = fv

	# Carved-basalt & aged-bronze elevated nameplate tab
	var name_tab := PanelContainer.new()
	name_tab.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	name_tab.position = Vector2(18.0, 151.0)
	MesozoicUIStyle.apply_carved_basalt_pill(name_tab, MesozoicUIStyle.COL_AMBER_GOLD, 6.0, 2.5)
	layer.add_child(name_tab)

	var sp_lbl := Label.new()
	sp_lbl.text = " %s " % speaker.to_upper()
	sp_lbl.add_theme_font_size_override("font_size", 8)
	sp_lbl.add_theme_color_override("font_color", Color("#FFE28A"))
	if fnt != null:
		sp_lbl.add_theme_font_override("font", fnt)
	name_tab.add_child(sp_lbl)

	var panel := PanelContainer.new()
	panel.position = Vector2(10.0, 166.0)
	panel.size = Vector2(364.0, 64.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.apply_carved_basalt_dialogue_frame(panel, 9.0, 7.0)
	layer.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 7)
	panel.add_child(hbox)

	var eff_arch := get_resolved_archetype_id()
	var voice_pitch := CharacterArchetypeRegistry.get_voice_blip_pitch(eff_arch)
	var portrait_tex := CharacterArchetypeRegistry.load_portrait(eff_arch, "neutral")
	var p_rect: TextureRect = null
	if portrait_tex != null:
		var p_frame := PanelContainer.new()
		p_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		p_frame.custom_minimum_size = Vector2(46.0, 46.0)
		p_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		MesozoicUIStyle.apply_carved_basalt_portrait_frame(p_frame, 3.0)
		hbox.add_child(p_frame)
		p_rect = TextureRect.new()
		p_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		p_rect.custom_minimum_size = Vector2(40.0, 40.0)
		p_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		p_rect.texture = portrait_tex
		p_frame.add_child(p_rect)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	hbox.add_child(vb)

	var txt_lbl := Label.new()
	txt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	txt_lbl.add_theme_font_size_override("font_size", 8)
	txt_lbl.add_theme_color_override("font_color", Color("#F2EAD3"))
	if fnt != null:
		txt_lbl.add_theme_font_override("font", fnt)
	vb.add_child(txt_lbl)

	var hint_lbl: Control = MesozoicUIStyle.attach_pulsing_continue_caret(panel, fnt, "[E]", 8, 11.0, 6.0)
	hint_lbl.visible = false

	const LOCKOUT_SEC := 0.25
	var cps: float = TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0
	var instant_mode: bool = TrainerSettings != null and TrainerSettings.is_instant_text_active()
	for raw_ln in lines:
		var parsed := CharacterArchetypeRegistry.parse_mood_tags(str(raw_ln).strip_edges())
		var msg := str(parsed.get("clean_text", "")).strip_edges()
		if msg.is_empty():
			continue
		var cur_mood := str(parsed.get("initial_mood", "neutral"))
		if is_instance_valid(p_rect):
			var init_tex := CharacterArchetypeRegistry.load_portrait(eff_arch, cur_mood)
			if init_tex != null:
				p_rect.texture = init_tex
		txt_lbl.text = msg
		if AudioManager != null:
			var bp := AudioManager.play_sfx("dialogue_blip", 0.02, -6.0, "SFX_UI")
			if is_instance_valid(bp):
				bp.pitch_scale = voice_pitch
		var lockout := LOCKOUT_SEC
		var typing: bool = (not instant_mode) and cps > 0.0 and cps < 500.0
		var shown: float = 0.0
		var last_blip := -1
		txt_lbl.visible_characters = 0 if typing else -1
		if not typing and is_instance_valid(p_rect):
			var fin_tex := CharacterArchetypeRegistry.load_portrait(eff_arch, CharacterArchetypeRegistry.get_mood_for_char_count(parsed, -1))
			if fin_tex != null:
				p_rect.texture = fin_tex
		hint_lbl.visible = not typing
		var prev_pressed := true
		var bob_t := 0.0
		var waiting := true
		while waiting and is_inside_tree():
			await get_tree().process_frame
			var dt := maxf(0.001, get_process_delta_time())
			lockout = maxf(0.0, lockout - dt)
			if typing:
				shown += dt * cps
				var cur_i := int(shown)
				if cur_i >= msg.length():
					typing = false
					txt_lbl.visible_characters = -1
					hint_lbl.visible = true
					lockout = maxf(lockout, LOCKOUT_SEC)
					if is_instance_valid(p_rect):
						var end_tex := CharacterArchetypeRegistry.load_portrait(eff_arch, CharacterArchetypeRegistry.get_mood_for_char_count(parsed, -1))
						if end_tex != null:
							p_rect.texture = end_tex
				else:
					txt_lbl.visible_characters = cur_i
					var m_now := CharacterArchetypeRegistry.get_mood_for_char_count(parsed, cur_i)
					if m_now != cur_mood and is_instance_valid(p_rect):
						cur_mood = m_now
						var m_tex := CharacterArchetypeRegistry.load_portrait(eff_arch, cur_mood)
						if m_tex != null:
							p_rect.texture = m_tex
					if cur_i > last_blip and (cur_i % 3 == 0) and AudioManager != null:
						last_blip = cur_i
						var bp2 := AudioManager.play_sfx("dialogue_blip", 0.02, -8.0, "SFX_UI")
						if is_instance_valid(bp2):
							bp2.pitch_scale = clampf(voice_pitch * randf_range(0.97, 1.03), 0.70, 1.45)
			else:
				bob_t += dt
				hint_lbl.modulate.a = 0.72 + 0.28 * sin(bob_t * 5.2)
			var cur_pressed := (
				Input.is_key_pressed(KEY_E)
				or Input.is_key_pressed(KEY_ENTER)
				or Input.is_key_pressed(KEY_KP_ENTER)
				or Input.is_key_pressed(KEY_SPACE)
				or Input.is_key_pressed(KEY_Z)
				or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
				or Input.is_action_pressed("ui_accept")
				or (InputMap.has_action("interact") and Input.is_action_pressed("interact"))
				or Input.is_joy_button_pressed(0, JOY_BUTTON_A)
			)
			var just_pressed := cur_pressed and not prev_pressed
			prev_pressed = cur_pressed
			if just_pressed and lockout <= 0.0:
				if typing:
					typing = false
					txt_lbl.visible_characters = -1
					hint_lbl.visible = true
					lockout = LOCKOUT_SEC
					if is_instance_valid(p_rect):
						var skip_tex := CharacterArchetypeRegistry.load_portrait(eff_arch, CharacterArchetypeRegistry.get_mood_for_char_count(parsed, -1))
						if skip_tex != null:
							p_rect.texture = skip_tex
				else:
					waiting = false
					if AudioManager != null:
						AudioManager.play_ui_sfx("confirm")

	if is_instance_valid(layer):
		if MesozoicUIStyle != null:
			MesozoicUIStyle.unregister_active_dialogue(layer)
			MesozoicUIStyle.mark_dialogue_just_closed()
		layer.queue_free()
	if _active_dlg_layer == layer:
		_active_dlg_layer = null


class _BeaconRematchCue2D extends Node2D:
	var _t: float = 0.0

	func _ready() -> void:
		z_index = 45
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var bob := sin(_t * 9.0) * 3.0
		var box := Rect2(-10.0, -10.0 + bob, 20.0, 14.0)
		draw_rect(box, Color(0.08, 0.06, 0.03, 0.94))
		draw_rect(box, Color(1.0, 0.78, 0.22, 0.98), false, 1.5)
		var fnt := ZoneBannerRibbon.get_title_font()
		draw_string(fnt, Vector2(box.position.x, box.position.y + 10.5), "!!", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 9, Color(1.0, 0.90, 0.34))
