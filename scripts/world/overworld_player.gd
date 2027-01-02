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
signal bench_sit_changed(is_sitting: bool, bench: Node)
signal bed_sleep_changed(is_sleeping: bool)
signal sneak_changed(is_sneaking: bool)
signal back_strike_triggered(creature: Node)
signal bicycle_changed(is_riding: bool)
signal bike_blocked_indoors(message: String)
signal acro_hop_performed
signal prehistoric_mount_changed(mount_id: String)
signal registered_key_item_used(item_id: String, result: Dictionary)

const SKIM_SPEED_MULT: float = 1.25
const RUN_SPEED_MULT: float = 1.48
const BIKE_SPEED_MULT: float = 1.70
const BIKE_ACCEL_PX: float = 520.0
const BIKE_DECEL_PX: float = 460.0
const ACRO_HOP_DURATION: float = 0.28
const ACRO_HOP_HEIGHT_M: float = 0.56
const INDOOR_BIKE_DENY_MSG: String = "Prof. von Valencius's words echoed... There's a time and place for everything, but not inside here!"
const SNEAK_SPEED_MULT: float = 0.56
const GRAPPLE_ZIP_DURATION: float = 0.35
const AMBIENT_LANTERN_BASE_SCALE: float = 1.65
const AMBIENT_LANTERN_RADIUS_BOOST: float = 1.18 # +18% wider nighttime lantern radius so player & follower read cleanly!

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
var is_sneaking: bool = false
var is_riding_bike: bool = false
var wheel_phase := 0.0
var _tap_direction := Vector2.ZERO
var _tap_time := 0.0
var active_mount_id: String = ""
var is_acro_hopping: bool = false
var bike_hop_height_m: float = 0.0
var _bike_hop_timer: float = 0.0
var _bike_hop_cooldown: float = 0.0
var _forced_sneak_override: bool = false
var _indoor_bike_toast_layer: CanvasLayer = null
var _indoor_bike_toast_tween: Tween = null
var active_liquid_type: String = ""
var is_grappling: bool = false
var is_ice_sliding: bool = false
var is_sitting: bool = false
var is_sleeping: bool = false
var active_bench: Node = null
var bench_camera_zoom_offset: float = 0.0 # Smoothly lerps to -0.8m over 0.6s while sitting!
var _bench_zoom_tween: Tween = null
var _bench_hop_tween: Tween = null
var _sit_stand_cooldown: float = 0.0
var _sitting_dismount_pos: Vector2 = Vector2.ZERO
var _sitting_pre_pos: Vector2 = Vector2.ZERO
var _sitting_hop_busy: bool = false
var _bench_holds_movement_lock: bool = false
var _external_movement_lock: bool = false
var _bench_hop_seq: int = 0

var _char_sprite: BW2CharacterSprite = null
var _synced_avatar_role: String = ""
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
var use_3d_interact_prompt: bool = false
var _active_egg_hatch_popup: EggHatchPopup = null
var _pending_hatch_indices: Array[int] = []
var _ambient_lantern: PointLight2D = null
var _lantern_anim_t: float = 0.0
var _wall_bump_cooldown: float = 0.0
static var _ambient_lantern_tex: ImageTexture = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Layer 1: Player & World/Cliffs/Water | Mask: Layer 1 (World/Cliffs/Water) + Layer 2 (Buildings/Fences/Props) + Layer 3 (NPCs/Trainers)
	collision_layer = 1
	collision_mask = 1 | 2 | 4
	if not is_in_group("player"):
		add_to_group("player")
	_ensure_character_sprite()
	_ensure_interact_ray()
	_ensure_wake_particles()
	_ensure_interact_prompt_pill()
	_ensure_ambient_lantern()
	_apply_pending_spawn_or_return()
	_reset_breadcrumbs()
	snap_follower_to_player()
	if is_in_indoor_scene():
		if is_riding_bike or (GameState != null and GameState.is_riding_bicycle):
			dismount_bicycle(true, false)
	elif GameState != null and GameState.is_riding_bicycle and GameState.has_bicycle():
		mount_bicycle(true)
	if GameState != null and not GameState.party_egg_ready_to_hatch.is_connected(_on_party_egg_ready_to_hatch):
		GameState.party_egg_ready_to_hatch.connect(_on_party_egg_ready_to_hatch)
	if GameState != null and not GameState.overworld_poison_tick.is_connected(_on_overworld_poison_tick):
		GameState.overworld_poison_tick.connect(_on_overworld_poison_tick)


static func resolve_active_player_style() -> String:
	## Single authoritative resolver for the active player avatar across towns, interiors,
	## cutscenes, and battles — reads GameState.trainer_style with TrainerSettings fallback.
	var style := ""
	if GameState != null:
		style = str(GameState.trainer_style).strip_edges().to_lower()
	if style.is_empty() and TrainerSettings != null:
		style = str(TrainerSettings.active_player_style).strip_edges().to_lower()
	if style.is_empty():
		style = "scout_a"
	return style


static func resolve_active_player_role(riding_bike: bool = false) -> String:
	## Maps the active player style/gender onto a single canonical BW2CharacterSprite role
	## ("player_male" | "player_female", plus "_bike" when riding the Paleo-Bike).
	var style := resolve_active_player_style()
	var base := "player_female" if (style in ["scout_b", "player_female", "chrono_tech", "female", "girl", "aurora"]) else "player_male"
	return (base + "_bike") if riding_bike else base


func field_role() -> String:
	if is_sitting and not _sitting_hop_busy:
		return resolve_active_player_role(false) + "_seat"
	return resolve_active_player_role(is_riding_bike)


func sync_active_player_avatar() -> String:
	var want_role := field_role()
	if is_instance_valid(_char_sprite) and _synced_avatar_role != want_role:
		_synced_avatar_role = want_role
		_char_sprite.set_character_role(want_role)
		_char_sprite.set_facing_dir(facing_dir)
		WardrobeUI.apply_to_overworld_player(self)
	return want_role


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
	_synced_avatar_role = ""
	sync_active_player_avatar()
	if GameState != null and not GameState.active_mount_id.is_empty() and not is_in_indoor_scene():
		apply_active_mount_state(GameState.active_mount_id)


func get_character_sprite() -> BW2CharacterSprite:
	return _char_sprite


func _exit_tree() -> void:
	if is_instance_valid(_bench_hop_tween):
		_bench_hop_tween.kill()
		_bench_hop_tween = null
	if is_instance_valid(_bench_zoom_tween):
		_bench_zoom_tween.kill()
		_bench_zoom_tween = null
	if is_sitting:
		var bench_ref := active_bench
		is_sitting = false
		active_bench = null
		_sitting_hop_busy = false
		_bench_holds_movement_lock = false
		movement_locked = _external_movement_lock
		if is_instance_valid(bench_ref) and bench_ref.has_method("on_player_stood_up"):
			bench_ref.call("on_player_stood_up")
	if is_instance_valid(_indoor_bike_toast_tween):
		_indoor_bike_toast_tween.kill()
	if is_instance_valid(_indoor_bike_toast_layer):
		_indoor_bike_toast_layer.queue_free()
		_indoor_bike_toast_layer = null
	if GameState != null and GameState.party_egg_ready_to_hatch.is_connected(_on_party_egg_ready_to_hatch):
		GameState.party_egg_ready_to_hatch.disconnect(_on_party_egg_ready_to_hatch)
	if GameState != null and GameState.overworld_poison_tick.is_connected(_on_overworld_poison_tick):
		GameState.overworld_poison_tick.disconnect(_on_overworld_poison_tick)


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
	_interact_prompt_pill.top_level = true
	_interact_prompt_pill.z_index = 40
	_interact_prompt_pill.visible = false
	add_child(_interact_prompt_pill)


func get_interact_prompt_pill() -> InputPromptPill:
	return _interact_prompt_pill


static func _get_ambient_lantern_texture() -> ImageTexture:
	if _ambient_lantern_tex != null:
		return _ambient_lantern_tex
	var sz: int = 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c: float = (float(sz) - 1.0) * 0.5
	var r_max: float = float(sz) * 0.49
	for y in range(sz):
		for x in range(sz):
			var d: float = Vector2(float(x) - c, float(y) - c).length() / r_max
			if d >= 1.0:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
			else:
				var falloff: float = pow(1.0 - d, 1.65)
				img.set_pixel(x, y, Color(1.0, 0.93, 0.78, falloff))
	_ambient_lantern_tex = ImageTexture.create_from_image(img)
	return _ambient_lantern_tex


func _ensure_ambient_lantern() -> void:
	if is_instance_valid(_ambient_lantern):
		return
	_ambient_lantern = PointLight2D.new()
	_ambient_lantern.name = "PlayerAmbientLantern"
	_ambient_lantern.texture = _get_ambient_lantern_texture()
	_ambient_lantern.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ambient_lantern.color = Color("#FFCA68")
	_ambient_lantern.texture_scale = AMBIENT_LANTERN_BASE_SCALE * AMBIENT_LANTERN_RADIUS_BOOST
	_ambient_lantern.energy = 0.0
	_ambient_lantern.position = Vector2(0.0, -6.0)
	_ambient_lantern.visible = false
	add_child(_ambient_lantern)
	_update_ambient_lantern(0.0)


func get_ambient_lantern() -> PointLight2D:
	return _ambient_lantern


func get_ambient_lantern_radius_px() -> float:
	if not is_instance_valid(_ambient_lantern):
		return 0.0
	return 32.0 * _ambient_lantern.texture_scale


func _update_ambient_lantern(delta: float) -> void:
	if not is_instance_valid(_ambient_lantern):
		return
	_lantern_anim_t += delta
	if is_in_indoor_scene():
		_ambient_lantern.visible = false
		_ambient_lantern.energy = 0.0
		return
	var dusk_w: float = 0.0
	if TimeOfDayManager != null:
		var st: Dictionary = TimeOfDayManager.sample_lighting_state()
		var day_fac: float = clampf(float(st.get("daylight_factor", 1.0)), 0.0, 1.0)
		dusk_w = clampf(1.0 - day_fac, 0.0, 1.0)
		if TimeOfDayManager.is_dusk_lights_on:
			dusk_w = maxf(dusk_w, 0.65)
	var active: bool = dusk_w > 0.04
	_ambient_lantern.visible = active
	if active:
		_ambient_lantern.texture_scale = AMBIENT_LANTERN_BASE_SCALE * AMBIENT_LANTERN_RADIUS_BOOST
		_ambient_lantern.energy = (0.72 + sin(_lantern_anim_t * 2.4) * 0.04) * dusk_w
	else:
		_ambient_lantern.energy = 0.0


func _process(delta: float) -> void:
	_update_ambient_lantern(delta)


func get_current_interactable() -> Object:
	if not is_instance_valid(_current_ray_target):
		_current_ray_target = null
		return null
	return _current_ray_target


func can_start_bench_sit() -> bool:
	return (
		not is_sitting
		and not _sitting_hop_busy
		and not is_sleeping
		and not is_grappling
		and _sit_stand_cooldown <= 0.0
		and not _external_movement_lock
		and not is_external_ui_blocking()
	)


func can_stand_up_from_bench() -> bool:
	return (
		is_sitting
		and not _sitting_hop_busy
		and _sit_stand_cooldown <= 0.0
		and not is_sleeping
		and not is_grappling
		and not _external_movement_lock
		and not is_external_ui_blocking()
	)


func _get_player_collider_half_extents() -> Vector2:
	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col != null and col.shape != null:
		if col.shape is CircleShape2D:
			var r: float = maxf(4.5, (col.shape as CircleShape2D).radius)
			return Vector2(r, r)
		elif col.shape is RectangleShape2D:
			var sz: Vector2 = (col.shape as RectangleShape2D).size * 0.5
			return Vector2(maxf(4.5, sz.x), maxf(4.5, sz.y))
		elif col.shape is CapsuleShape2D:
			var cap := col.shape as CapsuleShape2D
			return Vector2(maxf(4.5, cap.radius), maxf(4.5, cap.height * 0.5))
	return Vector2(6.0, 5.5)


func _is_dismount_point_clear(world_pos: Vector2, exclude_rids: Array[RID]) -> bool:
	if not is_inside_tree() or get_world_2d() == null:
		return true
	var space := get_world_2d().direct_space_state
	if space == null:
		return true
	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	var q_shape: Shape2D = col.shape if (col != null and col.shape != null) else null
	if q_shape == null:
		var circ := CircleShape2D.new()
		circ.radius = 5.0
		q_shape = circ
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = q_shape
	var local_off: Vector2 = col.position if col != null else Vector2.ZERO
	params.transform = Transform2D(0.0, world_pos + local_off)
	params.collision_mask = collision_mask
	params.exclude = exclude_rids
	params.collide_with_areas = false
	params.collide_with_bodies = true
	var hits := space.intersect_shape(params, 4)
	return hits.is_empty()


func _resolve_safe_bench_dismount(bench_ref: Node, preferred_pos: Vector2, pre_sit_pos: Vector2) -> Vector2:
	var half := _get_player_collider_half_extents()
	var bench_rect := Rect2(preferred_pos - Vector2(12.0, 5.0), Vector2(24.0, 10.0))
	var bench_center := preferred_pos
	var has_bench_rect := false
	var exclude_rids: Array[RID] = [get_rid()]
	if is_instance_valid(bench_ref):
		if bench_ref is CollisionObject2D:
			exclude_rids.append((bench_ref as CollisionObject2D).get_rid())
		if bench_ref.has_method("get_bench_world_rect"):
			var r_var: Variant = bench_ref.call("get_bench_world_rect")
			if r_var is Rect2:
				bench_rect = r_var as Rect2
				bench_center = bench_rect.get_center()
				has_bench_rect = true
		elif bench_ref is Node2D:
			bench_center = (bench_ref as Node2D).global_position

	var safe_margin := Vector2(half.x + 3.5, half.y + 3.5)
	var forbidden_rect := Rect2(bench_rect.position - safe_margin, bench_rect.size + safe_margin * 2.0)

	var candidates: Array[Vector2] = []
	if preferred_pos.is_finite():
		candidates.append(preferred_pos)
	if pre_sit_pos.is_finite() and not pre_sit_pos.is_zero_approx():
		candidates.append(pre_sit_pos)

	if has_bench_rect:
		var cx: float = bench_rect.size.x * 0.5 + half.x + 6.0
		var cy: float = bench_rect.size.y * 0.5 + half.y + 6.0
		var pref_dir: Vector2 = (preferred_pos - bench_center).normalized() if preferred_pos.distance_squared_to(bench_center) > 1.0 else Vector2.DOWN
		candidates.append(bench_center + Vector2(pref_dir.x * cx, pref_dir.y * cy))
		for card: Vector2 in [
			Vector2(0.0, cy), Vector2(0.0, -cy), Vector2(-cx, 0.0), Vector2(cx, 0.0),
			Vector2(-cx, cy), Vector2(cx, cy), Vector2(-cx, -cy), Vector2(cx, -cy),
			Vector2(0.0, cy + 12.0), Vector2(0.0, -(cy + 12.0)), Vector2(-(cx + 12.0), 0.0), Vector2(cx + 12.0, 0.0),
		]:
			candidates.append(bench_center + card)

	for cand in candidates:
		if has_bench_rect and forbidden_rect.has_point(cand):
			continue
		if _is_dismount_point_clear(cand, exclude_rids):
			return cand

	# Fallback: prefer pre-sit spot or preferred spot pushed strictly outside the bench collider
	var fallback := pre_sit_pos if (pre_sit_pos.is_finite() and not pre_sit_pos.is_zero_approx() and (not has_bench_rect or not forbidden_rect.has_point(pre_sit_pos))) else preferred_pos
	if has_bench_rect and forbidden_rect.has_point(fallback):
		var out_dir: Vector2 = (fallback - bench_center).normalized() if fallback.distance_squared_to(bench_center) > 0.5 else Vector2.DOWN
		var ox: float = bench_rect.size.x * 0.5 + half.x + 7.0
		var oy: float = bench_rect.size.y * 0.5 + half.y + 7.0
		fallback = bench_center + (Vector2(signf(out_dir.x) * ox, 0.0) if absf(out_dir.x) > absf(out_dir.y) else Vector2(0.0, (signf(out_dir.y) if absf(out_dir.y) > 0.05 else 1.0) * oy))
	return fallback


func start_bench_sit(bench_node: Node, seat_world_pos: Vector2, seat_face_dir: Vector2, dismount_world_pos: Vector2, follower_spot: Vector2 = Vector2.INF) -> void:
	if not can_start_bench_sit():
		return
	if is_riding_bike:
		dismount_bicycle(true, true)
	_bench_hop_seq += 1
	var my_seq := _bench_hop_seq
	_sitting_hop_busy = true
	is_sitting = true
	active_bench = bench_node
	_sitting_pre_pos = global_position
	_sitting_dismount_pos = dismount_world_pos
	_sit_stand_cooldown = 0.24
	# Lock movement via bench-owned flag (NOT _external_movement_lock) so WASD / [E] / [Esc] can stand up cleanly!
	_bench_holds_movement_lock = true
	movement_locked = true
	velocity = Vector2.ZERO
	set_facing(seat_face_dir)
	bench_sit_changed.emit(true, bench_node)

	# Smooth cozy camera zoom-in (-0.8m over 0.6s)
	if is_instance_valid(_bench_zoom_tween):
		_bench_zoom_tween.kill()
	if is_inside_tree():
		_bench_zoom_tween = create_tween()
		_bench_zoom_tween.tween_property(self, "bench_camera_zoom_offset", -0.80, 0.60).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		bench_camera_zoom_offset = -0.80

	# Call Follower Dinosaur to walk over and sit happily right beside the bench!
	if is_inside_tree() and get_tree() != null:
		var spot := follower_spot if follower_spot.is_finite() else (seat_world_pos + Vector2(20.0, 4.0))
		for fn in get_tree().get_nodes_in_group("overworld_followers"):
			if fn.has_method("set_bench_companion_spot"):
				fn.call("set_bench_companion_spot", spot, seat_face_dir)

	# Smooth Pokémon arc hop onto the bench seat
	if is_instance_valid(_bench_hop_tween):
		_bench_hop_tween.kill()
	if is_inside_tree():
		var mid := (global_position + seat_world_pos) * 0.5 + Vector2(0.0, -8.0)
		_bench_hop_tween = create_tween()
		_bench_hop_tween.tween_property(self, "global_position", mid, 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_bench_hop_tween.tween_property(self, "global_position", seat_world_pos, 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		await _bench_hop_tween.finished
	else:
		global_position = seat_world_pos
	if not is_sitting or my_seq != _bench_hop_seq:
		return
	set_facing(seat_face_dir)
	_sitting_hop_busy = false


func stand_up_from_bench(instant: bool = false) -> void:
	if not is_sitting:
		return
	if _sitting_hop_busy and not instant:
		return
	_bench_hop_seq += 1
	var my_seq := _bench_hop_seq
	if is_instance_valid(_bench_hop_tween):
		_bench_hop_tween.kill()
		_bench_hop_tween = null
	_sitting_hop_busy = true
	var bench_ref := active_bench
	var target_pos := _resolve_safe_bench_dismount(bench_ref, _sitting_dismount_pos, _sitting_pre_pos)

	# Release Follower Dinosaur from bench resting spot
	if is_inside_tree() and get_tree() != null:
		for fn in get_tree().get_nodes_in_group("overworld_followers"):
			if fn.has_method("clear_bench_companion_spot"):
				fn.call("clear_bench_companion_spot")

	# Smoothly restore camera zoom back to normal framing
	if is_instance_valid(_bench_zoom_tween):
		_bench_zoom_tween.kill()
	if is_inside_tree() and not instant:
		_bench_zoom_tween = create_tween()
		_bench_zoom_tween.tween_property(self, "bench_camera_zoom_offset", 0.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		bench_camera_zoom_offset = 0.0

	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -5.0)

	# Smooth hop onto clear path in front of the bench BEFORE re-enabling bench collision!
	if is_inside_tree() and not instant:
		var mid := (global_position + target_pos) * 0.5 + Vector2(0.0, -7.0)
		_bench_hop_tween = create_tween()
		_bench_hop_tween.tween_property(self, "global_position", mid, 0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_bench_hop_tween.tween_property(self, "global_position", target_pos, 0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		await _bench_hop_tween.finished
	else:
		global_position = target_pos
	if my_seq != _bench_hop_seq:
		return

	is_sitting = false
	active_bench = null
	_sitting_hop_busy = false
	_bench_holds_movement_lock = false
	_sit_stand_cooldown = 0.22
	if is_instance_valid(bench_ref) and bench_ref.has_method("on_player_stood_up"):
		bench_ref.call("on_player_stood_up", self)
	movement_locked = _external_movement_lock
	if movement_locked:
		velocity = Vector2.ZERO
	_reset_breadcrumbs()
	bench_sit_changed.emit(false, bench_ref)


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
	_interact_ray.collision_mask = 1 | 2 | 4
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

	# BuildingInterior validates the saved position against the room and sets
	# the gym's restored flag after its children are ready. Leave it the snapshot.
	if not GameState.return_overworld_state.is_empty():
		var room := get_parent()
		while room != null:
			if room is BuildingInterior and room.scene_file_path == GameState.return_overworld_state.get("scene_path", ""):
				return
			room = room.get_parent()

	# 2. Battle return-coordinate restoration (win, catch, flee) — strictly validate scene path!
	var cur_scene_p := str(get_tree().current_scene.scene_file_path) if (get_tree() != null and get_tree().current_scene != null) else ""
	var ret_state: Dictionary = GameState.consume_overworld_return_state(cur_scene_p)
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


func set_facing_direction(dir: Vector2) -> void:
	set_facing(dir)


func set_movement_locked(locked: bool) -> void:
	_external_movement_lock = locked
	movement_locked = locked or _bench_holds_movement_lock
	if movement_locked:
		velocity = Vector2.ZERO


func set_input_locked(locked: bool) -> void:
	set_movement_locked(locked)


func is_input_locked() -> bool:
	return movement_locked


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
	if not active_mount_id.is_empty():
		return move_speed * MountSystem.get_active_speed_multiplier()
	if is_riding_bike:
		return move_speed * BIKE_SPEED_MULT
	if is_sneaking:
		return move_speed * SNEAK_SPEED_MULT
	if is_running:
		return move_speed * RUN_SPEED_MULT
	return move_speed


func is_in_indoor_scene() -> bool:
	var cur: Node = get_parent()
	while cur != null:
		if cur is BuildingInterior or cur.is_in_group("building_interiors"):
			return true
		if cur is PlayerBedroomInterior or cur is PlayerHouseF1Interior:
			return true
		if cur is OverworldZone2D:
			return false

		var sp := str(cur.scene_file_path).to_lower()
		if sp.contains("interior") or sp.contains("bedroom") or sp.contains("house_f1") or sp.contains("medbay") or sp.contains("lab"):
			return true
		cur = cur.get_parent()
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		var cs := get_tree().current_scene
		if cs is BuildingInterior or cs.is_in_group("building_interiors") or cs is PlayerBedroomInterior or cs is PlayerHouseF1Interior:
			return true
		if cs is OverworldZone2D:
			return false

		var csp := str(cs.scene_file_path).to_lower()
		if csp.contains("interior") or csp.contains("bedroom") or csp.contains("house_f1") or csp.contains("medbay") or csp.contains("lab"):
			return true
	return false



func toggle_bicycle() -> Dictionary:
	if GameState == null or not bool(GameState.get_flag(GameState.StoryFlags.OWN_PALEO_BIKE, false)) or not GameState.has_bicycle():
		return { "ok": false, "reason": "no_bicycle", "riding": false }
	if is_in_indoor_scene():
		if is_riding_bike:
			dismount_bicycle(true, false)
		var deny_msg := INDOOR_BIKE_DENY_MSG
		if GagEncounterManager != null:
			var g_res := GagEncounterManager.check_indoor_item_guard("bicycle", self, true)
			deny_msg = str(g_res.get("message", INDOOR_BIKE_DENY_MSG))
		else:
			if AudioManager != null:
				AudioManager.play_ui_sfx("cancel")
			_show_indoor_bike_toast(deny_msg)
		bike_blocked_indoors.emit(deny_msg)
		return { "ok": false, "reason": "indoors", "riding": false, "message": deny_msg }
	if is_sitting or is_sleeping or is_grappling or is_skimming or movement_locked:
		return { "ok": false, "reason": "busy", "riding": is_riding_bike }
	if is_riding_bike:
		dismount_bicycle(false, true)
		return { "ok": true, "riding": false }
	var mounted := mount_bicycle(false)
	return { "ok": mounted, "riding": is_riding_bike }


func mount_bicycle(silent: bool = false) -> bool:
	if GameState == null or not bool(GameState.get_flag(GameState.StoryFlags.OWN_PALEO_BIKE, false)) or not GameState.has_bicycle():
		return false

	if is_in_indoor_scene() or is_sitting or is_sleeping or is_grappling or is_skimming:
		return false

	if is_riding_bike:
		return true
	if not active_mount_id.is_empty():
		MountSystem.dismount(self, true)
	is_riding_bike = true
	wheel_phase = 0.0
	if is_sneaking:
		is_sneaking = false
		sneak_changed.emit(false)
	GameState.set_riding_bicycle(true)
	_sync_player_bike_sprite_2d()
	if not silent and AudioManager != null:
		AudioManager.play_ui_sfx("bike_bell")
		AudioManager.enter_bicycle_bgm(0.35)
	elif silent and AudioManager != null and AudioManager.current_track_id != "bgm_bicycle":
		AudioManager.enter_bicycle_bgm(0.25)
	bicycle_changed.emit(true)
	return true


func dismount_bicycle(silent: bool = false, restore_bgm: bool = true) -> bool:
	var was_riding := is_riding_bike
	is_riding_bike = false
	is_acro_hopping = false
	bike_hop_height_m = 0.0
	_bike_hop_timer = 0.0
	if GameState != null:
		GameState.set_riding_bicycle(false)
	_sync_player_bike_sprite_2d()
	if restore_bgm and AudioManager != null:
		var z := _find_parent_overworld_zone()
		var fallback := str(z.get("zone_id")) if (z != null and "zone_id" in z) else "basalt_haven"
		AudioManager.exit_bicycle_bgm(fallback, 0.35)
	if was_riding:
		if not silent and AudioManager != null:
			AudioManager.play_ui_sfx("cursor", -2.0)
		bicycle_changed.emit(false)
	return was_riding


func trigger_acro_hop() -> bool:
	if not is_riding_bike or is_acro_hopping or _bike_hop_cooldown > 0.0 or movement_locked:
		return false

	is_acro_hopping = true
	_bike_hop_timer = ACRO_HOP_DURATION
	_bike_hop_cooldown = ACRO_HOP_DURATION + 0.10
	if velocity.length_squared() > 16.0:
		velocity = velocity.normalized() * (move_speed * BIKE_SPEED_MULT * 1.12)
	if AudioManager != null:
		AudioManager.play_world_sfx("ledge_hop", "stone", -2.0)
	acro_hop_performed.emit()
	return true


func _sync_player_bike_sprite_2d() -> void:
	if not is_instance_valid(_char_sprite):
		return
	var want_role := resolve_active_player_role(is_riding_bike)
	_synced_avatar_role = want_role
	_char_sprite.set_character_role(want_role)
	_char_sprite.set_facing_dir(facing_dir)
	WardrobeUI.apply_to_overworld_player(self)


func apply_active_mount_state(mount_id: String) -> void:
	active_mount_id = mount_id.strip_edges().to_lower()
	set_meta("active_mount_id", active_mount_id)
	set_meta("can_smash_boulders", MountSystem.can_smash_boulders())
	set_meta("can_cross_water", MountSystem.can_cross_water())
	prehistoric_mount_changed.emit(active_mount_id)


func _show_indoor_bike_toast(message: String) -> void:
	var z := _find_parent_overworld_zone()
	if z != null and z.has_method("show_ecosystem_toast"):
		z.call("show_ecosystem_toast", message, Color(0.84, 0.66, 0.30), 2.8)
		return
	if not is_inside_tree():
		return
	if is_instance_valid(_indoor_bike_toast_tween):
		_indoor_bike_toast_tween.kill()
	if is_instance_valid(_indoor_bike_toast_layer):
		_indoor_bike_toast_layer.queue_free()
	_indoor_bike_toast_layer = CanvasLayer.new()
	_indoor_bike_toast_layer.name = "IndoorBikeDenyToastLayer"
	_indoor_bike_toast_layer.layer = 72
	add_child(_indoor_bike_toast_layer)
	var p := PanelContainer.new()
	p.position = Vector2(22.0, 22.0)
	p.size = Vector2(340.0, 26.0)
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9.0, 5.0, 9.0, 5.0))
	_indoor_bike_toast_layer.add_child(p)
	var lbl := Label.new()
	lbl.text = message
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var f := HD2DMenuIcons.get_display_font()
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", 5)
	lbl.add_theme_color_override("font_color", Color("#F5EFE6"))
	p.add_child(lbl)
	var bike_layer_ref := _indoor_bike_toast_layer
	var close_bike_toast := func() -> void:
		if is_instance_valid(bike_layer_ref):
			bike_layer_ref.queue_free()
		if _indoor_bike_toast_layer == bike_layer_ref:
			_indoor_bike_toast_layer = null
	_indoor_bike_toast_tween = create_tween()
	_indoor_bike_toast_tween.tween_interval(2.6)
	_indoor_bike_toast_tween.tween_property(p, "modulate:a", 0.0, 0.30)
	_indoor_bike_toast_tween.tween_callback(close_bike_toast)
	HD2DDialogueBox.attach_dismiss_on_confirm(bike_layer_ref, _indoor_bike_toast_tween, close_bike_toast)


func set_sneak_override(enabled: bool) -> void:
	## Deterministic sneak toggle for QA tests / scripted stealth sequences.
	_forced_sneak_override = enabled
	_sync_sneak_state()


func _is_sneak_held() -> bool:
	if _forced_sneak_override:
		return true
	if InputMap.has_action("sneak") and Input.is_action_pressed("sneak"):
		return true
	if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_C):
		return true
	return false



func _sync_sneak_state() -> void:
	var want_sneak := (not movement_locked) and (not is_skimming) and (not is_riding_bike) and (not is_sitting) and (not is_sleeping) and _is_sneak_held()
	if want_sneak != is_sneaking:
		is_sneaking = want_sneak
		sneak_changed.emit(is_sneaking)


func _is_run_held() -> bool:
	if _is_sneak_held():
		return false

	var has_shoes := GameState != null and bool(GameState.get_flag("has_running_shoes", false))
	if not has_shoes:
		return false

	var shift_held := (InputMap.has_action("sprint") and Input.is_action_pressed("sprint")) or Input.is_key_pressed(KEY_SHIFT)
	var auto_run := TrainerSettings != null and TrainerSettings.auto_run_enabled
	# HGSS / Modern Pokémon Auto-Run: sprint automatically when Auto-Run is ON; holding Shift toggles to Walk!
	return (not shift_held) if auto_run else shift_held



func start_skimming(entry_pos: Vector2, liquid_type: String = "water", liquid_zone: Node = null) -> void:
	if is_grappling:
		return
	if is_riding_bike:
		dismount_bicycle(true, true)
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
	if not is_inside_tree() or is_sitting or is_sleeping:
		return null
	var poster: Node2D = null
	if is_instance_valid(_interact_ray):
		_interact_ray.force_raycast_update()
		if _interact_ray.is_colliding():
			var hit := _interact_ray.get_collider()
			if hit != null and is_instance_valid(hit) and hit.has_method("interact"):
				if not hit.is_in_group("wall_posters"):
					return hit
				# A wide frame can catch the ray past a resident at the counter.
				poster = hit as Node2D

	# Proximity + facing-cone fallback across all registered interactables (Benches, Beds, Posters, Berry Trees, Props, NPCs)
	if get_tree() == null:
		return null
	var fdir := facing_dir.normalized() if facing_dir.length_squared() > 0.01 else Vector2.DOWN
	var best_obj: Object = null
	var best_score: float = 9999.0
	for nd in get_tree().get_nodes_in_group("interactables"):
		if not is_instance_valid(nd) or not (nd is Node2D):
			continue
		var n2 := nd as Node2D
		if not n2.visible or not n2.has_method("interact"):
			continue
		var to_obj := n2.global_position - global_position
		var dist := to_obj.length()
		if poster != null and (not n2 is DynamicLoreNPC or dist > 20.0 or dist >= global_position.distance_to(poster.global_position)):
			continue
		var is_follower := n2 is OverworldFollowerDinosaur
		if is_follower:
			var fol := n2 as OverworldFollowerDinosaur
			if fol.is_recalled_in_orb or fol.species_id.is_empty() or fol.is_bench_resting:
				continue
		var max_r := 34.0 if is_follower else maxf(28.0, interact_range_px + 6.0)
		if dist > max_r:
			continue
		var dot_val := to_obj.normalized().dot(fdir) if dist > 1.0 else 1.0
		if poster != null and dot_val < 0.15:
			continue
		if is_follower:
			# Require follower to be separated from player's tile and intentionally faced so spawn overlap never triggers a phantom [E] prompt!
			if dist < 6.0 or dot_val < 0.55:
				continue
		elif n2 is OverworldWarp:
			# Never target an exit/door warp behind the player's back on entering a room!
			if dot_val < 0.45:
				continue
		elif dot_val < 0.15 and dist > 20.0:
			continue
		var score := dist - dot_val * 10.0 + (26.0 if is_follower else 0.0)
		if score < best_score:
			best_score = score
			best_obj = n2
	return best_obj if best_obj != null else poster


func is_external_ui_blocking() -> bool:
	if BugReporter != null and BugReporter.is_open():
		return true
	if MesozoicUIStyle != null and (MesozoicUIStyle.is_any_dialogue_open() or MesozoicUIStyle.get_active_modal_count() > 0):
		return true
	if GameState != null and GameState.is_pause_menu_open:
		return true
	return false


func is_dialogue_or_modal_blocking() -> bool:
	if movement_locked or is_grappling or is_sleeping:
		return true
	return is_external_ui_blocking()


func _physics_process(delta: float) -> void:
	_hover_time += delta
	sync_active_player_avatar()
	var ui_blocking := is_dialogue_or_modal_blocking()
	if ui_blocking or is_sitting or is_ice_sliding:
		_tap_time = 0.0
	if _sit_stand_cooldown > 0.0:
		_sit_stand_cooldown = maxf(0.0, _sit_stand_cooldown - delta)
	if _tether_active and not is_grappling:
		_tether_timer -= delta
		if _tether_timer <= 0.0:
			_tether_active = false
		queue_redraw()
	elif is_grappling or is_skimming:
		queue_redraw()

	# Standing up from a Bench whenever any movement key is pressed (blocked only by real dialogues/modals/cutscenes!)
	if is_sitting:
		velocity = Vector2.ZERO
		is_running = false
		if is_instance_valid(_interact_prompt_pill):
			_interact_prompt_pill.visible = false
		if can_stand_up_from_bench() and _read_move_input().length_squared() > 0.04:
			stand_up_from_bench()
			return
		if is_instance_valid(_char_sprite):
			_char_sprite.update_locomotion(facing_dir, false, false, delta)
		return

	# Update contextual interactable target & float [E] keycap cleanly ABOVE the object!
	if not is_instance_valid(_current_ray_target):
		_current_ray_target = null
	var detected: Object = get_detected_interactable()
	if not is_instance_valid(detected):
		detected = null
	if detected != _current_ray_target:
		_current_ray_target = detected
		contextual_interactable_changed.emit(_current_ray_target)
	if is_instance_valid(_interact_prompt_pill):
		var show_generic: bool = (
			not is_sitting
			and not is_sleeping
			and not ui_blocking
			and _current_ray_target != null
			and is_instance_valid(_current_ray_target)
			and _current_ray_target.has_method("interact")
			and not _current_ray_target.has_method("get_field_gear_prompt_info")
		)
		_interact_prompt_pill.visible = show_generic and (not use_3d_interact_prompt) and modulate.a > 0.05
		if _interact_prompt_pill.visible and _current_ray_target is Node2D:
			var t_pos := (_current_ray_target as Node2D).global_position
			var bob := sin(_hover_time * 5.0) * 2.4
			_interact_prompt_pill.global_position = t_pos + Vector2(-8.0, -28.0 + bob)

	if ui_blocking:
		velocity = Vector2.ZERO
		is_running = false
		if is_instance_valid(_char_sprite):
			_char_sprite.update_locomotion(facing_dir, false, false, delta)
		return

	if is_ice_sliding:
		is_running = false
		if is_instance_valid(_char_sprite):
			_char_sprite.position.y = 0.0
			_char_sprite.scale.y = 1.0
			_char_sprite.update_locomotion(facing_dir, false, false, delta)
		if breadcrumb_trail.is_empty() or global_position.distance_to(breadcrumb_trail[0]) >= maxf(2.0, breadcrumb_spacing_px):
			breadcrumb_trail.push_front(global_position)
			while breadcrumb_trail.size() > maxi(4, max_breadcrumbs):
				breadcrumb_trail.pop_back()
		return

	_sync_sneak_state()
	if _bike_hop_cooldown > 0.0:
		_bike_hop_cooldown = maxf(0.0, _bike_hop_cooldown - delta)
	if is_acro_hopping:
		_bike_hop_timer = maxf(0.0, _bike_hop_timer - delta)
		var hop_frac := clampf(1.0 - (_bike_hop_timer / ACRO_HOP_DURATION), 0.0, 1.0)
		bike_hop_height_m = sin(hop_frac * PI) * ACRO_HOP_HEIGHT_M
		if _bike_hop_timer <= 0.0:
			is_acro_hopping = false
			bike_hop_height_m = 0.0
	else:
		bike_hop_height_m = 0.0

	var dir := _read_move_input()
	# A short key press can begin and end between physics ticks. Give only
	# those taps a small step. A held direction takes over immediately.
	if dir.length_squared() > 0.01:
		_tap_time = 0.0
	elif _tap_time > 0.0:
		dir = _tap_direction
		_tap_time -= delta
	if is_riding_bike:
		is_running = true
		if dir.length_squared() > 0.01:
			set_facing(dir)
			var target_v := dir.normalized() * get_effective_move_speed()
			velocity = velocity.move_toward(target_v, BIKE_ACCEL_PX * delta)
		else:
			velocity = velocity.move_toward(Vector2.ZERO, BIKE_DECEL_PX * delta)
		if is_instance_valid(_char_sprite):
			_char_sprite.scale.y = 1.0
			_char_sprite.position.y = -bike_hop_height_m * 16.0
			_char_sprite.update_locomotion(facing_dir, velocity.length() > 8.0, true, delta, wheel_phase)
	elif dir.length_squared() > 0.01:
		set_facing(dir)
		is_running = _is_run_held()
		velocity = dir.normalized() * get_effective_move_speed()
		if is_skimming and is_instance_valid(_wake_particles):
			_wake_particles.direction = -facing_dir
		if is_instance_valid(_char_sprite):
			_char_sprite.position.y = 0.0
			_char_sprite.scale.y = 0.86 if is_sneaking else 1.0
			_char_sprite.update_locomotion(facing_dir, true, is_running, delta)
	else:
		is_running = false
		velocity = Vector2.ZERO
		if is_instance_valid(_char_sprite):
			_char_sprite.position.y = 0.0
			_char_sprite.scale.y = 0.86 if is_sneaking else 1.0
			_char_sprite.update_locomotion(facing_dir, false, false, delta)

	if _wall_bump_cooldown > 0.0:
		_wall_bump_cooldown = maxf(0.0, _wall_bump_cooldown - delta)

	var prev_pos := global_position
	move_and_slide()

	var moved_px := prev_pos.distance_to(global_position)
	if dir.length_squared() > 0.04 and get_slide_collision_count() > 0 and moved_px < 0.28:
		# Smooth Pokémon Gen 5-9 corner-slide assist so doorways & narrow paths never snag on 2px edges
		if _try_cardinal_corner_nudge(dir, delta):
			moved_px = prev_pos.distance_to(global_position)
		elif not is_sneaking and _wall_bump_cooldown <= 0.0:
			_wall_bump_cooldown = 0.46
			if AudioManager != null:
				AudioManager.play_world_sfx("wall_bump", "", -6.5)

	if moved_px > 0.01:
		if is_riding_bike and not is_acro_hopping:
			wheel_phase = fmod(wheel_phase + moved_px / 12.0, 4.0)
		var step_unit := maxf(4.0, step_distance_px)
		_step_dist_accum += moved_px
		if _step_dist_accum >= step_unit:
			var whole_steps := int(floor(_step_dist_accum / step_unit))
			_step_dist_accum -= float(whole_steps) * step_unit
			GameState.on_player_step(whole_steps)
			GameState.advance_field_item_steps(whole_steps)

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


func _try_cardinal_corner_nudge(dir: Vector2, delta: float) -> bool:
	## Smooth doorway/tree-gap corner assist: when walking cleanly along a cardinal axis and
	## clipping a corner edge, probe +/-6px sideways; if one side opens cleanly ahead, nudge smoothly!
	## Never slides away from NPCs, trainers, benches, counters, or other facing interactables!
	if is_sitting or is_sleeping or is_grappling or get_detected_interactable() != null:
		return false
	for ci in range(get_slide_collision_count()):
		var col_obj := get_slide_collision(ci).get_collider()
		if col_obj is CollisionObject2D and (((col_obj as CollisionObject2D).collision_layer & 4) != 0 or col_obj.has_method("interact")):
			return false
	var ax := absf(dir.x)
	var ay := absf(dir.y)
	var forward := Vector2.ZERO
	var perp := Vector2.ZERO
	if ax < 0.18 and ay > 0.4:
		forward = Vector2(0.0, signf(dir.y))
		perp = Vector2(1.0, 0.0)
	elif ay < 0.18 and ax > 0.4:
		forward = Vector2(signf(dir.x), 0.0)
		perp = Vector2(0.0, 1.0)
	else:
		return false
	var probe_side: float = 6.0
	var probe_fwd: float = 4.5
	var pos_clear := (not test_move(global_transform, perp * probe_side)) and (not test_move(global_transform.translated(perp * probe_side), forward * probe_fwd))
	var neg_clear := (not test_move(global_transform, -perp * probe_side)) and (not test_move(global_transform.translated(-perp * probe_side), forward * probe_fwd))
	if pos_clear == neg_clear:
		return false
	var nudge_dir := perp if pos_clear else -perp
	var step_len := clampf(get_effective_move_speed() * 0.65 * delta, 0.4, 2.6)
	var old_p := global_position
	move_and_collide(nudge_dir * step_len)
	return old_p.distance_to(global_position) > 0.15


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


func _input(event: InputEvent) -> void:
	# Handle standing up from a Bench in _input() BEFORE Control focus can swallow Space/Enter/E/Esc/WASD!
	if not is_sitting or not can_stand_up_from_bench():
		return
	var want_stand: bool = (
		event.is_action_pressed("ui_accept")
		or event.is_action_pressed("ui_cancel")
		or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
		or event.is_action_pressed("ui_up")
		or event.is_action_pressed("ui_down")
		or event.is_action_pressed("ui_left")
		or event.is_action_pressed("ui_right")
		or (InputMap.has_action("move_up") and event.is_action_pressed("move_up"))
		or (InputMap.has_action("move_down") and event.is_action_pressed("move_down"))
		or (InputMap.has_action("move_left") and event.is_action_pressed("move_left"))
		or (InputMap.has_action("move_right") and event.is_action_pressed("move_right"))
	)
	if not want_stand and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			want_stand = k.keycode in [
				KEY_E, KEY_Z, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE,
				KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT,
			]
	if not want_stand and event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed and jb.button_index in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			want_stand = true
	if want_stand:
		stand_up_from_bench()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if is_sitting:
		return
	if is_dialogue_or_modal_blocking():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		for direction in ["up", "down", "left", "right"]:
			var action := "move_" + str(direction)
			if event.is_action_pressed("ui_" + str(direction)) or (InputMap.has_action(action) and event.is_action_pressed(action)):
				_tap_direction = {"up":Vector2.UP, "down":Vector2.DOWN, "left":Vector2.LEFT, "right":Vector2.RIGHT}[direction]
				_tap_time = 0.12 if is_riding_bike else 0.075
				break
	var pressed := event.is_action_pressed("ui_accept")
	if not pressed and InputMap.has_action("interact"):
		pressed = event.is_action_pressed("interact")
	if not pressed and event is InputEventKey:
		var k := event as InputEventKey
		pressed = k.pressed and not k.echo and (k.keycode == KEY_E or k.keycode == KEY_Z)
	# [B] / Gamepad [Y] Quick-Toggle Folding Paleo-Bicycle, [Space]/[A]/[RB] Acro Hop on Bike, [F]/[RB] Fish, [G]/[LB] Mount!
	if InputMap.has_action("bike_toggle") and event.is_action_pressed("bike_toggle"):
		var bike_res_act := toggle_bicycle()
		if bool(bike_res_act.get("ok", false)) or str(bike_res_act.get("reason", "")) == "indoors":
			get_viewport().set_input_as_handled()
			return
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			if jb.button_index == JOY_BUTTON_Y:
				var bike_res_pad := toggle_bicycle()
				if bool(bike_res_pad.get("ok", false)) or str(bike_res_pad.get("reason", "")) == "indoors":
					get_viewport().set_input_as_handled()
					return
			elif jb.button_index == JOY_BUTTON_X:
				# Use Registered Key Item on Gamepad [X] so [BACK / View / Select] stays dedicated to World Map!
				use_registered_key_item()
				get_viewport().set_input_as_handled()
				return
			elif jb.button_index == JOY_BUTTON_LEFT_SHOULDER:
				if MountSystem.has_mount_whistle():
					MountSystem.cycle_mount(self, false)
					get_viewport().set_input_as_handled()
					return
			elif jb.button_index == JOY_BUTTON_RIGHT_SHOULDER:
				if is_riding_bike and trigger_acro_hop():
					get_viewport().set_input_as_handled()
					return
				if _trigger_zone_fishing(""):
					get_viewport().set_input_as_handled()
					return
				if ChallengerBeacon.has_beacon():
					var bz_pad := _find_parent_overworld_zone()
					if bz_pad != null:
						ChallengerBeacon.activate_in_zone(bz_pad, self)
						get_viewport().set_input_as_handled()
						return
	if event is InputEventKey:
		var fk := event as InputEventKey
		if fk.pressed and not fk.echo:
			if fk.keycode == KEY_B:
				var bike_res := toggle_bicycle()
				if bool(bike_res.get("ok", false)) or str(bike_res.get("reason", "")) == "indoors":
					get_viewport().set_input_as_handled()
					return
			elif fk.keycode == KEY_SPACE and is_riding_bike:
				if trigger_acro_hop():
					get_viewport().set_input_as_handled()
					return
			elif fk.keycode == KEY_F:
				if _trigger_zone_fishing(""):
					get_viewport().set_input_as_handled()
					return
			elif fk.keycode == KEY_V:
				if ChallengerBeacon.has_beacon():
					var bz := _find_parent_overworld_zone()
					if bz != null:
						ChallengerBeacon.activate_in_zone(bz, self)
						get_viewport().set_input_as_handled()
						return
			elif fk.keycode == KEY_G:
				if MountSystem.has_mount_whistle():
					MountSystem.cycle_mount(self, false)
					get_viewport().set_input_as_handled()
					return
			elif fk.keycode == KEY_Y:
				use_registered_key_item()
				get_viewport().set_input_as_handled()
				return
			elif fk.keycode == KEY_CAPSLOCK:
				if GameState != null and bool(GameState.get_flag("has_running_shoes", false)) and TrainerSettings != null:
					var now_on := TrainerSettings.toggle_auto_run(true)
					if AudioManager != null:
						AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
					_show_indoor_bike_toast("Running Shoes: AUTO-RUN %s (hold Shift to %s)" % ["ON" if now_on else "OFF", "walk" if now_on else "run"])
					get_viewport().set_input_as_handled()
					return
	if pressed:
		if MesozoicUIStyle != null and MesozoicUIStyle.was_dialogue_just_closed(180):
			get_viewport().set_input_as_handled()
			return
		if try_interact():
			if is_inside_tree() and get_viewport() != null:
				get_viewport().set_input_as_handled()
		elif is_riding_bike and trigger_acro_hop():
			if is_inside_tree() and get_viewport() != null:
				get_viewport().set_input_as_handled()


func _find_parent_overworld_zone() -> Node:
	var cur := get_parent()
	while cur != null:
		if cur.is_in_group("overworld_zones"):
			return cur
		cur = cur.get_parent()
	return null


func is_facing_water_tile() -> bool:
	## True only when outdoors and directly facing an adjacent water tile / pier edge.
	if is_in_indoor_scene():
		return false

	var z := _find_parent_overworld_zone()
	if z == null:
		return false

	var dir: Vector2 = facing_dir.normalized() if facing_dir.length_squared() > 0.01 else Vector2.DOWN
	if z.has_method("is_point_over_water"):
		for dist in [12.0, 18.0, 24.0]:
			var probe: Vector2 = global_position + dir * dist
			if bool(z.call("is_point_over_water", probe)):
				return true
		return false

	if z.has_method("get_fishing_water_point"):
		var wp: Variant = z.call("get_fishing_water_point", self)
		return wp is Vector2 and (wp as Vector2).is_finite()
	return false



func can_fish_facing_water() -> bool:
	## True only when the player owns an Amber Rod AND is directly facing a water tile.
	if GameState == null or not GameState.has_fishing_rod():
		return false

	return is_facing_water_tile()


func use_registered_key_item() -> Dictionary:
	## Authentic Pokémon Registered Key Item quick-use ([Y] / Gamepad [Select/View] — zero [R] Gym/POI conflict!).
	if is_dialogue_or_modal_blocking() or is_sitting or is_sleeping or is_grappling:
		return { "ok": false, "reason": "busy" }
	var reg_id: String = GameState.registered_key_item.strip_edges().to_lower() if GameState != null else ""
	if reg_id.is_empty():
		var msg := "No Key Item registered! Open Bag -> Key Items to Register one for [Y]."
		if AudioManager != null:
			AudioManager.play_sfx("ui_cursor", 0.0, -5.0)
		_show_indoor_bike_toast(msg)
		var res_empty := { "ok": false, "reason": "unregistered", "message": msg }
		registered_key_item_used.emit("", res_empty)
		return res_empty
	var result: Dictionary = { "ok": false, "item_id": reg_id }
	match reg_id:
		"running_shoes":
			if GameState != null and bool(GameState.get_flag("has_running_shoes", false)) and TrainerSettings != null:
				var now_on := TrainerSettings.toggle_auto_run(true)
				if AudioManager != null:
					AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
				_show_indoor_bike_toast("Running Shoes: AUTO-RUN %s (hold Shift to %s)" % ["ON" if now_on else "OFF", "walk" if now_on else "run"])
				result = { "ok": true, "reason": "auto_run_toggled", "auto_run": now_on }
			else:
				result = { "ok": false, "reason": "no_shoes" }
		"bicycle":
			result = toggle_bicycle()
		"old_paleo_rod", "good_paleo_rod", "super_paleo_rod":
			if is_in_indoor_scene():
				if GagEncounterManager != null:
					result = GagEncounterManager.check_indoor_item_guard(reg_id, self, true)
				else:
					_show_indoor_bike_toast(INDOOR_BIKE_DENY_MSG)
					result = { "ok": false, "reason": "indoors" }
			elif _trigger_zone_fishing(reg_id):
				result = { "ok": true, "reason": "casting", "item_id": reg_id }
			else:
				var r_name := reg_id.replace("_", " ").capitalize()
				_show_indoor_bike_toast("Face water or a pier edge to cast your %s!" % r_name)
				result = { "ok": false, "reason": "no_water", "item_id": reg_id }
		"bone_flute":
			result = use_bone_flute()
		"challenger_beacon":
			if is_in_indoor_scene():
				_show_indoor_bike_toast("Step outdoors onto a route to use the Challenger Beacon!")
				result = { "ok": false, "reason": "indoors" }
			elif ChallengerBeacon.has_beacon():
				var bz := _find_parent_overworld_zone()
				if bz != null:
					result = ChallengerBeacon.activate_in_zone(bz, self)
					if not bool(result.get("ok", false)):
						if AudioManager != null:
							AudioManager.play_ui_sfx("cancel")
						_show_indoor_bike_toast(str(result.get("message", "Challenger Beacon is still charging!")))
				else:
					_show_indoor_bike_toast("Step outdoors onto a route to use the Challenger Beacon!")
					result = { "ok": false, "reason": "no_zone" }
		"mount_whistle":
			if is_in_indoor_scene():
				_show_indoor_bike_toast("You can't summon a Prehistoric Mount indoors!")
				result = { "ok": false, "reason": "indoors" }
			elif MountSystem.has_mount_whistle():
				result = MountSystem.cycle_mount(self, false)
				if bool(result.get("ok", false)):
					var m_disp := str(result.get("display_name", ""))
					if not m_disp.is_empty():
						_show_indoor_bike_toast("Summoned %s!" % m_disp)
					else:
						_show_indoor_bike_toast("Dismounted Prehistoric Mount.")
				else:
					if AudioManager != null:
						AudioManager.play_ui_sfx("cancel")
					_show_indoor_bike_toast("Unlock a Prehistoric Mount by clearing Warden Trials first!")
		"cosmic_meteorite":
			if GameState != null and GameState.has_cosmic_meteorite() and GameState.find_party_deoxys_index() >= 0:
				var modal_ps := load("res://ui/DeoxysFormModal.tscn") as PackedScene
				if modal_ps != null:
					var modal := modal_ps.instantiate() as DeoxysFormModal
					modal.configure(GameState.find_party_deoxys_index(), "COSMIC METEORITE · QUICK USE", true)
					var host: Node = get_tree().current_scene if get_tree() != null else self
					host.add_child(modal)
					result = { "ok": true, "reason": "opened_modal" }
			else:
				_show_indoor_bike_toast("Place Deoxys in your active party to resonate with the Cosmic Meteorite!")
				result = { "ok": false, "reason": "no_deoxys" }
		_:
			var disp := reg_id.replace("_", " ").capitalize()
			_show_indoor_bike_toast("%s is ready and active in your Key Items!" % disp)
			result = { "ok": true, "reason": "passive", "item_id": reg_id }
	registered_key_item_used.emit(reg_id, result)
	return result


func _on_overworld_poison_tick(_party_idx: int, mon_name: String, _new_hp: int, cured_at_one_hp: bool) -> void:
	if not is_inside_tree():
		return
	# Subtle Gen 4/5 BW2 purple poison pulse flash on the screen edges
	var fl := CanvasLayer.new()
	fl.name = "OverworldPoisonPulseLayer"
	fl.layer = 64
	add_child(fl)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.color = Color(0.56, 0.16, 0.78, 0.24)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fl.add_child(rect)
	var tw := fl.create_tween()
	tw.tween_property(rect, "color:a", 0.0, 0.28)
	tw.tween_callback(fl.queue_free)
	if cured_at_one_hp:
		if AudioManager != null:
			AudioManager.play_sfx("stat_up", 0.02, -4.0)
		_show_indoor_bike_toast("%s survived the poisoning! The poison faded away!" % mon_name.to_upper())


func use_bone_flute() -> Dictionary:
	if GameState == null or not GameState.has_bone_flute():
		return { "ok": false, "reason": "no_bone_flute", "message": "You don't have a Bone Flute." }
	if is_in_indoor_scene():
		var msg := INDOOR_BIKE_DENY_MSG
		if GagEncounterManager != null:
			var g_res := GagEncounterManager.check_indoor_item_guard("bone_flute", self, true)
			msg = str(g_res.get("message", INDOOR_BIKE_DENY_MSG))
		return { "ok": false, "reason": "indoors", "message": msg }
	if AudioManager != null:
		AudioManager.play_sfx("shiny_chime", 0.02, -2.0)
	_show_indoor_bike_toast("You played a resonant prehistoric melody on the Bone Flute! ♪")
	return { "ok": true, "reason": "played", "message": "A warm prehistoric melody echoed across the Basin!" }


func _trigger_zone_fishing(rod_id: String = "") -> bool:
	if is_in_indoor_scene():
		if GagEncounterManager != null:
			GagEncounterManager.check_indoor_item_guard(rod_id if not rod_id.is_empty() else "old_paleo_rod", self, true)
		return false

	var z := _find_parent_overworld_zone()
	if z != null and z.has_method("try_start_fishing_from_player"):
		var res: Variant = z.call("try_start_fishing_from_player", self, rod_id)
		return res is Dictionary and (bool((res as Dictionary).get("ok", false)) or str((res as Dictionary).get("reason", "")) == "no_rod")
	return false



func try_interact() -> bool:
	if is_dialogue_or_modal_blocking() or is_sitting:
		return false

	var collider: Object = get_detected_interactable()
	if collider != null and is_instance_valid(collider) and collider.has_method("interact"):
		collider.call("interact", self)
		interacted_with.emit(collider)
		return true
	# Pressing [E] while facing any water tile casts your Amber Rod immediately if owned,
	# or displays the Old Angler dock hint if you haven't received a rod yet!
	var z := _find_parent_overworld_zone()
	if z != null and z.has_method("get_fishing_water_point"):
		var wp: Variant = z.call("get_fishing_water_point", self)
		if wp is Vector2 and (wp as Vector2).is_finite():
			if GameState != null and GameState.has_fishing_rod():
				if _trigger_zone_fishing(""):
					return true
			else:
				if z.has_method("show_water_no_rod_hint"):
					z.call("show_water_no_rod_hint")
					return true
	return false


func show_pixel_emote(emote_kind: String = "exclamation", duration_sec: float = 0.55) -> Node:
	if SyndicateStoryDirector != null:
		return SyndicateStoryDirector._spawn_pixel_emote(self, emote_kind, duration_sec)
	return null
