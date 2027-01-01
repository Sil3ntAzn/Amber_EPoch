class_name WorldMapUI
extends CanvasLayer

## 5-Region Kindle Isles Archipelago World Map UI (Gen 5 BW2-Style Interactive Map)
## (res://ui/WorldMapUI.tscn & res://ui/world_map_ui.gd)
##
## Features:
##  - Expanded 452x344 16-bit Pixel-Art Archipelago Canvas (Central Main Isle +
##    4 Outer Shrine Isles: storm_crest_atoll, cinder_crag_chain, fernhollow_cay, obsidian_reach)
##  - Static Original Legendary markers loaded data-driven from res://data/original_legendaries.json:
##      * Active/Uncaught: Golden-amber fossil crown (#FFBE3B / #FFF6C4) with 2-frame 1px vertical bob (0.45s)
##      * Caught: Dimmed to 0.45 alpha + 5x5 emerald check pip (#2EC4B6), filterable via [F] Toggle Captured
##      * Locked/Pre-Story: Hidden until Act / Story Flag / Accord Seal gate unlocks
##  - Live Roaming Fulguiraptor Storm-Pin Tracker synced to GameState.roaming_fulguiraptor_zone & roamer_moved:
##      * Pulsing electric-gold & cyan lightning-pin (#FFD166 / #63E2FF)
##      * Expanding 1px concentric radar ring every 1.2s (tints #E63946 + "SIGNAL DETECTED — SAME ZONE!" when same zone)
##  - Active Chrono-Rift Portal Markers from GameState.get_active_chrono_rifts():
##      * Swirling violet-and-cyan pixel vortex (#9D4EDD / #63E2FF / #FFFFFF) with stepped 90° rotation every 0.25s
##      * "+SHINY ODDS" micro-badge in carved-bronze tooltip card
##  - Interactive mouse hover + keyboard/gamepad stepping + carved-bronze corner tooltip card + bottom legend bar
##  - Strictly enforces TEXTURE_FILTER_NEAREST on pixel artwork, Vector2.round() pixel snapping, and 0 StyleBoxFlat.

signal node_selected(node_id: String)
signal region_jumped(region_id: String)
signal roamer_filter_changed(mode: String)
signal caught_filter_changed(show_caught: bool)
signal fast_travel_requested(node_id: String, result: Dictionary)
signal ferry_requested(target_dock_id: String, result: Dictionary)
signal closed

const ORIGINAL_LEGENDARIES_JSON := "res://data/original_legendaries.json"
const ROUTE_ENCOUNTERS_PATH := "res://data/route_encounters.json"
const MAP_BASE_TEXTURE_PATH := "res://assets/ui/kindle_isles_map_base.png"
const MAP_CANVAS_SIZE: Vector2 = Vector2(1280.0, 960.0)
const ZOOM_STEPS: Array[float] = [1.0, 1.5, 2.0, 2.5]

## Integer-snapped pixel coordinates on the 452x344 Kindle Isles Archipelago canvas
## covering all Routes 1-11, Major Hubs & Landmarks, and route_encounters.json keys.
const ZONE_COORDS: Dictionary = {
	# Routes 1-11 (spread out cleanly across 1280x960 canvas, >= 20w / >= 56px@1280 separation)
	"route_1_triassic_basin":      Vector2(198, 212),
	"route_2_triassic_basin":      Vector2(148, 196),
	"route_3_amber_canopy":        Vector2(292, 186),
	"route_4_amber_canopy":        Vector2(304, 148),
	"route_5_coastal_lagoon":      Vector2(290, 118),
	"route_6_volcanic_caldera":    Vector2(204, 156),
	"route_7_storm_glass_caverns": Vector2(160, 150),
	"route_8_obsidian_badlands":   Vector2(150, 174),
	"route_9_glacial_ridge":       Vector2(190, 114),
	"route_10_rimwatch_trail":     Vector2(248, 190),
	"route_11_high_badlands":      Vector2(288, 224),
	# Major Hubs & Landmarks
	"fernhollow":                  Vector2(212, 232),
	"bogstilt":                    Vector2(162, 120),
	"ochrebasin":                  Vector2(174, 192),
	"sparkcrag_guildhall":         Vector2(122, 142),
	"apex_battle_colosseum":       Vector2(334, 198),
	"hearthstone_mess_hall":       Vector2(240, 218),
	"team_talon_outpost":          Vector2(142, 118),
	"worldhearth_observatory":     Vector2(278, 152),
	"drakeperch_spire":            Vector2(330, 236),
	"obsidian_syndicate_hq":       Vector2(114, 166),
	"basalt_haven_outpost":        Vector2(124, 224),
	"gilded_anomaly_outskirts":    Vector2(164, 236),
	"epoch_citadel_hub":           Vector2(244, 132),
	"worldhearth_caldera":         Vector2(260, 172),
	"amber_preserve_sanctuary":    Vector2(220, 210),
	"cynthia_villa":               Vector2(332, 140),
	"basalt_chasm_chrono_rift":    Vector2(76, 198),
	# New Iconic Hubs & Canonical Superboss Overlooks (verified >= 21.5w separation)
	"amberlink_hub":               Vector2(194, 136),
	"drakeperch_summit":           Vector2(354, 218),
	"superboss_red":               Vector2(252, 152),
	"superboss_ash":               Vector2(192, 174),
	"superboss_steven":            Vector2(184, 246),
	"superboss_n":                 Vector2(342, 166),
	"superboss_blue":              Vector2(356, 192),
	"superboss_lance":             Vector2(356, 244),
	# Additional Archipelago Towns, Facilities & Encounter Pools
	"basalt_haven":                Vector2(146, 218),
	"bellwick":                    Vector2(142, 138),
	"whaleback_viaduct":          Vector2(171, 171),
	"sparkcrag":                   Vector2(134, 158),
	"ashcradle":                   Vector2(182, 154),
	"frosthearth":                 Vector2(216, 108),
	"kindle_museum":               Vector2(266, 108),
	"tideglass_cove":              Vector2(314, 126),
	"cycad_spire":                 Vector2(318, 170),
	"drakeperch":                  Vector2(312, 224),
	"rimwatch_camp":               Vector2(266, 206),
	"proving_pit":                 Vector2(254, 238),
	"geyserwind_hall":             Vector2(236, 170),
	"obsidian_ossuary":            Vector2(44, 192),
	"amber_hollows":               Vector2(226, 196),
	"chrono_rift_portals":         Vector2(72, 168),
}

## Metadata for Routes 1-11 & Major POI Landmarks synced onto the Archipelago Canvas
const EXTRA_ZONE_NODES: Dictionary = {
	"route_1_triassic_basin": {
		"display_name": "Route 1 — Triassic Basin", "short_label": "ROUTE 1",
		"region_id": "central_main_isle", "pin_category": "route_trail", "era": "Triassic",
		"fast_travel_host": "basalt_haven",
		"description": "Sunlit cycad trails north of Basalt Haven. Locals whisper a giant sleeper blocks the eastern stone bridge...",
	},
	"route_2_triassic_basin": {
		"display_name": "Route 2 — Triassic Basin", "short_label": "ROUTE 2",
		"region_id": "central_main_isle", "pin_category": "route_trail", "era": "Triassic",
		"fast_travel_host": "ochrebasin",
		"description": "Breezy ridge trail linking Basalt Haven to Ochre Town. Daily Amber Hollow nearby.",
	},
	"route_3_amber_canopy": {
		"display_name": "Route 3 — Amber Canopy", "short_label": "ROUTE 3",
		"region_id": "central_main_isle", "pin_category": "route_trail", "era": "Jurassic",
		"fast_travel_host": "cycad_spire",
		"description": "Resin-scented insect canopy winding beneath giant Jurassic cycads.",
	},
	"route_4_amber_canopy": {
		"display_name": "Route 4 — Amber Canopy", "short_label": "ROUTE 4",
		"region_id": "central_main_isle", "pin_category": "route_trail", "era": "Jurassic",
		"fast_travel_host": "cycad_spire",
		"description": "Verdant prehistoric jungle teeming with Grass-type grazers & Amber Hollows.",
	},
	"route_5_coastal_lagoon": {
		"display_name": "Route 5 — Coastal Lagoon", "short_label": "ROUTE 5",
		"region_id": "central_main_isle", "pin_category": "route_trail", "era": "Jurassic",
		"fast_travel_host": "tideglass_cove",
		"description": "Turquoise tidepools & warm coral channels bordering Port Nautilus.",
	},
	"route_6_volcanic_caldera": {
		"display_name": "Route 6 — Volcanic Caldera", "short_label": "ROUTE 6",
		"region_id": "central_main_isle", "pin_category": "route_trail", "era": "Triassic",
		"fast_travel_host": "ashcradle",
		"description": "Glowing magma-vein flats east of Kilnwick. Watch for the Lava Angler!",
	},
	"route_7_storm_glass_caverns": {
		"display_name": "Route 7 — Storm-Glass Caverns", "short_label": "ROUTE 7",
		"region_id": "central_main_isle", "pin_category": "route_trail", "era": "Jurassic",
		"fast_travel_host": "sparkcrag",
		"description": "Fulgerite crystal tunnels crackling with Electric & Steel species.",
	},
	"route_8_obsidian_badlands": {
		"display_name": "Route 8 — Obsidian Badlands", "short_label": "ROUTE 8",
		"region_id": "central_main_isle", "pin_category": "route_trail", "era": "Cretaceous",
		"fast_travel_host": "ochrebasin",
		"description": "Basalt spires rich in Rock & Ground species—beware suspiciously round boulders.",
	},
	"route_9_glacial_ridge": {
		"display_name": "Route 9 — Glacial Ridge", "short_label": "ROUTE 9",
		"region_id": "central_main_isle", "pin_category": "route_trail", "era": "Cretaceous",
		"fast_travel_host": "frosthearth",
		"description": "Frost-rimed pass linking Bogstilt Mire to Whitecap Village Cryo-Vault.",
	},
	"route_10_rimwatch_trail": {
		"display_name": "Route 10 — Rimwatch Trail", "short_label": "ROUTE 10",
		"region_id": "central_main_isle", "pin_category": "route_trail", "era": "Cretaceous",
		"fast_travel_host": "rimwatch_camp",
		"description": "Rugged highland ascent favored by Fighting & Poison apex challengers.",
	},
	"route_11_high_badlands": {
		"display_name": "Route 11 — High Badlands", "short_label": "ROUTE 11",
		"region_id": "central_main_isle", "pin_category": "route_trail", "era": "Cretaceous",
		"fast_travel_host": "drakeperch",
		"description": "Dusk-swept obsidian ridge leading toward Pteros Peak & High Badlands predators.",
	},
	"sparkcrag_guildhall": {
		"display_name": "Galvona Guildhall", "short_label": "GUILDHALL",
		"region_id": "central_main_isle", "pin_category": "poi_landmark", "era": "Jurassic",
		"fast_travel_host": "sparkcrag",
		"description": "Move Relearner, Relic & Plate Appraiser, Name Rater & Rotom Appliance Catalog.",
	},
	"apex_battle_colosseum": {
		"display_name": "Apex Battle Colosseum", "short_label": "COLOSSEUM",
		"region_id": "central_main_isle", "pin_category": "poi_landmark", "era": "Cretaceous",
		"fast_travel_host": "drakeperch",
		"description": "Grand arena hosting Battle Tower streaks, Catch & Evolve Tournaments, and Battle Dojo.",
	},
	"hearthstone_mess_hall": {
		"display_name": "The Hearthstone Mess Hall", "short_label": "MESS HALL",
		"region_id": "central_main_isle", "pin_category": "poi_landmark", "era": "Cretaceous",
		"fast_travel_host": "rimwatch_camp",
		"description": "Daily rotating 3-course Warden & Rival feast gauntlet—and one notorious 1-star review.",
	},
	"team_talon_outpost": {
		"display_name": "Society Relay Outpost", "short_label": "RELAY OUTPOST",
		"region_id": "central_main_isle", "pin_category": "poi_landmark", "era": "Jurassic",
		"fast_travel_host": "sparkcrag",
		"description": "Abandoned Society field station outside Galvona Tower with a flickering CRT housing Rotom.",
	},
	"obsidian_syndicate_hq": {
		"display_name": "Preservation Society HQ", "short_label": "SOCIETY HQ",
		"region_id": "central_main_isle", "pin_category": "poi_landmark", "era": "Triassic",
		"fast_travel_host": "sparkcrag",
		"direct_scene_path": "res://scenes/interiors/ObsidianSyndicateHQ.tscn",
		"description": "Galvona's tallest obsidian skyscraper — Reception, Tactical Holo-Map War Room, R&D Med-Pod & Executive Command Dais.",
	},
	"basalt_haven_outpost": {
		"display_name": "Basalt Haven Outpost", "short_label": "MY OUTPOST",
		"region_id": "central_main_isle", "pin_category": "poi_landmark", "era": "Triassic",
		"fast_travel_host": "basalt_haven",
		"direct_scene_path": "res://scenes/pois/BasaltHavenOutpost.tscn",
		"description": "Your cozy hearthside cabin overlooking Basalt Haven — display milestone fossil mounts, crests & welcome visiting guests.",
	},
	"gilded_anomaly_outskirts": {
		"display_name": "Gilded Anomaly Outskirts", "short_label": "GILDED TRAIL",
		"region_id": "central_main_isle", "pin_category": "poi_landmark", "era": "Triassic",
		"fast_travel_host": "basalt_haven",
		"direct_scene_path": "res://scenes/pois/GildedAnomalyOutskirts.tscn",
		"description": "Volcanic outskirts south of Basalt Haven where strange golden tracks shimmer through the cinder ash...",
	},
	"epoch_citadel_hub": {
		"display_name": "Epoch Citadel Plaza", "short_label": "EPOCH CITADEL",
		"region_id": "central_main_isle", "pin_category": "poi_landmark", "era": "Cretaceous",
		"fast_travel_host": "geyserwind_hall",
		"direct_scene_path": "res://overworld/epoch_citadel_hub.tscn",
		"description": "Grand marble Council Sanctum with 4 Era Crystal Lanterns, Archways & the Storm-Glass Lift to Champion Rory.",
	},
	"worldhearth_caldera": {
		"display_name": "Great Caldera Core", "short_label": "CALDERA CORE",
		"region_id": "central_main_isle", "pin_category": "poi_landmark", "era": "Cretaceous",
		"fast_travel_host": "geyserwind_hall",
		"direct_scene_path": "res://scenes/landmarks/WorldhearthCaldera.tscn",
		"description": "Molten inner caldera chamber where Chief Engineer Briggs's Grand Synchronizer shattered the sky into post-game breaches.",
	},
	"amber_preserve_sanctuary": {
		"display_name": "Amber Preserve Sanctuary", "short_label": "AMBER PRESERVE",
		"region_id": "central_main_isle", "pin_category": "poi_landmark", "era": "Jurassic",
		"fast_travel_host": "fernhollow",
		"direct_scene_path": "res://scenes/pois/AmberPreserveSanctuary.tscn",
		"description": "Protected Mesozoic nature reserve whose innermost clearing is whispered to shelter a dark-armored guardian.",
	},
	"cynthia_villa": {
		"display_name": "Cynthia's Coastal Villa", "short_label": "CYNTHIA VILLA",
		"region_id": "central_main_isle", "pin_category": "superboss_champion", "era": "Post-Game",
		"superboss_key": "cynthia",
		"fast_travel_host": "tideglass_cove",
		"direct_scene_path": "res://scenes/pois/CynthiaVilla.tscn",
		"description": "Sunlit Undella-style seaside villa in Port Nautilus where Champion Cynthia awaits with her Grand Piano ambush (Lv. 75-78).",
	},
	"amberlink_hub": {
		"display_name": "Central Station", "short_label": "CENTRAL STATION",
		"region_id": "central_main_isle", "pin_category": "town_hub", "era": "Jurassic",
		"fast_travel_host": "ashcradle",
		"direct_scene_path": "res://scenes/overworld/amberlink_hub.tscn",
		"spawn_id": "AmberlinkHubSpawn",
		"description": "Twin-canal futuristic skyrail metropolis featuring The Amber Arcade, Amber-Wave Radio Tower, Commerce Plaza & Kindle Museum / Volo Sanctum portal.",
	},
	"drakeperch_summit": {
		"display_name": "Pteros Peak Pinnacle", "short_label": "PINNACLE",
		"region_id": "central_main_isle", "pin_category": "poi_landmark", "era": "Cretaceous",
		"fast_travel_host": "drakeperch",
		"direct_scene_path": "res://scenes/overworld/drakeperch_summit.tscn",
		"spawn_id": "CentralSpireSpawn",
		"description": "High-altitude dragon spire housing the Paleo Battle Tower, Paleo Battle Dojo, Trial VIII Arena & Dragon Master Lance.",
	},
	"superboss_red": {
		"display_name": "PKMN Trainer Red — Caldera Summit", "short_label": "RED (LV.88)",
		"region_id": "central_main_isle", "pin_category": "superboss_champion", "era": "Post-Game",
		"superboss_key": "red",
		"fast_travel_host": "geyserwind_hall",
		"direct_scene_path": "res://scenes/overworld/geyserwind_hall.tscn",
		"spawn_id": "GeyserwindHallSpawn",
		"description": "Living Legend PKMN Trainer Red stands silently atop Steamworks's imperial colonnade (Lv. 80-88, Pikachu ace).",
	},
	"superboss_ash": {
		"display_name": "World Monarch Ash — Amber Caldera", "short_label": "ASH (LV.84)",
		"region_id": "central_main_isle", "pin_category": "superboss_champion", "era": "Post-Game",
		"superboss_key": "ash",
		"fast_travel_host": "ashcradle",
		"direct_scene_path": "res://scenes/overworld/ashcradle.tscn",
		"spawn_id": "AshcradleSpawn",
		"description": "World Monarch Ash awaits challengers on Kilnwick's central volcanic forge island (Lv. 80-84, Greninja & Pikachu).",
	},
	"superboss_steven": {
		"display_name": "Champion Steven — Ochre Fossil Vault", "short_label": "STEVEN (LV.79)",
		"region_id": "central_main_isle", "pin_category": "superboss_champion", "era": "Post-Game",
		"superboss_key": "steven",
		"fast_travel_host": "ochrebasin",
		"direct_scene_path": "res://scenes/overworld/ochrebasin.tscn",
		"spawn_id": "OchrebasinSpawn",
		"description": "Hoenn Champion Steven Stone studies amber-meteorite strata beside Ochre Town's Excavation Guildhouse (Lv. 76-79, Metagross ace).",
	},
	"superboss_n": {
		"display_name": "Natural Harmonia N — Cycad Overlook", "short_label": "N (LV.80)",
		"region_id": "central_main_isle", "pin_category": "superboss_champion", "era": "Post-Game",
		"superboss_key": "n",
		"fast_travel_host": "cycad_spire",
		"direct_scene_path": "res://scenes/overworld/cycad_spire.tscn",
		"spawn_id": "CycadSpireSpawn",
		"description": "Hero of Ideals N listens to ancient Pokémon voices atop Cycadia's upper canopy overlook (Lv. 77-80, Reshiram & Zekrom).",
	},
	"superboss_blue": {
		"display_name": "Champion Blue — Basalt Colosseum", "short_label": "BLUE (LV.79)",
		"region_id": "central_main_isle", "pin_category": "superboss_champion", "era": "Post-Game",
		"superboss_key": "blue",
		"fast_travel_host": "drakeperch",
		"direct_scene_path": "res://scenes/overworld/drakeperch.tscn",
		"spawn_id": "DrakeperchSpawn",
		"description": "Kanto Legend Champion Blue holds court outside Pteros Peak's Apex Battle Colosseum terrace (Lv. 76-79, Blastoise ace).",
	},
	"superboss_lance": {
		"display_name": "Dragon Master Lance — Pteros Peak Pinnacle", "short_label": "LANCE (LV.80)",
		"region_id": "central_main_isle", "pin_category": "superboss_champion", "era": "Post-Game",
		"superboss_key": "lance",
		"fast_travel_host": "drakeperch",
		"direct_scene_path": "res://scenes/overworld/drakeperch_summit.tscn",
		"spawn_id": "CentralSpireSpawn",
		"description": "Johto Champion Dragon Master Lance overlooks the dragon crags atop Pteros Peak Pinnacle (Lv. 76-80, Dragonite ace).",
	},
	"basalt_chasm_chrono_rift": {
		"display_name": "Basalt Chasm Chrono-Rift", "short_label": "SYNAPSE RIFT",
		"region_id": "obsidian_reach", "pin_category": "rift_facility", "era": "Post-Game",
		"fast_travel_host": "obsidian_ossuary",
		"direct_scene_path": "res://scenes/landmarks/BasaltChasmChronoRift.tscn",
		"description": "A fractured temporal chasm pulsing with unknown signals deep beneath Basalt Chasm...",
	},
	"drakeperch_spire": {
		"display_name": "Pteros Peak Spire", "short_label": "PTEROS PEAK SPIRE",
		"region_id": "central_main_isle", "pin_category": "poi_landmark", "era": "Cretaceous",
		"fast_travel_host": "drakeperch",
		"description": "Sky-piercing limestone dragon sanctuary overlooking the eastern cliffs.",
	},
}

const REGION_ORDER: Array[String] = [
	"central_main_isle",
	"storm_crest_atoll",
	"cinder_crag_chain",
	"fernhollow_cay",
	"obsidian_reach",
]

@export var perform_scene_change: bool = true
## Optional Inspector-assigned map hierarchy references (auto-built when null)
@export var map_viewport: Control
@export var map_canvas: Control
@export var map_base_texture: TextureRect
@export var layer_towns: Control
@export var layer_routes: Control
@export var layer_legendaries: Control
@export var layer_roamers: Control
## Optional custom nearest-neighbor pixel icon overrides (procedural icons used automatically when null)
@export var legendary_icon_tex: Texture2D = null
@export var roamer_icon_tex: Texture2D = null
@export var rift_icon_tex: Texture2D = null

var _custom_rift_frames: Array[Texture2D] = []
var _custom_rift_source: Texture2D = null

var active_region_index: int = 0
var selected_node_id: String = "basalt_haven"
var selected_roamer_route_id: String = ""
var selected_rift_id: String = ""
var selected_synapse_zone_id: String = ""
var selected_mythic_echo_id: String = ""
var selected_fulguiraptor: bool = false
var overview_mode: bool = true # true = full 5-island 0.5x panorama, false = 1:1 smooth pan mode
var roamer_radar_enabled: bool = true
var roamer_filter_mode: String = "ALL" # "ALL" or "TRACKED"
var show_caught_legendaries: bool = true # Toggled via [F] Filter Caught

var _original_legendaries: Array[Dictionary] = []
var _route_pools: Dictionary = {}
var _tex_crown: Texture2D = null
var _completed_route_zones: Array[String] = []
var _camera_world_pos: Vector2 = Vector2(226.0, 172.0)
var _camera_target_pos: Vector2 = Vector2(226.0, 172.0)
var _zoom_index: int = 0
var _dragging: bool = false
var _drag_last_local: Vector2 = Vector2.ZERO
var _pan_speed_px: float = 165.0
var _last_hover_key: String = ""
var _last_viewport_size: Vector2 = Vector2.ZERO

var _map_texture: Texture2D = null
var _custom_map_base_tex: Texture2D = null
var island_texture: TextureRect = null
var _ocean_backdrop: ColorRect = null
var _canvas: _ArchipelagoCanvas = null
var _player_pip_tex: ImageTexture = null
var _last_layers_sig: String = ""
var _last_layout_key: String = ""
var _anim_time: float = 0.0
var _last_bob_step: int = -1
var _last_vortex_frame: int = -1
var _last_ferry_phase: int = -1
var _static_leg_entries: Array[Dictionary] = []
var _chrono_rift_nodes: Array[TextureButton] = []
var _synapse_anomaly_nodes: Array[TextureButton] = []
var _mythic_echo_nodes: Array[TextureButton] = []
var _tex_synapse_anomaly: Texture2D = null
var _tex_mythic_echo: Texture2D = null
var _region_btns: Dictionary = {}
var _zoom_btn: Button = null
var _radar_filter_btn: Button = null
var _caught_filter_lbl: Label = null
var _close_btn: Button = null
var _layer_towns_btn: Button = null
var _layer_routes_btn: Button = null
var _layer_legends_btn: Button = null
var _layer_radar_btn: Button = null
var _reset_view_btn: Button = null
var _routes_user_override: int = 0 # 0 = auto (OFF at 1.0x, ON at >= 1.5x), 1 = manual ON, -1 = manual OFF

# Carved-bronze corner tooltip / inspector widgets
var _side_region_lbl: Label = null
var _side_cat_lbl: Label = null
var _side_name_lbl: Label = null
var _side_desc_lbl: RichTextLabel = null
var _side_detail_box: VBoxContainer = null
var _side_travel_btn: Button = null

static var _pin_tex_cache: Dictionary = {}


func _init() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	EpochMedalManager.dismiss_active_toast()
	OverworldManager.ensure_graph_loaded()
	_load_original_legendaries()
	_init_crown_texture()
	_spawn_route_completion_crowns()

	_custom_map_base_tex = _load_map_base_texture()
	var tex_path := OverworldManager.get_map_texture_path()
	if ResourceLoader.exists(tex_path):
		_map_texture = ResourceLoader.load(tex_path) as Texture2D
	else:
		var abs_p := ProjectSettings.globalize_path(tex_path)
		if FileAccess.file_exists(abs_p):
			var img := Image.new()
			if img.load(abs_p) == OK:
				_map_texture = ImageTexture.create_from_image(img)

	# Anchor initial selection to player's current zone if discovered, otherwise Basalt Haven
	var cur_z := GameState.current_zone_id if GameState != null else "basalt_haven"
	var cur_n := get_display_node(cur_z)
	if not cur_n.is_empty() and is_display_node_discovered(cur_n):
		selected_node_id = str(cur_n["node_id"])
		var rid := str(cur_n.get("region_id", "central_main_isle"))
		var idx := REGION_ORDER.find(rid)
		active_region_index = idx if idx >= 0 else 0
	else:
		selected_node_id = "basalt_haven"
		active_region_index = 0

	var r_info := OverworldManager.get_region_info(get_active_region_id())
	_camera_world_pos = (r_info.get("camera_center_vec", Vector2(226.0, 172.0)) as Vector2).round()
	_camera_target_pos = _camera_world_pos

	_build_ui()
	if map_viewport:
		map_viewport.clip_contents = true
		if not map_viewport.gui_input.is_connected(_on_map_gui_input):
			map_viewport.gui_input.connect(_on_map_gui_input)
	_rebuild_map_layers()
	_apply_zoom(ZOOM_STEPS[0], Vector2.ZERO)
	_refresh_region_tabs()
	_refresh_header_buttons()
	_refresh_legend_filter_hint()
	_refresh_sidebar()

	if RoamingLegendaryManager != null and RoamingLegendaryManager.has_signal("roamers_updated"):
		if not RoamingLegendaryManager.roamers_updated.is_connected(_on_roamers_updated):
			RoamingLegendaryManager.roamers_updated.connect(_on_roamers_updated)
	if GameState != null and GameState.has_signal("roamer_moved"):
		if not GameState.roamer_moved.is_connected(_on_game_state_roamer_moved):
			GameState.roamer_moved.connect(_on_game_state_roamer_moved)


func _exit_tree() -> void:
	if RoamingLegendaryManager != null and RoamingLegendaryManager.has_signal("roamers_updated"):
		if RoamingLegendaryManager.roamers_updated.is_connected(_on_roamers_updated):
			RoamingLegendaryManager.roamers_updated.disconnect(_on_roamers_updated)
	if GameState != null and GameState.has_signal("roamer_moved"):
		if GameState.roamer_moved.is_connected(_on_game_state_roamer_moved):
			GameState.roamer_moved.disconnect(_on_game_state_roamer_moved)


func _on_roamers_updated() -> void:
	_rebuild_map_layers()
	_refresh_header_buttons()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()
	_refresh_sidebar()


func _on_game_state_roamer_moved(_new_zone_id: String) -> void:
	refresh_map_markers()


func refresh_map_markers() -> void:
	## Reloads static Original Legendary data, live Roaming Fulguiraptor position,
	## route completion crowns, and active Chrono-Rift portals, then refreshes UI, layers, and canvas.
	_load_original_legendaries()
	_spawn_route_completion_crowns()
	_rebuild_map_layers()
	_sync_map_canvas_transform()
	_refresh_header_buttons()
	_refresh_legend_filter_hint()
	_refresh_sidebar()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func _load_map_base_texture() -> Texture2D:
	if ResourceLoader.exists(MAP_BASE_TEXTURE_PATH):
		var res := ResourceLoader.load(MAP_BASE_TEXTURE_PATH) as Texture2D
		if res != null:
			return res
	var abs_p := ProjectSettings.globalize_path(MAP_BASE_TEXTURE_PATH)
	if FileAccess.file_exists(abs_p):
		var img := Image.new()
		if img.load(abs_p) == OK and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func set_map_base_texture(tex: Texture2D) -> void:
	_custom_map_base_tex = tex
	_apply_map_base_texture(tex)


func is_using_custom_map_base() -> bool:
	return is_instance_valid(map_base_texture) and map_base_texture.visible and map_base_texture.texture != null


func _apply_map_base_texture(tex: Texture2D) -> void:
	if is_instance_valid(map_base_texture):
		map_base_texture.texture = tex
		map_base_texture.visible = (tex != null)
		map_base_texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		map_base_texture.position = Vector2.ZERO
		map_base_texture.size = MAP_CANVAS_SIZE
	if is_instance_valid(island_texture):
		# Disable old procedural island texture when MapBaseTexture is present;
		# keep IslandTexture visible so _draw_island_routes_and_ferries() draws
		# dotted sea ferry routes & land road lines cleanly ON TOP of MapBaseTexture.
		island_texture.texture = null if tex != null else _map_texture
		island_texture.queue_redraw()


func _make_pixel_icon(sz: int, rows: Array[String], palette: Dictionary) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(mini(sz, rows.size())):
		var line: String = rows[y]
		for x in range(mini(sz, line.length())):
			var ch := line.substr(x, 1)
			if palette.has(ch):
				img.set_pixel(x, y, palette[ch] as Color)
	return ImageTexture.create_from_image(img)


func _init_crown_texture() -> void:
	_tex_crown = _make_pixel_icon(7, [
		".......",
		"Y..Y..Y",
		"Y.YYY.Y",
		"YYYYYYY",
		"YOOOOOY",
		".YYYYY.",
		"......."
	], {"Y": Color("#FFE14D"), "O": Color("#D97706")})
	_tex_synapse_anomaly = _make_pixel_icon(9, [
		"....W....",
		"..P.L.P..",
		".PLWWWL P".replace(" ", ""),
		".PWLWLWP.",
		"WLWPPPWMW".replace("M", "L"),
		".PWLWLWP.",
		".PLWWWL P".replace(" ", ""),
		"..P.L.P..",
		"....W....",
	], {"P": Color("#7B2CBF"), "L": Color("#C77DFF"), "W": Color("#F5D8FF")})
	_tex_mythic_echo = _make_pixel_icon(9, [
		"....W....",
		"...GWG...",
		"..GOWOG..",
		".GOWWWOG.",
		"WOWNWNWOW".replace("N", "G"),
		".GOWWWOG.",
		"..GOWOG..",
		"...GWG...",
		"....W....",
	], {"O": Color("#D97706"), "G": Color("#FFD166"), "W": Color("#FFF8D6")})


func get_active_synapse_anomaly_markers() -> Array[Dictionary]:
	if OperationSynapseManager.get_current_act() < 1:
		return []
	return OperationSynapseManager.get_anomaly_zones()


func get_synapse_anomalies_for_zone(zone_id: String) -> Array[Dictionary]:
	var zid := zone_id.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for z in get_active_synapse_anomaly_markers():
		if str(z.get("zone_id", "")).to_lower() == zid or str(z.get("map_zone_key", "")).to_lower() == zid:
			out.append(z)
	return out


func get_active_mythic_echo_markers() -> Array[Dictionary]:
	if not OperationSynapseManager.is_swarmlord_resolved():
		return []
	return OperationSynapseManager.get_mythic_rift_echoes(show_caught_legendaries)


func get_mythic_echoes_for_zone(zone_id: String) -> Array[Dictionary]:
	var zid := zone_id.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for e in get_active_mythic_echo_markers():
		if str(e.get("zone_id", "")).to_lower() == zid or str(e.get("echo_id", "")).to_lower() == zid:
			out.append(e)
	return out


func _is_species_caught(species_id: String) -> bool:
	if GameState == null:
		return false
	var key := species_id.strip_edges().to_lower()
	if key.is_empty():
		return false
	if GameState.has_method("is_species_caught") and bool(GameState.call("is_species_caught", key)):
		return true
	if "paleodex_caught" in GameState:
		var pc: Variant = GameState.get("paleodex_caught")
		if pc is Array and (key in (pc as Array)):
			return true
		if pc is Dictionary and bool((pc as Dictionary).get(key, false)):
			return true
	for mon_v in GameState.party:
		if mon_v is Dictionary:
			var mon_d: Dictionary = mon_v as Dictionary
			if bool(mon_d.get("is_egg", false)):
				continue
			if str(mon_d.get("species_id", "")).strip_edges().to_lower() == key:
				return true
	return false


func _spawn_route_completion_crowns() -> void:
	if _tex_crown == null:
		_init_crown_texture()
	if FileAccess.file_exists(ROUTE_ENCOUNTERS_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROUTE_ENCOUNTERS_PATH))
		if parsed is Dictionary:
			_route_pools = {}
			for raw_k in (parsed as Dictionary).keys():
				var k_str := str(raw_k).strip_edges().to_lower()
				if not k_str.is_empty() and not k_str.begins_with("_"):
					_route_pools[k_str] = (parsed as Dictionary)[raw_k]

	_completed_route_zones.clear()
	for raw_zone_id in _route_pools.keys():
		var zone_id := str(raw_zone_id).strip_edges().to_lower()
		if zone_id.begins_with("_"):
			continue
		var stats := _get_route_completion(zone_id)
		if bool(stats.get("complete", false)):
			_completed_route_zones.append(zone_id)


func get_all_display_nodes() -> Array[Dictionary]:
	## Merges OverworldManager archipelago nodes with ZONE_COORDS Routes 1-11 & Major POI Landmarks.
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	for raw_n in OverworldManager.get_all_map_nodes():
		var n := (raw_n as Dictionary).duplicate(true)
		var nid := str(n.get("node_id", "")).strip_edges().to_lower()
		if ZONE_COORDS.has(nid):
			n["map_pos_vec"] = (ZONE_COORDS[nid] as Vector2).round()
		seen[nid] = true
		out.append(n)
	for raw_id in EXTRA_ZONE_NODES.keys():
		var eid := str(raw_id).strip_edges().to_lower()
		if seen.has(eid):
			continue
		var meta: Dictionary = (EXTRA_ZONE_NODES[eid] as Dictionary).duplicate(true)
		meta["node_id"] = eid
		var coord: Vector2 = (ZONE_COORDS.get(eid, Vector2(226.0, 172.0)) as Vector2).round()
		meta["map_pos_vec"] = coord
		meta["map_pos"] = [int(coord.x), int(coord.y)]
		meta["can_fast_travel"] = true
		out.append(meta)
	return out


func is_display_node_discovered(node: Dictionary) -> bool:
	## Classic Pokémon Town Map discovery: locations stay hidden until the player actually
	## enters them (and Superboss Champion pins stay hidden until met/defeated).
	if node.is_empty():
		return false
	var nid := str(node.get("node_id", "")).strip_edges().to_lower()
	if nid == "basalt_haven":
		return true
	if GameState == null:
		return false
	var cat := str(node.get("pin_category", "town_hub"))
	if cat == "superboss_champion":
		var sk := str(node.get("superboss_key", "")).strip_edges().to_lower()
		var met := (
			(not sk.is_empty() and (
				bool(GameState.get_flag("superboss_met_%s" % sk, false))
				or GameState.defeated_superbosses.has(sk)
				or GameState.is_trainer_defeated("superboss_" + sk)
			))
			or GameState.is_zone_visited(nid)
		)
		if nid == "cynthia_villa":
			return met
		var host_z := str(node.get("fast_travel_host", "")).strip_edges().to_lower()
		return met and (host_z.is_empty() or OverworldManager.is_node_discovered(host_z))
	return OverworldManager.is_node_discovered(nid)


func is_region_discovered(region_id: String) -> bool:
	var rid := region_id.strip_edges().to_lower()
	if rid == "central_main_isle":
		return true
	for n in get_all_display_nodes():
		if str(n.get("region_id", "")).to_lower() == rid and is_display_node_discovered(n):
			return true
	return false


func get_display_node(node_id: String) -> Dictionary:
	var key := node_id.strip_edges().to_lower()
	var core := OverworldManager.get_map_node(key)
	if not core.is_empty():
		var c := core.duplicate(true)
		if ZONE_COORDS.has(key):
			c["map_pos_vec"] = (ZONE_COORDS[key] as Vector2).round()
		return c
	if EXTRA_ZONE_NODES.has(key):
		var meta: Dictionary = (EXTRA_ZONE_NODES[key] as Dictionary).duplicate(true)
		meta["node_id"] = key
		var coord: Vector2 = (ZONE_COORDS.get(key, Vector2(226.0, 172.0)) as Vector2).round()
		meta["map_pos_vec"] = coord
		meta["map_pos"] = [int(coord.x), int(coord.y)]
		meta["can_fast_travel"] = true
		return meta
	return {}


func _get_route_completion(zone_id: String) -> Dictionary:
	var pool_var: Variant = _route_pools.get(zone_id, [])
	if not (pool_var is Array) or (pool_var as Array).is_empty():
		return {"caught": 0, "total": 0, "complete": false}
	var pool: Array = pool_var as Array
	var caught_count := 0
	for sid in pool:
		if _is_species_caught(str(sid)):
			caught_count += 1
	return {
		"caught": caught_count,
		"total": pool.size(),
		"complete": caught_count >= pool.size(),
	}


func resolve_legendary_marker_texture() -> Texture2D:
	return legendary_icon_tex if legendary_icon_tex != null else WorldMapUI.get_pin_icon_texture("orig_legendary_crown")


func resolve_roamer_marker_texture() -> Texture2D:
	return roamer_icon_tex if roamer_icon_tex != null else WorldMapUI.get_pin_icon_texture("fulguiraptor_storm_pin")


func resolve_rift_marker_texture(step_index: int) -> Texture2D:
	var step := posmod(step_index, 4)
	if rift_icon_tex == null:
		return WorldMapUI.get_pin_icon_texture("chrono_rift_vortex_%d" % step)
	if _custom_rift_source != rift_icon_tex or _custom_rift_frames.size() != 4:
		_custom_rift_source = rift_icon_tex
		_custom_rift_frames.clear()
		var base_img := rift_icon_tex.get_image()
		if base_img != null and not base_img.is_empty():
			var cur := base_img.duplicate() as Image
			if cur.is_compressed():
				cur.decompress()
			if cur.get_format() != Image.FORMAT_RGBA8:
				cur.convert(Image.FORMAT_RGBA8)
			for _i in range(4):
				_custom_rift_frames.append(ImageTexture.create_from_image(cur))
				cur = WorldMapUI._rotate_image_90_cw(cur)
	if _custom_rift_frames.size() == 4:
		return _custom_rift_frames[step]
	return rift_icon_tex


# ==============================================================================
# DATA-DRIVEN MARKER RESOLVERS (Original Legendaries, Fulguiraptor, Chrono-Rifts)
# ==============================================================================

func _load_original_legendaries() -> void:
	_original_legendaries.clear()
	if not FileAccess.file_exists(ORIGINAL_LEGENDARIES_JSON):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ORIGINAL_LEGENDARIES_JSON))
	if not (parsed is Dictionary):
		return
	var root := parsed as Dictionary
	var leg_dict: Variant = root.get("legendaries", {})
	if not (leg_dict is Dictionary):
		return
	var order: Array = root.get("legendary_order", (leg_dict as Dictionary).keys()) as Array
	for raw_id in order:
		var sid := str(raw_id).strip_edges().to_lower()
		if not (leg_dict as Dictionary).has(sid):
			continue
		var entry_v: Variant = (leg_dict as Dictionary)[sid]
		if not (entry_v is Dictionary):
			continue
		var entry := (entry_v as Dictionary).duplicate(true)
		var zid := str(entry.get("zone_id", entry.get("shrine_zone_id", ""))).strip_edges().to_lower()
		var map_node := OverworldManager.get_map_node(zid)
		if map_node.is_empty():
			var fallback_zid := str(entry.get("shrine_zone_id", "")).strip_edges().to_lower()
			map_node = OverworldManager.get_map_node(fallback_zid)
		if map_node.is_empty():
			continue
		entry["species_id"] = sid
		entry["resolved_node_id"] = str(map_node.get("node_id", zid))
		entry["map_pos_vec"] = (map_node.get("map_pos_vec", Vector2(226.0, 172.0)) as Vector2).round()
		_original_legendaries.append(entry)

	# Also register Wave 2 Canonical Static Encounters from original_legendaries.json
	# so their map markers, canonical location titles & [F] captured filter work automatically!
	var canon_list: Variant = root.get("canonical_static_encounters", [])
	if canon_list is Array:
		for raw_c in (canon_list as Array):
			if not (raw_c is Dictionary):
				continue
			var c_entry := (raw_c as Dictionary).duplicate(true)
			var csid := str(c_entry.get("species_id", "")).strip_edges().to_lower()
			if csid.is_empty():
				continue
			var czid := str(c_entry.get("zone_id", c_entry.get("shrine_zone_id", ""))).strip_edges().to_lower()
			var c_node := OverworldManager.get_map_node(czid)
			if c_node.is_empty():
				continue
			var base_pos := (c_node.get("map_pos_vec", Vector2(226.0, 172.0)) as Vector2).round()
			var off_raw: Variant = c_entry.get("map_pos_offset", [])
			if off_raw is Array and (off_raw as Array).size() >= 2:
				base_pos += Vector2(float((off_raw as Array)[0]), float((off_raw as Array)[1]))
			c_entry["species_id"] = csid
			c_entry["resolved_node_id"] = str(c_node.get("node_id", czid))
			c_entry["map_pos_vec"] = base_pos.round()
			_original_legendaries.append(c_entry)


func _is_original_legendary_unlocked(entry: Dictionary) -> bool:
	if GameState == null:
		return true
	var req_act: int = int(entry.get("unlock_act", 1))
	if GameState.main_story_act < req_act:
		return false
	var req_flag := str(entry.get("unlock_flag", "")).strip_edges()
	if not req_flag.is_empty() and not bool(GameState.get_flag(req_flag, false)):
		return false
	var req_seals: int = int(entry.get("required_accord_seals", 0))
	if req_seals > 0 and GameState.get_cleared_triple_boss_count() < req_seals:
		return false
	return true


func _is_original_legendary_caught(entry: Dictionary) -> bool:
	if GameState == null:
		return false
	var sid := str(entry.get("species_id", "")).strip_edges().to_lower()
	var shrine_id := str(entry.get("shrine_id", "shrine_orig_%s" % sid)).strip_edges().to_lower()
	if str(GameState.get_legendary_state(shrine_id)).to_lower() == "caught":
		return true
	if GameState.has_method("is_species_caught") and bool(GameState.call("is_species_caught", sid)):
		return true
	if GameState.get_mounted_original_legendary_plaques().has(sid):
		return true
	return false


func get_static_original_legendary_markers(include_hidden: bool = false) -> Array[Dictionary]:
	## Returns state-aware Static Original Legendary markers mapped from original_legendaries.json.
	## Deduplicates species currently active as live Roamers so no legendary ever shows twice on the map.
	var active_roamer_ids: Dictionary = {}
	if RoamingLegendaryManager != null and RoamingLegendaryManager.has_method("get_active_roamers"):
		for ar in (RoamingLegendaryManager.call("get_active_roamers") as Array):
			if ar is Dictionary:
				var rsp := str((ar as Dictionary).get("species_id", "")).strip_edges().to_lower()
				if not rsp.is_empty():
					active_roamer_ids[rsp] = true
	var out: Array[Dictionary] = []
	for entry in _original_legendaries:
		if bool(entry.get("is_roamer", false)):
			continue # Fulguiraptor uses the dedicated live storm-pin tracker
		var sid := str(entry.get("species_id", "")).strip_edges().to_lower()
		if active_roamer_ids.has(sid):
			continue # Actively roaming in Layer_Roamers — never duplicate as a static crown simultaneously
		var unlocked := _is_original_legendary_unlocked(entry)
		var caught := _is_original_legendary_caught(entry)
		var shrine_id := str(entry.get("shrine_id", "shrine_orig_%s" % sid)).strip_edges().to_lower()
		var lstate_known := (GameState != null and not shrine_id.is_empty() and GameState.get_legendary_canonical_status(shrine_id) != "UNVISITED")
		var shrine_known: bool = caught or (GameState != null and (
			GameState.is_species_seen(sid)
			or lstate_known
			or (not shrine_id.is_empty() and (
				GameState.is_zone_visited(shrine_id)
				or bool(GameState.get_flag("map_discovered_%s" % shrine_id, false))
			))
		))
		var is_vis := unlocked and shrine_known and (show_caught_legendaries or not caught)
		if not include_hidden and not is_vis:
			continue
		out.append({
			"species_id": sid,
			"display_name": str(entry.get("display_name", sid.capitalize())),
			"title_tag": str(entry.get("title_tag", "ORIGINAL LEGENDARY")),
			"era_tag": str(entry.get("era_tag", "Mesozoic")),
			"zone_id": str(entry.get("resolved_node_id", "")),
			"shrine_id": str(entry.get("shrine_id", "")),
			"map_pos": (entry.get("map_pos_vec", Vector2(226.0, 172.0)) as Vector2).round(),
			"is_unlocked": unlocked,
			"is_caught": caught,
			"visible": is_vis,
		})
	return out


func get_static_legendaries_for_node(node_id: String, include_hidden: bool = false) -> Array[Dictionary]:
	var nid := node_id.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for m in get_static_original_legendary_markers(include_hidden):
		if str(m.get("zone_id", "")) == nid:
			out.append(m)
	return out


func is_fulguiraptor_roaming_active() -> bool:
	if GameState == null:
		return false
	return (not GameState.roaming_fulguiraptor_caught) and bool(GameState.get_flag("act2_ash_squall_triggered", false))


func get_fulguiraptor_route_id() -> String:
	if GameState == null:
		return "route_7"
	var z := str(GameState.roaming_fulguiraptor_zone).strip_edges().to_lower()
	return z if not z.is_empty() else "route_7"


func get_fulguiraptor_world_pos() -> Vector2:
	var rid := get_fulguiraptor_route_id()
	var r_graph := OverworldManager.get_roamer_route_graph()
	if r_graph.has(rid):
		return OverworldManager.get_roamer_route_pos(rid).round()
	var n := OverworldManager.get_map_node(rid)
	if not n.is_empty():
		return (n.get("map_pos_vec", Vector2(290.0, 116.0)) as Vector2).round()
	return Vector2(290.0, 116.0)


func is_player_in_fulguiraptor_zone() -> bool:
	if GameState == null or GameState.roaming_fulguiraptor_caught:
		return false
	var fz := get_fulguiraptor_route_id()
	var pz := str(GameState.current_zone_id).strip_edges().to_lower()
	var pr := str(OverworldManager.current_route_id).strip_edges().to_lower()
	if pz == fz or pr == fz:
		return true
	# Also compare canonical route aliases if player is standing on an adjacent alias
	if GameState.WORLD_MAP_ZONE_ALIASES.has(fz):
		var alias_z := str(GameState.WORLD_MAP_ZONE_ALIASES[fz]).strip_edges().to_lower()
		if not alias_z.is_empty() and pz == alias_z and fz == "route_1":
			return false # keep strict route match unless explicitly on route_1
	return false


func get_active_chrono_rift_markers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if GameState == null or not GameState.has_method("get_active_chrono_rifts"):
		return out
	var rifts_triggered := (
		GameState.rift_capacitor_shattered
		or (SideStoryManager != null and (SideStoryManager.get_step("fractured_sky") >= 1 or SideStoryManager.get_step("echoes_of_the_accord") >= 1))
		or bool(GameState.get_flag("orin_echoes_accord_dispatched", false))
	)
	if not rifts_triggered:
		return out
	var r_graph := OverworldManager.get_roamer_route_graph()
	for raw_r in (GameState.call("get_active_chrono_rifts") as Array):
		if not (raw_r is Dictionary):
			continue
		var r := (raw_r as Dictionary).duplicate(true)
		var sp_r := str(r.get("species_id", "")).strip_edges().to_lower()
		var rift_caught := bool(r.get("is_caught", false)) or (not sp_r.is_empty() and _is_species_caught(sp_r))
		r["is_caught"] = rift_caught
		if not show_caught_legendaries and rift_caught:
			continue
		var zid := str(r.get("zone_id", "")).strip_edges().to_lower()
		var wpos := Vector2(226.0, 172.0)
		var resolved_nid := ""
		var node := OverworldManager.get_map_node(zid)
		if not node.is_empty():
			wpos = (node.get("map_pos_vec", wpos) as Vector2).round()
			resolved_nid = str(node.get("node_id", zid))
			if str(r.get("display_name", "")).is_empty():
				r["display_name"] = str(node.get("display_name", zid))
		elif r_graph.has(zid):
			var rg_e: Dictionary = r_graph[zid] as Dictionary
			wpos = OverworldManager.get_roamer_route_pos(zid).round()
			resolved_nid = zid
			r["display_name"] = str(rg_e.get("display_name", r.get("display_name", zid)))
		if not bool(r.get("is_daily_rift", false)) and not resolved_nid.is_empty() and not OverworldManager.is_node_discovered(resolved_nid):
			continue
		r["resolved_zone_id"] = resolved_nid
		r["map_pos"] = wpos
		out.append(r)
	return out


func get_chrono_rifts_for_zone(zone_id: String) -> Array[Dictionary]:
	var zid := zone_id.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for r in get_active_chrono_rift_markers():
		if str(r.get("resolved_zone_id", "")) == zid or str(r.get("zone_id", "")) == zid:
			out.append(r)
	return out


func toggle_show_caught_legendaries(play_sfx: bool = true) -> bool:
	show_caught_legendaries = not show_caught_legendaries
	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("ui_tab_switch", 0.02, -3.5)
	_rebuild_map_layers()
	_refresh_legend_filter_hint()
	_refresh_sidebar()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()
	caught_filter_changed.emit(show_caught_legendaries)
	return show_caught_legendaries


func get_map_layer(layer_name: String) -> Control:
	match layer_name.strip_edges().to_lower():
		"towns", "layer_towns":
			return layer_towns
		"routes", "layer_routes":
			return layer_routes
		"legendaries", "layer_legendaries":
			return layer_legendaries
		"roamers", "layer_roamers":
			return layer_roamers
	return null


func set_layer_visible(layer_name: String, is_vis: bool) -> bool:
	var lyr := get_map_layer(layer_name)
	if not is_instance_valid(lyr):
		return false
	lyr.visible = is_vis
	if lyr == layer_routes:
		_routes_user_override = 1 if is_vis else -1
	_refresh_layer_toggle_buttons()
	_refresh_legend_filter_hint()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()
	return lyr.visible


func toggle_layer(layer: Control) -> void:
	if not is_instance_valid(layer):
		return
	layer.visible = not layer.visible
	if layer == layer_routes:
		_routes_user_override = 1 if layer.visible else -1
	if AudioManager != null:
		AudioManager.play_sfx("ui_tab_switch", 0.02, -4.0)
	_refresh_layer_toggle_buttons()
	_refresh_legend_filter_hint()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func _sync_routes_auto_visibility(zoom_val: float) -> void:
	if not is_instance_valid(layer_routes):
		return
	if _routes_user_override == 0:
		layer_routes.visible = (zoom_val >= 1.5)
	_refresh_layer_toggle_buttons()


func is_layer_visible(layer_name: String) -> bool:
	var lyr := get_map_layer(layer_name)
	return is_instance_valid(lyr) and lyr.visible


func get_zoom_factor() -> float:
	return ZOOM_STEPS[clampi(_zoom_index, 0, ZOOM_STEPS.size() - 1)]


func get_effective_world_zoom() -> float:
	return 0.5 * get_zoom_factor()


func get_pin_screen_scale_multiplier() -> float:
	var zf := get_zoom_factor()
	return zf / lerpf(1.0, zf, 0.65)


func _get_base_canvas_scale() -> Vector2:
	var csz := OverworldManager.get_archipelago_canvas_size()
	if csz.x <= 1.0 or csz.y <= 1.0:
		csz = Vector2(452.0, 344.0)
	var base_drawn := (csz * 0.5).round()
	return Vector2(base_drawn.x / MAP_CANVAS_SIZE.x, base_drawn.y / MAP_CANVAS_SIZE.y)


func _step_zoom(delta: int, focal_point: Vector2) -> void:
	var next_idx := clampi(_zoom_index + delta, 0, ZOOM_STEPS.size() - 1)
	if next_idx == _zoom_index:
		return
	_zoom_index = next_idx
	overview_mode = (_zoom_index == 0)
	if AudioManager != null:
		AudioManager.play_sfx("ui_tab_switch", 0.03 if delta > 0 else -0.03, -4.0)
	_apply_zoom(ZOOM_STEPS[_zoom_index], focal_point)
	_refresh_header_buttons()


func _apply_zoom(new_zoom: float, focal_point: Vector2) -> void:
	if not is_instance_valid(map_canvas) or not is_instance_valid(map_viewport):
		return

	var base_scale := _get_base_canvas_scale()
	var old_scale := map_canvas.scale
	if old_scale.x <= 0.0001 or old_scale.y <= 0.0001:
		old_scale = base_scale

	var local_focal := Vector2(
		(focal_point.x - map_canvas.position.x) / old_scale.x,
		(focal_point.y - map_canvas.position.y) / old_scale.y
	)

	var new_scale := base_scale * new_zoom
	map_canvas.scale = new_scale
	map_canvas.position = Vector2(
		focal_point.x - local_focal.x * new_scale.x,
		focal_point.y - local_focal.y * new_scale.y
	).round()
	_clamp_canvas_position()
	_sync_camera_from_canvas()

	# Keep town/route/legendary/roamer pins readable instead of blowing up huge at 2.5x
	_apply_pin_zoom_compensation(new_zoom)
	# Auto-show Layer_Routes when zoomed >= 1.5x, clean OFF at 1.0x (unless manually toggled via [2])
	_sync_routes_auto_visibility(new_zoom)
	_refresh_legend_filter_hint()

	if is_instance_valid(island_texture):
		island_texture.queue_redraw()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func _apply_pin_zoom_compensation(zoom_val: float) -> void:
	var base_scale := _get_base_canvas_scale()
	var pin_damp := lerpf(1.0, zoom_val, 0.65)
	var inv_pin_scale := Vector2.ONE / pin_damp
	for layer in [layer_towns, layer_routes, layer_legendaries, layer_roamers]:
		if not is_instance_valid(layer):
			continue
		for pin in layer.get_children():
			if pin is Control:
				var c := pin as Control
				_position_marker_control(c, base_scale, pin_damp)
				c.scale = inv_pin_scale
	_apply_layer_animations(true)


func _clamp_canvas_position() -> void:
	if not is_instance_valid(map_canvas) or not is_instance_valid(map_viewport):
		return
	var vp_sz := map_viewport.size
	if vp_sz.x <= 1.0 or vp_sz.y <= 1.0:
		return
	var scaled_size := map_canvas.size * map_canvas.scale
	if scaled_size.x <= vp_sz.x:
		map_canvas.position.x = roundf((vp_sz.x - scaled_size.x) * 0.5)
	else:
		var min_x := minf(0.0, vp_sz.x - scaled_size.x)
		map_canvas.position.x = roundf(clampf(map_canvas.position.x, min_x, 0.0))
	if scaled_size.y <= vp_sz.y:
		map_canvas.position.y = roundf((vp_sz.y - scaled_size.y) * 0.5)
	else:
		var min_y := minf(0.0, vp_sz.y - scaled_size.y)
		map_canvas.position.y = roundf(clampf(map_canvas.position.y, min_y, 0.0))


func _sync_camera_from_canvas() -> void:
	if not is_instance_valid(map_canvas) or not is_instance_valid(map_viewport):
		return
	var vp_sz := map_viewport.size
	if vp_sz.x <= 1.0 or vp_sz.y <= 1.0:
		return
	var eff_z := get_effective_world_zoom()
	if eff_z <= 0.0001:
		return
	_camera_world_pos = ((vp_sz * 0.5 - map_canvas.position) / eff_z).round()
	_camera_target_pos = _camera_world_pos


func _apply_camera_to_canvas() -> void:
	if not is_instance_valid(map_canvas) or not is_instance_valid(map_viewport):
		return
	var vp_sz := map_viewport.size
	if vp_sz.x <= 1.0 or vp_sz.y <= 1.0:
		return
	var eff_z := get_effective_world_zoom()
	map_canvas.position = ((Vector2.ZERO - _camera_world_pos) * eff_z + vp_sz * 0.5).round()
	_clamp_canvas_position()


func reset_view() -> void:
	_zoom_index = 0
	overview_mode = true
	_dragging = false
	_routes_user_override = 0
	_apply_zoom(ZOOM_STEPS[0], Vector2.ZERO)
	_refresh_header_buttons()
	_refresh_layer_toggle_buttons()
	_refresh_legend_filter_hint()


func _on_map_gui_input(event: InputEvent) -> void:
	if not is_instance_valid(map_canvas) or not is_instance_valid(map_viewport):
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_step_zoom(1, mb.position)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_step_zoom(-1, mb.position)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var hit := _canvas._hit_test(mb.position) if is_instance_valid(_canvas) else {}
				if not hit.is_empty():
					var hk := str(hit["kind"])
					if hk == "fulguiraptor":
						select_fulguiraptor_tracker(true)
					elif hk == "chrono_rift":
						select_chrono_rift(str(hit["id"]), true)
					elif hk == "roamer":
						select_roamer_route(str(hit["id"]), true)
					else:
						var nid := str(hit["id"])
						if nid == selected_node_id and not selected_fulguiraptor and selected_rift_id.is_empty() and OverworldManager.can_fast_travel_to_node(nid):
							trigger_fast_travel(nid)
						else:
							select_node(nid, true)
				else:
					_dragging = true
					_drag_last_local = mb.position
			else:
				_dragging = false
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			map_canvas.position = (map_canvas.position + mm.relative).round()
			_clamp_canvas_position()
			_sync_camera_from_canvas()
			if is_instance_valid(_canvas):
				_canvas.queue_redraw()
		elif is_instance_valid(_canvas):
			var hover := _canvas._hit_test(mm.position)
			if not hover.is_empty():
				var hkey := "%s:%s" % [str(hover["kind"]), str(hover["id"])]
				if hkey != _last_hover_key:
					_last_hover_key = hkey
					var hk := str(hover["kind"])
					if hk == "fulguiraptor":
						select_fulguiraptor_tracker(false)
					elif hk == "chrono_rift":
						select_chrono_rift(str(hover["id"]), false)
					elif hk == "roamer":
						select_roamer_route(str(hover["id"]), false)
					else:
						select_node(str(hover["id"]), false)


func world_to_canvas_1280(wpos: Vector2) -> Vector2:
	var csz := OverworldManager.get_archipelago_canvas_size()
	if csz.x <= 1.0 or csz.y <= 1.0:
		csz = Vector2(452.0, 344.0)
	return Vector2(
		wpos.x * (MAP_CANVAS_SIZE.x / csz.x),
		wpos.y * (MAP_CANVAS_SIZE.y / csz.y)
	).round()


func _get_player_pip_texture() -> ImageTexture:
	if _player_pip_tex != null:
		return _player_pip_tex
	var img := Image.create(4, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color("#63E2FF"))
	_player_pip_tex = ImageTexture.create_from_image(img)
	return _player_pip_tex


func _get_canvas_scale_vec() -> Vector2:
	return _get_base_canvas_scale() * get_zoom_factor()


func _compute_layers_state_signature() -> String:
	var gs_act: int = GameState.main_story_act if GameState != null else 1
	var gs_rift: bool = GameState.rift_capacitor_shattered if GameState != null else false
	var gs_zone: String = str(GameState.current_zone_id) if GameState != null else ""
	var gs_fulg_c: bool = GameState.roaming_fulguiraptor_caught if GameState != null else true
	var gs_fulg_z: String = str(GameState.roaming_fulguiraptor_zone) if GameState != null else ""
	var gs_caldera: bool = bool(GameState.get_flag("act3_caldera_cleared", false)) if GameState != null else false
	var gs_seals: int = GameState.get_cleared_triple_boss_count() if GameState != null else 0
	var gs_legs: int = GameState.legendary_states.hash() if GameState != null else 0
	var gs_dex: int = GameState.paleodex.size() if GameState != null else 0
	var roam_sig := ""
	for r in get_visible_roamers():
		roam_sig += "%s@%s," % [str(r.get("species_id", "")), str(r.get("current_route_id", ""))]
	var disc_cnt: int = GameState.visited_zones.size() if GameState != null else 0
	var sb_cnt: int = GameState.defeated_superbosses.size() if GameState != null else 0
	return "%d|%s|%s|%s|%s|%s|%d|%d|%d|%s|%s|%s|%d|%d|%d" % [
		gs_act, str(gs_rift), gs_zone, str(gs_fulg_c), gs_fulg_z, str(gs_caldera),
		gs_seals, gs_legs, gs_dex, str(show_caught_legendaries), roamer_filter_mode,
		roam_sig, _completed_route_zones.size(), disc_cnt, sb_cnt
	]


func _clear_layer_children(lyr: Control) -> void:
	if not is_instance_valid(lyr):
		return
	for ch in lyr.get_children():
		lyr.remove_child(ch)
		ch.queue_free()


func _make_layer_marker_button(
	marker_name: String,
	tex: Texture2D,
	world_pos: Vector2,
	screen_offset: Vector2,
	sz_overview: float,
	sz_pan: float,
	tint: Color = Color.WHITE,
	center_anchor: bool = true
) -> TextureButton:
	var btn := TextureButton.new()
	btn.name = marker_name
	btn.texture_normal = tex
	btn.ignore_texture_size = true
	btn.stretch_mode = TextureButton.STRETCH_SCALE
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.focus_mode = Control.FOCUS_NONE
	btn.self_modulate = tint
	btn.set_meta("world_pos", world_pos.round())
	btn.set_meta("canvas_pos", world_to_canvas_1280(world_pos))
	btn.set_meta("screen_offset", screen_offset)
	btn.set_meta("sz_overview", sz_overview)
	btn.set_meta("sz_pan", sz_pan)
	btn.set_meta("center_anchor", center_anchor)
	return btn


func _position_marker_control(ctrl: Control, base_scale: Vector2, pin_damp: float = 1.0) -> void:
	if not is_instance_valid(ctrl) or not ctrl.has_meta("world_pos"):
		return
	var wpos: Vector2 = ctrl.get_meta("world_pos") as Vector2
	var s_off: Vector2 = ctrl.get_meta("screen_offset", Vector2.ZERO) as Vector2
	var sz_val: float = float(ctrl.get_meta("sz_overview", 9.0))
	var screen_sz := Vector2(sz_val, sz_val)
	if ctrl.has_meta("fixed_screen_size"):
		screen_sz = ctrl.get_meta("fixed_screen_size") as Vector2
	var center_anchor: bool = bool(ctrl.get_meta("center_anchor", true))
	var inv_x := 1.0 / maxf(base_scale.x, 0.0001)
	var inv_y := 1.0 / maxf(base_scale.y, 0.0001)
	var damp := maxf(pin_damp, 0.01)

	var base_anchor_c := Vector2(
		(wpos.x * 0.5) * inv_x + (s_off.x / damp) * inv_x,
		(wpos.y * 0.5) * inv_y + (s_off.y / damp) * inv_y
	)
	var c_sz := Vector2(screen_sz.x * inv_x, screen_sz.y * inv_y)
	ctrl.size = c_sz
	ctrl.pivot_offset = c_sz * 0.5 if center_anchor else Vector2(c_sz.x * 0.5, c_sz.y)

	var c_pos := base_anchor_c - c_sz * 0.5 if center_anchor else Vector2(base_anchor_c.x - c_sz.x * 0.5, base_anchor_c.y - c_sz.y)
	ctrl.position = c_pos
	ctrl.set_meta("base_canvas_pos", c_pos)

	# Sub-badge children inherit ctrl.scale automatically and stay locked cleanly to the marker!
	var pip := ctrl.get_node_or_null("PlayerPip") as TextureRect
	if is_instance_valid(pip):
		var half_x := floorf(screen_sz.x * 0.5)
		pip.position = Vector2((half_x - 2.0) * inv_x, -3.0 * inv_y)
		pip.size = Vector2(4.0 * inv_x, 2.0 * inv_y)
	var chk := ctrl.get_node_or_null("CapturedCheckPip") as TextureRect
	if is_instance_valid(chk):
		chk.position = Vector2((screen_sz.x - 3.0) * inv_x, (screen_sz.y - 3.0) * inv_y)
		chk.size = Vector2(5.0 * inv_x, 5.0 * inv_y)


func _rebuild_map_layers() -> void:
	if not is_instance_valid(layer_towns) or not is_instance_valid(layer_routes) \
			or not is_instance_valid(layer_legendaries) or not is_instance_valid(layer_roamers):
		return

	_clear_layer_children(layer_towns)
	_clear_layer_children(layer_routes)
	_clear_layer_children(layer_legendaries)
	_clear_layer_children(layer_roamers)
	_static_leg_entries.clear()
	_chrono_rift_nodes.clear()
	_synapse_anomaly_nodes.clear()
	_mythic_echo_nodes.clear()

	var cur_zone := str(GameState.current_zone_id).to_lower() if GameState != null else ""
	var all_pins := get_all_display_nodes()
	var crowned_placed: Dictionary = {}

	# 1. Populate Layer_Towns, Layer_Routes (Routes 1-11 + Route Dex Gold Crowns), & Shrine/Rift bases in Layer_Legendaries
	#    Strictly hide undiscovered locations until the player actually visits them!
	for n in all_pins:
		if not is_display_node_discovered(n):
			continue
		var nid := str(n["node_id"])
		var wpos: Vector2 = (n.get("map_pos_vec", Vector2.ZERO) as Vector2).round()
		var cat := str(n.get("pin_category", "town_hub"))
		var icon_kind := cat
		if cat == "triple_boss_shrine":
			var bid := str(n.get("boss_id", "")).strip_edges().to_lower()
			var rec := GameState.get_triple_boss_record(bid) if GameState != null else {}
			if bool(rec.get("cleared", false)):
				icon_kind = "triple_boss_shrine_cleared"
		elif cat == "superboss_champion":
			var sk := str(n.get("superboss_key", "")).strip_edges().to_lower()
			var srec: Variant = GameState.defeated_superbosses.get(sk, null) if GameState != null else null
			var sdone := (srec is Dictionary and bool((srec as Dictionary).get("first_cleared", false))) or (GameState != null and GameState.is_trainer_defeated("superboss_" + sk))
			if sdone:
				icon_kind = "superboss_champion_cleared"
		var tex := WorldMapUI.get_pin_icon_texture(icon_kind)
		var tint := Color.WHITE
		var sz_ov := 7.0 if cat == "route_trail" else 9.0
		var sz_pan := 9.0 if cat == "route_trail" else 11.0

		var btn := _make_layer_marker_button("Pin_%s" % nid, tex, wpos, Vector2.ZERO, sz_ov, sz_pan, tint, true)
		btn.set_meta("node_id", nid)
		btn.set_meta("pin_category", cat)
		btn.pressed.connect(select_node.bind(nid, true))

		if cur_zone == nid:
			var pip := TextureRect.new()
			pip.name = "PlayerPip"
			pip.texture = _get_player_pip_texture()
			pip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pip.stretch_mode = TextureRect.STRETCH_SCALE
			pip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(pip)

		if cat == "route_trail":
			layer_routes.add_child(btn)
		elif cat == "triple_boss_shrine" or cat == "rift_facility":
			layer_legendaries.add_child(btn)
		else:
			layer_towns.add_child(btn)

		# Route Completion Gold Crown (7x7 nearest-neighbor #FFE14D / #D97706 in Layer_Routes; unaffected by [F])
		if _tex_crown != null and (nid in _completed_route_zones):
			crowned_placed[nid] = true
			var crown_rect := TextureRect.new()
			crown_rect.name = "RouteCrown_%s" % nid
			crown_rect.texture = _tex_crown
			crown_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			crown_rect.stretch_mode = TextureRect.STRETCH_SCALE
			crown_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			crown_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			crown_rect.set_meta("world_pos", wpos)
			crown_rect.set_meta("canvas_pos", world_to_canvas_1280(wpos))
			var crown_off_y := -(floorf(sz_ov * 0.5) + 1.0)
			crown_rect.set_meta("screen_offset", Vector2(0.0, crown_off_y))
			crown_rect.set_meta("fixed_screen_size", Vector2(7.0, 7.0))
			crown_rect.set_meta("center_anchor", false)
			crown_rect.set_meta("crown_parent_cat", cat)
			layer_routes.add_child(crown_rect)

	# Any additional completed encounter pool zones in ZONE_COORDS not already crowned above (only if discovered!)
	if _tex_crown != null:
		for zid in _completed_route_zones:
			if crowned_placed.has(zid) or not ZONE_COORDS.has(zid) or not OverworldManager.is_node_discovered(zid):
				continue
			var cwpos: Vector2 = (ZONE_COORDS[zid] as Vector2).round()
			var crown_rect := TextureRect.new()
			crown_rect.name = "RouteCrown_%s" % zid
			crown_rect.texture = _tex_crown
			crown_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			crown_rect.stretch_mode = TextureRect.STRETCH_SCALE
			crown_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			crown_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			crown_rect.set_meta("world_pos", cwpos)
			crown_rect.set_meta("canvas_pos", world_to_canvas_1280(cwpos))
			crown_rect.set_meta("screen_offset", Vector2(0.0, -5.0))
			crown_rect.set_meta("fixed_screen_size", Vector2(7.0, 7.0))
			crown_rect.set_meta("center_anchor", false)
			layer_routes.add_child(crown_rect)

	# 2. Populate Layer_Legendaries: Static Original Legendary Crowns (2-frame bob + caught 0.45 alpha + 5x5 check pip)
	var crown_tex := resolve_legendary_marker_texture()
	var check_pip_tex := WorldMapUI.get_pin_icon_texture("captured_check_pip")
	for lm in get_static_original_legendary_markers(false):
		var sid := str(lm.get("species_id", ""))
		var zid := str(lm.get("zone_id", ""))
		var lwpos: Vector2 = (lm.get("map_pos", Vector2(226.0, 172.0)) as Vector2).round()
		var is_caught := bool(lm.get("is_caught", false))
		var crown_tint := Color(1.0, 1.0, 1.0, 0.45) if is_caught else Color.WHITE
		var lbtn := _make_layer_marker_button("OrigLeg_%s" % sid, crown_tex, lwpos, Vector2(5.0, -5.0), 9.0, 11.0, crown_tint, true)
		lbtn.set_meta("species_id", sid)
		lbtn.set_meta("zone_id", zid)
		lbtn.set_meta("is_caught", is_caught)
		lbtn.pressed.connect(select_node.bind(zid, true))
		if is_caught:
			var chk := TextureRect.new()
			chk.name = "CapturedCheckPip"
			chk.texture = check_pip_tex
			chk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			chk.stretch_mode = TextureRect.STRETCH_SCALE
			chk.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			chk.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lbtn.add_child(chk)
		layer_legendaries.add_child(lbtn)
		_static_leg_entries.append({ "node": lbtn, "is_caught": is_caught })

	# 3. Populate Layer_Legendaries: Chrono-Rift / Canon Domain Vortex Portals (stepped 90° rotation every 0.25s)
	var vortex_frame: int = int(floorf(_anim_time / 0.25)) % 4
	var vortex_tex := resolve_rift_marker_texture(vortex_frame)
	for rf in get_active_chrono_rift_markers():
		var rf_id := str(rf.get("rift_id", ""))
		var rwpos: Vector2 = (rf.get("map_pos", Vector2(226.0, 172.0)) as Vector2).round()
		var r_off := Vector2.ZERO if bool(rf.get("is_daily_rift", false)) else Vector2(-5.0, -5.0)
		var rbtn := _make_layer_marker_button("ChronoRift_%s" % rf_id, vortex_tex, rwpos, r_off, 9.0, 11.0, Color.WHITE, true)
		rbtn.set_meta("rift_id", rf_id)
		rbtn.pressed.connect(select_chrono_rift.bind(rf_id, true))
		layer_legendaries.add_child(rbtn)
		_chrono_rift_nodes.append(rbtn)

	# 3b. Operation Synapse — Pulsing Violet Synapse Anomaly Zone Markers (unlocked at quest_synapse_act >= 1)
	if _tex_synapse_anomaly == null:
		_init_crown_texture()
	for az in get_active_synapse_anomaly_markers():
		var az_id := str(az.get("zone_id", ""))
		var map_key := str(az.get("map_zone_key", az_id))
		var az_pos: Vector2 = (az.get("map_pos", Vector2(198, 212)) as Vector2).round()
		var rem := int(az.get("remaining_uncaught", 0))
		var danger := str(az.get("danger_level", "Lv. 70+"))
		var abtn := _make_layer_marker_button("SynapseAnomaly_%s" % az_id, _tex_synapse_anomaly, az_pos, Vector2(0.0, -7.0), 9.0, 11.0, Color.WHITE, true)
		abtn.set_meta("synapse_zone_id", az_id)
		abtn.tooltip_text = "SYNAPSE ANOMALY: %s (%s) · %d uncaught Swarm bio-forms" % [str(az.get("display_name", az_id)), danger, rem]
		abtn.pressed.connect(select_synapse_anomaly.bind(az_id, true))
		layer_legendaries.add_child(abtn)
		_synapse_anomaly_nodes.append(abtn)

	# 3c. Operation Synapse — Pulsing Gold Mythic Rift Echo Markers (unlocked after Act IV Swarmlord)
	for me in get_active_mythic_echo_markers():
		var me_id := str(me.get("echo_id", ""))
		var me_zone := str(me.get("zone_id", "basalt_haven"))
		var me_pos: Vector2 = (me.get("map_pos", Vector2(140, 184)) as Vector2).round()
		var me_done := bool(me.get("is_resolved", false))
		var me_tint := Color(1.0, 1.0, 1.0, 0.45) if me_done else Color.WHITE
		var mbtn := _make_layer_marker_button("MythicEcho_%s" % me_id, _tex_mythic_echo, me_pos, Vector2(6.0, -6.0), 10.0, 12.0, me_tint, true)
		mbtn.set_meta("echo_id", me_id)
		mbtn.tooltip_text = "MYTHIC RIFT ECHO: #%03d %s (Lv. %d) · %s [%s]" % [
			int(me.get("dex_id", 103)),
			str(me.get("display_name", me_id)),
			int(me.get("level", 90)),
			str(me.get("location_name", "Chrono-Rift Echo")),
			"RESOLVED" if me_done else "ACTIVE",
		]
		mbtn.pressed.connect(select_mythic_echo.bind(me_id, true))
		layer_legendaries.add_child(mbtn)
		_mythic_echo_nodes.append(mbtn)

	# 4. Populate Layer_Roamers: Active RoamingLegendaryManager Beacons (Thundurus, Beasts, Eon Duo, etc.)
	if RoamingLegendaryManager != null:
		var by_r: Dictionary = {}
		for r in get_visible_roamers():
			if str(r.get("species_id", "")).to_lower() == "fulguiraptor":
				continue
			var rid := str(r.get("current_route_id", "")).strip_edges().to_lower()
			if rid.is_empty():
				continue
			if not by_r.has(rid):
				by_r[rid] = []
			(by_r[rid] as Array).append(r)
		var r_tex := WorldMapUI.get_pin_icon_texture("roamer_radar")
		for rid in by_r.keys():
			var rwp := RoamingLegendaryManager.get_route_archipelago_pos(str(rid)).round()
			var rbtn := _make_layer_marker_button("RoamerBeacon_%s" % str(rid), r_tex, rwp, Vector2.ZERO, 9.0, 11.0, Color.WHITE, true)
			rbtn.set_meta("route_id", str(rid))
			rbtn.set_meta("roamer_count", (by_r[rid] as Array).size())
			rbtn.pressed.connect(select_roamer_route.bind(str(rid), true))
			layer_roamers.add_child(rbtn)

	# 5. Populate Layer_Roamers: Live Roaming Fulguiraptor Storm-Pin
	if is_fulguiraptor_roaming_active():
		var fwpos := get_fulguiraptor_world_pos().round()
		var storm_tex := resolve_roamer_marker_texture()
		var fbtn := _make_layer_marker_button("Roamer_fulguiraptor", storm_tex, fwpos, Vector2.ZERO, 11.0, 11.0, Color.WHITE, true)
		fbtn.set_meta("species_id", "fulguiraptor")
		fbtn.set_meta("route_id", get_fulguiraptor_route_id())
		fbtn.pressed.connect(select_fulguiraptor_tracker.bind(true))
		layer_roamers.add_child(fbtn)

	_last_layers_sig = _compute_layers_state_signature()
	_last_layout_key = ""
	_last_bob_step = -1
	_last_vortex_frame = vortex_frame
	_sync_map_canvas_transform()


func _relayout_layer_markers(_z: float, _sc: Vector2) -> void:
	_apply_pin_zoom_compensation(get_zoom_factor())


func _sync_map_canvas_transform() -> void:
	if not is_instance_valid(map_canvas) or not is_instance_valid(map_viewport):
		return
	var zf := get_zoom_factor()
	var sc := _get_base_canvas_scale() * zf
	var vp_sz := map_viewport.size
	var layout_key := "%d|%d|%d" % [_zoom_index, int(roundf(vp_sz.x)), int(roundf(vp_sz.y))]
	var vp_resized := (vp_sz != _last_viewport_size and vp_sz.x > 1.0 and vp_sz.y > 1.0)
	if vp_resized:
		_last_viewport_size = vp_sz
		map_canvas.scale = sc
		if _zoom_index == 0:
			_clamp_canvas_position()
			_sync_camera_from_canvas()
		else:
			_apply_camera_to_canvas()
	elif map_canvas.scale != sc:
		map_canvas.scale = sc
		_clamp_canvas_position()

	if layout_key != _last_layout_key:
		_last_layout_key = layout_key
		_apply_pin_zoom_compensation(zf)
		if is_instance_valid(island_texture):
			island_texture.queue_redraw()


func _apply_layer_animations(force_update: bool = false) -> void:
	var sc := map_canvas.scale if is_instance_valid(map_canvas) and map_canvas.scale.y > 0.0001 else _get_canvas_scale_vec()
	var bob_step: int = -1 if (int(floorf(_anim_time / 0.45)) % 2 == 1) else 0
	if force_update or bob_step != _last_bob_step:
		_last_bob_step = bob_step
		var inv_y := 1.0 / maxf(sc.y, 0.0001)
		for entry in _static_leg_entries:
			var lbtn: TextureButton = entry["node"] as TextureButton
			if not is_instance_valid(lbtn) or bool(entry["is_caught"]):
				continue
			var base_p: Vector2 = lbtn.get_meta("base_canvas_pos", lbtn.position) as Vector2
			lbtn.position = Vector2(base_p.x, base_p.y + float(bob_step) * inv_y)

	var vortex_frame: int = int(floorf(_anim_time / 0.25)) % 4
	if force_update or vortex_frame != _last_vortex_frame:
		_last_vortex_frame = vortex_frame
		var vtex := resolve_rift_marker_texture(vortex_frame)
		for rbtn in _chrono_rift_nodes:
			if is_instance_valid(rbtn):
				rbtn.texture_normal = vtex
		var syn_pulse := 1.0 if (vortex_frame % 2 == 0) else 0.72
		for abtn in _synapse_anomaly_nodes:
			if is_instance_valid(abtn):
				abtn.modulate = Color(1.0, 0.92, 1.0, syn_pulse)
		var echo_pulse := 1.0 if ((vortex_frame + 1) % 2 == 0) else 0.78
		for mbtn in _mythic_echo_nodes:
			if is_instance_valid(mbtn):
				var base_a := 0.45 if mbtn.modulate.a < 0.55 else echo_pulse
				mbtn.modulate = Color(1.0, 0.96, 0.85, base_a)

	var ferry_phase: int = int(floorf(_anim_time * 6.0)) % 5
	if force_update or ferry_phase != _last_ferry_phase:
		_last_ferry_phase = ferry_phase
		if is_instance_valid(island_texture):
			island_texture.queue_redraw()


func _draw_island_routes_and_ferries() -> void:
	if not is_instance_valid(island_texture):
		return
	var sc := map_canvas.scale if is_instance_valid(map_canvas) and map_canvas.scale.x > 0.0001 else _get_canvas_scale_vec()
	var z := get_effective_world_zoom()
	var inv_x := 1.0 / maxf(sc.x, 0.0001)
	var inv_y := 1.0 / maxf(sc.y, 0.0001)
	var px_w := maxf(inv_x, inv_y)

	# 1. Dotted Bronze Ferry Routes across ocean channels (only once BOTH ferry docks are discovered!)
	var dot_col := Color("#E2AE52")
	var hi_col := Color("#FFF0B8")
	var step_px := 5.0
	var phase := fmod(floorf(_anim_time * 6.0), step_px)
	for fr in OverworldManager.get_ferry_routes():
		var from_d := str(fr.get("from_dock", "")).strip_edges().to_lower()
		var to_d := str(fr.get("to_dock", "")).strip_edges().to_lower()
		if not OverworldManager.is_node_discovered(from_d) or not OverworldManager.is_node_discovered(to_d):
			continue
		var wps: Variant = fr.get("waypoints", [])
		if not (wps is Array) or (wps as Array).size() < 2:
			continue
		var pts := wps as Array
		for i in range(pts.size() - 1):
			var a_v: Array = pts[i] as Array
			var b_v: Array = pts[i + 1] as Array
			var p0 := (Vector2(float(a_v[0]), float(a_v[1])) * z).round()
			var p1 := (Vector2(float(b_v[0]), float(b_v[1])) * z).round()
			var dist := p0.distance_to(p1)
			if dist < 1.0:
				continue
			var dir := (p1 - p0) / dist
			var d := phase
			var idx := 0
			while d < dist:
				var dp := (p0 + dir * d).round()
				island_texture.draw_rect(
					Rect2(Vector2((dp.x - 1.0) * inv_x, (dp.y - 1.0) * inv_y), Vector2(2.0 * inv_x, 2.0 * inv_y)),
					hi_col if (idx % 3 == 0) else dot_col
				)
				d += step_px
				idx += 1

	# 2. Land Road Connections on each island (only once BOTH connected nodes are discovered!)
	var drawn_edges: Dictionary = {}
	var nodes := OverworldManager.get_all_map_nodes()
	var node_map: Dictionary = {}
	for n in nodes:
		node_map[str(n["node_id"])] = n
	for n in nodes:
		var nid := str(n["node_id"])
		if not OverworldManager.is_node_discovered(nid):
			continue
		var nreg := str(n.get("region_id", ""))
		var p0_rel := ((n.get("map_pos_vec", Vector2.ZERO) as Vector2) * z).round()
		var p0_c := Vector2(p0_rel.x * inv_x, p0_rel.y * inv_y)
		for raw_adj in (n.get("adjacent_routes", []) as Array):
			var aid := str(raw_adj)
			if not node_map.has(aid) or not OverworldManager.is_node_discovered(aid):
				continue
			var an: Dictionary = node_map[aid] as Dictionary
			if str(an.get("region_id", "")) != nreg:
				continue
			var ek := (nid + ":" + aid) if nid < aid else (aid + ":" + nid)
			if drawn_edges.has(ek):
				continue
			drawn_edges[ek] = true
			var p1_rel := ((an.get("map_pos_vec", Vector2.ZERO) as Vector2) * z).round()
			var p1_c := Vector2(p1_rel.x * inv_x, p1_rel.y * inv_y)
			island_texture.draw_line(p0_c, p1_c, Color(0.08, 0.06, 0.05, 0.72), 2.0 * px_w, false)
			island_texture.draw_line(p0_c, p1_c, Color("#E4A846"), px_w, false)


func get_active_region_id() -> String:
	return REGION_ORDER[clampi(active_region_index, 0, REGION_ORDER.size() - 1)]


func get_camera_world_pos() -> Vector2:
	return _camera_world_pos.round()


func set_overview_mode(enabled: bool, play_sfx: bool = false) -> void:
	overview_mode = enabled
	_zoom_index = 0 if enabled else 2
	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("ui_tab_switch", 0.0, -3.5)
	if enabled:
		_apply_zoom(ZOOM_STEPS[0], Vector2.ZERO)
	else:
		var focal := map_viewport.size * 0.5 if is_instance_valid(map_viewport) else Vector2(113.0, 86.0)
		_apply_zoom(ZOOM_STEPS[2], focal)
	_refresh_header_buttons()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func toggle_overview_mode() -> bool:
	set_overview_mode(not overview_mode, true)
	return overview_mode


func jump_to_region(region_id_or_index: Variant, switch_to_pan: bool = false, play_sfx: bool = true) -> String:
	var target_idx := active_region_index
	if region_id_or_index is int:
		target_idx = posmod(int(region_id_or_index), REGION_ORDER.size())
	else:
		var rid := str(region_id_or_index).strip_edges().to_lower()
		var f := REGION_ORDER.find(rid)
		if f >= 0:
			target_idx = f
	active_region_index = target_idx
	var rid_now := get_active_region_id()
	var r_info := OverworldManager.get_region_info(rid_now)
	var center: Vector2 = (r_info.get("camera_center_vec", Vector2(226.0, 172.0)) as Vector2).round()
	if switch_to_pan:
		if _zoom_index == 0:
			_zoom_index = 2
		overview_mode = false
		_camera_target_pos = _clamp_camera_pos(center)
		_camera_world_pos = _camera_target_pos
		if is_instance_valid(map_canvas):
			map_canvas.scale = _get_base_canvas_scale() * get_zoom_factor()
		_apply_camera_to_canvas()
		_apply_pin_zoom_compensation(get_zoom_factor())
		_sync_routes_auto_visibility(get_zoom_factor())
		if is_instance_valid(island_texture):
			island_texture.queue_redraw()
	else:
		_camera_target_pos = _clamp_camera_pos(center)

	var cur_n := get_display_node(selected_node_id)
	if cur_n.is_empty() or str(cur_n.get("region_id", "")) != rid_now or not is_display_node_discovered(cur_n):
		for rn in OverworldManager.get_map_nodes_for_region(rid_now):
			if is_display_node_discovered(rn):
				selected_node_id = str(rn["node_id"])
				selected_roamer_route_id = ""
				selected_rift_id = ""
				selected_synapse_zone_id = ""
				selected_mythic_echo_id = ""
				selected_fulguiraptor = false
				break

	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("ui_tab_switch", 0.04, -3.0)
	_sync_map_canvas_transform()
	_refresh_region_tabs()
	_refresh_header_buttons()
	_refresh_sidebar()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()
	region_jumped.emit(rid_now)
	return rid_now


func select_node(node_id: String, play_sfx: bool = true) -> Dictionary:
	var n := get_display_node(node_id)
	if n.is_empty() or not is_display_node_discovered(n):
		return {}
	selected_node_id = str(n["node_id"])
	selected_roamer_route_id = ""
	selected_rift_id = ""
	selected_synapse_zone_id = ""
	selected_mythic_echo_id = ""
	selected_fulguiraptor = false
	var rid := str(n.get("region_id", "central_main_isle"))
	var r_idx := REGION_ORDER.find(rid)
	if r_idx >= 0:
		active_region_index = r_idx
	var mp: Vector2 = (n.get("map_pos_vec", Vector2(226.0, 172.0)) as Vector2).round()
	if not overview_mode:
		_camera_target_pos = _clamp_camera_pos(mp)
	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.0, -4.0)
	_refresh_region_tabs()
	_refresh_sidebar()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()
	node_selected.emit(selected_node_id)
	return n


func select_fulguiraptor_tracker(play_sfx: bool = true) -> void:
	selected_fulguiraptor = true
	selected_roamer_route_id = ""
	selected_rift_id = ""
	selected_synapse_zone_id = ""
	selected_mythic_echo_id = ""
	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("sfx_pokenav_radar", 0.05, -3.0)
	_refresh_sidebar()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func select_chrono_rift(rift_id: String, play_sfx: bool = true) -> void:
	selected_rift_id = rift_id.strip_edges().to_lower()
	selected_fulguiraptor = false
	selected_roamer_route_id = ""
	selected_synapse_zone_id = ""
	selected_mythic_echo_id = ""
	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.08, -3.5)
	_refresh_sidebar()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func select_synapse_anomaly(zone_id: String, play_sfx: bool = true) -> void:
	selected_synapse_zone_id = zone_id.strip_edges().to_lower()
	selected_mythic_echo_id = ""
	selected_rift_id = ""
	selected_fulguiraptor = false
	selected_roamer_route_id = ""
	for az in get_active_synapse_anomaly_markers():
		if str(az.get("zone_id", "")).to_lower() == selected_synapse_zone_id:
			var mk := str(az.get("map_zone_key", selected_node_id)).strip_edges().to_lower()
			if not mk.is_empty():
				selected_node_id = mk
			break
	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.06, -3.5)
	_refresh_sidebar()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func select_mythic_echo(echo_id: String, play_sfx: bool = true) -> void:
	selected_mythic_echo_id = echo_id.strip_edges().to_lower()
	selected_synapse_zone_id = ""
	selected_rift_id = ""
	selected_fulguiraptor = false
	selected_roamer_route_id = ""
	for me in get_active_mythic_echo_markers():
		if str(me.get("echo_id", "")).to_lower() == selected_mythic_echo_id:
			var mz := str(me.get("zone_id", selected_node_id)).strip_edges().to_lower()
			if not mz.is_empty():
				selected_node_id = mz
			break
	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("sfx_shrine_awaken", 0.04, -4.0)
	_refresh_sidebar()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func launch_basalt_chasm_rift() -> Dictionary:
	if not OperationSynapseManager.can_enter_chrono_rift():
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, -3.5)
		return { "ok": false, "reason": "missing_synapse_dampener" }
	const RIFT_SCENE := "res://scenes/landmarks/BasaltChasmChronoRift.tscn"
	if not ResourceLoader.exists(RIFT_SCENE):
		return { "ok": false, "reason": "missing_rift_scene" }
	if GameState != null:
		var ret_scene := str(get_tree().current_scene.scene_file_path) if (get_tree() != null and get_tree().current_scene != null) else "res://scenes/overworld/basalt_haven.tscn"
		var live_p := get_tree().get_first_node_in_group("player") as Node2D if get_tree() != null else null
		var ret_pos := live_p.global_position if is_instance_valid(live_p) else GameState.last_saved_position
		GameState.snapshot_overworld_return_state(ret_scene, ret_pos, Vector2.DOWN)
	if AudioManager != null:
		AudioManager.play_sfx("sfx_shrine_awaken", 0.02, -2.5)
	if perform_scene_change and is_inside_tree():
		close_map()
		get_tree().change_scene_to_file(RIFT_SCENE)
	return { "ok": true, "scene_path": RIFT_SCENE }


func launch_mythic_echo_battle(echo_id: String = "") -> Dictionary:
	var eid := echo_id.strip_edges().to_lower()
	if eid.is_empty():
		eid = selected_mythic_echo_id
	if eid.is_empty() or not OperationSynapseManager.is_swarmlord_resolved():
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, -3.5)
		return { "ok": false, "reason": "mythic_echo_locked" }
	var found: Dictionary = {}
	for me in OperationSynapseManager.get_mythic_rift_echoes(true):
		if str(me.get("echo_id", "")).strip_edges().to_lower() == eid:
			found = me
			break
	if found.is_empty():
		return { "ok": false, "reason": "unknown_mythic_echo" }
	var sid := str(found.get("species_id", "")).strip_edges().to_lower()
	var lv := int(found.get("level", 90))
	var bonus_rolls := int(found.get("bonus_shiny_rolls", 2))
	var ret_scene := "res://scenes/overworld/basalt_haven.tscn"
	if get_tree() != null and get_tree().current_scene != null and not str(get_tree().current_scene.scene_file_path).is_empty():
		ret_scene = str(get_tree().current_scene.scene_file_path)
	var payload := OperationSynapseManager.build_boss_encounter_payload(sid, lv, bonus_rolls, eid, ret_scene)
	if GameState != null:
		GameState.pending_battle_context = payload.duplicate(true)
		var live_p2 := get_tree().get_first_node_in_group("player") as Node2D if get_tree() != null else null
		var ret_pos2 := live_p2.global_position if is_instance_valid(live_p2) else GameState.last_saved_position
		GameState.snapshot_overworld_return_state(ret_scene, ret_pos2, Vector2.DOWN)
	if AudioManager != null:
		AudioManager.play_sfx("sfx_shrine_awaken", 0.02, -2.5)
	if perform_scene_change and is_inside_tree():
		close_map()
		get_tree().change_scene_to_file("res://scenes/arena_battle.tscn")
	return { "ok": true, "echo_id": eid, "species_id": sid, "payload": payload }


func select_roamer_route(route_id: String, play_sfx: bool = true) -> void:
	selected_roamer_route_id = route_id.strip_edges().to_lower()
	selected_fulguiraptor = false
	selected_rift_id = ""
	selected_synapse_zone_id = ""
	selected_mythic_echo_id = ""
	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("sfx_pokenav_radar", 0.02, -3.5)
	_refresh_sidebar()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func _step_node_selection_by_dir(dir: Vector2) -> void:
	var nodes := get_all_display_nodes()
	if nodes.is_empty():
		return
	var cur_pos := Vector2(226.0, 172.0)
	if selected_fulguiraptor:
		cur_pos = get_fulguiraptor_world_pos()
	else:
		var cur_n := get_display_node(selected_node_id)
		if not cur_n.is_empty():
			cur_pos = cur_n.get("map_pos_vec", cur_pos) as Vector2

	var best_nid := ""
	var best_score := 999999.0
	for n in nodes:
		if not is_display_node_discovered(n):
			continue
		var nid := str(n["node_id"])
		if nid == selected_node_id and not selected_fulguiraptor and selected_rift_id.is_empty():
			continue
		var np: Vector2 = n.get("map_pos_vec", Vector2.ZERO) as Vector2
		var delta := np - cur_pos
		var proj := delta.dot(dir)
		if proj <= 4.0:
			continue
		var perp := absf(delta.cross(dir))
		var score := proj + perp * 2.2
		if score < best_score:
			best_score = score
			best_nid = nid
	if not best_nid.is_empty():
		select_node(best_nid, true)


func set_roamer_filter_mode(mode: String, play_sfx: bool = false) -> String:
	var m := mode.strip_edges().to_upper()
	roamer_filter_mode = "TRACKED" if m == "TRACKED" else "ALL"
	if roamer_filter_mode == "TRACKED" and RoamingLegendaryManager != null:
		if RoamingLegendaryManager.get_pinned_roamer().is_empty():
			var act := RoamingLegendaryManager.get_active_roamers()
			if not act.is_empty():
				RoamingLegendaryManager.set_pinned_roamer(str(act[0].get("species_id", "")))
	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("ui_tab_switch", 0.02, -3.5)
	_rebuild_map_layers()
	_refresh_header_buttons()
	_refresh_sidebar()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()
	roamer_filter_changed.emit(roamer_filter_mode)
	return roamer_filter_mode


func toggle_roamer_filter_mode() -> String:
	return set_roamer_filter_mode("TRACKED" if roamer_filter_mode == "ALL" else "ALL", true)


func get_visible_roamers() -> Array[Dictionary]:
	if not roamer_radar_enabled or RoamingLegendaryManager == null:
		return []
	var all_r := RoamingLegendaryManager.get_active_roamers()
	if roamer_filter_mode == "TRACKED":
		var pin := RoamingLegendaryManager.get_pinned_roamer()
		if pin.is_empty():
			return []
		var out: Array[Dictionary] = []
		for r in all_r:
			if str(r.get("species_id", "")) == pin:
				out.append(r)
				break
		return out
	return all_r


func trigger_fast_travel(target_node_id: String = "") -> Dictionary:
	if target_node_id.is_empty():
		if not selected_mythic_echo_id.is_empty():
			return launch_mythic_echo_battle(selected_mythic_echo_id)
		if (selected_synapse_zone_id == "basalt_chasm" or selected_node_id == "basalt_chasm_chrono_rift") and OperationSynapseManager.can_enter_chrono_rift():
			return launch_basalt_chasm_rift()
	var tid := target_node_id if not target_node_id.is_empty() else selected_node_id
	var resolved_tid := tid
	var direct_scene := ""
	var direct_spawn := ""
	if EXTRA_ZONE_NODES.has(tid):
		var extra_d := EXTRA_ZONE_NODES[tid] as Dictionary
		resolved_tid = str(extra_d.get("fast_travel_host", tid))
		direct_scene = str(extra_d.get("direct_scene_path", "")).strip_edges()
		direct_spawn = str(extra_d.get("spawn_id", "")).strip_edges()
	var direct_ft_allowed := OverworldManager.can_fast_travel_to_node(resolved_tid) or (
		is_display_node_discovered(get_display_node(tid))
		and not (GameState != null and (GameState.fast_travel_locked or bool(GameState.get_flag("fast_travel_locked", false))))
	)
	if not direct_scene.is_empty() and ResourceLoader.exists(direct_scene) and direct_ft_allowed:
		var direct_res := {
			"ok": true,
			"node_id": tid,
			"host_node_id": resolved_tid,
			"scene_path": direct_scene,
			"spawn_id": direct_spawn,
			"direct_poi_warp": true,
		}
		if perform_scene_change and is_inside_tree() and get_tree() != null:
			get_tree().paused = false
			if GameState != null:
				GameState.pending_warp_spawn_id = direct_spawn
				GameState.current_zone_id = tid if direct_scene.contains("/overworld/") else resolved_tid
				GameState.clear_last_building_exit()
				GameState.set_pause_menu_open(false)
			if AudioManager != null:
				AudioManager.play_sfx("conduit_arrive", 0.05, -2.0)
			if GameState != null and GameState.has_method("transition_to_scene"):
				GameState.call_deferred("transition_to_scene", direct_scene, direct_spawn, 0.18)
			else:
				get_tree().change_scene_to_file(direct_scene)
		fast_travel_requested.emit(tid, direct_res)
		if perform_scene_change:
			close_map()
		return direct_res
	var res := OverworldManager.fast_travel_to_node(resolved_tid, self, perform_scene_change, true)
	if bool(res.get("ok", false)):
		fast_travel_requested.emit(tid, res)
		if perform_scene_change:
			close_map()
	else:
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, -3.5)
	return res


func trigger_ferry_sail(target_dock_id: String) -> Dictionary:
	var res := OverworldManager.board_ferry_to_island(target_dock_id, perform_scene_change)
	if bool(res.get("ok", false)):
		ferry_requested.emit(target_dock_id, res)
		if perform_scene_change:
			close_map()
		else:
			select_node(target_dock_id, false)
	return res


func close_map() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.0, -3.5)
	closed.emit()
	queue_free()


func _clamp_camera_pos(world_pos: Vector2) -> Vector2:
	var csz := OverworldManager.get_archipelago_canvas_size()
	var vp_sz := map_viewport.size if is_instance_valid(map_viewport) and map_viewport.size.x > 16.0 else Vector2(226.0, 172.0)
	var eff_z := maxf(get_effective_world_zoom(), 0.25)
	var half_w := (vp_sz.x * 0.5) / eff_z
	var half_h := (vp_sz.y * 0.5) / eff_z
	return Vector2(
		clampf(world_pos.x, minf(half_w, csz.x * 0.5), maxf(csz.x * 0.5, csz.x - half_w)),
		clampf(world_pos.y, minf(half_h, csz.y * 0.5), maxf(csz.y * 0.5, csz.y - half_h))
	).round()


func _process(delta: float) -> void:
	_anim_time += delta
	if not overview_mode and not _dragging:
		var pan_vec := Vector2.ZERO
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			pan_vec.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			pan_vec.x += 1.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			pan_vec.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			pan_vec.y += 1.0
		if pan_vec.length_squared() > 0.01:
			var speed_world := _pan_speed_px / maxf(get_effective_world_zoom(), 0.5)
			_camera_target_pos = _clamp_camera_pos(_camera_target_pos + pan_vec.normalized() * speed_world * delta)
		if _camera_world_pos.distance_to(_camera_target_pos) > 0.01:
			_camera_world_pos = _camera_world_pos.lerp(_camera_target_pos, clampf(delta * 14.0, 0.0, 1.0))
			if _camera_world_pos.distance_to(_camera_target_pos) < 0.35:
				_camera_world_pos = _camera_target_pos
			_apply_camera_to_canvas()
	# Keep the 4 MapCanvas layers live-synced with GameState & animations
	var sig := _compute_layers_state_signature()
	if sig != _last_layers_sig:
		_rebuild_map_layers()
	_sync_map_canvas_transform()
	_apply_layer_animations(false)
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
		close_map()
		return
	var vp_center := map_viewport.size * 0.5 if is_instance_valid(map_viewport) else Vector2(113.0, 86.0)
	if event.is_action_pressed("ui_page_up") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and ((event as InputEventKey).keycode == KEY_EQUAL or (event as InputEventKey).keycode == KEY_KP_ADD)):
		_step_zoom(1, vp_center)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_page_down") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and ((event as InputEventKey).keycode == KEY_MINUS or (event as InputEventKey).keycode == KEY_KP_SUBTRACT)):
		_step_zoom(-1, vp_center)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		match kc:
			KEY_1:
				toggle_layer(layer_towns)
				get_viewport().set_input_as_handled()
				return
			KEY_2:
				toggle_layer(layer_routes)
				get_viewport().set_input_as_handled()
				return
			KEY_3:
				toggle_layer(layer_legendaries)
				get_viewport().set_input_as_handled()
				return
			KEY_4:
				toggle_layer(layer_roamers)
				get_viewport().set_input_as_handled()
				return
			KEY_0:
				reset_view()
				get_viewport().set_input_as_handled()
				return
		if kc == KEY_ESCAPE or kc == KEY_M:
			if get_viewport() != null:
				get_viewport().set_input_as_handled()
			close_map()
		elif kc == KEY_Q:
			jump_to_region(active_region_index - 1, true, true)
			get_viewport().set_input_as_handled()
		elif kc == KEY_E:
			jump_to_region(active_region_index + 1, true, true)
			get_viewport().set_input_as_handled()
		elif kc == KEY_Z:
			toggle_overview_mode()
			get_viewport().set_input_as_handled()
		elif kc == KEY_T:
			toggle_roamer_filter_mode()
			get_viewport().set_input_as_handled()
		elif kc == KEY_F:
			toggle_show_caught_legendaries(true)
			get_viewport().set_input_as_handled()
		elif kc == KEY_ENTER or kc == KEY_KP_ENTER or kc == KEY_SPACE:
			trigger_fast_travel()
			get_viewport().set_input_as_handled()
		elif overview_mode:
			if kc == KEY_LEFT or kc == KEY_A:
				_step_node_selection_by_dir(Vector2.LEFT)
				get_viewport().set_input_as_handled()
			elif kc == KEY_RIGHT or kc == KEY_D:
				_step_node_selection_by_dir(Vector2.RIGHT)
				get_viewport().set_input_as_handled()
			elif kc == KEY_UP or kc == KEY_W:
				_step_node_selection_by_dir(Vector2.UP)
				get_viewport().set_input_as_handled()
			elif kc == KEY_DOWN or kc == KEY_S:
				_step_node_selection_by_dir(Vector2.DOWN)
				get_viewport().set_input_as_handled()
	elif overview_mode:
		if event.is_action_pressed("ui_left"):
			_step_node_selection_by_dir(Vector2.LEFT)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_right"):
			_step_node_selection_by_dir(Vector2.RIGHT)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_up"):
			_step_node_selection_by_dir(Vector2.UP)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_down"):
			_step_node_selection_by_dir(Vector2.DOWN)
			get_viewport().set_input_as_handled()


# ==============================================================================
# PROCEDURAL NEAREST-NEIGHBOR PIXEL MARKER ICONS (9x9 / 11x11 / 5x5 ImageTexture)
# ==============================================================================

static func _rotate_image_90_cw(src: Image) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var dst := Image.create(h, w, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			dst.set_pixel(h - 1 - y, x, src.get_pixel(x, y))
	return dst


static func _build_chrono_rift_base_image() -> Image:
	# 11x11 crisp swirling violet-and-cyan pixel vortex (#9D4EDD / #63E2FF / #FFFFFF)
	var img := Image.create(11, 11, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var out_c := Color("#12061E")
	var vio := Color("#9D4EDD")
	var cyan := Color("#63E2FF")
	var core := Color("#FFFFFF")

	# Dark backdrop halo for razor readability over any biome
	for y in range(1, 10):
		for x in range(1, 10):
			var d := Vector2(float(x) - 5.0, float(y) - 5.0).length()
			if d <= 4.6:
				img.set_pixel(x, y, out_c)

	# 4-arm asymmetric pixel spiral (rotates cleanly in 90° steps!)
	var vio_px := [
		Vector2i(5, 1), Vector2i(6, 1), Vector2i(7, 2), Vector2i(6, 3), Vector2i(5, 3),
		Vector2i(9, 5), Vector2i(9, 6), Vector2i(8, 7), Vector2i(7, 6), Vector2i(7, 5),
		Vector2i(5, 9), Vector2i(4, 9), Vector2i(3, 8), Vector2i(4, 7), Vector2i(5, 7),
		Vector2i(1, 5), Vector2i(1, 4), Vector2i(2, 3), Vector2i(3, 4), Vector2i(3, 5),
		Vector2i(4, 4), Vector2i(6, 4), Vector2i(6, 6), Vector2i(4, 6),
	]
	var cyan_px := [
		Vector2i(4, 1), Vector2i(8, 2), Vector2i(8, 3),
		Vector2i(9, 4), Vector2i(8, 8), Vector2i(7, 8),
		Vector2i(6, 9), Vector2i(2, 8), Vector2i(2, 7),
		Vector2i(1, 6), Vector2i(2, 2), Vector2i(3, 2),
		Vector2i(5, 4), Vector2i(6, 5), Vector2i(5, 6), Vector2i(4, 5),
	]
	for p in vio_px:
		img.set_pixelv(p, vio)
	for p in cyan_px:
		img.set_pixelv(p, cyan)
	img.set_pixel(5, 5, core)
	return img


static func get_pin_icon_texture(kind: String) -> ImageTexture:
	if _pin_tex_cache.has(kind):
		return _pin_tex_cache[kind] as ImageTexture

	# 5x5 Emerald Check / Captured Pip (#2EC4B6)
	if kind == "captured_check_pip":
		var pip := Image.create(5, 5, false, Image.FORMAT_RGBA8)
		pip.fill(Color("#0A1D1B"))
		var em := Color("#2EC4B6")
		var hi := Color("#B8FFF4")
		for p in [Vector2i(0, 2), Vector2i(1, 3), Vector2i(2, 2), Vector2i(3, 1), Vector2i(4, 0)]:
			pip.set_pixelv(p, hi if p.x >= 3 else em)
		pip.set_pixel(1, 2, em)
		var pip_tex := ImageTexture.create_from_image(pip)
		_pin_tex_cache[kind] = pip_tex
		return pip_tex

	# 4-frame 90°-stepped Chrono-Rift Vortex frames
	if kind.begins_with("chrono_rift_vortex_"):
		var base := _build_chrono_rift_base_image()
		var cur := base
		for step in range(4):
			_pin_tex_cache["chrono_rift_vortex_%d" % step] = ImageTexture.create_from_image(cur)
			cur = _rotate_image_90_cw(cur)
		return _pin_tex_cache[kind] as ImageTexture

	var sz := 11
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color("#0D0A08")

	match kind:
		"orig_legendary_crown":
			# Golden-Amber Fossil Crown / Crest (#FFBE3B / #FFF6C4)
			var gold := Color("#FFBE3B")
			var cream := Color("#FFF6C4")
			var bronze := Color("#9A5B14")
			var gem := Color("#FF595E")
			# Dark outline silhouette
			var silhouette := [
				Vector2i(1, 2), Vector2i(1, 3), Vector2i(1, 4), Vector2i(1, 5), Vector2i(1, 6), Vector2i(1, 7), Vector2i(1, 8),
				Vector2i(9, 2), Vector2i(9, 3), Vector2i(9, 4), Vector2i(9, 5), Vector2i(9, 6), Vector2i(9, 7), Vector2i(9, 8),
				Vector2i(2, 1), Vector2i(3, 2), Vector2i(4, 1), Vector2i(5, 0), Vector2i(6, 1), Vector2i(7, 2), Vector2i(8, 1),
				Vector2i(2, 9), Vector2i(3, 9), Vector2i(4, 9), Vector2i(5, 9), Vector2i(6, 9), Vector2i(7, 9), Vector2i(8, 9),
			]
			for p in silhouette:
				img.set_pixelv(p, outline)
			# Crown body fill
			for y in range(4, 9):
				for x in range(2, 9):
					img.set_pixel(x, y, bronze if y == 8 else gold)
			# 3 iconic crown spikes
			for p in [Vector2i(2, 2), Vector2i(2, 3), Vector2i(5, 1), Vector2i(5, 2), Vector2i(5, 3), Vector2i(8, 2), Vector2i(8, 3)]:
				img.set_pixelv(p, gold)
			# Bright #FFF6C4 specular crest tips & brow highlight
			for p in [Vector2i(2, 2), Vector2i(5, 1), Vector2i(5, 2), Vector2i(8, 2), Vector2i(3, 5), Vector2i(5, 5), Vector2i(7, 5)]:
				img.set_pixelv(p, cream)
			# Center fossil amber jewel
			img.set_pixel(5, 6, gem)
			img.set_pixel(4, 6, cream)
			img.set_pixel(6, 6, cream)
		"fulguiraptor_storm_pin":
			# High-visibility Electric-Gold & Cyan Lightning-Pin (#FFD166 / #63E2FF)
			var gold := Color("#FFD166")
			var cyan := Color("#63E2FF")
			var white := Color("#FFF6C4")
			# Outer dark storm badge diamond
			for y in range(11):
				for x in range(11):
					var md := absi(x - 5) + absi(y - 5)
					if md == 5:
						img.set_pixel(x, y, outline)
					elif md == 4:
						img.set_pixel(x, y, cyan)
					elif md <= 3:
						img.set_pixel(x, y, Color("#151D2B"))
			# Crisp jagged lightning bolt inside (#FFD166 / #FFF6C4)
			var bolt := [
				Vector2i(6, 1), Vector2i(5, 2), Vector2i(4, 3), Vector2i(3, 4),
				Vector2i(4, 4), Vector2i(5, 4), Vector2i(6, 4), Vector2i(7, 4),
				Vector2i(6, 5), Vector2i(5, 6), Vector2i(4, 7), Vector2i(3, 8),
				Vector2i(5, 5), Vector2i(4, 6),
			]
			for p in bolt:
				img.set_pixelv(p, gold)
			for p in [Vector2i(5, 2), Vector2i(5, 4), Vector2i(5, 5), Vector2i(4, 6)]:
				img.set_pixelv(p, white)
		"town_hub":
			var hi := Color("#FFF4B8")
			var mid := Color("#F4A236")
			var dark := Color("#9E5E1A")
			for y in range(1, 10):
				for x in range(1, 10):
					if x == 1 or x == 9 or y == 1 or y == 9:
						img.set_pixel(x, y, outline)
					elif x == 2 or y == 2:
						img.set_pixel(x, y, hi)
					elif x == 8 or y == 8:
						img.set_pixel(x, y, dark)
					elif x >= 4 and x <= 6 and y >= 4 and y <= 6:
						img.set_pixel(x, y, hi if (x == 5 and y == 5) else Color("#FFE07A"))
					else:
						img.set_pixel(x, y, mid)
		"ferry_dock":
			var rim := Color("#63E2FF")
			var body := Color("#1E4C66")
			var gold := Color("#FFE27A")
			for y in range(1, 10):
				for x in range(1, 10):
					if x == 1 or x == 9 or y == 1 or y == 9:
						img.set_pixel(x, y, outline)
					elif x == 2 or x == 8 or y == 2 or y == 8:
						img.set_pixel(x, y, rim)
					else:
						img.set_pixel(x, y, body)
			for p in [Vector2i(5, 3), Vector2i(5, 4), Vector2i(5, 5), Vector2i(5, 6), Vector2i(5, 7), Vector2i(4, 4), Vector2i(6, 4), Vector2i(3, 6), Vector2i(4, 7), Vector2i(6, 7), Vector2i(7, 6)]:
				img.set_pixelv(p, gold)
		"triple_boss_shrine":
			var gold := Color("#FFE066")
			var bronze := Color("#B87E36")
			var cream := Color("#FFFCE0")
			for y in range(2, 10):
				for x in range(1, 10):
					if x == 1 or x == 9 or y == 9:
						img.set_pixel(x, y, outline)
					else:
						img.set_pixel(x, y, Color("#1D191E"))
			for p in [Vector2i(2, 2), Vector2i(2, 3), Vector2i(2, 4), Vector2i(2, 5), Vector2i(2, 6),
					  Vector2i(5, 1), Vector2i(5, 2), Vector2i(5, 3), Vector2i(5, 4), Vector2i(5, 5), Vector2i(5, 6),
					  Vector2i(8, 2), Vector2i(8, 3), Vector2i(8, 4), Vector2i(8, 5), Vector2i(8, 6)]:
				img.set_pixelv(p, gold)
			img.set_pixel(5, 1, cream)
			img.set_pixel(2, 2, cream)
			img.set_pixel(8, 2, cream)
			for x in range(2, 9):
				img.set_pixel(x, 6, gold)
				img.set_pixel(x, 7, bronze)
				img.set_pixel(x, 8, outline)
		"triple_boss_shrine_cleared":
			var em_hi := Color("#B8FFD4")
			var em := Color("#3EE87C")
			var em_d := Color("#166E3C")
			var gold := Color("#F4C04A")
			for y in range(1, 10):
				for x in range(1, 10):
					var md := absi(x - 5) + absi(y - 5)
					if md == 5:
						img.set_pixel(x, y, outline)
					elif md == 4:
						img.set_pixel(x, y, gold)
					elif md < 4:
						img.set_pixel(x, y, em_d)
			for p in [Vector2i(3, 5), Vector2i(4, 6), Vector2i(5, 7), Vector2i(6, 5), Vector2i(7, 4), Vector2i(8, 3)]:
				img.set_pixelv(p, em_hi if p.y <= 4 else em)
		"rift_facility":
			var v_hi := Color("#F8D4FF")
			var v_mid := Color("#E040FB")
			var v_d := Color("#6E1E94")
			for y in range(11):
				for x in range(11):
					var md := absi(x - 5) + absi(y - 5)
					if md == 5:
						img.set_pixel(x, y, outline)
					elif md == 4:
						img.set_pixel(x, y, v_d)
					elif md <= 3:
						img.set_pixel(x, y, v_mid)
			for p in [Vector2i(5, 4), Vector2i(4, 5), Vector2i(5, 5), Vector2i(6, 5), Vector2i(5, 6)]:
				img.set_pixelv(p, v_hi if (p.x == 5 and p.y == 5) else Color("#F0A0FF"))
		"route_trail":
			var rim := Color("#2EC4B6")
			var hi := Color("#E9FFD8")
			var body := Color("#1B5E4A")
			for y in range(2, 9):
				for x in range(2, 9):
					var md := absi(x - 5) + absi(y - 5)
					if md == 3:
						img.set_pixel(x, y, outline)
					elif md == 2:
						img.set_pixel(x, y, rim)
					elif md <= 1:
						img.set_pixel(x, y, hi if md == 0 else body)
		"superboss_champion", "superboss_champion_cleared":
			var is_done := (kind == "superboss_champion_cleared")
			var rim := Color("#2EC4B6") if is_done else Color("#E63946")
			var gold := Color("#A8FFE0") if is_done else Color("#FFD166")
			var core := Color("#FFFFFF") if not is_done else Color("#1B5E4A")
			for y in range(1, 10):
				for x in range(1, 10):
					var md := absi(x - 5) + absi(y - 5)
					if md == 4 or (x in [2, 8] and y in [2, 8]):
						img.set_pixel(x, y, outline)
					elif md == 3:
						img.set_pixel(x, y, rim)
					elif md == 2:
						img.set_pixel(x, y, gold)
					elif md <= 1:
						img.set_pixel(x, y, core if md == 0 else gold)
		"poi_landmark":
			var brass := Color("#E8B84B")
			var hi := Color("#FFF6C4")
			var core := Color("#7A3E1D")
			for y in range(1, 10):
				for x in range(1, 10):
					if x == 1 or x == 9 or y == 1 or y == 9:
						img.set_pixel(x, y, outline)
					elif x == 2 or x == 8 or y == 2 or y == 8:
						img.set_pixel(x, y, brass)
					elif x >= 4 and x <= 6 and y >= 4 and y <= 6:
						img.set_pixel(x, y, hi if (x == 5 and y == 5) else Color("#FFCC66"))
					else:
						img.set_pixel(x, y, core)
		"roamer_radar":
			var cream := Color("#FFFCE0")
			var amb := Color("#F4A236")
			for y in range(11):
				for x in range(11):
					var d := Vector2(float(x) - 5.0, float(y) - 5.0).length()
					if d >= 3.2 and d <= 4.6:
						img.set_pixel(x, y, cream if (x + y) % 2 == 0 else amb)
					elif d <= 1.5:
						img.set_pixel(x, y, cream)
		_:
			# Safe procedural 9x9 amber fallback diamond (never blank or crashing)
			for y in range(1, 10):
				for x in range(1, 10):
					var md := absi(x - 5) + absi(y - 5)
					if md == 4:
						img.set_pixel(x, y, outline)
					elif md <= 3:
						img.set_pixel(x, y, Color("#FFBE3B") if md > 1 else Color("#FFF6C4"))

	var tex := ImageTexture.create_from_image(img)
	_pin_tex_cache[kind] = tex
	return tex


# ==============================================================================
# CARVED AGED-BRONZE & DARK-BASALT UI LAYOUT (0 StyleBoxFlat!)
# ==============================================================================

func _build_ui() -> void:
	for ch in get_children():
		ch.queue_free()
	var fnt := MesozoicUIStyle.get_pixel_font()

	var root := Control.new()
	root.name = "WorldMapUIRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var scrim := ColorRect.new()
	scrim.name = "MapModalScrim"
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.02, 0.025, 0.04, 0.84)
	root.add_child(scrim)

	var outer_margin := MarginContainer.new()
	outer_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	outer_margin.add_theme_constant_override("margin_left", 4)
	outer_margin.add_theme_constant_override("margin_right", 4)
	outer_margin.add_theme_constant_override("margin_top", 4)
	outer_margin.add_theme_constant_override("margin_bottom", 4)
	root.add_child(outer_margin)

	var frame := PanelContainer.new()
	frame.name = "ArchipelagoOuterFrame"
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 8.0, 6.0, 8.0, 6.0)
	)
	outer_margin.add_child(frame)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	frame.add_child(vbox)

	# --------------------------------------------------------------------------
	# 1. HEADER BAR: Title + 5-Island REGION JUMP Tabs [Q/E] + Zoom + Radar + Close
	# --------------------------------------------------------------------------
	var header := HBoxContainer.new()
	header.name = "ArchipelagoHeaderBar"
	header.add_theme_constant_override("separation", 3)
	vbox.add_child(header)

	var title_pill := PanelContainer.new()
	title_pill.name = "MapTitlePill"
	title_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	title_pill.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 2.0, 5.0, 2.0)
	)
	header.add_child(title_pill)

	var title_lbl := Label.new()
	title_lbl.text = "KINDLE ISLES"
	title_lbl.add_theme_font_override("font", fnt)
	title_lbl.add_theme_font_size_override("font_size", 5)
	title_lbl.add_theme_color_override("font_color", Color("#FFE27A"))
	title_pill.add_child(title_lbl)

	_region_btns.clear()
	var short_tabs := {
		"central_main_isle": "MAIN",
		"storm_crest_atoll": "NORTH",
		"cinder_crag_chain": "EAST",
		"fernhollow_cay": "SOUTH",
		"obsidian_reach": "WEST",
	}
	for rid in REGION_ORDER:
		var btn := _make_paleo_btn(str(short_tabs.get(rid, rid.to_upper())), fnt, 5, false)
		btn.name = "RegionTab_%s" % rid
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 15.0)
		btn.pressed.connect(jump_to_region.bind(rid, true, true))
		header.add_child(btn)
		_region_btns[rid] = btn

	_zoom_btn = _make_paleo_btn("5-ISLE [Z]", fnt, 5, false)
	_zoom_btn.name = "ZoomOverviewButton"
	_zoom_btn.custom_minimum_size = Vector2(46.0, 15.0)
	_zoom_btn.pressed.connect(toggle_overview_mode)
	header.add_child(_zoom_btn)

	_radar_filter_btn = _make_paleo_btn("RDR:ALL [T]", fnt, 5, false)
	_radar_filter_btn.name = "RoamerFilterButton"
	_radar_filter_btn.custom_minimum_size = Vector2(52.0, 15.0)
	_radar_filter_btn.pressed.connect(toggle_roamer_filter_mode)
	header.add_child(_radar_filter_btn)

	_close_btn = _make_paleo_btn("ESC", fnt, 5, true)
	_close_btn.name = "CloseMapButton"
	_close_btn.custom_minimum_size = Vector2(26.0, 15.0)
	_close_btn.pressed.connect(close_map)
	header.add_child(_close_btn)

	# --------------------------------------------------------------------------
	# 2. MAIN SPLIT: Left Expanded 5-Island Map Canvas | Right Carved-Bronze Tooltip Card
	# --------------------------------------------------------------------------
	var split := HBoxContainer.new()
	split.name = "ArchipelagoMainSplit"
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 4)
	vbox.add_child(split)

	var map_frame := PanelContainer.new()
	map_frame.name = "ArchipelagoMapFrame"
	map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map_frame.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 3.0, 3.0, 3.0, 3.0)
	)
	split.add_child(map_frame)

	# 5-Layer Clipped MapViewport -> MapCanvas (1280x960) Architecture:
	#   MapViewport (Control — clip_contents = true)
	#    └─ MapCanvas (Control — custom_minimum_size = 1280x960)
	#        ├─ IslandTexture (TextureRect — TEXTURE_FILTER_NEAREST)
	#        ├─ Layer_Towns (Control)        # Starter, Trial, Major Cities, Rest Houses
	#        ├─ Layer_Routes (Control)       # Routes 1–11 + Route Dex Gold Crowns
	#        ├─ Layer_Legendaries (Control)  # Static Shrines & Canon Domain Portals
	#        └─ Layer_Roamers (Control)      # Live Roamer Radar pings (Thundurus, Beasts, Fulguiraptor, etc.)
	map_viewport = Control.new()
	map_viewport.name = "MapViewport"
	map_viewport.clip_contents = true
	map_viewport.mouse_filter = Control.MOUSE_FILTER_STOP
	map_viewport.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_viewport.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_viewport.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map_frame.add_child(map_viewport)

	_ocean_backdrop = ColorRect.new()
	_ocean_backdrop.name = "OceanBackdrop"
	_ocean_backdrop.color = Color("#0D233A")
	_ocean_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ocean_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ocean_backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map_viewport.add_child(_ocean_backdrop)

	map_canvas = Control.new()
	map_canvas.name = "MapCanvas"
	map_canvas.custom_minimum_size = MAP_CANVAS_SIZE
	map_canvas.size = MAP_CANVAS_SIZE
	map_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map_viewport.add_child(map_canvas)

	map_base_texture = TextureRect.new()
	map_base_texture.name = "MapBaseTexture"
	map_base_texture.position = Vector2.ZERO
	map_base_texture.size = MAP_CANVAS_SIZE
	map_base_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_base_texture.stretch_mode = TextureRect.STRETCH_SCALE
	map_base_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_base_texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map_canvas.add_child(map_base_texture)

	island_texture = TextureRect.new()
	island_texture.name = "IslandTexture"
	island_texture.texture = _map_texture
	island_texture.position = Vector2.ZERO
	island_texture.size = MAP_CANVAS_SIZE
	island_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	island_texture.stretch_mode = TextureRect.STRETCH_SCALE
	island_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	island_texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	island_texture.draw.connect(_draw_island_routes_and_ferries)
	map_canvas.add_child(island_texture)
	_apply_map_base_texture(_custom_map_base_tex)

	layer_towns = Control.new()
	layer_towns.name = "Layer_Towns"
	layer_towns.position = Vector2.ZERO
	layer_towns.size = MAP_CANVAS_SIZE
	layer_towns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer_towns.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map_canvas.add_child(layer_towns)

	layer_routes = Control.new()
	layer_routes.name = "Layer_Routes"
	layer_routes.position = Vector2.ZERO
	layer_routes.size = MAP_CANVAS_SIZE
	layer_routes.visible = false # Default OFF at 1.0x; auto-shows when zoomed >= 1.5x or toggled via [2]
	layer_routes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer_routes.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map_canvas.add_child(layer_routes)

	layer_legendaries = Control.new()
	layer_legendaries.name = "Layer_Legendaries"
	layer_legendaries.position = Vector2.ZERO
	layer_legendaries.size = MAP_CANVAS_SIZE
	layer_legendaries.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer_legendaries.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map_canvas.add_child(layer_legendaries)

	layer_roamers = Control.new()
	layer_roamers.name = "Layer_Roamers"
	layer_roamers.position = Vector2.ZERO
	layer_roamers.size = MAP_CANVAS_SIZE
	layer_roamers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer_roamers.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map_canvas.add_child(layer_roamers)

	_canvas = _ArchipelagoCanvas.new()
	_canvas.name = "ArchipelagoCanvas"
	_canvas.owner_ui = self
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.clip_contents = true
	map_viewport.add_child(_canvas)

	# Right Carved-Bronze Location Tooltip & Encounter Inspector Card
	var side_panel := PanelContainer.new()
	side_panel.name = "ArchipelagoInspectorPanel"
	side_panel.custom_minimum_size = Vector2(128.0, 0.0)
	side_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	side_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 6.0, 5.0, 6.0, 5.0)
	)
	split.add_child(side_panel)

	var side_vb := VBoxContainer.new()
	side_vb.add_theme_constant_override("separation", 3)
	side_panel.add_child(side_vb)

	var badge_hb := HBoxContainer.new()
	badge_hb.add_theme_constant_override("separation", 3)
	side_vb.add_child(badge_hb)

	var reg_pill := PanelContainer.new()
	reg_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	reg_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 4.0, 1.0, 4.0, 1.0))
	badge_hb.add_child(reg_pill)

	_side_region_lbl = Label.new()
	_side_region_lbl.text = "MAIN ISLE"
	_side_region_lbl.add_theme_font_override("font", fnt)
	_side_region_lbl.add_theme_font_size_override("font_size", 4)
	_side_region_lbl.add_theme_color_override("font_color", Color("#F4A236"))
	reg_pill.add_child(_side_region_lbl)

	var cat_pill := PanelContainer.new()
	cat_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cat_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cat_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 4.0, 1.0, 4.0, 1.0))
	badge_hb.add_child(cat_pill)

	_side_cat_lbl = Label.new()
	_side_cat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_side_cat_lbl.text = "TOWN / HUB"
	_side_cat_lbl.add_theme_font_override("font", fnt)
	_side_cat_lbl.add_theme_font_size_override("font_size", 4)
	_side_cat_lbl.add_theme_color_override("font_color", Color("#D8C9AA"))
	cat_pill.add_child(_side_cat_lbl)

	_side_name_lbl = Label.new()
	_side_name_lbl.name = "InspectorNodeName"
	_side_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_side_name_lbl.add_theme_font_override("font", fnt)
	_side_name_lbl.add_theme_font_size_override("font_size", 6)
	_side_name_lbl.add_theme_color_override("font_color", Color("#FFE27A"))
	_side_name_lbl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	_side_name_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_side_name_lbl.add_theme_constant_override("shadow_offset_y", 1)
	side_vb.add_child(_side_name_lbl)

	_side_desc_lbl = RichTextLabel.new()
	_side_desc_lbl.name = "InspectorNodeDesc"
	_side_desc_lbl.bbcode_enabled = true
	_side_desc_lbl.fit_content = true
	_side_desc_lbl.scroll_active = false
	_side_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_side_desc_lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_side_desc_lbl.add_theme_font_override("normal_font", fnt)
	_side_desc_lbl.add_theme_font_override("bold_font", fnt)
	_side_desc_lbl.add_theme_font_size_override("normal_font_size", 4)
	_side_desc_lbl.add_theme_font_size_override("bold_font_size", 4)
	_side_desc_lbl.add_theme_color_override("default_color", Color("#E8E0D2"))
	_side_desc_lbl.add_theme_constant_override("line_separation", 1)
	side_vb.add_child(_side_desc_lbl)

	var side_scroll := ScrollContainer.new()
	side_scroll.name = "InspectorDetailScroll"
	side_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	side_scroll.clip_contents = true
	side_scroll.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	side_vb.add_child(side_scroll)

	_side_detail_box = VBoxContainer.new()
	_side_detail_box.name = "InspectorDetailBox"
	_side_detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side_detail_box.add_theme_constant_override("separation", 2)
	side_scroll.add_child(_side_detail_box)

	_side_travel_btn = _make_paleo_btn("[ENTER] FAST TRAVEL", fnt, 5, true)
	_side_travel_btn.name = "FastTravelActionButton"
	_side_travel_btn.custom_minimum_size = Vector2(0.0, 17.0)
	_side_travel_btn.pressed.connect(trigger_fast_travel)
	side_vb.add_child(_side_travel_btn)

	# --------------------------------------------------------------------------
	# 3. COMPACT BOTTOM LAYER TOGGLE & RESET TOOLBAR ([1] TOWNS · [2] ROUTES · [3] LEGENDS · [4] RADAR · RESET [0])
	# --------------------------------------------------------------------------
	var leg_panel := PanelContainer.new()
	leg_panel.name = "ArchipelagoLegendBar"
	leg_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	leg_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 2.0, 5.0, 2.0)
	)
	vbox.add_child(leg_panel)

	var leg_hb := HBoxContainer.new()
	leg_hb.name = "LayerToggleBar"
	leg_hb.add_theme_constant_override("separation", 3)
	leg_panel.add_child(leg_hb)

	_layer_towns_btn = _make_paleo_btn("[1] TOWNS", fnt, 4, false)
	_layer_towns_btn.name = "LayerToggleTownsBtn"
	_layer_towns_btn.custom_minimum_size = Vector2(44.0, 13.0)
	_layer_towns_btn.pressed.connect(toggle_layer.bind(layer_towns))
	leg_hb.add_child(_layer_towns_btn)

	_layer_routes_btn = _make_paleo_btn("[2] ROUTES", fnt, 4, false)
	_layer_routes_btn.name = "LayerToggleRoutesBtn"
	_layer_routes_btn.custom_minimum_size = Vector2(48.0, 13.0)
	_layer_routes_btn.pressed.connect(toggle_layer.bind(layer_routes))
	leg_hb.add_child(_layer_routes_btn)

	_layer_legends_btn = _make_paleo_btn("[3] LEGENDS", fnt, 4, false)
	_layer_legends_btn.name = "LayerToggleLegendsBtn"
	_layer_legends_btn.custom_minimum_size = Vector2(52.0, 13.0)
	_layer_legends_btn.pressed.connect(toggle_layer.bind(layer_legendaries))
	leg_hb.add_child(_layer_legends_btn)

	_layer_radar_btn = _make_paleo_btn("[4] RADAR", fnt, 4, false)
	_layer_radar_btn.name = "LayerToggleRadarBtn"
	_layer_radar_btn.custom_minimum_size = Vector2(44.0, 13.0)
	_layer_radar_btn.pressed.connect(toggle_layer.bind(layer_roamers))
	leg_hb.add_child(_layer_radar_btn)

	_reset_view_btn = _make_paleo_btn("RESET [0]", fnt, 4, false)
	_reset_view_btn.name = "ResetViewButton"
	_reset_view_btn.custom_minimum_size = Vector2(44.0, 13.0)
	_reset_view_btn.pressed.connect(reset_view)
	leg_hb.add_child(_reset_view_btn)

	_caught_filter_lbl = Label.new()
	_caught_filter_lbl.name = "FilterCaughtHintLabel"
	_caught_filter_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_caught_filter_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_caught_filter_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_caught_filter_lbl.text = "[+/-] ZOOM · [F] CAUGHT:ON"
	_caught_filter_lbl.add_theme_font_override("font", fnt)
	_caught_filter_lbl.add_theme_font_size_override("font_size", 4)
	_caught_filter_lbl.add_theme_color_override("font_color", Color("#2EC4B6"))
	leg_hb.add_child(_caught_filter_lbl)

	_refresh_layer_toggle_buttons()


func _style_layer_toggle_btn(btn: Button, active: bool, active_col: Color) -> void:
	if not is_instance_valid(btn):
		return
	var sb := MesozoicUIStyle.load_paleo_tech_stylebox(
		"plaque_amber_selected" if active else "recessed_slate_pill",
		4.0, 1.0, 4.0, 1.0
	)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_color_override("font_color", active_col if active else Color("#7A7368"))


func _refresh_layer_toggle_buttons() -> void:
	_style_layer_toggle_btn(_layer_towns_btn, is_layer_visible("towns"), Color("#FFF8D0"))
	_style_layer_toggle_btn(_layer_routes_btn, is_layer_visible("routes"), Color("#7BFFAE"))
	_style_layer_toggle_btn(_layer_legends_btn, is_layer_visible("legendaries"), Color("#FFE27A"))
	_style_layer_toggle_btn(_layer_radar_btn, is_layer_visible("roamers"), Color("#63E2FF"))
	if is_instance_valid(_reset_view_btn):
		var zoomed := (_zoom_index > 0 or _routes_user_override != 0)
		_reset_view_btn.add_theme_color_override("font_color", Color("#FFE87A") if zoomed else Color("#B8B0A0"))


func _refresh_legend_filter_hint() -> void:
	if is_instance_valid(_caught_filter_lbl):
		var st := "ON" if show_caught_legendaries else "HIDDEN"
		_caught_filter_lbl.text = "[+/-] ZOOM · [F] CAUGHT:%s" % st
		_caught_filter_lbl.add_theme_color_override("font_color", Color("#2EC4B6") if show_caught_legendaries else Color("#F4A236"))


func _make_paleo_btn(text: String, fnt: Font, font_sz: int, crimson: bool) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.add_theme_font_override("font", fnt)
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", Color("#FFF6E0") if crimson else Color("#F2EAD3"))
	btn.add_theme_color_override("font_hover_color", Color("#FFE87A"))
	btn.add_theme_color_override("font_focus_color", Color("#FFE87A"))
	btn.add_theme_color_override("font_disabled_color", Color("#746E64"))
	if crimson:
		btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 6.0, 2.0, 6.0, 2.0))
		btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 6.0, 2.0, 6.0, 2.0))
		btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 6.0, 2.0, 6.0, 2.0))
		btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 6.0, 2.0, 6.0, 2.0))
		btn.add_theme_stylebox_override("disabled", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 2.0, 6.0, 2.0))
	else:
		btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 5.0, 2.0, 5.0, 2.0))
		btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_hover", 5.0, 2.0, 5.0, 2.0))
		btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 5.0, 2.0, 5.0, 2.0))
		btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 5.0, 2.0, 5.0, 2.0))
	return btn


func _refresh_region_tabs() -> void:
	var active_rid := get_active_region_id()
	for rid in _region_btns.keys():
		var btn: Button = _region_btns[rid] as Button
		if not is_instance_valid(btn):
			continue
		var is_cur: bool = (str(rid) == active_rid)
		var sb := MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if is_cur else "plaque_slate_row", 4.0, 2.0, 4.0, 2.0)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_color_override("font_color", Color("#FFF8D0") if is_cur else Color("#D8C9AA"))


func _refresh_header_buttons() -> void:
	if is_instance_valid(_zoom_btn):
		var zf := get_zoom_factor()
		_zoom_btn.text = "5-ISLE [Z]" if _zoom_index == 0 else ("ZOOM %.1fx" % zf)
		_zoom_btn.add_theme_stylebox_override(
			"normal",
			MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if _zoom_index == 0 else "plaque_slate_row", 4.0, 2.0, 4.0, 2.0)
		)
	if is_instance_valid(_radar_filter_btn):
		var act_cnt := get_visible_roamers().size() + (1 if is_fulguiraptor_roaming_active() else 0)
		_radar_filter_btn.text = ("RDR:TRK" if roamer_filter_mode == "TRACKED" else "RDR:ALL") + (" (%d)" % act_cnt)
		_radar_filter_btn.add_theme_stylebox_override(
			"normal",
			MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if roamer_filter_mode == "TRACKED" else "plaque_slate_row", 4.0, 2.0, 4.0, 2.0)
		)


func _add_tooltip_badge(parent: Control, text: String, col: Color, style_name: String = "recessed_slate_pill") -> void:
	var fnt := MesozoicUIStyle.get_pixel_font()
	var pill := PanelContainer.new()
	pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var left_pad := 14.0 if style_name != "recessed_slate_pill" else 10.0
	var right_pad := 10.0 if style_name != "recessed_slate_pill" else 8.0
	pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox(style_name, left_pad, 4.0, right_pad, 4.0))
	parent.add_child(pill)
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_override("font", fnt)
	lbl.add_theme_font_size_override("font_size", 4)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	pill.add_child(lbl)


func _build_status_line(is_captured: bool) -> String:
	var has_charm := GameState != null and GameState.has_shiny_charm()
	if is_captured:
		return "STATUS: CAPTURED"
	if has_charm:
		return "STATUS: ACTIVE · SHINY CHARM BOOSTED"
	return "STATUS: ACTIVE"


func _add_world_encounter_summary_card(parent: Control) -> void:
	var fnt := MesozoicUIStyle.get_pixel_font()
	var all_static := get_static_original_legendary_markers(true)
	var active_static := 0
	var caught_static := 0
	for lm in all_static:
		if not bool(lm.get("is_unlocked", false)):
			continue
		if bool(lm.get("is_caught", false)):
			caught_static += 1
		else:
			active_static += 1
	var rift_cnt := get_active_chrono_rift_markers().size()

	var sum_card := PanelContainer.new()
	sum_card.name = "InspectorGlobalSummaryCard"
	sum_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sum_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 4.0, 6.0, 4.0))
	parent.add_child(sum_card)

	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 2)
	sum_card.add_child(svb)

	var hdr := Label.new()
	hdr.text = "KINDLE ISLES SCANNER"
	hdr.add_theme_font_override("font", fnt)
	hdr.add_theme_font_size_override("font_size", 4)
	hdr.add_theme_color_override("font_color", Color("#F4A236"))
	svb.add_child(hdr)

	var l1 := Label.new()
	l1.text = "STATIC LEGENDARIES: %d ACTIVE / %d CAUGHT" % [active_static, caught_static]
	l1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l1.add_theme_font_override("font", fnt)
	l1.add_theme_font_size_override("font_size", 4)
	l1.add_theme_color_override("font_color", Color("#FFF6C4"))
	svb.add_child(l1)

	var l2 := Label.new()
	l2.text = "CHRONO-RIFTS: %d ACTIVE ANOMALIES" % rift_cnt
	l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l2.add_theme_font_override("font", fnt)
	l2.add_theme_font_size_override("font_size", 4)
	l2.add_theme_color_override("font_color", Color("#63E2FF"))
	svb.add_child(l2)


func _get_story_and_homage_badges_for_node(nid: String) -> Array[Dictionary]:
	## Strictly shows quests/events ONLY AFTER the player has talked to the quest-giver NPC
	## or triggered/entered the mission location (zero premature spoilers!).
	var badges: Array[Dictionary] = []
	if GameState == null:
		return badges
	for tq in GameState.get_triggered_map_quests_for_zone(nid):
		badges.append({
			"text": "★ QUEST: %s" % str(tq.get("title", "ACTIVE MISSION")),
			"col": Color("#FFE27A"),
			"style": "plaque_amber_selected",
		})
	match nid:
		"basalt_haven":
			var s_act := OperationSynapseManager.get_current_act()
			if s_act >= 1:
				if not OperationSynapseManager.is_swarmlord_resolved():
					badges.append({ "text": "OPERATION SYNAPSE: STAGE %d/4 · SWARM %d/10" % [s_act, OperationSynapseManager.get_registered_swarm_count()], "col": Color("#E0AAFF"), "style": "recessed_slate_pill" })
				else:
					badges.append({ "text": "OPERATION SYNAPSE: SWARMLORD RESOLVED ✓", "col": Color("#7BFFAE"), "style": "recessed_slate_pill" })
		"basalt_haven_outpost":
			if GameState.is_zone_visited("basalt_haven_outpost"):
				var trials_n := GameState.cleared_apex_trials.size()
				badges.append({ "text": "PERSONAL HEARTH CABIN · %d TRIAL CRESTS" % trials_n, "col": Color("#FFE27A"), "style": "recessed_slate_pill" })
		"route_1_triassic_basin":
			var chonk_triggered: bool = (
				GameState.sleeping_snorlax_resolved
				or GameState.has_amber_flute
				or (MissionManager != null and (
					bool(MissionManager.is_mission_active(MissionManager.MISSION_WAKE_CHONK))
					or bool(MissionManager.is_mission_ready(MissionManager.MISSION_WAKE_CHONK))
				))
			)
			if chonk_triggered:
				if GameState.sleeping_snorlax_resolved:
					badges.append({ "text": "CHONK 2.0 ROADBLOCK CLEARED ✓", "col": Color("#2EC4B6"), "style": "recessed_slate_pill" })
				elif GameState.has_amber_flute:
					badges.append({ "text": "AMBER FLUTE READY — ROUTE 1 EASTERN BRIDGE", "col": Color("#FFE27A"), "style": "plaque_amber_selected" })
				else:
					badges.append({ "text": "SLEEPING CHONK 2.0 — FIND AMBER FLUTE (NW SHRINE)", "col": Color("#8CEEFF"), "style": "recessed_slate_pill" })
		"sparkcrag", "obsidian_syndicate_hq":
			var s_step := SyndicateStoryDirector.get_step() if SyndicateStoryDirector != null else 0
			if GameState.is_zone_visited("obsidian_syndicate_hq") or s_step >= 1:
				var exec_nm := "CHIEF ENGINEER BRIGGS" if s_step >= 4 else ("ENGINEER WATTS" if s_step >= 2 else "EXCAVATOR DOT")
				var hq_done := bool(GameState.get_flag("syndicate_hq_exec_cleared", false))
				badges.append({
					"text": "SOCIETY HQ DAIS: %s%s" % [exec_nm, " [CLEARED ✓]" if hq_done else " [ACTIVE]"],
					"col": Color("#7BFFAE") if hq_done else Color("#FF9470"),
					"style": "recessed_slate_pill" if hq_done else "plaque_amber_selected",
				})
		"tideglass_cove":
			if GameState.red_gyarados_resolved:
				badges.append({ "text": "LAGOON MYSTERY: RESOLVED ✓", "col": Color("#2EC4B6"), "style": "recessed_slate_pill" })
			elif bool(GameState.get_flag("red_gyarados_spotted", false)):
				badges.append({ "text": "LAGOON RUMOR: CHURNING CRIMSON WAVES", "col": Color("#FF8888"), "style": "plaque_amber_selected" })
			if GameState.alder_cottage_defeated or bool(GameState.get_flag("alder_cottage_visited", false)):
				badges.append({
					"text": "SEASIDE COTTAGE: %s" % ("REMATCH READY ✓" if GameState.alder_cottage_defeated else "MYSTERIOUS VISITOR INSIDE"),
					"col": Color("#7BFFAE") if GameState.alder_cottage_defeated else Color("#FFE27A"),
					"style": "recessed_slate_pill",
				})
		"kindle_museum":
			if GameState.volo_sanctum_defeated or bool(GameState.get_flag("volo_met", false)):
				badges.append({
					"text": "EAST WING: %s" % ("SCHOLAR REMATCH ✓" if GameState.volo_sanctum_defeated else "LONE SCHOLAR AT THE PLATES"),
					"col": Color("#7BFFAE") if GameState.volo_sanctum_defeated else Color("#E0AAFF"),
					"style": "recessed_slate_pill" if GameState.volo_sanctum_defeated else "plaque_amber_selected",
				})
			if GameState.is_zone_visited("kindle_museum"):
				badges.append({ "text": "ANTIQUARIAN: ORBS, PLATES & FORM RELICS", "col": Color("#FFE27A"), "style": "recessed_slate_pill" })
		"amber_preserve_sanctuary":
			if GameState.is_zone_visited("amber_preserve_sanctuary"):
				badges.append({
					"text": "SANCTUARY CLEARING: %s" % ("GUARDIAN RESOLVED ✓" if GameState.shiny_haxorus_resolved else "RARE PRESENCE IN INNER CLEARING"),
					"col": Color("#2EC4B6") if GameState.shiny_haxorus_resolved else Color("#FFE27A"),
					"style": "recessed_slate_pill" if GameState.shiny_haxorus_resolved else "plaque_amber_selected",
				})
		"obsidian_ossuary":
			var ea_step := SideStoryManager.get_step("echoes_of_the_accord") if SideStoryManager != null else 0
			if ea_step >= 1 or bool(GameState.get_flag("orin_echoes_accord_dispatched", false)):
				badges.append({ "text": "ARCHWAY: 154 CANON DOMAINS", "col": Color("#C77DFF"), "style": "recessed_slate_pill" })
			var ultra_done := bool(GameState.get_flag("ultra_necrozma_defeated", false))
			if ultra_done or ea_step >= 1:
				badges.append({
					"text": "MEGALO: %s" % ("NECROZMA + PRISMS ✓" if ultra_done else "ULTRA NECROZMA (LV.85)"),
					"col": Color("#7BFFAE") if ultra_done else Color("#FFE27A"),
					"style": "recessed_slate_pill" if ultra_done else "plaque_amber_selected",
				})
			var cairn_triggered: bool = (
				GameState.spiritomb_cairn_resolved
				or GameState.has_odd_keystone
				or (MissionManager != null and (
					bool(MissionManager.is_mission_active(MissionManager.MISSION_SPIRITOMB_CAIRN))
					or bool(MissionManager.is_mission_ready(MissionManager.MISSION_SPIRITOMB_CAIRN))
				))
			)
			if cairn_triggered:
				if GameState.spiritomb_cairn_resolved:
					badges.append({ "text": "CAIRN: SPIRITOMB RESOLVED ✓", "col": Color("#2EC4B6"), "style": "recessed_slate_pill" })
				else:
					badges.append({ "text": "CAIRN: %s" % ("KEYSTONE READY!" if GameState.has_odd_keystone else "NEEDS ODD KEYSTONE"), "col": Color("#8CEEFF"), "style": "recessed_slate_pill" })
		"worldhearth_observatory":
			var fs_step := SideStoryManager.get_step("fractured_sky") if SideStoryManager != null else 0
			if fs_step >= 1:
				badges.append({
					"text": "THE FRACTURED SKY: %s" % ("COMPLETE ✓ (FREE ULTRA RIFT)" if fs_step >= 4 else "STAGE %d/4 ACTIVE" % fs_step),
					"col": Color("#7BFFAE") if fs_step >= 4 else Color("#8CEEFF"),
					"style": "recessed_slate_pill",
				})
		"epoch_citadel_hub":
			if GameState.is_zone_visited("epoch_citadel_hub"):
				var c_done := 4 if GameState.all_councilors_cleared() else GameState.citadel_cleared_councilors.size()
				badges.append({ "text": "EPOCH COUNCIL: %d/4 · STORM-GLASS LIFT" % c_done, "col": Color("#FFE27A"), "style": "recessed_slate_pill" })
		"worldhearth_caldera":
			if GameState.is_zone_visited("worldhearth_caldera") or GameState.rift_capacitor_shattered:
				badges.append({
					"text": "GRAND SYNCHRONIZER: %s" % ("SHATTERED ✓ (SKY BREACH OPEN)" if GameState.rift_capacitor_shattered else "SOCIETY CALDERA CORE"),
					"col": Color("#7BFFAE") if GameState.rift_capacitor_shattered else Color("#FF9470"),
					"style": "recessed_slate_pill",
				})
		"cynthia_villa", "superboss_red", "superboss_ash", "superboss_steven", "superboss_n", "superboss_blue", "superboss_lance":
			var sb_meta := EXTRA_ZONE_NODES.get(nid, {}) as Dictionary
			var sb_key := str(sb_meta.get("superboss_key", "cynthia"))
			var sb_rec: Variant = GameState.defeated_superbosses.get(sb_key, null)
			var sb_done := (sb_rec is Dictionary and bool((sb_rec as Dictionary).get("first_cleared", false))) or GameState.is_trainer_defeated("superboss_" + sb_key)
			var sb_data := SuperbossTrainerData.load_from_json(sb_key)
			var sb_nm := sb_data.display_name.to_upper() if sb_data != null else sb_key.to_upper()
			badges.append({
				"text": "SUPERBOSS: %s %s" % [sb_nm, "[DEFEATED ✓]" if sb_done else "(APEX CHALLENGE)"],
				"col": Color("#7BFFAE") if sb_done else Color("#FFD166"),
				"style": "recessed_slate_pill",
			})
		"basalt_chasm_chrono_rift":
			var s_act2 := OperationSynapseManager.get_current_act()
			if s_act2 >= 1:
				var sp_n := OperationSynapseManager.get_severed_spires().size()
				var sw_n := OperationSynapseManager.get_registered_swarm_count()
				if OperationSynapseManager.is_swarmlord_resolved():
					badges.append({ "text": "RETURN TO BASALT HAVEN LAB" if not OperationSynapseManager.has_hive_mind_master_emblem() else "RIFT STABLE · %d ECHOES LEFT" % OperationSynapseManager.get_mythic_rift_echoes(false).size(), "col": Color("#7BFFAE"), "style": "plaque_amber_selected" })
				elif OperationSynapseManager.can_enter_chrono_rift():
					badges.append({ "text": "DAMPENER ACTIVE · SPIRES %d/3 · SWARMLORD LV.85" % sp_n, "col": Color("#E0AAFF"), "style": "plaque_amber_selected" })
				else:
					badges.append({ "text": "OPERATION SYNAPSE (STAGE %d/4) · SWARM %d/10" % [s_act2, sw_n], "col": Color("#FF9470"), "style": "recessed_slate_pill" })
	return badges


func _refresh_sidebar() -> void:
	if not is_instance_valid(_side_detail_box):
		return
	for ch in _side_detail_box.get_children():
		ch.queue_free()
	var fnt := MesozoicUIStyle.get_pixel_font()
	var has_charm := GameState != null and GameState.has_shiny_charm()

	# 1. Live Roaming Fulguiraptor Storm-Pin Tooltip View
	if selected_fulguiraptor and is_fulguiraptor_roaming_active():
		var rid := get_fulguiraptor_route_id()
		var r_info := OverworldManager.get_roamer_route_graph().get(rid, {}) as Dictionary
		var reg_info := OverworldManager.get_region_info(str(r_info.get("region_id", "central_main_isle")))
		var same_zone := is_player_in_fulguiraptor_zone()
		_side_region_lbl.text = str(reg_info.get("short_name", "MAIN ISLE"))
		_side_region_lbl.add_theme_color_override("font_color", Color("#FFD166"))
		_side_cat_lbl.text = "ROAMING TRACKER"
		_side_name_lbl.text = str(r_info.get("display_name", rid)).to_upper()
		_side_desc_lbl.text = "ENCOUNTER: ROAMING FULGUIRAPTOR"

		if same_zone:
			_add_tooltip_badge(_side_detail_box, "SIGNAL DETECTED — SAME ZONE!", Color("#FFF6E8"), "btn_crimson_bronze")
		else:
			_add_tooltip_badge(_side_detail_box, "STORM-PIN ACTIVE · SHIFTS ON ZONE CHANGE", Color("#63E2FF"), "recessed_slate_pill")

		_add_tooltip_badge(
			_side_detail_box,
			_build_status_line(false),
			Color("#FFF8D4") if has_charm else Color("#7BFFAE"),
			"plaque_amber_selected" if has_charm else "recessed_slate_pill"
		)
		_add_world_encounter_summary_card(_side_detail_box)
		_side_travel_btn.disabled = true
		_side_travel_btn.text = "TRACK ON ROUTE"
		return

	# 2. Chrono-Rift Portal Tooltip View
	if not selected_rift_id.is_empty():
		var found_rift: Dictionary = {}
		for rf in get_active_chrono_rift_markers():
			if str(rf.get("rift_id", "")) == selected_rift_id:
				found_rift = rf
				break
		if not found_rift.is_empty():
			var bonus_rolls: int = int(found_rift.get("bonus_shiny_rolls", 1))
			_side_region_lbl.text = "CHRONO-RIFT"
			_side_region_lbl.add_theme_color_override("font_color", Color("#C77DFF"))
			_side_cat_lbl.text = "DAILY SURGE" if bool(found_rift.get("is_daily_rift", false)) else "RIFT PORTAL"
			_side_name_lbl.text = str(found_rift.get("display_name", "Chrono-Rift")).to_upper()
			_side_desc_lbl.text = "ENCOUNTER: CHRONO-RIFT ANOMALY — %s" % str(found_rift.get("portal_title", "Rift Portal"))

			if bonus_rolls > 0:
				_add_tooltip_badge(_side_detail_box, "RARE TEMPORAL DISTORTION", Color("#63E2FF"), "plaque_amber_selected")
			_add_tooltip_badge(_side_detail_box, str(found_rift.get("species_hint", "Dimensional Distortion")), Color("#E8D4FF"), "recessed_slate_pill")
			_add_tooltip_badge(
				_side_detail_box,
				_build_status_line(false),
				Color("#FFE27A") if has_charm else Color("#7BFFAE"),
				"recessed_slate_pill"
			)
			var rz := str(found_rift.get("resolved_zone_id", ""))
			var can_ft_r := OverworldManager.can_fast_travel_to_node(rz)
			_side_travel_btn.disabled = not can_ft_r
			_side_travel_btn.text = "[ENTER] FAST TRAVEL" if can_ft_r else "TRAVEL TO ROUTE"
			if can_ft_r:
				selected_node_id = rz
			return

	# 2b. Operation Synapse — Mythic Rift Echo Inspector View (direct boss encounter launch!)
	if not selected_mythic_echo_id.is_empty():
		var found_me: Dictionary = {}
		for me in get_active_mythic_echo_markers():
			if str(me.get("echo_id", "")).to_lower() == selected_mythic_echo_id:
				found_me = me
				break
		if not found_me.is_empty():
			var me_done := bool(found_me.get("is_resolved", false))
			_side_region_lbl.text = "OPERATION SYNAPSE"
			_side_region_lbl.add_theme_color_override("font_color", Color("#FFD166"))
			_side_cat_lbl.text = "MYTHIC RIFT ECHO"
			_side_name_lbl.text = "#%03d %s LV.%d" % [
				int(found_me.get("dex_id", 103)),
				str(found_me.get("display_name", selected_mythic_echo_id)).to_upper(),
				int(found_me.get("level", 90)),
			]
			_side_desc_lbl.text = "%s — An echoing anomaly trembles beyond the temporal veil..." % str(found_me.get("location_name", "Chrono-Rift Echo"))
			_add_tooltip_badge(
				_side_detail_box,
				"STATUS: %s" % ("RESOLVED (REMATCH READY)" if me_done else "ACTIVE APEX HUNT"),
				Color("#2EC4B6") if me_done else Color("#FFE27A"),
				"plaque_amber_selected" if not me_done else "recessed_slate_pill"
			)
			_add_tooltip_badge(_side_detail_box, "RARE TEMPORAL RESONANCE", Color("#E0AAFF"), "recessed_slate_pill")
			_side_travel_btn.disabled = false
			_side_travel_btn.text = "[ENTER] CHALLENGE ECHO"
			return

	# 2c. Operation Synapse — Pulsing Violet Anomaly Zone Inspector View (+ Direct Basalt Chasm Rift Entry!)
	if not selected_synapse_zone_id.is_empty():
		var found_az: Dictionary = {}
		for az in get_active_synapse_anomaly_markers():
			if str(az.get("zone_id", "")).to_lower() == selected_synapse_zone_id:
				found_az = az
				break
		if not found_az.is_empty():
			var rem_az := int(found_az.get("remaining_uncaught", 0))
			var tot_az := int(found_az.get("total_species", 0))
			var pool_names: Array[String] = []
			for sp_v in (found_az.get("species_pool", []) as Array):
				pool_names.append(str(sp_v).replace("_", " ").capitalize())
			_side_region_lbl.text = "OPERATION SYNAPSE"
			_side_region_lbl.add_theme_color_override("font_color", Color("#E0AAFF"))
			_side_cat_lbl.text = "SYNAPSE ANOMALY"
			_side_name_lbl.text = str(found_az.get("display_name", selected_synapse_zone_id)).to_upper()
			_side_desc_lbl.text = "Swarm Bio-Forms prowling tall grass (%s): %s." % [
				str(found_az.get("danger_level", "Lv. 70+")),
				", ".join(PackedStringArray(pool_names)),
			]
			_add_tooltip_badge(
				_side_detail_box,
				"UNCAUGHT BIO-FORMS: %d / %d" % [rem_az, tot_az],
				Color("#FFE27A") if rem_az > 0 else Color("#7BFFAE"),
				"plaque_amber_selected"
			)
			var can_rift := (selected_synapse_zone_id == "basalt_chasm") and OperationSynapseManager.can_enter_chrono_rift()
			if selected_synapse_zone_id == "basalt_chasm":
				if can_rift:
					_add_tooltip_badge(_side_detail_box, "SYNAPSE DAMPENER READY · RIFT OPEN!", Color("#7BFFAE"), "recessed_slate_pill")
					_side_travel_btn.disabled = false
					_side_travel_btn.text = "[ENTER] BASALT CHASM RIFT"
				else:
					_add_tooltip_badge(_side_detail_box, "NEEDS SYNAPSE DAMPENER (10 SWARM DEX)", Color("#FF9470"), "recessed_slate_pill")
					var mk_b := str(found_az.get("map_zone_key", "basalt_haven"))
					var can_ft_b := OverworldManager.can_fast_travel_to_node(mk_b)
					_side_travel_btn.disabled = not can_ft_b
					_side_travel_btn.text = "[ENTER] FAST TRAVEL" if can_ft_b else "UNDISCOVERED"
			else:
				var mk_z := str(found_az.get("map_zone_key", selected_node_id))
				var resolved_mk := str((EXTRA_ZONE_NODES.get(mk_z, {}) as Dictionary).get("fast_travel_host", mk_z))
				var can_ft_az := OverworldManager.can_fast_travel_to_node(resolved_mk)
				_side_travel_btn.disabled = not can_ft_az
				_side_travel_btn.text = "[ENTER] FAST TRAVEL" if can_ft_az else "UNDISCOVERED"
			return

	# 3. General Roamer Radar selection view
	if not selected_roamer_route_id.is_empty() and RoamingLegendaryManager != null:
		var r_list := RoamingLegendaryManager.get_roamers_on_route(selected_roamer_route_id)
		var r_info := OverworldManager.get_roamer_route_graph().get(selected_roamer_route_id, {}) as Dictionary
		var reg_info := OverworldManager.get_region_info(str(r_info.get("region_id", "central_main_isle")))
		_side_region_lbl.text = str(reg_info.get("short_name", "ARCHIPELAGO"))
		_side_cat_lbl.text = "ROAMER RADAR"
		_side_name_lbl.text = str(r_info.get("display_name", selected_roamer_route_id)).to_upper()
		_side_desc_lbl.text = "%d active legendary signal(s) detected on patrol." % r_list.size()
		for r in r_list:
			var sp := str(r.get("species_id", ""))
			var card := PanelContainer.new()
			card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 11.0, 3.0, 8.0, 3.0))
			_side_detail_box.add_child(card)
			var cvb := VBoxContainer.new()
			cvb.add_theme_constant_override("separation", 1)
			card.add_child(cvb)
			var rl := Label.new()
			var move_tag := "SEA/SKY" if RoamingLegendaryManager.is_cross_island_roamer(sp) else "LAND/BRIDGE"
			rl.text = "%s LV.%d [%s]" % [str(r.get("display_name", sp)).to_upper(), int(r.get("level", 50)), move_tag]
			rl.add_theme_font_override("font", fnt)
			rl.add_theme_font_size_override("font_size", 4)
			rl.add_theme_color_override("font_color", Color("#FFF6D0"))
			cvb.add_child(rl)
			var hp_l := Label.new()
			hp_l.text = "HP %d/%d" % [int(r.get("current_hp", 100)), int(r.get("max_hp", 100))]
			hp_l.add_theme_font_override("font", fnt)
			hp_l.add_theme_font_size_override("font_size", 4)
			hp_l.add_theme_color_override("font_color", Color("#9AE6FF"))
			cvb.add_child(hp_l)
		if has_charm:
			_add_tooltip_badge(_side_detail_box, "SHINY CHARM BOOSTED", Color("#FFE27A"), "recessed_slate_pill")
		_side_travel_btn.disabled = true
		_side_travel_btn.text = "SELECT LANDING PIN"
		return

	# 4. Standard Map Node Tooltip View (+ Routes 1-11, Major POIs, Static Legendaries & Chrono-Rifts!)
	var node := get_display_node(selected_node_id)
	if node.is_empty():
		return
	var reg_id := str(node.get("region_id", "central_main_isle"))
	var reg_info := OverworldManager.get_region_info(reg_id)
	var cat := str(node.get("pin_category", "town_hub"))
	var host_ft_id := str(node.get("fast_travel_host", selected_node_id))
	var discovered := OverworldManager.is_node_discovered(host_ft_id)

	_side_region_lbl.text = str(reg_info.get("short_name", "MAIN ISLE"))
	_side_region_lbl.add_theme_color_override("font_color", Color.from_string(str(reg_info.get("accent_color", "#F4A236")), Color("#F4A236")))
	match cat:
		"triple_boss_shrine":
			_side_cat_lbl.text = "3-HEAD SHRINE"
		"rift_facility":
			_side_cat_lbl.text = "RIFT FACILITY"
		"ferry_dock":
			_side_cat_lbl.text = "FERRY DOCK"
		"route_trail":
			_side_cat_lbl.text = "ROUTE"
		"poi_landmark":
			_side_cat_lbl.text = "LANDMARK"
		"superboss_champion":
			_side_cat_lbl.text = "SUPERBOSS CHAMPION"
		_:
			_side_cat_lbl.text = "TOWN / HUB"

	_side_name_lbl.text = str(node.get("display_name", selected_node_id)).to_upper()
	var comp := _get_route_completion(selected_node_id)
	var dex_line := ""
	if int(comp["total"]) > 0:
		dex_line = "\nRoute Dex: %d/%d%s" % [
			int(comp["caught"]), int(comp["total"]),
			" [color=#FFE14D]★ COMPLETE[/color]" if bool(comp["complete"]) else ""
		]
	_side_desc_lbl.text = str(node.get("description", "")) + dex_line

	# Active Encounters Card: Static Original Legendaries + Chrono-Rifts + Fulguiraptor Same-Zone Alert!
	var node_legs := get_static_legendaries_for_node(selected_node_id, false)
	var node_rifts := get_chrono_rifts_for_zone(selected_node_id)
	var node_synapse := get_synapse_anomalies_for_zone(selected_node_id)
	var node_echoes := get_mythic_echoes_for_zone(selected_node_id)
	var fulg_here := is_fulguiraptor_roaming_active() and (get_fulguiraptor_route_id() == selected_node_id)
	var player_fulg_same := is_player_in_fulguiraptor_zone() and (
		str(GameState.current_zone_id).to_lower() == selected_node_id
		or fulg_here
	)

	if not node_legs.is_empty() or not node_rifts.is_empty() or not node_synapse.is_empty() or not node_echoes.is_empty() or fulg_here or player_fulg_same:
		var enc_card := PanelContainer.new()
		enc_card.name = "InspectorActiveEncountersCard"
		enc_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		enc_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 11.0, 3.0, 8.0, 3.0))
		_side_detail_box.add_child(enc_card)
		var evb := VBoxContainer.new()
		evb.add_theme_constant_override("separation", 2)
		enc_card.add_child(evb)

		for lm in node_legs:
			var caught := bool(lm.get("is_caught", false))
			var ll := Label.new()
			ll.text = "LEGENDARY: %s [%s]" % [str(lm["display_name"]).to_upper(), "CAPTURED" if caught else "ACTIVE"]
			ll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ll.add_theme_font_override("font", fnt)
			ll.add_theme_font_size_override("font_size", 4)
			ll.add_theme_color_override("font_color", Color("#2EC4B6") if caught else Color("#FFF6C4"))
			evb.add_child(ll)

		for rf in node_rifts:
			var rl := Label.new()
			rl.text = "CHRONO-RIFT: %s" % str(rf.get("portal_title", "Rift Anomaly")).to_upper()
			rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rl.add_theme_font_override("font", fnt)
			rl.add_theme_font_size_override("font_size", 4)
			rl.add_theme_color_override("font_color", Color("#63E2FF"))
			evb.add_child(rl)

		for sz in node_synapse:
			var sl := Label.new()
			sl.text = "SYNAPSE ANOMALY (%s): %d/%d UNCAUGHT BIO-FORMS" % [
				str(sz.get("danger_level", "Lv. 70+")).to_upper(),
				int(sz.get("remaining_uncaught", 0)),
				int(sz.get("total_species", 0)),
			]
			sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sl.add_theme_font_override("font", fnt)
			sl.add_theme_font_size_override("font_size", 4)
			sl.add_theme_color_override("font_color", Color("#E0AAFF"))
			evb.add_child(sl)

		for me in node_echoes:
			var ml := Label.new()
			ml.text = "MYTHIC RIFT ECHO: #%03d %s (LV. %d) · %s" % [
				int(me.get("dex_id", 103)),
				str(me.get("display_name", "")).to_upper(),
				int(me.get("level", 90)),
				str(me.get("location_name", "")).to_upper(),
			]
			ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ml.add_theme_font_override("font", fnt)
			ml.add_theme_font_size_override("font_size", 4)
			ml.add_theme_color_override("font_color", Color("#FFD166"))
			evb.add_child(ml)

		if fulg_here or player_fulg_same:
			var fl := Label.new()
			fl.text = "SIGNAL DETECTED — SAME ZONE!" if is_player_in_fulguiraptor_zone() else "ROAMING FULGUIRAPTOR ACTIVE"
			fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			fl.add_theme_font_override("font", fnt)
			fl.add_theme_font_size_override("font_size", 4)
			fl.add_theme_color_override("font_color", Color("#FF6B78") if is_player_in_fulguiraptor_zone() else Color("#FFD166"))
			evb.add_child(fl)

		var any_active := (not node_rifts.is_empty()) or fulg_here
		for lm in node_legs:
			if not bool(lm.get("is_caught", false)):
				any_active = true
		var st_l := Label.new()
		st_l.text = _build_status_line(not any_active)
		st_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		st_l.add_theme_font_override("font", fnt)
		st_l.add_theme_font_size_override("font_size", 4)
		st_l.add_theme_color_override("font_color", Color("#FFE27A") if has_charm else (Color("#7BFFAE") if any_active else Color("#2EC4B6")))
		evb.add_child(st_l)

	# Contextual card by pin category
	if cat == "triple_boss_shrine":
		var bid := str(node.get("boss_id", "")).strip_edges().to_lower()
		var rec := GameState.get_triple_boss_record(bid) if GameState != null else {}
		var cleared := bool(rec.get("cleared", false))
		var scard := PanelContainer.new()
		scard.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		scard.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if cleared else "recessed_slate_pill", 11.0 if cleared else 6.0, 3.0, 8.0 if cleared else 6.0, 3.0))
		_side_detail_box.add_child(scard)
		var svb := VBoxContainer.new()
		svb.add_theme_constant_override("separation", 1)
		scard.add_child(svb)
		var sl1 := Label.new()
		sl1.text = "✓ ACCORD SEAL EARNED" if cleared else "☆ SEAL UNCLAIMED"
		sl1.add_theme_font_override("font", fnt)
		sl1.add_theme_font_size_override("font_size", 4)
		sl1.add_theme_color_override("font_color", Color("#7BFFAE") if cleared else Color("#FFE066"))
		svb.add_child(sl1)
		var sl2 := Label.new()
		var best_t := float(rec.get("best_clear_time_sec", -1.0))
		sl2.text = ("BEST: %s" % GameState.format_clear_time_mmss(best_t)) if cleared else "DEFEAT 3-HEAD BOSS"
		sl2.add_theme_font_override("font", fnt)
		sl2.add_theme_font_size_override("font_size", 4)
		sl2.add_theme_color_override("font_color", Color("#FFF6E0"))
		svb.add_child(sl2)
	elif cat == "ferry_dock":
		var dests := OverworldManager.get_ferry_destinations(selected_node_id)
		var f_hdr := Label.new()
		f_hdr.text = "FERRY CHARTERS:"
		f_hdr.add_theme_font_override("font", fnt)
		f_hdr.add_theme_font_size_override("font_size", 4)
		f_hdr.add_theme_color_override("font_color", Color("#63E2FF"))
		_side_detail_box.add_child(f_hdr)
		for d in dests:
			var did := str(d.get("node_id", ""))
			var fb := _make_paleo_btn("SAIL -> " + str(d.get("short_label", did)), fnt, 4, false)
			fb.custom_minimum_size = Vector2(0.0, 14.0)
			fb.pressed.connect(trigger_ferry_sail.bind(did))
			_side_detail_box.add_child(fb)
	else:
		var info_p := PanelContainer.new()
		info_p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		info_p.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 3.0, 5.0, 3.0))
		_side_detail_box.add_child(info_p)
		var ivb := VBoxContainer.new()
		ivb.add_theme_constant_override("separation", 1)
		info_p.add_child(ivb)
		var il1 := Label.new()
		il1.text = "ERA: %s · %s" % [str(node.get("era", "Triassic")).to_upper(), "DISCOVERED" if discovered else "LOCKED"]
		il1.add_theme_font_override("font", fnt)
		il1.add_theme_font_size_override("font_size", 4)
		il1.add_theme_color_override("font_color", Color("#FFD872"))
		ivb.add_child(il1)
		if has_charm and node_legs.is_empty() and node_rifts.is_empty():
			var ch_l := Label.new()
			ch_l.text = "✦ SHINY CHARM BOOSTED"
			ch_l.add_theme_font_override("font", fnt)
			ch_l.add_theme_font_size_override("font_size", 4)
			ch_l.add_theme_color_override("font_color", Color("#FFE27A"))
			ivb.add_child(ch_l)

	# Compact Global Telemetry summary (ONLY shown once Fulguiraptor or Chrono-Rifts have actually awakened!)
	var fulg_on := is_fulguiraptor_roaming_active()
	var rift_cnt := get_active_chrono_rift_markers().size()
	if cat != "ferry_dock" and (fulg_on or rift_cnt > 0):
		var links_card := PanelContainer.new()
		links_card.name = "InspectorTelemetryCard"
		links_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		links_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 3.0, 5.0, 3.0))
		_side_detail_box.add_child(links_card)

		var lvb := VBoxContainer.new()
		lvb.add_theme_constant_override("separation", 1)
		links_card.add_child(lvb)

		var tel_lines: PackedStringArray = PackedStringArray()
		if fulg_on:
			var f_tag := "SAME ZONE!" if is_player_in_fulguiraptor_zone() else get_fulguiraptor_route_id().to_upper().replace("_", " ")
			tel_lines.append("FULGUIRAPTOR: %s" % f_tag)
		if rift_cnt > 0:
			tel_lines.append("CHRONO-RIFTS: %d ACTIVE" % rift_cnt)
		var stat_l := Label.new()
		stat_l.text = "\n".join(tel_lines)
		stat_l.add_theme_font_override("font", fnt)
		stat_l.add_theme_font_size_override("font_size", 4)
		stat_l.add_theme_color_override("font_color", Color("#FF6B78") if is_player_in_fulguiraptor_zone() else Color("#E6C68C"))
		stat_l.add_theme_constant_override("line_spacing", 1)
		lvb.add_child(stat_l)

	# Contextual Story, Homage & Post-Game Activity Card (compact single 9-slice frame, 0 StyleBoxFlat!)
	var story_badges := _get_story_and_homage_badges_for_node(selected_node_id)
	if not story_badges.is_empty():
		var has_highlight := false
		for hb_chk in story_badges:
			if str(hb_chk.get("style", "")) == "plaque_amber_selected":
				has_highlight = true
				break
		var st_card := PanelContainer.new()
		st_card.name = "InspectorStoryCard"
		st_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		st_card.add_theme_stylebox_override(
			"panel",
			MesozoicUIStyle.load_paleo_tech_stylebox(
				"plaque_amber_selected" if has_highlight else "recessed_slate_pill",
				10.0 if has_highlight else 6.0, 4.0, 8.0 if has_highlight else 6.0, 4.0
			)
		)
		_side_detail_box.add_child(st_card)
		var st_vb := VBoxContainer.new()
		st_vb.add_theme_constant_override("separation", 1)
		st_card.add_child(st_vb)
		for hb in story_badges:
			var hl := Label.new()
			hl.text = str(hb.get("text", ""))
			hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hl.add_theme_font_override("font", fnt)
			hl.add_theme_font_size_override("font_size", 4)
			hl.add_theme_color_override("font_color", hb.get("col", Color("#FFE27A")) as Color)
			hl.add_theme_constant_override("line_spacing", 0)
			st_vb.add_child(hl)

	# Direct Basalt Chasm Chrono-Rift shortcut when inspecting Basalt Haven or Basalt Chasm Rift with Synapse Dampener
	if (selected_node_id == "basalt_haven" or selected_node_id == "basalt_chasm_chrono_rift") and OperationSynapseManager.can_enter_chrono_rift():
		var rift_btn := _make_paleo_btn("ENTER BASALT CHASM RIFT", fnt, 4, true)
		rift_btn.custom_minimum_size = Vector2(0.0, 14.0)
		rift_btn.pressed.connect(launch_basalt_chasm_rift)
		_side_detail_box.add_child(rift_btn)

	# Direct Mythic Rift Echo launch buttons when inspecting a node hosting active Echoes
	for me_btn_d in node_echoes:
		var me_bid := str(me_btn_d.get("echo_id", ""))
		var me_b := _make_paleo_btn("CHALLENGE " + str(me_btn_d.get("display_name", me_bid)).to_upper(), fnt, 4, true)
		me_b.custom_minimum_size = Vector2(0.0, 14.0)
		me_b.pressed.connect(launch_mythic_echo_battle.bind(me_bid))
		_side_detail_box.add_child(me_b)

	var can_ft := OverworldManager.can_fast_travel_to_node(host_ft_id) or (
		is_display_node_discovered(node)
		and not str(node.get("direct_scene_path", "")).strip_edges().is_empty()
		and not (GameState != null and (GameState.fast_travel_locked or bool(GameState.get_flag("fast_travel_locked", false))))
	)
	_side_travel_btn.disabled = not can_ft
	_side_travel_btn.text = "[ENTER] FAST TRAVEL" if can_ft else "UNDISCOVERED"


# ==============================================================================
# EXPANDED 5-ISLAND PIXEL-SNAPPED ARCHIPELAGO CANVAS
# ==============================================================================

class _ArchipelagoCanvas extends Control:
	var owner_ui: WorldMapUI = null
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _get_zoom() -> float:
		if owner_ui == null:
			return 0.5
		return owner_ui.get_effective_world_zoom()

	func world_to_screen(wpos: Vector2) -> Vector2:
		var z := _get_zoom()
		if owner_ui != null and is_instance_valid(owner_ui.map_canvas):
			return (owner_ui.map_canvas.position + wpos * z).round()
		var csz := OverworldManager.get_archipelago_canvas_size()
		var origin := ((size - csz * z) * 0.5).round()
		return (origin + wpos * z).round()

	func _get_chrono_rift_screen_pos(rf: Dictionary) -> Vector2:
		var base_sp := world_to_screen(rf.get("map_pos", Vector2(226.0, 172.0)) as Vector2)
		if bool(rf.get("is_daily_rift", false)):
			return base_sp.round()
		var pm := owner_ui.get_pin_screen_scale_multiplier() if owner_ui != null else 1.0
		return (base_sp + Vector2(-5.0, -5.0) * pm).round()

	func _get_static_legendary_screen_pos(lm: Dictionary) -> Vector2:
		var base_sp := world_to_screen(lm.get("map_pos", Vector2(226.0, 172.0)) as Vector2)
		var pm := owner_ui.get_pin_screen_scale_multiplier() if owner_ui != null else 1.0
		return (base_sp + Vector2(5.0, -5.0) * pm).round()

	func _hit_test(local_pos: Vector2) -> Dictionary:
		if owner_ui == null:
			return {}
		var roamers_vis := owner_ui.is_layer_visible("roamers")
		var legendaries_vis := owner_ui.is_layer_visible("legendaries")
		var routes_vis := owner_ui.is_layer_visible("routes")
		var towns_vis := owner_ui.is_layer_visible("towns")

		# 1. Roaming Fulguiraptor Storm-Pin (highest priority)
		if roamers_vis and owner_ui.is_fulguiraptor_roaming_active():
			var fp := world_to_screen(owner_ui.get_fulguiraptor_world_pos())
			if fp.distance_to(local_pos) < 10.0:
				return { "kind": "fulguiraptor", "id": owner_ui.get_fulguiraptor_route_id() }

		# 2. Chrono-Rift Vortex Portals
		if legendaries_vis:
			for rf in owner_ui.get_active_chrono_rift_markers():
				var rp := _get_chrono_rift_screen_pos(rf)
				if rp.distance_to(local_pos) < 9.0:
					return { "kind": "chrono_rift", "id": str(rf.get("rift_id", "")) }

			# 3. Static Original Legendary Crowns -> select their host map node
			for lm in owner_ui.get_static_original_legendary_markers(false):
				var lp := _get_static_legendary_screen_pos(lm)
				if lp.distance_to(local_pos) < 8.0:
					return { "kind": "node", "id": str(lm.get("zone_id", "")) }

		# 4. General Roamer Radar beacons
		if roamers_vis:
			var r_entries := _get_roamer_beacons()
			var best_rd := 10.0
			var best_rid := ""
			for re in r_entries:
				var d := (re["pos"] as Vector2).distance_to(local_pos)
				if d < best_rd:
					best_rd = d
					best_rid = str(re["route_id"])
			if not best_rid.is_empty():
				return { "kind": "roamer", "id": best_rid }

		# 5. Map Nodes (strictly DISCOVERED Core Archipelago + Routes 1-11 + Major POI Landmarks)
		var best_d := 11.0
		var best_nid := ""
		for n in owner_ui.get_all_display_nodes():
			if not owner_ui.is_display_node_discovered(n):
				continue
			var cat := str(n.get("pin_category", "town_hub"))
			if cat == "route_trail" and not routes_vis:
				continue
			elif (cat == "triple_boss_shrine" or cat == "rift_facility") and not legendaries_vis:
				continue
			elif cat != "route_trail" and cat != "triple_boss_shrine" and cat != "rift_facility" and not towns_vis:
				continue
			var sp := world_to_screen(n.get("map_pos_vec", Vector2.ZERO) as Vector2)
			var d := sp.distance_to(local_pos)
			if d < best_d:
				best_d = d
				best_nid = str(n["node_id"])
		if not best_nid.is_empty():
			return { "kind": "node", "id": best_nid }
		return {}

	func _get_roamer_beacons() -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		if owner_ui == null or RoamingLegendaryManager == null:
			return out
		var by_r: Dictionary = {}
		for r in owner_ui.get_visible_roamers():
			if str(r.get("species_id", "")).to_lower() == "fulguiraptor":
				continue # Fulguiraptor renders with its dedicated Storm-Pin + concentric radar ring
			var rid := str(r.get("current_route_id", "")).strip_edges().to_lower()
			if rid.is_empty():
				continue
			if not by_r.has(rid):
				by_r[rid] = []
			(by_r[rid] as Array).append(r)
		for rid in by_r.keys():
			var wp := RoamingLegendaryManager.get_route_archipelago_pos(str(rid))
			out.append({
				"route_id": str(rid),
				"roamers": by_r[rid],
				"pos": world_to_screen(wp),
			})
		return out

	func _draw_pixel_circle_outline(center: Vector2, radius_px: int, col: Color) -> void:
		## Crisp 1px integer-snapped Bresenham pixel ring (zero antialiasing blur!).
		if radius_px <= 0:
			return
		var c := center.round()
		var x: int = radius_px
		var y: int = 0
		var err: int = 1 - x
		while x >= y:
			var pts := [
				Vector2(x, y), Vector2(y, x), Vector2(-y, x), Vector2(-x, y),
				Vector2(-x, -y), Vector2(-y, -x), Vector2(y, -x), Vector2(x, -y),
			]
			for off in pts:
				draw_rect(Rect2(c + off, Vector2(1.0, 1.0)), col)
			y += 1
			if err < 0:
				err += 2 * y + 1
			else:
				x -= 1
				err += 2 * (y - x + 1)

	func _draw() -> void:
		if owner_ui == null:
			return
		# Sync MapCanvas (IslandTexture + 4 Marker Layers) pixel-for-pixel before drawing HUD overlays
		owner_ui._sync_map_canvas_transform()

		var fnt := MesozoicUIStyle.get_pixel_font()
		var roamers_vis := owner_ui.is_layer_visible("roamers")
		var legendaries_vis := owner_ui.is_layer_visible("legendaries")
		var routes_vis := owner_ui.is_layer_visible("routes")
		var towns_vis := owner_ui.is_layer_visible("towns")

		# 1. Crisp 5-Island Region Banners (only shown for islands the player has actually discovered!)
		var active_rid := owner_ui.get_active_region_id()
		var region_tags: Array[Rect2] = []
		for r in OverworldManager.get_archipelago_regions():
			var rid := str(r.get("region_id", ""))
			if not owner_ui.is_region_discovered(rid):
				continue
			var b: Array = r.get("bounds", [0, 0, 100, 100]) as Array
			var r_col := Color.from_string(str(r.get("accent_color", "#F4A236")), Color("#F4A236"))
			var tag_txt := str(r.get("short_name", rid.to_upper()))
			var anchor_w := Vector2(float(b[0]) + float(b[2]) * 0.5, float(b[1]) - 3.0)
			if rid == "fernhollow_cay":
				anchor_w = Vector2(float(b[0]) + float(b[2]) * 0.5, float(b[1]) + float(b[3]) + 6.0)
			elif rid == "central_main_isle":
				anchor_w = Vector2(128.0, 96.0)
			var tp := world_to_screen(anchor_w)
			if tp.x < -12.0 or tp.x > size.x + 12.0 or tp.y < -8.0 or tp.y > size.y + 8.0:
				continue
			var tw := fnt.get_string_size(tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 4).x
			var bx := clampf(roundf(tp.x - tw * 0.5 - 3.0), 2.0, maxf(2.0, size.x - tw - 8.0))
			var by := clampf(roundf(tp.y - 4.0), 2.0, maxf(2.0, size.y - 9.0))
			var box := Rect2(bx, by, roundf(tw + 6.0), 8.0)
			region_tags.append(box.grow(1.0))
			var is_cur := (rid == active_rid)
			draw_rect(box, Color(0.08, 0.09, 0.12, 0.90))
			draw_rect(box, r_col if is_cur else Color("#6E5436"), false, 1.0)
			draw_string(fnt, Vector2(bx + 3.0, by + 6.0), tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 4, Color("#FFF8D0") if is_cur else r_col.lightened(0.25))

		# 2. Resolve Selection Anchor (pins themselves render inside MapCanvas/Layer_* — ZERO double-drawing!)
		var sel_screen := Vector2.ZERO
		var sel_label := ""
		var pin_sz := roundf(9.0 * owner_ui.get_pin_screen_scale_multiplier())
		var half_pin := Vector2(floorf(pin_sz * 0.5), floorf(pin_sz * 0.5))

		if owner_ui.selected_roamer_route_id.is_empty() and owner_ui.selected_rift_id.is_empty() and not owner_ui.selected_fulguiraptor:
			var sel_node := owner_ui.get_display_node(owner_ui.selected_node_id)
			if not sel_node.is_empty():
				var scat := str(sel_node.get("pin_category", "town_hub"))
				var sel_vis := true
				if scat == "route_trail":
					sel_vis = routes_vis
				elif scat == "triple_boss_shrine" or scat == "rift_facility":
					sel_vis = legendaries_vis
				else:
					sel_vis = towns_vis
				if sel_vis:
					sel_screen = world_to_screen(sel_node.get("map_pos_vec", Vector2.ZERO) as Vector2)
					sel_label = str(sel_node.get("short_label", owner_ui.selected_node_id.to_upper()))

		if legendaries_vis and not owner_ui.selected_rift_id.is_empty():
			for rf in owner_ui.get_active_chrono_rift_markers():
				if str(rf.get("rift_id", "")) == owner_ui.selected_rift_id:
					sel_screen = _get_chrono_rift_screen_pos(rf)
					sel_label = "CHRONO-RIFT ANOMALY"
					break

		# 3. Animated 1px Bresenham Roamer Radar Rings & Multi-Roamer Badges (synced to Layer_Roamers)
		var step_p := 0.5 + 0.5 * sin(floorf(_t * 8.0) / 8.0 * 6.0)
		if roamers_vis:
			var base_rr := 4.0 if owner_ui.overview_mode else 6.0
			var pulse_rr := 2.0 if owner_ui.overview_mode else 3.0
			for re in _get_roamer_beacons():
				var rp: Vector2 = (re["pos"] as Vector2).round()
				if rp.x < -14.0 or rp.x > size.x + 14.0 or rp.y < -14.0 or rp.y > size.y + 14.0:
					continue
				var r_grp: Array = re["roamers"] as Array
				var r_rad := int(roundf(base_rr + step_p * pulse_rr))
				_draw_pixel_circle_outline(rp, r_rad + 1, Color(0.06, 0.05, 0.04, 0.85))
				_draw_pixel_circle_outline(rp, r_rad, Color("#FFF6C4").lerp(Color("#F4A236"), step_p))
				if r_grp.size() > 1:
					var cnt_s := str(r_grp.size())
					draw_rect(Rect2((rp + Vector2(3.0, -7.0)).round(), Vector2(7.0, 7.0)), Color("#1A1B20"))
					draw_rect(Rect2((rp + Vector2(3.0, -7.0)).round(), Vector2(7.0, 7.0)), Color("#FFE27A"), false, 1.0)
					draw_string(fnt, (rp + Vector2(4.0, -1.0)).round(), cnt_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 4, Color("#FFF6C4"))
				if str(re["route_id"]) == owner_ui.selected_roamer_route_id:
					sel_screen = rp
					sel_label = "ROAMER RADAR (%d)" % r_grp.size()

			# 4. Expanding 1px Concentric Radar Rings (1.2s cycle) for Live Roaming Fulguiraptor (icon renders in Layer_Roamers)
			if owner_ui.is_fulguiraptor_roaming_active():
				var fp := world_to_screen(owner_ui.get_fulguiraptor_world_pos()).round()
				if fp.x >= -16.0 and fp.x <= size.x + 16.0 and fp.y >= -16.0 and fp.y <= size.y + 16.0:
					var same_zone := owner_ui.is_player_in_fulguiraptor_zone()
					var base_ring_col := Color("#E63946") if same_zone else Color("#63E2FF")
					var accent_ring_col := Color("#FF8FA3") if same_zone else Color("#FFD166")

					for phase_off in [0.0, 0.6]:
						var prog := fmod(_t + phase_off, 1.2) / 1.2
						var rad_px := int(roundf(5.0 + prog * 9.0))
						var alpha := clampf(1.0 - prog * 0.80, 0.18, 0.96)
						var r_col := base_ring_col.lerp(accent_ring_col, 1.0 - prog)
						r_col.a = alpha
						_draw_pixel_circle_outline(fp, rad_px, r_col)

					if owner_ui.selected_fulguiraptor:
						sel_screen = fp
						sel_label = "FULGUIRAPTOR — SAME ZONE!" if same_zone else "ROAMING FULGUIRAPTOR"

		# 5. Golden Corner-Bracket Selection Reticle + Floating Integer-Snapped Nameplate
		if not sel_label.is_empty():
			var pad := roundf(half_pin.x + 3.0 + step_p * 1.0)
			var c_col := Color("#FF6B78") if (owner_ui.selected_fulguiraptor and owner_ui.is_player_in_fulguiraptor_zone()) else Color("#FFF0A0")
			for cx_s in [-1.0, 1.0]:
				for cy_s in [-1.0, 1.0]:
					var corner := (sel_screen + Vector2(cx_s * pad, cy_s * pad)).round()
					draw_line(corner, (corner - Vector2(cx_s * 3.0, 0.0)).round(), c_col, 1.0, false)
					draw_line(corner, (corner - Vector2(0.0, cy_s * 3.0)).round(), c_col, 1.0, false)
			var ltw := fnt.get_string_size(sel_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 5).x
			var lx := clampf(roundf(sel_screen.x - ltw * 0.5 - 3.0), 3.0, maxf(3.0, size.x - ltw - 9.0))
			var crown_lift := 9.0 if (routes_vis and owner_ui.selected_roamer_route_id.is_empty() and owner_ui.selected_rift_id.is_empty() and not owner_ui.selected_fulguiraptor and (owner_ui.selected_node_id in owner_ui._completed_route_zones)) else 0.0
			var ly := roundf(sel_screen.y - pad - 12.0 - crown_lift)
			if ly < 11.0:
				ly = roundf(sel_screen.y + pad + 3.0)
			var lbox := Rect2(lx, ly, roundf(ltw + 6.0), 10.0)
			for tag in region_tags:
				if not tag.intersects(lbox):
					continue
				# Keep the route leading down to the next pin in view.
				var side := roundf(sel_screen.x + pad + 3.0)
				if side + lbox.size.x > size.x - 2:
					side = roundf(sel_screen.x - pad - 3.0 - lbox.size.x)
				if side >= 2.0:
					lx = side
					ly = clampf(roundf(sel_screen.y - 5.0), 2.0, size.y - 12.0)
					lbox.position = Vector2(lx, ly)
				break
			draw_rect(lbox, Color(0.09, 0.10, 0.14, 0.94))
			draw_rect(lbox, c_col, false, 1.0)
			draw_string(fnt, Vector2(lx + 3.0, ly + 7.0), sel_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, Color("#FFF8D4"))
