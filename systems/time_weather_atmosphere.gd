class_name TimeWeatherAtmosphere
extends Node3D

## Unified HD-2D Day/Night Lighting & Weather Atmosphere Controller
## (res://systems/time_weather_atmosphere.gd).
## Drives DirectionalLight3D angle/color/energy, WorldEnvironment sky/ambient/fog tint,
## DuskLightController window/lantern emissions, and clean non-obstructive HD-2D weather VFX
## (Sunbeams, Horizon Depth Fog, Rain + Ground Splashes, Volcanic Ash/Embers, Amber Storm)
## synchronized with TimeOfDayManager, WeatherManager, and HabitatEncounterTables.

signal atmosphere_updated(phase: String, weather_id: String)

const PHASE_HOURS: Dictionary = {
	"dawn": 6.75,
	"day": 12.5,
	"dusk": 18.6,
	"night": 22.0,
}

const PHASE_PALETTES: Dictionary = {
	"dawn":  { "sun": Color("#FFC48C"), "sky": Color(0.96, 0.74, 0.56), "fog": Color(0.82, 0.69, 0.56), "lanterns": false },
	"day":   { "sun": Color("#FFF6E5"), "sky": Color(0.84, 0.88, 0.86), "fog": Color(0.78, 0.79, 0.74), "lanterns": false },
	"dusk":  { "sun": Color("#FF8C42"), "sky": Color(0.96, 0.56, 0.30), "fog": Color(0.74, 0.46, 0.30), "lanterns": true },
	"night": { "sun": Color("#6B84C7"), "sky": Color(0.14, 0.20, 0.38), "fog": Color(0.14, 0.19, 0.34), "lanterns": true },
}

@export var zone_id: String = "basalt_haven"
@export var auto_sync_every_frame: bool = true

var world_env: WorldEnvironment = null
var sun_light: DirectionalLight3D = null
var sunbeam_nodes: Array[MeshInstance3D] = []
var fog_density_base: float = 0.0055
var active_phase: String = "day"
var active_weather: String = "clear"

var _sunbeam_root: Node3D = null
var _weather_gpu_root: Node3D = null
var _rain_particles: GPUParticles3D = null
var _ash_particles: GPUParticles3D = null
var _motes_particles: GPUParticles3D = null


func bind_stage(p_world_env: WorldEnvironment, p_sun_light: DirectionalLight3D, p_zone_id: String = "") -> void:
	world_env = p_world_env
	sun_light = p_sun_light
	if not p_zone_id.strip_edges().is_empty():
		zone_id = p_zone_id.strip_edges().to_lower()
	_ensure_atmosphere_vfx()
	sync_now()


func _ensure_atmosphere_vfx() -> void:
	if not is_instance_valid(_sunbeam_root):
		_sunbeam_root = Node3D.new()
		_sunbeam_root.name = "AtmosphereSunbeams"
		add_child(_sunbeam_root)
		sunbeam_nodes.clear()
		for i in range(3):
			var mi := MeshInstance3D.new()
			mi.name = "SunbeamShaft_%d" % i
			var qm := QuadMesh.new()
			qm.size = Vector2(2.6, 11.5)
			mi.mesh = qm
			var sm := StandardMaterial3D.new()
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			sm.cull_mode = BaseMaterial3D.CULL_DISABLED
			sm.albedo_color = Color(1.0, 0.88, 0.56, 0.08)
			mi.material_override = sm
			mi.position = Vector3(-5.0 + float(i) * 5.2, 4.8, -2.0 + float(i) * 2.4)
			mi.rotation_degrees = Vector3(-18.0, 12.0, -24.0)
			_sunbeam_root.add_child(mi)
			sunbeam_nodes.append(mi)

	if not is_instance_valid(_weather_gpu_root):
		_weather_gpu_root = Node3D.new()
		_weather_gpu_root.name = "AtmosphereWeatherVFX"
		add_child(_weather_gpu_root)
		_rain_particles = _make_gpu_emitter("AtmosphereRainGPU", Color(0.68, 0.86, 1.0, 0.65), Vector3(-1.4, -14.0, 0.0), Vector2(0.05, 0.42), 110)
		_ash_particles = _make_gpu_emitter("AtmosphereAshGPU", Color(0.92, 0.72, 0.48, 0.72), Vector3(-1.6, -1.8, 0.4), Vector2(0.10, 0.10), 64)
		_motes_particles = _make_gpu_emitter("AtmosphereMotesGPU", Color(1.0, 0.88, 0.46, 0.62), Vector3(0.3, 0.45, 0.1), Vector2(0.09, 0.09), 38)
		_weather_gpu_root.add_child(_rain_particles)
		_weather_gpu_root.add_child(_ash_particles)
		_weather_gpu_root.add_child(_motes_particles)


func _make_gpu_emitter(p_name: String, col: Color, gravity_v: Vector3, quad_sz: Vector2, amount_n: int) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.name = p_name
	gp.position = Vector3(0.0, 7.5, 0.0)
	gp.amount = amount_n
	gp.lifetime = 1.6
	gp.emitting = false
	gp.visibility_aabb = AABB(Vector3(-18, -10, -18), Vector3(36, 20, 36))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(13.0, 2.0, 11.0)
	pm.gravity = gravity_v
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.2
	pm.color = col
	gp.process_material = pm
	var qm := QuadMesh.new()
	qm.size = quad_sz
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = col
	qm.material = mat
	gp.draw_pass_1 = qm
	return gp


func set_time_phase(phase_name: String) -> void:
	var key := phase_name.strip_edges().to_lower()
	if not PHASE_HOURS.has(key):
		return
	active_phase = key
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(float(PHASE_HOURS[key]), true)
	sync_now()


func set_weather_preset(weather_id: String) -> void:
	var key := weather_id.strip_edges().to_lower()
	active_weather = key
	if WeatherManager != null:
		WeatherManager.set_weather(key, true)
	sync_now()


func _process(_delta: float) -> void:
	if auto_sync_every_frame:
		sync_now()


func sync_now() -> void:
	if TimeOfDayManager != null:
		active_phase = TimeOfDayManager.current_phase
		if is_instance_valid(world_env) and is_instance_valid(sun_light):
			TimeOfDayManager.apply_to_world_and_sun(world_env, sun_light)
	if WeatherManager != null:
		active_weather = WeatherManager.current_weather
		if is_instance_valid(world_env) and is_instance_valid(sun_light):
			WeatherManager.apply_weather_to_world_and_sun(world_env, sun_light)

	# Drive Sunbeams cleanly (warm diagonal shafts during Dawn/Day/Dusk, off at Night or heavy storms)
	var beams_on: bool = (active_phase in ["dawn", "day", "dusk"]) and (active_weather == "clear")
	var beam_col: Color = Color(1.0, 0.78, 0.44, 0.11) if active_phase == "dusk" else (
		Color(1.0, 0.84, 0.56, 0.09) if active_phase == "dawn" else Color(1.0, 0.94, 0.72, 0.07)
	)
	for sb in sunbeam_nodes:
		if is_instance_valid(sb):
			sb.visible = beams_on
			var m := sb.material_override as StandardMaterial3D
			if m != null:
				m.albedo_color = beam_col

	# Drive non-obstructive Weather VFX particles
	if is_instance_valid(_rain_particles):
		_rain_particles.emitting = active_weather in ["tropical_rain", "amber_storm"]
	if is_instance_valid(_ash_particles):
		_ash_particles.emitting = active_weather == "volcanic_ashfall"
	if is_instance_valid(_motes_particles):
		_motes_particles.emitting = active_weather in ["clear", "amber_storm"]

	# Gentle horizon fog depth matching active weather
	if is_instance_valid(world_env) and world_env.environment != null:
		var env := world_env.environment
		env.fog_enabled = true
		if active_weather == "volcanic_ashfall":
			env.fog_density = maxf(env.fog_density, 0.011)
		elif active_weather == "tropical_rain":
			env.fog_density = maxf(env.fog_density, 0.0085)

	atmosphere_updated.emit(active_phase, active_weather)


func get_atmosphere_snapshot() -> Dictionary:
	return {
		"zone_id": zone_id,
		"phase": active_phase,
		"weather": active_weather,
		"lanterns_on": TimeOfDayManager.is_dusk_lights_on if TimeOfDayManager != null else (active_phase in ["dusk", "night"]),
		"sunbeams_active": (active_phase in ["dawn", "day", "dusk"]) and (active_weather == "clear"),
		"rain_emitting": is_instance_valid(_rain_particles) and _rain_particles.emitting,
		"ash_emitting": is_instance_valid(_ash_particles) and _ash_particles.emitting,
	}
