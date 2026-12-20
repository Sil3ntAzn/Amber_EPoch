class_name TownAmbientDino
extends AmbientTownCreature

## Lightweight Roaming / Living Overworld Dinosaur (res://overworld/town_ambient_dino.gd).
## Extends AmbientTownCreature so it integrates seamlessly with both 2D OverworldZone2D towns
## and 3D HD2DOverworldStage vertical-slice towns, enforces building-roof exclusion checks,
## walks 2-4 non-blocking waypoints with playful pixel hops, and yields/chirps cleanly when
## OverworldPlayer approaches or interacts ([E]).

@export_group("Patrol & Playful Motion")
@export var patrol_waypoints: PackedVector2Array = PackedVector2Array()
@export var stroll_speed_px: float = 22.0
@export var idle_pause_min: float = 1.4
@export var idle_pause_max: float = 3.0
@export var yield_radius_px: float = 30.0
@export var play_dart_mode: bool = false

var is_moving: bool = false
var _wp_idx: int = 0
var _pause_t: float = 0.6
var _hop_t: float = 0.0
var _rng := RandomNumberGenerator.new()
var _zone_ref: OverworldZone2D = null
var _waypoints_checked: bool = false


func _ready() -> void:
	z_index = 0
	super._ready()
	_rng.seed = absi((species_id + name + str(int(position.x))).hash()) + 7919
	_pause_t = _rng.randf_range(0.3, idle_pause_min)
	if patrol_waypoints.is_empty():
		patrol_waypoints = PackedVector2Array([position])
	_zone_ref = _find_owner_zone()
	if _zone_ref != null and _zone_ref.is_node_ready():
		validate_patrol_waypoints(_zone_ref)


func validate_patrol_waypoints(zone: OverworldZone2D = null) -> bool:
	var z: OverworldZone2D = zone if is_instance_valid(zone) else _find_owner_zone()
	_zone_ref = z
	validate_and_relocate_spawn(z)
	if z == null:
		return true
	var clean := PackedVector2Array()
	for wp in patrol_waypoints:
		var pt := wp
		if z.is_point_blocked_for_creature_spawn(pt, self, 8.0):
			pt = z.find_nearest_walkable_ground_pos(pt, self)
		if clean.is_empty() or clean[clean.size() - 1].distance_to(pt) > 6.0:
			clean.append(pt)
	if clean.is_empty():
		clean.append(position)
	patrol_waypoints = clean
	_wp_idx = clampi(_wp_idx, 0, maxi(0, patrol_waypoints.size() - 1))
	_waypoints_checked = true
	return true


func _process(delta: float) -> void:
	_hop_t += delta
	if _zone_ref == null:
		_zone_ref = _find_owner_zone()
	if not _waypoints_checked and _zone_ref != null and _zone_ref.is_node_ready():
		validate_patrol_waypoints(_zone_ref)

	var p_node: OverworldPlayer = _zone_ref.player if is_instance_valid(_zone_ref) else null
	var paused_by_ui: bool = (
		(GameState != null and GameState.is_pause_menu_open)
		or MesozoicUIStyle.is_any_dialogue_open()
	)
	var player_near := is_instance_valid(p_node) and position.distance_to(p_node.global_position) <= yield_radius_px

	if behavior == "nap" or patrol_waypoints.size() <= 1 or paused_by_ui or player_near:
		is_moving = false
		if player_near and is_instance_valid(p_node):
			facing_flip_h = (p_node.global_position.x - position.x) > 0.0
		_update_2d_visual_motion()
		return

	if _pause_t > 0.0:
		_pause_t -= delta
		is_moving = false
		_update_2d_visual_motion()
		return

	var target := patrol_waypoints[_wp_idx]
	var diff := target - position
	var dist := diff.length()
	if dist <= 3.0:
		position = target
		_wp_idx = (_wp_idx + 1) % patrol_waypoints.size()
		_pause_t = _rng.randf_range(0.45 if play_dart_mode else idle_pause_min, 1.1 if play_dart_mode else idle_pause_max)
		is_moving = false
		_update_2d_visual_motion()
		return

	var dir := diff / maxf(0.001, dist)
	var spd := stroll_speed_px * (1.45 if play_dart_mode else 1.0)
	var next_pos := position + dir * minf(dist, spd * delta)
	if is_instance_valid(_zone_ref) and _zone_ref.is_point_blocked_for_creature_spawn(next_pos, self, 4.0):
		_wp_idx = (_wp_idx + 1) % patrol_waypoints.size()
		_pause_t = 0.9
		is_moving = false
		_update_2d_visual_motion()
		return

	position = next_pos
	if absf(dir.x) > 0.08:
		facing_flip_h = dir.x > 0.0
	is_moving = true
	_update_2d_visual_motion()


func _update_2d_visual_motion() -> void:
	if not is_instance_valid(_sprite_2d):
		return
	_sprite_2d.flip_h = facing_flip_h
	if behavior == "nap":
		var br := 1.0 + sin(_hop_t * 2.4) * 0.05
		_sprite_2d.scale = Vector2(_base_scale_2d.x * (1.0 + (1.0 - br) * 0.5), _base_scale_2d.y * br)
		_sprite_2d.position.y = _base_y_2d
	elif is_moving:
		var hop := absf(sin(_hop_t * (10.5 if play_dart_mode else 7.5))) * (3.6 if play_dart_mode else 2.2)
		_sprite_2d.scale = _base_scale_2d
		_sprite_2d.position.y = _base_y_2d - hop
	else:
		var idle_bob := maxf(0.0, sin(_hop_t * 3.4)) * 1.1
		_sprite_2d.scale = _base_scale_2d
		_sprite_2d.position.y = _base_y_2d - idle_bob
