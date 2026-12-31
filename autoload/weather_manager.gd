extends Node

## Global Dynamic HD-2D Overworld Weather System Autoload (res://autoload/weather_manager.gd).
## Tracked cleanly in GameState.current_weather with smooth 2.0s lighting/audio transitions:
##   - "clear"            : Clean natural sky (layered passively atop TimeOfDayManager)
##   - "volcanic_ashfall" : Smoky charcoal fog, warm horizon haze, 0.82x sun dim, ash + glowing embers, low rumble
##   - "tropical_rain"    : Misty slate-teal fog, 0.75x sun dim, wet glossy cobblestones (roughness 0.38), rain + splashes, rain loop
##   - "amber_storm"      : Deep golden-violet storm fog, periodic amber-cyan lightning + thunder, golden shards + storm rain
##
## Features:
##   - Habitat-weighted weather rolls on entering a new outdoor route, after every 5 completed battles, or resting in bed.
##   - Automatic interior safety: mutes weather particles, lighting overrides, and SFX_WORLD weather audio inside buildings.
##   - Tropical Rain botany synergy: auto-waters all planted outdoor Berry Soil Patches cleanly!

signal weather_changed(new_weather: String)
signal interior_muted_changed(is_muted: bool)
signal lightning_flash_triggered(intensity: float)
signal roamer_weather_override_changed(species_id: String, weather_preset: String)

const VALID_WEATHERS: PackedStringArray = [
	"clear",
	"volcanic_ashfall",
	"tropical_rain",
	"amber_storm",
]

const TRANSITION_DURATION_SEC: float = 2.0
const BATTLES_PER_WEATHER_ROLL: int = 5

const CLIMATE_TABLES: Dictionary = {
	# Basalt Haven / Route 1: Mostly Clear (75%), occasional Tropical Rain (25%)
	"temperate_basin": [
		{ "weather": "clear",         "weight": 75 },
		{ "weather": "tropical_rain", "weight": 25 },
	],
	# Caldera Flats / Volcanic Zones: Volcanic Ashfall (60%), Clear (40%)
	"volcanic_caldera": [
		{ "weather": "volcanic_ashfall", "weight": 60 },
		{ "weather": "clear",            "weight": 40 },
	],
	# Fernwood Canopy / Coastal Routes: Tropical Rain (55%), Clear (45%)
	"tropical_canopy": [
		{ "weather": "tropical_rain", "weight": 55 },
		{ "weather": "clear",         "weight": 45 },
	],
	# Stormcrest Highlands / Amber Grid Rifts: Amber Storm (55%), Tropical Rain (25%), Clear (20%)
	"amber_stormcrest": [
		{ "weather": "amber_storm",   "weight": 55 },
		{ "weather": "tropical_rain", "weight": 25 },
		{ "weather": "clear",         "weight": 20 },
	],
}

const WEATHER_PROFILES: Dictionary = {
	"clear": {
		"sun_energy_mult": 1.00,
		"shadow_opacity_mult": 1.00,
		"fog_tint": Color(0.80, 0.80, 0.76),
		"fog_tint_weight": 0.00,
		"fog_density_add": 0.000,
		"sky_horizon_tint": Color(0.85, 0.88, 0.86),
		"sky_tint_weight": 0.00,
		"ambient_tint": Color(0.78, 0.84, 0.92),
		"ambient_tint_weight": 0.00,
		"ground_roughness": -1.0, # Keep natural material roughness
		"ash_weight": 0.0,
		"rain_weight": 0.0,
		"storm_weight": 0.0,
	},
	"volcanic_ashfall": {
		"sun_energy_mult": 0.88,
		"shadow_opacity_mult": 0.92,
		"fog_tint": Color(0.28, 0.20, 0.20),      # Crisp dark volcanic charcoal-ash tint (never mud-orange soup!)
		"fog_tint_weight": 0.40,
		"fog_density_add": 0.0045,
		"sky_horizon_tint": Color(0.66, 0.36, 0.22), # Subtle warm volcanic horizon haze
		"sky_tint_weight": 0.42,
		"ambient_tint": Color(0.48, 0.38, 0.36),
		"ambient_tint_weight": 0.24,
		"ground_roughness": -1.0,
		"ash_weight": 1.0,
		"rain_weight": 0.0,
		"storm_weight": 0.0,
	},
	"tropical_rain": {
		"sun_energy_mult": 0.75,
		"shadow_opacity_mult": 0.68,              # Softer overcast rain shadows
		"fog_tint": Color(0.28, 0.42, 0.48),      # Cool misty slate-teal fog tint
		"fog_tint_weight": 0.54,
		"fog_density_add": 0.0075,
		"sky_horizon_tint": Color(0.42, 0.56, 0.62),
		"sky_tint_weight": 0.52,
		"ambient_tint": Color(0.46, 0.60, 0.68),
		"ambient_tint_weight": 0.42,
		"ground_roughness": 0.38,                 # Wet reflective cobblestones & puddles (0.35-0.45!)
		"ash_weight": 0.0,
		"rain_weight": 1.0,
		"storm_weight": 0.0,
	},
	"amber_storm": {
		"sun_energy_mult": 0.66,
		"shadow_opacity_mult": 0.80,
		"fog_tint": Color(0.26, 0.17, 0.36),      # Deep golden-violet storm tint
		"fog_tint_weight": 0.70,
		"fog_density_add": 0.0135,
		"sky_horizon_tint": Color(0.68, 0.46, 0.26), # Charged golden-amber storm horizon
		"sky_tint_weight": 0.60,
		"ambient_tint": Color(0.46, 0.34, 0.52),
		"ambient_tint_weight": 0.52,
		"ground_roughness": 0.42,                 # Storm-slicked stone catching golden flashes
		"ash_weight": 0.0,
		"rain_weight": 0.45,
		"storm_weight": 1.0,
	},
}

var current_weather: String = "clear"
var is_interior_muted: bool = false
var is_under_shelter: bool = false
var battles_since_weather_roll: int = 0

var _prev_profile: Dictionary = {}
var _target_profile: Dictionary = {}
var _transition_t: float = 1.0
var _last_outdoor_zone_id: String = ""

var _lightning_cooldown: float = 5.5
var _lightning_flash: float = 0.0
var _lightning_is_cyan: bool = false
var _pending_thunder_timer: float = -1.0
var roamer_weather_override_source: String = ""
var roamer_weather_override_preset: String = ""
var _pre_roamer_weather_backup: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_prev_profile = WEATHER_PROFILES["clear"].duplicate(true)
	_target_profile = WEATHER_PROFILES["clear"].duplicate(true)
	sync_from_game_state(false)


func _process(delta: float) -> void:
	if _transition_t < 1.0:
		_transition_t = minf(1.0, _transition_t + delta / maxf(0.05, TRANSITION_DURATION_SEC))

	# Decay amber-cyan lightning flash cleanly over 0.15s
	if _lightning_flash > 0.0:
		_lightning_flash = maxf(0.0, _lightning_flash - delta / 0.15)

	# Trigger delayed distant thunder rumble after lightning flash!
	if _pending_thunder_timer > 0.0:
		_pending_thunder_timer -= delta
		if _pending_thunder_timer <= 0.0:
			_pending_thunder_timer = -1.0
			if not is_interior_muted and AudioManager != null and AudioManager.has_method("play_weather_thunder"):
				AudioManager.play_weather_thunder()

	# Periodic brief amber-cyan lightning flashes during Amber Storm (outdoors only!)
	if current_weather == "amber_storm" and not is_interior_muted:
		_lightning_cooldown -= delta
		if _lightning_cooldown <= 0.0:
			trigger_lightning_flash(1.0)
			_lightning_cooldown = randf_range(4.2, 8.5)
	else:
		_lightning_cooldown = minf(_lightning_cooldown, 3.5)


func trigger_lightning_flash(intensity: float = 1.0, schedule_thunder: bool = true) -> void:
	_lightning_flash = clampf(intensity, 0.25, 1.35)
	_lightning_is_cyan = (randf() < 0.42)
	if schedule_thunder:
		_pending_thunder_timer = randf_range(0.32, 0.72)
	lightning_flash_triggered.emit(_lightning_flash)


static func normalize_weather_id(raw: String) -> String:
	var k := raw.strip_edges().to_lower()
	if VALID_WEATHERS.has(k):
		return k
	match k:
		"ashfall", "ash", "volcanic":
			return "volcanic_ashfall"
		"rain", "monsoon", "drizzle":
			return "tropical_rain"
		"storm", "amber", "thunderstorm", "lightning":
			return "amber_storm"
		_:
			return "clear"


static func get_climate_key_for_zone(zone_id: String) -> String:
	var z := zone_id.strip_edges().to_lower()
	if z.contains("storm") or z.contains("lattice") or z.contains("amberlink") or z.contains("rift") or z.contains("kpg") or z.contains("crater") or z.contains("distortion"):
		return "amber_stormcrest"
	if z.contains("caldera") or z.contains("volcan") or z.contains("sparkcrag") or z.contains("ashcradle") or z.contains("rimwatch") or z.contains("geyserwind") or z.contains("obsidian") or z.contains("magma") or z.contains("trench"):
		return "volcanic_caldera"
	if z.contains("canopy") or z.contains("fernwood") or z.contains("bogstilt") or z.contains("tideglass") or z.contains("cycad") or z.contains("marsh") or z.contains("coast") or z.contains("tidepool") or z.contains("splice") or z.contains("atoll") or z.contains("reef"):
		return "tropical_canopy"
	return "temperate_basin"


func sync_from_game_state(emit_sig: bool = false) -> void:
	var saved_w := normalize_weather_id(GameState.current_weather if GameState != null else "clear")
	set_weather(saved_w, true, emit_sig)


func set_weather(preset: String, immediate: bool = false, emit_sig: bool = true) -> void:
	var clean := normalize_weather_id(preset)
	var changed := (clean != current_weather)
	_prev_profile = get_blended_lighting_overlay()
	current_weather = clean
	_target_profile = (WEATHER_PROFILES[clean] as Dictionary).duplicate(true)
	_transition_t = 1.0 if immediate else 0.0
	if immediate:
		_prev_profile = _target_profile.duplicate(true)

	if GameState != null:
		GameState.current_weather = current_weather

	if current_weather == "tropical_rain" and not is_interior_muted:
		apply_tropical_rain_botany_synergy()

	_sync_ambient_audio()

	if changed and emit_sig:
		weather_changed.emit(current_weather)


func is_roamer_weather_override_active() -> bool:
	return not roamer_weather_override_source.is_empty() and not roamer_weather_override_preset.is_empty()


func set_roamer_weather_override(weather_preset: String, source_species_id: String, immediate: bool = false) -> String:
	## Temporarily overrides the active route's overworld weather while Tornadus or Thundurus
	## is present on the player's route (Gen 5 BW Forces of Nature mechanic!).
	var clean_preset := normalize_weather_id(weather_preset)
	var clean_sp := source_species_id.strip_edges().to_lower()
	if not is_roamer_weather_override_active():
		_pre_roamer_weather_backup = current_weather
	roamer_weather_override_source = clean_sp
	roamer_weather_override_preset = clean_preset
	set_weather(clean_preset, immediate, true)
	if clean_preset == "amber_storm" and not is_interior_muted:
		trigger_lightning_flash(1.15, true)
	roamer_weather_override_changed.emit(clean_sp, clean_preset)
	return current_weather


func clear_roamer_weather_override(immediate: bool = false) -> String:
	## Restores the route's natural overworld weather once the Force of Nature leaves or is caught.
	if not is_roamer_weather_override_active():
		return current_weather
	var restore_w := _pre_roamer_weather_backup if not _pre_roamer_weather_backup.is_empty() else "clear"
	roamer_weather_override_source = ""
	roamer_weather_override_preset = ""
	_pre_roamer_weather_backup = ""
	set_weather(restore_w, immediate, true)
	roamer_weather_override_changed.emit("", current_weather)
	return current_weather


func roll_weather_for_zone(zone_id: String, immediate: bool = false) -> String:
	var climate := get_climate_key_for_zone(zone_id)
	var table: Array = CLIMATE_TABLES.get(climate, CLIMATE_TABLES["temperate_basin"]) as Array
	var total_w := 0
	for entry in table:
		total_w += maxi(1, int((entry as Dictionary).get("weight", 10)))
	var pick := randi_range(1, maxi(1, total_w))
	var accum := 0
	var chosen := "clear"
	for entry in table:
		var d := entry as Dictionary
		accum += maxi(1, int(d.get("weight", 10)))
		if pick <= accum:
			chosen = str(d.get("weather", "clear"))
			break
	battles_since_weather_roll = 0
	set_weather(chosen, immediate, true)
	return chosen


func on_outdoor_zone_entered(zone_id: String) -> String:
	var clean_z := zone_id.strip_edges().to_lower()
	var was_muted := is_interior_muted
	set_interior_muted(false)
	if clean_z != _last_outdoor_zone_id and not clean_z.is_empty():
		var is_first_zone := _last_outdoor_zone_id.is_empty()
		_last_outdoor_zone_id = clean_z
		if not is_first_zone:
			return roll_weather_for_zone(clean_z, false)
	if was_muted:
		_sync_ambient_audio()
	if current_weather == "tropical_rain":
		apply_tropical_rain_botany_synergy()
	return current_weather


func on_interior_entered() -> void:
	set_interior_muted(true)


func set_interior_muted(muted: bool) -> void:
	if is_interior_muted == muted:
		_sync_ambient_audio()
		return
	is_interior_muted = muted
	if muted:
		_lightning_flash = 0.0
		_pending_thunder_timer = -1.0
	_sync_ambient_audio()
	interior_muted_changed.emit(is_interior_muted)


func set_under_shelter(sheltered: bool) -> void:
	if is_under_shelter == sheltered:
		return
	is_under_shelter = sheltered
	_sync_ambient_audio()


func on_battle_completed(zone_id_override: String = "") -> bool:
	battles_since_weather_roll += 1
	if battles_since_weather_roll >= BATTLES_PER_WEATHER_ROLL:
		var zid := zone_id_override if not zone_id_override.is_empty() else (GameState.current_zone_id if GameState != null else "basalt_haven")
		roll_weather_for_zone(zid, false)
		return true
	return false


func on_player_rested(zone_id_override: String = "") -> String:
	var zid := zone_id_override if not zone_id_override.is_empty() else (GameState.current_zone_id if GameState != null else "basalt_haven")
	return roll_weather_for_zone(zid, true)


func apply_tropical_rain_botany_synergy() -> int:
	## Botany Synergy: Tropical Rain automatically waters all planted outdoor Berry Soil Patches!
	if GameState == null or current_weather != "tropical_rain":
		return 0
	return GameState.water_all_planted_berry_plots(false)


func _sync_ambient_audio() -> void:
	if AudioManager == null or not AudioManager.has_method("set_weather_ambient"):
		return
	AudioManager.set_weather_ambient(current_weather, is_interior_muted, is_under_shelter)


func get_transition_progress() -> float:
	return clampf(_transition_t, 0.0, 1.0)


func get_blended_lighting_overlay(weather_override: String = "") -> Dictionary:
	if not weather_override.is_empty():
		var ov_id := normalize_weather_id(weather_override)
		var prof: Dictionary = (WEATHER_PROFILES.get(ov_id, WEATHER_PROFILES["clear"]) as Dictionary).duplicate(true)
		prof["weather"] = ov_id
		prof["lightning_flash"] = _lightning_flash if ov_id == "amber_storm" else 0.0
		prof["lightning_color"] = Color("#62F2FF") if _lightning_is_cyan else Color("#FFD058")
		return prof
	if is_interior_muted:
		return (WEATHER_PROFILES["clear"] as Dictionary).duplicate(true)
	if _prev_profile.is_empty() or _target_profile.is_empty():
		return (WEATHER_PROFILES.get(current_weather, WEATHER_PROFILES["clear"]) as Dictionary).duplicate(true)
	var raw_t := clampf(_transition_t, 0.0, 1.0)
	var t := raw_t * raw_t * (3.0 - 2.0 * raw_t)
	var gr_a: float = float(_prev_profile.get("ground_roughness", -1.0))
	var gr_b: float = float(_target_profile.get("ground_roughness", -1.0))
	var gr_out: float = -1.0
	if gr_a >= 0.0 and gr_b >= 0.0:
		gr_out = lerpf(gr_a, gr_b, t)
	elif gr_b >= 0.0:
		gr_out = lerpf(0.92, gr_b, t)
	elif gr_a >= 0.0:
		gr_out = lerpf(gr_a, 0.92, t) if t < 0.99 else -1.0

	return {
		"weather": current_weather,
		"sun_energy_mult": lerpf(float(_prev_profile.get("sun_energy_mult", 1.0)), float(_target_profile.get("sun_energy_mult", 1.0)), t),
		"shadow_opacity_mult": lerpf(float(_prev_profile.get("shadow_opacity_mult", 1.0)), float(_target_profile.get("shadow_opacity_mult", 1.0)), t),
		"fog_tint": (_prev_profile.get("fog_tint", Color(0.8, 0.8, 0.76)) as Color).lerp(_target_profile.get("fog_tint", Color(0.8, 0.8, 0.76)) as Color, t),
		"fog_tint_weight": lerpf(float(_prev_profile.get("fog_tint_weight", 0.0)), float(_target_profile.get("fog_tint_weight", 0.0)), t),
		"fog_density_add": lerpf(float(_prev_profile.get("fog_density_add", 0.0)), float(_target_profile.get("fog_density_add", 0.0)), t),
		"sky_horizon_tint": (_prev_profile.get("sky_horizon_tint", Color(0.85, 0.88, 0.86)) as Color).lerp(_target_profile.get("sky_horizon_tint", Color(0.85, 0.88, 0.86)) as Color, t),
		"sky_tint_weight": lerpf(float(_prev_profile.get("sky_tint_weight", 0.0)), float(_target_profile.get("sky_tint_weight", 0.0)), t),
		"ambient_tint": (_prev_profile.get("ambient_tint", Color(0.78, 0.84, 0.92)) as Color).lerp(_target_profile.get("ambient_tint", Color(0.78, 0.84, 0.92)) as Color, t),
		"ambient_tint_weight": lerpf(float(_prev_profile.get("ambient_tint_weight", 0.0)), float(_target_profile.get("ambient_tint_weight", 0.0)), t),
		"ground_roughness": gr_out,
		"ash_weight": lerpf(float(_prev_profile.get("ash_weight", 0.0)), float(_target_profile.get("ash_weight", 0.0)), t),
		"rain_weight": lerpf(float(_prev_profile.get("rain_weight", 0.0)), float(_target_profile.get("rain_weight", 0.0)), t),
		"storm_weight": lerpf(float(_prev_profile.get("storm_weight", 0.0)), float(_target_profile.get("storm_weight", 0.0)), t),
		"lightning_flash": _lightning_flash,
		"lightning_color": Color("#62F2FF") if _lightning_is_cyan else Color("#FFD058"),
	}


func apply_weather_to_world_and_sun(
	world_env: WorldEnvironment,
	sun: DirectionalLight3D,
	ignore_interior_mute: bool = false,
	weather_override: String = ""
) -> Dictionary:
	## Layers dynamic weather lighting smoothly ON TOP of TimeOfDayManager (never clobbering Dusk/Night!).
	if is_interior_muted and not ignore_interior_mute and weather_override.is_empty():
		return (WEATHER_PROFILES["clear"] as Dictionary).duplicate(true)
	var ov := get_blended_lighting_overlay(weather_override)
	var flash: float = float(ov.get("lightning_flash", 0.0))
	var flash_col: Color = ov.get("lightning_color", Color("#FFD058")) as Color

	if is_instance_valid(world_env) and world_env.environment != null:
		var env := world_env.environment
		var fog_w: float = clampf(float(ov.get("fog_tint_weight", 0.0)), 0.0, 0.85)
		if fog_w > 0.005:
			env.fog_enabled = true
			env.fog_light_color = env.fog_light_color.lerp(ov["fog_tint"] as Color, fog_w)
			env.fog_density = clampf(env.fog_density + float(ov.get("fog_density_add", 0.0)), 0.004, 0.014)
		var amb_w: float = clampf(float(ov.get("ambient_tint_weight", 0.0)), 0.0, 0.75)
		if amb_w > 0.005:
			env.ambient_light_color = env.ambient_light_color.lerp(ov["ambient_tint"] as Color, amb_w)
		if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
			var sm := env.sky.sky_material as ProceduralSkyMaterial
			var sky_w: float = clampf(float(ov.get("sky_tint_weight", 0.0)), 0.0, 0.78)
			if sky_w > 0.005:
				sm.sky_horizon_color = sm.sky_horizon_color.lerp(ov["sky_horizon_tint"] as Color, sky_w)
				sm.sky_top_color = sm.sky_top_color.lerp((ov["fog_tint"] as Color).darkened(0.32), sky_w * 0.65)
		if flash > 0.01:
			env.ambient_light_color = env.ambient_light_color.lerp(flash_col, clampf(flash * 0.45, 0.0, 0.65))
		# Always preserve ACES + controlled HDR bloom threshold
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.glow_hdr_threshold = 1.15

	if is_instance_valid(sun):
		sun.light_energy = maxf(0.28, sun.light_energy * float(ov.get("sun_energy_mult", 1.0)))
		sun.shadow_opacity = clampf(sun.shadow_opacity * float(ov.get("shadow_opacity_mult", 1.0)), 0.36, 0.90)
		if flash > 0.01:
			sun.light_energy += flash * 1.45
			sun.light_color = sun.light_color.lerp(flash_col, clampf(flash * 0.65, 0.0, 0.80))

	return ov


static func sanitize_weather(preset: String) -> String:
	return normalize_weather_id(preset)


static func get_weather_display_name(preset: String) -> String:
	match normalize_weather_id(preset):
		"volcanic_ashfall":
			return "VOLCANIC ASHFALL"
		"tropical_rain":
			return "TROPICAL RAIN"
		"amber_storm":
			return "AMBER STORM"
		_:
			return "CLEAR"


static func get_weather_battle_banner(preset: String, classic: bool = false) -> String:
	if classic:
		match normalize_weather_id(preset):
			"volcanic_ashfall": return "ASHFALL   Fire & Rock +15%"
			"tropical_rain": return "RAIN   Water +20%   Fire -15%"
			"amber_storm": return "AMBER STORM   Electric, Bug & Dragon +15%"
		return ""
	match normalize_weather_id(preset):
		"volcanic_ashfall":
			return "VOLCANIC ASHFALL: Fire & Rock +15% • Cinders drop every 8s"
		"tropical_rain":
			return "TROPICAL RAIN: Water +20% / Fire -15% • Elec lock • +10% slide"
		"amber_storm":
			return "AMBER STORM: Elec/Bug/Dragon +15% • Guard +15% • Static 7s"
		_:
			return ""


static func get_weather_banner_color(preset: String) -> Color:
	return get_weather_accent_color(preset)


static func get_weather_accent_color(preset: String) -> Color:
	match normalize_weather_id(preset):
		"volcanic_ashfall":
			return Color("#FF7A38")
		"tropical_rain":
			return Color("#4AC8E8")
		"amber_storm":
			return Color("#FFB830")
		_:
			return Color(0.92, 0.72, 0.30)
