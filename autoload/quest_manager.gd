extends Node

## Master Quest & World-State Manager Autoload (res://autoload/quest_manager.gd).
## - Tracks `main_story_act` (1 = Triassic, 2 = Jurassic, 3 = Cretaceous),
##   `active_quests`, `completed_quests`, and per-POI state flags in GameState
##   (persisted cleanly in JSON saves via GameState.save_game / load_game).
## - Renders a carved aged-bronze & dark-basalt 9-slice StyleBoxTexture
##   Quest Tracker Toast sliding in at the top-right on objective updates/completions
##   (strictly TEXTURE_FILTER_NEAREST, zero StyleBoxFlat!).
## - Manages the 4 Archipelago-Wide Dormant Amber-Lift fast-travel shortcuts.

signal main_story_act_changed(new_act: int, era_name: String)
signal quest_started(quest_id: String, quest_data: QuestData)
signal quest_updated(quest_id: String, stage: int, progress: int, target: int, objective_text: String)
signal quest_completed(quest_id: String, reward_summary: String)
signal poi_flag_changed(flag_key: String, value: Variant)
signal amber_lift_unlocked(lift_id: String, route_label: String)

const ACT_ERA_NAMES: Dictionary = {
	1: "TRIASSIC",
	2: "JURASSIC",
	3: "CRETACEOUS",
}

const QUEST_CATALOG_DEFS: Array[Dictionary] = [
	# ==========================================================================
	# MAIN-STORY SET-PIECE LANDMARKS (ACTS 1–3)
	# ==========================================================================
	{
		"quest_id": "msq_act1_fuse_crucible",
		"title": "The Fuse Crucible Raid",
		"category": "MAIN_STORY",
		"act_number": 1,
		"landmark_id": "basalt_haven_fuse_crucible",
		"scene_path": "res://scenes/landmarks/BasaltHaven_FuseCrucible.tscn",
		"summary": "Defend Prof. von Valencius's Fuse Crucible from the Preservation Society's raid and stabilize the first Fusion Anomaly alongside Rival Rory.",
		"objectives": [
			"Intercept Preservation Society Grunts attempting to steal the Ancient Spark Core.",
			"Team up with Rival Rory (Stage 1/2) to drive back the Society vanguard.",
			"Contain the unleashed Fusion Anomaly (Stage 2/2) with Rival Rory.",
		],
		"target_count": 3,
		"reward_credits": 1800,
		"reward_items": { "poke_ball": 5, "super_potion": 3 },
		"reward_label": "₽1,800 + 5 Pokeballs + 3 Super Potions + Crucible Telemetry",
		"next_quest_id": "msq_act1_sparkcrag_caverns",
	},
	{
		"quest_id": "msq_act1_sparkcrag_caverns",
		"title": "Storm-Glass Magnet Caverns",
		"category": "MAIN_STORY",
		"act_number": 1,
		"landmark_id": "sparkcrag_caverns",
		"scene_path": "res://scenes/landmarks/SparkcragCaverns.tscn",
		"summary": "Guide floating magnetized amber boulders along crystal rails to bridge the chasm and shut down the Preservation Society's illegal excavation rig.",
		"objectives": [
			"Take the east road from Galvona City to the Storm-Glass Caverns. Slide three boulders into the bridge sockets.",
			"Cross the crystal bridge and defeat Foreman Angus at the Society's Excavation Rig.",
		],
		"target_count": 2,
		"reward_credits": 2600,
		"reward_items": { "ultra_ball": 4, "cinder_amber": 1 },
		"reward_label": "₽2,600 + 4x Ultra Ball + Cinder Amber Relic",
		"next_quest_id": "msq_act2_drakeperch_spire",
	},
	{
		"quest_id": "msq_act2_drakeperch_spire",
		"title": "Awakening at Pteros Peak Spire",
		"category": "MAIN_STORY",
		"act_number": 2,
		"landmark_id": "drakeperch_spire",
		"scene_path": "res://scenes/landmarks/DrakeperchSpire.tscn",
		"summary": "Navigate crumbling bronze-and-basalt ruin floors and decipher the First Accord murals to reach Pteros Peak Spire's sky altar.",
		"objectives": [
			"Enter the spire at Pteros Peak. Cross the crumbling floor and read the First Accord murals.",
			"Ascend to the Spire Rooftop and witness the Sky Apex awakening.",
		],
		"target_count": 2,
		"reward_credits": 3400,
		"reward_items": { "max_potion": 3, "quick_ball": 4 },
		"reward_label": "₽3,400 + 4x Quick Ball + First Accord Cipher",
		"next_quest_id": "msq_act2_ashcradle_foundry",
	},
	{
		"quest_id": "msq_act2_ashcradle_foundry",
		"title": "Raid on Kilnwick Foundry",
		"category": "MAIN_STORY",
		"act_number": 2,
		"landmark_id": "ashcradle_foundry",
		"scene_path": "res://scenes/landmarks/AshcradleFoundry.tscn",
		"summary": "Infiltrate the Preservation Society's geothermal stronghold, shut off magma pressure valves and amber laser barriers, and free the captured Apexes.",
		"objectives": [
			"Enter the Ashcradle Foundry and turn all three pressure valves to cool the laser grid.",
			"Disable both Amber Laser Barriers guarding the Apex Containment Cells.",
			"Defeat Dr. Webb and rescue the captured Kindle Isles Apexes.",
		],
		"target_count": 3,
		"reward_credits": 4200,
		"reward_items": { "amber_heart": 1, "ultra_ball": 5 },
		"reward_label": "₽4,200 + Amber Heart + 5x Ultra Ball",
		"next_quest_id": "msq_act3_worldhearth_descent",
	},
	{
		"quest_id": "msq_act3_worldhearth_descent",
		"title": "The Great Caldera Descent",
		"category": "MAIN_STORY",
		"act_number": 3,
		"landmark_id": "worldhearth_descent",
		"scene_path": "res://scenes/landmarks/WorldhearthDescent.tscn",
		"summary": "Descend through three prehistoric volcanic strata, endure feral Primal encounters, and unseal the primordial heart of Caldera.",
		"objectives": [
			"Descend from the Triassic Canopy Rim into the Jurassic Obsidian Caverns.",
			"Ride the second platform to the Primordial Magma Core.",
			"Defeat the vanguard, break the blockade and ride the lift to the caldera.",
		],
		"target_count": 3,
		"reward_credits": 5500,
		"reward_items": { "molten_core": 1, "full_restore": 3 },
		"reward_label": "₽5,500 + Molten Core + 3x Full Restore",
		"next_quest_id": "msq_act3_circuit_amphitheater",
	},
	{
		"quest_id": "msq_act3_circuit_amphitheater",
		"title": "Rimwatch Ascent & Grand Circuit",
		"category": "MAIN_STORY",
		"act_number": 3,
		"landmark_id": "circuit_amphitheater",
		"scene_path": "res://scenes/landmarks/CircuitAmphitheater.tscn",
		"summary": "Climb Rimwatch Ascent. Try the open-air exhibitions or take the northern road to Geyserwind Hall and the Epoch Citadel.",
		"objectives": [
			"Survive the Rimwatch Ascent volcanic-rim trainer gauntlet.",
			"Head north through Geyserwind Hall. Defeat the Council and Champion in the Epoch Citadel.",
		],
		"target_count": 2,
		"reward_credits": 10000,
		"reward_items": { "master_ball": 1 },
		"reward_label": "₽10,000 + Master Ball + Epoch Champion Title",
		"next_quest_id": "",
	},

	# ==========================================================================
	# SIDE-MISSION POIs & FACILITIES (8 LANDMARKS)
	# ==========================================================================
	{
		"quest_id": "side_worldhearth_observatory",
		"title": "Starfall Over Caldera",
		"category": "SIDE_MISSION",
		"act_number": 2,
		"landmark_id": "worldhearth_observatory",
		"scene_path": "res://scenes/pois/WorldhearthObservatory.tscn",
		"summary": "Use the domed paleo-tech astrolabe to track an incoming meteoroid, collect 3 Meteorite Shards, and awaken the rooftop cosmic anomaly.",
		"objectives": [
			"Calibrate the Caldera Observatory Astrolabe to lock onto the meteoroid.",
			"Use [A] at the astrolabe to collect the three falling shards.",
			"Press [A] to align the three shards and call Jirachi.",
		],
		"target_count": 3,
		"reward_credits": 4500,
		"reward_items": { "star_piece": 2, "ultra_ball": 5 },
		"reward_label": "₽4,500 + Cosmic Shrine Access + 2x Star Piece",
		"next_quest_id": "",
	},
	{
		"quest_id": "side_hearthstone_mess_hall",
		"title": "Feast of the Wardens",
		"category": "POI_FACILITY",
		"act_number": 2,
		"landmark_id": "hearthstone_mess_hall",
		"scene_path": "res://scenes/pois/HearthstoneMessHall.tscn",
		"summary": "Challenge rotating Wardens, Rival Rory, and Prof. von Valencius at the Hearthstone Mess Hall in daily multi-course rematch gauntlets.",
		"objectives": [
			"Clear a Daily Multi-Course Rematch Gauntlet at the Hearthstone Mess Hall.",
		],
		"target_count": 1,
		"reward_credits": 3800,
		"reward_items": { "tideglass_pearl": 1 },
		"reward_label": "₽3,800 + Rare Held Relic (Rotates Daily)",
		"next_quest_id": "",
	},
	{
		"quest_id": "side_obsidian_ossuary",
		"title": "The Ossuary Heirloom",
		"category": "SIDE_MISSION",
		"act_number": 2,
		"landmark_id": "obsidian_ossuary",
		"scene_path": "res://scenes/pois/ObsidianOssuary.tscn",
		"summary": "Brave the foggy tar-pit graveyard, recover the stolen bronze heirloom from a mischievous phantom, and dispel the ossuary mist.",
		"objectives": [
			"Corner the mischievous Ghost/Dark thief and recover the Bronze Heirloom.",
			"Return the Heirloom to dispel the tar-pit fog and face the Static Phantom.",
		],
		"target_count": 2,
		"reward_credits": 3200,
		"reward_items": { "dusk_ball": 6, "spectral_charm": 1 },
		"reward_label": "₽3,200 + 6x Dusk Ball + Spectral Relic",
		"next_quest_id": "",
	},
	{
		"quest_id": "side_kindle_museum_critters",
		"title": "Exhibits Alive! (12 Hidden Critters)",
		"category": "SIDE_MISSION",
		"act_number": 1,
		"landmark_id": "kindle_museum",
		"scene_path": "res://scenes/pois/KindleMuseum.tscn",
		"summary": "Spot all 12 tiny camouflaged prehistoric creatures hiding among the excavated fossil skeletons in the Kindle Natural History Hall.",
		"objectives": [
			"Find all 12 camouflaged creatures hidden among the fossil exhibits.",
		],
		"target_count": 12,
		"reward_credits": 3500,
		"reward_items": { "fernspindle_charm": 1 },
		"reward_label": "₽3,500 + Fernspindle Charm Rare Relic",
		"next_quest_id": "",
	},
	{
		"quest_id": "side_dormant_amber_lifts",
		"title": "Reigniting the Amber-Lifts",
		"category": "SIDE_MISSION",
		"act_number": 1,
		"landmark_id": "dormant_amber_lifts",
		"scene_path": "res://scenes/landmarks/SparkcragCaverns.tscn",
		"summary": "Clear burrowing nests or power the electric relays at all 4 Dormant Amber-Lifts across the Kindle Isles to unlock permanent shortcuts.",
		"objectives": [
			"Restore power to all 4 Dormant Amber-Lifts across the archipelago.",
		],
		"target_count": 4,
		"reward_credits": 4000,
		"reward_items": { "quick_ball": 6 },
		"reward_label": "Permanent Fast-Travel Shortcuts + ₽4,000",
		"next_quest_id": "",
	},
	{
		"quest_id": "side_gilded_anomaly",
		"title": "The Gilded Anomaly",
		"category": "SIDE_MISSION",
		"act_number": 1,
		"landmark_id": "gilded_anomaly_outskirts",
		"scene_path": "res://scenes/pois/GildedAnomalyOutskirts.tscn",
		"summary": "Aid the Basalt Haven Outskirts Scout by following strange golden footprints flickering along the western trail.",
		"objectives": [
			"Speak with the Outskirts Scout and inspect the first glowing golden print.",
			"Follow the glowing golden trail to discover what waits at the end!",
		],
		"target_count": 2,
		"reward_credits": 2500,
		"reward_items": { "poke_ball": 5 },
		"reward_label": "Rare Gilded Encounter + ₽2,500 + 5 Pokeballs",
		"next_quest_id": "",
	},
	{
		"quest_id": "side_proving_pit_rental",
		"title": "Proving Pit: Rental Draft Gauntlet",
		"category": "POI_FACILITY",
		"act_number": 2,
		"landmark_id": "proving_pit_rental",
		"scene_path": "res://scenes/pois/ProvingPitRental.tscn",
		"summary": "Draft 3 random prehistoric creatures (including rare fusions) at the Rental Wing and swap 1 opponent creature after each win.",
		"objectives": [
			"Draft a 3-creature Rental Squad and win a Proving Pit Rental match.",
		],
		"target_count": 1,
		"reward_credits": 2400,
		"reward_items": {},
		"reward_label": "12+ BP per Win + Milestone Relics",
		"next_quest_id": "",
	},
	{
		"quest_id": "side_basalt_haven_outpost",
		"title": "Home on the Kindle Rim",
		"category": "POI_FACILITY",
		"act_number": 1,
		"landmark_id": "basalt_haven_outpost",
		"scene_path": "res://scenes/pois/BasaltHavenOutpost.tscn",
		"summary": "Customize your Basalt Haven Outpost cabin and unlock fossil mounts, crests, and visiting NPC guests via Paleodex & Trial milestones.",
		"objectives": [
			"Visit your Basalt Haven Outpost and unlock your first Milestone trophy mount.",
		],
		"target_count": 1,
		"reward_credits": 1500,
		"reward_items": {},
		"reward_label": "Custom Cabin Decor & Guest Dialogues",
		"next_quest_id": "",
	},
	{
		"quest_id": "side_mover_cup",
		"title": "The Mover Cup",
		"category": "SIDE_MISSION",
		"act_number": 1,
		"landmark_id": "ochrebasin",
		"scene_path": "res://scenes/overworld/ochrebasin.tscn",
		"summary": "A flour mill, a ghost ferry and nine exhibition matches. Meet the people who ride the Jurassic Mover.",
		"objectives": [
			"Open [H] Mover Cup in Ochre Town and defeat Miller Bea (0 emblems).",
			"Open [H] Mover Cup in Fernhollow and defeat Keeper Otis (1 emblem).",
			"Open [H] Mover Cup in Kilnwick and defeat Kiln Hand June (2 emblems).",
			"Open [H] Mover Cup in Bogstilt and defeat Conductor Pip (3 emblems).",
			"Open [H] Mover Cup in Port Nautilus and defeat Diver Nell (4 emblems).",
			"Open [H] Mover Cup in Whitecap Village and defeat Nana Nellie (5 emblems).",
			"Open [H] Mover Cup in Cycadia and defeat Jam Maker Kit (6 emblems).",
			"Open [H] Mover Cup in Pteros Peak and defeat Sky Courier Patty (7 emblems).",
			"Open [H] Mover Cup in Camp Cretacea and defeat Scout Toby (8 emblems).",
		],
		"target_count": 9,
		"reward_credits": 9000,
		"reward_items": { "rare_candy": 3 },
		"reward_label": "3 Rare Candies + ₽9,000",
		"next_quest_id": "",
	},
	{
		"quest_id": "side_last_ferry",
		"title": "The Last Ferry",
		"category": "SIDE_MISSION",
		"act_number": 2,
		"landmark_id": "tideglass_cove",
		"scene_path": "res://scenes/overworld/tideglass_cove.tscn",
		"summary": "Pip hears his mother's lost ferry every foggy night. Recover its bell from the reef.",
		"objectives": [
			"Teach Dive in the Field Kit [H]. Dive at Port Nautilus, then return to the buoy with the bell.",
			"Open Jurassic Mover in Bogstilt to return the bell to Pip.",
		],
		"target_count": 2,
		"reward_credits": 2400,
		"reward_items": { "dive_ball": 5 },
		"reward_label": "5 Dive Balls + ₽2,400",
		"next_quest_id": "",
	},
	{
		"quest_id": "side_whistle",
		"title": "The 8:17 to Sea",
		"category": "SIDE_MISSION",
		"act_number": 1,
		"landmark_id": "whaleback_viaduct",
		"scene_path": "res://scenes/overworld/whaleback_viaduct.tscn",
		"summary": "Kit hears the last train on a closed line. Find out why the nursery is following its whistle inland.",
		"objectives": [
			"Take the north fork at the Galvona end of Whaleback. Ask Joan at Bellwick’s east bank Sound Archive.",
			"Cross the north bridge west to Elsie at the Whistle Works.",
			"Take the brass reed south to Wes at the Net Loft on the west bank.",
			"Cross east and fit the reed at the Rib Pier listening post, south of the Archive.",
			"Leave Bellwick south. Tell Kit on the north lookout in the middle of Whaleback Viaduct.",
		],
		"target_count": 5,
		"reward_credits": 1200,
		"reward_items": {"dive_ball": 3},
		"reward_label": "3 Dive Balls + ₽1,200",
		"next_quest_id": "",
	},
	{
		"quest_id": "side_fourth_footprint",
		"title": "The Fourth Footprint",
		"category": "SIDE_MISSION",
		"act_number": 1,
		"landmark_id": "basalt_haven",
		"scene_path": "res://scenes/overworld/basalt_haven.tscn",
		"summary": "Scan six Amber Accord tablets in any order. Reconstruct the fossil trail the Grid misread.",
		"objectives": [
			"Scan the Accord tablet in Basalt Haven.",
			"Scan the Accord tablet in Ochre Town.",
			"Scan the Accord tablet in Port Nautilus.",
			"Scan the Accord tablet in Kilnwick.",
			"Scan the Accord tablet in Whitecap Village.",
			"Scan the Accord tablet at Cycadia.",
		],
		"target_count": 6,
		"reward_credits": 3500,
		"reward_items": { "dna_splicer": 2, "helix_reverser": 1 },
		"reward_label": "2 DNA Splicers + DNA Reverser + ₽3,500",
		"next_quest_id": "",
	},
	{
		"quest_id": "operation_synapse",
		"title": "Operation Synapse",
		"category": "POST_STORY",
		"act_number": 4,
		"landmark_id": "basalt_chasm_chrono_rift",
		"scene_path": "res://scenes/landmarks/BasaltChasmChronoRift.tscn",
		"summary": "The Preservation Society's temporal surge fractures the Basalt Chasm Chrono-Rift, pulling in an extra-galactic Apex Extinction Swarm. Contain the vanguard, synthesize the Synapse Dampener, sever 3 Synapse Spires, and defeat #093 Swarmlord.",
		"objectives": [
			"Phase I: Report to Prof. von Valencius & Rival Rory in Basalt Haven Lab.",
			"See 10 different Swarm forms at violet map markers. Return to Basalt Haven Lab.",
			"Enter Basalt Chasm via the map. Catch or defeat two guardians per spire.",
			"Stop the Lv. 85 Swarmlord. Report to Basalt Haven Lab. Echo hunts are optional.",
		],
		"target_count": 4,
		"reward_credits": 25000,
		"reward_items": { "hive_mind_master_emblem": 1 },
		"reward_label": "Synapse Medal + 5 Mythic Rift Echoes",
		"next_quest_id": "",
	},
	{
		"quest_id": "msq_syndicate_hq_tower",
		"title": "Preservation Society HQ Tower",
		"category": "MAIN_STORY",
		"act_number": 2,
		"landmark_id": "obsidian_syndicate_hq",
		"scene_path": "res://scenes/interiors/ObsidianSyndicateHQ.tscn",
		"summary": "Infiltrate Galvona City's tallest obsidian skyscraper, inspect the Kindle Isles Tactical Holo-Map, raid the East Wing R&D Vault, and defeat the on-duty Society Executive.",
		"objectives": [
			"Enter Preservation Society HQ in Galvona City and inspect the Tactical Holo-Map.",
			"Defeat the Security & R&D Grunts and challenge the Society Executive on the north dais.",
		],
		"target_count": 2,
		"reward_credits": 4500,
		"reward_items": { "amber_bottle_cap": 1, "ultra_ball": 3 },
		"reward_label": "₽4,500 + Amber Bottle Cap + Society Intel",
		"next_quest_id": "",
	},
	{
		"quest_id": "postgame_ultra_necrozma",
		"title": "The Blinding Spire: Ultra Necrozma",
		"category": "POST_STORY",
		"act_number": 4,
		"landmark_id": "obsidian_ossuary",
		"scene_path": "res://scenes/pois/ObsidianOssuary.tscn",
		"summary": "At Megalo Tower the light has a heartbeat. Win the first encounter, then return for the creature behind it.",
		"objectives": [
			"Follow Legendary habitats in Galvona to Megalo Tower Summit. Defeat Ultra Necrozma (Lv. 85).",
			"Return to Megalo Tower Summit and catch Necrozma in its base form.",
		],
		"target_count": 2,
		"reward_credits": 12000,
		# The boss drops the prism kit during battle. Never grant it twice.
		"reward_items": {},
		"reward_label": "₽12,000",
		"next_quest_id": "",
	},
	{
		"quest_id": "side_classic_homage_chronicle",
		"title": "Legends of the Kindle Isles",
		"category": "SIDE_MISSION",
		"act_number": 2,
		"landmark_id": "tideglass_cove",
		"scene_path": "res://scenes/overworld/tideglass_cove.tscn",
		"summary": "A blocked bridge, a crimson lagoon and two travelers with a score to settle. Follow the rumors from Route 1 to Kindle Museum.",
		"objectives": [
			"Play the Amber Flute at the sleeping giant on the east bridge of Route 1. Catch it or win the battle.",
			"Investigate the crimson lagoon in Port Nautilus. Catch the red Gyarados or win the battle.",
			"Win the battle at the seaside cottage in Port Nautilus.",
			"After the trials, challenge the scholar in the east wing of Kindle Museum and win both battles.",
		],
		"target_count": 4,
		"reward_credits": 15000,
		"reward_items": { "ultra_ball": 10 },
		"reward_label": "₽15,000 + 10 Ultra Balls",
		"next_quest_id": "",
	},
]

const AMBER_LIFT_REGISTRY: Array[Dictionary] = [
	{
		"lift_id": "lift_basalt_sparkcrag",
		"display_name": "Basalt–Galvona Thermal Lift",
		"from_zone": "basalt_haven",
		"to_zone": "sparkcrag_city",
		"to_scene": "res://scenes/overworld/sparkcrag_city.tscn",
		"unlock_method": "electric_or_nest",
		"nest_species": "trilobug",
		"nest_level": 18,
	},
	{
		"lift_id": "lift_ochre_ashcradle",
		"display_name": "Ochre–Kilnwick Magma Lift",
		"from_zone": "ochrebasin",
		"to_zone": "ashcradle",
		"to_scene": "res://scenes/overworld/ashcradle.tscn",
		"unlock_method": "electric_or_nest",
		"nest_species": "ankylith",
		"nest_level": 34,
	},
	{
		"lift_id": "lift_cycad_drakeperch",
		"display_name": "Cycad–Pteros Peak Cliff Lift",
		"from_zone": "cycad_spire",
		"to_zone": "drakeperch",
		"to_scene": "res://scenes/overworld/drakeperch.tscn",
		"unlock_method": "electric_or_nest",
		"nest_species": "velorix",
		"nest_level": 44,
	},
	{
		"lift_id": "lift_frost_rimwatch",
		"display_name": "Whitecap Village–Rimwatch Caldera Lift",
		"from_zone": "frosthearth",
		"to_zone": "rimwatch_camp",
		"to_scene": "res://scenes/overworld/rimwatch_camp.tscn",
		"unlock_method": "electric_or_nest",
		"nest_species": "ashenmaw",
		"nest_level": 56,
	},
]

var _quest_catalog: Dictionary = {} # quest_id -> QuestData
var _toast_layer: CanvasLayer = null
var _toast_panel: PanelContainer = null
var _toast_tween: Tween = null


func _ready() -> void:
	_build_catalog()
	GameState.trainer_defeated.connect(_on_cup_result)
	GameState.story_flag_changed.connect(_on_journal_flag)
	GameState.paleodex_updated.connect(_on_journal_species)
	GameState.game_loaded.connect(_restore_journal)
	if TimeOfDayManager != null and TimeOfDayManager.has_signal("day_rolled_over"):
		if not TimeOfDayManager.day_rolled_over.is_connected(_on_day_rolled_over):
			TimeOfDayManager.day_rolled_over.connect(_on_day_rolled_over)


const CHRONICLE := "side_classic_homage_chronicle"
const SPIRE := "postgame_ultra_necrozma"


func _on_journal_flag(key: String, value: Variant) -> void:
	match key:
		"has_amber_flute", "red_gyarados_spotted", "sleeping_snorlax_resolved", "red_gyarados_resolved", "alder_cottage_defeated", "volo_sanctum_defeated":
			if value:
				_sync_chronicle(key != "red_gyarados_spotted")
		"ultra_necrozma_defeated":
			if value:
				_sync_spire(true)


func _on_journal_species(species: String, entry: Dictionary) -> void:
	if species == "necrozma" and entry.get("caught", false):
		_sync_spire(true)


func _restore_journal(_path: String) -> void:
	_sync_chronicle(false)
	_sync_spire(false)


func _sync_chronicle(notify: bool) -> void:
	if is_quest_completed(CHRONICLE):
		return
	# These encounters can be found in any order. Always point to an unfinished one.
	var done := [GameState.sleeping_snorlax_resolved, GameState.red_gyarados_resolved,
		GameState.alder_cottage_defeated, GameState.volo_sanctum_defeated]
	var count := done.count(true)
	if count == 0 and not (GameState.has_amber_flute or GameState.get_flag("red_gyarados_spotted", false)):
		return
	if count == done.size():
		complete_quest(CHRONICLE, notify)
	else:
		set_quest_progress(CHRONICLE, count, done.find(false), notify)


func _sync_spire(notify: bool) -> void:
	if is_quest_completed(SPIRE) or not GameState.get_flag("ultra_necrozma_defeated", false):
		return
	if GameState.is_species_caught("necrozma"):
		complete_quest(SPIRE, notify)
	else:
		set_quest_progress(SPIRE, 1, 1, notify)


func _on_cup_result(trainer_id: String) -> void:
	if trainer_id.begins_with("mover_cup_"):
		preload("res://scripts/quests/mover_cup.gd").sync_progress()


func _exit_tree() -> void:
	if is_instance_valid(_toast_layer):
		_toast_layer.queue_free()
		_toast_layer = null


func _build_catalog() -> void:
	_quest_catalog.clear()
	var trails := preload("res://scripts/quests/guardian_trails.gd")
	for id in trails.TRAILS:
		var trail := QuestData.from_dict(trails.definition(id))
		_quest_catalog[trail.quest_id] = trail
	for raw in QUEST_CATALOG_DEFS:
		var qd := QuestData.from_dict(raw)
		if not qd.quest_id.is_empty():
			_quest_catalog[qd.quest_id] = qd


func _on_day_rolled_over() -> void:
	if GameState != null:
		GameState.save_day_counter = maxi(1, GameState.save_day_counter + 1)


func get_quest_data(quest_id: String) -> QuestData:
	var key := quest_id.strip_edges().to_lower()
	if _quest_catalog.is_empty():
		_build_catalog()
	return _quest_catalog.get(key, null) as QuestData


func get_all_quest_ids() -> Array[String]:
	if _quest_catalog.is_empty():
		_build_catalog()
	var out: Array[String] = []
	for k in _quest_catalog.keys():
		out.append(str(k))
	return out


func get_main_story_act() -> int:
	if GameState == null:
		return 1
	return clampi(GameState.main_story_act, 1, 3)


func get_act_era_name(act_num: int = -1) -> String:
	var a := get_main_story_act() if act_num < 0 else clampi(act_num, 1, 3)
	return str(ACT_ERA_NAMES.get(a, "TRIASSIC"))


func set_main_story_act(new_act: int, show_toast: bool = true) -> int:
	var clamped := clampi(new_act, 1, 3)
	if GameState == null:
		return clamped
	var prev := GameState.main_story_act
	GameState.main_story_act = clamped
	if clamped != prev:
		var era := get_act_era_name(clamped)
		main_story_act_changed.emit(clamped, era)
		if show_toast:
			show_quest_toast("%s ERA" % era, "New Kindle Isles landmarks unlocked!", "ERA", false)
	return clamped


func get_daily_seed_day() -> int:
	if GameState == null:
		return 1
	return maxi(1, GameState.save_day_counter)


func advance_save_day(days: int = 1) -> int:
	if GameState == null:
		return 1
	GameState.save_day_counter = maxi(1, GameState.save_day_counter + maxi(1, days))
	return GameState.save_day_counter


func is_quest_active(quest_id: String) -> bool:
	if GameState == null:
		return false
	return GameState.active_quests.has(quest_id.strip_edges().to_lower())


func get_active_quests() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if GameState == null:
		return out
	for raw_k in GameState.active_quests.keys():
		var key := str(raw_k).strip_edges().to_lower()
		var raw_entry: Variant = GameState.active_quests[raw_k]
		if not (raw_entry is Dictionary):
			continue
		var entry: Dictionary = (raw_entry as Dictionary).duplicate(true)
		var qd := get_quest_data(key)
		entry["quest_id"] = key
		if not entry.has("title"):
			entry["title"] = qd.title if qd != null else key.replace("_", " ").capitalize()
		var obj_txt := str(entry.get("objective", ""))
		if obj_txt.is_empty() and qd != null:
			obj_txt = qd.get_objective_text(int(entry.get("stage", 0)))
		entry["current_objective"] = obj_txt
		if not entry.has("summary"):
			entry["summary"] = qd.summary if qd != null else obj_txt
		out.append(entry)
	return out


func is_quest_completed(quest_id: String) -> bool:
	if GameState == null:
		return false
	return GameState.completed_quests.has(quest_id.strip_edges().to_lower())


func get_quest_state(quest_id: String) -> Dictionary:
	var key := quest_id.strip_edges().to_lower()
	if GameState == null:
		return {}
	if GameState.active_quests.has(key):
		return (GameState.active_quests[key] as Dictionary).duplicate(true)
	if GameState.completed_quests.has(key):
		var qd := get_quest_data(key)
		return {
			"quest_id": key,
			"completed": true,
			"stage": qd.objectives.size() if qd != null else 1,
			"progress": qd.target_count if qd != null else 1,
			"target": qd.target_count if qd != null else 1,
		}
	return {}


func start_quest(quest_id: String, show_toast: bool = true) -> bool:
	var key := quest_id.strip_edges().to_lower()
	var qd := get_quest_data(key)
	if GameState == null or qd == null:
		return false
	if is_quest_completed(key) or is_quest_active(key):
		return false
	if qd.category == "MAIN_STORY" and qd.act_number > GameState.main_story_act:
		GameState.main_story_act = qd.act_number
	var first_obj := qd.get_objective_text(0)
	GameState.active_quests[key] = {
		"quest_id": key,
		"title": qd.title,
		"category": qd.category,
		"act": qd.act_number,
		"stage": 0,
		"progress": 0,
		"target": qd.target_count,
		"objective": first_obj,
		"started_day": get_daily_seed_day(),
	}
	quest_started.emit(key, qd)
	if show_toast:
		var badge := _resolve_diegetic_quest_badge(qd)
		show_quest_toast(qd.title, first_obj, badge, false)
	return true


func _resolve_diegetic_quest_badge(qd: QuestData) -> String:
	if qd == null:
		return "EXPLORE"
	if qd.category == "MAIN_STORY":
		return get_act_era_name(qd.act_number)
	match qd.quest_id:
		"side_worldhearth_observatory", "side_gilded_anomaly":
			return "ANOMALY"
		"side_obsidian_ossuary", "side_kindle_museum_critters":
			return "RELIC"
		"side_dormant_amber_lifts", "side_whistle", "side_last_ferry", "side_fourth_footprint":
			return "EXPLORE"
		"side_hearthstone_mess_hall", "side_proving_pit_rental":
			return "TRIAL"
		"side_basalt_haven_outpost":
			return "OUTPOST"
		_:
			return "LEGEND" if qd.category == "SIDE_MISSION" else "EXPLORE"


func sanitize_diegetic_badge(raw_badge: String) -> String:
	var clean := raw_badge.strip_edges().to_upper()
	if clean.is_empty():
		return ""
	var rx := RegEx.new()
	if rx.compile("^(?:ACT\\s*[123I]+|CLIMAX|SIDE(?:\\s*(?:POI|QUEST|STORY))?|MAIN\\s*POI|POST-?GAME)$") == OK:
		if rx.search(clean) != null:
			return ""
	return clean


func set_quest_progress(quest_id: String, progress: int, stage_override: int = -1, show_toast: bool = true) -> Dictionary:
	var key := quest_id.strip_edges().to_lower()
	var qd := get_quest_data(key)
	if GameState == null or qd == null:
		return {}
	if is_quest_completed(key):
		return get_quest_state(key)
	if not is_quest_active(key):
		start_quest(key, false)
	var st: Dictionary = GameState.active_quests[key] as Dictionary
	var target := maxi(1, int(st.get("target", qd.target_count)))
	var clamped_prog := clampi(progress, 0, target)
	var new_stage := stage_override if stage_override >= 0 else clampi(clamped_prog, 0, maxi(0, qd.objectives.size() - 1))
	var obj_txt := qd.get_objective_text(new_stage)
	st["progress"] = clamped_prog
	st["stage"] = new_stage
	st["objective"] = obj_txt
	GameState.active_quests[key] = st
	quest_updated.emit(key, new_stage, clamped_prog, target, obj_txt)
	if show_toast:
		var badge := "%d/%d" % [clamped_prog, target]
		show_quest_toast(qd.title, obj_txt, badge, false)
	return st.duplicate(true)


func advance_quest_objective(quest_id: String, delta: int = 1, auto_complete: bool = false, show_toast: bool = true) -> Dictionary:
	var key := quest_id.strip_edges().to_lower()
	var qd := get_quest_data(key)
	if GameState == null or qd == null:
		return {}
	if is_quest_completed(key):
		return get_quest_state(key)
	if not is_quest_active(key):
		start_quest(key, false)
	var cur := int((GameState.active_quests[key] as Dictionary).get("progress", 0))
	var nxt := cur + maxi(1, delta)
	var res := set_quest_progress(key, nxt, -1, show_toast and not (auto_complete and nxt >= qd.target_count))
	if auto_complete and nxt >= qd.target_count:
		complete_quest(key, show_toast)
	return res


func complete_quest(quest_id: String, show_toast: bool = true) -> Dictionary:
	var key := quest_id.strip_edges().to_lower()
	var qd := get_quest_data(key)
	if GameState == null or qd == null:
		return { "ok": false, "reason": "unknown_quest" }
	if is_quest_completed(key):
		return { "ok": true, "already_completed": true, "reward_label": qd.reward_label }
	GameState.active_quests.erase(key)
	if not GameState.completed_quests.has(key):
		GameState.completed_quests.append(key)
	# Grant currency & item rewards cleanly
	if qd.reward_credits > 0:
		GameState.wallet += qd.reward_credits
		GameState.wallet_changed.emit(GameState.wallet)
	for raw_item in qd.reward_items.keys():
		var ik := str(raw_item).strip_edges().to_lower()
		var qty := maxi(1, int(qd.reward_items[raw_item]))
		if not ik.is_empty():
			if ik.begins_with("tm_"):
				GameState.grant_tm(ik, "poi_reward", key, false)
			else:
				GameState.bag[ik] = int(GameState.bag.get(ik, 0)) + qty
	# Auto-grant linked Side-POI Move Manual (TM) from res://data/tm_distribution.json
	var poi_tm := TMDistributionDB.get_tm_for_poi_quest(key)
	var granted_tm_label := ""
	if not poi_tm.is_empty():
		var tm_res := GameState.grant_tm(str(poi_tm["tm_id"]), "poi_reward", key, false)
		if bool(tm_res.get("ok", false)):
			granted_tm_label = " + %s" % str(tm_res.get("code", "TM"))
	# Sync / grant linked POI Held Relics from res://data/held_relics_distribution.json
	for poi_relic in RelicDistributionDB.get_relics_for_poi_quest(key):
		var rid := str(poi_relic.get("relic_id", ""))
		if rid.is_empty():
			continue
		if qd.reward_items.has(rid):
			# Already placed in bag via reward_items; record provenance cleanly in collected_relics
			if not GameState.collected_relics.has(rid):
				GameState.collected_relics[rid] = {
					"collected": true,
					"relic_id": rid,
					"display_name": str(poi_relic.get("display_name", rid.capitalize())),
					"source": "poi_reward",
					"chest_id": key,
				}
		else:
			var r_res := GameState.grant_held_relic(rid, "poi_reward", key, false)
			if bool(r_res.get("ok", false)):
				granted_tm_label += " + %s" % str(r_res.get("display_name", rid.capitalize()))
	# Auto-advance act if next main-story quest enters a higher Act
	if not qd.next_quest_id.is_empty():
		var next_q := get_quest_data(qd.next_quest_id)
		if next_q != null:
			if next_q.act_number > GameState.main_story_act:
				set_main_story_act(next_q.act_number, false)
			# Put the next destination in the journal when leaving a landmark.
			# start_quest preserves already active or completed destinations.
			if qd.category == "MAIN_STORY" and next_q.category == "MAIN_STORY":
				start_quest(qd.next_quest_id, false)
	var final_reward_label := qd.reward_label + granted_tm_label
	quest_completed.emit(key, final_reward_label)
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.05, -2.5)
	if show_toast:
		var detail := final_reward_label if not final_reward_label.is_empty() else "Objective Cleared!"
		show_quest_toast("QUEST COMPLETE: " + qd.title, detail, "DONE", true)
	return {
		"ok": true,
		"quest_id": key,
		"reward_credits": qd.reward_credits,
		"reward_items": qd.reward_items.duplicate(true),
		"reward_label": qd.reward_label,
	}


# ==============================================================================
# PER-POI PERSISTENT STATE FLAGS & DORMANT AMBER-LIFTS
# ==============================================================================

# A real victory returns via GameState after the hall scene has been freed.
# Keep the day and distinct seats together so a retry never pays twice.
func feast_wins() -> Array:
	var feast: Dictionary = get_poi_flag("hearthstone_feast", {})
	if int(feast.get("day", -1)) != get_daily_seed_day():
		return []
	return feast.get("seats", []).duplicate()


func record_feast_victory(context: Dictionary) -> bool:
	var seat := int(context.get("feast_seat", -1))
	var day := get_daily_seed_day()
	var relic := str(context.get("reward_relic_id", ""))
	var wins := feast_wins()
	if seat < 0 or seat >= 3 or seat in wins or relic.is_empty() or int(context.get("feast_day", -1)) != day:
		return false
	wins.append(seat)
	set_poi_flag("hearthstone_feast", {"day": day, "seats": wins})
	GameState.bag[relic] = int(GameState.bag.get(relic, 0)) + 1
	if wins.size() == 3:
		set_poi_flag("hearthstone_last_cleared_day", day)
		complete_quest("side_hearthstone_mess_hall", false)
	return true


func get_poi_flag(flag_key: String, default_val: Variant = false) -> Variant:
	if GameState == null:
		return default_val
	var k := flag_key.strip_edges().to_lower()
	return GameState.poi_state_flags.get(k, default_val)


func set_poi_flag(flag_key: String, value: Variant) -> void:
	if GameState == null:
		return
	var k := flag_key.strip_edges().to_lower()
	if k.is_empty():
		return
	GameState.poi_state_flags[k] = value
	poi_flag_changed.emit(k, value)


func is_amber_lift_unlocked(lift_id: String) -> bool:
	return bool(get_poi_flag("lift_unlocked_" + lift_id.strip_edges().to_lower(), false))


func get_unlocked_amber_lift_count() -> int:
	var n := 0
	for def in AMBER_LIFT_REGISTRY:
		if is_amber_lift_unlocked(str(def["lift_id"])):
			n += 1
	return n


func unlock_amber_lift(lift_id: String, show_toast: bool = true) -> Dictionary:
	var key := lift_id.strip_edges().to_lower()
	var def: Dictionary = {}
	for entry in AMBER_LIFT_REGISTRY:
		if str(entry["lift_id"]) == key:
			def = entry
			break
	if def.is_empty():
		return { "ok": false, "reason": "unknown_lift" }
	var already := is_amber_lift_unlocked(key)
	set_poi_flag("lift_unlocked_" + key, true)
	# Register destination zone as visited & shortcut-accessible in FastTravelManager/GameState!
	if GameState != null:
		GameState.mark_zone_visited(str(def["to_zone"]), false, false)
	var unlocked_cnt := get_unlocked_amber_lift_count()
	if not already:
		if not is_quest_active("side_dormant_amber_lifts") and not is_quest_completed("side_dormant_amber_lifts"):
			start_quest("side_dormant_amber_lifts", false)
		set_quest_progress("side_dormant_amber_lifts", unlocked_cnt, 0, false)
		if unlocked_cnt >= AMBER_LIFT_REGISTRY.size():
			complete_quest("side_dormant_amber_lifts", show_toast)
		elif show_toast:
			show_quest_toast("AMBER-LIFT RESTORED!", "%s (%d/4)" % [str(def["display_name"]), unlocked_cnt], "LIFT", true)
		amber_lift_unlocked.emit(key, str(def["display_name"]))
	return {
		"ok": true,
		"lift_id": key,
		"display_name": str(def["display_name"]),
		"to_zone": str(def["to_zone"]),
		"to_scene": str(def["to_scene"]),
		"unlocked_count": unlocked_cnt,
	}


# ==============================================================================
# CARVED BRONZE-AND-BASALT TOP-RIGHT QUEST TRACKER TOAST (9-SLICE STYLEBOXTEXTURE)
# ==============================================================================

func show_quest_toast(title_text: String, objective_text: String, badge_text: String = "QUEST", is_complete: bool = false, hold_sec: float = 3.2) -> PanelContainer:
	## Slides in a crisp carved aged-bronze & dark-basalt 9-slice Quest Tracker Toast at top-right.
	## Strictly TEXTURE_FILTER_NEAREST with ZERO StyleBoxFlat!
	if not is_inside_tree():
		return null
	dismiss_quest_toast()
	if SyndicateStoryDirector != null and SyndicateStoryDirector.has_method("dismiss_syndicate_story_banner"):
		SyndicateStoryDirector.dismiss_syndicate_story_banner()
	if SideStoryManager != null and SideStoryManager.has_method("dismiss_side_story_banner"):
		SideStoryManager.dismiss_side_story_banner()
	if MissionManager != null and MissionManager.has_method("dismiss_active_toast"):
		MissionManager.dismiss_active_toast()
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_toast"):
		HUDToastManager.dismiss_toast()
	EpochMedalManager.dismiss_active_toast()
	_toast_layer = CanvasLayer.new()
	_toast_layer.name = "QuestTrackerToastLayer"
	_toast_layer.layer = 90
	add_child(_toast_layer)

	var fnt := MesozoicUIStyle.get_pixel_font()
	var panel := PanelContainer.new()
	panel.name = "QuestTrackerToastPanel"
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.custom_minimum_size = Vector2(184.0, 34.0)
	panel.offset_left = -190.0
	panel.offset_right = -6.0
	panel.offset_top = 6.0
	panel.offset_bottom = 44.0
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 11.0, 6.0, 11.0, 6.0))
	_toast_layer.add_child(panel)
	_toast_panel = panel

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 4)
	vb.add_child(hdr)

	var spark := TextureRect.new()
	spark.name = "QuestToastSpark"
	spark.texture = ShinyVisuals.get_star_8pt_particle_texture() if is_complete else MesozoicUIStyle.make_amber_spark4_icon(8)
	spark.custom_minimum_size = Vector2(8.0, 8.0)
	spark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_child(spark)

	var disp_title := GameState.format_story_text(title_text) if GameState != null else title_text
	var title_lbl := Label.new()
	title_lbl.name = "QuestToastTitle"
	title_lbl.text = disp_title.to_upper()
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.clip_text = true
	title_lbl.add_theme_font_override("font", fnt)
	title_lbl.add_theme_font_size_override("font_size", 5 if title_text.length() > 24 else 6)
	title_lbl.add_theme_color_override("font_color", Color("#76F4A8") if is_complete else Color("#FFD872"))
	title_lbl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	title_lbl.add_theme_constant_override("shadow_offset_x", 1)
	title_lbl.add_theme_constant_override("shadow_offset_y", 1)
	hdr.add_child(title_lbl)

	var clean_badge := sanitize_diegetic_badge(badge_text)
	var pill := PanelContainer.new()
	pill.name = "QuestToastBadgePill"
	pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 4.0, 1.0, 4.0, 1.0))
	pill.visible = not clean_badge.is_empty()
	hdr.add_child(pill)

	var b_lbl := Label.new()
	b_lbl.text = clean_badge
	b_lbl.add_theme_font_override("font", fnt)
	b_lbl.add_theme_font_size_override("font_size", 5)
	b_lbl.add_theme_color_override("font_color", Color("#72F6FF") if is_complete else Color("#F4A236"))
	pill.add_child(b_lbl)

	var disp_obj := GameState.format_story_text(objective_text) if GameState != null else objective_text
	var body_lbl := Label.new()
	body_lbl.name = "QuestToastObjective"
	body_lbl.text = disp_obj
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.max_lines_visible = 2
	body_lbl.add_theme_font_override("font", fnt)
	body_lbl.add_theme_font_size_override("font_size", 5)
	body_lbl.add_theme_color_override("font_color", Color("#F2EAD3"))
	body_lbl.add_theme_color_override("font_shadow_color", Color("#090A0E"))
	body_lbl.add_theme_constant_override("shadow_offset_x", 1)
	body_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vb.add_child(body_lbl)

	if hold_sec > 0.0:
		panel.offset_left = 10.0
		panel.offset_right = 194.0
		_toast_tween = create_tween()
		_toast_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_toast_tween.tween_property(panel, "offset_left", -190.0, 0.24)
		_toast_tween.parallel().tween_property(panel, "offset_right", -6.0, 0.24)
		_toast_tween.tween_interval(hold_sec)
		_toast_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_toast_tween.tween_property(panel, "modulate:a", 0.0, 0.28)
		_toast_tween.tween_callback(dismiss_quest_toast)
	return panel


func show_quest_toast_pinned(title_text: String, objective_text: String, badge_text: String = "QUEST", is_complete: bool = false) -> PanelContainer:
	## Deterministic zero-tween pinned variant for instant visual inspection captures!
	return show_quest_toast(title_text, objective_text, badge_text, is_complete, 0.0)


func dismiss_quest_toast() -> void:
	if is_instance_valid(_toast_tween):
		_toast_tween.kill()
		_toast_tween = null
	if is_instance_valid(_toast_layer):
		_toast_layer.queue_free()
		_toast_layer = null
	_toast_panel = null
