class_name BeastBoostAura
extends Node2D

## Persistent Nearest-Neighbor Orbiting Stack Aura (res://scripts/battle/beast_boost_aura.gd)
##
## Attached as a lightweight child `BeastBoostAura` on any battler empowered by Beast Boost.
## Orbits clamp(stack_count, 1, 3) crisp 5x5 pixel stars in the boosted stat's accent color,
## quantized to exact integer pixel coordinates until the battler switches out or faints.

var stack_count: int = 1
var accent_color: Color = Color("#E040FB")
var orbit_radius_x: float = 22.0
var orbit_radius_y: float = 10.0
var orbit_speed: float = 2.8
var _angle: float = 0.0
var _stars: Array[Sprite2D] = []
var _star_tex: ImageTexture = null
var _overlay_layer: CanvasLayer = null
var _overlay_anchor: Node2D = null
var _tracked_arena: Node = null
var _tracked_is_player: bool = true
var _fallback_screen_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	name = "BeastBoostAura"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 6
	_rebuild_stars()


func bind_screen_tracker(arena: Node, is_player_side: bool, initial_screen_pos: Vector2) -> void:
	## Mounts a self-owned CanvasLayer (layer 29) so the orbiting 5x5 pixel stars render
	## crisply over the HD-2D 3D battle stage (bypassing Hidden2DBattlers modulate.a = 0)
	## and automatically free cleanly when this BeastBoostAura node is freed!
	_tracked_arena = arena
	_tracked_is_player = is_player_side
	_fallback_screen_pos = initial_screen_pos.round()
	if not is_instance_valid(_overlay_layer):
		_overlay_layer = CanvasLayer.new()
		_overlay_layer.name = "BeastBoostAuraLayer"
		_overlay_layer.layer = 29
		add_child(_overlay_layer)
		_overlay_anchor = Node2D.new()
		_overlay_anchor.name = "BeastBoostAuraAnchor"
		_overlay_anchor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_overlay_anchor.position = _fallback_screen_pos
		_overlay_layer.add_child(_overlay_anchor)
	_sync_anchor_position()
	_rebuild_stars()


func configure(p_accent: Color, p_stacks: int) -> void:
	accent_color = p_accent
	stack_count = clampi(p_stacks, 1, 3)
	_rebuild_stars()


func get_star_sprites() -> Array[Sprite2D]:
	return _stars


func _build_star_5x5() -> ImageTexture:
	var img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var core := Color("#FFFCE0")
	var rim := accent_color
	var dark := Color("#160E20")
	# Crisp 5x5 4-point pixel star silhouette with 1px dark contrast corners
	img.set_pixel(2, 0, rim)
	img.set_pixel(2, 4, rim)
	img.set_pixel(0, 2, rim)
	img.set_pixel(4, 2, rim)
	img.set_pixel(2, 1, rim.lightened(0.25))
	img.set_pixel(2, 3, rim.lightened(0.25))
	img.set_pixel(1, 2, rim.lightened(0.25))
	img.set_pixel(3, 2, rim.lightened(0.25))
	img.set_pixel(1, 1, dark)
	img.set_pixel(3, 1, dark)
	img.set_pixel(1, 3, dark)
	img.set_pixel(3, 3, dark)
	img.set_pixel(2, 2, core)
	return ImageTexture.create_from_image(img)


func _rebuild_stars() -> void:
	for s in _stars:
		if is_instance_valid(s):
			s.queue_free()
	_stars.clear()
	_star_tex = _build_star_5x5()
	var host_parent: Node2D = _overlay_anchor if is_instance_valid(_overlay_anchor) else self
	for i in range(stack_count):
		var sp := Sprite2D.new()
		sp.name = "BeastBoostStar_%d" % i
		sp.texture = _star_tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.centered = true
		host_parent.add_child(sp)
		_stars.append(sp)
	_update_star_positions()


func _sync_anchor_position() -> void:
	if not is_instance_valid(_overlay_anchor):
		return
	var scr := _fallback_screen_pos
	if is_instance_valid(_tracked_arena):
		var stg: Object = _tracked_arena.get("hd2d_stage")
		var eng: Object = _tracked_arena.get("pb_engine")
		if is_instance_valid(stg) and is_instance_valid(eng) and stg.has_method("project_fighter_screen_pos"):
			var xz: Vector2 = eng.get("player_pos") if _tracked_is_player else eng.get("enemy_pos")
			scr = (stg.call("project_fighter_screen_pos", xz, 0.85) as Vector2).round()
	_overlay_anchor.position = scr


func _process(delta: float) -> void:
	_angle = fmod(_angle + delta * orbit_speed, TAU)
	_sync_anchor_position()
	_update_star_positions()


func _update_star_positions() -> void:
	var n := maxi(1, _stars.size())
	for i in range(_stars.size()):
		var sp := _stars[i]
		if not is_instance_valid(sp):
			continue
		var a := _angle + (TAU * float(i) / float(n))
		var rx := roundf(cos(a) * orbit_radius_x)
		var ry := roundf(sin(a) * orbit_radius_y - 10.0)
		sp.position = Vector2(rx, ry)
		sp.z_index = 7 if sin(a) >= 0.0 else 3
