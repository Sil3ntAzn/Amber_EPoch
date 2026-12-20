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
##  - Strictly enforces TEXTURE_FILTER_NEAREST everywhere, Vector2.round() pixel snapping, and 0 StyleBoxFlat.

signal node_selected(node_id: String)
signal region_jumped(region_id: String)
signal roamer_filter_changed(mode: String)
signal caught_filter_changed(show_caught: bool)
signal fast_travel_requested(node_id: String, result: Dictionary)
signal ferry_requested(target_dock_id: String, result: Dictionary)
signal closed

const ORIGINAL_LEGENDARIES_JSON := "res://data/original_legendaries.json"
const ROUTE_ENCOUNTERS_PATH := "res://data/route_encounters.json"

## Integer-snapped pixel coordinates on the 452x344 Kindle Isles Archipelago canvas
## covering all Routes 1-11, Major Hubs & Landmarks, and route_encounters.json keys.
const ZONE_COORDS: Dictionary = {
	# Routes 1-11
	"route_1_triassic_basin":      Vector2(178, 226),
	"route_2_triassic_basin":      Vector2(160, 204),
	"route_3_amber_canopy":        Vector2(292, 186),
	"route_4_amber_canopy":        Vector2(304, 148),
	"route_5_coastal_lagoon":      Vector2(290, 118),
	"route_6_volcanic_caldera":    Vector2(204, 152),
	"route_7_storm_glass_caverns": Vector2(156, 156),
	"route_8_obsidian_badlands":   Vector2(154, 174),
	"route_9_glacial_ridge":       Vector2(190, 114),
	"route_10_rimwatch_trail":     Vector2(248, 192),
	"route_11_high_badlands":      Vector2(288, 216),
	# Major Hubs & Landmarks
	"fernhollow":                  Vector2(212, 232),
	"bogstilt":                    Vector2(162, 120),
	"ochrebasin":                  Vector2(174, 192),
	"sparkcrag_guildhall":         Vector2(124, 148),
	"apex_battle_colosseum":       Vector2(326, 214),
	"hearthstone_mess_hall":       Vector2(252, 216),
	"team_talon_outpost":          Vector2(146, 138),
	"worldhearth_observatory":     Vector2(278, 152),
	"drakeperch_spire":            Vector2(322, 234),
	# Additional Archipelago Towns, Facilities & Encounter Pools
	"basalt_haven":                Vector2(146, 218),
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
		"description": "Sunlit fern trails between Basalt Haven & Fernhollow. Home to Ambree & Prehistoric Joey.",
	},
	"route_2_triassic_basin": {
		"display_name": "Route 2 — Triassic Basin", "short_label": "ROUTE 2",
		"region_id": "central_main_isle", "pin_category": "route_trail", "era": "Triassic",
		"fast_travel_host": "ochrebasin",
		"description": "Breezy ridge trail linking Basalt Haven to Ochre Basin. Daily Amber Hollow nearby.",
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
		"description": "Turquoise tidepools & warm coral channels bordering Tideglass Cove.",
	},
	"route_6_volcanic_caldera": {
		"display_name": "Route 6 — Volcanic Caldera", "short_label": "ROUTE 6",
		"region_id": "central_main_isle", "pin_category": "route_trail", "era": "Triassic",
		"fast_travel_host": "ashcradle",
		"description": "Glowing magma-vein flats east of Ashcradle. Watch for the Lava Angler!",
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
		"description": "Frost-rimed pass linking Bogstilt Mire to Frosthearth Cryo-Vault.",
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
		"description": "Dusk-swept obsidian ridge leading toward Drakeperch & High Badlands predators.",
	},
	"sparkcrag_guildhall": {
		"display_name": "Sparkcrag Guildhall", "short_label": "GUILDHALL",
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
		"display_name": "Team Talon Outpost", "short_label": "TALON OUTPOST",
		"region_id": "central_main_isle", "pin_category": "poi_landmark", "era": "Jurassic",
		"fast_travel_host": "sparkcrag",
		"description": "Abandoned Syndicate relay station with a flickering CRT monitor housing Rotom.",
	},
	"drakeperch_spire": {
		"display_name": "Drakeperch Spire", "short_label": "DRAKEPERCH SPIRE",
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
var _dragging: bool = false
var _drag_last_local: Vector2 = Vector2.ZERO
var _pan_speed_px: float = 165.0
var _last_hover_key: String = ""

var _map_texture: Texture2D = null
var _canvas: _ArchipelagoCanvas = null
var _region_btns: Dictionary = {}
var _zoom_btn: Button = null
var _radar_filter_btn: Button = null
var _caught_filter_lbl: Label = null
var _close_btn: Button = null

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
	OverworldManager.ensure_graph_loaded()
	_load_original_legendaries()
	_init_crown_texture()
	_spawn_route_completion_crowns()

	var tex_path := OverworldManager.get_map_texture_path()
	if ResourceLoader.exists(tex_path):
		_map_texture = ResourceLoader.load(tex_path) as Texture2D
	else:
		var abs_p := ProjectSettings.globalize_path(tex_path)
		if FileAccess.file_exists(abs_p):
			var img := Image.new()
			if img.load(abs_p) == OK:
				_map_texture = ImageTexture.create_from_image(img)

	# Anchor initial selection to player's current zone if mapped, otherwise Basalt Haven
	var cur_z := GameState.current_zone_id if GameState != null else "basalt_haven"
	var cur_n := OverworldManager.get_map_node(cur_z)
	if not cur_n.is_empty():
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
	_refresh_header_buttons()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()
	_refresh_sidebar()


func _on_game_state_roamer_moved(_new_zone_id: String) -> void:
	refresh_map_markers()


func refresh_map_markers() -> void:
	## Reloads static Original Legendary data, live Roaming Fulguiraptor position,
	## route completion crowns, and active Chrono-Rift portals, then refreshes UI and canvas.
	_load_original_legendaries()
	_spawn_route_completion_crowns()
	_refresh_header_buttons()
	_refresh_legend_filter_hint()
	_refresh_sidebar()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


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
		if mon_v is Dictionary and str((mon_v as Dictionary).get("species_id", "")).strip_edges().to_lower() == key:
			return true
	return false


func _spawn_route_completion_crowns() -> void:
	if _tex_crown == null:
		_init_crown_texture()
	if FileAccess.file_exists(ROUTE_ENCOUNTERS_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROUTE_ENCOUNTERS_PATH))
		if parsed is Dictionary:
			_route_pools = parsed as Dictionary

	_completed_route_zones.clear()
	for raw_zone_id in _route_pools.keys():
		var zone_id := str(raw_zone_id).strip_edges().to_lower()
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
	var out: Array[Dictionary] = []
	for entry in _original_legendaries:
		if bool(entry.get("is_roamer", false)):
			continue # Fulguiraptor uses the dedicated live storm-pin tracker
		var unlocked := _is_original_legendary_unlocked(entry)
		var caught := _is_original_legendary_caught(entry)
		var is_vis := unlocked and (show_caught_legendaries or not caught)
		if not include_hidden and not is_vis:
			continue
		out.append({
			"species_id": str(entry.get("species_id", "")),
			"display_name": str(entry.get("display_name", str(entry.get("species_id", "")).capitalize())),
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
	return not GameState.roaming_fulguiraptor_caught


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
	_refresh_legend_filter_hint()
	_refresh_sidebar()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()
	caught_filter_changed.emit(show_caught_legendaries)
	return show_caught_legendaries


func get_active_region_id() -> String:
	return REGION_ORDER[clampi(active_region_index, 0, REGION_ORDER.size() - 1)]


func get_camera_world_pos() -> Vector2:
	return _camera_world_pos.round()


func set_overview_mode(enabled: bool, play_sfx: bool = false) -> void:
	overview_mode = enabled
	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("ui_tab_switch", 0.0, -3.5)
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
	_camera_target_pos = _clamp_camera_pos(center)
	if switch_to_pan:
		overview_mode = false
		_camera_world_pos = _camera_target_pos

	var cur_n := OverworldManager.get_map_node(selected_node_id)
	if cur_n.is_empty() or str(cur_n.get("region_id", "")) != rid_now:
		var reg_nodes := OverworldManager.get_map_nodes_for_region(rid_now)
		if not reg_nodes.is_empty():
			selected_node_id = str(reg_nodes[0]["node_id"])
			selected_roamer_route_id = ""
			selected_rift_id = ""
			selected_fulguiraptor = false

	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("ui_tab_switch", 0.04, -3.0)
	_refresh_region_tabs()
	_refresh_header_buttons()
	_refresh_sidebar()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()
	region_jumped.emit(rid_now)
	return rid_now


func select_node(node_id: String, play_sfx: bool = true) -> Dictionary:
	var n := get_display_node(node_id)
	if n.is_empty():
		return {}
	selected_node_id = str(n["node_id"])
	selected_roamer_route_id = ""
	selected_rift_id = ""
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
	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("sfx_pokenav_radar", 0.05, -3.0)
	_refresh_sidebar()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func select_chrono_rift(rift_id: String, play_sfx: bool = true) -> void:
	selected_rift_id = rift_id.strip_edges().to_lower()
	selected_fulguiraptor = false
	selected_roamer_route_id = ""
	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.08, -3.5)
	_refresh_sidebar()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func select_roamer_route(route_id: String, play_sfx: bool = true) -> void:
	selected_roamer_route_id = route_id.strip_edges().to_lower()
	selected_fulguiraptor = false
	selected_rift_id = ""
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
	var tid := target_node_id if not target_node_id.is_empty() else selected_node_id
	var resolved_tid := tid
	if EXTRA_ZONE_NODES.has(tid):
		resolved_tid = str((EXTRA_ZONE_NODES[tid] as Dictionary).get("fast_travel_host", tid))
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
	var vp_sz := _canvas.size if is_instance_valid(_canvas) and _canvas.size.x > 16.0 else Vector2(226.0, 172.0)
	var half_w := vp_sz.x * 0.5
	var half_h := vp_sz.y * 0.5
	return Vector2(
		clampf(world_pos.x, half_w, maxf(half_w, csz.x - half_w)),
		clampf(world_pos.y, half_h, maxf(half_h, csz.y - half_h))
	).round()


func _process(delta: float) -> void:
	if not overview_mode:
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
			_camera_target_pos = _clamp_camera_pos(_camera_target_pos + pan_vec.normalized() * _pan_speed_px * delta)
		_camera_world_pos = _camera_world_pos.lerp(_camera_target_pos, clampf(delta * 14.0, 0.0, 1.0))
		if _camera_world_pos.distance_to(_camera_target_pos) < 0.35:
			_camera_world_pos = _camera_target_pos
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		close_map()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_ESCAPE or kc == KEY_M:
			close_map()
			get_viewport().set_input_as_handled()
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

	_canvas = _ArchipelagoCanvas.new()
	_canvas.name = "ArchipelagoCanvas"
	_canvas.owner_ui = self
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.clip_contents = true
	map_frame.add_child(_canvas)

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

	_side_detail_box = VBoxContainer.new()
	_side_detail_box.name = "InspectorDetailBox"
	_side_detail_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side_detail_box.add_theme_constant_override("separation", 3)
	side_vb.add_child(_side_detail_box)

	_side_travel_btn = _make_paleo_btn("[ENTER] FAST TRAVEL", fnt, 5, true)
	_side_travel_btn.name = "FastTravelActionButton"
	_side_travel_btn.custom_minimum_size = Vector2(0.0, 17.0)
	_side_travel_btn.pressed.connect(trigger_fast_travel)
	side_vb.add_child(_side_travel_btn)

	# --------------------------------------------------------------------------
	# 3. COMPACT BOTTOM-LEFT MAP LEGEND BAR (Legendary · Roaming · Chrono-Rift + [F] Toggle Captured)
	# --------------------------------------------------------------------------
	var leg_panel := PanelContainer.new()
	leg_panel.name = "ArchipelagoLegendBar"
	leg_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	leg_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 2.0, 6.0, 2.0)
	)
	vbox.add_child(leg_panel)

	var leg_hb := HBoxContainer.new()
	leg_hb.add_theme_constant_override("separation", 7)
	leg_panel.add_child(leg_hb)

	var leg_items := [
		[resolve_legendary_marker_texture(), "LEGENDARY", Color("#FFBE3B")],
		[resolve_roamer_marker_texture(), "ROAMING", Color("#FFD166")],
		[resolve_rift_marker_texture(0), "CHRONO-RIFT", Color("#63E2FF")],
	]
	for li in leg_items:
		var chip := HBoxContainer.new()
		chip.add_theme_constant_override("separation", 3)
		leg_hb.add_child(chip)
		var ir := TextureRect.new()
		ir.texture = li[0] as Texture2D
		ir.custom_minimum_size = Vector2(10.0, 10.0)
		ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ir.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ir.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		chip.add_child(ir)
		var ll := Label.new()
		ll.text = str(li[1])
		ll.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ll.add_theme_font_override("font", fnt)
		ll.add_theme_font_size_override("font_size", 4)
		ll.add_theme_color_override("font_color", li[2] as Color)
		chip.add_child(ll)

	_caught_filter_lbl = Label.new()
	_caught_filter_lbl.name = "FilterCaughtHintLabel"
	_caught_filter_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_caught_filter_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_caught_filter_lbl.text = "[F] TOGGLE CAPTURED (ON) · [Q/E] REGION"
	_caught_filter_lbl.add_theme_font_override("font", fnt)
	_caught_filter_lbl.add_theme_font_size_override("font_size", 4)
	_caught_filter_lbl.add_theme_color_override("font_color", Color("#2EC4B6"))
	leg_hb.add_child(_caught_filter_lbl)


func _refresh_legend_filter_hint() -> void:
	if is_instance_valid(_caught_filter_lbl):
		var st := "ON" if show_caught_legendaries else "HIDDEN"
		_caught_filter_lbl.text = "[F] TOGGLE CAPTURED (%s) · [Q/E] REGION" % st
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
		_zoom_btn.text = "5-ISLE [Z]" if overview_mode else "PAN 1:1 [Z]"
		_zoom_btn.add_theme_stylebox_override(
			"normal",
			MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if overview_mode else "plaque_slate_row", 4.0, 2.0, 4.0, 2.0)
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
	pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox(style_name, 8.0, 4.0, 8.0, 4.0))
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
	l2.text = "CHRONO-RIFTS: %d PORTALS (+SHINY ODDS)" % rift_cnt
	l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l2.add_theme_font_override("font", fnt)
	l2.add_theme_font_size_override("font_size", 4)
	l2.add_theme_color_override("font_color", Color("#63E2FF"))
	svb.add_child(l2)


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
				_add_tooltip_badge(_side_detail_box, "+SHINY ODDS (+%d BONUS ROLLS)" % bonus_rolls, Color("#63E2FF"), "plaque_amber_selected")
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
			card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 5.0, 3.0, 5.0, 3.0))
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
			_side_cat_lbl.text = "MAJOR POI"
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
	var fulg_here := is_fulguiraptor_roaming_active() and (get_fulguiraptor_route_id() == selected_node_id)
	var player_fulg_same := is_player_in_fulguiraptor_zone() and (
		str(GameState.current_zone_id).to_lower() == selected_node_id
		or fulg_here
	)

	if not node_legs.is_empty() or not node_rifts.is_empty() or fulg_here or player_fulg_same:
		var enc_card := PanelContainer.new()
		enc_card.name = "InspectorActiveEncountersCard"
		enc_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		enc_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 5.0, 3.0, 5.0, 3.0))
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
			var b_rolls := int(rf.get("bonus_shiny_rolls", 1))
			var rl := Label.new()
			rl.text = "CHRONO-RIFT: %s%s" % [
				str(rf.get("portal_title", "Rift Anomaly")).to_upper(),
				" [+SHINY ODDS]" if b_rolls > 0 else "",
			]
			rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rl.add_theme_font_override("font", fnt)
			rl.add_theme_font_size_override("font_size", 4)
			rl.add_theme_color_override("font_color", Color("#63E2FF"))
			evb.add_child(rl)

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
		scard.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if cleared else "recessed_slate_pill", 5.0, 3.0, 5.0, 3.0))
		_side_detail_box.add_child(scard)
		var svb := VBoxContainer.new()
		svb.add_theme_constant_override("separation", 1)
		scard.add_child(svb)
		var sl1 := Label.new()
		sl1.text = "✓ ACCORD SEAL EARNED" if cleared else "♛ SEAL UNCLAIMED"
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

	# Compact Global Telemetry summary (always visible unless Ferry Dock list fills sidebar)
	if cat != "ferry_dock":
		var links_card := PanelContainer.new()
		links_card.name = "InspectorTelemetryCard"
		links_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		links_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 3.0, 5.0, 3.0))
		_side_detail_box.add_child(links_card)

		var lvb := VBoxContainer.new()
		lvb.add_theme_constant_override("separation", 1)
		links_card.add_child(lvb)

		var f_tag := get_fulguiraptor_route_id().to_upper().replace("_", " ")
		if not is_fulguiraptor_roaming_active():
			f_tag = "CAPTURED"
		elif is_player_in_fulguiraptor_zone():
			f_tag = "SAME ZONE!"
		var rift_cnt := get_active_chrono_rift_markers().size()
		var stat_l := Label.new()
		stat_l.text = "FULGUIRAPTOR: %s\nCHRONO-RIFTS: %d ACTIVE" % [f_tag, rift_cnt]
		stat_l.add_theme_font_override("font", fnt)
		stat_l.add_theme_font_size_override("font_size", 4)
		stat_l.add_theme_color_override("font_color", Color("#FF6B78") if is_player_in_fulguiraptor_zone() else Color("#E6C68C"))
		stat_l.add_theme_constant_override("line_spacing", 1)
		lvb.add_child(stat_l)

	var can_ft := OverworldManager.can_fast_travel_to_node(host_ft_id)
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
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _get_zoom() -> float:
		if owner_ui == null:
			return 0.5
		return 0.5 if owner_ui.overview_mode else 1.0

	func world_to_screen(wpos: Vector2) -> Vector2:
		var z := _get_zoom()
		var csz := OverworldManager.get_archipelago_canvas_size()
		if owner_ui != null and owner_ui.overview_mode:
			var draw_w := csz.x * z
			var draw_h := csz.y * z
			var origin := ((size - Vector2(draw_w, draw_h)) * 0.5).round()
			return (origin + wpos * z).round()
		var cam := owner_ui.get_camera_world_pos() if owner_ui != null else (csz * 0.5)
		return ((wpos - cam) * z + size * 0.5).round()

	func _gui_input(event: InputEvent) -> void:
		if owner_ui == null:
			return
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					var hit := _hit_test(mb.position)
					if not hit.is_empty():
						var hk := str(hit["kind"])
						if hk == "fulguiraptor":
							owner_ui.select_fulguiraptor_tracker(true)
						elif hk == "chrono_rift":
							owner_ui.select_chrono_rift(str(hit["id"]), true)
						elif hk == "roamer":
							owner_ui.select_roamer_route(str(hit["id"]), true)
						else:
							var nid := str(hit["id"])
							if nid == owner_ui.selected_node_id and not owner_ui.selected_fulguiraptor and owner_ui.selected_rift_id.is_empty() and OverworldManager.can_fast_travel_to_node(nid):
								owner_ui.trigger_fast_travel(nid)
							else:
								owner_ui.select_node(nid, true)
					elif not owner_ui.overview_mode:
						owner_ui._dragging = true
						owner_ui._drag_last_local = mb.position
				else:
					owner_ui._dragging = false
		elif event is InputEventMouseMotion:
			var mm := event as InputEventMouseMotion
			if owner_ui._dragging and not owner_ui.overview_mode:
				var delta_px := mm.position - owner_ui._drag_last_local
				owner_ui._drag_last_local = mm.position
				owner_ui._camera_target_pos = owner_ui._clamp_camera_pos(owner_ui._camera_target_pos - delta_px)
				owner_ui._camera_world_pos = owner_ui._camera_target_pos
				queue_redraw()
			else:
				# Live interactive mouse hover updates the carved-bronze tooltip card cleanly
				var hover := _hit_test(mm.position)
				if not hover.is_empty():
					var hkey := "%s:%s" % [str(hover["kind"]), str(hover["id"])]
					if hkey != owner_ui._last_hover_key:
						owner_ui._last_hover_key = hkey
						var hk := str(hover["kind"])
						if hk == "fulguiraptor":
							owner_ui.select_fulguiraptor_tracker(false)
						elif hk == "chrono_rift":
							owner_ui.select_chrono_rift(str(hover["id"]), false)
						elif hk == "roamer":
							owner_ui.select_roamer_route(str(hover["id"]), false)
						else:
							owner_ui.select_node(str(hover["id"]), false)

	func _get_chrono_rift_screen_pos(rf: Dictionary) -> Vector2:
		var base_sp := world_to_screen(rf.get("map_pos", Vector2(226.0, 172.0)) as Vector2)
		if bool(rf.get("is_daily_rift", false)):
			return base_sp.round()
		# Offset slightly top-left of landmark pin so both landmark & rift vortex stay razor-clear
		return (base_sp + Vector2(-5.0, -5.0)).round()

	func _get_static_legendary_screen_pos(lm: Dictionary) -> Vector2:
		var base_sp := world_to_screen(lm.get("map_pos", Vector2(226.0, 172.0)) as Vector2)
		# Offset slightly top-right of town/landmark pin so golden crown sits cleanly beside it
		return (base_sp + Vector2(5.0, -5.0)).round()

	func _hit_test(local_pos: Vector2) -> Dictionary:
		if owner_ui == null:
			return {}
		# 1. Roaming Fulguiraptor Storm-Pin (highest priority)
		if owner_ui.is_fulguiraptor_roaming_active():
			var fp := world_to_screen(owner_ui.get_fulguiraptor_world_pos())
			if fp.distance_to(local_pos) < 10.0:
				return { "kind": "fulguiraptor", "id": owner_ui.get_fulguiraptor_route_id() }

		# 2. Chrono-Rift Vortex Portals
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

		# 5. Map Nodes (Core Archipelago + Routes 1-11 + Major POI Landmarks)
		var best_d := 11.0
		var best_nid := ""
		for n in owner_ui.get_all_display_nodes():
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

	func _draw_dotted_bronze_ferry(pts_world: Array) -> void:
		var dot_col := Color("#E2AE52")
		var hi_col := Color("#FFF0B8")
		var step_px := 5.0
		var phase := fmod(floorf(_t * 6.0), step_px)
		for i in range(pts_world.size() - 1):
			var a_v: Array = pts_world[i] as Array
			var b_v: Array = pts_world[i + 1] as Array
			var p0 := world_to_screen(Vector2(float(a_v[0]), float(a_v[1])))
			var p1 := world_to_screen(Vector2(float(b_v[0]), float(b_v[1])))
			var dist := p0.distance_to(p1)
			if dist < 1.0:
				continue
			var dir := (p1 - p0) / dist
			var d := phase
			var idx := 0
			while d < dist:
				var dp := (p0 + dir * d).round()
				draw_rect(Rect2(dp - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), hi_col if (idx % 3 == 0) else dot_col)
				d += step_px
				idx += 1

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
		var fnt := MesozoicUIStyle.get_pixel_font()
		var csz := OverworldManager.get_archipelago_canvas_size()
		var z := _get_zoom()

		# 0. Deep ocean backing + crisp TEXTURE_FILTER_NEAREST 5-Island Archipelago Map Texture
		draw_rect(Rect2(Vector2.ZERO, size), Color("#0D233A"))
		if owner_ui._map_texture != null:
			var tl := world_to_screen(Vector2.ZERO)
			var dst := Rect2(tl, (csz * z).round())
			draw_texture_rect(owner_ui._map_texture, dst, false)

		# 1. Dotted Bronze Ferry Routes across ocean channels
		for fr in OverworldManager.get_ferry_routes():
			var wps: Variant = fr.get("waypoints", [])
			if wps is Array and (wps as Array).size() >= 2:
				_draw_dotted_bronze_ferry(wps as Array)

		# 2. Land Road Connections on each island
		var drawn_edges: Dictionary = {}
		var nodes := OverworldManager.get_all_map_nodes()
		var node_map: Dictionary = {}
		for n in nodes:
			node_map[str(n["node_id"])] = n
		for n in nodes:
			var nid := str(n["node_id"])
			var nreg := str(n.get("region_id", ""))
			var p0 := world_to_screen(n.get("map_pos_vec", Vector2.ZERO) as Vector2)
			for raw_adj in (n.get("adjacent_routes", []) as Array):
				var aid := str(raw_adj)
				if not node_map.has(aid):
					continue
				var an: Dictionary = node_map[aid] as Dictionary
				if str(an.get("region_id", "")) != nreg:
					continue
				var ek := (nid + ":" + aid) if nid < aid else (aid + ":" + nid)
				if drawn_edges.has(ek):
					continue
				drawn_edges[ek] = true
				var p1 := world_to_screen(an.get("map_pos_vec", Vector2.ZERO) as Vector2)
				draw_line(p0, p1, Color(0.08, 0.06, 0.05, 0.72), 2.0, false)
				draw_line(p0, p1, Color("#E4A846"), 1.0, false)

		# 3. Crisp 5-Island Region Banners
		var active_rid := owner_ui.get_active_region_id()
		for r in OverworldManager.get_archipelago_regions():
			var rid := str(r.get("region_id", ""))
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
			var is_cur := (rid == active_rid)
			draw_rect(box, Color(0.08, 0.09, 0.12, 0.90))
			draw_rect(box, r_col if is_cur else Color("#6E5436"), false, 1.0)
			draw_string(fnt, Vector2(bx + 3.0, by + 6.0), tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 4, Color("#FFF8D0") if is_cur else r_col.lightened(0.25))

		# 4. Base Map Node Pins (Town/Hub, Route Trails 1-11, Major POIs, Ferry Dock, 3-Head Shrines, Rift Facility)
		var sel_screen := Vector2.ZERO
		var sel_label := ""
		var pin_sz := 9.0 if owner_ui.overview_mode else 11.0
		var half_pin := Vector2(floorf(pin_sz * 0.5), floorf(pin_sz * 0.5))
		var all_pins := owner_ui.get_all_display_nodes()

		for n in all_pins:
			var nid := str(n["node_id"])
			var sp := world_to_screen(n.get("map_pos_vec", Vector2.ZERO) as Vector2)
			if sp.x < -12.0 or sp.x > size.x + 12.0 or sp.y < -12.0 or sp.y > size.y + 12.0:
				continue
			var cat := str(n.get("pin_category", "town_hub"))
			var icon_kind := cat
			if cat == "triple_boss_shrine":
				var bid := str(n.get("boss_id", "")).strip_edges().to_lower()
				var rec := GameState.get_triple_boss_record(bid) if GameState != null else {}
				if bool(rec.get("cleared", false)):
					icon_kind = "triple_boss_shrine_cleared"
			var host_id := str(n.get("fast_travel_host", nid))
			var disc := OverworldManager.is_node_discovered(host_id)
			var tex := WorldMapUI.get_pin_icon_texture(icon_kind)
			var tint := Color.WHITE if disc else Color(0.62, 0.64, 0.72, 0.85)
			var this_sz := (7.0 if owner_ui.overview_mode else 9.0) if cat == "route_trail" else pin_sz
			var this_half := Vector2(floorf(this_sz * 0.5), floorf(this_sz * 0.5))
			draw_texture_rect(tex, Rect2((sp - this_half).round(), Vector2(this_sz, this_sz)), false, tint)

			# Current player indicator pip
			if GameState != null and str(GameState.current_zone_id).to_lower() == nid:
				draw_rect(Rect2((sp + Vector2(-2.0, -this_half.y - 3.0)).round(), Vector2(4.0, 2.0)), Color("#63E2FF"))

			# Route Completion Gold Crown (7x7 nearest-neighbor #FFE14D / #D97706 above completed routes; unaffected by [F])
			if owner_ui._tex_crown != null and (nid in owner_ui._completed_route_zones):
				var crown_p := (sp + Vector2(-3.0, -this_half.y - 8.0)).round()
				draw_texture_rect(owner_ui._tex_crown, Rect2(crown_p, Vector2(7.0, 7.0)), false, Color.WHITE)

			if nid == owner_ui.selected_node_id and owner_ui.selected_roamer_route_id.is_empty() and owner_ui.selected_rift_id.is_empty() and not owner_ui.selected_fulguiraptor:
				sel_screen = sp
				sel_label = str(n.get("short_label", nid.to_upper()))

		# 5. SECTION 1: Static Original Legendary Crown Markers (2-frame 1px bob every 0.45s; caught = 0.45 alpha + 5x5 #2EC4B6 check pip)
		var crown_tex := owner_ui.resolve_legendary_marker_texture()
		var check_pip_tex := WorldMapUI.get_pin_icon_texture("captured_check_pip")
		var bob_step: float = -1.0 if (int(floorf(_t / 0.45)) % 2 == 1) else 0.0
		var crown_sz := 9.0 if owner_ui.overview_mode else 11.0
		var half_crown := Vector2(floorf(crown_sz * 0.5), floorf(crown_sz * 0.5))

		for lm in owner_ui.get_static_original_legendary_markers(false):
			var lp := _get_static_legendary_screen_pos(lm)
			if lp.x < -14.0 or lp.x > size.x + 14.0 or lp.y < -14.0 or lp.y > size.y + 14.0:
				continue
			var is_caught := bool(lm.get("is_caught", false))
			var draw_p := (lp + Vector2(0.0, 0.0 if is_caught else bob_step)).round()
			var crown_tint := Color(1.0, 1.0, 1.0, 0.45) if is_caught else Color.WHITE
			draw_texture_rect(crown_tex, Rect2((draw_p - half_crown).round(), Vector2(crown_sz, crown_sz)), false, crown_tint)
			if is_caught:
				var pip_pos := (draw_p + Vector2(half_crown.x - 3.0, half_crown.y - 3.0)).round()
				draw_texture_rect(check_pip_tex, Rect2(pip_pos, Vector2(5.0, 5.0)), false, Color.WHITE)

		# 6. SECTION 3: Chrono-Rift Swirling Violet-Cyan Vortex Portals (stepped 90° rotation every 0.25s!)
		var vortex_frame: int = int(floorf(_t / 0.25)) % 4
		var vortex_tex := owner_ui.resolve_rift_marker_texture(vortex_frame)
		var vortex_sz := 9.0 if owner_ui.overview_mode else 11.0
		var half_vortex := Vector2(floorf(vortex_sz * 0.5), floorf(vortex_sz * 0.5))

		for rf in owner_ui.get_active_chrono_rift_markers():
			var rfp := _get_chrono_rift_screen_pos(rf)
			if rfp.x < -14.0 or rfp.x > size.x + 14.0 or rfp.y < -14.0 or rfp.y > size.y + 14.0:
				continue
			draw_texture_rect(vortex_tex, Rect2((rfp - half_vortex).round(), Vector2(vortex_sz, vortex_sz)), false, Color.WHITE)
			if str(rf.get("rift_id", "")) == owner_ui.selected_rift_id:
				sel_screen = rfp
				sel_label = "CHRONO-RIFT (+SHINY)"

		# 7. General Roamer Radar Rings (non-Fulguiraptor roamers)
		var step_p := 0.5 + 0.5 * sin(floorf(_t * 8.0) / 8.0 * 6.0)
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
			draw_rect(Rect2(rp - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), Color("#FFFCE0"))
			if r_grp.size() > 1:
				var cnt_s := str(r_grp.size())
				draw_rect(Rect2((rp + Vector2(3.0, -7.0)).round(), Vector2(7.0, 7.0)), Color("#1A1B20"))
				draw_rect(Rect2((rp + Vector2(3.0, -7.0)).round(), Vector2(7.0, 7.0)), Color("#FFE27A"), false, 1.0)
				draw_string(fnt, (rp + Vector2(4.0, -1.0)).round(), cnt_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 4, Color("#FFF6C4"))
			if str(re["route_id"]) == owner_ui.selected_roamer_route_id:
				sel_screen = rp
				sel_label = "ROAMER RADAR (%d)" % r_grp.size()

		# 8. SECTION 2: Live Roaming Fulguiraptor Storm-Pin + Expanding 1px Concentric Radar Ring (1.2s cycle)
		if owner_ui.is_fulguiraptor_roaming_active():
			var fp := world_to_screen(owner_ui.get_fulguiraptor_world_pos()).round()
			if fp.x >= -16.0 and fp.x <= size.x + 16.0 and fp.y >= -16.0 and fp.y <= size.y + 16.0:
				var same_zone := owner_ui.is_player_in_fulguiraptor_zone()
				var base_ring_col := Color("#E63946") if same_zone else Color("#63E2FF")
				var accent_ring_col := Color("#FF8FA3") if same_zone else Color("#FFD166")

				# Dual-phase expanding 1px concentric pixel radar rings (1.2s cycle)
				for phase_off in [0.0, 0.6]:
					var prog := fmod(_t + phase_off, 1.2) / 1.2
					var rad_px := int(roundf(5.0 + prog * 9.0))
					var alpha := clampf(1.0 - prog * 0.80, 0.18, 0.96)
					var r_col := base_ring_col.lerp(accent_ring_col, 1.0 - prog)
					r_col.a = alpha
					_draw_pixel_circle_outline(fp, rad_px, r_col)

				var storm_tex := owner_ui.resolve_roamer_marker_texture()
				var storm_sz := 11.0
				var half_storm := Vector2(5.0, 5.0)
				draw_texture_rect(storm_tex, Rect2((fp - half_storm).round(), Vector2(storm_sz, storm_sz)), false, Color.WHITE)

				if owner_ui.selected_fulguiraptor:
					sel_screen = fp
					sel_label = "FULGUIRAPTOR — SAME ZONE!" if same_zone else "ROAMING FULGUIRAPTOR"

		# 9. Golden Corner-Bracket Selection Reticle + Floating Integer-Snapped Nameplate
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
			var ly := roundf(sel_screen.y - pad - 12.0)
			if ly < 11.0:
				ly = roundf(sel_screen.y + pad + 3.0)
			var lbox := Rect2(lx, ly, roundf(ltw + 6.0), 10.0)
			draw_rect(lbox, Color(0.09, 0.10, 0.14, 0.94))
			draw_rect(lbox, c_col, false, 1.0)
			draw_string(fnt, Vector2(lx + 3.0, ly + 7.0), sel_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, Color("#FFF8D4"))
