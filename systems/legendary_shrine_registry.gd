class_name LegendaryShrineRegistry
extends RefCounted

## Single Source of Truth for Amber Epoch's Official Pokémon Legendaries & Original Anomalies
## (res://systems/legendary_shrine_registry.gd).
## Maps every Legendary Shrine to its canonical biome layout, Kindle Map landmark, KEY pocket Relic,
## HD-2D 3D entrance choreography, official species cry, looping ambience, shrine BGM, and battle BGM.

const OFFICIAL_SHRINES: Array[Dictionary] = [
	{
		"sanctuary_id": "shrine_worldhearth_groudon",
		"species_id": "groudon",
		"display_name": "Groudon",
		"classification": "official",
		"pokedex_id": 383,
		"landmark": "The Worldhearth",
		"entrance_zone_id": "geyserwind_hall",
		"scene_path": "res://overworld/sanctuaries/shrine_worldhearth_groudon.tscn",
		"biome_layout": "volcanic_magma_cavern",
		"cave_theme": "volcanic",
		"shrine_title": "WORLDHEARTH MAGMA VAULT",
		"required_key_item": "molten_core",
		"boss_level": 78,
		"entrance_style": "rise_magma",
		"cry_line": "GROOOOAAARRR!! The obsidian crust splits as Groudon rises from the primordial magma!",
		"ambient_cue": "amb_magma_cavern",
		"shrine_bgm": "bgm_shrine_volcanic",
		"battle_bgm": "bgm_battle_legendary_primal",
		"arena_theme": "volcanic",
		"hazard_preset": "caldera_vents",
	},
	{
		"sanctuary_id": "shrine_frosthearth_kyurem",
		"species_id": "kyurem",
		"display_name": "Kyurem",
		"classification": "official",
		"pokedex_id": 646,
		"landmark": "Frosthearth",
		"entrance_zone_id": "frosthearth",
		"scene_path": "res://overworld/sanctuaries/shrine_frosthearth_kyurem.tscn",
		"biome_layout": "permafrost_chasm",
		"cave_theme": "glacial",
		"shrine_title": "FROSTHEARTH PERMAFROST CHASM",
		"required_key_item": "cryo_shard",
		"boss_level": 76,
		"entrance_style": "emerge_frost",
		"cry_line": "KRYUUU-AAAHH!! Sub-zero wind fractures the permafrost pillars as Kyurem awakens!",
		"ambient_cue": "amb_ice_chasm",
		"shrine_bgm": "bgm_shrine_glacial",
		"battle_bgm": "bgm_battle_legendary_ice",
		"arena_theme": "coastal",
		"hazard_preset": "storm_conduits",
	},
	{
		"sanctuary_id": "shrine_drakeperch_rayquaza",
		"species_id": "rayquaza",
		"display_name": "Rayquaza",
		"classification": "official",
		"pokedex_id": 384,
		"landmark": "Drakeperch",
		"entrance_zone_id": "drakeperch",
		"scene_path": "res://overworld/sanctuaries/shrine_drakeperch_rayquaza.tscn",
		"biome_layout": "sky_pillar_summit",
		"cave_theme": "storm_ruins",
		"shrine_title": "DRAKEPERCH SKY-SPINE PILLAR",
		"required_key_item": "storm_glass_prism",
		"boss_level": 82,
		"entrance_style": "descend_sky",
		"cry_line": "SHREEEE-KAAAH!! Ozone lightning tears the clouds as Rayquaza descends onto the Sky-Spine!",
		"ambient_cue": "amb_summit_wind",
		"shrine_bgm": "bgm_shrine_sky_pillar",
		"battle_bgm": "bgm_battle_legendary_sky",
		"arena_theme": "ruins",
		"hazard_preset": "storm_conduits",
	},
	{
		"sanctuary_id": "shrine_temporal_dialga",
		"species_id": "dialga",
		"display_name": "Dialga",
		"classification": "official",
		"pokedex_id": 483,
		"landmark": "Fusion Archipelago",
		"entrance_zone_id": "apex_distortion_spire",
		"scene_path": "res://overworld/sanctuaries/shrine_temporal_dialga.tscn",
		"biome_layout": "ancient_columned_ruin",
		"cave_theme": "astral_rift",
		"shrine_title": "EPOCH TEMPORAL COLONNADE",
		"required_key_item": "apex_resonance_key",
		"boss_level": 84,
		"entrance_style": "flare_primal",
		"cry_line": "GYAAAOOOOH!! Time shudders across the fluted basalt columns as Dialga answers the Resonance Key!",
		"ambient_cue": "amb_ancient_ruin",
		"shrine_bgm": "bgm_shrine_ancient_ruin",
		"battle_bgm": "bgm_battle_legendary_temporal",
		"arena_theme": "ruins",
		"hazard_preset": "tectonic_pulses",
	},
	{
		"sanctuary_id": "shrine_tideglass_kyogre",
		"species_id": "kyogre",
		"display_name": "Kyogre",
		"classification": "official",
		"pokedex_id": 382,
		"landmark": "Tideglass Cove",
		"entrance_zone_id": "tideglass_cove",
		"scene_path": "res://overworld/sanctuaries/shrine_tideglass_kyogre.tscn",
		"biome_layout": "abyssal_sea_cave",
		"cave_theme": "abyssal",
		"shrine_title": "TIDEGLASS ABYSSAL SEA-CAVE",
		"required_key_item": "abyssal_tide_orb",
		"boss_level": 78,
		"entrance_style": "breach_abyss",
		"cry_line": "KYOOO-GUUURR!! Subterranean tides surge over the basalt stairs as Kyogre breaches the basin!",
		"ambient_cue": "amb_abyssal_cave",
		"shrine_bgm": "bgm_shrine_abyssal",
		"battle_bgm": "bgm_battle_legendary_abyssal",
		"arena_theme": "coastal",
		"hazard_preset": "storm_conduits",
	},
	# Upgraded Post-Game Fusion Archipelago Sanctuaries (backwards-compatible sanctuary IDs!)
	{
		"sanctuary_id": "sanctuary_umbra_crypt",
		"species_id": "mewtwo",
		"display_name": "Mewtwo",
		"classification": "official",
		"pokedex_id": 150,
		"landmark": "Fusion Archipelago (Conduit Spire)",
		"entrance_zone_id": "umbra_crypt",
		"scene_path": "res://overworld/sanctuaries/sanctuary_umbra_crypt.tscn",
		"biome_layout": "ancient_columned_ruin",
		"cave_theme": "astral_rift",
		"shrine_title": "CONDUIT SPIRE ASTRAL CRYPT",
		"required_key_item": "",
		"boss_level": 84,
		"entrance_style": "flare_primal",
		"cry_line": "MYUUU-TWOOH!! A crushing psychic wave ripples across the basalt ruin as Mewtwo opens its eyes!",
		"ambient_cue": "amb_ancient_ruin",
		"shrine_bgm": "bgm_shrine_abyssal",
		"battle_bgm": "bgm_battle_legendary_psychic",
		"arena_theme": "ruins",
		"hazard_preset": "storm_conduits",
	},
	{
		"sanctuary_id": "sanctuary_glacier_vault",
		"species_id": "jirachi",
		"display_name": "Jirachi",
		"classification": "official",
		"pokedex_id": 385,
		"landmark": "Fusion Archipelago (Coral Atoll)",
		"entrance_zone_id": "prism_shoreline",
		"scene_path": "res://overworld/sanctuaries/sanctuary_glacier_vault.tscn",
		"biome_layout": "permafrost_chasm",
		"cave_theme": "glacial",
		"shrine_title": "STARLIGHT CRYSTAL VAULT",
		"required_key_item": "",
		"boss_level": 75,
		"entrance_style": "emerge_frost",
		"cry_line": "JIII-RAAAH!! Starlight chimes echo off the crystal spires as Jirachi awakens from slumber!",
		"ambient_cue": "amb_ice_chasm",
		"shrine_bgm": "bgm_shrine_glacial",
		"battle_bgm": "bgm_battle_legendary_psychic",
		"arena_theme": "coastal",
		"hazard_preset": "storm_conduits",
	},
	{
		"sanctuary_id": "sanctuary_distortion_spire",
		"species_id": "giratina",
		"display_name": "Giratina",
		"classification": "official",
		"pokedex_id": 487,
		"landmark": "Fusion Archipelago (Distortion Spire)",
		"entrance_zone_id": "apex_distortion_spire",
		"scene_path": "res://overworld/sanctuaries/sanctuary_distortion_spire.tscn",
		"biome_layout": "ancient_columned_ruin",
		"cave_theme": "astral_rift",
		"shrine_title": "DISTORTION SPIRE SANCTUM",
		"required_key_item": "",
		"boss_level": 86,
		"entrance_style": "flare_primal",
		"cry_line": "BISHAAAN!! Reality folds inward across the Distortion Spire as Giratina emerges from the antimatter void!",
		"ambient_cue": "amb_ancient_ruin",
		"shrine_bgm": "bgm_shrine_ancient_ruin",
		"battle_bgm": "bgm_battle_legendary_temporal",
		"arena_theme": "ruins",
		"hazard_preset": "tectonic_pulses",
	},
]

# Original Amber Epoch 13 Standardized Legendaries & Mythicals (+ legacy Act I-III story fossil aliases)
const ORIGINAL_LEGENDARIES: Array[Dictionary] = [
	{
		"id": "pyrotitan", "sanctuary_id": "shrine_orig_pyrotitan", "species_id": "pyrotitan",
		"display_name": "Pyrotitan", "classification": "original", "tier": "era_sovereign",
		"landmark": "Worldhearth Magma Caldera", "scene_path": "res://overworld/sanctuaries/shrine_orig_pyrotitan.tscn",
		"biome_layout": "volcanic_magma_cavern", "cry_path": "res://assets/audio/cries/pyrotitan.wav",
		"battle_bgm": "bgm_battle_legendary_primal", "trophy_plaque_id": "plaque_orig_pyrotitan",
	},
	{
		"id": "zephyrodon", "sanctuary_id": "shrine_orig_zephyrodon", "species_id": "zephyrodon",
		"display_name": "Zephyrodon", "classification": "original", "tier": "era_sovereign",
		"landmark": "Geyserwind Sky-Spine", "scene_path": "res://overworld/sanctuaries/shrine_orig_zephyrodon.tscn",
		"biome_layout": "sky_pillar_summit", "cry_path": "res://assets/audio/cries/zephyrodon.wav",
		"battle_bgm": "bgm_battle_legendary_sky", "trophy_plaque_id": "plaque_orig_zephyrodon",
	},
	{
		"id": "kretaclaw", "sanctuary_id": "shrine_orig_kretaclaw", "species_id": "kretaclaw",
		"display_name": "Kretaclaw", "classification": "original", "tier": "era_sovereign",
		"landmark": "Ashcradle Forge Pit", "scene_path": "res://overworld/sanctuaries/shrine_orig_kretaclaw.tscn",
		"biome_layout": "volcanic_magma_cavern", "cry_path": "res://assets/audio/cries/kretaclaw.wav",
		"battle_bgm": "bgm_battle_legendary_primal", "trophy_plaque_id": "plaque_orig_kretaclaw",
	},
	{
		"id": "glaciopleur", "sanctuary_id": "shrine_orig_glaciopleur", "species_id": "glaciopleur",
		"display_name": "Glaciopleur", "classification": "original", "tier": "biome_guardian",
		"landmark": "Frosthearth Sea-Vault", "scene_path": "res://overworld/sanctuaries/shrine_orig_glaciopleur.tscn",
		"biome_layout": "permafrost_chasm", "cry_path": "res://assets/audio/cries/glaciopleur.wav",
		"battle_bgm": "bgm_battle_legendary_ice", "trophy_plaque_id": "plaque_orig_glaciopleur",
	},
	{
		"id": "fulguiraptor", "sanctuary_id": "shrine_orig_fulguiraptor", "species_id": "fulguiraptor",
		"display_name": "Fulguiraptor", "classification": "original", "tier": "biome_guardian",
		"landmark": "Sparkcrag Storm-Roost", "scene_path": "res://overworld/sanctuaries/shrine_orig_fulguiraptor.tscn",
		"biome_layout": "sky_pillar_summit", "cry_path": "res://assets/audio/cries/fulguiraptor.wav",
		"battle_bgm": "bgm_battle_legendary_sky", "trophy_plaque_id": "plaque_orig_fulguiraptor",
	},
	{
		"id": "mireloth", "sanctuary_id": "shrine_orig_mireloth", "species_id": "mireloth",
		"display_name": "Mireloth", "classification": "original", "tier": "biome_guardian",
		"landmark": "Bogstilt Amber Mire", "scene_path": "res://overworld/sanctuaries/shrine_orig_mireloth.tscn",
		"biome_layout": "abyssal_sea_cave", "cry_path": "res://assets/audio/cries/mireloth.wav",
		"battle_bgm": "bgm_battle_legendary_abyssal", "trophy_plaque_id": "plaque_orig_mireloth",
	},
	{
		"id": "sylvasaur", "sanctuary_id": "shrine_orig_sylvasaur", "species_id": "sylvasaur",
		"display_name": "Sylvasaur", "classification": "original", "tier": "biome_guardian",
		"landmark": "Cycad Spire Sacred Grove", "scene_path": "res://overworld/sanctuaries/shrine_orig_sylvasaur.tscn",
		"biome_layout": "ancient_columned_ruin", "cry_path": "res://assets/audio/cries/sylvasaur.wav",
		"battle_bgm": "bgm_battle_legendary_psychic", "trophy_plaque_id": "plaque_orig_sylvasaur",
	},
	{
		"id": "bronzolith", "sanctuary_id": "shrine_orig_bronzolith", "species_id": "bronzolith",
		"display_name": "Bronzolith", "classification": "original", "tier": "accord_construct",
		"landmark": "Basalt Haven Crucible", "scene_path": "res://overworld/sanctuaries/shrine_orig_bronzolith.tscn",
		"biome_layout": "ancient_columned_ruin", "cry_path": "res://assets/audio/cries/bronzolith.wav",
		"battle_bgm": "bgm_battle_legendary_temporal", "trophy_plaque_id": "plaque_orig_bronzolith",
	},
	{
		"id": "aetherwing", "sanctuary_id": "shrine_orig_aetherwing", "species_id": "aetherwing",
		"display_name": "Aetherwing", "classification": "original", "tier": "accord_construct",
		"landmark": "Drakeperch Astrolabe Spire", "scene_path": "res://overworld/sanctuaries/shrine_orig_aetherwing.tscn",
		"biome_layout": "sky_pillar_summit", "cry_path": "res://assets/audio/cries/aetherwing.wav",
		"battle_bgm": "bgm_battle_legendary_psychic", "trophy_plaque_id": "plaque_orig_aetherwing",
	},
	{
		"id": "ochregeist", "sanctuary_id": "shrine_orig_ochregeist", "species_id": "ochregeist",
		"display_name": "Ochregeist", "classification": "original", "tier": "accord_construct",
		"landmark": "Ochre Basin Fossil Crypt", "scene_path": "res://overworld/sanctuaries/shrine_orig_ochregeist.tscn",
		"biome_layout": "ancient_columned_ruin", "cry_path": "res://assets/audio/cries/ochregeist.wav",
		"battle_bgm": "bgm_battle_legendary_temporal", "trophy_plaque_id": "plaque_orig_ochregeist",
	},
	{
		"id": "ambrix", "sanctuary_id": "shrine_orig_ambrix", "species_id": "ambrix",
		"display_name": "Ambrix", "classification": "original", "tier": "mythical_anomaly",
		"landmark": "Tideglass Amber Hollow", "scene_path": "res://overworld/sanctuaries/shrine_orig_ambrix.tscn",
		"biome_layout": "abyssal_sea_cave", "cry_path": "res://assets/audio/cries/ambrix.wav",
		"battle_bgm": "bgm_battle_legendary_psychic", "trophy_plaque_id": "plaque_orig_ambrix",
	},
	{
		"id": "chicxulux", "sanctuary_id": "shrine_orig_chicxulux", "species_id": "chicxulux",
		"display_name": "Chicxulux", "classification": "original", "tier": "mythical_anomaly",
		"landmark": "Rimwatch Crater Chasm", "scene_path": "res://overworld/sanctuaries/shrine_orig_chicxulux.tscn",
		"biome_layout": "volcanic_magma_cavern", "cry_path": "res://assets/audio/cries/chicxulux.wav",
		"battle_bgm": "bgm_battle_legendary_primal", "trophy_plaque_id": "plaque_orig_chicxulux",
	},
	{
		"id": "accordia", "sanctuary_id": "shrine_orig_accordia", "species_id": "accordia",
		"display_name": "Accordia", "classification": "original", "tier": "mythical_anomaly",
		"landmark": "Worldhearth Accord Sanctum", "scene_path": "res://overworld/sanctuaries/shrine_orig_accordia.tscn",
		"biome_layout": "ancient_columned_ruin", "cry_path": "res://assets/audio/cries/accordia.wav",
		"battle_bgm": "bgm_battle_legendary_temporal", "trophy_plaque_id": "plaque_orig_accordia",
	},
	# Legacy Act I-III story fossil aliases (retained for save/test backwards compatibility)
	{
		"id": "ignition_fossil", "display_name": "Ignisaur Prime", "classification": "original",
		"landmark": "Caldera Flats (Triassic)", "scene_path": "res://scenes/overworld/caldera_flats.tscn",
		"biome_layout": "volcanic_magma_cavern", "cry_path": "res://assets/audio/cries/ignition_fossil.ogg",
		"battle_bgm": "bgm_battle_legendary_primal",
	},
	{
		"id": "conduit_fossil", "display_name": "Voltrax Prime", "classification": "original",
		"landmark": "Canopy Basin (Jurassic)", "scene_path": "res://scenes/overworld/canopy_basin.tscn",
		"biome_layout": "sky_pillar_summit", "cry_path": "res://assets/audio/cries/conduit_fossil.ogg",
		"battle_bgm": "bgm_battle_legendary_sky",
	},
	{
		"id": "extinction_fossil", "display_name": "K-Pg Apex", "classification": "original",
		"landmark": "Stormcrest Highlands / Drakeperch (Cretaceous)", "scene_path": "res://scenes/overworld/stormcrest_highlands.tscn",
		"biome_layout": "ancient_columned_ruin", "cry_path": "res://assets/audio/cries/extinction_fossil.ogg",
		"battle_bgm": "bgm_battle_legendary_temporal",
	},
	{
		"id": "quetzalquaza", "sanctuary_id": "shrine_quetzalquaza", "species_id": "quetzalquaza",
		"display_name": "Quetzalquaza", "classification": "original", "tier": "era_sovereign",
		"landmark": "Cycad Spire — Solar-Amber Ziggurat", "scene_path": "res://overworld/sanctuaries/shrine_quetzalquaza.tscn",
		"biome_layout": "solar_amber_ziggurat", "shrine_title": "SOLAR-AMBER ZIGGURAT",
		"required_key_item": "sun_plume_crest", "cry_path": "res://assets/audio/cries/quetzalquaza.ogg",
		"battle_bgm": "bgm_battle_legendary_sky", "trophy_plaque_id": "plaque_orig_quetzalquaza",
	},
]


static func get_shrine_spec(sanctuary_id: String, species_id: String = "") -> Dictionary:
	var sid := sanctuary_id.strip_edges().to_lower()
	for entry in OFFICIAL_SHRINES:
		if str(entry.get("sanctuary_id", "")).to_lower() == sid:
			return entry.duplicate(true)
	var sp := species_id.strip_edges().to_lower()
	for entry in OFFICIAL_SHRINES:
		if str(entry.get("species_id", "")).to_lower() == sp:
			return entry.duplicate(true)
	for entry in ORIGINAL_LEGENDARIES:
		var esid := str(entry.get("sanctuary_id", "")).to_lower()
		var esp := str(entry.get("species_id", entry.get("id", ""))).to_lower()
		if (not sid.is_empty() and esid == sid) or (not sp.is_empty() and esp == sp):
			if not str(entry.get("shrine_title", "")).is_empty():
				return entry.duplicate(true)
	var orig := OriginalLegendariesDB.get_entry_by_shrine_id(sid)
	if orig.is_empty() and not sp.is_empty():
		orig = OriginalLegendariesDB.get_entry(sp)
	if not orig.is_empty():
		return {
			"sanctuary_id": str(orig.get("shrine_id", sid)),
			"species_id": str(orig.get("species_id", sp)),
			"display_name": str(orig.get("display_name", sp.capitalize())),
			"classification": "original",
			"landmark": str(orig.get("habitat", "Kindle Isles")),
			"entrance_zone_id": str(orig.get("shrine_zone_id", "")),
			"scene_path": str(orig.get("shrine_scene_path", "")),
			"biome_layout": str(orig.get("biome_layout", "ancient_columned_ruin")),
			"cave_theme": str(orig.get("cave_theme", "volcanic")),
			"shrine_title": str(orig.get("shrine_title", "")),
			"required_key_item": "",
			"boss_level": int(orig.get("boss_level", 72)),
			"cry_line": str(orig.get("roar_dialogue_line", "")),
			"ambient_cue": str(orig.get("ambient_cue", "amb_ancient_ruin")),
			"shrine_bgm": str(orig.get("shrine_bgm", "bgm_shrine_ancient_ruin")),
			"battle_bgm": str(orig.get("battle_bgm", "bgm_battle_legendary_primal")),
			"arena_theme": str(orig.get("arena_theme", "volcanic")),
			"hazard_preset": str(orig.get("arena_hazard_preset", "tectonic_pulses")),
			"encounter_banner_title": str(orig.get("encounter_banner_title", "")),
			"encounter_banner_subtitle": str(orig.get("encounter_banner_subtitle", "")),
			"trophy_plaque_id": str(orig.get("trophy_plaque_id", "")),
			"accent_color": str(orig.get("accent_color", "#F4A236")),
		}
	# Default mapping by cave/biome flavor for any custom sanctuary
	return {
		"sanctuary_id": sid,
		"species_id": sp,
		"display_name": sp.capitalize(),
		"classification": "official",
		"biome_layout": "ancient_columned_ruin",
		"entrance_style": "flare_primal",
		"cry_line": "%s lets out a resonant ancient roar!" % sp.capitalize(),
		"ambient_cue": "amb_ancient_ruin",
		"shrine_bgm": "bgm_shrine_ancient_ruin",
		"battle_bgm": "battle_legendary",
	}


static func get_biome_audio_defaults(biome_layout: String) -> Dictionary:
	match biome_layout.strip_edges().to_lower():
		"volcanic_magma_cavern":
			return {
				"ambient_cue": "amb_magma_cavern",
				"shrine_bgm": "bgm_shrine_volcanic",
				"battle_bgm": "bgm_battle_legendary_primal",
				"floor_tex": "res://assets/tiles/legendary_shrines/floor_obsidian_magma.png",
			}
		"sky_pillar_summit":
			return {
				"ambient_cue": "amb_summit_wind",
				"shrine_bgm": "bgm_shrine_sky_pillar",
				"battle_bgm": "bgm_battle_legendary_sky",
				"floor_tex": "res://assets/tiles/legendary_shrines/floor_sky_pillar.png",
			}
		"solar_amber_ziggurat":
			return {
				"ambient_cue": "amb_summit_wind",
				"shrine_bgm": "bgm_shrine_ancient_ruin",
				"battle_bgm": "bgm_battle_legendary_sky",
				"floor_tex": "res://assets/tiles/legendary_shrines/floor_solar_ziggurat.png",
			}
		"permafrost_chasm":
			return {
				"ambient_cue": "amb_ice_chasm",
				"shrine_bgm": "bgm_shrine_glacial",
				"battle_bgm": "bgm_battle_legendary_ice",
				"floor_tex": "res://assets/tiles/legendary_shrines/floor_permafrost_chasm.png",
			}
		"abyssal_sea_cave":
			return {
				"ambient_cue": "amb_abyssal_cave",
				"shrine_bgm": "bgm_shrine_abyssal",
				"battle_bgm": "bgm_battle_legendary_abyssal",
				"floor_tex": "res://assets/tiles/legendary_shrines/floor_abyssal_cave.png",
			}
		_:
			return {
				"ambient_cue": "amb_ancient_ruin",
				"shrine_bgm": "bgm_shrine_ancient_ruin",
				"battle_bgm": "bgm_battle_legendary_temporal",
				"floor_tex": "res://assets/tiles/legendary_shrines/floor_ancient_ruin.png",
			}


static func build_audit_manifest() -> Dictionary:
	var official_rows: Array[Dictionary] = []
	for s in OFFICIAL_SHRINES:
		var sp := str(s["species_id"])
		var cry_path := "res://assets/audio/cries/%s.ogg" % sp
		var amb_path := "res://assets/audio/legendaries/%s.ogg" % str(s["ambient_cue"])
		var bgm_path := "res://assets/audio/legendaries/%s.ogg" % str(s["shrine_bgm"])
		var btl_path := "res://assets/audio/legendaries/%s.ogg" % str(s["battle_bgm"])
		var scn_path := str(s["scene_path"])
		var st := GameState.get_legendary_canonical_status(str(s["sanctuary_id"])) if GameState != null else "UNVISITED"
		official_rows.append({
			"sanctuary_id": str(s["sanctuary_id"]),
			"species_id": sp,
			"display_name": str(s["display_name"]),
			"classification": "Official Pokemon Legendary",
			"landmark": str(s["landmark"]),
			"biome_layout": str(s["biome_layout"]),
			"required_key_item": str(s.get("required_key_item", "")),
			"scene_exists": ResourceLoader.exists(scn_path),
			"cry_exists": ResourceLoader.exists(cry_path),
			"amb_exists": ResourceLoader.exists(amb_path),
			"shrine_bgm_exists": ResourceLoader.exists(bgm_path),
			"battle_bgm_exists": ResourceLoader.exists(btl_path),
			"audio_paths": [cry_path, amb_path, bgm_path, btl_path],
			"state": st,
		})

	var original_rows: Array[Dictionary] = []
	for o in ORIGINAL_LEGENDARIES:
		var oid := str(o["id"])
		var st := GameState.get_legendary_canonical_status(oid) if GameState != null else "UNVISITED"
		original_rows.append({
			"id": oid,
			"display_name": str(o["display_name"]),
			"classification": "Original Amber Epoch Legendary",
			"landmark": str(o["landmark"]),
			"biome_layout": str(o["biome_layout"]),
			"scene_exists": ResourceLoader.exists(str(o["scene_path"])),
			"cry_exists": ResourceLoader.exists(str(o["cry_path"])),
			"state": st,
		})

	var anomaly_rows: Array[Dictionary] = []
	for a in AnomalyVariantDB.ANOMALY_CATALOG:
		anomaly_rows.append({
			"catalog_id": str(a.get("catalog_id", "")),
			"species_id": str(a.get("species_id", "")),
			"title": str(a.get("title", "")),
			"variant": str(a.get("variant", "")),
			"classification": "Original Amber Epoch Anomaly",
			"landmark": str(a.get("location", "")),
		})

	return {
		"official_shrines": official_rows,
		"original_legendaries": original_rows,
		"original_anomalies": anomaly_rows,
	}
