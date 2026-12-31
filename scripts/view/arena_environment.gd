class_name ArenaEnvironment
extends Node2D

## Syncs BattleArena backdrop palette, ambient weather, and real-time telegraphed
## Apex Trial / Syndicate Boss arena hazard presets:
##  - caldera_vents: 1.4s pulsing orange magma vent telegraph -> Fire chip + Burn chance
##  - storm_conduits: crackling cyan lane sweeps -> Electric chip + brief Speed drop
##  - canopy_spores: drifting emerald spore clouds -> Poison/Sleep pressure if lingering
##  - tectonic_pulses: expanding center shockwaves -> Rock/Ground chip + knockback (grounded only)

signal environment_applied(habitat_id: String, weather: int)
signal hazard_preset_started(preset_id: String)
signal hazard_telegraph_spawned(preset_id: String, center: Vector2)
signal hazard_triggered(preset_id: String, affected_count: int)
signal tri_era_shifted(era_name: String, hazard_id: String)

const THEME_PALETTES: Dictionary = {
	"forest": {
		"sky_top": Color(0.14, 0.36, 0.56),
		"sky_horizon": Color(0.44, 0.68, 0.66),
		"ground_tint": Color(1.0, 1.0, 1.0),
	},
	"marsh": {
		"sky_top": Color(0.16, 0.28, 0.32),
		"sky_horizon": Color(0.36, 0.52, 0.46),
		"ground_tint": Color(0.84, 0.94, 0.86),
	},
	"coastal": {
		"sky_top": Color(0.12, 0.42, 0.70),
		"sky_horizon": Color(0.54, 0.82, 0.92),
		"ground_tint": Color(0.92, 0.98, 1.0),
	},
	"volcanic": {
		"sky_top": Color(0.36, 0.14, 0.10),
		"sky_horizon": Color(0.76, 0.36, 0.18),
		"ground_tint": Color(1.0, 0.84, 0.74),
	},
	"ruins": {
		"sky_top": Color(0.16, 0.14, 0.28),
		"sky_horizon": Color(0.42, 0.34, 0.56),
		"ground_tint": Color(0.88, 0.84, 0.98),
	},
}

const AMBIENT_WEATHER_DURATION: float = 9999.0
const TRI_ERA_SHIFT_INTERVAL: float = 12.0
const VALID_HAZARD_PRESETS: Array[String] = [
	"caldera_vents",
	"storm_conduits",
	"canopy_spores",
	"tectonic_pulses",
	"extinction_gravity",
	"tri_era_conduit_shift",
	"weather_ashfall_cinder",
	"weather_amber_storm_arc",
]
const WEATHER_ASHFALL_INTERVAL: float = 8.0
const WEATHER_AMBER_STORM_INTERVAL: float = 7.0
const AMBER_ENERGIZE_ABILITIES: Array[String] = [
	"volt_absorb",
	"lightning_rod",
	"motor_drive",
	"static",
	"galvanize",
	"amber_surge",
	"amber_coat",
	"solar_amber",
	"pollen_shield",
]
const TRI_ERA_CYCLE_ORDER: Array[Dictionary] = [
	{ "era": "TRIASSIC",   "hazard": "caldera_vents",  "color": Color(1.0, 0.48, 0.18) },
	{ "era": "JURASSIC",   "hazard": "canopy_spores",  "color": Color(0.28, 0.92, 0.48) },
	{ "era": "CRETACEOUS", "hazard": "storm_conduits", "color": Color(0.20, 0.90, 1.0) },
]

var active_habitat_id: String = "fernhollow_camp"
var active_theme: String = "forest"
var active_time_phase: String = "day"
var active_overworld_weather: String = "clear"
var active_ambient_weather: int = GameState.Weather.NONE
var arena_mode: String = "natural" # "natural" (zero bleachers/crowd) | "stadium" (official Gym/E4/Champion/Tower/Dojo)
var show_spectators: bool = false
var sky_top_color: Color = Color(0.14, 0.36, 0.56)
var sky_horizon_color: Color = Color(0.44, 0.68, 0.66)
var ground_tint: Color = Color.WHITE

# Real-Time Arena Hazard State
var combat_paused: bool = false
var turn_based_mode: bool = false
var active_hazard_preset_id: String = ""
var alternating_presets: PackedStringArray = PackedStringArray()
var arena_bounds: Rect2 = Rect2(44.0, 82.0, 296.0, 96.0)
var hazard_cycle_interval: float = 4.2

var _tracked_battlers: Array[ArenaBattler] = []
var _hazard_timer: float = 0.0
var _weather_hazard_timer: float = 0.0
var _alternating_idx: int = 0
var _active_hazards: Array[Dictionary] = []
var _anim_time: float = 0.0
var _is_tri_era_shift_mode: bool = false
var _tri_era_cycle_idx: int = 0
var _active_tri_era_name: String = ""
var _active_tri_era_color: Color = Color(1.0, 0.78, 0.24)

# Procedural Field VFX (Weather, Terrain, Screens, Entry Hazards & Clear Rings)
var _clear_rings: Array[Dictionary] = []
var _env_weather_particles: CPUParticles2D = null
var _env_terrain_particles: CPUParticles2D = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 4
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if not is_in_group("arena_environment"):
		add_to_group("arena_environment")

	if not GameState.weather_changed.is_connected(_on_field_weather_changed):
		GameState.weather_changed.connect(_on_field_weather_changed)
	if not GameState.terrain_changed.is_connected(_on_field_terrain_changed):
		GameState.terrain_changed.connect(_on_field_terrain_changed)
	if not GameState.hazards_changed.is_connected(_on_field_state_dirty):
		GameState.hazards_changed.connect(_on_field_state_dirty)
	if not GameState.screens_changed.is_connected(_on_field_state_dirty):
		GameState.screens_changed.connect(_on_field_state_dirty)
	if not GameState.trick_room_changed.is_connected(_on_trick_room_changed):
		GameState.trick_room_changed.connect(_on_trick_room_changed)

	_rebuild_env_weather_particles(GameState.active_weather)
	_rebuild_env_terrain_particles(GameState.active_terrain)
	queue_redraw()


func _exit_tree() -> void:
	if GameState.weather_changed.is_connected(_on_field_weather_changed):
		GameState.weather_changed.disconnect(_on_field_weather_changed)
	if GameState.terrain_changed.is_connected(_on_field_terrain_changed):
		GameState.terrain_changed.disconnect(_on_field_terrain_changed)
	if GameState.hazards_changed.is_connected(_on_field_state_dirty):
		GameState.hazards_changed.disconnect(_on_field_state_dirty)
	if GameState.screens_changed.is_connected(_on_field_state_dirty):
		GameState.screens_changed.disconnect(_on_field_state_dirty)
	if GameState.trick_room_changed.is_connected(_on_trick_room_changed):
		GameState.trick_room_changed.disconnect(_on_trick_room_changed)


func _on_field_weather_changed(new_weather: int, _duration: float) -> void:
	_rebuild_env_weather_particles(new_weather)
	queue_redraw()


func _on_field_terrain_changed(new_terrain: int, _duration: float) -> void:
	_rebuild_env_terrain_particles(new_terrain)
	queue_redraw()


func _on_field_state_dirty(_side: String = "", _payload: Dictionary = {}) -> void:
	queue_redraw()


func _on_trick_room_changed(_active: bool, _time_left: float) -> void:
	queue_redraw()


func spawn_hazard_clear_ring(center: Vector2, color: Color = Color(0.35, 0.94, 1.0)) -> void:
	_clear_rings.append({
		"center": center,
		"color": color,
		"elapsed": 0.0,
		"duration": 0.55,
		"max_radius": 132.0,
	})
	queue_redraw()


func get_active_clear_ring_count() -> int:
	return _clear_rings.size()


static func resolve_arena_presentation(battle_context: Dictionary) -> Dictionary:
	## Strict Context-Based Spectator & Stadium Gating:
	##  - show_spectators = true ("stadium"): ONLY Apex Trials (Gyms), Elite 4 / Circuit Council,
	##    Champion / Cup Finals, and Battle Tower / Dojo Exhibition matches.
	##  - show_spectators = false ("natural"): Wild encounters, Route Trainer battles, Rival ambushes,
	##    Amber Syndicate skirmishes, and Legendary / Boss encounters (zero bleachers, zero crowd!).
	if battle_context.has("show_spectators"):
		var explicit_spec := bool(battle_context.get("show_spectators", false))
		return {
			"arena_mode": "stadium" if explicit_spec else "natural",
			"show_spectators": explicit_spec,
		}
	var explicit_mode := str(battle_context.get("arena_mode", "")).strip_edges().to_lower()
	if explicit_mode == "stadium":
		return { "arena_mode": "stadium", "show_spectators": true }
	if explicit_mode == "natural":
		return { "arena_mode": "natural", "show_spectators": false }

	var mode := str(battle_context.get("mode", "wild")).strip_edges().to_lower()
	var tid := str(battle_context.get("trainer_id", "")).strip_edges().to_lower()
	var tname := str(battle_context.get("trainer_name", "")).strip_edges().to_lower()
	var trial_id := str(battle_context.get("trial_id", battle_context.get("apex_trial_id", ""))).strip_edges().to_lower()
	var council_id := str(battle_context.get("councilor_id", "")).strip_edges().to_lower()
	var combined := "%s %s %s %s" % [tid, tname, trial_id, council_id]

	# 1. Explicit Official Competitive Stadium Matches ALWAYS get bleachers + pixel-art crowd
	#    (Check Champion FIRST because Champion Vex is a Champion Finals match, not a route Rival ambush!)
	var is_champion := (
		bool(battle_context.get("is_champion_battle", false))
		or bool(battle_context.get("is_cup_final", false))
		or bool(battle_context.get("is_tournament_match", false))
		or bool(battle_context.get("is_tournament", false))
		or combined.contains("champion")
		or combined.contains("cup_final")
	)
	if is_champion:
		return { "arena_mode": "stadium", "show_spectators": true }

	var is_elite_or_council := (
		bool(battle_context.get("is_epoch_councilor", false))
		or bool(battle_context.get("is_elite_four", false))
		or bool(battle_context.get("is_council_battle", false))
		or not council_id.is_empty()
		or combined.contains("council_")
		or combined.contains("councilor")
		or combined.contains("elite_four")
	)
	if is_elite_or_council:
		return { "arena_mode": "stadium", "show_spectators": true }

	var is_tower_or_dojo := (
		bool(battle_context.get("is_battle_tower", false))
		or bool(battle_context.get("is_tower_boss", false))
		or bool(battle_context.get("is_dojo_rematch", false))
		or bool(battle_context.get("is_dojo_exhibition", false))
		or bool(battle_context.get("is_exhibition_match", false))
		or bool(battle_context.get("is_dojo_training", false))
	)
	if is_tower_or_dojo:
		return { "arena_mode": "stadium", "show_spectators": true }

	# 2. Hard exclusions: Wild, Legendary / Boss, Chimera Climax, Expedition, Amber Syndicate, Rival ambushes
	var is_legendary_or_boss := (
		bool(battle_context.get("is_legendary", false))
		or bool(battle_context.get("is_legendary_encounter", false))
		or bool(battle_context.get("is_chimera_climax", false))
		or bool(battle_context.get("is_wild_boss", false))
		or bool(battle_context.get("is_boss_encounter", false))
		or bool(battle_context.get("is_expedition_battle", false))
	)
	if mode == "wild" or is_legendary_or_boss:
		return { "arena_mode": "natural", "show_spectators": false }

	var is_syndicate_or_rival := (
		bool(battle_context.get("is_syndicate_boss", false))
		or bool(battle_context.get("is_syndicate", false))
		or bool(battle_context.get("is_syndicate_ambush", false))
		or bool(battle_context.get("is_rival_battle", false))
		or combined.contains("syndicate")
		or combined.contains("grunt")
		or combined.contains("vespera")
		or combined.contains("korr")
		or combined.contains("sera")
		or combined.contains("rival")
		or combined.contains("vex")
	)
	if is_syndicate_or_rival:
		return { "arena_mode": "natural", "show_spectators": false }

	# 3. Apex Trials (Gyms) -> Official Stadium + Crowd!
	var is_apex_gym := (
		bool(battle_context.get("is_apex_trial", false))
		or bool(battle_context.get("is_gym", false))
		or bool(battle_context.get("is_gym_leader", false))
		or not trial_id.is_empty()
		or not str(battle_context.get("gym_id", "")).strip_edges().is_empty()
		or combined.contains("warden")
		or combined.contains("gym_leader")
	)
	if is_apex_gym:
		return { "arena_mode": "stadium", "show_spectators": true }

	# 4. Default (Regular Route Trainers, field skirmishes, etc.) -> Natural habitat battleground, ZERO crowd!
	return { "arena_mode": "natural", "show_spectators": false }


func configure_arena_mode(battle_context: Dictionary) -> Dictionary:
	var pres := resolve_arena_presentation(battle_context)
	arena_mode = str(pres.get("arena_mode", "natural"))
	show_spectators = bool(pres.get("show_spectators", false))
	return pres


func has_active_field_visuals() -> bool:
	if not active_hazard_preset_id.is_empty() or not _active_hazards.is_empty() or not _clear_rings.is_empty():
		return true
	if active_overworld_weather != "clear":
		return true
	if GameState.active_weather != GameState.Weather.NONE or GameState.active_terrain != GameState.Terrain.NONE:
		return true
	if GameState.is_trick_room_active():
		return true
	if GameState.has_any_hazards("player") or GameState.has_any_hazards("enemy"):
		return true
	for side in ["player", "enemy"]:
		for scr in ["reflect", "light_screen", "aurora_veil", "tailwind"]:
			if GameState.has_side_screen(side, scr):
				return true
	return false


func get_visual_state_summary() -> Dictionary:
	return {
		"weather": GameState.active_weather,
		"overworld_weather": active_overworld_weather,
		"terrain": GameState.active_terrain,
		"trick_room": GameState.is_trick_room_active(),
		"player_hazards": GameState.get_side_hazards("player"),
		"enemy_hazards": GameState.get_side_hazards("enemy"),
		"player_screens": GameState.get_side_screens("player"),
		"enemy_screens": GameState.get_side_screens("enemy"),
		"clear_rings": _clear_rings.size(),
		"has_weather_particles": is_instance_valid(_env_weather_particles),
		"has_terrain_particles": is_instance_valid(_env_terrain_particles),
	}


func _rebuild_env_weather_particles(weather: int) -> void:
	if is_instance_valid(_env_weather_particles):
		_env_weather_particles.queue_free()
		_env_weather_particles = null
	if weather == GameState.Weather.NONE:
		return

	var p := CPUParticles2D.new()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.preprocess = 0.4
	p.z_index = 2
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE

	match weather:
		GameState.Weather.SUN:
			p.position = arena_bounds.position + Vector2(arena_bounds.size.x * 0.5, arena_bounds.size.y * 0.4)
			p.emission_rect_extents = Vector2(arena_bounds.size.x * 0.5, arena_bounds.size.y * 0.45)
			p.amount = 18
			p.lifetime = 2.0
			p.direction = Vector2(0.12, -1.0)
			p.spread = 24.0
			p.gravity = Vector2.ZERO
			p.initial_velocity_min = 10.0
			p.initial_velocity_max = 22.0
			p.scale_amount_min = 1.5
			p.scale_amount_max = 2.8
			p.color = Color(1.0, 0.88, 0.36, 0.55)
		GameState.Weather.RAIN:
			p.position = Vector2(arena_bounds.position.x + arena_bounds.size.x * 0.55, arena_bounds.position.y - 16.0)
			p.emission_rect_extents = Vector2(arena_bounds.size.x * 0.65, 4.0)
			p.amount = 48
			p.lifetime = 0.65
			p.direction = Vector2(-0.28, 1.0)
			p.spread = 4.0
			p.gravity = Vector2(-30.0, 260.0)
			p.initial_velocity_min = 210.0
			p.initial_velocity_max = 310.0
			p.scale_amount_min = 1.2
			p.scale_amount_max = 2.0
			p.color = Color(0.55, 0.84, 1.0, 0.68)
		GameState.Weather.SANDSTORM:
			p.position = Vector2(arena_bounds.end.x + 12.0, arena_bounds.position.y + arena_bounds.size.y * 0.5)
			p.emission_rect_extents = Vector2(6.0, arena_bounds.size.y * 0.55)
			p.amount = 46
			p.lifetime = 0.95
			p.direction = Vector2(-1.0, 0.14)
			p.spread = 10.0
			p.gravity = Vector2(-95.0, 12.0)
			p.initial_velocity_min = 200.0
			p.initial_velocity_max = 320.0
			p.scale_amount_min = 1.5
			p.scale_amount_max = 2.8
			p.color = Color(0.90, 0.74, 0.44, 0.70)
		GameState.Weather.SNOW:
			p.position = Vector2(arena_bounds.position.x + arena_bounds.size.x * 0.5, arena_bounds.position.y - 12.0)
			p.emission_rect_extents = Vector2(arena_bounds.size.x * 0.6, 4.0)
			p.amount = 42
			p.lifetime = 2.4
			p.direction = Vector2(-0.18, 1.0)
			p.spread = 22.0
			p.gravity = Vector2(-8.0, 24.0)
			p.initial_velocity_min = 24.0
			p.initial_velocity_max = 52.0
			p.scale_amount_min = 1.5
			p.scale_amount_max = 2.8
			p.color = Color(0.86, 0.96, 1.0, 0.82)

	add_child(p)
	p.emitting = true
	_env_weather_particles = p


func _rebuild_env_terrain_particles(terrain: int) -> void:
	if is_instance_valid(_env_terrain_particles):
		_env_terrain_particles.queue_free()
		_env_terrain_particles = null
	if terrain == GameState.Terrain.NONE:
		return

	var p := CPUParticles2D.new()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.preprocess = 0.35
	p.z_index = 1
	p.position = arena_bounds.position + arena_bounds.size * 0.5
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = arena_bounds.size * 0.48
	p.gravity = Vector2.ZERO
	p.amount = 22

	match terrain:
		GameState.Terrain.ELECTRIC:
			p.lifetime = 0.60
			p.direction = Vector2(0.0, -1.0)
			p.spread = 35.0
			p.initial_velocity_min = 28.0
			p.initial_velocity_max = 60.0
			p.scale_amount_min = 1.4
			p.scale_amount_max = 2.4
			p.color = Color(1.0, 0.92, 0.28, 0.78)
		GameState.Terrain.GRASSY:
			p.lifetime = 1.6
			p.direction = Vector2(0.2, -1.0)
			p.spread = 36.0
			p.initial_velocity_min = 10.0
			p.initial_velocity_max = 22.0
			p.scale_amount_min = 1.8
			p.scale_amount_max = 2.8
			p.color = Color(0.38, 0.94, 0.48, 0.72)
		GameState.Terrain.PSYCHIC:
			p.lifetime = 1.5
			p.direction = Vector2(0.0, -1.0)
			p.spread = 22.0
			p.initial_velocity_min = 14.0
			p.initial_velocity_max = 28.0
			p.scale_amount_min = 1.8
			p.scale_amount_max = 3.2
			p.color = Color(0.95, 0.44, 0.88, 0.74)
		GameState.Terrain.MISTY:
			p.lifetime = 2.0
			p.direction = Vector2(1.0, -0.1)
			p.spread = 16.0
			p.initial_velocity_min = 10.0
			p.initial_velocity_max = 20.0
			p.scale_amount_min = 2.4
			p.scale_amount_max = 4.0
			p.color = Color(0.98, 0.74, 0.92, 0.42)

	add_child(p)
	p.emitting = true
	_env_terrain_particles = p


func set_habitat(habitat_id: String) -> void:
	## Direct habitat setter supporting all 8 BattleArenaShowcase habitats as well as overworld habitat IDs.
	var key := habitat_id.strip_edges().to_lower()
	if key.is_empty():
		key = "triassic_basin"
	active_habitat_id = key
	match key:
		"volcanic_caldera", "obsidian_badlands":
			active_theme = "volcanic"
		"coastal_lagoon", "sunken_reef":
			active_theme = "coastal"
		"amber_canopy", "triassic_basin":
			active_theme = "forest"
		"glacial_ridge", "chrono_ossuary":
			active_theme = "ruins"
		_:
			var cfg: Dictionary = GameState.get_habitat_config(key) if GameState != null else {}
			active_theme = str(cfg.get("arena_theme", "forest"))
	var pal: Dictionary = THEME_PALETTES.get(active_theme, THEME_PALETTES["forest"]) as Dictionary
	sky_top_color = pal["sky_top"] as Color
	sky_horizon_color = pal["sky_horizon"] as Color
	ground_tint = pal["ground_tint"] as Color
	queue_redraw()
	environment_applied.emit(active_habitat_id, active_ambient_weather)


func apply_habitat(habitat_id: String = "", weather: int = -1, sync_battle_weather: bool = true) -> void:
	var key := habitat_id.strip_edges().to_lower()
	if key.is_empty():
		key = GameState.current_habitat_id
	active_habitat_id = key

	var cfg: Dictionary = GameState.get_habitat_config(key)
	active_theme = str(cfg.get("arena_theme", "forest"))
	var pal: Dictionary = THEME_PALETTES.get(active_theme, THEME_PALETTES["forest"]) as Dictionary
	sky_top_color = pal["sky_top"] as Color
	sky_horizon_color = pal["sky_horizon"] as Color
	ground_tint = pal["ground_tint"] as Color

	active_ambient_weather = weather if weather >= GameState.Weather.NONE else GameState.current_overworld_weather
	if TimeOfDayManager != null:
		apply_time_of_day(TimeOfDayManager.current_phase)
	if sync_battle_weather:
		if active_ambient_weather != GameState.Weather.NONE:
			GameState.set_weather(active_ambient_weather, AMBIENT_WEATHER_DURATION)
		else:
			GameState.clear_weather()

	environment_applied.emit(active_habitat_id, active_ambient_weather)


func apply_time_of_day(phase_name: String) -> void:
	## Syncs outdoor battle sky & ground grading to TimeOfDayManager.current_phase!
	var p := phase_name.strip_edges().to_lower()
	if p.is_empty():
		p = "day"
	active_time_phase = p
	# Keep volcanic/ruin subterranean overrides grounded while tinting outdoor skies cleanly
	if active_theme == "volcanic":
		return
	var pal: Dictionary = THEME_PALETTES.get(active_theme, THEME_PALETTES["forest"]) as Dictionary
	var base_top: Color = pal["sky_top"] as Color
	var base_hor: Color = pal["sky_horizon"] as Color
	var base_gnd: Color = pal["ground_tint"] as Color
	match p:
		"dawn":
			sky_top_color = base_top.lerp(Color(0.26, 0.38, 0.60), 0.55)
			sky_horizon_color = base_hor.lerp(Color(0.96, 0.72, 0.52), 0.65)
			ground_tint = base_gnd.lerp(Color(1.0, 0.90, 0.80), 0.35)
		"dusk":
			sky_top_color = base_top.lerp(Color(0.18, 0.22, 0.44), 0.68)
			sky_horizon_color = base_hor.lerp(Color(0.95, 0.52, 0.26), 0.78)
			ground_tint = base_gnd.lerp(Color(0.96, 0.76, 0.60), 0.42)
		"night":
			sky_top_color = Color(0.05, 0.08, 0.20)
			sky_horizon_color = Color(0.14, 0.20, 0.38)
			ground_tint = base_gnd.lerp(Color(0.62, 0.70, 0.92), 0.52)
		_:
			sky_top_color = base_top
			sky_horizon_color = base_hor
			ground_tint = base_gnd
	queue_redraw()


func apply_overworld_weather(weather_id: String, battlers: Array[ArenaBattler] = []) -> void:
	## Syncs dynamic outdoor WeatherManager presets into ArenaEnvironment hazards & sky grading!
	var clean: String = WeatherManager.sanitize_weather(weather_id) if WeatherManager != null else weather_id.strip_edges().to_lower()
	if not clean in ["clear", "volcanic_ashfall", "tropical_rain", "amber_storm"]:
		clean = "clear"
	active_overworld_weather = clean
	_weather_hazard_timer = 0.0
	if not battlers.is_empty():
		_tracked_battlers = battlers.duplicate()

	match active_overworld_weather:
		"volcanic_ashfall":
			sky_top_color = sky_top_color.lerp(Color(0.24, 0.21, 0.22), 0.42)
			sky_horizon_color = sky_horizon_color.lerp(Color(0.76, 0.44, 0.26), 0.48)
			ground_tint = ground_tint.lerp(Color(0.92, 0.80, 0.72), 0.30)
		"tropical_rain":
			sky_top_color = sky_top_color.lerp(Color(0.22, 0.34, 0.40), 0.46)
			sky_horizon_color = sky_horizon_color.lerp(Color(0.36, 0.50, 0.54), 0.48)
			ground_tint = ground_tint.lerp(Color(0.80, 0.90, 0.94), 0.30)
		"amber_storm":
			sky_top_color = sky_top_color.lerp(Color(0.18, 0.14, 0.28), 0.58)
			sky_horizon_color = sky_horizon_color.lerp(Color(0.68, 0.50, 0.30), 0.52)
			ground_tint = ground_tint.lerp(Color(0.86, 0.78, 0.70), 0.36)

	queue_redraw()


func trigger_trial_hazard_preset(preset_id: String, battlers: Array[ArenaBattler] = []) -> bool:
	var key := preset_id.strip_edges().to_lower()
	if not VALID_HAZARD_PRESETS.has(key):
		return false

	_tracked_battlers = battlers.duplicate()
	_active_hazards.clear()

	if key == "tri_era_conduit_shift":
		_is_tri_era_shift_mode = true
		_tri_era_cycle_idx = 0
		active_hazard_preset_id = "tri_era_conduit_shift"
		alternating_presets = PackedStringArray(["caldera_vents", "canopy_spores", "storm_conduits"])
		_alternating_idx = 0
		hazard_cycle_interval = TRI_ERA_SHIFT_INTERVAL
		_active_tri_era_name = str(TRI_ERA_CYCLE_ORDER[0]["era"])
		_active_tri_era_color = TRI_ERA_CYCLE_ORDER[0]["color"] as Color
		_hazard_timer = TRI_ERA_SHIFT_INTERVAL * 0.75 # First era pulse arrives briskly, then every 12.0s
		hazard_preset_started.emit("tri_era_conduit_shift")
		queue_redraw()
		return true

	_is_tri_era_shift_mode = false
	_active_tri_era_name = ""
	hazard_cycle_interval = 4.2
	alternating_presets = PackedStringArray([key])
	_alternating_idx = 0
	active_hazard_preset_id = key
	_hazard_timer = hazard_cycle_interval * 0.65 # First telegraph appears briskly
	hazard_preset_started.emit(key)
	queue_redraw()
	return true


func trigger_alternating_hazards(preset_ids: PackedStringArray, battlers: Array[ArenaBattler] = []) -> bool:
	var clean := PackedStringArray()
	for raw in preset_ids:
		var k := str(raw).strip_edges().to_lower()
		if VALID_HAZARD_PRESETS.has(k):
			clean.append(k)
	if clean.is_empty():
		return false
	alternating_presets = clean
	_alternating_idx = 0
	active_hazard_preset_id = clean[0]
	_tracked_battlers = battlers.duplicate()
	_active_hazards.clear()
	_hazard_timer = hazard_cycle_interval * 0.65
	hazard_preset_started.emit(active_hazard_preset_id)
	queue_redraw()
	return true


func clear_trial_hazards() -> void:
	active_hazard_preset_id = ""
	alternating_presets = PackedStringArray()
	_active_hazards.clear()
	_hazard_timer = 0.0
	_is_tri_era_shift_mode = false
	_tri_era_cycle_idx = 0
	_active_tri_era_name = ""
	hazard_cycle_interval = 4.2
	queue_redraw()


func get_active_tri_era_name() -> String:
	return _active_tri_era_name


func get_active_hazard_count() -> int:
	return _active_hazards.size()


# The classic controller resolves field effects by turn. Timed arena attacks
# require movement and belong exclusively to real-time battles. Keep the
# preset so switching back can start a fresh, fully telegraphed cycle.
func set_turn_based_mode(enabled: bool) -> void:
	turn_based_mode = enabled
	if enabled:
		_active_hazards.clear()
		_hazard_timer = 0.0
		_weather_hazard_timer = 0.0
		queue_redraw()


func _process(delta: float) -> void:
	if not has_active_field_visuals() or combat_paused:
		return
	if is_inside_tree() and get_tree() != null and get_tree().paused:
		return

	_anim_time += delta
	if turn_based_mode:
		_tick_clear_rings(delta)
		queue_redraw()
		return
	if not alternating_presets.is_empty():
		_hazard_timer += delta
		if _hazard_timer >= hazard_cycle_interval:
			_hazard_timer = 0.0
			if _is_tri_era_shift_mode:
				spawn_hazard_event("tri_era_conduit_shift")
			else:
				var next_preset: String = alternating_presets[_alternating_idx % alternating_presets.size()]
				_alternating_idx += 1
				active_hazard_preset_id = next_preset
				spawn_hazard_event(next_preset)

	# Dynamic Overworld Weather PB Ranked telegraphed battle hazards (Ashfall every 8s / Amber Storm every 7s)
	if active_overworld_weather == "volcanic_ashfall":
		_weather_hazard_timer += delta
		if _weather_hazard_timer >= WEATHER_ASHFALL_INTERVAL:
			_weather_hazard_timer = 0.0
			spawn_hazard_event("weather_ashfall_cinder")
	elif active_overworld_weather == "amber_storm":
		_weather_hazard_timer += delta
		if _weather_hazard_timer >= WEATHER_AMBER_STORM_INTERVAL:
			_weather_hazard_timer = 0.0
			spawn_hazard_event("weather_amber_storm_arc")

	_tick_active_hazards(delta)
	_tick_clear_rings(delta)
	queue_redraw()


func _tick_clear_rings(delta: float) -> void:
	if _clear_rings.is_empty():
		return
	var alive: Array[Dictionary] = []
	for ring in _clear_rings:
		ring["elapsed"] = float(ring["elapsed"]) + delta
		if float(ring["elapsed"]) < float(ring["duration"]):
			alive.append(ring)
	_clear_rings = alive


func spawn_hazard_event(preset_id: String = "") -> Dictionary:
	if turn_based_mode:
		return {}
	var key := preset_id.strip_edges().to_lower()
	if key.is_empty():
		key = active_hazard_preset_id
	if not VALID_HAZARD_PRESETS.has(key):
		return {}

	if key == "tri_era_conduit_shift":
		var entry: Dictionary = TRI_ERA_CYCLE_ORDER[_tri_era_cycle_idx % TRI_ERA_CYCLE_ORDER.size()]
		_tri_era_cycle_idx += 1
		_active_tri_era_name = str(entry["era"])
		_active_tri_era_color = entry["color"] as Color
		var era_hazard_id: String = str(entry["hazard"])
		tri_era_shifted.emit(_active_tri_era_name, era_hazard_id)
		var spawned := spawn_hazard_event(era_hazard_id)
		if not spawned.is_empty():
			spawned["tri_era"] = _active_tri_era_name
		return spawned

	var center := arena_bounds.position + arena_bounds.size * 0.5
	var h: Dictionary = {}
	match key:
		"caldera_vents":
			var target_pos := _pick_battler_or_arena_point()
			h = {
				"kind": "caldera_vents",
				"phase": "telegraph",
				"pos": target_pos,
				"radius": 34.0,
				"elapsed": 0.0,
				"telegraph_dur": 1.4,
				"active_dur": 0.45,
				"triggered": false,
			}
		"storm_conduits":
			var lane_y := randf_range(arena_bounds.position.y + 18.0, arena_bounds.end.y - 18.0)
			h = {
				"kind": "storm_conduits",
				"phase": "telegraph",
				"pos": Vector2(center.x, lane_y),
				"lane_half_h": 18.0,
				"elapsed": 0.0,
				"telegraph_dur": 1.25,
				"active_dur": 0.55,
				"triggered": false,
			}
		"canopy_spores":
			var drift_start := Vector2(randf_range(arena_bounds.position.x + 28.0, arena_bounds.end.x - 28.0), center.y)
			h = {
				"kind": "canopy_spores",
				"phase": "telegraph",
				"pos": drift_start,
				"vel": Vector2(randf_range(-16.0, 16.0), randf_range(-8.0, 8.0)),
				"radius": 32.0,
				"elapsed": 0.0,
				"telegraph_dur": 1.1,
				"active_dur": 2.4,
				"tick_accum": 0.0,
				"triggered": false,
			}
		"tectonic_pulses":
			h = {
				"kind": "tectonic_pulses",
				"phase": "telegraph",
				"pos": center,
				"radius": 10.0,
				"max_radius": 148.0,
				"elapsed": 0.0,
				"telegraph_dur": 1.2,
				"active_dur": 0.75,
				"triggered": false,
			}
		"extinction_gravity":
			h = {
				"kind": "extinction_gravity",
				"phase": "telegraph",
				"pos": center,
				"radius": 132.0,
				"max_radius": 132.0,
				"elapsed": 0.0,
				"telegraph_dur": 1.3,
				"active_dur": 0.70,
				"triggered": false,
			}
		"weather_ashfall_cinder":
			var cinder_pos := _pick_battler_or_arena_point()
			h = {
				"kind": "weather_ashfall_cinder",
				"phase": "telegraph",
				"pos": cinder_pos,
				"radius": 32.0,
				"elapsed": 0.0,
				"telegraph_dur": 1.35,
				"active_dur": 0.45,
				"triggered": false,
			}
		"weather_amber_storm_arc":
			var arc_pos := _pick_battler_or_arena_point()
			h = {
				"kind": "weather_amber_storm_arc",
				"phase": "telegraph",
				"pos": arc_pos,
				"radius": 36.0,
				"elapsed": 0.0,
				"telegraph_dur": 1.20,
				"active_dur": 0.45,
				"triggered": false,
			}

	_active_hazards.append(h)
	hazard_telegraph_spawned.emit(key, h["pos"] as Vector2)
	return h


func _pick_battler_or_arena_point() -> Vector2:
	var living := _get_living_battlers()
	if not living.is_empty():
		var chosen: ArenaBattler = living[randi() % living.size()]
		return chosen.global_position
	return Vector2(
		randf_range(arena_bounds.position.x + 32.0, arena_bounds.end.x - 32.0),
		randf_range(arena_bounds.position.y + 20.0, arena_bounds.end.y - 20.0)
	)


func _get_living_battlers() -> Array[ArenaBattler]:
	var result: Array[ArenaBattler] = []
	if not _tracked_battlers.is_empty():
		for b in _tracked_battlers:
			if is_instance_valid(b) and b.hp > 0 and b.state != ArenaBattler.State.FAINT:
				result.append(b)
		return result
	if is_inside_tree() and get_tree() != null:
		for group_name in ["player_battlers", "enemy_battlers"]:
			for node in get_tree().get_nodes_in_group(group_name):
				if node is ArenaBattler:
					var ab := node as ArenaBattler
					if ab.hp > 0 and ab.state != ArenaBattler.State.FAINT and not result.has(ab):
						result.append(ab)
	return result


func _tick_active_hazards(delta: float) -> void:
	var surviving: Array[Dictionary] = []
	for h in _active_hazards:
		var kind: String = str(h["kind"])
		# Tropical Rain waters down Fire ground hazards twice as fast!
		var rain_douse_mult: float = 2.0 if (active_overworld_weather == "tropical_rain" and (kind == "caldera_vents" or kind == "weather_ashfall_cinder")) else 1.0
		h["elapsed"] = float(h["elapsed"]) + delta * rain_douse_mult
		var elapsed: float = float(h["elapsed"])
		var tele_dur: float = float(h["telegraph_dur"])
		var active_dur: float = float(h["active_dur"])

		if elapsed < tele_dur:
			h["phase"] = "telegraph"
			surviving.append(h)
			continue

		if elapsed < tele_dur + active_dur:
			h["phase"] = "active"
			var active_t := clampf((elapsed - tele_dur) / maxf(0.05, active_dur), 0.0, 1.0)
			if kind == "canopy_spores":
				h["pos"] = (h["pos"] as Vector2) + (h["vel"] as Vector2) * delta
				h["tick_accum"] = float(h["tick_accum"]) + delta
				if float(h["tick_accum"]) >= 0.75:
					h["tick_accum"] = 0.0
					_apply_hazard_effect(h)
			elif kind == "tectonic_pulses":
				h["radius"] = lerpf(12.0, float(h["max_radius"]), active_t)
				if not bool(h["triggered"]):
					h["triggered"] = true
					_apply_hazard_effect(h)
			elif kind == "extinction_gravity":
				h["radius"] = lerpf(float(h["max_radius"]), 18.0, active_t)
				if not bool(h["triggered"]):
					h["triggered"] = true
					_apply_hazard_effect(h)
			else:
				if not bool(h["triggered"]):
					h["triggered"] = true
					_apply_hazard_effect(h)
			surviving.append(h)

	_active_hazards = surviving


func _apply_hazard_effect(h: Dictionary) -> int:
	var kind: String = str(h["kind"])
	var pos: Vector2 = h["pos"] as Vector2
	var affected: int = 0

	for b in _get_living_battlers():
		if b.is_protected():
			continue
		match kind:
			"caldera_vents":
				if b.global_position.distance_to(pos) <= float(h["radius"]):
					var mult := 0.5 if b.has_type("fire") else 1.0
					var chip := maxi(1, int(round(float(b.max_hp) * 0.09 * mult)))
					b.take_damage(chip)
					if not b.has_type("fire") and b.status == ArenaBattler.StatusCondition.NONE and randf() < 0.35:
						b.try_apply_status(ArenaBattler.StatusCondition.BURN)
					affected += 1
			"storm_conduits":
				if absf(b.global_position.y - pos.y) <= float(h["lane_half_h"]):
					if b.has_type("ground"):
						continue # Ground immune to Electric conduit surges
					var chip := maxi(1, int(round(float(b.max_hp) * 0.08)))
					b.take_damage(chip)
					b.modify_stat_stage("spd", -1, false)
					affected += 1
			"canopy_spores":
				if b.global_position.distance_to(pos) <= float(h["radius"]):
					if b.has_type("grass") or b.has_type("poison"):
						continue # Grass & Poison immune to Canopy Spores
					if b.status == ArenaBattler.StatusCondition.NONE:
						var cond := ArenaBattler.StatusCondition.POISON if randf() < 0.65 else ArenaBattler.StatusCondition.SLEEP
						b.try_apply_status(cond)
						affected += 1
			"tectonic_pulses":
				if not b.is_grounded():
					continue # Flying / Levitate immune to Tectonic Pulses
				var chip := maxi(1, int(round(float(b.max_hp) * 0.08)))
				b.take_damage(chip)
				var push_dir := pos.direction_to(b.global_position)
				if push_dir.length_squared() <= 0.01:
					push_dir = Vector2.LEFT if b.is_in_group("player_battlers") else Vector2.RIGHT
				b.global_position += push_dir * 16.0
				affected += 1
			"extinction_gravity":
				if b.is_unstable_chimera:
					continue # Chimera is immune to its own K-Pg singularity pulse
				var grav_chip := maxi(1, int(round(float(b.max_hp) * 0.09)))
				b.take_damage(grav_chip)
				b.modify_stat_stage("spd", -1, false)
				var pull_dir := b.global_position.direction_to(pos)
				if pull_dir.length_squared() > 0.01:
					b.global_position += pull_dir * 14.0
				affected += 1
			"weather_ashfall_cinder":
				if b.global_position.distance_to(pos) <= float(h["radius"]):
					if b.has_ability("flash_fire"):
						# Flash Fire absorbs Ashfall cinders cleanly for +25% Fire power!
						b._flash_fire_boosted = true
						affected += 1
						continue
					if b.has_type("fire") or b.has_type("rock"):
						continue # Fire & Rock fighters shrug off falling volcanic cinders
					var ash_chip := maxi(1, int(round(float(b.max_hp) * 0.05)))
					b.take_damage(ash_chip)
					if b.status == ArenaBattler.StatusCondition.NONE and randf() < 0.25:
						b.try_apply_status(ArenaBattler.StatusCondition.BURN)
					affected += 1
			"weather_amber_storm_arc":
				if b.global_position.distance_to(pos) <= float(h["radius"]):
					var ab_l := str(b.ability).strip_edges().to_lower()
					if ab_l == "lightning_rod":
						# Lightning Rod absorbs Amber Storm arcs to heal 10% max HP and boost Atk +1!
						if b.hp < b.max_hp:
							var lr_heal := maxi(1, int(round(float(b.max_hp) * 0.10)))
							b.hp = mini(b.max_hp, b.hp + lr_heal)
							b._sync_hp_to_party()
							b.hp_changed.emit(b.hp, b.max_hp)
						b.modify_stat_stage("atk", 1, false)
						b.modify_stat_stage("sp_atk", 1, false)
						affected += 1
						continue
					if b.has_type("electric") or AMBER_ENERGIZE_ABILITIES.has(ab_l):
						# Energize Electric / Amber-attuned fighters near the static arc!
						b.modify_stat_stage("sp_atk", 1, false)
						b.modify_stat_stage("spd", 1, false)
						affected += 1
						continue
					if b.has_type("ground"):
						continue # Ground immune to Electric arc chip
					var storm_chip := maxi(1, int(round(float(b.max_hp) * 0.08)))
					b.take_damage(storm_chip)
					if b.status == ArenaBattler.StatusCondition.NONE and randf() < 0.25:
						b.try_apply_status(ArenaBattler.StatusCondition.PARALYSIS)
					elif randf() < 0.25:
						b.modify_stat_stage("spd", -1, false)
					affected += 1

	if affected > 0:
		BattleSFX.play_cue("parry", self)
	hazard_triggered.emit(kind, affected)
	return affected


func _draw() -> void:
	# 1. Procedural Terrain Floor Zone
	_draw_terrain_floor()

	# 2. Procedural Weather Atmospheric Accents
	_draw_weather_overlay()

	# 3. Persistent Entry Hazard Ground Zones (Stealth Rock, Spikes, Toxic Spikes, Sticky Web)
	_draw_side_entry_hazards("player")
	_draw_side_entry_hazards("enemy")

	# 4. Team Screens (Reflect, Light Screen, Aurora Veil), Tailwind & Trick Room
	_draw_side_screens("player")
	_draw_side_screens("enemy")
	_draw_trick_room_warp()

	# 5. Tri-Era Border Aura & Trial Hazard Telegraphs
	if _is_tri_era_shift_mode and not _active_tri_era_name.is_empty():
		var aura_p := 0.55 + 0.45 * sin(_anim_time * 4.5)
		draw_rect(
			arena_bounds.grow(2.0),
			Color(_active_tri_era_color.r, _active_tri_era_color.g, _active_tri_era_color.b, 0.24 * aura_p),
			false,
			1.5
		)
	for h in _active_hazards:
		var kind: String = str(h["kind"])
		var phase: String = str(h["phase"])
		var pos: Vector2 = h["pos"] as Vector2
		var pulse := 0.55 + 0.45 * sin(_anim_time * 9.0)

		match kind:
			"caldera_vents":
				var r: float = float(h["radius"])
				if phase == "telegraph":
					# Crisp basalt-rimmed magma telegraph ring + pulsing inner fissure crosshair
					draw_circle(pos, r, Color(1.0, 0.36, 0.10, 0.18 * pulse))
					draw_arc(pos, r + 1.5, 0.0, TAU, 32, Color("#1A1B20", 0.78), 2.5)
					draw_arc(pos, r, 0.0, TAU, 32, Color(1.0, 0.62, 0.20, 0.92 * pulse), 2.0)
					draw_arc(pos, r * 0.52, 0.0, TAU, 24, Color(1.0, 0.84, 0.36, 0.72 * pulse), 1.2)
					draw_line(pos + Vector2(-6.0, 0.0), pos + Vector2(6.0, 0.0), Color(1.0, 0.78, 0.30, 0.82 * pulse), 1.2)
					draw_line(pos + Vector2(0.0, -6.0), pos + Vector2(0.0, 6.0), Color(1.0, 0.78, 0.30, 0.82 * pulse), 1.2)
				else:
					# Molten volcanic eruption core + bright amber-gold shockwave rim
					draw_circle(pos, r, Color(1.0, 0.44, 0.10, 0.56))
					draw_circle(pos, r * 0.55, Color(1.0, 0.84, 0.34, 0.72))
					draw_arc(pos, r * 1.12, 0.0, TAU, 32, Color(1.0, 0.94, 0.52, 0.96), 3.0)
					draw_arc(pos, r * 0.78, 0.0, TAU, 28, Color(1.0, 0.52, 0.14, 0.88), 1.8)
			"storm_conduits":
				var lh: float = float(h["lane_half_h"])
				var rect := Rect2(arena_bounds.position.x, pos.y - lh, arena_bounds.size.x, lh * 2.0)
				if phase == "telegraph":
					draw_rect(rect, Color(0.18, 0.92, 1.0, 0.14 * pulse))
					draw_line(Vector2(rect.position.x, pos.y), Vector2(rect.end.x, pos.y), Color(0.24, 0.96, 1.0, 0.80 * pulse), 1.5)
				else:
					draw_rect(rect, Color(0.24, 0.94, 1.0, 0.44))
					draw_line(Vector2(rect.position.x, pos.y), Vector2(rect.end.x, pos.y), Color(1.0, 0.96, 0.72, 0.98), 3.0)
			"canopy_spores":
				var r: float = float(h["radius"])
				var a := (0.20 * pulse) if phase == "telegraph" else (0.36 + 0.14 * pulse)
				draw_circle(pos, r, Color(0.26, 0.92, 0.48, a))
				draw_arc(pos, r, 0.0, TAU, 28, Color(0.55, 1.0, 0.68, 0.75), 1.5)
			"tectonic_pulses":
				var r: float = float(h["radius"])
				if phase == "telegraph":
					draw_circle(pos, 18.0, Color(0.92, 0.66, 0.24, 0.25 * pulse))
					draw_arc(pos, 26.0, 0.0, TAU, 28, Color(1.0, 0.74, 0.24, 0.88 * pulse), 2.0)
				else:
					draw_arc(pos, r, 0.0, TAU, 40, Color(0.96, 0.68, 0.24, 0.92), 3.5)
					draw_arc(pos, maxf(4.0, r - 6.0), 0.0, TAU, 36, Color(1.0, 0.92, 0.64, 0.55), 1.5)
			"extinction_gravity":
				var gr: float = float(h["radius"])
				if phase == "telegraph":
					draw_circle(pos, gr * 0.55, Color(0.76, 0.14, 0.12, 0.14 * pulse))
					draw_arc(pos, gr, 0.0, TAU, 40, Color(1.0, 0.32, 0.16, 0.85 * pulse), 2.5)
				else:
					draw_circle(pos, maxf(10.0, gr * 0.45), Color(0.28, 0.04, 0.08, 0.48))
					draw_arc(pos, gr, 0.0, TAU, 40, Color(1.0, 0.24, 0.18, 0.96), 4.0)
					draw_arc(pos, maxf(6.0, gr - 8.0), 0.0, TAU, 32, Color(1.0, 0.74, 0.22, 0.82), 2.0)
			"weather_ashfall_cinder":
				var cr: float = float(h["radius"])
				if phase == "telegraph":
					draw_circle(pos, cr, Color(0.95, 0.38, 0.14, 0.14 * pulse))
					draw_arc(pos, cr, 0.0, TAU, 28, Color(1.0, 0.52, 0.20, 0.88 * pulse), 2.0)
					draw_circle(pos, 4.0, Color(1.0, 0.76, 0.34, 0.75 * pulse))
				else:
					draw_circle(pos, cr, Color(1.0, 0.46, 0.14, 0.52))
					draw_arc(pos, cr * 1.12, 0.0, TAU, 28, Color(1.0, 0.88, 0.42, 0.96), 3.0)
			"weather_amber_storm_arc":
				var ar: float = float(h["radius"])
				if phase == "telegraph":
					draw_circle(pos, ar, Color(1.0, 0.76, 0.22, 0.14 * pulse))
					draw_arc(pos, ar, 0.0, TAU, 32, Color(1.0, 0.80, 0.26, 0.90 * pulse), 2.0)
					draw_arc(pos, ar * 0.65, 0.0, TAU, 24, Color(0.32, 0.94, 1.0, 0.72 * pulse), 1.2)
				else:
					draw_circle(pos, ar, Color(1.0, 0.84, 0.30, 0.46))
					draw_arc(pos, ar * 1.15, 0.0, TAU, 32, Color(0.45, 0.96, 1.0, 0.96), 3.2)
					draw_line(pos + Vector2(0.0, -48.0), pos, Color(1.0, 0.96, 0.62, 0.98), 3.0)

	# 6. Expanding Hazard Removal Shockwave Rings (Rapid Spin / Defog)
	for ring in _clear_rings:
		var t: float = clampf(float(ring["elapsed"]) / maxf(0.05, float(ring["duration"])), 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - t, 2.0)
		var radius: float = lerpf(10.0, float(ring["max_radius"]), eased)
		var col: Color = ring["color"] as Color
		var center_pt: Vector2 = ring["center"] as Vector2
		var alpha: float = (1.0 - t) * 0.90
		draw_arc(center_pt, radius, 0.0, TAU, 40, Color(col.r, col.g, col.b, alpha), lerpf(3.2, 1.0, t), false)
		draw_arc(center_pt, maxf(4.0, radius - 5.0), 0.0, TAU, 32, Color(1.0, 1.0, 1.0, alpha * 0.55), 1.0, false)


func _draw_terrain_floor() -> void:
	if GameState.active_terrain == GameState.Terrain.NONE:
		return
	var pulse := 0.65 + 0.35 * sin(_anim_time * 3.8)
	match GameState.active_terrain:
		GameState.Terrain.ELECTRIC:
			draw_rect(arena_bounds, Color(1.0, 0.90, 0.20, 0.09), true)
			var line_col := Color(1.0, 0.94, 0.32, 0.32 * pulse)
			draw_rect(arena_bounds, line_col, false, 1.5)
			var step_x: float = 36.0
			var x: float = arena_bounds.position.x + step_x
			while x < arena_bounds.end.x:
				draw_line(Vector2(x, arena_bounds.position.y), Vector2(x, arena_bounds.end.y), Color(1.0, 0.92, 0.30, 0.16 * pulse), 1.0)
				x += step_x
		GameState.Terrain.GRASSY:
			draw_rect(arena_bounds, Color(0.24, 0.88, 0.42, 0.10), true)
			draw_rect(arena_bounds, Color(0.36, 0.96, 0.52, 0.35 * pulse), false, 1.5)
			for i in range(8):
				var bx: float = arena_bounds.position.x + 18.0 + float(i) * 36.0
				var by: float = arena_bounds.end.y - 6.0 - float(i % 2) * 14.0
				var sway: float = sin(_anim_time * 3.0 + float(i)) * 2.5
				draw_line(Vector2(bx, by), Vector2(bx + sway, by - 7.0), Color(0.42, 0.96, 0.54, 0.55), 1.5)
		GameState.Terrain.PSYCHIC:
			draw_rect(arena_bounds, Color(0.88, 0.32, 0.84, 0.10), true)
			var c := arena_bounds.position + arena_bounds.size * 0.5
			for i in range(3):
				var rr := 24.0 + fmod(_anim_time * 28.0 + float(i) * 32.0, 96.0)
				draw_arc(c, rr, 0.0, TAU, 32, Color(0.95, 0.45, 0.92, (1.0 - rr / 120.0) * 0.42), 1.2)
		GameState.Terrain.MISTY:
			draw_rect(arena_bounds, Color(0.98, 0.72, 0.90, 0.11), true)
			for i in range(3):
				var y := arena_bounds.position.y + 22.0 + float(i) * 28.0
				var drift := sin(_anim_time * 1.8 + float(i) * 1.4) * 10.0
				draw_line(Vector2(arena_bounds.position.x + 12.0 + drift, y), Vector2(arena_bounds.end.x - 12.0 + drift, y), Color(0.98, 0.78, 0.94, 0.28), 3.0)


func _draw_weather_overlay() -> void:
	match GameState.active_weather:
		GameState.Weather.SUN:
			for i in range(3):
				var sx := arena_bounds.position.x + 36.0 + float(i) * 95.0
				var p := 0.55 + 0.45 * sin(_anim_time * 2.4 + float(i))
				draw_line(Vector2(sx, arena_bounds.position.y - 18.0), Vector2(sx + 24.0, arena_bounds.end.y), Color(1.0, 0.86, 0.36, 0.09 * p), 14.0)
		GameState.Weather.SNOW:
			draw_rect(arena_bounds.grow(4.0), Color(0.76, 0.94, 1.0, 0.14), false, 2.0)


func _draw_side_entry_hazards(side: String) -> void:
	if not GameState.has_any_hazards(side):
		return
	var h := GameState.get_side_hazards(side)
	var is_player_side := (side == "player")
	var zone_x: float = (arena_bounds.position.x + 28.0) if is_player_side else (arena_bounds.end.x - 28.0)
	var center_y: float = arena_bounds.position.y + arena_bounds.size.y * 0.54

	# 1. Stealth Rock: jagged hovering shards orbiting bench-spawn zone
	if bool(h.get("stealth_rock", false)):
		for i in range(5):
			var ang := _anim_time * 1.1 + float(i) * (TAU / 5.0)
			var rx := zone_x + cos(ang) * 20.0
			var ry := center_y - 8.0 + sin(ang) * 10.0
			var pts := PackedVector2Array([
				Vector2(rx, ry - 4.0),
				Vector2(rx + 3.5, ry),
				Vector2(rx, ry + 4.0),
				Vector2(rx - 3.5, ry),
			])
			draw_colored_polygon(pts, Color(0.76, 0.64, 0.44, 0.90))
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(1.0, 0.86, 0.56, 0.85), 1.0)

	# 2. Spikes (1-3 layers): metallic ground caltrops
	var spikes_n: int = int(h.get("spikes", 0))
	for i in range(spikes_n * 2):
		var sx := zone_x - 16.0 + float(i) * 6.5
		var sy := center_y + 20.0 + float(i % 2) * 5.0
		var tri := PackedVector2Array([Vector2(sx, sy - 5.0), Vector2(sx + 3.5, sy + 2.0), Vector2(sx - 3.5, sy + 2.0)])
		draw_colored_polygon(tri, Color(0.84, 0.86, 0.92, 0.92))

	# 3. Toxic Spikes (1-2 layers): glowing purple venomous barbs
	var tox_n: int = int(h.get("toxic_spikes", 0))
	for i in range(tox_n * 2):
		var tx := zone_x - 12.0 + float(i) * 9.0
		var ty := center_y + 28.0 + float((i + 1) % 2) * 4.0
		var tri := PackedVector2Array([Vector2(tx, ty - 5.0), Vector2(tx + 3.5, ty + 2.0), Vector2(tx - 3.5, ty + 2.0)])
		draw_colored_polygon(tri, Color(0.76, 0.30, 0.96, 0.94))
		draw_circle(Vector2(tx, ty - 5.5), 1.4, Color(0.95, 0.62, 1.0, 0.90))

	# 4. Sticky Web: crisp silken web mesh on ground
	if bool(h.get("sticky_web", false)):
		var web_c := Vector2(zone_x, center_y + 12.0)
		var web_col := Color(0.86, 0.98, 0.72, 0.72)
		for i in range(6):
			var ang := float(i) * (TAU / 6.0)
			draw_line(web_c, web_c + Vector2(cos(ang) * 20.0, sin(ang) * 11.0), web_col, 1.0)
		for ring_r in [7.0, 14.0]:
			var ring_pts := PackedVector2Array()
			for i in range(7):
				var ang := float(i % 6) * (TAU / 6.0)
				ring_pts.append(web_c + Vector2(cos(ang) * ring_r, sin(ang) * (ring_r * 0.55)))
			draw_polyline(ring_pts, web_col, 1.0)


func _draw_side_screens(side: String) -> void:
	var is_player_side := (side == "player")
	var wall_x: float = (arena_bounds.position.x + 88.0) if is_player_side else (arena_bounds.end.x - 88.0)
	var top_y: float = arena_bounds.position.y + 8.0
	var bot_y: float = arena_bounds.end.y - 8.0
	var pulse := 0.70 + 0.30 * sin(_anim_time * 5.0)

	# Reflect: amber physical barrier wall
	if GameState.has_side_screen(side, "reflect"):
		var rx := wall_x - 3.0
		draw_rect(Rect2(rx - 2.0, top_y, 4.0, bot_y - top_y), Color(1.0, 0.68, 0.24, 0.24 * pulse), true)
		draw_line(Vector2(rx, top_y), Vector2(rx, bot_y), Color(1.0, 0.76, 0.28, 0.88 * pulse), 2.0)

	# Light Screen: cyan special storm-glass barrier wall
	if GameState.has_side_screen(side, "light_screen"):
		var lx := wall_x + 3.0
		draw_rect(Rect2(lx - 2.0, top_y, 4.0, bot_y - top_y), Color(0.24, 0.90, 1.0, 0.24 * pulse), true)
		draw_line(Vector2(lx, top_y), Vector2(lx, bot_y), Color(0.38, 0.96, 1.0, 0.88 * pulse), 2.0)

	# Aurora Veil: prismatic cyan-violet dual shield
	if GameState.has_side_screen(side, "aurora_veil"):
		draw_rect(Rect2(wall_x - 5.0, top_y, 10.0, bot_y - top_y), Color(0.68, 0.88, 1.0, 0.22 * pulse), true)
		draw_line(Vector2(wall_x - 4.0, top_y), Vector2(wall_x - 4.0, bot_y), Color(0.55, 0.98, 1.0, 0.92 * pulse), 1.5)
		draw_line(Vector2(wall_x + 4.0, top_y), Vector2(wall_x + 4.0, bot_y), Color(0.88, 0.64, 1.0, 0.92 * pulse), 1.5)

	# Tailwind: directional wind streaks pushing forward
	if GameState.has_side_screen(side, "tailwind"):
		var dir_x: float = 1.0 if is_player_side else -1.0
		var base_x: float = (arena_bounds.position.x + 12.0) if is_player_side else (arena_bounds.end.x - 12.0)
		for i in range(4):
			var off := fmod(_anim_time * 95.0 + float(i) * 22.0, 74.0)
			var y := top_y + 10.0 + float(i) * 18.0
			var p1 := Vector2(base_x + dir_x * off, y)
			var p2 := p1 + Vector2(dir_x * 16.0, 0.0)
			draw_line(p1, p2, Color(0.76, 0.98, 0.94, 0.72), 1.5)


func _draw_trick_room_warp() -> void:
	if not GameState.is_trick_room_active():
		return
	var pulse := 0.60 + 0.40 * sin(_anim_time * 4.2)
	draw_rect(arena_bounds.grow(3.0), Color(0.84, 0.34, 1.0, 0.14 * pulse), true)
	draw_rect(arena_bounds.grow(3.0), Color(0.92, 0.46, 1.0, 0.82 * pulse), false, 2.0)
	var step := 28.0
	var x := arena_bounds.position.x
	while x <= arena_bounds.end.x:
		draw_line(Vector2(x, arena_bounds.position.y), Vector2(x, arena_bounds.end.y), Color(0.88, 0.42, 1.0, 0.22 * pulse), 1.0)
		x += step
	var y := arena_bounds.position.y
	while y <= arena_bounds.end.y:
		draw_line(Vector2(arena_bounds.position.x, y), Vector2(arena_bounds.end.x, y), Color(0.88, 0.42, 1.0, 0.22 * pulse), 1.0)
		y += step
