extends Node2D
## Screen-space light drawn between projected 3D anchors, underneath battle UI.
## Snapshot the outgoing frame before a slot is rebound, including PMD sheet crops.

const RETURN_SEC := 0.62
const THROW_SEC := 0.38
const RED := Color("#ff254a")
const LIGHT := Color("#90ecff")
const AMBER := Color("#ffcc63")

var _stage: HD2DBattleStage
var _player: bool
var _returning: bool
var _target: Vector3
var _icon: Texture2D
var _echo: Sprite2D
var _height: float
var _time := 0.0


func start(stage: HD2DBattleStage, fighter: BattleFighterNode, player: bool, ball_id: String, returning: bool) -> void:
	_stage = stage
	_player = player
	_returning = returning
	_icon = PokeBallDatabase.get_ball_icon(PokeBallDatabase.normalize_ball_id(ball_id), 16, false)
	_target = Vector3(fighter.arena_pos_xz.x, 1.0, fighter.arena_pos_xz.y)
	if is_instance_valid(fighter.billboard):
		var sp := fighter.billboard.sprite
		if is_instance_valid(sp) and sp.texture != null:
			_echo = Sprite2D.new()
			_echo.texture = sp.texture
			_echo.hframes = sp.hframes
			_echo.vframes = sp.vframes
			_echo.frame = sp.frame
			_echo.region_enabled = sp.region_enabled
			_echo.region_rect = sp.region_rect
			_echo.flip_h = sp.flip_h
			_echo.flip_v = sp.flip_v
			_echo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var scale_y := absf(sp.global_transform.basis.y.length())
			_target = sp.global_position + Vector3.UP * sp.offset.y * sp.pixel_size * scale_y
			_height = _echo.get_rect().size.y * sp.pixel_size * scale_y
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://scripts/hd2d/recall_silhouette.gdshader")
			mat.set_shader_parameter("release", not returning)
			_echo.material = mat
			_echo.show_behind_parent = true
			_echo.visible = false
			add_child(_echo)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage.add_child(self)
	_update_echo()


func _process(delta: float) -> void:
	_time += delta / maxf(0.05, Engine.time_scale)
	if _time >= (RETURN_SEC if _returning else THROW_SEC + 0.37):
		queue_free()
		return
	_update_echo()
	queue_redraw()


func _update_echo() -> void:
	if not is_instance_valid(_echo) or not is_instance_valid(_stage.camera):
		return
	var cam := _stage.camera
	var pos := cam.unproject_position(_target)
	var height := pos.distance_to(cam.unproject_position(_target + cam.global_basis.y * _height))
	if not _returning:
		_echo.position = pos
		_echo.scale = Vector2.ONE * height / maxf(1.0, _echo.get_rect().size.y)
		_echo.visible = _time > THROW_SEC - 0.02 and _time < THROW_SEC + 0.18
		(_echo.material as ShaderMaterial).set_shader_parameter("charge", 1.0 - smoothstep(THROW_SEC, THROW_SEC + 0.18, _time))
		return
	var shrink := smoothstep(0.24, 0.43, _time)
	_echo.position = pos
	_echo.scale = Vector2.ONE * height / maxf(1.0, _echo.get_rect().size.y) * (1.0 - shrink)
	_echo.visible = shrink < 1.0
	(_echo.material as ShaderMaterial).set_shader_parameter("charge", smoothstep(0.10, 0.32, _time))


func _draw() -> void:
	if not is_instance_valid(_stage.camera):
		return
	var trainer := _stage.player_trainer_bb if _player else _stage.enemy_trainer_bb
	var unit := get_viewport_rect().size.x / 384.0
	var pos := _stage.camera.unproject_position(_target) / unit
	var hand := Vector2(8.0 if _player else 376.0, 74.0)
	if is_instance_valid(trainer) and trainer.visible:
		var anchor := trainer.global_position + Vector3(0.44 if _player else -0.44, 0.61, 0.0)
		hand = _stage.camera.unproject_position(anchor) / unit
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * unit)
	if _returning:
		var pull := smoothstep(0.37, 0.58, _time)
		var end := hand.lerp(pos, smoothstep(0.0, 0.12, _time) * (1.0 - pull))
		var intensity := 1.0 - smoothstep(0.51, RETURN_SEC, _time)
		# Thin hot core with a widening cone at the creature.
		if end.distance_squared_to(hand) > 0.25:
			var normal := (pos - hand).normalized().orthogonal()
			for r in [6.0, 3.7, 2.1]:
				var width := normal * float(r) * (1.0 - pull)
				draw_colored_polygon(PackedVector2Array([hand - normal, end - width, end + width, hand + normal]), Color(RED, 0.23 * intensity))
		draw_line(hand, end, Color("#ff4b55", intensity), 1.8, true)
		draw_line(hand, end, Color(Color.WHITE, intensity), 0.72, true)
		_glow(end, RED, (3.0 + 5.0 * sin(_time / RETURN_SEC * PI)) * intensity)
		_glow(hand, RED, 4.0 * intensity)
		_draw_ball(hand, 5.8, 0.0)
		if _time > 0.11 and _time < 0.43:
			_sparks(pos, 1.0 - (_time - 0.11) / 0.32, RED)
	else:
		var t := clampf(_time / THROW_SEC, 0.0, 1.0)
		var arc := hand.lerp(pos, t) + Vector2.UP * 4.0 * t * (1.0 - t) * minf(24.0, hand.distance_to(pos) * 0.32)
		if t < 1.0:
			for j in range(1, 5):
				var tail := maxf(0.0, t - j * 0.028)
				var trail := hand.lerp(pos, tail) + Vector2.UP * 4.0 * tail * (1.0 - tail) * minf(24.0, hand.distance_to(pos) * 0.32)
				draw_circle(trail, 2.6 - j * 0.48, Color(AMBER, 0.57 - j * 0.1))
			_draw_ball(arc, lerpf(6.0, 11.0, t), TAU * t * (1.0 if _player else -1.0))
		if _time > THROW_SEC - 0.04:
			var burst := smoothstep(THROW_SEC - 0.04, THROW_SEC + 0.37, _time)
			_glow(pos, LIGHT, 19.0 * (1.0 - burst))
			_sparks(pos, burst, LIGHT)


func _draw_ball(center: Vector2, size: float, angle: float) -> void:
	if _icon == null:
		return
	var unit := get_viewport_rect().size.x / 384.0
	draw_set_transform(center * unit, angle, Vector2.ONE * unit)
	draw_texture_rect(_icon, Rect2(-Vector2.ONE * size * 0.5, Vector2.ONE * size), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * unit)


func _glow(center: Vector2, color: Color, radius: float) -> void:
	for i in range(5, 0, -1):
		draw_circle(center, radius * (0.38 + i * 0.29), Color(color, 0.12), true, -1.0, true)
	draw_circle(center, radius * 0.49, Color.WHITE, true, -1.0, true)


func _sparks(center: Vector2, t: float, color: Color) -> void:
	var a := sin(PI * t)
	draw_arc(center, 4.0 + t * 20.0, 0, TAU, 40, Color(color, a), 1.2, true)
	for i in 12:
		var direction := Vector2.from_angle(i * TAU / 12 + t * 0.28)
		var p := center + direction * t * (22.0 + (i * 7) % 15)
		var col := AMBER if i % 3 == 0 else color
		draw_line(p, p + direction * a * 5.0, Color(col, a), 1.6, true)
		draw_circle(p, a * 1.15, Color.WHITE)
