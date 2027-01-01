class_name FieldEffectManager
extends RefCounted

## Pokémon Reborn-Inspired Interactive Field Effects Engine (res://systems/field_effect_manager.gd).
##
## Ties every major Kindle Isles habitat to an active Interactive Field Effect that
## dynamically modifies damage, speed, accuracy, and periodic hazards — AND transforms
## live mid-battle in response to elemental moves!
##
## Supported Fields:
##  1. grassy_arena      — Cycad Forest / Grassy Arena (Grass 1.3x; Heavy Fire ignites -> burning_field)
##  2. burning_field     — Burning Field (Fire 1.3x; 1/16 chip to non-Fire grounded; Water douses -> grassy_arena)
##  3. volcanic_caldera  — Volcanic / Basalt Caldera (Fire & Rock 1.3x; Ice 0.75x; Water -> Steam Haze -20% acc)
##  4. amber_cavern      — Amber Cavern (Rock & Sound 1.3x; Seismic moves -> Falling Shale 1/12 chip)
##  5. glacial_springs   — Glacial / Thermal Springs (Ice 1.3x, Ice Speed 1.25x; Fire melts -> water_surface)
##  6. water_surface     — Water Surface (Water & Electric 1.3x; melted from Glacial Springs)
##  7. glitch_lab        — Resonance / Glitch Lab (Psychic, Electric & Eclipse 1.3x; randomized Terrain Seed boost)

const FIELD_NONE: String = ""
const FIELD_GRASSY: String = "grassy_arena"
const FIELD_BURNING: String = "burning_field"
const FIELD_BASALT_STADIUM: String = "basalt_stadium"
const FIELD_VOLCANIC: String = "volcanic_caldera"
const FIELD_AMBER_CAVERN: String = "amber_cavern"
const FIELD_GLACIAL: String = "glacial_springs"
const FIELD_WATER_SURFACE: String = "water_surface"
const FIELD_GLITCH_LAB: String = "glitch_lab"

const HEAVY_FIRE_MOVES: PackedStringArray = [
	"flamethrower", "lava_plume", "fire_blast", "heat_wave", "eruption",
	"inferno", "flare_blitz", "overheat", "ember", "flame_wheel", "incinerate", "mystical_fire",
	"sacred_fire", "sacred_fire_plus", "v_create", "blue_flare", "fusion_flare", "pyro_ball",
	"armor_cannon", "bitter_blade", "torch_song", "magma_storm", "blaze_kick", "fire_punch",
	"fire_fang", "heat_crash", "flame_charge",
]
const DOUSING_WATER_MOVES: PackedStringArray = [
	"surf", "hydro_pump", "water_pulse", "scald", "muddy_water",
	"bubble_beam", "water_gun", "aqua_jet", "rain_dance", "liquidation", "whirlpool", "origin_pulse",
	"hydro_steam", "water_spout", "surging_strikes", "flip_turn", "steam_eruption", "wave_crash",
	"aqua_step", "jet_punch", "crabhammer", "razor_shell", "sparkling_aria",
]
const SEISMIC_MOVES: PackedStringArray = [
	"earthquake", "bulldoze", "magnitude", "stomping_tantrum", "fissure",
	"earth_power", "tectonic_slam", "high_horsepower",
	"precipice_blades", "thousand_arrows", "thousand_waves", "headlong_rush",
	"lands_wrath", "fault_line", "sandsear_storm",
]
const SOUND_MOVES: PackedStringArray = [
	"hyper_voice", "boomburst", "bug_buzz", "uproar", "disarming_voice",
	"snarl", "screech", "growl", "perish_song", "sonic_boom", "echoed_voice", "roar",
]
const ECLIPSE_MOVES: PackedStringArray = [
	"shadow_blast", "shadow_storm", "shadow_rush", "shadow_wave", "shadow_half",
	"eclipse_flare", "rift_rend", "night_daze", "dark_pulse",
]

const FIELD_CATALOG: Dictionary = {
	FIELD_GRASSY: {
		"name": "CYCAD FOREST",
		"badge_text": "GRASSY ARENA",
		"icon": "🌿",
		"accent": Color("#54D664"),
		"bg": Color(0.08, 0.24, 0.12, 0.92),
		"tint": Color(0.18, 0.45, 0.20, 0.08),
		"particle_color": Color("#7CF274"),
		"rules": [
			"• Grass-type moves boosted x1.30",
			"• Heavy Fire moves IGNITE into BURNING FIELD!",
			"• Grounded Grass creatures feel at home.",
		],
	},
	FIELD_BURNING: {
		"name": "BURNING FIELD",
		"badge_text": "BURNING FIELD",
		"icon": "🔥",
		"accent": Color("#FF5A24"),
		"bg": Color(0.34, 0.08, 0.05, 0.94),
		"tint": Color(0.95, 0.30, 0.08, 0.22),
		"particle_color": Color("#FF9430"),
		"rules": [
			"• Fire-type moves boosted x1.30!",
			"• Non-Fire grounded units take 1/16 burn chip damage.",
			"• Water moves DOUSE flames back to Grassy Arena!",
		],
	},
	FIELD_BASALT_STADIUM: {
		"name": "BASALT STADIUM",
		"badge_text": "BASALT STADIUM",
		"icon": "🪨",
		"accent": Color("#D89B48"),
		"bg": Color(0.22, 0.16, 0.10, 0.94),
		"tint": Color(0.74, 0.48, 0.18, 0.08),
		"particle_color": Color("#E8B458"),
		"rules": [
			"• Rock & Fire moves boosted x1.25 on hardened bedrock.",
			"• Seismic moves trigger FALLING SHALE chip (1/12 HP)!",
			"• Official Ochre Town Warden Trial Stadium arena.",
		],
	},
	FIELD_VOLCANIC: {
		"name": "BASALT CALDERA",
		"badge_text": "VOLCANIC FIELD",
		"icon": "🌋",
		"accent": Color("#F48024"),
		"bg": Color(0.28, 0.10, 0.06, 0.92),
		"tint": Color(0.86, 0.36, 0.12, 0.14),
		"particle_color": Color("#FFAA44"),
		"rules": [
			"• Fire & Rock moves boosted x1.30",
			"• Ice moves weakened (x0.75)",
			"• Water moves raise STEAM HAZE (-20% accuracy)!",
		],
	},
	FIELD_AMBER_CAVERN: {
		"name": "AMBER CAVERN",
		"badge_text": "AMBER CAVERN",
		"icon": "🪨",
		"accent": Color("#E0A838"),
		"bg": Color(0.22, 0.16, 0.08, 0.92),
		"tint": Color(0.76, 0.56, 0.18, 0.12),
		"particle_color": Color("#FFD060"),
		"rules": [
			"• Rock & Sound moves boosted x1.30",
			"• Seismic moves trigger FALLING SHALE chip (1/12 HP)!",
			"• Ancient amber echoes amplify cries.",
		],
	},
	FIELD_GLACIAL: {
		"name": "GLACIAL SPRINGS",
		"badge_text": "GLACIAL FIELD",
		"icon": "❄",
		"accent": Color("#62E4FF"),
		"bg": Color(0.08, 0.20, 0.30, 0.92),
		"tint": Color(0.40, 0.80, 1.0, 0.14),
		"particle_color": Color("#B8F6FF"),
		"rules": [
			"• Ice-type moves boosted x1.30; Ice Speed x1.25",
			"• Heavy Fire moves MELT ice into WATER SURFACE!",
			"• Crisp Whitecap Village air sharpens focus.",
		],
	},
	FIELD_WATER_SURFACE: {
		"name": "WATER SURFACE",
		"badge_text": "WATER SURFACE",
		"icon": "🌊",
		"accent": Color("#38A8FF"),
		"bg": Color(0.06, 0.18, 0.34, 0.92),
		"tint": Color(0.18, 0.56, 0.96, 0.16),
		"particle_color": Color("#70D8FF"),
		"rules": [
			"• Water & Electric moves boosted x1.30!",
			"• Melted glacial pools conduct high-voltage arcs.",
			"• Ice moves can refreeze the surface.",
		],
	},
	FIELD_GLITCH_LAB: {
		"name": "RESONANCE LAB",
		"badge_text": "GLITCH FIELD",
		"icon": "⚡",
		"accent": Color("#C664FF"),
		"bg": Color(0.18, 0.08, 0.28, 0.94),
		"tint": Color(0.60, 0.24, 0.92, 0.15),
		"particle_color": Color("#DF92FF"),
		"rules": [
			"• Psychic, Electric & Eclipse moves boosted x1.30",
			"• Preservation Society resonance scrambles Terrain Seed stats!",
			"• Unstable amber energy crackles across the floor.",
		],
	},
}

static var active_field_id: String = FIELD_NONE
static var steam_haze_timer: float = 0.0
static var last_transformation_callout: String = ""


static func reset_field() -> void:
	active_field_id = FIELD_NONE
	steam_haze_timer = 0.0
	last_transformation_callout = ""


static func set_active_field(field_id: String, callout: String = "") -> String:
	var clean := field_id.strip_edges().to_lower()
	if clean.is_empty() or not FIELD_CATALOG.has(clean):
		active_field_id = FIELD_NONE
	else:
		active_field_id = clean
	steam_haze_timer = 0.0
	last_transformation_callout = callout
	return active_field_id


static func resolve_field_for_habitat(habitat_id: String, zone_id: String = "", arena_theme: String = "") -> String:
	var joined := (habitat_id + " " + zone_id + " " + arena_theme).strip_edges().to_lower()
	if joined.find("ziggurat") >= 0 or joined.find("solar_amber") >= 0:
		return FIELD_AMBER_CAVERN
	if joined.find("basalt_stadium") >= 0 or joined.find("triassic_stadium") >= 0 or joined.find("ochre_basin") >= 0 or joined.find("ochre_quarry") >= 0 or joined.find("warden_taro") >= 0 or joined.find("trial_01_taro") >= 0 or joined.find("quarry") >= 0:
		return FIELD_BASALT_STADIUM
	if joined.find("glitch") >= 0 or joined.find("talon") >= 0 or joined.find("syndicate") >= 0 or joined.find("central_spire") >= 0 or joined.find("kpg_spire") >= 0 or joined.find("syndicate_spire") >= 0 or joined.find("crucible") >= 0 or joined.find("lab") >= 0 or joined.find("storm_glass") >= 0:
		return FIELD_GLITCH_LAB
	if joined.find("frost") >= 0 or joined.find("glaci") >= 0 or joined.find("snow") >= 0 or joined.find("ice") >= 0 or joined.find("rime") >= 0:
		return FIELD_GLACIAL
	if joined.find("caldera") >= 0 or joined.find("volcan") >= 0 or joined.find("ash") >= 0 or joined.find("magma") >= 0 or joined.find("obsidian") >= 0 or joined.find("sparkcrag") >= 0 or joined.find("kpg_crater") >= 0:
		return FIELD_VOLCANIC
	if joined.find("cavern") >= 0 or joined.find("cave") >= 0 or joined.find("spine") >= 0 or joined.find("ridge") >= 0 or joined.find("ruin") >= 0 or joined.find("pass") >= 0 or joined.find("observatory") >= 0:
		return FIELD_AMBER_CAVERN
	if joined.find("lagoon") >= 0 or joined.find("water") >= 0 or joined.find("coast") >= 0 or joined.find("strait") >= 0 or joined.find("pier") >= 0 or joined.find("dock") >= 0 or joined.find("shoreline") >= 0:
		return FIELD_WATER_SURFACE
	# Default outdoor Triassic / Route 1 / Cycad / Fernhollow / Basalt Haven meadow -> Grassy Arena
	return FIELD_GRASSY


# Each indoor arena uses the same field regardless of the entrance used.
# The Volt Gym's circuit puzzle supplies the challenge without a random
# steam hazard or an extra elemental multiplier on its opening trainers.
static func configure_gym(context: Dictionary, trial: String) -> void:
	var fields := {
		"trial_01_taro": FIELD_BASALT_STADIUM, "trial_02_mirei": FIELD_NONE,
		"trial_03_garrick": FIELD_VOLCANIC, "trial_04_soren": FIELD_GRASSY,
		"trial_05_yara": FIELD_WATER_SURFACE, "trial_06_cael": FIELD_GLACIAL,
		"trial_07_orin": FIELD_GRASSY, "trial_08_draka": FIELD_AMBER_CAVERN,
	}
	if fields.has(trial):
		context["gym_trial_id"] = trial
		context["weather"] = GameState.Weather.NONE
		context["overworld_weather"] = "clear"
		context["field_effect_id"] = fields[trial]


static func begin_battle_field(battle_context: Dictionary) -> String:
	var explicit := str(battle_context.get("field_effect_id", "")).strip_edges().to_lower()
	if explicit.is_empty() and (battle_context.has("gym_trial_id") or battle_context.has("tower_venue")):
		return set_active_field(FIELD_NONE)
	if not explicit.is_empty() and FIELD_CATALOG.has(explicit):
		return set_active_field(explicit)
	# Names such as grunt_descent_perimeter contain "rime". Only geography
	# should pick terrain. Open-air spire fights have no cave or lab hazards.
	if str(battle_context.get("legendary_species_id", "")) in ["aetherwing", "rayquaza"]:
		return set_active_field(FIELD_NONE)
	var hab := str(battle_context.get("habitat_id", battle_context.get("habitat", "")))
	var zid := str(battle_context.get("zone_id", GameState.current_zone_id if GameState != null else ""))
	var theme := str(battle_context.get("arena_environment_id", "")) + " " + str(battle_context.get("arena_theme", "")) + " " + str(battle_context.get("trial_id", ""))
	return set_active_field(resolve_field_for_habitat(hab, zid, theme))


static func get_field_meta(field_id: String = "") -> Dictionary:
	var fid := field_id.strip_edges().to_lower()
	if fid.is_empty():
		fid = active_field_id
	return (FIELD_CATALOG.get(fid, {}) as Dictionary).duplicate(true)


static func get_move_damage_multiplier(move_id: String, move_type: String, field_override: String = "") -> float:
	var fid := field_override.strip_edges().to_lower()
	if fid.is_empty():
		fid = active_field_id
	if fid.is_empty():
		return 1.0
	var mid := move_id.strip_edges().to_lower()
	var mtype := move_type.strip_edges().to_lower()
	match fid:
		FIELD_GRASSY:
			if mtype == "grass":
				return 1.3
		FIELD_BURNING:
			if mtype == "fire":
				return 1.3
		FIELD_BASALT_STADIUM:
			if mtype == "rock" or mtype == "fire":
				return 1.25
		FIELD_VOLCANIC:
			if mtype == "fire" or mtype == "rock":
				return 1.3
			if mtype == "ice":
				return 0.75
		FIELD_AMBER_CAVERN:
			if mtype == "rock" or SOUND_MOVES.has(mid):
				return 1.3
		FIELD_GLACIAL:
			if mtype == "ice":
				return 1.3
		FIELD_WATER_SURFACE:
			if mtype == "water" or mtype == "electric":
				return 1.3
		FIELD_GLITCH_LAB:
			if mtype == "psychic" or mtype == "electric" or ECLIPSE_MOVES.has(mid):
				return 1.3
	return 1.0


static func get_speed_multiplier(battler_types: Array, field_override: String = "") -> float:
	var fid := field_override.strip_edges().to_lower()
	if fid.is_empty():
		fid = active_field_id
	if fid == FIELD_GLACIAL:
		for t in battler_types:
			if str(t).strip_edges().to_lower() == "ice":
				return 1.25
	return 1.0


static func get_accuracy_multiplier() -> float:
	if steam_haze_timer > 0.0:
		return 0.80
	return 1.0


static func tick_field_timers(delta: float) -> void:
	if steam_haze_timer > 0.0:
		steam_haze_timer = maxf(0.0, steam_haze_timer - delta)


static func compute_burning_chip_damage(max_hp: int, battler_types: Array, is_grounded: bool = true) -> int:
	if active_field_id != FIELD_BURNING or not is_grounded:
		return 0
	for t in battler_types:
		if str(t).strip_edges().to_lower() == "fire":
			return 0
	return maxi(1, int(floor(float(maxi(1, max_hp)) / 16.0)))


static func compute_falling_shale_damage(max_hp: int, battler_types: Array) -> int:
	for t in battler_types:
		var lt := str(t).strip_edges().to_lower()
		if lt == "rock" or lt == "steel":
			return 0
	return maxi(1, int(floor(float(maxi(1, max_hp)) / 12.0)))


static func roll_glitch_terrain_seed_stat(rng_override: int = -1) -> String:
	var stats: Array[String] = ["atk", "def", "sp_atk", "sp_def", "spd"]
	if rng_override >= 0:
		return stats[rng_override % stats.size()]
	return stats[randi() % stats.size()]


static func on_move_used(move_id: String, move_type: String) -> Dictionary:
	## Evaluates interactive field transformations & hazards when a move is executed!
	var mid := move_id.strip_edges().to_lower()
	var mtype := move_type.strip_edges().to_lower()
	var prev_field := active_field_id
	var out: Dictionary = {
		"transformed": false,
		"previous_field": prev_field,
		"active_field": prev_field,
		"callout": "",
		"trigger_steam_haze": false,
		"trigger_falling_shale": false,
		"glitch_seed_stat": "",
	}

	var is_igniting_fire := mtype == "fire" and (HEAVY_FIRE_MOVES.has(mid) or mid in ["techno_blast", "judgment", "multi_attack"])
	match prev_field:
		FIELD_GRASSY:
			if is_igniting_fire:
				active_field_id = FIELD_BURNING
				out["transformed"] = true
				out["active_field"] = FIELD_BURNING
				out["callout"] = "FIELD IGNITED! CYCAD FOREST -> BURNING FIELD!"
				last_transformation_callout = str(out["callout"])
		FIELD_BURNING:
			if mtype == "water" or DOUSING_WATER_MOVES.has(mid):
				active_field_id = FIELD_GRASSY
				out["transformed"] = true
				out["active_field"] = FIELD_GRASSY
				out["callout"] = "FLAMES DOUSED! BURNING FIELD -> GRASSY ARENA!"
				last_transformation_callout = str(out["callout"])
		FIELD_VOLCANIC:
			if mtype == "water" or DOUSING_WATER_MOVES.has(mid):
				steam_haze_timer = 6.0
				out["trigger_steam_haze"] = true
				out["callout"] = "STEAM HAZE! Visibility drops across the Basalt Caldera!"
		FIELD_AMBER_CAVERN, FIELD_BASALT_STADIUM:
			if SEISMIC_MOVES.has(mid):
				out["trigger_falling_shale"] = true
				out["callout"] = "FALLING SHALE! Tremors rain rock shards across the bedrock!"
		FIELD_GLACIAL:
			if is_igniting_fire:
				active_field_id = FIELD_WATER_SURFACE
				out["transformed"] = true
				out["active_field"] = FIELD_WATER_SURFACE
				out["callout"] = "ICE MELTED! GLACIAL SPRINGS -> WATER SURFACE!"
				last_transformation_callout = str(out["callout"])
		FIELD_GLITCH_LAB:
			if mid.find("terrain") >= 0 or mid.find("seed") >= 0:
				out["glitch_seed_stat"] = roll_glitch_terrain_seed_stat()
				out["callout"] = "GLITCH RESONANCE! Randomized %s boost!" % str(out["glitch_seed_stat"]).to_upper()

	return out
