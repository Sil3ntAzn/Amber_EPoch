class_name OverworldFollowerDinosaur
extends Node2D

## Overworld companion dinosaur synced live to GameState.party_changed & party_evolved.
## Automatically updates species sprite, shiny tint/shimmer, and smoothly follows
## OverworldPlayer's breadcrumb trail.

signal follower_synced(species_id: String, is_shiny: bool)
signal orb_recall_changed(is_in_orb: bool)

@export var player_path: NodePath
@export var follow_distance_px: float = 20.0
@export var follow_speed: float = 110.0

var species_id: String = ""
var is_shiny: bool = false
var is_recalled_in_orb: bool = false

var _player: Node2D = null
var _sprite: Sprite2D = null
var _target_sprite_scale: float = 0.42
var _bob_time: float = 0.0
var _orb_anim_t: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("overworld_followers"):
		add_to_group("overworld_followers")

	_sprite = Sprite2D.new()
	_sprite.name = "FollowerSprite"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(0.42, 0.42)
	add_child(_sprite)

	_resolve_player()
	if not GameState.party_changed.is_connected(_on_party_changed):
		GameState.party_changed.connect(_on_party_changed)
	if not GameState.party_evolved.is_connected(_on_party_evolved):
		GameState.party_evolved.connect(_on_party_evolved)

	sync_with_lead_party_member()
	teleport_to_player()


func set_orb_recall_mode(recalled: bool) -> void:
	if is_recalled_in_orb == recalled:
		return
	is_recalled_in_orb = recalled
	if is_instance_valid(_sprite):
		_sprite.visible = not recalled
		if not recalled:
			_sprite.scale = Vector2(0.14, 0.14)
			var pop := create_tween()
			pop.tween_property(_sprite, "scale", Vector2(_target_sprite_scale, _target_sprite_scale), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	orb_recall_changed.emit(is_recalled_in_orb)
	queue_redraw()


func _exit_tree() -> void:
	if GameState.party_changed.is_connected(_on_party_changed):
		GameState.party_changed.disconnect(_on_party_changed)
	if GameState.party_evolved.is_connected(_on_party_evolved):
		GameState.party_evolved.disconnect(_on_party_evolved)


func _resolve_player() -> void:
	if not player_path.is_empty():
		var node := get_node_or_null(player_path)
		if node is Node2D:
			_player = node as Node2D
			return
	if is_inside_tree() and get_tree() != null:
		var found := get_tree().get_first_node_in_group("player")
		if found is Node2D:
			_player = found as Node2D


func _on_party_changed() -> void:
	sync_with_lead_party_member()


func _on_party_evolved(_party_index: int, _old_species_id: String, _new_species_id: String) -> void:
	sync_with_lead_party_member()


func _get_lead_member() -> Dictionary:
	if GameState.party.is_empty():
		return {}
	for member in GameState.party:
		if bool(member.get("is_egg", false)):
			continue
		if int(member.get("hp", 0)) > 0:
			return member
	for member in GameState.party:
		if not bool(member.get("is_egg", false)):
			return member
	return {}


func sync_with_lead_party_member() -> void:
	var lead := _get_lead_member()
	if lead.is_empty():
		species_id = ""
		is_shiny = false
		visible = false
		follower_synced.emit("", false)
		return

	visible = true
	species_id = str(lead.get("species_id", "kindlony")).strip_edges().to_lower()
	is_shiny = bool(lead.get("is_shiny", lead.get("shiny", false)))

	if is_instance_valid(_sprite):
		FusionSpriteBuilder.apply_creature_visual(_sprite, lead)
		var f_tex := _sprite.texture
		var max_dim := maxf(float(f_tex.get_width()), float(f_tex.get_height())) if f_tex != null else 64.0
		_target_sprite_scale = clampf(28.0 / maxf(1.0, max_dim), 0.20, 0.55)
		_sprite.scale = Vector2(_target_sprite_scale, _target_sprite_scale)

	follower_synced.emit(species_id, is_shiny)
	queue_redraw()


func teleport_to_player() -> void:
	if not is_instance_valid(_player):
		_resolve_player()
	if not is_instance_valid(_player):
		return
	var facing := Vector2.DOWN
	if "facing_dir" in _player:
		var f_val: Variant = _player.get("facing_dir")
		if f_val is Vector2 and (f_val as Vector2).length_squared() > 0.01:
			facing = (f_val as Vector2).normalized()
	global_position = _player.global_position - facing * follow_distance_px


func _physics_process(delta: float) -> void:
	if not visible:
		return
	if not is_instance_valid(_player):
		_resolve_player()
	if not is_instance_valid(_player):
		return

	var eff_speed: float = follow_speed * (1.30 if is_recalled_in_orb else 1.0)
	var target_pos: Vector2 = _pick_breadcrumb_target()
	var to_target: Vector2 = target_pos - global_position
	var dist: float = to_target.length()
	if dist > 1.5:
		var step: float = minf(dist, eff_speed * delta)
		global_position += to_target.normalized() * step
		_bob_time += delta * 9.0
		if is_instance_valid(_sprite) and not is_recalled_in_orb:
			_sprite.position.y = -absf(sin(_bob_time)) * 3.0
			if absf(to_target.x) > 0.5:
				_sprite.flip_h = to_target.x < 0.0
	elif is_instance_valid(_sprite) and not is_recalled_in_orb:
		_sprite.position.y = move_toward(_sprite.position.y, 0.0, delta * 24.0)

	if is_recalled_in_orb:
		_orb_anim_t += delta
		queue_redraw()


func _draw() -> void:
	if not visible:
		return
	if not is_recalled_in_orb:
		# Crisp Gen 5 grounded contact shadow beneath the follower dinosaur
		var pts := PackedVector2Array()
		for i in range(16):
			var ang := float(i) * TAU / 16.0
			pts.append(Vector2(cos(ang) * 9.0, 9.0 + sin(ang) * 3.2))
		draw_colored_polygon(pts, Color(0.02, 0.04, 0.08, 0.42))
		return
	var bob_y: float = -6.0 + sin(_orb_anim_t * 5.2) * 2.5
	var center := Vector2(0.0, bob_y)
	# Floating translucent Amber-Tech Orb trailing behind the hovering player
	draw_circle(Vector2(0.0, 4.0), 5.0, Color(0.02, 0.04, 0.07, 0.35))
	draw_circle(center, 6.0, Color(1.0, 0.72, 0.22, 0.72))
	draw_circle(center, 3.2, Color(1.0, 0.94, 0.64, 0.92))
	draw_arc(center, 7.8, _orb_anim_t * 2.8, _orb_anim_t * 2.8 + PI * 1.4, 20, Color(0.22, 0.94, 1.0, 0.88), 1.4)


func _pick_breadcrumb_target() -> Vector2:
	if _player is OverworldPlayer:
		var trail: Array[Vector2] = (_player as OverworldPlayer).breadcrumb_trail
		var accum: float = 0.0
		for i in range(trail.size() - 1):
			accum += trail[i].distance_to(trail[i + 1])
			if accum >= follow_distance_px:
				return trail[i + 1]
		if not trail.is_empty():
			return trail[trail.size() - 1]
	return _player.global_position - Vector2(0.0, follow_distance_px)
