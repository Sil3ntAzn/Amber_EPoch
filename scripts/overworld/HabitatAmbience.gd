class_name HabitatAmbience
extends Node2D

## Lightweight Camera-Following Nearest-Neighbor Ambient Particle Overlay
## (res://scripts/overworld/HabitatAmbience.gd)
##
## Attaches a single crisp pixel CPUParticles2D emitter dynamically sized to the active Camera2D:
##   - triassic_basin:    Sunlit fern spores (#FFF6C4 / #D9ED92)
##   - volcanic_caldera:  Rising embers & ash flecks (#FFF3B0 -> #FF7B00 -> #594A4E)
##   - amber_canopy:      Slow drifting golden pollen/spore motes (#FFE14D / #FFBE3B)
##   - coastal_lagoon:    Light sea-spray mist flecks (#E6FFF9 / #90E0EF)
##   - obsidian_badlands: Crisp 3x3 storm-glass static sparks (#FFFFFF / #63E2FF)
##   - glacial_ridge:     Diagonal 2x2 pixel snow flurries (#E6FFF9 / #FFFFFF / #90E0EF)
##   - sunken_reef:       Rising bioluminescent bubbles/motes (#48CAE4 / #72EFDD)
##   - chrono_ossuary:    Upward-drifting 3x3 violet & amber time dust (#9D4EDD / #FFBE3B / #63E2FF)

@export_enum(
	"triassic_basin",
	"volcanic_caldera",
	"amber_canopy",
	"coastal_lagoon",
	"obsidian_badlands",
	"glacial_ridge",
	"sunken_reef",
	"chrono_ossuary"
) var habitat_id: String = "triassic_basin":
	set(value):
		var clean := value.strip_edges().to_lower()
		if clean.is_empty():
			clean = "triassic_basin"
		habitat_id = clean
		if is_node_ready():
			_apply_habitat_preset(habitat_id)

@export var emission_padding_px: Vector2 = Vector2(32, 32)

## Compatibility property alias synced directly to `habitat_id`
var canonical_habitat: String:
	get:
		return habitat_id
	set(value):
		habitat_id = value

var _particles: CPUParticles2D
var _tex_pixel_2x2: ImageTexture
var _tex_spark_3x3: ImageTexture
var _spark_timer: float = 0.0


func _ready() -> void:
	name = "HabitatAmbience"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 40 # Above Y-sorted overworld entities, below HUD CanvasLayers

	_build_pixel_textures()

	_particles = CPUParticles2D.new()
	_particles.name = "HabitatParticles"
	_particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_particles.local_coords = false
	_particles.preprocess = 1.5
	add_child(_particles)

	_apply_habitat_preset(habitat_id)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_2d() if get_viewport() != null else null
	if cam != null:
		global_position = cam.get_screen_center_position().round()
		_update_emission_extents(cam)

	if habitat_id == "obsidian_badlands":
		_spark_timer -= delta
		if _spark_timer <= 0.0:
			_spark_timer = randf_range(0.85, 1.95)
			_spawn_storm_spark_flash()


func set_habitat(new_habitat_id: String) -> void:
	habitat_id = new_habitat_id.strip_edges().to_lower()


func setup_habitat(habitat_key: String) -> void:
	set_habitat(habitat_key)


func _update_emission_extents(cam: Camera2D) -> void:
	if _particles == null or cam == null:
		return
	var zoom_safe := Vector2(maxf(0.05, absf(cam.zoom.x)), maxf(0.05, absf(cam.zoom.y)))
	var view_size: Vector2 = get_viewport_rect().size / zoom_safe
	_particles.emission_rect_extents = ((view_size * 0.5) + emission_padding_px).round()


func _apply_habitat_preset(id: String) -> void:
	if _particles == null:
		return

	# Reset shared defaults
	_particles.emitting = true
	_particles.texture = _tex_pixel_2x2
	_particles.scale_amount_min = 1.0
	_particles.scale_amount_max = 1.0
	_particles.gravity = Vector2.ZERO
	_particles.initial_velocity_min = 6.0
	_particles.initial_velocity_max = 16.0
	_particles.spread = 25.0
	_particles.angular_velocity_min = 0.0
	_particles.angular_velocity_max = 0.0

	match id:
		"volcanic_caldera":
			# Rising embers & ash flecks
			_particles.amount = 28
			_particles.lifetime = 2.6
			_particles.direction = Vector2(0.25, -1.0).normalized()
			_particles.initial_velocity_min = 14.0
			_particles.initial_velocity_max = 28.0
			_particles.spread = 35.0
			_particles.color_ramp = _make_ramp([Color("#FFF3B0", 0.0), Color("#FF7B00", 0.95), Color("#594A4E", 0.0)])

		"amber_canopy":
			# Slow drifting golden pollen/spore motes
			_particles.amount = 22
			_particles.lifetime = 4.2
			_particles.direction = Vector2(0.6, 0.35).normalized()
			_particles.initial_velocity_min = 4.0
			_particles.initial_velocity_max = 10.0
			_particles.spread = 50.0
			_particles.color_ramp = _make_ramp([Color("#FFE14D", 0.0), Color("#FFE14D", 0.8), Color("#FFBE3B", 0.0)])

		"glacial_ridge":
			# Diagonal 2x2 pixel snow flurries
			_particles.amount = 42
			_particles.lifetime = 3.2
			_particles.direction = Vector2(-0.45, 1.0).normalized()
			_particles.initial_velocity_min = 24.0
			_particles.initial_velocity_max = 42.0
			_particles.spread = 15.0
			_particles.color_ramp = _make_ramp([Color("#E6FFF9", 0.0), Color("#FFFFFF", 0.9), Color("#90E0EF", 0.0)])

		"obsidian_badlands":
			# Crisp storm-glass static sparks
			_particles.texture = _tex_spark_3x3
			_particles.amount = 16
			_particles.lifetime = 0.65
			_particles.direction = Vector2(0.0, -1.0)
			_particles.initial_velocity_min = 8.0
			_particles.initial_velocity_max = 22.0
			_particles.spread = 180.0
			_particles.color_ramp = _make_ramp([Color("#FFFFFF", 0.95), Color("#63E2FF", 0.85), Color("#63E2FF", 0.0)])

		"chrono_ossuary":
			# Upward-drifting violet & amber time dust
			_particles.texture = _tex_spark_3x3
			_particles.amount = 26
			_particles.lifetime = 3.6
			_particles.direction = Vector2(0.0, -1.0)
			_particles.initial_velocity_min = 8.0
			_particles.initial_velocity_max = 18.0
			_particles.spread = 20.0
			_particles.color_ramp = _make_ramp([Color("#9D4EDD", 0.0), Color("#FFBE3B", 0.9), Color("#63E2FF", 0.0)])

		"coastal_lagoon":
			# Light sea-spray mist flecks
			_particles.amount = 16
			_particles.lifetime = 2.8
			_particles.direction = Vector2(-1.0, 0.15).normalized()
			_particles.initial_velocity_min = 12.0
			_particles.initial_velocity_max = 20.0
			_particles.color_ramp = _make_ramp([Color("#E6FFF9", 0.0), Color("#90E0EF", 0.65), Color("#FFFFFF", 0.0)])

		"sunken_reef":
			# Rising bioluminescent bubbles/motes
			_particles.amount = 20
			_particles.lifetime = 3.4
			_particles.direction = Vector2(0.0, -1.0)
			_particles.initial_velocity_min = 10.0
			_particles.initial_velocity_max = 18.0
			_particles.color_ramp = _make_ramp([Color("#48CAE4", 0.0), Color("#72EFDD", 0.8), Color("#FFFFFF", 0.0)])

		_:
			# triassic_basin: subtle sunlit fern spores
			_particles.amount = 14
			_particles.lifetime = 4.0
			_particles.direction = Vector2(0.8, -0.2).normalized()
			_particles.initial_velocity_min = 5.0
			_particles.initial_velocity_max = 12.0
			_particles.color_ramp = _make_ramp([Color("#FFF6C4", 0.0), Color("#D9ED92", 0.7), Color("#FFF6C4", 0.0)])


func _spawn_storm_spark_flash() -> void:
	if not is_inside_tree() or _tex_spark_3x3 == null:
		return
	var ext := _particles.emission_rect_extents if _particles != null else Vector2(192.0, 120.0)
	var sp := Sprite2D.new()
	sp.texture = _tex_spark_3x3
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.modulate = Color("#63E2FF")
	sp.position = Vector2(
		roundf(randf_range(-ext.x * 0.8, ext.x * 0.8)),
		roundf(randf_range(-ext.y * 0.8, ext.y * 0.8))
	)
	add_child(sp)
	var tw := sp.create_tween()
	tw.tween_property(sp, "scale", Vector2(2.0, 2.0), 0.06)
	tw.tween_property(sp, "modulate:a", 0.0, 0.14)
	tw.tween_callback(func() -> void:
		if is_instance_valid(sp):
			sp.queue_free()
	)


func _make_ramp(colors: Array[Color]) -> Gradient:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray(colors)
	return grad


func _build_pixel_textures() -> void:
	# 2x2 solid pixel square
	var img2 := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img2.fill(Color.WHITE)
	_tex_pixel_2x2 = ImageTexture.create_from_image(img2)

	# 3x3 plus-shaped pixel spark
	var img3 := Image.create(3, 3, false, Image.FORMAT_RGBA8)
	img3.fill(Color(0, 0, 0, 0))
	img3.set_pixel(1, 0, Color.WHITE)
	img3.set_pixel(0, 1, Color.WHITE)
	img3.set_pixel(1, 1, Color.WHITE)
	img3.set_pixel(2, 1, Color.WHITE)
	img3.set_pixel(1, 2, Color.WHITE)
	_tex_spark_3x3 = ImageTexture.create_from_image(img3)
