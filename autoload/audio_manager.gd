extends Node

## BW2-Style Dynamic Audio, BGM Crossfade & External Audio Auto-Loader Autoload
## (res://autoload/audio_manager.gd)
##
## Priority Override Layer: Custom File on Disk -> Exported Path Registry -> Procedural Synth Fallback
## Auto-discovers .ogg / .wav / .mp3 assets from:
##  - res://assets/audio/bgm/      (zone themes, battle themes, bgm_warden_final, bgm_champion_vex)
##  - res://assets/audio/sfx/      (classic UI, overworld, battle & capture cues)
##  - res://assets/audio/jingles/  (short fanfares that duck/pause BGM)
##  - res://assets/audio/cries/    (species cries named <species_id>.wav/.ogg/.mp3)

signal bgm_changed(track_id: String)
signal bgm_faded_out
signal battle_intensity_changed(mode: String)
signal low_hp_alert_changed(active: bool)
signal jingle_started(jingle_id: String)
signal jingle_finished(jingle_id: String)
signal audio_catalog_scanned(counts: Dictionary)
signal cry_played(cry_mode: String, species_ids: Array[String])
signal scenario_changed(scenario_key: String, bgm_track_id: String)
signal triple_boss_overdrive_audio_changed(boss_id: String, mode: String)

const OfficialAudioLoaderScript := preload("res://scripts/audio/official_audio_loader.gd")
const AUDIO_ROOT: String = "res://assets/audio"
const BGM_DIR: String = "res://assets/audio/bgm"
const SFX_DIR: String = "res://assets/audio/sfx"
const CATCH_SFX_DIR: String = "res://assets/audio/sfx/catch"
const JINGLES_DIR: String = "res://assets/audio/jingles"
const CRIES_DIR: String = "res://assets/audio/cries"
const POKEMON_CRIES_DIR: String = "res://assets/audio/cries/pokemon"
const FUSION_CRIES_DIR: String = "res://assets/audio/cries/fusions"
const POKEMON_CRIES_MANIFEST: String = "res://assets/audio/cries/pokemon/_cry_manifest.json"
const EXCAVATION_AUDIO_DIR: String = "res://assets/audio/excavation"
const CAMP_AUDIO_DIR: String = "res://assets/audio/camp"
const LEGENDARIES_AUDIO_DIR: String = "res://assets/audio/legendaries"
const TITLE_AUDIO_DIR: String = "res://assets/audio/title"
const SUPERBOSS_ROOT_DIR: String = "res://assets/audio/superboss"
const SUPERBOSS_BGM_DIR: String = "res://assets/audio/superboss/bgm"
const TRIPLE_BOSS_DEFAULT_BGM_PATH: String = "res://assets/audio/superboss/bgm_superboss_triple_default.ogg"
const TRIPLE_BOSS_OVERDRIVE_PITCH: float = 1.06
const TRIPLE_BOSS_OVERDRIVE_CROSSFADE_SEC: float = 0.35

const TRIPLE_BOSS_BGM_REGISTRY: Dictionary = {
	"zekyushiram": {
		"file": "bgm_boss_zekyushiram.ogg",
		"overdrive_file": "bgm_boss_zekyushiram_overdrive.ogg",
		"fallback_track": "bgm_battle_legendary_ice",
	},
	"zapmolcuno": {
		"file": "bgm_boss_zapmolcuno.ogg",
		"overdrive_file": "bgm_boss_zapmolcuno_overdrive.ogg",
		"fallback_track": "bgm_battle_legendary_sky",
	},
	"paldiatina": {
		"file": "bgm_boss_paldiatina.ogg",
		"overdrive_file": "bgm_boss_paldiatina_overdrive.ogg",
		"fallback_track": "bgm_battle_legendary_temporal",
	},
	"kyodonquaza": {
		"file": "bgm_boss_kyodonquaza.ogg",
		"overdrive_file": "bgm_boss_kyodonquaza_overdrive.ogg",
		"fallback_track": "bgm_battle_legendary_primal",
	},
	"enraicune": {
		"file": "bgm_boss_enraicune.ogg",
		"overdrive_file": "bgm_boss_enraicune_overdrive.ogg",
		"fallback_track": "bgm_battle_legendary_primal",
	},
	"regiregi": {
		"file": "bgm_boss_regiregi.ogg",
		"overdrive_file": "bgm_boss_regiregi_overdrive.ogg",
		"fallback_track": "bgm_battle_legendary_temporal",
	},
	"mewdeosect": {
		"file": "bgm_boss_mewdeosect.ogg",
		"overdrive_file": "bgm_boss_mewdeosect_overdrive.ogg",
		"fallback_track": "bgm_battle_legendary_psychic",
	},
	"mewlebichi": {
		"file": "bgm_boss_mewlebichi.ogg",
		"overdrive_file": "bgm_boss_mewlebichi_overdrive.ogg",
		"fallback_track": "bgm_battle_legendary_psychic",
	},
	"kindle_tri_starter": {
		"file": "bgm_boss_kindle_tri_starter.ogg",
		"overdrive_file": "bgm_boss_kindle_tri_starter_overdrive.ogg",
		"fallback_track": "battle_legendary",
	},
	"fossil_triple_apex": {
		"file": "bgm_boss_fossil_triple_apex.ogg",
		"overdrive_file": "bgm_boss_fossil_triple_apex_overdrive.ogg",
		"fallback_track": "battle_legendary",
	},
}
const SUPPORTED_EXTENSIONS: Array[String] = ["ogg", "wav", "mp3"]

const TITLE_AUDIO_IDS: PackedStringArray = [
	"opening_intro",
	"title_theme",
	"title_confirm",
	"menu_move",
	"menu_confirm",
]

const LEGENDARY_AUDIO_IDS: PackedStringArray = [
	"amb_magma_cavern",
	"amb_summit_wind",
	"amb_ice_chasm",
	"amb_ancient_ruin",
	"amb_abyssal_cave",
	"bgm_shrine_volcanic",
	"bgm_shrine_sky_pillar",
	"bgm_shrine_glacial",
	"bgm_shrine_ancient_ruin",
	"bgm_shrine_abyssal",
	"bgm_battle_legendary_primal",
	"bgm_battle_legendary_sky",
	"bgm_battle_legendary_ice",
	"bgm_battle_legendary_temporal",
	"bgm_battle_legendary_abyssal",
	"bgm_battle_legendary_psychic",
	"sfx_shrine_awaken",
	"sfx_relic_pedestal",
]

const CATCH_SFX_IDS: PackedStringArray = [
	"ball_throw",
	"ball_crit_air",
	"ball_absorb",
	"ball_bounce",
	"ball_shake",
	"ball_click",
	"catch_fanfare",
	"ball_break",
]

const EXCAVATION_CUE_KEYS: PackedStringArray = [
	"bgm_underground",
	"sfx_sonar_ping",
	"sfx_chisel_hit",
	"sfx_pickaxe",
	"sfx_sledge_hit",
	"sfx_hammer",
	"sfx_iron_clang",
	"sfx_tool_switch",
	"sfx_fossil_unearthed",
	"sfx_wall_crack_warn",
	"sfx_wall_collapse",
	"sfx_cave_in",
]

const CAMP_CUE_KEYS: PackedStringArray = [
	"bgm_campfire",
	"bgm_camp",
	"bgm_cooking",
	"amb_fire_crackle",
	"amb_campfire_crackle",
	"sfx_pet_happy",
	"sfx_pet_chime",
	"sfx_toy_toss",
	"sfx_partner_cry",
	"sfx_stew_stir",
	"sfx_curry_stir",
	"sfx_curry_flame",
	"sfx_stew_fanfare",
	"sfx_radar_alert",
	"sfx_pokenav_radar",
]

const THEMED_CUE_ALIASES: Dictionary = {
	"sfx_pickaxe": "sfx_chisel_hit",
	"sfx_chisel_hit": "sfx_pickaxe",
	"sfx_hammer": "sfx_sledge_hit",
	"sfx_sledge_hit": "sfx_hammer",
	"sfx_cave_in": "sfx_wall_collapse",
	"sfx_wall_collapse": "sfx_cave_in",
	"bgm_camp": "bgm_campfire",
	"bgm_campfire": "bgm_camp",
	"amb_campfire_crackle": "amb_fire_crackle",
	"amb_fire_crackle": "amb_campfire_crackle",
	"sfx_pet_chime": "sfx_pet_happy",
	"sfx_pet_happy": "sfx_pet_chime",
	"sfx_curry_stir": "sfx_stew_stir",
	"sfx_stew_stir": "sfx_curry_stir",
	"sfx_pokenav_radar": "sfx_radar_alert",
	"sfx_radar_alert": "sfx_pokenav_radar",
}

const FANFARE_DUCK_CUES: PackedStringArray = [
	"sfx_fossil_unearthed",
	"dig_fossil_found",
	"sfx_stew_fanfare",
	"sfx_wall_collapse",
	"dig_wall_collapse",
	"sfx_cave_in",
]

const FANFARE_DUCK_DELTA_DB: float = -10.0
const FANFARE_DUCK_HOLD_SEC: float = 1.50
const FANFARE_DUCK_RESTORE_SEC: float = 0.45

const AUDIO_CUES_MANIFEST_PATH: String = "res://data/audio_cues.json"
const UI_HOVER_DEBOUNCE_SEC: float = 0.06
const UI_DEBOUNCED_CUES: PackedStringArray = [
	"ui_cursor",
	"ui_hover",
	"ui_select",
	"dialogue_blip",
	"sfx_radar_alert",
	"sfx_pokenav_radar",
]

const SFX_POOL_SIZE: int = 10
const FUSION_HEAD_PITCH: float = 1.06
const FUSION_BODY_PITCH: float = 0.90
const FUSION_BODY_DELAY_SEC: float = 0.06
const FUSION_BODY_BLEND_DB: float = -4.0
const TRIPLE_CHORUS_DELAYS: Array[float] = [0.0, 0.05, 0.10]
const TRIPLE_CHORUS_PITCHES: Array[float] = [1.06, 0.98, 0.88]
const TRIPLE_APEX_DB_BOOST: float = 1.5
const DEFAULT_BGM_FADE_SEC: float = 0.30
const MUTE_DB: float = -40.0
const NORMAL_BGM_DB: float = -3.0
const DUCKED_BGM_DB: float = -9.0 # Exact -6.0 dB duck below NORMAL_BGM_DB during jingles & cries
const INTENSITY_LAYER_DB: float = -5.5
const SFX_BASE_DB: float = -1.5
const SFX_ROUTE_FANFARE: String = "route_fanfare"
const CRY_BASE_DB: float = -2.0
const CRY_PITCH_NORMAL: float = 1.0
const CRY_PITCH_FAINT: float = 0.85
const CRY_PITCH_CHEERFUL: float = 1.08
const JINGLE_BASE_DB: float = -1.0
const FINAL_CREATURE_PITCH_BOOST: float = 1.03
const FINAL_CREATURE_PITCH_FALLBACK: float = 1.06
const LOW_HP_PULSE_INTERVAL_SEC: float = 1.15

const PAUSE_BGM_JINGLES: Array[String] = [
	"heal_jingle",
	"heal_party",
	"badge_get",
	"catch_success",
	"catch_fanfare",
	"victory_wild",
	"victory_trainer",
	"victory_boss",
]

const SCENARIO_TO_BGM: Dictionary = {
	# Front-End & Intro
	"OPENING_CINEMATIC": "opening_intro",
	"TITLE_SCREEN": "title_theme",
	"PROFESSOR_INTRO": "bgm_professor_intro",
	# Overworld & Interiors
	"PLAYER_HOUSE": "basalt_haven",
	"HOMETOWN": "basalt_haven",
	"LAB": "valencius_lab",
	"MED_BAY": "bgm_med_bay",
	"TECH_MART": "bgm_tech_mart",
	"ROUTE_EARLY": "route_1",
	"CITY_HUB": "sparkcrag_city",
	"VOLCANIC_DANGER": "caldera_flats",
	"JURASSIC_CANOPY": "fernwood_canopy",
	"STORM_GLASS": "storm_glass_lattice",
	"AMBER_PRESERVE": "amber_preserve",
	"HIDDEN_GROTTO": "hidden_grotto",
	"ARCADE": "bgm_amber_arcade",
	"CITADEL": "epoch_citadel",
	"FUSION_REGION": "bgm_fusion_region",
	"BICYCLE": "bgm_bicycle",
	# Encounters & Battles
	"TRAINER_SIGHT": "bgm_trainer_eyes_meet",
	"BATTLE_WILD": "battle_wild",
	"BATTLE_TRAINER": "battle_trainer",
	"BATTLE_RIVAL": "battle_rival",
	"BATTLE_TRIAL_BOSS": "battle_apex_warden",
	"BATTLE_TRIAL_FINAL_MON": "bgm_warden_final",
	"BATTLE_SYNDICATE": "battle_syndicate",
	"BATTLE_SYNDICATE_GRUNT": "battle_syndicate_grunt",
	"BATTLE_LEGENDARY": "battle_legendary",
	"BATTLE_CHAMPION": "bgm_champion_vex",
}

const CLASSIC_SFX_IDS: Array[String] = [
	# UI & Overworld
	"menu_open", "menu_close",
	"ui_confirm", "ui_cancel", "ui_cursor", "ui_select", "dialogue_blip",
	"wall_bump", "door_slide", "ledge_hop", "grass_rustle", "shaking_grass_rustle", "exclamation_alert", "pc_boot", "bike_bell",
	"shiny_chime", "shiny_twinkle",
	# Battle & Capture
	"hit_normal", "hit_super_effective", "hit_not_very_effective", "hit_crit",
	"faint_drop", "stat_up", "stat_down",
	"orb_throw", "orb_bounce", "orb_shake", "orb_click", "low_hp_beep",
	# Paleo-Tech, PB Ranked & Conduit cues
	"hit", "parry", "guard_block", "dodge_dash", "beam_clash", "primal_awaken",
	"sonic_ring", "heal", "orb_pop", "glitch",
	"conduit_recall", "conduit_arrive", "blackout_alarm",
	"intensity_stinger", "low_hp_pulse",
]

const CLASSIC_JINGLE_IDS: Array[String] = [
	"heal_jingle",
	"heal_party",
	"level_up",
	"item_get",
	"badge_get",
	"catch_success",
	"evolution_complete",
	"victory_wild",
	"victory_trainer",
	"victory_boss",
]

@export_group("BGM Track Registry (Optional explicit overrides)")
@export var bgm_track_paths: Dictionary = {
	"title": "res://assets/audio/title/title_theme.ogg",
	"title_theme": "res://assets/audio/title/title_theme.ogg",
	"opening_intro": "res://assets/audio/title/opening_intro.ogg",
	"bgm_opening_cinematic": "res://assets/audio/title/opening_intro.ogg",
	"bgm_professor_intro": "res://assets/audio/bgm/bgm_professor_intro.ogg",
	"basalt_haven": "res://assets/audio/bgm/basalt_haven.ogg",
	"route_1": "res://assets/audio/bgm/route_1.ogg",
	"valencius_lab": "res://assets/audio/bgm/valencius_lab.ogg",
	"bgm_med_bay": "res://assets/audio/bgm/bgm_med_bay.ogg",
	"bgm_tech_mart": "res://assets/audio/bgm/bgm_tech_mart.ogg",
	"sparkcrag_city": "res://assets/audio/bgm/sparkcrag_city.ogg",
	"caldera_flats": "res://assets/audio/bgm/caldera_flats.ogg",
	"fernwood_canopy": "res://assets/audio/bgm/fernwood_canopy.ogg",
	"storm_glass_lattice": "res://assets/audio/bgm/storm_glass_lattice.mp3",
	"amber_preserve": "res://assets/audio/bgm/amber_preserve.ogg",
	"bgm_evolution": "res://assets/audio/bgm/bgm_evolution.ogg",
	"hidden_grotto": "res://assets/audio/bgm/hidden_grotto.ogg",
	"epoch_citadel": "res://assets/audio/bgm/epoch_citadel.ogg",
	"bgm_amber_arcade": "res://assets/audio/bgm/bgm_amber_arcade.ogg",
	"bgm_fusion_region": "res://assets/audio/bgm/bgm_fusion_region.ogg",
	"bgm_bicycle": "res://assets/audio/bgm/bgm_bicycle.ogg",
	"bgm_trainer_eyes_meet": "res://assets/audio/bgm/bgm_trainer_eyes_meet.ogg",
	"battle_wild": "res://assets/audio/bgm/battle_wild.ogg",
	"battle_trainer": "res://assets/audio/bgm/battle_trainer.ogg",
	"battle_rival": "res://assets/audio/bgm/battle_rival.ogg",
	"battle_apex_warden": "res://assets/audio/bgm/battle_apex_warden.ogg",
	"battle_syndicate": "res://assets/audio/bgm/battle_syndicate.ogg",
	"battle_syndicate_grunt": "res://assets/audio/bgm/battle_syndicate_grunt.ogg",
	"battle_legendary": "res://assets/audio/bgm/battle_legendary.ogg",
	"battle_champion": "res://assets/audio/bgm/battle_champion.ogg",
	"bgm_champion_vex": "res://assets/audio/bgm/bgm_champion_vex.ogg",
	"bgm_warden_final": "res://assets/audio/bgm/bgm_warden_final.ogg",
	"battle_final_creature": "res://assets/audio/bgm/battle_final_creature.ogg",
	"bgm_low_hp": "res://assets/audio/bgm/bgm_low_hp.ogg",
}

@export_group("Final-Creature Intensity Stems (Optional synchronized layers)")
@export var bgm_intensity_paths: Dictionary = {
	"battle_apex_warden": "res://assets/audio/bgm/battle_apex_warden_final_layer.ogg",
	"battle_syndicate": "res://assets/audio/bgm/battle_syndicate_final_layer.ogg",
	"battle_champion": "res://assets/audio/bgm/battle_champion_final_layer.ogg",
	"bgm_champion_vex": "res://assets/audio/bgm/bgm_champion_vex_final_layer.ogg",
}

@export_group("SFX Registry (Optional explicit overrides)")
@export var sfx_paths: Dictionary = {
	# Classic UI & Overworld
	"title_confirm": "res://assets/audio/title/title_confirm.ogg",
	"menu_move": "res://assets/audio/title/menu_move.ogg",
	"menu_confirm": "res://assets/audio/title/menu_confirm.ogg",
	"ui_confirm": "res://assets/audio/sfx/ui_confirm.wav",
	"ui_cancel": "res://assets/audio/sfx/ui_cancel.wav",
	"ui_cursor": "res://assets/audio/sfx/ui_cursor.wav",
	"ui_select": "res://assets/audio/sfx/ui_select.wav",
	"wall_bump": "res://assets/audio/sfx/wall_bump.wav",
	"door_slide": "res://assets/audio/sfx/door_slide.wav",
	"ledge_hop": "res://assets/audio/sfx/ledge_hop.wav",
	"exclamation_alert": "res://assets/audio/sfx/exclamation_alert.wav",
	"pc_boot": "res://assets/audio/sfx/pc_boot.wav",
	"bike_bell": "res://assets/audio/sfx/bike_bell.ogg",
	# Classic Battle & Capture
	"hit_normal": "res://assets/audio/sfx/hit_normal.wav",
	"hit_super_effective": "res://assets/audio/sfx/hit_super_effective.wav",
	"hit_not_very_effective": "res://assets/audio/sfx/hit_not_very_effective.wav",
	"faint_drop": "res://assets/audio/sfx/faint_drop.wav",
	"stat_up": "res://assets/audio/sfx/stat_up.wav",
	"stat_down": "res://assets/audio/sfx/stat_down.wav",
	"orb_throw": "res://assets/audio/sfx/catch/ball_throw.ogg",
	"orb_bounce": "res://assets/audio/sfx/catch/ball_bounce.ogg",
	"orb_shake": "res://assets/audio/sfx/catch/ball_shake.ogg",
	"orb_click": "res://assets/audio/sfx/catch/ball_click.ogg",
	"ball_throw": "res://assets/audio/sfx/catch/ball_throw.ogg",
	"ball_crit_air": "res://assets/audio/sfx/catch/ball_crit_air.ogg",
	"ball_absorb": "res://assets/audio/sfx/catch/ball_absorb.ogg",
	"ball_bounce": "res://assets/audio/sfx/catch/ball_bounce.ogg",
	"ball_shake": "res://assets/audio/sfx/catch/ball_shake.ogg",
	"ball_click": "res://assets/audio/sfx/catch/ball_click.ogg",
	"ball_break": "res://assets/audio/sfx/catch/ball_break.ogg",
	"low_hp_beep": "res://assets/audio/sfx/low_hp_beep.wav",
	# Paleo-Tech & Conduit Cues
	"hit": "res://assets/audio/sfx/hit.wav",
	"parry": "res://assets/audio/sfx/parry.wav",
	"sonic_ring": "res://assets/audio/sfx/sonic_ring.wav",
	"heal": "res://assets/audio/sfx/heal.wav",
	"orb_pop": "res://assets/audio/sfx/orb_pop.wav",
	"glitch": "res://assets/audio/sfx/glitch.wav",
	"conduit_recall": "res://assets/audio/sfx/conduit_recall.wav",
	"conduit_arrive": "res://assets/audio/sfx/conduit_arrive.wav",
	"blackout_alarm": "res://assets/audio/sfx/blackout_alarm.wav",
	"intensity_stinger": "res://assets/audio/sfx/intensity_stinger.wav",
	"low_hp_pulse": "res://assets/audio/sfx/low_hp_pulse.wav",
	"stadium_crowd_roar": "res://assets/audio/sfx/stadium_crowd_roar.wav",
	"route_fanfare": "res://assets/audio/sfx/route_fanfare.wav",
	# Exact Official Pokémon Post-Battle Summary & EXP Cues
	"pkmn_exp_gain": "res://assets/audio/sfx/pif_bw_exp.wav",
	"pkmn_exp_full": "res://assets/audio/sfx/pif_expfull.wav",
	"pkmn_item_level": "res://assets/audio/sfx/pif_itemlevel.wav",
	"pkmn_dialog_advance": "res://assets/audio/sfx/pif_gui_sel_decision.ogg",
	"pkmn_faint": "res://assets/audio/sfx/pif_pkmn_faint.ogg",
}

@export_group("Jingle Registry (Optional explicit overrides)")
@export var jingle_paths: Dictionary = {
	"heal_jingle": "res://assets/audio/jingles/heal_jingle.ogg",
	"heal_party": "res://assets/audio/jingles/heal_party.ogg",
	"level_up": "res://assets/audio/jingles/level_up.ogg",
	"item_get": "res://assets/audio/jingles/item_get.ogg",
	"badge_get": "res://assets/audio/jingles/badge_get.ogg",
	"catch_success": "res://assets/audio/sfx/catch/catch_fanfare.ogg",
	"catch_fanfare": "res://assets/audio/sfx/catch/catch_fanfare.ogg",
	"evolution_complete": "res://assets/audio/jingles/evolution_complete.ogg",
	"victory_wild": "res://assets/audio/jingles/victory_wild.ogg",
	"victory_trainer": "res://assets/audio/jingles/victory_trainer.ogg",
	"victory_boss": "res://assets/audio/jingles/victory_boss.ogg",
}

var current_track_id: String = ""
var current_scenario: String = ""
var _pre_bike_bgm_track_id: String = ""
var current_intensity_mode: String = "normal"
var low_hp_alert_active: bool = false
var _low_hp_bgm_active: bool = false
var is_jingle_playing: bool = false
var active_jingle_id: String = ""
var is_bgm_ducked: bool = false
var last_cry_info: Dictionary = {}
var last_route_fanfare_cue: String = ""
var _last_observed_scene_id: int = 0

# Auto-discovered external audio maps: id -> "res://assets/audio/<cat>/<file>.<ext>"
var discovered_bgm: Dictionary = {}
var discovered_sfx: Dictionary = {}
var discovered_jingles: Dictionary = {}
var discovered_cries: Dictionary = {}
var discovered_pokemon_cries: Dictionary = {}
var discovered_fusion_cries: Dictionary = {}
var discovered_excavation: Dictionary = {}
var discovered_camp: Dictionary = {}
var discovered_catch: Dictionary = {}
var discovered_legendaries: Dictionary = {}
var discovered_title: Dictionary = {}
var discovered_superboss_bgm: Dictionary = {}
var active_triple_boss_bgm_id: String = ""
var triple_boss_overdrive_active: bool = false
var last_triple_boss_bgm_info: Dictionary = {}
var _overdrive_filter_tween: Tween = null
var _overdrive_pitch_tween: Tween = null
var _bgm_overdrive_lpf_idx: int = -1
var _bgm_overdrive_lpf: AudioEffectLowPassFilter = null
var last_requested_bgm_path: String = ""
var last_resolved_bgm_was_file: bool = false
var last_dialogue_bleep_pitch: float = 1.0
var _last_dialogue_bleep_player: AudioStreamPlayer = null
var last_catch_sfx_cues: Array[String] = []
var audio_cues_manifest: Dictionary = {}
var resolved_cue_bindings: Dictionary = {}
var _cue_last_played_msec: Dictionary = {}
var _missing_cue_warned: Dictionary = {}
var _cry_dex_to_species: Dictionary = {}

var _bgm_deck_a: AudioStreamPlayer = null
var _bgm_deck_b: AudioStreamPlayer = null
var _bgm_intensity_layer: AudioStreamPlayer = null
var _jingle_player: AudioStreamPlayer = null
var _overlay_jingle_player: AudioStreamPlayer = null
var _overlay_duck_tween: Tween = null
var _exp_bar_player: AudioStreamPlayer = null
var _queued_post_catch_victory_id: String = ""
var _ambient_loop_player: AudioStreamPlayer = null
var _ambient_loop_tween: Tween = null
var current_ambient_id: String = ""
var _active_deck_is_a: bool = true

var _crossfade_tween: Tween = null
var _intensity_tween: Tween = null
var _duck_tween: Tween = null
var _bgm_paused_for_jingle: bool = false
var _track_bookmarks: Dictionary = {}
var _bookmarked_overworld_track_id: String = ""

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _low_hp_timer: float = 0.0
var _cry_duck_timer: float = 0.0
var _cry_duck_active: bool = false
var _fanfare_duck_active: bool = false
var _fanfare_duck_timer: float = 0.0
var _fanfare_duck_offset_db: float = 0.0
var _fanfare_duck_tween: Tween = null
var _last_sfx_pitch_scale: float = 1.0

var _loaded_stream_cache: Dictionary = {}
var _playback_audit_log: Array[Dictionary] = []
var _audit_real_count: int = 0
var _audit_fallback_count: int = 0


func reset_playback_audit() -> void:
	_playback_audit_log.clear()
	_audit_real_count = 0
	_audit_fallback_count = 0


func get_playback_audit_summary() -> Dictionary:
	return {
		"real_count": _audit_real_count,
		"fallback_count": _audit_fallback_count,
		"events": _playback_audit_log.duplicate(true),
		"discovered_counts": {
			"bgm": discovered_bgm.size(),
			"sfx": discovered_sfx.size(),
			"jingles": discovered_jingles.size(),
			"cries": discovered_cries.size(),
		},
	}


func _record_audio_resolution(category: String, id: String, is_real: bool, path: String = "") -> void:
	if is_real:
		_audit_real_count += 1
	else:
		_audit_fallback_count += 1
	_playback_audit_log.append({
		"category": category,
		"id": id,
		"source": "real_file" if is_real else "synth_fallback",
		"path": path,
	})
var _procedural_bgm_cache: Dictionary = {}
var _procedural_sfx_cache: Dictionary = {}
var _procedural_jingle_cache: Dictionary = {}
var _procedural_cry_cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_audio_buses()
	_setup_bgm_decks()
	_setup_jingle_player()
	_setup_sfx_pool()
	_setup_ambient_loop_player()
	_setup_weather_ambient_players()
	rescan_audio_folders()
	load_audio_cues_manifest(true)
	_sync_volumes_from_settings()
	if TrainerSettings != null and not TrainerSettings.settings_changed.is_connected(_sync_volumes_from_settings):
		TrainerSettings.settings_changed.connect(_sync_volumes_from_settings)


func _exit_tree() -> void:
	if TrainerSettings != null and TrainerSettings.settings_changed.is_connected(_sync_volumes_from_settings):
		TrainerSettings.settings_changed.disconnect(_sync_volumes_from_settings)
	stop_all_audio(true)


func stop_all_audio(clear_caches: bool = false) -> void:
	if is_instance_valid(_crossfade_tween):
		_crossfade_tween.kill()
	if is_instance_valid(_intensity_tween):
		_intensity_tween.kill()
	if is_instance_valid(_duck_tween):
		_duck_tween.kill()
	if is_instance_valid(_fanfare_duck_tween):
		_fanfare_duck_tween.kill()
	if is_instance_valid(_ambient_loop_tween):
		_ambient_loop_tween.kill()
	if is_instance_valid(_overlay_duck_tween):
		_overlay_duck_tween.kill()
	if is_instance_valid(_weather_ambient_tween):
		_weather_ambient_tween.kill()
	if is_instance_valid(_overdrive_filter_tween):
		_overdrive_filter_tween.kill()
	if is_instance_valid(_overdrive_pitch_tween):
		_overdrive_pitch_tween.kill()
	set_low_hp_alert(false)
	reset_triple_boss_audio_state()
	is_jingle_playing = false
	active_jingle_id = ""
	is_bgm_ducked = false
	_fanfare_duck_active = false
	_fanfare_duck_timer = 0.0
	_fanfare_duck_offset_db = 0.0
	_bgm_paused_for_jingle = false
	current_track_id = ""
	current_ambient_id = ""
	for p in [_bgm_deck_a, _bgm_deck_b, _bgm_intensity_layer, _jingle_player, _overlay_jingle_player, _exp_bar_player, _ambient_loop_player, _weather_ambient_player, _weather_thunder_player]:
		if is_instance_valid(p):
			p.stream_paused = false
			p.stop()
			p.stream = null
	for sp in _sfx_pool:
		if is_instance_valid(sp):
			sp.stop()
			sp.stream = null
	if clear_caches:
		_procedural_bgm_cache.clear()
		_procedural_sfx_cache.clear()
		_procedural_cry_cache.clear()
		_procedural_jingle_cache.clear()
		_loaded_stream_cache.clear()


func set_weather_audio_muted(muted: bool) -> void:
	_weather_audio_muted = muted
	if muted:
		if is_instance_valid(_weather_ambient_player) and _weather_ambient_player.playing:
			_weather_ambient_player.stop()
		if is_instance_valid(_weather_thunder_player) and _weather_thunder_player.playing:
			_weather_thunder_player.stop()


func stop_all_sfx_and_ambient() -> void:
	## Immediately silences all lingering SFX, battle cues, jingles, low-HP alerts, and weather ambient loops
	## without tearing down the BGM decks (used for strict audio isolation on Intro / Cutscene entry).
	set_low_hp_alert(false)
	stop_jingle()
	_stop_intensity_layer_immediate()
	set_weather_audio_muted(true)
	stop_ambient_loop(0.0)
	if is_instance_valid(_weather_ambient_player) and _weather_ambient_player.playing:
		_weather_ambient_player.stop()
	if is_instance_valid(_weather_thunder_player) and _weather_thunder_player.playing:
		_weather_thunder_player.stop()
	for sp in _sfx_pool:
		if is_instance_valid(sp):
			sp.stop()
			sp.stream = null


func enter_isolated_intro_audio(fade_duration: float = 1.2, bgm_target_db: float = -4.0) -> String:
	## Strict Intro Audio Isolation: silences all lingering title/overworld/battle/weather channels
	## and smoothly fades in the warm Professor Intro Theme on BGM at -4 dB over 1.2s.
	stop_all_sfx_and_ambient()
	current_scenario = "PROFESSOR_INTRO"
	var bgm_id := get_scenario_bgm_id("PROFESSOR_INTRO")
	play_bgm(bgm_id, fade_duration, false, bgm_target_db)
	scenario_changed.emit("PROFESSOR_INTRO", bgm_id)
	return bgm_id


func _ensure_audio_buses() -> void:
	# Dedicated Pokémon-Standard Bus Hierarchy:
	# Master <- BGM, Master <- SFX <- (SFX_UI, SFX_WORLD, SFX_BATTLE, SFX_AMBIENT), Master <- Ambient, Master <- Cries <- SFX_CRY
	for top_bus in ["BGM", "SFX", "Ambient", "Cries"]:
		if AudioServer.get_bus_index(top_bus) < 0:
			var new_idx: int = AudioServer.bus_count
			AudioServer.add_bus(new_idx)
			AudioServer.set_bus_name(new_idx, top_bus)
			AudioServer.set_bus_send(new_idx, "Master")
	for sub_bus in ["SFX_UI", "SFX_WORLD", "SFX_BATTLE"]:
		if AudioServer.get_bus_index(sub_bus) < 0:
			var sub_idx: int = AudioServer.bus_count
			AudioServer.add_bus(sub_idx)
			AudioServer.set_bus_name(sub_idx, sub_bus)
			AudioServer.set_bus_send(sub_idx, "SFX")
		else:
			AudioServer.set_bus_send(AudioServer.get_bus_index(sub_bus), "SFX")
	if AudioServer.get_bus_index("SFX_AMBIENT") < 0:
		var amb_sub_idx: int = AudioServer.bus_count
		AudioServer.add_bus(amb_sub_idx)
		AudioServer.set_bus_name(amb_sub_idx, "SFX_AMBIENT")
		AudioServer.set_bus_send(amb_sub_idx, "Ambient")
	else:
		AudioServer.set_bus_send(AudioServer.get_bus_index("SFX_AMBIENT"), "Ambient")
	if AudioServer.get_bus_index("SFX_CRY") < 0:
		var cry_sub_idx: int = AudioServer.bus_count
		AudioServer.add_bus(cry_sub_idx)
		AudioServer.set_bus_name(cry_sub_idx, "SFX_CRY")
		AudioServer.set_bus_send(cry_sub_idx, "Cries")
	else:
		AudioServer.set_bus_send(AudioServer.get_bus_index("SFX_CRY"), "Cries")
	# Prevent clipping when BGM, cries, and battle SFX overlap
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		var has_limiter := false
		for ei in range(AudioServer.get_bus_effect_count(master_idx)):
			if AudioServer.get_bus_effect(master_idx, ei) is AudioEffectLimiter:
				has_limiter = true
				break
		if not has_limiter:
			var lim := AudioEffectLimiter.new()
			lim.ceiling_db = -0.8
			lim.threshold_db = -2.0
			AudioServer.add_bus_effect(master_idx, lim)


func _sync_volumes_from_settings() -> void:
	_ensure_audio_buses()
	if TrainerSettings != null:
		TrainerSettings.apply_audio_settings()


func _setup_bgm_decks() -> void:
	_bgm_deck_a = AudioStreamPlayer.new()
	_bgm_deck_a.name = "BGMDeckA"
	_bgm_deck_a.bus = &"BGM"
	_bgm_deck_a.volume_db = MUTE_DB
	_bgm_deck_a.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_bgm_deck_a)

	_bgm_deck_b = AudioStreamPlayer.new()
	_bgm_deck_b.name = "BGMDeckB"
	_bgm_deck_b.bus = &"BGM"
	_bgm_deck_b.volume_db = MUTE_DB
	_bgm_deck_b.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_bgm_deck_b)

	_bgm_intensity_layer = AudioStreamPlayer.new()
	_bgm_intensity_layer.name = "BGMIntensityLayer"
	_bgm_intensity_layer.bus = &"BGM"
	_bgm_intensity_layer.volume_db = MUTE_DB
	_bgm_intensity_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_bgm_intensity_layer)


func _setup_jingle_player() -> void:
	_jingle_player = AudioStreamPlayer.new()
	_jingle_player.name = "JinglePlayer"
	_jingle_player.bus = &"SFX"
	_jingle_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_jingle_player.finished.connect(_on_jingle_finished)
	add_child(_jingle_player)

	_overlay_jingle_player = AudioStreamPlayer.new()
	_overlay_jingle_player.name = "OverlayJinglePlayer"
	_overlay_jingle_player.bus = &"SFX"
	_overlay_jingle_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_overlay_jingle_player.finished.connect(_on_overlay_jingle_finished)
	add_child(_overlay_jingle_player)

	_exp_bar_player = AudioStreamPlayer.new()
	_exp_bar_player.name = "ExpBarSweepPlayer"
	_exp_bar_player.bus = &"SFX_UI" if AudioServer.get_bus_index("SFX_UI") >= 0 else &"SFX"
	_exp_bar_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_exp_bar_player)


func _setup_sfx_pool() -> void:
	_sfx_pool.clear()
	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SFXPool_%d" % i
		p.bus = &"SFX"
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_sfx_pool.append(p)


func _setup_ambient_loop_player() -> void:
	if is_instance_valid(_ambient_loop_player):
		return
	_ambient_loop_player = AudioStreamPlayer.new()
	_ambient_loop_player.name = "AmbientLoopPlayer"
	_ambient_loop_player.bus = &"Ambient" if AudioServer.get_bus_index("Ambient") >= 0 else &"SFX"
	_ambient_loop_player.volume_db = MUTE_DB
	_ambient_loop_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_ambient_loop_player)


var _weather_ambient_player: AudioStreamPlayer = null
var _weather_thunder_player: AudioStreamPlayer = null
var _weather_ambient_tween: Tween = null
var _weather_wav_cache: Dictionary = {}
var _active_weather_audio_id: String = "clear"
var _weather_audio_muted: bool = false
var _last_crowd_roar_msec: int = 0
var last_crowd_roar_bus: String = ""


func _setup_weather_ambient_players() -> void:
	if is_instance_valid(_weather_ambient_player) and is_instance_valid(_weather_thunder_player):
		return
	_weather_ambient_player = AudioStreamPlayer.new()
	_weather_ambient_player.name = "WeatherAmbientPlayer"
	_weather_ambient_player.bus = &"Ambient" if AudioServer.get_bus_index("Ambient") >= 0 else &"SFX_WORLD"
	_weather_ambient_player.volume_db = MUTE_DB
	_weather_ambient_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_weather_ambient_player)

	_weather_thunder_player = AudioStreamPlayer.new()
	_weather_thunder_player.name = "WeatherThunderPlayer"
	_weather_thunder_player.bus = &"Ambient" if AudioServer.get_bus_index("Ambient") >= 0 else &"SFX_WORLD"
	_weather_thunder_player.volume_db = -8.0
	_weather_thunder_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_weather_thunder_player)


func is_weather_ambient_playing() -> bool:
	return (
		is_instance_valid(_weather_ambient_player)
		and _weather_ambient_player.playing
		and not _weather_audio_muted
		and _active_weather_audio_id != "clear"
	)


func set_weather_ambient(weather_id: String, is_muted: bool = false, under_shelter: bool = false) -> void:
	if not is_instance_valid(_weather_ambient_player):
		return
	var clean := weather_id.strip_edges().to_lower()
	_active_weather_audio_id = clean
	_weather_audio_muted = is_muted

	if is_instance_valid(_weather_ambient_tween):
		_weather_ambient_tween.kill()

	if is_muted or clean == "clear" or clean.is_empty():
		if _weather_ambient_player.playing:
			if is_inside_tree():
				_weather_ambient_tween = create_tween()
				_weather_ambient_tween.tween_property(_weather_ambient_player, "volume_db", MUTE_DB, 0.45).set_trans(Tween.TRANS_SINE)
				_weather_ambient_tween.tween_callback(_weather_ambient_player.stop)
			else:
				_weather_ambient_player.stop()
				_weather_ambient_player.volume_db = MUTE_DB
		return

	var wav := _get_or_build_weather_loop_wav(clean)
	if wav == null:
		return
	var base_db: float = -16.0 if clean == "volcanic_ashfall" else (-14.5 if clean == "tropical_rain" else -13.0)
	if under_shelter and clean in ["tropical_rain", "amber_storm"]:
		base_db -= 6.0

	if _weather_ambient_player.stream != wav or not _weather_ambient_player.playing:
		_weather_ambient_player.stream = wav
		_weather_ambient_player.volume_db = MUTE_DB
		_weather_ambient_player.play()
	if is_inside_tree():
		_weather_ambient_tween = create_tween()
		_weather_ambient_tween.tween_property(_weather_ambient_player, "volume_db", base_db, 0.90).set_trans(Tween.TRANS_SINE)
	else:
		_weather_ambient_player.volume_db = base_db


func play_weather_thunder(volume_db: float = -8.5) -> void:
	if _weather_audio_muted or not is_instance_valid(_weather_thunder_player):
		return
	var wav := _get_or_build_weather_loop_wav("thunder")
	if wav == null:
		return
	_weather_thunder_player.stream = wav
	_weather_thunder_player.volume_db = volume_db
	_weather_thunder_player.pitch_scale = randf_range(0.86, 1.08)
	_weather_thunder_player.play()


func _get_or_build_weather_loop_wav(kind: String) -> AudioStreamWAV:
	if _weather_wav_cache.has(kind):
		return _weather_wav_cache[kind] as AudioStreamWAV

	var sr: int = 16000
	var dur: float = 1.6 if kind == "thunder" else 2.2
	var samples: int = int(float(sr) * dur)
	var bytes := PackedByteArray()
	bytes.resize(samples * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = absi(kind.hash()) + 1337
	var lp1: float = 0.0
	var lp2: float = 0.0
	var prev_n: float = 0.0

	for i in range(samples):
		var t: float = float(i) / float(sr)
		var norm_t: float = float(i) / float(maxi(1, samples - 1))
		var n: float = rng.randf_range(-1.0, 1.0)
		var s: float = 0.0
		match kind:
			"volcanic_ashfall":
				# Low distant volcanic wind rumble + slow sub-bass thermal gust swell
				lp1 += (n - lp1) * 0.038
				lp2 += (lp1 - lp2) * 0.025
				var gust := 0.72 + 0.28 * sin(norm_t * TAU * 1.0)
				s = (lp2 * 2.4 + sin(t * TAU * 48.0) * 0.06) * gust * 0.55
			"tropical_rain":
				# Steady gentle rain loop: soft high-passed rain patter + droplet texture
				var hp := n - prev_n * 0.62
				prev_n = n
				lp1 += (hp - lp1) * 0.34
				var drop := 0.22 if (rng.randf() < 0.0022) else 0.0
				s = (lp1 * 0.42 + drop * sin(t * TAU * 920.0)) * 0.52
			"amber_storm":
				# Howling storm wind + subtle electric static crackle
				lp1 += (n - lp1) * 0.085
				var howl := 0.65 + 0.35 * sin(norm_t * TAU * 2.0)
				var wind_tone := sin(t * TAU * (145.0 + 38.0 * sin(norm_t * TAU))) * 0.08
				var crackle := (rng.randf_range(-0.65, 0.65) if rng.randf() < 0.0038 else 0.0)
				s = (lp1 * 1.45 * howl + wind_tone + crackle) * 0.52
			"thunder":
				# Rolling distant thunderclap with punchy sub-bass decay
				var env := clampf(norm_t / 0.06, 0.0, 1.0) * pow(maxf(0.0, 1.0 - norm_t), 1.65)
				lp1 += (n - lp1) * 0.045
				lp2 += (lp1 - lp2) * 0.032
				var sub := sin(t * TAU * (54.0 - norm_t * 22.0)) * 0.22
				s = (lp2 * 3.4 + sub) * env * 0.78

		# Smooth loop seam crossfade at ends for seamless looping!
		if kind != "thunder":
			var edge := minf(norm_t, 1.0 - norm_t)
			if edge < 0.04:
				s *= edge / 0.04
		var v: int = clampi(int(round(clampf(s, -0.95, 0.95) * 32767.0)), -32768, 32767)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.data = bytes
	if kind != "thunder":
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples
	_weather_wav_cache[kind] = wav
	return wav


# ==============================================================================
# Auto-Discovery Folder Scanner (Custom File -> Procedural Fallback)
# ==============================================================================

func rescan_audio_folders(
	bgm_dir: String = BGM_DIR,
	sfx_dir: String = SFX_DIR,
	jingles_dir: String = JINGLES_DIR,
	cries_dir: String = CRIES_DIR
) -> Dictionary:
	discovered_bgm = _scan_audio_folder(bgm_dir)
	discovered_sfx = _scan_audio_folder(sfx_dir)
	discovered_catch = _scan_audio_folder(CATCH_SFX_DIR)
	discovered_jingles = _scan_audio_folder(jingles_dir)
	for ck in discovered_catch.keys():
		var ckey := str(ck)
		if ckey == "catch_fanfare":
			discovered_jingles["catch_fanfare"] = discovered_catch[ckey]
			discovered_jingles["catch_success"] = discovered_catch[ckey]
		else:
			discovered_sfx[ckey] = discovered_catch[ckey]
	discovered_excavation = _scan_audio_folder(EXCAVATION_AUDIO_DIR)
	discovered_camp = _scan_audio_folder(CAMP_AUDIO_DIR)
	discovered_legendaries = _scan_audio_folder(LEGENDARIES_AUDIO_DIR)
	for lk in discovered_legendaries.keys():
		var lkey := str(lk)
		if lkey.begins_with("bgm_"):
			discovered_bgm[lkey] = discovered_legendaries[lkey]
		elif lkey.begins_with("sfx_"):
			discovered_sfx[lkey] = discovered_legendaries[lkey]
	discovered_title = _scan_audio_folder(TITLE_AUDIO_DIR)
	for tk in discovered_title.keys():
		var tkey := str(tk)
		if tkey == "opening_intro":
			discovered_bgm["opening_intro"] = discovered_title[tkey]
			discovered_bgm["bgm_opening_cinematic"] = discovered_title[tkey]
		elif tkey == "title_theme":
			discovered_bgm["title_theme"] = discovered_title[tkey]
			discovered_bgm["bgm_title"] = discovered_title[tkey]
		else:
			discovered_sfx[tkey] = discovered_title[tkey]
	discovered_superboss_bgm = _scan_audio_folder(SUPERBOSS_BGM_DIR)
	var root_superboss := _scan_audio_folder(SUPERBOSS_ROOT_DIR)
	for rsbk in root_superboss.keys():
		discovered_superboss_bgm[str(rsbk)] = root_superboss[rsbk]
	for sbk in discovered_superboss_bgm.keys():
		discovered_bgm[str(sbk)] = discovered_superboss_bgm[sbk]
	_missing_cue_warned.clear()
	# Scan canon Pokemon .ogg cries first, then overlay root hybrid .ogg/.wav cries
	# (normalized -1 dB official PokeAPI cries + synthesized Gen 4/5 DS original cries)
	discovered_pokemon_cries = _scan_audio_folder(POKEMON_CRIES_DIR)
	discovered_fusion_cries = _scan_audio_folder(FUSION_CRIES_DIR)
	discovered_cries = discovered_pokemon_cries.duplicate()
	var root_cries := _scan_audio_folder(cries_dir)
	for rk in root_cries.keys():
		discovered_cries[rk] = root_cries[rk]
	_load_pokemon_cry_dex_manifest()
	_loaded_stream_cache.clear()

	var counts: Dictionary = {
		"bgm": discovered_bgm.size(),
		"sfx": discovered_sfx.size(),
		"jingles": discovered_jingles.size(),
		"cries": discovered_cries.size(),
		"fusion_cries": discovered_fusion_cries.size(),
		"excavation": discovered_excavation.size(),
		"camp": discovered_camp.size(),
	}
	var missing_bgm: Array[String] = []
	for k in bgm_track_paths.keys():
		var bk := str(k)
		if bk == "title":
			continue
		if not discovered_bgm.has(bk):
			missing_bgm.append(bk)
	var missing_sfx: Array[String] = []
	for sk in CLASSIC_SFX_IDS:
		if not discovered_sfx.has(sk):
			missing_sfx.append(sk)
	var missing_jingles: Array[String] = []
	for jk in CLASSIC_JINGLE_IDS:
		if not discovered_jingles.has(jk):
			missing_jingles.append(jk)
	var total_missing := missing_bgm.size() + missing_sfx.size() + missing_jingles.size()
	print("[AUDIO MANAGER] Loaded real audio: BGM=%d/%d | SFX=%d/%d | Jingles=%d/%d | Cries=%d (Missing slots: %d)" % [
		discovered_bgm.size(), bgm_track_paths.size() - 1,
		discovered_sfx.size(), CLASSIC_SFX_IDS.size(),
		discovered_jingles.size(), CLASSIC_JINGLE_IDS.size(),
		discovered_cries.size(), total_missing
	])
	if total_missing > 0:
		print("[AUDIO MANAGER] Missing -> BGM=%s | SFX=%s | Jingles=%s" % [
			", ".join(missing_bgm) if not missing_bgm.is_empty() else "none",
			", ".join(missing_sfx) if not missing_sfx.is_empty() else "none",
			", ".join(missing_jingles) if not missing_jingles.is_empty() else "none",
		])
	var missing_catch: Array[String] = []
	for ck_req in CATCH_SFX_IDS:
		if not discovered_catch.has(ck_req):
			missing_catch.append("%s.ogg" % ck_req)
	if not missing_catch.is_empty():
		print("[AUDIO MANAGER] Missing B2W2 Catch SFX in %s (drop 1-to-1 to hot-swap): %s" % [CATCH_SFX_DIR, ", ".join(missing_catch)])
	else:
		print("[AUDIO MANAGER] B2W2 Catch SFX ready: %d/%d cues in %s" % [discovered_catch.size(), CATCH_SFX_IDS.size(), CATCH_SFX_DIR])
	var missing_leg: Array[String] = []
	for lk_req in LEGENDARY_AUDIO_IDS:
		if not discovered_legendaries.has(lk_req):
			missing_leg.append("%s.ogg" % lk_req)
	if not missing_leg.is_empty():
		print("[AUDIO MANAGER] Missing Legendary Shrine Audio in %s (drop 1-to-1 to hot-swap): %s" % [LEGENDARIES_AUDIO_DIR, ", ".join(missing_leg)])
	else:
		print("[AUDIO MANAGER] Legendary Shrine Audio ready: %d/%d cues in %s" % [discovered_legendaries.size(), LEGENDARY_AUDIO_IDS.size(), LEGENDARIES_AUDIO_DIR])
	var missing_title: Array[String] = []
	for tk_req in TITLE_AUDIO_IDS:
		if not discovered_title.has(tk_req):
			missing_title.append("%s.ogg" % tk_req)
	if not missing_title.is_empty():
		print("[AUDIO MANAGER] Missing B2W2 Title Audio in %s (drop 1-to-1 to hot-swap): %s" % [TITLE_AUDIO_DIR, ", ".join(missing_title)])
	else:
		print("[AUDIO MANAGER] B2W2 Title Audio ready: %d/%d cues in %s" % [discovered_title.size(), TITLE_AUDIO_IDS.size(), TITLE_AUDIO_DIR])
	audio_catalog_scanned.emit(counts)
	return counts


func _scan_audio_folder(dir_path: String) -> Dictionary:
	var result: Dictionary = {}
	if dir_path.strip_edges().is_empty():
		return result
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return result

	var norm_dir: String = dir_path.trim_suffix("/")
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and not fname.begins_with("."):
			var clean_name: String = fname
			if clean_name.ends_with(".remap"):
				clean_name = clean_name.trim_suffix(".remap")
			elif clean_name.ends_with(".import"):
				clean_name = clean_name.trim_suffix(".import")
			var ext: String = clean_name.get_extension().to_lower()
			if SUPPORTED_EXTENSIONS.has(ext):
				var id: String = clean_name.get_basename().strip_edges().to_lower()
				var full_path: String = "%s/%s" % [norm_dir, clean_name]
				if not id.is_empty():
					# Prefer .ogg > .wav > .mp3 if multiple extensions share the same ID
					if not result.has(id) or _ext_priority(ext) < _ext_priority(str(result[id]).get_extension().to_lower()):
						result[id] = full_path
		fname = dir.get_next()
	dir.list_dir_end()
	return result


func _ext_priority(ext: String) -> int:
	match ext.to_lower():
		"ogg":
			return 0
		"wav":
			return 1
		"mp3":
			return 2
		_:
			return 9


func has_external_audio(category: String, id: String) -> bool:
	var key := id.strip_edges().to_lower()
	match category.strip_edges().to_lower():
		"bgm":
			return discovered_bgm.has(key)
		"sfx":
			return discovered_sfx.has(key)
		"jingles", "jingle":
			return discovered_jingles.has(key)
		"cries", "cry":
			return discovered_cries.has(key)
		_:
			return false


func get_active_bgm_deck() -> AudioStreamPlayer:
	return _bgm_deck_a if _active_deck_is_a else _bgm_deck_b


func get_standby_bgm_deck() -> AudioStreamPlayer:
	return _bgm_deck_b if _active_deck_is_a else _bgm_deck_a


func get_playing_bgm_deck_count() -> int:
	var count: int = 0
	for d in [_bgm_deck_a, _bgm_deck_b]:
		if is_instance_valid(d) and d.playing and not d.stream_paused and d.volume_db > MUTE_DB + 1.0:
			count += 1
	return count


func is_victory_music_playing() -> bool:
	return is_jingle_playing and active_jingle_id.begins_with("victory_") and is_instance_valid(_jingle_player) and _jingle_player.playing


func stop_jingle() -> void:
	_queued_post_catch_victory_id = ""
	stop_exp_bar_sfx()
	if is_instance_valid(_overlay_duck_tween):
		_overlay_duck_tween.kill()
	if is_instance_valid(_overlay_jingle_player) and _overlay_jingle_player.playing:
		_overlay_jingle_player.stop()
	if is_instance_valid(_jingle_player):
		_jingle_player.volume_db = JINGLE_BASE_DB
		if _jingle_player.playing:
			_jingle_player.stop()
	if is_jingle_playing or is_bgm_ducked or _bgm_paused_for_jingle:
		_on_jingle_finished()


func get_track_bookmark(track_id: String) -> float:
	var key := track_id.strip_edges().to_lower()
	return maxf(0.0, float(_track_bookmarks.get(key, 0.0)))


# ==============================================================================
# 1. Dual-Deck Smooth Zone Crossfade & Overworld Bookmarks
# ==============================================================================

func _mark_current_scene_audio_claimed() -> void:
	if is_inside_tree() and get_tree() != null and is_instance_valid(get_tree().current_scene):
		_last_observed_scene_id = get_tree().current_scene.get_instance_id()


func play_bgm(track_or_stream: Variant, fade_duration_or_loop: Variant = DEFAULT_BGM_FADE_SEC, resume_position: bool = false, target_db_override: float = NAN) -> void:
	if track_or_stream is AudioStream:
		var should_loop: bool = bool(fade_duration_or_loop) if (fade_duration_or_loop is bool) else true
		var fade_sec: float = float(fade_duration_or_loop) if (fade_duration_or_loop is float or fade_duration_or_loop is int) else DEFAULT_BGM_FADE_SEC
		play_bgm_stream(track_or_stream as AudioStream, "custom_stream", should_loop, fade_sec, target_db_override)
		return
	var track_id: String = str(track_or_stream)
	var fade_duration: float = float(fade_duration_or_loop) if (fade_duration_or_loop is float or fade_duration_or_loop is int) else DEFAULT_BGM_FADE_SEC
	var key := track_id.strip_edges().to_lower()
	if key == "title":
		key = "title_theme"
	if key.is_empty():
		return
	_mark_current_scene_audio_claimed()

	var active_deck: AudioStreamPlayer = get_active_bgm_deck()
	var standby_deck: AudioStreamPlayer = get_standby_bgm_deck()

	# Stop any anomaly boss BGM layer when transitioning to a standard/overworld/title/camp track
	if AnomalyAudioManager != null and not _is_battle_bgm_id(key):
		if AnomalyAudioManager.has_method("stop_anomaly_boss_bgm"):
			AnomalyAudioManager.stop_anomaly_boss_bgm()

	# Cleanly stop battle/minigame overlays when returning to non-battle scenes
	if not _is_battle_bgm_id(key):
		set_low_hp_alert(false)
		reset_triple_boss_audio_state()
		_stop_intensity_layer_immediate()
		if is_jingle_playing and active_jingle_id.begins_with("victory_"):
			stop_jingle()
	elif _low_hp_bgm_active:
		# Starting a new battle track (e.g. phase transition / next battle) clears any prior low-HP override cleanly
		set_low_hp_alert(false)
	if key != "bgm_campfire" and key != "bgm_camp" and key != "bgm_cooking":
		if current_ambient_id == "amb_fire_crackle" or current_ambient_id == "amb_campfire_crackle":
			stop_ambient_loop(0.35)

	# Never restart the track if cue_id is already playing on the active deck
	if key == current_track_id and active_deck != null and active_deck.playing:
		if is_instance_valid(_crossfade_tween):
			_crossfade_tween.kill()
		if standby_deck != null and standby_deck != active_deck and standby_deck.playing:
			standby_deck.stop()
			standby_deck.stream_paused = false
			standby_deck.volume_db = MUTE_DB
		var keep_db: float = target_db_override if not is_nan(target_db_override) else (DUCKED_BGM_DB if is_bgm_ducked else NORMAL_BGM_DB)
		active_deck.volume_db = keep_db
		return

	if not current_track_id.is_empty() and active_deck != null and active_deck.playing:
		_track_bookmarks[current_track_id] = active_deck.get_playback_position()

	var stream: AudioStream = _resolve_bgm_stream(key)
	if stream == null:
		return
	stream = _ensure_bgm_looping(stream)

	# Kill any in-flight crossfade and ensure standby_deck is completely stopped BEFORE starting incoming track
	# so rapid scene transitions can NEVER leave dual overlapping BGM streams!
	if is_instance_valid(_crossfade_tween):
		_crossfade_tween.kill()
	if standby_deck != null and standby_deck.playing:
		standby_deck.stop()
		standby_deck.stream_paused = false
		standby_deck.volume_db = MUTE_DB

	var old_deck: AudioStreamPlayer = active_deck
	var base_target: float = target_db_override if not is_nan(target_db_override) else NORMAL_BGM_DB
	var target_db: float = DUCKED_BGM_DB if is_bgm_ducked else base_target

	standby_deck.stream = stream
	standby_deck.pitch_scale = 1.0
	standby_deck.stream_paused = _bgm_paused_for_jingle
	standby_deck.volume_db = MUTE_DB if fade_duration > 0.01 else target_db

	var start_pos: float = 0.0
	if resume_position and _track_bookmarks.has(key):
		start_pos = maxf(0.0, float(_track_bookmarks[key]))
	standby_deck.play(start_pos)
	if _bgm_paused_for_jingle:
		standby_deck.stream_paused = true

	_active_deck_is_a = not _active_deck_is_a
	current_track_id = key

	if key != "battle_final_creature" and key != "bgm_warden_final" and current_intensity_mode != "normal":
		_stop_intensity_layer_immediate()

	var dur: float = maxf(0.0, fade_duration)
	if dur <= 0.01 or not is_inside_tree():
		standby_deck.volume_db = target_db
		if old_deck != null and old_deck != standby_deck:
			old_deck.stop()
			old_deck.stream_paused = false
			old_deck.volume_db = MUTE_DB
	else:
		_crossfade_tween = create_tween()
		_crossfade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_crossfade_tween.set_parallel(true)
		_crossfade_tween.tween_property(standby_deck, "volume_db", target_db, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if old_deck != null and old_deck != standby_deck and old_deck.playing:
			_crossfade_tween.tween_property(old_deck, "volume_db", MUTE_DB, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		var outgoing_ref: WeakRef = weakref(old_deck)
		_crossfade_tween.chain().tween_callback(func() -> void:
			var node: Variant = outgoing_ref.get_ref()
			if node is AudioStreamPlayer and is_instance_valid(node):
				var pl := node as AudioStreamPlayer
				if pl != get_active_bgm_deck():
					pl.stop()
					pl.stream_paused = false
					pl.volume_db = MUTE_DB
		)

	bgm_changed.emit(current_track_id)


func play_bgm_stream(
	stream: AudioStream,
	track_key: String = "custom_stream",
	should_loop: bool = true,
	fade_duration: float = DEFAULT_BGM_FADE_SEC,
	target_db_override: float = NAN
) -> bool:
	## Plays a preloaded AudioStream directly on the dual-deck BGM player with optional looping.
	if stream == null:
		return false
	_mark_current_scene_audio_claimed()
	if should_loop:
		stream = _ensure_bgm_looping(stream)
	else:
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = false
		elif stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = false
		elif stream is AudioStreamWAV:
			(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED

	var key := track_key.strip_edges().to_lower()
	if key.is_empty():
		key = "custom_stream"

	var active_deck: AudioStreamPlayer = get_active_bgm_deck()
	var standby_deck: AudioStreamPlayer = get_standby_bgm_deck()
	if active_deck == null or standby_deck == null:
		return false

	if not current_track_id.is_empty() and active_deck.playing:
		_track_bookmarks[current_track_id] = active_deck.get_playback_position()

	if is_instance_valid(_crossfade_tween):
		_crossfade_tween.kill()
	if standby_deck.playing:
		standby_deck.stop()
		standby_deck.stream_paused = false
		standby_deck.volume_db = MUTE_DB

	var old_deck: AudioStreamPlayer = active_deck
	var base_target: float = target_db_override if not is_nan(target_db_override) else NORMAL_BGM_DB
	var target_db: float = DUCKED_BGM_DB if is_bgm_ducked else base_target

	standby_deck.stream = stream
	standby_deck.pitch_scale = 1.0
	standby_deck.stream_paused = _bgm_paused_for_jingle
	standby_deck.volume_db = MUTE_DB if fade_duration > 0.01 else target_db
	standby_deck.play(0.0)
	if _bgm_paused_for_jingle:
		standby_deck.stream_paused = true

	_active_deck_is_a = not _active_deck_is_a
	current_track_id = key
	last_resolved_bgm_was_file = true

	var dur: float = maxf(0.0, fade_duration)
	if dur <= 0.01 or not is_inside_tree():
		standby_deck.volume_db = target_db
		if old_deck != null and old_deck != standby_deck:
			old_deck.stop()
			old_deck.stream_paused = false
			old_deck.volume_db = MUTE_DB
	else:
		_crossfade_tween = create_tween()
		_crossfade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_crossfade_tween.set_parallel(true)
		_crossfade_tween.tween_property(standby_deck, "volume_db", target_db, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if old_deck != null and old_deck != standby_deck and old_deck.playing:
			_crossfade_tween.tween_property(old_deck, "volume_db", MUTE_DB, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		var outgoing_ref: WeakRef = weakref(old_deck)
		_crossfade_tween.chain().tween_callback(func() -> void:
			var node: Variant = outgoing_ref.get_ref()
			if node is AudioStreamPlayer and is_instance_valid(node):
				var pl := node as AudioStreamPlayer
				if pl != get_active_bgm_deck():
					pl.stop()
					pl.stream_paused = false
					pl.volume_db = MUTE_DB
		)

	bgm_changed.emit(current_track_id)
	return true


func play_bgm_file(
	res_path: String,
	fallback_track_id: String = "battle_champion",
	fade_duration: float = DEFAULT_BGM_FADE_SEC,
	target_db_override: float = NAN,
	start_position: float = 0.0
) -> bool:
	## Loads and loops an official .ogg/.wav/.mp3 BGM file from disk (e.g. res://assets/audio/superboss/bgm/*.ogg).
	## Returns true when the requested file played directly, or false after cleanly routing to fallback_track_id.
	var clean_path := res_path.strip_edges()
	last_requested_bgm_path = clean_path
	last_resolved_bgm_was_file = false
	_mark_current_scene_audio_claimed()

	var stream: AudioStream = null
	if not clean_path.is_empty():
		var resolve_path := clean_path
		var file_exists := ResourceLoader.exists(resolve_path) or FileAccess.file_exists(ProjectSettings.globalize_path(resolve_path))
		if not file_exists:
			const SUPERBOSS_BGM_ALIASES := {
				"res://assets/audio/superboss/bgm/cynthia_battle.ogg": "res://assets/audio/bgm/pif_cynthia_battle.mp3",
				"res://assets/audio/superboss/bgm/blue_battle.ogg": "res://assets/audio/bgm/pif_champion_blue.mp3",
				"res://assets/audio/superboss/bgm/red_battle.ogg": "res://assets/audio/bgm/pif_champion_blue.mp3",
				"res://assets/audio/superboss/bgm/n_battle.ogg": "res://assets/audio/bgm/pif_bw2_ghetsis_battle.mp3",
				"res://assets/audio/superboss/bgm/lance_battle.ogg": "res://assets/audio/bgm/pif_johto_gym_battle_bw.mp3",
				"res://assets/audio/superboss/bgm/steven_battle.ogg": "res://assets/audio/bgm/pif_ancientbattle.mp3",
				"res://assets/audio/superboss/bgm/ash_battle.ogg": "res://assets/audio/bgm/pif_kanto_gym_battle_bw.mp3",
				"res://assets/audio/superboss/bgm_boss_regiregi.ogg": "res://assets/audio/bgm/pif_regibattle.mp3",
				"res://assets/audio/superboss/bgm_boss_paldiatina.ogg": "res://assets/audio/bgm/pif_dpp_legend.mp3",
				"res://assets/audio/superboss/bgm_boss_zapmolcuno.ogg": "res://assets/audio/bgm/pif_legendary_birds.mp3",
				"res://assets/audio/superboss/bgm_boss_kyodonquaza.ogg": "res://assets/audio/bgm/pif_ancientbattle.mp3",
				"res://assets/audio/superboss/bgm_boss_zekyushiram.ogg": "res://assets/audio/bgm/pif_bw2_ghetsis_battle.mp3",
			}
			var alias_p := str(SUPERBOSS_BGM_ALIASES.get(clean_path, ""))
			if not alias_p.is_empty() and (ResourceLoader.exists(alias_p) or FileAccess.file_exists(ProjectSettings.globalize_path(alias_p))):
				resolve_path = alias_p
				file_exists = true
		if file_exists:
			stream = _load_external_stream(resolve_path)

	if stream == null:
		var fb := fallback_track_id.strip_edges().to_lower()
		if not fb.is_empty():
			play_bgm(fb, fade_duration, false, target_db_override)
		return false

	stream = _ensure_bgm_looping(stream)
	var track_key := clean_path.get_file().get_basename().strip_edges().to_lower()
	if track_key.is_empty():
		track_key = "superboss_bgm"

	var active_deck: AudioStreamPlayer = get_active_bgm_deck()
	var standby_deck: AudioStreamPlayer = get_standby_bgm_deck()

	if not current_track_id.is_empty() and active_deck != null and active_deck.playing:
		_track_bookmarks[current_track_id] = active_deck.get_playback_position()

	if is_instance_valid(_crossfade_tween):
		_crossfade_tween.kill()
	if standby_deck != null and standby_deck.playing:
		standby_deck.stop()
		standby_deck.stream_paused = false
		standby_deck.volume_db = MUTE_DB

	var old_deck: AudioStreamPlayer = active_deck
	var base_target: float = target_db_override if not is_nan(target_db_override) else NORMAL_BGM_DB
	var target_db: float = DUCKED_BGM_DB if is_bgm_ducked else base_target

	standby_deck.stream = stream
	standby_deck.pitch_scale = 1.0
	standby_deck.stream_paused = _bgm_paused_for_jingle
	standby_deck.volume_db = MUTE_DB if fade_duration > 0.01 else target_db
	standby_deck.play(maxf(0.0, start_position))
	if _bgm_paused_for_jingle:
		standby_deck.stream_paused = true

	_active_deck_is_a = not _active_deck_is_a
	current_track_id = track_key
	last_resolved_bgm_was_file = true
	_record_audio_resolution("bgm", track_key, true, clean_path)

	var dur: float = maxf(0.0, fade_duration)
	if dur <= 0.01 or not is_inside_tree():
		standby_deck.volume_db = target_db
		if old_deck != null and old_deck != standby_deck:
			old_deck.stop()
			old_deck.stream_paused = false
			old_deck.volume_db = MUTE_DB
	else:
		_crossfade_tween = create_tween()
		_crossfade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_crossfade_tween.set_parallel(true)
		_crossfade_tween.tween_property(standby_deck, "volume_db", target_db, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if old_deck != null and old_deck != standby_deck and old_deck.playing:
			_crossfade_tween.tween_property(old_deck, "volume_db", MUTE_DB, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		var outgoing_ref: WeakRef = weakref(old_deck)
		_crossfade_tween.chain().tween_callback(func() -> void:
			var node: Variant = outgoing_ref.get_ref()
			if node is AudioStreamPlayer and is_instance_valid(node):
				var pl := node as AudioStreamPlayer
				if pl != get_active_bgm_deck():
					pl.stop()
					pl.stream_paused = false
					pl.volume_db = MUTE_DB
		)

	bgm_changed.emit(current_track_id)
	return true


func play_dialogue_bleep(pitch_scale: float = 1.0, sfx_id: String = "dialogue_blip", volume_db: float = -7.0) -> AudioStreamPlayer:
	## Classic RPG typewriter bleep on SFX_UI with per-character pitch scaling (zero voice acting).
	if _sfx_pool.is_empty():
		_setup_sfx_pool()
	var key := sfx_id.strip_edges().to_lower()
	if key.is_empty():
		key = "dialogue_blip"
	var stream := _resolve_sfx_stream(key)
	if stream == null:
		return null
	var player := _acquire_sfx_player()
	var target_bus := "SFX_UI" if AudioServer.get_bus_index("SFX_UI") >= 0 else "SFX"
	player.bus = StringName(target_bus)
	player.stream = stream
	player.volume_db = clampf(SFX_BASE_DB + volume_db, -36.0, 0.0)
	var clamped_pitch := clampf(pitch_scale + randf_range(-0.015, 0.015), 0.55, 1.75)
	player.pitch_scale = clamped_pitch
	last_dialogue_bleep_pitch = clamped_pitch
	_last_dialogue_bleep_player = player
	player.play()
	return player


func stop_dialogue_bleeps() -> void:
	## Immediately silences any active typewriter bleep when the player instant-reveals a dialogue line.
	if is_instance_valid(_last_dialogue_bleep_player) and _last_dialogue_bleep_player.playing:
		_last_dialogue_bleep_player.stop()
	var blip_stream := _resolve_sfx_stream("dialogue_blip")
	for pl in _sfx_pool:
		if is_instance_valid(pl) and pl.playing and blip_stream != null and pl.stream == blip_stream:
			pl.stop()


func _is_battle_bgm_id(track_id: String) -> bool:
	var key := track_id.strip_edges().to_lower()
	return (
		key.begins_with("battle_")
		or key.begins_with("bgm_battle_")
		or key.begins_with("bgm_boss_")
		or key.begins_with("bgm_superboss_triple")
		or key.ends_with("_battle")
		or key == "legendary_battle_default"
		or key == "bgm_warden_final"
		or key == "bgm_champion_vex"
		or key == "bgm_trainer_eyes_meet"
		or key == "bgm_low_hp"
	)


# ==============================================================================
# Scenario-Aware Audio Director (Auto-Detects Front-End, Overworld, Interior & Battle)
# ==============================================================================

func get_scenario_bgm_id(scenario_key: String) -> String:
	var norm := scenario_key.strip_edges().to_upper()
	if SCENARIO_TO_BGM.has(norm):
		return str(SCENARIO_TO_BGM[norm])
	return "basalt_haven"


func resolve_scene_scenario(scene_or_path: Variant, zone_id: String = "", interior_preset: String = "") -> String:
	var path_str: String = ""
	var z_id: String = zone_id.strip_edges().to_lower()
	var preset: String = interior_preset.strip_edges().to_lower()
	var is_fusion: bool = false

	if scene_or_path is Node:
		var nd := scene_or_path as Node
		path_str = str(nd.scene_file_path).to_lower()
		if path_str.is_empty():
			path_str = nd.name.to_lower()
		if z_id.is_empty() and "zone_id" in nd:
			z_id = str(nd.get("zone_id")).strip_edges().to_lower()
		if preset.is_empty() and "interior_preset" in nd:
			preset = str(nd.get("interior_preset")).strip_edges().to_lower()
		if "is_fusion_region" in nd:
			is_fusion = bool(nd.get("is_fusion_region"))
	else:
		path_str = str(scene_or_path).strip_edges().to_lower()

	var combined := ("%s %s %s" % [path_str, z_id, preset]).strip_edges()

	# 1. Front-End & Intro Scenarios
	if combined.contains("opening_cinematic") or combined.contains("cinematic_intro"):
		return "OPENING_CINEMATIC"
	if combined.contains("title_screen") or combined.contains("main_menu"):
		return "TITLE_SCREEN"
	if combined.contains("professor_intro") or combined.contains("intro_cinematic") or combined.contains("intro_sequence"):
		return "PROFESSOR_INTRO"

	# 2. Battle Arena (defer to enter_battle_audio when encounter context exists)
	if combined.contains("arena_battle"):
		if GameState != null and not GameState.pending_battle_context.is_empty():
			return resolve_battle_scenario(GameState.pending_battle_context)
		return "BATTLE_WILD"

	# 3. Interiors
	if combined.contains("player_bedroom") or combined.contains("player_house"):
		return "PLAYER_HOUSE"
	if combined.contains("valencius_lab") or preset == "paleo_lab":
		return "LAB"
	if combined.contains("med_bay") or preset == "med_bay":
		return "MED_BAY"
	if combined.contains("tech_mart") or preset == "tech_mart":
		return "TECH_MART"
	if combined.contains("amber_arcade") or combined.contains("arcade"):
		return "ARCADE"
	if combined.contains("amber_preserve"):
		return "AMBER_PRESERVE"
	if combined.contains("hidden_grotto"):
		return "HIDDEN_GROTTO"
	if combined.contains("epoch_citadel") or combined.contains("council") or combined.contains("observatory") or combined.contains("amphitheater") or combined.contains("ossuary"):
		return "CITADEL"
	if combined.contains("canonlegendarydomain") or combined.contains("sanctuary") or combined.contains("shrine") or combined.contains("chronorift") or combined.contains("geyserwind"):
		return "STORM_GLASS"
	if combined.contains("wardengym") or combined.contains("apex_trial") or combined.contains("elemental_trial"):
		return "CITY_HUB"
	if combined.contains("worldhearth") or combined.contains("ashcradle"):
		return "VOLCANIC_DANGER"

	# 4. World Map Node Metadata Lookup (Post-game Fusion Region, Era, Zone Type)
	if not z_id.is_empty() and GameState != null:
		for node_meta in GameState.WORLD_MAP_NODES:
			if str(node_meta.get("zone_id", "")).to_lower() == z_id:
				if bool(node_meta.get("is_fusion_region", false)) or str(node_meta.get("region", "")).to_lower() == "fusion":
					is_fusion = true
				break

	if is_fusion or z_id.begins_with("fusion_") or combined.contains("fusion_"):
		return "FUSION_REGION"
	if combined.contains("basalt_haven"):
		return "HOMETOWN"
	if combined.contains("route_1") or combined.contains("cycad_trail"):
		return "ROUTE_EARLY"
	if combined.contains("sparkcrag") or combined.contains("amberlink"):
		return "CITY_HUB"
	if combined.contains("caldera") or combined.contains("stormcrest") or combined.contains("volcan") or combined.contains("crater"):
		return "VOLCANIC_DANGER"
	if combined.contains("fernwood") or combined.contains("canopy"):
		return "JURASSIC_CANOPY"
	if combined.contains("storm_glass") or combined.contains("spire"):
		return "STORM_GLASS"

	return "HOMETOWN"


func resolve_battle_scenario(battle_context: Dictionary) -> String:
	if battle_context.is_empty():
		return "BATTLE_WILD"

	var t_name := str(battle_context.get("trainer_name", "")).strip_edges().to_lower()
	var t_id := str(battle_context.get("trainer_id", "")).strip_edges().to_lower()
	var combined_t := t_name + " " + t_id

	if bool(battle_context.get("is_champion_battle", false)) or combined_t.contains("champion"):
		return "BATTLE_CHAMPION"
	if (
		bool(battle_context.get("is_legendary", false))
		or bool(battle_context.get("is_legendary_encounter", false))
		or bool(battle_context.get("is_tricore_chimera", false))
		or combined_t.contains("chimera")
		or combined_t.contains("k-pg")
	):
		return "BATTLE_LEGENDARY"
	if bool(battle_context.get("is_apex_trial", false)) or bool(battle_context.get("is_epoch_councilor", false)) or combined_t.contains("warden") or combined_t.contains("council_"):
		return "BATTLE_TRIAL_BOSS"
	if bool(battle_context.get("is_syndicate_boss", false)) or combined_t.contains("vespera") or combined_t.contains("admin") or combined_t.contains("korr") or combined_t.contains("sera"):
		return "BATTLE_SYNDICATE"
	if combined_t.contains("syndicate") or combined_t.contains("talon") or combined_t.contains("siphoner") or combined_t.contains("grunt"):
		return "BATTLE_SYNDICATE_GRUNT"
	if bool(battle_context.get("is_rival_battle", false)) or combined_t.contains("rival") or combined_t.contains("vex"):
		return "BATTLE_RIVAL"
	if str(battle_context.get("mode", "wild")).strip_edges().to_lower() == "trainer":
		return "BATTLE_TRAINER"
	return "BATTLE_WILD"


func enter_scenario(scenario_key: String, fade_duration: float = DEFAULT_BGM_FADE_SEC, resume_position: bool = false) -> String:
	var norm := scenario_key.strip_edges().to_upper()
	var bgm_id := get_scenario_bgm_id(norm)
	current_scenario = norm
	play_bgm(bgm_id, fade_duration, resume_position)
	scenario_changed.emit(norm, bgm_id)
	return bgm_id


func enter_scene_audio(scene_or_path: Variant, zone_id: String = "", interior_preset: String = "", fade_duration: float = DEFAULT_BGM_FADE_SEC) -> String:
	if is_jingle_playing and active_jingle_id.begins_with("victory_"):
		stop_jingle()
	var scenario := resolve_scene_scenario(scene_or_path, zone_id, interior_preset)
	var should_resume := scenario in ["PLAYER_HOUSE", "HOMETOWN", "ROUTE_EARLY", "CITY_HUB", "FUSION_REGION"]
	return enter_scenario(scenario, fade_duration, should_resume)


func _has_registered_bgm_cue(track_id: String) -> bool:
	var key := track_id.strip_edges().to_lower()
	if key.is_empty():
		return false
	if not OfficialAudioLoaderScript.resolve_stream_path("bgm", key).is_empty():
		return true
	if not OfficialAudioLoaderScript.resolve_stream_path("legendaries", key).is_empty():
		return true
	if not get_cue_path_from_manifest("bgm", key).is_empty():
		return true
	if discovered_bgm.has(key) or bgm_track_paths.has(key):
		return true
	for ext: String in SUPPORTED_EXTENSIONS:
		for base_dir: String in [LEGENDARIES_AUDIO_DIR, BGM_DIR]:
			var candidate := "%s/%s.%s" % [base_dir, key, ext]
			if ResourceLoader.exists(candidate) or FileAccess.file_exists(ProjectSettings.globalize_path(candidate)):
				return true
	return false


func enter_battle_audio(battle_context: Dictionary, fade_duration: float = DEFAULT_BGM_FADE_SEC) -> String:
	if is_jingle_playing and active_jingle_id.begins_with("victory_"):
		stop_jingle()
	stop_ambient_loop(0.35)
	bookmark_overworld_bgm()
	set_low_hp_alert(false)
	set_battle_intensity("normal")
	var scenario := resolve_battle_scenario(battle_context)
	var explicit_file := str(battle_context.get("battle_bgm_path", "")).strip_edges()
	if not explicit_file.is_empty():
		var fb_track := str(battle_context.get("battle_bgm", get_scenario_bgm_id(scenario))).strip_edges().to_lower()
		if fb_track.is_empty():
			fb_track = get_scenario_bgm_id(scenario)
		current_scenario = scenario
		play_bgm_file(explicit_file, fb_track, fade_duration)
		scenario_changed.emit(current_scenario, current_track_id)
		return current_track_id
	var explicit_cue := str(battle_context.get("battle_bgm", "")).strip_edges().to_lower()
	if not explicit_cue.is_empty() and _has_registered_bgm_cue(explicit_cue):
		current_scenario = scenario
		play_bgm(explicit_cue, fade_duration, false)
		scenario_changed.emit(current_scenario, current_track_id)
		return current_track_id
	var fallback_cue := str(battle_context.get("bgm_cue", "")).strip_edges().to_lower()
	if not fallback_cue.is_empty() and _has_registered_bgm_cue(fallback_cue):
		current_scenario = scenario
		play_bgm(fallback_cue, fade_duration, false)
		scenario_changed.emit(current_scenario, current_track_id)
		return current_track_id
	return enter_scenario(scenario, fade_duration, false)


func trigger_trainer_sight() -> void:
	bookmark_overworld_bgm()
	play_sfx("exclamation_alert", 0.0, 0.5)
	enter_scenario("TRAINER_SIGHT", 0.12, false)


func play_stadium_crowd_roar(intensity: float = 1.0, reason: String = "hit") -> AudioStreamPlayer:
	## Plays a subtle, warm stadium crowd cheer/roar on SFX_AMBIENT during official stadium matches
	## (Apex Trials, Circuit Council, Champion Finals, Battle Tower / Dojo) with cooldown anti-spam!
	var now_ms := Time.get_ticks_msec()
	var is_ko := reason.strip_edges().to_lower() == "ko"
	var cooldown_ms := 650 if is_ko else 1450
	if _last_crowd_roar_msec > 0 and (now_ms - _last_crowd_roar_msec) < cooldown_ms:
		return null
	_last_crowd_roar_msec = now_ms
	var vol_db := (-5.8 if is_ko else -8.8) + clampf((intensity - 1.0) * 2.5, -2.0, 2.0)
	last_crowd_roar_bus = "SFX_AMBIENT"
	return play_sfx("stadium_crowd_roar", 0.04, vol_db, "SFX_AMBIENT")


func play_combat_sfx(event_name: String, volume_db: float = 0.0) -> AudioStreamPlayer:
	var key := event_name.strip_edges().to_lower()
	match key:
		"hit", "hit_normal", "physical_hit", "combat_hit_light":
			return play_sfx("combat_hit_light", 0.08, volume_db, "SFX_BATTLE")
		"super_effective", "hit_super_effective", "combat_hit_super":
			return play_sfx("combat_hit_super", 0.04, volume_db + 0.5, "SFX_BATTLE")
		"not_very_effective", "hit_not_very_effective":
			return play_sfx("hit_not_very_effective", 0.02, volume_db - 1.0, "SFX_BATTLE")
		"crit", "critical", "hit_crit", "combat_part_break":
			return play_sfx("combat_part_break", 0.02, volume_db + 0.8, "SFX_BATTLE")
		"dodge", "dodge_dash", "combat_dodge_whoosh":
			return play_sfx("combat_dodge_whoosh", 0.05, volume_db, "SFX_BATTLE")
		"guard", "guard_block", "combat_guard_clang":
			return play_sfx("combat_guard_clang", 0.03, volume_db, "SFX_BATTLE")
		"parry", "perfect_guard", "combat_perfect_parry":
			return play_sfx("combat_perfect_parry", 0.0, volume_db + 0.6, "SFX_BATTLE")
		"beam_clash":
			return play_sfx("beam_clash", 0.01, volume_db + 0.5, "SFX_BATTLE")
		"primal", "primal_awaken", "primal_awakening", "combat_primal_awaken":
			return play_sfx("combat_primal_awaken", 0.0, volume_db + 0.5, "SFX_BATTLE")
		"faint", "faint_drop":
			return play_sfx("faint_drop", 0.0, volume_db, "SFX_BATTLE")
		_:
			return play_sfx(key, 0.02, volume_db, "SFX_BATTLE")


func play_battle_move_sfx(element_type: String, volume_db: float = -2.0) -> AudioStreamPlayer:
	## Deterministic Move-Type-mapped launch cue on SFX_BATTLE (never randomized across wrong types!).
	var elem := element_type.strip_edges().to_lower()
	match elem:
		"fire", "dragon":
			return play_sfx("orb_throw", 0.01, volume_db, "SFX_BATTLE")
		"water", "ice":
			return play_sfx("orb_pop", 0.01, volume_db, "SFX_BATTLE")
		"grass", "bug", "poison":
			return play_sfx("grass_rustle", 0.01, volume_db + 1.0, "SFX_BATTLE")
		"electric", "psychic", "primal":
			return play_sfx("sonic_ring", 0.01, volume_db, "SFX_BATTLE")
		"rock", "ground", "steel", "fighting":
			return play_sfx("wall_bump", 0.01, volume_db + 1.0, "SFX_BATTLE")
		_:
			return play_sfx("hit", 0.01, volume_db - 1.0, "SFX_BATTLE")


func play_hit_effectiveness_sfx(effectiveness: float, is_crit: bool = false, was_guarded: bool = false) -> AudioStreamPlayer:
	if was_guarded:
		return play_combat_sfx("guard_block")
	if is_crit:
		return play_combat_sfx("hit_crit")
	if effectiveness > 1.05:
		return play_combat_sfx("hit_super_effective")
	if effectiveness < 0.95:
		return play_combat_sfx("hit_not_very_effective")
	return play_combat_sfx("hit_normal")


func play_world_sfx(event_name: String, surface: String = "stone", volume_db: float = 0.0) -> AudioStreamPlayer:
	## Deterministic surface-aware Overworld SFX routed cleanly onto SFX_WORLD.
	var key := event_name.strip_edges().to_lower()
	match key:
		"footstep", "step":
			var surf := surface.strip_edges().to_lower()
			if surf == "grass":
				return play_sfx("grass_rustle", 0.03, volume_db - 8.0, "SFX_WORLD")
			elif surf == "wood":
				return play_sfx("wall_bump", 0.03, volume_db - 13.0, "SFX_WORLD")
			return play_sfx("wall_bump", 0.02, volume_db - 11.0, "SFX_WORLD")
		"door_open", "door_close", "door", "warp":
			return play_sfx("door_slide", 0.01, volume_db - 1.0, "SFX_WORLD")
		"wall_bump", "bump":
			return play_sfx("wall_bump", 0.01, volume_db - 1.5, "SFX_WORLD")
		"exclamation", "exclamation_alert", "sight":
			return play_sfx("exclamation_alert", 0.0, volume_db + 0.5, "SFX_WORLD")
		"berry_shake", "grass", "grass_rustle":
			return play_sfx("grass_rustle", 0.02, volume_db - 3.0, "SFX_WORLD")
		"water_pour", "berry_water":
			return play_sfx("orb_pop", 0.03, volume_db - 4.0, "SFX_WORLD")
		"berry_plant":
			return play_sfx("wall_bump", 0.02, volume_db - 5.0, "SFX_WORLD")
		"honey_slather", "honey_apply":
			return play_sfx("orb_pop", 0.02, volume_db - 3.5, "SFX_WORLD")
		"honey_shake", "honey_rustle":
			return play_sfx("grass_rustle", 0.04, volume_db - 2.5, "SFX_WORLD")
		"sap_drop":
			return play_sfx("item_get", 0.02, volume_db - 2.0, "SFX_WORLD")
		"blend_chime":
			return play_sfx("stat_up", 0.02, volume_db - 1.5, "SFX_UI")
		"shiny_chime", "shiny_spawn":
			return play_shiny_chime(volume_db)
		"shiny_twinkle":
			return play_shiny_twinkle(volume_db)
		"shaking_grass", "shaking_grass_rustle":
			return play_sfx("shaking_grass_rustle", 0.03, volume_db - 2.0, "SFX_WORLD")
		"fishing_cast":
			return play_sfx("orb_throw", 0.01, volume_db - 2.0, "SFX_WORLD")
		"fishing_bite":
			return play_sfx("exclamation_alert", 0.0, volume_db, "SFX_WORLD")
		"ledge_hop":
			return play_sfx("ledge_hop", 0.01, volume_db, "SFX_WORLD")
		_:
			return play_sfx(key, 0.01, volume_db, "SFX_WORLD")


func play_ui_sfx(event_name: String, volume_db: float = 0.0) -> AudioStreamPlayer:
	var key := event_name.strip_edges().to_lower()
	match key:
		"menu_open", "open":
			return play_sfx("menu_open", 0.0, volume_db - 1.0, "SFX_UI")
		"menu_close", "close":
			return play_sfx("menu_close", 0.0, volume_db - 1.0, "SFX_UI")
		"cursor", "ui_cursor", "hover", "ui_hover", "tick":
			return play_sfx("ui_cursor", 0.0, volume_db - 2.0, "SFX_UI")
		"confirm", "ui_confirm":
			return play_sfx("ui_confirm", 0.0, volume_db - 0.5, "SFX_UI")
		"cancel", "ui_cancel":
			return play_sfx("ui_cancel", 0.0, volume_db - 1.0, "SFX_UI")
		"tab", "ui_tab_switch", "tab_switch":
			return play_sfx("ui_tab_switch", 0.02, volume_db - 1.0, "SFX_UI")
		"dialogue", "dialogue_blip", "blip":
			return play_sfx("dialogue_blip", 0.02, volume_db - 6.0, "SFX_UI")
		"door", "warp", "door_slide":
			return play_world_sfx("door_open", "stone", volume_db)
		"grass", "grass_rustle":
			return play_world_sfx("grass_rustle", "grass", volume_db)
		"bump", "wall_bump":
			return play_world_sfx("wall_bump", "stone", volume_db)
		"bike_bell", "bicycle_bell", "bike":
			return play_sfx("bike_bell", 0.0, volume_db - 0.5, "SFX_UI")
		_:
			return play_sfx(key, 0.01, volume_db, "SFX_UI")


func enter_bicycle_bgm(fade_duration: float = 0.35) -> void:
	if not current_track_id.is_empty() and current_track_id != "bgm_bicycle" and not _is_battle_bgm_id(current_track_id):
		_pre_bike_bgm_track_id = current_track_id
		var active_deck := get_active_bgm_deck()
		if active_deck != null and active_deck.playing:
			_track_bookmarks[current_track_id] = active_deck.get_playback_position()
	current_scenario = "BICYCLE"
	play_bgm("bgm_bicycle", fade_duration, false)
	scenario_changed.emit("BICYCLE", "bgm_bicycle")


func exit_bicycle_bgm(fallback_track_id: String = "", fade_duration: float = 0.35) -> void:
	if current_track_id != "bgm_bicycle":
		return
	var target := _pre_bike_bgm_track_id
	if target.is_empty():
		target = fallback_track_id if not fallback_track_id.is_empty() else "basalt_haven"
	play_bgm(target, fade_duration, true)


func bookmark_overworld_bgm() -> String:
	var active_deck := get_active_bgm_deck()
	if not current_track_id.is_empty() and not _is_battle_bgm_id(current_track_id):
		_bookmarked_overworld_track_id = current_track_id
		if active_deck != null and active_deck.playing:
			_track_bookmarks[current_track_id] = active_deck.get_playback_position()
	return _bookmarked_overworld_track_id


func resume_overworld_bgm(fallback_track_id: String = "basalt_haven", fade_duration: float = DEFAULT_BGM_FADE_SEC) -> void:
	set_low_hp_alert(false)
	set_battle_intensity("normal")
	reset_triple_boss_audio_state()
	var target := _bookmarked_overworld_track_id if not _bookmarked_overworld_track_id.is_empty() else fallback_track_id
	play_bgm(target, fade_duration, true)


func fade_out_bgm(duration: float = 0.6) -> void:
	set_low_hp_alert(false)
	var active_deck := get_active_bgm_deck()
	if not current_track_id.is_empty() and active_deck != null and active_deck.playing:
		_track_bookmarks[current_track_id] = active_deck.get_playback_position()

	if is_instance_valid(_crossfade_tween):
		_crossfade_tween.kill()
	if is_instance_valid(_intensity_tween):
		_intensity_tween.kill()

	var dur := maxf(0.0, duration)
	if dur <= 0.01 or not is_inside_tree():
		_stop_all_bgm_immediate()
		bgm_faded_out.emit()
		return

	_crossfade_tween = create_tween()
	_crossfade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_crossfade_tween.set_parallel(true)
	for deck in [_bgm_deck_a, _bgm_deck_b, _bgm_intensity_layer]:
		if deck != null and deck.playing:
			_crossfade_tween.tween_property(deck, "volume_db", MUTE_DB, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_crossfade_tween.chain().tween_callback(func() -> void:
		_stop_all_bgm_immediate()
		bgm_faded_out.emit()
	)


func _stop_all_bgm_immediate() -> void:
	if is_instance_valid(_intensity_tween):
		_intensity_tween.kill()
	for deck in [_bgm_deck_a, _bgm_deck_b, _bgm_intensity_layer]:
		if deck != null:
			deck.stop()
			deck.stream_paused = false
			deck.volume_db = MUTE_DB
			deck.pitch_scale = 1.0
	current_track_id = ""
	_bgm_paused_for_jingle = false
	_low_hp_bgm_active = false
	low_hp_alert_active = false
	if current_intensity_mode != "normal":
		current_intensity_mode = "normal"
		battle_intensity_changed.emit("normal")


func _stop_intensity_layer_immediate() -> void:
	if is_instance_valid(_intensity_tween):
		_intensity_tween.kill()
	var was_low_hp_bgm := _low_hp_bgm_active
	_low_hp_bgm_active = false
	if _bgm_intensity_layer != null:
		_bgm_intensity_layer.stop()
		_bgm_intensity_layer.stream_paused = false
		_bgm_intensity_layer.volume_db = MUTE_DB
	var active_deck := get_active_bgm_deck()
	if active_deck != null:
		active_deck.pitch_scale = 1.0
		if was_low_hp_bgm and not _bgm_paused_for_jingle:
			active_deck.stream_paused = false
	if current_intensity_mode != "normal":
		current_intensity_mode = "normal"
		battle_intensity_changed.emit("normal")


# ==============================================================================
# 2. BW2-Style Final-Creature Intensity Shift
# ==============================================================================

func set_battle_intensity(mode: String) -> void:
	var clean_mode := "final_creature" if mode.strip_edges().to_lower() == "final_creature" else "normal"
	if clean_mode == current_intensity_mode:
		return

	current_intensity_mode = clean_mode
	var active_deck := get_active_bgm_deck()

	if is_instance_valid(_intensity_tween):
		_intensity_tween.kill()

	if clean_mode == "normal":
		if is_inside_tree():
			_intensity_tween = create_tween()
			_intensity_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			_intensity_tween.set_parallel(true)
			if active_deck != null:
				_intensity_tween.tween_property(active_deck, "pitch_scale", 1.0, 0.30)
			if _bgm_intensity_layer != null and _bgm_intensity_layer.playing:
				_intensity_tween.tween_property(_bgm_intensity_layer, "volume_db", MUTE_DB, 0.35)
				_intensity_tween.chain().tween_callback(func() -> void:
					if current_intensity_mode == "normal" and _bgm_intensity_layer != null:
						_bgm_intensity_layer.stop()
				)
		else:
			if active_deck != null:
				active_deck.pitch_scale = 1.0
			if _bgm_intensity_layer != null:
				_bgm_intensity_layer.stop()
				_bgm_intensity_layer.volume_db = MUTE_DB
		battle_intensity_changed.emit("normal")
		return

	# "final_creature": BW2 "Victory Is Right Before Your Eyes!" surge (cleanly supersedes low-HP BGM!)
	if _low_hp_bgm_active:
		set_low_hp_alert(false)
	play_sfx("intensity_stinger", 0.02, -2.0)

	# Priority 1: Auto-discovered bgm_warden_final or battle_final_creature on disk (BW2 Final Stand!)
	if discovered_bgm.has("bgm_warden_final"):
		current_scenario = "BATTLE_TRIAL_FINAL_MON"
		play_bgm("bgm_warden_final", DEFAULT_BGM_FADE_SEC, false)
		var d_final := get_active_bgm_deck()
		if d_final != null:
			d_final.pitch_scale = FINAL_CREATURE_PITCH_BOOST
		current_intensity_mode = "final_creature"
		scenario_changed.emit("BATTLE_TRIAL_FINAL_MON", "bgm_warden_final")
		battle_intensity_changed.emit("final_creature")
		return
	if discovered_bgm.has("battle_final_creature"):
		current_scenario = "BATTLE_TRIAL_FINAL_MON"
		play_bgm("battle_final_creature", DEFAULT_BGM_FADE_SEC, false)
		var d_final2 := get_active_bgm_deck()
		if d_final2 != null:
			d_final2.pitch_scale = FINAL_CREATURE_PITCH_BOOST
		current_intensity_mode = "final_creature"
		scenario_changed.emit("BATTLE_TRIAL_FINAL_MON", "battle_final_creature")
		battle_intensity_changed.emit("final_creature")
		return

	# Priority 2: Dedicated synchronized stem file if present on disk
	var stem_path := str(bgm_intensity_paths.get(current_track_id, ""))
	if not stem_path.is_empty():
		var stem_stream := _load_external_stream(stem_path)
		if stem_stream != null:
			_start_intensity_layer(stem_stream, active_deck.get_playback_position() if active_deck != null else 0.0, 1.0)
			battle_intensity_changed.emit("final_creature")
			return

	# Priority 3: Procedural pitch_scale 1.06 boost + synchronized energetic layer
	var fallback_layer := _get_or_build_procedural_bgm("battle_final_creature_layer")
	_start_intensity_layer(
		fallback_layer,
		active_deck.get_playback_position() if (active_deck != null and active_deck.playing) else 0.0,
		FINAL_CREATURE_PITCH_FALLBACK
	)
	if active_deck != null:
		if is_inside_tree():
			var p_tw := create_tween()
			p_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			p_tw.tween_property(active_deck, "pitch_scale", FINAL_CREATURE_PITCH_FALLBACK, 0.35).set_trans(Tween.TRANS_SINE)
		else:
			active_deck.pitch_scale = FINAL_CREATURE_PITCH_FALLBACK

	battle_intensity_changed.emit("final_creature")


func _start_intensity_layer(stream: AudioStream, sync_pos: float, pitch: float) -> void:
	if _bgm_intensity_layer == null or stream == null:
		return
	_bgm_intensity_layer.stream = stream
	_bgm_intensity_layer.pitch_scale = pitch
	_bgm_intensity_layer.volume_db = MUTE_DB
	_bgm_intensity_layer.play(maxf(0.0, sync_pos))

	if is_inside_tree():
		_intensity_tween = create_tween()
		_intensity_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_intensity_tween.tween_property(_bgm_intensity_layer, "volume_db", INTENSITY_LAYER_DB, 0.45).set_trans(Tween.TRANS_SINE)
	else:
		_bgm_intensity_layer.volume_db = INTENSITY_LAYER_DB


# ==============================================================================
# 3. Low-HP Alert Pulse, Pooled Classic SFX & Species Cries
# ==============================================================================

func set_low_hp_alert(active: bool) -> void:
	if low_hp_alert_active == active and (active or not _low_hp_bgm_active):
		return
	low_hp_alert_active = active
	_low_hp_timer = 0.05 if active else 0.0

	if is_instance_valid(_intensity_tween):
		_intensity_tween.kill()

	# Authentic Gen 5 BW2 Critical-HP BGM replacement:
	# When active (<25% HP) in normal battle mode, pause the main battle BGM deck and play
	# bgm_low_hp.ogg exclusively (no overlapping battle music or redundant double-beep!).
	if active and current_intensity_mode == "normal" and discovered_bgm.has("bgm_low_hp") and _bgm_intensity_layer != null:
		var low_stream := _resolve_bgm_stream("bgm_low_hp")
		if low_stream != null:
			low_stream = _ensure_bgm_looping(low_stream)
			_low_hp_bgm_active = true
			if is_instance_valid(_crossfade_tween):
				_crossfade_tween.kill()
			for deck in [_bgm_deck_a, _bgm_deck_b]:
				if is_instance_valid(deck) and deck.playing:
					deck.stream_paused = true
			if AnomalyAudioManager != null and is_instance_valid(AnomalyAudioManager._boss_bgm_player) and AnomalyAudioManager._boss_bgm_player.playing:
				AnomalyAudioManager._boss_bgm_player.stream_paused = true
			var target_low_db: float = DUCKED_BGM_DB if is_bgm_ducked else NORMAL_BGM_DB
			_bgm_intensity_layer.stream = low_stream
			_bgm_intensity_layer.pitch_scale = 1.0
			_bgm_intensity_layer.stream_paused = false
			_bgm_intensity_layer.volume_db = MUTE_DB if is_inside_tree() else target_low_db
			_bgm_intensity_layer.play(0.0)
			if _bgm_paused_for_jingle:
				_bgm_intensity_layer.stream_paused = true
			elif is_inside_tree():
				_intensity_tween = create_tween()
				_intensity_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
				_intensity_tween.tween_property(_bgm_intensity_layer, "volume_db", target_low_db, 0.22).set_trans(Tween.TRANS_SINE)
	elif not active and _low_hp_bgm_active:
		_low_hp_bgm_active = false
		if _bgm_intensity_layer != null:
			_bgm_intensity_layer.stop()
			_bgm_intensity_layer.stream_paused = false
			_bgm_intensity_layer.volume_db = MUTE_DB
		# Resume the paused battle BGM cleanly right where it left off!
		# Note: In Godot 4, AudioStreamPlayer.playing returns false while stream_paused == true,
		# so check stream_paused/stream instead of .playing before unpausing!
		if AnomalyAudioManager != null and is_instance_valid(AnomalyAudioManager._boss_bgm_player) and AnomalyAudioManager._boss_bgm_player.stream_paused and not _bgm_paused_for_jingle:
			AnomalyAudioManager._boss_bgm_player.stream_paused = false
		var active_deck := get_active_bgm_deck()
		if active_deck != null and active_deck.stream != null and (active_deck.stream_paused or active_deck.playing) and _is_battle_bgm_id(current_track_id) and not _bgm_paused_for_jingle:
			var resume_db: float = DUCKED_BGM_DB if is_bgm_ducked else NORMAL_BGM_DB
			active_deck.stream_paused = false
			if not active_deck.playing:
				active_deck.play(maxf(0.0, float(_track_bookmarks.get(current_track_id, 0.0))))
			if is_inside_tree():
				active_deck.volume_db = MUTE_DB
				_intensity_tween = create_tween()
				_intensity_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
				_intensity_tween.tween_property(active_deck, "volume_db", resume_db, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			else:
				active_deck.volume_db = resume_db
	elif not active and current_intensity_mode == "normal" and _bgm_intensity_layer != null and _bgm_intensity_layer.playing:
		_bgm_intensity_layer.stop()
		_bgm_intensity_layer.stream_paused = false
		_bgm_intensity_layer.volume_db = MUTE_DB

	low_hp_alert_changed.emit(low_hp_alert_active)


func _process(delta: float) -> void:
	# Auto-detect root SceneTree transitions when a scene changes without manually calling AudioManager
	if is_inside_tree() and get_tree() != null:
		var cs := get_tree().current_scene
		if is_instance_valid(cs):
			var sid := cs.get_instance_id()
			if sid != _last_observed_scene_id:
				_last_observed_scene_id = sid
				var spath := str(cs.scene_file_path).to_lower()
				if not spath.contains("qa_playthrough") and not spath.contains("visual_check") and not spath.contains("arena_battle") and not spath.contains("/tools/"):
					enter_scene_audio(cs, "", "", DEFAULT_BGM_FADE_SEC)

	if is_jingle_playing and (not is_instance_valid(_jingle_player) or not _jingle_player.playing):
		_on_jingle_finished()
	if _fanfare_duck_active:
		_fanfare_duck_timer -= delta
		if _fanfare_duck_timer <= 0.0:
			_fanfare_duck_active = false
			_restore_bgm_after_fanfare_duck()
	if _cry_duck_active:
		_cry_duck_timer -= delta
		if _cry_duck_timer <= 0.0:
			_cry_duck_active = false
			if not is_jingle_playing and not is_bgm_ducked:
				var act: AudioStreamPlayer = _bgm_intensity_layer if (_low_hp_bgm_active and _bgm_intensity_layer != null and _bgm_intensity_layer.playing) else get_active_bgm_deck()
				if act != null and act.playing and not act.stream_paused:
					if is_inside_tree():
						var tw := create_tween()
						tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
						tw.tween_property(act, "volume_db", NORMAL_BGM_DB, 0.25).set_trans(Tween.TRANS_SINE)
					else:
						act.volume_db = NORMAL_BGM_DB
	if not low_hp_alert_active or _low_hp_bgm_active or is_jingle_playing:
		return
	_low_hp_timer -= delta
	if _low_hp_timer <= 0.0:
		_low_hp_timer = LOW_HP_PULSE_INTERVAL_SEC
		var cue_id := "low_hp_beep" if discovered_sfx.has("low_hp_beep") else "low_hp_pulse"
		play_sfx(cue_id, 0.0, -10.0)


func get_sfx_stream(sfx_id: String) -> AudioStream:
	## Resolves a cached SFX AudioStream (ideal for spatial AudioStreamPlayer3D cues).
	var key := sfx_id.strip_edges().to_lower()
	return _resolve_sfx_stream(key)


func play_shiny_chime(volume_db: float = 0.0) -> AudioStreamPlayer:
	## Signature crystalline ascending Shiny Chime (battle reveal, Legendary Shiny & Let's Go! spawn).
	## Priority: user://custom_sfx/shiny_sparkle_chime.* -> res://assets/audio/sfx/shiny_sparkle_chime.* -> shiny_chime.
	var custom_stream := _resolve_user_custom_sfx_file("shiny_sparkle_chime")
	if custom_stream != null:
		return play_sfx_stream(custom_stream, 0.0, volume_db, "SFX_UI")
	for res_p: String in [
		"res://assets/audio/sfx/shiny_sparkle_chime.ogg",
		"res://assets/audio/sfx/shiny_sparkle_chime.wav",
		"res://assets/audio/sfx/shiny_sparkle_chime.mp3",
	]:
		if ResourceLoader.exists(res_p):
			var st := ResourceLoader.load(res_p) as AudioStream
			if st != null:
				return play_sfx_stream(st, 0.0, volume_db, "SFX_UI")
	return play_sfx("shiny_chime", 0.0, volume_db, "SFX_UI")


func play_shiny_twinkle(volume_db: float = -4.0) -> AudioStreamPlayer:
	## Soft rhythmic ambient sparkle twinkle played every 2.5s while an overworld Shiny stays active.
	return play_sfx("shiny_twinkle", 0.04, volume_db, "SFX_WORLD")


func _is_cue_debounced(cue_key: String) -> bool:
	var debounce_sec: float = 0.0
	var sfx_table: Dictionary = audio_cues_manifest.get("sfx", {}) as Dictionary
	if sfx_table.has(cue_key):
		var entry: Variant = sfx_table[cue_key]
		if entry is Dictionary:
			debounce_sec = float((entry as Dictionary).get("debounce_sec", 0.0))
	if debounce_sec <= 0.0 and UI_DEBOUNCED_CUES.has(cue_key):
		debounce_sec = UI_HOVER_DEBOUNCE_SEC
	if debounce_sec <= 0.0:
		return false
	var now_ms := Time.get_ticks_msec()
	var prev_ms := int(_cue_last_played_msec.get(cue_key, -999999))
	if (now_ms - prev_ms) < int(round(debounce_sec * 1000.0)):
		return true
	_cue_last_played_msec[cue_key] = now_ms
	return false


func get_cue_bus_from_manifest(cue_key: String, fallback_bus: String = "SFX") -> String:
	for sec in ["sfx", "ambient", "jingles", "bgm"]:
		var tbl: Variant = audio_cues_manifest.get(sec, null)
		if tbl is Dictionary and (tbl as Dictionary).has(cue_key):
			var entry: Variant = (tbl as Dictionary)[cue_key]
			if entry is Dictionary:
				var b := str((entry as Dictionary).get("bus", "")).strip_edges()
				if not b.is_empty():
					return b
	return fallback_bus


func get_cue_path_from_manifest(section: String, cue_key: String) -> String:
	var tbl: Variant = audio_cues_manifest.get(section, null)
	if tbl is Dictionary and (tbl as Dictionary).has(cue_key):
		var entry: Variant = (tbl as Dictionary)[cue_key]
		if entry is Dictionary:
			return str((entry as Dictionary).get("path", "")).strip_edges()
	return ""


func get_cue_meta_from_manifest(section: String, cue_key: String) -> Dictionary:
	var tbl: Variant = audio_cues_manifest.get(section, null)
	if tbl is Dictionary and (tbl as Dictionary).has(cue_key):
		var entry: Variant = (tbl as Dictionary)[cue_key]
		if entry is Dictionary:
			return entry as Dictionary
	return {}


func load_audio_cues_manifest(log_bindings: bool = false) -> Dictionary:
	audio_cues_manifest.clear()
	resolved_cue_bindings.clear()
	if not FileAccess.file_exists(AUDIO_CUES_MANIFEST_PATH):
		push_warning("[AudioManager] Missing audio cues manifest: %s" % AUDIO_CUES_MANIFEST_PATH)
		return resolved_cue_bindings
	var raw := FileAccess.get_file_as_string(AUDIO_CUES_MANIFEST_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		push_warning("[AudioManager] Invalid JSON in %s" % AUDIO_CUES_MANIFEST_PATH)
		return resolved_cue_bindings
	audio_cues_manifest = parsed as Dictionary

	var total_ok := 0
	var total_missing := 0
	var section_counts := {}
	for sec in ["bgm", "ambient", "sfx", "jingles"]:
		var tbl: Variant = audio_cues_manifest.get(sec, {})
		if not (tbl is Dictionary):
			continue
		var sec_resolved: Dictionary = {}
		var ok_n := 0
		for raw_k in (tbl as Dictionary).keys():
			var ck := str(raw_k).strip_edges().to_lower()
			var entry: Dictionary = (tbl as Dictionary)[raw_k] as Dictionary
			var p := str(entry.get("path", "")).strip_edges()
			var bus := str(entry.get("bus", "SFX")).strip_edges()
			var exists := (not p.is_empty()) and (ResourceLoader.exists(p) or FileAccess.file_exists(p))
			sec_resolved[ck] = { "path": p, "bus": bus, "exists": exists }
			if exists:
				ok_n += 1
				total_ok += 1
			else:
				total_missing += 1
		resolved_cue_bindings[sec] = sec_resolved
		section_counts[sec] = "%d/%d" % [ok_n, (tbl as Dictionary).size()]

	if log_bindings:
		print("[AUDIO CUES] Bound %d cues (%d missing) from %s | BGM=%s Ambient=%s SFX=%s Jingles=%s" % [
			total_ok,
			total_missing,
			AUDIO_CUES_MANIFEST_PATH,
			str(section_counts.get("bgm", "0/0")),
			str(section_counts.get("ambient", "0/0")),
			str(section_counts.get("sfx", "0/0")),
			str(section_counts.get("jingles", "0/0")),
		])
		for sec in ["bgm", "ambient", "sfx", "jingles"]:
			var sec_dict: Dictionary = resolved_cue_bindings.get(sec, {}) as Dictionary
			var pairs: PackedStringArray = PackedStringArray()
			for ck in sec_dict.keys():
				var info: Dictionary = sec_dict[ck] as Dictionary
				pairs.append("%s->%s[%s]" % [ck, str(info["path"]).get_file(), str(info["bus"])])
			print("[AUDIO CUES:%s] %s" % [sec.to_upper(), ", ".join(pairs)])
	return resolved_cue_bindings


func get_resolved_audio_cues() -> Dictionary:
	return resolved_cue_bindings.duplicate(true)


func get_audio_mix_health() -> Dictionary:
	## Audits live Godot AudioServer bus hierarchy, Master anti-clipping limiter, and cue bindings.
	var buses: Array[String] = []
	for bi in range(AudioServer.bus_count):
		buses.append(AudioServer.get_bus_name(bi))
	var master_idx := AudioServer.get_bus_index("Master")
	var has_limiter := false
	var ceiling_db := 0.0
	if master_idx >= 0:
		for ei in range(AudioServer.get_bus_effect_count(master_idx)):
			var fx := AudioServer.get_bus_effect(master_idx, ei)
			if fx is AudioEffectLimiter and AudioServer.is_bus_effect_enabled(master_idx, ei):
				has_limiter = true
				ceiling_db = (fx as AudioEffectLimiter).ceiling_db
				break
	return {
		"buses": buses,
		"bus_count": buses.size(),
		"master_limiter_active": has_limiter,
		"master_ceiling_db": ceiling_db,
		"discovered_cries": discovered_cries.size(),
		"discovered_fusion_cries": discovered_fusion_cries.size(),
	}


func play_sfx(sfx_or_stream: Variant, pitch_variance: float = 0.03, volume_db: float = 0.0, bus_name: String = "SFX") -> AudioStreamPlayer:
	if sfx_or_stream is AudioStream:
		return play_sfx_stream(sfx_or_stream as AudioStream, pitch_variance, volume_db, bus_name)
	var sfx_id: String = str(sfx_or_stream)
	if _sfx_pool.is_empty():
		_setup_sfx_pool()
	_setup_weather_ambient_players()
	var key := sfx_id.strip_edges().to_lower()
	if key == "ui_hover":
		key = "ui_cursor"
	if _is_cue_debounced(key):
		return null
	var stream := _resolve_sfx_stream(key)
	if stream == null:
		return null

	var player := _acquire_sfx_player()
	var meta := get_cue_meta_from_manifest("sfx", key)
	var resolved_bus := bus_name
	if resolved_bus == "SFX" or resolved_bus.is_empty():
		resolved_bus = get_cue_bus_from_manifest(key, "SFX")
	var target_bus := resolved_bus if AudioServer.get_bus_index(resolved_bus) >= 0 else "SFX"
	player.bus = StringName(target_bus)
	var pv := maxf(0.0, float(meta.get("pitch_jitter", pitch_variance)) if meta.has("pitch_jitter") and is_equal_approx(pitch_variance, 0.03) else pitch_variance)
	var base_db := float(meta.get("volume_db", SFX_BASE_DB)) if meta.has("volume_db") else SFX_BASE_DB
	player.stream = stream
	player.volume_db = clampf(base_db + volume_db, -36.0, 2.0)
	player.pitch_scale = clampf(1.0 + randf_range(-pv, pv), 0.5, 2.0)
	player.play()
	return player


func play_sfx_stream(stream: AudioStream, pitch_variance: float = 0.0, volume_db: float = 0.0, bus_name: String = "SFX") -> AudioStreamPlayer:
	## Plays a preloaded one-shot AudioStream (e.g., from OfficialAudioLoader) on the pooled SFX player.
	if stream == null:
		return null
	if _sfx_pool.is_empty():
		_setup_sfx_pool()
	_setup_weather_ambient_players()
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = false
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = false
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED
	var player := _acquire_sfx_player()
	var target_bus := bus_name if (not bus_name.is_empty() and AudioServer.get_bus_index(bus_name) >= 0) else "SFX"
	player.bus = StringName(target_bus)
	var pv := maxf(0.0, pitch_variance)
	player.stream = stream
	player.volume_db = clampf(SFX_BASE_DB + volume_db, -36.0, 2.0)
	player.pitch_scale = clampf(1.0 + randf_range(-pv, pv), 0.5, 2.0)
	player.play()
	return player


func play_catch_sfx(cue_id: String, pitch_scale_override: float = 1.0, volume_db: float = 0.0) -> AudioStreamPlayer:
	## Plays one of the 7 B2W2 catch SFX cues from res://assets/audio/sfx/catch/ on SFX_BATTLE
	## with deterministic pitch control (ideal for bounce pitch/volume decay & crisp shake timing).
	if _sfx_pool.is_empty():
		_setup_sfx_pool()
	_setup_weather_ambient_players()
	var key := cue_id.strip_edges().to_lower()
	if key == "catch_fanfare":
		return play_catch_fanfare()
	var stream := _resolve_sfx_stream(key)
	if stream == null:
		return null
	var player := _acquire_sfx_player()
	var meta := get_cue_meta_from_manifest("sfx", key)
	var target_bus := "SFX_BATTLE" if AudioServer.get_bus_index("SFX_BATTLE") >= 0 else "SFX"
	player.bus = StringName(target_bus)
	var base_db := float(meta.get("volume_db", SFX_BASE_DB)) if meta.has("volume_db") else SFX_BASE_DB
	player.stream = stream
	player.volume_db = clampf(base_db + volume_db, -36.0, 2.0)
	player.pitch_scale = clampf(pitch_scale_override, 0.5, 2.0)
	player.play()
	last_catch_sfx_cues.append(key)
	if last_catch_sfx_cues.size() > 32:
		last_catch_sfx_cues.pop_front()
	return player


func start_exp_bar_sfx(pitch_scale: float = 1.0) -> AudioStreamPlayer:
	## Plays the exact Gen 5 Black/White rising EXP-bar fill sweep (`pif_bw_exp.wav`) cleanly
	## while party EXP bars animate, gently ducking looping victory music until stop_exp_bar_sfx().
	if _exp_bar_player == null:
		_setup_jingle_player()
	var stream := _resolve_sfx_stream("pkmn_exp_gain")
	if stream == null or not is_instance_valid(_exp_bar_player):
		return null
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED and not wav.data.is_empty():
			var bps: int = 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
			var ch: int = 2 if wav.stereo else 1
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(wav.data.size() / maxi(1, bps * ch))
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_exp_bar_player.stop()
	_exp_bar_player.bus = &"SFX_UI" if AudioServer.get_bus_index("SFX_UI") >= 0 else &"SFX"
	_exp_bar_player.stream = stream
	_exp_bar_player.volume_db = -2.5
	_exp_bar_player.pitch_scale = clampf(pitch_scale, 0.8, 1.35)
	_exp_bar_player.play()
	if is_instance_valid(_jingle_player) and _jingle_player.playing and active_jingle_id.begins_with("victory_"):
		if is_inside_tree():
			if is_instance_valid(_overlay_duck_tween):
				_overlay_duck_tween.kill()
			_overlay_duck_tween = create_tween()
			_overlay_duck_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			_overlay_duck_tween.tween_property(_jingle_player, "volume_db", JINGLE_BASE_DB - 3.0, 0.10).set_trans(Tween.TRANS_SINE)
		else:
			_jingle_player.volume_db = JINGLE_BASE_DB - 3.0
	return _exp_bar_player


func stop_exp_bar_sfx() -> void:
	if is_instance_valid(_exp_bar_player) and _exp_bar_player.playing:
		_exp_bar_player.stop()
	if is_instance_valid(_jingle_player) and _jingle_player.playing and active_jingle_id.begins_with("victory_") and (not is_instance_valid(_overlay_jingle_player) or not _overlay_jingle_player.playing):
		if is_inside_tree():
			if is_instance_valid(_overlay_duck_tween):
				_overlay_duck_tween.kill()
			_overlay_duck_tween = create_tween()
			_overlay_duck_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			_overlay_duck_tween.tween_property(_jingle_player, "volume_db", JINGLE_BASE_DB, 0.20).set_trans(Tween.TRANS_SINE)
		else:
			_jingle_player.volume_db = JINGLE_BASE_DB


func play_exp_full_ding() -> AudioStreamPlayer:
	## Exact Pokémon EXP-bar-full ding (`pif_expfull.wav`) right before the Level-Up fanfare!
	stop_exp_bar_sfx()
	return play_sfx("pkmn_exp_full", 0.0, -1.0, "SFX_UI")


func play_dialog_advance_sfx() -> AudioStreamPlayer:
	## Exact Pokémon battle dialogue-box A-button advance blip (`pif_gui_sel_decision.ogg`).
	return play_sfx("pkmn_dialog_advance", 0.0, -2.0, "SFX_UI")


func play_reward_chime() -> AudioStreamPlayer:
	## Exact Pokémon prize-money / move-learned / item-received chime (`pif_itemlevel.wav`).
	return play_sfx("pkmn_item_level", 0.0, -1.5, "SFX_UI")


func play_catch_fanfare(follow_with_victory_id: String = "victory_wild") -> AudioStreamPlayer:
	## Plays catch_fanfare.ogg while pausing battle BGM, then automatically segues into the
	## official looping Pokémon Victory theme (`victory_wild`) while the player reads catch rewards!
	last_catch_sfx_cues.append("catch_fanfare")
	if last_catch_sfx_cues.size() > 32:
		last_catch_sfx_cues.pop_front()
	var player := play_jingle("catch_fanfare")
	_queued_post_catch_victory_id = follow_with_victory_id.strip_edges().to_lower()
	return player


func clear_catch_sfx_log() -> void:
	last_catch_sfx_cues.clear()


func play_route_fanfare(volume_db: float = -1.0) -> AudioStreamPlayer:
	## Gentle, upbeat Route 1 landmark transition chime when stepping through the Triassic Archway.
	last_route_fanfare_cue = SFX_ROUTE_FANFARE
	var sp := play_sfx(SFX_ROUTE_FANFARE, 0.0, volume_db, "SFX_UI")
	if sp == null:
		sp = play_sfx("conduit_arrive", 0.0, volume_db - 1.5, "SFX_UI")
	return sp


func _load_pokemon_cry_dex_manifest() -> void:
	_cry_dex_to_species.clear()
	if not FileAccess.file_exists(POKEMON_CRIES_MANIFEST):
		return
	var raw_txt := FileAccess.get_file_as_string(POKEMON_CRIES_MANIFEST)
	if raw_txt.strip_edges().is_empty():
		return
	var parsed: Variant = JSON.parse_string(raw_txt)
	if parsed is Dictionary:
		var dmap: Variant = (parsed as Dictionary).get("dex_to_species", {})
		if dmap is Dictionary:
			for k in (dmap as Dictionary).keys():
				_cry_dex_to_species[str(k).strip_edges()] = str((dmap as Dictionary)[k]).strip_edges().to_lower()


const CANON_LEGENDARY_DEX_IDS: Dictionary = {
	"articuno": 144, "zapdos": 145, "moltres": 146, "mewtwo": 150, "mew": 151,
	"articuno_galar": 10169, "zapdos_galar": 10170, "moltres_galar": 10171,
	"galarian_articuno": 10169, "galarian_zapdos": 10170, "galarian_moltres": 10171,
	"shadow_lugia": 249, "shadow_ho_oh": 250, "apex_shadow_ho_oh": 250,
	"primal_dialga": 483, "armored_mewtwo": 150, "crystal_onix": 95,
	"raikou": 243, "entei": 244, "suicune": 245, "lugia": 249, "ho_oh": 250, "celebi": 251,
	"regirock": 377, "regice": 378, "registeel": 379, "latias": 380, "latios": 381,
	"kyogre": 382, "groudon": 383, "rayquaza": 384, "jirachi": 385, "deoxys": 386, "rotom": 479,
	"uxie": 480, "mesprit": 481, "azelf": 482, "dialga": 483, "palkia": 484,
	"heatran": 485, "regigigas": 486, "giratina": 487, "cresselia": 488, "phione": 489, "manaphy": 490, "darkrai": 491,
	"shaymin": 492, "arceus": 493, "victini": 494, "volcarona": 637, "cobalion": 638, "terrakion": 639,
	"virizion": 640, "tornadus": 641, "thundurus": 642, "reshiram": 643, "zekrom": 644,
	"landorus": 645, "kyurem": 646, "keldeo": 647, "meloetta": 648, "genesect": 649,
	"xerneas": 716, "yveltal": 717, "zygarde": 718, "diancie": 719, "hoopa": 720, "volcanion": 721,
	"type_null": 772, "silvally": 773,
	"tapu_koko": 785, "tapu_lele": 786, "tapu_bulu": 787, "tapu_fini": 788,
	"cosmog": 789, "cosmoem": 790, "solgaleo": 791, "lunala": 792,
	"nihilego": 793, "buzzwole": 794, "pheromosa": 795, "xurkitree": 796,
	"celesteela": 797, "kartana": 798, "guzzlord": 799, "necrozma": 800, "magearna": 801,
	"marshadow": 802, "poipole": 803, "naganadel": 804, "stakataka": 805, "blacephalon": 806, "zeraora": 807,
	"meltan": 808, "melmetal": 809,
	"zacian": 888, "zamazenta": 889, "eternatus": 890, "kubfu": 891, "urshifu": 892, "zarude": 893,
	"regieleki": 894, "regidrago": 895, "glastrier": 896, "spectrier": 897, "calyrex": 898,
	"enamorus": 905,
	"wo_chien": 1001, "chien_pao": 1002, "ting_lu": 1003, "chi_yu": 1004,
	"koraidon": 1007, "miraidon": 1008, "walking_wake": 1009, "iron_leaves": 1010,
	"okidogi": 1014, "munkidori": 1015, "fezandipiti": 1016, "ogerpon": 1017,
	"gouging_fire": 1020, "raging_bolt": 1021, "iron_boulder": 1022, "iron_crown": 1023,
	"terapagos": 1024, "pecharunt": 1025,
}


func get_dex_id_for_cry(species_or_dex: Variant) -> int:
	if species_or_dex is int:
		return int(species_or_dex)
	var clean := str(species_or_dex).strip_edges().to_lower()
	if clean.begins_with("cry_"):
		clean = clean.substr(4)
	if clean.is_valid_int():
		return int(clean)
	if CANON_LEGENDARY_DEX_IDS.has(clean):
		return int(CANON_LEGENDARY_DEX_IDS[clean])
	var pd_id := PortedDexLoader.get_dex_id_for_species(clean)
	if pd_id > 0:
		return pd_id
	for k in _cry_dex_to_species.keys():
		if str(_cry_dex_to_species[k]) == clean and str(k).is_valid_int():
			return int(str(k))
	return 0


func _resolve_user_custom_sfx_file(base_name: String) -> AudioStream:
	var norm := base_name.strip_edges().to_lower()
	if norm.is_empty():
		return null
	var dirs: Array[String] = ["user://custom_sfx"]
	var exe_dir := OS.get_executable_path().get_base_dir()
	if not exe_dir.is_empty():
		dirs.append(exe_dir.path_join("custom_sfx"))
	for d in dirs:
		for ext in ["ogg", "wav", "mp3"]:
			var fp := d.path_join("%s.%s" % [norm, ext])
			if FileAccess.file_exists(fp):
				var st := OfficialAudioLoaderScript._load_external_audio(fp, "." + ext, false)
				if st != null:
					return st
	return null


const FORM_CRY_STEM_MAP: Dictionary = {
	"necrozma_dusk_mane": "cry_800_dusk",
	"800_dusk": "cry_800_dusk",
	"cry_800_dusk": "cry_800_dusk",
	"10155": "cry_800_dusk",
	"necrozma_dawn_wings": "cry_800_dawn",
	"800_dawn": "cry_800_dawn",
	"cry_800_dawn": "cry_800_dawn",
	"10156": "cry_800_dawn",
	"necrozma_ultra": "cry_800_ultra",
	"800_ultra": "cry_800_ultra",
	"cry_800_ultra": "cry_800_ultra",
	"10157": "cry_800_ultra",
	"articuno_galar": "cry_144_galar",
	"144_galar": "cry_144_galar",
	"cry_144_galar": "cry_144_galar",
	"10169": "cry_144_galar",
	"zapdos_galar": "cry_145_galar",
	"145_galar": "cry_145_galar",
	"cry_145_galar": "cry_145_galar",
	"10170": "cry_145_galar",
	"moltres_galar": "cry_146_galar",
	"146_galar": "cry_146_galar",
	"cry_146_galar": "cry_146_galar",
	"10171": "cry_146_galar",
	"urshifu_rapid_strike": "cry_892_rapid",
	"crystal_onix": "onix",
	"primal_dialga": "cry_483",
	"armored_mewtwo": "cry_150",
	"shadow_lugia": "cry_249",
	"shadow_ho_oh": "cry_250",
	"apex_shadow_ho_oh": "cry_250",
	"892_rapid": "cry_892_rapid",
	"cry_892_rapid": "cry_892_rapid",
	"10191": "cry_892_rapid",
	# Wave 5 Major Alternate, Primal, Origin & Fusion Forms
	"giratina_origin": "cry_487_origin",
	"487_origin": "cry_487_origin",
	"cry_487_origin": "cry_487_origin",
	"10007": "cry_487_origin",
	"kyurem_black": "cry_646_black",
	"646_black": "cry_646_black",
	"cry_646_black": "cry_646_black",
	"10022": "cry_646_black",
	"kyurem_white": "cry_646_white",
	"646_white": "cry_646_white",
	"cry_646_white": "cry_646_white",
	"10023": "cry_646_white",
	"kyogre_primal": "cry_382_primal",
	"382_primal": "cry_382_primal",
	"cry_382_primal": "cry_382_primal",
	"10077": "cry_382_primal",
	"groudon_primal": "cry_383_primal",
	"383_primal": "cry_383_primal",
	"cry_383_primal": "cry_383_primal",
	"10078": "cry_383_primal",
	"hoopa_unbound": "cry_720_unbound",
	"720_unbound": "cry_720_unbound",
	"cry_720_unbound": "cry_720_unbound",
	"10086": "cry_720_unbound",
	"zygarde_complete": "cry_718_complete",
	"718_complete": "cry_718_complete",
	"cry_718_complete": "cry_718_complete",
	"10120": "cry_718_complete",
	"calyrex_ice": "cry_898_ice",
	"898_ice": "cry_898_ice",
	"cry_898_ice": "cry_898_ice",
	"10193": "cry_898_ice",
	"calyrex_shadow": "cry_898_shadow",
	"898_shadow": "cry_898_shadow",
	"cry_898_shadow": "cry_898_shadow",
	"10194": "cry_898_shadow",
	"dialga_origin": "cry_483_origin",
	"483_origin": "cry_483_origin",
	"cry_483_origin": "cry_483_origin",
	"10245": "cry_483_origin",
	"palkia_origin": "cry_484_origin",
	"484_origin": "cry_484_origin",
	"cry_484_origin": "cry_484_origin",
	"10246": "cry_484_origin",
}


func get_form_cry_stem(raw_key: String) -> String:
	var k := raw_key.strip_edges().to_lower()
	if FORM_CRY_STEM_MAP.has(k):
		return str(FORM_CRY_STEM_MAP[k])
	return ""


func _resolve_cry_lookup_key(raw_id: String) -> String:
	var key := raw_id.strip_edges().to_lower()
	if key.is_empty():
		return ""
	var form_stem := get_form_cry_stem(key)
	if not form_stem.is_empty():
		if discovered_cries.has(form_stem):
			return form_stem
		if discovered_cries.has(key):
			return key
		return form_stem
	if discovered_cries.has(key):
		return key
	if MESOZOIC_REAL_CRY_MAP.has(key):
		var mapped_meso := str(MESOZOIC_REAL_CRY_MAP[key]).strip_edges().to_lower()
		if not mapped_meso.is_empty() and discovered_cries.has(mapped_meso):
			return mapped_meso
	if key.is_valid_int():
		var cry_pref := "cry_%d" % int(key)
		if discovered_cries.has(cry_pref):
			return cry_pref
		if _cry_dex_to_species.has(key):
			var mapped := str(_cry_dex_to_species[key])
			if discovered_cries.has(mapped):
				return mapped
		var dex_sp := PortedDexLoader.get_species_id_for_dex(int(key))
		if not dex_sp.is_empty() and discovered_cries.has(dex_sp):
			return dex_sp
	var dex_for_slug := get_dex_id_for_cry(key)
	if dex_for_slug > 0:
		var cry_pref2 := "cry_%d" % dex_for_slug
		if discovered_cries.has(cry_pref2):
			return cry_pref2
		var dex_str := str(dex_for_slug)
		if discovered_cries.has(dex_str):
			return dex_str
	return key


func has_cry(species_id: String) -> bool:
	return has_playable_cry(species_id)


func has_playable_cry(species_id: String) -> bool:
	## Returns true if species_id (or national_dex_id) resolves to a real on-disk audio cry file (.ogg/.wav/.mp3).
	var key := species_id.strip_edges().to_lower()
	if key.is_empty():
		return false
	if key.contains("."):
		var parts := key.split(".", false)
		for pt in parts:
			var rpt := _resolve_cry_lookup_key(pt)
			if not discovered_cries.has(rpt):
				return false
		return not parts.is_empty()
	var rkey := _resolve_cry_lookup_key(key)
	return discovered_cries.has(rkey)


func play_faint_cry(creature_dict_or_id: Variant) -> AudioStreamPlayer:
	# Use a dedicated voice so the falloff can never stop a recycled SFX pool channel.
	var key := str(creature_dict_or_id)
	if creature_dict_or_id is Dictionary:
		var mon: Dictionary = creature_dict_or_id
		var form := str(mon.get("current_form_id", ""))
		key = form if not form.is_empty() and has_cry(form) else str(mon.get("species_id", ""))
	key = key.get_slice(".", 0)
	var stream := _resolve_cry_stream(key)
	if stream == null:
		return null
	var voice := AudioStreamPlayer.new()
	voice.bus = &"SFX_CRY" if AudioServer.get_bus_index("SFX_CRY") >= 0 else &"SFX"
	voice.stream = stream
	voice.pitch_scale = CRY_PITCH_FAINT
	voice.volume_db = CRY_BASE_DB - 2.0
	add_child(voice)
	voice.play()
	var fall := voice.create_tween().set_ignore_time_scale(true)
	fall.tween_property(voice, "pitch_scale", 0.52, 0.39)
	fall.parallel().tween_property(voice, "volume_db", -46.0, 0.29).set_delay(0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_callback(voice.queue_free)
	var species: Array[String] = [key]
	cry_played.emit("faint", species)
	return voice


func play_cheerful_cry(creature_dict_or_id: Variant) -> AudioStreamPlayer:
	return play_cry(creature_dict_or_id, CRY_PITCH_CHEERFUL)


func play_cry(creature_dict_or_id: Variant, pitch_override: float = 1.0) -> AudioStreamPlayer:
	if _sfx_pool.is_empty():
		_setup_sfx_pool()
	_setup_weather_ambient_players()

	# 1. Creature Dictionary payload: auto-detect Triple Fusion vs 2-Part Fusion vs Base Species
	if creature_dict_or_id is Dictionary:
		var mon := creature_dict_or_id as Dictionary
		if bool(mon.get("is_triple_fused", false)):
			var raw_tri: Variant = mon.get("triple_species_ids", [])
			if raw_tri is Array and (raw_tri as Array).size() >= 3:
				return play_triple_fusion_cry(raw_tri as Array, pitch_override)
		if bool(mon.get("is_fused", false)):
			var h_id := str(mon.get("head_species_id", mon.get("head_id", ""))).strip_edges().to_lower()
			var b_id := str(mon.get("body_species_id", mon.get("body_id", ""))).strip_edges().to_lower()
			if not h_id.is_empty() and not b_id.is_empty():
				return play_fusion_cry(h_id, b_id, pitch_override)
		var form_id_d := str(mon.get("current_form_id", mon.get("form_id", ""))).strip_edges().to_lower()
		if not form_id_d.is_empty():
			var f_stem := get_form_cry_stem(form_id_d)
			if not f_stem.is_empty() or discovered_cries.has(form_id_d):
				return _play_base_cry(form_id_d, pitch_override)
		var base_sp := str(mon.get("species_id", "kindlony")).strip_edges().to_lower()
		var is_primal := bool(mon.get("is_primal_awakened", false)) or bool(mon.get("primal_awakened", false)) or str(mon.get("form_id", "")).to_lower().contains("primal")
		var is_apex := bool(mon.get("is_apex_wild", false)) or bool(mon.get("is_alpha", false)) or bool(mon.get("is_apex", false)) or str(mon.get("form_id", "")).to_lower().contains("apex")
		if is_primal and discovered_cries.has(base_sp + "_primal"):
			return _play_base_cry(base_sp + "_primal", pitch_override)
		if is_apex and discovered_cries.has(base_sp + "_apex"):
			return _play_base_cry(base_sp + "_apex", pitch_override)
		return _play_base_cry(base_sp, pitch_override)

	# 2. Integer National Dex ID (e.g. AudioManager.play_cry(384) -> res://assets/audio/cries/cry_384.ogg)
	if creature_dict_or_id is int:
		return _play_base_cry(str(int(creature_dict_or_id)), pitch_override)

	# 3. String ID: supports base ("pikachu"), dex ("384" / "cry_384"), 2-part ("charizard.blastoise"), or 3-part
	var raw_str := str(creature_dict_or_id).strip_edges().to_lower()
	if raw_str.contains("."):
		var parts := raw_str.split(".", false)
		if parts.size() >= 3:
			return play_triple_fusion_cry([parts[0], parts[1], parts[2]], pitch_override)
		if parts.size() == 2:
			return play_fusion_cry(parts[0], parts[1], pitch_override)

	return _play_base_cry(raw_str, pitch_override)


func _play_base_cry(species_id: String, pitch_override: float = 1.0) -> AudioStreamPlayer:
	var key := species_id.strip_edges().to_lower()
	if key.is_empty():
		key = "kindlony"
	var stream := _resolve_cry_stream(key)
	if stream == null:
		return null

	var p_val := clampf(pitch_override, 0.5, 2.0)
	if key.ends_with("_apex") or key.ends_with("_primal"):
		duck_bgm_for_fanfare(FANFARE_DUCK_DELTA_DB, FANFARE_DUCK_HOLD_SEC, FANFARE_DUCK_RESTORE_SEC)
	else:
		_duck_bgm_for_cry(0.75)
	var player := _acquire_sfx_player()
	player.bus = &"SFX_CRY" if AudioServer.get_bus_index("SFX_CRY") >= 0 else (&"Cries" if AudioServer.get_bus_index("Cries") >= 0 else &"SFX")
	player.stream = stream
	player.volume_db = CRY_BASE_DB
	player.pitch_scale = p_val
	player.play()

	var sp_arr: Array[String] = [key]
	var resolved_key := _resolve_cry_lookup_key(key)
	last_cry_info = {
		"mode": "base",
		"species": sp_arr,
		"bus": str(player.bus),
		"external": discovered_cries.has(resolved_key),
		"layers": [{ "species_id": resolved_key, "delay": 0.0, "pitch": p_val, "volume_db": CRY_BASE_DB }],
	}
	cry_played.emit("base", sp_arr)
	return player


func play_fusion_cry(head_id: String, body_id: String, pitch_override: float = 1.0) -> AudioStreamPlayer:
	if _sfx_pool.is_empty():
		_setup_sfx_pool()
	_setup_weather_ambient_players()
	var h_key := head_id.strip_edges().to_lower()
	var b_key := body_id.strip_edges().to_lower()
	if h_key.is_empty():
		h_key = "kindlony"
	if b_key.is_empty():
		return _play_base_cry(h_key, pitch_override)

	var h_pitch := clampf(FUSION_HEAD_PITCH * pitch_override, 0.5, 2.0)
	var b_pitch := clampf(FUSION_BODY_PITCH * pitch_override, 0.5, 2.0)
	var h_db := CRY_BASE_DB
	var b_db := CRY_BASE_DB + FUSION_BODY_BLEND_DB
	_duck_bgm_for_cry(0.85)

	# Prefer pre-blended DSP fusion cry in res://assets/audio/cries/fusions/<head>.<body>.ogg when cached!
	var fusion_key := "%s.%s" % [h_key, b_key]
	var blended_path: String = str(discovered_fusion_cries.get(fusion_key, ""))
	var used_blended_cache: bool = false
	var lead_player: AudioStreamPlayer = null
	if not blended_path.is_empty():
		var blended_stream := _load_external_stream(blended_path)
		if blended_stream != null:
			lead_player = _acquire_sfx_player()
			lead_player.bus = &"SFX_CRY" if AudioServer.get_bus_index("SFX_CRY") >= 0 else (&"Cries" if AudioServer.get_bus_index("Cries") >= 0 else &"SFX")
			lead_player.stream = blended_stream
			lead_player.volume_db = CRY_BASE_DB
			lead_player.pitch_scale = clampf(pitch_override, 0.5, 2.0)
			lead_player.play()
			used_blended_cache = true

	if not used_blended_cache:
		lead_player = _play_cry_voice(h_key, h_pitch, h_db)
		_schedule_cry_voice(b_key, b_pitch, b_db, FUSION_BODY_DELAY_SEC)

	var sp_arr: Array[String] = [h_key, b_key]
	last_cry_info = {
		"mode": "fusion_2",
		"species": sp_arr,
		"body_blend_db": FUSION_BODY_BLEND_DB,
		"blended_cache": used_blended_cache,
		"blended_file": blended_path if used_blended_cache else "",
		"layers": [
			{ "species_id": h_key, "delay": 0.0, "pitch": h_pitch, "volume_db": h_db },
			{ "species_id": b_key, "delay": FUSION_BODY_DELAY_SEC, "pitch": b_pitch, "volume_db": b_db },
		],
	}
	cry_played.emit("fusion_2", sp_arr)
	return lead_player


func play_triple_fusion_cry(species_ids: Array, pitch_override: float = 1.0) -> AudioStreamPlayer:
	if _sfx_pool.is_empty():
		_setup_sfx_pool()
	_setup_weather_ambient_players()
	var clean_ids: Array[String] = []
	for raw_id in species_ids:
		var sid := str(raw_id).strip_edges().to_lower()
		if not sid.is_empty():
			clean_ids.append(sid)
		if clean_ids.size() >= 3:
			break
	if clean_ids.is_empty():
		return _play_base_cry("kindlony", pitch_override)
	if clean_ids.size() == 1:
		return _play_base_cry(clean_ids[0], pitch_override)
	if clean_ids.size() == 2:
		return play_fusion_cry(clean_ids[0], clean_ids[1], pitch_override)

	var apex_db: float = CRY_BASE_DB + TRIPLE_APEX_DB_BOOST # +1.5 dB Apex presence
	_duck_bgm_for_cry(0.95)
	var lead_player: AudioStreamPlayer = null
	var layers_info: Array[Dictionary] = []

	for i in range(3):
		var sid := clean_ids[i]
		var delay_s: float = TRIPLE_CHORUS_DELAYS[i]
		var p_val: float = clampf(TRIPLE_CHORUS_PITCHES[i] * pitch_override, 0.5, 2.0)
		layers_info.append({ "species_id": sid, "delay": delay_s, "pitch": p_val, "volume_db": apex_db })
		if delay_s <= 0.001:
			lead_player = _play_cry_voice(sid, p_val, apex_db)
		else:
			_schedule_cry_voice(sid, p_val, apex_db, delay_s)

	last_cry_info = {
		"mode": "fusion_3",
		"species": clean_ids,
		"apex_db_boost": TRIPLE_APEX_DB_BOOST,
		"layers": layers_info,
	}
	cry_played.emit("fusion_3", clean_ids)
	return lead_player


func _play_cry_voice(species_id: String, pitch_val: float, vol_db: float) -> AudioStreamPlayer:
	var stream := _resolve_cry_stream(species_id)
	if stream == null:
		return null
	var player := _acquire_sfx_player()
	player.bus = &"SFX_CRY" if AudioServer.get_bus_index("SFX_CRY") >= 0 else (&"Cries" if AudioServer.get_bus_index("Cries") >= 0 else &"SFX")
	player.stream = stream
	player.volume_db = vol_db
	player.pitch_scale = clampf(pitch_val, 0.5, 2.0)
	player.play()
	return player


func _schedule_cry_voice(species_id: String, pitch_val: float, vol_db: float, delay_sec: float) -> void:
	if delay_sec <= 0.001 or not is_inside_tree() or get_tree() == null:
		_play_cry_voice(species_id, pitch_val, vol_db)
		return
	var timer := get_tree().create_timer(delay_sec, true, false, true)
	timer.timeout.connect(func() -> void:
		if is_inside_tree():
			_play_cry_voice(species_id, pitch_val, vol_db)
	, CONNECT_ONE_SHOT)


func _duck_bgm_for_cry(duration_sec: float = 0.75) -> void:
	if is_jingle_playing or is_bgm_ducked:
		return
	var act := get_active_bgm_deck()
	if act == null or not act.playing or act.stream_paused:
		return
	_cry_duck_active = true
	_cry_duck_timer = maxf(_cry_duck_timer, duration_sec)
	if is_inside_tree():
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(act, "volume_db", DUCKED_BGM_DB, 0.08).set_trans(Tween.TRANS_SINE)
	else:
		act.volume_db = DUCKED_BGM_DB


func _acquire_sfx_player() -> AudioStreamPlayer:
	var n := _sfx_pool.size()
	for i in range(n):
		var idx := (_sfx_cursor + i) % n
		var p := _sfx_pool[idx]
		if not p.playing:
			_sfx_cursor = (idx + 1) % n
			return p
	var chosen := _sfx_pool[_sfx_cursor % n]
	_sfx_cursor = (_sfx_cursor + 1) % n
	return chosen


# ==============================================================================
# 4. BGM Ducking for Classic Jingles (play_jingle)
# ==============================================================================

func _apply_jingle_loop_policy(stream: AudioStream, should_loop: bool) -> AudioStream:
	if stream == null:
		return null
	if should_loop:
		return _ensure_bgm_looping(stream)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = false
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = false
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED
	return stream


func _on_overlay_jingle_finished() -> void:
	if is_instance_valid(_overlay_duck_tween):
		_overlay_duck_tween.kill()
	if is_instance_valid(_jingle_player) and _jingle_player.playing:
		if is_inside_tree():
			_overlay_duck_tween = create_tween()
			_overlay_duck_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			_overlay_duck_tween.tween_property(_jingle_player, "volume_db", JINGLE_BASE_DB, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		else:
			_jingle_player.volume_db = JINGLE_BASE_DB


func play_jingle(jingle_id: String) -> AudioStreamPlayer:
	var key := jingle_id.strip_edges().to_lower()
	if key.is_empty():
		return null
	if key == "item_found" and not discovered_jingles.has("item_found"):
		key = "item_get"
	if _jingle_player == null:
		_setup_jingle_player()

	var stream := _resolve_jingle_stream(key)
	if stream == null:
		return null

	var is_victory_cue := key.begins_with("victory_")
	var is_catch_cue := key in ["catch_fanfare", "catch_success"]

	# If a Pokémon Victory Theme is currently playing, layer short celebratory chimes
	# (level_up, item_get, badge_get, evolution_complete) cleanly on _overlay_jingle_player
	# so they NEVER kill the victory music or accidentally un-pause the battle BGM!
	if is_jingle_playing and active_jingle_id.begins_with("victory_") and not is_victory_cue and not is_catch_cue and is_instance_valid(_overlay_jingle_player):
		_apply_jingle_loop_policy(stream, false)
		_overlay_jingle_player.stop()
		_overlay_jingle_player.stream = stream
		_overlay_jingle_player.volume_db = JINGLE_BASE_DB
		_overlay_jingle_player.pitch_scale = 1.0
		if is_instance_valid(_overlay_duck_tween):
			_overlay_duck_tween.kill()
		if is_instance_valid(_jingle_player) and _jingle_player.playing:
			if is_inside_tree():
				_overlay_duck_tween = create_tween()
				_overlay_duck_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
				_overlay_duck_tween.tween_property(_jingle_player, "volume_db", JINGLE_BASE_DB - 5.5, 0.12).set_trans(Tween.TRANS_SINE)
			else:
				_jingle_player.volume_db = JINGLE_BASE_DB - 5.5
		_overlay_jingle_player.play()
		jingle_started.emit(key)
		return _overlay_jingle_player

	if is_victory_cue or is_catch_cue:
		if not is_catch_cue:
			_queued_post_catch_victory_id = ""
		if AnomalyAudioManager != null and AnomalyAudioManager.has_method("stop_anomaly_boss_bgm"):
			AnomalyAudioManager.stop_anomaly_boss_bgm()
		elif AnomalyAudioManager != null and AnomalyAudioManager.has_method("stop_boss_bgm"):
			AnomalyAudioManager.stop_boss_bgm()

	var should_pause_bgm: bool = PAUSE_BGM_JINGLES.has(key) or is_victory_cue or is_catch_cue
	active_jingle_id = key
	is_jingle_playing = true
	_duck_bgm_for_jingle(should_pause_bgm)

	_apply_jingle_loop_policy(stream, is_victory_cue)
	_jingle_player.stop()
	_jingle_player.bus = &"BGM" if (is_victory_cue and AudioServer.get_bus_index("BGM") >= 0) else &"SFX"
	_jingle_player.stream = stream
	_jingle_player.volume_db = JINGLE_BASE_DB
	_jingle_player.pitch_scale = 1.0
	_jingle_player.play()

	jingle_started.emit(key)
	return _jingle_player


func _duck_bgm_for_jingle(pause_bgm: bool) -> void:
	is_bgm_ducked = true
	if is_instance_valid(_duck_tween):
		_duck_tween.kill()

	var active_deck := get_active_bgm_deck()
	if pause_bgm:
		_bgm_paused_for_jingle = true
		for deck in [_bgm_deck_a, _bgm_deck_b]:
			if is_instance_valid(deck) and deck.playing:
				deck.volume_db = DUCKED_BGM_DB
				deck.stream_paused = true
		if _bgm_intensity_layer != null and _bgm_intensity_layer.playing:
			_bgm_intensity_layer.stream_paused = true
		return

	_bgm_paused_for_jingle = false
	if active_deck != null:
		active_deck.stream_paused = false
	if _bgm_intensity_layer != null:
		_bgm_intensity_layer.stream_paused = false
	if is_inside_tree() and active_deck != null and active_deck.playing:
		_duck_tween = create_tween()
		_duck_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_duck_tween.tween_property(active_deck, "volume_db", DUCKED_BGM_DB, 0.14).set_trans(Tween.TRANS_SINE)
	elif active_deck != null:
		active_deck.volume_db = DUCKED_BGM_DB


func _on_jingle_finished() -> void:
	var finished_id := active_jingle_id
	if finished_id in ["catch_fanfare", "catch_success"] and not _queued_post_catch_victory_id.is_empty():
		var next_victory := _queued_post_catch_victory_id
		_queued_post_catch_victory_id = ""
		is_jingle_playing = false
		active_jingle_id = ""
		if not finished_id.is_empty():
			jingle_finished.emit(finished_id)
		# Seamlessly segue from Pokémon Catch Fanfare into the looping Pokémon Victory theme!
		play_jingle(next_victory)
		return
	is_jingle_playing = false
	active_jingle_id = ""
	_restore_bgm_after_jingle()
	if not finished_id.is_empty():
		jingle_finished.emit(finished_id)


func _restore_bgm_after_jingle() -> void:
	is_bgm_ducked = false
	var was_paused := _bgm_paused_for_jingle
	_bgm_paused_for_jingle = false

	if is_instance_valid(_duck_tween):
		_duck_tween.kill()

	var active_deck := get_active_bgm_deck()
	if was_paused:
		if _low_hp_bgm_active:
			if _bgm_intensity_layer != null:
				_bgm_intensity_layer.stream_paused = false
		else:
			if active_deck != null:
				active_deck.stream_paused = false
			if _bgm_intensity_layer != null and current_intensity_mode != "normal":
				_bgm_intensity_layer.stream_paused = false

	var restore_deck: AudioStreamPlayer = _bgm_intensity_layer if _low_hp_bgm_active else active_deck
	if restore_deck != null and restore_deck.playing and not restore_deck.stream_paused:
		if is_inside_tree():
			_duck_tween = create_tween()
			_duck_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			_duck_tween.tween_property(restore_deck, "volume_db", NORMAL_BGM_DB, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		else:
			restore_deck.volume_db = NORMAL_BGM_DB


func get_zone_bgm_id(zone_or_scene_path: String) -> String:
	var scenario := resolve_scene_scenario(zone_or_scene_path, zone_or_scene_path, "")
	return get_scenario_bgm_id(scenario)


func _ensure_bgm_looping(stream: AudioStream) -> AudioStream:
	if stream == null:
		return null
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		if wav.loop_end <= 0 and not wav.data.is_empty():
			var bps: int = 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
			var ch: int = 2 if wav.stereo else 1
			wav.loop_begin = 0
			wav.loop_end = int(wav.data.size() / maxi(1, bps * ch))
	return stream


# ==============================================================================
# Priority Stream Resolution (Custom File -> Export Registry -> Procedural WAV)
# ==============================================================================

func _load_external_stream(res_path: String) -> AudioStream:
	if res_path.is_empty():
		return null
	if _loaded_stream_cache.has(res_path):
		return _loaded_stream_cache[res_path] as AudioStream

	# 1. Standard Godot ResourceLoader (handles imported .ogg/.wav/.mp3 in editor & exported PCK)
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is AudioStream:
			_loaded_stream_cache[res_path] = res
			return res as AudioStream

	# 2. Direct runtime drop-in loader (lets users drop unimported .wav/.ogg/.mp3 straight into assets/audio/)
	if FileAccess.file_exists(res_path):
		var ext := res_path.get_extension().to_lower()
		var direct: AudioStream = null
		if ext == "ogg":
			direct = AudioStreamOggVorbis.load_from_file(res_path)
		elif ext == "mp3":
			direct = AudioStreamMP3.load_from_file(res_path)
		elif ext == "wav":
			direct = AudioStreamWAV.load_from_file(res_path)
		if direct != null:
			_loaded_stream_cache[res_path] = direct
			return direct

	return null


func _apply_bgm_loop_policy(stream: AudioStream, track_id: String) -> AudioStream:
	if stream == null:
		return null
	var meta := get_cue_meta_from_manifest("bgm", track_id)
	var should_loop: bool = bool(meta.get("loop", true))
	if track_id == "opening_intro" or track_id == "bgm_opening_cinematic":
		should_loop = false
	if should_loop:
		return _ensure_bgm_looping(stream)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = false
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = false
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED
	return stream


func _resolve_bgm_stream(track_id: String) -> AudioStream:
	# Priority -2: Runtime drop-in override in user://custom_audio/bgm/ or user://custom_audio/legendaries/
	for sub: String in ["bgm", "legendaries"]:
		var user_bgm: AudioStream = OfficialAudioLoaderScript.load_user_override(sub, track_id)
		if user_bgm != null:
			_record_audio_resolution("bgm", track_id, true, OfficialAudioLoaderScript.resolve_user_override_path(sub, track_id))
			return _apply_bgm_loop_policy(user_bgm, track_id)
	# Priority -1: Authoritative res://data/audio_cues.json manifest binding
	var manifest_path := get_cue_path_from_manifest("bgm", track_id)
	if not manifest_path.is_empty():
		var m_stream := _load_external_stream(manifest_path)
		if m_stream != null:
			_record_audio_resolution("bgm", track_id, true, manifest_path)
			return _apply_bgm_loop_policy(m_stream, track_id)
	# Priority 0: Auto-discovered ported track in res://assets/audio/title/, excavation/, camp/, or legendaries/
	var themed_path := _find_themed_audio_path(track_id)
	if not themed_path.is_empty():
		var themed := _load_external_stream(themed_path)
		if themed != null:
			_record_audio_resolution("bgm", track_id, true, themed_path)
			return _apply_bgm_loop_policy(themed, track_id)
	# Priority 1: Auto-discovered file in res://assets/audio/bgm/
	if discovered_bgm.has(track_id):
		var p1 := str(discovered_bgm[track_id])
		var found := _load_external_stream(p1)
		if found != null:
			_record_audio_resolution("bgm", track_id, true, p1)
			return _apply_bgm_loop_policy(found, track_id)
	# Priority 2: Explicit exported bgm_track_paths override
	var ext_path := str(bgm_track_paths.get(track_id, ""))
	if not ext_path.is_empty():
		var loaded := _load_external_stream(ext_path)
		if loaded != null:
			_record_audio_resolution("bgm", track_id, true, ext_path)
			return _apply_bgm_loop_policy(loaded, track_id)
	# Priority 2.5: AssetSyncManager runtime-cached PIF BGM (user://cached_audio/bgm/)
	var sync_mgr_bgm := get_node_or_null("/root/AssetSyncManager")
	if is_instance_valid(sync_mgr_bgm) and sync_mgr_bgm.has_method("get_runtime_cached_bgm_stream"):
		var synced_bgm := sync_mgr_bgm.call("get_runtime_cached_bgm_stream", track_id) as AudioStream
		if synced_bgm != null:
			_record_audio_resolution("bgm", track_id, true, "user://cached_audio/bgm/" + track_id)
			return _apply_bgm_loop_policy(synced_bgm, track_id)
	# Priority 3: Log clear expected path warning for themed BGM cues + procedural synth fallback
	_warn_if_missing_themed_cue(track_id)
	_record_audio_resolution("bgm", track_id, false, "")
	return _apply_bgm_loop_policy(_get_or_build_procedural_bgm(track_id), track_id)


func _resolve_sfx_stream(sfx_id: String) -> AudioStream:
	# Priority -1: Runtime drop-in override in user://custom_audio/sfx/ or user://custom_audio/legendaries/
	for sub: String in ["sfx", "legendaries"]:
		var user_sfx: AudioStream = OfficialAudioLoaderScript.load_user_override(sub, sfx_id)
		if user_sfx != null:
			_record_audio_resolution("sfx", sfx_id, true, OfficialAudioLoaderScript.resolve_user_override_path(sub, sfx_id))
			return user_sfx
	# Priority 0: Runtime external override via AssetSyncManager (user://custom_sfx/ or <exe_dir>/custom_sfx/)
	var sync_mgr_sfx := get_node_or_null("/root/AssetSyncManager")
	if is_instance_valid(sync_mgr_sfx) and sync_mgr_sfx.has_method("get_runtime_custom_sfx_stream"):
		var custom_sfx := sync_mgr_sfx.call("get_runtime_custom_sfx_stream", sfx_id) as AudioStream
		if custom_sfx != null:
			_record_audio_resolution("sfx", sfx_id, true, "user://custom_sfx/" + sfx_id)
			return custom_sfx
	var manifest_path := get_cue_path_from_manifest("sfx", sfx_id)
	if manifest_path.is_empty():
		manifest_path = get_cue_path_from_manifest("ambient", sfx_id)
	if not manifest_path.is_empty():
		var m_stream := _load_external_stream(manifest_path)
		if m_stream != null:
			_record_audio_resolution("sfx", sfx_id, true, manifest_path)
			return m_stream
	var themed_path := _find_themed_audio_path(sfx_id)
	if not themed_path.is_empty():
		var themed := _load_external_stream(themed_path)
		if themed != null:
			_record_audio_resolution("sfx", sfx_id, true, themed_path)
			return themed
	if discovered_sfx.has(sfx_id):
		var p1 := str(discovered_sfx[sfx_id])
		var found := _load_external_stream(p1)
		if found != null:
			_record_audio_resolution("sfx", sfx_id, true, p1)
			return found
	var ext_path := str(sfx_paths.get(sfx_id, ""))
	if not ext_path.is_empty():
		var loaded := _load_external_stream(ext_path)
		if loaded != null:
			_record_audio_resolution("sfx", sfx_id, true, ext_path)
			return loaded
	_warn_if_missing_themed_cue(sfx_id)
	_record_audio_resolution("sfx", sfx_id, false, "")
	return _get_or_build_procedural_sfx(sfx_id)


func _resolve_jingle_stream(jingle_id: String) -> AudioStream:
	var user_jingle: AudioStream = OfficialAudioLoaderScript.load_user_override("jingles", jingle_id)
	if user_jingle != null:
		_record_audio_resolution("jingle", jingle_id, true, OfficialAudioLoaderScript.resolve_user_override_path("jingles", jingle_id))
		return user_jingle
	var manifest_path := get_cue_path_from_manifest("jingles", jingle_id)
	if not manifest_path.is_empty():
		var m_stream := _load_external_stream(manifest_path)
		if m_stream != null:
			_record_audio_resolution("jingle", jingle_id, true, manifest_path)
			return m_stream
	if discovered_jingles.has(jingle_id):
		var p1 := str(discovered_jingles[jingle_id])
		var found := _load_external_stream(p1)
		if found != null:
			_record_audio_resolution("jingle", jingle_id, true, p1)
			return found
	var ext_path := str(jingle_paths.get(jingle_id, ""))
	if not ext_path.is_empty():
		var loaded := _load_external_stream(ext_path)
		if loaded != null:
			_record_audio_resolution("jingle", jingle_id, true, ext_path)
			return loaded
	# Fallback to bundled ported Pokémon victory tracks in assets/audio/bgm/ before procedural synth
	if jingle_id == "victory_wild":
		var pif_w := _load_external_stream("res://assets/audio/bgm/pif_wild_victory.mp3")
		if pif_w != null:
			_record_audio_resolution("jingle", jingle_id, true, "res://assets/audio/bgm/pif_wild_victory.mp3")
			return pif_w
	elif jingle_id == "victory_trainer" or jingle_id == "victory_boss":
		var pif_t := _load_external_stream("res://assets/audio/bgm/pif_trainer_victory.mp3")
		if pif_t != null:
			_record_audio_resolution("jingle", jingle_id, true, "res://assets/audio/bgm/pif_trainer_victory.mp3")
			return pif_t
	_record_audio_resolution("jingle", jingle_id, false, "")
	return _get_or_build_procedural_jingle(jingle_id)


const MESOZOIC_REAL_CRY_MAP: Dictionary = {
	"kindlony": "charmander",
	"pyrodon": "tyrunt",
	"calderex": "charizard",
	"rexolith": "tyranitar",
	"finnyx": "totodile",
	"tidalyx": "feraligatr",
	"thalassor": "lapras",
	"spinosurge": "kyogre",
	"cycylo": "turtwig",
	"verdalo": "torterra",
	"ankylith": "shieldon",
	"tricerock": "rhyhorn",
	"velorix": "cranidos",
	"pteravolt": "aerodactyl",
	"voltaeryx": "zapdos",
	"cryodon": "kyurem",
	"glaciomast": "kyurem",
	"tarwraith": "kabutops",
	"solatitan": "groudon",
	"chicxulith": "rayquaza",
	"chronofossil": "zekrom",
	"ignition_fossil": "groudon",
	"conduit_fossil": "zekrom",
	"extinction_fossil": "rayquaza",
	"ottebble": "oshawott",
	"lutrickle": "dewott",
	"enhydrug": "lapras",
	"chonk_2_0": "snorlax",
	"crystal_onix": "onix",
	# Ambree & All 18 Prehistoric Eeveelutions -> Authentic Official Pokémon Cries
	"ambree": "eevee",
	"pyrobreon": "flareon",
	"maribreon": "vaporeon",
	"voltabreon": "jolteon",
	"florabreon": "leafeon",
	"cryobreon": "glaceon",
	"brawbreon": "hitmonlee",
	"venobreon": "nidoking",
	"terrabreon": "sandslash",
	"aerobreon": "pidgeot",
	"psibreon": "espeon",
	"chitinbreon": "scizor",
	"lithobreon": "rhydon",
	"spectbreon": "gengar",
	"dracobreon": "dragonite",
	"umbrabreon": "umbreon",
	"ferrobreon": "metagross",
	"sylphbreon": "sylveon",
	"primebreon": "arceus",
	# Operation Synapse: All 37 Tyranid Bio-Forms -> Matching Insectoid/Draconic/Psychic/Abyssal Cries
	"hormite": "venipede",
	"termite": "ariados",
	"genestealth": "kabutops",
	"ravenite": "excadrill",
	"gargoyl": "aerodactyl",
	"warriarch": "scizor",
	"lictoris": "gliscor",
	"zoanthrope": "alakazam",
	"biovore": "muk",
	"carnifex": "aggron",
	"trygore": "tyranitar",
	"tyrantifex": "garchomp",
	"swarmlord": "genesect",
	"hierotitan": "eternatus",
	"neurotyrant": "mewtwo",
	"screamer_killer": "heatran",
	"pyrovore": "magmortar",
	"broodlord": "darkrai",
	"exocrine": "volcarona",
	"haruspex": "guzzlord",
	"maleceptor": "deoxys",
	"psychophage": "chandelure",
	"old_one_eye": "steelix",
	"norn_emissary": "giratina",
	"norn_assimilator": "metagross",
	"ripper_swarm": "galvantula",
	"tyrant_guard": "armaldo",
	"parasite_of_mortrex": "yanmega",
	"venomthrope": "weezing",
	"tervigon": "scolipede",
	"mawloc": "hippowdon",
	"toxicrene": "drapion",
	"harpy": "pheromosa",
	"deathleaper": "dusknoir",
	"neurolictor": "mismagius",
	"winged_hive_tyrant": "salamence",
	"harridan": "rayquaza",
}


func _resolve_cry_stream(species_id: String) -> AudioStream:
	var raw_key := species_id.strip_edges().to_lower()
	var form_cry_stem := get_form_cry_stem(raw_key)
	var dex_num := get_dex_id_for_cry(raw_key)
	var cry_dex_key := form_cry_stem if not form_cry_stem.is_empty() else ("cry_%d" % dex_num if dex_num > 0 else "")

	# Priority 0A: Runtime custom_sfx drop-in override (user://custom_sfx/cry_<dex_id>.* or <species_id>.*)
	for cand_sfx: String in [cry_dex_key, raw_key]:
		if not cand_sfx.is_empty():
			var c_override := _resolve_user_custom_sfx_file(cand_sfx)
			if c_override != null:
				OfficialAudioLoaderScript._apply_loop(c_override, false)
				_record_audio_resolution("cry", species_id, true, "user://custom_sfx/" + cand_sfx)
				return c_override

	# Priority 0B: Runtime drop-in override in user://custom_audio/cries/
	for sub: String in ["cries", "cries/pokemon"]:
		for cand_u: String in [cry_dex_key, raw_key]:
			if cand_u.is_empty():
				continue
			var user_cry: AudioStream = OfficialAudioLoaderScript.load_user_override(sub, cand_u, false)
			if user_cry != null:
				OfficialAudioLoaderScript._apply_loop(user_cry, false)
				_record_audio_resolution("cry", species_id, true, OfficialAudioLoaderScript.resolve_user_override_path(sub, cand_u))
				return user_cry

	# Priority 1: Deterministic official synced cry res://assets/audio/cries/cry_<dex_id>[_<form>].ogg (loop=false enforced!)
	if not cry_dex_key.is_empty():
		var det_path := "%s/%s.ogg" % [CRIES_DIR, cry_dex_key]
		if ResourceLoader.exists(det_path) or FileAccess.file_exists(det_path):
			var det_stream := _load_external_stream(det_path)
			if det_stream != null:
				OfficialAudioLoaderScript._apply_loop(det_stream, false)
				_record_audio_resolution("cry", species_id, true, det_path)
				return det_stream

	var lookup_key := _resolve_cry_lookup_key(species_id)
	if discovered_cries.has(lookup_key):
		var p1 := str(discovered_cries[lookup_key])
		var found := _load_external_stream(p1)
		if found != null:
			OfficialAudioLoaderScript._apply_loop(found, false)
			_record_audio_resolution("cry", species_id, true, p1)
			return found
	# Priority 1.5: AssetSyncManager runtime-cached cries (user://cached_audio/cries/<id>.ogg)
	var sync_mgr_cry := get_node_or_null("/root/AssetSyncManager")
	if is_instance_valid(sync_mgr_cry) and sync_mgr_cry.has_method("get_cached_cry_stream"):
		var cached_cry := sync_mgr_cry.call("get_cached_cry_stream", lookup_key) as AudioStream
		if cached_cry != null:
			_record_audio_resolution("cry", species_id, true, "user://cached_audio/cries/" + lookup_key)
			return cached_cry
	# Original Mesozoic species use curated real prehistoric/starter Pokemon cries on disk
	if MESOZOIC_REAL_CRY_MAP.has(species_id):
		var mapped_id := str(MESOZOIC_REAL_CRY_MAP[species_id])
		if discovered_cries.has(mapped_id):
			var p2 := str(discovered_cries[mapped_id])
			var mapped_stream := _load_external_stream(p2)
			if mapped_stream != null:
				_record_audio_resolution("cry", species_id, true, p2)
				return mapped_stream
	_record_audio_resolution("cry", species_id, false, "")
	return _get_or_build_procedural_cry(species_id)


# ==============================================================================
# Procedural AudioStreamWAV Synthesizers (BGM, Classic SFX, Jingles, Species Cries)
# ==============================================================================

func _get_or_build_procedural_bgm(track_id: String) -> AudioStreamWAV:
	if _procedural_bgm_cache.has(track_id):
		return _procedural_bgm_cache[track_id] as AudioStreamWAV

	var notes: Array[float] = [261.63, 329.63, 392.00, 329.63]
	var note_dur: float = 0.36
	var amp: float = 0.14
	if track_id == "battle_final_creature_layer" or track_id == "bgm_warden_final" or track_id == "battle_final_creature":
		notes = [523.25, 659.25, 783.99, 1046.50, 783.99, 659.25]
		note_dur = 0.14
		amp = 0.18
	elif track_id == "bgm_champion_vex" or track_id == "battle_champion":
		notes = [293.66, 349.23, 440.00, 523.25, 440.00, 587.33]
		note_dur = 0.16
		amp = 0.17
	elif track_id.begins_with("battle_"):
		notes = [220.00, 261.63, 329.63, 293.66, 329.63, 392.00]
		note_dur = 0.20
		amp = 0.16
	elif track_id == "bgm_amber_arcade":
		notes = [392.00, 493.88, 587.33, 783.99, 659.25, 587.33, 493.88, 587.33]
		note_dur = 0.16
		amp = 0.15
	elif track_id == "hidden_grotto" or track_id == "valencius_lab":
		notes = [293.66, 349.23, 440.00, 523.25]
		note_dur = 0.42
		amp = 0.12

	var wav := _build_wav_sequence(notes, note_dur, amp, true)
	_procedural_bgm_cache[track_id] = wav
	return wav


func _get_or_build_procedural_sfx(sfx_id: String) -> AudioStreamWAV:
	if _procedural_sfx_cache.has(sfx_id):
		return _procedural_sfx_cache[sfx_id] as AudioStreamWAV

	var wav: AudioStreamWAV
	match sfx_id:
		# Classic UI & Overworld cues
		"ui_confirm":
			wav = _build_wav_custom([880.0, 1174.66], [0.032, 0.055], 0.30, false)
		"ui_cancel":
			wav = _build_wav_custom([523.25, 349.23], [0.035, 0.065], 0.28, false)
		"ui_cursor", "ui_select":
			wav = _build_wav_custom([740.0], [0.028], 0.24, false)
		"wall_bump":
			wav = _build_wav_custom([130.81, 98.0], [0.04, 0.05], 0.36, false)
		"door_slide":
			wav = _build_wav_custom([587.33, 880.0, 1174.66], [0.04, 0.045, 0.09], 0.30, false)
		"ledge_hop":
			wav = _build_wav_sweep(260.0, 580.0, 0.14, 0.30)
		"exclamation_alert":
			wav = _build_wav_custom([1046.50, 1567.98], [0.045, 0.13], 0.38, false)
		"pc_boot":
			wav = _build_wav_custom([440.0, 659.25, 880.0, 1318.51], [0.04, 0.04, 0.045, 0.12], 0.32, false)

		# Classic Battle & Capture cues
		"hit_normal", "hit":
			wav = _build_wav_custom([240.0, 146.83], [0.035, 0.075], 0.38, false)
		"hit_super_effective":
			wav = _build_wav_custom([523.25, 392.0, 196.0, 110.0], [0.03, 0.035, 0.045, 0.11], 0.44, false)
		"hit_not_very_effective":
			wav = _build_wav_custom([175.0, 155.0], [0.04, 0.055], 0.26, false)
		"faint_drop":
			wav = _build_wav_sweep(520.0, 110.0, 0.34, 0.36)
		"stat_up":
			wav = _build_wav_sweep(340.0, 960.0, 0.24, 0.32)
		"stat_down":
			wav = _build_wav_sweep(760.0, 220.0, 0.24, 0.32)
		"orb_throw":
			wav = _build_wav_sweep(380.0, 860.0, 0.15, 0.30)
		"orb_bounce":
			wav = _build_wav_custom([310.0, 210.0], [0.035, 0.045], 0.32, false)
		"orb_shake":
			wav = _build_wav_custom([440.0, 523.25, 440.0], [0.035, 0.04, 0.035], 0.28, false)
		"orb_click":
			wav = _build_wav_custom([987.77, 1318.51, 1567.98], [0.03, 0.04, 0.12], 0.36, false)
		"low_hp_beep":
			wav = _build_wav_custom([783.99, 0.0, 587.33], [0.055, 0.045, 0.065], 0.24, false)

		# Paleo-Tech & Conduit cues
		"low_hp_pulse":
			wav = _build_wav_custom([440.0, 0.0, 392.0], [0.065, 0.055, 0.095], 0.24, false)
		"intensity_stinger":
			wav = _build_wav_custom([440.0, 554.37, 659.25, 880.0], [0.055, 0.055, 0.06, 0.18], 0.36, false)
		"conduit_recall":
			wav = _build_wav_custom([880.0, 659.25, 440.0, 293.66], [0.07, 0.07, 0.09, 0.18], 0.34, false)
		"conduit_arrive":
			wav = _build_wav_custom([392.0, 587.33, 783.99, 1174.66], [0.05, 0.06, 0.07, 0.18], 0.34, false)
		"blackout_alarm":
			wav = _build_wav_custom([349.23, 277.18, 220.0], [0.09, 0.09, 0.22], 0.32, false)
		"sonic_ring":
			wav = _build_wav_custom([783.99, 1046.50, 1318.51], [0.04, 0.05, 0.11], 0.32, false)
		"parry":
			wav = _build_wav_custom([783.99, 1046.50], [0.045, 0.12], 0.34, false)
		"glitch":
			wav = _build_wav_custom([210.0, 920.0, 310.0], [0.025, 0.025, 0.045], 0.30, false)
		"heal":
			wav = _build_wav_custom([493.88, 493.88, 493.88, 415.30, 659.25], [0.09, 0.09, 0.09, 0.11, 0.22], 0.32, false)
		"orb_pop":
			wav = _build_wav_custom([987.77, 1318.51, 1567.98], [0.04, 0.05, 0.12], 0.34, false)
		_:
			wav = _build_wav_custom([659.25, 880.0], [0.04, 0.07], 0.28, false)

	_procedural_sfx_cache[sfx_id] = wav
	return wav


func _get_or_build_procedural_jingle(jingle_id: String) -> AudioStreamWAV:
	if _procedural_jingle_cache.has(jingle_id):
		return _procedural_jingle_cache[jingle_id] as AudioStreamWAV

	var wav: AudioStreamWAV
	match jingle_id:
		"heal_jingle":
			# Classic 5-note Med-Bay recovery cadence
			wav = _build_wav_custom([493.88, 493.88, 493.88, 415.30, 659.25], [0.11, 0.11, 0.11, 0.12, 0.32], 0.34, false)
		"level_up":
			wav = _build_wav_custom([523.25, 587.33, 659.25, 783.99, 1046.50], [0.07, 0.07, 0.07, 0.09, 0.26], 0.34, false)
		"item_get", "item_found":
			wav = _build_wav_custom([587.33, 739.99, 880.0, 1174.66], [0.07, 0.07, 0.08, 0.24], 0.34, false)
		"badge_get":
			# Heroic Apex Trial Emblem fanfare
			wav = _build_wav_custom([523.25, 659.25, 783.99, 1046.50, 987.77, 1046.50, 1318.51], [0.09, 0.09, 0.09, 0.14, 0.08, 0.10, 0.34], 0.36, false)
		"catch_success":
			wav = _build_wav_custom([523.25, 659.25, 783.99, 659.25, 1046.50], [0.08, 0.08, 0.08, 0.09, 0.30], 0.35, false)
		"evolution_complete":
			wav = _build_wav_custom([440.0, 554.37, 659.25, 880.0, 1108.73, 1318.51], [0.08, 0.08, 0.08, 0.10, 0.10, 0.34], 0.36, false)
		_:
			wav = _build_wav_custom([523.25, 659.25, 783.99, 1046.50], [0.08, 0.08, 0.09, 0.24], 0.32, false)

	_procedural_jingle_cache[jingle_id] = wav
	return wav


func _get_or_build_procedural_cry(species_id: String) -> AudioStreamWAV:
	if _procedural_cry_cache.has(species_id):
		return _procedural_cry_cache[species_id] as AudioStreamWAV

	# Deterministic pitch-swept procedural cry unique to each species_id
	var h: int = abs(species_id.hash())
	var base_hz: float = 240.0 + float(h % 340)
	var mid_hz: float = base_hz * (1.25 + float((h >> 4) % 45) / 100.0)
	var end_hz: float = base_hz * (0.72 + float((h >> 8) % 55) / 100.0)
	var vibrato_hz: float = 16.0 + float((h >> 12) % 24)
	var dur: float = 0.26 + float((h >> 16) % 14) / 100.0

	var sample_rate: int = 16000
	var total_samples: int = maxi(1, int(float(sample_rate) * dur))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = sample_rate
	var bytes := PackedByteArray()
	bytes.resize(total_samples)

	var phase: float = 0.0
	for s in range(total_samples):
		var prog: float = float(s) / float(total_samples)
		var f: float = lerpf(base_hz, mid_hz, prog * 2.0) if prog < 0.5 else lerpf(mid_hz, end_hz, (prog - 0.5) * 2.0)
		f *= 1.0 + sin(TAU * vibrato_hz * (float(s) / float(sample_rate))) * 0.05
		phase += TAU * f / float(sample_rate)
		var env: float = minf(1.0, prog * 12.0) * clampf(1.0 - maxf(0.0, (prog - 0.65) / 0.35), 0.0, 1.0)
		# Crisp retro FM/harmonic prehistoric timbre
		var val: float = (sin(phase) * 0.65 + sin(phase * 2.0) * 0.25 + sin(phase * 3.0) * 0.10) * 0.38 * env
		bytes[s] = int(clampf(val * 127.0, -127.0, 127.0)) & 0xFF

	wav.data = bytes
	_procedural_cry_cache[species_id] = wav
	return wav


func _build_wav_sweep(start_hz: float, end_hz: float, duration_sec: float, amp: float) -> AudioStreamWAV:
	var sample_rate: int = 16000
	var total_samples: int = maxi(1, int(float(sample_rate) * maxf(0.03, duration_sec)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = sample_rate
	var bytes := PackedByteArray()
	bytes.resize(total_samples)
	var phase: float = 0.0
	for s in range(total_samples):
		var prog: float = float(s) / float(total_samples)
		var f: float = lerpf(start_hz, end_hz, prog)
		phase += TAU * f / float(sample_rate)
		var env: float = clampf(1.0 - prog, 0.0, 1.0)
		var val: float = sin(phase) * amp * env
		bytes[s] = int(clampf(val * 127.0, -127.0, 127.0)) & 0xFF
	wav.data = bytes
	return wav


func _build_wav_sequence(notes_hz: Array[float], note_dur: float, amp: float, loop_wav: bool) -> AudioStreamWAV:
	var durs: Array[float] = []
	for _n in notes_hz:
		durs.append(note_dur)
	return _build_wav_custom(notes_hz, durs, amp, loop_wav)


func _build_wav_custom(notes_hz: Array[float], durations: Array[float], amp: float, loop_wav: bool) -> AudioStreamWAV:
	var sample_rate: int = 16000
	var total_sec: float = 0.0
	for i in range(notes_hz.size()):
		total_sec += durations[i] if i < durations.size() else 0.10
	var total_samples: int = maxi(1, int(float(sample_rate) * total_sec))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = sample_rate
	if loop_wav:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = total_samples

	var bytes := PackedByteArray()
	bytes.resize(total_samples)
	var cursor: int = 0
	for i in range(notes_hz.size()):
		var freq: float = notes_hz[i]
		var dur: float = durations[i] if i < durations.size() else 0.10
		var count: int = mini(total_samples - cursor, int(float(sample_rate) * dur))
		for s in range(count):
			if freq <= 1.0:
				bytes[cursor + s] = 0
			else:
				var t: float = float(s) / float(sample_rate)
				var env: float = 1.0 if loop_wav else clampf(1.0 - (float(s) / maxf(1.0, float(count))), 0.0, 1.0)
				var val: float = sin(TAU * freq * t) * amp * env
				bytes[cursor + s] = int(clampf(val * 127.0, -127.0, 127.0)) & 0xFF
		cursor += count

	wav.data = bytes
	return wav


# ==============================================================================
# 5. Excavation & Camp Ported Audio Hub (Auto-Discovery, Ambient Bus,
#    -10 dB / 1.5s Fanfare Ducking, 0.95..1.05 Pitch Randomization &
#    Procedural AudioStreamGenerator Synth Fallback)
# ==============================================================================

func _find_themed_audio_path(cue_key: String) -> String:
	var key := cue_key.strip_edges().to_lower()
	var amb_candidate := "res://assets/audio/ambient/%s.ogg" % key
	if ResourceLoader.exists(amb_candidate) or FileAccess.file_exists(amb_candidate):
		return amb_candidate
	if discovered_excavation.has(key):
		return str(discovered_excavation[key])
	if discovered_camp.has(key):
		return str(discovered_camp[key])
	if THEMED_CUE_ALIASES.has(key):
		var alias_key := str(THEMED_CUE_ALIASES[key])
		if discovered_excavation.has(alias_key):
			return str(discovered_excavation[alias_key])
		if discovered_camp.has(alias_key):
			return str(discovered_camp[alias_key])
	return ""


func get_expected_themed_audio_path(cue_key: String) -> String:
	var key := cue_key.strip_edges().to_lower()
	if EXCAVATION_CUE_KEYS.has(key):
		return "%s/%s.ogg (or .wav / .mp3)" % [EXCAVATION_AUDIO_DIR, key]
	if CAMP_CUE_KEYS.has(key):
		return "%s/%s.ogg (or .wav / .mp3)" % [CAMP_AUDIO_DIR, key]
	return ""


func _warn_if_missing_themed_cue(cue_key: String) -> void:
	var key := cue_key.strip_edges().to_lower()
	var expected := get_expected_themed_audio_path(key)
	if expected.is_empty():
		return
	if not _missing_cue_warned.has(key):
		_missing_cue_warned[key] = true
		push_warning("[AudioManager] Missing ported audio '%s' — expected %s. Using procedural AudioStreamGenerator synth fallback." % [key, expected])


func has_themed_audio(cue_key: String) -> bool:
	return not _find_themed_audio_path(cue_key).is_empty()


func play_cue(cue_key: String, randomize_pitch: bool = false, volume_db: float = 0.0, bus_name: String = "SFX") -> AudioStreamPlayer:
	## Plays an excavation or camp audio cue from res://assets/audio/excavation/ or
	## res://assets/audio/camp/ with optional 0.95..1.05 pitch randomization,
	## automatic -10 dB / 1.5s BGM fanfare ducking, and AudioStreamGenerator fallback!
	if _sfx_pool.is_empty():
		_setup_sfx_pool()
	var key := cue_key.strip_edges().to_lower()
	if key.is_empty():
		return null
	if _is_cue_debounced(key):
		return null

	if FANFARE_DUCK_CUES.has(key):
		duck_bgm_for_fanfare(FANFARE_DUCK_DELTA_DB, FANFARE_DUCK_HOLD_SEC, FANFARE_DUCK_RESTORE_SEC)

	var pitch_val: float = randf_range(0.95, 1.05) if randomize_pitch else 1.0
	_last_sfx_pitch_scale = pitch_val

	var is_themed_cue := EXCAVATION_CUE_KEYS.has(key) or CAMP_CUE_KEYS.has(key) or THEMED_CUE_ALIASES.has(key)
	var themed_path := _find_themed_audio_path(key)
	if themed_path.is_empty() and not is_themed_cue:
		themed_path = get_cue_path_from_manifest("sfx", key)
	if not themed_path.is_empty():
		var stream := _load_external_stream(themed_path)
		if stream != null:
			_record_audio_resolution("sfx", key, true, themed_path)
			var p := _acquire_sfx_player()
			var resolved_bus := bus_name
			if resolved_bus == "SFX" or resolved_bus.is_empty():
				resolved_bus = get_cue_bus_from_manifest(key, "SFX")
			var target_bus := resolved_bus if AudioServer.get_bus_index(resolved_bus) >= 0 else "SFX"
			p.bus = StringName(target_bus)
			p.stream = stream
			p.volume_db = clampf(SFX_BASE_DB + volume_db, -36.0, 2.0)
			p.pitch_scale = pitch_val
			p.play()
			return p

	# Missing file: emit clear console warning naming expected path + live AudioStreamGenerator synth fallback!
	_warn_if_missing_themed_cue(key)
	_record_audio_resolution("sfx", key, false, "")
	return _play_generator_fallback_sfx(key, pitch_val, volume_db, bus_name)


func play_pitched_sfx(sfx_id: String, pitch_min: float = 0.95, pitch_max: float = 1.05, volume_db: float = 0.0, bus_name: String = "SFX") -> AudioStreamPlayer:
	var p := play_cue(sfx_id, false, volume_db, bus_name)
	if is_instance_valid(p):
		var chosen := randf_range(pitch_min, pitch_max)
		_last_sfx_pitch_scale = chosen
		p.pitch_scale = clampf(chosen, 0.5, 2.0)
	return p


func play_partner_cry(creature_or_species: Variant, pitch_override: float = 1.04) -> AudioStreamPlayer:
	## Plays sfx_partner_cry using the creature's real species cry in res://assets/audio/cries/<species_id>.wav/.ogg.
	return play_cry(creature_or_species, pitch_override)


func play_ambient_loop(cue_key: String, fade_sec: float = 0.65, target_db: float = -12.0) -> AudioStreamPlayer:
	## Plays a continuous low-volume ambient loop (e.g. amb_fire_crackle) on the dedicated "Ambient" bus.
	_ensure_audio_buses()
	_setup_ambient_loop_player()
	var key := cue_key.strip_edges().to_lower()
	if key.is_empty() or not is_instance_valid(_ambient_loop_player):
		return null

	var stream: AudioStream = null
	var themed_path := _find_themed_audio_path(key)
	if not themed_path.is_empty():
		stream = _load_external_stream(themed_path)
		if stream != null:
			_record_audio_resolution("ambient", key, true, themed_path)
			stream = _ensure_bgm_looping(stream)
	if stream == null:
		_warn_if_missing_themed_cue(key)
		_record_audio_resolution("ambient", key, false, "")
		stream = _build_procedural_ambient_wav(key)

	if is_instance_valid(_ambient_loop_tween):
		_ambient_loop_tween.kill()

	_ambient_loop_player.bus = &"Ambient" if AudioServer.get_bus_index("Ambient") >= 0 else &"SFX"
	if _ambient_loop_player.stream != stream or not _ambient_loop_player.playing:
		_ambient_loop_player.stream = stream
		_ambient_loop_player.volume_db = MUTE_DB if fade_sec > 0.01 else target_db
		_ambient_loop_player.play()
	current_ambient_id = key

	if fade_sec > 0.01 and is_inside_tree():
		_ambient_loop_tween = create_tween()
		_ambient_loop_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_ambient_loop_tween.tween_property(_ambient_loop_player, "volume_db", target_db, fade_sec).set_trans(Tween.TRANS_SINE)
	else:
		_ambient_loop_player.volume_db = target_db
	return _ambient_loop_player


func stop_ambient_loop(fade_sec: float = 0.45) -> void:
	if is_instance_valid(_ambient_loop_tween):
		_ambient_loop_tween.kill()
	current_ambient_id = ""
	if not is_instance_valid(_ambient_loop_player) or not _ambient_loop_player.playing:
		return
	if fade_sec > 0.01 and is_inside_tree():
		_ambient_loop_tween = create_tween()
		_ambient_loop_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_ambient_loop_tween.tween_property(_ambient_loop_player, "volume_db", MUTE_DB, fade_sec).set_trans(Tween.TRANS_SINE)
		_ambient_loop_tween.tween_callback(_ambient_loop_player.stop)
	else:
		_ambient_loop_player.stop()
		_ambient_loop_player.volume_db = MUTE_DB


func is_ambient_loop_playing() -> bool:
	return is_instance_valid(_ambient_loop_player) and _ambient_loop_player.playing and not current_ambient_id.is_empty()


func play_town_biome_ambient(zone_id: String) -> String:
	## Starts a subtle, non-intrusive per-biome ambient loop (coastal waves, forge/quarry,
	## mountain wind, or marsh crickets) on the dedicated 'Ambient' audio bus for settlements.
	var cue_key := LivingTownsPopulator.get_ambient_cue_for_zone(zone_id)
	if cue_key.is_empty():
		stop_ambient_loop(0.45)
		return ""
	play_ambient_loop(cue_key, 0.85, -18.0)
	return cue_key


func duck_bgm_for_fanfare(duck_delta_db: float = FANFARE_DUCK_DELTA_DB, hold_sec: float = FANFARE_DUCK_HOLD_SEC, restore_sec: float = FANFARE_DUCK_RESTORE_SEC) -> void:
	## Automatically ducks active BGM by -10 dB for 1.5s on major fanfares (Fossil Unearthed,
	## Stew Complete, Wall Collapse), then smoothly tweens back to normal BGM level (0 dB offset).
	_fanfare_duck_active = true
	_fanfare_duck_timer = maxf(_fanfare_duck_timer, hold_sec)
	_fanfare_duck_offset_db = duck_delta_db
	var target_db := NORMAL_BGM_DB + duck_delta_db

	if is_instance_valid(_fanfare_duck_tween):
		_fanfare_duck_tween.kill()
	var act := get_active_bgm_deck()
	if act != null and act.playing and not act.stream_paused:
		if is_inside_tree():
			_fanfare_duck_tween = create_tween()
			_fanfare_duck_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			_fanfare_duck_tween.tween_property(act, "volume_db", target_db, 0.08).set_trans(Tween.TRANS_SINE)
		else:
			act.volume_db = target_db
	# Keep restore_sec referenced cleanly
	set_meta("_fanfare_restore_sec", restore_sec)


func _restore_bgm_after_fanfare_duck() -> void:
	_fanfare_duck_offset_db = 0.0
	if is_jingle_playing or is_bgm_ducked:
		return
	var act := get_active_bgm_deck()
	if act == null or not act.playing or act.stream_paused:
		return
	var restore_sec := float(get_meta("_fanfare_restore_sec", FANFARE_DUCK_RESTORE_SEC))
	if is_instance_valid(_fanfare_duck_tween):
		_fanfare_duck_tween.kill()
	if is_inside_tree():
		_fanfare_duck_tween = create_tween()
		_fanfare_duck_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_fanfare_duck_tween.tween_property(act, "volume_db", NORMAL_BGM_DB, restore_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		act.volume_db = NORMAL_BGM_DB


func is_fanfare_duck_active() -> bool:
	return _fanfare_duck_active


func get_fanfare_duck_offset_db() -> float:
	return _fanfare_duck_offset_db


func get_last_sfx_pitch_scale() -> float:
	return _last_sfx_pitch_scale


func _play_generator_fallback_sfx(cue_key: String, pitch_val: float, volume_db: float, bus_name: String) -> AudioStreamPlayer:
	## Procedural AudioStreamGenerator synth fallback when a ported file is absent on disk.
	var p := _acquire_sfx_player()
	var target_bus := bus_name if AudioServer.get_bus_index(bus_name) >= 0 else "SFX"
	p.bus = StringName(target_bus)
	p.volume_db = clampf(SFX_BASE_DB + volume_db, -36.0, 2.0)
	p.pitch_scale = clampf(pitch_val, 0.5, 2.0)

	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.42
	p.stop()
	p.stream = gen
	p.play()

	var pb: AudioStreamPlayback = p.get_stream_playback()
	if pb is AudioStreamGeneratorPlayback:
		var gpb := pb as AudioStreamGeneratorPlayback
		var avail: int = gpb.get_frames_available()
		var sr: float = gen.mix_rate
		var dur: float = _get_generator_cue_duration(cue_key)
		var count: int = mini(avail, int(sr * dur))
		var phase: float = 0.0
		var rng := RandomNumberGenerator.new()
		rng.seed = absi(cue_key.hash()) + 91
		for i in range(count):
			var t: float = float(i) / sr
			var norm: float = float(i) / float(maxi(1, count - 1))
			var sample: float = _synth_generator_sample(cue_key, t, norm, sr, phase, rng)
			phase += 1.0
			gpb.push_frame(Vector2(sample, sample))
		return p

	# Headless dummy driver fallback (when get_stream_playback() returns null): pre-baked AudioStreamWAV
	p.stream = _build_themed_fallback_wav(cue_key)
	p.play()
	return p


func _get_generator_cue_duration(cue_key: String) -> float:
	match cue_key:
		"sfx_fossil_unearthed", "sfx_stew_fanfare", "sfx_wall_collapse":
			return 0.38
		"sfx_sonar_ping", "sfx_wall_crack_warn", "sfx_pet_happy":
			return 0.28
		"sfx_tool_switch":
			return 0.08
		_:
			return 0.18


func _synth_generator_sample(cue_key: String, t: float, norm: float, _sr: float, _step: float, rng: RandomNumberGenerator) -> float:
	var env := clampf(norm * 24.0, 0.0, 1.0) * pow(maxf(0.0, 1.0 - norm), 1.4)
	match cue_key:
		"sfx_chisel_hit":
			return (sin(TAU * 1380.0 * t) * 0.42 + sin(TAU * 2640.0 * t) * 0.25 + rng.randf_range(-0.22, 0.22)) * env * 0.6
		"sfx_sledge_hit":
			var f := lerpf(155.0, 52.0, norm)
			return (sin(TAU * f * t) * 0.72 + rng.randf_range(-0.32, 0.32) * (1.0 - norm)) * env * 0.75
		"sfx_iron_clang":
			return (sin(TAU * 1860.0 * t) * 0.45 + sin(TAU * 2890.0 * t) * 0.35 + sin(TAU * 4210.0 * t) * 0.20) * pow(maxf(0.0, 1.0 - norm), 0.9) * 0.55
		"sfx_sonar_ping":
			var f := lerpf(720.0, 1440.0, norm)
			return sin(TAU * f * t) * env * 0.45
		"sfx_tool_switch":
			return sin(TAU * (980.0 if norm < 0.45 else 1320.0) * t) * env * 0.40
		"sfx_fossil_unearthed":
			var notes := [587.33, 739.99, 880.0, 1174.66]
			var idx := mini(3, int(norm * 4.0))
			return (sin(TAU * notes[idx] * t) * 0.65 + sin(TAU * notes[idx] * 2.0 * t) * 0.22) * env * 0.55
		"sfx_wall_crack_warn":
			return (sin(TAU * lerpf(92.0, 56.0, norm) * t) * 0.60 + rng.randf_range(-0.35, 0.35)) * env * 0.65
		"sfx_wall_collapse":
			return (sin(TAU * lerpf(82.0, 34.0, norm) * t) * 0.55 + rng.randf_range(-0.60, 0.60)) * env * 0.75
		"sfx_pet_happy":
			var pnotes := [659.25, 880.0, 1046.50, 1318.51]
			var pidx := mini(3, int(norm * 4.0))
			return sin(TAU * pnotes[pidx] * t) * env * 0.50
		"sfx_toy_toss":
			return sin(TAU * lerpf(320.0, 880.0, norm) * t) * env * 0.45
		"sfx_stew_stir":
			return (sin(TAU * lerpf(280.0, 620.0, norm) * t) * 0.40 + rng.randf_range(-0.30, 0.30)) * env * 0.50
		"sfx_stew_fanfare":
			var snotes := [523.25, 659.25, 783.99, 1046.50]
			var sidx := mini(3, int(norm * 4.0))
			return (sin(TAU * snotes[sidx] * t) * 0.62 + sin(TAU * snotes[sidx] * 2.0 * t) * 0.25) * env * 0.55
		"sfx_radar_alert":
			return sin(TAU * (1174.66 if norm < 0.5 else 1567.98) * t) * env * 0.42
		_:
			return sin(TAU * 784.0 * t) * env * 0.40


func _build_themed_fallback_wav(cue_key: String) -> AudioStreamWAV:
	match cue_key:
		"sfx_chisel_hit":
			return _build_wav_custom([1320.0, 880.0], [0.025, 0.045], 0.36, false)
		"sfx_sledge_hit":
			return _build_wav_custom([145.0, 82.0], [0.055, 0.11], 0.44, false)
		"sfx_iron_clang":
			return _build_wav_custom([1860.0, 1480.0], [0.06, 0.12], 0.38, false)
		"sfx_sonar_ping":
			return _build_wav_sweep(680.0, 1420.0, 0.22, 0.32)
		"sfx_tool_switch":
			return _build_wav_custom([920.0, 1240.0], [0.02, 0.035], 0.28, false)
		"sfx_fossil_unearthed":
			return _build_wav_custom([587.33, 739.99, 880.0, 1174.66], [0.07, 0.07, 0.08, 0.24], 0.36, false)
		"sfx_wall_crack_warn":
			return _build_wav_sweep(110.0, 58.0, 0.28, 0.38)
		"sfx_wall_collapse":
			return _build_wav_sweep(98.0, 38.0, 0.42, 0.44)
		"sfx_pet_happy":
			return _build_wav_custom([659.25, 880.0, 1046.50, 1318.51], [0.045, 0.045, 0.055, 0.14], 0.34, false)
		"sfx_toy_toss":
			return _build_wav_sweep(340.0, 860.0, 0.16, 0.32)
		"sfx_stew_stir":
			return _build_wav_sweep(260.0, 620.0, 0.15, 0.32)
		"sfx_stew_fanfare":
			return _build_wav_custom([523.25, 659.25, 783.99, 1046.50, 1318.51], [0.07, 0.07, 0.07, 0.10, 0.26], 0.36, false)
		"sfx_radar_alert":
			return _build_wav_custom([1174.66, 1567.98], [0.04, 0.09], 0.30, false)
		_:
			return _get_or_build_procedural_sfx(cue_key)


func _build_procedural_ambient_wav(cue_key: String) -> AudioStreamWAV:
	if _weather_wav_cache.has("amb_" + cue_key):
		return _weather_wav_cache["amb_" + cue_key] as AudioStreamWAV
	var sr: int = 16000
	var dur: float = 2.4
	var samples: int = int(float(sr) * dur)
	var bytes := PackedByteArray()
	bytes.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(cue_key.hash()) + 404
	var lp: float = 0.0
	for i in range(samples):
		var t: float = float(i) / float(sr)
		var norm: float = float(i) / float(maxi(1, samples - 1))
		var n: float = rng.randf_range(-1.0, 1.0)
		lp += (n - lp) * 0.045
		var pop: float = (rng.randf_range(-0.75, 0.75) if rng.randf() < 0.0028 else 0.0)
		var cricket_env: float = 1.0 if (fmod(t, 0.6) < 0.16) else 0.0
		var cricket: float = sin(TAU * 4120.0 * t) * sin(TAU * 36.0 * t) * 0.05 * cricket_env
		var s: float = (lp * 1.45 + pop * 0.42 + cricket) * 0.55
		var edge := minf(norm, 1.0 - norm)
		if edge < 0.04:
			s *= edge / 0.04
		var v: int = clampi(int(round(clampf(s, -0.95, 0.95) * 32767.0)), -32768, 32767)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.data = bytes
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = samples
	_weather_wav_cache["amb_" + cue_key] = wav
	return wav


# ==============================================================================
# TRIPLE FUSION 3-HEAD BOSS BGM ROUTING, APEX OVERDRIVE & VICTORY FANFARE
# ==============================================================================

func resolve_triple_boss_audio_key(raw_boss_id: String) -> String:
	var k := raw_boss_id.strip_edges().to_lower()
	match k:
		"tri_epoch_sovereign", "kindle_tri_starter", "mesozoic_starters", "mesozoic_starters_apex", "epochal_tri_pulse":
			return "kindle_tri_starter"
		"fossil_tricore_sovereign", "fossil_triple_apex", "legendary_fossils", "kpg_apex_sovereign", "primordial_extinction":
			return "fossil_triple_apex"
		"kyurem_original", "kyuzekram", "kyureshikrom", "tao_trio":
			return "zekyushiram"
		"thu_fi_zer", "legendary_birds":
			return "zapmolcuno"
		"dialpalkatina", "creation_trio":
			return "paldiatina"
		"kyoudon_quaza", "raykyodon", "weather_trio":
			return "kyodonquaza"
		"suiraitei", "legendary_beasts":
			return "enraicune"
		"regitrio", "legendary_titans":
			return "regiregi"
		"deomewsect", "bio_anomaly_trio":
			return "mewdeosect"
		"mewlebachi", "mythical_trio":
			return "mewlebichi"
		_:
			return k if TRIPLE_BOSS_BGM_REGISTRY.has(k) else ""


func get_triple_boss_bgm_spec(raw_boss_id: String) -> Dictionary:
	var key := resolve_triple_boss_audio_key(raw_boss_id)
	if key.is_empty() or not TRIPLE_BOSS_BGM_REGISTRY.has(key):
		return {}
	var base := (TRIPLE_BOSS_BGM_REGISTRY[key] as Dictionary).duplicate(true)
	base["boss_id"] = key
	base["primary_path"] = "%s/%s" % [SUPERBOSS_ROOT_DIR, str(base.get("file", ""))]
	base["alt_bgm_dir_path"] = "%s/%s" % [SUPERBOSS_BGM_DIR, str(base.get("file", ""))]
	base["overdrive_primary_path"] = "%s/%s" % [SUPERBOSS_ROOT_DIR, str(base.get("overdrive_file", ""))]
	base["overdrive_alt_path"] = "%s/%s" % [SUPERBOSS_BGM_DIR, str(base.get("overdrive_file", ""))]
	base["default_path"] = TRIPLE_BOSS_DEFAULT_BGM_PATH
	return base


func _find_existing_audio_path(candidates: Array[String]) -> String:
	for p in candidates:
		if p.is_empty():
			continue
		if ResourceLoader.exists(p) or FileAccess.file_exists(ProjectSettings.globalize_path(p)):
			return p
	return ""


func prepare_triple_boss_intro_audio(boss_id: String) -> void:
	## Bookmarks overworld/shrine BGM and smoothly drops out ambient/shrine loops so
	## Beat 1's triple-cry chorus breathes before Beat 2's 0.0s-attack BGM downbeat!
	if is_jingle_playing and active_jingle_id.begins_with("victory_"):
		stop_jingle()
	stop_ambient_loop(0.25)
	bookmark_overworld_bgm()
	set_low_hp_alert(false)
	set_battle_intensity("normal")
	reset_triple_boss_audio_state()
	active_triple_boss_bgm_id = resolve_triple_boss_audio_key(boss_id)
	fade_out_bgm(0.22)


func play_triple_boss_bgm(boss_id: String, attack_fade_sec: float = 0.0) -> Dictionary:
	## Starts the dedicated looping .ogg track for any of the 10 Triple Fusion Bosses
	## with crisp 0.0s attack by default. Cleanly falls back to bgm_superboss_triple_default.ogg
	## and then to the boss's built-in legendary battle theme with zero missing-file errors.
	var key := resolve_triple_boss_audio_key(boss_id)
	if key.is_empty():
		key = "zekyushiram"
	var spec := get_triple_boss_bgm_spec(key)
	reset_triple_boss_audio_state()
	active_triple_boss_bgm_id = key
	triple_boss_overdrive_active = false
	current_scenario = "BATTLE_APEX"

	var primary_path := str(spec.get("primary_path", ""))
	var alt_path := str(spec.get("alt_bgm_dir_path", ""))
	var default_alt := "%s/bgm_superboss_triple_default.ogg" % SUPERBOSS_BGM_DIR
	var fallback_track := str(spec.get("fallback_track", "battle_legendary"))
	if fallback_track.is_empty():
		fallback_track = "battle_legendary"

	var resolved_path := _find_existing_audio_path([primary_path, alt_path])
	var resolved_source := "bespoke_file"
	if resolved_path.is_empty():
		resolved_path = _find_existing_audio_path([TRIPLE_BOSS_DEFAULT_BGM_PATH, default_alt])
		resolved_source = "triple_default_file" if not resolved_path.is_empty() else "builtin_fallback"

	if not resolved_path.is_empty():
		play_bgm_file(resolved_path, fallback_track, attack_fade_sec, NORMAL_BGM_DB, 0.0)
	else:
		play_bgm(fallback_track, attack_fade_sec, false, NORMAL_BGM_DB)

	last_triple_boss_bgm_info = {
		"boss_id": key,
		"requested_path": primary_path,
		"resolved_path": resolved_path,
		"resolved_source": resolved_source,
		"fallback_track": fallback_track,
		"active_track_id": current_track_id,
		"attack_fade_sec": attack_fade_sec,
		"overdrive_active": false,
		"overdrive_mode": "none",
		"overdrive_pitch_scale": 1.0,
		"filter_swept": false,
		"war_horn_played": false,
		"victory_fanfare_played": false,
	}
	scenario_changed.emit(current_scenario, current_track_id)
	return last_triple_boss_bgm_info


func _ensure_bgm_overdrive_lowpass() -> AudioEffectLowPassFilter:
	_ensure_audio_buses()
	var bgm_idx := AudioServer.get_bus_index("BGM")
	if bgm_idx < 0:
		return null
	if _bgm_overdrive_lpf != null and _bgm_overdrive_lpf_idx >= 0 and _bgm_overdrive_lpf_idx < AudioServer.get_bus_effect_count(bgm_idx):
		if AudioServer.get_bus_effect(bgm_idx, _bgm_overdrive_lpf_idx) == _bgm_overdrive_lpf:
			return _bgm_overdrive_lpf
	var lpf := AudioEffectLowPassFilter.new()
	lpf.cutoff_hz = 20500.0
	lpf.resonance = 0.55
	AudioServer.add_bus_effect(bgm_idx, lpf)
	_bgm_overdrive_lpf_idx = AudioServer.get_bus_effect_count(bgm_idx) - 1
	_bgm_overdrive_lpf = lpf
	AudioServer.set_bus_effect_enabled(bgm_idx, _bgm_overdrive_lpf_idx, false)
	return _bgm_overdrive_lpf


func _disable_bgm_overdrive_lowpass() -> void:
	if is_instance_valid(_overdrive_filter_tween):
		_overdrive_filter_tween.kill()
		_overdrive_filter_tween = null
	var bgm_idx := AudioServer.get_bus_index("BGM")
	if bgm_idx >= 0 and _bgm_overdrive_lpf_idx >= 0 and _bgm_overdrive_lpf_idx < AudioServer.get_bus_effect_count(bgm_idx):
		if _bgm_overdrive_lpf != null:
			_bgm_overdrive_lpf.cutoff_hz = 20500.0
		AudioServer.set_bus_effect_enabled(bgm_idx, _bgm_overdrive_lpf_idx, false)


func trigger_triple_boss_overdrive(boss_id: String = "") -> Dictionary:
	## Escalates active Triple Boss BGM when 1 Head remains (Apex Overdrive):
	## - If `<boss_id>_overdrive.ogg` exists, crossfades (0.35s) seamlessly at the exact
	##   playback timestamp (get_playback_position()).
	## - Otherwise, smoothly pitch-shifts active BGM by 1.06x with a low-pass-to-open
	##   filter sweep on the BGM bus + a bronze war-horn sting!
	var key := resolve_triple_boss_audio_key(boss_id) if not boss_id.is_empty() else active_triple_boss_bgm_id
	if key.is_empty():
		key = "zekyushiram"
	if triple_boss_overdrive_active and active_triple_boss_bgm_id == key:
		return last_triple_boss_bgm_info

	active_triple_boss_bgm_id = key
	triple_boss_overdrive_active = true
	var spec := get_triple_boss_bgm_spec(key)
	var active_deck := get_active_bgm_deck()
	var sync_pos := active_deck.get_playback_position() if (active_deck != null and active_deck.playing) else 0.0

	var od_path := _find_existing_audio_path([
		str(spec.get("overdrive_primary_path", "")),
		str(spec.get("overdrive_alt_path", "")),
	])

	if not od_path.is_empty():
		play_bgm_file(od_path, current_track_id, TRIPLE_BOSS_OVERDRIVE_CROSSFADE_SEC, NORMAL_BGM_DB, sync_pos)
		last_triple_boss_bgm_info["boss_id"] = key
		last_triple_boss_bgm_info["overdrive_active"] = true
		last_triple_boss_bgm_info["overdrive_mode"] = "stem_crossfade"
		last_triple_boss_bgm_info["overdrive_stem_path"] = od_path
		last_triple_boss_bgm_info["overdrive_sync_pos"] = sync_pos
		last_triple_boss_bgm_info["overdrive_pitch_scale"] = 1.0
		last_triple_boss_bgm_info["filter_swept"] = false
		last_triple_boss_bgm_info["war_horn_played"] = false
		triple_boss_overdrive_audio_changed.emit(key, "stem_crossfade")
		return last_triple_boss_bgm_info

	# Procedural Overdrive Escalation: 1.06x pitch_scale + low-pass-to-open sweep + bronze war-horn sting
	play_bronze_war_horn_sting()

	if is_instance_valid(_overdrive_pitch_tween):
		_overdrive_pitch_tween.kill()
	if active_deck != null:
		if is_inside_tree():
			_overdrive_pitch_tween = create_tween()
			_overdrive_pitch_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			_overdrive_pitch_tween.tween_property(active_deck, "pitch_scale", TRIPLE_BOSS_OVERDRIVE_PITCH, TRIPLE_BOSS_OVERDRIVE_CROSSFADE_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		else:
			active_deck.pitch_scale = TRIPLE_BOSS_OVERDRIVE_PITCH

	# Subtle low-pass-to-open filter sweep on BGM bus (950 Hz -> 20500 Hz over 0.45s, then cleanly bypassed)
	var bgm_idx := AudioServer.get_bus_index("BGM")
	var lpf := _ensure_bgm_overdrive_lowpass()
	var filter_swept := false
	if lpf != null and bgm_idx >= 0 and _bgm_overdrive_lpf_idx >= 0:
		filter_swept = true
		if is_instance_valid(_overdrive_filter_tween):
			_overdrive_filter_tween.kill()
		lpf.cutoff_hz = 950.0
		AudioServer.set_bus_effect_enabled(bgm_idx, _bgm_overdrive_lpf_idx, true)
		if is_inside_tree():
			_overdrive_filter_tween = create_tween()
			_overdrive_filter_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			_overdrive_filter_tween.tween_property(lpf, "cutoff_hz", 20500.0, 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			_overdrive_filter_tween.tween_callback(func() -> void:
				var bi := AudioServer.get_bus_index("BGM")
				if bi >= 0 and _bgm_overdrive_lpf_idx >= 0 and _bgm_overdrive_lpf_idx < AudioServer.get_bus_effect_count(bi):
					AudioServer.set_bus_effect_enabled(bi, _bgm_overdrive_lpf_idx, false)
			)
		else:
			lpf.cutoff_hz = 20500.0
			AudioServer.set_bus_effect_enabled(bgm_idx, _bgm_overdrive_lpf_idx, false)

	last_triple_boss_bgm_info["boss_id"] = key
	last_triple_boss_bgm_info["overdrive_active"] = true
	last_triple_boss_bgm_info["overdrive_mode"] = "pitch_filter_warhorn"
	last_triple_boss_bgm_info["overdrive_sync_pos"] = sync_pos
	last_triple_boss_bgm_info["overdrive_pitch_scale"] = TRIPLE_BOSS_OVERDRIVE_PITCH
	last_triple_boss_bgm_info["filter_swept"] = filter_swept
	last_triple_boss_bgm_info["war_horn_played"] = true
	triple_boss_overdrive_audio_changed.emit(key, "pitch_filter_warhorn")
	return last_triple_boss_bgm_info


func on_triple_boss_apex_overdrive(boss_id: String = "", _last_head_idx: int = 0, _head_data: Dictionary = {}) -> void:
	## Direct signal handler for TripleFusionBossController.apex_overdrive_triggered.
	trigger_triple_boss_overdrive(boss_id)


func play_triple_boss_victory_fanfare(boss_id: String = "") -> void:
	## On boss defeat: cleanly crossfade out boss BGM, restore neutral pitch/filter,
	## and play the Accord Seal victory fanfare!
	var key := resolve_triple_boss_audio_key(boss_id) if not boss_id.is_empty() else active_triple_boss_bgm_id
	set_low_hp_alert(false)
	set_battle_intensity("normal")
	reset_triple_boss_audio_state()
	fade_out_bgm(0.35)
	play_jingle("victory_boss")
	play_sfx("shiny_chime", 0.0, -4.5, "SFX_UI")
	last_triple_boss_bgm_info["boss_id"] = key
	last_triple_boss_bgm_info["victory_fanfare_played"] = true


func reset_triple_boss_audio_state() -> void:
	if is_instance_valid(_overdrive_pitch_tween):
		_overdrive_pitch_tween.kill()
		_overdrive_pitch_tween = null
	_disable_bgm_overdrive_lowpass()
	for deck in [_bgm_deck_a, _bgm_deck_b]:
		if deck != null:
			deck.pitch_scale = 1.0
	triple_boss_overdrive_active = false
	active_triple_boss_bgm_id = ""


func play_triple_boss_bass_drop() -> AudioStreamPlayer:
	## Heavy sub-bass convergence drop SFX fired on Beat 2's white-gold flash.
	if _sfx_pool.is_empty():
		_setup_sfx_pool()
	var wav := _build_triple_bass_drop_wav()
	var p := _acquire_sfx_player()
	p.bus = &"SFX_BATTLE" if AudioServer.get_bus_index("SFX_BATTLE") >= 0 else &"SFX"
	p.stream = wav
	p.volume_db = SFX_BASE_DB + 1.5
	p.pitch_scale = 1.0
	p.play()
	play_sfx("primal_awaken", 0.0, -5.0, "SFX_BATTLE")
	return p


func play_bronze_war_horn_sting() -> AudioStreamPlayer:
	## Resonant prehistoric bronze war-horn sting fired on 1-Head Apex Overdrive escalation.
	if _sfx_pool.is_empty():
		_setup_sfx_pool()
	var wav := _build_bronze_war_horn_wav()
	var p := _acquire_sfx_player()
	p.bus = &"SFX_BATTLE" if AudioServer.get_bus_index("SFX_BATTLE") >= 0 else &"SFX"
	p.stream = wav
	p.volume_db = SFX_BASE_DB + 1.0
	p.pitch_scale = 1.0
	p.play()
	play_sfx("intensity_stinger", 0.0, -5.5, "SFX_BATTLE")
	return p


func _build_triple_bass_drop_wav() -> AudioStreamWAV:
	if _procedural_sfx_cache.has("triple_boss_bass_drop"):
		return _procedural_sfx_cache["triple_boss_bass_drop"] as AudioStreamWAV
	var sr: int = 22050
	var dur: float = 0.52
	var samples: int = int(float(sr) * dur)
	var bytes := PackedByteArray()
	bytes.resize(samples * 2)
	var phase: float = 0.0
	for i in range(samples):
		var u: float = float(i) / float(maxi(1, samples - 1))
		var freq: float = lerpf(148.0, 34.0, pow(u, 0.55))
		phase += TAU * freq / float(sr)
		var env: float = minf(1.0, u / 0.015) * pow(1.0 - u, 1.35)
		var sub: float = sin(phase) * 0.72 + sin(phase * 2.0) * 0.24
		var punch: float = sin(phase * 4.5) * maxf(0.0, 1.0 - u * 8.0) * 0.35
		var s: float = clampf((sub + punch) * env * 0.92, -0.95, 0.95)
		var v: int = clampi(int(round(s * 32767.0)), -32768, 32767)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.data = bytes
	_procedural_sfx_cache["triple_boss_bass_drop"] = wav
	return wav


func _build_bronze_war_horn_wav() -> AudioStreamWAV:
	if _procedural_sfx_cache.has("triple_boss_bronze_war_horn"):
		return _procedural_sfx_cache["triple_boss_bronze_war_horn"] as AudioStreamWAV
	var sr: int = 22050
	var dur: float = 0.85
	var samples: int = int(float(sr) * dur)
	var bytes := PackedByteArray()
	bytes.resize(samples * 2)
	var ph1: float = 0.0
	var ph2: float = 0.0
	for i in range(samples):
		var t: float = float(i) / float(sr)
		var u: float = float(i) / float(maxi(1, samples - 1))
		# Resonant Bb2 (116.54 Hz) rising slightly + open fifth F3 (174.61 Hz) brass swell
		var bend: float = lerpf(0.94, 1.0, clampf(u * 4.0, 0.0, 1.0)) + 0.008 * sin(TAU * 5.2 * t)
		ph1 += TAU * 116.54 * bend / float(sr)
		ph2 += TAU * 174.61 * bend / float(sr)
		var attack: float = clampf(u / 0.14, 0.0, 1.0)
		var release: float = clampf((1.0 - u) / 0.28, 0.0, 1.0)
		var env: float = attack * release
		var raw_brass: float = sin(ph1) * 0.55 + sin(ph1 * 2.0) * 0.26 + sin(ph1 * 3.0) * 0.18 + sin(ph2) * 0.30 + sin(ph2 * 2.0) * 0.12
		var sat: float = tanh(raw_brass * 1.45) * 0.78 * env
		var v: int = clampi(int(round(clampf(sat, -0.95, 0.95) * 32767.0)), -32768, 32767)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.data = bytes
	_procedural_sfx_cache["triple_boss_bronze_war_horn"] = wav
	return wav
