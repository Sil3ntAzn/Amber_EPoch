class_name HabitatEncounterTables
extends RefCounted

## Time-of-Day & Weather-Aware Tall-Grass & Fishing Encounter Resolver (res://systems/habitat_encounter_tables.gd).
## Enforces:
##  - ZERO Starters (kindlony / finnyx / cycylo and their evolutions) in standard wild grass or fishing!
##  - Balanced 50/50 mix of original Amber Epoch Mesozoic species and canon Pokémon across habitats.
##  - Strict species_data validation: logs push_warning on any missing species ID instead of silently falling back to a starter.
##  - Day vs. Night Override pools (05:30 - 20:00 Day vs. 20:00 - 05:30 Night + 10% Night wild held-item bonus).
##  - Dynamic Weather Overrides (Volcanic Ashfall, Tropical Rain, Amber Storm) injecting both Mesozoic weather-exclusives
##    AND matching canon weather Pokémon!

const STARTER_SPECIES_IDS: PackedStringArray = [
	"kindlony",
	"finnyx",
	"cycylo",
	"pyrodon",
	"tidalyx",
	"verdalo",
]

const ZONE_ID_ALIASES: Dictionary = {
	"route_1": "cycad_trail",
	"route_1_grass": "cycad_trail",
	"route1_grass": "cycad_trail",
	"route1": "cycad_trail",
	"route_1_triassic_basin": "cycad_trail",
	"route_2": "cycad_trail",
	"route_2_triassic_basin": "cycad_trail",
	"route_3": "sunlit_canopy",
	"route_3_amber_canopy": "sunlit_canopy",
	"route_4": "sunlit_canopy",
	"route_4_amber_canopy": "sunlit_canopy",
	"route_5": "tidepool_coast",
	"route_5_coastal_lagoon": "tidepool_coast",
	"route_6": "basalt_caldera",
	"route_6_volcanic_caldera": "basalt_caldera",
	"route_7": "storm_caverns",
	"route_7_storm_glass_caverns": "storm_caverns",
	"route_8": "obsidian_peak",
	"route_8_obsidian_badlands": "obsidian_peak",
	"route_9": "glacial_ridge",
	"route_9_glacial_ridge": "glacial_ridge",
	"route_10": "obsidian_peak",
	"route_10_rimwatch_trail": "obsidian_peak",
	"route_11": "obsidian_peak",
	"route_11_high_badlands": "obsidian_peak",
	# Canonical 8 Kindle Isles Habitats
	"triassic_basin": "cycad_trail",
	"volcanic_caldera": "basalt_caldera",
	"amber_canopy": "sunlit_canopy",
	"coastal_lagoon": "tidepool_coast",
	"obsidian_badlands": "obsidian_peak",
	"glacial_ridge": "glacial_ridge",
	"sunken_reef": "tidepool_coast",
	"chrono_ossuary": "obsidian_peak",
	# Hubs, Landmarks & Sanctuaries
	"fernhollow": "fernhollow_camp",
	"basalt_haven": "cycad_trail",
	"ashcradle": "basalt_caldera",
	"bogstilt": "amber_marsh",
	"ochrebasin": "amber_marsh",
	"ochre_basin": "amber_marsh",
	"tideglass_cove": "tidepool_coast",
	"frosthearth": "glacial_ridge",
	"sparkcrag": "storm_caverns",
	"sparkcrag_city": "storm_caverns",
	"sparkcrag_guildhall": "storm_caverns",
	"caldera_flats": "basalt_caldera",
	"fernwood_canopy": "sunlit_canopy",
	"canopy_basin": "sunlit_canopy",
	"cycad_spire": "sunlit_canopy",
	"amberlink_hub": "sunlit_canopy",
	"drakeperch": "drakeperch_spire",
	"drakeperch_spire": "drakeperch_spire",
	"rimwatch_camp": "obsidian_peak",
	"geyserwind_hall": "obsidian_peak",
	"worldhearth_observatory": "obsidian_peak",
	"the_worldhearth": "basalt_caldera",
	"obsidian_ossuary": "obsidian_peak",
	"stormcrest_highlands": "obsidian_peak",
	"drakeperch_summit": "obsidian_peak",
	"storm_glass_lattice": "storm_caverns",
	"storm_glass_caverns": "storm_caverns",
	"fernhollow_canopy": "sunlit_canopy",
	"tidal_reef": "tidepool_coast",
	"bogstilt_mire": "amber_marsh",
	"kpg_central_spire": "drakeperch_spire",
	"epoch_citadel": "obsidian_peak",
}

const ROUTE_ENCOUNTERS_PATH: String = "res://data/route_encounters.json"
const ACT1_ORIGINAL_WEIGHT_RATIO: float = 0.70
const ACT1_ROUTE_TO_ENCOUNTER_KEY: Dictionary = {
	"route_1": "route_1_triassic_basin",
	"route_1_grass": "route_1_triassic_basin",
	"route1_grass": "route_1_triassic_basin",
	"route1": "route_1_triassic_basin",
	"route_1_triassic_basin": "route_1_triassic_basin",
	"cycad_trail": "route_1_triassic_basin",
	"triassic_basin": "route_1_triassic_basin",
	"route_2": "route_2_triassic_basin",
	"route_2_triassic_basin": "route_2_triassic_basin",
	"route_3": "route_3_amber_canopy",
	"route_3_amber_canopy": "route_3_amber_canopy",
	"sunlit_canopy": "route_3_amber_canopy",
}

## Full biome-to-route_encounters.json pool mapping across ALL 11 Routes + Worldhearth Observatory + Drakeperch Spire
## so every single one of the 345 ported official Pokémon rolls in live tall-grass encounters while keeping
## Act 1 Routes 1-3 strictly locked inside their 30% ported slice (70% original prehistoric weight).
const ZONE_TO_ROUTE_ENCOUNTER_KEYS: Dictionary = {
	# Routes 1-2 (Triassic Basin)
	"route_1": ["route_1_triassic_basin", "route_2_triassic_basin"],
	"route_1_grass": ["route_1_triassic_basin", "route_2_triassic_basin"],
	"route1_grass": ["route_1_triassic_basin", "route_2_triassic_basin"],
	"route1": ["route_1_triassic_basin", "route_2_triassic_basin"],
	"route_1_triassic_basin": ["route_1_triassic_basin"],
	"cycad_trail": ["route_1_triassic_basin", "route_2_triassic_basin"],
	"triassic_basin": ["route_1_triassic_basin", "route_2_triassic_basin"],
	"fernhollow": ["route_1_triassic_basin", "route_2_triassic_basin"],
	"fernhollow_camp": ["route_1_triassic_basin", "route_2_triassic_basin"],
	"basalt_haven": ["route_1_triassic_basin", "route_2_triassic_basin"],
	"route_2": ["route_2_triassic_basin"],
	"route_2_triassic_basin": ["route_2_triassic_basin"],
	# Routes 3-4 (Amber Canopy)
	"route_3": ["route_3_amber_canopy"],
	"route_3_amber_canopy": ["route_3_amber_canopy"],
	"route_4": ["route_4_amber_canopy"],
	"route_4_amber_canopy": ["route_4_amber_canopy"],
	"sunlit_canopy": ["route_3_amber_canopy", "route_4_amber_canopy"],
	"amber_canopy": ["route_3_amber_canopy", "route_4_amber_canopy"],
	"fernwood_canopy": ["route_3_amber_canopy", "route_4_amber_canopy"],
	"canopy_basin": ["route_3_amber_canopy", "route_4_amber_canopy"],
	"cycad_spire": ["route_3_amber_canopy", "route_4_amber_canopy"],
	"amberlink_hub": ["route_3_amber_canopy", "route_4_amber_canopy"],
	# Route 5 (Coastal Lagoon)
	"route_5": ["route_5_coastal_lagoon"],
	"route_5_coastal_lagoon": ["route_5_coastal_lagoon"],
	"tidepool_coast": ["route_5_coastal_lagoon"],
	"coastal_lagoon": ["route_5_coastal_lagoon"],
	"sunken_reef": ["route_5_coastal_lagoon"],
	"tideglass_cove": ["route_5_coastal_lagoon"],
	"ochrebasin": ["route_1_triassic_basin", "route_3_amber_canopy"],
	# Route 6 (Volcanic Caldera)
	"route_6": ["route_6_volcanic_caldera"],
	"route_6_volcanic_caldera": ["route_6_volcanic_caldera"],
	"basalt_caldera": ["route_6_volcanic_caldera"],
	"volcanic_caldera": ["route_6_volcanic_caldera"],
	"caldera_flats": ["route_6_volcanic_caldera"],
	"ashcradle": ["route_6_volcanic_caldera"],
	"the_worldhearth": ["route_6_volcanic_caldera"],
	# Route 7 (Storm-Glass Caverns & Mire Marsh)
	"route_7": ["route_7_storm_glass_caverns"],
	"route_7_storm_glass_caverns": ["route_7_storm_glass_caverns"],
	"storm_caverns": ["route_7_storm_glass_caverns"],
	"amber_marsh": ["route_7_storm_glass_caverns"],
	"bogstilt": ["route_7_storm_glass_caverns"],
	"sparkcrag": ["route_7_storm_glass_caverns"],
	"sparkcrag_city": ["route_7_storm_glass_caverns"],
	"sparkcrag_guildhall": ["route_7_storm_glass_caverns"],
	# Routes 8-11 + Worldhearth Observatory + Drakeperch Spire
	"route_8": ["route_8_obsidian_badlands"],
	"route_8_obsidian_badlands": ["route_8_obsidian_badlands"],
	"obsidian_badlands": ["route_8_obsidian_badlands"],
	"obsidian_ossuary": ["route_8_obsidian_badlands"],
	"route_9": ["route_9_glacial_ridge"],
	"route_9_glacial_ridge": ["route_9_glacial_ridge"],
	"glacial_ridge": ["route_9_glacial_ridge"],
	"frosthearth": ["route_9_glacial_ridge"],
	"route_10": ["route_10_rimwatch_trail"],
	"route_10_rimwatch_trail": ["route_10_rimwatch_trail"],
	"rimwatch_camp": ["route_10_rimwatch_trail"],
	"route_11": ["route_11_high_badlands"],
	"route_11_high_badlands": ["route_11_high_badlands"],
	"geyserwind_hall": ["route_11_high_badlands"],
	"worldhearth_observatory": ["worldhearth_observatory"],
	"chrono_ossuary": ["worldhearth_observatory"],
	"epoch_citadel": ["worldhearth_observatory"],
	"drakeperch_spire": ["drakeperch_spire"],
	"drakeperch": ["drakeperch_spire"],
	"kpg_central_spire": ["drakeperch_spire"],
	"obsidian_peak": [
		"route_8_obsidian_badlands",
		"route_9_glacial_ridge",
		"route_10_rimwatch_trail",
		"route_11_high_badlands",
		"worldhearth_observatory",
		"drakeperch_spire",
	],
	"stormcrest_highlands": [
		"route_8_obsidian_badlands",
		"route_9_glacial_ridge",
		"route_10_rimwatch_trail",
		"route_11_high_badlands",
		"worldhearth_observatory",
		"drakeperch_spire",
	],
	"storm_glass_lattice": [
		"route_8_obsidian_badlands",
		"route_9_glacial_ridge",
		"route_10_rimwatch_trail",
		"route_11_high_badlands",
		"worldhearth_observatory",
		"drakeperch_spire",
	],
}

## Operation Synapse Post-Champion Anomaly Zone mapping (active once quest_synapse_act >= 1).
const SYNAPSE_ANOMALY_ZONE_ALIASES: Dictionary = {
	"basalt_chasm": ["basalt_chasm"],
	"basalt_haven": ["basalt_chasm"],
	"basalt_caldera": ["basalt_chasm"],
	"caldera_flats": ["basalt_chasm"],
	"ashcradle": ["basalt_chasm"],
	"route_6": ["basalt_chasm"],
	"route_6_volcanic_caldera": ["basalt_chasm"],
	"cycad_trail": ["cycad_trail"],
	"route_1": ["cycad_trail"],
	"route_1_triassic_basin": ["cycad_trail"],
	"route_2": ["cycad_trail"],
	"route_2_triassic_basin": ["cycad_trail"],
	"fernhollow": ["cycad_trail"],
	"fernhollow_camp": ["cycad_trail"],
	"sunken_ruins": ["sunken_ruins"],
	"tidepool_coast": ["sunken_ruins"],
	"tideglass_cove": ["sunken_ruins"],
	"coastal_lagoon": ["sunken_ruins"],
	"sunken_reef": ["sunken_ruins"],
	"route_5": ["sunken_ruins"],
	"route_5_coastal_lagoon": ["sunken_ruins"],
	"sandy_hollow": ["sandy_hollow"],
	"obsidian_badlands": ["sandy_hollow"],
	"route_8": ["sandy_hollow"],
	"route_8_obsidian_badlands": ["sandy_hollow"],
	"ochrebasin": ["sandy_hollow"],
	"obsidian_ossuary": ["sandy_hollow"],
	"windy_ridges": ["windy_ridges"],
	"route_10": ["windy_ridges"],
	"route_10_rimwatch_trail": ["windy_ridges"],
	"rimwatch_camp": ["windy_ridges"],
	"stormcrest_highlands": ["windy_ridges"],
	"storm_glass_lattice": ["windy_ridges"],
	"drakeperch": ["windy_ridges"],
	"drakeperch_spire": ["windy_ridges"],
	"kpg_central_spire": ["windy_ridges"],
	"obsidian_peak": ["sandy_hollow", "windy_ridges"],
	"shadow_woods": ["shadow_woods"],
	"sunlit_canopy": ["shadow_woods"],
	"route_3": ["shadow_woods"],
	"route_3_amber_canopy": ["shadow_woods"],
	"route_4": ["shadow_woods"],
	"route_4_amber_canopy": ["shadow_woods"],
	"canopy_basin": ["shadow_woods"],
	"fernwood_canopy": ["shadow_woods"],
	"amber_canopy": ["shadow_woods"],
	"cycad_spire": ["shadow_woods"],
	"mossy_gorge": ["mossy_gorge"],
	"amber_marsh": ["mossy_gorge"],
	"bogstilt": ["mossy_gorge"],
	"sparkcrag": ["mossy_gorge"],
	"sparkcrag_city": ["mossy_gorge"],
	"route_7": ["mossy_gorge"],
	"route_7_storm_glass_caverns": ["mossy_gorge"],
}

const SYNAPSE_ANOMALY_WILD_RATE: float = 0.35

static var _route_encounters_cache: Dictionary = {}

const NIGHT_HELD_ITEM_BONUS: float = 0.10

const NIGHT_WILD_HELD_ITEMS: Array[String] = [
	"oran_sap_berry",
	"amber_sitrus_berry",
	"cinder_pecha_berry",
	"frost_cheri_berry",
	"fossilized_sap_chunk",
	"lum_amber_berry",
]

## Nocturnal tall-grass encounter pools merged cleanly when TimeOfDayManager is in Night (20:00 - 05:30).
## Note: cycad_trail daytime pool uses `time_filter = "day"`, so at Night this exact 50/50 Night Override replaces it!
const NOCTURNAL_HABITAT_POOLS: Dictionary = {
	"fernhollow_camp": [
		# Act 1 Night Override: 70% Original Amber Epoch + 30% Ported Pokémon
		{ "species_id": "trilobug",  "min_lvl": 4,  "max_lvl": 6,  "weight": 32, "time_filter": "night" },
		{ "species_id": "microrapt", "min_lvl": 4,  "max_lvl": 6,  "weight": 22, "time_filter": "night" },
		{ "species_id": "amberglow", "min_lvl": 4,  "max_lvl": 6,  "weight": 16, "time_filter": "night" },
		{ "species_id": "zubat",     "min_lvl": 4,  "max_lvl": 6,  "weight": 10, "time_filter": "night" },
		{ "species_id": "hoothoot",  "min_lvl": 4,  "max_lvl": 6,  "weight": 8,  "time_filter": "night" },
		{ "species_id": "spinarak",  "min_lvl": 4,  "max_lvl": 6,  "weight": 7,  "time_filter": "night" },
		{ "species_id": "gastly",    "min_lvl": 4,  "max_lvl": 6,  "weight": 5,  "time_filter": "night" },
	],
	"cycad_trail": [
		# Route 1-2 Night Override (Lv. 4-6): 70% Original Amber Epoch + 30% Ported Pokémon!
		{ "species_id": "trilobug",  "min_lvl": 4,  "max_lvl": 6,  "weight": 32, "time_filter": "night" },
		{ "species_id": "microrapt", "min_lvl": 4,  "max_lvl": 6,  "weight": 22, "time_filter": "night" },
		{ "species_id": "amberglow", "min_lvl": 4,  "max_lvl": 6,  "weight": 16, "time_filter": "night" },
		{ "species_id": "zubat",     "min_lvl": 4,  "max_lvl": 6,  "weight": 10, "time_filter": "night" },
		{ "species_id": "hoothoot",  "min_lvl": 4,  "max_lvl": 6,  "weight": 8,  "time_filter": "night" },
		{ "species_id": "spinarak",  "min_lvl": 4,  "max_lvl": 6,  "weight": 7,  "time_filter": "night" },
		{ "species_id": "gastly",    "min_lvl": 4,  "max_lvl": 6,  "weight": 5,  "time_filter": "night" },
	],
	"amber_marsh": [
		{ "species_id": "amberglow", "min_lvl": 6, "max_lvl": 9, "weight": 22, "time_filter": "night" },
		{ "species_id": "sapshell",  "min_lvl": 6, "max_lvl": 9, "weight": 18, "time_filter": "night" },
		{ "species_id": "gastly",    "min_lvl": 6, "max_lvl": 9, "weight": 18, "time_filter": "night" },
		{ "species_id": "zubat",     "min_lvl": 6, "max_lvl": 9, "weight": 16, "time_filter": "night" },
	],
	"tidepool_coast": [
		{ "species_id": "pteravolt", "min_lvl": 13, "max_lvl": 17, "weight": 20, "time_filter": "night" },
		{ "species_id": "amberglow", "min_lvl": 13, "max_lvl": 17, "weight": 16, "time_filter": "night" },
		{ "species_id": "chinchou",  "min_lvl": 13, "max_lvl": 17, "weight": 18, "time_filter": "night" },
		{ "species_id": "staryu",    "min_lvl": 13, "max_lvl": 17, "weight": 16, "time_filter": "night" },
	],
	"sunlit_canopy": [
		# Route 3 Night Override: 70% Original Amber Epoch + 30% Ported Pokémon
		{ "species_id": "amberglow", "min_lvl": 16, "max_lvl": 21, "weight": 38, "time_filter": "night" },
		{ "species_id": "pteravolt", "min_lvl": 16, "max_lvl": 21, "weight": 32, "time_filter": "night" },
		{ "species_id": "hoothoot",  "min_lvl": 16, "max_lvl": 20, "weight": 15, "time_filter": "night" },
		{ "species_id": "spinarak",  "min_lvl": 16, "max_lvl": 20, "weight": 15, "time_filter": "night" },
	],
	"basalt_caldera": [
		{ "species_id": "velorix",   "min_lvl": 21, "max_lvl": 28, "weight": 24, "time_filter": "night" },
		{ "species_id": "amberglow", "min_lvl": 21, "max_lvl": 27, "weight": 14, "time_filter": "night" },
		{ "species_id": "houndour",  "min_lvl": 21, "max_lvl": 27, "weight": 22, "time_filter": "night" },
		{ "species_id": "litwick",   "min_lvl": 21, "max_lvl": 27, "weight": 16, "time_filter": "night" },
	],
	"storm_caverns": [
		{ "species_id": "amberglow",  "min_lvl": 38, "max_lvl": 46, "weight": 22, "time_filter": "night" },
		{ "species_id": "voltraptor", "min_lvl": 38, "max_lvl": 46, "weight": 18, "time_filter": "night" },
		{ "species_id": "rotom",      "min_lvl": 39, "max_lvl": 46, "weight": 18, "time_filter": "night" },
		{ "species_id": "honedge",    "min_lvl": 39, "max_lvl": 46, "weight": 16, "time_filter": "night" },
		{ "species_id": "sableye",    "min_lvl": 39, "max_lvl": 46, "weight": 14, "time_filter": "night" },
	],
	"glacial_ridge": [
		{ "species_id": "cryodon",    "min_lvl": 45, "max_lvl": 52, "weight": 24, "time_filter": "night" },
		{ "species_id": "sneasel",    "min_lvl": 45, "max_lvl": 52, "weight": 22, "time_filter": "night" },
		{ "species_id": "snorunt",    "min_lvl": 44, "max_lvl": 51, "weight": 18, "time_filter": "night" },
		{ "species_id": "froslass",   "min_lvl": 46, "max_lvl": 52, "weight": 16, "time_filter": "night" },
		{ "species_id": "amaura",     "min_lvl": 45, "max_lvl": 51, "weight": 16, "time_filter": "night" },
	],
	"drakeperch_spire": [
		{ "species_id": "pyroraptor", "min_lvl": 55, "max_lvl": 63, "weight": 20, "time_filter": "night" },
		{ "species_id": "gildodon",   "min_lvl": 55, "max_lvl": 63, "weight": 18, "time_filter": "night" },
		{ "species_id": "deino",      "min_lvl": 54, "max_lvl": 62, "weight": 20, "time_filter": "night" },
		{ "species_id": "noibat",     "min_lvl": 54, "max_lvl": 62, "weight": 18, "time_filter": "night" },
		{ "species_id": "druddigon",  "min_lvl": 56, "max_lvl": 63, "weight": 16, "time_filter": "night" },
	],
	"obsidian_peak": [
		{ "species_id": "velorix",   "min_lvl": 34, "max_lvl": 42, "weight": 22, "time_filter": "night" },
		{ "species_id": "pteravolt", "min_lvl": 34, "max_lvl": 42, "weight": 20, "time_filter": "night" },
		{ "species_id": "cryodon",   "min_lvl": 35, "max_lvl": 42, "weight": 18, "time_filter": "night" },
		{ "species_id": "sneasel",   "min_lvl": 34, "max_lvl": 42, "weight": 20, "time_filter": "night" },
		{ "species_id": "deino",     "min_lvl": 35, "max_lvl": 42, "weight": 18, "time_filter": "night" },
	],
}

## Nocturnal deep-water glowing fishing overlays merged cleanly at Night (20:00 - 05:30).
const NOCTURNAL_FISHING_POOLS: Dictionary = {
	"old_paleo_rod": [
		{ "species_id": "chinchou", "min_lv": 5,  "max_lv": 8,  "weight": 24, "time_filter": "night" },
		{ "species_id": "staryu",   "min_lv": 5,  "max_lv": 8,  "weight": 18, "time_filter": "night" },
	],
	"good_paleo_rod": [
		{ "species_id": "chinchou", "min_lv": 19, "max_lv": 23, "weight": 26, "time_filter": "night" },
		{ "species_id": "lanturn",  "min_lv": 21, "max_lv": 25, "weight": 22, "time_filter": "night" },
		{ "species_id": "staryu",   "min_lv": 19, "max_lv": 23, "weight": 20, "time_filter": "night" },
	],
	"super_paleo_rod": [
		{ "species_id": "lanturn",    "min_lv": 36, "max_lv": 42, "weight": 28, "time_filter": "night" },
		{ "species_id": "spinosurge", "min_lv": 37, "max_lv": 43, "weight": 20, "time_filter": "night" },
	],
}

const NOCTURNAL_BOOSTED_TYPES: PackedStringArray = ["Dark", "Ghost", "Electric", "Psychic"]

## Dynamic Weather Override Tables (Mesozoic Weather-Exclusives + Canon Pokémon Weather Overrides!)
const WEATHER_EXCLUSIVE_ENCOUNTERS: Dictionary = {
	"volcanic_ashfall": {
		"species_id": "ashenmaw",
		"rate": 0.10,
		"canon_species": ["slugma", "torkoal"],
		"canon_rate": 0.10,
		"held_chance": 0.35,
		"held_items": ["charred_relic", "fossilized_sap_chunk"],
	},
	"tropical_rain": {
		"species_id": "monsoodon",
		"rate": 0.10,
		"canon_species": ["lotad", "wooper"],
		"canon_rate": 0.10,
		"held_chance": 0.35,
		"held_items": ["damp_amber_shard", "amber_sitrus_berry"],
	},
	"amber_storm": {
		"species_id": "fulgurops",
		"rate": 0.08,
		"canon_species": ["pikachu", "joltik"],
		"canon_rate": 0.10,
		"held_chance": 0.35,
		"held_items": ["conductive_core", "lum_amber_berry"],
	},
}


static func is_starter_species(species_id: String) -> bool:
	return STARTER_SPECIES_IDS.has(species_id.strip_edges().to_lower())


static func is_original_mesozoic_species(species_id: String) -> bool:
	var key := species_id.strip_edges().to_lower()
	if key.is_empty() or GameState == null:
		return false
	if GameState.SPECIES_BASE_DATA.has(key):
		return true
	if GameState.has_species(key) and not is_canon_pokemon_species(key):
		if TyranidSpeciesDB.is_tyranid(key):
			return false
		return true
	return false


static func is_canon_pokemon_species(species_id: String) -> bool:
	var key := species_id.strip_edges().to_lower()
	if key.is_empty() or GameState == null:
		return false
	PortedDexLoader.ensure_loaded()
	return GameState.ported_species_db.has(key)


static func resolve_habitat_id(zone_id: String, warn_on_unknown: bool = true) -> String:
	var raw := zone_id.strip_edges().to_lower()
	if raw.is_empty() and GameState != null:
		raw = GameState.current_habitat_id.strip_edges().to_lower()
	if ZONE_ID_ALIASES.has(raw):
		raw = str(ZONE_ID_ALIASES[raw])
	if GameState != null and GameState.HABITAT_ENCOUNTERS.has(raw):
		return raw
	# Post-game Fusion Region habitats & battle arena themes are valid non-mainland IDs (no spurious warning!)
	if raw == "basalt_stadium":
		return "basalt_caldera"
	if raw in ["splice_port", "prism_shoreline", "caldera_arch", "helix_atoll", "umbra_crypt", "glacier_vault", "apex_distortion_spire", "triassic_stadium", "meadow_clearing", "waterfront_shoreline"]:
		return "cycad_trail"
	if warn_on_unknown and not raw.is_empty():
		push_warning("[HabitatEncounterTables] Unknown habitat zone_id '%s' — resolving to 'cycad_trail'." % zone_id)
	return "cycad_trail"


static func get_weather_exclusive_spec(weather_id: String) -> Dictionary:
	var w_key := WeatherManager.normalize_weather_id(weather_id) if WeatherManager != null else weather_id.strip_edges().to_lower()
	if WEATHER_EXCLUSIVE_ENCOUNTERS.has(w_key):
		return (WEATHER_EXCLUSIVE_ENCOUNTERS[w_key] as Dictionary).duplicate(true)
	return {}


static func get_all_weather_exclusive_species() -> Array[String]:
	return ["ashenmaw", "monsoodon", "fulgurops"]


static func get_all_weather_override_species() -> Array[String]:
	return ["ashenmaw", "slugma", "torkoal", "monsoodon", "lotad", "wooper", "fulgurops", "pikachu", "joltik"]


static func is_night_time(hours_override: float = -1.0) -> bool:
	if hours_override >= 0.0:
		return TimeOfDayManager.get_phase_for_hour(hours_override) == "night"
	if TimeOfDayManager != null:
		return TimeOfDayManager.is_night()
	return false


static func get_active_phase(hours_override: float = -1.0) -> String:
	if hours_override >= 0.0:
		return TimeOfDayManager.get_phase_for_hour(hours_override)
	if TimeOfDayManager != null:
		return TimeOfDayManager.current_phase
	return "day"


static func matches_time_filter(entry: Dictionary, is_night: bool) -> bool:
	var tf := str(entry.get("time_filter", "any")).strip_edges().to_lower()
	if tf == "night":
		return is_night
	if tf == "day":
		return not is_night
	return true


static func _validate_pool_entry_species(entry: Dictionary, source_label: String) -> bool:
	var sp_id := str(entry.get("species_id", "")).strip_edges().to_lower()
	if sp_id.is_empty():
		push_warning("[HabitatEncounterTables] Empty species_id in '%s' — skipping entry." % source_label)
		return false
	if is_starter_species(sp_id):
		push_warning("[HabitatEncounterTables] Blocked starter species '%s' in wild table '%s'." % [sp_id, source_label])
		return false
	if GameState != null:
		PortedDexLoader.ensure_loaded()
		if not GameState.has_species(sp_id):
			push_warning("[HabitatEncounterTables] Unknown species_id '%s' in '%s' (missing from species_data) — skipping entry." % [sp_id, source_label])
			return false
	return true


static func filter_entries_for_time(entries: Array, hours_override: float = -1.0, source_label: String = "habitat") -> Array[Dictionary]:
	var night_now := is_night_time(hours_override)
	var out: Array[Dictionary] = []
	for raw in entries:
		if not (raw is Dictionary):
			continue
		var d := (raw as Dictionary).duplicate(true)
		if not matches_time_filter(d, night_now):
			continue
		if not _validate_pool_entry_species(d, source_label):
			continue
		var w := maxi(1, int(d.get("weight", 10)))
		var tf := str(d.get("time_filter", "any")).strip_edges().to_lower()
		# Apply nocturnal bonus weight ONLY to "any"-time entries so explicit "night" tables preserve exact 50/50 ratios!
		if night_now and tf == "any":
			var sp_id := str(d.get("species_id", "")).strip_edges().to_lower()
			var mult := float(d.get("night_weight_mult", 1.0))
			if mult <= 1.0 and _is_nocturnal_leaning_species(sp_id):
				mult = 1.45
			w = maxi(1, int(round(float(w) * mult)))
		d["weight"] = w
		out.append(d)
	return out


static func get_effective_habitat_pool(zone_id: String, hours_override: float = -1.0) -> Array[Dictionary]:
	var key := resolve_habitat_id(zone_id)
	var cfg: Dictionary = GameState.get_habitat_config(key) if GameState != null else {}
	var base_pool: Array = cfg.get("pool", []) as Array
	var combined: Array = base_pool.duplicate(true)
	var night_key := key if NOCTURNAL_HABITAT_POOLS.has(key) else "cycad_trail"
	if NOCTURNAL_HABITAT_POOLS.has(night_key):
		for n_entry in (NOCTURNAL_HABITAT_POOLS[night_key] as Array):
			combined.append((n_entry as Dictionary).duplicate(true))
	return filter_entries_for_time(combined, hours_override, key)


static func get_effective_fishing_pool(base_table: Array, rod_id: String, hours_override: float = -1.0) -> Array[Dictionary]:
	var combined: Array = base_table.duplicate(true)
	var clean_r := rod_id.strip_edges().to_lower()
	if NOCTURNAL_FISHING_POOLS.has(clean_r):
		for n_entry in (NOCTURNAL_FISHING_POOLS[clean_r] as Array):
			combined.append((n_entry as Dictionary).duplicate(true))
	return filter_entries_for_time(combined, hours_override, "fishing:" + clean_r)


static func get_nocturnal_held_item_bonus(hours_override: float = -1.0) -> float:
	return NIGHT_HELD_ITEM_BONUS if is_night_time(hours_override) else 0.0


# The physical routes share species with earlier biomes, but sit beside
# Wardens 4–5, 6–7 and 8 respectively. Do not increase early biome levels.
static func field_pool_id(habitat: String, map_id: String) -> String:
	match map_id:
		"caldera_flats":
			if habitat == "basalt_caldera": return "caldera_flats"
		"fernwood_canopy":
			if habitat == "sunlit_canopy": return "canopy_basin"
		"storm_glass_lattice":
			if habitat == "obsidian_peak": return "stormcrest_highlands"
		"kpg_central_spire":
			if habitat == "obsidian_peak": return "drakeperch_summit"
	return habitat


const LATE_ZONE_LEVEL_BANDS: Dictionary = {
	"canopy_basin": Vector2i(31, 38),
	"stormcrest_highlands": Vector2i(47, 54),
	"drakeperch_summit": Vector2i(61, 66),
	"route_7": Vector2i(42, 50),
	"route_7_storm_glass_caverns": Vector2i(42, 50),
	"cycad_spire": Vector2i(44, 52),
	"frosthearth": Vector2i(46, 52),
	"route_9": Vector2i(46, 52),
	"route_9_glacial_ridge": Vector2i(46, 52),
	"route_8": Vector2i(48, 56),
	"route_8_obsidian_badlands": Vector2i(48, 56),
	"obsidian_ossuary": Vector2i(50, 58),
	"drakeperch": Vector2i(56, 64),
	"drakeperch_spire": Vector2i(56, 64),
	"kpg_central_spire": Vector2i(56, 64),
	"route_10": Vector2i(60, 68),
	"route_10_rimwatch_trail": Vector2i(60, 68),
	"rimwatch_camp": Vector2i(62, 70),
	"route_11": Vector2i(62, 70),
	"route_11_high_badlands": Vector2i(62, 70),
	"worldhearth_observatory": Vector2i(62, 70),
	"geyserwind_hall": Vector2i(64, 72),
	"epoch_citadel": Vector2i(64, 72),
}


static func get_zone_level_band_override(zone_id: String) -> Vector2i:
	var rz := zone_id.strip_edges().to_lower()
	if rz.is_empty() and GameState != null:
		rz = str(GameState.current_zone_id).strip_edges().to_lower()
	# The western approach opens after Monty. Keep it trainable on the
	# first visit, without downgrading the shared volcanic biome elsewhere.
	if rz == "caldera_flats" and GameState != null and not GameState.is_trial_cleared("trial_02_mirei"):
		return Vector2i(14, 18)
	if LATE_ZONE_LEVEL_BANDS.has(rz):
		return LATE_ZONE_LEVEL_BANDS[rz] as Vector2i
	return Vector2i(-1, -1)


static func get_zone_wild_level_cap(zone_id: String, fallback_cap: int = 7) -> int:
	var override_band := get_zone_level_band_override(zone_id)
	if override_band.y > 0:
		return override_band.y
	var pool := get_effective_habitat_pool(zone_id)
	var bounds := _compute_pool_level_bounds(pool, maxi(3, fallback_cap - 3), maxi(4, fallback_cap))
	return bounds.y


static func _compute_pool_level_bounds(pool: Array[Dictionary], default_min: int = 4, default_max: int = 7) -> Vector2i:
	if pool.is_empty():
		return Vector2i(default_min, default_max)
	var min_lv := 999
	var max_lv := 1
	for item in pool:
		min_lv = mini(min_lv, int(item.get("min_lvl", default_min)))
		max_lv = maxi(max_lv, int(item.get("max_lvl", default_max)))
	var max_cap: int = GameState.MAX_LEVEL if GameState != null else 100
	min_lv = clampi(min_lv, 3, max_cap)
	max_lv = clampi(maxi(min_lv, max_lv), min_lv, max_cap)
	return Vector2i(min_lv, max_lv)


static func _get_route_encounters_data() -> Dictionary:
	if _route_encounters_cache.is_empty() and FileAccess.file_exists(ROUTE_ENCOUNTERS_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROUTE_ENCOUNTERS_PATH))
		if parsed is Dictionary:
			_route_encounters_cache = parsed as Dictionary
	return _route_encounters_cache


static func get_act1_original_weight_ratio(zone_id: String, hours_override: float = -1.0) -> float:
	## Computes the exact weight share held by original Amber Epoch prehistoric species in a zone.
	var pool := get_effective_habitat_pool(zone_id, hours_override)
	var orig_w := 0
	var total_w := 0
	for item in pool:
		var w := maxi(1, int(item.get("weight", 1)))
		total_w += w
		if is_original_mesozoic_species(str(item.get("species_id", ""))):
			orig_w += w
	return float(orig_w) / float(maxi(1, total_w))


static func get_route_encounter_pool_for_zone(raw_zone_id: String, resolved_habitat_id: String = "") -> Array[String]:
	## Returns all valid non-starter ported species from res://data/route_encounters.json
	## mapped to `raw_zone_id` (or its resolved habitat fallback).
	PortedDexLoader.ensure_loaded()
	var rz := raw_zone_id.strip_edges().to_lower()
	var hk := resolved_habitat_id.strip_edges().to_lower()
	var keys: Array = []
	if ZONE_TO_ROUTE_ENCOUNTER_KEYS.has(rz):
		keys = ZONE_TO_ROUTE_ENCOUNTER_KEYS[rz] as Array
	elif not hk.is_empty() and ZONE_TO_ROUTE_ENCOUNTER_KEYS.has(hk):
		keys = ZONE_TO_ROUTE_ENCOUNTER_KEYS[hk] as Array
	elif ACT1_ROUTE_TO_ENCOUNTER_KEY.has(rz):
		keys = [str(ACT1_ROUTE_TO_ENCOUNTER_KEY[rz])]
	if keys.is_empty():
		return []
	var data := _get_route_encounters_data()
	var seen: Dictionary = {}
	var valid_ported: Array[String] = []
	for sid in preload("res://systems/field_species.gd").residents(rz):
		if not is_starter_species(sid) and GameState.has_species(sid):
			seen[sid] = true
			valid_ported.append(sid)
	for rk_v in keys:
		var rk := str(rk_v).strip_edges().to_lower()
		var pool_raw: Variant = data.get(rk, [])
		if not (pool_raw is Array):
			continue
		for raw_sid in (pool_raw as Array):
			var sid := str(raw_sid).strip_edges().to_lower()
			if sid.is_empty() or seen.has(sid) or is_starter_species(sid):
				continue
			if sid != "ambree" and is_original_mesozoic_species(sid):
				continue
			if GameState != null and GameState.has_species(sid):
				seen[sid] = true
				valid_ported.append(sid)
	return valid_ported


static func _pick_ported_species_from_route_pool(raw_zone_id: String, fallback_species_id: String, resolved_habitat_id: String = "") -> String:
	var valid_ported := get_route_encounter_pool_for_zone(raw_zone_id, resolved_habitat_id)
	if valid_ported.is_empty():
		return fallback_species_id
	var rz := raw_zone_id.strip_edges().to_lower()
	# Act 1 Routes 1-3: 50% curated iconic / 50% full route_encounters.json ported pool (all inside the 30% ported slice).
	# Routes 4-11, Observatory & Drakeperch Spire: 65% full route_encounters.json ported pool so all 345 species appear briskly!
	var sub_chance := 0.50 if ACT1_ROUTE_TO_ENCOUNTER_KEY.has(rz) else 0.65
	if randf() < sub_chance:
		return valid_ported[randi() % valid_ported.size()]
	return fallback_species_id


static func get_synapse_anomaly_pool_for_zone(zone_id: String, resolved_habitat_id: String = "") -> Array[String]:
	## Returns the Operation Synapse Swarm bio-form pool for a tall-grass zone/habitat.
	var rz := zone_id.strip_edges().to_lower()
	var hk := resolved_habitat_id.strip_edges().to_lower()
	var cur_z := str(GameState.current_zone_id).strip_edges().to_lower() if GameState != null else ""
	var anomaly_ids: Array[String] = []
	for probe in [rz, cur_z, hk]:
		if not probe.is_empty() and SYNAPSE_ANOMALY_ZONE_ALIASES.has(probe):
			for aid_v in (SYNAPSE_ANOMALY_ZONE_ALIASES[probe] as Array):
				var aid := str(aid_v).strip_edges().to_lower()
				if not aid.is_empty() and not anomaly_ids.has(aid):
					anomaly_ids.append(aid)
			break
	if anomaly_ids.is_empty():
		return []
	var zones := OperationSynapseManager.get_anomaly_zones()
	var seen: Dictionary = {}
	var out: Array[String] = []
	for z in zones:
		var zid := str(z.get("zone_id", "")).strip_edges().to_lower()
		if not anomaly_ids.has(zid):
			continue
		for sid_v in (z.get("species_pool", []) as Array):
			var sid := str(sid_v).strip_edges().to_lower()
			if not sid.is_empty() and not seen.has(sid) and (GameState == null or GameState.has_species(sid)):
				seen[sid] = true
				out.append(sid)
		# Once the Synapse Dampener is synthesized (Act III+), Spire Guardians & Screamer-Killer also prowl Basalt Chasm edges
		if zid == "basalt_chasm" and OperationSynapseManager.has_synapse_dampener():
			for g_sid in ["exocrine", "haruspex", "maleceptor", "screamer_killer"]:
				if not seen.has(g_sid) and (GameState == null or GameState.has_species(g_sid)):
					seen[g_sid] = true
					out.append(g_sid)
	return out


static func roll_synapse_anomaly_encounter(
	zone_id: String = "",
	shiny_odds: int = 4096,
	force_shiny: bool = false,
	hours_override: float = -1.0,
	survey_lead: bool = false
) -> Dictionary:
	if survey_lead and (OperationSynapseManager.get_current_act() < 1 or OperationSynapseManager.has_synapse_dampener() or OperationSynapseManager.can_synthesize_dampener()):
		return {}
	var key := resolve_habitat_id(zone_id, false)
	var syn_pool := get_synapse_anomaly_pool_for_zone(zone_id, key)
	if syn_pool.is_empty():
		return {}
	# Prefer gaps in the survey without removing repeat catches. Spawn
	# previews also roll this table, so record sightings on contact only.
	var pool := syn_pool
	if survey_lead or (not OperationSynapseManager.has_synapse_dampener() and randf() < 0.65):
		var unseen: Array[String] = []
		for candidate in syn_pool:
			if not GameState.is_species_seen(candidate):
				unseen.append(candidate)
		if not unseen.is_empty():
			pool = unseen
		elif survey_lead:
			return {}
	var sp_id: String = pool.pick_random()
	var rolled_lv := randi_range(70, 78)
	var enc := GameState.prepare_wild_encounter(sp_id, rolled_lv, shiny_odds, force_shiny, false, false)
	enc["habitat_id"] = key
	enc["battle_habitat"] = key
	enc["weather"] = GameState.current_overworld_weather if GameState != null else 0
	enc["time_phase"] = get_active_phase(hours_override)
	enc["is_nocturnal_roll"] = is_night_time(hours_override)
	enc["is_weather_exclusive"] = false
	enc["is_synapse_anomaly"] = true
	enc["expansion"] = "operation_synapse"
	return enc


static func roll_habitat_encounter(
	zone_id: String = "",
	shiny_odds: int = 4096,
	force_shiny: bool = false,
	hours_override: float = -1.0,
	weather_override: String = "",
	force_weather_exclusive: bool = false
) -> Dictionary:
	PortedDexLoader.ensure_loaded()
	var key := resolve_habitat_id(zone_id)
	var night_now := is_night_time(hours_override)
	var phase := get_active_phase(hours_override)
	var active_w: String = "clear"
	if not weather_override.is_empty():
		active_w = WeatherManager.normalize_weather_id(weather_override) if WeatherManager != null else weather_override.strip_edges().to_lower()
	elif WeatherManager != null and not WeatherManager.is_interior_muted:
		active_w = WeatherManager.current_weather
	var pool := get_effective_habitat_pool(key, hours_override)
	var lv_bounds := _compute_pool_level_bounds(pool, 4, 7)
	var zone_band_override := get_zone_level_band_override(zone_id)
	if zone_band_override.x > 0 and zone_band_override.y >= zone_band_override.x:
		lv_bounds = zone_band_override

	# 0. Operation Synapse Post-Champion Anomaly Zone Wild Spawner (active once quest_synapse_act >= 1)
	if not force_weather_exclusive and OperationSynapseManager.get_current_act() >= 1:
		var syn_pool := get_synapse_anomaly_pool_for_zone(zone_id, key)
		if not syn_pool.is_empty() and randf() < SYNAPSE_ANOMALY_WILD_RATE:
			var syn_enc := roll_synapse_anomaly_encounter(zone_id, shiny_odds, force_shiny, hours_override)
			if not syn_enc.is_empty():
				syn_enc["overworld_weather"] = active_w
				return syn_enc

	# 1. Dynamic Weather Overrides:
	#    - Volcanic Ashfall: ashenmaw (10%) + canon slugma/torkoal (10%)
	#    - Tropical Rain:    monsoodon (10%) + canon lotad/wooper (10%)
	#    - Amber Storm:      fulgurops (8%) + canon pikachu/joltik (10%)
	if WEATHER_EXCLUSIVE_ENCOUNTERS.has(active_w):
		var w_spec: Dictionary = WEATHER_EXCLUSIVE_ENCOUNTERS[active_w] as Dictionary
		var w_rate: float = float(w_spec.get("rate", 0.10))
		var c_rate: float = float(w_spec.get("canon_rate", 0.10))
		var w_roll := randf()
		var chosen_w_sp := ""
		var is_sig_exclusive := false
		# High-BST weather apexes (ashenmaw / monsoodon / fulgurops, BST 520-545) only spawn naturally
		# on mid/late routes (lv_bounds.y >= 12) unless explicitly forced; Act 1 starter routes roll canon weather mons!
		var allow_sig_apex := force_weather_exclusive or lv_bounds.y >= 12
		if allow_sig_apex and (force_weather_exclusive or w_roll < w_rate):
			chosen_w_sp = str(w_spec.get("species_id", "ashenmaw"))
			is_sig_exclusive = true
		elif w_roll < (w_rate + c_rate):
			var c_list: Array = w_spec.get("canon_species", []) as Array
			if not c_list.is_empty():
				chosen_w_sp = str(c_list[randi() % c_list.size()]).strip_edges().to_lower()
		if not chosen_w_sp.is_empty() and GameState != null and GameState.has_species(chosen_w_sp) and not is_starter_species(chosen_w_sp):
			var w_lv := randi_range(lv_bounds.x, lv_bounds.y)
			var w_odds := GameState.BOOSTED_SHINY_ODDS if is_sig_exclusive else shiny_odds
			var w_enc := GameState.prepare_wild_encounter(chosen_w_sp, w_lv, w_odds, force_shiny, is_sig_exclusive)
			w_enc["habitat_id"] = key
			w_enc["weather"] = GameState.current_overworld_weather
			w_enc["overworld_weather"] = active_w
			w_enc["time_phase"] = phase
			w_enc["is_nocturnal_roll"] = night_now
			w_enc["is_weather_exclusive"] = is_sig_exclusive
			w_enc["is_weather_override"] = true
			w_enc["weather_exclusive_source"] = active_w
			# 35% Wild Held Item chance (+15% Warm Amber-Tea buff / +25% Relic Finder Charm!)
			var h_items: Array = w_spec.get("held_items", []) as Array
			var h_chance: float = clampf(float(w_spec.get("held_chance", 0.35)) + (GameState.get_wild_held_item_bonus_chance() if GameState != null else 0.0), 0.0, 0.95)
			if not h_items.is_empty() and randf() < h_chance:
				w_enc["held_item"] = str(h_items[randi() % h_items.size()])
			return w_enc

	# 2. Safe non-starter fallback if a pool somehow resolves empty (logs warning, NEVER spawns a starter!)
	if pool.is_empty():
		push_warning("[HabitatEncounterTables] Effective pool empty for habitat '%s' — falling back to non-starter native 'microrapt'." % key)
		var fallback := GameState.prepare_wild_encounter("microrapt", 4, shiny_odds, force_shiny)
		fallback["habitat_id"] = key
		fallback["weather"] = GameState.current_overworld_weather
		fallback["overworld_weather"] = active_w
		fallback["time_phase"] = phase
		fallback["is_nocturnal_roll"] = night_now
		fallback["is_weather_exclusive"] = false
		return fallback

	var total_weight: int = 0
	for item in pool:
		total_weight += maxi(1, int(item.get("weight", 1)))

	var roll: int = randi() % maxi(1, total_weight)
	var accum: int = 0
	var chosen: Dictionary = pool[0]
	for item in pool:
		accum += maxi(1, int(item.get("weight", 1)))
		if roll < accum:
			chosen = item
			break

	var sp_id := str(chosen.get("species_id", "microrapt")).strip_edges().to_lower()
	if not is_original_mesozoic_species(sp_id):
		sp_id = _pick_ported_species_from_route_pool(zone_id, sp_id, key)
	if is_starter_species(sp_id) or (GameState != null and not GameState.has_species(sp_id)):
		push_warning("[HabitatEncounterTables] Invalid or starter roll '%s' in '%s' — substituting 'microrapt'." % [sp_id, key])
		sp_id = "microrapt"
	var min_lv := clampi(int(chosen.get("min_lvl", 3)), 1, GameState.MAX_LEVEL)
	var max_lv := clampi(int(chosen.get("max_lvl", min_lv)), min_lv, GameState.MAX_LEVEL)
	if zone_band_override.x > 0 and zone_band_override.y >= zone_band_override.x:
		min_lv = clampi(zone_band_override.x, 1, GameState.MAX_LEVEL)
		max_lv = clampi(zone_band_override.y, min_lv, GameState.MAX_LEVEL)
	var rolled_lv := randi_range(min_lv, max_lv)

	var encounter := GameState.prepare_wild_encounter(sp_id, rolled_lv, shiny_odds, force_shiny)
	encounter["habitat_id"] = key
	encounter["weather"] = GameState.current_overworld_weather
	encounter["overworld_weather"] = active_w
	encounter["time_phase"] = phase
	encounter["is_nocturnal_roll"] = night_now
	encounter["is_weather_exclusive"] = false
	encounter["time_filter_source"] = str(chosen.get("time_filter", "any"))

	# Subtle +10% wild held-item chance at Night (+15% Warm Amber-Tea buff / +25% Relic Finder Charm!)
	var cur_held := str(encounter.get("held_item", "")).strip_edges()
	var bonus_held_ch: float = (NIGHT_HELD_ITEM_BONUS if night_now else 0.0) + (GameState.get_wild_held_item_bonus_chance() if GameState != null else 0.0)
	if cur_held.is_empty() and bonus_held_ch > 0.0 and randf() < clampf(bonus_held_ch, 0.0, 0.95):
		encounter["held_item"] = NIGHT_WILD_HELD_ITEMS[randi() % NIGHT_WILD_HELD_ITEMS.size()]
	return encounter


# Gen 5 BW2 Shaking Grass Phenomenon Pool (XP-Pinatas + Rare Regional & Amber-Infused Natives; ZERO starters!)
const SHAKING_GRASS_PHENOMENON_POOL: Array[Dictionary] = [
	{ "species_id": "audino",      "weight": 30, "bonus_exp_mult": 1.75 },
	{ "species_id": "chansey",     "weight": 16, "bonus_exp_mult": 1.75 },
	{ "species_id": "archaoplume", "weight": 14, "bonus_exp_mult": 1.50 },
	{ "species_id": "gildodon",    "weight": 12, "bonus_exp_mult": 1.50 },
	{ "species_id": "eevee",       "weight": 12, "bonus_exp_mult": 1.50 },
	{ "species_id": "riolu",       "weight": 8,  "bonus_exp_mult": 1.50 },
	{ "species_id": "velorix",     "weight": 8,  "bonus_exp_mult": 1.50 },
]


static func roll_shaking_grass_encounter(
	zone_id: String = "cycad_trail",
	force_shiny: bool = false,
	hours_override: float = -1.0
) -> Dictionary:
	## Guaranteed Gen 5 BW2 Shaking Grass Phenomenon Encounter:
	## - XP-Pinata / Rare Pool (Audino, Chansey, rare amber-infused Mesozoic natives; zero starters)
	## - At least 2 guaranteed max IVs (31)
	## - Authentic 1/4096 modern Pokémon Shiny odds (3/4096 with Shiny Charm)
	## - >= 1.5x bonus EXP yield
	PortedDexLoader.ensure_loaded()
	var key := resolve_habitat_id(zone_id)
	var base_pool := get_effective_habitat_pool(key, hours_override)
	var lv_bounds := _compute_pool_level_bounds(base_pool, 5, 8)
	var sg_band_override := get_zone_level_band_override(zone_id)
	if sg_band_override.x > 0 and sg_band_override.y >= sg_band_override.x:
		lv_bounds = sg_band_override
	var is_early_zone := lv_bounds.y <= 10
	var rolled_lv := clampi(
		randi_range(lv_bounds.x, lv_bounds.y) if is_early_zone else randi_range(lv_bounds.x, lv_bounds.y + 1),
		3,
		GameState.MAX_LEVEL
	)

	var valid_pool: Array[Dictionary] = []
	var total_w: int = 0
	for item in SHAKING_GRASS_PHENOMENON_POOL:
		var sid := str(item.get("species_id", "")).strip_edges().to_lower()
		if sid.is_empty() or is_starter_species(sid):
			continue
		# Avoid dropping BST 466-540 Stage-2/apex natives into Lv. 5 starter routes via Shaking Grass
		if is_early_zone and sid in ["gildodon", "archaoplume", "velorix"]:
			continue
		if GameState != null and not GameState.has_species(sid):
			continue
		valid_pool.append(item)
		total_w += maxi(1, int(item.get("weight", 1)))

	var chosen: Dictionary = valid_pool[0] if not valid_pool.is_empty() else { "species_id": "audino", "bonus_exp_mult": 1.50 }
	if total_w > 0:
		var r := randi() % total_w
		var acc := 0
		for item in valid_pool:
			acc += maxi(1, int(item.get("weight", 1)))
			if r < acc:
				chosen = item
				break

	var sp_id := str(chosen.get("species_id", "audino")).strip_edges().to_lower()
	var enc := GameState.prepare_wild_encounter(sp_id, rolled_lv, GameState.BOOSTED_SHINY_ODDS, force_shiny, true)

	# Guarantee at least 2 max IVs (31) on distinct stats & recalculate derived stats cleanly!
	var ivs: Dictionary = (enc.get("ivs", {}) as Dictionary).duplicate(true)
	var stat_keys: Array[String] = ["hp", "atk", "def", "sp_atk", "sp_def", "spd"]
	stat_keys.shuffle()
	var maxed: int = 0
	for sk in stat_keys:
		if int(ivs.get(sk, 0)) >= 31:
			maxed += 1
	for sk in stat_keys:
		if maxed >= 2:
			break
		if int(ivs.get(sk, 0)) < 31:
			ivs[sk] = 31
			maxed += 1
	enc["ivs"] = ivs
	if GameState != null and GameState.has_method("_recalculate_member_stats"):
		GameState._recalculate_member_stats(enc)
		enc["hp"] = int(enc.get("max_hp", enc.get("hp", 20)))

	var exp_mult: float = maxf(1.5, float(chosen.get("bonus_exp_mult", 1.5)))
	enc["habitat_id"] = key
	enc["weather"] = GameState.current_overworld_weather
	enc["time_phase"] = get_active_phase(hours_override)
	enc["is_shaking_grass_phenomenon"] = true
	enc["phenomenon_type"] = "shaking_grass"
	enc["bonus_exp_multiplier"] = exp_mult
	enc["guaranteed_max_ivs"] = maxed
	return enc


static func _is_nocturnal_leaning_species(species_id: String) -> bool:
	if GameState == null or species_id.is_empty():
		return false
	if species_id in ["amberglow", "velorix", "pteravolt", "sapshell", "cryodon", "zubat", "hoothoot", "spinarak", "gastly", "chinchou", "lanturn", "staryu", "houndour", "sneasel", "deino"]:
		return true
	var meta: Dictionary = GameState.get_species_data(species_id) as Dictionary
	var types: Variant = meta.get("types", [])
	if types is Array:
		for raw_t in (types as Array):
			if NOCTURNAL_BOOSTED_TYPES.has(str(raw_t)):
				return true
	return false
