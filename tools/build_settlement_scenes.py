"""
Data-Driven Kindle Isles Overworld Settlement & Route Rest-House Scene Builder.
Generates dedicated, boot-safe OverworldZone2D .tscn scenes for all new Volcanic Ring towns
and mid-route Rest Houses using modular res://scenes/world/buildings/*.tscn prefabs,
zero-overlap coordinates, Y-sorted YSortEntities, bronze building signs, NPCs, and bidirectional warps.
"""

import json
from pathlib import Path

PROJECT_ROOT = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot")
OVERWORLD_DIR = PROJECT_ROOT / "scenes" / "overworld"
LAYOUTS_JSON = PROJECT_ROOT / "data" / "town_layouts.json"


# Hand-tuned spacious zero-overlap layouts for the 8 dedicated new towns + 2 route rest houses
TOWN_SCENE_CONFIGS = {
    "ashcradle": {
        "node_name": "Ashcradle",
        "zone_id": "ashcradle",
        "display_name": "Ashcradle",
        "subtitle": "Inner West Foothills • Trial III: Warden Garrick",
        "era_theme": "Triassic",
        "biome_palette": "volcanic_caldera",
        "habitat_id": "basalt_caldera",
        "default_spawn_id": "AshcradleSpawn",
        "map_w": 50, "map_h": 36,
        "use_skybridge": False,
        "spawns": [
            ("AshcradleSpawn", 400, 316),
            ("FromSparkcrag", 400, 504),
            ("FromBogstilt", 400, 76),
        ],
        "warps": [
            ("SouthToSparkcrag", 400, 558, (56, 24), "res://scenes/overworld/sparkcrag_city.tscn", "SparkcragSpawn", "amber_marsh"),
            ("NorthToBogstilt", 400, 18, (56, 24), "res://scenes/overworld/bogstilt.tscn", "FromAshcradle", "sunlit_canopy"),
        ],
        "buildings": [
            ("ArenaCaldera", "ArenaCaldera.tscn", 400, 156, "ashcradle_caldera_arena", "CALDERA ARENA (TRIAL III)", "TRIAL III", "res://overworld/interiors/trial_arena_interior.tscn", "trial_03_garrick",
             "Caldera Arena — Apex Trial III led by Warden Garrick (Ground / Fire)."),
            ("HotSpringMedBay", "MedBay.tscn", 180, 248, "ashcradle_med_bay", "HOT-SPRING MED-BAY", "HOT-SPRING MED", "res://overworld/interiors/med_bay_interior.tscn", "",
             "Hot-Spring Med-Bay — Steaming volcanic mineral springs restore your whole party."),
            ("EmberSmithTutor", "ApricornSmithy.tscn", 620, 248, "ashcradle_ember_smith", "EMBER SMITH TUTOR", "EMBER SMITH", "res://overworld/interiors/residence_workshop_interior.tscn", "",
             "Ember Smith's Forge — Teaches rare fiery Move Tutor techniques."),
            ("FoothillCottageW", "CottageSmall.tscn", 204, 432, "ashcradle_cottage_west", "FOOTHILL COTTAGE", "COTTAGE", "res://overworld/interiors/residence_workshop_interior.tscn", "",
             "Foothill Cottage — Geothermal floor vents keep this stone cottage cozy."),
            ("FoothillCottageE", "CottageSmall.tscn", 596, 432, "ashcradle_cottage_east", "CALDERA SCOUT HOUSE", "SCOUT HOUSE", "res://overworld/interiors/residence_workshop_interior.tscn", "",
             "Caldera Scout Cottage — Tracks the Caldera Ridge Pass shortcut to Rimwatch Camp."),
        ],
        "npcs": [
            ("AshcradleSmithGuide", 336, 308, "Ember Scout Ren", "ranger", "Warden Garrick's Caldera Arena shakes the floor every volley! Bring Water or Grass moves."),
            ("AshcradleBathKeeper", 244, 336, "Spring Keeper Mako", "scientist", "Our geothermal springs feed directly from the Worldhearth magma veins."),
        ],
        "ambient_creatures": [("kindlony", "Foothill Kindlony", 472, 332)],
        "berry_trees": [("tree_ashcradle_01", "oran_sap_berry", 112, 352)],
        "campsite": None,
        "ferry_terminal": None,
        "research_board": (316, 260, "ASHCRADLE RESEARCH & QUEST BOARD"),
    },
    "bogstilt": {
        "node_name": "Bogstilt",
        "zone_id": "bogstilt",
        "display_name": "Bogstilt",
        "subtitle": "Northwest Jurassic Stilt-Marsh • Trial IV: Warden Soren",
        "era_theme": "Jurassic",
        "biome_palette": "jurassic_hub",
        "habitat_id": "sunlit_canopy",
        "default_spawn_id": "BogstiltSpawn",
        "map_w": 52, "map_h": 36,
        "use_skybridge": True,
        "spawns": [
            ("BogstiltSpawn", 416, 316),
            ("FromAshcradle", 416, 504),
            ("FromMirewatch", 756, 296),
        ],
        "warps": [
            ("SouthToAshcradle", 416, 558, (56, 24), "res://scenes/overworld/ashcradle.tscn", "FromBogstilt", "basalt_caldera"),
            ("EastToMirewatchRest", 814, 296, (24, 56), "res://scenes/overworld/route_rest_mirewatch.tscn", "FromBogstilt", "sunlit_canopy"),
        ],
        "buildings": [
            ("ArenaMire", "ArenaMire.tscn", 416, 152, "bogstilt_mire_arena", "MIRE ARENA (TRIAL IV)", "TRIAL IV", "res://overworld/interiors/trial_arena_interior.tscn", "trial_04_soren",
             "Mire Arena — Apex Trial IV led by Warden Soren (Water / Poison)."),
            ("BogstiltMedBay", "MedBay.tscn", 184, 244, "bogstilt_med_bay", "BOGSTILT MED-BAY", "MED-BAY", "res://overworld/interiors/med_bay_interior.tscn", "",
             "Bogstilt Med-Bay — Free healing, Antidotes & Quest Board atop cedar pilings."),
            ("HerbalistHut", "StiltHouse.tscn", 648, 244, "bogstilt_herbalist_hut", "HERBALIST HUT", "HERBALIST", "res://overworld/interiors/residence_workshop_interior.tscn", "",
             "Marsh Herbalist Hut — Brews bitter marsh remedies & revival roots."),
            ("StiltHouseWest", "StiltHouse.tscn", 184, 432, "bogstilt_stilt_west", "CYPRESS STILT-HOUSE", "STILT-HOUSE", "res://overworld/interiors/residence_workshop_interior.tscn", "",
             "Cypress Stilt-House — Elevated above the glowing Jurassic amber marsh."),
            ("StiltHouseCenter", "StiltHouse.tscn", 416, 440, "bogstilt_stilt_center", "ANGLER STILT-HOUSE", "STILT-HOUSE", "res://overworld/interiors/residence_workshop_interior.tscn", "",
             "Bayou Angler's Stilt-House — Great catches hide beneath the misty reeds."),
            ("StiltHouseEast", "StiltHouse.tscn", 648, 432, "bogstilt_stilt_east", "CAMPFIRE DOCK HOUSE", "STILT-HOUSE", "res://overworld/interiors/residence_workshop_interior.tscn", "",
             "Kindle Campfire Dock — Rest beside the lantern marsh before heading east to Frosthearth."),
        ],
        "npcs": [
            ("BogstiltRanger", 352, 308, "Marsh Ranger Pip", "ranger", "East across the boardwalks lies Mirewatch Campfire Cabin—a cozy stop on the way to Frosthearth!"),
        ],
        "ambient_creatures": [("finnyx", "Bayou Finnyx", 488, 326)],
        "berry_trees": [("tree_bogstilt_01", "lum_amber_berry", 112, 344)],
        "campsite": ("BogstiltCampfireDock", 536, 332, "bogstilt_dock_camp"),
        "ferry_terminal": None,
        "research_board": (318, 260, "BOGSTILT MARSH QUEST BOARD"),
    },
    "tideglass_cove": {
        "node_name": "TideglassCove",
        "zone_id": "tideglass_cove",
        "display_name": "Tideglass Cove",
        "subtitle": "Northeast Reef Harbor City • Trial V: Warden Yara",
        "era_theme": "Jurassic",
        "biome_palette": "prism_coast",
        "habitat_id": "tidepool_coast",
        "default_spawn_id": "TideglassCoveSpawn",
        "map_w": 54, "map_h": 36,
        "use_skybridge": False,
        "spawns": [
            ("TideglassCoveSpawn", 432, 316),
            ("FromFrosthearth", 76, 296),
            ("FromCycadSpire", 432, 512),
        ],
        "warps": [
            ("WestToFrosthearth", 18, 296, (24, 56), "res://scenes/overworld/frosthearth.tscn", "FromTideglass", "obsidian_peak"),
            ("SouthToCycadSpire", 432, 558, (56, 24), "res://scenes/overworld/cycad_spire.tscn", "FromTideglass", "sunlit_canopy"),
        ],
        "buildings": [
            ("ReefArena", "ArenaReef.tscn", 432, 148, "tideglass_reef_arena", "REEF ARENA (TRIAL V)", "REEF ARENA", "res://overworld/interiors/trial_arena_interior.tscn", "trial_05_yara",
             "Reef Arena — Apex Trial V led by Warden Yara (Reef / Water-Marine)."),
            ("TideglassBattleDojo", "BattleDojo.tscn", 188, 248, "tideglass_battle_dojo", "TIDEGLASS BATTLE DOJO", "BATTLE DOJO", "res://overworld/interiors/battle_dojo_interior.tscn", "",
             "Tideglass Battle Dojo — Sparring drills, Dodge/Guard mastery & Warden rematches!"),
            ("MaritimeMuseum", "MaritimeMuseum.tscn", 676, 248, "tideglass_maritime_museum", "MARITIME MUSEUM", "TROPHY MUSEUM", "res://overworld/interiors/residence_workshop_interior.tscn", "",
             "Trophy Room & Maritime Museum — Houses ancient reef fossils & Kindle Isles Apex Crests."),
            ("CoveMedBay", "MedBay.tscn", 188, 436, "tideglass_med_bay", "TIDEGLASS MED-BAY", "MED-BAY", "res://overworld/interiors/med_bay_interior.tscn", "",
             "Tideglass Med-Bay — Free Partner Restoration, AmberBox & Regional Quest Board."),
            ("HarborMart", "Mart.tscn", 432, 440, "tideglass_harbor_mart", "HARBOR MART", "HARBOR MART", "res://overworld/interiors/tech_mart_interior.tscn", "",
             "Harbor Mart — Dive Balls, Net Balls, Potions, Repels & Maritime Relics."),
            ("CoastalFerryDock", "FerryDock.tscn", 676, 436, "tideglass_ferry_dock", "COASTAL FERRY DOCK", "FERRY DOCK", "res://overworld/interiors/residence_workshop_interior.tscn", "",
             "Tideglass Ferry Dock — Direct express sailings back to Basalt Haven's southwest harbor!"),
        ],
        "npcs": [
            ("TideglassCaptain", 552, 326, "Harbor Captain Nori", "ranger", "Welcome to Tideglass Cove! Our express ferry sails right back to Basalt Haven whenever you wish."),
            ("TideglassCurator", 552, 232, "Curator Lyra", "scientist", "The Maritime Museum celebrates every Apex Crest and revived marine fossil of the Kindle Isles!"),
            ("TideglassDojoDisciple", 296, 256, "Dojo Disciple Kai", "scout_male", "Master your Perfect Guard inside the Battle Dojo before challenging Warden Yara at the Reef Arena!"),
        ],
        "ambient_creatures": [("finnyx", "Harbor Finnyx", 344, 344)],
        "berry_trees": [("tree_tideglass_01", "oran_sap_berry", 104, 348)],
        "campsite": None,
        "ferry_terminal": ("TideglassBasaltFerry", 756, 444, "res://scenes/overworld/basalt_haven.tscn", "BasaltHavenSpawn"),
        "research_board": (342, 314, "TIDEGLASS COVE HARBOR QUEST BOARD"),
    },
    "frosthearth": {
        "node_name": "Frosthearth",
        "zone_id": "frosthearth",
        "display_name": "Frosthearth",
        "subtitle": "Far North Glacial Ridge • Trial VI: Warden Cael",
        "era_theme": "Jurassic",
        "biome_palette": "glacier_vault",
        "habitat_id": "obsidian_peak",
        "default_spawn_id": "FrosthearthSpawn",
        "map_w": 52, "map_h": 36,
        "use_skybridge": False,
        "spawns": [
            ("FrosthearthSpawn", 416, 316),
            ("FromMirewatch", 76, 296),
            ("FromTideglass", 756, 296),
            ("FromCanopyRest", 416, 512),
        ],
        "warps": [
            ("WestToMirewatchRest", 18, 296, (24, 56), "res://scenes/overworld/route_rest_mirewatch.tscn", "FromFrosthearth", "sunlit_canopy"),
            ("EastToTideglassCove", 814, 296, (24, 56), "res://scenes/overworld/tideglass_cove.tscn", "FromFrosthearth", "tidepool_coast"),
            ("SouthToCanopyRest", 416, 558, (56, 24), "res://scenes/overworld/route_rest_canopy.tscn", "FromFrosthearth", "sunlit_canopy"),
        ],
        "buildings": [
            ("GlacierArena", "ArenaGlacier.tscn", 416, 148, "frosthearth_glacier_arena", "GLACIER ARENA (TRIAL VI)", "GLACIER ARENA", "res://overworld/interiors/trial_arena_interior.tscn", "trial_06_cael",
             "Glacier Arena — Apex Trial VI led by Warden Cael (Glacier / Ice-Frost)."),
            ("FrosthearthMedBay", "MedBay.tscn", 184, 244, "frosthearth_med_bay", "FROSTHEARTH MED-BAY", "MED-BAY", "res://overworld/interiors/med_bay_interior.tscn", "",
             "Frosthearth Med-Bay — Geothermal heated tiles warm frozen partners immediately."),
            ("CircuitCouncilOutpost", "CitadelHouse.tscn", 648, 244, "frosthearth_council_outpost", "CIRCUIT COUNCIL OUTPOST", "COUNCIL OUTPOST", "res://overworld/interiors/residence_workshop_interior.tscn", "",
             "Circuit Council Outpost — Issues Obsidian Cliff Claw permits for Act III cliffs."),
            ("LonghouseWest", "ThermalLonghouse.tscn", 184, 436, "frosthearth_longhouse_w", "WEST THERMAL LONGHOUSE", "LONGHOUSE", "res://overworld/interiors/residence_workshop_interior.tscn", "",
             "Thermal Longhouse — Steaming volcanic vents pipe warmth through every timber beam."),
            ("LonghouseCenter", "ThermalLonghouse.tscn", 416, 440, "frosthearth_longhouse_c", "HEARTH LONGHOUSE", "LONGHOUSE", "res://overworld/interiors/residence_workshop_interior.tscn", "",
             "Hearth Longhouse — Highland mountaineers share hot amber broth inside."),
            ("LonghouseEast", "ThermalLonghouse.tscn", 648, 436, "frosthearth_longhouse_e", "EAST THERMAL LONGHOUSE", "LONGHOUSE", "res://overworld/interiors/residence_workshop_interior.tscn", "",
             "East Longhouse — Overlooks both Tideglass Cove and the southern Canopy trail."),
        ],
        "npcs": [
            ("FrosthearthClimber", 344, 308, "Alpine Scout Tor", "ranger", "Take the southern trail past the Canopy Rest Cabin to reach Cycad Spire, or head east to Tideglass Cove!"),
        ],
        "ambient_creatures": [("tricerock", "Ridge Tricerock", 488, 336)],
        "berry_trees": [("tree_frosthearth_01", "amber_sitrus_berry", 112, 344)],
        "campsite": None,
        "ferry_terminal": None,
        "research_board": (318, 260, "FROSTHEARTH HIGHLAND QUEST BOARD"),
    },
    "cycad_spire": {
        "node_name": "CycadSpire",
        "zone_id": "cycad_spire",
        "display_name": "Cycad Spire",
        "subtitle": "East Canopy Jungle Sanctuary • Trial VII: Warden Orin",
        "era_theme": "Cretaceous",
        "biome_palette": "jurassic_canopy",
        "habitat_id": "sunlit_canopy",
        "default_spawn_id": "CycadSpireSpawn",
        "map_w": 54, "map_h": 36,
        "use_skybridge": False,
        "spawns": [
            ("CycadSpireSpawn", 432, 316),
            ("FromTideglass", 432, 76),
            ("FromCanopyRest", 76, 296),
            ("FromDrakeperch", 432, 512),
        ],
        "warps": [
            ("NorthToTideglassCove", 432, 18, (56, 24), "res://scenes/overworld/tideglass_cove.tscn", "FromCycadSpire", "tidepool_coast"),
            ("WestToCanopyRest", 18, 296, (24, 56), "res://scenes/overworld/route_rest_canopy.tscn", "FromCycadSpire", "sunlit_canopy"),
            ("SouthToDrakeperch", 432, 558, (56, 24), "res://scenes/overworld/drakeperch.tscn", "FromCycadSpire", "obsidian_peak"),
        ],
        "buildings": [
            ("CanopyArena", "ArenaCanopy.tscn", 432, 148, "cycad_canopy_arena", "CANOPY ARENA (TRIAL VII)", "CANOPY ARENA", "res://overworld/interiors/trial_arena_interior.tscn", "trial_07_orin",
             "Canopy Arena — Apex Trial VII led by Warden Orin (Canopy / Grass-Verdant)."),
            ("FuseCrucibleLab", "FuseCrucibleLab.tscn", 188, 248, "cycad_fuse_crucible_lab", "FUSE CRUCIBLE LAB", "FUSE CRUCIBLE", "res://overworld/valencius_lab_interior.tscn", "",
             "Fuse Crucible & Resonance Splicer Lab — Ethical DNA Splicing, Previews & DNA Reversal."),
            ("RareRelicTrader", "Mart.tscn", 676, 248, "cycad_rare_relic_trader", "RARE RELIC TRADER", "RELIC TRADER", "res://overworld/interiors/tech_mart_interior.tscn", "",
             "Rare Relic Trader — Stocks Resonance Splicers, DNA Reversers & Held Relics."),
            ("CanopyTreehouseW", "CanopyTreehouse.tscn", 188, 438, "cycad_treehouse_west", "WEST CANOPY TREEHOUSE", "TREEHOUSE", "res://overworld/interiors/residence_workshop_interior.tscn", "",
             "Canopy Treehouse — Woven amidst towering Cretaceous cycad trunks."),
            ("CanopyTreehouseC", "CanopyTreehouse.tscn", 432, 442, "cycad_treehouse_center", "ELDER TREEHOUSE", "TREEHOUSE", "res://overworld/interiors/residence_workshop_interior.tscn", "",
             "Elder Botanist Treehouse — Preserves ancient pollen & forest Accord lore."),
            ("CanopyTreehouseE", "CanopyTreehouse.tscn", 676, 438, "cycad_treehouse_east", "EAST CANOPY TREEHOUSE", "TREEHOUSE", "res://overworld/interiors/residence_workshop_interior.tscn", "",
             "Canopy Lookout Treehouse — Watches over the Talonshear cliff path to Drakeperch."),
        ],
        "npcs": [
            ("CycadSplicerDr", 296, 260, "Dr. Maris (Splicer Lab)", "scientist", "Inside the Fuse Crucible Lab you can preview A/B vs B/A fusions before spending a single Splicer!"),
            ("CycadBotanist", 548, 324, "Canopy Warden Scout", "scout_female", "Warden Orin's Canopy Arena blooms with spore mist—keep Fire and Flying moves ready!"),
        ],
        "ambient_creatures": [("cycylo", "Canopy Cycylo", 348, 344)],
        "berry_trees": [("tree_cycad_01", "lum_amber_berry", 104, 348)],
        "campsite": None,
        "ferry_terminal": None,
        "research_board": (548, 256, "CYCAD SPIRE CANOPY QUEST BOARD"),
    },
    "drakeperch": {
        "node_name": "Drakeperch",
        "zone_id": "drakeperch",
        "display_name": "Drakeperch",
        "subtitle": "Southeast Citadel Cliffs • Trial VIII: Warden Draka",
        "era_theme": "Cretaceous",
        "biome_palette": "kpg_spire",
        "habitat_id": "obsidian_peak",
        "default_spawn_id": "DrakeperchSpawn",
        "map_w": 54, "map_h": 36,
        "use_skybridge": True,
        "spawns": [
            ("DrakeperchSpawn", 432, 316),
            ("FromCycadSpire", 432, 76),
            ("FromRimwatch", 76, 296),
        ],
        "warps": [
            ("NorthToCycadSpire", 432, 18, (56, 24), "res://scenes/overworld/cycad_spire.tscn", "FromDrakeperch", "sunlit_canopy"),
            ("WestToRimwatchCamp", 18, 296, (24, 56), "res://scenes/overworld/rimwatch_camp.tscn", "FromDrakeperch", "obsidian_peak"),
        ],
        "buildings": [
            ("ApexArena", "ArenaApex.tscn", 432, 148, "drakeperch_apex_arena", "APEX ARENA (TRIAL VIII)", "APEX ARENA", "res://overworld/interiors/trial_arena_interior.tscn", "trial_08_draka",
             "Apex Arena — Final Trial VIII led by Warden Draka (Dragon / Steel)."),
            ("DrakeperchMedBay", "MedBay.tscn", 188, 244, "drakeperch_med_bay", "DRAKEPERCH MED-BAY", "MED-BAY", "res://overworld/interiors/med_bay_interior.tscn", "",
             "Drakeperch Citadel Med-Bay — Full revitalization atop the southeast basalt cliffs."),
            ("EliteMart", "Mart.tscn", 676, 244, "drakeperch_elite_mart", "DRAKEPERCH ELITE MART", "ELITE MART", "res://overworld/interiors/tech_mart_interior.tscn", "",
             "Elite Mart — Ultra Balls, Max Potions, Full Restores, Nature Mints & TMs."),
            ("VeteranTrainerLodge", "CitadelHouse.tscn", 188, 438, "drakeperch_veteran_lodge", "VETERAN TRAINER LODGE", "VETERAN LODGE", "res://overworld/interiors/battle_dojo_interior.tscn", "",
             "Veteran Trainer Lodge — Ace challengers hone teams before Rimwatch Camp."),
            ("CitadelHouseCenter", "CitadelHouse.tscn", 432, 442, "drakeperch_citadel_c", "CITADEL HOUSE", "CITADEL HOUSE", "res://overworld/interiors/residence_workshop_interior.tscn", "",
             "Citadel Residence — Carved basalt battlements built against cliff gales."),
            ("CitadelHouseEast", "CitadelHouse.tscn", 676, 438, "drakeperch_citadel_e", "CLIFF AERIE HOUSE", "CITADEL HOUSE", "res://overworld/interiors/residence_workshop_interior.tscn", "",
             "Cliff Aerie House — Pterosaur roost overlooking the entire southern Volcanic Ring."),
        ],
        "npcs": [
            ("DrakeperchVeteran", 344, 308, "Veteran Ace Kira", "ranger", "Earn Warden Draka's Apex Emblem here to unlock the skybridge west to Rimwatch Camp!"),
        ],
        "ambient_creatures": [("archaoplume", "Aerie Archaeo", 516, 336)],
        "berry_trees": [("tree_drakeperch_01", "swift_salac_berry", 104, 348)],
        "campsite": None,
        "ferry_terminal": None,
        "research_board": (548, 260, "DRAKEPERCH CITADEL QUEST BOARD"),
    },
    "rimwatch_camp": {
        "node_name": "RimwatchCamp",
        "zone_id": "rimwatch_camp",
        "display_name": "Rimwatch Camp",
        "subtitle": "Caldera Rim Endgame Hub • Battle Tower & Tournament",
        "era_theme": "Cretaceous",
        "biome_palette": "citadel_obsidian",
        "habitat_id": "obsidian_peak",
        "default_spawn_id": "RimwatchCampSpawn",
        "map_w": 52, "map_h": 36,
        "use_skybridge": True,
        "spawns": [
            ("RimwatchCampSpawn", 416, 316),
            ("FromDrakeperch", 756, 296),
            ("FromGeyserwind", 416, 76),
            ("FromAshcradlePass", 76, 296),
        ],
        "warps": [
            ("EastToDrakeperch", 814, 296, (24, 56), "res://scenes/overworld/drakeperch.tscn", "FromRimwatch", "obsidian_peak"),
            ("NorthToGeyserwindHall", 416, 18, (56, 24), "res://scenes/overworld/geyserwind_hall.tscn", "FromRimwatch", "obsidian_peak"),
            ("WestCalderaRidgePass", 18, 296, (24, 56), "res://scenes/overworld/ashcradle.tscn", "AshcradleSpawn", "basalt_caldera"),
        ],
        "buildings": [
            ("BattleTower", "BattleTower.tscn", 416, 152, "rimwatch_battle_tower", "KINDLE BATTLE TOWER", "BATTLE TOWER", "res://overworld/epoch_citadel_hub.tscn", "",
             "Kindle Isles Battle Tower — Climb Sudden Death & Draft Rental ladders for BP!"),
            ("TournamentTent", "TournamentTent.tscn", 188, 252, "rimwatch_tournament_tent", "TOURNAMENT TENT", "TOURNAMENT", "res://overworld/interiors/battle_dojo_interior.tscn", "",
             "Catch & Evolve Tournament Tent — 3-round bracket tournaments & rare ribbons!"),
            ("ExpeditionMedBay", "MedBay.tscn", 644, 252, "rimwatch_med_bay", "EXPEDITION MED-BAY", "MED-BAY", "res://overworld/interiors/med_bay_interior.tscn", "",
             "Expedition Med-Bay — Final healing & AmberBox prep before Geyserwind Hall."),
            ("ExpeditionSupplyTent", "SupplyTent.tscn", 204, 436, "rimwatch_supply_tent", "EXPEDITION SUPPLY TENT", "SUPPLY TENT", "res://overworld/interiors/tech_mart_interior.tscn", "",
             "Expedition Supply Tent — Full Restores, Max Revives, Ultra Balls & Battle Items."),
            ("RimwatchCampCabin", "RouteCampfireCabin.tscn", 628, 436, "rimwatch_camp_cabin", "RIMWATCH CAMPFIRE", "CAMPFIRE", "res://overworld/interiors/residence_workshop_interior.tscn", "",
             "Rimwatch Campfire Outpost — Cook Apex Stew & boost party friendship before the League!"),
        ],
        "npcs": [
            ("RimwatchDirector", 328, 308, "Tower Steward Veyra", "scientist", "Welcome to Rimwatch Camp! Challenge the Battle Tower, enter the Tournament Tent, or march north to Geyserwind Hall!"),
            ("RimwatchScout", 516, 328, "Caldera Ranger Bram", "ranger", "West down Caldera Ridge Pass is a swift backtracking shortcut straight back to Ashcradle!"),
        ],
        "ambient_creatures": [("pyrodon", "Rimwatch Pyrodon", 488, 384)],
        "berry_trees": [("tree_rimwatch_01", "lum_amber_berry", 104, 348)],
        "campsite": ("RimwatchPlazaCampfire", 416, 396, "rimwatch_plaza_camp"),
        "ferry_terminal": None,
        "research_board": (536, 260, "RIMWATCH ENDGAME QUEST BOARD"),
    },
    "geyserwind_hall": {
        "node_name": "GeyserwindHall",
        "zone_id": "geyserwind_hall",
        "display_name": "Geyserwind Hall & The Worldhearth",
        "subtitle": "Center Volcano Peak • Apex League Finale",
        "era_theme": "Cretaceous",
        "biome_palette": "volcanic_caldera",
        "habitat_id": "obsidian_peak",
        "default_spawn_id": "GeyserwindHallSpawn",
        "map_w": 48, "map_h": 34,
        "use_skybridge": True,
        "spawns": [
            ("GeyserwindHallSpawn", 384, 328),
            ("FromRimwatch", 384, 484),
        ],
        "warps": [
            ("SouthToRimwatchCamp", 384, 526, (56, 24), "res://scenes/overworld/rimwatch_camp.tscn", "FromGeyserwind", "obsidian_peak"),
        ],
        "buildings": [
            ("ApexLeagueChamber", "GeyserwindHall.tscn", 384, 160, "worldhearth_geyserwind_hall", "APEX LEAGUE CHAMBER", "GEYSERWIND HALL", "res://overworld/epoch_citadel_hub.tscn", "",
             "Geyserwind Hall — Apex League Chamber & Circuit Council Champions."),
            ("AccordSanctum", "FuseCrucibleLab.tscn", 176, 296, "worldhearth_accord_sanctum", "THE ACCORD SANCTUM", "ACCORD SANCTUM", "res://overworld/apex_observatory.tscn", "",
             "The Accord Sanctum — Monument to the Three Legendary Fossils of the Kindle Isles."),
            ("SummitHealingShrine", "MedBay.tscn", 592, 296, "worldhearth_healing_shrine", "SUMMIT HEALING SHRINE", "HEALING SHRINE", "res://overworld/interiors/med_bay_interior.tscn", "",
             "Summit Healing Shrine — Restores your party completely before the Championship!"),
        ],
        "npcs": [
            ("WorldhearthHerald", 328, 320, "Grand Herald Aurel", "scientist", "You stand atop The Worldhearth! Heal at the eastern shrine before stepping inside Geyserwind Hall."),
        ],
        "ambient_creatures": [("velorix", "Summit Velorix", 456, 332)],
        "berry_trees": [],
        "campsite": None,
        "ferry_terminal": None,
        "research_board": None,
    },
    # --- Mid-Route Long-Trek Rest Houses (RouteCampfireCabin.tscn) ---
    "route_rest_mirewatch": {
        "node_name": "RouteRestMirewatch",
        "zone_id": "route_rest_mirewatch",
        "display_name": "Route 6 — Mirewatch Rest Cabin",
        "subtitle": "Bogstilt -> Frosthearth Mid-Route Campfire Cabin",
        "era_theme": "Jurassic",
        "biome_palette": "jurassic_hub",
        "habitat_id": "sunlit_canopy",
        "default_spawn_id": "MirewatchRestSpawn",
        "map_w": 40, "map_h": 28,
        "use_skybridge": False,
        "spawns": [
            ("MirewatchRestSpawn", 320, 256),
            ("FromBogstilt", 72, 224),
            ("FromFrosthearth", 568, 224),
        ],
        "warps": [
            ("WestToBogstilt", 18, 224, (24, 56), "res://scenes/overworld/bogstilt.tscn", "FromMirewatch", "sunlit_canopy"),
            ("EastToFrosthearth", 622, 224, (24, 56), "res://scenes/overworld/frosthearth.tscn", "FromMirewatch", "obsidian_peak"),
        ],
        "buildings": [
            ("MirewatchCabin", "RouteCampfireCabin.tscn", 320, 176, "rh_mirewatch_cabin", "MIREWATCH CAMPFIRE CABIN", "REST CABIN", "res://overworld/interiors/med_bay_interior.tscn", "",
             "Mirewatch Campfire Cabin — Free party recovery & warm stew halfway between Bogstilt and Frosthearth!"),
        ],
        "npcs": [
            ("MirewatchKeeper", 244, 240, "Trail Keeper Oren", "ranger", "Long trek from Bogstilt to Frosthearth! Warm up by the campfire or heal inside the cabin."),
        ],
        "ambient_creatures": [("trilobug", "Trail Trilobug", 408, 260)],
        "berry_trees": [("tree_mirewatch_01", "oran_sap_berry", 148, 320)],
        "campsite": ("MirewatchCampfireSpot", 412, 196, "route6_mirewatch_camp"),
        "ferry_terminal": None,
        "research_board": None,
    },
    "route_rest_canopy": {
        "node_name": "RouteRestCanopy",
        "zone_id": "route_rest_canopy",
        "display_name": "Route 8 — Canopy Rest Cabin",
        "subtitle": "Frosthearth -> Cycad Spire Highland Campfire Cabin",
        "era_theme": "Cretaceous",
        "biome_palette": "jurassic_canopy",
        "habitat_id": "sunlit_canopy",
        "default_spawn_id": "CanopyRestSpawn",
        "map_w": 40, "map_h": 28,
        "use_skybridge": False,
        "spawns": [
            ("CanopyRestSpawn", 320, 256),
            ("FromFrosthearth", 320, 76),
            ("FromCycadSpire", 320, 384),
        ],
        "warps": [
            ("NorthToFrosthearth", 320, 18, (56, 24), "res://scenes/overworld/frosthearth.tscn", "FromCanopyRest", "obsidian_peak"),
            ("SouthToCycadSpire", 320, 430, (56, 24), "res://scenes/overworld/cycad_spire.tscn", "FromCanopyRest", "sunlit_canopy"),
        ],
        "buildings": [
            ("CanopyCabin", "RouteCampfireCabin.tscn", 320, 176, "rh_canopy_tent", "CANOPY CAMPFIRE CABIN", "REST CABIN", "res://overworld/interiors/med_bay_interior.tscn", "",
             "Canopy Campfire Cabin — Ranger rest house midway along the Frosthearth -> Cycad Spire highland descent."),
        ],
        "npcs": [
            ("CanopyKeeper", 244, 240, "Ranger Tala", "scout_female", "South leads straight into Cycad Spire's ancient jungle and the Fuse Crucible Lab!"),
        ],
        "ambient_creatures": [("microrapt", "Canopy Microrapt", 412, 260)],
        "berry_trees": [("tree_canopy_rest_01", "amber_sitrus_berry", 148, 320)],
        "campsite": ("CanopyRestCampfireSpot", 412, 196, "route8_canopy_camp"),
        "ferry_terminal": None,
        "research_board": None,
    },
}


def generate_town_scene(key: str, cfg: dict) -> None:
    ext_res = [
        ("zone", "Script", "res://overworld/overworld_zone_2d.gd"),
        ("atmo", "Script", "res://overworld/overworld_atmosphere.gd"),
        ("warp", "Script", "res://scripts/world/overworld_warp.gd"),
        ("lore", "Script", "res://overworld/dynamic_lore_npc.gd"),
        ("ambcritter", "Script", "res://overworld/ambient_town_creature.gd"),
    ]
    if cfg.get("berry_trees"):
        ext_res.append(("berry", "Script", "res://overworld/berry_tree.gd"))
    if cfg.get("campsite"):
        ext_res.append(("camp", "Script", "res://overworld/route_campsite_spot.gd"))
    if cfg.get("ferry_terminal"):
        ext_res.append(("ferry", "Script", "res://overworld/conduit_ferry_terminal.gd"))
    if cfg.get("research_board"):
        ext_res.append(("research", "Script", "res://overworld/research_board_kiosk.gd"))

    prefab_ids = {}
    for b in cfg["buildings"]:
        pf = b[1]
        if pf not in prefab_ids:
            pid = f"pf_{len(prefab_ids) + 1}"
            prefab_ids[pf] = pid
            ext_res.append((pid, "PackedScene", f"res://scenes/world/buildings/{pf}"))

    sub_res = []
    for idx, w in enumerate(cfg["warps"]):
        sub_res.append((f"Rect_Warp_{idx}", w[3][0], w[3][1]))

    load_steps = len(ext_res) + len(sub_res) + 1
    lines = [f"[gd_scene load_steps={load_steps} format=3]", ""]
    for rid, rtype, rpath in ext_res:
        lines.append(f'[ext_resource type="{rtype}" path="{rpath}" id="{rid}"]')
    lines.append("")
    for sid, sw, sh in sub_res:
        lines.append(f'[sub_resource type="RectangleShape2D" id="{sid}"]')
        lines.append(f"size = Vector2({sw}, {sh})")
    lines.append("")

    mw, mh = cfg["map_w"], cfg["map_h"]
    eff_w, eff_h = mw * 16, mh * 16
    lines += [
        f'[node name="{cfg["node_name"]}" type="Node2D"]',
        "texture_filter = 1",
        'script = ExtResource("zone")',
        f'zone_id = "{cfg["zone_id"]}"',
        f'display_name = "{cfg["display_name"]}"',
        f'subtitle = "{cfg["subtitle"]}"',
        f'era_theme = "{cfg["era_theme"]}"',
        f'biome_palette = "{cfg["biome_palette"]}"',
        f'habitat_id = "{cfg["habitat_id"]}"',
        f'default_spawn_id = "{cfg["default_spawn_id"]}"',
        "is_fusion_region = false",
        f"map_tiles_w = {mw}",
        f"map_tiles_h = {mh}",
        f'use_skybridge_roads = {"true" if cfg["use_skybridge"] else "false"}',
        "",
        '[node name="GroundLayer" type="TileMapLayer" parent="."]',
        "texture_filter = 1",
        "z_index = -10",
        "",
        '[node name="DetailLayer" type="TileMapLayer" parent="."]',
        "texture_filter = 1",
        "z_index = -5",
        "",
        '[node name="YSortEntities" type="Node2D" parent="."]',
        "y_sort_enabled = true",
        "z_index = 0",
        "texture_filter = 1",
        "",
        '[node name="RoofCanopyLayer" type="TileMapLayer" parent="."]',
        "texture_filter = 1",
        "z_index = 12",
        "",
        '[node name="OverworldAtmosphere" type="Node2D" parent="."]',
        'script = ExtResource("atmo")',
        f'era_theme = "{cfg["era_theme"]}"',
        f"effect_area_size = Vector2({eff_w}, {eff_h})",
        "",
        '[node name="SpawnMarkers" type="Node2D" parent="."]',
        "",
        '[node name="Warps" type="Node2D" parent="."]',
        "",
    ]

    for sp_name, sx, sy in cfg["spawns"]:
        lines += [
            f'[node name="{sp_name}" type="Marker2D" parent="SpawnMarkers"]',
            f"position = Vector2({sx}, {sy})",
            "",
        ]

    for idx, (wname, wx, wy, _wsz, tscene, tsp, thab) in enumerate(cfg["warps"]):
        lines += [
            f'[node name="{wname}" type="Area2D" parent="Warps"]',
            f"position = Vector2({wx}, {wy})",
            'script = ExtResource("warp")',
            f'target_scene_path = "{tscene}"',
            f'target_spawn_id = "{tsp}"',
            f'target_habitat_id = "{thab}"',
            "",
            f'[node name="CollisionShape2D" type="CollisionShape2D" parent="Warps/{wname}"]',
            f'shape = SubResource("Rect_Warp_{idx}")',
            "",
        ]

    # Modular Prehistoric Building Prefabs + Bronze Building Signs under YSortEntities (y_sort_enabled = true, z_index = 0)!
    for b_idx, b in enumerate(cfg["buildings"]):
        b_node, pf, bx, by, bid, btitle, bplaque, b_int, b_trial, b_sign_txt = b
        pid = prefab_ids[pf]
        lines += [
            f'[node name="{b_node}" parent="YSortEntities" instance=ExtResource("{pid}")]',
            f"position = Vector2({bx}, {by})",
            f'building_id = "{bid}"',
            f'building_title = "{btitle}"',
            f'plaque_short_label = "{bplaque}"',
            f'interior_scene_path = "{b_int}"',
        ]
        if b_trial:
            lines.append(f'target_trial_id = "{b_trial}"')
        lines.append("")

        # Readable Bronze-Framed Building Sign tucked neatly beside each building entrance!
        sign_dx = 54 if bx < (eff_w * 0.55) else -54
        sign_x = bx + sign_dx
        sign_y = by + 6
        esc_txt = b_sign_txt.replace('"', '\\"')
        lines += [
            f'[node name="{b_node}Sign" type="StaticBody2D" parent="YSortEntities"]',
            f"position = Vector2({sign_x}, {sign_y})",
            "z_index = 0",
            'script = ExtResource("lore")',
            f'npc_id = "{bid}_sign"',
            f'dialogue_id = "{bid}_sign"',
            f'npc_name = "{bplaque} SIGN"',
            'prop_style = "signpost"',
            "enable_ambient_bark = false",
            "flag_override_dialogue = {}",
            f'dialogue_by_act = {{ 1: ["{esc_txt}"] }}',
            "",
        ]

    # Town Directory Sign right near central square!
    cx, cy = cfg["spawns"][0][1], cfg["spawns"][0][2]
    dir_txt = f'{cfg["display_name"].upper()} — {cfg["subtitle"]}.'.replace('"', '\\"')
    lines += [
        f'[node name="{cfg["node_name"]}DirectorySign" type="StaticBody2D" parent="YSortEntities"]',
        f"position = Vector2({cx - 56}, {cy - 8})",
        "z_index = 0",
        'script = ExtResource("lore")',
        f'npc_id = "{cfg["zone_id"]}_directory_sign"',
        f'dialogue_id = "{cfg["zone_id"]}_directory_sign"',
        f'npc_name = "{cfg["display_name"].upper()} SIGN"',
        'prop_style = "signpost"',
        "enable_ambient_bark = false",
        "flag_override_dialogue = {}",
        f'dialogue_by_act = {{ 1: ["{dir_txt}"] }}',
        "",
    ]

    if cfg.get("research_board"):
        rx, ry, rtitle = cfg["research_board"]
        lines += [
            f'[node name="{cfg["node_name"]}ResearchBoard" type="StaticBody2D" parent="YSortEntities"]',
            f"position = Vector2({rx}, {ry})",
            "z_index = 0",
            'script = ExtResource("research")',
            f'kiosk_title = "{rtitle}"',
            "",
        ]

    if cfg.get("campsite"):
        cname, campx, campy, campid = cfg["campsite"]
        lines += [
            f'[node name="{cname}" type="StaticBody2D" parent="YSortEntities"]',
            f"position = Vector2({campx}, {campy})",
            "z_index = 0",
            'script = ExtResource("camp")',
            f'campsite_id = "{campid}"',
            "",
        ]

    if cfg.get("ferry_terminal"):
        fname, fx, fy, fdest, fspawn = cfg["ferry_terminal"]
        lines += [
            f'[node name="{fname}" type="StaticBody2D" parent="YSortEntities"]',
            f"position = Vector2({fx}, {fy})",
            "z_index = 0",
            'script = ExtResource("ferry")',
            f'destination_scene_path = "{fdest}"',
            f'destination_spawn_id = "{fspawn}"',
            "",
        ]

    for nname, nx, ny, ndisp, nrole, ndlg in cfg["npcs"]:
        esc_d = ndlg.replace('"', '\\"')
        lines += [
            f'[node name="{nname}" type="StaticBody2D" parent="YSortEntities"]',
            f"position = Vector2({nx}, {ny})",
            "z_index = 0",
            'script = ExtResource("lore")',
            f'npc_id = "{nname.lower()}"',
            f'dialogue_id = "{nname.lower()}"',
            f'npc_name = "{ndisp}"',
            f'character_role_hint = "{nrole}"',
            'prop_style = "npc"',
            "enable_ambient_bark = false",
            "flag_override_dialogue = {}",
            f'dialogue_by_act = {{ 1: ["{esc_d}"] }}',
            "",
        ]

    for sp_id, cname, ax, ay in cfg.get("ambient_creatures", []):
        lines += [
            f'[node name="Ambient_{sp_id.capitalize()}" type="StaticBody2D" parent="YSortEntities"]',
            f"position = Vector2({ax}, {ay})",
            "z_index = 0",
            'script = ExtResource("ambcritter")',
            f'species_id = "{sp_id}"',
            f'display_name = "{cname}"',
            'behavior = "sniff"',
            "elevation_m = 0.0",
            "sprite_height_m = 0.85",
            f'flavor_lines = PackedStringArray("{cname} happily greets visitors along the cobblestone square!")',
            "",
        ]

    for tid, bid, bx, by in cfg.get("berry_trees", []):
        lines += [
            f'[node name="BerryTree_{tid}" type="StaticBody2D" parent="YSortEntities"]',
            f"position = Vector2({bx}, {by})",
            "z_index = 0",
            'script = ExtResource("berry")',
            f'tree_id = "{tid}"',
            f'berry_id = "{bid}"',
            "",
        ]

    out_path = OVERWORLD_DIR / f"{key}.tscn"
    out_path.write_text("\n".join(lines), encoding="utf-8")
    print(f"[TOWN SCENE] Wrote {out_path.name} ({len(cfg['buildings'])} prefabs, {len(cfg['warps'])} warps)")


if __name__ == "__main__":
    for k, c in TOWN_SCENE_CONFIGS.items():
        generate_town_scene(k, c)
    print(f"[DONE] Generated {len(TOWN_SCENE_CONFIGS)} dedicated town & route rest-house scenes!")
