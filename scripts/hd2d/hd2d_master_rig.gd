class_name HD2DMasterRig
extends Node3D

## Global Octopath Traveler × Pokémon HD-2D Master Rig (res://scenes/hd2d/HD2DMasterRig.tscn).
## Provides standardized:
##  - Telephoto Diorama Camera3D (fov 28.0 deg default, 26-34 deg tunable, -32 to -38 deg pitch)
##    with subtle Near + Far Depth of Field (CameraAttributesPractical) so the active plane stays
##    tack-sharp while extreme top/bottom edges soften like a handcrafted miniature diorama.
##  - ACES Filmic WorldEnvironment (TONE_MAPPER_ACES, grounded SSAO, controlled Bloom at
##    glow_hdr_threshold = 1.15, glow_intensity = 0.35 so only true emissives glow softly).
##  - Raking Warm DirectionalLight3D with crisp PCF shadows.

const THEME_PATH: String = "res://ui/amber_hd2d_theme.tres"

@export_range(26.0, 34.0, 0.5) var diorama_fov: float = 28.0
@export_range(-42.0, -28.0, 0.5) var camera_pitch_deg: float = -35.0
@export var focus_distance_m: float = 15.5
@export var near_blur_distance_m: float = 7.5
@export var far_blur_distance_m: float = 25.0
@export var dof_blur_amount: float = 0.034
@export var lighting_preset_id: String = "DAYLIGHT_MORNING"
@export var sync_with_time_of_day: bool = true

var camera: Camera3D = null
var world_env: WorldEnvironment = null
var sun_light: DirectionalLight3D = null


func _ready() -> void:
	apply_master_rig()


func _process(_delta: float) -> void:
	if sync_with_time_of_day and is_instance_valid(world_env) and is_instance_valid(sun_light):
		if TimeOfDayManager != null:
			TimeOfDayManager.apply_to_world_and_sun(world_env, sun_light)
		if WeatherManager != null:
			WeatherManager.apply_weather_to_world_and_sun(world_env, sun_light)


func apply_master_rig(preset_override: String = "") -> void:
	var pid := preset_override if not preset_override.is_empty() else lighting_preset_id
	var res := LightingManager.apply_preset_to_stage(
		self,
		pid,
		far_blur_distance_m,
		11.5,
		dof_blur_amount,
		true
	)
	world_env = res.get("world_env") as WorldEnvironment
	sun_light = res.get("sun") as DirectionalLight3D
	if sync_with_time_of_day:
		if TimeOfDayManager != null:
			TimeOfDayManager.apply_to_world_and_sun(world_env, sun_light)
		if WeatherManager != null:
			WeatherManager.apply_weather_to_world_and_sun(world_env, sun_light)

	if is_instance_valid(world_env):
		var env := world_env.environment
		if env != null:
			env.tonemap_mode = Environment.TONE_MAPPER_ACES
			env.ssao_enabled = true
			env.glow_enabled = true
			env.glow_hdr_threshold = 1.15
			env.glow_intensity = 0.35
			# Subtle Octopath-style atmospheric depth fog softening distant ridges & far horizon trees
			env.fog_enabled = true
			env.fog_mode = Environment.FOG_MODE_DEPTH
			env.fog_light_color = Color(0.74, 0.83, 0.88)
			env.fog_light_energy = 0.92
			env.fog_density = 0.38
			env.fog_depth_begin = 22.0
			env.fog_depth_end = 56.0
			env.fog_depth_curve = 1.25
		# Subtle Near + Far miniature-diorama Depth of Field (keeps active focal plane razor-sharp!)
		var attrs := world_env.camera_attributes as CameraAttributesPractical
		if attrs == null:
			attrs = CameraAttributesPractical.new()
			world_env.camera_attributes = attrs
		attrs.dof_blur_far_enabled = true
		attrs.dof_blur_far_distance = far_blur_distance_m
		attrs.dof_blur_far_transition = 11.5
		attrs.dof_blur_near_enabled = true
		attrs.dof_blur_near_distance = near_blur_distance_m
		attrs.dof_blur_near_transition = 4.2
		attrs.dof_blur_amount = dof_blur_amount

	camera = get_node_or_null("DioramaCamera") as Camera3D
	if camera == null:
		camera = Camera3D.new()
		camera.name = "DioramaCamera"
		add_child(camera)
	camera.fov = clampf(diorama_fov, 26.0, 34.0)
	camera.rotation_degrees = Vector3(camera_pitch_deg, 0.0, 0.0)


static func get_global_ui_theme() -> Theme:
	if ResourceLoader.exists(THEME_PATH):
		return ResourceLoader.load(THEME_PATH) as Theme
	return null


static func configure_diorama_dof(world_env_node: WorldEnvironment, focus_dist: float, near_margin: float = 6.2, far_margin: float = 8.4, amount: float = 0.032) -> void:
	if not is_instance_valid(world_env_node):
		return
	var env := world_env_node.environment
	if env != null:
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.ssao_enabled = true
		env.glow_enabled = true
		env.glow_hdr_threshold = clampf(env.glow_hdr_threshold, 1.12, 1.25)
		env.glow_intensity = clampf(env.glow_intensity, 0.24, 0.36)
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_light_color = Color(0.74, 0.83, 0.88)
		env.fog_light_energy = 0.92
		env.fog_density = 0.34
		env.fog_depth_begin = maxf(focus_dist + 8.5, 22.0)
		env.fog_depth_end = maxf(focus_dist + 40.0, 56.0)
		env.fog_depth_curve = 1.25
	var attrs := world_env_node.camera_attributes as CameraAttributesPractical
	if attrs == null:
		attrs = CameraAttributesPractical.new()
		world_env_node.camera_attributes = attrs
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_far_distance = maxf(focus_dist + far_margin, 10.0)
	attrs.dof_blur_far_transition = 11.5
	attrs.dof_blur_near_enabled = true
	attrs.dof_blur_near_distance = maxf(2.0, focus_dist - near_margin)
	attrs.dof_blur_near_transition = 4.0
	attrs.dof_blur_amount = amount
