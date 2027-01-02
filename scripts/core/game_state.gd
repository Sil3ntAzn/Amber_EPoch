extends Node

const TrioSkills := preload("res://systems/trio_skills.gd")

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
signal move_learn_banner_requested(party_index: int, move_id: String, auto_equipped: bool, banner_text: String)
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
signal anomaly_dex_updated(catalog_id: String, entry: Dictionary)
signal anomaly_trophy_unlocked(catalog_id: String, plaque: Dictionary)
signal eclipse_purified(party_index: int, creature: Dictionary)
signal shiny_rolled(species_id: String, pity_before_reset: int)
signal shiny_charm_unlocked(unlock_path: String)
signal overworld_shiny_persisted(uid: String, record: Dictionary)
signal overworld_shiny_resolved(uid: String, outcome: String)
signal catch_combo_changed(species_id: String, count: int, broke_previous: bool)
signal mass_outbreak_changed(outbreak: Dictionary, announcement: String)
signal field_hunting_effect_changed(kind: String, steps_remaining: int, notice: String)
signal alpha_loot_awarded(item_id: String, quantity: int)
signal pokerus_contracted(party_index: int, species_id: String)
signal pokerus_spread(from_index: int, to_index: int)
signal pokerus_day_rollover(cured_indices: Array[int])
signal bicycle_obtained
signal bicycle_state_changed(is_riding: bool)
signal party_evs_changed(party_index: int, evs: Dictionary)
signal story_flag_changed(key: String, value: Variant)
signal story_act_advanced(new_act: int)
signal legendary_state_changed(fossil_id: String, new_state: String)
signal fossil_revived(fossil_item_id: String, creature: Dictionary, destination: String)
signal zone_visited(zone_id: String)
signal current_zone_changed(zone_id: String)
signal roamer_moved(new_zone_id: String)
signal apex_trial_cleared(trial_id: String, emblem_name: String, new_level_cap: int)
signal party_level_cap_reached(party_index: int, level_cap: int)
signal trainer_defeated(trainer_id: String)
signal superboss_cleared(trainer_key: String, payout: Dictionary)
signal triple_boss_defeated(fusion_id: String, boss_meta: Dictionary)
signal pickup_collected(pickup_id: String, item_id: String, quantity: int)
signal tm_obtained(tm_id: String, code: String, move_name: String, source_tag: String)
signal relic_obtained(relic_id: String, display_name: String, source_tag: String)
signal relic_shards_changed(new_shards: int)
signal berry_tree_changed(tree_id: String, is_ripe: bool)
signal berry_plot_changed(plot_id: String, stage: int, is_watered: bool)
signal berry_harvested(plot_id: String, berry_id: String, quantity: int, was_watered: bool)
signal botany_item_crafted(item_id: String, quantity: int)
signal battle_completed_detail(outcome: String, battle_context: Dictionary)
signal pause_menu_visibility_changed(is_open: bool)
signal registered_key_item_changed(item_id: String)
signal overworld_poison_tick(party_index: int, display_name: String, new_hp: int, cured_at_one_hp: bool)
signal berry_ambush_resolved(plot_id: String, won: bool, kept_berries: int, bonus_berry_id: String)
signal honey_tree_changed(tree_id: String, state: int)
signal rare_sap_dropped(source_id: String, quantity: int)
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
const SAVE_SLOT_COUNT: int = 4
const SAVE_PATH: String = "user://save_slot_0.json"
const AUTOSAVE_PATH: String = "user://autosave.json"
const AUTOSAVE_SLOT_INDEX: int = -2
const ACTIVE_SAVE_SLOT_PATH: String = "user://active_save_slot.txt"
const LEGACY_SAVE_PATH: String = "user://amber_epoch_game_state.json"
const CITADEL_COUNCILOR_IDS: Array[String] = ["kaelen", "lyra", "vance", "petra"]
const PRESERVE_ERAS: Array[String] = ["Triassic", "Jurassic", "Cretaceous"]
const PRESERVE_WEATHERS: Array[String] = ["clear", "sun", "rain", "sandstorm"]
const PRESERVE_SHINY_MULT: float = 1.0
const GROTTO_REGEN_STEPS: int = 256
const GROTTO_REGEN_CHANCE: float = 0.25
const MAX_GAME_TOKENS: int = 99999
const MIN_AMBER_FLIP_LEVEL: int = 1
const MAX_AMBER_FLIP_LEVEL: int = 8
const MAX_SAVED_EXPEDITION_ROUTES: int = 3
const EXPEDITION_SHINY_ODDS_BASE: int = 4096
const EXPEDITION_SHINY_ODDS_CHARM: int = 1365
const GROTTO_POSTGAME_REGEN_CHANCE: float = 0.45
const GROTTO_SHINY_MULT: float = 1.0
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
	"galehook": ["technician", "rock_head"],
	"tuftalon": ["technician", "rock_head"],
	"kilncoil": ["sturdy", "flash_fire"],
	"cindlet": ["sturdy", "flash_fire"],
	"mantalume": ["volt_absorb", "water_absorb"],
	"glimray": ["volt_absorb", "water_absorb"],
	"audino": ["regenerator"],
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
	"microrapt":         ["overgrow", "technician"],
	"trilobug":          ["sturdy", "amber_carapace"],
	"archaoplume":       ["moxie", "sniper"],
	"sapshell":          ["amber_carapace", "rough_skin"],
	"amberglow":         ["compound_eyes"],
	"nectaraptor":       ["sharpness"],
	"resinmaw":          ["strong_jaw"],
	"cycadwing":         ["speed_boost"],
	"gildodon":          ["amber_aegis"],
	"ashenmaw":          ["ash_veil"],
	"monsoodon":         ["swift_swim"],
	"fulgurops":         ["lightning_rod"],
	"nautilore":         ["amber_carapace", "swift_swim"],
	"thalassor":         ["swift_swim", "water_absorb"],
	"quetzalquaza":      ["delta_stream"],
	"calderex":          ["magma_mantle", "drought"],
	"aurevoir":          ["synchronize", "pixilate"],
	"chicxulith":        ["impact_horizon", "pressure"],
	"gondwaroot":        ["primeval_renewal", "grassy_surge"],
	"voltaeryx":         ["conduit_overclock", "lightning_rod"],
	"tarwraith":         ["boiling_pitch", "cursed_body"],
	"glaciomast":        ["abyssal_chill", "ice_body"],
	"solatitan":         ["amber_stasis", "drought"],
	"aetheronyx":        ["sharpness", "inner_focus"],
	"chronofossil":      ["amber_stasis", "multiscale"],
	"ambershell":        ["amber_carapace", "magic_bounce"],
	"ankylosteel":       ["sturdy", "solid_rock"],
	"pyroraptor":        ["blaze", "tough_claws"],
	"rexolith":          ["apex_predator", "sand_stream"],
	"triceroot":         ["cycad_bloom", "overgrow"],
	"voltraptor":        ["quick_feet", "lightning_rod"],
}

const SPECIES_HIDDEN_ABILITIES: Dictionary = {
	"galehook": "moxie",
	"tuftalon": "moxie",
	"kilncoil": "rock_head",
	"cindlet": "rock_head",
	"mantalume": "lightning_rod",
	"glimray": "lightning_rod",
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
	"microrapt":         "infiltrator",
	"trilobug":          "skill_link",
	"archaoplume":       "grassy_surge",
	"sapshell":          "regenerator",
	"amberglow":         "static_sap",
	"nectaraptor":       "sweet_scent",
	"resinmaw":          "solid_amber",
	"cycadwing":         "tinted_lens",
	"gildodon":          "sturdy",
	"ashenmaw":          "flash_fire",
	"monsoodon":         "storm_sail",
	"fulgurops":         "amber_conduit",
	"nautilore":         "sturdy",
	"thalassor":         "storm_drain",
	"quetzalquaza":      "delta_stream",
	"calderex":          "desolate_land",
	"aurevoir":          "magic_bounce",
	"chicxulith":        "mold_breaker",
	"gondwaroot":        "solid_rock",
	"voltaeryx":         "gale_wings",
	"tarwraith":         "corrosion",
	"glaciomast":        "snow_warning",
	"solatitan":         "serene_grace",
	"aetheronyx":        "adaptability",
	"chronofossil":      "heart_of_the_accord",
	"ambershell":        "regenerator",
	"ankylosteel":       "sand_force",
	"pyroraptor":        "drought",
	"rexolith":          "sheer_force",
	"triceroot":         "grassy_surge",
	"voltraptor":        "speed_boost",
}

# Legacy display names are migrated only when the user never chose a nickname.
const OLD_JURASSIC_NAMES := {
	"tidalyx": "Tidalyx",
	"verdalo": "Verdalo",
	"tricerock": "Tricerock",
	"archaoplume": "Archaoplume",
	"cycadwing": "Cycadwing",
	"gondwaroot": "Gondwaroot",
	"zephyrodon": "Zephyrodon",
	"glaciopleur": "Glaciopleur",
	"aetherwing": "Aetherwing",
}

const SPECIES_ERA_MAP: Dictionary = {
	"galehook": "Cretaceous",
	"tuftalon": "Cretaceous",
	"kilncoil": "Triassic",
	"cindlet": "Triassic",
	"mantalume": "Jurassic",
	"glimray": "Jurassic",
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
	"microrapt":         "Triassic",
	"trilobug":          "Triassic",
	"archaoplume":       "Jurassic",
	"sapshell":          "Jurassic",
	"amberglow":         "Triassic",
	"nectaraptor":       "Triassic",
	"resinmaw":          "Jurassic",
	"cycadwing":         "Jurassic",
	"gildodon":          "Cretaceous",
	"ashenmaw":          "Triassic",
	"monsoodon":         "Jurassic",
	"fulgurops":         "Cretaceous",
	"nautilore":         "Triassic",
	"quetzalquaza":      "Cretaceous",
	"thalassor":         "Triassic",
	"calderex":          "Cretaceous",
	"aurevoir":          "Cretaceous",
	"chicxulith":        "Zero Stratum",
	"gondwaroot":        "Jurassic",
	"voltaeryx":         "Triassic",
	"tarwraith":         "Cretaceous",
	"glaciomast":        "Cretaceous",
	"solatitan":         "Triassic",
	"aetheronyx":        "Cretaceous",
	"chronofossil":      "Zero Stratum",
	"ambershell":        "Cretaceous",
	"ankylosteel":       "Cretaceous",
	"pyroraptor":        "Cretaceous",
	"rexolith":          "Cretaceous",
	"triceroot":         "Cretaceous",
	"voltraptor":        "Cretaceous",
}

const ABILITY_DESCRIPTIONS: Dictionary = {
	"bone_memory": "At half HP or less, physical moves deal 25% more damage.",
	"nestmates": "Grass, Water and Fire moves deal 15% more damage.",
	"crosswind": "Flying attacks gain a same-type bonus. Electric attacks deal 15% more damage.",
	"fire_brigade": "Take 30% less damage from Fire and Water.",
	"keystone": "Take 35% less damage at full HP. Stat drops are blocked.",
	"second_spring": "Recover 8% of damage dealt by draining attacks as extra HP.",
	"test_flight": "Special attacks against a full-health foe deal 25% more damage.",
	"breakwater": "Take 25% less damage from super-effective attacks.",
	"lost_minute": "Deals 20% more damage to opponents with lowered Speed.",
	"banked_heat": "Ice and Fire attacks deal 25% more damage below half HP.",
	"seed_coat": "Take 25% less damage from Electric and Grass attacks.",
	"warm_burrow": "Resist Ice and Ground damage by 25%.",
	"mud_flats": "Ground moves get a same-type bonus.",
	"iron_bark": "Take 30% less damage at full HP.",
	"stage_fright": "Moves up to 60 power gain 35%.",
	"static_coat": "Electric and Water attacks deal 15% more damage.",
	"shell_bed": "Take 30% less damage from contact moves.",
	"heavy_steps": "Contact moves are 15% stronger.",
	"bell_choir": "Super-effective attacks deal 15% more damage.",
	"blaze":          "Powers up Fire-type attacks in a pinch when HP drops below 33%.",
	"torrent":        "Powers up Water-type attacks in a pinch when HP drops below 33%.",
	"overgrow":       "Powers up Grass-type attacks in a pinch when HP drops below 33%.",
	"drought":        "Summons harsh sunlight on switch-in, boosting Fire moves and weakening Water.",
	"drizzle":        "Summons heavy rain on switch-in, boosting Water moves and weakening Fire.",
	"grassy_surge":   "Generates Grassy Terrain on switch-in, healing grounded allies over time.",
	"electric_surge": "Generates Electric Terrain on switch-in, powering up Electric moves.",
	"magic_guard":    "Prevents damage from hazards, status, contact effects, and ordinary recoil. Struggle still costs HP.",
	"swift_swim":     "Boosts Speed and arena stride significantly during Rain weather.",
	"sand_rush":      "Boosts Speed and grants Sandstorm immunity during Sandstorm weather.",
	"skill_link":     "Variable multi-hit moves always deliver their maximum number of strikes.",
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
	"speed_boost":       "Raises Speed by one stage every six seconds in the action arena or after each full turn on the field in Classic battles.",
	"disguise":          "Blocks the first incoming attack per battle before the shroud breaks.",
	"magma_mantle":        "Summons harsh sunlight on entry, softens super-effective and Water hits by 25%, and may burn melee foes.",
	"thermal_updraft":     "Boosts arena mobility by 20%, trims Flying/Dragon cooldowns by 15%, and empowers strikes after dodging.",
	"apex_carapace":       "Hardened bronze plates cut the first hit by 35% with +1 Atk, while contact attacks deal +20% and pierce screens.",
	"abyssal_chill":       "Summons Snowscape on entry, softens super-effective hits by 20%, and chills foes' Speed on Ice/Water impact.",
	"ash_squall_hunter":   "Every 8.0s, ambush dodges or Electric/Dark strikes deal +30% damage and shave 1.2s off active cooldowns.",
	"boiling_pitch":       "Melee attackers take 1/8 HP tar recoil, lose Speed, and risk Poison; deals +15% to slowed or poisoned foes.",
	"primeval_renewal":    "Generates Grassy Terrain on entry and restores 7% max HP every 5s in battle (plus 20% on switch-out).",
	"carved_bastion":      "Blocks stat drops, cuts super-effective damage by 25%, and fortifies Def/HP/PRML on Perfect Parry.",
	"geyser_resonance":    "Attacks never miss, gain +1 Crit stage, and Special hits shave 15% off active move cooldowns.",
	"ossuary_echo":        "Grants Ground immunity, echoes 10% spectral damage with Sp.Def -1 when struck, and hits weakened foes for +20%.",
	"amber_stasis":        "Once per battle, encases a fatal blow in golden stasis to survive at 1 HP with brief invulnerability and reflects hazards.",
	"impact_horizon":      "Shreds enemy defenses on entry, ignores defender abilities, and boosts super-effective strikes by 25%.",
	"heart_of_the_accord": "Clears ally hazards on entry, accelerates PRML charge by 20%, blocks stat drops, boosts STAB to 1.75x, and cuts SE damage by 20%.",
	"tao_equilibrium":     "Grants STAB on Fire and Electric moves, ignores opposing defensive abilities, and boosts Glaciate, Blue Flare, and Bolt Strike by 15%.",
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
	"compound_eyes":     "Boosts projectile and attack accuracy by +30%.",
	"static_sap":        "30% chance to Paralyze and slow (-1 Speed) foes making direct contact.",
	"sharpness":         "Powers up slicing and claw attacks by +30%.",
	"sweet_scent":       "Lowers foe evasion and boosts Critical Hit stage by +1.",
	"strong_jaw":        "Powers up biting and jaw attacks by +35%.",
	"solid_amber":       "Reduces super-effective damage taken by 25%.",
	"tinted_lens":       "Not-very-effective attacks deal neutral (2x boosted) damage.",
	"amber_aegis":       "Halves incoming damage taken while at full HP.",
	"ash_veil":          "Reduces enemy projectile tracking and accuracy by 20% during Volcanic Ashfall.",
	"storm_sail":        "Restores 8% max HP every 5s during Tropical Rain.",
	"amber_conduit":     "Shielding with Protect, Reflect, or Light Screen reflects 25% of incoming damage back as an Electric shock.",
	"protosynthesis":    "Boosts the creature's highest stat by 30% (or +25% Speed / -20% CD) in Harsh Sun or with Booster Energy.",
	"gluttony":          "Triggers pinch-heal Berries early once HP drops to 50% or below.",
	"thick_fat":         "Halves incoming Fire- and Ice-type attack damage.",
	"fluffy":            "Halves damage taken from direct contact attacks, but doubles incoming Fire-type damage.",
	"friend_guard":      "Reduces damage taken by active allies by 25%.",
	"water_veil":        "Prevents the creature from being afflicted with Burn.",
	"cute_charm":        "30% chance on contact to charm melee attackers and lower their Attack by -1 stage.",
	"pickup":            "Scavenges items after winning battles (25% chance) and recovers 15% HP in battle after foes consume a Berry.",
	"synapse_link":      "Boosts accuracy by 20% and grants Flinch & Confusion immunity to the bearer and allied Bug-types.",
	"swarm_schooling":   "While above 25% HP, deals +35% damage and reduces incoming damage by 20% in cohesive swarm formation.",
	"desolate_land":     "Summons Extremely Harsh Sunlight on entry, evaporating incoming Water attacks and blocking weather overrides.",
	"primordial_sea":    "Summons a Heavy Deluge on entry, fizzling out incoming Fire attacks and blocking weather overrides.",
	"delta_stream":      "Summons Mysterious Air Currents on entry, removing Flying-type weaknesses and clearing harsh weather.",
	"multitype":         "Shifts the creature's type and Judgment element to match any held Elemental Plate.",
	"neuroforce":        "Powers up Super-Effective attacks by an additional 25%.",
	"power_construct":   "Assembles dormant Zygarde Cells into Complete Forme upon dropping below 50% HP.",
	"turboblaze":        "Moves ignore opposing defensive abilities such as Sturdy, Levitate, and Multiscale.",
	"teravolt":          "Moves ignore opposing defensive abilities such as Sturdy, Levitate, and Multiscale.",
	"prism_armor":       "Refracts incoming Super-Effective attacks, reducing their damage by 25%.",
	"full_metal_body":   "Prevents opposing abilities and moves from lowering the creature's stats.",
	"shadow_shield":     "Halves incoming damage taken while at full HP.",
	"as_one_ice":        "Blocks opposing berries and raises Attack by one stage on KO.",
	"as_one_shadow":     "Blocks opposing berries and raises Sp. Atk by one stage on KO.",
	"serene_grace":      "Doubles the probability of secondary status, stat-drop, and flinch effects on attacks.",
	"magician":          "Channels arcane sleight-of-hand to boost all outgoing attack damage by 10%.",
	"contrary":          "Inverts all stat stage changes—stat drops become boosts and boosts become drops.",
	"pressure":          "Increases enemy move cooldowns by 15% in the action arena. Moves that target this creature cost 1 extra PP in Classic battles.",
	"battle_armor":      "Hardened plating completely prevents incoming Critical Hits.",
	"shell_armor":       "Reinforced shell completely prevents incoming Critical Hits.",
	"super_luck":        "Heightens fortune, raising Critical Hit stage by +1.",
	"anger_point":       "Receiving a Critical Hit maximizes Attack to +6 stages immediately.",
	"white_smoke":       "Protective mist prevents opposing abilities and moves from lowering stats.",
	"hyper_cutter":      "Keeps Attack from being lowered by Intimidate or enemy debuffs.",
	"own_tempo":         "Prevents Confusion and blocks Intimidate Attack drops.",
	"scrappy":           "Blocks Intimidate and allows Normal- and Fighting-type moves to hit Ghost-types neutrally.",
	"overcoat":          "Protects from Sandstorm/Hail damage and blocks powder and spore moves.",
	"quark_drive":       "Boosts the creature's highest stat by 30% (or +25% Speed / -20% CD) in Electric Terrain or with Booster Energy.",
	"swarm":             "Powers up Bug-type attacks by 50% in a pinch when HP drops below 33%.",
	"corrosion":         "Allows Poison attacks and Toxic status to corrode straight through Steel- and Poison-type immunities.",
	"gale_wings":        "While at full HP, Flying-type moves gain +1 priority and 35% faster cooldown recovery.",
	"guts":              "Boosts Physical Attack by 50% while afflicted with a status condition and ignores Burn's Attack drop.",
	"ice_body":          "Grants Hail immunity and gradually restores 1/16 max HP during Snowscape.",
	"iron_fist":         "Powers up punching moves by 20%.",
	"poison_point":      "30% chance to Poison attackers making direct contact.",
	"merciless":         "Attacks against Poisoned or Badly Poisoned targets always land a Critical Hit.",
	"sand_force":        "Grants Sandstorm immunity and boosts Rock-, Ground-, and Steel-type moves by 30% in Sandstorm.",
	"aerilate":          "Converts Normal-type attacks into Flying-type moves with a 20% power boost.",
	"pixilate":          "Converts Normal-type attacks into Fairy-type moves with a 20% power boost.",
	"synchronize":       "Mirrors Burn, Poison, or Paralysis inflicted by an opponent straight back onto them.",
	"solid_rock":        "Reduces incoming Super-Effective attack damage by 25%.",
	"filter":            "Reduces incoming Super-Effective attack damage by 25%.",
	"cursed_body":       "30% chance when hit to disrupt the attacker's move, adding +2.5s cooldown.",
	"quick_feet":        "Boosts Speed by 35% and trims cooldowns by 25% while statused, ignoring Paralysis slowdown.",
	"cycad_bloom":       "Restores 1/16 max HP periodically and boosts Grass-type moves by 20% in Sun or Grassy Terrain.",
	"rks_system":        "Shifts type and Multi-Attack element to match held Memories/Plates, granting a 20% type boost.",
	"soul_heart":        "Raises Sp. Atk by one stage whenever another active creature faints.",
	"chilling_neigh":    "Lets out a chilling cry on KO, raising Attack by +1 stage.",
	"grim_neigh":        "Lets out a terrifying cry on KO, raising Sp. Atk by +1 stage.",
	"victory_star":      "Inspires precision and power, boosting Accuracy and damage by 10%.",
	"unseen_fist":       "Direct contact moves pierce right through Protect, Detect, and defensive screens.",
	"hydration":         "Automatically cures any active status condition during Rain weather.",
	"sticky_hold":       "Grips the creature's held item tightly, preventing Knock Off from removing it.",
	"unburden":          "Consuming or losing a held item boosts Speed by 35% and trims cooldowns by 25% until switch-out.",
	"toxic_chain":       "30% chance on any damaging hit to afflict the target with Badly Poisoned.",
	"poison_puppeteer":  "Attacks against Poisoned foes shatter Sp. Def by -1 stage and inflict 6% bonus venom chip.",
	"effect_spore":      "30% chance on contact to afflict melee attackers with Poison, Paralysis, or Sleep.",
	"justified":         "Being struck by a Dark-type attack raises Attack by +1 stage.",
	"shed_skin":         "33% chance every 5s while statused to shed skin and cure the status condition.",
	"run_away":          "Boosts arena mobility by 15% and guarantees smooth escapes from wild encounters.",
	"magnet_pull":       "Traps opposing Steel-type battlers in the arena, preventing manual switches.",
	"berserk":           "Dropping below 50% HP triggers a rage surge, raising Sp. Atk by +1 stage.",
	"frisk":             "Reveals the opposing battler's held item upon switching in.",
	"guard_dog":         "Blocks forced switches and turns opposing Intimidate into an Attack +1 boost.",
	"leaf_guard":        "Prevents status conditions during Harsh Sunlight.",
	"aura_break":        "Inverts ambient auras, reducing incoming Dark- and Fairy-type attack damage by 25%.",
	"rivalry":           "Deals +15% bonus damage against opponents sharing at least one type.",
	"hustle":            "Boosts Physical Attack by 50% in exchange for 20% lower move accuracy.",
	"reckless":          "Powers up recoil attacks by 20%.",
	"unnerve":           "Intimidates opponents so they cannot consume held Berries in battle.",
	"weak_armor":        "Taking a Physical hit lowers Defense by -1 stage but sharply boosts Speed by +2 stages.",
	"mega_launcher":     "Powers up Pulse and Aura moves like Water Pulse, Dark Pulse, Dragon Pulse, and Aura Sphere by 50%.",
	"parental_bond":     "Parent and child attack together in unison, adding a follow-up strike for +25% total attack damage.",
	"refrigerate":       "Turns Normal-type attacks into Ice-type moves and boosts their power by 20%.",
	"solar_power":       "Boosts Special Attack by 50% during Harsh Sunlight or Volcanic Heat.",
	"steadfast":         "Boosts Speed by +1 stage whenever the creature flinches.",
	"insomnia":          "Grants complete immunity to the Sleep status condition.",
	"trace":             "Copies an opposing creature's Ability upon switching in or Mega Evolving.",
}

const HIDDEN_GROTTO_TABLES: Dictionary = {
	"grotto_triassic_ridge": {
		"display_name": "Triassic Ridge Hollow",
		"era": "Triassic",
		"habitat_id": "basalt_caldera",
		"level_range": Vector2i(14, 22),
		"rare_creatures": [
			{ "species_id": "velorix",  "weight": 45, "guaranteed_hidden_ability": true, "hidden_ability": "infiltrator", "bonus_egg_or_tutor_move": "dragon_dance" },
			{ "species_id": "ankylith", "weight": 35, "guaranteed_hidden_ability": true, "hidden_ability": "sand_rush",   "bonus_egg_or_tutor_move": "stealth_rock" },
			{ "species_id": "trilobug", "weight": 20, "guaranteed_hidden_ability": true, "hidden_ability": "skill_link",  "bonus_egg_or_tutor_move": "rock_blast" },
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
	"grotto_fusion_verdant_hollow": {
		"display_name": "Verdant Hollow Post-Game Grotto",
		"era": "Jurassic",
		"habitat_id": "sunlit_canopy",
		"level_range": Vector2i(72, 82),
		"rare_creatures": [
			{ "species_id": "cycadwing",  "weight": 40, "guaranteed_hidden_ability": true, "hidden_ability": "grassy_surge", "bonus_egg_or_tutor_move": "hurricane" },
			{ "species_id": "spinosurge", "weight": 35, "guaranteed_hidden_ability": true, "hidden_ability": "swift_swim", "bonus_egg_or_tutor_move": "hydro_pump" },
			{ "species_id": "amberglow",  "weight": 25, "guaranteed_hidden_ability": true, "hidden_ability": "magic_guard", "bonus_egg_or_tutor_move": "moonblast" },
		],
		"visible_items": [
			{ "item_id": "resonance_amp",     "weight": 30, "kind": "relic" },
			{ "item_id": "storm_wing_fossil", "weight": 25, "kind": "fossil" },
			{ "item_id": "calcium",           "weight": 25, "kind": "vitamin" },
			{ "item_id": "lum_amber_berry",   "weight": 20, "kind": "berry" },
		],
		"hidden_items": [
			{ "item_id": "primal_fang",           "weight": 30, "kind": "relic" },
			{ "item_id": "tectonic_plate_fossil", "weight": 25, "kind": "fossil" },
			{ "item_id": "carbos",                "weight": 25, "kind": "vitamin" },
			{ "item_id": "swift_salac_berry",     "weight": 20, "kind": "berry" },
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
const BASE_SHINY_ODDS: int = 4096
const BOOSTED_SHINY_ODDS: int = 4096
const CHARM_BASE_SHINY_ODDS: int = 1365
const CHARM_BOOSTED_SHINY_ODDS: int = 1365
const SHINY_BASE_ODDS: int = 4096
const SHINY_CHARM_EXTRA_ROLLS: int = 2
const SHINY_PITY_RAMP_START: int = 0
const SHINY_PITY_GUARANTEE: int = 0
const CHARM_SHINY_PITY_RAMP_START: int = 0
const CHARM_SHINY_PITY_GUARANTEE: int = 0
const LEGENDARY_SHINY_PITY_RAMP_START: int = 1024
const LEGENDARY_SHINY_PITY_GUARANTEE: int = 2048
const CHARM_LEGENDARY_SHINY_PITY_RAMP_START: int = 512
const CHARM_LEGENDARY_SHINY_PITY_GUARANTEE: int = 1024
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
	"galehook": {"spd": 2},
	"tuftalon": {"spd": 1},
	"kilncoil": {"def": 2},
	"cindlet": {"def": 1},
	"mantalume": {"sp_atk": 2},
	"glimray": {"sp_atk": 1},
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
	"microrapt":         { "spd": 1, "atk": 1 },
	"trilobug":          { "def": 2 },
	"archaoplume":       { "atk": 1, "spd": 1 },
	"sapshell":          { "def": 1, "sp_def": 1 },
	"amberglow":         { "sp_atk": 1, "spd": 1 },
	"nectaraptor":       { "atk": 2 },
	"resinmaw":          { "atk": 1, "def": 1 },
	"cycadwing":         { "spd": 2 },
	"gildodon":          { "hp": 2, "sp_def": 1 },
	"ashenmaw":          { "sp_atk": 2 },
	"monsoodon":         { "atk": 2 },
	"fulgurops":         { "def": 2, "atk": 1 },
	"quetzalquaza":      { "atk": 2, "sp_atk": 1 },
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
		"base_stats": { "hp": 48, "atk": 56, "def": 43, "sp_atk": 69, "sp_def": 45, "spd": 69 },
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
		"base_stats": { "hp": 60, "atk": 48, "def": 50, "sp_atk": 61, "sp_def": 65, "spd": 46 },
		"blurb": "Glides across ancient tidepools using translucent, ribbon-like fins.",
	},
	{
		"id": "tidalyx",
		"dex_no": 4,
		"name": "Mosurge",
		"types": ["Water"],
		"base_stats": { "hp": 82, "atk": 72, "def": 80, "sp_atk": 86, "sp_def": 82, "spd": 66 },
		"blurb": "It carves a wake in the shape of a crescent. Divers follow the quiet water inside the curve to get home.",
	},
	{
		"id": "cycylo",
		"dex_no": 5,
		"name": "Cycylo",
		"types": ["Grass"],
		"base_stats": { "hp": 61, "atk": 62, "def": 68, "sp_atk": 45, "sp_def": 52, "spd": 42 },
		"blurb": "Basks in fern canopies, storing sunlight inside its armored leaf frill.",
	},
	{
		"id": "verdalo",
		"dex_no": 6,
		"name": "Frillfern",
		"types": ["Grass"],
		"base_stats": { "hp": 85, "atk": 82, "def": 84, "sp_atk": 74, "sp_def": 78, "spd": 65 },
		"blurb": "It folds its frill over sleeping hatchlings when it rains. Each new leaf records a wet season.",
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
		"blurb": "Before a storm it folds one wing to earth the charge. Pilots copied the black tips for their lightning rods.",
	},
	{
		"id": "tricerock",
		"dex_no": 10,
		"name": "Basaltrike",
		"types": ["Rock", "Steel"],
		"base_stats": { "hp": 92, "atk": 102, "def": 112, "sp_atk": 52, "sp_def": 78, "spd": 54 },
		"blurb": "When it lowers its crown, its plates fit together like the basalt columns of Ochre Town. Masons study the seams.",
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
	{
		"id": "microrapt",
		"dex_no": 16,
		"name": "Microrapt",
		"types": ["Grass", "Flying"],
		"base_stats": { "hp": 58, "atk": 78, "def": 52, "sp_atk": 62, "sp_def": 54, "spd": 96 },
		"blurb": "Canopy-dwelling feathered raptor that glides silently between Berry Tree crowns to guard ripe fruit.",
	},
	{
		"id": "trilobug",
		"dex_no": 17,
		"name": "Trilobug",
		"types": ["Bug", "Rock"],
		"base_stats": { "hp": 68, "atk": 76, "def": 104, "sp_atk": 44, "sp_def": 66, "spd": 48 },
		"blurb": "Armored canopy beetle plated in fossilized shale. Drops from shaken Berry Trees like a boulder.",
	},
	{
		"id": "archaoplume",
		"dex_no": 18,
		"name": "Quillark",
		"types": ["Flying", "Grass"],
		"base_stats": { "hp": 74, "atk": 96, "def": 66, "sp_atk": 78, "sp_def": 68, "spd": 108 },
		"blurb": "It can whistle every note a kettle makes. An entire watch station once stopped for tea six times in a morning.",
	},
	{
		"id": "sapshell",
		"dex_no": 19,
		"name": "Sapshell",
		"types": ["Bug", "Poison"],
		"base_stats": { "hp": 84, "atk": 72, "def": 98, "sp_atk": 78, "sp_def": 92, "spd": 54 },
		"blurb": "A drop of sap hardens around its back each winter. The bright spiral warns hungry birds of the poison underneath.",
	},
	{
		"id": "amberglow",
		"dex_no": 20,
		"name": "Amberglow",
		"types": ["Bug", "Electric"],
		"base_stats": { "hp": 62, "atk": 55, "def": 60, "sp_atk": 108, "sp_def": 75, "spd": 105 },
		"blurb": "Bioluminescent prehistoric firefly-wasp lured solely by Sweet Amber-Honey slathered on golden conifers.",
	},
	{
		"id": "nectaraptor",
		"dex_no": 21,
		"name": "Nectaraptor",
		"types": ["Bug", "Dragon"],
		"base_stats": { "hp": 72, "atk": 112, "def": 74, "sp_atk": 65, "sp_def": 67, "spd": 100 },
		"blurb": "Amber-crested arboreal predator that scales golden Honey Trees in search of crystallized sap.",
	},
	{
		"id": "resinmaw",
		"dex_no": 22,
		"name": "Resinmaw",
		"types": ["Rock", "Bug"],
		"base_stats": { "hp": 85, "atk": 118, "def": 115, "sp_atk": 45, "sp_def": 72, "spd": 70 },
		"blurb": "It tests a piece of amber by tapping it twice. It will split a boulder for a meal and spare a fossil with an egg inside.",
	},
	{
		"id": "cycadwing",
		"dex_no": 23,
		"name": "Frondart",
		"types": ["Bug", "Flying"],
		"base_stats": { "hp": 70, "atk": 78, "def": 68, "sp_atk": 102, "sp_def": 65, "spd": 112 },
		"blurb": "Its wings look like four leaves caught in a breeze. The giveaway is that it can dart straight into the wind.",
	},
	{
		"id": "gildodon",
		"dex_no": 24,
		"name": "Gildodon",
		"types": ["Rock", "Fairy"],
		"base_stats": { "hp": 105, "atk": 108, "def": 112, "sp_atk": 70, "sp_def": 95, "spd": 50 },
		"blurb": "Ultra-rare golden-amber baby sauropod armored in radiant crystallized sap. Treasures Lum-Amber Berries.",
	},
	{
		"id": "ashenmaw",
		"dex_no": 25,
		"name": "Ashenmaw",
		"types": ["Fire", "Ghost"],
		"base_stats": { "hp": 78, "atk": 95, "def": 72, "sp_atk": 115, "sp_def": 75, "spd": 85 },
		"blurb": "Spectral gorgonopsid of drifting volcanic ash. Emerges exclusively during Volcanic Ashfall to stalk prey through ember-haze.",
	},
	{
		"id": "monsoodon",
		"dex_no": 26,
		"name": "Monsoodon",
		"types": ["Water", "Dragon"],
		"base_stats": { "hp": 98, "atk": 112, "def": 88, "sp_atk": 92, "sp_def": 80, "spd": 65 },
		"blurb": "Rainwater fills the chambers of its sail. When a storm breaks, the whole marsh hums in tune.",
	},
	{
		"id": "fulgurops",
		"dex_no": 27,
		"name": "Fulgurops",
		"types": ["Electric", "Steel"],
		"base_stats": { "hp": 95, "atk": 118, "def": 122, "sp_atk": 75, "sp_def": 85, "spd": 50 },
		"blurb": "Riveted bronze-and-steel ceratopsian whose amber-crested frill harvests lightning. Charges across the plains only in Amber Storms.",
	},
	{
		"id": "quetzalquaza",
		"dex_no": 28,
		"name": "Quetzalquaza",
		"types": ["Dragon", "Flying"],
		"base_stats": { "hp": 110, "atk": 145, "def": 95, "sp_atk": 145, "sp_def": 95, "spd": 110 },
		"blurb": "The wind bells on Cycadia’s Solar Stair go quiet just before it lands. Old ash beds hold the prints of its feathers, each longer than a canoe.",
	},
]

const SPECIES_BASE_DATA: Dictionary = {
	"galehook": {
		"display_name": "Galehook", "types": ["Rock", "Flying"],
		"base_stats": {"hp": 75, "atk": 112, "def": 77, "sp_atk": 60, "sp_def": 71, "spd": 115},
	},
	"tuftalon": {
		"display_name": "Tuftalon", "types": ["Rock", "Flying"],
		"base_stats": {"hp": 48, "atk": 68, "def": 46, "sp_atk": 35, "sp_def": 47, "spd": 75},
	},
	"kilncoil": {
		"display_name": "Kilncoil", "types": ["Rock", "Fire"],
		"base_stats": {"hp": 84, "atk": 80, "def": 124, "sp_atk": 99, "sp_def": 85, "spd": 32},
	},
	"cindlet": {
		"display_name": "Cindlet", "types": ["Rock", "Fire"],
		"base_stats": {"hp": 52, "atk": 50, "def": 82, "sp_atk": 55, "sp_def": 49, "spd": 25},
	},
	"mantalume": {
		"display_name": "Mantalume", "types": ["Water", "Electric"],
		"base_stats": {"hp": 86, "atk": 55, "def": 77, "sp_atk": 108, "sp_def": 91, "spd": 88},
	},
	"glimray": {
		"display_name": "Glimray", "types": ["Water", "Electric"],
		"base_stats": {"hp": 55, "atk": 36, "def": 46, "sp_atk": 69, "sp_def": 55, "spd": 59},
	},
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
		"display_name": "Mosurge",
		"types": ["Water"],
		"base_stats": { "hp": 82, "atk": 72, "def": 80, "sp_atk": 86, "sp_def": 82, "spd": 66 },
	},
	"cycylo": {
		"display_name": "Cycylo",
		"types": ["Grass"],
		"base_stats": { "hp": 58, "atk": 56, "def": 58, "sp_atk": 52, "sp_def": 54, "spd": 46 },
	},
	"verdalo": {
		"display_name": "Frillfern",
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
		"display_name": "Basaltrike",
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
	"microrapt": {
		"display_name": "Microrapt",
		"types": ["Grass", "Flying"],
		"base_stats": { "hp": 58, "atk": 78, "def": 52, "sp_atk": 62, "sp_def": 54, "spd": 96 },
	},
	"trilobug": {
		"display_name": "Trilobug",
		"types": ["Bug", "Rock"],
		"base_stats": { "hp": 68, "atk": 76, "def": 104, "sp_atk": 44, "sp_def": 66, "spd": 48 },
	},
	"archaoplume": {
		"display_name": "Quillark",
		"types": ["Flying", "Grass"],
		"base_stats": { "hp": 74, "atk": 96, "def": 66, "sp_atk": 78, "sp_def": 68, "spd": 108 },
	},
	"sapshell": {
		"display_name": "Sapshell",
		"types": ["Bug", "Poison"],
		"base_stats": { "hp": 84, "atk": 72, "def": 98, "sp_atk": 78, "sp_def": 92, "spd": 54 },
	},
	"amberglow": {
		"display_name": "Amberglow",
		"types": ["Bug", "Electric"],
		"base_stats": { "hp": 62, "atk": 55, "def": 60, "sp_atk": 108, "sp_def": 75, "spd": 105 },
	},
	"nectaraptor": {
		"display_name": "Nectaraptor",
		"types": ["Bug", "Dragon"],
		"base_stats": { "hp": 72, "atk": 112, "def": 74, "sp_atk": 65, "sp_def": 67, "spd": 100 },
	},
	"resinmaw": {
		"display_name": "Resinmaw",
		"types": ["Rock", "Bug"],
		"base_stats": { "hp": 85, "atk": 118, "def": 115, "sp_atk": 45, "sp_def": 72, "spd": 70 },
	},
	"cycadwing": {
		"display_name": "Frondart",
		"types": ["Bug", "Flying"],
		"base_stats": { "hp": 70, "atk": 78, "def": 68, "sp_atk": 102, "sp_def": 65, "spd": 112 },
	},
	"gildodon": {
		"display_name": "Gildodon",
		"types": ["Rock", "Fairy"],
		"base_stats": { "hp": 105, "atk": 108, "def": 112, "sp_atk": 70, "sp_def": 95, "spd": 50 },
	},
	"ashenmaw": {
		"display_name": "Ashenmaw",
		"types": ["Fire", "Ghost"],
		"base_stats": { "hp": 78, "atk": 95, "def": 72, "sp_atk": 115, "sp_def": 75, "spd": 85 },
	},
	"monsoodon": {
		"display_name": "Monsoodon",
		"types": ["Water", "Dragon"],
		"base_stats": { "hp": 98, "atk": 112, "def": 88, "sp_atk": 92, "sp_def": 80, "spd": 65 },
	},
	"fulgurops": {
		"display_name": "Fulgurops",
		"types": ["Electric", "Steel"],
		"base_stats": { "hp": 95, "atk": 118, "def": 122, "sp_atk": 75, "sp_def": 85, "spd": 50 },
	},
	"nautilore": {
		"display_name": "Nautilore",
		"types": ["Water", "Rock"],
		"base_stats": { "hp": 64, "atk": 56, "def": 88, "sp_atk": 76, "sp_def": 72, "spd": 44 },
	},
	"thalassor": {
		"display_name": "Thalassor",
		"types": ["Water"],
		"base_stats": { "hp": 66, "atk": 74, "def": 58, "sp_atk": 72, "sp_def": 62, "spd": 84 },
	},
	"audino": {
		"display_name": "Audino",
		"types": ["Normal"],
		"base_stats": { "hp": 103, "atk": 60, "def": 86, "sp_atk": 60, "sp_def": 86, "spd": 50 },
		"national_dex_id": 531,
	},
	"quetzalquaza": {
		"display_name": "Quetzalquaza",
		"types": ["Dragon", "Flying"],
		"base_stats": { "hp": 110, "atk": 145, "def": 95, "sp_atk": 145, "sp_def": 95, "spd": 110 },
		"is_legendary": true,
		"habitat": "Cycadia — Solar-Amber Ziggurat",
	},
	"calderex": {
		"display_name": "Calderex",
		"types": ["Fire", "Rock"],
		"base_stats": { "hp": 112, "atk": 150, "def": 136, "sp_atk": 100, "sp_def": 90, "spd": 92 },
		"is_legendary": true,
		"habitat": "Reversal Caldera Magma Core",
		"blurb": "Worshipped by the Caldera Wardens; every roar cracks basalt crust into rivers of glowing magma.",
	},
	"aurevoir": {
		"display_name": "Aurevoir",
		"types": ["Psychic", "Fairy"],
		"base_stats": { "hp": 96, "atk": 75, "def": 90, "sp_atk": 150, "sp_def": 154, "spd": 115 },
		"is_legendary": true,
		"habitat": "Heart of Epoch Amber Sanctum",
		"blurb": "The First Oracle who foresaw the Cretaceous Extinction and sealed Pangea Basin inside her golden amber barrier.",
	},
	"chicxulith": {
		"display_name": "Chicxulith",
		"types": ["Rock", "Dark"],
		"base_stats": { "hp": 125, "atk": 130, "def": 100, "sp_atk": 130, "sp_def": 95, "spd": 90 },
		"is_legendary": true,
		"habitat": "Giant Impact Chasm",
		"blurb": "The alien meteoric core buried beneath the Seventh Stratum; its crystalline fragments distort gravity.",
	},
	"gondwaroot": {
		"display_name": "Boughneck",
		"types": ["Grass", "Ground"],
		"base_stats": { "hp": 138, "atk": 122, "def": 130, "sp_atk": 105, "sp_def": 115, "spd": 60 },
		"is_legendary": true,
		"habitat": "Pledge Canopy Sacred Grove",
		"blurb": "A living continental rainforest sauropod whose footsteps sprout ancient cycads and towering ferns.",
	},
	"voltaeryx": {
		"display_name": "Voltaeryx",
		"types": ["Electric", "Flying"],
		"base_stats": { "hp": 84, "atk": 105, "def": 78, "sp_atk": 125, "sp_def": 82, "spd": 126 },
		"is_legendary": true,
		"habitat": "Charged Amber Cavern Apex",
		"blurb": "Storm-feathered herald that rides monsoon squalls above the fossil bridges at supersonic speed.",
	},
	"tarwraith": {
		"display_name": "Tarwraith",
		"types": ["Ghost", "Poison"],
		"base_stats": { "hp": 92, "atk": 80, "def": 88, "sp_atk": 132, "sp_def": 108, "spd": 100 },
		"is_legendary": true,
		"habitat": "Sunken La Brea Pitch Pit",
		"blurb": "Born from the sorrow of ancient creatures trapped in primordial tar pits; leaves slowing tar pools.",
	},
	"glaciomast": {
		"display_name": "Glaciomast",
		"types": ["Ice", "Steel"],
		"base_stats": { "hp": 110, "atk": 120, "def": 132, "sp_atk": 78, "sp_def": 96, "spd": 64 },
		"is_legendary": true,
		"habitat": "Moor of Permafrost Ice Vault",
		"blurb": "Armored permafrost warden guarding the polar cavern where Ice-Age relics sleep in stasis.",
	},
	"solatitan": {
		"display_name": "Solatitan",
		"types": ["Bug", "Fire"],
		"base_stats": { "hp": 90, "atk": 85, "def": 95, "sp_atk": 130, "sp_def": 105, "spd": 95 },
		"is_mythical": true,
		"habitat": "Solar Zenith Stele",
		"blurb": "Rolls miniature suns of hardened golden resin capable of freezing a fatal blow in timeless amber.",
	},
	"aetheronyx": {
		"display_name": "Aetheronyx",
		"types": ["Fighting", "Psychic"],
		"base_stats": { "hp": 86, "atk": 124, "def": 80, "sp_atk": 114, "sp_def": 80, "spd": 116 },
		"is_mythical": true,
		"habitat": "Celestial Fossil Tower Belfry",
		"blurb": "The very first natural fusion born where meteoric amber collided with primeval jungle DNA.",
	},
	"chronofossil": {
		"display_name": "Chronofossil",
		"types": ["Normal", "Dragon"],
		"base_stats": { "hp": 100, "atk": 100, "def": 100, "sp_atk": 100, "sp_def": 100, "spd": 100 },
		"is_mythical": true,
		"habitat": "Zero Stratum Genesis Vault",
		"blurb": "Sleeping at the Zero Stratum beneath all fossils; holds the ancestral blueprint of every Mesozoic creature.",
	},
	"ambershell": {
		"display_name": "Ambershell",
		"types": ["Psychic", "Rock"],
		"base_stats": { "hp": 68, "atk": 54, "def": 94, "sp_atk": 102, "sp_def": 90, "spd": 68 },
		"habitat": "Fossil Ruins",
		"blurb": "Luminescent tentacles weave telekinetic shields around its swirling resin spiral.",
	},
	"ankylosteel": {
		"display_name": "Ankylosteel",
		"types": ["Steel", "Ground"],
		"base_stats": { "hp": 80, "atk": 90, "def": 114, "sp_atk": 48, "sp_def": 70, "spd": 42 },
		"habitat": "Caldera Ridge",
		"blurb": "Heats its spiked tail club in lava fissures before swinging it like a wrecking ball.",
	},
	"pyroraptor": {
		"display_name": "Pyroraptor",
		"types": ["Fire", "Dragon"],
		"base_stats": { "hp": 64, "atk": 82, "def": 58, "sp_atk": 86, "sp_def": 62, "spd": 88 },
		"habitat": "Caldera Ridge",
		"blurb": "A sleek feathered hunter that leaps across basalt ridges leaving trails of floating embers.",
	},
	"rexolith": {
		"display_name": "Rexolith",
		"types": ["Rock", "Dragon"],
		"base_stats": { "hp": 108, "atk": 140, "def": 114, "sp_atk": 88, "sp_def": 94, "spd": 56 },
		"habitat": "Caldera Ridge",
		"blurb": "The 600-BST Obsidian Tyrant King; its thundering roar sends ripples through every pool in the Basin.",
	},
	"triceroot": {
		"display_name": "Triceroot",
		"types": ["Grass", "Ground"],
		"base_stats": { "hp": 96, "atk": 94, "def": 104, "sp_atk": 102, "sp_def": 94, "spd": 65 },
		"habitat": "Giant Fern Basin",
		"blurb": "A walking prehistoric grove whose ivory horns channel geothermal earth tremors.",
	},
	"voltraptor": {
		"display_name": "Voltraptor",
		"types": ["Electric"],
		"base_stats": { "hp": 58, "atk": 78, "def": 52, "sp_atk": 84, "sp_def": 60, "spd": 104 },
		"habitat": "Amber Canopy",
		"blurb": "Darts faster than the eye can follow, trailing jagged golden lightning from its tail plumes.",
	},
}

# Map species_id -> Array of { "level": int, "move_id": String } sorted by level
const SPECIES_LEARNSETS: Dictionary = {
	"galehook": [
		{ "level": 1, "move_id": "scratch" },
		{ "level": 1, "move_id": "growl" },
		{ "level": 5, "move_id": "quick_attack" },
		{ "level": 9, "move_id": "rock_throw" },
		{ "level": 15, "move_id": "aerial_ace" },
		{ "level": 20, "move_id": "taunt" },
		{ "level": 25, "move_id": "slash" },
		{ "level": 30, "move_id": "tailwind" },
		{ "level": 35, "move_id": "rock_slide" },
		{ "level": 41, "move_id": "u_turn" },
		{ "level": 47, "move_id": "stone_edge" },
		{ "level": 54, "move_id": "brave_bird" },
	],
	"tuftalon": [
		{ "level": 1, "move_id": "scratch" },
		{ "level": 1, "move_id": "growl" },
		{ "level": 5, "move_id": "quick_attack" },
		{ "level": 9, "move_id": "rock_throw" },
		{ "level": 15, "move_id": "aerial_ace" },
		{ "level": 20, "move_id": "taunt" },
		{ "level": 25, "move_id": "slash" },
		{ "level": 30, "move_id": "tailwind" },
		{ "level": 35, "move_id": "rock_slide" },
		{ "level": 41, "move_id": "u_turn" },
		{ "level": 47, "move_id": "stone_edge" },
		{ "level": 54, "move_id": "brave_bird" },
	],
	"kilncoil": [
		{ "level": 1, "move_id": "tackle" },
		{ "level": 1, "move_id": "ember" },
		{ "level": 6, "move_id": "rock_throw" },
		{ "level": 10, "move_id": "leer" },
		{ "level": 15, "move_id": "incinerate" },
		{ "level": 20, "move_id": "protect" },
		{ "level": 25, "move_id": "ancient_power" },
		{ "level": 29, "move_id": "iron_defense" },
		{ "level": 34, "move_id": "power_gem" },
		{ "level": 40, "move_id": "flamethrower" },
		{ "level": 46, "move_id": "earth_power" },
		{ "level": 54, "move_id": "shell_smash" },
	],
	"cindlet": [
		{ "level": 1, "move_id": "tackle" },
		{ "level": 1, "move_id": "ember" },
		{ "level": 6, "move_id": "rock_throw" },
		{ "level": 10, "move_id": "leer" },
		{ "level": 15, "move_id": "incinerate" },
		{ "level": 20, "move_id": "protect" },
		{ "level": 25, "move_id": "ancient_power" },
		{ "level": 29, "move_id": "iron_defense" },
		{ "level": 34, "move_id": "power_gem" },
		{ "level": 40, "move_id": "flamethrower" },
		{ "level": 46, "move_id": "earth_power" },
		{ "level": 54, "move_id": "shell_smash" },
	],
	"mantalume": [
		{ "level": 1, "move_id": "tackle" },
		{ "level": 1, "move_id": "water_gun" },
		{ "level": 6, "move_id": "thunder_shock" },
		{ "level": 10, "move_id": "thunder_wave" },
		{ "level": 15, "move_id": "water_pulse" },
		{ "level": 21, "move_id": "volt_switch" },
		{ "level": 26, "move_id": "rain_dance" },
		{ "level": 31, "move_id": "discharge" },
		{ "level": 37, "move_id": "surf" },
		{ "level": 44, "move_id": "thunderbolt" },
		{ "level": 51, "move_id": "hydro_pump" },
	],
	"glimray": [
		{ "level": 1, "move_id": "tackle" },
		{ "level": 1, "move_id": "water_gun" },
		{ "level": 6, "move_id": "thunder_shock" },
		{ "level": 10, "move_id": "thunder_wave" },
		{ "level": 15, "move_id": "water_pulse" },
		{ "level": 21, "move_id": "volt_switch" },
		{ "level": 26, "move_id": "rain_dance" },
		{ "level": 31, "move_id": "discharge" },
		{ "level": 37, "move_id": "surf" },
		{ "level": 44, "move_id": "thunderbolt" },
		{ "level": 51, "move_id": "hydro_pump" },
	],
	"kindlony": [
		{ "level": 1,  "move_id": "scratch" },
		{ "level": 1,  "move_id": "growl" },
		{ "level": 5,  "move_id": "ember" },
		{ "level": 9,  "move_id": "quick_attack" },
		{ "level": 12, "move_id": "flame_charge" },
		{ "level": 15, "move_id": "fire_fang" },
		{ "level": 19, "move_id": "slash" },
		{ "level": 24, "move_id": "flamethrower" },
		{ "level": 28, "move_id": "sunny_day" },
		{ "level": 34, "move_id": "fire_blast" },
	],
	"pyrodon": [
		{ "level": 1,  "move_id": "scratch" },
		{ "level": 1,  "move_id": "ember" },
		{ "level": 1,  "move_id": "flame_charge" },
		{ "level": 16, "move_id": "fire_fang" },
		{ "level": 20, "move_id": "dragon_claw" },
		{ "level": 25, "move_id": "flamethrower" },
		{ "level": 30, "move_id": "earth_power" },
		{ "level": 35, "move_id": "nasty_plot" },
		{ "level": 42, "move_id": "flare_blitz" },
		{ "level": 48, "move_id": "fire_blast" },
	],
	"finnyx": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "tail_whip" },
		{ "level": 5,  "move_id": "water_gun" },
		{ "level": 9,  "move_id": "aqua_jet" },
		{ "level": 12, "move_id": "water_pulse" },
		{ "level": 15, "move_id": "bite" },
		{ "level": 21, "move_id": "rain_dance" },
		{ "level": 26, "move_id": "surf" },
		{ "level": 32, "move_id": "ice_beam" },
		{ "level": 38, "move_id": "hydro_pump" },
	],
	"tidalyx": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "water_gun" },
		{ "level": 1,  "move_id": "aqua_jet" },
		{ "level": 16, "move_id": "water_pulse" },
		{ "level": 22, "move_id": "scald" },
		{ "level": 26, "move_id": "calm_mind" },
		{ "level": 30, "move_id": "surf" },
		{ "level": 35, "move_id": "ice_beam" },
		{ "level": 40, "move_id": "recover" },
		{ "level": 46, "move_id": "hydro_pump" },
	],
	"cycylo": [
		{ "level": 1,  "move_id": "pound" },
		{ "level": 1,  "move_id": "leer" },
		{ "level": 5,  "move_id": "leafage" },
		{ "level": 9,  "move_id": "vine_whip" },
		{ "level": 12, "move_id": "razor_leaf" },
		{ "level": 15, "move_id": "synthesis" },
		{ "level": 20, "move_id": "iron_defense" },
		{ "level": 25, "move_id": "giga_drain" },
		{ "level": 30, "move_id": "body_slam" },
		{ "level": 36, "move_id": "wood_hammer" },
	],
	"verdalo": [
		{ "level": 1,  "move_id": "pound" },
		{ "level": 1,  "move_id": "leafage" },
		{ "level": 1,  "move_id": "vine_whip" },
		{ "level": 16, "move_id": "razor_leaf" },
		{ "level": 22, "move_id": "leaf_blade" },
		{ "level": 27, "move_id": "swords_dance" },
		{ "level": 32, "move_id": "giga_drain" },
		{ "level": 38, "move_id": "earthquake" },
		{ "level": 44, "move_id": "wood_hammer" },
		{ "level": 50, "move_id": "solar_beam" },
	],
	"velorix": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "quick_attack" },
		{ "level": 5,  "move_id": "ember" },
		{ "level": 10, "move_id": "bite" },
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
		{ "level": 18, "move_id": "dragon_claw" },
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
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 9,  "move_id": "thunder_wave" },
		{ "level": 17, "move_id": "volt_switch" },
		{ "level": 22, "move_id": "flash_cannon" },
		{ "level": 28, "move_id": "electric_terrain" },
		{ "level": 35, "move_id": "taunt" },
		{ "level": 42, "move_id": "thunderbolt" },
		{ "level": 48, "move_id": "hyper_voice" },
		{ "level": 55, "move_id": "calm_mind" },
		{ "level": 62, "move_id": "meteor_mash" },
		{ "level": 70, "move_id": "thunder" },
	],
	"extinction_fossil": [
		{ "level": 1,  "move_id": "scratch" },
		{ "level": 1,  "move_id": "leer" },
		{ "level": 10, "move_id": "bite" },
		{ "level": 17, "move_id": "dragon_claw" },
		{ "level": 20, "move_id": "dark_pulse" },
		{ "level": 30, "move_id": "haze" },
		{ "level": 38, "move_id": "rock_slide" },
		{ "level": 46, "move_id": "perish_song" },
		{ "level": 54, "move_id": "dragon_pulse" },
		{ "level": 62, "move_id": "earthquake" },
		{ "level": 70, "move_id": "precipice_blades" },
		{ "level": 76, "move_id": "draco_meteor" },
	],
	"quetzalquaza": [
		{ "level": 1,  "move_id": "dragon_claw" },
		{ "level": 1,  "move_id": "air_slash" },
		{ "level": 28, "move_id": "dragon_pulse" },
		{ "level": 44, "move_id": "dragon_dance" },
		{ "level": 56, "move_id": "hurricane" },
		{ "level": 68, "move_id": "dragon_ascent" },
		{ "level": 74, "move_id": "stratosphere_plume" },
	],
	"microrapt": [
		{ "level": 1,  "move_id": "quick_attack" },
		{ "level": 1,  "move_id": "leer" },
		{ "level": 6,  "move_id": "vine_whip" },
		{ "level": 9,  "move_id": "aerial_ace" },
		{ "level": 14, "move_id": "u_turn" },
		{ "level": 20, "move_id": "leaf_blade" },
		{ "level": 26, "move_id": "air_slash" },
		{ "level": 34, "move_id": "brave_bird" },
	],
	"trilobug": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "leer" },
		{ "level": 6,  "move_id": "rock_throw" },
		{ "level": 9,  "move_id": "iron_defense" },
		{ "level": 12, "move_id": "bug_bite" },
		{ "level": 17, "move_id": "x_scissor" },
		{ "level": 22, "move_id": "rock_slide" },
		{ "level": 28, "move_id": "leech_life" },
		{ "level": 36, "move_id": "stone_edge" },
	],
	"archaoplume": [
		{ "level": 1,  "move_id": "quick_attack" },
		{ "level": 1,  "move_id": "leer" },
		{ "level": 6,  "move_id": "vine_whip" },
		{ "level": 9,  "move_id": "aerial_ace" },
		{ "level": 12, "move_id": "slash" },
		{ "level": 18, "move_id": "leaf_blade" },
		{ "level": 24, "move_id": "swords_dance" },
		{ "level": 30, "move_id": "air_slash" },
		{ "level": 38, "move_id": "brave_bird" },
	],
	"sapshell": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "iron_defense" },
		{ "level": 6,  "move_id": "acid_spray" },
		{ "level": 12, "move_id": "venoshock" },
		{ "level": 18, "move_id": "leech_life" },
		{ "level": 24, "move_id": "sludge_bomb" },
		{ "level": 30, "move_id": "bug_buzz" },
		{ "level": 38, "move_id": "gunk_shot" },
	],
	"amberglow": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "thunder_shock" },
		{ "level": 8,  "move_id": "sticky_web" },
		{ "level": 13, "move_id": "spark_dash" },
		{ "level": 20, "move_id": "signal_beam" },
		{ "level": 26, "move_id": "amber_lantern" },
		{ "level": 32, "move_id": "volt_switch" },
		{ "level": 36, "move_id": "bug_buzz" },
		{ "level": 42, "move_id": "thunderbolt" },
	],
	"nectaraptor": [
		{ "level": 1,  "move_id": "scratch" },
		{ "level": 1,  "move_id": "quick_attack" },
		{ "level": 12, "move_id": "bug_bite" },
		{ "level": 18, "move_id": "dragon_claw" },
		{ "level": 22, "move_id": "swords_dance" },
		{ "level": 26, "move_id": "x_scissor" },
		{ "level": 30, "move_id": "sap_scythe" },
		{ "level": 35, "move_id": "dragon_dance" },
		{ "level": 40, "move_id": "leech_life" },
		{ "level": 46, "move_id": "outrage" },
	],
	"resinmaw": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "rock_throw" },
		{ "level": 10, "move_id": "iron_defense" },
		{ "level": 14, "move_id": "bug_bite" },
		{ "level": 20, "move_id": "rock_blast" },
		{ "level": 26, "move_id": "fossil_clamp" },
		{ "level": 32, "move_id": "crunch" },
		{ "level": 38, "move_id": "leech_life" },
		{ "level": 44, "move_id": "stone_edge" },
	],
	"cycadwing": [
		{ "level": 1,  "move_id": "quick_attack" },
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 12, "move_id": "aerial_ace" },
		{ "level": 18, "move_id": "u_turn" },
		{ "level": 24, "move_id": "air_slash" },
		{ "level": 30, "move_id": "canopy_gale" },
		{ "level": 34, "move_id": "bug_buzz" },
		{ "level": 38, "move_id": "agility" },
		{ "level": 42, "move_id": "tailwind" },
		{ "level": 46, "move_id": "hurricane" },
	],
	"gildodon": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "rock_throw" },
		{ "level": 10, "move_id": "disarming_voice" },
		{ "level": 16, "move_id": "moonlight" },
		{ "level": 24, "move_id": "play_rough" },
		{ "level": 28, "move_id": "calm_mind" },
		{ "level": 32, "move_id": "gilded_meteor" },
		{ "level": 36, "move_id": "dazzling_gleam" },
		{ "level": 40, "move_id": "stone_edge" },
		{ "level": 44, "move_id": "moonblast" },
	],
	"ashenmaw": [
		{ "level": 1,  "move_id": "ember" },
		{ "level": 1,  "move_id": "shadow_sneak" },
		{ "level": 10, "move_id": "will_o_wisp" },
		{ "level": 16, "move_id": "incinerate" },
		{ "level": 22, "move_id": "shadow_claw" },
		{ "level": 28, "move_id": "pyroclastic_drift" },
		{ "level": 34, "move_id": "flamethrower" },
		{ "level": 40, "move_id": "heat_wave" },
	],
	"monsoodon": [
		{ "level": 1,  "move_id": "water_gun" },
		{ "level": 1,  "move_id": "aqua_jet" },
		{ "level": 12, "move_id": "bite" },
		{ "level": 18, "move_id": "scald" },
		{ "level": 24, "move_id": "dragon_claw" },
		{ "level": 30, "move_id": "deluge_fang" },
		{ "level": 36, "move_id": "liquidation" },
		{ "level": 42, "move_id": "hydro_pump" },
	],
	"fulgurops": [
		{ "level": 1,  "move_id": "thunder_shock" },
		{ "level": 1,  "move_id": "bullet_punch" },
		{ "level": 12, "move_id": "magnet_rise" },
		{ "level": 18, "move_id": "spark_charge" },
		{ "level": 24, "move_id": "iron_head" },
		{ "level": 30, "move_id": "voltaic_stampede" },
		{ "level": 36, "move_id": "discharge" },
		{ "level": 42, "move_id": "meteor_mash" },
	],
	"nautilore": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "water_gun" },
		{ "level": 4,  "move_id": "rock_throw" },
		{ "level": 7,  "move_id": "iron_defense" },
		{ "level": 13, "move_id": "water_pulse" },
		{ "level": 20, "move_id": "rock_slide" },
		{ "level": 28, "move_id": "scald" },
		{ "level": 36, "move_id": "power_gem" },
		{ "level": 44, "move_id": "hydro_pump" },
	],
	"thalassor": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "water_gun" },
		{ "level": 4,  "move_id": "aqua_jet" },
		{ "level": 7,  "move_id": "bite" },
		{ "level": 14, "move_id": "water_pulse" },
		{ "level": 22, "move_id": "waterfall" },
		{ "level": 30, "move_id": "ice_beam" },
		{ "level": 38, "move_id": "liquidation" },
		{ "level": 46, "move_id": "hydro_pump" },
	],
	"audino": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "growl" },
		{ "level": 5,  "move_id": "quick_attack" },
		{ "level": 10, "move_id": "protect" },
		{ "level": 16, "move_id": "body_slam" },
		{ "level": 24, "move_id": "hyper_voice" },
	],
	"calderex": [
		{ "level": 1,  "move_id": "ember" },
		{ "level": 1,  "move_id": "rock_throw" },
		{ "level": 15, "move_id": "fire_fang" },
		{ "level": 25, "move_id": "rock_slide" },
		{ "level": 35, "move_id": "flamethrower" },
		{ "level": 45, "move_id": "stone_edge" },
		{ "level": 55, "move_id": "earthquake" },
		{ "level": 65, "move_id": "caldera_collapse" },
		{ "level": 72, "move_id": "flare_blitz" },
	],
	"aurevoir": [
		{ "level": 1,  "move_id": "psybeam" },
		{ "level": 1,  "move_id": "disarming_voice" },
		{ "level": 18, "move_id": "calm_mind" },
		{ "level": 30, "move_id": "dazzling_gleam" },
		{ "level": 42, "move_id": "psychic" },
		{ "level": 54, "move_id": "moonblast" },
		{ "level": 62, "move_id": "recover" },
		{ "level": 70, "move_id": "amber_requiem" },
	],
	"chicxulith": [
		{ "level": 1,  "move_id": "rock_throw" },
		{ "level": 1,  "move_id": "bite" },
		{ "level": 20, "move_id": "ancient_power" },
		{ "level": 32, "move_id": "dark_pulse" },
		{ "level": 44, "move_id": "rock_slide" },
		{ "level": 54, "move_id": "crunch" },
		{ "level": 62, "move_id": "stone_edge" },
		{ "level": 70, "move_id": "impact_winter" },
	],
	"gondwaroot": [
		{ "level": 1,  "move_id": "vine_whip" },
		{ "level": 1,  "move_id": "mud_shot" },
		{ "level": 18, "move_id": "razor_leaf" },
		{ "level": 30, "move_id": "bulldoze" },
		{ "level": 42, "move_id": "giga_drain" },
		{ "level": 52, "move_id": "earthquake" },
		{ "level": 62, "move_id": "wood_hammer" },
		{ "level": 70, "move_id": "verdant_monolith" },
	],
	"voltaeryx": [
		{ "level": 1,  "move_id": "thunder_shock" },
		{ "level": 1,  "move_id": "aerial_ace" },
		{ "level": 18, "move_id": "spark_charge" },
		{ "level": 30, "move_id": "air_slash" },
		{ "level": 42, "move_id": "thunderbolt" },
		{ "level": 52, "move_id": "tailwind" },
		{ "level": 62, "move_id": "hurricane" },
		{ "level": 70, "move_id": "wildbolt_storm" },
	],
	"tarwraith": [
		{ "level": 1,  "move_id": "shadow_sneak" },
		{ "level": 1,  "move_id": "acid_spray" },
		{ "level": 18, "move_id": "will_o_wisp" },
		{ "level": 30, "move_id": "toxic" },
		{ "level": 42, "move_id": "shadow_ball" },
		{ "level": 52, "move_id": "sludge_bomb" },
		{ "level": 62, "move_id": "primordial_mire" },
		{ "level": 70, "move_id": "phantom_force" },
	],
	"glaciomast": [
		{ "level": 1,  "move_id": "ice_shard" },
		{ "level": 1,  "move_id": "iron_defense" },
		{ "level": 20, "move_id": "iron_head" },
		{ "level": 34, "move_id": "icicle_crash" },
		{ "level": 46, "move_id": "flash_cannon" },
		{ "level": 58, "move_id": "permafrost_maelstrom" },
		{ "level": 68, "move_id": "blizzard" },
	],
	"solatitan": [
		{ "level": 1,  "move_id": "ember" },
		{ "level": 1,  "move_id": "bug_bite" },
		{ "level": 18, "move_id": "flame_charge" },
		{ "level": 30, "move_id": "signal_beam" },
		{ "level": 42, "move_id": "quiver_dance" },
		{ "level": 52, "move_id": "bug_buzz" },
		{ "level": 60, "move_id": "fiery_dance" },
		{ "level": 70, "move_id": "epoch_stasis" },
	],
	"aetheronyx": [
		{ "level": 1,  "move_id": "quick_attack" },
		{ "level": 1,  "move_id": "psybeam" },
		{ "level": 18, "move_id": "brick_break" },
		{ "level": 30, "move_id": "psycho_cut" },
		{ "level": 42, "move_id": "calm_mind" },
		{ "level": 52, "move_id": "aura_sphere" },
		{ "level": 62, "move_id": "close_combat" },
		{ "level": 70, "move_id": "primal_covenant" },
	],
	"chronofossil": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "ancient_power" },
		{ "level": 20, "move_id": "dragon_pulse" },
		{ "level": 32, "move_id": "recover" },
		{ "level": 44, "move_id": "tri_attack" },
		{ "level": 56, "move_id": "cosmic_power" },
		{ "level": 64, "move_id": "temporal_rift" },
		{ "level": 72, "move_id": "draco_meteor" },
	],
	"ambershell": [
		{ "level": 1,  "move_id": "rock_throw" },
		{ "level": 1,  "move_id": "psybeam" },
		{ "level": 14, "move_id": "ancient_power" },
		{ "level": 22, "move_id": "iron_defense" },
		{ "level": 30, "move_id": "power_gem" },
		{ "level": 38, "move_id": "psychic" },
		{ "level": 46, "move_id": "shell_smash" },
	],
	"ankylosteel": [
		{ "level": 1,  "move_id": "tackle" },
		{ "level": 1,  "move_id": "rock_throw" },
		{ "level": 14, "move_id": "bulldoze" },
		{ "level": 22, "move_id": "iron_defense" },
		{ "level": 30, "move_id": "iron_head" },
		{ "level": 38, "move_id": "earthquake" },
		{ "level": 46, "move_id": "heavy_slam" },
	],
	"pyroraptor": [
		{ "level": 1,  "move_id": "scratch" },
		{ "level": 1,  "move_id": "ember" },
		{ "level": 12, "move_id": "flame_charge" },
		{ "level": 20, "move_id": "fire_fang" },
		{ "level": 28, "move_id": "dragon_claw" },
		{ "level": 36, "move_id": "flamethrower" },
		{ "level": 44, "move_id": "flare_blitz" },
	],
	"rexolith": [
		{ "level": 1,  "move_id": "bite" },
		{ "level": 1,  "move_id": "rock_throw" },
		{ "level": 18, "move_id": "crunch" },
		{ "level": 28, "move_id": "rock_slide" },
		{ "level": 38, "move_id": "dragon_claw" },
		{ "level": 48, "move_id": "stone_edge" },
		{ "level": 56, "move_id": "earthquake" },
		{ "level": 64, "move_id": "outrage" },
	],
	"triceroot": [
		{ "level": 1,  "move_id": "vine_whip" },
		{ "level": 1,  "move_id": "mud_shot" },
		{ "level": 16, "move_id": "razor_leaf" },
		{ "level": 26, "move_id": "bulldoze" },
		{ "level": 36, "move_id": "giga_drain" },
		{ "level": 44, "move_id": "earthquake" },
		{ "level": 52, "move_id": "wood_hammer" },
	],
	"voltraptor": [
		{ "level": 1,  "move_id": "quick_attack" },
		{ "level": 1,  "move_id": "thunder_shock" },
		{ "level": 12, "move_id": "spark_charge" },
		{ "level": 20, "move_id": "thunder_fang" },
		{ "level": 28, "move_id": "volt_switch" },
		{ "level": 36, "move_id": "thunderbolt" },
		{ "level": 44, "move_id": "wild_charge" },
	],
}

const SPECIES_EVOLUTIONS: Dictionary = {
	"tuftalon": {
		"level": 34, "into": "galehook", "display_name": "Galehook",
		"base_stats": {"hp": 75, "atk": 112, "def": 77, "sp_atk": 60, "sp_def": 71, "spd": 115},
	},
	"cindlet": {
		"level": 32, "into": "kilncoil", "display_name": "Kilncoil",
		"base_stats": {"hp": 84, "atk": 80, "def": 124, "sp_atk": 99, "sp_def": 85, "spd": 32},
	},
	"glimray": {
		"level": 30, "into": "mantalume", "display_name": "Mantalume",
		"base_stats": {"hp": 86, "atk": 55, "def": 77, "sp_atk": 108, "sp_def": 91, "spd": 88},
	},
	"kindlony": {
		"level": 16,
		"into": "pyrodon",
		"display_name": "Pyrodon",
		"base_stats": { "hp": 78, "atk": 84, "def": 68, "sp_atk": 88, "sp_def": 68, "spd": 80 },
	},
	"finnyx": {
		"level": 16,
		"into": "tidalyx",
		"display_name": "Mosurge",
		"base_stats": { "hp": 82, "atk": 72, "def": 80, "sp_atk": 86, "sp_def": 82, "spd": 66 },
	},
	"cycylo": {
		"level": 16,
		"into": "verdalo",
		"display_name": "Frillfern",
		"base_stats": { "hp": 85, "atk": 82, "def": 84, "sp_atk": 74, "sp_def": 78, "spd": 65 },
	},
}

# Overworld Habitat Encounter Tables: zone_id -> Mixed Original Amber Epoch + Canon Pokémon pools (ZERO Starters!)
const HABITAT_ENCOUNTERS: Dictionary = {
	"fernhollow_camp": {
		"display_name": "Fernhollow Camp",
		"arena_theme": "forest",
		"weather_odds": { Weather.NONE: 75, Weather.SUN: 15, Weather.RAIN: 10 },
		"pool": [
			# Original Amber Epoch Triassic Basin (70% protected Act 1 weight — fair early BSTs!)
			{ "species_id": "microrapt",   "min_lvl": 3, "max_lvl": 5, "weight": 26 },
			{ "species_id": "trilobug",    "min_lvl": 3, "max_lvl": 5, "weight": 20 },
			{ "species_id": "ambree",      "min_lvl": 3, "max_lvl": 5, "weight": 14 },
			{ "species_id": "ottebble",    "min_lvl": 4, "max_lvl": 5, "weight": 10 },
			# Ported Gen 1-9 Pokémon (30% shared pool)
			{ "species_id": "pidgey",      "min_lvl": 3, "max_lvl": 5, "weight": 9 },
			{ "species_id": "rattata",     "min_lvl": 3, "max_lvl": 5, "weight": 9 },
			{ "species_id": "caterpie",    "min_lvl": 3, "max_lvl": 5, "weight": 6 },
			{ "species_id": "shinx",       "min_lvl": 3, "max_lvl": 5, "weight": 6 },
		],
	},
	"cycad_trail": {
		"display_name": "Route 1 — Cycad Trail",
		"arena_theme": "forest",
		"weather_odds": { Weather.NONE: 60, Weather.SUN: 25, Weather.RAIN: 15 },
		"pool": [
			# Original Amber Epoch Triassic Basin (70% Day — Routes 1-2 protected prehistoric weight)
			{ "species_id": "microrapt",   "min_lvl": 3, "max_lvl": 6, "weight": 26, "time_filter": "day" },
			{ "species_id": "trilobug",    "min_lvl": 3, "max_lvl": 6, "weight": 20, "time_filter": "day" },
			{ "species_id": "ambree",      "min_lvl": 3, "max_lvl": 6, "weight": 14, "time_filter": "day" },
			{ "species_id": "ottebble",    "min_lvl": 4, "max_lvl": 6, "weight": 10, "time_filter": "day" },
			# Ported Gen 1-9 Pokémon (30% Day — Routes 1-2 shared pool)
			{ "species_id": "pidgey",      "min_lvl": 3, "max_lvl": 6, "weight": 8,  "time_filter": "day" },
			{ "species_id": "rattata",     "min_lvl": 3, "max_lvl": 6, "weight": 7,  "time_filter": "day" },
			{ "species_id": "caterpie",    "min_lvl": 3, "max_lvl": 5, "weight": 5,  "time_filter": "day" },
			{ "species_id": "tyrunt",      "min_lvl": 4, "max_lvl": 6, "weight": 5,  "time_filter": "day" },
			{ "species_id": "sandshrew",   "min_lvl": 3, "max_lvl": 6, "weight": 5,  "time_filter": "day" },
		],
	},
	"amber_marsh": {
		"display_name": "Amber Marsh",
		"arena_theme": "marsh",
		"weather_odds": { Weather.RAIN: 55, Weather.NONE: 45 },
		"pool": [
			# Original Amber Epoch (Lilypools & Ochre Town Outskirts — smooth Lv. 6-9 ramp!)
			{ "species_id": "sapshell",    "min_lvl": 6,  "max_lvl": 9,  "weight": 16 },
			{ "species_id": "ottebble",    "min_lvl": 6,  "max_lvl": 9,  "weight": 16 },
			{ "species_id": "trilobug",    "min_lvl": 6,  "max_lvl": 9,  "weight": 14 },
			{ "species_id": "nautilore",   "min_lvl": 7,  "max_lvl": 9,  "weight": 10 },
			{ "species_id": "ankylith",    "min_lvl": 7,  "max_lvl": 9,  "weight": 6 },
			# Canon Pokémon (50%)
			{ "species_id": "wooper",      "min_lvl": 6,  "max_lvl": 9,  "weight": 12 },
			{ "species_id": "lotad",       "min_lvl": 6,  "max_lvl": 9,  "weight": 12 },
			{ "species_id": "yanma",       "min_lvl": 7,  "max_lvl": 9,  "weight": 8 },
			{ "species_id": "oddish",      "min_lvl": 6,  "max_lvl": 8,  "weight": 8 },
			{ "species_id": "poliwag",     "min_lvl": 6,  "max_lvl": 9,  "weight": 8 },
		],
	},
	"tidepool_coast": {
		"display_name": "Tidepool Coast",
		"arena_theme": "coastal",
		"weather_odds": { Weather.RAIN: 45, Weather.SUN: 25, Weather.NONE: 30 },
		"pool": [
			# Original Amber Epoch (Tidepool Coast & Sunlit Riverbanks — smooth Post-Trial 1 Lv. 12-17 ramp!)
			{ "species_id": "nautilore",   "min_lvl": 12, "max_lvl": 16, "weight": 16 },
			{ "species_id": "lutrickle",   "min_lvl": 14, "max_lvl": 18, "weight": 14 },
			{ "species_id": "ottebble",    "min_lvl": 12, "max_lvl": 15, "weight": 8 },
			{ "species_id": "thalassor",   "min_lvl": 12, "max_lvl": 16, "weight": 12 },
			{ "species_id": "spinosurge",  "min_lvl": 13, "max_lvl": 17, "weight": 6 },
			{ "species_id": "pteravolt",   "min_lvl": 13, "max_lvl": 17, "weight": 6 },
			# Canon Pokémon (50%)
			{ "species_id": "krabby",      "min_lvl": 12, "max_lvl": 16, "weight": 12 },
			{ "species_id": "anorith",     "min_lvl": 13, "max_lvl": 17, "weight": 12 },
			{ "species_id": "omanyte",     "min_lvl": 12, "max_lvl": 16, "weight": 10 },
			{ "species_id": "kabuto",      "min_lvl": 12, "max_lvl": 16, "weight": 10 },
			{ "species_id": "staryu",      "min_lvl": 12, "max_lvl": 16, "weight": 10 },
			{ "species_id": "wingull",     "min_lvl": 12, "max_lvl": 16, "weight": 8 },
		],
	},
	"sunlit_canopy": {
		"display_name": "Sunlit Canopy",
		"arena_theme": "forest",
		"weather_odds": { Weather.SUN: 55, Weather.NONE: 45 },
		"pool": [
			# Original Amber Epoch (70% Day — Route 3 protected prehistoric weight, Lv. 15-20)
			{ "species_id": "microrapt",   "min_lvl": 15, "max_lvl": 19, "weight": 22, "time_filter": "day" },
			{ "species_id": "archaoplume", "min_lvl": 15, "max_lvl": 20, "weight": 20, "time_filter": "day" },
			{ "species_id": "pteravolt",   "min_lvl": 16, "max_lvl": 20, "weight": 14, "time_filter": "day" },
			{ "species_id": "sapshell",    "min_lvl": 15, "max_lvl": 19, "weight": 14, "time_filter": "day" },
			# Ported Gen 1-9 Pokémon (30% Day — Route 3 shared pool)
			{ "species_id": "yanma",       "min_lvl": 15, "max_lvl": 19, "weight": 8,  "time_filter": "day" },
			{ "species_id": "shroomish",   "min_lvl": 15, "max_lvl": 19, "weight": 8,  "time_filter": "day" },
			{ "species_id": "swablu",      "min_lvl": 16, "max_lvl": 20, "weight": 6,  "time_filter": "day" },
			{ "species_id": "tropius",     "min_lvl": 16, "max_lvl": 20, "weight": 4,  "time_filter": "day" },
			{ "species_id": "ralts",       "min_lvl": 15, "max_lvl": 19, "weight": 4,  "time_filter": "day" },
		],
	},
	"basalt_caldera": {
		"display_name": "Basalt Caldera",
		"arena_theme": "volcanic",
		"weather_odds": { Weather.SUN: 50, Weather.SANDSTORM: 35, Weather.NONE: 15 },
		"pool": [
			# Original Amber Epoch (50% — Lv. 20-27)
			{ "species_id": "velorix",     "min_lvl": 20, "max_lvl": 26, "weight": 15 },
			{ "species_id": "ankylith",    "min_lvl": 20, "max_lvl": 26, "weight": 15 },
			{ "species_id": "tricerock",   "min_lvl": 21, "max_lvl": 27, "weight": 14 },
			{ "species_id": "trilobug",    "min_lvl": 20, "max_lvl": 25, "weight": 6 },
			# Canon Pokémon (50%)
			{ "species_id": "larvitar",    "min_lvl": 20, "max_lvl": 26, "weight": 12 },
			{ "species_id": "torkoal",     "min_lvl": 21, "max_lvl": 27, "weight": 12 },
			{ "species_id": "houndour",    "min_lvl": 20, "max_lvl": 26, "weight": 10 },
			{ "species_id": "larvesta",    "min_lvl": 21, "max_lvl": 26, "weight": 8 },
			{ "species_id": "numel",       "min_lvl": 20, "max_lvl": 26, "weight": 8 },
		],
	},
	"storm_caverns": {
		"display_name": "Storm-Glass Caverns",
		"arena_theme": "storm_glass_deck",
		"weather_odds": { Weather.RAIN: 40, Weather.NONE: 60 },
		"pool": [
			# Original Amber Epoch Electric/Steel/Prehistoric Caverns (50%)
			{ "species_id": "voltraptor",  "min_lvl": 38, "max_lvl": 46, "weight": 16 },
			{ "species_id": "amberglow",   "min_lvl": 38, "max_lvl": 46, "weight": 14 },
			{ "species_id": "pteravolt",   "min_lvl": 39, "max_lvl": 46, "weight": 12 },
			{ "species_id": "ankylosteel", "min_lvl": 39, "max_lvl": 46, "weight": 8 },
			# Canon Electric/Steel/Cave Crystal Pokémon (50%)
			{ "species_id": "magnemite",   "min_lvl": 38, "max_lvl": 45, "weight": 12 },
			{ "species_id": "aron",        "min_lvl": 38, "max_lvl": 45, "weight": 10 },
			{ "species_id": "beldum",      "min_lvl": 39, "max_lvl": 46, "weight": 8 },
			{ "species_id": "pikachu",     "min_lvl": 38, "max_lvl": 45, "weight": 8 },
			{ "species_id": "rotom",       "min_lvl": 40, "max_lvl": 46, "weight": 6 },
			{ "species_id": "mawile",      "min_lvl": 39, "max_lvl": 46, "weight": 6 },
		],
	},
	"glacial_ridge": {
		"display_name": "Glacial Ridge",
		"arena_theme": "storm_glass_deck",
		"weather_odds": { Weather.NONE: 70, Weather.RAIN: 30 },
		"pool": [
			# Original Amber Epoch Ice-Age Prehistoric Natives (50%)
			{ "species_id": "cryodon",     "min_lvl": 44, "max_lvl": 52, "weight": 20 },
			{ "species_id": "ankylosteel", "min_lvl": 44, "max_lvl": 51, "weight": 12 },
			{ "species_id": "nautilore",   "min_lvl": 44, "max_lvl": 50, "weight": 10 },
			{ "species_id": "tricerock",   "min_lvl": 45, "max_lvl": 52, "weight": 8 },
			# Canon Ice-Age & Glacial Pokémon (50%)
			{ "species_id": "snorunt",     "min_lvl": 44, "max_lvl": 50, "weight": 10 },
			{ "species_id": "swinub",      "min_lvl": 44, "max_lvl": 50, "weight": 10 },
			{ "species_id": "amaura",      "min_lvl": 44, "max_lvl": 51, "weight": 10 },
			{ "species_id": "sneasel",     "min_lvl": 45, "max_lvl": 52, "weight": 8 },
			{ "species_id": "spheal",      "min_lvl": 44, "max_lvl": 50, "weight": 6 },
			{ "species_id": "jynx",        "min_lvl": 46, "max_lvl": 52, "weight": 6 },
		],
	},
	"drakeperch_spire": {
		"display_name": "Pteros Peak Spire",
		"arena_theme": "ruins",
		"weather_odds": { Weather.SANDSTORM: 35, Weather.SUN: 35, Weather.NONE: 30 },
		"pool": [
			# Original Amber Epoch Apex Prehistoric Predators (50%)
			{ "species_id": "pyroraptor",  "min_lvl": 54, "max_lvl": 62, "weight": 14 },
			{ "species_id": "nectaraptor", "min_lvl": 54, "max_lvl": 62, "weight": 12 },
			{ "species_id": "gildodon",    "min_lvl": 55, "max_lvl": 63, "weight": 12 },
			{ "species_id": "spinosurge",  "min_lvl": 55, "max_lvl": 63, "weight": 12 },
			# Canon Dragon & Fossil Apex Pokémon (50%)
			{ "species_id": "dratini",     "min_lvl": 54, "max_lvl": 60, "weight": 10 },
			{ "species_id": "bagon",       "min_lvl": 54, "max_lvl": 60, "weight": 10 },
			{ "species_id": "gible",       "min_lvl": 54, "max_lvl": 61, "weight": 10 },
			{ "species_id": "axew",        "min_lvl": 55, "max_lvl": 61, "weight": 8 },
			{ "species_id": "deino",       "min_lvl": 55, "max_lvl": 62, "weight": 6 },
			{ "species_id": "druddigon",   "min_lvl": 56, "max_lvl": 63, "weight": 6 },
		],
	},
	"obsidian_peak": {
		"display_name": "Obsidian Peak",
		"arena_theme": "ruins",
		"weather_odds": { Weather.SANDSTORM: 50, Weather.SUN: 25, Weather.RAIN: 25 },
		"pool": [
			# Original Amber Epoch (50% — includes rare late-game Enhydrug safely away from early zones!)
			{ "species_id": "velorix",     "min_lvl": 33, "max_lvl": 42, "weight": 12 },
			{ "species_id": "pteravolt",   "min_lvl": 33, "max_lvl": 42, "weight": 12 },
			{ "species_id": "tricerock",   "min_lvl": 34, "max_lvl": 42, "weight": 10 },
			{ "species_id": "spinosurge",  "min_lvl": 34, "max_lvl": 42, "weight": 8 },
			{ "species_id": "cryodon",     "min_lvl": 34, "max_lvl": 42, "weight": 6 },
			{ "species_id": "enhydrug",    "min_lvl": 34, "max_lvl": 42, "weight": 3 },
			# Canon Pokémon (50%)
			{ "species_id": "aerodactyl",  "min_lvl": 33, "max_lvl": 42, "weight": 12 },
			{ "species_id": "deino",       "min_lvl": 33, "max_lvl": 42, "weight": 12 },
			{ "species_id": "axew",        "min_lvl": 34, "max_lvl": 42, "weight": 10 },
			{ "species_id": "sneasel",     "min_lvl": 33, "max_lvl": 42, "weight": 8 },
			{ "species_id": "beldum",      "min_lvl": 34, "max_lvl": 42, "weight": 8 },
		],
	},
}

# Strongly typed 3-Act Storyline Flag Constants — single source of truth shared with res://scripts/core/story_flags.gd
const StoryFlags := preload("res://scripts/core/story_flags.gd")

const VALID_LEGENDARY_STATES: Array[String] = ["unvisited", "unencountered", "calmed", "defeated", "caught", "captured"]

# Strict zone lists for gating Preservation Society / villain cutscenes away from starter town & lab
const SAFE_STARTER_ZONES: PackedStringArray = [
	"basalt_haven",
	"valencius_lab_interior",
	"player_bedroom_interior",
	"medbay_1f",
	"medbay_2f",
]
const SYNDICATE_ALLOWED_ZONES: PackedStringArray = [
	"route_1",
	"ochrebasin",
	"fernhollow",
	"sparkcrag_city",
	"ashcradle",
	"bogstilt",
	"tideglass_cove",
	"frosthearth",
	"cycad_spire",
	"drakeperch",
	"rimwatch_camp",
	"geyserwind_hall",
	"caldera_flats",
	"amber_preserve",
	"amberlink_hub",
	"canopy_basin",
	"fernwood_canopy",
	"stormcrest_highlands",
	"storm_glass_lattice",
	"kpg_central_spire",
	"drakeperch_summit",
]

# Collectible Ancient Fossils & Primal/Tech Infusion Relics
const FOSSIL_CATALOG: Dictionary = {
	"frond_fossil": {
		"display_name": "Frond Fossil",
		"species_id": "tropius",
		"era": "Cretaceous",
		"accent_color": Color("#8dd256"),
		"lore_blurb": "The stalk bears a muscle scar. This was a wing, long before the forest grew over it.",
		"deposit": "orchard_loam",
		"hint": "Outside the Med-Bay, a few paces southeast.",
		"district": "Verdant Hollow",
		"strata": [[0, 1, 0], [1, 1, 1], [0, 1, 1]],
	},
	"lace_fossil": {
		"display_name": "Lace Fossil",
		"species_id": "yanma",
		"era": "Cretaceous",
		"accent_color": Color("#c1d767"),
		"lore_blurb": "A pair of fine wings lies in amber. Count the veins and you can hear how fast Yanma beat them.",
		"deposit": "lagoon_resin",
		"hint": "Between the amber lanterns west of the lagoon.",
		"district": "Canopy Basin",
		"strata": [[1, 0, 1], [1, 1, 1], [1, 0, 1]],
	},
	"scale_fossil": {
		"display_name": "Scale Fossil",
		"species_id": "relicanth",
		"era": "Jurassic",
		"accent_color": Color("#c9ab8f"),
		"lore_blurb": "Under the bridge, a fish scale left a mark in soft chalk. Living Relicanth still wear the same armor.",
		"deposit": "bridge_chalk",
		"hint": "South of the Bellwick sign at the west end.",
		"district": "Whaleback Viaduct",
		"strata": [[0, 1, 0], [1, 1, 1], [1, 1, 0]],
	},
	"quill_fossil": {
		"display_name": "Quill Fossil",
		"species_id": "tuftalon",
		"era": "Cretaceous",
		"accent_color": Color("#a3d9fa"),
		"lore_blurb": "Slate preserves a hooked quill and the groove left by one small talon. The birds took off into the wind.",
		"deposit": "windcut_slate",
		"hint": "Below the western arena, east of the berry tree.",
		"district": "Stormcrest Highlands",
		"strata": [[0, 1, 1], [1, 1, 0], [1, 0, 0]],
	},
	"kiln_fossil": {
		"display_name": "Kiln Fossil",
		"species_id": "cindlet",
		"era": "Triassic",
		"accent_color": Color("#ff8842"),
		"lore_blurb": "This little spiral is lined with glass. A sleeping Cindlet could turn whole banks of ash into pottery.",
		"deposit": "pumice_lens",
		"hint": "Just uphill of the southeast magma vent.",
		"district": "Basalt Isles",
		"strata": [[1, 1, 0], [1, 0, 1], [1, 1, 1]],
	},
	"lamp_fossil": {
		"display_name": "Lamp Fossil",
		"species_id": "glimray",
		"era": "Jurassic",
		"accent_color": Color("#46e4ee"),
		"lore_blurb": "A sting tipped with light organs. These tiny pits once flashed in pairs to help young Glimray find each other.",
		"deposit": "lantern_silt",
		"hint": "Northwest of the deep dive pool, above the ice pillar.",
		"district": "Abyssal Trench",
		"strata": [[1, 0, 1], [1, 1, 1], [0, 1, 0]],
	},
	"helix_fossil": {
		"display_name": "Helix Fossil",
		"species_id": "omanyte",
		"era": "Jurassic",
		"accent_color": Color("#c4c5ef"),
		"lore_blurb": "The chambers hold grains of blue lighthouse sand. Omanyte rose through the water by filling each chamber with gas.",
		"deposit": "lighthouse_marl",
		"hint": "South of the lighthouse, by the market crates.",
		"district": "Port Nautilus",
		"strata": [[0, 1, 1], [1, 1, 1], [1, 1, 0]],
	},
	"dome_fossil": {
		"display_name": "Dome Fossil",
		"species_id": "kabuto",
		"era": "Triassic",
		"accent_color": Color("#e09b53"),
		"lore_blurb": "The cast bears paired tracks. Each low tide, Kabuto followed the nursery shoals over the mud.",
		"deposit": "nursery_mudbank",
		"hint": "On the mudflat west of Rib Pier.",
		"district": "Bellwick",
		"strata": [[0, 1, 0], [1, 1, 1], [1, 0, 1]],
	},
	"old_amber": {
		"display_name": "Old Amber",
		"species_id": "aerodactyl",
		"era": "Cretaceous",
		"accent_color": Color("#ffac45"),
		"lore_blurb": "A torn flight membrane sealed in resin. The same updrafts still lift gliders over the cliffs of Pteros Peak.",
		"deposit": "resin_bluff",
		"hint": "On the ledge west of the sky gate.",
		"district": "Pteros Peak",
		"strata": [[0, 1, 0], [1, 1, 1], [0, 1, 1]],
	},
	"root_fossil": {
		"display_name": "Root Fossil",
		"species_id": "lileep",
		"era": "Triassic",
		"accent_color": Color("#dc8dbf"),
		"lore_blurb": "A root holdfast still grips an ancient reef. Fine grooves point toward the current that brought Lileep its food.",
		"deposit": "reef_limestone",
		"hint": "Search the west lip of the tidal pool.",
		"district": "Coral Atoll",
		"strata": [[1, 0, 1], [1, 1, 1], [0, 1, 0]],
	},
	"claw_fossil": {
		"display_name": "Claw Fossil",
		"species_id": "anorith",
		"era": "Triassic",
		"accent_color": Color("#89cec2"),
		"lore_blurb": "Two jointed hooks lie in the silt beneath the stilts. Anorith used them to rake the bed of an inland sea.",
		"deposit": "brackish_shale",
		"hint": "By the angler on the western walk.",
		"district": "Bogstilt",
		"strata": [[0, 0, 1], [0, 1, 1], [1, 1, 0]],
	},
	"skull_fossil": {
		"display_name": "Skull Fossil",
		"species_id": "cranidos",
		"era": "Cretaceous",
		"accent_color": Color("#91b2eb"),
		"lore_blurb": "A rounded brow with a healed fracture. Cracks like this one taught quarry crews which rock would split cleanly.",
		"deposit": "quarry_caprock",
		"hint": "At the southwest foot of the quarry gym.",
		"district": "Ochre Town",
		"strata": [[1, 1, 0], [1, 1, 1], [0, 1, 0]],
	},
	"armor_fossil": {
		"display_name": "Armor Fossil",
		"species_id": "shieldon",
		"era": "Cretaceous",
		"accent_color": Color("#c0bc87"),
		"lore_blurb": "A fern frond is pressed into this shield. The herd sheltered its young in the deep shade of a floodplain forest.",
		"deposit": "fernstone_cut",
		"hint": "In the fern bed west of the gym.",
		"district": "Fernhollow",
		"strata": [[1, 1, 1], [1, 1, 1], [0, 1, 0]],
	},
	"jaw_fossil": {
		"display_name": "Jaw Fossil",
		"species_id": "tyrunt",
		"era": "Cretaceous",
		"accent_color": Color("#e48051"),
		"lore_blurb": "Ash preserved a row of growing teeth. A bent copper survey pin in the rock nearby is a much more recent addition.",
		"deposit": "cinder_bed",
		"hint": "Beside the vent east of the hot springs.",
		"district": "Kilnwick",
		"strata": [[1, 0, 1], [1, 0, 1], [1, 1, 1]],
	},
	"sail_fossil": {
		"display_name": "Sail Fossil",
		"species_id": "amaura",
		"era": "Cretaceous",
		"accent_color": Color("#87ddff"),
		"lore_blurb": "Ice carried this delicate sail down from the glacier. Under cold light, its ridges catch the colors of an aurora.",
		"deposit": "glacier_moraine",
		"hint": "At the south edge of the frozen pool.",
		"district": "Whitecap Village",
		"strata": [[0, 1, 1], [1, 1, 0], [1, 0, 0]],
	},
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
	"ammonite_coil_fossil": {
		"display_name": "Ammonite Coil Fossil",
		"species_id": "sapshell",
		"era": "Triassic",
		"accent_color": Color(0.92, 0.72, 0.30),
		"lore_blurb": "Ribbed spiral ammonite preserved in mineral-rich coastal shale.",
	},
	"tyrant_skull_fossil": {
		"display_name": "Tyrant Skull Fossil",
		"species_id": "pyrodon",
		"era": "Cretaceous",
		"accent_color": Color(0.96, 0.56, 0.24),
		"lore_blurb": "Massive serrated apex skull mineralized beneath volcanic basalt.",
	},
}

const TM_CATALOG: Dictionary = {
	"tm_rock_slide":     { "code": "TM01", "move_id": "rock_slide",     "price": 1500, "bp_cost": 8,  "min_trials": 1, "unlock_act": 1, "source_type": "warden",            "tag": "OFFENSE" },
	"tm_protect":        { "code": "TM02", "move_id": "protect",        "price": 1800, "bp_cost": 10, "min_trials": 0, "unlock_act": 1, "source_type": "shop",              "tag": "SHIELD" },
	"tm_volt_switch":    { "code": "TM03", "move_id": "volt_switch",    "price": 2000, "bp_cost": 12, "min_trials": 2, "unlock_act": 1, "source_type": "warden",            "tag": "PIVOT" },
	"tm_u_turn":         { "code": "TM04", "move_id": "u_turn",         "price": 2000, "bp_cost": 12, "min_trials": 7, "unlock_act": 3, "source_type": "bp_exchange",            "tag": "PIVOT" },
	"tm_bullet_seed":    { "code": "TM05", "move_id": "bullet_seed",    "price": 2000, "bp_cost": 12, "min_trials": 1, "unlock_act": 1, "source_type": "shop",              "tag": "MULTI-HIT" },
	"tm_leaf_blade":     { "code": "TM06", "move_id": "leaf_blade",     "price": 2200, "bp_cost": 12, "min_trials": 7, "unlock_act": 3, "source_type": "warden",              "tag": "HIGH CRIT" },
	"tm_taunt":          { "code": "TM07", "move_id": "taunt",          "price": 2200, "bp_cost": 14, "min_trials": 1, "unlock_act": 1, "source_type": "shop",            "tag": "DISRUPT" },
	"tm_haze":           { "code": "TM08", "move_id": "haze",           "price": 2200, "bp_cost": 14, "min_trials": 4, "unlock_act": 2, "source_type": "warden",            "tag": "RESET" },
	"tm_rock_blast":     { "code": "TM09", "move_id": "rock_blast",     "price": 2200, "bp_cost": 14, "min_trials": 2, "unlock_act": 2, "source_type": "shop",              "tag": "MULTI-HIT" },
	"tm_substitute":     { "code": "TM10", "move_id": "substitute",     "price": 2400, "bp_cost": 16, "min_trials": 2, "unlock_act": 2, "source_type": "shop",              "tag": "DECOY" },
	"tm_hyper_voice":    { "code": "TM11", "move_id": "hyper_voice",    "price": 2600, "bp_cost": 18, "min_trials": 5, "unlock_act": 3, "source_type": "shop",            "tag": "SOUND" },
	"tm_bug_buzz":       { "code": "TM12", "move_id": "bug_buzz",       "price": 2600, "bp_cost": 18, "min_trials": 3, "unlock_act": 2, "source_type": "shop",              "tag": "SOUND" },
	"tm_icicle_spear":   { "code": "TM13", "move_id": "icicle_spear",   "price": 2400, "bp_cost": 16, "min_trials": 6, "unlock_act": 2, "source_type": "warden",            "tag": "MULTI-HIT" },
	"tm_parting_shot":   { "code": "TM14", "move_id": "parting_shot",   "price": 2800, "bp_cost": 20, "min_trials": 4, "unlock_act": 3, "source_type": "bp_exchange",       "tag": "SOUND/PIVOT" },
	"tm_earthquake":     { "code": "TM15", "move_id": "earthquake",     "price": 3500, "bp_cost": 24, "min_trials": 3, "unlock_act": 1, "source_type": "warden",            "tag": "APEX POWER" },
	"tm_ice_beam":       { "code": "TM16", "move_id": "ice_beam",       "price": 4000, "bp_cost": 24, "min_trials": 3, "unlock_act": 2, "source_type": "shop",              "tag": "COVERAGE" },
	"tm_flamethrower":   { "code": "TM17", "move_id": "flamethrower",   "price": 4000, "bp_cost": 24, "min_trials": 3, "unlock_act": 2, "source_type": "shop",              "tag": "COVERAGE" },
	"tm_thunderbolt":    { "code": "TM18", "move_id": "thunderbolt",    "price": 4000, "bp_cost": 24, "min_trials": 3, "unlock_act": 2, "source_type": "shop",              "tag": "COVERAGE" },
	"tm_swords_dance":   { "code": "TM19", "move_id": "swords_dance",   "price": 3600, "bp_cost": 22, "min_trials": 1, "unlock_act": 1, "source_type": "shop",              "tag": "SETUP +2" },
	"tm_flash_cannon":   { "code": "TM20", "move_id": "flash_cannon",   "price": 2800, "bp_cost": 18, "min_trials": 1, "unlock_act": 1, "source_type": "overworld_capsule", "tag": "DUNGEON" },
	"tm_air_slash":      { "code": "TM21", "move_id": "air_slash",      "price": 2800, "bp_cost": 18, "min_trials": 3, "unlock_act": 2, "source_type": "overworld_capsule", "tag": "DUNGEON" },
	"tm_heat_wave":      { "code": "TM22", "move_id": "heat_wave",      "price": 3400, "bp_cost": 22, "min_trials": 4, "unlock_act": 2, "source_type": "overworld_capsule", "tag": "DUNGEON" },
	"tm_earth_power":    { "code": "TM23", "move_id": "earth_power",    "price": 3600, "bp_cost": 24, "min_trials": 6, "unlock_act": 3, "source_type": "overworld_capsule", "tag": "DUNGEON" },
	"tm_dragon_claw":    { "code": "TM24", "move_id": "dragon_claw",    "price": 3600, "bp_cost": 24, "min_trials": 7, "unlock_act": 3, "source_type": "overworld_capsule", "tag": "DUNGEON" },
	"tm_shadow_ball":    { "code": "TM25", "move_id": "shadow_ball",    "price": 3000, "bp_cost": 20, "min_trials": 3, "unlock_act": 2, "source_type": "overworld_capsule", "tag": "DUNGEON" },
	"tm_dazzling_gleam": { "code": "TM26", "move_id": "dazzling_gleam", "price": 3000, "bp_cost": 20, "min_trials": 3, "unlock_act": 2, "source_type": "poi_reward",        "tag": "POI REWARD" },
	"tm_sludge_bomb":    { "code": "TM27", "move_id": "sludge_bomb",    "price": 3200, "bp_cost": 22, "min_trials": 3, "unlock_act": 2, "source_type": "poi_reward",        "tag": "POI REWARD" },
	"tm_energy_ball":    { "code": "TM28", "move_id": "energy_ball",    "price": 3200, "bp_cost": 22, "min_trials": 1, "unlock_act": 1, "source_type": "poi_reward",        "tag": "POI REWARD" },
	"tm_drain_punch":    { "code": "TM29", "move_id": "drain_punch",    "price": 3000, "bp_cost": 20, "min_trials": 3, "unlock_act": 2, "source_type": "poi_reward",        "tag": "POI REWARD" },
	"tm_psychic":        { "code": "TM30", "move_id": "psychic",        "price": 3400, "bp_cost": 24, "min_trials": 4, "unlock_act": 2, "source_type": "poi_reward",        "tag": "POI REWARD" },
	"tm_close_combat":   { "code": "TM31", "move_id": "close_combat",   "price": 0,    "bp_cost": 32, "min_trials": 6, "unlock_act": 3, "source_type": "bp_exchange",       "tag": "APEX BP" },
	"tm_nasty_plot":     { "code": "TM32", "move_id": "nasty_plot",     "price": 0,    "bp_cost": 28, "min_trials": 6, "unlock_act": 3, "source_type": "bp_exchange",       "tag": "SETUP +2" },
	"tm_dragon_dance":   { "code": "TM33", "move_id": "dragon_dance",   "price": 0,    "bp_cost": 36, "min_trials": 8, "unlock_act": 3, "source_type": "warden",       "tag": "APEX SETUP" },
	"tm_draco_meteor":   { "code": "TM34", "move_id": "draco_meteor",   "price": 0,    "bp_cost": 48, "min_trials": 8, "unlock_act": 3, "source_type": "bp_exchange",       "tag": "MASTER BP" },
	"tm_surf":           { "code": "TM35", "move_id": "surf",           "price": 4200, "bp_cost": 26, "min_trials": 5, "unlock_act": 2, "source_type": "warden",              "tag": "COVERAGE" },
}

const RECOVERY_ITEMS: Dictionary = {
	"potion":       { "display_name": "Potion",       "heal": 20,   "cure_status": false, "revive": false, "price": 200,  "desc": "Restores 20 HP to a conscious party creature." },
	"fresh_water":  { "display_name": "Fresh Water",  "heal": 50,   "cure_status": false, "revive": false, "price": 200,  "desc": "Crisp mineral water from a Kindle Isles vending machine. Restores 50 HP." },
	"amber_tonic":  { "display_name": "Amber Tonic",  "heal": 50,   "cure_status": false, "revive": false, "price": 250,  "desc": "Mineral-rich spring water infused with warm amber sap. Restores 50 HP to a party creature." },
	"soda_pop":     { "display_name": "Volcanic Soda Pop", "heal": 60, "cure_status": false, "revive": false, "price": 300, "desc": "Fizzy geothermal soda dispensed from clunky island machines. Restores 60 HP." },
	"amber_lemonade": { "display_name": "Cycad Lemonade", "heal": 80, "cure_status": false, "revive": false, "price": 350, "desc": "Sweet tart citrus blend chilled in basalt ice. Restores 80 HP." },
	"escape_rope":  { "display_name": "Escape Rope",  "heal": 0,    "cure_status": false, "revive": false, "price": 550,  "desc": "A sturdy climbing rope for escaping caves, sanctuaries, and deep caverns instantly." },
	"antidote":     { "display_name": "Antidote",     "heal": 0,    "cure_status": true,  "cure_filter": ["poison", "psn", "badly_poisoned", "tox"], "revive": false, "price": 100, "desc": "Cures Poison status on a party creature." },
	"super_potion": { "display_name": "Super Potion", "heal": 60,   "cure_status": false, "revive": false, "price": 600,  "desc": "Restores 60 HP to a conscious party creature." },
	"hyper_potion": { "display_name": "Hyper Potion", "heal": 150,  "cure_status": false, "revive": false, "price": 1200, "desc": "Restores 150 HP to a conscious party creature." },
	"max_potion":   { "display_name": "Max Potion",   "heal": 9999, "cure_status": false, "revive": false, "price": 2200, "desc": "Fully restores HP to a conscious party creature." },
	"full_heal":    { "display_name": "Full Heal",    "heal": 0,    "cure_status": true,  "revive": false, "price": 500,  "desc": "Cures Burn, Poison, Paralysis, Freeze, or Sleep." },
	"full_restore": { "display_name": "Full Restore", "heal": 9999, "cure_status": true,  "revive": false, "price": 2800, "desc": "Fully restores HP and cures all status conditions." },
	"revive":       { "display_name": "Revive",       "heal": 0,    "cure_status": true,  "revive": true,  "revive_ratio": 0.5, "price": 1500, "desc": "Revives a fainted creature with 50% Max HP." },
	"max_revive":   { "display_name": "Max Revive",   "heal": 0,    "cure_status": true,  "revive": true,  "revive_ratio": 1.0, "price": 3200, "desc": "Revives a fainted creature with 100% Max HP." },
	"amber_nectar":   { "display_name": "Amber-Nectar",   "heal": 9999, "cure_status": true,  "revive": false, "price": 1800, "desc": "Blended Mesozoic nectar. Restores 100% HP and cures all status conditions in or out of battle." },
	"jungle_herb":    { "display_name": "Jungle Herb",    "heal": 35,   "cure_status": false, "revive": false, "price": 300,  "desc": "Fragrant Cretaceous fern poultice that restores 35 HP to a party creature." },
	"thermal_nectar": { "display_name": "Thermal Nectar", "heal": 90,   "cure_status": true,  "cure_filter": ["burn", "brn", "freeze", "frz"], "revive": false, "price": 900, "desc": "Geothermal spring tonic that restores 90 HP and cures Burn or Freeze." },
	"sweet_strawberry": { "display_name": "Sweet Strawberry", "heal": 90, "cure_status": false, "revive": false, "price": 1200, "desc": "Chonk 2.0's prized berry. Restores 90 HP when used, or when held restores 33% max HP in a pinch (50% with Gluttony) and boosts Chonk 2.0's Fairy and Normal moves by +20%." },
	"amber_elixir":   { "display_name": "Amber Elixir",   "heal": 9999, "cure_status": true,  "revive": false, "restores_pp": true, "price": 3200, "desc": "Mythic volcanic amber elixir. Fully restores HP, purifies every status condition, and refills all move PP in Turn-Based Mode." },
	"rare_candy":     { "display_name": "Rare Candy",     "heal": 0,    "cure_status": false, "revive": false, "level_up": true, "price": 4800, "desc": "Nutrient-rich amber drop. Immediately raises a party creature's Level by 1." },
	"exp_candy_s":    { "display_name": "Exp. Candy S",   "heal": 0,    "cure_status": false, "revive": false, "exp_grant": 200,   "price": 600,  "desc": "Crystallized amber morsel packed with 200 EXP for a party creature." },
	"exp_candy_m":    { "display_name": "Exp. Candy M",   "heal": 0,    "cure_status": false, "revive": false, "exp_grant": 800,   "price": 1500, "desc": "Glowing Triassic amber candy packed with 800 EXP for a party creature." },
	"exp_candy_l":    { "display_name": "Exp. Candy L",   "heal": 0,    "cure_status": false, "revive": false, "exp_grant": 3000,  "price": 3600, "desc": "Alpha-forged amber prism packed with 3,000 EXP for a party creature." },
	"exp_candy_xl":   { "display_name": "Exp. Candy XL",  "heal": 0,    "cure_status": false, "revive": false, "exp_grant": 10000, "price": 7500, "desc": "Apex-infused prismatic amber crystal packed with 10,000 EXP for a party creature." },
}

const BOTANY_ITEMS: Dictionary = {
	"amber_gourd_pail": {
		"display_name": "Amber-Gourd Pail",
		"short_name": "GOURD PAIL",
		"icon_glyph": "💧",
		"is_key_item": true,
		"price": 0,
		"sell_price": 0,
		"accent": Color(0.28, 0.84, 0.98),
		"desc": "Key Item. Waters planted Berry Soil to double growth speed and add +1–2 bonus berries.",
	},
	"sweet_amber_honey": {
		"display_name": "Sweet Amber-Honey",
		"short_name": "AMBER-HONEY",
		"icon_glyph": "🍯",
		"is_key_item": false,
		"price": 400,
		"sell_price": 200,
		"accent": Color(0.98, 0.72, 0.16),
		"desc": "Fragrant prehistoric honey jar. Slather onto golden Amber-Honey Trees to attract exclusive Mesozoic species.",
	},
	"spiced_honey_bait": {
		"display_name": "Spiced Honey Bait",
		"short_name": "SPICED BAIT",
		"icon_glyph": "🔥",
		"is_key_item": false,
		"price": 900,
		"sell_price": 450,
		"accent": Color(1.0, 0.48, 0.16),
		"desc": "Blended berry-spiced honey. Slathering a Honey Tree doubles Rare & Ultra-Rare encounter weights (Resinmaw, Frondart & Gildodon!).",
	},
	"rich_volcanic_mulch": {
		"display_name": "Rich Volcanic Mulch",
		"short_name": "VOLCANIC MULCH",
		"icon_glyph": "🌋",
		"is_key_item": false,
		"price": 500,
		"sell_price": 250,
		"accent": Color(0.56, 0.36, 0.22),
		"desc": "Mineral-rich ash mulch for empty Berry Soil. Grants +2 bonus yield & 50% faster growth!",
	},
	"fossilized_sap_chunk": {
		"display_name": "Fossilized Sap Chunk",
		"short_name": "SAP CHUNK",
		"icon_glyph": "◈",
		"is_key_item": false,
		"price": 2400,
		"sell_price": 1200,
		"accent": Color(1.0, 0.80, 0.26),
		"desc": "Rare glowing resin drop from Berry & Honey Trees. Sells for 1,200 Cr or trades 1-for-1 for any rare battle berry at the Berry Stall!",
	},
	"slightly_warm_rock": {
		"display_name": "Slightly Warm Rock",
		"short_name": "WARM ROCK",
		"icon_glyph": "●",
		"is_key_item": false,
		"price": 500,
		"sell_price": 5,
		"accent": Color(0.62, 0.56, 0.50),
		"desc": "Sold as a '100% genuine Apex Fossil' for 500G. It's a regular rock. Slightly warm, though.",
	},
}

const BERRY_REGROW_BATTLES: int = 3
const BERRY_REGROW_PLAYTIME_SEC: float = 600.0

const BERRIES: Dictionary = {
	"oran_sap_berry": {
		"display_name": "Oran-Sap Berry",
		"short_name": "ORAN-SAP",
		"era": "Triassic",
		"berry_color": Color(0.24, 0.64, 0.98),
		"leaf_tint": Color(0.30, 0.64, 0.28),
		"heal_flat": 25,
		"heal_pct": 0.0,
		"hp_trigger_ratio": 0.50,
		"cures_statuses": [],
		"speed_haste_bonus": 0.0,
		"haste_duration": 0.0,
		"price": 250,
		"desc": "Restores 25 HP. Equippable: auto-eaten at <= 50% HP in PB Ranked battles.",
	},
	"amber_sitrus_berry": {
		"display_name": "Amber-Sitrus Berry",
		"short_name": "AMBER-SITRUS",
		"era": "Triassic",
		"berry_color": Color(0.98, 0.78, 0.20),
		"leaf_tint": Color(0.32, 0.66, 0.26),
		"heal_flat": 0,
		"heal_pct": 0.25,
		"hp_trigger_ratio": 0.50,
		"cures_statuses": [],
		"speed_haste_bonus": 0.0,
		"haste_duration": 0.0,
		"price": 800,
		"desc": "Restores 25% Max HP. Equippable: auto-eaten at <= 50% HP in PB Ranked battles.",
	},
	"cinder_pecha_berry": {
		"display_name": "Cinder-Pecha Berry",
		"short_name": "CINDER-PECHA",
		"era": "Triassic",
		"berry_color": Color(0.96, 0.42, 0.62),
		"leaf_tint": Color(0.38, 0.58, 0.26),
		"heal_flat": 0,
		"heal_pct": 0.0,
		"hp_trigger_ratio": 0.0,
		"cures_statuses": ["poison", "badly_poisoned", "burn"],
		"speed_haste_bonus": 0.0,
		"haste_duration": 0.0,
		"price": 400,
		"desc": "Cures Poison or Burn immediately (Bag use or Held auto-cure in battle).",
	},
	"frost_cheri_berry": {
		"display_name": "Frost-Cheri Berry",
		"short_name": "FROST-CHERI",
		"era": "Jurassic",
		"berry_color": Color(0.94, 0.26, 0.30),
		"leaf_tint": Color(0.24, 0.58, 0.42),
		"heal_flat": 0,
		"heal_pct": 0.0,
		"hp_trigger_ratio": 0.0,
		"cures_statuses": ["paralysis", "freeze"],
		"speed_haste_bonus": 0.0,
		"haste_duration": 0.0,
		"price": 450,
		"desc": "Cures Paralysis or Freeze immediately (Bag use or Held auto-cure in battle).",
	},
	"lum_amber_berry": {
		"display_name": "Lum-Amber Berry",
		"short_name": "LUM-AMBER",
		"era": "Cretaceous",
		"berry_color": Color(0.38, 0.92, 0.54),
		"leaf_tint": Color(0.28, 0.64, 0.36),
		"heal_flat": 0,
		"heal_pct": 0.0,
		"hp_trigger_ratio": 0.0,
		"cures_statuses": ["poison", "badly_poisoned", "burn", "paralysis", "freeze", "sleep"],
		"speed_haste_bonus": 0.0,
		"haste_duration": 0.0,
		"price": 1200,
		"desc": "Cures any status condition once (Bag use or Held auto-cure in battle).",
	},
	"swift_salac_berry": {
		"display_name": "Swift-Salac Berry",
		"short_name": "SWIFT-SALAC",
		"era": "Cretaceous",
		"berry_color": Color(0.34, 0.86, 0.94),
		"leaf_tint": Color(0.24, 0.54, 0.46),
		"heal_flat": 0,
		"heal_pct": 0.0,
		"hp_trigger_ratio": 0.35,
		"cures_statuses": [],
		"speed_haste_bonus": 0.20,
		"haste_duration": 8.0,
		"price": 1400,
		"desc": "Held pinch berry: boosts Move Speed & Cooldown Haste by +20% for 8s below 35% HP.",
	},
}

const EVOLUTION_RELICS: Dictionary = {
	"ember_relic":    { "display_name": "Ember Relic",    "species_id": "kindlony", "into": "pyrodon", "price": 2500, "bp_cost": 16, "desc": "Evolution Relic. Instantly evolves Kindlony into Pyrodon (or Ambree into Pyrobreon)." },
	"tidal_relic":    { "display_name": "Tidal Relic",    "species_id": "finnyx",   "into": "tidalyx", "price": 2500, "bp_cost": 16, "desc": "Evolution Relic. Instantly evolves Finnyx into Mosurge (or Ambree into Maribreon)." },
	"canopy_relic":   { "display_name": "Canopy Relic",   "species_id": "cycylo",   "into": "verdalo", "price": 2500, "bp_cost": 16, "desc": "Evolution Relic. Instantly evolves Cycylo into Frillfern (or Ambree into Florabreon)." },
	"amber_catalyst": { "display_name": "Amber Catalyst", "species_id": "*",        "into": "",        "price": 4000, "bp_cost": 24, "desc": "Universal Evolution Relic. Evolves any eligible creature immediately." },
	# --- Ambree (#494) Elemental Stones, Fossils & Cores ---
	"fire_stone":      { "display_name": "Fire Stone",      "species_id": "ambree", "into": "pyrobreon",  "price": 2100, "bp_cost": 12, "desc": "Radiant magma stone. Evolves Ambree into Pyrobreon and Termite into Pyrovore." },
	"magma_core":      { "display_name": "Magma Core",      "species_id": "ambree", "into": "pyrobreon",  "price": 2400, "bp_cost": 14, "desc": "Volcanic heartstone. Evolves Ambree into Pyrobreon." },
	"water_stone":     { "display_name": "Water Stone",     "species_id": "ambree", "into": "maribreon",  "price": 2100, "bp_cost": 12, "desc": "Translucent tidal stone. Evolves Ambree into Maribreon (and Water-stone species)." },
	"coral_fossil":    { "display_name": "Coral Fossil",    "species_id": "ambree", "into": "maribreon",  "price": 2400, "bp_cost": 14, "desc": "Ancient Panthalassic reef fossil. Evolves Ambree into Maribreon." },
	"thunder_stone":   { "display_name": "Thunder Stone",   "species_id": "ambree", "into": "voltabreon", "price": 2100, "bp_cost": 12, "desc": "Crackling storm stone. Evolves Ambree into Voltabreon (and Thunder-stone species)." },
	"storm_glass":     { "display_name": "Storm Glass",     "species_id": "ambree", "into": "voltabreon", "price": 2400, "bp_cost": 14, "desc": "Fulgurite shard from Galvona. Evolves Ambree into Voltabreon." },
	"leaf_stone":      { "display_name": "Leaf Stone",      "species_id": "ambree", "into": "florabreon", "price": 2100, "bp_cost": 12, "desc": "Verdant fossilized leaf stone. Evolves Ambree into Florabreon (and Leaf-stone species)." },
	"cycad_frond":     { "display_name": "Cycad Frond",     "species_id": "ambree", "into": "florabreon", "price": 2400, "bp_cost": 14, "desc": "Primeval amber-sealed cycad frond. Evolves Ambree into Florabreon." },
	"ice_stone":       { "display_name": "Ice Stone",       "species_id": "ambree", "into": "cryobreon",  "price": 2100, "bp_cost": 12, "desc": "Glacial snowflake stone. Evolves Ambree into Cryobreon." },
	"permafrost":      { "display_name": "Permafrost",      "species_id": "ambree", "into": "cryobreon",  "price": 2400, "bp_cost": 14, "desc": "Ancient Whitecap Village cryo-core. Evolves Ambree into Cryobreon." },
	"hard_stone":      { "display_name": "Hard Stone",      "species_id": "ambree", "into": "lithobreon", "price": 2100, "bp_cost": 12, "desc": "Dense basalt evolution stone. Evolves Ambree into Lithobreon." },
	"amber_fossil":    { "display_name": "Amber Fossil",    "species_id": "ambree", "into": "lithobreon", "price": 2400, "bp_cost": 14, "desc": "Crystallized resin fossil. Evolves Ambree into Lithobreon." },
	"amber_core":      { "display_name": "Amber Core",      "species_id": "ambree", "into": "primebreon", "price": 0,    "bp_cost": 0,  "desc": "Primordial Caldera core. Awakens Ambree into Primebreon without being consumed." },
	"volcanic_core":   { "display_name": "Volcanic Core",   "species_id": "ambree", "into": "pyrobreon",  "price": 2400, "bp_cost": 14, "desc": "Molten subterranean core unearthed from fossil strata. Evolves Fire-stone species and Ambree into Pyrobreon." },
	"moon_stone":      { "display_name": "Moon Stone",      "species_id": "",       "into": "",           "price": 2100, "bp_cost": 12, "desc": "Lunar mineral stone. Evolves Clefairy, Jigglypuff, Nidorina, and Nidorino." },
	"sun_stone":       { "display_name": "Sun Stone",       "species_id": "",       "into": "",           "price": 2100, "bp_cost": 12, "desc": "Radiant solar stone. Evolves Gloom into Bellossom and Sunkern into Sunflora." },
	# --- Operation Synapse Tyranid Bio-Form Evolution Catalysts ---
	"sky_stone":       { "display_name": "Sky Stone",       "species_id": "", "into": "", "price": 2400, "bp_cost": 14, "desc": "Aerodynamic Hive catalyst. Evolves Hormite into Gargoyl or Lv.45+ Warriarch into Winged Hive Tyrant." },
	"dusk_stone":      { "display_name": "Dusk Stone",      "species_id": "", "into": "", "price": 2600, "bp_cost": 16, "desc": "Shadow-resonant Swarm stone. Evolves Genestealth into Broodlord and Ghost/Dark stone species." },
	"synapse_shard":   { "display_name": "Synapse Shard",   "species_id": "", "into": "", "price": 2800, "bp_cost": 16, "desc": "Psychic Hive crystal. Evolves Genestealth into Neurolictor." },
	"deep_core_stone": { "display_name": "Deep Core Stone", "species_id": "", "into": "", "price": 3200, "bp_cost": 18, "desc": "Tectonic subterranean ore. Evolves Lv.40+ Ravenite into Mawloc." },
	"shadow_mantle":   { "display_name": "Shadow Mantle",   "species_id": "", "into": "", "price": 3600, "bp_cost": 20, "desc": "Adaptive chameleon cloak. Evolves Lv.50+ Lictoris into Deathleaper." },
}

const CLASSIC_STONE_EVOLUTIONS: Dictionary = {
	"fire_stone": {
		"eevee": "flareon", "vulpix": "ninetales", "growlithe": "arcanine",
		"pansear": "simisear", "capsakid": "scovillain",
	},
	"volcanic_core": {
		"eevee": "flareon", "vulpix": "ninetales", "growlithe": "arcanine",
		"ambree": "pyrobreon",
	},
	"water_stone": {
		"eevee": "vaporeon", "poliwhirl": "poliwrath", "shellder": "cloyster",
		"staryu": "starmie", "lombre": "ludicolo", "panpour": "simipour",
	},
	"thunder_stone": {
		"eevee": "jolteon", "pikachu": "raichu", "magneton": "magnezone",
		"eelektrik": "eelektross", "charjabug": "vikavolt", "nosepass": "probopass",
	},
	"leaf_stone": {
		"eevee": "leafeon", "gloom": "vileplume", "weepinbell": "victreebel",
		"exeggcute": "exeggutor", "nuzleaf": "shiftry", "pansage": "simisage",
	},
	"ice_stone": {
		"eevee": "glaceon", "vulpix_alola": "ninetales_alola", "sandshrew_alola": "sandslash_alola",
		"cetoddle": "cetitan",
	},
	"moon_stone": {
		"nidorina": "nidoqueen", "nidorino": "nidoking", "clefairy": "clefable",
		"jigglypuff": "wigglytuff", "skitty": "delcatty", "munna": "musharna",
	},
	"sun_stone": {
		"gloom": "bellossom", "sunkern": "sunflora", "cottonee": "whimsicott",
		"petilil": "lilligant", "helioptile": "heliolisk",
	},
	"dusk_stone": {
		"murkrow": "honchkrow", "misdreavus": "mismagius",
		"lampent": "chandelure", "doublade": "aegislash",
	},
}

# Paleo-Tech Fishing Rods (Key Items — Old -> Good -> Super tier progression!)
const FISHING_RODS: Dictionary = {
	"old_paleo_rod": {
		"display_name": "Old Paleo-Rod",
		"tier": 1,
		"flag": "has_old_rod",
		"shiny_mult": 1.0,
		"held_relic_chance": 0.12,
		"bonus_relic_chance": 0.12,
		"desc": "Weathered bamboo-and-amber fishing rod. Press [F] facing water to reel in shallow coastal species.",
	},
	"good_paleo_rod": {
		"display_name": "Good Paleo-Rod",
		"tier": 2,
		"flag": "has_good_rod",
		"shiny_mult": 2.0,
		"held_relic_chance": 0.25,
		"bonus_relic_chance": 0.18,
		"desc": "Carbon-amber telescopic rod. Reaches deeper Mesozoic reef predators and rare shimmering catches.",
	},
	"super_paleo_rod": {
		"display_name": "Super Paleo-Rod",
		"tier": 3,
		"flag": "has_super_rod",
		"shiny_mult": 3.5,
		"held_relic_chance": 0.45,
		"bonus_relic_chance": 0.25,
		"desc": "Master-grade conduit reel. Draws out apex ancient marine predators, held relics & prized rare catches.",
	},
}

const CATCH_ORBS_CATALOG: Dictionary = {
	# Legacy Paleo-Tech Aliases (100% save & QA backward compatible)
	"amber_orb":    { "display_name": "Pokeball",    "price": 200,  "min_trials": 0, "desc": "Classic red-and-white Pokeball for catching wild creatures (1.0x)." },
	"great_orb":    { "display_name": "Great Ball",   "price": 600,  "min_trials": 1, "desc": "Blue-and-red high-performance ball with 1.5x catch rate." },
	"chrono_orb":   { "display_name": "Timer Ball",   "price": 1000, "min_trials": 2, "desc": "Scales from 1x up to 4x as the battle lasts longer." },
	"ultra_orb":    { "display_name": "Ultra Ball",   "price": 1200, "min_trials": 3, "desc": "Charcoal-and-gold ball with 2.0x catch rate." },
	"master_orb":   { "display_name": "Master Ball",  "price": 0,    "min_trials": 99, "desc": "Ultimate purple-and-pink Master Orb that catches any wild creature without fail (100%)." },
	"apex_orb":     { "display_name": "Master Ball",  "price": 0,    "min_trials": 99, "desc": "Ultimate purple-and-pink ball that catches any wild creature without fail (100%)." },
	"dusk_orb":     { "display_name": "Dusk Ball",    "price": 1000, "min_trials": 1, "desc": "3x catch rate at Night or in Caves/Underground." },
	"quick_orb":    { "display_name": "Quick Ball",   "price": 1000, "min_trials": 1, "desc": "5x catch rate on Turn 1 / opening 15s of battle." },
	"heavy_orb":    { "display_name": "Heavy Ball",   "price": 1000, "min_trials": 2, "desc": "Scales up to 4x on heavy titan & sauropod species." },
	"lure_orb":     { "display_name": "Lure Ball",    "price": 1000, "min_trials": 1, "desc": "4x catch rate on aquatic & fishing encounters." },
	"nest_orb":     { "display_name": "Nest Ball",    "price": 1000, "min_trials": 0, "desc": "1x to 4x catch rate on lower-level wild creatures." },
	# Complete Canonical 23-Ball Roster
	"poke_ball":    { "display_name": "Pokeball",    "price": 200,  "min_trials": 0, "desc": "Classic red-and-white Pokeball for catching wild creatures (1.0x)." },
	"great_ball":   { "display_name": "Great Ball",   "price": 600,  "min_trials": 1, "desc": "Blue top with two angled red stripes; 1.5x catch rate." },
	"ultra_ball":   { "display_name": "Ultra Ball",   "price": 1200, "min_trials": 3, "desc": "Charcoal top with yellow U/H band; 2.0x catch rate." },
	"master_ball":  { "display_name": "Master Ball",  "price": 0,    "min_trials": 99, "desc": "Purple top with pink ovals & white M; 100% guaranteed catch." },
	"premier_ball": { "display_name": "Premier Ball", "price": 200,  "min_trials": 0, "desc": "Pure white commemorative ball with crisp red band." },
	"quick_ball":   { "display_name": "Quick Ball",   "price": 1000, "min_trials": 1, "desc": "Bright cyan-blue with yellow X stripes; 5x on Turn 1 / opening 15s." },
	"dusk_ball":    { "display_name": "Dusk Ball",    "price": 1000, "min_trials": 1, "desc": "Forest-green & charcoal spotted; 3x at Night or in Caves/Underground." },
	"timer_ball":   { "display_name": "Timer Ball",   "price": 1000, "min_trials": 2, "desc": "White with red mohawk stripe; scales 1x to 4x over battle duration." },
	"net_ball":     { "display_name": "Net Ball",     "price": 1000, "min_trials": 1, "desc": "Teal top with black intersecting net lines; 3.5x on Water/Bug types." },
	"dive_ball":    { "display_name": "Dive Ball",    "price": 1000, "min_trials": 1, "desc": "Ocean-blue wave crest; 3.5x in Aquatic/Coastal arenas or during Rain." },
	"nest_ball":    { "display_name": "Nest Ball",    "price": 1000, "min_trials": 0, "desc": "Green top with tan stripes; 1x to 4x on lower-level wild creatures." },
	"repeat_ball":  { "display_name": "Repeat Ball",  "price": 1000, "min_trials": 2, "desc": "Red with yellow & black concentric circles; 3.5x on caught Paleodex species." },
	"luxury_ball":  { "display_name": "Luxury Ball",  "price": 1500, "min_trials": 2, "desc": "Sleek jet-black with gold/red bands; doubles Friendship gains at Campfire." },
	"heal_ball":    { "display_name": "Heal Ball",    "price": 400,  "min_trials": 0, "desc": "Pastel pink with cyan/yellow accents; fully restores HP & status on catch." },
	"dream_ball":   { "display_name": "Dream Ball",   "price": 1200, "min_trials": 3, "desc": "Pink/magenta swirl with dark-purple accents; 4x on sleeping targets." },
	"beast_ball":   { "display_name": "Beast Ball",   "price": 2000, "min_trials": 4, "desc": "Deep cobalt with gold lattice struts; 5.0x on Ultra Beasts, 0.2x on all other species." },
	"beast_orb":    { "display_name": "Beast Orb",    "price": 2000, "min_trials": 4, "price_relic_shards": 2, "desc": "Cobalt-and-gold rift orb (2 Relic Shards): 5.0x catch rate on Ultra Beasts, 0.2x on all other species." },
	"heavy_ball":   { "display_name": "Heavy Ball",   "price": 1000, "min_trials": 2, "desc": "Slate-grey with dark-blue recessed rivets; scales up to 4x with weight." },
	"fast_ball":    { "display_name": "Fast Ball",    "price": 1000, "min_trials": 2, "desc": "Red-orange with yellow lightning bolt; 4x on high-Speed targets." },
	"level_ball":   { "display_name": "Level Ball",   "price": 1000, "min_trials": 2, "desc": "Yellow/red/black chevron; scales up to 8x when outleveling the target." },
	"lure_ball":    { "display_name": "Lure Ball",    "price": 1000, "min_trials": 1, "desc": "Teal/blue with red triangular crest; 4x on aquatic/fishing encounters." },
	"moon_ball":    { "display_name": "Moon Ball",    "price": 1000, "min_trials": 2, "desc": "Deep navy-black with yellow crescent moon; 4x on Moon/Eclipse species." },
	"friend_ball":  { "display_name": "Friend Ball",  "price": 1000, "min_trials": 1, "desc": "Leaf-green with red dots & yellow accents; starts Loyalty/Friendship at 200." },
	"love_ball":    { "display_name": "Love Ball",    "price": 1000, "min_trials": 2, "desc": "Soft pink with white heart emblem; 8x on same-species opposite-gender targets." },
}

const HELD_RELIC_CATALOG: Dictionary = {
	"primal_fang":      { "display_name": "Primal Fang",      "price": 3200, "bp_cost": 20, "min_trials": 2, "desc": "+15% Crit & Attack burst + +20% Primal Charge gain." },
	"amber_heart":      { "display_name": "Amber Heart",      "price": 3400, "bp_cost": 22, "min_trials": 2, "desc": "Accelerates Primal Awakening charge rate by +45%." },
	"chrono_capacitor": { "display_name": "Chrono Capacitor", "price": 3600, "bp_cost": 24, "min_trials": 3, "desc": "Reduces real-time move cooldowns by 12% in arena combat." },
	"apex_scarf":       { "display_name": "Apex Scarf",       "price": 4600, "bp_cost": 32, "min_trials": 5, "desc": "Crimson-amber velocity weave. Reduces real-time move cooldowns by 25% (0.85s floor) and boosts move speed by 20%." },
	"geyser_feather":   { "display_name": "Geyser Feather",   "price": 3200, "bp_cost": 20, "min_trials": 2, "desc": "Steam-tempered thermal plume. Reduces real-time move cooldowns by 12% and boosts arena speed by 12%." },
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
	"sweet_strawberry": { "display_name": "Sweet Strawberry", "price": 1200, "bp_cost": 8,  "min_trials": 0, "desc": "Chonk 2.0's prized berry. Restores 33% max HP in a pinch (50% with Gluttony) and boosts Chonk 2.0's Fairy & Normal moves by +20%." },
	"light_clay":       { "display_name": "Light Clay",       "price": 1800, "bp_cost": 12, "min_trials": 2, "desc": "Extends Reflect, Light Screen, and Aurora Veil duration on the field." },
	"lucky_egg":        { "display_name": "Lucky Egg",        "price": 4500, "bp_cost": 30, "min_trials": 4, "desc": "Grants 1.5x EXP from every battle victory." },
	"everstone":        { "display_name": "Everstone",        "price": 1200, "bp_cost": 8,  "min_trials": 0, "desc": "Prevents automatic level-up evolution and passes Nature in the Fossil Nursery." },
	"amber_anchor":     { "display_name": "Amber Anchor",     "price": 1800, "bp_cost": 12, "min_trials": 1, "desc": "Paleo-Tech Everstone relic: locks holder's Nature onto Fossil Nursery Eggs." },
	"destiny_knot":     { "display_name": "Destiny Knot",     "price": 2400, "bp_cost": 16, "min_trials": 1, "desc": "Passes 5 random IVs from parents to Eggs at the Fossil Nursery." },
	"conduit_knot":     { "display_name": "Conduit Knot",     "price": 2800, "bp_cost": 18, "min_trials": 2, "desc": "Paleo-Tech genetic relay: passes 5 random IVs from parents to Nursery Eggs." },
	"macho_brace":      { "display_name": "Macho Brace",      "price": 2000, "bp_cost": 12, "min_trials": 1, "desc": "Doubles Effort Values (EVs) earned from battle." },
	"shed_shell":       { "display_name": "Shed Shell",       "price": 1800, "bp_cost": 12, "min_trials": 1, "desc": "Allows switching out even against Shadow Tag, Arena Trap, or Mean Look." },
	"charred_relic":    { "display_name": "Charred Relic",    "price": 2800, "bp_cost": 18, "min_trials": 2, "desc": "Volcanic ash-forged relic that boosts Fire-type move power by +15%." },
	"damp_amber_shard": { "display_name": "Damp Amber Shard", "price": 2800, "bp_cost": 18, "min_trials": 2, "desc": "Extends Tropical Rain benefits (+20% Water, Swift Swim, Storm Sail, wet slide) for the holder." },
	"conductive_core":  { "display_name": "Conductive Core",  "price": 3000, "bp_cost": 20, "min_trials": 3, "desc": "Charged bronze-amber core that boosts Electric and Steel move power by +15%." },
	"suppressor_plate": { "display_name": "Society Suppressor Plate", "price": 4200, "bp_cost": 28, "min_trials": 3, "desc": "Reversible Preservation Society (Talon Unit) armor relic: transforms holder into ARMORED form (+DEF/+SP.DEF, Battle Armor crit immunity)." },
	# --- 8 Signature Superboss Held Relics (res://data/held_relics.json) ---
	"summit_crest":         { "display_name": "Summit Crest",          "price": 12000, "bp_cost": 80,  "min_trials": 8, "desc": "Forged atop Caldera Summit. +10% all damage, +15% Super-Effective damage, and +1 Crit Stage below 50% HP." },
	"sinnoh_mythic_slate":  { "display_name": "Sinnoh Mythic Slate",   "price": 12000, "bp_cost": 80,  "min_trials": 8, "desc": "Ancient tablet decoded by Cynthia. +15% Dragon, Ground, Steel & Fairy power and +15% Primal Awakening charge." },
	"monarchs_band":        { "display_name": "Monarch's Band",        "price": 12000, "bp_cost": 80,  "min_trials": 8, "desc": "Once per battle, endures any lethal hit at 1 HP and triggers a 10s Monarch Haste (-20% cooldowns, +20% Speed)." },
	"meteorite_core":       { "display_name": "Meteorite Core",        "price": 12000, "bp_cost": 80,  "min_trials": 8, "desc": "Hoenn star-iron core prized by Steven. Reduces incoming damage by 16% and boosts Rock & Steel moves by +15%." },
	"accord_prism":         { "display_name": "Accord Prism",          "price": 12000, "bp_cost": 80,  "min_trials": 8, "desc": "Resonates with Truth & Ideals. +16% Electric, Fire, Dragon & Fused-species damage and +20% Primal Charge rate." },
	"kanto_badge_case":     { "display_name": "Kanto Badge Case",      "price": 12000, "bp_cost": 80,  "min_trials": 8, "desc": "Blue's gleaming Kanto case. Scales real-time move cooldowns by -18% and increases movement speed by +10%." },
	"dragons_cape":         { "display_name": "Dragon's Cape",         "price": 12000, "bp_cost": 80,  "min_trials": 8, "desc": "Lance's crimson wyrm mantle. +16% Dragon & Flying damage, +15% Speed, and negates Burn Attack reduction." },
	"grand_champions_seal": { "display_name": "Grand Champion's Seal", "price": 25000, "bp_cost": 150, "min_trials": 8, "desc": "Awarded for defeating all 7 Superboss Legends. +12% damage, -12% cooldowns, -12% damage taken & +25% Primal Charge." },
	# --- Primal, Origin & Mega Legendary Relics ---
	"red_orb":              { "display_name": "Red Orb",              "price": 15000, "bp_cost": 0, "min_trials": 8, "desc": "Awakens Primal Groudon automatically upon entering battle with Desolate Land." },
	"blue_orb":             { "display_name": "Blue Orb",             "price": 15000, "bp_cost": 0, "min_trials": 8, "desc": "Awakens Primal Kyogre automatically upon entering battle with Primordial Sea." },
	"jade_orb":             { "display_name": "Jade Orb",             "price": 15000, "bp_cost": 0, "min_trials": 8, "desc": "Resonates with Rayquaza's emerald ozone core (+15% Dragon/Flying power & Mega Ascent readiness)." },
	"adamant_crystal":      { "display_name": "Adamant Crystal",      "price": 15000, "bp_cost": 0, "min_trials": 8, "desc": "Transforms Dialga into Dialga-Origin immediately on equip (+20% Dragon/Steel)." },
	"lustrous_globe":       { "display_name": "Lustrous Globe",       "price": 15000, "bp_cost": 0, "min_trials": 8, "desc": "Transforms Palkia into Palkia-Origin immediately on equip (+20% Water/Dragon)." },
	"griseous_core":        { "display_name": "Griseous Core",        "price": 15000, "bp_cost": 0, "min_trials": 8, "desc": "Transforms Giratina into Giratina-Origin immediately on equip (+20% Ghost/Dragon)." },
	"booster_energy":       { "display_name": "Booster Energy",       "price": 4000,  "bp_cost": 0, "min_trials": 6, "desc": "Consumed on entry to trigger Protosynthesis (+30% highest stat, or +25% dash velocity & -20% CD if Speed)." },
	"mewtwonite_x":         { "display_name": "Mewtwonite X",         "price": 15000, "bp_cost": 0, "min_trials": 8, "desc": "Allows Mewtwo to Mega Evolve into Mega Mewtwo X via [R] MEGA (replaces Primal Awakening)." },
	"mewtwonite_y":         { "display_name": "Mewtwonite Y",         "price": 15000, "bp_cost": 0, "min_trials": 8, "desc": "Allows Mewtwo to Mega Evolve into Mega Mewtwo Y via [R] MEGA (replaces Primal Awakening)." },
	# --- 43 Classic & Legendary Mega Stones (Turn-1 [R] MEGA Evolution Replacing PRML) ---
	"venusaurite":       { "display_name": "Venusaurite", "price": 7500, "bp_cost": 24, "min_trials": 4, "desc": "Allows Venusaur to Mega Evolve into Mega Venusaur via [R] MEGA (replaces Primal Awakening)." },
	"charizardite_x":    { "display_name": "Charizardite X", "price": 7500, "bp_cost": 24, "min_trials": 4, "desc": "Allows Charizard to Mega Evolve into Mega Charizard X via [R] MEGA (replaces Primal Awakening)." },
	"charizardite_y":    { "display_name": "Charizardite Y", "price": 7500, "bp_cost": 24, "min_trials": 4, "desc": "Allows Charizard to Mega Evolve into Mega Charizard Y via [R] MEGA (replaces Primal Awakening)." },
	"blastoisinite":     { "display_name": "Blastoisinite", "price": 7500, "bp_cost": 24, "min_trials": 4, "desc": "Allows Blastoise to Mega Evolve into Mega Blastoise via [R] MEGA (replaces Primal Awakening)." },
	"beedrillite":       { "display_name": "Beedrillite", "price": 5400, "bp_cost": 18, "min_trials": 3, "desc": "Allows Beedrill to Mega Evolve into Mega Beedrill via [R] MEGA (replaces Primal Awakening)." },
	"pidgeotite":        { "display_name": "Pidgeotite", "price": 5400, "bp_cost": 18, "min_trials": 3, "desc": "Allows Pidgeot to Mega Evolve into Mega Pidgeot via [R] MEGA (replaces Primal Awakening)." },
	"alakazite":         { "display_name": "Alakazite", "price": 7500, "bp_cost": 24, "min_trials": 4, "desc": "Allows Alakazam to Mega Evolve into Mega Alakazam via [R] MEGA (replaces Primal Awakening)." },
	"slowbronite":       { "display_name": "Slowbronite", "price": 5400, "bp_cost": 18, "min_trials": 3, "desc": "Allows Slowbro to Mega Evolve into Mega Slowbro via [R] MEGA (replaces Primal Awakening)." },
	"gengarite":         { "display_name": "Gengarite", "price": 7500, "bp_cost": 24, "min_trials": 4, "desc": "Allows Gengar to Mega Evolve into Mega Gengar via [R] MEGA (replaces Primal Awakening)." },
	"kangaskhanite":     { "display_name": "Kangaskhanite", "price": 7500, "bp_cost": 24, "min_trials": 4, "desc": "Allows Kangaskhan to Mega Evolve into Mega Kangaskhan via [R] MEGA (replaces Primal Awakening)." },
	"pinsirite":         { "display_name": "Pinsirite", "price": 5400, "bp_cost": 18, "min_trials": 3, "desc": "Allows Pinsir to Mega Evolve into Mega Pinsir via [R] MEGA (replaces Primal Awakening)." },
	"gyaradosite":       { "display_name": "Gyaradosite", "price": 7500, "bp_cost": 24, "min_trials": 4, "desc": "Allows Gyarados to Mega Evolve into Mega Gyarados via [R] MEGA (replaces Primal Awakening)." },
	"aerodactylite":     { "display_name": "Aerodactylite", "price": 5400, "bp_cost": 18, "min_trials": 3, "desc": "Allows Aerodactyl to Mega Evolve into Mega Aerodactyl via [R] MEGA (replaces Primal Awakening)." },
	"ampharosite":       { "display_name": "Ampharosite", "price": 5400, "bp_cost": 18, "min_trials": 3, "desc": "Allows Ampharos to Mega Evolve into Mega Ampharos via [R] MEGA (replaces Primal Awakening)." },
	"steelixite":        { "display_name": "Steelixite", "price": 5400, "bp_cost": 18, "min_trials": 3, "desc": "Allows Steelix to Mega Evolve into Mega Steelix via [R] MEGA (replaces Primal Awakening)." },
	"scizorite":         { "display_name": "Scizorite", "price": 7500, "bp_cost": 24, "min_trials": 4, "desc": "Allows Scizor to Mega Evolve into Mega Scizor via [R] MEGA (replaces Primal Awakening)." },
	"heracronite":       { "display_name": "Heracronite", "price": 5400, "bp_cost": 18, "min_trials": 3, "desc": "Allows Heracross to Mega Evolve into Mega Heracross via [R] MEGA (replaces Primal Awakening)." },
	"houndoominite":     { "display_name": "Houndoominite", "price": 5400, "bp_cost": 18, "min_trials": 3, "desc": "Allows Houndoom to Mega Evolve into Mega Houndoom via [R] MEGA (replaces Primal Awakening)." },
	"tyranitarite":      { "display_name": "Tyranitarite", "price": 10000, "bp_cost": 32, "min_trials": 6, "desc": "Allows Tyranitar to Mega Evolve into Mega Tyranitar via [R] MEGA (replaces Primal Awakening)." },
	"sceptilite":        { "display_name": "Sceptilite", "price": 7500, "bp_cost": 24, "min_trials": 4, "desc": "Allows Sceptile to Mega Evolve into Mega Sceptile via [R] MEGA (replaces Primal Awakening)." },
	"blazikenite":       { "display_name": "Blazikenite", "price": 7500, "bp_cost": 24, "min_trials": 4, "desc": "Allows Blaziken to Mega Evolve into Mega Blaziken via [R] MEGA (replaces Primal Awakening)." },
	"swampertite":       { "display_name": "Swampertite", "price": 7500, "bp_cost": 24, "min_trials": 4, "desc": "Allows Swampert to Mega Evolve into Mega Swampert via [R] MEGA (replaces Primal Awakening)." },
	"gardevoirite":      { "display_name": "Gardevoirite", "price": 7500, "bp_cost": 24, "min_trials": 4, "desc": "Allows Gardevoir to Mega Evolve into Mega Gardevoir via [R] MEGA (replaces Primal Awakening)." },
	"sablenite":         { "display_name": "Sablenite", "price": 5400, "bp_cost": 18, "min_trials": 3, "desc": "Allows Sableye to Mega Evolve into Mega Sableye via [R] MEGA (replaces Primal Awakening)." },
	"mawilite":          { "display_name": "Mawilite", "price": 5400, "bp_cost": 18, "min_trials": 3, "desc": "Allows Mawile to Mega Evolve into Mega Mawile via [R] MEGA (replaces Primal Awakening)." },
	"aggronite":         { "display_name": "Aggronite", "price": 7500, "bp_cost": 24, "min_trials": 4, "desc": "Allows Aggron to Mega Evolve into Mega Aggron via [R] MEGA (replaces Primal Awakening)." },
	"medichamite":       { "display_name": "Medichamite", "price": 5400, "bp_cost": 18, "min_trials": 3, "desc": "Allows Medicham to Mega Evolve into Mega Medicham via [R] MEGA (replaces Primal Awakening)." },
	"manectite":         { "display_name": "Manectite", "price": 5400, "bp_cost": 18, "min_trials": 3, "desc": "Allows Manectric to Mega Evolve into Mega Manectric via [R] MEGA (replaces Primal Awakening)." },
	"sharpedonite":      { "display_name": "Sharpedonite", "price": 5400, "bp_cost": 18, "min_trials": 3, "desc": "Allows Sharpedo to Mega Evolve into Mega Sharpedo via [R] MEGA (replaces Primal Awakening)." },
	"cameruptite":       { "display_name": "Cameruptite", "price": 5400, "bp_cost": 18, "min_trials": 3, "desc": "Allows Camerupt to Mega Evolve into Mega Camerupt via [R] MEGA (replaces Primal Awakening)." },
	"altarianite":       { "display_name": "Altarianite", "price": 5400, "bp_cost": 18, "min_trials": 3, "desc": "Allows Altaria to Mega Evolve into Mega Altaria via [R] MEGA (replaces Primal Awakening)." },
	"banettite":         { "display_name": "Banettite", "price": 5400, "bp_cost": 18, "min_trials": 3, "desc": "Allows Banette to Mega Evolve into Mega Banette via [R] MEGA (replaces Primal Awakening)." },
	"absolite":          { "display_name": "Absolite", "price": 5400, "bp_cost": 18, "min_trials": 3, "desc": "Allows Absol to Mega Evolve into Mega Absol via [R] MEGA (replaces Primal Awakening)." },
	"glalitite":         { "display_name": "Glalitite", "price": 5400, "bp_cost": 18, "min_trials": 3, "desc": "Allows Glalie to Mega Evolve into Mega Glalie via [R] MEGA (replaces Primal Awakening)." },
	"salamencite":       { "display_name": "Salamencite", "price": 10000, "bp_cost": 32, "min_trials": 6, "desc": "Allows Salamence to Mega Evolve into Mega Salamence via [R] MEGA (replaces Primal Awakening)." },
	"metagrossite":      { "display_name": "Metagrossite", "price": 10000, "bp_cost": 32, "min_trials": 6, "desc": "Allows Metagross to Mega Evolve into Mega Metagross via [R] MEGA (replaces Primal Awakening)." },
	"latiasite":         { "display_name": "Latiasite", "price": 15000, "bp_cost": 45, "min_trials": 8, "desc": "Allows Latias to Mega Evolve into Mega Latias via [R] MEGA (replaces Primal Awakening)." },
	"latiosite":         { "display_name": "Latiosite", "price": 15000, "bp_cost": 45, "min_trials": 8, "desc": "Allows Latios to Mega Evolve into Mega Latios via [R] MEGA (replaces Primal Awakening)." },
	"lopunnite":         { "display_name": "Lopunnite", "price": 5400, "bp_cost": 18, "min_trials": 3, "desc": "Allows Lopunny to Mega Evolve into Mega Lopunny via [R] MEGA (replaces Primal Awakening)." },
	"garchompite":       { "display_name": "Garchompite", "price": 10000, "bp_cost": 32, "min_trials": 6, "desc": "Allows Garchomp to Mega Evolve into Mega Garchomp via [R] MEGA (replaces Primal Awakening)." },
	"lucarionite":       { "display_name": "Lucarionite", "price": 7500, "bp_cost": 24, "min_trials": 4, "desc": "Allows Lucario to Mega Evolve into Mega Lucario via [R] MEGA (replaces Primal Awakening)." },
	"galladite":         { "display_name": "Galladite", "price": 7500, "bp_cost": 24, "min_trials": 4, "desc": "Allows Gallade to Mega Evolve into Mega Gallade via [R] MEGA (replaces Primal Awakening)." },
	"diancite":          { "display_name": "Diancite", "price": 15000, "bp_cost": 45, "min_trials": 8, "desc": "Allows Diancie to Mega Evolve into Mega Diancie via [R] MEGA (replaces Primal Awakening)." },
	"ultranecrozium_z":     { "display_name": "Ultranecrozium Z",     "price": 15000, "bp_cost": 0, "min_trials": 8, "desc": "Triggers Ultra Burst on battle entry or PRML for Dusk Mane or Dawn Wings Necrozma, awakening Ultra Necrozma and Light That Burns the Sky." },
	"ultranecrozium_relic": { "display_name": "Ultranecrozium Relic", "price": 15000, "bp_cost": 0, "min_trials": 8, "desc": "Triggers Ultra Burst on battle entry or PRML for Dusk Mane or Dawn Wings Necrozma." },
	"suppressor_armor":     { "display_name": "Suppressor Armor",     "price": 15000, "bp_cost": 0, "min_trials": 8, "desc": "Transforms Mewtwo into Armored Mewtwo (Psychic/Steel) on equip with crit immunity and -10% damage taken." },
	"shadow_core":          { "display_name": "Shadow Core",          "price": 15000, "bp_cost": 0, "min_trials": 8, "desc": "Toggles Lugia, Ho-Oh, or Dialga into Shadow/Primal forms (+20% dmg / -10% Def & SpD) once defeated in the Corrupted Rift." },
	# --- 17 Arceus Multitype Elemental Plates ---
	"flame_plate":  { "display_name": "Flame Plate",  "price": 9000, "bp_cost": 0, "min_trials": 8, "desc": "+20% Fire power. Shifts Arceus's type, palette & Judgment VFX to Fire." },
	"splash_plate": { "display_name": "Splash Plate", "price": 9000, "bp_cost": 0, "min_trials": 8, "desc": "+20% Water power. Shifts Arceus's type, palette & Judgment VFX to Water." },
	"zap_plate":    { "display_name": "Zap Plate",    "price": 9000, "bp_cost": 0, "min_trials": 8, "desc": "+20% Electric power. Shifts Arceus's type, palette & Judgment VFX to Electric." },
	"meadow_plate": { "display_name": "Meadow Plate", "price": 9000, "bp_cost": 0, "min_trials": 8, "desc": "+20% Grass power. Shifts Arceus's type, palette & Judgment VFX to Grass." },
	"icicle_plate": { "display_name": "Icicle Plate", "price": 9000, "bp_cost": 0, "min_trials": 8, "desc": "+20% Ice power. Shifts Arceus's type, palette & Judgment VFX to Ice." },
	"fist_plate":   { "display_name": "Fist Plate",   "price": 9000, "bp_cost": 0, "min_trials": 8, "desc": "+20% Fighting power. Shifts Arceus's type, palette & Judgment VFX to Fighting." },
	"toxic_plate":  { "display_name": "Toxic Plate",  "price": 9000, "bp_cost": 0, "min_trials": 8, "desc": "+20% Poison power. Shifts Arceus's type, palette & Judgment VFX to Poison." },
	"earth_plate":  { "display_name": "Earth Plate",  "price": 9000, "bp_cost": 0, "min_trials": 8, "desc": "+20% Ground power. Shifts Arceus's type, palette & Judgment VFX to Ground." },
	"sky_plate":    { "display_name": "Sky Plate",    "price": 9000, "bp_cost": 0, "min_trials": 8, "desc": "+20% Flying power. Shifts Arceus's type, palette & Judgment VFX to Flying." },
	"mind_plate":   { "display_name": "Mind Plate",   "price": 9000, "bp_cost": 0, "min_trials": 8, "desc": "+20% Psychic power. Shifts Arceus's type, palette & Judgment VFX to Psychic." },
	"insect_plate": { "display_name": "Insect Plate", "price": 9000, "bp_cost": 0, "min_trials": 8, "desc": "+20% Bug power. Shifts Arceus's type, palette & Judgment VFX to Bug." },
	"stone_plate":  { "display_name": "Stone Plate",  "price": 9000, "bp_cost": 0, "min_trials": 8, "desc": "+20% Rock power. Shifts Arceus's type, palette & Judgment VFX to Rock." },
	"spooky_plate": { "display_name": "Spooky Plate", "price": 9000, "bp_cost": 0, "min_trials": 8, "desc": "+20% Ghost power. Shifts Arceus's type, palette & Judgment VFX to Ghost." },
	"draco_plate":  { "display_name": "Draco Plate",  "price": 9000, "bp_cost": 0, "min_trials": 8, "desc": "+20% Dragon power. Shifts Arceus's type, palette & Judgment VFX to Dragon." },
	"dread_plate":  { "display_name": "Dread Plate",  "price": 9000, "bp_cost": 0, "min_trials": 8, "desc": "+20% Dark power. Shifts Arceus's type, palette & Judgment VFX to Dark." },
	"iron_plate":   { "display_name": "Iron Plate",   "price": 9000, "bp_cost": 0, "min_trials": 8, "desc": "+20% Steel power. Shifts Arceus's type, palette & Judgment VFX to Steel." },
	"pixie_plate":  { "display_name": "Pixie Plate",  "price": 9000, "bp_cost": 0, "min_trials": 8, "desc": "+20% Fairy power. Shifts Arceus's type, palette & Judgment VFX to Fairy." },
	# --- Amber Hollow Exclusive Relics ---
	"amber_claw":    { "display_name": "Amber Claw",    "price": 5200, "bp_cost": 0, "min_trials": 1, "desc": "Fossilized raptor talon (+1 Crit stage & +12% Physical Attack)." },
	"obsidian_lens": { "display_name": "Obsidian Lens", "price": 5200, "bp_cost": 0, "min_trials": 1, "desc": "Volcanic glass focus lens (+1 Crit stage & +12% Special Attack)." },
	"tidal_shell":   { "display_name": "Tidal Shell",   "price": 5200, "bp_cost": 0, "min_trials": 1, "desc": "Ancient ammonite shell (+20% Water power & 3% periodic HP recovery)." },
	"focus_fossil":  { "display_name": "Focus Fossil",  "price": 5600, "bp_cost": 0, "min_trials": 2, "desc": "Endures one lethal hit from full HP and boosts Rock/Ground moves by 12%." },
	# --- Classic Homage Signature Relics ---
	"red_scale":        { "display_name": "Red Scale",        "price": 8000,  "bp_cost": 0, "min_trials": 4, "desc": "A gleaming crimson scale shed by the legendary red serpent of Port Nautilus (+15% Water/Dragon power)." },
	"sun_forged_relic": { "display_name": "Sun-Forged Relic", "price": 12000, "bp_cost": 0, "min_trials": 8, "desc": "Champion Alder's blazing keepsake (+15% Fire/Bug power and +12% Primal Charge)." },
	# --- Ambree (#494) Held Evolution Items (+20% Type Power & Level 30 Evolution Catalyst) ---
	"black_belt":    { "display_name": "Black Belt",    "price": 2200, "bp_cost": 12, "min_trials": 1, "desc": "+20% Fighting power. Evolves Ambree into Brawbreon at Level 30+." },
	"poison_barb":   { "display_name": "Poison Barb",   "price": 2200, "bp_cost": 12, "min_trials": 1, "desc": "+20% Poison power. Evolves Ambree into Venobreon at Level 30+." },
	"soft_sand":     { "display_name": "Soft Sand",     "price": 2200, "bp_cost": 12, "min_trials": 1, "desc": "+20% Ground power. Evolves Ambree into Terrabreon at Level 30+." },
	"silver_powder": { "display_name": "Silver Powder", "price": 2200, "bp_cost": 12, "min_trials": 1, "desc": "+20% Bug power. Evolves Ambree into Chitinbreon at Level 30+." },
	"spell_tag":     { "display_name": "Spell Tag",     "price": 2200, "bp_cost": 12, "min_trials": 1, "desc": "+20% Ghost power. Evolves Ambree into Spectbreon at Night (Level 30+)." },
	"dragon_scale":  { "display_name": "Dragon Scale",  "price": 2600, "bp_cost": 16, "min_trials": 2, "desc": "+20% Dragon power. Evolves Ambree into Dracobreon at Level 30+." },
	"metal_coat":    { "display_name": "Metal Coat",    "price": 2600, "bp_cost": 16, "min_trials": 2, "desc": "+20% Steel power. Evolves Ambree into Ferrobreon at Level 30+." },
}

const FIELD_HUNTING_ITEMS: Dictionary = {
	"scent_repel": {
		"display_name": "Scent Repel",
		"kind": "repel",
		"steps": 100,
		"price": 350,
		"desc": "For 100 steps, suppresses wild encounters below your lead party member's level.",
	},
	"repel": {
		"display_name": "Repel",
		"kind": "repel",
		"steps": 100,
		"price": 350,
		"desc": "For 100 steps, lower-level overworld creatures actively ignore or hop away from you.",
	},
	"super_repel": {
		"display_name": "Super Repel",
		"kind": "repel",
		"steps": 200,
		"price": 650,
		"desc": "For 200 steps, lower-level overworld creatures actively ignore or hop away from you.",
	},
	"max_repel": {
		"display_name": "Max Repel",
		"kind": "repel",
		"steps": 250,
		"price": 900,
		"desc": "For 250 steps, suppresses all wild encounters below your lead party member's level.",
	},
	"amber_lure": {
		"display_name": "Amber Lure",
		"kind": "lure",
		"steps": 150,
		"price": 500,
		"desc": "For 150 steps, raises overworld spawn cap (+2/zone), boosts Rare Spawns & grants +1 Shiny reroll.",
	},
	"super_amber_lure": {
		"display_name": "Super Amber Lure",
		"kind": "lure",
		"steps": 250,
		"price": 900,
		"desc": "For 250 steps, raises overworld spawn cap (+2/zone), boosts Rare Spawns & grants +1 Shiny reroll.",
	},
	"amber_shard": {
		"display_name": "Amber Shard",
		"kind": "treasure",
		"steps": 0,
		"price": 1200,
		"desc": "Crystallized crimson-gold shard dropped by Apex/Alpha creatures. Prized by Basin traders.",
	},
	"ember_shard": {
		"display_name": "Ember Shard",
		"kind": "treasure",
		"steps": 0,
		"price": 650,
		"desc": "Warm volcanic Triassic shard unearthed along Cycad Trail. Prized by relic smiths and Tech-Marts.",
	},
	"amber_mosquito": {
		"display_name": "Amber Mosquito",
		"kind": "treasure",
		"steps": 0,
		"price": 2400,
		"desc": "Flawless golden amber sphere preserving a pristine prehistoric insect specimen inside.",
	},
	"volcanic_core": {
		"display_name": "Volcanic Core",
		"kind": "evolution_stone",
		"steps": 0,
		"price": 1800,
		"desc": "Molten-veined basalt Evolution Stone radiating intense Triassic geothermal energy.",
	},
}

const ALPHA_LOOT_TABLE: Array[String] = [
	"amber_shard",
	"amber_shard",
	"fossilized_sap_chunk",
	"amber_nectar",
	"leftovers",
	"life_orb",
	"focus_sash",
	"choice_band",
]

enum PokerusState {
	NONE = 0,
	ACTIVE = 1,
	CURED = 2,
}

const POKERUS_CONTRACTION_DENOM: int = 1024
const POKERUS_SPREAD_CHANCE: float = 0.33

const KEY_ITEMS_CATALOG: Dictionary = {
	"bicycle": {
		"display_name": "Paleo-Bike",
		"flag": "own_paleo_bike",
		"desc": "Master Cog's All-Terrain Amber-Drive Paleo-Bike (1.7x speed). Press [B] outdoors to mount or dismount and [Space] to Acro-Hop!",
	},
	"amber_drive_sprocket": {
		"display_name": "Amber-Drive Sprocket",
		"flag": "syndicate_sprocket_recovered",
		"desc": "Master Cog's precision amber-alloy drive gear recovered from Preservation Society grunts. Return it to Basalt Wheelworks!",
	},
	"amber_cutter": {
		"display_name": "Amber-Edge Cutter",
		"flag": "has_amber_cutter",
		"desc": "Resonance-honed prehistoric shears that slice dense Triassic cycad briars blocking Kindle Isles shortcuts.",
	},
	"tide_raft": {
		"display_name": "Tide-Strider Raft",
		"flag": "has_tide_raft",
		"desc": "Collapsible amber-buoy raft built to cross geothermal straits and Jurassic marsh channels.",
	},
	"cliff_claw": {
		"display_name": "Obsidian Cliff Claw",
		"flag": "has_cliff_claw",
		"desc": "Forged obsidian grappling claws for scaling sheer Cretaceous basalt walls to Pteros Peak and The Caldera.",
	},
	"molten_core": {
		"display_name": "Molten Core Relic",
		"flag": "has_molten_core",
		"desc": "A volcanic obsidian heart pulsing with Triassic mantle heat. Unseals the Caldera Magma Vault pedestal.",
	},
	"ptero_whistle": {
		"display_name": "Ptero-Whistle",
		"flag": "has_ptero_whistle",
		"desc": "Carved amber wind-flute that summons a Sky-Pteranodon for instant Fast Travel across discovered Kindle Isles.",
	},
	"synapse_dampener": {
		"display_name": "Synapse Dampener",
		"flag": "has_synapse_dampener",
		"desc": "Paleo-Tech psychic resonator that shields your squad inside the Basalt Chasm Chrono-Rift.",
	},
	"hive_mind_master_emblem": {
		"display_name": "Synapse Medal",
		"flag": "has_hive_mind_master_emblem",
		"desc": "Mythic crest forged after conquering the Swarmlord inside the Basalt Chasm Chrono-Rift.",
	},
	"cryo_shard": {
		"display_name": "Cryo Shard Relic",
		"flag": "has_cryo_shard",
		"desc": "A razor-cold prism crystallized in absolute-zero permafrost. Unseals the Whitecap Village Permafrost Chasm.",
	},
	"storm_glass_prism": {
		"display_name": "Storm-Glass Prism",
		"flag": "has_storm_glass_prism",
		"desc": "An ozone-charged emerald crystal forged by sky-pillar lightning. Unseals Pteros Peak's Sky-Spine Pillar.",
	},
	"sun_plume_crest": {
		"display_name": "Sun-Plume Crest",
		"flag": "has_sun_plume_crest",
		"desc": "A hammered-gold Cretaceous sun medallion inlaid with quetzal jade plumes, attuned at Cycadia's Ancient Sun-Dial Obelisk. Awakens Quetzalquaza atop the Solar-Amber Ziggurat.",
	},
	"apex_resonance_key": {
		"display_name": "Apex Resonance Key",
		"flag": "has_apex_resonance_key",
		"desc": "A carved aged-bronze fossil tuning key vibrating with temporal amber waves. Unseals the Ancient Columned Ruins.",
	},
	"abyssal_tide_orb": {
		"display_name": "Abyssal Tide Orb",
		"flag": "has_abyssal_tide_orb",
		"desc": "A bioluminescent sapphire relic pulled from Panthalassic trenches. Unseals Port Nautilus's Abyssal Sea-Cave.",
	},
	"bone_flute": {
		"display_name": "Bone Flute",
		"flag": "has_bone_flute",
		"desc": "A carved prehistoric bone flute whose resonant melody awakens slumbering wild dinosaurs outdoors.",
	},
	"amber_flute": {
		"display_name": "Amber Flute",
		"flag": "has_amber_flute",
		"desc": "A golden resin-cast flute whose resonant melody awakens slumbering Snorlax blocking Kindle Isles trails.",
	},
	"odd_keystone": {
		"display_name": "Odd Keystone",
		"flag": "has_odd_keystone",
		"desc": "A weathered stone humming with 108 restless spirits. Fits neatly inside the Hallowed Cairn at the Bone Cathedral.",
	},
	"cosmic_meteorite": {
		"display_name": "Cosmic Meteorite",
		"flag": "has_cosmic_meteorite",
		"desc": "A warm extraterrestrial stone humming with psychic DNA resonance. Use anywhere outdoors to shift Deoxys between Normal, Attack, Defense, and Speed Formes.",
	},
	"gracidea": {
		"display_name": "Gracidea",
		"flag": "has_gracidea",
		"desc": "A bouquet of gratitude blossoms. Toggles Shaymin between Land Forme and Sky Forme.",
	},
	"prison_bottle": {
		"display_name": "Prison Bottle",
		"flag": "has_prison_bottle",
		"desc": "An ancient golden seal vessel. Toggles Hoopa between Confined and Unbound Forme.",
	},
	"reveal_glass": {
		"display_name": "Reveal Glass",
		"flag": "has_reveal_glass",
		"desc": "A mystic mirror revealing true shapes. Toggles Tornadus, Thundurus, Landorus, and Enamorus between Incarnate and Therian Formes.",
	},
	"dna_splicers": {
		"display_name": "DNA Splicers",
		"flag": "has_dna_splicers",
		"desc": "A resonant twin-helix splicer that fuses Kyurem with Reshiram or Zekrom — and cleanly separates them.",
	},
	"n_solarizer": {
		"display_name": "N-Solarizer",
		"flag": "has_n_solarizer",
		"desc": "A radiant solar core machine that fuses Necrozma with Solgaleo into Dusk Mane Necrozma — or separates them.",
	},
	"n_lunarizer": {
		"display_name": "N-Lunarizer",
		"flag": "has_n_lunarizer",
		"desc": "A lunar resonance machine that fuses Necrozma with Lunala into Dawn Wings Necrozma — or separates them.",
	},
	"reins_of_unity": {
		"display_name": "Reins of Unity",
		"flag": "has_reins_of_unity",
		"desc": "Crowned steed reins uniting Calyrex with Glastrier or Spectrier — and cleanly separating them.",
	},
	"zygarde_cube": {
		"display_name": "Zygarde Cube",
		"flag": "has_zygarde_cube",
		"desc": "An emerald hexagonal containment cube that converges Zygarde (#718) into Zygarde Complete Forme — or reverts it cleanly.",
	},
	"tricore_splicer": {
		"display_name": "Tri-Core Splicer",
		"flag": "has_tricore_splicer",
		"desc": "A carved bronze paleo-tech tri-helix splicer that fuses the 3 Fossil Legendaries (Ignisaur Prime, Voltrax Prime & K-Pg Apex) into K-Pg Apex Sovereign — and cleanly separates all three.",
	},
	"lunar_feather": {
		"display_name": "Lunar Feather",
		"flag": "has_lunar_feather",
		"desc": "A radiant crescent-tinted plume resonant with Caldera Observatory's astrolabe. Calms nightmares and attunes the Roamer Radar to Cresselia.",
	},
	"old_amber_chart": {
		"display_name": "Old Amber Chart",
		"flag": "has_old_amber_chart",
		"desc": "Prof. von Valencius's weathered field map pinpointing Fernhollow Clearing — a hidden cycad sanctuary frequented by the mythical Mew.",
	},
	"grand_accord_crown": {
		"display_name": "Grand Accord Crown",
		"flag": "has_grand_accord_crown",
		"desc": "A radiant aged-bronze and amber diadem forged from all 10 Triple Fusion Accord Seals at the Kindle Museum Trophy Wing.",
	},
}

const RARE_EGG_MOVES_POOL: Array[String] = [
	"quick_attack",
	"aqua_jet",
	"flame_charge",
	"dragon_claw",
	"rock_slide",
	"ice_beam",
	"crunch",
	"iron_head",
	"energy_ball",
	"earth_power",
	"air_slash",
	"shadow_ball",
]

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
		"reward_label": "₽1,500 + 5x Ultra Ball + 2x HP Up",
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
		"reward_label": "₽2,500 + Chrono Capacitor + 3x Carbos",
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
		"reward_label": "₽4,000 + 2x Amber Catalyst + 5x Full Restore",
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
		"reward_label": "SHINY CHARM + ₽5,000 + 25 BP",
	},
	{
		"id": "bounty_revive_3_fossils",
		"category": "bounty",
		"title": "Revival Matrix Pioneer",
		"description": "Revive 3 ancient fossils at Prof. von Valencius's Revival Matrix.",
		"target": 3,
		"reward_currency": 2000,
		"reward_bp": 0,
		"reward_items": { "amber_heart": 1 },
		"reward_label": "₽2,000 + Amber Heart Relic",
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
		"reward_label": "₽2,000 + Primal Fang Relic",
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
		"reward_label": "₽2,500 + Resonance Amp Module",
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
	# --- Act I (Triassic Basin — South & West Coast) ---
	{
		"zone_id": "fernhollow",
		"region_id": "mesozoic_basin",
		"display_name": "Fernhollow",
		"short_label": "FERNHOLLOW",
		"subtitle": "South-Central Coastal Starter Town",
		"node_kind": "starter_town",
		"act": 1,
		"era": "Triassic",
		"map_pos": Vector2(0.41, 0.78),
		"label_anchor": "S",
		"scene_path": "res://scenes/overworld/fernhollow.tscn",
		"fast_travel_spawn_id": "FernhollowSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "",
		"arena_name": "",
		"connected_ids": ["basalt_haven"],
		"skybridge_ids": [],
		"ferry_ids": [],
		"shortcut_ids": [],
		"route_tags": ["R1 -> Basalt Haven"],
		"facilities": ["LAB", "MED", "CAMP", "HOUSES", "PRESERVE"],
		"facility_list": ["Prof. von Valencius's Field Station", "Med-Bay & Battle Dojo", "Basalt Wheelworks", "Amber Preserve Sanctuary Gate", "Kindle Campfire Overlook"],
		"legendary_id": "",
		"legendary_required_flag": "",
		"description": "Twin-bank river town housing Field Station, Med-Bay, Battle Dojo, Basalt Wheelworks & eastern trail gate to the secluded Amber Preserve Sanctuary.",
	},
	{
		"zone_id": "basalt_haven",
		"region_id": "mesozoic_basin",
		"display_name": "Basalt Haven",
		"short_label": "BASALT HAVEN",
		"subtitle": "Coastal Starter Village",
		"node_kind": "major_city",
		"act": 1,
		"era": "Triassic",
		"map_pos": Vector2(0.17, 0.76),
		"label_anchor": "S",
		"scene_path": "res://scenes/overworld/basalt_haven.tscn",
		"fast_travel_spawn_id": "BasaltHavenSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "",
		"arena_name": "",
		"connected_ids": ["fernhollow", "ochrebasin"],
		"skybridge_ids": [],
		"ferry_ids": ["tideglass_cove"],
		"shortcut_ids": [],
		"route_tags": ["R1", "R2", "FERRY -> Port Nautilus"],
		"facilities": ["LAB", "HOME", "RIVAL", "TRAIL", "FERRY"],
		"facility_list": ["Prof. von Valencius's Lab", "Player's & Rival Rory's Houses", "Village Cottages & Fishing Pier", "Gilded Anomaly Outskirts Gate", "North Arch -> Route 1"],
		"legendary_id": "",
		"legendary_required_flag": "",
		"description": "Peaceful coastal starter village featuring Prof. von Valencius's Lab, Player's & Rival Rory's Houses, unique cottages & the western Gilded Trail rumored to shimmer at dusk.",
	},
	{
		"zone_id": "ochrebasin",
		"region_id": "mesozoic_basin",
		"display_name": "Ochre Town",
		"short_label": "OCHRE TOWN",
		"subtitle": "The Basin Crossroads",
		"node_kind": "trial_town",
		"act": 1,
		"era": "Triassic",
		"map_pos": Vector2(0.28, 0.59),
		"label_anchor": "W",
		"scene_path": "res://scenes/overworld/ochrebasin.tscn",
		"fast_travel_spawn_id": "OchrebasinSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "trial_01_taro",
		"arena_name": "BASALT STADIUM",
		"connected_ids": ["basalt_haven", "whaleback_viaduct"],
		"skybridge_ids": [],
		"ferry_ids": [],
		"shortcut_ids": [],
		"route_tags": ["R2", "R3 (Amber Spine)"],
		"facilities": ["TRIAL", "EXCAVATION", "MED", "FOSSILS", "SMITHY", "STEVEN"],
		"facility_list": ["Basalt Stadium (Trial I)", "Paleo-Excavation Guildhouse", "Champion Steven Stone (Lv. 76-79)", "Chonk 2.0 Quarry & Oasis Berry Stall", "Apricorn Smithy, Med-Bay & Tech-Mart"],
		"legendary_id": "",
		"legendary_required_flag": "",
		"description": "Primary Paleo-Tech crossroads hosting Warden Monty's Basalt Stadium (Trial I), Excavation Guildhouse, Apricorn Smithy, Chonk 2.0 & Hoenn Champion Steven Stone.",
	},
	{
		"zone_id": "whaleback_viaduct",
		"region_id": "mesozoic_basin",
		"display_name": "Whaleback Viaduct",
		"short_label": "WHALEBACK",
		"subtitle": "Old ore line • Fossil Sound",
		"node_kind": "landmark",
		"act": 1,
		"era": "Triassic",
		"map_pos": Vector2(0.22, 0.515),
		"label_anchor": "E",
		"scene_path": "res://scenes/overworld/whaleback_viaduct.tscn",
		"fast_travel_spawn_id": "WhalebackSpawn",
		"can_fast_travel": false,
		"linked_trial_id": "",
		"arena_name": "",
		"connected_ids": ["ochrebasin", "sparkcrag", "bellwick"],
		"skybridge_ids": [],
		"ferry_ids": [],
		"shortcut_ids": [],
		"route_tags": ["R3 (Amber Spine)"],
		"facilities": ["BRIDGE", "LOOKOUT"],
		"facility_list": ["Signal keeper Kit", "Bellwick junction"],
		"legendary_id": "",
		"legendary_required_flag": "",
		"description": "The old ore bridge between Ochre Town and Galvona. Take the north path on the Galvona bank to Bellwick.",
	},
	{
		"zone_id": "bellwick",
		"region_id": "mesozoic_basin",
		"display_name": "Bellwick",
		"short_label": "BELLWICK",
		"subtitle": "Whistle works • Nursery inlet",
		"node_kind": "major_city",
		"act": 1,
		"era": "Triassic",
		"map_pos": Vector2(0.063, 0.395),
		"label_anchor": "N",
		"scene_path": "res://scenes/overworld/bellwick.tscn",
		"fast_travel_spawn_id": "BellwickSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "",
		"arena_name": "",
		"connected_ids": ["whaleback_viaduct"],
		"skybridge_ids": [],
		"ferry_ids": [],
		"shortcut_ids": [],
		"route_tags": ["R3 (Amber Spine)"],
		"facilities": ["FISHING", "ARCHIVE", "MOVE REMINDER"],
		"facility_list": ["East Bank Sound Archive", "West Bank Whistle Works", "Net Loft", "Rib Pier"],
		"legendary_id": "",
		"legendary_required_flag": "",
		"description": "A fishing town on two banks. Its retired railway whistles are teaching hatchlings to find the sea.",
	},
	{
		"zone_id": "sparkcrag",
		"region_id": "mesozoic_basin",
		"display_name": "Galvona City",
		"short_label": "GALVONA",
		"subtitle": "Storm-Glass Metropolis & Society HQ",
		"node_kind": "trial_town",
		"act": 1,
		"era": "Triassic",
		"map_pos": Vector2(0.16, 0.44),
		"label_anchor": "N",
		"scene_path": "res://scenes/overworld/sparkcrag_city.tscn",
		"fast_travel_spawn_id": "SparkcragSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "trial_02_mirei",
		"arena_name": "STORM-GLASS ARENA",
		"connected_ids": ["whaleback_viaduct", "ashcradle"],
		"skybridge_ids": [],
		"ferry_ids": [],
		"shortcut_ids": [],
		"route_tags": ["R3", "R4 -> Kilnwick"],
		"facilities": ["TRIAL", "HQ", "MART", "RELICS", "MED", "GUILD"],
		"facility_list": ["Preservation Society HQ Tower", "Storm-Glass Arena (Trial II)", "Amber Exchange & Skyscraper District", "Galvona Guildhall", "Trading Post (Held Relics)", "Galvona Med-Bay"],
		"legendary_id": "",
		"legendary_required_flag": "",
		"description": "Bustling Storm-Glass skyscraper metropolis housing the towering Preservation Society HQ, Storm-Glass Arena, Galvona Guildhall, Trading Post & Amber Exchange Tower.",
	},
	{
		"zone_id": "ashcradle",
		"region_id": "mesozoic_basin",
		"display_name": "Kilnwick",
		"short_label": "KILNWICK",
		"subtitle": "Inner West Caldera Foothills",
		"node_kind": "trial_town",
		"act": 1,
		"era": "Triassic",
		"map_pos": Vector2(0.37, 0.48),
		"label_anchor": "N",
		"scene_path": "res://scenes/overworld/ashcradle.tscn",
		"fast_travel_spawn_id": "AshcradleSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "trial_03_garrick",
		"arena_name": "CALDERA ARENA",
		"connected_ids": ["sparkcrag", "bogstilt"],
		"skybridge_ids": [],
		"ferry_ids": [],
		"shortcut_ids": ["rimwatch_camp"],
		"route_tags": ["R4", "R5", "PASS -> Rimwatch"],
		"facilities": ["TRIAL", "MED", "TUTOR", "SPRINGS", "ASH"],
		"facility_list": ["Caldera Arena (Trial III)", "World Monarch Ash (Lv. 80-84)", "Hot-Spring Med-Bay & Mineral Bath", "Lavaridge Herb Apothecary & Ember Smith"],
		"legendary_id": "ignition_fossil",
		"legendary_required_flag": "act1_korr_relay_cleared",
		"description": "Volcanic forge town hosting Warden Hector's Caldera Arena (Trial III), Hot-Spring Med-Bay, Ember Smith & World Monarch Ash on the central forge island.",
	},
	# --- Act II (Jurassic Expanse — North & East Ring) ---
	{
		"zone_id": "bogstilt",
		"region_id": "mesozoic_basin",
		"display_name": "Bogstilt",
		"short_label": "BOGSTILT",
		"subtitle": "Northwest Jurassic Stilt-Marsh",
		"node_kind": "trial_town",
		"act": 2,
		"era": "Jurassic",
		"map_pos": Vector2(0.25, 0.27),
		"label_anchor": "W",
		"scene_path": "res://scenes/overworld/bogstilt.tscn",
		"fast_travel_spawn_id": "BogstiltSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "trial_04_soren",
		"arena_name": "MIRE ARENA",
		"connected_ids": ["ashcradle", "frosthearth"],
		"skybridge_ids": [],
		"ferry_ids": [],
		"shortcut_ids": [],
		"route_tags": ["R5", "R6 (Mirewatch Cabin)"],
		"facilities": ["TRIAL", "CAMP", "HERBS", "MED"],
		"facility_list": ["Mire Arena (Trial IV)", "Kindle Campfire Dock", "Marsh Herbalist Hut", "Stilt-House Med-Bay"],
		"legendary_id": "",
		"legendary_required_flag": "",
		"description": "Northwest stilt-house marsh village featuring the Mire Arena (Trial IV), Kindle Campfire Dock & Herbalist Hut.",
	},
	{
		"zone_id": "tideglass_cove",
		"region_id": "mesozoic_basin",
		"display_name": "Port Nautilus",
		"short_label": "PORT NAUTILUS",
		"subtitle": "Northeast Reef Harbor City",
		"node_kind": "major_city",
		"act": 2,
		"era": "Jurassic",
		"map_pos": Vector2(0.79, 0.25),
		"label_anchor": "N",
		"scene_path": "res://scenes/overworld/tideglass_cove.tscn",
		"fast_travel_spawn_id": "TideglassCoveSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "trial_05_yara",
		"arena_name": "REEF ARENA",
		"connected_ids": ["frosthearth", "cycad_spire"],
		"skybridge_ids": [],
		"ferry_ids": ["basalt_haven"],
		"shortcut_ids": [],
		"route_tags": ["R7", "R8", "FERRY -> Basalt Haven"],
		"facilities": ["TRIAL", "DOJO", "CYNTHIA", "ALDER", "LAGOON", "FERRY"],
		"facility_list": ["Reef Arena (Trial V) & Deep-Tide Sea-Cave", "Seaside Villa & Harbor Overlook", "Beach Cottage & Crimson Lagoon", "Battle Dojo, Maritime Museum & Harbor Mart", "Ferry Dock -> Basalt Haven & Preserve Boatman"],
		"legendary_id": "",
		"legendary_required_flag": "",
		"description": "Major northeast coastal harbor hosting Reef Arena (Trial V), Seaside Villa, Beach Cottage, storm-churned Crimson Lagoon, Deep-Tide Shrine & Battle Dojo.",
	},
	{
		"zone_id": "frosthearth",
		"region_id": "mesozoic_basin",
		"display_name": "Whitecap Village",
		"short_label": "WHITECAP VILLAGE",
		"subtitle": "Far North Glacial Ridge",
		"node_kind": "trial_town",
		"act": 2,
		"era": "Jurassic",
		"map_pos": Vector2(0.42, 0.17),
		"label_anchor": "N",
		"scene_path": "res://scenes/overworld/frosthearth.tscn",
		"fast_travel_spawn_id": "FrosthearthSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "trial_06_cael",
		"arena_name": "GLACIER ARENA",
		"connected_ids": ["bogstilt", "tideglass_cove", "cycad_spire"],
		"skybridge_ids": [],
		"ferry_ids": [],
		"shortcut_ids": [],
		"route_tags": ["R6 (Rest)", "R7", "HIGHLAND (Rest)"],
		"facilities": ["TRIAL", "COUNCIL", "MED", "LONGHOUSE"],
		"facility_list": ["Glacier Arena (Trial VI)", "Circuit Council Outpost", "Thermal Longhouses", "Alpine Med-Bay"],
		"legendary_id": "",
		"legendary_required_flag": "",
		"description": "Far north alpine ridge housing the Glacier Arena (Trial VI), Thermal Longhouses, Circuit Council Outpost & Med-Bay.",
	},
	# --- Act III (Cretaceous Apex — East Canopy, Southeast Cliffs & Caldera Summit) ---
	{
		"zone_id": "cycad_spire",
		"region_id": "mesozoic_basin",
		"display_name": "Cycadia",
		"short_label": "CYCADIA",
		"subtitle": "East Canopy Jungle Sanctuary",
		"node_kind": "trial_town",
		"act": 3,
		"era": "Cretaceous",
		"map_pos": Vector2(0.84, 0.45),
		"label_anchor": "S",
		"scene_path": "res://scenes/overworld/cycad_spire.tscn",
		"fast_travel_spawn_id": "CycadSpireSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "trial_07_orin",
		"arena_name": "CANOPY ARENA",
		"connected_ids": ["tideglass_cove", "frosthearth", "drakeperch"],
		"skybridge_ids": [],
		"ferry_ids": [],
		"shortcut_ids": [],
		"route_tags": ["R8", "R9 -> Pteros Peak", "Canopy Rest"],
		"facilities": ["TRIAL", "CRUCIBLE", "RELICS", "N"],
		"facility_list": ["Canopy Arena (Trial VII)", "Natural Harmonia N (Lv. 77-80)", "Fuse Crucible Splicer Lab", "Rare Relic Trader & Suspended Treehouses"],
		"legendary_id": "conduit_fossil",
		"legendary_required_flag": "act2_hub_lockdown_cleared",
		"description": "Spiral canopy skybridge village featuring Canopy Arena (Trial VII), Fuse Crucible Splicer Lab, Rare Relic Trader & Natural Harmonia N on the upper overlook.",
	},
	{
		"zone_id": "drakeperch",
		"region_id": "mesozoic_basin",
		"display_name": "Pteros Peak",
		"short_label": "PTEROS PEAK",
		"subtitle": "Southeast Citadel Cliffs",
		"node_kind": "major_city",
		"act": 3,
		"era": "Cretaceous",
		"map_pos": Vector2(0.80, 0.72),
		"label_anchor": "S",
		"scene_path": "res://scenes/overworld/drakeperch.tscn",
		"fast_travel_spawn_id": "DrakeperchSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "trial_08_draka",
		"arena_name": "APEX ARENA",
		"connected_ids": ["cycad_spire", "rimwatch_camp"],
		"skybridge_ids": ["rimwatch_camp"],
		"ferry_ids": [],
		"shortcut_ids": [],
		"route_tags": ["R9", "R10 -> Camp Cretacea"],
		"facilities": ["TRIAL", "COLOSSEUM", "BLUE", "SHRINE", "MART"],
		"facility_list": ["Apex Arena (Trial VIII) & Rayquaza Pillar", "Apex Battle Colosseum & Champion Blue (Lv. 76-79)", "Veteran Trainer Lodge & Elite Mart", "Citadel Med-Bay"],
		"legendary_id": "extinction_fossil",
		"legendary_required_flag": "act3_spire_breached",
		"description": "Fortified twin-arena citadel hosting Apex Arena (Trial VIII), Apex Battle Colosseum, Kanto Champion Blue, Rayquaza Sky-Spine Pillar & Elite Mart.",
	},
	{
		"zone_id": "rimwatch_camp",
		"region_id": "mesozoic_basin",
		"display_name": "Camp Cretacea",
		"short_label": "CAMP CRETACEA",
		"subtitle": "Caldera Rim Endgame Hub",
		"node_kind": "endgame_hub",
		"act": 3,
		"era": "Cretaceous",
		"map_pos": Vector2(0.62, 0.72),
		"label_anchor": "W",
		"scene_path": "res://scenes/overworld/rimwatch_camp.tscn",
		"fast_travel_spawn_id": "RimwatchCampSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "",
		"arena_name": "BATTLE TOWER",
		"connected_ids": ["drakeperch", "geyserwind_hall"],
		"skybridge_ids": ["drakeperch", "geyserwind_hall"],
		"ferry_ids": [],
		"shortcut_ids": ["ashcradle"],
		"route_tags": ["R10", "R11 -> Summit", "PASS -> Kilnwick"],
		"facilities": ["TOWER", "TOURNEY", "MED", "MART", "CAMP"],
		"facility_list": ["Kindle Battle Tower", "Tournament Tent", "Expedition Med-Bay", "Supply Tent & Campfire"],
		"legendary_id": "",
		"legendary_required_flag": "",
		"description": "Pre-League gate & endgame hub hosting the Battle Tower, Catch & Evolve Tournament Tent, Expedition Med-Bay, Supply Tent & Campfire.",
	},
	{
		"zone_id": "geyserwind_hall",
		"region_id": "mesozoic_basin",
		"display_name": "The Caldera",
		"short_label": "THE CALDERA",
		"subtitle": "Steamworks · League Finale",
		"node_kind": "league_finale",
		"act": 3,
		"era": "Cretaceous",
		"map_pos": Vector2(0.54, 0.44),
		"label_anchor": "S",
		"scene_path": "res://scenes/overworld/geyserwind_hall.tscn",
		"fast_travel_spawn_id": "GeyserwindHallSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "",
		"arena_name": "APEX LEAGUE",
		"connected_ids": ["rimwatch_camp"],
		"skybridge_ids": ["rimwatch_camp"],
		"ferry_ids": [],
		"shortcut_ids": [],
		"route_tags": ["R11 (Caldera Ascent)"],
		"facilities": ["LEAGUE", "ACCORD", "SHRINE", "RED"],
		"facility_list": ["Apex League Chamber & Epoch Council", "PKMN Trainer Red (Lv. 80-88)", "Caldera Magma Vault (Groudon)", "The Accord Sanctum & Summit Healing Shrine"],
		"legendary_id": "",
		"legendary_required_flag": "",
		"description": "Volcanic imperial colonnade crowning the Apex League Chamber, Groudon Magma Vault, Accord Sanctum & Living Legend PKMN Trainer Red.",
	},
	{
		"zone_id": "amberlink_hub",
		"region_id": "mesozoic_basin",
		"display_name": "Central Station",
		"short_label": "CENTRAL STATION",
		"subtitle": "Twin-Canal Skyrail & Broadcast Metropolis",
		"node_kind": "major_city",
		"act": 2,
		"era": "Jurassic",
		"map_pos": Vector2(0.55, 0.35),
		"label_anchor": "N",
		"scene_path": "res://scenes/overworld/amberlink_hub.tscn",
		"fast_travel_spawn_id": "AmberlinkHubSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "",
		"arena_name": "AMBER ARCADE",
		"connected_ids": ["ashcradle", "frosthearth", "tideglass_cove"],
		"skybridge_ids": [],
		"ferry_ids": ["splice_port"],
		"shortcut_ids": [],
		"route_tags": ["SKYRAIL", "FERRY -> Splice Port"],
		"facilities": ["ARCADE", "RADIO", "MUSEUM", "VOLO", "MED", "MART"],
		"facility_list": ["The Amber Arcade & Commerce Towers", "Amber-Wave Radio Tower", "Kindle Museum Portal & Relic Hall", "East Skyrail Ferry & Med-Bay"],
		"legendary_id": "",
		"legendary_required_flag": "",
		"description": "Twin-canal Jurassic metropolis linking The Amber Arcade, Amber-Wave Radio Tower, Skyrail Ferry & walk-in portal to Kindle Museum (Relic Antiquarian & Wielder Volo).",
	},
	{
		"zone_id": "drakeperch_summit",
		"region_id": "mesozoic_basin",
		"display_name": "Pteros Peak Pinnacle",
		"short_label": "PINNACLE",
		"subtitle": "Battle Tower, Dojo & Dragon Master Peak",
		"node_kind": "endgame_hub",
		"act": 3,
		"era": "Cretaceous",
		"map_pos": Vector2(0.89, 0.59),
		"label_anchor": "S",
		"scene_path": "res://scenes/overworld/drakeperch_summit.tscn",
		"fast_travel_spawn_id": "CentralSpireSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "",
		"arena_name": "BATTLE TOWER",
		"connected_ids": ["drakeperch"],
		"skybridge_ids": ["drakeperch"],
		"ferry_ids": [],
		"shortcut_ids": [],
		"route_tags": ["PINNACLE ASCENT"],
		"facilities": ["TOWER", "DOJO", "LANCE", "MED", "MART"],
		"facility_list": ["Paleo Battle Tower & Battle Dojo", "Dragon Master Lance (Lv. 76-80)", "Summit Med-Bay & Tech-Mart"],
		"legendary_id": "",
		"legendary_required_flag": "",
		"description": "High-altitude dragon spire housing the Paleo Battle Tower, Battle Dojo & Johto Champion Dragon Master Lance.",
	},
	# --- Post-Game Second Region: The Fusion Archipelago (7 Islands, Lv. 65-95) ---
	{
		"zone_id": "splice_port",
		"region_id": "fusion_region",
		"display_name": "Splice Port",
		"short_label": "SPLICE PORT",
		"subtitle": "Southwest Fusion Arrival Harbor",
		"node_kind": "major_city",
		"era": "Post-Game",
		"map_pos": Vector2(0.18, 0.78),
		"scene_path": "res://scenes/overworld/fusion_splice_port.tscn",
		"fast_travel_spawn_id": "SplicePortSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "",
		"connected_ids": ["prism_shoreline", "helix_atoll"],
		"skybridge_ids": [],
		"route_tags": ["FERRY -> Central Station", "Coral Atoll", "Verdant Hollow"],
		"facilities": ["FERRY", "CRUCIBLE", "MED", "MART", "EXPEDITION"],
		"facility_list": ["Grand Fusion Lab & Amber Splicer", "Amberlink Ferry Terminal & Dock", "Expedition Med-Bay & Tech-Mart", "Fusion Researcher Guild"],
		"legendary_id": "",
		"legendary_required_flag": "",
		"description": "Fusion Archipelago arrival dock housing the Grand Fusion Lab & Amber Splicer.",
	},
	{
		"zone_id": "prism_shoreline",
		"region_id": "fusion_region",
		"display_name": "Coral Atoll",
		"short_label": "CORAL ATOLL",
		"subtitle": "Southern Prism Reef & Dive Basin",
		"node_kind": "trial_town",
		"era": "Post-Game",
		"map_pos": Vector2(0.46, 0.84),
		"scene_path": "res://scenes/overworld/fusion_coral_atoll.tscn",
		"fast_travel_spawn_id": "PrismShorelineSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "",
		"connected_ids": ["splice_port", "caldera_arch", "glacier_vault"],
		"skybridge_ids": [],
		"route_tags": ["Splice Port", "Basalt Isles", "Abyssal Trench"],
		"facilities": ["DIVE", "SHRINE #1"],
		"facility_list": ["Sanctuary Shrine #1: Prism Reef", "Deep-Water Dive Basin", "Tidal Fusion Habitat (Lv. 68-76)", "Coastal Landing Pad"],
		"legendary_id": "sanctuary_glacier_vault",
		"legendary_required_flag": "fusion_region_unlocked",
		"description": "Coastal fusion island with deep-water dive spots and Legendary Sanctuary Shrine #1.",
	},
	{
		"zone_id": "caldera_arch",
		"region_id": "fusion_region",
		"display_name": "Basalt Isles",
		"short_label": "BASALT ISLES",
		"subtitle": "Southeast Volcanic Basalt Atoll",
		"node_kind": "trial_town",
		"era": "Post-Game",
		"map_pos": Vector2(0.78, 0.74),
		"scene_path": "res://scenes/overworld/fusion_basalt_isles.tscn",
		"fast_travel_spawn_id": "CalderaArchSpawn",
		"can_fast_travel": false,
		"linked_trial_id": "",
		"connected_ids": ["prism_shoreline", "umbra_crypt"],
		"skybridge_ids": ["umbra_crypt"],
		"route_tags": ["Coral Atoll", "Conduit Spire"],
		"facilities": ["OUTBREAK", "SHRINE #2"],
		"facility_list": ["Sanctuary Shrine #2: Caldera Arch", "Volcanic Rift Outbreak Zone", "Breakable Magma Caves (Lv. 72-80)", "Skybridge to Conduit Spire"],
		"legendary_id": "sanctuary_caldera_arch",
		"legendary_required_flag": "fusion_region_unlocked",
		"description": "Volcanic archipelago with breakable basalt caves, Rift Outbreaks & Shrine #2.",
	},
	{
		"zone_id": "helix_atoll",
		"region_id": "fusion_region",
		"display_name": "Verdant Hollow",
		"short_label": "VERDANT HOLLOW",
		"subtitle": "Western Overgrown Fossil Sanctuary",
		"node_kind": "trial_town",
		"era": "Post-Game",
		"map_pos": Vector2(0.20, 0.44),
		"scene_path": "res://scenes/overworld/fusion_verdant_hollow.tscn",
		"fast_travel_spawn_id": "HelixAtollSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "",
		"connected_ids": ["splice_port", "glacier_vault", "apex_distortion_spire"],
		"skybridge_ids": ["apex_distortion_spire"],
		"route_tags": ["Splice Port", "Abyssal Trench", "Apex Sanctum"],
		"facilities": ["MED", "GROTTO", "CRUCIBLE", "SHRINE #3"],
		"facility_list": ["Sanctuary Shrine #3: Helix Atoll", "Hidden Grotto & Rare Ported Species", "Field Fuse Crucible & Med-Bay", "Skybridge to Fusion Apex Sanctum"],
		"legendary_id": "sanctuary_helix_atoll",
		"legendary_required_flag": "fusion_region_unlocked",
		"description": "Overgrown sanctuary island with Hidden Grotto, rare ported Pokémon & Shrine #3.",
	},
	{
		"zone_id": "umbra_crypt",
		"region_id": "fusion_region",
		"display_name": "Conduit Spire",
		"short_label": "CONDUIT SPIRE",
		"subtitle": "Eastern Storm-Glass Spire Island",
		"node_kind": "trial_town",
		"era": "Post-Game",
		"map_pos": Vector2(0.82, 0.40),
		"scene_path": "res://scenes/overworld/fusion_conduit_spire.tscn",
		"fast_travel_spawn_id": "UmbraCryptSpawn",
		"can_fast_travel": false,
		"linked_trial_id": "",
		"connected_ids": ["caldera_arch", "glacier_vault", "apex_distortion_spire"],
		"skybridge_ids": ["apex_distortion_spire"],
		"route_tags": ["Basalt Isles", "Abyssal Trench", "Apex Sanctum"],
		"facilities": ["DISTORTION 5%", "SHRINE #4"],
		"facility_list": ["Astral Shrine #4: Umbra Crypt", "Distortion Surge Zone (5% Rare)", "Grapple Spire & Veteran Ace Trainers", "Skybridge to Fusion Apex Sanctum"],
		"legendary_id": "sanctuary_umbra_crypt",
		"legendary_required_flag": "fusion_region_unlocked",
		"description": "Storm-glass tech island with Grapple puzzles, Ace Trainers & Astral Shrine #4.",
	},
	{
		"zone_id": "glacier_vault",
		"region_id": "fusion_region",
		"display_name": "Abyssal Trench",
		"short_label": "ABYSSAL TRENCH",
		"subtitle": "Central Deep-Dive Sunken Atoll",
		"node_kind": "major_city",
		"era": "Post-Game",
		"map_pos": Vector2(0.50, 0.50),
		"scene_path": "res://scenes/overworld/fusion_abyssal_trench.tscn",
		"fast_travel_spawn_id": "GlacierVaultSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "",
		"connected_ids": ["prism_shoreline", "helix_atoll", "umbra_crypt", "apex_distortion_spire"],
		"skybridge_ids": ["apex_distortion_spire"],
		"route_tags": ["Coral Atoll", "Verdant Hollow", "Conduit Spire"],
		"facilities": ["MED", "DEEP DIVE", "SHRINE #5"],
		"facility_list": ["Sanctuary Shrine #5: Abyssal Trench", "Deep Dive Module Trench Portal", "Central Archipelago Med-Bay", "Sea-Link to All Outer Isles"],
		"legendary_id": "sanctuary_abyssal_trench",
		"legendary_required_flag": "deep_dive_module_unlocked",
		"description": "Deep-water reef island unlocked by the Deep Dive Module, housing Shrine #5.",
	},
	{
		"zone_id": "apex_distortion_spire",
		"region_id": "fusion_region",
		"display_name": "Fusion Apex Sanctum",
		"short_label": "APEX SANCTUM",
		"subtitle": "Northern Mythical Summit · Lv. 85-95",
		"node_kind": "league_finale",
		"era": "Post-Game",
		"map_pos": Vector2(0.50, 0.18),
		"scene_path": "res://scenes/overworld/fusion_apex_sanctum.tscn",
		"fast_travel_spawn_id": "DistortionSpireSpawn",
		"can_fast_travel": true,
		"linked_trial_id": "",
		"connected_ids": ["helix_atoll", "glacier_vault", "umbra_crypt"],
		"skybridge_ids": ["helix_atoll", "umbra_crypt"],
		"route_tags": ["Verdant Hollow", "Abyssal Trench", "Conduit Spire"],
		"facilities": ["MED", "REMATCH", "APEX SHRINE", "LV 85-95"],
		"facility_list": ["Apex Shrine #6: Distortion Spire", "Sovereign Champion Rematch Hub", "Summit Expedition Med-Bay", "Post-Game Apex Encounters (Lv. 85-95)"],
		"legendary_id": "sanctuary_distortion_spire",
		"legendary_required_flag": "fusion_region_unlocked",
		"description": "Final post-game summit housing the Mythical Apex Sanctum & Sovereign Rematch Hub.",
	},
]

# Mid-Route Campfire Cabin & Ranger Tent Rest-House Waypoints along long-trek Volcanic Ring routes
const WORLD_MAP_REST_HOUSES: Array[Dictionary] = [
	{
		"rest_id": "rh_mirewatch_cabin",
		"region_id": "mesozoic_basin",
		"display_name": "Mirewatch Campfire Cabin",
		"short_label": "MIREWATCH CABIN",
		"subtitle": "Route 6 · Northern Rest House",
		"node_kind": "rest_house",
		"rest_style": "cabin",
		"act": 2,
		"era": "Jurassic",
		"from_id": "bogstilt",
		"to_id": "frosthearth",
		"map_pos": Vector2(0.33, 0.22),
		"facilities": ["CAMP", "MED", "CHEF"],
		"facility_list": ["Free Party Rest", "Kindle Campfire & Stew", "Marsh Storm Shelter"],
		"route_tags": ["R6: Bogstilt <-> Whitecap Village"],
		"description": "Timber Campfire Cabin tucked midway along the Bogstilt -> Whitecap Village northern trek. Free party healing, stew pot & storm shelter.",
	},
	{
		"rest_id": "rh_canopy_tent",
		"region_id": "mesozoic_basin",
		"display_name": "Canopy Rest Cabin",
		"short_label": "CANOPY REST",
		"subtitle": "Route 8 · Northern Rest House",
		"node_kind": "rest_house",
		"rest_style": "cabin",
		"act": 3,
		"era": "Cretaceous",
		"from_id": "frosthearth",
		"to_id": "cycad_spire",
		"map_pos": Vector2(0.62, 0.30),
		"facilities": ["CAMP", "MED", "RELICS"],
		"facility_list": ["Free Party Rest", "Kindle Campfire & Stew", "Trail Supply Cache"],
		"route_tags": ["R8: Whitecap Village <-> Cycadia"],
		"description": "Prehistoric Campfire Cabin along the Whitecap Village -> Cycadia highland descent offering free healing, campfire cooking & field supplies.",
	},
]

# Backward-compatible legacy zone_id -> canonical Volcanic Ring zone_id alias map
const WORLD_MAP_ZONE_ALIASES: Dictionary = {
	"ochre_basin": "ochrebasin",
	"ochrebasin": "ochrebasin",
	"sparkcrag_city": "sparkcrag",
	"caldera_flats": "ashcradle",
	"fernwood_canopy": "cycad_spire",
	"canopy_basin": "cycad_spire",
	"storm_glass_lattice": "frosthearth",
	"stormcrest_highlands": "frosthearth",
	"kpg_central_spire": "drakeperch_summit",
	"epoch_citadel": "rimwatch_camp",
	"epoch_citadel_approach": "rimwatch_camp",
	"the_worldhearth": "geyserwind_hall",
	"worldhearth": "geyserwind_hall",
	"route_1": "fernhollow",
}

# Eight Warden Trials across 3 Story Acts + Dynamic Level Caps (15 -> 22 -> 30 -> 38 -> 46 -> 54 -> 62 -> 70 -> 78, 100 post-Council)
const APEX_TRIALS: Array[Dictionary] = [
	{
		"trial_id": "trial_01_taro",
		"alias_id": "fernhollow_trial",
		"legacy_aliases": ["sparkcrag_trial"],
		"warden_name": "Warden Monty",
		"location": "Ochre Town",
		"specialty": "Basalt · Rock / Fire",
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
		"legacy_aliases": ["trial_02_maren", "obsidian_spire_trial", "trial_02_moss"],
		"warden_name": "Warden Winnie",
		"location": "Fernhollow",
		"specialty": "Volt · Electric / Steel",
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
		"warden_name": "Warden Hector",
		"location": "Kilnwick",
		"specialty": "Caldera · Ground / Fire",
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
		"legacy_aliases": ["trial_04_nerissa", "amberlink_trial", "trial_04_volt"],
		"warden_name": "Warden Agatha",
		"location": "Bogstilt",
		"specialty": "Mire · Water / Poison",
		"emblem_name": "Mire Emblem",
		"emblem_color": Color(0.46, 0.86, 0.56),
		"act": 2,
		"hazard_preset_id": "canopy_spores",
		"unlocks_gear": "",
		"level_cap_after": 46,
		"reward_currency": 2600,
		"reward_item_id": "tm_haze",
	},
	{
		"trial_id": "trial_05_yara",
		"alias_id": "caldera_trial",
		"legacy_aliases": ["trial_05_ignis", "fernwood_trial"],
		"warden_name": "Warden Marina",
		"location": "Port Nautilus",
		"specialty": "Reef · Water / Marine",
		"emblem_name": "Reef Emblem",
		"emblem_color": Color(0.28, 0.84, 0.96),
		"act": 2,
		"hazard_preset_id": "storm_conduits",
		"unlocks_gear": "conduit_grapple",
		"level_cap_after": 54,
		"reward_currency": 3200,
		"reward_item_id": "tm_surf",
	},
	{
		"trial_id": "trial_06_cael",
		"alias_id": "gorge_trial",
		"legacy_aliases": ["trial_06_korr", "lattice_trial"],
		"warden_name": "Warden Ingrid",
		"location": "Whitecap Village",
		"specialty": "Glacier · Ice / Frost",
		"emblem_name": "Glacier Emblem",
		"emblem_color": Color(0.62, 0.88, 1.0),
		"act": 2,
		"hazard_preset_id": "storm_conduits",
		"unlocks_gear": "",
		"level_cap_after": 62,
		"reward_currency": 3800,
		"reward_item_id": "tm_icicle_spear",
	},
	{
		"trial_id": "trial_07_orin",
		"alias_id": "obsidian_trial",
		"legacy_aliases": ["trial_07_nyx", "basalt_trench_trial", "trial_07_kane"],
		"warden_name": "Warden Basil",
		"location": "Cycadia",
		"specialty": "Canopy · Grass / Verdant",
		"emblem_name": "Canopy Emblem",
		"emblem_color": Color(0.32, 0.92, 0.46),
		"act": 3,
		"hazard_preset_id": "canopy_spores",
		"unlocks_gear": "",
		"level_cap_after": 70,
		"reward_currency": 4500,
		"reward_item_id": "tm_leaf_blade",
	},
	{
		"trial_id": "trial_08_draka",
		"alias_id": "sanctum_trial",
		"legacy_aliases": ["trial_08_sol", "crater_rim_trial"],
		"warden_name": "Warden Ramona",
		"location": "Pteros Peak",
		"specialty": "Apex · Dragon / Steel",
		"emblem_name": "Apex Emblem",
		"emblem_color": Color(1.0, 0.86, 0.30),
		"act": 3,
		"hazard_preset_id": "caldera_vents",
		"unlocks_gear": "",
		"opens_epoch_citadel": true,
		"level_cap_after": 80,
		"reward_currency": 6000,
		"reward_item_id": "tm_dragon_dance",
	},
]
const BASE_LEVEL_CAP: int = 15
const LEVEL_CAP_BY_TRIALS: Array[int] = [15, 22, 30, 38, 46, 54, 62, 70, 80]

# --- Persistent State ---
const PC_BOX_COUNT: int = 32
const PC_BOX_SLOTS: int = 30
const PC_WALLPAPER_COUNT: int = 8

var party: Array[Dictionary] = []
var storage_box: Array[Dictionary] = []
var pc_box_names: Array[String] = []
var pc_box_wallpapers: Array[int] = []
var pc_active_box: int = 0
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
var wallet: int = 1000:
	set(value):
		wallet = clampi(value, 0, MAX_CURRENCY)
const MAX_GOLD: int = 999999
const MAX_CURRENCY: int = 999999
const CURRENCY_SYMBOL: String = "₽"

var currency: int:
	get:
		return wallet
	set(value):
		wallet = clampi(value, 0, MAX_GOLD)
		wallet_changed.emit(wallet)

var gold: int:
	get:
		return wallet
	set(value):
		wallet = clampi(value, 0, MAX_GOLD)
		wallet_changed.emit(wallet)

var pok_dollars: int:
	get:
		return wallet
	set(value):
		wallet = clampi(value, 0, MAX_GOLD)
		wallet_changed.emit(wallet)


static func format_pokedollars(amount: int) -> String:
	var n := absi(amount)
	var s := str(n)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s.substr(i, 1) + out
		count += 1
	return ("%s%s%s" % ["-" if amount < 0 else "", CURRENCY_SYMBOL, out])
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
var gag_flags: Dictionary = {} # Persisted one-time & tracked Easter-egg gag flags (32 entries)
var soft_reset_meta: Dictionary = {} # { "encounter_id": String, "reload_count": int, "zone_id": String }
var defeated_trainers: Dictionary = {} # trainer_id -> true
var defeated_superbosses: Dictionary = {} # trainer_key -> { "first_cleared": bool, "last_clear_day": int, "clear_count": int, "trophy_plaque_id": String, "outpost_unlock_id": String, "first_clear_relic_id": String }
var defeated_triple_bosses: Dictionary = {} # canonical triple fusion_id -> true (unlocks recipe & Trophy Room plaque)
var triple_boss_records: Dictionary = {} # ordered boss_id -> { cleared, accord_seal_id, best_clear_time_sec, total_clears, best_party_species }
var mounted_triple_boss_plaques: Array[String] = [] # plaque_triple_<fusion_id> mounted on 3-Head Boss defeat
var mounted_original_legendary_plaques: Array[String] = [] # plaque_orig_<species_id> unlocked on defeat/capture
var collected_pickups: Dictionary = {} # pickup_id -> true
var cleared_apex_trials: Array[String] = []
var trial_emblems: Array[String] = []
var active_trial_id: String = ""
var current_gym_trial_id: String = ""
var pending_completed_trial_id: String = ""
var legendary_states: Dictionary = {
	"ignition_fossil": "unencountered",
	"conduit_fossil": "unencountered",
	"extinction_fossil": "unencountered",
	"shrine_quetzalquaza": "unencountered",
}
var _last_emitted_story_act: int = 1
# Map species_id -> { "seen": bool, "caught": bool, "shiny": bool }
var paleodex: Dictionary = {}
var caught_species: Array[String]:
	get:
		var out: Array[String] = []
		for sp_k in paleodex.keys():
			var entry: Variant = paleodex[sp_k]
			if entry is Dictionary and bool((entry as Dictionary).get("caught", false)):
				out.append(str(sp_k))
		return out
var anomaly_dex: Dictionary = {}
var anomaly_trophies: Dictionary = {}
var shiny_charm_awarded: bool = false
var shiny_pity_counter: int = 0
var legendary_shiny_pity_counter: int = 0
# Overworld Shiny persistence: active shiny creatures never despawn across timers, warps,
# saves, flees, or blackouts until explicitly caught or defeated!
# uid -> { "uid", "zone_id", "habitat_id", "pos": [x, y], "home_rect": [x, y, w, h], "encounter": Dictionary, "created_at_playtime": float }
var persistent_overworld_shinies: Dictionary = {}
var _persistent_shiny_seq: int = 0
var recent_fled_shiny_uid: String = ""
var catch_combo_species: String = ""
var catch_combo_count: int = 0
var active_mass_outbreak: Dictionary = {}
var active_repel_steps: int = 0
var active_repel_item: String = ""
var last_expired_repel_item: String = ""
var active_lure_steps: int = 0
var active_lure_item: String = ""
var last_alpha_loot_awarded: String = ""
var _active_reward_banner: CanvasLayer = null

# --- Endgame & Extinction Meta State ---
var tower_best_streak: int = 0
var tower_current_streak: int = 0
var is_tower_run_active: bool = false
var tower_run: Dictionary = {
	"mode": "none",
	"active": false,
	"floor": 0,
	"streak": 0,
	"bp_earned": 0,
	"swaps_made": 0,
	"allow_items": false,
	"heal_between_floors_pct": 1.0,
	"milestones_hit": [],
	"best_streaks": {
		"sudden_death": 0,
		"draft_rental": 0,
	},
}
var tower_party_backup: Array[Dictionary] = []
var dojo_defeated_ids: Array[String] = []
var extinction_memorial: Array[Dictionary] = [] # [{ "display_name", "species_id", "level", "fallen_zone", "is_extinct" }]
var amber_memorial_vault: Array[Dictionary]:
	get:
		return extinction_memorial
	set(value):
		extinction_memorial = value
var extinction_zone_catches: Dictionary = {} # zone_id -> true
var _extinction_pending_fallen: Array[Dictionary] = []
var relic_shards: int = 0
var daily_grid_streak: int = 0
var daily_grid_last_date: String = ""

# --- Classic Overworld Homage Events (A-H) Persistent State ---
signal homage_event_resolved(event_id: String, outcome: String, summary: Dictionary)
var red_gyarados_resolved: bool = false
var has_red_scale: bool = false
var alder_cottage_defeated: bool = false
var volo_sanctum_defeated: bool = false
var shiny_haxorus_resolved: bool = false
var ruin_volcarona_caught: bool = false
var ruin_volcarona_fled_or_ko: bool = false
var sleeping_snorlax_resolved: bool = false
var has_amber_flute: bool = false
var has_odd_keystone: bool = false
var spiritomb_cairn_resolved: bool = false
var ambush_balls_resolved: Array[String] = []

# --- Epoch Citadel Transient Gauntlet & Permanent Post-Game State ---
var citadel_run_active: bool = false
var citadel_cleared_councilors: Array[String] = [] # Transient: reset on blackout or leaving Citadel
var is_prime_sovereign: bool = false
var hall_of_epochs_records: Array[Dictionary] = [] # Persisted [{ "recorded_at_unix", "playtime_seconds", "is_extinction_mode", "party_snapshot" }]
var active_save_slot: int = 0 # 0..3 -> user://save_slot_0.json .. save_slot_3.json
var ng_plus_cycle: int = 0 # 0 = First Journey, 1 = NG+, 2 = NG+2, ...
var ng_plus_scaled_challenge: bool = false # Optional +20% enemy level scaling per NG+ cycle
var ng_plus_source_slot: int = -1
var _reverse_evo_cache: Dictionary = {}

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

# --- von Valencius Research Board & Field Bounties ---
var claimed_research_rewards: PackedStringArray = PackedStringArray()
var fossils_revived_count: int = 0
var fossil_walls_excavated: int = 0
var best_preserve_catch_run: int = 0
var tower_total_wins: int = 0
var factory_best_streak: int = 0
# Only the immediate battle return can offer a rental exchange.
var pending_rental_exchange: Dictionary = {}
var warden_cups_won: int = 0
var cup_brackets: Dictionary = {}
var resin_trees_harvested_day: Dictionary = {}
var safari_preserve_state: Dictionary = {
	"active": false,
	"orbs_left": 0,
	"steps_left": 0,
	"biome_id": "triassic_fernlands",
	"caught_species": [],
	"encounters_seen": 0,
}
var secret_base_data: Dictionary = {}
var active_stew_buff: Dictionary = {} # { "buff_id": "exp_boost"|"rare_fossil_luck"|"apex_lure", "stew_name": String, "label": String, "multiplier": float, "remaining_sec": float, "duration_sec": float }
var difficulty_mode: String = "STANDARD"
var soft_level_caps_enabled: bool = false
var minimal_grinding_enabled: bool = false
var trainer_wardrobe: Dictionary = {}
var unlocked_mounts: Array[String] = []
var active_mount_id: String = ""
var infinite_resonance_splicers: bool = false


func has_infinite_splicers() -> bool:
	return infinite_resonance_splicers or bool(get_flag(StoryFlags.HAS_INFINITE_SPLICERS, false))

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
var rival_name: String = "Rory"
var _re_rival_title: RegEx = null
var _re_rival_upper: RegEx = null
var trainer_style: String = "scout_a"


func get_rival_name() -> String:
	var clean := rival_name.strip_edges()
	return "Rory" if clean.is_empty() else clean


func set_rival_name(raw_name: String) -> String:
	var clean := raw_name.strip_edges()
	if clean.length() > 12:
		clean = clean.substr(0, 12).strip_edges()
	rival_name = "Rory" if clean.is_empty() else clean
	return rival_name


func format_story_text(raw_text: String) -> String:
	## Dynamically substitutes canonical 'Rory' / 'RORY' / '{rival_name}' with the player's
	## chosen rival name using strict whole-word boundaries (never alters snake_case IDs or words like 'convex').
	if raw_text.is_empty():
		return raw_text
	var rname := get_rival_name()
	var out := raw_text
	if out.contains("{rival_name}"):
		out = out.replace("{rival_name}", rname)
	if out.contains("{RIVAL_NAME}"):
		out = out.replace("{RIVAL_NAME}", rname.to_upper())
	if rname == "Rory":
		return out
	if out.contains("Rory"):
		if _re_rival_title == null:
			_re_rival_title = RegEx.new()
			_re_rival_title.compile("\\bRory\\b")
		out = _re_rival_title.sub(out, rname, true)
	if out.contains("RORY"):
		if _re_rival_upper == null:
			_re_rival_upper = RegEx.new()
			_re_rival_upper.compile("\\bRORY\\b")
		out = _re_rival_upper.sub(out, rname.to_upper(), true)
	return out


func format_battle_context_names(ctx: Dictionary) -> Dictionary:
	for k in ["trainer_name", "trainer_rank_title", "display_name", "subtitle", "intro_line", "defeat_line"]:
		if ctx.has(k) and ctx[k] is String:
			ctx[k] = format_story_text(str(ctx[k]))
	return ctx
var trainer_gender: String:
	get:
		return resolve_trainer_gender(trainer_style)
	set(value):
		var g := value.strip_edges().to_lower()
		trainer_style = "scout_b" if (g in ["female", "girl", "f", "scout_b", "player_female"]) else "scout_a"
		if TrainerSettings != null:
			TrainerSettings.active_player_style = trainer_style


static func resolve_trainer_gender(style: String) -> String:
	var s := style.strip_edges().to_lower()
	return "female" if (s in ["scout_b", "player_female", "chrono_tech", "female", "girl", "aurora"]) else "male"


func get_trainer_portrait_path() -> String:
	return "res://assets/ui/intro_trainer_b.png" if trainer_gender == "female" else "res://assets/ui/intro_trainer_a.png"
var ruleset_mode: String = "standard" # "standard" | "extinction"
var game_mode: String = "CLASSIC" # "CLASSIC" | "REMIX_WILD_FUSIONS" | "RANDOMIZER"
var game_mode_config: Dictionary = {}
var challenger_beacon_steps: int = 0
var is_extinction_mode: bool:
	get:
		return ruleset_mode == "extinction"
	set(value):
		ruleset_mode = "extinction" if value else "standard"
var extinction_mode_enabled: bool:
	get:
		return is_extinction_mode
	set(value):
		is_extinction_mode = value
var player_starter_id: String = ""
var starter_id: String:
	get:
		return player_starter_id
	set(value):
		player_starter_id = value
var rival_starter_id: String = ""
var playtime_seconds: float = 0.0
var playtime_sec: float:
	get:
		return playtime_seconds
	set(value):
		playtime_seconds = maxf(0.0, value)
var world_time_hours: float = 10.0
var save_day_counter: int = 1
var wild_alpha_zone_cooldown_until: Dictionary = {} # zone_id -> monotonic sec (180s random wild Alpha respawn cooldown)
var static_alpha_cleared_day: Dictionary = {} # static_alpha_id -> save_day_counter (2 in-game day landmark guardian respawn)
var last_alpha_loot_summary: Dictionary = {}
var main_story_act: int = 1 # 1 = Triassic, 2 = Jurassic, 3 = Cretaceous
var crest_count: int:
	get:
		return cleared_apex_trials.size()
var collected_tms: Dictionary = {} # tm_id -> { "collected": true, "source": "...", "capsule_id": "..." }
var collected_relics: Dictionary = {} # chest_id / relic_id -> { "collected": true, "relic_id": "...", "source": "...", "chest_id": "..." }
var roaming_legendaries: Dictionary = {} # species_id -> { species_id, current_route_id, level, current_hp, max_hp, status_id, is_shiny, ivs, is_caught, is_unlocked, has_been_seen }
var roaming_fulguiraptor_zone: String = "route_7" # Cycles across route_1..route_11 on zone transitions
var roaming_fulguiraptor_caught: bool = false
var roaming_fulguiraptor_hp_ratio: float = 1.0 # Persists damage (0.01..1.0) if Fulguiraptor flees
var _roaming_fulguiraptor_recent_routes: Array[String] = []
var seen_roamer_cutscenes: Dictionary = {} # event_id -> true once a Roaming Legendary release cutscene has played
var chrono_rift_caught: Dictionary = {} # species_id -> true once captured via Chrono-Rift or Ultra Rift
var caught_static_apexes: Dictionary = {} # species_id -> true once captured as a one-time overworld static Apex (walking_wake, gouging_fire, raging_bolt, crystal_onix)
var defeated_corrupted_rift_bosses: Dictionary = {} # shadow_lugia / shadow_ho_oh / primal_dialga -> true once defeated in Corrupted Rift
var syndicate_story_step: int = 0 # Obsidian Syndicate Acts 1-3 main villain progression (0..6)
var rift_capacitor_shattered: bool = false # Set true after Worldhearth Caldera Rift-Capacitor sky-breach cutscene -> unlocks fractured_sky radio breadcrumb
var ginkgo_postgame_radio_seen: bool = false # Set true after Prof. Von Valencius's post-credits field-radio call directing player to WorldhearthObservatory.tscn
var side_story_progress: Dictionary = {
	"fractured_sky": 0,
	"echoes_of_the_accord": 0,
}
var side_story_meta: Dictionary = {
	"ultra_rift_breaches_sealed": 0,
	"calibrated_rift_tiers": [],
	"orin_at_ossuary": false,
	"free_select_ultra_rift": false,
	"accord_lore_tablet_unlocked": false,
	"mounted_side_story_plaques": [],
}
var side_story_plaque_records: Dictionary = {} # story_id -> { cleared: bool, completion_timestamp_playtime_sec: float, finishing_party_species: Array[String] }
var active_quests: Dictionary = {} # quest_id -> { stage, progress, target, objective, act }
var completed_quests: Array[String] = []
var poi_state_flags: Dictionary = {} # Per-POI persistent flags (puzzles, lifts, shards, museum, outpost)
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
var current_weather: String = "clear"
var visited_zones: PackedStringArray = PackedStringArray(["basalt_haven"])
var ptero_taxi_unlocked: bool = false
var current_zone_id: String = "basalt_haven"
var current_lighting_preset: String = "DAYLIGHT_MORNING"
var current_arena_theme: String = "meadow_clearing"
enum BerryPlotStage { EMPTY = 0, SEED = 1, SPROUT = 2, SAPLING = 3, RIPE = 4 }
enum HoneyTreeState { DRY = 0, SLATHERED = 1, ATTRACTED = 2 }

const BERRY_STAGE_BATTLES: int = 2
const BERRY_STAGE_PLAYTIME_SEC: float = 240.0
const BERRY_AUTO_SPROUT_BATTLES: int = 5
const HONEY_TREE_ATTRACT_BATTLES: int = 4
const HONEY_TREE_ATTRACT_PLAYTIME_SEC: float = 360.0
const RARE_TREE_SAP_DROP_CHANCE: float = 0.15
const STALL_RARE_PICK_REFRESH_BATTLES: int = 5
const STALL_RARE_PICK_POOL: Array[String] = ["amber_sitrus_berry", "lum_amber_berry", "swift_salac_berry"]

const MAX_NICKNAME_LENGTH: int = 14
const TEA_HELD_ITEM_BUFF_DURATION_SEC: float = 600.0 # 10-minute Warm Amber-Tea overworld buff (+15% wild held item)
const TEA_HELD_ITEM_BONUS: float = 0.15
const RELIC_FINDER_CHARM_BONUS: float = 0.25

var missions: Dictionary = {
	"active": [],
	"ready_to_turn_in": [],
	"completed_ids": [],
	"total_completed_count": 0,
	"claimed_milestones": [],
	"progress": {},
}
var tea_held_item_buff_timer: float = 0.0
var camp_rest_cooldown_sec: float = 0.0
var camp_stew_cooldown_sec: float = 0.0
var camp_bond_cooldowns: Dictionary = {} # "pet:<key>" | "toy:<key>" -> remaining seconds
const CAMP_REST_COOLDOWN_DURATION: float = 180.0
const CAMP_STEW_COOLDOWN_DURATION: float = 240.0
const CAMP_BOND_COOLDOWN_DURATION: float = 180.0
const CAMP_BATTLE_WIN_COOLDOWN_REDUCTION: float = 90.0
var registered_key_item: String = ""
var is_pause_menu_open: bool = false
var tea_berry_growth_charges: int = 0
var medbay_2f_challengers: Array[Dictionary] = []
var medbay_2f_challengers_refreshed_at: int = -1

var completed_battles_count: int = 0
var berry_tree_states: Dictionary = {} # { tree_id: { "harvested": bool, "harvested_at_battles": int, "harvested_at_playtime": float, "berry_id": String } }
var berry_plots: Dictionary = {} # { plot_id: { "stage", "berry_id", "native_berry_id", "is_watered", "watered_stages", "mulched", "last_stage_battles", "last_stage_playtime", "empty_since_battles" } }
var honey_trees: Dictionary = {} # { tree_id: { "state", "bait_id", "slathered_at_battles", "slathered_at_playtime", "zone_id" } }
var last_berry_ambush_summary: Dictionary = {}
var last_honey_tree_summary: Dictionary = {}
var stall_rare_pick_berry_id: String = "amber_sitrus_berry"
var stall_rare_pick_battles_at: int = 0
var fast_travel_locked: bool = false
var pending_warp_spawn_id: String = ""
var return_overworld_state: Dictionary = {} # { "scene_path", "position", "facing_dir" }
var last_building_exit: Dictionary = {} # { "scene_path", "exit_pos", "facing_dir", "building_id" }
var _pending_building_exit_restore: bool = false
var pending_battle_context: Dictionary = {}
var pending_legendary_id: String = ""
var pending_legendary_level: int = 75
var pending_legendary_return_portal: Dictionary = {} # { "scene_path", "position", "facing_dir", "spawn_id" }
var pending_post_battle_dialogue: Dictionary = {} # { "cutscene_id", "speaker", "portrait_id", "accent_color", "lines" }
var pending_superboss_victory: Dictionary = {} # { "trainer_key", "payout" }
var is_riding_bicycle: bool = false
var last_pokerus_nurse_alert_fired: bool = false
var recent_story_events: Array[String] = []
var _transition_layer: CanvasLayer = null
var _transition_fade: ColorRect = null
var _is_transitioning: bool = false
var _is_launching_battle: bool = false
var _next_creature_uid: int = 1
var _overworld_poison_step_accum: int = 0
const OVERWORLD_POISON_STEP_INTERVAL: int = 4

# --- White-Out & Respawn Tracking ---
var _heal_exit: Dictionary = {}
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
var active_battle_overworld_weather: String = "clear"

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
var turn_based_field_timers_paused: bool = false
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
var defer_post_battle_popups: bool = false
var last_move_learn_banners: Array[String] = []
var _move_banner_layer: CanvasLayer = null
var _evolution_ceremony_depth: int = 0
var _deferred_evo_move_banners: Dictionary = {} # party_index -> Array[Dictionary] ({ "move_id", "auto_equipped" })

# --- Post-Game Ported National/Fusion Dex & Archipelago State ---
var ported_species_db: Dictionary = {}            # species_id -> normalized species dict from species_db.json
var ported_learnsets: Dictionary = {}             # species_id -> Array[Dictionary]
var ported_paleodex_catalog: Array[Dictionary] = []
var fusion_dex_entries: Dictionary = {}           # "<head>.<body>" -> { "head_id", "body_id", "shiny", "discovered_at" }
var active_rift_outbreaks: Dictionary = {}        # mesozoic zone_id -> { "species_id", "min_lvl", "max_lvl", "expires_at" }
var preferred_species_sprites: Dictionary = {}    # species_id or "<head>.<body>" -> selected_sprite_key


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_persisted_active_save_slot()
	PortedDexLoader.load_species_db(PortedDexLoader.DEFAULT_SPECIES_DB_PATH, true)
	PortedDexLoader.load_fusion_manifest(PortedDexLoader.DEFAULT_FUSION_MANIFEST_PATH)
	settings = TrainerSettings.to_dict()
	if not TrainerSettings.settings_changed.is_connected(_on_trainer_settings_changed):
		TrainerSettings.settings_changed.connect(_on_trainer_settings_changed)
	_init_default_triple_boss_records()
	if not load_game():
		_init_default_party()


func _on_trainer_settings_changed() -> void:
	settings = TrainerSettings.to_dict()
	settings_changed.emit(settings.duplicate(true))


func _process(delta: float) -> void:
	if get_tree() != null and get_tree().paused:
		return
	playtime_seconds += delta
	if tea_held_item_buff_timer > 0.0:
		tea_held_item_buff_timer = maxf(0.0, tea_held_item_buff_timer - delta)
	tick_campfire_cooldowns(delta)
	if not active_stew_buff.is_empty():
		var rem_stew: float = maxf(0.0, float(active_stew_buff.get("remaining_sec", 0.0)) - delta)
		if rem_stew <= 0.0:
			active_stew_buff.clear()
		else:
			active_stew_buff["remaining_sec"] = rem_stew
	if not turn_based_field_timers_paused:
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
	var raw_key := species_id.strip_edges().to_lower()
	var is_deoxys_sp := DeoxysFormDB.is_deoxys_species_id(raw_key)
	var form_id := DeoxysFormDB.normalize_form_id(raw_key) if is_deoxys_sp else ""
	var key := DeoxysFormDB.BASE_SPECIES_ID if is_deoxys_sp else raw_key
	var sp: Dictionary = get_species_data(form_id if is_deoxys_sp else key)
	var base_stats: Dictionary = (sp.get("base_stats", {
		"hp": 55, "atk": 55, "def": 55, "sp_atk": 55, "sp_def": 55, "spd": 55,
	}) as Dictionary).duplicate(true)
	if is_deoxys_sp:
		base_stats = DeoxysFormDB.get_form_base_stats(form_id)
	var chosen_nature := nature_id.to_lower()
	if chosen_nature.is_empty() or not NATURES.has(chosen_nature):
		chosen_nature = get_random_nature()

	var initial_moves: Array = get_default_moves_for_level(key, level)
	var initial_learned: Array[String] = []
	for entry in get_species_learnset(key):
		if int((entry as Dictionary).get("level", 1)) <= level:
			var lmid := str((entry as Dictionary).get("move_id", "")).strip_edges().to_lower()
			if not lmid.is_empty() and not initial_learned.has(lmid):
				initial_learned.append(lmid)
	for im in initial_moves:
		var ims := str(im).strip_edges().to_lower()
		if not ims.is_empty() and not initial_learned.has(ims):
			initial_learned.append(ims)
	var default_ab := ""
	var std_abs := get_species_standard_abilities(key)
	if not std_abs.is_empty():
		default_ab = std_abs[0]
	elif not str(sp.get("ability_id", "")).is_empty():
		default_ab = str(sp.get("ability_id", "")).strip_edges().to_lower()
	elif sp.get("abilities") is Array and not (sp["abilities"] as Array).is_empty():
		default_ab = str((sp["abilities"] as Array)[0]).strip_edges().to_lower()

	var member: Dictionary = {
		"uid": _generate_creature_uid(key),
		"species_id": key,
		"current_form_id": form_id,
		"display_name": str(sp.get("display_name", key.capitalize())),
		"is_nicknamed": false,
		"types": (sp.get("types", ["Normal"]) as Array).duplicate(),
		"level": clampi(level, 1, MAX_LEVEL),
		"exp": 0,
		"nature": chosen_nature,
		"nature_stat_override": "",
		"base_stats": base_stats,
		"moves": initial_moves,
		"learned_moves": initial_learned.duplicate(),
		"learned_move_history": initial_learned.duplicate(),
		"evs": { "hp": 0, "atk": 0, "def": 0, "sp_atk": 0, "sp_def": 0, "spd": 0 },
		"held_item": "",
		"status": "",
		"ability": default_ab,
		"hidden_ability_unlocked": false,
		"is_shiny": false,
		"is_shadow": bool(sp.get("is_shadow", false)),
		"pokerus_state": PokerusState.NONE,
		"pokerus_days_remaining": 0,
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
	var clean_learned: Array[String] = []
	for lm_src in [mon.get("learned_moves", []), mon.get("learned_move_history", []), clean_moves]:
		if lm_src is Array:
			for lm in (lm_src as Array):
				var lm_s := str(lm).strip_edges().to_lower()
				if not lm_s.is_empty() and not clean_learned.has(lm_s):
					clean_learned.append(lm_s)
	var clean_types: Array[String] = []
	for tp in mon.get("types", ["Normal"]):
		var tp_s := str(tp).strip_edges()
		if not tp_s.is_empty():
			clean_types.append(tp_s)
	var nick_str := str(mon.get("nickname", "")).strip_edges().left(MAX_NICKNAME_LENGTH).strip_edges()
	var is_nick_flag := bool(mon.get("is_nicknamed", false)) or not nick_str.is_empty()
	var out_dict: Dictionary = {
		"uid": str(mon.get("uid", "")).strip_edges(),
		"species_id": str(mon.get("species_id", "kindlony")).strip_edges().to_lower(),
		"current_form_id": str(mon.get("current_form_id", "")).strip_edges().to_lower(),
		"display_name": str(mon.get("display_name", "Kindlony")),
		"nickname": nick_str,
		"is_nicknamed": is_nick_flag,
		"caught_ball_id": PokeBallDatabase.normalize_ball_id(str(mon.get("caught_ball_id", mon.get("caught_ball", "poke_ball")))),
		"gender": str(mon.get("gender", "M")).strip_edges().to_upper(),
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
		"friendship": clampi(int(mon.get("friendship", 70)), 0, 255),
		"evs": clean_evs,
		"held_item": str(mon.get("held_item", "")).strip_edges().to_lower(),
		"ability": str(mon.get("ability", "")),
		"hidden_ability_unlocked": bool(mon.get("hidden_ability_unlocked", false)),
		"has_hidden_ability": bool(mon.get("has_hidden_ability", mon.get("hidden_ability_unlocked", false))),
		"is_shiny": bool(mon.get("is_shiny", false)),
		"is_shadow": bool(mon.get("is_shadow", false)),
		"is_alpha": bool(mon.get("is_alpha", false)),
		"anomaly_variant": AnomalyVariantDB.resolve_effective_variant(mon),
		"purified_eclipse": bool(mon.get("purified_eclipse", false)),
		"pre_armor_ability": str(mon.get("pre_armor_ability", "")),
		"pre_armor_variant": str(mon.get("pre_armor_variant", "")),
		"attuned_aspect_id": str(mon.get("attuned_aspect_id", "")).strip_edges().to_lower(),
		"attuned_aspect_type": str(mon.get("attuned_aspect_type", "")).strip_edges(),
		"attuned_aspect_name": str(mon.get("attuned_aspect_name", "")).strip_edges(),
		"spliced_move_id": str(mon.get("spliced_move_id", "")).strip_edges().to_lower(),
		"ng_plus_inherited": bool(mon.get("ng_plus_inherited", false)),
		"pokerus_state": clampi(int(mon.get("pokerus_state", PokerusState.NONE)), PokerusState.NONE, PokerusState.CURED),
		"pokerus_days_remaining": maxi(0, int(mon.get("pokerus_days_remaining", 0))),
		"rare_egg_move": str(mon.get("rare_egg_move", "")).strip_edges().to_lower(),
		"alpha_loot_item": str(mon.get("alpha_loot_item", "")).strip_edges().to_lower(),
		"selected_sprite_key": str(mon.get("selected_sprite_key", "")).strip_edges().to_lower(),
		"moves": clean_moves,
		"learned_moves": clean_learned,
		"learned_move_history": clean_learned.duplicate(),
		"origin_zone": str(mon.get("origin_zone", current_zone_id)).strip_edges().to_lower(),
		"infusion_path": str(mon.get("infusion_path", "")),
	}
	if mon.get("ivs") is Dictionary and not (mon["ivs"] as Dictionary).is_empty():
		var clean_ivs: Dictionary = {}
		var raw_ivs: Dictionary = mon["ivs"] as Dictionary
		for k in EV_STAT_KEYS:
			clean_ivs[k] = clampi(int(raw_ivs.get(k, 0)), 0, 31)
		out_dict["ivs"] = clean_ivs
	if mon.get("fused_partner_data") is Dictionary and not (mon["fused_partner_data"] as Dictionary).is_empty():
		out_dict["fused_partner_data"] = _serialize_creature_dict(mon["fused_partner_data"] as Dictionary)
	if mon.get("fused_partners_data") is Array and not (mon["fused_partners_data"] as Array).is_empty():
		var ser_partners: Array[Dictionary] = []
		for raw_fp in (mon["fused_partners_data"] as Array):
			if raw_fp is Dictionary and not (raw_fp as Dictionary).is_empty() and ser_partners.size() < 2:
				ser_partners.append(_serialize_creature_dict(raw_fp as Dictionary))
		if not ser_partners.is_empty():
			out_dict["fused_partners_data"] = ser_partners
	if mon.get("original_host_snapshot") is Dictionary and not (mon["original_host_snapshot"] as Dictionary).is_empty():
		out_dict["original_host_snapshot"] = _serialize_creature_dict(mon["original_host_snapshot"] as Dictionary)
	if not str(mon.get("fusion_item_id", "")).strip_edges().is_empty():
		out_dict["fusion_item_id"] = str(mon["fusion_item_id"]).strip_edges().to_lower()
	if mon.get("fusion_swapped_moves") is Dictionary and not (mon["fusion_swapped_moves"] as Dictionary).is_empty():
		out_dict["fusion_swapped_moves"] = (mon["fusion_swapped_moves"] as Dictionary).duplicate(true)
	if not str(mon.get("pre_form_ability", "")).strip_edges().is_empty():
		out_dict["pre_form_ability"] = str(mon["pre_form_ability"]).strip_edges().to_lower()
	if mon.get("hyper_trained_stats") is Array:
		var clean_ht: Array[String] = []
		for hk in (mon["hyper_trained_stats"] as Array):
			var hks := str(hk).strip_edges().to_lower()
			if EV_STAT_KEYS.has(hks) and not clean_ht.has(hks):
				clean_ht.append(hks)
		if not clean_ht.is_empty():
			out_dict["hyper_trained_stats"] = clean_ht
	if mon.get("ribbons") is Array and not (mon["ribbons"] as Array).is_empty():
		var clean_rib: Array[String] = []
		for r_val in (mon["ribbons"] as Array):
			var rs := str(r_val).strip_edges()
			if not rs.is_empty() and not clean_rib.has(rs):
				clean_rib.append(rs)
		if not clean_rib.is_empty():
			out_dict["ribbons"] = clean_rib
	if bool(mon.get("is_fused", false)):
		var h_sp := str(mon.get("head_species_id", mon.get("head_id", ""))).strip_edges().to_lower()
		var b_sp := str(mon.get("body_species_id", mon.get("body_id", ""))).strip_edges().to_lower()
		out_dict["is_fused"] = true
		out_dict["is_self_fusion"] = (not h_sp.is_empty() and h_sp == b_sp and not bool(mon.get("is_triple_fused", false)))
		out_dict["head_id"] = h_sp
		out_dict["body_id"] = b_sp
		out_dict["head_species_id"] = h_sp
		out_dict["body_species_id"] = b_sp
		if int(mon.get("head_dex_id", 0)) > 0:
			out_dict["head_dex_id"] = int(mon["head_dex_id"])
		if int(mon.get("body_dex_id", 0)) > 0:
			out_dict["body_dex_id"] = int(mon["body_dex_id"])
		out_dict["fusion_sprite_variant"] = FusionSpriteBuilder.normalize_variant(str(mon.get("fusion_sprite_variant", FusionSpriteBuilder.VARIANT_BADASS)))
		var norm_alt_i := maxi(0, int(mon.get("sprite_alt_index", mon.get("fusion_sprite_index", 0))))
		out_dict["fusion_sprite_index"] = norm_alt_i
		out_dict["sprite_alt_index"] = norm_alt_i
		out_dict["is_wild_fusion_anomaly"] = bool(mon.get("is_wild_fusion_anomaly", false))
		if mon.get("original_head_snapshot") is Dictionary and not (mon["original_head_snapshot"] as Dictionary).is_empty():
			out_dict["original_head_snapshot"] = (mon["original_head_snapshot"] as Dictionary).duplicate(true)
		if mon.get("original_body_snapshot") is Dictionary and not (mon["original_body_snapshot"] as Dictionary).is_empty():
			out_dict["original_body_snapshot"] = (mon["original_body_snapshot"] as Dictionary).duplicate(true)
	if not out_dict.has("sprite_alt_index") and mon.has("sprite_alt_index"):
		out_dict["sprite_alt_index"] = maxi(0, int(mon.get("sprite_alt_index", 0)))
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
	if mon.has("pc_box"):
		out_dict["pc_box"] = int(mon.get("pc_box", -1))
	if mon.has("pc_slot"):
		out_dict["pc_slot"] = int(mon.get("pc_slot", -1))
	if int(mon.get("pc_markings", 0)) != 0:
		out_dict["pc_markings"] = int(mon.get("pc_markings", 0)) & 63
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
				"uid": str(rec.get("uid", "")),
				"display_name": str(rec.get("display_name", "???")),
				"species_id": str(rec.get("species_id", "kindlony")).strip_edges().to_lower(),
				"level": clampi(int(rec.get("level", 1)), 1, MAX_LEVEL),
				"fallen_zone": str(rec.get("fallen_zone", "unknown")).strip_edges(),
				"defeated_by": str(rec.get("defeated_by", "Wild Mesozoic Encounter")).strip_edges(),
				"is_shiny": bool(rec.get("is_shiny", false)),
				"fallen": true,
				"is_extinct": true,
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
		"world_time_hours": fposmod(world_time_hours, 24.0),
		"trainer_name": trainer_name,
		"cast_revision": 1,
		"rival_name": get_rival_name(),
		"trainer_style": trainer_style,
		"trainer_gender": trainer_gender,
		"is_extinction_mode": is_extinction_mode,
		"ruleset_mode": ruleset_mode,
		"ng_plus_cycle": maxi(0, ng_plus_cycle),
		"ng_plus_scaled_challenge": ng_plus_scaled_challenge,
		"ng_plus_source_slot": ng_plus_source_slot,
		"player_starter_id": player_starter_id,
		"rival_starter_id": rival_starter_id,
		"last_saved_scene_path": last_saved_scene_path,
		"saved_timestamp": Time.get_datetime_string_from_system(false, true),

		# Party & Storage
		"party": _serialize_creature_array(party),
		"amber_box": _serialize_creature_array(storage_box),
		"pc_box_names": pc_box_names.duplicate(),
		"pc_box_wallpapers": pc_box_wallpapers.duplicate(),
		"pc_active_box": clampi(pc_active_box, 0, PC_BOX_COUNT - 1),

		# Inventory & Economy
		"currency": wallet,
		"battle_points": battle_points,
		"relic_shards": relic_shards,
		"daily_grid_streak": daily_grid_streak,
		"daily_grid_last_date": daily_grid_last_date,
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
		"shiny_pity_counter": maxi(0, shiny_pity_counter),
		"legendary_shiny_pity_counter": maxi(0, legendary_shiny_pity_counter),
		"catch_combo_species": catch_combo_species,
		"catch_combo_count": maxi(0, catch_combo_count),
		"active_mass_outbreak": active_mass_outbreak.duplicate(true),
		"active_repel_steps": maxi(0, active_repel_steps),
		"active_repel_item": active_repel_item,
		"active_lure_steps": maxi(0, active_lure_steps),
		"active_lure_item": active_lure_item,
		"game_mode": GameModeConfig.sanitize_mode(game_mode),
		"game_mode_config": GameModeConfig.normalize_config(game_mode_config),
		"challenger_beacon_steps": clampi(challenger_beacon_steps, 0, ChallengerBeacon.CHARGE_STEPS_REQUIRED),

		# World & Progression
		"current_zone_id": current_zone_id,
		"current_habitat_id": current_habitat_id,
		"current_overworld_weather": current_overworld_weather,
		"current_weather": current_weather,
		"missions": missions.duplicate(true),
		"tea_held_item_buff_timer": tea_held_item_buff_timer,
		"registered_key_item": registered_key_item,
		"tea_berry_growth_charges": tea_berry_growth_charges,
		"medbay_2f_challengers": medbay_2f_challengers.duplicate(true),
		"medbay_2f_challengers_refreshed_at": medbay_2f_challengers_refreshed_at,
		"player_position": _vec2_to_json(last_saved_position),
		"player_facing": _vec2_to_json(norm_facing),
		"last_heal_point": {
			"door": _heal_exit.duplicate(true),
			"scene_path": last_heal_scene_path,
			"position": _vec2_to_json(last_heal_position),
			"hub_name": last_heal_hub_name,
		},
		"last_building_exit": _serialize_building_exit(),
		"visited_zones": Array(visited_zones),
		"ptero_taxi_unlocked": ptero_taxi_unlocked,
		"cleared_apex_trials": cleared_apex_trials.duplicate(),
		"current_gym_trial_id": current_gym_trial_id,
		"trial_emblems": trial_emblems.duplicate(),
		"badges": badges.duplicate(),
		"story_flags": story_flags.duplicate(true),
		"legendary_states": legendary_states.duplicate(true),
		"defeated_trainers": defeated_trainers.duplicate(true),
		"defeated_superbosses": defeated_superbosses.duplicate(true),
		"defeated_triple_bosses": defeated_triple_bosses.duplicate(true),
		"triple_boss_records": triple_boss_records.duplicate(true),
		"mounted_triple_boss_plaques": mounted_triple_boss_plaques.duplicate(),
		"mounted_original_legendary_plaques": mounted_original_legendary_plaques.duplicate(),
		"collected_pickups": collected_pickups.duplicate(true),
		"paleodex": clean_dex,
		"anomaly_dex": anomaly_dex.duplicate(true),
		"anomaly_trophies": anomaly_trophies.duplicate(true),

		# Endgame & Extinction Data
		"tower_best_streak": tower_best_streak,
		"tower_current_streak": tower_current_streak,
		"is_tower_run_active": is_tower_run_active,
		"tower_run": tower_run.duplicate(true),
		"tower_party_backup": _serialize_creature_array(tower_party_backup),
		"dojo_defeated_ids": dojo_defeated_ids.duplicate(),
		"extinction_memorial": clean_memorial,
		"extinction_zone_catches": clean_ext_zones,
		"is_prime_sovereign": is_prime_sovereign,
		"citadel_cleared_councilors": citadel_cleared_councilors.duplicate() if citadel_run_active else [],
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
		"regional_revival_history": true,
		"fossil_walls_excavated": maxi(0, fossil_walls_excavated),
		"best_preserve_catch_run": best_preserve_catch_run,
		"tower_total_wins": tower_total_wins,
		"factory_best_streak": maxi(0, factory_best_streak),
		"warden_cups_won": maxi(0, warden_cups_won),
		"cup_brackets": cup_brackets.duplicate(true),
		"resin_trees_harvested_day": resin_trees_harvested_day.duplicate(true),
		"safari_preserve_state": safari_preserve_state.duplicate(true),
		"secret_base_data": secret_base_data.duplicate(true),
		"active_stew_buff": active_stew_buff.duplicate(true),
		"difficulty_mode": difficulty_mode,
		"soft_level_caps_enabled": soft_level_caps_enabled,
		"minimal_grinding_enabled": minimal_grinding_enabled,
		"trainer_wardrobe": trainer_wardrobe.duplicate(true),
		"unlocked_mounts": unlocked_mounts.duplicate(),
		"active_mount_id": active_mount_id,
		"infinite_resonance_splicers": infinite_resonance_splicers,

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

		# Overworld Berry Trees, Planting Plots, Honey Trees & Stall Rare Pick
		"completed_battles_count": maxi(0, completed_battles_count),
		"berry_tree_states": berry_tree_states.duplicate(true),
		"berry_plots": berry_plots.duplicate(true),
		"honey_trees": honey_trees.duplicate(true),
		"stall_rare_pick_berry_id": stall_rare_pick_berry_id,
		"stall_rare_pick_battles_at": maxi(0, stall_rare_pick_battles_at),
		# Overworld & Systemic Easter-Egg Gags
		"gag_flags": gag_flags.duplicate(true),
		"soft_reset_meta": soft_reset_meta.duplicate(true),
		# Main-Story Acts 1-3 Quests, Side-Mission POIs & Daily Clock Counter
		"save_day_counter": maxi(1, save_day_counter),
		"static_alpha_cleared_day": static_alpha_cleared_day.duplicate(true),
		"main_story_act": clampi(main_story_act, 1, 3),
		"collected_tms": collected_tms.duplicate(true),
		"collected_relics": collected_relics.duplicate(true),
		"roaming_legendaries": roaming_legendaries.duplicate(true),
		"roaming_fulguiraptor_zone": roaming_fulguiraptor_zone,
		"roaming_fulguiraptor_caught": roaming_fulguiraptor_caught,
		"roaming_fulguiraptor_hp_ratio": clampf(roaming_fulguiraptor_hp_ratio, 0.01, 1.0),
		"seen_roamer_cutscenes": seen_roamer_cutscenes.duplicate(true),
		"chrono_rift_caught": chrono_rift_caught.duplicate(true),
		"caught_static_apexes": caught_static_apexes.duplicate(true),
		"defeated_corrupted_rift_bosses": defeated_corrupted_rift_bosses.duplicate(true),
		"syndicate_story_step": clampi(syndicate_story_step, 0, 6),
		"rift_capacitor_shattered": rift_capacitor_shattered,
		"ginkgo_postgame_radio_seen": ginkgo_postgame_radio_seen,
		"side_story_progress": side_story_progress.duplicate(true),
		"side_story_meta": side_story_meta.duplicate(true),
		"side_story_plaque_records": side_story_plaque_records.duplicate(true),
		"active_quests": active_quests.duplicate(true),
		"completed_quests": completed_quests.duplicate(),
		"poi_state_flags": poi_state_flags.duplicate(true),
		# Classic Overworld Homage Events (A-H)
		"red_gyarados_resolved": red_gyarados_resolved,
		"has_red_scale": has_red_scale,
		"alder_cottage_defeated": alder_cottage_defeated,
		"volo_sanctum_defeated": volo_sanctum_defeated,
		"shiny_haxorus_resolved": shiny_haxorus_resolved,
		"ruin_volcarona_caught": ruin_volcarona_caught,
		"ruin_volcarona_fled_or_ko": ruin_volcarona_fled_or_ko,
		"sleeping_snorlax_resolved": sleeping_snorlax_resolved,
		"has_amber_flute": has_amber_flute,
		"has_odd_keystone": has_odd_keystone,
		"spiritomb_cairn_resolved": spiritomb_cairn_resolved,
		"ambush_balls_resolved": ambush_balls_resolved.duplicate(),
		"persistent_overworld_shinies": _serialize_persistent_overworld_shinies(),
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
	var saved_rival := str(data.get("rival_name", "Rory"))
	set_rival_name("Rory" if saved_rival == "Vex" and not data.has("cast_revision") else saved_rival)
	trainer_style = str(data.get("trainer_style", "scout_a")).strip_edges().to_lower()
	if trainer_style.is_empty():
		var saved_g := str(data.get("trainer_gender", "")).strip_edges().to_lower()
		trainer_style = "scout_b" if saved_g == "female" else "scout_a"
	if TrainerSettings != null:
		TrainerSettings.active_player_style = trainer_style
	if data.has("is_extinction_mode"):
		is_extinction_mode = bool(data["is_extinction_mode"])
	else:
		ruleset_mode = "extinction" if str(data.get("ruleset_mode", "standard")).strip_edges().to_lower() == "extinction" else "standard"
	ng_plus_cycle = maxi(0, int(data.get("ng_plus_cycle", 0)))
	ng_plus_scaled_challenge = bool(data.get("ng_plus_scaled_challenge", false))
	ng_plus_source_slot = int(data.get("ng_plus_source_slot", -1))
	player_starter_id = str(data.get("player_starter_id", "")).strip_edges().to_lower()
	rival_starter_id = str(data.get("rival_starter_id", "")).strip_edges().to_lower()
	playtime_seconds = maxf(0.0, float(data.get("playtime_seconds", 0.0)))
	world_time_hours = fposmod(float(data.get("world_time_hours", 10.0)), 24.0)
	if TimeOfDayManager != null:
		TimeOfDayManager.sync_from_game_state(true)
	last_saved_scene_path = str(data.get("last_saved_scene_path", "res://scenes/overworld/basalt_haven.tscn"))
	if last_saved_scene_path.is_empty():
		last_saved_scene_path = "res://scenes/overworld/basalt_haven.tscn"

	# Inventory & Economy
	wallet = clampi(int(data.get("currency", data.get("wallet", 1000))), 0, MAX_GOLD)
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
				# Old Crucible and Gilded rewards used an item that the bag could not throw.
				var bag_key := str(raw_k).strip_edges().to_lower()
				if bag_key == "amber_ball":
					bag_key = "poke_ball"
				bag[bag_key] = int(bag.get(bag_key, 0)) + qty

	var loaded_charm := bool(data.get("has_shiny_charm", data.get("shiny_charm_awarded", false)))
	shiny_charm_awarded = loaded_charm or bool(data.get("shiny_charm_awarded", false))
	shiny_pity_counter = maxi(0, int(data.get("shiny_pity_counter", 0)))
	legendary_shiny_pity_counter = maxi(0, int(data.get("legendary_shiny_pity_counter", 0)))
	catch_combo_species = str(data.get("catch_combo_species", "")).strip_edges().to_lower()
	catch_combo_count = maxi(0, int(data.get("catch_combo_count", 0)))
	var raw_mob: Variant = data.get("active_mass_outbreak", {})
	active_mass_outbreak = (raw_mob as Dictionary).duplicate(true) if raw_mob is Dictionary else {}
	active_repel_steps = maxi(0, int(data.get("active_repel_steps", 0)))
	active_repel_item = str(data.get("active_repel_item", "")).strip_edges().to_lower()
	active_lure_steps = maxi(0, int(data.get("active_lure_steps", 0)))
	active_lure_item = str(data.get("active_lure_item", "")).strip_edges().to_lower()
	var loaded_gm_raw: Variant = data.get("game_mode_config", {})
	var loaded_gm_dict: Dictionary = (loaded_gm_raw as Dictionary) if (loaded_gm_raw is Dictionary) else {}
	if data.has("game_mode"):
		loaded_gm_dict["mode"] = str(data.get("game_mode", GameModeConfig.MODE_CLASSIC))
	game_mode_config = GameModeConfig.normalize_config(loaded_gm_dict)
	game_mode = str(game_mode_config.get("mode", GameModeConfig.MODE_CLASSIC))
	challenger_beacon_steps = clampi(int(data.get("challenger_beacon_steps", 0)), 0, ChallengerBeacon.CHARGE_STEPS_REQUIRED)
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
	current_weather = str(data.get("current_weather", "clear")).strip_edges().to_lower()
	if current_weather.is_empty():
		current_weather = "clear"
	if WeatherManager != null:
		WeatherManager.sync_from_game_state(true)
	var loaded_m: Variant = data.get("missions", {})
	if loaded_m is Dictionary:
		var md := loaded_m as Dictionary
		var clean_claimed: Array = []
		if md.get("claimed_milestones", []) is Array:
			for raw_ms in (md.get("claimed_milestones", []) as Array):
				var ms_i: int = int(round(float(raw_ms)))
				if not clean_claimed.has(ms_i):
					clean_claimed.append(ms_i)
		var clean_prog: Dictionary = {}
		if md.get("progress", {}) is Dictionary:
			for pk in (md.get("progress", {}) as Dictionary).keys():
				clean_prog[str(pk)] = maxi(0, int(round(float((md.get("progress", {}) as Dictionary)[pk]))))
		missions = {
			"active": (md.get("active", []) as Array).duplicate(true) if md.get("active", []) is Array else [],
			"ready_to_turn_in": (md.get("ready_to_turn_in", []) as Array).duplicate(true) if md.get("ready_to_turn_in", []) is Array else [],
			"completed_ids": (md.get("completed_ids", []) as Array).duplicate(true) if md.get("completed_ids", []) is Array else [],
			"total_completed_count": maxi(0, int(md.get("total_completed_count", 0))),
			"claimed_milestones": clean_claimed,
			"progress": clean_prog,
		}
	tea_held_item_buff_timer = maxf(0.0, float(data.get("tea_held_item_buff_timer", 0.0)))
	registered_key_item = str(data.get("registered_key_item", "")).strip_edges().to_lower()
	tea_berry_growth_charges = maxi(0, int(data.get("tea_berry_growth_charges", 0)))
	medbay_2f_challengers.clear()
	var loaded_ch: Variant = data.get("medbay_2f_challengers", [])
	if loaded_ch is Array:
		for raw_ch in (loaded_ch as Array):
			if raw_ch is Dictionary:
				medbay_2f_challengers.append((raw_ch as Dictionary).duplicate(true))
	medbay_2f_challengers_refreshed_at = int(data.get("medbay_2f_challengers_refreshed_at", -1))

	last_saved_position = _vec2_from_json(
		data.get("player_position", null),
		Vector2(float(data.get("last_saved_x", 0.0)), float(data.get("last_saved_y", 0.0)))
	)
	var loaded_facing := _vec2_from_json(data.get("player_facing", null), Vector2.DOWN)
	player_facing = loaded_facing.normalized() if loaded_facing.length_squared() > 0.01 else Vector2.DOWN

	_heal_exit = {}
	var raw_heal: Variant = data.get("last_heal_point", null)
	if raw_heal is Dictionary:
		var hd: Dictionary = raw_heal as Dictionary
		if hd.get("door") is Dictionary:
			_heal_exit = hd.door.duplicate(true)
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

	ptero_taxi_unlocked = bool(data.get("ptero_taxi_unlocked", false))

	cleared_apex_trials.clear()
	var raw_trials: Variant = data.get("cleared_apex_trials", [])
	if raw_trials is Array:
		for tr in (raw_trials as Array):
			var tr_id := str(tr).strip_edges().to_lower()
			if not tr_id.is_empty() and not cleared_apex_trials.has(tr_id):
				cleared_apex_trials.append(tr_id)

	current_gym_trial_id = str(data.get("current_gym_trial_id", "")).strip_edges().to_lower()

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
	if bool(get_flag(StoryFlags.HAS_BICYCLE, false)) and not story_flags.has(StoryFlags.OWN_PALEO_BIKE):
		story_flags[StoryFlags.OWN_PALEO_BIKE] = true
	flags = story_flags.duplicate(true)
	var loaded_gag_flags: Variant = data.get("gag_flags", {})
	gag_flags = (loaded_gag_flags as Dictionary).duplicate(true) if loaded_gag_flags is Dictionary else {}
	var loaded_sr_meta: Variant = data.get("soft_reset_meta", {})
	soft_reset_meta = (loaded_sr_meta as Dictionary).duplicate(true) if loaded_sr_meta is Dictionary else {}
	if not ptero_taxi_unlocked:
		if bool(story_flags.get(StoryFlags.FAST_TRAVEL_UNLOCKED, false)) or int(bag.get("ptero_whistle", 0)) > 0 or cleared_apex_trials.has("trial_01_taro"):
			ptero_taxi_unlocked = true

	defeated_trainers.clear()
	var loaded_trainers: Variant = data.get("defeated_trainers", {})
	if loaded_trainers is Dictionary:
		for t_key in (loaded_trainers as Dictionary).keys():
			if bool((loaded_trainers as Dictionary)[t_key]):
				defeated_trainers[str(t_key).strip_edges().to_lower()] = true

	defeated_superbosses.clear()
	defeated_triple_bosses.clear()
	var loaded_tb: Variant = data.get("defeated_triple_bosses", {})
	if loaded_tb is Dictionary:
		for tb_k in (loaded_tb as Dictionary).keys():
			if bool((loaded_tb as Dictionary)[tb_k]):
				var norm_tb := TriCoreRegistry.resolve_triple_fusion_id(str(tb_k))
				if norm_tb.is_empty():
					norm_tb = str(tb_k).strip_edges().to_lower()
				if not norm_tb.is_empty():
					defeated_triple_bosses[norm_tb] = true
	mounted_triple_boss_plaques.clear()
	var loaded_tbp: Variant = data.get("mounted_triple_boss_plaques", [])
	if loaded_tbp is Array:
		for pq in (loaded_tbp as Array):
			var p_str := str(pq).strip_edges().to_lower()
			if not p_str.is_empty() and not mounted_triple_boss_plaques.has(p_str):
				mounted_triple_boss_plaques.append(p_str)
	# Ensure every defeated triple boss has its corresponding Trophy Room plaque mounted on reload.
	for tb_id in defeated_triple_bosses.keys():
		var tb_meta := TriCoreRegistry.get_triple_boss_meta(str(tb_id))
		var tb_plaque := str(tb_meta.get("trophy_plaque_id", "")).strip_edges().to_lower()
		if not tb_plaque.is_empty() and not mounted_triple_boss_plaques.has(tb_plaque):
			mounted_triple_boss_plaques.append(tb_plaque)
	_init_default_triple_boss_records()
	var loaded_tbr: Variant = data.get("triple_boss_records", {})
	if loaded_tbr is Dictionary:
		for raw_rk in (loaded_tbr as Dictionary).keys():
			var rk := resolve_triple_boss_record_key(str(raw_rk))
			if rk.is_empty():
				continue
			var src_v: Variant = (loaded_tbr as Dictionary)[raw_rk]
			if not (src_v is Dictionary):
				continue
			var src := src_v as Dictionary
			var rec := _make_default_triple_boss_record(rk)
			rec["cleared"] = bool(src.get("cleared", false))
			var saved_seal := str(src.get("accord_seal_id", rec["accord_seal_id"])).strip_edges().to_lower()
			if not saved_seal.is_empty():
				rec["accord_seal_id"] = saved_seal
			rec["best_clear_time_sec"] = float(src.get("best_clear_time_sec", -1.0))
			rec["total_clears"] = maxi(0, int(src.get("total_clears", 0)))
			var bp_arr: Array[String] = []
			var raw_bp: Variant = src.get("best_party_species", [])
			if raw_bp is Array:
				for sp_v in (raw_bp as Array):
					var sp_s := str(sp_v).strip_edges().to_lower()
					if not sp_s.is_empty() and bp_arr.size() < 6:
						bp_arr.append(sp_s)
			rec["best_party_species"] = bp_arr
			triple_boss_records[rk] = rec
	# Keep legacy defeated_triple_bosses & triple_boss_records in sync cleanly on reload
	for rk_sync in TRIPLE_BOSS_RECORD_ORDER:
		var rec_s: Dictionary = triple_boss_records.get(rk_sync, _make_default_triple_boss_record(rk_sync)) as Dictionary
		if is_triple_fusion_unlocked(rk_sync) and not bool(rec_s.get("cleared", false)):
			rec_s["cleared"] = true
			if int(rec_s.get("total_clears", 0)) <= 0:
				rec_s["total_clears"] = 1
			triple_boss_records[rk_sync] = rec_s
		elif bool(rec_s.get("cleared", false)):
			var canon_s := TriCoreRegistry.resolve_triple_fusion_id(rk_sync)
			if not canon_s.is_empty():
				defeated_triple_bosses[canon_s] = true
	mounted_original_legendary_plaques.clear()
	var loaded_olp: Variant = data.get("mounted_original_legendary_plaques", [])
	if loaded_olp is Array:
		for pq in (loaded_olp as Array):
			var p_str := str(pq).strip_edges().to_lower()
			if not p_str.is_empty() and not mounted_original_legendary_plaques.has(p_str):
				mounted_original_legendary_plaques.append(p_str)
	var loaded_sb: Variant = data.get("defeated_superbosses", {})
	if loaded_sb is Dictionary:
		for sb_k in (loaded_sb as Dictionary).keys():
			var sb_v: Variant = (loaded_sb as Dictionary)[sb_k]
			if sb_v is Dictionary:
				var sb_d := sb_v as Dictionary
				defeated_superbosses[str(sb_k).strip_edges().to_lower()] = {
					"first_cleared": bool(sb_d.get("first_cleared", false)),
					"last_clear_day": maxi(0, int(sb_d.get("last_clear_day", 0))),
					"clear_count": maxi(0, int(sb_d.get("clear_count", 1))),
					"trophy_plaque_id": str(sb_d.get("trophy_plaque_id", "")).strip_edges().to_lower(),
					"outpost_unlock_id": str(sb_d.get("outpost_unlock_id", "")).strip_edges().to_lower(),
					"first_clear_relic_id": str(sb_d.get("first_clear_relic_id", "")).strip_edges().to_lower(),
				}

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
	pc_box_names.clear()
	var raw_bnames: Variant = data.get("pc_box_names", [])
	if raw_bnames is Array:
		for bn in (raw_bnames as Array):
			pc_box_names.append(str(bn).strip_edges().left(14))
	pc_box_wallpapers.clear()
	var raw_bwps: Variant = data.get("pc_box_wallpapers", [])
	if raw_bwps is Array:
		for bw in (raw_bwps as Array):
			pc_box_wallpapers.append(posmod(int(bw), PC_WALLPAPER_COUNT))
	pc_active_box = clampi(int(data.get("pc_active_box", 0)), 0, PC_BOX_COUNT - 1)
	ensure_pc_box_layout()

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

	anomaly_dex.clear()
	var loaded_anom_dex: Variant = data.get("anomaly_dex", {})
	if loaded_anom_dex is Dictionary:
		for raw_ak in (loaded_anom_dex as Dictionary).keys():
			var ak := str(raw_ak).strip_edges().to_lower()
			var ae: Variant = (loaded_anom_dex as Dictionary)[raw_ak]
			if not ak.is_empty() and ae is Dictionary:
				anomaly_dex[ak] = (ae as Dictionary).duplicate(true)

	anomaly_trophies.clear()
	var loaded_anom_tr: Variant = data.get("anomaly_trophies", {})
	if loaded_anom_tr is Dictionary:
		for raw_tk in (loaded_anom_tr as Dictionary).keys():
			var tk := str(raw_tk).strip_edges().to_lower()
			var te: Variant = (loaded_anom_tr as Dictionary)[raw_tk]
			if not tk.is_empty() and te is Dictionary:
				anomaly_trophies[tk] = (te as Dictionary).duplicate(true)

	# Endgame & Extinction Data
	tower_best_streak = maxi(0, int(data.get("tower_best_streak", 0)))
	tower_current_streak = maxi(0, int(data.get("tower_current_streak", 0)))
	is_tower_run_active = bool(data.get("is_tower_run_active", false))
	var raw_tower_run: Variant = data.get("tower_run", {})
	if raw_tower_run is Dictionary and not (raw_tower_run as Dictionary).is_empty():
		tower_run = (raw_tower_run as Dictionary).duplicate(true)
		if not (tower_run.get("best_streaks", null) is Dictionary):
			tower_run["best_streaks"] = { "sudden_death": 0, "draft_rental": 0 }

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
					"uid": str(rd.get("uid", "")),
					"display_name": str(rd.get("display_name", "???")),
					"species_id": str(rd.get("species_id", "kindlony")).strip_edges().to_lower(),
					"level": clampi(int(rd.get("level", 1)), 1, MAX_LEVEL),
					"fallen_zone": str(rd.get("fallen_zone", "unknown")).strip_edges(),
					"defeated_by": str(rd.get("defeated_by", "Wild Mesozoic Encounter")).strip_edges(),
					"is_shiny": bool(rd.get("is_shiny", false)),
					"fallen": true,
					"is_extinct": true,
				})
	relic_shards = maxi(0, int(data.get("relic_shards", 0)))
	daily_grid_streak = maxi(0, int(data.get("daily_grid_streak", 0)))
	daily_grid_last_date = str(data.get("daily_grid_last_date", "")).strip_edges()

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
	if fossils_revived_count > 0 and not data.has("regional_revival_history"):
		_restore_legacy_revivals()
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

	# Overworld Berry Trees & Regrowth
	completed_battles_count = maxi(0, int(data.get("completed_battles_count", 0)))
	berry_tree_states.clear()
	var raw_bt: Variant = data.get("berry_tree_states", {})
	if raw_bt is Dictionary:
		for raw_tid in (raw_bt as Dictionary).keys():
			var tid := str(raw_tid).strip_edges().to_lower()
			var entry: Variant = (raw_bt as Dictionary)[raw_tid]
			if not tid.is_empty() and entry is Dictionary:
				var ed := entry as Dictionary
				berry_tree_states[tid] = {
					"harvested": bool(ed.get("harvested", false)),
					"harvested_at_battles": maxi(0, int(ed.get("harvested_at_battles", 0))),
					"harvested_at_playtime": maxf(0.0, float(ed.get("harvested_at_playtime", 0.0))),
					"berry_id": str(ed.get("berry_id", "oran_sap_berry")).strip_edges().to_lower(),
				}
	berry_plots.clear()
	var raw_bp: Variant = data.get("berry_plots", {})
	if raw_bp is Dictionary:
		for raw_pid in (raw_bp as Dictionary).keys():
			var pid := str(raw_pid).strip_edges().to_lower()
			var p_entry: Variant = (raw_bp as Dictionary)[raw_pid]
			if not pid.is_empty() and p_entry is Dictionary:
				var pd := p_entry as Dictionary
				berry_plots[pid] = {
					"stage": clampi(int(pd.get("stage", BerryPlotStage.EMPTY)), BerryPlotStage.EMPTY, BerryPlotStage.RIPE),
					"berry_id": str(pd.get("berry_id", "")).strip_edges().to_lower(),
					"native_berry_id": str(pd.get("native_berry_id", "oran_sap_berry")).strip_edges().to_lower(),
					"is_watered": bool(pd.get("is_watered", false)),
					"watered_stages": maxi(0, int(pd.get("watered_stages", 0))),
					"mulched": bool(pd.get("mulched", false)),
					"last_stage_battles": maxi(0, int(pd.get("last_stage_battles", completed_battles_count))),
					"last_stage_playtime": maxf(0.0, float(pd.get("last_stage_playtime", playtime_seconds))),
					"empty_since_battles": maxi(0, int(pd.get("empty_since_battles", completed_battles_count))),
				}
	honey_trees.clear()
	var raw_ht: Variant = data.get("honey_trees", {})
	if raw_ht is Dictionary:
		for raw_htid in (raw_ht as Dictionary).keys():
			var htid := str(raw_htid).strip_edges().to_lower()
			var h_entry: Variant = (raw_ht as Dictionary)[raw_htid]
			if not htid.is_empty() and h_entry is Dictionary:
				var hd := h_entry as Dictionary
				honey_trees[htid] = {
					"state": clampi(int(hd.get("state", HoneyTreeState.DRY)), HoneyTreeState.DRY, HoneyTreeState.ATTRACTED),
					"bait_id": str(hd.get("bait_id", "")).strip_edges().to_lower(),
					"slathered_at_battles": maxi(0, int(hd.get("slathered_at_battles", completed_battles_count))),
					"slathered_at_playtime": maxf(0.0, float(hd.get("slathered_at_playtime", playtime_seconds))),
					"zone_id": str(hd.get("zone_id", "route_1")).strip_edges().to_lower(),
				}
	var saved_pick := str(data.get("stall_rare_pick_berry_id", "amber_sitrus_berry")).strip_edges().to_lower()
	stall_rare_pick_berry_id = saved_pick if BERRIES.has(saved_pick) else "amber_sitrus_berry"
	stall_rare_pick_battles_at = maxi(0, int(data.get("stall_rare_pick_battles_at", 0)))

	# Seven Side Activities (Fossil Dig, Resin Trees, Safari Preserve, Secret Base, Factory, Warden Cup)
	fossil_walls_excavated = maxi(0, int(data.get("fossil_walls_excavated", 0)))
	pending_rental_exchange.clear()
	factory_best_streak = maxi(0, int(data.get("factory_best_streak", 0)))
	warden_cups_won = maxi(0, int(data.get("warden_cups_won", 0)))
	cup_brackets = data.cup_brackets.duplicate(true) if data.get("cup_brackets") is Dictionary else {}
	resin_trees_harvested_day = (data.get("resin_trees_harvested_day", {}) as Dictionary).duplicate(true) if data.get("resin_trees_harvested_day") is Dictionary else {}
	if data.get("safari_preserve_state") is Dictionary and not (data["safari_preserve_state"] as Dictionary).is_empty():
		safari_preserve_state = (data["safari_preserve_state"] as Dictionary).duplicate(true)
	else:
		safari_preserve_state = { "active": false, "orbs_left": 0, "steps_left": 0, "biome_id": "triassic_fernlands", "caught_species": [], "encounters_seen": 0 }
	secret_base_data = (data.get("secret_base_data", {}) as Dictionary).duplicate(true) if data.get("secret_base_data") is Dictionary else {}
	active_stew_buff = (data.get("active_stew_buff", {}) as Dictionary).duplicate(true) if data.get("active_stew_buff") is Dictionary else {}
	difficulty_mode = DifficultyManager.sanitize_difficulty(str(data.get("difficulty_mode", "STANDARD")))
	soft_level_caps_enabled = bool(data.get("soft_level_caps_enabled", false))
	minimal_grinding_enabled = bool(data.get("minimal_grinding_enabled", TrainerSettings.minimal_grinding_enabled if TrainerSettings != null else false))
	if TrainerSettings != null:
		TrainerSettings.minimal_grinding_enabled = minimal_grinding_enabled
	trainer_wardrobe = (data.get("trainer_wardrobe", {}) as Dictionary).duplicate(true) if data.get("trainer_wardrobe") is Dictionary else {}
	unlocked_mounts.clear()
	if data.get("unlocked_mounts") is Array:
		for raw_m in (data["unlocked_mounts"] as Array):
			var ms := str(raw_m).strip_edges().to_lower()
			if not ms.is_empty() and not unlocked_mounts.has(ms):
				unlocked_mounts.append(ms)
	active_mount_id = str(data.get("active_mount_id", "")).strip_edges().to_lower()
	infinite_resonance_splicers = bool(data.get("infinite_resonance_splicers", false))
	save_day_counter = maxi(1, int(data.get("save_day_counter", 1)))
	static_alpha_cleared_day = (data.get("static_alpha_cleared_day", {}) as Dictionary).duplicate(true) if data.get("static_alpha_cleared_day") is Dictionary else {}
	wild_alpha_zone_cooldown_until.clear()
	main_story_act = clampi(int(data.get("main_story_act", 1)), 1, 3)
	collected_tms = (data.get("collected_tms", {}) as Dictionary).duplicate(true) if data.get("collected_tms") is Dictionary else {}
	collected_relics = (data.get("collected_relics", {}) as Dictionary).duplicate(true) if data.get("collected_relics") is Dictionary else {}
	roaming_legendaries = (data.get("roaming_legendaries", {}) as Dictionary).duplicate(true) if data.get("roaming_legendaries") is Dictionary else {}
	roaming_fulguiraptor_zone = str(data.get("roaming_fulguiraptor_zone", "route_7")).strip_edges().to_lower()
	if roaming_fulguiraptor_zone.is_empty():
		roaming_fulguiraptor_zone = "route_7"
	roaming_fulguiraptor_caught = bool(data.get("roaming_fulguiraptor_caught", false))
	roaming_fulguiraptor_hp_ratio = clampf(float(data.get("roaming_fulguiraptor_hp_ratio", 1.0)), 0.01, 1.0)
	_roaming_fulguiraptor_recent_routes.clear()
	seen_roamer_cutscenes = (data.get("seen_roamer_cutscenes", {}) as Dictionary).duplicate(true) if data.get("seen_roamer_cutscenes") is Dictionary else {}
	chrono_rift_caught = (data.get("chrono_rift_caught", {}) as Dictionary).duplicate(true) if data.get("chrono_rift_caught") is Dictionary else {}
	caught_static_apexes = (data.get("caught_static_apexes", {}) as Dictionary).duplicate(true) if data.get("caught_static_apexes") is Dictionary else {}
	defeated_corrupted_rift_bosses = (data.get("defeated_corrupted_rift_bosses", {}) as Dictionary).duplicate(true) if data.get("defeated_corrupted_rift_bosses") is Dictionary else {}
	syndicate_story_step = clampi(int(data.get("syndicate_story_step", 0)), 0, 6)
	rift_capacitor_shattered = bool(data.get("rift_capacitor_shattered", false))
	ginkgo_postgame_radio_seen = bool(data.get("ginkgo_postgame_radio_seen", false))
	var loaded_ssp: Variant = data.get("side_story_progress", {})
	side_story_progress = {
		"fractured_sky": 0,
		"echoes_of_the_accord": 0,
	}
	if loaded_ssp is Dictionary:
		for sk in (loaded_ssp as Dictionary).keys():
			side_story_progress[str(sk).strip_edges().to_lower()] = clampi(int((loaded_ssp as Dictionary)[sk]), 0, 4)
	var loaded_ssm: Variant = data.get("side_story_meta", {})
	side_story_meta = {
		"ultra_rift_breaches_sealed": 0,
		"calibrated_rift_tiers": [],
		"orin_at_ossuary": false,
		"free_select_ultra_rift": false,
		"accord_lore_tablet_unlocked": false,
		"mounted_side_story_plaques": [],
	}
	if loaded_ssm is Dictionary:
		for mk in (loaded_ssm as Dictionary).keys():
			side_story_meta[str(mk)] = (loaded_ssm as Dictionary)[mk]
	side_story_plaque_records.clear()
	var loaded_sspr: Variant = data.get("side_story_plaque_records", {})
	if loaded_sspr is Dictionary:
		for rk in (loaded_sspr as Dictionary).keys():
			var rec_raw: Variant = (loaded_sspr as Dictionary)[rk]
			if rec_raw is Dictionary:
				var rec_d := rec_raw as Dictionary
				var sp_list: Array[String] = []
				var raw_sp: Variant = rec_d.get("finishing_party_species", [])
				if raw_sp is Array:
					for raw_s in (raw_sp as Array):
						if sp_list.size() < 6:
							sp_list.append(str(raw_s).strip_edges().to_lower())
				side_story_plaque_records[str(rk).strip_edges().to_lower()] = {
					"cleared": bool(rec_d.get("cleared", false)),
					"completion_timestamp_playtime_sec": maxf(0.0, float(rec_d.get("completion_timestamp_playtime_sec", 0.0))),
					"finishing_party_species": sp_list,
				}
	# Sync bag <-> collected_tms both ways so NG+ carried TMs and older saves stay usable in Bag!
	for raw_bk in bag.keys():
		var bk := str(raw_bk).strip_edges().to_lower()
		if bk.begins_with("tm_") and int(bag.get(raw_bk, 0)) > 0 and not collected_tms.has(bk):
			collected_tms[bk] = { "collected": true, "source": "bag_sync", "capsule_id": "" }
	for raw_tk in collected_tms.keys():
		var tk := str(raw_tk).strip_edges().to_lower()
		if tk.begins_with("tm_") and int(bag.get(tk, 0)) <= 0:
			bag[tk] = 1
	# Earlier saves keep their original manuals. Fill only the missing
	# themed rewards, without replaying a ceremony or a currency grant.
	for trial in APEX_TRIALS:
		var tid := str(trial["trial_id"])
		var tm := str(trial["reward_item_id"])
		if tid in cleared_apex_trials and tm.begins_with("tm_") and not has_tm(tm):
			grant_tm(tm, "warden", tid, false, true)
	active_quests = (data.get("active_quests", {}) as Dictionary).duplicate(true) if data.get("active_quests") is Dictionary else {}
	if not data.has("cast_revision") and QuestManager != null:
		# Older journals stored the original NPC and town names with their progress.
		for key in active_quests:
			var definition := QuestManager.get_quest_data(str(key))
			if definition == null or not active_quests[key] is Dictionary:
				continue
			var entry: Dictionary = active_quests[key]
			entry["title"] = definition.title
			entry["objective"] = definition.get_objective_text(int(entry.get("stage", 0)))
			if entry.has("summary"):
				entry["summary"] = definition.summary
	completed_quests.clear()
	if data.get("completed_quests") is Array:
		for raw_cq in (data["completed_quests"] as Array):
			var cqs := str(raw_cq).strip_edges().to_lower()
			if not cqs.is_empty() and not completed_quests.has(cqs):
				completed_quests.append(cqs)
	poi_state_flags = (data.get("poi_state_flags", {}) as Dictionary).duplicate(true) if data.get("poi_state_flags") is Dictionary else {}

	# Classic Overworld Homage Events (A-H)
	red_gyarados_resolved = bool(data.get("red_gyarados_resolved", false))
	has_red_scale = bool(data.get("has_red_scale", false))
	alder_cottage_defeated = bool(data.get("alder_cottage_defeated", false))
	volo_sanctum_defeated = bool(data.get("volo_sanctum_defeated", false))
	shiny_haxorus_resolved = bool(data.get("shiny_haxorus_resolved", false))
	ruin_volcarona_caught = bool(data.get("ruin_volcarona_caught", false))
	ruin_volcarona_fled_or_ko = bool(data.get("ruin_volcarona_fled_or_ko", false))
	sleeping_snorlax_resolved = bool(data.get("sleeping_snorlax_resolved", false))
	has_amber_flute = bool(data.get("has_amber_flute", false))
	has_odd_keystone = bool(data.get("has_odd_keystone", false))
	spiritomb_cairn_resolved = bool(data.get("spiritomb_cairn_resolved", false))
	ambush_balls_resolved.clear()
	var loaded_ambush: Variant = data.get("ambush_balls_resolved", [])
	if loaded_ambush is Array:
		for raw_ab in (loaded_ambush as Array):
			var ab_s := str(raw_ab).strip_edges().to_lower()
			if not ab_s.is_empty() and not ambush_balls_resolved.has(ab_s):
				ambush_balls_resolved.append(ab_s)
	_deserialize_persistent_overworld_shinies(data.get("persistent_overworld_shinies", {}))
	recent_fled_shiny_uid = ""

	# Recover true scene path if a legacy or mid-battle save left last_saved_scene_path stale at Basalt Haven
	# while current_zone_id recorded a different zone (prevents loading straight back into the starting town!).
	var norm_zone := current_zone_id.strip_edges().to_lower()
	if not norm_zone.is_empty() and norm_zone != "basalt_haven":
		var is_default_start := last_saved_scene_path.is_empty() or last_saved_scene_path == "res://scenes/overworld/basalt_haven.tscn"
		if is_default_start or not ResourceLoader.exists(last_saved_scene_path):
			var rec_scene := resolve_scene_path_for_zone(norm_zone)
			if not rec_scene.is_empty():
				last_saved_scene_path = rec_scene
		# If saved inside a shared interior (Med-Bay / Tech-Mart) without last_building_exit, restore exit to that zone!
		if last_saved_scene_path.contains("/interiors/") and last_building_exit.is_empty():
			var exit_sc := resolve_scene_path_for_zone(norm_zone)
			if not exit_sc.is_empty():
				last_building_exit = {
					"scene_path": exit_sc,
					"exit_pos": Vector2.ZERO,
					"facing_dir": Vector2.DOWN,
					"building_id": norm_zone + "_return",
				}
	elif not last_saved_scene_path.is_empty() and not ResourceLoader.exists(last_saved_scene_path):
		last_saved_scene_path = "res://scenes/overworld/basalt_haven.tscn"

	# A pause in the middle of a League run is not a withdrawal. Never
	# infer wins from permanent trainer flags, which survive a blackout.
	citadel_run_active = false
	citadel_cleared_councilors.clear()
	pending_completed_trial_id = ""
	# Older versions wrote recovery data between recording the team and
	# awarding the title. Resume that ceremony without adding a second team.
	if (data.get("autosave_reason", "") == "party_healed"
			and last_saved_scene_path == "res://overworld/apex_observatory.tscn"
			and not is_prime_sovereign and not hall_of_epochs_records.is_empty()
			and bool(get_flag(StoryFlags.CHAMPION_VEX_DEFEATED, false))):
		pending_completed_trial_id = "resume_champion_ceremony"
	var saved_wins: Variant = data.get("citadel_cleared_councilors", [])
	if saved_wins is Array and (last_saved_scene_path in ["res://overworld/epoch_citadel_hub.tscn", "res://overworld/apex_observatory.tscn"] or last_saved_scene_path.begins_with("res://overworld/chambers/council_")):
		for cid in CITADEL_COUNCILOR_IDS:
			if cid in saved_wins:
				citadel_cleared_councilors.append(cid)
		citadel_run_active = not citadel_cleared_councilors.is_empty()
	_reset_preserve_session_fields()
	_extinction_pending_fallen.clear()
	_blackout_in_progress = false
	_is_whiting_out = false
	if is_instance_valid(_active_blackout_overlay):
		_active_blackout_overlay.queue_free()
		_active_blackout_overlay = null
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


func resolve_scene_path_for_zone(zone_id_hint: String) -> String:
	var z := zone_id_hint.strip_edges().to_lower()
	if z.is_empty():
		return ""
	for node_entry: Dictionary in WORLD_MAP_NODES:
		var nid := str(node_entry.get("zone_id", "")).strip_edges().to_lower()
		if nid == z:
			var sp := str(node_entry.get("scene_path", "")).strip_edges()
			if not sp.is_empty() and ResourceLoader.exists(sp):
				return sp
	for dir_prefix in ["res://scenes/overworld/", "res://overworld/"]:
		var cand: String = dir_prefix + z + ".tscn"
		if ResourceLoader.exists(cand):
			return cand
	return ""


func get_save_slot_path(slot_idx: int) -> String:
	if slot_idx == AUTOSAVE_SLOT_INDEX:
		return AUTOSAVE_PATH
	return "user://save_slot_%d.json" % clampi(slot_idx, 0, SAVE_SLOT_COUNT - 1)


func get_active_save_path() -> String:
	return get_save_slot_path(active_save_slot)


func _slot_index_from_path(path: String) -> int:
	var clean := path.strip_edges()
	for i in range(SAVE_SLOT_COUNT):
		if clean == get_save_slot_path(i):
			return i
	return -1


func _load_persisted_active_save_slot() -> void:
	if FileAccess.file_exists(ACTIVE_SAVE_SLOT_PATH):
		var raw := FileAccess.get_file_as_string(ACTIVE_SAVE_SLOT_PATH).strip_edges()
		if raw.is_valid_int():
			active_save_slot = clampi(int(raw), 0, SAVE_SLOT_COUNT - 1)


func set_active_save_slot(slot_idx: int, persist: bool = true) -> void:
	active_save_slot = clampi(slot_idx, 0, SAVE_SLOT_COUNT - 1)
	if persist:
		_atomic_write_text(ACTIVE_SAVE_SLOT_PATH, str(active_save_slot))


func has_autosave() -> bool:
	return has_save_file(AUTOSAVE_PATH)


func get_autosave_preview() -> Dictionary:
	var prev := get_save_preview(AUTOSAVE_PATH)
	prev["slot_index"] = AUTOSAVE_SLOT_INDEX
	prev["slot_label"] = "AUTO-SAVE"
	prev["save_path"] = AUTOSAVE_PATH
	prev["is_autosave"] = true
	prev["is_active_slot"] = false
	return prev


func delete_autosave() -> bool:
	var removed := false
	for rm_p in [AUTOSAVE_PATH, get_backup_save_path(AUTOSAVE_PATH), AUTOSAVE_PATH + ".bak"]:
		if FileAccess.file_exists(rm_p):
			if DirAccess.remove_absolute(ProjectSettings.globalize_path(rm_p)) == OK:
				removed = true
	return removed


func _capture_live_scene_location_for_save() -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	var cur_scene := get_tree().current_scene
	if cur_scene != null and not cur_scene.scene_file_path.is_empty():
		var cur_path := cur_scene.scene_file_path
		if cur_path.contains("arena_battle"):
			# Preserve the exact overworld/interior location bookmarked before entering battle!
			if not return_overworld_state.is_empty():
				var ret_sc := str(return_overworld_state.get("scene_path", "")).strip_edges()
				if not ret_sc.is_empty() and ret_sc.begins_with("res://") and not ret_sc.contains("/tools/"):
					last_saved_scene_path = ret_sc
				var ret_pos: Variant = return_overworld_state.get("position", null)
				if ret_pos is Vector2 and not (ret_pos as Vector2).is_zero_approx():
					last_saved_position = ret_pos as Vector2
				var ret_dir: Variant = return_overworld_state.get("facing_dir", null)
				if ret_dir is Vector2 and (ret_dir as Vector2).length_squared() > 0.01:
					player_facing = (ret_dir as Vector2).normalized()
			return
		if (
			cur_path.begins_with("res://")
			and not cur_path.contains("title_screen")
			and not cur_path.contains("cinematic_intro")
			and not cur_path.contains("title_intro")
			and not cur_path.contains("professor_intro")
			and not cur_path.contains("/tools/")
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


func save_autosave(reason: String = "auto") -> bool:
	## Dedicated crash-recovery Auto-Save written strictly to user://autosave.json (NEVER overwrites manual Slots 1-4!).
	if DisplayServer.get_name() == "headless":
		return false
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		var cp := get_tree().current_scene.scene_file_path
		if cp.contains("/tools/") or cp.contains("title_screen") or cp.contains("cinematic_intro") or cp.contains("professor_intro"):
			return false
	if party.is_empty() and not bool(get_flag("mom_intro_seen", false)):
		return false
	_capture_live_scene_location_for_save()
	sync_live_overworld_shiny_positions()
	var payload: Dictionary = to_save_dict()
	payload["is_autosave"] = true
	payload["autosave_source_slot"] = active_save_slot
	payload["autosave_reason"] = reason
	var json_str: String = JSON.stringify(payload, "\t")
	if not _atomic_write_text(AUTOSAVE_PATH, json_str):
		return false
	_atomic_write_text(get_backup_save_path(AUTOSAVE_PATH), json_str)
	return true


func load_autosave() -> bool:
	## Resume in the originating slot. Legacy checkpoints retain the active slot.
	return load_game(AUTOSAVE_PATH)


func save_game(path: String = "") -> bool:
	var target_path := path.strip_edges()
	if target_path.is_empty():
		target_path = get_active_save_path()
	else:
		var matched_slot := _slot_index_from_path(target_path)
		if matched_slot >= 0:
			set_active_save_slot(matched_slot, true)
	_capture_live_scene_location_for_save()

	sync_live_overworld_shiny_positions()
	var payload: Dictionary = to_save_dict()
	var json_str: String = JSON.stringify(payload, "\t")
	if not _atomic_write_text(target_path, json_str):
		push_warning("GameState: atomic save write failed for '%s'" % target_path)
		return false

	# Mirror verified valid save to .bak for automatic corruption recovery
	var bak_path := get_backup_save_path(target_path)
	_atomic_write_text(bak_path, json_str)

	game_saved.emit(target_path)
	return true


func load_game(path: String = "") -> bool:
	var target_path := path.strip_edges()
	if target_path.is_empty():
		target_path = get_active_save_path()
	var candidates: Array[String] = [target_path]
	var bak_path := get_backup_save_path(target_path)
	if not candidates.has(bak_path):
		candidates.append(bak_path)
	var alt_bak := target_path + ".bak"
	if not candidates.has(alt_bak):
		candidates.append(alt_bak)
	if target_path == SAVE_PATH and not candidates.has(LEGACY_SAVE_PATH):
		candidates.append(LEGACY_SAVE_PATH)

	var loaded_dict: Dictionary = {}
	var used_path := ""
	for cand in candidates:
		loaded_dict = _try_read_valid_save_dict(cand)
		if not loaded_dict.is_empty():
			used_path = cand
			break

	if loaded_dict.is_empty():
		if FileAccess.file_exists(target_path):
			push_warning("GameState: save file is corrupted and no valid backup exists: %s" % target_path)
		return false

	clear_battle_knocked_off_items()
	var matched_slot := _slot_index_from_path(target_path)
	if target_path == AUTOSAVE_PATH:
		matched_slot = int(loaded_dict.get("autosave_source_slot", -1))
	if matched_slot >= 0 and matched_slot < SAVE_SLOT_COUNT:
		set_active_save_slot(matched_slot, true)

	from_save_dict(loaded_dict)
	# Self-heal primary save file if we recovered from .bak
	if used_path != target_path and (used_path == bak_path or used_path == alt_bak):
		_atomic_write_text(target_path, JSON.stringify(loaded_dict, "\t"))
	game_loaded.emit(used_path)
	return true


func has_save_file(path: String = "") -> bool:
	var target_path := path.strip_edges()
	if target_path.is_empty():
		target_path = get_active_save_path()
	if not _try_read_valid_save_dict(target_path).is_empty():
		return true
	if not _try_read_valid_save_dict(get_backup_save_path(target_path)).is_empty():
		return true
	if target_path == SAVE_PATH and not _try_read_valid_save_dict(LEGACY_SAVE_PATH).is_empty():
		return true
	return false


func has_any_save_slot() -> bool:
	for i in range(SAVE_SLOT_COUNT):
		if has_save_file(get_save_slot_path(i)):
			return true
	return false


func delete_save_slot(slot_idx: int) -> bool:
	var sp := get_save_slot_path(slot_idx)
	var removed := false
	var targets: Array[String] = [sp, get_backup_save_path(sp), sp + ".bak"]
	if slot_idx == 0:
		targets.append(LEGACY_SAVE_PATH)
	for rm_p in targets:
		if FileAccess.file_exists(rm_p):
			if DirAccess.remove_absolute(ProjectSettings.globalize_path(rm_p)) == OK:
				removed = true
	return removed


func copy_save_slot(from_slot: int, to_slot: int) -> bool:
	var src_i := clampi(from_slot, 0, SAVE_SLOT_COUNT - 1)
	var dst_i := clampi(to_slot, 0, SAVE_SLOT_COUNT - 1)
	if src_i == dst_i:
		return false
	var src_p := get_save_slot_path(src_i)
	var parsed := _try_read_valid_save_dict(src_p)
	if parsed.is_empty():
		parsed = _try_read_valid_save_dict(get_backup_save_path(src_p))
	if parsed.is_empty() and src_i == 0:
		parsed = _try_read_valid_save_dict(LEGACY_SAVE_PATH)
	if parsed.is_empty():
		return false
	var dst_p := get_save_slot_path(dst_i)
	var payload := JSON.stringify(parsed, "\t")
	if not _atomic_write_text(dst_p, payload):
		return false
	_atomic_write_text(get_backup_save_path(dst_p), payload)
	return true


func get_all_save_slot_previews() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(SAVE_SLOT_COUNT):
		var sp := get_save_slot_path(i)
		var prev := get_save_preview(sp)
		prev["slot_index"] = i
		prev["slot_label"] = "SLOT %d" % (i + 1)
		prev["save_path"] = sp
		prev["is_active_slot"] = (i == active_save_slot)
		out.append(prev)
	return out


func is_save_slot_ng_plus_eligible(slot_idx: int) -> bool:
	var prev := get_save_preview(get_save_slot_path(slot_idx))
	return bool(prev.get("ng_plus_eligible", false))


func get_ng_plus_eligible_slots() -> Array[int]:
	var out: Array[int] = []
	for i in range(SAVE_SLOT_COUNT):
		if is_save_slot_ng_plus_eligible(i):
			out.append(i)
	return out


func has_any_ng_plus_eligible_slot() -> bool:
	return not get_ng_plus_eligible_slots().is_empty()


func get_ng_plus_scaled_level(base_level: int) -> int:
	var lv := clampi(base_level, 1, MAX_LEVEL)
	if ng_plus_cycle <= 0 or not ng_plus_scaled_challenge:
		return lv
	var mult := 1.0 + 0.20 * float(mini(ng_plus_cycle, 3))
	return clampi(int(round(float(lv) * mult)), lv, MAX_LEVEL)


func _ensure_reverse_evo_cache() -> void:
	if not _reverse_evo_cache.is_empty():
		return
	for pre_k in SPECIES_EVOLUTIONS.keys():
		var pre_id := str(pre_k).strip_edges().to_lower()
		var ev: Variant = SPECIES_EVOLUTIONS[pre_k]
		if ev is Dictionary:
			var d := ev as Dictionary
			var to_id := str(d.get("into", d.get("to_species", d.get("evolves_to", d.get("target_species_id", ""))))).strip_edges().to_lower()
			if not to_id.is_empty() and not _reverse_evo_cache.has(to_id):
				_reverse_evo_cache[to_id] = pre_id
	for stone_k in EvolutionManager.STONE_EVOLUTIONS.keys():
		var tbl: Variant = EvolutionManager.STONE_EVOLUTIONS[stone_k]
		if tbl is Dictionary:
			for from_k in (tbl as Dictionary).keys():
				var from_id := str(from_k).strip_edges().to_lower()
				var to_id := str((tbl as Dictionary)[from_k]).strip_edges().to_lower()
				if not to_id.is_empty() and not _reverse_evo_cache.has(to_id):
					_reverse_evo_cache[to_id] = from_id
	for from_k in CampBondingUI.FRIENDSHIP_EVOLUTIONS.keys():
		var rule: Variant = CampBondingUI.FRIENDSHIP_EVOLUTIONS[from_k]
		if rule is Dictionary:
			var from_id := str(from_k).strip_edges().to_lower()
			for time_k in ["day", "night"]:
				var to_id := str((rule as Dictionary).get(time_k, "")).strip_edges().to_lower()
				if not to_id.is_empty() and not _reverse_evo_cache.has(to_id):
					_reverse_evo_cache[to_id] = from_id
	# Otter starter/line reverse chain
	_reverse_evo_cache["otteride"] = "otterix"
	_reverse_evo_cache["otternova"] = "otteride"
	# Ambree 18 evolutions -> Ambree
	for amb_k in AmbreeEvolutionDB.get_all_evolution_species_ids():
		var ak := str(amb_k).strip_edges().to_lower()
		if not ak.is_empty():
			_reverse_evo_cache[ak] = AmbreeEvolutionDB.BASE_SPECIES_ID
	# Operation Synapse Tyranid Bio-Form reverse evolution chains
	for tyr_sp in TyranidSpeciesDB.get_all_species_ids():
		var tid := str(tyr_sp).strip_edges().to_lower()
		for raw_tev in TyranidSpeciesDB.get_evolutions(tid):
			if raw_tev is Dictionary:
				var nxt := str((raw_tev as Dictionary).get("into", "")).strip_edges().to_lower()
				if not nxt.is_empty() and not _reverse_evo_cache.has(nxt):
					_reverse_evo_cache[nxt] = tid
	# Ported Pokédex reverse evolution chains directly from GameState.ported_species_db
	PortedDexLoader.ensure_loaded()
	for raw_sp in ported_species_db.keys():
		var sp_id := str(raw_sp).strip_edges().to_lower()
		var entry_v: Variant = ported_species_db[raw_sp]
		if not (entry_v is Dictionary):
			continue
		var entry := entry_v as Dictionary
		var single_evo: Variant = entry.get("evolution", {})
		if single_evo is Dictionary and not (single_evo as Dictionary).is_empty():
			var sd := single_evo as Dictionary
			var nxt := str(sd.get("into", sd.get("to_species", sd.get("evolves_to", sd.get("species_id", ""))))).strip_edges().to_lower()
			if not nxt.is_empty() and not _reverse_evo_cache.has(nxt):
				_reverse_evo_cache[nxt] = sp_id
		var evs: Variant = entry.get("evolutions", entry.get("evolves_to", []))
		if evs is Array:
			for raw_ev in (evs as Array):
				var nxt := ""
				if raw_ev is Dictionary:
					var rd := raw_ev as Dictionary
					nxt = str(rd.get("into", rd.get("to_species", rd.get("species_id", rd.get("species", ""))))).strip_edges().to_lower()
				elif raw_ev is String:
					nxt = str(raw_ev).strip_edges().to_lower()
				if not nxt.is_empty() and not _reverse_evo_cache.has(nxt):
					_reverse_evo_cache[nxt] = sp_id


func get_base_evolution_species(species_id: String) -> String:
	## Walks backwards to Stage-1 base form (Pokémon Infinite Fusion NG+ style).
	## Legendaries, Mythicals, Ultra Beasts, and standalone species remain themselves!
	var cur := species_id.strip_edges().to_lower()
	if cur.is_empty() or is_legendary_species(cur):
		return cur
	_ensure_reverse_evo_cache()
	var visited := { cur: true }
	for _hop in range(4):
		if not _reverse_evo_cache.has(cur):
			break
		var pre := str(_reverse_evo_cache[cur])
		if pre.is_empty() or visited.has(pre):
			break
		visited[pre] = true
		cur = pre
	return cur


func devolve_creature_for_ng_plus(mon: Dictionary, target_level: int = 5) -> Dictionary:
	## Reverts a carried-over creature to its Lv. 5 base evolutionary stage (Infinite Fusion NG+),
	## preserving Shiny status, Fusion status, Nature (+ Mint override), IVs (+ Hyper Training),
	## Ability (+ HA flag), Gender, Nickname, Ball, Custom Sprite, Anomaly Variant & unhatched Eggs!
	if bool(mon.get("is_egg", false)):
		var kept_egg := mon.duplicate(true)
		kept_egg.erase("pc_box")
		kept_egg.erase("pc_slot")
		kept_egg["ng_plus_inherited"] = true
		return kept_egg

	var lv := clampi(target_level, 1, 20)
	var is_sh := bool(mon.get("is_shiny", mon.get("shiny", false)))
	var orig_nick := str(mon.get("nickname", "")).strip_edges()
	var orig_ball := str(mon.get("caught_ball_id", "poke_ball"))
	var orig_nature := str(mon.get("nature", ""))
	var orig_mint_ov := str(mon.get("nature_stat_override", "")).strip_edges().to_lower()
	var orig_gender := str(mon.get("gender", "")).strip_edges().to_upper()
	var orig_ability := str(mon.get("ability", ""))
	var orig_ha := bool(mon.get("hidden_ability_unlocked", false))
	var orig_ivs: Dictionary = (mon.get("ivs", {}) as Dictionary).duplicate(true) if (mon.get("ivs") is Dictionary) else {}
	var orig_ht: Array = (mon.get("hyper_trained_stats", []) as Array).duplicate(true) if (mon.get("hyper_trained_stats") is Array) else []
	var orig_anom := str(mon.get("anomaly_variant", ""))
	var orig_ribbons: Array = (mon.get("ribbons", []) as Array).duplicate(true) if (mon.get("ribbons") is Array) else []
	var orig_spr_key := str(mon.get("selected_sprite_key", ""))
	var orig_fus_var := str(mon.get("fusion_sprite_variant", ""))

	var out_mon: Dictionary = {}
	if bool(mon.get("is_triple_fused", false)):
		# Preserve Triple Fusion trio identity, partner snapshots & Lv. 5 stats!
		out_mon = mon.duplicate(true)
		out_mon["level"] = lv
		out_mon["exp"] = 0
		out_mon["held_item"] = ""
		out_mon["status"] = ""
		out_mon["evs"] = { "hp": 0, "atk": 0, "def": 0, "sp_atk": 0, "sp_def": 0, "spd": 0 }
		out_mon["moves"] = get_default_moves_for_level(str(out_mon.get("species_id", "kindlony")), lv)
		if out_mon.get("fused_partners_data") is Array:
			var dev_fps: Array[Dictionary] = []
			for raw_fp in (out_mon["fused_partners_data"] as Array):
				if raw_fp is Dictionary:
					dev_fps.append(devolve_creature_for_ng_plus(raw_fp as Dictionary, lv))
			out_mon["fused_partners_data"] = dev_fps
	elif bool(mon.get("is_fused", false)):
		var h_orig := str(mon.get("head_species_id", mon.get("head_id", mon.get("species_id", "kindlony")))).strip_edges().to_lower()
		var b_orig := str(mon.get("body_species_id", mon.get("body_id", "finnyx"))).strip_edges().to_lower()
		var h_base := get_base_evolution_species(h_orig)
		var b_base := get_base_evolution_species(b_orig)
		out_mon = PostgameEncounterManager.create_fused_creature(h_base, b_base, lv, is_sh, false)
		if not orig_fus_var.is_empty():
			out_mon["fusion_sprite_variant"] = orig_fus_var
	elif mon.get("fused_partner_data") is Dictionary and not (mon["fused_partner_data"] as Dictionary).is_empty():
		# Preserve Legendary Form Fusions (White/Black Kyurem, Dusk Mane/Dawn Wings Necrozma, Ice/Shadow Rider Calyrex) and their fused partner!
		out_mon = mon.duplicate(true)
		out_mon["level"] = lv
		out_mon["exp"] = 0
		out_mon["held_item"] = ""
		out_mon["status"] = ""
		out_mon["evs"] = { "hp": 0, "atk": 0, "def": 0, "sp_atk": 0, "sp_def": 0, "spd": 0 }
		out_mon["moves"] = get_default_moves_for_level(str(out_mon.get("species_id", "kyurem")), lv)
		out_mon["fused_partner_data"] = devolve_creature_for_ng_plus(mon["fused_partner_data"] as Dictionary, lv)
	else:
		var sp_orig := str(mon.get("species_id", "kindlony")).strip_edges().to_lower()
		var sp_base := get_base_evolution_species(sp_orig)
		out_mon = create_creature(sp_base, lv, orig_nature)

	if not orig_nick.is_empty():
		out_mon["nickname"] = orig_nick
		out_mon["display_name"] = orig_nick
		out_mon["is_nicknamed"] = true
	if not orig_ball.is_empty():
		out_mon["caught_ball_id"] = PokeBallDatabase.normalize_ball_id(orig_ball)
	if not orig_nature.is_empty():
		out_mon["nature"] = orig_nature
	if not orig_mint_ov.is_empty() and NATURES.has(orig_mint_ov):
		out_mon["nature_stat_override"] = orig_mint_ov
	if orig_gender in ["M", "F", "N"]:
		out_mon["gender"] = orig_gender
	if not orig_ability.is_empty():
		out_mon["ability"] = orig_ability
		out_mon["ability_id"] = orig_ability
	if orig_ha:
		out_mon["hidden_ability_unlocked"] = true
		out_mon["has_hidden_ability"] = true
	if not orig_ivs.is_empty():
		out_mon["ivs"] = orig_ivs
	if not orig_ht.is_empty():
		out_mon["hyper_trained_stats"] = orig_ht
	if not orig_anom.is_empty():
		out_mon["anomaly_variant"] = orig_anom
	if not orig_ribbons.is_empty():
		out_mon["ribbons"] = orig_ribbons
	if not orig_spr_key.is_empty() and str(out_mon.get("species_id", "")) == str(mon.get("species_id", "")):
		out_mon["selected_sprite_key"] = orig_spr_key
	out_mon.erase("pc_box")
	out_mon.erase("pc_slot")
	out_mon["is_shiny"] = is_sh
	out_mon["shiny"] = is_sh
	out_mon["evs"] = { "hp": 0, "atk": 0, "def": 0, "sp_atk": 0, "sp_def": 0, "spd": 0 }
	out_mon["ng_plus_inherited"] = true
	_recalculate_member_stats(out_mon)
	out_mon["hp"] = int(out_mon.get("max_hp", 20))
	out_mon["current_hp"] = int(out_mon.get("max_hp", 20))
	return out_mon


func _has_champion_clear(data: Dictionary) -> bool:
	var flags: Variant = data.get("story_flags", data.get("flags", {}))
	if bool(data.get("is_prime_sovereign", false)):
		return true
	if flags is Dictionary:
		for key in ["champion_defeated", "champion_cleared", StoryFlags.CHAMPION_VEX_DEFEATED, "apex_league_cleared"]:
			if bool(flags.get(key, false)):
				return true
	# Early saves sometimes only recorded the Hall. A later cycle can
	# inherit that history before it wins its own League.
	var history: Variant = data.get("hall_of_epochs_records", [])
	return int(data.get("ng_plus_cycle", 0)) == 0 and history is Array and not history.is_empty()


func start_new_game_plus(
	source_slot: int,
	target_slot: int,
	options: Dictionary = {},
	mode_cfg: Dictionary = {}
) -> Dictionary:
	## Launches a Pokémon Infinite Fusion-style New Game+ cycle from a Champion-cleared save slot
	## into target_slot (can overwrite the same slot OR branch into a separate slot!).
	if source_slot < 0 or source_slot >= SAVE_SLOT_COUNT or target_slot < 0 or target_slot >= SAVE_SLOT_COUNT:
		return { "ok": false, "reason": "invalid_slot" }
	var src_i := source_slot
	var dst_i := target_slot
	var src_path := get_save_slot_path(src_i)
	var raw_src := _try_read_valid_save_dict(src_path)
	if raw_src.is_empty():
		raw_src = _try_read_valid_save_dict(get_backup_save_path(src_path))
	if raw_src.is_empty() and src_i == 0:
		raw_src = _try_read_valid_save_dict(LEGACY_SAVE_PATH)
	if raw_src.is_empty():
		return { "ok": false, "reason": "source_save_missing" }

	var src_data := _migrate_save_dict(raw_src)
	if not _has_champion_clear(src_data):
		return { "ok": false, "reason": "champion_required" }
	var carry_pokemon: bool = bool(options.get("carry_pokemon", true))
	var carry_dex: bool = bool(options.get("carry_dex", true))
	var carry_unlocks: bool = bool(options.get("carry_unlocks", true))
	var scaled_challenge: bool = bool(options.get("scaled_challenge", false))

	var prev_cycle: int = maxi(0, int(src_data.get("ng_plus_cycle", 0)))
	var next_cycle: int = prev_cycle + 1
	var inherited_trainer_name := str(src_data.get("trainer_name", "SCOUT")).strip_edges()
	var inherited_rival_name := str(src_data.get("rival_name", "Rory")).strip_edges()
	var inherited_trainer_style := str(src_data.get("trainer_style", "scout_a")).strip_edges().to_lower()

	# Gather devolved Lv. 5 collection from Party + AmberBox (Pokémon Infinite Fusion style!) & salvage held items!
	var inherited_box: Array[Dictionary] = []
	var salvaged_held_items: Dictionary = {}
	if carry_pokemon:
		for raw_arr_key in ["party", "amber_box"]:
			var raw_list: Variant = src_data.get(raw_arr_key, [])
			if raw_list is Array:
				for raw_m in (raw_list as Array):
					if raw_m is Dictionary:
						var norm_m := _normalize_creature_dict(raw_m as Dictionary)
						var h_id := str(norm_m.get("held_item", "")).strip_edges().to_lower()
						if not h_id.is_empty():
							salvaged_held_items[h_id] = int(salvaged_held_items.get(h_id, 0)) + 1
						inherited_box.append(devolve_creature_for_ng_plus(norm_m, 5))

	# Snapshot Dex, Sprites, Unlocks & Economy before fresh reset
	var saved_paleodex: Dictionary = (src_data.get("paleodex", {}) as Dictionary).duplicate(true) if (src_data.get("paleodex") is Dictionary) else {}
	var saved_fusion_dex: Dictionary = (src_data.get("fusion_dex_entries", {}) as Dictionary).duplicate(true) if (src_data.get("fusion_dex_entries") is Dictionary) else {}
	var saved_anom_dex: Dictionary = (src_data.get("anomaly_dex", {}) as Dictionary).duplicate(true) if (src_data.get("anomaly_dex") is Dictionary) else {}
	var saved_anom_troph: Dictionary = (src_data.get("anomaly_trophies", {}) as Dictionary).duplicate(true) if (src_data.get("anomaly_trophies") is Dictionary) else {}
	var saved_pref_spr: Dictionary = (src_data.get("preferred_species_sprites", {}) as Dictionary).duplicate(true) if (src_data.get("preferred_species_sprites") is Dictionary) else {}
	var saved_shiny_charm: bool = bool(src_data.get("has_shiny_charm", src_data.get("shiny_charm_awarded", false)))
	var saved_wallet: int = maxi(1000, int(src_data.get("currency", src_data.get("wallet", 1000))))
	var saved_bp: int = maxi(0, int(src_data.get("battle_points", 0)))
	var saved_shards: int = maxi(0, int(src_data.get("relic_shards", 0)))
	var saved_tokens: int = maxi(0, int(src_data.get("game_tokens", 0)))
	var saved_wardrobe: Dictionary = (src_data.get("trainer_wardrobe", {}) as Dictionary).duplicate(true) if (src_data.get("trainer_wardrobe") is Dictionary) else {}
	var saved_tms: Dictionary = (src_data.get("collected_tms", {}) as Dictionary).duplicate(true) if (src_data.get("collected_tms") is Dictionary) else {}
	var saved_relics: Dictionary = (src_data.get("collected_relics", {}) as Dictionary).duplicate(true) if (src_data.get("collected_relics") is Dictionary) else {}
	var saved_inf_splicers: bool = bool(src_data.get("infinite_resonance_splicers", false))
	var saved_hof: Array = (src_data.get("hall_of_epochs_records", []) as Array).duplicate(true) if (src_data.get("hall_of_epochs_records") is Array) else []

	# Fresh story reset (clears badges/story/trainers/legendaries & rolls a NEW guaranteed random Shiny Legendary!)
	var dst_path := get_save_slot_path(dst_i)
	var previous_slot := active_save_slot
	reset_for_new_game(false, dst_path)
	if not mode_cfg.is_empty():
		set_game_mode_config(mode_cfg, false)

	if not inherited_trainer_name.is_empty():
		trainer_name = inherited_trainer_name
	if not inherited_rival_name.is_empty():
		set_rival_name(inherited_rival_name)
	if not inherited_trainer_style.is_empty():
		trainer_style = inherited_trainer_style
	ng_plus_cycle = next_cycle
	ng_plus_scaled_challenge = scaled_challenge
	ng_plus_source_slot = src_i

	if carry_pokemon:
		storage_box = inherited_box
		ensure_pc_box_layout()
	if carry_dex:
		paleodex = saved_paleodex
		fusion_dex_entries = saved_fusion_dex
		anomaly_dex = saved_anom_dex
		anomaly_trophies = saved_anom_troph
		preferred_species_sprites = saved_pref_spr
		shiny_charm_awarded = saved_shiny_charm
		if saved_shiny_charm:
			bag["shiny_charm"] = 1
	if carry_unlocks:
		wallet = saved_wallet
		battle_points = saved_bp
		relic_shards = saved_shards
		game_tokens = saved_tokens
		trainer_wardrobe = saved_wardrobe
		collected_tms = saved_tms
		collected_relics = saved_relics
		for raw_tm_id in collected_tms.keys():
			var tm_k := str(raw_tm_id).strip_edges().to_lower()
			if tm_k.begins_with("tm_"):
				bag[tm_k] = maxi(int(bag.get(tm_k, 0)), 1)
		for raw_rel_id in collected_relics.keys():
			var rel_k := str(raw_rel_id).strip_edges().to_lower()
			if not rel_k.is_empty():
				bag[rel_k] = maxi(int(bag.get(rel_k, 0)), 1)
		var src_bag: Variant = src_data.get("bag", {})
		if src_bag is Dictionary:
			for raw_sbk in (src_bag as Dictionary).keys():
				var sbk := str(raw_sbk).strip_edges().to_lower()
				var sbq := int((src_bag as Dictionary).get(raw_sbk, 0))
				if sbq > 0 and (sbk.begins_with("tm_") or HELD_RELIC_CATALOG.has(sbk) or not RelicManager.get_relic_data(sbk).is_empty() or MultitypeHelper.is_plate(sbk)):
					bag[sbk] = maxi(int(bag.get(sbk, 0)), sbq)
		for salv_k in salvaged_held_items.keys():
			bag[salv_k] = int(bag.get(salv_k, 0)) + int(salvaged_held_items[salv_k])
		infinite_resonance_splicers = saved_inf_splicers
		if saved_inf_splicers:
			set_flag(StoryFlags.HAS_INFINITE_SPLICERS, true, false)
		bag["dna_splicer"] = maxi(int(bag.get("dna_splicer", 0)), 3)
		for raw_hof in saved_hof:
			if raw_hof is Dictionary:
				hall_of_epochs_records.append(raw_hof as Dictionary)

	# Persist NG+ slot immediately so it shows right away on all Save Slot menus
	if not save_game(dst_path):
		set_active_save_slot(previous_slot, true)
		from_save_dict(src_data)
		return { "ok": false, "reason": "save_failed" }
	return {
		"ok": true,
		"source_slot": src_i,
		"target_slot": dst_i,
		"ng_plus_cycle": ng_plus_cycle,
		"carried_pokemon_count": inherited_box.size(),
		"destined_shiny_legendary": get_destined_shiny_legendary(),
		"scaled_challenge": ng_plus_scaled_challenge,
	}


func format_playtime(total_seconds: float) -> String:
	var clamped := maxi(0, int(floor(total_seconds)))
	var hours := clamped / 3600
	var minutes := (clamped % 3600) / 60
	return "%02d:%02d" % [hours, minutes]


func get_save_preview(path: String = "") -> Dictionary:
	var target_path := path.strip_edges()
	if target_path.is_empty():
		target_path = get_active_save_path()
	var parsed_dict := _try_read_valid_save_dict(target_path)
	if parsed_dict.is_empty():
		parsed_dict = _try_read_valid_save_dict(get_backup_save_path(target_path))
	if parsed_dict.is_empty() and target_path == SAVE_PATH:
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
				var is_egg_mon := bool(m.get("is_egg", false))
				var prev_entry: Dictionary = {
					"species_id": sp_id,
					"level": clampi(int(m.get("level", 1)), 1, MAX_LEVEL),
					"is_shiny": (not is_egg_mon) and bool(m.get("is_shiny", m.get("shiny", false))),
				}
				if is_egg_mon:
					prev_entry["is_egg"] = true
					if m.has("egg_accent_hex"):
						prev_entry["egg_accent_hex"] = str(m.get("egg_accent_hex", "ffb020"))
				if bool(m.get("is_fused", false)):
					prev_entry["is_fused"] = true
					prev_entry["head_species_id"] = str(m.get("head_species_id", m.get("head_id", ""))).strip_edges().to_lower()
					prev_entry["body_species_id"] = str(m.get("body_species_id", m.get("body_id", ""))).strip_edges().to_lower()
					if m.has("fusion_sprite_variant"):
						prev_entry["fusion_sprite_variant"] = str(m.get("fusion_sprite_variant", ""))
					var f_alt := maxi(0, int(m.get("fusion_sprite_index", m.get("sprite_alt_index", m.get("fusion_variant_index", 0)))))
					if f_alt > 0 or m.has("fusion_sprite_index") or m.has("sprite_alt_index") or m.has("fusion_variant_index"):
						prev_entry["fusion_sprite_index"] = f_alt
						prev_entry["sprite_alt_index"] = f_alt
						prev_entry["fusion_variant_index"] = f_alt
				if not str(m.get("selected_sprite_key", "")).strip_edges().is_empty():
					prev_entry["selected_sprite_key"] = str(m.get("selected_sprite_key", ""))
				if bool(m.get("is_triple_fused", false)):
					prev_entry["is_triple_fused"] = true
					prev_entry["triple_species_ids"] = (m.get("triple_species_ids", []) as Array).duplicate()
				if not str(m.get("deoxys_form", "")).is_empty():
					prev_entry["deoxys_form"] = str(m.get("deoxys_form", ""))
				if not str(m.get("current_form_id", "")).is_empty():
					prev_entry["current_form_id"] = str(m.get("current_form_id", ""))
				party_preview.append(prev_entry)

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
	var raw_flags: Variant = data.get("story_flags", data.get("flags", {}))
	var flags_d: Dictionary = raw_flags as Dictionary if raw_flags is Dictionary else {}
	var fusion_unlocked := bool(data.get("fusion_region_unlocked", false)) or bool(flags_d.get("fusion_region_unlocked", false)) or is_sovereign
	var ng_cycle: int = maxi(0, int(data.get("ng_plus_cycle", 0)))
	var ng_eligible: bool = _has_champion_clear(data)
	var box_arr: Variant = data.get("amber_box", [])
	var box_cnt: int = (box_arr as Array).size() if box_arr is Array else 0
	var resolved_zone_id := str(data.get("current_zone_id", "")).strip_edges().to_lower()
	if resolved_zone_id.is_empty():
		resolved_zone_id = scene_p.get_file().get_basename().strip_edges().to_lower()
	var resolved_location_name := _resolve_save_location_display_name(resolved_zone_id, scene_p)
	var saved_ts := str(data.get("saved_timestamp", "")).strip_edges()

	return {
		"exists": true,
		"schema_version": int(data.get("schema_version", SAVE_SCHEMA_VERSION)),
		"saved_timestamp": saved_ts,
		"is_autosave": bool(data.get("is_autosave", false)),
		"autosave_reason": str(data.get("autosave_reason", "")),
		"trainer_name": t_name,
		"rival_name": str(data.get("rival_name", "Rory")).strip_edges(),
		"trainer_style": str(data.get("trainer_style", "scout_a")),
		"is_extinction_mode": is_ext,
		"ruleset_mode": "extinction" if is_ext else "standard",
		"is_prime_sovereign": is_sovereign,
		"fusion_region_unlocked": fusion_unlocked,
		"ng_plus_cycle": ng_cycle,
		"ng_plus_scaled_challenge": bool(data.get("ng_plus_scaled_challenge", false)),
		"ng_plus_eligible": ng_eligible,
		"box_count": box_cnt,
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
		"zone_id": resolved_zone_id,
		"location_name": resolved_location_name,
		"position": saved_pos,
	}


static func _resolve_save_location_display_name(zone_id: String, scene_path: String) -> String:
	var z := zone_id.strip_edges().to_lower()
	var file_base := scene_path.get_file().get_basename().strip_edges().to_lower()
	for node_entry: Dictionary in WORLD_MAP_NODES:
		var nid := str(node_entry.get("zone_id", "")).strip_edges().to_lower()
		var npath := str(node_entry.get("scene_path", "")).strip_edges()
		if (not z.is_empty() and nid == z) or (not scene_path.is_empty() and npath == scene_path) or (not file_base.is_empty() and nid == file_base):
			var dname := str(node_entry.get("display_name", "")).strip_edges()
			if not dname.is_empty():
				return dname
	var interior_names: Dictionary = {
		"valencius_lab_interior": "von Valencius Lab",
		"med_bay_interior": "Amber-Core Med-Bay",
		"medbay_1f": "Amber-Core Med-Bay",
		"medbay_2f": "Med-Bay 2F Lounge",
		"player_bedroom_interior": "Aurora's Room",
		"player_house_1f": "Aurora's House",
		"player_house": "Aurora's House",
		"vex_house": "%s's House" % (GameState.get_rival_name() if GameState != null else "Rory"),
		"basalt_wheelworks": "Basalt Wheelworks",
		"battle_dojo": "Basalt Battle Dojo",
		"guild_hall": "Kindle Guild Hall",
	}
	if interior_names.has(file_base):
		return str(interior_names[file_base])
	if interior_names.has(z):
		return str(interior_names[z])
	var fallback_raw := z if not z.is_empty() else file_base
	if fallback_raw.is_empty():
		return "Basalt Haven"
	return fallback_raw.replace("_", " ").capitalize()


const NEW_GAME_EXPLICIT_RESET_FLAGS: PackedStringArray = [
	"destined_shiny_legendary",
	"quest_shiny_ambree_started",
	"shiny_ambree_caught",
	"chonk_2_0_caught",
	"rotom_outpost_caught",
	"bought_scam_rock",
	"defeated_prehistoric_joey",
	"defeated_suspicious_rock",
	"red_gyarados_resolved",
	"has_red_scale",
	"alder_cottage_defeated",
	"volo_sanctum_defeated",
	"shiny_haxorus_resolved",
	"ruin_volcarona_caught",
	"ruin_volcarona_fled_or_ko",
	"sleeping_snorlax_resolved",
	"has_amber_flute",
	"has_odd_keystone",
	"spiritomb_cairn_resolved",
	"quest_synapse_act",
	"synapse_act1_briefed",
	"synapse_dampener_obtained",
	"synapse_swarmlord_resolved",
	"hive_mind_master_emblem_obtained",
	"synapse_act4_epilogue_seen",
	"synapse_spires_severed",
	"synapse_first_guardians",
	"synapse_field_report",
	"ferry_bell_found",
	"synapse_rift_echoes_resolved",
	"valencius_necrozma_kit_claimed",
	"megalo_tower_necrozma_cleared",
	"ultra_necrozma_defeated",
	"syndicate_hq_vault_claimed",
	"syndicate_hq_grunt_west_defeated",
	"syndicate_hq_grunt_east_defeated",
	"syndicate_hq_exec_cleared",
	"act1_vex_town_greeting_done",
	"act1_vex_town_battle_done",
	"chonk_2_0_shiny_locked",
	"has_sun_plume_crest",
	"sun_plume_crest_unlocked",
	"sun_plume_covenant_complete",
]


func reset_new_game(delete_existing_save: bool = false, path: String = SAVE_PATH) -> void:
	## Alias for reset_for_new_game() ensuring all New Game entry points clear every flag cleanly.
	reset_for_new_game(delete_existing_save, path)


func _clear_new_game_explicit_flags() -> void:
	for fk: String in NEW_GAME_EXPLICIT_RESET_FLAGS:
		flags.erase(fk)
		story_flags.erase(fk)
		gag_flags.erase(fk)
		poi_state_flags.erase(fk)
	pending_legendary_id = ""
	pending_legendary_level = 75
	pending_legendary_return_portal.clear()
	red_gyarados_resolved = false
	has_red_scale = false
	alder_cottage_defeated = false
	volo_sanctum_defeated = false
	shiny_haxorus_resolved = false
	ruin_volcarona_caught = false
	ruin_volcarona_fled_or_ko = false
	sleeping_snorlax_resolved = false
	has_amber_flute = false
	has_odd_keystone = false
	spiritomb_cairn_resolved = false
	ambush_balls_resolved.clear()
	persistent_overworld_shinies.clear()
	_persistent_shiny_seq = 0
	recent_fled_shiny_uid = ""


func reset_for_new_game(delete_existing_save: bool = false, path: String = "") -> void:
	# Note: Global TrainerSettings (user://trainer_settings.cfg) are intentionally preserved!
	var target_path := path.strip_edges()
	if target_path.is_empty():
		target_path = get_active_save_path()
	else:
		var matched_slot := _slot_index_from_path(target_path)
		if matched_slot >= 0:
			set_active_save_slot(matched_slot, true)
	EpochMedalManager.dismiss_active_toast()
	clear_battle_knocked_off_items()
	if delete_existing_save:
		for rm_p in [target_path, get_backup_save_path(target_path), target_path + ".bak"]:
			if FileAccess.file_exists(rm_p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(rm_p))
	trainer_name = "SCOUT"
	rival_name = "Rory"
	trainer_style = "scout_a"
	ruleset_mode = "standard"
	ng_plus_cycle = 0
	ng_plus_scaled_challenge = false
	ng_plus_source_slot = -1
	game_mode = GameModeConfig.MODE_CLASSIC
	game_mode_config = GameModeConfig.default_config()
	challenger_beacon_steps = 0
	last_expired_repel_item = ""
	player_starter_id = ""
	rival_starter_id = ""
	playtime_seconds = 0.0
	world_time_hours = 10.0
	if TimeOfDayManager != null:
		TimeOfDayManager.sync_from_game_state(false)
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
		"dna_splicer": 3,
		"helix_reverser": 2,
	}
	badges.clear()
	flags.clear()
	story_flags.clear()
	gag_flags.clear()
	soft_reset_meta.clear()
	defeated_trainers.clear()
	defeated_superbosses.clear()
	defeated_triple_bosses.clear()
	_init_default_triple_boss_records()
	mounted_triple_boss_plaques.clear()
	mounted_original_legendary_plaques.clear()
	collected_pickups.clear()
	cleared_apex_trials.clear()
	trial_emblems.clear()
	active_trial_id = ""
	current_gym_trial_id = ""
	pending_completed_trial_id = ""
	pending_post_battle_dialogue.clear()
	pending_superboss_victory.clear()
	recent_story_events.clear()
	legendary_states = {
		"ignition_fossil": "unencountered",
		"conduit_fossil": "unencountered",
		"extinction_fossil": "unencountered",
	}
	_last_emitted_story_act = 1
	# Immediately pick a fresh random guaranteed Shiny Legendary for this new playthrough
	get_destined_shiny_legendary()
	paleodex.clear()
	anomaly_dex.clear()
	anomaly_trophies.clear()
	shiny_charm_awarded = false
	shiny_pity_counter = 0
	legendary_shiny_pity_counter = 0
	catch_combo_species = ""
	catch_combo_count = 0
	active_mass_outbreak.clear()
	active_repel_steps = 0
	active_repel_item = ""
	active_lure_steps = 0
	active_lure_item = ""
	last_alpha_loot_awarded = ""
	is_riding_bicycle = false
	last_pokerus_nurse_alert_fired = false
	party.clear()
	storage_box.clear()
	pc_box_names.clear()
	pc_box_wallpapers.clear()
	pc_active_box = 0
	ensure_pc_box_layout()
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
	_blackout_in_progress = false
	_is_whiting_out = false
	if is_instance_valid(_active_blackout_overlay):
		_active_blackout_overlay.queue_free()
		_active_blackout_overlay = null
	is_prime_sovereign = false
	hall_of_epochs_records.clear()
	_reset_preserve_session_fields()
	preserve_active_era = "Triassic"
	preserve_active_weather = "clear"
	current_weather = "clear"
	active_battle_overworld_weather = "clear"
	if WeatherManager != null:
		WeatherManager.sync_from_game_state(false)
	grotto_states.clear()
	grotto_step_counter = 0
	active_grotto_id = ""
	unlocked_field_gear = PackedStringArray()
	claimed_research_rewards = PackedStringArray()
	fossils_revived_count = 0
	fossil_walls_excavated = 0
	best_preserve_catch_run = 0
	tower_total_wins = 0
	pending_rental_exchange.clear()
	factory_best_streak = 0
	warden_cups_won = 0
	cup_brackets.clear()
	resin_trees_harvested_day.clear()
	safari_preserve_state = { "active": false, "orbs_left": 0, "steps_left": 0, "biome_id": "triassic_fernlands", "caught_species": [], "encounters_seen": 0 }
	secret_base_data.clear()
	active_stew_buff.clear()
	reset_campfire_cooldowns()
	difficulty_mode = "STANDARD"
	soft_level_caps_enabled = false
	minimal_grinding_enabled = TrainerSettings.minimal_grinding_enabled if TrainerSettings != null else false
	trainer_wardrobe.clear()
	unlocked_mounts.clear()
	active_mount_id = ""
	infinite_resonance_splicers = false
	save_day_counter = 1
	wild_alpha_zone_cooldown_until.clear()
	static_alpha_cleared_day.clear()
	last_alpha_loot_summary.clear()
	main_story_act = 1
	relic_shards = 0
	collected_tms.clear()
	collected_relics.clear()
	roaming_legendaries.clear()
	roaming_fulguiraptor_zone = "route_7"
	roaming_fulguiraptor_caught = false
	roaming_fulguiraptor_hp_ratio = 1.0
	_roaming_fulguiraptor_recent_routes.clear()
	seen_roamer_cutscenes.clear()
	chrono_rift_caught.clear()
	caught_static_apexes.clear()
	defeated_corrupted_rift_bosses.clear()
	syndicate_story_step = 0
	rift_capacitor_shattered = false
	ginkgo_postgame_radio_seen = false
	side_story_progress = {
		"fractured_sky": 0,
		"echoes_of_the_accord": 0,
	}
	side_story_meta = {
		"ultra_rift_breaches_sealed": 0,
		"calibrated_rift_tiers": [],
		"orin_at_ossuary": false,
		"free_select_ultra_rift": false,
		"accord_lore_tablet_unlocked": false,
		"mounted_side_story_plaques": [],
	}
	side_story_plaque_records.clear()
	active_quests.clear()
	completed_quests.clear()
	poi_state_flags.clear()
	completed_battles_count = 0
	missions = {
		"active": [],
		"ready_to_turn_in": [],
		"completed_ids": [],
		"total_completed_count": 0,
		"claimed_milestones": [],
		"progress": {},
	}
	tea_held_item_buff_timer = 0.0
	registered_key_item = ""
	is_pause_menu_open = false
	tea_berry_growth_charges = 0
	medbay_2f_challengers.clear()
	medbay_2f_challengers_refreshed_at = -1
	berry_tree_states.clear()
	berry_plots.clear()
	honey_trees.clear()
	last_berry_ambush_summary.clear()
	last_honey_tree_summary.clear()
	stall_rare_pick_berry_id = "amber_sitrus_berry"
	stall_rare_pick_battles_at = 0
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
	ptero_taxi_unlocked = false
	current_zone_id = "basalt_haven"
	fast_travel_locked = false
	pending_warp_spawn_id = ""
	return_overworld_state.clear()
	clear_last_building_exit()
	pending_battle_context.clear()
	_clear_new_game_explicit_flags()
	_heal_exit = {}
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


func _generate_creature_uid(species_id: String = "") -> String:
	_next_creature_uid += 1
	return "%s_%d_%d" % [species_id.strip_edges().to_lower(), Time.get_ticks_usec(), _next_creature_uid]


func _has_creature_uid(uid: String) -> bool:
	var clean_uid := uid.strip_edges()
	if clean_uid.is_empty():
		return false
	for m in party:
		if str((m as Dictionary).get("uid", "")) == clean_uid:
			return true
	for b in storage_box:
		if str((b as Dictionary).get("uid", "")) == clean_uid:
			return true
	return false


func _normalize_creature_dict(entry: Dictionary) -> Dictionary:
	var mon: Dictionary = entry.duplicate(true)
	var sp_id := str(mon.get("species_id", "kindlony")).strip_edges().to_lower()
	var existing_uid := str(mon.get("uid", "")).strip_edges()
	if existing_uid.is_empty():
		mon["uid"] = _generate_creature_uid(sp_id)
	else:
		mon["uid"] = existing_uid
	var norm_form_id := str(mon.get("current_form_id", "")).strip_edges().to_lower()
	if DeoxysFormDB.is_deoxys_species_id(sp_id) or DeoxysFormDB.FORM_ORDER.has(norm_form_id):
		norm_form_id = DeoxysFormDB.normalize_form_id(norm_form_id if not norm_form_id.is_empty() else sp_id)
		sp_id = DeoxysFormDB.BASE_SPECIES_ID
		mon["current_form_id"] = norm_form_id
		mon["base_stats"] = DeoxysFormDB.get_form_base_stats(norm_form_id)
	elif not norm_form_id.is_empty() and LegendaryFormManager.has_form(norm_form_id):
		var lfd := LegendaryFormManager.get_form_data(norm_form_id)
		if not str(lfd.get("base_species_id", "")).is_empty():
			sp_id = str(lfd["base_species_id"]).strip_edges().to_lower()
		mon["current_form_id"] = norm_form_id
		if lfd.get("base_stats") is Dictionary and not (lfd["base_stats"] as Dictionary).is_empty():
			mon["base_stats"] = (lfd["base_stats"] as Dictionary).duplicate(true)
	else:
		mon["current_form_id"] = norm_form_id
	mon["species_id"] = sp_id
	var sp: Dictionary = get_species_data(norm_form_id if (not norm_form_id.is_empty() and (DeoxysFormDB.FORM_ORDER.has(norm_form_id) or LegendaryFormManager.has_form(norm_form_id))) else sp_id)
	var norm_nick := str(mon.get("nickname", "")).strip_edges().left(MAX_NICKNAME_LENGTH).strip_edges()
	if not norm_nick.is_empty():
		mon["nickname"] = norm_nick
		mon["display_name"] = norm_nick
		mon["is_nicknamed"] = true
	else:
		mon.erase("nickname")
		mon["is_nicknamed"] = bool(mon.get("is_nicknamed", false))
	if (not mon.get("is_nicknamed", false) and not mon.get("is_fused", false)
			and OLD_JURASSIC_NAMES.has(sp_id) and mon.get("display_name") == OLD_JURASSIC_NAMES[sp_id]):
		mon["display_name"] = str(sp.get("display_name", sp_id.capitalize()))
	if str(mon.get("display_name", "")).is_empty():
		mon["display_name"] = str(sp.get("display_name", sp_id.capitalize()))
	mon["level"] = clampi(int(mon.get("level", 1)), 1, MAX_LEVEL)
	mon["exp"] = maxi(0, int(mon.get("exp", 0)))
	mon["friendship"] = clampi(int(mon.get("friendship", 70)), 0, 255)
	mon["caught_ball_id"] = PokeBallDatabase.normalize_ball_id(str(mon.get("caught_ball_id", mon.get("caught_ball", "poke_ball"))))
	var g_str := str(mon.get("gender", "")).strip_edges().to_upper()
	if g_str not in ["M", "F", "N"]:
		g_str = "M" if (sp_id.hash() % 2 == 0) else "F"
	mon["gender"] = g_str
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
	var clean_learned: Array[String] = []
	for lm_src in [mon.get("learned_moves", []), mon.get("learned_move_history", []), clean_moves]:
		if lm_src is Array:
			for lm in (lm_src as Array):
				var lm_s := str(lm).strip_edges().to_lower()
				if not lm_s.is_empty() and not clean_learned.has(lm_s):
					clean_learned.append(lm_s)
	mon["learned_moves"] = clean_learned
	mon["learned_move_history"] = clean_learned.duplicate()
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
	var raw_st: String = str(mon.get("status", "")).strip_edges().to_lower()
	mon["status"] = "" if (raw_st.is_empty() or raw_st == "0" or raw_st == "none") else raw_st
	mon["ability"] = str(mon.get("ability", ""))
	mon["is_shiny"] = bool(mon.get("is_shiny", mon.get("shiny", false)))
	var pkrs_st := clampi(int(mon.get("pokerus_state", PokerusState.NONE)), PokerusState.NONE, PokerusState.CURED)
	var pkrs_days := clampi(int(mon.get("pokerus_days_remaining", 0)), 0, 4)
	if pkrs_st == PokerusState.ACTIVE and pkrs_days <= 0:
		pkrs_days = 1
	elif pkrs_st != PokerusState.ACTIVE:
		pkrs_days = 0
	mon["pokerus_state"] = pkrs_st
	mon["pokerus_days_remaining"] = pkrs_days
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
		mon["is_self_fusion"] = (not h_sp.is_empty() and h_sp == b_sp and not bool(mon.get("is_triple_fused", false)))
		mon["fusion_sprite_variant"] = FusionSpriteBuilder.normalize_variant(str(mon.get("fusion_sprite_variant", FusionSpriteBuilder.VARIANT_BADASS)))
		var norm_load_alt := maxi(0, int(mon.get("sprite_alt_index", mon.get("fusion_sprite_index", 0))))
		mon["fusion_sprite_index"] = norm_load_alt
		mon["sprite_alt_index"] = norm_load_alt
	elif mon.has("sprite_alt_index"):
		mon["sprite_alt_index"] = maxi(0, int(mon.get("sprite_alt_index", 0)))
	if mon.get("fused_partners_data") is Array and not (mon["fused_partners_data"] as Array).is_empty():
		var norm_partners: Array[Dictionary] = []
		for raw_np in (mon["fused_partners_data"] as Array):
			if raw_np is Dictionary and not (raw_np as Dictionary).is_empty() and norm_partners.size() < 2:
				norm_partners.append(_normalize_creature_dict((raw_np as Dictionary).duplicate(true)))
		mon["fused_partners_data"] = norm_partners
	if mon.get("original_host_snapshot") is Dictionary and not (mon["original_host_snapshot"] as Dictionary).is_empty():
		mon["original_host_snapshot"] = _normalize_creature_dict((mon["original_host_snapshot"] as Dictionary).duplicate(true))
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
	if mon.has("pc_box"):
		mon["pc_box"] = int(mon.get("pc_box", -1))
	if mon.has("pc_slot"):
		mon["pc_slot"] = int(mon.get("pc_slot", -1))
	if mon.has("pc_markings"):
		mon["pc_markings"] = int(mon.get("pc_markings", 0)) & 63
	return mon


# ==============================================================================
# A. Full Party Heal
# ==============================================================================

func apply_post_battle_natural_cure() -> int:
	## Canon Gen 3-9 Natural Cure: cures non-volatile status on every living non-Egg party member
	## with Natural Cure upon exiting battle.
	var cured: int = 0
	for i in range(party.size()):
		var member: Dictionary = party[i]
		if bool(member.get("is_egg", false)) or int(member.get("hp", 0)) <= 0:
			continue
		if str(member.get("ability", "")).strip_edges().to_lower() != "natural_cure":
			continue
		var cur_st: String = str(member.get("status", "")).strip_edges().to_lower()
		if not cur_st.is_empty() and cur_st != "none" and cur_st != "0":
			member["status"] = ""
			cured += 1
	if cured > 0:
		party_changed.emit()
	return cured


func heal_full_party(auto_save: bool = true, recovery_save: bool = true) -> void:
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
	if recovery_save:
		save_autosave("party_healed")


# ==============================================================================
# B. White-Out, Respawn Tracking & Wallet Penalty
# ==============================================================================

func set_last_healing_hub(scene_path: String, respawn_pos: Vector2, hub_name: String = "", auto_save: bool = true) -> void:
	# Med-Bays share an interior scene. Keep the exact nurse's door separately
	# so that entering a gym later cannot move the return point.
	_heal_exit = {}
	if scene_path.ends_with("/med_bay_interior.tscn") and has_last_building_exit():
		_heal_exit = _serialize_building_exit()
		_heal_exit["zone_id"] = current_zone_id
	last_heal_scene_path = scene_path
	last_heal_position = respawn_pos
	if not hub_name.strip_edges().is_empty():
		last_heal_hub_name = hub_name.strip_edges()
	if auto_save:
		save_game()


func _bookmark_recovery(target_scene: String) -> void:
	last_saved_scene_path = target_scene
	last_saved_position = last_heal_position
	player_facing = Vector2.DOWN
	if target_scene == last_heal_scene_path and not _heal_exit.is_empty():
		_deserialize_building_exit(_heal_exit)
		current_zone_id = str(_heal_exit.get("zone_id", current_zone_id))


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
	defer_post_battle_popups = false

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
	_bookmark_recovery(target_scene)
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

var battle_knocked_off_party_keys: Dictionary = {}

func clear_battle_knocked_off_items() -> void:
	battle_knocked_off_party_keys.clear()


func _party_knock_off_key(party_idx: int) -> String:
	if party_idx < 0 or party_idx >= party.size():
		return ""
	var mon: Dictionary = party[party_idx]
	var uid := str(mon.get("uid", "")).strip_edges()
	return uid if not uid.is_empty() else ("slot_%d_%s" % [party_idx, str(mon.get("species_id", ""))])


func mark_party_item_knocked_off(party_idx: int) -> void:
	var k := _party_knock_off_key(party_idx)
	if not k.is_empty():
		battle_knocked_off_party_keys[k] = true


func is_party_item_knocked_off(party_idx: int) -> bool:
	var k := _party_knock_off_key(party_idx)
	return (not k.is_empty()) and bool(battle_knocked_off_party_keys.get(k, false))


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

	var min_grind: bool = DifficultyManager.is_minimal_grinding_enabled()
	var hp_ev_bonus: float = 0.0 if min_grind else floor(float(evs["hp"]) / 4.0)
	var atk_ev_bonus: float = 0.0 if min_grind else floor(float(evs["atk"]) / 4.0)
	var def_ev_bonus: float = 0.0 if min_grind else floor(float(evs["def"]) / 4.0)
	var spa_ev_bonus: float = 0.0 if min_grind else floor(float(evs["sp_atk"]) / 4.0)
	var spd_ev_bonus: float = 0.0 if min_grind else floor(float(evs["sp_def"]) / 4.0)
	var spe_ev_bonus: float = 0.0 if min_grind else floor(float(evs["spd"]) / 4.0)

	var ivs: Dictionary = (member["ivs"] as Dictionary) if (member.get("ivs") is Dictionary) else {}
	var hp_iv: float = 31.0 if min_grind else clampf(float(ivs.get("hp", 0)), 0.0, 31.0)
	var atk_iv: float = 31.0 if min_grind else clampf(float(ivs.get("atk", 0)), 0.0, 31.0)
	var def_iv: float = 31.0 if min_grind else clampf(float(ivs.get("def", 0)), 0.0, 31.0)
	var spa_iv: float = 31.0 if min_grind else clampf(float(ivs.get("sp_atk", 0)), 0.0, 31.0)
	var spd_iv: float = 31.0 if min_grind else clampf(float(ivs.get("sp_def", 0)), 0.0, 31.0)
	var spe_iv: float = 31.0 if min_grind else clampf(float(ivs.get("spd", 0)), 0.0, 31.0)

	var new_max_hp := maxi(1, int(floor(((2.0 * float(base_stats.get("hp", 60)) + hp_iv + hp_ev_bonus) * lv) / 100.0)) + lv + 10)
	var new_atk := maxi(1, int(floor((floor(((2.0 * float(base_stats.get("atk", 60)) + atk_iv + atk_ev_bonus) * lv) / 100.0) + 5.0) * get_nature_modifier(stat_nature_id, "atk"))))
	var new_def := maxi(1, int(floor((floor(((2.0 * float(base_stats.get("def", 60)) + def_iv + def_ev_bonus) * lv) / 100.0) + 5.0) * get_nature_modifier(stat_nature_id, "def"))))
	var new_sp_atk := maxi(1, int(floor((floor(((2.0 * float(base_stats.get("sp_atk", base_stats.get("spa", 60))) + spa_iv + spa_ev_bonus) * lv) / 100.0) + 5.0) * get_nature_modifier(stat_nature_id, "sp_atk"))))
	var new_sp_def := maxi(1, int(floor((floor(((2.0 * float(base_stats.get("sp_def", 60)) + spd_iv + spd_ev_bonus) * lv) / 100.0) + 5.0) * get_nature_modifier(stat_nature_id, "sp_def"))))
	var new_spd := maxi(1, int(floor((floor(((2.0 * float(base_stats.get("spd", base_stats.get("spe", 60))) + spe_iv + spe_ev_bonus) * lv) / 100.0) + 5.0) * get_nature_modifier(stat_nature_id, "spd"))))

	# Apply Anomaly Variant stat shifts (PRIMAL_RIFT offense/speed, ARMORED defense/sp.def, etc.)
	var eff_anom_var := AnomalyVariantDB.resolve_effective_variant(member)
	if not eff_anom_var.is_empty():
		var mults := AnomalyVariantDB.get_stat_multipliers(eff_anom_var)
		new_atk = maxi(1, int(round(float(new_atk) * float(mults.get("atk", 1.0)))))
		new_def = maxi(1, int(round(float(new_def) * float(mults.get("def", 1.0)))))
		new_sp_atk = maxi(1, int(round(float(new_sp_atk) * float(mults.get("sp_atk", 1.0)))))
		new_sp_def = maxi(1, int(round(float(new_sp_def) * float(mults.get("sp_def", 1.0)))))
		new_spd = maxi(1, int(round(float(new_spd) * float(mults.get("spd", 1.0)))))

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


func recalculate_all_owned_stats() -> void:
	for i in range(party.size()):
		var m: Variant = party[i]
		if m is Dictionary:
			_recalculate_member_stats(m as Dictionary)
	for j in range(amber_box.size()):
		var b: Variant = amber_box[j]
		if b is Dictionary:
			_recalculate_member_stats(b as Dictionary)
	party_changed.emit()


func award_party_evs(party_index: int, ev_yield: Dictionary, auto_save: bool = true) -> Dictionary:
	if DifficultyManager.is_minimal_grinding_enabled():
		return {}
	if party_index < 0 or party_index >= party.size():
		return {}

	var member: Dictionary = party[party_index]
	var evs := _ensure_member_evs(member)
	var remaining_total := maxi(0, MAX_TOTAL_EV - get_total_evs(member))
	if remaining_total <= 0:
		return {}

	var held_item := str(member.get("held_item", "")).strip_edges().to_lower()
	var ev_mult := 2 if held_item == "macho_brace" else 1
	if has_pokerus_ev_boost(member):
		ev_mult *= 2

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
	if DifficultyManager.is_minimal_grinding_enabled():
		return false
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
	if DifficultyManager.is_minimal_grinding_enabled():
		return { "ok": false, "gained": 0, "stat": "", "reason": "minimal_grinding_active" }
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


func award_party_exp(party_index: int, base_exp: int, auto_save: bool = true, ignore_lucky_egg: bool = false) -> Dictionary:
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
	var boosted: bool = (not ignore_lucky_egg) and has_lucky_egg(party_index)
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

	# Soft Level Cap enforcement (toggleable anytime in Options/NewGame):
	# Dynamically caps XP to 1 XP once creature reaches next Warden's ace level!
	if soft_level_caps_enabled and cur_level >= DifficultyManager.get_active_soft_level_cap() and total_exp > 0:
		var soft_cap := DifficultyManager.get_active_soft_level_cap()
		var max_soft_exp := maxi(0, get_exp_for_next_level(cur_level) - 1)
		member["exp"] = mini(max_soft_exp, maxi(0, int(member.get("exp", 0))) + 1)
		member["level_cap_reached"] = true
		party_level_cap_reached.emit(party_index, soft_cap)
		if auto_save:
			save_game()
		return {
			"base": clean_base,
			"total": 1,
			"boosted": boosted,
			"levels_gained": 0,
			"new_level": cur_level,
			"level_cap_reached": true,
			"soft_capped": true,
			"level_cap": soft_cap,
			"notice": "SOFT CAP LV.%d (1 XP)" % soft_cap,
		}

	# Level-cap enforcement: clamp EXP at 1 point shy of the next level until next Warden Trial is cleared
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

	var old_level: int = cur_level
	var old_exp: int = maxi(0, int(member.get("exp", 0)))
	var old_threshold: int = maxi(1, get_exp_for_next_level(old_level))
	var cur_exp: int = old_exp + total_exp
	var levels_gained: int = 0
	var learned_notices: Array[Dictionary] = []
	var total_stat_gains: Dictionary = { "max_hp": 0, "atk": 0, "def": 0, "sp_atk": 0, "sp_def": 0, "spd": 0 }

	while cur_level < effective_cap:
		var threshold: int = get_exp_for_next_level(cur_level)
		if cur_exp < threshold:
			break
		cur_exp -= threshold
		cur_level += 1
		levels_gained += 1
		member["level"] = cur_level

		var stat_gains: Dictionary = _recalculate_member_stats(member)
		for sg_k in total_stat_gains.keys():
			total_stat_gains[sg_k] = int(total_stat_gains[sg_k]) + int(stat_gains.get(sg_k, 0))
		party_leveled_up.emit(party_index, cur_level, stat_gains)

		var signature := TrioSkills.for_member(member)
		if not signature.is_empty() and cur_level == signature.level:
			var notice := _apply_level_up_move_unlock(party_index, signature.move, false, false)
			if notice.get("ok", false):
				learned_notices.append(notice)
		var move_sources := _move_source_species(member)
		var will_evolve_now: bool = can_member_evolve_at_level(member, cur_level) and not has_everstone(party_index)
		for src_sp in move_sources:
			var new_moves := get_moves_learned_at_level(src_sp, cur_level)
			for move_id in new_moves:
				var learn_res := _apply_level_up_move_unlock(party_index, move_id, false, will_evolve_now)
				if bool(learn_res.get("ok", false)):
					learned_notices.append(learn_res)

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
		"party_index": party_index,
		"base": clean_base,
		"total": total_exp,
		"boosted": boosted,
		"old_level": old_level,
		"old_exp": old_exp,
		"old_threshold": old_threshold,
		"new_exp": int(member.get("exp", 0)),
		"new_threshold": maxi(1, get_exp_for_next_level(cur_level)),
		"levels_gained": levels_gained,
		"new_level": cur_level,
		"stat_gains": total_stat_gains,
		"level_cap_reached": cap_hit,
		"level_cap": effective_cap,
		"learned_moves": learned_notices,
		"notice": "LEVEL CAP REACHED" if cap_hit else "",
	}


# ==============================================================================
# E. Level-Up Move Learning & Replacement Popup
# ==============================================================================

func _move_source_species(member: Dictionary) -> Array[String]:
	# Level-up, relearning and party move management must use the same parents.
	var sources: Array[String] = []
	var ids: Array = []
	if member.get("is_triple_fused", false) and member.get("triple_species_ids") is Array:
		ids = member["triple_species_ids"]
	elif member.get("is_fused", false):
		ids = [member.get("head_species_id", member.get("head_id", "")),
				member.get("body_species_id", member.get("body_id", ""))]
	else:
		ids = [member.get("species_id", "")]
	for raw_id in ids:
		var id := str(raw_id).strip_edges().to_lower()
		if not id.is_empty() and not sources.has(id):
			sources.append(id)
	return sources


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


func _pick_fallback_attack_for_species(species_id: String, level: int) -> String:
	var sp_data: Dictionary = get_species_data(species_id)
	var sp_types: Array = sp_data.get("types", ["Normal"]) as Array
	var ptype := str(sp_types[0]).strip_edges().to_lower() if not sp_types.is_empty() else "normal"
	if level >= 25:
		match ptype:
			"fire": return "flamethrower"
			"water": return "surf"
			"grass": return "energy_ball"
			"electric": return "thunderbolt"
			"ice": return "ice_beam"
			"fighting": return "drain_punch"
			"poison": return "sludge_bomb"
			"ground": return "earth_power"
			"flying": return "air_slash"
			"psychic": return "psychic"
			"bug": return "x_scissor"
			"rock": return "rock_slide"
			"ghost": return "shadow_ball"
			"dragon": return "dragon_pulse"
			"dark": return "dark_pulse"
			"steel": return "iron_head"
			"fairy": return "dazzling_gleam"
			_: return "body_slam"
	match ptype:
		"fire": return "ember"
		"water": return "water_gun"
		"grass": return "vine_whip"
		"electric": return "thunder_shock"
		"ice": return "ice_shard"
		"fighting": return "mach_punch"
		"poison": return "venoshock" if level >= 12 else "tackle"
		"ground": return "mud_shot" if level >= 10 else "tackle"
		"flying": return "aerial_ace" if level >= 10 else "quick_attack"
		"psychic": return "psybeam" if level >= 12 else "tackle"
		"bug": return "bug_bite" if level >= 10 else "tackle"
		"rock": return "rock_throw"
		"ghost": return "shadow_sneak"
		"dragon": return "dragon_claw" if level >= 18 else "scratch"
		"dark": return "bite" if level >= 10 else "scratch"
		"steel": return "bullet_punch"
		"fairy": return "disarming_voice"
		_: return "tackle"


func _is_damaging_move_id(move_id: String) -> bool:
	var mv := MoveDatabase.get_move(move_id)
	return mv != null and mv.category != MoveVFXData.Category.STATUS and mv.power > 0


func _get_default_move_power_cap_for_level(level: int) -> int:
	## Authentic Pokémon level-scaled Base Power ceiling for default/wild spawn movesets.
	## Prevents Move-Reminder Lv.1 entries (e.g. Hydro Pump 110 BP, Double-Edge 120 BP,
	## Stone Edge 100 BP) from appearing on low-level wild creatures and one-shotting early teams.
	if level <= 9:
		return 50
	if level <= 16:
		return 65
	if level <= 24:
		return 80
	if level <= 33:
		return 95
	if level <= 41:
		return 105
	if level <= 49:
		return 120
	return 999


func move_power_for_progression(move_id: String) -> int:
	var mv := MoveDatabase.get_move(move_id)
	if mv == null or mv.category == MoveVFXData.Category.STATUS:
		return 0
	if mv.is_multi_hit:
		var hits := float(mv.hit_count) if mv.hit_count > 1 else 2.5
		return roundi(float(mv.power) * hits)
	return mv.power


func move_training_level(move_id: String) -> int:
	var power := move_power_for_progression(move_id)
	for threshold in [1, 10, 17, 25, 34, 42]:
		if power <= _get_default_move_power_cap_for_level(threshold):
			return threshold
	return 50


func _is_move_within_level_power_cap(move_id: String, bp_cap: int) -> bool:
	return move_power_for_progression(move_id) <= bp_cap


# Respect authored coverage and support moves. Substitute age-appropriate
# attacks only when an opponent's scripted loadout would break the curve.
func tier_opponent_moves(mon: Dictionary) -> void:
	if not mon.get("moves") is Array or mon.moves.is_empty():
		return
	var lv := int(mon.get("level", 1))
	var sid := str(mon.get("species_id", ""))
	if lv >= 50 or sid.is_empty() or not has_species(sid):
		return
	var legal: Array[String] = []
	for raw in mon.moves:
		if not raw is String:
			return
		var mid := str(raw)
		if MoveDatabase.has_move(mid) and move_training_level(mid) <= lv and not legal.has(mid):
			legal.append(mid)
	if legal.size() == mon.moves.size() and legal.any(_is_damaging_move_id):
		return
	var options := get_default_moves_for_level(sid, lv)
	for move in options:
		if not legal.has(move) and _is_damaging_move_id(move):
			if legal.size() == 4:
				legal.pop_front()
			legal.append(move)
			if legal.size() >= 4:
				break
	for move in options:
		if legal.size() < 4 and not legal.has(move):
			legal.append(move)
	mon["moves"] = legal


func get_default_moves_for_level(species_id: String, level: int, max_moves: int = 4) -> Array[String]:
	var key := species_id.strip_edges().to_lower()
	max_moves = clampi(max_moves, 1, 4)
	var bp_cap := _get_default_move_power_cap_for_level(level)
	var eligible: Array[String] = []
	var learnset: Array = get_species_learnset(key)
	for entry in learnset:
		if int(entry["level"]) <= level:
			var move_id := str(entry["move_id"])
			if MoveDatabase.has_move(move_id) and not eligible.has(move_id) and _is_move_within_level_power_cap(move_id, bp_cap):
				eligible.append(move_id)

	if eligible.is_empty():
		var fb_empty := _pick_fallback_attack_for_species(key, level)
		var empty_res: Array[String] = [fb_empty]
		if max_moves >= 2:
			empty_res.append("growl" if fb_empty != "growl" else "tackle")
		return empty_res

	# Start with the most recently learned moves
	var selected: Array[String] = eligible.slice(eligible.size() - max_moves, eligible.size()) if eligible.size() > max_moves else eligible.duplicate()

	# Guarantee battle-ready movesets: retain >= 1 damaging move at low levels (and >= 2 at Lv. 15+ when learnset has them)
	# so wild & trainer Pokémon never spawn with all-Status movesets (e.g. Pidgeot, Cloyster, Charmander Lv.5, Marowak).
	var desired_attacks := mini(max_moves, 2 if level >= 15 else 1)
	var cur_attacks := 0
	for mid in selected:
		if _is_damaging_move_id(mid):
			cur_attacks += 1

	if cur_attacks < desired_attacks:
		# Pull highest-level damaging move(s) from earlier in the eligible learnset first
		for idx in range(eligible.size() - 1, -1, -1):
			if cur_attacks >= desired_attacks:
				break
			var cand := eligible[idx]
			if selected.has(cand) or not _is_damaging_move_id(cand):
				continue
			if selected.size() < max_moves:
				selected.append(cand)
				cur_attacks += 1
			else:
				var replaced := false
				for s_idx in range(selected.size()):
					if not _is_damaging_move_id(selected[s_idx]):
						selected[s_idx] = cand
						cur_attacks += 1
						replaced = true
						break
				if not replaced:
					break

	# Preserve the latest four when possible. If all STAB attacks fell out
	# of the set, trade the weakest coverage attack for the strongest legal
	# same-type attack, keeping support moves and hand-picked teams intact.
	if cur_attacks > 0 and eligible.size() > selected.size():
		_retain_type_attack(key, eligible, selected)

	# Final safety net: if learnset up to this level had ZERO damaging moves, add a level/type-matched attack
	if cur_attacks == 0:
		var fb := _pick_fallback_attack_for_species(key, level)
		if not selected.has(fb):
			if selected.size() < max_moves:
				selected.push_front(fb)
			else:
				selected[0] = fb

	# Ensure level-capped low-level wild creatures still have at least 2 valid moves (BootValidator invariant)
	var min_required := mini(max_moves, 2)
	if selected.size() < min_required:
		var pad_candidates: Array[String] = [_pick_fallback_attack_for_species(key, level), "quick_attack", "growl", "tackle"]
		for pad_mv in pad_candidates:
			if selected.size() >= min_required:
				break
			if not pad_mv.is_empty() and not selected.has(pad_mv) and MoveDatabase.get_move(pad_mv) != null:
				selected.append(pad_mv)

	return selected


func _retain_type_attack(key: String, eligible: Array[String], selected: Array[String]) -> void:
	var types: Array = get_species_data(key).get("types", [])
	var replace := -1
	var weakest := 10000
	for i in selected.size():
		var mv := MoveDatabase.get_move(selected[i])
		if mv.category == MoveVFXData.Category.STATUS or mv.power <= 0:
			continue
		if types.has(mv.element_type):
			return
		if mv.power < weakest:
			weakest = mv.power
			replace = i
	if replace < 0:
		return
	var best := 0
	for mid in eligible:
		var mv := MoveDatabase.get_move(mid)
		if mv.category != MoveVFXData.Category.STATUS and mv.power > 0 and mv.power >= best and types.has(mv.element_type):
			selected[replace] = mid
			best = mv.power


func get_relearnable_moves(party_index: int) -> Array[String]:
	var result: Array[String] = []
	if party_index < 0 or party_index >= party.size():
		return result

	var member: Dictionary = party[party_index]
	if bool(member.get("is_egg", false)):
		return result
	var level := int(member.get("level", 1))
	var known_moves: Array = member.get("moves", [])

	var kit := TrioSkills.for_member(member)
	if not kit.is_empty() and level >= kit.level and not known_moves.has(kit.move):
		result.append(kit.move)
	for sk in _move_source_species(member):
		var learnset: Array = get_species_learnset(sk)
		for entry in learnset:
			if int(entry["level"]) <= level:
				var move_id := str(entry["move_id"]).strip_edges().to_lower()
				if not move_id.is_empty() and MoveDatabase.has_move(move_id) and not known_moves.has(move_id) and not result.has(move_id):
					result.append(move_id)

	for hist_key in ["learned_move_history", "learned_moves"]:
		var hist_var: Variant = member.get(hist_key, [])
		if hist_var is Array:
			for hm in (hist_var as Array):
				var h_mid := str(hm).strip_edges().to_lower()
				if not h_mid.is_empty() and MoveDatabase.has_move(h_mid) and move_training_level(h_mid) <= level and not known_moves.has(h_mid) and not result.has(h_mid):
					result.append(h_mid)

	return result


func get_species_default_display_name(member: Dictionary) -> String:
	if bool(member.get("is_triple_fused", false)):
		var tids: Array = member.get("triple_species_ids", []) as Array
		if tids.size() == 3:
			return "%s/%s/%s" % [str(tids[0]).left(4).capitalize(), str(tids[1]).left(4).capitalize(), str(tids[2]).left(4).capitalize()]
	if bool(member.get("is_fused", false)):
		var h_id := str(member.get("head_species_id", member.get("head_id", ""))).strip_edges().to_lower()
		var b_id := str(member.get("body_species_id", member.get("body_id", ""))).strip_edges().to_lower()
		if not h_id.is_empty() and not b_id.is_empty():
			var h_name := str((get_species_data(h_id) as Dictionary).get("display_name", h_id.capitalize()))
			var b_name := str((get_species_data(b_id) as Dictionary).get("display_name", b_id.capitalize()))
			var h_cut := maxi(2, int(ceil(float(h_name.length()) * 0.5)))
			var b_cut := maxi(2, int(floor(float(b_name.length()) * 0.5)))
			return (h_name.left(h_cut) + b_name.right(b_name.length() - b_cut)).capitalize()
	var sp_key := str(member.get("species_id", "kindlony")).strip_edges().to_lower()
	var meta: Dictionary = get_species_data(sp_key) as Dictionary
	var def_name := str(meta.get("display_name", meta.get("name", sp_key.capitalize()))).strip_edges()
	return def_name if not def_name.is_empty() else sp_key.capitalize()


func rename_creature(index: int, new_nickname: String, from_box: bool = false, auto_save: bool = false) -> Dictionary:
	## Inline creature nickname update (max 14 chars; blank resets cleanly to species default name).
	var target_list: Array = storage_box if from_box else party
	if index < 0 or index >= target_list.size():
		return { "ok": false, "reason": "invalid_index" }
	var member: Dictionary = target_list[index]
	if bool(member.get("is_egg", false)):
		return { "ok": false, "reason": "is_egg" }

	var cleaned: String = new_nickname.strip_edges().left(MAX_NICKNAME_LENGTH).strip_edges()
	var is_default := cleaned.is_empty()
	if is_default:
		member.erase("nickname")
		member["is_nicknamed"] = false
		member["display_name"] = get_species_default_display_name(member)
	else:
		member["nickname"] = cleaned
		member["is_nicknamed"] = true
		member["display_name"] = cleaned
	target_list[index] = member

	if from_box:
		storage_box_changed.emit()
	else:
		party_changed.emit()
	if auto_save:
		save_game()
	return { "ok": true, "display_name": str(member["display_name"]), "is_default": is_default }


func get_creature_manageable_move_pool(member: Dictionary) -> Array[Dictionary]:
	## Returns all Learned & Relearnable moves available for on-the-fly swapping outside battle:
	##  - All level-up learnset moves up to the creature's current level (all parents if fused)
	##  - Previously learned moves retained in learned_move_history
	##  - Unlocked TMs currently held in GameState.bag
	var pool: Array[Dictionary] = []
	var seen: Dictionary = {}
	if member.is_empty() or bool(member.get("is_egg", false)):
		return pool

	var lv: int = maxi(1, int(member.get("level", 1)))
	var active_moves: Array = member.get("moves", []) as Array
	var add_entry := func(mid_raw: String, source_tag: String) -> void:
		var mid := mid_raw.strip_edges().to_lower()
		if mid.is_empty() or seen.has(mid) or not MoveDatabase.has_move(mid):
			return
		if not active_moves.has(mid) and move_training_level(mid) > lv:
			return
		seen[mid] = true
		pool.append({
			"move_id": mid,
			"source": source_tag,
			"is_active": active_moves.has(mid),
		})

	var kit := TrioSkills.for_member(member)
	if not kit.is_empty() and lv >= kit.level:
		add_entry.call(kit.move, "TRI-CORE")
	# 1. Level-up learnset(s) up to current level
	for sp_k in _move_source_species(member):
		for entry in get_species_learnset(sp_k):
			if int((entry as Dictionary).get("level", 1)) <= lv:
				add_entry.call(str((entry as Dictionary).get("move_id", "")), "LV %d" % int((entry as Dictionary).get("level", 1)))

	# 2. Previously learned moves (retained in learned_moves & learned_move_history so swapping never deletes moves)
	for pool_key in ["learned_moves", "learned_move_history"]:
		var hist: Variant = member.get(pool_key, [])
		if hist is Array:
			for hm in (hist as Array):
				add_entry.call(str(hm), "LEARNED")

	# 3. Currently equipped moves (guaranteed present in pool)
	for am in active_moves:
		add_entry.call(str(am), "EQUIPPED")

	# 4. Unlocked TMs owned in Bag
	for tm_key in TM_CATALOG.keys():
		if int(bag.get(str(tm_key), 0)) > 0 and can_member_learn_tm(member, str(tm_key)):
			var tm_meta: Dictionary = TM_CATALOG[tm_key] as Dictionary
			add_entry.call(str(tm_meta.get("move_id", "")), str(tm_meta.get("code", "TM")))

	return pool


func swap_creature_active_move(
	index: int,
	slot_index: int,
	new_move_id: String,
	from_box: bool = false,
	auto_save: bool = false
) -> Dictionary:
	## Freely swaps a move from the creature's learned/relearnable/TM pool into an active slot outside battle.
	var target_list: Array = storage_box if from_box else party
	if index < 0 or index >= target_list.size():
		return { "ok": false, "reason": "invalid_index" }
	var member: Dictionary = target_list[index]
	if bool(member.get("is_egg", false)):
		return { "ok": false, "reason": "is_egg" }

	var clean_id := new_move_id.strip_edges().to_lower()
	if clean_id.is_empty() or not MoveDatabase.has_move(clean_id):
		return { "ok": false, "reason": "invalid_move" }

	var allowed_pool := get_creature_manageable_move_pool(member)
	var in_pool := false
	for p_entry in allowed_pool:
		if str(p_entry.get("move_id", "")) == clean_id:
			in_pool = true
			break
	if not in_pool:
		return { "ok": false, "reason": "not_in_pool" }

	var moves: Array = (member.get("moves", []) as Array).duplicate()
	var hist: Array = (member.get("learned_moves", member.get("learned_move_history", [])) as Array).duplicate()
	for existing_m in moves:
		var em_s := str(existing_m).strip_edges().to_lower()
		if not em_s.is_empty() and not hist.has(em_s):
			hist.append(em_s)
	if not hist.has(clean_id):
		hist.append(clean_id)
	member["learned_moves"] = hist.duplicate()
	member["learned_move_history"] = hist.duplicate()

	var existing_idx := moves.find(clean_id)
	var replaced_id := ""
	if existing_idx >= 0 and slot_index >= 0 and slot_index < moves.size():
		# Already equipped in another slot -> reorder / swap slots cleanly
		var tmp := str(moves[slot_index])
		moves[slot_index] = clean_id
		moves[existing_idx] = tmp
		replaced_id = tmp
	elif moves.size() < MAX_MOVES and (slot_index < 0 or slot_index >= moves.size()):
		moves.append(clean_id)
	else:
		var safe_slot := clampi(slot_index, 0, maxi(0, moves.size() - 1))
		if moves.is_empty():
			moves.append(clean_id)
		else:
			replaced_id = str(moves[safe_slot])
			moves[safe_slot] = clean_id

	member["moves"] = moves
	target_list[index] = member
	if from_box:
		storage_box_changed.emit()
	else:
		party_move_learned.emit(index, clean_id, replaced_id)
		party_changed.emit()
	if auto_save:
		save_game()
	return { "ok": true, "move_id": clean_id, "replaced_move_id": replaced_id, "moves": moves }


func get_first_non_egg_party_index(prefer_healthy: bool = true) -> int:
	if prefer_healthy:
		for i in range(party.size()):
			var m: Variant = party[i]
			if m is Dictionary and not bool((m as Dictionary).get("is_egg", false)) and int((m as Dictionary).get("hp", 0)) > 0:
				return i
	for i in range(party.size()):
		var m2: Variant = party[i]
		if m2 is Dictionary and not bool((m2 as Dictionary).get("is_egg", false)):
			return i
	return -1


func get_first_non_egg_party_member(prefer_healthy: bool = true) -> Dictionary:
	var idx := get_first_non_egg_party_index(prefer_healthy)
	if idx >= 0 and idx < party.size() and party[idx] is Dictionary:
		return party[idx] as Dictionary
	return {}


func add_creature_friendship(party_index: int, amount: int, auto_save: bool = false) -> int:
	if party_index < 0 or party_index >= party.size():
		return 0
	var member: Dictionary = party[party_index]
	if bool(member.get("is_egg", false)):
		return int(member.get("friendship", 0))
	var mult: int = PokeBallDatabase.get_friendship_gain_multiplier(member) if amount > 0 else 1
	var cur: int = clampi(int(member.get("friendship", 70)) + amount * mult, 0, 255)
	member["friendship"] = cur
	party[party_index] = member
	party_changed.emit()
	if auto_save:
		save_game()
	return cur


func add_party_friendship(amount: int, auto_save: bool = false) -> void:
	for i in range(party.size()):
		if bool(party[i].get("is_egg", false)):
			continue
		var mult: int = PokeBallDatabase.get_friendship_gain_multiplier(party[i]) if amount > 0 else 1
		party[i]["friendship"] = clampi(int(party[i].get("friendship", 70)) + amount * mult, 0, 255)
	party_changed.emit()
	if auto_save:
		save_game()


func apply_stew_buff(buff_id: String, stew_name: String, duration_sec: float = 900.0, multiplier: float = 1.25, label: String = "", auto_save: bool = false) -> Dictionary:
	var key := buff_id.strip_edges().to_lower()
	var nice_label := label if not label.is_empty() else key.replace("_", " ").to_upper()
	active_stew_buff = {
		"buff_id": key,
		"stew_name": stew_name,
		"label": nice_label,
		"multiplier": multiplier,
		"remaining_sec": maxf(1.0, duration_sec),
		"duration_sec": maxf(1.0, duration_sec),
	}
	if auto_save:
		save_game()
	return active_stew_buff.duplicate(true)


func get_active_stew_buff() -> Dictionary:
	if active_stew_buff.is_empty() or float(active_stew_buff.get("remaining_sec", 0.0)) <= 0.0:
		return {}
	return active_stew_buff.duplicate(true)


func has_active_stew_buff(buff_id: String = "") -> bool:
	if active_stew_buff.is_empty() or float(active_stew_buff.get("remaining_sec", 0.0)) <= 0.0:
		return false
	if buff_id.strip_edges().is_empty():
		return true
	return str(active_stew_buff.get("buff_id", "")).strip_edges().to_lower() == buff_id.strip_edges().to_lower()


func get_stew_buff_multiplier(buff_id: String) -> float:
	if not has_active_stew_buff(buff_id):
		return 1.0
	return float(active_stew_buff.get("multiplier", 1.25))


func clear_stew_buff() -> void:
	active_stew_buff.clear()


func has_portable_amber_pail() -> bool:
	return int(bag.get("portable_amber_pail", 0)) > 0 or bool(get_flag("milestone_portable_amber_pail", false))


func has_relic_finder_charm() -> bool:
	return int(bag.get("relic_finder_charm", 0)) > 0 or bool(get_flag("milestone_relic_finder_charm", false))


func has_prismatic_amber_charm() -> bool:
	return int(bag.get("prismatic_amber_charm", 0)) > 0 or bool(get_flag("milestone_prismatic_amber_charm", false))


func get_wild_held_item_bonus_chance() -> float:
	var bonus: float = 0.0
	if tea_held_item_buff_timer > 0.0:
		bonus += TEA_HELD_ITEM_BONUS
	if has_relic_finder_charm():
		bonus += RELIC_FINDER_CHARM_BONUS
	return bonus


func add_currency(amount: int, auto_save: bool = false) -> int:
	var delta_c: int = maxi(0, amount)
	if delta_c <= 0:
		return wallet
	wallet = clampi(wallet + delta_c, 0, MAX_GOLD)
	wallet_changed.emit(wallet)
	if auto_save:
		save_game()
	return wallet


static func format_gold(amount: int) -> String:
	var s := str(maxi(0, amount))
	var out := ""
	var n := s.length()
	for i in range(n):
		if i > 0 and ((n - i) % 3) == 0:
			out += ","
		out += s[i]
	return out


func spend_currency(amount: int, auto_save: bool = false) -> bool:
	var cost_c: int = maxi(0, amount)
	if cost_c <= 0 or wallet < cost_c:
		return false
	wallet -= cost_c
	wallet_changed.emit(wallet)
	if auto_save:
		save_game()
	return true


var _suppress_item_obtained_banner: bool = false


func _should_show_item_obtained_banner() -> bool:
	if _suppress_item_obtained_banner or DisplayServer.get_name() == "headless":
		return false
	if HUDToastManager == null or not HUDToastManager.has_method("show_item_obtained"):
		return false
	if get_tree() == null or get_tree().current_scene == null:
		return false
	var sp := str(get_tree().current_scene.scene_file_path).to_lower()
	if sp.is_empty() or sp.contains("/tools/") or sp.contains("title_screen") or sp.contains("cinematic_intro"):
		return false
	return true


func get_item_display_name(item_id: String) -> String:
	var key := item_id.strip_edges().to_lower()
	if key.is_empty():
		return ""
	if PokeBallDatabase.is_ball_item(key):
		return PokeBallDatabase.get_display_name(key)
	if RECOVERY_ITEMS.has(key):
		return str((RECOVERY_ITEMS[key] as Dictionary).get("display_name", key.replace("_", " ").capitalize()))
	if HELD_RELIC_CATALOG.has(key):
		return str((HELD_RELIC_CATALOG[key] as Dictionary).get("display_name", key.replace("_", " ").capitalize()))
	if EVOLUTION_RELICS.has(key):
		return str((EVOLUTION_RELICS[key] as Dictionary).get("display_name", key.replace("_", " ").capitalize()))
	if FOSSIL_CATALOG.has(key):
		return str((FOSSIL_CATALOG[key] as Dictionary).get("display_name", key.replace("_", " ").capitalize()))
	if BERRIES.has(key):
		return str((BERRIES[key] as Dictionary).get("display_name", key.replace("_", " ").capitalize()))
	if BOTANY_ITEMS.has(key):
		return str((BOTANY_ITEMS[key] as Dictionary).get("display_name", key.replace("_", " ").capitalize()))
	if KEY_ITEMS_CATALOG.has(key):
		return str((KEY_ITEMS_CATALOG[key] as Dictionary).get("display_name", key.replace("_", " ").capitalize()))
	if FISHING_RODS.has(key):
		return str((FISHING_RODS[key] as Dictionary).get("display_name", key.replace("_", " ").capitalize()))
	if TM_CATALOG.has(key):
		var ts: Dictionary = TM_CATALOG[key] as Dictionary
		var mid := str(ts.get("move_id", key.trim_prefix("tm_")))
		var mv := MoveDatabase.get_move(mid)
		var mnm := mv.display_name if mv != null else mid.replace("_", " ").capitalize()
		return "%s %s" % [str(ts.get("code", "TM")), mnm]
	match key:
		"dna_splicer": return "DNA Splicer"
		"amber_splicer": return "Amber Splicer"
		"prime_splicer": return "Super Splicer"
		"helix_reverser", "dna_reverser", "amber_reverser": return "DNA Reverser"
		"infinite_resonance_splicers": return "Infinite Splicers"
		"running_shoes": return "Running Shoes"
		"slightly_warm_rock": return "Slightly Warm Rock"
	return key.replace("_", " ").capitalize()


func add_item(item_id: String, qty: int = 1, auto_save: bool = false, show_banner: bool = true) -> int:
	var key := item_id.strip_edges().to_lower()
	var add_q := maxi(0, qty)
	if key.is_empty() or add_q <= 0:
		return 0
	bag[key] = int(bag.get(key, 0)) + add_q
	if show_banner and _should_show_item_obtained_banner():
		HUDToastManager.show_item_obtained(key, add_q, "obtained", true)
	if auto_save:
		save_game()
	return int(bag[key])


func remove_item(item_id: String, qty: int = 1, auto_save: bool = false) -> bool:
	var key := item_id.strip_edges().to_lower()
	var rem_q := maxi(0, qty)
	if key.is_empty() or rem_q <= 0:
		return false
	var cur := int(bag.get(key, 0))
	if cur < rem_q:
		return false
	var next_q := cur - rem_q
	if next_q <= 0:
		bag.erase(key)
	else:
		bag[key] = next_q
	if auto_save:
		save_game()
	return true


var _pokemon_locations_cache: Dictionary = {}
var _route_encounters_cache: Dictionary = {}


func get_pokemon_location(species_id: String) -> String:
	var key := species_id.strip_edges().to_lower()
	if key.is_empty():
		return ""
	var field_location := preload("res://systems/field_species.gd").location(key)
	if not field_location.is_empty():
		return field_location
	if _pokemon_locations_cache.is_empty() and FileAccess.file_exists("res://data/pokemon_locations.json"):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/pokemon_locations.json"))
		if parsed is Dictionary:
			_pokemon_locations_cache = parsed as Dictionary
	return str(_pokemon_locations_cache.get(key, ""))


func get_route_encounter_pool(zone_id: String) -> Array[String]:
	var key := zone_id.strip_edges().to_lower()
	var out: Array[String] = []
	if key.is_empty():
		return out
	if _route_encounters_cache.is_empty() and FileAccess.file_exists("res://data/route_encounters.json"):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/route_encounters.json"))
		if parsed is Dictionary:
			_route_encounters_cache = parsed as Dictionary
	var raw_arr: Variant = _route_encounters_cache.get(key, [])
	if raw_arr is Array:
		for item in (raw_arr as Array):
			out.append(str(item))
	return out
# ==============================================================================

func is_superboss_first_cleared(trainer_key: String) -> bool:
	var k := trainer_key.strip_edges().to_lower()
	if k.begins_with("superboss_"):
		k = k.trim_prefix("superboss_")
	var entry: Variant = defeated_superbosses.get(k, null)
	return entry is Dictionary and bool((entry as Dictionary).get("first_cleared", false))


func get_superboss_last_clear_day(trainer_key: String) -> int:
	var k := trainer_key.strip_edges().to_lower()
	if k.begins_with("superboss_"):
		k = k.trim_prefix("superboss_")
	var entry: Variant = defeated_superbosses.get(k, null)
	if entry is Dictionary:
		return int((entry as Dictionary).get("last_clear_day", 0))
	return 0


func get_cleared_superboss_count() -> int:
	var cnt := 0
	for k in SuperbossTrainerData.CANONICAL_TRAINER_KEYS:
		if is_superboss_first_cleared(k):
			cnt += 1
	return cnt


func is_superboss_plaque_mounted(plaque_id: String) -> bool:
	var norm := plaque_id.strip_edges().to_lower()
	if norm.is_empty():
		return false
	for k in defeated_superbosses.keys():
		var entry: Variant = defeated_superbosses[k]
		if entry is Dictionary and bool((entry as Dictionary).get("first_cleared", false)):
			if str((entry as Dictionary).get("trophy_plaque_id", "")).strip_edges().to_lower() == norm:
				return true
	if norm == "plaque_grand_champion_seal" and get_cleared_superboss_count() >= SuperbossTrainerData.CANONICAL_TRAINER_KEYS.size():
		return true
	return false


func get_mounted_superboss_plaques() -> Array[String]:
	var out: Array[String] = []
	for k in defeated_superbosses.keys():
		var entry: Variant = defeated_superbosses[k]
		if entry is Dictionary and bool((entry as Dictionary).get("first_cleared", false)):
			var pid := str((entry as Dictionary).get("trophy_plaque_id", "")).strip_edges().to_lower()
			if not pid.is_empty() and not out.has(pid):
				out.append(pid)
	if get_cleared_superboss_count() >= SuperbossTrainerData.CANONICAL_TRAINER_KEYS.size():
		if not out.has("plaque_grand_champion_seal"):
			out.append("plaque_grand_champion_seal")
	return out


func unlock_original_legendary_plaque(species_or_plaque_id: String, auto_save: bool = false) -> String:
	var k := species_or_plaque_id.strip_edges().to_lower()
	if k.is_empty():
		return ""
	var entry := OriginalLegendariesDB.get_entry(k)
	if entry.is_empty():
		entry = OriginalLegendariesDB.get_entry_by_plaque_id(k)
	if entry.is_empty():
		entry = OriginalLegendariesDB.get_entry_by_shrine_id(k)
	if entry.is_empty():
		return ""
	var pid := str(entry.get("trophy_plaque_id", "plaque_orig_%s" % str(entry["species_id"]))).strip_edges().to_lower()
	if not mounted_original_legendary_plaques.has(pid):
		mounted_original_legendary_plaques.append(pid)
		anomaly_trophy_unlocked.emit(pid, entry.duplicate(true))
		if auto_save:
			save_game()
	return pid


func is_original_legendary_plaque_mounted(plaque_or_species_id: String) -> bool:
	var k := plaque_or_species_id.strip_edges().to_lower()
	if mounted_original_legendary_plaques.has(k):
		return true
	var entry := OriginalLegendariesDB.get_entry(k)
	if not entry.is_empty():
		var pid := str(entry.get("trophy_plaque_id", "")).strip_edges().to_lower()
		return mounted_original_legendary_plaques.has(pid)
	return false


func get_mounted_original_legendary_plaques() -> Array[String]:
	return mounted_original_legendary_plaques.duplicate()


## Returns true if the specified Triple Fusion (by canonical fusion_id, alias, trio_id,
## or 3-element parent species Array) has been unlocked by defeating its 3-Head Boss.
## All 10 canonical Triple Fusions strictly require defeating their boss first.
func is_triple_fusion_unlocked(fusion_or_parents: Variant) -> bool:
	var canonical := TriCoreRegistry.resolve_triple_fusion_id(fusion_or_parents)
	if canonical.is_empty():
		# Non-boss archive/starter trios remain unlocked unless mapped to one of the 10 bosses.
		return true
	if bool(defeated_triple_bosses.get(canonical, false)):
		return true
	var bal_key := TripleFusionBossController.resolve_balance_key(canonical)
	return not bal_key.is_empty() and bool(defeated_triple_bosses.get(bal_key, false))


## Returns the exact lock hint shown in FuseCrucibleUI & DNA Splicers:
## "DEFEAT <BOSS NAME> AT <SHRINE> TO UNLOCK"
func get_triple_boss_unlock_hint(fusion_or_parents: Variant) -> String:
	var meta := TriCoreRegistry.get_triple_boss_meta(fusion_or_parents)
	if meta.is_empty():
		return "DEFEAT THE SHRINE GUARDIAN TO UNLOCK"
	var b_name := str(meta.get("boss_name", "TRIPLE BOSS")).strip_edges().to_upper()
	var s_name := str(meta.get("shrine_name", "ITS SHRINE")).strip_edges().to_upper()
	return "DEFEAT %s AT %s TO UNLOCK" % [b_name, s_name]


const TRIPLE_BOSS_RECORD_ORDER: Array[String] = [
	"fossil_triple_apex",
	"kindle_tri_starter",
	"zapmolcuno",
	"enraicune",
	"regiregi",
	"mewlebichi",
	"mewdeosect",
	"paldiatina",
	"kyodonquaza",
	"zekyushiram",
]


static func format_clear_time_mmss(sec: float) -> String:
	if sec < 0.0:
		return "--:--.--"
	var clamped := maxf(0.0, sec)
	var total_cs := int(round(clamped * 100.0))
	var mins := total_cs / 6000
	var rem_cs := total_cs % 6000
	var secs := rem_cs / 100
	var cs := rem_cs % 100
	return "%02d:%02d.%02d" % [mins, secs, cs]


static func resolve_triple_boss_record_key(boss_or_fusion_id: Variant) -> String:
	var raw := str(boss_or_fusion_id).strip_edges().to_lower() if not (boss_or_fusion_id is Array) else ""
	if TRIPLE_BOSS_RECORD_ORDER.has(raw):
		return raw
	var bal_key := TripleFusionBossController.resolve_balance_key(raw) if not raw.is_empty() else ""
	if TRIPLE_BOSS_RECORD_ORDER.has(bal_key):
		return bal_key
	var canonical := TriCoreRegistry.resolve_triple_fusion_id(boss_or_fusion_id)
	if not canonical.is_empty():
		if TRIPLE_BOSS_RECORD_ORDER.has(canonical):
			return canonical
		var b2 := TripleFusionBossController.resolve_balance_key(canonical)
		if TRIPLE_BOSS_RECORD_ORDER.has(b2):
			return b2
	return ""


static func _make_default_triple_boss_record(boss_key: String) -> Dictionary:
	return {
		"cleared": false,
		"accord_seal_id": "seal_%s" % boss_key,
		"best_clear_time_sec": -1.0,
		"total_clears": 0,
		"best_party_species": [],
	}


func _init_default_triple_boss_records() -> void:
	triple_boss_records.clear()
	for bk in TRIPLE_BOSS_RECORD_ORDER:
		triple_boss_records[bk] = _make_default_triple_boss_record(bk)


func ensure_triple_boss_records_initialized() -> void:
	for bk in TRIPLE_BOSS_RECORD_ORDER:
		if not triple_boss_records.has(bk) or not (triple_boss_records[bk] is Dictionary):
			triple_boss_records[bk] = _make_default_triple_boss_record(bk)


func get_triple_boss_record(boss_or_fusion_id: Variant) -> Dictionary:
	ensure_triple_boss_records_initialized()
	var rk := resolve_triple_boss_record_key(boss_or_fusion_id)
	if rk.is_empty():
		return {}
	var rec: Dictionary = (triple_boss_records[rk] as Dictionary).duplicate(true)
	if not bool(rec.get("cleared", false)) and is_triple_fusion_unlocked(rk):
		rec["cleared"] = true
		if int(rec.get("total_clears", 0)) <= 0:
			rec["total_clears"] = 1
		triple_boss_records[rk] = rec.duplicate(true)
	return rec


func get_cleared_triple_boss_count() -> int:
	ensure_triple_boss_records_initialized()
	var cleared_cnt := 0
	for bk in TRIPLE_BOSS_RECORD_ORDER:
		var rec := get_triple_boss_record(bk)
		if bool(rec.get("cleared", false)):
			cleared_cnt += 1
	return cleared_cnt


func snapshot_active_party_species_ids() -> Array[String]:
	var snap: Array[String] = []
	for mon in party:
		if snap.size() >= 6:
			break
		if not (mon is Dictionary):
			continue
		var key := SpriteRegistry.resolve_creature_key(mon as Dictionary)
		if key.is_empty():
			key = str((mon as Dictionary).get("species_id", "")).strip_edges().to_lower()
		if not key.is_empty():
			snap.append(key)
	return snap


func record_triple_boss_clear(
	boss_or_fusion_id: Variant,
	elapsed_sec: float,
	party_snapshot: Array = [],
	auto_save: bool = false
) -> Dictionary:
	ensure_triple_boss_records_initialized()
	var rk := resolve_triple_boss_record_key(boss_or_fusion_id)
	if rk.is_empty():
		return { "ok": false, "reason": "unknown_boss" }

	var rec: Dictionary = (triple_boss_records[rk] as Dictionary).duplicate(true)
	rec["cleared"] = true
	if str(rec.get("accord_seal_id", "")).is_empty():
		rec["accord_seal_id"] = "seal_%s" % rk
	rec["total_clears"] = maxi(0, int(rec.get("total_clears", 0))) + 1

	var clean_party: Array[String] = []
	var src_party: Array = party_snapshot if not party_snapshot.is_empty() else snapshot_active_party_species_ids()
	for sp_v in src_party:
		if clean_party.size() >= 6:
			break
		var sp_s := str(sp_v).strip_edges().to_lower()
		if not sp_s.is_empty():
			clean_party.append(sp_s)

	var prev_best := float(rec.get("best_clear_time_sec", -1.0))
	var valid_time := elapsed_sec >= 0.0
	var clean_time := snappedf(maxf(0.01, elapsed_sec), 0.01) if valid_time else -1.0
	var is_new_record := false
	if valid_time and (prev_best < 0.0 or clean_time < prev_best):
		rec["best_clear_time_sec"] = clean_time
		if not clean_party.is_empty():
			rec["best_party_species"] = clean_party.duplicate()
		is_new_record = true
	elif (rec.get("best_party_species", []) as Array).is_empty() and not clean_party.is_empty():
		rec["best_party_species"] = clean_party.duplicate()

	triple_boss_records[rk] = rec
	var canonical := TriCoreRegistry.resolve_triple_fusion_id(rk)
	if not canonical.is_empty():
		defeated_triple_bosses[canonical] = true
	flags[str(rec["accord_seal_id"])] = true
	flags["accord_seal_%s" % rk] = true

	if auto_save and is_inside_tree():
		save_game()

	return {
		"ok": true,
		"boss_id": rk,
		"accord_seal_id": str(rec["accord_seal_id"]),
		"is_new_record": is_new_record,
		"clear_time_sec": clean_time,
		"best_clear_time_sec": float(rec.get("best_clear_time_sec", -1.0)),
		"total_clears": int(rec.get("total_clears", 1)),
		"best_party_species": (rec.get("best_party_species", []) as Array).duplicate(),
	}


func claim_grand_accord_pedestal_reward(auto_save: bool = true) -> Dictionary:
	var cleared := get_cleared_triple_boss_count()
	var already := bool(get_flag("grand_accord_pedestal_claimed", false))
	if cleared < TRIPLE_BOSS_RECORD_ORDER.size():
		return {
			"ok": false,
			"cleared": cleared,
			"required": TRIPLE_BOSS_RECORD_ORDER.size(),
			"already_claimed": already,
		}
	if already:
		return {
			"ok": true,
			"cleared": cleared,
			"required": TRIPLE_BOSS_RECORD_ORDER.size(),
			"already_claimed": true,
			"key_item": "grand_accord_crown",
			"relic_shards": 0,
		}
	set_flag("grand_accord_pedestal_claimed", true, false)
	set_flag("has_grand_accord_crown", true, false)
	set_flag("orin_grand_accord_unlocked", true, false)
	if not bag.has("grand_accord_crown"):
		bag["grand_accord_crown"] = 1
	add_relic_shards(50, false)
	var charm_ready := can_unlock_shiny_charm(PaleodexDB.get_total_species_count())
	if auto_save and is_inside_tree():
		save_game()
	return {
		"ok": true,
		"cleared": cleared,
		"required": TRIPLE_BOSS_RECORD_ORDER.size(),
		"already_claimed": false,
		"key_item": "grand_accord_crown",
		"relic_shards": 50,
		"shiny_charm_ready": charm_ready,
	}


## Marks one of the 10 Triple Fusion 3-Head Bosses as defeated and grants the authoritative
## first-clear vs. rematch rewards from res://data/triple_boss_balance.json:
## - First clear (defeated_triple_bosses[boss_id] == false): grants first_clear_rewards
##   (Accord Seal + Relic Shards + BP + Items), sets defeated_triple_bosses[canonical] = true,
##   unlocks the Fuse Crucible recipe, and mounts the Trophy Room shrine plaque.
## - Rematch (defeated_triple_bosses[boss_id] == true): grants rematch_rewards cleanly
##   so players can farm extra Relic Shards, BP, and bonus items.
func mark_triple_boss_defeated(
	fusion_or_parents: Variant,
	auto_save: bool = true,
	grant_payouts: bool = true,
	clear_time_sec: float = -1.0,
	party_snapshot: Array = []
) -> Dictionary:
	var canonical := TriCoreRegistry.resolve_triple_fusion_id(fusion_or_parents)
	if canonical.is_empty() and fusion_or_parents is String:
		canonical = str(fusion_or_parents).strip_edges().to_lower()
	if canonical.is_empty():
		return {"ok": false, "reason": "Unknown Triple Fusion boss ID."}

	var bal := TripleFusionBossController.get_boss_balance_entry(canonical)
	var bal_key := str(bal.get("boss_id", canonical)).strip_edges().to_lower()
	var already_defeated := bool(defeated_triple_bosses.get(canonical, false)) or (not bal_key.is_empty() and bool(defeated_triple_bosses.get(bal_key, false)))
	var first_clear := not already_defeated
	var meta := TriCoreRegistry.get_triple_boss_meta(canonical)
	var plaque_id := str(meta.get("trophy_plaque_id", "plaque_triple_%s" % canonical)).strip_edges().to_lower()
	var first_block: Dictionary = bal.get("first_clear_rewards", {}) as Dictionary if bal.get("first_clear_rewards") is Dictionary else {}
	var rematch_block: Dictionary = bal.get("rematch_rewards", {}) as Dictionary if bal.get("rematch_rewards") is Dictionary else {}
	var active_block: Dictionary = first_block if first_clear else rematch_block
	var accord_seal_id := str(first_block.get("accord_seal_id", "accord_seal_%s" % bal_key)).strip_edges().to_lower()

	if first_clear:
		defeated_triple_bosses[canonical] = true
		if not plaque_id.is_empty() and not mounted_triple_boss_plaques.has(plaque_id):
			mounted_triple_boss_plaques.append(plaque_id)
		if not accord_seal_id.is_empty():
			flags[accord_seal_id] = true

	var trail_key := "guardian_" + canonical
	if int(active_quests.get(trail_key, {}).get("stage", 0)) == 2:
		QuestManager.set_quest_progress(trail_key, 3, 3, false)
	var rec_res := record_triple_boss_clear(bal_key if not bal_key.is_empty() else canonical, clear_time_sec, party_snapshot, false)

	var shard_amt := maxi(0, int(active_block.get("relic_shards", 0)))
	var bp_amt := maxi(0, int(active_block.get("bp", 0)))
	var raw_items_v: Variant = active_block.get("items", {})
	var items_granted: Dictionary = {}
	if raw_items_v is Dictionary:
		for ik in (raw_items_v as Dictionary).keys():
			var item_id := str(ik).strip_edges().to_lower()
			var qty := maxi(0, int((raw_items_v as Dictionary)[ik]))
			if not item_id.is_empty() and qty > 0:
				items_granted[item_id] = qty

	if grant_payouts:
		if shard_amt > 0:
			add_relic_shards(shard_amt, false)
		if bp_amt > 0:
			add_battle_points(bp_amt, false)
		for iid in items_granted.keys():
			add_item(str(iid), int(items_granted[iid]), false)

	var b_name := str(meta.get("boss_name", canonical.capitalize()))
	var s_name := str(meta.get("shrine_name", "Kindle Isles Shrine"))
	var b_level := int(bal.get("level", meta.get("level", 80)))
	var payload := {
		"ok": true,
		"is_triple_boss": true,
		"fusion_id": canonical,
		"balance_id": bal_key,
		"record_boss_id": str(rec_res.get("boss_id", bal_key)),
		"boss_name": b_name,
		"boss_level": b_level,
		"shrine_name": s_name,
		"trophy_plaque_id": plaque_id,
		"accord_seal_id": accord_seal_id,
		"record_seal_id": str(rec_res.get("accord_seal_id", "seal_%s" % bal_key)),
		"clear_time_sec": float(rec_res.get("clear_time_sec", clear_time_sec)),
		"best_clear_time_sec": float(rec_res.get("best_clear_time_sec", -1.0)),
		"is_new_record": bool(rec_res.get("is_new_record", false)),
		"total_clears": int(rec_res.get("total_clears", 1)),
		"best_party_species": (rec_res.get("best_party_species", []) as Array).duplicate(),
		"first_clear": first_clear,
		"is_first_clear": first_clear,
		"reward_tier": "first_clear" if first_clear else "rematch",
		"relic_shards": shard_amt,
		"bp": bp_amt,
		"items": items_granted.duplicate(true),
		"bonus_items": items_granted.duplicate(true),
		"recipe_unlocked": first_clear,
		"plaque_mounted": first_clear,
		"modal_title": "ACCORD SEAL UNLOCKED" if first_clear else ("REMATCH VICTORY · %s" % b_name.to_upper()),
		"modal_subtitle": "%s UNLOCKED" % b_name.to_upper() if first_clear else "FARMING RELIC SHARDS & BP EARNED",
		"banner_text": ("ACCORD FUSION SEAL OBTAINED — %s UNLOCKED" % b_name.to_upper()) if first_clear else ("REMATCH CLEARED — +%d SHARDS, +%d BP" % [shard_amt, bp_amt]),
	}
	payload["shiny_charm_ready"] = can_unlock_shiny_charm(PaleodexDB.get_total_species_count())
	triple_boss_defeated.emit(canonical, payload)
	if auto_save and is_inside_tree():
		save_game()
	return payload


func is_triple_boss_plaque_mounted(plaque_or_fusion_id: String) -> bool:
	var k := plaque_or_fusion_id.strip_edges().to_lower()
	if mounted_triple_boss_plaques.has(k):
		return true
	var meta := TriCoreRegistry.get_triple_boss_meta(k)
	if not meta.is_empty():
		var pid := str(meta.get("trophy_plaque_id", "")).strip_edges().to_lower()
		return mounted_triple_boss_plaques.has(pid)
	return false


func get_mounted_triple_boss_plaques() -> Array[String]:
	return mounted_triple_boss_plaques.duplicate()


func is_outpost_superboss_unlock_owned(unlock_id: String) -> bool:
	var norm := unlock_id.strip_edges().to_lower()
	if norm.is_empty():
		return false
	for k in defeated_superbosses.keys():
		var entry: Variant = defeated_superbosses[k]
		if entry is Dictionary and bool((entry as Dictionary).get("first_cleared", false)):
			if str((entry as Dictionary).get("outpost_unlock_id", "")).strip_edges().to_lower() == norm:
				return true
	return false


func get_superboss_outpost_unlocks() -> Array[String]:
	var out: Array[String] = []
	for k in defeated_superbosses.keys():
		var entry: Variant = defeated_superbosses[k]
		if entry is Dictionary and bool((entry as Dictionary).get("first_cleared", false)):
			var uid := str((entry as Dictionary).get("outpost_unlock_id", "")).strip_edges().to_lower()
			if not uid.is_empty() and not out.has(uid):
				out.append(uid)
	return out


func record_superboss_victory(data: SuperbossTrainerData, auto_save: bool = false) -> Dictionary:
	## Awards First Clear rewards (Held Relic, bonus items, currency, Outpost unlock, Trophy Plaque)
	## OR Daily Rematch rewards (currency + rematch bonus items once per save_day_counter).
	## Automatically unlocks the 8th Signature Relic (grand_champions_seal) once all 7 Legends fall!
	if data == null:
		return {}
	var key := data.trainer_key.strip_edges().to_lower()
	if key.is_empty():
		return {}
	var today: int = maxi(1, save_day_counter)
	var prev_var: Variant = defeated_superbosses.get(key, {})
	var prev: Dictionary = prev_var as Dictionary if prev_var is Dictionary else {}
	var already_cleared := bool(prev.get("first_cleared", false))
	var prev_day := int(prev.get("last_clear_day", 0))
	var clear_count := int(prev.get("clear_count", 0)) + 1

	mark_trainer_defeated(data.trainer_id, false)

	var payout: Dictionary = {
		"trainer_key": key,
		"trainer_name": data.display_name,
		"is_first_clear": not already_cleared,
		"daily_already_claimed": false,
		"relic_id": "",
		"currency": 0,
		"bonus_items": {},
		"outpost_unlock_id": "",
		"trophy_plaque_id": "",
		"grand_seal_unlocked": false,
		"clear_count": clear_count,
		"day": today,
	}

	if not already_cleared:
		defeated_superbosses[key] = {
			"first_cleared": true,
			"last_clear_day": today,
			"clear_count": clear_count,
			"trophy_plaque_id": data.trophy_plaque_id,
			"outpost_unlock_id": data.outpost_unlock_id,
			"first_clear_relic_id": data.first_clear_relic_id,
		}
		if not data.first_clear_relic_id.is_empty():
			add_item(data.first_clear_relic_id, 1, false)
			payout["relic_id"] = data.first_clear_relic_id
		if data.first_clear_currency > 0:
			add_currency(data.first_clear_currency, false)
			payout["currency"] = data.first_clear_currency
		var delivered_bonus: Dictionary = {}
		for item_k in data.first_clear_bonus_items.keys():
			var qty := maxi(1, int(data.first_clear_bonus_items[item_k]))
			var norm_item := str(item_k).strip_edges().to_lower()
			add_item(norm_item, qty, false)
			delivered_bonus[norm_item] = qty
		payout["bonus_items"] = delivered_bonus
		payout["outpost_unlock_id"] = data.outpost_unlock_id
		payout["trophy_plaque_id"] = data.trophy_plaque_id

		# Check All-7 Mastery for the 8th Signature Held Relic: grand_champions_seal!
		if get_cleared_superboss_count() >= SuperbossTrainerData.CANONICAL_TRAINER_KEYS.size():
			var mastery_var: Variant = defeated_superbosses.get("_grand_champion_mastery", {})
			var mastery_done := mastery_var is Dictionary and bool((mastery_var as Dictionary).get("first_cleared", false))
			if not mastery_done:
				defeated_superbosses["_grand_champion_mastery"] = {
					"first_cleared": true,
					"last_clear_day": today,
					"clear_count": 1,
					"trophy_plaque_id": "plaque_grand_champion_seal",
					"outpost_unlock_id": "",
					"first_clear_relic_id": "grand_champions_seal",
				}
				add_item("grand_champions_seal", 1, false)
				payout["grand_seal_unlocked"] = true
	else:
		# Daily Rematch branch (tracks last_clear_day vs save_day_counter)
		var daily_ready := (prev_day < today)
		prev["first_cleared"] = true
		prev["clear_count"] = clear_count
		if daily_ready:
			prev["last_clear_day"] = today
			if data.rematch_currency > 0:
				add_currency(data.rematch_currency, false)
				payout["currency"] = data.rematch_currency
			var rm_delivered: Dictionary = {}
			for item_k in data.rematch_bonus_items.keys():
				var qty := maxi(1, int(data.rematch_bonus_items[item_k]))
				var norm_item := str(item_k).strip_edges().to_lower()
				add_item(norm_item, qty, false)
				rm_delivered[norm_item] = qty
			payout["bonus_items"] = rm_delivered
			payout["daily_already_claimed"] = false
		else:
			# Already claimed today's daily rematch bonus: modest sparring purse only
			var spar_purse := maxi(500, int(round(float(data.rematch_currency) * 0.25)))
			add_currency(spar_purse, false)
			payout["currency"] = spar_purse
			payout["daily_already_claimed"] = true
		defeated_superbosses[key] = prev

	if auto_save:
		save_game()
	superboss_cleared.emit(key, payout.duplicate(true))
	return payout


func set_pause_menu_open(open_state: bool) -> void:
	if is_pause_menu_open == open_state:
		return
	is_pause_menu_open = open_state
	pause_menu_visibility_changed.emit(is_pause_menu_open)


func set_registered_key_item(item_id: String, auto_save: bool = false) -> void:
	var clean := item_id.strip_edges().to_lower()
	if registered_key_item != clean:
		registered_key_item = clean
		registered_key_item_changed.emit(registered_key_item)
	if auto_save:
		save_game()


func swap_party_positions(idx_a: int, idx_b: int, auto_save: bool = false) -> bool:
	if idx_a < 0 or idx_b < 0 or idx_a >= party.size() or idx_b >= party.size() or idx_a == idx_b:
		return false
	var tmp: Dictionary = party[idx_a]
	party[idx_a] = party[idx_b]
	party[idx_b] = tmp
	party_changed.emit()
	if auto_save:
		save_game()
	return true


func _record_learned_move_history(member: Dictionary, move_id: String) -> void:
	var clean_id := move_id.strip_edges().to_lower()
	if clean_id.is_empty():
		return
	var hist: Array = (member.get("learned_move_history", member.get("learned_moves", [])) as Array).duplicate()
	if not hist.has(clean_id):
		hist.append(clean_id)
	member["learned_move_history"] = hist
	member["learned_moves"] = hist.duplicate()


func relearn_party_move(
	party_index: int,
	move_id: String,
	font: Font = null,
	cost_item: String = "amber_scale"
) -> bool:
	if party_index < 0 or party_index >= party.size():
		return false

	var relearnable := get_relearnable_moves(party_index)
	if not relearnable.has(move_id):
		return false

	var cost_key := cost_item.strip_edges().to_lower()
	if cost_key != "" and int(bag.get(cost_key, 0)) <= 0:
		return false

	var member: Dictionary = party[party_index]
	if bool(member.get("is_egg", false)):
		return false
	var moves: Array = member.get("moves", [])

	if moves.size() < MAX_MOVES:
		moves.append(move_id)
		member["moves"] = moves
		_record_learned_move_history(member, move_id)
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
		_record_learned_move_history(member, replaced_id)
		_record_learned_move_history(member, move_id)
		party_move_learned.emit(party_index, move_id, replaced_id)

	if cost_key != "":
		bag[cost_key] = maxi(0, int(bag.get(cost_key, 0)) - 1)
		if int(bag[cost_key]) == 0:
			bag.erase(cost_key)

	party_changed.emit()
	save_game()
	return true


func can_species_learn_tm(species_id: String, tm_id: String) -> bool:
	## Deterministic TM / Move Manual species learnset compatibility check.
	## Supports base species, ported species, and double/triple fusions (head.body / head_body).
	var clean_sp := species_id.strip_edges().to_lower()
	if clean_sp.is_empty():
		return false
	var raw_tm := tm_id.strip_edges().to_lower()
	var move_id := raw_tm
	if TM_CATALOG.has(raw_tm):
		move_id = str((TM_CATALOG[raw_tm] as Dictionary).get("move_id", "")).strip_edges().to_lower()
	elif raw_tm.begins_with("tm_"):
		move_id = raw_tm.trim_prefix("tm_")
	var mv := MoveDatabase.get_move(move_id)
	if mv == null:
		return false

	# 1. Universal competitive utility TMs every non-egg battle species can learn
	if move_id in ["protect", "substitute", "taunt", "haze", "swords_dance"]:
		return true

	# Collect candidate species IDs (handles double/triple fusions & multi-word underscore species like great_tusk_roaring_moon)
	var sp_candidates: Array[String] = [clean_sp]
	if clean_sp.contains("."):
		for seg in clean_sp.split(".", false):
			if not sp_candidates.has(seg):
				sp_candidates.append(seg)
	elif clean_sp.contains("+"):
		for seg in clean_sp.split("+", false):
			if not sp_candidates.has(seg):
				sp_candidates.append(seg)
	elif not has_species(clean_sp) and clean_sp.contains("_"):
		var toks := clean_sp.split("_", false)
		var start_idx := 1 if (toks.size() >= 2 and toks[0] == "tricore") else 0
		for i in range(start_idx, toks.size()):
			var acc := ""
			for j in range(i, toks.size()):
				acc = toks[j] if acc.is_empty() else (acc + "_" + toks[j])
				if has_species(acc) and not sp_candidates.has(acc):
					sp_candidates.append(acc)

	# 2. Check natural level-up learnsets of species (and fusion parents)
	var sp_types: Array[String] = []
	for cand in sp_candidates:
		var ls := get_species_learnset(cand)
		for entry in ls:
			if entry is Dictionary and str((entry as Dictionary).get("move_id", "")).strip_edges().to_lower() == move_id:
				return true
			elif entry is String and str(entry).strip_edges().to_lower() == move_id:
				return true
		var sdata := get_species_data(cand)
		if not sdata.is_empty():
			var t_arr: Variant = sdata.get("types", [])
			if t_arr is Array:
				for t_v in (t_arr as Array):
					var tl := str(t_v).strip_edges().to_lower()
					if not tl.is_empty() and not sp_types.has(tl):
						sp_types.append(tl)
			for tk in ["type", "type1", "type2", "element_type"]:
				var tv := str(sdata.get(tk, "")).strip_edges().to_lower()
				if not tv.is_empty() and not sp_types.has(tv):
					sp_types.append(tv)

	# 3. Same-type STAB affinity or Normal-type universal coverage
	var mv_elem := mv.element_type.strip_edges().to_lower()
	if mv_elem == "normal" or sp_types.has(mv_elem):
		return true

	# 4. Curated competitive cross-type TM coverage matrix (classic Pokémon rules)
	const TM_COMPAT_TYPES: Dictionary = {
		"rock_slide":     ["rock", "ground", "steel", "fighting", "dragon", "fire", "normal"],
		"rock_blast":     ["rock", "ground", "steel", "fighting", "bug", "dragon"],
		"earthquake":     ["ground", "rock", "steel", "dragon", "fire", "fighting", "normal", "poison"],
		"earth_power":    ["ground", "rock", "fire", "steel", "dragon", "grass", "poison"],
		"flamethrower":   ["fire", "dragon", "normal", "dark", "steel", "psychic", "ghost"],
		"heat_wave":      ["fire", "dragon", "flying", "rock", "steel", "psychic"],
		"ice_beam":       ["ice", "water", "dragon", "normal", "psychic", "fairy", "ghost"],
		"surf":           ["water", "ice", "dragon", "normal", "ground", "rock"],
		"thunderbolt":    ["electric", "steel", "normal", "psychic", "fairy", "dragon", "flying"],
		"volt_switch":    ["electric", "steel", "psychic", "flying", "bug"],
		"u_turn":         ["bug", "flying", "grass", "dark", "fighting", "normal", "electric", "fire", "water"],
		"bullet_seed":    ["grass", "bug", "ground", "normal"],
		"leaf_blade":     ["grass", "fighting", "bug", "steel", "dark", "dragon"],
		"energy_ball":    ["grass", "bug", "psychic", "fairy", "ghost", "poison"],
		"bug_buzz":       ["bug", "flying", "grass", "poison", "psychic"],
		"icicle_spear":   ["ice", "water", "steel", "rock"],
		"parting_shot":   ["dark", "ghost", "psychic", "fairy", "normal", "fire", "flying"],
		"hyper_voice":    ["normal", "dragon", "fairy", "fire", "water", "electric", "psychic", "flying"],
		"flash_cannon":   ["steel", "electric", "rock", "ice", "psychic", "dragon"],
		"air_slash":      ["flying", "dragon", "bug", "psychic", "fairy", "fighting"],
		"dragon_claw":    ["dragon", "fire", "steel", "dark", "fighting", "rock", "ground"],
		"shadow_ball":    ["ghost", "dark", "psychic", "fairy", "poison", "normal"],
		"dazzling_gleam": ["fairy", "psychic", "electric", "ghost", "grass", "fire"],
		"sludge_bomb":    ["poison", "grass", "bug", "dark", "ground", "water", "ghost"],
		"drain_punch":    ["fighting", "grass", "normal", "dark", "rock", "steel", "electric"],
		"psychic":        ["psychic", "fairy", "ghost", "dark", "electric", "poison", "water"],
		"close_combat":   ["fighting", "fire", "rock", "steel", "dark", "normal", "dragon"],
		"nasty_plot":     ["dark", "psychic", "ghost", "fairy", "fire", "electric", "poison"],
		"dragon_dance":   ["dragon", "fire", "water", "flying", "rock", "steel", "dark"],
		"draco_meteor":   ["dragon"],
	}
	if TM_COMPAT_TYPES.has(move_id):
		var allowed: Array = TM_COMPAT_TYPES[move_id] as Array
		for st in sp_types:
			if allowed.has(st):
				return true

	return false


func can_member_learn_tm(member: Dictionary, tm_id: String) -> bool:
	if member.is_empty() or bool(member.get("is_egg", false)):
		return false
	var manual_move := str(TM_CATALOG.get(tm_id, {}).get("move_id", tm_id.trim_prefix("tm_")))
	if int(member.get("level", 1)) < move_training_level(manual_move):
		return false
	var sp_id := str(member.get("species_id", "")).strip_edges().to_lower()
	if can_species_learn_tm(sp_id, tm_id):
		return true
	for k in ["head_species_id", "body_species_id", "head_id", "body_id"]:
		var part_sp := str(member.get(k, "")).strip_edges().to_lower()
		if not part_sp.is_empty() and can_species_learn_tm(part_sp, tm_id):
			return true
	if member.get("triple_species_ids") is Array:
		for t_raw in (member["triple_species_ids"] as Array):
			var tsp := str(t_raw).strip_edges().to_lower()
			if not tsp.is_empty() and can_species_learn_tm(tsp, tm_id):
				return true
	var raw_tm := tm_id.strip_edges().to_lower()
	var move_id := raw_tm
	if TM_CATALOG.has(raw_tm):
		move_id = str((TM_CATALOG[raw_tm] as Dictionary).get("move_id", "")).strip_edges().to_lower()
	elif raw_tm.begins_with("tm_"):
		move_id = raw_tm.trim_prefix("tm_")
	var mv := MoveDatabase.get_move(move_id)
	if mv != null and member.get("types") is Array:
		var mv_elem := mv.element_type.strip_edges().to_lower()
		for mt in (member["types"] as Array):
			if str(mt).strip_edges().to_lower() == mv_elem:
				return true
	return false


func has_tm(tm_id: String) -> bool:
	var key := tm_id.strip_edges().to_lower()
	if key.is_empty():
		return false
	return collected_tms.has(key) or int(bag.get(key, 0)) > 0


func is_tm_capsule_collected(capsule_id_or_tm_id: String) -> bool:
	var key := capsule_id_or_tm_id.strip_edges().to_lower()
	if key.is_empty():
		return false
	if has_tm(key):
		return true
	for raw_v in collected_tms.values():
		if raw_v is Dictionary and str((raw_v as Dictionary).get("capsule_id", "")).strip_edges().to_lower() == key:
			return true
	return false


func grant_tm(tm_id: String, source_tag: String = "overworld_capsule", capsule_id: String = "", auto_save: bool = true, silent: bool = false) -> Dictionary:
	## Grants a reusable TM cleanly (idempotent — enforces reusable modern Pokémon TMs with bag qty = 1).
	var key := tm_id.strip_edges().to_lower()
	if not key.begins_with("tm_"):
		key = "tm_" + key
	var entry := TMDistributionDB.get_entry(key)
	var cat_entry: Dictionary = TM_CATALOG.get(key, {}) as Dictionary
	if entry.is_empty() and cat_entry.is_empty():
		return { "ok": false, "reason": "unknown_tm", "tm_id": key }
	var already_owned := has_tm(key)
	var code := str(entry.get("code", cat_entry.get("code", "TM"))).to_upper()
	var move_id := str(entry.get("move_id", cat_entry.get("move_id", key.trim_prefix("tm_")))).strip_edges().to_lower()
	var mv := MoveDatabase.get_move(move_id)
	var mv_name := mv.display_name if mv != null else move_id.replace("_", " ").capitalize()

	# Reusable TM: always keep bag quantity at 1 and persist ownership in collected_tms
	bag[key] = 1
	collected_tms[key] = {
		"collected": true,
		"source": source_tag.strip_edges().to_lower(),
		"capsule_id": capsule_id.strip_edges().to_lower(),
		"code": code,
		"move_id": move_id,
	}
	if not capsule_id.strip_edges().is_empty():
		poi_state_flags["tm_capsule_%s" % capsule_id.strip_edges().to_lower()] = true

	if not already_owned and not silent:
		tm_obtained.emit(key, code, mv_name, source_tag)
		if source_tag.strip_edges().to_lower() != "shop" and _should_show_item_obtained_banner():
			HUDToastManager.show_item_obtained(key, 1, "obtained", true, "%s %s" % [code, mv_name])
	if auto_save:
		save_game()
	return {
		"ok": true,
		"already_owned": already_owned,
		"tm_id": key,
		"code": code,
		"move_id": move_id,
		"move_name": mv_name,
		"source": source_tag,
		"banner_text": "OBTAINED %s — %s" % [code, mv_name.to_upper()],
	}


func has_relic_in_bag_or_party(relic_id: String) -> bool:
	var key := relic_id.strip_edges().to_lower().replace(" ", "_")
	if key.is_empty():
		return false
	if int(bag.get(key, 0)) > 0:
		return true
	for arr in [party, storage_box]:
		for pm in arr:
			if pm is Dictionary and str((pm as Dictionary).get("held_item", "")).strip_edges().to_lower() == key:
				return true
	return false


func has_collected_relic(relic_id: String) -> bool:
	var key := relic_id.strip_edges().to_lower().replace(" ", "_")
	if key.is_empty():
		return false
	if collected_relics.has(key) or has_relic_in_bag_or_party(key):
		return true
	for raw_v in collected_relics.values():
		if raw_v is Dictionary and str((raw_v as Dictionary).get("relic_id", "")).strip_edges().to_lower() == key:
			return true
	return false


func is_relic_chest_collected(chest_id_or_relic_id: String) -> bool:
	var key := chest_id_or_relic_id.strip_edges().to_lower().replace(" ", "_")
	if key.is_empty():
		return false
	if collected_relics.has(key):
		return true
	if bool(poi_state_flags.get("relic_chest_%s" % key, false)):
		return true
	for raw_v in collected_relics.values():
		if raw_v is Dictionary:
			var d := raw_v as Dictionary
			if str(d.get("chest_id", "")).strip_edges().to_lower() == key:
				return true
	return false


func grant_held_relic(relic_id: String, source_tag: String = "overworld_chest", chest_id: String = "", auto_save: bool = true) -> Dictionary:
	## Grants a Held Relic into the player's bag, persists pickup metadata in GameState.collected_relics,
	## and emits relic_obtained for HUD/toast/quest listeners.
	var key := relic_id.strip_edges().to_lower().replace(" ", "_")
	var clean_cid := chest_id.strip_edges().to_lower()
	var dist_entry := RelicDistributionDB.get_entry(key)
	var cat_entry: Dictionary = HELD_RELIC_CATALOG.get(key, {}) as Dictionary
	if dist_entry.is_empty() and cat_entry.is_empty() and not RelicManager.has_relic_def(key):
		return { "ok": false, "reason": "unknown_relic", "relic_id": key }

	if not clean_cid.is_empty() and is_relic_chest_collected(clean_cid):
		var dname_existing := str(dist_entry.get("display_name", cat_entry.get("display_name", key.replace("_", " ").capitalize())))
		return {
			"ok": true,
			"already_collected": true,
			"relic_id": key,
			"chest_id": clean_cid,
			"display_name": dname_existing,
			"banner_text": "OBTAINED HELD RELIC — %s" % dname_existing.to_upper(),
		}

	var display_name := str(dist_entry.get("display_name", cat_entry.get("display_name", key.replace("_", " ").capitalize())))
	bag[key] = int(bag.get(key, 0)) + 1
	var persist_key := clean_cid if not clean_cid.is_empty() else key
	collected_relics[persist_key] = {
		"collected": true,
		"relic_id": key,
		"display_name": display_name,
		"source": source_tag.strip_edges().to_lower(),
		"chest_id": clean_cid,
	}
	if not clean_cid.is_empty():
		poi_state_flags["relic_chest_%s" % clean_cid] = true

	relic_obtained.emit(key, display_name, source_tag)
	if source_tag.strip_edges().to_lower() != "shop" and _should_show_item_obtained_banner():
		HUDToastManager.show_item_obtained(key, 1, "obtained", true, display_name)
	if auto_save:
		save_game()
	return {
		"ok": true,
		"already_collected": false,
		"relic_id": key,
		"chest_id": clean_cid,
		"display_name": display_name,
		"source": source_tag,
		"banner_text": "OBTAINED HELD RELIC — %s" % display_name.to_upper(),
	}


func buy_antiquarian_relic(relic_id: String, shard_cost_override: int = -1, auto_save: bool = true) -> Dictionary:
	## Purchases a Legendary Orb, Origin Relic, Mega/Ultra Relic, or Arceus Plate from the
	## Kindle Museum Relic Antiquarian using Relic Shards once its species is in the Paleodex.
	var key := relic_id.strip_edges().to_lower().replace(" ", "_")
	var entry := RelicDistributionDB.get_entry(key)
	if entry.is_empty() or str(entry.get("source_type", "")) != "antiquarian":
		return { "ok": false, "reason": "not_antiquarian_relic", "relic_id": key }

	var req_species := str(entry.get("required_species_id", ""))
	if bool(entry.get("requires_ultra_necrozma_defeat", false)) or key in ["ultranecrozium_z", "ultranecrozium_relic", "n_solarizer", "n_lunarizer"]:
		if not bool(get_flag("ultra_necrozma_defeated", false)):
			return {
				"ok": false,
				"reason": "ultra_necrozma_locked",
				"required_flag": "ultra_necrozma_defeated",
				"relic_id": key,
			}
	if bool(entry.get("requires_corrupted_rift_unlock", false)):
		var cr_unlocked := get_side_story_step("echoes_of_the_accord") >= 4 or has_defeated_any_corrupted_rift_boss()
		if not cr_unlocked:
			return {
				"ok": false,
				"reason": "corrupted_rift_locked",
				"required_species_id": "corrupted_rift",
				"relic_id": key,
			}
	if not req_species.is_empty() and not RelicDistributionDB.is_antiquarian_species_registered(req_species, self):
		return {
			"ok": false,
			"reason": "species_unregistered",
			"required_species_id": req_species,
			"relic_id": key,
		}

	if has_relic_in_bag_or_party(key):
		return { "ok": false, "reason": "already_owned", "relic_id": key }

	var cost := shard_cost_override if shard_cost_override >= 0 else int(entry.get("price_relic_shards", 0))
	if cost > 0 and not spend_relic_shards(cost, false):
		return {
			"ok": false,
			"reason": "insufficient_shards",
			"needed": cost,
			"have": get_relic_shards(),
			"relic_id": key,
		}

	var grant_res := grant_held_relic(key, "antiquarian", "", auto_save)
	grant_res["shards_spent"] = cost
	grant_res["relic_shards_remaining"] = get_relic_shards()
	return grant_res


func buy_beast_orb(qty: int = 1, auto_save: bool = true) -> Dictionary:
	## Trades Relic Shards (2 each) for Beast Orbs at the Kindle Museum Relic Antiquarian!
	var count := maxi(1, qty)
	var cost := count * 2
	if not spend_relic_shards(cost, false):
		return {
			"ok": false,
			"reason": "insufficient_shards",
			"needed": cost,
			"have": get_relic_shards(),
		}
	add_item("beast_orb", count, auto_save)
	return {
		"ok": true,
		"item_id": "beast_orb",
		"qty": count,
		"cost": cost,
		"remaining_shards": get_relic_shards(),
		"owned_orbs": int(bag.get("beast_orb", 0)),
	}


func buy_booster_energy(qty: int = 1, auto_save: bool = true) -> Dictionary:
	## Trades Relic Shards (4 each) for Booster Energy at the Kindle Museum Relic Antiquarian!
	var count := maxi(1, qty)
	var cost := count * 4
	if not spend_relic_shards(cost, false):
		return {
			"ok": false,
			"reason": "insufficient_shards",
			"needed": cost,
			"have": get_relic_shards(),
		}
	add_item("booster_energy", count, auto_save)
	return {
		"ok": true,
		"item_id": "booster_energy",
		"qty": count,
		"cost": cost,
		"remaining_shards": get_relic_shards(),
		"owned_count": int(bag.get("booster_energy", 0)),
	}


func is_ancient_paradox(species_id: String) -> bool:
	var key := species_id.strip_edges().to_lower()
	if key.is_empty():
		return false
	if key in [
		"great_tusk", "scream_tail", "brute_bonnet", "flutter_mane", "slither_wing",
		"sandy_shocks", "roaring_moon", "walking_wake", "gouging_fire", "raging_bolt",
	]:
		return true
	var sd := get_species_data(key)
	return bool(sd.get("is_ancient_paradox", false))


func is_static_apex_caught(species_id: String) -> bool:
	var key := species_id.strip_edges().to_lower()
	return bool(caught_static_apexes.get(key, false))


func mark_static_apex_caught(species_id: String, auto_save: bool = false) -> void:
	var key := species_id.strip_edges().to_lower()
	if key.is_empty():
		return
	caught_static_apexes[key] = true
	if auto_save:
		save_game()


func is_shadow_species(species_id: String) -> bool:
	return ExclusiveAnomaliesDB.is_shadow_species(species_id)


func mark_corrupted_rift_boss_defeated(species_id: String, auto_save: bool = false) -> void:
	var key := species_id.strip_edges().to_lower()
	if key.is_empty():
		return
	defeated_corrupted_rift_bosses[key] = true
	if auto_save:
		save_game()


func is_corrupted_rift_boss_defeated(species_id: String) -> bool:
	var key := species_id.strip_edges().to_lower()
	return bool(defeated_corrupted_rift_bosses.get(key, false))


func has_defeated_any_corrupted_rift_boss() -> bool:
	for k in defeated_corrupted_rift_bosses.keys():
		if bool(defeated_corrupted_rift_bosses[k]):
			return true
	return false


func roll_ancient_paradox_wild_drop(species_id: String, roll_override: float = -1.0, auto_save: bool = false) -> Dictionary:
	## Rare 10% wild drop of Booster Energy when defeating or capturing any Ancient Paradox Pokémon!
	if not is_ancient_paradox(species_id):
		return { "dropped": false }
	var r: float = roll_override if roll_override >= 0.0 else randf()
	if r < 0.10:
		add_item("booster_energy", 1, auto_save)
		return { "dropped": true, "item_id": "booster_energy", "qty": 1 }
	return { "dropped": false }


func is_ultra_beast(species_id: String) -> bool:
	var key := species_id.strip_edges().to_lower()
	if key.is_empty():
		return false
	if key in ["nihilego", "buzzwole", "pheromosa", "xurkitree", "celesteela", "kartana", "guzzlord", "poipole", "naganadel", "stakataka", "blacephalon"]:
		return true
	var sd := get_species_data(key)
	return bool(sd.get("is_ultra_beast", false))


func get_side_story_step(story_id: String) -> int:
	var key := story_id.strip_edges().to_lower()
	return clampi(int(side_story_progress.get(key, 0)), 0, 4)


func set_side_story_step(story_id: String, step: int, auto_save: bool = false) -> int:
	var key := story_id.strip_edges().to_lower()
	if key.is_empty():
		return 0
	var clamped: int = clampi(step, 0, 4)
	side_story_progress[key] = clamped
	if auto_save:
		save_game()
	return clamped


func get_accord_fusion_seal_count() -> int:
	var seal_flags: int = 0
	for fk in flags.keys():
		if str(fk).strip_edges().to_lower().begins_with("accord_seal_") and bool(flags.get(fk, false)):
			seal_flags += 1
	return maxi(seal_flags, defeated_triple_bosses.size())


func grant_accord_fusion_seal(seal_id: String = "accord_seal_kindle_tri", auto_save: bool = false) -> void:
	var sid := seal_id.strip_edges().to_lower()
	if not sid.begins_with("accord_seal_"):
		sid = "accord_seal_" + sid
	flags[sid] = true
	if auto_save:
		save_game()


func gift_creature_to_party_or_box(mon: Dictionary, auto_save: bool = false) -> Dictionary:
	var copy_mon: Dictionary = mon.duplicate(true)
	var sp := str(copy_mon.get("species_id", "")).strip_edges().to_lower()
	var dest := "party"
	if party.size() < 6:
		party.append(copy_mon)
		dest = "party"
	else:
		var free_slot := find_first_empty_pc_slot(pc_active_box)
		copy_mon["pc_box"] = int(free_slot["box"])
		copy_mon["pc_slot"] = int(free_slot["slot"])
		storage_box.append(copy_mon)
		dest = "amber_box"
		storage_box_changed.emit()
	if not sp.is_empty():
		mark_species_caught(sp, bool(copy_mon.get("is_shiny", false)), false)
	party_changed.emit()
	if auto_save:
		save_game()
	return { "ok": true, "destination": dest, "creature": copy_mon }


func mount_side_story_trophy_plaque(plaque_id: String, title: String, species_id: String = "guzzlord", auto_save: bool = false) -> Dictionary:
	var pid := plaque_id.strip_edges().to_lower()
	if pid.is_empty():
		return {}
	var mounted_list: Array = side_story_meta.get("mounted_side_story_plaques", []) as Array
	if not mounted_list.has(pid):
		mounted_list.append(pid)
	side_story_meta["mounted_side_story_plaques"] = mounted_list
	var plaque := {
		"catalog_id": pid,
		"species_id": species_id.strip_edges().to_lower(),
		"variant": "SIDE_STORY",
		"title": title,
		"plaque": title.to_upper(),
		"status": "completed",
		"unlocked_at": int(Time.get_unix_time_from_system()),
	}
	anomaly_trophies[pid] = plaque
	anomaly_trophy_unlocked.emit(pid, plaque.duplicate(true))
	if auto_save:
		save_game()
	return plaque.duplicate(true)


func is_side_story_plaque_mounted(plaque_id: String) -> bool:
	var pid := plaque_id.strip_edges().to_lower()
	var mounted_list: Array = side_story_meta.get("mounted_side_story_plaques", []) as Array
	if mounted_list.has(pid) or anomaly_trophies.has(pid):
		return true
	if side_story_plaque_records.has(pid) and bool((side_story_plaque_records[pid] as Dictionary).get("cleared", false)):
		return true
	if pid == "plaque_side_fractured_sky" and side_story_plaque_records.has("fractured_sky"):
		return bool((side_story_plaque_records["fractured_sky"] as Dictionary).get("cleared", false))
	if pid == "plaque_side_echoes_of_the_accord" and side_story_plaque_records.has("echoes_of_the_accord"):
		return bool((side_story_plaque_records["echoes_of_the_accord"] as Dictionary).get("cleared", false))
	return false


func record_side_story_plaque(
	story_id: String,
	plaque_title: String = "",
	species_id: String = "guzzlord",
	auto_save: bool = false
) -> Dictionary:
	var sk := story_id.strip_edges().to_lower()
	if sk.is_empty():
		return {}
	var party_ids: Array[String] = []
	for mon in party:
		if party_ids.size() >= 6:
			break
		if mon is Dictionary:
			var sid := str((mon as Dictionary).get("species_id", (mon as Dictionary).get("species", ""))).strip_edges().to_lower()
			party_ids.append(sid)
	var rec := {
		"cleared": true,
		"completion_timestamp_playtime_sec": playtime_seconds,
		"finishing_party_species": party_ids,
	}
	side_story_plaque_records[sk] = rec
	var pid := "plaque_side_%s" % sk
	var ptitle := plaque_title if not plaque_title.is_empty() else ("%s — COMPLETE" % sk.replace("_", " ").to_upper())
	mount_side_story_trophy_plaque(pid, ptitle, species_id, false)
	if auto_save:
		save_game()
	return rec.duplicate(true)


func get_side_story_plaque_record(story_id: String) -> Dictionary:
	var sk := story_id.strip_edges().to_lower()
	if side_story_plaque_records.has(sk) and side_story_plaque_records[sk] is Dictionary:
		return (side_story_plaque_records[sk] as Dictionary).duplicate(true)
	return {
		"cleared": false,
		"completion_timestamp_playtime_sec": 0.0,
		"finishing_party_species": [],
	}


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

	if not TrioSkills.can_learn(party[party_index], clean_move_id):
		return false
	if int(party[party_index].get("level", 1)) < move_training_level(clean_move_id):
		return false
	if resolved_cost.begins_with("tm_"):
		var manual: Dictionary = TM_CATALOG.get(resolved_cost, {})
		if manual.get("move_id", "") != clean_move_id or not can_member_learn_tm(party[party_index], resolved_cost):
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
		_record_learned_move_history(member, clean_move_id)
		party_move_learned.emit(party_index, clean_move_id, "")
	elif force_replace_slot >= 0 and force_replace_slot < moves.size():
		var replaced_direct := str(moves[force_replace_slot])
		moves[force_replace_slot] = clean_move_id
		member["moves"] = moves
		_record_learned_move_history(member, replaced_direct)
		_record_learned_move_history(member, clean_move_id)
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
		_record_learned_move_history(member, replaced_id)
		_record_learned_move_history(member, clean_move_id)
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
	if bool(member.get("is_egg", false)):
		return "is_egg"
	if not TrioSkills.can_learn(member, move_id):
		return "invalid"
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
	_record_learned_move_history(member, replaced_id)
	_record_learned_move_history(member, new_move_id)
	party_move_learned.emit(party_index, new_move_id, replaced_id)
	party_changed.emit()
	if auto_save:
		save_game()
	return true


func _apply_level_up_move_unlock(
	party_index: int,
	move_id: String,
	auto_save: bool = false,
	defer_visual_banner: bool = false
) -> Dictionary:
	## Modern Pokémon level-up move unlock:
	##  1. Always permanently adds move_id to learned_moves & learned_move_history.
	##  2. If active moves.size() < 4: auto-equips into next open slot -> "[Name] learned [Move]!"
	##  3. If active moves.size() == 4: keeps active 4 intact (no forced-forget popup) ->
	##     "[Name] learned [Move]! Swap it in anytime from the Summary screen."
	##  4. When defer_visual_banner == true (at an evolution level), holds the toast until evolution
	##     resolves so the notification always uses the newly evolved species name!
	if party_index < 0 or party_index >= party.size():
		return { "ok": false }
	var clean_id := move_id.strip_edges().to_lower()
	if clean_id.is_empty() or not MoveDatabase.has_move(clean_id):
		return { "ok": false }

	var member: Dictionary = party[party_index]
	if not (member.get("moves") is Array):
		member["moves"] = []
	var moves: Array = member["moves"] as Array

	var learned: Array = []
	for src in [member.get("learned_moves", []), member.get("learned_move_history", []), moves]:
		if src is Array:
			for m in (src as Array):
				var ms := str(m).strip_edges().to_lower()
				if not ms.is_empty() and not learned.has(ms):
					learned.append(ms)

	var already_known: bool = moves.has(clean_id) or learned.has(clean_id)
	if not learned.has(clean_id):
		learned.append(clean_id)
	member["learned_moves"] = learned.duplicate()
	member["learned_move_history"] = learned.duplicate()

	if moves.has(clean_id):
		return { "ok": false, "already_equipped": true }

	var mon_name := str(member.get("display_name", str(member.get("species_id", "Partner")).capitalize()))
	var mv_obj := MoveDatabase.get_move(clean_id)
	var mv_name := mv_obj.display_name if (mv_obj != null and not mv_obj.display_name.is_empty()) else clean_id.replace("_", " ").capitalize()

	var auto_equipped := false
	var banner_txt := ""
	if moves.size() < MAX_MOVES:
		moves.append(clean_id)
		member["moves"] = moves
		auto_equipped = true
		banner_txt = "%s learned %s!" % [mon_name, mv_name]
	else:
		if already_known:
			return { "ok": false, "already_learned": true }
		auto_equipped = false
		banner_txt = "%s learned %s! Swap it in anytime from the Summary screen." % [mon_name, mv_name]

	party[party_index] = member
	party_move_learned.emit(party_index, clean_id, "")
	if defer_visual_banner:
		var bucket: Array = (_deferred_evo_move_banners.get(party_index, []) as Array).duplicate()
		bucket.append({ "move_id": clean_id, "auto_equipped": auto_equipped })
		_deferred_evo_move_banners[party_index] = bucket
	else:
		last_move_learn_banners.append(banner_txt)
		if last_move_learn_banners.size() > 16:
			last_move_learn_banners.pop_front()
		move_learn_banner_requested.emit(party_index, clean_id, auto_equipped, banner_txt)
		_show_level_up_move_banner(banner_txt)
	party_changed.emit()
	if auto_save:
		save_game()
	return {
		"ok": true,
		"move_id": clean_id,
		"auto_equipped": auto_equipped,
		"banner_text": banner_txt,
		"deferred_for_evolution": defer_visual_banner,
	}


func flush_deferred_evolution_move_banners(party_index: int, _evolved: bool = true) -> Array[String]:
	## Flushes evolution-level move-learn toasts using the creature's finalized (evolved or kept) name!
	var emitted: Array[String] = []
	if not _deferred_evo_move_banners.has(party_index):
		return emitted
	var pending: Array = _deferred_evo_move_banners[party_index] as Array
	_deferred_evo_move_banners.erase(party_index)
	if party_index < 0 or party_index >= party.size() or pending.is_empty():
		return emitted
	var member: Dictionary = party[party_index]
	var mon_name := str(member.get("display_name", str(member.get("species_id", "Partner")).capitalize()))
	for entry in pending:
		if not (entry is Dictionary):
			continue
		var mv_id := str((entry as Dictionary).get("move_id", "")).strip_edges().to_lower()
		if mv_id.is_empty():
			continue
		var auto_eq := bool((entry as Dictionary).get("auto_equipped", false))
		var mv_obj := MoveDatabase.get_move(mv_id)
		var mv_name := mv_obj.display_name if (mv_obj != null and not mv_obj.display_name.is_empty()) else mv_id.replace("_", " ").capitalize()
		var banner_txt := ("%s learned %s!" % [mon_name, mv_name]) if auto_eq else ("%s learned %s! Swap it in anytime from the Summary screen." % [mon_name, mv_name])
		emitted.append(banner_txt)
		last_move_learn_banners.append(banner_txt)
		if last_move_learn_banners.size() > 16:
			last_move_learn_banners.pop_front()
		move_learn_banner_requested.emit(party_index, mv_id, auto_eq, banner_txt)
		_show_level_up_move_banner(banner_txt)
	return emitted


func set_evolution_ceremony_active(active: bool) -> void:
	if active:
		_evolution_ceremony_depth += 1
		if is_instance_valid(_move_banner_layer):
			_move_banner_layer.queue_free()
			_move_banner_layer = null
	else:
		_evolution_ceremony_depth = maxi(0, _evolution_ceremony_depth - 1)


func is_evolution_ceremony_active() -> bool:
	return _evolution_ceremony_depth > 0 or is_instance_valid(_active_evolution_popup)


func _show_level_up_move_banner(banner_text: String) -> void:
	if banner_text.is_empty() or not is_inside_tree():
		return
	if is_evolution_ceremony_active():
		return
	if DisplayServer.get_name() == "headless":
		return
	if is_instance_valid(_move_banner_layer):
		_move_banner_layer.queue_free()
		_move_banner_layer = null

	var layer := CanvasLayer.new()
	layer.name = "LevelUpMoveBannerLayer"
	layer.layer = 112
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	_move_banner_layer = layer

	var panel := PanelContainer.new()
	panel.name = "LevelUpMoveBanner"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_left = -172.0
	panel.offset_right = 172.0
	panel.offset_top = 4.0
	panel.offset_bottom = 20.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.068, 0.078, 0.112, 0.95)
	sb.border_color = Color(0.84, 0.65, 0.30, 0.96)
	sb.anti_aliasing = false
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	panel.add_theme_stylebox_override("panel", sb)
	layer.add_child(panel)

	var lbl := Label.new()
	lbl.name = "LevelUpMoveBannerLabel"
	lbl.text = banner_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var disp_f := BattleHUD.get_display_font()
	if disp_f != null:
		lbl.add_theme_font_override("font", disp_f)
	lbl.add_theme_font_size_override("font_size", 6)
	lbl.add_theme_color_override("font_color", Color(0.97, 0.94, 0.88))
	panel.add_child(lbl)

	panel.modulate.a = 0.0
	var tw := layer.create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.20)
	tw.tween_interval(3.2)
	tw.tween_property(panel, "modulate:a", 0.0, 0.30)
	tw.tween_callback(func() -> void:
		if is_instance_valid(layer):
			layer.queue_free()
		if _move_banner_layer == layer:
			_move_banner_layer = null
	)


func use_rare_candy(party_index: int, consume_bag_item: bool = true, auto_save: bool = true) -> Dictionary:
	## Levels up a party creature by 1 level (respecting level cap) and triggers level-up learnsets & evolution.
	if party_index < 0 or party_index >= party.size():
		return { "ok": false, "reason": "invalid_index" }
	if consume_bag_item and int(bag.get("rare_candy", 0)) <= 0:
		return { "ok": false, "reason": "no_item" }
	var mon: Dictionary = party[party_index]
	if bool(mon.get("is_egg", false)):
		return { "ok": false, "reason": "is_egg" }
	var cur_lv: int = clampi(int(mon.get("level", 1)), 1, MAX_LEVEL)
	var eff_cap: int = clampi(get_current_level_cap(), 1, MAX_LEVEL)
	if cur_lv >= MAX_LEVEL or cur_lv >= eff_cap:
		return { "ok": false, "reason": "level_cap_reached", "level_cap": eff_cap }

	var exp_needed: int = maxi(1, get_exp_for_next_level(cur_lv) - maxi(0, int(mon.get("exp", 0))))
	var res := award_party_exp(party_index, exp_needed, false, true)
	if int(res.get("levels_gained", 0)) <= 0:
		return { "ok": false, "reason": "level_cap_reached" }
	if consume_bag_item:
		bag["rare_candy"] = maxi(0, int(bag.get("rare_candy", 0)) - 1)
		if int(bag["rare_candy"]) == 0:
			bag.erase("rare_candy")
	if auto_save:
		save_game()
	res["ok"] = true
	return res


func _queue_move_learn(party_index: int, move_id: String, _font: Font = null) -> void:
	## Delegates directly to non-intrusive modern learnset unlock (auto-equip if < 4, else add to learned_moves pool).
	_apply_level_up_move_unlock(party_index, move_id, true)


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
	if defer_post_battle_popups:
		return
	if _is_processing_move_learn or is_instance_valid(_active_move_popup):
		return
	if _active_evolution_popup != null and is_instance_valid(_active_evolution_popup):
		return

	if not _move_learn_queue.is_empty():
		_process_next_move_learn()
	elif not _pending_evolutions.is_empty():
		_show_next_evolution_popup()


func flush_deferred_post_battle_popups() -> void:
	defer_post_battle_popups = false
	_advance_pending_popups()


# ==============================================================================
# F. Evolution & Everstone
# ==============================================================================

func get_species_evolution_entry(species_id: String) -> Dictionary:
	var key := species_id.strip_edges().to_lower()
	if key == "poipole":
		return {
			"into": "naganadel",
			"display_name": "Naganadel",
			"level": 1,
			"required_move": "dragon_pulse",
		}
	if key == "cosmog":
		return {
			"into": "cosmoem",
			"display_name": "Cosmoem",
			"level": 43,
		}
	if key == "cosmoem":
		var is_night_c := TimeOfDayManager != null and TimeOfDayManager.get_phase_display_label().to_upper() == "NIGHT"
		return {
			"into": "lunala" if is_night_c else "solgaleo",
			"display_name": "Lunala" if is_night_c else "Solgaleo",
			"level": 53,
		}
	if key == "type_null":
		return {
			"into": "silvally",
			"display_name": "Silvally",
			"level": 1,
			"min_friendship": 220,
		}
	if key == "meltan":
		return {
			"into": "melmetal",
			"display_name": "Melmetal",
			"level": 45,
		}
	if SPECIES_EVOLUTIONS.has(key):
		return (SPECIES_EVOLUTIONS[key] as Dictionary).duplicate(true)
	if ported_species_db.has(key):
		var sp: Dictionary = ported_species_db[key] as Dictionary
		if sp.get("evolution") is Dictionary and not (sp["evolution"] as Dictionary).is_empty():
			return (sp["evolution"] as Dictionary).duplicate(true)
	return {}


func can_species_evolve(species_id: String) -> bool:
	var key := species_id.strip_edges().to_lower()
	if key.is_empty():
		return false
	if not get_species_evolution_entry(key).is_empty():
		return true
	if key == AmbreeEvolutionDB.BASE_SPECIES_ID:
		return true
	if key == "otterix" or key == "otteride":
		return true
	if OtterLineSpeciesDB.is_otter_line(key) and not OtterLineSpeciesDB.get_evolution_spec(key).is_empty():
		return true
	if TyranidSpeciesDB.is_tyranid(key) and not TyranidSpeciesDB.get_evolutions(key).is_empty():
		return true
	if CampBondingUI.FRIENDSHIP_EVOLUTIONS.has(key):
		return true
	for stone_k in EvolutionManager.STONE_EVOLUTIONS.keys():
		var tbl: Variant = EvolutionManager.STONE_EVOLUTIONS[stone_k]
		if tbl is Dictionary and (tbl as Dictionary).has(key):
			return true
	if ported_species_db.is_empty():
		PortedDexLoader.ensure_loaded()
	if ported_species_db.has(key):
		var sp: Dictionary = ported_species_db[key] as Dictionary
		var evs: Variant = sp.get("evolutions", sp.get("evolves_to", []))
		if evs is Array and not (evs as Array).is_empty():
			return true
	return false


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


func _member_knows_move(member: Dictionary, move_id: String) -> bool:
	var want := move_id.strip_edges().to_lower()
	if want.is_empty():
		return true
	var mvs: Variant = member.get("moves", [])
	if mvs is Array:
		for m in (mvs as Array):
			if str(m).strip_edges().to_lower() == want:
				return true
	return false


func get_member_evolution_entry(member: Dictionary, plate_override: String = "", context: Dictionary = {}) -> Dictionary:
	var sp_id := str(member.get("species_id", "")).strip_edges().to_lower()
	if sp_id == AmbreeEvolutionDB.BASE_SPECIES_ID:
		return AmbreeEvolutionDB.get_evolution_for_member(member, plate_override, context)
	if TyranidSpeciesDB.is_tyranid(sp_id):
		if not plate_override.strip_edges().is_empty():
			return TyranidSpeciesDB.get_item_evolution(sp_id, plate_override, int(member.get("level", 1)))
		var is_night := bool(context.get("is_night", TimeOfDayManager.get_phase_display_label().to_upper() == "NIGHT" if TimeOfDayManager != null else false))
		return TyranidSpeciesDB.get_level_evolution(member, is_night)
	if OtterLineSpeciesDB.is_otter_line(sp_id):
		return OtterLineSpeciesDB.get_level_evolution(member)
	return get_species_evolution_entry(sp_id)


func can_member_evolve_at_level(member: Dictionary, level_override: int = -1, context: Dictionary = {}) -> bool:
	var lv: int = level_override if level_override > 0 else int(member.get("level", 1))
	if bool(member.get("is_triple_fused", false)):
		return false
	if bool(member.get("is_fused", false)):
		return bool(get_pending_fusion_half_evolutions(member, lv, "")["can_evolve"])
	var sp_id := str(member.get("species_id", "")).strip_edges().to_lower()
	if sp_id == AmbreeEvolutionDB.BASE_SPECIES_ID:
		var ctx := context.duplicate()
		ctx["level"] = lv
		return not AmbreeEvolutionDB.get_evolution_for_member(member, "", ctx).is_empty()
	if TyranidSpeciesDB.is_tyranid(sp_id):
		var m_copy := member.duplicate()
		m_copy["level"] = lv
		var is_night := bool(context.get("is_night", TimeOfDayManager.get_phase_display_label().to_upper() == "NIGHT" if TimeOfDayManager != null else false))
		return not TyranidSpeciesDB.get_level_evolution(m_copy, is_night).is_empty()
	if OtterLineSpeciesDB.is_otter_line(sp_id):
		var m_ot := member.duplicate()
		m_ot["level"] = lv
		return not OtterLineSpeciesDB.get_level_evolution(m_ot).is_empty()
	var evo := get_species_evolution_entry(sp_id)
	if evo.is_empty():
		return false
	var req_mv := str(evo.get("required_move", "")).strip_edges().to_lower()
	if not req_mv.is_empty() and not _member_knows_move(member, req_mv):
		return false
	var min_fr := int(evo.get("min_friendship", 0))
	if min_fr > 0 and int(member.get("friendship", 0)) < min_fr:
		return false
	return lv >= int(evo.get("level", 999))


func resonate_manaphy_tide_pool(auto_add_to_party: bool = true) -> Dictionary:
	## Breeding/resonance event at Seaside Hollow Tide Pool: if the player owns/has Manaphy (#490),
	## resonates with the glowing tide pool to obtain Phione (#489)!
	var has_manaphy: bool = is_species_caught("manaphy")
	if not has_manaphy:
		for m in party:
			if m is Dictionary and str((m as Dictionary).get("species_id", "")).strip_edges().to_lower() == "manaphy":
				has_manaphy = true
				break
	if not has_manaphy:
		return { "ok": false, "reason": "manaphy_required" }
	var phione_mon := create_creature("phione", 20)
	var placed := "party"
	if auto_add_to_party:
		if party.size() < 6:
			party.append(phione_mon)
			party_changed.emit()
		else:
			add_creature_to_storage_box(phione_mon, true)
			placed = "box"
		mark_species_caught("phione")
	return { "ok": true, "species_id": "phione", "placed": placed, "creature": phione_mon }


func use_tyranid_evolution_item(party_index: int, item_id: String, auto_save: bool = true) -> Dictionary:
	## Applies an Operation Synapse evolution item (sky_stone, fire_stone, dusk_stone,
	## synapse_shard, deep_core_stone, shadow_mantle) to trigger branching Tyranid evolutions.
	if party_index < 0 or party_index >= party.size():
		return { "ok": false, "reason": "invalid_index" }
	var key := item_id.strip_edges().to_lower()
	if not TyranidSpeciesDB.is_tyranid_evolution_item(key):
		return { "ok": false, "reason": "invalid_item" }
	if int(bag.get(key, 0)) <= 0:
		return { "ok": false, "reason": "missing_item" }
	var member: Dictionary = party[party_index]
	if bool(member.get("is_egg", false)):
		return { "ok": false, "reason": "is_egg" }
	var sp_id := str(member.get("species_id", "")).strip_edges().to_lower()
	var lv := int(member.get("level", 1))
	var evo := TyranidSpeciesDB.get_item_evolution(sp_id, key, lv)
	if evo.is_empty():
		return { "ok": false, "reason": "incompatible_or_level_too_low" }
	remove_item(key, 1)
	return evolve_party_member(party_index, auto_save, true, "", str(evo.get("into", "")))


static func _clean_fusion_name_part(raw_name: String) -> String:
	var s := raw_name.strip_edges()
	var p_open := s.find("(")
	if p_open > 0:
		s = s.left(p_open).strip_edges()
	const FORM_WORDS: PackedStringArray = [
		" Single Strike", " Rapid Strike", " Dawn Wings", " Dusk Mane",
		" Ordinary", " Resolute", " Incarnate", " Therian",
		" Unbound", " Pirouette", " Complete", " Origin", " Crowned",
		" Normal", " Attack", " Defense", " Speed",
		" Mega X", " Mega Y", " Mega", " Land", " Sky", " Aria",
	]
	for fw in FORM_WORDS:
		if s.to_lower().ends_with(fw.to_lower()) and s.length() > fw.length() + 1:
			s = s.left(s.length() - fw.length()).strip_edges()
			break
	return s


static func _title_case_fusion_name(raw: String) -> String:
	var s := raw.strip_edges()
	if s.is_empty():
		return s
	var out := ""
	var cap_next := true
	for i in range(s.length()):
		var ch := s.substr(i, 1)
		if ch == " " or ch == "-":
			out += ch
			cap_next = true
		elif cap_next:
			out += ch.to_upper()
			cap_next = false
		else:
			out += ch
	return out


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

	var h_name := _clean_fusion_name_part(str(h_sp.get("display_name", h_key.capitalize())))
	var b_name := _clean_fusion_name_part(str(b_sp.get("display_name", b_key.capitalize())))
	var blended_name := ""
	var h_low := h_name.to_lower()
	var b_low := b_name.to_lower()
	var is_self_fusion: bool = (h_key == b_key)
	var shared_prefix := ""
	var h_words := h_name.split(" ", false)
	var b_words := b_name.split(" ", false)
	if not is_self_fusion and h_words.size() >= 2 and b_words.size() >= 2 and h_words[0].to_lower() == b_words[0].to_lower():
		shared_prefix = h_words[0] + " "
		h_name = " ".join(h_words.slice(1))
		b_name = " ".join(b_words.slice(1))
		h_low = h_name.to_lower()
		b_low = b_name.to_lower()
	if is_self_fusion:
		blended_name = "Apex " + h_name
	elif h_low != b_low and h_low.ends_with("breon") and b_low.ends_with("breon") and h_name.length() > 5 and b_name.length() > 5:
		var h_stem := h_name.left(h_name.length() - 5)
		var b_stem := b_name.left(b_name.length() - 5).to_lower()
		var tail_end := "n" if b_stem.ends_with("o") else ("on" if not b_stem.ends_with("a") else "eon")
		if b_stem.ends_with("a"):
			b_stem = b_stem.left(b_stem.length() - 1)
		blended_name = h_stem + b_stem + tail_end
	elif h_low != b_low and h_low.begins_with("regi") and b_low.begins_with("regi") and h_name.length() > 4 and b_name.length() > 4:
		var h_tail := h_name.substr(4).to_lower()
		var b_tail := b_name.substr(4).to_lower()
		var h_cut := maxi(2, int(ceil(float(h_tail.length()) * 0.5)))
		var b_cut := maxi(2, int(ceil(float(b_tail.length()) * 0.55)))
		blended_name = "Regi" + h_tail.left(h_cut) + b_tail.right(b_cut)
	else:
		var prefix_len := clampi(int(ceil(float(h_name.length()) * 0.5)), 2, maxi(2, h_name.length() - 1))
		var suffix_len := clampi(int(ceil(float(b_name.length()) * 0.5)), 2, maxi(2, b_name.length() - 1))
		var p_part := h_name.left(prefix_len)
		# Preserve clean English digraph onsets (e.g. Pyrodon + Garchomp -> Pyrochomp)
		var cut_idx := b_name.length() - suffix_len
		if cut_idx > 0 and cut_idx < b_name.length():
			var pair2 := b_name.substr(cut_idx - 1, 2).to_lower()
			if pair2 in ["ch", "sh", "th", "ph", "tr", "dr", "cr", "gr", "pr", "st", "sp", "fl", "bl", "cl", "gl", "pl"]:
				suffix_len += 1
		var s_part := b_name.right(suffix_len).to_lower()
		if not p_part.is_empty() and not s_part.is_empty():
			var p_last := p_part.right(1).to_lower()
			var s_first := s_part.left(1)
			if p_last == s_first:
				s_part = s_part.substr(1)
			elif p_last in ["a", "e", "i", "o", "u"] and s_first in ["a", "e", "i", "o", "u"] and s_part.length() >= 3 and not (s_part.substr(1, 1) in ["a", "e", "i", "o", "u"]):
				s_part = s_part.substr(1)
			elif p_last == "q" and s_first != "u":
				p_part = p_part.left(p_part.length() - 1)
		blended_name = p_part + s_part
		if h_low != b_low and (blended_name.to_lower() == h_low or blended_name.to_lower() == b_low):
			var alt_p := h_name.left(clampi(prefix_len, 3, maxi(3, h_name.length() - 2)))
			var alt_s := b_name.left(clampi(int(ceil(float(b_name.length()) * 0.5)), 3, b_name.length())).to_lower()
			blended_name = alt_p + alt_s
	if not shared_prefix.is_empty():
		blended_name = shared_prefix + blended_name
	blended_name = _title_case_fusion_name(blended_name)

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
		"is_self_fusion": is_self_fusion,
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
	auto_save: bool = true,
	inherit_body_ability: bool = false,
	chosen_sprite: String = ""
) -> Dictionary:
	if head_party_index == body_party_index:
		return { "ok": false, "reason": "same_member" }
	if head_party_index < 0 or head_party_index >= party.size() or body_party_index < 0 or body_party_index >= party.size():
		return { "ok": false, "reason": "invalid_index" }

	var head_mon: Dictionary = party[head_party_index].duplicate(true)
	var body_mon: Dictionary = party[body_party_index].duplicate(true)
	if bool(head_mon.get("is_egg", false)) or bool(body_mon.get("is_egg", false)):
		return { "ok": false, "reason": "cannot_fuse_egg" }
	if bool(head_mon.get("is_fused", false)) or bool(body_mon.get("is_fused", false)) or bool(head_mon.get("is_triple_fused", false)) or bool(body_mon.get("is_triple_fused", false)):
		return { "ok": false, "reason": "already_fused" }

	# Prevent silent loss or duplication of held items across Head & Body parents!
	var head_held := str(head_mon.get("held_item", "")).strip_edges().to_lower()
	var body_held := str(body_mon.get("held_item", "")).strip_edges().to_lower()
	var fused_held := head_held
	if fused_held.is_empty() and not body_held.is_empty():
		fused_held = body_held
	elif not head_held.is_empty() and not body_held.is_empty():
		add_item(body_held, 1, false)
	head_mon["held_item"] = ""
	body_mon["held_item"] = ""

	var fused := assemble_fusion(head_mon, body_mon, fused_held, variant, variant_index)
	# The caller chooses a parent, never an arbitrary ability ID.
	if inherit_body_ability and str(fused.get("anomaly_variant", "")).is_empty():
		var inherited := str(body_mon.get("ability", "")).strip_edges().to_lower()
		if not inherited.is_empty():
			fused["ability"] = inherited
	if not chosen_sprite.is_empty():
		_apply_sprite_key_to_member(fused, chosen_sprite)
	var h_key := str(fused.head_species_id)
	var b_key := str(fused.body_species_id)
	var is_shiny := bool(fused.is_shiny)
	var hi_idx := maxi(head_party_index, body_party_index)
	var lo_idx := mini(head_party_index, body_party_index)
	party.remove_at(hi_idx)
	party[lo_idx] = fused

	mark_fusion_registered(h_key, b_key, is_shiny, false)
	story_flags["total_fusions_created"] = int(story_flags.get("total_fusions_created", 0)) + 1
	EpochMedalManager.notify_event("first_splice", { "is_shiny": is_shiny })
	party_changed.emit()
	if auto_save:
		save_game()
	return { "ok": true, "party_index": lo_idx, "creature": fused }


# Both the League and the lab build full battle-ready partners. Only the lab
# consumes party slots, transfers held items and registers the result in the Dex.
func assemble_fusion(head_mon: Dictionary, body_mon: Dictionary, fused_held: String = "",
		variant: String = FusionSpriteBuilder.VARIANT_BADASS, variant_index: int = 0) -> Dictionary:
	var combined_hist: Array[String] = []
	for p_src in [head_mon, body_mon]:
		for hk in ["moves", "learned_move_history", "learned_moves"]:
			var arr_v: Variant = p_src.get(hk, [])
			if arr_v is Array:
				for mv_x in (arr_v as Array):
					var m_s := str(mv_x).strip_edges().to_lower()
					if not m_s.is_empty() and not combined_hist.has(m_s):
						combined_hist.append(m_s)

	var h_key := str(head_mon.get("species_id", "")).strip_edges().to_lower()
	var b_key := str(body_mon.get("species_id", "")).strip_edges().to_lower()
	var fused_level: int = clampi(int(round(float(int(head_mon.get("level", 1)) + int(body_mon.get("level", 1))) * 0.5)), 1, MAX_LEVEL)
	var calc := compute_fusion_stats(h_key, b_key, fused_level, head_mon, body_mon)
	var is_shiny := bool(head_mon.get("is_shiny", false)) or bool(body_mon.get("is_shiny", false))

	var norm_var := FusionSpriteBuilder.normalize_variant(variant)
	var clean_vidx := maxi(0, variant_index)
	var pair_key := "%s.%s" % [h_key, b_key]
	var pref_key := get_preferred_species_sprite(pair_key)
	var init_sprite_key := pref_key
	if init_sprite_key.is_empty() or norm_var == FusionSpriteBuilder.VARIANT_REFERENCE or clean_vidx > 0:
		init_sprite_key = FusionSpriteBuilder.key_for_variant(h_key, b_key, norm_var, clean_vidx)

	var fused_ivs: Dictionary = {}
	var h_ivs_v: Variant = head_mon.get("ivs", null)
	var b_ivs_v: Variant = body_mon.get("ivs", null)
	if h_ivs_v is Dictionary or b_ivs_v is Dictionary:
		var h_ivs: Dictionary = (h_ivs_v as Dictionary) if (h_ivs_v is Dictionary) else {}
		var b_ivs: Dictionary = (b_ivs_v as Dictionary) if (b_ivs_v is Dictionary) else {}
		for iv_k in EV_STAT_KEYS:
			var hi := int(h_ivs.get(iv_k, -1))
			var bi := int(b_ivs.get(iv_k, -1))
			if hi >= 0 or bi >= 0:
				fused_ivs[iv_k] = clampi(maxi(hi, bi), 0, 31)
	var fused_ht: Array[String] = []
	for p_ht_src in [head_mon, body_mon]:
		var ht_v: Variant = p_ht_src.get("hyper_trained_stats", [])
		if ht_v is Array:
			for raw_ht in (ht_v as Array):
				var ht_s := str(raw_ht).strip_edges().to_lower()
				if EV_STAT_KEYS.has(ht_s) and not fused_ht.has(ht_s):
					fused_ht.append(ht_s)
	var fused_mint_ov := str(head_mon.get("nature_stat_override", "")).strip_edges().to_lower()
	if fused_mint_ov.is_empty():
		fused_mint_ov = str(body_mon.get("nature_stat_override", "")).strip_edges().to_lower()
	var fused_ball := str(head_mon.get("caught_ball_id", head_mon.get("caught_ball", ""))).strip_edges().to_lower()
	if fused_ball.is_empty():
		fused_ball = str(body_mon.get("caught_ball_id", body_mon.get("caught_ball", ""))).strip_edges().to_lower()

	var fused: Dictionary = {
		"species_id": str(calc["species_id"]),
		"display_name": str(calc["display_name"]),
		"is_nicknamed": false,
		"is_fused": true,
		"is_self_fusion": (h_key == b_key),
		"head_species_id": h_key,
		"body_species_id": b_key,
		"head_id": h_key,
		"body_id": b_key,
		"head_dex_id": int(calc["head_dex_id"]),
		"body_dex_id": int(calc["body_dex_id"]),
		"fusion_sprite_variant": norm_var,
		"fusion_sprite_index": clean_vidx,
		"sprite_alt_index": clean_vidx,
		"selected_sprite_key": init_sprite_key,
		"types": (calc["types"] as Array).duplicate(),
		"level": fused_level,
		"exp": 0,
		"nature": str(head_mon.get("nature", "hardy")),
		"nature_stat_override": fused_mint_ov,
		"base_stats": (calc["base_stats"] as Dictionary).duplicate(true),
		"moves": (calc["moves"] as Array).duplicate(),
		"learned_moves": combined_hist.duplicate(),
		"learned_move_history": combined_hist,
		"evs": _ensure_member_evs(head_mon).duplicate(true),
		"friendship": maxi(int(head_mon.get("friendship", 70)), int(body_mon.get("friendship", 70))),
		"held_item": fused_held,
		"status": "",
		"ability": str(calc["ability"]),
		"is_shiny": is_shiny,
		"anomaly_variant": AnomalyVariantDB.resolve_fusion_variant(head_mon, body_mon),
		"purified_eclipse": bool(head_mon.get("purified_eclipse", false)) or bool(body_mon.get("purified_eclipse", false)),
		"origin_zone": str(head_mon.get("origin_zone", current_zone_id)),
		"move_cooldowns": {},
		"original_head_snapshot": head_mon,
		"original_body_snapshot": body_mon,
	}
	if not fused_ivs.is_empty():
		fused["ivs"] = fused_ivs
	if not fused_ht.is_empty():
		fused["hyper_trained_stats"] = fused_ht
	if not fused_ball.is_empty():
		fused["caught_ball_id"] = PokeBallDatabase.normalize_ball_id(fused_ball)
	# Preserve Anomaly signature move eligibility & armor ability on fused Anomaly Variants!
	var fused_anom := str(fused.get("anomaly_variant", ""))
	if not fused_anom.is_empty():
		var f_moves: Array = (fused["moves"] as Array).duplicate() if fused.get("moves") is Array else []
		var f_learned: Array = combined_hist.duplicate()
		var sig_mvs := AnomalyVariantDB.get_signature_moves(fused_anom)
		for sm in sig_mvs:
			if not f_learned.has(sm):
				f_learned.append(sm)
		if not sig_mvs.is_empty() and not f_moves.has(sig_mvs[0]):
			if f_moves.size() < 4:
				f_moves.append(sig_mvs[0])
			else:
				f_moves[0] = sig_mvs[0]
		fused["moves"] = f_moves
		fused["learned_moves"] = f_learned
		fused["learned_move_history"] = f_learned.duplicate()
		var ab_ov := AnomalyVariantDB.get_ability_override(fused_anom)
		if not ab_ov.is_empty():
			fused["ability"] = ab_ov
	_recalculate_member_stats(fused)
	fused["hp"] = int(fused.get("max_hp", 20))
	return fused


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
	member["sprite_alt_index"] = ni
	member["selected_sprite_key"] = FusionSpriteBuilder.key_for_variant(member.head_species_id, member.body_species_id, nv, ni)
	party_changed.emit()
	if auto_save:
		save_game()
	return true


func set_creature_sprite_alt_index(
	index: int,
	alt_index: int,
	from_box: bool = false,
	auto_save: bool = false
) -> int:
	var target_list: Array = storage_box if from_box else party
	if index < 0 or index >= target_list.size():
		return -1
	var member: Dictionary = target_list[index]
	var wrapped := SpriteRegistry.set_creature_alt_index(member, alt_index)
	var sr_key := SpriteRegistry.resolve_creature_key(member)
	if SpriteRegistry.has_manifest_entry(sr_key):
		member["fusion_sprite_variant"] = FusionSpriteBuilder.VARIANT_BADASS
		member["selected_sprite_key"] = "if_alt:%d" % wrapped
	if not from_box:
		party_changed.emit()
	if auto_save:
		save_game()
	return wrapped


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
		member["selected_sprite_key"] = FusionSpriteBuilder.key_for_variant(member.head_species_id, member.body_species_id, nv, ni)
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
	member["sprite_alt_index"] = maxi(0, int(sk.get_slice(":", 1))) if sk.begins_with("if_alt:") else 0
	if bool(member.get("is_triple_fused", false)):
		if sk == "procedural_tricore":
			member["fusion_sprite_index"] = 0
		elif sk.begins_with("pack:"):
			member["fusion_sprite_index"] = 0
		elif sk.contains(":"):
			member["fusion_sprite_index"] = maxi(0, int(sk.get_slice(":", 1)))
	elif sk.begins_with("if_alt:"):
		member["fusion_sprite_variant"] = FusionSpriteBuilder.VARIANT_BADASS
		member["fusion_sprite_index"] = member["sprite_alt_index"]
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
	return (
		int(bag.get("amber_reverser", 0)) > 0
		or int(bag.get("dna_reverser", 0)) > 0
		or int(bag.get("helix_reverser", 0)) > 0
	)


func _refresh_fused_member_sprite_keys(member: Dictionary, new_head: String, new_body: String) -> void:
	var h_key := new_head.strip_edges().to_lower()
	var b_key := new_body.strip_edges().to_lower()
	member["is_self_fusion"] = (h_key == b_key)
	var preferred_var := FusionSpriteBuilder.normalize_variant(str(member.get("fusion_sprite_variant", FusionSpriteBuilder.VARIANT_BADASS)))
	var pair_key := "%s.%s" % [h_key, b_key]
	var pref_key := get_preferred_species_sprite(pair_key)
	member["fusion_sprite_variant"] = preferred_var
	if not pref_key.is_empty():
		member["selected_sprite_key"] = pref_key
		member["fusion_sprite_index"] = 0
		member["sprite_alt_index"] = 0
	elif SpriteRegistry.has_manifest_entry(pair_key):
		var alt_cnt := maxi(1, SpriteRegistry.get_alt_count(pair_key))
		var clean_idx := clampi(int(member.get("sprite_alt_index", 0)), 0, alt_cnt - 1)
		member["fusion_sprite_index"] = clean_idx
		member["sprite_alt_index"] = clean_idx
		member["selected_sprite_key"] = "if_alt:%d" % clean_idx
	else:
		var var_paths := PortedDexLoader.resolve_fusion_variant_paths(h_key, b_key, preferred_var)
		var clean_idx := clampi(int(member.get("fusion_sprite_index", 0)), 0, maxi(0, var_paths.size() - 1))
		member["fusion_sprite_index"] = clean_idx
		member["sprite_alt_index"] = clean_idx
		member["selected_sprite_key"] = "%s:%d" % [preferred_var, clean_idx]


func reverse_party_fusion(party_index: int, free_at_lab: bool = false, auto_save: bool = true) -> Dictionary:
	if not can_reverse_party_fusion(party_index, free_at_lab):
		return { "ok": false, "reason": "no_reverser_or_not_fused" }

	var member: Dictionary = party[party_index]
	var old_head := str(member.get("head_species_id", member.get("head_id", ""))).strip_edges().to_lower()
	var old_body := str(member.get("body_species_id", member.get("body_id", ""))).strip_edges().to_lower()
	if old_head.is_empty() or old_body.is_empty():
		return { "ok": false, "reason": "missing_halves" }

	if not free_at_lab:
		var item_key := "amber_reverser"
		if int(bag.get("amber_reverser", 0)) > 0:
			item_key = "amber_reverser"
		elif int(bag.get("dna_reverser", 0)) > 0:
			item_key = "dna_reverser"
		else:
			item_key = "helix_reverser"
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
	member["sprite_alt_index"] = 0
	_refresh_fused_member_sprite_keys(member, new_head, new_body)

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
	var orig_head_sp := str(head_mon.get("species_id", "")).strip_edges().to_lower()
	head_mon["species_id"] = head_sp
	head_mon["is_fused"] = false
	head_mon["is_triple_fused"] = false
	for fk in ["head_species_id", "body_species_id", "head_id", "body_id", "is_self_fusion", "original_head_snapshot", "original_body_snapshot", "fusion_sprite_variant", "fusion_sprite_index"]:
		head_mon.erase(fk)
	if head_sp != orig_head_sp or not (head_mon.get("base_stats") is Dictionary) or (head_mon.get("base_stats") as Dictionary).is_empty():
		var h_meta := get_species_data(head_sp)
		if not h_meta.is_empty():
			if h_meta.get("base_stats") is Dictionary:
				head_mon["base_stats"] = (h_meta["base_stats"] as Dictionary).duplicate(true)
			if h_meta.get("types") is Array and not (h_meta["types"] as Array).is_empty():
				head_mon["types"] = (h_meta["types"] as Array).duplicate()
			if not bool(head_mon.get("is_nicknamed", false)):
				head_mon["display_name"] = str(h_meta.get("display_name", head_sp.capitalize()))
		if head_sp != orig_head_sp:
			var evolved_h_ab := resolve_evolved_ability(head_mon, orig_head_sp, head_sp)
			if not evolved_h_ab.is_empty():
				head_mon["ability"] = evolved_h_ab
				head_mon["ability_id"] = evolved_h_ab
			head_mon["selected_sprite_key"] = get_preferred_species_sprite(head_sp)
	head_mon["level"] = maxi(int(head_mon.get("level", 1)), fused_lvl)
	head_mon["exp"] = int(head_mon.get("exp", 0)) + split_exp
	head_mon["held_item"] = str(fused.get("held_item", "")).strip_edges().to_lower()
	if fused.get("evs") is Dictionary and not (fused["evs"] as Dictionary).is_empty():
		head_mon["evs"] = (fused["evs"] as Dictionary).duplicate(true)
	if fused.get("hyper_trained_stats") is Array and not (fused["hyper_trained_stats"] as Array).is_empty():
		head_mon["hyper_trained_stats"] = (fused["hyper_trained_stats"] as Array).duplicate(true)
		if head_mon.get("ivs") is Dictionary:
			var h_ivs: Dictionary = head_mon["ivs"] as Dictionary
			for htk in (head_mon["hyper_trained_stats"] as Array):
				h_ivs[str(htk)] = 31
			head_mon["ivs"] = h_ivs
	if not str(fused.get("nature_stat_override", "")).strip_edges().is_empty():
		head_mon["nature_stat_override"] = str(fused.get("nature_stat_override", "")).strip_edges().to_lower()
	head_mon["friendship"] = maxi(int(head_mon.get("friendship", 70)), int(fused.get("friendship", 70)))
	_recalculate_member_stats(head_mon)
	head_mon["hp"] = mini(int(head_mon.get("max_hp", 20)), maxi(1, int(fused.get("hp", int(head_mon.get("max_hp", 20))))))

	var body_mon: Dictionary = {}
	if fused.get("original_body_snapshot") is Dictionary and not (fused["original_body_snapshot"] as Dictionary).is_empty():
		body_mon = (fused["original_body_snapshot"] as Dictionary).duplicate(true)
	else:
		body_mon = create_creature(body_sp, fused_lvl)
	var orig_body_sp := str(body_mon.get("species_id", "")).strip_edges().to_lower()
	body_mon["species_id"] = body_sp
	body_mon["is_fused"] = false
	body_mon["is_triple_fused"] = false
	for fk2 in ["head_species_id", "body_species_id", "head_id", "body_id", "is_self_fusion", "original_head_snapshot", "original_body_snapshot", "fusion_sprite_variant", "fusion_sprite_index"]:
		body_mon.erase(fk2)
	if body_sp != orig_body_sp or not (body_mon.get("base_stats") is Dictionary) or (body_mon.get("base_stats") as Dictionary).is_empty():
		var b_meta := get_species_data(body_sp)
		if not b_meta.is_empty():
			if b_meta.get("base_stats") is Dictionary:
				body_mon["base_stats"] = (b_meta["base_stats"] as Dictionary).duplicate(true)
			if b_meta.get("types") is Array and not (b_meta["types"] as Array).is_empty():
				body_mon["types"] = (b_meta["types"] as Array).duplicate()
			if not bool(body_mon.get("is_nicknamed", false)):
				body_mon["display_name"] = str(b_meta.get("display_name", body_sp.capitalize()))
		if body_sp != orig_body_sp:
			var evolved_b_ab := resolve_evolved_ability(body_mon, orig_body_sp, body_sp)
			if not evolved_b_ab.is_empty():
				body_mon["ability"] = evolved_b_ab
				body_mon["ability_id"] = evolved_b_ab
			body_mon["selected_sprite_key"] = get_preferred_species_sprite(body_sp)
	body_mon["level"] = maxi(int(body_mon.get("level", 1)), fused_lvl)
	body_mon["exp"] = int(body_mon.get("exp", 0)) + split_exp
	body_mon["held_item"] = ""
	body_mon["friendship"] = maxi(int(body_mon.get("friendship", 70)), int(fused.get("friendship", 70)))
	_recalculate_member_stats(body_mon)
	body_mon["hp"] = int(body_mon.get("max_hp", 20))

	party[party_index] = head_mon
	var body_dest := "party"
	if party.size() < MAX_PARTY_SIZE:
		party.append(body_mon)
	else:
		add_creature_to_storage_box(body_mon, true)
		body_dest = "storage_box"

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
	set_flag("has_tricore_splicer", true, false)
	if int(bag.get("tricore_splicer", 0)) <= 0:
		bag["tricore_splicer"] = 1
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
	var parent_bs_list: Array[Dictionary] = []
	var parent_type_lists: Array[Array] = []
	var move_pool: Array[String] = []
	var ability_pool: Array[String] = []

	for i in range(3):
		var sp_id := canonical_sp[i]
		var pm := aligned_parents[i]
		var sp_data := get_species_data(sp_id)
		var bs: Dictionary = (pm.get("base_stats", sp_data.get("base_stats", default_bs)) as Dictionary)
		parent_bs_list.append(bs)

		var p_types: Array = (pm.get("types", sp_data.get("types", ["Normal"])) as Array)
		parent_type_lists.append(p_types)

		var p_moves: Array = pm.get("moves", get_default_moves_for_level(sp_id, level)) as Array
		for mv in p_moves:
			var m_id := str(mv).strip_edges().to_lower()
			if not m_id.is_empty() and MoveDatabase.has_move(m_id) and move_training_level(m_id) <= level and not move_pool.has(m_id):
				move_pool.append(m_id)
		for ls_mv in get_default_moves_for_level(sp_id, level):
			var m_id := str(ls_mv).strip_edges().to_lower()
			if not m_id.is_empty() and MoveDatabase.has_move(m_id) and move_training_level(m_id) <= level and not move_pool.has(m_id):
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

	TrioSkills.add_choices(str(trio.trio_id), level, move_pool, ability_pool)

	# Standard 1-Slot Trio Fusion Math (Infinite Fusion 3-Way Weighted Dominance + BST Cap)
	var fused_base: Dictionary = FusionSystem.compute_trio_base_stats(
		parent_bs_list[0],
		parent_bs_list[1],
		parent_bs_list[2],
		FusionSystem.TRIO_BST_CAP
	)

	# Standard Trio Fusion Typing: strictly Dual-Type max (never triple-typed, preventing broken 8x weaknesses!)
	var reg_types: Array = trio.get("types", []) as Array
	var final_types: Array[String] = FusionSystem.resolve_trio_dual_types(
		parent_type_lists[0],
		parent_type_lists[1],
		parent_type_lists[2],
		reg_types
	)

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

	# Strictly gate every Triple Fusion recipe behind defeating its corresponding 3-Head Boss!
	var boss_fusion_id := TriCoreRegistry.resolve_triple_fusion_id(sp_ids)
	if boss_fusion_id.is_empty():
		boss_fusion_id = TriCoreRegistry.resolve_triple_fusion_id(str(calc.get("trio_id", "")))
	if not boss_fusion_id.is_empty() and not is_triple_fusion_unlocked(boss_fusion_id):
		var lock_hint := get_triple_boss_unlock_hint(boss_fusion_id)
		return {
			"ok": false,
			"locked": true,
			"fusion_id": boss_fusion_id,
			"unlock_hint": lock_hint,
			"reason": lock_hint,
		}

	var move_pool: Array = calc["move_pool"] as Array
	var ab_pool: Array = calc["ability_pool"] as Array

	var final_moves: Array[String] = []
	for raw_m in chosen_moves:
		var ms := str(raw_m).strip_edges().to_lower()
		if not ms.is_empty() and move_pool.has(ms) and not final_moves.has(ms):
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

	# Prevent silent loss or duplication of held items across all 3 Tri-Core parents!
	var tri_held := ""
	for oi in range(ordered_snaps.size()):
		var p_item := str(ordered_snaps[oi].get("held_item", "")).strip_edges().to_lower()
		if not p_item.is_empty():
			if tri_held.is_empty():
				tri_held = p_item
			else:
				add_item(p_item, 1, false)
		ordered_snaps[oi]["held_item"] = ""

	var ser_host_snap: Dictionary = _serialize_creature_dict(ordered_snaps[0])
	var ser_partners: Array[Dictionary] = [
		_serialize_creature_dict(ordered_snaps[1]),
		_serialize_creature_dict(ordered_snaps[2]),
	]
	var fused_ivs: Dictionary = (ordered_snaps[0].get("ivs", {}) as Dictionary).duplicate(true) if (ordered_snaps[0].get("ivs") is Dictionary) else {}
	var tri_mint_ov := str(ordered_snaps[0].get("nature_stat_override", "")).strip_edges().to_lower()
	var tri_ball := str(ordered_snaps[0].get("caught_ball_id", ordered_snaps[0].get("caught_ball", ""))).strip_edges().to_lower()
	var tri_ht: Array[String] = []
	if ordered_snaps[0].get("hyper_trained_stats") is Array:
		for raw_tht in (ordered_snaps[0]["hyper_trained_stats"] as Array):
			var tht_s := str(raw_tht).strip_edges().to_lower()
			if EV_STAT_KEYS.has(tht_s) and not tri_ht.has(tht_s):
				tri_ht.append(tht_s)
	var fused_form_id := "fossil_tricore_sovereign" if str(calc["trio_id"]) == "legendary_fossils" else ""

	var fused: Dictionary = {
		"species_id": str(calc["species_id"]),
		"current_form_id": fused_form_id,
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
		"nature_stat_override": tri_mint_ov,
		"base_stats": (calc["base_stats"] as Dictionary).duplicate(true),
		"moves": final_moves,
		"learned_moves": move_pool.duplicate(),
		"learned_move_history": move_pool.duplicate(),
		"ivs": fused_ivs,
		"evs": _ensure_member_evs(ordered_snaps[0]).duplicate(true),
		"friendship": int(ordered_snaps[0].get("friendship", 70)),
		"held_item": tri_held,
		"status": "",
		"ability": clean_ab,
		"is_shiny": any_shiny,
		"origin_zone": str(ordered_snaps[0].get("origin_zone", current_zone_id)),
		"move_cooldowns": {},
		"fused_partners_data": ser_partners,
		"original_host_snapshot": ser_host_snap,
		"original_parent_snapshots": [ser_host_snap.duplicate(true), ser_partners[0].duplicate(true), ser_partners[1].duplicate(true)],
	}
	if not tri_ht.is_empty():
		fused["hyper_trained_stats"] = tri_ht
	if not tri_ball.is_empty():
		fused["caught_ball_id"] = PokeBallDatabase.normalize_ball_id(tri_ball)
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
	var raw_partners: Array = (fused.get("fused_partners_data", []) as Array) if (fused.get("fused_partners_data") is Array) else []
	var raw_snaps: Array = (fused.get("original_parent_snapshots", []) as Array) if (fused.get("original_parent_snapshots") is Array) else []
	if t_ids.size() != 3 and raw_partners.size() != 2:
		return { "ok": false, "reason": "missing_triple_parents" }

	var fused_lvl: int = clampi(int(fused.get("level", 1)), 1, MAX_LEVEL)
	var fused_exp: int = maxi(0, int(fused.get("exp", 0)))
	var split_exp: int = int(floor(float(fused_exp) / 3.0))

	# Build canonical 3-slot source snapshots: [host, donor1, donor2] prioritizing fused_partners_data!
	var source_snaps: Array[Dictionary] = [{}, {}, {}]
	if fused.get("original_host_snapshot") is Dictionary and not (fused["original_host_snapshot"] as Dictionary).is_empty():
		source_snaps[0] = (fused["original_host_snapshot"] as Dictionary).duplicate(true)
	elif raw_snaps.size() >= 1 and raw_snaps[0] is Dictionary:
		source_snaps[0] = (raw_snaps[0] as Dictionary).duplicate(true)
	for di in range(2):
		if di < raw_partners.size() and raw_partners[di] is Dictionary and not (raw_partners[di] as Dictionary).is_empty():
			source_snaps[di + 1] = (raw_partners[di] as Dictionary).duplicate(true)
		elif (di + 1) < raw_snaps.size() and raw_snaps[di + 1] is Dictionary:
			source_snaps[di + 1] = (raw_snaps[di + 1] as Dictionary).duplicate(true)

	var restored_parents: Array[Dictionary] = []
	for i in range(3):
		var snap: Dictionary = source_snaps[i]
		var sp_id := str(snap.get("species_id", t_ids[i] if i < t_ids.size() else "")).strip_edges().to_lower()
		var parent_mon: Dictionary = snap.duplicate(true) if not snap.is_empty() else create_creature(sp_id, fused_lvl)
		if parent_mon.has("species_id"):
			parent_mon = _normalize_creature_dict(parent_mon)
		parent_mon["species_id"] = sp_id
		parent_mon["current_form_id"] = str(snap.get("current_form_id", "")).strip_edges().to_lower()
		parent_mon["is_fused"] = false
		parent_mon["is_triple_fused"] = false
		parent_mon.erase("triple_species_ids")
		parent_mon.erase("triple_trio_id")
		parent_mon.erase("original_parent_snapshots")
		parent_mon.erase("original_host_snapshot")
		parent_mon.erase("fused_partners_data")
		parent_mon.erase("fused_partner_data")
		parent_mon.erase("fusion_item_id")
		parent_mon.erase("fusion_swapped_moves")
		# Preserve original level (or raise if fused creature leveled above it), plus exact shiny/IVs/EVs/moves!
		var orig_lvl := int(snap.get("level", fused_lvl)) if not snap.is_empty() else fused_lvl
		parent_mon["level"] = maxi(orig_lvl, fused_lvl)
		parent_mon["exp"] = int(parent_mon.get("exp", 0)) + split_exp
		if snap.has("is_shiny"):
			parent_mon["is_shiny"] = bool(snap["is_shiny"])
		if snap.get("ivs") is Dictionary and not (snap["ivs"] as Dictionary).is_empty():
			parent_mon["ivs"] = (snap["ivs"] as Dictionary).duplicate(true)
		if snap.get("evs") is Dictionary and not (snap["evs"] as Dictionary).is_empty():
			parent_mon["evs"] = (snap["evs"] as Dictionary).duplicate(true)
		if snap.get("moves") is Array and not (snap["moves"] as Array).is_empty():
			parent_mon["moves"] = (snap["moves"] as Array).duplicate(true)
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
			add_creature_to_storage_box(restored_parents[i], true)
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
		"display_name": "Specimen Zero",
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
	# Multi-segment raid boss durability boost for March's Act 3 Climax Chimera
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
	var held_l := str(party[party_index].get("held_item", "")).strip_edges().to_lower()
	return held_l == "everstone" or held_l == "amber_anchor"


func resolve_evolved_ability(member: Dictionary, old_species_id: String, new_species_id: String) -> String:
	var cur_ab := str(member.get("ability", member.get("ability_id", ""))).strip_edges().to_lower()
	var anom_var := AnomalyVariantDB.resolve_effective_variant(member)
	if not anom_var.is_empty():
		var anom_ov := AnomalyVariantDB.get_ability_override(anom_var)
		if not anom_ov.is_empty():
			return anom_ov
	var new_sp := new_species_id.strip_edges().to_lower()
	if bool(member.get("hidden_ability_unlocked", false)):
		var new_ha := get_species_hidden_ability(new_sp)
		if not new_ha.is_empty():
			return new_ha
	var new_std := get_species_standard_abilities(new_sp)
	if new_std.is_empty():
		return cur_ab
	if not cur_ab.is_empty() and new_std.has(cur_ab):
		return cur_ab
	var old_std := get_species_standard_abilities(old_species_id.strip_edges().to_lower())
	var slot_idx := old_std.find(cur_ab) if not cur_ab.is_empty() else 0
	if slot_idx < 0:
		slot_idx = 0
	return new_std[mini(slot_idx, new_std.size() - 1)]


func evolve_party_member(
	party_index: int,
	auto_save: bool = true,
	ignore_everstone: bool = false,
	relic_species_filter: String = "",
	target_species_override: String = ""
) -> Dictionary:
	if party_index < 0 or party_index >= party.size():
		return { "ok": false, "reason": "invalid_index" }

	var member: Dictionary = party[party_index]
	if bool(member.get("is_egg", false)):
		return { "ok": false, "reason": "is_egg" }
	if bool(member.get("is_triple_fused", false)):
		return { "ok": false, "reason": "triple_fusion_locked" }
	if bool(member.get("is_fused", false)):
		return _evolve_fused_party_member(party_index, auto_save, ignore_everstone, relic_species_filter)

	var old_species_id: String = str(member.get("species_id", "")).to_lower()
	var evo: Dictionary = {}
	var clean_override := target_species_override.strip_edges().to_lower()
	if clean_override in ["cycadwing","resinmaw"] and party_index==0 and clean_override==load("res://scripts/expedition/journey.gd").growth_target():
		var regional := get_species_data(clean_override)
		if regional.is_empty():return {"ok": false,"reason":"missing_species"}
		evo = {"into":clean_override,"display_name":regional.get("display_name",clean_override.capitalize()),"base_stats":regional.get("base_stats",{})}
	elif old_species_id == AmbreeEvolutionDB.BASE_SPECIES_ID:
		if not clean_override.is_empty() and AmbreeEvolutionDB.is_ambree_evolution(clean_override):
			var ae := AmbreeEvolutionDB.get_entry(clean_override)
			evo = {
				"into": clean_override,
				"display_name": str(ae.get("display_name", clean_override.capitalize())),
				"base_stats": (ae.get("base_stats", {}) as Dictionary).duplicate(true),
				"signature_move": str(ae.get("move", "")),
			}
		else:
			evo = AmbreeEvolutionDB.get_evolution_for_member(member)
	elif TyranidSpeciesDB.is_tyranid(old_species_id):
		if not clean_override.is_empty() and TyranidSpeciesDB.is_tyranid(clean_override):
			var te := TyranidSpeciesDB.build_species_base_entry(clean_override)
			evo = {
				"into": clean_override,
				"display_name": str(te.get("display_name", clean_override.capitalize())),
				"base_stats": (te.get("base_stats", {}) as Dictionary).duplicate(true),
				"signature_move": TyranidSpeciesDB.get_signature_move(clean_override),
			}
		else:
			var is_night_now := (TimeOfDayManager != null and TimeOfDayManager.get_phase_display_label().to_upper() == "NIGHT")
			evo = TyranidSpeciesDB.get_level_evolution(member, is_night_now)
	elif OtterLineSpeciesDB.is_otter_line(old_species_id):
		evo = OtterLineSpeciesDB.get_level_evolution(member)
	else:
		evo = get_species_evolution_entry(old_species_id)
	if evo.is_empty():
		return { "ok": false, "reason": "cannot_evolve" }
	var req_mv := str(evo.get("required_move", "")).strip_edges().to_lower()
	if not req_mv.is_empty() and not _member_knows_move(member, req_mv):
		return { "ok": false, "reason": "missing_required_move", "required_move": req_mv }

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
	var resolved_evo_ab := resolve_evolved_ability(member, old_species_id, new_species_id)
	if not resolved_evo_ab.is_empty():
		member["ability"] = resolved_evo_ab
		member["ability_id"] = resolved_evo_ab

	if evo.has("base_stats"):
		member["base_stats"] = (evo["base_stats"] as Dictionary).duplicate(true)
	elif new_sp_data.has("base_stats"):
		member["base_stats"] = (new_sp_data["base_stats"] as Dictionary).duplicate(true)
	var stat_gains: Dictionary = _recalculate_member_stats(member)

	party_evolved.emit(party_index, old_species_id, new_species_id)
	mark_species_caught(new_species_id, bool(member.get("is_shiny", member.get("shiny", false))), false)
	party_changed.emit()

	# Flush any deferred evolution-level move-learn toasts now using the evolved species name!
	var learned_move_banners: Array[String] = flush_deferred_evolution_move_banners(party_index, true)
	# Check evolved species' learnset at current level (+ Ambree evolution signature STAB move!)
	var cur_level: int = int(member.get("level", 1))
	var new_moves := get_moves_learned_at_level(new_species_id, cur_level)
	var ambree_sig := AmbreeEvolutionDB.get_signature_move(new_species_id) if AmbreeEvolutionDB.is_ambree_evolution(new_species_id) else ""
	if not ambree_sig.is_empty() and not new_moves.has(ambree_sig):
		new_moves.insert(0, ambree_sig)
	var otter_sig := OtterLineSpeciesDB.get_signature_move(new_species_id) if OtterLineSpeciesDB.is_otter_line(new_species_id) else ""
	if not otter_sig.is_empty() and not new_moves.has(otter_sig):
		new_moves.insert(0, otter_sig)
	var unlocked_move_ids: Array[String] = []
	for move_id in new_moves:
		if not (member["moves"] as Array).has(move_id):
			var learn_res := _apply_level_up_move_unlock(party_index, move_id, true)
			if bool(learn_res.get("ok", false)):
				unlocked_move_ids.append(move_id)
				var b_txt := str(learn_res.get("banner_text", "")).strip_edges()
				if not b_txt.is_empty() and not learned_move_banners.has(b_txt):
					learned_move_banners.append(b_txt)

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
		"new_moves": unlocked_move_ids,
		"learned_move_banners": learned_move_banners,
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

	# Preserve chosen badass/reference preference across evolution, updating sprite keys & self-fusion flag cleanly
	member["fusion_sprite_index"] = 0
	member["sprite_alt_index"] = 0
	_refresh_fused_member_sprite_keys(member, new_head, new_body)
	var preferred_var := str(member.get("fusion_sprite_variant", FusionSpriteBuilder.VARIANT_BADASS))

	var stat_gains: Dictionary = _recalculate_member_stats(member)
	var is_shiny := bool(member.get("is_shiny", member.get("shiny", false)))

	if head_evolved:
		mark_species_caught(new_head, is_shiny, false)
	if body_evolved:
		mark_species_caught(new_body, is_shiny, false)
	mark_fusion_registered(new_head, new_body, is_shiny, false)

	party_evolved.emit(party_index, old_species_id, new_species_id)
	party_changed.emit()

	# Flush deferred move-learn banners using evolved fusion display name, then check evolved halves
	var learned_move_banners: Array[String] = flush_deferred_evolution_move_banners(party_index, true)
	# Check learnsets for every evolved half at current level
	var evolved_halves: Array[String] = []
	if head_evolved:
		evolved_halves.append(new_head)
	if body_evolved and not evolved_halves.has(new_body):
		evolved_halves.append(new_body)
	var unlocked_move_ids: Array[String] = []
	for evo_sp in evolved_halves:
		var new_moves := get_moves_learned_at_level(evo_sp, cur_level)
		for move_id in new_moves:
			if not (member["moves"] as Array).has(move_id):
				var learn_res := _apply_level_up_move_unlock(party_index, move_id, true)
				if bool(learn_res.get("ok", false)):
					unlocked_move_ids.append(move_id)
					var b_txt := str(learn_res.get("banner_text", "")).strip_edges()
					if not b_txt.is_empty() and not learned_move_banners.has(b_txt):
						learned_move_banners.append(b_txt)

	if auto_save:
		save_game()

	return {
		"ok": true,
		"is_fused": true,
		"head_evolved": head_evolved,
		"body_evolved": body_evolved,
		"old_head": old_head,
		"new_moves": unlocked_move_ids,
		"learned_move_banners": learned_move_banners,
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
	relic_species_filter: String = "",
	target_species_override: String = ""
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
		var clean_ov := target_species_override.strip_edges().to_lower()
		if not clean_ov.is_empty():
			next_sp = clean_ov
		else:
			var evo := get_member_evolution_entry(member)
			if evo.is_empty():
				return null
			next_sp = str(evo.get("into", "")).strip_edges().to_lower()
		if next_sp.is_empty():
			return null

	if not is_inside_tree():
		evolve_party_member(party_index, true, not allow_cancel, relic_species_filter, next_sp if sp_id == AmbreeEvolutionDB.BASE_SPECIES_ID else "")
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


func can_use_plate_on_ambree(party_index: int, plate_item_id: String) -> bool:
	if party_index < 0 or party_index >= party.size():
		return false
	var key := plate_item_id.strip_edges().to_lower()
	if not AmbreeEvolutionDB.is_ambree_direct_item(key) or int(bag.get(key, 0)) <= 0:
		return false
	var member: Dictionary = party[party_index]
	if bool(member.get("is_egg", false)):
		return false
	if bool(member.get("is_fused", false)):
		var h_id := str(member.get("head_species_id", member.get("head_id", ""))).strip_edges().to_lower()
		var b_id := str(member.get("body_species_id", member.get("body_id", ""))).strip_edges().to_lower()
		return h_id == AmbreeEvolutionDB.BASE_SPECIES_ID or b_id == AmbreeEvolutionDB.BASE_SPECIES_ID
	return str(member.get("species_id", "")).strip_edges().to_lower() == AmbreeEvolutionDB.BASE_SPECIES_ID


func use_plate_on_ambree(
	party_index: int,
	plate_item_id: String,
	fast_mode: bool = false,
	font: Font = null,
	auto_save: bool = true
) -> Dictionary:
	## Resonates an Arceus Elemental Plate (non-consuming) or Ambree Stone/Fossil/Core
	## with #494 Ambree, evolving it into its corresponding elemental lineage.
	if not can_use_plate_on_ambree(party_index, plate_item_id):
		return { "ok": false, "reason": "incompatible" }
	var key := plate_item_id.strip_edges().to_lower()
	var pev := AmbreeEvolutionDB.get_item_evolution(key)
	var target_sp := str(pev.get("species_id", "")).strip_edges().to_lower()
	if target_sp.is_empty():
		return { "ok": false, "reason": "unknown_plate" }
	var member: Dictionary = party[party_index]
	if bool(member.get("is_egg", false)):
		return { "ok": false, "reason": "is_egg" }
	if bool(member.get("is_fused", false)):
		var plan := EvolutionManager.evaluate_party_evolution(party_index, key)
		if not bool(plan.get("can_evolve", false)):
			return { "ok": false, "reason": "fusion_incompatible" }
		var cres := EvolutionManager.commit_evolution(plan, null, auto_save)
		return {
			"ok": bool(cres.get("ok", false)),
			"plate_id": key,
			"target_species_id": str(cres.get("final_species_id", target_sp)),
			"target_name": str(plan.get("new_name", target_sp.capitalize())),
			"commit": cres,
		}
	if not AmbreeEvolutionDB.is_non_consuming_item(key) and int(bag.get(key, 0)) > 0:
		bag[key] = maxi(0, int(bag[key]) - 1)
		if int(bag[key]) <= 0:
			bag.erase(key)
	var popup := start_evolution_ceremony(party_index, false, fast_mode, font, AmbreeEvolutionDB.BASE_SPECIES_ID, target_sp)
	if auto_save and popup == null:
		save_game()
	return {
		"ok": true,
		"popup": popup,
		"plate_id": key,
		"target_species_id": target_sp,
		"target_name": str(pev.get("display_name", target_sp.capitalize())),
		"signature_move": str(pev.get("move", "")),
	}


func has_ambree_in_party() -> bool:
	for raw_m in party:
		if not (raw_m is Dictionary):
			continue
		var m := raw_m as Dictionary
		if bool(m.get("is_egg", false)):
			continue
		if str(m.get("species_id", "")).strip_edges().to_lower() == AmbreeEvolutionDB.BASE_SPECIES_ID:
			return true
		if bool(m.get("is_fused", false)):
			if str(m.get("head_species_id", "")).strip_edges().to_lower() == AmbreeEvolutionDB.BASE_SPECIES_ID:
				return true
			if str(m.get("body_species_id", "")).strip_edges().to_lower() == AmbreeEvolutionDB.BASE_SPECIES_ID:
				return true
	return false


func _get_classic_stone_target(species_id: String, stone_item_id: String) -> String:
	var stone_map: Dictionary = CLASSIC_STONE_EVOLUTIONS.get(stone_item_id.strip_edges().to_lower(), {}) as Dictionary
	if stone_map.is_empty():
		return ""
	var target_sp := str(stone_map.get(species_id.strip_edges().to_lower(), "")).strip_edges().to_lower()
	if target_sp.is_empty() or not has_species(target_sp):
		return ""
	return target_sp


func can_use_evolution_relic(party_index: int, relic_item_id: String) -> bool:
	if party_index < 0 or party_index >= party.size():
		return false
	var key := relic_item_id.strip_edges().to_lower()
	if AmbreeEvolutionDB.is_ambree_direct_item(key) and can_use_plate_on_ambree(party_index, key):
		return true
	if AmbreeEvolutionDB.is_ambree_plate(key):
		return can_use_plate_on_ambree(party_index, key)
	if TyranidSpeciesDB.is_tyranid_evolution_item(key) and int(bag.get(key, 0)) > 0:
		var t_mem: Dictionary = party[party_index]
		if not bool(t_mem.get("is_egg", false)) and not bool(t_mem.get("is_fused", false)):
			var t_sp := str(t_mem.get("species_id", "")).strip_edges().to_lower()
			var t_lv := int(t_mem.get("level", 1))
			if not TyranidSpeciesDB.get_item_evolution(t_sp, key, t_lv).is_empty():
				return true
	if not EVOLUTION_RELICS.has(key) or int(bag.get(key, 0)) <= 0:
		return false
	var member: Dictionary = party[party_index]
	if bool(member.get("is_egg", false)):
		return false
	var sp_id := str(member.get("species_id", "")).strip_edges().to_lower()
	if not bool(member.get("is_fused", false)) and not _get_classic_stone_target(sp_id, key).is_empty():
		return true
	var req_sp := str((EVOLUTION_RELICS[key] as Dictionary).get("species_id", "")).strip_edges().to_lower()
	if req_sp.is_empty():
		return false
	if bool(member.get("is_fused", false)):
		return bool(get_pending_fusion_half_evolutions(member, int(member.get("level", 1)), req_sp)["can_evolve"])
	if get_species_evolution_entry(sp_id).is_empty():
		return false
	return req_sp == "*" or req_sp == sp_id


func use_evolution_relic(party_index: int, relic_item_id: String, fast_mode: bool = false, font: Font = null, auto_save: bool = true) -> Dictionary:
	var key := relic_item_id.strip_edges().to_lower()
	if AmbreeEvolutionDB.is_ambree_direct_item(key) and can_use_plate_on_ambree(party_index, key):
		return use_plate_on_ambree(party_index, key, fast_mode, font, auto_save)
	if AmbreeEvolutionDB.is_ambree_plate(key):
		return use_plate_on_ambree(party_index, key, fast_mode, font, auto_save)
	if TyranidSpeciesDB.is_tyranid_evolution_item(key) and party_index >= 0 and party_index < party.size() and int(bag.get(key, 0)) > 0:
		var t_mem: Dictionary = party[party_index]
		var t_sp := str(t_mem.get("species_id", "")).strip_edges().to_lower()
		var t_lv := int(t_mem.get("level", 1))
		if not bool(t_mem.get("is_egg", false)) and not bool(t_mem.get("is_fused", false)) and not TyranidSpeciesDB.get_item_evolution(t_sp, key, t_lv).is_empty():
			return use_tyranid_evolution_item(party_index, key, auto_save)
	if not can_use_evolution_relic(party_index, relic_item_id):
		return { "ok": false, "reason": "incompatible" }
	var member: Dictionary = party[party_index]
	var sp_id := str(member.get("species_id", "")).strip_edges().to_lower()
	var classic_target := _get_classic_stone_target(sp_id, key) if not bool(member.get("is_fused", false)) else ""
	var req_sp := str((EVOLUTION_RELICS[key] as Dictionary).get("species_id", "")).strip_edges().to_lower()
	bag[key] = maxi(0, int(bag.get(key, 0)) - 1)
	if int(bag[key]) == 0:
		bag.erase(key)
	if auto_save:
		save_game()
	var popup := start_evolution_ceremony(party_index, false, fast_mode, font, req_sp, classic_target)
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

func is_species_seen(species_id: String) -> bool:
	var key := species_id.strip_edges().to_lower()
	if key.is_empty():
		return false
	var entry: Dictionary = paleodex.get(key, {}) as Dictionary
	return bool(entry.get("seen", false)) or bool(entry.get("caught", false))


func is_species_caught(species_id: String) -> bool:
	var key := species_id.strip_edges().to_lower()
	if key.is_empty():
		return false
	var entry: Dictionary = paleodex.get(key, {}) as Dictionary
	return bool(entry.get("caught", false))


func is_species_registered(species_id: String) -> bool:
	## Returns true if the species (or an alternate form of it) is registered in the Paleodex
	## (seen or caught) or currently present in the active party or AmberBox storage.
	var key := species_id.strip_edges().to_lower()
	if key.is_empty():
		return true
	if is_species_seen(key) or is_species_caught(key):
		return true
	for arr in [party, storage_box]:
		for pm in arr:
			if pm is Dictionary:
				var pm_d: Dictionary = pm as Dictionary
				if bool(pm_d.get("is_egg", false)):
					continue
				var pid := str(pm_d.get("species_id", "")).strip_edges().to_lower()
				var base_id := str(pm_d.get("base_species_id", "")).strip_edges().to_lower()
				if pid == key or base_id == key or pid.begins_with(key + "_"):
					return true
	return false


func add_caught_creature(creature_data: Dictionary, auto_save: bool = true) -> Dictionary:
	var mon: Dictionary = _normalize_creature_dict(creature_data)
	var mon_uid := str(mon.get("uid", "")).strip_edges()
	if not mon_uid.is_empty() and _has_creature_uid(mon_uid):
		return {
			"ok": false,
			"reason": "duplicate_uid",
			"destination": "",
			"index": -1,
			"was_new_species": false,
			"granted_cosmic_meteorite": false,
			"granted_legendary_items": [],
		}
	var cap_sp_pre := str(mon.get("species_id", "")).strip_edges().to_lower()
	var is_mon_shiny := bool(mon.get("is_shiny", mon.get("shiny", false)))
	var was_new_species := not is_species_caught(cap_sp_pre)
	var was_new_shiny := is_mon_shiny and not bool(get_paleodex_entry(cap_sp_pre).get("shiny", false))
	var destination: String = ""
	var idx: int = -1

	if party.size() < MAX_PARTY_SIZE:
		idx = party.size()
		party.append(mon)
		destination = "party"
		party_changed.emit()
	else:
		var free_slot := find_first_empty_pc_slot(pc_active_box)
		mon["pc_box"] = int(free_slot["box"])
		mon["pc_slot"] = int(free_slot["slot"])
		idx = storage_box.size()
		storage_box.append(mon)
		destination = "storage_box"
		storage_box_changed.emit()

	var cap_sp := str(mon.get("species_id", ""))
	mark_species_caught(cap_sp, bool(mon.get("is_shiny", mon.get("shiny", false))), false)
	if OriginalLegendariesDB.is_original_legendary(cap_sp):
		unlock_original_legendary_plaque(cap_sp, false)
	var granted_legendary_items := LegendaryFormManager.grant_rewards_for_captured_species(cap_sp, self)
	var granted_meteorite := granted_legendary_items.has("cosmic_meteorite")
	creature_caught.emit(mon, destination)
	if auto_save:
		save_game()

	return {
		"ok": true,
		"destination": destination,
		"index": idx,
		"member": mon,
		"was_new_species": was_new_species,
		"was_new_shiny": was_new_shiny,
		"granted_cosmic_meteorite": granted_meteorite,
		"granted_legendary_items": granted_legendary_items,
	}


func _get_camp_creature_key(mon: Dictionary) -> String:
	var uid := str(mon.get("uid", "")).strip_edges()
	if not uid.is_empty():
		return uid
	return "%s_%d" % [str(mon.get("species_id", "mon")).to_lower(), int(mon.get("level", 1))]


func get_camp_bond_cooldown(action_id: String, mon: Dictionary) -> float:
	var k := "%s:%s" % [action_id.strip_edges().to_lower(), _get_camp_creature_key(mon)]
	return maxf(0.0, float(camp_bond_cooldowns.get(k, 0.0)))


func start_camp_bond_cooldown(action_id: String, mon: Dictionary, duration_sec: float = CAMP_BOND_COOLDOWN_DURATION) -> void:
	var k := "%s:%s" % [action_id.strip_edges().to_lower(), _get_camp_creature_key(mon)]
	camp_bond_cooldowns[k] = maxf(1.0, duration_sec)


func tick_campfire_cooldowns(delta: float) -> void:
	if camp_rest_cooldown_sec > 0.0:
		camp_rest_cooldown_sec = maxf(0.0, camp_rest_cooldown_sec - delta)
	if camp_stew_cooldown_sec > 0.0:
		camp_stew_cooldown_sec = maxf(0.0, camp_stew_cooldown_sec - delta)
	if not camp_bond_cooldowns.is_empty():
		var expired: Array[String] = []
		for raw_k in camp_bond_cooldowns.keys():
			var rem: float = maxf(0.0, float(camp_bond_cooldowns[raw_k]) - delta)
			if rem <= 0.0:
				expired.append(str(raw_k))
			else:
				camp_bond_cooldowns[raw_k] = rem
		for ek in expired:
			camp_bond_cooldowns.erase(ek)


func reduce_campfire_cooldowns_on_battle_win(amount_sec: float = CAMP_BATTLE_WIN_COOLDOWN_REDUCTION) -> void:
	tick_campfire_cooldowns(amount_sec)


func reset_campfire_cooldowns() -> void:
	camp_rest_cooldown_sec = 0.0
	camp_stew_cooldown_sec = 0.0
	camp_bond_cooldowns.clear()


func _would_leave_zero_healthy_battlers(party_index: int, incoming_mon: Dictionary = {}) -> bool:
	if party_index < 0 or party_index >= party.size():
		return false
	var current_healthy := 0
	for m in party:
		if m is Dictionary and not bool((m as Dictionary).get("is_egg", false)) and int((m as Dictionary).get("hp", 0)) > 0:
			current_healthy += 1
	if current_healthy <= 0:
		return false
	if not incoming_mon.is_empty() and not bool(incoming_mon.get("is_egg", false)) and int(incoming_mon.get("hp", 0)) > 0:
		return false
	var remaining_healthy := 0
	for i in range(party.size()):
		if i == party_index:
			continue
		var m := party[i]
		if m is Dictionary and not bool((m as Dictionary).get("is_egg", false)) and int((m as Dictionary).get("hp", 0)) > 0:
			remaining_healthy += 1
	return remaining_healthy <= 0


func deposit_party_member(party_index: int, auto_save: bool = true) -> bool:
	if party.size() <= 1:
		return false
	if party_index < 0 or party_index >= party.size():
		return false
	# Prevent soft-locking the player with an Egg-only or 0-healthy-battler party
	if not bool(party[party_index].get("is_egg", false)):
		var other_non_eggs := 0
		for i in range(party.size()):
			if i != party_index and not bool(party[i].get("is_egg", false)):
				other_non_eggs += 1
		if other_non_eggs <= 0:
			return false
	if _would_leave_zero_healthy_battlers(party_index):
		return false
	var member: Dictionary = (party[party_index] as Dictionary).duplicate(true)
	var free_slot := find_first_empty_pc_slot(pc_active_box)
	member["pc_box"] = int(free_slot["box"])
	member["pc_slot"] = int(free_slot["slot"])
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
	member.erase("pc_box")
	member.erase("pc_slot")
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
	if _would_leave_zero_healthy_battlers(party_index, box_mon):
		return false
	var kept_b := int(box_mon.get("pc_box", -1))
	var kept_s := int(box_mon.get("pc_slot", -1))
	if kept_b >= 0 and kept_b < PC_BOX_COUNT and kept_s >= 0 and kept_s < PC_BOX_SLOTS:
		party_mon["pc_box"] = kept_b
		party_mon["pc_slot"] = kept_s
	box_mon.erase("pc_box")
	box_mon.erase("pc_slot")
	party[party_index] = box_mon
	storage_box[box_index] = party_mon
	party_changed.emit()
	storage_box_changed.emit()
	if auto_save:
		save_game()
	return true


# --- Authentic Pokemon 16-Box Sparse PC Storage API ---

func ensure_pc_box_layout() -> void:
	while pc_box_names.size() < PC_BOX_COUNT:
		pc_box_names.append("BOX %d" % (pc_box_names.size() + 1))
	if pc_box_names.size() > PC_BOX_COUNT:
		pc_box_names.resize(PC_BOX_COUNT)
	for bi in range(PC_BOX_COUNT):
		if str(pc_box_names[bi]).strip_edges().is_empty():
			pc_box_names[bi] = "BOX %d" % (bi + 1)
	while pc_box_wallpapers.size() < PC_BOX_COUNT:
		pc_box_wallpapers.append(pc_box_wallpapers.size() % PC_WALLPAPER_COUNT)
	if pc_box_wallpapers.size() > PC_BOX_COUNT:
		pc_box_wallpapers.resize(PC_BOX_COUNT)
	pc_active_box = clampi(pc_active_box, 0, PC_BOX_COUNT - 1)

	var occupied: Dictionary = {}
	var unassigned: Array[int] = []
	for i in range(storage_box.size()):
		if not (storage_box[i] is Dictionary):
			continue
		var m: Dictionary = storage_box[i]
		var b := int(m.get("pc_box", -1))
		var s := int(m.get("pc_slot", -1))
		if b >= 0 and b < PC_BOX_COUNT and s >= 0 and s < PC_BOX_SLOTS:
			var key := b * PC_BOX_SLOTS + s
			if not occupied.has(key):
				occupied[key] = i
				continue
		unassigned.append(i)

	var scan_idx := 0
	for ui in unassigned:
		while occupied.has(scan_idx) and scan_idx < PC_BOX_COUNT * PC_BOX_SLOTS:
			scan_idx += 1
		if scan_idx >= PC_BOX_COUNT * PC_BOX_SLOTS:
			break
		var target_b := int(floor(float(scan_idx) / float(PC_BOX_SLOTS)))
		var target_s := scan_idx % PC_BOX_SLOTS
		storage_box[ui]["pc_box"] = target_b
		storage_box[ui]["pc_slot"] = target_s
		occupied[scan_idx] = ui
		scan_idx += 1


func get_pc_box_name(box_idx: int) -> String:
	ensure_pc_box_layout()
	var b := clampi(box_idx, 0, PC_BOX_COUNT - 1)
	return pc_box_names[b]


func rename_pc_box(box_idx: int, new_name: String, auto_save: bool = true) -> String:
	ensure_pc_box_layout()
	var b := clampi(box_idx, 0, PC_BOX_COUNT - 1)
	var clean := new_name.strip_edges().left(14)
	if clean.is_empty():
		clean = "BOX %d" % (b + 1)
	pc_box_names[b] = clean
	storage_box_changed.emit()
	if auto_save:
		save_game()
	return clean


func get_pc_box_wallpaper(box_idx: int) -> int:
	ensure_pc_box_layout()
	var b := clampi(box_idx, 0, PC_BOX_COUNT - 1)
	return posmod(pc_box_wallpapers[b], PC_WALLPAPER_COUNT)


func set_pc_box_wallpaper(box_idx: int, wp_idx: int, auto_save: bool = true) -> void:
	ensure_pc_box_layout()
	var b := clampi(box_idx, 0, PC_BOX_COUNT - 1)
	pc_box_wallpapers[b] = posmod(wp_idx, PC_WALLPAPER_COUNT)
	storage_box_changed.emit()
	if auto_save:
		save_game()


func add_creature_to_storage_box(mon: Dictionary, emit_signal: bool = true) -> Dictionary:
	## Safely normalizes a creature/Egg, assigns the first free AmberBox (pc_box, pc_slot),
	## appends it to storage_box, and emits storage_box_changed.
	var stored := _normalize_creature_dict(mon.duplicate(true))
	var free_slot := find_first_empty_pc_slot(pc_active_box)
	stored["pc_box"] = int(free_slot["box"])
	stored["pc_slot"] = int(free_slot["slot"])
	storage_box.append(stored)
	if emit_signal:
		storage_box_changed.emit()
	return stored


func find_first_empty_pc_slot(preferred_box: int = -1) -> Dictionary:
	ensure_pc_box_layout()
	var occupied: Dictionary = {}
	for m in storage_box:
		if m is Dictionary:
			var b := int(m.get("pc_box", -1))
			var s := int(m.get("pc_slot", -1))
			if b >= 0 and b < PC_BOX_COUNT and s >= 0 and s < PC_BOX_SLOTS:
				occupied[b * PC_BOX_SLOTS + s] = true
	var start_b := clampi(preferred_box if preferred_box >= 0 else pc_active_box, 0, PC_BOX_COUNT - 1)
	for step in range(PC_BOX_COUNT):
		var b := (start_b + step) % PC_BOX_COUNT
		for s in range(PC_BOX_SLOTS):
			if not occupied.has(b * PC_BOX_SLOTS + s):
				return { "box": b, "slot": s }
	return { "box": PC_BOX_COUNT - 1, "slot": PC_BOX_SLOTS - 1 }


func get_pc_slot_storage_index(box_idx: int, slot_idx: int) -> int:
	ensure_pc_box_layout()
	if box_idx < 0 or box_idx >= PC_BOX_COUNT or slot_idx < 0 or slot_idx >= PC_BOX_SLOTS:
		return -1
	for i in range(storage_box.size()):
		if storage_box[i] is Dictionary:
			if int(storage_box[i].get("pc_box", -1)) == box_idx and int(storage_box[i].get("pc_slot", -1)) == slot_idx:
				return i
	return -1


func get_pc_slot_creature(box_idx: int, slot_idx: int) -> Dictionary:
	var si := get_pc_slot_storage_index(box_idx, slot_idx)
	if si < 0 or si >= storage_box.size():
		return {}
	return storage_box[si]


func get_pc_box_count(box_idx: int) -> int:
	ensure_pc_box_layout()
	if box_idx < 0 or box_idx >= PC_BOX_COUNT:
		return 0
	var cnt := 0
	for m in storage_box:
		if m is Dictionary and int(m.get("pc_box", -1)) == box_idx:
			cnt += 1
	return cnt


func _can_party_remove_or_replace_with_egg(party_index: int, incoming_is_egg: bool) -> bool:
	if party_index < 0 or party_index >= party.size():
		return false
	if not incoming_is_egg:
		return true
	if bool(party[party_index].get("is_egg", false)):
		return true
	var other_non_eggs := 0
	for i in range(party.size()):
		if i != party_index and not bool(party[i].get("is_egg", false)):
			other_non_eggs += 1
	return other_non_eggs > 0


func deposit_party_to_pc_slot(party_index: int, box_idx: int, slot_idx: int, auto_save: bool = true) -> bool:
	ensure_pc_box_layout()
	if party_index < 0 or party_index >= party.size():
		return false
	if box_idx < 0 or box_idx >= PC_BOX_COUNT or slot_idx < 0 or slot_idx >= PC_BOX_SLOTS:
		return false
	var target_si := get_pc_slot_storage_index(box_idx, slot_idx)
	if target_si >= 0:
		return swap_party_and_box(party_index, target_si, auto_save)
	if party.size() <= 1:
		return false
	if not _can_party_remove_or_replace_with_egg(party_index, true):
		return false
	if _would_leave_zero_healthy_battlers(party_index):
		return false
	var member: Dictionary = (party[party_index] as Dictionary).duplicate(true)
	member["pc_box"] = box_idx
	member["pc_slot"] = slot_idx
	party.remove_at(party_index)
	storage_box.append(member)
	party_changed.emit()
	storage_box_changed.emit()
	if auto_save:
		save_game()
	return true


func withdraw_pc_slot_to_party(box_idx: int, slot_idx: int, target_party_idx: int = -1, auto_save: bool = true) -> bool:
	ensure_pc_box_layout()
	var si := get_pc_slot_storage_index(box_idx, slot_idx)
	if si < 0:
		return false
	if target_party_idx >= 0 and target_party_idx < party.size():
		return swap_party_and_box(target_party_idx, si, auto_save)
	return withdraw_box_member(si, auto_save)


func move_pc_slot(from_box: int, from_slot: int, to_box: int, to_slot: int, auto_save: bool = true) -> bool:
	ensure_pc_box_layout()
	if from_box == to_box and from_slot == to_slot:
		return false
	if to_box < 0 or to_box >= PC_BOX_COUNT or to_slot < 0 or to_slot >= PC_BOX_SLOTS:
		return false
	var src_i := get_pc_slot_storage_index(from_box, from_slot)
	if src_i < 0:
		return false
	var dst_i := get_pc_slot_storage_index(to_box, to_slot)
	storage_box[src_i]["pc_box"] = to_box
	storage_box[src_i]["pc_slot"] = to_slot
	if dst_i >= 0:
		storage_box[dst_i]["pc_box"] = from_box
		storage_box[dst_i]["pc_slot"] = from_slot
	storage_box_changed.emit()
	if auto_save:
		save_game()
	return true


func move_party_slot(from_idx: int, to_idx: int, auto_save: bool = true) -> bool:
	if from_idx < 0 or from_idx >= party.size():
		return false
	var clamped_to := clampi(to_idx, 0, party.size() - 1)
	if from_idx == clamped_to:
		return false
	var tmp: Dictionary = party[from_idx]
	party[from_idx] = party[clamped_to]
	party[clamped_to] = tmp
	party_changed.emit()
	if auto_save:
		save_game()
	return true


func release_pc_creature(box_idx: int, slot_idx: int, auto_save: bool = true) -> Dictionary:
	ensure_pc_box_layout()
	var si := get_pc_slot_storage_index(box_idx, slot_idx)
	if si < 0:
		return { "ok": false, "reason": "empty_slot" }
	var mon: Dictionary = (storage_box[si] as Dictionary).duplicate(true)
	var held_id := str(mon.get("held_item", "")).strip_edges().to_lower()
	if not held_id.is_empty():
		bag[held_id] = int(bag.get(held_id, 0)) + 1
	storage_box.remove_at(si)
	storage_box_changed.emit()
	if auto_save:
		save_game()
	return { "ok": true, "name": str(mon.get("display_name", str(mon.get("species_id", "Creature")).capitalize())), "returned_item": held_id }


func release_party_creature(party_idx: int, auto_save: bool = true) -> Dictionary:
	if party_idx < 0 or party_idx >= party.size():
		return { "ok": false, "reason": "invalid_index" }
	if party.size() <= 1 or not _can_party_remove_or_replace_with_egg(party_idx, true) or _would_leave_zero_healthy_battlers(party_idx):
		return { "ok": false, "reason": "last_creature" }
	var mon: Dictionary = (party[party_idx] as Dictionary).duplicate(true)
	var held_id := str(mon.get("held_item", "")).strip_edges().to_lower()
	if not held_id.is_empty():
		bag[held_id] = int(bag.get(held_id, 0)) + 1
	party.remove_at(party_idx)
	party_changed.emit()
	if auto_save:
		save_game()
	return { "ok": true, "name": str(mon.get("display_name", str(mon.get("species_id", "Creature")).capitalize())), "returned_item": held_id }


func take_creature_held_item(zone: String, idx_or_box: int, slot_idx: int = -1, auto_save: bool = true) -> Dictionary:
	var mon: Dictionary = {}
	if zone == "party":
		if idx_or_box < 0 or idx_or_box >= party.size():
			return { "ok": false, "reason": "invalid" }
		mon = party[idx_or_box]
	else:
		var si := get_pc_slot_storage_index(idx_or_box, slot_idx) if slot_idx >= 0 else idx_or_box
		if si < 0 or si >= storage_box.size():
			return { "ok": false, "reason": "invalid" }
		mon = storage_box[si]
	var held_id := str(mon.get("held_item", "")).strip_edges().to_lower()
	if held_id.is_empty():
		return { "ok": false, "reason": "no_item" }
	mon["held_item"] = ""
	_apply_held_item_transition_hooks(mon, "", held_id)
	bag[held_id] = int(bag.get(held_id, 0)) + 1
	if zone == "party":
		party_changed.emit()
	else:
		storage_box_changed.emit()
	if auto_save:
		save_game()
	return { "ok": true, "item_id": held_id }


func give_creature_held_item(item_id: String, zone: String, idx_or_box: int, slot_idx: int = -1, auto_save: bool = true) -> Dictionary:
	var clean_id := item_id.strip_edges().to_lower()
	if clean_id.is_empty() or int(bag.get(clean_id, 0)) <= 0:
		return { "ok": false, "reason": "not_in_bag" }
	if is_non_holdable_key_or_tm(clean_id):
		return { "ok": false, "reason": "not_holdable" }
	var mon: Dictionary = {}
	if zone == "party":
		if idx_or_box < 0 or idx_or_box >= party.size():
			return { "ok": false, "reason": "invalid" }
		mon = party[idx_or_box]
	else:
		var si := get_pc_slot_storage_index(idx_or_box, slot_idx) if slot_idx >= 0 else idx_or_box
		if si < 0 or si >= storage_box.size():
			return { "ok": false, "reason": "invalid" }
		mon = storage_box[si]
	if bool(mon.get("is_egg", false)):
		return { "ok": false, "reason": "is_egg" }
	var prev_id := str(mon.get("held_item", "")).strip_edges().to_lower()
	if prev_id == clean_id:
		return { "ok": false, "reason": "already_equipped" }
	bag[clean_id] = maxi(0, int(bag.get(clean_id, 0)) - 1)
	if int(bag.get(clean_id, 0)) <= 0:
		bag.erase(clean_id)
	if not prev_id.is_empty():
		bag[prev_id] = int(bag.get(prev_id, 0)) + 1
	mon["held_item"] = clean_id
	var form_res := _apply_held_item_transition_hooks(mon, clean_id, prev_id)
	if zone == "party":
		party_changed.emit()
	else:
		storage_box_changed.emit()
	if auto_save:
		save_game()
	return { "ok": true, "item_id": clean_id, "previous_item_id": prev_id, "form_change": form_res }


func set_creature_markings(zone: String, idx_or_box: int, slot_idx: int, mask: int, auto_save: bool = true) -> bool:
	var clean_mask := mask & 63
	if zone == "party":
		if idx_or_box < 0 or idx_or_box >= party.size():
			return false
		party[idx_or_box]["pc_markings"] = clean_mask
		party_changed.emit()
	else:
		var si := get_pc_slot_storage_index(idx_or_box, slot_idx) if slot_idx >= 0 else idx_or_box
		if si < 0 or si >= storage_box.size():
			return false
		storage_box[si]["pc_markings"] = clean_mask
		storage_box_changed.emit()
	if auto_save:
		save_game()
	return true


func sort_pc_box(box_idx: int, sort_mode: String = "dex", auto_save: bool = true) -> void:
	ensure_pc_box_layout()
	var b := clampi(box_idx, 0, PC_BOX_COUNT - 1)
	var indices: Array[int] = []
	for i in range(storage_box.size()):
		if storage_box[i] is Dictionary and int(storage_box[i].get("pc_box", -1)) == b:
			indices.append(i)
	if indices.size() <= 1:
		return
	indices.sort_custom(func(a_i: int, b_i: int) -> bool:
		var ma: Dictionary = storage_box[a_i]
		var mb: Dictionary = storage_box[b_i]
		match sort_mode:
			"level":
				var la := int(ma.get("level", 1))
				var lb := int(mb.get("level", 1))
				if la != lb:
					return la > lb
			"shiny":
				var sa := 1 if bool(ma.get("is_shiny", false)) else 0
				var sb := 1 if bool(mb.get("is_shiny", false)) else 0
				if sa != sb:
					return sa > sb
			"name":
				var na := str(ma.get("display_name", str(ma.get("species_id", "")))).to_lower()
				var nb := str(mb.get("display_name", str(mb.get("species_id", "")))).to_lower()
				if na != nb:
					return na < nb
		var da := int(get_species_data(str(ma.get("species_id", ""))).get("dex_number", 9999))
		var db := int(get_species_data(str(mb.get("species_id", ""))).get("dex_number", 9999))
		if da != db:
			return da < db
		return int(ma.get("level", 1)) > int(mb.get("level", 1))
	)
	for slot_pos in range(mini(indices.size(), PC_BOX_SLOTS)):
		storage_box[indices[slot_pos]]["pc_slot"] = slot_pos
	storage_box_changed.emit()
	if auto_save:
		save_game()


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
	if bool(member.get("is_egg", false)):
		return { "ok": false, "reason": "is_egg" }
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
	var item_key := item_id.strip_edges().to_lower()
	if int(bag.get(item_key, 0)) <= 0:
		return false
	var target_nature := get_mint_nature_id(item_key)
	if target_nature.is_empty():
		return false
	var cur_eff := get_effective_nature(party[party_index])
	return cur_eff != target_nature


func set_game_mode_config(cfg: Dictionary, auto_save: bool = false) -> Dictionary:
	var norm := GameModeConfig.normalize_config(cfg)
	game_mode_config = norm
	game_mode = str(norm.get("mode", GameModeConfig.MODE_CLASSIC))
	is_extinction_mode = bool(norm.get("extinction_mode", false))
	if auto_save:
		save_game()
	return game_mode_config.duplicate(true)


func apply_amber_bottle_cap(
	party_index: int,
	stat_key: String = "atk",
	use_gold_cap: bool = false,
	auto_save: bool = true
) -> Dictionary:
	## Camp Cretacea Hyper Training: spends an Amber Bottle Cap (1 IV -> 31) or
	## Gold Amber Bottle Cap (all 6 IVs -> 31), persists `hyper_trained_stats`, and recalculates stats!
	if DifficultyManager.is_minimal_grinding_enabled():
		return { "ok": false, "reason": "minimal_grinding_active" }
	if party_index < 0 or party_index >= party.size():
		return { "ok": false, "reason": "invalid_index" }
	var cap_item := "gold_amber_bottle_cap" if use_gold_cap else "amber_bottle_cap"
	if int(bag.get(cap_item, 0)) <= 0:
		return { "ok": false, "reason": "no_bottle_cap", "item_id": cap_item }
	var member: Dictionary = party[party_index]
	if bool(member.get("is_egg", false)):
		return { "ok": false, "reason": "is_egg" }
	var ivs: Dictionary = (member.get("ivs", {}) as Dictionary).duplicate(true) if member.get("ivs") is Dictionary else {}
	for k in EV_STAT_KEYS:
		if not ivs.has(k):
			ivs[k] = 15
	var ht_list: Array[String] = []
	if member.get("hyper_trained_stats") is Array:
		for raw_k in (member["hyper_trained_stats"] as Array):
			var ks := str(raw_k).strip_edges().to_lower()
			if EV_STAT_KEYS.has(ks) and not ht_list.has(ks):
				ht_list.append(ks)
	var trained_now: Array[String] = []
	if use_gold_cap:
		for k in EV_STAT_KEYS:
			if int(ivs.get(k, 0)) < 31:
				ivs[k] = 31
				if not ht_list.has(k):
					ht_list.append(k)
				trained_now.append(k)
		if trained_now.is_empty():
			return { "ok": false, "reason": "already_max_iv" }
	else:
		var clean_sk := stat_key.strip_edges().to_lower()
		if not EV_STAT_KEYS.has(clean_sk):
			clean_sk = "atk"
		if int(ivs.get(clean_sk, 0)) >= 31:
			return { "ok": false, "reason": "already_max_iv", "stat": clean_sk }
		ivs[clean_sk] = 31
		if not ht_list.has(clean_sk):
			ht_list.append(clean_sk)
		trained_now.append(clean_sk)

	var pre_hp: int = int(member.get("hp", 20))
	member["ivs"] = ivs
	member["hyper_trained_stats"] = ht_list
	var stat_changes: Dictionary = _recalculate_member_stats(member)
	if pre_hp <= 0:
		member["hp"] = 0
	else:
		member["hp"] = mini(int(member.get("max_hp", 20)), maxi(int(member.get("hp", pre_hp)), 1))

	var rem := maxi(0, int(bag.get(cap_item, 0)) - 1)
	if rem <= 0:
		bag.erase(cap_item)
	else:
		bag[cap_item] = rem

	if AudioManager != null:
		AudioManager.play_sfx("stat_up", 0.04, -1.0)
	party_changed.emit()
	if auto_save:
		save_game()
	return {
		"ok": true,
		"item_id": cap_item,
		"trained_stats": trained_now,
		"hyper_trained_stats": ht_list,
		"remaining": rem,
		"stat_changes": stat_changes,
	}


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
	return apply_nature_mint(party_index, item_id, auto_save)


func get_species_standard_abilities(species_id: String) -> Array[String]:
	var key := species_id.strip_edges().to_lower()
	if DeoxysFormDB.FORM_ORDER.has(key):
		key = DeoxysFormDB.BASE_SPECIES_ID
	var out: Array[String] = []
	if LegendaryFormManager.has_form(key):
		var fab := str(LegendaryFormManager.get_form_data(key).get("ability_id", "")).strip_edges().to_lower()
		if not fab.is_empty():
			out.append(fab)
			return out
	if ChonkSpeciesDB.is_chonk(key):
		return ChonkSpeciesDB.get_standard_abilities()
	if OtterLineSpeciesDB.is_otter_line(key):
		return OtterLineSpeciesDB.get_standard_abilities(key)
	if ElementalRegiDB.is_elemental_regi(key):
		return ElementalRegiDB.get_standard_abilities(key)
	if TyranidSpeciesDB.is_tyranid(key):
		return TyranidSpeciesDB.get_standard_abilities(key)
	if AmbreeEvolutionDB.is_ambree_line(key):
		return AmbreeEvolutionDB.get_standard_abilities(key)
	if ExclusiveAnomaliesDB.is_exclusive_anomaly(key):
		var ability := str(ExclusiveAnomaliesDB.get_entry(key).get("ability_id", ""))
		if not ability.is_empty():
			out.append(ability)
			return out
	if OriginalLegendariesDB.is_original_legendary(key):
		var oab := str(OriginalLegendariesDB.get_entry(key).get("ability_id", "")).strip_edges().to_lower()
		if not oab.is_empty():
			out.append(oab)
			return out
	if LegendaryFormManager.has_base_species(key):
		for ab in (LegendaryFormManager.get_base_species_data(key).get("abilities", []) as Array):
			var cl := str(ab).strip_edges().to_lower()
			if not cl.is_empty() and not out.has(cl):
				out.append(cl)
		if not out.is_empty():
			return out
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
		for sp_id in _move_source_species(member):
			for ab in get_species_standard_abilities(sp_id):
				if not out.has(ab):
					out.append(ab)
	else:
		out = get_species_standard_abilities(str(member.get("species_id", "")))
	var kit := TrioSkills.for_member(member)
	if not kit.is_empty() and not out.has(kit.ability):
		out.push_front(kit.ability)
	return out


func get_creature_hidden_abilities(member: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if bool(member.get("is_fused", false)):
		for sp_id in _move_source_species(member):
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
	member["ability_id"] = chosen
	if bool(member.get("hidden_ability_unlocked", false)):
		member["hidden_ability_unlocked"] = false
		member["has_hidden_ability"] = false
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
	member["has_hidden_ability"] = true
	member["ability"] = chosen
	member["ability_id"] = chosen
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
	var key := item_id.strip_edges().to_lower()
	if key.is_empty() or unit_price < 0 or quantity <= 0:
		return false
	if BOTANY_ITEMS.has(key) and bool((BOTANY_ITEMS[key] as Dictionary).get("is_key_item", false)):
		return false
	if PokeBallDatabase.is_special_reward_ball(key):
		return false
	# Reusable TMs cannot be bought twice (prevents wasting currency on duplicates)
	if key.begins_with("tm_"):
		if has_tm(key):
			return false
		quantity = 1
	var total_cost: int = unit_price * quantity
	if wallet < total_cost:
		return false
	wallet -= total_cost
	wallet_changed.emit(wallet)
	if key.begins_with("tm_"):
		grant_tm(key, "shop", "", false)
	else:
		bag[key] = int(bag.get(key, 0)) + quantity
	# Classic Pokémon Mart Bonus: Buying 10+ Pokeballs awards 1 free Premier Ball per 10 bought!
	if PokeBallDatabase.is_ball_item(key) and PokeBallDatabase.normalize_ball_id(key) == "poke_ball" and quantity >= 10:
		var bonus_premier: int = int(quantity / 10)
		bag["premier_ball"] = int(bag.get("premier_ball", 0)) + bonus_premier
	if auto_save:
		save_game()
	return true


func is_orb_item(item_id: String) -> bool:
	var key := item_id.strip_edges().to_lower()
	if key.is_empty():
		return false
	return CATCH_ORBS_CATALOG.has(key) or PokeBallDatabase.is_ball_item(key)


func is_unsellable_key_or_unique_item(item_id: String) -> bool:
	var key := item_id.strip_edges().to_lower()
	if key.is_empty() or key.begins_with("tm_"):
		return true
	if KEY_ITEMS_CATALOG.has(key) or key in [
		"running_shoes", "bicycle", "old_paleo_rod", "good_paleo_rod", "super_paleo_rod",
		"bone_flute", "cosmic_meteorite", "challenger_beacon", "mount_whistle",
		"shiny_charm", "oval_charm", "starlight_tablet", "amber_pickaxe", "relic_radar",
		"grand_accord_crown", "infinite_resonance_splicers", "tricore_splicer",
		"dna_splicers", "n_solarizer", "n_lunarizer", "reins_of_unity",
		"prison_bottle", "gracidea", "reveal_glass",
		"ptero_whistle", "synapse_dampener", "hive_mind_master_emblem",
		"relic_shards", "expedition_ore", "amber_shards",
	]:
		return true
	if BOTANY_ITEMS.has(key) and bool((BOTANY_ITEMS[key] as Dictionary).get("is_key_item", false)):
		return true
	if PokeBallDatabase.is_special_reward_ball(key):
		return true
	if MultitypeHelper.is_plate(key):
		return true
	var rel_d: Dictionary = RelicManager.get_relic_data(key)
	if not rel_d.is_empty():
		if bool(rel_d.get("is_mega_stone", false)):
			return true
		var rcat := str(rel_d.get("category", "")).strip_edges().to_lower()
		if rcat in ["mega_stone", "arceus_plate", "legendary_relic"]:
			return true
	return false


func get_item_sell_price(item_id: String) -> int:
	var key := item_id.strip_edges().to_lower()
	if is_unsellable_key_or_unique_item(key):
		return 0
	if RECOVERY_ITEMS.has(key):
		return maxi(50, int((RECOVERY_ITEMS[key] as Dictionary).get("price", 200)) / 2)
	if CATCH_ORBS_CATALOG.has(key):
		var orb_price: int = int((CATCH_ORBS_CATALOG[key] as Dictionary).get("price", 200))
		if orb_price <= 0:
			return 0
		return maxi(50, orb_price / 2)
	if HELD_RELIC_CATALOG.has(key):
		var rel_price: int = int((HELD_RELIC_CATALOG[key] as Dictionary).get("price", 1600))
		if rel_price <= 0:
			return 0
		return maxi(200, rel_price / 2)
	if EVOLUTION_RELICS.has(key):
		return maxi(400, int((EVOLUTION_RELICS[key] as Dictionary).get("price", 2000)) / 2)
	if BOTANY_ITEMS.has(key):
		var b_spec: Dictionary = BOTANY_ITEMS[key] as Dictionary
		if bool(b_spec.get("is_key_item", false)):
			return 0
		if b_spec.has("sell_price"):
			return maxi(0, int(b_spec["sell_price"]))
		var b_price := int(b_spec.get("price", 0))
		return maxi(0, b_price / 2) if b_price > 0 else 0
	if VITAMINS.has(key):
		return 1000
	if EV_BERRIES.has(key):
		return 200
	if FOSSIL_CATALOG.has(key):
		return 750
	if key.ends_with("_mint"):
		return 1250
	if key == "amber_mosquito":
		return 2400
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
	if key.begins_with("tm_"):
		if has_tm(key):
			return false
		quantity = 1
	var total_bp: int = bp_unit_cost * quantity
	if not spend_battle_points(total_bp, false):
		return false
	if key.begins_with("tm_"):
		grant_tm(key, "bp_exchange", "", false)
	else:
		bag[key] = int(bag.get(key, 0)) + quantity
	if auto_save:
		save_game()
	return true


func use_recovery_item(party_index: int, item_id: String, auto_save: bool = true, force_pp_restore: bool = false) -> Dictionary:
	if party_index < 0 or party_index >= party.size():
		return { "ok": false, "reason": "invalid_index" }
	var key := item_id.strip_edges().to_lower()
	if not RECOVERY_ITEMS.has(key) or int(bag.get(key, 0)) <= 0:
		return { "ok": false, "reason": "no_item" }

	var spec: Dictionary = RECOVERY_ITEMS[key] as Dictionary
	if bool(spec.get("level_up", false)):
		return use_rare_candy(party_index, true, auto_save)
	var exp_grant: int = int(spec.get("exp_grant", 0))
	if exp_grant > 0:
		var mon_exp: Dictionary = party[party_index]
		if bool(mon_exp.get("is_egg", false)):
			return { "ok": false, "reason": "is_egg" }
		var cur_exp_lv: int = clampi(int(mon_exp.get("level", 1)), 1, MAX_LEVEL)
		if cur_exp_lv >= MAX_LEVEL:
			return { "ok": false, "reason": "max_level" }
		var old_exp_val: int = maxi(0, int(mon_exp.get("exp", 0)))
		var eff_cap_e: int = clampi(get_current_level_cap(), 1, MAX_LEVEL)
		var soft_cap_e: int = DifficultyManager.get_active_soft_level_cap() if soft_level_caps_enabled else MAX_LEVEL
		if soft_level_caps_enabled and cur_exp_lv >= soft_cap_e:
			return { "ok": false, "reason": "level_cap_reached", "level_cap": soft_cap_e }
		var max_cap_exp: int = maxi(0, get_exp_for_next_level(cur_exp_lv) - 1)
		if cur_exp_lv >= eff_cap_e and old_exp_val >= max_cap_exp:
			return { "ok": false, "reason": "level_cap_reached", "level_cap": eff_cap_e }
		var exp_res := award_party_exp(party_index, exp_grant, false, true)
		var new_lv_e: int = clampi(int(mon_exp.get("level", cur_exp_lv)), 1, MAX_LEVEL)
		var new_exp_val: int = maxi(0, int(mon_exp.get("exp", old_exp_val)))
		if int(exp_res.get("total", 0)) <= 0 or (new_lv_e <= cur_exp_lv and new_exp_val <= old_exp_val):
			return { "ok": false, "reason": "level_cap_reached", "level_cap": int(exp_res.get("level_cap", eff_cap_e)) }
		bag[key] = maxi(0, int(bag.get(key, 0)) - 1)
		if int(bag[key]) == 0:
			bag.erase(key)
		party_changed.emit()
		if auto_save:
			save_game()
		return {
			"ok": true,
			"exp_gained": int(exp_res.get("total", exp_grant)),
			"levels_gained": int(exp_res.get("levels_gained", 0)),
			"new_level": int(exp_res.get("new_level", int(mon_exp.get("level", 1)))),
		}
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
	var actually_cured_status := false
	if is_revive:
		if cur_hp > 0:
			return { "ok": false, "reason": "not_fainted" }
		var ratio: float = float(spec.get("revive_ratio", 0.5))
		var target_hp: int = clampi(maxi(1, int(round(float(max_hp_v) * ratio))), 1, max_hp_v)
		mon["hp"] = target_hp
		mon["status"] = ""
		healed = target_hp
		actually_cured_status = not cur_status.is_empty()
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
			var c_filter: Array = spec.get("cure_filter", []) as Array
			if c_filter.is_empty() or c_filter.has(cur_status.to_lower()):
				mon["status"] = ""
				actually_cured_status = true
				applied = true
		if bool(spec.get("restores_pp", false)) and force_pp_restore:
			applied = true

	if not applied:
		return { "ok": false, "reason": "no_effect" }

	bag[key] = maxi(0, int(bag.get(key, 0)) - 1)
	if int(bag[key]) == 0:
		bag.erase(key)

	party_changed.emit()
	if auto_save:
		save_game()
	return { "ok": true, "healed": healed, "cured_status": actually_cured_status }


func get_berry_data(berry_id: String) -> Dictionary:
	var key := berry_id.strip_edges().to_lower()
	if BERRIES.has(key):
		return BERRIES[key] as Dictionary
	return {}


func is_berry_item(item_id: String) -> bool:
	var k := item_id.strip_edges().to_lower()
	if k.is_empty():
		return false
	return BERRIES.has(k) or bool(RelicManager.get_relic_data(k).get("is_berry", false))


func use_berry_item(party_index: int, berry_id: String, auto_save: bool = true) -> Dictionary:
	## Out-of-battle Bag consumption of Mesozoic Berries (HP heal or Status cure).
	if party_index < 0 or party_index >= party.size():
		return { "ok": false, "reason": "invalid_index" }
	var key := berry_id.strip_edges().to_lower()
	if not BERRIES.has(key) or int(bag.get(key, 0)) <= 0:
		return { "ok": false, "reason": "no_item" }

	var spec: Dictionary = BERRIES[key] as Dictionary
	var mon: Dictionary = party[party_index]
	if bool(mon.get("is_egg", false)):
		return { "ok": false, "reason": "is_egg" }
	var cur_hp: int = int(mon.get("hp", 0))
	var max_hp_v: int = maxi(1, int(mon.get("max_hp", 1)))
	if cur_hp <= 0:
		return { "ok": false, "reason": "fainted" }

	var applied := false
	var healed := 0
	var cured_st := false

	var flat_h: int = int(spec.get("heal_flat", 0))
	var pct_h: float = float(spec.get("heal_pct", 0.0))
	var total_heal: int = flat_h + (maxi(1, int(round(float(max_hp_v) * pct_h))) if pct_h > 0.0 else 0)
	if total_heal > 0 and cur_hp < max_hp_v:
		var new_hp: int = mini(max_hp_v, cur_hp + total_heal)
		healed = new_hp - cur_hp
		mon["hp"] = new_hp
		applied = true

	var cur_status: String = str(mon.get("status", "")).strip_edges().to_lower()
	var cures: Array = spec.get("cures_statuses", []) as Array
	if not cur_status.is_empty() and cures.has(cur_status):
		mon["status"] = ""
		cured_st = true
		applied = true

	if not applied:
		return { "ok": false, "reason": "battle_only_or_no_effect" if float(spec.get("speed_haste_bonus", 0.0)) > 0.0 else "no_effect" }

	bag[key] = maxi(0, int(bag.get(key, 0)) - 1)
	if int(bag[key]) == 0:
		bag.erase(key)
	party_changed.emit()
	if auto_save:
		save_game()
	return { "ok": true, "healed": healed, "cured_status": cured_st }


func is_berry_tree_ripe(tree_id: String) -> bool:
	var key := tree_id.strip_edges().to_lower()
	if key.is_empty() or not berry_tree_states.has(key):
		return true
	var st: Dictionary = berry_tree_states[key] as Dictionary
	if not bool(st.get("harvested", false)):
		return true
	var battles_elapsed: int = completed_battles_count - int(st.get("harvested_at_battles", 0))
	var time_elapsed: float = playtime_seconds - float(st.get("harvested_at_playtime", 0.0))
	if battles_elapsed >= BERRY_REGROW_BATTLES or time_elapsed >= BERRY_REGROW_PLAYTIME_SEC:
		st["harvested"] = false
		berry_tree_states[key] = st
		berry_tree_changed.emit(key, true)
		return true
	return false


func get_berry_tree_battles_remaining(tree_id: String) -> int:
	if is_berry_tree_ripe(tree_id):
		return 0
	var key := tree_id.strip_edges().to_lower()
	var st: Dictionary = berry_tree_states.get(key, {}) as Dictionary
	return maxi(1, BERRY_REGROW_BATTLES - (completed_battles_count - int(st.get("harvested_at_battles", 0))))


func harvest_berry_tree(tree_id: String, berry_id: String, yield_count: int = -1, auto_save: bool = true) -> Dictionary:
	var clean_tid := tree_id.strip_edges().to_lower()
	var clean_bid := berry_id.strip_edges().to_lower()
	if not BERRIES.has(clean_bid):
		clean_bid = "oran_sap_berry"
	if not is_berry_tree_ripe(clean_tid):
		return {
			"ok": false,
			"reason": "already_harvested",
			"battles_remaining": get_berry_tree_battles_remaining(clean_tid),
		}
	var qty: int = clampi(yield_count, 1, 3) if yield_count > 0 else randi_range(1, 3)
	bag[clean_bid] = int(bag.get(clean_bid, 0)) + qty
	if not clean_tid.is_empty():
		berry_tree_states[clean_tid] = {
			"harvested": true,
			"harvested_at_battles": completed_battles_count,
			"harvested_at_playtime": playtime_seconds,
			"berry_id": clean_bid,
		}
		berry_tree_changed.emit(clean_tid, false)
	var meta: Dictionary = BERRIES[clean_bid] as Dictionary
	if auto_save:
		save_game()
	return {
		"ok": true,
		"tree_id": clean_tid,
		"berry_id": clean_bid,
		"quantity": qty,
		"display_name": str(meta.get("display_name", clean_bid.replace("_", " ").capitalize())),
	}


func refresh_berry_tree_regrowth() -> int:
	var regrown_count := 0
	for raw_tid in berry_tree_states.keys():
		var tid := str(raw_tid)
		var st: Dictionary = berry_tree_states[tid] as Dictionary
		if bool(st.get("harvested", false)) and is_berry_tree_ripe(tid):
			regrown_count += 1
	regrown_count += refresh_berry_plots(0)
	regrown_count += refresh_honey_trees(false)
	if (completed_battles_count - stall_rare_pick_battles_at) >= STALL_RARE_PICK_REFRESH_BATTLES:
		refresh_stall_rare_pick(false)
	return regrown_count


func advance_berry_regrowth_step(steps: int = 1) -> int:
	## Advances Berry Tree regrowth, Gen 3/4 Berry Plots (+1 full stage), Honey Trees (attracted on rest), & Stall Rare Pick!
	if steps <= 0:
		return 0
	completed_battles_count += steps
	var adv_plots := refresh_berry_plots(1)
	var adv_honey := refresh_honey_trees(true)
	refresh_stall_rare_pick(false)
	return refresh_berry_tree_regrowth() + adv_plots + adv_honey


# ==============================================================================
# Gen 3/4 Berry Planting, Mulching, Watering (Amber-Gourd Pail) & Gen 8 Ambushes
# ==============================================================================

func has_amber_gourd_pail() -> bool:
	return (
		bool(get_flag(StoryFlags.HAS_AMBER_GOURD_PAIL, false))
		or bool(get_flag(StoryFlags.HAS_WATERING_PAIL, false))
		or int(bag.get("amber_gourd_pail", 0)) > 0
	)


func has_watering_pail() -> bool:
	return has_amber_gourd_pail()


func grant_amber_gourd_pail(auto_save: bool = false) -> bool:
	var already := has_amber_gourd_pail()
	set_flag(StoryFlags.HAS_AMBER_GOURD_PAIL, true, false)
	set_flag(StoryFlags.HAS_WATERING_PAIL, true, false)
	bag["amber_gourd_pail"] = maxi(1, int(bag.get("amber_gourd_pail", 0)))
	if auto_save:
		save_game()
	return not already


func ensure_berry_plot(plot_id: String, native_berry_id: String = "oran_sap_berry", default_stage: int = BerryPlotStage.RIPE) -> Dictionary:
	var pid := plot_id.strip_edges().to_lower()
	var nbid := native_berry_id.strip_edges().to_lower()
	if not BERRIES.has(nbid):
		nbid = "oran_sap_berry"
	if not berry_plots.has(pid):
		var init_stage := clampi(default_stage, BerryPlotStage.EMPTY, BerryPlotStage.RIPE)
		berry_plots[pid] = {
			"stage": init_stage,
			"berry_id": nbid if init_stage > BerryPlotStage.EMPTY else "",
			"native_berry_id": nbid,
			"is_watered": false,
			"watered_stages": 0,
			"mulched": false,
			"last_stage_battles": completed_battles_count,
			"last_stage_playtime": playtime_seconds,
			"empty_since_battles": completed_battles_count,
		}
	return berry_plots[pid] as Dictionary


func get_berry_plot(plot_id: String) -> Dictionary:
	var pid := plot_id.strip_edges().to_lower()
	if berry_plots.has(pid):
		return berry_plots[pid] as Dictionary
	return {}


func apply_mulch_to_plot(plot_id: String, auto_save: bool = false) -> Dictionary:
	## Applies Rich Volcanic Mulch onto empty Berry Soil (+2 bonus yield & 50% faster growth!).
	var pid := plot_id.strip_edges().to_lower()
	if pid.is_empty():
		return { "ok": false, "reason": "invalid_plot" }
	if int(bag.get("rich_volcanic_mulch", 0)) <= 0:
		return { "ok": false, "reason": "no_mulch" }
	var plot := ensure_berry_plot(pid, "oran_sap_berry", BerryPlotStage.EMPTY)
	if int(plot.get("stage", BerryPlotStage.EMPTY)) != BerryPlotStage.EMPTY:
		return { "ok": false, "reason": "not_empty" }
	if bool(plot.get("mulched", false)):
		return { "ok": false, "reason": "already_mulched" }
	bag["rich_volcanic_mulch"] = maxi(0, int(bag.get("rich_volcanic_mulch", 0)) - 1)
	if int(bag.get("rich_volcanic_mulch", 0)) <= 0:
		bag.erase("rich_volcanic_mulch")
	plot["mulched"] = true
	berry_plots[pid] = plot
	berry_plot_changed.emit(pid, BerryPlotStage.EMPTY, bool(plot.get("is_watered", false)))
	if auto_save:
		save_game()
	return { "ok": true, "plot_id": pid, "mulched": true }


func plant_berry_in_plot(plot_id: String, berry_id: String, auto_save: bool = false, use_mulch: bool = false) -> Dictionary:
	var pid := plot_id.strip_edges().to_lower()
	var bid := berry_id.strip_edges().to_lower()
	if pid.is_empty() or not BERRIES.has(bid):
		return { "ok": false, "reason": "invalid_berry" }
	if int(bag.get(bid, 0)) <= 0:
		return { "ok": false, "reason": "none_in_bag" }
	var plot := ensure_berry_plot(pid, bid, BerryPlotStage.EMPTY)
	if int(plot.get("stage", BerryPlotStage.EMPTY)) != BerryPlotStage.EMPTY:
		return { "ok": false, "reason": "not_empty" }
	var mulched_now: bool = bool(plot.get("mulched", false))
	if use_mulch and not mulched_now and int(bag.get("rich_volcanic_mulch", 0)) > 0:
		bag["rich_volcanic_mulch"] = maxi(0, int(bag.get("rich_volcanic_mulch", 0)) - 1)
		if int(bag.get("rich_volcanic_mulch", 0)) <= 0:
			bag.erase("rich_volcanic_mulch")
		mulched_now = true
	bag[bid] = maxi(0, int(bag.get(bid, 0)) - 1)
	if int(bag.get(bid, 0)) <= 0:
		bag.erase(bid)
	plot["stage"] = BerryPlotStage.SEED
	plot["berry_id"] = bid
	plot["is_watered"] = false
	plot["watered_stages"] = 0
	plot["mulched"] = mulched_now
	plot["last_stage_battles"] = completed_battles_count
	plot["last_stage_playtime"] = playtime_seconds
	berry_plots[pid] = plot
	berry_plot_changed.emit(pid, BerryPlotStage.SEED, false)
	if auto_save:
		save_game()
	return { "ok": true, "plot_id": pid, "berry_id": bid, "stage": BerryPlotStage.SEED, "mulched": mulched_now }


func water_berry_plot(plot_id: String, auto_save: bool = false) -> Dictionary:
	var pid := plot_id.strip_edges().to_lower()
	if not has_amber_gourd_pail():
		return { "ok": false, "reason": "no_pail" }
	var plot := get_berry_plot(pid)
	if plot.is_empty():
		return { "ok": false, "reason": "missing_plot" }
	var stg := int(plot.get("stage", BerryPlotStage.EMPTY))
	if stg <= BerryPlotStage.EMPTY or stg >= BerryPlotStage.RIPE:
		return { "ok": false, "reason": "wrong_stage" }
	var already_wet := bool(plot.get("is_watered", false))
	plot["is_watered"] = true
	if not already_wet:
		plot["watered_stages"] = int(plot.get("watered_stages", 0)) + 1
	berry_plots[pid] = plot
	berry_plot_changed.emit(pid, stg, true)
	var extra_watered: int = 0
	if has_portable_amber_pail():
		# Portable Amber-Pail Upgrade (3-Mission Milestone): waters all adjacent/planted Berry Soil patches at once!
		extra_watered = water_all_planted_berry_plots(false)
	if auto_save:
		save_game()
	return { "ok": true, "plot_id": pid, "stage": stg, "watered_stages": int(plot["watered_stages"]), "already_wet": already_wet, "portable_extra_watered": extra_watered }


func water_all_planted_berry_plots(auto_save: bool = false) -> int:
	## Botany Synergy: Tropical Rain automatically waters all planted outdoor Berry Soil Patches!
	var newly_watered: int = 0
	for raw_pid in berry_plots.keys():
		var pid := str(raw_pid)
		var plot: Dictionary = berry_plots[pid] as Dictionary
		var stg: int = int(plot.get("stage", BerryPlotStage.EMPTY))
		if stg <= BerryPlotStage.EMPTY or stg >= BerryPlotStage.RIPE:
			continue
		if not bool(plot.get("is_watered", false)):
			plot["is_watered"] = true
			plot["watered_stages"] = int(plot.get("watered_stages", 0)) + 1
			berry_plots[pid] = plot
			berry_plot_changed.emit(pid, stg, true)
			newly_watered += 1
	if auto_save and newly_watered > 0:
		save_game()
	return newly_watered


func get_berry_plot_bonus_yield(plot_id: String) -> int:
	var plot := get_berry_plot(plot_id)
	var ws := int(plot.get("watered_stages", 0))
	var water_bonus: int = 2 if ws >= 2 else (1 if ws == 1 else 0)
	var mulch_bonus: int = 2 if bool(plot.get("mulched", false)) else 0
	return water_bonus + mulch_bonus


func clear_berry_plot_after_harvest(plot_id: String, native_berry_id: String = "oran_sap_berry", auto_save: bool = false) -> Dictionary:
	var pid := plot_id.strip_edges().to_lower()
	var nbid := native_berry_id.strip_edges().to_lower()
	if not BERRIES.has(nbid):
		nbid = "oran_sap_berry"
	var plot := ensure_berry_plot(pid, nbid, BerryPlotStage.EMPTY)
	plot["stage"] = BerryPlotStage.EMPTY
	plot["berry_id"] = ""
	plot["native_berry_id"] = nbid
	plot["is_watered"] = false
	plot["watered_stages"] = 0
	plot["mulched"] = false
	plot["last_stage_battles"] = completed_battles_count
	plot["last_stage_playtime"] = playtime_seconds
	plot["empty_since_battles"] = completed_battles_count
	berry_plots[pid] = plot
	berry_tree_states[pid] = {
		"harvested": true,
		"harvested_at_battles": completed_battles_count,
		"harvested_at_playtime": playtime_seconds,
		"berry_id": nbid,
	}
	berry_plot_changed.emit(pid, BerryPlotStage.EMPTY, false)
	berry_tree_changed.emit(pid, false)
	if auto_save:
		save_game()
	return plot


func refresh_berry_plots(sleep_stage_bonus: int = 0) -> int:
	## Advances planted plots:
	##  - Normal: +1 stage per 2 battles (or 4 min play)
	##  - Watered or Mulched: faster growth (+1 stage per 1 battle; Mulched + Watered can advance +2!)
	##  - Sleeping in bed: +1 full stage immediately (`sleep_stage_bonus = 1`)
	##  - Empty unplanted plots auto-sprout a wild native seed after 5 battles!
	var changed_count := 0
	for raw_pid in berry_plots.keys():
		var pid := str(raw_pid)
		var plot: Dictionary = berry_plots[pid] as Dictionary
		var stg: int = int(plot.get("stage", BerryPlotStage.EMPTY))
		if stg == BerryPlotStage.EMPTY:
			var empty_elapsed: int = completed_battles_count - int(plot.get("empty_since_battles", completed_battles_count))
			if empty_elapsed >= BERRY_AUTO_SPROUT_BATTLES:
				var nbid: String = str(plot.get("native_berry_id", "oran_sap_berry"))
				plot["stage"] = BerryPlotStage.SEED
				plot["berry_id"] = nbid
				plot["is_watered"] = false
				plot["watered_stages"] = 0
				plot["last_stage_battles"] = completed_battles_count
				plot["last_stage_playtime"] = playtime_seconds
				berry_plots[pid] = plot
				berry_plot_changed.emit(pid, BerryPlotStage.SEED, false)
				changed_count += 1
			continue
		if stg >= BerryPlotStage.RIPE:
			continue
		var wet: bool = bool(plot.get("is_watered", false))
		var mulched: bool = bool(plot.get("mulched", false))
		var tea_boost: int = 1 if tea_berry_growth_charges > 0 else 0
		var req_battles: int = maxi(1, (1 if (wet or mulched) else BERRY_STAGE_BATTLES) - tea_boost)
		var speed_mult: float = (0.5 if wet else 1.0) * (0.5 if mulched else 1.0)
		var req_sec: float = maxf(60.0, BERRY_STAGE_PLAYTIME_SEC * speed_mult)
		var b_elapsed: int = completed_battles_count - int(plot.get("last_stage_battles", completed_battles_count))
		var t_elapsed: float = playtime_seconds - float(plot.get("last_stage_playtime", playtime_seconds))
		var advance_n: int = maxi(0, sleep_stage_bonus)
		if advance_n <= 0:
			if b_elapsed >= req_battles:
				advance_n = maxi(1, int(b_elapsed / maxi(1, req_battles)))
				if wet and mulched and advance_n == 1:
					advance_n = 2
			elif t_elapsed >= req_sec:
				advance_n = maxi(1, int(t_elapsed / maxf(1.0, req_sec)))
		if advance_n > 0:
			var new_stg: int = mini(BerryPlotStage.RIPE, stg + advance_n)
			plot["stage"] = new_stg
			plot["is_watered"] = false # Soil dries out gently after advancing a growth stage
			plot["last_stage_battles"] = completed_battles_count
			plot["last_stage_playtime"] = playtime_seconds
			berry_plots[pid] = plot
			berry_plot_changed.emit(pid, new_stg, false)
			if new_stg == BerryPlotStage.RIPE:
				if berry_tree_states.has(pid):
					(berry_tree_states[pid] as Dictionary)["harvested"] = false
				berry_tree_changed.emit(pid, true)
			changed_count += 1
	if changed_count > 0 and tea_berry_growth_charges > 0:
		tea_berry_growth_charges = maxi(0, tea_berry_growth_charges - 1)
	return changed_count


func roll_rare_tree_sap_drop(source_id: String = "", force_drop: int = -1) -> bool:
	## 15% chance (+25% with Relic Finder Charm!) on shaking a ripe Berry Tree or finishing a Honey Tree battle to drop a Fossilized Sap Chunk!
	var eff_chance: float = clampf(RARE_TREE_SAP_DROP_CHANCE + (RELIC_FINDER_CHARM_BONUS if has_relic_finder_charm() else 0.0), 0.0, 0.95)
	var dropped: bool = (force_drop == 1) if force_drop >= 0 else (randf() < eff_chance)
	if dropped:
		bag["fossilized_sap_chunk"] = int(bag.get("fossilized_sap_chunk", 0)) + 1
		rare_sap_dropped.emit(source_id, 1)
	return dropped


func resolve_berry_ambush_outcome(outcome: String, battle_context: Dictionary) -> Dictionary:
	## Resolves Gen 8 Canopy Ambush consequences after battle:
	##  - Win or Catch: keep ALL shaken berries + 1 bonus rare berry (Lum-Amber or Swift-Salac) + 15% Fossilized Sap Chunk!
	##  - Flee or Defeat/Blackout: ambusher steals HALF the shaken berry pile!
	if not bool(battle_context.get("is_berry_ambush", false)):
		return {}
	var pid := str(battle_context.get("ambush_plot_id", "")).strip_edges().to_lower()
	var bid := str(battle_context.get("ambush_berry_id", "oran_sap_berry")).strip_edges().to_lower()
	var native_bid := str(battle_context.get("ambush_native_berry_id", bid)).strip_edges().to_lower()
	if not BERRIES.has(bid):
		bid = "oran_sap_berry"
	var pile: int = maxi(1, int(battle_context.get("shaken_berries", 1)))
	var clean_out := outcome.strip_edges().to_lower()
	var won: bool = clean_out in ["win", "victory", "caught", "capture", "catch"]
	var kept: int = pile if won else maxi(0, int(floor(float(pile) * 0.5)))
	var stolen: int = pile - kept
	var bonus_rare: String = ""
	var sap_dropped: bool = false
	if kept > 0:
		bag[bid] = int(bag.get(bid, 0)) + kept
	if won:
		bonus_rare = "lum_amber_berry" if (randi() % 2 == 0) else "swift_salac_berry"
		bag[bonus_rare] = int(bag.get(bonus_rare, 0)) + 1
		sap_dropped = roll_rare_tree_sap_drop(pid)
	if not pid.is_empty():
		clear_berry_plot_after_harvest(pid, native_bid, false)
	last_berry_ambush_summary = {
		"plot_id": pid,
		"berry_id": bid,
		"won": won,
		"shaken": pile,
		"kept": kept,
		"stolen": stolen,
		"bonus_rare_berry": bonus_rare,
		"sap_chunk_dropped": sap_dropped,
	}
	berry_ambush_resolved.emit(pid, won, kept, bonus_rare)
	return last_berry_ambush_summary


# ==============================================================================
# Gen 4-Style Amber-Honey Trees & Berry Stall Rotating Rare Pick
# ==============================================================================

func ensure_honey_tree(tree_id: String, zone_id: String = "route_1") -> Dictionary:
	var tid := tree_id.strip_edges().to_lower()
	var zid := zone_id.strip_edges().to_lower()
	if not honey_trees.has(tid):
		honey_trees[tid] = {
			"state": HoneyTreeState.DRY,
			"bait_id": "",
			"slathered_at_battles": completed_battles_count,
			"slathered_at_playtime": playtime_seconds,
			"zone_id": zid if not zid.is_empty() else current_zone_id,
		}
	return honey_trees[tid] as Dictionary


func get_honey_tree(tree_id: String) -> Dictionary:
	var tid := tree_id.strip_edges().to_lower()
	if honey_trees.has(tid):
		return honey_trees[tid] as Dictionary
	return {}


func slather_honey_tree(tree_id: String, bait_item_id: String = "sweet_amber_honey", zone_id: String = "route_1", auto_save: bool = false) -> Dictionary:
	var tid := tree_id.strip_edges().to_lower()
	var bait := bait_item_id.strip_edges().to_lower()
	if bait != "sweet_amber_honey" and bait != "spiced_honey_bait":
		return { "ok": false, "reason": "invalid_bait" }
	if int(bag.get(bait, 0)) <= 0:
		return { "ok": false, "reason": "none_in_bag" }
	var ht := ensure_honey_tree(tid, zone_id)
	if int(ht.get("state", HoneyTreeState.DRY)) != HoneyTreeState.DRY:
		return { "ok": false, "reason": "not_dry" }
	bag[bait] = maxi(0, int(bag.get(bait, 0)) - 1)
	if int(bag.get(bait, 0)) <= 0:
		bag.erase(bait)
	ht["state"] = HoneyTreeState.SLATHERED
	ht["bait_id"] = bait
	ht["slathered_at_battles"] = completed_battles_count
	ht["slathered_at_playtime"] = playtime_seconds
	if not zone_id.strip_edges().is_empty():
		ht["zone_id"] = zone_id.strip_edges().to_lower()
	honey_trees[tid] = ht
	honey_tree_changed.emit(tid, HoneyTreeState.SLATHERED)
	if auto_save:
		save_game()
	return { "ok": true, "tree_id": tid, "bait_id": bait, "state": HoneyTreeState.SLATHERED }


func refresh_honey_trees(rested_in_bed: bool = false) -> int:
	## Transitions SLATHERED Honey Trees -> ATTRACTED (Shaking) after 4 completed battles, 6 minutes of play, or resting in bed!
	## Once ATTRACTED, trees stay shaking indefinitely until checked so rare spawns are never lost.
	var attracted_count := 0
	for raw_tid in honey_trees.keys():
		var tid := str(raw_tid)
		var ht: Dictionary = honey_trees[tid] as Dictionary
		if int(ht.get("state", HoneyTreeState.DRY)) != HoneyTreeState.SLATHERED:
			continue
		var b_elapsed: int = completed_battles_count - int(ht.get("slathered_at_battles", completed_battles_count))
		var t_elapsed: float = playtime_seconds - float(ht.get("slathered_at_playtime", playtime_seconds))
		if rested_in_bed or b_elapsed >= HONEY_TREE_ATTRACT_BATTLES or t_elapsed >= HONEY_TREE_ATTRACT_PLAYTIME_SEC:
			ht["state"] = HoneyTreeState.ATTRACTED
			honey_trees[tid] = ht
			honey_tree_changed.emit(tid, HoneyTreeState.ATTRACTED)
			attracted_count += 1
	return attracted_count


func get_honey_tree_battles_remaining(tree_id: String) -> int:
	var ht := get_honey_tree(tree_id)
	if int(ht.get("state", HoneyTreeState.DRY)) != HoneyTreeState.SLATHERED:
		return 0
	var b_elapsed: int = completed_battles_count - int(ht.get("slathered_at_battles", completed_battles_count))
	return maxi(0, HONEY_TREE_ATTRACT_BATTLES - b_elapsed)


func reset_honey_tree_after_encounter(tree_id: String, auto_save: bool = false) -> Dictionary:
	var tid := tree_id.strip_edges().to_lower()
	var ht := ensure_honey_tree(tid)
	ht["state"] = HoneyTreeState.DRY
	ht["bait_id"] = ""
	ht["slathered_at_battles"] = completed_battles_count
	ht["slathered_at_playtime"] = playtime_seconds
	honey_trees[tid] = ht
	honey_tree_changed.emit(tid, HoneyTreeState.DRY)
	if auto_save:
		save_game()
	return ht


func resolve_honey_tree_outcome(outcome: String, battle_context: Dictionary) -> Dictionary:
	if not bool(battle_context.get("is_honey_tree_encounter", false)):
		return {}
	var tid := str(battle_context.get("honey_tree_id", "")).strip_edges().to_lower()
	var clean_out := outcome.strip_edges().to_lower()
	var won: bool = clean_out in ["win", "victory", "caught", "capture", "catch"]
	if not tid.is_empty():
		reset_honey_tree_after_encounter(tid, false)
	var sap_dropped := false
	if won:
		sap_dropped = roll_rare_tree_sap_drop(tid)
	last_honey_tree_summary = {
		"tree_id": tid,
		"won": won,
		"sap_chunk_dropped": sap_dropped,
		"species_id": str((battle_context.get("encounter", {}) as Dictionary).get("species_id", "")),
	}
	return last_honey_tree_summary


func get_stall_rare_pick_berry_id() -> String:
	if (completed_battles_count - stall_rare_pick_battles_at) >= STALL_RARE_PICK_REFRESH_BATTLES:
		refresh_stall_rare_pick(false)
	if not BERRIES.has(stall_rare_pick_berry_id):
		stall_rare_pick_berry_id = STALL_RARE_PICK_POOL[0]
	return stall_rare_pick_berry_id


func refresh_stall_rare_pick(auto_save: bool = false) -> String:
	var cur_idx: int = STALL_RARE_PICK_POOL.find(stall_rare_pick_berry_id)
	var next_idx: int = (cur_idx + 1) % STALL_RARE_PICK_POOL.size()
	stall_rare_pick_berry_id = STALL_RARE_PICK_POOL[next_idx]
	stall_rare_pick_battles_at = completed_battles_count
	if auto_save:
		save_game()
	return stall_rare_pick_berry_id


func has_fishing_rod(rod_id: String = "") -> bool:
	var clean := FishingSystem.normalize_rod_id(rod_id)
	if not clean.is_empty():
		var meta: Dictionary = FISHING_RODS.get(clean, {}) as Dictionary
		if meta.is_empty():
			return false
		var flag_k := str(meta.get("flag", ""))
		return int(bag.get(clean, 0)) > 0 or (not flag_k.is_empty() and bool(get_flag(flag_k, false)))
	for rid_raw in FISHING_RODS.keys():
		if has_fishing_rod(str(rid_raw)):
			return true
	return false


func get_best_fishing_rod_id() -> String:
	for rid in ["super_paleo_rod", "good_paleo_rod", "old_paleo_rod"]:
		if has_fishing_rod(rid):
			return rid
	return ""


func grant_fishing_rod(rod_id: String, save_now: bool = false) -> bool:
	var clean := FishingSystem.normalize_rod_id(rod_id)
	if not FISHING_RODS.has(clean):
		return false
	var meta: Dictionary = FISHING_RODS[clean] as Dictionary
	bag[clean] = maxi(1, int(bag.get(clean, 0)))
	var flag_k := str(meta.get("flag", ""))
	if not flag_k.is_empty():
		set_flag(flag_k, true, false)
	if clean != "old_paleo_rod" and not bool(get_flag(StoryFlags.HAS_OLD_ROD, false)):
		set_flag(StoryFlags.HAS_OLD_ROD, true, false)
	if _should_show_item_obtained_banner():
		HUDToastManager.show_item_obtained(clean, 1, "received", true, str(meta.get("display_name", clean)))
	if save_now:
		save_game()
	return true


# ==============================================================================
# Pokérus (Amber-Strain) & Folding Paleo-Bicycle Key Item
# ==============================================================================

func has_pokerus_ev_boost(member: Dictionary) -> bool:
	return int(member.get("pokerus_state", PokerusState.NONE)) >= PokerusState.ACTIVE


func is_member_pokerus_active(member: Dictionary) -> bool:
	return int(member.get("pokerus_state", PokerusState.NONE)) == PokerusState.ACTIVE


func is_member_pokerus_cured(member: Dictionary) -> bool:
	return int(member.get("pokerus_state", PokerusState.NONE)) == PokerusState.CURED


func has_active_pokerus_in_party() -> bool:
	for mon in party:
		if not bool(mon.get("is_egg", false)) and is_member_pokerus_active(mon):
			return true
	return false


func infect_party_member_pokerus(party_index: int, days: int = -1, auto_save: bool = false) -> bool:
	if party_index < 0 or party_index >= party.size():
		return false
	var mon: Dictionary = party[party_index]
	if bool(mon.get("is_egg", false)):
		return false
	var dur: int = randi_range(1, 4) if days <= 0 else clampi(days, 1, 4)
	mon["pokerus_state"] = PokerusState.ACTIVE
	mon["pokerus_days_remaining"] = dur
	pokerus_contracted.emit(party_index, str(mon.get("species_id", "")))
	party_changed.emit()
	if auto_save:
		save_game()
	return true


func process_post_battle_pokerus(force_spread_roll: float = -1.0, force_contract_roll: int = -1) -> Dictionary:
	## Runs after wild or trainer battles:
	##  1) 1 / 1024 chance for an uninfected party member to contract ACTIVE Pokérus (1..4 days).
	##  2) Each already-ACTIVE party member has a 33% chance to spread ACTIVE Pokérus to
	##     immediately adjacent uninfected party slots (index - 1 and index + 1).
	var contracted: Array[int] = []
	var spread_to: Array[int] = []
	if party.is_empty():
		return { "contracted": contracted, "spread": spread_to }

	# Snapshot already-ACTIVE indices BEFORE spreading so spread is strictly 1-hop per battle
	var active_before: Array[int] = []
	var uninfected_candidates: Array[int] = []
	for i in range(party.size()):
		var mon: Dictionary = party[i]
		if bool(mon.get("is_egg", false)):
			continue
		var st := int(mon.get("pokerus_state", PokerusState.NONE))
		if st == PokerusState.ACTIVE:
			active_before.append(i)
		elif st == PokerusState.NONE:
			uninfected_candidates.append(i)

	# 1. Spread from active party members to immediately adjacent slots (index - 1, index + 1)
	for src_idx in active_before:
		var src_days := clampi(int(party[src_idx].get("pokerus_days_remaining", 2)), 1, 4)
		for delta_idx: int in [-1, 1]:
			var nb_idx: int = src_idx + delta_idx
			if nb_idx < 0 or nb_idx >= party.size():
				continue
			var nb: Dictionary = party[nb_idx]
			if bool(nb.get("is_egg", false)):
				continue
			if int(nb.get("pokerus_state", PokerusState.NONE)) != PokerusState.NONE:
				continue
			var roll: float = force_spread_roll if force_spread_roll >= 0.0 else randf()
			if roll < POKERUS_SPREAD_CHANCE:
				nb["pokerus_state"] = PokerusState.ACTIVE
				nb["pokerus_days_remaining"] = src_days
				spread_to.append(nb_idx)
				uninfected_candidates.erase(nb_idx)
				pokerus_spread.emit(src_idx, nb_idx)

	# 2. Fresh wild/trainer contraction roll (1 / 1024)
	if not uninfected_candidates.is_empty():
		var c_roll: int = force_contract_roll if force_contract_roll >= 0 else randi_range(0, POKERUS_CONTRACTION_DENOM - 1)
		if c_roll == 0:
			var target_idx: int = uninfected_candidates[randi() % uninfected_candidates.size()]
			var days_dur := randi_range(1, 4)
			party[target_idx]["pokerus_state"] = PokerusState.ACTIVE
			party[target_idx]["pokerus_days_remaining"] = days_dur
			contracted.append(target_idx)
			pokerus_contracted.emit(target_idx, str(party[target_idx].get("species_id", "")))

	if not contracted.is_empty() or not spread_to.is_empty():
		party_changed.emit()

	return { "contracted": contracted, "spread": spread_to }


func on_day_rollover_pokerus(auto_save: bool = false) -> Array[int]:
	## Midnight / in-game day rollover: decrements pokerus_days_remaining ONLY for ACTIVE
	## creatures in the active party (transitioning to CURED at 0).
	## Creatures stored in AmberBox PC (storage_box) stay frozen indefinitely!
	var cured_indices: Array[int] = []
	var changed := false
	for i in range(party.size()):
		var mon: Dictionary = party[i]
		if bool(mon.get("is_egg", false)):
			continue
		if int(mon.get("pokerus_state", PokerusState.NONE)) == PokerusState.ACTIVE:
			var rem := maxi(0, int(mon.get("pokerus_days_remaining", 1)) - 1)
			mon["pokerus_days_remaining"] = rem
			changed = true
			if rem <= 0:
				mon["pokerus_state"] = PokerusState.CURED
				cured_indices.append(i)
	if changed:
		pokerus_day_rollover.emit(cured_indices)
		party_changed.emit()
		if auto_save:
			save_game()
	return cured_indices


func check_and_trigger_medbay_pokerus_alert() -> bool:
	## Fires ONCE when the player heals a party containing an ACTIVE Pokérus creature at the
	## Amber-Core Med-Bay, setting StoryFlags.POKERUS_EXPLAINED = true.
	if has_active_pokerus_in_party() and not bool(get_flag(StoryFlags.POKERUS_EXPLAINED, false)):
		set_flag(StoryFlags.POKERUS_EXPLAINED, true, false)
		last_pokerus_nurse_alert_fired = true
		return true
	last_pokerus_nurse_alert_fired = false
	return false


func has_bicycle() -> bool:
	return bool(get_flag(StoryFlags.OWN_PALEO_BIKE, false))


func has_bone_flute() -> bool:
	return int(bag.get("bone_flute", 0)) > 0 or bool(get_flag("has_bone_flute", false))


func grant_bone_flute(save_now: bool = false) -> void:
	bag["bone_flute"] = 1
	set_flag("has_bone_flute", true, false)
	if save_now:
		save_game()


func has_cosmic_meteorite() -> bool:
	return int(bag.get("cosmic_meteorite", 0)) > 0 or bool(get_flag("has_cosmic_meteorite", false))


func grant_cosmic_meteorite(save_now: bool = false) -> void:
	bag["cosmic_meteorite"] = 1
	set_flag("has_cosmic_meteorite", true, false)
	if save_now:
		save_game()


func find_party_deoxys_index() -> int:
	for i in range(party.size()):
		if party[i] is Dictionary and DeoxysFormDB.is_deoxys_member(party[i] as Dictionary):
			return i
	return -1


func swap_deoxys_form(party_idx_or_member: Variant, target_form_id: String, auto_save: bool = false) -> Dictionary:
	## Swaps Deoxys between Normal / Attack / Defense / Speed Formes, immediately recalculating
	## all stats while preserving exact HP%, EVs, IVs, moveset, nature, ability, and is_shiny!
	var mon: Dictionary = {}
	var p_idx: int = -1
	if party_idx_or_member is int:
		p_idx = int(party_idx_or_member)
		if p_idx < 0 or p_idx >= party.size():
			return { "ok": false, "reason": "invalid_party_index" }
		mon = party[p_idx] as Dictionary
	elif party_idx_or_member is Dictionary:
		mon = party_idx_or_member as Dictionary
		p_idx = party.find(mon)
	else:
		return { "ok": false, "reason": "invalid_target" }

	if not DeoxysFormDB.is_deoxys_member(mon):
		return { "ok": false, "reason": "not_deoxys" }

	var old_form_id := DeoxysFormDB.get_member_form_id(mon)
	var new_form_id := DeoxysFormDB.normalize_form_id(target_form_id)
	var old_hp := int(mon.get("hp", 1))
	var old_max_hp := maxi(1, int(mon.get("max_hp", 1)))
	var hp_pct := clampf(float(old_hp) / float(old_max_hp), 0.0, 1.0)
	var preserved_shiny := bool(mon.get("is_shiny", mon.get("shiny", false)))
	var preserved_evs: Dictionary = _ensure_member_evs(mon).duplicate(true)
	var preserved_ivs: Dictionary = (mon["ivs"] as Dictionary).duplicate(true) if (mon.get("ivs") is Dictionary) else {}
	var preserved_moves: Array = (mon.get("moves", []) as Array).duplicate(true)
	var preserved_nick := str(mon.get("nickname", "")).strip_edges()
	var is_nick := bool(mon.get("is_nicknamed", false)) or not preserved_nick.is_empty()

	var fd := DeoxysFormDB.get_form_data(new_form_id)
	mon["species_id"] = DeoxysFormDB.BASE_SPECIES_ID
	mon["current_form_id"] = new_form_id
	mon["base_stats"] = DeoxysFormDB.get_form_base_stats(new_form_id)
	mon["evs"] = preserved_evs
	if not preserved_ivs.is_empty():
		mon["ivs"] = preserved_ivs
	mon["moves"] = preserved_moves
	mon["is_shiny"] = preserved_shiny
	if not is_nick:
		mon["display_name"] = str(fd.get("display_name", "Deoxys"))

	_recalculate_member_stats(mon)
	var new_max_hp := maxi(1, int(mon.get("max_hp", old_max_hp)))
	if old_hp <= 0:
		mon["hp"] = 0
	else:
		mon["hp"] = clampi(int(roundf(hp_pct * float(new_max_hp))), 1, new_max_hp)

	if p_idx >= 0 and p_idx < party.size():
		party[p_idx] = mon
		party_changed.emit()
	if auto_save:
		save_game()
	return {
		"ok": true,
		"party_index": p_idx,
		"old_form_id": old_form_id,
		"new_form_id": new_form_id,
		"form_label": str(fd.get("form_label", "Normal Forme")),
		"display_name": str(mon.get("display_name", "Deoxys")),
		"is_shiny": bool(mon.get("is_shiny", false)),
		"hp": int(mon.get("hp", 0)),
		"max_hp": new_max_hp,
		"stats": {
			"hp": new_max_hp,
			"atk": int(mon.get("atk", 10)),
			"def": int(mon.get("def", 10)),
			"sp_atk": int(mon.get("sp_atk", 10)),
			"sp_def": int(mon.get("sp_def", 10)),
			"spd": int(mon.get("spd", 10)),
		},
	}


func set_gag_flag(gag_id: String, value: Variant = true, save_now: bool = false) -> void:
	var key := gag_id.strip_edges().to_lower()
	if key.is_empty():
		return
	gag_flags[key] = value
	if save_now:
		save_game()


func get_gag_flag(gag_id: String, default_val: Variant = false) -> Variant:
	var key := gag_id.strip_edges().to_lower()
	if key.is_empty() or not gag_flags.has(key):
		return default_val
	return gag_flags[key]


func has_gag_flag(gag_id: String) -> bool:
	var key := gag_id.strip_edges().to_lower()
	if key.is_empty() or not gag_flags.has(key):
		return false
	var v: Variant = gag_flags[key]
	if v is bool:
		return v
	if v is int:
		return int(v) > 0
	if v is String:
		return not str(v).is_empty()
	return v != null


func has_amber_drive_sprocket() -> bool:
	return (
		(int(bag.get("amber_drive_sprocket", 0)) > 0 or bool(get_flag(StoryFlags.BIKE_RECOVERED, false)))
		and (bool(get_flag(StoryFlags.SYNDICATE_SPROCKET_RECOVERED, false)) or bool(get_flag(StoryFlags.BIKE_RECOVERED, false)))
		and not bool(get_flag(StoryFlags.OWN_PALEO_BIKE, false))
	)


func grant_amber_drive_sprocket(save_now: bool = false) -> bool:
	var already := bool(get_flag(StoryFlags.SYNDICATE_SPROCKET_RECOVERED, false))
	bag["amber_drive_sprocket"] = 1
	set_flag(StoryFlags.SYNDICATE_SPROCKET_RECOVERED, true, false)
	set_flag(StoryFlags.BIKE_RECOVERED, true, false)
	if MissionManager != null and MissionManager.has_method("advance_paleo_bike_sprocket_recovered"):
		MissionManager.advance_paleo_bike_sprocket_recovered()
	if save_now:
		save_game()
	return not already


func consume_amber_drive_sprocket(save_now: bool = false) -> void:
	bag.erase("amber_drive_sprocket")
	bag.erase("recovered_paleo_bike")
	if save_now:
		save_game()


func revoke_bicycle() -> void:
	bag.erase("bicycle")
	bag.erase("paleo_bike")
	bag.erase("recovered_paleo_bike")
	set_flag(StoryFlags.OWN_PALEO_BIKE, false, false)
	set_flag(StoryFlags.HAS_BICYCLE, false, false)
	set_flag(StoryFlags.BIKE_HEIST_ACTIVE, false, false)
	set_flag(StoryFlags.BIKE_RECOVERED, false, false)
	set_flag(StoryFlags.BIKE_HEIST_CLEARED, false, false)
	set_riding_bicycle(false)


func grant_bicycle(save_now: bool = false, show_banner: bool = true) -> bool:
	var already := has_bicycle()
	bag.erase("amber_drive_sprocket")
	bag.erase("recovered_paleo_bike")
	bag["bicycle"] = maxi(1, int(bag.get("bicycle", 0)))
	bag["paleo_bike"] = maxi(1, int(bag.get("paleo_bike", 0)))
	set_flag(StoryFlags.OWN_PALEO_BIKE, true, false)
	set_flag(StoryFlags.HAS_BICYCLE, true, false)
	set_flag(StoryFlags.BIKE_HEIST_ACTIVE, false, false)
	set_flag(StoryFlags.BIKE_HEIST_CLEARED, true, false)
	if registered_key_item.is_empty():
		registered_key_item = "bicycle"
	if not already:
		bicycle_obtained.emit()
		if show_banner and _should_show_item_obtained_banner():
			HUDToastManager.show_item_obtained("bicycle", 1, "received", true, "Paleo-Bike")
	if save_now:
		save_game()
	return not already


func set_riding_bicycle(active: bool) -> void:
	if is_riding_bicycle == active:
		return
	is_riding_bicycle = active
	bicycle_state_changed.emit(is_riding_bicycle)


func is_non_holdable_key_or_tm(item_id: String) -> bool:
	var key := item_id.strip_edges().to_lower()
	if key.is_empty() or key.begins_with("tm_"):
		return true
	if BOTANY_ITEMS.has(key) and bool((BOTANY_ITEMS[key] as Dictionary).get("is_key_item", false)):
		return true
	if KEY_ITEMS_CATALOG.has(key):
		return true
	return key in [
		"running_shoes", "bicycle", "old_paleo_rod", "good_paleo_rod", "super_paleo_rod",
		"bone_flute", "cosmic_meteorite", "challenger_beacon", "mount_whistle",
		"shiny_charm", "oval_charm", "starlight_tablet", "amber_pickaxe", "relic_radar",
		"grand_accord_crown", "infinite_resonance_splicers", "tricore_splicer",
		"dna_splicers", "n_solarizer", "n_lunarizer", "reins_of_unity",
		"prison_bottle", "gracidea", "reveal_glass",
		"ptero_whistle", "synapse_dampener", "hive_mind_master_emblem",
		"relic_shards", "expedition_ore", "amber_shards",
	]


func _apply_held_item_transition_hooks(mon: Dictionary, new_item: String, prev_item: String) -> Dictionary:
	# Reversible Preservation Society Suppressor Plate -> ARMORED variant & Battle Armor ability!
	if new_item == AnomalyVariantDB.SUPPRESSOR_PLATE_ITEM_ID:
		if str(mon.get("pre_armor_variant", "")).is_empty() and str(mon.get("anomaly_variant", "")) != AnomalyVariantDB.VARIANT_ARMORED:
			mon["pre_armor_variant"] = str(mon.get("anomaly_variant", ""))
		if str(mon.get("pre_armor_ability", "")).is_empty():
			mon["pre_armor_ability"] = str(mon.get("ability", ""))
		mon["anomaly_variant"] = AnomalyVariantDB.VARIANT_ARMORED
		mon["ability"] = "battle_armor"
		mon["ability_id"] = "battle_armor"
		_recalculate_member_stats(mon)
		record_anomaly_encounter(str(mon.get("species_id", "")), AnomalyVariantDB.VARIANT_ARMORED, true, false, bool(mon.get("is_shiny", false)))
	elif prev_item == AnomalyVariantDB.SUPPRESSOR_PLATE_ITEM_ID:
		mon["anomaly_variant"] = str(mon.get("pre_armor_variant", ""))
		if not str(mon.get("pre_armor_ability", "")).is_empty():
			var prev_ab := str(mon.get("pre_armor_ability", ""))
			mon["ability"] = prev_ab
			mon["ability_id"] = prev_ab
		mon.erase("pre_armor_variant")
		mon.erase("pre_armor_ability")
		_recalculate_member_stats(mon)
	# Unified Legendary Held-Relic & Arceus Multitype Plate form hook!
	return LegendaryFormManager.on_held_item_changed(mon, new_item, prev_item, self)


func equip_held_item_from_bag(party_index: int, item_id: String, auto_save: bool = true) -> Dictionary:
	if party_index < 0 or party_index >= party.size():
		return { "ok": false, "reason": "invalid_index" }
	var key := item_id.strip_edges().to_lower()
	if key.is_empty() or int(bag.get(key, 0)) <= 0:
		return { "ok": false, "reason": "no_item" }
	if is_non_holdable_key_or_tm(key):
		return { "ok": false, "reason": "not_holdable" }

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
	var leg_form_res := _apply_held_item_transition_hooks(mon, key, prev_item)
	party_changed.emit()
	if auto_save:
		save_game()
	return { "ok": true, "equipped": key, "returned": prev_item, "form_change": leg_form_res }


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
	_apply_held_item_transition_hooks(mon, "", prev_item)
	bag[prev_item] = int(bag.get(prev_item, 0)) + 1
	party_changed.emit()
	if auto_save:
		save_game()
	return prev_item


func move_party_held_item(from_idx: int, to_idx: int, auto_save: bool = true) -> Dictionary:
	## Authentic Pokémon Party Menu "MOVE ITEM": transfers or swaps held items directly
	## between two living party members without needing to detour through the Bag!
	if from_idx == to_idx or from_idx < 0 or from_idx >= party.size() or to_idx < 0 or to_idx >= party.size():
		return { "ok": false, "reason": "invalid_slot" }
	var src_mon: Dictionary = party[from_idx]
	var dst_mon: Dictionary = party[to_idx]
	if bool(src_mon.get("is_egg", false)) or bool(dst_mon.get("is_egg", false)):
		return { "ok": false, "reason": "is_egg" }
	var src_item: String = str(src_mon.get("held_item", "")).strip_edges().to_lower()
	if src_item.is_empty():
		return { "ok": false, "reason": "no_item" }
	var dst_item: String = str(dst_mon.get("held_item", "")).strip_edges().to_lower()
	var taken_src := unequip_held_item_to_bag(from_idx, false)
	if taken_src.is_empty():
		return { "ok": false, "reason": "unequip_failed" }
	var taken_dst := ""
	if not dst_item.is_empty():
		taken_dst = unequip_held_item_to_bag(to_idx, false)
	var eq1 := equip_held_item_from_bag(to_idx, taken_src, false)
	if not bool(eq1.get("ok", false)):
		# Roll back cleanly if equipping failed
		equip_held_item_from_bag(from_idx, taken_src, false)
		if not taken_dst.is_empty():
			equip_held_item_from_bag(to_idx, taken_dst, false)
		return { "ok": false, "reason": "equip_failed" }
	if not taken_dst.is_empty():
		equip_held_item_from_bag(from_idx, taken_dst, false)
	party_changed.emit()
	if auto_save:
		save_game()
	return {
		"ok": true,
		"moved_item": taken_src,
		"swapped_item": taken_dst,
		"from_name": str(src_mon.get("display_name", "Partner")),
		"to_name": str(dst_mon.get("display_name", "Partner")),
	}


func get_item_bag_pocket_name(item_id: String) -> String:
	## Resolves the exact Amber Epoch 7-Pocket Bag category name for Pokémon pickup notices.
	var key := item_id.strip_edges().to_lower()
	if PokeBallDatabase.is_ball_item(key):
		return "POKEBALLS"
	if BOTANY_ITEMS.has(key) and bool((BOTANY_ITEMS[key] as Dictionary).get("is_key_item", false)):
		return "KEY ITEMS"
	if KEY_ITEMS_CATALOG.has(key) or key in ["running_shoes", "bicycle", "old_paleo_rod", "good_paleo_rod", "super_paleo_rod", "bone_flute", "cosmic_meteorite", "challenger_beacon", "mount_whistle", "shiny_charm", "oval_charm", "starlight_tablet", "dna_splicer", "amber_splicer", "prime_splicer", "super_splicer", "helix_reverser", "dna_reverser", "amber_reverser", "infinite_resonance_splicers"]:
		return "KEY ITEMS"
	if key in ["fossilized_sap_chunk", "slightly_warm_rock"] or key.contains("nugget") or key.contains("pearl") or key.contains("scale") or key.contains("shard"):
		return "TREASURES"
	if key.begins_with("tm_") or key.contains("fossil"):
		return "FOSSILS & TMS"
	if BOTANY_ITEMS.has(key) or EV_BERRIES.has(key) or key.contains("berry") or key.contains("honey") or key.contains("mulch"):
		return "BERRIES & SAP"
	if HELD_RELIC_CATALOG.has(key) or EVOLUTION_RELICS.has(key) or key.ends_with("_plate") or key.ends_with("_relic") or key.ends_with("_stone"):
		return "HELD RELICS"
	if RECOVERY_ITEMS.has(key) or VITAMINS.has(key) or FIELD_HUNTING_ITEMS.has(key) or key.ends_with("_mint") or key in ["amber_nectar", "ability_capsule", "ability_patch", "rare_candy", "escape_rope"]:
		return "MEDICINE"
	return "MEDICINE"


func can_use_escape_rope(scene_node: Node = null) -> Dictionary:
	## Authentic Pokémon Escape Rope check: works strictly inside caves, ruins, grottos, sanctuaries,
	## Society HQ, and deep dungeons; blocked outdoors, in cozy town buildings, and in Elite Four / Gym gauntlets!
	if int(bag.get("escape_rope", 0)) <= 0:
		return { "ok": false, "reason": "no_item", "message": "You don't have an Escape Rope!" }
	var cur: Node = scene_node
	if cur == null and get_tree() != null:
		cur = get_tree().current_scene
	var sp := str(cur.scene_file_path).to_lower() if cur != null else ""
	var zid := current_zone_id.strip_edges().to_lower()
	# Block town buildings, story rooms, and locked Elite Four / Gym gauntlets (just like official Pokémon!)
	for deny_kw in ["player_bedroom", "player_house", "valencius_lab", "medbay", "med_bay", "pokemon_center", "mart", "shop", "museum", "nursery", "cottage", "guildhall", "colosseum", "council", "hall_of_epochs", "gym", "spire_climax"]:
		if sp.contains(deny_kw) or zid.contains(deny_kw):
			return {
				"ok": false,
				"reason": "not_dungeon",
				"message": "Prof. von Valencius's words echoed... You can only use an Escape Rope inside caves, ruins, or dungeons!",
			}
	var is_escapable := false
	if cur != null:
		if cur is HiddenGrottoInterior or cur is LegendarySanctuaryChamber:
			is_escapable = true
		elif cur.has_method("get") and str(cur.get("room_preset")).to_lower() in ["cave", "ruin", "syndicate_hq", "dungeon", "sanctuary"]:
			is_escapable = true
	if not is_escapable:
		for kw in ["cave", "cavern", "tunnel", "grotto", "sanctuary", "shrine", "ruin", "syndicate_hq", "obsidian_syndicate", "rift", "chasm", "trench", "hollow", "dungeon", "depths", "ossuary", "crater_core"]:
			if sp.contains(kw) or zid.contains(kw):
				is_escapable = true
				break
	if not is_escapable:
		return {
			"ok": false,
			"reason": "outdoors",
			"message": "Prof. von Valencius's words echoed... You can only use an Escape Rope inside caves, ruins, or dungeons!",
		}
	var target_scene: String = str(last_building_exit.get("scene_path", ""))
	var target_l := target_scene.to_lower()
	# Guard against self-looping back into the same cave or an indoor building!
	if not target_scene.is_empty():
		var bad_exit := (not sp.is_empty() and target_l == sp)
		if not bad_exit:
			for bad_kw in ["medbay", "med_bay", "bedroom", "house", "lab", "museum", "nursery", "gym", "council", "hall_of_epochs", "grotto", "sanctuary", "shrine", "cavern", "cave"]:
				if target_l.contains(bad_kw):
					bad_exit = true
					break
		if bad_exit:
			target_scene = ""
	var uses_building_exit := not target_scene.is_empty()
	if target_scene.is_empty():
		target_scene = last_heal_scene_path
	if target_scene.is_empty() or target_scene.to_lower() == sp:
		target_scene = "res://scenes/overworld/basalt_haven.tscn"
	return {
		"ok": true,
		"target_scene": target_scene,
		"uses_building_exit": uses_building_exit,
		"message": "Used Escape Rope! Climbing back to the entrance...",
	}


func use_escape_rope(scene_node: Node = null, auto_save: bool = true) -> Dictionary:
	var chk := can_use_escape_rope(scene_node)
	if not bool(chk.get("ok", false)):
		return chk
	bag["escape_rope"] = maxi(0, int(bag.get("escape_rope", 0)) - 1)
	if int(bag["escape_rope"]) == 0:
		bag.erase("escape_rope")
	if is_riding_bicycle:
		set_riding_bicycle(false)
	if bool(chk.get("uses_building_exit", false)) and not last_building_exit.is_empty():
		_pending_building_exit_restore = true
	if auto_save:
		save_game()
	return chk


# ==============================================================================
# Anomaly Variant System (Creation, Paleodex, Trophy Room & Bogstilt Purification)
# ==============================================================================

func create_anomaly_creature(
	species_id: String,
	level: int,
	variant_id: String,
	is_shiny_override: bool = false
) -> Dictionary:
	var mon := create_creature(species_id, level)
	mon["is_shiny"] = is_shiny_override
	var vk := AnomalyVariantDB.sanitize_variant(variant_id)
	if not vk.is_empty():
		AnomalyVariantDB.apply_variant_to_creature_dict(mon, vk, true)
		_recalculate_member_stats(mon)
		mon["hp"] = int(mon.get("max_hp", 20))
	return mon


func record_anomaly_encounter(
	species_id: String,
	variant_id: String,
	caught: bool = false,
	defeated: bool = false,
	is_shiny_flag: bool = false
) -> Dictionary:
	var vk := AnomalyVariantDB.sanitize_variant(variant_id)
	var sp := species_id.strip_edges().to_lower()
	if vk.is_empty() or sp.is_empty():
		return {}
	var cid := AnomalyVariantDB.find_catalog_id(sp, vk)
	var existing: Dictionary = (anomaly_dex.get(cid, {}) as Dictionary).duplicate(true)
	existing["catalog_id"] = cid
	existing["species_id"] = sp
	existing["variant"] = vk
	existing["seen"] = true
	existing["caught"] = bool(existing.get("caught", false)) or caught
	existing["defeated"] = bool(existing.get("defeated", false)) or defeated
	existing["shiny"] = bool(existing.get("shiny", false)) or is_shiny_flag
	if not existing.has("purified"):
		existing["purified"] = false
	anomaly_dex[cid] = existing
	anomaly_dex_updated.emit(cid, existing.duplicate(true))

	# Register defeated/captured Anomaly Bosses into Trophy Room plaques/statues!
	if caught or defeated:
		var plaque_title := "%s %s PLAQUE" % [vk, sp.to_upper()]
		var display_title := "%s %s" % [AnomalyVariantDB.get_variant_data(vk).get("display_name", vk), sp.capitalize()]
		for cat in AnomalyVariantDB.ANOMALY_CATALOG:
			if str(cat.get("catalog_id", "")) == cid:
				plaque_title = str(cat.get("trophy_plaque", plaque_title))
				display_title = str(cat.get("title", display_title))
				break
		var status_str := "captured" if caught else str((anomaly_trophies.get(cid, {}) as Dictionary).get("status", "defeated"))
		var plaque := {
			"catalog_id": cid,
			"species_id": sp,
			"variant": vk,
			"title": display_title,
			"plaque": plaque_title,
			"status": status_str,
			"unlocked_at": int(Time.get_unix_time_from_system()),
		}
		anomaly_trophies[cid] = plaque
		anomaly_trophy_unlocked.emit(cid, plaque.duplicate(true))

	return existing.duplicate(true)


func get_anomaly_trophy_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for raw_p in anomaly_trophies.values():
		if raw_p is Dictionary:
			out.append((raw_p as Dictionary).duplicate(true))
	return out


func purify_eclipse_creature(party_index: int, keep_eclipse: bool = false, auto_save: bool = true) -> Dictionary:
	## Bogstilt Resonance Lab (Purification Chamber equivalent):
	## Lets the trainer either Keep Eclipse (retaining Shadow moves + inverted obsidian aura)
	## OR Purify in radiant golden light (clears ECLIPSE, grants purified_eclipse ribbon + Psycho Boost!).
	if party_index < 0 or party_index >= party.size():
		return { "ok": false, "reason": "invalid_index" }
	var mon: Dictionary = party[party_index]
	var cur_var := AnomalyVariantDB.resolve_effective_variant(mon)
	if cur_var != AnomalyVariantDB.VARIANT_ECLIPSE:
		return { "ok": false, "reason": "not_eclipse" }

	if keep_eclipse:
		mon["eclipse_kept_by_choice"] = true
		party_changed.emit()
		if auto_save:
			save_game()
		return { "ok": true, "action": "kept_eclipse", "creature": mon }

	# Radiant Golden Purification Sequence!
	if AnomalyAudioManager != null:
		AnomalyAudioManager.play_anomaly_sfx("purify_chime", AnomalyVariantDB.VARIANT_ECLIPSE)
	mon["anomaly_variant"] = AnomalyVariantDB.VARIANT_NONE
	mon["purified_eclipse"] = true
	mon["eclipse_kept_by_choice"] = false
	# Authentic XD001 Lugia touch: Shadow Blast transforms into Psycho Boost upon Purification!
	if mon.get("moves") is Array:
		var mvs: Array = (mon["moves"] as Array).duplicate()
		var sb_idx := mvs.find("shadow_blast")
		if sb_idx >= 0:
			mvs[sb_idx] = "psycho_boost"
		elif not mvs.has("psycho_boost"):
			if mvs.size() < 4:
				mvs.append("psycho_boost")
			else:
				mvs[0] = "psycho_boost"
		mon["moves"] = mvs
	if mon.get("learned_moves") is Array:
		var lm: Array = (mon["learned_moves"] as Array).duplicate()
		if not lm.has("psycho_boost"):
			lm.append("psycho_boost")
		mon["learned_moves"] = lm
	_recalculate_member_stats(mon)
	mon["hp"] = int(mon.get("max_hp", mon.get("hp", 20)))

	var cid := AnomalyVariantDB.find_catalog_id(str(mon.get("species_id", "")), AnomalyVariantDB.VARIANT_ECLIPSE)
	var dex_entry: Dictionary = (anomaly_dex.get(cid, {
		"catalog_id": cid,
		"species_id": str(mon.get("species_id", "")).to_lower(),
		"variant": AnomalyVariantDB.VARIANT_ECLIPSE,
		"seen": true,
		"caught": true,
	}) as Dictionary).duplicate(true)
	dex_entry["purified"] = true
	anomaly_dex[cid] = dex_entry
	anomaly_dex_updated.emit(cid, dex_entry.duplicate(true))
	eclipse_purified.emit(party_index, mon.duplicate(true))
	party_changed.emit()
	if auto_save:
		save_game()
	return { "ok": true, "action": "purified", "creature": mon }


func get_species_era(species_id: String) -> String:
	var key := species_id.strip_edges().to_lower()
	if SPECIES_ERA_MAP.has(key):
		return str(SPECIES_ERA_MAP[key])
	if TyranidSpeciesDB.is_tyranid(key):
		return "Swarm"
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

func set_weather(weather: int, duration: float = 15.0, force_override: bool = false) -> void:
	if weather == Weather.NONE or duration <= 0.0:
		clear_weather()
		return
	# Extreme Primal Weather (Desolate Land / Primordial Sea / Delta Stream) cannot be overwritten by standard weather moves!
	if not force_override and is_inside_tree() and get_tree() != null:
		var extreme_lock := ""
		for grp in ["player_battlers", "enemy_battlers"]:
			for nd in get_tree().get_nodes_in_group(grp):
				if nd is ArenaBattler and is_instance_valid(nd):
					var ab := nd as ArenaBattler
					if ab.hp > 0 and ab.state != ArenaBattler.State.FAINT:
						var ab_id := AbilityManager.normalize_id(ab.ability)
						if ab_id in ["desolate_land", "primordial_sea", "delta_stream"]:
							extreme_lock = ab_id
							break
			if not extreme_lock.is_empty():
				break
		if extreme_lock == "desolate_land" and weather != Weather.SUN:
			return
		if extreme_lock == "primordial_sea" and weather != Weather.RAIN:
			return
		if extreme_lock == "delta_stream":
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


func clear_side_screen(side: String, screen_id: String) -> bool:
	if not battle_screens.has(side):
		return false
	var key := screen_id.strip_edges().to_lower()
	var sc: Dictionary = battle_screens[side]
	if not sc.has(key) or float(sc[key]) <= 0.0:
		return false
	sc[key] = 0.0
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


func clear_trick_room() -> bool:
	if trick_room_time_left <= 0.0:
		return false
	trick_room_time_left = 0.0
	trick_room_changed.emit(false, 0.0)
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
	turn_based_field_timers_paused = false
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
	return shiny_charm_awarded or int(bag.get("shiny_charm", 0)) > 0 or has_prismatic_amber_charm()


func can_unlock_shiny_charm(required_paleodex_count: int = -1) -> bool:
	## Dual-Path Shiny Charm Eligibility:
	##   Path A — Paleodex completion (caught count >= required_paleodex_count, or full PALEODEX_CATALOG)
	##   Path B — Kindle Museum Trophy Wing Mastery (10 Accord Seals + both Post-Game Side Arcs cleared)
	if has_shiny_charm():
		return false

	# Path A: Paleodex completion
	var dex_complete: bool = false
	if required_paleodex_count > 0:
		dex_complete = int(get_paleodex_counts().get("caught", 0)) >= required_paleodex_count
	else:
		dex_complete = is_paleodex_complete()

	# Path B: Kindle Museum Trophy Wing mastery (10 Accord Seals + 2 Post-Game Side Arcs)
	var all_accords_cleared: bool = get_cleared_triple_boss_count() >= 10 or get_accord_fusion_seal_count() >= 10
	var both_side_arcs_cleared: bool = (
		int(side_story_progress.get("fractured_sky", 0)) >= 4
		and int(side_story_progress.get("echoes_of_the_accord", 0)) >= 4
	)
	var museum_complete: bool = all_accords_cleared and both_side_arcs_cleared

	return dex_complete or museum_complete


func grant_shiny_charm(auto_save: bool = false, banner_font: Font = null, pin_banner: bool = false) -> bool:
	## Awards the Shiny Charm Key Item, persists shiny_charm_awarded/has_shiny_charm,
	## and triggers the carved-bronze "KEY ITEM OBTAINED — SHINY CHARM" celebration banner!
	if has_shiny_charm():
		return false
	var unlock_path := "paleodex" if is_paleodex_complete() else "museum_mastery"
	shiny_charm_awarded = true
	bag["shiny_charm"] = maxi(1, int(bag.get("shiny_charm", 0)) + 1)
	if unlock_path == "paleodex":
		paleodex_completed.emit()
	shiny_charm_unlocked.emit(unlock_path)
	if SideStoryManager != null and SideStoryManager.is_inside_tree():
		SideStoryManager.show_side_story_banner(
			"shiny_charm",
			"KEY ITEM OBTAINED — SHINY CHARM",
			"Shiny odds tripled across overworld & arena encounters!",
			"KEY ITEM",
			true,
			0.0 if pin_banner else 4.2
		)
	elif banner_font != null or is_inside_tree():
		_show_shiny_charm_banner(banner_font)
	if auto_save:
		save_game()
	return true


func get_shiny_charm_total_rolls(bonus_rolls: int = 0) -> int:
	return maxi(1, 1 + maxi(0, bonus_rolls) + (SHINY_CHARM_EXTRA_ROLLS if has_shiny_charm() else 0))


func roll_shiny_odds(bonus_rolls: int = 0, allow_shiny: bool = true, base_odds: int = SHINY_BASE_ODDS) -> bool:
	## Standard multi-roll shiny check using SHINY_BASE_ODDS (4096) and SHINY_CHARM_EXTRA_ROLLS (+2).
	if not allow_shiny or base_odds <= 0:
		return false
	var total_rolls: int = get_shiny_charm_total_rolls(bonus_rolls)
	for _i in range(total_rolls):
		if randi_range(0, base_odds - 1) == 0:
			return true
	return false


func get_shiny_pity_cap() -> int:
	return CHARM_SHINY_PITY_GUARANTEE if has_shiny_charm() else SHINY_PITY_GUARANTEE


func get_shiny_pity_ramp_start() -> int:
	return CHARM_SHINY_PITY_RAMP_START if has_shiny_charm() else SHINY_PITY_RAMP_START


func get_effective_shiny_odds_denominator(shiny_odds: int = BASE_SHINY_ODDS, _is_boosted_source: bool = false) -> int:
	if shiny_odds <= 0:
		return 0
	var charm: bool = has_shiny_charm()
	var base_d: int = BASE_SHINY_ODDS if (shiny_odds == BASE_SHINY_ODDS or shiny_odds == BOOSTED_SHINY_ODDS) else shiny_odds
	if charm:
		return maxi(1, int(round(float(base_d) / float(1 + SHINY_CHARM_EXTRA_ROLLS))))
	return base_d


func get_effective_shiny_probability(shiny_odds: int = BASE_SHINY_ODDS, is_boosted_source: bool = false, _pity_count_override: int = -1) -> float:
	## Authentic modern Pokemon shiny probability:
	## - Base Wild / Legendary / Alpha (no Charm): 1 / 4096 (0.0244%)
	## - With Shiny Charm (+2 extra rolls):        3 / 4096 (~1 / 1365, 0.0732%)
	var denom := get_effective_shiny_odds_denominator(shiny_odds, is_boosted_source)
	if denom <= 0:
		return 0.0
	return clampf(1.0 / float(denom), 0.0, 1.0)


const LEGENDARY_SHINY_POOL: Array[String] = [
	# Iconic Legendaries & Exclusive Anomalies (Rayquaza & Quetzalquaza excluded: each has its own 50% shiny roll!)
	"groudon", "jirachi", "arceus",
	"fulguiraptor", "shadow_lugia", "apex_shadow_ho_oh",
	"primal_dialga", "eternatus",
	# 3 Story Fossil Legendaries
	"ignition_fossil", "conduit_fossil", "extinction_fossil",
	# Remaining 12 Original Amber Epoch Legendaries & Mythicals
	"pyrotitan", "zephyrodon", "kretaclaw", "glaciopleur",
	"mireloth", "sylvasaur", "bronzolith", "aetherwing",
	"ochregeist", "ambrix", "chicxulux", "accordia",
]

## Special favorites with a dedicated 50% shiny encounter chance — excluded from the random guaranteed shiny pool!
const FIFTY_PERCENT_SHINY_LEGENDARIES: Array[String] = [
	"rayquaza",
	"rayquaza_mega",
	"quetzalquaza",
]


static var _all_legendary_pool_cache: Array[String] = []
static var _all_legendary_set_cache: Dictionary = {}

const NON_CATCHABLE_LEGENDARY_FORMS: Array[String] = [
	"necrozma_ultra",
	"eternatus_eternamax",
	"armored_mewtwo",
]


func _ensure_all_legendary_pool_loaded() -> void:
	if not _all_legendary_pool_cache.is_empty():
		return
	var seen: Dictionary = {}
	for base_sp: String in LEGENDARY_SHINY_POOL:
		var k := _normalize_legendary_shiny_id(base_sp)
		if not k.is_empty() and not NON_CATCHABLE_LEGENDARY_FORMS.has(k) and not FIFTY_PERCENT_SHINY_LEGENDARIES.has(k) and not seen.has(k):
			seen[k] = true
			_all_legendary_pool_cache.append(k)
	# Include all 154+ Canon Legendary & Mythical domains (excluding Rayquaza/Quetzalquaza which have dedicated 50% rolls,
	# and non-legendary Chrono-Rift fan favorites like Dragonite/Tyranitar/Volcarona/Rotom which remain breedable & non-legendary!)
	const NON_LEGENDARY_RIFT_SPECIES: Array[String] = ["dragonite", "tyranitar", "volcarona", "rotom"]
	const CANON_DOMAINS_PATH := "res://data/legendary_canon_domains.json"
	if FileAccess.file_exists(CANON_DOMAINS_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CANON_DOMAINS_PATH))
		var dom_dict: Dictionary = {}
		if parsed is Dictionary:
			var pd := parsed as Dictionary
			dom_dict = (pd["domains"] as Dictionary) if (pd.has("domains") and pd["domains"] is Dictionary) else pd
		for raw_sp in dom_dict.keys():
			var k := _normalize_legendary_shiny_id(str(raw_sp))
			if not k.is_empty() and not NON_LEGENDARY_RIFT_SPECIES.has(k) and not NON_CATCHABLE_LEGENDARY_FORMS.has(k) and not FIFTY_PERCENT_SHINY_LEGENDARIES.has(k) and not seen.has(k):
				seen[k] = true
				_all_legendary_pool_cache.append(k)
	# Include all Roaming Legendaries
	const ROAMERS_PATH := "res://data/roaming_legendaries.json"
	if FileAccess.file_exists(ROAMERS_PATH):
		var r_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROAMERS_PATH))
		if r_parsed is Dictionary and (r_parsed as Dictionary).get("roamers") is Array:
			for r_entry in ((r_parsed as Dictionary)["roamers"] as Array):
				if r_entry is Dictionary:
					var k := _normalize_legendary_shiny_id(str((r_entry as Dictionary).get("species_id", "")))
					if not k.is_empty() and not NON_CATCHABLE_LEGENDARY_FORMS.has(k) and not FIFTY_PERCENT_SHINY_LEGENDARIES.has(k) and not seen.has(k):
						seen[k] = true
						_all_legendary_pool_cache.append(k)
	_all_legendary_set_cache = seen.duplicate()
	# Ensure boss-only & 50%-roll legendaries are still recognized as legendary for silhouetting/UI
	for boss_f: String in NON_CATCHABLE_LEGENDARY_FORMS:
		_all_legendary_set_cache[boss_f] = true
	for fav_leg: String in FIFTY_PERCENT_SHINY_LEGENDARIES:
		_all_legendary_set_cache[fav_leg] = true


func get_all_legendary_shiny_pool() -> Array[String]:
	_ensure_all_legendary_pool_loaded()
	return _all_legendary_pool_cache


func is_legendary_species(species_id: String) -> bool:
	var raw := species_id.strip_edges().to_lower()
	if raw.is_empty():
		return false
	_ensure_all_legendary_pool_loaded()
	var norm := _normalize_legendary_shiny_id(raw)
	if _all_legendary_set_cache.has(raw) or _all_legendary_set_cache.has(norm):
		return true
	if OriginalLegendariesDB.is_original_legendary(raw):
		return true
	var sp_data := get_species_data(raw)
	if not sp_data.is_empty():
		if bool(sp_data.get("is_legendary", false)) or bool(sp_data.get("is_mythical", false)):
			return true
		var tier := str(sp_data.get("tier", sp_data.get("rarity", ""))).strip_edges().to_lower()
		if tier in ["legendary", "mythical", "ultra_beast", "sub_legendary", "apex_legendary"]:
			return true
	return false


func _normalize_legendary_shiny_id(species_id: String) -> String:
	var key := species_id.strip_edges().to_lower()
	if key == "shadow_ho_oh":
		return "apex_shadow_ho_oh"
	return key


func get_destined_shiny_legendary() -> String:
	var chosen: String = str(get_flag("destined_shiny_legendary", "")).strip_edges().to_lower()
	var pool := get_all_legendary_shiny_pool()
	if (chosen.is_empty() or FIFTY_PERCENT_SHINY_LEGENDARIES.has(chosen)) and not pool.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		chosen = pool[rng.randi() % pool.size()]
		set_flag("destined_shiny_legendary", chosen, false)
	return chosen


func is_destined_shiny_legendary(_species_id: String) -> bool:
	## Authentic Pokemon rules: no free guaranteed shiny legendaries — all legendaries roll standard 1/4096 odds!
	return false


func get_legendary_shiny_pity_count() -> int:
	return maxi(0, legendary_shiny_pity_counter)


func set_legendary_shiny_pity_count(count: int) -> void:
	legendary_shiny_pity_counter = maxi(0, count)


func get_legendary_shiny_pity_ramp_start() -> int:
	return CHARM_LEGENDARY_SHINY_PITY_RAMP_START if has_shiny_charm() else LEGENDARY_SHINY_PITY_RAMP_START


func get_legendary_shiny_pity_cap() -> int:
	return CHARM_LEGENDARY_SHINY_PITY_GUARANTEE if has_shiny_charm() else LEGENDARY_SHINY_PITY_GUARANTEE


func get_legendary_shiny_probability(pity_count_override: int = -1, base_denom: int = SHINY_BASE_ODDS, extra_rolls: int = 0) -> float:
	## Authentic 1/4096 (3/4096 with Shiny Charm) Legendary shiny odds + dedicated Legendary Bad-Luck Pity:
	## - No Charm: ramps smoothly from encounter 1024 -> 100% guarantee at 2048.
	## - With Shiny Charm: ramps smoothly from encounter 512 -> 100% guarantee at 1024.
	var denom: int = maxi(1, base_denom)
	var total_rolls: int = get_shiny_charm_total_rolls(maxi(0, extra_rolls))
	var base_p: float = clampf(1.0 - pow(1.0 - (1.0 / float(denom)), float(total_rolls)), 0.0, 1.0)
	var pity: int = get_legendary_shiny_pity_count() if pity_count_override < 0 else maxi(0, pity_count_override)
	var pity_cap: int = get_legendary_shiny_pity_cap()
	var ramp_start: int = get_legendary_shiny_pity_ramp_start()
	if pity_cap > 0 and pity + 1 >= pity_cap:
		return 1.0
	if pity_cap > ramp_start and pity >= ramp_start:
		var span: float = maxf(1.0, float(pity_cap - ramp_start))
		var t: float = clampf(float(pity - ramp_start + 1) / span, 0.0, 1.0)
		return clampf(lerpf(base_p, 1.0, t * t), base_p, 1.0)
	return base_p


func roll_legendary_shiny(species_id: String, bonus_rolls: int = 0, base_denom: int = SHINY_BASE_ODDS, track_pity: bool = true) -> bool:
	var key := _normalize_legendary_shiny_id(species_id)
	# 0. Rayquaza & Quetzalquaza: dedicated exact 50% shiny roll (independent of Legendary pity!)
	if FIFTY_PERCENT_SHINY_LEGENDARIES.has(key):
		if has_flag("shiny_locked_legendary_" + key):
			return true
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		return rng.randf() < 0.50

	# 1. Previously encountered/revealed Shiny Legendary stays Shiny until caught or defeated!
	if not key.is_empty() and has_flag("shiny_locked_legendary_" + key):
		return true

	# 2. Authentic 1/4096 (3/4096 w/ Shiny Charm) + dedicated Legendary Shiny Pity (1024->2048 / 512->1024 w/ Charm)
	var prev_pity: int = get_legendary_shiny_pity_count()
	var prob: float = get_legendary_shiny_probability(prev_pity, base_denom, maxi(0, bonus_rolls))
	var rolled_shiny: bool = (prob >= 1.0) or (randf() < prob)
	if rolled_shiny:
		if track_pity:
			set_legendary_shiny_pity_count(0)
		shiny_rolled.emit(key, prev_pity)
		return true
	if track_pity:
		set_legendary_shiny_pity_count(prev_pity + 1)
	return false


func roll_is_shiny(
	shiny_odds_or_bonus_rolls: int = -1,
	is_boosted_or_allow_shiny: Variant = null,
	track_pity: bool = true,
	species_hint: String = "",
	extra_rerolls: int = 0,
	allow_shiny: bool = true
) -> bool:
	## Dual-signature shiny roller using authentic modern Pokemon odds:
	##  - Base rate: 1 / 4096 (1 roll)
	##  - With Shiny Charm: +2 extra rolls -> 3 / 4096 (~1 / 1365)
	if not allow_shiny:
		return false

	# Bonus-roll + shiny-lock signature: roll_is_shiny(bonus_rolls, not shiny_locked)
	if shiny_odds_or_bonus_rolls >= 0 and shiny_odds_or_bonus_rolls <= 10 and species_hint.is_empty() and extra_rerolls == 0:
		var eff_allow: bool = true if is_boosted_or_allow_shiny == null else bool(is_boosted_or_allow_shiny)
		return roll_shiny_odds(shiny_odds_or_bonus_rolls, eff_allow, SHINY_BASE_ODDS)

	var shiny_odds: int = BASE_SHINY_ODDS if shiny_odds_or_bonus_rolls < 0 else maxi(BASE_SHINY_ODDS, shiny_odds_or_bonus_rolls)
	if shiny_odds <= 0:
		return false
	var charm_extra := SHINY_CHARM_EXTRA_ROLLS if has_shiny_charm() else 0
	var total_rolls: int = maxi(1, 1 + maxi(0, extra_rerolls) + charm_extra)
	var rolled_shiny: bool = false
	for _r in range(total_rolls):
		if randi_range(0, shiny_odds - 1) == 0:
			rolled_shiny = true
			break
	if rolled_shiny:
		var prev_pity: int = shiny_pity_counter
		if track_pity:
			shiny_pity_counter = 0
		shiny_rolled.emit(species_hint, prev_pity)
		return true
	if track_pity:
		shiny_pity_counter += 1
	return false


func get_lead_party_level() -> int:
	for mon in party:
		if not bool(mon.get("is_egg", false)):
			return maxi(1, int(mon.get("level", 5)))
	return 5


func is_repel_active() -> bool:
	return active_repel_steps > 0


func is_amber_lure_active() -> bool:
	return active_lure_steps > 0


func use_field_hunting_item(item_id: String, auto_save: bool = false) -> Dictionary:
	var key := item_id.strip_edges().to_lower()
	if not FIELD_HUNTING_ITEMS.has(key):
		return { "ok": false, "reason": "unknown_item" }
	var qty: int = int(bag.get(key, 0))
	if qty <= 0:
		return { "ok": false, "reason": "not_owned" }
	var spec: Dictionary = FIELD_HUNTING_ITEMS[key] as Dictionary
	var kind: String = str(spec.get("kind", ""))
	var steps: int = int(spec.get("steps", 0))
	if kind != "repel" and kind != "lure":
		return { "ok": false, "reason": "not_usable" }

	bag[key] = qty - 1
	if int(bag[key]) <= 0:
		bag.erase(key)

	var disp: String = str(spec.get("display_name", key.capitalize()))
	var notice: String = ""
	if kind == "repel":
		active_repel_steps = steps
		active_repel_item = key
		notice = "%s active! Lower-level wild creatures will stay away (%d steps)." % [disp, steps]
	else:
		active_lure_steps = steps
		active_lure_item = key
		notice = "%s lit! +2 spawns, Rare Boost & +1 Shiny reroll (%d steps)." % [disp, steps]

	field_hunting_effect_changed.emit(kind, steps, notice)
	if auto_save:
		save_game()
	return { "ok": true, "kind": kind, "steps": steps, "notice": notice }


func advance_field_item_steps(step_count: int = 1) -> Dictionary:
	var delta_s := maxi(0, step_count)
	var expired: Array[String] = []
	if delta_s <= 0:
		return { "expired": expired }
	if active_repel_steps > 0:
		active_repel_steps = maxi(0, active_repel_steps - delta_s)
		if active_repel_steps == 0:
			var r_msg := "Your Repel's effect wore off."
			last_expired_repel_item = active_repel_item
			active_repel_item = ""
			expired.append("repel")
			field_hunting_effect_changed.emit("repel", 0, r_msg)
		else:
			field_hunting_effect_changed.emit("repel", active_repel_steps, "")
	if active_lure_steps > 0:
		active_lure_steps = maxi(0, active_lure_steps - delta_s)
		if active_lure_steps == 0:
			var l_msg := "Your Amber Lure's fragrance faded."
			active_lure_item = ""
			expired.append("lure")
			field_hunting_effect_changed.emit("lure", 0, l_msg)
		else:
			field_hunting_effect_changed.emit("lure", active_lure_steps, "")
	return { "expired": expired, "repel_steps": active_repel_steps, "lure_steps": active_lure_steps }


func pick_rare_egg_move_for_species(species_id: String) -> String:
	var valid: Array[String] = []
	for mid in RARE_EGG_MOVES_POOL:
		if MoveDatabase.get_move(mid) != null:
			valid.append(mid)
	if valid.is_empty():
		return "quick_attack"
	var h := absi((species_id + "_egg").hash() + randi())
	return valid[h % valid.size()]


func _now_monotonic_sec() -> float:
	return float(Time.get_ticks_msec()) * 0.001


func get_wild_alpha_cooldown_remaining(zone_id: String) -> float:
	var key := zone_id.strip_edges().to_lower()
	if key.is_empty() or not wild_alpha_zone_cooldown_until.has(key):
		return 0.0
	var until_sec: float = float(wild_alpha_zone_cooldown_until.get(key, 0.0))
	var rem: float = until_sec - _now_monotonic_sec()
	if rem <= 0.0:
		wild_alpha_zone_cooldown_until.erase(key)
		return 0.0
	return rem


func is_wild_alpha_on_cooldown(zone_id: String) -> bool:
	return get_wild_alpha_cooldown_remaining(zone_id) > 0.0


func start_wild_alpha_zone_cooldown(zone_id: String, duration_sec: float = -1.0) -> void:
	var key := zone_id.strip_edges().to_lower()
	if key.is_empty():
		return
	var dur: float = duration_sec if duration_sec >= 0.0 else BalanceConfig.get_active().wild_alpha_respawn_cooldown_sec
	wild_alpha_zone_cooldown_until[key] = _now_monotonic_sec() + dur


func clear_wild_alpha_zone_cooldown(zone_id: String = "") -> void:
	var key := zone_id.strip_edges().to_lower()
	if key.is_empty():
		wild_alpha_zone_cooldown_until.clear()
	else:
		wild_alpha_zone_cooldown_until.erase(key)


func is_static_alpha_available(static_alpha_id: String) -> bool:
	## Fixed / Static Landmark Alphas respawn on a 2 in-game day timer (separate from random Alpha cooldowns).
	var key := static_alpha_id.strip_edges().to_lower()
	if key.is_empty() or not static_alpha_cleared_day.has(key):
		return true
	var cleared_day: int = int(static_alpha_cleared_day.get(key, 0))
	var days_req: int = maxi(1, BalanceConfig.get_active().static_alpha_respawn_days)
	return (maxi(1, save_day_counter) - cleared_day) >= days_req


func mark_static_alpha_cleared(static_alpha_id: String, auto_save: bool = false) -> void:
	var key := static_alpha_id.strip_edges().to_lower()
	if key.is_empty():
		return
	static_alpha_cleared_day[key] = maxi(1, save_day_counter)
	if auto_save:
		save_game()


func upgrade_encounter_to_alpha(enc: Dictionary, zone_wild_cap: int = 5) -> Dictionary:
	## Promotes a wild encounter dictionary to an Overworld Alpha / Apex variant (Section 2B):
	##  - +6 to +8 levels above the zone's standard wild level cap
	##  - 1.35x nearest-neighbor overworld & battle sprite scale + glowing crimson eyes/aura
	##  - >= 3 guaranteed max IVs (31)
	##  - Guaranteed rare/mastered move outside normal level-up pool
	##  - 100% drop of 1-2 Relic Shards + Exp Candy on defeat or capture!
	var cfg: BalanceConfig = BalanceConfig.get_active()
	var sp_id := str(enc.get("species_id", "microrapt")).strip_edges().to_lower()
	var bonus_lv := randi_range(cfg.alpha_level_bonus_min, cfg.alpha_level_bonus_max)
	var base_cap := maxi(int(enc.get("level", zone_wild_cap)), zone_wild_cap)
	var new_lv := clampi(base_cap + bonus_lv, 4, MAX_LEVEL)
	enc["level"] = new_lv
	enc["is_alpha"] = true
	enc["overworld_scale"] = cfg.alpha_sprite_scale
	enc["battle_scale"] = cfg.alpha_sprite_scale
	enc["has_crimson_eyes"] = true
	enc["has_alpha_aura"] = true
	enc["has_dark_amber_aura"] = true
	CatchComboManager.apply_guaranteed_ivs(enc, maxi(3, cfg.alpha_min_perfect_ivs))

	var egg_mv := pick_rare_egg_move_for_species(sp_id)
	enc["rare_egg_move"] = egg_mv
	enc["alpha_mastered_move"] = egg_mv
	var mv_arr: Array = (enc.get("moves", []) as Array).duplicate()
	if not mv_arr.has(egg_mv):
		if mv_arr.size() >= MAX_MOVES:
			mv_arr[mv_arr.size() - 1] = egg_mv
		else:
			mv_arr.append(egg_mv)
	enc["moves"] = mv_arr

	var shard_cnt: int = randi_range(cfg.alpha_relic_shards_min, cfg.alpha_relic_shards_max)
	var candy_id: String = "exp_candy_l" if new_lv >= 30 else "exp_candy_m"
	var loot_id := ALPHA_LOOT_TABLE[randi() % ALPHA_LOOT_TABLE.size()]
	enc["alpha_relic_shards"] = shard_cnt
	enc["alpha_exp_candy_id"] = candy_id
	enc["alpha_loot_item"] = loot_id
	enc["guaranteed_drops"] = [candy_id, "amber_shard"]
	if str(enc.get("held_item", "")).is_empty() and HELD_RELIC_CATALOG.has(loot_id):
		enc["held_item"] = loot_id
	_recalculate_member_stats(enc)
	enc["hp"] = int(enc.get("max_hp", enc.get("hp", 20)))
	return enc


func is_paleodex_complete() -> bool:
	if PALEODEX_CATALOG.is_empty():
		return false
	for spec in PALEODEX_CATALOG:
		var sp_id := str(spec["id"]).strip_edges().to_lower()
		var entry := get_paleodex_entry(sp_id)
		if not bool(entry.get("caught", false)):
			return false
	return true


func is_regional_paleodex_complete() -> bool:
	## Public alias for regional Paleodex completion (gates Amber Preserve Shiny Haxorus sanctuary).
	return is_paleodex_complete()


func get_regional_paleodex_total_count() -> int:
	return PALEODEX_CATALOG.size()


func get_regional_paleodex_caught_count() -> int:
	var caught := 0
	for spec in PALEODEX_CATALOG:
		var sp_id := str(spec["id"]).strip_edges().to_lower()
		var entry := get_paleodex_entry(sp_id)
		if bool(entry.get("caught", false)):
			caught += 1
	return caught


func is_league_cleared() -> bool:
	return is_prime_sovereign or has_flag("act3_caldera_cleared")


func has_any_arceus_plate() -> bool:
	const PLATE_IDS: Array[String] = [
		"flame_plate", "splash_plate", "zap_plate", "meadow_plate", "icicle_plate",
		"fist_plate", "toxic_plate", "earth_plate", "sky_plate", "mind_plate",
		"insect_plate", "stone_plate", "spooky_plate", "draco_plate", "dread_plate",
		"iron_plate", "pixie_plate",
	]
	for pid: String in PLATE_IDS:
		if int(bag.get(pid, 0)) > 0:
			return true
		if collected_relics.has(pid):
			return true
	for mon in party:
		if mon is Dictionary and PLATE_IDS.has(str((mon as Dictionary).get("held_item", "")).strip_edges().to_lower()):
			return true
	for bmon in storage_box:
		if bmon is Dictionary and PLATE_IDS.has(str((bmon as Dictionary).get("held_item", "")).strip_edges().to_lower()):
			return true
	return false


func is_volo_visible_in_museum() -> bool:
	return is_league_cleared() or has_any_arceus_plate()


func is_ruin_volcarona_visible() -> bool:
	if ruin_volcarona_caught:
		return false
	if ruin_volcarona_fled_or_ko and not is_league_cleared():
		return false
	return true


func get_ruin_volcarona_level() -> int:
	return 65 if (ruin_volcarona_fled_or_ko and is_league_cleared()) else 35


func is_ambush_ball_resolved(ambush_id: String) -> bool:
	var key := ambush_id.strip_edges().to_lower()
	return not key.is_empty() and ambush_balls_resolved.has(key)


func mark_ambush_ball_resolved(ambush_id: String) -> void:
	var key := ambush_id.strip_edges().to_lower()
	if not key.is_empty() and not ambush_balls_resolved.has(key):
		ambush_balls_resolved.append(key)


func resolve_homage_event_outcome(event_id: String, outcome: String, extra: Dictionary = {}) -> Dictionary:
	## Unified post-battle resolution for all 8 Classic Overworld Homage Events (A-H).
	var eid := event_id.strip_edges().to_lower()
	var clean_out := outcome.strip_edges().to_lower()
	var did_catch := clean_out in ["catch", "caught", "captured"]
	var did_win := clean_out in ["win", "victory"]
	var did_flee := clean_out in ["flee", "fled", "run"]
	var resolved_positive := did_catch or did_win
	var summary: Dictionary = { "event_id": eid, "outcome": clean_out, "changed": false, "rewards": [] }

	match eid:
		"red_gyarados":
			if resolved_positive:
				red_gyarados_resolved = true
				set_flag("red_gyarados_resolved", true, false)
				if not has_red_scale:
					has_red_scale = true
					set_flag("has_red_scale", true, false)
					add_item("red_scale", 1, false)
					summary["rewards"].append("red_scale")
					if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
						HUDToastManager.show_toast("Obtained the RED SCALE!")
				summary["changed"] = true
		"alder_cottage":
			if did_win:
				if not alder_cottage_defeated:
					alder_cottage_defeated = true
					set_flag("alder_cottage_defeated", true, false)
					if not extra.get("_prize_paid", false):
						wallet += 50000
						wallet_changed.emit(wallet)
					add_item("sun_forged_relic", 1, false)
					summary["rewards"].append("50000_credits")
					summary["rewards"].append("sun_forged_relic")
					summary["first_clear"] = true
					if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
						HUDToastManager.show_toast("Defeated Champion Alder! +50,000 Credits & SUN-FORGED RELIC!")
				summary["changed"] = true
		"volo_sanctum":
			if did_win:
				if not volo_sanctum_defeated:
					volo_sanctum_defeated = true
					set_flag("volo_sanctum_defeated", true, false)
					add_relic_shards(20, false)
					if not extra.get("_prize_paid", false):
						wallet += 60000
						wallet_changed.emit(wallet)
					summary["rewards"].append("20_relic_shards")
					summary["rewards"].append("60000_credits")
					summary["first_clear"] = true
					if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
						HUDToastManager.show_toast("Defeated Volo! +20 Relic Shards & +60,000 Credits!")
				summary["changed"] = true
		"shiny_haxorus":
			if resolved_positive:
				shiny_haxorus_resolved = true
				set_flag("shiny_haxorus_resolved", true, false)
				summary["changed"] = true
		"ruin_volcarona":
			if did_catch:
				ruin_volcarona_caught = true
				set_flag("ruin_volcarona_caught", true, false)
				summary["changed"] = true
			elif did_win or (did_flee and not bool(extra.get("is_shiny", false))):
				# Shiny Volcarona stays in the sanctuary if fled so shinies never vanish until caught or defeated!
				ruin_volcarona_fled_or_ko = true
				set_flag("ruin_volcarona_fled_or_ko", true, false)
				summary["changed"] = true
		"sleeping_snorlax":
			if resolved_positive:
				sleeping_snorlax_resolved = true
				set_flag("sleeping_snorlax_resolved", true, false)
				set_flag("chonk_2_0_shiny_locked", false, false)
				flags.erase("chonk_2_0_shiny_locked")
				story_flags.erase("chonk_2_0_shiny_locked")
				summary["changed"] = true
			elif bool(extra.get("is_shiny", false)):
				# If Chonk 2.0 appeared Shiny and the player fled/lost, lock it Shiny until caught or defeated!
				set_flag("chonk_2_0_shiny_locked", true, false)
		"spiritomb_cairn":
			if resolved_positive:
				spiritomb_cairn_resolved = true
				set_flag("spiritomb_cairn_resolved", true, false)
				summary["changed"] = true
		"ambush_item_ball":
			if resolved_positive:
				var aid := str(extra.get("ambush_id", "")).strip_edges().to_lower()
				if not aid.is_empty():
					mark_ambush_ball_resolved(aid)
					summary["ambush_id"] = aid
					summary["changed"] = true

	if bool(summary.get("changed", false)):
		homage_event_resolved.emit(eid, clean_out, summary.duplicate(true))
	return summary


func _check_paleodex_completion(_banner_font: Font = null) -> void:
	if has_shiny_charm() or not is_paleodex_complete():
		return
	if not bool(flags.get("paleodex_completed_notified", false)):
		flags["paleodex_completed_notified"] = true
		paleodex_completed.emit()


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


func prepare_wild_encounter(
	species_id: String,
	level: int = 5,
	shiny_odds: int = BASE_SHINY_ODDS,
	force_shiny: bool = false,
	is_boosted_source: bool = false,
	record_sighting: bool = true
) -> Dictionary:
	var key := species_id.strip_edges().to_lower()
	if key.is_empty() or not has_species(key):
		push_warning("[WildEncounter] Missing or invalid species_id '%s' — using non-starter native 'microrapt' instead of a starter." % species_id)
		key = "microrapt"
	var clamped_lv := clampi(level, 1, MAX_LEVEL)
	var encounter: Dictionary = create_creature(key, clamped_lv)
	encounter["moves"] = get_default_moves_for_level(key, clamped_lv)
	var is_shiny: bool = false
	if force_shiny:
		is_shiny = true
		var prev_pity := shiny_pity_counter
		shiny_pity_counter = 0
		shiny_rolled.emit(key, prev_pity)
	else:
		is_shiny = roll_is_shiny(shiny_odds, is_boosted_source, true, key)
	encounter["is_shiny"] = is_shiny
	if record_sighting:
		mark_species_seen(str(encounter["species_id"]), bool(encounter["is_shiny"]), false)
	return encounter


func prepare_wild_encounter_from_spawn_data(spawn_data: Dictionary) -> Dictionary:
	## Hydrates a lightweight overworld `spawn_data` dictionary:
	##   { "species_id": String, "level": int, "is_shiny": bool }
	## into a full BattleArena encounter dictionary while strictly preserving
	## the pre-rolled `is_shiny` value (zero double-rolling or pity drift).
	var raw_sp := str(spawn_data.get("species_id", "microrapt")).strip_edges().to_lower()
	var key := raw_sp
	if key.is_empty() or not has_species(key):
		push_warning("[WildEncounter] Invalid spawn_data species_id '%s' — falling back to 'microrapt'." % raw_sp)
		key = "microrapt"
	var clamped_lv := clampi(int(spawn_data.get("level", 5)), 1, MAX_LEVEL)
	var encounter: Dictionary = create_creature(key, clamped_lv)
	encounter["moves"] = get_default_moves_for_level(key, clamped_lv)
	var has_explicit_shiny := spawn_data.has("is_shiny")
	var shiny_flag: bool = bool(spawn_data.get("is_shiny", false)) if has_explicit_shiny else roll_is_shiny(BASE_SHINY_ODDS, false, true, key)
	for extra_k in spawn_data.keys():
		var k_str := str(extra_k)
		if k_str == "species_id" or k_str == "level" or k_str == "is_shiny":
			continue
		encounter[k_str] = spawn_data[extra_k]
	encounter["species_id"] = key
	encounter["level"] = clamped_lv
	encounter["is_shiny"] = shiny_flag
	encounter["from_overworld_spawn"] = true
	mark_species_seen(key, shiny_flag, false)
	return encounter


func launch_wild_battle_from_spawn_data(
	spawn_data: Dictionary,
	player_node: Node = null,
	extra_context: Dictionary = {},
	battle_scene_path: String = "res://scenes/arena_battle.tscn"
) -> void:
	## Launches BattleArena directly from an overworld creature's `spawn_data`
	## (`species_id`, `level`, `is_shiny`) without re-rolling shininess.
	var enc := prepare_wild_encounter_from_spawn_data(spawn_data)
	var clean_spawn := {
		"species_id": str(enc.get("species_id", "microrapt")),
		"level": int(enc.get("level", 5)),
		"is_shiny": bool(enc.get("is_shiny", false)),
	}
	var context: Dictionary = extra_context.duplicate(true)
	context["mode"] = "wild"
	context["spawn_data"] = clean_spawn
	context["species_id"] = clean_spawn["species_id"]
	context["level"] = clean_spawn["level"]
	context["is_shiny"] = clean_spawn["is_shiny"]
	context["encounter"] = enc
	context["from_overworld_spawn"] = true
	await launch_battle(context, player_node, battle_scene_path)


func register_persistent_overworld_shiny(
	zone_id: String,
	encounter: Dictionary,
	pos: Vector2,
	home_rect: Rect2 = Rect2(),
	habitat_id: String = "",
	existing_uid: String = ""
) -> String:
	## Persists an active overworld Shiny creature so it NEVER despawns across timers,
	## warps, save/load, other battles, flees, or blackouts until caught or defeated.
	if not bool(encounter.get("is_shiny", false)):
		return ""
	var clean_zone := zone_id.strip_edges().to_lower()
	if clean_zone.is_empty():
		clean_zone = current_zone_id.strip_edges().to_lower()
	if clean_zone.is_empty():
		clean_zone = "route_1"
	var clean_hab := habitat_id.strip_edges().to_lower()
	if clean_hab.is_empty():
		clean_hab = str(encounter.get("habitat_id", current_habitat_id)).strip_edges().to_lower()
	if clean_hab.is_empty():
		clean_hab = "cycad_trail"

	var uid := existing_uid.strip_edges()
	if uid.is_empty():
		uid = str(encounter.get("persistent_shiny_uid", "")).strip_edges()
	if uid.is_empty():
		_persistent_shiny_seq += 1
		var sp_slug := str(encounter.get("species_id", "mon")).strip_edges().to_lower()
		uid = "ow_shiny_%s_%s_%d_%d" % [clean_zone, sp_slug, _persistent_shiny_seq, Time.get_ticks_msec() % 100000]

	var enc_copy: Dictionary = encounter.duplicate(true)
	enc_copy["is_shiny"] = true
	enc_copy["persistent_shiny_uid"] = uid
	enc_copy["habitat_id"] = clean_hab
	enc_copy["from_overworld_spawn"] = true

	var eff_rect := home_rect
	if eff_rect.size.x < 12.0 or eff_rect.size.y < 12.0:
		eff_rect = Rect2(pos - Vector2(40.0, 40.0), Vector2(80.0, 80.0))

	var rec := {
		"uid": uid,
		"zone_id": clean_zone,
		"habitat_id": clean_hab,
		"pos": [pos.x, pos.y],
		"home_rect": [eff_rect.position.x, eff_rect.position.y, eff_rect.size.x, eff_rect.size.y],
		"encounter": enc_copy,
		"created_at_playtime": playtime_seconds,
	}
	persistent_overworld_shinies[uid] = rec
	overworld_shiny_persisted.emit(uid, rec.duplicate(true))
	return uid


func update_persistent_overworld_shiny_pos(uid: String, pos: Vector2) -> void:
	var key := uid.strip_edges()
	if key.is_empty() or not persistent_overworld_shinies.has(key):
		return
	var rec: Dictionary = persistent_overworld_shinies[key] as Dictionary
	rec["pos"] = [pos.x, pos.y]
	persistent_overworld_shinies[key] = rec


func sync_live_overworld_shiny_positions() -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	for node in get_tree().get_nodes_in_group("overworld_wild_creatures"):
		if is_instance_valid(node) and node is Node2D and ("is_shiny" in node) and bool(node.get("is_shiny")):
			var uid := str(node.get("persistent_shiny_uid")).strip_edges() if ("persistent_shiny_uid" in node) else ""
			if not uid.is_empty() and persistent_overworld_shinies.has(uid):
				update_persistent_overworld_shiny_pos(uid, (node as Node2D).position)


func get_persistent_overworld_shinies_for_zone(zone_id: String) -> Array[Dictionary]:
	var clean_zone := zone_id.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	if clean_zone.is_empty():
		return out
	for raw_k in persistent_overworld_shinies.keys():
		var rec_v: Variant = persistent_overworld_shinies[raw_k]
		if not (rec_v is Dictionary):
			continue
		var rec := rec_v as Dictionary
		if str(rec.get("zone_id", "")).strip_edges().to_lower() == clean_zone:
			out.append(rec.duplicate(true))
	return out


func has_persistent_overworld_shinies_for_zone(zone_id: String) -> bool:
	return not get_persistent_overworld_shinies_for_zone(zone_id).is_empty()


func has_persistent_overworld_shiny(uid: String) -> bool:
	var key := uid.strip_edges()
	return (not key.is_empty()) and persistent_overworld_shinies.has(key)


func resolve_persistent_overworld_shiny(uid: String, outcome: String = "caught") -> bool:
	## Permanently removes a persistent overworld Shiny ONLY once it has been caught or defeated.
	var key := uid.strip_edges()
	if key.is_empty() or not persistent_overworld_shinies.has(key):
		return false
	persistent_overworld_shinies.erase(key)
	if recent_fled_shiny_uid == key:
		recent_fled_shiny_uid = ""
	overworld_shiny_resolved.emit(key, outcome.strip_edges().to_lower())
	return true


func _serialize_persistent_overworld_shinies() -> Dictionary:
	var out: Dictionary = {}
	for raw_k in persistent_overworld_shinies.keys():
		var uid := str(raw_k).strip_edges()
		var rec_v: Variant = persistent_overworld_shinies[raw_k]
		if uid.is_empty() or not (rec_v is Dictionary):
			continue
		var rec := rec_v as Dictionary
		var enc_raw: Variant = rec.get("encounter", {})
		var enc_ser: Dictionary = _serialize_creature_dict(enc_raw as Dictionary) if (enc_raw is Dictionary) else {}
		if enc_raw is Dictionary:
			# Preserve encounter metadata keys alongside serialized creature stats/IVs/moves
			for meta_k in ["persistent_shiny_uid", "habitat_id", "from_overworld_spawn", "is_alpha", "is_static_alpha", "static_alpha_id", "alpha_zone_id", "alpha_relic_shards", "alpha_exp_candy_id", "alpha_loot_item", "is_mass_outbreak", "has_hidden_ability", "hidden_ability_unlocked", "rare_egg_move", "is_rare_spawn", "bonus_exp_multiplier"]:
				if (enc_raw as Dictionary).has(meta_k):
					enc_ser[meta_k] = (enc_raw as Dictionary)[meta_k]
		enc_ser["is_shiny"] = true
		enc_ser["persistent_shiny_uid"] = uid
		out[uid] = {
			"uid": uid,
			"zone_id": str(rec.get("zone_id", "")).strip_edges().to_lower(),
			"habitat_id": str(rec.get("habitat_id", "cycad_trail")).strip_edges().to_lower(),
			"pos": rec.get("pos", [0.0, 0.0]),
			"home_rect": rec.get("home_rect", [0.0, 0.0, 80.0, 80.0]),
			"encounter": enc_ser,
			"created_at_playtime": float(rec.get("created_at_playtime", 0.0)),
		}
	return out


func _deserialize_persistent_overworld_shinies(raw: Variant) -> void:
	persistent_overworld_shinies.clear()
	if not (raw is Dictionary):
		return
	var loaded := raw as Dictionary
	var max_seq: int = 0
	for raw_k in loaded.keys():
		var uid := str(raw_k).strip_edges()
		var rec_v: Variant = loaded[raw_k]
		if uid.is_empty() or not (rec_v is Dictionary):
			continue
		var rec := rec_v as Dictionary
		var zid := str(rec.get("zone_id", "")).strip_edges().to_lower()
		if zid.is_empty():
			continue
		var enc_v: Variant = rec.get("encounter", {})
		if not (enc_v is Dictionary):
			continue
		var enc_src := enc_v as Dictionary
		var enc_d: Dictionary = _normalize_creature_dict(enc_src)
		if enc_d.is_empty():
			continue
		for meta_k in ["persistent_shiny_uid", "habitat_id", "from_overworld_spawn", "is_alpha", "is_static_alpha", "static_alpha_id", "alpha_zone_id", "alpha_relic_shards", "alpha_exp_candy_id", "alpha_loot_item", "is_mass_outbreak", "has_hidden_ability", "hidden_ability_unlocked", "rare_egg_move", "is_rare_spawn", "bonus_exp_multiplier"]:
			if enc_src.has(meta_k):
				enc_d[meta_k] = enc_src[meta_k]
		enc_d["is_shiny"] = true
		enc_d["persistent_shiny_uid"] = uid
		var raw_pos: Variant = rec.get("pos", [0.0, 0.0])
		var px: float = float(raw_pos[0]) if (raw_pos is Array and (raw_pos as Array).size() >= 2) else 0.0
		var py: float = float(raw_pos[1]) if (raw_pos is Array and (raw_pos as Array).size() >= 2) else 0.0
		var raw_hr: Variant = rec.get("home_rect", [px - 40.0, py - 40.0, 80.0, 80.0])
		var hx: float = float(raw_hr[0]) if (raw_hr is Array and (raw_hr as Array).size() >= 4) else (px - 40.0)
		var hy: float = float(raw_hr[1]) if (raw_hr is Array and (raw_hr as Array).size() >= 4) else (py - 40.0)
		var hw: float = float(raw_hr[2]) if (raw_hr is Array and (raw_hr as Array).size() >= 4) else 80.0
		var hh: float = float(raw_hr[3]) if (raw_hr is Array and (raw_hr as Array).size() >= 4) else 80.0
		persistent_overworld_shinies[uid] = {
			"uid": uid,
			"zone_id": zid,
			"habitat_id": str(rec.get("habitat_id", "cycad_trail")).strip_edges().to_lower(),
			"pos": [px, py],
			"home_rect": [hx, hy, hw, hh],
			"encounter": enc_d,
			"created_at_playtime": float(rec.get("created_at_playtime", 0.0)),
		}
		max_seq += 1
	_persistent_shiny_seq = maxi(_persistent_shiny_seq, max_seq)


# ==============================================================================
# L. Overworld Habitats, Warps, Return State, Story Flags, Trainers, Trials & Pickups
# ==============================================================================

func get_habitat_config(zone_id: String = "") -> Dictionary:
	var key := HabitatEncounterTables.resolve_habitat_id(zone_id)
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


# Keep the sky used by a wild roll through the scene transition, including
# in volcanic areas where the stage normally suppresses outdoor weather.
func apply_wild_encounter_weather(context: Dictionary) -> void:
	var encounter: Dictionary = context.get("encounter", {})
	var sky := WeatherManager.sanitize_weather(str(encounter.get("overworld_weather", WeatherManager.current_weather)))
	if WeatherManager.is_interior_muted or sky == "clear":
		return
	# A second, independent habitat roll can cast Sunny Day in tropical rain.
	context.overworld_weather = sky
	context.weather = Weather.NONE


func roll_habitat_encounter(zone_id: String = "", shiny_odds: int = BASE_SHINY_ODDS, force_shiny: bool = false, hours_override: float = -1.0) -> Dictionary:
	var eff_odds := shiny_odds
	if is_amber_lure_active() and eff_odds > 1:
		eff_odds = maxi(1, int(round(float(eff_odds) / EncounterQoL.LURE_SHINY_ANOMALY_MULT)))
	var enc := HabitatEncounterTables.roll_habitat_encounter(zone_id, eff_odds, force_shiny, hours_override)
	return GameModeConfig.apply_mode_to_wild_encounter(zone_id, enc)


func set_last_heal_point(scene_path: String, pos: Vector2, hub_name: String = "CAMP", auto_save: bool = true) -> void:
	set_last_healing_hub(scene_path, pos, hub_name, auto_save)


func snapshot_overworld_return_state(scene_path: String, pos: Vector2, facing_dir: Vector2 = Vector2.DOWN) -> void:
	return_overworld_state = {
		"scene_path": scene_path,
		"position": pos,
		"facing_dir": facing_dir if facing_dir.length_squared() > 0.01 else Vector2.DOWN,
	}


func consume_overworld_return_state(expected_scene_path: String = "") -> Dictionary:
	if return_overworld_state.is_empty():
		return {}
	var saved_scene := str(return_overworld_state.get("scene_path", "")).strip_edges()
	var exp_clean := expected_scene_path.strip_edges()
	if not exp_clean.is_empty() and not saved_scene.is_empty() and saved_scene != exp_clean:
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
	if DifficultyManager.is_minimal_grinding_enabled():
		return { "ok": false, "reduced": 0, "stat": "", "reason": "minimal_grinding_active" }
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
	if RoamingCutsceneDirector != null and RoamingCutsceneDirector.has_method("abort_active_cutscene"):
		RoamingCutsceneDirector.abort_active_cutscene()
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()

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
	if _is_launching_battle:
		return
	_is_launching_battle = true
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

	pending_battle_context = format_battle_context_names(battle_context.duplicate(true))
	if not pending_battle_context.has("zone_id"):
		pending_battle_context["zone_id"] = current_zone_id
	if not pending_battle_context.has("habitat_id"):
		pending_battle_context["habitat_id"] = current_habitat_id
	if not pending_battle_context.has("lighting_preset") and not current_lighting_preset.is_empty():
		pending_battle_context["lighting_preset"] = current_lighting_preset
	if not pending_battle_context.has("arena_theme") and not current_arena_theme.is_empty():
		pending_battle_context["arena_theme"] = current_arena_theme
		pending_battle_context["_inherited_arena_theme"] = true
	if not pending_battle_context.has("weather"):
		pending_battle_context["weather"] = current_overworld_weather

	if DisplayServer.get_name() != "headless":
		var ov := await play_battle_transition(pending_battle_context, 0.65)
		if is_instance_valid(ov):
			ov.queue_free()

	await transition_to_scene(battle_scene_path, "")
	_is_launching_battle = false


func play_battle_transition(battle_context: Dictionary, duration_sec: float = 0.65) -> BattleTransitionOverlay:
	var ov := BattleTransitionOverlay.new()
	ov.name = "BattleTransitionOverlay"
	ov.configure_from_context(battle_context)
	get_tree().root.add_child(ov)
	await ov.play_intro_wipe(duration_sec)
	return ov


func return_from_battle(outcome: String = "win", fallback_scene_path: String = "res://scenes/overworld/basalt_haven.tscn") -> void:
	var was_simulated: bool = is_simulated_battle(pending_battle_context)
	_is_launching_battle = false
	pending_battle_context.clear()
	pending_legendary_id = ""
	pending_legendary_level = 75
	pending_legendary_return_portal.clear()
	if was_simulated:
		if not tower_party_backup.is_empty():
			restore_tower_party_backup()
		is_tower_run_active = false
	elif outcome == "blackout" or is_party_wiped():
		return_overworld_state.clear()
		await trigger_white_out(fallback_scene_path)
		return

	var target_scene := str(return_overworld_state.get("scene_path", ""))
	if target_scene.is_empty():
		target_scene = fallback_scene_path
	await transition_to_scene(target_scene, "")


func enter_canon_legendary_domain(
	species_id: String,
	return_scene_path: String = "",
	return_pos: Vector2 = Vector2.ZERO,
	return_facing: Vector2 = Vector2.DOWN,
	perform_transition: bool = true
) -> Dictionary:
	## Snapshots the player's previous overworld portal, sets pending_legendary_id,
	## and enters the dynamically assembled CanonLegendaryDomain.tscn pocket dimension.
	var clean_id := species_id.strip_edges().to_lower()
	if clean_id.is_empty():
		return { "ok": false, "reason": "empty_species_id" }

	var prev_scene := return_scene_path.strip_edges()
	if prev_scene.is_empty() and get_tree() != null and get_tree().current_scene != null:
		prev_scene = str(get_tree().current_scene.scene_file_path)
	if prev_scene.is_empty() or prev_scene.ends_with("CanonLegendaryDomain.tscn"):
		prev_scene = last_saved_scene_path if not last_saved_scene_path.is_empty() else "res://scenes/overworld/basalt_haven.tscn"

	pending_legendary_id = clean_id
	pending_legendary_return_portal = {
		"scene_path": prev_scene,
		"position": return_pos,
		"facing_dir": return_facing,
		"spawn_id": "",
	}
	snapshot_overworld_return_state(prev_scene, return_pos, return_facing)

	const DOMAIN_SCENE_PATH := "res://scenes/overworld/CanonLegendaryDomain.tscn"
	if perform_transition and ResourceLoader.exists(DOMAIN_SCENE_PATH):
		await transition_to_scene(DOMAIN_SCENE_PATH, "")
	return {
		"ok": true,
		"species_id": clean_id,
		"domain_scene": DOMAIN_SCENE_PATH,
		"return_scene_path": prev_scene,
	}


# --- Centralized Story Flags ---

func set_flag(key: String, value: Variant, auto_save: bool = false) -> void:
	var clean_key := key.strip_edges()
	if clean_key.is_empty():
		return
	var prev_act := get_current_story_act()
	story_flags[clean_key] = value
	flags[clean_key] = value
	if clean_key == StoryFlags.FAST_TRAVEL_UNLOCKED:
		ptero_taxi_unlocked = bool(value)
	story_flag_changed.emit(clean_key, value)

	# Automatically respawn knocked-out Legendaries & unlock Post-Game Fusion Region upon Act 3 / Epoch Council victory
	if clean_key == StoryFlags.EPOCH_COUNCIL_CLEARED and bool(value):
		respawn_defeated_legendaries(false)
		unlock_fusion_region(false)
	elif (clean_key == StoryFlags.PROJECT_KPG_STOPPED or clean_key == StoryFlags.ACT3_APEX_CUP_CHAMPION) and bool(value):
		unlock_fusion_region(false)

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


func has_flag(key: String) -> bool:
	return bool(get_flag(key, false))


func get_cutscene_played_flag_key(cutscene_id: String) -> String:
	var clean := cutscene_id.strip_edges().to_lower()
	if clean.is_empty():
		return ""
	if clean.ends_with("_played"):
		return clean
	return "%s_played" % clean


func has_cutscene_played(cutscene_id: String) -> bool:
	var fk := get_cutscene_played_flag_key(cutscene_id)
	if fk.is_empty():
		return false
	return bool(get_flag(fk, false))


func mark_cutscene_played(cutscene_id: String, auto_save: bool = false) -> void:
	var fk := get_cutscene_played_flag_key(cutscene_id)
	if fk.is_empty():
		return
	set_flag(fk, true, auto_save)
	record_story_event(cutscene_id.strip_edges().to_lower())


func record_story_event(event_id: String) -> void:
	var clean := event_id.strip_edges().to_lower()
	if clean.is_empty():
		return
	recent_story_events.append(clean)
	if recent_story_events.size() > 64:
		recent_story_events.remove_at(0)


func clear_recent_story_events() -> void:
	recent_story_events.clear()


func is_safe_starter_zone(zone_id: String) -> bool:
	var z := zone_id.strip_edges().to_lower()
	return SAFE_STARTER_ZONES.has(z)


func can_trigger_syndicate_cutscene(zone_id: String, cutscene_id: String = "") -> bool:
	var z := zone_id.strip_edges().to_lower()
	if z.is_empty():
		z = current_zone_id.strip_edges().to_lower()
	if is_safe_starter_zone(z):
		return false
	if not SYNDICATE_ALLOWED_ZONES.has(z):
		return false
	if not bool(get_flag(StoryFlags.HAS_STARTER, false)):
		return false
	var cleared_opening_rival: bool = (
		bool(get_flag(StoryFlags.DEFEATED_VEX_R1, false))
		or bool(get_flag(StoryFlags.ACT1_VEX_TOWN_BATTLE_DONE, false))
		or bool(get_flag(StoryFlags.ACT1_VEX_ROUTE1_EXIT, false))
		or cleared_apex_trials.size() >= 1
	)
	if not cleared_opening_rival:
		return false
	if not bool(get_flag(StoryFlags.REACHED_SYNDICATE_ZONE, false)) and cleared_apex_trials.size() < 1:
		return false
	if not cutscene_id.strip_edges().is_empty() and has_cutscene_played(cutscene_id):
		return false
	return true


func consume_pending_post_battle_dialogue() -> Dictionary:
	if pending_post_battle_dialogue.is_empty():
		return {}
	var copy := pending_post_battle_dialogue.duplicate(true)
	pending_post_battle_dialogue.clear()
	return copy


func consume_pending_superboss_victory(expected_trainer_key: String = "") -> Dictionary:
	if pending_superboss_victory.is_empty():
		return {}
	var want := expected_trainer_key.strip_edges().to_lower()
	var got := str(pending_superboss_victory.get("trainer_key", "")).strip_edges().to_lower()
	if not want.is_empty() and got != want:
		return {}
	var copy := pending_superboss_victory.duplicate(true)
	pending_superboss_victory.clear()
	return copy


func get_player_display_name() -> String:
	var raw := trainer_name.strip_edges()
	if raw.is_empty() or raw.to_upper() == "SCOUT" or raw.to_upper() == "AURORA":
		return "Aurora"
	return raw.to_lower().capitalize()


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


# --- Warden Monty & Eight Warden Trials ---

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
	# Act 3 (Cretaceous Storm) once March's reveal is seen or Spire breached (or >= 6 trials)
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


func get_legendary_canonical_status(entity_id: String) -> String:
	## Normalized 3-state Legendary tracker: "UNVISITED", "DEFEATED" (respawns on League clear), or "CAUGHT".
	var st := get_legendary_state(entity_id)
	if st in ["caught", "captured", "calmed"]:
		return "CAUGHT"
	if st == "defeated":
		return "DEFEATED"
	return "UNVISITED"


func set_legendary_state(fossil_id: String, new_state: String, auto_save: bool = true) -> bool:
	var key := fossil_id.strip_edges().to_lower()
	var st := new_state.strip_edges().to_lower()
	if key.is_empty() or not VALID_LEGENDARY_STATES.has(st):
		return false
	legendary_states[key] = st
	legendary_state_changed.emit(key, st)
	if st in ["defeated", "caught", "captured", "calmed"]:
		unlock_original_legendary_plaque(key, false)
		if key == "ignition_fossil":
			set_flag("act1_ignition_fossil_resolved", true, false)
		elif key == "conduit_fossil":
			set_flag("act2_conduit_fossil_freed", true, false)
		elif key == "extinction_fossil":
			set_flag("act3_extinction_fossil_resolved", true, false)
		elif (key == "shrine_orig_fulguiraptor" or key == "fulguiraptor") and st in ["caught", "captured"]:
			set_roaming_fulguiraptor_caught(true)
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

	# 0. Simulated Endgame / 2F Sparring Bouts (Battle Tower / Battle Dojo / Sparring Ring / Proving Pit): zero story side-effects & non-lethal
	if simulated:
		if bool(battle_context.get("is_dojo_rematch", false)) and did_win:
			var opp_id := str(battle_context.get("dojo_opponent_id", "")).strip_edges().to_lower()
			if not opp_id.is_empty():
				mark_dojo_opponent_defeated(opp_id, false)
		var sim_bp := int(battle_context.get("bp_reward", 0))
		var desk_round: bool = bool(battle_context.get("is_battle_tower", false)) and battle_context.has("tower_round") and battle_context.get("tower_mode", "") == "standard"
		var cup_round := battle_context.has("cup_seeds") and bool(battle_context.get("is_warden_tournament", false))
		if cup_round:
			var cup := BattleTowerManager.new()
			cup.settle_cup_round(battle_context, did_win)
			cup.free()
		elif desk_round:
			var tower := BattleTowerManager.new()
			tower.settle_desk_round(battle_context, did_win)
			tower.free()
		elif did_win and sim_bp > 0:
			add_battle_points(sim_bp, false)
		if bool(battle_context.get("is_battle_factory", false)):
			pending_rental_exchange.clear()
			if did_win:
				var streak := int(battle_context.get("rental_streak", 0)) + 1
				factory_best_streak = maxi(factory_best_streak, streak)
				if battle_context.has("rental_draft"):
					pending_rental_exchange = battle_context.rental_draft.duplicate(true)
					pending_rental_exchange["streak"] = streak
				if QuestManager != null:
					QuestManager.set_poi_flag("proving_pit_rental_streak", factory_best_streak)
					QuestManager.complete_quest("side_proving_pit_rental", false)
		if is_tower_run_active or not tower_party_backup.is_empty():
			restore_tower_party_backup()
			is_tower_run_active = false
		if bool(battle_context.get("is_sparring_bout", false)):
			heal_full_party(false)
		process_post_battle_pokerus()
		_extinction_pending_fallen.clear()
		battle_completed_detail.emit(clean_outcome, battle_context)
		if auto_save and (did_win or desk_round or cup_round) and TrainerSettings.auto_save_enabled:
			save_game()
		return

	# 1. Extinction Mode Permadeath Hook (non-simulated battles only)
	var archived_fallen: Array[Dictionary] = commit_extinction_permadeath_on_exit(battle_context, false)

	# 2. Warden Trial / Epoch Council / Champion Rory handoff — STRICTLY only for real Boss/Warden battles!
	var is_boss_trial_battle: bool = (
		bool(battle_context.get("is_apex_trial", false))
		or bool(battle_context.get("is_epoch_council", false))
		or bool(battle_context.get("is_council_battle", false))
		or bool(battle_context.get("is_champion_battle", false))
		or str(battle_context.get("battle_type", "")).strip_edges().to_lower() in ["trial", "council", "champion"]
	)
	if not active_trial_id.is_empty():
		var tid := active_trial_id
		if is_boss_trial_battle:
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

	# 3. Society story event / boss battle flag completion & Tri-Core Stabilizer Shards
	if did_win and not bool(battle_context.get("no_story_side_effects", false)):
		reduce_campfire_cooldowns_on_battle_win()
		var was_birch_rescue_cleared_before := bool(get_flag(StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE, false))
		var ev_flag := str(battle_context.get("event_flag_to_set", "")).strip_edges()
		if not ev_flag.is_empty():
			set_flag(ev_flag, true, false)
		var sec_flag := str(battle_context.get("secondary_event_flag", "")).strip_edges()
		if not sec_flag.is_empty():
			set_flag(sec_flag, true, false)
		var vic_flag := str(battle_context.get("flag_on_victory", "")).strip_edges()
		if not vic_flag.is_empty():
			set_flag(vic_flag, true, false)
		if QuestManager != null:
			if battle_context.has("nest_lift"):
				QuestManager.unlock_amber_lift(str(battle_context.nest_lift), false)
			if battle_context.get("landmark_id") == "hearthstone_mess_hall":
				QuestManager.record_feast_victory(battle_context)
			var poi_max_v: Variant = battle_context.get("poi_flag_max_on_victory", {})
			if poi_max_v is Dictionary:
				for pfk_raw in (poi_max_v as Dictionary).keys():
					var pfk := str(pfk_raw).strip_edges()
					if not pfk.is_empty():
						var cur_v := int(QuestManager.get_poi_flag(pfk, 0))
						QuestManager.set_poi_flag(pfk, maxi(cur_v, int((poi_max_v as Dictionary)[pfk_raw])))
			var qprog_v: Variant = battle_context.get("quest_progress_on_victory", {})
			if qprog_v is Dictionary and not (qprog_v as Dictionary).is_empty():
				var qid := str((qprog_v as Dictionary).get("quest_id", "")).strip_edges()
				if not qid.is_empty():
					QuestManager.set_quest_progress(qid, int((qprog_v as Dictionary).get("step", 1)), int((qprog_v as Dictionary).get("target", 1)), false)
		var ctx_trainer_id := str(battle_context.get("trainer_id", "")).strip_edges().to_lower()
		# Popular Superboss Champion & Secret First Accord Champion live battle victory rewards!
		if bool(battle_context.get("is_superboss", false)):
			var sb_key := str(battle_context.get("superboss_key", "")).strip_edges().to_lower()
			if sb_key.is_empty() and ctx_trainer_id.begins_with("superboss_"):
				sb_key = ctx_trainer_id.trim_prefix("superboss_")
			if not sb_key.is_empty() and SuperbossTrainerData.CANONICAL_TRAINER_KEYS.has(sb_key):
				var sb_data := SuperbossTrainerData.load_from_json(sb_key)
				if sb_data != null:
					var sb_payout := record_superboss_victory(sb_data, false)
					pending_superboss_victory = {
						"trainer_key": sb_key,
						"payout": sb_payout,
					}
			elif ctx_trainer_id == "first_accord_champion":
				var fac_res := SecretSuperbossManager.on_superboss_defeated(false)
				mark_trainer_defeated("first_accord_champion", false)
				if bool(fac_res.get("ok", false)):
					pending_post_battle_dialogue = {
						"cutscene_id": "first_accord_champion_victory",
						"speaker": "FIRST ACCORD CHAMPION",
						"portrait_id": "aurelius",
						"accent_color": Color(1.0, 0.84, 0.36),
						"jingle": "badge_get",
						"lines": PackedStringArray([
							"...",
							str(fac_res.get("message", "The First Accord Champion nods silently. Unlocked Champion's Relic Cloak, Apex Legend Statue, and Infinite Resonance Splicers!")),
						]),
					}
		var is_birch_tut := bool(battle_context.get("is_birch_rescue_tutorial", false)) or str(battle_context.get("battle_id", "")).strip_edges().to_lower() == "route1_birch_rescue_tutorial"
		if is_birch_tut:
			set_flag(StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE, true, false)
			set_flag("battle_tutorial_complete", true, false)
			set_flag("battle_tutorial_completed", true, false)
			# Keep party alive (>=1 HP) without silent heal yet — Prof. von Valencius visibly heals
			# your Pokémon back at the Lab right before Rival Rory's challenge!
			for pi in range(party.size()):
				if party[pi] is Dictionary:
					var pm := party[pi] as Dictionary
					if int(pm.get("hp", 1)) <= 0:
						pm["hp"] = 1
						party[pi] = pm
			record_story_event("route1_birch_rescue_done")
			if not has_cutscene_played("route1_birch_rescue_post_battle"):
				var caught_it := clean_outcome in ["catch", "caught"]
				var open_line := (
					"Phew—what a rescue, %s! Not only did you calm that wild Velorix, you caught it on your very first throw!" % get_player_display_name()
					if caught_it else
					"Phew—what a rescue, %s! You and your partner handled that wild Velorix like seasoned Paleo-Rangers!" % get_player_display_name()
				)
				var r_name := get_rival_name()
				pending_post_battle_dialogue = {
					"cutscene_id": "route1_birch_rescue_post_battle",
					"speaker": "Prof. von Valencius",
					"portrait_id": "valencius",
					"accent_color": Color(1.0, 0.78, 0.30),
					"jingle": "item_get",
					"post_dialogue_transition_scene": "res://overworld/valencius_lab_interior.tscn",
					"post_dialogue_transition_spawn": "PostRescueLabReturn",
					"lines": PackedStringArray([
						open_line,
						"Come back to my Lab in Basalt Haven with me! I want to thank you properly, heal your partner up, and hand you a Paleodex—plus %s is waiting for you there!" % r_name,
					]),
				}
		if ctx_trainer_id == "fernhollow_syndicate_bike_heist" or ctx_trainer_id == "sparkcrag_syndicate_bike_heist" or ctx_trainer_id == "route1_syndicate_sprocket_grunts":
			mark_trainer_defeated(ctx_trainer_id, false)
			bag["recovered_paleo_bike"] = 1
			grant_amber_drive_sprocket(false)
			set_flag(StoryFlags.BIKE_RECOVERED, true, false)
			record_story_event("fernhollow_bike_heist_recovered")
			if not has_cutscene_played("fernhollow_bike_heist_post_battle"):
				pending_post_battle_dialogue = {
					"cutscene_id": "fernhollow_bike_heist_post_battle",
					"speaker": "Preservation Society Grunts",
					"portrait_id": "korr",
					"accent_color": Color(1.0, 0.56, 0.24),
					"jingle": "item_get",
					"lines": PackedStringArray([
						"Tch—fine, keep the scrap heap! You haven't seen the last of the Preservation Society!",
						"The two Society Talon-Unit Grunts dropped the stolen PALEO-BIKE and dashed off into the canyon!",
						"Return the recovered PALEO-BIKE to Master Cog at Basalt Wheelworks in Fernhollow!",
					]),
				}
		if ctx_trainer_id == "rival_vex_r1" or ctx_trainer_id == "rival_vex_lab_first":
			mark_trainer_defeated(ctx_trainer_id, false)
			set_flag(StoryFlags.DEFEATED_VEX_R1, true, false)
			set_flag(StoryFlags.ACT1_VEX_TOWN_BATTLE_DONE, true, false)
			set_flag(StoryFlags.ACT1_LAB_POST_RESCUE_DONE, true, false)
			heal_full_party(false)
			record_story_event("vex_r1_battle_won")
			if not has_cutscene_played("vex_r1_post_battle"):
				pending_post_battle_dialogue = {
					"cutscene_id": "vex_r1_post_battle",
					"speaker": "Rival Rory",
					"portrait_id": "vex",
					"accent_color": Color(1.0, 0.56, 0.24),
					"jingle": "heal",
					"lines": PackedStringArray([
						"Tch—a fluke tremor in the strata, %s! Enjoy that upset while it lasts—I'm heading north through Route 1 to claim Warden Monty's Trial in Ochre Town first!" % get_player_display_name(),
					]),
				}
		if ctx_trainer_id == "rival_vex_basalt_departure":
			mark_trainer_defeated(ctx_trainer_id, false)
			set_flag(StoryFlags.ACT1_VEX_TOWN_BATTLE_DONE, true, false)
			set_flag(StoryFlags.ACT1_VEX_OUTSIDE_SEEN, true, false)
			heal_full_party(false)
			record_story_event("vex_basalt_departure_won")
			if not has_cutscene_played("vex_basalt_departure_post_battle"):
				pending_post_battle_dialogue = {
					"cutscene_id": "vex_basalt_departure_post_battle",
					"speaker": "Rival Rory",
					"portrait_id": "vex",
					"accent_color": Color(1.0, 0.72, 0.28),
					"jingle": "heal",
					"lines": PackedStringArray([
						"Tch... lucky crit-window, %s. Don't flatter yourself—one skirmish at the village gate doesn't make you an apex!" % get_player_display_name(),
						"Catch—I patched up your squad so you can't blame fatigue when I bury you on Route 1. Try not to fossilize before Ochre Town!",
					]),
				}
		if ctx_trainer_id == "rival_vex_sparkcrag_rematch":
			mark_trainer_defeated(ctx_trainer_id, false)
			set_flag(StoryFlags.ACT1_VEX_SPARKCRAG_REMATCH_DONE, true, false)
			heal_full_party(false)
			record_story_event("vex_sparkcrag_rematch_won")
			if not has_cutscene_played("vex_sparkcrag_rematch_post_battle"):
				pending_post_battle_dialogue = {
					"cutscene_id": "vex_sparkcrag_rematch_post_battle",
					"speaker": "Rival Rory",
					"portrait_id": "vex",
					"accent_color": Color(1.0, 0.72, 0.28),
					"jingle": "heal",
					"lines": PackedStringArray([
						"Hmph... alright, %s—maybe that Basalt Emblem wasn't a total fluke after all. Still doesn't mean I'm letting you outpace me." % get_player_display_name(),
						"Take the heal—beating a worn-out squad proves nothing. Watch your back around Preservation Society HQ; I'm heading for Caldera Flats first!",
					]),
				}
		if ctx_trainer_id == "rival_vex_route1_exit":
			mark_trainer_defeated(ctx_trainer_id, false)
			set_flag(StoryFlags.ACT1_VEX_ROUTE1_EXIT, true, false)
			if WorldProgression != null:
				WorldProgression.complete_story_beat("beat_02_vex_route1_exit")
			heal_full_party(false)
			record_story_event("vex_route1_exit_won")
			if not has_cutscene_played("vex_route1_exit_post_battle"):
				pending_post_battle_dialogue = {
					"cutscene_id": "vex_route1_exit_post_battle",
					"speaker": "Rival Rory",
					"portrait_id": "vex",
					"accent_color": Color(1.0, 0.72, 0.28),
					"jingle": "heal",
					"lines": PackedStringArray([
						"Tch—alright, %s, you've got sharper instincts than I gave you credit for... still a step behind me, though." % get_player_display_name(),
						"I topped off your squad—don't make a habit of relying on charity. Go claim Warden Monty's Emblem in Ochre Town if you want to stay in my era!",
					]),
				}
		if str(battle_context.get("boss_id", "")).strip_edges().to_lower() == "director_vespera":
			set_flag(StoryFlags.ACT3_CHIMERA_DEFEATED, true, false)
			set_flag(StoryFlags.ACT3_EXTINCTION_FOSSIL_RESOLVED, true, false)
			set_flag(StoryFlags.PROJECT_KPG_STOPPED, true, false)
		if bool(battle_context.get("awards_tricore_shard", false)):
			var shard_src := str(battle_context.get("tricore_shard_source", "tricore_boss")).strip_edges().to_lower()
			award_tricore_stabilizer_shard(shard_src, false)

	# 4. Legendary Fossil & Endgame Sanctuary encounter outcome ("caught"/"captured", "calmed", or "defeated")
	var fossil_id := str(battle_context.get("fossil_id", battle_context.get("legendary_id", ""))).strip_edges().to_lower()
	var leg_sp_key := _normalize_legendary_shiny_id(str(battle_context.get("legendary_species_id", battle_context.get("species_id", battle_context.get("enemy_species_id", fossil_id)))))
	var is_leg_ctx := (not fossil_id.is_empty()) or bool(battle_context.get("is_legendary_encounter", false))
	if is_leg_ctx and not leg_sp_key.is_empty():
		var leg_lock_k := "shiny_locked_legendary_" + leg_sp_key
		if did_win:
			set_flag(leg_lock_k, false, false)
			flags.erase(leg_lock_k)
			story_flags.erase(leg_lock_k)
		elif bool(battle_context.get("is_shiny", false)):
			set_flag(leg_lock_k, true, false)
	if not fossil_id.is_empty() and did_win:
		var prev_fossil_state := get_legendary_state(fossil_id)
		var leg_state := "caught" if clean_outcome in ["catch", "caught"] else str(battle_context.get("win_legendary_state", "defeated"))
		if not VALID_LEGENDARY_STATES.has(leg_state):
			leg_state = "defeated"
		if prev_fossil_state in ["caught", "captured"] and leg_state == "defeated":
			leg_state = prev_fossil_state
		set_legendary_state(fossil_id, leg_state, false)
		if leg_state in ["caught", "captured"]:
			var f_sp := str(battle_context.get("species_id", battle_context.get("enemy_species_id", fossil_id))).strip_edges().to_lower()
			if not f_sp.is_empty():
				mark_species_caught(f_sp, bool(battle_context.get("is_shiny", false)), false)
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

	# 5b. Gen 8 Berry Tree Canopy Ambush & Gen 4 Honey Tree encounter resolution
	if bool(battle_context.get("is_berry_ambush", false)):
		resolve_berry_ambush_outcome(clean_outcome, battle_context)
	if bool(battle_context.get("is_honey_tree_encounter", false)):
		resolve_honey_tree_outcome(clean_outcome, battle_context)
	# 5c. Classic Overworld Homage Events (A-H) resolution
	var homage_eid := str(battle_context.get("homage_event_id", "")).strip_edges().to_lower()
	if not homage_eid.is_empty() and not bool(battle_context.get("no_story_side_effects", false)):
		resolve_homage_event_outcome(homage_eid, clean_outcome, battle_context)

	# 5d. Overworld Persistent Shiny, Alpha Loot Drops, Catch Combos & Mass Outbreak resolution!
	var bc_mode := str(battle_context.get("mode", "")).strip_edges().to_lower()
	var bc_enc: Dictionary = (battle_context.get("encounter", {}) as Dictionary) if (battle_context.get("encounter") is Dictionary) else {}
	var p_shiny_uid := str(battle_context.get("persistent_shiny_uid", bc_enc.get("persistent_shiny_uid", ""))).strip_edges()
	var is_shiny_wild_enc: bool = bool(battle_context.get("is_shiny", false)) or bool(bc_enc.get("is_shiny", false))
	if not p_shiny_uid.is_empty():
		if did_win:
			# Caught or defeated -> permanently resolve this overworld Shiny!
			resolve_persistent_overworld_shiny(p_shiny_uid, clean_outcome)
		elif persistent_overworld_shinies.has(p_shiny_uid):
			# Fled or lost/blacked out -> KEEP this overworld Shiny right where it is,
			# and arm post-flee contact grace so the player can safely walk away to heal/stock up!
			recent_fled_shiny_uid = p_shiny_uid
	elif (not did_win) and is_shiny_wild_enc and (bool(battle_context.get("is_shaking_grass_phenomenon", false)) or bool(battle_context.get("from_amber_hollow", false))):
		# Even if a Shaking Grass or Amber Hollow Shiny was fled/lost, materialize it into the overworld
		# so it stays waiting until the player catches or defeats it!
		var mat_zone := str(battle_context.get("zone_id", current_zone_id)).strip_edges().to_lower()
		var mat_hab := str(battle_context.get("habitat_id", bc_enc.get("habitat_id", current_habitat_id))).strip_edges().to_lower()
		var raw_sp_pos: Variant = battle_context.get("spawn_pos", null)
		var mat_pos := last_saved_position
		if raw_sp_pos is Vector2:
			mat_pos = raw_sp_pos as Vector2
		elif raw_sp_pos is Array and (raw_sp_pos as Array).size() >= 2:
			mat_pos = Vector2(float((raw_sp_pos as Array)[0]), float((raw_sp_pos as Array)[1]))
		var mat_enc: Dictionary = bc_enc.duplicate(true)
		if mat_enc.is_empty():
			var fallback_sp := str(battle_context.get("species_id", battle_context.get("enemy_species_id", "microrapt"))).strip_edges().to_lower()
			var fallback_lv := clampi(int(battle_context.get("level", 5)), 1, MAX_LEVEL)
			mat_enc = prepare_wild_encounter(fallback_sp, fallback_lv, BASE_SHINY_ODDS, true)
		mat_enc["is_shiny"] = true
		var mat_uid := register_persistent_overworld_shiny(mat_zone, mat_enc, mat_pos, Rect2(), mat_hab)
		if not mat_uid.is_empty():
			recent_fled_shiny_uid = mat_uid

	if bc_mode == "wild" or not bc_enc.is_empty():
		var enc_sp := str(bc_enc.get("species_id", "")).strip_edges().to_lower()
		var is_alpha_enc: bool = bool(bc_enc.get("is_alpha", false)) or bool(battle_context.get("is_alpha_encounter", false))
		var is_static_alpha_enc: bool = bool(bc_enc.get("is_static_alpha", false)) or bool(battle_context.get("is_static_alpha", false))
		if is_alpha_enc:
			var cfg_alpha := BalanceConfig.get_active()
			if did_win:
				# 100% drop of 1-2 Relic Shards + Exp Candy on defeat OR capture!
				var shard_drop: int = clampi(
					int(bc_enc.get("alpha_relic_shards", battle_context.get("alpha_relic_shards", randi_range(cfg_alpha.alpha_relic_shards_min, cfg_alpha.alpha_relic_shards_max)))),
					cfg_alpha.alpha_relic_shards_min,
					cfg_alpha.alpha_relic_shards_max
				)
				var candy_drop := str(bc_enc.get("alpha_exp_candy_id", battle_context.get("alpha_exp_candy_id", "exp_candy_l" if int(bc_enc.get("level", 15)) >= 30 else "exp_candy_m"))).strip_edges().to_lower()
				if candy_drop.is_empty():
					candy_drop = "exp_candy_m"
				add_relic_shards(shard_drop, false)
				add_item(candy_drop, 1, false)
				var drop_id := str(bc_enc.get("alpha_loot_item", battle_context.get("alpha_loot_item", "amber_shard"))).strip_edges().to_lower()
				if drop_id.is_empty():
					drop_id = "amber_shard"
				if drop_id != candy_drop:
					add_item(drop_id, 1, false)
				last_alpha_loot_awarded = drop_id
				last_alpha_loot_summary = {
					"relic_shards": shard_drop,
					"exp_candy_id": candy_drop,
					"bonus_item": drop_id,
				}
				alpha_loot_awarded.emit(drop_id, 1)
			# Respawn timers: Random Wild Alphas use 180s zone cooldown on catch/defeat/flee (except fled Shiny Alphas which persist!);
			# Fixed/Static Landmark Alphas use a separate 2 in-game day timer!
			if is_static_alpha_enc:
				if did_win:
					var static_aid := str(bc_enc.get("static_alpha_id", battle_context.get("static_alpha_id", ""))).strip_edges().to_lower()
					if not static_aid.is_empty():
						mark_static_alpha_cleared(static_aid, false)
			elif did_win or clean_outcome in ["flee", "ran", "escape"]:
				var alpha_zone := str(battle_context.get("alpha_zone_id", battle_context.get("habitat_id", bc_enc.get("habitat_id", current_zone_id)))).strip_edges().to_lower()
				if not alpha_zone.is_empty():
					start_wild_alpha_zone_cooldown(alpha_zone)
		if clean_outcome in ["catch", "caught"] and not enc_sp.is_empty():
			CatchComboManager.on_species_caught(enc_sp)
		elif clean_outcome in ["flee", "ran", "escape"]:
			CatchComboManager.on_target_fled()
		var is_outbreak_enc: bool = bool(bc_enc.get("is_mass_outbreak", false)) or bool(battle_context.get("is_mass_outbreak", false))
		if did_win and is_outbreak_enc:
			MassOutbreakManager.on_outbreak_creature_resolved()

	# 5c. 2F Med-Bay Lounge Daily Challenger exhibition victory rewards
	if bool(battle_context.get("is_lounge_challenger", false)) and did_win:
		var r_cur: int = int(battle_context.get("reward_currency", 0))
		if r_cur > 0:
			add_currency(r_cur, false)
		var r_berry: String = str(battle_context.get("reward_berry", "")).strip_edges().to_lower()
		if not r_berry.is_empty():
			add_item(r_berry, 1, false)
		var ch_id: String = str(battle_context.get("trainer_id", "")).strip_edges().to_lower()
		for ch_entry in medbay_2f_challengers:
			if str(ch_entry.get("id", "")).strip_edges().to_lower() == ch_id:
				ch_entry["defeated"] = true

	# 6. Overworld Berry Tree, Gen 3/4 Plot Growth, Honey Tree Attraction, Stall Rare Pick & 5-Battle Weather Roll!
	if clean_outcome != "flee":
		completed_battles_count += 1
		refresh_berry_tree_regrowth()
		process_post_battle_pokerus()
		if WeatherManager != null:
			WeatherManager.on_battle_completed(current_zone_id)

	battle_completed_detail.emit(clean_outcome, battle_context)
	if auto_save and TrainerSettings.auto_save_enabled and (did_win or not archived_fallen.is_empty()):
		save_game()
	if did_win or clean_outcome == "blackout" or not archived_fallen.is_empty():
		save_autosave("post_battle_%s" % clean_outcome)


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


func is_simulated_battle(battle_context: Dictionary = {}) -> bool:
	if is_tower_run_active or is_expedition_run_active:
		return true
	return (
		bool(battle_context.get("simulated", false))
		or bool(battle_context.get("is_simulated_bout", false))
		or bool(battle_context.get("is_sparring_bout", false))
		or bool(battle_context.get("is_battle_tower", false))
		or bool(battle_context.get("is_battle_factory", false))
		or bool(battle_context.get("is_warden_tournament", false))
		or bool(battle_context.get("is_catch_evolve", false))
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
	if bool(battle_context.get("is_ultra_necrozma_boss", false)):
		return {
			"allowed": false,
			"reason": "ultra_necrozma_boss",
			"notice": "ULTRA NECROZMA'S BLINDING AURA DEFLECTS ALL POKEBALLS! DEFEAT IT FIRST!",
		}
	if bool(battle_context.get("uncatchable", false)) or (battle_context.has("allow_catch") and not bool(battle_context.get("allow_catch", true))):
		return { "allowed": false, "reason": "uncatchable_boss", "notice": "A distortion deflects your Pokeball!" }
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
		"is_extinct": true,
	}
	mon["is_extinct"] = true
	_extinction_pending_fallen.append(rec)
	return rec


func archive_unit_to_memorial_vault(unit: Dictionary, fallen_zone: String = "") -> Dictionary:
	if unit.is_empty():
		return {}
	unit["hp"] = 0
	unit["is_extinct"] = true
	var zone_key := fallen_zone.strip_edges().to_lower()
	if zone_key.is_empty():
		zone_key = current_zone_id if not current_zone_id.is_empty() else "basalt_haven"
	var sp_id := str(unit.get("species_id", "kindlony")).strip_edges().to_lower()
	var d_name := str(unit.get("display_name", sp_id.capitalize()))
	var lv := clampi(int(unit.get("level", 1)), 1, MAX_LEVEL)
	var uid := str(unit.get("uid", "%s_%d_%s" % [sp_id, lv, d_name]))
	for existing in extinction_memorial:
		if str(existing.get("uid", "")) == uid:
			return existing
	var rec: Dictionary = {
		"uid": uid,
		"display_name": d_name,
		"species_id": sp_id,
		"level": lv,
		"fallen_zone": zone_key,
		"defeated_by": str(unit.get("defeated_by", "Wild Mesozoic Encounter")),
		"is_shiny": bool(unit.get("is_shiny", false)),
		"fallen": true,
		"is_extinct": true,
	}
	extinction_memorial.append(rec)
	return rec


func get_relic_shards() -> int:
	return maxi(0, relic_shards)


func add_relic_shards(delta: int, auto_save: bool = false) -> int:
	relic_shards = maxi(0, relic_shards + delta)
	if delta > 0:
		bag["relic_shard"] = int(bag.get("relic_shard", 0)) + delta
	elif delta < 0 and int(bag.get("relic_shard", 0)) > 0:
		bag["relic_shard"] = maxi(0, int(bag.get("relic_shard", 0)) + delta)
	relic_shards_changed.emit(relic_shards)
	if auto_save:
		save_game()
	return relic_shards


func spend_relic_shards(amount: int, auto_save: bool = false) -> bool:
	var cost := maxi(0, amount)
	if cost == 0:
		return true
	if get_relic_shards() < cost:
		return false
	relic_shards = maxi(0, relic_shards - cost)
	if int(bag.get("relic_shard", 0)) > 0:
		bag["relic_shard"] = maxi(0, int(bag.get("relic_shard", 0)) - cost)
	relic_shards_changed.emit(relic_shards)
	if auto_save:
		save_game()
	return true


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


func return_champion_home(scene_path: String, spawn: String, persist: bool) -> void:
	# The popup is freed on transition. Bookmark the destination from the
	# persistent game state after the player has actually arrived.
	await transition_to_scene(scene_path, spawn, 0.26)
	if persist and get_tree().current_scene != null and get_tree().current_scene.scene_file_path == scene_path:
		save_game()
		save_autosave("champion_home")


func complete_champion_run(auto_save: bool = true, resume_record: bool = false) -> Dictionary:
	var snapshot: Array[Dictionary] = _serialize_creature_array(party)
	var record: Dictionary = {
		"recorded_at_unix": int(Time.get_unix_time_from_system()),
		"playtime_seconds": playtime_seconds,
		"is_extinction_mode": is_extinction_mode,
		"party_snapshot": snapshot,
	}
	if resume_record and not hall_of_epochs_records.is_empty():
		record = hall_of_epochs_records.back()
	else:
		hall_of_epochs_records.append(record)
	# Save only after all rewards, the title and the run reset agree.
	heal_full_party(false, false)

	var respawned := respawn_defeated_legendaries(false)

	is_prime_sovereign = true
	set_flag("champion_cleared", true, false)
	set_flag("champion_defeated", true, false)
	OperationSynapseManager.check_unlock_and_sync(false)
	set_flag("apex_league_cleared", true, false)
	set_flag("citadel_cleared", true, false)
	set_flag("epoch_council_cleared", true, false)
	set_flag("geyserwind_hall_cleared", true, false)
	set_flag("worldhearth_summit_cleared", true, false)
	set_flag("act3_apex_cup_champion", true, false)
	set_flag(StoryFlags.ACT3_CIRCUIT_COUNCIL_CLEARED, true, false)
	set_flag(StoryFlags.EPOCH_COUNCIL_CLEARED, true, false)
	if QuestManager != null and QuestManager.has_method("complete_quest"):
		QuestManager.complete_quest("msq_act3_circuit_amphitheater", false)
	if is_extinction_mode:
		set_flag("trophy_extinction_survivor", true, false)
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
		save_autosave("champion_cleared")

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


# The south clearing retains the gatehouse starter survey. Once the
# league opens the outer ranges, each patch has its own local population.
const PRESERVE_RANGES := {
	"Triassic": [
		["ankylith", "trilobug", "velorix", "ashenmaw"],
		["microrapt", "amberglow", "nectaraptor", "finnyx"],
	],
	"Jurassic": [
		["pteravolt", "archaoplume", "cycadwing", "tricerock"],
		["sapshell", "resinmaw", "monsoodon", "tidalyx"],
	],
	"Cretaceous": [
		["cryodon", "gildodon"],
		["spinosurge", "fulgurops"],
	],
}


func get_preserve_range_pool(patch_index: int) -> Array:
	if not is_prime_sovereign or patch_index < 0 or patch_index > 1 or not PRESERVE_RANGES.has(preserve_active_era):
		return []
	var local_species: Array = PRESERVE_RANGES[preserve_active_era][patch_index]
	# Avoid another sighting of the same individual until the herd cycles.
	var remaining := local_species.duplicate()
	for record in preserve_caught_summary:
		remaining.erase(record.species_id)
		if remaining.is_empty():
			remaining = local_species.duplicate()
	return remaining


func roll_preserve_encounter(force_shiny: bool = false, patch_index: int = -1) -> Dictionary:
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

	var local_species := get_preserve_range_pool(patch_index)
	if not local_species.is_empty():
		pool.clear()
		for species in local_species:
			pool.append({"species_id": species, "weight": 1, "rarity": 0.65})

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
	if DeoxysFormDB.FORM_ORDER.has(key):
		key = DeoxysFormDB.BASE_SPECIES_ID
	if ChonkSpeciesDB.is_chonk(key):
		return ChonkSpeciesDB.get_hidden_ability()
	if OtterLineSpeciesDB.is_otter_line(key):
		return OtterLineSpeciesDB.get_hidden_ability(key)
	if ElementalRegiDB.is_elemental_regi(key):
		return ElementalRegiDB.get_hidden_ability(key)
	if TyranidSpeciesDB.is_tyranid(key):
		return TyranidSpeciesDB.get_hidden_ability(key)
	if AmbreeEvolutionDB.is_ambree_line(key):
		return AmbreeEvolutionDB.get_hidden_ability(key)
	if OriginalLegendariesDB.is_original_legendary(key):
		var oha := str(OriginalLegendariesDB.get_entry(key).get("hidden_ability_id", "")).strip_edges().to_lower()
		if not oha.is_empty():
			return oha
	if LegendaryFormManager.has_base_species(key):
		var lha := str(LegendaryFormManager.get_base_species_data(key).get("hidden_ability", "")).strip_edges().to_lower()
		if not lha.is_empty():
			return lha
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
	ChallengerBeacon.add_charge_steps(steps)
	_tick_overworld_poison(steps)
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


func _tick_overworld_poison(steps: int) -> void:
	## Gen 4/5 BW2 Merciful Overworld Poison: poisoned party partners lose 1 HP every 4 steps
	## in wild routes/dungeons, and when hitting 1 HP they survive and the poison fades cleanly!
	if party.is_empty() or steps <= 0 or is_pause_menu_open:
		return
	if MesozoicUIStyle != null and MesozoicUIStyle.is_any_dialogue_open():
		return
	if SyndicateStoryDirector != null and SyndicateStoryDirector.is_playing():
		return
	var cur_z := current_zone_id.strip_edges().to_lower()
	for safe_kw in ["medbay", "med_bay", "bedroom", "house", "lab", "museum", "nursery", "cottage", "mart", "shop"]:
		if cur_z.contains(safe_kw):
			return
	var has_poisoned := false
	for m in party:
		if not bool(m.get("is_egg", false)) and int(m.get("hp", 0)) > 1:
			var st := str(m.get("status", "")).strip_edges().to_lower()
			if st == "poison" or st == "psn" or st == "badly_poisoned" or st == "tox":
				has_poisoned = true
				break
	if not has_poisoned:
		_overworld_poison_step_accum = 0
		return
	_overworld_poison_step_accum += steps
	if _overworld_poison_step_accum < OVERWORLD_POISON_STEP_INTERVAL:
		return
	var ticks: int = int(_overworld_poison_step_accum / OVERWORLD_POISON_STEP_INTERVAL)
	_overworld_poison_step_accum = _overworld_poison_step_accum % OVERWORLD_POISON_STEP_INTERVAL
	var any_changed := false
	for pi in range(party.size()):
		var m: Dictionary = party[pi]
		if bool(m.get("is_egg", false)):
			continue
		var hp_now: int = int(m.get("hp", 0))
		if hp_now <= 1:
			continue
		var st := str(m.get("status", "")).strip_edges().to_lower()
		if st != "poison" and st != "psn" and st != "badly_poisoned" and st != "tox":
			continue
		var new_hp := maxi(1, hp_now - ticks)
		m["hp"] = new_hp
		var cured := false
		if new_hp <= 1:
			m["status"] = ""
			cured = true
		any_changed = true
		var dname := str(m.get("display_name", str(m.get("species_id", "Partner")).capitalize()))
		overworld_poison_tick.emit(pi, dname, new_hp, cured)
	if any_changed:
		party_changed.emit()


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
	var gear_to_story_flag: Dictionary = {
		"sonic_breaker": StoryFlags.HAS_AMBER_CUTTER,
		"thermal_skimmer": StoryFlags.HAS_TIDE_RAFT,
		"amber_grapple": StoryFlags.HAS_CLIFF_CLAW,
	}
	if gear_to_story_flag.has(key):
		set_flag(str(gear_to_story_flag[key]), true, false)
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
	defer_post_battle_popups = false
	if AudioManager != null:
		AudioManager.set_low_hp_alert(false)
		AudioManager.set_battle_intensity("normal")
		AudioManager.fade_out_bgm(0.6)

	# 2. Compute & deduct credit recovery fee: min(currency, highest_party_level * 25)
	# The first spar is a lesson. A loss completes it without awarding a win
	# or triggering the fallback duel on the road out of Basalt Haven.
	var practice := not is_extinction_mode and str(battle_context.get("trainer_id", "")) in [
		"rival_vex_lab_first", "rival_vex_basalt_departure"
	]
	if practice:
		set_flag(StoryFlags.ACT1_VEX_TOWN_BATTLE_DONE, true, false)
		set_flag(StoryFlags.ACT1_LAB_POST_RESCUE_DONE, true, false)
	var fee: int = 0 if practice else calculate_blackout_fee()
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
	# 1. Reset transient run flags (Epoch Citadel, Amber Preserve, active Warden Trial, battle context)
	reset_citadel_run()
	if preserve_active:
		end_preserve_expedition("blackout", false)
	active_trial_id = ""
	current_gym_trial_id = ""
	pending_completed_trial_id = ""
	pending_post_battle_dialogue.clear()
	pending_superboss_victory.clear()
	recent_story_events.clear()
	pending_battle_context.clear()
	pending_legendary_id = ""
	pending_legendary_level = 75
	pending_legendary_return_portal.clear()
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
	_bookmark_recovery(target_scene)
	save_game()

	# 4. Transition to last heal scene (defaulting to Basalt Haven / von Valencius's Lab) & resume zone BGM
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

# 1.9.8 stored the wall and a lifetime total. The original species in
# a partner's UID survives evolution. Require a dig and a matching lab
# origin, and skip ambiguous matches instead of awarding speculative credit.
func _restore_legacy_revivals() -> void:
	var by_species := {}
	var marks := {}
	for id in FOSSIL_CATALOG:
		var meta: Dictionary = FOSSIL_CATALOG[id]
		if not meta.has("deposit"):
			continue
		if is_pickup_collected("dig_" + str(meta.deposit)):
			by_species[meta.species_id] = "revived_" + str(id)
		if story_flags.get("revived_" + str(id), false):
			marks["revived_" + str(id)] = true
	for mon: Dictionary in party + storage_box:
		if mon.get("origin_zone", "") not in ["basalt_haven", "fernhollow", "cycad_spire"]:
			continue
		if mon.get("caught_ball_id", "") != "poke_ball" or mon.get("is_egg", false):
			continue
		var original := str(mon.get("uid", "")).get_slice("_", 0)
		if by_species.has(original):
			marks[by_species[original]] = true
	if marks.size() <= fossils_revived_count:
		story_flags.merge(marks, true)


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
	if f_key == "slightly_warm_rock" and int(bag.get(f_key, 0)) > 0:
		remove_item("slightly_warm_rock", 1, auto_save)
		gold += 500
		if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
			HUDToastManager.show_toast("Lab Tech: \"*sigh*... He got you too, huh? Here's your 500G back.\"")
		return { "ok": false, "reason": "scam_rock_refunded", "refund_gold": 500 }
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
	if f_meta.has("deposit"):
		set_flag("revived_" + f_key, true, false)

	var destination := "party"
	if party.size() < MAX_PARTY_SIZE:
		party.append(creature.duplicate(true))
		party_changed.emit()
	else:
		# Route automatically to AmberBox via deep-copy deposit semantics with valid pc_box/pc_slot
		add_creature_to_storage_box(creature, true)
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

func _canonical_map_zone_id(zone_id: String) -> String:
	var key := zone_id.strip_edges().to_lower()
	if WORLD_MAP_ZONE_ALIASES.has(key):
		return str(WORLD_MAP_ZONE_ALIASES[key])
	return key


func get_world_map_node(zone_id: String) -> Dictionary:
	var key := _canonical_map_zone_id(zone_id)
	for node in WORLD_MAP_NODES:
		if str(node["zone_id"]) == key:
			return node
	return {}


func get_world_map_rest_house(rest_id: String) -> Dictionary:
	var key := rest_id.strip_edges().to_lower()
	for rh in WORLD_MAP_REST_HOUSES:
		if str(rh.get("rest_id", "")).to_lower() == key:
			return rh
	return {}


func get_world_map_rest_houses_for_region(region_id: String) -> Array[Dictionary]:
	var clean_reg := region_id.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for rh in WORLD_MAP_REST_HOUSES:
		if str(rh.get("region_id", "mesozoic_basin")) == clean_reg:
			out.append(rh)
	return out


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
	if TyranidSpeciesDB.is_tyranid(key) or OtterLineSpeciesDB.is_otter_line(key) or ElementalRegiDB.is_elemental_regi(key) or ChonkSpeciesDB.is_chonk(key) or AmbreeEvolutionDB.is_ambree_line(key) or ExclusiveAnomaliesDB.is_exclusive_anomaly(key) or OriginalLegendariesDB.is_original_legendary(key) or DeoxysFormDB.FORM_ORDER.has(key) or LegendaryFormManager.has_base_species(key) or LegendaryFormManager.has_form(key):
		return true
	return SPECIES_BASE_DATA.has(key) or ported_species_db.has(key)


func get_species_data(species_id: String) -> Dictionary:
	var key := species_id.strip_edges().to_lower()
	if TyranidSpeciesDB.is_tyranid(key):
		return TyranidSpeciesDB.build_species_base_entry(key)
	if OtterLineSpeciesDB.is_otter_line(key):
		return OtterLineSpeciesDB.build_species_base_entry(key)
	if ElementalRegiDB.is_elemental_regi(key):
		return ElementalRegiDB.build_species_base_entry(key)
	if ChonkSpeciesDB.is_chonk(key):
		return ChonkSpeciesDB.build_species_base_entry()
	if AmbreeEvolutionDB.is_ambree_line(key):
		return AmbreeEvolutionDB.build_species_base_entry(key)
	if ExclusiveAnomaliesDB.is_exclusive_anomaly(key):
		return ExclusiveAnomaliesDB.build_species_base_entry(key)
	if OriginalLegendariesDB.is_original_legendary(key):
		return OriginalLegendariesDB.build_species_base_entry(key)
	if DeoxysFormDB.FORM_ORDER.has(key):
		var base_d: Dictionary = ported_species_db.get(DeoxysFormDB.BASE_SPECIES_ID, {}) as Dictionary
		return DeoxysFormDB.build_species_entry_for_form(key, base_d)
	if LegendaryFormManager.has_base_species(key):
		return LegendaryFormManager.get_base_species_data(key)
	if LegendaryFormManager.has_form(key):
		var fd := LegendaryFormManager.get_form_data(key)
		var base_sp := str(fd.get("base_species_id", ""))
		var base_e: Dictionary = OriginalLegendariesDB.build_species_base_entry(base_sp) if OriginalLegendariesDB.is_original_legendary(base_sp) else (ported_species_db.get(base_sp, LegendaryFormManager.get_base_species_data(base_sp)) as Dictionary)
		return LegendaryFormManager.build_species_entry_for_form(key, base_e)
	if SPECIES_BASE_DATA.has(key):
		return SPECIES_BASE_DATA[key] as Dictionary
	if ported_species_db.has(key):
		return ported_species_db[key] as Dictionary
	return {}


# Fill gaps in imported fossil lines. Keep the original late moves and the
# same power gates as all other level-up and reminder moves.
const FOSSIL_FIELD_MOVES := {
	"cranidos": {1: "tackle", 7: "rock_throw", 17: "headbutt", 24: "rock_tomb", 32: "take_down"},
	"rampardos": {1: "tackle", 7: "rock_throw", 17: "headbutt", 24: "rock_tomb", 32: "take_down", 38: "rock_slide"},
	"shieldon": {8: "rock_throw", 14: "mud_shot", 24: "ancient_power"},
	"bastiodon": {8: "rock_throw", 14: "mud_shot", 24: "ancient_power", 33: "rock_slide"},
	"relicanth": {10: "rock_tomb", 16: "mud_shot", 23: "ancient_power", 35: "take_down"},
	"amaura": {6: "ice_shard", 14: "ancient_power", 20: "frost_breath", 29: "snowscape", 36: "aurora_veil"},
	"aurorus": {6: "ice_shard", 14: "ancient_power", 20: "frost_breath", 29: "snowscape", 36: "aurora_veil"},
	"yanma": {10: "bug_bite", 19: "aerial_ace", 28: "ancient_power"},
	"yanmega": {10: "bug_bite", 19: "aerial_ace", 28: "ancient_power"},
	"anorith": {18: "rock_tomb", 25: "ancient_power"},
	"armaldo": {6: "rock_throw", 10: "bug_bite", 18: "rock_tomb", 25: "ancient_power", 40: "rock_slide"},
}

func get_species_learnset(species_id: String) -> Array:
	# Imported level-one reminder moves become real milestones. Never
	# modify the source data shared by other saves and evolution forms.
	var authored := _authored_learnset(species_id)
	var adjusted: Array = []
	var changed := false
	var additions: Dictionary = FOSSIL_FIELD_MOVES.get(species_id.strip_edges().to_lower(), {})
	if not additions.is_empty():
		authored = authored.duplicate()
		for lv in additions:
			var move_id: String = additions[lv]
			if authored.any(func(existing): return existing.move_id == move_id):
				continue
			authored.append({"level": lv, "move_id": move_id})
			changed = true
	for row in authored:
		var original := int(row.get("level", 1))
		var unlock := maxi(original, move_training_level(str(row.move_id)))
		if unlock != original:
			adjusted.append({"level": unlock, "move_id": row.move_id})
			changed = true
		else:
			adjusted.append(row)
	if changed:
		adjusted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.level) < int(b.level))
	return adjusted


func _authored_learnset(species_id: String) -> Array:
	var key := species_id.strip_edges().to_lower()
	if TyranidSpeciesDB.is_tyranid(key):
		return TyranidSpeciesDB.get_learnset(key)
	if OtterLineSpeciesDB.is_otter_line(key):
		return OtterLineSpeciesDB.get_learnset(key)
	if ElementalRegiDB.is_elemental_regi(key):
		return ElementalRegiDB.get_learnset(key)
	if ChonkSpeciesDB.is_chonk(key):
		return ChonkSpeciesDB.get_learnset()
	if AmbreeEvolutionDB.is_ambree_line(key):
		return AmbreeEvolutionDB.get_learnset_for_species(key)
	if ExclusiveAnomaliesDB.is_exclusive_anomaly(key):
		return ExclusiveAnomaliesDB.get_learnset_for_species(key)
	if DeoxysFormDB.FORM_ORDER.has(key):
		key = DeoxysFormDB.BASE_SPECIES_ID
	elif LegendaryFormManager.has_form(key):
		key = str(LegendaryFormManager.get_form_data(key).get("base_species_id", key))
	if OriginalLegendariesDB.is_original_legendary(key):
		return OriginalLegendariesDB.get_learnset_for_species(key)
	if LegendaryFormManager.has_base_species(key):
		return (LegendaryFormManager.get_base_species_data(key).get("learnset", []) as Array).duplicate(true)
	if SPECIES_LEARNSETS.has(key):
		return SPECIES_LEARNSETS[key] as Array
	if ported_learnsets.has(key):
		return ported_learnsets[key] as Array
	return []


# Index the excavation supplement separately so existing collection numbers and rewards stay intact.
const EXCAVATION_SPECIES := {
	"glimray": {
		"habitat": "Abyssal Trench - Lamp Fossil",
		"blurb": "It flicks its bright tail against the seabed. Divers once mistook the trail of sparks for a line of runway lamps.",
	},
	"mantalume": {
		"habitat": "Evolve Glimray at Lv. 30",
		"blurb": "Its fin edges pulse in sequence. A whole school can guide a lost submarine home without surfacing.",
	},
	"cindlet": {
		"habitat": "Basalt Isles - Kiln Fossil",
		"blurb": "Each new ring on its shell records an eruption. The black seams glow when it sleeps.",
	},
	"kilncoil": {
		"habitat": "Evolve Cindlet at Lv. 32",
		"blurb": "It spins wet ash into a spiral furnace. Potters still search the isles for the blue glaze it leaves behind.",
	},
	"tuftalon": {
		"habitat": "Stormcrest Highlands - Quill Fossil",
		"blurb": "It hooks one claw into a crack before spreading its wings. Its first flight can last a whole afternoon.",
	},
	"galehook": {
		"habitat": "Evolve Tuftalon at Lv. 34",
		"blurb": "Hunters once followed the whistle of its long crest to shelter. It senses an avalanche before the snow moves.",
	},
}


func get_basin_paleodex_catalog() -> Array[Dictionary]:
	var combined: Array[Dictionary] = []
	for native in PALEODEX_CATALOG:
		combined.append(native)
	var next_dex := PALEODEX_CATALOG.size() + 1
	for oid in OriginalLegendariesDB.get_all_ids():
		var e := OriginalLegendariesDB.get_entry(oid)
		combined.append({
			"id": oid,
			"dex_no": next_dex,
			"name": str(e.get("display_name", oid.capitalize())),
			"types": (e.get("types", ["Dragon"]) as Array).duplicate(),
			"base_stats": (e.get("base_stats", {}) as Dictionary).duplicate(true),
			"blurb": str(e.get("lore", "")),
			"era_tag": str(e.get("era_tag", "Post-Game")),
			"habitat": str(e.get("habitat", "Kindle Isles")),
			"is_original_legendary": true,
		})
		next_dex += 1
	for aid in AmbreeEvolutionDB.get_all_species_ids():
		var ae := AmbreeEvolutionDB.build_species_base_entry(aid)
		combined.append({
			"id": aid,
			"dex_no": next_dex,
			"name": str(ae.get("display_name", aid.capitalize())),
			"types": (ae.get("types", ["Normal"]) as Array).duplicate(),
			"base_stats": (ae.get("base_stats", {}) as Dictionary).duplicate(true),
			"blurb": str(ae.get("blurb", "")),
			"era_tag": "Amber Lineage",
			"habitat": str(ae.get("habitat", "Fernhollow & Kindle Isles")),
			"is_ambree_line": true,
		})
		next_dex += 1
	var ce := ChonkSpeciesDB.build_species_base_entry()
	combined.append({
		"id": ChonkSpeciesDB.SPECIES_ID,
		"dex_no": int(ce.get("dex_id", ChonkSpeciesDB.DEX_ID)),
		"name": str(ce.get("display_name", "Chonk 2.0")),
		"species": str(ce.get("species", "Cinnamon Roll Pokémon")),
		"types": (ce.get("types", ["Normal", "Fairy"]) as Array).duplicate(),
		"base_stats": (ce.get("base_stats", {}) as Dictionary).duplicate(true),
		"weight_kg": float(ce.get("weight_kg", 999.9)),
		"signature_item": str(ce.get("signature_item", "Sweet Strawberry")),
		"held_item": str(ce.get("held_item_label", "Berry / Sweet Strawberry")),
		"sprites": (ce.get("sprites", {}) as Dictionary).duplicate(true),
		"blurb": str(ce.get("blurb", "")),
		"era_tag": str(ce.get("era_tag", "Ancient")),
		"habitat": str(ce.get("habitat", "Route 1 Bridge & Kindle Isles")),
		"is_gag_prototype": true,
	})
	# Prehistoric Amber Otter Line (#052 Ottebble -> #053 Lutrickle -> #054 Enhydrug)
	for ot_id in OtterLineSpeciesDB.get_all_species_ids():
		var oe := OtterLineSpeciesDB.build_species_base_entry(ot_id)
		combined.append({
			"id": ot_id,
			"dex_no": int(oe.get("dex_id", 52)),
			"name": str(oe.get("display_name", ot_id.capitalize())),
			"species": str(oe.get("species", "Amber Otter Pokémon")),
			"types": (oe.get("types", ["Water"]) as Array).duplicate(),
			"base_stats": (oe.get("base_stats", {}) as Dictionary).duplicate(true),
			"sprites": (oe.get("sprites", {}) as Dictionary).duplicate(true),
			"blurb": str(oe.get("blurb", "")),
			"era_tag": str(oe.get("era_tag", "Triassic")),
			"habitat": str(oe.get("habitat", "Lilypools")),
			"evolution_summary": str(oe.get("evolution_summary", "")),
		})
	# Operation Synapse Swarm Expansion (#081–#117)
	for tid in TyranidSpeciesDB.get_all_species_ids():
		var te := TyranidSpeciesDB.build_species_base_entry(tid)
		combined.append({
			"id": tid,
			"dex_no": int(te.get("dex_id", 81)),
			"name": str(te.get("display_name", tid.capitalize())),
			"species": str(te.get("species", "Swarm Bio-Form")),
			"types": (te.get("types", ["Bug", "Dark"]) as Array).duplicate(),
			"base_stats": (te.get("base_stats", {}) as Dictionary).duplicate(true),
			"sprites": (te.get("sprites", {}) as Dictionary).duplicate(true),
			"blurb": str(te.get("blurb", "")),
			"era_tag": "Swarm",
			"habitat": str(te.get("habitat", "Synapse Anomaly: Basalt Chasm")),
			"evolution_summary": str(te.get("evolution_summary", "")),
			"is_swarm_expansion": true,
		})
	# Elemental Regi Titans (12 Remaining Types -> 18/18 Full Type Regi Pantheon)
	for regi_id in ElementalRegiDB.get_all_species_ids():
		var re_d := ElementalRegiDB.build_species_base_entry(regi_id)
		combined.append({
			"id": regi_id,
			"dex_no": int(re_d.get("dex_id", 10901)),
			"name": str(re_d.get("display_name", regi_id.capitalize())),
			"species": str(re_d.get("species", "Ancient Titan Pokémon")),
			"types": (re_d.get("types", ["Rock"]) as Array).duplicate(),
			"base_stats": (re_d.get("base_stats", {}) as Dictionary).duplicate(true),
			"sprites": (re_d.get("sprites", {}) as Dictionary).duplicate(true),
			"blurb": str(re_d.get("blurb", "")),
			"era_tag": str(re_d.get("era_tag", "Ancient Titan")),
			"habitat": str(re_d.get("habitat", "Braille Monolith Vault")),
			"is_elemental_regi": true,
		})
	# Mesozoic Pantheon & Stratum Species (16 additional originals with sprites, sanctuaries & custom fusions)
	var meso_extra_ids: Array[String] = [
		"calderex", "aurevoir", "chicxulith", "gondwaroot", "voltaeryx",
		"tarwraith", "glaciomast", "solatitan", "aetheronyx", "chronofossil",
		"ambershell", "ankylosteel", "pyroraptor", "rexolith", "triceroot", "voltraptor",
	]
	for mx_id in meso_extra_ids:
		var mx_d: Dictionary = SPECIES_BASE_DATA.get(mx_id, {}) as Dictionary
		if mx_d.is_empty():
			continue
		combined.append({
			"id": mx_id,
			"dex_no": next_dex,
			"name": str(mx_d.get("display_name", mx_id.capitalize())),
			"types": (mx_d.get("types", ["Normal"]) as Array).duplicate(),
			"base_stats": (mx_d.get("base_stats", {}) as Dictionary).duplicate(true),
			"blurb": str(mx_d.get("blurb", "")),
			"era_tag": str(SPECIES_ERA_MAP.get(mx_id, "Cretaceous")),
			"habitat": str(mx_d.get("habitat", "Pangea Basin")),
			"is_legendary": bool(mx_d.get("is_legendary", false)),
			"is_mythical": bool(mx_d.get("is_mythical", false)),
		})
		next_dex += 1
	for entry in combined:
		next_dex = maxi(next_dex, int(entry.get("dex_no",0))+1)
	for id in EXCAVATION_SPECIES:
		var specimen := get_species_data(id).duplicate(true)
		specimen.merge(EXCAVATION_SPECIES[id])
		specimen.merge({"id":id, "name":specimen.display_name, "era_tag":SPECIES_ERA_MAP[id], "dex_no":next_dex})
		combined.append(specimen)
		next_dex += 1
	return combined


func get_national_paleodex_catalog() -> Array[Dictionary]:
	var combined: Array[Dictionary] = get_basin_paleodex_catalog()
	var no := combined.size() + 1
	var seen := {}
	var result: Array[Dictionary] = []
	combined.append_array(ported_paleodex_catalog)
	for spec in combined:
		if not seen.has(spec.id):
			result.append(spec)
			seen[spec.id] = true
	# Keep existing numbers intact. These registered lines and anomalous
	# forms have distinct catch records but no row in the regional lists.
	for id: String in ["audino", "nautilore", "thalassor", "shaymin", "armored_mewtwo", "crystal_onix", "primal_dialga", "shadow_ho_oh", "shadow_lugia"]:
		if seen.has(id): continue
		var data := get_species_data(id).duplicate(true)
		data.id = id
		data.dex_no = no
		data.name = data.get("display_name", id.capitalize())
		data.habitat = get_pokemon_location(id)
		data.era_tag = "Field records"
		data.blurb = data.get("blurb", "")
		result.append(data)
		no += 1
	return result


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
	var canon := _canonical_map_zone_id(key)
	if active_rift_outbreaks.has(canon):
		return (active_rift_outbreaks[canon] as Dictionary).duplicate(true)
	for raw_k in active_rift_outbreaks.keys():
		if _canonical_map_zone_id(str(raw_k)) == canon:
			return (active_rift_outbreaks[raw_k] as Dictionary).duplicate(true)
	return {}


const ZONE_VISIT_EQUIVALENTS: Dictionary = {
	"route_1_triassic_basin": "route_1",
	"route_2_triassic_basin": "route_2",
	"route_3_amber_canopy": "route_3",
	"route_4_amber_canopy": "route_4",
	"route_5_coastal_lagoon": "route_5",
	"route_6_volcanic_caldera": "route_6",
	"route_7_storm_glass_caverns": "route_7",
	"route_8_obsidian_badlands": "route_8",
	"route_9_glacial_ridge": "route_9",
	"route_10_rimwatch_trail": "route_10",
	"route_11_high_badlands": "route_11",
	"basalt_haven_fuse_crucible": "fuse_crucible",
	"proving_pit_rental": "proving_pit",
	"rh_mirewatch_cabin": "route_rest_mirewatch",
	"rh_canopy_tent": "route_rest_canopy",
	"fusion_splice_port": "splice_port",
	"fusion_coral_atoll": "prism_shoreline",
	"fusion_basalt_isles": "caldera_arch",
	"fusion_verdant_hollow": "helix_atoll",
	"fusion_conduit_spire": "umbra_crypt",
	"fusion_abyssal_trench": "glacier_vault",
	"fusion_apex_sanctum": "apex_distortion_spire",
}


func _canonical_visit_zone_id(zone_id: String) -> String:
	var key := zone_id.strip_edges().to_lower()
	if ZONE_VISIT_EQUIVALENTS.has(key):
		return str(ZONE_VISIT_EQUIVALENTS[key])
	if key != "route_1" and WORLD_MAP_ZONE_ALIASES.has(key):
		return str(WORLD_MAP_ZONE_ALIASES[key])
	return key


func is_zone_visited(zone_id: String) -> bool:
	var key := zone_id.strip_edges().to_lower()
	if key.is_empty():
		return false
	if visited_zones.has(key):
		return true
	var vcanon := _canonical_visit_zone_id(key)
	if visited_zones.has(vcanon):
		return true
	for vz in visited_zones:
		if _canonical_visit_zone_id(str(vz)) == vcanon:
			return true
	return false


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
	var vcanon := _canonical_visit_zone_id(key)
	if not vcanon.is_empty() and vcanon != key and not visited_zones.has(vcanon):
		visited_zones.append(vcanon)
	if set_as_current and current_zone_id != key:
		current_zone_id = key
		current_zone_changed.emit(key)
		# Let ZoneManager call GameState.on_zone_entered(dest_zone_id) so same-route Fulguiraptor
		# encounters roll BEFORE Fulguiraptor moves away!
		if (ZoneManager == null or not ZoneManager.transition_owns_entry_hooks) and has_flag("act2_ash_squall_triggered"):
			if key != roaming_fulguiraptor_zone.strip_edges().to_lower():
				advance_roaming_fulguiraptor()
	if auto_save and added:
		save_game()
	return added


# ==============================================================================
# LIVE ROAMING FULGUIRAPTOR & CHRONO-RIFT WORLD MAP TRACKING APIs
# ==============================================================================

const ROAMING_FULGUIRAPTOR_ROUTES: Array[String] = [
	"route_1", "route_2", "route_3", "route_4", "route_5",
	"route_6", "route_7", "route_8", "route_9", "route_10", "route_11",
]
const ROAMER_ROUTES: Array[String] = [
	"route_1", "route_2", "route_3", "route_4", "route_5",
	"route_6", "route_7", "route_8", "route_9", "route_10", "route_11",
]
const ROAMER_ENCOUNTER_CHANCE: float = 0.35 # 35% chance on entering or rolling wild grass in its route

const ROAMING_FULGUIRAPTOR_ADJ: Dictionary = {
	"route_1": ["route_2"],
	"route_2": ["route_1", "route_3"],
	"route_3": ["route_2", "route_4"],
	"route_4": ["route_3", "route_5"],
	"route_5": ["route_4", "route_6"],
	"route_6": ["route_5", "route_7", "route_8"],
	"route_7": ["route_6", "route_8"],
	"route_8": ["route_6", "route_7", "route_9"],
	"route_9": ["route_8", "route_10"],
	"route_10": ["route_9", "route_11"],
	"route_11": ["route_10"],
}

const DAILY_CHRONO_RIFT_ROUTES: Array[String] = [
	"route_4", "route_6", "route_8", "route_10", "route_12_storm_atoll", "route_14_fernhollow_cay",
]


func set_roaming_fulguiraptor_caught(caught: bool = true) -> void:
	roaming_fulguiraptor_caught = caught
	if caught:
		roaming_fulguiraptor_hp_ratio = 1.0
	if roaming_legendaries.has("fulguiraptor") and roaming_legendaries["fulguiraptor"] is Dictionary:
		(roaming_legendaries["fulguiraptor"] as Dictionary)["is_caught"] = caught
	roamer_moved.emit("" if caught else roaming_fulguiraptor_zone)


func set_roaming_fulguiraptor_hp_ratio(hp_ratio: float) -> void:
	roaming_fulguiraptor_hp_ratio = clampf(hp_ratio, 0.01, 1.0)
	if roaming_legendaries.has("fulguiraptor") and roaming_legendaries["fulguiraptor"] is Dictionary:
		var st := roaming_legendaries["fulguiraptor"] as Dictionary
		var mhp := maxi(1, int(st.get("max_hp", 160)))
		st["current_hp"] = clampi(int(roundf(float(mhp) * roaming_fulguiraptor_hp_ratio)), 1, mhp)


func on_zone_entered(new_zone_id: String) -> Dictionary:
	## Updates current_zone_id, marks the entered location visited for Pokémon-style map reveal,
	## and runs the Act 2 Ash Squall Roaming Fulguiraptor hook:
	##  - If the player walked into Fulguiraptor's active route, rolls check_roaming_fulguiraptor_encounter()
	##    BEFORE advancing it so they can actually intercept it!
	##  - Otherwise advances Fulguiraptor to a new route and emits roamer_moved.
	var clean_id := new_zone_id.strip_edges().to_lower()
	if not clean_id.is_empty():
		mark_zone_visited(clean_id, false, false)
	if not clean_id.is_empty() and current_zone_id != clean_id:
		current_zone_id = clean_id
		current_zone_changed.emit(clean_id)
	elif not clean_id.is_empty():
		current_zone_id = clean_id

	if not roaming_fulguiraptor_caught and has_flag("act2_ash_squall_triggered"):
		if current_zone_id == roaming_fulguiraptor_zone.strip_edges().to_lower():
			return check_roaming_fulguiraptor_encounter()
		advance_roaming_fulguiraptor()

	return {}


func check_roaming_fulguiraptor_encounter(force_roll: bool = false) -> Dictionary:
	## Rolls a 35% Roaming Fulguiraptor encounter on its active route, preserving damaged HP ratio
	## and granting +1 bonus shiny roll via roll_is_shiny(1).
	if roaming_fulguiraptor_caught:
		return {}
	if current_zone_id.strip_edges().to_lower() != roaming_fulguiraptor_zone.strip_edges().to_lower():
		return {}
	if not force_roll and randf() > ROAMER_ENCOUNTER_CHANCE:
		return {}

	var is_sh := false
	if roaming_legendaries is Dictionary and roaming_legendaries.get("fulguiraptor") is Dictionary:
		var r_rec: Dictionary = roaming_legendaries["fulguiraptor"] as Dictionary
		if r_rec.has("is_shiny"):
			is_sh = bool(r_rec["is_shiny"])
		else:
			is_sh = roll_is_shiny(1)
			r_rec["is_shiny"] = is_sh
	else:
		is_sh = roll_is_shiny(1)

	return {
		"species_id": "fulguiraptor",
		"level": 50,
		"is_roamer": true,
		"hp_ratio": clampf(roaming_fulguiraptor_hp_ratio, 0.01, 1.0),
		"is_shiny": is_sh,
	}


func advance_roaming_fulguiraptor(prefer_adjacent: bool = true) -> String:
	## Advances Fulguiraptor across route_1..route_11 on zone transitions, preferring
	## adjacent or unvisited routes, syncing RoamingLegendaryManager state, and emitting roamer_moved.
	if roaming_fulguiraptor_caught:
		return ""
	var cur := roaming_fulguiraptor_zone.strip_edges().to_lower()
	if not ROAMING_FULGUIRAPTOR_ROUTES.has(cur):
		cur = "route_7"
	if not _roaming_fulguiraptor_recent_routes.has(cur):
		_roaming_fulguiraptor_recent_routes.append(cur)
	if _roaming_fulguiraptor_recent_routes.size() >= ROAMING_FULGUIRAPTOR_ROUTES.size():
		_roaming_fulguiraptor_recent_routes = [cur]

	var candidates: Array[String] = []
	if prefer_adjacent and ROAMING_FULGUIRAPTOR_ADJ.has(cur):
		for adj in (ROAMING_FULGUIRAPTOR_ADJ[cur] as Array):
			var s := str(adj)
			if s != cur and not _roaming_fulguiraptor_recent_routes.has(s):
				candidates.append(s)
		if candidates.is_empty():
			for adj in (ROAMING_FULGUIRAPTOR_ADJ[cur] as Array):
				var s := str(adj)
				if s != cur:
					candidates.append(s)
	if candidates.is_empty():
		for r in ROAMING_FULGUIRAPTOR_ROUTES:
			if r != cur and not _roaming_fulguiraptor_recent_routes.has(r):
				candidates.append(r)
	if candidates.is_empty():
		for r in ROAMING_FULGUIRAPTOR_ROUTES:
			if r != cur:
				candidates.append(r)

	var next_zone: String = candidates[randi() % candidates.size()] if not candidates.is_empty() else "route_7"
	roaming_fulguiraptor_zone = next_zone
	if not _roaming_fulguiraptor_recent_routes.has(next_zone):
		_roaming_fulguiraptor_recent_routes.append(next_zone)

	if roaming_legendaries.has("fulguiraptor") and roaming_legendaries["fulguiraptor"] is Dictionary:
		(roaming_legendaries["fulguiraptor"] as Dictionary)["current_route_id"] = next_zone

	roamer_moved.emit(next_zone)
	return next_zone


func get_active_chrono_rifts() -> Array[Dictionary]:
	## Returns active Chrono-Rift portal locations for WorldMapUI.gd:
	##   - Landmark portals at the Steamworks, The Caldera (Caldera Observatory), and Bone Cathedral
	##   - Plus a rotating daily Chrono-Rift surge route with +2 bonus shiny rolls.
	var rifts: Array[Dictionary] = []
	var postgame_open: bool = (
		main_story_act >= 3
		or rift_capacitor_shattered
		or bool(get_flag("act3_caldera_cleared", false))
		or int(side_story_progress.get("fractured_sky", 0)) >= 1
		or int(side_story_progress.get("echoes_of_the_accord", 0)) >= 1
		or bool(get_flag("orin_echoes_accord_dispatched", false))
	)
	if not postgame_open:
		return rifts

	rifts.append({
		"rift_id": "rift_geyserwind_hall",
		"zone_id": "geyserwind_hall",
		"display_name": "Steamworks",
		"portal_title": "Tempest Chrono-Rift",
		"species_hint": "Sky & Cosmic Distortions",
		"bonus_shiny_rolls": 1,
		"is_daily_rift": false,
		"active": true,
	})
	rifts.append({
		"rift_id": "rift_worldhearth",
		"zone_id": "worldhearth_observatory",
		"display_name": "The Caldera",
		"portal_title": "Caldera Ultra-Chrono Breach",
		"species_hint": "Ultra Beasts & Apex Anomalies",
		"bonus_shiny_rolls": 1,
		"is_daily_rift": false,
		"active": true,
	})
	rifts.append({
		"rift_id": "rift_obsidian_ossuary",
		"zone_id": "obsidian_ossuary",
		"display_name": "Bone Cathedral",
		"portal_title": "Obsidian Chrono-Loom Archway",
		"species_hint": "40 Mainline Legendaries & Mythicals",
		"bonus_shiny_rolls": 1,
		"is_daily_rift": false,
		"active": true,
	})

	# Rotating Daily Rift Route (deterministic by save_day_counter)
	var day_idx := posmod(maxi(1, save_day_counter) - 1, DAILY_CHRONO_RIFT_ROUTES.size())
	var daily_route: String = DAILY_CHRONO_RIFT_ROUTES[day_idx]
	rifts.append({
		"rift_id": "rift_daily_%s" % daily_route,
		"zone_id": daily_route,
		"display_name": daily_route.replace("_", " ").capitalize(),
		"portal_title": "Daily Chrono-Rift Surge",
		"species_hint": "High-Resonance Distortion Anomaly",
		"bonus_shiny_rolls": 2,
		"is_daily_rift": true,
		"active": true,
	})
	return rifts


func is_ptero_taxi_unlocked() -> bool:
	if ptero_taxi_unlocked:
		return true
	if bool(get_flag(StoryFlags.FAST_TRAVEL_UNLOCKED, false)):
		return true
	if int(bag.get("ptero_whistle", 0)) > 0:
		return true
	if is_trial_cleared("trial_01_taro") or get_cleared_trials_count() >= 1:
		return true
	return false


func unlock_ptero_taxi(auto_save: bool = false) -> bool:
	ptero_taxi_unlocked = true
	set_flag(StoryFlags.FAST_TRAVEL_UNLOCKED, true, false)
	bag["ptero_whistle"] = maxi(1, int(bag.get("ptero_whistle", 0)))
	if auto_save:
		save_game()
	return true


func set_fast_travel_locked(locked: bool) -> void:
	fast_travel_locked = locked
	set_flag("fast_travel_locked", locked, false)


func can_fast_travel_to(zone_id: String) -> bool:
	if fast_travel_locked or bool(get_flag("fast_travel_locked", false)):
		return false
	if not is_ptero_taxi_unlocked():
		return false
	if FastTravelManager != null and not FastTravelManager.is_unlocked():
		return false
	var node := get_world_map_node(zone_id)
	if node.is_empty():
		return false
	if str(node.get("region_id", "mesozoic_basin")) == "fusion_region" and not is_fusion_region_unlocked():
		return false
	return bool(node.get("can_fast_travel", false)) and is_zone_visited(zone_id)


const QUEST_TO_MAP_ZONES: Dictionary = {
	"msq_act1_fuse_crucible": ["basalt_haven", "fuse_crucible"],
	"msq_act1_sparkcrag_caverns": ["sparkcrag"],
	"msq_act2_drakeperch_spire": ["drakeperch", "drakeperch_spire"],
	"msq_act2_ashcradle_foundry": ["ashcradle"],
	"msq_act3_worldhearth_descent": ["geyserwind_hall"],
	"msq_act3_circuit_amphitheater": ["rimwatch_camp", "epoch_citadel_hub"],
	"side_worldhearth_observatory": ["worldhearth_observatory", "geyserwind_hall"],
	"side_hearthstone_mess_hall": ["hearthstone_mess_hall", "ochrebasin"],
	"side_obsidian_ossuary": ["obsidian_ossuary", "caldera_flats"],
	"side_kindle_museum_critters": ["kindle_museum", "amberlink_hub"],
	"side_dormant_amber_lifts": ["sparkcrag"],
	"side_gilded_anomaly": ["gilded_anomaly_outskirts", "basalt_haven"],
	"side_proving_pit_rental": ["proving_pit_rental", "proving_pit", "drakeperch"],
	"side_basalt_haven_outpost": ["basalt_haven_outpost", "basalt_haven"],
	"operation_synapse": ["basalt_chasm_chrono_rift", "basalt_haven"],
}

const MISSION_TO_MAP_ZONES: Dictionary = {
	"mission_wake_chonk": ["route_1", "route_1_triassic_basin", "basalt_haven"],
	"mission_paleo_bike": ["fernhollow"],
	"mission_spiritomb_cairn": ["obsidian_ossuary", "caldera_flats"],
	"mission_sun_plume_covenant": ["cycad_spire"],
}


const TABLET_STOPS := ["basalt_haven", "ochrebasin", "tideglass_cove", "ashcradle", "frosthearth", "cycad_spire"]
const TRACKED_QUEST := "field_kit_tracked_quest"


# Resolve from the live stage on each visit. Only the quest ID belongs in the save.
func field_objective(entry: Dictionary) -> Dictionary:
	var id := str(entry.get("quest_id", entry.get("id", "")))
	var stage := int(entry.get("stage", 0))
	var zones: Array = QUEST_TO_MAP_ZONES.get(id, MISSION_TO_MAP_ZONES.get(id, []))
	var detail := str(entry.get("current_objective", entry.get("objective", entry.get("description", ""))))
	if id.begins_with("guardian_"):
		var trails := preload("res://scripts/quests/guardian_trails.gd")
		var guardian_id := id.trim_prefix("guardian_")
		if trails.TRAILS.has(guardian_id):
			zones = [trails.location(guardian_id, stage)]
			detail = format_story_text(detail)
	match id:
		"side_dormant_amber_lifts":
			zones = []
			var stops: Array[String] = []
			for stop in [
				["lift_basalt_sparkcrag", "sparkcrag", "Galvona Caverns"],
				["lift_ochre_ashcradle", "ashcradle", "Kilnwick Foundry"],
				["lift_cycad_drakeperch", "basalt_haven", "Gilded Trail"],
				["lift_frost_rimwatch", "rimwatch_camp", "Rimwatch Ascent"]
			]:
				if not QuestManager.is_amber_lift_unlocked(stop[0]):
					zones.append(stop[1])
					stops.append(stop[2])
			detail = "Press L with an Electric partner or clear the nest. Remaining lifts • " + ", ".join(stops)
		"side_hearthstone_mess_hall":
			detail = "Ochre Town • Win all three courses at the Mess Hall today (%d/3)." % QuestManager.feast_wins().size()
		"side_mover_cup":
			var stages: Array = preload("res://scripts/quests/mover_cup.gd").STAGES
			if stage >= 0 and stage < stages.size():
				zones = [stages[stage][0]]
		"side_last_ferry":
			zones = ["bogstilt" if stage >= 1 else "tideglass_cove"]
		"side_whistle":
			zones = ["whaleback_viaduct" if stage == 4 else "bellwick"]
		"side_fourth_footprint":
			if stage >= 0 and stage < TABLET_STOPS.size():
				zones = [TABLET_STOPS[stage]]
		"mission_paleo_bike":
			detail = MissionManager.get_paleo_bike_stage_objective()
		"operation_synapse":
			if OperationSynapseManager.is_swarmlord_resolved() or OperationSynapseManager.can_synthesize_dampener():
				zones = ["basalt_haven"]
				detail = "Return to Prof. von Valencius in Basalt Haven Lab for your emblem." if OperationSynapseManager.is_swarmlord_resolved() else "Ten forms recorded. Bring the survey to Basalt Haven Lab for the Dampener."
			elif OperationSynapseManager.can_enter_chrono_rift():
				zones = ["basalt_chasm_chrono_rift"]
				var count := OperationSynapseManager.get_severed_spires().size()
				detail = "Enter the Rift Heart in Basalt Chasm. Catch or defeat the Lv.85 Swarmlord." if count >= 3 else "Rift west of Basalt Haven's plaza • %d/3 spires silent. Catch or defeat both guardians at each spire." % count
			elif OperationSynapseManager.get_current_act() >= 1:
				zones = []
				var sites: Array[String] = []
				for area in OperationSynapseManager.get_anomaly_zones():
					for sid in area.species_pool:
						var record: Dictionary = paleodex.get(sid, {})
						if not record.get("seen", false) and not record.get("caught", false):
							zones.append(area.map_zone_key)
							sites.append(area.display_name)
							break
				detail = "%d/10 Swarm forms recorded. Look for violet markers near %s." % [OperationSynapseManager.get_registered_swarm_count(), ", ".join(sites.slice(0, 2))]
			else:
				zones = ["basalt_haven"]
	return {
		"quest_id": id, "title": str(entry.get("title", id.capitalize())), "detail": detail,
		"zones": zones, "zone_id": str(zones[0]) if not zones.is_empty() else "",
		"progress": int(entry.get("progress", entry.get("current", 0))), "target": int(entry.get("target", 1)),
	}


func field_journal() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen := {}
	for entry in QuestManager.get_active_quests() + MissionManager.get_active_missions() + MissionManager.get_ready_missions():
		var objective := field_objective(entry)
		if not seen.has(objective.quest_id):
			seen[objective.quest_id] = true
			result.append(objective)
	return result


func tracked_field_objective() -> Dictionary:
	var id := str(get_flag(TRACKED_QUEST, ""))
	if not id.is_empty():
		for objective in field_journal():
			if objective.quest_id == id:
				return objective
	return {}


func get_triggered_map_quests_for_zone(zone_id: String) -> Array[Dictionary]:
	## Returns ONLY quests/missions the player has actually accepted or triggered via NPC/place
	## whose objective targets `zone_id`. Never reveals unaccepted or untriggered quests.
	var out: Array[Dictionary] = []
	var clean_z := zone_id.strip_edges().to_lower()
	if clean_z.is_empty():
		return out
	var canon_z := _canonical_visit_zone_id(clean_z)

	# 1. Active QuestManager quests explicitly started by talking to an NPC or triggering a landmark
	if QuestManager != null and QuestManager.has_method("get_active_quests"):
		for q_raw in QuestManager.get_active_quests():
			if not (q_raw is Dictionary):
				continue
			var qd: Dictionary = q_raw as Dictionary
			var qid := str(qd.get("quest_id", "")).strip_edges().to_lower()
			if qid == "operation_synapse" and OperationSynapseManager.get_current_act() < 1:
				continue
			var objective := field_objective(qd)
			var mapped: Array = objective.zones
			var matched := false
			for mz in mapped:
				var mzs := str(mz).to_lower()
				if mzs == clean_z or _canonical_visit_zone_id(mzs) == canon_z:
					matched = true
					break
			if matched:
				out.append({
					"quest_id": qid,
					"zone_id": clean_z,
					"title": str(qd.get("title", qid)).to_upper(),
					"detail": objective.detail,
				})

	# 2. Active MissionManager missions explicitly accepted via NPC / obstacle trigger
	if MissionManager != null and MissionManager.has_method("get_active_missions"):
		for m_raw in MissionManager.get_active_missions() + MissionManager.get_ready_missions():
			if not (m_raw is Dictionary):
				continue
			var md: Dictionary = m_raw as Dictionary
			var mid := str(md.get("id", "")).strip_edges().to_lower()
			var mapped_m: Array = MISSION_TO_MAP_ZONES.get(mid, []) as Array
			var matched_m := false
			for mz in mapped_m:
				var mzs := str(mz).to_lower()
				if mzs == clean_z or _canonical_visit_zone_id(mzs) == canon_z:
					matched_m = true
					break
			if matched_m:
				out.append({
					"quest_id": mid,
					"zone_id": clean_z,
					"title": str(md.get("title", mid)).to_upper(),
					"detail": MissionManager.get_paleo_bike_stage_objective() if mid == "mission_paleo_bike" else str(md.get("hint", md.get("description", ""))),
				})

	# 3. Triggered SideStoryManager arcs (step 1..3 ONLY after player triggers the arc)
	if SideStoryManager != null:
		var fs_step := SideStoryManager.get_step("fractured_sky")
		if fs_step >= 1 and fs_step < 4 and (clean_z == "worldhearth_observatory" or canon_z == "geyserwind_hall"):
			var info := SideStoryManager.get_step_info("fractured_sky", fs_step)
			out.append({
				"quest_id": "fractured_sky",
				"zone_id": clean_z,
				"title": "THE FRACTURED SKY (%d/4)" % fs_step,
				"detail": str(info.get("objective", "Investigate the skylight breach at Caldera Observatory.")),
			})
		var ea_step := SideStoryManager.get_step("echoes_of_the_accord")
		if ea_step >= 1 and ea_step < 4 and clean_z == "obsidian_ossuary":
			var info_ea := SideStoryManager.get_step_info("echoes_of_the_accord", ea_step)
			out.append({
				"quest_id": "echoes_of_the_accord",
				"zone_id": clean_z,
				"title": "ECHOES OF THE ACCORD (%d/4)" % ea_step,
				"detail": str(info_ea.get("objective", "Investigate the Chrono-Rift Archway at the Bone Cathedral.")),
			})
		var sp_step := SideStoryManager.get_step("sun_plume_covenant")
		if sp_step >= 1 and sp_step < 4 and clean_z == "cycad_spire":
			var info_sp := SideStoryManager.get_step_info("sun_plume_covenant", sp_step)
			out.append({
				"quest_id": "sun_plume_covenant",
				"zone_id": clean_z,
				"title": "THE SUN-PLUME COVENANT (%d/4)" % sp_step,
				"detail": str(info_sp.get("objective", "Speak with Sun-Chronicler Itzel & attune Cycadia's Sun-Dial Obelisk.")),
			})

	# 4. Triggered main-story beat if it targets this zone
	var active_story := get_active_story_marker()
	if not active_story.is_empty():
		var sz := str(active_story.get("zone_id", "")).strip_edges().to_lower()
		if sz == clean_z or _canonical_visit_zone_id(sz) == canon_z:
			var dup := false
			for existing in out:
				if str(existing.get("title", "")) == str(active_story.get("title", "")):
					dup = true
					break
			if not dup:
				out.append(active_story)

	# Keep the chosen job at the top of the map's two-line card.
	var pin := str(get_flag(TRACKED_QUEST, ""))
	if not pin.is_empty():
		for i in out.size():
			if out[i].get("quest_id", "") == pin:
				var chosen: Dictionary = out.pop_at(i)
				out.push_front(chosen)
				break
	return out


func _project_kpg_route_marker() -> Dictionary:
	var next_zone := "sparkcrag"
	var directions := "Travel to Galvona. Take the east road into Caldera Flats."
	match current_zone_id:
		"sparkcrag", "sparkcrag_city", "caldera_flats":
			next_zone = "amberlink_hub"
			directions = "Go north from Caldera Flats to Central Station. Take the north exit to Canopy Basin."
		"amberlink_hub", "fernwood_canopy":
			next_zone = "fernwood_canopy"
			directions = "Take the west exit of Canopy Basin into Stormcrest Highlands."
		"storm_glass_lattice":
			next_zone = "storm_glass_lattice"
			directions = "Head south from the blue mosaic, past %s. Stop Dr. March and Specimen Zero." % get_rival_name()
	return {"zone_id": next_zone, "title": "STOP PROJECT K-PG", "detail": directions}


func get_active_story_marker() -> Dictionary:
	## Strictly returns a story marker ONLY AFTER the player has talked to the quest-giver
	## NPC or triggered the story event that assigns that objective. Returns {} otherwise.
	# After the coronation, unfinished facility puzzles remain in the journal.
	# They can still be pinned, but should not displace the current expedition.
	if is_prime_sovereign:
		if OperationSynapseManager.has_hive_mind_master_emblem():
			return {}
		var survey := field_objective({"quest_id": "operation_synapse"})
		return {
			"zone_id": survey.zone_id,
			"title": "OPERATION SYNAPSE" if OperationSynapseManager.get_current_act() >= 1 else "A CALL FROM THE LAB",
			"detail": survey.detail if OperationSynapseManager.get_current_act() >= 1 else "Professor von Valencius needs you back at the lab in Basalt Haven.",
		}

	# The first meeting happens outside town. Only the second visit needs the lab.
	var asked := bool(get_flag(StoryFlags.ACT1_PROF_ROUTE1_HELP_REQUESTED, false))
	if not bool(get_flag(StoryFlags.HAS_STARTER, false)):
		if asked:
			return {"zone_id":"basalt_haven", "title":"CHOOSE YOUR PARTNER", "detail":"Return to the lab in Basalt Haven. Choose a starter, then go back to Route 1."}
		if bool(get_flag("mom_intro_seen", false)) or bool(get_flag(StoryFlags.ACT1_MOM_GEAR_GIVEN, false)):
			return {"zone_id":"basalt_haven", "title":"FIND THE PROFESSOR", "detail":"Leave Basalt Haven by the north road. Find the Professor at the entrance to Route 1."}
		return {}
	if asked and not get_flag(StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE, false) and get_cleared_trials_count() == 0:
		return {"zone_id":"route_1_triassic_basin", "title":"RESCUE THE PROFESSOR", "detail":"Return to the south end of Route 1 with your starter. Help the Professor escape Velorix."}

	# 2. After picking starter & lab briefing -> Warden Monty's Trial (only once lab intro finished!)
	if not is_trial_cleared("trial_01_taro"):
		var lab_briefed := (
			bool(get_flag("act1_lab_sera_tremor_seen", false))
			or bool(get_flag("intro_complete", false))
			or bool(get_flag("prof_valencia_intro_done", false))
		)
		if lab_briefed:
			return {
				"zone_id": "ochrebasin",
				"title": "WARDEN MONTY'S TRIAL",
				"detail": "Challenge Warden Monty at Ochre Town's Basalt Stadium to raise your Level Cap.",
			}
		return {}

	# March's reveal opens the final route even if an optional relay was missed.
	if get_cleared_trials_count() >= 8:
		if bool(get_flag(StoryFlags.PROJECT_KPG_STOPPED, false)):
			return {"zone_id": "geyserwind_hall", "title": "EPOCH LEAGUE", "detail": "Return to the Steamworks. Enter the Citadel and challenge the four Council members in any order."}
		if bool(get_flag(StoryFlags.ACT2_VESPERA_REVEAL_SEEN, false)) or bool(get_flag(StoryFlags.ACT3_SPIRE_BREACHED, false)):
			return _project_kpg_route_marker()

	# 3. Any explicitly triggered QuestManager main-story quest takes priority
	if QuestManager != null and QuestManager.has_method("get_active_quests"):
		for q_raw in QuestManager.get_active_quests():
			if not (q_raw is Dictionary):
				continue
			var qd: Dictionary = q_raw as Dictionary
			var qid := str(qd.get("quest_id", "")).strip_edges().to_lower()
			if qid == "operation_synapse" and OperationSynapseManager.get_current_act() < 1:
				continue
			if qd.get("category", "") != "MAIN_STORY" and qid != "operation_synapse":
				continue
			var objective := field_objective(qd)
			var mapped: Array = objective.zones
			if not mapped.is_empty():
				return {
					"zone_id": str(mapped[0]),
					"title": str(qd.get("title", qid)).to_upper(),
					"detail": objective.detail,
				}

	# 4. Triggered Act 1-3 Society / March story beats (ONLY once the prerequisite NPC/event has fired!)
	if not bool(get_flag(StoryFlags.ACT1_KORR_RELAY_CLEARED, false)):
		if syndicate_story_step >= 1:
			return {
				"zone_id": "sparkcrag",
				"title": "FOREMAN ANGUS'S RELAY RAID",
				"detail": "East of Galvona, look for Angus at the northeast relay in Caldera Flats.",
			}
		return {}

	if not bool(get_flag(StoryFlags.ACT1_IGNITION_FOSSIL_RESOLVED, false)):
		if bool(get_flag(StoryFlags.ACT1_KORR_RELAY_CLEARED, false)):
			return {
				"zone_id": "sparkcrag",
				"title": "IGNITION FOSSIL SURGE",
				"detail": "Follow the relay line northeast of Angus in Caldera Flats. Calm or capture the Ignition Fossil.",
			}
		return {}

	if not bool(get_flag(StoryFlags.ACT2_HUB_LOCKDOWN_CLEARED, false)):
		if syndicate_story_step >= 2 or bool(get_flag(StoryFlags.ACT1_IGNITION_FOSSIL_RESOLVED, false)):
			return {
				"zone_id": "amberlink_hub",
				"title": "CANOPY LOCKDOWN",
				"detail": "Head north from Central Station. Confront Dr. Webb in Canopy Basin.",
			}
		return {}

	if not bool(get_flag(StoryFlags.ACT2_CONDUIT_FOSSIL_FREED, false)):
		if bool(get_flag(StoryFlags.ACT2_HUB_LOCKDOWN_CLEARED, false)):
			return {
				"zone_id": "amberlink_hub",
				"title": "FREE THE CONDUIT FOSSIL",
				"detail": "Enter Canopy Basin north of Central Station. Head east past Dr. Webb to free the Conduit Fossil.",
			}
		return {}

	if not bool(get_flag(StoryFlags.ACT2_VESPERA_REVEAL_SEEN, false)):
		if bool(get_flag(StoryFlags.ACT2_CONDUIT_FOSSIL_FREED, false)):
			return {
				"zone_id": "frosthearth",
				"title": "DR. MARCH'S REVEAL",
				"detail": "Intercept Dr. March along Whitecap Village's Glacial Ridge.",
			}
		return {}

	if not bool(get_flag(StoryFlags.PROJECT_KPG_STOPPED, false)):
		if bool(get_flag(StoryFlags.ACT3_SPIRE_BREACHED, false)):
			return _project_kpg_route_marker()
		if bool(get_flag(StoryFlags.ACT2_VESPERA_REVEAL_SEEN, false)) and get_cleared_trials_count() < 8:
			return {
				"zone_id": "drakeperch",
				"title": "EIGHT WARDEN TRIALS (%d/8)" % get_cleared_trials_count(),
				"detail": "Earn all 8 Apex Emblems through Pteros Peak to unlock the Caldera Summit.",
			}
		return {}

	if not bool(get_flag(StoryFlags.EPOCH_COUNCIL_CLEARED, false)):
		if get_cleared_trials_count() >= 8 or bool(get_flag(StoryFlags.PROJECT_KPG_STOPPED, false)):
			return {
				"zone_id": "geyserwind_hall",
				"title": "APEX LEAGUE CHAMBER",
				"detail": "Ascend from Camp Cretacea to challenge the Apex League at the Steamworks.",
			}
	return {}


func get_current_level_cap() -> int:
	if (
		is_prime_sovereign
		or bool(get_flag("champion_cleared", false))
		or bool(get_flag("epoch_council_cleared", false))
		or bool(get_flag(StoryFlags.CHAMPION_VEX_DEFEATED, false))
		or bool(get_flag(StoryFlags.ACT3_APEX_CUP_CHAMPION, false))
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


func complete_apex_trial(trial_id: String, auto_save: bool = true, prize_already_paid: bool = false) -> Dictionary:
	var key := _resolve_canonical_trial_id(trial_id)
	if key.is_empty():
		return { "ok": false, "reason": "invalid_trial" }

	var meta: Dictionary = get_trial_data(key)
	if meta.is_empty():
		meta = {
			"trial_id": key,
			"warden_name": "Warden",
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
		if reward_currency > 0 and not prize_already_paid:
			wallet += reward_currency
			wallet_changed.emit(wallet)
		if not reward_item_id.is_empty():
			if reward_item_id.begins_with("tm_"):
				grant_tm(reward_item_id, "warden", key, false)
			else:
				bag[reward_item_id] = int(bag.get(reward_item_id, 0)) + 1

	var new_cap := get_current_level_cap()
	# Progression Milestone (Basalt Emblem — Trial I): automatically unlocks Ptero Taxi & awards KEY_PTERO_WHISTLE!
	if key == "trial_01_taro" or cleared_apex_trials.size() >= 1:
		ptero_taxi_unlocked = true
	if FastTravelManager != null:
		FastTravelManager.check_trial_milestone_unlock(cleared_apex_trials.size(), false)
	# Emit both canonical cleared_<trial_id> (for ProgressionGate) and StoryFlags Act 1-3 Trial flags
	set_flag("cleared_" + key, true, false)
	set_flag("trial_" + key + "_cleared", true, false)
	var trial_story_flag_map: Dictionary = {
		"trial_01_taro": StoryFlags.APEX_TRIAL_1_CLEARED,
		"trial_02_mirei": StoryFlags.APEX_TRIAL_2_CLEARED,
		"trial_03_garrick": StoryFlags.APEX_TRIAL_3_CLEARED,
		"trial_04_soren": StoryFlags.APEX_TRIAL_4_CLEARED,
		"trial_05_yara": StoryFlags.APEX_TRIAL_5_CLEARED,
		"trial_06_cael": StoryFlags.APEX_TRIAL_6_CLEARED,
		"trial_07_orin": StoryFlags.APEX_TRIAL_7_CLEARED,
		"trial_08_draka": StoryFlags.APEX_TRIAL_8_CLEARED,
	}
	if trial_story_flag_map.has(key):
		set_flag(str(trial_story_flag_map[key]), true, false)
	# Sync Metroidvania traversal key-item flags across Trials 2, 4 & 6 as well as field-gear trials!
	if key == "trial_01_taro" or key == "trial_02_mirei":
		set_flag(StoryFlags.HAS_AMBER_CUTTER, true, false)
	elif key == "trial_03_garrick" or key == "trial_04_soren":
		set_flag(StoryFlags.HAS_TIDE_RAFT, true, false)
	elif key == "trial_05_yara" or key == "trial_06_cael":
		set_flag(StoryFlags.HAS_CLIFF_CLAW, true, false)
	if key == "trial_01_taro" and WorldProgression != null:
		WorldProgression.complete_story_beat("beat_04_apex_trial_1")
	# Advance Act 1 -> Act 2 -> Act 3 milestone flags cleanly as trials clear
	if cleared_apex_trials.size() >= 3:
		set_flag(StoryFlags.ACT1_TRIASSIC_COMPLETE, true, false)
		main_story_act = maxi(main_story_act, 2)
	if cleared_apex_trials.size() >= 6:
		set_flag("act2_jurassic_complete", true, false)
		main_story_act = maxi(main_story_act, 3)
	# Register linked town's Ptero Taxi pad on Kindle Map when clearing its Warden Trial
	for w_node in WORLD_MAP_NODES:
		if str(w_node.get("linked_trial_id", "")).strip_edges().to_lower() == key:
			var pad_zone := str(w_node.get("zone_id", ""))
			if not pad_zone.is_empty():
				mark_zone_visited(pad_zone, false, false)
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
		"warden_name": str(meta.get("warden_name", "Warden")),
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


# --- Core Cast & Starter Intro Sequence (Prof. von Valencius, Rival Rory, Warden Monty) ---

func _normalize_starter_line(species_id: String) -> String:
	match species_id.strip_edges().to_lower():
		"kindlony", "pyrodon", "ignisaur":
			return "kindlony"
		"finnyx", "tidalyx", "spinosurge":
			return "finnyx"
		"cycylo", "verdalo", "ankylith":
			return "cycylo"
		_:
			return ""


func resolve_player_starter_id() -> String:
	## Authoritatively resolves the player's chosen starter line ("kindlony", "finnyx", or "cycylo"),
	## honoring GameState.player_starter_id and safely inferring from active party if unset or directly swapped.
	var stored := _normalize_starter_line(player_starter_id)
	var party_lines: Array[String] = []
	for m in party:
		if m is Dictionary and not bool((m as Dictionary).get("is_egg", false)):
			var ln := _normalize_starter_line(str((m as Dictionary).get("species_id", "")))
			if not ln.is_empty() and not party_lines.has(ln):
				party_lines.append(ln)
	if not stored.is_empty():
		# If party currently holds a starter line and does NOT include stored, honor the party's starter line
		# (guards against direct party swaps / custom saves where player_starter_id wasn't updated).
		if not party_lines.is_empty() and not party_lines.has(stored):
			return party_lines[0]
		return stored
	if not party_lines.is_empty():
		return party_lines[0]
	return "kindlony"


func get_rival_counter_starter(player_species_id: String) -> String:
	## Classic Pokémon type-advantage rival counter:
	##   Kindlony (Fire)  -> Finnyx (Water)
	##   Finnyx   (Water) -> Cycylo (Grass)
	##   Cycylo   (Grass) -> Kindlony (Fire)
	match _normalize_starter_line(player_species_id):
		"kindlony":
			return "finnyx"
		"finnyx":
			return "cycylo"
		"cycylo":
			return "kindlony"
		_:
			return "finnyx"


func resolve_rival_counter_starter() -> String:
	return get_rival_counter_starter(resolve_player_starter_id())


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
	# Always dynamically resolve Rory's type-advantaged counter starter against the player's starter!
	var rival_base := resolve_rival_counter_starter()
	rival_starter_id = rival_base
	set_flag("rival_vex_starter", rival_base, false)
	var evolved_map := { "kindlony": "pyrodon", "finnyx": "tidalyx", "cycylo": "verdalo" }
	var ace_species := rival_base if encounter_stage <= 1 else str(evolved_map.get(rival_base, rival_base))
	var roster: Array[Dictionary] = []

	var diff_offset: int = DifficultyManager.get_warden_level_offset()
	match clampi(encounter_stage, 1, 3):
		1:
			# The player cannot catch a partner yet. Save the elemental
			# counter for Route 1, where switching is a real option.
			var m1 := create_starter_instance(ace_species, 5)
			match ace_species:
				"kindlony": m1["moves"] = ["scratch", "growl"]
				"finnyx": m1["moves"] = ["tackle", "tail_whip"]
				"cycylo": m1["moves"] = ["pound", "leer"]
			roster.append(m1)
		2:
			var support_sp := "cycylo" if rival_base != "cycylo" else "kindlony"
			var lv1 := clampi(15 + diff_offset, 5, MAX_LEVEL)
			var lv2 := clampi(17 + diff_offset, 5, MAX_LEVEL)
			var m1 := create_creature(support_sp, lv1)
			m1["moves"] = get_default_moves_for_level(support_sp, lv1)
			var m2 := create_creature(ace_species, lv2)
			m2["moves"] = get_default_moves_for_level(ace_species, lv2)
			m2["held_item"] = "sitrus_berry"
			if DifficultyManager.is_hard_mode():
				DifficultyManager.apply_hard_mode_ev_spread(m1, "balanced")
				DifficultyManager.apply_hard_mode_ev_spread(m2, "physical")
			roster.append(m1)
			roster.append(m2)
		_:
			var lv_sup := clampi(36 + diff_offset, 10, MAX_LEVEL)
			var lv_ace := clampi(38 + diff_offset, 10, MAX_LEVEL)
			var m1 := create_creature("pyrodon", lv_sup)
			m1["moves"] = get_default_moves_for_level("pyrodon", lv_sup)
			m1["held_item"] = "heat_rock"
			var m2 := create_creature("tidalyx", lv_sup)
			m2["moves"] = get_default_moves_for_level("tidalyx", lv_sup)
			m2["held_item"] = "leftovers"
			var m3 := create_creature(ace_species, lv_ace)
			m3["moves"] = get_default_moves_for_level(ace_species, lv_ace)
			m3["held_item"] = "weakness_policy"
			if DifficultyManager.is_hard_mode():
				DifficultyManager.apply_hard_mode_ev_spread(m1, "balanced")
				DifficultyManager.apply_hard_mode_ev_spread(m2, "balanced")
				DifficultyManager.apply_hard_mode_ev_spread(m3, "physical")
			roster.append(m1)
			roster.append(m2)
			roster.append(m3)

	return roster


# ==============================================================================
# V. von Valencius's Research Board & Field Bounties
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
		desc_lbl.text = "PLACED IN YOUR BAG. SAID TO GREATLY INCREASE THE CHANCE OF FINDING RARE SHINY CREATURES!"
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
