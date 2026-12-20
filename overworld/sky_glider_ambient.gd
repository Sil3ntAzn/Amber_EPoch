class_name SkyGliderAmbient
extends Node2D

## High-Altitude Ambient Wildlife Silhouettes (res://overworld/sky_glider_ambient.gd).
## Drifts graceful pixel-art gliding pterosaurs or coastal seabirds high above open coastal
## and canyon settlements (z_index = 45) with a soft offset dark shadow projected onto the
## ground below (z_index = -3). Purely atmospheric and 100% non-blocking.

@export_enum("pterosaur", "seabird") var glider_kind: String = "pterosaur"
@export var flight_bounds: Rect2 = Rect2(0.0, 0.0, 800.0, 540.0)
@export var glider_count: int = 2
@export var shadow_offset: Vector2 = Vector2(22.0, 44.0)

var gliders: Array[Dictionary] = []
var _shadow_layer: _SkyShadowDrawer = null
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 45
	_rng.seed = absi((glider_kind + str(int(flight_bounds.size.x))).hash()) + 31337

	_shadow_layer = _SkyShadowDrawer.new()
	_shadow_layer.name = "GroundShadows"
	_shadow_layer.owner_sky = self
	_shadow_layer.z_as_relative = false
	_shadow_layer.z_index = -3
	add_child(_shadow_layer)

	gliders.clear()
	for i in range(maxi(1, glider_count)):
		var start_x: float = flight_bounds.position.x + flight_bounds.size.x * (0.18 + float(i) * 0.42)
		var start_y: float = flight_bounds.position.y + flight_bounds.size.y * (0.20 + float(i % 2) * 0.32)
		gliders.append({
			"pos": Vector2(start_x, start_y),
			"vel": Vector2(_rng.randf_range(26.0, 38.0), _rng.randf_range(-4.0, 7.0)),
			"wing_t": float(i) * 2.1,
			"scale": _rng.randf_range(0.95, 1.25) if glider_kind == "pterosaur" else _rng.randf_range(0.82, 1.08),
		})
	queue_redraw()
	_shadow_layer.queue_redraw()


func _process(delta: float) -> void:
	for g in gliders:
		var pos: Vector2 = g["pos"] as Vector2
		var vel: Vector2 = g["vel"] as Vector2
		pos += vel * delta
		g["wing_t"] = float(g["wing_t"]) + delta * (4.6 if glider_kind == "pterosaur" else 6.8)
		if pos.x > flight_bounds.position.x + flight_bounds.size.x + 64.0:
			pos.x = flight_bounds.position.x - 56.0
			pos.y = _rng.randf_range(flight_bounds.position.y + 48.0, flight_bounds.position.y + flight_bounds.size.y - 84.0)
		elif pos.y < flight_bounds.position.y - 40.0 or pos.y > flight_bounds.position.y + flight_bounds.size.y + 40.0:
			pos.y = _rng.randf_range(flight_bounds.position.y + 64.0, flight_bounds.position.y + flight_bounds.size.y - 96.0)
		g["pos"] = pos
	queue_redraw()
	if is_instance_valid(_shadow_layer):
		_shadow_layer.queue_redraw()


func _draw() -> void:
	for g in gliders:
		var p: Vector2 = g["pos"] as Vector2
		var sc: float = float(g["scale"])
		var flap: float = sin(float(g["wing_t"]))
		_draw_bird_silhouette(self, p, sc, flap, false)


func _draw_bird_silhouette(canvas: CanvasItem, p: Vector2, sc: float, flap: float, is_shadow: bool) -> void:
	var body_col: Color
	var wing_hi: Color
	if is_shadow:
		body_col = Color(0.02, 0.04, 0.07, 0.22)
		wing_hi = Color(0.02, 0.04, 0.07, 0.14)
	elif glider_kind == "pterosaur":
		body_col = Color("#2A2226")
		wing_hi = Color("#543B32")
	else:
		body_col = Color("#ECE8DC")
		wing_hi = Color("#9EAAB6")

	var wing_y: float = flap * (4.5 if glider_kind == "pterosaur" else 3.5) * sc
	if glider_kind == "pterosaur":
		# Pixel-art Mesozoic Pterosaur gliding silhouette (swept wings + head crest)
		var pts := PackedVector2Array([
			p + Vector2(11.0 * sc, 0.0),                       # beak tip
			p + Vector2(4.0 * sc, -2.5 * sc),                  # crest
			p + Vector2(-2.0 * sc, -3.5 * sc),                 # head crest back
			p + Vector2(-1.0 * sc, -1.5 * sc),
			p + Vector2(-8.0 * sc, -10.5 * sc + wing_y),       # upper wing tip
			p + Vector2(-5.0 * sc, -2.0 * sc),
			p + Vector2(-10.0 * sc, 1.0 * sc),                 # tail stub
			p + Vector2(-5.0 * sc, 3.0 * sc),
			p + Vector2(-8.0 * sc, 11.5 * sc - wing_y),        # lower wing tip
			p + Vector2(2.0 * sc, 2.0 * sc),
		])
		canvas.draw_colored_polygon(pts, body_col)
		if not is_shadow:
			canvas.draw_line(p + Vector2(-1.0 * sc, -2.0 * sc), p + Vector2(-7.0 * sc, -9.5 * sc + wing_y), wing_hi, 1.5)
			canvas.draw_line(p + Vector2(-1.0 * sc, 2.0 * sc), p + Vector2(-7.0 * sc, 10.5 * sc - wing_y), wing_hi, 1.5)
	else:
		# Crisp coastal seabird / gull gliding silhouette
		var pts := PackedVector2Array([
			p + Vector2(6.5 * sc, 0.0),
			p + Vector2(1.5 * sc, -1.5 * sc),
			p + Vector2(-5.5 * sc, -7.5 * sc + wing_y),
			p + Vector2(-3.0 * sc, -0.8 * sc),
			p + Vector2(-7.0 * sc, 0.0),
			p + Vector2(-3.0 * sc, 0.8 * sc),
			p + Vector2(-5.5 * sc, 7.5 * sc - wing_y),
			p + Vector2(1.5 * sc, 1.5 * sc),
		])
		canvas.draw_colored_polygon(pts, body_col)
		if not is_shadow:
			canvas.draw_line(p + Vector2(-2.0 * sc, -4.0 * sc + wing_y * 0.6), p + Vector2(-5.5 * sc, -7.5 * sc + wing_y), wing_hi, 1.2)
			canvas.draw_line(p + Vector2(-2.0 * sc, 4.0 * sc - wing_y * 0.6), p + Vector2(-5.5 * sc, 7.5 * sc - wing_y), wing_hi, 1.2)


class _SkyShadowDrawer extends Node2D:
	var owner_sky: SkyGliderAmbient = null

	func _draw() -> void:
		if owner_sky == null:
			return
		for g in owner_sky.gliders:
			var p: Vector2 = (g["pos"] as Vector2) + owner_sky.shadow_offset
			var sc: float = float(g["scale"]) * 0.92
			var flap: float = sin(float(g["wing_t"]))
			owner_sky._draw_bird_silhouette(self, p, sc, flap, true)
