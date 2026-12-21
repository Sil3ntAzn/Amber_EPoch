class_name BenchInteractable
extends StaticBody2D

## Pokémon X/Y & Scarlet-style Interactive Wooden Bench (overworld & indoor seating).
##  - Solid Layer-2 StaticBody2D collider while vacant.
##  - [E] hops OverworldPlayer smoothly onto the seat facing away from the backrest,
##    calls OverworldFollowerDinosaur to sit/idle happily beside the bench,
##    and smoothly zooms the camera -0.8m closer over 0.6s.
##  - Pressing [E] or any movement key (WASD / Arrows) hops the player safely back
##    onto the clear path in front of the bench BEFORE re-enabling bench collision,
##    guaranteeing the player can never get trapped inside the bench collider.

signal player_sat_down(bench: BenchInteractable, player: OverworldPlayer)
signal player_stood_up(bench: BenchInteractable)

@export var bench_id: String = ""
@export var bench_size: Vector2 = Vector2(24.0, 10.0)
@export var seat_facing: Vector2 = Vector2.DOWN
@export var seat_offset: Vector2 = Vector2(0.0, -1.0)
@export var stand_up_offset: Vector2 = Vector2(0.0, 16.0)
@export var follower_seat_offset: Vector2 = Vector2(20.0, 4.0)
@export var draw_2d_bench: bool = false

var _col: CollisionShape2D = null
var is_occupied: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 2
	collision_mask = 0
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("benches"):
		add_to_group("benches")
	_ensure_collider()


func _ensure_collider() -> void:
	_col = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _col == null:
		_col = CollisionShape2D.new()
		_col.name = "CollisionShape2D"
		var shape := RectangleShape2D.new()
		shape.size = bench_size
		_col.shape = shape
		add_child(_col)


func get_seat_world_pos() -> Vector2:
	return global_position + seat_offset


func get_safe_dismount_world_pos() -> Vector2:
	# Always place dismount strictly OUTSIDE bench_size half-extents + player collider half-size (6px) + safety margin
	var dir := stand_up_offset.normalized() if stand_up_offset.length_squared() > 0.01 else (seat_facing.normalized() if seat_facing.length_squared() > 0.01 else Vector2.DOWN)
	var min_clear := maxf(bench_size.y * 0.5 + 12.0, stand_up_offset.length())
	if absf(dir.x) > absf(dir.y):
		min_clear = maxf(bench_size.x * 0.5 + 12.0, stand_up_offset.length())
	return global_position + dir * min_clear


func get_bench_world_rect() -> Rect2:
	return Rect2(global_position - bench_size * 0.5, bench_size)


func interact(player: OverworldPlayer = null) -> void:
	if player == null or not is_instance_valid(player):
		return
	if is_occupied or player.is_sitting or player.is_sleeping:
		return
	if player.has_method("can_start_bench_sit") and not player.can_start_bench_sit():
		return

	is_occupied = true
	# Temporarily disable bench collider while seated so hop-on and hop-off never clip or trap!
	if is_instance_valid(_col):
		_col.set_deferred("disabled", true)
		_col.disabled = true

	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)

	var dismount_pos := get_safe_dismount_world_pos()
	var seat_pos := get_seat_world_pos()
	var fol_pos := global_position + follower_seat_offset
	var face_d := seat_facing.normalized() if seat_facing.length_squared() > 0.01 else Vector2.DOWN

	player_sat_down.emit(self, player)
	player.start_bench_sit(self, seat_pos, face_d, dismount_pos, fol_pos)


func on_player_stood_up(player: OverworldPlayer = null) -> void:
	# Guarantee the player is cleanly outside our collider before re-enabling it!
	if player != null and is_instance_valid(player):
		if get_bench_world_rect().grow(6.5).has_point(player.global_position):
			player.global_position = get_safe_dismount_world_pos()
	is_occupied = false
	if is_instance_valid(_col):
		_col.set_deferred("disabled", false)
		_col.disabled = false
	player_stood_up.emit(self)


func _draw() -> void:
	if not draw_2d_bench:
		return
	var hw := bench_size.x * 0.5
	var hh := bench_size.y * 0.5
	# Grounded contact shadow
	draw_rect(Rect2(-hw - 1.0, -hh + 2.0, bench_size.x + 2.0, bench_size.y), Color(0.03, 0.04, 0.06, 0.36), true)
	# Warm cedar slats + dark wrought-iron armrests
	draw_rect(Rect2(-hw, -hh, bench_size.x, bench_size.y), Color(0.18, 0.11, 0.06), true)
	draw_rect(Rect2(-hw + 1.0, -hh + 1.0, bench_size.x - 2.0, bench_size.y - 2.0), Color(0.56, 0.36, 0.19), true)
	draw_line(Vector2(-hw + 1.0, 0.0), Vector2(hw - 1.0, 0.0), Color(0.32, 0.20, 0.10), 1.0)
	draw_rect(Rect2(-hw - 0.5, -hh, 2.5, bench_size.y), Color(0.20, 0.22, 0.28), true)
	draw_rect(Rect2(hw - 2.0, -hh, 2.5, bench_size.y), Color(0.20, 0.22, 0.28), true)
