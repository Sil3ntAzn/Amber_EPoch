class_name AbilityManager
extends RefCounted

## Hook-Driven Competitive, Infinite Fusion & Paleo-Tech Ability Engine (res://battle/ability_manager.gd).
## Data-driven registry + decoupled lifecycle hooks:
##   - on_switch_in(battler)
##   - on_switch_out(battler)
##   - on_before_hit(attacker, defender, move_data, hit_ctx)
##   - on_after_hit(attacker, defender, move_data, damage_dealt)
##   - on_cooldown_tick(battler, delta, is_moving)
##   - on_faint(fainted_battler, killer)
##   - on_weather_tick(battler, weather)
##   - get_speed_and_cooldown_modifiers(battler, move_data)

const WEATHER_SPEED_BONUS: float = 1.35 # +35% move speed & cooldown recovery in matching weather
const SPEED_BOOST_INTERVAL: float = 6.0
const TECTONIC_MOMENTUM_CHARGE_TIME: float = 2.0
const ASH_SQUALL_HUNTER_COOLDOWN: float = 8.0
const ABYSSAL_CHILL_COOLDOWN: float = 4.0
const PRIMEVAL_RENEWAL_INTERVAL: float = 5.0
const GEYSER_RESONANCE_COOLDOWN: float = 4.0
const OSSUARY_ECHO_COOLDOWN: float = 5.0
const BEAST_BOOST_STEP: float = 0.15
const BEAST_BOOST_CAP: float = 0.45

const LEGACY_ABILITY_ALIASES: Dictionary = {
	"caldera_mantle": "magma_mantle",
	"geyser_jetstream": "thermal_updraft",
	"forged_apex": "apex_carapace",
	"glacial_basin": "abyssal_chill",
	"storm_stalker": "ash_squall_hunter",
	"tar_seep": "boiling_pitch",
	"canopy_sanctuary": "primeval_renewal",
	"carved_aegis": "carved_bastion",
	"astrolabe_sight": "geyser_resonance",
	"ochre_shroud": "ossuary_echo",
	"extinction_core": "impact_horizon",
	"paleo_accord": "heart_of_the_accord",
}

const SLICING_MOVES: PackedStringArray = [
	"x_scissor", "sap_scythe", "leaf_blade", "air_slash", "slash",
	"psycho_cut", "shadow_claw", "dragon_claw", "aerial_ace", "stone_edge",
	"razor_leaf", "behemoth_blade", "sacred_sword", "secret_sword", "night_slash",
	"psyblade", "mighty_cleave", "tachyon_cutter", "bone_sabre_cleave", "amber_swarm",
]
const BITING_MOVES: PackedStringArray = [
	"bite", "crunch", "fossil_clamp", "deluge_fang",
	"fire_fang", "ice_fang", "thunder_fang", "poison_fang", "psychic_fangs", "extinction_fang",
]
const PUNCHING_MOVES: PackedStringArray = [
	"mach_punch", "drain_punch", "bullet_punch", "sucker_punch", "ice_punch", "fire_punch",
	"thunder_punch", "shadow_punch", "meteor_mash", "dynamic_punch", "focus_punch",
	"power_up_punch", "sky_uppercut", "hammer_arm", "double_iron_bash",
	"plasma_fists", "wicked_blow", "surging_strikes", "rage_fist",
]
const POWDER_MOVES: PackedStringArray = [
	"spore", "sleep_powder", "stun_spore", "poison_powder", "rage_powder", "cotton_spore",
]
const PULSE_AURA_MOVES: PackedStringArray = [
	"aura_sphere", "dark_pulse", "dragon_pulse", "water_pulse", "origin_pulse", "terrain_pulse", "heal_pulse", "hydro_pulse",
]

const ABILITIES: Dictionary = {
	# Tri-Core family traits
	"bone_memory": {"name":"Bone Memory","category":"offense","callout":"BONE MEMORY!","wounded_force":1.25},
	"nestmates": {"name":"Nestmates","category":"offense","callout":"NESTMATES!","kin_types":["fire","water","grass"]},
	"crosswind": {"name":"Crosswind","category":"offense","callout":"CROSSWIND!","extra_stab_types":["flying"],"kin_types":["electric"]},
	"fire_brigade": {"name":"Fire Brigade","category":"defense","callout":"FIRE BRIGADE!","resists_types":["fire","water"],"resist_mult":0.7},
	"keystone": {"name":"Keystone","category":"defense","callout":"KEYSTONE!","full_hp_dmg_mult":0.65,"blocks_stat_drops":true},
	"second_spring": {"name":"Second Spring","category":"offense","callout":"SECOND SPRING!","spring_drain":0.08},
	"test_flight": {"name":"Test Flight","category":"offense","callout":"TEST FLIGHT!","first_signal":1.25},
	"breakwater": {"name":"Breakwater","category":"defense","callout":"BREAKWATER!","super_effective_dmg_mult":0.75},
	"lost_minute": {"name":"Lost Minute","category":"offense","callout":"LOST MINUTE!","lag_force":1.2},
	"banked_heat": {"name":"Banked Heat","category":"offense","callout":"BANKED HEAT!","ember_reserve":1.25},
	"seed_coat": {"name":"Seed Coat","category":"defense","callout":"SEED COAT!","resists_types":["electric","grass"],"resist_mult":0.75},
	"warm_burrow": {"name":"Warm Burrow","category":"defense","callout":"WARM BURROW!","resists_types":["ice","ground"],"resist_mult":0.75},
	"mud_flats": {"name":"Mud Flats","category":"offense","callout":"MUD FLATS!","extra_stab_types":["ground"]},
	"iron_bark": {"name":"Iron Bark","category":"defense","callout":"IRON BARK!","full_hp_dmg_mult":0.7},
	"stage_fright": {"name":"Stage Fright","category":"offense","callout":"STAGE FRIGHT!","low_bp_threshold":60,"low_bp_mult":1.35},
	"static_coat": {"name":"Static Coat","category":"offense","callout":"STATIC COAT!","kin_types":["electric","water"]},
	"shell_bed": {"name":"Shell Bed","category":"defense","callout":"SHELL BED!","shell_contact":0.7},
	"heavy_steps": {"name":"Heavy Steps","category":"offense","callout":"HEAVY STEPS!","contact_mult":1.15},
	"bell_choir": {"name":"Bell Choir","category":"offense","callout":"BELL CHOIR!","se_dmg_mult":1.15},
	# --- 1. Weather & Terrain Setters ---
	"drought": {
		"name": "Drought", "category": "weather_setter",
		"weather": GameState.Weather.SUN, "rock_item": "heat_rock",
		"callout": "DROUGHT: HARSH SUN!", "color": Color(1.0, 0.70, 0.22),
	},
	"drizzle": {
		"name": "Drizzle", "category": "weather_setter",
		"weather": GameState.Weather.RAIN, "rock_item": "damp_rock",
		"callout": "DRIZZLE: HEAVY RAIN!", "color": Color(0.35, 0.74, 1.0),
	},
	"sand_stream": {
		"name": "Sand Stream", "category": "weather_setter",
		"weather": GameState.Weather.SANDSTORM, "rock_item": "smooth_rock",
		"callout": "SANDSTORM!", "color": Color(0.88, 0.75, 0.44),
	},
	"snow_warning": {
		"name": "Snow Warning", "category": "weather_setter",
		"weather": GameState.Weather.SNOW, "rock_item": "icy_rock",
		"callout": "SNOW WARNING: SNOWSCAPE!", "color": Color(0.72, 0.94, 1.0),
	},
	"electric_surge": {
		"name": "Electric Surge", "category": "terrain_setter",
		"terrain": GameState.Terrain.ELECTRIC,
		"callout": "ELECTRIC TERRAIN!", "color": Color(1.0, 0.90, 0.25),
	},
	"grassy_surge": {
		"name": "Grassy Surge", "category": "terrain_setter",
		"terrain": GameState.Terrain.GRASSY,
		"callout": "GRASSY TERRAIN!", "color": Color(0.38, 0.92, 0.45),
	},
	"psychic_surge": {
		"name": "Psychic Surge", "category": "terrain_setter",
		"terrain": GameState.Terrain.PSYCHIC,
		"callout": "PSYCHIC TERRAIN!", "color": Color(0.95, 0.42, 0.82),
	},
	"misty_surge": {
		"name": "Misty Surge", "category": "terrain_setter",
		"terrain": GameState.Terrain.MISTY,
		"callout": "MISTY TERRAIN!", "color": Color(0.98, 0.72, 0.90),
	},

	# --- Weather Speed / Cooldown Abusers (+35%) & Weather Recovery ---
	"swift_swim":  { "name": "Swift Swim",  "category": "weather_speed", "weather": GameState.Weather.RAIN,      "mult": WEATHER_SPEED_BONUS },
	"chlorophyll": { "name": "Chlorophyll", "category": "weather_speed", "weather": GameState.Weather.SUN,       "mult": WEATHER_SPEED_BONUS },
	"sand_rush":   { "name": "Sand Rush",   "category": "weather_speed", "weather": GameState.Weather.SANDSTORM, "mult": WEATHER_SPEED_BONUS, "sand_immune": true },
	"slush_rush":  { "name": "Slush Rush",  "category": "weather_speed", "weather": GameState.Weather.SNOW,      "mult": WEATHER_SPEED_BONUS },
	"rain_dish":   { "name": "Rain Dish",   "category": "weather_heal",  "weather": GameState.Weather.RAIN,      "heal_ratio": 0.0625, "callout": "RAIN DISH" },

	# --- 2. Immunity & Absorption ---
	"levitate":      { "name": "Levitate",      "category": "immunity", "immune_type": "ground",   "ungrounded": true, "callout": "LEVITATE!" },
	"flash_fire":    { "name": "Flash Fire",    "category": "absorb",   "immune_type": "fire",     "boost_type": "fire", "boost_mult": 1.50, "callout": "FLASH FIRE BOOST!" },
	"water_absorb":  { "name": "Water Absorb",  "category": "absorb",   "immune_type": "water",    "heal_ratio": 0.25, "callout": "WATER ABSORB!" },
	"volt_absorb":   { "name": "Volt Absorb",   "category": "absorb",   "immune_type": "electric", "heal_ratio": 0.25, "callout": "VOLT ABSORB!" },
	"earth_eater":   { "name": "Earth Eater",   "category": "absorb",   "immune_type": "ground",   "heal_ratio": 0.25, "callout": "EARTH EATER!" },
	"lightning_rod": { "name": "Lightning Rod", "category": "absorb",   "immune_type": "electric", "heal_ratio": 0.10, "boost_stat": "sp_atk", "boost_delta": 1, "callout": "LIGHTNING ROD!" },
	"storm_drain":   { "name": "Storm Drain",   "category": "absorb",   "immune_type": "water",    "boost_stat": "sp_atk", "boost_delta": 1, "callout": "STORM DRAIN!" },
	"sap_sipper":    { "name": "Sap Sipper",    "category": "absorb",   "immune_type": "grass",    "boost_stat": "atk",    "boost_delta": 1, "callout": "SAP SIPPER!" },

	# --- 3. Offensive Multipliers & Modifiers ---
	"intimidate":  { "name": "Intimidate",  "category": "switch_debuff", "stat": "atk", "delta": -1 },
	"huge_power":  { "name": "Huge Power",  "category": "offense", "phys_atk_mult": 2.0 },
	"pure_power":  { "name": "Pure Power",  "category": "offense", "phys_atk_mult": 2.0 },
	"technician":  { "name": "Technician",  "category": "offense", "low_bp_threshold": 60, "low_bp_mult": 1.5 },
	"adaptability":{ "name": "Adaptability","category": "offense", "stab_mult": 2.0 },
	"sheer_force": { "name": "Sheer Force", "category": "offense", "secondary_power_mult": 1.3, "strips_secondaries": true },
	"tough_claws": { "name": "Tough Claws", "category": "offense", "contact_mult": 1.3 },
	"moxie":       { "name": "Moxie",       "category": "on_ko",   "ko_stat": "atk", "ko_delta": 1, "callout": "MOXIE ATK +1!" },
	"beast_boost": { "name": "Beast Boost", "category": "on_ko",   "ko_highest_stat": true, "ko_delta": 1, "callout": "BEAST BOOST!" },
	"protosynthesis": {
		"name": "Protosynthesis",
		"category": "paradox_weather",
		"stat_mult": 1.30,
		"speed_dash_mult": 1.25,
		"speed_cd_mult": 0.80,
		"callout": "PROTOSYNTHESIS",
		"color": Color("#FFB838"),
	},
	"skill_link":  { "name": "Skill Link",  "category": "offense", "max_multi_hit": true },
	"no_guard":    { "name": "No Guard",    "category": "offense", "always_hit": true },
	"protean":     { "name": "Protean",     "category": "type_shift", "shift_on_cast": true, "callout": "PROTEAN!" },
	"libero":      { "name": "Libero",      "category": "type_shift", "shift_on_cast": true, "callout": "LIBERO!" },
	"mold_breaker":{ "name": "Mold Breaker","category": "offense", "ignores_defender_ability": true },
	"sniper":      { "name": "Sniper",      "category": "offense", "crit_mult": 2.25 },
	"infiltrator": { "name": "Infiltrator", "category": "offense", "bypasses_sub_and_screens": true },
	"blaze":       { "name": "Blaze",       "category": "pinch", "pinch_type": "fire",  "pinch_mult": 1.5 },
	"torrent":     { "name": "Torrent",     "category": "pinch", "pinch_type": "water", "pinch_mult": 1.5 },
	"overgrow":    { "name": "Overgrow",    "category": "pinch", "pinch_type": "grass", "pinch_mult": 1.5 },
	"gluttony":    { "name": "Gluttony",    "category": "pinch", "berry_hp_threshold": 0.50, "callout": "GLUTTONY!", "color": Color("#FF8FA3") },

	# --- 4. Defensive & Utility ---
	"sturdy":       { "name": "Sturdy",       "category": "defense", "survive_full_hp": true },
	"multiscale":   { "name": "Multiscale",   "category": "defense", "full_hp_dmg_mult": 0.5, "callout": "MULTISCALE!" },
	"magic_guard":  { "name": "Magic Guard",  "category": "defense", "indirect_immune": true },
	"magic_bounce": { "name": "Magic Bounce", "category": "defense", "reflects_status_and_hazards": true, "callout": "MAGIC BOUNCE!" },
	"regenerator":  { "name": "Regenerator",  "category": "switch_out", "switch_out_heal_ratio": 0.30, "callout": "REGENERATOR!" },
	"unaware":      { "name": "Unaware",      "category": "defense", "ignores_enemy_stages": true },
	"thick_fat":    { "name": "Thick Fat",    "category": "defense", "resists_types": ["fire", "ice"], "resist_mult": 0.5, "callout": "THICK FAT (-50%)!", "color": Color("#E8B84B") },
	"fluffy":       { "name": "Fluffy",       "category": "defense", "contact_dmg_mult": 0.5, "fire_dmg_mult": 2.0, "callout": "FLUFFY!", "color": Color("#FFD6E8") },
	"friend_guard": { "name": "Friend Guard", "category": "defense", "incoming_dmg_mult": 0.75, "callout": "FRIEND GUARD (-25%)!", "color": Color("#FFE58F") },
	"water_veil":   { "name": "Water Veil",   "category": "immunity", "burn_immune": true, "callout": "WATER VEIL!", "color": Color("#5CE1FF") },
	"cute_charm":   { "name": "Cute Charm",   "category": "contact_status", "contact_charm_chance": 0.30, "callout": "CUTE CHARM!", "color": Color("#FF8EC6") },
	"pickup":       { "name": "Pickup",       "category": "utility", "callout": "PICKUP!", "color": Color("#F4D06F") },
	"prankster":    { "name": "Prankster",    "category": "utility", "status_cooldown_mult": 0.60, "status_priority_bonus": 1 },
	"speed_boost":  { "name": "Speed Boost",  "category": "tick",    "speed_boost_interval": SPEED_BOOST_INTERVAL },
	"disguise":     { "name": "Disguise",     "category": "defense", "blocks_first_hit": true, "callout": "DISGUISE BUSTED!" },
	"rough_skin":   { "name": "Rough Skin",   "category": "contact_chip", "contact_chip_ratio": 0.125, "callout": "ROUGH SKIN!" },
	"iron_barbs":   { "name": "Iron Barbs",   "category": "contact_chip", "contact_chip_ratio": 0.125, "callout": "IRON BARBS!" },
	"clear_body":   { "name": "Clear Body",   "category": "defense", "blocks_stat_drops": true },
	"natural_cure": { "name": "Natural Cure", "category": "switch_out", "cures_status_on_switch": true },
	"soundproof":   { "name": "Soundproof",   "category": "immunity", "sound_immune": true },
	"oblivious":    { "name": "Oblivious",    "category": "defense", "taunt_immune": true },
	"inner_focus":  { "name": "Inner Focus",  "category": "defense", "flinch_immune": true, "intimidate_immune": true },
	"synapse_link": {
		"name": "Synapse Link",
		"category": "synapse_aura",
		"accuracy_mult": 1.20,
		"flinch_immune": true,
		"confusion_immune": true,
		"allied_bug_synapse": true,
		"callout": "SYNAPSE LINK!",
		"color": Color("#B458FF"),
	},
	"swarm_schooling": {
		"name": "Swarm Schooling",
		"category": "offense",
		"schooling_hp_threshold": 0.25,
		"schooling_atk_mult": 1.35,
		"schooling_def_mult": 0.80,
		"callout": "SWARM SCHOOLING!",
		"color": Color("#FFE066"),
	},
	"shadow_tag":   { "name": "Shadow Tag",   "category": "trap" },
	"arena_trap":   { "name": "Arena Trap",   "category": "trap" },
	"rock_head":    { "name": "Rock Head",    "category": "defense", "recoil_immune": true },
	"defiant":      { "name": "Defiant",      "category": "reactive", "on_stat_drop": { "atk": 2 } },
	"competitive":  { "name": "Competitive",  "category": "reactive", "on_stat_drop": { "sp_atk": 2 } },

	# --- 5. Original Paleo-Tech / Mesozoic Signature Abilities ---
	"amber_carapace": {
		"name": "Amber Carapace", "category": "paleo_signature",
		"first_hit_mult": 0.65, "callout": "AMBER CARAPACE (-35%)!",
		"color": Color(1.0, 0.72, 0.22),
	},
	"tectonic_momentum": {
		"name": "Tectonic Momentum", "category": "paleo_signature",
		"charge_time": TECTONIC_MOMENTUM_CHARGE_TIME, "melee_mult": 1.25,
		"callout": "TECTONIC MOMENTUM (+25%)!", "color": Color(0.95, 0.64, 0.28),
	},
	"conduit_overclock": {
		"name": "Conduit Overclock", "category": "paleo_signature",
		"overclock_cooldown_mult": 0.85,
		"callout": "CONDUIT OVERCLOCK!", "color": Color(0.24, 0.94, 1.0),
	},
	"apex_predator": {
		"name": "Apex Predator", "category": "paleo_signature",
		"ko_primal_charge": 35.0,
		"callout": "APEX PREDATOR +35% PRIMAL!", "color": Color(1.0, 0.50, 0.18),
	},

	# --- 6. Honey-Tree Exclusive Mesozoic Abilities ---
	"compound_eyes": {
		"name": "Compound Eyes", "category": "offense",
		"accuracy_mult": 1.30,
		"callout": "COMPOUND EYES!", "color": Color(0.46, 0.94, 1.0),
	},
	"static_sap": {
		"name": "Static Sap", "category": "contact_status",
		"contact_paralyze_chance": 0.30, "contact_slow_delta": -1,
		"callout": "STATIC SAP!", "color": Color(1.0, 0.84, 0.22),
	},
	"sharpness": {
		"name": "Sharpness", "category": "offense",
		"slicing_mult": 1.30,
		"callout": "SHARPNESS (+30%)!", "color": Color(1.0, 0.64, 0.22),
	},
	"sweet_scent": {
		"name": "Sweet Scent", "category": "offense",
		"crit_stage_bonus": 1, "accuracy_mult": 1.15,
		"callout": "SWEET SCENT!", "color": Color(0.98, 0.68, 0.82),
	},
	"strong_jaw": {
		"name": "Strong Jaw", "category": "offense",
		"biting_mult": 1.35,
		"callout": "STRONG JAW (+35%)!", "color": Color(0.96, 0.68, 0.26),
	},
	"solid_amber": {
		"name": "Solid Amber", "category": "defense",
		"super_effective_dmg_mult": 0.75,
		"callout": "SOLID AMBER (-25%)!", "color": Color(0.98, 0.72, 0.20),
	},
	"tinted_lens": {
		"name": "Tinted Lens", "category": "offense",
		"nve_dmg_mult": 2.0,
		"callout": "TINTED LENS!", "color": Color(0.56, 0.94, 0.64),
	},
	"amber_aegis": {
		"name": "Amber Aegis", "category": "defense",
		"full_hp_dmg_mult": 0.50,
		"callout": "AMBER AEGIS (-50%)!", "color": Color(1.0, 0.82, 0.32),
	},

	# --- 7. Weather-Exclusive Mesozoic Abilities ---
	"ash_veil": {
		"name": "Ash Veil", "category": "weather_evasion",
		"ow_weather": "volcanic_ashfall", "enemy_proj_tracking_mult": 0.80,
		"callout": "ASH VEIL!", "color": Color(0.84, 0.72, 0.66),
	},
	"storm_sail": {
		"name": "Storm Sail", "category": "ow_weather_heal",
		"ow_weather": "tropical_rain", "heal_interval": 5.0, "heal_ratio": 0.08,
		"callout": "STORM SAIL", "color": Color(0.32, 0.88, 1.0),
	},
	"amber_conduit": {
		"name": "Amber Conduit", "category": "guard_reflect",
		"guard_reflect_ratio": 0.25, "reflect_type": "electric",
		"callout": "AMBER CONDUIT!", "color": Color(1.0, 0.82, 0.28),
	},

	# --- 8. Legendary & Mythical Form-Change Signature Abilities ---
	"desolate_land": {
		"name": "Desolate Land", "category": "weather_setter",
		"weather": GameState.Weather.SUN, "extreme_weather": "desolate_land",
		"callout": "DESOLATE LAND: EXTREMELY HARSH SUN!", "color": Color(1.0, 0.44, 0.14),
	},
	"primordial_sea": {
		"name": "Primordial Sea", "category": "weather_setter",
		"weather": GameState.Weather.RAIN, "extreme_weather": "primordial_sea",
		"callout": "PRIMORDIAL SEA: HEAVY DELUGE!", "color": Color(0.22, 0.72, 1.0),
	},
	"delta_stream": {
		"name": "Delta Stream", "category": "weather_setter",
		"weather": GameState.Weather.NONE, "extreme_weather": "delta_stream",
		"callout": "DELTA STREAM: MYSTERIOUS AIR CURRENT!", "color": Color(0.28, 0.96, 0.62),
	},
	"multitype": {
		"name": "Multitype", "category": "type_shift",
		"callout": "MULTITYPE RESONANCE!", "color": Color(1.0, 0.88, 0.38),
	},
	"neuroforce": {
		"name": "Neuroforce", "category": "offense",
		"se_dmg_mult": 1.25, "callout": "NEUROFORCE (+25%)!", "color": Color(1.0, 0.90, 0.36),
	},
	"power_construct": {
		"name": "Power Construct", "category": "pinch",
		"callout": "POWER CONSTRUCT: CELLS ASSEMBLE!", "color": Color(0.32, 0.96, 0.56),
	},
	"turboblaze": {
		"name": "Turboblaze", "category": "offense",
		"ignores_defender_ability": true, "callout": "TURBOBLAZE!", "color": Color(1.0, 0.54, 0.24),
	},
	"teravolt": {
		"name": "Teravolt", "category": "offense",
		"ignores_defender_ability": true, "callout": "TERAVOLT!", "color": Color(0.34, 0.88, 1.0),
	},
	"tao_equilibrium": {
		"name": "Tao Equilibrium", "category": "offense",
		"ignores_defender_ability": true,
		"extra_stab_types": ["fire", "electric"],
		"boosted_moves": ["glaciate", "blue_flare", "bolt_strike"],
		"boosted_moves_mult": 1.15,
		"callout": "TAO EQUILIBRIUM!", "color": Color("#62ECFF"),
	},
	"prism_armor": {
		"name": "Prism Armor", "category": "defense",
		"super_effective_dmg_mult": 0.75, "callout": "PRISM ARMOR (-25%)!", "color": Color(0.88, 0.76, 1.0),
	},
	"full_metal_body": {
		"name": "Full Metal Body", "category": "defense",
		"blocks_stat_drops": true, "callout": "FULL METAL BODY!", "color": Color(0.86, 0.90, 0.96),
	},
	"shadow_shield": {
		"name": "Shadow Shield", "category": "defense",
		"full_hp_dmg_mult": 0.50, "callout": "SHADOW SHIELD (-50%)!", "color": Color(0.56, 0.46, 0.98),
	},
	"as_one_ice": {
		"name": "As One (Chilling Neigh)", "category": "on_ko",
		"ko_stat": "atk", "ko_delta": 1, "blocks_opposing_berries": true, "callout": "AS ONE: CHILLING NEIGH!", "color": Color(0.48, 0.90, 1.0),
	},
	"as_one_shadow": {
		"name": "As One (Grim Neigh)", "category": "on_ko",
		"ko_stat": "sp_atk", "ko_delta": 1, "blocks_opposing_berries": true, "callout": "AS ONE: GRIM NEIGH!", "color": Color(0.72, 0.38, 1.0),
	},
	"serene_grace": {
		"name": "Serene Grace", "category": "offense",
		"secondary_chance_mult": 2.0, "callout": "SERENE GRACE!", "color": Color(0.52, 0.94, 0.72),
	},
	"magician": {
		"name": "Magician", "category": "offense",
		"dmg_mult": 1.10, "callout": "MAGICIAN!", "color": Color(0.82, 0.42, 0.96),
	},
	"contrary": {
		"name": "Contrary", "category": "reactive",
		"callout": "CONTRARY!", "color": Color(0.96, 0.48, 0.72),
	},
	"pressure": {
		"name": "Pressure", "category": "defense",
		"callout": "PRESSURE!", "color": Color(0.68, 0.78, 0.96),
	},

	# --- 9. 13 Original Amber Epoch Legendary & Mythical Signature Abilities ---
	"magma_mantle": {
		"name": "Magma Mantle", "category": "weather_setter",
		"weather": GameState.Weather.SUN, "super_effective_dmg_mult": 0.75,
		"contact_burn_chance": 0.30,
		"callout": "MAGMA MANTLE: HARSH SUN!", "color": Color("#FF6424"),
	},
	"thermal_updraft": {
		"name": "Thermal Updraft", "category": "offense",
		"move_speed_mult": 1.20, "flying_dragon_cd_mult": 0.85,
		"dodge_updraft_duration": 4.0, "dodge_updraft_mult": 1.20, "dodge_cd_shave": 0.8,
		"callout": "THERMAL UPDRAFT!", "color": Color("#38E698"),
	},
	"apex_carapace": {
		"name": "Apex Carapace", "category": "paleo_signature",
		"first_hit_mult": 0.65, "contact_mult": 1.20, "bypasses_sub_and_screens": true,
		"callout": "APEX CARAPACE (-35%)!", "color": Color("#D4A04C"),
	},
	"abyssal_chill": {
		"name": "Abyssal Chill", "category": "weather_setter",
		"weather": GameState.Weather.SNOW, "super_effective_dmg_mult": 0.80,
		"chill_cooldown": ABYSSAL_CHILL_COOLDOWN,
		"callout": "ABYSSAL CHILL: SNOWSCAPE!", "color": Color("#5CE4FF"),
	},
	"ash_squall_hunter": {
		"name": "Ash Squall Hunter", "category": "offense",
		"ambush_dmg_mult": 1.30, "internal_cooldown": ASH_SQUALL_HUNTER_COOLDOWN,
		"ambush_cd_shave": 1.2,
		"callout": "ASH SQUALL HUNTER (+30%)!", "color": Color("#FFE038"),
	},
	"boiling_pitch": {
		"name": "Boiling Pitch", "category": "contact_chip",
		"contact_chip_ratio": 0.125, "contact_slow_delta": -1, "contact_poison_chance": 0.30,
		"impaired_target_mult": 1.15,
		"callout": "BOILING PITCH!", "color": Color("#A852E0"),
	},
	"primeval_renewal": {
		"name": "Primeval Renewal", "category": "terrain_setter",
		"terrain": GameState.Terrain.GRASSY, "renewal_interval": PRIMEVAL_RENEWAL_INTERVAL,
		"renewal_heal_ratio": 0.07, "switch_out_heal_ratio": 0.20,
		"callout": "PRIMEVAL RENEWAL!", "color": Color("#52E87A"),
	},
	"carved_bastion": {
		"name": "Carved Bastion", "category": "defense",
		"super_effective_dmg_mult": 0.75, "blocks_stat_drops": true,
		"parry_heal_ratio": 0.08, "parry_primal_charge": 15.0,
		"callout": "CARVED BASTION (-25%)!", "color": Color("#C89048"),
	},
	"geyser_resonance": {
		"name": "Geyser Resonance", "category": "offense",
		"always_hit": true, "crit_stage_bonus": 1,
		"special_cd_shave_ratio": 0.15, "resonance_cooldown": GEYSER_RESONANCE_COOLDOWN,
		"callout": "GEYSER RESONANCE!", "color": Color("#7CE0FF"),
	},
	"ossuary_echo": {
		"name": "Ossuary Echo", "category": "immunity",
		"immune_type": "ground", "ungrounded": true,
		"echo_reflect_ratio": 0.10, "weakened_dmg_mult": 1.20, "echo_cooldown": OSSUARY_ECHO_COOLDOWN,
		"callout": "OSSUARY ECHO!", "color": Color("#C86EFF"),
	},
	"amber_stasis": {
		"name": "Amber Stasis", "category": "defense",
		"uses_per_battle": 1, "stasis_invuln_sec": 1.5,
		"reflects_status_and_hazards": true,
		"callout": "AMBER STASIS!", "color": Color("#FFB838"),
	},
	"impact_horizon": {
		"name": "Impact Horizon", "category": "offense",
		"ignores_defender_ability": true, "se_dmg_mult": 1.25,
		"entry_defense_shred": -1,
		"callout": "IMPACT HORIZON!", "color": Color("#FF4830"),
	},
	"heart_of_the_accord": {
		"name": "Heart of the Accord", "category": "defense",
		"blocks_stat_drops": true, "stab_mult": 1.75, "super_effective_dmg_mult": 0.80,
		"entry_primal_charge": 10.0, "primal_charge_mult": 1.20,
		"callout": "HEART OF THE ACCORD!", "color": Color("#FFE066"),
	},

	# --- 10. Complete Competitive, Ambree Evolution, Tyranid & Imported Gen 1-9 Abilities ---
	"battle_armor": {
		"name": "Battle Armor", "category": "defense",
		"crit_immune": true, "callout": "BATTLE ARMOR!", "color": Color("#9FB4C8"),
	},
	"shell_armor": {
		"name": "Shell Armor", "category": "defense",
		"crit_immune": true, "callout": "SHELL ARMOR!", "color": Color("#8AA8C0"),
	},
	"super_luck": {
		"name": "Super Luck", "category": "offense",
		"crit_stage_bonus": 1, "callout": "SUPER LUCK!", "color": Color("#FFD166"),
	},
	"anger_point": {
		"name": "Anger Point", "category": "reactive",
		"max_atk_on_crit": true, "callout": "ANGER POINT!", "color": Color("#FF4A3D"),
	},
	"white_smoke": {
		"name": "White Smoke", "category": "defense",
		"blocks_stat_drops": true, "callout": "WHITE SMOKE!", "color": Color("#DCE6F2"),
	},
	"hyper_cutter": {
		"name": "Hyper Cutter", "category": "defense",
		"blocks_atk_drop": true, "callout": "HYPER CUTTER!", "color": Color("#E07A5F"),
	},
	"own_tempo": {
		"name": "Own Tempo", "category": "defense",
		"confusion_immune": true, "intimidate_immune": true,
		"callout": "OWN TEMPO!", "color": Color("#F4B8D4"),
	},
	"scrappy": {
		"name": "Scrappy", "category": "offense",
		"hits_ghost_normal_fighting": true, "intimidate_immune": true,
		"callout": "SCRAPPY!", "color": Color("#F2A65A"),
	},
	"overcoat": {
		"name": "Overcoat", "category": "defense",
		"weather_chip_immune": true, "powder_immune": true,
		"callout": "OVERCOAT!", "color": Color("#A8B8C8"),
	},
	"quark_drive": {
		"name": "Quark Drive", "category": "paradox_terrain",
		"stat_mult": 1.30, "speed_dash_mult": 1.25, "speed_cd_mult": 0.80,
		"callout": "QUARK DRIVE", "color": Color("#4AE8FF"),
	},
	"swarm": {
		"name": "Swarm", "category": "pinch",
		"pinch_type": "bug", "pinch_mult": 1.5,
		"callout": "SWARM (+50%)!", "color": Color("#A8E03C"),
	},
	"corrosion": {
		"name": "Corrosion", "category": "offense",
		"poison_bypasses_immunity": true,
		"callout": "CORROSION!", "color": Color("#B852E8"),
	},
	"gale_wings": {
		"name": "Gale Wings", "category": "offense",
		"flying_full_hp_cd_mult": 0.65, "flying_full_hp_priority": 1,
		"callout": "GALE WINGS!", "color": Color("#7CE8FF"),
	},
	"guts": {
		"name": "Guts", "category": "offense",
		"status_phys_atk_mult": 1.50,
		"callout": "GUTS (+50% ATK)!", "color": Color("#FF7844"),
	},
	"ice_body": {
		"name": "Ice Body", "category": "weather_heal",
		"weather": GameState.Weather.SNOW, "heal_ratio": 0.0625,
		"callout": "ICE BODY", "color": Color("#7CE4FF"),
	},
	"iron_fist": {
		"name": "Iron Fist", "category": "offense",
		"punching_mult": 1.20,
		"callout": "IRON FIST (+20%)!", "color": Color("#D88A48"),
	},
	"poison_point": {
		"name": "Poison Point", "category": "contact_status",
		"contact_poison_chance": 0.30,
		"callout": "POISON POINT!", "color": Color("#B65CF0"),
	},
	"merciless": {
		"name": "Merciless", "category": "offense",
		"always_crit_poisoned": true,
		"callout": "MERCILESS CRIT!", "color": Color("#C44CE8"),
	},
	"sand_force": {
		"name": "Sand Force", "category": "offense",
		"sand_power_mult": 1.30, "sand_immune": true,
		"callout": "SAND FORCE (+30%)!", "color": Color("#D9B26F"),
	},
	"aerilate": {
		"name": "Aerilate", "category": "offense",
		"normal_convert_type": "Flying", "normal_convert_mult": 1.20,
		"callout": "AERILATE!", "color": Color("#8AE4FF"),
	},
	"pixilate": {
		"name": "Pixilate", "category": "offense",
		"normal_convert_type": "Fairy", "normal_convert_mult": 1.20,
		"callout": "PIXILATE!", "color": Color("#FFA4DC"),
	},
	"synchronize": {
		"name": "Synchronize", "category": "reactive",
		"mirrors_status": true,
		"callout": "SYNCHRONIZE!", "color": Color("#D87CFF"),
	},
	"solid_rock": {
		"name": "Solid Rock", "category": "defense",
		"super_effective_dmg_mult": 0.75,
		"callout": "SOLID ROCK (-25%)!", "color": Color("#C49A6C"),
	},
	"filter": {
		"name": "Filter", "category": "defense",
		"super_effective_dmg_mult": 0.75,
		"callout": "FILTER (-25%)!", "color": Color("#9EC4E8"),
	},
	"cursed_body": {
		"name": "Cursed Body", "category": "reactive",
		"disable_chance": 0.30, "disable_cd_penalty": 2.5,
		"callout": "CURSED BODY!", "color": Color("#9A5CE6"),
	},
	"quick_feet": {
		"name": "Quick Feet", "category": "utility",
		"status_speed_mult": 1.35, "status_cd_mult": 0.75,
		"callout": "QUICK FEET!", "color": Color("#FFE055"),
	},
	"cycad_bloom": {
		"name": "Cycad Bloom", "category": "weather_heal",
		"weather": GameState.Weather.SUN, "heal_ratio": 0.0625, "grass_bloom_mult": 1.20,
		"callout": "CYCAD BLOOM!", "color": Color("#5EE878"),
	},
	"rks_system": {
		"name": "RKS System", "category": "type_shift",
		"rks_boost_mult": 1.20,
		"callout": "RKS SYSTEM!", "color": Color("#B8DCFF"),
	},
	"soul_heart": {
		"name": "Soul-Heart", "category": "on_ko",
		"any_faint_stat": "sp_atk",
		"callout": "SOUL-HEART SPA +1!", "color": Color("#FFA8D0"),
	},
	"chilling_neigh": {
		"name": "Chilling Neigh", "category": "on_ko",
		"ko_stat": "atk", "ko_delta": 1,
		"callout": "CHILLING NEIGH ATK +1!", "color": Color("#6EE4FF"),
	},
	"grim_neigh": {
		"name": "Grim Neigh", "category": "on_ko",
		"ko_stat": "sp_atk", "ko_delta": 1,
		"callout": "GRIM NEIGH SPA +1!", "color": Color("#A864FF"),
	},
	"victory_star": {
		"name": "Victory Star", "category": "offense",
		"accuracy_mult": 1.10, "dmg_mult": 1.10,
		"callout": "VICTORY STAR!", "color": Color("#FFD24C"),
	},
	"unseen_fist": {
		"name": "Unseen Fist", "category": "offense",
		"contact_pierces_protect": true, "bypasses_sub_and_screens": true,
		"callout": "UNSEEN FIST!", "color": Color("#6A84C8"),
	},
	"hydration": {
		"name": "Hydration", "category": "weather_heal",
		"weather": GameState.Weather.RAIN, "rain_cures_status": true,
		"callout": "HYDRATION!", "color": Color("#4ED6FF"),
	},
	"sticky_hold": {
		"name": "Sticky Hold", "category": "defense",
		"locks_held_item": true,
		"callout": "STICKY HOLD!", "color": Color("#7ED46C"),
	},
	"unburden": {
		"name": "Unburden", "category": "utility",
		"unburden_speed_mult": 1.35, "unburden_cd_mult": 0.75,
		"callout": "UNBURDEN!", "color": Color("#94E8C4"),
	},
	"toxic_chain": {
		"name": "Toxic Chain", "category": "offense",
		"toxic_chain_chance": 0.30,
		"callout": "TOXIC CHAIN!", "color": Color("#B848E8"),
	},
	"poison_puppeteer": {
		"name": "Poison Puppeteer", "category": "offense",
		"puppeteer_bonus_ratio": 0.06,
		"callout": "POISON PUPPETEER!", "color": Color("#D058F2"),
	},
	"effect_spore": {
		"name": "Effect Spore", "category": "contact_status",
		"contact_spore_chance": 0.30,
		"callout": "EFFECT SPORE!", "color": Color("#8CE064"),
	},
	"justified": {
		"name": "Justified", "category": "reactive",
		"dark_hit_atk_delta": 1,
		"callout": "JUSTIFIED ATK +1!", "color": Color("#64C8FF"),
	},
	"shed_skin": {
		"name": "Shed Skin", "category": "tick",
		"shed_skin_interval": 5.0, "shed_skin_chance": 0.33,
		"callout": "SHED SKIN!", "color": Color("#C4D884"),
	},
	"run_away": {
		"name": "Run Away", "category": "utility",
		"guaranteed_flee": true, "move_speed_mult": 1.15,
		"callout": "RUN AWAY!", "color": Color("#E8D28C"),
	},
	"magnet_pull": {
		"name": "Magnet Pull", "category": "trap",
		"traps_type": "steel",
		"callout": "MAGNET PULL!", "color": Color("#B8C8DC"),
	},
	"berserk": {
		"name": "Berserk", "category": "pinch",
		"berserk_sp_atk_delta": 1,
		"callout": "BERSERK SPA +1!", "color": Color("#E03A52"),
	},
	"frisk": {
		"name": "Frisk", "category": "utility",
		"reveals_held_item": true,
		"callout": "FRISK!", "color": Color("#C8A8F0"),
	},
	"guard_dog": {
		"name": "Guard Dog", "category": "defense",
		"intimidate_boosts_atk": true, "blocks_forced_switch": true,
		"callout": "GUARD DOG ATK +1!", "color": Color("#C89668"),
	},
	"leaf_guard": {
		"name": "Leaf Guard", "category": "defense",
		"sun_status_immune": true,
		"callout": "LEAF GUARD!", "color": Color("#6CE068"),
	},
	"aura_break": {
		"name": "Aura Break", "category": "defense",
		"aura_break_mult": 0.75,
		"callout": "AURA BREAK!", "color": Color("#48E488"),
	},
	"rivalry": {
		"name": "Rivalry", "category": "offense",
		"same_type_mult": 1.15,
		"callout": "RIVALRY (+15%)!", "color": Color("#F07848"),
	},
	"hustle": {
		"name": "Hustle", "category": "offense",
		"phys_atk_mult": 1.50, "accuracy_mult": 0.80,
		"callout": "HUSTLE!", "color": Color("#FF9844"),
	},
	"reckless": {
		"name": "Reckless", "category": "offense",
		"recoil_move_mult": 1.20,
		"callout": "RECKLESS (+20%)!", "color": Color("#F26044"),
	},
	"unnerve": {
		"name": "Unnerve", "category": "defense",
		"blocks_enemy_berries": true,
		"callout": "UNNERVE!", "color": Color("#A070D8"),
	},
	"weak_armor": {
		"name": "Weak Armor", "category": "reactive",
		"phys_hit_def_delta": -1, "phys_hit_spd_delta": 2,
		"callout": "WEAK ARMOR!", "color": Color("#9EC8E4"),
	},
	"mega_launcher": {
		"name": "Mega Launcher", "category": "offense",
		"pulse_mult": 1.50,
		"callout": "MEGA LAUNCHER (+50%)!", "color": Color("#48B8FF"),
	},
	"parental_bond": {
		"name": "Parental Bond", "category": "offense",
		"followup_damage_mult": 0.25,
		"callout": "PARENTAL BOND (2x HIT)!", "color": Color("#F4C878"),
	},
	"refrigerate": {
		"name": "Refrigerate", "category": "offense",
		"normal_convert_type": "Ice", "normal_convert_mult": 1.20,
		"callout": "REFRIGERATE!", "color": Color("#88F0FF"),
	},
	"solar_power": {
		"name": "Solar Power", "category": "offense",
		"sun_sp_atk_mult": 1.50,
		"callout": "SOLAR POWER (+50%)!", "color": Color("#FF7430"),
	},
	"steadfast": {
		"name": "Steadfast", "category": "reactive",
		"flinch_speed_boost": 1,
		"callout": "STEADFAST SPD +1!", "color": Color("#64A8FF"),
	},
	"insomnia": {
		"name": "Insomnia", "category": "immunity",
		"sleep_immune": true,
		"callout": "INSOMNIA!", "color": Color("#D888FF"),
	},
	"trace": {
		"name": "Trace", "category": "reactive",
		"copies_foe_ability": true,
		"callout": "TRACE!", "color": Color("#F0D060"),
	},
}


static func normalize_id(ability_id: String) -> String:
	var k := ability_id.strip_edges().to_lower().replace(" ", "_")
	if LEGACY_ABILITY_ALIASES.has(k):
		return str(LEGACY_ABILITY_ALIASES[k])
	return k


static func has_ability_def(ability_id: String) -> bool:
	return ABILITIES.has(normalize_id(ability_id))


static func get_ability_data(ability_id: String) -> Dictionary:
	var key := normalize_id(ability_id)
	if ABILITIES.has(key):
		return ABILITIES[key] as Dictionary
	return {}


static func get_all_ability_ids() -> Array[String]:
	var ids: Array[String] = []
	for k in ABILITIES.keys():
		ids.append(str(k))
	return ids


static func get_ability_trigger_hook(ability_id: String) -> String:
	## Maps every ability in ABILITIES to its canonical BattleArena trigger hook:
	##   on_entry | on_hit | on_take_damage | on_weather | on_low_hp | passive_stat
	var key := normalize_id(ability_id)
	if not ABILITIES.has(key):
		return ""
	var ab: Dictionary = ABILITIES[key] as Dictionary
	var cat := str(ab.get("category", ""))
	match key:
		"amber_carapace", "apex_carapace", "heart_of_the_accord", "impact_horizon", "protosynthesis", "quark_drive", "frisk", "pressure", "unnerve", "aura_break":
			return "on_entry"
		"tectonic_momentum", "apex_predator", "ash_squall_hunter", "geyser_resonance", "rks_system", "toxic_chain", "poison_puppeteer":
			return "on_hit"
		"conduit_overclock", "thermal_updraft", "quick_feet", "unburden", "run_away", "gale_wings":
			return "passive_stat"
		"sturdy", "multiscale", "amber_aegis", "solid_amber", "solid_rock", "filter", "magic_guard", "magic_bounce", "disguise", "rock_head", "clear_body", "white_smoke", "hyper_cutter", "inner_focus", "oblivious", "own_tempo", "unaware", "carved_bastion", "amber_stasis", "battle_armor", "shell_armor", "overcoat", "sticky_hold", "guard_dog", "leaf_guard":
			return "on_take_damage"
	match cat:
		"weather_setter", "terrain_setter", "switch_debuff", "switch_out", "trap":
			return "on_entry"
		"weather_speed", "weather_heal", "weather_evasion", "ow_weather_heal":
			return "on_weather"
		"pinch":
			return "on_low_hp"
		"immunity", "absorb", "contact_chip", "contact_status", "guard_reflect", "reactive":
			return "on_take_damage"
		"on_ko", "type_shift":
			return "on_hit"
		"offense", "utility", "tick", "defense":
			return "passive_stat"
		_:
			return "passive_stat"


static func emit_ability_proc(battler: ArenaBattler, ability_id: String = "", detail_text: String = "") -> void:
	## Fires the carved-bronze BattleHUD Ability Activation Toast + subtle elemental glint on proc!
	if battler == null:
		return
	var key := normalize_id(ability_id if not ability_id.is_empty() else battler.ability)
	var ab := get_ability_data(key)
	var disp_name := str(ab.get("name", key.replace("_", " ").capitalize()))
	if disp_name.is_empty():
		return
	var element := str(ab.get("immune_type", ab.get("pinch_type", ""))).capitalize()
	var fallback: Color = MoveDatabase.TYPE_COLORS.get(element, Color("#F4A236"))
	var col: Color = ab.get("color", fallback)
	battler.ability_proc_triggered.emit(disp_name, col, detail_text)


static func _get_game_state() -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("GameState")
	return null


static func _get_arena_environment(battler: ArenaBattler) -> Node:
	if battler == null or not battler.is_inside_tree() or battler.get_tree() == null:
		return null
	var env := battler.get_tree().get_first_node_in_group("arena_environment")
	if env != null:
		return env
	var p := battler.get_parent()
	while p != null:
		if p is ArenaEnvironment:
			return p
		var child := p.get_node_or_null("ArenaEnvironment")
		if child != null:
			return child
		p = p.get_parent()
	return null


const ABILITY_IGNORING_MOVES: Array[String] = [
	"sunsteel_strike",
	"moongeist_beam",
	"photon_geyser",
	"light_that_burns_the_sky",
]
const UNSUPPRESSIBLE_DEFENDER_ABILITIES: Array[String] = [
	"shadow_shield",
	"prism_armor",
	"full_metal_body",
	"multitype",
	"rks_system",
	"stance_change",
	"power_construct",
]

static func move_ignores_defender_ability(attacker: ArenaBattler, move_data: MoveVFXData, defender: ArenaBattler = null) -> bool:
	if defender != null and UNSUPPRESSIBLE_DEFENDER_ABILITIES.has(normalize_id(defender.ability)):
		return false
	if attacker != null and bool(get_ability_data(attacker.ability).get("ignores_defender_ability", false)):
		return true
	if move_data != null and ABILITY_IGNORING_MOVES.has(move_data.move_id.strip_edges().to_lower()):
		return true
	return false


static func is_magic_bounce_reflectable(move_data: MoveVFXData) -> bool:
	if move_data == null:
		return false
	if move_data.category == MoveVFXData.Category.STATUS:
		if move_data.sets_hazard != "":
			return true
		if move_data.applies_taunt or move_data.applies_encore_duration > 0.0:
			return true
		if move_data.inflicts_status != 0 or not move_data.status_effect.is_empty():
			return true
		if not move_data.target_stat_changes.is_empty() or not move_data.timed_target_debuff.is_empty() or move_data.traps_target or move_data.forces_target_switch:
			return true
	return false


static func strips_move_secondaries(attacker: ArenaBattler, move_data: MoveVFXData) -> bool:
	return is_instance_valid(attacker) and bool(get_ability_data(attacker.ability).get("strips_secondaries", false)) and move_has_secondary_effect(move_data)


static func move_has_secondary_effect(move_data: MoveVFXData) -> bool:
	if move_data == null or move_data.category == MoveVFXData.Category.STATUS:
		return false
	if move_data.status_chance > 0.0 and (move_data.inflicts_status != 0 or not move_data.status_effect.is_empty()):
		return true
	if move_data.stat_change_chance > 0.0 and (not move_data.target_stat_changes.is_empty() or not move_data.timed_target_debuff.is_empty()):
		return true
	if move_data.flinch_duration > 0.0 and move_data.flinch_chance > 0.0:
		return true
	if move_data.stat_change_chance > 0.0 and not move_data.self_stat_changes.is_empty():
		for delta in move_data.self_stat_changes.values():
			if int(delta) > 0:
				return true
	return false


# ==============================================================================
# Hook 1: on_switch_in
# ==============================================================================

static func on_switch_in(battler: ArenaBattler) -> void:
	if battler == null or battler.hp <= 0 or battler.state == ArenaBattler.State.FAINT:
		return

	# Reset per-switch-in ability runtime flags
	battler._protean_used_this_switch = false
	battler._flash_fire_boosted = false
	battler._speed_boost_timer = 0.0
	battler._tectonic_move_timer = 0.0
	battler._tectonic_empowered = battler.turn_based_mode and battler.has_ability("tectonic_momentum")
	battler._amber_carapace_ready = battler.has_ability("amber_carapace")
	battler._apex_carapace_ready = battler.has_ability("apex_carapace")
	battler._thermal_updraft_timer = 1.0 if (battler.turn_based_mode and battler.has_ability("thermal_updraft")) else 0.0
	battler._ash_squall_empowered = false
	battler._storm_sail_timer = 0.0
	battler._primeval_renewal_timer = 0.0
	battler._magnet_rise_timer = 0.0
	battler._unburden_active = false
	battler._shed_skin_timer = 0.0
	battler._cycad_bloom_timer = 0.0
	battler._cursed_body_disabled_move = ""
	battler._cursed_body_disabled_turns = 0
	battler.beast_boost_stat = ""
	battler.beast_boost_bonus = 0.0
	battler._berserk_armed = battler.max_hp > 0 and (float(battler.hp) / float(battler.max_hp)) >= 0.50
	battler.protosynthesis_active = false
	battler.protosynthesis_stat = ""
	battler.protosynthesis_source = ""
	battler.set_protosynthesis_aura_active(false)

	var ab := get_ability_data(battler.ability)
	if ab.is_empty():
		return
	var ab_key := normalize_id(battler.ability)
	if ab_key == "multitype" or ab_key == "rks_system":
		var shifted := battler.sync_multitype_from_held_item()
		if MultitypeHelper.is_plate(battler.get_held_item_id()) or battler.get_held_item_id().ends_with("_memory"):
			var plate_pal := MultitypeHelper.resolve_judgment_palette(battler.get_held_item_id())
			var accent: Color = plate_pal[0] if not plate_pal.is_empty() else (ab.get("color", Color(1.0, 0.88, 0.38)) as Color)
			var prefix := "RKS SYSTEM" if ab_key == "rks_system" else "MULTITYPE"
			battler._emit_callout("%s: %s!" % [prefix, shifted.to_upper()], accent, Vector2(0, -18))
			emit_ability_proc(battler, battler.ability, shifted.to_upper())
		return
	if ab_key == "protosynthesis":
		evaluate_protosynthesis(battler)
		return
	if ab_key == "quark_drive":
		evaluate_quark_drive(battler)
		return
	var gs := _get_game_state()
	var cat := str(ab.get("category", ""))

	if cat == "weather_setter" and gs != null:
		if not LegendaryFormManager.check_battle_entry_transform(battler).is_empty():
			return
		var ext_kind := str(ab.get("extreme_weather", ""))
		# Normal weather setters cannot overwrite active Desolate Land / Primordial Sea / Delta Stream
		if ext_kind.is_empty() and (
			is_extreme_weather_active(battler, "desolate_land")
			or is_extreme_weather_active(battler, "primordial_sea")
			or is_extreme_weather_active(battler, "delta_stream")
		):
			return
		if ext_kind == "delta_stream":
			if int(gs.get("active_weather")) != GameState.Weather.NONE:
				gs.call("clear_weather")
			battler._trigger_weather_ability_feedback(str(ab.get("callout", "DELTA STREAM!")), ab.get("color", Color(0.28, 0.96, 0.62)) as Color)
			emit_ability_proc(battler, ab_key, "STRONG WINDS")
			return
		var target_w: int = int(ab.get("weather", 0))
		if int(gs.get("active_weather")) != target_w or not ext_kind.is_empty():
			var rock_item := str(ab.get("rock_item", ""))
			var dur: float = 24.0 if (not rock_item.is_empty() and battler.get_held_item_id() == rock_item) else (36.0 if not ext_kind.is_empty() else 18.0)
			gs.call("set_weather", target_w, dur)
			battler._trigger_weather_ability_feedback(str(ab.get("callout", "WEATHER!")), ab.get("color", Color.WHITE) as Color)
			emit_ability_proc(battler, battler.ability, str(ab.get("callout", "")))
		elif ab_key in ["magma_mantle", "abyssal_chill"]:
			emit_ability_proc(battler, ab_key, "ACTIVE")
	elif cat == "terrain_setter" and gs != null:
		var target_t: int = int(ab.get("terrain", 0))
		if int(gs.get("active_terrain")) != target_t:
			var dur: float = 24.0 if battler.get_held_item_id() == "terrain_extender" else 16.0
			gs.call("set_terrain", target_t, dur)
			battler._trigger_weather_ability_feedback(str(ab.get("callout", "TERRAIN!")), ab.get("color", Color.WHITE) as Color)
			emit_ability_proc(battler, battler.ability, str(ab.get("callout", "")))
		elif ab_key == "primeval_renewal":
			emit_ability_proc(battler, ab_key, "CANOPY READY")
	elif cat == "switch_debuff":
		battler.trigger_switch_in_intimidate()
		emit_ability_proc(battler, battler.ability, "ATK -1")
	elif ab_key == "pressure":
		battler._emit_callout("PRESSURE!", ab.get("color", Color(0.68, 0.78, 0.96)) as Color, Vector2(0, -14))
		emit_ability_proc(battler, "pressure", "FOE CD +15%")
	elif ab_key == "unnerve":
		battler._emit_callout("UNNERVE!", ab.get("color", Color("#A070D8")) as Color, Vector2(0, -14))
		emit_ability_proc(battler, "unnerve", "NO FOE BERRIES")
	elif ab_key == "aura_break":
		battler._emit_callout("AURA BREAK!", ab.get("color", Color("#48E488")) as Color, Vector2(0, -14))
		emit_ability_proc(battler, "aura_break", "-25% DARK/FAIRY")
	elif ab_key == "frisk":
		for opp in battler.get_opposing_battlers():
			if opp != null and opp.hp > 0:
				var opp_item := opp.get_held_item_id()
				if not opp_item.is_empty():
					var item_lbl := opp_item.replace("_", " ").to_upper()
					battler._emit_callout("FRISK: %s!" % item_lbl, ab.get("color", Color("#C8A8F0")) as Color, Vector2(0, -16))
					emit_ability_proc(battler, "frisk", item_lbl)
					break
	elif ab_key == "trace":
		const UNTRACEABLE := ["trace", "multitype", "rks_system", "power_construct", "disguise", "stance_change", "delta_stream", "desolate_land", "primordial_sea", "parental_bond"]
		for opp in battler.get_opposing_battlers():
			if opp != null and opp.hp > 0:
				var opp_ab := normalize_id(opp.ability)
				if not opp_ab.is_empty() and has_ability_def(opp_ab) and not UNTRACEABLE.has(opp_ab):
					if battler._traced_original_ability.is_empty():
						battler._traced_original_ability = "trace"
					battler.ability = opp_ab
					var copied_name := str(get_ability_data(opp_ab).get("name", opp_ab.capitalize())).to_upper()
					battler._emit_callout("TRACE: %s!" % copied_name, ab.get("color", Color("#F0D060")) as Color, Vector2(0, -16))
					emit_ability_proc(battler, "trace", copied_name)
					on_switch_in(battler)
					break
	elif ab_key == "amber_carapace":
		battler._emit_callout("AMBER CARAPACE READY!", ab.get("color", Color(1.0, 0.72, 0.22)) as Color, Vector2(0, -14))
		emit_ability_proc(battler, "amber_carapace", "-35% FIRST HIT")
	elif ab_key == "apex_carapace":
		battler._emit_callout("APEX CARAPACE LOCKED!", ab.get("color", Color("#D4A04C")) as Color, Vector2(0, -14))
		emit_ability_proc(battler, "apex_carapace", "-35% PLATE")
	elif ab_key == "impact_horizon":
		for opp in battler.get_opposing_battlers():
			if opp != null and opp.hp > 0 and not opp.is_immune_to_stat_drop("def"):
				opp.modify_stat_stage("def", int(ab.get("entry_defense_shred", -1)), true)
				opp.modify_stat_stage("sp_def", int(ab.get("entry_defense_shred", -1)), false)
		battler._emit_callout("IMPACT HORIZON!", ab.get("color", Color("#FF4830")) as Color, Vector2(0, -16))
		emit_ability_proc(battler, "impact_horizon", "CRATER PRESSURE")
	elif ab_key == "heart_of_the_accord":
		if gs != null and gs.has_method("clear_side_hazards"):
			gs.call("clear_side_hazards", battler.get_battle_side())
		battler.add_primal_charge(float(ab.get("entry_primal_charge", 10.0)))
		battler._emit_callout("HEART OF THE ACCORD!", ab.get("color", Color("#FFE066")) as Color, Vector2(0, -16))
		emit_ability_proc(battler, "heart_of_the_accord", "HARMONY +10% PRML")


# ==============================================================================
# Hook 2: on_switch_out (Regenerator & Natural Cure)
# ==============================================================================

static func on_switch_out(battler: ArenaBattler) -> void:
	if battler == null or battler.hp <= 0 or battler.state == ArenaBattler.State.FAINT:
		return
	var ab := get_ability_data(battler.ability)
	if ab.is_empty():
		return

	if float(ab.get("switch_out_heal_ratio", 0.0)) > 0.0 and battler.hp < battler.max_hp:
		var ratio: float = float(ab["switch_out_heal_ratio"])
		var heal_amt: int = maxi(1, int(round(float(battler.max_hp) * ratio)))
		battler.hp = mini(battler.max_hp, battler.hp + heal_amt)
		battler._sync_hp_to_party()
		battler.hp_changed.emit(battler.hp, battler.max_hp)
		battler._emit_callout("REGENERATOR +%d!" % heal_amt, Color(0.42, 0.96, 0.62), Vector2(0, -14))
		emit_ability_proc(battler, battler.ability, "+%d HP" % heal_amt)

	if bool(ab.get("cures_status_on_switch", false)) and battler.status != ArenaBattler.StatusCondition.NONE:
		battler.clear_status()
		battler._emit_callout("NATURAL CURE!", Color(0.55, 0.96, 0.84), Vector2(0, -14))
		emit_ability_proc(battler, battler.ability, "STATUS CURED")

	# Restore Trace on switch-out so the battler re-copies the opponent's ability on its next switch-in!
	if not battler._traced_original_ability.is_empty():
		battler.ability = battler._traced_original_ability
		battler._traced_original_ability = ""


# ==============================================================================
# Hook 3: on_before_hit (Type Shift, Magic Bounce, Absorption, Multipliers, Disguise)
# ==============================================================================

static func _battler_is_bug_type(battler: ArenaBattler) -> bool:
	if battler == null:
		return false
	for t in battler.types:
		if str(t).strip_edges().to_lower() == "bug":
			return true
	return false


static func has_synapse_link_aura(battler: ArenaBattler) -> bool:
	## True if this battler has Synapse Link directly, OR is a Bug-type allied with a party/team
	## member carrying Synapse Link (Operation Synapse psychic cohesion passive).
	if battler == null:
		return false
	if normalize_id(battler.ability) == "synapse_link":
		return true
	if not _battler_is_bug_type(battler):
		return false
	if battler.is_player and GameState != null:
		for m in GameState.party:
			if m is Dictionary and not bool((m as Dictionary).get("is_egg", false)) and int((m as Dictionary).get("hp", 0)) > 0:
				var mab := normalize_id(str((m as Dictionary).get("ability", (m as Dictionary).get("ability_id", ""))))
				if mab == "synapse_link":
					return true
	return false


static func get_accuracy_multiplier(attacker: ArenaBattler) -> float:
	if attacker == null:
		return 1.0
	var a_def := get_ability_data(attacker.ability)
	var mult := float(a_def.get("accuracy_mult", 1.0))
	if has_synapse_link_aura(attacker):
		mult = maxf(mult, 1.20)
	return mult


static func get_secondary_chance_multiplier(attacker: ArenaBattler) -> float:
	if attacker == null:
		return 1.0
	var a_def := get_ability_data(attacker.ability)
	return maxf(1.0, float(a_def.get("secondary_chance_mult", 1.0)))


static func get_effective_move_priority(attacker: ArenaBattler, move_data: MoveVFXData) -> int:
	if move_data == null:
		return 0
	var prio: int = move_data.priority
	if attacker == null:
		return prio
	var a_def := get_ability_data(attacker.ability)
	if move_data.category == MoveVFXData.Category.STATUS:
		prio += int(a_def.get("status_priority_bonus", 0))
	var gw_prio: int = int(a_def.get("flying_full_hp_priority", 0))
	if gw_prio > 0 and attacker.hp >= attacker.max_hp and attacker.max_hp > 0:
		var eff_t := attacker.get_effective_move_type(move_data).strip_edges().to_lower()
		if eff_t == "flying":
			prio += gw_prio
	return prio


static func has_opponent_ability(battler: ArenaBattler, ability_id: String) -> bool:
	if battler == null:
		return false
	for opp in battler.get_opposing_battlers():
		if opp != null and opp.hp > 0 and opp.state != ArenaBattler.State.FAINT and opp.has_ability(ability_id):
			return true
	return false


static func opposing_ability_blocks_berries(battler: ArenaBattler) -> bool:
	for opponent in battler.get_opposing_battlers():
		if opponent.has_ability("unnerve") or bool(get_ability_data(opponent.ability).get("blocks_opposing_berries", false)):
			return true
	return false


static func _get_active_allies(battler: ArenaBattler) -> Array[ArenaBattler]:
	var allies: Array[ArenaBattler] = []
	if not battler.is_inside_tree():
		return allies
	var group := "player_battlers" if battler.is_in_group("player_battlers") else "enemy_battlers"
	for node in battler.get_tree().get_nodes_in_group(group):
		if node is ArenaBattler and node != battler and node.hp > 0 and node.state != ArenaBattler.State.FAINT:
			allies.append(node)
	return allies


static func is_extreme_weather_active(battler: ArenaBattler, extreme_id: String) -> bool:
	if battler == null or extreme_id.is_empty():
		return false
	if battler.hp > 0 and battler.state != ArenaBattler.State.FAINT:
		if str(get_ability_data(battler.ability).get("extreme_weather", "")) == extreme_id:
			return true
	for opp in battler.get_opposing_battlers():
		if opp != null and opp.hp > 0 and opp.state != ArenaBattler.State.FAINT:
			if str(get_ability_data(opp.ability).get("extreme_weather", "")) == extreme_id:
				return true
	for ally in _get_active_allies(battler):
		if str(get_ability_data(ally.ability).get("extreme_weather", "")) == extreme_id:
			return true
	return false


static func roll_post_battle_pickup(party_list: Array, force_drop: bool = false) -> Dictionary:
	## Scans living party members for Pickup; 25% chance per Pickup member to scavenge a level-scaled item.
	if party_list.is_empty():
		return {}
	for raw_m in party_list:
		if not (raw_m is Dictionary):
			continue
		var m := raw_m as Dictionary
		if bool(m.get("is_egg", false)) or int(m.get("hp", 0)) <= 0:
			continue
		var mab := normalize_id(str(m.get("ability", "")))
		if mab != "pickup":
			continue
		if not force_drop and randf() > 0.25:
			continue
		var lv: int = int(m.get("level", 1))
		var item_id := "potion"
		if lv >= 60:
			item_id = ["rare_candy", "hyper_potion", "amber_sitrus_berry", "ultra_ball"][randi() % 4]
		elif lv >= 35:
			item_id = ["hyper_potion", "super_potion", "amber_sitrus_berry", "great_ball"][randi() % 4]
		elif lv >= 18:
			item_id = ["super_potion", "oran_sap_berry", "great_ball", "potion"][randi() % 4]
		else:
			item_id = ["potion", "oran_sap_berry", "poke_ball"][randi() % 3]
		return {
			"ok": true,
			"item_id": item_id,
			"finder": str(m.get("display_name", m.get("species_id", "Companion"))),
		}
	return {}


static func is_flinch_immune(battler: ArenaBattler, attacker: ArenaBattler = null, move_data: MoveVFXData = null) -> bool:
	if battler == null:
		return false
	if has_synapse_link_aura(battler):
		return true
	if move_ignores_defender_ability(attacker, move_data, battler):
		return false
	var b_def := get_ability_data(battler.ability)
	return bool(b_def.get("flinch_immune", false))


static func is_confusion_immune(battler: ArenaBattler, attacker: ArenaBattler = null, move_data: MoveVFXData = null) -> bool:
	if battler == null:
		return false
	if has_synapse_link_aura(battler):
		return true
	if move_ignores_defender_ability(attacker, move_data, battler):
		return false
	var b_def := get_ability_data(battler.ability)
	return bool(b_def.get("confusion_immune", false))


static func should_ignore_accuracy(attacker: ArenaBattler, defender: ArenaBattler) -> bool:
	var a_def := get_ability_data(attacker.ability) if attacker != null else {}
	var d_def := get_ability_data(defender.ability) if defender != null else {}
	var suppressed := move_ignores_defender_ability(attacker, null, defender)
	return bool(a_def.get("always_hit", false)) or (not suppressed and bool(d_def.get("always_hit", false)))


static func try_apply_protean(attacker: ArenaBattler, move_data: MoveVFXData) -> bool:
	if attacker == null or move_data == null or attacker._protean_used_this_switch:
		return false
	var a_def := get_ability_data(attacker.ability)
	if not bool(a_def.get("shift_on_cast", false)):
		return false
	var move_type := (attacker.get_effective_move_type(move_data) if attacker != null else move_data.element_type).strip_edges()
	if move_type.is_empty():
		return false
	attacker._protean_used_this_switch = true
	if attacker.types.size() == 1 and attacker.has_type(move_type):
		return false
	attacker._pre_protean_types.assign(attacker.types)
	attacker._protean_form_id = attacker.current_form_id
	attacker._protean_move_type = move_type
	attacker.types = [move_type]
	attacker._emit_callout("%s (%s)" % [str(a_def.get("callout", "TYPE SHIFT!")), move_type.to_upper()], Color(0.52, 0.94, 1.0), Vector2(0, -16))
	emit_ability_proc(attacker, attacker.ability, move_type.to_upper())
	return true


static func on_before_hit(
	attacker: ArenaBattler,
	defender: ArenaBattler,
	move_data: MoveVFXData,
	hit_ctx: Dictionary = {}
) -> Dictionary:
	var result: Dictionary = {
		"cancelled": false,
		"reflected": false,
		"reason": "",
		"power_mult": 1.0,
		"damage_mult": 1.0,
		"atk_mult": 1.0,
		"stab_override": -1.0,
		"grant_extra_stab": false,
		"strip_secondaries": false,
		"ignore_accuracy": false,
		"ignore_attacker_stages": false,
		"ignore_defender_stages": false,
		"bypass_screens": false,
	}
	if move_data == null:
		return result

	var a_def := get_ability_data(attacker.ability) if attacker != null else {}
	var d_def := get_ability_data(defender.ability) if defender != null else {}
	var suppressed := move_ignores_defender_ability(attacker, move_data, defender)
	var preview_only := bool(hit_ctx.get("preview_only", false))
	var eff_move_type := (attacker.get_effective_move_type(move_data) if attacker != null else move_data.element_type).strip_edges()
	var elem_lower := eff_move_type.to_lower()

	if not preview_only and not bool(hit_ctx.get("is_reflected", false)):
		try_apply_protean(attacker, move_data)

	# 2. No Guard (either side): telegraphs auto-track & bypass accuracy checks
	if bool(a_def.get("always_hit", false)) or (not suppressed and bool(d_def.get("always_hit", false))):
		result["ignore_accuracy"] = true

	# 3. Infiltrator: bypasses screens & Substitute
	if bool(a_def.get("bypasses_sub_and_screens", false)):
		result["bypass_screens"] = true

	# 3b. Gen 7-9 Prankster vs Dark-type Immunity: opposing moves boosted in priority by Prankster fail against Dark types!
	if (
		attacker != null
		and defender != null
		and defender != attacker
		and not bool(hit_ctx.get("is_reflected", false))
		and move_data.category == MoveVFXData.Category.STATUS
		and int(a_def.get("status_priority_bonus", 0)) > 0
		and defender.has_type("dark")
	):
		var targets_dark_opp := (
			move_data.inflicts_status != ArenaBattler.StatusCondition.NONE
			or not move_data.status_effect.strip_edges().is_empty()
			or not move_data.target_stat_changes.is_empty()
			or not move_data.timed_target_debuff.is_empty()
			or move_data.traps_target
			or move_data.applies_taunt
			or move_data.applies_encore_duration > 0.0
			or move_data.forces_target_switch
		)
		if targets_dark_opp:
			if not preview_only:
				defender._emit_callout("DARK IMMUNE!", Color("#8C68B8"), Vector2(0, -14))
			result["cancelled"] = true
			result["reason"] = "prankster_dark"
			return result

	# 4. Magic Bounce: reflect enemy hazards, Taunt, Encore, and Status moves back at caster
	if (
		not preview_only
		and defender != null
		and defender != attacker
		and not suppressed
		and not bool(hit_ctx.get("is_reflected", false))
		and bool(d_def.get("reflects_status_and_hazards", false))
		and is_magic_bounce_reflectable(move_data)
	):
		defender._emit_callout("MAGIC BOUNCE!", Color(0.95, 0.56, 1.0), Vector2(0, -16))
		emit_ability_proc(defender, defender.ability, "REFLECTED")
		result["cancelled"] = true
		result["reflected"] = true
		result["reason"] = "magic_bounce"
		return result

	# 4b. Powder / Spore Immunities (Overcoat & Gen 6+ Grass-type immunity — applies to STATUS powder moves too!)
	if defender != null and defender != attacker and POWDER_MOVES.has(move_data.move_id.strip_edges().to_lower()):
		if not suppressed and bool(d_def.get("powder_immune", false)):
			if not preview_only:
				defender._emit_callout("OVERCOAT!", d_def.get("color", Color("#A8B8C8")) as Color, Vector2(0, -14))
				emit_ability_proc(defender, defender.ability, "POWDER BLOCKED")
			result["cancelled"] = true
			result["reason"] = "overcoat"
			return result
		if defender.has_type("grass"):
			if not preview_only:
				defender._emit_callout("GRASS IMMUNE!", Color("#68D870"), Vector2(0, -14))
			result["cancelled"] = true
			result["reason"] = "grass_powder"
			return result

	# 4c. Authentic Status-Move Type Absorptions (Flash Fire vs Will-O-Wisp, Lightning Rod / Volt Absorb vs Thunder Wave, Water Absorb / Storm Drain, Sap Sipper, Earth Eater!)
	if defender != null and defender != attacker and not suppressed and move_data.category == MoveVFXData.Category.STATUS:
		var def_ab_norm := normalize_id(defender.ability)
		var imm_t_st := str(d_def.get("immune_type", ""))
		var targets_opp_st := (move_data.inflicts_status != ArenaBattler.StatusCondition.NONE) \
			or (not move_data.status_effect.strip_edges().is_empty()) \
			or (not move_data.target_stat_changes.is_empty()) \
			or (not move_data.timed_target_debuff.is_empty()) \
			or move_data.traps_target or move_data.applies_taunt or (move_data.applies_encore_duration > 0.0)
		var is_absorb_ab := (str(d_def.get("category", "")) == "absorb") or (def_ab_norm in ["flash_fire", "lightning_rod", "volt_absorb", "water_absorb", "storm_drain", "sap_sipper", "earth_eater"])
		if targets_opp_st and not imm_t_st.is_empty() and imm_t_st == elem_lower and is_absorb_ab:
			if not preview_only:
				var st_callout := str(d_def.get("callout", "IMMUNE!"))
				var did_st_absorb := false
				var st_heal_r: float = float(d_def.get("heal_ratio", 0.0))
				if st_heal_r > 0.0 and defender.hp < defender.max_hp:
					var st_heal_amt := maxi(1, int(round(float(defender.max_hp) * st_heal_r)))
					defender.hp = mini(defender.max_hp, defender.hp + st_heal_amt)
					defender._sync_hp_to_party()
					defender.hp_changed.emit(defender.hp, defender.max_hp)
					defender._emit_callout("%s +%d" % [st_callout, st_heal_amt], Color(0.45, 0.96, 0.64), Vector2(0, -14))
					did_st_absorb = true
				if not str(d_def.get("boost_stat", "")).is_empty():
					defender.modify_stat_stage(str(d_def["boost_stat"]), int(d_def.get("boost_delta", 1)), true)
					if not did_st_absorb:
						defender._emit_callout(st_callout, Color(1.0, 0.88, 0.34), Vector2(0, -14))
					did_st_absorb = true
				elif str(d_def.get("boost_type", "")) == elem_lower:
					defender._flash_fire_boosted = true
					defender._emit_callout(st_callout, Color(1.0, 0.48, 0.18), Vector2(0, -14))
					did_st_absorb = true
				if not did_st_absorb:
					defender._emit_callout(st_callout, Color(0.75, 0.88, 1.0), Vector2(0, -14))
				emit_ability_proc(defender, defender.ability, st_callout)
			result["cancelled"] = true
			result["reason"] = def_ab_norm
			return result

	# 5. Defender Immunities & Type Absorptions (offensive moves only)
	if defender != null and defender != attacker and not suppressed and move_data.category != MoveVFXData.Category.STATUS:
		var imm_type := str(d_def.get("immune_type", ""))
		var grounded_bypass := (imm_type == "ground" and bool(d_def.get("ungrounded", false)) and (move_data.move_id == "thousand_arrows" or defender._grounded_by_move))
		if not imm_type.is_empty() and imm_type == elem_lower and not grounded_bypass:
			if not preview_only:
				var callout_lbl := str(d_def.get("callout", "IMMUNE!"))
				# Healing absorption (Water Absorb / Volt Absorb / Earth Eater / Lightning Rod)
				var did_absorb_effect := false
				var heal_r: float = float(d_def.get("heal_ratio", 0.0))
				if heal_r > 0.0 and defender.hp < defender.max_hp:
					var heal_amt := maxi(1, int(round(float(defender.max_hp) * heal_r)))
					defender.hp = mini(defender.max_hp, defender.hp + heal_amt)
					defender._sync_hp_to_party()
					defender.hp_changed.emit(defender.hp, defender.max_hp)
					defender._emit_callout("%s +%d" % [callout_lbl, heal_amt], Color(0.45, 0.96, 0.64), Vector2(0, -14))
					did_absorb_effect = true
				# Stat-boosting absorption (Lightning Rod / Storm Drain / Sap Sipper)
				if not str(d_def.get("boost_stat", "")).is_empty():
					defender.modify_stat_stage(str(d_def["boost_stat"]), int(d_def.get("boost_delta", 1)), true)
					if not did_absorb_effect:
						defender._emit_callout(callout_lbl, Color(1.0, 0.88, 0.34), Vector2(0, -14))
					did_absorb_effect = true
				# Flash Fire boost
				if str(d_def.get("boost_type", "")) == elem_lower:
					defender._flash_fire_boosted = true
					defender._emit_callout(callout_lbl, Color(1.0, 0.48, 0.18), Vector2(0, -14))
					did_absorb_effect = true
				if not did_absorb_effect:
					defender._emit_callout(callout_lbl, Color(0.75, 0.88, 1.0), Vector2(0, -14))
				emit_ability_proc(defender, defender.ability, callout_lbl)

			result["cancelled"] = true
			result["reason"] = normalize_id(defender.ability)
			return result

		# Disguise: blocks first damaging hit per battle (never broken by 0x type-immune attacks or hits behind a Substitute!)
		if not preview_only and bool(d_def.get("blocks_first_hit", false)) and not defender._disguise_broken and (not defender.has_substitute() or defender.does_move_bypass_substitute(move_data, attacker)) and float(hit_ctx.get("effectiveness", 1.0)) > 0.0:
			defender._disguise_broken = true
			defender._emit_callout("DISGUISE BUSTED!", Color(0.84, 0.64, 1.0), Vector2(0, -16))
			emit_ability_proc(defender, defender.ability, "GUARDED")
			defender._flash_tint(Color(1.3, 1.1, 1.4, 1.0))
			result["cancelled"] = true
			result["reason"] = "disguise"
			return result

	# 5b. Extreme Primal Weather Immunities (Field-wide weather rules — NEVER suppressed by Mold Breaker!)
	if defender != null and defender != attacker and move_data.category != MoveVFXData.Category.STATUS:
		var ext_w := str(d_def.get("extreme_weather", ""))
		var dl_active := ext_w == "desolate_land" or is_extreme_weather_active(defender, "desolate_land")
		var ps_active := ext_w == "primordial_sea" or is_extreme_weather_active(defender, "primordial_sea")
		if (dl_active and elem_lower == "water") or (ps_active and elem_lower == "fire"):
			if not preview_only:
				var w_msg := "WATER EVAPORATED!" if dl_active else "FIRE FIZZLED OUT!"
				var w_ab := "desolate_land" if dl_active else "primordial_sea"
				var w_col: Color = get_ability_data(w_ab).get("color", Color("#F4A236")) as Color
				defender._emit_callout(w_msg, w_col, Vector2(0, -14))
				emit_ability_proc(defender, w_ab, w_msg)
			result["cancelled"] = true
			result["reason"] = "desolate_land" if dl_active else "primordial_sea"
			return result

	# 6. Offensive Multipliers (Attacker)
	if attacker != null and move_data.category != MoveVFXData.Category.STATUS:
		if move_data.category == MoveVFXData.Category.PHYSICAL and float(a_def.get("phys_atk_mult", 1.0)) > 1.0:
			result["atk_mult"] = float(result["atk_mult"]) * float(a_def["phys_atk_mult"])

		var bonus := 1.0
		if elem_lower in a_def.get("kin_types", []):
			bonus = 1.15
		if attacker.hp * 2 <= attacker.max_hp and move_data.category == MoveVFXData.Category.PHYSICAL:
			bonus *= float(a_def.get("wounded_force", 1.0))
		if attacker.hp * 2 < attacker.max_hp and elem_lower in ["ice", "fire"]:
			bonus *= float(a_def.get("ember_reserve", 1.0))
		if defender != null:
			if defender.hp == defender.max_hp and move_data.category == MoveVFXData.Category.SPECIAL:
				bonus *= float(a_def.get("first_signal", 1.0))
			if int(defender.stat_stages.get("spd", 0)) < 0:
				bonus *= float(a_def.get("lag_force", 1.0))
		if bonus > 1.0:
			result["damage_mult"] = float(result["damage_mult"]) * bonus
			if not preview_only:
				emit_ability_proc(attacker, attacker.ability, str(a_def.callout))

		# Swarm Schooling (Ripper Swarm): +35% damage while cohesive above 25% HP
		var sch_thr: float = float(a_def.get("schooling_hp_threshold", 0.0))
		if sch_thr > 0.0 and attacker.max_hp > 0 and (float(attacker.hp) / float(attacker.max_hp)) > sch_thr:
			result["damage_mult"] = float(result["damage_mult"]) * float(a_def.get("schooling_atk_mult", 1.35))

		# Synapse Link accuracy multiplier propagated via hit context
		result["accuracy_mult"] = get_accuracy_multiplier(attacker)

		var tech_cap: int = int(a_def.get("low_bp_threshold", 0))
		if tech_cap > 0 and move_data.power > 0 and move_data.power <= tech_cap:
			result["power_mult"] = float(result["power_mult"]) * float(a_def.get("low_bp_mult", 1.5))

		if float(a_def.get("stab_mult", 0.0)) > 0.0:
			result["stab_override"] = float(a_def["stab_mult"])

		# Tao Equilibrium (Original Dragon): grants STAB on Fire/Electric moves & +15% to Glaciate/Blue Flare/Bolt Strike
		var extra_stabs: Variant = a_def.get("extra_stab_types", [])
		if extra_stabs is Array and (extra_stabs as Array).has(elem_lower):
			result["grant_extra_stab"] = true
			if not preview_only:
				emit_ability_proc(attacker, attacker.ability, "%s STAB" % elem_lower.to_upper())
		var boosted_mvs: Variant = a_def.get("boosted_moves", [])
		if boosted_mvs is Array and (boosted_mvs as Array).has(move_data.move_id.strip_edges().to_lower()):
			result["damage_mult"] = float(result["damage_mult"]) * float(a_def.get("boosted_moves_mult", 1.15))
			if not preview_only:
				emit_ability_proc(attacker, attacker.ability, "+15% TAO POWER")

		if strips_move_secondaries(attacker, move_data):
			result["power_mult"] = float(result["power_mult"]) * float(a_def.get("secondary_power_mult", 1.3))
			result["strip_secondaries"] = true

		if move_data.is_contact and float(a_def.get("contact_mult", 1.0)) > 1.0:
			result["damage_mult"] = float(result["damage_mult"]) * float(a_def["contact_mult"])

		# Sharpness (+30% slicing/claw moves), Strong Jaw (+35% biting/jaw), Iron Fist (+20% punching), Reckless (+20% recoil)
		var mv_id_low := move_data.move_id.strip_edges().to_lower()
		if float(a_def.get("slicing_mult", 1.0)) > 1.0 and (move_data.is_slicing or SLICING_MOVES.has(mv_id_low)):
			result["power_mult"] = float(result["power_mult"]) * float(a_def["slicing_mult"])
		if float(a_def.get("biting_mult", 1.0)) > 1.0 and BITING_MOVES.has(mv_id_low):
			result["power_mult"] = float(result["power_mult"]) * float(a_def["biting_mult"])
		if float(a_def.get("punching_mult", 1.0)) > 1.0 and PUNCHING_MOVES.has(mv_id_low):
			result["power_mult"] = float(result["power_mult"]) * float(a_def["punching_mult"])
		if float(a_def.get("recoil_move_mult", 1.0)) > 1.0 and move_data.recoil_percent > 0.0:
			result["power_mult"] = float(result["power_mult"]) * float(a_def["recoil_move_mult"])
		if float(a_def.get("pulse_mult", 1.0)) > 1.0 and PULSE_AURA_MOVES.has(mv_id_low):
			result["power_mult"] = float(result["power_mult"]) * float(a_def["pulse_mult"])
			if not preview_only:
				emit_ability_proc(attacker, "mega_launcher", "+50% PULSE")
		if move_data.category == MoveVFXData.Category.SPECIAL and float(a_def.get("sun_sp_atk_mult", 1.0)) > 1.0 and is_harsh_sun_or_volcanic_heat(attacker):
			result["atk_mult"] = float(result["atk_mult"]) * float(a_def["sun_sp_atk_mult"])
			if not preview_only:
				emit_ability_proc(attacker, "solar_power", "+50% SPA")

		# Guts: 1.5x Physical Attack when afflicted with a status condition
		if move_data.category == MoveVFXData.Category.PHYSICAL and float(a_def.get("status_phys_atk_mult", 1.0)) > 1.0 and attacker.status != ArenaBattler.StatusCondition.NONE:
			result["atk_mult"] = float(result["atk_mult"]) * float(a_def["status_phys_atk_mult"])
			if not preview_only:
				emit_ability_proc(attacker, attacker.ability, "+50% ATK")

		# Aerilate / Pixilate: +20% power on Normal-type moves converted to Flying/Fairy
		if not str(a_def.get("normal_convert_type", "")).is_empty() and move_data.element_type.strip_edges().to_lower() == "normal":
			result["power_mult"] = float(result["power_mult"]) * float(a_def.get("normal_convert_mult", 1.20))

		# Sand Force: +30% Rock/Ground/Steel power during Sandstorm
		var sf_mult: float = float(a_def.get("sand_power_mult", 1.0))
		if sf_mult > 1.0 and elem_lower in ["rock", "ground", "steel"]:
			var gs_sf := _get_game_state()
			if gs_sf != null and int(gs_sf.get("active_weather")) == GameState.Weather.SANDSTORM:
				result["power_mult"] = float(result["power_mult"]) * sf_mult

		# Cycad Bloom (Florabreon): +20% Grass power in Harsh Sunlight or Grassy Terrain
		var cb_mult: float = float(a_def.get("grass_bloom_mult", 1.0))
		if cb_mult > 1.0 and elem_lower == "grass":
			var gs_cb := _get_game_state()
			if gs_cb != null and (int(gs_cb.get("active_weather")) == GameState.Weather.SUN or int(gs_cb.get("active_terrain")) == GameState.Terrain.GRASSY):
				result["power_mult"] = float(result["power_mult"]) * cb_mult

		# RKS System (Silvally): +20% power on Multi-Attack or matching held Memory/Plate type
		var rks_m: float = float(a_def.get("rks_boost_mult", 1.0))
		if rks_m > 1.0 and (mv_id_low == "multi_attack" or (not attacker.get_held_item_id().is_empty() and attacker.has_type(elem_lower))):
			result["power_mult"] = float(result["power_mult"]) * rks_m

		# Rivalry: +15% damage against targets sharing a type
		var riv_m: float = float(a_def.get("same_type_mult", 1.0))
		if riv_m > 1.0 and defender != null:
			for at in attacker.types:
				if defender.has_type(str(at)):
					result["damage_mult"] = float(result["damage_mult"]) * riv_m
					break

		# Flash Fire stored Fire boost (+25% power on absorb)
		if attacker._flash_fire_boosted and elem_lower == "fire":
			result["damage_mult"] = float(result["damage_mult"]) * float(a_def.get("boost_mult", 1.25))

		# Neuroforce & Impact Horizon (+25% Super-Effective hits) & Magician (+10% flat pressure)
		var se_mult: float = float(a_def.get("se_dmg_mult", 1.0))
		if se_mult > 1.0 and float(hit_ctx.get("effectiveness", 1.0)) >= 1.9:
			result["damage_mult"] = float(result["damage_mult"]) * se_mult
			if not preview_only and attacker.has_ability("impact_horizon"):
				emit_ability_proc(attacker, "impact_horizon", "+25% SE PIERCE")
		var flat_mult: float = float(a_def.get("dmg_mult", 1.0))
		if flat_mult > 1.0:
			result["damage_mult"] = float(result["damage_mult"]) * flat_mult

		# Thermal Updraft: +20% Flying/Dragon strike damage while riding a dodge updraft!
		if attacker.has_ability("thermal_updraft") and attacker._thermal_updraft_timer > 0.0 and (elem_lower == "flying" or elem_lower == "dragon"):
			result["damage_mult"] = float(result["damage_mult"]) * float(a_def.get("dodge_updraft_mult", 1.20))
			if not preview_only:
				emit_ability_proc(attacker, "thermal_updraft", "+20% UPDRAFT")

		# Ash Squall Hunter (8.0s ICD): +30% Electric/Dark ambush strike when ready or dodge-armed!
		if attacker.has_ability("ash_squall_hunter") and (attacker._ash_squall_empowered or (attacker._ash_squall_cd_timer <= 0.0 and (elem_lower == "electric" or elem_lower == "dark"))):
			result["damage_mult"] = float(result["damage_mult"]) * float(a_def.get("ambush_dmg_mult", 1.30))
			result["ash_squall_proc"] = true

		# Boiling Pitch: +15% Poison/Ground damage against slowed or poisoned targets!
		if attacker.has_ability("boiling_pitch") and defender != null and (elem_lower == "poison" or elem_lower == "ground"):
			var is_imp := (defender.status == ArenaBattler.StatusCondition.POISON or defender.status == ArenaBattler.StatusCondition.BADLY_POISONED or int(defender.stat_stages.get("spd", 0)) < 0)
			if is_imp:
				result["damage_mult"] = float(result["damage_mult"]) * float(a_def.get("impaired_target_mult", 1.15))
				if not preview_only:
					emit_ability_proc(attacker, "boiling_pitch", "+15% TAR")

		# Ossuary Echo: +20% Ghost/Ground damage vs weakened targets (<= 50% HP)!
		if attacker.has_ability("ossuary_echo") and defender != null and (elem_lower == "ghost" or elem_lower == "ground") and defender.hp <= int(floor(float(defender.max_hp) * 0.50)):
			result["damage_mult"] = float(result["damage_mult"]) * float(a_def.get("weakened_dmg_mult", 1.20))
			if not preview_only:
				emit_ability_proc(attacker, "ossuary_echo", "+20% ECHO")

		# Starter Pinch abilities (Blaze / Torrent / Overgrow at <= 33% HP)
		var pinch_t := str(a_def.get("pinch_type", ""))
		if not pinch_t.is_empty() and pinch_t == elem_lower and attacker.hp <= int(floor(float(attacker.max_hp) / 3.0)):
			result["damage_mult"] = float(result["damage_mult"]) * float(a_def.get("pinch_mult", 1.5))
			if bool(hit_ctx.get("apply_visuals", false)):
				emit_ability_proc(attacker, attacker.ability, "+50% POWER")

		# Paleo-Tech Signature: Tectonic Momentum (+25% next melee strike after 2.0s continuous motion)
		if move_data.is_contact and attacker._tectonic_empowered and attacker.has_ability("tectonic_momentum"):
			result["damage_mult"] = float(result["damage_mult"]) * float(a_def.get("melee_mult", 1.25))

		if bool(a_def.get("ignores_enemy_stages", false)):
			result["ignore_defender_stages"] = true

	# 7. Defensive Multipliers (Defender)
	if defender != null and not suppressed and move_data.category != MoveVFXData.Category.STATUS:
		if bool(d_def.get("ignores_enemy_stages", false)):
			result["ignore_attacker_stages"] = true

		if move_data.is_contact and d_def.has("shell_contact"):
			result["damage_mult"] = float(result["damage_mult"]) * float(d_def.shell_contact)
		if elem_lower in d_def.get("resists_types", []) and not defender.has_ability("thick_fat"):
			result["damage_mult"] = float(result["damage_mult"]) * float(d_def.resist_mult)
			if not preview_only:
				emit_ability_proc(defender, defender.ability, str(d_def.callout))

		# Multiscale / Amber Aegis: -50% damage at full HP
		var full_mult: float = float(d_def.get("full_hp_dmg_mult", 1.0))
		if full_mult < 1.0 and defender.hp >= defender.max_hp:
			result["damage_mult"] = float(result["damage_mult"]) * full_mult
			if bool(hit_ctx.get("apply_visuals", false)):
				defender._emit_callout(str(d_def.get("callout", "MULTISCALE!")), d_def.get("color", Color(0.54, 0.88, 1.0)) as Color, Vector2(0, -14))
				emit_ability_proc(defender, defender.ability, "-%d%% DMG" % roundi(100 * (1.0 - full_mult)))

		# Paleo-Tech Signature: Amber Carapace (-35% first incoming hit after switch-in)
		if defender._amber_carapace_ready and defender.has_ability("amber_carapace"):
			result["damage_mult"] = float(result["damage_mult"]) * float(d_def.get("first_hit_mult", 0.65))
			if bool(hit_ctx.get("apply_visuals", false)):
				defender._emit_callout("AMBER CARAPACE (-35%)!", Color(1.0, 0.72, 0.22), Vector2(0, -16))
				defender._flash_tint(Color(1.4, 1.05, 0.55, 1.0))
				emit_ability_proc(defender, "amber_carapace", "-35% DMG")

		# Apex Carapace (Kretaclaw): -35% first incoming hit after switch-in + +1 Atk counter-surge!
		if defender._apex_carapace_ready and defender.has_ability("apex_carapace"):
			result["damage_mult"] = float(result["damage_mult"]) * float(d_def.get("first_hit_mult", 0.65))
			if bool(hit_ctx.get("apply_visuals", false)):
				defender._emit_callout("APEX CARAPACE (-35%)!", Color("#D4A04C"), Vector2(0, -16))
				defender._flash_tint(Color(1.4, 1.15, 0.62, 1.0))
				emit_ability_proc(defender, "apex_carapace", "-35% · ATK +1")

		# Super-Effective Mitigation Procs (Magma Mantle, Carved Bastion, Heart of the Accord)
		var def_se_m: float = float(d_def.get("super_effective_dmg_mult", 1.0))
		if def_se_m > 0.0 and def_se_m < 1.0 and float(hit_ctx.get("effectiveness", 1.0)) > 1.0:
			var def_key := normalize_id(defender.ability)
			if not preview_only and def_key in ["magma_mantle", "carved_bastion", "heart_of_the_accord", "abyssal_chill"]:
				emit_ability_proc(defender, def_key, "-%d%% SE" % int(round((1.0 - def_se_m) * 100.0)))

		# Magma Mantle also softens incoming Water attacks by 25% via superheated armor
		if defender.has_ability("magma_mantle") and elem_lower == "water":
			result["damage_mult"] = float(result["damage_mult"]) * 0.75
			if not preview_only:
				emit_ability_proc(defender, "magma_mantle", "STEAM GUARD")

		# Thick Fat: halves incoming Fire & Ice move damage
		if defender.has_ability("thick_fat") and (elem_lower == "fire" or elem_lower == "ice"):
			result["damage_mult"] = float(result["damage_mult"]) * float(d_def.get("resist_mult", 0.5))
			if bool(hit_ctx.get("apply_visuals", false)):
				defender._emit_callout("THICK FAT (-50%)!", Color("#E8B84B"), Vector2(0, -14))
				emit_ability_proc(defender, "thick_fat", "-50%% %s" % elem_lower.to_upper())

		# Fluffy: halves incoming contact move damage, doubles incoming Fire move damage
		if defender.has_ability("fluffy"):
			if move_data.is_contact:
				result["damage_mult"] = float(result["damage_mult"]) * float(d_def.get("contact_dmg_mult", 0.5))
				if bool(hit_ctx.get("apply_visuals", false)):
					defender._emit_callout("FLUFFY (-50%)!", Color("#FFD6E8"), Vector2(0, -14))
					emit_ability_proc(defender, "fluffy", "-50% CONTACT")
			if elem_lower == "fire":
				result["damage_mult"] = float(result["damage_mult"]) * float(d_def.get("fire_dmg_mult", 2.0))
				if bool(hit_ctx.get("apply_visuals", false)):
					emit_ability_proc(defender, "fluffy", "2x FIRE")


		# Swarm Schooling (Ripper Swarm): -20% incoming damage while cohesive above 25% HP
		var d_sch_thr: float = float(d_def.get("schooling_hp_threshold", 0.0))
		var d_sch_def: float = float(d_def.get("schooling_def_mult", 1.0))
		if d_sch_thr > 0.0 and d_sch_def < 1.0 and defender.max_hp > 0 and (float(defender.hp) / float(defender.max_hp)) > d_sch_thr:
			result["damage_mult"] = float(result["damage_mult"]) * d_sch_def

		# Aura Break (Zygarde 50%): dampens incoming Dark & Fairy attacks by 25%
		var ab_m: float = float(d_def.get("aura_break_mult", 1.0))
		if ab_m < 1.0 and (elem_lower == "dark" or elem_lower == "fairy"):
			result["damage_mult"] = float(result["damage_mult"]) * ab_m
			if bool(hit_ctx.get("apply_visuals", false)):
				defender._emit_callout("AURA BREAK!", Color("#48E488"), Vector2(0, -14))
				emit_ability_proc(defender, "aura_break", "-25% AURA")

	if defender != null and move_data.category != MoveVFXData.Category.STATUS:
		for ally in _get_active_allies(defender):
			if ally != attacker and ally.has_ability("friend_guard") and not move_ignores_defender_ability(attacker, move_data, ally):
				result["damage_mult"] = float(result["damage_mult"]) * float(get_ability_data(ally.ability).get("incoming_dmg_mult", 0.75))
				if bool(hit_ctx.get("apply_visuals", false)):
					emit_ability_proc(ally, "friend_guard", "-25% ALLY DMG")

	return result


# ==============================================================================
# Hook 4: on_after_hit (Rough Skin / Iron Barbs, Tectonic Momentum & Amber Carapace)
# ==============================================================================

static func on_after_hit(
	attacker: ArenaBattler,
	defender: ArenaBattler,
	move_data: MoveVFXData,
	damage_dealt: int,
	options: Dictionary = {}
) -> void:
	if move_data == null or damage_dealt <= 0:
		return
	var skip_attacker_procs: bool = bool(options.get("skip_attacker_procs", false))
	var skip_defender_procs: bool = bool(options.get("skip_defender_procs", false))

	# Consume Tectonic Momentum charge after melee hit
	if not skip_attacker_procs and attacker != null and move_data.is_contact and attacker._tectonic_empowered:
		attacker._tectonic_empowered = false
		attacker._tectonic_move_timer = 0.0
		attacker._emit_callout("TECTONIC MOMENTUM!", Color(0.95, 0.64, 0.28), Vector2(0, -16))
		emit_ability_proc(attacker, "tectonic_momentum", "+25% MELEE")

	# Attacker Real-Time Original Legendary Procs (Ash Squall Hunter 8.0s ICD, Abyssal Chill, Geyser Resonance)
	if not skip_attacker_procs and attacker != null and defender != null and attacker != defender:
		var a_def := get_ability_data(attacker.ability)
		var elem_low := attacker.get_effective_move_type(move_data).strip_edges().to_lower()
		# Ash Squall Hunter (Fulguiraptor): 8.0s internal cooldown ambush proc!
		if attacker.has_ability("ash_squall_hunter"):
			if attacker._ash_squall_empowered:
				attacker._ash_squall_empowered = false
				if attacker._ash_squall_cd_timer <= 0.0:
					attacker._ash_squall_cd_timer = float(a_def.get("internal_cooldown", ASH_SQUALL_HUNTER_COOLDOWN))
				attacker.reduce_active_move_cooldowns(float(a_def.get("ambush_cd_shave", 1.2)), false)
				attacker._emit_callout("ASH SQUALL AMBUSH!", Color("#FFE038"), Vector2(0, -16))
				emit_ability_proc(attacker, "ash_squall_hunter", "+30% · 8s CD")
			elif attacker._ash_squall_cd_timer <= 0.0 and (elem_low == "electric" or elem_low == "dark"):
				attacker._ash_squall_cd_timer = float(a_def.get("internal_cooldown", ASH_SQUALL_HUNTER_COOLDOWN))
				attacker.reduce_active_move_cooldowns(float(a_def.get("ambush_cd_shave", 1.2)), false)
				attacker.modify_stat_stage("spd", 1, true)
				attacker._emit_callout("ASH SQUALL HUNTER!", Color("#FFE038"), Vector2(0, -16))
				emit_ability_proc(attacker, "ash_squall_hunter", "+30% · 8s CD")

		# Abyssal Chill (Glaciopleur): Ice/Water hit chills foe Speed (-1 stage, 4.0s ICD)
		if attacker.has_ability("abyssal_chill") and attacker._abyssal_chill_cd_timer <= 0.0 and (elem_low == "ice" or elem_low == "water") and defender.hp > 0:
			attacker._abyssal_chill_cd_timer = float(a_def.get("chill_cooldown", ABYSSAL_CHILL_COOLDOWN))
			if not defender.is_immune_to_stat_drop("spd"):
				defender.modify_stat_stage("spd", -1, true)
			attacker._emit_callout("ABYSSAL CHILL!", Color("#5CE4FF"), Vector2(0, -16))
			emit_ability_proc(attacker, "abyssal_chill", "FROST SPD -1")

		# Geyser Resonance (Aetherwing): Special hits shave 15% off active move cooldowns (4.0s ICD)
		if attacker.has_ability("geyser_resonance") and attacker._geyser_resonance_cd_timer <= 0.0 and move_data.category == MoveVFXData.Category.SPECIAL:
			attacker._geyser_resonance_cd_timer = float(a_def.get("resonance_cooldown", GEYSER_RESONANCE_COOLDOWN))
			if attacker.turn_based_mode:
				emit_ability_proc(attacker, "geyser_resonance", "SURE HIT / CRIT +1")
			else:
				attacker.reduce_active_move_cooldowns(float(a_def.get("special_cd_shave_ratio", 0.15)), true)
				attacker._emit_callout("GEYSER RESONANCE -15% CD!", Color("#7CE0FF"), Vector2(0, -16))
				emit_ability_proc(attacker, "geyser_resonance", "-15% MOVE CD")

		# Toxic Chain (Loyal Three): 30% chance on any damaging hit to Badly Poison target
		var tc_ch: float = float(a_def.get("toxic_chain_chance", 0.0))
		if tc_ch > 0.0 and defender.hp > 0 and defender.status == ArenaBattler.StatusCondition.NONE and randf() < tc_ch:
			if defender.try_apply_status(ArenaBattler.StatusCondition.BADLY_POISONED, attacker):
				attacker._emit_callout("TOXIC CHAIN!", Color("#B848E8"), Vector2(0, -16))
				emit_ability_proc(attacker, "toxic_chain", "BADLY POISONED")

		# Poison Puppeteer (Pecharunt): Poisoned targets suffer Sp.Def -1 & 6% phantom venom chip
		var pp_r: float = float(a_def.get("puppeteer_bonus_ratio", 0.0))
		if pp_r > 0.0 and defender.hp > 0 and (defender.status == ArenaBattler.StatusCondition.POISON or defender.status == ArenaBattler.StatusCondition.BADLY_POISONED):
			if not defender.has_ability("magic_guard"):
				var pp_chip := maxi(1, int(round(float(defender.max_hp) * pp_r)))
				defender.hp = maxi(1, defender.hp - pp_chip)
				defender._sync_hp_to_party()
				defender.hp_changed.emit(defender.hp, defender.max_hp)
			if not defender.is_immune_to_stat_drop("sp_def"):
				defender.modify_stat_stage("sp_def", -1, false)
			attacker._emit_callout("POISON PUPPETEER!", Color("#D058F2"), Vector2(0, -16))
			emit_ability_proc(attacker, "poison_puppeteer", "VENOM SHATTER")

	if skip_defender_procs:
		return

	# Defender Reactive Procs: Magma Mantle contact burn, Boiling Pitch tar slow/poison, Poison Point, Effect Spore, Cursed Body, Justified, Weak Armor, Ossuary Echo
	if attacker != null and defender != null and attacker != defender and attacker.hp > 0:
		var d_ab := get_ability_data(defender.ability)
		var hit_elem_low := attacker.get_effective_move_type(move_data).strip_edges().to_lower()
		if move_data.is_contact:
			var burn_ch: float = float(d_ab.get("contact_burn_chance", 0.0))
			if burn_ch > 0.0 and attacker.status == ArenaBattler.StatusCondition.NONE and randf() < burn_ch:
				if attacker.try_apply_status(ArenaBattler.StatusCondition.BURN, defender):
					defender._emit_callout(str(d_ab.get("callout", "MAGMA MANTLE BURN!")), d_ab.get("color", Color("#FF6424")) as Color, Vector2(0, -16))
					emit_ability_proc(defender, defender.ability, "SCORCHED")
			var poi_ch: float = float(d_ab.get("contact_poison_chance", 0.0))
			if poi_ch > 0.0 and defender.has_ability("boiling_pitch"):
				if attacker.hp > 0 and not attacker.is_immune_to_stat_drop("spd"):
					var bp_drop := attacker.modify_stat_stage("spd", int(d_ab.get("contact_slow_delta", -1)), true)
					if bp_drop < 0 and attacker != defender:
						if attacker.has_ability("defiant"):
							attacker.modify_stat_stage("atk", 2, true)
						elif attacker.has_ability("competitive"):
							attacker.modify_stat_stage("sp_atk", 2, true)
				if attacker.hp > 0 and attacker.status == ArenaBattler.StatusCondition.NONE and randf() < poi_ch:
					attacker.try_apply_status(ArenaBattler.StatusCondition.POISON, defender)
				defender._emit_callout("BOILING PITCH!", Color("#A852E0"), Vector2(0, -16))
				emit_ability_proc(defender, "boiling_pitch", "TAR SPD -1")
			elif poi_ch > 0.0 and attacker.hp > 0 and attacker.status == ArenaBattler.StatusCondition.NONE and randf() < poi_ch:
				if attacker.try_apply_status(ArenaBattler.StatusCondition.POISON, defender):
					defender._emit_callout(str(d_ab.get("callout", "POISON POINT!")), d_ab.get("color", Color("#B65CF0")) as Color, Vector2(0, -16))
					emit_ability_proc(defender, defender.ability, "POISONED")
			var spore_ch: float = float(d_ab.get("contact_spore_chance", 0.0))
			if spore_ch > 0.0 and attacker.hp > 0 and attacker.status == ArenaBattler.StatusCondition.NONE and not attacker.has_ability("overcoat") and not attacker.has_type("grass") and randf() < spore_ch:
				var choices := [ArenaBattler.StatusCondition.POISON, ArenaBattler.StatusCondition.PARALYSIS, ArenaBattler.StatusCondition.SLEEP]
				var picked_st: int = int(choices[randi() % choices.size()])
				if attacker.try_apply_status(picked_st, defender):
					defender._emit_callout("EFFECT SPORE!", Color("#8CE064"), Vector2(0, -16))
					emit_ability_proc(defender, "effect_spore", "SPORE PROC")
			var charm_ch: float = float(d_ab.get("contact_charm_chance", 0.0))
			if charm_ch > 0.0 and defender.has_ability("cute_charm") and attacker.hp > 0 and randf() < charm_ch:
				if not attacker.is_immune_to_stat_drop("atk"):
					var cc_drop := attacker.modify_stat_stage("atk", -1, true)
					if cc_drop < 0 and attacker != defender:
						if attacker.has_ability("defiant"):
							attacker.modify_stat_stage("atk", 2, true)
						elif attacker.has_ability("competitive"):
							attacker.modify_stat_stage("sp_atk", 2, true)
				defender._emit_callout("CUTE CHARM!", Color("#FF8EC6"), Vector2(0, -16))
				emit_ability_proc(defender, "cute_charm", "ATK -1")
		# Justified: taking a Dark-type hit raises Attack +1
		var dark_atk: int = int(d_ab.get("dark_hit_atk_delta", 0))
		if dark_atk > 0 and defender.hp > 0 and hit_elem_low == "dark":
			defender.modify_stat_stage("atk", dark_atk, true)
			defender._emit_callout("JUSTIFIED ATK +%d!" % dark_atk, Color("#64C8FF"), Vector2(0, -16))
			emit_ability_proc(defender, "justified", "ATK +%d" % dark_atk)
		# Weak Armor: taking a Physical hit drops Def -1 and boosts Speed +2
		var wa_spd: int = int(d_ab.get("phys_hit_spd_delta", 0))
		if wa_spd > 0 and defender.hp > 0 and move_data.category == MoveVFXData.Category.PHYSICAL:
			defender.modify_stat_stage("def", int(d_ab.get("phys_hit_def_delta", -1)), true)
			defender.modify_stat_stage("spd", wa_spd, true)
			defender._emit_callout("WEAK ARMOR!", Color("#9EC8E4"), Vector2(0, -16))
			emit_ability_proc(defender, "weak_armor", "DEF -1 · SPD +2")
		# Cursed Body: 30% chance on taking a hit to add +2.5s cooldown lock (Real-Time) or 3-turn Disable (Classic!); never disables Struggle!
		var cb_ch: float = float(d_ab.get("disable_chance", 0.0))
		if cb_ch > 0.0 and randf() < cb_ch and not move_data.move_id.is_empty() and move_data.move_id != "struggle":
			if attacker.turn_based_mode:
				if attacker._cursed_body_disabled_turns <= 0:
					attacker._cursed_body_disabled_move = move_data.move_id
					attacker._cursed_body_disabled_turns = 3
					defender._emit_callout("CURSED BODY!", Color("#9A5CE6"), Vector2(0, -16))
					emit_ability_proc(defender, "cursed_body", "DISABLED 3T")
			else:
				var pen_sec := float(d_ab.get("disable_cd_penalty", 2.5))
				var cur_cd := float(attacker._move_cooldowns.get(move_data.move_id, 0.0))
				attacker._move_cooldowns[move_data.move_id] = cur_cd + pen_sec
				defender._emit_callout("CURSED BODY!", Color("#9A5CE6"), Vector2(0, -16))
				emit_ability_proc(defender, "cursed_body", "+2.5s DISABLE")
		# Pickup (in-battle 1x scavenge): if opponent consumed a berry and Pickup bearer has no item & HP < 75%, scavenge 15% heal!
		if defender.has_ability("pickup") and not defender._pickup_used_this_battle and defender.hp > 0 and defender.get_held_item_id().is_empty():
			if not attacker._last_consumed_item_id.is_empty() and float(defender.hp) / float(maxi(1, defender.max_hp)) < 0.75:
				defender._pickup_used_this_battle = true
				var p_heal := maxi(1, int(round(float(defender.max_hp) * 0.15)))
				defender.hp = mini(defender.max_hp, defender.hp + p_heal)
				defender._sync_hp_to_party()
				defender.hp_changed.emit(defender.hp, defender.max_hp)
				defender._emit_callout("PICKUP +%d!" % p_heal, Color("#F4D06F"), Vector2(0, -16))
				emit_ability_proc(defender, "pickup", "SCAVENGED +%d" % p_heal)
		if defender.has_ability("ossuary_echo") and defender._ossuary_echo_cd_timer <= 0.0 and defender.hp > 0:
			defender._ossuary_echo_cd_timer = float(d_ab.get("echo_cooldown", OSSUARY_ECHO_COOLDOWN))
			var echo_dmg := maxi(1, int(round(float(damage_dealt) * float(d_ab.get("echo_reflect_ratio", 0.10)))))
			if not attacker.has_ability("magic_guard"):
				attacker.hp = maxi(1, attacker.hp - echo_dmg)
				attacker._sync_hp_to_party()
				attacker.hp_changed.emit(attacker.hp, attacker.max_hp)
			if not attacker.is_immune_to_stat_drop("sp_def"):
				attacker.modify_stat_stage("sp_def", -1, false)
			defender._emit_callout("OSSUARY ECHO -%d!" % echo_dmg, Color("#C86EFF"), Vector2(0, -16))
			emit_ability_proc(defender, "ossuary_echo", "ECHO -%d" % echo_dmg)

	# Amber Conduit: Guarded / Shielded / Screened hits reflect 25% Electric shock!
	var defender_shielded := defender != null and (defender.pb_guard_active or defender.is_protected() or defender.has_active_defensive_screen())
	if attacker != null and defender != null and attacker != defender and defender_shielded and attacker.hp > 0:
		var d_guard_def := get_ability_data(defender.ability)
		var ref_ratio: float = float(d_guard_def.get("guard_reflect_ratio", 0.0))
		if ref_ratio > 0.0 and not attacker.has_type("ground") and not attacker.has_ability("magic_guard"):
			var shock_dmg := maxi(1, int(round(float(damage_dealt) * ref_ratio)))
			attacker.hp = maxi(0, attacker.hp - shock_dmg)
			attacker._sync_hp_to_party()
			attacker.hp_changed.emit(attacker.hp, attacker.max_hp)
			defender._emit_callout("%s -%d" % [str(d_guard_def.get("callout", "AMBER CONDUIT!")), shock_dmg], Color(1.0, 0.82, 0.28), Vector2(0, -16))
			emit_ability_proc(defender, defender.ability, "-%d SHOCK" % shock_dmg)
			if attacker.hp <= 0:
				attacker._handle_faint(null)

	# Rough Skin / Iron Barbs contact chip & Static Sap (30% Paralyze + Speed slow on contact!)
	if attacker != null and defender != null and move_data.is_contact and attacker.hp > 0:
		var d_def := get_ability_data(defender.ability)
		var chip_r: float = float(d_def.get("contact_chip_ratio", 0.0))
		if chip_r > 0.0 and not attacker.has_ability("magic_guard"):
			var chip := maxi(1, int(round(float(attacker.max_hp) * chip_r)))
			attacker.hp = maxi(0, attacker.hp - chip)
			attacker._sync_hp_to_party()
			attacker.hp_changed.emit(attacker.hp, attacker.max_hp)
			attacker._emit_callout("%s -%d" % [str(d_def.get("callout", "BARBS!")), chip], Color(0.98, 0.44, 0.36), Vector2(0, -14))
			emit_ability_proc(defender, defender.ability, "-%d CHIP" % chip)
			if attacker.hp <= 0:
				attacker._handle_faint()
		var sap_par: float = float(d_def.get("contact_paralyze_chance", 0.0))
		if sap_par > 0.0 and attacker.hp > 0 and randf() < sap_par:
			var did_par: bool = (attacker.status == ArenaBattler.StatusCondition.NONE) and attacker.try_apply_status(ArenaBattler.StatusCondition.PARALYSIS, defender)
			var slow_d: int = int(d_def.get("contact_slow_delta", -1))
			var did_slow: bool = false
			if slow_d < 0 and not attacker.is_immune_to_stat_drop("spd"):
				var applied_spd: int = attacker.modify_stat_stage("spd", slow_d, true)
				if applied_spd < 0:
					did_slow = true
					if attacker.has_ability("defiant"):
						attacker.modify_stat_stage("atk", 2, true)
					elif attacker.has_ability("competitive"):
						attacker.modify_stat_stage("sp_atk", 2, true)
			if did_par or did_slow:
				defender._emit_callout(str(d_def.get("callout", "STATIC SAP!")), Color(1.0, 0.84, 0.22), Vector2(0, -16))
				emit_ability_proc(defender, defender.ability, "PARALYZED" if did_par else "SPD -1")


# ==============================================================================
# Hook 5: on_cooldown_tick (Speed Boost every 6.0s & Tectonic Momentum 2.0s run)
# ==============================================================================

static func tick_internal_cooldowns(battler: ArenaBattler, delta: float) -> void:
	battler._magnet_rise_timer = maxf(0.0, battler._magnet_rise_timer - delta)
	battler._ash_squall_cd_timer = maxf(0.0, battler._ash_squall_cd_timer - delta)
	battler._abyssal_chill_cd_timer = maxf(0.0, battler._abyssal_chill_cd_timer - delta)
	battler._geyser_resonance_cd_timer = maxf(0.0, battler._geyser_resonance_cd_timer - delta)
	battler._ossuary_echo_cd_timer = maxf(0.0, battler._ossuary_echo_cd_timer - delta)


static func on_cooldown_tick(battler: ArenaBattler, delta: float, is_moving: bool = false) -> void:
	if battler == null or battler.hp <= 0 or battler.state == ArenaBattler.State.FAINT or delta <= 0.0:
		return
	tick_internal_cooldowns(battler, delta)
	battler._thermal_updraft_timer = maxf(0.0, battler._thermal_updraft_timer - delta)
	var ab := get_ability_data(battler.ability)
	if ab.is_empty():
		return

	# Primeval Renewal (Sylvasaur): restores 7% max HP every 5.0s while fighting!
	if battler.has_ability("primeval_renewal") and battler.hp < battler.max_hp:
		var ren_int := float(ab.get("renewal_interval", PRIMEVAL_RENEWAL_INTERVAL))
		battler._primeval_renewal_timer += delta
		if battler._primeval_renewal_timer >= ren_int:
			battler._primeval_renewal_timer -= ren_int
			var ren_heal := maxi(1, int(round(float(battler.max_hp) * float(ab.get("renewal_heal_ratio", 0.07)))))
			battler.hp = mini(battler.max_hp, battler.hp + ren_heal)
			battler._sync_hp_to_party()
			battler.hp_changed.emit(battler.hp, battler.max_hp)
			battler._emit_callout("PRIMEVAL RENEWAL +%d!" % ren_heal, Color("#52E87A"), Vector2(0, -14))
			emit_ability_proc(battler, "primeval_renewal", "+%d HP" % ren_heal)

	# Storm Sail: heals 8% max HP every 5.0s in Tropical Rain (or while holding Damp Amber Shard)
	if str(ab.get("category", "")) == "ow_weather_heal":
		var gs := _get_game_state()
		var req_ow := str(ab.get("ow_weather", "tropical_rain"))
		var cur_ow := str(gs.get("active_battle_overworld_weather")) if gs != null else "clear"
		var cur_bw := int(gs.get("active_weather")) if gs != null else GameState.Weather.NONE
		var rain_active: bool = (cur_ow == req_ow) or (req_ow == "tropical_rain" and (cur_bw == GameState.Weather.RAIN or RelicManager.has_damp_amber_shard(battler)))
		if rain_active and battler.hp < battler.max_hp:
			var sail_int := float(ab.get("heal_interval", 5.0))
			battler._storm_sail_timer += delta
			if battler._storm_sail_timer >= sail_int:
				battler._storm_sail_timer -= sail_int
				var heal_amt := maxi(1, int(round(float(battler.max_hp) * float(ab.get("heal_ratio", 0.08)))))
				battler.hp = mini(battler.max_hp, battler.hp + heal_amt)
				battler._sync_hp_to_party()
				battler.hp_changed.emit(battler.hp, battler.max_hp)
				battler._emit_callout("%s +%d" % [str(ab.get("callout", "STORM SAIL")), heal_amt], ab.get("color", Color(0.32, 0.88, 1.0)) as Color, Vector2(0, -14))
				emit_ability_proc(battler, battler.ability, "+%d HP" % heal_amt)
		else:
			battler._storm_sail_timer = 0.0

	# Speed Boost: +1 Speed stage every 6.0s
	var sb_int: float = float(ab.get("speed_boost_interval", 0.0))
	if sb_int > 0.0:
		battler._speed_boost_timer += delta
		if battler._speed_boost_timer >= sb_int:
			battler._speed_boost_timer -= sb_int
			if battler.modify_stat_stage("spd", 1, true) > 0:
				battler._emit_callout("SPEED BOOST!", Color(0.32, 0.94, 1.0), Vector2(0, -16))
				emit_ability_proc(battler, battler.ability, "SPD +1")

	# Shed Skin: 33% chance every 5.0s while statused to shed skin and cure status
	var ss_int: float = float(ab.get("shed_skin_interval", 0.0))
	if ss_int > 0.0 and battler.status != ArenaBattler.StatusCondition.NONE:
		battler._shed_skin_timer += delta
		if battler._shed_skin_timer >= ss_int:
			battler._shed_skin_timer -= ss_int
			if randf() < float(ab.get("shed_skin_chance", 0.33)):
				battler.clear_status()
				battler._emit_callout("SHED SKIN!", Color("#C4D884"), Vector2(0, -16))
				emit_ability_proc(battler, "shed_skin", "STATUS CURED")
	else:
		battler._shed_skin_timer = 0.0

	# Cycad Bloom (Florabreon): restores 1/16 max HP every 5.0s in Grassy Terrain (Sun heals on weather tick)
	if battler.has_ability("cycad_bloom") and battler.hp < battler.max_hp:
		var gs_cb := _get_game_state()
		if gs_cb != null and int(gs_cb.get("active_terrain")) == GameState.Terrain.GRASSY:
			battler._cycad_bloom_timer += delta
			if battler._cycad_bloom_timer >= 5.0:
				battler._cycad_bloom_timer -= 5.0
				var cb_heal := maxi(1, int(round(float(battler.max_hp) * float(ab.get("heal_ratio", 0.0625)))))
				battler.hp = mini(battler.max_hp, battler.hp + cb_heal)
				battler._sync_hp_to_party()
				battler.hp_changed.emit(battler.hp, battler.max_hp)
				battler._emit_callout("CYCAD BLOOM +%d!" % cb_heal, Color("#5EE878"), Vector2(0, -14))
				emit_ability_proc(battler, "cycad_bloom", "+%d HP" % cb_heal)
		else:
			battler._cycad_bloom_timer = 0.0

	# Tectonic Momentum: continuous movement for 2.0s empowers next melee strike by +25%
	var tm_dur: float = float(ab.get("charge_time", 0.0))
	if tm_dur > 0.0 and not battler._tectonic_empowered:
		if is_moving:
			battler._tectonic_move_timer += delta
			if battler._tectonic_move_timer >= tm_dur:
				battler._tectonic_empowered = true
				battler._emit_callout("TECTONIC MOMENTUM CHARGED!", Color(1.0, 0.68, 0.24), Vector2(0, -16))
		else:
			battler._tectonic_move_timer = 0.0


# ==============================================================================
# Hook 6: on_faint (Moxie, Beast Boost, Apex Predator +35% Primal Awakening)
# ==============================================================================

static func on_faint(fainted_battler: ArenaBattler, killer: ArenaBattler) -> void:
	if is_instance_valid(fainted_battler):
		for observer in fainted_battler.get_opposing_battlers() + _get_active_allies(fainted_battler):
			var stat := str(get_ability_data(observer.ability).get("any_faint_stat", ""))
			if not stat.is_empty() and observer.modify_stat_stage(stat, 1, true) > 0:
				emit_ability_proc(observer, observer.ability, "SPA +1")
	if not is_instance_valid(killer) or killer == fainted_battler or killer.hp <= 0 or killer.state == ArenaBattler.State.FAINT:
		return
	var ab := get_ability_data(killer.ability)
	if ab.is_empty():
		return

	# Moxie: +1 Atk on KO
	var ko_stat := str(ab.get("ko_stat", ""))
	if not ko_stat.is_empty():
		killer.modify_stat_stage(ko_stat, int(ab.get("ko_delta", 1)), true)
		killer._emit_callout(str(ab.get("callout", "MOXIE!")), Color(1.0, 0.56, 0.28), Vector2(0, -16))
		emit_ability_proc(killer, killer.ability, "%s +1" % ko_stat.to_upper())

	# Beast Boost: +15% highest non-HP stat on KO (or 3-Head Boss head break), stacking up to +45%!
	if bool(ab.get("ko_highest_stat", false)):
		trigger_beast_boost(killer, "ko")

	# Paleo-Tech Signature: Apex Predator (+35% instant Primal Awakening meter charge on KO)
	var ko_primal: float = float(ab.get("ko_primal_charge", 0.0))
	if ko_primal > 0.0:
		killer.add_primal_charge(ko_primal)
		killer._emit_callout(str(ab.get("callout", "APEX PREDATOR!")), Color(1.0, 0.50, 0.18), Vector2(0, -18))
		emit_ability_proc(killer, killer.ability, "+35% PRIMAL")


static func trigger_beast_boost(killer: ArenaBattler, trigger_reason: String = "ko") -> Dictionary:
	## Boosts an Ultra Beast's highest non-HP stat by +15% (stacking up to +45%) on KO or 3-Head Boss head break,
	## and fires the carved-bronze [BEAST BOOST] Ability Toast!
	if killer == null or killer.hp <= 0 or killer.state == ArenaBattler.State.FAINT:
		return { "ok": false, "reason": "invalid_killer" }
	if not killer.has_ability("beast_boost"):
		return { "ok": false, "reason": "no_beast_boost" }
	var best_key := "atk"
	var best_val := -1
	for sk in ["atk", "def", "sp_atk", "sp_def", "spd"]:
		var v := int(killer.get(sk))
		if v > best_val:
			best_val = v
			best_key = sk
	killer.beast_boost_stat = best_key
	var prev_bonus := float(killer.beast_boost_bonus)
	var new_bonus := minf(BEAST_BOOST_CAP, prev_bonus + BEAST_BOOST_STEP)
	killer.beast_boost_bonus = new_bonus
	var pct := int(round(new_bonus * 100.0))
	var stacks := clampi(int(round(new_bonus / BEAST_BOOST_STEP)), 1, 3)
	var short_stat := MesozoicVFXManager.normalize_beast_boost_stat(best_key)
	var accent := MesozoicVFXManager.get_beast_boost_stat_color(short_stat)
	killer._emit_callout("[BEAST BOOST] %s +%d%%!" % [short_stat.to_upper(), pct], accent, Vector2(0, -18))
	if killer.is_inside_tree():
		MesozoicVFXManager.play_beast_boost_surge(killer, short_stat, stacks)
	else:
		killer.ability_proc_triggered.emit("BEAST BOOST — %s +%d%%" % [short_stat.to_upper(), pct], accent, "")
	return {
		"ok": true,
		"stat": best_key,
		"short_stat": short_stat,
		"stacks": stacks,
		"bonus": new_bonus,
		"bonus_pct": pct,
		"capped": new_bonus >= BEAST_BOOST_CAP - 0.001,
		"reason": trigger_reason,
	}


static func is_harsh_sun_or_volcanic_heat(battler: ArenaBattler = null) -> bool:
	var gs := _get_game_state()
	if gs == null:
		return false
	if int(gs.get("active_weather")) == GameState.Weather.SUN:
		return true
	var ow_w := str(gs.get("active_battle_overworld_weather")).strip_edges().to_lower()
	if ow_w in ["volcanic_ashfall", "volcanic_heat", "harsh_sun", "sunny", "sun"]:
		return true
	var env := _get_arena_environment(battler) if battler != null else null
	if env != null and str(env.get("active_hazard_preset_id")).strip_edges().to_lower() == "volcanic_heat":
		return true
	return false


static func evaluate_protosynthesis(battler: ArenaBattler) -> Dictionary:
	## Evaluates real-time Protosynthesis on battle entry or weather change:
	##  - Triggers automatically under Harsh Sunlight / Volcanic Heat, OR consumes held `booster_energy`
	##    (persisting until switched out).
	##  - Highest non-HP stat (atk, def, sp_atk, sp_def, spd):
	##      * atk/def/sp_atk/sp_def -> +30% stat multiplier
	##      * spd -> +25% dash velocity & -20% move cooldown time
	##  - Fires carved-bronze [PROTOSYNTHESIS — <STAT> SURGE] toast & golden-amber solar-mote aura!
	if battler == null or battler.hp <= 0 or battler.state == ArenaBattler.State.FAINT:
		return { "ok": false, "active": false, "reason": "invalid_battler" }
	if not battler.has_ability("protosynthesis"):
		return { "ok": false, "active": false, "reason": "no_protosynthesis" }

	var sun_active := is_harsh_sun_or_volcanic_heat(battler)
	var holds_booster := battler.get_held_item_id() == "booster_energy"

	# If already empowered via consumed Booster Energy, keep active until switch-out!
	if battler.protosynthesis_active and battler.protosynthesis_source == "booster_energy":
		battler.set_protosynthesis_aura_active(true)
		return {
			"ok": true,
			"active": true,
			"already_active": true,
			"stat": battler.protosynthesis_stat,
			"source": "booster_energy",
		}

	var should_activate := false
	var chosen_source := ""
	var consumed_booster := false

	if sun_active:
		should_activate = true
		chosen_source = "sun"
	elif holds_booster:
		should_activate = true
		chosen_source = "booster_energy"
		battler.consume_held_item()
		consumed_booster = true

	if not should_activate:
		if battler.protosynthesis_active and battler.protosynthesis_source == "sun":
			battler.protosynthesis_active = false
			battler.protosynthesis_stat = ""
			battler.protosynthesis_source = ""
			battler.set_protosynthesis_aura_active(false)
		return { "ok": true, "active": false, "source": "" }

	if battler.protosynthesis_active and battler.protosynthesis_source == chosen_source:
		battler.set_protosynthesis_aura_active(true)
		return {
			"ok": true,
			"active": true,
			"already_active": true,
			"stat": battler.protosynthesis_stat,
			"source": chosen_source,
		}

	var best_key := "atk"
	var best_val := -1
	for sk: String in ["atk", "def", "sp_atk", "sp_def", "spd"]:
		var v: int = int(battler.get(sk))
		if v > best_val:
			best_val = v
			best_key = sk

	battler.protosynthesis_active = true
	battler.protosynthesis_stat = best_key
	battler.protosynthesis_source = chosen_source
	battler.set_protosynthesis_aura_active(true)

	var stat_lbl := best_key.replace("sp_atk", "SPA").replace("sp_def", "SPD").replace("spd", "SPE").to_upper()
	var toast_title := "PROTOSYNTHESIS — %s SURGE" % stat_lbl
	var callout_suffix := "+25% DASH / -20% CD" if best_key == "spd" else ("+30%% %s" % stat_lbl)
	battler._emit_callout("PROTOSYNTHESIS: %s!" % callout_suffix, Color("#FFB838"), Vector2(0, -18))
	battler.ability_proc_triggered.emit(toast_title, Color("#FFB838"), "")
	return {
		"ok": true,
		"active": true,
		"stat": best_key,
		"stat_label": stat_lbl,
		"source": chosen_source,
		"consumed_booster": consumed_booster,
		"toast_title": toast_title,
		"stat_mult": 1.30 if best_key != "spd" else 1.0,
		"dash_mult": 1.25 if best_key == "spd" else 1.0,
		"cooldown_mult": 0.80 if best_key == "spd" else 1.0,
	}


static func is_electric_terrain_or_conduits(battler: ArenaBattler = null) -> bool:
	var gs := _get_game_state()
	if gs != null and int(gs.get("active_terrain")) == GameState.Terrain.ELECTRIC:
		return true
	var env := _get_arena_environment(battler) if battler != null else null
	if env != null and str(env.get("active_hazard_preset_id")).strip_edges().to_lower() == "storm_conduits":
		return true
	return false


static func evaluate_quark_drive(battler: ArenaBattler) -> Dictionary:
	## Future Paradox counterpart to Protosynthesis (Iron Leaves, Iron Boulder, Iron Crown):
	## Triggers in Electric Terrain / Storm Conduits OR consumes held `booster_energy`.
	if battler == null or battler.hp <= 0 or battler.state == ArenaBattler.State.FAINT:
		return { "ok": false, "active": false, "reason": "invalid_battler" }
	if not battler.has_ability("quark_drive"):
		return { "ok": false, "active": false, "reason": "no_quark_drive" }

	var elec_active := is_electric_terrain_or_conduits(battler)
	var holds_booster := battler.get_held_item_id() == "booster_energy"

	if battler.protosynthesis_active and battler.protosynthesis_source == "booster_energy":
		battler.set_protosynthesis_aura_active(true)
		return { "ok": true, "active": true, "already_active": true, "stat": battler.protosynthesis_stat, "source": "booster_energy" }

	var should_activate := false
	var chosen_source := ""
	var consumed_booster := false
	if elec_active:
		should_activate = true
		chosen_source = "electric_terrain"
	elif holds_booster:
		should_activate = true
		chosen_source = "booster_energy"
		battler.consume_held_item()
		consumed_booster = true

	if not should_activate:
		if battler.protosynthesis_active and battler.protosynthesis_source == "electric_terrain":
			battler.protosynthesis_active = false
			battler.protosynthesis_stat = ""
			battler.protosynthesis_source = ""
			battler.set_protosynthesis_aura_active(false)
		return { "ok": true, "active": false, "source": "" }

	if battler.protosynthesis_active and battler.protosynthesis_source == chosen_source:
		battler.set_protosynthesis_aura_active(true)
		return { "ok": true, "active": true, "already_active": true, "stat": battler.protosynthesis_stat, "source": chosen_source }

	var best_key := "atk"
	var best_val := -1
	for sk: String in ["atk", "def", "sp_atk", "sp_def", "spd"]:
		var v: int = int(battler.get(sk))
		if v > best_val:
			best_val = v
			best_key = sk

	battler.protosynthesis_active = true
	battler.protosynthesis_stat = best_key
	battler.protosynthesis_source = chosen_source
	battler.set_protosynthesis_aura_active(true)

	var stat_lbl := best_key.replace("sp_atk", "SPA").replace("sp_def", "SPD").replace("spd", "SPE").to_upper()
	var toast_title := "QUARK DRIVE — %s SURGE" % stat_lbl
	var callout_suffix := "+25% DASH / -20% CD" if best_key == "spd" else ("+30%% %s" % stat_lbl)
	battler._emit_callout("QUARK DRIVE: %s!" % callout_suffix, Color("#4AE8FF"), Vector2(0, -18))
	battler.ability_proc_triggered.emit(toast_title, Color("#4AE8FF"), "")
	return {
		"ok": true,
		"active": true,
		"stat": best_key,
		"stat_label": stat_lbl,
		"source": chosen_source,
		"consumed_booster": consumed_booster,
		"toast_title": toast_title,
		"stat_mult": 1.30 if best_key != "spd" else 1.0,
		"dash_mult": 1.25 if best_key == "spd" else 1.0,
		"cooldown_mult": 0.80 if best_key == "spd" else 1.0,
	}


# ==============================================================================
# Hook 7: on_weather_tick & Speed/Cooldown Modifiers
# ==============================================================================

static func on_weather_tick(battler: ArenaBattler, weather: int) -> void:
	if battler == null or battler.hp <= 0 or battler.state == ArenaBattler.State.FAINT:
		return
	if battler.has_ability("protosynthesis"):
		evaluate_protosynthesis(battler)
	elif battler.has_ability("quark_drive"):
		evaluate_quark_drive(battler)
	if weather == GameState.Weather.SANDSTORM:
		battler._apply_sandstorm_tick()
	var ab := get_ability_data(battler.ability)
	if str(ab.get("category", "")) == "weather_heal" and weather == int(ab.get("weather", -1)):
		if bool(ab.get("rain_cures_status", false)) and battler.status != ArenaBattler.StatusCondition.NONE:
			battler.clear_status()
			battler._emit_callout("HYDRATION!", Color("#4ED6FF"), Vector2(0, -14))
			emit_ability_proc(battler, battler.ability, "STATUS CURED")
		var ratio: float = float(ab.get("heal_ratio", 0.0))
		if ratio > 0.0 and battler.hp < battler.max_hp:
			var heal_amt: int = maxi(1, int(round(float(battler.max_hp) * ratio)))
			battler.hp = mini(battler.max_hp, battler.hp + heal_amt)
			battler._sync_hp_to_party()
			battler.hp_changed.emit(battler.hp, battler.max_hp)
			battler._emit_callout("%s +%d" % [str(ab.get("callout", "WEATHER HEAL")), heal_amt], Color(0.42, 0.88, 1.0), Vector2(0, -14))
			emit_ability_proc(battler, battler.ability, "+%d HP" % heal_amt)


static func get_speed_and_cooldown_modifiers(battler: ArenaBattler, move_data: MoveVFXData = null) -> Dictionary:
	var move_speed_mult: float = 1.0
	var cooldown_mult: float = 1.0
	if battler == null:
		return { "move_speed_mult": 1.0, "cooldown_mult": 1.0 }

	var ab := get_ability_data(battler.ability)
	var gs := _get_game_state()
	var active_w: int = int(gs.get("active_weather")) if gs != null else GameState.Weather.NONE
	var active_t: int = int(gs.get("active_terrain")) if gs != null else GameState.Terrain.NONE

	# Weather speed/cooldown abusers: Swift Swim, Chlorophyll, Sand Rush, Slush Rush (+35% in manual weather; +30% in Tropical Rain / Damp Amber Shard!)
	var active_ow_w: String = str(gs.get("active_battle_overworld_weather")) if gs != null else "clear"
	if str(ab.get("category", "")) == "weather_speed":
		if active_w == int(ab.get("weather", -1)):
			move_speed_mult *= 1.5
			cooldown_mult *= 0.65
		elif int(ab.get("weather", -1)) == GameState.Weather.RAIN and (active_ow_w == "tropical_rain" or RelicManager.has_damp_amber_shard(battler)):
			move_speed_mult *= 1.30
			cooldown_mult *= (1.0 / 1.30)

	# Prankster: Status moves cast 40% faster
	if move_data != null and move_data.category == MoveVFXData.Category.STATUS and float(ab.get("status_cooldown_mult", 1.0)) < 1.0:
		cooldown_mult *= float(ab["status_cooldown_mult"])

	# Paleo-Tech Signature: Conduit Overclock (-15% cooldowns in Electric Terrain or storm_conduits)
	var oc_mult: float = float(ab.get("overclock_cooldown_mult", 1.0))
	if oc_mult < 1.0:
		var env := _get_arena_environment(battler)
		var in_storm_conduits := env != null and str(env.get("active_hazard_preset_id")) == "storm_conduits"
		if active_t == GameState.Terrain.ELECTRIC or in_storm_conduits:
			cooldown_mult *= oc_mult

	# Thermal Updraft (Zephyrodon): +20% move speed & -15% Flying/Dragon move cooldowns!
	if battler.has_ability("thermal_updraft"):
		move_speed_mult *= float(ab.get("move_speed_mult", 1.20))
		if move_data != null:
			var m_elem := move_data.element_type.strip_edges().to_lower()
			if m_elem == "flying" or m_elem == "dragon":
				cooldown_mult *= float(ab.get("flying_dragon_cd_mult", 0.85))
	elif battler.has_ability("ash_squall_hunter") and battler._ash_squall_empowered:
		move_speed_mult *= 1.12

	# Protosynthesis / Quark Drive (Paradox Speed Surge): +25% dash/move velocity & -20% move cooldown time!
	if battler.protosynthesis_active and (battler.protosynthesis_stat == "spd" or battler.protosynthesis_stat == "spe"):
		move_speed_mult *= 1.25
		cooldown_mult *= 0.80

	# Quick Feet: +35% speed & -25% cooldowns while statused
	if float(ab.get("status_speed_mult", 1.0)) > 1.0 and battler.status != ArenaBattler.StatusCondition.NONE:
		move_speed_mult *= float(ab["status_speed_mult"])
		cooldown_mult *= float(ab.get("status_cd_mult", 0.75))

	# Unburden: +35% speed & -25% cooldowns after consuming held item until switch-out
	if battler._unburden_active and float(ab.get("unburden_speed_mult", 1.0)) > 1.0:
		move_speed_mult *= float(ab["unburden_speed_mult"])
		cooldown_mult *= float(ab.get("unburden_cd_mult", 0.75))

	# Gale Wings: -35% cooldown on Flying-type moves while at full HP
	var gw_cd: float = float(ab.get("flying_full_hp_cd_mult", 1.0))
	if gw_cd < 1.0 and move_data != null and battler.hp >= battler.max_hp and battler.max_hp > 0:
		var gw_elem := battler.get_effective_move_type(move_data).strip_edges().to_lower()
		if gw_elem == "flying":
			cooldown_mult *= gw_cd

	# Run Away: +15% arena mobility speed
	if battler.has_ability("run_away"):
		move_speed_mult *= float(ab.get("move_speed_mult", 1.15))

	# Pressure: opposing battlers with Pressure increase move cooldowns by +15%
	if has_opponent_ability(battler, "pressure"):
		cooldown_mult *= 1.15

	return {
		"move_speed_mult": move_speed_mult,
		"cooldown_mult": cooldown_mult,
	}


# ==============================================================================
# Hook 8: Real-Time BattleArena Combat Triggers (Dodge, Perfect Parry, 1x Stasis)
# ==============================================================================

static func on_dodge(battler: ArenaBattler) -> bool:
	## Called directly from BattleArena._on_pb_dodge_triggered_ex on real-time Dodge (DDG)!
	if battler == null or battler.hp <= 0 or battler.state == ArenaBattler.State.FAINT:
		return false
	var ab := get_ability_data(battler.ability)
	if ab.is_empty():
		return false
	var key := normalize_id(battler.ability)

	# Thermal Updraft (Zephyrodon): dodging rides a thermal draft (+20% next Flying/Dragon & -0.8s CDs)
	if key == "thermal_updraft":
		battler._thermal_updraft_timer = float(ab.get("dodge_updraft_duration", 4.0))
		battler.reduce_active_move_cooldowns(float(ab.get("dodge_cd_shave", 0.8)), false)
		battler._emit_callout("THERMAL UPDRAFT!", Color("#38E698"), Vector2(0, -16))
		emit_ability_proc(battler, "thermal_updraft", "UPDRAFT SURGE")
		return true

	# Ash Squall Hunter (Fulguiraptor): strict 8.0s internal cooldown ambush dash!
	if key == "ash_squall_hunter":
		if battler._ash_squall_cd_timer > 0.0:
			return false
		battler._ash_squall_empowered = true
		battler._ash_squall_cd_timer = float(ab.get("internal_cooldown", ASH_SQUALL_HUNTER_COOLDOWN))
		battler.reduce_active_move_cooldowns(float(ab.get("ambush_cd_shave", 1.2)), false)
		battler._emit_callout("ASH SQUALL AMBUSH READY!", Color("#FFE038"), Vector2(0, -16))
		emit_ability_proc(battler, "ash_squall_hunter", "AMBUSH · 8s CD")
		return true

	return false


static func on_perfect_guard(battler: ArenaBattler) -> bool:
	## Called directly from BattleArena._on_pb_perfect_guard on real-time Perfect Parry (GRD)!
	if battler == null or battler.hp <= 0 or battler.state == ArenaBattler.State.FAINT:
		return false
	if not battler.has_ability("carved_bastion"):
		return false
	var ab := get_ability_data("carved_bastion")
	battler.modify_stat_stage("def", 1, true)
	battler.add_primal_charge(float(ab.get("parry_primal_charge", 15.0)))
	if battler.hp < battler.max_hp:
		var heal_amt := maxi(1, int(round(float(battler.max_hp) * float(ab.get("parry_heal_ratio", 0.08)))))
		battler.hp = mini(battler.max_hp, battler.hp + heal_amt)
		battler._sync_hp_to_party()
		battler.hp_changed.emit(battler.hp, battler.max_hp)
	battler._emit_callout("CARVED BASTION FORTIFY!", Color("#C89048"), Vector2(0, -16))
	emit_ability_proc(battler, "carved_bastion", "DEF +1 · FORTIFY")
	return true


static func on_lethal_stasis_check(defender: ArenaBattler, attacker: ArenaBattler, incoming_damage: int, _was_full_hp: bool) -> Dictionary:
	## Amber Stasis (Ambrix): strictly 1x per battle! Freezes lethal impact in golden resin,
	## preserves >= 1 HP, grants 1.5s stasis invulnerability, cleanses status & staggers attacker.
	if defender == null or not defender.has_ability("amber_stasis"):
		return { "triggered": false, "damage": incoming_damage }
	if defender._amber_stasis_used_this_battle or defender.hp <= 0 or incoming_damage < defender.hp:
		return { "triggered": false, "damage": incoming_damage }

	var ab := get_ability_data("amber_stasis")
	defender._amber_stasis_used_this_battle = true
	var floor_hp := 1
	var capped_damage := maxi(0, defender.hp - floor_hp)
	defender.grant_swap_invulnerability(float(ab.get("stasis_invuln_sec", 1.5)))
	if defender.status != ArenaBattler.StatusCondition.NONE:
		defender.clear_status()
	if attacker != null and attacker != defender and attacker.hp > 0:
		attacker._flinch_timer = maxf(attacker._flinch_timer, 1.0)
	defender._emit_callout("AMBER STASIS! (1/1)", Color("#FFB838"), Vector2(0, -18))
	defender._flash_tint(Color(1.45, 1.15, 0.42, 1.0))
	emit_ability_proc(defender, "amber_stasis", "STASIS SHIELD 1/1")
	return {
		"triggered": true,
		"damage": capped_damage,
		"uses_remaining": 0,
	}
