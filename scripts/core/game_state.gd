extends Node

## Global GameState Autoload singleton for party management, healing, white-out respawn,
## economy, Amulet Coin, Lucky Egg, EXP/level-up stat growth, learnsets, evolution/Everstone,
## Storage Box (PC), 25 Natures + Nature Mints, Shop purchases, and battle-wide Weather state.

# --- Signals ---
signal party_healed
signal white_out_triggered
signal wallet_changed(new_balance: int)
signal party_leveled_up(party_index: int, new_level: int, stat_gains: Dictionary)
signal party_move_learned(party_index: int, move_id: String, replaced_move_id: String)
signal move_learn_requested(party_index: int, move_id: String)
signal party_evolved(party_index: int, old_species_id: String, new_species_id: String)
signal party_evolution_prevented(party_index: int, reason: String)
signal party_changed
signal storage_box_changed
signal creature_caught(creature: Dictionary, destination: String)
signal weather_changed(new_weather: int, duration: float)
signal terrain_changed(new_terrain: int, duration: float)
signal hazards_changed(side: String, hazards: Dictionary)
signal screens_changed(side: String, screens: Dictionary)
signal trick_room_changed(is_active: bool, time_left: float)
signal paleodex_updated(species_id: String, entry: Dictionary)
signal paleodex_completed
signal party_evs_changed(party_index: int, evs: Dictionary)
signal story_flag_changed(key: String, value: Variant)
signal story_act_advanced(new_act: int)
signal legendary_state_changed(fossil_id: String, new_state: String)
signal fossil_revived(fossil_item_id: String, creature: Dictionary, destination: String)
signal zone_visited(zone_id: String)
signal current_zone_changed(zone_id: String)
signal apex_trial_cleared(trial_id: String, emblem_name: String, new_level_cap: int)
signal party_level_cap_reached(party_index: int, level_cap: int)
signal trainer_defeated(trainer_id: String)
signal pickup_collected(pickup_id: String, item_id: String, quantity: int)
signal habitat_changed(habitat_id: String, weather: int)
signal warp_transition_finished(scene_path: String, spawn_id: String)
signal building_exit_bookmarked(exit_data: Dictionary)
signal settings_changed(new_settings: Dictionary)
signal game_saved(path: String)
signal game_loaded(path: String)
signal battle_points_changed(new_bp: int)
signal tower_streak_changed(current_streak: int, best_streak: int)
signal extinction_memorial_added(record: Dictionary)
signal extinction_zone_used(zone_id: String)
signal citadel_run_changed(active: bool, cleared_councilors: Array[String])
signal champion_run_completed(record: Dictionary)
signal preserve_state_updated(orbs_left: int, time_left: float)
signal preserve_expedition_ended(reason: String)
signal grotto_regenerated(grotto_id: String, state: Dictionary)
signal grotto_cleared(grotto_id: String)
signal field_gear_unlocked(gear_id: String, display_name: String)
signal blackout_started(details: Dictionary)
signal blackout_respawn_completed(details: Dictionary)
signal total_extinction_triggered(memorial_count: int)
signal research_reward_claimed(milestone_id: String, reward_summary: String)
signal ported_dex_merged(count: int)
signal fusion_region_unlocked
signal rift_outbreaks_updated(outbreaks: Dictionary)
signal fusion_dex_registered(fusion_key: String)
signal preferred_sprite_changed(target_key: String, sprite_key: String)
signal creature_mint_applied(party_index: int, effective_nature: String)
signal creature_ability_changed(party_index: int, new_ability: String)
signal tokens_changed(new_total: int)
signal amber_flip_level_changed(new_level: int)
signal expedition_routes_changed(routes: Array[String])
signal expedition_legendary_captured(species_id: String)
signal expedition_ore_changed(new_ore: int)
signal medal_unlocked(medal_id: String, meta: Dictionary)
signal medal_progress_changed(counter_id: String, value: int)
signal nursery_changed
signal nursery_egg_spawned(egg: Dictionary)
signal party_egg_ready_to_hatch(party_index: int, egg: Dictionary)

# --- Constants ---
const SAVE_SCHEMA_VERSION: int = 1
const SAVE_PATH: String = "user://save_slot_0.json"
const LEGACY_SAVE_PATH: String = "user://amber_epoch_game_state.json"
const CITADEL_COUNCILOR_IDS: Array[String] = ["kaelen", "lyra", "vance", "petra"]
const PRESERVE_ERAS: Array[String] = ["Triassic", "Jurassic", "Cretaceous"]
const PRESERVE_WEATHERS: Array[String] = ["clear", "sun", "rain", "sandstorm"]
const PRESERVE_SHINY_MULT: float = 1.5
const GROTTO_REGEN_STEPS: int = 256
const GROTTO_REGEN_CHANCE: float = 0.25
const MAX_GAME_TOKENS: int = 99999
const MIN_AMBER_FLIP_LEVEL: int = 1
const MAX_AMBER_FLIP_LEVEL: int = 8
const MAX_SAVED_EXPEDITION_ROUTES: int = 3
const EXPEDITION_SHINY_ODDS_BASE: int = 100
const EXPEDITION_SHINY_ODDS_CHARM: int = 25
const GROTTO_POSTGAME_REGEN_CHANCE: float = 0.45
const GROTTO_SHINY_MULT: float = 2.0
const GROTTO_IV_FLOOR: int = 20
const VALID_GROTTO_STATUSES: Array[String] = ["empty", "creature", "visible_item", "hidden_item"]

const FIELD_GEAR_CATALOG: Dictionary = {
	"sonic_breaker": {
		"display_name": "Sonic Breaker",
		"short_label": "SONIC BREAKER",
		"unlock_trial_id": "trial_01_taro",
		"accent_color": Color(0.20, 0.94, 1.0),
		"icon_glyph": "◈",
		"usage_tip": "Shatter cracked basalt walls & dense prehistoric ferns to uncover hidden fossils and grottos.",
	},
	"thermal_skimmer": {
		"display_name": "Thermal Skimmer",
		"short_label": "THERMAL SKIMMER",
		"unlock_trial_id": "trial_03_garrick",
		"accent_color": Color(1.0, 0.54, 0.18),
		"icon_glyph": "≈",
		"usage_tip": "Glide across Jurassic rivers and Triassic lava pools on a heat-shielded hover-skimmer.",
	},
	"conduit_grapple": {
		"display_name": "Conduit Grapple",
		"short_label": "CONDUIT GRAPPLE",
		"unlock_trial_id": "trial_05_yara",
		"accent_color": Color(1.0, 0.80, 0.24),
		"icon_glyph": "⚡",
		"usage_tip": "Zip up cliffside amber rails or pull heavy ancient ruins blocks onto floor switches.",
	},
}

const SPECIES_STANDARD_ABILITIES: Dictionary = {
	"kindlony":          ["blaze", "flash_fire"],
	"pyrodon":           ["blaze", "tough_claws"],
	"finnyx":            ["torrent", "water_absorb"],
	"tidalyx":           ["torrent", "storm_drain"],
	"cycylo":            ["overgrow", "chlorophyll"],
	"verdalo":           ["overgrow", "amber_carapace"],
	"velorix":           ["moxie", "technician"],
	"ankylith":          ["sturdy", "tectonic_momentum"],
	"pteravolt":         ["lightning_rod", "conduit_overclock"],
	"tricerock":         ["sturdy", "rock_head"],
	"spinosurge":        ["rough_skin", "apex_predator"],
	"cryodon":           ["snow_warning", "slush_rush"],
	"ignition_fossil":   ["flash_fire", "apex_predator"],
	"conduit_fossil":    ["conduit_overclock", "volt_absorb"],
	"extinction_fossil": ["intimidate", "apex_predator"],
}

const SPECIES_HIDDEN_ABILITIES: Dictionary = {
	"kindlony":          "drought",
	"pyrodon":           "magic_guard",
	"finnyx":            "drizzle",
	"tidalyx":           "swift_swim",
	"cycylo":            "grassy_surge",
	"verdalo":           "skill_link",
	"velorix":           "infiltrator",
	"ankylith":          "sand_rush",
	"pteravolt":         "soundproof",
	"tricerock":         "skill_link",
	"spinosurge":        "swift_swim",
	"cryodon":           "oblivious",
	"ignition_fossil":   "drought",
	"conduit_fossil":    "electric_surge",
	"extinction_fossil": "magic_guard",
}

const SPECIES_ERA_MAP: Dictionary = {
	"kindlony":          "Triassic",
	"pyrodon":           "Triassic",
	"finnyx":            "Triassic",
	"tidalyx":           "Jurassic",
	"cycylo":            "Triassic",
	"verdalo":           "Jurassic",
	"velorix":           "Triassic",
	"ankylith":          "Triassic",
	"pteravolt":         "Jurassic",
	"tricerock":         "Jurassic",
	"spinosurge":        "Cretaceous",
	"cryodon":           "Cretaceous",
	"ignition_fossil":   "Triassic",
	"conduit_fossil":    "Jurassic",
	"extinction_fossil": "Cretaceous",
}

const ABILITY_DESCRIPTIONS: Dictionary = {
	"blaze":          "Powers up Fire-type attacks in a pinch when HP drops below 33%.",
	"torrent":        "Powers up Water-type attacks in a pinch when HP drops below 33%.",
	"overgrow":       "Powers up Grass-type attacks in a pinch when HP drops below 33%.",
	"drought":        "Summons harsh sunlight on switch-in, boosting Fire moves and weakening Water.",
	"drizzle":        "Summons heavy rain on switch-in, boosting Water moves and weakening Fire.",
	"grassy_surge":   "Generates Grassy Terrain on switch-in, healing grounded allies over time.",
	"electric_surge": "Generates Electric Terrain on switch-in, powering up Electric moves.",
	"magic_guard":    "Protects the creature from all indirect hazard, recoil, and status damage.",
	"swift_swim":     "Boosts Speed and arena stride significantly during Rain weather.",
	"sand_rush":      "Boosts Speed and grants Sandstorm immunity during Sandstorm weather.",
	"skill_link":     "Multi-hit attacks like Bullet Seed, Icicle Spear, and Rock Blast always hit 5 times.",
	"infiltrator":    "Attacks pierce straight through enemy Substitute decoys and barriers.",
	"soundproof":     "Grants full immunity to Sound-Based moves and Perish Song.",
	"oblivious":      "Prevents Taunt from blocking Status and setup moves.",
	"shadow_tag":        "Traps opposing non-Ghost battlers, preventing manual bench switches.",
	"arena_trap":        "Traps grounded opposing battlers in the arena floor.",
	"flash_fire":        "Absorbs Fire attacks and empowers its own Fire moves by 1.5x.",
	"tough_claws":       "Boosts direct contact melee attack power by 30%.",
	"water_absorb":      "Absorbs Water attacks to restore 25% max HP.",
	"volt_absorb":       "Absorbs Electric attacks to restore 25% max HP.",
	"storm_drain":       "Absorbs Water attacks and raises Sp. Atk by +1 stage.",
	"lightning_rod":     "Absorbs Electric attacks and raises Sp. Atk by +1 stage.",
	"chlorophyll":       "Boosts Speed and cooldown recovery during Harsh Sunlight.",
	"moxie":             "Raises Attack by +1 stage whenever it knocks out an opponent.",
	"technician":        "Boosts moves with 60 base power or less by 1.5x.",
	"sturdy":            "Endures a lethal blow at full HP with 1 HP remaining.",
	"rock_head":         "Protects the creature from recoil damage.",
	"rough_skin":        "Damages melee attackers on contact for 1/8 max HP.",
	"snow_warning":      "Summons Snowscape on switch-in, raising Ice-type Defense.",
	"slush_rush":        "Boosts Speed and cooldown recovery during Snowscape.",
	"intimidate":        "Lowers opposing Attack by -1 stage upon switching in.",
	"rain_dish":         "Gradually restores 1/16 max HP periodically during Heavy Rain.",
	"inner_focus":       "Prevents flinching and blocks Intimidate Attack drops.",
	"multiscale":        "Halves incoming damage taken while at full HP.",
	"clear_body":        "Prevents opposing abilities and moves from lowering stats.",
	"sand_stream":       "Summons a raging Sandstorm upon switching into the arena.",
	"levitate":          "Grants full immunity to Ground-type moves and floor hazards.",
	"earth_eater":       "Absorbs Ground attacks to restore 25% max HP.",
	"sap_sipper":        "Absorbs Grass attacks and raises Attack by +1 stage.",
	"huge_power":        "Doubles the creature's Physical Attack stat in combat.",
	"pure_power":        "Doubles the creature's Physical Attack stat through focused ki.",
	"adaptability":      "Powers up same-type (STAB) attacks from 1.5x to 2.0x.",
	"sheer_force":       "Boosts moves with secondary effects by 1.3x while removing their side effects.",
	"beast_boost":       "Raises the creature's highest stat by +1 stage after scoring a KO.",
	"no_guard":          "Ensures all moves used by or against this creature never miss.",
	"protean":           "Shifts the creature's type to match the first move cast per switch-in.",
	"libero":            "Shifts the creature's type to match the first move cast per switch-in.",
	"mold_breaker":      "Attacks ignore defensive abilities such as Sturdy, Levitate, and Multiscale.",
	"sniper":            "Increases Critical Hit damage multiplier from 1.5x to 2.25x.",
	"magic_bounce":      "Reflects opposing entry hazards, Taunt, and Status moves back at the caster.",
	"regenerator":       "Restores 30% max HP whenever the creature switches back to the bench.",
	"unaware":           "Ignores opposing offensive and defensive stat stage boosts.",
	"prankster":         "Reduces Status move cooldowns by 40% and grants priority speed.",
	"speed_boost":       "Automatically raises Speed by +1 stage every 6.0 seconds on the field.",
	"disguise":          "Blocks the first incoming attack per battle before the shroud breaks.",
	"iron_barbs":        "Damages melee attackers on contact for 1/8 max HP.",
	"natural_cure":      "Cures any active status condition upon switching out.",
	"defiant":           "Sharply raises Attack by +2 stages when an opponent lowers any stat.",
	"competitive":       "Sharply raises Sp. Atk by +2 stages when an opponent lowers any stat.",
	"psychic_surge":     "Generates Psychic Terrain on switch-in, boosting Psychic moves and blocking priority.",
	"misty_surge":       "Generates Misty Terrain on switch-in, protecting grounded allies from status.",
	"amber_carapace":    "Reduces damage from the first incoming hit after switch-in by 35%.",
	"tectonic_momentum": "Continuous arena motion for 2.0s empowers the next melee strike by +25%.",
	"conduit_overclock": "Reduces real-time move cooldowns by 15% in Electric Terrain or Storm Conduits.",
	"apex_predator":     "Grants +35% instant Primal Awakening charge upon knocking out a foe.",
}

const HIDDEN_GROTTO_TABLES: Dictionary = {
	"grotto_triassic_ridge": {
		"display_name": "Triassic Ridge Hollow",
		"era": "Triassic",
		"habitat_id": "basalt_caldera",
		"level_range": Vector2i(14, 22),
		"rare_creatures": [
			{ "species_id": "kindlony", "weight": 55, "guaranteed_hidden_ability": true, "hidden_ability": "drought", "bonus_egg_or_tutor_move": "dragon_dance" },
			{ "species_id": "pyrodon",  "weight": 30, "guaranteed_hidden_ability": true, "hidden_ability": "magic_guard", "bonus_egg_or_tutor_move": "extreme_speed" },
			{ "species_id": "cycylo",   "weight": 15, "guaranteed_hidden_ability": true, "hidden_ability": "grassy_surge", "bonus_egg_or_tutor_move": "spore" },
		],
		"visible_items": [
			{ "item_id": "primal_fang",       "weight": 25, "kind": "relic" },
			{ "item_id": "amber_claw_fossil", "weight": 25, "kind": "fossil" },
			{ "item_id": "protein",           "weight": 25, "kind": "vitamin" },
			{ "item_id": "kelpsy_berry",      "weight": 25, "kind": "berry" },
		],
		"hidden_items": [
			{ "item_id": "amber_heart",           "weight": 30, "kind": "relic" },
			{ "item_id": "tectonic_plate_fossil", "weight": 25, "kind": "fossil" },
			{ "item_id": "hp_up",                 "weight": 25, "kind": "vitamin" },
			{ "item_id": "pomeg_berry",           "weight": 20, "kind": "berry" },
		],
	},
	"grotto_jurassic_canopy": {
		"display_name": "Jurassic Canopy Hollow",
		"era": "Jurassic",
		"habitat_id": "sunlit_canopy",
		"level_range": Vector2i(24, 34),
		"rare_creatures": [
			{ "species_id": "cycylo",  "weight": 45, "guaranteed_hidden_ability": true, "hidden_ability": "grassy_surge", "bonus_egg_or_tutor_move": "bullet_seed" },
			{ "species_id": "verdalo", "weight": 35, "guaranteed_hidden_ability": true, "hidden_ability": "skill_link", "bonus_egg_or_tutor_move": "bullet_seed" },
			{ "species_id": "finnyx",  "weight": 20, "guaranteed_hidden_ability": true, "hidden_ability": "drizzle", "bonus_egg_or_tutor_move": "aura_sphere" },
		],
		"visible_items": [
			{ "item_id": "chrono_capacitor",    "weight": 25, "kind": "relic" },
			{ "item_id": "basalt_crest_fossil", "weight": 25, "kind": "fossil" },
			{ "item_id": "iron",                "weight": 25, "kind": "vitamin" },
			{ "item_id": "qualot_berry",        "weight": 25, "kind": "berry" },
		],
		"hidden_items": [
			{ "item_id": "resonance_amp",     "weight": 30, "kind": "relic" },
			{ "item_id": "storm_wing_fossil", "weight": 25, "kind": "fossil" },
			{ "item_id": "carbos",            "weight": 25, "kind": "vitamin" },
			{ "item_id": "tamato_berry",      "weight": 20, "kind": "berry" },
		],
	},
	"grotto_cretaceous_rift": {
		"display_name": "Cretaceous Rift Hollow",
		"era": "Cretaceous",
		"habitat_id": "obsidian_peak",
		"level_range": Vector2i(38, 52),
		"rare_creatures": [
			{ "species_id": "tidalyx", "weight": 40, "guaranteed_hidden_ability": true, "hidden_ability": "swift_swim", "bonus_egg_or_tutor_move": "hyper_voice" },
			{ "species_id": "pyrodon", "weight": 35, "guaranteed_hidden_ability": true, "hidden_ability": "magic_guard", "bonus_egg_or_tutor_move": "draco_meteor" },
			{ "species_id": "verdalo", "weight": 25, "guaranteed_hidden_ability": true, "hidden_ability": "skill_link", "bonus_egg_or_tutor_move": "rock_blast" },
		],
		"visible_items": [
			{ "item_id": "resonance_amp",     "weight": 25, "kind": "relic" },
			{ "item_id": "storm_wing_fossil", "weight": 25, "kind": "fossil" },
			{ "item_id": "calcium",           "weight": 25, "kind": "vitamin" },
			{ "item_id": "hondew_berry",      "weight": 25, "kind": "berry" },
		],
		"hidden_items": [
			{ "item_id": "primal_fang",           "weight": 25, "kind": "relic" },
			{ "item_id": "tectonic_plate_fossil", "weight": 25, "kind": "fossil" },
			{ "item_id": "zinc",                  "weight": 25, "kind": "vitamin" },
			{ "item_id": "grepa_berry",           "weight": 25, "kind": "berry" },
		],
	},
}
const WHITE_OUT_PENALTY_RATE: float = 0.10
const LUCKY_EGG_EXP_MULT: float = 1.5
const MAX_LEVEL: int = 100
const MAX_MOVES: int = 4
const MAX_PARTY_SIZE: int = 6
const MAX_SPIKES_LAYERS: int = 3
const MAX_TOXIC_SPIKES_LAYERS: int = 2
const BASE_SHINY_ODDS: int = 256
const MAX_EV_PER_STAT: int = 252
const MAX_TOTAL_EV: int = 510
const EV_STAT_KEYS: Array[String] = ["hp", "atk", "def", "sp_atk", "sp_def", "spd"]
const VITAMIN_EV_AMOUNT: int = 10

const VITAMINS: Dictionary = {
	"hp_up":   { "stat": "hp",     "label": "HP UP",   "short": "HP" },
	"protein": { "stat": "atk",    "label": "PROTEIN", "short": "ATK" },
	"iron":    { "stat": "def",    "label": "IRON",    "short": "DEF" },
	"calcium": { "stat": "sp_atk", "label": "CALCIUM", "short": "SPA" },
	"zinc":    { "stat": "sp_def", "label": "ZINC",    "short": "SPD" },
	"carbos":  { "stat": "spd",    "label": "CARBOS",  "short": "SPE" },
}

const EV_BERRY_REDUCTION: int = 10

const EV_BERRIES: Dictionary = {
	"pomeg_berry":  { "stat": "hp",     "label": "POMEG BERRY",  "short": "HP" },
	"kelpsy_berry": { "stat": "atk",    "label": "KELPSY BERRY", "short": "ATK" },
	"qualot_berry": { "stat": "def",    "label": "QUALOT BERRY", "short": "DEF" },
	"hondew_berry": { "stat": "sp_atk", "label": "HONDEW BERRY", "short": "SPA" },
	"grepa_berry":  { "stat": "sp_def", "label": "GREPA BERRY",  "short": "SPD" },
	"tamato_berry": { "stat": "spd",    "label": "TAMATO BERRY", "short": "SPE" },
}

const SPECIES_EV_YIELDS: Dictionary = {
	"kindlony":          { "sp_atk": 1 },
	"pyrodon":           { "sp_atk": 2 },
	"finnyx":            { "hp": 1 },
	"tidalyx":           { "hp": 2 },
	"cycylo":            { "def": 1 },
	"verdalo":           { "def": 2 },
	"velorix":           { "spd": 2 },
	"ankylith":          { "def": 2 },
	"pteravolt":         { "sp_atk": 1, "spd": 1 },
	"tricerock":         { "atk": 1, "def": 1 },
	"spinosurge":        { "atk": 2 },
	"cryodon":           { "sp_def": 2 },
	"ignition_fossil":   { "sp_atk": 3 },
	"conduit_fossil":    { "spd": 3 },
	"extinction_fossil": { "atk": 3 },
}

enum Weather {
	NONE,
	SUN,
	RAIN,
	SANDSTORM,
	SNOW,
}

enum Terrain {
	NONE,
	ELECTRIC,
	GRASSY,
	PSYCHIC,
	MISTY,
}

const NATURES: Dictionary = {
	"hardy":   { "up": "",       "down": "" },
	"lonely":  { "up": "atk",    "down": "def" },
	"brave":   { "up": "atk",    "down": "spd" },
	"adamant": { "up": "atk",    "down": "sp_atk" },
	"naughty": { "up": "atk",    "down": "sp_def" },
	"bold":    { "up": "def",    "down": "atk" },
	"docile":  { "up": "",       "down": "" },
	"relaxed": { "up": "def",    "down": "spd" },
	"impish":  { "up": "def",    "down": "sp_atk" },
	"lax":     { "up": "def",    "down": "sp_def" },
	"timid":   { "up": "spd",    "down": "atk" },
	"hasty":   { "up": "spd",    "down": "def" },
	"serious": { "up": "",       "down": "" },
	"jolly":   { "up": "spd",    "down": "sp_atk" },
	"naive":   { "up": "spd",    "down": "sp_def" },
	"modest":  { "up": "sp_atk", "down": "atk" },
	"mild":    { "up": "sp_atk", "down": "def" },
	"quiet":   { "up": "sp_atk", "down": "spd" },
	"bashful": { "up": "",       "down": "" },
	"rash":    { "up": "sp_atk", "down": "sp_def" },
	"calm":    { "up": "sp_def", "down": "atk" },
	"gentle":  { "up": "sp_def", "down": "def" },
	"sassy":   { "up": "sp_def", "down": "spd" },
	"careful": { "up": "sp_def", "down": "sp_atk" },
	"quirky":  { "up": "",       "down": "" },
}

const PALEODEX_CATALOG: Array[Dictionary] = [
	{
		"id": "kindlony",
		"dex_no": 1,
		"name": "Kindlony",
		"types": ["Fire"],
		"base_stats": { "hp": 52, "atk": 60, "def": 48, "sp_atk": 64, "sp_def": 48, "spd": 58 },
		"blurb": "A volcanic hatchling whose tail embers flare brighter before a sprint.",
	},
	{
		"id": "pyrodon",
		"dex_no": 2,
		"name": "Pyrodon",
		"types": ["Fire"],
		"base_stats": { "hp": 78, "atk": 84, "def": 68, "sp_atk": 88, "sp_def": 68, "spd": 80 },
		"blurb": "Superheats basalt plates along its spine to cleave through caldera rock.",
	},
	{
		"id": "finnyx",
		"dex_no": 3,
		"name": "Finnyx",
		"types": ["Water"],
		"base_stats": { "hp": 56, "atk": 50, "def": 54, "sp_atk": 60, "sp_def": 56, "spd": 48 },
		"blurb": "Glides across ancient tidepools using translucent, ribbon-like fins.",
	},
	{
		"id": "tidalyx",
		"dex_no": 4,
		"name": "Tidalyx",
		"types": ["Water"],
		"base_stats": { "hp": 82, "atk": 72, "def": 80, "sp_atk": 86, "sp_def": 82, "spd": 66 },
		"blurb": "Commands coastal currents with sweeping tail strokes that topple boulders.",
	},
	{
		"id": "cycylo",
		"dex_no": 5,
		"name": "Cycylo",
		"types": ["Grass"],
		"base_stats": { "hp": 58, "atk": 56, "def": 58, "sp_atk": 52, "sp_def": 54, "spd": 46 },
		"blurb": "Basks in fern canopies, storing sunlight inside its armored leaf frill.",
	},
	{
		"id": "verdalo",
		"dex_no": 6,
		"name": "Verdalo",
		"types": ["Grass"],
		"base_stats": { "hp": 85, "atk": 82, "def": 84, "sp_atk": 74, "sp_def": 78, "spd": 65 },
		"blurb": "Its dense frond crest absorbs heavy impacts while scattering razor leaves.",
	},
	{
		"id": "velorix",
		"dex_no": 7,
		"name": "Velorix",
		"types": ["Fire", "Dark"],
		"base_stats": { "hp": 68, "atk": 96, "def": 62, "sp_atk": 70, "sp_def": 64, "spd": 106 },
		"blurb": "A Triassic pack-hunter whose amber-edged claws flash with ember sparks at sprint speed.",
	},
	{
		"id": "ankylith",
		"dex_no": 8,
		"name": "Ankylith",
		"types": ["Rock", "Ground"],
		"base_stats": { "hp": 94, "atk": 92, "def": 116, "sp_atk": 48, "sp_def": 76, "spd": 42 },
		"blurb": "Encased in volcanic basalt osteoderms, it anchors itself to shatter incoming seismic pulses.",
	},
	{
		"id": "pteravolt",
		"dex_no": 9,
		"name": "Pteravolt",
		"types": ["Electric", "Flying"],
		"base_stats": { "hp": 72, "atk": 76, "def": 64, "sp_atk": 98, "sp_def": 74, "spd": 112 },
		"blurb": "Rides Jurassic storm-front updrafts, discharging synchronized lightning arcs from its wingtips.",
	},
	{
		"id": "tricerock",
		"dex_no": 10,
		"name": "Tricerock",
		"types": ["Rock", "Steel"],
		"base_stats": { "hp": 92, "atk": 102, "def": 112, "sp_atk": 52, "sp_def": 78, "spd": 54 },
		"blurb": "Its titanium-mineralized frill deflects magma surges and anchors front-line formations.",
	},
	{
		"id": "spinosurge",
		"dex_no": 11,
		"name": "Spinosurge",
		"types": ["Water", "Dragon"],
		"base_stats": { "hp": 90, "atk": 106, "def": 82, "sp_atk": 92, "sp_def": 80, "spd": 86 },
		"blurb": "Its dorsal hydro-sail channels Cretaceous currents into crushing dragonic rush attacks.",
	},
	{
		"id": "cryodon",
		"dex_no": 12,
		"name": "Cryodon",
		"types": ["Ice", "Steel"],
		"base_stats": { "hp": 86, "atk": 90, "def": 98, "sp_atk": 96, "sp_def": 88, "spd": 68 },
		"blurb": "Condenses sub-zero thermal mist along its frost-plated jaws to freeze battlefield hazards.",
	},
	{
		"id": "ignition_fossil",
		"dex_no": 13,
		"name": "Ignisaur Prime",
		"types": ["Fire", "Dragon"],
		"base_stats": { "hp": 102, "atk": 112, "def": 96, "sp_atk": 128, "sp_def": 94, "spd": 104 },
		"blurb": "Legendary Ignition Fossil of the Triassic Caldera. Its core burns with primordial mantle fire.",
	},
	{
		"id": "conduit_fossil",
		"dex_no": 14,
		"name": "Voltrax Prime",
		"types": ["Electric", "Steel"],
		"base_stats": { "hp": 96, "atk": 104, "def": 102, "sp_atk": 124, "sp_def": 98, "spd": 116 },
		"blurb": "Legendary Conduit Fossil of the Jurassic Canopy. Orchestrates storm-glass lightning networks.",
	},
	{
		"id": "extinction_fossil",
		"dex_no": 15,
		"name": "K-Pg Apex",
		"types": ["Dragon", "Dark"],
		"base_stats": { "hp": 112, "atk": 130, "def": 106, "sp_atk": 122, "sp_def": 102, "spd": 108 },
		"blurb": "Legendary Extinction Fossil forged at the K-Pg Crater. Holds cataclysmic meteoric resonance.",
	},
]

const SPECIES_BASE_DATA: Dictionary = {
	"kindlony": {
		"display_name": "Kindlony",
		"types": ["Fire"],
		"base_stats": { "hp": 52, "atk": 60, "def": 48, "sp_atk": 64, "sp_def": 48, "spd": 58 },
	},
	"pyrodon": {
		"display_name": "Pyrodon",
		"types": ["Fire"],
		"base_stats": { "hp": 78, "atk": 84, "def": 68, "sp_atk": 88, "sp_def": 68, "spd": 80 },
	},
	"finnyx": {
		"display_name": "Finnyx",
		"types": ["Water"],
		"base_stats": { "hp": 56, "atk": 50, "def": 54, "sp_atk": 60, "sp_def": 56, "spd": 48 },
	},
	"tidalyx": {
		"display_name": "Tidalyx",
		"types": ["Water"],
		"base_stats": { "hp": 82, "atk": 72, "def": 80, "sp_atk": 86, "sp_def": 82, "spd": 66 },
	},
	"cycylo": {
		"display_name": "Cycylo",
		"types": ["Grass"],
		"base_stats": { "hp": 58, "atk": 56, "def": 58, "sp_atk": 52, "sp_def": 54, "spd": 46 },
	},
	"verdalo": {
		"display_name": "Verdalo",
		"types": ["Grass"],
		"base_stats": { "hp": 85, "atk": 82, "def": 84, "sp_atk": 74, "sp_def": 78, "spd": 65 },
	},
	"velorix": {
		"display_name": "Velorix",
		"types": ["Fire", "Dark"],
		"base_stats": { "hp": 68, "atk": 96, "def": 62, "sp_atk": 70, "sp_def": 64, "spd": 106 },
	},
	"ankylith": {
		"display_name": "Ankylith",
		"types": ["Rock", "Ground"],
		"base_stats": { "hp": 94, "atk": 92, "def": 116, "sp_atk": 48, "sp_def": 76, "spd": 42 },
	},
	"pteravolt": {
		"display_name": "Pteravolt",
		"types": ["Electric", "Flying"],
		"base_stats": { "hp": 72, "atk": 76, "def": 64, "sp_atk": 98, "sp_def": 74, "spd": 112 },
	},
	"tricerock": {
		"display_name": "Tricerock",
		"types": ["Rock", "Steel"],
		"base_stats": { "hp": 92, "atk": 102, "def": 112, "sp_atk": 52, "sp_def": 78, "spd": 54 },
	},
	"spinosurge": {
		"display_name": "Spinosurge",
		"types": ["Water", "Dragon"],
		"base_stats": { "hp": 90, "atk": 106, "def": 82, "sp_atk": 92, "sp_def": 80, "spd": 86 },
	},
	"cryodon": {
		"display_name": "Cryodon",
		"types": ["Ice", "Steel"],
		"base_stats": { "hp": 86, "atk": 90, "def": 98, "sp_atk": 96, "sp_def": 88, "spd": 68 },
	},
	"ignition_fossil": {
		"display_name": "Ignisaur Prime",
		"types": ["Fire", "Dragon"],
		"base_stats": { "hp": 102, "atk": 112, "def": 96, "sp_atk": 128, "sp_def": 94, "spd": 104 },
	},
	"conduit_fossil": {
		"display_name": "Voltrax Prime",
		"types": ["Electric", "Steel"],
		"base_stats": { "hp": 96, "atk": 104, "def": 102, "sp_atk": 124, "sp_def": 98, "spd": 116 },
	},
	"extinction_fossil": {
		"display_name": "K-Pg Apex",
		"types": ["Dragon", "Dark"],
		"base_stats": { "hp": 112, "atk": 130, "def": 106, "sp_atk": 122, "sp_def": 102, "spd": 108 },
	},
}

# Map species_id -> Array of { "level": int, "move_id": String } sorted by level
const SPECIES_LEARNSETS: Dictionary = {
	"kindlony": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "leer" },
		{ "level": 4,  "move_id": "ember" },
		{ "level": 7,  "move_id": "quick_attack" },
		{ "level": 10, "move_id": "flame_charge" },
		{ "level": 13, "move_id": "will_o_wisp" },
		{ "level": 16, "move_id": "focus_energy" },
		{ "level": 19, "move_id": "slash" },
		{ "level": 24, "move_id": "flamethrower" },
		{ "level": 28, "move_id": "sunny_day" },
		{ "level": 34, "move_id": "fire_blast" },
	],
	"pyrodon": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "ember" },
		{ "level": 1,  "move_id": "flame_charge" },
		{ "level": 16, "move_id": "dragon_claw" },
		{ "level": 20, "move_id": "slash" },
		{ "level": 25, "move_id": "flamethrower" },
		{ "level": 30, "move_id": "earth_power" },
		{ "level": 35, "move_id": "nasty_plot" },
		{ "level": 42, "move_id": "flare_blitz" },
		{ "level": 48, "move_id": "fire_blast" },
	],
	"finnyx": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "growl" },
		{ "level": 4,  "move_id": "water_gun" },
		{ "level": 7,  "move_id": "aqua_jet" },
		{ "level": 10, "move_id": "mud_shot" },
		{ "level": 13, "move_id": "rapid_spin" },
		{ "level": 17, "move_id": "scald" },
		{ "level": 21, "move_id": "rain_dance" },
		{ "level": 26, "move_id": "surf" },
		{ "level": 32, "move_id": "ice_beam" },
		{ "level": 38, "move_id": "hydro_pump" },
	],
	"tidalyx": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "water_gun" },
		{ "level": 1,  "move_id": "aqua_jet" },
		{ "level": 16, "move_id": "scald" },
		{ "level": 22, "move_id": "rain_dance" },
		{ "level": 26, "move_id": "calm_mind" },
		{ "level": 30, "move_id": "surf" },
		{ "level": 35, "move_id": "ice_beam" },
		{ "level": 40, "move_id": "recover" },
		{ "level": 46, "move_id": "hydro_pump" },
	],
	"cycylo": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "growl" },
		{ "level": 4,  "move_id": "vine_whip" },
		{ "level": 8,  "move_id": "synthesis" },
		{ "level": 12, "move_id": "grassy_terrain" },
		{ "level": 16, "move_id": "leaf_blade" },
		{ "level": 20, "move_id": "iron_defense" },
		{ "level": 25, "move_id": "giga_drain" },
		{ "level": 30, "move_id": "body_slam" },
		{ "level": 36, "move_id": "wood_hammer" },
	],
	"verdalo": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "vine_whip" },
		{ "level": 1,  "move_id": "synthesis" },
		{ "level": 16, "move_id": "leaf_blade" },
		{ "level": 22, "move_id": "rock_slide" },
		{ "level": 27, "move_id": "swords_dance" },
		{ "level": 32, "move_id": "giga_drain" },
		{ "level": 38, "move_id": "earthquake" },
		{ "level": 44, "move_id": "wood_hammer" },
		{ "level": 50, "move_id": "solar_beam" },
	],
	"velorix": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "quick_attack" },
		{ "level": 6,  "move_id": "bite" },
		{ "level": 11, "move_id": "flame_charge" },
		{ "level": 16, "move_id": "slash" },
		{ "level": 22, "move_id": "u_turn" },
		{ "level": 28, "move_id": "crunch" },
		{ "level": 34, "move_id": "taunt" },
		{ "level": 40, "move_id": "knock_off" },
		{ "level": 48, "move_id": "flare_blitz" },
	],
	"ankylith": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "rock_throw" },
		{ "level": 8,  "move_id": "iron_defense" },
		{ "level": 13, "move_id": "mud_shot" },
		{ "level": 18, "move_id": "rock_blast" },
		{ "level": 24, "move_id": "stealth_rock" },
		{ "level": 30, "move_id": "rock_slide" },
		{ "level": 36, "move_id": "body_slam" },
		{ "level": 42, "move_id": "earthquake" },
		{ "level": 50, "move_id": "stone_edge" },
	],
	"pteravolt": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "thunder_shock" },
		{ "level": 9,  "move_id": "aerial_ace" },
		{ "level": 15, "move_id": "thunder_wave" },
		{ "level": 21, "move_id": "volt_switch" },
		{ "level": 27, "move_id": "air_slash" },
		{ "level": 33, "move_id": "roost" },
		{ "level": 39, "move_id": "thunderbolt" },
		{ "level": 46, "move_id": "hurricane" },
		{ "level": 52, "move_id": "brave_bird" },
	],
	"tricerock": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "rock_throw" },
		{ "level": 10, "move_id": "iron_defense" },
		{ "level": 16, "move_id": "rock_blast" },
		{ "level": 22, "move_id": "protect" },
		{ "level": 28, "move_id": "iron_head" },
		{ "level": 34, "move_id": "rock_slide" },
		{ "level": 40, "move_id": "stealth_rock" },
		{ "level": 46, "move_id": "earthquake" },
		{ "level": 52, "move_id": "stone_edge" },
	],
	"spinosurge": [
		{ "level": 1,  "move_id": "water_gun" },
		{ "level": 1,  "move_id": "aqua_jet" },
		{ "level": 10, "move_id": "bite" },
		{ "level": 18, "move_id": "scald" },
		{ "level": 24, "move_id": "dragon_claw" },
		{ "level": 30, "move_id": "rain_dance" },
		{ "level": 36, "move_id": "surf" },
		{ "level": 42, "move_id": "dragon_pulse" },
		{ "level": 48, "move_id": "crunch" },
		{ "level": 54, "move_id": "hydro_pump" },
		{ "level": 60, "move_id": "outrage" },
	],
	"cryodon": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "ice_shard" },
		{ "level": 10, "move_id": "iron_defense" },
		{ "level": 18, "move_id": "icicle_spear" },
		{ "level": 26, "move_id": "haze" },
		{ "level": 32, "move_id": "flash_cannon" },
		{ "level": 38, "move_id": "ice_beam" },
		{ "level": 44, "move_id": "iron_head" },
		{ "level": 50, "move_id": "icicle_crash" },
		{ "level": 58, "move_id": "blizzard" },
	],
	"ignition_fossil": [
		{ "level": 1,  "move_id": "ember" },
		{ "level": 1,  "move_id": "flame_charge" },
		{ "level": 15, "move_id": "dragon_claw" },
		{ "level": 25, "move_id": "hyper_voice" },
		{ "level": 32, "move_id": "flamethrower" },
		{ "level": 38, "move_id": "sunny_day" },
		{ "level": 45, "move_id": "earth_power" },
		{ "level": 52, "move_id": "dragon_pulse" },
		{ "level": 60, "move_id": "fire_blast" },
		{ "level": 68, "move_id": "draco_meteor" },
	],
	"conduit_fossil": [
		{ "level": 1,  "move_id": "thunder_shock" },
		{ "level": 1,  "move_id": "volt_switch" },
		{ "level": 18, "move_id": "flash_cannon" },
		{ "level": 28, "move_id": "electric_terrain" },
		{ "level": 35, "move_id": "taunt" },
		{ "level": 42, "move_id": "thunderbolt" },
		{ "level": 48, "move_id": "hyper_voice" },
		{ "level": 55, "move_id": "calm_mind" },
		{ "level": 62, "move_id": "meteor_mash" },
		{ "level": 70, "move_id": "thunder" },
	],
	"extinction_fossil": [
		{ "level": 1,  "move_id": "bite" },
		{ "level": 1,  "move_id": "dragon_claw" },
		{ "level": 20, "move_id": "dark_pulse" },
		{ "level": 30, "move_id": "haze" },
		{ "level": 38, "move_id": "rock_slide" },
		{ "level": 46, "move_id": "perish_song" },
		{ "level": 54, "move_id": "dragon_pulse" },
		{ "level": 62, "move_id": "earthquake" },
		{ "level": 70, "move_id": "precipice_blades" },
		{ "level": 76, "move_id": "draco_meteor" },
	],
}

const SPECIES_EVOLUTIONS: Dictionary = {
	"kindlony": {
		"level": 16,
		"into": "pyrodon",
		"display_name": "Pyrodon",
		"base_stats": { "hp": 78, "atk": 84, "def": 68, "sp_atk": 88, "sp_def": 68, "spd": 80 },
	},
	"finnyx": {
		"level": 16,
		"into": "tidalyx",
		"display_name": "Tidalyx",
		"base_stats": { "hp": 82, "atk": 72, "def": 80, "sp_atk": 86, "sp_def": 82, "spd": 66 },
	},
	"cycylo": {
		"level": 16,
		"into": "verdalo",
		"display_name": "Verdalo",
		"base_stats": { "hp": 85, "atk": 82, "def": 84, "sp_atk": 74, "sp_def": 78, "spd": 65 },
	},
}

# Overworld Habitat Encounter Tables: zone_id -> pool, level ranges, weights & weather odds
const HABITAT_ENCOUNTERS: Dictionary = {
	"fernhollow_camp": {
		"display_name": "Fernhollow Camp",
		"arena_theme": "forest",
		"weather_odds": { Weather.NONE: 75, Weather.SUN: 15, Weather.RAIN: 10 },
		"pool": [
			{ "species_id": "cycylo",   "min_lvl": 3, "max_lvl": 5, "weight": 45 },
			{ "species_id": "finnyx",   "min_lvl": 3, "max_lvl": 5, "weight": 30 },
			{ "species_id": "kindlony", "min_lvl": 3, "max_lvl": 5, "weight": 25 },
		],
	},
	"cycad_trail": {
		"display_name": "Route 19 — Cycad Trail",
		"arena_theme": "forest",
		"weather_odds": { Weather.NONE: 60, Weather.SUN: 25, Weather.RAIN: 15 },
		"pool": [
			{ "species_id": "cycylo",   "min_lvl": 5, "max_lvl": 9,  "weight": 45 },
			{ "species_id": "kindlony", "min_lvl": 5, "max_lvl": 9,  "weight": 35 },
			{ "species_id": "finnyx",   "min_lvl": 6, "max_lvl": 10, "weight": 20 },
		],
	},
	"amber_marsh": {
		"display_name": "Amber Marsh",
		"arena_theme": "marsh",
		"weather_odds": { Weather.RAIN: 55, Weather.NONE: 45 },
		"pool": [
			{ "species_id": "finnyx",   "min_lvl": 10, "max_lvl": 15, "weight": 45 },
			{ "species_id": "cycylo",   "min_lvl": 10, "max_lvl": 15, "weight": 40 },
			{ "species_id": "tidalyx",  "min_lvl": 16, "max_lvl": 18, "weight": 15 },
		],
	},
	"tidepool_coast": {
		"display_name": "Tidepool Coast",
		"arena_theme": "coastal",
		"weather_odds": { Weather.RAIN: 45, Weather.SUN: 25, Weather.NONE: 30 },
		"pool": [
			{ "species_id": "finnyx",   "min_lvl": 14, "max_lvl": 19, "weight": 50 },
			{ "species_id": "tidalyx",  "min_lvl": 18, "max_lvl": 24, "weight": 35 },
			{ "species_id": "cycylo",   "min_lvl": 15, "max_lvl": 20, "weight": 15 },
		],
	},
	"sunlit_canopy": {
		"display_name": "Sunlit Canopy",
		"arena_theme": "forest",
		"weather_odds": { Weather.SUN: 55, Weather.NONE: 45 },
		"pool": [
			{ "species_id": "cycylo",   "min_lvl": 16, "max_lvl": 22, "weight": 40 },
			{ "species_id": "verdalo",  "min_lvl": 20, "max_lvl": 26, "weight": 35 },
			{ "species_id": "kindlony", "min_lvl": 18, "max_lvl": 23, "weight": 25 },
		],
	},
	"basalt_caldera": {
		"display_name": "Basalt Caldera",
		"arena_theme": "volcanic",
		"weather_odds": { Weather.SUN: 50, Weather.SANDSTORM: 35, Weather.NONE: 15 },
		"pool": [
			{ "species_id": "kindlony", "min_lvl": 22, "max_lvl": 28, "weight": 45 },
			{ "species_id": "pyrodon",  "min_lvl": 26, "max_lvl": 34, "weight": 45 },
			{ "species_id": "verdalo",  "min_lvl": 25, "max_lvl": 31, "weight": 10 },
		],
	},
	"obsidian_peak": {
		"display_name": "Obsidian Peak",
		"arena_theme": "ruins",
		"weather_odds": { Weather.SANDSTORM: 50, Weather.SUN: 25, Weather.RAIN: 25 },
		"pool": [
			{ "species_id": "pyrodon",  "min_lvl": 34, "max_lvl": 44, "weight": 35 },
			{ "species_id": "tidalyx",  "min_lvl": 34, "max_lvl": 44, "weight": 35 },
			{ "species_id": "verdalo",  "min_lvl": 34, "max_lvl": 44, "weight": 30 },
		],
	},
}

# Strongly typed 3-Act Storyline Flag Constants (Amber Syndicate & Project K-Pg)
class StoryFlags:
	# Act 1: Triassic Basin — Conduit Taps
	const ACT1_SYNDICATE_INTRO_SEEN := "act1_syndicate_intro_seen"
	const ACT1_KORR_RELAY_CLEARED := "act1_korr_relay_cleared"
	const ACT1_IGNITION_FOSSIL_RESOLVED := "act1_ignition_fossil_resolved"

	# Act 2: Jurassic Canopy — Forced Awakening
	const ACT2_HUB_LOCKDOWN_CLEARED := "act2_hub_lockdown_cleared"
	const ACT2_CONDUIT_FOSSIL_FREED := "act2_conduit_fossil_freed"
	const ACT2_VESPERA_REVEAL_SEEN := "act2_vespera_reveal_seen"
	const ACT2_TRICORE_LOG_FOUND := "act2_tricore_log_found"

	# Act 3: Cretaceous Storm — Project K-Pg Climax
	const ACT3_SPIRE_BREACHED := "act3_spire_breached"
	const ACT3_GAUNTLET_CLEARED := "act3_gauntlet_cleared"
	const ACT3_CHIMERA_DEFEATED := "act3_chimera_defeated"
	const ACT3_EXTINCTION_FOSSIL_RESOLVED := "act3_extinction_fossil_resolved"
	const PROJECT_KPG_STOPPED := "project_kpg_stopped"

	# Post-Game: Epoch Council Citadel & Tri-Core Protocol
	const EPOCH_COUNCIL_CLEARED := "epoch_council_cleared"
	const TRICORE_QUEST_STARTED := "tricore_quest_started"
	const TRICORE_VEX_DEFEATED := "tricore_vex_defeated"
	const TRICORE_SPLICER_UNLOCKED := "tricore_splicer_unlocked"

const VALID_LEGENDARY_STATES: Array[String] = ["unencountered", "calmed", "defeated", "caught", "captured"]

# Collectible Ancient Fossils & Primal/Tech Infusion Relics
const FOSSIL_CATALOG: Dictionary = {
	"amber_claw_fossil": {
		"display_name": "Amber Claw Fossil",
		"species_id": "pyrodon",
		"era": "Triassic",
		"accent_color": Color(1.0, 0.46, 0.18),
		"lore_blurb": "Encased raptor talon radiating dormant volcanic heat.",
	},
	"basalt_crest_fossil": {
		"display_name": "Basalt Crest Fossil",
		"species_id": "verdalo",
		"era": "Jurassic",
		"accent_color": Color(0.28, 0.92, 0.48),
		"lore_blurb": "Petroglyphic leaf-frill crest rich with ancient chlorophyll.",
	},
	"storm_wing_fossil": {
		"display_name": "Storm Wing Fossil",
		"species_id": "tidalyx",
		"era": "Jurassic",
		"accent_color": Color(0.18, 0.90, 1.0),
		"lore_blurb": "Hydro-charged fin spine crystallized beneath ancient reefs.",
	},
	"tectonic_plate_fossil": {
		"display_name": "Tectonic Plate Fossil",
		"species_id": "kindlony",
		"era": "Cretaceous",
		"accent_color": Color(1.0, 0.78, 0.24),
		"lore_blurb": "Dense caldera-forged armor plate pulsing with amber resonance.",
	},
	"raptor_amber_fossil": {
		"display_name": "Raptor Amber Fossil",
		"species_id": "velorix",
		"era": "Triassic",
		"accent_color": Color(1.0, 0.42, 0.24),
		"lore_blurb": "Razor talon sealed inside Triassic resin, humming with agile ember energy.",
	},
	"shield_basalt_fossil": {
		"display_name": "Shield Basalt Fossil",
		"species_id": "ankylith",
		"era": "Triassic",
		"accent_color": Color(0.84, 0.66, 0.36),
		"lore_blurb": "Mineralized osteoderm slab recovered from deep volcanic strata.",
	},
	"crest_storm_fossil": {
		"display_name": "Crest Storm Fossil",
		"species_id": "pteravolt",
		"era": "Jurassic",
		"accent_color": Color(0.98, 0.88, 0.24),
		"lore_blurb": "Hollow aerodynamic wing crest carrying residual storm-glass charge.",
	},
	"horn_iron_fossil": {
		"display_name": "Horn Iron Fossil",
		"species_id": "tricerock",
		"era": "Jurassic",
		"accent_color": Color(0.72, 0.78, 0.88),
		"lore_blurb": "Metallic tri-horn core fossilized beneath ancient tectonic ridges.",
	},
}

const TM_CATALOG: Dictionary = {
	"tm_rock_slide":    { "code": "TM01", "move_id": "rock_slide",    "price": 1500, "bp_cost": 8,  "min_trials": 0, "tag": "OFFENSE" },
	"tm_protect":       { "code": "TM02", "move_id": "protect",       "price": 1800, "bp_cost": 10, "min_trials": 0, "tag": "SHIELD" },
	"tm_volt_switch":   { "code": "TM03", "move_id": "volt_switch",   "price": 2000, "bp_cost": 12, "min_trials": 1, "tag": "PIVOT" },
	"tm_u_turn":        { "code": "TM04", "move_id": "u_turn",        "price": 2000, "bp_cost": 12, "min_trials": 1, "tag": "PIVOT" },
	"tm_bullet_seed":   { "code": "TM05", "move_id": "bullet_seed",   "price": 2000, "bp_cost": 12, "min_trials": 1, "tag": "MULTI-HIT" },
	"tm_leaf_blade":    { "code": "TM06", "move_id": "leaf_blade",    "price": 2200, "bp_cost": 12, "min_trials": 1, "tag": "HIGH CRIT" },
	"tm_taunt":         { "code": "TM07", "move_id": "taunt",         "price": 2200, "bp_cost": 14, "min_trials": 2, "tag": "DISRUPT" },
	"tm_haze":          { "code": "TM08", "move_id": "haze",          "price": 2200, "bp_cost": 14, "min_trials": 2, "tag": "RESET" },
	"tm_rock_blast":    { "code": "TM09", "move_id": "rock_blast",    "price": 2200, "bp_cost": 14, "min_trials": 2, "tag": "MULTI-HIT" },
	"tm_substitute":    { "code": "TM10", "move_id": "substitute",    "price": 2400, "bp_cost": 16, "min_trials": 2, "tag": "DECOY" },
	"tm_hyper_voice":   { "code": "TM11", "move_id": "hyper_voice",   "price": 2600, "bp_cost": 18, "min_trials": 3, "tag": "SOUND" },
	"tm_bug_buzz":      { "code": "TM12", "move_id": "bug_buzz",      "price": 2600, "bp_cost": 18, "min_trials": 3, "tag": "SOUND" },
	"tm_icicle_spear":  { "code": "TM13", "move_id": "icicle_spear",  "price": 2400, "bp_cost": 16, "min_trials": 3, "tag": "MULTI-HIT" },
	"tm_parting_shot":  { "code": "TM14", "move_id": "parting_shot",  "price": 2800, "bp_cost": 20, "min_trials": 4, "tag": "SOUND/PIVOT" },
	"tm_earthquake":    { "code": "TM15", "move_id": "earthquake",    "price": 3500, "bp_cost": 24, "min_trials": 4, "tag": "APEX POWER" },
	"tm_ice_beam":      { "code": "TM16", "move_id": "ice_beam",      "price": 4000, "bp_cost": 24, "min_trials": 2, "tag": "ARCADE PRIZE" },
	"tm_flamethrower":  { "code": "TM17", "move_id": "flamethrower",  "price": 4000, "bp_cost": 24, "min_trials": 2, "tag": "ARCADE PRIZE" },
	"tm_thunderbolt":   { "code": "TM18", "move_id": "thunderbolt",   "price": 4000, "bp_cost": 24, "min_trials": 2, "tag": "ARCADE PRIZE" },
	"tm_swords_dance":  { "code": "TM19", "move_id": "swords_dance",  "price": 3600, "bp_cost": 22, "min_trials": 1, "tag": "SETUP +2" },
}

const RECOVERY_ITEMS: Dictionary = {
	"potion":       { "display_name": "Potion",       "heal": 20,   "cure_status": false, "revive": false, "price": 200,  "desc": "Restores 20 HP to a conscious party creature." },
	"super_potion": { "display_name": "Super Potion", "heal": 60,   "cure_status": false, "revive": false, "price": 600,  "desc": "Restores 60 HP to a conscious party creature." },
	"hyper_potion": { "display_name": "Hyper Potion", "heal": 150,  "cure_status": false, "revive": false, "price": 1200, "desc": "Restores 150 HP to a conscious party creature." },
	"max_potion":   { "display_name": "Max Potion",   "heal": 9999, "cure_status": false, "revive": false, "price": 2200, "desc": "Fully restores HP to a conscious party creature." },
	"full_heal":    { "display_name": "Full Heal",    "heal": 0,    "cure_status": true,  "revive": false, "price": 500,  "desc": "Cures Burn, Poison, Paralysis, Freeze, or Sleep." },
	"full_restore": { "display_name": "Full Restore", "heal": 9999, "cure_status": true,  "revive": false, "price": 2800, "desc": "Fully restores HP and cures all status conditions." },
	"revive":       { "display_name": "Revive",       "heal": 0,    "cure_status": true,  "revive": true,  "revive_ratio": 0.5, "price": 1500, "desc": "Revives a fainted creature with 50% Max HP." },
	"max_revive":   { "display_name": "Max Revive",   "heal": 0,    "cure_status": true,  "revive": true,  "revive_ratio": 1.0, "price": 3200, "desc": "Revives a fainted creature with 100% Max HP." },
}

const EVOLUTION_RELICS: Dictionary = {
	"ember_relic":    { "display_name": "Ember Relic",    "species_id": "kindlony", "into": "pyrodon", "price": 2500, "bp_cost": 16, "desc": "Evolution Relic. Instantly evolves Kindlony into Pyrodon." },
	"tidal_relic":    { "display_name": "Tidal Relic",    "species_id": "finnyx",   "into": "tidalyx", "price": 2500, "bp_cost": 16, "desc": "Evolution Relic. Instantly evolves Finnyx into Tidalyx." },
	"canopy_relic":   { "display_name": "Canopy Relic",   "species_id": "cycylo",   "into": "verdalo", "price": 2500, "bp_cost": 16, "desc": "Evolution Relic. Instantly evolves Cycylo into Verdalo." },
	"amber_catalyst": { "display_name": "Amber Catalyst", "species_id": "*",        "into": "",        "price": 4000, "bp_cost": 24, "desc": "Universal Evolution Relic. Evolves any eligible creature immediately." },
}

const CATCH_ORBS_CATALOG: Dictionary = {
	"amber_orb":  { "display_name": "Amber Orb",  "price": 200,  "min_trials": 0, "desc": "Standard Paleo-Tech capture orb for Triassic wild creatures." },
	"great_orb":  { "display_name": "Great Orb",  "price": 600,  "min_trials": 1, "desc": "Reinforced storm-glass orb with 1.5x capture resonance." },
	"chrono_orb": { "display_name": "Chrono Orb", "price": 600,  "min_trials": 1, "desc": "High-resonance stasis orb with 1.5x catch stability." },
	"ultra_orb":  { "display_name": "Ultra Orb",  "price": 1200, "min_trials": 3, "desc": "High-output containment orb with 2.0x capture resonance." },
	"apex_orb":   { "display_name": "Apex Orb",   "price": 1200, "min_trials": 2, "desc": "Precision titanium orb tuned for strong evolved dinosaurs (2x rate)." },
	"dusk_orb":   { "display_name": "Hollow Orb", "price": 1000, "min_trials": 2, "desc": "Tuned for Amber Hollows & underground volcanic caverns." },
}

const HELD_RELIC_CATALOG: Dictionary = {
	"primal_fang":      { "display_name": "Primal Fang",      "price": 3200, "bp_cost": 20, "min_trials": 2, "desc": "+15% Crit & Attack burst + +20% Primal Charge gain." },
	"amber_heart":      { "display_name": "Amber Heart",      "price": 3400, "bp_cost": 22, "min_trials": 2, "desc": "Accelerates Primal Awakening charge rate by +45%." },
	"chrono_capacitor": { "display_name": "Chrono Capacitor", "price": 3600, "bp_cost": 24, "min_trials": 3, "desc": "Reduces real-time move cooldowns by 12% in arena combat." },
	"resonance_amp":    { "display_name": "Resonance Amp",    "price": 3600, "bp_cost": 24, "min_trials": 3, "desc": "+15% Sound-Based move power & longer Protect/Substitute." },
	"leftovers":        { "display_name": "Leftovers (Amber Siphon)",    "price": 3000, "bp_cost": 18, "min_trials": 2, "desc": "Restores 4% max HP every 4.0s in real time." },
	"focus_sash":       { "display_name": "Focus Sash",                  "price": 2800, "bp_cost": 16, "min_trials": 3, "desc": "Survives a lethal hit from 100% HP at 1 HP (restored after Tower/Dojo)." },
	"life_orb":         { "display_name": "Life Orb (Volatile Core)",    "price": 3400, "bp_cost": 24, "min_trials": 3, "desc": "+30% move damage at the cost of 8% max HP recoil per attack." },
	"choice_band":      { "display_name": "Choice Band",                 "price": 3400, "bp_cost": 24, "min_trials": 3, "desc": "1.4x Attack, locked to first move cast until bench-swap." },
	"choice_specs":     { "display_name": "Choice Specs",                "price": 3400, "bp_cost": 24, "min_trials": 3, "desc": "1.4x Sp. Atk, locked to first move cast until bench-swap." },
	"choice_scarf":     { "display_name": "Choice Scarf",                "price": 3400, "bp_cost": 24, "min_trials": 3, "desc": "1.35x Move Speed & Cooldown Recovery; locks into first move until swap." },
	"assault_vest":     { "display_name": "Assault Vest (Basalt Plate)", "price": 3000, "bp_cost": 20, "min_trials": 3, "desc": "1.45x Sp. Def while disabling non-damaging Status/Utility moves." },
	"rocky_helmet":     { "display_name": "Rocky Helmet (Spiked Carapace)", "price": 3000, "bp_cost": 20, "min_trials": 2, "desc": "Deals 12% max HP chip damage to melee attackers on contact." },
	"heavy_duty_boots": { "display_name": "Heavy-Duty Boots (Conduit Treads)", "price": 2600, "bp_cost": 16, "min_trials": 2, "desc": "Complete immunity to Stealth Rock, Spikes, Toxic Spikes, and Sticky Web." },
	"weakness_policy":  { "display_name": "Weakness Policy",  "price": 3200, "bp_cost": 20, "min_trials": 4, "desc": "Sharply boosts ATK & SP.ATK when struck by a super-effective hit." },
	"amulet_coin":      { "display_name": "Amulet Coin",      "price": 2500, "bp_cost": 16, "min_trials": 1, "desc": "Doubles battle prize money if the holder participates in battle." },
	"eviolite":         { "display_name": "Eviolite",         "price": 2200, "bp_cost": 16, "min_trials": 1, "desc": "Boosts Defense & Sp. Def by 1.5x if the holder can still evolve." },
	"heat_rock":        { "display_name": "Heat Rock",        "price": 1600, "bp_cost": 12, "min_trials": 1, "desc": "Extends Harsh Sunlight duration from Drought or Sunny Day to 24s." },
	"damp_rock":        { "display_name": "Damp Rock",        "price": 1600, "bp_cost": 12, "min_trials": 1, "desc": "Extends Heavy Rain duration from Drizzle or Rain Dance to 24s." },
	"smooth_rock":      { "display_name": "Smooth Rock",      "price": 1600, "bp_cost": 12, "min_trials": 1, "desc": "Extends Sandstorm duration from Sand Stream or Sandstorm to 24s." },
	"terrain_extender": { "display_name": "Terrain Extender", "price": 1800, "bp_cost": 14, "min_trials": 2, "desc": "Extends Electric, Grassy, Psychic, and Misty Terrain duration to 24s." },
	"clear_amulet":     { "display_name": "Clear Amulet",     "price": 1800, "bp_cost": 14, "min_trials": 2, "desc": "Prevents Intimidate and opponent moves from lowering stats." },
	"scope_lens":       { "display_name": "Scope Lens",       "price": 1800, "bp_cost": 14, "min_trials": 2, "desc": "Boosts the holder's Critical Hit stage by +1." },
	"razor_claw":       { "display_name": "Razor Claw",       "price": 1800, "bp_cost": 14, "min_trials": 2, "desc": "Boosts the holder's Critical Hit stage by +1." },
	"sitrus_berry":     { "display_name": "Sitrus Berry",     "price": 800,  "bp_cost": 6,  "min_trials": 0, "desc": "Automatically restores 25% max HP when holder drops to half HP." },
	"light_clay":       { "display_name": "Light Clay",       "price": 1800, "bp_cost": 12, "min_trials": 2, "desc": "Extends Reflect, Light Screen, and Aurora Veil duration on the field." },
	"lucky_egg":        { "display_name": "Lucky Egg",        "price": 4500, "bp_cost": 30, "min_trials": 4, "desc": "Grants 1.5x EXP from every battle victory." },
	"everstone":        { "display_name": "Everstone",        "price": 1200, "bp_cost": 8,  "min_trials": 0, "desc": "Prevents automatic level-up evolution and passes Nature in the Fossil Nursery." },
	"amber_anchor":     { "display_name": "Amber Anchor",     "price": 1800, "bp_cost": 12, "min_trials": 1, "desc": "Paleo-Tech Everstone relic: locks holder's Nature onto Fossil Nursery Eggs." },
	"destiny_knot":     { "display_name": "Destiny Knot",     "price": 2400, "bp_cost": 16, "min_trials": 1, "desc": "Passes 5 random IVs from parents to Eggs at the Fossil Nursery." },
	"conduit_knot":     { "display_name": "Conduit Knot",     "price": 2800, "bp_cost": 18, "min_trials": 2, "desc": "Paleo-Tech genetic relay: passes 5 random IVs from parents to Nursery Eggs." },
	"macho_brace":      { "display_name": "Macho Brace",      "price": 2000, "bp_cost": 12, "min_trials": 1, "desc": "Doubles Effort Values (EVs) earned from battle." },
	"shed_shell":       { "display_name": "Shed Shell",       "price": 1800, "bp_cost": 12, "min_trials": 1, "desc": "Allows switching out even against Shadow Tag, Arena Trap, or Mean Look." },
}

const RESEARCH_MILESTONES: Array[Dictionary] = [
	{
		"id": "dex_milestone_10",
		"category": "paleodex",
		"title": "Basin Field Catalog (10)",
		"description": "Register 10 distinct species as Caught in your Paleodex.",
		"target": 10,
		"reward_currency": 1500,
		"reward_bp": 0,
		"reward_items": { "ultra_orb": 5, "hp_up": 2 },
		"reward_label": "1,500G + 5x Ultra Orb + 2x HP Up",
	},
	{
		"id": "dex_milestone_25",
		"category": "paleodex",
		"title": "Mesozoic Survey (25)",
		"description": "Register 25 distinct species as Caught in your Paleodex.",
		"target": 25,
		"reward_currency": 2500,
		"reward_bp": 0,
		"reward_items": { "chrono_capacitor": 1, "carbos": 3 },
		"reward_label": "2,500G + Chrono Capacitor + 3x Carbos",
	},
	{
		"id": "dex_milestone_40",
		"category": "paleodex",
		"title": "Master Paleontologist (40)",
		"description": "Register 40 distinct species as Caught in your Paleodex.",
		"target": 40,
		"reward_currency": 4000,
		"reward_bp": 0,
		"reward_items": { "amber_catalyst": 2, "full_restore": 5 },
		"reward_label": "4,000G + 2x Amber Catalyst + 5x Full Restore",
	},
	{
		"id": "dex_milestone_full",
		"category": "paleodex",
		"title": "Full Basin Paleodex",
		"description": "Catch every species cataloged in the Triassic-Cretaceous Paleodex.",
		"target": -1, # Dynamic: PALEODEX_CATALOG.size()
		"reward_currency": 5000,
		"reward_bp": 25,
		"reward_items": { "shiny_charm": 1 },
		"reward_label": "SHINY CHARM + 5,000G + 25 BP",
	},
	{
		"id": "bounty_revive_3_fossils",
		"category": "bounty",
		"title": "Revival Matrix Pioneer",
		"description": "Revive 3 ancient fossils at Von Valencius's Revival Matrix.",
		"target": 3,
		"reward_currency": 2000,
		"reward_bp": 0,
		"reward_items": { "amber_heart": 1 },
		"reward_label": "2,000G + Amber Heart Relic",
	},
	{
		"id": "bounty_preserve_5_catches",
		"category": "bounty",
		"title": "Amber Preserve Ace",
		"description": "Capture 5 or more creatures in a single Amber Preserve expedition.",
		"target": 5,
		"reward_currency": 2000,
		"reward_bp": 0,
		"reward_items": { "primal_fang": 1 },
		"reward_label": "2,000G + Primal Fang Relic",
	},
	{
		"id": "bounty_discover_3_hollows",
		"category": "bounty",
		"title": "Amber Hollows Seeker",
		"description": "Discover 3 hidden Amber Hollows grottos across the Basin.",
		"target": 3,
		"reward_currency": 2500,
		"reward_bp": 0,
		"reward_items": { "resonance_amp": 1 },
		"reward_label": "2,500G + Resonance Amp Module",
	},
	{
		"id": "bounty_tower_10_wins",
		"category": "bounty",
		"title": "Battle Tower Veteran",
		"description": "Win 10 total bouts inside the Paleo-Tech Battle Tower.",
		"target": 10,
		"reward_currency": 0,
		"reward_bp": 25,
		"reward_items": { "tm_hyper_voice": 1 },
		"reward_label": "25 BP + TM11 Hyper Voice",
	},
]

const REVIVAL_RELIC_OPTIONS: Dictionary = {
	"primal_fang": {
		"display_name": "Primal Fang",
		"path": "primal",
		"accent_color": Color(1.0, 0.68, 0.20),
		"preview": "+15% Crit & Attack Burst on primal strikes",
	},
	"amber_heart": {
		"display_name": "Amber Heart",
		"path": "primal",
		"accent_color": Color(1.0, 0.52, 0.22),
		"preview": "Accelerates Primal Awakening resonance & survival",
	},
	"chrono_capacitor": {
		"display_name": "Chrono Capacitor",
		"path": "tech",
		"accent_color": Color(0.18, 0.92, 1.0),
		"preview": "-12% Move Cooldowns in real-time arena battles",
	},
	"resonance_amp": {
		"display_name": "Resonance Amp",
		"path": "tech",
		"accent_color": Color(0.32, 0.84, 1.0),
		"preview": "+15% Sound-Move power & stronger Protect/Substitute",
	},
}

# BW2 Counter-Clockwise Mesozoic Loop + Post-Game Fusion Archipelago Regional Map Registry
const WORLD_MAP_NODES: Array[Dictionary] = [
	{
		"zone_id": "basalt_haven",
		"region_id": "mesozoic_basin",
		"display_name": "Basalt Haven",
		"era": "Triassic",
		"map_pos": Vector2(0.16, 0.82),
		"scene_path": "res://scenes/overworld/basalt_haven.tscn",
		"fast_travel_spawn_id": "BasaltHavenSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "",
		"connected_ids": ["route_1"],
		"skybridge_ids": [],
		"facilities": ["LAB", "MED", "BOX"],
		"legendary_id": "",
		"legendary_required_flag": "",
		"description": "Home to Prof. Von Valencius's Paleo-Research Lab & Revival Matrix.",
	},
	{
		"zone_id": "route_1",
		"region_id": "mesozoic_basin",
		"display_name": "Route 1 — Cycad Trail",
		"era": "Triassic",
		"map_pos": Vector2(0.28, 0.84),
		"scene_path": "res://scenes/overworld/route_1.tscn",
		"fast_travel_spawn_id": "Route1Spawn",
		"can_fast_travel": false,
		"linked_trial_id": "",
		"connected_ids": ["basalt_haven", "sparkcrag_city"],
		"skybridge_ids": [],
		"facilities": ["GROTTO", "WILD"],
		"legendary_id": "",
		"legendary_required_flag": "",
		"description": "Multi-path Triassic trail hiding an Amber Hollow and cracked basalt shortcut.",
	},
	{
		"zone_id": "sparkcrag_city",
		"region_id": "mesozoic_basin",
		"display_name": "Sparkcrag City",
		"era": "Triassic",
		"map_pos": Vector2(0.46, 0.84),
		"scene_path": "res://scenes/overworld/sparkcrag_city.tscn",
		"fast_travel_spawn_id": "SparkcragSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "trial_01_taro",
		"connected_ids": ["route_1", "caldera_flats"],
		"skybridge_ids": [],
		"facilities": ["MED", "MART", "BOX", "TRIAL", "BOARD"],
		"legendary_id": "",
		"legendary_required_flag": "",
		"description": "First Paleo-Tech hub hosting Warden Taro's Trial 1 Arena & Research Board.",
	},
	{
		"zone_id": "caldera_flats",
		"region_id": "mesozoic_basin",
		"display_name": "Caldera Flats & Obsidian Spire",
		"era": "Triassic",
		"map_pos": Vector2(0.76, 0.76),
		"scene_path": "res://scenes/overworld/caldera_flats.tscn",
		"fast_travel_spawn_id": "CalderaFlatsSpawn",
		"can_fast_travel": false,
		"linked_trial_id": "trial_02_mirei",
		"connected_ids": ["sparkcrag_city", "amberlink_hub"],
		"skybridge_ids": ["amberlink_hub"],
		"facilities": ["TRIAL"],
		"legendary_id": "ignition_fossil",
		"legendary_required_flag": "act1_korr_relay_cleared",
		"description": "Volcanic basin hosting Trial 2, Admin Korr's relay, and the Ignition Fossil.",
	},
	{
		"zone_id": "amberlink_hub",
		"region_id": "mesozoic_basin",
		"display_name": "Amberlink Hub",
		"era": "Jurassic",
		"map_pos": Vector2(0.84, 0.48),
		"scene_path": "res://scenes/overworld/amberlink_hub.tscn",
		"fast_travel_spawn_id": "AmberlinkHubSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "trial_03_garrick",
		"connected_ids": ["caldera_flats", "fernwood_canopy"],
		"skybridge_ids": ["caldera_flats"],
		"facilities": ["MED", "MART", "ARCADE", "TRIAL", "FERRY", "EXPEDITION"],
		"legendary_id": "",
		"legendary_required_flag": "",
		"description": "Central Jurassic metropolis with The Amber Arcade, Trial 3, Expeditions & Fusion Ferry.",
	},
	{
		"zone_id": "fernwood_canopy",
		"region_id": "mesozoic_basin",
		"display_name": "Canopy Basin",
		"era": "Jurassic",
		"map_pos": Vector2(0.68, 0.22),
		"scene_path": "res://scenes/overworld/canopy_basin.tscn",
		"fast_travel_spawn_id": "FernwoodSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "trial_05_yara",
		"connected_ids": ["amberlink_hub", "storm_glass_lattice"],
		"skybridge_ids": ["storm_glass_lattice"],
		"facilities": ["PRESERVE", "TRIAL", "GROTTO"],
		"legendary_id": "conduit_fossil",
		"legendary_required_flag": "act2_hub_lockdown_cleared",
		"description": "Jurassic wetlands housing The Amber Preserve, Trials 4–5, Admin Sera & Conduit Fossil.",
	},
	{
		"zone_id": "storm_glass_lattice",
		"region_id": "mesozoic_basin",
		"display_name": "Stormcrest Highlands",
		"era": "Cretaceous",
		"map_pos": Vector2(0.38, 0.20),
		"scene_path": "res://scenes/overworld/stormcrest_highlands.tscn",
		"fast_travel_spawn_id": "StormGlassSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "trial_06_cael",
		"connected_ids": ["fernwood_canopy", "kpg_central_spire"],
		"skybridge_ids": ["fernwood_canopy", "kpg_central_spire"],
		"facilities": ["MED", "TRIAL", "GROTTO"],
		"legendary_id": "extinction_fossil",
		"legendary_required_flag": "act3_spire_breached",
		"description": "Cretaceous cliff rails hosting Trials 6–7, Director Vespera's Project K-Pg & Extinction Fossil.",
	},
	{
		"zone_id": "kpg_central_spire",
		"region_id": "mesozoic_basin",
		"display_name": "Drakeperch Summit",
		"era": "Cretaceous",
		"map_pos": Vector2(0.24, 0.44),
		"scene_path": "res://scenes/overworld/drakeperch_summit.tscn",
		"fast_travel_spawn_id": "CentralSpireSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "trial_08_draka",
		"connected_ids": ["storm_glass_lattice", "epoch_citadel"],
		"skybridge_ids": ["storm_glass_lattice", "epoch_citadel"],
		"facilities": ["MED", "MART", "TRIAL", "TOWER", "DOJO"],
		"legendary_id": "",
		"legendary_required_flag": "",
		"description": "Final Cretaceous gauntlet with Trial 8, Battle Tower, Battle Dojo & Epoch Skybridge.",
	},
	{
		"zone_id": "epoch_citadel",
		"region_id": "mesozoic_basin",
		"display_name": "Epoch Citadel Approach",
		"era": "Endgame",
		"map_pos": Vector2(0.14, 0.20),
		"scene_path": "res://scenes/overworld/epoch_citadel_approach.tscn",
		"fast_travel_spawn_id": "EpochCitadelSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "",
		"connected_ids": ["kpg_central_spire"],
		"skybridge_ids": ["kpg_central_spire"],
		"facilities": ["MED", "MART", "CITADEL"],
		"legendary_id": "",
		"legendary_required_flag": "",
		"description": "Grand storm-glass causeway leading directly into the Epoch Council & Champion Vex.",
	},
	# --- Post-Game Second Region: The Fusion Archipelago (7 Islands, Lv. 65-95) ---
	{
		"zone_id": "splice_port",
		"region_id": "fusion_region",
		"display_name": "Splice Port",
		"era": "Post-Game",
		"map_pos": Vector2(0.18, 0.78),
		"scene_path": "res://scenes/overworld/fusion_splice_port.tscn",
		"fast_travel_spawn_id": "SplicePortSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "",
		"connected_ids": ["prism_shoreline", "helix_atoll"],
		"skybridge_ids": [],
		"facilities": ["FERRY", "CRUCIBLE", "MED", "MART", "EXPEDITION"],
		"legendary_id": "",
		"legendary_required_flag": "",
		"description": "Fusion Archipelago arrival dock housing the Grand Fusion Lab & Amber Splicer.",
	},
	{
		"zone_id": "prism_shoreline",
		"region_id": "fusion_region",
		"display_name": "Coral Atoll",
		"era": "Post-Game",
		"map_pos": Vector2(0.46, 0.84),
		"scene_path": "res://scenes/overworld/fusion_coral_atoll.tscn",
		"fast_travel_spawn_id": "PrismShorelineSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "",
		"connected_ids": ["splice_port", "caldera_arch", "glacier_vault"],
		"skybridge_ids": [],
		"facilities": ["DIVE", "SHRINE #1"],
		"legendary_id": "sanctuary_glacier_vault",
		"legendary_required_flag": "fusion_region_unlocked",
		"description": "Coastal fusion island with deep-water dive spots and Legendary Sanctuary Shrine #1.",
	},
	{
		"zone_id": "caldera_arch",
		"region_id": "fusion_region",
		"display_name": "Basalt Isles",
		"era": "Post-Game",
		"map_pos": Vector2(0.78, 0.74),
		"scene_path": "res://scenes/overworld/fusion_basalt_isles.tscn",
		"fast_travel_spawn_id": "CalderaArchSpawn",
		"can_fast_travel": false,
		"linked_trial_id": "",
		"connected_ids": ["prism_shoreline", "umbra_crypt"],
		"skybridge_ids": ["umbra_crypt"],
		"facilities": ["OUTBREAK", "SHRINE #2"],
		"legendary_id": "sanctuary_caldera_arch",
		"legendary_required_flag": "fusion_region_unlocked",
		"description": "Volcanic archipelago with breakable basalt caves, Rift Outbreaks & Shrine #2.",
	},
	{
		"zone_id": "helix_atoll",
		"region_id": "fusion_region",
		"display_name": "Verdant Hollow",
		"era": "Post-Game",
		"map_pos": Vector2(0.20, 0.44),
		"scene_path": "res://scenes/overworld/fusion_verdant_hollow.tscn",
		"fast_travel_spawn_id": "HelixAtollSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "",
		"connected_ids": ["splice_port", "glacier_vault", "apex_distortion_spire"],
		"skybridge_ids": ["apex_distortion_spire"],
		"facilities": ["MED", "GROTTO", "CRUCIBLE", "SHRINE #3"],
		"legendary_id": "sanctuary_helix_atoll",
		"legendary_required_flag": "fusion_region_unlocked",
		"description": "Overgrown sanctuary island with Hidden Grotto, rare ported Pokémon & Shrine #3.",
	},
	{
		"zone_id": "umbra_crypt",
		"region_id": "fusion_region",
		"display_name": "Conduit Spire",
		"era": "Post-Game",
		"map_pos": Vector2(0.82, 0.40),
		"scene_path": "res://scenes/overworld/fusion_conduit_spire.tscn",
		"fast_travel_spawn_id": "UmbraCryptSpawn",
		"can_fast_travel": false,
		"linked_trial_id": "",
		"connected_ids": ["caldera_arch", "glacier_vault", "apex_distortion_spire"],
		"skybridge_ids": ["apex_distortion_spire"],
		"facilities": ["DISTORTION 5%", "SHRINE #4"],
		"legendary_id": "sanctuary_umbra_crypt",
		"legendary_required_flag": "fusion_region_unlocked",
		"description": "Storm-glass tech island with Grapple puzzles, Ace Trainers & Astral Shrine #4.",
	},
	{
		"zone_id": "glacier_vault",
		"region_id": "fusion_region",
		"display_name": "Abyssal Trench",
		"era": "Post-Game",
		"map_pos": Vector2(0.50, 0.50),
		"scene_path": "res://scenes/overworld/fusion_abyssal_trench.tscn",
		"fast_travel_spawn_id": "GlacierVaultSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "",
		"connected_ids": ["prism_shoreline", "helix_atoll", "umbra_crypt", "apex_distortion_spire"],
		"skybridge_ids": ["apex_distortion_spire"],
		"facilities": ["MED", "DEEP DIVE", "SHRINE #5"],
		"legendary_id": "sanctuary_abyssal_trench",
		"legendary_required_flag": "deep_dive_module_unlocked",
		"description": "Deep-water reef island unlocked by the Deep Dive Module, housing Shrine #5.",
	},
	{
		"zone_id": "apex_distortion_spire",
		"region_id": "fusion_region",
		"display_name": "Fusion Apex Sanctum",
		"era": "Post-Game",
		"map_pos": Vector2(0.50, 0.18),
		"scene_path": "res://scenes/overworld/fusion_apex_sanctum.tscn",
		"fast_travel_spawn_id": "DistortionSpireSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "",
		"connected_ids": ["helix_atoll", "glacier_vault", "umbra_crypt"],
		"skybridge_ids": ["helix_atoll", "umbra_crypt"],
		"facilities": ["MED", "REMATCH", "APEX SHRINE", "LV 85-95"],
		"legendary_id": "sanctuary_distortion_spire",
		"legendary_required_flag": "fusion_region_unlocked",
		"description": "Final post-game summit housing the Mythical Apex Sanctum & Sovereign Rematch Hub.",
	},
]

# Eight Apex Trials across 3 Story Acts + Dynamic Level Caps (15 -> 22 -> 30 -> 38 -> 46 -> 54 -> 62 -> 70 -> 78, 100 post-Council)
const APEX_TRIALS: Array[Dictionary] = [
	{
		"trial_id": "trial_01_taro",
		"alias_id": "fernhollow_trial",
		"legacy_aliases": ["sparkcrag_trial"],
		"warden_name": "Warden Taro",
		"location": "Sparkcrag",
		"specialty": "Rock / Fire",
		"emblem_name": "Basalt Emblem",
		"emblem_color": Color(1.0, 0.48, 0.22),
		"act": 1,
		"hazard_preset_id": "caldera_vents",
		"unlocks_gear": "sonic_breaker",
		"level_cap_after": 22,
		"reward_currency": 1200,
		"reward_item_id": "tm_rock_slide",
	},
	{
		"trial_id": "trial_02_mirei",
		"alias_id": "amber_marsh_trial",
		"legacy_aliases": ["trial_02_maren", "obsidian_spire_trial"],
		"warden_name": "Warden Mirei",
		"location": "Obsidian Spire City",
		"specialty": "Electric / Steel",
		"emblem_name": "Volt Emblem",
		"emblem_color": Color(0.98, 0.88, 0.24),
		"act": 1,
		"hazard_preset_id": "storm_conduits",
		"unlocks_gear": "",
		"level_cap_after": 30,
		"reward_currency": 1600,
		"reward_item_id": "tm_volt_switch",
	},
	{
		"trial_id": "trial_03_garrick",
		"alias_id": "sunlit_trial",
		"legacy_aliases": ["trial_03_caelum", "caldera_flats_trial"],
		"warden_name": "Warden Garrick",
		"location": "Caldera Flats",
		"specialty": "Ground / Fire",
		"emblem_name": "Caldera Emblem",
		"emblem_color": Color(0.96, 0.56, 0.20),
		"act": 1,
		"hazard_preset_id": "tectonic_pulses",
		"unlocks_gear": "thermal_skimmer",
		"level_cap_after": 38,
		"reward_currency": 2100,
		"reward_item_id": "tm_earthquake",
	},
	{
		"trial_id": "trial_04_soren",
		"alias_id": "tidepool_trial",
		"legacy_aliases": ["trial_04_nerissa", "amberlink_trial"],
		"warden_name": "Warden Soren",
		"location": "Amberlink Hub",
		"specialty": "Normal / Sound",
		"emblem_name": "Resonance Emblem",
		"emblem_color": Color(0.32, 0.90, 1.0),
		"act": 2,
		"hazard_preset_id": "storm_conduits",
		"unlocks_gear": "",
		"level_cap_after": 46,
		"reward_currency": 2600,
		"reward_item_id": "tm_hyper_voice",
	},
	{
		"trial_id": "trial_05_yara",
		"alias_id": "caldera_trial",
		"legacy_aliases": ["trial_05_ignis", "fernwood_trial"],
		"warden_name": "Warden Yara",
		"location": "Fernwood Canopy",
		"specialty": "Grass / Bug",
		"emblem_name": "Canopy Emblem",
		"emblem_color": Color(0.30, 0.92, 0.48),
		"act": 2,
		"hazard_preset_id": "canopy_spores",
		"unlocks_gear": "conduit_grapple",
		"level_cap_after": 54,
		"reward_currency": 3200,
		"reward_item_id": "tm_u_turn",
	},
	{
		"trial_id": "trial_06_cael",
		"alias_id": "gorge_trial",
		"legacy_aliases": ["trial_06_korr", "lattice_trial"],
		"warden_name": "Warden Cael",
		"location": "Storm-Glass Lattice",
		"specialty": "Flying / Electric",
		"emblem_name": "Tempest Emblem",
		"emblem_color": Color(0.56, 0.84, 1.0),
		"act": 2,
		"hazard_preset_id": "storm_conduits",
		"unlocks_gear": "",
		"level_cap_after": 62,
		"reward_currency": 3800,
		"reward_item_id": "tm_taunt",
	},
	{
		"trial_id": "trial_07_orin",
		"alias_id": "obsidian_trial",
		"legacy_aliases": ["trial_07_nyx", "basalt_trench_trial"],
		"warden_name": "Warden Orin",
		"location": "Basalt Trench",
		"specialty": "Water / Ice",
		"emblem_name": "Abyss Emblem",
		"emblem_color": Color(0.28, 0.72, 1.0),
		"act": 3,
		"hazard_preset_id": "tectonic_pulses",
		"unlocks_gear": "",
		"level_cap_after": 70,
		"reward_currency": 4500,
		"reward_item_id": "tm_icicle_spear",
	},
	{
		"trial_id": "trial_08_draka",
		"alias_id": "sanctum_trial",
		"legacy_aliases": ["trial_08_sol", "crater_rim_trial"],
		"warden_name": "Warden Draka",
		"location": "K-Pg Crater Rim",
		"specialty": "Dragon / Steel",
		"emblem_name": "Apex Emblem",
		"emblem_color": Color(1.0, 0.86, 0.30),
		"act": 3,
		"hazard_preset_id": "caldera_vents",
		"unlocks_gear": "",
		"opens_epoch_citadel": true,
		"level_cap_after": 78,
		"reward_currency": 6000,
		"reward_item_id": "tm_haze",
	},
]
const BASE_LEVEL_CAP: int = 15
const LEVEL_CAP_BY_TRIALS: Array[int] = [15, 22, 30, 38, 46, 54, 62, 70, 78]

# --- Persistent State ---
var party: Array[Dictionary] = []
var storage_box: Array[Dictionary] = []
var amber_box: Array[Dictionary]:
	get:
		return storage_box
	set(value):
		storage_box = value
var bag: Dictionary = {
	"potion": 5,
	"super_potion": 1,
	"full_heal": 1,
	"revive": 1,
	"amber_orb": 5,
}
var wallet: int = 1000
var currency: int:
	get:
		return wallet
	set(value):
		wallet = maxi(0, value)
		wallet_changed.emit(wallet)
var battle_points: int = 0
var game_tokens: int = 0
var amber_flip_level: int = 1
var expedition_ore: int = 0
var saved_expedition_routes: Array[String] = []
var captured_expedition_legendaries: Array[String] = []
var is_expedition_run_active: bool = false
var expedition_party_backup: Array[Dictionary] = []
var badges: Array[String] = []
var flags: Dictionary = {}
var story_flags: Dictionary = {}
var defeated_trainers: Dictionary = {} # trainer_id -> true
var collected_pickups: Dictionary = {} # pickup_id -> true
var cleared_apex_trials: Array[String] = []
var trial_emblems: Array[String] = []
var active_trial_id: String = ""
var pending_completed_trial_id: String = ""
var legendary_states: Dictionary = {
	"ignition_fossil": "unencountered",
	"conduit_fossil": "unencountered",
	"extinction_fossil": "unencountered",
}
var _last_emitted_story_act: int = 1
# Map species_id -> { "seen": bool, "caught": bool, "shiny": bool }
var paleodex: Dictionary = {}
var shiny_charm_awarded: bool = false
var _active_reward_banner: CanvasLayer = null

# --- Endgame & Extinction Meta State ---
var tower_best_streak: int = 0
var tower_current_streak: int = 0
var is_tower_run_active: bool = false
var tower_party_backup: Array[Dictionary] = []
var dojo_defeated_ids: Array[String] = []
var extinction_memorial: Array[Dictionary] = [] # [{ "display_name", "species_id", "level", "fallen_zone" }]
var extinction_zone_catches: Dictionary = {} # zone_id -> true
var _extinction_pending_fallen: Array[Dictionary] = []

# --- Epoch Citadel Transient Gauntlet & Permanent Post-Game State ---
var citadel_run_active: bool = false
var citadel_cleared_councilors: Array[String] = [] # Transient: reset on blackout or leaving Citadel
var is_prime_sovereign: bool = false
var hall_of_epochs_records: Array[Dictionary] = [] # Persisted [{ "recorded_at_unix", "playtime_seconds", "is_extinction_mode", "party_snapshot" }]

# --- The Amber Preserve (Safari Zone) Transient Session State ---
# Excluded from permanent save files so reloading inside the Preserve safely returns to Lobby.
var preserve_active: bool = false
var preserve_orbs_left: int = 0
var preserve_time_left: float = 0.0
var preserve_active_era: String = "Triassic" # "Triassic" | "Jurassic" | "Cretaceous"
var preserve_active_weather: String = "clear" # "clear" | "sun" | "rain" | "sandstorm"
var preserve_caught_summary: Array[Dictionary] = []
var preserve_fossils_summary: Array[String] = []
var preserve_pending_debrief: Dictionary = {}
var _preserve_capture_in_progress: bool = false
var _preserve_out_of_orbs_pending: bool = false

# --- Hidden Grotto ("Amber Hollows") Persistent State ---
# grotto_id -> { "status": "empty"|"creature"|"visible_item"|"hidden_item", "payload_id", "bonus_move", "hidden_ability", "level", "is_shiny", "discovered" }
var grotto_states: Dictionary = {}
var grotto_step_counter: int = 0
var active_grotto_id: String = ""

# --- Paleo-Tech Field Traversal Gear (Modern HM Replacement) ---
var unlocked_field_gear: PackedStringArray = PackedStringArray()

# --- Von Valencius Research Board & Field Bounties ---
var claimed_research_rewards: PackedStringArray = PackedStringArray()
var fossils_revived_count: int = 0
var best_preserve_catch_run: int = 0
var tower_total_wins: int = 0

# --- Post-Game Tri-Core Splicing ("The Tri-Core Protocol") ---
const TRICORE_SHARDS_REQUIRED: int = 3
signal tricore_shards_changed(count: int, required: int)
signal tricore_splicer_unlocked
var tricore_shard_sources: PackedStringArray = PackedStringArray()

# --- BW2-Style Epoch Medals (Achievement Case) ---
var unlocked_medals: Dictionary = {} # medal_id -> { "unlocked_at": int, "count": int }
var medal_progress: Dictionary = {}  # counter_id -> int

# --- Fossil Nursery (Breeding & Egg Incubator) ---
var nursery_parents: Array[Dictionary] = [] # Max 2 compatible parent creatures
var nursery_step_counter: int = 0
var nursery_egg_ready: Dictionary = {}

# --- Overworld Habitat, Warp & Battle Return State ---
var trainer_name: String = "SCOUT"
var trainer_style: String = "scout_a"
var ruleset_mode: String = "standard" # "standard" | "extinction"
var is_extinction_mode: bool:
	get:
		return ruleset_mode == "extinction"
	set(value):
		ruleset_mode = "extinction" if value else "standard"
var player_starter_id: String = ""
var rival_starter_id: String = ""
var playtime_seconds: float = 0.0
var last_saved_scene_path: String = "res://scenes/overworld/basalt_haven.tscn"
var last_saved_position: Vector2 = Vector2.ZERO
var player_position: Vector2:
	get:
		return last_saved_position
	set(value):
		last_saved_position = value
var player_facing: Vector2 = Vector2.DOWN
var title_entry_white_flash: bool = false
var settings: Dictionary = {
	"master_volume": 0.85,
	"bgm_volume": 0.75,
	"sfx_volume": 0.90,
	"text_speed": "normal",
}

var current_habitat_id: String = "fernhollow_camp"
var current_overworld_weather: int = Weather.NONE
var visited_zones: PackedStringArray = PackedStringArray(["basalt_haven"])
var current_zone_id: String = "basalt_haven"
var fast_travel_locked: bool = false
var pending_warp_spawn_id: String = ""
var return_overworld_state: Dictionary = {} # { "scene_path", "position", "facing_dir" }
var last_building_exit: Dictionary = {} # { "scene_path", "exit_pos", "facing_dir", "building_id" }
var _pending_building_exit_restore: bool = false
var pending_battle_context: Dictionary = {}
var _transition_layer: CanvasLayer = null
var _transition_fade: ColorRect = null
var _is_transitioning: bool = false

# --- White-Out & Respawn Tracking ---
var last_heal_scene_path: String = ""
var last_heal_position: Vector2 = Vector2.ZERO
var last_heal_hub_name: String = "SAFETY"
var last_heal_point: Dictionary:
	get:
		return {
			"scene_path": last_heal_scene_path,
			"position": last_heal_position,
			"hub_name": last_heal_hub_name,
		}
	set(value):
		if value is Dictionary:
			last_heal_scene_path = str(value.get("scene_path", last_heal_scene_path))
			var pos_val: Variant = value.get("position", last_heal_position)
			if pos_val is Vector2:
				last_heal_position = pos_val
			last_heal_hub_name = str(value.get("hub_name", last_heal_hub_name))
var _has_pending_respawn: bool = false
var _pending_respawn_position: Vector2 = Vector2.ZERO
var _is_whiting_out: bool = false
var _blackout_in_progress: bool = false
var _active_blackout_overlay: BlackoutRecallOverlay = null

# --- Battle Reward Tracking ---
var _amulet_coin_active: bool = false

# --- Weather State ---
var active_weather: int = Weather.NONE
var _weather_time_left: float = 0.0

# --- Terrain State ---
var active_terrain: int = Terrain.NONE
var _terrain_time_left: float = 0.0

# --- Entry Hazards, Team Screens, Trick Room & Wish State ---
var battle_hazards: Dictionary = {
	"player": { "stealth_rock": false, "spikes": 0, "toxic_spikes": 0, "sticky_web": false },
	"enemy":  { "stealth_rock": false, "spikes": 0, "toxic_spikes": 0, "sticky_web": false },
}
var battle_screens: Dictionary = {
	"player": { "reflect": 0.0, "light_screen": 0.0, "aurora_veil": 0.0, "tailwind": 0.0 },
	"enemy":  { "reflect": 0.0, "light_screen": 0.0, "aurora_veil": 0.0, "tailwind": 0.0 },
}
var trick_room_time_left: float = 0.0
var pending_wishes: Dictionary = {
	"player": {},
	"enemy": {},
}

# --- Popup Queues ---
var _move_learn_queue: Array[Dictionary] = []
var _is_processing_move_learn: bool = false
var _active_move_popup: MoveLearnPopup = null
var _pending_evolutions: Array[int] = []
var _active_evolution_popup: EvolutionPopup = null

# --- Post-Game Ported National/Fusion Dex & Archipelago State ---
var ported_species_db: Dictionary = {}            # species_id -> normalized species dict from species_db.json
var ported_learnsets: Dictionary = {}             # species_id -> Array[Dictionary]
var ported_paleodex_catalog: Array[Dictionary] = []
var fusion_dex_entries: Dictionary = {}           # "<head>.<body>" -> { "head_id", "body_id", "shiny", "discovered_at" }
var active_rift_outbreaks: Dictionary = {}        # mesozoic zone_id -> { "species_id", "min_lvl", "max_lvl", "expires_at" }
var preferred_species_sprites: Dictionary = {}    # species_id or "<head>.<body>" -> selected_sprite_key


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	PortedDexLoader.load_species_db(PortedDexLoader.DEFAULT_SPECIES_DB_PATH, true)
	PortedDexLoader.load_fusion_manifest(PortedDexLoader.DEFAULT_FUSION_MANIFEST_PATH)
	settings = TrainerSettings.to_dict()
	if not TrainerSettings.settings_changed.is_connected(_on_trainer_settings_changed):
		TrainerSettings.settings_changed.connect(_on_trainer_settings_changed)
	if not load_game():
		_init_default_party()


func _on_trainer_settings_changed() -> void:
	settings = TrainerSettings.to_dict()
	settings_changed.emit(settings.duplicate(true))


func _process(delta: float) -> void:
	if get_tree() != null and get_tree().paused:
		return
	playtime_seconds += delta
	if active_weather != Weather.NONE:
		_weather_time_left -= delta
		if _weather_time_left <= 0.0:
			clear_weather()
	if active_terrain != Terrain.NONE and _terrain_time_left > 0.0:
		_terrain_time_left -= delta
		if _terrain_time_left <= 0.0:
			clear_terrain()
	_tick_battle_screens_and_field(delta)


func _init_default_party() -> void:
	if not party.is_empty():
		return
	var starter := create_creature("kindlony", 5, "hardy")
	party.append(starter)
	mark_species_caught(str(starter.get("species_id", "kindlony")), bool(starter.get("is_shiny", false)), false)


func create_creature(species_id: String, level: int = 5, nature_id: String = "") -> Dictionary:
	var key := species_id.strip_edges().to_lower()
	var sp: Dictionary = get_species_data(key)
	var base_stats: Dictionary = (sp.get("base_stats", {
		"hp": 55, "atk": 55, "def": 55, "sp_atk": 55, "sp_def": 55, "spd": 55,
	}) as Dictionary).duplicate(true)
	var chosen_nature := nature_id.to_lower()
	if chosen_nature.is_empty() or not NATURES.has(chosen_nature):
		chosen_nature = get_random_nature()

	var initial_moves: Array = get_default_moves_for_level(key, level)
	var default_ab := ""
	var std_abs := get_species_standard_abilities(key)
	if not std_abs.is_empty():
		default_ab = std_abs[0]

	var member: Dictionary = {
		"species_id": key,
		"display_name": str(sp.get("display_name", key.capitalize())),
		"is_nicknamed": false,
		"types": (sp.get("types", ["Normal"]) as Array).duplicate(),
		"level": clampi(level, 1, MAX_LEVEL),
		"exp": 0,
		"nature": chosen_nature,
		"nature_stat_override": "",
		"base_stats": base_stats,
		"moves": initial_moves,
		"evs": { "hp": 0, "atk": 0, "def": 0, "sp_atk": 0, "sp_def": 0, "spd": 0 },
		"held_item": "",
		"status": "",
		"ability": default_ab,
		"hidden_ability_unlocked": false,
		"is_shiny": false,
		"selected_sprite_key": get_preferred_species_sprite(key),
		"origin_zone": current_zone_id,
		"move_cooldowns": {},
	}
	if int(sp.get("dex_id", 0)) > 0:
		member["dex_id"] = int(sp["dex_id"])
	_recalculate_member_stats(member)
	member["hp"] = int(member.get("max_hp", 20))
	return member


# ==============================================================================
# Save / Load Persistence (Atomic, Schema-Versioned, Decoupled from Settings)
# ==============================================================================

func _vec2_to_json(v: Vector2) -> Array[float]:
	return [v.x, v.y]


func _vec2_from_json(raw: Variant, fallback: Vector2 = Vector2.ZERO) -> Vector2:
	if raw is Vector2:
		return raw as Vector2
	if raw is Array:
		var arr: Array = raw as Array
		if arr.size() >= 2:
			return Vector2(float(arr[0]), float(arr[1]))
	if raw is Dictionary:
		var d: Dictionary = raw as Dictionary
		if d.has("x") and d.has("y"):
			return Vector2(float(d["x"]), float(d["y"]))
	return fallback


func _serialize_creature_dict(raw_mon: Dictionary) -> Dictionary:
	var mon: Dictionary = _normalize_creature_dict(raw_mon)
	var evs_in: Dictionary = _ensure_member_evs(mon)
	var clean_evs: Dictionary = {}
	for k in EV_STAT_KEYS:
		clean_evs[k] = clampi(int(evs_in.get(k, 0)), 0, MAX_EV_PER_STAT)
	var clean_base: Dictionary = {}
	var raw_base: Dictionary = mon.get("base_stats", {}) as Dictionary
	for k in EV_STAT_KEYS:
		clean_base[k] = maxi(1, int(raw_base.get(k, 55)))
	var clean_moves: Array[String] = []
	for mv in mon.get("moves", []):
		var mv_s := str(mv).strip_edges().to_lower()
		if not mv_s.is_empty():
			clean_moves.append(mv_s)
	var clean_types: Array[String] = []
	for tp in mon.get("types", ["Normal"]):
		var tp_s := str(tp).strip_edges()
		if not tp_s.is_empty():
			clean_types.append(tp_s)
	var out_dict: Dictionary = {
		"species_id": str(mon.get("species_id", "kindlony")).strip_edges().to_lower(),
		"display_name": str(mon.get("display_name", "Kindlony")),
		"is_nicknamed": bool(mon.get("is_nicknamed", false)),
		"types": clean_types,
		"level": clampi(int(mon.get("level", 1)), 1, MAX_LEVEL),
		"exp": maxi(0, int(mon.get("exp", 0))),
		"hp": clampi(int(mon.get("hp", 1)), 0, maxi(1, int(mon.get("max_hp", 1)))),
		"max_hp": maxi(1, int(mon.get("max_hp", 1))),
		"atk": maxi(1, int(mon.get("atk", 10))),
		"def": maxi(1, int(mon.get("def", 10))),
		"sp_atk": maxi(1, int(mon.get("sp_atk", 10))),
		"sp_def": maxi(1, int(mon.get("sp_def", 10))),
		"spd": maxi(1, int(mon.get("spd", 10))),
		"nature": str(mon.get("nature", "hardy")).strip_edges().to_lower(),
		"nature_stat_override": str(mon.get("nature_stat_override", "")).strip_edges().to_lower(),
		"base_stats": clean_base,
		"status": str(mon.get("status", "")),
		"evs": clean_evs,
		"held_item": str(mon.get("held_item", "")).strip_edges().to_lower(),
		"ability": str(mon.get("ability", "")),
		"hidden_ability_unlocked": bool(mon.get("hidden_ability_unlocked", false)),
		"is_shiny": bool(mon.get("is_shiny", false)),
		"selected_sprite_key": str(mon.get("selected_sprite_key", "")).strip_edges().to_lower(),
		"moves": clean_moves,
		"origin_zone": str(mon.get("origin_zone", current_zone_id)).strip_edges().to_lower(),
		"infusion_path": str(mon.get("infusion_path", "")),
	}
	if mon.get("ivs") is Dictionary and not (mon["ivs"] as Dictionary).is_empty():
		var clean_ivs: Dictionary = {}
		var raw_ivs: Dictionary = mon["ivs"] as Dictionary
		for k in EV_STAT_KEYS:
			clean_ivs[k] = clampi(int(raw_ivs.get(k, 0)), 0, 31)
		out_dict["ivs"] = clean_ivs
	if bool(mon.get("is_fused", false)):
		var h_sp := str(mon.get("head_species_id", mon.get("head_id", ""))).strip_edges().to_lower()
		var b_sp := str(mon.get("body_species_id", mon.get("body_id", ""))).strip_edges().to_lower()
		out_dict["is_fused"] = true
		out_dict["head_id"] = h_sp
		out_dict["body_id"] = b_sp
		out_dict["head_species_id"] = h_sp
		out_dict["body_species_id"] = b_sp
		if int(mon.get("head_dex_id", 0)) > 0:
			out_dict["head_dex_id"] = int(mon["head_dex_id"])
		if int(mon.get("body_dex_id", 0)) > 0:
			out_dict["body_dex_id"] = int(mon["body_dex_id"])
		out_dict["fusion_sprite_variant"] = FusionSpriteBuilder.normalize_variant(str(mon.get("fusion_sprite_variant", FusionSpriteBuilder.VARIANT_BADASS)))
		out_dict["fusion_sprite_index"] = maxi(0, int(mon.get("fusion_sprite_index", 0)))
		out_dict["is_wild_fusion_anomaly"] = bool(mon.get("is_wild_fusion_anomaly", false))
		if mon.get("original_head_snapshot") is Dictionary and not (mon["original_head_snapshot"] as Dictionary).is_empty():
			out_dict["original_head_snapshot"] = (mon["original_head_snapshot"] as Dictionary).duplicate(true)
		if mon.get("original_body_snapshot") is Dictionary and not (mon["original_body_snapshot"] as Dictionary).is_empty():
			out_dict["original_body_snapshot"] = (mon["original_body_snapshot"] as Dictionary).duplicate(true)
	if bool(mon.get("is_triple_fused", false)):
		out_dict["is_fused"] = true
		out_dict["is_triple_fused"] = true
		out_dict["triple_trio_id"] = str(mon.get("triple_trio_id", "")).strip_edges().to_lower()
		out_dict["is_unstable_chimera"] = bool(mon.get("is_unstable_chimera", false))
		var t_ids: Array[String] = []
		if mon.get("triple_species_ids") is Array:
			for raw_tid in (mon["triple_species_ids"] as Array):
				var ts := str(raw_tid).strip_edges().to_lower()
				if not ts.is_empty():
					t_ids.append(ts)
		out_dict["triple_species_ids"] = t_ids
		var snaps_out: Array[Dictionary] = []
		if mon.get("original_parent_snapshots") is Array:
			for raw_s in (mon["original_parent_snapshots"] as Array):
				if raw_s is Dictionary and not (raw_s as Dictionary).is_empty():
					snaps_out.append((raw_s as Dictionary).duplicate(true))
		if not snaps_out.is_empty():
			out_dict["original_parent_snapshots"] = snaps_out
	if bool(mon.get("is_egg", false)):
		out_dict["is_egg"] = true
		out_dict["hp"] = 0
		out_dict["egg_species_id"] = str(mon.get("egg_species_id", out_dict["species_id"])).strip_edges().to_lower()
		out_dict["hatch_steps_remaining"] = maxi(0, int(mon.get("hatch_steps_remaining", NurseryManager.DEFAULT_HATCH_STEPS)))
		out_dict["hatch_steps_total"] = maxi(1, int(mon.get("hatch_steps_total", NurseryManager.DEFAULT_HATCH_STEPS)))
		out_dict["egg_accent_hex"] = str(mon.get("egg_accent_hex", "ffb020"))
		out_dict["egg_parent_a_species"] = str(mon.get("egg_parent_a_species", "")).strip_edges().to_lower()
		out_dict["egg_parent_b_species"] = str(mon.get("egg_parent_b_species", "")).strip_edges().to_lower()
		out_dict["egg_is_masuda"] = bool(mon.get("egg_is_masuda", false))
		var clean_em: Array[String] = []
		if mon.get("egg_moves") is Array:
			for emv in (mon["egg_moves"] as Array):
				var ems := str(emv).strip_edges().to_lower()
				if not ems.is_empty():
					clean_em.append(ems)
		out_dict["egg_moves"] = clean_em
		var clean_ik: Array[String] = []
		if mon.get("egg_inherited_iv_keys") is Array:
			for ik in (mon["egg_inherited_iv_keys"] as Array):
				var iks := str(ik).strip_edges().to_lower()
				if not iks.is_empty():
					clean_ik.append(iks)
		out_dict["egg_inherited_iv_keys"] = clean_ik
	return out_dict


func _serialize_creature_array(source: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in source:
		if entry is Dictionary:
			out.append(_serialize_creature_dict(entry))
	return out


func to_save_dict() -> Dictionary:
	var clean_bag: Dictionary = {}
	for raw_k in bag.keys():
		var qty: int = int(bag[raw_k])
		if qty > 0:
			clean_bag[str(raw_k).strip_edges().to_lower()] = qty

	var clean_memorial: Array[Dictionary] = []
	for rec in extinction_memorial:
		if rec is Dictionary:
			clean_memorial.append({
				"display_name": str(rec.get("display_name", "???")),
				"species_id": str(rec.get("species_id", "kindlony")).strip_edges().to_lower(),
				"level": clampi(int(rec.get("level", 1)), 1, MAX_LEVEL),
				"fallen_zone": str(rec.get("fallen_zone", "unknown")).strip_edges().to_lower(),
			})

	var clean_ext_zones: Dictionary = {}
	for raw_zk in extinction_zone_catches.keys():
		if bool(extinction_zone_catches[raw_zk]):
			clean_ext_zones[str(raw_zk).strip_edges().to_lower()] = true

	var clean_hall_records: Array[Dictionary] = []
	for hrec in hall_of_epochs_records:
		if hrec is Dictionary:
			var hd: Dictionary = hrec as Dictionary
			var snap_arr: Array[Dictionary] = []
			var raw_snap: Variant = hd.get("party_snapshot", [])
			if raw_snap is Array:
				for sm in (raw_snap as Array):
					if sm is Dictionary:
						snap_arr.append(_serialize_creature_dict(sm as Dictionary))
			clean_hall_records.append({
				"recorded_at_unix": int(hd.get("recorded_at_unix", 0)),
				"playtime_seconds": maxf(0.0, float(hd.get("playtime_seconds", 0.0))),
				"is_extinction_mode": bool(hd.get("is_extinction_mode", false)),
				"party_snapshot": snap_arr,
			})

	var clean_dex: Dictionary = {}
	for raw_sk in paleodex.keys():
		var raw_entry: Variant = paleodex[raw_sk]
		if raw_entry is Dictionary:
			var d: Dictionary = raw_entry as Dictionary
			clean_dex[str(raw_sk).strip_edges().to_lower()] = {
				"seen": bool(d.get("seen", false)),
				"caught": bool(d.get("caught", false)),
				"shiny": bool(d.get("shiny", false)),
			}

	var norm_facing := player_facing.normalized() if player_facing.length_squared() > 0.01 else Vector2.DOWN

	return {
		# Metadata
		"schema_version": SAVE_SCHEMA_VERSION,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"playtime_seconds": playtime_seconds,
		"trainer_name": trainer_name,
		"trainer_style": trainer_style,
		"is_extinction_mode": is_extinction_mode,
		"ruleset_mode": ruleset_mode,
		"player_starter_id": player_starter_id,
		"rival_starter_id": rival_starter_id,
		"last_saved_scene_path": last_saved_scene_path,

		# Party & Storage
		"party": _serialize_creature_array(party),
		"amber_box": _serialize_creature_array(storage_box),

		# Inventory & Economy
		"currency": wallet,
		"battle_points": battle_points,
		"game_tokens": clampi(game_tokens, 0, MAX_GAME_TOKENS),
		"amber_flip_level": clampi(amber_flip_level, MIN_AMBER_FLIP_LEVEL, MAX_AMBER_FLIP_LEVEL),
		"expedition_ore": maxi(0, expedition_ore),
		"saved_expedition_routes": saved_expedition_routes.duplicate(),
		"captured_expedition_legendaries": captured_expedition_legendaries.duplicate(),
		"is_expedition_run_active": is_expedition_run_active,
		"expedition_party_backup": _serialize_creature_array(expedition_party_backup),
		"bag": clean_bag,
		"has_shiny_charm": has_shiny_charm() or shiny_charm_awarded,
		"shiny_charm_awarded": shiny_charm_awarded,

		# World & Progression
		"current_zone_id": current_zone_id,
		"current_habitat_id": current_habitat_id,
		"current_overworld_weather": current_overworld_weather,
		"player_position": _vec2_to_json(last_saved_position),
		"player_facing": _vec2_to_json(norm_facing),
		"last_heal_point": {
			"scene_path": last_heal_scene_path,
			"position": _vec2_to_json(last_heal_position),
			"hub_name": last_heal_hub_name,
		},
		"last_building_exit": _serialize_building_exit(),
		"visited_zones": Array(visited_zones),
		"cleared_apex_trials": cleared_apex_trials.duplicate(),
		"trial_emblems": trial_emblems.duplicate(),
		"badges": badges.duplicate(),
		"story_flags": story_flags.duplicate(true),
		"legendary_states": legendary_states.duplicate(true),
		"defeated_trainers": defeated_trainers.duplicate(true),
		"collected_pickups": collected_pickups.duplicate(true),
		"paleodex": clean_dex,

		# Endgame & Extinction Data
		"tower_best_streak": tower_best_streak,
		"tower_current_streak": tower_current_streak,
		"is_tower_run_active": is_tower_run_active,
		"tower_party_backup": _serialize_creature_array(tower_party_backup),
		"dojo_defeated_ids": dojo_defeated_ids.duplicate(),
		"extinction_memorial": clean_memorial,
		"extinction_zone_catches": clean_ext_zones,
		"is_prime_sovereign": is_prime_sovereign,
		"hall_of_epochs_records": clean_hall_records,

		# Hidden Grottos ("Amber Hollows")
		"grotto_states": _serialize_grotto_states(),
		"grotto_step_counter": grotto_step_counter,
		"active_grotto_id": active_grotto_id,

		# Paleo-Tech Field Traversal Gear
		"unlocked_field_gear": Array(unlocked_field_gear),

		# Research Board & Field Bounties
		"claimed_research_rewards": Array(claimed_research_rewards),
		"fossils_revived_count": fossils_revived_count,
		"best_preserve_catch_run": best_preserve_catch_run,
		"tower_total_wins": tower_total_wins,

		# Post-Game Fusion Archipelago & Rift Outbreaks
		"fusion_dex_entries": fusion_dex_entries.duplicate(true),
		"active_rift_outbreaks": active_rift_outbreaks.duplicate(true),
		"preferred_species_sprites": preferred_species_sprites.duplicate(true),
		"tricore_shard_sources": Array(tricore_shard_sources),

		# BW2-Style Epoch Medals
		"unlocked_medals": unlocked_medals.duplicate(true),
		"medal_progress": medal_progress.duplicate(true),

		# Fossil Nursery & Egg Incubator
		"nursery_parents": _serialize_creature_array(nursery_parents),
		"nursery_step_counter": maxi(0, nursery_step_counter),
		"nursery_egg_ready": _serialize_creature_dict(nursery_egg_ready) if not nursery_egg_ready.is_empty() else {},
	}


func _migrate_save_dict(raw_data: Dictionary) -> Dictionary:
	var data: Dictionary = raw_data.duplicate(true)
	var schema_ver: int = int(data.get("schema_version", 0))
	if schema_ver < 1:
		# Migrate pre-v1 legacy payloads seamlessly
		if not data.has("currency") and data.has("wallet"):
			data["currency"] = int(data["wallet"])
		if not data.has("amber_box") and data.has("storage_box"):
			data["amber_box"] = data["storage_box"]
		if not data.has("is_extinction_mode"):
			data["is_extinction_mode"] = (str(data.get("ruleset_mode", "standard")).strip_edges().to_lower() == "extinction")
		if not data.has("player_position") and (data.has("last_saved_x") or data.has("last_saved_y")):
			data["player_position"] = [float(data.get("last_saved_x", 0.0)), float(data.get("last_saved_y", 0.0))]
		if not data.has("last_heal_point") and data.has("last_heal_scene_path"):
			data["last_heal_point"] = {
				"scene_path": str(data.get("last_heal_scene_path", "")),
				"position": [float(data.get("last_heal_x", 0.0)), float(data.get("last_heal_y", 0.0))],
				"hub_name": str(data.get("last_heal_hub_name", "SAFETY")),
			}
		data["schema_version"] = SAVE_SCHEMA_VERSION
	return data


func from_save_dict(raw_data: Dictionary) -> void:
	var data: Dictionary = _migrate_save_dict(raw_data)

	# Metadata
	trainer_name = str(data.get("trainer_name", "SCOUT")).strip_edges()
	if trainer_name.is_empty():
		trainer_name = "SCOUT"
	trainer_style = str(data.get("trainer_style", "scout_a")).strip_edges().to_lower()
	if trainer_style.is_empty():
		trainer_style = "scout_a"
	if data.has("is_extinction_mode"):
		is_extinction_mode = bool(data["is_extinction_mode"])
	else:
		ruleset_mode = "extinction" if str(data.get("ruleset_mode", "standard")).strip_edges().to_lower() == "extinction" else "standard"
	player_starter_id = str(data.get("player_starter_id", "")).strip_edges().to_lower()
	rival_starter_id = str(data.get("rival_starter_id", "")).strip_edges().to_lower()
	playtime_seconds = maxf(0.0, float(data.get("playtime_seconds", 0.0)))
	last_saved_scene_path = str(data.get("last_saved_scene_path", "res://scenes/overworld/basalt_haven.tscn"))
	if last_saved_scene_path.is_empty():
		last_saved_scene_path = "res://scenes/overworld/basalt_haven.tscn"

	# Inventory & Economy
	wallet = maxi(0, int(data.get("currency", data.get("wallet", 1000))))
	battle_points = maxi(0, int(data.get("battle_points", 0)))
	game_tokens = clampi(int(data.get("game_tokens", 0)), 0, MAX_GAME_TOKENS)
	amber_flip_level = clampi(int(data.get("amber_flip_level", MIN_AMBER_FLIP_LEVEL)), MIN_AMBER_FLIP_LEVEL, MAX_AMBER_FLIP_LEVEL)
	expedition_ore = maxi(0, int(data.get("expedition_ore", 0)))
	saved_expedition_routes.clear()
	var raw_exp_routes: Variant = data.get("saved_expedition_routes", [])
	if raw_exp_routes is Array:
		for raw_r in (raw_exp_routes as Array):
			var rk := str(raw_r).strip_edges().to_lower()
			if not rk.is_empty() and not saved_expedition_routes.has(rk) and saved_expedition_routes.size() < MAX_SAVED_EXPEDITION_ROUTES:
				saved_expedition_routes.append(rk)
	captured_expedition_legendaries.clear()
	var raw_cap_legs: Variant = data.get("captured_expedition_legendaries", [])
	if raw_cap_legs is Array:
		for raw_l in (raw_cap_legs as Array):
			var lk := str(raw_l).strip_edges().to_lower()
			if not lk.is_empty() and not captured_expedition_legendaries.has(lk):
				captured_expedition_legendaries.append(lk)
	is_expedition_run_active = bool(data.get("is_expedition_run_active", false))
	expedition_party_backup.clear()
	var raw_exp_bak: Variant = data.get("expedition_party_backup", [])
	if raw_exp_bak is Array:
		for raw_m in (raw_exp_bak as Array):
			if raw_m is Dictionary:
				expedition_party_backup.append(_normalize_creature_dict(raw_m as Dictionary))

	bag = {}
	var loaded_bag: Variant = data.get("bag", {})
	if loaded_bag is Dictionary:
		for raw_k in (loaded_bag as Dictionary).keys():
			var qty: int = int((loaded_bag as Dictionary)[raw_k])
			if qty > 0:
				bag[str(raw_k).strip_edges().to_lower()] = qty

	var loaded_charm := bool(data.get("has_shiny_charm", data.get("shiny_charm_awarded", false)))
	shiny_charm_awarded = bool(data.get("shiny_charm_awarded", loaded_charm))
	if loaded_charm and int(bag.get("shiny_charm", 0)) <= 0:
		bag["shiny_charm"] = 1

	# World & Progression
	current_zone_id = str(data.get("current_zone_id", "basalt_haven")).strip_edges().to_lower()
	if current_zone_id.is_empty():
		current_zone_id = "basalt_haven"
	current_habitat_id = str(data.get("current_habitat_id", "fernhollow_camp")).strip_edges().to_lower()
	if current_habitat_id.is_empty():
		current_habitat_id = "fernhollow_camp"
	current_overworld_weather = clampi(int(data.get("current_overworld_weather", Weather.NONE)), Weather.NONE, Weather.SNOW)

	last_saved_position = _vec2_from_json(
		data.get("player_position", null),
		Vector2(float(data.get("last_saved_x", 0.0)), float(data.get("last_saved_y", 0.0)))
	)
	var loaded_facing := _vec2_from_json(data.get("player_facing", null), Vector2.DOWN)
	player_facing = loaded_facing.normalized() if loaded_facing.length_squared() > 0.01 else Vector2.DOWN

	var raw_heal: Variant = data.get("last_heal_point", null)
	if raw_heal is Dictionary:
		var hd: Dictionary = raw_heal as Dictionary
		last_heal_scene_path = str(hd.get("scene_path", ""))
		last_heal_position = _vec2_from_json(hd.get("position", null), Vector2.ZERO)
		last_heal_hub_name = str(hd.get("hub_name", "SAFETY"))
	else:
		last_heal_scene_path = str(data.get("last_heal_scene_path", ""))
		last_heal_position = Vector2(float(data.get("last_heal_x", 0.0)), float(data.get("last_heal_y", 0.0)))
		last_heal_hub_name = str(data.get("last_heal_hub_name", "SAFETY"))
	if last_heal_hub_name.is_empty():
		last_heal_hub_name = "SAFETY"

	_deserialize_building_exit(data.get("last_building_exit", {}))

	visited_zones = PackedStringArray()
	var raw_vz: Variant = data.get("visited_zones", ["basalt_haven"])
	if raw_vz is Array:
		for vz in (raw_vz as Array):
			var vz_s := str(vz).strip_edges().to_lower()
			if not vz_s.is_empty() and not visited_zones.has(vz_s):
				visited_zones.append(vz_s)
	if visited_zones.is_empty():
		visited_zones.append("basalt_haven")

	cleared_apex_trials.clear()
	var raw_trials: Variant = data.get("cleared_apex_trials", [])
	if raw_trials is Array:
		for tr in (raw_trials as Array):
			var tr_id := str(tr).strip_edges().to_lower()
			if not tr_id.is_empty() and not cleared_apex_trials.has(tr_id):
				cleared_apex_trials.append(tr_id)

	trial_emblems.clear()
	var raw_emblems: Variant = data.get("trial_emblems", [])
	if raw_emblems is Array:
		for em in (raw_emblems as Array):
			var em_str := str(em).strip_edges()
			if not em_str.is_empty() and not trial_emblems.has(em_str):
				trial_emblems.append(em_str)

	badges.clear()
	var raw_badges: Variant = data.get("badges", [])
	if raw_badges is Array:
		for b in (raw_badges as Array):
			badges.append(str(b))

	var loaded_story_flags: Variant = data.get("story_flags", data.get("flags", {}))
	story_flags = (loaded_story_flags as Dictionary).duplicate(true) if loaded_story_flags is Dictionary else {}
	flags = story_flags.duplicate(true)

	defeated_trainers.clear()
	var loaded_trainers: Variant = data.get("defeated_trainers", {})
	if loaded_trainers is Dictionary:
		for t_key in (loaded_trainers as Dictionary).keys():
			if bool((loaded_trainers as Dictionary)[t_key]):
				defeated_trainers[str(t_key).strip_edges().to_lower()] = true

	collected_pickups.clear()
	var loaded_pickups: Variant = data.get("collected_pickups", {})
	if loaded_pickups is Dictionary:
		for p_key in (loaded_pickups as Dictionary).keys():
			if bool((loaded_pickups as Dictionary)[p_key]):
				collected_pickups[str(p_key).strip_edges().to_lower()] = true

	legendary_states = {
		"ignition_fossil": "unencountered",
		"conduit_fossil": "unencountered",
		"extinction_fossil": "unencountered",
	}
	var loaded_leg: Variant = data.get("legendary_states", {})
	if loaded_leg is Dictionary:
		for f_key in (loaded_leg as Dictionary).keys():
			var clean_k := str(f_key).strip_edges().to_lower()
			var clean_v := str((loaded_leg as Dictionary)[f_key]).strip_edges().to_lower()
			if not clean_k.is_empty() and VALID_LEGENDARY_STATES.has(clean_v):
				legendary_states[clean_k] = clean_v
	_last_emitted_story_act = get_current_story_act()

	# Party & AmberBox Storage
	party.clear()
	var raw_party: Variant = data.get("party", [])
	if raw_party is Array:
		for entry in (raw_party as Array):
			if entry is Dictionary:
				party.append(_normalize_creature_dict(entry as Dictionary))

	storage_box.clear()
	var raw_box: Variant = data.get("amber_box", data.get("storage_box", []))
	if raw_box is Array:
		for entry in (raw_box as Array):
			if entry is Dictionary:
				storage_box.append(_normalize_creature_dict(entry as Dictionary))

	paleodex.clear()
	var loaded_dex: Variant = data.get("paleodex", {})
	if loaded_dex is Dictionary:
		for raw_key in (loaded_dex as Dictionary).keys():
			var key := str(raw_key).strip_edges().to_lower()
			var raw_entry: Variant = (loaded_dex as Dictionary)[raw_key]
			if not key.is_empty() and raw_entry is Dictionary:
				paleodex[key] = {
					"seen": bool((raw_entry as Dictionary).get("seen", false)),
					"caught": bool((raw_entry as Dictionary).get("caught", false)),
					"shiny": bool((raw_entry as Dictionary).get("shiny", false)),
				}

	# Endgame & Extinction Data
	tower_best_streak = maxi(0, int(data.get("tower_best_streak", 0)))
	tower_current_streak = maxi(0, int(data.get("tower_current_streak", 0)))
	is_tower_run_active = bool(data.get("is_tower_run_active", false))

	tower_party_backup.clear()
	var raw_backup: Variant = data.get("tower_party_backup", [])
	if raw_backup is Array:
		for entry in (raw_backup as Array):
			if entry is Dictionary:
				tower_party_backup.append(_normalize_creature_dict(entry as Dictionary))

	dojo_defeated_ids.clear()
	var raw_dojo: Variant = data.get("dojo_defeated_ids", [])
	if raw_dojo is Array:
		for d_id in (raw_dojo as Array):
			var clean_d := str(d_id).strip_edges().to_lower()
			if not clean_d.is_empty() and not dojo_defeated_ids.has(clean_d):
				dojo_defeated_ids.append(clean_d)

	extinction_memorial.clear()
	var raw_memorial: Variant = data.get("extinction_memorial", [])
	if raw_memorial is Array:
		for rec in (raw_memorial as Array):
			if rec is Dictionary:
				var rd: Dictionary = rec as Dictionary
				extinction_memorial.append({
					"display_name": str(rd.get("display_name", "???")),
					"species_id": str(rd.get("species_id", "kindlony")).strip_edges().to_lower(),
					"level": clampi(int(rd.get("level", 1)), 1, MAX_LEVEL),
					"fallen_zone": str(rd.get("fallen_zone", "unknown")).strip_edges().to_lower(),
				})

	extinction_zone_catches.clear()
	var raw_ez: Variant = data.get("extinction_zone_catches", {})
	if raw_ez is Dictionary:
		for zk in (raw_ez as Dictionary).keys():
			if bool((raw_ez as Dictionary)[zk]):
				extinction_zone_catches[str(zk).strip_edges().to_lower()] = true

	is_prime_sovereign = bool(data.get("is_prime_sovereign", false))
	hall_of_epochs_records.clear()
	var raw_hall: Variant = data.get("hall_of_epochs_records", [])
	if raw_hall is Array:
		for hrec in (raw_hall as Array):
			if hrec is Dictionary:
				var hd: Dictionary = hrec as Dictionary
				var snap_list: Array[Dictionary] = []
				var raw_snap: Variant = hd.get("party_snapshot", [])
				if raw_snap is Array:
					for sm in (raw_snap as Array):
						if sm is Dictionary:
							snap_list.append(_normalize_creature_dict(sm as Dictionary))
				hall_of_epochs_records.append({
					"recorded_at_unix": int(hd.get("recorded_at_unix", 0)),
					"playtime_seconds": maxf(0.0, float(hd.get("playtime_seconds", 0.0))),
					"is_extinction_mode": bool(hd.get("is_extinction_mode", false)),
					"party_snapshot": snap_list,
				})

	# Hidden Grottos ("Amber Hollows")
	_deserialize_grotto_states(data.get("grotto_states", {}))
	grotto_step_counter = maxi(0, int(data.get("grotto_step_counter", 0)))
	active_grotto_id = str(data.get("active_grotto_id", "")).strip_edges().to_lower()

	# Paleo-Tech Field Traversal Gear
	unlocked_field_gear = PackedStringArray()
	var raw_gear: Variant = data.get("unlocked_field_gear", [])
	if raw_gear is Array:
		for g_item in (raw_gear as Array):
			var g_key := str(g_item).strip_edges().to_lower()
			if FIELD_GEAR_CATALOG.has(g_key) and not unlocked_field_gear.has(g_key):
				unlocked_field_gear.append(g_key)

	# Research Board & Field Bounties
	claimed_research_rewards = PackedStringArray()
	var raw_claims: Variant = data.get("claimed_research_rewards", [])
	if raw_claims is Array:
		for c_item in (raw_claims as Array):
			var c_key := str(c_item).strip_edges().to_lower()
			if not c_key.is_empty() and not claimed_research_rewards.has(c_key):
				claimed_research_rewards.append(c_key)
	fossils_revived_count = maxi(0, int(data.get("fossils_revived_count", 0)))
	best_preserve_catch_run = maxi(0, int(data.get("best_preserve_catch_run", 0)))
	tower_total_wins = maxi(0, int(data.get("tower_total_wins", 0)))

	# Post-Game Fusion Archipelago & Rift Outbreaks
	fusion_dex_entries.clear()
	var raw_fdex: Variant = data.get("fusion_dex_entries", {})
	if raw_fdex is Dictionary:
		for fk in (raw_fdex as Dictionary).keys():
			var fv: Variant = (raw_fdex as Dictionary)[fk]
			if fv is Dictionary:
				fusion_dex_entries[str(fk).strip_edges().to_lower()] = (fv as Dictionary).duplicate(true)

	active_rift_outbreaks.clear()
	var raw_outbreaks: Variant = data.get("active_rift_outbreaks", {})
	if raw_outbreaks is Dictionary:
		for ok in (raw_outbreaks as Dictionary).keys():
			var ov: Variant = (raw_outbreaks as Dictionary)[ok]
			if ov is Dictionary:
				active_rift_outbreaks[str(ok).strip_edges().to_lower()] = (ov as Dictionary).duplicate(true)

	preferred_species_sprites.clear()
	var raw_pref_sprites: Variant = data.get("preferred_species_sprites", {})
	if raw_pref_sprites is Dictionary:
		for pk in (raw_pref_sprites as Dictionary).keys():
			var p_key := str(pk).strip_edges().to_lower()
			var p_val := str((raw_pref_sprites as Dictionary)[pk]).strip_edges().to_lower()
			if not p_key.is_empty() and not p_val.is_empty():
				preferred_species_sprites[p_key] = p_val

	tricore_shard_sources = PackedStringArray()
	var raw_tc_shards: Variant = data.get("tricore_shard_sources", [])
	if raw_tc_shards is Array:
		for raw_src in (raw_tc_shards as Array):
			var sk := str(raw_src).strip_edges().to_lower()
			if not sk.is_empty() and not tricore_shard_sources.has(sk):
				tricore_shard_sources.append(sk)

	# BW2-Style Epoch Medals
	unlocked_medals.clear()
	var raw_medals: Variant = data.get("unlocked_medals", {})
	if raw_medals is Dictionary:
		for raw_mid in (raw_medals as Dictionary).keys():
			var mid := str(raw_mid).strip_edges().to_lower()
			if mid.is_empty():
				continue
			var mv: Variant = (raw_medals as Dictionary)[raw_mid]
			if mv is Dictionary:
				var md := mv as Dictionary
				unlocked_medals[mid] = {
					"unlocked_at": int(md.get("unlocked_at", 0)),
					"count": maxi(1, int(md.get("count", 1))),
				}
			elif bool(mv):
				unlocked_medals[mid] = { "unlocked_at": 0, "count": 1 }

	medal_progress.clear()
	var raw_mprog: Variant = data.get("medal_progress", {})
	if raw_mprog is Dictionary:
		for raw_ck in (raw_mprog as Dictionary).keys():
			var ck := str(raw_ck).strip_edges().to_lower()
			if not ck.is_empty():
				medal_progress[ck] = maxi(0, int((raw_mprog as Dictionary)[raw_ck]))

	# Fossil Nursery & Egg Incubator
	nursery_parents.clear()
	var raw_np: Variant = data.get("nursery_parents", [])
	if raw_np is Array:
		for raw_p in (raw_np as Array):
			if raw_p is Dictionary and nursery_parents.size() < NurseryManager.MAX_PARENTS:
				nursery_parents.append(_normalize_creature_dict(raw_p as Dictionary))
	nursery_step_counter = maxi(0, int(data.get("nursery_step_counter", 0)))
	var raw_egg: Variant = data.get("nursery_egg_ready", {})
	if raw_egg is Dictionary and not (raw_egg as Dictionary).is_empty() and bool((raw_egg as Dictionary).get("is_egg", false)):
		nursery_egg_ready = _normalize_creature_dict(raw_egg as Dictionary)
	else:
		nursery_egg_ready = {}

	# Citadel gauntlet & Amber Preserve session state are strictly transient across saves/loads
	citadel_run_active = false
	citadel_cleared_councilors.clear()
	_reset_preserve_session_fields()
	_extinction_pending_fallen.clear()
	party_changed.emit()
	storage_box_changed.emit()
	wallet_changed.emit(wallet)
	battle_points_changed.emit(battle_points)


func get_backup_save_path(path: String = SAVE_PATH) -> String:
	if path.ends_with(".json"):
		return path.trim_suffix(".json") + ".bak"
	return path + ".bak"


func _atomic_write_text(target_path: String, content: String) -> bool:
	var tmp_path: String = target_path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(content)
	file.flush()
	var write_err := file.get_error()
	file.close()
	if write_err != OK:
		return false

	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_dst := ProjectSettings.globalize_path(target_path)
	var rename_err := DirAccess.rename_absolute(abs_tmp, abs_dst)
	if rename_err != OK:
		if FileAccess.file_exists(target_path):
			DirAccess.remove_absolute(abs_dst)
		rename_err = DirAccess.rename_absolute(abs_tmp, abs_dst)
		if rename_err != OK:
			return false
	return true


func _try_read_valid_save_dict(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {}
	var raw_text := FileAccess.get_file_as_string(path)
	if raw_text.strip_edges().is_empty():
		return {}
	var parser := JSON.new()
	if parser.parse(raw_text) == OK and parser.data is Dictionary:
		return parser.data as Dictionary
	return {}


func save_game(path: String = SAVE_PATH) -> bool:
	if is_inside_tree() and get_tree() != null:
		if get_tree().current_scene != null and not get_tree().current_scene.scene_file_path.is_empty():
			var cur_path := get_tree().current_scene.scene_file_path
			if (
				cur_path.begins_with("res://")
				and not cur_path.contains("title_screen")
				and not cur_path.contains("cinematic_intro")
				and not cur_path.contains("title_intro")
				and not cur_path.contains("arena_battle")
			):
				if cur_path.contains("amber_preserve_dome"):
					last_saved_scene_path = "res://overworld/amber_preserve_lobby.tscn"
				else:
					last_saved_scene_path = cur_path
		var pl := get_tree().get_first_node_in_group("player")
		if pl is Node2D:
			last_saved_position = (pl as Node2D).global_position
			if "facing_dir" in pl:
				var f_val: Variant = pl.get("facing_dir")
				if f_val is Vector2 and (f_val as Vector2).length_squared() > 0.01:
					player_facing = (f_val as Vector2).normalized()
		elif pl is Node3D:
			var p3 := (pl as Node3D).global_position
			last_saved_position = Vector2(p3.x, p3.z)

	var payload: Dictionary = to_save_dict()
	var json_str: String = JSON.stringify(payload, "\t")
	if not _atomic_write_text(path, json_str):
		push_warning("GameState: atomic save write failed for '%s'" % path)
		return false

	# Mirror verified valid save to .bak for automatic corruption recovery
	var bak_path := get_backup_save_path(path)
	_atomic_write_text(bak_path, json_str)

	game_saved.emit(path)
	return true


func load_game(path: String = SAVE_PATH) -> bool:
	var candidates: Array[String] = [path]
	var bak_path := get_backup_save_path(path)
	if not candidates.has(bak_path):
		candidates.append(bak_path)
	var alt_bak := path + ".bak"
	if not candidates.has(alt_bak):
		candidates.append(alt_bak)
	if path == SAVE_PATH and not candidates.has(LEGACY_SAVE_PATH):
		candidates.append(LEGACY_SAVE_PATH)

	var loaded_dict: Dictionary = {}
	var used_path := ""
	for cand in candidates:
		loaded_dict = _try_read_valid_save_dict(cand)
		if not loaded_dict.is_empty():
			used_path = cand
			break

	if loaded_dict.is_empty():
		if FileAccess.file_exists(path):
			push_warning("GameState: save file is corrupted and no valid backup exists: %s" % path)
		return false

	from_save_dict(loaded_dict)
	# Self-heal primary save file if we recovered from .bak
	if used_path != path and (used_path == bak_path or used_path == alt_bak):
		_atomic_write_text(path, JSON.stringify(loaded_dict, "\t"))
	game_loaded.emit(used_path)
	return true


func has_save_file(path: String = SAVE_PATH) -> bool:
	if not _try_read_valid_save_dict(path).is_empty():
		return true
	if not _try_read_valid_save_dict(get_backup_save_path(path)).is_empty():
		return true
	if path == SAVE_PATH and not _try_read_valid_save_dict(LEGACY_SAVE_PATH).is_empty():
		return true
	return false


func format_playtime(total_seconds: float) -> String:
	var clamped := maxi(0, int(floor(total_seconds)))
	var hours := clamped / 3600
	var minutes := (clamped % 3600) / 60
	return "%02d:%02d" % [hours, minutes]


func get_save_preview(path: String = SAVE_PATH) -> Dictionary:
	var parsed_dict := _try_read_valid_save_dict(path)
	if parsed_dict.is_empty():
		parsed_dict = _try_read_valid_save_dict(get_backup_save_path(path))
	if parsed_dict.is_empty() and path == SAVE_PATH:
		parsed_dict = _try_read_valid_save_dict(LEGACY_SAVE_PATH)
	if parsed_dict.is_empty():
		return { "exists": false }

	var data: Dictionary = _migrate_save_dict(parsed_dict)
	var dex_caught: int = 0
	var dex_seen: int = 0
	var raw_dex: Variant = data.get("paleodex", {})
	if raw_dex is Dictionary:
		for raw_entry in (raw_dex as Dictionary).values():
			if raw_entry is Dictionary:
				if bool((raw_entry as Dictionary).get("caught", false)):
					dex_caught += 1
				if bool((raw_entry as Dictionary).get("seen", false)):
					dex_seen += 1

	var party_preview: Array[Dictionary] = []
	var party_species_ids: Array[String] = []
	var raw_party: Variant = data.get("party", [])
	if raw_party is Array:
		for raw_mon in (raw_party as Array):
			if raw_mon is Dictionary:
				var m: Dictionary = raw_mon as Dictionary
				var sp_id := str(m.get("species_id", "kindlony")).strip_edges().to_lower()
				party_species_ids.append(sp_id)
				party_preview.append({
					"species_id": sp_id,
					"level": clampi(int(m.get("level", 1)), 1, MAX_LEVEL),
					"is_shiny": bool(m.get("is_shiny", m.get("shiny", false))),
				})

	var trials_arr: Array = data.get("cleared_apex_trials", []) if data.get("cleared_apex_trials", []) is Array else []
	var secs: float = maxf(0.0, float(data.get("playtime_seconds", 0.0)))
	var t_name := str(data.get("trainer_name", "SCOUT")).strip_edges()
	if t_name.is_empty():
		t_name = "SCOUT"
	var scene_p := str(data.get("last_saved_scene_path", "res://scenes/overworld/basalt_haven.tscn"))
	if scene_p.is_empty():
		scene_p = "res://scenes/overworld/basalt_haven.tscn"
	var is_ext := bool(data.get("is_extinction_mode", str(data.get("ruleset_mode", "standard")) == "extinction"))
	var saved_pos := _vec2_from_json(
		data.get("player_position", null),
		Vector2(float(data.get("last_saved_x", 0.0)), float(data.get("last_saved_y", 0.0)))
	)

	var is_sovereign := bool(data.get("is_prime_sovereign", false))
	var fusion_unlocked := bool(data.get("fusion_region_unlocked", is_sovereign))

	return {
		"exists": true,
		"schema_version": int(data.get("schema_version", SAVE_SCHEMA_VERSION)),
		"trainer_name": t_name,
		"trainer_style": str(data.get("trainer_style", "scout_a")),
		"is_extinction_mode": is_ext,
		"ruleset_mode": "extinction" if is_ext else "standard",
		"is_prime_sovereign": is_sovereign,
		"fusion_region_unlocked": fusion_unlocked,
		"trials_cleared": trials_arr.size(),
		"cleared_trials": trials_arr.size(),
		"total_trials": APEX_TRIALS.size(),
		"paleodex_caught": dex_caught,
		"paleodex_seen": dex_seen,
		"playtime_seconds": secs,
		"playtime_formatted": format_playtime(secs),
		"party_species_ids": party_species_ids,
		"party_species": party_preview,
		"scene_path": scene_p,
		"position": saved_pos,
	}


func reset_for_new_game(delete_existing_save: bool = false, path: String = SAVE_PATH) -> void:
	# Note: Global TrainerSettings (user://trainer_settings.cfg) are intentionally preserved!
	EpochMedalManager.dismiss_active_toast()
	if delete_existing_save:
		for rm_p in [path, get_backup_save_path(path), path + ".bak"]:
			if FileAccess.file_exists(rm_p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(rm_p))
	trainer_name = "SCOUT"
	trainer_style = "scout_a"
	ruleset_mode = "standard"
	player_starter_id = ""
	rival_starter_id = ""
	playtime_seconds = 0.0
	last_saved_scene_path = "res://scenes/overworld/basalt_haven.tscn"
	last_saved_position = Vector2.ZERO
	player_facing = Vector2.DOWN
	wallet = 1000
	battle_points = 0
	game_tokens = 0
	amber_flip_level = MIN_AMBER_FLIP_LEVEL
	expedition_ore = 0
	saved_expedition_routes.clear()
	captured_expedition_legendaries.clear()
	is_expedition_run_active = false
	expedition_party_backup.clear()
	bag = {
		"potion": 5,
		"super_potion": 1,
		"full_heal": 1,
		"revive": 1,
		"amber_orb": 5,
	}
	badges.clear()
	flags.clear()
	story_flags.clear()
	defeated_trainers.clear()
	collected_pickups.clear()
	cleared_apex_trials.clear()
	trial_emblems.clear()
	active_trial_id = ""
	pending_completed_trial_id = ""
	legendary_states = {
		"ignition_fossil": "unencountered",
		"conduit_fossil": "unencountered",
		"extinction_fossil": "unencountered",
	}
	_last_emitted_story_act = 1
	paleodex.clear()
	shiny_charm_awarded = false
	party.clear()
	storage_box.clear()
	tower_best_streak = 0
	tower_current_streak = 0
	is_tower_run_active = false
	tower_party_backup.clear()
	dojo_defeated_ids.clear()
	extinction_memorial.clear()
	extinction_zone_catches.clear()
	_extinction_pending_fallen.clear()
	citadel_run_active = false
	citadel_cleared_councilors.clear()
	is_prime_sovereign = false
	hall_of_epochs_records.clear()
	_reset_preserve_session_fields()
	preserve_active_era = "Triassic"
	preserve_active_weather = "clear"
	grotto_states.clear()
	grotto_step_counter = 0
	active_grotto_id = ""
	unlocked_field_gear = PackedStringArray()
	claimed_research_rewards = PackedStringArray()
	fossils_revived_count = 0
	best_preserve_catch_run = 0
	tower_total_wins = 0
	fusion_dex_entries.clear()
	active_rift_outbreaks.clear()
	preferred_species_sprites.clear()
	tricore_shard_sources = PackedStringArray()
	unlocked_medals.clear()
	medal_progress.clear()
	nursery_parents.clear()
	nursery_step_counter = 0
	nursery_egg_ready = {}
	current_habitat_id = "fernhollow_camp"
	current_overworld_weather = Weather.NONE
	visited_zones = PackedStringArray(["basalt_haven"])
	current_zone_id = "basalt_haven"
	fast_travel_locked = false
	pending_warp_spawn_id = ""
	return_overworld_state.clear()
	clear_last_building_exit()
	pending_battle_context.clear()
	last_heal_scene_path = ""
	last_heal_position = Vector2.ZERO
	last_heal_hub_name = "SAFETY"
	party_changed.emit()
	storage_box_changed.emit()
	wallet_changed.emit(wallet)
	battle_points_changed.emit(battle_points)


func apply_settings(new_settings: Dictionary, auto_save: bool = false) -> void:
	TrainerSettings.apply_from_dict(new_settings, auto_save)
	settings = TrainerSettings.to_dict()
	settings_changed.emit(settings.duplicate(true))


func get_typewriter_cps() -> float:
	return TrainerSettings.get_typewriter_cps()


func _normalize_creature_dict(entry: Dictionary) -> Dictionary:
	var mon: Dictionary = entry.duplicate(true)
	var sp_id := str(mon.get("species_id", "kindlony")).strip_edges().to_lower()
	mon["species_id"] = sp_id
	var sp: Dictionary = get_species_data(sp_id)
	if str(mon.get("display_name", "")).is_empty():
		mon["display_name"] = str(sp.get("display_name", sp_id.capitalize()))
	mon["is_nicknamed"] = bool(mon.get("is_nicknamed", false))
	mon["level"] = clampi(int(mon.get("level", 1)), 1, MAX_LEVEL)
	mon["exp"] = maxi(0, int(mon.get("exp", 0)))
	var nat := str(mon.get("nature", "")).strip_edges().to_lower()
	if nat.is_empty() or not NATURES.has(nat):
		nat = get_random_nature()
	mon["nature"] = nat
	var nat_ov := str(mon.get("nature_stat_override", "")).strip_edges().to_lower()
	mon["nature_stat_override"] = nat_ov if NATURES.has(nat_ov) else ""
	mon["hidden_ability_unlocked"] = bool(mon.get("hidden_ability_unlocked", false))
	if not (mon.get("base_stats") is Dictionary) or (mon["base_stats"] as Dictionary).is_empty():
		mon["base_stats"] = (sp.get("base_stats", {
			"hp": 55, "atk": 55, "def": 55, "sp_atk": 55, "sp_def": 55, "spd": 55,
		}) as Dictionary).duplicate(true)
	else:
		var clean_bs: Dictionary = {}
		var raw_bs: Dictionary = mon["base_stats"] as Dictionary
		for k in EV_STAT_KEYS:
			clean_bs[k] = maxi(1, int(raw_bs.get(k, 55)))
		mon["base_stats"] = clean_bs
	var clean_moves: Array[String] = []
	if mon.get("moves") is Array:
		for mv in (mon["moves"] as Array):
			var mv_s := str(mv).strip_edges().to_lower()
			if not mv_s.is_empty():
				clean_moves.append(mv_s)
	mon["moves"] = clean_moves
	var clean_types: Array[String] = []
	if mon.get("types") is Array:
		for tp in (mon["types"] as Array):
			var tp_s := str(tp).strip_edges()
			if not tp_s.is_empty():
				clean_types.append(tp_s)
	if clean_types.is_empty():
		for tp in (sp.get("types", ["Normal"]) as Array):
			clean_types.append(str(tp))
	mon["types"] = clean_types
	mon["held_item"] = str(mon.get("held_item", "")).strip_edges().to_lower()
	mon["status"] = str(mon.get("status", ""))
	mon["ability"] = str(mon.get("ability", ""))
	mon["is_shiny"] = bool(mon.get("is_shiny", mon.get("shiny", false)))
	mon["selected_sprite_key"] = str(mon.get("selected_sprite_key", "")).strip_edges().to_lower()
	var oz := str(mon.get("origin_zone", current_zone_id)).strip_edges().to_lower()
	mon["origin_zone"] = oz if not oz.is_empty() else "basalt_haven"
	if mon.get("ivs") is Dictionary and not (mon["ivs"] as Dictionary).is_empty():
		var clean_ivs: Dictionary = {}
		var raw_ivs: Dictionary = mon["ivs"] as Dictionary
		for k in EV_STAT_KEYS:
			clean_ivs[k] = clampi(int(raw_ivs.get(k, 0)), 0, 31)
		mon["ivs"] = clean_ivs
	_ensure_member_evs(mon)
	var saved_hp_present := mon.has("hp")
	var saved_hp := int(mon.get("hp", 0))
	_recalculate_member_stats(mon)
	if saved_hp_present:
		mon["hp"] = clampi(saved_hp, 0, int(mon.get("max_hp", 1)))
	else:
		mon["hp"] = int(mon.get("max_hp", 1))
	if bool(mon.get("is_fused", false)):
		var h_sp := str(mon.get("head_species_id", mon.get("head_id", ""))).strip_edges().to_lower()
		var b_sp := str(mon.get("body_species_id", mon.get("body_id", ""))).strip_edges().to_lower()
		mon["head_id"] = h_sp
		mon["body_id"] = b_sp
		mon["head_species_id"] = h_sp
		mon["body_species_id"] = b_sp
		mon["fusion_sprite_variant"] = FusionSpriteBuilder.normalize_variant(str(mon.get("fusion_sprite_variant", FusionSpriteBuilder.VARIANT_BADASS)))
		mon["fusion_sprite_index"] = maxi(0, int(mon.get("fusion_sprite_index", 0)))
	if bool(mon.get("is_triple_fused", false)):
		mon["is_fused"] = true
		mon["is_triple_fused"] = true
		mon["triple_trio_id"] = str(mon.get("triple_trio_id", "")).strip_edges().to_lower()
		mon["is_unstable_chimera"] = bool(mon.get("is_unstable_chimera", false))
		var norm_tids: Array[String] = []
		if mon.get("triple_species_ids") is Array:
			for raw_tid in (mon["triple_species_ids"] as Array):
				var ts := str(raw_tid).strip_edges().to_lower()
				if not ts.is_empty():
					norm_tids.append(ts)
		mon["triple_species_ids"] = norm_tids
	if bool(mon.get("is_egg", false)):
		mon["is_egg"] = true
		mon["hp"] = 0
		mon["egg_species_id"] = str(mon.get("egg_species_id", sp_id)).strip_edges().to_lower()
		mon["hatch_steps_remaining"] = maxi(0, int(mon.get("hatch_steps_remaining", NurseryManager.DEFAULT_HATCH_STEPS)))
		mon["hatch_steps_total"] = maxi(1, int(mon.get("hatch_steps_total", NurseryManager.DEFAULT_HATCH_STEPS)))
		mon["egg_accent_hex"] = str(mon.get("egg_accent_hex", "ffb020"))
		mon["egg_parent_a_species"] = str(mon.get("egg_parent_a_species", "")).strip_edges().to_lower()
		mon["egg_parent_b_species"] = str(mon.get("egg_parent_b_species", "")).strip_edges().to_lower()
		mon["egg_is_masuda"] = bool(mon.get("egg_is_masuda", false))
	return mon


# ==============================================================================
# A. Full Party Heal
# ==============================================================================

func heal_full_party(auto_save: bool = true) -> void:
	for member in party:
		if not (member is Dictionary):
			continue
		if bool(member.get("is_egg", false)):
			member["hp"] = 0
			continue
		var max_hp_val: int = maxi(1, int(member.get("max_hp", member.get("hp", 1))))
		member["hp"] = max_hp_val
		member["status"] = ""
		if member.has("move_cooldowns"):
			var cds = member["move_cooldowns"]
			if cds is Dictionary:
				cds.clear()
			elif cds is Array:
				cds.clear()

	if get_tree() != null:
		for node in get_tree().get_nodes_in_group("player_battlers"):
			if node is ArenaBattler:
				node.hp = node.max_hp
				node.state = ArenaBattler.State.IDLE
				node.clear_status()
				node.reset_move_cooldowns()

	party_healed.emit()
	if auto_save:
		save_game()


# ==============================================================================
# B. White-Out, Respawn Tracking & Wallet Penalty
# ==============================================================================

func set_last_healing_hub(scene_path: String, respawn_pos: Vector2, hub_name: String = "", auto_save: bool = true) -> void:
	last_heal_scene_path = scene_path
	last_heal_position = respawn_pos
	if not hub_name.strip_edges().is_empty():
		last_heal_hub_name = hub_name.strip_edges()
	if auto_save:
		save_game()


func is_party_wiped() -> bool:
	if party.is_empty():
		return false
	for member in party:
		if bool(member.get("is_egg", false)):
			continue
		if int(member.get("hp", 0)) > 0:
			return false
	return true


func get_first_battle_ready_party_index() -> int:
	for i in range(party.size()):
		var member: Dictionary = party[i]
		if bool(member.get("is_egg", false)):
			continue
		if int(member.get("hp", 0)) > 0:
			return i
	return -1


func consume_pending_respawn() -> Variant:
	if not _has_pending_respawn:
		return null
	_has_pending_respawn = false
	var pos := _pending_respawn_position
	_pending_respawn_position = Vector2.ZERO
	return pos


func apply_white_out_wallet_penalty() -> int:
	if wallet <= 0:
		return 0
	var lost_amount: int = maxi(1, int(round(float(wallet) * WHITE_OUT_PENALTY_RATE)))
	lost_amount = mini(wallet, lost_amount)
	wallet -= lost_amount
	wallet_changed.emit(wallet)
	return lost_amount


func trigger_white_out(fallback_scene_path: String = "", banner_font: Font = null) -> void:
	if _is_whiting_out:
		return
	_is_whiting_out = true

	var target_scene: String = last_heal_scene_path if not last_heal_scene_path.is_empty() else fallback_scene_path

	# 1. Persistent CanvasLayer child of GameState so it survives scene changes
	var overlay := CanvasLayer.new()
	overlay.name = "WhiteOutOverlay"
	overlay.layer = 100
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(overlay)

	var fade_rect := ColorRect.new()
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(fade_rect)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)

	var banner_panel := PanelContainer.new()
	banner_panel.visible = false
	banner_panel.add_theme_stylebox_override("panel", _make_popup_panel_style(Color(0.07, 0.06, 0.09, 0.96), Color(0.92, 0.35, 0.32)))
	center.add_child(banner_panel)

	var banner_label := Label.new()
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner_label.custom_minimum_size = Vector2(280, 0)
	banner_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86))
	banner_label.add_theme_font_size_override("font_size", 10)
	if banner_font != null:
		banner_label.add_theme_font_override("font", banner_font)
	banner_panel.add_child(banner_label)

	# 2. Fade black rect to alpha 1.0 (0.45s)
	var fade_in := create_tween()
	fade_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_in.tween_property(fade_rect, "color:a", 1.0, 0.45)
	await fade_in.finished

	# 3. Deduct wallet penalty and display scurried-back banner (hold 2.2s)
	var lost_amount: int = apply_white_out_wallet_penalty()
	var hub_label: String = last_heal_hub_name if not last_heal_hub_name.is_empty() else "SAFETY"
	var msg: String = "YOU SCURRIED BACK TO %s\nTO PROTECT YOUR EXHAUSTED PARTY!" % hub_label.to_upper()
	if lost_amount > 0:
		msg += "\n\nYOU DROPPED %dG IN THE PANIC!" % lost_amount
	banner_label.text = msg
	banner_panel.visible = true

	await get_tree().create_timer(2.2, true).timeout
	banner_panel.visible = false

	# 4. Heal party without auto-saving, reset transient Citadel gauntlet, set pending respawn, save, emit signal
	reset_citadel_run()
	heal_full_party(false)
	_has_pending_respawn = true
	_pending_respawn_position = last_heal_position
	save_game()
	white_out_triggered.emit()

	if get_tree() != null:
		get_tree().paused = false
		if not target_scene.is_empty() and ResourceLoader.exists(target_scene):
			get_tree().change_scene_to_file(target_scene)
		await get_tree().process_frame
		await get_tree().process_frame

	# 5. Fade back to alpha 0.0 (0.40s), free overlay, clear flag
	var fade_out := create_tween()
	fade_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_out.tween_property(fade_rect, "color:a", 0.0, 0.40)
	await fade_out.finished

	if is_instance_valid(overlay):
		overlay.queue_free()
	_is_whiting_out = false


# ==============================================================================
# C. Amulet Coin (2x Battle Prize)
# ==============================================================================

func reset_battle_rewards() -> void:
	_amulet_coin_active = false


func mark_amulet_coin_active() -> bool:
	if _amulet_coin_active:
		return false
	_amulet_coin_active = true
	return true


func is_amulet_coin_active() -> bool:
	return _amulet_coin_active


func award_battle_prize(base_amount: int, auto_save: bool = true) -> Dictionary:
	var clean_base: int = maxi(0, base_amount)
	var doubled: bool = _amulet_coin_active
	var total: int = clean_base * 2 if doubled else clean_base
	wallet += total
	wallet_changed.emit(wallet)
	_amulet_coin_active = false
	if auto_save:
		save_game()
	return {
		"base": clean_base,
		"total": total,
		"doubled": doubled,
	}


# ==============================================================================
# D. Lucky Egg, EXP Curve & Level-Up Stat Growth
# ==============================================================================

func has_lucky_egg(party_index: int) -> bool:
	if party_index < 0 or party_index >= party.size():
		return false
	return str(party[party_index].get("held_item", "")) == "lucky_egg"


func get_exp_for_next_level(level: int) -> int:
	var lv: int = maxi(1, level)
	var next_lv: int = lv + 1
	return maxi(1, (next_lv * next_lv * next_lv) - (lv * lv * lv))


func _recalculate_member_stats(member: Dictionary) -> Dictionary:
	var lv := clampi(int(member.get("level", 1)), 1, MAX_LEVEL)
	var base_stats: Dictionary = member.get("base_stats", {
		"hp": 60, "atk": 60, "def": 60, "sp_atk": 60, "sp_def": 60, "spd": 60,
	})
	var evs := _ensure_member_evs(member)

	var nature_id := str(member.get("nature", "")).strip_edges().to_lower()
	if not NATURES.has(nature_id):
		nature_id = get_random_nature()
		member["nature"] = nature_id
	var stat_nature_id := get_effective_nature(member)

	var had_max_hp := member.has("max_hp")
	var old_max_hp := maxi(1, int(member.get("max_hp", 1)))
	var old_atk := int(member.get("atk", 10))
	var old_def := int(member.get("def", 10))
	var old_sp_atk := int(member.get("sp_atk", 10))
	var old_sp_def := int(member.get("sp_def", 10))
	var old_spd := int(member.get("spd", 10))

	var hp_ev_bonus: float = floor(float(evs["hp"]) / 4.0)
	var atk_ev_bonus: float = floor(float(evs["atk"]) / 4.0)
	var def_ev_bonus: float = floor(float(evs["def"]) / 4.0)
	var spa_ev_bonus: float = floor(float(evs["sp_atk"]) / 4.0)
	var spd_ev_bonus: float = floor(float(evs["sp_def"]) / 4.0)
	var spe_ev_bonus: float = floor(float(evs["spd"]) / 4.0)

	var ivs: Dictionary = (member["ivs"] as Dictionary) if (member.get("ivs") is Dictionary) else {}
	var hp_iv: float = clampf(float(ivs.get("hp", 0)), 0.0, 31.0)
	var atk_iv: float = clampf(float(ivs.get("atk", 0)), 0.0, 31.0)
	var def_iv: float = clampf(float(ivs.get("def", 0)), 0.0, 31.0)
	var spa_iv: float = clampf(float(ivs.get("sp_atk", 0)), 0.0, 31.0)
	var spd_iv: float = clampf(float(ivs.get("sp_def", 0)), 0.0, 31.0)
	var spe_iv: float = clampf(float(ivs.get("spd", 0)), 0.0, 31.0)

	var new_max_hp := maxi(1, int(floor(((2.0 * float(base_stats.get("hp", 60)) + hp_iv + hp_ev_bonus) * lv) / 100.0)) + lv + 10)
	var new_atk := maxi(1, int(floor((floor(((2.0 * float(base_stats.get("atk", 60)) + atk_iv + atk_ev_bonus) * lv) / 100.0) + 5.0) * get_nature_modifier(stat_nature_id, "atk"))))
	var new_def := maxi(1, int(floor((floor(((2.0 * float(base_stats.get("def", 60)) + def_iv + def_ev_bonus) * lv) / 100.0) + 5.0) * get_nature_modifier(stat_nature_id, "def"))))
	var new_sp_atk := maxi(1, int(floor((floor(((2.0 * float(base_stats.get("sp_atk", base_stats.get("spa", 60))) + spa_iv + spa_ev_bonus) * lv) / 100.0) + 5.0) * get_nature_modifier(stat_nature_id, "sp_atk"))))
	var new_sp_def := maxi(1, int(floor((floor(((2.0 * float(base_stats.get("sp_def", 60)) + spd_iv + spd_ev_bonus) * lv) / 100.0) + 5.0) * get_nature_modifier(stat_nature_id, "sp_def"))))
	var new_spd := maxi(1, int(floor((floor(((2.0 * float(base_stats.get("spd", base_stats.get("spe", 60))) + spe_iv + spe_ev_bonus) * lv) / 100.0) + 5.0) * get_nature_modifier(stat_nature_id, "spd"))))

	var hp_gain := maxi(0, new_max_hp - old_max_hp) if had_max_hp else 0
	member["max_hp"] = new_max_hp
	if not member.has("hp"):
		member["hp"] = new_max_hp
	elif int(member.get("hp", 0)) > 0:
		member["hp"] = mini(new_max_hp, int(member["hp"]) + hp_gain)

	member["atk"] = new_atk
	member["def"] = new_def
	member["sp_atk"] = new_sp_atk
	member["sp_def"] = new_sp_def
	member["spd"] = new_spd

	return {
		"max_hp": hp_gain,
		"atk": maxi(0, new_atk - old_atk),
		"def": maxi(0, new_def - old_def),
		"sp_atk": maxi(0, new_sp_atk - old_sp_atk),
		"sp_def": maxi(0, new_sp_def - old_sp_def),
		"spd": maxi(0, new_spd - old_spd),
	}


# ==============================================================================
# Effort Values (EVs) & Macho Brace
# ==============================================================================

func _ensure_member_evs(member: Dictionary) -> Dictionary:
	var evs: Variant = member.get("evs", {})
	if not (evs is Dictionary):
		evs = {}
	var ev_dict: Dictionary = evs
	for key in EV_STAT_KEYS:
		ev_dict[key] = clampi(int(ev_dict.get(key, 0)), 0, MAX_EV_PER_STAT)
	member["evs"] = ev_dict
	return ev_dict


func get_total_evs(member: Dictionary) -> int:
	var evs := _ensure_member_evs(member)
	var total := 0
	for key in EV_STAT_KEYS:
		total += int(evs[key])
	return total


func award_party_evs(party_index: int, ev_yield: Dictionary, auto_save: bool = true) -> Dictionary:
	if party_index < 0 or party_index >= party.size():
		return {}

	var member: Dictionary = party[party_index]
	var evs := _ensure_member_evs(member)
	var remaining_total := maxi(0, MAX_TOTAL_EV - get_total_evs(member))
	if remaining_total <= 0:
		return {}

	var held_item := str(member.get("held_item", "")).strip_edges().to_lower()
	var ev_mult := 2 if held_item == "macho_brace" else 1

	var gained: Dictionary = {}
	for raw_key in ev_yield.keys():
		var key := str(raw_key).strip_edges().to_lower()
		if not EV_STAT_KEYS.has(key) or remaining_total <= 0:
			continue

		var raw_amount := maxi(0, int(ev_yield[raw_key])) * ev_mult
		if raw_amount <= 0:
			continue

		var cur_val := int(evs[key])
		var stat_room := maxi(0, MAX_EV_PER_STAT - cur_val)
		var to_add := mini(raw_amount, mini(stat_room, remaining_total))
		if to_add > 0:
			evs[key] = cur_val + to_add
			remaining_total -= to_add
			gained[key] = to_add

	if gained.is_empty():
		return {}

	_recalculate_member_stats(member)
	party_evs_changed.emit(party_index, evs.duplicate())
	party_changed.emit()
	if auto_save:
		save_game()

	return gained


func reset_party_evs(party_index: int, stat_key: String = "", auto_save: bool = true) -> bool:
	if party_index < 0 or party_index >= party.size():
		return false

	var member: Dictionary = party[party_index]
	var evs := _ensure_member_evs(member)
	var key := stat_key.strip_edges().to_lower()

	if key == "":
		for k in EV_STAT_KEYS:
			evs[k] = 0
	elif EV_STAT_KEYS.has(key):
		evs[key] = 0
	else:
		return false

	_recalculate_member_stats(member)
	party_evs_changed.emit(party_index, evs.duplicate())
	party_changed.emit()
	if auto_save:
		save_game()
	return true


func get_usable_vitamin_item_ids() -> Array[String]:
	var result: Array[String] = []
	for item_id in VITAMINS.keys():
		if int(bag.get(item_id, 0)) > 0:
			result.append(str(item_id))
	return result


func can_use_vitamin(party_index: int, item_id: String) -> bool:
	if party_index < 0 or party_index >= party.size():
		return false
	var key := item_id.strip_edges().to_lower()
	if not VITAMINS.has(key) or int(bag.get(key, 0)) <= 0:
		return false

	var member: Dictionary = party[party_index]
	if bool(member.get("is_egg", false)):
		return false
	if get_total_evs(member) >= MAX_TOTAL_EV:
		return false

	var stat_key := str(VITAMINS[key]["stat"])
	var evs := _ensure_member_evs(member)
	return int(evs.get(stat_key, 0)) < MAX_EV_PER_STAT


func use_vitamin(party_index: int, item_id: String, auto_save: bool = true) -> Dictionary:
	if not can_use_vitamin(party_index, item_id):
		return { "ok": false, "gained": 0, "stat": "" }

	var key := item_id.strip_edges().to_lower()
	var stat_key := str(VITAMINS[key]["stat"])
	var member: Dictionary = party[party_index]
	var evs := _ensure_member_evs(member)

	var remaining_total := maxi(0, MAX_TOTAL_EV - get_total_evs(member))
	var stat_room := maxi(0, MAX_EV_PER_STAT - int(evs[stat_key]))
	var to_add := mini(VITAMIN_EV_AMOUNT, mini(stat_room, remaining_total))
	if to_add <= 0:
		return { "ok": false, "gained": 0, "stat": stat_key }

	evs[stat_key] = int(evs[stat_key]) + to_add
	bag[key] = maxi(0, int(bag.get(key, 0)) - 1)
	if int(bag[key]) == 0:
		bag.erase(key)

	_recalculate_member_stats(member)
	party_evs_changed.emit(party_index, evs.duplicate())
	party_changed.emit()
	if auto_save:
		save_game()

	return { "ok": true, "gained": to_add, "stat": stat_key }


func add_exp_to_member(party_index: int, base_exp: int, auto_save: bool = true) -> Dictionary:
	return award_party_exp(party_index, base_exp, auto_save)


func award_party_exp(party_index: int, base_exp: int, auto_save: bool = true) -> Dictionary:
	if party_index < 0 or party_index >= party.size():
		return {
			"base": 0,
			"total": 0,
			"boosted": false,
			"levels_gained": 0,
			"new_level": 0,
			"level_cap_reached": false,
			"level_cap": get_current_level_cap(),
		}

	var clean_base: int = maxi(0, base_exp)
	var member: Dictionary = party[party_index]
	if bool(member.get("is_egg", false)):
		return {
			"base": 0,
			"total": 0,
			"boosted": false,
			"levels_gained": 0,
			"new_level": 1,
			"level_cap_reached": false,
			"level_cap": get_current_level_cap(),
		}
	var cur_level: int = clampi(int(member.get("level", 1)), 1, MAX_LEVEL)
	var boosted: bool = has_lucky_egg(party_index)
	var total_exp: int = int(round(float(clean_base) * LUCKY_EGG_EXP_MULT)) if boosted else clean_base
	var effective_cap: int = clampi(get_current_level_cap(), 1, MAX_LEVEL)
	var cap_hit: bool = false

	if cur_level >= MAX_LEVEL:
		member["level_cap_reached"] = false
		return {
			"base": clean_base,
			"total": 0,
			"boosted": boosted,
			"levels_gained": 0,
			"new_level": cur_level,
			"level_cap_reached": false,
			"level_cap": effective_cap,
		}

	# Level-cap enforcement: clamp EXP at 1 point shy of the next level until next Apex Trial is cleared
	if cur_level >= effective_cap:
		var max_capped_exp := maxi(0, get_exp_for_next_level(cur_level) - 1)
		var next_exp := mini(max_capped_exp, maxi(0, int(member.get("exp", 0))) + total_exp)
		member["exp"] = next_exp
		member["level_cap_reached"] = true
		party_level_cap_reached.emit(party_index, effective_cap)
		if auto_save:
			save_game()
		return {
			"base": clean_base,
			"total": total_exp,
			"boosted": boosted,
			"levels_gained": 0,
			"new_level": cur_level,
			"level_cap_reached": true,
			"level_cap": effective_cap,
			"notice": "LEVEL CAP REACHED",
		}

	var cur_exp: int = maxi(0, int(member.get("exp", 0))) + total_exp
	var levels_gained: int = 0

	while cur_level < effective_cap:
		var threshold: int = get_exp_for_next_level(cur_level)
		if cur_exp < threshold:
			break
		cur_exp -= threshold
		cur_level += 1
		levels_gained += 1
		member["level"] = cur_level

		var stat_gains: Dictionary = _recalculate_member_stats(member)
		party_leveled_up.emit(party_index, cur_level, stat_gains)

		# Check learnset moves at new level (supports both unfused & dual-half fused creatures)
		var species_id: String = str(member.get("species_id", "")).to_lower()
		var move_sources: Array[String] = []
		if bool(member.get("is_fused", false)):
			var fh := str(member.get("head_species_id", member.get("head_id", ""))).strip_edges().to_lower()
			var fb := str(member.get("body_species_id", member.get("body_id", ""))).strip_edges().to_lower()
			if not fh.is_empty():
				move_sources.append(fh)
			if not fb.is_empty() and fb != fh:
				move_sources.append(fb)
		else:
			move_sources.append(species_id)

		for src_sp in move_sources:
			var new_moves := get_moves_learned_at_level(src_sp, cur_level)
			for move_id in new_moves:
				if not (member["moves"] as Array).has(move_id):
					_queue_move_learn(party_index, move_id)

		# Check level-up evolution (unfused OR either half of a fused creature)
		if can_member_evolve_at_level(member, cur_level):
			if has_everstone(party_index):
				party_evolution_prevented.emit(party_index, "everstone")
			else:
				_queue_evolution(party_index)

	if cur_level >= effective_cap and cur_level < MAX_LEVEL:
		var cap_threshold := get_exp_for_next_level(cur_level)
		if cur_exp >= cap_threshold:
			cur_exp = maxi(0, cap_threshold - 1)
			cap_hit = true

	member["level"] = cur_level
	member["exp"] = 0 if cur_level >= MAX_LEVEL else cur_exp
	member["level_cap_reached"] = cap_hit
	if cap_hit:
		party_level_cap_reached.emit(party_index, effective_cap)

	if levels_gained > 0:
		party_changed.emit()

	if auto_save:
		save_game()

	_advance_pending_popups()

	return {
		"base": clean_base,
		"total": total_exp,
		"boosted": boosted,
		"levels_gained": levels_gained,
		"new_level": cur_level,
		"level_cap_reached": cap_hit,
		"level_cap": effective_cap,
		"notice": "LEVEL CAP REACHED" if cap_hit else "",
	}


# ==============================================================================
# E. Level-Up Move Learning & Replacement Popup
# ==============================================================================

func get_moves_learned_at_level(species_id: String, level: int) -> Array[String]:
	var key := species_id.strip_edges().to_lower()
	var result: Array[String] = []
	var learnset: Array = get_species_learnset(key)
	if learnset.is_empty():
		return result

	for entry in learnset:
		if int(entry["level"]) == level:
			var move_id := str(entry["move_id"])
			if not result.has(move_id):
				result.append(move_id)
	return result


func get_default_moves_for_level(species_id: String, level: int, max_moves: int = 4) -> Array[String]:
	var key := species_id.strip_edges().to_lower()
	var eligible: Array[String] = []
	var learnset: Array = get_species_learnset(key)
	for entry in learnset:
		if int(entry["level"]) <= level:
			var move_id := str(entry["move_id"])
			if not eligible.has(move_id):
				eligible.append(move_id)

	if eligible.is_empty():
		return ["tackle"]

	# Keep the 4 most recently learned moves
	if eligible.size() > max_moves:
		return eligible.slice(eligible.size() - max_moves, eligible.size())
	return eligible


func get_relearnable_moves(party_index: int) -> Array[String]:
	var result: Array[String] = []
	if party_index < 0 or party_index >= party.size():
		return result

	var member: Dictionary = party[party_index]
	var species_key := str(member.get("species_id", "")).strip_edges().to_lower()
	var level := int(member.get("level", 1))
	var known_moves: Array = member.get("moves", [])

	var learnset: Array = get_species_learnset(species_key)
	if learnset.is_empty():
		return result

	for entry in learnset:
		if int(entry["level"]) <= level:
			var move_id := str(entry["move_id"])
			if not known_moves.has(move_id) and not result.has(move_id):
				result.append(move_id)

	return result


func relearn_party_move(party_index: int, move_id: String, font: Font = null, cost_item: String = "") -> bool:
	if party_index < 0 or party_index >= party.size():
		return false

	var relearnable := get_relearnable_moves(party_index)
	if not relearnable.has(move_id):
		return false

	var cost_key := cost_item.strip_edges().to_lower()
	if cost_key != "" and int(bag.get(cost_key, 0)) <= 0:
		return false

	var member: Dictionary = party[party_index]
	var moves: Array = member.get("moves", [])

	if moves.size() < MAX_MOVES:
		moves.append(move_id)
		member["moves"] = moves
		party_move_learned.emit(party_index, move_id, "")
	else:
		var popup := MoveLearnPopup.new(member, move_id, font)
		_active_move_popup = popup
		add_child(popup)
		var replace_slot: int = await popup.decision_made
		if is_instance_valid(popup):
			popup.queue_free()
		if _active_move_popup == popup:
			_active_move_popup = null

		if replace_slot < 0 or replace_slot >= moves.size():
			return false

		var replaced_id := str(moves[replace_slot])
		moves[replace_slot] = move_id
		member["moves"] = moves
		party_move_learned.emit(party_index, move_id, replaced_id)

	if cost_key != "":
		bag[cost_key] = maxi(0, int(bag.get(cost_key, 0)) - 1)
		if int(bag[cost_key]) == 0:
			bag.erase(cost_key)

	party_changed.emit()
	save_game()
	return true


func teach_tm_or_tutor_move(
	party_index: int,
	move_id: String,
	font: Font = null,
	cost_item: String = "",
	force_replace_slot: int = -2
) -> bool:
	if party_index < 0 or party_index >= party.size():
		return false

	var raw_key := move_id.strip_edges().to_lower()
	var resolved_cost := cost_item.strip_edges().to_lower()
	var clean_move_id := raw_key
	if TM_CATALOG.has(raw_key):
		if resolved_cost.is_empty():
			resolved_cost = raw_key
		clean_move_id = str((TM_CATALOG[raw_key] as Dictionary).get("move_id", ""))
	elif raw_key.begins_with("tm_"):
		if resolved_cost.is_empty():
			resolved_cost = raw_key
		clean_move_id = raw_key.trim_prefix("tm_")

	if clean_move_id.is_empty() or not MoveDatabase.has_move(clean_move_id):
		return false

	if not resolved_cost.is_empty() and int(bag.get(resolved_cost, 0)) <= 0:
		return false

	var member: Dictionary = party[party_index]
	if bool(member.get("is_egg", false)):
		return false
	if not (member.get("moves") is Array):
		member["moves"] = []
	var moves: Array = member["moves"]
	if moves.has(clean_move_id):
		return false

	if moves.size() < MAX_MOVES:
		moves.append(clean_move_id)
		member["moves"] = moves
		party_move_learned.emit(party_index, clean_move_id, "")
	elif force_replace_slot >= 0 and force_replace_slot < moves.size():
		var replaced_direct := str(moves[force_replace_slot])
		moves[force_replace_slot] = clean_move_id
		member["moves"] = moves
		party_move_learned.emit(party_index, clean_move_id, replaced_direct)
	else:
		if not is_inside_tree():
			return false
		var popup := MoveLearnPopup.new(member, clean_move_id, font)
		_active_move_popup = popup
		add_child(popup)
		var replace_slot: int = await popup.decision_made
		if is_instance_valid(popup):
			popup.queue_free()
		if _active_move_popup == popup:
			_active_move_popup = null

		if replace_slot < 0 or replace_slot >= moves.size():
			return false

		var replaced_id := str(moves[replace_slot])
		moves[replace_slot] = clean_move_id
		member["moves"] = moves
		party_move_learned.emit(party_index, clean_move_id, replaced_id)

	# Gen 5 rule: TMs are infinitely reusable; non-TM tutor items are consumed
	if not resolved_cost.is_empty() and not resolved_cost.begins_with("tm_"):
		bag[resolved_cost] = maxi(0, int(bag.get(resolved_cost, 0)) - 1)
		if int(bag[resolved_cost]) == 0:
			bag.erase(resolved_cost)

	if AudioManager != null:
		AudioManager.play_sfx("stat_up", 0.02, -2.0)

	party_changed.emit()
	save_game()
	return true


func try_learn_move(party_index: int, move_id: String, auto_save: bool = true) -> String:
	if party_index < 0 or party_index >= party.size() or move_id.is_empty():
		return "invalid"
	var member: Dictionary = party[party_index]
	if not (member.get("moves") is Array):
		member["moves"] = []
	var moves_arr: Array = member["moves"]
	if moves_arr.has(move_id):
		return "already_known"
	if moves_arr.size() < MAX_MOVES:
		moves_arr.append(move_id)
		party_move_learned.emit(party_index, move_id, "")
		party_changed.emit()
		if auto_save:
			save_game()
		return "learned"
	return "full"


func replace_move(party_index: int, slot_index: int, new_move_id: String, auto_save: bool = true) -> bool:
	if party_index < 0 or party_index >= party.size() or new_move_id.is_empty():
		return false
	var member: Dictionary = party[party_index]
	if not (member.get("moves") is Array):
		return false
	var moves_arr: Array = member["moves"]
	if slot_index < 0 or slot_index >= moves_arr.size():
		return false
	if moves_arr.has(new_move_id):
		return false
	var replaced_id: String = str(moves_arr[slot_index])
	moves_arr[slot_index] = new_move_id
	party_move_learned.emit(party_index, new_move_id, replaced_id)
	party_changed.emit()
	if auto_save:
		save_game()
	return true


func _queue_move_learn(party_index: int, move_id: String, font: Font = null) -> void:
	if party_index < 0 or party_index >= party.size() or move_id.is_empty():
		return

	var member: Dictionary = party[party_index]
	if not (member.get("moves") is Array):
		member["moves"] = []
	var moves: Array = member["moves"]
	if moves.has(move_id):
		return

	if moves.size() < MAX_MOVES:
		moves.append(move_id)
		member["moves"] = moves
		party_move_learned.emit(party_index, move_id, "")
		party_changed.emit()
		save_game()
		return

	for req in _move_learn_queue:
		if int(req.get("party_index", -1)) == party_index and str(req.get("move_id", "")) == move_id:
			return

	_move_learn_queue.append({
		"party_index": party_index,
		"move_id": move_id,
		"font": font,
	})
	move_learn_requested.emit(party_index, move_id)
	if not _is_processing_move_learn:
		_process_next_move_learn()


func _process_next_move_learn() -> void:
	if _move_learn_queue.is_empty():
		_is_processing_move_learn = false
		_advance_pending_popups()
		return

	_is_processing_move_learn = true
	var req: Dictionary = _move_learn_queue.pop_front()
	var idx := int(req["party_index"])
	var move_id := str(req["move_id"])

	if idx < 0 or idx >= party.size():
		_process_next_move_learn()
		return

	var member: Dictionary = party[idx]
	var moves: Array = member.get("moves", [])
	if moves.has(move_id):
		_process_next_move_learn()
		return

	if moves.size() < MAX_MOVES:
		try_learn_move(idx, move_id, true)
		_process_next_move_learn()
		return

	if not is_inside_tree():
		_is_processing_move_learn = false
		return

	var popup := MoveLearnPopup.new(member, move_id, req.get("font", null))
	_active_move_popup = popup
	add_child(popup)
	var replace_slot: int = await popup.decision_made
	if is_instance_valid(popup):
		popup.queue_free()
	if _active_move_popup == popup:
		_active_move_popup = null

	if replace_slot >= 0 and replace_slot < moves.size():
		replace_move(idx, replace_slot, move_id, true)

	_process_next_move_learn()


func _advance_pending_popups() -> void:
	if _is_processing_move_learn or is_instance_valid(_active_move_popup):
		return
	if _active_evolution_popup != null and is_instance_valid(_active_evolution_popup):
		return

	if not _move_learn_queue.is_empty():
		_process_next_move_learn()
	elif not _pending_evolutions.is_empty():
		_show_next_evolution_popup()


# ==============================================================================
# F. Evolution & Everstone
# ==============================================================================

func get_species_evolution_entry(species_id: String) -> Dictionary:
	var key := species_id.strip_edges().to_lower()
	if SPECIES_EVOLUTIONS.has(key):
		return (SPECIES_EVOLUTIONS[key] as Dictionary).duplicate(true)
	if ported_species_db.has(key):
		var sp: Dictionary = ported_species_db[key] as Dictionary
		if sp.get("evolution") is Dictionary and not (sp["evolution"] as Dictionary).is_empty():
			return (sp["evolution"] as Dictionary).duplicate(true)
	return {}


func can_species_evolve(species_id: String) -> bool:
	return not get_species_evolution_entry(species_id).is_empty()


func can_evolve_at_level(species_id: String, level: int) -> bool:
	var evo := get_species_evolution_entry(species_id)
	if evo.is_empty():
		return false
	return level >= int(evo.get("level", 999))


func get_pending_fusion_half_evolutions(
	member: Dictionary,
	level_override: int = -1,
	relic_species_filter: String = ""
) -> Dictionary:
	var h_id := str(member.get("head_species_id", member.get("head_id", ""))).strip_edges().to_lower()
	var b_id := str(member.get("body_species_id", member.get("body_id", ""))).strip_edges().to_lower()
	var lv: int = level_override if level_override > 0 else int(member.get("level", 1))
	var filter := relic_species_filter.strip_edges().to_lower()
	var is_relic := not filter.is_empty()

	var head_evolves := false
	var new_head := h_id
	var h_evo := get_species_evolution_entry(h_id)
	if not h_evo.is_empty():
		var h_target := str(h_evo.get("into", "")).strip_edges().to_lower()
		if not h_target.is_empty():
			if is_relic:
				if filter == "*" or filter == h_id:
					head_evolves = true
					new_head = h_target
			elif lv >= int(h_evo.get("level", 999)):
				head_evolves = true
				new_head = h_target

	var body_evolves := false
	var new_body := b_id
	var b_evo := get_species_evolution_entry(b_id)
	if not b_evo.is_empty():
		var b_target := str(b_evo.get("into", "")).strip_edges().to_lower()
		if not b_target.is_empty():
			if is_relic:
				if filter == "*" or filter == b_id:
					body_evolves = true
					new_body = b_target
			elif lv >= int(b_evo.get("level", 999)):
				body_evolves = true
				new_body = b_target

	return {
		"can_evolve": head_evolves or body_evolves,
		"head_evolves": head_evolves,
		"body_evolves": body_evolves,
		"old_head": h_id,
		"new_head": new_head,
		"old_body": b_id,
		"new_body": new_body,
	}


func can_member_evolve_at_level(member: Dictionary, level_override: int = -1) -> bool:
	var lv: int = level_override if level_override > 0 else int(member.get("level", 1))
	if bool(member.get("is_fused", false)):
		return bool(get_pending_fusion_half_evolutions(member, lv, "")["can_evolve"])
	return can_evolve_at_level(str(member.get("species_id", "")), lv)


func compute_fusion_stats(
	head_species_id: String,
	body_species_id: String,
	level: int = 50,
	head_mon: Dictionary = {},
	body_mon: Dictionary = {}
) -> Dictionary:
	PortedDexLoader.ensure_loaded()
	var h_key := head_species_id.strip_edges().to_lower()
	var b_key := body_species_id.strip_edges().to_lower()
	var h_sp := get_species_data(h_key)
	var b_sp := get_species_data(b_key)

	var default_bs := { "hp": 65, "atk": 65, "def": 65, "sp_atk": 65, "sp_def": 65, "spd": 65 }
	var h_bs: Dictionary = (head_mon.get("base_stats", h_sp.get("base_stats", default_bs)) as Dictionary)
	var b_bs: Dictionary = (body_mon.get("base_stats", b_sp.get("base_stats", default_bs)) as Dictionary)

	var fused_base: Dictionary = {
		"hp":     maxi(1, int((2 * int(h_bs.get("hp", 65))     + int(b_bs.get("hp", 65)))     / 3)),
		"sp_atk": maxi(1, int((2 * int(h_bs.get("sp_atk", 65)) + int(b_bs.get("sp_atk", 65))) / 3)),
		"sp_def": maxi(1, int((2 * int(h_bs.get("sp_def", 65)) + int(b_bs.get("sp_def", 65))) / 3)),
		"atk":    maxi(1, int((2 * int(b_bs.get("atk", 65))    + int(h_bs.get("atk", 65)))    / 3)),
		"def":    maxi(1, int((2 * int(b_bs.get("def", 65))    + int(h_bs.get("def", 65)))    / 3)),
		"spd":    maxi(1, int((2 * int(b_bs.get("spd", 65))    + int(h_bs.get("spd", 65)))    / 3)),
	}

	var h_types: Array = (head_mon.get("types", h_sp.get("types", ["Normal"])) as Array)
	var b_types: Array = (body_mon.get("types", b_sp.get("types", ["Normal"])) as Array)
	var t1: String = str(h_types[0]) if not h_types.is_empty() else "Normal"
	var t2: String = str(b_types[1]) if b_types.size() > 1 else (str(b_types[0]) if not b_types.is_empty() else t1)
	if t2.to_lower() == t1.to_lower() and not b_types.is_empty():
		t2 = str(b_types[0])
	var fused_types: Array[String] = [t1]
	if t1.to_lower() != t2.to_lower():
		fused_types.append(t2)

	var h_name := str(h_sp.get("display_name", h_key.capitalize()))
	var b_name := str(b_sp.get("display_name", b_key.capitalize()))
	var prefix_len := clampi(int(ceil(float(h_name.length()) * 0.5)), 2, maxi(2, h_name.length() - 1))
	var suffix_len := clampi(int(ceil(float(b_name.length()) * 0.5)), 2, maxi(2, b_name.length() - 1))
	var blended_name := h_name.left(prefix_len) + b_name.right(suffix_len).to_lower()

	var combined_moves: Array[String] = []
	var h_moves: Array = head_mon.get("moves", get_default_moves_for_level(h_key, level)) as Array
	var b_moves: Array = body_mon.get("moves", get_default_moves_for_level(b_key, level)) as Array
	for mv in h_moves:
		var m_s := str(mv).strip_edges().to_lower()
		if not m_s.is_empty() and not combined_moves.has(m_s):
			combined_moves.append(m_s)
	for mv in b_moves:
		var m_s := str(mv).strip_edges().to_lower()
		if not m_s.is_empty() and not combined_moves.has(m_s):
			combined_moves.append(m_s)
	if combined_moves.is_empty():
		combined_moves.append("tackle")

	var ab := str(head_mon.get("ability", "")).strip_edges().to_lower()
	if ab.is_empty():
		var h_abs: Variant = h_sp.get("abilities", [])
		if h_abs is Array and not (h_abs as Array).is_empty():
			ab = str((h_abs as Array)[0]).strip_edges().to_lower()
	if ab.is_empty():
		ab = str(body_mon.get("ability", "")).strip_edges().to_lower()

	return {
		"species_id": "%s_%s" % [h_key, b_key],
		"head_species_id": h_key,
		"body_species_id": b_key,
		"head_id": h_key,
		"body_id": b_key,
		"head_dex_id": PortedDexLoader.get_dex_id_for_species(h_key),
		"body_dex_id": PortedDexLoader.get_dex_id_for_species(b_key),
		"display_name": blended_name,
		"types": fused_types,
		"base_stats": fused_base,
		"ability": ab,
		"moves": combined_moves.slice(0, MAX_MOVES),
	}


func fuse_party_members(
	head_party_index: int,
	body_party_index: int,
	variant: String = FusionSpriteBuilder.VARIANT_BADASS,
	variant_index: int = 0,
	auto_save: bool = true
) -> Dictionary:
	if head_party_index == body_party_index:
		return { "ok": false, "reason": "same_member" }
	if head_party_index < 0 or head_party_index >= party.size() or body_party_index < 0 or body_party_index >= party.size():
		return { "ok": false, "reason": "invalid_index" }

	var head_mon: Dictionary = party[head_party_index].duplicate(true)
	var body_mon: Dictionary = party[body_party_index].duplicate(true)
	if bool(head_mon.get("is_egg", false)) or bool(body_mon.get("is_egg", false)):
		return { "ok": false, "reason": "cannot_fuse_egg" }
	if bool(head_mon.get("is_fused", false)) or bool(body_mon.get("is_fused", false)):
		return { "ok": false, "reason": "already_fused" }

	var h_key := str(head_mon.get("species_id", "")).strip_edges().to_lower()
	var b_key := str(body_mon.get("species_id", "")).strip_edges().to_lower()
	var fused_level: int = clampi(int(round(float(int(head_mon.get("level", 1)) + int(body_mon.get("level", 1))) * 0.5)), 1, MAX_LEVEL)
	var calc := compute_fusion_stats(h_key, b_key, fused_level, head_mon, body_mon)
	var is_shiny := bool(head_mon.get("is_shiny", false)) or bool(body_mon.get("is_shiny", false))

	var norm_var := FusionSpriteBuilder.normalize_variant(variant)
	var clean_vidx := maxi(0, variant_index)
	var pair_key := "%s.%s" % [h_key, b_key]
	var pref_key := get_preferred_species_sprite(pair_key)
	var init_sprite_key := pref_key if not pref_key.is_empty() else ("%s:%d" % [norm_var, clean_vidx])

	var fused: Dictionary = {
		"species_id": str(calc["species_id"]),
		"display_name": str(calc["display_name"]),
		"is_nicknamed": false,
		"is_fused": true,
		"head_species_id": h_key,
		"body_species_id": b_key,
		"head_id": h_key,
		"body_id": b_key,
		"head_dex_id": int(calc["head_dex_id"]),
		"body_dex_id": int(calc["body_dex_id"]),
		"fusion_sprite_variant": norm_var,
		"fusion_sprite_index": clean_vidx,
		"selected_sprite_key": init_sprite_key,
		"types": (calc["types"] as Array).duplicate(),
		"level": fused_level,
		"exp": 0,
		"nature": str(head_mon.get("nature", "hardy")),
		"base_stats": (calc["base_stats"] as Dictionary).duplicate(true),
		"moves": (calc["moves"] as Array).duplicate(),
		"evs": _ensure_member_evs(head_mon).duplicate(true),
		"held_item": str(head_mon.get("held_item", "")),
		"status": "",
		"ability": str(calc["ability"]),
		"is_shiny": is_shiny,
		"origin_zone": str(head_mon.get("origin_zone", current_zone_id)),
		"move_cooldowns": {},
		"original_head_snapshot": head_mon,
		"original_body_snapshot": body_mon,
	}
	_recalculate_member_stats(fused)
	fused["hp"] = int(fused.get("max_hp", 20))

	var hi_idx := maxi(head_party_index, body_party_index)
	var lo_idx := mini(head_party_index, body_party_index)
	party.remove_at(hi_idx)
	party[lo_idx] = fused

	mark_fusion_registered(h_key, b_key, is_shiny, false)
	EpochMedalManager.notify_event("first_splice", { "is_shiny": is_shiny })
	party_changed.emit()
	if auto_save:
		save_game()
	return { "ok": true, "party_index": lo_idx, "creature": fused }


func set_party_fusion_variant(
	party_index: int,
	variant: String,
	variant_index: int = 0,
	auto_save: bool = false
) -> bool:
	if party_index < 0 or party_index >= party.size():
		return false
	var member: Dictionary = party[party_index]
	if not bool(member.get("is_fused", false)):
		return false
	var nv := FusionSpriteBuilder.normalize_variant(variant)
	var ni := maxi(0, variant_index)
	member["fusion_sprite_variant"] = nv
	member["fusion_sprite_index"] = ni
	member["selected_sprite_key"] = "%s:%d" % [nv, ni]
	party_changed.emit()
	if auto_save:
		save_game()
	return true


func cycle_party_fusion_variant(party_index: int, auto_save: bool = false) -> Dictionary:
	if party_index < 0 or party_index >= party.size():
		return {}
	var member: Dictionary = party[party_index]
	if not bool(member.get("is_fused", false)):
		return {}
	var next_slot := FusionSpriteBuilder.cycle_fusion_variant(member)
	if not next_slot.is_empty():
		var nv := str(next_slot.get("variant", FusionSpriteBuilder.VARIANT_BADASS))
		var ni := int(next_slot.get("index", 0))
		member["selected_sprite_key"] = ("%s:%d" % [nv, ni]) if bool(next_slot.get("is_custom", false)) else ("procedural_%s" % nv)
	party_changed.emit()
	if auto_save:
		save_game()
	return next_slot


func get_preferred_species_sprite(species_or_pair_key: String) -> String:
	var key := species_or_pair_key.strip_edges().to_lower()
	return str(preferred_species_sprites.get(key, ""))


func set_preferred_species_sprite(species_or_pair_key: String, sprite_key: String, auto_save: bool = false) -> void:
	var key := species_or_pair_key.strip_edges().to_lower()
	var sk := sprite_key.strip_edges().to_lower()
	if key.is_empty():
		return
	if sk.is_empty():
		preferred_species_sprites.erase(key)
	else:
		preferred_species_sprites[key] = sk
	preferred_sprite_changed.emit(key, sk)
	if auto_save:
		save_game()


func _apply_sprite_key_to_member(member: Dictionary, sprite_key: String) -> void:
	var sk := sprite_key.strip_edges().to_lower()
	member["selected_sprite_key"] = sk
	if bool(member.get("is_triple_fused", false)):
		if sk == "procedural_tricore":
			member["fusion_sprite_index"] = 0
		elif sk.contains(":"):
			member["fusion_sprite_index"] = maxi(0, int(sk.get_slice(":", 1)))
	elif bool(member.get("is_fused", false)):
		if sk == "procedural_badass":
			member["fusion_sprite_variant"] = FusionSpriteBuilder.VARIANT_BADASS
			member["fusion_sprite_index"] = 0
		elif sk == "procedural_reference":
			member["fusion_sprite_variant"] = FusionSpriteBuilder.VARIANT_REFERENCE
			member["fusion_sprite_index"] = 0
		elif sk.begins_with("badass:"):
			member["fusion_sprite_variant"] = FusionSpriteBuilder.VARIANT_BADASS
			member["fusion_sprite_index"] = maxi(0, int(sk.get_slice(":", 1)))
		elif sk.begins_with("reference:"):
			member["fusion_sprite_variant"] = FusionSpriteBuilder.VARIANT_REFERENCE
			member["fusion_sprite_index"] = maxi(0, int(sk.get_slice(":", 1)))


func set_party_member_sprite(party_index: int, sprite_key: String, auto_save: bool = false) -> bool:
	if party_index < 0 or party_index >= party.size():
		return false
	_apply_sprite_key_to_member(party[party_index], sprite_key)
	party_changed.emit()
	if auto_save:
		save_game()
	return true


func set_box_member_sprite(box_index: int, sprite_key: String, auto_save: bool = false) -> bool:
	if box_index < 0 or box_index >= storage_box.size():
		return false
	_apply_sprite_key_to_member(storage_box[box_index], sprite_key)
	storage_box_changed.emit()
	if auto_save:
		save_game()
	return true


func can_reverse_party_fusion(party_index: int, free_at_lab: bool = false) -> bool:
	if party_index < 0 or party_index >= party.size():
		return false
	var member: Dictionary = party[party_index]
	if not bool(member.get("is_fused", false)) or bool(member.get("is_triple_fused", false)):
		return false
	if free_at_lab:
		return true
	return int(bag.get("amber_reverser", 0)) > 0 or int(bag.get("dna_reverser", 0)) > 0


func reverse_party_fusion(party_index: int, free_at_lab: bool = false, auto_save: bool = true) -> Dictionary:
	if not can_reverse_party_fusion(party_index, free_at_lab):
		return { "ok": false, "reason": "no_reverser_or_not_fused" }

	var member: Dictionary = party[party_index]
	var old_head := str(member.get("head_species_id", member.get("head_id", ""))).strip_edges().to_lower()
	var old_body := str(member.get("body_species_id", member.get("body_id", ""))).strip_edges().to_lower()
	if old_head.is_empty() or old_body.is_empty():
		return { "ok": false, "reason": "missing_halves" }

	if not free_at_lab:
		var item_key := "amber_reverser" if int(bag.get("amber_reverser", 0)) > 0 else "dna_reverser"
		bag[item_key] = maxi(0, int(bag.get(item_key, 0)) - 1)
		if int(bag[item_key]) == 0:
			bag.erase(item_key)

	var new_head := old_body
	var new_body := old_head
	var old_h_snap: Dictionary = member.get("original_head_snapshot", {}) as Dictionary
	var old_b_snap: Dictionary = member.get("original_body_snapshot", {}) as Dictionary
	member["original_head_snapshot"] = old_b_snap
	member["original_body_snapshot"] = old_h_snap

	var calc := compute_fusion_stats(new_head, new_body, int(member.get("level", 1)), old_b_snap, old_h_snap)
	member["head_species_id"] = new_head
	member["body_species_id"] = new_body
	member["head_id"] = new_head
	member["body_id"] = new_body
	member["head_dex_id"] = int(calc["head_dex_id"])
	member["body_dex_id"] = int(calc["body_dex_id"])
	member["species_id"] = str(calc["species_id"])
	if not bool(member.get("is_nicknamed", false)):
		member["display_name"] = str(calc["display_name"])
	member["types"] = (calc["types"] as Array).duplicate()
	member["base_stats"] = (calc["base_stats"] as Dictionary).duplicate(true)
	member["fusion_sprite_index"] = 0

	var stat_gains := _recalculate_member_stats(member)
	mark_fusion_registered(new_head, new_body, bool(member.get("is_shiny", false)), false)
	party_changed.emit()
	if auto_save:
		save_game()

	return {
		"ok": true,
		"head_species_id": new_head,
		"body_species_id": new_body,
		"display_name": str(member["display_name"]),
		"types": (member["types"] as Array).duplicate(),
		"stat_gains": stat_gains,
		"variant": str(member.get("fusion_sprite_variant", FusionSpriteBuilder.VARIANT_BADASS)),
	}


func unfuse_party_member(party_index: int, auto_save: bool = true) -> Dictionary:
	if party_index < 0 or party_index >= party.size():
		return { "ok": false, "reason": "invalid_index" }
	var fused: Dictionary = party[party_index]
	if not bool(fused.get("is_fused", false)) and not bool(fused.get("is_triple_fused", false)):
		return { "ok": false, "reason": "not_fused" }

	if bool(fused.get("is_triple_fused", false)):
		return _unfuse_triple_party_member(party_index, auto_save)

	var head_sp := str(fused.get("head_species_id", fused.get("head_id", ""))).strip_edges().to_lower()
	var body_sp := str(fused.get("body_species_id", fused.get("body_id", ""))).strip_edges().to_lower()
	if head_sp.is_empty() or body_sp.is_empty():
		return { "ok": false, "reason": "missing_halves" }

	var fused_lvl: int = clampi(int(fused.get("level", 1)), 1, MAX_LEVEL)
	var fused_exp: int = maxi(0, int(fused.get("exp", 0)))
	var split_exp: int = int(floor(float(fused_exp) * 0.5))

	var head_mon: Dictionary = {}
	if fused.get("original_head_snapshot") is Dictionary and not (fused["original_head_snapshot"] as Dictionary).is_empty():
		head_mon = (fused["original_head_snapshot"] as Dictionary).duplicate(true)
	else:
		head_mon = create_creature(head_sp, fused_lvl)
	head_mon["species_id"] = head_sp
	head_mon["is_fused"] = false
	head_mon["level"] = maxi(int(head_mon.get("level", 1)), fused_lvl)
	head_mon["exp"] = int(head_mon.get("exp", 0)) + split_exp
	head_mon["held_item"] = str(fused.get("held_item", head_mon.get("held_item", "")))
	_recalculate_member_stats(head_mon)
	head_mon["hp"] = mini(int(head_mon.get("max_hp", 20)), maxi(1, int(fused.get("hp", int(head_mon.get("max_hp", 20))))))

	var body_mon: Dictionary = {}
	if fused.get("original_body_snapshot") is Dictionary and not (fused["original_body_snapshot"] as Dictionary).is_empty():
		body_mon = (fused["original_body_snapshot"] as Dictionary).duplicate(true)
	else:
		body_mon = create_creature(body_sp, fused_lvl)
	body_mon["species_id"] = body_sp
	body_mon["is_fused"] = false
	body_mon["level"] = maxi(int(body_mon.get("level", 1)), fused_lvl)
	body_mon["exp"] = int(body_mon.get("exp", 0)) + split_exp
	_recalculate_member_stats(body_mon)
	body_mon["hp"] = int(body_mon.get("max_hp", 20))

	party[party_index] = head_mon
	var body_dest := "party"
	if party.size() < MAX_PARTY_SIZE:
		party.append(body_mon)
	else:
		storage_box.append(body_mon)
		body_dest = "storage_box"
		storage_box_changed.emit()

	party_changed.emit()
	if auto_save:
		save_game()
	return {
		"ok": true,
		"head": head_mon,
		"body": body_mon,
		"split_exp": split_exp,
		"body_destination": body_dest,
	}


# ==============================================================================
# Tri-Core Splicing (Triple Fusions) — Stats, Fusing, Unfusing & Protocol Quest
# ==============================================================================

func is_tricore_splicer_unlocked() -> bool:
	return bool(get_flag(StoryFlags.TRICORE_SPLICER_UNLOCKED, false))


func get_tricore_shard_count() -> int:
	return tricore_shard_sources.size()


func award_tricore_stabilizer_shard(source_id: String, auto_save: bool = true) -> Dictionary:
	var key := source_id.strip_edges().to_lower()
	if key.is_empty():
		return { "awarded": false, "count": get_tricore_shard_count(), "required": TRICORE_SHARDS_REQUIRED }
	if tricore_shard_sources.has(key):
		return { "awarded": false, "already_collected": true, "count": get_tricore_shard_count(), "required": TRICORE_SHARDS_REQUIRED }
	tricore_shard_sources.append(key)
	var cnt := tricore_shard_sources.size()
	tricore_shards_changed.emit(cnt, TRICORE_SHARDS_REQUIRED)
	if auto_save:
		save_game()
	return {
		"awarded": true,
		"source_id": key,
		"count": cnt,
		"required": TRICORE_SHARDS_REQUIRED,
		"ready_to_unlock": cnt >= TRICORE_SHARDS_REQUIRED,
	}


func try_complete_tricore_protocol(auto_save: bool = true) -> Dictionary:
	if is_tricore_splicer_unlocked():
		return { "ok": true, "already_unlocked": true, "shards": get_tricore_shard_count() }
	var cnt := get_tricore_shard_count()
	if cnt < TRICORE_SHARDS_REQUIRED:
		return { "ok": false, "reason": "need_more_shards", "shards": cnt, "required": TRICORE_SHARDS_REQUIRED }
	set_flag(StoryFlags.TRICORE_QUEST_STARTED, true, false)
	set_flag(StoryFlags.TRICORE_SPLICER_UNLOCKED, true, false)
	tricore_splicer_unlocked.emit()
	if auto_save:
		save_game()
	return { "ok": true, "already_unlocked": false, "shards": cnt, "required": TRICORE_SHARDS_REQUIRED }


func compute_triple_fusion_stats(
	species_ids: Array,
	level: int = 50,
	parent_mons: Array = []
) -> Dictionary:
	PortedDexLoader.ensure_loaded()
	PortedDexLoader.ensure_manifest_loaded()
	var trio := TriCoreRegistry.find_trio(species_ids)
	if trio.is_empty():
		return { "ok": false, "reason": "invalid_trio" }

	var canonical_sp: Array[String] = []
	for raw_s in (trio.get("species", []) as Array):
		canonical_sp.append(str(raw_s).strip_edges().to_lower())
	if canonical_sp.size() != 3:
		return { "ok": false, "reason": "invalid_trio" }

	# Align provided parent_mons to canonical_sp order when possible
	var aligned_parents: Array[Dictionary] = []
	for sp_id in canonical_sp:
		var matched: Dictionary = {}
		for pm in parent_mons:
			if pm is Dictionary and str((pm as Dictionary).get("species_id", "")).strip_edges().to_lower() == sp_id:
				matched = pm as Dictionary
				break
		aligned_parents.append(matched)

	var default_bs := { "hp": 70, "atk": 70, "def": 70, "sp_atk": 70, "sp_def": 70, "spd": 70 }
	var stat_sums: Dictionary = { "hp": 0.0, "atk": 0.0, "def": 0.0, "sp_atk": 0.0, "sp_def": 0.0, "spd": 0.0 }
	var derived_types: Array[String] = []
	var move_pool: Array[String] = []
	var ability_pool: Array[String] = []

	for i in range(3):
		var sp_id := canonical_sp[i]
		var pm := aligned_parents[i]
		var sp_data := get_species_data(sp_id)
		var bs: Dictionary = (pm.get("base_stats", sp_data.get("base_stats", default_bs)) as Dictionary)
		for k in EV_STAT_KEYS:
			stat_sums[k] = float(stat_sums[k]) + float(int(bs.get(k, 70)))

		var p_types: Array = (pm.get("types", sp_data.get("types", ["Normal"])) as Array)
		if not p_types.is_empty():
			var t0 := str(p_types[0]).strip_edges()
			if not t0.is_empty() and not derived_types.has(t0):
				derived_types.append(t0)

		var p_moves: Array = pm.get("moves", get_default_moves_for_level(sp_id, level)) as Array
		for mv in p_moves:
			var m_id := str(mv).strip_edges().to_lower()
			if not m_id.is_empty() and MoveDatabase.has_move(m_id) and not move_pool.has(m_id):
				move_pool.append(m_id)
		for ls_mv in get_default_moves_for_level(sp_id, level):
			var m_id := str(ls_mv).strip_edges().to_lower()
			if not m_id.is_empty() and MoveDatabase.has_move(m_id) and not move_pool.has(m_id):
				move_pool.append(m_id)

		var p_ab := str(pm.get("ability", "")).strip_edges().to_lower()
		if not p_ab.is_empty() and not ability_pool.has(p_ab):
			ability_pool.append(p_ab)
		var sp_abs: Variant = sp_data.get("abilities", [])
		if sp_abs is Array:
			for raw_a in (sp_abs as Array):
				var a_id := str(raw_a).strip_edges().to_lower()
				if not a_id.is_empty() and not ability_pool.has(a_id):
					ability_pool.append(a_id)
		var sp_hab := str(sp_data.get("hidden_ability", get_species_hidden_ability(sp_id))).strip_edges().to_lower()
		if not sp_hab.is_empty() and not ability_pool.has(sp_hab):
			ability_pool.append(sp_hab)

	# Average of all 3 parents' base stats + 10% Tri-Core Apex Bonus
	var fused_base: Dictionary = {}
	for k in EV_STAT_KEYS:
		var avg_val: float = float(stat_sums[k]) / 3.0
		fused_base[k] = maxi(1, int(round(avg_val * TriCoreRegistry.TRICORE_STAT_BONUS_MULT)))

	# Prefer explicit 3–4 types from TriCoreRegistry; otherwise ensure up to 4 deduplicated types
	var final_types: Array[String] = []
	var reg_types: Array = trio.get("types", []) as Array
	if not reg_types.is_empty():
		for rt in reg_types:
			var ts := str(rt).strip_edges()
			if not ts.is_empty() and not final_types.has(ts) and final_types.size() < 4:
				final_types.append(ts)
	else:
		for dt in derived_types:
			if final_types.size() < 4:
				final_types.append(dt)
		# Fill secondary types from parents if fewer than 3 unique primary types
		if final_types.size() < 3:
			for i in range(3):
				var sp_data := get_species_data(canonical_sp[i])
				for raw_t in (sp_data.get("types", []) as Array):
					var ts := str(raw_t).strip_edges()
					if not ts.is_empty() and not final_types.has(ts) and final_types.size() < 4:
						final_types.append(ts)
	if final_types.is_empty():
		final_types = ["Normal"]

	if move_pool.is_empty():
		move_pool.append("tackle")
	if ability_pool.is_empty():
		ability_pool.append("pressure")

	return {
		"ok": true,
		"trio_id": str(trio["trio_id"]),
		"display_name": str(trio["display_name"]),
		"subtitle": str(trio.get("subtitle", "Tri-Core Sovereign")),
		"species_id": "tricore_" + "_".join(PackedStringArray(canonical_sp)),
		"triple_species_ids": canonical_sp,
		"head_species_id": canonical_sp[0],
		"body_species_id": canonical_sp[1],
		"types": final_types,
		"base_stats": fused_base,
		"move_pool": move_pool,
		"ability_pool": ability_pool,
		"moves": move_pool.slice(0, MAX_MOVES),
		"ability": ability_pool[0],
		"accent_color": trio.get("accent_color", Color(1.0, 0.78, 0.22)),
		"secondary_color": trio.get("secondary_color", Color(0.18, 0.94, 1.0)),
	}


func fuse_triple_party_members(
	party_indices: Array,
	chosen_moves: Array = [],
	chosen_ability: String = "",
	sprite_key: String = "",
	auto_save: bool = true,
	require_unlock: bool = true
) -> Dictionary:
	if require_unlock and not is_tricore_splicer_unlocked():
		return { "ok": false, "reason": "tricore_locked" }
	if party_indices.size() != 3:
		return { "ok": false, "reason": "need_three_members" }

	var idx_list: Array[int] = []
	for raw_i in party_indices:
		var idx := int(raw_i)
		if idx < 0 or idx >= party.size() or idx_list.has(idx):
			return { "ok": false, "reason": "invalid_or_duplicate_index" }
		idx_list.append(idx)

	var parent_snaps: Array[Dictionary] = []
	var sp_ids: Array[String] = []
	var lvl_sum: float = 0.0
	var any_shiny: bool = false
	for idx in idx_list:
		var m: Dictionary = party[idx].duplicate(true)
		if bool(m.get("is_egg", false)):
			return { "ok": false, "reason": "cannot_fuse_egg" }
		if bool(m.get("is_fused", false)) or bool(m.get("is_triple_fused", false)):
			return { "ok": false, "reason": "already_fused" }
		parent_snaps.append(m)
		sp_ids.append(str(m.get("species_id", "")).strip_edges().to_lower())
		lvl_sum += float(int(m.get("level", 1)))
		if bool(m.get("is_shiny", false)):
			any_shiny = true

	var fused_level: int = clampi(int(round(lvl_sum / 3.0)), 1, MAX_LEVEL)
	var calc := compute_triple_fusion_stats(sp_ids, fused_level, parent_snaps)
	if not bool(calc.get("ok", false)):
		return calc

	var move_pool: Array = calc["move_pool"] as Array
	var ab_pool: Array = calc["ability_pool"] as Array

	var final_moves: Array[String] = []
	for raw_m in chosen_moves:
		var ms := str(raw_m).strip_edges().to_lower()
		if not ms.is_empty() and MoveDatabase.has_move(ms) and not final_moves.has(ms):
			final_moves.append(ms)
			if final_moves.size() >= MAX_MOVES:
				break
	for fallback_m in move_pool:
		if final_moves.size() >= MAX_MOVES:
			break
		var ms := str(fallback_m).strip_edges().to_lower()
		if not ms.is_empty() and not final_moves.has(ms):
			final_moves.append(ms)
	if final_moves.is_empty():
		final_moves.append("tackle")

	var clean_ab := chosen_ability.strip_edges().to_lower()
	if clean_ab.is_empty() or (not ab_pool.is_empty() and not ab_pool.has(clean_ab)):
		clean_ab = str(calc["ability"])

	var canonical_sp: Array = calc["triple_species_ids"] as Array
	var ordered_snaps: Array[Dictionary] = []
	for c_sp in canonical_sp:
		for snap in parent_snaps:
			if str(snap.get("species_id", "")).strip_edges().to_lower() == str(c_sp):
				ordered_snaps.append(snap)
				break
	if ordered_snaps.size() != 3:
		ordered_snaps = parent_snaps

	var trio_key := "%s.%s.%s" % [str(canonical_sp[0]), str(canonical_sp[1]), str(canonical_sp[2])]
	var pref_key := get_preferred_species_sprite(trio_key)
	var init_sprite_key := sprite_key.strip_edges().to_lower()
	if init_sprite_key.is_empty():
		init_sprite_key = pref_key

	var fused: Dictionary = {
		"species_id": str(calc["species_id"]),
		"display_name": str(calc["display_name"]),
		"is_nicknamed": false,
		"is_fused": true,
		"is_triple_fused": true,
		"triple_trio_id": str(calc["trio_id"]),
		"triple_species_ids": canonical_sp.duplicate(),
		"head_species_id": str(canonical_sp[0]),
		"body_species_id": str(canonical_sp[1]),
		"head_id": str(canonical_sp[0]),
		"body_id": str(canonical_sp[1]),
		"fusion_sprite_variant": FusionSpriteBuilder.VARIANT_BADASS,
		"fusion_sprite_index": 0,
		"selected_sprite_key": init_sprite_key,
		"types": (calc["types"] as Array).duplicate(),
		"level": fused_level,
		"exp": 0,
		"nature": str(ordered_snaps[0].get("nature", "hardy")),
		"base_stats": (calc["base_stats"] as Dictionary).duplicate(true),
		"moves": final_moves,
		"evs": _ensure_member_evs(ordered_snaps[0]).duplicate(true),
		"held_item": str(ordered_snaps[0].get("held_item", "")),
		"status": "",
		"ability": clean_ab,
		"is_shiny": any_shiny,
		"origin_zone": str(ordered_snaps[0].get("origin_zone", current_zone_id)),
		"move_cooldowns": {},
		"original_parent_snapshots": ordered_snaps,
	}
	_recalculate_member_stats(fused)
	fused["hp"] = int(fused.get("max_hp", 20))

	idx_list.sort()
	# Remove highest two indices first, replace lowest index with the Tri-Core Sovereign
	party.remove_at(idx_list[2])
	party.remove_at(idx_list[1])
	party[idx_list[0]] = fused

	var dex_entry_key := "triple:%s" % str(calc["trio_id"])
	fusion_dex_entries[dex_entry_key] = {
		"trio_id": str(calc["trio_id"]),
		"species": canonical_sp.duplicate(),
		"display_name": str(calc["display_name"]),
		"is_triple": true,
		"shiny": any_shiny,
	}
	EpochMedalManager.notify_event("triple_splice", { "trio_id": str(calc["trio_id"]), "is_shiny": any_shiny })
	party_changed.emit()
	if auto_save:
		save_game()
	return { "ok": true, "party_index": idx_list[0], "creature": fused, "trio_id": str(calc["trio_id"]) }


func _unfuse_triple_party_member(party_index: int, auto_save: bool = true) -> Dictionary:
	var fused: Dictionary = party[party_index]
	var t_ids: Array = fused.get("triple_species_ids", []) as Array
	if t_ids.size() != 3:
		return { "ok": false, "reason": "missing_triple_parents" }

	var fused_lvl: int = clampi(int(fused.get("level", 1)), 1, MAX_LEVEL)
	var fused_exp: int = maxi(0, int(fused.get("exp", 0)))
	var split_exp: int = int(floor(float(fused_exp) / 3.0))
	var raw_snaps: Array = fused.get("original_parent_snapshots", []) as Array

	var restored_parents: Array[Dictionary] = []
	for i in range(3):
		var sp_id := str(t_ids[i]).strip_edges().to_lower()
		var parent_mon: Dictionary = {}
		if i < raw_snaps.size() and raw_snaps[i] is Dictionary and not (raw_snaps[i] as Dictionary).is_empty():
			parent_mon = (raw_snaps[i] as Dictionary).duplicate(true)
		else:
			parent_mon = create_creature(sp_id, fused_lvl)
		parent_mon["species_id"] = sp_id
		parent_mon["is_fused"] = false
		parent_mon["is_triple_fused"] = false
		parent_mon.erase("triple_species_ids")
		parent_mon.erase("triple_trio_id")
		parent_mon.erase("original_parent_snapshots")
		parent_mon["level"] = maxi(int(parent_mon.get("level", 1)), fused_lvl)
		parent_mon["exp"] = int(parent_mon.get("exp", 0)) + split_exp
		if i == 0:
			parent_mon["held_item"] = str(fused.get("held_item", parent_mon.get("held_item", "")))
		_recalculate_member_stats(parent_mon)
		if i == 0:
			parent_mon["hp"] = mini(int(parent_mon.get("max_hp", 20)), maxi(1, int(fused.get("hp", int(parent_mon.get("max_hp", 20))))))
		else:
			parent_mon["hp"] = int(parent_mon.get("max_hp", 20))
		restored_parents.append(parent_mon)

	# Parent 0 takes the fused slot; Parents 1 & 2 fill open party slots or route safely to AmberBox!
	party[party_index] = restored_parents[0]
	var destinations: Array[String] = ["party"]
	var overflow_count: int = 0
	for i in range(1, 3):
		if party.size() < MAX_PARTY_SIZE:
			party.append(restored_parents[i])
			destinations.append("party")
		else:
			storage_box.append(restored_parents[i])
			destinations.append("storage_box")
			overflow_count += 1

	if overflow_count > 0:
		storage_box_changed.emit()
	party_changed.emit()
	if auto_save:
		save_game()
	return {
		"ok": true,
		"is_triple": true,
		"parents": restored_parents,
		"split_exp": split_exp,
		"destinations": destinations,
		"overflow_count": overflow_count,
	}


func create_vespera_tricore_chimera(level: int = 62) -> Dictionary:
	var lv := clampi(level, 1, MAX_LEVEL)
	var calc := compute_triple_fusion_stats(["ignition_fossil", "conduit_fossil", "extinction_fossil"], lv)
	var chimera: Dictionary = {
		"species_id": "tricore_ignition_conduit_extinction",
		"display_name": "Tri-Core Chimera",
		"is_nicknamed": true,
		"is_fused": true,
		"is_triple_fused": true,
		"is_unstable_chimera": true,
		"boss_hp_segments": 3,
		"triple_trio_id": "legendary_fossils",
		"triple_species_ids": ["ignition_fossil", "conduit_fossil", "extinction_fossil"],
		"head_species_id": "ignition_fossil",
		"body_species_id": "conduit_fossil",
		"types": ["Fire", "Electric", "Dragon"],
		"level": lv,
		"exp": 0,
		"nature": "timid",
		"base_stats": (calc.get("base_stats", { "hp": 115, "atk": 122, "def": 105, "sp_atk": 135, "sp_def": 105, "spd": 118 }) as Dictionary).duplicate(true),
		"moves": ["fire_blast", "thunderbolt", "draco_meteor", "hyper_voice"],
		"evs": { "hp": 120, "atk": 0, "def": 40, "sp_atk": 200, "sp_def": 40, "spd": 110 },
		"held_item": "life_orb",
		"status": "",
		"ability": "apex_predator",
		"is_shiny": false,
		"origin_zone": "storm_glass_lattice",
		"selected_sprite_key": "procedural_tricore",
	}
	_recalculate_member_stats(chimera)
	# Multi-segment raid boss durability boost for Vespera's Act 3 Climax Chimera
	chimera["max_hp"] = int(round(float(int(chimera.get("max_hp", 200))) * 1.35))
	chimera["hp"] = int(chimera["max_hp"])
	return chimera


func create_vex_starter_tricore(level: int = 74) -> Dictionary:
	var lv := clampi(level, 1, MAX_LEVEL)
	var calc := compute_triple_fusion_stats(["kindlony", "finnyx", "cycylo"], lv)
	var ace: Dictionary = {
		"species_id": "tricore_kindlony_finnyx_cycylo",
		"display_name": "Tri-Epoch Sovereign",
		"is_nicknamed": true,
		"is_fused": true,
		"is_triple_fused": true,
		"is_unstable_chimera": false,
		"triple_trio_id": "mesozoic_starters",
		"triple_species_ids": ["kindlony", "finnyx", "cycylo"],
		"head_species_id": "kindlony",
		"body_species_id": "finnyx",
		"types": ["Fire", "Water", "Grass"],
		"level": lv,
		"exp": 0,
		"nature": "jolly",
		"base_stats": (calc.get("base_stats", { "hp": 96, "atk": 108, "def": 92, "sp_atk": 106, "sp_def": 94, "spd": 104 }) as Dictionary).duplicate(true),
		"moves": ["flare_blitz", "hydro_pump", "leaf_blade", "dragon_dance"],
		"evs": { "hp": 60, "atk": 180, "def": 0, "sp_atk": 120, "sp_def": 0, "spd": 150 },
		"held_item": "focus_sash",
		"status": "",
		"ability": "adaptability",
		"is_shiny": false,
		"origin_zone": "splice_port",
		"selected_sprite_key": "procedural_tricore",
	}
	_recalculate_member_stats(ace)
	ace["hp"] = int(ace.get("max_hp", 200))
	return ace


func has_everstone(party_index: int) -> bool:
	if party_index < 0 or party_index >= party.size():
		return false
	return str(party[party_index].get("held_item", "")) == "everstone"


func evolve_party_member(
	party_index: int,
	auto_save: bool = true,
	ignore_everstone: bool = false,
	relic_species_filter: String = ""
) -> Dictionary:
	if party_index < 0 or party_index >= party.size():
		return { "ok": false, "reason": "invalid_index" }

	var member: Dictionary = party[party_index]
	if bool(member.get("is_fused", false)):
		return _evolve_fused_party_member(party_index, auto_save, ignore_everstone, relic_species_filter)

	var old_species_id: String = str(member.get("species_id", "")).to_lower()
	var evo: Dictionary = get_species_evolution_entry(old_species_id)
	if evo.is_empty():
		return { "ok": false, "reason": "cannot_evolve" }

	if not ignore_everstone and has_everstone(party_index):
		party_evolution_prevented.emit(party_index, "everstone")
		return { "ok": false, "reason": "everstone" }

	var new_species_id: String = str(evo.get("into", "")).to_lower()
	var new_display_name: String = str(evo.get("display_name", new_species_id.capitalize()))
	var old_display_name: String = str(member.get("display_name", old_species_id.capitalize()))
	var old_default_name: String = str(get_species_data(old_species_id).get("display_name", old_species_id.capitalize()))

	var is_custom_nickname: bool = bool(member.get("is_nicknamed", false))
	if not is_custom_nickname:
		var cur_lower := old_display_name.strip_edges().to_lower()
		is_custom_nickname = (
			not cur_lower.is_empty()
			and cur_lower != old_species_id
			and cur_lower != old_default_name.to_lower()
		)

	member["species_id"] = new_species_id
	if not is_custom_nickname:
		member["display_name"] = new_display_name

	var new_sp_data: Dictionary = get_species_data(new_species_id)
	if not new_sp_data.is_empty() and new_sp_data.has("types"):
		member["types"] = (new_sp_data["types"] as Array).duplicate()

	if evo.has("base_stats"):
		member["base_stats"] = (evo["base_stats"] as Dictionary).duplicate(true)
	elif new_sp_data.has("base_stats"):
		member["base_stats"] = (new_sp_data["base_stats"] as Dictionary).duplicate(true)
	var stat_gains: Dictionary = _recalculate_member_stats(member)

	party_evolved.emit(party_index, old_species_id, new_species_id)
	mark_species_caught(new_species_id, bool(member.get("is_shiny", member.get("shiny", false))), false)
	party_changed.emit()

	# Check evolved species' learnset at current level
	var cur_level: int = int(member.get("level", 1))
	var new_moves := get_moves_learned_at_level(new_species_id, cur_level)
	for move_id in new_moves:
		if not (member["moves"] as Array).has(move_id):
			_queue_move_learn(party_index, move_id)

	if auto_save:
		save_game()

	return {
		"ok": true,
		"is_fused": false,
		"old_species_id": old_species_id,
		"new_species_id": new_species_id,
		"old_display_name": old_display_name,
		"display_name": str(member.get("display_name", new_display_name)),
		"stat_gains": stat_gains,
	}


func _evolve_fused_party_member(
	party_index: int,
	auto_save: bool,
	ignore_everstone: bool,
	relic_species_filter: String
) -> Dictionary:
	var member: Dictionary = party[party_index]
	if not ignore_everstone and has_everstone(party_index):
		party_evolution_prevented.emit(party_index, "everstone")
		return { "ok": false, "reason": "everstone" }

	var cur_level: int = int(member.get("level", 1))
	var plan := get_pending_fusion_half_evolutions(member, cur_level, relic_species_filter)
	if not bool(plan["can_evolve"]):
		return { "ok": false, "reason": "cannot_evolve" }

	var old_species_id := str(member.get("species_id", "")).strip_edges().to_lower()
	var old_display_name := str(member.get("display_name", old_species_id.capitalize()))
	var old_head := str(plan["old_head"])
	var new_head := str(plan["new_head"])
	var old_body := str(plan["old_body"])
	var new_body := str(plan["new_body"])
	var head_evolved := bool(plan["head_evolves"])
	var body_evolved := bool(plan["body_evolves"])

	# Update stored snapshots so unfusing later preserves evolved halves
	if head_evolved and member.get("original_head_snapshot") is Dictionary:
		var h_snap := (member["original_head_snapshot"] as Dictionary).duplicate(true)
		var h_sp := get_species_data(new_head)
		h_snap["species_id"] = new_head
		h_snap["display_name"] = str(h_sp.get("display_name", new_head.capitalize()))
		if h_sp.has("base_stats"):
			h_snap["base_stats"] = (h_sp["base_stats"] as Dictionary).duplicate(true)
		if h_sp.has("types"):
			h_snap["types"] = (h_sp["types"] as Array).duplicate()
		member["original_head_snapshot"] = h_snap

	if body_evolved and member.get("original_body_snapshot") is Dictionary:
		var b_snap := (member["original_body_snapshot"] as Dictionary).duplicate(true)
		var b_sp := get_species_data(new_body)
		b_snap["species_id"] = new_body
		b_snap["display_name"] = str(b_sp.get("display_name", new_body.capitalize()))
		if b_sp.has("base_stats"):
			b_snap["base_stats"] = (b_sp["base_stats"] as Dictionary).duplicate(true)
		if b_sp.has("types"):
			b_snap["types"] = (b_sp["types"] as Array).duplicate()
		member["original_body_snapshot"] = b_snap

	var calc := compute_fusion_stats(
		new_head,
		new_body,
		cur_level,
		member.get("original_head_snapshot", {}) as Dictionary,
		member.get("original_body_snapshot", {}) as Dictionary
	)
	var new_species_id := str(calc["species_id"])
	member["head_species_id"] = new_head
	member["body_species_id"] = new_body
	member["head_id"] = new_head
	member["body_id"] = new_body
	member["head_dex_id"] = int(calc["head_dex_id"])
	member["body_dex_id"] = int(calc["body_dex_id"])
	member["species_id"] = new_species_id
	if not bool(member.get("is_nicknamed", false)):
		member["display_name"] = str(calc["display_name"])
	member["types"] = (calc["types"] as Array).duplicate()
	member["base_stats"] = (calc["base_stats"] as Dictionary).duplicate(true)

	# Preserve chosen badass/reference preference across evolution, clamping alt index cleanly
	var preferred_var := FusionSpriteBuilder.normalize_variant(str(member.get("fusion_sprite_variant", FusionSpriteBuilder.VARIANT_BADASS)))
	var var_paths := PortedDexLoader.resolve_fusion_variant_paths(new_head, new_body, preferred_var)
	member["fusion_sprite_variant"] = preferred_var
	member["fusion_sprite_index"] = clampi(int(member.get("fusion_sprite_index", 0)), 0, maxi(0, var_paths.size() - 1))

	var stat_gains: Dictionary = _recalculate_member_stats(member)
	var is_shiny := bool(member.get("is_shiny", member.get("shiny", false)))

	if head_evolved:
		mark_species_caught(new_head, is_shiny, false)
	if body_evolved:
		mark_species_caught(new_body, is_shiny, false)
	mark_fusion_registered(new_head, new_body, is_shiny, false)

	party_evolved.emit(party_index, old_species_id, new_species_id)
	party_changed.emit()

	# Check learnsets for every evolved half at current level
	var evolved_halves: Array[String] = []
	if head_evolved:
		evolved_halves.append(new_head)
	if body_evolved and not evolved_halves.has(new_body):
		evolved_halves.append(new_body)
	for evo_sp in evolved_halves:
		var new_moves := get_moves_learned_at_level(evo_sp, cur_level)
		for move_id in new_moves:
			if not (member["moves"] as Array).has(move_id):
				_queue_move_learn(party_index, move_id)

	if auto_save:
		save_game()

	return {
		"ok": true,
		"is_fused": true,
		"head_evolved": head_evolved,
		"body_evolved": body_evolved,
		"old_head": old_head,
		"new_head": new_head,
		"old_body": old_body,
		"new_body": new_body,
		"old_species_id": old_species_id,
		"new_species_id": new_species_id,
		"old_display_name": old_display_name,
		"display_name": str(member.get("display_name", str(calc["display_name"]))),
		"stat_gains": stat_gains,
		"fusion_sprite_variant": preferred_var,
	}


func _queue_evolution(party_index: int) -> void:
	if not _pending_evolutions.has(party_index):
		_pending_evolutions.append(party_index)


func start_evolution_ceremony(
	party_index: int,
	allow_cancel: bool = true,
	fast_mode: bool = false,
	font: Font = null,
	relic_species_filter: String = ""
) -> EvolutionPopup:
	if party_index < 0 or party_index >= party.size():
		return null
	var member: Dictionary = party[party_index]
	if allow_cancel and has_everstone(party_index):
		party_evolution_prevented.emit(party_index, "everstone")
		return null

	var is_fused := bool(member.get("is_fused", false))
	var sp_id: String = str(member.get("species_id", "")).strip_edges().to_lower()
	var next_sp: String = ""
	var fusion_plan: Dictionary = {}

	if is_fused:
		fusion_plan = get_pending_fusion_half_evolutions(member, int(member.get("level", 1)), relic_species_filter)
		if not bool(fusion_plan["can_evolve"]):
			return null
		next_sp = "%s_%s" % [str(fusion_plan["new_head"]), str(fusion_plan["new_body"])]
	else:
		var evo := get_species_evolution_entry(sp_id)
		if evo.is_empty():
			return null
		next_sp = str(evo.get("into", "")).strip_edges().to_lower()
		if next_sp.is_empty():
			return null

	if not is_inside_tree():
		evolve_party_member(party_index, true, not allow_cancel, relic_species_filter)
		return null

	var popup := EvolutionPopup.new()
	popup.fast_mode = fast_mode
	if is_fused:
		popup.setup_fused(
			party_index,
			str(fusion_plan["old_head"]),
			str(fusion_plan["old_body"]),
			str(fusion_plan["new_head"]),
			str(fusion_plan["new_body"]),
			allow_cancel,
			bool(member.get("is_shiny", false)),
			str(member.get("fusion_sprite_variant", FusionSpriteBuilder.VARIANT_BADASS)),
			int(member.get("fusion_sprite_index", 0)),
			relic_species_filter,
			font
		)
	else:
		popup.setup(party_index, sp_id, next_sp, allow_cancel, bool(member.get("is_shiny", false)), font)

	var popup_ref: WeakRef = weakref(popup)
	popup.dismissed.connect(func() -> void:
		var node_ref: Variant = popup_ref.get_ref()
		if _active_evolution_popup == node_ref:
			_active_evolution_popup = null
		_advance_pending_popups()
	)
	_active_evolution_popup = popup
	add_child(popup)
	return popup


func can_use_evolution_relic(party_index: int, relic_item_id: String) -> bool:
	if party_index < 0 or party_index >= party.size():
		return false
	var key := relic_item_id.strip_edges().to_lower()
	if not EVOLUTION_RELICS.has(key) or int(bag.get(key, 0)) <= 0:
		return false
	var req_sp := str((EVOLUTION_RELICS[key] as Dictionary).get("species_id", "*")).strip_edges().to_lower()
	var member: Dictionary = party[party_index]
	if bool(member.get("is_egg", false)):
		return false
	if bool(member.get("is_fused", false)):
		return bool(get_pending_fusion_half_evolutions(member, int(member.get("level", 1)), req_sp)["can_evolve"])
	var sp_id := str(member.get("species_id", "")).strip_edges().to_lower()
	if not can_species_evolve(sp_id):
		return false
	return req_sp == "*" or req_sp == sp_id


func use_evolution_relic(party_index: int, relic_item_id: String, fast_mode: bool = false, font: Font = null, auto_save: bool = true) -> Dictionary:
	if not can_use_evolution_relic(party_index, relic_item_id):
		return { "ok": false, "reason": "incompatible" }
	var key := relic_item_id.strip_edges().to_lower()
	var req_sp := str((EVOLUTION_RELICS[key] as Dictionary).get("species_id", "*")).strip_edges().to_lower()
	bag[key] = maxi(0, int(bag.get(key, 0)) - 1)
	if int(bag[key]) == 0:
		bag.erase(key)
	if auto_save:
		save_game()
	var popup := start_evolution_ceremony(party_index, false, fast_mode, font, req_sp)
	return {
		"ok": true,
		"popup": popup,
		"relic_id": key,
	}


func _show_next_evolution_popup() -> void:
	while not _pending_evolutions.is_empty():
		var p_idx: int = _pending_evolutions.pop_front()
		if p_idx < 0 or p_idx >= party.size():
			continue
		var member: Dictionary = party[p_idx]
		var lv: int = int(member.get("level", 1))
		if not can_member_evolve_at_level(member, lv):
			continue
		if has_everstone(p_idx):
			party_evolution_prevented.emit(p_idx, "everstone")
			continue
		var popup := start_evolution_ceremony(p_idx, true, false)
		if popup != null:
			return


# ==============================================================================
# G. Storage Box (PC System)
# ==============================================================================

func add_caught_creature(creature_data: Dictionary, auto_save: bool = true) -> Dictionary:
	var mon: Dictionary = _normalize_creature_dict(creature_data)
	var destination: String = ""
	var idx: int = -1

	if party.size() < MAX_PARTY_SIZE:
		idx = party.size()
		party.append(mon)
		destination = "party"
		party_changed.emit()
	else:
		idx = storage_box.size()
		storage_box.append(mon)
		destination = "storage_box"
		storage_box_changed.emit()

	mark_species_caught(str(mon.get("species_id", "")), bool(mon.get("is_shiny", mon.get("shiny", false))), false)
	creature_caught.emit(mon, destination)
	if auto_save:
		save_game()

	return {
		"ok": true,
		"destination": destination,
		"index": idx,
	}


func deposit_party_member(party_index: int, auto_save: bool = true) -> bool:
	if party.size() <= 1:
		return false
	if party_index < 0 or party_index >= party.size():
		return false
	# Prevent soft-locking the player with an Egg-only party
	if not bool(party[party_index].get("is_egg", false)):
		var other_non_eggs := 0
		for i in range(party.size()):
			if i != party_index and not bool(party[i].get("is_egg", false)):
				other_non_eggs += 1
		if other_non_eggs <= 0:
			return false
	var member: Dictionary = (party[party_index] as Dictionary).duplicate(true)
	party.remove_at(party_index)
	storage_box.append(member)
	party_changed.emit()
	storage_box_changed.emit()
	if auto_save:
		save_game()
	return true


func deposit_to_box(party_index: int, auto_save: bool = true) -> bool:
	return deposit_party_member(party_index, auto_save)


func withdraw_box_member(box_index: int, auto_save: bool = true) -> bool:
	if party.size() >= MAX_PARTY_SIZE:
		return false
	if box_index < 0 or box_index >= storage_box.size():
		return false
	var member: Dictionary = (storage_box[box_index] as Dictionary).duplicate(true)
	storage_box.remove_at(box_index)
	party.append(member)
	party_changed.emit()
	storage_box_changed.emit()
	if auto_save:
		save_game()
	return true


func withdraw_from_box(box_index: int, auto_save: bool = true) -> bool:
	return withdraw_box_member(box_index, auto_save)


func swap_party_and_box(party_index: int, box_index: int, auto_save: bool = true) -> bool:
	if party_index < 0 or party_index >= party.size():
		return false
	if box_index < 0 or box_index >= storage_box.size():
		return false
	var party_mon: Dictionary = (party[party_index] as Dictionary).duplicate(true)
	var box_mon: Dictionary = (storage_box[box_index] as Dictionary).duplicate(true)
	if not bool(party_mon.get("is_egg", false)) and bool(box_mon.get("is_egg", false)):
		var other_non_eggs := 0
		for i in range(party.size()):
			if i != party_index and not bool(party[i].get("is_egg", false)):
				other_non_eggs += 1
		if other_non_eggs <= 0:
			return false
	party[party_index] = box_mon
	storage_box[box_index] = party_mon
	party_changed.emit()
	storage_box_changed.emit()
	if auto_save:
		save_game()
	return true


# ==============================================================================
# H. Natures, Nature Mints & Shop Purchases
# ==============================================================================

func get_random_nature() -> String:
	var keys: Array = NATURES.keys()
	if keys.is_empty():
		return "hardy"
	return str(keys[randi() % keys.size()])


func get_nature_modifier(nature_id: String, stat_key: String) -> float:
	if stat_key == "hp" or stat_key == "max_hp":
		return 1.0
	var data: Dictionary = NATURES.get(nature_id.to_lower(), {})
	if data.is_empty():
		return 1.0
	if str(data.get("up", "")) == stat_key:
		return 1.1
	if str(data.get("down", "")) == stat_key:
		return 0.9
	return 1.0


func get_nature_summary(nature_id: String) -> String:
	var key := nature_id.to_lower()
	if not NATURES.has(key):
		key = "hardy"
	var title := key.capitalize()
	var data: Dictionary = NATURES[key]
	var up: String = str(data.get("up", ""))
	var down: String = str(data.get("down", ""))
	if up.is_empty() or down.is_empty():
		return "%s (Neutral)" % title
	return "%s (+%s / -%s)" % [title, _format_stat_name(up), _format_stat_name(down)]


func set_party_nature(party_index: int, nature_id: String, auto_save: bool = true) -> Dictionary:
	var key := nature_id.to_lower()
	if party_index < 0 or party_index >= party.size() or not NATURES.has(key):
		return { "ok": false, "reason": "invalid" }
	var member: Dictionary = party[party_index]
	var old_nature: String = str(member.get("nature", "hardy")).to_lower()
	member["nature"] = key
	var stat_changes: Dictionary = _recalculate_member_stats(member)
	party_changed.emit()
	if auto_save:
		save_game()
	return {
		"ok": true,
		"old_nature": old_nature,
		"new_nature": key,
		"stat_changes": stat_changes,
	}


func get_mint_nature_id(item_id: String) -> String:
	var lower := item_id.to_lower()
	if not lower.ends_with("_mint"):
		return ""
	var nat := lower.trim_suffix("_mint")
	return nat if NATURES.has(nat) else ""


func get_usable_mint_item_ids() -> Array[String]:
	var out: Array[String] = []
	for key in bag.keys():
		var item_id := str(key)
		if int(bag.get(item_id, 0)) > 0 and not get_mint_nature_id(item_id).is_empty():
			out.append(item_id)
	out.sort()
	return out


func get_effective_nature(member: Dictionary) -> String:
	var ov := str(member.get("nature_stat_override", "")).strip_edges().to_lower()
	if not ov.is_empty() and NATURES.has(ov):
		return ov
	var nat := str(member.get("nature", "hardy")).strip_edges().to_lower()
	return nat if NATURES.has(nat) else "hardy"


func can_use_nature_mint(party_index: int, item_id: String) -> bool:
	if party_index < 0 or party_index >= party.size():
		return false
	if bool(party[party_index].get("is_egg", false)):
		return false
	if int(bag.get(item_id, 0)) <= 0:
		return false
	var target_nature := get_mint_nature_id(item_id)
	if target_nature.is_empty():
		return false
	var cur_eff := get_effective_nature(party[party_index])
	return cur_eff != target_nature


func apply_nature_mint(party_index: int, mint_item_id: String, auto_save: bool = true) -> Dictionary:
	var item_key := mint_item_id.strip_edges().to_lower()
	if not can_use_nature_mint(party_index, item_key):
		return { "ok": false, "reason": "cannot_use" }

	var target_nature := get_mint_nature_id(item_key)
	var member: Dictionary = party[party_index]
	var old_eff: String = get_effective_nature(member)
	member["nature_stat_override"] = target_nature
	var stat_changes: Dictionary = _recalculate_member_stats(member)

	var remaining := maxi(0, int(bag.get(item_key, 0)) - 1)
	if remaining <= 0:
		bag.erase(item_key)
	else:
		bag[item_key] = remaining

	if AudioManager != null:
		AudioManager.play_sfx("stat_up", 0.02, -1.0)
	creature_mint_applied.emit(party_index, target_nature)
	party_changed.emit()
	if auto_save:
		save_game()

	return {
		"ok": true,
		"item_id": item_key,
		"old_nature": old_eff,
		"new_nature": target_nature,
		"nature_stat_override": target_nature,
		"remaining": remaining,
		"stat_changes": stat_changes,
	}


func use_nature_mint(party_index: int, item_id: String, auto_save: bool = true) -> Dictionary:
	if not can_use_nature_mint(party_index, item_id):
		return { "ok": false, "reason": "cannot_use" }
	var target_nature := get_mint_nature_id(item_id)
	party[party_index]["nature_stat_override"] = target_nature
	var nature_res := set_party_nature(party_index, target_nature, false)
	var remaining := maxi(0, int(bag.get(item_id, 0)) - 1)
	if remaining <= 0:
		bag.erase(item_id)
	else:
		bag[item_id] = remaining
	if AudioManager != null:
		AudioManager.play_sfx("stat_up", 0.02, -1.0)
	creature_mint_applied.emit(party_index, target_nature)
	if auto_save:
		save_game()
	return {
		"ok": true,
		"item_id": item_id,
		"old_nature": str(nature_res.get("old_nature", "")),
		"new_nature": target_nature,
		"nature_stat_override": target_nature,
		"remaining": remaining,
		"stat_changes": nature_res.get("stat_changes", {}),
	}


func get_species_standard_abilities(species_id: String) -> Array[String]:
	var key := species_id.strip_edges().to_lower()
	var out: Array[String] = []
	if SPECIES_STANDARD_ABILITIES.has(key):
		for ab in (SPECIES_STANDARD_ABILITIES[key] as Array):
			var clean := str(ab).strip_edges().to_lower().replace(" ", "_")
			if not clean.is_empty() and not out.has(clean):
				out.append(clean)
	if ported_species_db.has(key):
		var raw_abs: Variant = (ported_species_db[key] as Dictionary).get("abilities", [])
		if raw_abs is Array:
			for ab in (raw_abs as Array):
				var clean := str(ab).strip_edges().to_lower().replace(" ", "_")
				if not clean.is_empty() and not out.has(clean):
					out.append(clean)
	return out


func get_creature_standard_abilities(member: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if bool(member.get("is_fused", false)):
		var h_id := str(member.get("head_species_id", member.get("head_id", ""))).strip_edges().to_lower()
		var b_id := str(member.get("body_species_id", member.get("body_id", ""))).strip_edges().to_lower()
		for sp_id in [h_id, b_id]:
			for ab in get_species_standard_abilities(sp_id):
				if not out.has(ab):
					out.append(ab)
	else:
		out = get_species_standard_abilities(str(member.get("species_id", "")))
	return out


func get_creature_hidden_abilities(member: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if bool(member.get("is_fused", false)):
		var h_id := str(member.get("head_species_id", member.get("head_id", ""))).strip_edges().to_lower()
		var b_id := str(member.get("body_species_id", member.get("body_id", ""))).strip_edges().to_lower()
		for sp_id in [h_id, b_id]:
			if sp_id.is_empty():
				continue
			var ha := get_species_hidden_ability(sp_id)
			if not ha.is_empty() and not out.has(ha):
				out.append(ha)
	else:
		var ha := get_species_hidden_ability(str(member.get("species_id", "")))
		if not ha.is_empty():
			out.append(ha)
	return out


func apply_ability_capsule(party_index: int, target_ability: String = "", auto_save: bool = true) -> Dictionary:
	if party_index < 0 or party_index >= party.size():
		return { "ok": false, "reason": "invalid_party_index" }
	if int(bag.get("ability_capsule", 0)) <= 0:
		return { "ok": false, "reason": "no_ability_capsule" }

	var member: Dictionary = party[party_index]
	if bool(member.get("is_egg", false)):
		return { "ok": false, "reason": "is_egg" }
	var pool: Array[String] = get_creature_standard_abilities(member)
	if pool.is_empty():
		return { "ok": false, "reason": "no_standard_abilities" }

	var cur_ab := str(member.get("ability", "")).strip_edges().to_lower().replace(" ", "_")
	var desired := target_ability.strip_edges().to_lower().replace(" ", "_")
	var chosen := ""

	if not desired.is_empty():
		if not pool.has(desired) or desired == cur_ab:
			return { "ok": false, "reason": "invalid_target_ability", "available_abilities": pool }
		chosen = desired
	else:
		var idx := pool.find(cur_ab)
		if idx >= 0 and pool.size() > 1:
			chosen = pool[(idx + 1) % pool.size()]
		else:
			for cand in pool:
				if cand != cur_ab:
					chosen = cand
					break
		if chosen.is_empty():
			return { "ok": false, "reason": "no_alternate_ability", "available_abilities": pool }

	member["ability"] = chosen
	var remaining := maxi(0, int(bag.get("ability_capsule", 0)) - 1)
	if remaining <= 0:
		bag.erase("ability_capsule")
	else:
		bag["ability_capsule"] = remaining

	if AudioManager != null:
		AudioManager.play_sfx("stat_up", 0.02, -1.0)
	creature_ability_changed.emit(party_index, chosen)
	party_changed.emit()
	if auto_save:
		save_game()

	return {
		"ok": true,
		"old_ability": cur_ab,
		"new_ability": chosen,
		"available_abilities": pool,
		"remaining": remaining,
	}


func apply_ability_patch(party_index: int, target_hidden_ability: String = "", auto_save: bool = true) -> Dictionary:
	if party_index < 0 or party_index >= party.size():
		return { "ok": false, "reason": "invalid_party_index" }
	if int(bag.get("ability_patch", 0)) <= 0:
		return { "ok": false, "reason": "no_ability_patch" }

	var member: Dictionary = party[party_index]
	if bool(member.get("is_egg", false)):
		return { "ok": false, "reason": "is_egg" }
	var ha_pool: Array[String] = get_creature_hidden_abilities(member)
	if ha_pool.is_empty():
		return { "ok": false, "reason": "no_hidden_ability" }

	var cur_ab := str(member.get("ability", "")).strip_edges().to_lower().replace(" ", "_")
	var desired := target_hidden_ability.strip_edges().to_lower().replace(" ", "_")
	var chosen := ""

	if not desired.is_empty():
		if not ha_pool.has(desired) or desired == cur_ab:
			return { "ok": false, "reason": "invalid_target_hidden_ability", "available_hidden_abilities": ha_pool }
		chosen = desired
	else:
		var idx := ha_pool.find(cur_ab)
		if idx >= 0 and ha_pool.size() > 1:
			chosen = ha_pool[(idx + 1) % ha_pool.size()]
		else:
			for cand in ha_pool:
				if cand != cur_ab:
					chosen = cand
					break
		if chosen.is_empty():
			return { "ok": false, "reason": "already_has_hidden_ability", "available_hidden_abilities": ha_pool }

	member["hidden_ability_unlocked"] = true
	member["ability"] = chosen
	var remaining := maxi(0, int(bag.get("ability_patch", 0)) - 1)
	if remaining <= 0:
		bag.erase("ability_patch")
	else:
		bag["ability_patch"] = remaining

	if AudioManager != null:
		AudioManager.play_sfx("stat_up", 0.02, -1.0)
	creature_ability_changed.emit(party_index, chosen)
	party_changed.emit()
	if auto_save:
		save_game()

	return {
		"ok": true,
		"old_ability": cur_ab,
		"new_ability": chosen,
		"available_hidden_abilities": ha_pool,
		"hidden_ability_unlocked": true,
		"remaining": remaining,
	}


func buy_item(item_id: String, unit_price: int, quantity: int = 1, auto_save: bool = true) -> bool:
	if item_id.is_empty() or unit_price < 0 or quantity <= 0:
		return false
	var total_cost: int = unit_price * quantity
	if wallet < total_cost:
		return false
	wallet -= total_cost
	wallet_changed.emit(wallet)
	bag[item_id] = int(bag.get(item_id, 0)) + quantity
	if auto_save:
		save_game()
	return true


func get_item_sell_price(item_id: String) -> int:
	var key := item_id.strip_edges().to_lower()
	if key.is_empty() or key == "shiny_charm" or key.begins_with("tm_"):
		return 0
	if RECOVERY_ITEMS.has(key):
		return maxi(50, int((RECOVERY_ITEMS[key] as Dictionary).get("price", 200)) / 2)
	if CATCH_ORBS_CATALOG.has(key):
		return maxi(50, int((CATCH_ORBS_CATALOG[key] as Dictionary).get("price", 200)) / 2)
	if HELD_RELIC_CATALOG.has(key):
		return maxi(200, int((HELD_RELIC_CATALOG[key] as Dictionary).get("price", 1600)) / 2)
	if EVOLUTION_RELICS.has(key):
		return maxi(400, int((EVOLUTION_RELICS[key] as Dictionary).get("price", 2000)) / 2)
	if VITAMINS.has(key):
		return 1000
	if EV_BERRIES.has(key):
		return 200
	if FOSSIL_CATALOG.has(key):
		return 750
	if key.ends_with("_mint"):
		return 1250
	if key == "ability_capsule":
		return 2500
	if key == "ability_patch":
		return 5000
	return 150


func sell_item(item_id: String, quantity: int = 1, auto_save: bool = true) -> Dictionary:
	var key := item_id.strip_edges().to_lower()
	var owned: int = int(bag.get(key, 0))
	var qty: int = mini(owned, maxi(0, quantity))
	var unit_val: int = get_item_sell_price(key)
	if qty <= 0 or unit_val <= 0:
		return { "ok": false, "earned": 0 }
	bag[key] = owned - qty
	if int(bag[key]) <= 0:
		bag.erase(key)
	var earned: int = unit_val * qty
	wallet += earned
	wallet_changed.emit(wallet)
	if auto_save:
		save_game()
	return { "ok": true, "earned": earned, "quantity": qty }


func buy_bp_item(item_id: String, bp_unit_cost: int, quantity: int = 1, auto_save: bool = true) -> bool:
	var key := item_id.strip_edges().to_lower()
	if key.is_empty() or bp_unit_cost <= 0 or quantity <= 0:
		return false
	var total_bp: int = bp_unit_cost * quantity
	if not spend_battle_points(total_bp, false):
		return false
	bag[key] = int(bag.get(key, 0)) + quantity
	if auto_save:
		save_game()
	return true


func use_recovery_item(party_index: int, item_id: String, auto_save: bool = true) -> Dictionary:
	if party_index < 0 or party_index >= party.size():
		return { "ok": false, "reason": "invalid_index" }
	var key := item_id.strip_edges().to_lower()
	if not RECOVERY_ITEMS.has(key) or int(bag.get(key, 0)) <= 0:
		return { "ok": false, "reason": "no_item" }

	var spec: Dictionary = RECOVERY_ITEMS[key] as Dictionary
	var mon: Dictionary = party[party_index]
	if bool(mon.get("is_egg", false)):
		return { "ok": false, "reason": "is_egg" }
	var cur_hp: int = int(mon.get("hp", 0))
	var max_hp_v: int = maxi(1, int(mon.get("max_hp", 1)))
	var cur_status: String = str(mon.get("status", "")).strip_edges()
	var is_revive: bool = bool(spec.get("revive", false))
	var heal_amt: int = int(spec.get("heal", 0))
	var cure_st: bool = bool(spec.get("cure_status", false))

	var applied := false
	var healed := 0
	if is_revive:
		if cur_hp > 0:
			return { "ok": false, "reason": "not_fainted" }
		var ratio: float = float(spec.get("revive_ratio", 0.5))
		var target_hp: int = clampi(maxi(1, int(round(float(max_hp_v) * ratio))), 1, max_hp_v)
		mon["hp"] = target_hp
		mon["status"] = ""
		healed = target_hp
		applied = true
	else:
		if cur_hp <= 0:
			return { "ok": false, "reason": "fainted" }
		if heal_amt > 0 and cur_hp < max_hp_v:
			var new_hp: int = mini(max_hp_v, cur_hp + heal_amt)
			healed = new_hp - cur_hp
			mon["hp"] = new_hp
			applied = true
		if cure_st and not cur_status.is_empty():
			mon["status"] = ""
			applied = true

	if not applied:
		return { "ok": false, "reason": "no_effect" }

	bag[key] = maxi(0, int(bag.get(key, 0)) - 1)
	if int(bag[key]) == 0:
		bag.erase(key)

	party_changed.emit()
	if auto_save:
		save_game()
	return { "ok": true, "healed": healed, "cured_status": cure_st and not cur_status.is_empty() }


func equip_held_item_from_bag(party_index: int, item_id: String, auto_save: bool = true) -> Dictionary:
	if party_index < 0 or party_index >= party.size():
		return { "ok": false, "reason": "invalid_index" }
	var key := item_id.strip_edges().to_lower()
	if key.is_empty() or int(bag.get(key, 0)) <= 0:
		return { "ok": false, "reason": "no_item" }

	var mon: Dictionary = party[party_index]
	if bool(mon.get("is_egg", false)):
		return { "ok": false, "reason": "is_egg" }
	var prev_item: String = str(mon.get("held_item", "")).strip_edges().to_lower()
	if prev_item == key:
		return { "ok": false, "reason": "already_equipped" }

	bag[key] = maxi(0, int(bag.get(key, 0)) - 1)
	if int(bag[key]) == 0:
		bag.erase(key)
	if not prev_item.is_empty():
		bag[prev_item] = int(bag.get(prev_item, 0)) + 1

	mon["held_item"] = key
	party_changed.emit()
	if auto_save:
		save_game()
	return { "ok": true, "equipped": key, "returned": prev_item }


func unequip_held_item_to_bag(party_index: int, auto_save: bool = true) -> String:
	if party_index < 0 or party_index >= party.size():
		return ""
	var mon: Dictionary = party[party_index]
	if bool(mon.get("is_egg", false)):
		return ""
	var prev_item: String = str(mon.get("held_item", "")).strip_edges().to_lower()
	if prev_item.is_empty():
		return ""
	mon["held_item"] = ""
	bag[prev_item] = int(bag.get(prev_item, 0)) + 1
	party_changed.emit()
	if auto_save:
		save_game()
	return prev_item


func get_species_era(species_id: String) -> String:
	var key := species_id.strip_edges().to_lower()
	if SPECIES_ERA_MAP.has(key):
		return str(SPECIES_ERA_MAP[key])
	if ported_species_db.has(key):
		return str((ported_species_db[key] as Dictionary).get("era_tag", "Post-Game"))
	return "Triassic"


func get_ability_description(ability_id: String) -> String:
	var key := ability_id.strip_edges().to_lower().replace(" ", "_")
	if key.is_empty():
		return "Standard prehistoric instinct."
	return str(ABILITY_DESCRIPTIONS.get(key, "Enhances combat specialization in real-time arena battles."))


# ==============================================================================
# I. Battle-Wide Weather State
# ==============================================================================

func set_weather(weather: int, duration: float = 15.0) -> void:
	if weather == Weather.NONE or duration <= 0.0:
		clear_weather()
		return
	active_weather = weather
	_weather_time_left = duration
	weather_changed.emit(active_weather, _weather_time_left)


func clear_weather() -> void:
	var was_active: bool = (active_weather != Weather.NONE or _weather_time_left > 0.0)
	active_weather = Weather.NONE
	_weather_time_left = 0.0
	if was_active:
		weather_changed.emit(Weather.NONE, 0.0)


func get_weather_label(weather: int = -1) -> String:
	var w: int = active_weather if weather < 0 else weather
	match w:
		Weather.SUN:
			return "SUN"
		Weather.RAIN:
			return "RAIN"
		Weather.SANDSTORM:
			return "SANDSTORM"
		Weather.SNOW:
			return "SNOW"
		_:
			return ""


# ==============================================================================
# I-2. Battle-Wide Terrain State
# ==============================================================================

func set_terrain(terrain: int, duration: float = 15.0) -> void:
	active_terrain = terrain
	_terrain_time_left = maxf(0.0, duration) if terrain != Terrain.NONE else 0.0
	terrain_changed.emit(active_terrain, _terrain_time_left)


func clear_terrain() -> void:
	if active_terrain == Terrain.NONE:
		return
	active_terrain = Terrain.NONE
	_terrain_time_left = 0.0
	terrain_changed.emit(Terrain.NONE, 0.0)


func get_terrain_label(terrain: int = -1) -> String:
	var t: int = active_terrain if terrain < 0 else terrain
	match t:
		Terrain.ELECTRIC:
			return "ELECTRIC"
		Terrain.GRASSY:
			return "GRASSY"
		Terrain.PSYCHIC:
			return "PSYCHIC"
		Terrain.MISTY:
			return "MISTY"
		_:
			return ""


# ==============================================================================
# J. Battle Entry Hazards State
# ==============================================================================

func reset_battle_hazards() -> void:
	for side in ["player", "enemy"]:
		battle_hazards[side] = { "stealth_rock": false, "spikes": 0, "toxic_spikes": 0, "sticky_web": false }
		hazards_changed.emit(side, battle_hazards[side].duplicate())


func get_side_hazards(side: String) -> Dictionary:
	return battle_hazards.get(side, { "stealth_rock": false, "spikes": 0, "toxic_spikes": 0, "sticky_web": false })


func has_any_hazards(side: String) -> bool:
	var h := get_side_hazards(side)
	return bool(h.get("stealth_rock", false)) or int(h.get("spikes", 0)) > 0 or int(h.get("toxic_spikes", 0)) > 0 or bool(h.get("sticky_web", false))


func add_entry_hazard(side: String, hazard_id: String) -> bool:
	if not battle_hazards.has(side):
		return false
	var h: Dictionary = battle_hazards[side]

	match hazard_id:
		"stealth_rock":
			if bool(h.get("stealth_rock", false)):
				return false
			h["stealth_rock"] = true
		"spikes":
			if int(h.get("spikes", 0)) >= MAX_SPIKES_LAYERS:
				return false
			h["spikes"] = int(h.get("spikes", 0)) + 1
		"toxic_spikes":
			if int(h.get("toxic_spikes", 0)) >= MAX_TOXIC_SPIKES_LAYERS:
				return false
			h["toxic_spikes"] = int(h.get("toxic_spikes", 0)) + 1
		"sticky_web":
			if bool(h.get("sticky_web", false)):
				return false
			h["sticky_web"] = true
		_:
			return false

	hazards_changed.emit(side, h.duplicate())
	return true


func clear_toxic_spikes(side: String) -> bool:
	if not battle_hazards.has(side):
		return false
	var h: Dictionary = battle_hazards[side]
	if int(h["toxic_spikes"]) <= 0:
		return false
	h["toxic_spikes"] = 0
	hazards_changed.emit(side, h.duplicate())
	return true


func clear_side_hazards(side: String) -> bool:
	if not has_any_hazards(side):
		return false
	battle_hazards[side] = { "stealth_rock": false, "spikes": 0, "toxic_spikes": 0, "sticky_web": false }
	hazards_changed.emit(side, battle_hazards[side].duplicate())
	return true


func _tick_battle_screens_and_field(delta: float) -> void:
	for side in ["player", "enemy"]:
		var sc: Dictionary = battle_screens[side]
		var changed := false
		for key in ["reflect", "light_screen", "aurora_veil", "tailwind"]:
			var rem: float = float(sc.get(key, 0.0))
			if rem > 0.0:
				var next_rem := maxf(0.0, rem - delta)
				sc[key] = next_rem
				if next_rem == 0.0:
					changed = true
		if changed:
			screens_changed.emit(side, sc.duplicate())

	if trick_room_time_left > 0.0:
		trick_room_time_left = maxf(0.0, trick_room_time_left - delta)
		if trick_room_time_left == 0.0:
			trick_room_changed.emit(false, 0.0)


func set_side_screen(side: String, screen_id: String, duration: float = 18.0) -> bool:
	if not battle_screens.has(side):
		return false
	var key := screen_id.strip_edges().to_lower()
	var sc: Dictionary = battle_screens[side]
	if not sc.has(key) or duration <= 0.0:
		return false
	if key == "aurora_veil" and active_weather != Weather.SNOW:
		return false
	sc[key] = maxf(float(sc[key]), duration)
	screens_changed.emit(side, sc.duplicate())
	return true


func has_side_screen(side: String, screen_id: String) -> bool:
	if not battle_screens.has(side):
		return false
	return float((battle_screens[side] as Dictionary).get(screen_id.strip_edges().to_lower(), 0.0)) > 0.0


func get_side_screens(side: String) -> Dictionary:
	return (battle_screens.get(side, { "reflect": 0.0, "light_screen": 0.0, "aurora_veil": 0.0, "tailwind": 0.0 }) as Dictionary).duplicate()


func clear_side_screens(side: String) -> bool:
	if not battle_screens.has(side):
		return false
	var sc: Dictionary = battle_screens[side]
	var had := float(sc.get("reflect", 0.0)) > 0.0 or float(sc.get("light_screen", 0.0)) > 0.0 or float(sc.get("aurora_veil", 0.0)) > 0.0
	if not had:
		return false
	sc["reflect"] = 0.0
	sc["light_screen"] = 0.0
	sc["aurora_veil"] = 0.0
	screens_changed.emit(side, sc.duplicate())
	return true


func clear_all_screens() -> bool:
	var a := clear_side_screens("player")
	var b := clear_side_screens("enemy")
	return a or b


func is_tailwind_active(side: String) -> bool:
	return has_side_screen(side, "tailwind")


func toggle_trick_room(duration: float = 14.0) -> bool:
	if trick_room_time_left > 0.0:
		trick_room_time_left = 0.0
		trick_room_changed.emit(false, 0.0)
		return false
	trick_room_time_left = maxf(1.0, duration)
	trick_room_changed.emit(true, trick_room_time_left)
	return true


func is_trick_room_active() -> bool:
	return trick_room_time_left > 0.0


func queue_side_wish(side: String, heal_amount: int, delay_sec: float = 3.5) -> void:
	if not pending_wishes.has(side):
		return
	pending_wishes[side] = {
		"heal_amount": maxi(1, heal_amount),
		"time_left": maxf(0.1, delay_sec),
	}


func tick_side_wish(side: String, delta: float) -> int:
	if not pending_wishes.has(side):
		return 0
	var w: Dictionary = pending_wishes[side] as Dictionary
	if w.is_empty():
		return 0
	w["time_left"] = float(w.get("time_left", 0.0)) - delta
	if float(w["time_left"]) <= 0.0:
		var amt: int = int(w.get("heal_amount", 0))
		pending_wishes[side] = {}
		return amt
	return 0


func reset_battle_field_effects() -> void:
	reset_battle_hazards()
	for side in ["player", "enemy"]:
		battle_screens[side] = { "reflect": 0.0, "light_screen": 0.0, "aurora_veil": 0.0, "tailwind": 0.0 }
		screens_changed.emit(side, battle_screens[side].duplicate())
		pending_wishes[side] = {}
	if trick_room_time_left > 0.0:
		trick_room_time_left = 0.0
		trick_room_changed.emit(false, 0.0)


func clear_all_hazards() -> bool:
	var cleared_p := clear_side_hazards("player")
	var cleared_e := clear_side_hazards("enemy")
	return cleared_p or cleared_e


# ==============================================================================
# K. Paleodex Tracking
# ==============================================================================

func get_paleodex_entry(species_id: String) -> Dictionary:
	var key := species_id.strip_edges().to_lower()
	if key == "" or not paleodex.has(key):
		return { "seen": false, "caught": false, "shiny": false }
	return (paleodex[key] as Dictionary).duplicate()


func get_paleodex_catalog_entry(species_id: String) -> Dictionary:
	var key := species_id.strip_edges().to_lower()
	for cat in PALEODEX_CATALOG:
		if str(cat.get("id", "")).to_lower() == key:
			return cat
	return {}


func mark_species_seen(species_id: String, is_shiny: bool = false, auto_save: bool = false) -> bool:
	var key := species_id.strip_edges().to_lower()
	if key == "":
		return false

	var entry: Dictionary = paleodex.get(key, { "seen": false, "caught": false, "shiny": false })
	var changed := false

	if not bool(entry.get("seen", false)):
		entry["seen"] = true
		changed = true
	if is_shiny and not bool(entry.get("shiny", false)):
		entry["shiny"] = true
		changed = true

	if changed:
		paleodex[key] = entry
		paleodex_updated.emit(key, entry.duplicate())
		if is_shiny:
			EpochMedalManager.notify_event("shiny_obtained", { "species_id": key })
		else:
			EpochMedalManager.evaluate_all_medals(true)
		if auto_save:
			save_game()
		_check_paleodex_completion()

	return changed


func mark_species_caught(species_id: String, is_shiny: bool = false, auto_save: bool = false) -> bool:
	var key := species_id.strip_edges().to_lower()
	if key == "":
		return false

	var entry: Dictionary = paleodex.get(key, { "seen": false, "caught": false, "shiny": false })
	var changed := false

	if not bool(entry.get("seen", false)):
		entry["seen"] = true
		changed = true
	if not bool(entry.get("caught", false)):
		entry["caught"] = true
		changed = true
	if is_shiny and not bool(entry.get("shiny", false)):
		entry["shiny"] = true
		changed = true

	if changed:
		paleodex[key] = entry
		paleodex_updated.emit(key, entry.duplicate())
		if is_shiny:
			EpochMedalManager.notify_event("shiny_obtained", { "species_id": key })
		else:
			EpochMedalManager.evaluate_all_medals(true)
		if auto_save:
			save_game()
		_check_paleodex_completion()

	return changed


func get_paleodex_counts() -> Dictionary:
	var seen_count := 0
	var caught_count := 0
	var shiny_count := 0

	for entry in paleodex.values():
		if not (entry is Dictionary):
			continue
		if bool(entry.get("seen", false)):
			seen_count += 1
		if bool(entry.get("caught", false)):
			caught_count += 1
		if bool(entry.get("shiny", false)):
			shiny_count += 1

	return {
		"seen": seen_count,
		"caught": caught_count,
		"shiny": shiny_count,
	}


func has_shiny_charm() -> bool:
	return int(bag.get("shiny_charm", 0)) > 0


func roll_is_shiny(shiny_odds: int = BASE_SHINY_ODDS) -> bool:
	var effective_odds: int = shiny_odds
	if effective_odds <= 0:
		return false
	if has_shiny_charm():
		effective_odds = maxi(1, int(round(float(effective_odds) / 3.0)))
	return (randi() % effective_odds) == 0


func is_paleodex_complete() -> bool:
	if PALEODEX_CATALOG.is_empty():
		return false
	for spec in PALEODEX_CATALOG:
		var sp_id := str(spec["id"]).strip_edges().to_lower()
		var entry := get_paleodex_entry(sp_id)
		if not bool(entry.get("caught", false)):
			return false
	return true


func _check_paleodex_completion(banner_font: Font = null) -> void:
	if shiny_charm_awarded or not is_paleodex_complete():
		return

	shiny_charm_awarded = true
	bag["shiny_charm"] = maxi(1, int(bag.get("shiny_charm", 0)) + 1)
	paleodex_completed.emit()
	save_game()

	_show_shiny_charm_banner(banner_font)


func _show_shiny_charm_banner(banner_font: Font = null) -> void:
	if is_instance_valid(_active_reward_banner) or not is_inside_tree():
		return

	var banner := _ShinyCharmRewardPopup.new(banner_font)
	_active_reward_banner = banner
	add_child(banner)
	await banner.finished
	if is_instance_valid(banner):
		banner.queue_free()
	if _active_reward_banner == banner:
		_active_reward_banner = null


func prepare_wild_encounter(species_id: String, level: int = 5, shiny_odds: int = BASE_SHINY_ODDS, force_shiny: bool = false) -> Dictionary:
	var key := species_id.strip_edges().to_lower()
	if key.is_empty():
		var pool := ["kindlony", "finnyx", "cycylo"]
		key = pool[randi() % pool.size()]
	var encounter: Dictionary = create_creature(key, clampi(level, 1, MAX_LEVEL))
	encounter["moves"] = get_default_moves_for_level(key, clampi(level, 1, MAX_LEVEL))
	var effective_odds: int = shiny_odds
	if effective_odds > 0 and has_shiny_charm():
		effective_odds = maxi(1, int(round(float(effective_odds) / 3.0)))
	var is_shiny: bool = force_shiny or (effective_odds > 0 and (randi() % effective_odds) == 0)
	encounter["is_shiny"] = is_shiny
	mark_species_seen(str(encounter["species_id"]), bool(encounter["is_shiny"]), false)
	return encounter


# ==============================================================================
# L. Overworld Habitats, Warps, Return State, Story Flags, Trainers, Trials & Pickups
# ==============================================================================

func get_habitat_config(zone_id: String = "") -> Dictionary:
	var key := zone_id.strip_edges().to_lower()
	if key.is_empty():
		key = current_habitat_id
	if HABITAT_ENCOUNTERS.has(key):
		return HABITAT_ENCOUNTERS[key] as Dictionary
	return HABITAT_ENCOUNTERS["cycad_trail"] as Dictionary


func roll_habitat_weather(zone_id: String = "") -> int:
	var cfg := get_habitat_config(zone_id)
	var odds: Dictionary = cfg.get("weather_odds", {})
	if odds.is_empty():
		return Weather.NONE
	var total_w: int = 0
	for w_key in odds.keys():
		total_w += maxi(0, int(odds[w_key]))
	if total_w <= 0:
		return Weather.NONE
	var roll: int = randi() % total_w
	var accum: int = 0
	for w_key in odds.keys():
		accum += maxi(0, int(odds[w_key]))
		if roll < accum:
			return int(w_key)
	return Weather.NONE


func set_current_habitat(habitat_id: String, weather: int = -1) -> void:
	var key := habitat_id.strip_edges().to_lower()
	if key.is_empty():
		return
	current_habitat_id = key
	if weather >= Weather.NONE and weather <= Weather.SANDSTORM:
		current_overworld_weather = weather
	else:
		current_overworld_weather = roll_habitat_weather(key)
	habitat_changed.emit(current_habitat_id, current_overworld_weather)


func roll_habitat_encounter(zone_id: String = "", shiny_odds: int = BASE_SHINY_ODDS, force_shiny: bool = false) -> Dictionary:
	var key := zone_id.strip_edges().to_lower()
	if key.is_empty():
		key = current_habitat_id
	var cfg := get_habitat_config(key)
	var pool: Array = cfg.get("pool", [])
	if pool.is_empty():
		var fallback := prepare_wild_encounter("cycylo", 5, shiny_odds, force_shiny)
		fallback["habitat_id"] = key
		fallback["weather"] = current_overworld_weather
		return fallback

	var total_weight: int = 0
	for item in pool:
		total_weight += maxi(1, int((item as Dictionary).get("weight", 1)))

	var roll: int = randi() % maxi(1, total_weight)
	var accum: int = 0
	var chosen: Dictionary = pool[0] as Dictionary
	for item in pool:
		var d: Dictionary = item as Dictionary
		accum += maxi(1, int(d.get("weight", 1)))
		if roll < accum:
			chosen = d
			break

	var sp_id := str(chosen.get("species_id", "cycylo"))
	var min_lv := clampi(int(chosen.get("min_lvl", 3)), 1, MAX_LEVEL)
	var max_lv := clampi(int(chosen.get("max_lvl", min_lv)), min_lv, MAX_LEVEL)
	var rolled_lv := randi_range(min_lv, max_lv)

	var encounter := prepare_wild_encounter(sp_id, rolled_lv, shiny_odds, force_shiny)
	encounter["habitat_id"] = key if HABITAT_ENCOUNTERS.has(key) else "cycad_trail"
	encounter["weather"] = current_overworld_weather
	return encounter


func set_last_heal_point(scene_path: String, pos: Vector2, hub_name: String = "CAMP", auto_save: bool = true) -> void:
	set_last_healing_hub(scene_path, pos, hub_name, auto_save)


func snapshot_overworld_return_state(scene_path: String, pos: Vector2, facing_dir: Vector2 = Vector2.DOWN) -> void:
	return_overworld_state = {
		"scene_path": scene_path,
		"position": pos,
		"facing_dir": facing_dir if facing_dir.length_squared() > 0.01 else Vector2.DOWN,
	}


func consume_overworld_return_state() -> Dictionary:
	if return_overworld_state.is_empty():
		return {}
	var snap: Dictionary = return_overworld_state.duplicate(true)
	return_overworld_state.clear()
	return snap


func consume_pending_warp_spawn_id() -> String:
	var sid := pending_warp_spawn_id
	pending_warp_spawn_id = ""
	return sid


# --- Building Exit Bookmark Helpers (Gen 5 Exterior <-> Interior Seamless Return) ---

func set_last_building_exit(
	scene_path: String,
	exit_pos: Vector2,
	facing_dir: Vector2 = Vector2.DOWN,
	building_id: String = "",
	auto_save: bool = false
) -> void:
	var norm_dir := facing_dir.normalized() if facing_dir.length_squared() > 0.01 else Vector2.DOWN
	last_building_exit = {
		"scene_path": scene_path,
		"exit_pos": exit_pos,
		"facing_dir": norm_dir,
		"building_id": building_id.strip_edges(),
	}
	_pending_building_exit_restore = false
	building_exit_bookmarked.emit(last_building_exit.duplicate(true))
	if auto_save:
		save_game()


func has_last_building_exit() -> bool:
	return not last_building_exit.is_empty() and not str(last_building_exit.get("scene_path", "")).is_empty()


func clear_last_building_exit() -> void:
	last_building_exit.clear()
	_pending_building_exit_restore = false


func queue_building_exit_restore() -> void:
	if not last_building_exit.is_empty():
		_pending_building_exit_restore = true


func consume_last_building_exit(only_if_pending: bool = false) -> Dictionary:
	if last_building_exit.is_empty():
		_pending_building_exit_restore = false
		return {}
	if only_if_pending and not _pending_building_exit_restore:
		return {}
	var snap: Dictionary = last_building_exit.duplicate(true)
	last_building_exit.clear()
	_pending_building_exit_restore = false
	return snap


func exit_current_building(fallback_scene_path: String = "res://scenes/overworld/basalt_haven.tscn", fade_duration: float = 0.22) -> void:
	var target_scene: String = str(last_building_exit.get("scene_path", ""))
	if target_scene.is_empty():
		target_scene = fallback_scene_path
	if not last_building_exit.is_empty():
		_pending_building_exit_restore = true
	await transition_to_scene(target_scene, "", fade_duration)


func _serialize_building_exit() -> Dictionary:
	if last_building_exit.is_empty():
		return {}
	var pos: Vector2 = last_building_exit.get("exit_pos", Vector2.ZERO) as Vector2
	var dir: Vector2 = last_building_exit.get("facing_dir", Vector2.DOWN) as Vector2
	return {
		"scene_path": str(last_building_exit.get("scene_path", "")),
		"exit_pos": _vec2_to_json(pos),
		"facing_dir": _vec2_to_json(dir),
		"building_id": str(last_building_exit.get("building_id", "")),
	}


func _deserialize_building_exit(raw: Variant) -> void:
	last_building_exit.clear()
	_pending_building_exit_restore = false
	if not (raw is Dictionary):
		return
	var d: Dictionary = raw as Dictionary
	var sp := str(d.get("scene_path", ""))
	if sp.is_empty():
		return
	var f_dir := _vec2_from_json(
		d.get("facing_dir", null),
		Vector2(float(d.get("facing_x", 0.0)), float(d.get("facing_y", 1.0)))
	)
	if f_dir.length_squared() <= 0.01:
		f_dir = Vector2.DOWN
	var e_pos := _vec2_from_json(
		d.get("exit_pos", null),
		Vector2(float(d.get("exit_x", 0.0)), float(d.get("exit_y", 0.0)))
	)
	last_building_exit = {
		"scene_path": sp,
		"exit_pos": e_pos,
		"facing_dir": f_dir.normalized(),
		"building_id": str(d.get("building_id", "")),
	}


func use_ev_berry(party_index: int, item_id: String, auto_save: bool = true) -> Dictionary:
	if party_index < 0 or party_index >= party.size():
		return { "ok": false, "reduced": 0, "stat": "" }
	var key := item_id.strip_edges().to_lower()
	if not EV_BERRIES.has(key) or int(bag.get(key, 0)) <= 0:
		return { "ok": false, "reduced": 0, "stat": "" }
	var stat_key := str((EV_BERRIES[key] as Dictionary)["stat"])
	var member: Dictionary = party[party_index]
	if bool(member.get("is_egg", false)):
		return { "ok": false, "reduced": 0, "stat": stat_key, "reason": "is_egg" }
	var evs: Dictionary = _ensure_member_evs(member)
	var current_ev: int = int(evs.get(stat_key, 0))
	if current_ev <= 0:
		return { "ok": false, "reduced": 0, "stat": stat_key }
	var to_remove: int = mini(EV_BERRY_REDUCTION, current_ev)
	evs[stat_key] = current_ev - to_remove
	bag[key] = maxi(0, int(bag.get(key, 0)) - 1)
	if int(bag[key]) == 0:
		bag.erase(key)
	_recalculate_member_stats(member)
	party_evs_changed.emit(party_index, evs.duplicate())
	party_changed.emit()
	if auto_save:
		save_game()
	return { "ok": true, "reduced": to_remove, "stat": stat_key }


func _ensure_transition_layer() -> void:
	if is_instance_valid(_transition_layer):
		return
	_transition_layer = CanvasLayer.new()
	_transition_layer.layer = 99
	_transition_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_transition_layer)

	_transition_fade = ColorRect.new()
	_transition_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_transition_fade.color = Color(0.0, 0.0, 0.0, 0.0)
	_transition_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transition_layer.add_child(_transition_fade)


func transition_to_scene(target_scene_path: String, spawn_id: String = "", fade_duration: float = 0.22) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	pending_warp_spawn_id = spawn_id

	if is_inside_tree():
		_ensure_transition_layer()
		_transition_fade.mouse_filter = Control.MOUSE_FILTER_STOP
		var fade_in := create_tween()
		fade_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		fade_in.tween_property(_transition_fade, "color:a", 1.0, maxf(0.05, fade_duration))
		await fade_in.finished

		if not target_scene_path.is_empty() and get_tree() != null:
			get_tree().paused = false
			get_tree().change_scene_to_file(target_scene_path)
			await get_tree().process_frame

		var fade_out := create_tween()
		fade_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		fade_out.tween_property(_transition_fade, "color:a", 0.0, maxf(0.05, fade_duration))
		await fade_out.finished
		_transition_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_is_transitioning = false
	warp_transition_finished.emit(target_scene_path, spawn_id)


func launch_battle(battle_context: Dictionary, player_node: Node = null, battle_scene_path: String = "res://scenes/arena_battle.tscn") -> void:
	var scene_path := ""
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		scene_path = get_tree().current_scene.scene_file_path
	var pos := Vector2.ZERO
	var facing := Vector2.DOWN
	if player_node is Node2D:
		pos = (player_node as Node2D).global_position
		if "facing_dir" in player_node:
			var f_val: Variant = player_node.get("facing_dir")
			if f_val is Vector2:
				facing = f_val
	elif player_node is Node3D:
		var p3 := (player_node as Node3D).global_position
		pos = Vector2(p3.x, p3.z)

	if not scene_path.is_empty():
		snapshot_overworld_return_state(scene_path, pos, facing)

	pending_battle_context = battle_context.duplicate(true)
	if not pending_battle_context.has("habitat_id"):
		pending_battle_context["habitat_id"] = current_habitat_id
	if not pending_battle_context.has("weather"):
		pending_battle_context["weather"] = current_overworld_weather

	await transition_to_scene(battle_scene_path, "")


func return_from_battle(outcome: String = "win", fallback_scene_path: String = "res://scenes/overworld/basalt_haven.tscn") -> void:
	pending_battle_context.clear()
	if outcome == "blackout" or is_party_wiped():
		return_overworld_state.clear()
		await trigger_white_out(fallback_scene_path)
		return

	var target_scene := str(return_overworld_state.get("scene_path", ""))
	if target_scene.is_empty():
		target_scene = fallback_scene_path
	await transition_to_scene(target_scene, "")


# --- Centralized Story Flags ---

func set_flag(key: String, value: Variant, auto_save: bool = false) -> void:
	var clean_key := key.strip_edges()
	if clean_key.is_empty():
		return
	var prev_act := get_current_story_act()
	story_flags[clean_key] = value
	flags[clean_key] = value
	story_flag_changed.emit(clean_key, value)

	# Automatically respawn knocked-out Legendaries upon Epoch Council victory
	if clean_key == StoryFlags.EPOCH_COUNCIL_CLEARED and bool(value):
		respawn_defeated_legendaries(false)

	var new_act := get_current_story_act()
	if new_act > prev_act or new_act > _last_emitted_story_act:
		_last_emitted_story_act = new_act
		story_act_advanced.emit(new_act)

	if auto_save:
		save_game()


func get_flag(key: String, default: Variant = false) -> Variant:
	var clean_key := key.strip_edges()
	if story_flags.has(clean_key):
		return story_flags[clean_key]
	if flags.has(clean_key):
		return flags[clean_key]
	return default


# --- Trainers & Pickups ---

func is_trainer_defeated(trainer_id: String) -> bool:
	var key := trainer_id.strip_edges().to_lower()
	return not key.is_empty() and bool(defeated_trainers.get(key, false))


func mark_trainer_defeated(trainer_id: String, auto_save: bool = true) -> void:
	var key := trainer_id.strip_edges().to_lower()
	if key.is_empty():
		return
	defeated_trainers[key] = true
	set_flag("trainer_" + key + "_defeated", true, false)
	trainer_defeated.emit(key)
	if auto_save:
		save_game()


func is_pickup_collected(pickup_id: String) -> bool:
	var key := pickup_id.strip_edges().to_lower()
	return not key.is_empty() and bool(collected_pickups.get(key, false))


func collect_pickup(pickup_id: String, item_id: String, quantity: int = 1, auto_save: bool = true) -> bool:
	var key := pickup_id.strip_edges().to_lower()
	var clean_item := item_id.strip_edges().to_lower()
	if key.is_empty() or clean_item.is_empty() or quantity <= 0:
		return false
	if is_pickup_collected(key):
		return false
	collected_pickups[key] = true
	bag[clean_item] = int(bag.get(clean_item, 0)) + quantity
	pickup_collected.emit(key, clean_item, quantity)
	if auto_save:
		save_game()
	return true


# --- Warden Taro & Eight Apex Trials ---

func _resolve_canonical_trial_id(trial_id: String) -> String:
	var key := trial_id.strip_edges().to_lower()
	for entry in APEX_TRIALS:
		if str(entry["trial_id"]) == key or str(entry.get("alias_id", "")) == key:
			return str(entry["trial_id"])
		var legacy_list: Variant = entry.get("legacy_aliases", [])
		if legacy_list is Array and (legacy_list as Array).has(key):
			return str(entry["trial_id"])
	return key


func get_trial_data(trial_id: String) -> Dictionary:
	var canon := _resolve_canonical_trial_id(trial_id)
	for entry in APEX_TRIALS:
		if str(entry["trial_id"]) == canon:
			return entry
	return {}


func is_trial_cleared(trial_id: String) -> bool:
	var canon := _resolve_canonical_trial_id(trial_id)
	return not canon.is_empty() and cleared_apex_trials.has(canon)


func is_apex_trial_cleared(trial_id: String) -> bool:
	return is_trial_cleared(trial_id)


func get_cleared_trials_count() -> int:
	return cleared_apex_trials.size()


func get_current_story_act() -> int:
	# Act 4 (Post-Game) once Project K-Pg is stopped
	if bool(get_flag(StoryFlags.PROJECT_KPG_STOPPED, false)):
		return 4
	# Act 3 (Cretaceous Storm) once Vespera's reveal is seen or Spire breached (or >= 6 trials)
	if (
		bool(get_flag(StoryFlags.ACT2_VESPERA_REVEAL_SEEN, false))
		or bool(get_flag(StoryFlags.ACT3_SPIRE_BREACHED, false))
		or cleared_apex_trials.size() >= 6
	):
		return 3
	# Act 2 (Jurassic Canopy) once Ignition Fossil is resolved (or >= 3 trials)
	if (
		bool(get_flag(StoryFlags.ACT1_IGNITION_FOSSIL_RESOLVED, false))
		or bool(get_flag(StoryFlags.ACT2_HUB_LOCKDOWN_CLEARED, false))
		or cleared_apex_trials.size() >= 3
	):
		return 2
	return 1


func get_legendary_state(fossil_id: String) -> String:
	var key := fossil_id.strip_edges().to_lower()
	return str(legendary_states.get(key, "unencountered"))


func set_legendary_state(fossil_id: String, new_state: String, auto_save: bool = true) -> bool:
	var key := fossil_id.strip_edges().to_lower()
	var st := new_state.strip_edges().to_lower()
	if key.is_empty() or not VALID_LEGENDARY_STATES.has(st):
		return false
	legendary_states[key] = st
	legendary_state_changed.emit(key, st)
	if auto_save:
		save_game()
	return true


func respawn_defeated_legendaries(auto_save: bool = true) -> Array[String]:
	var respawned: Array[String] = []
	for raw_key in legendary_states.keys():
		var k := str(raw_key)
		if str(legendary_states[k]) == "defeated":
			legendary_states[k] = "unencountered"
			respawned.append(k)
			legendary_state_changed.emit(k, "unencountered")
	if auto_save and not respawned.is_empty():
		save_game()
	return respawned


func resolve_battle_exit(outcome: String, battle_context: Dictionary, auto_save: bool = true) -> void:
	var clean_outcome := outcome.strip_edges().to_lower()
	var did_win := clean_outcome in ["win", "victory", "catch", "caught"]
	var simulated := is_simulated_battle(battle_context)

	# 0. Simulated Endgame Bouts (Battle Tower / Battle Dojo): zero story side-effects & non-lethal
	if simulated:
		if bool(battle_context.get("is_dojo_rematch", false)) and did_win:
			var opp_id := str(battle_context.get("dojo_opponent_id", "")).strip_edges().to_lower()
			if not opp_id.is_empty():
				mark_dojo_opponent_defeated(opp_id, false)
		_extinction_pending_fallen.clear()
		if auto_save and did_win and TrainerSettings.auto_save_enabled:
			save_game()
		return

	# 1. Extinction Mode Permadeath Hook (non-simulated battles only)
	var archived_fallen: Array[Dictionary] = commit_extinction_permadeath_on_exit(battle_context, false)

	# 2. Apex Trial / Epoch Council / Champion Vex handoff
	if not active_trial_id.is_empty():
		var tid := active_trial_id
		if did_win:
			if tid.begins_with("council_"):
				var cid := tid.trim_prefix("council_").strip_edges().to_lower()
				mark_councilor_cleared(cid)
			pending_completed_trial_id = tid
		elif clean_outcome in ["blackout", "loss", "defeat"]:
			if tid.begins_with("council_") or tid == "champion_vex":
				reset_citadel_run()
		active_trial_id = ""
	elif clean_outcome == "blackout" and citadel_run_active:
		reset_citadel_run()

	# 3. Syndicate story event / boss battle flag completion & Tri-Core Stabilizer Shards
	if did_win and not bool(battle_context.get("no_story_side_effects", false)):
		var ev_flag := str(battle_context.get("event_flag_to_set", "")).strip_edges()
		if not ev_flag.is_empty():
			set_flag(ev_flag, true, false)
		if str(battle_context.get("boss_id", "")).strip_edges().to_lower() == "director_vespera":
			set_flag(StoryFlags.ACT3_CHIMERA_DEFEATED, true, false)
		if bool(battle_context.get("awards_tricore_shard", false)):
			var shard_src := str(battle_context.get("tricore_shard_source", "tricore_boss")).strip_edges().to_lower()
			award_tricore_stabilizer_shard(shard_src, false)

	# 4. Legendary Fossil & Endgame Sanctuary encounter outcome ("caught"/"captured", "calmed", or "defeated")
	var fossil_id := str(battle_context.get("fossil_id", "")).strip_edges().to_lower()
	if not fossil_id.is_empty() and did_win:
		var prev_fossil_state := get_legendary_state(fossil_id)
		var leg_state := "caught" if clean_outcome in ["catch", "caught"] else str(battle_context.get("win_legendary_state", "defeated"))
		if not VALID_LEGENDARY_STATES.has(leg_state):
			leg_state = "defeated"
		if prev_fossil_state in ["caught", "captured"] and leg_state == "defeated":
			leg_state = prev_fossil_state
		set_legendary_state(fossil_id, leg_state, false)
		var comp_flag := str(battle_context.get("completion_flag", "")).strip_edges()
		if not comp_flag.is_empty():
			set_flag(comp_flag, true, false)

	var sanctuary_id := str(battle_context.get("sanctuary_id", "")).strip_edges().to_lower()
	if not sanctuary_id.is_empty() and bool(battle_context.get("is_legendary_encounter", false)) and did_win:
		var prev_sanct_state := get_legendary_state(sanctuary_id)
		var sanct_state := "captured" if clean_outcome in ["catch", "caught"] else "defeated"
		if prev_sanct_state in ["caught", "captured"] and sanct_state == "defeated":
			sanct_state = prev_sanct_state
		set_legendary_state(sanctuary_id, sanct_state, false)
		# Clearing any Legendary Sanctuary boss awards a Tri-Core Stabilizer Shard!
		award_tricore_stabilizer_shard("sanctuary:" + sanctuary_id, false)
		if sanct_state == "captured":
			var leg_sp := str(battle_context.get("legendary_species_id", "")).strip_edges().to_lower()
			if not leg_sp.is_empty():
				mark_species_caught(leg_sp, bool(battle_context.get("is_shiny", false)), false)

	# 5. Hidden Grotto ("Amber Hollows") encounter completion (caught or defeated clears grotto)
	if bool(battle_context.get("is_hidden_grotto_encounter", false)) and did_win:
		var gid := str(battle_context.get("grotto_id", "")).strip_edges().to_lower()
		if not gid.is_empty():
			clear_grotto(gid, false)

	if auto_save and TrainerSettings.auto_save_enabled and (did_win or not archived_fallen.is_empty()):
		save_game()


# ==============================================================================
# P. Endgame Meta-Systems (Battle Points, Tower Backup, Dojo & Extinction Rules)
# ==============================================================================

func add_battle_points(amount: int, auto_save: bool = false) -> int:
	var delta_bp: int = maxi(0, amount)
	if delta_bp <= 0:
		return battle_points
	battle_points += delta_bp
	battle_points_changed.emit(battle_points)
	if auto_save:
		save_game()
	return battle_points


func spend_battle_points(amount: int, auto_save: bool = false) -> bool:
	var cost: int = maxi(0, amount)
	if cost <= 0 or battle_points < cost:
		return false
	battle_points -= cost
	battle_points_changed.emit(battle_points)
	if auto_save:
		save_game()
	return true


# --- The Amber Arcade (Token Case & Amber Flip Level) ---

func add_tokens(amount: int, auto_save: bool = false) -> int:
	var delta_t: int = maxi(0, amount)
	if delta_t <= 0:
		return game_tokens
	var prev: int = game_tokens
	game_tokens = clampi(game_tokens + delta_t, 0, MAX_GAME_TOKENS)
	if game_tokens != prev:
		tokens_changed.emit(game_tokens)
	if auto_save:
		save_game()
	return game_tokens


func spend_tokens(amount: int, auto_save: bool = false) -> bool:
	var cost: int = maxi(0, amount)
	if cost <= 0 or game_tokens < cost:
		return false
	game_tokens = clampi(game_tokens - cost, 0, MAX_GAME_TOKENS)
	tokens_changed.emit(game_tokens)
	if auto_save:
		save_game()
	return true


func set_amber_flip_level(level: int, auto_save: bool = false) -> int:
	var clamped: int = clampi(level, MIN_AMBER_FLIP_LEVEL, MAX_AMBER_FLIP_LEVEL)
	if amber_flip_level != clamped:
		amber_flip_level = clamped
		amber_flip_level_changed.emit(amber_flip_level)
		if amber_flip_level >= MAX_AMBER_FLIP_LEVEL:
			EpochMedalManager.evaluate_all_medals(true)
	if auto_save:
		save_game()
	return amber_flip_level


func buy_arcade_tokens(token_amount: int, credit_cost: int, auto_save: bool = true) -> Dictionary:
	var t_amt: int = maxi(0, token_amount)
	var cost: int = maxi(0, credit_cost)
	if t_amt <= 0 or cost <= 0:
		return { "ok": false, "reason": "invalid_offer" }
	if game_tokens >= MAX_GAME_TOKENS:
		return { "ok": false, "reason": "token_case_full" }
	if game_tokens + t_amt > MAX_GAME_TOKENS:
		return { "ok": false, "reason": "would_exceed_cap" }
	if wallet < cost:
		return { "ok": false, "reason": "insufficient_credits" }
	wallet = maxi(0, wallet - cost)
	wallet_changed.emit(wallet)
	add_tokens(t_amt, false)
	if auto_save:
		save_game()
	return {
		"ok": true,
		"tokens_added": t_amt,
		"credits_spent": cost,
		"new_tokens": game_tokens,
		"new_credits": wallet,
	}


func snapshot_tower_party_backup() -> void:
	tower_party_backup = _serialize_creature_array(party)


func restore_tower_party_backup() -> bool:
	if tower_party_backup.is_empty():
		is_tower_run_active = false
		return false
	party.clear()
	for entry in tower_party_backup:
		party.append(_normalize_creature_dict(entry))
	tower_party_backup.clear()
	is_tower_run_active = false
	party_changed.emit()
	return true


func mark_dojo_opponent_defeated(opponent_id: String, auto_save: bool = false) -> bool:
	var key := opponent_id.strip_edges().to_lower()
	if key.is_empty():
		return false
	var added := false
	if not dojo_defeated_ids.has(key):
		dojo_defeated_ids.append(key)
		added = true
	if auto_save:
		save_game()
	return added


func is_simulated_battle(battle_context: Dictionary) -> bool:
	if is_tower_run_active or is_expedition_run_active:
		return true
	return (
		bool(battle_context.get("is_simulated_bout", false))
		or bool(battle_context.get("is_battle_tower", false))
		or bool(battle_context.get("is_dojo_rematch", false))
		or bool(battle_context.get("is_dojo_training", false))
		or bool(battle_context.get("is_expedition_battle", false))
	)


# --- Deep-Core Expeditions (Solo Roguelite Raid Persistence & Party Isolation) ---

func snapshot_expedition_party_backup() -> void:
	if is_expedition_run_active and not expedition_party_backup.is_empty():
		return # Already isolated; never overwrite real backup with rental squad
	expedition_party_backup = _serialize_creature_array(party)
	is_expedition_run_active = true


func restore_expedition_party_backup() -> bool:
	if expedition_party_backup.is_empty():
		is_expedition_run_active = false
		return false
	party.clear()
	for entry in expedition_party_backup:
		party.append(_normalize_creature_dict(entry))
	expedition_party_backup.clear()
	is_expedition_run_active = false
	party_changed.emit()
	return true


func save_expedition_route(legendary_id: String, auto_save: bool = true) -> bool:
	var key := legendary_id.strip_edges().to_lower()
	if key.is_empty():
		return false
	if saved_expedition_routes.has(key):
		return true
	if saved_expedition_routes.size() >= MAX_SAVED_EXPEDITION_ROUTES:
		return false
	saved_expedition_routes.append(key)
	expedition_routes_changed.emit(saved_expedition_routes.duplicate())
	if auto_save:
		save_game()
	return true


func replace_expedition_route(slot_index: int, legendary_id: String, auto_save: bool = true) -> bool:
	var key := legendary_id.strip_edges().to_lower()
	if key.is_empty() or slot_index < 0 or slot_index >= MAX_SAVED_EXPEDITION_ROUTES:
		return false
	if saved_expedition_routes.has(key):
		return true
	if slot_index < saved_expedition_routes.size():
		saved_expedition_routes[slot_index] = key
	else:
		saved_expedition_routes.append(key)
	expedition_routes_changed.emit(saved_expedition_routes.duplicate())
	if auto_save:
		save_game()
	return true


func remove_expedition_route(legendary_id: String, auto_save: bool = true) -> bool:
	var key := legendary_id.strip_edges().to_lower()
	var idx := saved_expedition_routes.find(key)
	if idx < 0:
		return false
	saved_expedition_routes.remove_at(idx)
	expedition_routes_changed.emit(saved_expedition_routes.duplicate())
	if auto_save:
		save_game()
	return true


func has_captured_expedition_legendary(species_id: String) -> bool:
	var key := species_id.strip_edges().to_lower()
	return not key.is_empty() and captured_expedition_legendaries.has(key)


func mark_expedition_legendary_captured(species_id: String, auto_save: bool = true) -> bool:
	var key := species_id.strip_edges().to_lower()
	if key.is_empty() or captured_expedition_legendaries.has(key):
		return false
	captured_expedition_legendaries.append(key)
	expedition_legendary_captured.emit(key)
	if auto_save:
		save_game()
	return true


func add_expedition_ore(amount: int, auto_save: bool = false) -> int:
	var delta_o: int = maxi(0, amount)
	if delta_o <= 0:
		return expedition_ore
	expedition_ore += delta_o
	expedition_ore_changed.emit(expedition_ore)
	if auto_save:
		save_game()
	return expedition_ore


func spend_expedition_ore(amount: int, auto_save: bool = false) -> bool:
	var cost: int = maxi(0, amount)
	if cost <= 0 or expedition_ore < cost:
		return false
	expedition_ore -= cost
	expedition_ore_changed.emit(expedition_ore)
	if auto_save:
		save_game()
	return true


func roll_expedition_shiny() -> bool:
	var odds: int = EXPEDITION_SHINY_ODDS_CHARM if has_shiny_charm() else EXPEDITION_SHINY_ODDS_BASE
	return (randi() % maxi(1, odds)) == 0


func has_extinction_zone_encounter_used(zone_id: String = "") -> bool:
	var clean_zone := zone_id.strip_edges().to_lower()
	if clean_zone.is_empty():
		clean_zone = current_zone_id
	return bool(extinction_zone_catches.get(clean_zone, false))


func register_extinction_wild_encounter(zone_id: String = "", auto_save: bool = false) -> bool:
	var clean_zone := zone_id.strip_edges().to_lower()
	if clean_zone.is_empty():
		clean_zone = current_zone_id
	if not is_extinction_mode:
		return true
	if bool(extinction_zone_catches.get(clean_zone, false)):
		return false
	extinction_zone_catches[clean_zone] = true
	extinction_zone_used.emit(clean_zone)
	if auto_save and TrainerSettings.auto_save_enabled:
		save_game()
	return true


func can_use_catch_orb_in_battle(battle_context: Dictionary) -> Dictionary:
	var mode := str(battle_context.get("mode", "wild")).strip_edges().to_lower()
	var is_legendary := bool(battle_context.get("is_legendary", false)) or bool(battle_context.get("is_legendary_encounter", false))
	if mode != "wild" and not is_legendary:
		return { "allowed": false, "reason": "trainer_battle", "notice": "" }
	if is_simulated_battle(battle_context):
		return { "allowed": false, "reason": "simulated_bout", "notice": "" }
	if not is_extinction_mode:
		return { "allowed": true, "reason": "", "notice": "" }

	if battle_context.has("extinction_catch_allowed"):
		var ok := bool(battle_context["extinction_catch_allowed"])
		return {
			"allowed": ok,
			"reason": "" if ok else "extinction_zone_used",
			"notice": "" if ok else "EXTINCTION RULE: ZONE ENCOUNTER USED",
		}

	var zone_key := str(battle_context.get("extinction_zone_id", battle_context.get("habitat_id", current_zone_id))).strip_edges().to_lower()
	if has_extinction_zone_encounter_used(zone_key):
		return {
			"allowed": false,
			"reason": "extinction_zone_used",
			"notice": "EXTINCTION RULE: ZONE ENCOUNTER USED",
		}
	return { "allowed": true, "reason": "", "notice": "" }


func record_extinction_fallen(party_index: int, fallen_zone: String = "", battle_context: Dictionary = {}) -> Dictionary:
	if not is_extinction_mode or is_simulated_battle(battle_context):
		return {}
	if party_index < 0 or party_index >= party.size():
		return {}
	for existing in _extinction_pending_fallen:
		if int(existing.get("party_index", -1)) == party_index:
			return existing

	var mon: Dictionary = party[party_index]
	var zone_key := fallen_zone.strip_edges().to_lower()
	if zone_key.is_empty():
		zone_key = str(battle_context.get("habitat_id", current_zone_id)).strip_edges().to_lower()
	if zone_key.is_empty():
		zone_key = "basalt_haven"

	var rec: Dictionary = {
		"party_index": party_index,
		"display_name": str(mon.get("display_name", str(mon.get("species_id", "???")).capitalize())),
		"species_id": str(mon.get("species_id", "kindlony")).strip_edges().to_lower(),
		"level": clampi(int(mon.get("level", 1)), 1, MAX_LEVEL),
		"fallen_zone": zone_key,
	}
	_extinction_pending_fallen.append(rec)
	return rec


func commit_extinction_permadeath_on_exit(battle_context: Dictionary = {}, auto_save: bool = false) -> Array[Dictionary]:
	var archived: Array[Dictionary] = []
	if not is_extinction_mode or is_simulated_battle(battle_context):
		_extinction_pending_fallen.clear()
		return archived

	var zone_fallback := str(battle_context.get("habitat_id", current_zone_id)).strip_edges().to_lower()
	if zone_fallback.is_empty():
		zone_fallback = "basalt_haven"

	# Collect every party member that reached 0 HP or was explicitly recorded as fallen
	var fallen_indices: Array[int] = []
	var record_by_idx: Dictionary = {}
	for rec in _extinction_pending_fallen:
		var idx: int = int(rec.get("party_index", -1))
		if idx >= 0 and idx < party.size() and not fallen_indices.has(idx):
			fallen_indices.append(idx)
			record_by_idx[idx] = {
				"display_name": str(rec.get("display_name", "???")),
				"species_id": str(rec.get("species_id", "kindlony")).strip_edges().to_lower(),
				"level": clampi(int(rec.get("level", 1)), 1, MAX_LEVEL),
				"fallen_zone": str(rec.get("fallen_zone", zone_fallback)).strip_edges().to_lower(),
			}

	for i in range(party.size()):
		if int(party[i].get("hp", 0)) <= 0 and not fallen_indices.has(i):
			var mon: Dictionary = party[i]
			fallen_indices.append(i)
			record_by_idx[i] = {
				"display_name": str(mon.get("display_name", str(mon.get("species_id", "???")).capitalize())),
				"species_id": str(mon.get("species_id", "kindlony")).strip_edges().to_lower(),
				"level": clampi(int(mon.get("level", 1)), 1, MAX_LEVEL),
				"fallen_zone": zone_fallback,
			}

	_extinction_pending_fallen.clear()
	if fallen_indices.is_empty():
		return archived

	# Remove from party in descending index order so remaining indices never shift
	fallen_indices.sort()
	fallen_indices.reverse()
	for idx in fallen_indices:
		var memorial_rec: Dictionary = record_by_idx[idx] as Dictionary
		extinction_memorial.append(memorial_rec)
		archived.append(memorial_rec)
		party.remove_at(idx)
		extinction_memorial_added.emit(memorial_rec.duplicate(true))

	party_changed.emit()
	if auto_save and TrainerSettings.auto_save_enabled:
		save_game()
	return archived


# ==============================================================================
# Q. Epoch Citadel Gauntlet & Hall of Epochs Post-Game Completion
# ==============================================================================

func start_citadel_run() -> void:
	if not citadel_run_active:
		citadel_run_active = true
		citadel_run_changed.emit(citadel_run_active, citadel_cleared_councilors.duplicate())


func is_councilor_cleared(councilor_id: String) -> bool:
	var key := councilor_id.strip_edges().to_lower()
	return not key.is_empty() and citadel_cleared_councilors.has(key)


func mark_councilor_cleared(councilor_id: String) -> bool:
	var key := councilor_id.strip_edges().to_lower()
	if not CITADEL_COUNCILOR_IDS.has(key):
		return false
	citadel_run_active = true
	var added := false
	if not citadel_cleared_councilors.has(key):
		citadel_cleared_councilors.append(key)
		added = true
	citadel_run_changed.emit(citadel_run_active, citadel_cleared_councilors.duplicate())
	return added


func all_councilors_cleared() -> bool:
	for cid in CITADEL_COUNCILOR_IDS:
		if not citadel_cleared_councilors.has(cid):
			return false
	return true


func reset_citadel_run() -> void:
	var had_progress := citadel_run_active or not citadel_cleared_councilors.is_empty()
	citadel_run_active = false
	citadel_cleared_councilors.clear()
	if had_progress:
		citadel_run_changed.emit(false, citadel_cleared_councilors.duplicate())


func complete_champion_run(auto_save: bool = true) -> Dictionary:
	var snapshot: Array[Dictionary] = _serialize_creature_array(party)
	var record: Dictionary = {
		"recorded_at_unix": int(Time.get_unix_time_from_system()),
		"playtime_seconds": playtime_seconds,
		"is_extinction_mode": is_extinction_mode,
		"party_snapshot": snapshot,
	}
	hall_of_epochs_records.append(record)

	var respawned := respawn_defeated_legendaries(false)

	is_prime_sovereign = true
	set_flag("champion_cleared", true, false)
	set_flag(StoryFlags.EPOCH_COUNCIL_CLEARED, true, false)
	set_flag("primordial_shelf_unlocked", true, false)
	set_flag("dojo_aurelius_unlocked", true, false)
	unlock_fusion_region(false)

	reset_citadel_run()
	EpochMedalManager.notify_event("champion_cleared", {
		"is_extinction_mode": is_extinction_mode,
		"party_snapshot": snapshot,
	})
	if auto_save:
		save_game()

	champion_run_completed.emit(record.duplicate(true))
	return {
		"ok": true,
		"record": record.duplicate(true),
		"level_cap": get_current_level_cap(),
		"is_prime_sovereign": is_prime_sovereign,
		"respawned_legendaries": respawned,
		"hall_entry_count": hall_of_epochs_records.size(),
	}


# ==============================================================================
# R. The Amber Preserve (Paleo-Tech Safari Zone Transient Session)
# ==============================================================================

func _reset_preserve_session_fields() -> void:
	preserve_active = false
	preserve_orbs_left = 0
	preserve_time_left = 0.0
	preserve_caught_summary.clear()
	preserve_fossils_summary.clear()
	preserve_pending_debrief.clear()
	_preserve_capture_in_progress = false
	_preserve_out_of_orbs_pending = false


func set_preserve_biome(era_name: String, weather_name: String = "") -> void:
	var clean_era := era_name.strip_edges().capitalize()
	if PRESERVE_ERAS.has(clean_era):
		preserve_active_era = clean_era
	if not weather_name.strip_edges().is_empty():
		var clean_w := weather_name.strip_edges().to_lower()
		if PRESERVE_WEATHERS.has(clean_w):
			preserve_active_weather = clean_w


func get_preserve_weather_enum() -> int:
	match preserve_active_weather.strip_edges().to_lower():
		"sun":
			return Weather.SUN
		"rain":
			return Weather.RAIN
		"sandstorm":
			return Weather.SANDSTORM
		_:
			return Weather.NONE


func start_preserve_expedition(entry_fee: int = 500, orb_count: int = 20, duration_sec: float = 300.0) -> bool:
	var fee: int = maxi(0, entry_fee)
	if wallet < fee:
		return false
	if fee > 0:
		wallet -= fee
		wallet_changed.emit(wallet)

	preserve_active = true
	preserve_orbs_left = maxi(1, orb_count)
	preserve_time_left = maxf(10.0, duration_sec)
	preserve_caught_summary.clear()
	preserve_fossils_summary.clear()
	preserve_pending_debrief.clear()
	_preserve_capture_in_progress = false
	_preserve_out_of_orbs_pending = false

	preserve_state_updated.emit(preserve_orbs_left, preserve_time_left)
	return true


func set_preserve_capture_in_progress(in_progress: bool) -> void:
	_preserve_capture_in_progress = in_progress
	if not in_progress and _preserve_out_of_orbs_pending and preserve_active and preserve_orbs_left <= 0:
		_preserve_out_of_orbs_pending = false
		end_preserve_expedition("out_of_orbs")


func consume_preserve_orb() -> int:
	if not preserve_active:
		return 0
	preserve_orbs_left = maxi(0, preserve_orbs_left - 1)
	preserve_state_updated.emit(preserve_orbs_left, preserve_time_left)
	if preserve_orbs_left <= 0:
		if _preserve_capture_in_progress:
			_preserve_out_of_orbs_pending = true
		else:
			end_preserve_expedition("out_of_orbs")
	return preserve_orbs_left


func tick_preserve_timer(delta: float) -> float:
	if not preserve_active or _preserve_capture_in_progress:
		return preserve_time_left
	preserve_time_left = maxf(0.0, preserve_time_left - maxf(0.0, delta))
	preserve_state_updated.emit(preserve_orbs_left, preserve_time_left)
	if preserve_time_left <= 0.0:
		end_preserve_expedition("time_expired")
	return preserve_time_left


func record_preserve_catch(creature: Dictionary, destination: String) -> void:
	if not preserve_active:
		return
	preserve_caught_summary.append({
		"species_id": str(creature.get("species_id", "kindlony")).strip_edges().to_lower(),
		"display_name": str(creature.get("display_name", "Kindlony")),
		"level": clampi(int(creature.get("level", 1)), 1, MAX_LEVEL),
		"is_shiny": bool(creature.get("is_shiny", false)),
		"destination": destination,
	})
	if preserve_caught_summary.size() > best_preserve_catch_run:
		best_preserve_catch_run = preserve_caught_summary.size()


func record_preserve_fossil(fossil_item_id: String) -> void:
	var key := fossil_item_id.strip_edges().to_lower()
	if preserve_active and not key.is_empty():
		preserve_fossils_summary.append(key)


func roll_preserve_encounter(force_shiny: bool = false) -> Dictionary:
	var cap: int = get_current_level_cap()
	var min_lv: int = clampi(maxi(8, cap - 10), 5, MAX_LEVEL - 4)
	var max_lv: int = clampi(maxi(min_lv + 2, cap - 2), min_lv, MAX_LEVEL)

	var pool: Array[Dictionary] = []
	match preserve_active_era:
		"Jurassic":
			pool = [
				{ "species_id": "cycylo",  "weight": 35, "rarity": 0.35 },
				{ "species_id": "verdalo", "weight": 35, "rarity": 0.65 },
				{ "species_id": "finnyx",  "weight": 30, "rarity": 0.40 },
			]
		"Cretaceous":
			pool = [
				{ "species_id": "finnyx",  "weight": 30, "rarity": 0.38 },
				{ "species_id": "tidalyx", "weight": 40, "rarity": 0.68 },
				{ "species_id": "pyrodon", "weight": 30, "rarity": 0.65 },
			]
		_: # Triassic
			pool = [
				{ "species_id": "kindlony", "weight": 38, "rarity": 0.35 },
				{ "species_id": "pyrodon",  "weight": 36, "rarity": 0.65 },
				{ "species_id": "cycylo",   "weight": 26, "rarity": 0.38 },
			]

	# Weather Override boosts rare evolved encounters
	var weather_boost := preserve_active_weather.strip_edges().to_lower()
	if weather_boost == "sun":
		pool.append({ "species_id": "pyrodon", "weight": 28, "rarity": 0.70 })
	elif weather_boost == "rain":
		pool.append({ "species_id": "tidalyx", "weight": 28, "rarity": 0.70 })
	elif weather_boost == "sandstorm":
		pool.append({ "species_id": "verdalo", "weight": 28, "rarity": 0.70 })

	var total_w: int = 0
	for item in pool:
		total_w += int(item["weight"])
	var roll: int = randi() % maxi(1, total_w)
	var accum: int = 0
	var chosen: Dictionary = pool[0]
	for item in pool:
		accum += int(item["weight"])
		if roll < accum:
			chosen = item
			break

	var sp_id: String = str(chosen["species_id"])
	var lv: int = randi_range(min_lv, max_lv)
	# 1.5x boosted shiny odds inside The Amber Preserve (stacks with Shiny Charm in prepare_wild_encounter)
	var preserve_odds: int = maxi(1, int(round(float(BASE_SHINY_ODDS) / PRESERVE_SHINY_MULT)))
	var encounter: Dictionary = prepare_wild_encounter(sp_id, lv, preserve_odds, force_shiny)
	encounter["origin_zone"] = "amber_preserve_" + preserve_active_era.to_lower()
	encounter["rarity"] = float(chosen.get("rarity", 0.45))
	encounter["preserve_era"] = preserve_active_era
	encounter["preserve_weather"] = preserve_active_weather
	return encounter


func end_preserve_expedition(reason: String = "manual_recall", auto_save: bool = true) -> Dictionary:
	var debrief: Dictionary = {
		"reason": reason.strip_edges().to_lower(),
		"era": preserve_active_era,
		"weather": preserve_active_weather,
		"caught": preserve_caught_summary.duplicate(true),
		"fossils": preserve_fossils_summary.duplicate(),
		"orbs_left": preserve_orbs_left,
		"time_left": preserve_time_left,
	}
	preserve_pending_debrief = debrief.duplicate(true)

	preserve_active = false
	preserve_orbs_left = 0
	preserve_time_left = 0.0
	_preserve_capture_in_progress = false
	_preserve_out_of_orbs_pending = false

	preserve_expedition_ended.emit(str(debrief["reason"]))
	if auto_save:
		save_game()
	return debrief


func consume_preserve_debrief() -> Dictionary:
	if preserve_pending_debrief.is_empty():
		return {}
	var snap := preserve_pending_debrief.duplicate(true)
	preserve_pending_debrief.clear()
	return snap


# ==============================================================================
# S. Hidden Grotto & Special Area System ("Amber Hollows")
# ==============================================================================

func get_species_hidden_ability(species_id: String) -> String:
	var key := species_id.strip_edges().to_lower()
	if SPECIES_HIDDEN_ABILITIES.has(key):
		return str(SPECIES_HIDDEN_ABILITIES[key])
	if ported_species_db.has(key):
		var ha := str((ported_species_db[key] as Dictionary).get("hidden_ability", "")).strip_edges().to_lower()
		if not ha.is_empty():
			return ha
	return "infiltrator"


func get_grotto_table(grotto_id: String) -> Dictionary:
	var key := grotto_id.strip_edges().to_lower()
	if HIDDEN_GROTTO_TABLES.has(key):
		return HIDDEN_GROTTO_TABLES[key] as Dictionary
	return HIDDEN_GROTTO_TABLES["grotto_triassic_ridge"] as Dictionary


func get_grotto_state(grotto_id: String) -> Dictionary:
	var key := grotto_id.strip_edges().to_lower()
	if key.is_empty() or not grotto_states.has(key):
		return {}
	return (grotto_states[key] as Dictionary).duplicate(true)


func is_grotto_occupied(grotto_id: String) -> bool:
	var key := grotto_id.strip_edges().to_lower()
	if key.is_empty():
		return false
	# Undiscovered grottos guarantee a rare creature on first visit
	if not grotto_states.has(key):
		return true
	var entry: Dictionary = grotto_states[key] as Dictionary
	return str(entry.get("status", "empty")) != "empty"


func get_grotto_regen_chance() -> float:
	if is_prime_sovereign or get_current_story_act() >= 4:
		return GROTTO_POSTGAME_REGEN_CHANCE
	return GROTTO_REGEN_CHANCE


func _pick_weighted_dict(entries: Array) -> Dictionary:
	if entries.is_empty():
		return {}
	var total_w: int = 0
	for raw in entries:
		if raw is Dictionary:
			total_w += maxi(1, int((raw as Dictionary).get("weight", 1)))
	var roll: int = randi() % maxi(1, total_w)
	var accum: int = 0
	for raw in entries:
		if raw is Dictionary:
			var d: Dictionary = raw as Dictionary
			accum += maxi(1, int(d.get("weight", 1)))
			if roll < accum:
				return d
	return (entries[0] as Dictionary) if (entries[0] is Dictionary) else {}


func _roll_grotto_shiny(force_shiny: bool = false) -> bool:
	if force_shiny:
		return true
	var base_odds: int = maxi(1, int(round(float(BASE_SHINY_ODDS) / GROTTO_SHINY_MULT)))
	if has_shiny_charm():
		base_odds = maxi(1, int(round(float(base_odds) / 3.0)))
	return (randi() % base_odds) == 0


func regenerate_grotto(
	grotto_id: String,
	forced_category: String = "",
	force_shiny: bool = false,
	auto_save: bool = false
) -> Dictionary:
	var key := grotto_id.strip_edges().to_lower()
	if key.is_empty():
		return {}
	var table: Dictionary = get_grotto_table(key)
	var cat := forced_category.strip_edges().to_lower()
	if not (cat in ["creature", "visible_item", "hidden_item"]):
		# 40% Rare Creature, 35% Visible Item/Fossil, 25% Hidden Item
		var r := randf()
		if r < 0.40:
			cat = "creature"
		elif r < 0.75:
			cat = "visible_item"
		else:
			cat = "hidden_item"

	var state: Dictionary = {
		"status": "empty",
		"payload_id": "",
		"bonus_move": "",
		"hidden_ability": "",
		"level": 15,
		"is_shiny": false,
		"discovered": true,
	}

	if cat == "creature":
		var pool: Array = table.get("rare_creatures", []) as Array
		var chosen := _pick_weighted_dict(pool)
		var sp_id := str(chosen.get("species_id", "kindlony")).strip_edges().to_lower()
		var lv_range: Vector2i = table.get("level_range", Vector2i(14, 22)) as Vector2i
		var rolled_lv := clampi(randi_range(mini(lv_range.x, lv_range.y), maxi(lv_range.x, lv_range.y)), 1, MAX_LEVEL)
		var ha := str(chosen.get("hidden_ability", "")).strip_edges().to_lower()
		if ha.is_empty():
			ha = get_species_hidden_ability(sp_id)
		state = {
			"status": "creature",
			"payload_id": sp_id,
			"bonus_move": str(chosen.get("bonus_egg_or_tutor_move", "")).strip_edges().to_lower(),
			"hidden_ability": ha,
			"level": rolled_lv,
			"is_shiny": _roll_grotto_shiny(force_shiny),
			"discovered": true,
		}
	elif cat == "visible_item":
		var v_pool: Array = table.get("visible_items", []) as Array
		var chosen := _pick_weighted_dict(v_pool)
		state = {
			"status": "visible_item",
			"payload_id": str(chosen.get("item_id", "primal_fang")).strip_edges().to_lower(),
			"bonus_move": "",
			"hidden_ability": "",
			"level": 0,
			"is_shiny": false,
			"discovered": true,
		}
	else:
		var h_pool: Array = table.get("hidden_items", []) as Array
		var chosen := _pick_weighted_dict(h_pool)
		state = {
			"status": "hidden_item",
			"payload_id": str(chosen.get("item_id", "amber_heart")).strip_edges().to_lower(),
			"bonus_move": "",
			"hidden_ability": "",
			"level": 0,
			"is_shiny": false,
			"discovered": true,
		}

	grotto_states[key] = state
	grotto_regenerated.emit(key, state.duplicate(true))
	if auto_save:
		save_game()
	return state.duplicate(true)


func ensure_grotto_initialized(grotto_id: String, auto_save: bool = false) -> Dictionary:
	var key := grotto_id.strip_edges().to_lower()
	if key.is_empty():
		key = "grotto_triassic_ridge"
	if grotto_states.has(key):
		return (grotto_states[key] as Dictionary).duplicate(true)
	# First discovery guarantees a Rare Creature with its Hidden Ability waiting in the clearing
	return regenerate_grotto(key, "creature", false, auto_save)


func clear_grotto(grotto_id: String, auto_save: bool = true) -> void:
	var key := grotto_id.strip_edges().to_lower()
	if key.is_empty():
		return
	grotto_states[key] = {
		"status": "empty",
		"payload_id": "",
		"bonus_move": "",
		"hidden_ability": "",
		"level": 0,
		"is_shiny": false,
		"discovered": true,
	}
	grotto_cleared.emit(key)
	if auto_save:
		save_game()


func on_player_step(step_count: int = 1, regen_chance_override: float = -1.0) -> Array[String]:
	var steps := maxi(1, step_count)
	NurseryManager.on_overworld_step(steps)
	grotto_step_counter += steps
	var regenerated_ids: Array[String] = []
	if grotto_step_counter < GROTTO_REGEN_STEPS:
		return regenerated_ids

	var chance := regen_chance_override if regen_chance_override >= 0.0 else get_grotto_regen_chance()
	while grotto_step_counter >= GROTTO_REGEN_STEPS:
		grotto_step_counter -= GROTTO_REGEN_STEPS
		# Roll every discovered empty grotto; never overwrite an already-occupied grotto
		for raw_gid in grotto_states.keys():
			var gid := str(raw_gid).strip_edges().to_lower()
			var entry: Dictionary = grotto_states[raw_gid] as Dictionary
			if str(entry.get("status", "empty")) != "empty":
				continue
			if randf() <= chance:
				regenerate_grotto(gid, "", false, false)
				if not regenerated_ids.has(gid):
					regenerated_ids.append(gid)
	return regenerated_ids


func _roll_grotto_high_ivs() -> Dictionary:
	var ivs: Dictionary = {}
	for k in EV_STAT_KEYS:
		ivs[k] = randi_range(GROTTO_IV_FLOOR, 31)
	var keys_copy: Array[String] = EV_STAT_KEYS.duplicate()
	keys_copy.shuffle()
	for i in range(mini(3, keys_copy.size())):
		ivs[keys_copy[i]] = randi_range(28, 31)
	return ivs


func build_grotto_creature_encounter(grotto_id: String) -> Dictionary:
	var key := grotto_id.strip_edges().to_lower()
	var state := ensure_grotto_initialized(key, false)
	var table := get_grotto_table(key)
	var sp_id := str(state.get("payload_id", "kindlony")).strip_edges().to_lower()
	if sp_id.is_empty():
		sp_id = "kindlony"
	var lv := clampi(int(state.get("level", 18)), 1, MAX_LEVEL)
	var hidden_ab := str(state.get("hidden_ability", "")).strip_edges().to_lower()
	if hidden_ab.is_empty():
		hidden_ab = get_species_hidden_ability(sp_id)
	var bonus_mv := str(state.get("bonus_move", "")).strip_edges().to_lower()
	var shiny_flag := bool(state.get("is_shiny", false))

	var encounter: Dictionary = create_creature(sp_id, lv)
	encounter["ivs"] = _roll_grotto_high_ivs()
	_recalculate_member_stats(encounter)
	encounter["hp"] = int(encounter.get("max_hp", 20))
	encounter["is_shiny"] = shiny_flag
	encounter["ability"] = hidden_ab
	encounter["origin_zone"] = key
	var moves: Array = get_default_moves_for_level(sp_id, lv)
	if not bonus_mv.is_empty() and MoveDatabase.has_move(bonus_mv) and not moves.has(bonus_mv):
		if moves.size() < MAX_MOVES:
			moves.append(bonus_mv)
		else:
			moves[moves.size() - 1] = bonus_mv
	encounter["moves"] = moves
	mark_species_seen(sp_id, shiny_flag, false)

	return {
		"mode": "wild",
		"is_hidden_grotto_encounter": true,
		"grotto_id": key,
		"guaranteed_hidden_ability": true,
		"hidden_ability_id": hidden_ab,
		"bonus_move_id": bonus_mv,
		"encounter": encounter,
		"habitat_id": str(table.get("habitat_id", current_habitat_id)),
		"weather": current_overworld_weather,
		"extinction_zone_id": key,
	}


func _serialize_grotto_states() -> Dictionary:
	var out: Dictionary = {}
	for raw_k in grotto_states.keys():
		var k := str(raw_k).strip_edges().to_lower()
		var raw_v: Variant = grotto_states[raw_k]
		if k.is_empty() or not (raw_v is Dictionary):
			continue
		var d: Dictionary = raw_v as Dictionary
		var st := str(d.get("status", "empty")).strip_edges().to_lower()
		if not VALID_GROTTO_STATUSES.has(st):
			st = "empty"
		out[k] = {
			"status": st,
			"payload_id": str(d.get("payload_id", "")).strip_edges().to_lower(),
			"bonus_move": str(d.get("bonus_move", "")).strip_edges().to_lower(),
			"hidden_ability": str(d.get("hidden_ability", "")).strip_edges().to_lower(),
			"level": clampi(int(d.get("level", 0)), 0, MAX_LEVEL),
			"is_shiny": bool(d.get("is_shiny", false)),
			"discovered": bool(d.get("discovered", true)),
		}
	return out


func _deserialize_grotto_states(raw: Variant) -> void:
	grotto_states.clear()
	if not (raw is Dictionary):
		return
	for raw_k in (raw as Dictionary).keys():
		var k := str(raw_k).strip_edges().to_lower()
		var raw_v: Variant = (raw as Dictionary)[raw_k]
		if k.is_empty() or not (raw_v is Dictionary):
			continue
		var d: Dictionary = raw_v as Dictionary
		var st := str(d.get("status", "empty")).strip_edges().to_lower()
		if not VALID_GROTTO_STATUSES.has(st):
			st = "empty"
		grotto_states[k] = {
			"status": st,
			"payload_id": str(d.get("payload_id", "")).strip_edges().to_lower(),
			"bonus_move": str(d.get("bonus_move", "")).strip_edges().to_lower(),
			"hidden_ability": str(d.get("hidden_ability", "")).strip_edges().to_lower(),
			"level": clampi(int(d.get("level", 0)), 0, MAX_LEVEL),
			"is_shiny": bool(d.get("is_shiny", false)),
			"discovered": bool(d.get("discovered", true)),
		}


# ==============================================================================
# T. Paleo-Tech Field Traversal Gear (Modern HM Replacement)
# ==============================================================================

func get_field_gear_data(gear_id: String) -> Dictionary:
	var key := gear_id.strip_edges().to_lower()
	if FIELD_GEAR_CATALOG.has(key):
		return (FIELD_GEAR_CATALOG[key] as Dictionary).duplicate(true)
	return {}


func has_field_gear(gear_id: String) -> bool:
	var key := gear_id.strip_edges().to_lower()
	return not key.is_empty() and unlocked_field_gear.has(key)


func unlock_field_gear(gear_id: String, auto_save: bool = true) -> bool:
	var key := gear_id.strip_edges().to_lower()
	if not FIELD_GEAR_CATALOG.has(key):
		return false
	if unlocked_field_gear.has(key):
		return false
	unlocked_field_gear.append(key)
	var meta: Dictionary = FIELD_GEAR_CATALOG[key] as Dictionary
	var disp_name: String = str(meta.get("display_name", key.replace("_", " ").capitalize()))
	set_flag("gear_" + key + "_unlocked", true, false)
	field_gear_unlocked.emit(key, disp_name)
	if auto_save:
		save_game()
	return true


func get_gear_unlocked_by_trial(trial_id: String) -> String:
	var canon := _resolve_canonical_trial_id(trial_id)
	for raw_gid in FIELD_GEAR_CATALOG.keys():
		var gid := str(raw_gid)
		var meta: Dictionary = FIELD_GEAR_CATALOG[gid] as Dictionary
		if str(meta.get("unlock_trial_id", "")) == canon:
			return gid
	return ""


# ==============================================================================
# U. Overworld Blackout & Emergency Conduit Recall Flow
# ==============================================================================

func is_blackout_in_progress() -> bool:
	return _blackout_in_progress or _is_whiting_out


func get_active_blackout_overlay() -> BlackoutRecallOverlay:
	return _active_blackout_overlay if is_instance_valid(_active_blackout_overlay) else null


func get_default_heal_scene_path() -> String:
	if not last_heal_scene_path.strip_edges().is_empty():
		return last_heal_scene_path
	return "res://overworld/valencius_lab_interior.tscn"


func calculate_blackout_fee() -> int:
	var highest_lv: int = 0
	for mon in party:
		if mon is Dictionary:
			highest_lv = maxi(highest_lv, int((mon as Dictionary).get("level", 1)))
	for fallen in _extinction_pending_fallen:
		if fallen is Dictionary:
			highest_lv = maxi(highest_lv, int((fallen as Dictionary).get("level", 1)))
	return mini(wallet, highest_lv * 25)


func _count_living_in_list(list: Array[Dictionary]) -> int:
	var count: int = 0
	for mon in list:
		if mon is Dictionary and int((mon as Dictionary).get("hp", 0)) > 0:
			count += 1
	return count


func handle_party_blackout(
	battle_context: Dictionary = {},
	perform_scene_change: bool = true,
	auto_advance_sec: float = 2.4
) -> Dictionary:
	# 1. Bypass simulated Battle Tower / Battle Dojo bouts completely
	if is_simulated_battle(battle_context):
		return {
			"bypassed": true,
			"reason": "simulated_bout",
		}

	if _blackout_in_progress:
		return {
			"bypassed": true,
			"reason": "already_in_progress",
		}

	_blackout_in_progress = true
	if AudioManager != null:
		AudioManager.set_low_hp_alert(false)
		AudioManager.set_battle_intensity("normal")
		AudioManager.fade_out_bgm(0.6)

	# 2. Compute & deduct credit recovery fee: min(currency, highest_party_level * 25)
	var fee: int = calculate_blackout_fee()
	if fee > 0:
		wallet = maxi(0, wallet - fee)
		wallet_changed.emit(wallet)

	# 3. Extinction Mode Check: archive fallen party members, check AmberBox backups or Total Extinction
	var archived_count: int = 0
	var pulled_backup_name: String = ""
	var is_total_extinction: bool = false
	if is_extinction_mode:
		var fallen_zone := str(battle_context.get("habitat_id", current_zone_id)).strip_edges().to_lower()
		if fallen_zone.is_empty():
			fallen_zone = "basalt_haven"
		for i in range(party.size()):
			if int(party[i].get("hp", 0)) <= 0:
				record_extinction_fallen(i, fallen_zone, battle_context)
		var archived: Array[Dictionary] = commit_extinction_permadeath_on_exit(battle_context, false)
		archived_count = archived.size()

		var living_party: int = _count_living_in_list(party)
		var living_box: int = _count_living_in_list(storage_box)
		if living_party == 0 and living_box == 0:
			is_total_extinction = true
			save_game()
			total_extinction_triggered.emit(extinction_memorial.size())
		elif living_party == 0 and living_box > 0:
			# Auto-pull the first living backup creature from AmberBox into party so player can continue
			for bi in range(storage_box.size()):
				if int(storage_box[bi].get("hp", 0)) > 0:
					var backup: Dictionary = storage_box.pop_at(bi)
					pulled_backup_name = str(backup.get("display_name", str(backup.get("species_id", "PARTNER")).capitalize()))
					party.append(backup)
					party_changed.emit()
					storage_box_changed.emit()
					break

	var hub_label := last_heal_hub_name if not last_heal_hub_name.strip_edges().is_empty() else "BASALT HAVEN"
	var details: Dictionary = {
		"bypassed": false,
		"fee_deducted": fee,
		"hub_name": hub_label,
		"target_scene": get_default_heal_scene_path(),
		"is_extinction_mode": is_extinction_mode,
		"archived_fallen_count": archived_count,
		"pulled_backup_name": pulled_backup_name,
		"is_total_extinction": is_total_extinction,
	}

	blackout_started.emit(details.duplicate(true))

	# 4. Launch Emergency Conduit Recall Overlay attached to GameState so it survives scene swaps
	if is_inside_tree():
		if is_instance_valid(_active_blackout_overlay):
			_active_blackout_overlay.queue_free()
		var overlay := BlackoutRecallOverlay.new()
		overlay.name = "BlackoutRecallOverlay"
		overlay.auto_advance_sec = auto_advance_sec
		if not perform_scene_change:
			overlay.fade_in_sec = 0.0
			overlay.arrival_flash_sec = 0.0
		add_child(overlay)
		_active_blackout_overlay = overlay
		_run_blackout_overlay_flow(overlay, details, perform_scene_change)
	else:
		if not is_total_extinction:
			execute_blackout_respawn(details, false)
		else:
			_blackout_in_progress = false

	return details


func _run_blackout_overlay_flow(
	overlay: BlackoutRecallOverlay,
	details: Dictionary,
	perform_scene_change: bool
) -> void:
	var is_total_ext: bool = bool(details.get("is_total_extinction", false))
	var overlay_ref: WeakRef = weakref(overlay)
	if is_total_ext:
		overlay.recall_completed.connect(func(_outcome: String) -> void:
			_blackout_in_progress = false
			var ov_node: Variant = overlay_ref.get_ref()
			if ov_node is BlackoutRecallOverlay and is_instance_valid(ov_node):
				(ov_node as BlackoutRecallOverlay).queue_free()
			if _active_blackout_overlay == ov_node:
				_active_blackout_overlay = null
			if perform_scene_change and is_inside_tree() and get_tree() != null:
				get_tree().paused = false
				var title_path := "res://ui/title_screen.tscn"
				if ResourceLoader.exists(title_path):
					get_tree().change_scene_to_file(title_path)
				if AudioManager != null:
					AudioManager.play_bgm("title", 0.75, false)
		, CONNECT_ONE_SHOT)
	else:
		overlay.recall_ready_for_respawn.connect(func() -> void:
			await execute_blackout_respawn(details, perform_scene_change)
			var ov_node: Variant = overlay_ref.get_ref()
			if ov_node is BlackoutRecallOverlay and is_instance_valid(ov_node):
				await (ov_node as BlackoutRecallOverlay).play_arrival_flash_and_close()
			if _active_blackout_overlay == ov_node:
				_active_blackout_overlay = null
		, CONNECT_ONE_SHOT)

	await overlay.start_sequence(details)


func execute_blackout_respawn(details: Dictionary = {}, perform_scene_change: bool = true) -> Dictionary:
	# 1. Reset transient run flags (Epoch Citadel, Amber Preserve, active Apex Trial, battle context)
	reset_citadel_run()
	if preserve_active:
		end_preserve_expedition("blackout", false)
	active_trial_id = ""
	pending_completed_trial_id = ""
	pending_battle_context.clear()
	return_overworld_state.clear()
	_pending_building_exit_restore = false
	clear_weather()
	clear_terrain()
	reset_battle_hazards()

	# 2. Restore surviving party HP and clear status conditions
	heal_full_party(false)

	# 3. Queue respawn placement at last_heal_point and persist save
	var target_scene: String = get_default_heal_scene_path()
	_has_pending_respawn = true
	_pending_respawn_position = last_heal_position
	save_game()

	# 4. Transition to last heal scene (defaulting to Basalt Haven / Von Valencius's Lab) & resume zone BGM
	if perform_scene_change and is_inside_tree() and get_tree() != null:
		get_tree().paused = false
		if ResourceLoader.exists(target_scene):
			get_tree().change_scene_to_file(target_scene)
			await get_tree().process_frame
			await get_tree().process_frame

	var resumed_bgm: String = ""
	if AudioManager != null:
		resumed_bgm = AudioManager.get_zone_bgm_id(target_scene)
		AudioManager.play_bgm(resumed_bgm, 0.75, false)

	_blackout_in_progress = false
	var result: Dictionary = {
		"ok": true,
		"scene_path": target_scene,
		"respawn_position": last_heal_position,
		"resumed_bgm": resumed_bgm,
		"fee_deducted": int(details.get("fee_deducted", 0)),
		"pulled_backup_name": str(details.get("pulled_backup_name", "")),
	}
	blackout_respawn_completed.emit(result.duplicate(true))
	return result


# ==============================================================================
# N. Fossil Excavation & Revival Matrix Helpers
# ==============================================================================

func get_fossil_revive_level(_fossil_item_id: String = "") -> int:
	return clampi(maxi(10, get_current_level_cap() - 5), 1, MAX_LEVEL)


func get_owned_fossil_item_ids() -> Array[String]:
	var result: Array[String] = []
	for raw_id in FOSSIL_CATALOG.keys():
		var fid := str(raw_id)
		if int(bag.get(fid, 0)) > 0:
			result.append(fid)
	return result


func get_owned_revival_relic_ids(path_filter: String = "") -> Array[String]:
	var result: Array[String] = []
	var pf := path_filter.strip_edges().to_lower()
	for raw_id in REVIVAL_RELIC_OPTIONS.keys():
		var rid := str(raw_id)
		var meta: Dictionary = REVIVAL_RELIC_OPTIONS[rid] as Dictionary
		if not pf.is_empty() and str(meta.get("path", "")) != pf:
			continue
		if int(bag.get(rid, 0)) > 0:
			result.append(rid)
	return result


func can_use_free_prototype_relic() -> bool:
	return not bool(get_flag("revival_prototype_relic_used", false))


func revive_fossil(
	fossil_item_id: String,
	relic_id: String = "",
	use_free_prototype: bool = false,
	auto_save: bool = true
) -> Dictionary:
	var f_key := fossil_item_id.strip_edges().to_lower()
	if not FOSSIL_CATALOG.has(f_key) or int(bag.get(f_key, 0)) <= 0:
		return { "ok": false, "reason": "no_fossil" }

	var r_key := relic_id.strip_edges().to_lower()
	var consumed_prototype := false
	if not r_key.is_empty():
		if not REVIVAL_RELIC_OPTIONS.has(r_key):
			return { "ok": false, "reason": "invalid_relic" }
		if int(bag.get(r_key, 0)) > 0:
			bag[r_key] = maxi(0, int(bag.get(r_key, 0)) - 1)
			if int(bag[r_key]) == 0:
				bag.erase(r_key)
		elif use_free_prototype and can_use_free_prototype_relic():
			consumed_prototype = true
			set_flag("revival_prototype_relic_used", true, false)
		else:
			return { "ok": false, "reason": "no_relic" }

	# Consume 1 fossil from bag
	bag[f_key] = maxi(0, int(bag.get(f_key, 0)) - 1)
	if int(bag[f_key]) == 0:
		bag.erase(f_key)

	var f_meta: Dictionary = FOSSIL_CATALOG[f_key] as Dictionary
	var species_id := str(f_meta["species_id"]).strip_edges().to_lower()
	var revive_lv := get_fossil_revive_level(f_key)

	var creature := create_creature(species_id, revive_lv)
	creature["moves"] = get_default_moves_for_level(species_id, revive_lv)
	var effective_odds: int = maxi(1, int(round(float(BASE_SHINY_ODDS) / 3.0))) if has_shiny_charm() else BASE_SHINY_ODDS
	creature["is_shiny"] = (randi() % effective_odds) == 0
	if not r_key.is_empty():
		creature["held_item"] = r_key
		creature["infusion_path"] = str((REVIVAL_RELIC_OPTIONS[r_key] as Dictionary).get("path", ""))

	mark_species_caught(species_id, bool(creature.get("is_shiny", false)), false)
	fossils_revived_count += 1

	var destination := "party"
	if party.size() < MAX_PARTY_SIZE:
		party.append(creature.duplicate(true))
		party_changed.emit()
	else:
		# Route automatically to AmberBox via deep-copy deposit semantics
		storage_box.append(creature.duplicate(true))
		destination = "storage_box"
		party_changed.emit()
		storage_box_changed.emit()

	fossil_revived.emit(f_key, creature.duplicate(true), destination)
	EpochMedalManager.evaluate_all_medals(true)
	if auto_save:
		save_game()

	return {
		"ok": true,
		"fossil_item_id": f_key,
		"species_id": species_id,
		"display_name": str(creature.get("display_name", species_id.capitalize())),
		"level": revive_lv,
		"relic_id": r_key,
		"used_prototype": consumed_prototype,
		"is_shiny": bool(creature.get("is_shiny", false)),
		"destination": destination,
		"creature": creature.duplicate(true),
	}


# ==============================================================================
# O. Interactive World Map, Discovery & Conduit-Rail Fast Travel
# ==============================================================================

func get_world_map_node(zone_id: String) -> Dictionary:
	var key := zone_id.strip_edges().to_lower()
	for node in WORLD_MAP_NODES:
		if str(node["zone_id"]) == key:
			return node
	return {}


func get_world_map_nodes_for_region(region_id: String) -> Array[Dictionary]:
	var clean_reg := region_id.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for node in WORLD_MAP_NODES:
		if str(node.get("region_id", "mesozoic_basin")) == clean_reg:
			out.append(node)
	return out


func get_zone_region_id(zone_id: String) -> String:
	var node := get_world_map_node(zone_id)
	if node.is_empty():
		return "mesozoic_basin"
	return str(node.get("region_id", "mesozoic_basin"))


func is_fusion_region_unlocked() -> bool:
	return is_prime_sovereign or bool(get_flag("fusion_region_unlocked", false))


func unlock_fusion_region(auto_save: bool = true) -> bool:
	var was_unlocked := bool(get_flag("fusion_region_unlocked", false))
	set_flag("fusion_region_unlocked", true, false)
	set_flag("deep_dive_module_unlocked", true, false)
	if int(bag.get("deep_dive_module", 0)) <= 0:
		bag["deep_dive_module"] = 1
	if not visited_zones.has("splice_port"):
		visited_zones.append("splice_port")
		zone_visited.emit("splice_port")
	if not was_unlocked:
		fusion_region_unlocked.emit()
	if auto_save and not was_unlocked:
		save_game()
	return not was_unlocked


func is_legendary_captured(entity_id: String) -> bool:
	var st := get_legendary_state(entity_id)
	return st == "captured" or st == "caught"


func merge_ported_species_registry(entries: Dictionary) -> int:
	ported_species_db.clear()
	ported_learnsets.clear()
	ported_paleodex_catalog.clear()
	var count: int = 0
	for raw_k in entries.keys():
		var raw_v: Variant = entries[raw_k]
		if not (raw_v is Dictionary):
			continue
		var sp: Dictionary = (raw_v as Dictionary).duplicate(true)
		var sp_id := str(sp.get("species_id", raw_k)).strip_edges().to_lower()
		if sp_id.is_empty():
			continue
		ported_species_db[sp_id] = sp
		if sp.get("learnset") is Array:
			ported_learnsets[sp_id] = (sp["learnset"] as Array).duplicate(true)
		ported_paleodex_catalog.append({
			"id": sp_id,
			"dex_no": int(sp.get("dex_id", 0)),
			"name": str(sp.get("display_name", sp_id.capitalize())),
			"types": (sp.get("types", ["Normal"]) as Array).duplicate(),
			"base_stats": (sp.get("base_stats", {}) as Dictionary).duplicate(true),
			"era_tag": str(sp.get("era_tag", "Post-Game")),
			"is_legendary": bool(sp.get("is_legendary", false)),
			"is_mythical": bool(sp.get("is_mythical", false)),
			"blurb": str(sp.get("blurb", "Discovered across the Fusion Archipelago.")),
			"is_ported": true,
		})
		count += 1
	ported_paleodex_catalog.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("dex_no", 0)) < int(b.get("dex_no", 0))
	)
	if count > 0:
		ported_dex_merged.emit(count)
	return count


func has_species(species_id: String) -> bool:
	var key := species_id.strip_edges().to_lower()
	return SPECIES_BASE_DATA.has(key) or ported_species_db.has(key)


func get_species_data(species_id: String) -> Dictionary:
	var key := species_id.strip_edges().to_lower()
	if SPECIES_BASE_DATA.has(key):
		return SPECIES_BASE_DATA[key] as Dictionary
	if ported_species_db.has(key):
		return ported_species_db[key] as Dictionary
	return {}


func get_species_learnset(species_id: String) -> Array:
	var key := species_id.strip_edges().to_lower()
	if SPECIES_LEARNSETS.has(key):
		return SPECIES_LEARNSETS[key] as Array
	if ported_learnsets.has(key):
		return ported_learnsets[key] as Array
	return []


func get_national_paleodex_catalog() -> Array[Dictionary]:
	var combined: Array[Dictionary] = []
	for native in PALEODEX_CATALOG:
		combined.append(native)
	for ported in ported_paleodex_catalog:
		combined.append(ported)
	return combined


func mark_fusion_registered(
	head_ref: Variant,
	body_ref: Variant,
	is_shiny: bool = false,
	auto_save: bool = false
) -> String:
	var h_slug := str(head_ref).strip_edges().to_lower()
	var b_slug := str(body_ref).strip_edges().to_lower()
	if h_slug.is_valid_int():
		var m := PortedDexLoader.get_species_id_for_dex(int(h_slug))
		if not m.is_empty():
			h_slug = m
	if b_slug.is_valid_int():
		var m := PortedDexLoader.get_species_id_for_dex(int(b_slug))
		if not m.is_empty():
			b_slug = m
	if h_slug.is_empty() or b_slug.is_empty():
		return ""
	var fkey := "%s.%s" % [h_slug, b_slug]
	var prev: Dictionary = fusion_dex_entries.get(fkey, {}) as Dictionary
	var prev_shiny := bool(prev.get("shiny", false))
	fusion_dex_entries[fkey] = {
		"fusion_key": fkey,
		"head_id": h_slug,
		"body_id": b_slug,
		"head_dex_id": PortedDexLoader.get_dex_id_for_species(h_slug),
		"body_dex_id": PortedDexLoader.get_dex_id_for_species(b_slug),
		"shiny": prev_shiny or is_shiny,
		"discovered_at": int(prev.get("discovered_at", Time.get_unix_time_from_system())),
	}
	fusion_dex_registered.emit(fkey)
	if auto_save:
		save_game()
	return fkey


func get_fusion_dex_entries() -> Dictionary:
	return fusion_dex_entries.duplicate(true)


func set_active_rift_outbreaks(outbreaks: Dictionary, auto_save: bool = false) -> void:
	active_rift_outbreaks.clear()
	for raw_z in outbreaks.keys():
		var z_key := str(raw_z).strip_edges().to_lower()
		var val: Variant = outbreaks[raw_z]
		if not z_key.is_empty() and val is Dictionary:
			active_rift_outbreaks[z_key] = (val as Dictionary).duplicate(true)
	rift_outbreaks_updated.emit(active_rift_outbreaks.duplicate(true))
	if auto_save:
		save_game()


func get_outbreak_for_zone(zone_id: String) -> Dictionary:
	var key := zone_id.strip_edges().to_lower()
	if active_rift_outbreaks.has(key):
		return (active_rift_outbreaks[key] as Dictionary).duplicate(true)
	return {}


func is_zone_visited(zone_id: String) -> bool:
	return visited_zones.has(zone_id.strip_edges().to_lower())


func mark_zone_visited(zone_id: String, set_as_current: bool = true, auto_save: bool = false) -> bool:
	var key := zone_id.strip_edges().to_lower()
	if key.is_empty():
		return false
	var added := false
	if not visited_zones.has(key):
		visited_zones.append(key)
		added = true
		zone_visited.emit(key)
		if key == "splice_port" or key == "fusion_splice_port":
			EpochMedalManager.evaluate_all_medals(true)
	if set_as_current and current_zone_id != key:
		current_zone_id = key
		current_zone_changed.emit(key)
	if auto_save and added:
		save_game()
	return added


func can_fast_travel_to(zone_id: String) -> bool:
	if fast_travel_locked or bool(get_flag("fast_travel_locked", false)):
		return false
	var node := get_world_map_node(zone_id)
	if node.is_empty():
		return false
	if str(node.get("region_id", "mesozoic_basin")) == "fusion_region" and not is_fusion_region_unlocked():
		return false
	return bool(node.get("can_fast_travel", false)) and is_zone_visited(zone_id)


func get_active_story_marker() -> Dictionary:
	if not bool(get_flag("starter_chosen", false)):
		return {
			"zone_id": "basalt_haven",
			"title": "CLAIM YOUR PARTNER",
			"detail": "Visit Prof. Von Valencius's Paleo-Research Lab to select your starter.",
		}
	if not is_trial_cleared("trial_01_taro"):
		return {
			"zone_id": "sparkcrag_city",
			"title": "WARDEN TARO'S TRIAL",
			"detail": "Challenge Warden Taro at Sparkcrag's Trial Arena to raise your Level Cap.",
		}
	if not bool(get_flag(StoryFlags.ACT1_KORR_RELAY_CLEARED, false)):
		return {
			"zone_id": "caldera_flats",
			"title": "ADMIN KORR'S RELAY RAID",
			"detail": "Stop the Amber Syndicate from tapping geothermal conduits at Caldera Flats.",
		}
	if not bool(get_flag(StoryFlags.ACT1_IGNITION_FOSSIL_RESOLVED, false)):
		return {
			"zone_id": "caldera_flats",
			"title": "IGNITION FOSSIL SURGE",
			"detail": "Calm or capture the awakened Ignition Fossil at the volcanic dig site.",
		}
	if not bool(get_flag(StoryFlags.ACT2_HUB_LOCKDOWN_CLEARED, false)):
		return {
			"zone_id": "amberlink_hub",
			"title": "JUNGLE HUB LOCKDOWN",
			"detail": "Break Admin Sera & Korr's lockdown at the Amberlink Canopy Hub.",
		}
	if not bool(get_flag(StoryFlags.ACT2_CONDUIT_FOSSIL_FREED, false)):
		return {
			"zone_id": "fernwood_canopy",
			"title": "FREE THE CONDUIT FOSSIL",
			"detail": "Rescue the cyber-restrained Conduit Fossil deep inside Fernwood Canopy.",
		}
	if not bool(get_flag(StoryFlags.ACT2_VESPERA_REVEAL_SEEN, false)):
		return {
			"zone_id": "storm_glass_lattice",
			"title": "DIRECTOR VESPERA'S REVEAL",
			"detail": "Intercept Director Vespera along the Storm-Glass Lattice.",
		}
	if get_cleared_trials_count() < 8 and not bool(get_flag(StoryFlags.ACT3_SPIRE_BREACHED, false)):
		return {
			"zone_id": "storm_glass_lattice",
			"title": "EIGHT APEX TRIALS (%d/8)" % get_cleared_trials_count(),
			"detail": "Earn all 8 Apex Emblems to breach the Central Storm-Glass Spire.",
		}
	if not bool(get_flag(StoryFlags.ACT3_EXTINCTION_FOSSIL_RESOLVED, false)):
		return {
			"zone_id": "kpg_central_spire",
			"title": "EXTINCTION FOSSIL AWAKENED",
			"detail": "Confront the Extinction Fossil inside the K-Pg Central Spire.",
		}
	if not bool(get_flag(StoryFlags.PROJECT_KPG_STOPPED, false)):
		return {
			"zone_id": "kpg_central_spire",
			"title": "STOP PROJECT K-PG",
			"detail": "Defeat Admin Korr, Admin Sera, and Director Vespera at the Spire summit!",
		}
	if not bool(get_flag(StoryFlags.EPOCH_COUNCIL_CLEARED, false)):
		return {
			"zone_id": "epoch_citadel",
			"title": "THE EPOCH COUNCIL",
			"detail": "Challenge the Epoch Council Champions at the unlocked Citadel.",
		}
	return {
		"zone_id": "primordial_shelf",
		"title": "THE PRIMORDIAL SHELF",
		"detail": "Explore post-game fossil veins, Apex rematches, and respawned Legendaries!",
	}


func get_current_level_cap() -> int:
	if (
		is_prime_sovereign
		or bool(get_flag("champion_cleared", false))
		or bool(get_flag("epoch_council_cleared", false))
	):
		return MAX_LEVEL
	var cap: int = BASE_LEVEL_CAP
	var idx := clampi(cleared_apex_trials.size(), 0, LEVEL_CAP_BY_TRIALS.size() - 1)
	cap = maxi(cap, LEVEL_CAP_BY_TRIALS[idx])
	for tr_id in cleared_apex_trials:
		var meta := get_trial_data(tr_id)
		if not meta.is_empty():
			cap = maxi(cap, int(meta.get("level_cap_after", cap)))
	return clampi(cap, BASE_LEVEL_CAP, MAX_LEVEL)


func complete_apex_trial(trial_id: String, auto_save: bool = true) -> Dictionary:
	var key := _resolve_canonical_trial_id(trial_id)
	if key.is_empty():
		return { "ok": false, "reason": "invalid_trial" }

	var meta: Dictionary = get_trial_data(key)
	if meta.is_empty():
		meta = {
			"trial_id": key,
			"warden_name": "Apex Warden",
			"emblem_name": key.replace("_", " ").capitalize(),
			"emblem_color": Color(1.0, 0.78, 0.24),
			"act": get_current_story_act(),
			"hazard_preset_id": "tectonic_pulses",
			"level_cap_after": get_current_level_cap(),
			"reward_currency": 1000,
			"reward_item_id": "hp_up",
		}

	var prev_cap := get_current_level_cap()
	var already_cleared := cleared_apex_trials.has(key)
	var emblem_name := str(meta["emblem_name"])
	var emblem_color: Color = meta.get("emblem_color", Color(1.0, 0.78, 0.24)) as Color
	var reward_currency: int = int(meta.get("reward_currency", 0))
	var reward_item_id: String = str(meta.get("reward_item_id", "")).strip_edges().to_lower()

	if not already_cleared:
		cleared_apex_trials.append(key)
		if not trial_emblems.has(emblem_name):
			trial_emblems.append(emblem_name)
		if not badges.has(emblem_name):
			badges.append(emblem_name)
		if reward_currency > 0:
			wallet += reward_currency
			wallet_changed.emit(wallet)
		if not reward_item_id.is_empty():
			bag[reward_item_id] = int(bag.get(reward_item_id, 0)) + 1

	var new_cap := get_current_level_cap()
	# Emit both canonical cleared_<trial_id> (for ProgressionGate) and legacy flags
	set_flag("cleared_" + key, true, false)
	set_flag("trial_" + key + "_cleared", true, false)
	var alias := str(meta.get("alias_id", ""))
	if not alias.is_empty():
		set_flag("cleared_" + alias, true, false)
		set_flag("trial_" + alias + "_cleared", true, false)
	var legacy_aliases: Variant = meta.get("legacy_aliases", [])
	if legacy_aliases is Array:
		for la in (legacy_aliases as Array):
			var la_s := str(la).strip_edges().to_lower()
			if not la_s.is_empty():
				set_flag("cleared_" + la_s, true, false)
	if bool(meta.get("opens_epoch_citadel", false)) or cleared_apex_trials.size() >= APEX_TRIALS.size():
		set_flag("epoch_citadel_unlocked", true, false)
	set_flag("story_act", get_current_story_act(), false)

	var granted_gear_id: String = get_gear_unlocked_by_trial(key)
	var newly_unlocked_gear: String = ""
	if not granted_gear_id.is_empty():
		if unlock_field_gear(granted_gear_id, false):
			newly_unlocked_gear = granted_gear_id

	apex_trial_cleared.emit(key, emblem_name, new_cap)
	EpochMedalManager.evaluate_all_medals(true)
	if auto_save:
		save_game()

	return {
		"ok": true,
		"already_cleared": already_cleared,
		"trial_id": key,
		"warden_name": str(meta.get("warden_name", "Apex Warden")),
		"emblem": emblem_name,
		"emblem_name": emblem_name,
		"emblem_color": emblem_color,
		"prev_level_cap": prev_cap,
		"level_cap": new_cap,
		"new_level_cap": new_cap,
		"reward_currency": 0 if already_cleared else reward_currency,
		"reward_item_id": "" if already_cleared else reward_item_id,
		"unlocked_gear_id": newly_unlocked_gear,
		"story_act": get_current_story_act(),
	}


# --- Core Cast & Starter Intro Sequence (Prof. Von Valencia, Rival Vex, Warden Taro) ---

func get_rival_counter_starter(player_species_id: String) -> String:
	match player_species_id.strip_edges().to_lower():
		"kindlony":
			return "finnyx"
		"finnyx":
			return "cycylo"
		"cycylo":
			return "kindlony"
		_:
			return "finnyx"


func create_starter_instance(species_id: String, level: int = 5) -> Dictionary:
	var key := species_id.strip_edges().to_lower()
	if not (key in ["kindlony", "finnyx", "cycylo"]):
		key = "kindlony"

	var starter := create_creature(key, clampi(level, 1, MAX_LEVEL))
	starter["moves"] = get_default_moves_for_level(key, clampi(level, 1, MAX_LEVEL))
	match key:
		"kindlony":
			starter["ability"] = "Blaze"
		"finnyx":
			starter["ability"] = "Torrent"
		"cycylo":
			starter["ability"] = "Overgrow"
	return starter


func select_starter(species_id: String, auto_save: bool = true) -> Dictionary:
	var key := species_id.strip_edges().to_lower()
	if not (key in ["kindlony", "finnyx", "cycylo"]):
		key = "kindlony"

	var starter := create_starter_instance(key, 5)
	if party.is_empty():
		party.append(starter)
	else:
		party[0] = starter

	var rival_counter := get_rival_counter_starter(key)
	player_starter_id = key
	rival_starter_id = rival_counter

	mark_species_caught(key, bool(starter.get("is_shiny", false)), false)
	set_flag("prof_valencia_intro_done", true, false)
	set_flag("starter_chosen", true, false)
	set_flag("rival_vex_starter", rival_counter, false)
	set_flag("story_act", get_current_story_act(), false)
	party_changed.emit()

	if auto_save:
		save_game()
	return starter


func get_rival_vex_roster(encounter_stage: int = 1) -> Array[Dictionary]:
	var rival_base := rival_starter_id if not rival_starter_id.is_empty() else str(get_flag("rival_vex_starter", "finnyx"))
	var evolved_map := { "kindlony": "pyrodon", "finnyx": "tidalyx", "cycylo": "verdalo" }
	var ace_species := rival_base if encounter_stage <= 1 else str(evolved_map.get(rival_base, rival_base))
	var roster: Array[Dictionary] = []

	match clampi(encounter_stage, 1, 3):
		1:
			var m1 := create_creature(ace_species, 6)
			m1["moves"] = get_default_moves_for_level(ace_species, 6)
			roster.append(m1)
		2:
			var support_sp := "cycylo" if rival_base != "cycylo" else "kindlony"
			var m1 := create_creature(support_sp, 18)
			m1["moves"] = get_default_moves_for_level(support_sp, 18)
			var m2 := create_creature(ace_species, 20)
			m2["moves"] = get_default_moves_for_level(ace_species, 20)
			m2["held_item"] = "sitrus_berry"
			roster.append(m1)
			roster.append(m2)
		_:
			var m1 := create_creature("pyrodon", 36)
			m1["moves"] = get_default_moves_for_level("pyrodon", 36)
			m1["held_item"] = "heat_rock"
			var m2 := create_creature("tidalyx", 36)
			m2["moves"] = get_default_moves_for_level("tidalyx", 36)
			m2["held_item"] = "leftovers"
			var m3 := create_creature(ace_species, 38)
			m3["moves"] = get_default_moves_for_level(ace_species, 38)
			m3["held_item"] = "weakness_policy"
			roster.append(m1)
			roster.append(m2)
			roster.append(m3)

	return roster


# ==============================================================================
# V. Von Valencius's Research Board & Field Bounties
# ==============================================================================

func get_discovered_grottos_count() -> int:
	var count: int = 0
	for raw_k in grotto_states.keys():
		var entry: Variant = grotto_states[raw_k]
		if entry is Dictionary and bool((entry as Dictionary).get("discovered", true)):
			count += 1
	return count


func get_research_milestone_progress(milestone_id: String) -> Dictionary:
	var key := milestone_id.strip_edges().to_lower()
	var meta: Dictionary = {}
	for m in RESEARCH_MILESTONES:
		if str(m["id"]) == key:
			meta = m
			break
	if meta.is_empty():
		return {}

	var target: int = int(meta.get("target", 1))
	var current: int = 0
	match key:
		"dex_milestone_10", "dex_milestone_25", "dex_milestone_40":
			current = int(get_paleodex_counts().get("caught", 0))
		"dex_milestone_full":
			target = PALEODEX_CATALOG.size()
			var catalog_caught: int = 0
			for spec in PALEODEX_CATALOG:
				if bool(get_paleodex_entry(str(spec["id"])).get("caught", false)):
					catalog_caught += 1
			current = catalog_caught
		"bounty_revive_3_fossils":
			current = fossils_revived_count
		"bounty_preserve_5_catches":
			current = best_preserve_catch_run
		"bounty_discover_3_hollows":
			current = get_discovered_grottos_count()
		"bounty_tower_10_wins":
			current = maxi(tower_total_wins, tower_best_streak)

	var claimed: bool = claimed_research_rewards.has(key)
	var completed: bool = current >= target and target > 0
	return {
		"id": key,
		"category": str(meta.get("category", "paleodex")),
		"title": str(meta.get("title", key)),
		"description": str(meta.get("description", "")),
		"current": mini(current, target) if target > 0 else current,
		"raw_current": current,
		"target": target,
		"completed": completed,
		"claimed": claimed,
		"claimable": completed and not claimed,
		"reward_label": str(meta.get("reward_label", "")),
	}


func get_all_research_milestone_statuses() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in RESEARCH_MILESTONES:
		out.append(get_research_milestone_progress(str(m["id"])))
	return out


func claim_research_reward(milestone_id: String, auto_save: bool = true) -> Dictionary:
	var key := milestone_id.strip_edges().to_lower()
	var status := get_research_milestone_progress(key)
	if status.is_empty() or not bool(status.get("claimable", false)):
		return { "ok": false, "reason": "not_claimable" }

	var meta: Dictionary = {}
	for m in RESEARCH_MILESTONES:
		if str(m["id"]) == key:
			meta = m
			break

	claimed_research_rewards.append(key)
	var money: int = int(meta.get("reward_currency", 0))
	if money > 0:
		wallet += money
		wallet_changed.emit(wallet)
	var bp_amt: int = int(meta.get("reward_bp", 0))
	if bp_amt > 0:
		add_battle_points(bp_amt, false)
	var items: Dictionary = meta.get("reward_items", {}) as Dictionary
	for raw_item in items.keys():
		var item_k := str(raw_item).strip_edges().to_lower()
		var qty := maxi(1, int(items[raw_item]))
		bag[item_k] = int(bag.get(item_k, 0)) + qty
		if item_k == "shiny_charm":
			shiny_charm_awarded = true

	var summary := str(meta.get("reward_label", "REWARD CLAIMED"))
	if AudioManager != null:
		AudioManager.play_jingle("item_found")
	research_reward_claimed.emit(key, summary)
	if auto_save:
		save_game()
	return {
		"ok": true,
		"milestone_id": key,
		"reward_summary": summary,
		"currency": money,
		"bp": bp_amt,
		"items": items.duplicate(true),
	}


# ==============================================================================
# Formatting & Styling Helpers
# ==============================================================================

static func _format_stat_name(stat_key: String) -> String:
	match stat_key:
		"atk":
			return "ATK"
		"def":
			return "DEF"
		"sp_atk":
			return "SP.ATK"
		"sp_def":
			return "SP.DEF"
		"spd":
			return "SPD"
		_:
			return stat_key.to_upper()


static func _format_move_name(move_id: String) -> String:
	return move_id.replace("_", " ").to_upper()


static func _make_popup_panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(0)
	sb.anti_aliasing = false
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static func _make_popup_button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(0)
	sb.anti_aliasing = false
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


# ==============================================================================
# W. BW2-Style Epoch Medals Persistence Helpers
# ==============================================================================

func is_medal_unlocked(medal_id: String) -> bool:
	var key := medal_id.strip_edges().to_lower()
	return unlocked_medals.has(key)


func get_medal_unlock_record(medal_id: String) -> Dictionary:
	var key := medal_id.strip_edges().to_lower()
	if unlocked_medals.has(key) and unlocked_medals[key] is Dictionary:
		return (unlocked_medals[key] as Dictionary).duplicate(true)
	return {}


func unlock_medal(medal_id: String, auto_save: bool = false) -> bool:
	var key := medal_id.strip_edges().to_lower()
	if key.is_empty():
		return false
	if unlocked_medals.has(key):
		return false
	var meta := EpochMedalManager.get_medal_meta(key)
	unlocked_medals[key] = {
		"unlocked_at": int(Time.get_unix_time_from_system()),
		"count": 1,
	}
	medal_unlocked.emit(key, meta.duplicate(true))
	if auto_save:
		save_game()
	return true


func get_medal_progress(counter_id: String) -> int:
	var key := counter_id.strip_edges().to_lower()
	return maxi(0, int(medal_progress.get(key, 0)))


func increment_medal_progress(counter_id: String, delta: int = 1, auto_save: bool = false) -> int:
	var key := counter_id.strip_edges().to_lower()
	if key.is_empty():
		return 0
	var next_val: int = maxi(0, int(medal_progress.get(key, 0)) + delta)
	medal_progress[key] = next_val
	medal_progress_changed.emit(key, next_val)
	if auto_save:
		save_game()
	return next_val


# ==============================================================================
# Inner Popup: Move Replacement (Layer 95)
# ==============================================================================

class _MoveReplacePopup extends CanvasLayer:
	signal choice_made(slot_index: int)

	var _party_index: int = -1
	var _creature_name: String = ""
	var _current_moves: Array = []
	var _new_move_id: String = ""

	func setup(party_index: int, creature_name: String, current_moves: Array, new_move_id: String) -> void:
		_party_index = party_index
		_creature_name = creature_name
		_current_moves = current_moves.duplicate()
		_new_move_id = new_move_id

	func _ready() -> void:
		layer = 95
		process_mode = Node.PROCESS_MODE_ALWAYS
		_build_ui()

	func _build_ui() -> void:
		var backdrop := ColorRect.new()
		backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
		backdrop.color = Color(0.0, 0.0, 0.0, 0.65)
		backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(backdrop)

		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(center)

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(280, 0)
		panel.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.09, 0.13, 0.98), Color(0.92, 0.68, 0.22)))
		center.add_child(panel)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 5)
		panel.add_child(vbox)

		var title := Label.new()
		title.text = "%s WANTS TO LEARN %s!" % [_creature_name.to_upper(), _new_move_id.replace("_", " ").to_upper()]
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
		title.add_theme_font_size_override("font_size", 9)
		vbox.add_child(title)

		var subtitle := Label.new()
		subtitle.text = "Select a move to replace, or skip:"
		subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		subtitle.add_theme_color_override("font_color", Color(0.82, 0.85, 0.90))
		subtitle.add_theme_font_size_override("font_size", 8)
		vbox.add_child(subtitle)

		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 4)
		vbox.add_child(grid)

		for i in range(mini(MAX_MOVES, _current_moves.size())):
			var mv_name := str(_current_moves[i]).replace("_", " ").to_upper()
			var btn := Button.new()
			btn.text = "%d. %s" % [i + 1, mv_name]
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.add_theme_font_size_override("font_size", 8)
			btn.add_theme_stylebox_override("normal", _btn_style(Color(0.15, 0.18, 0.24), Color(0.55, 0.62, 0.72)))
			btn.add_theme_stylebox_override("hover", _btn_style(Color(0.24, 0.28, 0.36), Color(0.95, 0.76, 0.28)))
			var slot_idx := i
			btn.pressed.connect(func() -> void: _finish(slot_idx))
			grid.add_child(btn)

		var skip_btn := Button.new()
		skip_btn.text = "SKIP (DO NOT LEARN)"
		skip_btn.add_theme_font_size_override("font_size", 8)
		skip_btn.add_theme_stylebox_override("normal", _btn_style(Color(0.22, 0.12, 0.14), Color(0.75, 0.35, 0.35)))
		skip_btn.add_theme_stylebox_override("hover", _btn_style(Color(0.32, 0.16, 0.18), Color(0.95, 0.45, 0.45)))
		skip_btn.pressed.connect(func() -> void: _finish(-1))
		vbox.add_child(skip_btn)
		skip_btn.grab_focus()

	func _panel_style(bg: Color, border: Color) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = border
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(0)
		sb.anti_aliasing = false
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		return sb

	func _btn_style(bg: Color, border: Color) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = border
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(0)
		sb.anti_aliasing = false
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		return sb

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_finish(-1)

	func _finish(slot_index: int) -> void:
		choice_made.emit(slot_index)
		queue_free()


# ==============================================================================
# Inner Popup: Evolution Banner (Layer 96)
# ==============================================================================

class _EvolutionBannerPopup extends CanvasLayer:
	signal dismissed

	var _old_name: String = ""
	var _new_name: String = ""
	var _stat_gains: Dictionary = {}

	func setup(old_name: String, new_name: String, stat_gains: Dictionary) -> void:
		_old_name = old_name
		_new_name = new_name
		_stat_gains = stat_gains.duplicate(true)

	func _ready() -> void:
		layer = 96
		process_mode = Node.PROCESS_MODE_ALWAYS
		_build_ui()
		BattleSFX.play_cue("evolution", self)

	func _build_ui() -> void:
		var backdrop := ColorRect.new()
		backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
		backdrop.color = Color(0.02, 0.03, 0.06, 0.72)
		backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(backdrop)

		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(center)

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(280, 0)
		panel.add_theme_stylebox_override("panel", _panel_style(Color(0.09, 0.11, 0.16, 0.98), Color(0.45, 0.92, 0.75)))
		center.add_child(panel)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 6)
		panel.add_child(vbox)

		var heading := Label.new()
		heading.text = "EVOLUTION!"
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heading.add_theme_color_override("font_color", Color(0.50, 0.98, 0.80))
		heading.add_theme_font_size_override("font_size", 11)
		vbox.add_child(heading)

		var body := Label.new()
		body.text = "CONGRATULATIONS!\n%s evolved into %s!" % [_old_name.to_upper(), _new_name.to_upper()]
		body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_color_override("font_color", Color(0.98, 0.95, 0.84))
		body.add_theme_font_size_override("font_size", 9)
		vbox.add_child(body)

		var gains_parts: Array[String] = []
		var stat_labels := {
			"max_hp": "HP",
			"atk": "ATK",
			"def": "DEF",
			"sp_atk": "SP.ATK",
			"sp_def": "SP.DEF",
			"spd": "SPD",
		}
		for stat_key in ["max_hp", "atk", "def", "sp_atk", "sp_def", "spd"]:
			var delta_val: int = int(_stat_gains.get(stat_key, 0))
			if delta_val > 0:
				gains_parts.append("%s +%d" % [str(stat_labels[stat_key]), delta_val])
		if not gains_parts.is_empty():
			var gains_lbl := Label.new()
			gains_lbl.text = "  ".join(gains_parts)
			gains_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			gains_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			gains_lbl.add_theme_color_override("font_color", Color(0.95, 0.84, 0.42))
			gains_lbl.add_theme_font_size_override("font_size", 8)
			vbox.add_child(gains_lbl)

		var ok_btn := Button.new()
		ok_btn.text = "CONTINUE"
		ok_btn.add_theme_font_size_override("font_size", 8)
		ok_btn.add_theme_stylebox_override("normal", _btn_style(Color(0.14, 0.26, 0.22), Color(0.45, 0.92, 0.75)))
		ok_btn.add_theme_stylebox_override("hover", _btn_style(Color(0.20, 0.36, 0.30), Color(0.75, 1.0, 0.88)))
		ok_btn.pressed.connect(_close)
		vbox.add_child(ok_btn)
		ok_btn.grab_focus()

	func _panel_style(bg: Color, border: Color) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = border
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(0)
		sb.anti_aliasing = false
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		return sb

	func _btn_style(bg: Color, border: Color) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = border
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(0)
		sb.anti_aliasing = false
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		return sb

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_close()

	func _close() -> void:
		dismissed.emit()
		queue_free()


# ==============================================================================
# Inner Popup: Shiny Charm Reward Banner (Layer 97)
# ==============================================================================

class _ShinyCharmRewardPopup extends CanvasLayer:
	signal finished

	var _font: Font

	func _init(font: Font = null) -> void:
		_font = font
		layer = 97
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _ready() -> void:
		_build_ui()
		BattleSFX.play_cue("evolution", self)

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			finished.emit()

	func _build_ui() -> void:
		var root := Control.new()
		root.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(root)

		var dim := ColorRect.new()
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.color = Color(0.03, 0.04, 0.08, 0.76)
		dim.mouse_filter = Control.MOUSE_FILTER_STOP
		root.add_child(dim)

		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(center)

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(300, 0)
		panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.10, 0.11, 0.18, 0.98), Color(1.0, 0.86, 0.30), 2, 12))
		center.add_child(panel)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 6)
		panel.add_child(vbox)

		var title := Label.new()
		title.text = "★ PALEODEX COMPLETE! ★"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_label(title, 10, Color(1.0, 0.92, 0.35))
		vbox.add_child(title)

		var reward_lbl := Label.new()
		reward_lbl.text = "YOU RECEIVED THE SHINY CHARM!"
		reward_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		reward_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(reward_lbl, 9, Color(0.55, 0.95, 1.0))
		vbox.add_child(reward_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = "PLACED IN YOUR BAG. WILD SHINY ODDS ARE NOW TRIPLED (~1 IN 85)!"
		desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(desc_lbl, 7, Color(0.82, 0.88, 0.98))
		vbox.add_child(desc_lbl)

		var ok_btn := Button.new()
		ok_btn.text = "CLAIM REWARD"
		if _font:
			ok_btn.add_theme_font_override("font", _font)
		ok_btn.add_theme_font_size_override("font_size", 9)
		ok_btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.16, 0.19, 0.26), Color(0.55, 0.60, 0.70), 2, 5))
		ok_btn.add_theme_stylebox_override("hover", _make_box_style(Color(0.22, 0.28, 0.40), Color(1.0, 0.86, 0.30), 2, 5))
		ok_btn.add_theme_stylebox_override("focus", _make_box_style(Color(0.22, 0.28, 0.40), Color(1.0, 0.86, 0.30), 2, 5))
		ok_btn.pressed.connect(func() -> void: finished.emit())
		vbox.add_child(ok_btn)
		ok_btn.grab_focus()

	func _make_box_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
		var style := StyleBoxFlat.new()
		style.bg_color = bg
		style.border_color = border
		style.anti_aliasing = false
		style.set_border_width_all(border_w)
		style.set_content_margin_all(pad)
		return style

	func _style_label(lbl: Label, size: int, color: Color) -> void:
		if _font:
			lbl.add_theme_font_override("font", _font)
		lbl.add_theme_font_size_override("font_size", size)
		lbl.add_theme_color_override("font_color", color)
