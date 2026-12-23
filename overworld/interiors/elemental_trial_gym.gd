class_name ElementalTrialGym
extends "res://scenes/gyms/WardenGymBase.gd"

## Full Classic Pokémon-Style Elemental Gym Controller for Apex Trials #2-#8!
## Wired directly onto res://overworld/interiors/trial_arena_interior.tscn:
##  - Entrance Lobby: Trial Guide Clyde (free Amber Tonic + custom type-matchup & puzzle hint),
##    interactive Twin Carved Trial Statues (engrave player name on victory!), and [R] Reset Pedestal.
##  - Unique Gym-Specific Playable Puzzles across all 7 Gyms (3 switches + ordered/free mechanics +
##    live 3D glowing switch pedestals & animated Elemental Barrier Gate + StoryFlags persistence).
##  - 2 Elemental Gym Trainers per Gym (14 unique trainers total!) with [!] line-of-sight battles,
##    non-starter species scaled to each Gym's exact level tier, and post-defeat puzzle clues!

signal elemental_switch_toggled(switch_id: String, solved_count: int, total_count: int, ordered_reset: bool)
signal elemental_puzzle_solved(trial_id: String)

const SWITCH_POSITIONS: Array[Vector2] = [
	Vector2(-96.0, -4.0),  # Zone 2 West Puzzle Bay
	Vector2(0.0, 56.0),    # Zone 2 Center Showcase Pedestal
	Vector2(96.0, -4.0),   # Zone 2 East Puzzle Bay
]

const GYM_GAMEPLAY_SPECS: Dictionary = {
	"trial_02_mirei": {
		"badge": "Volt Emblem",
		"verb_locked": "CIRCUITS",
		"verb_open": "CIRCUIT OPEN",
		"ordered": true,
		"order": ["sw_west", "sw_east", "sw_center"],
		"switch_labels": {
			"sw_west": "WEST RELAY BREAKER (#1)",
			"sw_center": "CENTER OVERLOAD FUSE (#3)",
			"sw_east": "EAST RELAY BREAKER (#2)",
		},
		"guide_hint": "Ground moves short-circuit Warden Mirei's Electric & Steel squad! Flip the 3 Volt Breakers in exact surge order: WEST -> EAST -> CENTER to drop the high-voltage barrier!",
		"wrong_order_msg": "BZZZT! Surge overload! Flip the Volt Breakers in exact order: WEST -> EAST -> CENTER!",
		"solved_msg": "KA-CHUNK! All three Volt Breakers locked in harmony — the high-voltage barrier before Warden Mirei powered down!",
		"trainers": [
			{
				"id": "gym2_volt_tech_dax", "name": "Circuit Tech Dax", "role": "paleo_tech_guy",
				"pos": Vector2(-118.0, 44.0), "facing": Vector2.RIGHT, "sight": 64.0, "prize": 680,
				"roster": [{ "species_id": "magnemite", "level": 17 }, { "species_id": "pteravolt", "level": 18 }],
				"intro": ["Welcome to Fernhollow's Hydro-Volt Circuit! Let's measure your squad's voltage resistance!"],
				"defeat": ["Blown fuse! Tip from maintenance: flip WEST first, then EAST, then the CENTER fuse last!"],
			},
			{
				"id": "gym2_volt_ace_kira", "name": "Coil Ace Kira", "role": "scout_female",
				"pos": Vector2(118.0, -24.0), "facing": Vector2.LEFT, "sight": 64.0, "prize": 720,
				"roster": [{ "species_id": "luxio", "level": 18 }, { "species_id": "voltorb", "level": 19 }],
				"intro": ["Warden Mirei calibrated every Tesla coil in here — think you can handle our charge?"],
				"defeat": ["Clean ground-out! Once West and East relays hum, hit the Center fuse to clear the dais!"],
			},
		],
	},
	"trial_03_garrick": {
		"badge": "Caldera Emblem",
		"verb_locked": "VALVES",
		"verb_open": "FORGE OPEN",
		"ordered": false,
		"order": ["sw_west", "sw_center", "sw_east"],
		"switch_labels": {
			"sw_west": "WEST CRUCIBLE VALVE",
			"sw_center": "CENTER MAGMA VALVE",
			"sw_east": "EAST CRUCIBLE VALVE",
		},
		"guide_hint": "Water and Ground moves quench Warden Garrick's Caldera Fire & Ground team! Turn all 3 Thermal Pressure Valves around the magma moat to vent the forge barrier!",
		"wrong_order_msg": "Turn all 3 Thermal Pressure Valves to vent the molten gate!",
		"solved_msg": "HSSSS-CLANG! All three Caldera Valves vented — the molten forge gate receded before Warden Garrick!",
		"trainers": [
			{
				"id": "gym3_forge_smith_tor", "name": "Forge Smith Tor", "role": "ruin_maniac",
				"pos": Vector2(-118.0, 44.0), "facing": Vector2.RIGHT, "sight": 64.0, "prize": 980,
				"roster": [{ "species_id": "torkoal", "level": 25 }, { "species_id": "velorix", "level": 26 }],
				"intro": ["Feel the caldera roar! Only trainers tempered in magma heat reach Warden Garrick!"],
				"defeat": ["Whew, you cooled my steel! Twist every bronze valve around the moat to drop the fire gate."],
			},
			{
				"id": "gym3_forge_pyro_nia", "name": "Cinder Scout Nia", "role": "campfire_lorekeeper",
				"pos": Vector2(118.0, -24.0), "facing": Vector2.LEFT, "sight": 64.0, "prize": 1040,
				"roster": [{ "species_id": "growlithe", "level": 26 }, { "species_id": "camerupt", "level": 27 }],
				"intro": ["These crucibles run red-hot all day! Let's see if your partners can take the heat!"],
				"defeat": ["Snuffed out clean! Garrick's waiting on the anvil dais as soon as the 3rd valve vents."],
			},
		],
	},
	"trial_04_soren": {
		"badge": "Mire Emblem",
		"verb_locked": "ALEMBIC",
		"verb_open": "MIRE CLEAR",
		"ordered": true,
		"order": ["sw_west", "sw_east", "sw_center"],
		"switch_labels": {
			"sw_west": "AMETHYST CAULDRON (#1)",
			"sw_center": "AMBER NEUTRALIZER (#3)",
			"sw_east": "EMERALD CAULDRON (#2)",
		},
		"guide_hint": "Electric, Ground, and Psychic moves cut through Warden Soren's Water & Poison lineup! Stir the Bayou Alchemy Cauldrons in order: WEST (Amethyst) -> EAST (Emerald) -> CENTER (Neutralizer)!",
		"wrong_order_msg": "POOF! The marsh brew curdled! Stir in exact alchemy order: WEST -> EAST -> CENTER!",
		"solved_msg": "The bioluminescent mist cleared! All three Bayou Cauldrons harmonized and opened the boardwalk to Warden Soren!",
		"trainers": [
			{
				"id": "gym4_mire_alch_bren", "name": "Bayou Brewer Bren", "role": "splicer_geek",
				"pos": Vector2(-118.0, 44.0), "facing": Vector2.RIGHT, "sight": 64.0, "prize": 1280,
				"roster": [{ "species_id": "koffing", "level": 33 }, { "species_id": "tentacruel", "level": 34 }],
				"intro": ["Watch your step on the cypress planks — one whiff of my toxic brew ends most challenges!"],
				"defeat": ["You neutralized my toxins! Remember Soren's recipe: WEST Amethyst, then EAST Emerald, then CENTER!"],
			},
			{
				"id": "gym4_mire_herb_lyssa", "name": "Marsh Mystic Lyssa", "role": "villager_botanist",
				"pos": Vector2(118.0, -24.0), "facing": Vector2.LEFT, "sight": 64.0, "prize": 1340,
				"roster": [{ "species_id": "muk", "level": 34 }, { "species_id": "crobat", "level": 35 }],
				"intro": ["The bayou spores sing for Warden Soren. Show me you can see through the haze!"],
				"defeat": ["Sharp instincts! Stir the Center Neutralizer last and the spore barrier will dissolve."],
			},
		],
	},
	"trial_05_yara": {
		"badge": "Reef Emblem",
		"verb_locked": "SLUICES",
		"verb_open": "LAGOON OPEN",
		"ordered": false,
		"order": ["sw_west", "sw_center", "sw_east"],
		"switch_labels": {
			"sw_west": "WEST FOUNTAIN SLUICE",
			"sw_center": "CENTER TIDE LOCK",
			"sw_east": "EAST FOUNTAIN SLUICE",
		},
		"guide_hint": "Grass and Electric moves make waves against Warden Yara's Marine Water team! Open all 3 Coral Sluice Valves to calm the lagoon barrier before her diving dais!",
		"wrong_order_msg": "Open all 3 Coral Sluice Valves around the crystal lagoon!",
		"solved_msg": "WHOOSH! All three Coral Sluices aligned — the crystal tide calmed and opened the way to Warden Yara!",
		"trainers": [
			{
				"id": "gym5_reef_diver_kai", "name": "Reef Diver Kai", "role": "scout_male",
				"pos": Vector2(-118.0, 44.0), "facing": Vector2.RIGHT, "sight": 64.0, "prize": 1620,
				"roster": [{ "species_id": "lanturn", "level": 41 }, { "species_id": "nautilore", "level": 42 }],
				"intro": ["Dive right in! Tideglass Lagoon's currents sweep away unprepared challengers!"],
				"defeat": ["You rode that wave like a pro! Flip all 3 coral sluices to calm the barrier ahead."],
			},
			{
				"id": "gym5_reef_swimmer_marina", "name": "Lagoon Ace Marina", "role": "ace_trainer",
				"pos": Vector2(118.0, -24.0), "facing": Vector2.LEFT, "sight": 64.0, "prize": 1680,
				"roster": [{ "species_id": "starmie", "level": 42 }, { "species_id": "vaporeon", "level": 43 }],
				"intro": ["Warden Yara trained us beneath the crystal arches — let's test your surf form!"],
				"defeat": ["Splendid splash! Yara's waiting atop the pearl dais once the final sluice turns."],
			},
		],
	},
	"trial_06_cael": {
		"badge": "Glacier Emblem",
		"verb_locked": "CRYSTALS",
		"verb_open": "GLACIER OPEN",
		"ordered": true,
		"order": ["sw_west", "sw_center", "sw_east"],
		"switch_labels": {
			"sw_west": "WEST AURORA CRYSTAL (#1)",
			"sw_center": "CENTER ICE PRISM (#2)",
			"sw_east": "EAST AURORA CRYSTAL (#3)",
		},
		"guide_hint": "Fire, Fighting, Rock, and Steel moves shatter Warden Cael's Ice & Frost team! Chime the 3 Aurora Crystals from left to right (WEST -> CENTER -> EAST) to reflect the beam across the ice rink!",
		"wrong_order_msg": "CRACK! The aurora beam refracted off-course! Strike the Crystals left-to-right: WEST -> CENTER -> EAST!",
		"solved_msg": "SHING! The polar aurora beam sang across all three glacier prisms — the frost barrier shattered before Warden Cael!",
		"trainers": [
			{
				"id": "gym6_ice_skater_freya", "name": "Glacier Skater Freya", "role": "scout_female",
				"pos": Vector2(-118.0, 44.0), "facing": Vector2.RIGHT, "sight": 64.0, "prize": 1940,
				"roster": [{ "species_id": "glalie", "level": 49 }, { "species_id": "cryodon", "level": 50 }],
				"intro": ["Careful on the mirror ice! One slip and our frost squad freezes you solid!"],
				"defeat": ["Impressive traction! Tap the Aurora Crystals left to right — WEST, CENTER, then EAST!"],
			},
			{
				"id": "gym6_ice_warden_bjorn", "name": "Frost Ranger Bjorn", "role": "dojo_master",
				"pos": Vector2(118.0, -24.0), "facing": Vector2.LEFT, "sight": 64.0, "prize": 2020,
				"roster": [{ "species_id": "walrein", "level": 50 }, { "species_id": "weavile", "level": 51 }],
				"intro": ["Only hearth-fire resolve melts Frosthearth's chill. Show me yours!"],
				"defeat": ["Warm heart, crisp tactics! Finish the beam at the East Crystal to face Warden Cael."],
			},
		],
	},
	"trial_07_orin": {
		"badge": "Canopy Emblem",
		"verb_locked": "PRISMS",
		"verb_open": "CANOPY OPEN",
		"ordered": false,
		"order": ["sw_west", "sw_center", "sw_east"],
		"switch_labels": {
			"sw_west": "WEST FERN SUN-MIRROR",
			"sw_center": "CENTER SAP PRISM",
			"sw_east": "EAST BLOOM SUN-MIRROR",
		},
		"guide_hint": "Fire, Ice, Flying, and Poison moves cut through Warden Orin's Grass & Verdant conservatory! Align all 3 Botanical Sun-Mirrors to focus sunlight and bloom open the canopy gate!",
		"wrong_order_msg": "Align all 3 Sun-Mirror Pedestals around the conservatory!",
		"solved_msg": "Golden sunlight converged across all three Botanical Prisms — the ancient vine gate bloomed open before Warden Orin!",
		"trainers": [
			{
				"id": "gym7_canopy_bot_sylva", "name": "Conservatory Botanist Sylva", "role": "villager_botanist",
				"pos": Vector2(-118.0, 44.0), "facing": Vector2.RIGHT, "sight": 64.0, "prize": 2280,
				"roster": [{ "species_id": "amberglow", "level": 57 }, { "species_id": "exeggutor", "level": 58 }],
				"intro": ["These prehistoric cycads have bloomed for centuries! Can your team weather living nature?"],
				"defeat": ["A radiant battle! Rotate all 3 sun-mirrors to pour golden light onto the canopy gate."],
			},
			{
				"id": "gym7_canopy_keeper_rowen", "name": "Canopy Keeper Rowen", "role": "lab_assistant_m",
				"pos": Vector2(118.0, -24.0), "facing": Vector2.LEFT, "sight": 64.0, "prize": 2360,
				"roster": [{ "species_id": "cycadwing", "level": 58 }, { "species_id": "leafeon", "level": 59 }],
				"intro": ["Warden Orin listens to every leaf in Cycad Spire — let's see what your squad speaks!"],
				"defeat": ["Harmony achieved! Warden Orin awaits atop the heartwood dais."],
			},
		],
	},
	"trial_08_draka": {
		"badge": "Apex Emblem",
		"verb_locked": "RUNES",
		"verb_open": "VAULT OPEN",
		"ordered": true,
		"order": ["sw_west", "sw_center", "sw_east"],
		"switch_labels": {
			"sw_west": "TRIASSIC FLAME RUNE (#1)",
			"sw_center": "JURASSIC FANG RUNE (#2)",
			"sw_east": "CRETACEOUS CROWN RUNE (#3)",
		},
		"guide_hint": "Ice, Fairy, Fighting, and Ground moves pierce Warden Draka's Dragon & Steel Apex squad! Ignite the 3 Epoch Dragon Runes in chronological era order: TRIASSIC (West) -> JURASSIC (Center) -> CRETACEOUS (East)!",
		"wrong_order_msg": "The ancient runes rejected that sequence! Ignite them in Mesozoic era order: TRIASSIC (West) -> JURASSIC (Center) -> CRETACEOUS (East)!",
		"solved_msg": "THOOM! Triassic, Jurassic, and Cretaceous roared as one — the golden Apex Seal shattered before Warden Draka!",
		"trainers": [
			{
				"id": "gym8_dragon_ace_valen", "name": "Dragon Knight Valen", "role": "dojo_master",
				"pos": Vector2(-118.0, 44.0), "facing": Vector2.RIGHT, "sight": 64.0, "prize": 2750,
				"roster": [{ "species_id": "flygon", "level": 65 }, { "species_id": "aggron", "level": 66 }],
				"intro": ["This is the final Trial before the Epoch Citadel! Prove your dragons fear no apex predator!"],
				"defeat": ["Worthy of the Citadel! Ignite the Dragon Runes chronologically: TRIASSIC -> JURASSIC -> CRETACEOUS."],
			},
			{
				"id": "gym8_dragon_lady_selene", "name": "Apex Duelist Selene", "role": "sparring_attendant",
				"pos": Vector2(118.0, -24.0), "facing": Vector2.LEFT, "sight": 64.0, "prize": 2880,
				"roster": [{ "species_id": "haxorus", "level": 66 }, { "species_id": "tyrantrum", "level": 67 }],
				"intro": ["Warden Draka only grants the Apex Emblem to legends in the making. Show me your power!"],
				"defeat": ["Breathtaking! Light the final Cretaceous Crown rune on the east plinth and claim your 8th Emblem!"],
			},
		],
	},
}

var _active_spec: Dictionary = {}
var _switch_nodes: Dictionary = {} # switch_id -> _ElementalPuzzleSwitch
var _puzzle_barrier_body: StaticBody2D = null
var _puzzle_barrier_col: CollisionShape2D = null
var _elemental_trainers: Array[OverworldTrainer] = []
var _lobby_visitor_npc: DynamicLoreNPC = null
var _lobby_mascot_critter: AmbientTownCreature = null
var is_puzzle_solved: bool = false

const GYM_LOBBY_LIFE: Dictionary = {
	"trial_02_mirei": {
		"npc_name": "Volt Fan Tim", "npc_role": "youngster",
		"npc_lines": ["Sparkcrag Gym's floor coils hum right through my sneakers! Warden Mirei's Pteravolt is lightning-fast — bring Ground coverage!"],
		"mascot": "pteravolt", "mascot_name": "Gym Pteravolt",
		"mascot_line": "The Sparkcrag Gym mascot Pteravolt ruffles its crackling crest feathers and cheers you on!",
	},
	"trial_03_garrick": {
		"npc_name": "Hiker Colm", "npc_role": "scout_male",
		"npc_lines": ["Whew, the magma canals in Ashcradle Forge could boil stew in ten seconds! Don't forget Water or Ground moves for Warden Garrick!"],
		"mascot": "torkoal", "mascot_name": "Forge Torkoal",
		"mascot_line": "Ashcradle's resident Torkoal puffs a warm ring of white steam from its shell beside the lobby hearth!",
	},
	"trial_04_soren": {
		"npc_name": "Herbalist Bea", "npc_role": "villager_lass",
		"npc_lines": ["Warden Soren brews antidotes right here in Bogstilt Mire! Stock a couple Pecha or Lum Berries before crossing the alchemy catwalks."],
		"mascot": "sapshell", "mascot_name": "Bayou Sapshell",
		"mascot_line": "A gentle Sapshell naps on the mossy cypress boards, its amber shell glowing softly in the marsh lantern light!",
	},
	"trial_05_yara": {
		"npc_name": "Tide Kid Leo", "npc_role": "youngster",
		"npc_lines": ["Tideglass Lagoon's glass floor lets you see coral fish swimming underneath! Warden Yara's reef squad hits hard in Rain — pack Grass or Electric!"],
		"mascot": "nautilore", "mascot_name": "Lagoon Nautilore",
		"mascot_line": "The Tideglass Gym's cheerful Nautilore bobs gently beside the lagoon pool and chirps!",
	},
	"trial_06_cael": {
		"npc_name": "Glacier Guide Tor", "npc_role": "relic_appraiser",
		"npc_lines": ["Mind the crystal acoustics in Frosthearth Glacier — tapping the Aurora Prisms in left-to-right order sings right across the ice!"],
		"mascot": "cryodon", "mascot_name": "Glacier Cryodon",
		"mascot_line": "A young Cryodon frosts tiny snowflakes over the glacier entrance stones and nods respectfully!",
	},
	"trial_07_orin": {
		"npc_name": "Botany Student Lin", "npc_role": "villager_lass",
		"npc_lines": ["Warden Orin's Cycad Conservatory grows Jurassic ferns you won't find anywhere else on the Isles! Fire and Flying moves breeze right through."],
		"mascot": "microrapt", "mascot_name": "Canopy Microrapt",
		"mascot_line": "A feathered Microrapt hops playfully near the conservatory sunbeams and chirps hello!",
	},
	"trial_08_draka": {
		"npc_name": "Dragon Ace Vesper", "npc_role": "odessa",
		"npc_lines": ["This is the eighth and final Apex Trial! Once you earn Warden Draka's Apex Emblem, Inspector Hal at Rimwatch Camp will open the Accord Gate to Geyserwind Hall!"],
		"mascot": "velorix", "mascot_name": "Vault Velorix",
		"mascot_line": "A battle-scarred Velorix watches challengers enter Drakeperch Apex Vault with fierce golden eyes!",
	},
}


func _ready() -> void:
	var resolved_tid := _resolve_active_trial_id()
	var tprof := GymArenas.get_trial_profile(resolved_tid)
	trial_id = str(tprof.get("trial_id", "trial_02_mirei"))
	_active_spec = GYM_GAMEPLAY_SPECS.get(trial_id, GYM_GAMEPLAY_SPECS["trial_02_mirei"]) as Dictionary
	gym_title = str(tprof.get("title", "APEX TRIAL ARENA"))
	gym_subtitle = str(tprof.get("subtitle", "WARDEN TRIAL"))
	gym_element = str(tprof.get("element", "electric"))
	warden_display_name = str(GameState.get_trial_data(trial_id).get("warden_name", "Warden")) if GameState != null else "Warden"
	trial_badge_name = str(_active_spec.get("badge", "Apex Emblem"))
	guide_gift_item_id = "amber_tonic"
	guide_gift_display_name = "Amber Tonic"
	guide_type_hint = str(_active_spec.get("guide_hint", "Activate all 3 Gym switches to unlock the Warden Dais!"))
	puzzle_progress_verb = str(_active_spec.get("verb_locked", "SWITCHES"))
	puzzle_cleared_verb = str(_active_spec.get("verb_open", "GATE OPEN"))
	puzzle_total_switches = 3
	room_size = Vector2(384.0, 448.0)
	_title_text = gym_title

	super._ready()
	if is_instance_valid(player):
		player.global_position = Vector2(0.0, 184.0)
		player.set_facing(Vector2.UP)
		if is_instance_valid(follower):
			follower.global_position = Vector2(0.0, 200.0)
	_sync_all_puzzle_visuals()


func _populate_preset_contents() -> void:
	var props := Node2D.new()
	props.name = "PresetProps"
	props.y_sort_enabled = true
	props.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	entities_layer.add_child(props)

	trial_statues.clear()
	_switch_nodes.clear()
	_elemental_trainers.clear()

	# Keep TrialEnergyBarrier + ApexTrialWarden inside PresetProps for 100% compatibility!
	_build_trial_arena_preset(props)
	# Position badge barrier cleanly between Zone 1 Lobby & Zone 2 Puzzle Hall, and Warden atop Zone 3 Sanctum!
	var badge_barrier := props.get_node_or_null("TrialEnergyBarrier") as Node2D
	if is_instance_valid(badge_barrier):
		badge_barrier.position = Vector2(0.0, 118.0)
	var warden_nd := props.get_node_or_null("ApexTrialWarden") as Node2D
	if is_instance_valid(warden_nd):
		warden_nd.position = Vector2(0.0, -168.0)

	# 1. Zone 1 — Classic Spacious Pokémon Gym Entrance Lobby (Y = +160..+168px)
	build_trial_guide_npc(Vector2(-128.0, 160.0), props)
	build_trial_statue("TrialStatueWest", Vector2(-74.0, 168.0), props)
	build_trial_statue("TrialStatueEast", Vector2(74.0, 168.0), props)
	build_reset_puzzle_pedestal(Vector2(128.0, 160.0), props)

	# 2. Check if Gym puzzle / trial is already solved in persisted StoryFlags!
	var already_cleared := _is_this_gym_cleared()
	var sw_ids: Array[String] = ["sw_west", "sw_center", "sw_east"]
	if already_cleared:
		for sid in sw_ids:
			puzzle_switches_solved[sid] = true
	is_puzzle_solved = _are_all_switches_lit()

	# 3. Zone 2 — Three Spaciously Placed Playable Elemental Puzzle Switches (West, Center, East)
	var labels: Dictionary = _active_spec.get("switch_labels", {}) as Dictionary
	for i in range(sw_ids.size()):
		var sid := sw_ids[i]
		var sw := _ElementalPuzzleSwitch.new()
		sw.name = "GymPuzzleSwitch_%s" % sid
		sw.switch_id = sid
		sw.display_label = str(labels.get(sid, "GYM SWITCH"))
		sw.owner_gym = self
		sw.is_active = is_puzzle_switch_solved(sid)
		sw.position = SWITCH_POSITIONS[i]
		props.add_child(sw)
		_switch_nodes[sid] = sw

	# 4. Elemental Puzzle Gate separating Zone 2 Puzzle Hall from Zone 3 Warden Sanctum (Y = -92px -> Z = -2.875m)
	_puzzle_barrier_body = StaticBody2D.new()
	_puzzle_barrier_body.name = "GymPuzzleBarrier"
	_puzzle_barrier_body.position = Vector2(0.0, -92.0)
	_puzzle_barrier_body.collision_layer = 2
	_puzzle_barrier_body.collision_mask = 0
	_puzzle_barrier_col = CollisionShape2D.new()
	var bsh := RectangleShape2D.new()
	bsh.size = Vector2(132.0, 16.0)
	_puzzle_barrier_col.shape = bsh
	_puzzle_barrier_col.disabled = is_puzzle_solved
	_puzzle_barrier_body.add_child(_puzzle_barrier_col)
	props.add_child(_puzzle_barrier_body)

	# 5. Two Elemental Gym Trainers with [!] Line-of-Sight Battles & Puzzle Clues!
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
		tr.set_meta("character_role", str(ts.get("role", "ace_trainer")))
		tr.set_meta("base_facing", ts["facing"] as Vector2)
		var r_arr: Array[Dictionary] = []
		for rm in (ts.get("roster", []) as Array):
			r_arr.append((rm as Dictionary).duplicate(true))
		tr.party_roster = r_arr
		var i_lines: Array[String] = []
		for il in (ts.get("intro", []) as Array):
			i_lines.append(str(il))
		tr.intro_lines = i_lines
		var d_lines: Array[String] = []
		for dl in (ts.get("defeat", []) as Array):
			d_lines.append(str(dl))
		tr.defeated_lines = d_lines
		props.add_child(tr)
		_elemental_trainers.append(tr)

	# 6. Entrance Lobby Life: Visiting Gym Challenger / Fan + Elemental Gym Mascot Creature!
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
	_lobby_visitor_npc.position = Vector2(106.0, 126.0)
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
	_lobby_mascot_critter.position = Vector2(-132.0, 118.0)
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
	}


func _are_all_switches_lit() -> bool:
	for sid in ["sw_west", "sw_center", "sw_east"]:
		if not is_puzzle_switch_solved(sid):
			return false
	return true


func activate_elemental_switch(switch_id: String, display_label: String = "") -> bool:
	var key := switch_id.strip_edges().to_lower()
	if is_puzzle_solved:
		open_gym_dialogue(display_label if not display_label.is_empty() else "GYM MECHANISM", PackedStringArray(["The Gym barrier is already open — step up to the dais to challenge %s!" % warden_display_name]), "")
		return false
	if is_puzzle_switch_solved(key):
		open_gym_dialogue(display_label if not display_label.is_empty() else "GYM MECHANISM", PackedStringArray(["This mechanism is already locked in place!"]), "")
		return false

	var is_ordered := bool(_active_spec.get("ordered", false))
	if is_ordered:
		var order_arr: Array = _active_spec.get("order", ["sw_west", "sw_center", "sw_east"]) as Array
		var next_expected := str(order_arr[clampi(puzzle_switches_solved.size(), 0, order_arr.size() - 1)])
		if key != next_expected:
			# Wrong sequence! Reset active switches with feedback & exact clue!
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
		open_gym_dialogue(display_label if not display_label.is_empty() else "GYM MECHANISM", PackedStringArray(["Locked %s! (%d / %d active)" % [display_label, solved_now, puzzle_total_switches]]), "")
	return true


func reset_unsolved_boulders(show_notice: bool = true) -> void:
	## Overrides WardenGymBase [R] Reset Pedestal for Elemental Switch Puzzles!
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
		var msg := "All Gym puzzle switches reset to their starting state!" if had_any else "All Gym puzzle switches are already at their starting state!"
		open_gym_dialogue("PUZZLE RESET PEDESTAL", PackedStringArray([msg]), "")


func _sync_all_puzzle_visuals() -> void:
	for sid in _switch_nodes.keys():
		var sw := _switch_nodes[sid] as _ElementalPuzzleSwitch
		if is_instance_valid(sw):
			sw.is_active = is_puzzle_switch_solved(str(sid))
		if is_instance_valid(_trial_hd2d_stage) and _trial_hd2d_stage.has_method("set_elemental_switch_lit"):
			_trial_hd2d_stage.call("set_elemental_switch_lit", str(sid), is_puzzle_switch_solved(str(sid)))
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
		sh.size = Vector2(22.0, 20.0)
		col.shape = sh
		add_child(col)

	func interact(_player: OverworldPlayer = null) -> void:
		if is_instance_valid(owner_gym):
			owner_gym.activate_elemental_switch(switch_id, display_label)
