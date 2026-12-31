class_name MesozoicVFXManager
extends RefCounted

## Unified Pixel-Art Battle VFX & Bespoke 3-Stage Legendary Choreography Manager
## (res://scripts/battle/MesozoicVFXManager.gd).
##
## - Maps 100% of MoveDatabase entries to readable nearest-neighbor VFX archetypes
##   tinted to their exact elemental palette (zero invisible moves).
## - Provides 5 modular TEXTURE_FILTER_NEAREST pixel VFX primitives:
##     1. _spawn_pixel_beam
##     2. _spawn_orbital_orbs
##     3. _spawn_rift_slash
##     4. _spawn_sky_pillar
##     5. _spawn_elemental_vortex
## - Choreographs 12 bespoke 3-stage asynchronous Legendary & Mythical sequences:
##     origin_pulse, dragon_ascent, psycho_boost, blue_flare, bolt_strike,
##     roar_of_time, spacial_rend, shadow_force, judgment, psystrike, dark_void, doom_desire
## - Special Mechanic Hooks:
##     * Dynamic Plate Tinting (judgment)
##     * 0.35s Vanish / Reappear Invulnerability Beat + 0.08s hit-stop (shadow_force & dragon_ascent)
##     * Delayed Sky-Strike Golden Star-Sigil Lock (doom_desire)
## - Strict Zero-Leak Cleanup: every spawned node frees itself deterministically after Stage 3.

const VFX_LAYER_NAME: String = "MesozoicPixelVFXLayer"
const VFX_LAYER_INDEX: int = 22 # Cleanly above 3D HD2DBattleStage, cleanly below BattleHUD (layer 30)!

const LEGENDARY_SIGNATURE_MOVE_IDS: PackedStringArray = [
	"origin_pulse",
	"dragon_ascent",
	"psycho_boost",
	"blue_flare",
	"bolt_strike",
	"roar_of_time",
	"spacial_rend",
	"shadow_force",
	"judgment",
	"psystrike",
	"dark_void",
	"doom_desire",
	"primordial_tri_flare",
	"shadow_blast",
	"sacred_fire_plus",
	"roar_of_time_dark",
	"psystrike_barrier",
	"crystal_avalanche",
	"hydro_steam",
	"burning_bulwark",
	"thunderclap",
	"photon_geyser",
	"sunsteel_strike",
	"moongeist_beam",
	"light_that_burns_the_sky",
]

const CHRONO_RIFT_ARCHETYPE_MOVE_IDS: PackedStringArray = [
	"eternabeam",
	"moongeist_beam",
	"oblivion_wing",
	"sunsteel_strike",
	"collision_course",
	"electro_drift",
	"behemoth_blade",
	"behemoth_bash",
	"sacred_sword",
	"geomancy",
	"thousand_arrows",
	"natures_madness",
	"tera_starstorm",
	"aeroblast",
	"crush_grip",
]

const SIGNATURE_VFX_REGISTRY_PATH: String = "res://data/signature_vfx_registry.json"
const SIGNATURE_VFX_PATH: String = SIGNATURE_VFX_REGISTRY_PATH

const ORIGINAL_LEGENDARY_SIGNATURE_MOVE_IDS: PackedStringArray = [
	"caldera_collapse",
	"geyserwind_tempest",
	"stratosphere_plume",
	"extinction_fang",
	"permafrost_maelstrom",
	"voltaic_ambush",
	"primordial_mire",
	"cycad_bloom",
	"crucible_slam",
	"harmonic_gale",
	"amber_requiem",
	"epoch_stasis",
	"impact_winter",
	"primal_covenant",
]

const VFX_ARCHETYPES: Dictionary = {
	# --- Physical Category Archetypes ---
	"phys_lunge_shockwave": { "kind": "physical", "style": "lunge", "linger": "dust", "multistage": false },
	"phys_claw_slash":      { "kind": "physical", "style": "slash", "linger": "sparks", "multistage": false },
	"phys_impact_burst":    { "kind": "physical", "style": "burst", "linger": "shockwave", "multistage": false },
	"phys_multi_barrage":   { "kind": "physical", "style": "projectile", "linger": "sparks", "multistage": false },

	# --- Special Category Archetypes ---
	"spec_elemental_projectile": { "kind": "special", "style": "projectile", "linger": "embers", "multistage": false },
	"spec_elemental_beam":       { "kind": "special", "style": "beam", "linger": "embers", "multistage": false },
	"spec_elemental_nova":       { "kind": "special", "style": "burst", "linger": "shockwave", "multistage": false },
	"spec_sound_wave":           { "kind": "special", "style": "ring_wave", "linger": "sonic", "multistage": false },

	# --- Status / Utility / Field Category Archetypes ---
	"status_buff_ring":      { "kind": "status", "style": "aura_up", "linger": "sparkle", "multistage": false },
	"status_debuff_ring":    { "kind": "status", "style": "aura_down", "linger": "wisp", "multistage": false },
	"status_weather_sky":    { "kind": "status", "style": "weather_call", "linger": "embers", "multistage": false },
	"status_terrain_field":  { "kind": "status", "style": "terrain_pulse", "linger": "sparks", "multistage": false },
	"status_hazard_scatter": { "kind": "status", "style": "hazard_drop", "linger": "dust", "multistage": false },
	"status_shield_barrier": { "kind": "status", "style": "barrier_hex", "linger": "sparkle", "multistage": false },
	"status_heal_pulse":     { "kind": "status", "style": "heal_rise", "linger": "sparkle", "multistage": false },

	# --- Bespoke Multi-Stage Signatures (Starter, Warden, Anomaly) ---
	"sig_starter_pyroclastic":  { "kind": "signature", "style": "slash", "linger": "embers", "multistage": true, "scar": "scorch" },
	"sig_starter_deluge":       { "kind": "signature", "style": "burst", "linger": "spray", "multistage": true, "scar": "splash" },
	"sig_starter_canopy":       { "kind": "signature", "style": "beam", "linger": "leaves", "multistage": true, "scar": "crack" },
	"sig_warden_tectonic":      { "kind": "signature", "style": "burst", "linger": "shockwave", "multistage": true, "scar": "crack" },
	"sig_warden_storm_conduit": { "kind": "signature", "style": "beam", "linger": "sparks", "multistage": true, "scar": "scorch" },
	"sig_warden_abyssal_tide":  { "kind": "signature", "style": "beam", "linger": "spray", "multistage": true, "scar": "splash" },
	"sig_warden_permafrost":    { "kind": "signature", "style": "beam", "linger": "frost", "multistage": true, "scar": "crack" },
	"sig_warden_spore_bloom":   { "kind": "signature", "style": "burst", "linger": "spores", "multistage": true, "scar": "splash" },
	"sig_warden_apex_wyrm":     { "kind": "signature", "style": "slash", "linger": "shockwave", "multistage": true, "scar": "crack" },
	"sig_legendary_magma_rift": { "kind": "signature", "style": "burst", "linger": "embers", "multistage": true, "scar": "scorch" },
	"sig_legendary_temporal":   { "kind": "signature", "style": "burst", "linger": "shockwave", "multistage": true, "scar": "scorch" },
	"sig_legendary_astral":     { "kind": "signature", "style": "beam", "linger": "sparkle", "multistage": true, "scar": "scorch" },
	"sig_anomaly_eclipse":      { "kind": "signature", "style": "burst", "linger": "wisp", "multistage": true, "scar": "scorch" },
	"sig_anomaly_prism":        { "kind": "signature", "style": "beam", "linger": "frost", "multistage": true, "scar": "crack" },
	"sig_anomaly_armor":        { "kind": "signature", "style": "slash", "linger": "shockwave", "multistage": true, "scar": "crack" },

	# --- 12 Bespoke 3-Stage Legendary & Mythical Pixel VFX Choreographies ---
	"sig_leg_origin_pulse":  { "kind": "legendary_3stage", "style": "orbital_orbs", "linger": "spray", "multistage": true, "scar": "splash" },
	"sig_leg_dragon_ascent": { "kind": "legendary_3stage", "style": "sky_pillar",   "linger": "wind", "multistage": true, "scar": "crack", "vanish_beat": true },
	"sig_leg_psycho_boost":  { "kind": "legendary_3stage", "style": "pixel_beam",   "linger": "sparkle", "multistage": true, "scar": "scorch" },
	"sig_leg_blue_flare":    { "kind": "legendary_3stage", "style": "vortex",       "linger": "embers", "multistage": true, "scar": "scorch" },
	"sig_leg_bolt_strike":   { "kind": "legendary_3stage", "style": "vortex",       "linger": "sparks", "multistage": true, "scar": "scorch" },
	"sig_leg_roar_of_time":  { "kind": "legendary_3stage", "style": "pixel_beam",   "linger": "shards", "multistage": true, "scar": "scorch" },
	"sig_leg_spacial_rend":  { "kind": "legendary_3stage", "style": "rift_slash",   "linger": "shards", "multistage": true, "scar": "crack" },
	"sig_leg_shadow_force":  { "kind": "legendary_3stage", "style": "rift_slash",   "linger": "wisp", "multistage": true, "scar": "scorch", "vanish_beat": true },
	"sig_leg_judgment":      { "kind": "legendary_3stage", "style": "sky_pillar",   "linger": "starlight", "multistage": true, "scar": "scorch", "plate_tint": true },
	"sig_leg_psystrike":     { "kind": "legendary_3stage", "style": "vortex",       "linger": "shards", "multistage": true, "scar": "crack" },
	"sig_leg_dark_void":     { "kind": "legendary_3stage", "style": "vortex",       "linger": "wisp", "multistage": true, "scar": "scorch" },
	"sig_leg_doom_desire":   { "kind": "legendary_3stage", "style": "sky_pillar",   "linger": "starlight", "multistage": true, "scar": "scorch", "delayed_sigil": true },
	"sig_leg_primordial_tri_flare": { "kind": "legendary_3stage", "style": "pixel_beam", "linger": "frost", "multistage": true, "scar": "scorch", "hit_stop": 0.08 },
	"sig_leg_shadow_blast":         { "kind": "legendary_3stage", "style": "pixel_beam", "linger": "wisp",  "multistage": true, "scar": "scorch", "hit_stop": 0.08 },
	"sig_leg_sacred_fire_plus":     { "kind": "legendary_3stage", "style": "sky_pillar", "linger": "embers","multistage": true, "scar": "scorch", "hit_stop": 0.08 },
	"sig_leg_roar_of_time_dark":    { "kind": "legendary_3stage", "style": "pixel_beam", "linger": "shards","multistage": true, "scar": "scorch", "hit_stop": 0.08 },
	"sig_leg_psystrike_barrier":    { "kind": "legendary_3stage", "style": "pixel_beam", "linger": "sparkle","multistage": true, "scar": "crack", "hit_stop": 0.07 },
	"sig_leg_crystal_avalanche":    { "kind": "legendary_3stage", "style": "sky_pillar", "linger": "frost", "multistage": true, "scar": "crack",  "hit_stop": 0.07 },
	"sig_leg_hydro_steam":          { "kind": "legendary_3stage", "style": "pixel_beam", "linger": "spray", "multistage": true, "scar": "splash", "hit_stop": 0.07 },
	"sig_leg_burning_bulwark":      { "kind": "legendary_3stage", "style": "barrier_hex","linger": "embers","multistage": true, "scar": "scorch", "hit_stop": 0.04 },
	"sig_leg_thunderclap":          { "kind": "legendary_3stage", "style": "pixel_beam", "linger": "sparks","multistage": true, "scar": "scorch", "hit_stop": 0.07 },
	"sig_leg_photon_geyser":        { "kind": "legendary_3stage", "style": "sky_pillar", "linger": "sparkle","multistage": true, "scar": "scorch", "hit_stop": 0.07 },
	"sig_leg_sunsteel_strike":      { "kind": "legendary_3stage", "style": "lunge",      "linger": "sparks","multistage": true, "scar": "crack",  "hit_stop": 0.08 },
	"sig_leg_moongeist_beam":       { "kind": "legendary_3stage", "style": "pixel_beam", "linger": "wisp",  "multistage": true, "scar": "scorch", "hit_stop": 0.08 },
	"sig_leg_light_that_burns_the_sky": { "kind": "legendary_3stage", "style": "sky_pillar", "linger": "starlight", "multistage": true, "scar": "scorch", "hit_stop": 0.09 },
	# --- 5 Parameterized Chrono-Rift Legendary Archetypes ---
	"sig_arch_cosmic_beam":         { "kind": "chrono_archetype", "style": "pixel_beam", "linger": "sparkle","multistage": true, "scar": "scorch", "hit_stop": 0.08 },
	"sig_arch_meteor_dash":         { "kind": "chrono_archetype", "style": "lunge",      "linger": "sparks", "multistage": true, "scar": "crack",  "hit_stop": 0.08 },
	"sig_arch_blade_cleave":        { "kind": "chrono_archetype", "style": "rift_slash", "linger": "sparks", "multistage": true, "scar": "crack",  "hit_stop": 0.07 },
	"sig_arch_aura_pillar":         { "kind": "chrono_archetype", "style": "sky_pillar", "linger": "wisp",   "multistage": true, "scar": "scorch", "hit_stop": 0.07 },
	"sig_arch_prism_starburst":     { "kind": "chrono_archetype", "style": "starburst",  "linger": "shards", "multistage": true, "scar": "crack",  "hit_stop": 0.08 },

	# --- 13 Original Amber Epoch Legendary & Mythical 3-Stage Pixel VFX Choreographies ---
	"sig_orig_caldera_collapse":     { "kind": "legendary_3stage", "style": "sky_pillar",   "linger": "embers",    "multistage": true, "scar": "scorch", "hit_stop": 0.08 },
	"sig_orig_geyserwind_tempest":   { "kind": "legendary_3stage", "style": "vortex",       "linger": "wind",      "multistage": true, "scar": "crack",  "hit_stop": 0.07 },
	"sig_orig_stratosphere_plume":   { "kind": "legendary_3stage", "style": "sky_pillar",   "linger": "wind",      "multistage": true, "scar": "crack",  "hit_stop": 0.08 },
	"sig_orig_extinction_fang":      { "kind": "legendary_3stage", "style": "rift_slash",   "linger": "sparks",    "multistage": true, "scar": "crack",  "hit_stop": 0.08 },
	"sig_orig_permafrost_maelstrom": { "kind": "legendary_3stage", "style": "vortex",       "linger": "frost",     "multistage": true, "scar": "splash", "hit_stop": 0.07 },
	"sig_orig_voltaic_ambush":       { "kind": "legendary_3stage", "style": "rift_slash",   "linger": "sparks",    "multistage": true, "scar": "scorch", "hit_stop": 0.07 },
	"sig_orig_primordial_mire":      { "kind": "legendary_3stage", "style": "vortex",       "linger": "spores",    "multistage": true, "scar": "splash", "hit_stop": 0.07 },
	"sig_orig_cycad_bloom":          { "kind": "legendary_3stage", "style": "orbital_orbs", "linger": "leaves",    "multistage": true, "scar": "crack",  "hit_stop": 0.07 },
	"sig_orig_crucible_slam":        { "kind": "legendary_3stage", "style": "sky_pillar",   "linger": "shockwave", "multistage": true, "scar": "crack",  "hit_stop": 0.08 },
	"sig_orig_harmonic_gale":        { "kind": "legendary_3stage", "style": "pixel_beam",   "linger": "sparkle",   "multistage": true, "scar": "crack",  "hit_stop": 0.07 },
	"sig_orig_amber_requiem":        { "kind": "legendary_3stage", "style": "vortex",       "linger": "wisp",      "multistage": true, "scar": "scorch", "hit_stop": 0.07 },
	"sig_orig_epoch_stasis":         { "kind": "legendary_3stage", "style": "orbital_orbs", "linger": "shards",    "multistage": true, "scar": "crack",  "hit_stop": 0.07 },
	"sig_orig_impact_winter":        { "kind": "legendary_3stage", "style": "sky_pillar",   "linger": "embers",    "multistage": true, "scar": "scorch", "hit_stop": 0.08 },
	"sig_orig_primal_covenant":      { "kind": "legendary_3stage", "style": "pixel_beam",   "linger": "starlight", "multistage": true, "scar": "scorch", "hit_stop": 0.08 },
	"ultra_rift_entry":              { "kind": "cosmic_3stage",    "style": "wormhole",     "linger": "sparkle",   "multistage": true },
	"beast_boost_surge":             { "kind": "cosmic_3stage",    "style": "hex_surge",    "linger": "sparkle",   "multistage": true },
}

const BEAST_BOOST_STAT_COLORS: Dictionary = {
	"atk": Color("#FF4D4D"),
	"def": Color("#FFBE3B"),
	"spa": Color("#E040FB"),
	"spd": Color("#63E2FF"),
	"spe": Color("#FFE14D"),
}

const BESPOKE_SIGNATURE_MOVE_MAP: Dictionary = {
	# Starter Signature Moves
	"pyroclastic_drift": "sig_starter_pyroclastic",
	"flare_blitz":       "sig_starter_pyroclastic",
	"deluge_fang":       "sig_starter_deluge",
	"hydro_pump":        "sig_warden_abyssal_tide",
	"solar_beam":        "sig_starter_canopy",
	"wood_hammer":       "sig_starter_canopy",
	"leaf_blade":        "sig_starter_canopy",
	# Warden Ace Moves
	"earthquake":        "sig_warden_tectonic",
	"rock_slide":        "sig_warden_tectonic",
	"stone_edge":        "sig_warden_tectonic",
	"thunderbolt":       "sig_warden_storm_conduit",
	"thunder":           "sig_warden_storm_conduit",
	"volt_switch":       "sig_warden_storm_conduit",
	"scald":             "sig_warden_abyssal_tide",
	"surf":              "sig_warden_abyssal_tide",
	"ice_beam":          "sig_warden_permafrost",
	"blizzard":          "sig_warden_permafrost",
	"icicle_spear":      "sig_warden_permafrost",
	"sludge_bomb":       "sig_warden_spore_bloom",
	"giga_drain":        "sig_warden_spore_bloom",
	"dragon_claw":       "sig_warden_apex_wyrm",
	"draco_meteor":      "sig_warden_apex_wyrm",
	"outrage":           "sig_warden_apex_wyrm",
	"dragon_pulse":      "sig_warden_apex_wyrm",
	# Legacy Legendary & Anomaly Moves
	"fire_blast":        "sig_legendary_magma_rift",
	"flamethrower":      "sig_legendary_magma_rift",
	"heat_wave":         "sig_legendary_magma_rift",
	"precipice_blades":  "sig_legendary_magma_rift",
	"temporal_rift":     "sig_legendary_temporal",
	"psychic":           "sig_legendary_astral",
	"shadow_blast":      "sig_leg_shadow_blast",
	"shadow_storm":      "sig_anomaly_eclipse",
	"sacred_fire_plus":  "sig_leg_sacred_fire_plus",
	"roar_of_time_dark": "sig_leg_roar_of_time_dark",
	"psystrike_barrier": "sig_leg_psystrike_barrier",
	"crystal_avalanche": "sig_leg_crystal_avalanche",
	"hydro_steam":       "sig_leg_hydro_steam",
	"burning_bulwark":   "sig_leg_burning_bulwark",
	"thunderclap":       "sig_leg_thunderclap",
	# 15 Parameterized Chrono-Rift Legendary Archetype Signature Moves
	"eternabeam":        "sig_arch_cosmic_beam",
	"moongeist_beam":    "sig_leg_moongeist_beam",
	"oblivion_wing":     "sig_arch_cosmic_beam",
	"sunsteel_strike":   "sig_leg_sunsteel_strike",
	"photon_geyser":     "sig_leg_photon_geyser",
	"light_that_burns_the_sky": "sig_leg_light_that_burns_the_sky",
	"collision_course":  "sig_arch_meteor_dash",
	"electro_drift":     "sig_arch_meteor_dash",
	"behemoth_blade":    "sig_arch_blade_cleave",
	"behemoth_bash":     "sig_arch_blade_cleave",
	"sacred_sword":      "sig_arch_blade_cleave",
	"geomancy":          "sig_arch_aura_pillar",
	"thousand_arrows":   "sig_arch_aura_pillar",
	"natures_madness":   "sig_arch_aura_pillar",
	"tera_starstorm":    "sig_arch_prism_starburst",
	"aeroblast":         "sig_arch_prism_starburst",
	"crush_grip":        "sig_arch_prism_starburst",
	"crystal_prism_beam":"sig_anomaly_prism",
	"suppressor_bash":   "sig_anomaly_armor",
	# 12 Bespoke 3-Stage Legendary & Mythical Signatures
	"origin_pulse":      "sig_leg_origin_pulse",
	"dragon_ascent":     "sig_leg_dragon_ascent",
	"psycho_boost":      "sig_leg_psycho_boost",
	"blue_flare":        "sig_leg_blue_flare",
	"bolt_strike":       "sig_leg_bolt_strike",
	"roar_of_time":      "sig_leg_roar_of_time",
	"spacial_rend":      "sig_leg_spacial_rend",
	"shadow_force":      "sig_leg_shadow_force",
	"judgment":          "sig_leg_judgment",
	"psystrike":         "sig_leg_psystrike",
	"dark_void":         "sig_leg_dark_void",
	"doom_desire":       "sig_leg_doom_desire",
	"primordial_tri_flare": "sig_leg_primordial_tri_flare",
	# 13 Original Amber Epoch Legendary & Mythical Signatures
	"caldera_collapse":     "sig_orig_caldera_collapse",
	"geyserwind_tempest":   "sig_orig_geyserwind_tempest",
	"stratosphere_plume":   "sig_orig_stratosphere_plume",
	"extinction_fang":      "sig_orig_extinction_fang",
	"permafrost_maelstrom": "sig_orig_permafrost_maelstrom",
	"voltaic_ambush":       "sig_orig_voltaic_ambush",
	"primordial_mire":      "sig_orig_primordial_mire",
	"cycad_bloom":          "sig_orig_cycad_bloom",
	"crucible_slam":        "sig_orig_crucible_slam",
	"harmonic_gale":        "sig_orig_harmonic_gale",
	"amber_requiem":        "sig_orig_amber_requiem",
	"epoch_stasis":         "sig_orig_epoch_stasis",
	"impact_winter":        "sig_orig_impact_winter",
	"primal_covenant":      "sig_orig_primal_covenant",
}

## Maps Arceus Relic Plates & Elemental Held Relics to their dynamic Judgment element type!
const ARCEUS_PLATE_TYPE_MAP: Dictionary = {
	"flame_plate": "Fire",       "charred_relic": "Fire",      "molten_core": "Fire",
	"splash_plate": "Water",     "damp_amber_shard": "Water",  "abyssal_tide_orb": "Water",
	"zap_plate": "Electric",     "conductive_core": "Electric","accord_prism": "Electric",
	"meadow_plate": "Grass",     "canopy_relic": "Grass",
	"icicle_plate": "Ice",       "cryo_shard": "Ice",
	"fist_plate": "Fighting",    "summit_crest": "Fighting",
	"toxic_plate": "Poison",
	"earth_plate": "Ground",     "sinnoh_mythic_slate": "Ground",
	"sky_plate": "Flying",       "storm_glass_prism": "Flying",
	"mind_plate": "Psychic",     "resonance_amp": "Psychic",
	"insect_plate": "Bug",
	"stone_plate": "Rock",       "meteorite_core": "Rock",
	"spooky_plate": "Ghost",
	"draco_plate": "Dragon",     "dragons_cape": "Dragon",
	"dread_plate": "Dark",
	"iron_plate": "Steel",       "suppressor_plate": "Steel",
	"pixie_plate": "Fairy",      "grand_champions_seal": "Fairy",
}

static var _tex_cache: Dictionary = {}
static var _active_doom_sigils: Dictionary = {}
static var _tri_convergence_runs: Dictionary = {} # host_instance_id -> run_state Dictionary
static var _tri_convergence_seq_counter: int = 0
static var _pixel_slice_shader_cache: Shader = null
static var last_tri_convergence_telemetry: Dictionary = {}
static var last_shadow_vfx_telemetry: Dictionary = {}
static var _sig_registry_loaded: bool = false
static var _sig_registry_moves: Dictionary = {}
static var _sig_registry_species: Dictionary = {}
static var _sig_registry_archetypes: PackedStringArray = PackedStringArray()

const TRI_CONVERGENCE_STAGE1_SEC: float = 1.20
const TRI_CONVERGENCE_PARRY_CUE_SEC: float = 0.18 # Final 0.18s of Stage 1 (1.02s -> 1.20s)
const TRI_CONVERGENCE_STAGE3_FADE_SEC: float = 1.50


static func has_vfx_archetype(vfx_id: String) -> bool:
	return VFX_ARCHETYPES.has(vfx_id.strip_edges().to_lower())


static func get_vfx_archetype(vfx_id: String) -> Dictionary:
	var key := vfx_id.strip_edges().to_lower()
	if VFX_ARCHETYPES.has(key):
		return VFX_ARCHETYPES[key] as Dictionary
	return VFX_ARCHETYPES["phys_impact_burst"] as Dictionary


static func is_bespoke_signature_vfx(vfx_id: String) -> bool:
	var d := get_vfx_archetype(vfx_id)
	return bool(d.get("multistage", false))


static func is_legendary_3stage_move(move_id: String) -> bool:
	var k := move_id.strip_edges().to_lower()
	return (
		LEGENDARY_SIGNATURE_MOVE_IDS.has(k)
		or ORIGINAL_LEGENDARY_SIGNATURE_MOVE_IDS.has(k)
		or CHRONO_RIFT_ARCHETYPE_MOVE_IDS.has(k)
	)


static func resolve_vfx_id_for_move(mv: MoveVFXData) -> String:
	if mv == null:
		return "phys_impact_burst"
	var mid := mv.move_id.strip_edges().to_lower()
	if BESPOKE_SIGNATURE_MOVE_MAP.has(mid):
		return str(BESPOKE_SIGNATURE_MOVE_MAP[mid])

	if mv.category == MoveVFXData.Category.STATUS:
		if mv.sets_weather != 0:
			return "status_weather_sky"
		if mv.sets_terrain != 0 or mv.toggles_trick_room or mv.clears_hazards or mv.clears_own_hazards or mv.clears_all_hazards or mv.resets_all_stat_stages:
			return "status_terrain_field"
		if not mv.sets_hazard.is_empty():
			return "status_hazard_scatter"
		if mv.grants_protect or not mv.sets_screen.is_empty() or mv.creates_substitute:
			return "status_shield_barrier"
		if mv.heal_percent > 0.0 or mv.wish_delay > 0.0 or mv.cures_party_status:
			return "status_heal_pulse"
		if not mv.target_stat_changes.is_empty() or not mv.timed_target_debuff.is_empty() or mv.inflicts_status != 0 or not mv.status_effect.is_empty() or mv.applies_taunt or mv.traps_target or mv.applies_perish_song or mv.applies_encore_duration > 0.0 or mv.forces_target_switch:
			return "status_debuff_ring"
		return "status_buff_ring"

	if mv.category == MoveVFXData.Category.PHYSICAL:
		if mv.is_multi_hit or mv.max_hits > 1:
			return "phys_multi_barrage"
		if mv.vfx_style == "slash":
			return "phys_claw_slash"
		if mv.dash_telegraph_sec > 0.0 or mv.priority > 0:
			return "phys_lunge_shockwave"
		return "phys_impact_burst"

	if mv.is_sound_based:
		return "spec_sound_wave"
	if mv.vfx_style == "beam":
		return "spec_elemental_beam"
	if mv.vfx_style == "burst":
		return "spec_elemental_nova"
	return "spec_elemental_projectile"


static func resolve_sfx_id_for_move(mv: MoveVFXData) -> String:
	if mv == null:
		return "hit_normal"
	var mid := mv.move_id.strip_edges().to_lower()
	if mid in ["psycho_boost", "roar_of_time", "doom_desire", "origin_pulse", "judgment", "primordial_tri_flare", "geyserwind_tempest", "harmonic_gale", "primal_covenant", "impact_winter"]:
		return "beam_clash"
	if mid in ["dragon_ascent", "shadow_force", "spacial_rend", "bolt_strike", "blue_flare", "psystrike", "caldera_collapse", "extinction_fang", "permafrost_maelstrom", "voltaic_ambush", "primordial_mire", "cycad_bloom", "crucible_slam", "amber_requiem", "epoch_stasis"]:
		return "hit_super_effective"
	if mid == "dark_void":
		return "stat_down"
	if mv.category == MoveVFXData.Category.STATUS:
		if mv.heal_percent > 0.0 or mv.wish_delay > 0.0 or mv.cures_party_status:
			return "heal"
		if mv.grants_protect or not mv.sets_screen.is_empty() or mv.creates_substitute:
			return "guard_block"
		if mv.is_sound_based:
			return "sonic_ring"
		if not mv.target_stat_changes.is_empty() or not mv.timed_target_debuff.is_empty() or mv.inflicts_status != 0 or mv.applies_taunt:
			return "stat_down"
		return "stat_up"
	if mv.is_sound_based:
		return "sonic_ring"
	if mv.vfx_style == "beam":
		return "beam_clash"
	if mv.dash_telegraph_sec > 0.0 or mv.priority > 0:
		return "dodge_dash"
	if mv.power >= 95:
		return "hit_super_effective"
	return "hit_normal"


# ==============================================================================
# TRACKED NEAREST-NEIGHBOR VFX LAYER & ZERO-LEAK ACCOUNTING
# ==============================================================================

static func ensure_vfx_layer(host: Node) -> CanvasLayer:
	if host == null or not is_instance_valid(host):
		return null
	var existing := host.get_node_or_null(VFX_LAYER_NAME) as CanvasLayer
	if is_instance_valid(existing):
		return existing
	var layer := CanvasLayer.new()
	layer.name = VFX_LAYER_NAME
	layer.layer = VFX_LAYER_INDEX
	layer.process_mode = Node.PROCESS_MODE_PAUSABLE
	var root := Node2D.new()
	root.name = "VFXRoot"
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(root)
	host.add_child(layer)
	return layer


static func _get_vfx_root(layer: CanvasLayer) -> Node2D:
	if not is_instance_valid(layer):
		return null
	var r := layer.get_node_or_null("VFXRoot") as Node2D
	if is_instance_valid(r):
		return r
	r = Node2D.new()
	r.name = "VFXRoot"
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(r)
	return r


static func get_active_vfx_node_count(host: Node) -> int:
	if host == null or not is_instance_valid(host):
		return 0
	var layer := host.get_node_or_null(VFX_LAYER_NAME) as CanvasLayer
	if not is_instance_valid(layer):
		return 0
	var root := layer.get_node_or_null("VFXRoot") as Node2D
	if not is_instance_valid(root):
		return 0
	var count := 0
	for ch in root.get_children():
		if is_instance_valid(ch) and not ch.is_queued_for_deletion():
			count += 1
	return count


static func clear_all_active_vfx(host: Node) -> void:
	if host == null or not is_instance_valid(host):
		return
	var layer := host.get_node_or_null(VFX_LAYER_NAME) as CanvasLayer
	if is_instance_valid(layer):
		var root := layer.get_node_or_null("VFXRoot") as Node2D
		if is_instance_valid(root):
			for ch in root.get_children():
				ch.queue_free()
	_active_doom_sigils.clear()
	if host != null and is_instance_valid(host):
		var hid := host.get_instance_id()
		if _tri_convergence_runs.has(hid):
			var st: Dictionary = _tri_convergence_runs[hid] as Dictionary
			st["cancelled"] = true
			_cleanup_tri_convergence_nodes(st)
			_tri_convergence_runs.erase(hid)


static func _snap(v: Vector2) -> Vector2:
	return Vector2(floor(v.x), floor(v.y))


static func _project_arena_pos(stage: Node, xz: Vector2, y_off: float = 1.25) -> Vector2:
	if is_instance_valid(stage) and stage.has_method("project_fighter_screen_pos"):
		return _snap(stage.call("project_fighter_screen_pos", xz, y_off) as Vector2)
	return Vector2(192.0, 120.0)


# ==============================================================================
# PROCEDURAL NEAREST-NEIGHBOR PIXEL TEXTURE BUILDERS (ZERO BLUR)
# ==============================================================================

static func _make_pixel_orb_tex(core_col: Color, mid_col: Color, edge_col: Color, size_px: int = 16) -> ImageTexture:
	var key := "orb_%s_%s_%s_%d" % [core_col.to_html(false), mid_col.to_html(false), edge_col.to_html(false), size_px]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := float(size_px - 1) * 0.5
	var r_out := float(size_px) * 0.46
	var r_mid := float(size_px) * 0.34
	var r_core := float(size_px) * 0.20
	var dark_rim := edge_col.darkened(0.55)
	dark_rim.a = 1.0
	for y in range(size_px):
		for x in range(size_px):
			var d := Vector2(float(x) - c, float(y) - c).length()
			if d <= r_core:
				img.set_pixel(x, y, core_col)
			elif d <= r_mid:
				img.set_pixel(x, y, mid_col)
			elif d <= r_out:
				img.set_pixel(x, y, edge_col)
			elif d <= r_out + 1.05:
				img.set_pixel(x, y, dark_rim)
	# Crisp 2px specular glint at top-left
	var gx := maxi(1, int(c - r_core * 0.85))
	var gy := maxi(1, int(c - r_core * 0.85))
	img.set_pixel(gx, gy, Color("#FFFDF4"))
	if gx + 1 < size_px:
		img.set_pixel(gx + 1, gy, Color("#FFFDF4"))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _make_pixel_star_tex(core_col: Color, rim_col: Color, size_px: int = 15) -> ImageTexture:
	var key := "star_%s_%s_%d" % [core_col.to_html(false), rim_col.to_html(false), size_px]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var mid := int(size_px / 2)
	for i in range(size_px):
		var dist := absi(i - mid)
		var col := core_col if dist <= mid / 2 else rim_col
		img.set_pixel(mid, i, col)
		img.set_pixel(i, mid, col)
		if dist <= mid / 2:
			if mid - 1 >= 0:
				img.set_pixel(mid - 1, i, rim_col)
				img.set_pixel(i, mid - 1, rim_col)
			if mid + 1 < size_px:
				img.set_pixel(mid + 1, i, rim_col)
				img.set_pixel(i, mid + 1, rim_col)
	# Short diagonal tips
	for d in range(1, maxi(2, mid / 2)):
		var offsets: Array[Vector2i] = [Vector2i(d, d), Vector2i(-d, d), Vector2i(d, -d), Vector2i(-d, -d)]
		for s in offsets:
			var px: int = mid + s.x
			var py: int = mid + s.y
			if px >= 0 and px < size_px and py >= 0 and py < size_px:
				img.set_pixel(px, py, core_col if d == 1 else rim_col)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _make_pixel_sigil_tex(gold_col: Color, core_col: Color, size_px: int = 44) -> ImageTexture:
	var key := "sigil_%s_%s_%d" % [gold_col.to_html(false), core_col.to_html(false), size_px]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := float(size_px - 1) * 0.5
	var r_outer := float(size_px) * 0.45
	var r_inner := float(size_px) * 0.31
	var dark_outline := gold_col.darkened(0.62)
	dark_outline.a = 0.92
	for y in range(size_px):
		for x in range(size_px):
			var dx := float(x) - c
			var dy := float(y) - c
			var d := sqrt(dx * dx + dy * dy)
			if absf(d - r_outer) <= 0.95 or absf(d - r_inner) <= 0.80:
				img.set_pixel(x, y, gold_col)
			elif absf(d - (r_outer + 1.2)) <= 0.65:
				img.set_pixel(x, y, dark_outline)
			elif d < r_inner:
				# Crisp 8-point celestial star ribs inside sigil
				var ang := absf(fposmod(atan2(dy, dx), PI * 0.25) - PI * 0.125)
				if ang < 0.08 or d <= 3.2:
					img.set_pixel(x, y, core_col if d <= 5.5 else gold_col)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


# ==============================================================================
# SECTION 1: 5 MODULAR NEAREST-NEIGHBOR PIXEL VFX PRIMITIVES
# ==============================================================================

static func _spawn_pixel_beam(
	layer: CanvasLayer,
	from_pos: Vector2,
	to_pos: Vector2,
	core_color: Color,
	edge_color: Color,
	width_px: float,
	duration: float,
	jitter_px: float = 0.0,
	jitter_step_sec: float = 0.04,
	outer_color_override: Color = Color(0.0, 0.0, 0.0, 0.0),
	parent_override: Node = null
) -> Node2D:
	## Primitive 1: Scrolling pixel-stepped energy beam (psycho_boost, roar_of_time, doom_desire, shadow_blast).
	## When jitter_px > 0.0, renders a segmented jagged pixel beam with perpendicular jitter every jitter_step_sec!
	var host_parent: Node = parent_override if is_instance_valid(parent_override) else _get_vfx_root(layer)
	if not is_instance_valid(host_parent):
		return null

	var container := Node2D.new()
	container.name = "PixelBeamVFX"
	container.position = _snap(from_pos)
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host_parent.add_child(container)

	var delta := to_pos - from_pos
	var dist := maxf(24.0, delta.length())
	var ang := delta.angle()
	container.rotation = ang

	# Prefer hand-crafted HD-2D seamless scrolling pixel-art beam sprite over raw Polygon2D stripes!
	var beam_tex := PixelBattleVFX.get_hd2d_beam_texture("", edge_color)
	if beam_tex != null:
		var b_sprite := Sprite2D.new()
		b_sprite.texture = beam_tex
		b_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b_sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		b_sprite.centered = false
		b_sprite.region_enabled = true
		b_sprite.region_rect = Rect2(0.0, 0.0, dist, 64.0)
		var sy := clampf(width_px / 22.0, 0.45, 1.65)
		b_sprite.scale = Vector2(1.0, sy)
		b_sprite.position = Vector2(0.0, -32.0 * sy)
		b_sprite.modulate = Color.WHITE.lerp(edge_color.lightened(0.30), 0.25)
		container.add_child(b_sprite)

		var tip_sheet := PixelBattleVFX.get_hd2d_status_sheet("legendary")
		var tip_sp: Sprite2D = null
		if tip_sheet != null:
			tip_sp = Sprite2D.new()
			tip_sp.texture = tip_sheet
			tip_sp.hframes = 4
			tip_sp.vframes = 1
			tip_sp.frame = 0
			tip_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tip_sp.position = Vector2(dist, 0.0)
			tip_sp.scale = Vector2(1.15, 1.15)
			tip_sp.modulate = Color.WHITE.lerp(core_color, 0.25)
			container.add_child(tip_sp)

		if container.is_inside_tree():
			var tw_hd := container.create_tween()
			tw_hd.set_parallel(true)
			container.scale = Vector2(0.12, 0.28)
			tw_hd.tween_property(container, "scale", Vector2(1.0, 1.0), minf(0.08, duration * 0.28)).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			tw_hd.tween_method(func(t: float) -> void:
				if is_instance_valid(b_sprite):
					b_sprite.region_rect = Rect2(-floorf(t * 360.0), 0.0, dist, 64.0)
				if is_instance_valid(tip_sp):
					tip_sp.frame = clampi(int(floor((t / maxf(0.05, duration)) * 4.0)), 0, 3)
			, 0.0, duration, duration)
			tw_hd.chain().tween_property(container, "scale:y", 0.0, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw_hd.chain().tween_callback(func() -> void:
				if is_instance_valid(container):
					container.queue_free()
			)
		return container

	var w_outer := maxf(6.0, round(width_px))
	var w_mid := maxf(4.0, round(width_px * 0.62))
	var w_core := 2.0 if jitter_px > 0.0 else maxf(2.0, round(width_px * 0.34))

	# Outer dark pixel border -> Edge band -> Core beam (all crisp nearest-neighbor Polygon2D!)
	var rim_col := outer_color_override if outer_color_override.a > 0.01 else edge_color.darkened(0.55)
	if outer_color_override.a <= 0.01:
		rim_col.a = 0.90
	var bands: Array[Dictionary] = [
		{ "h": w_outer + 4.0, "col": rim_col },
		{ "h": w_outer,       "col": edge_color.darkened(0.28) if jitter_px > 0.0 else edge_color },
		{ "h": w_mid,         "col": edge_color if jitter_px > 0.0 else edge_color.lerp(core_color, 0.55) },
		{ "h": w_core,        "col": core_color },
	]
	var beam_polys: Array[Polygon2D] = []
	var band_heights: Array[float] = []
	var seg_count := 10 if jitter_px > 0.0 else 1
	var build_ribbon := func(hh: float, step_seed: int) -> PackedVector2Array:
		var top_pts := PackedVector2Array()
		var bot_pts := PackedVector2Array()
		for si in range(seg_count + 1):
			var u := float(si) / float(seg_count)
			var sx: float = roundf(u * dist)
			var jy := 0.0
			if jitter_px > 0.0 and si > 0 and si < seg_count:
				var h_val: int = absi((si * 37 + step_seed * 19 + 7) % 5) - 2
				jy = roundf(clampf(float(h_val), -1.0, 1.0) * jitter_px)
			top_pts.append(Vector2(sx, jy - hh))
			bot_pts.append(Vector2(sx, jy + hh))
		var poly_pts := PackedVector2Array()
		for p in top_pts:
			poly_pts.append(p)
		for bi in range(bot_pts.size() - 1, -1, -1):
			poly_pts.append(bot_pts[bi])
		return poly_pts

	for b in bands:
		var hh := float(b["h"]) * 0.5
		var poly := Polygon2D.new()
		poly.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		poly.color = b["col"] as Color
		poly.polygon = build_ribbon.call(hh, 0)
		container.add_child(poly)
		beam_polys.append(poly)
		band_heights.append(hh)

	# Scrolling pixel chevron segments along beam length
	var chevrons: Array[Polygon2D] = []
	var chev_count := maxi(5, int(dist / 22.0))
	for ci in range(chev_count):
		var ch := Polygon2D.new()
		ch.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ch.color = Color("#FFFDF4") if ci % 2 == 0 else core_color.lightened(0.28)
		var ch_h := w_mid * 0.55
		ch.polygon = PackedVector2Array([
			Vector2(-4.0, -ch_h),
			Vector2(2.0, -ch_h),
			Vector2(8.0, 0.0),
			Vector2(2.0, ch_h),
			Vector2(-4.0, ch_h),
			Vector2(1.0, 0.0),
		])
		ch.position = Vector2(float(ci) * (dist / float(chev_count)), 0.0)
		container.add_child(ch)
		chevrons.append(ch)

	# Muzzle star flare + Impact star flare
	var star_tex := _make_pixel_star_tex(core_color, edge_color, 19)
	var muzzle := Sprite2D.new()
	muzzle.texture = star_tex
	muzzle.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	muzzle.scale = Vector2(1.4, 1.4)
	container.add_child(muzzle)

	var tip := Sprite2D.new()
	tip.texture = star_tex
	tip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tip.position = Vector2(dist, 0.0)
	tip.scale = Vector2(2.2, 2.2)
	container.add_child(tip)

	if container.is_inside_tree():
		var tw := container.create_tween()
		tw.set_parallel(true)
		container.scale = Vector2(0.08, 0.25)
		tw.tween_property(container, "scale", Vector2(1.0, 1.0), minf(0.08, duration * 0.28)).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		var last_j_step := { "val": 0 }
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(container):
				return
			var step_scroll: float = floorf(t * 260.0)
			if jitter_px > 0.0:
				var j_step := int(floor(t / maxf(0.015, jitter_step_sec)))
				if j_step != int(last_j_step["val"]):
					last_j_step["val"] = j_step
					for pi in range(beam_polys.size()):
						if is_instance_valid(beam_polys[pi]):
							beam_polys[pi].polygon = build_ribbon.call(band_heights[pi], j_step)
			for idx in range(chevrons.size()):
				var cnode := chevrons[idx]
				if is_instance_valid(cnode):
					var base_x := float(idx) * (dist / float(chevrons.size()))
					cnode.position.x = floor(fposmod(base_x + step_scroll, dist))
					if jitter_px > 0.0:
						var cy_j := ((idx + int(last_j_step["val"])) % 3 - 1) * jitter_px * 0.5
						cnode.position.y = round(cy_j)
			if is_instance_valid(tip):
				var p_sc := 1.9 + sin(t * 36.0) * 0.45
				tip.scale = Vector2(p_sc, p_sc)
				tip.rotation = floor(t * 14.0) * 0.39
		, 0.0, duration, duration)
		tw.chain().tween_property(container, "scale:y", 0.0, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(func() -> void:
			if is_instance_valid(container):
				container.queue_free()
		)
	return container


static func _spawn_orbital_orbs(
	layer: CanvasLayer,
	caster_pos: Vector2,
	target_pos: Vector2,
	count: int,
	color_palette: Array[Color],
	duration: float = 0.56
) -> Node2D:
	## Primitive 2: Arcing multi-hit pixel energy spheres (origin_pulse, judgment).
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return null

	var container := Node2D.new()
	container.name = "OrbitalOrbsVFX"
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(container)

	var core_c: Color = color_palette[0] if color_palette.size() > 0 else Color("#FFFDF0")
	var mid_c: Color = color_palette[1] if color_palette.size() > 1 else Color("#4CC8FF")
	var edge_c: Color = color_palette[2] if color_palette.size() > 2 else Color("#1864D8")
	var orb_tex := _make_pixel_orb_tex(core_c, mid_c, edge_c, 16)
	var splash_tex := _make_pixel_star_tex(core_c, mid_c, 17)

	var safe_count := clampi(count, 2, 10)
	var mid_pt := (caster_pos + target_pos) * 0.5
	var max_end := 0.0

	for i in range(safe_count):
		var orb := Sprite2D.new()
		orb.texture = orb_tex
		orb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		orb.position = _snap(caster_pos)
		container.add_child(orb)

		# Crisp 4-step pixel comet afterimage trail ghosts
		var trail: Array[Sprite2D] = []
		for ti in range(4):
			var tr := Sprite2D.new()
			tr.texture = orb_tex
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tr.scale = Vector2(0.80 - float(ti) * 0.16, 0.80 - float(ti) * 0.16)
			tr.modulate = Color(mid_c.r, mid_c.g, mid_c.b, 0.62 - float(ti) * 0.13)
			tr.position = _snap(caster_pos)
			container.add_child(tr)
			trail.append(tr)

		var frac := (float(i) / float(maxi(1, safe_count - 1))) - 0.5
		var arc_h := -56.0 - absf(frac) * 34.0 - (14.0 if i % 2 == 0 else 0.0)
		var ctrl_pt := mid_pt + Vector2(frac * 56.0, arc_h)
		var tgt_jitter := target_pos + Vector2(roundf(frac * 26.0), roundf(sin(float(i) * 1.9) * 12.0))
		var delay := float(i) * 0.032
		var flight := clampf(duration * 0.62, 0.24, maxf(0.24, duration - delay - 0.14))
		max_end = maxf(max_end, delay + flight + 0.16)

		if container.is_inside_tree():
			var tw := container.create_tween()
			if delay > 0.0:
				tw.tween_interval(delay)
			tw.tween_method(func(u: float) -> void:
				if not is_instance_valid(orb):
					return
				var ua := clampf(pow(u, 0.92), 0.0, 1.0)
				var inv := 1.0 - ua
				var p := inv * inv * caster_pos + 2.0 * inv * ua * ctrl_pt + ua * ua * tgt_jitter
				orb.position = _snap(p)
				var sc := 0.86 + sin(ua * PI) * 0.44
				orb.scale = Vector2(sc, sc)
				for ti in range(trail.size()):
					var tu := clampf(ua - float(ti + 1) * 0.075, 0.0, 1.0)
					var tinv := 1.0 - tu
					var tp := tinv * tinv * caster_pos + 2.0 * tinv * tu * ctrl_pt + tu * tu * tgt_jitter
					if is_instance_valid(trail[ti]):
						trail[ti].position = _snap(tp)
			, 0.0, 1.0, flight).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.tween_callback(func() -> void:
				if is_instance_valid(orb):
					orb.texture = splash_tex
					orb.position = _snap(tgt_jitter)
					orb.scale = Vector2(1.55, 1.55)
				for tr in trail:
					if is_instance_valid(tr):
						tr.visible = false
			)
			tw.tween_property(orb, "modulate:a", 0.0, 0.13)

	if container.is_inside_tree():
		var cleanup_tw := container.create_tween()
		cleanup_tw.tween_interval(max_end + 0.03)
		cleanup_tw.tween_callback(func() -> void:
			if is_instance_valid(container):
				container.queue_free()
		)
	return container


static func _spawn_rift_slash(
	layer: CanvasLayer,
	target_pos: Vector2,
	angle_deg: float,
	core_color: Color,
	glow_color: Color,
	duration: float = 0.46,
	parent_override: Node = null
) -> Node2D:
	## Primitive 3: Diagonal spatial/shadow rift tear with crisp snap-shut aftermath
	## (spacial_rend, shadow_force, bolt_strike accent, blade_cleave archetype).
	var host_parent: Node = parent_override if is_instance_valid(parent_override) else _get_vfx_root(layer)
	if not is_instance_valid(host_parent):
		return null

	var container := Node2D.new()
	container.name = "RiftSlashVFX"
	container.position = _snap(target_pos)
	container.rotation_degrees = angle_deg
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host_parent.add_child(container)

	# Prefer hand-crafted 4-frame HD-2D crescent blade slash over raw untextured Polygon2D shards!
	var slash_sheet := PixelBattleVFX.get_hd2d_action_sheet("slash")
	if slash_sheet != null:
		var sp_s := Sprite2D.new()
		sp_s.texture = slash_sheet
		sp_s.hframes = 4
		sp_s.vframes = 1
		sp_s.frame = 0
		sp_s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp_s.scale = Vector2(2.2, 2.2)
		sp_s.modulate = Color.WHITE.lerp(glow_color.lightened(0.28), 0.36)
		container.add_child(sp_s)
		if container.is_inside_tree():
			var tw_s := container.create_tween()
			tw_s.tween_method(func(u: float) -> void:
				if is_instance_valid(sp_s):
					sp_s.frame = clampi(int(floor(u * 4.0)), 0, 3)
					if u > 0.78:
						sp_s.modulate.a = clampf((1.0 - u) / 0.22, 0.0, 1.0)
			, 0.0, 1.0, maxf(0.26, duration))
			tw_s.tween_callback(func() -> void:
				if is_instance_valid(container):
					container.queue_free()
			)
		return container

	# Outer serrated dimensional glow jagged tear
	var outer := Polygon2D.new()
	outer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	outer.color = glow_color
	outer.polygon = PackedVector2Array([
		Vector2(-62.0, 0.0),
		Vector2(-38.0, -7.0),
		Vector2(-18.0, -4.0),
		Vector2(-2.0, -14.0),
		Vector2(14.0, -6.0),
		Vector2(36.0, -11.0),
		Vector2(62.0, 0.0),
		Vector2(34.0, 9.0),
		Vector2(16.0, 5.0),
		Vector2(0.0, 14.0),
		Vector2(-16.0, 7.0),
		Vector2(-38.0, 10.0),
	])
	container.add_child(outer)

	# Inner void/crystalline fracture core
	var inner := Polygon2D.new()
	inner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	inner.color = core_color
	inner.polygon = PackedVector2Array([
		Vector2(-54.0, 0.0),
		Vector2(-28.0, -4.0),
		Vector2(-4.0, -9.0),
		Vector2(20.0, -4.0),
		Vector2(54.0, 0.0),
		Vector2(22.0, 5.0),
		Vector2(0.0, 9.0),
		Vector2(-26.0, 5.0),
	])
	container.add_child(inner)

	# Sharp white-hot razor seam running center of tear
	var seam := Polygon2D.new()
	seam.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	seam.color = Color("#FFFDF6")
	seam.polygon = PackedVector2Array([
		Vector2(-58.0, -1.0),
		Vector2(58.0, -1.0),
		Vector2(58.0, 1.0),
		Vector2(-58.0, 1.0),
	])
	container.add_child(seam)

	# Crackling fracture shards shooting perpendicular off the rift
	var shards: Array[Polygon2D] = []
	for si in range(8):
		var sh := Polygon2D.new()
		sh.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sh.color = Color("#FFF8E8") if si % 2 == 0 else glow_color.lightened(0.22)
		var sx := -42.0 + float(si) * 12.0
		var sy := -10.0 if si % 2 == 0 else 10.0
		sh.polygon = PackedVector2Array([Vector2(-2, -2), Vector2(3, -1), Vector2(1, 3), Vector2(-2, 2)])
		sh.position = Vector2(sx, sy)
		container.add_child(sh)
		shards.append(sh)

	if container.is_inside_tree():
		container.scale = Vector2(0.05, 0.10)
		var tw := container.create_tween()
		# Rapid violent slice open
		tw.tween_property(container, "scale", Vector2(1.12, 1.18), 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		# Hold vibrating jagged rift open
		var hold := maxf(0.14, duration - 0.22)
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(container):
				return
			var jit: float = roundf(sin(t * 72.0) * 1.5)
			container.scale = Vector2(1.06 + sin(t * 44.0) * 0.05, 1.05 + jit * 0.06)
			for idx in range(shards.size()):
				if is_instance_valid(shards[idx]):
					var dir_y := -1.0 if idx % 2 == 0 else 1.0
					shards[idx].position.y = floor(dir_y * (10.0 + t * 44.0))
		, 0.0, hold, hold)
		# Snap-shut aftermath!
		tw.tween_property(container, "scale", Vector2(1.22, 0.04), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.tween_property(container, "modulate:a", 0.0, 0.06)
		tw.tween_callback(func() -> void:
			if is_instance_valid(container):
				container.queue_free()
		)
	return container


static func _spawn_sky_pillar(
	layer: CanvasLayer,
	target_pos: Vector2,
	color_palette: Array[Color],
	hit_stop_sec: float = 0.06,
	host_arena: Node = null,
	duration: float = 0.54,
	erupt_upward: bool = false,
	parent_override: Node = null
) -> Node2D:
	## Primitive 4: Top-down meteoric/celestial pixel column crashing onto target_pos OR
	## erupting upward from target_pos (sacred_fire_plus, dragon_ascent, judgment, doom_desire).
	var host_parent: Node = parent_override if is_instance_valid(parent_override) else _get_vfx_root(layer)
	if not is_instance_valid(host_parent):
		return null

	var core_c: Color = color_palette[0] if color_palette.size() > 0 else Color("#FFFDF0")
	var mid_c: Color = color_palette[1] if color_palette.size() > 1 else Color("#4CE892")
	var edge_c: Color = color_palette[2] if color_palette.size() > 2 else Color("#1C8C52")
	var dark_edge: Color = color_palette[3] if color_palette.size() > 3 else edge_c.darkened(0.50)
	if color_palette.size() <= 3:
		dark_edge.a = 0.85

	var container := Node2D.new()
	container.name = "SkyPillarVFX"
	container.position = _snap(target_pos)
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host_parent.add_child(container)

	var top_y := -target_pos.y - 24.0

	# Vertical stepped pixel pillar bands (supports 4-tier palettes like Sacred Fire+: #4A0E4E -> #E63946 -> #FF9F1C -> #FFF3B0!)
	var bands: Array[Dictionary] = [
		{ "w": 48.0, "col": dark_edge },
		{ "w": 38.0, "col": edge_c },
		{ "w": 24.0, "col": mid_c },
		{ "w": 11.0, "col": core_c },
	]
	for b in bands:
		var hw := float(b["w"]) * 0.5
		var p := Polygon2D.new()
		p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		p.color = b["col"] as Color
		p.polygon = PackedVector2Array([
			Vector2(-hw, top_y),
			Vector2(hw, top_y),
			Vector2(hw, 6.0),
			Vector2(-hw, 6.0),
		])
		container.add_child(p)

	# Extra jagged alternating pixel flame strips along the pillar flanks when erupting upward
	var flame_strips: Array[Polygon2D] = []
	if erupt_upward:
		var strip_cols: Array[Color] = [dark_edge, edge_c, mid_c, core_c]
		for fsi in range(12):
			var fs_poly := Polygon2D.new()
			fs_poly.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			fs_poly.color = strip_cols[fsi % strip_cols.size()]
			var side_sign := -1.0 if (fsi % 2 == 0) else 1.0
			var strip_x := side_sign * (12.0 + float((fsi / 2) % 3) * 7.0)
			var strip_h := 16.0 + float(fsi % 3) * 8.0
			fs_poly.polygon = PackedVector2Array([
				Vector2(-2.0, 0.0),
				Vector2(0.0, -strip_h),
				Vector2(3.0, -strip_h * 0.45),
				Vector2(2.0, 0.0),
			])
			fs_poly.position = Vector2(round(strip_x), round(-float(fsi) * 14.0))
			container.add_child(fs_poly)
			flame_strips.append(fs_poly)

	# Concentric isometric ground shockwave rings around impact base
	var ring_nodes: Array[Polygon2D] = []
	for ri in range(3):
		var ring := Polygon2D.new()
		ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ring.color = core_c if ri == 0 else (mid_c if ri == 1 else edge_c)
		var pts := PackedVector2Array()
		var rx := 22.0 + float(ri) * 14.0
		var ry := rx * 0.36
		for seg in range(16):
			var a := (float(seg) / 16.0) * TAU
			pts.append(Vector2(round(cos(a) * rx), round(sin(a) * ry + 4.0)))
		ring.polygon = pts
		ring.modulate.a = 0.82 - float(ri) * 0.22
		container.add_child(ring)
		ring_nodes.append(ring)

	# Speed-streaks & exploding pixel debris chunks
	var streaks: Array[Polygon2D] = []
	for si in range(10):
		var st := Polygon2D.new()
		st.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		st.color = core_c if si % 2 == 0 else mid_c.lightened(0.25)
		st.polygon = PackedVector2Array([Vector2(-1, -10), Vector2(1, -10), Vector2(1, 10), Vector2(-1, 10)])
		st.position = Vector2(-22.0 + float(si) * 4.8, top_y * 0.5 + float(si % 3) * 28.0)
		container.add_child(st)
		streaks.append(st)

	var debris: Array[Polygon2D] = []
	for di in range(10):
		var db := Polygon2D.new()
		db.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		db.color = core_c if di % 3 == 0 else (mid_c if di % 3 == 1 else edge_c)
		db.polygon = PackedVector2Array([Vector2(-2, -2), Vector2(2, -2), Vector2(2, 2), Vector2(-2, 2)])
		db.position = Vector2(0.0, 2.0)
		container.add_child(db)
		debris.append(db)

	# Trigger localized hit-stop & camera micro-shake if arena provided
	if hit_stop_sec > 0.0 and is_instance_valid(host_arena) and host_arena.has_method("trigger_hit_stop"):
		host_arena.call("trigger_hit_stop", hit_stop_sec)
	if is_instance_valid(host_arena):
		var stg: Variant = host_arena.get("hd2d_stage") if "hd2d_stage" in host_arena else null
		if stg != null and is_instance_valid(stg) and stg.has_method("add_shake"):
			stg.call("add_shake", 0.42, 0.18, Vector2(0.0, 1.0))

	if container.is_inside_tree():
		container.scale = Vector2(0.45, 0.06) if erupt_upward else Vector2(0.18, 0.08)
		var tw := container.create_tween()
		tw.tween_property(container, "scale", Vector2(1.06, 1.0), 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		var hold := maxf(0.12, duration - 0.18)
		var span_h := maxf(40.0, absf(top_y))
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(container):
				return
			container.scale.x = 1.0 + sin(t * 52.0) * 0.07
			for ri in range(ring_nodes.size()):
				if is_instance_valid(ring_nodes[ri]):
					var rsc := 0.85 + t * (1.25 + float(ri) * 0.35)
					ring_nodes[ri].scale = Vector2(rsc, rsc)
			for si in range(streaks.size()):
				if is_instance_valid(streaks[si]):
					if erupt_upward:
						streaks[si].position.y = floor(fposmod(streaks[si].position.y - 20.0 - top_y, span_h) + top_y)
					else:
						streaks[si].position.y = floor(fposmod(streaks[si].position.y + 18.0 - top_y, span_h) + top_y)
			for fsi in range(flame_strips.size()):
				if is_instance_valid(flame_strips[fsi]):
					flame_strips[fsi].position.y = floor(fposmod(flame_strips[fsi].position.y - 16.0 - top_y, span_h) + top_y)
			for di in range(debris.size()):
				if is_instance_valid(debris[di]):
					var da := (float(di) / float(debris.size())) * TAU + 0.3
					var spd := 36.0 + float(di % 3) * 18.0
					debris[di].position = _snap(Vector2(cos(da) * spd * t, sin(da) * spd * 0.42 * t - t * (1.0 - t) * 58.0))
		, 0.0, hold, hold)
		tw.tween_property(container, "scale:x", 0.0, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			if is_instance_valid(container):
				container.queue_free()
		)
	return container


static func _spawn_elemental_vortex(
	layer: CanvasLayer,
	target_pos: Vector2,
	color_palette: Array[Color],
	is_rising: bool = true,
	duration: float = 0.56
) -> Node2D:
	## Primitive 5: Spiraling pixel flame/lightning/void/psychic column
	## (blue_flare, bolt_strike, dark_void, psystrike).
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return null

	var core_c: Color = color_palette[0] if color_palette.size() > 0 else Color("#F4FCFF")
	var mid_c: Color = color_palette[1] if color_palette.size() > 1 else Color("#38A4FF")
	var edge_c: Color = color_palette[2] if color_palette.size() > 2 else Color("#184CD8")

	var container := Node2D.new()
	container.name = "ElementalVortexVFX"
	container.position = _snap(target_pos)
	container.z_index = -1 # Frames target cleanly behind foreground rift tears & star bursts!
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(container)

	# Translucent central funnel aura (keeps target creature silhouette readable!)
	var core_col_poly := Polygon2D.new()
	core_col_poly.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	core_col_poly.color = Color(edge_c.r, edge_c.g, edge_c.b, 0.42)
	core_col_poly.polygon = PackedVector2Array([
		Vector2(-15.0, -64.0),
		Vector2(15.0, -64.0),
		Vector2(8.0, 8.0),
		Vector2(-8.0, 8.0),
	])
	container.add_child(core_col_poly)

	# 7 Sleek diagonal/crescent spiral pixel energy wisps wrapping the funnel
	var ribbons: Array[Polygon2D] = []
	for ri in range(7):
		var rb := Polygon2D.new()
		rb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var base_rc: Color = core_c if ri % 3 == 0 else (mid_c if ri % 3 == 1 else edge_c)
		rb.color = Color(base_rc.r, base_rc.g, base_rc.b, 0.78)
		var w := 12.0 + float(ri) * 3.0 if is_rising else 28.0 - float(ri) * 2.2
		var h := 2.5
		rb.polygon = PackedVector2Array([
			Vector2(-w, 1.5),
			Vector2(-w * 0.4, -h),
			Vector2(w, -1.5),
			Vector2(w * 0.45, h),
		])
		rb.position = Vector2(0.0, 4.0 - float(ri) * 8.5)
		container.add_child(rb)
		ribbons.append(rb)

	# 16 Orbiting nearest-neighbor pixel sparks / flames / void motes
	var motes: Array[Polygon2D] = []
	for mi in range(16):
		var mt := Polygon2D.new()
		mt.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mt.color = core_c if mi % 2 == 0 else mid_c
		var sz := 2.5 if mi % 3 == 0 else 1.5
		mt.polygon = PackedVector2Array([Vector2(-sz, -sz), Vector2(sz, -sz), Vector2(sz, sz), Vector2(-sz, sz)])
		container.add_child(mt)
		motes.append(mt)

	if container.is_inside_tree():
		container.scale = Vector2(0.25, 0.25)
		var tw := container.create_tween()
		tw.tween_property(container, "scale", Vector2(1.0, 1.0), 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		var body_dur := maxf(0.16, duration - 0.19)
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(container):
				return
			var dir_sign := 1.0 if is_rising else -1.0
			for ri in range(ribbons.size()):
				if is_instance_valid(ribbons[ri]):
					var ph := t * 22.0 * dir_sign + float(ri) * 0.92
					ribbons[ri].position.x = floorf(sin(ph) * (5.0 + float(ri) * 1.0))
					var base_y := 4.0 - float(ri) * 8.5
					var shift_y := fposmod(t * 58.0, 17.0) * (-1.0 if is_rising else 1.0)
					ribbons[ri].position.y = floorf(base_y + shift_y)
					ribbons[ri].scale.x = 0.72 + absf(cos(ph)) * 0.34
			for mi in range(motes.size()):
				if is_instance_valid(motes[mi]):
					var a := t * 14.0 * dir_sign + float(mi) * (TAU / float(motes.size()))
					var rad := (16.0 + float(mi % 4) * 6.5) * (1.0 - t * 0.40 if not is_rising else (0.78 + t * 0.48))
					var my := 4.0 - float(mi) * 4.4 + (t * -28.0 if is_rising else t * 20.0)
					motes[mi].position = _snap(Vector2(cos(a) * rad, my + sin(a) * 3.5))
		, 0.0, body_dur, body_dur)
		tw.tween_property(container, "scale", Vector2(1.12 if is_rising else 0.08, 0.05), 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			if is_instance_valid(container):
				container.queue_free()
		)
	return container


# ==============================================================================
# SECTION 2: SPECIAL MECHANIC HOOKS
# ==============================================================================

static func resolve_arceus_plate_palette(caster_battler: Node, move_data: MoveVFXData = null) -> Dictionary:
	## Dynamic Plate Tinting (judgment): inspects Arceus's equipped Relic Plate (all 17 Plates
	## via MultitypeHelper & res://data/legendary_forms.json) AND active element_type at cast
	## time to tint Stage 1 halo + Stage 2 meteors/pillar + Stage 3 starlight motes!
	var held := MultitypeHelper.extract_held_item_id(caster_battler)
	if not held.is_empty() and MultitypeHelper.is_plate(held):
		var plate_elem := MultitypeHelper.resolve_arceus_display_type(held)
		var jp: Array[Color] = MultitypeHelper.resolve_judgment_palette(held)
		return {
			"element": plate_elem,
			"base": jp[0],
			"judgment_palette": jp,
			"palette": [jp[2], jp[1], jp[0]] as Array[Color],
		}

	var elem := "Normal"
	var custom_plate_col := Color(-1.0, -1.0, -1.0, 1.0)
	if caster_battler != null and is_instance_valid(caster_battler):
		if not held.is_empty() and LegendaryFormManager.is_arceus_plate(held):
			var pdata := LegendaryFormManager.get_arceus_plate_data(held)
			elem = str(pdata.get("element", "Normal"))
			var hex_s := str(pdata.get("accent_color", ""))
			if not hex_s.is_empty():
				custom_plate_col = Color(hex_s)
		elif not held.is_empty() and ARCEUS_PLATE_TYPE_MAP.has(held):
			elem = str(ARCEUS_PLATE_TYPE_MAP[held])
		elif "types" in caster_battler:
			var ts: Variant = caster_battler.get("types")
			if ts is Array and not (ts as Array).is_empty():
				var first_t := str((ts as Array)[0]).strip_edges()
				if not first_t.is_empty() and MoveDatabase.TYPE_COLORS.has(first_t):
					elem = first_t
	if elem == "Normal" and move_data != null and not move_data.element_type.is_empty() and move_data.element_type != "Normal":
		elem = move_data.element_type

	if elem == "Normal" and custom_plate_col.r < 0.0:
		var def_jp: Array[Color] = MultitypeHelper.resolve_judgment_palette("")
		return {
			"element": "Normal",
			"base": def_jp[0],
			"judgment_palette": def_jp,
			"palette": [def_jp[2], def_jp[1], def_jp[0]] as Array[Color],
		}

	var base_col: Color = custom_plate_col if custom_plate_col.r >= 0.0 else (MoveDatabase.TYPE_COLORS.get(elem, Color("#E6B800")) as Color)
	var core_col := base_col.lerp(Color("#FFFDF4"), 0.72)
	var mid_col := base_col.lightened(0.14)
	var edge_col := base_col.darkened(0.24)
	return {
		"element": elem,
		"base": base_col,
		"judgment_palette": [edge_col, mid_col, core_col] as Array[Color],
		"palette": [core_col, mid_col, edge_col] as Array[Color],
	}


static func lock_doom_desire_sigil(
	host_arena: Node,
	stage: Node,
	target_xz: Vector2,
	target_key: String = "default"
) -> Node2D:
	## Delayed Sky-Strike Hook (doom_desire Stage 1): locks a rotating golden pixel star-sigil
	## onto the target's tile immediately on cast, held until Stage 2 twin solar beams strike!
	var layer := ensure_vfx_layer(host_arena)
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return null

	# Clean any stale sigil on the same target
	if _active_doom_sigils.has(target_key):
		var old_n: Variant = _active_doom_sigils[target_key]
		if old_n is Node and is_instance_valid(old_n):
			(old_n as Node).queue_free()

	var pos := _project_arena_pos(stage, target_xz, 0.25)
	var sigil := Sprite2D.new()
	sigil.name = "DoomDesireTileSigil_%s" % target_key
	sigil.texture = _make_pixel_sigil_tex(Color("#FFE45C"), Color("#FFFDF0"), 44)
	sigil.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sigil.position = _snap(pos)
	sigil.scale = Vector2(1.35, 0.52) # Perspective-squashed onto the arena tile!
	vfx_root.add_child(sigil)
	_active_doom_sigils[target_key] = sigil

	if sigil.is_inside_tree():
		var tw := sigil.create_tween()
		tw.set_loops(6)
		tw.tween_property(sigil, "modulate", Color(1.0, 0.96, 0.72, 1.0), 0.14)
		tw.tween_property(sigil, "modulate", Color(0.95, 0.78, 0.34, 0.72), 0.14)
	return sigil


static func _spawn_tri_flare_orbit(
	layer: CanvasLayer,
	caster_pos: Vector2,
	duration: float = 0.28
) -> Node2D:
	## Primordial Tri-Flare Stage 1: Cyan ice crystals, sapphire flames, and crackling blue
	## lightning orbit `caster` simultaneously, tightening inward to converge at cast launch!
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return null
	var container := Node2D.new()
	container.name = "TriFlareOrbitVFX"
	container.position = _snap(caster_pos)
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(container)

	var orbit_nodes: Array[Node2D] = []
	var kinds: Array[int] = []
	# 9 simultaneous elements: 0=Cyan Ice, 1=Sapphire Flame, 2=Crackling Blue Lightning
	for i in range(9):
		var kind := i % 3
		var holder := Node2D.new()
		holder.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if kind == 0:
			# Faceted Cyan Ice Crystal
			var rim := Polygon2D.new()
			rim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			rim.color = Color("#124878")
			rim.polygon = PackedVector2Array([Vector2(0, -6), Vector2(5, 0), Vector2(0, 6), Vector2(-5, 0)])
			holder.add_child(rim)
			var core := Polygon2D.new()
			core.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			core.color = Color("#5CF4FF")
			core.polygon = PackedVector2Array([Vector2(0, -4), Vector2(3, 0), Vector2(0, 4), Vector2(-3, 0)])
			holder.add_child(core)
			var glint := Polygon2D.new()
			glint.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			glint.color = Color("#F2FFFF")
			glint.polygon = PackedVector2Array([Vector2(-1, -2), Vector2(1, -2), Vector2(1, 0), Vector2(-1, 0)])
			holder.add_child(glint)
		elif kind == 1:
			# Sapphire Flame Tongue
			var outer_f := Polygon2D.new()
			outer_f.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			outer_f.color = Color("#2474FF")
			outer_f.polygon = PackedVector2Array([Vector2(0, -6), Vector2(4, 1), Vector2(2, 5), Vector2(-2, 5), Vector2(-4, 1)])
			holder.add_child(outer_f)
			var inner_f := Polygon2D.new()
			inner_f.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			inner_f.color = Color("#A8ECFF")
			inner_f.polygon = PackedVector2Array([Vector2(0, -3), Vector2(2, 1), Vector2(0, 3), Vector2(-2, 1)])
			holder.add_child(inner_f)
			var spark_f := Polygon2D.new()
			spark_f.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spark_f.color = Color("#FFF4C2")
			spark_f.polygon = PackedVector2Array([Vector2(-1, 0), Vector2(1, 0), Vector2(1, 2), Vector2(-1, 2)])
			holder.add_child(spark_f)
		else:
			# Crackling Blue Lightning Zigzag Bolt
			var bolt_bg := Line2D.new()
			bolt_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			bolt_bg.antialiased = false
			bolt_bg.width = 3.0
			bolt_bg.default_color = Color("#38A8FF")
			bolt_bg.points = PackedVector2Array([Vector2(-4, -5), Vector2(2, -1), Vector2(-2, 1), Vector2(4, 5)])
			holder.add_child(bolt_bg)
			var bolt_fg := Line2D.new()
			bolt_fg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			bolt_fg.antialiased = false
			bolt_fg.width = 1.5
			bolt_fg.default_color = Color("#FFFCE0")
			bolt_fg.points = PackedVector2Array([Vector2(-4, -5), Vector2(2, -1), Vector2(-2, 1), Vector2(4, 5)])
			holder.add_child(bolt_fg)
		container.add_child(holder)
		orbit_nodes.append(holder)
		kinds.append(kind)

	if container.is_inside_tree():
		var tw := container.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(container):
				return
			var u := clampf(t / maxf(0.05, duration), 0.0, 1.0)
			var rx := lerpf(28.0, 8.0, u * u)
			var ry := lerpf(15.0, 5.0, u * u)
			for i in range(orbit_nodes.size()):
				var nd := orbit_nodes[i]
				if not is_instance_valid(nd):
					continue
				var base_a := (float(i) / float(orbit_nodes.size())) * TAU
				var speed_m := 13.5 if kinds[i] == 2 else (11.0 if kinds[i] == 1 else 9.5)
				var ang := base_a + t * speed_m
				var jitter := Vector2(sin(t * 95.0 + float(i) * 2.1) * 1.8, cos(t * 88.0 + float(i)) * 1.5) if kinds[i] == 2 else Vector2.ZERO
				nd.position = _snap(Vector2(cos(ang) * rx, sin(ang) * ry - 2.0) + jitter)
				nd.z_index = 2 if sin(ang) >= 0.0 else -1
				if kinds[i] == 2:
					nd.visible = (int(floorf(t * 42.0)) + i) % 3 != 0
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(container):
				container.queue_free()
		)
	return container


static func _spawn_tri_flare_braided_beam(
	layer: CanvasLayer,
	from_pos: Vector2,
	to_pos: Vector2,
	duration: float = 0.52
) -> Node2D:
	## Primordial Tri-Flare Stage 2: Triple-braided Cyan Ice / Sapphire Flame / Blue Lightning
	## pixel beam slamming into `target` with a white-gold/ice/fire/bolt nova burst!
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return null

	var container := Node2D.new()
	container.name = "TriFlareBraidedBeamVFX"
	container.position = _snap(from_pos)
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(container)

	var delta := to_pos - from_pos
	var dist := maxf(28.0, delta.length())
	var ang := delta.angle()

	# A. Rotated Beam Group
	var beam_grp := Node2D.new()
	beam_grp.rotation = ang
	beam_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	container.add_child(beam_grp)

	# White-gold fusion core spine
	var outer_core := Polygon2D.new()
	outer_core.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	outer_core.color = Color("#FFE47A", 0.85)
	outer_core.polygon = PackedVector2Array([Vector2(0, -6), Vector2(dist, -8), Vector2(dist, 8), Vector2(0, 6)])
	beam_grp.add_child(outer_core)

	var inner_core := Polygon2D.new()
	inner_core.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	inner_core.color = Color("#FFFDF4", 0.98)
	inner_core.polygon = PackedVector2Array([Vector2(0, -2.5), Vector2(dist, -3.5), Vector2(dist, 3.5), Vector2(0, 2.5)])
	beam_grp.add_child(inner_core)

	# 3 Braided Elemental Strands (0=Cyan Ice, 1=Sapphire Flame, 2=Crackling Electric Bolt)
	var strand_cols: Array[Color] = [Color("#5CF4FF"), Color("#2E7EFF"), Color("#BCEFFF")]
	var strand_widths: Array[float] = [4.0, 4.0, 2.5]
	var strands: Array[Line2D] = []
	for si in range(3):
		var ln := Line2D.new()
		ln.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ln.antialiased = false
		ln.joint_mode = Line2D.LINE_JOINT_SHARP
		ln.width = strand_widths[si]
		ln.default_color = strand_cols[si]
		beam_grp.add_child(ln)
		strands.append(ln)

	# B. White-Gold / Ice / Fire / Bolt Nova Burst anchored at Target
	var nova := Node2D.new()
	nova.name = "TriFlareNovaBurst"
	nova.position = _snap(delta)
	nova.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	container.add_child(nova)

	var nova_ring_gold := Sprite2D.new()
	nova_ring_gold.texture = _make_pixel_sigil_tex(Color("#FFE872"), Color("#FFFDF2"), 48)
	nova_ring_gold.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	nova_ring_gold.scale = Vector2(0.25, 0.25)
	nova.add_child(nova_ring_gold)

	var nova_star := Sprite2D.new()
	nova_star.texture = _make_pixel_star_tex(Color("#FFFDF4"), Color("#62F2FF"), 25)
	nova_star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	nova_star.scale = Vector2(0.4, 0.4)
	nova.add_child(nova_star)

	var shard_cols: Array[Color] = [Color("#FFF6C4"), Color("#5EF4FF"), Color("#3484FF"), Color("#FFE45C")]
	var shards: Array[Polygon2D] = []
	var shard_dirs: Array[Vector2] = []
	for k in range(16):
		var sh := Polygon2D.new()
		sh.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sh.color = shard_cols[k % 4]
		var sz := 3.0 if k % 2 == 0 else 2.0
		sh.polygon = PackedVector2Array([Vector2(-sz, 0), Vector2(0, -sz), Vector2(sz, 0), Vector2(0, sz)])
		nova.add_child(sh)
		shards.append(sh)
		var sa := (float(k) / 16.0) * TAU + (0.14 if k % 2 == 1 else 0.0)
		shard_dirs.append(Vector2(cos(sa), sin(sa)))

	if container.is_inside_tree():
		var segs := 18
		var tw := container.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(container):
				return
			var u := clampf(t / maxf(0.05, duration), 0.0, 1.0)
			var beam_reach := dist * clampf(u * 6.0, 0.15, 1.0)
			var pulse_w := 1.0 + sin(t * 58.0) * 0.16
			var close_s := 1.0 if u < 0.78 else clampf(1.0 - (u - 0.78) / 0.22, 0.0, 1.0)
			beam_grp.scale = Vector2(1.0, pulse_w * close_s)
			for si in range(3):
				var pts := PackedVector2Array()
				var ph0 := float(si) * (TAU / 3.0) - t * 34.0
				for j in range(segs + 1):
					var f := float(j) / float(segs)
					var x := f * beam_reach
					var env := sin(f * PI) * 0.65 + 0.35
					var amp := 10.5 * env
					var y := sin(f * 13.0 + ph0) * amp
					if si == 2 and j > 0 and j < segs:
						y += (3.5 if (j + int(floorf(t * 50.0))) % 2 == 0 else -3.5)
					pts.append(Vector2(floorf(x), floorf(y)))
				strands[si].points = pts
			# Nova burst kicks in sharply once beam lands (u >= 0.14)
			var nu := clampf((u - 0.12) / 0.88, 0.0, 1.0)
			var ease_n := 1.0 - pow(1.0 - nu, 2.2)
			nova.visible = (u >= 0.12)
			if nova.visible:
				var rs := lerpf(0.35, 1.85, ease_n)
				nova_ring_gold.scale = Vector2(rs, rs)
				nova_ring_gold.rotation = nu * 2.2
				nova_ring_gold.modulate.a = clampf(1.3 - nu * 1.3, 0.0, 1.0)
				var ss := lerpf(0.5, 2.35, ease_n)
				nova_star.scale = Vector2(ss, ss)
				nova_star.rotation = -nu * 1.6
				nova_star.modulate.a = clampf(1.4 - nu * 1.45, 0.0, 1.0)
				for k in range(shards.size()):
					if is_instance_valid(shards[k]):
						var r_dist := (16.0 + float(k % 3) * 14.0) * ease_n
						shards[k].position = _snap(shard_dirs[k] * r_dist)
						shards[k].modulate.a = clampf(1.35 - nu * 1.35, 0.0, 1.0)
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(container):
				container.queue_free()
		)
	return container


static func _spawn_tri_flare_floor_aftermath(
	layer: CanvasLayer,
	target_ground: Vector2,
	duration: float = 1.20
) -> Node2D:
	## Primordial Tri-Flare Stage 3: Mixed frost rime crystals, cobalt embers, and crackling
	## electric static sparks linger across the arena floor for 1.2s with deterministic cleanup!
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return null

	var container := Node2D.new()
	container.name = "TriFlareFloorAftermathVFX"
	container.position = _snap(target_ground)
	container.z_index = -1
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(container)

	# 1. Mixed Frost Rime Crystal Clusters (8 pixel faceted shards anchored to the floor)
	var rime_nodes: Array[Polygon2D] = []
	for ri in range(8):
		var a := (float(ri) / 8.0) * TAU + 0.22
		var rad := 14.0 + float(ri % 3) * 10.0
		var r_poly := Polygon2D.new()
		r_poly.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		r_poly.color = Color("#74F6FF", 0.90) if ri % 2 == 0 else Color("#DCF9FF", 0.88)
		var h := 6.0 + float(ri % 3) * 2.0
		r_poly.polygon = PackedVector2Array([Vector2(-3, 2), Vector2(0, -h), Vector2(3, 2), Vector2(0, 4)])
		r_poly.position = _snap(Vector2(cos(a) * rad, sin(a) * rad * 0.38))
		container.add_child(r_poly)
		rime_nodes.append(r_poly)

	# 2. Cobalt Embers (10 pixel flames drifting lazily upward from the floor patch)
	var ember_nodes: Array[Polygon2D] = []
	var ember_bases: Array[Vector2] = []
	for ei in range(10):
		var a := (float(ei) / 10.0) * TAU + 0.5
		var rad := 10.0 + float(ei % 4) * 7.5
		var em := Polygon2D.new()
		em.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		em.color = Color("#2C82FF") if ei % 3 == 0 else (Color("#70D8FF") if ei % 3 == 1 else Color("#FFF4C2"))
		em.polygon = PackedVector2Array([Vector2(-1.5, -1.5), Vector2(1.5, -1.5), Vector2(1.5, 1.5), Vector2(-1.5, 1.5)])
		var bp := Vector2(cos(a) * rad, sin(a) * rad * 0.40)
		em.position = _snap(bp)
		container.add_child(em)
		ember_nodes.append(em)
		ember_bases.append(bp)

	# 3. Electric Static Sparks (8 crackling micro-zigzag arcs hopping across the frost rime)
	var spark_nodes: Array[Line2D] = []
	for si in range(8):
		var a := (float(si) / 8.0) * TAU
		var rad := 12.0 + float(si % 3) * 9.0
		var spk := Line2D.new()
		spk.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spk.antialiased = false
		spk.width = 1.5
		spk.default_color = Color("#FFFCE0") if si % 2 == 0 else Color("#66EAFF")
		spk.points = PackedVector2Array([Vector2(-4, 0), Vector2(-1, -3), Vector2(1, 2), Vector2(4, -2)])
		spk.position = _snap(Vector2(cos(a) * rad, sin(a) * rad * 0.36 - 2.0))
		container.add_child(spk)
		spark_nodes.append(spk)

	if container.is_inside_tree():
		var tw := container.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(container):
				return
			var u := clampf(t / maxf(0.1, duration), 0.0, 1.0)
			var fade_a := 1.0 if u < 0.72 else clampf(1.0 - (u - 0.72) / 0.28, 0.0, 1.0)
			container.modulate.a = fade_a
			for ri in range(rime_nodes.size()):
				if is_instance_valid(rime_nodes[ri]):
					var glint := 0.80 + 0.20 * absf(sin(t * 7.5 + float(ri)))
					rime_nodes[ri].modulate = Color(glint, 1.0, 1.0, 1.0)
			for ei in range(ember_nodes.size()):
				if is_instance_valid(ember_nodes[ei]):
					var cyc := fposmod(t * 1.15 + float(ei) * 0.17, 1.0)
					var bp := ember_bases[ei]
					ember_nodes[ei].position = _snap(Vector2(bp.x + sin(t * 5.0 + float(ei)) * 3.0, bp.y - cyc * 24.0))
					ember_nodes[ei].modulate.a = clampf(1.2 - cyc * 1.2, 0.0, 1.0)
			var tick := int(floorf(t * 16.0))
			for si in range(spark_nodes.size()):
				if is_instance_valid(spark_nodes[si]):
					spark_nodes[si].visible = ((tick + si * 3) % 4 == 0)
					if spark_nodes[si].visible:
						spark_nodes[si].scale.x = 1.0 if (tick + si) % 2 == 0 else -1.0
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(container):
				container.queue_free()
		)
	return container


static func _spawn_stage3_lingering_motes(
	layer: CanvasLayer,
	center_pos: Vector2,
	col_a: Color,
	col_b: Color,
	count: int = 12,
	rise: bool = true,
	duration: float = 0.36
) -> Node2D:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return null
	var container := Node2D.new()
	container.name = "Stage3LingeringMotes"
	container.position = _snap(center_pos)
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(container)

	var star_tex := _make_pixel_star_tex(col_a, col_b, 9)
	var motes: Array[Sprite2D] = []
	var vels: Array[Vector2] = []
	for i in range(count):
		var sp := Sprite2D.new()
		sp.texture = star_tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var a := (float(i) / float(maxi(1, count))) * TAU
		var r := 8.0 + float(i % 3) * 11.0
		sp.position = _snap(Vector2(cos(a) * r, sin(a) * r * 0.45))
		container.add_child(sp)
		motes.append(sp)
		vels.append(Vector2(cos(a) * (16.0 + float(i % 3) * 10.0), (-28.0 if rise else 20.0) - float(i % 4) * 7.0))

	if container.is_inside_tree():
		var tw := container.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(container):
				return
			for i in range(motes.size()):
				if is_instance_valid(motes[i]):
					motes[i].position = _snap(motes[i].position + vels[i] * 0.018)
			container.modulate.a = clampf(1.0 - t / maxf(0.05, duration), 0.0, 1.0)
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(container):
				container.queue_free()
		)
	return container


static func _resolve_caster_visual_node(stage: Node, caster_is_player: bool) -> Node3D:
	if not is_instance_valid(stage):
		return null
	if caster_is_player and "player_fighters" in stage:
		var pf: Array = stage.get("player_fighters") as Array
		if not pf.is_empty() and is_instance_valid(pf[0]):
			return pf[0] as Node3D
	elif not caster_is_player and "enemy_fighters" in stage:
		var ef: Array = stage.get("enemy_fighters") as Array
		if not ef.is_empty() and is_instance_valid(ef[0]):
			return ef[0] as Node3D
	return null


# ==============================================================================
# ASYNC 3-STAGE LEGENDARY & MYTHICAL CHOREOGRAPHY DISPATCHER
# ==============================================================================

static func _begin_signature_vanish(visual: Node, source: Node) -> Callable:
	if not is_instance_valid(visual):
		return func() -> void: pass
	var battler := source as ArenaBattler
	var visual_ref: WeakRef = weakref(visual)
	var battler_ref: WeakRef = weakref(battler) if is_instance_valid(battler) else null
	var switch_generation := battler._switch_generation if is_instance_valid(battler) else -1
	var serial := int(visual.get_meta("signature_vanish_serial", 0)) + 1
	visual.set_meta("signature_vanish_serial", serial)
	var fighter := visual as BattleFighterNode
	var fighter_generation := fighter.visual_generation if fighter != null else -1
	var was_visible := bool(visual.get_meta("signature_vanish_visibility", visual.get("visible")))
	visual.set_meta("signature_vanish_visibility", was_visible)
	if fighter != null:
		fighter.set_vfx_vanished(true)
	else:
		visual.set("visible", false)
	return func() -> void:
		var current := visual_ref.get_ref() as Node
		if current == null or int(current.get_meta("signature_vanish_serial", 0)) != serial:
			return
		current.remove_meta("signature_vanish_visibility")
		var current_battler := battler_ref.get_ref() as ArenaBattler if battler_ref != null else null
		if battler_ref != null and (current_battler == null or current_battler._switch_generation != switch_generation or current_battler.hp <= 0):
			return
		var current_fighter := current as BattleFighterNode
		if current_fighter != null:
			if current_fighter.visual_generation == fighter_generation:
				current_fighter.set_vfx_vanished(false)
		else:
			current.set("visible", was_visible)


static func play_legendary_signature_vfx(
	host_arena: Node,
	stage: Node,
	caster_battler: Node,
	_target_battler: Node,
	move_data: MoveVFXData,
	origin_xz: Vector2,
	target_xz: Vector2,
	caster_is_player: bool = true,
	hold_stage2_sec: float = 0.0
) -> void:
	## Executes the complete 3-Stage Asynchronous Bespoke Pixel VFX Choreography for any
	## of the 12 Legendary & Mythical signature moves without blocking HUD inputs!
	if host_arena == null or not is_instance_valid(host_arena) or move_data == null:
		return
	var tree := host_arena.get_tree()
	if tree == null:
		return
	var layer := ensure_vfx_layer(host_arena)
	if not is_instance_valid(layer):
		return

	var mid := move_data.move_id.strip_edges().to_lower()
	var caster_pos := _project_arena_pos(stage, origin_xz, 1.15)
	var target_pos := _project_arena_pos(stage, target_xz, 1.15)
	var target_ground := _project_arena_pos(stage, target_xz, 0.25)
	var caster_vis := _resolve_visual_battler_node(caster_battler, host_arena) as BattleFighterNode
	var vanish_visual: Node = caster_vis if is_instance_valid(caster_vis) else _resolve_caster_visual_node(stage, caster_is_player)
	var s2_pad := maxf(0.0, hold_stage2_sec)
	var vfx_boost := LegendaryFormManager.get_primal_vfx_boost(caster_battler)
	var apply_boost := func(n: Node2D) -> void:
		if is_instance_valid(n) and vfx_boost > 1.01:
			n.scale *= vfx_boost

	match mid:
		"origin_pulse":
			var pal: Array[Color] = [Color("#F4FEFF"), Color("#3CD4FF"), Color("#125CE0")]
			# Stage 1: Abyssal sapphire surge
			if is_instance_valid(stage) and stage.has_method("spawn_impact_burst"):
				stage.call("spawn_impact_burst", origin_xz, pal[1], 0.95, "Water", Vector2.UP, false)
			await tree.create_timer(0.14).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: 5 arcing orbital abyssal hydro spheres
			_spawn_orbital_orbs(layer, caster_pos, target_pos, 5, pal, 0.48 + s2_pad)
			if is_instance_valid(stage) and stage.has_method("add_shake"):
				stage.call("add_shake", 0.34, 0.16, (target_xz - origin_xz).normalized())
			await tree.create_timer(0.50 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Sea-foam spray & splash scar
			_spawn_stage3_lingering_motes(layer, target_pos, pal[0], pal[1], 14, true, 0.32)
			if is_instance_valid(stage) and stage.has_method("stamp_battle_scar"):
				stage.call("stamp_battle_scar", target_xz, 1.45, pal[1], "splash")
			await tree.create_timer(0.40).timeout

		"dragon_ascent":
			var pal: Array[Color] = [Color("#FFFCE6"), Color("#34F084"), Color("#148C56")]
			var restore_visibility := _begin_signature_vanish(vanish_visual, caster_battler)
			_spawn_elemental_vortex(layer, caster_pos, pal, true, 0.33)
			if AudioManager != null:
				AudioManager.play_sfx("dodge_dash", 0.04, -1.5)
			await tree.create_timer(0.35).timeout
			restore_visibility.call()
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: Reappear + Meteoric Emerald-Gold Sky Pillar + Twin Delta Slash + 0.08s Hit-Stop!
			_spawn_sky_pillar(layer, target_ground, pal, 0.08, host_arena, 0.56 + s2_pad)
			_spawn_rift_slash(layer, target_pos + Vector2(0.0, -8.0), -28.0, Color("#FFE668"), pal[1], 0.44 + s2_pad)
			_spawn_rift_slash(layer, target_pos + Vector2(0.0, -8.0), 28.0, Color("#FFE668"), pal[1], 0.44 + s2_pad)
			if AudioManager != null:
				AudioManager.play_sfx("hit_super_effective", 0.02, -1.0)
			await tree.create_timer(0.58 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Lingering emerald delta motes & crater scar
			_spawn_stage3_lingering_motes(layer, target_pos, Color("#FFE668"), pal[1], 16, true, 0.34)
			if is_instance_valid(stage) and stage.has_method("stamp_battle_scar"):
				stage.call("stamp_battle_scar", target_xz, 1.55, pal[1], "crack")
			await tree.create_timer(0.42).timeout

		"psycho_boost":
			var core_c := Color("#FFFCE0")
			var edge_c := Color("#FF4CA8")
			# Stage 1: Swirling psychic charge orbs around caster
			_spawn_orbital_orbs(layer, caster_pos + Vector2(0, -18), caster_pos, 4, [core_c, Color("#FFD84A"), edge_c], 0.24)
			await tree.create_timer(0.20).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: High-intensity scrolling pixel psychic beam
			_spawn_pixel_beam(layer, caster_pos, target_pos, core_c, edge_c, 22.0, 0.46 + s2_pad)
			if is_instance_valid(stage) and stage.has_method("add_shake"):
				stage.call("add_shake", 0.38, 0.16, (target_xz - origin_xz).normalized())
			await tree.create_timer(0.48 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Prismatic starlight motes
			_spawn_stage3_lingering_motes(layer, target_pos, Color("#FFD84A"), edge_c, 14, true, 0.30)
			await tree.create_timer(0.38).timeout

		"blue_flare":
			var pal: Array[Color] = [Color("#F4FCFF"), Color("#44B8FF"), Color("#1658E0")]
			# Stage 1: Blue thermal charge flare
			if is_instance_valid(stage) and stage.has_method("spawn_impact_burst"):
				stage.call("spawn_impact_burst", origin_xz, pal[1], 0.90, "Fire", Vector2.UP, false)
			await tree.create_timer(0.14).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: Roaring rising cobalt-white flame vortex
			_spawn_elemental_vortex(layer, target_ground, pal, true, 0.56 + s2_pad)
			if is_instance_valid(stage) and stage.has_method("add_shake"):
				stage.call("add_shake", 0.38, 0.18, (target_xz - origin_xz).normalized())
			await tree.create_timer(0.58 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Drifting sapphire flame embers + scorch scar
			_spawn_stage3_lingering_motes(layer, target_pos, pal[0], pal[1], 14, true, 0.32)
			if is_instance_valid(stage) and stage.has_method("stamp_battle_scar"):
				stage.call("stamp_battle_scar", target_xz, 1.50, pal[1], "scorch")
			await tree.create_timer(0.40).timeout

		"bolt_strike":
			var pal: Array[Color] = [Color("#FFFCE8"), Color("#48ECFF"), Color("#2468E8")]
			# Stage 1: Storm charge burst at caster
			if is_instance_valid(stage) and stage.has_method("spawn_impact_burst"):
				stage.call("spawn_impact_burst", origin_xz, Color("#FFE84A"), 0.90, "Electric", Vector2.UP, false)
			await tree.create_timer(0.14).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: Descending high-voltage plasma cyclone + lightning rift flash
			_spawn_elemental_vortex(layer, target_ground, pal, false, 0.52 + s2_pad)
			_spawn_rift_slash(layer, target_pos, -42.0, Color("#FFFCE8"), Color("#FFE84A"), 0.36 + s2_pad)
			if host_arena.has_method("trigger_hit_stop"):
				host_arena.call("trigger_hit_stop", 0.06)
			await tree.create_timer(0.54 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Dancing electric sparks
			_spawn_stage3_lingering_motes(layer, target_pos, Color("#FFE84A"), pal[1], 14, true, 0.30)
			await tree.create_timer(0.38).timeout

		"roar_of_time":
			var core_c := Color("#ECFCFF")
			var edge_c := Color("#3CA0FF")
			# Stage 1: Golden temporal seal spin around Dialga
			var clock_sigil := Sprite2D.new()
			clock_sigil.texture = _make_pixel_sigil_tex(Color("#F4C444"), core_c, 44)
			clock_sigil.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			clock_sigil.position = _snap(caster_pos)
			var vr_rot := _get_vfx_root(layer)
			if is_instance_valid(vr_rot):
				vr_rot.add_child(clock_sigil)
				var ctw := clock_sigil.create_tween()
				ctw.tween_property(clock_sigil, "rotation", -TAU, 0.24)
				ctw.tween_callback(func() -> void:
					if is_instance_valid(clock_sigil):
						clock_sigil.queue_free()
				)
			else:
				clock_sigil.free()
			await tree.create_timer(0.24).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: Massive temporal cyan-gold distortion beam
			_spawn_pixel_beam(layer, caster_pos, target_pos, core_c, edge_c, 28.0, 0.52 + s2_pad)
			if host_arena.has_method("trigger_hit_stop"):
				host_arena.call("trigger_hit_stop", 0.07)
			if is_instance_valid(stage) and stage.has_method("add_shake"):
				stage.call("add_shake", 0.44, 0.20, (target_xz - origin_xz).normalized())
			await tree.create_timer(0.54 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Suspended cyan & gold time shards
			_spawn_stage3_lingering_motes(layer, target_pos, Color("#F4C444"), edge_c, 16, true, 0.34)
			await tree.create_timer(0.42).timeout

		"spacial_rend":
			var core_c := Color("#240A38")
			var glow_c := Color("#FF56E4")
			# Stage 1: Spatial focus burst
			if is_instance_valid(stage) and stage.has_method("spawn_impact_burst"):
				stage.call("spawn_impact_burst", origin_xz, glow_c, 0.80, "Dragon", Vector2.RIGHT, false)
			await tree.create_timer(0.14).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: Twin criss-crossing cosmic dimensional tears
			_spawn_rift_slash(layer, target_pos, -34.0, core_c, glow_c, 0.48 + s2_pad)
			await tree.create_timer(0.06).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			_spawn_rift_slash(layer, target_pos, 26.0, core_c, Color("#C670FF"), 0.46 + s2_pad)
			if host_arena.has_method("trigger_hit_stop"):
				host_arena.call("trigger_hit_stop", 0.07)
			if is_instance_valid(stage) and stage.has_method("add_shake"):
				stage.call("add_shake", 0.40, 0.16, Vector2(1.0, -0.4))
			await tree.create_timer(0.50 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Starfield fragment motes
			_spawn_stage3_lingering_motes(layer, target_pos, Color("#FFE6FC"), glow_c, 14, true, 0.32)
			await tree.create_timer(0.40).timeout

		"shadow_force":
			var void_core := Color("#10061A")
			var crimson_glow := Color("#F0284C")
			var violet_glow := Color("#9A38F8")
			var restore_visibility := _begin_signature_vanish(vanish_visual, caster_battler)
			_spawn_elemental_vortex(layer, caster_pos, [crimson_glow, violet_glow, void_core], false, 0.33)
			if AudioManager != null:
				AudioManager.play_sfx("dodge_dash", -0.18, -1.5)
			await tree.create_timer(0.35).timeout
			restore_visibility.call()
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: Reappear + Distortion Vortex Backdrop + Triple Obsidian-Crimson Rift Tears + 0.08s Hit-Stop!
			_spawn_elemental_vortex(layer, target_ground, [crimson_glow, violet_glow, void_core], true, 0.46 + s2_pad)
			_spawn_rift_slash(layer, target_pos, -36.0, void_core, crimson_glow, 0.50 + s2_pad)
			_spawn_rift_slash(layer, target_pos + Vector2(0.0, -6.0), 30.0, void_core, violet_glow, 0.50 + s2_pad)
			_spawn_rift_slash(layer, target_pos + Vector2(0.0, 5.0), -10.0, void_core, crimson_glow, 0.46 + s2_pad)
			if host_arena.has_method("trigger_hit_stop"):
				host_arena.call("trigger_hit_stop", 0.08)
			if is_instance_valid(stage) and stage.has_method("add_shake"):
				stage.call("add_shake", 0.46, 0.20, (target_xz - origin_xz).normalized())
			if AudioManager != null:
				AudioManager.play_sfx("hit_super_effective", -0.12, -1.0)
			await tree.create_timer(0.54 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Phantom embers & scorched distortion scar
			_spawn_stage3_lingering_motes(layer, target_pos, crimson_glow, violet_glow, 16, true, 0.34)
			if is_instance_valid(stage) and stage.has_method("stamp_battle_scar"):
				stage.call("stamp_battle_scar", target_xz, 1.60, violet_glow, "scorch")
			await tree.create_timer(0.42).timeout

		"judgment":
			# Dynamic Plate Tinting Hook: reads Arceus's active element_type / equipped Relic Plate!
			var plate_info := resolve_arceus_plate_palette(caster_battler, move_data)
			var pal: Array[Color] = plate_info["palette"] as Array[Color]
			# Stage 1: Celestial Plate Halo Ring pulsing above Arceus through the meteor volley
			var halo := Sprite2D.new()
			halo.name = "ArceusJudgmentHalo"
			halo.texture = _make_pixel_sigil_tex(pal[1], pal[0], 44)
			halo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			halo.position = _snap(caster_pos + Vector2(0.0, -26.0))
			halo.scale = Vector2(0.25, 0.14)
			var vr_j := _get_vfx_root(layer)
			if is_instance_valid(vr_j):
				vr_j.add_child(halo)
				var htw := halo.create_tween()
				htw.tween_property(halo, "scale", Vector2(1.42, 0.62), 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
				htw.tween_interval(0.38 + s2_pad)
				htw.tween_property(halo, "modulate:a", 0.0, 0.12)
				htw.tween_callback(func() -> void:
					if is_instance_valid(halo):
						halo.queue_free()
				)
			else:
				halo.free()
			await tree.create_timer(0.18).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: Plate-tinted Celestial Sky Pillar + 7 Cascading Star-Meteors + 0.08s Hit-Stop!
			_spawn_sky_pillar(layer, target_ground, pal, 0.08, host_arena, 0.56 + s2_pad)
			_spawn_orbital_orbs(layer, caster_pos + Vector2(0.0, -28.0), target_pos, 7, pal, 0.52 + s2_pad)
			if AudioManager != null:
				AudioManager.play_sfx("beam_clash", 0.05, -1.0)
			await tree.create_timer(0.58 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Plate-tinted descending celestial starlight motes
			_spawn_stage3_lingering_motes(layer, target_pos, pal[0], pal[1], 18, false, 0.36)
			if is_instance_valid(stage) and stage.has_method("stamp_battle_scar"):
				stage.call("stamp_battle_scar", target_xz, 1.55, pal[1], "scorch")
			await tree.create_timer(0.44).timeout

		"psystrike":
			var pal: Array[Color] = [Color("#FFF2FF"), Color("#F462EC"), Color("#8624D4")]
			# Stage 1: Condensed telekinetic focus orb
			_spawn_orbital_orbs(layer, caster_pos, target_pos, 3, pal, 0.26)
			await tree.create_timer(0.24).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: Imploding telekinetic crystal vortex
			_spawn_elemental_vortex(layer, target_ground, pal, false, 0.50 + s2_pad)
			if host_arena.has_method("trigger_hit_stop"):
				host_arena.call("trigger_hit_stop", 0.06)
			await tree.create_timer(0.52 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Shattered psychic dust motes
			_spawn_stage3_lingering_motes(layer, target_pos, pal[0], pal[1], 14, true, 0.30)
			await tree.create_timer(0.38).timeout

		"dark_void":
			var pal: Array[Color] = [Color("#F03456"), Color("#5C28B8"), Color("#100A1C")]
			# Stage 1: Shadow veil ring at target
			if is_instance_valid(stage) and stage.has_method("spawn_impact_burst"):
				stage.call("spawn_impact_burst", target_xz, pal[1], 0.85, "Dark", Vector2.DOWN, false)
			await tree.create_timer(0.14).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: Imploding pitch-indigo nightmare gravity vortex
			_spawn_elemental_vortex(layer, target_ground, pal, false, 0.54 + s2_pad)
			await tree.create_timer(0.56 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Floating nightmare sleep-wisp motes
			_spawn_stage3_lingering_motes(layer, target_pos, pal[0], pal[1], 12, true, 0.34)
			await tree.create_timer(0.42).timeout

		"doom_desire":
			var pal: Array[Color] = [Color("#FFFCE8"), Color("#FFE052"), Color("#9CB4CC")]
			var t_key := "enemy" if caster_is_player else "player"
			# Stage 1: Delayed Sky-Strike Hook — lock golden star-sigil directly onto target's tile!
			var sigil := lock_doom_desire_sigil(host_arena, stage, target_xz, t_key)
			if AudioManager != null:
				AudioManager.play_sfx("shiny_twinkle", 0.05, -2.0)
			await tree.create_timer(0.28).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				if is_instance_valid(sigil):
					sigil.queue_free()
				_active_doom_sigils.erase(t_key)
				return
			# Stage 2: Twin converging solar-steel beams + celestial sky-pillar directly onto locked sigil!
			_spawn_pixel_beam(layer, Vector2(target_ground.x - 56.0, -10.0), target_ground, pal[0], pal[1], 14.0, 0.48 + s2_pad)
			_spawn_pixel_beam(layer, Vector2(target_ground.x + 56.0, -10.0), target_ground, pal[0], pal[2], 14.0, 0.48 + s2_pad)
			_spawn_sky_pillar(layer, target_ground, pal, 0.07, host_arena, 0.50 + s2_pad)
			await tree.create_timer(0.52 + s2_pad).timeout
			if is_instance_valid(sigil):
				sigil.queue_free()
			_active_doom_sigils.erase(t_key)
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Release locked tile sigil & float golden wish-star sparkles!
			_spawn_stage3_lingering_motes(layer, target_pos, pal[0], pal[1], 16, true, 0.34)
			await tree.create_timer(0.42).timeout

		# --- 13 ORIGINAL AMBER EPOCH LEGENDARY & MYTHICAL 3-STAGE SIGNATURES ---
		"caldera_collapse":
			var pal: Array[Color] = [Color("#FFF4C2"), Color("#FF6424"), Color("#941E0E")]
			# Stage 1: Tectonic volcanic telegraph & molten tremor
			if is_instance_valid(stage) and stage.has_method("spawn_impact_burst"):
				stage.call("spawn_impact_burst", origin_xz, pal[1], 0.95 * vfx_boost, "Fire", Vector2.UP, false)
			await tree.create_timer(0.14).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: Sky-piercing magma caldera collapse + 0.08s hit-stop (1.35x Primal boost!)
			apply_boost.call(_spawn_sky_pillar(layer, target_ground, pal, 0.08, host_arena, 0.52 + s2_pad))
			apply_boost.call(_spawn_elemental_vortex(layer, target_ground, pal, true, 0.46 + s2_pad))
			await tree.create_timer(0.54 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Scorched magma caldera scar + rising amber embers
			if is_instance_valid(stage) and stage.has_method("stamp_battle_scar"):
				stage.call("stamp_battle_scar", target_xz, 1.42 * vfx_boost, pal[1], "scorch")
			_spawn_stage3_lingering_motes(layer, target_pos, pal[0], pal[1], int(round(16 * vfx_boost)), true, 0.34)
			await tree.create_timer(0.42).timeout

		"geyserwind_tempest", "stratosphere_plume":
			var pal: Array[Color] = [Color("#E8FFF4"), Color("#38E698"), Color("#FFE064")]
			# Stage 1: Thermal emerald jetstream charge
			if is_instance_valid(stage) and stage.has_method("spawn_impact_burst"):
				stage.call("spawn_impact_burst", origin_xz, pal[1], 0.90 * vfx_boost, "Flying", Vector2.UP, false)
			await tree.create_timer(0.14).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: Twin spiraling cyclone vortex + wind beam + 0.07s hit-stop
			apply_boost.call(_spawn_elemental_vortex(layer, target_ground, pal, true, 0.52 + s2_pad))
			_spawn_pixel_beam(layer, caster_pos, target_pos, pal[0], pal[1], 18.0 * vfx_boost, 0.46 + s2_pad)
			if host_arena.has_method("trigger_hit_stop"):
				host_arena.call("trigger_hit_stop", 0.07)
			await tree.create_timer(0.54 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Swirling golden-emerald gale feathers + impact crack
			if is_instance_valid(stage) and stage.has_method("stamp_battle_scar"):
				stage.call("stamp_battle_scar", target_xz, 1.28 * vfx_boost, pal[1], "crack")
			_spawn_stage3_lingering_motes(layer, target_pos, pal[2], pal[1], int(round(15 * vfx_boost)), true, 0.34)
			await tree.create_timer(0.42).timeout

		"extinction_fang":
			var pal: Array[Color] = [Color("#FFF6D8"), Color("#D4A04C"), Color("#64D4FF")]
			# Stage 1: Forged bronze claw glint telegraph
			if is_instance_valid(stage) and stage.has_method("spawn_impact_burst"):
				stage.call("spawn_impact_burst", origin_xz, pal[1], 0.88 * vfx_boost, "Steel", (target_xz - origin_xz).normalized(), false)
			await tree.create_timer(0.14).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: Crossed twin bronze-steel scythe slashes + 0.08s hit-stop
			apply_boost.call(_spawn_rift_slash(layer, target_pos, -32.0, pal[0], pal[1], 0.46 + s2_pad))
			apply_boost.call(_spawn_rift_slash(layer, target_pos, 32.0, pal[0], pal[2], 0.46 + s2_pad))
			if host_arena.has_method("trigger_hit_stop"):
				host_arena.call("trigger_hit_stop", 0.08)
			if is_instance_valid(stage) and stage.has_method("add_shake"):
				stage.call("add_shake", 0.44 * vfx_boost, 0.18, (target_xz - origin_xz).normalized())
			await tree.create_timer(0.50 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Fractured basalt fissure + forged iron sparks
			if is_instance_valid(stage) and stage.has_method("stamp_battle_scar"):
				stage.call("stamp_battle_scar", target_xz, 1.36 * vfx_boost, pal[1], "crack")
			_spawn_stage3_lingering_motes(layer, target_pos, pal[0], pal[2], int(round(14 * vfx_boost)), true, 0.32)
			await tree.create_timer(0.40).timeout

		"permafrost_maelstrom":
			var pal: Array[Color] = [Color("#F0FFFF"), Color("#5CE4FF"), Color("#1864C8")]
			# Stage 1: Sub-zero glacial ring telegraph
			if is_instance_valid(stage) and stage.has_method("spawn_impact_burst"):
				stage.call("spawn_impact_burst", origin_xz, pal[1], 0.88, "Ice", Vector2.UP, false)
			await tree.create_timer(0.14).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: Glacial maelstrom vortex + orbital frost shards + 0.07s hit-stop
			_spawn_elemental_vortex(layer, target_ground, pal, false, 0.50 + s2_pad)
			_spawn_orbital_orbs(layer, caster_pos, target_pos, 5, pal, 0.46 + s2_pad)
			if host_arena.has_method("trigger_hit_stop"):
				host_arena.call("trigger_hit_stop", 0.07)
			await tree.create_timer(0.52 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Frost crystal splash scar + drifting snow sparkles
			if is_instance_valid(stage) and stage.has_method("stamp_battle_scar"):
				stage.call("stamp_battle_scar", target_xz, 1.25, pal[1], "splash")
			_spawn_stage3_lingering_motes(layer, target_pos, pal[0], pal[1], 14, false, 0.34)
			await tree.create_timer(0.42).timeout

		"voltaic_ambush":
			var pal: Array[Color] = [Color("#FFFCE2"), Color("#FFE038"), Color("#7452D8")]
			# Stage 1: High-voltage shadow-spark crouch telegraph
			if is_instance_valid(stage) and stage.has_method("spawn_impact_burst"):
				stage.call("spawn_impact_burst", origin_xz, pal[1], 0.86, "Electric", (target_xz - origin_xz).normalized(), false)
			await tree.create_timer(0.12).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: Lightning zigzag dash beam + dark-volt rift slash + 0.07s hit-stop
			_spawn_pixel_beam(layer, caster_pos, target_pos, pal[0], pal[1], 14.0, 0.42 + s2_pad)
			_spawn_rift_slash(layer, target_pos, -18.0, pal[1], pal[2], 0.44 + s2_pad)
			if host_arena.has_method("trigger_hit_stop"):
				host_arena.call("trigger_hit_stop", 0.07)
			await tree.create_timer(0.54 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Scorched storm-glass scar + crackling amber arcs
			if is_instance_valid(stage) and stage.has_method("stamp_battle_scar"):
				stage.call("stamp_battle_scar", target_xz, 1.22, pal[1], "scorch")
			_spawn_stage3_lingering_motes(layer, target_pos, pal[1], pal[2], 14, true, 0.30)
			await tree.create_timer(0.42).timeout

		"primordial_mire":
			var pal: Array[Color] = [Color("#F2D2FF"), Color("#A852E0"), Color("#C89A48")]
			# Stage 1: Bubbling tar-amber surge telegraph
			if is_instance_valid(stage) and stage.has_method("spawn_impact_burst"):
				stage.call("spawn_impact_burst", target_xz, pal[1], 0.88, "Poison", Vector2.DOWN, false)
			await tree.create_timer(0.14).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: Imploding primordial tar vortex + amber mire orbs + 0.07s hit-stop
			_spawn_elemental_vortex(layer, target_ground, pal, false, 0.52 + s2_pad)
			_spawn_orbital_orbs(layer, caster_pos, target_ground, 4, pal, 0.46 + s2_pad)
			if host_arena.has_method("trigger_hit_stop"):
				host_arena.call("trigger_hit_stop", 0.07)
			await tree.create_timer(0.54 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Amber-pitch splash scar + rising spore motes
			if is_instance_valid(stage) and stage.has_method("stamp_battle_scar"):
				stage.call("stamp_battle_scar", target_xz, 1.30, pal[1], "splash")
			_spawn_stage3_lingering_motes(layer, target_pos, pal[1], pal[2], 12, true, 0.34)
			await tree.create_timer(0.42).timeout

		"cycad_bloom":
			var pal: Array[Color] = [Color("#FFF4FA"), Color("#52E87A"), Color("#FF98DC")]
			# Stage 1: Prehistoric canopy pollen aura telegraph
			if is_instance_valid(stage) and stage.has_method("spawn_impact_burst"):
				stage.call("spawn_impact_burst", origin_xz, pal[1], 0.88, "Grass", Vector2.UP, false)
			await tree.create_timer(0.14).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: 6 blooming fairy-cycad orbital orbs + rising sanctuary vortex + 0.07s hit-stop
			_spawn_orbital_orbs(layer, caster_pos, target_pos, 6, pal, 0.48 + s2_pad)
			_spawn_elemental_vortex(layer, target_ground, pal, true, 0.48 + s2_pad)
			if host_arena.has_method("trigger_hit_stop"):
				host_arena.call("trigger_hit_stop", 0.07)
			await tree.create_timer(0.52 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Rooted blossom ring + drifting rose-emerald petals
			if is_instance_valid(stage) and stage.has_method("stamp_battle_scar"):
				stage.call("stamp_battle_scar", target_xz, 1.20, pal[1], "crack")
			_spawn_stage3_lingering_motes(layer, target_pos, pal[2], pal[1], 14, true, 0.34)
			await tree.create_timer(0.42).timeout

		"crucible_slam":
			var pal: Array[Color] = [Color("#FFF4D4"), Color("#F4B438"), Color("#8C6239")]
			# Stage 1: Carved-bronze monolith resonance charge
			if is_instance_valid(stage) and stage.has_method("spawn_impact_burst"):
				stage.call("spawn_impact_burst", origin_xz, pal[1], 0.92, "Rock", Vector2.DOWN, false)
			await tree.create_timer(0.15).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: Heavy basalt-and-bronze sky-drop pillar + 0.08s hit-stop
			_spawn_sky_pillar(layer, target_ground, pal, 0.08, host_arena, 0.50 + s2_pad)
			await tree.create_timer(0.52 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Deep cracked crucible crater + golden bronze sparks
			if is_instance_valid(stage) and stage.has_method("stamp_battle_scar"):
				stage.call("stamp_battle_scar", target_xz, 1.38, pal[1], "crack")
			_spawn_stage3_lingering_motes(layer, target_pos, pal[0], pal[1], 14, true, 0.32)
			await tree.create_timer(0.40).timeout

		"harmonic_gale":
			var pal: Array[Color] = [Color("#F2FEFF"), Color("#7CE0FF"), Color("#F4A236")]
			# Stage 1: Spinning astrolabe chord telegraph
			if is_instance_valid(stage) and stage.has_method("spawn_impact_burst"):
				stage.call("spawn_impact_burst", origin_xz, pal[1], 0.88, "Psychic", Vector2.UP, false)
			await tree.create_timer(0.14).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: Resounding harmonic prism beam + astrolabe ring + 0.07s hit-stop
			_spawn_pixel_beam(layer, caster_pos, target_pos, pal[0], pal[1], 22.0, 0.46 + s2_pad)
			_spawn_orbital_orbs(layer, caster_pos, target_pos, 4, pal, 0.44 + s2_pad)
			if host_arena.has_method("trigger_hit_stop"):
				host_arena.call("trigger_hit_stop", 0.07)
			await tree.create_timer(0.56 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Shimmering cyan-gold astrolabe chimes
			if is_instance_valid(stage) and stage.has_method("stamp_battle_scar"):
				stage.call("stamp_battle_scar", target_xz, 1.20, pal[1], "crack")
			_spawn_stage3_lingering_motes(layer, target_pos, pal[1], pal[2], 14, true, 0.34)
			await tree.create_timer(0.44).timeout

		"amber_requiem":
			var pal: Array[Color] = [Color("#F8DCFF"), Color("#C86EFF"), Color("#E68E3C")]
			# Stage 1: Canyon ochre funeral-ring telegraph
			if is_instance_valid(stage) and stage.has_method("spawn_impact_burst"):
				stage.call("spawn_impact_burst", target_xz, pal[1], 0.88, "Ghost", Vector2.UP, false)
			await tree.create_timer(0.14).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: Spectral vortex + amber-violet rift slash + 0.07s hit-stop
			_spawn_elemental_vortex(layer, target_ground, pal, false, 0.50 + s2_pad)
			_spawn_rift_slash(layer, target_pos, 16.0, pal[2], pal[1], 0.44 + s2_pad)
			if host_arena.has_method("trigger_hit_stop"):
				host_arena.call("trigger_hit_stop", 0.07)
			await tree.create_timer(0.52 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Spectral scorched seal + floating ghost wisps
			if is_instance_valid(stage) and stage.has_method("stamp_battle_scar"):
				stage.call("stamp_battle_scar", target_xz, 1.24, pal[1], "scorch")
			_spawn_stage3_lingering_motes(layer, target_pos, pal[1], pal[2], 14, true, 0.34)
			await tree.create_timer(0.42).timeout

		"epoch_stasis":
			var pal: Array[Color] = [Color("#FFFBE0"), Color("#FFB838"), Color("#58F2D8")]
			# Stage 1: Golden resin prism-lock telegraph
			if is_instance_valid(stage) and stage.has_method("spawn_impact_burst"):
				stage.call("spawn_impact_burst", origin_xz, pal[1], 0.90, "Bug", Vector2.UP, false)
			await tree.create_timer(0.14).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: 6 converging amber-stasis crystals + teal stasis ring + 0.07s hit-stop
			_spawn_orbital_orbs(layer, caster_pos, target_pos, 6, pal, 0.48 + s2_pad)
			_spawn_elemental_vortex(layer, target_ground, pal, false, 0.48 + s2_pad)
			if host_arena.has_method("trigger_hit_stop"):
				host_arena.call("trigger_hit_stop", 0.07)
			await tree.create_timer(0.52 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Crystalline amber stasis scar + suspended golden motes
			if is_instance_valid(stage) and stage.has_method("stamp_battle_scar"):
				stage.call("stamp_battle_scar", target_xz, 1.26, pal[1], "crack")
			_spawn_stage3_lingering_motes(layer, target_pos, pal[1], pal[2], 14, true, 0.34)
			await tree.create_timer(0.42).timeout

		"impact_winter":
			var pal: Array[Color] = [Color("#FFE8C8"), Color("#FF4830"), Color("#9B48FF")]
			# Stage 1: K-Pg meteor twilight flare telegraph
			if is_instance_valid(stage) and stage.has_method("spawn_impact_burst"):
				stage.call("spawn_impact_burst", origin_xz, pal[1], 0.96, "Dark", Vector2.UP, false)
			await tree.create_timer(0.15).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: Twin angled K-Pg meteor beams + cataclysmic sky-pillar + 0.08s hit-stop
			_spawn_pixel_beam(layer, Vector2(target_ground.x - 62.0, -12.0), target_ground, pal[0], pal[1], 18.0, 0.48 + s2_pad)
			_spawn_pixel_beam(layer, Vector2(target_ground.x + 62.0, -12.0), target_ground, pal[0], pal[2], 18.0, 0.48 + s2_pad)
			_spawn_sky_pillar(layer, target_ground, pal, 0.08, host_arena, 0.54 + s2_pad)
			await tree.create_timer(0.56 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Charred extinction crater + twilight ash embers
			if is_instance_valid(stage) and stage.has_method("stamp_battle_scar"):
				stage.call("stamp_battle_scar", target_xz, 1.48, pal[1], "scorch")
			_spawn_stage3_lingering_motes(layer, target_pos, pal[1], pal[2], 16, true, 0.36)
			await tree.create_timer(0.44).timeout

		"primal_covenant":
			var pal: Array[Color] = [Color("#FFFDF2"), Color("#FFE066"), Color("#FF84D8")]
			# Stage 1: Accordia golden ammonite covenant seal telegraph
			if is_instance_valid(stage) and stage.has_method("spawn_impact_burst"):
				stage.call("spawn_impact_burst", origin_xz, pal[1], 1.0 * vfx_boost, "Dragon", Vector2.UP, false)
			await tree.create_timer(0.15).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: Radiant covenant beam + celestial sky-pillar + 0.08s hit-stop (1.35x Primal boost!)
			_spawn_pixel_beam(layer, caster_pos, target_pos, pal[0], pal[1], 24.0 * vfx_boost, 0.50 + s2_pad)
			apply_boost.call(_spawn_sky_pillar(layer, target_ground, pal, 0.08, host_arena, 0.54 + s2_pad))
			await tree.create_timer(0.56 + s2_pad).timeout
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Luminous golden-rose covenant scar + rising starlight motes
			if is_instance_valid(stage) and stage.has_method("stamp_battle_scar"):
				stage.call("stamp_battle_scar", target_xz, 1.46 * vfx_boost, pal[1], "scorch")
			_spawn_stage3_lingering_motes(layer, target_pos, pal[1], pal[2], int(round(18 * vfx_boost)), true, 0.36)
			await tree.create_timer(0.44).timeout

		"primordial_tri_flare":
			# Stage 1: Cyan ice, sapphire flame, and crackling blue lightning orbit caster simultaneously!
			var s1_orbit := _spawn_tri_flare_orbit(layer, caster_pos, 0.28)
			if is_instance_valid(stage) and stage.has_method("spawn_impact_burst"):
				stage.call("spawn_impact_burst", origin_xz, Color("#5CF4FF"), 0.96, "Dragon", Vector2.UP, false)
			if AudioManager != null:
				AudioManager.play_sfx("stat_up", 0.06, -1.5)
			await tree.create_timer(0.28).timeout
			if is_instance_valid(s1_orbit):
				s1_orbit.queue_free()
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 2: Triple-braided pixel beam slams into target (0.08s hit-stop) + white-gold/ice/fire/bolt nova burst!
			var s2_beam := _spawn_tri_flare_braided_beam(layer, caster_pos, target_pos, 0.52 + s2_pad)
			if host_arena.has_method("trigger_hit_stop"):
				host_arena.call("trigger_hit_stop", 0.08)
			if is_instance_valid(stage) and stage.has_method("add_shake"):
				stage.call("add_shake", 0.44, 0.22, (target_xz - origin_xz).normalized())
			if AudioManager != null:
				AudioManager.play_sfx("beam_clash", 0.04, -0.5)
				AudioManager.play_sfx("hit_super_effective", 0.04, -1.0)
			await tree.create_timer(0.54 + s2_pad).timeout
			if is_instance_valid(s2_beam):
				s2_beam.queue_free()
			if not is_instance_valid(host_arena) or not is_instance_valid(layer):
				return
			# Stage 3: Mixed frost rime, cobalt embers & electric static sparks linger on arena floor for 1.2s!
			if is_instance_valid(stage) and stage.has_method("stamp_battle_scar"):
				stage.call("stamp_battle_scar", target_xz, 1.52, Color("#5CF4FF"), "scorch")
			var s3_aftermath := _spawn_tri_flare_floor_aftermath(layer, target_ground, 1.20)
			await tree.create_timer(1.24).timeout
			if is_instance_valid(s3_aftermath):
				s3_aftermath.queue_free()

		"shadow_blast":
			await play_shadow_blast_vfx(caster_pos, target_pos, host_arena, s2_pad)

		"sacred_fire_plus":
			var burn_cb := Callable()
			if is_instance_valid(host_arena) and host_arena.has_method("trigger_sacred_fire_burn_wave_check"):
				burn_cb = Callable(host_arena, "trigger_sacred_fire_burn_wave_check").bind(_target_battler, target_xz)
			await play_sacred_fire_plus_vfx(caster_pos, target_ground, host_arena, s2_pad, burn_cb)

		"roar_of_time_dark":
			await play_dark_roar_of_time_vfx(caster_pos, target_pos, host_arena, s2_pad)

		"psystrike_barrier":
			await play_psystrike_barrier_vfx(caster_pos, target_pos, host_arena, s2_pad)

		"crystal_avalanche":
			await play_crystal_avalanche_vfx(caster_pos, target_ground, host_arena, s2_pad)

		"hydro_steam":
			var sun_on: bool = (GameState != null and GameState.active_weather == GameState.Weather.SUN)
			await play_hydro_steam_vfx(caster_pos, target_pos, sun_on, host_arena, s2_pad)

		"burning_bulwark":
			await play_burning_bulwark_vfx(caster_pos, host_arena, s2_pad)

		"thunderclap":
			var is_int := is_instance_valid(_target_battler) and bool(_target_battler.get("_is_winding_up_attack"))
			await play_thunderclap_vfx(target_ground, is_int, host_arena, s2_pad)

		"photon_geyser":
			await play_photon_geyser_vfx(caster_pos, target_ground, host_arena, s2_pad)

		"sunsteel_strike":
			await play_sunsteel_strike_vfx(caster_pos, target_pos, host_arena, s2_pad)

		"moongeist_beam":
			await play_moongeist_beam_vfx(caster_pos, target_pos, host_arena, s2_pad)

		"light_that_burns_the_sky":
			await play_light_that_burns_the_sky_vfx(caster_pos, target_ground, host_arena, s2_pad)

		_:
			var reg_entry := get_signature_vfx_entry(mid)
			if not reg_entry.is_empty() and str(reg_entry.get("kind", "")) == "archetype":
				var arch_id := str(reg_entry.get("archetype_id", "cosmic_beam"))
				var pal_cols := resolve_signature_palette(reg_entry.get("palette", []) as Array)
				var eff_tgt := caster_pos if (mid == "geomancy" or move_data.category == MoveVFXData.Category.STATUS) else (target_ground if arch_id == "aura_pillar" else target_pos)
				var is_tb_c := (caster_battler is ArenaBattler) and (caster_battler as ArenaBattler).turn_based_mode
				await play_archetype_vfx(arch_id, pal_cols, caster_pos, eff_tgt, host_arena, s2_pad, (move_data.category != MoveVFXData.Category.STATUS) and not is_tb_c)

	# Ensure final frame cleanup ticks cleanly so zero VFX nodes ever linger after Stage 3
	if is_instance_valid(host_arena) and host_arena.get_tree() != null:
		await host_arena.get_tree().process_frame


# ==============================================================================
# STANDARD CATEGORY LAUNCH & IMPACT HOOKS (ALL 203 MOVES COVERED)
# ==============================================================================

static func _resolve_action_vfx_style(move_data: MoveVFXData, arch_style: String) -> String:
	if ArenaBattler.is_spread_move(move_data):
		return "aoe_area"
	var mid := move_data.move_id.strip_edges().to_lower()
	if mid.contains("bite") or mid.contains("crunch") or mid.contains("fang") or mid.contains("jaw") or mid.contains("chomp") or mid.contains("gnaw") or mid.contains("bug_bite") or mid.contains("clamp"):
		return "bite"
	if mid.contains("scratch") or mid.contains("claw") or mid.contains("fury_swipes") or mid.contains("crush_claw") or mid.contains("shadow_claw") or mid.contains("metal_claw") or mid.contains("dragon_claw") or mid.contains("rake") or mid.contains("hone"):
		return "claw"
	if move_data.is_slicing or mid.contains("slash") or mid.contains("cut") or mid.contains("blade") or mid.contains("sword") or mid.contains("chop") or mid.contains("razor") or mid.contains("x_scissor") or mid.contains("wing") or mid.contains("slice") or mid.contains("aerial_ace") or mid.contains("cleave") or mid.contains("sabre") or mid.contains("scythe"):
		return "slash"
	if mid.contains("punch") or mid.contains("fist") or mid.contains("hammer_arm") or mid.contains("meteor_mash") or mid.contains("head_smash") or mid.contains("body_slam") or mid.contains("heavy_slam"):
		return "slam"
	if mid.contains("beam") or mid.contains("flamethrower") or mid.contains("water_gun") or mid.contains("hydro") or mid.contains("thunderbolt") or mid.contains("thunder") or mid.contains("breath") or mid.contains("pulse") or mid.contains("psychic") or mid.contains("cannon") or mid.contains("ray") or mid.contains("jet") or mid.contains("wave") or mid.contains("flares"):
		return "beam"
	if move_data.is_multi_hit or mid.contains("barrage") or mid.contains("bullet") or mid.contains("spear") or mid.contains("blast") and mid.contains("rock") or mid.contains("pin_missile") or mid.contains("scale_shot"):
		return "barrage"
	if arch_style == "slash":
		return "slash"
	if arch_style == "beam" or move_data.vfx_style == "beam":
		return "beam"
	if arch_style == "projectile" or move_data.vfx_style == "projectile":
		return "projectile"
	if arch_style == "burst" or mid.contains("quake") or mid.contains("surf") or mid.contains("blizzard") or mid.contains("discharge") or mid.contains("eruption") or mid.contains("rock_slide"):
		return "burst"
	if move_data.category == MoveVFXData.Category.SPECIAL:
		return "projectile"
	return "slam"


static func play_move_launch_vfx(
	stage: Node,
	move_data: MoveVFXData,
	origin_xz: Vector2,
	target_xz: Vector2,
	dir_xz: Vector2,
	eff_elem_override: String = ""
) -> void:
	## Guarantees every move (Physical, Special, Status, Weather, Hazard, Buff/Debuff, Signature)
	## spawns crisp, fluid, clearly animated nearest-neighbor pixel VFX on launch so every move is unmistakable!
	if stage == null or not is_instance_valid(stage) or move_data == null:
		return
	var vid := move_data.vfx_id if not move_data.vfx_id.is_empty() else resolve_vfx_id_for_move(move_data)
	var arch := get_vfx_archetype(vid)
	var elem := eff_elem_override.strip_edges() if not eff_elem_override.strip_edges().is_empty() else move_data.element_type
	var shifted_type := not eff_elem_override.strip_edges().is_empty() and eff_elem_override.strip_edges().to_lower() != move_data.element_type.strip_edges().to_lower()
	var col: Color = (MoveDatabase.TYPE_COLORS.get(elem, Color("#F4A236")) as Color) if shifted_type else (move_data.vfx_color if move_data.vfx_color != Color.WHITE else (MoveDatabase.TYPE_COLORS.get(elem, Color("#F4A236")) as Color))

	# Stage 1 (Bespoke Multi-Stage Signature Charge-Up Flash + Ground Ring + Signature Move Action VFX!)
	if bool(arch.get("multistage", false)):
		if stage.has_method("spawn_move_signature_vfx"):
			stage.call("spawn_move_signature_vfx", _resolve_action_vfx_style(move_data, str(arch.get("style", ""))), origin_xz, target_xz, dir_xz, col.lightened(0.14), elem, move_data.move_id)
		elif stage.has_method("spawn_impact_burst"):
			stage.call("spawn_impact_burst", origin_xz, col.lightened(0.25), 0.78, elem, dir_xz, false)
		return

	# Status / Field / Buff / Debuff / Shield / Heal / Hazard bespoke fluid 3D HD-2D choreographies!
	if str(arch.get("kind", "")) == "status":
		var style := str(arch.get("style", "aura_up"))
		if stage.has_method("spawn_status_choreography"):
			stage.call("spawn_status_choreography", style, origin_xz, target_xz, col, elem, move_data.sets_hazard)
			return
		var anchor_xz := target_xz if style in ["aura_down", "hazard_drop"] else origin_xz
		if stage.has_method("spawn_impact_burst"):
			var burst_col := col
			if style == "heal_rise":
				burst_col = Color("#5CE880")
			elif style == "barrier_hex":
				burst_col = Color("#58D8FF")
			elif style == "aura_down":
				burst_col = col.darkened(0.15)
			stage.call("spawn_impact_burst", anchor_xz, burst_col, 0.78, elem, Vector2.UP, false)
		return

	var a_style := str(arch.get("style", ""))
	if a_style == "ring_wave":
		if stage.has_method("spawn_status_choreography"):
			stage.call("spawn_status_choreography", "terrain_pulse", origin_xz, target_xz, col, elem, "")
		elif stage.has_method("spawn_impact_burst"):
			stage.call("spawn_impact_burst", origin_xz, col, 0.72, elem, dir_xz, false)
		return

	var act_style := _resolve_action_vfx_style(move_data, a_style)
	if stage.has_method("spawn_move_signature_vfx"):
		stage.call("spawn_move_signature_vfx", act_style, origin_xz, target_xz, dir_xz, col, elem, move_data.move_id)
	elif stage.has_method("spawn_impact_burst"):
		stage.call("spawn_impact_burst", target_xz, col.lightened(0.16), 0.76, elem, dir_xz, false)


static func play_move_impact_vfx(
	stage: Node,
	move_data: MoveVFXData,
	impact_xz: Vector2,
	strike_dir: Vector2,
	is_crit_or_se: bool,
	eff_elem_override: String = ""
) -> void:
	## Stage 2 & 3 for Bespoke Multi-Stage Signature Moves + EVERY damaging impact:
	##   Stage 2: Crisp elemental impact flash burst + directional sparks
	##   Stage 3: Lingering elemental embers / frost / shockwave ring + persistent arena scar on heavy/crit/signature hits!
	if stage == null or not is_instance_valid(stage) or move_data == null:
		return
	var vid := move_data.vfx_id if not move_data.vfx_id.is_empty() else resolve_vfx_id_for_move(move_data)
	var arch := get_vfx_archetype(vid)
	var eff_elem := eff_elem_override.strip_edges() if not eff_elem_override.strip_edges().is_empty() else move_data.element_type
	var shifted_type := not eff_elem_override.strip_edges().is_empty() and eff_elem_override.strip_edges().to_lower() != move_data.element_type.strip_edges().to_lower()
	var col: Color = (MoveDatabase.TYPE_COLORS.get(eff_elem, Color("#F4A236")) as Color) if shifted_type else (move_data.vfx_color if move_data.vfx_color != Color.WHITE else (MoveDatabase.TYPE_COLORS.get(eff_elem, Color("#F4A236")) as Color))
	var is_multi := bool(arch.get("multistage", false))
	var heavy_slam := move_data.move_id in [
		"earthquake", "body_slam", "tectonic_belly_flop", "heavy_slam", "wood_hammer",
		"close_combat", "flare_blitz", "fire_blast", "draco_meteor", "precipice_blades",
		"rock_slide", "stone_edge", "surf", "blizzard", "double_edge", "brave_bird",
		"dragon_rush", "outrage", "meteor_mash", "wild_charge", "poltergeist",
	]
	if not is_multi and not heavy_slam and not is_crit_or_se:
		if move_data.power > 0 and stage.has_method("spawn_impact_burst"):
			stage.call("spawn_impact_burst", impact_xz, col.lightened(0.12), 0.74, eff_elem, strike_dir, false)
		return
	var scar_kind := str(arch.get("scar", ""))
	if scar_kind.is_empty():
		var el := eff_elem.strip_edges().to_lower()
		scar_kind = "splash" if el in ["water", "ice", "poison"] else ("scorch" if el in ["fire", "electric", "dragon", "dark", "ghost", "psychic"] else "crack")
	if (is_multi or heavy_slam) and stage.has_method("stamp_battle_scar"):
		var scar_sz := (1.38 if is_crit_or_se else 1.18) if is_multi else (1.12 if is_crit_or_se else 0.94)
		stage.call("stamp_battle_scar", impact_xz, scar_sz, col, scar_kind)
	if stage.has_method("spawn_impact_burst"):
		var linger_off := strike_dir.normalized() * 0.42 if strike_dir.length_squared() > 0.01 else Vector2(0.32, 0.0)
		var burst_r := 1.12 if is_multi else (0.96 if is_crit_or_se else 0.86)
		stage.call("spawn_impact_burst", impact_xz + linger_off, col.lightened(0.18), burst_r, eff_elem, strike_dir, is_multi or is_crit_or_se)


# ==============================================================================
# LEGENDARY & MYTHICAL FORM-CHANGE TRANSFORMATION PIXEL VFX (NEAREST-NEIGHBOR)
# ==============================================================================

static func _make_pixel_note_tex(col_a: Color, col_b: Color) -> ImageTexture:
	var key := "note_%s_%s" % [col_a.to_html(false), col_b.to_html(false)]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color(0.08, 0.08, 0.12, 0.96)
	# Crisp 12x12 eighth-note silhouette
	var fill_pts: Array[Vector2i] = [
		Vector2i(5, 2), Vector2i(6, 2), Vector2i(7, 2), Vector2i(8, 2), Vector2i(9, 2),
		Vector2i(5, 3), Vector2i(9, 3), Vector2i(5, 4), Vector2i(5, 5), Vector2i(5, 6), Vector2i(5, 7),
		Vector2i(3, 7), Vector2i(4, 7), Vector2i(3, 8), Vector2i(4, 8), Vector2i(5, 8), Vector2i(4, 9),
	]
	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	for p in fill_pts:
		for d in dirs:
			var np: Vector2i = p + d
			if np.x >= 0 and np.x < 12 and np.y >= 0 and np.y < 12:
				img.set_pixel(np.x, np.y, outline)
	for p in fill_pts:
		img.set_pixel(p.x, p.y, col_a if p.y <= 4 else col_b)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _make_pixel_hex_cell_tex(core_col: Color, edge_col: Color) -> ImageTexture:
	var key := "hex_%s_%s" % [core_col.to_html(false), edge_col.to_html(false)]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(10, 10, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(1, 9):
		var half := 3 if (y >= 3 and y <= 6) else (2 if (y == 2 or y == 7) else 1)
		for x in range(5 - half, 5 + half + 1):
			var is_b := (x == 5 - half or x == 5 + half or y == 1 or y == 8)
			img.set_pixel(x, y, edge_col if is_b else core_col)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func play_form_transform_vfx(
	host_arena: Node,
	stage: Node,
	world_xz: Vector2,
	kind: String,
	accent_color: Color = Color("#F4A236")
) -> Node2D:
	## Spawns crisp TEXTURE_FILTER_NEAREST pixel transformation VFX on MesozoicPixelVFXLayer
	## (self-freeing cleanly after ~0.48s with zero residual nodes):
	##   - "primal_volcanic": magma-gold Omega flash + volcanic ember burst (Primal Groudon)
	##   - "primal_abyssal" : sapphire-cyan Alpha rings + wave spray (Primal Kyogre)
	##   - "mega_ultra"     : prismatic delta starburst + rising shards (Mega Rayquaza / Mewtwo / Ultra Necrozma)
	##   - "meloetta_music" : floating pixel eighth-note burst (Meloetta Relic Song)
	##   - "zygarde_cells"  : converging emerald hexagonal cells -> core flash (Power Construct)
	if host_arena == null or not is_instance_valid(host_arena):
		return null
	var layer := ensure_vfx_layer(host_arena)
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return null

	var center := _project_arena_pos(stage, world_xz, 1.15)
	var container := Node2D.new()
	container.name = "LegendaryTransformVFX_%s" % kind
	container.position = _snap(center)
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(container)

	var core_col := accent_color.lerp(Color("#FFFCE8"), 0.70)
	var edge_col := accent_color.darkened(0.28)
	var ring := Sprite2D.new()
	ring.texture = _make_pixel_sigil_tex(accent_color, core_col, 42)
	ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ring.scale = Vector2(0.35, 0.35)
	container.add_child(ring)

	var particles: Array[Sprite2D] = []
	var start_pts: Array[Vector2] = []
	var end_pts: Array[Vector2] = []

	match kind:
		"meloetta_music":
			var note_tex_a := _make_pixel_note_tex(Color("#FFF8E0"), Color("#42E29B"))
			var note_tex_b := _make_pixel_note_tex(Color("#FFF8E0"), Color("#FF6A58"))
			for i in range(10):
				var sp := Sprite2D.new()
				sp.texture = note_tex_a if i % 2 == 0 else note_tex_b
				sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				var a := (float(i) / 10.0) * TAU
				var p0 := Vector2(cos(a) * 6.0, sin(a) * 4.0)
				var p1 := Vector2(cos(a) * 34.0, sin(a) * 18.0 - 20.0)
				sp.position = _snap(p0)
				container.add_child(sp)
				particles.append(sp)
				start_pts.append(p0)
				end_pts.append(p1)
		"zygarde_cells":
			var hex_tex := _make_pixel_hex_cell_tex(Color("#72FFA2"), Color("#123624"))
			for i in range(14):
				var sp := Sprite2D.new()
				sp.texture = hex_tex
				sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				var a := (float(i) / 14.0) * TAU
				var rad := 36.0 + float(i % 3) * 10.0
				var p0 := Vector2(cos(a) * rad, sin(a) * rad * 0.65 - 4.0)
				var p1 := Vector2(cos(a) * 3.0, sin(a) * 2.0)
				sp.position = _snap(p0)
				container.add_child(sp)
				particles.append(sp)
				start_pts.append(p0)
				end_pts.append(p1)
		_:
			var star_tex := _make_pixel_star_tex(core_col, accent_color, 11)
			var orb_tex := _make_pixel_orb_tex(core_col, accent_color, edge_col, 10)
			for i in range(12):
				var sp := Sprite2D.new()
				sp.texture = star_tex if i % 2 == 0 else orb_tex
				sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				var a := (float(i) / 12.0) * TAU
				var p0 := Vector2(cos(a) * 5.0, sin(a) * 3.0)
				var rise := -26.0 if kind == "primal_volcanic" else (-14.0 if kind == "mega_ultra" else -6.0)
				var p1 := Vector2(cos(a) * 36.0, sin(a) * 22.0 + rise)
				sp.position = _snap(p0)
				container.add_child(sp)
				particles.append(sp)
				start_pts.append(p0)
				end_pts.append(p1)

	if container.is_inside_tree():
		var dur := 0.48
		var tw := container.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(container):
				return
			var u := clampf(t / dur, 0.0, 1.0)
			var ease_u := 1.0 - pow(1.0 - u, 2.0)
			if is_instance_valid(ring):
				var rs := lerpf(0.35, 1.55, ease_u)
				ring.scale = Vector2(rs, rs * 0.72)
				ring.rotation = u * 1.4
				ring.modulate.a = clampf(1.2 - u * 1.2, 0.0, 1.0)
			for pi in range(particles.size()):
				if is_instance_valid(particles[pi]):
					particles[pi].position = _snap(start_pts[pi].lerp(end_pts[pi], ease_u))
					particles[pi].modulate.a = clampf(1.3 - u * 1.15, 0.0, 1.0)
		, 0.0, dur, dur)
		tw.tween_callback(func() -> void:
			if is_instance_valid(container):
				container.queue_free()
		)
	return container


static func _make_pixel_basalt_shard_tex(base_col: Color, accent_col: Color, sz: int = 8) -> ImageTexture:
	var key := "bshard_%s_%s_%d" % [base_col.to_html(false), accent_col.to_html(false), sz]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color("#0B0B0F")
	for y in range(1, sz - 1):
		var inset := 0 if (y >= 2 and y <= sz - 3) else 1
		for x in range(1 + inset, sz - 1 - inset):
			var is_edge := (x == 1 + inset or x == sz - 2 - inset or y == 1 or y == sz - 2)
			if is_edge:
				img.set_pixel(x, y, outline)
			elif y == 2 or x == 2 + inset:
				img.set_pixel(x, y, accent_col)
			else:
				img.set_pixel(x, y, base_col)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func spawn_basalt_shatter_vfx(
	host_arena: Node,
	stage: Node,
	world_xz: Vector2,
	head_offset_px: Vector2 = Vector2.ZERO,
	accent_color: Color = Color("#F4A236")
) -> Node2D:
	## Crisp TEXTURE_FILTER_NEAREST basalt-shatter burst triggered on 3-Head Boss Head Break.
	## Self-frees cleanly after 0.46s (zero residual nodes).
	if host_arena == null or not is_instance_valid(host_arena):
		return null
	var layer := ensure_vfx_layer(host_arena)
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return null

	var center := _snap(_project_arena_pos(stage, world_xz, 1.35) + head_offset_px)
	var container := Node2D.new()
	container.name = "TripleBossBasaltShatterVFX"
	container.position = center
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(container)

	var flash_ring := Sprite2D.new()
	flash_ring.texture = _make_pixel_sigil_tex(accent_color, Color("#FFF4C2"), 34)
	flash_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	flash_ring.scale = Vector2(0.35, 0.35)
	container.add_child(flash_ring)

	var shard_tex_a := _make_pixel_basalt_shard_tex(Color("#2B2C34"), Color("#8C6239"), 8)
	var shard_tex_b := _make_pixel_basalt_shard_tex(Color("#1A1B20"), accent_color, 7)
	var spark_tex := _make_pixel_star_tex(Color("#FFFCE0"), accent_color, 9)

	var sprites: Array[Sprite2D] = []
	var vels: Array[Vector2] = []
	var rots: Array[float] = []
	for i in range(14):
		var sp := Sprite2D.new()
		sp.texture = shard_tex_a if (i % 3 == 0) else (shard_tex_b if (i % 3 == 1) else spark_tex)
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var ang := (float(i) / 14.0) * TAU + (0.21 if (i % 2 == 0) else -0.14)
		var spd := 34.0 + float((i * 13) % 28)
		sp.position = Vector2.ZERO
		container.add_child(sp)
		sprites.append(sp)
		vels.append(Vector2(cos(ang) * spd, sin(ang) * spd * 0.72 - 18.0))
		rots.append((1.0 if (i % 2 == 0) else -1.0) * (3.2 + float(i % 4)))

	if container.is_inside_tree():
		var dur := 0.46
		var tw := container.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(container):
				return
			var u := clampf(t / dur, 0.0, 1.0)
			if is_instance_valid(flash_ring):
				var rs := lerpf(0.35, 1.45, 1.0 - pow(1.0 - u, 2.0))
				flash_ring.scale = Vector2(rs, rs)
				flash_ring.modulate.a = clampf(1.0 - u * 1.4, 0.0, 1.0)
			for si in range(sprites.size()):
				var sp := sprites[si]
				if is_instance_valid(sp):
					var v := vels[si]
					var px := v.x * t
					var py := v.y * t + 78.0 * t * t
					sp.position = _snap(Vector2(px, py))
					sp.rotation = rots[si] * t
					sp.modulate.a = clampf(1.25 - u * 1.25, 0.0, 1.0)
		, 0.0, dur, dur)
		tw.tween_callback(func() -> void:
			if is_instance_valid(container):
				container.queue_free()
		)
	return container


static func spawn_tri_convergence_vfx(
	host_arena: Node,
	stage: Node,
	boss_xz: Vector2,
	target_xz: Vector2,
	head_colors: Array[Color],
	head_offsets: Array[Vector2],
	windup_sec: float = 1.2
) -> Node2D:
	## Crisp TEXTURE_FILTER_NEAREST Tri-Convergence wind-up & convergence beam VFX:
	## Draws converging elemental pixel channels from each living head into a central
	## pulsing molten-amber core, warning the player to Perfect Parry [GRD] or Dodge [DDG].
	## Self-frees cleanly after windup_sec + 0.18s (zero residual nodes).
	if host_arena == null or not is_instance_valid(host_arena):
		return null
	var layer := ensure_vfx_layer(host_arena)
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return null

	var boss_pt := _snap(_project_arena_pos(stage, boss_xz, 1.35))
	var target_pt := _snap(_project_arena_pos(stage, target_xz, 1.05))
	var core_pt := _snap(boss_pt + Vector2(-18.0, -6.0))

	var container := Node2D.new()
	container.name = "TriConvergenceWindupVFX"
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(container)

	var core_sigil := Sprite2D.new()
	core_sigil.texture = _make_pixel_sigil_tex(Color("#FF7A2E"), Color("#FFF7C8"), 42)
	core_sigil.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	core_sigil.position = core_pt
	core_sigil.scale = Vector2(0.25, 0.25)
	container.add_child(core_sigil)

	var beams: Array[Line2D] = []
	var orbs: Array[Sprite2D] = []
	var origin_pts: Array[Vector2] = []
	var cnt := mini(head_colors.size(), head_offsets.size())
	if cnt <= 0:
		head_colors = [Color("#FF582E"), Color("#6EE8FF"), Color("#FFE042")]
		head_offsets = [Vector2(-22.0, -14.0), Vector2(0.0, -24.0), Vector2(22.0, -14.0)]
		cnt = 3

	for i in range(cnt):
		var col := head_colors[i]
		var opt := _snap(boss_pt + head_offsets[i])
		origin_pts.append(opt)
		var ln := Line2D.new()
		ln.width = 3.0
		ln.default_color = col
		ln.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ln.add_point(opt)
		ln.add_point(core_pt)
		container.add_child(ln)
		beams.append(ln)

		var orb := Sprite2D.new()
		orb.texture = _make_pixel_orb_tex(Color("#FFFCE8"), col, col.darkened(0.35), 11)
		orb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		orb.position = opt
		container.add_child(orb)
		orbs.append(orb)

	var strike_line := Line2D.new()
	strike_line.width = 4.0
	strike_line.default_color = Color(1.0, 0.34, 0.20, 0.0)
	strike_line.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	strike_line.add_point(core_pt)
	strike_line.add_point(target_pt)
	container.add_child(strike_line)

	if container.is_inside_tree():
		var total_dur := maxf(0.35, windup_sec) + 0.18
		var tw := container.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(container):
				return
			var u := clampf(t / maxf(0.1, windup_sec), 0.0, 1.0)
			if is_instance_valid(core_sigil):
				var s := lerpf(0.25, 1.30, u) + sin(t * 28.0) * 0.08
				core_sigil.scale = Vector2(s, s)
				core_sigil.rotation = t * 5.2
			for bi in range(beams.size()):
				if is_instance_valid(beams[bi]):
					beams[bi].width = lerpf(2.0, 5.0, u)
				if is_instance_valid(orbs[bi]):
					var p_orb := origin_pts[bi].lerp(core_pt, clampf(u * 1.15, 0.0, 1.0))
					orbs[bi].position = _snap(p_orb)
			if is_instance_valid(strike_line):
				if t >= windup_sec - 0.35 and t <= windup_sec:
					var flash_a := 0.55 + 0.35 * absf(sin(t * 32.0))
					strike_line.default_color = Color(1.0, 0.36, 0.20, flash_a)
					strike_line.width = 3.0
				elif t > windup_sec:
					var post_u := clampf((t - windup_sec) / 0.18, 0.0, 1.0)
					strike_line.default_color = Color(1.0, 0.92, 0.55, 1.0 - post_u)
					strike_line.width = lerpf(10.0, 2.0, post_u)
					container.modulate.a = 1.0 - post_u
		, 0.0, total_dur, total_dur)
		tw.tween_callback(func() -> void:
			if is_instance_valid(container):
				container.queue_free()
		)
	return container


# ==============================================================================
# BESPOKE 3-STAGE TRI-CONVERGENCE BOSS ATTACK CHOREOGRAPHIES
#   1. Zapmolcuno  -> tri_storm_convergence (0.08s hit-stop)
#   2. Paldiatina  -> cataclysm_of_creation (0.09s hit-stop)
#   3. Zekyushiram -> primordial_tri_flare  (0.09s hit-stop)
# Strict TEXTURE_FILTER_NEAREST, dynamic living_heads filtering, 0.18s Perfect
# Parry diamond cue (1.02s..1.20s), Tri-Break cancellation + golden shatter-burst,
# and guaranteed 1.5s Stage 3 zero-leak cleanup.
# ==============================================================================

const TRI_CONVERGENCE_SEQUENCE_MAP: Dictionary = {
	"zapmolcuno": "tri_storm_convergence",
	"paldiatina": "cataclysm_of_creation",
	"zekyushiram": "primordial_tri_flare",
	"kyodonquaza": "cataclysmic_convergence",
	"enraicune": "tri_beast_stampede",
	"regiregi": "titan_braille_overdrive",
	"mewdeosect": "techno_cosmic_ruin",
	"mewlebichi": "celestial_wish_bloom",
	"tri_epoch_sovereign": "epochal_tri_pulse",
	"fossil_tricore_sovereign": "primordial_extinction",
}

const TRI_CONVERGENCE_HITSTOP_MAP: Dictionary = {
	"tri_storm_convergence": 0.08,
	"cataclysm_of_creation": 0.09,
	"primordial_tri_flare": 0.09,
	"cataclysmic_convergence": 0.09,
	"tri_beast_stampede": 0.08,
	"titan_braille_overdrive": 0.08,
	"techno_cosmic_ruin": 0.08,
	"celestial_wish_bloom": 0.08,
	"epochal_tri_pulse": 0.08,
	"primordial_extinction": 0.09,
}


static func resolve_tri_convergence_sequence_id(boss_or_move_id: String) -> String:
	var k := boss_or_move_id.strip_edges().to_lower()
	match k:
		"zapmolcuno", "tri_storm_convergence", "legendary_birds", "thu_fi_zer":
			return "tri_storm_convergence"
		"paldiatina", "cataclysm_of_creation", "creation_trio", "dialpalkatina":
			return "cataclysm_of_creation"
		"zekyushiram", "kyurem_original", "kyuzekram", "primordial_tri_flare", "tao_trio":
			return "primordial_tri_flare"
		"kyodonquaza", "cataclysmic_convergence", "weather_trio", "raykyodon", "kyoudon_quaza":
			return "cataclysmic_convergence"
		"enraicune", "tri_beast_stampede", "legendary_beasts", "suiraitei":
			return "tri_beast_stampede"
		"regiregi", "titan_braille_overdrive", "legendary_titans", "regitrio":
			return "titan_braille_overdrive"
		"mewdeosect", "techno_cosmic_ruin", "bio_anomaly_trio", "deomewsect":
			return "techno_cosmic_ruin"
		"mewlebichi", "celestial_wish_bloom", "mythical_trio", "mewlebachi":
			return "celestial_wish_bloom"
		"kindle_tri_starter", "tri_epoch_sovereign", "epochal_tri_pulse", "mesozoic_starters", "mesozoic_starters_apex":
			return "epochal_tri_pulse"
		"fossil_triple_apex", "fossil_tricore_sovereign", "primordial_extinction", "legendary_fossils", "kpg_apex_sovereign":
			return "primordial_extinction"
		_:
			return k


static func has_tri_convergence_sequence(boss_or_move_id: String) -> bool:
	var seq := resolve_tri_convergence_sequence_id(boss_or_move_id)
	return TRI_CONVERGENCE_HITSTOP_MAP.has(seq)


static func _normalize_living_heads(living_heads: Array[String]) -> Dictionary:
	var out: Dictionary = {}
	for raw_h in living_heads:
		var k := str(raw_h).strip_edges().to_lower()
		if not k.is_empty():
			out[k] = true
	return out


static func _resolve_host_from_caster(caster: Node2D, host_arena: Node) -> Node:
	if host_arena != null and is_instance_valid(host_arena):
		return host_arena
	if caster != null and is_instance_valid(caster):
		var cur: Node = caster
		while cur != null:
			if cur.has_method("trigger_hit_stop") or cur.get_node_or_null(VFX_LAYER_NAME) != null:
				return cur
			cur = cur.get_parent()
		if caster.is_inside_tree() and caster.get_tree() != null and caster.get_tree().current_scene != null:
			return caster.get_tree().current_scene
		return caster.get_parent() if caster.get_parent() != null else caster
	return null


static func _cleanup_tri_convergence_nodes(run_state: Dictionary) -> void:
	for arr_k in ["stage1_nodes", "stage2_nodes", "stage3_nodes", "modulate_nodes"]:
		var arr: Variant = run_state.get(arr_k, [])
		if arr is Array:
			for n in (arr as Array):
				if is_instance_valid(n) and n is Node:
					if n is CanvasModulate:
						(n as CanvasModulate).color = Color.WHITE
					(n as Node).queue_free()
			(arr as Array).clear()


static func _track_run_node(run_state: Dictionary, bucket: String, node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	var arr: Array = run_state.get(bucket, []) as Array
	arr.append(node)
	run_state[bucket] = arr


static func _get_pixel_slice_shader() -> Shader:
	if _pixel_slice_shader_cache != null:
		return _pixel_slice_shader_cache
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform sampler2D SCREEN_TEX : hint_screen_texture, filter_nearest;
uniform float slice_strength : hint_range(0.0, 1.0) = 0.0;
uniform float slice_time : hint_range(0.0, 20.0) = 0.0;
uniform float band_center_y : hint_range(0.0, 1.0) = 0.5;
uniform float band_half_h : hint_range(0.05, 0.5) = 0.22;

void fragment() {
	vec2 uv = SCREEN_UV;
	float dy = abs(uv.y - band_center_y);
	float in_band = step(dy, band_half_h);
	// Quantized horizontal 3-pixel-row slices (strict nearest-neighbor, zero blur!)
	float row_id = floor(uv.y * 80.0);
	float hash = fract(sin(row_id * 127.1 + floor(slice_time * 24.0) * 311.7) * 43758.5453);
	float dir = (hash > 0.5) ? 1.0 : -1.0;
	float amp = (hash > 0.28 ? 1.0 : 0.0) * slice_strength * in_band;
	float px_shift = floor(amp * 7.0 + 0.5) * dir / 384.0;
	vec2 shifted_uv = vec2(clamp(uv.x + px_shift, 0.0, 1.0), uv.y);
	vec4 base_col = texture(SCREEN_TEX, shifted_uv);
	// Subtle magenta-cyan dimensional tear fringe on shifted slices only
	float fringe = step(0.002, abs(px_shift));
	vec3 tear_tint = mix(vec3(0.94, 0.36, 0.91), vec3(0.47, 0.85, 1.0), step(0.0, dir));
	vec3 final_rgb = mix(base_col.rgb, mix(base_col.rgb, tear_tint, 0.34), fringe * slice_strength);
	COLOR = vec4(final_rgb, base_col.a * in_band * step(0.01, slice_strength));
}
"""
	_pixel_slice_shader_cache = sh
	return sh


static func _make_pixel_ice_shard_4pt_tex(core_col: Color, mid_col: Color, rim_col: Color, sz: int = 13) -> ImageTexture:
	var key := "ice4pt_%s_%s_%s_%d" % [core_col.to_html(false), mid_col.to_html(false), rim_col.to_html(false), sz]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var mid := int(sz / 2)
	for y in range(sz):
		for x in range(sz):
			var dx := absi(x - mid)
			var dy := absi(y - mid)
			var manh := dx + dy
			var is_arm := (dx == 0 or dy == 0) and manh <= mid
			var is_core := manh <= 2
			var is_diag := (dx == 1 and dy == 1)
			if is_core:
				img.set_pixel(x, y, core_col if manh <= 1 else mid_col)
			elif is_diag:
				img.set_pixel(x, y, rim_col)
			elif is_arm:
				img.set_pixel(x, y, mid_col if manh <= mid - 2 else rim_col)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _make_pixel_diamond_parry_tex(accent_variant: String = "gold") -> ImageTexture:
	var key := "parry_cue_diamond_27_%s" % accent_variant
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	# Crisp 27x27 1px diamond reticle (red-gold #FFBE3B/#E63946 or crimson-violet #E63946/#F3D9FF) — strict TEXTURE_FILTER_NEAREST
	var sz := 27
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var mid := 13
	var col_outer := Color("#E63946")
	var col_inner := Color("#F3D9FF") if accent_variant == "crimson_violet" else Color("#FFBE3B")
	var col_hi := Color("#F3D9FF") if accent_variant == "crimson_violet" else Color("#FFFBE6")
	for y in range(sz):
		for x in range(sz):
			var d := absi(x - mid) + absi(y - mid)
			if d == 12:
				img.set_pixel(x, y, col_outer)
			elif d == 11:
				img.set_pixel(x, y, col_inner)
			elif d == 7:
				img.set_pixel(x, y, col_inner)
			elif d == 6:
				img.set_pixel(x, y, col_outer)
			elif (x == mid and (y <= 2 or y >= sz - 3)) or (y == mid and (x <= 2 or x >= sz - 3)):
				img.set_pixel(x, y, col_hi if (d >= 12) else col_inner)
			elif d <= 1:
				img.set_pixel(x, y, col_hi)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _spawn_perfect_parry_cue_reticle(
	layer: CanvasLayer,
	target_pos: Vector2,
	duration: float = TRI_CONVERGENCE_PARRY_CUE_SEC,
	accent_variant: String = "gold",
	parent_override: Node = null
) -> Node2D:
	## Universal Perfect Parry Cue:
	## Flashes a crisp 1px diamond reticle over target_pos paired with a sharp metallic-chime SFX
	## for unmistakable GRD / DDG timing!
	var host_parent: Node = parent_override if is_instance_valid(parent_override) else _get_vfx_root(layer)
	if not is_instance_valid(host_parent):
		return null

	var container := Node2D.new()
	container.name = "ParryCueDiamondReticle"
	container.position = _snap(target_pos)
	container.z_index = 18
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host_parent.add_child(container)

	var sp := Sprite2D.new()
	sp.name = "Diamond1pxSprite"
	sp.texture = _make_pixel_diamond_parry_tex(accent_variant)
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.scale = Vector2(1.45, 1.45)
	container.add_child(sp)

	# Crisp metallic-chime audio cue
	var tree := container.get_tree()
	if tree != null:
		var am := tree.root.get_node_or_null("AudioManager")
		if am != null and am.has_method("play_sfx"):
			am.call("play_sfx", "sfx_iron_clang", 0.0, -1.0)
			am.call("play_sfx", "shiny_chime", 0.02, -5.5)

	if container.is_inside_tree():
		var tw := container.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(container) or not is_instance_valid(sp):
				return
			var u := clampf(t / maxf(0.04, duration), 0.0, 1.0)
			var s := lerpf(1.45, 0.92, u)
			sp.scale = Vector2(s, s)
			var flash_hi := (int(floor(t * 34.0)) % 2 == 0)
			var hi_col := Color("#F3D9FF") if accent_variant == "crimson_violet" else Color("#FFFBE6")
			sp.modulate = hi_col if (u > 0.55 and flash_hi) else Color.WHITE
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(container):
				container.queue_free()
		)
	return container


## Immediately cancels any active Tri-Convergence Stage 3 hazards when the player
## lands a Tri-Break Stagger (Perfect Parry / Dodge) and erupts a crisp golden
## shatter-burst shockwave around the boss (TEXTURE_FILTER_NEAREST, self-freeing).
static func cancel_tri_convergence_for_tri_break(
	host_arena: Node,
	boss_screen_pos: Vector2
) -> Node2D:
	if host_arena == null or not is_instance_valid(host_arena):
		return null
	var hid := host_arena.get_instance_id()
	if _tri_convergence_runs.has(hid):
		var st: Dictionary = _tri_convergence_runs[hid] as Dictionary
		st["cancelled"] = true
		_cleanup_tri_convergence_nodes(st)
		_tri_convergence_runs.erase(hid)
	last_tri_convergence_telemetry["stage3_cancelled"] = true

	var layer := ensure_vfx_layer(host_arena)
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return null

	var container := Node2D.new()
	container.name = "TriBreakGoldenShatterVFX"
	container.position = _snap(boss_screen_pos)
	container.z_index = 16
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(container)

	# Expanding jagged golden shatter ring
	var ring := Line2D.new()
	ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ring.antialiased = false
	ring.width = 3.0
	ring.default_color = Color("#FFBE3B")
	ring.closed = true
	container.add_child(ring)

	var inner_ring := Line2D.new()
	inner_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	inner_ring.antialiased = false
	inner_ring.width = 2.0
	inner_ring.default_color = Color("#FFFBE6")
	inner_ring.closed = true
	container.add_child(inner_ring)

	var shard_tex := _make_pixel_star_tex(Color("#FFFBE6"), Color("#FFBE3B"), 11)
	var basalt_gold_tex := _make_pixel_basalt_shard_tex(Color("#8C6239"), Color("#FFE27A"), 7)
	var shards: Array[Sprite2D] = []
	var vels: Array[Vector2] = []
	for i in range(14):
		var sp := Sprite2D.new()
		sp.texture = shard_tex if (i % 2 == 0) else basalt_gold_tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var ang := (float(i) / 14.0) * TAU
		var spd := 48.0 + float((i * 19) % 34)
		container.add_child(sp)
		shards.append(sp)
		vels.append(Vector2(cos(ang) * spd, sin(ang) * spd * 0.78))

	if container.is_inside_tree():
		var dur := 0.46
		var tw := container.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(container):
				return
			var u := clampf(t / dur, 0.0, 1.0)
			var ease_u := 1.0 - pow(1.0 - u, 2.0)
			var rad := lerpf(8.0, 56.0, ease_u)
			var pts_o := PackedVector2Array()
			var pts_i := PackedVector2Array()
			for vi in range(12):
				var a := (float(vi) / 12.0) * TAU
				var jag := 4.0 if (vi % 2 == 0) else -2.0
				pts_o.append(_snap(Vector2(cos(a) * (rad + jag), sin(a) * (rad + jag) * 0.72)))
				pts_i.append(_snap(Vector2(cos(a) * (rad * 0.68), sin(a) * (rad * 0.68) * 0.72)))
			if is_instance_valid(ring):
				ring.points = pts_o
				ring.modulate.a = clampf(1.2 - u * 1.2, 0.0, 1.0)
			if is_instance_valid(inner_ring):
				inner_ring.points = pts_i
				inner_ring.modulate.a = clampf(1.0 - u * 1.4, 0.0, 1.0)
			for si in range(shards.size()):
				if is_instance_valid(shards[si]):
					shards[si].position = _snap(vels[si] * t)
					shards[si].rotation = (1.0 if si % 2 == 0 else -1.0) * t * 6.0
					shards[si].modulate.a = clampf(1.25 - u * 1.25, 0.0, 1.0)
		, 0.0, dur, dur)
		tw.tween_callback(func() -> void:
			if is_instance_valid(container):
				container.queue_free()
		)
	return container


static func _make_pixel_clockwork_rune_tex(sz: int = 64) -> ImageTexture:
	var key := "clockwork_rune_%d" % sz
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := float(sz - 1) * 0.5
	var steel := Color("#A8C8E8")
	var cyan_hi := Color("#78E4FF")
	var gold_gear := Color("#D8B86A")
	var dark_rim := Color("#1E2434")
	for y in range(sz):
		for x in range(sz):
			var v := Vector2(float(x) - c, float(y) - c)
			var r := v.length()
			var ang := atan2(v.y, v.x)
			var tooth := sin(ang * 12.0)
			# Outer gear ring with 12 notched pixel teeth
			if r >= 25.0 and r <= 27.5:
				img.set_pixel(x, y, steel)
			elif r > 27.5 and r <= 30.2 and tooth > 0.35:
				img.set_pixel(x, y, gold_gear)
			elif r >= 23.5 and r < 25.0:
				img.set_pixel(x, y, dark_rim)
			# Inner celestial dial ring
			elif r >= 15.0 and r <= 16.6:
				img.set_pixel(x, y, cyan_hi)
			elif r >= 3.0 and r <= 5.0:
				img.set_pixel(x, y, gold_gear)
			elif r < 3.0:
				img.set_pixel(x, y, Color("#FFFBE6"))
			# 12 radial hour markers
			elif r >= 17.5 and r <= 23.0 and absf(sin(ang * 6.0)) < 0.09:
				img.set_pixel(x, y, cyan_hi)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _spawn_stage1_tri_storm(
	layer: CanvasLayer,
	caster_pos: Vector2,
	target_pos: Vector2,
	living: Dictionary,
	run_state: Dictionary,
	duration: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "TriStormStage1VFX"
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage1_nodes", root)

	var orb_pos := _snap(caster_pos + Vector2(-10.0, -28.0))
	var floor_pos := _snap(target_pos + Vector2(0.0, 10.0))

	# Pulsing overhead convergence orb + crisp floor reticle
	var orb := Sprite2D.new()
	orb.name = "OverheadStormOrb"
	orb.texture = _make_pixel_orb_tex(Color("#FFFCE8"), Color("#FFE14D"), Color("#FF5A1F"), 20)
	orb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	orb.position = orb_pos
	orb.scale = Vector2(0.35, 0.35)
	root.add_child(orb)

	var floor_ret := Sprite2D.new()
	floor_ret.name = "StormFloorReticle"
	floor_ret.texture = _make_pixel_sigil_tex(Color("#FFE14D"), Color("#63E2FF"), 46)
	floor_ret.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	floor_ret.position = floor_pos
	floor_ret.scale = Vector2(0.85, 0.42)
	root.add_child(floor_ret)

	var head_specs := [
		["articuno", Color("#63E2FF"), Vector2(-26.0, -10.0)],
		["zapdos",   Color("#FFE14D"), Vector2(0.0, -20.0)],
		["moltres",  Color("#FF5A1F"), Vector2(26.0, -10.0)],
	]
	var stream_nodes: Array[Dictionary] = []
	for hs in head_specs:
		var hid := str(hs[0])
		if not living.has(hid):
			continue
		(run_state["stage1_layers"] as Array).append(hid)
		var col: Color = hs[1] as Color
		var off: Vector2 = hs[2] as Vector2
		var grp := Node2D.new()
		grp.name = "Layer_%s" % hid
		grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(grp)

		var start_pt := _snap(caster_pos + off)
		var ln := Line2D.new()
		ln.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ln.antialiased = false
		ln.width = 2.0
		ln.default_color = col
		ln.add_point(start_pt)
		ln.add_point(orb_pos)
		grp.add_child(ln)

		var p_tex := _make_pixel_ice_shard_4pt_tex(Color("#FFFFFF"), col, col.darkened(0.35), 9) if hid == "articuno" else _make_pixel_orb_tex(Color("#FFFCE8"), col, col.darkened(0.35), 8)
		var beads: Array[Sprite2D] = []
		for bi in range(4):
			var sp := Sprite2D.new()
			sp.texture = p_tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.position = start_pt
			grp.add_child(sp)
			beads.append(sp)
		stream_nodes.append({ "start": start_pt, "line": ln, "beads": beads, "phase": float(stream_nodes.size()) * 0.25 })

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, duration), 0.0, 1.0)
			if is_instance_valid(orb):
				var s := lerpf(0.35, 1.40, u) + sin(t * 28.0) * 0.08
				orb.scale = Vector2(s, s)
			if is_instance_valid(floor_ret):
				floor_ret.rotation = t * 3.4
				var frs := lerpf(0.55, 1.15, u)
				floor_ret.scale = Vector2(frs, frs * 0.48)
			for sn in stream_nodes:
				var st_pt: Vector2 = sn["start"]
				var beads_arr: Array = sn["beads"]
				var ph: float = float(sn["phase"])
				for bi in range(beads_arr.size()):
					var sp := beads_arr[bi] as Sprite2D
					if is_instance_valid(sp):
						var bu := fmod(t * 2.2 + float(bi) * 0.25 + ph, 1.0)
						var arc := Vector2(0.0, -sin(bu * PI) * 8.0)
						sp.position = _snap(st_pt.lerp(orb_pos, bu) + arc)
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _spawn_stage2_tri_storm(
	layer: CanvasLayer,
	target_pos: Vector2,
	living: Dictionary,
	run_state: Dictionary,
	host_arena: Node,
	duration: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "TriStormStage2VFX"
	root.position = _snap(target_pos)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage2_nodes", root)

	# 1. Zapdos layer: _spawn_sky_pillar() vertical pixel lightning + jagged fork bolts
	var bolt_lines: Array[Line2D] = []
	if living.has("zapdos"):
		(run_state["stage2_layers"] as Array).append("zapdos")
		var pillar := _spawn_sky_pillar(layer, target_pos, [Color("#FFFCE8"), Color("#FFE14D"), Color("#E69B1E")], 0.08, host_arena, duration)
		if is_instance_valid(pillar):
			pillar.name = "Layer_zapdos_SkyPillar"
			_track_run_node(run_state, "stage2_nodes", pillar)
		var zap_grp := Node2D.new()
		zap_grp.name = "Layer_zapdos"
		zap_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(zap_grp)
		for bx: float in [-18.0, 0.0, 18.0]:
			var bolt := Line2D.new()
			bolt.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			bolt.antialiased = false
			bolt.width = 3.0 if bx == 0.0 else 2.0
			bolt.default_color = Color("#FFFBE0") if bx == 0.0 else Color("#FFE14D")
			var pts := PackedVector2Array()
			for seg in range(9):
				var sy: float = lerpf(-target_pos.y - 12.0, 10.0, float(seg) / 8.0)
				var sx: float = bx + (8.0 if seg % 2 == 0 else -8.0) * (0.0 if (seg == 0 or seg == 8) else 1.0)
				pts.append(_snap(Vector2(sx, sy)))
			bolt.points = pts
			zap_grp.add_child(bolt)
			bolt_lines.append(bolt)

	# 2. Articuno layer: _spawn_elemental_vortex() + 12 crisp 4-point pixel ice shards
	var ice_shards: Array[Sprite2D] = []
	var ice_angles: Array[float] = []
	if living.has("articuno"):
		(run_state["stage2_layers"] as Array).append("articuno")
		var vortex := _spawn_elemental_vortex(layer, target_pos, [Color("#ECFCFF"), Color("#63E2FF"), Color("#1890CC")], true, duration)
		if is_instance_valid(vortex):
			vortex.name = "Layer_articuno_Vortex"
			_track_run_node(run_state, "stage2_nodes", vortex)
		var art_grp := Node2D.new()
		art_grp.name = "Layer_articuno"
		art_grp.z_index = 4
		art_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(art_grp)
		var shard_tex := _make_pixel_ice_shard_4pt_tex(Color("#FFFFFF"), Color("#63E2FF"), Color("#1B74B8"), 13)
		for i in range(12):
			var sp := Sprite2D.new()
			sp.texture = shard_tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			art_grp.add_child(sp)
			ice_shards.append(sp)
			ice_angles.append((float(i) / 12.0) * TAU)

	# 3. Moltres layer: Expanding crimson fire ring + jagged pixel flame crests
	var fire_ring: Line2D = null
	var fire_ring_inner: Line2D = null
	var fire_flames: Array[Polygon2D] = []
	if living.has("moltres"):
		(run_state["stage2_layers"] as Array).append("moltres")
		var mol_grp := Node2D.new()
		mol_grp.name = "Layer_moltres"
		mol_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(mol_grp)

		fire_ring = Line2D.new()
		fire_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		fire_ring.antialiased = false
		fire_ring.width = 4.0
		fire_ring.default_color = Color("#FF5A1F")
		fire_ring.closed = true
		mol_grp.add_child(fire_ring)

		fire_ring_inner = Line2D.new()
		fire_ring_inner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		fire_ring_inner.antialiased = false
		fire_ring_inner.width = 2.0
		fire_ring_inner.default_color = Color("#FFE07A")
		fire_ring_inner.closed = true
		mol_grp.add_child(fire_ring_inner)

		for fi in range(8):
			var fl := Polygon2D.new()
			fl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			fl.color = Color("#FF5A1F") if fi % 2 == 0 else Color("#E62E2D")
			fl.polygon = PackedVector2Array([Vector2(-4, 2), Vector2(0, -14), Vector2(4, 2), Vector2(0, 5)])
			mol_grp.add_child(fl)
			fire_flames.append(fl)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, duration), 0.0, 1.0)
			var ease_u := 1.0 - pow(1.0 - u, 2.0)
			# Flicker lightning bolts
			for bi in range(bolt_lines.size()):
				var bl := bolt_lines[bi]
				if is_instance_valid(bl):
					bl.visible = (int(floor(t * 28.0) + bi) % 3 != 0) or u < 0.35
					bl.modulate.a = clampf(1.3 - u * 1.1, 0.0, 1.0)
			# Orbit & expand 4-point ice shards clearly outside the lightning column
			for ii in range(ice_shards.size()):
				var sp := ice_shards[ii]
				if is_instance_valid(sp):
					var a := ice_angles[ii] + t * 4.2
					var r := lerpf(24.0, 56.0, ease_u)
					var y_rise := -lerpf(8.0, 34.0, ease_u) * (1.0 if ii % 2 == 0 else 0.45)
					sp.position = _snap(Vector2(cos(a) * r, sin(a) * r * 0.56 + y_rise))
					sp.modulate.a = clampf(1.3 - u * 1.1, 0.0, 1.0)
			# Expand crimson fire ring
			if is_instance_valid(fire_ring) and is_instance_valid(fire_ring_inner):
				var fr := lerpf(12.0, 62.0, ease_u)
				var pts_f := PackedVector2Array()
				var pts_fi := PackedVector2Array()
				for vi in range(16):
					var va := (float(vi) / 16.0) * TAU
					var jag := 4.0 if vi % 2 == 0 else -2.0
					pts_f.append(_snap(Vector2(cos(va) * (fr + jag), sin(va) * (fr + jag) * 0.44 + 8.0)))
					pts_fi.append(_snap(Vector2(cos(va) * (fr * 0.78), sin(va) * (fr * 0.78) * 0.44 + 8.0)))
				fire_ring.points = pts_f
				fire_ring_inner.points = pts_fi
				fire_ring.modulate.a = clampf(1.35 - u * 1.2, 0.0, 1.0)
				fire_ring_inner.modulate.a = clampf(1.2 - u * 1.3, 0.0, 1.0)
				for fi in range(fire_flames.size()):
					if is_instance_valid(fire_flames[fi]):
						var fa := (float(fi) / float(fire_flames.size())) * TAU + t * 1.8
						fire_flames[fi].position = _snap(Vector2(cos(fa) * fr, sin(fa) * fr * 0.44 + 6.0))
						fire_flames[fi].modulate.a = clampf(1.3 - u * 1.2, 0.0, 1.0)
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _spawn_stage3_tri_storm(
	layer: CanvasLayer,
	target_pos: Vector2,
	living: Dictionary,
	run_state: Dictionary,
	fade_sec: float = TRI_CONVERGENCE_STAGE3_FADE_SEC
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "TriStormStage3Decals"
	root.position = _snap(target_pos + Vector2(0.0, 10.0))
	root.z_index = -3
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage3_nodes", root)

	var cinders: Array[Sprite2D] = []
	var sparks: Array[Line2D] = []

	if living.has("articuno"):
		(run_state["stage3_layers"] as Array).append("articuno")
		var art_grp := Node2D.new()
		art_grp.name = "Layer_articuno"
		art_grp.z_index = 4
		art_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(art_grp)
		# Jagged frost rime floor patch
		var rime := Polygon2D.new()
		rime.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rime.color = Color("#63E2FF", 0.55)
		rime.polygon = PackedVector2Array([
			Vector2(-32, 0), Vector2(-22, -9), Vector2(-6, -12), Vector2(14, -10),
			Vector2(30, -2), Vector2(20, 8), Vector2(2, 11), Vector2(-18, 9),
		])
		art_grp.add_child(rime)
		var rime_hi := Line2D.new()
		rime_hi.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rime_hi.antialiased = false
		rime_hi.width = 1.0
		rime_hi.default_color = Color("#E8FCFF", 0.82)
		rime_hi.closed = true
		rime_hi.points = rime.polygon
		art_grp.add_child(rime_hi)

	if living.has("moltres"):
		(run_state["stage3_layers"] as Array).append("moltres")
		var mol_grp := Node2D.new()
		mol_grp.name = "Layer_moltres"
		mol_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(mol_grp)
		var c_tex := _make_pixel_orb_tex(Color("#FFF2A6"), Color("#FF5A1F"), Color("#8A1E14"), 6)
		for ci in range(8):
			var sp := Sprite2D.new()
			sp.texture = c_tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.position = _snap(Vector2(-24.0 + float(ci) * 7.0, -4.0 + float((ci * 5) % 9)))
			mol_grp.add_child(sp)
			cinders.append(sp)

	if living.has("zapdos"):
		(run_state["stage3_layers"] as Array).append("zapdos")
		var zap_grp := Node2D.new()
		zap_grp.name = "Layer_zapdos"
		zap_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(zap_grp)
		for zi in range(5):
			var spk := Line2D.new()
			spk.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spk.antialiased = false
			spk.width = 1.5
			spk.default_color = Color("#FFE14D")
			var ox := -22.0 + float(zi) * 11.0
			var oy := -5.0 if zi % 2 == 0 else 4.0
			spk.points = PackedVector2Array([
				_snap(Vector2(ox, oy)),
				_snap(Vector2(ox + 4.0, oy - 4.0)),
				_snap(Vector2(ox + 8.0, oy + 1.0)),
			])
			zap_grp.add_child(spk)
			sparks.append(spk)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, fade_sec), 0.0, 1.0)
			root.modulate.a = clampf(1.0 - u, 0.0, 1.0)
			for ci in range(cinders.size()):
				if is_instance_valid(cinders[ci]):
					cinders[ci].position.y = floorf((-4.0 + float((ci * 5) % 9)) - u * 16.0)
			for zi in range(sparks.size()):
				if is_instance_valid(sparks[zi]):
					sparks[zi].visible = (int(floor(t * 20.0) + zi) % 2 == 0)
		, 0.0, fade_sec, fade_sec)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _spawn_stage1_cataclysm(
	layer: CanvasLayer,
	caster_pos: Vector2,
	target_pos: Vector2,
	living: Dictionary,
	run_state: Dictionary,
	duration: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return

	# Brief desaturated steel-violet CanvasModulate + backdrop wash (guaranteed restored/freed!)
	var cmod := CanvasModulate.new()
	cmod.name = "CataclysmCanvasModulate"
	cmod.color = Color(0.76, 0.72, 0.90, 1.0)
	layer.add_child(cmod)
	_track_run_node(run_state, "modulate_nodes", cmod)

	var root := Node2D.new()
	root.name = "CataclysmStage1VFX"
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage1_nodes", root)

	var wash := Polygon2D.new()
	wash.name = "CataclysmSteelVioletWash"
	wash.z_index = -10
	wash.color = Color(0.24, 0.20, 0.36, 0.24)
	wash.polygon = PackedVector2Array([Vector2(-20, -20), Vector2(404, -20), Vector2(404, 260), Vector2(-20, 260)])
	root.add_child(wash)

	var floor_pos := _snap(target_pos + Vector2(0.0, 10.0))
	var clock_sp: Sprite2D = null
	var clock_hand: Line2D = null
	var portal_poly: Polygon2D = null
	var rift_cracks: Array[Line2D] = []

	if living.has("dialga"):
		(run_state["stage1_layers"] as Array).append("dialga")
		var d_grp := Node2D.new()
		d_grp.name = "Layer_dialga"
		d_grp.position = _snap(caster_pos + Vector2(-12.0, -8.0))
		d_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(d_grp)
		clock_sp = Sprite2D.new()
		clock_sp.texture = _make_pixel_clockwork_rune_tex(64)
		clock_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		d_grp.add_child(clock_sp)
		clock_hand = Line2D.new()
		clock_hand.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		clock_hand.antialiased = false
		clock_hand.width = 2.0
		clock_hand.default_color = Color("#FFFBE6")
		clock_hand.points = PackedVector2Array([Vector2.ZERO, Vector2(0, -18)])
		d_grp.add_child(clock_hand)

	if living.has("palkia"):
		(run_state["stage1_layers"] as Array).append("palkia")
		var p_grp := Node2D.new()
		p_grp.name = "Layer_palkia"
		p_grp.position = _snap(target_pos)
		p_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(p_grp)
		for ci in range(4):
			var cr := Line2D.new()
			cr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			cr.antialiased = false
			cr.width = 2.0
			cr.default_color = Color("#F05CE8")
			var ang := (float(ci) / 4.0) * TAU + 0.45
			var dir := Vector2(cos(ang), sin(ang) * 0.7)
			var perp := Vector2(-dir.y, dir.x)
			cr.points = PackedVector2Array([
				_snap(dir * 8.0),
				_snap(dir * 20.0 + perp * 5.0),
				_snap(dir * 32.0 - perp * 4.0),
				_snap(dir * 42.0),
			])
			p_grp.add_child(cr)
			rift_cracks.append(cr)

	if living.has("giratina"):
		(run_state["stage1_layers"] as Array).append("giratina")
		var g_grp := Node2D.new()
		g_grp.name = "Layer_giratina"
		g_grp.position = floor_pos
		g_grp.z_index = -2
		g_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(g_grp)
		portal_poly = Polygon2D.new()
		portal_poly.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		portal_poly.color = Color("#120D1A", 0.90)
		var p_pts := PackedVector2Array()
		for vi in range(12):
			var a := (float(vi) / 12.0) * TAU
			p_pts.append(_snap(Vector2(cos(a) * 34.0, sin(a) * 14.0)))
		portal_poly.polygon = p_pts
		g_grp.add_child(portal_poly)
		var rim := Line2D.new()
		rim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rim.antialiased = false
		rim.width = 2.0
		rim.default_color = Color("#E63946")
		rim.closed = true
		rim.points = p_pts
		g_grp.add_child(rim)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, duration), 0.0, 1.0)
			if is_instance_valid(clock_sp):
				clock_sp.rotation = t * 1.35
				var cs := lerpf(0.65, 1.05, u)
				clock_sp.scale = Vector2(cs, cs)
			if is_instance_valid(clock_hand):
				clock_hand.rotation = -t * 5.4
			if is_instance_valid(portal_poly):
				var ps := lerpf(0.35, 1.10, u)
				portal_poly.get_parent().scale = Vector2(ps, ps)
			for cr in rift_cracks:
				if is_instance_valid(cr):
					cr.width = lerpf(1.5, 3.0, u)
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _spawn_stage2_cataclysm(
	layer: CanvasLayer,
	target_pos: Vector2,
	living: Dictionary,
	run_state: Dictionary,
	duration: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "CataclysmStage2VFX"
	root.position = _snap(target_pos)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage2_nodes", root)

	# 1. Palkia layer: Twin crossing _spawn_rift_slash() magenta-violet spatial tears
	if living.has("palkia"):
		(run_state["stage2_layers"] as Array).append("palkia")
		var r1 := _spawn_rift_slash(layer, target_pos, -24.0, Color("#240938"), Color("#F05CE8"), duration)
		var r2 := _spawn_rift_slash(layer, target_pos + Vector2(2.0, -4.0), 28.0, Color("#1A082A"), Color("#FF92FA"), duration)
		if is_instance_valid(r1):
			r1.name = "Layer_palkia_RiftA"
			_track_run_node(run_state, "stage2_nodes", r1)
		if is_instance_valid(r2):
			r2.name = "Layer_palkia_RiftB"
			_track_run_node(run_state, "stage2_nodes", r2)

	# 2. Horizontal pixel-slice distortion shader pulse (strict filter_nearest, zero blur!)
	var slice_mat: ShaderMaterial = null
	var slice_host: Node2D = null
	if living.has("dialga") or living.has("palkia"):
		slice_host = Node2D.new()
		slice_host.name = "PixelSliceDistortionPulse"
		slice_host.z_index = 14
		slice_host.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		vfx_root.add_child(slice_host)
		_track_run_node(run_state, "stage2_nodes", slice_host)

		var bbc := BackBufferCopy.new()
		bbc.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		slice_host.add_child(bbc)

		var rect := ColorRect.new()
		rect.name = "PixelSliceRect"
		rect.position = Vector2.ZERO
		rect.size = Vector2(384.0, 240.0)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		slice_mat = ShaderMaterial.new()
		slice_mat.shader = _get_pixel_slice_shader()
		slice_mat.set_shader_parameter("band_center_y", clampf(target_pos.y / 240.0, 0.15, 0.85))
		slice_mat.set_shader_parameter("band_half_h", 0.24)
		slice_mat.set_shader_parameter("slice_strength", 1.0)
		rect.material = slice_mat
		slice_host.add_child(rect)

	# 3. Dialga layer: Expanding temporal clockwork shatter ring
	var dialga_ring: Sprite2D = null
	if living.has("dialga"):
		(run_state["stage2_layers"] as Array).append("dialga")
		var d_grp := Node2D.new()
		d_grp.name = "Layer_dialga"
		d_grp.z_index = 2
		d_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(d_grp)
		dialga_ring = Sprite2D.new()
		dialga_ring.texture = _make_pixel_clockwork_rune_tex(64)
		dialga_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		dialga_ring.scale = Vector2(0.75, 0.75)
		d_grp.add_child(dialga_ring)

	# 4. Giratina layer: Erupting crimson-black obsidian shadow spikes from floor portal
	var spikes: Array[Node2D] = []
	var spike_bases: Array[Vector2] = []
	if living.has("giratina"):
		(run_state["stage2_layers"] as Array).append("giratina")
		var g_grp := Node2D.new()
		g_grp.name = "Layer_giratina"
		g_grp.z_index = 3
		g_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(g_grp)
		var x_offs: Array[float] = [-34.0, -22.0, -11.0, 0.0, 12.0, 24.0, 35.0]
		var heights: Array[float] = [30.0, 44.0, 54.0, 62.0, 52.0, 42.0, 28.0]
		for si in range(x_offs.size()):
			var spk := Node2D.new()
			var bx := x_offs[si]
			var bh := heights[si]
			spk.position = _snap(Vector2(bx, 12.0))
			spk.rotation_degrees = bx * 0.35
			spk.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			g_grp.add_child(spk)

			# Crimson outer glow silhouette + obsidian core spear
			var rim := Polygon2D.new()
			rim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			rim.color = Color("#E63946")
			rim.polygon = PackedVector2Array([Vector2(-6, 4), Vector2(-3, -bh * 0.55), Vector2(0, -bh - 3), Vector2(3, -bh * 0.55), Vector2(6, 4)])
			spk.add_child(rim)

			var core := Polygon2D.new()
			core.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			core.color = Color("#120D1A")
			core.polygon = PackedVector2Array([Vector2(-4, 4), Vector2(-2, -bh * 0.52), Vector2(0, -bh + 2), Vector2(2, -bh * 0.52), Vector2(4, 4)])
			spk.add_child(core)

			spikes.append(spk)
			spike_bases.append(Vector2(bx, 12.0))

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, duration), 0.0, 1.0)
			var pop_u := clampf(u * 4.5, 0.0, 1.0)
			if slice_mat != null:
				slice_mat.set_shader_parameter("slice_time", t)
				var s_str := sin(clampf(u / 0.72, 0.0, 1.0) * PI)
				slice_mat.set_shader_parameter("slice_strength", s_str)
			if is_instance_valid(dialga_ring):
				var ds := lerpf(0.45, 1.65, 1.0 - pow(1.0 - u, 2.0))
				dialga_ring.scale = Vector2(ds, ds)
				dialga_ring.rotation = -t * 3.8
				dialga_ring.modulate.a = clampf(1.25 - u * 1.25, 0.0, 1.0)
			for si in range(spikes.size()):
				var spk := spikes[si]
				if is_instance_valid(spk):
					spk.scale = Vector2(1.0, lerpf(0.08, 1.08, pop_u))
					spk.modulate.a = clampf(1.35 - u * 1.15, 0.0, 1.0)
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
			if is_instance_valid(slice_host):
				slice_host.queue_free()
		)


static func _spawn_stage3_cataclysm(
	layer: CanvasLayer,
	target_pos: Vector2,
	living: Dictionary,
	run_state: Dictionary,
	fade_sec: float = TRI_CONVERGENCE_STAGE3_FADE_SEC
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "CataclysmStage3Aftermath"
	root.position = _snap(target_pos)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage3_nodes", root)

	var time_motes: Array[Sprite2D] = []
	var rift_sparks: Array[Line2D] = []
	var shadow_wisps: Array[Sprite2D] = []

	if living.has("dialga"):
		(run_state["stage3_layers"] as Array).append("dialga")
		var d_grp := Node2D.new()
		d_grp.name = "Layer_dialga"
		d_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(d_grp)
		var m_tex := _make_pixel_ice_shard_4pt_tex(Color("#FFFFFF"), Color("#DCEAFF"), Color("#78C8FF"), 9)
		for i in range(8):
			var sp := Sprite2D.new()
			sp.texture = m_tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.position = _snap(Vector2(-32.0 + float(i) * 9.0, -24.0 + float((i * 11) % 28)))
			d_grp.add_child(sp)
			time_motes.append(sp)

	if living.has("palkia"):
		(run_state["stage3_layers"] as Array).append("palkia")
		var p_grp := Node2D.new()
		p_grp.name = "Layer_palkia"
		p_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(p_grp)
		for i in range(6):
			var ln := Line2D.new()
			ln.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ln.antialiased = false
			ln.width = 2.0
			ln.default_color = Color("#F05CE8")
			var ox := -26.0 + float(i) * 10.0
			var oy := -14.0 if i % 2 == 0 else 4.0
			ln.points = PackedVector2Array([_snap(Vector2(ox - 5, oy - 3)), _snap(Vector2(ox + 5, oy + 3))])
			p_grp.add_child(ln)
			rift_sparks.append(ln)

	if living.has("giratina"):
		(run_state["stage3_layers"] as Array).append("giratina")
		var g_grp := Node2D.new()
		g_grp.name = "Layer_giratina"
		g_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(g_grp)
		var w_tex := _make_pixel_orb_tex(Color("#E63946"), Color("#2E1832"), Color("#0B0812"), 8)
		for i in range(7):
			var sp := Sprite2D.new()
			sp.texture = w_tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.position = _snap(Vector2(-24.0 + float(i) * 8.0, 10.0))
			g_grp.add_child(sp)
			shadow_wisps.append(sp)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, fade_sec), 0.0, 1.0)
			root.modulate.a = clampf(1.0 - u, 0.0, 1.0)
			for i in range(time_motes.size()):
				if is_instance_valid(time_motes[i]):
					time_motes[i].scale = Vector2.ONE * (0.85 + 0.25 * sin(t * 8.0 + float(i)))
			for i in range(rift_sparks.size()):
				if is_instance_valid(rift_sparks[i]):
					rift_sparks[i].visible = (int(floor(t * 18.0) + i) % 2 == 0)
			for i in range(shadow_wisps.size()):
				if is_instance_valid(shadow_wisps[i]):
					shadow_wisps[i].position.y = floorf(10.0 - u * (24.0 + float(i % 3) * 8.0))
		, 0.0, fade_sec, fade_sec)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _spawn_stage1_tri_flare(
	layer: CanvasLayer,
	caster_pos: Vector2,
	target_pos: Vector2,
	living: Dictionary,
	run_state: Dictionary,
	duration: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "TriFlareStage1VFX"
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage1_nodes", root)

	var core_pos := _snap(caster_pos + (target_pos - caster_pos).normalized() * 18.0)
	var lane_dir := (target_pos - core_pos)
	var lane_len := maxf(32.0, lane_dir.length())
	var lane_ang := lane_dir.angle()

	# Illuminated floor lane telegraphing the braided beam corridor
	var lane := Node2D.new()
	lane.name = "IlluminatedFloorLane"
	lane.position = core_pos + Vector2(0.0, 10.0)
	lane.rotation = lane_ang
	lane.z_index = -3
	lane.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(lane)

	var lane_fill := Polygon2D.new()
	lane_fill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lane_fill.color = Color("#FFE27A", 0.22)
	lane_fill.polygon = PackedVector2Array([Vector2(0, -10), Vector2(lane_len, -14), Vector2(lane_len, 14), Vector2(0, 10)])
	lane.add_child(lane_fill)

	var lane_edge := Line2D.new()
	lane_edge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lane_edge.antialiased = false
	lane_edge.width = 1.0
	lane_edge.default_color = Color("#7CF4FF", 0.72)
	lane_edge.closed = true
	lane_edge.points = lane_fill.polygon
	lane.add_child(lane_edge)

	# Compressing white-gold core
	var core := Sprite2D.new()
	core.name = "WhiteGoldCore"
	core.texture = _make_pixel_orb_tex(Color("#FFFDF6"), Color("#FFE47A"), Color("#FF9C38"), 20)
	core.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	core.position = core_pos
	core.scale = Vector2(0.28, 0.28)
	root.add_child(core)

	var orbit_specs := [
		["reshiram", Color("#2E8BFF"), Color("#FFF2C2"), 0.0],
		["zekrom",   Color("#3866FF"), Color("#A6EEFF"), TAU / 3.0],
		["kyurem",   Color("#7CF4FF"), Color("#ECFDFF"), 2.0 * TAU / 3.0],
	]
	var orbiters: Array[Dictionary] = []
	for os in orbit_specs:
		var hid := str(os[0])
		if not living.has(hid):
			continue
		(run_state["stage1_layers"] as Array).append(hid)
		var grp := Node2D.new()
		grp.name = "Layer_%s" % hid
		grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(grp)
		var col: Color = os[1] as Color
		var hi: Color = os[2] as Color
		var base_a: float = float(os[3])
		var sp := Sprite2D.new()
		sp.texture = _make_pixel_ice_shard_4pt_tex(hi, col, col.darkened(0.35), 11) if hid == "kyurem" else _make_pixel_orb_tex(hi, col, col.darkened(0.35), 11)
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		grp.add_child(sp)
		orbiters.append({ "sprite": sp, "base_a": base_a })

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, duration), 0.0, 1.0)
			if is_instance_valid(core):
				var s := lerpf(0.28, 1.38, u) + sin(t * 30.0) * 0.08
				core.scale = Vector2(s, s)
			if is_instance_valid(lane_fill):
				lane_fill.color.a = lerpf(0.14, 0.38, u) + 0.06 * sin(t * 22.0)
			var rad := lerpf(32.0, 5.0, u * u)
			for ob in orbiters:
				var sp := ob["sprite"] as Sprite2D
				if is_instance_valid(sp):
					var a := float(ob["base_a"]) + t * 7.2
					sp.position = _snap(core_pos + Vector2(cos(a) * rad, sin(a) * rad * 0.72))
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _spawn_stage2_tri_flare(
	layer: CanvasLayer,
	caster_pos: Vector2,
	target_pos: Vector2,
	living: Dictionary,
	run_state: Dictionary,
	duration: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var core_pos := _snap(caster_pos + (target_pos - caster_pos).normalized() * 18.0)

	# 1. Upgraded _spawn_pixel_beam() white-gold fusion core spine
	var base_beam := _spawn_pixel_beam(layer, core_pos, target_pos, Color("#FFFDF4"), Color("#FFD966"), 14.0, duration)
	if is_instance_valid(base_beam):
		base_beam.name = "TriFlarePixelBeamSpine"
		_track_run_node(run_state, "stage2_nodes", base_beam)

	var root := Node2D.new()
	root.name = "TriFlareStage2HelixAndNova"
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage2_nodes", root)

	var delta := target_pos - core_pos
	var dist := maxf(28.0, delta.length())
	var ang := delta.angle()

	var helix_grp := Node2D.new()
	helix_grp.position = core_pos
	helix_grp.rotation = ang
	helix_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(helix_grp)

	var strand_specs := [
		["reshiram", Color("#2E8BFF"), 4.0, 0.0, false],
		["zekrom",   Color("#4C7CFF"), 3.0, TAU / 3.0, true],
		["kyurem",   Color("#7CF4FF"), 4.0, 2.0 * TAU / 3.0, false],
	]
	var strands: Array[Dictionary] = []
	for ss in strand_specs:
		var hid := str(ss[0])
		if not living.has(hid):
			continue
		(run_state["stage2_layers"] as Array).append(hid)
		var grp := Node2D.new()
		grp.name = "Layer_%s" % hid
		grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		helix_grp.add_child(grp)

		var ln := Line2D.new()
		ln.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ln.antialiased = false
		ln.joint_mode = Line2D.LINE_JOINT_SHARP
		ln.width = float(ss[2])
		ln.default_color = ss[1] as Color
		grp.add_child(ln)
		strands.append({ "line": ln, "phase": float(ss[3]), "jagged": bool(ss[4]) })

	# 2. Hexagonal frost-and-plasma impact nova at target_pos
	var nova := Node2D.new()
	nova.name = "HexFrostPlasmaNova"
	nova.position = _snap(target_pos)
	nova.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(nova)

	var hex_outer := Line2D.new()
	hex_outer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hex_outer.antialiased = false
	hex_outer.width = 4.0
	hex_outer.default_color = Color("#7CF4FF") if living.has("kyurem") else Color("#2E8BFF")
	hex_outer.closed = true
	nova.add_child(hex_outer)

	var hex_mid := Line2D.new()
	hex_mid.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hex_mid.antialiased = false
	hex_mid.width = 3.0
	hex_mid.default_color = Color("#2E8BFF") if living.has("reshiram") else Color("#FFE47A")
	hex_mid.closed = true
	nova.add_child(hex_mid)

	var hex_core := Polygon2D.new()
	hex_core.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hex_core.color = Color("#FFFDF4", 0.94)
	nova.add_child(hex_core)

	var nova_shards: Array[Sprite2D] = []
	var shard_tex := _make_pixel_ice_shard_4pt_tex(Color("#FFFDF6"), Color("#7CF4FF"), Color("#2E7EFF"), 13)
	for ni in range(6):
		var sp := Sprite2D.new()
		sp.texture = shard_tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		nova.add_child(sp)
		nova_shards.append(sp)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, duration), 0.0, 1.0)
			var reach := clampf(u * 6.5, 0.45, 1.0) * dist
			var fade := clampf(1.35 - u * 1.25, 0.0, 1.0)
			for st in strands:
				var ln := st["line"] as Line2D
				if is_instance_valid(ln):
					var pts := PackedVector2Array()
					var ph: float = float(st["phase"])
					var is_jag: bool = bool(st["jagged"])
					var steps := 18
					for k in range(steps + 1):
						var frac := float(k) / float(steps)
						var x := frac * reach
						var wave := sin(frac * TAU * 2.5 - t * 22.0 + ph) * 11.0
						if is_jag:
							wave += (4.0 if (k % 2 == 0) else -4.0)
						pts.append(_snap(Vector2(x, wave)))
					ln.points = pts
					ln.modulate.a = fade
			# Animate concentric hexagonal frost-and-plasma nova
			var ease_u := 1.0 - pow(1.0 - u, 2.0)
			var r_out := lerpf(10.0, 48.0, ease_u)
			var r_mid := r_out * 0.72
			var r_in := r_out * 0.42
			var p_out := PackedVector2Array()
			var p_mid := PackedVector2Array()
			var p_in := PackedVector2Array()
			for hi in range(6):
				var ha := (float(hi) / 6.0) * TAU + t * 1.2
				p_out.append(_snap(Vector2(cos(ha) * r_out, sin(ha) * r_out * 0.78)))
				p_mid.append(_snap(Vector2(cos(ha + 0.52) * r_mid, sin(ha + 0.52) * r_mid * 0.78)))
				p_in.append(_snap(Vector2(cos(ha) * r_in, sin(ha) * r_in * 0.78)))
			if is_instance_valid(hex_outer):
				hex_outer.points = p_out
				hex_outer.modulate.a = fade
			if is_instance_valid(hex_mid):
				hex_mid.points = p_mid
				hex_mid.modulate.a = fade
			if is_instance_valid(hex_core):
				hex_core.polygon = p_in
				hex_core.modulate.a = clampf(1.1 - u * 1.35, 0.0, 1.0)
			for ni in range(nova_shards.size()):
				if is_instance_valid(nova_shards[ni]):
					var sa := (float(ni) / 6.0) * TAU + t * 1.2
					nova_shards[ni].position = _snap(Vector2(cos(sa) * (r_out + 6.0), sin(sa) * (r_out + 6.0) * 0.78))
					nova_shards[ni].modulate.a = fade
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _spawn_stage3_tri_flare(
	layer: CanvasLayer,
	target_pos: Vector2,
	living: Dictionary,
	run_state: Dictionary,
	fade_sec: float = TRI_CONVERGENCE_STAGE3_FADE_SEC
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "TriFlareStage3Aftermath"
	root.position = _snap(target_pos + Vector2(0.0, 10.0))
	root.z_index = -3
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage3_nodes", root)

	var steam_puffs: Array[Sprite2D] = []
	var embers: Array[Sprite2D] = []
	var blue_arcs: Array[Line2D] = []

	if living.has("kyurem"):
		(run_state["stage3_layers"] as Array).append("kyurem")
		var k_grp := Node2D.new()
		k_grp.name = "Layer_kyurem"
		k_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(k_grp)
		# Frost-rimed hexagonal scorch cracks + steaming pixel vapor
		var hex_p := PackedVector2Array()
		for hi in range(6):
			var a := (float(hi) / 6.0) * TAU
			hex_p.append(_snap(Vector2(cos(a) * 32.0, sin(a) * 14.0)))
		var scorch := Polygon2D.new()
		scorch.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		scorch.color = Color("#1A2230", 0.68)
		scorch.polygon = hex_p
		k_grp.add_child(scorch)
		var frost_rim := Line2D.new()
		frost_rim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		frost_rim.antialiased = false
		frost_rim.width = 2.0
		frost_rim.default_color = Color("#7CF4FF", 0.85)
		frost_rim.closed = true
		frost_rim.points = hex_p
		k_grp.add_child(frost_rim)
		var steam_tex := _make_pixel_orb_tex(Color("#F0FEFF"), Color("#9CEBFF"), Color("#4A88B4"), 7)
		for si in range(6):
			var sp := Sprite2D.new()
			sp.texture = steam_tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.position = _snap(Vector2(-20.0 + float(si) * 8.0, 0.0))
			k_grp.add_child(sp)
			steam_puffs.append(sp)

	if living.has("reshiram"):
		(run_state["stage3_layers"] as Array).append("reshiram")
		var r_grp := Node2D.new()
		r_grp.name = "Layer_reshiram"
		r_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(r_grp)
		var em_tex := _make_pixel_orb_tex(Color("#FFF6D6"), Color("#2E8BFF"), Color("#163C98"), 6)
		for ei in range(8):
			var sp := Sprite2D.new()
			sp.texture = em_tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.position = _snap(Vector2(-24.0 + float(ei) * 7.0, 2.0))
			r_grp.add_child(sp)
			embers.append(sp)

	if living.has("zekrom"):
		(run_state["stage3_layers"] as Array).append("zekrom")
		var z_grp := Node2D.new()
		z_grp.name = "Layer_zekrom"
		z_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(z_grp)
		for zi in range(5):
			var arc := Line2D.new()
			arc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			arc.antialiased = false
			arc.width = 1.5
			arc.default_color = Color("#6CE6FF")
			var ox := -22.0 + float(zi) * 11.0
			arc.points = PackedVector2Array([
				_snap(Vector2(ox, 2)),
				_snap(Vector2(ox + 4, -5)),
				_snap(Vector2(ox + 9, 1)),
			])
			z_grp.add_child(arc)
			blue_arcs.append(arc)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, fade_sec), 0.0, 1.0)
			root.modulate.a = clampf(1.0 - u, 0.0, 1.0)
			for si in range(steam_puffs.size()):
				if is_instance_valid(steam_puffs[si]):
					steam_puffs[si].position.y = floorf(-u * (18.0 + float(si % 3) * 6.0))
			for ei in range(embers.size()):
				if is_instance_valid(embers[ei]):
					embers[ei].position.y = floorf(2.0 - u * (24.0 + float(ei % 4) * 5.0))
			for zi in range(blue_arcs.size()):
				if is_instance_valid(blue_arcs[zi]):
					blue_arcs[zi].visible = (int(floor(t * 24.0) + zi) % 2 == 0)
		, 0.0, fade_sec, fade_sec)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _has_any_head(living: Dictionary, candidates: Array[String]) -> bool:
	for c in candidates:
		if living.has(c):
			return true
	return false


static func _record_matching_head(living: Dictionary, candidates: Array[String], bucket: Array) -> void:
	for c in candidates:
		if living.has(c):
			bucket.append(c)
			return


static func _make_pixel_paw_rune_tex(col: Color, sz: int = 18) -> ImageTexture:
	var key := "pawrune_%s_%d" % [col.to_html(false), sz]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := col.lerp(Color("#FFFCE8"), 0.65)
	var rim := col.darkened(0.45)
	# Crisp 3 toe pads + central beast paw pad
	var pads := [
		[Vector2(5, 5), 2.2],
		[Vector2(9, 4), 2.3],
		[Vector2(13, 5), 2.2],
		[Vector2(9, 11), 4.0],
	]
	for y in range(sz):
		for x in range(sz):
			var p := Vector2(float(x), float(y))
			for pd in pads:
				var c: Vector2 = pd[0] as Vector2
				var r: float = float(pd[1])
				var d := p.distance_to(c)
				if d <= r * 0.55:
					img.set_pixel(x, y, hi)
				elif d <= r:
					img.set_pixel(x, y, col)
				elif d <= r + 1.0 and img.get_pixel(x, y).a < 0.1:
					img.set_pixel(x, y, rim)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _make_pixel_braille_tex(pattern_kind: String, col: Color) -> ImageTexture:
	var key := "braille_%s_%s" % [pattern_kind, col.to_html(false)]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	# Crisp 26x18 7-dot Titan braille plate (Regirock H, Regice +, Registeel hex)
	var w := 26
	var h := 18
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := col.lerp(Color("#FFFDF4"), 0.60)
	var outline := Color("#121318")
	var dots: Array[Vector2i] = []
	match pattern_kind:
		"regirock":
			dots = [Vector2i(5, 4), Vector2i(5, 9), Vector2i(5, 14), Vector2i(13, 9), Vector2i(21, 4), Vector2i(21, 9), Vector2i(21, 14)]
		"regice":
			dots = [Vector2i(13, 3), Vector2i(13, 9), Vector2i(13, 15), Vector2i(8, 9), Vector2i(3, 9), Vector2i(18, 9), Vector2i(23, 9)]
		_: # registeel
			dots = [Vector2i(13, 9), Vector2i(8, 4), Vector2i(18, 4), Vector2i(5, 9), Vector2i(21, 9), Vector2i(8, 14), Vector2i(18, 14)]
	for dp in dots:
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var px := dp.x + dx
				var py := dp.y + dy
				if px < 0 or px >= w or py < 0 or py >= h:
					continue
				var md := absi(dx) + absi(dy)
				if md <= 1:
					img.set_pixel(px, py, hi if (dx == 0 and dy == 0) else col)
				elif md == 2:
					img.set_pixel(px, py, outline)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _make_pixel_leaf_tex(col: Color, hi: Color, sz: int = 11) -> ImageTexture:
	var key := "leaf_%s_%s_%d" % [col.to_html(false), hi.to_html(false), sz]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := col.darkened(0.55)
	for y in range(1, sz - 1):
		for x in range(1, sz - 1):
			var u := float(x) / float(sz - 1)
			var v := float(y) / float(sz - 1)
			var d := absf(u - v) + absf((u + v) - 1.0) * 0.65
			if d <= 0.36:
				img.set_pixel(x, y, hi if absf(u - v) < 0.09 else col)
			elif d <= 0.48:
				img.set_pixel(x, y, outline)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _make_pixel_meteor_tex(sz: int = 38) -> ImageTexture:
	var key := "extinction_meteor_%d" % sz
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := float(sz - 1) * 0.5
	var outline := Color("#16080B")
	var obsidian := Color("#2B1C22")
	var crimson := Color("#E63946")
	var amber := Color("#F4A236")
	var gold := Color("#FFF3B8")
	for y in range(sz):
		for x in range(sz):
			var v := Vector2(float(x) - c, float(y) - c)
			var ang := atan2(v.y, v.x)
			var jag := sin(ang * 7.0) * 2.2 + cos(ang * 11.0) * 1.4
			var r := v.length() + jag
			if r <= 15.5:
				var vein := absf(sin((float(x) + float(y) * 0.7) * 0.55))
				if r > 14.0:
					img.set_pixel(x, y, outline)
				elif r > 11.5:
					img.set_pixel(x, y, crimson if vein > 0.35 else amber)
				elif vein < 0.22:
					img.set_pixel(x, y, gold if r < 8.0 else amber)
				elif vein < 0.42:
					img.set_pixel(x, y, crimson)
				else:
					img.set_pixel(x, y, obsidian)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _make_pixel_bronze_rune_tex(sz: int = 86) -> ImageTexture:
	var key := "bronze_floor_rune_%d" % sz
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := float(sz - 1) * 0.5
	var bronze := Color("#8C6239")
	var amber := Color("#F4A236")
	var gold := Color("#FFF0A6")
	for y in range(sz):
		for x in range(sz):
			var v := Vector2(float(x) - c, float(y) - c)
			var r := v.length()
			var ang := atan2(v.y, v.x)
			if absf(r - 39.0) <= 1.2:
				img.set_pixel(x, y, amber)
			elif absf(r - 36.0) <= 1.0:
				img.set_pixel(x, y, bronze)
			elif absf(r - 24.0) <= 1.1:
				img.set_pixel(x, y, gold if sin(ang * 8.0) > 0.0 else amber)
			elif absf(r - 12.0) <= 1.0:
				img.set_pixel(x, y, amber)
			elif r >= 25.0 and r <= 35.0 and absf(sin(ang * 4.0)) < 0.08:
				img.set_pixel(x, y, gold)
			elif r >= 13.0 and r <= 23.0 and absf(sin(ang * 4.0 + PI * 0.25)) < 0.10:
				img.set_pixel(x, y, bronze)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


# --- 4. KYODONQUAZA: cataclysmic_convergence (0.09s hit-stop) ---

static func _spawn_stage1_cataclysmic_conv(
	layer: CanvasLayer, caster_pos: Vector2, target_pos: Vector2, living: Dictionary, run_state: Dictionary, duration: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "CataclysmicConvStage1VFX"
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage1_nodes", root)

	var floor_pos := _snap(target_pos + Vector2(0.0, 10.0))
	var wave_rings: Array[Line2D] = []
	var wind_bands: Array[Line2D] = []
	var fissures: Array[Line2D] = []

	if living.has("groudon"):
		(run_state["stage1_layers"] as Array).append("groudon")
		var g_grp := Node2D.new()
		g_grp.name = "Layer_groudon"
		g_grp.position = floor_pos
		g_grp.z_index = -2
		g_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(g_grp)
		for fi in range(5):
			var ln := Line2D.new()
			ln.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ln.antialiased = false
			ln.width = 2.0
			ln.default_color = Color("#D94E1F")
			var a := (float(fi) / 5.0) * TAU + 0.3
			ln.points = PackedVector2Array([
				_snap(Vector2(cos(a) * 44.0, sin(a) * 18.0)),
				_snap(Vector2(cos(a + 0.2) * 24.0, sin(a + 0.2) * 10.0)),
				Vector2.ZERO,
			])
			g_grp.add_child(ln)
			fissures.append(ln)

	if living.has("kyogre"):
		(run_state["stage1_layers"] as Array).append("kyogre")
		var k_grp := Node2D.new()
		k_grp.name = "Layer_kyogre"
		k_grp.position = floor_pos
		k_grp.z_index = -2
		k_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(k_grp)
		for wi in range(2):
			var r_ln := Line2D.new()
			r_ln.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			r_ln.antialiased = false
			r_ln.width = 2.0
			r_ln.default_color = Color("#2EC4E6") if wi == 0 else Color("#9CF4FF")
			r_ln.closed = true
			k_grp.add_child(r_ln)
			wave_rings.append(r_ln)

	if living.has("rayquaza"):
		(run_state["stage1_layers"] as Array).append("rayquaza")
		var r_grp := Node2D.new()
		r_grp.name = "Layer_rayquaza"
		r_grp.position = _snap(target_pos + Vector2(0.0, -48.0))
		r_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(r_grp)
		for bi in range(3):
			var wb := Line2D.new()
			wb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			wb.antialiased = false
			wb.width = 2.0
			wb.default_color = Color("#3BD16F") if bi % 2 == 0 else Color("#D4FFE4")
			wb.closed = true
			r_grp.add_child(wb)
			wind_bands.append(wb)

	var _unused_c := caster_pos
	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, duration), 0.0, 1.0)
			for fl in fissures:
				if is_instance_valid(fl):
					fl.width = lerpf(1.5, 3.5, u)
			for wi in range(wave_rings.size()):
				var wr := wave_rings[wi]
				if is_instance_valid(wr):
					var rad := lerpf(46.0 - float(wi) * 14.0, 14.0, u)
					var pts := PackedVector2Array()
					for vi in range(14):
						var a := (float(vi) / 14.0) * TAU + t * 1.8
						pts.append(_snap(Vector2(cos(a) * rad, sin(a) * rad * 0.44)))
					wr.points = pts
			for bi in range(wind_bands.size()):
				var wb := wind_bands[bi]
				if is_instance_valid(wb):
					var rad := lerpf(38.0 - float(bi) * 8.0, 10.0, u)
					var by := float(bi) * 12.0 + u * 22.0
					var pts := PackedVector2Array()
					for vi in range(12):
						var a := (float(vi) / 12.0) * TAU - t * 6.0
						pts.append(_snap(Vector2(cos(a) * rad, by + sin(a) * rad * 0.36)))
					wb.points = pts
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _spawn_stage2_cataclysmic_conv(
	layer: CanvasLayer, target_pos: Vector2, living: Dictionary, run_state: Dictionary, host_arena: Node, duration: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "CataclysmicConvStage2VFX"
	root.position = _snap(target_pos)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage2_nodes", root)

	# 1. Rayquaza: _spawn_sky_pillar() emerald wind-cone + spiraling delta gale ribbons
	var wind_ribbons: Array[Line2D] = []
	if living.has("rayquaza"):
		(run_state["stage2_layers"] as Array).append("rayquaza")
		var pillar := _spawn_sky_pillar(layer, target_pos, [Color("#EDFFF2"), Color("#3BD16F"), Color("#127A3E")], 0.09, host_arena, duration)
		if is_instance_valid(pillar):
			pillar.name = "Layer_rayquaza_WindCone"
			_track_run_node(run_state, "stage2_nodes", pillar)
		var r_grp := Node2D.new()
		r_grp.name = "Layer_rayquaza"
		r_grp.z_index = 4
		r_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(r_grp)
		for ri in range(4):
			var rb := Line2D.new()
			rb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			rb.antialiased = false
			rb.width = 2.5
			rb.default_color = Color("#3BD16F") if ri % 2 == 0 else Color("#CCFFE0")
			r_grp.add_child(rb)
			wind_ribbons.append(rb)

	# 2. Groudon: Erupting jagged magma fissures & lava pillars (#D94E1F)
	var magma_plumes: Array[Polygon2D] = []
	var magma_cracks: Array[Line2D] = []
	if living.has("groudon"):
		(run_state["stage2_layers"] as Array).append("groudon")
		var g_grp := Node2D.new()
		g_grp.name = "Layer_groudon"
		g_grp.z_index = 3
		g_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(g_grp)
		for fi in range(6):
			var a := (float(fi) / 6.0) * TAU + 0.25
			var cr := Line2D.new()
			cr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			cr.antialiased = false
			cr.width = 3.5
			cr.default_color = Color("#D94E1F")
			cr.points = PackedVector2Array([
				Vector2(0, 10),
				_snap(Vector2(cos(a) * 26.0, 10.0 + sin(a) * 12.0)),
				_snap(Vector2(cos(a + 0.14) * 56.0, 10.0 + sin(a + 0.14) * 22.0)),
			])
			g_grp.add_child(cr)
			magma_cracks.append(cr)

			var pl := Polygon2D.new()
			pl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			pl.color = Color("#D94E1F") if fi % 2 == 0 else Color("#FFAD3B")
			pl.position = _snap(Vector2(cos(a) * 34.0, 10.0 + sin(a) * 14.0))
			pl.polygon = PackedVector2Array([Vector2(-5, 3), Vector2(-2, -22), Vector2(0, -34), Vector2(2, -22), Vector2(5, 3)])
			g_grp.add_child(pl)
			magma_plumes.append(pl)

	# 3. Kyogre: Expanding concentric abyssal wave rings (#2EC4E6) + cresting hydro arcs
	var abyss_rings: Array[Line2D] = []
	if living.has("kyogre"):
		(run_state["stage2_layers"] as Array).append("kyogre")
		var k_grp := Node2D.new()
		k_grp.name = "Layer_kyogre"
		k_grp.z_index = 5
		k_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(k_grp)
		for wi in range(3):
			var ring := Line2D.new()
			ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ring.antialiased = false
			ring.width = 4.0 if wi == 0 else 2.5
			ring.default_color = Color("#2EC4E6") if wi < 2 else Color("#E4FDFF")
			ring.closed = true
			k_grp.add_child(ring)
			abyss_rings.append(ring)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, duration), 0.0, 1.0)
			var ease_u := 1.0 - pow(1.0 - u, 2.0)
			var fade := clampf(1.35 - u * 1.2, 0.0, 1.0)
			for ri in range(wind_ribbons.size()):
				var rb := wind_ribbons[ri]
				if is_instance_valid(rb):
					var pts := PackedVector2Array()
					for k in range(10):
						var frac := float(k) / 9.0
						var y := lerpf(-76.0, 10.0, frac)
						var rx := lerpf(34.0, 16.0, frac)
						var ang := frac * TAU * 1.5 + t * 12.0 + float(ri) * (TAU / 4.0)
						pts.append(_snap(Vector2(cos(ang) * rx, y)))
					rb.points = pts
					rb.modulate.a = fade
			for pi in range(magma_plumes.size()):
				if is_instance_valid(magma_plumes[pi]):
					magma_plumes[pi].scale = Vector2(1.0, lerpf(0.15, 1.15, clampf(u * 4.0, 0.0, 1.0)))
					magma_plumes[pi].modulate.a = fade
			for mc in magma_cracks:
				if is_instance_valid(mc):
					mc.modulate.a = fade
			for wi in range(abyss_rings.size()):
				var ar := abyss_rings[wi]
				if is_instance_valid(ar):
					var r := lerpf(12.0, 68.0 - float(wi) * 14.0, ease_u)
					var pts := PackedVector2Array()
					for vi in range(16):
						var va := (float(vi) / 16.0) * TAU + t * 2.4
						var crest := 3.0 if vi % 2 == 0 else -2.0
						pts.append(_snap(Vector2(cos(va) * (r + crest), 8.0 + sin(va) * (r + crest) * 0.44)))
					ar.points = pts
					ar.modulate.a = fade
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _spawn_stage3_cataclysmic_conv(
	layer: CanvasLayer, target_pos: Vector2, living: Dictionary, run_state: Dictionary, fade_sec: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "CataclysmicConvStage3Decals"
	root.position = _snap(target_pos + Vector2(0.0, 10.0))
	root.z_index = -3
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage3_nodes", root)

	var motes: Array[Sprite2D] = []
	if living.has("groudon"):
		(run_state["stage3_layers"] as Array).append("groudon")
		var g_grp := Node2D.new()
		g_grp.name = "Layer_groudon"
		g_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(g_grp)
		var fl := Line2D.new()
		fl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		fl.antialiased = false
		fl.width = 2.5
		fl.default_color = Color("#D94E1F")
		fl.points = PackedVector2Array([Vector2(-32, 2), Vector2(-10, -4), Vector2(12, 3), Vector2(34, -2)])
		g_grp.add_child(fl)
	if living.has("kyogre"):
		(run_state["stage3_layers"] as Array).append("kyogre")
		var k_grp := Node2D.new()
		k_grp.name = "Layer_kyogre"
		k_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(k_grp)
		var foam := Polygon2D.new()
		foam.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		foam.color = Color("#2EC4E6", 0.45)
		foam.polygon = PackedVector2Array([Vector2(-30, 0), Vector2(-14, -9), Vector2(14, -9), Vector2(30, 0), Vector2(16, 9), Vector2(-16, 9)])
		k_grp.add_child(foam)
	if living.has("rayquaza"):
		(run_state["stage3_layers"] as Array).append("rayquaza")
		var r_grp := Node2D.new()
		r_grp.name = "Layer_rayquaza"
		r_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(r_grp)
		var g_tex := _make_pixel_star_tex(Color("#EDFFF2"), Color("#3BD16F"), 9)
		for i in range(6):
			var sp := Sprite2D.new()
			sp.texture = g_tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.position = _snap(Vector2(-24.0 + float(i) * 10.0, -4.0))
			r_grp.add_child(sp)
			motes.append(sp)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, fade_sec), 0.0, 1.0)
			root.modulate.a = 1.0 - u
			for mi in range(motes.size()):
				if is_instance_valid(motes[mi]):
					motes[mi].position.y = floorf(-4.0 - u * 22.0)
		, 0.0, fade_sec, fade_sec)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


# --- 5. ENRAICUNE: tri_beast_stampede (0.08s hit-stop) ---

static func _spawn_stage1_tri_beast(
	layer: CanvasLayer, target_pos: Vector2, living: Dictionary, run_state: Dictionary, duration: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "TriBeastStage1Runes"
	root.position = _snap(target_pos + Vector2(0.0, 8.0))
	root.z_index = -2
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage1_nodes", root)

	var specs := [
		["raikou",  Color("#FFE14D"), Vector2(-56.0, -18.0)],
		["entei",   Color("#FF5A1F"), Vector2(0.0, -34.0)],
		["suicune", Color("#63E2FF"), Vector2(56.0, -18.0)],
	]
	var runes: Array[Sprite2D] = []
	for sp_d in specs:
		var hid := str(sp_d[0])
		if not living.has(hid):
			continue
		(run_state["stage1_layers"] as Array).append(hid)
		var col: Color = sp_d[1] as Color
		var off: Vector2 = sp_d[2] as Vector2
		var grp := Node2D.new()
		grp.name = "Layer_%s" % hid
		grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(grp)
		var paw := Sprite2D.new()
		paw.texture = _make_pixel_paw_rune_tex(col, 18)
		paw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		paw.position = _snap(off)
		grp.add_child(paw)
		runes.append(paw)
		var lane := Line2D.new()
		lane.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		lane.antialiased = false
		lane.width = 2.0
		lane.default_color = Color(col.r, col.g, col.b, 0.65)
		lane.points = PackedVector2Array([_snap(off), Vector2.ZERO])
		grp.add_child(lane)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var pulse := 1.0 + 0.18 * sin(t * 18.0)
			for r in runes:
				if is_instance_valid(r):
					r.scale = Vector2(pulse, pulse)
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _spawn_stage2_tri_beast(
	layer: CanvasLayer, target_pos: Vector2, living: Dictionary, run_state: Dictionary, duration: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "TriBeastStage2Stampede"
	root.position = _snap(target_pos)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage2_nodes", root)

	var specs := [
		["raikou",  Color("#FFE14D"), Vector2(-62.0, -18.0)],
		["entei",   Color("#FF5A1F"), Vector2(0.0, -40.0)],
		["suicune", Color("#63E2FF"), Vector2(62.0, -18.0)],
	]
	var waves: Array[Dictionary] = []
	var v_pal: Array[Color] = []
	for sp_d in specs:
		var hid := str(sp_d[0])
		if not living.has(hid):
			continue
		(run_state["stage2_layers"] as Array).append(hid)
		var col: Color = sp_d[1] as Color
		var orig: Vector2 = sp_d[2] as Vector2
		v_pal.append(col)
		var grp := Node2D.new()
		grp.name = "Layer_%s" % hid
		grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(grp)
		var chev := Polygon2D.new()
		chev.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		chev.color = col
		chev.polygon = PackedVector2Array([Vector2(-10, -11), Vector2(12, 0), Vector2(-10, 11), Vector2(-3, 0)])
		chev.rotation = (-orig).angle()
		chev.position = _snap(orig)
		grp.add_child(chev)
		waves.append({ "node": chev, "orig": orig })

	if not v_pal.is_empty():
		while v_pal.size() < 3:
			v_pal.append(Color("#FFFCE8"))
		var vort := _spawn_elemental_vortex(layer, target_pos, [v_pal[0], v_pal[1], v_pal[2]], true, duration)
		if is_instance_valid(vort):
			vort.name = "TriBeastCentralVortex"
			_track_run_node(run_state, "stage2_nodes", vort)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, duration), 0.0, 1.0)
			var rush := clampf(u * 3.2, 0.0, 1.0)
			for wd in waves:
				var n := wd["node"] as Polygon2D
				if is_instance_valid(n):
					n.position = _snap((wd["orig"] as Vector2).lerp(Vector2.ZERO, rush))
					n.scale = Vector2.ONE * lerpf(1.2, 0.4, rush)
					n.modulate.a = clampf(1.25 - u * 1.4, 0.0, 1.0)
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _spawn_stage3_tri_beast(
	layer: CanvasLayer, target_pos: Vector2, living: Dictionary, run_state: Dictionary, fade_sec: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "TriBeastStage3Decals"
	root.position = _snap(target_pos + Vector2(0.0, 10.0))
	root.z_index = -3
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage3_nodes", root)

	for sp_d in [["raikou", Color("#FFE14D"), Vector2(-24, 0)], ["entei", Color("#FF5A1F"), Vector2(0, -4)], ["suicune", Color("#63E2FF"), Vector2(24, 0)]]:
		var hid := str(sp_d[0])
		if not living.has(hid):
			continue
		(run_state["stage3_layers"] as Array).append(hid)
		var sp := Sprite2D.new()
		sp.name = "Layer_%s" % hid
		sp.texture = _make_pixel_paw_rune_tex(sp_d[1] as Color, 16)
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = _snap(sp_d[2] as Vector2)
		root.add_child(sp)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_property(root, "modulate:a", 0.0, fade_sec)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


# --- 6. REGIREGI: titan_braille_overdrive (0.08s hit-stop) ---

static func _spawn_stage1_titan_braille(
	layer: CanvasLayer, target_pos: Vector2, living: Dictionary, run_state: Dictionary, duration: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "TitanBrailleStage1Overlays"
	root.position = _snap(target_pos)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage1_nodes", root)

	var specs := [
		["regirock",  Color("#B88655"), Vector2(-34.0, -28.0), 0.00],
		["regice",    Color("#63E2FF"), Vector2(0.0, -42.0),   0.32],
		["registeel", Color("#C4CCD4"), Vector2(34.0, -28.0),  0.64],
	]
	var plates: Array[Dictionary] = []
	for sp_d in specs:
		var hid := str(sp_d[0])
		if not living.has(hid):
			continue
		(run_state["stage1_layers"] as Array).append(hid)
		var sp := Sprite2D.new()
		sp.name = "Layer_%s" % hid
		sp.texture = _make_pixel_braille_tex(hid, sp_d[1] as Color)
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = _snap(sp_d[2] as Vector2)
		sp.modulate.a = 0.0
		root.add_child(sp)
		plates.append({ "node": sp, "start_s": float(sp_d[3]) })

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			for pd in plates:
				var sp := pd["node"] as Sprite2D
				var st_s: float = float(pd["start_s"])
				if is_instance_valid(sp):
					if t >= st_s:
						sp.modulate.a = 0.72 + 0.28 * absf(sin((t - st_s) * 18.0))
						var sc := 1.0 + 0.12 * sin((t - st_s) * 12.0)
						sp.scale = Vector2(sc, sc)
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _spawn_stage2_titan_braille(
	layer: CanvasLayer, target_pos: Vector2, living: Dictionary, run_state: Dictionary, duration: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "TitanBrailleStage2Slam"
	root.position = _snap(target_pos)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage2_nodes", root)

	var steel_ring: Line2D = null
	var boulders: Array[Sprite2D] = []
	var monoliths: Array[Polygon2D] = []

	if living.has("regirock"):
		(run_state["stage2_layers"] as Array).append("regirock")
		var r_grp := Node2D.new()
		r_grp.name = "Layer_regirock"
		r_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(r_grp)
		var b_tex := _make_pixel_basalt_shard_tex(Color("#B88655"), Color("#E6C294"), 9)
		for bi in range(8):
			var sp := Sprite2D.new()
			sp.texture = b_tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			r_grp.add_child(sp)
			boulders.append(sp)

	if living.has("registeel"):
		(run_state["stage2_layers"] as Array).append("registeel")
		var s_grp := Node2D.new()
		s_grp.name = "Layer_registeel"
		s_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(s_grp)
		steel_ring = Line2D.new()
		steel_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		steel_ring.antialiased = false
		steel_ring.width = 4.0
		steel_ring.default_color = Color("#C4CCD4")
		steel_ring.closed = true
		s_grp.add_child(steel_ring)

	if living.has("regice"):
		(run_state["stage2_layers"] as Array).append("regice")
		var i_grp := Node2D.new()
		i_grp.name = "Layer_regice"
		i_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(i_grp)
		for mi in range(6):
			var a := (float(mi) / 6.0) * TAU
			var mono := Polygon2D.new()
			mono.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			mono.color = Color("#63E2FF") if mi % 2 == 0 else Color("#B8F6FF")
			mono.position = _snap(Vector2(cos(a) * 34.0, 10.0 + sin(a) * 14.0))
			mono.polygon = PackedVector2Array([Vector2(-5, 3), Vector2(-3, -24), Vector2(0, -32), Vector2(3, -24), Vector2(5, 3)])
			i_grp.add_child(mono)
			monoliths.append(mono)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, duration), 0.0, 1.0)
			var ease_u := 1.0 - pow(1.0 - u, 2.0)
			var fade := clampf(1.3 - u * 1.2, 0.0, 1.0)
			if is_instance_valid(steel_ring):
				var rad := lerpf(10.0, 58.0, ease_u)
				var pts := PackedVector2Array()
				for vi in range(6):
					var a := (float(vi) / 6.0) * TAU
					pts.append(_snap(Vector2(cos(a) * rad, 8.0 + sin(a) * rad * 0.44)))
				steel_ring.points = pts
				steel_ring.modulate.a = fade
			for bi in range(boulders.size()):
				if is_instance_valid(boulders[bi]):
					var a := (float(bi) / 8.0) * TAU
					boulders[bi].position = _snap(Vector2(cos(a) * (46.0 * u), 8.0 + sin(a) * (20.0 * u) - sin(u * PI) * 26.0))
					boulders[bi].modulate.a = fade
			for mono in monoliths:
				if is_instance_valid(mono):
					mono.scale = Vector2(1.0, lerpf(0.1, 1.05, clampf(u * 4.5, 0.0, 1.0)))
					mono.modulate.a = fade
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _spawn_stage3_titan_braille(
	layer: CanvasLayer, target_pos: Vector2, living: Dictionary, run_state: Dictionary, fade_sec: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "TitanBrailleStage3Decals"
	root.position = _snap(target_pos + Vector2(0.0, 10.0))
	root.z_index = -3
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage3_nodes", root)

	for sp_d in [["regirock", Color("#B88655"), Vector2(-22, 0)], ["regice", Color("#63E2FF"), Vector2(0, -3)], ["registeel", Color("#C4CCD4"), Vector2(22, 0)]]:
		var hid := str(sp_d[0])
		if not living.has(hid):
			continue
		(run_state["stage3_layers"] as Array).append(hid)
		var sp := Sprite2D.new()
		sp.name = "Layer_%s" % hid
		sp.texture = _make_pixel_braille_tex(hid, sp_d[1] as Color)
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = _snap(sp_d[2] as Vector2)
		sp.scale = Vector2(0.85, 0.72)
		root.add_child(sp)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_property(root, "modulate:a", 0.0, fade_sec)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


# --- 7. MEWDEOSECT: techno_cosmic_ruin (0.08s hit-stop) ---

static func _spawn_stage1_techno_cosmic(
	layer: CanvasLayer, caster_pos: Vector2, target_pos: Vector2, living: Dictionary, run_state: Dictionary, duration: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "TechnoCosmicStage1VFX"
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage1_nodes", root)

	var psy_ring: Line2D = null
	var dna_a: Line2D = null
	var dna_b: Line2D = null
	var crosshair: Node2D = null

	if living.has("mewtwo"):
		(run_state["stage1_layers"] as Array).append("mewtwo")
		var m_grp := Node2D.new()
		m_grp.name = "Layer_mewtwo"
		m_grp.position = _snap(target_pos)
		m_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(m_grp)
		psy_ring = Line2D.new()
		psy_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		psy_ring.antialiased = false
		psy_ring.width = 2.0
		psy_ring.default_color = Color("#C96BFF")
		psy_ring.closed = true
		m_grp.add_child(psy_ring)

	if living.has("deoxys"):
		(run_state["stage1_layers"] as Array).append("deoxys")
		var d_grp := Node2D.new()
		d_grp.name = "Layer_deoxys"
		d_grp.position = _snap(caster_pos)
		d_grp.rotation = (target_pos - caster_pos).angle()
		d_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(d_grp)
		dna_a = Line2D.new()
		dna_a.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		dna_a.antialiased = false
		dna_a.width = 2.0
		dna_a.default_color = Color("#FF6B6B")
		d_grp.add_child(dna_a)
		dna_b = Line2D.new()
		dna_b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		dna_b.antialiased = false
		dna_b.width = 2.0
		dna_b.default_color = Color("#42F5C8")
		d_grp.add_child(dna_b)

	if living.has("genesect"):
		(run_state["stage1_layers"] as Array).append("genesect")
		crosshair = Node2D.new()
		crosshair.name = "Layer_genesect"
		crosshair.position = _snap(target_pos)
		crosshair.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(crosshair)
		for seg in [
			[Vector2(-24, 0), Vector2(-9, 0)], [Vector2(9, 0), Vector2(24, 0)],
			[Vector2(0, -24), Vector2(0, -9)], [Vector2(0, 9), Vector2(0, 24)],
		]:
			var ln := Line2D.new()
			ln.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ln.antialiased = false
			ln.width = 2.0
			ln.default_color = Color("#E63946")
			ln.points = PackedVector2Array([seg[0] as Vector2, seg[1] as Vector2])
			crosshair.add_child(ln)

	var dist := maxf(32.0, caster_pos.distance_to(target_pos))
	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, duration), 0.0, 1.0)
			if is_instance_valid(psy_ring):
				var rad := lerpf(44.0, 16.0, u)
				var pts := PackedVector2Array()
				for vi in range(16):
					var a := (float(vi) / 16.0) * TAU + t * 3.2
					pts.append(_snap(Vector2(cos(a) * rad, sin(a) * rad)))
				psy_ring.points = pts
			if is_instance_valid(dna_a) and is_instance_valid(dna_b):
				var pa := PackedVector2Array()
				var pb := PackedVector2Array()
				for k in range(15):
					var f := float(k) / 14.0
					var x := f * dist * clampf(u * 1.25, 0.2, 1.0)
					var w := sin(f * TAU * 2.0 - t * 10.0) * 8.0
					pa.append(_snap(Vector2(x, w)))
					pb.append(_snap(Vector2(x, -w)))
				dna_a.points = pa
				dna_b.points = pb
			if is_instance_valid(crosshair):
				var cs := lerpf(1.45, 0.85, u)
				crosshair.scale = Vector2(cs, cs)
				crosshair.rotation = (1.0 - u) * 0.65
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _spawn_stage2_techno_cosmic(
	layer: CanvasLayer, caster_pos: Vector2, target_pos: Vector2, living: Dictionary, run_state: Dictionary, duration: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "TechnoCosmicStage2VFX"
	root.position = _snap(target_pos)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage2_nodes", root)

	if living.has("genesect"):
		(run_state["stage2_layers"] as Array).append("genesect")
		var bm := _spawn_pixel_beam(layer, caster_pos, target_pos, Color("#FFF4E6"), Color("#E63946"), 13.0, duration)
		if is_instance_valid(bm):
			bm.name = "Layer_genesect_Beam"
			_track_run_node(run_state, "stage2_nodes", bm)

	if living.has("deoxys"):
		(run_state["stage2_layers"] as Array).append("deoxys")
		var bm2 := _spawn_pixel_beam(layer, caster_pos, target_pos, Color("#C4FFF0"), Color("#42F5C8"), 7.0, duration)
		if is_instance_valid(bm2):
			bm2.name = "Layer_deoxys_DNABeam"
			_track_run_node(run_state, "stage2_nodes", bm2)

	var sphere: Polygon2D = null
	var shards: Array[Sprite2D] = []
	if living.has("mewtwo"):
		(run_state["stage2_layers"] as Array).append("mewtwo")
		var m_grp := Node2D.new()
		m_grp.name = "Layer_mewtwo"
		m_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(m_grp)
		sphere = Polygon2D.new()
		sphere.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sphere.color = Color("#C96BFF", 0.85)
		var pts := PackedVector2Array()
		for vi in range(8):
			var a := (float(vi) / 8.0) * TAU
			pts.append(_snap(Vector2(cos(a) * 28.0, sin(a) * 28.0)))
		sphere.polygon = pts
		m_grp.add_child(sphere)
		var sh_tex := _make_pixel_ice_shard_4pt_tex(Color("#FFF6FF"), Color("#C96BFF"), Color("#561A8A"), 11)
		for si in range(10):
			var sp := Sprite2D.new()
			sp.texture = sh_tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			m_grp.add_child(sp)
			shards.append(sp)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, duration), 0.0, 1.0)
			if is_instance_valid(sphere):
				# Implode inward first 35%, then shatter outward
				var sc := lerpf(1.2, 0.25, u / 0.35) if u < 0.35 else lerpf(0.25, 1.75, (u - 0.35) / 0.65)
				sphere.scale = Vector2(sc, sc)
				sphere.modulate.a = clampf(1.25 - u * 1.25, 0.0, 1.0)
			for si in range(shards.size()):
				if is_instance_valid(shards[si]):
					var a := (float(si) / 10.0) * TAU
					var r := lerpf(28.0, 4.0, u / 0.35) if u < 0.35 else lerpf(4.0, 56.0, (u - 0.35) / 0.65)
					shards[si].position = _snap(Vector2(cos(a) * r, sin(a) * r))
					shards[si].modulate.a = clampf(1.3 - u * 1.2, 0.0, 1.0)
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _spawn_stage3_techno_cosmic(
	layer: CanvasLayer, target_pos: Vector2, living: Dictionary, run_state: Dictionary, fade_sec: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "TechnoCosmicStage3Decals"
	root.position = _snap(target_pos)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage3_nodes", root)

	for sp_d in [["mewtwo", Color("#C96BFF"), Vector2(-18, -10)], ["deoxys", Color("#42F5C8"), Vector2(0, -14)], ["genesect", Color("#E63946"), Vector2(18, -8)]]:
		var hid := str(sp_d[0])
		if not living.has(hid):
			continue
		(run_state["stage3_layers"] as Array).append(hid)
		var sp := Sprite2D.new()
		sp.name = "Layer_%s" % hid
		sp.texture = _make_pixel_star_tex(Color("#FFFDF6"), sp_d[1] as Color, 10)
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = _snap(sp_d[2] as Vector2)
		root.add_child(sp)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_property(root, "modulate:a", 0.0, fade_sec)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


# --- 8. MEWLEBICHI: celestial_wish_bloom (0.08s hit-stop) ---

static func _spawn_stage1_celestial_wish(
	layer: CanvasLayer, target_pos: Vector2, living: Dictionary, run_state: Dictionary, duration: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "CelestialWishStage1VFX"
	root.position = _snap(target_pos)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage1_nodes", root)

	var bubbles: Array[Sprite2D] = []
	var leaves: Array[Sprite2D] = []
	var star_sigil: Sprite2D = null

	if living.has("mew"):
		(run_state["stage1_layers"] as Array).append("mew")
		var m_grp := Node2D.new()
		m_grp.name = "Layer_mew"
		m_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(m_grp)
		var b_tex := _make_pixel_orb_tex(Color("#FFF4FC"), Color("#FF94D6"), Color("#D64AA0"), 10)
		for i in range(6):
			var sp := Sprite2D.new()
			sp.texture = b_tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			m_grp.add_child(sp)
			bubbles.append(sp)

	if living.has("celebi"):
		(run_state["stage1_layers"] as Array).append("celebi")
		var c_grp := Node2D.new()
		c_grp.name = "Layer_celebi"
		c_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(c_grp)
		var l_tex := _make_pixel_leaf_tex(Color("#4CE884"), Color("#D6FFE6"), 11)
		for i in range(6):
			var sp := Sprite2D.new()
			sp.texture = l_tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			c_grp.add_child(sp)
			leaves.append(sp)

	if living.has("jirachi"):
		(run_state["stage1_layers"] as Array).append("jirachi")
		var j_grp := Node2D.new()
		j_grp.name = "Layer_jirachi"
		j_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(j_grp)
		star_sigil = Sprite2D.new()
		star_sigil.texture = _make_pixel_star_tex(Color("#FFFDF0"), Color("#FFE14D"), 21)
		star_sigil.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		star_sigil.position = Vector2(0, -48)
		j_grp.add_child(star_sigil)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, duration), 0.0, 1.0)
			for i in range(bubbles.size()):
				if is_instance_valid(bubbles[i]):
					var a := (float(i) / 6.0) * TAU + t * 4.0
					var r := lerpf(36.0, 14.0, u)
					bubbles[i].position = _snap(Vector2(cos(a) * r, sin(a) * r * 0.55 - 8.0))
			for i in range(leaves.size()):
				if is_instance_valid(leaves[i]):
					var a := (float(i) / 6.0) * TAU - t * 4.5
					var r := lerpf(42.0, 16.0, u)
					leaves[i].position = _snap(Vector2(cos(a) * r, sin(a) * r * 0.50 + 2.0))
			if is_instance_valid(star_sigil):
				star_sigil.position.y = floorf(lerpf(-52.0, -24.0, u))
				star_sigil.rotation = t * 2.8
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _spawn_stage2_celestial_wish(
	layer: CanvasLayer, target_pos: Vector2, living: Dictionary, run_state: Dictionary, host_arena: Node, duration: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "CelestialWishStage2VFX"
	root.position = _snap(target_pos)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage2_nodes", root)

	if living.has("jirachi"):
		(run_state["stage2_layers"] as Array).append("jirachi")
		var p1 := _spawn_sky_pillar(layer, target_pos + Vector2(-14.0, 0.0), [Color("#FFFDF2"), Color("#FFE14D"), Color("#E69B1E")], 0.08, host_arena, duration)
		var p2 := _spawn_sky_pillar(layer, target_pos + Vector2(14.0, 0.0), [Color("#FFFDF2"), Color("#FFE14D"), Color("#E69B1E")], 0.0, host_arena, duration)
		if is_instance_valid(p1):
			p1.name = "Layer_jirachi_SolarA"
			_track_run_node(run_state, "stage2_nodes", p1)
		if is_instance_valid(p2):
			p2.name = "Layer_jirachi_SolarB"
			_track_run_node(run_state, "stage2_nodes", p2)

	var leaves: Array[Sprite2D] = []
	if living.has("celebi"):
		(run_state["stage2_layers"] as Array).append("celebi")
		var vort := _spawn_elemental_vortex(layer, target_pos, [Color("#E6FFF0"), Color("#4CE884"), Color("#18964A")], true, duration)
		if is_instance_valid(vort):
			vort.name = "Layer_celebi_Vortex"
			_track_run_node(run_state, "stage2_nodes", vort)
		var c_grp := Node2D.new()
		c_grp.name = "Layer_celebi"
		c_grp.z_index = 4
		c_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(c_grp)
		var l_tex := _make_pixel_leaf_tex(Color("#4CE884"), Color("#D6FFE6"), 11)
		for i in range(10):
			var sp := Sprite2D.new()
			sp.texture = l_tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			c_grp.add_child(sp)
			leaves.append(sp)

	var bursts: Array[Sprite2D] = []
	if living.has("mew"):
		(run_state["stage2_layers"] as Array).append("mew")
		var m_grp := Node2D.new()
		m_grp.name = "Layer_mew"
		m_grp.z_index = 5
		m_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(m_grp)
		var st_tex := _make_pixel_star_tex(Color("#FFF4FC"), Color("#FF94D6"), 11)
		for i in range(8):
			var sp := Sprite2D.new()
			sp.texture = st_tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			m_grp.add_child(sp)
			bursts.append(sp)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, duration), 0.0, 1.0)
			var fade := clampf(1.3 - u * 1.2, 0.0, 1.0)
			for i in range(leaves.size()):
				if is_instance_valid(leaves[i]):
					var a := (float(i) / 10.0) * TAU + t * 5.2
					var r := lerpf(16.0, 48.0, u)
					leaves[i].position = _snap(Vector2(cos(a) * r, sin(a) * r * 0.55 - u * 24.0))
					leaves[i].modulate.a = fade
			for i in range(bursts.size()):
				if is_instance_valid(bursts[i]):
					var a := (float(i) / 8.0) * TAU - t * 3.0
					var r := lerpf(12.0, 52.0, u)
					bursts[i].position = _snap(Vector2(cos(a) * r, sin(a) * r * 0.62 - 6.0))
					bursts[i].modulate.a = fade
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _spawn_stage3_celestial_wish(
	layer: CanvasLayer, target_pos: Vector2, living: Dictionary, run_state: Dictionary, fade_sec: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "CelestialWishStage3Decals"
	root.position = _snap(target_pos)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage3_nodes", root)

	for sp_d in [["mew", Color("#FF94D6"), Vector2(-18, -6)], ["celebi", Color("#4CE884"), Vector2(0, 4)], ["jirachi", Color("#FFE14D"), Vector2(18, -8)]]:
		var hid := str(sp_d[0])
		if not living.has(hid):
			continue
		(run_state["stage3_layers"] as Array).append(hid)
		var sp := Sprite2D.new()
		sp.name = "Layer_%s" % hid
		sp.texture = _make_pixel_star_tex(Color("#FFFDF6"), sp_d[1] as Color, 10)
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = _snap(sp_d[2] as Vector2)
		root.add_child(sp)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_property(root, "modulate:a", 0.0, fade_sec)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


# --- 9. KINDLE TRI-STARTER: epochal_tri_pulse (0.08s hit-stop) ---

static func _spawn_stage1_epochal_pulse(
	layer: CanvasLayer, target_pos: Vector2, living: Dictionary, run_state: Dictionary, duration: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "EpochalPulseStage1Ring"
	root.position = _snap(target_pos)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage1_nodes", root)

	var orb_specs := [
		[["kindlony", "pyrodon"], Color("#FF5A1F"), 0.0],
		[["finnyx", "tidalyx"],   Color("#34B4FF"), TAU / 3.0],
		[["cycylo", "verdalo"],   Color("#46DC6E"), 2.0 * TAU / 3.0],
	]
	var nodes: Array[Dictionary] = []
	for os in orb_specs:
		var keys: Array[String] = []
		for k in (os[0] as Array):
			keys.append(str(k))
		if not _has_any_head(living, keys):
			continue
		_record_matching_head(living, keys, run_state["stage1_layers"] as Array)
		var col: Color = os[1] as Color
		var grp := Node2D.new()
		grp.name = "Layer_%s" % keys[0]
		grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(grp)
		var tex := _make_pixel_orb_tex(Color("#FFFCE8"), col, col.darkened(0.35), 10)
		var beads: Array[Sprite2D] = []
		for bi in range(4):
			var sp := Sprite2D.new()
			sp.texture = tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			grp.add_child(sp)
			beads.append(sp)
		nodes.append({ "beads": beads, "phase": float(os[2]) })

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, duration), 0.0, 1.0)
			var r := lerpf(42.0, 14.0, u)
			for nd in nodes:
				var bs: Array = nd["beads"]
				var ph: float = float(nd["phase"])
				for bi in range(bs.size()):
					var sp := bs[bi] as Sprite2D
					if is_instance_valid(sp):
						var a := ph + t * 5.2 + float(bi) * 0.28
						sp.position = _snap(Vector2(cos(a) * r, sin(a) * r * 0.50))
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _spawn_stage2_epochal_pulse(
	layer: CanvasLayer, target_pos: Vector2, living: Dictionary, run_state: Dictionary, duration: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "EpochalPulseStage2Collision"
	root.position = _snap(target_pos)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage2_nodes", root)

	var fireballs: Array[Sprite2D] = []
	var wave_crest: Polygon2D = null

	if _has_any_head(living, ["kindlony", "pyrodon"]):
		_record_matching_head(living, ["kindlony", "pyrodon"], run_state["stage2_layers"] as Array)
		var f_grp := Node2D.new()
		f_grp.name = "Layer_kindlony"
		f_grp.z_index = 4
		f_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(f_grp)
		var fb_tex := _make_pixel_orb_tex(Color("#FFFBE0"), Color("#FF5A1F"), Color("#A81A10"), 12)
		for fi in range(8):
			var sp := Sprite2D.new()
			sp.texture = fb_tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			f_grp.add_child(sp)
			fireballs.append(sp)

	if _has_any_head(living, ["finnyx", "tidalyx"]):
		_record_matching_head(living, ["finnyx", "tidalyx"], run_state["stage2_layers"] as Array)
		var w_grp := Node2D.new()
		w_grp.name = "Layer_finnyx"
		w_grp.z_index = 3
		w_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(w_grp)
		wave_crest = Polygon2D.new()
		wave_crest.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		wave_crest.color = Color("#34B4FF", 0.85)
		wave_crest.polygon = PackedVector2Array([
			Vector2(-38, 12), Vector2(-26, -18), Vector2(-4, -30), Vector2(22, -22),
			Vector2(38, 12), Vector2(18, 4), Vector2(-14, 4),
		])
		w_grp.add_child(wave_crest)

	if _has_any_head(living, ["cycylo", "verdalo"]):
		_record_matching_head(living, ["cycylo", "verdalo"], run_state["stage2_layers"] as Array)
		var vort := _spawn_elemental_vortex(layer, target_pos, [Color("#E4FFE8"), Color("#46DC6E"), Color("#18803C")], true, duration)
		if is_instance_valid(vort):
			vort.name = "Layer_cycylo_VineVortex"
			_track_run_node(run_state, "stage2_nodes", vort)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, duration), 0.0, 1.0)
			var fade := clampf(1.3 - u * 1.2, 0.0, 1.0)
			for fi in range(fireballs.size()):
				if is_instance_valid(fireballs[fi]):
					var a := (float(fi) / 8.0) * TAU + t * 5.0
					var r := lerpf(10.0, 48.0, u)
					fireballs[fi].position = _snap(Vector2(cos(a) * r, sin(a) * r * 0.50))
					fireballs[fi].modulate.a = fade
			if is_instance_valid(wave_crest):
				wave_crest.scale = Vector2(lerpf(0.55, 1.25, u), lerpf(0.35, 1.12, clampf(u * 2.8, 0.0, 1.0)))
				wave_crest.modulate.a = fade
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _spawn_stage3_epochal_pulse(
	layer: CanvasLayer, target_pos: Vector2, living: Dictionary, run_state: Dictionary, fade_sec: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "EpochalPulseStage3Decals"
	root.position = _snap(target_pos + Vector2(0.0, 10.0))
	root.z_index = -3
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage3_nodes", root)

	for sp_d in [[["kindlony", "pyrodon"], Color("#FF5A1F"), Vector2(-18, 0)], [["finnyx", "tidalyx"], Color("#34B4FF"), Vector2(0, 3)], [["cycylo", "verdalo"], Color("#46DC6E"), Vector2(18, 0)]]:
		var keys: Array[String] = []
		for k in (sp_d[0] as Array):
			keys.append(str(k))
		if not _has_any_head(living, keys):
			continue
		_record_matching_head(living, keys, run_state["stage3_layers"] as Array)
		var sp := Sprite2D.new()
		sp.name = "Layer_%s" % keys[0]
		sp.texture = _make_pixel_orb_tex(Color("#FFFCE8"), sp_d[1] as Color, (sp_d[1] as Color).darkened(0.4), 9)
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = _snap(sp_d[2] as Vector2)
		root.add_child(sp)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_property(root, "modulate:a", 0.0, fade_sec)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


# --- 10. 3 FOSSIL LEGENDARIES: primordial_extinction (0.09s hit-stop) ---

static func _spawn_stage1_primordial_extinction(
	layer: CanvasLayer, target_pos: Vector2, living: Dictionary, run_state: Dictionary, duration: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "PrimordialExtinctionStage1Runes"
	root.position = _snap(target_pos + Vector2(0.0, 10.0))
	root.z_index = -3
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage1_nodes", root)

	# Floor-wide carved-bronze rune illumination spanning the arena beneath target_pos
	var rune := Sprite2D.new()
	rune.name = "CarvedBronzeFloorRune"
	rune.texture = _make_pixel_bronze_rune_tex(86)
	rune.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rune.scale = Vector2(1.45, 0.65)
	root.add_child(rune)

	var glyphs: Array[Line2D] = []
	var fossil_specs := [
		[["ignition_fossil", "ignition"],     Color("#FF5A1F"), Vector2(-42, -10)],
		[["conduit_fossil", "conduit"],       Color("#FFE14D"), Vector2(0, -18)],
		[["extinction_fossil", "extinction"], Color("#E63946"), Vector2(42, -10)],
	]
	for fs in fossil_specs:
		var keys: Array[String] = []
		for k in (fs[0] as Array):
			keys.append(str(k))
		if not _has_any_head(living, keys):
			continue
		_record_matching_head(living, keys, run_state["stage1_layers"] as Array)
		var col: Color = fs[1] as Color
		var off: Vector2 = fs[2] as Vector2
		var ln := Line2D.new()
		ln.name = "Layer_%s" % keys[0]
		ln.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ln.antialiased = false
		ln.width = 2.0
		ln.default_color = col
		ln.points = PackedVector2Array([_snap(off), Vector2.ZERO])
		root.add_child(ln)
		glyphs.append(ln)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, duration), 0.0, 1.0)
			if is_instance_valid(rune):
				rune.rotation = t * 0.85
				var sc := lerpf(0.95, 1.65, u)
				rune.scale = Vector2(sc, sc * 0.46)
				rune.modulate.a = 0.45 + 0.55 * u
			for g in glyphs:
				if is_instance_valid(g):
					g.width = lerpf(1.5, 3.5, u)
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _spawn_stage2_primordial_extinction(
	layer: CanvasLayer, target_pos: Vector2, living: Dictionary, run_state: Dictionary, host_arena: Node, duration: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "PrimordialExtinctionStage2Impact"
	root.position = _snap(target_pos)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage2_nodes", root)

	# 1. Extinction Fossil: Crimson-gold meteoric impact crashing diagonally into target_pos
	var meteor_sp: Sprite2D = null
	var meteor_trail: Polygon2D = null
	if _has_any_head(living, ["extinction_fossil", "extinction"]):
		_record_matching_head(living, ["extinction_fossil", "extinction"], run_state["stage2_layers"] as Array)
		var pillar := _spawn_sky_pillar(layer, target_pos, [Color("#FFF4C2"), Color("#F4A236"), Color("#E63946")], 0.09, host_arena, duration)
		if is_instance_valid(pillar):
			pillar.name = "Layer_extinction_Pillar"
			_track_run_node(run_state, "stage2_nodes", pillar)
		var e_grp := Node2D.new()
		e_grp.name = "Layer_extinction_fossil"
		e_grp.z_index = 6
		e_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(e_grp)

		meteor_trail = Polygon2D.new()
		meteor_trail.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		meteor_trail.color = Color("#E63946", 0.85)
		meteor_trail.polygon = PackedVector2Array([Vector2(-12, -8), Vector2(68, -96), Vector2(88, -78), Vector2(12, 8)])
		e_grp.add_child(meteor_trail)

		meteor_sp = Sprite2D.new()
		meteor_sp.texture = _make_pixel_meteor_tex(38)
		meteor_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		meteor_sp.position = Vector2(56, -78)
		e_grp.add_child(meteor_sp)

	# 2. Ignition Fossil: Erupting amber-veined floor fissures & molten obsidian ring
	var fissures: Array[Line2D] = []
	var shock_ring: Line2D = null
	if _has_any_head(living, ["ignition_fossil", "ignition"]):
		_record_matching_head(living, ["ignition_fossil", "ignition"], run_state["stage2_layers"] as Array)
		var i_grp := Node2D.new()
		i_grp.name = "Layer_ignition_fossil"
		i_grp.z_index = 4
		i_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(i_grp)
		shock_ring = Line2D.new()
		shock_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		shock_ring.antialiased = false
		shock_ring.width = 4.0
		shock_ring.default_color = Color("#F4A236")
		shock_ring.closed = true
		i_grp.add_child(shock_ring)
		for fi in range(8):
			var a := (float(fi) / 8.0) * TAU + 0.18
			var fl := Line2D.new()
			fl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			fl.antialiased = false
			fl.width = 3.0 if fi % 2 == 0 else 2.0
			fl.default_color = Color("#F4A236") if fi % 2 == 0 else Color("#FFF0A6")
			fl.points = PackedVector2Array([
				Vector2(0, 10),
				_snap(Vector2(cos(a) * 32.0, 10.0 + sin(a) * 14.0)),
				_snap(Vector2(cos(a + 0.12) * 74.0, 10.0 + sin(a + 0.12) * 28.0)),
			])
			i_grp.add_child(fl)
			fissures.append(fl)

	# 3. Conduit Fossil: Crackling amber-gold lightning forks radiating from meteor impact
	var arcs: Array[Line2D] = []
	if _has_any_head(living, ["conduit_fossil", "conduit"]):
		_record_matching_head(living, ["conduit_fossil", "conduit"], run_state["stage2_layers"] as Array)
		var c_grp := Node2D.new()
		c_grp.name = "Layer_conduit_fossil"
		c_grp.z_index = 5
		c_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(c_grp)
		for ci in range(4):
			var ang := (float(ci) / 4.0) * TAU + 0.65
			var arc := Line2D.new()
			arc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			arc.antialiased = false
			arc.width = 2.5
			arc.default_color = Color("#FFE14D")
			arc.points = PackedVector2Array([
				Vector2.ZERO,
				_snap(Vector2(cos(ang) * 24.0, sin(ang) * 18.0 - 12.0)),
				_snap(Vector2(cos(ang - 0.25) * 44.0, sin(ang - 0.25) * 24.0 - 24.0)),
				_snap(Vector2(cos(ang + 0.15) * 62.0, sin(ang + 0.15) * 30.0 - 32.0)),
			])
			c_grp.add_child(arc)
			arcs.append(arc)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, duration), 0.0, 1.0)
			var slam_u := clampf(u * 4.2, 0.0, 1.0)
			var ease_u := 1.0 - pow(1.0 - u, 2.0)
			var fade := clampf(1.35 - u * 1.2, 0.0, 1.0)
			if is_instance_valid(meteor_sp):
				meteor_sp.position = _snap(Vector2(56, -78).lerp(Vector2(0, -4), slam_u))
				meteor_sp.scale = Vector2.ONE * lerpf(0.85, 1.30, slam_u)
				meteor_sp.modulate.a = fade
			if is_instance_valid(meteor_trail):
				meteor_trail.modulate.a = fade * 0.85
			if is_instance_valid(shock_ring):
				var rad := lerpf(10.0, 72.0, ease_u)
				var pts := PackedVector2Array()
				for vi in range(16):
					var va := (float(vi) / 16.0) * TAU
					var jag := 4.0 if vi % 2 == 0 else -2.0
					pts.append(_snap(Vector2(cos(va) * (rad + jag), 10.0 + sin(va) * (rad + jag) * 0.42)))
				shock_ring.points = pts
				shock_ring.modulate.a = fade
			for fl in fissures:
				if is_instance_valid(fl):
					fl.modulate.a = fade
			for ai in range(arcs.size()):
				if is_instance_valid(arcs[ai]):
					arcs[ai].visible = (int(floor(t * 28.0) + ai) % 3 != 0) or u < 0.4
					arcs[ai].modulate.a = fade
		, 0.0, duration, duration)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


static func _spawn_stage3_primordial_extinction(
	layer: CanvasLayer, target_pos: Vector2, living: Dictionary, run_state: Dictionary, fade_sec: float
) -> void:
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return
	var root := Node2D.new()
	root.name = "PrimordialExtinctionStage3Fissures"
	root.position = _snap(target_pos + Vector2(0.0, 10.0))
	root.z_index = -3
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(root)
	_track_run_node(run_state, "stage3_nodes", root)

	var embers: Array[Sprite2D] = []
	if _has_any_head(living, ["ignition_fossil", "ignition"]):
		_record_matching_head(living, ["ignition_fossil", "ignition"], run_state["stage3_layers"] as Array)
		var i_grp := Node2D.new()
		i_grp.name = "Layer_ignition_fossil"
		i_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(i_grp)
		var em_tex := _make_pixel_orb_tex(Color("#FFF0A6"), Color("#F4A236"), Color("#8C2A14"), 6)
		for ei in range(6):
			var sp := Sprite2D.new()
			sp.texture = em_tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.position = _snap(Vector2(-24.0 + float(ei) * 10.0, 0.0))
			i_grp.add_child(sp)
			embers.append(sp)

	if _has_any_head(living, ["conduit_fossil", "conduit"]):
		_record_matching_head(living, ["conduit_fossil", "conduit"], run_state["stage3_layers"] as Array)
		var c_grp := Node2D.new()
		c_grp.name = "Layer_conduit_fossil"
		c_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(c_grp)
		var arc := Line2D.new()
		arc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		arc.antialiased = false
		arc.width = 2.0
		arc.default_color = Color("#FFE14D")
		arc.points = PackedVector2Array([Vector2(-28, -2), Vector2(-6, -8), Vector2(14, 2), Vector2(30, -4)])
		c_grp.add_child(arc)

	if _has_any_head(living, ["extinction_fossil", "extinction"]):
		_record_matching_head(living, ["extinction_fossil", "extinction"], run_state["stage3_layers"] as Array)
		var e_grp := Node2D.new()
		e_grp.name = "Layer_extinction_fossil"
		e_grp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(e_grp)
		for fi in range(4):
			var a := (float(fi) / 4.0) * TAU + 0.4
			var vein := Line2D.new()
			vein.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			vein.antialiased = false
			vein.width = 2.0
			vein.default_color = Color("#F4A236")
			vein.points = PackedVector2Array([Vector2.ZERO, _snap(Vector2(cos(a) * 44.0, sin(a) * 18.0))])
			e_grp.add_child(vein)

	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(root):
				return
			var u := clampf(t / maxf(0.1, fade_sec), 0.0, 1.0)
			root.modulate.a = 1.0 - u
			for ei in range(embers.size()):
				if is_instance_valid(embers[ei]):
					embers[ei].position.y = floorf(-u * (20.0 + float(ei % 3) * 6.0))
		, 0.0, fade_sec, fade_sec)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.queue_free()
		)


## Master Asynchronous 3-Stage Tri-Convergence Boss Choreography Entry Point.
## Runs all stages via non-blocking await coroutines (never stalls GRD/DDG inputs),
## dynamically filters every Stage 1/2/3 layer against `living_heads`, flashes the
## universal 0.18s 1px red-gold diamond Perfect Parry cue at 1.02s..1.20s, and
## cancels Stage 3 hazards cleanly if a Tri-Break Stagger interrupts the attack.
static func play_tri_convergence_vfx(
	boss_id: String,
	caster: Node2D,
	target_pos: Vector2,
	living_heads: Array[String],
	host_arena: Node = null,
	hold_stage2_sec: float = 0.0
) -> void:
	var host := _resolve_host_from_caster(caster, host_arena)
	if host == null or not is_instance_valid(host):
		return
	var tree := host.get_tree()
	if tree == null:
		return
	var layer := ensure_vfx_layer(host)
	if not is_instance_valid(layer):
		return

	var seq_id := resolve_tri_convergence_sequence_id(boss_id)
	var living := _normalize_living_heads(living_heads)
	var caster_pos := _snap(caster.global_position if is_instance_valid(caster) else Vector2(272.0, 108.0))
	var tgt_pos := _snap(target_pos)

	var hid := host.get_instance_id()
	if _tri_convergence_runs.has(hid):
		var prev_st: Dictionary = _tri_convergence_runs[hid] as Dictionary
		prev_st["cancelled"] = true
		_cleanup_tri_convergence_nodes(prev_st)

	_tri_convergence_seq_counter += 1
	var run_token := _tri_convergence_seq_counter
	var hit_stop_sec := float(TRI_CONVERGENCE_HITSTOP_MAP.get(seq_id, 0.08))
	var run_state := {
		"token": run_token,
		"boss_id": boss_id.strip_edges().to_lower(),
		"sequence_id": seq_id,
		"living_heads": living.keys(),
		"cancelled": false,
		"parry_cue_fired": false,
		"parry_cue_start_s": TRI_CONVERGENCE_STAGE1_SEC - TRI_CONVERGENCE_PARRY_CUE_SEC,
		"parry_cue_duration_s": TRI_CONVERGENCE_PARRY_CUE_SEC,
		"hit_stop_sec": hit_stop_sec,
		"stage1_layers": [],
		"stage2_layers": [],
		"stage3_layers": [],
		"stage3_cancelled": false,
		"stage1_nodes": [],
		"stage2_nodes": [],
		"stage3_nodes": [],
		"modulate_nodes": [],
	}
	_tri_convergence_runs[hid] = run_state
	last_tri_convergence_telemetry = run_state

	# === STAGE 1 (1.20s): Dynamic Living-Head Convergence Telegraph ===
	match seq_id:
		"tri_storm_convergence":
			_spawn_stage1_tri_storm(layer, caster_pos, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE1_SEC)
		"cataclysm_of_creation":
			_spawn_stage1_cataclysm(layer, caster_pos, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE1_SEC)
		"primordial_tri_flare":
			_spawn_stage1_tri_flare(layer, caster_pos, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE1_SEC)
		"cataclysmic_convergence":
			_spawn_stage1_cataclysmic_conv(layer, caster_pos, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE1_SEC)
		"tri_beast_stampede":
			_spawn_stage1_tri_beast(layer, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE1_SEC)
		"titan_braille_overdrive":
			_spawn_stage1_titan_braille(layer, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE1_SEC)
		"techno_cosmic_ruin":
			_spawn_stage1_techno_cosmic(layer, caster_pos, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE1_SEC)
		"celestial_wish_bloom":
			_spawn_stage1_celestial_wish(layer, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE1_SEC)
		"epochal_tri_pulse":
			_spawn_stage1_epochal_pulse(layer, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE1_SEC)
		"primordial_extinction":
			_spawn_stage1_primordial_extinction(layer, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE1_SEC)
		_:
			_spawn_stage1_tri_storm(layer, caster_pos, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE1_SEC)

	# Await first 1.02s asynchronously (ignore_time_scale = true -> never stalls HUD/GRD/DDG)
	var pre_cue_sec := TRI_CONVERGENCE_STAGE1_SEC - TRI_CONVERGENCE_PARRY_CUE_SEC
	await tree.create_timer(pre_cue_sec, true, false, true).timeout
	if bool(run_state["cancelled"]) or not is_instance_valid(host) or not is_instance_valid(layer):
		_cleanup_tri_convergence_nodes(run_state)
		return

	# === UNIVERSAL 0.18s PERFECT PARRY CUE (1.02s -> 1.20s) ===
	var cue_node := _spawn_perfect_parry_cue_reticle(layer, tgt_pos, TRI_CONVERGENCE_PARRY_CUE_SEC)
	_track_run_node(run_state, "stage1_nodes", cue_node)
	run_state["parry_cue_fired"] = true

	await tree.create_timer(TRI_CONVERGENCE_PARRY_CUE_SEC, true, false, true).timeout
	if bool(run_state["cancelled"]) or not is_instance_valid(host) or not is_instance_valid(layer):
		_cleanup_tri_convergence_nodes(run_state)
		return

	# === STAGE 2: Bespoke Impact Peak + Hit-Stop ===
	var stage2_dur := (0.58 if hit_stop_sec >= 0.09 else 0.56) + maxf(0.0, hold_stage2_sec)
	if host.has_method("trigger_hit_stop"):
		host.call("trigger_hit_stop", hit_stop_sec)
	match seq_id:
		"tri_storm_convergence":
			_spawn_stage2_tri_storm(layer, tgt_pos, living, run_state, host, stage2_dur)
		"cataclysm_of_creation":
			_spawn_stage2_cataclysm(layer, tgt_pos, living, run_state, stage2_dur)
		"primordial_tri_flare":
			_spawn_stage2_tri_flare(layer, caster_pos, tgt_pos, living, run_state, stage2_dur)
		"cataclysmic_convergence":
			_spawn_stage2_cataclysmic_conv(layer, tgt_pos, living, run_state, host, stage2_dur)
		"tri_beast_stampede":
			_spawn_stage2_tri_beast(layer, tgt_pos, living, run_state, stage2_dur)
		"titan_braille_overdrive":
			_spawn_stage2_titan_braille(layer, tgt_pos, living, run_state, stage2_dur)
		"techno_cosmic_ruin":
			_spawn_stage2_techno_cosmic(layer, caster_pos, tgt_pos, living, run_state, stage2_dur)
		"celestial_wish_bloom":
			_spawn_stage2_celestial_wish(layer, tgt_pos, living, run_state, host, stage2_dur)
		"epochal_tri_pulse":
			_spawn_stage2_epochal_pulse(layer, tgt_pos, living, run_state, stage2_dur)
		"primordial_extinction":
			_spawn_stage2_primordial_extinction(layer, tgt_pos, living, run_state, host, stage2_dur)
		_:
			_spawn_stage2_tri_storm(layer, tgt_pos, living, run_state, host, stage2_dur)

	await tree.create_timer(stage2_dur, true, false, true).timeout
	# Always release Paldiatina's desaturated steel-violet CanvasModulate right after Stage 2!
	for mn in (run_state["modulate_nodes"] as Array):
		if is_instance_valid(mn) and mn is CanvasModulate:
			(mn as CanvasModulate).color = Color.WHITE
			(mn as Node).queue_free()
	(run_state["modulate_nodes"] as Array).clear()

	if bool(run_state["cancelled"]) or not is_instance_valid(host) or not is_instance_valid(layer):
		run_state["stage3_cancelled"] = true
		_cleanup_tri_convergence_nodes(run_state)
		return

	# === STAGE 3 (1.50s fade): Living-Head Filtered Floor Decals / Aftermath ===
	match seq_id:
		"tri_storm_convergence":
			_spawn_stage3_tri_storm(layer, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE3_FADE_SEC)
		"cataclysm_of_creation":
			_spawn_stage3_cataclysm(layer, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE3_FADE_SEC)
		"primordial_tri_flare":
			_spawn_stage3_tri_flare(layer, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE3_FADE_SEC)
		"cataclysmic_convergence":
			_spawn_stage3_cataclysmic_conv(layer, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE3_FADE_SEC)
		"tri_beast_stampede":
			_spawn_stage3_tri_beast(layer, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE3_FADE_SEC)
		"titan_braille_overdrive":
			_spawn_stage3_titan_braille(layer, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE3_FADE_SEC)
		"techno_cosmic_ruin":
			_spawn_stage3_techno_cosmic(layer, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE3_FADE_SEC)
		"celestial_wish_bloom":
			_spawn_stage3_celestial_wish(layer, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE3_FADE_SEC)
		"epochal_tri_pulse":
			_spawn_stage3_epochal_pulse(layer, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE3_FADE_SEC)
		"primordial_extinction":
			_spawn_stage3_primordial_extinction(layer, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE3_FADE_SEC)
		_:
			_spawn_stage3_tri_storm(layer, tgt_pos, living, run_state, TRI_CONVERGENCE_STAGE3_FADE_SEC)

	await tree.create_timer(TRI_CONVERGENCE_STAGE3_FADE_SEC + 0.08, true, false, true).timeout
	if _tri_convergence_runs.has(hid) and int((_tri_convergence_runs[hid] as Dictionary).get("token", -1)) == run_token:
		_cleanup_tri_convergence_nodes(run_state)
		_tri_convergence_runs.erase(hid)


# ==============================================================================
# ULTRA RIFT ENTRY & BEAST BOOST SURGE (3-STAGE COSMIC PIXEL VFX CHOREOGRAPHIES)
# ==============================================================================

static func normalize_beast_boost_stat(raw_stat: String) -> String:
	match raw_stat.strip_edges().to_lower():
		"atk", "attack":
			return "atk"
		"def", "defense":
			return "def"
		"spa", "sp_atk", "spatk", "special_attack":
			return "spa"
		"spd", "sp_def", "spdef", "special_defense":
			return "spd"
		"spe", "speed":
			return "spe"
		_:
			return "atk"


static func get_beast_boost_stat_color(boosted_stat: String) -> Color:
	var key := normalize_beast_boost_stat(boosted_stat)
	return BEAST_BOOST_STAT_COLORS.get(key, Color("#E040FB")) as Color


static func _build_jagged_diamond_tear_texture() -> ImageTexture:
	## Procedural nearest-neighbor jagged cosmic diamond tear (#1B0B2E core, #E040FB / #63E2FF 1px rim)
	var w := 36
	var h := 44
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := 17.5
	var cy := 21.5
	var core := Color("#1B0B2E")
	var mag := Color("#E040FB")
	var cyan := Color("#63E2FF")
	var glint := Color("#FFF6C4")
	for y in range(h):
		for x in range(w):
			var dx := absf(float(x) - cx)
			var dy := absf(float(y) - cy)
			var jag := float(((x * 7 + y * 13) % 5) - 2) * 0.45
			var metric := (dx / 13.0) + (dy / 18.0) + jag * 0.045
			if metric <= 0.78:
				img.set_pixel(x, y, core)
			elif metric <= 0.88:
				img.set_pixel(x, y, cyan if ((x + y) % 2 == 0) else mag)
			elif metric <= 1.00:
				img.set_pixel(x, y, mag)
	for off in [Vector2i(0, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		img.set_pixel(18 + off.x, 22 + off.y, glint if off == Vector2i.ZERO else cyan)
	return ImageTexture.create_from_image(img)


static func _build_pixel_ring_texture(radius_px: int, rim_col: Color) -> ImageTexture:
	var sz := radius_px * 2 + 4
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(float(x) - c, float(y) - c).length()
			if absf(d - float(radius_px)) <= 0.72:
				img.set_pixel(x, y, rim_col)
	return ImageTexture.create_from_image(img)


static func _build_diamond_flash_texture() -> ImageTexture:
	var sz := 44
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := float(sz - 1) * 0.5
	var cream := Color("#FFF6C4")
	var white := Color("#FFFFFF")
	for y in range(sz):
		for x in range(sz):
			var dx := absf(float(x) - c)
			var dy := absf(float(y) - c)
			var manh := (dx / 19.0) + (dy / 21.0)
			if manh <= 0.55:
				img.set_pixel(x, y, white)
			elif manh <= 1.0:
				img.set_pixel(x, y, cream)
	return ImageTexture.create_from_image(img)


static func _build_pixel_hexagon_texture(accent: Color) -> ImageTexture:
	## Crisp 1px nearest-neighbor hexagon outline around a battler
	var sz := 56
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := 27.5
	var cy := 27.5
	var r := 24.0
	var pts: Array[Vector2] = []
	for i in range(6):
		var ang := deg_to_rad(60.0 * float(i) - 30.0)
		pts.append(Vector2(cx + cos(ang) * r, cy + sin(ang) * r))
	for i in range(6):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % 6]
		var steps := maxi(1, int(ceil(a.distance_to(b) * 1.5)))
		for s in range(steps + 1):
			var p := a.lerp(b, float(s) / float(steps))
			var ix := clampi(int(round(p.x)), 0, sz - 1)
			var iy := clampi(int(round(p.y)), 0, sz - 1)
			img.set_pixel(ix, iy, accent)
	return ImageTexture.create_from_image(img)


static func _build_pixel_chevron_5x5_texture(accent: Color) -> ImageTexture:
	## Procedurally drawn 5x5 pixel '^' upward chevron texture (TEXTURE_FILTER_NEAREST)
	var img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := accent.lerp(Color("#FFFCE0"), 0.45)
	for p in [Vector2i(2, 0), Vector2i(1, 1), Vector2i(3, 1), Vector2i(0, 2), Vector2i(4, 2)]:
		img.set_pixelv(p, hi if p.y == 0 else accent)
	for p2 in [Vector2i(2, 2), Vector2i(1, 3), Vector2i(3, 3)]:
		img.set_pixelv(p2, accent.darkened(0.15))
	return ImageTexture.create_from_image(img)


static func _build_pixel_star_5x5_texture(accent: Color) -> ImageTexture:
	## Procedurally drawn 5x5 4-point cosmic pixel star (TEXTURE_FILTER_NEAREST)
	var img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var core := Color("#FFFCE0")
	for p in [Vector2i(2, 0), Vector2i(2, 4), Vector2i(0, 2), Vector2i(4, 2)]:
		img.set_pixelv(p, accent)
	for p2 in [Vector2i(2, 1), Vector2i(2, 3), Vector2i(1, 2), Vector2i(3, 2)]:
		img.set_pixelv(p2, accent.lerp(core, 0.45))
	img.set_pixel(2, 2, core)
	return ImageTexture.create_from_image(img)


static func _resolve_vfx_host_from_node(node: Node, explicit_host: Node = null) -> Node:
	if is_instance_valid(explicit_host):
		return explicit_host
	if is_instance_valid(node):
		var tree := node.get_tree()
		if tree != null and is_instance_valid(tree.current_scene):
			return tree.current_scene
		if is_instance_valid(node.get_parent()):
			return node.get_parent()
	return node


static func play_ultra_rift_entry(
	target_sprite: Sprite2D,
	spawn_pos: Vector2,
	host: Node = null,
	companion_3d: Node3D = null
) -> void:
	## 3-Stage Cosmic Ultra Rift Entry Choreography:
	##   Stage 1 (0.45s): Wormhole Tear (#1B0B2E core + #E040FB/#63E2FF 1px rim) at spawn_pos + (0,-18) + 3 contracting pixel rings + synth-warp SFX
	##   Stage 2 (0.18s): 2-frame #FFF6C4 diamond burst, 0.06s hit-stop, 2px horiz micro-shake, reveal + scale (1.35,0.75)->(1,1) TRANS_BACK + 0.12s 2px RGB pixel-slice
	##   Stage 3 (1.20s): Rift collapse (scale.y->0 then scale.x->0) into bright star + 12 violet-gold CPUParticles2D motes (gravity (0,18)) with zero-leak cleanup!
	var vfx_host := _resolve_vfx_host_from_node(target_sprite, host)
	if not is_instance_valid(vfx_host) or not vfx_host.is_inside_tree():
		return
	var tree := vfx_host.get_tree()
	var layer := ensure_vfx_layer(vfx_host)
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return

	var seq_root := Node2D.new()
	seq_root.name = "UltraRiftEntrySeq_%d" % Time.get_ticks_usec()
	seq_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(seq_root)

	var tear_pos := (spawn_pos + Vector2(0.0, -18.0)).round()
	var orig_scale := target_sprite.scale if is_instance_valid(target_sprite) else Vector2.ONE
	var orig_3d_scale := companion_3d.scale if is_instance_valid(companion_3d) else Vector3.ONE

	# === STAGE 1 — Wormhole Tear (0.45s) ===
	if is_instance_valid(target_sprite):
		target_sprite.visible = false
	if is_instance_valid(companion_3d):
		if companion_3d.has_method("set_vfx_vanished"):
			companion_3d.call("set_vfx_vanished", true)
		companion_3d.visible = false

	var tear := Sprite2D.new()
	tear.name = "UltraRiftWormholeTear"
	tear.texture = _build_jagged_diamond_tear_texture()
	tear.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tear.position = tear_pos
	tear.scale = Vector2(0.15, 0.05)
	tear.z_index = 8
	seq_root.add_child(tear)

	var open_tw := seq_root.create_tween()
	open_tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	open_tw.tween_property(tear, "scale", Vector2(1.0, 1.0), 0.20)

	var ring_cols: Array[Color] = [Color("#E040FB"), Color("#63E2FF"), Color("#FFF6C4")]
	for ri in range(3):
		var ring := Sprite2D.new()
		ring.name = "UltraRiftContractRing_%d" % ri
		ring.texture = _build_pixel_ring_texture(18 + ri * 4, ring_cols[ri])
		ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ring.position = tear_pos
		ring.scale = Vector2(2.15, 2.15)
		ring.modulate = Color(1.0, 1.0, 1.0, 0.0)
		ring.z_index = 7
		seq_root.add_child(ring)
		var delay_s: float = float(ri) * 0.09
		var rtw := seq_root.create_tween()
		rtw.tween_interval(delay_s)
		rtw.tween_property(ring, "modulate:a", 0.95, 0.04)
		rtw.parallel().tween_property(ring, "scale", Vector2(0.12, 0.12), 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		rtw.tween_property(ring, "modulate:a", 0.0, 0.04)
		rtw.tween_callback(func() -> void:
			if is_instance_valid(ring):
				ring.queue_free()
		)

	if AudioManager != null:
		AudioManager.play_sfx("sfx_shrine_awaken", -0.18, -3.5)
		AudioManager.play_sfx("glitch", 0.06, -4.5)

	await tree.create_timer(0.45, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return

	# === STAGE 2 — Materialization & Glitch Snap (0.18s) ===
	var flash := Sprite2D.new()
	flash.name = "UltraRiftDiamondFlash"
	flash.texture = _build_diamond_flash_texture()
	flash.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	flash.position = tear_pos
	flash.z_index = 12
	seq_root.add_child(flash)

	# 0.06s hit-stop + 2px horizontal camera micro-shake
	if is_instance_valid(vfx_host) and vfx_host.has_method("trigger_hit_stop"):
		vfx_host.call("trigger_hit_stop", 0.06)
	var shake_tw := seq_root.create_tween()
	shake_tw.tween_property(vfx_root, "position:x", 2.0, 0.03)
	shake_tw.tween_property(vfx_root, "position:x", -2.0, 0.03)
	shake_tw.tween_property(vfx_root, "position:x", 1.0, 0.03)
	shake_tw.tween_property(vfx_root, "position:x", 0.0, 0.03)

	# Reveal & squash-pop sprite (1.35, 0.75) -> (1.0, 1.0) over 0.14s TRANS_BACK
	if is_instance_valid(target_sprite):
		target_sprite.visible = true
		target_sprite.scale = Vector2(orig_scale.x * 1.35, orig_scale.y * 0.75)
		var stw := seq_root.create_tween()
		stw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		stw.tween_property(target_sprite, "scale", orig_scale, 0.14)

		# Brief 0.12s horizontal 2px RGB pixel-slice offset on bw2_pixel_idle.gdshader (or hit_flash fallback)
		var smat := target_sprite.material as ShaderMaterial
		if smat != null:
			smat.set_shader_parameter("rgb_slice_px", 2.0)
			smat.set_shader_parameter("hit_flash", 0.35)
		else:
			target_sprite.modulate = Color(1.35, 1.05, 1.45, 1.0)
		var glitch_tw := seq_root.create_tween()
		glitch_tw.tween_interval(0.12)
		glitch_tw.tween_callback(func() -> void:
			if is_instance_valid(target_sprite):
				var sm2 := target_sprite.material as ShaderMaterial
				if sm2 != null:
					sm2.set_shader_parameter("rgb_slice_px", 0.0)
					sm2.set_shader_parameter("hit_flash", 0.0)
				else:
					target_sprite.modulate = Color.WHITE
		)

	if is_instance_valid(companion_3d):
		if companion_3d.has_method("set_vfx_vanished"):
			companion_3d.call("set_vfx_vanished", false)
		companion_3d.visible = true
		companion_3d.scale = Vector3(orig_3d_scale.x * 1.35, orig_3d_scale.y * 0.75, orig_3d_scale.z)
		var ctw := seq_root.create_tween()
		ctw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		ctw.tween_property(companion_3d, "scale", orig_3d_scale, 0.14)

	# Exact 2-frame #FFF6C4 diamond burst
	await tree.process_frame
	await tree.process_frame
	if is_instance_valid(flash):
		flash.queue_free()

	await tree.create_timer(0.15, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return

	# === STAGE 3 — Rift Collapse (1.2s) ===
	if is_instance_valid(tear):
		var col_tw := seq_root.create_tween()
		col_tw.tween_property(tear, "scale:y", 0.06, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		col_tw.tween_property(tear, "scale:x", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		col_tw.tween_callback(func() -> void:
			if is_instance_valid(tear):
				tear.queue_free()
		)

	var collapse_star := Sprite2D.new()
	collapse_star.name = "UltraRiftCollapseStar"
	collapse_star.texture = _build_pixel_star_5x5_texture(Color("#FFF6C4"))
	collapse_star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collapse_star.position = tear_pos
	collapse_star.scale = Vector2(2.0, 2.0)
	collapse_star.z_index = 10
	seq_root.add_child(collapse_star)
	var cstar_tw := seq_root.create_tween()
	cstar_tw.tween_interval(0.24)
	cstar_tw.tween_property(collapse_star, "scale", Vector2(0.0, 0.0), 0.22)
	cstar_tw.tween_callback(func() -> void:
		if is_instance_valid(collapse_star):
			collapse_star.queue_free()
	)

	# One-shot CPUParticles2D burst of 12 violet-gold cosmic dust motes (gravity = Vector2(0, 18))
	var dust := CPUParticles2D.new()
	dust.name = "UltraRiftCosmicDust"
	dust.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dust.position = tear_pos
	dust.amount = 12
	dust.one_shot = true
	dust.explosiveness = 0.92
	dust.lifetime = 0.85
	dust.direction = Vector2(0.0, -1.0)
	dust.spread = 180.0
	dust.gravity = Vector2(0.0, 18.0)
	dust.initial_velocity_min = 24.0
	dust.initial_velocity_max = 58.0
	dust.texture = _build_pixel_star_5x5_texture(Color("#E040FB"))
	var dust_grad := Gradient.new()
	dust_grad.colors = PackedColorArray([Color("#FFF6C4"), Color("#E040FB"), Color("#FFE14D"), Color(0.88, 0.25, 0.98, 0.0)])
	dust_grad.offsets = PackedFloat32Array([0.0, 0.35, 0.72, 1.0])
	dust.color_ramp = dust_grad
	dust.z_index = 9
	seq_root.add_child(dust)
	dust.emitting = true
	dust.finished.connect(func() -> void:
		if is_instance_valid(dust):
			dust.queue_free()
	)

	await tree.create_timer(1.2, true, false, true).timeout
	if is_instance_valid(vfx_root):
		vfx_root.position.x = 0.0
	if is_instance_valid(seq_root):
		seq_root.queue_free()


static func clear_beast_boost_aura(battler_node: Node2D) -> void:
	if not is_instance_valid(battler_node):
		return
	var existing := battler_node.get_node_or_null("BeastBoostAura")
	if is_instance_valid(existing):
		existing.queue_free()


static func play_beast_boost_surge(
	battler_node: Node2D,
	boosted_stat: String,
	stack_count: int,
	host: Node = null,
	screen_pos_override: Vector2 = Vector2(-9999.0, -9999.0)
) -> void:
	## 3-Stage Cosmic Beast Boost Stat Surge:
	##   Stage 1 (0.25s): 1px nearest-neighbor hexagon outline snapping inward (scale 1.4 -> 1.0) in stat accent color
	##   Stage 2 (0.35s): Upward CPUParticles2D column of 5x5 '^' chevrons + 4-pt cosmic stars (gravity (0,-120)),
	##                    0.04s micro-hit-stop, rising synth-arpeggio SFX, carved-bronze toast "[BEAST BOOST — <STAT> +<PCT>%]"
	##   Stage 3 (Persistent): Attach/update BeastBoostAura child orbiting clamp(stack_count, 1, 3) integer-quantized 5x5 stars!
	if not is_instance_valid(battler_node) or not battler_node.is_inside_tree():
		return
	var vfx_host := _resolve_vfx_host_from_node(battler_node, host)
	if not is_instance_valid(vfx_host) or not vfx_host.is_inside_tree():
		return
	var tree := vfx_host.get_tree()
	var layer := ensure_vfx_layer(vfx_host)
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return

	var norm_stat := normalize_beast_boost_stat(boosted_stat)
	var accent := get_beast_boost_stat_color(norm_stat)
	var stacks := clampi(stack_count, 1, 3)
	var center_pos := screen_pos_override.round() if screen_pos_override.x > -9000.0 else battler_node.global_position.round()

	var seq_root := Node2D.new()
	seq_root.name = "BeastBoostSurgeSeq_%d" % Time.get_ticks_usec()
	seq_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(seq_root)

	# === STAGE 1 — Hexagonal Resonance Lock (0.25s) ===
	var hex := Sprite2D.new()
	hex.name = "BeastBoostHexLock"
	hex.texture = _build_pixel_hexagon_texture(accent)
	hex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hex.position = center_pos + Vector2(0.0, -8.0)
	hex.scale = Vector2(1.4, 1.4)
	hex.z_index = 9
	seq_root.add_child(hex)

	var hex_tw := seq_root.create_tween()
	hex_tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	hex_tw.tween_property(hex, "scale", Vector2(1.0, 1.0), 0.25)

	await tree.create_timer(0.25, true, false, true).timeout
	if not is_instance_valid(seq_root) or not is_instance_valid(battler_node):
		if is_instance_valid(seq_root):
			seq_root.queue_free()
		return

	# === STAGE 2 — Upward Chevron Surge (0.35s) ===
	if is_instance_valid(hex):
		var hex_out := seq_root.create_tween()
		hex_out.tween_property(hex, "modulate:a", 0.0, 0.20)
		hex_out.tween_callback(func() -> void:
			if is_instance_valid(hex):
				hex.queue_free()
		)

	var chev_p := CPUParticles2D.new()
	chev_p.name = "BeastBoostChevronColumn"
	chev_p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	chev_p.position = center_pos + Vector2(0.0, 4.0)
	chev_p.amount = 10
	chev_p.one_shot = true
	chev_p.explosiveness = 0.45
	chev_p.lifetime = 0.50
	chev_p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	chev_p.emission_rect_extents = Vector2(16.0, 4.0)
	chev_p.direction = Vector2(0.0, -1.0)
	chev_p.spread = 8.0
	chev_p.gravity = Vector2(0.0, -120.0)
	chev_p.initial_velocity_min = 26.0
	chev_p.initial_velocity_max = 48.0
	chev_p.texture = _build_pixel_chevron_5x5_texture(accent)
	chev_p.z_index = 10
	seq_root.add_child(chev_p)
	chev_p.emitting = true

	var star_p := CPUParticles2D.new()
	star_p.name = "BeastBoostStarColumn"
	star_p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	star_p.position = center_pos + Vector2(0.0, 2.0)
	star_p.amount = 8
	star_p.one_shot = true
	star_p.explosiveness = 0.50
	star_p.lifetime = 0.50
	star_p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	star_p.emission_rect_extents = Vector2(18.0, 6.0)
	star_p.direction = Vector2(0.0, -1.0)
	star_p.spread = 14.0
	star_p.gravity = Vector2(0.0, -120.0)
	star_p.initial_velocity_min = 22.0
	star_p.initial_velocity_max = 44.0
	star_p.texture = _build_pixel_star_5x5_texture(accent)
	star_p.z_index = 10
	seq_root.add_child(star_p)
	star_p.emitting = true

	# 0.04s micro-hit-stop + rising synth-arpeggio SFX
	if is_instance_valid(vfx_host) and vfx_host.has_method("trigger_hit_stop"):
		vfx_host.call("trigger_hit_stop", 0.04)
	if AudioManager != null:
		AudioManager.play_sfx("stat_up", 0.08 + float(stacks - 1) * 0.12, -2.5)
		AudioManager.play_sfx("shiny_chime", 0.14 + float(stacks - 1) * 0.08, -5.0)

	# Fire carved-bronze Ability Activation Toast: "[BEAST BOOST — <STAT> +<PCT>%]"
	var toast_inner := "BEAST BOOST — %s +%d%%" % [norm_stat.to_upper(), stacks * 15]
	if battler_node.has_signal("ability_proc_triggered"):
		battler_node.emit_signal("ability_proc_triggered", toast_inner, accent, "")
	elif is_instance_valid(vfx_host) and vfx_host.get("battle_hud") != null:
		var bhud: Object = vfx_host.get("battle_hud")
		if is_instance_valid(bhud) and bhud.has_method("show_ability_proc_toast"):
			bhud.call("show_ability_proc_toast", true, toast_inner, accent, "")

	# === STAGE 3 — Persistent Stack Aura (BeastBoostAura child on battler_node) ===
	var aura := battler_node.get_node_or_null("BeastBoostAura") as BeastBoostAura
	if not is_instance_valid(aura):
		aura = BeastBoostAura.new()
		battler_node.add_child(aura)
	if screen_pos_override.x > -9000.0 and is_instance_valid(vfx_host):
		var is_p := bool(battler_node.get("is_player")) if battler_node.get("is_player") != null else true
		aura.bind_screen_tracker(vfx_host, is_p, center_pos)
	aura.configure(accent, stacks)

	# Wait for Stage 2 + particle lifetime to finish cleanly, then free transient seq_root (zero leaks!)
	await tree.create_timer(0.60, true, false, true).timeout
	if is_instance_valid(seq_root):
		seq_root.queue_free()


# ==============================================================================
# SHADOW ANOMALY 3-STAGE PIXEL VFX (SHADOW BLAST & SACRED FIRE+)
# Strictly TEXTURE_FILTER_NEAREST | Non-Blocking Async Coroutines | Zero Leaks
# ==============================================================================

static func _resolve_active_battle_host(explicit_host: Node = null) -> Node:
	if is_instance_valid(explicit_host) and explicit_host.is_inside_tree():
		return explicit_host
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var st := ml as SceneTree
		var cur := st.current_scene
		if is_instance_valid(cur):
			return cur
		return st.root
	return null


static func _apply_shadow_vfx_camera_shake(host_arena: Node, px_amount: float, axis_dir: Vector2, duration: float = 0.22) -> void:
	if not is_instance_valid(host_arena):
		return
	var norm_dir := axis_dir.normalized() if axis_dir.length_squared() > 0.001 else Vector2.RIGHT
	var stg: Variant = host_arena.get("hd2d_stage") if "hd2d_stage" in host_arena else null
	if stg != null and is_instance_valid(stg) and stg.has_method("add_shake"):
		stg.call("add_shake", clampf(px_amount * 0.14, 0.28, 0.65), duration, norm_dir)
	var vfx_layer := host_arena.get_node_or_null(VFX_LAYER_NAME) as CanvasLayer
	var vfx_root := _get_vfx_root(vfx_layer) if is_instance_valid(vfx_layer) else null
	if is_instance_valid(vfx_root) and vfx_root.is_inside_tree():
		var tw := vfx_root.create_tween()
		var steps := 5
		var step_dt := duration / float(steps)
		for si in range(steps):
			var sign_v := 1.0 if (si % 2 == 0) else -1.0
			var falloff := 1.0 - (float(si) / float(steps))
			var off := Vector2(round(norm_dir.x * px_amount * sign_v * falloff), round(norm_dir.y * px_amount * sign_v * falloff))
			tw.tween_property(vfx_root, "position", off, step_dt)
		tw.tween_property(vfx_root, "position", Vector2.ZERO, 0.03)


static func _make_shadow_spiral_ring_tex(size_px: int = 56) -> ImageTexture:
	var key := "shadow_blast_spiral_ring_%d" % size_px
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var half := float(size_px - 1) * 0.5
	var max_r := half - 1.5
	var col_core := Color("#160824")
	var col_mid := Color("#5B1A8C")
	var col_rim := Color("#C724FF")
	var col_hi := Color("#F3D9FF")
	for y in range(size_px):
		for x in range(size_px):
			var dx := float(x) - half
			var dy := float(y) - half
			var r := sqrt(dx * dx + dy * dy)
			var ang := atan2(dy, dx)
			# Outer 1px glowing rim + mid band + dark abyssal core band + 3 spiral notches
			var spiral_phase := fposmod(ang * 3.0 + r * 0.24, TAU)
			if absf(r - max_r) <= 0.85:
				img.set_pixel(x, y, col_hi if spiral_phase < 0.75 else col_rim)
			elif r < max_r - 0.85 and r >= max_r - 3.6:
				if spiral_phase < 4.5:
					img.set_pixel(x, y, col_mid)
			elif r < max_r - 3.6 and r >= max_r - 6.8:
				if spiral_phase < 3.6:
					img.set_pixel(x, y, col_core)
			elif r < max_r - 6.8 and r >= max_r - 12.0 and spiral_phase < 1.15:
				img.set_pixel(x, y, col_rim if spiral_phase < 0.35 else col_mid)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _make_8pt_shadow_star_tex(size_px: int = 58) -> ImageTexture:
	var key := "shadow_blast_8pt_star_%d" % size_px
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var mid := size_px / 2
	var max_r := float(mid) - 1.0
	var col_dark := Color("#160824")
	var col_mid := Color("#5B1A8C")
	var col_bright := Color("#C724FF")
	var col_core := Color("#F3D9FF")
	for y in range(size_px):
		for x in range(size_px):
			var dx := float(x - mid)
			var dy := float(y - mid)
			var r := sqrt(dx * dx + dy * dy)
			if r > max_r:
				continue
			var ang := atan2(dy, dx)
			# Crisp 8-point pixel star: 4 long cardinal spikes + 4 sharper diagonal spikes
			var spike8 := pow(absf(cos(ang * 4.0)), 2.2)
			var spike4 := pow(absf(cos(ang * 2.0)), 3.0)
			var star_r := lerpf(6.5, max_r, clampf(spike8 * 0.72 + spike4 * 0.36, 0.0, 1.0))
			if r <= star_r:
				if r <= 6.2:
					img.set_pixel(x, y, col_core)
				elif r <= star_r * 0.56:
					img.set_pixel(x, y, col_bright)
				elif r <= star_r - 1.6:
					img.set_pixel(x, y, col_mid)
				else:
					img.set_pixel(x, y, col_dark)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _make_pixel_ember_tex(size_px: int = 4) -> ImageTexture:
	var key := "shadow_ash_ember_%d" % size_px
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var edge := Color("#160824")
	var core := Color("#FFFFFF")
	for y in range(size_px):
		for x in range(size_px):
			var is_corner := (x == 0 or x == size_px - 1) and (y == 0 or y == size_px - 1)
			if not is_corner:
				var is_border := (x == 0 or x == size_px - 1 or y == 0 or y == size_px - 1)
				img.set_pixel(x, y, edge if is_border else core)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _make_iso_1px_ring_tex(rx: int, ry: int, outer_col: Color, inner_col: Color = Color(0, 0, 0, 0)) -> ImageTexture:
	var key := "iso_1px_ring_%d_%d_%s_%s" % [rx, ry, outer_col.to_html(true), inner_col.to_html(true)]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var w := rx * 2 + 4
	var h := ry * 2 + 4
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := float(w) * 0.5
	var cy := float(h) * 0.5
	var draw_ell := func(erx: float, ery: float, col: Color) -> void:
		if col.a <= 0.01 or erx <= 1.0 or ery <= 1.0:
			return
		var steps := maxi(48, int(erx * 4.5))
		for i in range(steps):
			var a := (float(i) / float(steps)) * TAU
			var px := int(round(cx + cos(a) * erx))
			var py := int(round(cy + sin(a) * ery))
			if px >= 0 and px < w and py >= 0 and py < h:
				img.set_pixel(px, py, col)
	draw_ell.call(float(rx), float(ry), outer_col)
	if inner_col.a > 0.01:
		draw_ell.call(float(rx) - 4.0, maxf(2.0, float(ry) - 2.0), inner_col)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _make_pixel_feather_5x5_tex(is_crimson: bool) -> ImageTexture:
	var key := "sacred_feather_5x5_%s" % ("crimson" if is_crimson else "violet")
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var main_c := Color("#E63946") if is_crimson else Color("#C724FF")
	var dark_c := Color("#4A0E4E")
	var hi_c := Color("#FFF3B0") if is_crimson else Color("#F3D9FF")
	var rows := [
		"...12",
		"..123",
		".1231",
		"1231.",
		"11...",
	]
	for y in range(5):
		var rs: String = rows[y]
		for x in range(5):
			match rs[x]:
				"1": img.set_pixel(x, y, dark_c)
				"2": img.set_pixel(x, y, main_c)
				"3": img.set_pixel(x, y, hi_c)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _make_sacred_fire_burn_wave_tex(radius_px: int = 64) -> ImageTexture:
	var key := "sacred_fire_burn_wave_%d" % radius_px
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var rx := radius_px
	var ry := int(round(float(radius_px) * 0.42))
	var w := rx * 2 + 6
	var h := ry * 2 + 6
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := float(w) * 0.5
	var cy := float(h) * 0.5
	var col_v := Color("#4A0E4E")
	var col_r := Color("#E63946")
	var col_o := Color("#FF9F1C")
	var col_y := Color("#FFF3B0")
	for y in range(h):
		for x in range(w):
			var nx := (float(x) - cx) / float(rx)
			var ny := (float(y) - cy) / float(ry)
			var d := sqrt(nx * nx + ny * ny)
			if d <= 1.02 and d >= 0.72:
				var ang := atan2(ny, nx)
				var jag := sin(ang * 14.0) * 0.03
				var dj := d + jag
				if dj <= 1.01 and dj >= 0.94:
					img.set_pixel(x, y, col_v)
				elif dj < 0.94 and dj >= 0.85:
					img.set_pixel(x, y, col_r)
				elif dj < 0.85 and dj >= 0.78:
					img.set_pixel(x, y, col_o)
				elif dj < 0.78 and dj >= 0.73:
					img.set_pixel(x, y, col_y)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _make_scorched_basalt_decal_tex() -> ImageTexture:
	var key := "sacred_fire_scorched_basalt_decal"
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var w := 76
	var h := 32
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := float(w) * 0.5
	var cy := float(h) * 0.5
	var col_basalt := Color("#15111A")
	var col_char := Color("#241C2B")
	var col_rim := Color("#5B1A8C")
	var col_glow := Color("#E63946")
	for y in range(h):
		for x in range(w):
			var nx := (float(x) - cx) / 34.0
			var ny := (float(y) - cy) / 13.0
			var d := sqrt(nx * nx + ny * ny)
			var ang := atan2(ny, nx)
			var edge_jag := 1.0 + sin(ang * 9.0) * 0.08 + cos(ang * 5.0) * 0.06
			if d <= edge_jag:
				if d >= edge_jag - 0.14:
					img.set_pixel(x, y, col_rim)
				elif d >= edge_jag - 0.24 and int(abs(x * 7 + y * 13)) % 5 == 0:
					img.set_pixel(x, y, col_glow)
				elif absf(sin(ang * 4.0 + d * 4.5)) < 0.10 and d < 0.78:
					img.set_pixel(x, y, col_rim if d > 0.45 else col_glow)
				elif (x + y) % 2 == 0:
					img.set_pixel(x, y, col_basalt)
				else:
					img.set_pixel(x, y, col_char)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _make_shadow_wisp_tex() -> ImageTexture:
	var key := "sacred_fire_wisp_5x6"
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(5, 6, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var col_v := Color("#4A0E4E")
	var col_r := Color("#E63946")
	var col_p := Color("#C724FF")
	var col_hi := Color("#FFF3B0")
	var rows := [
		"..3..",
		".131.",
		".121.",
		"12421",
		".121.",
		"..1..",
	]
	for y in range(6):
		var rs: String = rows[y]
		for x in range(5):
			match rs[x]:
				"1": img.set_pixel(x, y, col_v)
				"2": img.set_pixel(x, y, col_r)
				"3": img.set_pixel(x, y, col_p)
				"4": img.set_pixel(x, y, col_hi)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


## Bespoke 3-Stage Dark-Violet Pixel VFX Sequence: Shadow Blast (Shadow Lugia XD001)
## Runs asynchronously via `await` coroutines so BattleArena GRD/DDG inputs never stall.
static func play_shadow_blast_vfx(
	caster_pos: Vector2,
	target_pos: Vector2,
	host_arena: Node = null,
	hold_stage2_sec: float = 0.0
) -> void:
	var host := _resolve_active_battle_host(host_arena)
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var tree := host.get_tree()
	var layer := ensure_vfx_layer(host)
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return

	var c_pos := _snap(caster_pos)
	var t_pos := _snap(target_pos)
	var s2_pad := maxf(0.0, hold_stage2_sec)

	var seq_root := Node2D.new()
	seq_root.name = "ShadowBlastVFXSeq_%d" % Time.get_ticks_usec()
	seq_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(seq_root)

	last_shadow_vfx_telemetry = {
		"move_id": "shadow_blast",
		"stage1_done": false,
		"parry_cue_fired": false,
		"stage2_done": false,
		"stage3_done": false,
		"hit_stop_sec": 0.08,
		"shake_axis": Vector2.RIGHT,
		"ember_count": 14,
	}

	# === STAGE 1 — Abyssal Vortex Telegraph (0.65s) ===
	var tint_overlay := ColorRect.new()
	tint_overlay.name = "AbyssalArenaTintOverlay"
	tint_overlay.color = Color(0.0706, 0.0235, 0.1176, 0.0) # #12061E
	tint_overlay.position = Vector2(-24.0, -24.0)
	tint_overlay.size = Vector2(432.0, 288.0)
	tint_overlay.z_index = -10
	tint_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tint_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	seq_root.add_child(tint_overlay)

	var tint_in := tint_overlay.create_tween()
	tint_in.tween_property(tint_overlay, "color:a", 0.35, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# 3 contracting pixel spiral rings (#160824 core, #5B1A8C mid, #C724FF rim) at caster_pos
	var spiral_tex := _make_shadow_spiral_ring_tex(56)
	var rings: Array[Sprite2D] = []
	for ri in range(3):
		var sp := Sprite2D.new()
		sp.name = "AbyssalSpiralRing_%d" % ri
		sp.texture = spiral_tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = c_pos
		sp.scale = Vector2(1.55 + float(ri) * 0.22, 1.55 + float(ri) * 0.22)
		sp.modulate.a = 0.0
		sp.z_index = 4 + ri
		seq_root.add_child(sp)
		rings.append(sp)
		var delay_s := float(ri) * 0.11
		var r_dur := maxf(0.28, 0.62 - delay_s)
		var r_tw := sp.create_tween()
		r_tw.tween_interval(delay_s)
		r_tw.tween_callback(func() -> void:
			if is_instance_valid(sp):
				sp.modulate.a = 0.94
		)
		r_tw.tween_method(func(u: float) -> void:
			if not is_instance_valid(sp):
				return
			var sc := lerpf(1.65, 0.22, u)
			sp.scale = Vector2(sc, sc)
			sp.rotation = floor(u * 10.0) * (0.48 if ri % 2 == 0 else -0.48)
		, 0.0, 1.0, r_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# Low resonant shadow-charge SFX
	if AudioManager != null:
		AudioManager.play_sfx("combat_primal_awaken", -0.32, -4.0)

	# Await first 0.50s (ignore_time_scale = true -> never stalls GRD/DDG)
	await tree.create_timer(0.50, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return

	# At 0.50s: Fire 0.15s crimson-violet diamond Perfect Parry cue (#E63946 / #F3D9FF)
	_spawn_perfect_parry_cue_reticle(layer, t_pos, 0.15, "crimson_violet", seq_root)
	last_shadow_vfx_telemetry["parry_cue_fired"] = true
	await tree.create_timer(0.15, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	for sp in rings:
		if is_instance_valid(sp):
			sp.queue_free()
	last_shadow_vfx_telemetry["stage1_done"] = true

	# === STAGE 2 — Jagged Shadow Beam & Detonation (0.22s + optional hold_stage2_sec) ===
	var s2_dur := 0.22 + s2_pad
	var beam := _spawn_pixel_beam(
		layer,
		c_pos,
		t_pos,
		Color("#F3D9FF"),
		Color("#C724FF"),
		18.0,
		s2_dur,
		2.0,
		0.04,
		Color("#160824"),
		seq_root
	)
	if is_instance_valid(beam):
		beam.z_index = 9

	# 8-point pixel star shockwave detonation at target_pos
	var star_node := Sprite2D.new()
	star_node.name = "ShadowBlast8PtShockwave"
	star_node.texture = _make_8pt_shadow_star_tex(58)
	star_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	star_node.position = t_pos
	star_node.scale = Vector2(0.32, 0.32)
	star_node.z_index = 12
	seq_root.add_child(star_node)

	var wave_ring := Sprite2D.new()
	wave_ring.name = "ShadowBlastImpactRing"
	wave_ring.texture = _make_iso_1px_ring_tex(34, 15, Color("#C724FF"), Color("#F3D9FF"))
	wave_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wave_ring.position = t_pos + Vector2(0.0, 12.0)
	wave_ring.scale = Vector2(0.35, 0.35)
	wave_ring.z_index = 11
	seq_root.add_child(wave_ring)

	var s2_tw := star_node.create_tween()
	s2_tw.set_parallel(true)
	s2_tw.tween_property(star_node, "scale", Vector2(1.48, 1.48), minf(0.14, s2_dur * 0.65)).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	s2_tw.tween_method(func(t: float) -> void:
		if is_instance_valid(star_node):
			star_node.rotation = floor(t * 24.0) * 0.3927
	, 0.0, s2_dur, s2_dur)
	var wr_tw := wave_ring.create_tween()
	wr_tw.tween_property(wave_ring, "scale", Vector2(1.42, 1.42), s2_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# 0.08s hit-stop + 3px horizontal camera shake + impact SFX
	if is_instance_valid(host) and host.has_method("trigger_hit_stop"):
		host.call("trigger_hit_stop", 0.08)
	_apply_shadow_vfx_camera_shake(host, 3.0, Vector2(1.0, 0.0), 0.22)
	if AudioManager != null:
		AudioManager.play_sfx("hit_super_effective", -0.06, -0.5)
		AudioManager.play_sfx("combat_part_break", -0.10, -2.5)

	await tree.create_timer(s2_dur, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	if is_instance_valid(beam):
		beam.queue_free()
	if is_instance_valid(star_node):
		star_node.queue_free()
	if is_instance_valid(wave_ring):
		wave_ring.queue_free()
	last_shadow_vfx_telemetry["stage2_done"] = true

	# === STAGE 3 — Shadow-Ash Dissipation (1.20s) ===
	if is_instance_valid(tint_overlay):
		var tint_out := tint_overlay.create_tween()
		tint_out.tween_property(tint_overlay, "color:a", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tint_out.tween_callback(func() -> void:
			if is_instance_valid(tint_overlay):
				tint_overlay.queue_free()
		)

	# One-shot CPUParticles2D burst of 14 dark-violet & black pixel embers (gravity = (0, -16))
	var embers := CPUParticles2D.new()
	embers.name = "ShadowAshEmbers"
	embers.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	embers.texture = _make_pixel_ember_tex(4)
	embers.position = t_pos
	embers.amount = 14
	embers.one_shot = true
	embers.explosiveness = 0.86
	embers.lifetime = 1.05
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	embers.emission_sphere_radius = 12.0
	embers.direction = Vector2(0.0, -1.0)
	embers.spread = 155.0
	embers.gravity = Vector2(0.0, -16.0)
	embers.initial_velocity_min = 18.0
	embers.initial_velocity_max = 46.0
	embers.damping_min = 14.0
	embers.damping_max = 26.0
	var e_grad := Gradient.new()
	e_grad.colors = PackedColorArray([Color("#C724FF"), Color("#5B1A8C"), Color("#160824"), Color(0.086, 0.031, 0.141, 0.0)])
	e_grad.offsets = PackedFloat32Array([0.0, 0.35, 0.78, 1.0])
	embers.color_ramp = e_grad
	embers.z_index = 8
	seq_root.add_child(embers)
	embers.emitting = true

	# Expanding 1px floor ash ring that frees itself on completion
	var ash_ring := Sprite2D.new()
	ash_ring.name = "ShadowFloorAshRing"
	ash_ring.texture = _make_iso_1px_ring_tex(46, 19, Color("#5B1A8C"), Color("#160824"))
	ash_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ash_ring.position = t_pos + Vector2(0.0, 14.0)
	ash_ring.scale = Vector2(0.28, 0.28)
	ash_ring.modulate.a = 0.88
	ash_ring.z_index = 6
	seq_root.add_child(ash_ring)

	var ash_tw := ash_ring.create_tween()
	ash_tw.set_parallel(true)
	ash_tw.tween_property(ash_ring, "scale", Vector2(1.12, 1.12), 1.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ash_tw.tween_property(ash_ring, "modulate:a", 0.0, 1.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	ash_tw.chain().tween_callback(func() -> void:
		if is_instance_valid(ash_ring):
			ash_ring.queue_free()
	)

	await tree.create_timer(1.20, true, false, true).timeout
	last_shadow_vfx_telemetry["stage3_done"] = true
	if is_instance_valid(seq_root):
		seq_root.queue_free()




## Bespoke 3-Stage Dark-Violet & Flame Pixel VFX Sequence: Sacred Fire+ (Apex Shadow Ho-Oh)
## Runs asynchronously via `await` coroutines so BattleArena GRD/DDG inputs never stall.
static func play_sacred_fire_plus_vfx(
	caster_pos: Vector2,
	target_pos: Vector2,
	host_arena: Node = null,
	hold_stage2_sec: float = 0.0,
	on_burn_wave_hitbox: Callable = Callable()
) -> void:
	var host := _resolve_active_battle_host(host_arena)
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var tree := host.get_tree()
	var layer := ensure_vfx_layer(host)
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return

	var _c_pos := _snap(caster_pos)
	var t_pos := _snap(target_pos)
	var s2_pad := maxf(0.0, hold_stage2_sec)

	var seq_root := Node2D.new()
	seq_root.name = "SacredFirePlusVFXSeq_%d" % Time.get_ticks_usec()
	seq_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(seq_root)

	last_shadow_vfx_telemetry = {
		"move_id": "sacred_fire_plus",
		"stage1_done": false,
		"parry_cue_fired": false,
		"stage2_done": false,
		"burn_wave_synced": false,
		"stage3_done": false,
		"hit_stop_sec": 0.08,
		"shake_axis": Vector2.DOWN,
		"feather_count": 8,
	}

	# === STAGE 1 — Corrupted Feather & Floor Ring Telegraph (0.75s) ===
	# Wide nearest-neighbor concentric floor ring (radius = 44px, #4A0E4E / #E63946) scaling outward smoothly
	var floor_ring := Sprite2D.new()
	floor_ring.name = "SacredFireFloorTelegraphRing"
	floor_ring.texture = _make_iso_1px_ring_tex(44, 19, Color("#4A0E4E"), Color("#E63946"))
	floor_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	floor_ring.position = t_pos
	floor_ring.scale = Vector2(0.22, 0.22)
	floor_ring.modulate.a = 0.94
	floor_ring.z_index = 4
	seq_root.add_child(floor_ring)

	var ring_tw := floor_ring.create_tween()
	ring_tw.tween_property(floor_ring, "scale", Vector2(1.0, 1.0), 0.62).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# 8 drifting 5x5 pixel feathers (alternating #E63946 and #C724FF) descending toward the ring
	var f_tex_red := _make_pixel_feather_5x5_tex(true)
	var f_tex_vio := _make_pixel_feather_5x5_tex(false)
	var feathers: Array[Sprite2D] = []
	for fi in range(8):
		var fsp := Sprite2D.new()
		fsp.name = "CorruptedFeather_%d" % fi
		fsp.texture = f_tex_red if (fi % 2 == 0) else f_tex_vio
		fsp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var start_x := t_pos.x + lerpf(-38.0, 38.0, float(fi) / 7.0)
		var start_y := t_pos.y - 52.0 - float((fi * 11) % 24)
		var end_x := t_pos.x + lerpf(-28.0, 28.0, float(fi) / 7.0)
		var end_y := t_pos.y + sin(float(fi) * 1.4) * 7.0
		fsp.position = _snap(Vector2(start_x, start_y))
		fsp.z_index = 8
		seq_root.add_child(fsp)
		feathers.append(fsp)
		var f_phase := float(fi) * 0.9
		var f_tw := fsp.create_tween()
		f_tw.tween_method(func(u: float) -> void:
			if not is_instance_valid(fsp):
				return
			var sway := sin(u * PI * 2.5 + f_phase) * 7.0 * (1.0 - u * 0.5)
			fsp.position = _snap(Vector2(lerpf(start_x, end_x, u) + sway, lerpf(start_y, end_y, u)))
			fsp.rotation = floor(sin(u * PI * 3.0 + f_phase) * 2.0) * 0.25
		, 0.0, 1.0, 0.72)

	if AudioManager != null:
		AudioManager.play_sfx("sfx_shrine_awaken", 0.04, -5.0)

	# Await first 0.60s, then fire 0.15s red-gold parry flash at 0.60s -> 0.75s
	await tree.create_timer(0.60, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	_spawn_perfect_parry_cue_reticle(layer, t_pos + Vector2(0.0, -14.0), 0.15, "gold", seq_root)
	last_shadow_vfx_telemetry["parry_cue_fired"] = true
	await tree.create_timer(0.15, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	if is_instance_valid(floor_ring):
		floor_ring.queue_free()
	for fsp in feathers:
		if is_instance_valid(fsp):
			fsp.queue_free()
	last_shadow_vfx_telemetry["stage1_done"] = true

	# === STAGE 2 — Shadow-Flame Pillar & Wide Shockwave (0.30s + optional hold_stage2_sec) ===
	var s2_dur := 0.30 + s2_pad
	var pillar_pal: Array[Color] = [
		Color("#FFF3B0"), # Blazing inner strip
		Color("#FF9F1C"), # Solar fire strip
		Color("#E63946"), # Crimson shadow flame
		Color("#4A0E4E"), # Dark-violet outer mantle
	]
	var pillar := _spawn_sky_pillar(layer, t_pos, pillar_pal, 0.08, host, s2_dur, true, seq_root)
	if is_instance_valid(pillar):
		pillar.z_index = 10

	# Secondary 64px pixel burn-wave ring expanding across the floor
	var burn_wave := Sprite2D.new()
	burn_wave.name = "SacredFireBurnWave64"
	burn_wave.texture = _make_sacred_fire_burn_wave_tex(64)
	burn_wave.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	burn_wave.position = t_pos
	burn_wave.scale = Vector2(0.24, 0.24)
	burn_wave.z_index = 9
	seq_root.add_child(burn_wave)

	var bw_tw := burn_wave.create_tween()
	bw_tw.tween_property(burn_wave, "scale", Vector2(1.06, 1.06), s2_dur).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	var bw_fade := burn_wave.create_tween()
	bw_fade.tween_interval(s2_dur * 0.58)
	bw_fade.tween_property(burn_wave, "modulate:a", 0.42, s2_dur * 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# 3px vertical camera rumble + fiery eruption SFX + synced burn-check hitbox
	_apply_shadow_vfx_camera_shake(host, 3.0, Vector2(0.0, 1.0), 0.28)
	if AudioManager != null:
		AudioManager.play_sfx("hit_super_effective", -0.04, -0.5)
	if on_burn_wave_hitbox.is_valid():
		on_burn_wave_hitbox.call()
		last_shadow_vfx_telemetry["burn_wave_synced"] = true

	await tree.create_timer(s2_dur, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	if is_instance_valid(pillar):
		pillar.queue_free()
	if is_instance_valid(burn_wave):
		burn_wave.queue_free()
	last_shadow_vfx_telemetry["stage2_done"] = true

	# === STAGE 3 — Scorched Basalt Aftermath (1.50s) ===
	var decal := Sprite2D.new()
	decal.name = "ScorchedBasaltDecal"
	decal.texture = _make_scorched_basalt_decal_tex()
	decal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	decal.position = t_pos
	decal.modulate.a = 0.92
	decal.z_index = 3
	seq_root.add_child(decal)

	var dec_tw := decal.create_tween()
	dec_tw.tween_property(decal, "modulate:a", 0.0, 1.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	dec_tw.tween_callback(func() -> void:
		if is_instance_valid(decal):
			decal.queue_free()
	)

	# Rising crimson-violet flame wisps (CPUParticles2D) that clean up on `finished`
	var wisps := CPUParticles2D.new()
	wisps.name = "SacredFireAftermathWisps"
	wisps.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wisps.texture = _make_shadow_wisp_tex()
	wisps.position = t_pos
	wisps.amount = 14
	wisps.one_shot = true
	wisps.explosiveness = 0.25
	wisps.lifetime = 1.15
	wisps.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	wisps.emission_rect_extents = Vector2(30.0, 8.0)
	wisps.direction = Vector2(0.0, -1.0)
	wisps.spread = 16.0
	wisps.gravity = Vector2(0.0, -24.0)
	wisps.initial_velocity_min = 12.0
	wisps.initial_velocity_max = 28.0
	var w_grad := Gradient.new()
	w_grad.colors = PackedColorArray([Color(1, 1, 1, 0.95), Color(1, 0.72, 0.85, 0.85), Color(0.6, 0.2, 0.7, 0.0)])
	w_grad.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
	wisps.color_ramp = w_grad
	wisps.z_index = 6
	wisps.finished.connect(func() -> void:
		if is_instance_valid(wisps):
			wisps.queue_free()
	)
	seq_root.add_child(wisps)
	wisps.emitting = true

	await tree.create_timer(1.50, true, false, true).timeout
	last_shadow_vfx_telemetry["stage3_done"] = true
	if is_instance_valid(seq_root):
		seq_root.queue_free()




# ==============================================================================
# DATA-DRIVEN SIGNATURE VFX REGISTRY (res://data/signature_vfx_registry.json)
# ==============================================================================

static func reload_signature_registry() -> void:
	_sig_registry_loaded = false
	_sig_registry_moves.clear()
	_sig_registry_species.clear()
	_sig_registry_archetypes = PackedStringArray()
	ensure_signature_registry_loaded()


static func ensure_signature_registry_loaded() -> void:
	if _sig_registry_loaded:
		return
	_sig_registry_loaded = true
	if not FileAccess.file_exists(SIGNATURE_VFX_REGISTRY_PATH):
		return
	var raw_txt := FileAccess.get_file_as_string(SIGNATURE_VFX_REGISTRY_PATH)
	var parsed: Variant = JSON.parse_string(raw_txt)
	if not (parsed is Dictionary):
		return
	var root_d := parsed as Dictionary
	var arch_v: Variant = root_d.get("archetypes", [])
	if arch_v is Array:
		var a_list := PackedStringArray()
		for it in (arch_v as Array):
			var s := str(it).strip_edges().to_lower()
			if not s.is_empty():
				a_list.append(s)
		_sig_registry_archetypes = a_list
	var moves_v: Variant = root_d.get("moves", {})
	if moves_v is Dictionary:
		for raw_m in (moves_v as Dictionary).keys():
			var mk := str(raw_m).strip_edges().to_lower()
			var ev: Variant = (moves_v as Dictionary)[raw_m]
			if not mk.is_empty() and ev is Dictionary:
				_sig_registry_moves[mk] = (ev as Dictionary).duplicate(true)
	var sp_v: Variant = root_d.get("species_signatures", {})
	if sp_v is Dictionary:
		for raw_sp in (sp_v as Dictionary).keys():
			var sk := str(raw_sp).strip_edges().to_lower()
			var mv_id := str((sp_v as Dictionary)[raw_sp]).strip_edges().to_lower()
			if not sk.is_empty() and not mv_id.is_empty():
				_sig_registry_species[sk] = mv_id


static func get_signature_vfx_entry(move_id: String) -> Dictionary:
	ensure_signature_registry_loaded()
	var k := move_id.strip_edges().to_lower()
	if _sig_registry_moves.has(k):
		return (_sig_registry_moves[k] as Dictionary).duplicate(true)
	return {}


static func has_signature_vfx_for_move(move_id: String) -> bool:
	ensure_signature_registry_loaded()
	return _sig_registry_moves.has(move_id.strip_edges().to_lower())


static func get_species_signature_move(species_id: String) -> String:
	ensure_signature_registry_loaded()
	var k := species_id.strip_edges().to_lower()
	return str(_sig_registry_species.get(k, ""))


static func get_species_signature_vfx_entry(species_id: String) -> Dictionary:
	var mid := get_species_signature_move(species_id)
	if mid.is_empty():
		return {}
	return get_signature_vfx_entry(mid)


static func get_all_signature_registry_moves() -> Dictionary:
	ensure_signature_registry_loaded()
	return _sig_registry_moves.duplicate(true)


static func get_all_signature_registry_species() -> Dictionary:
	ensure_signature_registry_loaded()
	return _sig_registry_species.duplicate(true)


static func resolve_signature_palette(raw_palette: Array) -> Array[Color]:
	var cols: Array[Color] = []
	for item in raw_palette:
		if item is Color:
			cols.append(item as Color)
		else:
			var s := str(item).strip_edges()
			if not s.is_empty():
				cols.append(Color(s))
	while cols.size() < 3:
		cols.append(Color("#FFFFFF") if cols.is_empty() else (Color("#68F4FF") if cols.size() == 1 else Color("#5B1A8C")))
	return cols


# ==============================================================================
# PROCEDURAL NEAREST-NEIGHBOR PIXEL TEXTURE BUILDERS (SECTION 1 & SECTION 2)
# ==============================================================================

static func _make_pixel_clock_gear_tex(size_px: int = 64, outer_col: Color = Color("#1E1430"), cyan_col: Color = Color("#78F4FF"), crimson_col: Color = Color("#E63946")) -> ImageTexture:
	var key := "clock_gear_%d_%s_%s_%s" % [size_px, outer_col.to_html(false), cyan_col.to_html(false), crimson_col.to_html(false)]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var mid := float(size_px - 1) * 0.5
	var r_outer := mid - 1.5
	var r_rim := r_outer - 5.5
	var r_inner := r_rim - 4.5
	var r_hub := 6.5
	for y in range(size_px):
		for x in range(size_px):
			var dx := float(x) - mid
			var dy := float(y) - mid
			var r := sqrt(dx * dx + dy * dy)
			var ang := atan2(dy, dx)
			var tooth_wave := cos(ang * 12.0)
			# Outer 12 gear teeth (alternating cyan / crimson corruption)
			if r <= r_outer and r > r_rim:
				if tooth_wave > 0.25:
					var is_border := (r > r_outer - 1.2) or (tooth_wave < 0.42)
					if is_border:
						img.set_pixel(x, y, outer_col)
					else:
						var is_red_tooth := (int(floorf((ang + PI) / (TAU / 12.0))) % 3 == 0)
						img.set_pixel(x, y, crimson_col if is_red_tooth else cyan_col)
			# Gear ring body
			elif r <= r_rim and r >= r_inner:
				if absf(r - r_rim) <= 1.0 or absf(r - r_inner) <= 1.0:
					img.set_pixel(x, y, outer_col)
				else:
					var tick := absf(sin(ang * 6.0)) < 0.14
					img.set_pixel(x, y, Color("#F2FEFF") if tick else (crimson_col if sin(ang * 3.0) > 0.45 else cyan_col))
			# 4 inner clockwork spokes + dark crimson-cyan hub
			elif r < r_inner and r >= r_hub:
				if absf(dx) <= 1.6 or absf(dy) <= 1.6:
					img.set_pixel(x, y, crimson_col if absf(dx) <= 1.6 else cyan_col)
			elif r < r_hub:
				img.set_pixel(x, y, Color("#F2FEFF") if r < 2.2 else (crimson_col if r < 4.5 else outer_col))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _make_hex_dome_tex(size_px: int, rim_col: Color, mid_col: Color, hi_col: Color) -> ImageTexture:
	var key := "hex_dome_%d_%s_%s_%s" % [size_px, rim_col.to_html(false), mid_col.to_html(false), hi_col.to_html(false)]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var half := float(size_px - 1) * 0.5
	var rad := half - 1.5
	var fill_c := Color(mid_col.r, mid_col.g, mid_col.b, 0.24)
	var grid_c := Color(hi_col.r, hi_col.g, hi_col.b, 0.52)
	for y in range(size_px):
		for x in range(size_px):
			var dx := absf(float(x) - half)
			var dy := absf(float(y) - half)
			# Flat-top pixel hexagon distance metric
			var hex_d := maxf(dy, dx * 0.866025 + dy * 0.5)
			if hex_d <= rad:
				if hex_d >= rad - 1.4:
					img.set_pixel(x, y, rim_col)
				elif hex_d >= rad - 3.0:
					img.set_pixel(x, y, hi_col if ((x + y) % 3 == 0) else mid_col)
				else:
					var cell := ((x + y) % 8 == 0) or ((x - y + 64) % 8 == 0)
					img.set_pixel(x, y, grid_c if cell else fill_c)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _make_crystal_stalagmite_tex(w_px: int = 20, h_px: int = 44) -> ImageTexture:
	var key := "crystal_stalagmite_%dx%d" % [w_px, h_px]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(w_px, h_px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := float(w_px - 1) * 0.5
	var col_dark := Color("#163D6E")
	var col_edge := Color("#2878B8")
	var col_body := Color("#68EAFF")
	var col_hi := Color("#ECFDFF")
	for y in range(h_px):
		var u := float(y) / float(maxi(1, h_px - 1)) # 0 = sharp crystal tip, 1 = wide faceted base
		var half_w := maxf(0.8, u * (float(w_px) * 0.48))
		for x in range(w_px):
			var dx := float(x) - cx
			if absf(dx) <= half_w:
				if absf(dx) >= half_w - 1.2 or y == h_px - 1:
					img.set_pixel(x, y, col_dark)
				elif dx < -half_w * 0.22:
					img.set_pixel(x, y, col_hi if dx < -half_w * 0.52 else col_body)
				elif dx > half_w * 0.25:
					img.set_pixel(x, y, col_edge)
				else:
					img.set_pixel(x, y, col_hi if (y % 6 == 0 and absf(dx) < 2.0) else col_body)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _make_pixel_steam_puff_tex(core_col: Color, rim_col: Color) -> ImageTexture:
	var key := "steam_puff_%s_%s" % [core_col.to_html(false), rim_col.to_html(false)]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(8, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows := [
		"..111...",
		".122211.",
		"12222221",
		"12222221",
		"11222211",
		".112211.",
		"..1111..",
	]
	for y in range(7):
		var rs: String = rows[y]
		for x in range(8):
			if rs[x] == "1":
				img.set_pixel(x, y, rim_col)
			elif rs[x] == "2":
				img.set_pixel(x, y, core_col)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _make_storm_cloud_tex() -> ImageTexture:
	var key := "thunderclap_storm_cloud_56x22"
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var w := 56
	var h := 22
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var dark_c := Color("#151C30")
	var mid_c := Color("#2B385C")
	var bolt_c := Color("#FFE438")
	var hi_c := Color("#FFFCE0")
	var lobes: Array[Vector3] = [
		Vector3(14.0, 13.0, 9.0),
		Vector3(24.0, 9.0, 10.5),
		Vector3(34.0, 10.0, 9.5),
		Vector3(43.0, 13.0, 8.5),
	]
	for y in range(h):
		for x in range(w):
			var inside := false
			var edge := false
			for lb in lobes:
				var d := Vector2(float(x) - lb.x, float(y) - lb.y).length()
				if d <= lb.z:
					inside = true
					if d >= lb.z - 1.4:
						edge = true
			if inside:
				if y == 13 and x >= 18 and x <= 38 and ((x / 3) % 2 == 0):
					img.set_pixel(x, y, hi_c if x % 4 == 0 else bolt_c)
				elif y == 14 and x >= 22 and x <= 34 and ((x / 2) % 2 == 1):
					img.set_pixel(x, y, bolt_c)
				else:
					img.set_pixel(x, y, dark_c if (edge or y >= 16) else mid_c)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _make_prism_diamond_star_tex(size_px: int, core_col: Color, mid_col: Color, edge_col: Color) -> ImageTexture:
	var key := "prism_star_%d_%s_%s_%s" % [size_px, core_col.to_html(false), mid_col.to_html(false), edge_col.to_html(false)]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var mid := size_px / 2
	var max_r := float(mid) - 1.0
	var dark_rim := edge_col.darkened(0.55)
	for y in range(size_px):
		for x in range(size_px):
			var dx := float(x - mid)
			var dy := float(y - mid)
			var r := sqrt(dx * dx + dy * dy)
			var man := absf(dx) + absf(dy)
			var ang := atan2(dy, dx)
			var ray8 := pow(absf(cos(ang * 4.0)), 3.2)
			var star_r := lerpf(10.0, max_r, ray8)
			if man <= 14.0:
				if man >= 12.5:
					img.set_pixel(x, y, dark_rim)
				elif man <= 6.5:
					img.set_pixel(x, y, core_col)
				else:
					var facet := ((int(x < mid) + int(y < mid)) % 2 == 0)
					img.set_pixel(x, y, mid_col if facet else edge_col.lightened(0.22))
			elif r <= star_r:
				if r >= star_r - 1.5:
					img.set_pixel(x, y, dark_rim)
				elif r <= star_r * 0.55:
					img.set_pixel(x, y, core_col if ray8 > 0.72 else mid_col)
				else:
					img.set_pixel(x, y, edge_col)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


# ==============================================================================
# SECTION 1: 6 BESPOKE ANOMALY & PARADOX 3-STAGE PIXEL VFX SEQUENCES
# ==============================================================================

## 1. Primal Dialga — Dark Roar of Time (`roar_of_time_dark`)
static func play_dark_roar_of_time_vfx(
	caster_pos: Vector2,
	target_pos: Vector2,
	host_arena: Node = null,
	hold_stage2_sec: float = 0.0
) -> void:
	var host := _resolve_active_battle_host(host_arena)
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var tree := host.get_tree()
	var layer := ensure_vfx_layer(host)
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return

	var c_pos := _snap(caster_pos)
	var t_pos := _snap(target_pos)
	var s2_pad := maxf(0.0, hold_stage2_sec)
	var seq_root := Node2D.new()
	seq_root.name = "DarkRoarOfTimeSeq_%d" % Time.get_ticks_usec()
	seq_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(seq_root)

	last_shadow_vfx_telemetry = {
		"move_id": "roar_of_time_dark",
		"stage1_done": false,
		"parry_cue_fired": false,
		"stage2_done": false,
		"stage3_done": false,
		"hit_stop_sec": 0.08,
	}

	# === STAGE 1 — Clockwork Cyan/Crimson Pixel Gear Telegraph (0.65s) ===
	var tint_ov := ColorRect.new()
	tint_ov.color = Color(0.058, 0.031, 0.110, 0.0) # #0F081C
	tint_ov.position = Vector2(-24.0, -24.0)
	tint_ov.size = Vector2(432.0, 288.0)
	tint_ov.z_index = -10
	tint_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tint_ov.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	seq_root.add_child(tint_ov)
	var tint_in := tint_ov.create_tween()
	tint_in.tween_property(tint_ov, "color:a", 0.32, 0.14)

	var gear_big := Sprite2D.new()
	gear_big.name = "TemporalGearOuter"
	gear_big.texture = _make_pixel_clock_gear_tex(64, Color("#1E1430"), Color("#78F4FF"), Color("#E63946"))
	gear_big.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gear_big.position = c_pos
	gear_big.scale = Vector2(0.35, 0.35)
	gear_big.z_index = 6
	seq_root.add_child(gear_big)

	var gear_small := Sprite2D.new()
	gear_small.name = "TemporalGearInner"
	gear_small.texture = _make_pixel_clock_gear_tex(40, Color("#1E1430"), Color("#E63946"), Color("#78F4FF"))
	gear_small.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gear_small.position = c_pos + Vector2(-14.0, -10.0)
	gear_small.scale = Vector2(0.35, 0.35)
	gear_small.z_index = 7
	seq_root.add_child(gear_small)

	var gb_tw := gear_big.create_tween()
	gb_tw.set_parallel(true)
	gb_tw.tween_property(gear_big, "scale", Vector2(1.22, 1.22), 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	gb_tw.tween_method(func(u: float) -> void:
		if is_instance_valid(gear_big):
			gear_big.rotation = floorf(u * 12.0) * 0.2618
	, 0.0, 1.0, 0.64)

	var gs_tw := gear_small.create_tween()
	gs_tw.set_parallel(true)
	gs_tw.tween_property(gear_small, "scale", Vector2(1.05, 1.05), 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	gs_tw.tween_method(func(u: float) -> void:
		if is_instance_valid(gear_small):
			gear_small.rotation = -floorf(u * 16.0) * 0.2618
	, 0.0, 1.0, 0.64)

	if AudioManager != null:
		AudioManager.play_sfx("combat_primal_awaken", -0.20, -3.5)

	await tree.create_timer(0.50, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	_spawn_perfect_parry_cue_reticle(layer, t_pos, 0.15, "crimson_violet", seq_root)
	last_shadow_vfx_telemetry["parry_cue_fired"] = true
	await tree.create_timer(0.15, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	last_shadow_vfx_telemetry["stage1_done"] = true

	# === STAGE 2 — Temporal Warp Beam (0.08s hit-stop) + Gear Ring Surge ===
	var s2_dur := 0.28 + s2_pad
	var beam := _spawn_pixel_beam(
		layer,
		c_pos,
		t_pos,
		Color("#F2FEFF"),
		Color("#78F4FF"),
		20.0,
		s2_dur,
		2.0,
		0.04,
		Color("#E63946"),
		seq_root
	)
	if is_instance_valid(beam):
		beam.z_index = 10

	# Fractured temporal clock-face ring bursting at target_pos + mid-beam distortion gear
	var mid_gear := Sprite2D.new()
	mid_gear.texture = _make_pixel_clock_gear_tex(40, Color("#1E1430"), Color("#78F4FF"), Color("#E63946"))
	mid_gear.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mid_gear.position = _snap(c_pos.lerp(t_pos, 0.52))
	mid_gear.scale = Vector2(0.50, 1.20)
	mid_gear.z_index = 11
	seq_root.add_child(mid_gear)
	var mg_tw := mid_gear.create_tween()
	mg_tw.tween_method(func(u: float) -> void:
		if is_instance_valid(mid_gear):
			mid_gear.rotation = floorf(u * 10.0) * 0.42
	, 0.0, 1.0, s2_dur)

	var impact_gear := Sprite2D.new()
	impact_gear.name = "TemporalImpactClockBurst"
	impact_gear.texture = _make_pixel_clock_gear_tex(56, Color("#1E1430"), Color("#E63946"), Color("#78F4FF"))
	impact_gear.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	impact_gear.position = t_pos
	impact_gear.scale = Vector2(0.32, 0.32)
	impact_gear.z_index = 12
	seq_root.add_child(impact_gear)
	var ig_tw := impact_gear.create_tween()
	ig_tw.set_parallel(true)
	ig_tw.tween_property(impact_gear, "scale", Vector2(1.36, 1.36), minf(0.16, s2_dur * 0.65)).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	ig_tw.tween_method(func(u: float) -> void:
		if is_instance_valid(impact_gear):
			impact_gear.rotation = -floorf(u * 14.0) * 0.35
	, 0.0, 1.0, s2_dur)

	if is_instance_valid(host) and host.has_method("trigger_hit_stop"):
		host.call("trigger_hit_stop", 0.08)
	_apply_shadow_vfx_camera_shake(host, 3.0, Vector2(1.0, 0.0), 0.24)
	if AudioManager != null:
		AudioManager.play_sfx("beam_clash", -0.08, -1.0)
		AudioManager.play_sfx("hit_super_effective", -0.05, -0.5)

	await tree.create_timer(s2_dur, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	for n in [beam, gear_big, gear_small, mid_gear, impact_gear]:
		if is_instance_valid(n):
			n.queue_free()
	last_shadow_vfx_telemetry["stage2_done"] = true

	# === STAGE 3 — Shattering Clock-Hand Shards (1.00s) ===
	if is_instance_valid(tint_ov):
		var tint_out := tint_ov.create_tween()
		tint_out.tween_property(tint_ov, "color:a", 0.0, 0.32)
		tint_out.tween_callback(func() -> void:
			if is_instance_valid(tint_ov):
				tint_ov.queue_free()
		)

	var shard_img := Image.create(6, 3, false, Image.FORMAT_RGBA8)
	shard_img.fill(Color(0, 0, 0, 0))
	for sx in range(6):
		shard_img.set_pixel(sx, 1, Color("#FFFFFF") if sx >= 2 else Color("#1E1430"))
		if sx >= 1 and sx <= 4:
			shard_img.set_pixel(sx, 0, Color("#78F4FF"))
			shard_img.set_pixel(sx, 2, Color("#E63946"))
	var shards := CPUParticles2D.new()
	shards.name = "ClockHandShards"
	shards.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shards.texture = ImageTexture.create_from_image(shard_img)
	shards.position = t_pos
	shards.amount = 16
	shards.one_shot = true
	shards.explosiveness = 0.90
	shards.lifetime = 0.90
	shards.direction = Vector2(0.0, -1.0)
	shards.spread = 180.0
	shards.gravity = Vector2(0.0, 48.0)
	shards.initial_velocity_min = 34.0
	shards.initial_velocity_max = 78.0
	shards.angular_velocity_min = -320.0
	shards.angular_velocity_max = 320.0
	shards.z_index = 9
	seq_root.add_child(shards)
	shards.emitting = true

	await tree.create_timer(1.00, true, false, true).timeout
	last_shadow_vfx_telemetry["stage3_done"] = true
	if is_instance_valid(seq_root):
		seq_root.queue_free()




## 2. Armored Mewtwo — Psystrike Barrier (`psystrike_barrier`)
static func play_psystrike_barrier_vfx(
	caster_pos: Vector2,
	target_pos: Vector2,
	host_arena: Node = null,
	hold_stage2_sec: float = 0.0
) -> void:
	var host := _resolve_active_battle_host(host_arena)
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var tree := host.get_tree()
	var layer := ensure_vfx_layer(host)
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return

	var c_pos := _snap(caster_pos)
	var t_pos := _snap(target_pos)
	var s2_pad := maxf(0.0, hold_stage2_sec)
	var seq_root := Node2D.new()
	seq_root.name = "PsystrikeBarrierSeq_%d" % Time.get_ticks_usec()
	seq_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(seq_root)

	last_shadow_vfx_telemetry = {
		"move_id": "psystrike_barrier",
		"stage1_done": false,
		"parry_cue_fired": false,
		"stage2_done": false,
		"stage3_done": false,
		"hit_stop_sec": 0.07,
	}

	# === STAGE 1 — Steel-Violet Hex-Dome + Target Reticle (0.55s) ===
	var steel_dome := Sprite2D.new()
	steel_dome.name = "SteelVioletHexDome"
	steel_dome.texture = _make_hex_dome_tex(54, Color("#5A6C88"), Color("#B458FF"), Color("#F4DCFF"))
	steel_dome.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	steel_dome.position = c_pos
	steel_dome.scale = Vector2(0.35, 0.35)
	steel_dome.z_index = 8
	seq_root.add_child(steel_dome)
	var sd_tw := steel_dome.create_tween()
	sd_tw.tween_property(steel_dome, "scale", Vector2(1.06, 1.06), 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var lock_ret := Sprite2D.new()
	lock_ret.name = "PsystrikeTargetReticle"
	lock_ret.texture = _make_pixel_sigil_tex(Color("#B458FF"), Color("#F4DCFF"), 36)
	lock_ret.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lock_ret.position = t_pos
	lock_ret.scale = Vector2(1.45, 1.45)
	lock_ret.z_index = 9
	seq_root.add_child(lock_ret)
	var lr_tw := lock_ret.create_tween()
	lr_tw.set_parallel(true)
	lr_tw.tween_property(lock_ret, "scale", Vector2(0.88, 0.88), 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	lr_tw.tween_method(func(u: float) -> void:
		if is_instance_valid(lock_ret):
			lock_ret.rotation = floorf(u * 8.0) * 0.3927
	, 0.0, 1.0, 0.54)

	await tree.create_timer(0.40, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	_spawn_perfect_parry_cue_reticle(layer, t_pos, 0.15, "crimson_violet", seq_root)
	last_shadow_vfx_telemetry["parry_cue_fired"] = true
	await tree.create_timer(0.15, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	if is_instance_valid(lock_ret):
		lock_ret.queue_free()
	if is_instance_valid(steel_dome):
		steel_dome.queue_free()
	last_shadow_vfx_telemetry["stage1_done"] = true

	# === STAGE 2 — Kinetic Spear Impact + 1.5s Gold Guard Dome Flash ===
	var s2_dur := 0.24 + s2_pad
	var spear := _spawn_pixel_beam(
		layer,
		c_pos,
		t_pos,
		Color("#FFFFFF"),
		Color("#B458FF"),
		10.0,
		s2_dur,
		0.0,
		0.04,
		Color("#5A6C88"),
		seq_root
	)
	if is_instance_valid(spear):
		spear.z_index = 10

	var gold_dome := Sprite2D.new()
	gold_dome.name = "GoldGuardDomeFlash"
	gold_dome.texture = _make_hex_dome_tex(58, Color("#F4A236"), Color("#FFE266"), Color("#FFFCE6"))
	gold_dome.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gold_dome.position = c_pos
	gold_dome.scale = Vector2(0.75, 0.75)
	gold_dome.z_index = 11
	seq_root.add_child(gold_dome)
	var gd_tw := gold_dome.create_tween()
	gd_tw.tween_property(gold_dome, "scale", Vector2(1.12, 1.12), 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	gd_tw.tween_interval(0.95)
	gd_tw.tween_property(gold_dome, "modulate:a", 0.0, 0.39).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	if is_instance_valid(host) and host.has_method("trigger_hit_stop"):
		host.call("trigger_hit_stop", 0.07)
	_apply_shadow_vfx_camera_shake(host, 2.0, Vector2(1.0, 0.0), 0.18)
	if AudioManager != null:
		AudioManager.play_sfx("hit_super_effective", 0.04, -1.0)
		AudioManager.play_sfx("guard_block", 0.06, -2.5)

	await tree.create_timer(s2_dur, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	if is_instance_valid(spear):
		spear.queue_free()
	last_shadow_vfx_telemetry["stage2_done"] = true

	# === STAGE 3 — Prism Dust & Gold Guard Dome Fade (1.26s -> 1.50s total dome life) ===
	var dust := CPUParticles2D.new()
	dust.name = "PsystrikePrismDust"
	dust.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dust.texture = _build_pixel_star_5x5_texture(Color("#F4DCFF"))
	dust.position = t_pos
	dust.amount = 14
	dust.one_shot = true
	dust.explosiveness = 0.80
	dust.lifetime = 0.95
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius = 14.0
	dust.direction = Vector2(0.0, -1.0)
	dust.spread = 145.0
	dust.gravity = Vector2(0.0, -18.0)
	dust.initial_velocity_min = 14.0
	dust.initial_velocity_max = 36.0
	var d_grad := Gradient.new()
	d_grad.colors = PackedColorArray([Color("#FFFCE6"), Color("#B458FF"), Color("#78F4FF"), Color(0.7, 0.4, 1.0, 0.0)])
	d_grad.offsets = PackedFloat32Array([0.0, 0.4, 0.78, 1.0])
	dust.color_ramp = d_grad
	dust.z_index = 9
	seq_root.add_child(dust)
	dust.emitting = true

	await tree.create_timer(1.26, true, false, true).timeout
	last_shadow_vfx_telemetry["stage3_done"] = true
	if is_instance_valid(seq_root):
		seq_root.queue_free()




## 3. Crystal Onix — Crystal Avalanche (`crystal_avalanche`)
static func play_crystal_avalanche_vfx(
	caster_pos: Vector2,
	target_pos: Vector2,
	host_arena: Node = null,
	hold_stage2_sec: float = 0.0
) -> void:
	var host := _resolve_active_battle_host(host_arena)
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var tree := host.get_tree()
	var layer := ensure_vfx_layer(host)
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return

	var c_pos := _snap(caster_pos)
	var t_pos := _snap(target_pos)
	var s2_pad := maxf(0.0, hold_stage2_sec)
	var seq_root := Node2D.new()
	seq_root.name = "CrystalAvalancheSeq_%d" % Time.get_ticks_usec()
	seq_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(seq_root)

	last_shadow_vfx_telemetry = {
		"move_id": "crystal_avalanche",
		"stage1_done": false,
		"parry_cue_fired": false,
		"stage2_done": false,
		"stage3_done": false,
		"hit_stop_sec": 0.07,
	}

	# === STAGE 1 — Advancing Floor Ice-Shard Line (0.55s) ===
	var mini_tex := _make_crystal_stalagmite_tex(12, 22)
	var line_shards: Array[Sprite2D] = []
	for si in range(6):
		var u := float(si + 1) / 6.5
		var sp := Sprite2D.new()
		sp.name = "FloorIceShard_%d" % si
		sp.texture = mini_tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.offset = Vector2(0.0, -11.0)
		sp.position = _snap(c_pos.lerp(t_pos, u) + Vector2(0.0, 8.0))
		sp.scale = Vector2(0.5, 0.0)
		sp.z_index = 6
		seq_root.add_child(sp)
		line_shards.append(sp)
		var stw := sp.create_tween()
		stw.tween_interval(float(si) * 0.055)
		stw.tween_property(sp, "scale", Vector2(0.85, 0.90), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	await tree.create_timer(0.40, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	_spawn_perfect_parry_cue_reticle(layer, t_pos + Vector2(0.0, -14.0), 0.15, "gold", seq_root)
	last_shadow_vfx_telemetry["parry_cue_fired"] = true
	await tree.create_timer(0.15, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	for sp in line_shards:
		if is_instance_valid(sp):
			sp.queue_free()
	last_shadow_vfx_telemetry["stage1_done"] = true

	# === STAGE 2 — Erupting Crystal Stalagmite Wall (0.07s hit-stop) ===
	var s2_dur := 0.28 + s2_pad
	var wall_tex := _make_crystal_stalagmite_tex(22, 52)
	var wall_nodes: Array[Sprite2D] = []
	var offsets_x: Array[float] = [-28.0, -14.0, 0.0, 14.0, 28.0]
	var scales_y: Array[float] = [0.78, 0.98, 1.24, 0.96, 0.76]
	for wi in range(5):
		var wsp := Sprite2D.new()
		wsp.name = "CrystalStalagmite_%d" % wi
		wsp.texture = wall_tex
		wsp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		wsp.offset = Vector2(0.0, -24.0)
		wsp.position = _snap(t_pos + Vector2(offsets_x[wi], 6.0))
		wsp.scale = Vector2(0.90, 0.05)
		wsp.z_index = 10 + (2 if wi == 2 else 0)
		seq_root.add_child(wsp)
		wall_nodes.append(wsp)
		var wtw := wsp.create_tween()
		wtw.tween_property(wsp, "scale", Vector2(1.05, scales_y[wi]), 0.10).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

	var frost_ring := Sprite2D.new()
	frost_ring.texture = _make_iso_1px_ring_tex(46, 18, Color("#68EAFF"), Color("#ECFDFF"))
	frost_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frost_ring.position = t_pos + Vector2(0.0, 4.0)
	frost_ring.scale = Vector2(0.35, 0.35)
	frost_ring.z_index = 9
	seq_root.add_child(frost_ring)
	var fr_tw := frost_ring.create_tween()
	fr_tw.tween_property(frost_ring, "scale", Vector2(1.18, 1.18), s2_dur).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

	if is_instance_valid(host) and host.has_method("trigger_hit_stop"):
		host.call("trigger_hit_stop", 0.07)
	_apply_shadow_vfx_camera_shake(host, 3.0, Vector2(0.0, 1.0), 0.22)
	if AudioManager != null:
		AudioManager.play_sfx("hit_super_effective", 0.08, -1.0)

	await tree.create_timer(s2_dur, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	for wsp in wall_nodes:
		if is_instance_valid(wsp):
			wsp.queue_free()
	if is_instance_valid(frost_ring):
		frost_ring.queue_free()
	last_shadow_vfx_telemetry["stage2_done"] = true

	# === STAGE 3 — Melting Frost Splinters (0.95s) ===
	var splinters := CPUParticles2D.new()
	splinters.name = "CrystalFrostSplinters"
	splinters.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	splinters.texture = _make_pixel_ember_tex(4)
	splinters.position = t_pos + Vector2(0.0, -16.0)
	splinters.amount = 16
	splinters.one_shot = true
	splinters.explosiveness = 0.88
	splinters.lifetime = 0.85
	splinters.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	splinters.emission_rect_extents = Vector2(28.0, 12.0)
	splinters.direction = Vector2(0.0, -1.0)
	splinters.spread = 140.0
	splinters.gravity = Vector2(0.0, 72.0)
	splinters.initial_velocity_min = 24.0
	splinters.initial_velocity_max = 60.0
	var sp_grad := Gradient.new()
	sp_grad.colors = PackedColorArray([Color("#ECFDFF"), Color("#68EAFF"), Color("#2878B8"), Color(0.16, 0.47, 0.72, 0.0)])
	sp_grad.offsets = PackedFloat32Array([0.0, 0.4, 0.8, 1.0])
	splinters.color_ramp = sp_grad
	splinters.z_index = 9
	seq_root.add_child(splinters)
	splinters.emitting = true

	await tree.create_timer(0.95, true, false, true).timeout
	last_shadow_vfx_telemetry["stage3_done"] = true
	if is_instance_valid(seq_root):
		seq_root.queue_free()




## 4. Walking Wake — Hydro Steam (`hydro_steam`)
static func play_hydro_steam_vfx(
	caster_pos: Vector2,
	target_pos: Vector2,
	is_sun_active: bool = false,
	host_arena: Node = null,
	hold_stage2_sec: float = 0.0
) -> void:
	var host := _resolve_active_battle_host(host_arena)
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var tree := host.get_tree()
	var layer := ensure_vfx_layer(host)
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return

	var c_pos := _snap(caster_pos)
	var t_pos := _snap(target_pos)
	var s2_pad := maxf(0.0, hold_stage2_sec)
	var seq_root := Node2D.new()
	seq_root.name = "HydroSteamSeq_%d" % Time.get_ticks_usec()
	seq_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(seq_root)

	var core_c := Color("#FFF4D4") if is_sun_active else Color("#F2FEFF")
	var mid_c := Color("#FF8A38") if is_sun_active else Color("#48D8FF")
	var edge_c := Color("#42E2FF") if is_sun_active else Color("#1870C8")

	last_shadow_vfx_telemetry = {
		"move_id": "hydro_steam",
		"is_sun_active": is_sun_active,
		"stage1_done": false,
		"parry_cue_fired": false,
		"stage2_done": false,
		"stage3_done": false,
		"hit_stop_sec": 0.07,
	}

	# === STAGE 1 — Swirling Vapor Rings (Orange-Cyan if Sun Active) (0.55s) ===
	var v_rings: Array[Sprite2D] = []
	for vi in range(3):
		var vr := Sprite2D.new()
		vr.name = "HydroVaporRing_%d" % vi
		vr.texture = _make_iso_1px_ring_tex(22 + vi * 8, 10 + vi * 4, edge_c, mid_c)
		vr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		vr.position = c_pos + Vector2(0.0, 4.0 - float(vi) * 7.0)
		vr.scale = Vector2(1.35, 1.35)
		vr.z_index = 6 + vi
		seq_root.add_child(vr)
		v_rings.append(vr)
		var vtw := vr.create_tween()
		vtw.tween_property(vr, "scale", Vector2(0.42, 0.42), 0.50).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	await tree.create_timer(0.40, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	_spawn_perfect_parry_cue_reticle(layer, t_pos, 0.15, "gold", seq_root)
	last_shadow_vfx_telemetry["parry_cue_fired"] = true
	await tree.create_timer(0.15, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	for vr in v_rings:
		if is_instance_valid(vr):
			vr.queue_free()
	last_shadow_vfx_telemetry["stage1_done"] = true

	# === STAGE 2 — Superheated Hydro-Steam Jet ===
	var s2_dur := 0.26 + s2_pad
	var jet := _spawn_pixel_beam(
		layer,
		c_pos,
		t_pos,
		core_c,
		mid_c,
		16.0,
		s2_dur,
		1.5,
		0.04,
		edge_c,
		seq_root
	)
	if is_instance_valid(jet):
		jet.z_index = 10

	if is_instance_valid(host) and host.has_method("trigger_hit_stop"):
		host.call("trigger_hit_stop", 0.07)
	_apply_shadow_vfx_camera_shake(host, 2.0, Vector2(1.0, 0.0), 0.20)
	if AudioManager != null:
		AudioManager.play_sfx("hit_super_effective", 0.02, -1.0)

	await tree.create_timer(s2_dur, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	if is_instance_valid(jet):
		jet.queue_free()
	last_shadow_vfx_telemetry["stage2_done"] = true

	# === STAGE 3 — Rising Pixel Steam Clouds (1.05s) ===
	var clouds := CPUParticles2D.new()
	clouds.name = "HydroSteamClouds"
	clouds.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clouds.texture = _make_pixel_steam_puff_tex(core_c, mid_c)
	clouds.position = t_pos
	clouds.amount = 14
	clouds.one_shot = true
	clouds.explosiveness = 0.35
	clouds.lifetime = 0.95
	clouds.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	clouds.emission_rect_extents = Vector2(22.0, 8.0)
	clouds.direction = Vector2(0.0, -1.0)
	clouds.spread = 28.0
	clouds.gravity = Vector2(0.0, -28.0)
	clouds.initial_velocity_min = 14.0
	clouds.initial_velocity_max = 32.0
	var c_grad := Gradient.new()
	c_grad.colors = PackedColorArray([Color(1, 1, 1, 0.92), Color(1, 1, 1, 0.72), Color(1, 1, 1, 0.0)])
	c_grad.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
	clouds.color_ramp = c_grad
	clouds.z_index = 9
	seq_root.add_child(clouds)
	clouds.emitting = true

	await tree.create_timer(1.05, true, false, true).timeout
	last_shadow_vfx_telemetry["stage3_done"] = true
	if is_instance_valid(seq_root):
		seq_root.queue_free()




## 5. Gouging Fire — Burning Bulwark (`burning_bulwark`)
static func play_burning_bulwark_vfx(
	caster_pos: Vector2,
	host_arena: Node = null,
	hold_stage2_sec: float = 0.0,
	on_counter_burn: Callable = Callable()
) -> void:
	var host := _resolve_active_battle_host(host_arena)
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var tree := host.get_tree()
	var layer := ensure_vfx_layer(host)
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return

	var c_pos := _snap(caster_pos)
	var s2_pad := maxf(0.0, hold_stage2_sec)
	var seq_root := Node2D.new()
	seq_root.name = "BurningBulwarkSeq_%d" % Time.get_ticks_usec()
	seq_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(seq_root)

	last_shadow_vfx_telemetry = {
		"move_id": "burning_bulwark",
		"stage1_done": false,
		"stage2_done": false,
		"counter_burn_hooked": on_counter_burn.is_valid(),
		"stage3_done": false,
		"dome_duration_sec": 1.50,
	}

	# === STAGE 1 — Fast 0.20s Molten Rune Ring ===
	var rune_ring := Sprite2D.new()
	rune_ring.name = "MoltenRuneRing"
	rune_ring.texture = _make_iso_1px_ring_tex(38, 16, Color("#C82C1E"), Color("#FFF3B0"))
	rune_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rune_ring.position = c_pos + Vector2(0.0, 12.0)
	rune_ring.scale = Vector2(0.25, 0.25)
	rune_ring.z_index = 6
	seq_root.add_child(rune_ring)
	var rr_tw := rune_ring.create_tween()
	rr_tw.tween_property(rune_ring, "scale", Vector2(1.08, 1.08), 0.19).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	if AudioManager != null:
		AudioManager.play_sfx("guard_block", -0.06, -1.5)

	await tree.create_timer(0.20, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	last_shadow_vfx_telemetry["stage1_done"] = true

	# === STAGE 2 — 1.50s Blazing Ember Dome with Counter-Burn Burst Hook ===
	var s2_dur := 1.50 + s2_pad
	var dome := Sprite2D.new()
	dome.name = "BlazingEmberDome"
	dome.texture = _make_hex_dome_tex(58, Color("#C82C1E"), Color("#FF8A24"), Color("#FFF3B0"))
	dome.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dome.position = c_pos
	dome.scale = Vector2(0.60, 0.60)
	dome.z_index = 10
	seq_root.add_child(dome)
	var dm_tw := dome.create_tween()
	dm_tw.tween_property(dome, "scale", Vector2(1.08, 1.08), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	dm_tw.tween_method(func(t: float) -> void:
		if is_instance_valid(dome):
			var p_sc := 1.06 + sin(t * 20.0) * 0.04
			dome.scale = Vector2(p_sc, p_sc)
	, 0.0, maxf(0.20, s2_dur - 0.34), maxf(0.20, s2_dur - 0.34))
	dm_tw.tween_property(dome, "modulate:a", 0.0, 0.20)

	if on_counter_burn.is_valid():
		on_counter_burn.call()

	await tree.create_timer(s2_dur, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	if is_instance_valid(dome):
		dome.queue_free()
	if is_instance_valid(rune_ring):
		rune_ring.queue_free()
	last_shadow_vfx_telemetry["stage2_done"] = true

	# === STAGE 3 — Orbiting Charcoal & Magma Sparks (0.75s) ===
	var sparks := CPUParticles2D.new()
	sparks.name = "BulwarkCharcoalSparks"
	sparks.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sparks.texture = _make_pixel_ember_tex(4)
	sparks.position = c_pos
	sparks.amount = 14
	sparks.one_shot = true
	sparks.explosiveness = 0.65
	sparks.lifetime = 0.70
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 22.0
	sparks.direction = Vector2(0.0, -1.0)
	sparks.spread = 150.0
	sparks.gravity = Vector2(0.0, -24.0)
	sparks.initial_velocity_min = 12.0
	sparks.initial_velocity_max = 32.0
	var b_grad := Gradient.new()
	b_grad.colors = PackedColorArray([Color("#FFF3B0"), Color("#FF8A24"), Color("#2B1814"), Color(0.17, 0.09, 0.08, 0.0)])
	b_grad.offsets = PackedFloat32Array([0.0, 0.35, 0.78, 1.0])
	sparks.color_ramp = b_grad
	sparks.z_index = 9
	seq_root.add_child(sparks)
	sparks.emitting = true

	await tree.create_timer(0.75, true, false, true).timeout
	last_shadow_vfx_telemetry["stage3_done"] = true
	if is_instance_valid(seq_root):
		seq_root.queue_free()




## 6. Raging Bolt — Thunderclap (`thunderclap`)
static func play_thunderclap_vfx(
	target_pos: Vector2,
	is_interrupt: bool = false,
	host_arena: Node = null,
	hold_stage2_sec: float = 0.0
) -> void:
	var host := _resolve_active_battle_host(host_arena)
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var tree := host.get_tree()
	var layer := ensure_vfx_layer(host)
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return

	var t_pos := _snap(target_pos)
	var s2_pad := maxf(0.0, hold_stage2_sec)
	var seq_root := Node2D.new()
	seq_root.name = "ThunderclapSeq_%d" % Time.get_ticks_usec()
	seq_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(seq_root)

	last_shadow_vfx_telemetry = {
		"move_id": "thunderclap",
		"is_interrupt": is_interrupt,
		"stage1_done": false,
		"parry_cue_fired": false,
		"stage2_done": false,
		"stage3_done": false,
		"hit_stop_sec": 0.07,
	}

	# === STAGE 1 — Snappy 0.25s Storm-Cloud Flash + 0.15s Perfect Parry Cue ===
	var cloud := Sprite2D.new()
	cloud.name = "ThunderclapStormCloud"
	cloud.texture = _make_storm_cloud_tex()
	cloud.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cloud.position = _snap(Vector2(t_pos.x, maxf(24.0, t_pos.y - 68.0)))
	cloud.scale = Vector2(0.70, 0.70)
	cloud.z_index = 11
	seq_root.add_child(cloud)
	var cl_tw := cloud.create_tween()
	cl_tw.tween_property(cloud, "scale", Vector2(1.22, 1.12), 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

	await tree.create_timer(0.10, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	_spawn_perfect_parry_cue_reticle(layer, t_pos + Vector2(0.0, -14.0), 0.15, "gold", seq_root)
	last_shadow_vfx_telemetry["parry_cue_fired"] = true
	await tree.create_timer(0.15, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	last_shadow_vfx_telemetry["stage1_done"] = true

	# === STAGE 2 — Vertical Top-of-Screen Pixel Bolt + 0.07s Hit-Stop + 1-Frame Flash ===
	var s2_dur := 0.24 + s2_pad
	var flash_rect := ColorRect.new()
	flash_rect.name = "Thunderclap1FrameFlash"
	flash_rect.color = Color(1.0, 0.99, 0.88, 0.55)
	flash_rect.position = Vector2(-24.0, -24.0)
	flash_rect.size = Vector2(432.0, 288.0)
	flash_rect.z_index = 20
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	seq_root.add_child(flash_rect)
	var fl_tw := flash_rect.create_tween()
	fl_tw.tween_interval(0.025)
	fl_tw.tween_callback(func() -> void:
		if is_instance_valid(flash_rect):
			flash_rect.queue_free()
	)

	var bolt := _spawn_pixel_beam(
		layer,
		Vector2(t_pos.x, -16.0),
		t_pos,
		Color("#FFFCE0"),
		Color("#FFE438"),
		18.0 if is_interrupt else 15.0,
		s2_dur,
		3.0,
		0.03,
		Color("#3A68C8"),
		seq_root
	)
	if is_instance_valid(bolt):
		bolt.z_index = 12

	if is_instance_valid(host) and host.has_method("trigger_hit_stop"):
		host.call("trigger_hit_stop", 0.07)
	_apply_shadow_vfx_camera_shake(host, 3.0, Vector2(0.0, 1.0), 0.20)
	if AudioManager != null:
		AudioManager.play_sfx("hit_crit", 0.05, -0.5)

	await tree.create_timer(s2_dur, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	if is_instance_valid(bolt):
		bolt.queue_free()
	if is_instance_valid(cloud):
		cloud.queue_free()
	last_shadow_vfx_telemetry["stage2_done"] = true

	# === STAGE 3 — Static Floor Arcs (0.90s) ===
	var arc_ring := Sprite2D.new()
	arc_ring.name = "ThunderclapStaticRing"
	arc_ring.texture = _make_iso_1px_ring_tex(36, 15, Color("#FFE438"), Color("#3A68C8"))
	arc_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arc_ring.position = t_pos + Vector2(0.0, 4.0)
	arc_ring.z_index = 8
	seq_root.add_child(arc_ring)
	var ar_tw := arc_ring.create_tween()
	ar_tw.tween_property(arc_ring, "modulate:a", 0.0, 0.82)

	var static_p := CPUParticles2D.new()
	static_p.name = "ThunderclapStaticArcs"
	static_p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	static_p.texture = _build_pixel_star_5x5_texture(Color("#FFE438"))
	static_p.position = t_pos
	static_p.amount = 12
	static_p.one_shot = true
	static_p.explosiveness = 0.78
	static_p.lifetime = 0.80
	static_p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	static_p.emission_rect_extents = Vector2(28.0, 10.0)
	static_p.direction = Vector2(0.0, -1.0)
	static_p.spread = 160.0
	static_p.gravity = Vector2(0.0, 20.0)
	static_p.initial_velocity_min = 18.0
	static_p.initial_velocity_max = 44.0
	static_p.z_index = 9
	seq_root.add_child(static_p)
	static_p.emitting = true

	await tree.create_timer(0.90, true, false, true).timeout
	last_shadow_vfx_telemetry["stage3_done"] = true
	if is_instance_valid(seq_root):
		seq_root.queue_free()




# ==============================================================================
# SECTION 2: 5 PARAMETERIZED CHRONO-RIFT ARCHETYPES (`play_archetype_vfx`)
# ==============================================================================

## Parameterized 3-stage pixel VFX runner for all Chrono-Rift & Legendary signatures:
##   "cosmic_beam" | "meteor_dash" | "blade_cleave" | "aura_pillar" | "prism_starburst"
static func play_archetype_vfx(
	archetype_id: String,
	palette: Array[Color],
	caster_pos: Vector2,
	target_pos: Vector2,
	host_arena: Node = null,
	hold_stage2_sec: float = 0.0,
	include_parry_cue: bool = true
) -> void:
	var host := _resolve_active_battle_host(host_arena)
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var tree := host.get_tree()
	var layer := ensure_vfx_layer(host)
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return

	var arch := archetype_id.strip_edges().to_lower()
	var core_c: Color = palette[0] if palette.size() > 0 else Color("#FFFFFF")
	var mid_c: Color = palette[1] if palette.size() > 1 else Color("#68F4FF")
	var edge_c: Color = palette[2] if palette.size() > 2 else Color("#5B1A8C")
	var c_pos := _snap(caster_pos)
	var t_pos := _snap(target_pos)
	var s2_pad := maxf(0.0, hold_stage2_sec)

	var seq_root := Node2D.new()
	seq_root.name = "ArchetypeVFX_%s_%d" % [arch, Time.get_ticks_usec()]
	seq_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(seq_root)

	last_shadow_vfx_telemetry = {
		"archetype_id": arch,
		"stage1_done": false,
		"parry_cue_fired": false,
		"stage2_done": false,
		"stage3_done": false,
	}

	match arch:
		"crystal_avalanche":
			if is_instance_valid(seq_root):
				seq_root.queue_free()
			await play_crystal_avalanche_vfx(c_pos, t_pos, host, s2_pad)
			return

		"cosmic_beam":
			# Stage 1 (0.50s): Contracting cosmic rings + 0.15s parry cue
			var c_rings: Array[Sprite2D] = []
			for ri in range(2):
				var rsp := Sprite2D.new()
				rsp.texture = _make_iso_1px_ring_tex(28 + ri * 10, 28 + ri * 10, mid_c, core_c)
				rsp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				rsp.position = c_pos
				rsp.scale = Vector2(1.4, 1.4)
				rsp.z_index = 6
				seq_root.add_child(rsp)
				c_rings.append(rsp)
				var rtw := rsp.create_tween()
				rtw.tween_property(rsp, "scale", Vector2(0.24, 0.24), 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			await tree.create_timer(0.35, true, false, true).timeout
			if not is_instance_valid(seq_root):
				return
			if include_parry_cue:
				_spawn_perfect_parry_cue_reticle(layer, t_pos, 0.15, "crimson_violet", seq_root)
				last_shadow_vfx_telemetry["parry_cue_fired"] = true
			await tree.create_timer(0.15, true, false, true).timeout
			if not is_instance_valid(seq_root):
				return
			for rsp in c_rings:
				if is_instance_valid(rsp):
					rsp.queue_free()
			last_shadow_vfx_telemetry["stage1_done"] = true

			# Stage 2 (0.28s): Jagged cosmic beam + star detonation + 0.08s hit-stop
			var s2_d := 0.28 + s2_pad
			var bm := _spawn_pixel_beam(layer, c_pos, t_pos, core_c, mid_c, 22.0, s2_d, 1.5, 0.04, edge_c, seq_root)
			if is_instance_valid(bm):
				bm.z_index = 10
			var burst := Sprite2D.new()
			burst.texture = _make_prism_diamond_star_tex(52, core_c, mid_c, edge_c)
			burst.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			burst.position = t_pos
			burst.scale = Vector2(0.35, 0.35)
			burst.z_index = 11
			seq_root.add_child(burst)
			var btw := burst.create_tween()
			btw.tween_property(burst, "scale", Vector2(1.38, 1.38), minf(0.16, s2_d * 0.65)).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			if is_instance_valid(host) and host.has_method("trigger_hit_stop"):
				host.call("trigger_hit_stop", 0.08)
			_apply_shadow_vfx_camera_shake(host, 3.0, Vector2(1.0, 0.0), 0.22)
			if AudioManager != null:
				AudioManager.play_sfx("beam_clash", 0.0, -1.5)
			await tree.create_timer(s2_d, true, false, true).timeout
			if not is_instance_valid(seq_root):
				return
			if is_instance_valid(bm):
				bm.queue_free()
			if is_instance_valid(burst):
				burst.queue_free()
			last_shadow_vfx_telemetry["stage2_done"] = true

			# Stage 3 (0.75s): Cosmic motes burst
			var motes := CPUParticles2D.new()
			motes.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			motes.texture = _build_pixel_star_5x5_texture(mid_c)
			motes.position = t_pos
			motes.amount = 14
			motes.one_shot = true
			motes.explosiveness = 0.82
			motes.lifetime = 0.70
			motes.direction = Vector2(0.0, -1.0)
			motes.spread = 180.0
			motes.gravity = Vector2(0.0, -12.0)
			motes.initial_velocity_min = 20.0
			motes.initial_velocity_max = 52.0
			motes.z_index = 9
			seq_root.add_child(motes)
			motes.emitting = true
			await tree.create_timer(0.75, true, false, true).timeout

		"meteor_dash":
			# Stage 1 (0.45s): Momentum charge ring + 0.15s parry cue
			var m_ring := Sprite2D.new()
			m_ring.texture = _make_iso_1px_ring_tex(32, 14, mid_c, core_c)
			m_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			m_ring.position = c_pos + Vector2(0.0, 10.0)
			m_ring.scale = Vector2(1.4, 1.4)
			m_ring.z_index = 6
			seq_root.add_child(m_ring)
			var mtw := m_ring.create_tween()
			mtw.tween_property(m_ring, "scale", Vector2(0.45, 0.45), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			await tree.create_timer(0.30, true, false, true).timeout
			if not is_instance_valid(seq_root):
				return
			if include_parry_cue:
				_spawn_perfect_parry_cue_reticle(layer, t_pos, 0.15, "gold", seq_root)
				last_shadow_vfx_telemetry["parry_cue_fired"] = true
			await tree.create_timer(0.15, true, false, true).timeout
			if not is_instance_valid(seq_root):
				return
			if is_instance_valid(m_ring):
				m_ring.queue_free()
			last_shadow_vfx_telemetry["stage1_done"] = true

			# Stage 2 (0.26s): High-speed comet streak + crater shockwave + 0.08s hit-stop
			var s2_d := 0.26 + s2_pad
			var streak := _spawn_pixel_beam(layer, c_pos, t_pos, core_c, mid_c, 16.0, s2_d, 0.0, 0.04, edge_c, seq_root)
			if is_instance_valid(streak):
				streak.z_index = 10
			var crater := Sprite2D.new()
			crater.texture = _make_iso_1px_ring_tex(48, 20, edge_c, core_c)
			crater.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			crater.position = t_pos + Vector2(0.0, 10.0)
			crater.scale = Vector2(0.30, 0.30)
			crater.z_index = 11
			seq_root.add_child(crater)
			var ctw := crater.create_tween()
			ctw.tween_property(crater, "scale", Vector2(1.24, 1.24), s2_d).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			if is_instance_valid(host) and host.has_method("trigger_hit_stop"):
				host.call("trigger_hit_stop", 0.08)
			_apply_shadow_vfx_camera_shake(host, 3.0, (t_pos - c_pos).normalized(), 0.22)
			if AudioManager != null:
				AudioManager.play_sfx("hit_super_effective", 0.0, -1.0)
			await tree.create_timer(s2_d, true, false, true).timeout
			if not is_instance_valid(seq_root):
				return
			if is_instance_valid(streak):
				streak.queue_free()
			if is_instance_valid(crater):
				crater.queue_free()
			last_shadow_vfx_telemetry["stage2_done"] = true

			# Stage 3 (0.75s): Impact sparks
			var spks := CPUParticles2D.new()
			spks.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spks.texture = _make_pixel_ember_tex(4)
			spks.position = t_pos
			spks.amount = 14
			spks.one_shot = true
			spks.explosiveness = 0.88
			spks.lifetime = 0.70
			spks.direction = Vector2(0.0, -1.0)
			spks.spread = 160.0
			spks.gravity = Vector2(0.0, 56.0)
			spks.initial_velocity_min = 28.0
			spks.initial_velocity_max = 68.0
			var sg := Gradient.new()
			sg.colors = PackedColorArray([core_c, mid_c, edge_c, Color(edge_c.r, edge_c.g, edge_c.b, 0.0)])
			sg.offsets = PackedFloat32Array([0.0, 0.38, 0.78, 1.0])
			spks.color_ramp = sg
			spks.z_index = 9
			seq_root.add_child(spks)
			spks.emitting = true
			await tree.create_timer(0.75, true, false, true).timeout

		"blade_cleave":
			# Stage 1 (0.45s): Metallic glint lock + 0.15s parry cue
			var glint := Sprite2D.new()
			glint.texture = _make_pixel_star_tex(core_c, mid_c, 23)
			glint.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			glint.position = c_pos + Vector2(0.0, -10.0)
			glint.scale = Vector2(0.4, 0.4)
			glint.z_index = 8
			seq_root.add_child(glint)
			var gtw := glint.create_tween()
			gtw.tween_property(glint, "scale", Vector2(1.5, 1.5), 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			await tree.create_timer(0.30, true, false, true).timeout
			if not is_instance_valid(seq_root):
				return
			if include_parry_cue:
				_spawn_perfect_parry_cue_reticle(layer, t_pos, 0.15, "gold", seq_root)
				last_shadow_vfx_telemetry["parry_cue_fired"] = true
			await tree.create_timer(0.15, true, false, true).timeout
			if not is_instance_valid(seq_root):
				return
			if is_instance_valid(glint):
				glint.queue_free()
			last_shadow_vfx_telemetry["stage1_done"] = true

			# Stage 2 (0.26s): Oversized crossed pixel blade cleaves + 0.07s hit-stop
			var s2_d := 0.26 + s2_pad
			var sl1 := _spawn_rift_slash(layer, t_pos, -32.0, core_c, mid_c, s2_d, seq_root)
			var sl2 := _spawn_rift_slash(layer, t_pos, 32.0, core_c, edge_c, s2_d, seq_root)
			if is_instance_valid(sl1):
				sl1.z_index = 11
			if is_instance_valid(sl2):
				sl2.z_index = 11
			if is_instance_valid(host) and host.has_method("trigger_hit_stop"):
				host.call("trigger_hit_stop", 0.07)
			_apply_shadow_vfx_camera_shake(host, 3.0, Vector2(1.0, 0.4), 0.20)
			if AudioManager != null:
				AudioManager.play_sfx("hit_crit", 0.04, -1.0)
			await tree.create_timer(s2_d, true, false, true).timeout
			if not is_instance_valid(seq_root):
				return
			if is_instance_valid(sl1):
				sl1.queue_free()
			if is_instance_valid(sl2):
				sl2.queue_free()
			last_shadow_vfx_telemetry["stage2_done"] = true

			# Stage 3 (0.72s): Metallic cleave sparks
			var bsp := CPUParticles2D.new()
			bsp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			bsp.texture = _build_pixel_star_5x5_texture(mid_c)
			bsp.position = t_pos
			bsp.amount = 14
			bsp.one_shot = true
			bsp.explosiveness = 0.90
			bsp.lifetime = 0.68
			bsp.direction = Vector2(0.0, -1.0)
			bsp.spread = 170.0
			bsp.gravity = Vector2(0.0, 38.0)
			bsp.initial_velocity_min = 24.0
			bsp.initial_velocity_max = 62.0
			bsp.z_index = 9
			seq_root.add_child(bsp)
			bsp.emitting = true
			await tree.create_timer(0.72, true, false, true).timeout

		"aura_pillar":
			# Stage 1 (0.50s): Expanding rune floor circle + 0.15s parry cue
			var a_ring := Sprite2D.new()
			a_ring.texture = _make_iso_1px_ring_tex(42, 18, edge_c, mid_c)
			a_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			a_ring.position = t_pos
			a_ring.scale = Vector2(0.24, 0.24)
			a_ring.z_index = 6
			seq_root.add_child(a_ring)
			var atw := a_ring.create_tween()
			atw.tween_property(a_ring, "scale", Vector2(1.04, 1.04), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			await tree.create_timer(0.35, true, false, true).timeout
			if not is_instance_valid(seq_root):
				return
			if include_parry_cue:
				_spawn_perfect_parry_cue_reticle(layer, t_pos + Vector2(0.0, -14.0), 0.15, "gold", seq_root)
				last_shadow_vfx_telemetry["parry_cue_fired"] = true
			await tree.create_timer(0.15, true, false, true).timeout
			if not is_instance_valid(seq_root):
				return
			if is_instance_valid(a_ring):
				a_ring.queue_free()
			last_shadow_vfx_telemetry["stage1_done"] = true

			# Stage 2 (0.30s): Upward aura sky pillar + 0.07s hit-stop
			var s2_d := 0.30 + s2_pad
			var pil := _spawn_sky_pillar(layer, t_pos, [core_c, mid_c, edge_c, edge_c.darkened(0.45)], 0.07, host, s2_d, true, seq_root)
			if is_instance_valid(pil):
				pil.z_index = 10
			_apply_shadow_vfx_camera_shake(host, 3.0, Vector2(0.0, 1.0), 0.24)
			if AudioManager != null:
				AudioManager.play_sfx("hit_super_effective", 0.02, -1.0)
			await tree.create_timer(s2_d, true, false, true).timeout
			if not is_instance_valid(seq_root):
				return
			if is_instance_valid(pil):
				pil.queue_free()
			last_shadow_vfx_telemetry["stage2_done"] = true

			# Stage 3 (0.80s): Rising aura wisps
			var aw := CPUParticles2D.new()
			aw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			aw.texture = _build_pixel_star_5x5_texture(mid_c)
			aw.position = t_pos
			aw.amount = 14
			aw.one_shot = true
			aw.explosiveness = 0.45
			aw.lifetime = 0.75
			aw.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
			aw.emission_rect_extents = Vector2(26.0, 8.0)
			aw.direction = Vector2(0.0, -1.0)
			aw.spread = 22.0
			aw.gravity = Vector2(0.0, -32.0)
			aw.initial_velocity_min = 16.0
			aw.initial_velocity_max = 38.0
			aw.z_index = 9
			seq_root.add_child(aw)
			aw.emitting = true
			await tree.create_timer(0.80, true, false, true).timeout

		"tidal_surge":
			# Stage 1 (0.42s): Gathering ocean-pressure ring + optional RT parry cue
			var t_ring := Sprite2D.new()
			t_ring.texture = _make_iso_1px_ring_tex(38, 16, mid_c, core_c)
			t_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			t_ring.position = c_pos + Vector2(0.0, 10.0)
			t_ring.scale = Vector2(0.35, 0.35)
			t_ring.z_index = 6
			seq_root.add_child(t_ring)
			var ttw := t_ring.create_tween()
			ttw.tween_property(t_ring, "scale", Vector2(1.28, 1.28), 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			await tree.create_timer(0.27, true, false, true).timeout
			if not is_instance_valid(seq_root):
				return
			if include_parry_cue:
				_spawn_perfect_parry_cue_reticle(layer, t_pos, 0.15, "cyan", seq_root)
				last_shadow_vfx_telemetry["parry_cue_fired"] = true
			await tree.create_timer(0.15, true, false, true).timeout
			if not is_instance_valid(seq_root):
				return
			if is_instance_valid(t_ring):
				t_ring.queue_free()
			last_shadow_vfx_telemetry["stage1_done"] = true

			# Stage 2 (0.28s): Crashing pixel tidal torrent + origin foam crest + dual expanding splash rings + 0.07s hit-stop
			var s2_d := 0.28 + s2_pad
			var torrent := _spawn_pixel_beam(layer, c_pos, t_pos, core_c, mid_c, 24.0, s2_d, 1.2, 0.04, edge_c, seq_root)
			if is_instance_valid(torrent):
				torrent.z_index = 10
			var origin_cap := Sprite2D.new()
			var w_sheet := PixelBattleVFX.get_hd2d_element_sheet("water", mid_c)
			if w_sheet != null:
				origin_cap.texture = w_sheet
				origin_cap.hframes = 4
				origin_cap.vframes = 1
				origin_cap.frame = 0
				origin_cap.scale = Vector2(0.52, 0.52)
			else:
				origin_cap.texture = _make_iso_1px_ring_tex(28, 28, core_c, mid_c)
				origin_cap.scale = Vector2(0.75, 0.75)
			origin_cap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			origin_cap.position = c_pos
			origin_cap.z_index = 11
			seq_root.add_child(origin_cap)
			var octw := origin_cap.create_tween()
			if w_sheet != null:
				octw.tween_method(func(fr: float) -> void:
					if is_instance_valid(origin_cap):
						origin_cap.frame = clampi(int(fr), 0, 3)
				, 0.0, 3.9, s2_d)
			else:
				octw.tween_property(origin_cap, "scale", Vector2(1.15, 1.15), minf(0.14, s2_d * 0.55)).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			var splash_rings: Array[Sprite2D] = []
			for si in range(2):
				var sp_r := Sprite2D.new()
				sp_r.texture = _make_iso_1px_ring_tex(44 + si * 12, 18 + si * 6, core_c if si == 0 else mid_c, edge_c)
				sp_r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				sp_r.position = t_pos + Vector2(0.0, 8.0)
				sp_r.scale = Vector2(0.25, 0.25)
				sp_r.z_index = 11
				seq_root.add_child(sp_r)
				splash_rings.append(sp_r)
				var stw := sp_r.create_tween()
				stw.tween_property(sp_r, "scale", Vector2(1.32 + float(si) * 0.22, 1.32 + float(si) * 0.22), s2_d).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			if is_instance_valid(host) and host.has_method("trigger_hit_stop"):
				host.call("trigger_hit_stop", 0.07)
			_apply_shadow_vfx_camera_shake(host, 3.0, (t_pos - c_pos).normalized(), 0.22)
			if AudioManager != null:
				AudioManager.play_sfx("hit_super_effective", 0.02, -1.5)
			await tree.create_timer(s2_d, true, false, true).timeout
			if not is_instance_valid(seq_root):
				return
			if is_instance_valid(torrent):
				torrent.queue_free()
			if is_instance_valid(origin_cap):
				origin_cap.queue_free()
			for sp_r in splash_rings:
				if is_instance_valid(sp_r):
					sp_r.queue_free()
			last_shadow_vfx_telemetry["stage2_done"] = true

			# Stage 3 (0.72s): Crisp arcing sea-spray droplet particles
			var spray := CPUParticles2D.new()
			spray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spray.texture = _make_pixel_ember_tex(4)
			spray.position = t_pos
			spray.amount = 16
			spray.one_shot = true
			spray.explosiveness = 0.86
			spray.lifetime = 0.68
			spray.direction = Vector2(0.0, -1.0)
			spray.spread = 145.0
			spray.gravity = Vector2(0.0, 84.0)
			spray.initial_velocity_min = 26.0
			spray.initial_velocity_max = 66.0
			var wg := Gradient.new()
			wg.colors = PackedColorArray([core_c, mid_c, edge_c, Color(edge_c.r, edge_c.g, edge_c.b, 0.0)])
			wg.offsets = PackedFloat32Array([0.0, 0.36, 0.76, 1.0])
			spray.color_ramp = wg
			spray.z_index = 9
			seq_root.add_child(spray)
			spray.emitting = true
			await tree.create_timer(0.72, true, false, true).timeout

		_, "prism_starburst":
			# Stage 1 (0.55s): Rotating crystalline prism ring + 6 orbiting jewel shards + 0.15s parry cue
			var p_tint := ColorRect.new()
			p_tint.color = Color(0.04, 0.06, 0.14, 0.0)
			p_tint.position = Vector2(-24.0, -24.0)
			p_tint.size = Vector2(432.0, 288.0)
			p_tint.z_index = -10
			p_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
			p_tint.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			seq_root.add_child(p_tint)
			var pt_in := p_tint.create_tween()
			pt_in.tween_property(p_tint, "color:a", 0.28, 0.15)

			var jewel_tex := _build_pixel_star_5x5_texture(mid_c)
			var jewels: Array[Sprite2D] = []
			for ji in range(6):
				var jsp := Sprite2D.new()
				jsp.texture = jewel_tex
				jsp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				var ja := (float(ji) / 6.0) * TAU
				jsp.position = _snap(t_pos + Vector2(cos(ja) * 44.0, sin(ja) * 28.0))
				jsp.scale = Vector2(1.6, 1.6)
				jsp.modulate = core_c if (ji % 3 == 0) else (mid_c if (ji % 3 == 1) else edge_c)
				jsp.z_index = 8
				seq_root.add_child(jsp)
				jewels.append(jsp)
				var jtw := jsp.create_tween()
				jtw.tween_method(func(u: float) -> void:
					if not is_instance_valid(jsp):
						return
					var cur_a := ja + u * PI * 1.4
					var cur_r := lerpf(44.0, 6.0, u)
					jsp.position = _snap(t_pos + Vector2(cos(cur_a) * cur_r, sin(cur_a) * cur_r * 0.65))
				, 0.0, 1.0, 0.52)

			await tree.create_timer(0.40, true, false, true).timeout
			if not is_instance_valid(seq_root):
				return
			if include_parry_cue:
				_spawn_perfect_parry_cue_reticle(layer, t_pos, 0.15, "gold", seq_root)
				last_shadow_vfx_telemetry["parry_cue_fired"] = true
			await tree.create_timer(0.15, true, false, true).timeout
			if not is_instance_valid(seq_root):
				return
			for jsp in jewels:
				if is_instance_valid(jsp):
					jsp.queue_free()
			last_shadow_vfx_telemetry["stage1_done"] = true

			# Stage 2 (0.30s): Faceted Prismatic Crystal Starburst + 8 Radiating Rays + Shockwave Ring + 0.08s Hit-Stop!
			var s2_d := 0.30 + s2_pad
			var prism_core := Sprite2D.new()
			prism_core.name = "PrismStarburstCore"
			prism_core.texture = _make_prism_diamond_star_tex(74, core_c, mid_c, edge_c)
			prism_core.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			prism_core.position = t_pos
			prism_core.scale = Vector2(0.28, 0.28)
			prism_core.z_index = 12
			seq_root.add_child(prism_core)
			var pc_tw := prism_core.create_tween()
			pc_tw.set_parallel(true)
			pc_tw.tween_property(prism_core, "scale", Vector2(1.42, 1.42), minf(0.16, s2_d * 0.65)).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			pc_tw.tween_method(func(t: float) -> void:
				if is_instance_valid(prism_core):
					prism_core.rotation = floorf(t * 20.0) * 0.3927
			, 0.0, s2_d, s2_d)

			# Outer prismatic faceted ring + 6 orbiting rainbow star flares
			var prism_ring := Sprite2D.new()
			prism_ring.name = "PrismStarburstShockRing"
			prism_ring.texture = _make_iso_1px_ring_tex(58, 26, mid_c, edge_c)
			prism_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			prism_ring.position = t_pos + Vector2(0.0, 12.0)
			prism_ring.scale = Vector2(0.32, 0.32)
			prism_ring.z_index = 10
			seq_root.add_child(prism_ring)
			var pr_tw := prism_ring.create_tween()
			pr_tw.tween_property(prism_ring, "scale", Vector2(1.22, 1.22), s2_d).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

			var sub_stars: Array[Sprite2D] = []
			var ray_cols: Array[Color] = [core_c, mid_c, edge_c, Color("#FFE868"), Color("#FF88F0"), Color("#68F4FF")]
			var sub_tex := _make_pixel_star_tex(core_c, mid_c, 19)
			for si in range(6):
				var ss := Sprite2D.new()
				ss.texture = sub_tex
				ss.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				var sa := (float(si) / 6.0) * TAU + 0.3
				ss.position = t_pos
				ss.modulate = ray_cols[si % ray_cols.size()]
				ss.scale = Vector2(0.5, 0.5)
				ss.z_index = 11
				seq_root.add_child(ss)
				sub_stars.append(ss)
				var sstw := ss.create_tween()
				sstw.set_parallel(true)
				sstw.tween_property(ss, "position", _snap(t_pos + Vector2(cos(sa) * 52.0, sin(sa) * 34.0)), s2_d * 0.85).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
				sstw.tween_property(ss, "scale", Vector2(1.35, 1.35), s2_d * 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

			# Connecting prism energy lance from caster to starburst
			var p_lance := _spawn_pixel_beam(layer, c_pos, t_pos, core_c, mid_c, 12.0, s2_d, 1.0, 0.04, edge_c, seq_root)
			if is_instance_valid(p_lance):
				p_lance.z_index = 9

			if is_instance_valid(host) and host.has_method("trigger_hit_stop"):
				host.call("trigger_hit_stop", 0.08)
			_apply_shadow_vfx_camera_shake(host, 3.0, Vector2(1.0, 0.5), 0.24)
			if AudioManager != null:
				AudioManager.play_sfx("shiny_chime", 0.08, -1.5)
				AudioManager.play_sfx("hit_super_effective", 0.04, -0.5)

			await tree.create_timer(s2_d, true, false, true).timeout
			if not is_instance_valid(seq_root):
				return
			for n in [prism_core, prism_ring, p_lance]:
				if is_instance_valid(n):
					n.queue_free()
			for ss in sub_stars:
				if is_instance_valid(ss):
					ss.queue_free()
			last_shadow_vfx_telemetry["stage2_done"] = true

			# Stage 3 (0.85s): Glittering prism shards + tint fade
			if is_instance_valid(p_tint):
				var pt_out := p_tint.create_tween()
				pt_out.tween_property(p_tint, "color:a", 0.0, 0.30)
				pt_out.tween_callback(func() -> void:
					if is_instance_valid(p_tint):
						p_tint.queue_free()
				)
			var p_shards := CPUParticles2D.new()
			p_shards.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			p_shards.texture = _build_pixel_star_5x5_texture(core_c)
			p_shards.position = t_pos
			p_shards.amount = 16
			p_shards.one_shot = true
			p_shards.explosiveness = 0.85
			p_shards.lifetime = 0.80
			p_shards.direction = Vector2(0.0, -1.0)
			p_shards.spread = 180.0
			p_shards.gravity = Vector2(0.0, 26.0)
			p_shards.initial_velocity_min = 24.0
			p_shards.initial_velocity_max = 64.0
			var pg := Gradient.new()
			pg.colors = PackedColorArray([core_c, mid_c, edge_c, Color(edge_c.r, edge_c.g, edge_c.b, 0.0)])
			pg.offsets = PackedFloat32Array([0.0, 0.35, 0.75, 1.0])
			p_shards.color_ramp = pg
			p_shards.z_index = 9
			seq_root.add_child(p_shards)
			p_shards.emitting = true
			await tree.create_timer(0.85, true, false, true).timeout

	last_shadow_vfx_telemetry["stage3_done"] = true
	if is_instance_valid(seq_root):
		seq_root.queue_free()


static var last_signature_vfx_telemetry: Dictionary = {}


static func _play_signature_sfx_safe(sfx_id: String) -> void:
	if AudioManager == null:
		return
	var k := sfx_id.strip_edges().to_lower()
	if not k.is_empty() and AudioManager.has_method("get_sfx_stream") and AudioManager.get_sfx_stream(k) != null:
		AudioManager.play_sfx(k, 0.0, -1.0)
		return
	if k.contains("beam") or k.contains("cannon") or k.contains("blast") or k.contains("aeroblast"):
		AudioManager.play_sfx("beam_clash", 0.02, -2.0)
	elif k.contains("thunder") or k.contains("cleave") or k.contains("crystal"):
		AudioManager.play_sfx("hit_crit", 0.04, -1.5)
	elif k.contains("roar") or k.contains("breach") or k.contains("sacred"):
		AudioManager.play_sfx("primal_awaken", 0.0, -3.5)
	else:
		AudioManager.play_sfx("hit_super_effective", 0.02, -1.5)


static func play_signature_vfx_by_id(
	vfx_key: String,
	caster_pos: Vector2,
	target_pos: Vector2,
	host_arena: Node = null,
	hold_stage2_sec: float = 0.0
) -> Dictionary:
	## Plays any 3-stage signature VFX entry registered in res://data/signature_vfx_registry.json
	## honoring its `archetype`, `palette`, `stages` (`charge`, `travel`, `impact`), and `sfx_id`.
	var key := vfx_key.strip_edges().to_lower()
	var entry := get_signature_vfx_entry(key)
	if entry.is_empty():
		entry = get_species_signature_vfx_entry(key)
	if entry.is_empty():
		return { "ok": false, "reason": "unknown_signature_vfx", "key": key }

	var arch := str(entry.get("archetype", "prism_starburst")).strip_edges().to_lower()
	var raw_pal: Array = entry.get("palette", ["#FFBE3B", "#63E2FF", "#FFF6C4"]) as Array
	var cols: Array[Color] = resolve_signature_palette(raw_pal)
	var stages: Dictionary = entry.get("stages", {}) as Dictionary if entry.get("stages") is Dictionary else {}
	var st_charge: Dictionary = stages.get("charge", {}) as Dictionary if stages.get("charge") is Dictionary else {}
	var st_travel: Dictionary = stages.get("travel", {}) as Dictionary if stages.get("travel") is Dictionary else {}
	var st_impact: Dictionary = stages.get("impact", {}) as Dictionary if stages.get("impact") is Dictionary else {}
	var sfx_id := str(entry.get("sfx_id", ""))

	var host := _resolve_active_battle_host(host_arena)
	var afterimages: int = maxi(0, int(st_travel.get("afterimages", 0)))
	var shake_px: int = maxi(0, int(st_impact.get("shake_px", 4)))
	var charge_flash: bool = bool(st_charge.get("flash", false))

	_play_signature_sfx_safe(sfx_id)

	# Spawn nearest-neighbor charge flash & travel afterimages if configured in stages
	if is_instance_valid(host) and host.is_inside_tree():
		var layer := ensure_vfx_layer(host)
		var vfx_root := _get_vfx_root(layer)
		if is_instance_valid(vfx_root):
			var c_col: Color = cols[0] if cols.size() > 0 else Color("#FFBE3B")
			var m_col: Color = cols[1] if cols.size() > 1 else Color("#63E2FF")
			var h_col: Color = cols[2] if cols.size() > 2 else Color("#FFF6C4")
			if charge_flash:
				var fsp := Sprite2D.new()
				fsp.name = "SigChargeFlash_%d" % Time.get_ticks_usec()
				fsp.texture = _build_shiny_star_7x7_texture(h_col, c_col)
				fsp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				fsp.position = _snap(caster_pos)
				fsp.scale = Vector2(0.8, 0.8)
				fsp.z_index = 14
				vfx_root.add_child(fsp)
				var ftw := fsp.create_tween()
				ftw.tween_property(fsp, "scale", Vector2(2.6, 2.6), maxf(0.10, float(st_charge.get("duration", 0.20)))).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
				ftw.tween_callback(func() -> void:
					if is_instance_valid(fsp):
						fsp.queue_free()
				)
			if afterimages > 0:
				var ghost_tex := _build_shiny_star_7x7_texture(h_col, m_col)
				for ai in range(afterimages):
					var t_u := float(ai + 1) / float(afterimages + 1)
					var gsp := Sprite2D.new()
					gsp.name = "SigTravelAfterimage_%d" % ai
					gsp.texture = ghost_tex
					gsp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
					gsp.position = _snap(caster_pos.lerp(target_pos, t_u))
					gsp.modulate = Color(m_col.r, m_col.g, m_col.b, 0.85 - t_u * 0.35)
					gsp.scale = Vector2(1.4, 1.4)
					gsp.z_index = 11
					vfx_root.add_child(gsp)
					var gtw := gsp.create_tween()
					gtw.tween_interval(maxf(0.08, float(st_travel.get("duration", 0.20))))
					gtw.tween_property(gsp, "modulate:a", 0.0, 0.14)
					gtw.tween_callback(func() -> void:
						if is_instance_valid(gsp):
							gsp.queue_free()
					)

	await play_archetype_vfx(arch, cols, caster_pos, target_pos, host, hold_stage2_sec, true)
	if shake_px > 0 and is_instance_valid(host):
		_apply_shadow_vfx_camera_shake(host, float(shake_px), Vector2(1.0, 0.6), maxf(0.14, float(st_impact.get("duration", 0.26)) * 0.7))

	var tel := {
		"ok": true,
		"key": key,
		"archetype": arch,
		"sfx_id": sfx_id,
		"palette_count": cols.size(),
		"charge_vfx": str(st_charge.get("vfx", "")),
		"travel_vfx": str(st_travel.get("vfx", "")),
		"impact_vfx": str(st_impact.get("vfx", "")),
		"afterimages": afterimages,
		"shake_px": shake_px,
		"charge_flash": charge_flash,
	}
	last_signature_vfx_telemetry = tel
	return tel


static var last_signature_move_vfx_telemetry: Dictionary = {}


static func play_signature_move_vfx(
	move_id: String,
	attacker: Node,
	target: Node,
	camera: Node = null
) -> void:
	## 3-Stage Signature Move Runner (Charge -> Travel -> Impact + Pixel Camera Shake):
	## Works seamlessly with Node2D + Camera2D AND HD-2D ArenaBattler / BattleFighterNode + BattleCamera.
	## Loads stage timings, 3-color palette, archetype, and sfx_id from signature_vfx_registry.json.
	ensure_signature_registry_loaded()
	var key := move_id.strip_edges().to_lower()
	var entry: Dictionary = get_signature_vfx_entry(key)
	if entry.is_empty():
		push_warning("[MesozoicVFXManager] Unknown signature_move_id: %s" % move_id)
		return

	var host: Node = _resolve_enclosing_battle_host(attacker if is_instance_valid(attacker) else target, null)
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var tree: SceneTree = host.get_tree()
	if tree == null:
		return

	var stages: Dictionary = entry.get("stages", {}) as Dictionary if entry.get("stages") is Dictionary else {}
	var raw_palette: Array = entry.get("palette", ["#FFBE3B", "#63E2FF", "#FFFFFF"]) as Array
	var colors: Array[Color] = resolve_signature_palette(raw_palette)
	var judgment_resolved_type: String = ""
	if key == "judgment":
		var held_plate := MultitypeHelper.extract_held_item_id(attacker)
		colors = MultitypeHelper.resolve_judgment_palette(held_plate)
		judgment_resolved_type = MultitypeHelper.resolve_arceus_type(held_plate)
	elif attacker is ArenaBattler:
		var mv_def := MoveDatabase.get_move(key)
		if mv_def != null:
			var eff_t := (attacker as ArenaBattler).get_effective_move_type(mv_def)
			if not eff_t.is_empty() and eff_t.to_lower() != mv_def.element_type.to_lower():
				var base_c: Color = MoveDatabase.TYPE_COLORS.get(eff_t, Color("#F4A236")) as Color
				colors = [base_c, base_c.lightened(0.32), Color("#FFFFFF")]
	while colors.size() < 3:
		colors.append(Color("#FFFFFF"))

	var active_cam_2d: Camera2D = null
	if camera is Camera2D and is_instance_valid(camera):
		active_cam_2d = camera as Camera2D
	elif host.get_viewport() != null:
		active_cam_2d = host.get_viewport().get_camera_2d()

	var att_vis: Node = _resolve_visual_battler_node(attacker, host)
	var tgt_vis: Node = _resolve_visual_battler_node(target, host)
	var att_pos: Vector2 = _resolve_battler_screen_center(att_vis, host) if is_instance_valid(att_vis) else Vector2(118.0, 136.0)
	var tgt_pos: Vector2 = _resolve_battler_screen_center(tgt_vis, host) if is_instance_valid(tgt_vis) else Vector2(266.0, 118.0)

	# Delegate Necrozma's 4 bespoke 3-stage pixel-art choreographies directly so [V], [SPACE], and BattleArena stay 100% unified!
	if key in ["photon_geyser", "sunsteel_strike", "moongeist_beam", "light_that_burns_the_sky"]:
		var tgt_ground := tgt_pos + Vector2(0.0, 16.0)
		match key:
			"photon_geyser":
				await play_photon_geyser_vfx(att_pos, tgt_ground, host, 0.0)
			"sunsteel_strike":
				await play_sunsteel_strike_vfx(att_pos, tgt_pos, host, 0.0)
			"moongeist_beam":
				await play_moongeist_beam_vfx(att_pos, tgt_pos, host, 0.0)
			"light_that_burns_the_sky":
				await play_light_that_burns_the_sky_vfx(att_pos, tgt_ground, host, 0.0)
		last_signature_move_vfx_telemetry = {
			"ok": true,
			"move_id": key,
			"archetype": str(entry.get("archetype", "bespoke")),
			"bespoke": true,
			"charge_flashed": true,
			"target_flashed": true,
			"camera_shook": true,
			"sfx_id": str(entry.get("sfx_id", "")),
			"palette": colors.duplicate(),
		}
		return

	# Render pixel bursts in the VFX CanvasLayer when inside an HD-2D ArenaBattleScene so they sit cleanly above 3D!
	var burst_host: Node = host
	if host is ArenaBattleScene or ("hd2d_stage" in host and host.get("hd2d_stage") != null):
		var vfx_layer := ensure_vfx_layer(host)
		var vroot := _get_vfx_root(vfx_layer)
		if is_instance_valid(vroot):
			burst_host = vroot

	# --- STAGE 1: CHARGE ---
	var charge: Dictionary = stages.get("charge", {}) as Dictionary if stages.get("charge") is Dictionary else {}
	var charge_dur: float = maxf(0.05, float(charge.get("duration", 0.22)))
	var charge_flashed: bool = false
	if bool(charge.get("flash", false)) and is_instance_valid(attacker):
		_flash_node(att_vis if is_instance_valid(att_vis) else attacker, colors[2], minf(charge_dur, 0.16), host)
		charge_flashed = true
	_spawn_pixel_burst(att_pos, colors[0], colors[2], 6, 18.0, charge_dur, burst_host)
	await tree.create_timer(charge_dur, true, false, true).timeout
	if not is_instance_valid(host):
		return

	# --- STAGE 2: TRAVEL ---
	var travel: Dictionary = stages.get("travel", {}) as Dictionary if stages.get("travel") is Dictionary else {}
	var travel_dur: float = maxf(0.05, float(travel.get("duration", 0.20)))
	var archetype: String = str(entry.get("archetype", "cosmic_beam")).strip_edges().to_lower()
	var is_tb_sig: bool = (attacker is ArenaBattler) and (attacker as ArenaBattler).turn_based_mode
	play_archetype_vfx(archetype, colors, att_pos, tgt_pos, host, 0.0, not is_tb_sig)
	await tree.create_timer(travel_dur, true, false, true).timeout
	if not is_instance_valid(host):
		return

	# --- STAGE 3: IMPACT + SCREEN SHAKE ---
	var impact: Dictionary = stages.get("impact", {}) as Dictionary if stages.get("impact") is Dictionary else {}
	var impact_dur: float = maxf(0.05, float(impact.get("duration", 0.30)))
	var shake_px: int = int(impact.get("shake_px", 4))
	var sfx_id: String = str(entry.get("sfx_id", ""))

	if not sfx_id.is_empty():
		_play_signature_sfx_safe(sfx_id)

	var target_flashed: bool = false
	if is_instance_valid(target):
		_flash_node(tgt_vis if is_instance_valid(tgt_vis) else target, colors[2], 0.12, host)
		target_flashed = true
		_spawn_pixel_burst(tgt_pos, colors[1], colors[2], 10, 32.0, impact_dur, burst_host)

	var cam_shook: bool = false
	if is_instance_valid(active_cam_2d) and shake_px > 0:
		_shake_camera_pixel(active_cam_2d, shake_px, impact_dur)
		cam_shook = true
	if shake_px > 0 and is_instance_valid(host) and ("hd2d_stage" in host and host.get("hd2d_stage") != null):
		_apply_shadow_vfx_camera_shake(host, float(shake_px), Vector2(1.0, 0.6), impact_dur)
		cam_shook = true
	elif camera != null and is_instance_valid(camera) and camera.has_method("add_shake") and shake_px > 0:
		camera.call("add_shake", clampf(float(shake_px) * 0.045, 0.06, 0.40), impact_dur)
		cam_shook = true

	await tree.create_timer(impact_dur, true, false, true).timeout

	last_signature_move_vfx_telemetry = {
		"ok": true,
		"move_id": key,
		"archetype": archetype,
		"charge_flashed": charge_flashed,
		"target_flashed": target_flashed,
		"charge_burst_count": 6,
		"impact_burst_count": 10 if is_instance_valid(target) else 0,
		"camera_shook": cam_shook,
		"shake_px": shake_px,
		"sfx_id": sfx_id,
		"palette": colors.duplicate(),
		"arceus_type": judgment_resolved_type,
	}


static func _flash_node(node: Node, flash_color: Color, duration: float, host_arena: Node = null) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	var dur := maxf(0.02, duration)
	var sm := _resolve_battler_shiny_material(node)
	if is_instance_valid(sm):
		var tw_host: Node = host_arena if is_instance_valid(host_arena) and host_arena.is_inside_tree() else node
		sm.set_shader_parameter("shiny_flash", 0.85)
		var stw := tw_host.create_tween()
		stw.tween_method(func(v: float) -> void:
			if is_instance_valid(sm):
				sm.set_shader_parameter("shiny_flash", v)
		, 0.85, 0.0, dur)
	if node is CanvasItem:
		var ci := node as CanvasItem
		var orig_mod: Color = ci.modulate
		ci.modulate = flash_color
		var tw := ci.create_tween()
		tw.tween_property(ci, "modulate", orig_mod, dur)


static func _spawn_pixel_burst(
	origin: Vector2,
	outer_col: Color,
	core_col: Color,
	count: int,
	radius: float,
	duration: float,
	host_scene: Node = null
) -> void:
	var target_parent: Node = host_scene
	if not is_instance_valid(target_parent) or not target_parent.is_inside_tree():
		var ml := Engine.get_main_loop()
		if ml is SceneTree and is_instance_valid((ml as SceneTree).current_scene):
			target_parent = (ml as SceneTree).current_scene
		else:
			return
	var dur: float = maxf(0.04, duration)
	for i in range(maxi(1, count)):
		var p := Polygon2D.new()
		p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		p.z_index = 30
		p.global_position = origin.round()
		p.color = core_col if i % 2 == 0 else outer_col
		p.polygon = PackedVector2Array([
			Vector2(-2, -2), Vector2(2, -2), Vector2(2, 2), Vector2(-2, 2)
		])
		target_parent.add_child(p)

		var angle: float = (TAU / float(maxi(1, count))) * float(i)
		var dest: Vector2 = (origin + Vector2(cos(angle), sin(angle)) * radius).round()
		var tw := p.create_tween()
		tw.tween_property(p, "global_position", dest, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(p, "scale", Vector2.ZERO, dur)
		tw.finished.connect(p.queue_free)


static func _shake_camera_pixel(cam: Camera2D, intensity_px: int, duration: float) -> void:
	if not is_instance_valid(cam) or not cam.is_inside_tree():
		return
	if TrainerSettings != null and not TrainerSettings.screen_shake_enabled:
		return
	var host := _resolve_active_battle_host()
	if is_instance_valid(host) and host.get("battle_camera") == cam and host.has_method("add_camera_shake"):
		host.call("add_camera_shake", float(intensity_px), duration)
		return
	var orig_offset: Vector2 = cam.get_meta("pixel_shake_base", cam.offset)
	var previous := cam.get_meta("pixel_shake_tween", null) as Tween if cam.has_meta("pixel_shake_tween") else null
	if previous != null:
		previous.kill()
	cam.set_meta("pixel_shake_base", orig_offset)
	var steps: int = maxi(4, int(duration / 0.04))
	var step_time: float = maxf(0.01, duration / float(steps))

	var tw := cam.create_tween()
	cam.set_meta("pixel_shake_tween", tw)
	for i in range(steps):
		var decay: float = 1.0 - (float(i) / float(steps))
		var mag: int = maxi(1, int(round(float(intensity_px) * decay)))
		var jitter := Vector2(randi_range(-mag, mag), randi_range(-mag, mag))
		tw.tween_property(cam, "offset", orig_offset + jitter, step_time)
	tw.tween_property(cam, "offset", orig_offset, 0.03)
	tw.tween_callback(func() -> void:
		cam.remove_meta("pixel_shake_base")
		cam.remove_meta("pixel_shake_tween")
	)


# ==============================================================================
# RIFT-CAPACITOR SKY-BREACH 3-STAGE PIXEL VFX (ACT 3 CLIMAX -> FRACTURED_SKY)
# Strictly TEXTURE_FILTER_NEAREST | 2D & HD-2D 3D Compatible | Zero Transient Leaks
# ==============================================================================

const PERSISTENT_SKY_TEAR_LAYER_NAME := "RiftSkyTearPersistentLayer"
const PERSISTENT_SKY_TEAR_NODE_NAME := "RiftCapacitorSkyTear"


static func _play_rift_sfx(cue_id: String) -> void:
	if AudioManager == null:
		return
	var k := cue_id.strip_edges().to_lower()
	match k:
		"rift_capacitor_overload":
			AudioManager.play_sfx("sfx_shrine_awaken", 0.0, -2.5)
			AudioManager.play_sfx("intensity_stinger", 0.05, -4.5)
		"rift_sky_shatter":
			AudioManager.play_sfx("beam_clash", 0.0, -1.5)
			AudioManager.play_sfx("hit_crit", -0.08, -2.5)
		_:
			AudioManager.play_sfx(k, 0.0, -2.5)


static func _build_rift_ember_gradient() -> Gradient:
	var g := Gradient.new()
	g.colors = PackedColorArray([
		Color("#FFF6C4"),
		Color("#FFBE3B"),
		Color("#E040FB"),
		Color(0.106, 0.043, 0.180, 0.0), # #1B0B2E fading out cleanly
	])
	g.offsets = PackedFloat32Array([0.0, 0.28, 0.70, 1.0])
	return g


static func _build_pixel_ring_outline_texture(radius_px: int, col: Color) -> ImageTexture:
	var r := clampi(radius_px, 6, 64)
	var dim := r * 2 + 4
	var img := Image.create(dim, dim, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := float(dim) * 0.5
	var hi := Color("#FFF6C4")
	for y in range(dim):
		for x in range(dim):
			var d := Vector2(float(x) + 0.5 - cx, float(y) + 0.5 - cx).length()
			var diff := absf(d - float(r))
			if diff <= 0.75:
				img.set_pixel(x, y, hi if ((x + y) % 5 == 0) else col)
			elif diff <= 1.35:
				img.set_pixel(x, y, Color(col.r, col.g, col.b, 0.72))
	return ImageTexture.create_from_image(img)


static func _spawn_contracting_pixel_ring(parent: Node2D, center: Vector2, start_radius: float, col: Color, duration: float) -> void:
	if not is_instance_valid(parent):
		return
	var r_px := clampi(int(roundf(start_radius)), 10, 56)
	var sp := Sprite2D.new()
	sp.name = "RiftOverloadRing"
	sp.texture = _build_pixel_ring_outline_texture(r_px, col)
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.position = _snap(center)
	sp.scale = Vector2.ONE
	parent.add_child(sp)
	var tw := sp.create_tween()
	tw.set_parallel(true)
	tw.tween_property(sp, "scale", Vector2(0.12, 0.12), maxf(0.05, duration)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(sp, "modulate:a", 0.0, maxf(0.05, duration)).set_delay(duration * 0.65)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(sp):
			sp.queue_free()
	)


static func _spawn_jagged_pixel_arc(parent: Node2D, from_pos: Vector2, to_pos: Vector2, col: Color, duration: float) -> void:
	if not is_instance_valid(parent):
		return
	var a := _snap(from_pos)
	var b := _snap(to_pos)
	var min_x := mini(int(a.x), int(b.x)) - 6
	var max_x := maxi(int(a.x), int(b.x)) + 6
	var min_y := mini(int(a.y), int(b.y)) - 6
	var max_y := maxi(int(a.y), int(b.y)) + 6
	var w := clampi(max_x - min_x + 1, 8, 96)
	var h := clampi(max_y - min_y + 1, 8, 96)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := Color("#FFF6C4")
	var segs := 4
	var pts: Array[Vector2i] = []
	for si in range(segs + 1):
		var t := float(si) / float(segs)
		var px := int(roundf(lerpf(a.x, b.x, t))) - min_x
		var py := int(roundf(lerpf(a.y, b.y, t))) - min_y
		if si > 0 and si < segs:
			px += randi_range(-3, 3)
			py += randi_range(-2, 2)
		pts.append(Vector2i(clampi(px, 1, w - 2), clampi(py, 1, h - 2)))
	for i in range(pts.size() - 1):
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var steps := maxi(1, maxi(absi(p1.x - p0.x), absi(p1.y - p0.y)))
		for s in range(steps + 1):
			var ft := float(s) / float(steps)
			var ix := clampi(int(roundf(lerpf(float(p0.x), float(p1.x), ft))), 1, w - 2)
			var iy := clampi(int(roundf(lerpf(float(p0.y), float(p1.y), ft))), 1, h - 2)
			img.set_pixel(ix, iy, hi)
			img.set_pixel(ix - 1, iy, col)
			img.set_pixel(ix + 1, iy, col)
	var sp := Sprite2D.new()
	sp.name = "RiftJaggedArc"
	sp.texture = ImageTexture.create_from_image(img)
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.centered = false
	sp.position = Vector2(float(min_x), float(min_y))
	parent.add_child(sp)
	var tw := sp.create_tween()
	tw.tween_interval(maxf(0.03, duration))
	tw.tween_callback(func() -> void:
		if is_instance_valid(sp):
			sp.queue_free()
	)


static func _create_vertical_pixel_beam(origin_pos: Vector2, sky_pos: Vector2) -> Node2D:
	var root := Node2D.new()
	root.name = "RiftVerticalPixelBeam"
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var bot_y := maxf(origin_pos.y, sky_pos.y)
	var top_y := minf(origin_pos.y, sky_pos.y)
	var bh := clampi(int(roundf(bot_y - top_y)), 24, 240)
	var bw := 32
	var img := Image.create(bw, bh, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var void_c := Color("#1B0B2E")
	var vio_c := Color("#E040FB")
	var cyan_c := Color("#63E2FF")
	var gold_c := Color("#FFBE3B")
	var core_c := Color("#FFF6C4")
	var mid_x := 16

	for y in range(bh):
		var jag := int(roundf(sin(float(y) * 0.42) * 2.2 + cos(float(y) * 0.91) * 1.4))
		var half_w := 9 + (1 if (y % 5 == 0) else 0)
		for dx in range(-half_w - 2, half_w + 3):
			var px := clampi(mid_x + dx + (jag if absi(dx) >= 6 else 0), 0, bw - 1)
			var adx := absi(dx)
			if adx <= 3:
				img.set_pixel(px, y, core_c)
			elif adx <= 5:
				img.set_pixel(px, y, gold_c)
			elif adx <= 8:
				img.set_pixel(px, y, vio_c)
			elif adx == 9 and ((y + dx) % 3 == 0):
				img.set_pixel(px, y, cyan_c)
			elif adx <= 10:
				img.set_pixel(px, y, void_c)

	var sp := Sprite2D.new()
	sp.texture = ImageTexture.create_from_image(img)
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.centered = true
	sp.position = Vector2(0.0, -float(bh) * 0.5)
	root.add_child(sp)
	root.position = _snap(Vector2(origin_pos.x, bot_y))
	return root


static func _create_jagged_sky_tear(sky_pos: Vector2) -> Node2D:
	var tear_root := Node2D.new()
	tear_root.name = PERSISTENT_SKY_TEAR_NODE_NAME
	tear_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tear_root.position = _snap(sky_pos)
	tear_root.z_index = 42

	var w := 64
	var h := 32
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var void_c := Color("#1B0B2E")
	var vio_c := Color("#E040FB")
	var cyan_c := Color("#63E2FF")
	var gold_c := Color("#FFBE3B")
	var core_c := Color("#FFF6C4")
	var cx := 31.5
	var cy := 15.5
	for y in range(h):
		for x in range(w):
			var nx := absf(float(x) - cx) / 28.0
			var ny := absf(float(y) - cy) / 13.0
			var jag := sin(float(x) * 0.72) * 0.14 + cos(float(y) * 1.15) * 0.11
			var d := nx * 0.78 + ny * 1.12 + jag
			if d < 0.30:
				img.set_pixel(x, y, void_c)
			elif d < 0.48:
				img.set_pixel(x, y, core_c if ((x + y) % 3 == 0) else vio_c)
			elif d < 0.68:
				img.set_pixel(x, y, gold_c if (y < 16) else vio_c)
			elif d < 0.84:
				img.set_pixel(x, y, cyan_c if ((x * 2 + y) % 5 == 0) else vio_c)
			elif d < 0.94:
				img.set_pixel(x, y, void_c)

	var sp := Sprite2D.new()
	sp.name = "SkyTearSprite"
	sp.texture = ImageTexture.create_from_image(img)
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tear_root.add_child(sp)
	return tear_root


static func _shake_camera_pixels(camera: Node, px_amp: int, duration: float) -> void:
	if not is_instance_valid(camera) or not camera.is_inside_tree():
		return
	if TrainerSettings != null and not TrainerSettings.screen_shake_enabled:
		return
	if camera is Camera2D:
		_shake_camera_pixel(camera as Camera2D, px_amp, duration)
		return
	if camera is BattleCamera:
		(camera as BattleCamera).trigger_micro_shake(float(px_amp) * 0.038, duration)
		return
	var steps := maxi(4, int(roundf(duration / 0.04)))
	var step_dt := duration / float(steps)
	if camera is Camera3D:
		var cam3 := camera as Camera3D
		var orig_h := cam3.h_offset
		var orig_v := cam3.v_offset
		var amp3 := float(px_amp) * 0.038
		var tw3 := cam3.create_tween()
		for si in range(steps):
			var decay3 := 1.0 - (float(si) / float(steps))
			var dv := randf_range(-amp3, amp3) * decay3
			var dh := randf_range(-amp3 * 0.45, amp3 * 0.45) * decay3
			tw3.tween_property(cam3, "v_offset", orig_v + dv, step_dt)
			tw3.parallel().tween_property(cam3, "h_offset", orig_h + dh, step_dt)
		tw3.tween_property(cam3, "v_offset", orig_v, 0.03)
		tw3.parallel().tween_property(cam3, "h_offset", orig_h, 0.03)


static func clear_persistent_sky_tear(host: Node) -> void:
	if not is_instance_valid(host):
		return
	var p_layer := host.get_node_or_null(PERSISTENT_SKY_TEAR_LAYER_NAME)
	if is_instance_valid(p_layer):
		p_layer.queue_free()
	var direct_tear := host.get_node_or_null(PERSISTENT_SKY_TEAR_NODE_NAME)
	if is_instance_valid(direct_tear):
		direct_tear.queue_free()


static func play_rift_capacitor_sky_breach(
	capacitor_node: Node,
	sky_anchor_pos: Vector2,
	camera: Node = null,
	host: Node = null,
	hold_stage2_sec: float = 0.0
) -> Node2D:
	## 3-Stage Nearest-Neighbor Rift-Capacitor Sky-Breach Cutscene VFX:
	##   Stage 1 (1.10s): Core Overload — 4 contracting violet/amber pixel rings, pylon jitter, jagged cyan arcs
	##   Stage 2 (0.65s): Sky-Breach Beam & Tear — 2-frame #FFF6C4 flash + 0.08s hit-stop, multi-band vertical beam, camera rumble, popping jagged sky tear
	##   Stage 3 (1.40s): Shattered Sky Aftermath — cosmic embers (#FFF6C4->#FFBE3B->#E040FB->#1B0B2E), capacitor.set_shattered_state(true), clean transient cleanup
	##   Returns the persistent sky_tear Node2D (intentionally stays until fractured_sky >= 4!).
	if not is_instance_valid(capacitor_node) or not capacitor_node.is_inside_tree():
		return null
	var tree := capacitor_node.get_tree()
	var vfx_host := host if is_instance_valid(host) else _resolve_vfx_host_from_node(capacitor_node, null)
	if not is_instance_valid(vfx_host):
		vfx_host = capacitor_node.get_parent()
	if not is_instance_valid(vfx_host):
		return null

	var is_2d_cap := capacitor_node is Node2D
	var cap_pos := Vector2(192.0, 140.0)
	var vfx_parent: Node = null
	var tear_parent: Node = null

	if is_2d_cap:
		cap_pos = (capacitor_node as Node2D).global_position
		vfx_parent = capacitor_node.get_parent()
		tear_parent = capacitor_node.get_parent()
		# Convert global coordinates to vfx_parent local space cleanly if parent is offset
		if vfx_parent is Node2D:
			cap_pos = (vfx_parent as Node2D).to_local(cap_pos)
			sky_anchor_pos = (vfx_parent as Node2D).to_local(sky_anchor_pos)
	else:
		# HD-2D 3D RiftCapacitorProp: project 3D core into 384x240 logical screen space!
		var layer := ensure_vfx_layer(vfx_host)
		vfx_parent = _get_vfx_root(layer)
		if camera is Camera3D and is_instance_valid(camera) and capacitor_node is Node3D:
			var cam3 := camera as Camera3D
			var vp_sz := vfx_host.get_viewport().get_visible_rect().size
			var sx := 384.0 / maxf(1.0, vp_sz.x)
			var sy := 240.0 / maxf(1.0, vp_sz.y)
			var raw_p := cam3.unproject_position((capacitor_node as Node3D).global_position + Vector3(0.0, 2.2, 0.0))
			cap_pos = Vector2(raw_p.x * sx, raw_p.y * sy)
		var p_layer := vfx_host.get_node_or_null(PERSISTENT_SKY_TEAR_LAYER_NAME) as CanvasLayer
		if not is_instance_valid(p_layer):
			p_layer = CanvasLayer.new()
			p_layer.name = PERSISTENT_SKY_TEAR_LAYER_NAME
			p_layer.layer = 44
			vfx_host.add_child(p_layer)
		tear_parent = p_layer

	if not is_instance_valid(vfx_parent) or not is_instance_valid(tear_parent):
		return null

	last_shadow_vfx_telemetry = {
		"vfx_id": "rift_capacitor_sky_breach",
		"stage1_done": false,
		"stage2_done": false,
		"stage3_done": false,
	}

	# --- STAGE 1: CORE OVERLOAD (~1.10s) ---
	var arcs_container := Node2D.new()
	arcs_container.name = "RiftCapacitorOverloadSeq_%d" % Time.get_ticks_usec()
	arcs_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arcs_container.z_index = 40
	vfx_parent.add_child(arcs_container)

	_play_rift_sfx("rift_capacitor_overload")
	var orig_pos_2d := (capacitor_node as Node2D).position if is_2d_cap else Vector2.ZERO
	var orig_pos_3d := (capacitor_node as Node3D).position if (capacitor_node is Node3D) else Vector3.ZERO
	if capacitor_node.has_method("set_capacitor_state") and not is_2d_cap:
		capacitor_node.call("set_capacitor_state", 1) # OVERLOADING

	for i in range(4):
		var ring_col := Color("#E040FB") if (i % 2 == 0) else Color("#FFBE3B")
		_spawn_contracting_pixel_ring(arcs_container, cap_pos, 48.0 - float(i) * 6.0, ring_col, 0.35)
		for _step in range(4):
			if not is_instance_valid(capacitor_node):
				break
			if is_2d_cap:
				(capacitor_node as Node2D).position = orig_pos_2d + Vector2(float(randi_range(-1, 1)), float(randi_range(-1, 1)))
			elif capacitor_node is Node3D:
				(capacitor_node as Node3D).position = orig_pos_3d + Vector3(float(randi_range(-1, 1)) * 0.05, 0.0, float(randi_range(-1, 1)) * 0.05)
			_spawn_jagged_pixel_arc(
				arcs_container,
				cap_pos + Vector2(float(randi_range(-16, 16)), -8.0),
				cap_pos + Vector2(0.0, -24.0),
				Color("#63E2FF"),
				0.06
			)
			await tree.create_timer(0.065, true, false, true).timeout

	if is_instance_valid(capacitor_node):
		if is_2d_cap:
			(capacitor_node as Node2D).position = orig_pos_2d
		elif capacitor_node is Node3D:
			(capacitor_node as Node3D).position = orig_pos_3d
	last_shadow_vfx_telemetry["stage1_done"] = true

	# --- STAGE 2: SKY-BREACH BEAM & TEAR (0.65s) ---
	var flash_layer := CanvasLayer.new()
	flash_layer.name = "RiftBreachFlashLayer"
	flash_layer.layer = 95
	var flash_rect := ColorRect.new()
	flash_rect.color = Color("#FFF6C4", 0.85)
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_layer.add_child(flash_rect)
	tree.root.add_child(flash_layer)

	_play_rift_sfx("rift_sky_shatter")
	await tree.create_timer(0.08, true, false, true).timeout
	if is_instance_valid(flash_layer):
		flash_layer.queue_free()

	if not is_instance_valid(arcs_container):
		return null

	if capacitor_node.has_method("set_capacitor_state") and not is_2d_cap:
		capacitor_node.call("set_capacitor_state", 2) # SKY_BREACH

	var beam := _create_vertical_pixel_beam(cap_pos + Vector2(0.0, -16.0), sky_anchor_pos)
	arcs_container.add_child(beam)

	if is_instance_valid(camera):
		_shake_camera_pixels(camera, 4, 0.55)

	# Clear any older sky tear before spawning the fresh breach tear
	var prev_tear := tear_parent.get_node_or_null(PERSISTENT_SKY_TEAR_NODE_NAME)
	if is_instance_valid(prev_tear):
		prev_tear.queue_free()

	var sky_tear := _create_jagged_sky_tear(sky_anchor_pos)
	sky_tear.scale = Vector2(0.1, 0.1)
	tear_parent.add_child(sky_tear)

	var tear_tw := sky_tear.create_tween()
	tear_tw.tween_property(sky_tear, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tear_tw.finished

	if hold_stage2_sec > 0.0:
		await tree.create_timer(hold_stage2_sec, true, false, true).timeout

	if is_instance_valid(beam):
		var beam_out := beam.create_tween()
		beam_out.tween_interval(0.05)
		beam_out.tween_property(beam, "scale:x", 0.0, 0.25)
		await beam_out.finished
	last_shadow_vfx_telemetry["stage2_done"] = true

	# --- STAGE 3: SHATTERED SKY AFTERMATH (1.40s) ---
	var embers := CPUParticles2D.new()
	embers.name = "RiftShatterEmbers"
	embers.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	embers.position = _snap(cap_pos + Vector2(0.0, -12.0))
	embers.one_shot = true
	embers.explosiveness = 0.85
	embers.amount = 18
	embers.lifetime = 1.25
	embers.direction = Vector2(0.0, -1.0)
	embers.spread = 65.0
	embers.initial_velocity_min = 45.0
	embers.initial_velocity_max = 110.0
	embers.gravity = Vector2(0.0, 140.0)
	embers.scale_amount_min = 2.0
	embers.scale_amount_max = 3.0
	embers.color_ramp = _build_rift_ember_gradient()
	embers.z_index = 41
	vfx_parent.add_child(embers)
	embers.emitting = true

	if is_instance_valid(capacitor_node) and capacitor_node.has_method("set_shattered_state"):
		capacitor_node.call("set_shattered_state", true)

	await tree.create_timer(1.40, true, false, true).timeout
	if is_instance_valid(arcs_container):
		arcs_container.queue_free()
	if is_instance_valid(embers):
		embers.queue_free()
	last_shadow_vfx_telemetry["stage3_done"] = true
	# Note: sky_tear intentionally remains in the scene until fractured_sky >= 4!
	return sky_tear if is_instance_valid(sky_tear) else null


# ==============================================================================
# GEN 5 IN-BATTLE SHINY ENTRY SPARKLE VFX & CRYSTALLINE CHIME SFX
# Strictly TEXTURE_FILTER_NEAREST | Works on 2D Node2D & HD-2D BattleFighterNode
# ==============================================================================

const SHINY_CHIME_OGG_PATH := "res://assets/audio/sfx/shiny_sparkle_chime.ogg"
const SHINY_CHIME_PACKAGED_PATHS: PackedStringArray = [
	"res://assets/audio/sfx/shiny_sparkle_chime.wav",
	"res://assets/audio/sfx/shiny_sparkle_chime.ogg",
	"res://assets/audio/sfx/shiny_sparkle_chime.mp3",
]
const SHINY_CHIME_FILENAMES: PackedStringArray = [
	"shiny_sparkle_chime.ogg",
	"shiny_sparkle_chime.mp3",
	"shiny_sparkle_chime.wav",
]

static var _shiny_star_7x7_cache: Dictionary = {}
static var _cached_shiny_chime_stream: AudioStream = null
static var _cached_shiny_chime_source: String = ""
static var _cached_shiny_chime_path: String = ""
static var _cached_procedural_shiny_wav: AudioStreamWAV = null
static var last_shiny_vfx_telemetry: Dictionary = {}
static var last_shiny_chime_telemetry: Dictionary = {}


static func _build_shiny_star_7x7_texture(core_col: Color, rim_col: Color) -> ImageTexture:
	var key := "%s|%s" % [core_col.to_html(false), rim_col.to_html(false)]
	if _shiny_star_7x7_cache.has(key):
		return _shiny_star_7x7_cache[key] as ImageTexture
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rim_pixels: Array[Vector2i] = [
		Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 5), Vector2i(3, 6),
		Vector2i(0, 3), Vector2i(1, 3), Vector2i(5, 3), Vector2i(6, 3),
		Vector2i(2, 2), Vector2i(4, 2), Vector2i(2, 4), Vector2i(4, 4),
	]
	var core_pixels: Array[Vector2i] = [
		Vector2i(3, 2), Vector2i(3, 3), Vector2i(3, 4),
		Vector2i(2, 3), Vector2i(4, 3),
	]
	for p in rim_pixels:
		img.set_pixelv(p, rim_col)
	for p in core_pixels:
		img.set_pixelv(p, core_col)
	var tex := ImageTexture.create_from_image(img)
	_shiny_star_7x7_cache[key] = tex
	return tex


static func _resolve_shiny_audio_host(host: Node) -> Node:
	if is_instance_valid(host) and host.is_inside_tree():
		return host
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var st := ml as SceneTree
		if is_instance_valid(st.current_scene):
			return st.current_scene
		return st.root
	return null


static func _load_external_audio_stream(full_path: String) -> AudioStream:
	if full_path.is_empty() or not FileAccess.file_exists(full_path):
		return null
	var ext := full_path.get_extension().to_lower()
	if ext == "ogg":
		var ogg: AudioStreamOggVorbis = AudioStreamOggVorbis.load_from_file(full_path)
		if ogg != null:
			ogg.loop = false
			return ogg
	elif ext == "mp3":
		var raw_bytes: PackedByteArray = FileAccess.get_file_as_bytes(full_path)
		if not raw_bytes.is_empty():
			var mp3 := AudioStreamMP3.new()
			mp3.data = raw_bytes
			mp3.loop = false
			return mp3
	elif ext == "wav":
		if ClassDB.class_has_method(&"AudioStreamWAV", &"load_from_file"):
			var wav: AudioStreamWAV = AudioStreamWAV.load_from_file(full_path)
			if wav != null:
				wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
				return wav
	return null


static func build_procedural_shiny_chime_wav() -> AudioStreamWAV:
	## Synthesizes and caches a crisp 4-note rising crystalline arpeggio (C6 -> E6 -> G6 -> C7)
	## at 22050 Hz, 16-bit PCM AudioStreamWAV so shiny chimes NEVER error or drop audio.
	if _cached_procedural_shiny_wav != null:
		return _cached_procedural_shiny_wav
	var mix_rate: int = 22050
	var freqs: PackedFloat32Array = PackedFloat32Array([1046.50, 1318.51, 1567.98, 2093.00])
	var note_durs: PackedFloat32Array = PackedFloat32Array([0.085, 0.085, 0.085, 0.240])
	var total_samples: int = 0
	for nd in note_durs:
		total_samples += int(roundf(nd * float(mix_rate)))
	var pcm := PackedByteArray()
	pcm.resize(total_samples * 2)
	var write_idx: int = 0
	for ni in range(freqs.size()):
		var freq: float = freqs[ni]
		var n_frames: int = int(roundf(note_durs[ni] * float(mix_rate)))
		var phase: float = 0.0
		var inc: float = freq / float(mix_rate)
		for fi in range(n_frames):
			var t_norm: float = float(fi) / float(maxi(1, n_frames))
			var env: float = minf(1.0, float(fi) / 80.0) * pow(1.0 - t_norm, 1.35)
			var sq: float = 1.0 if phase < 0.5 else -1.0
			var tri: float = 4.0 * absf(phase - 0.5) - 1.0
			var over: float = sin(phase * TAU * 2.0) * 0.18
			var s: float = clampf((sq * 0.45 + tri * 0.55 + over) * env * 0.42, -0.98, 0.98)
			var sample_i16: int = clampi(int(roundf(s * 32767.0)), -32768, 32767)
			pcm.encode_s16(write_idx, sample_i16)
			write_idx += 2
			phase = fmod(phase + inc, 1.0)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = pcm
	_cached_procedural_shiny_wav = wav
	return wav


static func _get_external_custom_sfx_dirs() -> PackedStringArray:
	var dirs: PackedStringArray = []
	var exe_dir: String = OS.get_executable_path().get_base_dir()
	if not exe_dir.is_empty():
		dirs.append(exe_dir.path_join("custom_sfx"))
	var user_dir: String = ProjectSettings.globalize_path("user://custom_sfx")
	if not user_dir.is_empty() and not dirs.has(user_dir):
		dirs.append(user_dir)
	return dirs


static func _resolve_shiny_chime_stream(force_reload: bool = false) -> AudioStream:
	if _cached_shiny_chime_stream != null and not force_reload:
		return _cached_shiny_chime_stream

	# Priority 1A: AssetSyncManager runtime override (user://custom_sfx/ or <exe_dir>/custom_sfx/)
	var main_loop := Engine.get_main_loop()
	if main_loop is SceneTree:
		var sync_mgr: Node = (main_loop as SceneTree).root.get_node_or_null("AssetSyncManager")
		if is_instance_valid(sync_mgr) and sync_mgr.has_method("get_runtime_shiny_chime_override_path"):
			var sync_override_p: String = str(sync_mgr.call("get_runtime_shiny_chime_override_path"))
			if not sync_override_p.is_empty() and FileAccess.file_exists(sync_override_p):
				var sync_stream := _load_external_audio_stream(sync_override_p)
				if sync_stream != null:
					_cached_shiny_chime_stream = sync_stream
					_cached_shiny_chime_source = "external_override"
					_cached_shiny_chime_path = sync_override_p
					return _cached_shiny_chime_stream

	# Priority 1B: Direct External Runtime Override (<exe_dir>/custom_sfx/ and user://custom_sfx/)
	for dir_path in _get_external_custom_sfx_dirs():
		if not DirAccess.dir_exists_absolute(dir_path):
			continue
		for fname in SHINY_CHIME_FILENAMES:
			var full_p: String = dir_path.path_join(fname)
			if FileAccess.file_exists(full_p):
				var ext_stream := _load_external_audio_stream(full_p)
				if ext_stream != null:
					_cached_shiny_chime_stream = ext_stream
					_cached_shiny_chime_source = "external_override"
					_cached_shiny_chime_path = full_p
					return _cached_shiny_chime_stream

	# Priority 2: Packaged Official Project Asset (res://assets/audio/sfx/shiny_sparkle_chime.{ogg,wav,mp3})
	for res_p in SHINY_CHIME_PACKAGED_PATHS:
		if ResourceLoader.exists(res_p):
			var pkg_stream := ResourceLoader.load(res_p) as AudioStream
			if pkg_stream != null:
				if pkg_stream is AudioStreamOggVorbis:
					(pkg_stream as AudioStreamOggVorbis).loop = false
				elif pkg_stream is AudioStreamMP3:
					(pkg_stream as AudioStreamMP3).loop = false
				elif pkg_stream is AudioStreamWAV:
					(pkg_stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED
				_cached_shiny_chime_stream = pkg_stream
				_cached_shiny_chime_source = "packaged_asset"
				_cached_shiny_chime_path = res_p
				return _cached_shiny_chime_stream

	# Priority 3: Cached Procedural Fallback (C6 -> E6 -> G6 -> C7, 22050 Hz 16-bit PCM WAV)
	_cached_shiny_chime_stream = build_procedural_shiny_chime_wav()
	_cached_shiny_chime_source = "procedural_fallback"
	_cached_shiny_chime_path = "procedural://C6-E6-G6-C7@22050Hz"
	return _cached_shiny_chime_stream


static func reload_shiny_chime_sfx() -> AudioStream:
	## Clears the cached shiny chime stream and reloads from external custom_sfx -> packaged -> procedural.
	_cached_shiny_chime_stream = null
	_cached_shiny_chime_source = ""
	_cached_shiny_chime_path = ""
	return _resolve_shiny_chime_stream(true)


static func play_shiny_chime_sfx(volume_db_or_host: Variant = 0.0, host: Node = null) -> AudioStreamPlayer:
	## Plays the resolved shiny sparkle chime at `volume_db` (supports both `play_shiny_chime_sfx(volume_db)`
	## and legacy `play_shiny_chime_sfx(host_node)`). Priority:
	##   1. External override in <exe_dir>/custom_sfx/ or user://custom_sfx/
	##   2. Packaged res://assets/audio/sfx/shiny_sparkle_chime.{ogg,wav,mp3}
	##   3. Cached procedural 4-note C6->E6->G6->C7 16-bit PCM AudioStreamWAV
	var vol_db: float = 0.0
	var resolved_host: Node = host
	if volume_db_or_host is Node:
		resolved_host = volume_db_or_host as Node
		vol_db = 0.0
	elif volume_db_or_host is float or volume_db_or_host is int:
		vol_db = float(volume_db_or_host)

	var audio_host := _resolve_shiny_audio_host(resolved_host)
	if not is_instance_valid(audio_host):
		return null

	var stream := _resolve_shiny_chime_stream(false)
	if stream == null:
		return null

	var bus_name: String = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	var player := AudioStreamPlayer.new()
	player.name = "ShinyCrystallineChimePlayer"
	player.bus = bus_name
	player.volume_db = vol_db
	player.stream = stream
	audio_host.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

	last_shiny_chime_telemetry = {
		"source": _cached_shiny_chime_source,
		"path": _cached_shiny_chime_path,
		"bus": bus_name,
		"volume_db": vol_db,
		"stream_class": stream.get_class(),
	}
	return player


static func _resolve_battler_shiny_material(battler_node: Node) -> ShaderMaterial:
	if not is_instance_valid(battler_node):
		return null
	if battler_node is CanvasItem and (battler_node as CanvasItem).material is ShaderMaterial:
		return (battler_node as CanvasItem).material as ShaderMaterial
	if "billboard" in battler_node:
		var bb: Variant = battler_node.get("billboard")
		if bb != null and is_instance_valid(bb) and "sprite" in bb:
			var sp3: Variant = bb.get("sprite")
			if sp3 is Sprite3D and is_instance_valid(sp3) and (sp3 as Sprite3D).material_override is ShaderMaterial:
				return (sp3 as Sprite3D).material_override as ShaderMaterial
	if battler_node is Sprite3D and (battler_node as Sprite3D).material_override is ShaderMaterial:
		return (battler_node as Sprite3D).material_override as ShaderMaterial
	for ch in battler_node.get_children():
		if ch is Sprite2D and (ch as Sprite2D).material is ShaderMaterial:
			return (ch as Sprite2D).material as ShaderMaterial
		if ch is TextureRect and (ch as TextureRect).material is ShaderMaterial:
			return (ch as TextureRect).material as ShaderMaterial
	return null


static func _resolve_battler_screen_center(battler_node: Node, host_arena: Node) -> Vector2:
	if is_instance_valid(battler_node):
		if battler_node is Node2D:
			return _snap((battler_node as Node2D).global_position)
		if "arena_pos_xz" in battler_node and is_instance_valid(host_arena) and "hd2d_stage" in host_arena:
			var stg: Variant = host_arena.get("hd2d_stage")
			if stg != null and is_instance_valid(stg) and stg.has_method("project_fighter_screen_pos"):
				var fxz: Vector2 = battler_node.get("arena_pos_xz") as Vector2
				var mid_y: float = float(battler_node.get("_visual_mid_y_m")) if "_visual_mid_y_m" in battler_node else 0.92
				return _snap(stg.call("project_fighter_screen_pos", fxz, maxf(0.65, mid_y)) as Vector2)
	return Vector2(262.0, 118.0)


static func stop_shiny_ambient_glint(battler_node: Node) -> void:
	if not is_instance_valid(battler_node):
		return
	var existing := battler_node.get_node_or_null("ShinyAmbientGlintTimer")
	if is_instance_valid(existing):
		if existing is Timer:
			(existing as Timer).stop()
		if existing.get_parent() != null:
			existing.get_parent().remove_child(existing)
		existing.queue_free()


static func _spawn_shiny_star_ring(
	parent: Node2D,
	center: Vector2,
	count: int,
	radius_px: float,
	duration: float,
	angle_offset: float,
	core_col: Color,
	rim_col: Color,
	hold_peak_sec: float = 0.0
) -> void:
	if not is_instance_valid(parent):
		return
	var tex := _build_shiny_star_7x7_texture(core_col, rim_col)
	for i in range(count):
		var ang := angle_offset + (float(i) / float(maxi(1, count))) * TAU
		var dir := Vector2(cos(ang), sin(ang))
		var target_pos := _snap(center + dir * radius_px)
		var star := Sprite2D.new()
		star.name = "ShinyStar_%d" % i
		star.texture = tex
		star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		star.position = _snap(center)
		star.scale = Vector2(0.5, 0.5)
		star.rotation = 0.0
		star.z_index = 26
		parent.add_child(star)

		var tw := star.create_tween()
		tw.set_parallel(true)
		tw.tween_property(star, "position", target_pos, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(star, "scale", Vector2(1.45, 1.45), duration * 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		# Crisp stepped 90-degree pixel-art rotation ticks
		var step_d := duration / 3.0
		tw.tween_callback(func() -> void:
			if is_instance_valid(star):
				star.rotation = PI * 0.5
		).set_delay(step_d)
		tw.tween_callback(func() -> void:
			if is_instance_valid(star):
				star.rotation = PI
		).set_delay(step_d * 2.0)
		tw.tween_callback(func() -> void:
			if is_instance_valid(star):
				star.rotation = PI * 1.5
		).set_delay(duration * 0.92)
		var fade_delay := duration * 0.70 + maxf(0.0, hold_peak_sec)
		tw.tween_property(star, "modulate:a", 0.0, maxf(0.10, duration * 0.34)).set_delay(fade_delay)
		tw.tween_property(star, "scale", Vector2(0.4, 0.4), maxf(0.10, duration * 0.34)).set_delay(fade_delay)
		tw.chain().tween_callback(func() -> void:
			if is_instance_valid(star):
				star.queue_free()
		)


static func _attach_shiny_ambient_glint(battler_node: Node, host_arena: Node) -> Timer:
	stop_shiny_ambient_glint(battler_node)
	if not is_instance_valid(battler_node):
		return null
	var tmr := Timer.new()
	tmr.name = "ShinyAmbientGlintTimer"
	tmr.wait_time = 4.0
	tmr.one_shot = false
	tmr.autostart = true
	battler_node.add_child(tmr)
	var shoulder_toggle: Array[int] = [1]
	tmr.timeout.connect(func() -> void:
		if not is_instance_valid(battler_node) or not battler_node.is_inside_tree():
			if is_instance_valid(tmr):
				tmr.queue_free()
			return
		# Auto-clean on KO / switch / non-shiny state
		if "fighter_state" in battler_node and int(battler_node.get("fighter_state")) == BattleFighterNode.FighterState.FAINTED:
			stop_shiny_ambient_glint(battler_node)
			return
		if "battler" in battler_node:
			var b_obj: Variant = battler_node.get("battler")
			if b_obj != null and is_instance_valid(b_obj):
				if not bool(b_obj.get("is_shiny")) or int(b_obj.get("hp")) <= 0:
					stop_shiny_ambient_glint(battler_node)
					return
		var host := _resolve_active_battle_host(host_arena)
		if not is_instance_valid(host) or not host.is_inside_tree():
			return
		var layer := ensure_vfx_layer(host)
		var vroot := _get_vfx_root(layer)
		if not is_instance_valid(vroot):
			return
		var cpos := _resolve_battler_screen_center(battler_node, host)
		shoulder_toggle[0] = -shoulder_toggle[0]
		var glint := Sprite2D.new()
		glint.name = "ShinyAmbientShoulderGlint"
		glint.texture = _build_shiny_star_7x7_texture(Color("#FFF6C4"), Color("#FFE14D"))
		glint.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		glint.position = _snap(cpos + Vector2(float(shoulder_toggle[0]) * 14.0, -14.0))
		glint.scale = Vector2(0.4, 0.4)
		glint.z_index = 25
		vroot.add_child(glint)
		var gtw := glint.create_tween()
		gtw.tween_property(glint, "scale", Vector2(1.15, 1.15), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		gtw.tween_callback(func() -> void:
			if is_instance_valid(glint):
				glint.rotation = PI * 0.5
		)
		gtw.tween_interval(0.10)
		gtw.tween_property(glint, "scale", Vector2.ZERO, 0.14)
		gtw.tween_callback(func() -> void:
			if is_instance_valid(glint):
				glint.queue_free()
		)
	)
	return tmr


static func _resolve_visual_battler_node(battler_node: Node, host_arena: Node) -> Node:
	if not is_instance_valid(battler_node):
		return battler_node
	if battler_node is ArenaBattler and is_instance_valid(host_arena) and "pb_engine" in host_arena:
		var eng: Variant = host_arena.get("pb_engine")
		if eng != null and is_instance_valid(eng):
			for arr_name in ["enemy_fighters", "player_fighters"]:
				if arr_name in eng:
					var flist: Variant = eng.get(arr_name)
					if flist is Array:
						for f in (flist as Array):
							if is_instance_valid(f) and "battler" in f and f.get("battler") == battler_node:
								return f as Node
	return battler_node


static func _resolve_enclosing_battle_host(battler_node: Node, host_arena: Node) -> Node:
	if is_instance_valid(host_arena) and host_arena.is_inside_tree():
		return host_arena
	if is_instance_valid(battler_node):
		var cur: Node = battler_node.get_parent()
		while cur != null:
			if cur is ArenaBattleScene or ("hd2d_stage" in cur and "pb_engine" in cur):
				return cur
			cur = cur.get_parent()
	var resolved := _resolve_active_battle_host(host_arena)
	if is_instance_valid(resolved) and resolved.is_inside_tree():
		return resolved
	if is_instance_valid(battler_node) and battler_node.is_inside_tree():
		return battler_node.get_tree().current_scene
	return null


static func play_shiny_entry_vfx(
	battler_node: Node,
	host_arena: Node = null,
	hold_peak_sec: float = 0.0,
	on_sparkle_peak: Callable = Callable()
) -> void:
	## Gen 5 In-Battle Shiny Sparkle Sequence:
	##   1. Pulses `shiny_flash` (0.0 -> 0.85 -> 0.0 over 0.18s) on the battler's shader.
	##   2. Ring 1: 8 nearest-neighbor 7x7 gold stars (#FFF6C4 / #FFE14D) expanding to 36px over 0.38s
	##      with stepped 90-degree pixel rotation.
	##   3. At +0.16s, Ring 2: 4 cyan-gold accent stars (#FFF6C4 / #63E2FF) expanding to 22px over 0.30s.
	##   4. Attaches a lightweight 4.0s ambient shoulder glint timer freed cleanly on KO/switch.
	var host := _resolve_enclosing_battle_host(battler_node, host_arena)
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var visual_node := _resolve_visual_battler_node(battler_node, host)
	var tree := host.get_tree()
	if tree == null:
		return
	var layer := ensure_vfx_layer(host)
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return

	var center := _resolve_battler_screen_center(visual_node, host)
	var sm := _resolve_battler_shiny_material(visual_node)
	var flash_pulsed := false
	if is_instance_valid(sm):
		flash_pulsed = true
		sm.set_shader_parameter("shiny_flash", 0.0)
		var ftw := host.create_tween()
		ftw.tween_method(func(v: float) -> void:
			if is_instance_valid(sm):
				sm.set_shader_parameter("shiny_flash", v)
		, 0.0, 0.85, 0.07)
		ftw.tween_method(func(v: float) -> void:
			if is_instance_valid(sm):
				sm.set_shader_parameter("shiny_flash", v)
		, 0.85, 0.0, 0.11)
		SpriteIdleAnimator.play_shiny_sheen(sm, host, 0.45)

	var seq_root := Node2D.new()
	seq_root.name = "ShinyEntryBurst_%d" % Time.get_ticks_usec()
	seq_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(seq_root)

	# Ring 1: 8 gold pixel stars expanding to 36px over 0.38s
	_spawn_shiny_star_ring(
		seq_root, center, 8, 36.0, 0.38, 0.0,
		Color("#FFF6C4"), Color("#FFE14D"), hold_peak_sec
	)

	# Glittering gold cross/star CPUParticles2D burst around the shiny battler sprite
	var gold_cross_emitter := CPUParticles2D.new()
	gold_cross_emitter.name = "ShinyGoldCrossBurstEmitter"
	gold_cross_emitter.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gold_cross_emitter.texture = _build_shiny_star_7x7_texture(Color("#FFFCE0"), Color("#FFD13B"))
	gold_cross_emitter.position = _snap(center)
	gold_cross_emitter.z_index = 27
	gold_cross_emitter.amount = 18
	gold_cross_emitter.lifetime = 0.68
	gold_cross_emitter.one_shot = true
	gold_cross_emitter.explosiveness = 0.82
	gold_cross_emitter.emission_shape = CPUParticles2D.EMISSION_SHAPE_DIRECTED_POINTS
	var ring_pts := PackedVector2Array()
	var ring_norms := PackedVector2Array()
	for ri in range(16):
		var ra := (float(ri) / 16.0) * TAU
		var rdir := Vector2(cos(ra), sin(ra))
		ring_pts.append(rdir * 18.0)
		ring_norms.append(rdir)
	gold_cross_emitter.emission_points = ring_pts
	gold_cross_emitter.emission_normals = ring_norms
	gold_cross_emitter.spread = 28.0
	gold_cross_emitter.gravity = Vector2(0.0, -12.0)
	gold_cross_emitter.initial_velocity_min = 18.0
	gold_cross_emitter.initial_velocity_max = 46.0
	gold_cross_emitter.scale_amount_min = 0.75
	gold_cross_emitter.scale_amount_max = 1.45
	var g_ramp := Gradient.new()
	g_ramp.offsets = PackedFloat32Array([0.0, 0.35, 0.78, 1.0])
	g_ramp.colors = PackedColorArray([
		Color("#FFFDF2", 1.0),
		Color("#FFE14D", 1.0),
		Color("#F59E0B", 0.92),
		Color("#D97706", 0.0),
	])
	gold_cross_emitter.color_ramp = g_ramp
	gold_cross_emitter.emitting = true
	seq_root.add_child(gold_cross_emitter)

	var ambient_tmr := _attach_shiny_ambient_glint(visual_node, host)
	last_shiny_vfx_telemetry = {
		"ring1_count": 8,
		"ring2_count": 4,
		"gold_cross_emitter_spawned": is_instance_valid(gold_cross_emitter),
		"gold_cross_particle_amount": gold_cross_emitter.amount,
		"flash_pulsed": flash_pulsed,
		"ambient_timer_attached": is_instance_valid(ambient_tmr),
		"center_pos": center,
	}

	await tree.create_timer(0.16, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return

	# Ring 2 (+0.16s): 4 cyan-gold accent pixel stars expanding to 22px over 0.30s
	_spawn_shiny_star_ring(
		seq_root, center, 4, 22.0, 0.30, PI * 0.25,
		Color("#FFF6C4"), Color("#63E2FF"), hold_peak_sec
	)

	if on_sparkle_peak.is_valid():
		await tree.create_timer(0.14, true, false, true).timeout
		await on_sparkle_peak.call()

	await tree.create_timer(0.36 + maxf(0.0, hold_peak_sec), true, false, true).timeout
	if is_instance_valid(seq_root):
		seq_root.queue_free()


# ==============================================================================
# NECROZMA FORMS & ULTRA BURST — 4 BESPOKE 3-STAGE PIXEL-ART VFX CHOREOGRAPHIES
# ==============================================================================

static func _make_pixel_spirit_sphere_tex(diameter: int, core_col: Color, mid_col: Color, rim_col: Color) -> ImageTexture:
	var d := maxi(16, diameter)
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := float(d - 1) * 0.5
	var cy := float(d - 1) * 0.5
	var rad := float(d) * 0.48
	for py in range(d):
		for px in range(d):
			var dx := float(px) - cx
			var dy := float(py) - cy
			var dist := sqrt(dx * dx + dy * dy) / maxf(1.0, rad)
			if dist > 1.0:
				continue
			var ang := atan2(dy, dx)
			var flare := 0.08 * sin(ang * 8.0)
			if dist < 0.42 + flare:
				img.set_pixel(px, py, core_col)
			elif dist < 0.72 + flare:
				var checker := ((px + py) & 1) == 0
				img.set_pixel(px, py, core_col.lerp(mid_col, 0.35 if checker else 0.75))
			elif dist < 0.92:
				img.set_pixel(px, py, mid_col.lerp(rim_col, 0.55))
			else:
				img.set_pixel(px, py, Color(rim_col.r, rim_col.g, rim_col.b, 0.72))
	return ImageTexture.create_from_image(img)


static func _make_pixel_ring_tex(diameter: int, ring_col: Color, inner_col: Color, thickness_px: float = 2.5) -> ImageTexture:
	var d := maxi(12, diameter)
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := float(d - 1) * 0.5
	var cy := float(d - 1) * 0.5
	var outer_r := float(d) * 0.46
	var inner_r := maxf(2.0, outer_r - thickness_px)
	for py in range(d):
		for px in range(d):
			var dist := Vector2(float(px) - cx, float(py) - cy).length()
			if dist <= outer_r and dist >= inner_r:
				var t := (dist - inner_r) / maxf(0.5, outer_r - inner_r)
				img.set_pixel(px, py, inner_col if t < 0.45 else ring_col)
	return ImageTexture.create_from_image(img)


## 1. Necrozma — Photon Geyser (Swirling Prismatic Light Pillars erupting beneath target)
static func play_photon_geyser_vfx(
	caster_pos: Vector2,
	target_ground: Vector2,
	host_arena: Node = null,
	hold_stage2_sec: float = 0.0
) -> void:
	var host := _resolve_active_battle_host(host_arena)
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var tree := host.get_tree()
	var layer := ensure_vfx_layer(host)
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return

	var c_pos := _snap(caster_pos)
	var t_gnd := _snap(target_ground)
	var s2_pad := maxf(0.0, hold_stage2_sec)
	var seq_root := Node2D.new()
	seq_root.name = "PhotonGeyserSeq_%d" % Time.get_ticks_usec()
	seq_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(seq_root)

	# Stage 1 — Prismatic Floor Sigil & Converging Light Rings (0.34s)
	var veil := ColorRect.new()
	veil.color = Color(0.06, 0.05, 0.14, 0.0)
	veil.position = Vector2(-24.0, -24.0)
	veil.size = Vector2(432.0, 288.0)
	veil.z_index = -10
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seq_root.add_child(veil)
	veil.create_tween().tween_property(veil, "color:a", 0.30, 0.12)

	var sigil := Sprite2D.new()
	sigil.texture = _make_pixel_ring_tex(52, Color("#FFE868"), Color("#68E8FF"), 3.0)
	sigil.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sigil.position = t_gnd
	sigil.scale = Vector2(0.30, 0.14)
	sigil.z_index = 4
	seq_root.add_child(sigil)
	sigil.create_tween().tween_property(sigil, "scale", Vector2(1.45, 0.56), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_spawn_pixel_burst(c_pos, Color("#FFE868"), Color("#68E8FF"), 8, 22.0, 0.24, seq_root)
	if AudioManager != null:
		AudioManager.play_sfx("combat_primal_awaken", 0.18, -3.5)

	await tree.create_timer(0.19, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	_spawn_perfect_parry_cue_reticle(layer, t_gnd - Vector2(0.0, 14.0), 0.15, "amber_gold", seq_root)
	await tree.create_timer(0.15, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return

	# Stage 2 — 3 Swirling Prismatic Light Pillars erupting upward beneath target!
	var s2_dur := 0.32 + s2_pad
	var pillar_specs := [
		{ "dx": 0.0, "w": 26.0, "col": Color("#FFFDF0"), "rim": Color("#FFE868"), "z": 12 },
		{ "dx": -14.0, "w": 12.0, "col": Color("#68E8FF"), "rim": Color("#FFFFFF"), "z": 10 },
		{ "dx": 14.0, "w": 12.0, "col": Color("#C278FF"), "rim": Color("#FFE868"), "z": 10 },
	]
	var pillars: Array[Node] = []
	for ps in pillar_specs:
		var col_rect := ColorRect.new()
		col_rect.color = ps["col"] as Color
		col_rect.position = _snap(Vector2(t_gnd.x + float(ps["dx"]) - float(ps["w"]) * 0.5, t_gnd.y - 4.0))
		col_rect.size = Vector2(float(ps["w"]), 4.0)
		col_rect.z_index = int(ps["z"])
		col_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seq_root.add_child(col_rect)
		pillars.append(col_rect)
		var ptw := col_rect.create_tween()
		ptw.set_parallel(true)
		ptw.tween_property(col_rect, "position:y", -18.0, 0.10).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		ptw.tween_property(col_rect, "size:y", t_gnd.y + 22.0, 0.10).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

	# Helical prismatic ribbon rings climbing up the central column
	for ri in range(4):
		var ring := Sprite2D.new()
		ring.texture = _make_pixel_ring_tex(44, Color("#68E8FF") if (ri % 2 == 0) else Color("#FFE868"), Color("#FFFFFF"), 2.5)
		ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ring.position = _snap(t_gnd - Vector2(0.0, float(ri) * 14.0))
		ring.scale = Vector2(1.15, 0.42)
		ring.z_index = 14
		seq_root.add_child(ring)
		pillars.append(ring)
		var rtw := ring.create_tween()
		rtw.set_parallel(true)
		rtw.tween_property(ring, "position:y", ring.position.y - 78.0, s2_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		rtw.tween_property(ring, "scale", Vector2(1.55, 0.54), s2_dur)
		rtw.tween_property(ring, "modulate:a", 0.15, s2_dur)

	if is_instance_valid(host) and host.has_method("trigger_hit_stop"):
		host.call("trigger_hit_stop", 0.07)
	_apply_shadow_vfx_camera_shake(host, 4.0, Vector2(0.35, 1.0), 0.24)
	if AudioManager != null:
		AudioManager.play_sfx("beam_clash", 0.12, -1.0)
		AudioManager.play_sfx("hit_super_effective", 0.08, -1.0)

	await tree.create_timer(s2_dur, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	for pnd in pillars:
		if is_instance_valid(pnd):
			pnd.queue_free()
	if is_instance_valid(sigil):
		sigil.queue_free()

	# Stage 3 — Prismatic Crystal Motes Aftermath (0.34s)
	veil.create_tween().tween_property(veil, "color:a", 0.0, 0.22)
	_spawn_pixel_burst(t_gnd - Vector2(0.0, 18.0), Color("#FFE868"), Color("#68E8FF"), 14, 38.0, 0.30, seq_root)
	await tree.create_timer(0.32, true, false, true).timeout
	if is_instance_valid(seq_root):
		seq_root.queue_free()


## 2. Dusk Mane Necrozma / Solgaleo — Sunsteel Strike (Blazing Solar-Meteor Dash + Metallic Sparks)
static func play_sunsteel_strike_vfx(
	caster_pos: Vector2,
	target_pos: Vector2,
	host_arena: Node = null,
	hold_stage2_sec: float = 0.0
) -> void:
	var host := _resolve_active_battle_host(host_arena)
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var tree := host.get_tree()
	var layer := ensure_vfx_layer(host)
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return

	var c_pos := _snap(caster_pos)
	var t_pos := _snap(target_pos)
	var s2_pad := maxf(0.0, hold_stage2_sec)
	var seq_root := Node2D.new()
	seq_root.name = "SunsteelStrikeSeq_%d" % Time.get_ticks_usec()
	seq_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(seq_root)

	# Stage 1 — Blazing Golden Solar Corona Ignition (0.32s)
	var corona := Sprite2D.new()
	corona.texture = _make_pixel_spirit_sphere_tex(34, Color("#FFFDF2"), Color("#FFB838"), Color("#E85D1A"))
	corona.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	corona.position = c_pos
	corona.scale = Vector2(0.35, 0.35)
	corona.z_index = 10
	seq_root.add_child(corona)
	corona.create_tween().tween_property(corona, "scale", Vector2(1.30, 1.30), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_spawn_pixel_burst(c_pos, Color("#FFB838"), Color("#FFFCE0"), 8, 22.0, 0.22, seq_root)
	if AudioManager != null:
		AudioManager.play_sfx("combat_primal_awaken", 0.05, -3.5)

	await tree.create_timer(0.17, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	_spawn_perfect_parry_cue_reticle(layer, t_pos, 0.15, "amber_gold", seq_root)
	await tree.create_timer(0.15, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return

	# Stage 2 — Blazing Solar-Meteor Dash Streak + Metallic Impact Starburst
	var s2_dur := 0.28 + s2_pad
	var dash_beam := _spawn_pixel_beam(
		layer, c_pos, t_pos,
		Color("#FFFDF0"), Color("#FFB838"), 18.0, s2_dur, 2.0, 0.03, Color("#E84A18"), seq_root
	)
	if is_instance_valid(dash_beam):
		dash_beam.z_index = 11

	# 4 blazing afterimage solar orbs along the meteor vector
	for ai in range(4):
		var frac := float(ai + 1) / 4.0
		var ghost := Sprite2D.new()
		ghost.texture = _make_pixel_spirit_sphere_tex(28, Color("#FFFFFF"), Color("#FFD454"), Color("#FF6A1A"))
		ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ghost.position = _snap(c_pos.lerp(t_pos, frac))
		ghost.scale = Vector2(0.65 + frac * 0.60, 0.55 + frac * 0.45)
		ghost.modulate = Color(1.0, 0.94, 0.72, 0.35 + frac * 0.55)
		ghost.z_index = 12
		seq_root.add_child(ghost)
		var gtw := ghost.create_tween()
		gtw.tween_property(ghost, "modulate:a", 0.0, s2_dur)

	var impact_sun := Sprite2D.new()
	impact_sun.texture = _make_pixel_spirit_sphere_tex(52, Color("#FFFFFF"), Color("#FFE054"), Color("#FF5A1A"))
	impact_sun.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	impact_sun.position = t_pos
	impact_sun.scale = Vector2(0.30, 0.30)
	impact_sun.z_index = 14
	seq_root.add_child(impact_sun)
	impact_sun.create_tween().tween_property(impact_sun, "scale", Vector2(1.42, 1.42), minf(0.14, s2_dur * 0.6)).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

	if is_instance_valid(host) and host.has_method("trigger_hit_stop"):
		host.call("trigger_hit_stop", 0.08)
	_apply_shadow_vfx_camera_shake(host, 4.5, Vector2(1.0, 0.4), 0.24)
	if AudioManager != null:
		AudioManager.play_sfx("hit_super_effective", 0.05, -0.5)
		AudioManager.play_sfx("beam_clash", 0.18, -2.0)

	await tree.create_timer(s2_dur, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	for nd in [corona, dash_beam, impact_sun]:
		if is_instance_valid(nd):
			nd.queue_free()

	# Stage 3 — Metallic Impact Spark Shower (0.34s)
	_spawn_pixel_burst(t_pos, Color("#FFE872"), Color("#D8E6F8"), 16, 42.0, 0.30, seq_root)
	await tree.create_timer(0.34, true, false, true).timeout
	if is_instance_valid(seq_root):
		seq_root.queue_free()


## 3. Dawn Wings Necrozma / Lunala — Moongeist Beam (Piercing Indigo-Violet Beam + Spectral Shockwave Rings)
static func play_moongeist_beam_vfx(
	caster_pos: Vector2,
	target_pos: Vector2,
	host_arena: Node = null,
	hold_stage2_sec: float = 0.0
) -> void:
	var host := _resolve_active_battle_host(host_arena)
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var tree := host.get_tree()
	var layer := ensure_vfx_layer(host)
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return

	var c_pos := _snap(caster_pos)
	var t_pos := _snap(target_pos)
	var s2_pad := maxf(0.0, hold_stage2_sec)
	var seq_root := Node2D.new()
	seq_root.name = "MoongeistBeamSeq_%d" % Time.get_ticks_usec()
	seq_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(seq_root)

	# Stage 1 — Indigo Lunar Aperture Charge (0.34s)
	var veil := ColorRect.new()
	veil.color = Color(0.05, 0.03, 0.16, 0.0)
	veil.position = Vector2(-24.0, -24.0)
	veil.size = Vector2(432.0, 288.0)
	veil.z_index = -10
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seq_root.add_child(veil)
	veil.create_tween().tween_property(veil, "color:a", 0.36, 0.14)

	var lunar_orb := Sprite2D.new()
	lunar_orb.texture = _make_pixel_spirit_sphere_tex(34, Color("#F4EEFF"), Color("#7B5CFF"), Color("#2E1878"))
	lunar_orb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lunar_orb.position = c_pos
	lunar_orb.scale = Vector2(0.30, 0.30)
	lunar_orb.z_index = 10
	seq_root.add_child(lunar_orb)
	lunar_orb.create_tween().tween_property(lunar_orb, "scale", Vector2(1.22, 1.22), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_spawn_pixel_burst(c_pos, Color("#8E6CFF"), Color("#E8DCFF"), 8, 22.0, 0.22, seq_root)
	if AudioManager != null:
		AudioManager.play_sfx("combat_primal_awaken", -0.14, -3.5)

	await tree.create_timer(0.19, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	_spawn_perfect_parry_cue_reticle(layer, t_pos, 0.15, "crimson_violet", seq_root)
	await tree.create_timer(0.15, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return

	# Stage 2 — Piercing Indigo-Violet Beam + 3 Spectral Shockwave Rings
	var s2_dur := 0.30 + s2_pad
	var beam := _spawn_pixel_beam(
		layer, c_pos, t_pos,
		Color("#F4EEFF"), Color("#7B5CFF"), 22.0, s2_dur, 2.0, 0.04, Color("#341C88"), seq_root
	)
	if is_instance_valid(beam):
		beam.z_index = 11

	var shock_rings: Array[Node] = []
	for ri in range(3):
		var frac := 0.34 + float(ri) * 0.33
		var ring := Sprite2D.new()
		ring.texture = _make_pixel_ring_tex(46, Color("#9878FF"), Color("#FFFFFF"), 3.0)
		ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ring.position = _snap(c_pos.lerp(t_pos, frac))
		ring.scale = Vector2(0.38, 0.85)
		ring.z_index = 13
		seq_root.add_child(ring)
		shock_rings.append(ring)
		var rtw := ring.create_tween()
		rtw.set_parallel(true)
		rtw.tween_property(ring, "scale", Vector2(0.95 + float(ri) * 0.28, 1.55 + float(ri) * 0.25), s2_dur).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		rtw.tween_property(ring, "modulate:a", 0.18, s2_dur)

	if is_instance_valid(host) and host.has_method("trigger_hit_stop"):
		host.call("trigger_hit_stop", 0.08)
	_apply_shadow_vfx_camera_shake(host, 4.5, Vector2(1.0, 0.25), 0.24)
	if AudioManager != null:
		AudioManager.play_sfx("beam_clash", -0.10, -1.0)
		AudioManager.play_sfx("hit_super_effective", -0.06, -0.8)

	await tree.create_timer(s2_dur, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	for nd in [lunar_orb, beam]:
		if is_instance_valid(nd):
			nd.queue_free()
	for sr in shock_rings:
		if is_instance_valid(sr):
			sr.queue_free()

	# Stage 3 — Spectral Lunar Wisp Aftermath (0.34s)
	veil.create_tween().tween_property(veil, "color:a", 0.0, 0.24)
	_spawn_pixel_burst(t_pos, Color("#7B5CFF"), Color("#E8DCFF"), 14, 38.0, 0.30, seq_root)
	await tree.create_timer(0.34, true, false, true).timeout
	if is_instance_valid(seq_root):
		seq_root.queue_free()


## 4. Ultra Necrozma — Light That Burns the Sky (Colossal Overhead Golden-White Spirit-Sphere -> Prismatic Flash -> Crystal Embers)
static func play_light_that_burns_the_sky_vfx(
	caster_pos: Vector2,
	target_ground: Vector2,
	host_arena: Node = null,
	hold_stage2_sec: float = 0.0
) -> void:
	var host := _resolve_active_battle_host(host_arena)
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var tree := host.get_tree()
	var layer := ensure_vfx_layer(host)
	var vfx_root := _get_vfx_root(layer)
	if not is_instance_valid(vfx_root):
		return

	var c_pos := _snap(caster_pos)
	var t_gnd := _snap(target_ground)
	var s2_pad := maxf(0.0, hold_stage2_sec)
	var seq_root := Node2D.new()
	seq_root.name = "LightThatBurnsTheSkySeq_%d" % Time.get_ticks_usec()
	seq_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_root.add_child(seq_root)

	# Stage 1 — Colossal Overhead Golden-White Spirit-Sphere Condenses Above Arena (0.46s)
	var sky_veil := ColorRect.new()
	sky_veil.color = Color(0.06, 0.04, 0.14, 0.0)
	sky_veil.position = Vector2(-24.0, -24.0)
	sky_veil.size = Vector2(432.0, 288.0)
	sky_veil.z_index = -10
	sky_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seq_root.add_child(sky_veil)
	sky_veil.create_tween().tween_property(sky_veil, "color:a", 0.42, 0.16)

	var sky_origin := _snap(Vector2(lerpf(c_pos.x, t_gnd.x, 0.42), 34.0))
	var spirit_sphere := Sprite2D.new()
	spirit_sphere.name = "PrismaticSpiritSphere"
	spirit_sphere.texture = _make_pixel_spirit_sphere_tex(68, Color("#FFFFFF"), Color("#FFF080"), Color("#68E8FF"))
	spirit_sphere.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spirit_sphere.position = sky_origin
	spirit_sphere.scale = Vector2(0.18, 0.18)
	spirit_sphere.z_index = 14
	seq_root.add_child(spirit_sphere)

	var outer_halo := Sprite2D.new()
	outer_halo.texture = _make_pixel_ring_tex(84, Color("#FFE868"), Color("#68E8FF"), 3.5)
	outer_halo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	outer_halo.position = sky_origin
	outer_halo.scale = Vector2(0.25, 0.25)
	outer_halo.z_index = 13
	seq_root.add_child(outer_halo)

	var sp_tw := spirit_sphere.create_tween()
	sp_tw.tween_property(spirit_sphere, "scale", Vector2(1.48, 1.48), 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var hl_tw := outer_halo.create_tween()
	hl_tw.set_parallel(true)
	hl_tw.tween_property(outer_halo, "scale", Vector2(1.52, 1.52), 0.36).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	hl_tw.tween_method(func(u: float) -> void:
		if is_instance_valid(outer_halo):
			outer_halo.rotation = floorf(u * 12.0) * 0.2618
	, 0.0, 1.0, 0.42)

	# Light-feeder beam from Ultra Necrozma up into the condensing Spirit-Sphere
	var feed_beam := _spawn_pixel_beam(
		layer, c_pos, sky_origin,
		Color("#FFFFFF"), Color("#FFE868"), 10.0, 0.36, 1.5, 0.03, Color("#68E8FF"), seq_root
	)
	if is_instance_valid(feed_beam):
		feed_beam.z_index = 11

	if AudioManager != null:
		AudioManager.play_sfx("combat_primal_awaken", 0.16, -2.0)

	await tree.create_timer(0.30, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	_spawn_perfect_parry_cue_reticle(layer, t_gnd - Vector2(0.0, 16.0), 0.15, "amber_gold", seq_root)
	await tree.create_timer(0.16, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	if is_instance_valid(feed_beam):
		feed_beam.queue_free()

	# Stage 2 — Spirit-Sphere Descends onto Target -> Full-Screen Prismatic Flash + Sky-Burning Nova!
	var s2_dur := 0.38 + s2_pad
	var desc_tw := spirit_sphere.create_tween()
	desc_tw.set_parallel(true)
	desc_tw.tween_property(spirit_sphere, "position", t_gnd - Vector2(0.0, 12.0), 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	desc_tw.tween_property(spirit_sphere, "scale", Vector2(1.95, 1.95), 0.14)
	if is_instance_valid(outer_halo):
		outer_halo.create_tween().tween_property(outer_halo, "position", t_gnd - Vector2(0.0, 12.0), 0.14)
	await tree.create_timer(0.14, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return

	# Towering sky-to-floor prismatic pillar + blinding golden-white screen flash!
	var nova_pillar := ColorRect.new()
	nova_pillar.color = Color("#FFFDF4")
	nova_pillar.position = _snap(Vector2(t_gnd.x - 32.0, -24.0))
	nova_pillar.size = Vector2(64.0, t_gnd.y + 36.0)
	nova_pillar.z_index = 15
	nova_pillar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seq_root.add_child(nova_pillar)

	var nova_rim := ColorRect.new()
	nova_rim.color = Color(1.0, 0.90, 0.36, 0.72)
	nova_rim.position = _snap(Vector2(t_gnd.x - 46.0, -24.0))
	nova_rim.size = Vector2(92.0, t_gnd.y + 40.0)
	nova_rim.z_index = 14
	nova_rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seq_root.add_child(nova_rim)

	var prism_flash := ColorRect.new()
	prism_flash.name = "SkyBurningPrismaticFlash"
	prism_flash.color = Color(1.0, 0.99, 0.88, 0.86)
	prism_flash.position = Vector2(-24.0, -24.0)
	prism_flash.size = Vector2(432.0, 288.0)
	prism_flash.z_index = 25
	prism_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seq_root.add_child(prism_flash)
	var fl_tw := prism_flash.create_tween()
	fl_tw.tween_property(prism_flash, "color", Color(1.0, 0.92, 0.44, 0.32), 0.14).set_trans(Tween.TRANS_SINE)
	fl_tw.tween_property(prism_flash, "color:a", 0.0, maxf(0.18, s2_dur - 0.12))

	if is_instance_valid(host) and host.has_method("trigger_hit_stop"):
		host.call("trigger_hit_stop", 0.09)
	_apply_shadow_vfx_camera_shake(host, 6.0, Vector2(1.0, 0.8), 0.30)
	if AudioManager != null:
		AudioManager.play_sfx("beam_clash", 0.04, 0.0)
		AudioManager.play_sfx("hit_super_effective", 0.0, 0.0)

	await tree.create_timer(s2_dur, true, false, true).timeout
	if not is_instance_valid(seq_root):
		return
	for nd in [spirit_sphere, outer_halo, nova_pillar, nova_rim, prism_flash]:
		if is_instance_valid(nd):
			nd.queue_free()

	# Stage 3 — Lingering Prismatic Crystal Embers Across Arena (0.44s)
	sky_veil.create_tween().tween_property(sky_veil, "color:a", 0.0, 0.28)
	_spawn_pixel_burst(t_gnd - Vector2(0.0, 14.0), Color("#FFF080"), Color("#68E8FF"), 20, 56.0, 0.40, seq_root)
	_spawn_pixel_burst(t_gnd - Vector2(0.0, 28.0), Color("#FFFFFF"), Color("#FFE054"), 12, 40.0, 0.36, seq_root)
	await tree.create_timer(0.42, true, false, true).timeout
	if is_instance_valid(seq_root):
		seq_root.queue_free()
