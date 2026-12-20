class_name ShinySparkleVFX
extends Node2D

var _ambient_particles: CPUParticles2D
var _burst_particles: CPUParticles2D
var _star_tex: ImageTexture


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_star_tex = _build_pixel_star_texture()
	_setup_particles()


func _build_pixel_star_texture() -> ImageTexture:
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var gold := Color("#FFBE3B")
	var bright := Color("#FFF6C4")

	# 4-point pixel star silhouette
	var gold_pixels: Array[Vector2i] = [
		Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 5), Vector2i(3, 6),
		Vector2i(0, 3), Vector2i(1, 3), Vector2i(5, 3), Vector2i(6, 3),
		Vector2i(2, 2), Vector2i(4, 2), Vector2i(2, 4), Vector2i(4, 4),
	]
	var bright_pixels: Array[Vector2i] = [
		Vector2i(3, 2), Vector2i(3, 3), Vector2i(3, 4),
		Vector2i(2, 3), Vector2i(4, 3),
	]
	for p in gold_pixels:
		img.set_pixelv(p, gold)
	for p in bright_pixels:
		img.set_pixelv(p, bright)

	return ImageTexture.create_from_image(img)


func _setup_particles() -> void:
	# 1. Subtle Ambient Twinkles
	_ambient_particles = CPUParticles2D.new()
	_ambient_particles.texture = _star_tex
	_ambient_particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ambient_particles.emitting = false
	_ambient_particles.amount = 6
	_ambient_particles.lifetime = 0.85
	_ambient_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_ambient_particles.emission_rect_extents = Vector2(36, 36)
	_ambient_particles.gravity = Vector2(0, -14)
	_ambient_particles.scale_amount_min = 1.0
	_ambient_particles.scale_amount_max = 1.5
	add_child(_ambient_particles)

	# 2. Classic Gen 5 Battle-Entry Star Ring Burst
	_burst_particles = CPUParticles2D.new()
	_burst_particles.texture = _star_tex
	_burst_particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_burst_particles.one_shot = true
	_burst_particles.explosiveness = 0.92
	_burst_particles.emitting = false
	_burst_particles.amount = 10
	_burst_particles.lifetime = 0.55
	_burst_particles.spread = 180.0
	_burst_particles.initial_velocity_min = 65.0
	_burst_particles.initial_velocity_max = 95.0
	_burst_particles.damping_min = 90.0
	_burst_particles.damping_max = 110.0
	_burst_particles.gravity = Vector2.ZERO
	_burst_particles.scale_amount_min = 1.5
	_burst_particles.scale_amount_max = 2.0
	add_child(_burst_particles)


func set_emission_extents(extents: Vector2) -> void:
	if _ambient_particles:
		_ambient_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		_ambient_particles.emission_rect_extents = extents


func set_ring_emission(inner_radius: float = 26.0, outer_radius: float = 44.0, aspect: Vector2 = Vector2.ONE, ring_samples: int = 32) -> void:
	## Configures both ambient twinkles and the entry burst to spawn along a hollow
	## perimeter ring around the silhouette so sparkles never cluster over the face.
	var r_in := maxf(4.0, inner_radius)
	var r_out := maxf(r_in + 2.0, outer_radius)
	var count := maxi(12, ring_samples)

	var amb_pts := PackedVector2Array()
	var amb_norms := PackedVector2Array()
	var burst_pts := PackedVector2Array()
	var burst_norms := PackedVector2Array()

	for i in range(count):
		var angle := (TAU * float(i)) / float(count)
		var dir := Vector2(cos(angle), sin(angle))
		# Deterministic staggered radii across [r_in, r_out] (hollow core strictly >= r_in)
		var t_rad := float((i * 5) % 4) / 3.0
		var r := lerpf(r_in, r_out, t_rad)
		amb_pts.append(Vector2(dir.x * r * aspect.x, dir.y * r * aspect.y))
		amb_norms.append(dir)

		var r_b := lerpf(r_in, r_in + (r_out - r_in) * 0.35, float(i % 2))
		burst_pts.append(Vector2(dir.x * r_b * aspect.x, dir.y * r_b * aspect.y))
		burst_norms.append(dir)

	if _ambient_particles:
		_ambient_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_DIRECTED_POINTS
		_ambient_particles.emission_points = amb_pts
		_ambient_particles.emission_normals = amb_norms
		_ambient_particles.spread = 24.0
		_ambient_particles.initial_velocity_min = 4.0
		_ambient_particles.initial_velocity_max = 12.0
		_ambient_particles.gravity = Vector2(0.0, -6.0)
		_ambient_particles.scale_amount_min = 0.85
		_ambient_particles.scale_amount_max = 1.25

	if _burst_particles:
		_burst_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_DIRECTED_POINTS
		_burst_particles.emission_points = burst_pts
		_burst_particles.emission_normals = burst_norms
		_burst_particles.spread = 18.0
		_burst_particles.initial_velocity_min = 24.0
		_burst_particles.initial_velocity_max = 42.0
		_burst_particles.damping_min = 75.0
		_burst_particles.damping_max = 95.0
		_burst_particles.gravity = Vector2.ZERO
		_burst_particles.scale_amount_min = 1.1
		_burst_particles.scale_amount_max = 1.55


func set_ambient_active(active: bool) -> void:
	if _ambient_particles:
		_ambient_particles.emitting = active


func play_entry_burst() -> void:
	if _burst_particles:
		_burst_particles.restart()
		_burst_particles.emitting = true
