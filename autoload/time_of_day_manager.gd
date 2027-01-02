extends Node

## Global HD-2D Day/Night Cycle Autoload (res://autoload/time_of_day_manager.gd).
## Drives GameState.world_time_hours (0.0 .. 24.0, default 10.0 Morning on New Journey):
##  - 4 Smoothly Interpolated Phases:
##      * Dawn  (05:30 - 08:00)  -> Warm peach-gold (#FFC48C), long shadows, energy 0.95
##      * Day   (08:00 - 17:30)  -> Crisp warm-white (#FFF6E5), high overhead, energy 1.25
##      * Dusk  (17:30 - 20:00)  -> Deep burnt-amber (#FF8C42), long golden shadows, energy 0.90
##      * Night (20:00 - 05:30)  -> Cool moonlit indigo (#6B84C7), readable shadows, energy 0.42
##  - Single-player pacing: 1 full 24h cycle = 24 real-time minutes (paused in battles, menus & cutscenes).
##  - Emits phase_changed(new_phase) and dusk_lights_toggled(is_night_or_dusk).

signal phase_changed(new_phase: String)
signal dusk_lights_toggled(is_night_or_dusk: bool)
signal time_updated(world_time_hours: float)
signal day_rolled_over

const DEFAULT_START_HOUR: float = 10.0
const CYCLE_REAL_SECONDS: float = 1440.0 # 24 real-time minutes = 24 in-game hours
const HOURS_PER_REAL_SECOND: float = 24.0 / CYCLE_REAL_SECONDS

const DAWN_START_HOUR: float = 5.5   # 05:30
const DAY_START_HOUR: float = 8.0    # 08:00
const DUSK_START_HOUR: float = 17.5  # 17:30
const NIGHT_START_HOUR: float = 20.0 # 20:00

const DUSK_LIGHTS_ON_HOUR: float = 18.0 # 18:00
const DUSK_LIGHTS_OFF_HOUR: float = 6.0 # 06:00

var current_phase: String = "day"
var is_dusk_lights_on: bool = false
var is_paused: bool = false
var time_scale_multiplier: float = 1.0

# Smooth 24-hour HD-2D Lighting Keyframes (hour sorted 0.0 -> 24.0; cubic smoothstep interpolated!)
const LIGHTING_KEYFRAMES: Array[Dictionary] = [
	{
		"hour": 0.0,
		"sun_color": Color("#6B84C7"),
		"sun_energy": 0.42,
		"sun_rot": Vector3(-48.0, 32.0, 0.0),
		"shadow_blur": 2.2,
		"shadow_opacity": 0.56,
		"ambient_color": Color(0.32, 0.40, 0.64),
		"ambient_energy": 0.58,
		"sky_top": Color(0.05, 0.08, 0.20),
		"sky_horizon": Color(0.14, 0.20, 0.38),
		"ground_horizon": Color(0.09, 0.12, 0.22),
		"fog_color": Color(0.14, 0.19, 0.34),
		"fog_density": 0.0085,
		"exposure": 0.96,
		"saturation": 1.02,
		"contrast": 1.09,
		"glow_intensity": 0.34,
		"firefly_alpha": 1.0,
		"daylight_factor": 0.0,
	},
	{
		"hour": 4.8,
		"sun_color": Color("#6B84C7"),
		"sun_energy": 0.42,
		"sun_rot": Vector3(-42.0, 44.0, 0.0),
		"shadow_blur": 2.1,
		"shadow_opacity": 0.58,
		"ambient_color": Color(0.26, 0.31, 0.52),
		"ambient_energy": 0.45,
		"sky_top": Color(0.07, 0.10, 0.24),
		"sky_horizon": Color(0.22, 0.24, 0.40),
		"ground_horizon": Color(0.11, 0.13, 0.22),
		"fog_color": Color(0.18, 0.21, 0.35),
		"fog_density": 0.0082,
		"exposure": 0.96,
		"saturation": 1.02,
		"contrast": 1.09,
		"glow_intensity": 0.33,
		"firefly_alpha": 0.90,
		"daylight_factor": 0.05,
	},
	{
		"hour": 6.75, # Peak Dawn (05:30 - 08:00)
		"sun_color": Color("#FFC48C"),
		"sun_energy": 0.95,
		"sun_rot": Vector3(-22.0, 48.0, 0.0),
		"shadow_blur": 1.6,
		"shadow_opacity": 0.78,
		"ambient_color": Color(0.84, 0.72, 0.66),
		"ambient_energy": 0.52,
		"sky_top": Color(0.24, 0.38, 0.60),
		"sky_horizon": Color(0.96, 0.74, 0.56),
		"ground_horizon": Color(0.32, 0.26, 0.24),
		"fog_color": Color(0.82, 0.69, 0.56),
		"fog_density": 0.0068,
		"exposure": 0.95,
		"saturation": 1.05,
		"contrast": 1.08,
		"glow_intensity": 0.28,
		"firefly_alpha": 0.12,
		"daylight_factor": 0.75,
	},
	{
		"hour": 9.0, # Morning Day
		"sun_color": Color("#FFF6E5"),
		"sun_energy": 1.25,
		"sun_rot": Vector3(-40.0, -34.0, 0.0),
		"shadow_blur": 1.5,
		"shadow_opacity": 0.82,
		"ambient_color": Color(0.75, 0.83, 0.92),
		"ambient_energy": 0.56,
		"sky_top": Color(0.26, 0.50, 0.75),
		"sky_horizon": Color(0.84, 0.88, 0.86),
		"ground_horizon": Color(0.34, 0.36, 0.30),
		"fog_color": Color(0.78, 0.79, 0.74),
		"fog_density": 0.0050,
		"exposure": 0.95,
		"saturation": 1.03,
		"contrast": 1.07,
		"glow_intensity": 0.25,
		"firefly_alpha": 0.0,
		"daylight_factor": 1.0,
	},
	{
		"hour": 13.0, # High Overhead Day
		"sun_color": Color("#FFF6E5"),
		"sun_energy": 1.28,
		"sun_rot": Vector3(-54.0, -18.0, 0.0),
		"shadow_blur": 1.45,
		"shadow_opacity": 0.82,
		"ambient_color": Color(0.78, 0.86, 0.94),
		"ambient_energy": 0.58,
		"sky_top": Color(0.24, 0.52, 0.80),
		"sky_horizon": Color(0.86, 0.90, 0.88),
		"ground_horizon": Color(0.36, 0.38, 0.32),
		"fog_color": Color(0.80, 0.80, 0.74),
		"fog_density": 0.0048,
		"exposure": 0.95,
		"saturation": 1.03,
		"contrast": 1.07,
		"glow_intensity": 0.24,
		"firefly_alpha": 0.0,
		"daylight_factor": 1.0,
	},
	{
		"hour": 16.5, # Late Afternoon transition into Golden Hour
		"sun_color": Color("#FFE6BF"),
		"sun_energy": 1.16,
		"sun_rot": Vector3(-34.0, -44.0, 0.0),
		"shadow_blur": 1.5,
		"shadow_opacity": 0.82,
		"ambient_color": Color(0.82, 0.75, 0.66),
		"ambient_energy": 0.53,
		"sky_top": Color(0.28, 0.44, 0.66),
		"sky_horizon": Color(0.90, 0.76, 0.54),
		"ground_horizon": Color(0.36, 0.30, 0.24),
		"fog_color": Color(0.82, 0.70, 0.52),
		"fog_density": 0.0062,
		"exposure": 0.95,
		"saturation": 1.06,
		"contrast": 1.09,
		"glow_intensity": 0.27,
		"firefly_alpha": 0.0,
		"daylight_factor": 0.92,
	},
	{
		"hour": 18.5, # Peak Dusk / Golden Hour (17:30 - 20:00)
		"sun_color": Color("#FF8C42"),
		"sun_energy": 0.90,
		"sun_rot": Vector3(-20.0, -56.0, 0.0),
		"shadow_blur": 1.65,
		"shadow_opacity": 0.80,
		"ambient_color": Color(0.68, 0.48, 0.46),
		"ambient_energy": 0.48,
		"sky_top": Color(0.18, 0.22, 0.44),
		"sky_horizon": Color(0.95, 0.52, 0.26),
		"ground_horizon": Color(0.32, 0.20, 0.18),
		"fog_color": Color(0.72, 0.46, 0.36),
		"fog_density": 0.0085,
		"exposure": 0.95,
		"saturation": 1.10,
		"contrast": 1.11,
		"glow_intensity": 0.32,
		"firefly_alpha": 0.68,
		"daylight_factor": 0.45,
	},
	{
		"hour": 20.3, # Settled Moonlit Night (20:00 - 05:30)
		"sun_color": Color("#6B84C7"),
		"sun_energy": 0.42,
		"sun_rot": Vector3(-46.0, 26.0, 0.0),
		"shadow_blur": 2.2,
		"shadow_opacity": 0.56,
		"ambient_color": Color(0.32, 0.40, 0.64),
		"ambient_energy": 0.58,
		"sky_top": Color(0.05, 0.08, 0.20),
		"sky_horizon": Color(0.14, 0.20, 0.38),
		"ground_horizon": Color(0.09, 0.12, 0.22),
		"fog_color": Color(0.14, 0.19, 0.34),
		"fog_density": 0.0085,
		"exposure": 0.96,
		"saturation": 1.02,
		"contrast": 1.09,
		"glow_intensity": 0.34,
		"firefly_alpha": 1.0,
		"daylight_factor": 0.0,
	},
	{
		"hour": 24.0,
		"sun_color": Color("#6B84C7"),
		"sun_energy": 0.42,
		"sun_rot": Vector3(-48.0, 32.0, 0.0),
		"shadow_blur": 2.2,
		"shadow_opacity": 0.56,
		"ambient_color": Color(0.32, 0.40, 0.64),
		"ambient_energy": 0.58,
		"sky_top": Color(0.05, 0.08, 0.20),
		"sky_horizon": Color(0.14, 0.20, 0.38),
		"ground_horizon": Color(0.09, 0.12, 0.22),
		"fog_color": Color(0.14, 0.19, 0.34),
		"fog_density": 0.0085,
		"exposure": 0.96,
		"saturation": 1.02,
		"contrast": 1.09,
		"glow_intensity": 0.34,
		"firefly_alpha": 1.0,
		"daylight_factor": 0.0,
	},
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	sync_from_game_state(false)


func _process(delta: float) -> void:
	if not _should_advance_clock():
		return
	var dh := delta * HOURS_PER_REAL_SECOND * maxf(0.0, time_scale_multiplier)
	if dh > 0.0:
		advance_hours(dh)


func _should_advance_clock() -> bool:
	if is_paused or GameState == null or not is_inside_tree():
		return false
	var tree := get_tree()
	if tree == null or tree.paused:
		return false
	var cur := tree.current_scene
	if cur == null:
		return false
	# Only advance time smoothly during active overworld exploration (paused in battles, title, interiors & cutscenes!)
	if not (cur is OverworldZone2D):
		return false
	var z := cur as OverworldZone2D
	if is_instance_valid(z.player) and z.player.movement_locked:
		return false
	return true


func get_world_time_hours() -> float:
	if GameState != null:
		return fposmod(GameState.world_time_hours, 24.0)
	return DEFAULT_START_HOUR


func sync_from_game_state(emit_signals: bool = true) -> void:
	var h := get_world_time_hours()
	var next_phase := get_phase_for_hour(h)
	var next_lights := should_dusk_lights_be_on(h)
	var phase_diff := (next_phase != current_phase)
	var lights_diff := (next_lights != is_dusk_lights_on)
	current_phase = next_phase
	is_dusk_lights_on = next_lights
	if emit_signals:
		if phase_diff:
			phase_changed.emit(current_phase)
			if current_phase == "dawn" and DisplayServer.get_name() != "headless":
				MassOutbreakManager.maybe_roll_outbreak_on_transition(GameState.current_zone_id if GameState != null else "", 0.35)
		if lights_diff:
			dusk_lights_toggled.emit(is_dusk_lights_on)


func set_world_time(hours: float, snap_lights_immediately: bool = false) -> void:
	var wrapped := fposmod(hours, 24.0)
	if GameState != null:
		GameState.world_time_hours = wrapped
	var next_phase := get_phase_for_hour(wrapped)
	var next_lights := should_dusk_lights_be_on(wrapped)
	var phase_diff := (next_phase != current_phase)
	var lights_diff := (next_lights != is_dusk_lights_on)
	current_phase = next_phase
	is_dusk_lights_on = next_lights
	time_updated.emit(wrapped)
	if phase_diff:
		phase_changed.emit(current_phase)
	if lights_diff:
		dusk_lights_toggled.emit(is_dusk_lights_on)
	if snap_lights_immediately and is_inside_tree() and get_tree() != null:
		for node in get_tree().get_nodes_in_group("dusk_lights"):
			if is_instance_valid(node) and node.has_method("apply_immediate"):
				node.call("apply_immediate", is_dusk_lights_on)


func advance_hours(delta_hours: float) -> void:
	var prev_h := get_world_time_hours()
	var total_h := prev_h + delta_hours
	var days_crossed := int(floor(total_h / 24.0)) if delta_hours > 0.0 else 0
	set_world_time(total_h, false)
	if days_crossed > 0:
		for _d in range(days_crossed):
			if GameState != null:
				GameState.on_day_rollover_pokerus(false)
			day_rolled_over.emit()


static func get_phase_for_hour(hours: float) -> String:
	var h := fposmod(hours, 24.0)
	if h >= DAWN_START_HOUR and h < DAY_START_HOUR:
		return "dawn"
	if h >= DAY_START_HOUR and h < DUSK_START_HOUR:
		return "day"
	if h >= DUSK_START_HOUR and h < NIGHT_START_HOUR:
		return "dusk"
	return "night"


static func should_dusk_lights_be_on(hours: float) -> bool:
	var h := fposmod(hours, 24.0)
	return h >= DUSK_LIGHTS_ON_HOUR or h < DUSK_LIGHTS_OFF_HOUR


func is_night(hours: float = -1.0) -> bool:
	var h := get_world_time_hours() if hours < 0.0 else fposmod(hours, 24.0)
	return get_phase_for_hour(h) == "night"


func is_dusk_or_night(hours: float = -1.0) -> bool:
	var h := get_world_time_hours() if hours < 0.0 else fposmod(hours, 24.0)
	var p := get_phase_for_hour(h)
	return p == "dusk" or p == "night"


func get_formatted_clock(hours: float = -1.0) -> String:
	var h := get_world_time_hours() if hours < 0.0 else fposmod(hours, 24.0)
	var hh := int(floor(h)) % 24
	var mm := int(floor((h - floor(h)) * 60.0)) % 60
	return "%02d:%02d" % [hh, mm]


func get_phase_display_label(phase_name: String = "") -> String:
	var p := current_phase if phase_name.is_empty() else phase_name.strip_edges().to_lower()
	match p:
		"dawn":
			return "DAWN"
		"dusk":
			return "DUSK"
		"night":
			return "NIGHT"
		_:
			return "DAY"


func sample_lighting_state(hours: float = -1.0) -> Dictionary:
	var h := get_world_time_hours() if hours < 0.0 else fposmod(hours, 24.0)
	var kf_a: Dictionary = LIGHTING_KEYFRAMES[0]
	var kf_b: Dictionary = LIGHTING_KEYFRAMES[LIGHTING_KEYFRAMES.size() - 1]
	for i in range(LIGHTING_KEYFRAMES.size() - 1):
		var a := LIGHTING_KEYFRAMES[i]
		var b := LIGHTING_KEYFRAMES[i + 1]
		if h >= float(a["hour"]) and h <= float(b["hour"]):
			kf_a = a
			kf_b = b
			break

	var h0 := float(kf_a["hour"])
	var h1 := float(kf_b["hour"])
	var span := maxf(0.0001, h1 - h0)
	var raw_t := clampf((h - h0) / span, 0.0, 1.0)
	# Smooth cubic Hermite ease across phase transitions
	var t := raw_t * raw_t * (3.0 - 2.0 * raw_t)

	return {
		"hour": h,
		"phase": get_phase_for_hour(h),
		"dusk_lights_on": should_dusk_lights_be_on(h),
		"sun_color": (kf_a["sun_color"] as Color).lerp(kf_b["sun_color"] as Color, t),
		"sun_energy": lerpf(float(kf_a["sun_energy"]), float(kf_b["sun_energy"]), t),
		"sun_rot": (kf_a["sun_rot"] as Vector3).lerp(kf_b["sun_rot"] as Vector3, t),
		"shadow_blur": lerpf(float(kf_a["shadow_blur"]), float(kf_b["shadow_blur"]), t),
		"shadow_opacity": lerpf(float(kf_a["shadow_opacity"]), float(kf_b["shadow_opacity"]), t),
		"ambient_color": (kf_a["ambient_color"] as Color).lerp(kf_b["ambient_color"] as Color, t),
		"ambient_energy": lerpf(float(kf_a["ambient_energy"]), float(kf_b["ambient_energy"]), t),
		"sky_top": (kf_a["sky_top"] as Color).lerp(kf_b["sky_top"] as Color, t),
		"sky_horizon": (kf_a["sky_horizon"] as Color).lerp(kf_b["sky_horizon"] as Color, t),
		"ground_horizon": (kf_a["ground_horizon"] as Color).lerp(kf_b["ground_horizon"] as Color, t),
		"fog_color": (kf_a["fog_color"] as Color).lerp(kf_b["fog_color"] as Color, t),
		"fog_density": lerpf(float(kf_a["fog_density"]), float(kf_b["fog_density"]), t),
		"exposure": lerpf(float(kf_a["exposure"]), float(kf_b["exposure"]), t),
		"saturation": lerpf(float(kf_a["saturation"]), float(kf_b["saturation"]), t),
		"contrast": lerpf(float(kf_a["contrast"]), float(kf_b["contrast"]), t),
		"glow_intensity": lerpf(float(kf_a["glow_intensity"]), float(kf_b["glow_intensity"]), t),
		"glow_threshold": 1.32,
		"firefly_alpha": lerpf(float(kf_a["firefly_alpha"]), float(kf_b["firefly_alpha"]), t),
		"daylight_factor": lerpf(float(kf_a["daylight_factor"]), float(kf_b["daylight_factor"]), t),
	}


func apply_to_world_and_sun(
	world_env: WorldEnvironment,
	sun: DirectionalLight3D,
	hours: float = -1.0
) -> Dictionary:
	var st := sample_lighting_state(hours)
	if is_instance_valid(world_env) and world_env.environment != null:
		var env := world_env.environment
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = float(st["exposure"])
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = st["ambient_color"] as Color
		env.ambient_light_energy = float(st["ambient_energy"])
		env.fog_enabled = true
		env.fog_light_color = st["fog_color"] as Color
		env.fog_density = float(st["fog_density"]) * .72
		env.glow_enabled = true
		env.glow_hdr_threshold = 1.32
		env.glow_intensity = clampf(float(st["glow_intensity"]) + 0.055, 0.29, 0.43)
		env.glow_strength = 0.84
		env.glow_bloom = 0.08
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
		env.adjustment_enabled = true
		env.adjustment_saturation = float(st["saturation"])
		env.adjustment_contrast = float(st["contrast"])
		var tod_phase := str(st.get("phase", "day"))
		var tod_grade := "moonlit_indigo" if tod_phase == "night" else ("golden_hour" if tod_phase in ["dawn", "dusk"] else "warm_daylight")
		env.adjustment_color_correction = LightingManager.get_color_grading_lut(tod_grade)
		if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
			var sm := env.sky.sky_material as ProceduralSkyMaterial
			sm.sky_top_color = st["sky_top"] as Color
			sm.sky_horizon_color = st["sky_horizon"] as Color
			sm.ground_horizon_color = st["ground_horizon"] as Color
			sm.ground_bottom_color = (st["ground_horizon"] as Color).darkened(0.35)

	if is_instance_valid(sun):
		sun.light_color = st["sun_color"] as Color
		sun.light_energy = float(st["sun_energy"])
		sun.rotation_degrees = st["sun_rot"] as Vector3
		sun.shadow_blur = float(st["shadow_blur"])
		sun.shadow_opacity = float(st["shadow_opacity"])

	return st
