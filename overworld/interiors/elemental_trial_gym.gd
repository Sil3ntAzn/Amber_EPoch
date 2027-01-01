class_name ElementalTrialGym
extends "res://scenes/gyms/WardenGymBase.gd"

## Full Classic Pokémon-Style Distinct Elemental Gym Controller for Warden Trials #2-#8!
## Spacious 480x544 (15m x 17m) halls where NO TWO GYMS share the same floorplan or mechanic:
##  - Gym #2 (Winnie): 3-Chamber Copper Laser-Gate Labyrinth (switches open Red/Blue sub-gates!)
##  - Gym #3 (Hector): Volcanic Magma Islands connected by retractable Iron Drawbridges!
##  - Gym #4 (Agatha): Asymmetrical Zig-Zagging Cypress Stilt-Boardwalk Bayou Alchemy Maze!
##  - Gym #5 (Marina): Crystal Turquoise Lagoon with 4 Tide Sluice Locks & Rising Pearl Bridges!
##  - Gym #6 (Ingrid): TRUE Pokémon Sliding-Ice Skating Rink with Snow-Boulder Bumpers & Aurora Prisms!
##  - Gym #7 (Basil): Celadon/Eterna Living Botanical Hedge Labyrinth & 4 Solar Mirrors!
##  - Gym #8 (Ramona): Split-Wing Dragon Cathedral bridged by Saffron/Blackthorn-style Epoch Warp Pads!
## Every Gym includes 4 unique Gym Trainers with [!] sightlines, Trial Guide Clyde, Lobby Fan & Mascot!

signal elemental_switch_toggled(switch_id: String, solved_count: int, total_count: int, ordered_reset: bool)
signal elemental_puzzle_solved(trial_id: String)

const GYM_GAMEPLAY_SPECS: Dictionary = {
	"trial_02_mirei": {
		"badge": "Volt Emblem",
		"verb_locked": "CIRCUITS",
		"verb_open": "CIRCUIT OPEN",
		"ordered": false,
		"switches": [
			{ "id": "sw_west",   "pos": Vector2(-168.0, 92.0),  "label": "WEST SUBSTATION BREAKER", "opens_subgate": "gate_west_pass" },
			{ "id": "sw_east",   "pos": Vector2(168.0, 92.0),   "label": "EAST CAPACITOR BREAKER",  "opens_subgate": "gate_east_pass" },
			{ "id": "sw_north",  "pos": Vector2(0.0, -56.0),    "label": "CENTRAL DYNAMO FUSE",     "opens_subgate": "" },
		],
		"obstacles": [
			Rect2(-93.0, 66.0, 18.0, 82.0),   # West lower partition
			Rect2(-93.0, -104.0, 18.0, 104.0),# West upper partition
			Rect2(75.0, 66.0, 18.0, 82.0),    # East lower partition
			Rect2(75.0, -104.0, 18.0, 104.0), # East upper partition
			Rect2(-76.0, 66.0, 152.0, 20.0),  # Central Dynamo Core Divider (spans full gap between West/East partitions!)
		],
		"subgates": [
			{ "id": "gate_west_pass", "pos": Vector2(-84.0, 33.0), "size": Vector2(18.0, 64.0), "kind": "laser", "color": Color("#FF3850"), "unlock_by": ["sw_west"] },
			{ "id": "gate_east_pass", "pos": Vector2(84.0, 33.0),  "size": Vector2(18.0, 64.0), "kind": "laser", "color": Color("#24D4FF"), "unlock_by": ["sw_east"] },
		],
		"guide_hint": "Ground moves short-circuit Warden Winnie's Electric & Steel squad! Flip the West & East Substation Breakers to drop the colored laser doors into the Central Dynamo, then hit the North Fuse!",
		"wrong_order_msg": "Flip the West and East Substation Breakers to unlock the Central Dynamo Fuse!",
		"solved_msg": "KA-CHUNK! All three Volt Breakers locked in harmony — the high-voltage barrier before Warden Winnie powered down!",
		"trainers": [
			{
				"id": "gym2_volt_tech_dax", "name": "Circuit Tech Dax", "role": "paleo_tech_guy",
				"pos": Vector2(-170.0, 134.0), "facing": Vector2.RIGHT, "sight": 60.0, "prize": 680,
				"reaction": "That click? The breaker tripped. You got me.",
				"roster": [{ "species_id": "magnemite", "level": 14 }, { "species_id": "pteravolt", "level": 15 }],
				"intro": ["Welcome to the Volt Circuit Maze! Let's test your squad's surge resistance!"],
				"defeat": ["Short-circuited! Flip the West Breaker right behind me to drop the crimson laser gate!"],
			},
			{
				"id": "gym2_volt_ace_kira", "name": "Coil Ace Kira", "role": "scout_female",
				"pos": Vector2(170.0, 134.0), "facing": Vector2.LEFT, "sight": 60.0, "prize": 720,
				"reaction": "I had one turn left on the coil. You knew, didn't you?",
				"roster": [{ "species_id": "luxio", "level": 15 }, { "species_id": "voltorb", "level": 16 }],
				"intro": ["Warden Winnie wired this East Capacitor Wing herself — ready for high voltage?"],
				"defeat": ["Clean ground-out! Hit the East Breaker to drop the blue laser door to the center!"],
			},
			{
				"id": "gym2_volt_eng_jolt", "name": "Dynamo Tech Jolt", "role": "scientist",
				"pos": Vector2(-156.0, -40.0), "facing": Vector2.RIGHT, "sight": 58.0, "prize": 740,
				"reaction": "Hey, Kira! Tell the night shift I owe them a fuse.",
				"roster": [{ "species_id": "pikachu", "level": 17 }, { "species_id": "magnemite", "level": 17 }],
				"intro": ["You slipped past the West laser gate! Let's see how you handle alternating current!"],
				"defeat": ["My coils are fried! Cut inward to the Central Dynamo Fuse right ahead."],
			},
			{
				"id": "gym2_volt_spark_lex", "name": "Surge Ace Lex", "role": "ace_trainer",
				"pos": Vector2(156.0, -40.0), "facing": Vector2.LEFT, "sight": 58.0, "prize": 780,
				"reaction": "Go on up. I'll get the lights back on.",
				"roster": [{ "species_id": "pteravolt", "level": 18 }, { "species_id": "electabuzz", "level": 19 }],
				"intro": ["Only trainers who master the whole circuit stand before Warden Winnie!"],
				"defeat": ["Electrifying battle! Throw the Central Dynamo Fuse to open Winnie's dais!"],
			},
		],
	},
	"trial_03_garrick": {
		"badge": "Caldera Emblem",
		"verb_locked": "VALVES",
		"verb_open": "FORGE OPEN",
		"ordered": false,
		"switches": [
			{ "id": "sw_sw_valve",  "pos": Vector2(-164.0, 72.0),  "label": "WEST ANVIL VALVE",     "opens_subgate": "bridge_west_lava" },
			{ "id": "sw_se_valve",  "pos": Vector2(164.0, 72.0),   "label": "EAST BELLOWS VALVE",   "opens_subgate": "bridge_east_lava" },
			{ "id": "sw_smelter",   "pos": Vector2(0.0, -48.0),    "label": "NORTH SMELTER VALVE",  "opens_subgate": "" },
		],
		"obstacles": [
			# Molten magma pits separating Lobby, SW/SE islands & NW/NE/North Smelter terraces!
			Rect2(-114.0, 12.0, 228.0, 140.0), # Central lower lava sea
			Rect2(-238.0, -16.0, 42.0, 32.0),  # Far-west mid lava trench (outside drawbridge)
			Rect2(-132.0, -16.0, 22.0, 32.0),  # Inner-west mid lava trench
			Rect2(110.0, -16.0, 22.0, 32.0),   # Inner-east mid lava trench
			Rect2(196.0, -16.0, 42.0, 32.0),   # Far-east mid lava trench (outside drawbridge)
		],
		"subgates": [
			{ "id": "bridge_west_lava", "pos": Vector2(-164.0, 0.0), "size": Vector2(68.0, 38.0), "kind": "bridge", "color": Color("#FF8832"), "unlock_by": ["sw_sw_valve"] },
			{ "id": "bridge_east_lava", "pos": Vector2(164.0, 0.0),  "size": Vector2(68.0, 38.0), "kind": "bridge", "color": Color("#FF8832"), "unlock_by": ["sw_se_valve"] },
		],
		"bridge_walk_overrides": [
			{ "subgate_id": "bridge_west_lava", "blocks_rect": Rect2(-198.0, -18.0, 68.0, 36.0) },
			{ "subgate_id": "bridge_east_lava", "blocks_rect": Rect2(130.0, -18.0, 68.0, 36.0) },
		],
		"guide_hint": "Water and Ground moves quench Warden Hector's Caldera Fire & Ground team! Cross onto the West & East Volcanic Islands to turn the Forge Valves and lower the iron drawbridges across the magma!",
		"wrong_order_msg": "Turn the West, East, and North Forge Valves to vent the molten gate!",
		"solved_msg": "HSSSS-CLANG! All three Caldera Valves vented — the molten forge gate receded before Warden Hector!",
		"trainers": [
			{
				"id": "gym3_forge_smith_tor", "name": "Forge Smith Tor", "role": "ruin_maniac",
				"pos": Vector2(-176.0, 120.0), "facing": Vector2.RIGHT, "sight": 58.0, "prize": 980,
				"reaction": "First time I've dropped my hammer in ten years.",
				"roster": [{ "species_id": "torkoal", "level": 25 }, { "species_id": "velorix", "level": 26 }],
				"intro": ["Feel the magma rise! Only trainers tempered in volcanic heat reach Warden Hector!"],
				"defeat": ["You cooled my forge! Crank the West Anvil Valve ahead to lower the iron drawbridge!"],
			},
			{
				"id": "gym3_forge_pyro_nia", "name": "Cinder Scout Nia", "role": "campfire_lorekeeper",
				"pos": Vector2(176.0, 120.0), "facing": Vector2.LEFT, "sight": 58.0, "prize": 1040,
				"reaction": "Hear that little whistle? The kiln's ready.",
				"roster": [{ "species_id": "growlithe", "level": 26 }, { "species_id": "camerupt", "level": 27 }],
				"intro": ["These crucibles run white-hot all day! Can your partners stand the caldera heat?"],
				"defeat": ["Snuffed out clean! Twist the East Bellows Valve to drop the eastern iron drawbridge."],
			},
			{
				"id": "gym3_forge_kindler_bren", "name": "Kindler Bren", "role": "ranger",
				"pos": Vector2(-154.0, -64.0), "facing": Vector2.RIGHT, "sight": 56.0, "prize": 1060,
				"reaction": "There goes the last ember. Good fight.",
				"roster": [{ "species_id": "magmar", "level": 26 }, { "species_id": "rhyhorn", "level": 27 }],
				"intro": ["You bridged the molten moat! Let's test your grit on the North Slag Terrace!"],
				"defeat": ["Red-hot tactics! Cross onto the center smelter island and turn the final valve."],
			},
			{
				"id": "gym3_forge_iron_marv", "name": "Anvil Guard Marv", "role": "dojo_master",
				"pos": Vector2(154.0, -64.0), "facing": Vector2.LEFT, "sight": 56.0, "prize": 1120,
				"reaction": "You got past me. Mind the eggs by the door.",
				"roster": [{ "species_id": "camerupt", "level": 27 }, { "species_id": "torkoal", "level": 28 }],
				"intro": ["Warden Hector's hammer rings loudest at the summit! Show me your fire!"],
				"defeat": ["Tempered like folded steel! Warden Hector awaits atop the Caldera Dais."],
			},
		],
	},
	"trial_04_soren": {
		"badge": "Mire Emblem",
		"verb_locked": "ALEMBIC",
		"verb_open": "MIRE CLEAR",
		"ordered": true,
		"order": ["sw_amethyst", "sw_emerald", "sw_amber"],
		"switches": [
			{ "id": "sw_amethyst", "pos": Vector2(-170.0, 102.0), "label": "AMETHYST SPORE VAT (#1)", "opens_subgate": "" },
			{ "id": "sw_emerald",  "pos": Vector2(168.0, -40.0),  "label": "EMERALD ANTIDOTE VAT (#2)", "opens_subgate": "" },
			{ "id": "sw_amber",    "pos": Vector2(-150.0, -40.0), "label": "AMBER NEUTRALIZER (#3)", "opens_subgate": "" },
		],
		"obstacles": [
			# Open bioluminescent marsh lagoons creating an asymmetrical zig-zag S-curve boardwalk!
			Rect2(-116.0, 148.0, 354.0, 26.0), # South lagoon blocking direct east entry
			Rect2(-238.0, -2.0, 336.0, 64.0),  # Central-West marsh lagoon forcing detour via East pier!
			Rect2(44.0, -118.0, 194.0, 36.0),  # NE lagoon corner
			Rect2(-238.0, -118.0, 194.0, 36.0),# NW lagoon corner
		],
		"subgates": [],
		"guide_hint": "Electric, Ground, and Psychic moves cut through Warden Agatha's Water & Poison lineup! Follow the winding cypress boardwalks and stir the 3 Alchemy Vats in exact order: SW AMETHYST (#1) -> NE EMERALD (#2) -> NW AMBER (#3)!",
		"wrong_order_msg": "POOF! The marsh brew curdled! Stir the Alchemy Vats in order: SW AMETHYST (#1) -> NE EMERALD (#2) -> NW AMBER (#3)!",
		"solved_msg": "The bioluminescent mist cleared! All three Bayou Vats harmonized and opened the pier to Warden Agatha!",
		"trainers": [
			{
				"id": "gym4_mire_alch_bren", "name": "Bayou Brewer Bren", "role": "splicer_geek",
				"pos": Vector2(-92.0, 104.0), "facing": Vector2.DOWN, "sight": 56.0, "prize": 1280,
				"reaction": "Pass me the ladle. This batch needs work.",
				"roster": [{ "species_id": "koffing", "level": 30 }, { "species_id": "tentacruel", "level": 31 }],
				"intro": ["Watch your footing on the wet cypress planks — one whiff of my toxic brew ends most runs!"],
				"defeat": ["You neutralized my toxins! Stir the SW Amethyst Vat (#1) first, then wind up the East pier!"],
			},
			{
				"id": "gym4_mire_herb_lyssa", "name": "Marsh Mystic Lyssa", "role": "villager_botanist",
				"pos": Vector2(142.0, 56.0), "facing": Vector2.LEFT, "sight": 56.0, "prize": 1340,
				"reaction": "My crystal ball said I'd win. Kept the receipt, too.",
				"roster": [{ "species_id": "muk", "level": 31 }, { "species_id": "crobat", "level": 32 }],
				"intro": ["The bayou spores sing along this eastern pier! Can your squad see through the haze?"],
				"defeat": ["Sharp instincts! The NE Emerald Vat (#2) is bubbling right up ahead."],
			},
			{
				"id": "gym4_mire_venom_kade", "name": "Mire Stalker Kade", "role": "ranger",
				"pos": Vector2(40.0, -40.0), "facing": Vector2.RIGHT, "sight": 54.0, "prize": 1380,
				"reaction": "I can track a footprint in mud. You, I couldn't read.",
				"roster": [{ "species_id": "weezing", "level": 33 }, { "species_id": "qwilfish", "level": 34 }],
				"intro": ["Crossing the north catwalk already? Let's test your antidote supply!"],
				"defeat": ["Clean sweep! Keep heading west to stir the final NW Amber Neutralizer (#3)."],
			},
			{
				"id": "gym4_mire_apoth_vera", "name": "Apothecary Vera", "role": "ace_trainer",
				"pos": Vector2(-78.0, -40.0), "facing": Vector2.RIGHT, "sight": 54.0, "prize": 1440,
				"reaction": "Here, wash that sting off. Both of us earned a rest.",
				"roster": [{ "species_id": "crobat", "level": 35 }, { "species_id": "tentacruel", "level": 36 }],
				"intro": ["Warden Agatha brews remedies for the entire basin — let's measure your resilience!"],
				"defeat": ["Balanced and bold! Once the 3rd vat glows, Agatha awaits across the north bridge."],
			},
		],
	},
	"trial_05_yara": {
		"badge": "Reef Emblem",
		"verb_locked": "SLUICES",
		"verb_open": "LAGOON OPEN",
		"ordered": false,
		"switches": [
			{ "id": "sw_sw_reef", "pos": Vector2(-156.0, 96.0),  "label": "SW CORAL SLUICE", "opens_subgate": "bridge_west_coral" },
			{ "id": "sw_se_reef", "pos": Vector2(156.0, 96.0),   "label": "SE CORAL SLUICE", "opens_subgate": "bridge_east_coral" },
			{ "id": "sw_nw_tide", "pos": Vector2(-156.0, -50.0), "label": "NW TIDE LOCK",    "opens_subgate": "" },
			{ "id": "sw_ne_tide", "pos": Vector2(156.0, -50.0),  "label": "NE TIDE LOCK",    "opens_subgate": "" },
		],
		"obstacles": [
			# Deep crystal lagoon pools around central fountains (leaving marble aqueducts & rising bridges!)
			Rect2(-118.0, -14.0, 236.0, 74.0), # Central twin-fountain lagoon basin
			Rect2(-238.0, 146.0, 180.0, 26.0), # SW poolside curb
			Rect2(58.0, 146.0, 180.0, 26.0),   # SE poolside curb
		],
		"subgates": [
			{ "id": "bridge_west_coral", "pos": Vector2(-156.0, 22.0), "size": Vector2(64.0, 68.0), "kind": "bridge", "color": Color("#2CC8F4"), "unlock_by": ["sw_sw_reef"] },
			{ "id": "bridge_east_coral", "pos": Vector2(156.0, 22.0),  "size": Vector2(64.0, 68.0), "kind": "bridge", "color": Color("#2CC8F4"), "unlock_by": ["sw_se_reef"] },
		],
		"bridge_walk_overrides": [
			{ "subgate_id": "bridge_west_coral", "blocks_rect": Rect2(-240.0, -14.0, 126.0, 74.0) },
			{ "subgate_id": "bridge_east_coral", "blocks_rect": Rect2(114.0, -14.0, 126.0, 74.0) },
		],
		"guide_hint": "Grass and Electric moves make waves against Warden Marina's Marine Water team! Turn the SW & SE Coral Sluices to raise the sunken pearl bridges across the lagoon, then lock both northern Tide Locks!",
		"wrong_order_msg": "Unlock all 4 Lagoon Sluice Locks to calm the tidal barrier!",
		"solved_msg": "WHOOSH! All four Coral Sluices aligned — the crystal tide calmed and opened the diving pier to Warden Marina!",
		"trainers": [
			{
				"id": "gym5_reef_diver_kai", "name": "Reef Diver Kai", "role": "scout_male",
				"pos": Vector2(-92.0, 96.0), "facing": Vector2.RIGHT, "sight": 58.0, "prize": 1620,
				"reaction": "That was worth coming up for air.",
				"roster": [{ "species_id": "lanturn", "level": 38 }, { "species_id": "nautilore", "level": 39 }],
				"intro": ["Dive right in! Nautilus Lagoon's currents sweep away unprepared challengers!"],
				"defeat": ["You rode that wave cleanly! Turn the SW Sluice to raise the western coral bridge."],
			},
			{
				"id": "gym5_reef_swimmer_marina", "name": "Lagoon Ace Della", "role": "ace_trainer",
				"pos": Vector2(92.0, 96.0), "facing": Vector2.LEFT, "sight": 58.0, "prize": 1680,
				"reaction": "I thought I had you when the tide turned.",
				"roster": [{ "species_id": "starmie", "level": 39 }, { "species_id": "vaporeon", "level": 40 }],
				"intro": ["Warden Marina trained us beneath these marble arches — let's test your surf form!"],
				"defeat": ["Splendid splash! Crank the SE Coral Sluice to raise the eastern bridge too."],
			},
			{
				"id": "gym5_reef_surfer_trio", "name": "Tide Rider Corin", "role": "reef_diver",
				"pos": Vector2(-118.0, -56.0), "facing": Vector2.DOWN, "sight": 56.0, "prize": 1720,
				"reaction": "My board's halfway to the next island by now.",
				"roster": [{ "species_id": "kingdra", "level": 41 }, { "species_id": "gyarados", "level": 42 }],
				"intro": ["You raised the sunken coral bridges! Ready for deep-water pressure?"],
				"defeat": ["Smooth sailing! Lock the NW & NE Tide Locks to calm Marina's waterfall gate."],
			},
			{
				"id": "gym5_reef_pearl_aria", "name": "Pearl Diver Aria", "role": "villager_lass",
				"pos": Vector2(118.0, -56.0), "facing": Vector2.DOWN, "sight": 56.0, "prize": 1760,
				"reaction": "Lost a pearl down there. Found a rival.",
				"roster": [{ "species_id": "lapras", "level": 43 }, { "species_id": "milotic", "level": 44 }],
				"intro": ["Every droplet in Nautilus Lagoon mirrors a trainer's spirit!"],
				"defeat": ["Crystal clear! Warden Marina is waiting atop her Pearl Dais."],
			},
		],
	},
	"trial_06_cael": {
		"badge": "Glacier Emblem",
		"verb_locked": "PRISMS",
		"verb_open": "GLACIER OPEN",
		"ordered": true,
		"order": ["sw_west_ice", "sw_center_ice", "sw_east_ice"],
		"ice_rink_rect": Rect2(-220.0, -112.0, 440.0, 260.0),
		"safe_snow_rects": [
			Rect2(-210.0, -4.0, 84.0, 72.0),   # West Prism snow island (-168, +32)
			Rect2(-42.0, -54.0, 84.0, 72.0),   # Center Prism snow island (0, -18)
			Rect2(126.0, -92.0, 84.0, 72.0),   # East Prism snow island (+168, -56)
			Rect2(-56.0, -124.0, 112.0, 36.0), # North Gate snow landing
		],
		"switches": [
			{ "id": "sw_west_ice",   "pos": Vector2(-168.0, 32.0), "label": "WEST AURORA PRISM (#1)",   "opens_subgate": "" },
			{ "id": "sw_center_ice", "pos": Vector2(0.0, -18.0),   "label": "CENTER GLACIER PRISM (#2)", "opens_subgate": "" },
			{ "id": "sw_east_ice",   "pos": Vector2(168.0, -56.0), "label": "EAST AURORA PRISM (#3)",   "opens_subgate": "" },
		],
		"obstacles": [
			# Faceted Glacier Ice-Bumper Pillars (1:1 synced with 3D ice bumpers!)
			Rect2(-124.0, 80.0, 32.0, 32.0),   # (-108, +96)
			Rect2(92.0, 80.0, 32.0, 32.0),     # (+108, +96)
			Rect2(-76.0, -34.0, 32.0, 32.0),   # (-60, -18)
			Rect2(92.0, -34.0, 32.0, 32.0),    # (+108, -18)
			Rect2(-124.0, -92.0, 32.0, 32.0),  # (-108, -76)
		],
		"subgates": [],
		"guide_hint": "Fire, Fighting, Rock, and Steel moves shatter Warden Ingrid's Ice team! Glide across the mirror-ice skating rink using the crystal bumpers to chime the 3 Aurora Prisms in order: WEST (#1) -> CENTER (#2) -> EAST (#3)! Press [R] anytime to slide back to the lobby.",
		"wrong_order_msg": "CRACK! The aurora beam refracted off-course! Chime the Prisms in order: WEST (#1) -> CENTER (#2) -> EAST (#3)!",
		"solved_msg": "SHING! The polar aurora sang across all three Glacier Prisms — the frost wall shattered before Warden Ingrid!",
		"trainers": [
			{
				"id": "gym6_ice_skater_freya", "name": "Glacier Skater Freya", "role": "scout_female",
				"pos": Vector2(-168.0, 62.0), "facing": Vector2.DOWN, "sight": 56.0, "prize": 1940,
				"reaction": "I missed the landing. You stuck yours.",
				"roster": [{ "species_id": "glalie", "level": 46 }, { "species_id": "cryodon", "level": 47 }],
				"intro": ["Careful on the mirror ice! One slip and our frost squad freezes you solid!"],
				"defeat": ["Graceful glide! Tap the West Aurora Prism (#1) here, then skate to Center (#2)!"],
			},
			{
				"id": "gym6_ice_warden_bjorn", "name": "Frost Ranger Bjorn", "role": "dojo_master",
				"pos": Vector2(30.0, 6.0), "facing": Vector2.LEFT, "sight": 52.0, "prize": 2020,
				"reaction": "I owe the night patrol a story about this one.",
				"roster": [{ "species_id": "walrein", "level": 47 }, { "species_id": "weavile", "level": 48 }],
				"intro": ["Only hearth-fire resolve melts Whitecap Village's chill. Show me yours on Center Island!"],
				"defeat": ["Warm heart, crisp tactics! Chime the Center Prism (#2), then glide over to East (#3)."],
			},
			{
				"id": "gym6_ice_boarder_sven", "name": "Snowboarder Sven", "role": "scout_male",
				"pos": Vector2(196.0, -24.0), "facing": Vector2.LEFT, "sight": 54.0, "prize": 2080,
				"reaction": "I usually get a softer landing than that.",
				"roster": [{ "species_id": "mamoswine", "level": 49 }, { "species_id": "froslass", "level": 50 }],
				"intro": ["Sick carve off the glacier bumper! Let's see if your team handles sub-zero speed!"],
				"defeat": ["Total wipeout! Strike the East Aurora Prism (#3) right behind me to shatter Ingrid's gate!"],
			},
			{
				"id": "gym6_ice_ace_astrid", "name": "Aurora Ace Astrid", "role": "ace_trainer",
				"pos": Vector2(-40.0, -104.0), "facing": Vector2.RIGHT, "sight": 56.0, "prize": 2140,
				"reaction": "Look up. You can see the lights through the ice.",
				"roster": [{ "species_id": "cryodon", "level": 51 }, { "species_id": "aurorus", "level": 52 }],
				"intro": ["When the lights go out, my Aurorus lights the trail with her sails. Watch for the blue flash."],
				"defeat": ["You melted right through our defense! Warden Ingrid awaits at the summit."],
			},
		],
	},
	"trial_07_orin": {
		"badge": "Canopy Emblem",
		"verb_locked": "MIRRORS",
		"verb_open": "CANOPY OPEN",
		"ordered": false,
		"switches": [
			{ "id": "sw_se_fern",   "pos": Vector2(168.0, 108.0),  "label": "SE FERN SUN-MIRROR",     "opens_subgate": "" },
			{ "id": "sw_sw_bloom",  "pos": Vector2(-168.0, 74.0),  "label": "SW BLOOM SUN-MIRROR",    "opens_subgate": "" },
			{ "id": "sw_mid_sap",   "pos": Vector2(4.0, 12.0),     "label": "HEARTWOOD SAP PRISM",    "opens_subgate": "" },
			{ "id": "sw_ne_canopy", "pos": Vector2(164.0, -52.0),  "label": "NE CANOPY SUN-MIRROR",   "opens_subgate": "" },
		],
		"obstacles": [
			# Towering Living Cycad Hedge Labyrinth Walls (1:1 with 3D hedge walls!)
			Rect2(-180.0, 106.0, 144.0, 28.0), # South-West Hedge (-108, +120)
			Rect2(36.0, 50.0, 144.0, 28.0),    # Mid-East Hedge (+108, +64)
			Rect2(-132.0, -30.0, 144.0, 28.0), # Central-West Hedge (-60, -16)
			Rect2(26.0, -94.0, 132.0, 28.0),   # North-East Hedge (+92, -80)
		],
		"subgates": [],
		"guide_hint": "Fire, Ice, Flying, and Poison moves cut through Warden Basil's Grass Conservatory! Weave through the living cycad hedge labyrinth to align all 4 Botanical Sun-Mirrors and bloom open the canopy gate!",
		"wrong_order_msg": "Align all 4 Sun-Mirror Pedestals hidden throughout the Conservatory maze!",
		"solved_msg": "Golden sunlight converged across all four Botanical Prisms — the ancient vine gate bloomed open before Warden Basil!",
		"trainers": [
			{
				"id": "gym7_canopy_bot_sylva", "name": "Conservatory Botanist Sylva", "role": "villager_botanist",
				"pos": Vector2(118.0, 108.0), "facing": Vector2.LEFT, "sight": 58.0, "prize": 2280,
				"reaction": "You shook the pollen right out of my hair.",
				"roster": [{ "species_id": "amberglow", "level": 54 }, { "species_id": "exeggutor", "level": 55 }],
				"intro": ["These prehistoric cycad hedges have bloomed for centuries! Can you find your way through?"],
				"defeat": ["Radiant battle! Don't miss the SE Sun-Mirror tucked right behind me!"],
			},
			{
				"id": "gym7_canopy_keeper_rowen", "name": "Canopy Keeper Rowen", "role": "lab_assistant_m",
				"pos": Vector2(-118.0, 74.0), "facing": Vector2.RIGHT, "sight": 58.0, "prize": 2360,
				"reaction": "Even the ferns are leaning in to watch you.",
				"roster": [{ "species_id": "cycadwing", "level": 55 }, { "species_id": "leafeon", "level": 56 }],
				"intro": ["Warden Basil listens to every leaf in this glasshouse — let's hear your squad's rhythm!"],
				"defeat": ["Harmony achieved! Rotate the SW Bloom Mirror, then cut north through the central hedge."],
			},
			{
				"id": "gym7_canopy_ranger_fern", "name": "Verdant Ranger Fern", "role": "ranger",
				"pos": Vector2(110.0, -48.0), "facing": Vector2.DOWN, "sight": 56.0, "prize": 2420,
				"reaction": "That rustle? The whole canopy's applauding.",
				"roster": [{ "species_id": "venusaur", "level": 57 }, { "species_id": "roserade", "level": 58 }],
				"intro": ["Watch for falling amber pollen! The NE Canopy Alcove is my garden!"],
				"defeat": ["That northeast mirror catches the morning sun. My Roserade waits there for the very first ray."],
			},
			{
				"id": "gym7_canopy_sage_cedar", "name": "Elder Botanist Cedar", "role": "relic_appraiser",
				"pos": Vector2(-128.0, -76.0), "facing": Vector2.RIGHT, "sight": 58.0, "prize": 2480,
				"reaction": "I planted that first hedge. It was shorter than you.",
				"roster": [{ "species_id": "torterra", "level": 59 }, { "species_id": "cycadwing", "level": 60 }],
				"intro": ["One last trial beneath the glass skylight before Warden Basil's terrace!"],
				"defeat": ["You have the patience of ancient timber. Step up to Warden Basil!"],
			},
		],
	},
	"trial_08_draka": {
		"badge": "Apex Emblem",
		"verb_locked": "RUNES",
		"verb_open": "VAULT OPEN",
		"ordered": true,
		"order": ["sw_triassic", "sw_jurassic", "sw_cretaceous", "sw_apex_seal"],
		"switches": [
			{ "id": "sw_triassic",   "pos": Vector2(-190.0, 6.0),  "label": "TRIASSIC FLAME RUNE (#1)",   "opens_subgate": "" },
			{ "id": "sw_jurassic",   "pos": Vector2(0.0, 44.0),    "label": "JURASSIC FANG RUNE (#2)",    "opens_subgate": "" },
			{ "id": "sw_cretaceous", "pos": Vector2(190.0, 6.0),   "label": "CRETACEOUS CROWN RUNE (#3)", "opens_subgate": "" },
			{ "id": "sw_apex_seal",  "pos": Vector2(0.0, -72.0),   "label": "APEX EPOCH SEAL (#4)",       "opens_subgate": "" },
		],
		"obstacles": [
			# Two massive sunken abyssal chasms + south/north isolation gaps so West & East Wings are ONLY reachable via Epoch Warp Pads!
			Rect2(-118.0, -138.0, 56.0, 290.0), # West Abyssal Chasm
			Rect2(62.0, -138.0, 56.0, 290.0),   # East Abyssal Chasm
			Rect2(-240.0, 128.0, 178.0, 24.0),  # South-West Chasm separating Lobby from West Wing
			Rect2(62.0, 128.0, 178.0, 24.0),    # South-East Chasm separating Lobby from East Wing
			Rect2(-240.0, -138.0, 178.0, 26.0), # North-West Chasm
			Rect2(62.0, -138.0, 178.0, 26.0),   # North-East Chasm
		],
		"warp_pads": [
			{ "id": "wp_c_to_w", "pos": Vector2(-42.0, 124.0),  "dest": Vector2(-168.0, 76.0),  "label": "TRIASSIC WING" },
			{ "id": "wp_w_to_c", "pos": Vector2(-168.0, 108.0), "dest": Vector2(-42.0, 88.0),   "label": "CENTRAL NAVE" },
			{ "id": "wp_w_to_e", "pos": Vector2(-168.0, -68.0), "dest": Vector2(168.0, 76.0),   "label": "CRETACEOUS WING" },
			{ "id": "wp_e_to_w", "pos": Vector2(168.0, 108.0),  "dest": Vector2(-168.0, -34.0), "label": "TRIASSIC WING" },
			{ "id": "wp_e_to_n", "pos": Vector2(168.0, -68.0),  "dest": Vector2(0.0, -36.0),    "label": "APEX ALTAR" },
			{ "id": "wp_c_to_e", "pos": Vector2(42.0, 124.0),   "dest": Vector2(168.0, 76.0),   "label": "CRETACEOUS WING" },
		],
		"subgates": [],
		"guide_hint": "Ice, Fairy, Fighting, and Ground moves pierce Warden Ramona's Dragon & Steel Apex squad! Step onto the glowing Epoch Warp Pads to cross the cathedral chasms and ignite all 4 Dragon Runes in chronological order: TRIASSIC (West) -> JURASSIC (Center) -> CRETACEOUS (East) -> APEX SEAL (North)!",
		"wrong_order_msg": "The ancient Dragon Runes rejected that era! Ignite them in order: TRIASSIC (West #1) -> JURASSIC (Center #2) -> CRETACEOUS (East #3) -> APEX SEAL (North #4)!",
		"solved_msg": "THOOM! Triassic, Jurassic, Cretaceous, and Apex roared as one — the golden Vault Seal shattered before Warden Ramona!",
		"trainers": [
			{
				"id": "gym8_dragon_ace_valen", "name": "Dragon Knight Valen", "role": "dojo_master",
				"pos": Vector2(-144.0, 46.0), "facing": Vector2.DOWN, "sight": 54.0, "prize": 2750,
				"reaction": "Lower the banner. Our challenger earned the crossing.",
				"roster": [{ "species_id": "flygon", "level": 62 }, { "species_id": "aggron", "level": 63 }],
				"intro": ["Welcome to the Triassic West Wing! Prove your squad fears no ancient drake!"],
				"defeat": ["Worthy of the Citadel! Light the Triassic Rune (#1), then warp back to Center for Jurassic (#2)."],
			},
			{
				"id": "gym8_dragon_tamer_kora", "name": "Dragon Tamer Kora", "role": "ace_trainer",
				"pos": Vector2(40.0, 6.0), "facing": Vector2.LEFT, "sight": 52.0, "prize": 2820,
				"reaction": "Easy, partner. We still get to fly home together.",
				"roster": [{ "species_id": "salamence", "level": 63 }, { "species_id": "metagross", "level": 64 }],
				"intro": ["The Jurassic Nave belongs to apex steel and scale! Show me your fire!"],
				"defeat": ["Unstoppable! Once Jurassic (#2) blazes, warp to the East Wing for Cretaceous (#3)."],
			},
			{
				"id": "gym8_dragon_lady_selene", "name": "Apex Duelist Selene", "role": "sparring_attendant",
				"pos": Vector2(144.0, 46.0), "facing": Vector2.DOWN, "sight": 54.0, "prize": 2880,
				"reaction": "I thought I had a turn to spare. Just one.",
				"roster": [{ "species_id": "haxorus", "level": 65 }, { "species_id": "tyrantrum", "level": 66 }],
				"intro": ["Warden Ramona only grants the Apex Emblem to legends in the making!"],
				"defeat": ["Breathtaking! Light the Cretaceous Rune (#3), then take the crimson north pad to the Apex Seal!"],
			},
			{
				"id": "gym8_dragon_lord_dante", "name": "Vault Champion Dante", "role": "odessa",
				"pos": Vector2(-38.0, -96.0), "facing": Vector2.RIGHT, "sight": 54.0, "prize": 2980,
				"reaction": "Ramona will want to see that for herself.",
				"roster": [{ "species_id": "garchomp", "level": 67 }, { "species_id": "hydreigon", "level": 68 }],
				"intro": ["You crossed all three Epochs! Best me before you touch the final Apex Seal!"],
				"defeat": ["The fourth seal guards the stairs. Past it, the twin arches play tricks on your sense of direction."],
			},
		],
	},
}

var _active_spec: Dictionary = {}
var _switch_nodes: Dictionary = {} # switch_id -> _ElementalPuzzleSwitch
var _subgate_cols: Dictionary = {} # subgate_id -> CollisionShape2D
var _subgate_specs_list: Array = []
var _puzzle_barrier_body: StaticBody2D = null
var _puzzle_barrier_col: CollisionShape2D = null
const WARDEN_WELCOME := {
	"trial_02_mirei": [
		"Hear that hum? You just put the lights back on over both bridges.",
		"My Pteravolt learned to fly between those wires. Let's see if you can bring it down.",
	],
	"trial_03_garrick": [
		"My first hammer's in that wall. The head flew off and I was too embarrassed to ask for it back.",
		"Grip steady. Eyes up. Tell me what your first mistake taught you.",
	],
	"trial_04_soren": [
		"Bogstilt rule. If the mud takes a boot, let it. My apprentice lost a perfectly good pair trying to save one.",
		"Same goes for a bad matchup. Know when to switch.",
	],
	"trial_05_yara": [
		"I used to swim beside the night ferry. One foggy evening Lapras carried me home to the wrong island.",
		"Best mistake either of us ever made. Ready to race the tide?",
	],
	"trial_06_cael": [
		"Put your ear to the ice. That tapping is a nursery of Cryodon under our feet.",
		"We finish before they wake up. Believe me, you want that.",
	],
	"trial_07_orin": [
		"That fern was a brown smear in a fossil when I was your age. Yesterday it stole my lunch.",
		"Stay off the roots. Everything else is fair game.",
	],
	"trial_08_draka": [
		"I watched your rival climb the last flight twice. Once for the view, once to carry a tired partner.",
		"Seven emblems got you here. Let's see what you do when the wind turns.",
	],
}

var _elemental_trainers: Array[OverworldTrainer] = []
var _lobby_visitor_npc: DynamicLoreNPC = null
var _lobby_mascot_critter: AmbientTownCreature = null
var is_puzzle_solved: bool = false

# Gym #6 True Sliding-Ice state + Gym #8 Epoch Warp Pad cooldown!
var _ice_slide_dir: Vector2 = Vector2.ZERO
var _ice_slide_active: bool = false
var _ice_wait_for_new_input: bool = false
var _ice_last_blocked_dir: Vector2 = Vector2.ZERO
var _warp_cooldown: float = 0.0
var _warp_pads_data: Array = []

const GYM_LOBBY_LIFE: Dictionary = {
	"trial_02_mirei": {
		"npc_name": "Volt Fan Tim", "npc_role": "youngster",
		"npc_lines": ["Galvona Gym's laser-gate circuit feels straight out of Mauville and Sunyshore! Flip both side substation breakers to reach the central fuse!"],
		"mascot": "pteravolt", "mascot_name": "Gym Pteravolt",
		"mascot_line": "The Galvona Gym mascot Pteravolt ruffles its crackling crest feathers and cheers you on!",
	},
	"trial_03_garrick": {
		"npc_name": "Hiker Colm", "npc_role": "scout_male",
		"npc_lines": ["Whew, the magma moat in Kilnwick Forge could boil stew in seconds! Turn the West & East Forge Valves to lower the iron drawbridges!"],
		"mascot": "torkoal", "mascot_name": "Forge Torkoal",
		"mascot_line": "Kilnwick's resident Torkoal puffs a warm ring of white steam from its shell beside the lobby hearth!",
	},
	"trial_04_soren": {
		"npc_name": "Herbalist Bea", "npc_role": "villager_lass",
		"npc_lines": ["Warden Agatha built this zig-zag cypress boardwalk over the glowing marsh! Follow it carefully and stir the 3 Alchemy Vats in order: SW -> NE -> NW!"],
		"mascot": "sapshell", "mascot_name": "Bayou Sapshell",
		"mascot_line": "A gentle Sapshell naps on the mossy cypress boards, its amber shell glowing softly in the marsh lantern light!",
	},
	"trial_05_yara": {
		"npc_name": "Tide Kid Leo", "npc_role": "youngster",
		"npc_lines": ["Nautilus Lagoon's turquoise pool hides two submerged pearl bridges! Turn the SW & SE Coral Sluices to raise them out of the water!"],
		"mascot": "nautilore", "mascot_name": "Lagoon Nautilore",
		"mascot_line": "The Nautilus Gym's cheerful Nautilore bobs gently beside the lagoon pool and chirps!",
	},
	"trial_06_cael": {
		"npc_name": "Glacier Guide Tor", "npc_role": "relic_appraiser",
		"npc_lines": ["Watch your momentum on Whitecap Village's mirror ice! Use the crystal glacier bumpers to stop on each snow island and chime the Prisms WEST -> CENTER -> EAST!"],
		"mascot": "cryodon", "mascot_name": "Glacier Cryodon",
		"mascot_line": "A young Cryodon frosts tiny snowflakes over the glacier entrance stones and nods respectfully!",
	},
	"trial_07_orin": {
		"npc_name": "Botany Student Lin", "npc_role": "villager_lass",
		"npc_lines": ["Warden Basil's living cycad hedges form a real botanical maze! Track down all 4 Sun-Mirrors hidden in the garden alcoves to bloom the vine gate!"],
		"mascot": "microrapt", "mascot_name": "Canopy Microrapt",
		"mascot_line": "A feathered Microrapt hops playfully near the conservatory sunbeams and chirps hello!",
	},
	"trial_08_draka": {
		"npc_name": "Dragon Ace Vesper", "npc_role": "odessa",
		"npc_lines": ["This is the eighth and final Warden Trial! Use the glowing Epoch Warp Pads to cross the cathedral chasms and light all 4 Era Runes chronologically!"],
		"mascot": "velorix", "mascot_name": "Vault Velorix",
		"mascot_line": "A battle-scarred Velorix watches challengers enter Pteros Peak Apex Vault with fierce golden eyes!",
	},
}


func _ready() -> void:
	var resolved_tid := _resolve_active_trial_id()
	var tprof := GymArenas.get_trial_profile(resolved_tid)
	trial_id = str(tprof.get("trial_id", "trial_02_mirei"))
	_active_spec = GYM_GAMEPLAY_SPECS.get(trial_id, GYM_GAMEPLAY_SPECS["trial_02_mirei"]) as Dictionary
	gym_title = str(tprof.get("title", "WARDEN TRIAL ARENA"))
	gym_subtitle = str(tprof.get("subtitle", "WARDEN TRIAL"))
	gym_element = str(tprof.get("element", "electric"))
	warden_display_name = str(GameState.get_trial_data(trial_id).get("warden_name", "Warden")) if GameState != null else "Warden"
	trial_badge_name = str(_active_spec.get("badge", "Apex Emblem"))
	guide_gift_item_id = "amber_tonic"
	guide_gift_display_name = "Amber Tonic"
	guide_type_hint = str(_active_spec.get("guide_hint", "Solve the Gym puzzle to unlock the Warden Dais!"))
	puzzle_progress_verb = str(_active_spec.get("verb_locked", "SWITCHES"))
	puzzle_cleared_verb = str(_active_spec.get("verb_open", "GATE OPEN"))
	var sw_arr: Array = _active_spec.get("switches", []) as Array
	puzzle_total_switches = maxi(1, sw_arr.size())
	room_size = Vector2(480.0, 544.0)
	_title_text = gym_title

	super._ready()
	if is_instance_valid(player) and not _restored_from_battle_return:
		player.global_position = Vector2(0.0, 232.0)
		player.set_facing(Vector2.UP)
		if is_instance_valid(follower):
			follower.global_position = Vector2(0.0, 248.0)
	_sync_all_puzzle_visuals()


func _populate_preset_contents() -> void:
	var props := Node2D.new()
	props.name = "PresetProps"
	props.y_sort_enabled = true
	props.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	entities_layer.add_child(props)

	trial_statues.clear()
	_switch_nodes.clear()
	_subgate_cols.clear()
	_elemental_trainers.clear()
	_subgate_specs_list = (_active_spec.get("subgates", []) as Array).duplicate(true)
	_warp_pads_data = (_active_spec.get("warp_pads", []) as Array).duplicate(true)

	# Keep TrialEnergyBarrier + ApexTrialWarden inside PresetProps for 100% compatibility!
	_build_trial_arena_preset(props)
	var badge_barrier := props.get_node_or_null("TrialEnergyBarrier") as Node2D
	if is_instance_valid(badge_barrier):
		badge_barrier.position = Vector2(0.0, 160.0)
	var warden_nd := props.get_node_or_null("ApexTrialWarden") as Node2D
	if is_instance_valid(warden_nd):
		warden_nd.position = Vector2(0.0, -214.0)
		if warden_nd is ApexWardenNPC and WARDEN_WELCOME.has(trial_id):
			warden_nd.pre_battle_lines = PackedStringArray(WARDEN_WELCOME[trial_id])

	# 1. Zone 1 — Spacious Classic Pokémon Gym Entrance Lobby (Y = +206..+212px)
	build_trial_guide_npc(Vector2(-160.0, 206.0), props)
	build_trial_statue("TrialStatueWest", Vector2(-86.0, 212.0), props)
	build_trial_statue("TrialStatueEast", Vector2(86.0, 212.0), props)
	build_reset_puzzle_pedestal(Vector2(160.0, 206.0), props)

	# 2. Check if Gym is legitimately cleared OR its puzzle was already fully solved!
	var already_cleared := _is_this_gym_cleared() or (GameState != null and bool(GameState.get_flag(StoryFlags.get_gym_puzzle_solved_flag(trial_id), false)))
	var sw_arr: Array = _active_spec.get("switches", []) as Array
	if already_cleared:
		for sw_raw in sw_arr:
			var sid := str((sw_raw as Dictionary).get("id", ""))
			if not sid.is_empty():
				puzzle_switches_solved[sid] = true
	is_puzzle_solved = _are_all_switches_lit()

	# 3. Per-Gym Unique Interior Wall / Chasm / Hedge / Ice-Bumper Solid Colliders + Sanctum Terrace Retaining Walls!
	var obs_body := StaticBody2D.new()
	obs_body.name = "GymUniqueLayoutObstacles"
	obs_body.collision_layer = 2
	obs_body.collision_mask = 0
	props.add_child(obs_body)
	# Elevated Sanctum Retaining Walls flanking the center ceremonial staircase so players MUST pass through GymPuzzleBarrier!
	_add_wall_segment(obs_body, Rect2(-240.0, -148.0, 184.0, 24.0))
	_add_wall_segment(obs_body, Rect2(56.0, -148.0, 184.0, 24.0))
	for rect_v in (_active_spec.get("obstacles", []) as Array):
		if rect_v is Rect2:
			_add_wall_segment(obs_body, rect_v as Rect2)

	# 4. Per-Gym Toggleable Sub-Gates (Laser Doors in Gym 2) & Retractable Drawbridges (Gyms 3 & 5)!
	var walk_ovr_map: Dictionary = {}
	for ov in (_active_spec.get("bridge_walk_overrides", []) as Array):
		var od := ov as Dictionary
		walk_ovr_map[str(od.get("subgate_id", ""))] = od.get("blocks_rect", Rect2()) as Rect2
	for sg_raw in _subgate_specs_list:
		var sg := sg_raw as Dictionary
		var gid := str(sg.get("id", ""))
		var gpos: Vector2 = sg.get("pos", Vector2.ZERO) as Vector2
		var gsz: Vector2 = sg.get("size", Vector2(56.0, 24.0)) as Vector2
		var gbody := StaticBody2D.new()
		gbody.name = "GymSubGate_%s" % gid
		gbody.collision_layer = 2
		gbody.collision_mask = 0
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		if walk_ovr_map.has(gid):
			var br: Rect2 = walk_ovr_map[gid] as Rect2
			gbody.position = br.position + br.size * 0.5
			sh.size = br.size
		else:
			gbody.position = gpos
			sh.size = gsz
		col.shape = sh
		gbody.add_child(col)
		props.add_child(gbody)
		_subgate_cols[gid] = col

	# 5. Zone 2 — Per-Gym Unique Playable Elemental Puzzle Switches!
	for sw_raw in sw_arr:
		var sw_d := sw_raw as Dictionary
		var sid := str(sw_d.get("id", ""))
		var sw := _ElementalPuzzleSwitch.new()
		sw.name = "GymPuzzleSwitch_%s" % sid
		sw.switch_id = sid
		sw.display_label = str(sw_d.get("label", "GYM MECHANISM"))
		sw.owner_gym = self
		sw.is_active = is_puzzle_switch_solved(sid)
		sw.position = sw_d.get("pos", Vector2.ZERO) as Vector2
		props.add_child(sw)
		_switch_nodes[sid] = sw

	# 6. Main Elemental Puzzle Gate separating Zone 2 from Zone 3 Warden Sanctum (Y = -124px -> Z = -3.875m)
	_puzzle_barrier_body = StaticBody2D.new()
	_puzzle_barrier_body.name = "GymPuzzleBarrier"
	_puzzle_barrier_body.position = Vector2(0.0, -124.0)
	_puzzle_barrier_body.collision_layer = 2
	_puzzle_barrier_body.collision_mask = 0
	_puzzle_barrier_col = CollisionShape2D.new()
	var bsh := RectangleShape2D.new()
	bsh.size = Vector2(148.0, 18.0)
	_puzzle_barrier_col.shape = bsh
	_puzzle_barrier_col.disabled = is_puzzle_solved
	_puzzle_barrier_body.add_child(_puzzle_barrier_col)
	props.add_child(_puzzle_barrier_body)

	# 7. FOUR Distinct Elemental Gym Trainers per Gym with [!] Line-of-Sight Battles & Puzzle Clues!
	var t_specs: Array = _active_spec.get("trainers", []) as Array
	for raw_ts in t_specs:
		if not (raw_ts is Dictionary):
			continue
		var ts := raw_ts as Dictionary
		var tr := OverworldTrainer.new()
		tr.name = "GymTrainer_%s" % str(ts["id"])
		tr.position = ts["pos"] as Vector2
		tr.trainer_id = str(ts["id"])
		tr.display_name = str(ts["name"])
		tr.facing_dir = ts["facing"] as Vector2
		tr.sight_range_px = float(ts.get("sight", 56.0))
		tr.prize_money = int(ts.get("prize", 900))
		tr.gym_trial_id = trial_id
		tr.set_gym_role(str(ts.get("role", "ace_trainer")))
		tr.set_meta("base_facing", ts["facing"] as Vector2)
		var r_arr: Array[Dictionary] = []
		for rm in (ts.get("roster", []) as Array):
			r_arr.append((rm as Dictionary).duplicate(true))
		tr.party_roster = r_arr
		var i_lines: Array[String] = []
		for il in (ts.get("intro", []) as Array):
			i_lines.append(str(il))
		tr.intro_lines = i_lines
		tr.in_battle_defeat_line = str(ts.get("reaction", ""))
		var d_lines: Array[String] = []
		for dl in (ts.get("defeat", []) as Array):
			d_lines.append(str(dl))
		tr.defeated_lines = d_lines
		props.add_child(tr)
		_elemental_trainers.append(tr)

	# 8. Entrance Lobby Life: Visiting Gym Fan + Elemental Gym Mascot Creature!
	var life: Dictionary = GYM_LOBBY_LIFE.get(trial_id, GYM_LOBBY_LIFE["trial_02_mirei"]) as Dictionary
	_lobby_visitor_npc = DynamicLoreNPC.new()
	_lobby_visitor_npc.name = "GymLobbyVisitorNPC"
	_lobby_visitor_npc.npc_id = "%s_lobby_visitor" % trial_id
	_lobby_visitor_npc.dialogue_id = _lobby_visitor_npc.npc_id
	_lobby_visitor_npc.npc_name = str(life.get("npc_name", "Gym Fan"))
	var v_role := str(life.get("npc_role", "youngster"))
	_lobby_visitor_npc.character_role_hint = v_role
	_lobby_visitor_npc.prop_style = "npc"
	_lobby_visitor_npc.enable_ambient_bark = false
	_lobby_visitor_npc.pixel_font = pixel_font
	_lobby_visitor_npc.position = Vector2(146.0, 186.0)
	_lobby_visitor_npc.set_meta("character_role", v_role)
	_lobby_visitor_npc.set_meta("base_facing", Vector2.LEFT)
	var v_lines: Array = life.get("npc_lines", ["Good luck challenging the Warden!"]) as Array
	_lobby_visitor_npc.dialogue_by_act = { 1: v_lines, 2: v_lines, 3: v_lines }
	props.add_child(_lobby_visitor_npc)

	_lobby_mascot_critter = AmbientTownCreature.new()
	_lobby_mascot_critter.name = "GymLobbyMascot"
	_lobby_mascot_critter.species_id = str(life.get("mascot", "pteravolt"))
	_lobby_mascot_critter.display_name = str(life.get("mascot_name", "Gym Mascot"))
	_lobby_mascot_critter.behavior = "sniff"
	_lobby_mascot_critter.sprite_height_m = 0.80
	_lobby_mascot_critter.position = Vector2(-150.0, 172.0)
	_lobby_mascot_critter.flavor_lines = PackedStringArray([str(life.get("mascot_line", "The Gym mascot cheers you on!"))])
	props.add_child(_lobby_mascot_critter)


func _get_extra_diorama_refs() -> Dictionary:
	var npcs: Array[Node] = []
	if is_instance_valid(gym_guide_npc):
		npcs.append(gym_guide_npc)
	if is_instance_valid(_lobby_visitor_npc):
		npcs.append(_lobby_visitor_npc)
	for tr in _elemental_trainers:
		if is_instance_valid(tr):
			npcs.append(tr)
	var critters: Array[Node] = []
	if is_instance_valid(_lobby_mascot_critter):
		critters.append(_lobby_mascot_critter)
	return {
		"gym_ref": self,
		"assistants": npcs,
		"ambient_creatures": critters,
		"trial_id": trial_id,
		"elemental_gym_mode": true,
		"gym_switch_specs": (_active_spec.get("switches", []) as Array).duplicate(true),
		"gym_subgate_specs": _subgate_specs_list.duplicate(true),
	}


func _exit_tree() -> void:
	if is_instance_valid(player):
		player.is_ice_sliding = false
	super._exit_tree()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player) or player.movement_locked or MesozoicUIStyle.is_any_dialogue_open():
		_ice_slide_active = false
		_ice_wait_for_new_input = false
		_ice_last_blocked_dir = Vector2.ZERO
		if is_instance_valid(player):
			player.is_ice_sliding = false
		return

	# 1. Gym #8 Epoch Warp Pads (Saffron / Blackthorn-style glowing floor teleporters across chasms!)
	if _warp_cooldown > 0.0:
		_warp_cooldown = maxf(0.0, _warp_cooldown - delta)
	elif not _warp_pads_data.is_empty():
		for wp_raw in _warp_pads_data:
			var wp := wp_raw as Dictionary
			var wpos: Vector2 = wp.get("pos", Vector2.ZERO) as Vector2
			if player.global_position.distance_to(wpos) <= 16.0:
				var dest: Vector2 = wp.get("dest", Vector2.ZERO) as Vector2
				_warp_cooldown = 0.85
				player.global_position = dest
				if is_instance_valid(follower):
					follower.global_position = dest + Vector2(0.0, 14.0)
				if AudioManager != null:
					AudioManager.play_sfx("conduit_arrive", 0.04, -2.0)
				trigger_stone_rumble_feedback(0.14, 0.06)
				break

	# 2. Gym #6 TRUE Pokémon Sliding-Ice Rink Physics!
	if _active_spec.has("ice_rink_rect"):
		var rink: Rect2 = _active_spec["ice_rink_rect"] as Rect2
		var ppos := player.global_position
		var on_ice := rink.has_point(ppos)
		if on_ice:
			for sr_v in (_active_spec.get("safe_snow_rects", []) as Array):
				if sr_v is Rect2 and (sr_v as Rect2).has_point(ppos):
					on_ice = false
					break
		if on_ice:
			var inp := Input.get_vector("move_left", "move_right", "move_up", "move_down")
			var inp_card := Vector2.ZERO
			if inp.length_squared() > 0.08:
				if absf(inp.x) >= absf(inp.y):
					inp_card = Vector2(signf(inp.x), 0.0)
				else:
					inp_card = Vector2(0.0, signf(inp.y))

			if _ice_wait_for_new_input:
				player.is_ice_sliding = false
				player.velocity = Vector2.ZERO
				if inp_card == Vector2.ZERO:
					_ice_last_blocked_dir = Vector2.ZERO
				elif inp_card != _ice_last_blocked_dir:
					_ice_wait_for_new_input = false
					_ice_slide_dir = inp_card
					_ice_slide_active = true
					player.is_ice_sliding = true
					if AudioManager != null:
						AudioManager.play_sfx("ledge_hop", 0.08, -6.0)
			elif not _ice_slide_active:
				var start_d := inp_card if inp_card != Vector2.ZERO else player.facing_dir
				if absf(start_d.x) >= absf(start_d.y):
					_ice_slide_dir = Vector2(signf(start_d.x), 0.0)
				else:
					_ice_slide_dir = Vector2(0.0, signf(start_d.y))
				if _ice_slide_dir.length_squared() > 0.5:
					_ice_slide_active = true
					player.is_ice_sliding = true
					if AudioManager != null:
						AudioManager.play_sfx("ledge_hop", 0.08, -6.0)

			if _ice_slide_active:
				player.is_ice_sliding = true
				var prev_p := player.global_position
				player.velocity = _ice_slide_dir * (player.move_speed * 1.48)
				player.set_facing(_ice_slide_dir)
				player.move_and_slide()
				if player.global_position.distance_to(prev_p) < 0.35 or player.get_slide_collision_count() > 0:
					_ice_slide_active = false
					_ice_wait_for_new_input = true
					_ice_last_blocked_dir = _ice_slide_dir
					player.is_ice_sliding = false
					player.velocity = Vector2.ZERO
		else:
			_ice_slide_active = false
			_ice_wait_for_new_input = false
			_ice_last_blocked_dir = Vector2.ZERO
			player.is_ice_sliding = false


func _are_all_switches_lit() -> bool:
	var sw_arr: Array = _active_spec.get("switches", []) as Array
	if sw_arr.is_empty():
		return false
	for sw_raw in sw_arr:
		var sid := str((sw_raw as Dictionary).get("id", ""))
		if not sid.is_empty() and not is_puzzle_switch_solved(sid):
			return false
	return true


func _is_subgate_unlocked(sg: Dictionary) -> bool:
	if is_puzzle_solved:
		return true
	var reqs: Array = sg.get("unlock_by", []) as Array
	if reqs.is_empty():
		return false
	for r in reqs:
		if not is_puzzle_switch_solved(str(r)):
			return false
	return true


func activate_elemental_switch(switch_id: String, display_label: String = "") -> bool:
	var key := switch_id.strip_edges().to_lower()
	if is_puzzle_solved:
		open_gym_dialogue(display_label if not display_label.is_empty() else "GYM MECHANISM", PackedStringArray(["The Gym barrier is already open — climb the stairs to challenge %s!" % warden_display_name]), "")
		return false
	if is_puzzle_switch_solved(key):
		open_gym_dialogue(display_label if not display_label.is_empty() else "GYM MECHANISM", PackedStringArray(["This mechanism is already locked in place!"]), "")
		return false

	var is_ordered := bool(_active_spec.get("ordered", false))
	if is_ordered:
		var order_arr: Array = _active_spec.get("order", []) as Array
		if not order_arr.is_empty():
			var next_expected := str(order_arr[clampi(puzzle_switches_solved.size(), 0, order_arr.size() - 1)])
			if key != next_expected:
				puzzle_switches_solved.clear()
				_persist_puzzle_switches()
				_refresh_gym_progress_pill(puzzle_total_switches)
				_sync_all_puzzle_visuals()
				if AudioManager != null:
					AudioManager.play_sfx("ui_cancel", 0.0, -2.0)
				else:
					BattleSFX.play_cue("cancel", self)
				trigger_stone_rumble_feedback(0.18, 0.10)
				elemental_switch_toggled.emit(key, 0, puzzle_total_switches, true)
				open_gym_dialogue("GYM PUZZLE RESET", PackedStringArray([str(_active_spec.get("wrong_order_msg", "Wrong order! Try again!"))]), "")
				return false

	mark_puzzle_switch_solved(key, puzzle_total_switches)
	var solved_now := puzzle_switches_solved.size()
	elemental_switch_toggled.emit(key, solved_now, puzzle_total_switches, false)

	if _are_all_switches_lit():
		is_puzzle_solved = true
		if GameState != null:
			GameState.set_flag(StoryFlags.get_gym_puzzle_solved_flag(trial_id), true, true)
		if is_instance_valid(_puzzle_barrier_col):
			_puzzle_barrier_col.set_deferred("disabled", true)
			_puzzle_barrier_col.disabled = true
		trigger_stone_rumble_feedback(0.32, 0.18)
		if AudioManager != null:
			AudioManager.play_jingle("key_item")
		else:
			BattleSFX.play_cue("level_up", self)
		_sync_all_puzzle_visuals()
		elemental_puzzle_solved.emit(trial_id)
		open_gym_dialogue(gym_title, PackedStringArray([str(_active_spec.get("solved_msg", "The Gym barrier opened!"))]), "")
	else:
		_sync_all_puzzle_visuals()
		var sub_note := ""
		for sg_raw in _subgate_specs_list:
			var sg := sg_raw as Dictionary
			var reqs: Array = sg.get("unlock_by", []) as Array
			if reqs.has(key) and _is_subgate_unlocked(sg):
				sub_note = " A pathway across the arena unlocked!" if str(sg.get("kind", "")) == "bridge" else " A colored laser barrier powered down!"
				break
		open_gym_dialogue(display_label if not display_label.is_empty() else "GYM MECHANISM", PackedStringArray(["Locked %s! (%d / %d active)%s" % [display_label, solved_now, puzzle_total_switches, sub_note]]), "")
	return true


func reset_unsolved_boulders(show_notice: bool = true) -> void:
	## Softlock-proof [R] Reset Pedestal: resets unsolved switches & returns ice-skating players safely to Lobby!
	_ice_slide_active = false
	if _active_spec.has("ice_rink_rect") and is_instance_valid(player):
		player.global_position = Vector2(0.0, 218.0)
		player.set_facing(Vector2.UP)
		if is_instance_valid(follower):
			follower.global_position = Vector2(0.0, 234.0)
	if is_puzzle_solved:
		if AudioManager != null:
			AudioManager.play_sfx("ui_cursor", 0.02, -2.0)
		if show_notice:
			open_gym_dialogue("PUZZLE RESET PEDESTAL", PackedStringArray(["This Gym's barrier is already open — no reset needed!"]), "")
		return
	var had_any := not puzzle_switches_solved.is_empty()
	puzzle_switches_solved.clear()
	_persist_puzzle_switches()
	_refresh_gym_progress_pill(puzzle_total_switches)
	_sync_all_puzzle_visuals()
	if had_any:
		trigger_stone_rumble_feedback(0.16, 0.08)
	elif AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -2.0)
	gym_puzzle_reset.emit()
	if show_notice:
		var msg := "All Gym mechanisms reset to their starting state!" if had_any else "Returned safely to the Gym entrance!"
		open_gym_dialogue("PUZZLE RESET PEDESTAL", PackedStringArray([msg]), "")


func _sync_all_puzzle_visuals() -> void:
	for sid in _switch_nodes.keys():
		var sw := _switch_nodes[sid] as _ElementalPuzzleSwitch
		if is_instance_valid(sw):
			sw.is_active = is_puzzle_switch_solved(str(sid))
		if is_instance_valid(_trial_hd2d_stage) and _trial_hd2d_stage.has_method("set_elemental_switch_lit"):
			_trial_hd2d_stage.call("set_elemental_switch_lit", str(sid), is_puzzle_switch_solved(str(sid)))
	for sg_raw in _subgate_specs_list:
		var sg := sg_raw as Dictionary
		var gid := str(sg.get("id", ""))
		var is_open := _is_subgate_unlocked(sg)
		if _subgate_cols.has(gid) and is_instance_valid(_subgate_cols[gid]):
			(_subgate_cols[gid] as CollisionShape2D).set_deferred("disabled", is_open)
			(_subgate_cols[gid] as CollisionShape2D).disabled = is_open
		if is_instance_valid(_trial_hd2d_stage) and _trial_hd2d_stage.has_method("set_elemental_subgate_open"):
			_trial_hd2d_stage.call("set_elemental_subgate_open", gid, is_open)
	if is_instance_valid(_puzzle_barrier_col):
		_puzzle_barrier_col.disabled = is_puzzle_solved
	if is_instance_valid(_trial_hd2d_stage) and _trial_hd2d_stage.has_method("set_elemental_barrier_open"):
		_trial_hd2d_stage.call("set_elemental_barrier_open", is_puzzle_solved)


class _ElementalPuzzleSwitch extends StaticBody2D:
	var switch_id: String = ""
	var display_label: String = "GYM SWITCH"
	var is_active: bool = false
	var owner_gym: ElementalTrialGym = null

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(24.0, 22.0)
		col.shape = sh
		add_child(col)

	func interact(_player: OverworldPlayer = null) -> void:
		if is_instance_valid(owner_gym):
			owner_gym.activate_elemental_switch(switch_id, display_label)
