class_name OverworldPlayer
extends CharacterBody2D

## 2D Overworld Player controller with:
##  - Unified facing-aligned RayCast2D interaction (NPCs, trainers, signposts, pickups, campfires, AmberBox)
##  - Breadcrumb trail recording for OverworldFollowerDinosaur
##  - Automatic white-out respawn, battle return-coordinate restoration, and warp Marker2D placement

signal interacted_with(target: Object)
signal facing_changed(new_facing: Vector2)
signal skimming_changed(active: bool, liquid_type: String)
signal grapple_started(target_pos: Vector2)
signal grapple_finished(landing_pos: Vector2)
signal contextual_interactable_changed(target: Object)

const SKIM_SPEED_MULT: float = 1.25
const RUN_SPEED_MULT: float = 1.48
const GRAPPLE_ZIP_DURATION: float = 0.35

@export var move_speed: float = 96.0
@export var interact_range_px: float = 24.0
@export var breadcrumb_spacing_px: float = 6.0
@export var max_breadcrumbs: int = 24
@export var step_distance_px: float = 16.0

var facing_dir: Vector2 = Vector2.DOWN
var movement_locked: bool = false
var breadcrumb_trail: Array[Vector2] = []
var is_skimming: bool = false
var is_running: bool = false
var active_liquid_type: String = ""
var is_grappling: bool = false

var _char_sprite: BW2CharacterSprite = null
var _interact_ray: RayCast2D = null
var _step_dist_accum: float = 0.0
var _active_liquid_zones: Array[Node] = []
var _hover_time: float = 0.0
var _wake_particles: CPUParticles2D = null
var _tether_active: bool = false
var _tether_target_world: Vector2 = Vector2.ZERO
var _tether_timer: float = 0.0
var _current_ray_target: Object = null
var _interact_prompt_pill: InputPromptPill = null
var _active_egg_hatch_popup: EggHatchPopup = null
var _pending_hatch_indices: Array[int] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("player"):
		add_to_group("player")
	_ensure_character_sprite()
	_ensure_interact_ray()
	_ensure_wake_particles()
	_ensure_interact_prompt_pill()
	_apply_pending_spawn_or_return()
	_reset_breadcrumbs()
	snap_follower_to_player()
	if GameState != null and not GameState.party_egg_ready_to_hatch.is_connected(_on_party_egg_ready_to_hatch):
		GameState.party_egg_ready_to_hatch.connect(_on_party_egg_ready_to_hatch)


func _ensure_character_sprite() -> void:
	# Replace any legacy blocky procedural placeholder with our animated 4x4 Gen 5 character sheet
	var legacy := get_node_or_null("PlayerVisual")
	if legacy != null:
		legacy.queue_free()
	_char_sprite = get_node_or_null("BW2CharacterSprite") as BW2CharacterSprite
	if _char_sprite == null:
		_char_sprite = BW2CharacterSprite.new()
		_char_sprite.name = "BW2CharacterSprite"
		_char_sprite.target_height_px = 28.0
		add_child(_char_sprite)
	var style := str(GameState.trainer_style) if GameState != null else "scout_a"
	_char_sprite.set_character_role(style)
	_char_sprite.set_facing_dir(facing_dir)


func get_character_sprite() -> BW2CharacterSprite:
	return _char_sprite


func _exit_tree() -> void:
	if GameState != null and GameState.party_egg_ready_to_hatch.is_connected(_on_party_egg_ready_to_hatch):
		GameState.party_egg_ready_to_hatch.disconnect(_on_party_egg_ready_to_hatch)


func _on_party_egg_ready_to_hatch(party_index: int, _egg: Dictionary) -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(_active_egg_hatch_popup):
		if not _pending_hatch_indices.has(party_index):
			_pending_hatch_indices.append(party_index)
		return
	_launch_egg_hatch_popup(party_index)


func _launch_egg_hatch_popup(party_index: int) -> void:
	if GameState == null or party_index < 0 or party_index >= GameState.party.size():
		return
	if not bool(GameState.party[party_index].get("is_egg", false)):
		return
	var host := get_tree().current_scene if get_tree() != null else self
	_active_egg_hatch_popup = EggHatchPopup.launch_hatch_sequence(party_index, host, self)
	if is_instance_valid(_active_egg_hatch_popup):
		_active_egg_hatch_popup.closed.connect(func() -> void:
			_active_egg_hatch_popup = null
			if not _pending_hatch_indices.is_empty():
				var next_idx: int = _pending_hatch_indices.pop_front()
				_launch_egg_hatch_popup(next_idx)
		, CONNECT_ONE_SHOT)


func _ensure_interact_prompt_pill() -> void:
	if is_instance_valid(_interact_prompt_pill):
		return
	_interact_prompt_pill = InputPromptPill.new()
	_interact_prompt_pill.name = "InteractPromptPill"
	_interact_prompt_pill.configure("interact", "", Color(1.0, 0.82, 0.24), "E", "A", true)
	_interact_prompt_pill.position = Vector2(-8.0, -28.0)
	_interact_prompt_pill.z_index = 20
	_interact_prompt_pill.visible = false
	add_child(_interact_prompt_pill)


func get_interact_prompt_pill() -> InputPromptPill:
	return _interact_prompt_pill


func _ensure_wake_particles() -> void:
	if is_instance_valid(_wake_particles):
		return
	_wake_particles = CPUParticles2D.new()
	_wake_particles.name = "SkimmerWakeParticles"
	_wake_particles.z_index = -1
	_wake_particles.position = Vector2(0.0, 6.0)
	_wake_particles.emitting = false
	_wake_particles.amount = 14
	_wake_particles.lifetime = 0.45
	_wake_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_wake_particles.emission_sphere_radius = 4.0
	_wake_particles.gravity = Vector2.ZERO
	_wake_particles.spread = 42.0
	_wake_particles.initial_velocity_min = 14.0
	_wake_particles.initial_velocity_max = 32.0
	_wake_particles.scale_amount_min = 1.4
	_wake_particles.scale_amount_max = 2.6
	_wake_particles.color = Color(0.24, 0.94, 1.0, 0.80)
	add_child(_wake_particles)


func _ensure_interact_ray() -> void:
	if is_instance_valid(_interact_ray):
		_update_interact_ray()
		return
	_interact_ray = RayCast2D.new()
	_interact_ray.name = "InteractRay"
	_interact_ray.enabled = true
	_interact_ray.collide_with_bodies = true
	_interact_ray.collide_with_areas = true
	add_child(_interact_ray)
	_update_interact_ray()


func _update_interact_ray() -> void:
	if not is_instance_valid(_interact_ray):
		return
	var dir := facing_dir.normalized() if facing_dir.length_squared() > 0.01 else Vector2.DOWN
	_interact_ray.target_position = dir * maxf(8.0, interact_range_px)


func _apply_pending_spawn_or_return() -> void:
	# 1. White-out respawn takes highest priority
	var respawn_pos: Variant = GameState.consume_pending_respawn()
	if respawn_pos is Vector2:
		global_position = respawn_pos as Vector2
		return

	# 2. Battle return-coordinate restoration (win, catch, flee)
	var ret_state: Dictionary = GameState.consume_overworld_return_state()
	if not ret_state.is_empty():
		var pos_val: Variant = ret_state.get("position", global_position)
		if pos_val is Vector2:
			global_position = pos_val as Vector2
		var dir_val: Variant = ret_state.get("facing_dir", Vector2.DOWN)
		if dir_val is Vector2 and (dir_val as Vector2).length_squared() > 0.01:
			set_facing((dir_val as Vector2).normalized())
		return

	# 3. Building exit restoration (one tile outside the exact door entered)
	var bldg_exit: Dictionary = GameState.consume_last_building_exit(true)
	if not bldg_exit.is_empty():
		var exit_pos: Variant = bldg_exit.get("exit_pos", global_position)
		if exit_pos is Vector2:
			global_position = exit_pos as Vector2
		var exit_dir: Variant = bldg_exit.get("facing_dir", Vector2.DOWN)
		if exit_dir is Vector2 and (exit_dir as Vector2).length_squared() > 0.01:
			set_facing((exit_dir as Vector2).normalized())
		return

	# 4. Door / route warp Marker2D placement
	var spawn_id: String = GameState.consume_pending_warp_spawn_id()
	if not spawn_id.is_empty():
		var placed := false
		if owner != null:
			placed = OverworldWarp.place_player_at_spawn(owner, self, spawn_id)
		if not placed:
			var ancestor := get_parent()
			while ancestor != null and not placed:
				if ancestor.is_in_group("overworld_zones") or ancestor is BuildingInterior:
					placed = OverworldWarp.place_player_at_spawn(ancestor, self, spawn_id)
					break
				ancestor = ancestor.get_parent()
		if not placed and is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
			OverworldWarp.place_player_at_spawn(get_tree().current_scene, self, spawn_id)


func set_facing(dir: Vector2) -> void:
	if dir.length_squared() <= 0.01:
		return
	var norm := dir.normalized()
	if norm.distance_to(facing_dir) > 0.02:
		facing_dir = norm
		_update_interact_ray()
		if is_instance_valid(_char_sprite):
			_char_sprite.set_facing_dir(facing_dir)
		facing_changed.emit(facing_dir)


func set_movement_locked(locked: bool) -> void:
	movement_locked = locked
	if locked:
		velocity = Vector2.ZERO


func _reset_breadcrumbs() -> void:
	breadcrumb_trail.clear()
	breadcrumb_trail.append(global_position)
	_step_dist_accum = 0.0


func snap_follower_to_player() -> void:
	_reset_breadcrumbs()
	if not is_inside_tree() or get_tree() == null:
		return
	for node in get_tree().get_nodes_in_group("overworld_followers"):
		if node.has_method("teleport_to_player"):
			node.call("teleport_to_player")


func _set_followers_orb_recall(recalled: bool) -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	for node in get_tree().get_nodes_in_group("overworld_followers"):
		if node.has_method("set_orb_recall_mode"):
			node.call("set_orb_recall_mode", recalled)


func get_effective_move_speed() -> float:
	if is_skimming:
		return move_speed * SKIM_SPEED_MULT
	if is_running:
		return move_speed * RUN_SPEED_MULT
	return move_speed


func _is_run_held() -> bool:
	var has_shoes := GameState != null and bool(GameState.get_flag("has_running_shoes", false))
	if not has_shoes:
		return false
	if Input.is_key_pressed(KEY_SHIFT):
		return true
	if InputMap.has_action("sprint") and Input.is_action_pressed("sprint"):
		return true
	return false


func start_skimming(entry_pos: Vector2, liquid_type: String = "water", liquid_zone: Node = null) -> void:
	if is_grappling:
		return
	var clean_liquid := "lava" if liquid_type.strip_edges().to_lower() == "lava" else "water"
	var was_skimming := is_skimming

	is_skimming = true
	active_liquid_type = clean_liquid
	if liquid_zone != null and not _active_liquid_zones.has(liquid_zone):
		_active_liquid_zones.append(liquid_zone)

	_set_followers_orb_recall(true)
	if is_instance_valid(_wake_particles):
		_wake_particles.color = Color(1.0, 0.56, 0.18, 0.85) if clean_liquid == "lava" else Color(0.24, 0.94, 1.0, 0.82)
		_wake_particles.emitting = true

	if not was_skimming:
		set_movement_locked(true)
		BattleSFX.play_cue("focus", self)
		if is_inside_tree() and global_position.distance_to(entry_pos) > 1.0:
			var mid_pos := (global_position + entry_pos) * 0.5 + Vector2(0.0, -10.0)
			var hop := create_tween()
			hop.tween_property(self, "global_position", mid_pos, 0.09).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			hop.tween_property(self, "global_position", entry_pos, 0.09).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			await hop.finished
		else:
			global_position = entry_pos
		set_movement_locked(false)
		skimming_changed.emit(true, active_liquid_type)
	queue_redraw()


func dismount_skimmer(land_pos: Vector2 = Vector2.INF) -> void:
	if not is_skimming:
		return
	is_skimming = false
	active_liquid_type = ""
	_active_liquid_zones.clear()
	if is_instance_valid(_wake_particles):
		_wake_particles.emitting = false

	if land_pos != Vector2.INF and is_inside_tree() and global_position.distance_to(land_pos) > 1.0:
		set_movement_locked(true)
		var mid_pos := (global_position + land_pos) * 0.5 + Vector2(0.0, -8.0)
		var hop := create_tween()
		hop.tween_property(self, "global_position", mid_pos, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		hop.tween_property(self, "global_position", land_pos, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		await hop.finished
		set_movement_locked(false)

	_set_followers_orb_recall(false)
	snap_follower_to_player()
	BattleSFX.play_cue("select", self)
	skimming_changed.emit(false, "")
	queue_redraw()


func register_liquid_zone_overlap(zone: Node, inside: bool) -> void:
	if zone == null:
		return
	if inside:
		if not _active_liquid_zones.has(zone):
			_active_liquid_zones.append(zone)
	else:
		_active_liquid_zones.erase(zone)
		# Prune freed references
		for i in range(_active_liquid_zones.size() - 1, -1, -1):
			if not is_instance_valid(_active_liquid_zones[i]):
				_active_liquid_zones.remove_at(i)
		if is_skimming and not movement_locked and _active_liquid_zones.is_empty():
			dismount_skimmer()


func start_conduit_grapple(target_pos: Vector2, duration: float = GRAPPLE_ZIP_DURATION) -> void:
	if is_grappling:
		return
	is_grappling = true
	set_movement_locked(true)
	var dir := global_position.direction_to(target_pos)
	if dir.length_squared() > 0.01:
		set_facing(dir)

	_tether_active = true
	_tether_target_world = target_pos
	_tether_timer = maxf(0.10, duration)
	grapple_started.emit(target_pos)
	BattleSFX.play_cue("parry", self)
	queue_redraw()

	if is_inside_tree():
		var tw := create_tween()
		tw.tween_property(self, "global_position", target_pos, maxf(0.05, duration)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		await tw.finished
	else:
		global_position = target_pos

	_tether_active = false
	_tether_timer = 0.0
	is_grappling = false
	set_movement_locked(false)
	snap_follower_to_player()
	BattleSFX.play_cue("select", self)
	grapple_finished.emit(target_pos)
	queue_redraw()


func show_tether_beam(target_world_pos: Vector2, duration: float = 0.24) -> void:
	_tether_active = true
	_tether_target_world = target_world_pos
	_tether_timer = maxf(0.08, duration)
	queue_redraw()


func get_detected_interactable() -> Object:
	if not is_inside_tree() or not is_instance_valid(_interact_ray):
		return null
	_interact_ray.force_raycast_update()
	if not _interact_ray.is_colliding():
		return null
	return _interact_ray.get_collider()


func _physics_process(delta: float) -> void:
	_hover_time += delta
	if _tether_active and not is_grappling:
		_tether_timer -= delta
		if _tether_timer <= 0.0:
			_tether_active = false
		queue_redraw()
	elif is_grappling or is_skimming:
		queue_redraw()

	# Update contextual interactable target for FieldGearHUD & floating InputPromptPill
	var detected: Object = get_detected_interactable()
	if detected != _current_ray_target:
		_current_ray_target = detected
		contextual_interactable_changed.emit(_current_ray_target)
		if is_instance_valid(_interact_prompt_pill):
			var show_generic: bool = (
				_current_ray_target != null
				and is_instance_valid(_current_ray_target)
				and _current_ray_target.has_method("interact")
				and not _current_ray_target.has_method("get_field_gear_prompt_info")
			)
			_interact_prompt_pill.visible = show_generic

	if movement_locked or is_grappling:
		velocity = Vector2.ZERO
		is_running = false
		if is_instance_valid(_char_sprite):
			_char_sprite.update_locomotion(facing_dir, false, false, delta)
		return

	var dir := _read_move_input()
	if dir.length_squared() > 0.01:
		set_facing(dir)
		is_running = _is_run_held()
		velocity = dir.normalized() * get_effective_move_speed()
		if is_skimming and is_instance_valid(_wake_particles):
			_wake_particles.direction = -facing_dir
		if is_instance_valid(_char_sprite):
			_char_sprite.update_locomotion(facing_dir, true, is_running, delta)
	else:
		is_running = false
		velocity = Vector2.ZERO
		if is_instance_valid(_char_sprite):
			_char_sprite.update_locomotion(facing_dir, false, false, delta)

	var prev_pos := global_position
	move_and_slide()

	var moved_px := prev_pos.distance_to(global_position)
	if moved_px > 0.01:
		var step_unit := maxf(4.0, step_distance_px)
		_step_dist_accum += moved_px
		if _step_dist_accum >= step_unit:
			var whole_steps := int(floor(_step_dist_accum / step_unit))
			_step_dist_accum -= float(whole_steps) * step_unit
			GameState.on_player_step(whole_steps)

	if breadcrumb_trail.is_empty() or global_position.distance_to(breadcrumb_trail[0]) >= maxf(2.0, breadcrumb_spacing_px):
		breadcrumb_trail.push_front(global_position)
		while breadcrumb_trail.size() > maxi(4, max_breadcrumbs):
			breadcrumb_trail.pop_back()


func _draw() -> void:
	# 1. Thermal Skimmer glowing cyan/amber hover-ring beneath player
	if is_skimming:
		var pulse: float = 0.72 + 0.28 * sin(_hover_time * 7.5)
		var ring_col: Color = Color(1.0, 0.56, 0.18, 0.90 * pulse) if active_liquid_type == "lava" else Color(0.20, 0.94, 1.0, 0.90 * pulse)
		var inner_col: Color = Color(1.0, 0.88, 0.42, 0.78) if active_liquid_type == "lava" else Color(0.75, 0.98, 1.0, 0.75)
		var board_pts := PackedVector2Array([
			Vector2(-10.0, 5.0), Vector2(0.0, 1.0), Vector2(10.0, 5.0), Vector2(0.0, 9.0),
		])
		draw_colored_polygon(board_pts, Color(0.12, 0.16, 0.24, 0.92))
		draw_polyline(board_pts, ring_col, 1.6, true)
		draw_arc(Vector2(0.0, 5.5), 11.5 + pulse * 1.4, 0.0, TAU, 24, ring_col, 1.5)
		draw_arc(Vector2(0.0, 5.5), 7.5, _hover_time * 3.0, _hover_time * 3.0 + PI * 1.25, 18, inner_col, 1.2)

	# 2. Crackling Amber Conduit Grapple Tether Beam
	if _tether_active:
		var target_local: Vector2 = to_local(_tether_target_world)
		var segs: int = 8
		var pts := PackedVector2Array()
		var dir: Vector2 = target_local.normalized() if target_local.length_squared() > 0.01 else Vector2.UP
		var perp := Vector2(-dir.y, dir.x)
		for i in range(segs + 1):
			var frac: float = float(i) / float(segs)
			var base_pt: Vector2 = target_local * frac
			var jitter: float = 0.0 if (i == 0 or i == segs) else sin(_hover_time * 42.0 + float(i) * 2.1) * 3.2
			pts.append(base_pt + perp * jitter)
		draw_polyline(pts, Color(1.0, 0.72, 0.18, 0.95), 3.0)
		draw_polyline(pts, Color(1.0, 0.96, 0.72, 0.95), 1.2)
		draw_circle(target_local, 4.5, Color(0.24, 0.94, 1.0, 0.85))
		draw_arc(target_local, 7.0, 0.0, TAU, 16, Color(1.0, 0.80, 0.24, 0.90), 1.4)


func _read_move_input() -> Vector2:
	var x: float = 0.0
	var y: float = 0.0
	if InputMap.has_action("move_left") and InputMap.has_action("move_right") and InputMap.has_action("move_up") and InputMap.has_action("move_down"):
		var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if v.length_squared() > 0.01:
			return v
	if Input.is_action_pressed("ui_left"):
		x -= 1.0
	if Input.is_action_pressed("ui_right"):
		x += 1.0
	if Input.is_action_pressed("ui_up"):
		y -= 1.0
	if Input.is_action_pressed("ui_down"):
		y += 1.0
	return Vector2(x, y)


func _unhandled_input(event: InputEvent) -> void:
	if movement_locked or is_grappling:
		return
	var pressed := event.is_action_pressed("ui_accept")
	if not pressed and InputMap.has_action("interact"):
		pressed = event.is_action_pressed("interact")
	if not pressed and event is InputEventKey:
		var k := event as InputEventKey
		pressed = k.pressed and not k.echo and (k.keycode == KEY_E or k.keycode == KEY_Z)
	if pressed:
		if try_interact():
			get_viewport().set_input_as_handled()


func try_interact() -> bool:
	if movement_locked or is_grappling:
		return false
	_ensure_interact_ray()
	_interact_ray.force_raycast_update()
	if not _interact_ray.is_colliding():
		return false

	var collider: Object = _interact_ray.get_collider()
	if collider != null and collider.has_method("interact"):
		collider.call("interact", self)
		interacted_with.emit(collider)
		return true
	return false
