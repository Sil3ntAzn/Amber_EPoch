class_name OverworldZone2D
extends Node2D

## Modular Gen 5 (Black 2 & White 2) Paleo-Tech 2D Overworld Zone Controller.
## Drives all 16 interconnected regional overworld scenes (9 Mesozoic Basin + 7 Fusion Archipelago)
## using native Godot 4 TileMapLayer nodes (GroundLayer, DetailLayer, RoofCanopyLayer) and a
## y-sorted entity plane (YSortEntities), crisp 16x16 nearest-neighbor procedural TileSets,
## clamped pixel-perfect Camera2D, OverworldAtmosphere, FieldGearHUD, OverworldPauseMenu,
## [M] World Map fast-travel, and BW2-style Zone Entry Banners.

signal zone_ready(zone_id: String)

const TILE_SIZE: int = 16
const ATLAS_TILE_GROUND: Vector2i = Vector2i(0, 0)
const ATLAS_TILE_GROUND_ALT: Vector2i = Vector2i(1, 0)
const ATLAS_TILE_ROAD: Vector2i = Vector2i(2, 0)
const ATLAS_TILE_CONDUIT: Vector2i = Vector2i(3, 0)
const ATLAS_TILE_TALL_GRASS: Vector2i = Vector2i(4, 0)
const ATLAS_TILE_CLIFF: Vector2i = Vector2i(5, 0)
const ATLAS_TILE_CANOPY: Vector2i = Vector2i(6, 0)
const ATLAS_TILE_SKYBRIDGE: Vector2i = Vector2i(7, 0)
const ATLAS_TILE_WATER: Vector2i = Vector2i(8, 0)
const ATLAS_TILE_PATH_STEP: Vector2i = Vector2i(9, 0)
const ANIMATED_TILE_FRAMES: int = 4
const ANIMATED_TILE_FRAME_SEC: float = 0.35

const CUSTOM_TILE_PATHS: Dictionary = {
	"grass": "res://assets/tiles/grass_bw2.png",
	"road": "res://assets/tiles/stone_ruin_bw2.png",
	"conduit": "res://assets/tiles/temple_wall_bw2.png",
	"cliff": "res://assets/tiles/cliff_rock_bw2.png",
	"bridge": "res://assets/tiles/bridge_planks_bw2.png",
	"water": "res://assets/tiles/water_bw2.png",
	"fern": "res://assets/buildings/bw2_fern_prop.png",
	"sheet": "res://assets/tiles/bw2_mesozoic_tileset_sheet.png",
}

static var _raw_tile_images: Dictionary = {}
static var _biome_tileset_cache: Dictionary = {}

const BIOME_PALETTES: Dictionary = {
	"triassic_town": {
		"ground_a": Color(0.24, 0.30, 0.22),
		"ground_b": Color(0.21, 0.27, 0.19),
		"road": Color(0.36, 0.34, 0.32),
		"conduit": Color(1.0, 0.69, 0.13),
		"grass": Color(0.18, 0.44, 0.22),
		"cliff": Color(0.18, 0.15, 0.16),
		"canopy": Color(0.14, 0.34, 0.18),
		"accent": Color(1.0, 0.69, 0.13),
	},
	"volcanic_caldera": {
		"ground_a": Color(0.24, 0.18, 0.17),
		"ground_b": Color(0.20, 0.15, 0.14),
		"road": Color(0.33, 0.28, 0.27),
		"conduit": Color(1.0, 0.44, 0.16),
		"grass": Color(0.34, 0.22, 0.14),
		"cliff": Color(0.13, 0.10, 0.11),
		"canopy": Color(0.26, 0.16, 0.13),
		"accent": Color(1.0, 0.46, 0.16),
	},
	"jurassic_hub": {
		"ground_a": Color(0.17, 0.32, 0.22),
		"ground_b": Color(0.14, 0.28, 0.19),
		"road": Color(0.28, 0.33, 0.38),
		"conduit": Color(0.0, 0.90, 1.0),
		"grass": Color(0.12, 0.46, 0.26),
		"cliff": Color(0.13, 0.19, 0.22),
		"canopy": Color(0.09, 0.36, 0.20),
		"accent": Color(0.0, 0.90, 1.0),
	},
	"jurassic_canopy": {
		"ground_a": Color(0.14, 0.34, 0.19),
		"ground_b": Color(0.12, 0.30, 0.17),
		"road": Color(0.32, 0.28, 0.22),
		"conduit": Color(0.32, 0.96, 0.54),
		"grass": Color(0.09, 0.48, 0.22),
		"cliff": Color(0.12, 0.22, 0.14),
		"canopy": Color(0.07, 0.32, 0.14),
		"accent": Color(0.32, 0.96, 0.54),
	},
	"storm_lattice": {
		"ground_a": Color(0.18, 0.22, 0.30),
		"ground_b": Color(0.15, 0.19, 0.27),
		"road": Color(0.28, 0.34, 0.44),
		"conduit": Color(0.24, 0.92, 1.0),
		"grass": Color(0.18, 0.30, 0.42),
		"cliff": Color(0.10, 0.13, 0.20),
		"canopy": Color(0.13, 0.20, 0.32),
		"accent": Color(0.24, 0.92, 1.0),
	},
	"kpg_spire": {
		"ground_a": Color(0.20, 0.14, 0.20),
		"ground_b": Color(0.17, 0.12, 0.18),
		"road": Color(0.30, 0.24, 0.32),
		"conduit": Color(1.0, 0.36, 0.44),
		"grass": Color(0.30, 0.16, 0.24),
		"cliff": Color(0.10, 0.08, 0.12),
		"canopy": Color(0.22, 0.11, 0.18),
		"accent": Color(1.0, 0.36, 0.44),
	},
	"citadel_obsidian": {
		"ground_a": Color(0.14, 0.16, 0.22),
		"ground_b": Color(0.12, 0.14, 0.20),
		"road": Color(0.26, 0.28, 0.36),
		"conduit": Color(1.0, 0.84, 0.26),
		"grass": Color(0.18, 0.24, 0.34),
		"cliff": Color(0.08, 0.09, 0.14),
		"canopy": Color(0.15, 0.17, 0.26),
		"accent": Color(1.0, 0.84, 0.26),
	},
	"prism_coast": {
		"ground_a": Color(0.20, 0.32, 0.36),
		"ground_b": Color(0.17, 0.28, 0.33),
		"road": Color(0.34, 0.40, 0.44),
		"conduit": Color(0.18, 0.94, 1.0),
		"grass": Color(0.16, 0.44, 0.42),
		"cliff": Color(0.10, 0.18, 0.24),
		"canopy": Color(0.12, 0.34, 0.36),
		"accent": Color(0.18, 0.94, 1.0),
	},
	"glacier_vault": {
		"ground_a": Color(0.28, 0.38, 0.46),
		"ground_b": Color(0.24, 0.34, 0.42),
		"road": Color(0.38, 0.48, 0.56),
		"conduit": Color(0.46, 0.94, 1.0),
		"grass": Color(0.22, 0.42, 0.52),
		"cliff": Color(0.14, 0.22, 0.30),
		"canopy": Color(0.18, 0.32, 0.44),
		"accent": Color(0.46, 0.94, 1.0),
	},
	"umbra_distortion": {
		"ground_a": Color(0.16, 0.12, 0.24),
		"ground_b": Color(0.13, 0.10, 0.21),
		"road": Color(0.26, 0.20, 0.36),
		"conduit": Color(0.84, 0.42, 1.0),
		"grass": Color(0.24, 0.16, 0.38),
		"cliff": Color(0.08, 0.06, 0.14),
		"canopy": Color(0.18, 0.10, 0.28),
		"accent": Color(0.84, 0.42, 1.0),
	},
}

@export_group("Zone Identity")
@export var zone_id: String = "basalt_haven"
@export var display_name: String = "Basalt Haven"
@export var subtitle: String = "Triassic Frontier Town"
@export_enum("Triassic", "Jurassic", "Cretaceous") var era_theme: String = "Triassic"
@export_enum("triassic_town", "volcanic_caldera", "jurassic_hub", "jurassic_canopy", "storm_lattice", "kpg_spire", "citadel_obsidian", "prism_coast", "glacier_vault", "umbra_distortion") var biome_palette: String = "triassic_town"
@export var habitat_id: String = "cycad_trail"
@export var lighting_preset: String = ""
@export var arena_theme: String = ""
@export var default_spawn_id: String = "BasaltHavenSpawn"
@export var is_fusion_region: bool = false

@export_group("Map Dimensions (16x16 Tiles)")
@export var map_tiles_w: int = 44
@export var map_tiles_h: int = 32
@export var use_skybridge_roads: bool = false
@export var force_2d_bw2_view: bool = false
@export var pixel_font: Font

static var force_2d_bw2_zones: PackedStringArray = PackedStringArray()

var canonical_habitat_id: String = "triassic_basin"
var habitat_ambience: HabitatAmbience = null
var habitat_landmark_count: int = 0

var ground_layer: TileMapLayer = null
var detail_layer: TileMapLayer = null
var roof_canopy_layer: TileMapLayer = null
var ysort_entities: Node2D = null
var spawns_root: Node2D = null
var warps_root: Node2D = null
var player: OverworldPlayer = null
var follower: OverworldFollowerDinosaur = null
var atmosphere: OverworldAtmosphere = null
var field_gear_hud: FieldGearHUD = null
var pause_menu: OverworldPauseMenu = null
var fishing_manager: FishingManager = null
var wild_spawner: OverworldWildSpawner = null
var active_camera: Camera2D = null
var hd2d_stage: HD2DOverworldStage = null
const HD2D_VERTICAL_SLICE_ZONES: PackedStringArray = [
	"basalt_haven", "route_1", "ochrebasin", "fernhollow", "sparkcrag_city",
	"amberlink_hub", "tideglass_cove", "cycad_spire", "rimwatch_camp",
	"frosthearth", "ashcradle", "bogstilt", "drakeperch", "geyserwind_hall",
	"caldera_flats", "fernwood_canopy", "kpg_central_spire", "epoch_citadel",
	"route_rest_canopy", "route_rest_mirewatch", "storm_glass_lattice",
	"glacier_vault", "apex_distortion_spire", "caldera_arch", "umbra_crypt",
	"prism_shoreline", "splice_port", "helix_atoll",
]
const TOWN_HUB_ZONE_IDS: PackedStringArray = [
	"bellwick",
	"basalt_haven", "ochrebasin", "sparkcrag", "sparkcrag_city", "amberlink_hub",
	"epoch_citadel_hub", "splice_port", "fernhollow", "bogstilt",
	"ashcradle", "tideglass_cove", "frosthearth", "cycad_spire",
	"drakeperch", "rimwatch_camp", "geyserwind_hall",
	"route_rest_mirewatch", "route_rest_canopy",
]
const CONTROL_HINT_LAND: String = "[WASD] Move • [Shift] Run • [Ctrl] Sneak • [E] Interact • [M] Map • [ESC] Menu"
const CONTROL_HINT_FISH: String = "[WASD] Move • [Shift] Run • [F] Fish • [E] Interact • [M] Map • [ESC] Menu"

var _world_map_popup: WorldMapPopup = null
var _hud_layer: CanvasLayer = null
var _banner_panel: Control = null
var _hint_bar: Control = null
var _last_fish_hint_active: int = -1
var _minimap_canvas: Control = null
var _paleodex_radar: PaleodexRadarUI = null
var _ecosystem_hud_box: VBoxContainer = null
var _combo_pill: PanelContainer = null
var _combo_pill_lbl: Label = null
var _lure_pill: PanelContainer = null
var _lure_pill_lbl: Label = null
var _repel_pill: PanelContainer = null
var _repel_pill_lbl: Label = null
var _repel_reuse_panel: PanelContainer = null
var _repel_reuse_item_id: String = ""
var _sneak_pill: PanelContainer = null
var _bike_pill: PanelContainer = null
var _reg_key_pill: PanelContainer = null
var _reg_key_ico: TextureRect = null
var _reg_key_lbl: Label = null
var _autorun_pill: PanelContainer = null
var _toast_panel: PanelContainer = null
var _toast_lbl: Label = null
var _toast_tween: Tween = null
var _forced_radar_target: Node2D = null
var _tile_set_cache: TileSet = null
var _boundary_body: StaticBody2D = null
var using_custom_tile_art: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("overworld_zones"):
		add_to_group("overworld_zones")

	canonical_habitat_id = HabitatLandmarkKit.resolve_canonical_habitat(zone_id, biome_palette, habitat_id)
	_ensure_layers()
	_build_biome_tileset()
	_paint_tilemap_layers()
	_build_map_boundaries()
	LivingTownsPopulator.populate_zone(self)
	_mount_clinic_seating()
	if GagEncounterManager != null:
		GagEncounterManager.spawn_zone_gags(self)
	_validate_all_ambient_creature_spawns()
	_setup_player_and_follower()
	_setup_camera()
	_setup_atmosphere_and_hud()
	StoryDirector.populate_zone_story_actors(self)
	_ensure_rimwatch_specialist_npc()
	_setup_wild_spawner()
	OverworldVisualPolisher2D.enhance_zone(self)
	_mount_hd2d_stage_if_enabled()
	_sync_world_state_and_audio()
	# Roamers move at zone entry. Place them only after the new route has been recorded.
	if is_instance_valid(wild_spawner):
		wild_spawner.place_route_roamers()
	call_deferred("_consume_pending_post_battle_dialogue")

	zone_ready.emit(zone_id)


func _ensure_rimwatch_specialist_npc() -> void:
	if ysort_entities == null:
		return
	var zid := zone_id.strip_edges().to_lower()
	if zid != "epoch_citadel" and zid != "epoch_citadel_approach" and zid != "rimwatch_camp":
		return
	if ysort_entities.get_node_or_null("RimwatchTrainingSpecialist") != null:
		return
	var spec := _RimwatchSpecialistNPC.new()
	spec.name = "RimwatchTrainingSpecialist"
	spec.position = Vector2(328.0, 224.0) if zid == "rimwatch_camp" else Vector2(210.0, 224.0)
	ysort_entities.add_child(spec)


class _RimwatchSpecialistNPC extends StaticBody2D:
	var _active_shop: RimwatchTrainingShop = null
	var _active_player: OverworldPlayer = null

	func _ready() -> void:
		collision_layer = 4
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(14.0, 12.0)
		col.shape = sh
		add_child(col)
		var spr := BW2CharacterSprite.new()
		spr.name = "SpecialistSprite"
		spr.target_height_px = 28.0
		add_child(spr)
		spr.set_character_role("grand_warden_aurelius")
		spr.set_facing_dir(Vector2.DOWN)

	func interact(p: OverworldPlayer = null) -> Dictionary:
		if is_instance_valid(_active_shop):
			return { "ok": true, "shop": _active_shop }
		_active_player = p
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(true)
		var ps := ResourceLoader.load("res://ui/rimwatch_training_shop.tscn") as PackedScene
		_active_shop = (ps.instantiate() as RimwatchTrainingShop) if ps != null else RimwatchTrainingShop.new()
		_active_shop.closed.connect(func() -> void:
			_active_shop = null
			if is_instance_valid(_active_player):
				_active_player.set_movement_locked(false)
			_active_player = null
		)
		add_child(_active_shop)
		return { "ok": true, "shop": _active_shop }


func _setup_wild_spawner() -> void:
	if ysort_entities == null:
		return
	var has_grass_zone := false
	for ch in ysort_entities.get_children():
		if ch is HabitatEncounterZone:
			has_grass_zone = true
			break
	var has_persisted_shiny := GameState != null and GameState.has_persistent_overworld_shinies_for_zone(zone_id)
	var on_route := not RoamingLegendaryManager.canonicalize_route_id(zone_id).is_empty()
	if not has_grass_zone and not has_persisted_shiny and not on_route:
		return
	wild_spawner = OverworldWildSpawner.new()
	wild_spawner.name = "OverworldWildSpawner"
	add_child(wild_spawner)
	wild_spawner.setup_for_zone(self)


func _mount_hd2d_stage_if_enabled() -> void:
	if force_2d_bw2_view or force_2d_bw2_zones.has(zone_id):
		OverworldVisualPolisher2D.mount_2d_world_environment(self)
		return
	# Hide flat 2D visual layers while preserving authoritative 2D collision/warp/NPC logic
	OverworldVisualPolisher2D.hide_for_hd2d_stage(self)
	if is_instance_valid(ground_layer):
		ground_layer.visible = false
	if is_instance_valid(detail_layer):
		detail_layer.visible = false
	if is_instance_valid(roof_canopy_layer):
		roof_canopy_layer.visible = false
	if is_instance_valid(ysort_entities):
		ysort_entities.modulate.a = 0.0
	if is_instance_valid(atmosphere):
		atmosphere.visible = false
	if is_instance_valid(habitat_ambience):
		habitat_ambience.visible = false
	var sky_gl := get_node_or_null("SkyGliderAmbient")
	if sky_gl is CanvasItem:
		(sky_gl as CanvasItem).modulate.a = 0.0
	var era_mod := get_node_or_null("EraLightingTint")
	if era_mod is CanvasItem:
		(era_mod as CanvasItem).visible = false
	for ch in get_children():
		if ch is Sprite2D:
			(ch as Sprite2D).visible = false
		elif ch is Node2D and (ch.name.begins_with("HabitatLandmark") or ch.name.to_lower().contains("chrono_rift_pad") or ch.name.to_lower().contains("waterfall_backdrop")):
			(ch as Node2D).visible = false

	hd2d_stage = HD2DOverworldStage.new()
	hd2d_stage.name = "HD2DOverworldStage"
	add_child(hd2d_stage)
	hd2d_stage.setup_from_zone(self)


func _process(delta: float) -> void:
	if is_instance_valid(roof_canopy_layer) and is_instance_valid(player):
		var pt := Vector2i(
			int(floor(player.global_position.x / float(TILE_SIZE))),
			int(floor(player.global_position.y / float(TILE_SIZE)))
		)
		var under_canopy := (
			roof_canopy_layer.get_cell_source_id(pt) != -1
			or roof_canopy_layer.get_cell_source_id(pt + Vector2i(0, -1)) != -1
		)
		var target_alpha := 0.40 if under_canopy else 1.0
		roof_canopy_layer.modulate.a = move_toward(roof_canopy_layer.modulate.a, target_alpha, delta * 4.5)


	if is_instance_valid(_minimap_canvas):
		_minimap_canvas.queue_redraw()
	refresh_context_control_hint()
	_update_paleodex_radar_and_sneak()


func get_map_pixel_size() -> Vector2:
	return Vector2(float(map_tiles_w * TILE_SIZE), float(map_tiles_h * TILE_SIZE))


func get_building_exclusion_rects(extra_margin_px: float = 6.0) -> Array[Rect2]:
	## Returns 2D Rect2 exclusion bounds covering every OverworldBuilding's solid footprint + roof canopy/overhang.
	var rects: Array[Rect2] = []
	if not is_instance_valid(ysort_entities):
		return rects
	for ch in ysort_entities.get_children():
		if ch is OverworldBuilding and is_instance_valid(ch):
			var b := ch as OverworldBuilding
			rects.append(b.get_roof_and_footprint_exclusion_rect(extra_margin_px))
	return rects


func is_tile_walkable_for_spawn(pos_2d: Vector2) -> bool:
	## Returns true iff pos_2d sits inside playable map bounds on a walkable land/path tile (never cliff or water).
	var tx: int = int(floor(pos_2d.x / float(TILE_SIZE)))
	var ty: int = int(floor(pos_2d.y / float(TILE_SIZE)))
	if tx < 2 or tx >= map_tiles_w - 2 or ty < 2 or ty >= map_tiles_h - 2:
		return false
	if is_instance_valid(ground_layer):
		var atlas := ground_layer.get_cell_atlas_coords(Vector2i(tx, ty))
		if atlas == ATLAS_TILE_CLIFF or atlas == ATLAS_TILE_WATER:
			return false
	return true


func is_point_blocked_for_creature_spawn(pos_2d: Vector2, ignore_node: Node = null, extra_margin_px: float = 6.0) -> bool:
	## Returns true if pos_2d is on a non-walkable tile, inside any building footprint/roof Rect2,
	## or overlapping any solid StaticBody2D prop/collider in this zone.
	if not is_tile_walkable_for_spawn(pos_2d):
		return true
	for brect in get_building_exclusion_rects(extra_margin_px):
		if brect.has_point(pos_2d):
			return true
	if is_instance_valid(ysort_entities):
		var clearance: float = 4.0
		for ch in ysort_entities.get_children():
			if ch == ignore_node or not is_instance_valid(ch):
				continue
			if ch is OverworldBuilding:
				continue # Already checked with full roof + footprint exclusion rect above
			if ch is StaticBody2D:
				var sb := ch as StaticBody2D
				if sb.collision_layer == 0:
					continue
				for sub in sb.get_children():
					if sub is CollisionShape2D:
						var col := sub as CollisionShape2D
						if col.disabled or col.shape == null:
							continue
						var ctr: Vector2 = sb.position + col.position
						if col.shape is RectangleShape2D:
							var sz: Vector2 = (col.shape as RectangleShape2D).size + Vector2(clearance * 2.0, clearance * 2.0)
							var r := Rect2(ctr - sz * 0.5, sz)
							if r.has_point(pos_2d):
								return true
						elif col.shape is CircleShape2D:
							var rad: float = (col.shape as CircleShape2D).radius + clearance
							if pos_2d.distance_to(ctr) <= rad:
								return true
	return false


func find_nearest_walkable_ground_pos(
	origin_2d: Vector2,
	ignore_node: Node = null,
	max_radius_px: float = 176.0,
	prefer_rect: Rect2 = Rect2()
) -> Vector2:
	## Relocates any blocked/roof-overlapping spawn coordinate to the nearest unobstructed walkable grass/path tile.
	var has_pref: bool = prefer_rect.size.x > 12.0 and prefer_rect.size.y > 12.0
	if not is_point_blocked_for_creature_spawn(origin_2d, ignore_node):
		if not has_pref or prefer_rect.has_point(origin_2d):
			return origin_2d

	# Search expanding concentric rings favoring south/front-yard walkable tiles first, snapping cleanly to pixel centers.
	var search_passes: Array[bool] = []
	if has_pref:
		search_passes.append(true)
	search_passes.append(false)
	for enforce_pref in search_passes:
		var r: float = 12.0
		while r <= max_radius_px:
			var steps: int = 16 if r <= 64.0 else 24
			for i in range(steps):
				# Start at PI*0.5 (south / front yard) so creatures pushed off roofs step into the sunny yard first!
				var ang: float = PI * 0.5 + (float(i) / float(steps)) * TAU
				var cand := Vector2(
					round(origin_2d.x + cos(ang) * r),
					round(origin_2d.y + sin(ang) * r)
				)
				if enforce_pref and not prefer_rect.has_point(cand):
					continue
				if not is_point_blocked_for_creature_spawn(cand, ignore_node):
					return cand
			r += 10.0

	# Last-resort fallback: scan walkable tile centers inside playable map bounds closest to origin_2d
	var best_pt := origin_2d
	var best_d2 := INF
	for ty in range(3, map_tiles_h - 3):
		for tx in range(3, map_tiles_w - 3):
			var pt := Vector2((float(tx) + 0.5) * float(TILE_SIZE), (float(ty) + 0.5) * float(TILE_SIZE))
			if is_point_blocked_for_creature_spawn(pt, ignore_node):
				continue
			var d2 := origin_2d.distance_squared_to(pt)
			if d2 < best_d2:
				best_d2 = d2
				best_pt = pt
	return best_pt


func _validate_all_ambient_creature_spawns() -> void:
	if not is_instance_valid(ysort_entities):
		return
	for ch in ysort_entities.get_children():
		if ch is AmbientTownCreature and is_instance_valid(ch):
			(ch as AmbientTownCreature).validate_and_relocate_spawn(self)


func _ensure_layers() -> void:
	ground_layer = get_node_or_null("GroundLayer") as TileMapLayer
	if ground_layer == null:
		ground_layer = TileMapLayer.new()
		ground_layer.name = "GroundLayer"
		add_child(ground_layer)
	ground_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground_layer.z_index = -10

	detail_layer = get_node_or_null("DetailLayer") as TileMapLayer
	if detail_layer == null:
		detail_layer = TileMapLayer.new()
		detail_layer.name = "DetailLayer"
		add_child(detail_layer)
	detail_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	detail_layer.z_index = -5

	ysort_entities = get_node_or_null("YSortEntities") as Node2D
	if ysort_entities == null:
		ysort_entities = Node2D.new()
		ysort_entities.name = "YSortEntities"
		add_child(ysort_entities)
	ysort_entities.y_sort_enabled = true
	ysort_entities.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ysort_entities.z_index = 0

	roof_canopy_layer = get_node_or_null("RoofCanopyLayer") as TileMapLayer
	if roof_canopy_layer == null:
		roof_canopy_layer = TileMapLayer.new()
		roof_canopy_layer.name = "RoofCanopyLayer"
		add_child(roof_canopy_layer)
	roof_canopy_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	roof_canopy_layer.z_index = 12

	spawns_root = get_node_or_null("SpawnMarkers") as Node2D
	if spawns_root == null:
		spawns_root = get_node_or_null("Spawns") as Node2D
	if spawns_root == null:
		spawns_root = Node2D.new()
		spawns_root.name = "SpawnMarkers"
		add_child(spawns_root)

	warps_root = get_node_or_null("Warps") as Node2D
	if warps_root == null:
		warps_root = Node2D.new()
		warps_root.name = "Warps"
		add_child(warps_root)

	# Snap all spawn markers, warp/transition portals, and collision shapes to integer pixel coordinates
	for sp in spawns_root.get_children():
		if sp is Node2D:
			(sp as Node2D).position = (sp as Node2D).position.round()
	for wp in warps_root.get_children():
		if wp is Node2D:
			(wp as Node2D).position = (wp as Node2D).position.round()
			for sub in wp.get_children():
				if sub is CollisionShape2D:
					(sub as CollisionShape2D).position = (sub as CollisionShape2D).position.round()


func _get_palette() -> Dictionary:
	return HabitatLandmarkKit.get_habitat_palette(canonical_habitat_id)


func _get_custom_tile_image(tile_key: String) -> Image:
	if _raw_tile_images.has(tile_key):
		return _raw_tile_images[tile_key] as Image
	var path := str(CUSTOM_TILE_PATHS.get(tile_key, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		_raw_tile_images[tile_key] = null
		return null
	var tex := ResourceLoader.load(path) as Texture2D
	if tex == null:
		_raw_tile_images[tile_key] = null
		return null
	var src_img := tex.get_image()
	if src_img == null or src_img.is_empty():
		_raw_tile_images[tile_key] = null
		return null
	var copy_img := src_img.duplicate() as Image
	if copy_img.is_compressed():
		copy_img.decompress()
	if copy_img.get_format() != Image.FORMAT_RGBA8:
		copy_img.convert(Image.FORMAT_RGBA8)
	_raw_tile_images[tile_key] = copy_img
	return copy_img


func _blit_tinted_tile(
	atlas_img: Image,
	tile_index: int,
	src_img: Image,
	target_tint: Color,
	tint_blend: float,
	src_rect: Rect2i = Rect2i(),
	alpha_override: float = -1.0,
	brightness_boost: float = 1.0,
	row_index: int = 0
) -> bool:
	if src_img == null or src_img.is_empty():
		return false
	var patch: Image
	if src_rect.size.x > 0 and src_rect.size.y > 0:
		var clamped := src_rect.intersection(Rect2i(Vector2i.ZERO, src_img.get_size()))
		if clamped.size.x <= 0 or clamped.size.y <= 0:
			return false
		patch = src_img.get_region(clamped)
	else:
		patch = src_img.duplicate() as Image
	patch.resize(TILE_SIZE, TILE_SIZE, Image.INTERPOLATE_NEAREST)

	var start_x: int = tile_index * TILE_SIZE
	var start_y: int = row_index * TILE_SIZE
	for py in range(TILE_SIZE):
		for px in range(TILE_SIZE):
			var c := patch.get_pixel(px, py)
			if c.a < 0.08:
				atlas_img.set_pixel(start_x + px, start_y + py, Color(0, 0, 0, 0))
				continue
			# Preserve luminance shading detail from the custom pixel tile while harmonizing to habitat palette
			var lum := clampf(c.r * 0.299 + c.g * 0.587 + c.b * 0.114, 0.08, 1.0)
			var shaded_target := Color(
				clampf(target_tint.r * (0.55 + lum * 0.90), 0.0, 1.0),
				clampf(target_tint.g * (0.55 + lum * 0.90), 0.0, 1.0),
				clampf(target_tint.b * (0.55 + lum * 0.90), 0.0, 1.0),
				c.a
			)
			var out_c := c.lerp(shaded_target, clampf(tint_blend, 0.0, 1.0))
			if not is_equal_approx(brightness_boost, 1.0):
				out_c = Color(
					clampf(out_c.r * brightness_boost, 0.0, 1.0),
					clampf(out_c.g * brightness_boost, 0.0, 1.0),
					clampf(out_c.b * brightness_boost, 0.0, 1.0),
					out_c.a
				)
			if alpha_override >= 0.0:
				out_c.a = minf(out_c.a, alpha_override)
			atlas_img.set_pixel(start_x + px, start_y + py, out_c)
	return true


func _build_biome_tileset() -> void:
	var cache_key := "%s|%s|%s" % [canonical_habitat_id, biome_palette.strip_edges().to_lower(), "sky" if use_skybridge_roads else "road"]
	if _biome_tileset_cache.has(cache_key):
		var cached: Dictionary = _biome_tileset_cache[cache_key] as Dictionary
		_tile_set_cache = cached["tileset"] as TileSet
		using_custom_tile_art = bool(cached.get("custom", false))
		ground_layer.tile_set = _tile_set_cache
		detail_layer.tile_set = _tile_set_cache
		roof_canopy_layer.tile_set = _tile_set_cache
		return

	var pal := _get_palette()
	# 10 columns x 4 animation rows (160x64 nearest-neighbor RGBA8) for 0.35s stepped animations
	var img := Image.create(TILE_SIZE * 10, TILE_SIZE * ANIMATED_TILE_FRAMES, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var ground_a: Color = pal["ground_a"] as Color
	var ground_b: Color = pal["ground_b"] as Color
	var road: Color = pal["road"] as Color
	var road_border: Color = pal.get("road_border", road.darkened(0.28)) as Color
	var conduit: Color = pal["conduit"] as Color
	var grass: Color = pal["grass"] as Color
	var cliff: Color = pal["cliff"] as Color
	var canopy: Color = pal["canopy"] as Color
	var water_col: Color = pal.get("water", Color("#2C8EC4")) as Color
	var water_foam: Color = pal.get("water_foam", Color("#D8F8FF")) as Color
	var accent: Color = pal["accent"] as Color

	var grass_src := _get_custom_tile_image("grass")
	var road_src := _get_custom_tile_image("road")
	var conduit_src := _get_custom_tile_image("conduit")
	var cliff_src := _get_custom_tile_image("cliff")
	var bridge_src := _get_custom_tile_image("bridge")
	var water_src := _get_custom_tile_image("water")
	var fern_src := _get_custom_tile_image("fern")
	var custom_tiles_loaded: int = 0

	# Tile 0: Base Ground harmonized sharply to the 8-habitat palette (100% pure habitat hue for non-lush biomes!)
	var is_lush_habitat := canonical_habitat_id in ["triassic_basin", "amber_canopy"]
	var ground_blend := 0.45 if is_lush_habitat else 1.0
	if _blit_tinted_tile(img, 0, grass_src, ground_a, ground_blend, Rect2i(), -1.0, 0.98, 0):
		custom_tiles_loaded += 1
	else:
		_fill_tile(img, 0, ground_a, 0)
		for py in range(TILE_SIZE):
			for px in range(TILE_SIZE):
				if ((px * 7 + py * 13) % 19) == 0:
					img.set_pixel(px, py, ground_a.lightened(0.08))
				elif ((px * 11 + py * 5) % 23) == 0:
					img.set_pixel(px, py, ground_a.darkened(0.10))

	# Tile 1: Habitat Alt Ground (subtle weathered wildflowers / basalt cinders / shells / frost / stone dust)
	if _blit_tinted_tile(img, 1, grass_src, ground_b, ground_blend, Rect2i(), -1.0, 1.0, 0):
		custom_tiles_loaded += 1
	else:
		_fill_tile(img, 1, ground_b, 0)
	var fl_a: Color = Color("#5CA648")
	var fl_b: Color = Color("#EAE09C")
	match canonical_habitat_id:
		"volcanic_caldera":
			fl_a = Color("#594648")
			fl_b = Color("#8E4626")
		"glacial_ridge":
			fl_a = Color("#DCEEF8")
			fl_b = Color("#8CBCD6")
		"coastal_lagoon":
			fl_a = Color("#EDE0C4")
			fl_b = Color("#D69E76")
		"obsidian_badlands":
			fl_a = Color("#466D8A")
			fl_b = Color("#343C54")
		"chrono_ossuary":
			fl_a = Color("#4D3E6E")
			fl_b = Color("#7A6A58")
		_:
			pass
	img.set_pixel(TILE_SIZE + 4, 5, fl_a)
	img.set_pixel(TILE_SIZE + 5, 5, fl_b)
	img.set_pixel(TILE_SIZE + 4, 6, ground_a.darkened(0.24))
	img.set_pixel(TILE_SIZE + 11, 11, fl_b)
	img.set_pixel(TILE_SIZE + 12, 11, fl_a)
	img.set_pixel(TILE_SIZE + 11, 12, ground_a.darkened(0.24))

	# Tile 2: Staggered Carved Weathered Flagstone / Cobble Road (organic stone courses matching Route 1!)
	if _blit_tinted_tile(img, 2, road_src, road, 0.82, Rect2i(), -1.0, 0.96, 0):
		custom_tiles_loaded += 1
	else:
		_fill_tile(img, 2, road, 0)
	var mortar_c: Color = road.darkened(0.42)
	var stone_hi: Color = road.lightened(0.14)
	var stone_mid: Color = road.darkened(0.05)
	var stone_sh: Color = road.darkened(0.20)
	var moss_hint: Color = grass.darkened(0.18) if is_lush_habitat else road.darkened(0.32)
	for py in range(TILE_SIZE):
		for px in range(TILE_SIZE):
			var ox2: int = TILE_SIZE * 2 + px
			var base_p := img.get_pixel(ox2, py)
			# Two staggered stone flagstone courses (rows 0..7 split at x=8; rows 8..15 split at x=3 & x=12)
			var is_h_seam := (py == 7 or py == 15)
			var is_v_seam := ((py < 7 and (px == 0 or px == 8)) or (py > 7 and (px == 3 or px == 12)))
			if is_h_seam or is_v_seam:
				var mcol := moss_hint if (is_lush_habitat and ((px * 5 + py * 3) % 7 == 0)) else mortar_c
				img.set_pixel(ox2, py, base_p.lerp(mcol, 0.78))
			elif py == 0 or py == 8:
				# Crisp sunlit top bevel along each flagstone slab
				img.set_pixel(ox2, py, base_p.lerp(stone_hi, 0.52))
			elif py == 6 or py == 14:
				# Grounded bottom bevel shade
				img.set_pixel(ox2, py, base_p.lerp(stone_sh, 0.45))
			else:
				# Per-stone subtle tonal shift + micro grain so slabs look hand-laid
				var slab_id := (0 if px < 8 else 1) if py < 7 else (2 if px < 3 else (3 if px < 12 else 4))
				var slab_tint := stone_hi if (slab_id == 1 or slab_id == 3) else stone_mid
				var grain := ((px * 11 + py * 7 + slab_id * 5) % 13) == 0
				var c_out := base_p.lerp(slab_tint, 0.30)
				if grain:
					c_out = c_out.darkened(0.09)
				img.set_pixel(ox2, py, c_out)

	# Tile 3: ANIMATED 4-frame (0.35s) Habitat Conduit / Recessed Magma Fissure / Runic Stone Trim
	var conduit_loaded := false
	for frame in range(ANIMATED_TILE_FRAMES):
		var sy3: int = frame * TILE_SIZE
		if _blit_tinted_tile(img, 3, road_src, road.darkened(0.28), 0.92, Rect2i(), -1.0, 0.88, frame):
			conduit_loaded = true
		else:
			_fill_tile(img, 3, road.darkened(0.28), frame)
		var pulse_bright := conduit.lightened(0.12 + (0.18 if frame in [1, 2] else 0.0))
		var pulse_core := Color("#FFF6C4") if frame in [1, 2] else pulse_bright
		if canonical_habitat_id == "volcanic_caldera":
			# Recessed molten-magma fissure carved deeply into charred volcanic basalt flagstones
			var char_rim := Color("#23191B")
			var char_lip := Color("#3D2C2E")
			var cleft_deep := Color("#160D0F")
			var magma_dark := Color("#A82208")
			var magma_mid := Color("#EA4E0E")
			var magma_hot := Color("#FFA62B")
			var magma_core := Color("#FFF2AE") if frame in [1, 2] else Color("#FFD166")
			# Scorched dark stone rim + subtle flagstone joints framing the recessed crack
			for py_v in range(TILE_SIZE):
				for px_v in range(TILE_SIZE):
					var oxv: int = TILE_SIZE * 3 + px_v
					var base_v := img.get_pixel(oxv, sy3 + py_v)
					if py_v == 0 or py_v == 15 or px_v == 7:
						img.set_pixel(oxv, sy3 + py_v, base_v.lerp(char_rim, 0.65))
			for px in range(TILE_SIZE):
				var ox3: int = TILE_SIZE * 3 + px
				var jag_y: int = clampi(7 + (1 if ((px / 3) % 2 == 0) else -1) + (1 if (px in [5, 6, 12, 13]) else 0), 4, 11)
				var phase_hit: bool = ((px + frame * 4) % 8) < 4
				var hot_knot: bool = ((px + frame * 3) % 7) == 0
				# Warm heat-scorched stone bevel above & below cleft
				img.set_pixel(ox3, sy3 + jag_y - 3, char_lip)
				img.set_pixel(ox3, sy3 + jag_y - 2, cleft_deep)
				# Recessed molten lava trough
				img.set_pixel(ox3, sy3 + jag_y - 1, magma_mid if phase_hit else magma_dark)
				img.set_pixel(ox3, sy3 + jag_y, magma_core if hot_knot else (magma_hot if phase_hit else magma_mid))
				img.set_pixel(ox3, sy3 + jag_y + 1, magma_dark if not phase_hit else magma_mid)
				# Dark basalt crust shadow lip below fissure
				img.set_pixel(ox3, sy3 + jag_y + 2, cleft_deep)
				img.set_pixel(ox3, sy3 + jag_y + 3, char_rim)
		elif canonical_habitat_id == "chrono_ossuary":
			# Toned-down recessed carved-slate runic stone trim with soft muted amethyst & antique-gold pulse
			var trim_hi := Color("#463C5E")
			var trim_base := Color("#2B233D")
			var groove_sh := Color("#161124")
			var rune_soft := Color("#6E4B9E")
			var rune_glow := Color("#9E77D6")
			var gold_muted := Color("#A88648")
			var gold_hi := Color("#D8B86A")
			for py_c in range(TILE_SIZE):
				for px_c in range(TILE_SIZE):
					var oxc: int = TILE_SIZE * 3 + px_c
					var c_stone := trim_base
					if py_c == 0 or py_c == 1:
						c_stone = trim_hi if (px_c % 8 != 0) else groove_sh
					elif py_c == 14 or py_c == 15:
						c_stone = groove_sh if (py_c == 15) else trim_base.darkened(0.18)
					elif (px_c == 0 or px_c == 8) and (py_c < 6 or py_c > 9):
						c_stone = groove_sh
					elif ((px_c * 7 + py_c * 11) % 17) == 0:
						c_stone = trim_base.lightened(0.08)
					img.set_pixel(oxc, sy3 + py_c, c_stone)
			# Delicate 2px recessed runic channel along center (zero glaring zebra stripes!)
			for px in range(TILE_SIZE):
				var ox3: int = TILE_SIZE * 3 + px
				var phase_hit: bool = ((px + frame * 4) % 8) < 3
				var is_glyph: bool = (px % 4 == 1) or (px % 4 == 2)
				img.set_pixel(ox3, sy3 + 6, groove_sh)
				img.set_pixel(ox3, sy3 + 9, groove_sh)
				if is_glyph:
					img.set_pixel(ox3, sy3 + 7, rune_glow if phase_hit else rune_soft)
					img.set_pixel(ox3, sy3 + 8, (gold_hi if phase_hit else gold_muted) if (px % 4 == 1) else rune_soft.darkened(0.15))
				else:
					img.set_pixel(ox3, sy3 + 7, groove_sh.lerp(rune_soft, 0.30))
					img.set_pixel(ox3, sy3 + 8, groove_sh)
		else:
			for px in range(TILE_SIZE):
				var ox3: int = TILE_SIZE * 3 + px
				var phase_hit: bool = ((px + frame * 4) % 8) < 4
				if (px % 4) != 0:
					img.set_pixel(ox3, sy3 + 6, conduit.darkened(0.30))
					img.set_pixel(ox3, sy3 + 7, pulse_bright if phase_hit else conduit)
					img.set_pixel(ox3, sy3 + 8, pulse_core if phase_hit else conduit.lightened(0.14))
					img.set_pixel(ox3, sy3 + 9, conduit.darkened(0.30))
	if conduit_loaded:
		custom_tiles_loaded += 1

	# Tile 4: ANIMATED 4-frame (0.35s) Stepped Gen 5 Lush Tall Grass with 1px horizontal sway
	var tg_dark: Color = grass.darkened(0.42)
	var tg_mid: Color = grass.darkened(0.08)
	var tg_hi: Color = grass.lightened(0.22)
	var tg_tip: Color = grass.lightened(0.40)
	var sway_offsets: Array[int] = [0, 1, 0, -1]
	var tuft_anchors: Array[Vector2i] = [
		Vector2i(2, 5), Vector2i(7, 4), Vector2i(12, 5),
		Vector2i(1, 10), Vector2i(6, 10), Vector2i(11, 9),
		Vector2i(3, 15), Vector2i(8, 15), Vector2i(13, 14),
	]
	var grass_loaded := false
	for frame in range(ANIMATED_TILE_FRAMES):
		var sy4: int = frame * TILE_SIZE
		if _blit_tinted_tile(img, 4, grass_src, ground_a.darkened(0.20), ground_blend, Rect2i(), -1.0, 0.94, frame):
			grass_loaded = true
		else:
			_fill_tile(img, 4, ground_a.darkened(0.22), frame)
		var sway_dx: int = sway_offsets[frame]
		for ta in tuft_anchors:
			var tx0: int = ta.x
			var ty0: int = ta.y
			for dx in range(-1, 3):
				var base_px: int = clampi(tx0 + dx, 0, TILE_SIZE - 1)
				var tip_px: int = clampi(tx0 + dx + sway_dx, 0, TILE_SIZE - 1)
				var ox_base: int = TILE_SIZE * 4 + base_px
				var ox_tip: int = TILE_SIZE * 4 + tip_px
				if ty0 < TILE_SIZE:
					img.set_pixel(ox_base, sy4 + ty0, tg_dark)
				if ty0 - 1 >= 0:
					img.set_pixel(ox_base, sy4 + ty0 - 1, tg_dark if (dx == -1 or dx == 2) else tg_mid)
				if ty0 - 2 >= 0 and (dx == 0 or dx == 1):
					img.set_pixel(ox_tip, sy4 + ty0 - 2, tg_hi)
				if ty0 - 3 >= 0 and dx == 0:
					img.set_pixel(ox_tip, sy4 + ty0 - 3, tg_tip)
				if ty0 - 3 >= 0 and dx == 2:
					img.set_pixel(ox_tip, sy4 + ty0 - 3, tg_hi)
				if ty0 - 4 >= 0 and dx == 1:
					img.set_pixel(ox_tip, sy4 + ty0 - 4, tg_tip)
	if grass_loaded:
		custom_tiles_loaded += 1

	# Tile 5: Habitat Cliff / Rim Wall
	if _blit_tinted_tile(img, 5, cliff_src, cliff.lightened(0.16), 0.62, Rect2i(), -1.0, 0.92, 0):
		custom_tiles_loaded += 1
	else:
		_fill_tile(img, 5, cliff, 0)
	for px in range(TILE_SIZE):
		img.set_pixel(TILE_SIZE * 5 + px, 0, cliff.lightened(0.28))
		img.set_pixel(TILE_SIZE * 5 + px, TILE_SIZE - 1, cliff.darkened(0.35))

	# Tile 6: Canopy Overhang harmonized to habitat foliage/ice/basalt
	if _blit_tinted_tile(img, 6, fern_src, canopy, 0.56 if is_lush_habitat else 0.78, Rect2i(), 0.90, 0.90, 0):
		custom_tiles_loaded += 1
	else:
		for py in range(TILE_SIZE):
			for px in range(TILE_SIZE):
				var dx := float(px) - 7.5
				var dy := float(py) - 7.5
				var d := sqrt(dx * dx + dy * dy)
				if d <= 7.2:
					var c := canopy.lightened(0.22) if dy < -1.5 else (canopy if d <= 5.5 else canopy.darkened(0.28))
					c.a = 0.90
					img.set_pixel(TILE_SIZE * 6 + px, py, c)

	# Tile 7: Rope-Bridge / Cedar Stilt Boardwalk / Carved Slate Sanctuary Walkway
	var is_wooden_boardwalk: bool = (not use_skybridge_roads) or (canonical_habitat_id in ["amber_canopy", "triassic_basin", "coastal_lagoon"])
	var bridge_tint: Color = Color("#8C6038") if is_wooden_boardwalk else road.lerp(Color(0.20, 0.20, 0.30), 0.42)
	if not is_wooden_boardwalk:
		# Handcrafted staggered dark-slate sanctuary flagstones (replaces flat striped metal + noisy dots!)
		if _blit_tinted_tile(img, 7, road_src, bridge_tint, 0.85, Rect2i(), -1.0, 0.94, 0):
			custom_tiles_loaded += 1
		else:
			_fill_tile(img, 7, bridge_tint, 0)
		var sb_mortar := bridge_tint.darkened(0.45)
		var sb_hi := bridge_tint.lightened(0.16)
		var sb_sh := bridge_tint.darkened(0.22)
		var sb_rune := conduit.lerp(bridge_tint, 0.58)
		for py7 in range(TILE_SIZE):
			for px7 in range(TILE_SIZE):
				var ox7: int = TILE_SIZE * 7 + px7
				var bp := img.get_pixel(ox7, py7)
				var h_s := (py7 == 7 or py7 == 15)
				var v_s := ((py7 < 7 and (px7 == 0 or px7 == 8)) or (py7 > 7 and (px7 == 4 or px7 == 12)))
				if h_s or v_s:
					img.set_pixel(ox7, py7, bp.lerp(sb_mortar, 0.80))
				elif py7 == 0 or py7 == 8:
					img.set_pixel(ox7, py7, bp.lerp(sb_hi, 0.45))
				elif py7 == 6 or py7 == 14:
					img.set_pixel(ox7, py7, bp.lerp(sb_sh, 0.42))
				elif ((px7 * 9 + py7 * 13) % 19) == 0:
					img.set_pixel(ox7, py7, bp.darkened(0.10))
		# Subtle muted inlaid corner stud (refined architectural trim, never noisy polka dots)
		img.set_pixel(TILE_SIZE * 7 + 1, 1, sb_rune)
		img.set_pixel(TILE_SIZE * 7 + 14, 9, sb_rune)
	else:
		# Weathered cedar stilt-boardwalk planks with staggered plank joints, timber grain & subtle moss tint
		if _blit_tinted_tile(img, 7, bridge_src, bridge_tint, 0.42, Rect2i(), -1.0, 0.96, 0):
			custom_tiles_loaded += 1
		else:
			_fill_tile(img, 7, bridge_tint, 0)
		var plank_gap := Color("#3B2514")
		var plank_hi := Color("#B07E4A")
		var plank_sh := Color("#664324")
		var nail_c := Color("#2F2A2A")
		for py7 in range(TILE_SIZE):
			for px7 in range(TILE_SIZE):
				var ox7: int = TILE_SIZE * 7 + px7
				var bp := img.get_pixel(ox7, py7)
				if py7 == 0 or py7 == 4 or py7 == 8 or py7 == 12:
					img.set_pixel(ox7, py7, bp.lerp(plank_gap, 0.78))
				elif py7 == 1 or py7 == 5 or py7 == 9 or py7 == 13:
					img.set_pixel(ox7, py7, bp.lerp(plank_hi, 0.42))
				elif py7 == 3 or py7 == 7 or py7 == 11 or py7 == 15:
					img.set_pixel(ox7, py7, bp.lerp(plank_sh, 0.36))
				elif px7 == 0 or px7 == TILE_SIZE - 1:
					img.set_pixel(ox7, py7, bp.lerp(plank_gap, 0.52))
				elif ((px7 * 7 + py7 * 5) % 17) == 0:
					img.set_pixel(ox7, py7, bp.darkened(0.10))
		# Subtle iron bolts on cedar boardwalk planks
		for by7 in [2, 10]:
			img.set_pixel(TILE_SIZE * 7 + 2, by7, nail_c)
			img.set_pixel(TILE_SIZE * 7 + TILE_SIZE - 3, by7, nail_c)

	# Tile 8: ANIMATED 4-frame (0.35s) Shoreline Foam / Magma Crust / Waterfall Crest / Geothermal Steam
	var water_loaded := false
	for frame in range(ANIMATED_TILE_FRAMES):
		var sy8: int = frame * TILE_SIZE
		if _blit_tinted_tile(img, 8, water_src, water_col, 0.55, Rect2i(), -1.0, 1.0, frame):
			water_loaded = true
		else:
			_fill_tile(img, 8, water_col, frame)
		var shift_x: int = frame * 3
		for py in range(TILE_SIZE):
			for px in range(TILE_SIZE):
				var ox8: int = TILE_SIZE * 8 + px
				if canonical_habitat_id == "volcanic_caldera":
					# Molten magma crust plates drifting + incandescent yellow bubbles
					if ((px + shift_x) % 8 == 0 or (px + shift_x) % 8 == 1) and (py == 4 or py == 11):
						img.set_pixel(ox8, sy8 + py, water_foam)
					elif ((px * 3 + py * 5 + frame * 2) % 17) == 0:
						img.set_pixel(ox8, sy8 + py, Color("#5A1C0E"))
				elif canonical_habitat_id == "sunken_reef":
					# Cascading white-cyan waterfall crest shimmer + bioluminescent flecks
					if (py == ((frame * 4 + 2) % TILE_SIZE) or py == ((frame * 4 + 10) % TILE_SIZE)) and ((px % 3) != 0):
						img.set_pixel(ox8, sy8 + py, water_foam)
					elif ((px + py + frame) % 11) == 0:
						img.set_pixel(ox8, sy8 + py, Color("#2EC4B6"))
				else:
					# Crisp stepped BW2 shoreline foam & water shimmer ripples
					var wave_x: int = (px + shift_x) % TILE_SIZE
					if (py == 3 and wave_x >= 2 and wave_x <= 6) or (py == 10 and wave_x >= 8 and wave_x <= 12):
						img.set_pixel(ox8, sy8 + py, water_foam)
					elif (py == 4 and wave_x >= 3 and wave_x <= 5) or (py == 11 and wave_x >= 9 and wave_x <= 11):
						img.set_pixel(ox8, sy8 + py, water_col.lightened(0.28))
	if water_loaded:
		custom_tiles_loaded += 1

	# Tile 9: Subtle Stepping-Stone Ground Wear & Trail Framing toward Warden Arenas / Healers / Shrines
	if _blit_tinted_tile(img, 9, grass_src, ground_a, ground_blend, Rect2i(), -1.0, 0.96, 0):
		pass
	else:
		_fill_tile(img, 9, ground_a, 0)
	var stone_a: Color = road.lightened(0.10)
	var stone_b: Color = road_border
	# Two rounded weathered stepping stones embedded in turf
	for r_stone: Rect2i in [Rect2i(2, 3, 6, 5), Rect2i(8, 9, 6, 5)]:
		for sy9 in range(r_stone.position.y, r_stone.position.y + r_stone.size.y):
			for sx9 in range(r_stone.position.x, r_stone.position.x + r_stone.size.x):
				var is_corner: bool = (
					(sx9 == r_stone.position.x or sx9 == r_stone.position.x + r_stone.size.x - 1)
					and (sy9 == r_stone.position.y or sy9 == r_stone.position.y + r_stone.size.y - 1)
				)
				if is_corner:
					continue
				var is_edge: bool = (
					sx9 == r_stone.position.x or sx9 == r_stone.position.x + r_stone.size.x - 1
					or sy9 == r_stone.position.y or sy9 == r_stone.position.y + r_stone.size.y - 1
				)
				img.set_pixel(TILE_SIZE * 9 + sx9, sy9, stone_b if is_edge else stone_a)

	using_custom_tile_art = custom_tiles_loaded >= 6

	var atlas_tex := ImageTexture.create_from_image(img)
	var source := TileSetAtlasSource.new()
	source.texture = atlas_tex
	source.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	for tx in range(10):
		source.create_tile(Vector2i(tx, 0))
	# Configure 4-frame stepped 0.35s tile animations on Conduit (3), Tall Grass (4), and Water/Magma (8)
	for anim_col in [3, 4, 8]:
		var ac := Vector2i(anim_col, 0)
		source.set_tile_animation_columns(ac, 1)
		source.set_tile_animation_separation(ac, Vector2i.ZERO)
		source.set_tile_animation_frames_count(ac, ANIMATED_TILE_FRAMES)
		for f in range(ANIMATED_TILE_FRAMES):
			source.set_tile_animation_frame_duration(ac, f, ANIMATED_TILE_FRAME_SEC)

	_tile_set_cache = TileSet.new()
	_tile_set_cache.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	_tile_set_cache.add_source(source, 0)

	_biome_tileset_cache[cache_key] = {
		"tileset": _tile_set_cache,
		"custom": using_custom_tile_art,
	}

	ground_layer.tile_set = _tile_set_cache
	detail_layer.tile_set = _tile_set_cache
	roof_canopy_layer.tile_set = _tile_set_cache


func _fill_tile(img: Image, tile_index: int, color: Color, row_index: int = 0) -> void:
	var start_x: int = tile_index * TILE_SIZE
	var start_y: int = row_index * TILE_SIZE
	for py in range(TILE_SIZE):
		for px in range(TILE_SIZE):
			img.set_pixel(start_x + px, start_y + py, color)


func _paint_tilemap_layers() -> void:
	ground_layer.clear()
	detail_layer.clear()
	roof_canopy_layer.clear()

	# 1. Fill base ground + perimeter cliff rim
	for ty in range(map_tiles_h):
		for tx in range(map_tiles_w):
			var is_border := (tx <= 1 or ty <= 1 or tx >= map_tiles_w - 2 or ty >= map_tiles_h - 2)
			if is_border:
				ground_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_CLIFF)
				if (tx == 0 or ty == 0 or tx == map_tiles_w - 1 or ty == map_tiles_h - 1) and ((tx + ty) % 2 == 0):
					roof_canopy_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_CANOPY)
			else:
				# Non-periodic hash scatter for natural wildflower patches (eliminates diagonal stripes)
				var h: int = absi((tx * 73856093) ^ (ty * 19349663))
				var alt := (h % 9 == 0)
				ground_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_GROUND_ALT if alt else ATLAS_TILE_GROUND)

	if zone_id == "whaleback_viaduct":
		# The deck overrides the water collision in _build_map_boundaries.
		for x in range(map_tiles_w):
			var shore := mini(x, map_tiles_w - 1 - x)
			for y in range(map_tiles_h):
				var cell := Vector2i(x, y)
				if shore >= 11 or (shore >= 8 and absi(14 - y) > 4 + (x + y) % 3):
					ground_layer.set_cell(cell, 0, ATLAS_TILE_WATER)
					roof_canopy_layer.erase_cell(cell)
				var lookout := (x >= 28 and x < 36)
				var depth := 5 if lookout and x >= 29 and x < 35 else (4 if lookout else 2)
				if y >= 14 - depth and y < 14 + depth:
					detail_layer.set_cell(cell, 0, ATLAS_TILE_ROAD if shore < 10 else ATLAS_TILE_SKYBRIDGE)
					roof_canopy_layer.erase_cell(cell)
		# West abutment. The trail runs inland without crossing the main road.
		_carve_border_opening(Vector2(88, 16), ATLAS_TILE_ROAD)
		_paint_road_line(Vector2i(5, 1), Vector2i(5, 14), ATLAS_TILE_ROAD)
		return
	if zone_id == "bellwick":
		preload("res://overworld/bellwick.gd").paint(self)
		_decorate_bw2_environment()
		return

	# 2. Central Paleo-Tech Plaza & main avenues
	var cx: int = map_tiles_w / 2
	var cy: int = map_tiles_h / 2
	var road_tile := ATLAS_TILE_SKYBRIDGE if use_skybridge_roads else ATLAS_TILE_ROAD
	if zone_id == "basalt_haven":
		_paint_basalt_haven_layout(road_tile)
	elif zone_id == "fernhollow":
		_paint_fernhollow_layout()
	elif zone_id == "ochrebasin":
		_paint_ochrebasin_layout()
	elif zone_id == "sparkcrag_city":
		_paint_sparkcrag_city_layout(road_tile)
	elif zone_id == "amberlink_hub":
		_paint_amberlink_hub_layout()
	elif zone_id == "ashcradle":
		_paint_ashcradle_layout()
	elif zone_id == "bogstilt":
		_paint_bogstilt_layout()
	elif zone_id == "tideglass_cove":
		_paint_tideglass_cove_layout()
	elif zone_id == "frosthearth":
		_paint_frosthearth_layout()
	elif zone_id == "cycad_spire":
		_paint_cycad_spire_layout()
	elif zone_id == "drakeperch":
		_paint_drakeperch_layout()
	elif zone_id == "rimwatch_camp":
		_paint_rimwatch_camp_layout()
	elif zone_id == "geyserwind_hall":
		_paint_geyserwind_hall_layout()
	elif zone_id == "splice_port":
		_paint_splice_port_layout()
	elif zone_id in FusionIslands.ROUTES:
		FusionIslands.paint(self)
	else:
		for ty in range(cy - 2, cy + 3):
			for tx in range(cx - 3, cx + 4):
				detail_layer.set_cell(Vector2i(tx, ty), 0, road_tile)
		if use_skybridge_roads:
			detail_layer.set_cell(Vector2i(cx, cy), 0, ATLAS_TILE_CONDUIT)

		# 3. Paint crisp roads connecting center plaza to every Warp/Portal, Spawn, and Building door
		var road_targets: Array[Vector2] = []
		for child in warps_root.get_children():
			if child is OverworldWarp or child is ZoneTransitionPortal:
				road_targets.append((child as Node2D).position)
				_carve_border_opening((child as Node2D).position, road_tile)
		for child in ysort_entities.get_children():
			if child is OverworldBuilding:
				road_targets.append((child as Node2D).position + Vector2(0.0, 4.0))
			elif child is ConduitFerryTerminal or child is FuseCrucibleStation or child is ExpeditionHubNpc:
				road_targets.append((child as Node2D).position + Vector2(0.0, 12.0))
		for child in spawns_root.get_children():
			if child is Marker2D:
				road_targets.append((child as Marker2D).position)

		var center_tile := Vector2i(cx, cy)
		for wp in road_targets:
			var target_tile := Vector2i(
				clampi(int(wp.x / float(TILE_SIZE)), 2, map_tiles_w - 3),
				clampi(int(wp.y / float(TILE_SIZE)), 2, map_tiles_h - 3)
			)
			_paint_road_line(center_tile, target_tile, road_tile)
		if zone_id == "route_1":
			# Paint solid non-skimmable reflective marsh pool tiles matching Route 1's 3D pond (32.5, 28.5)
			for wy in range(27, 30):
				for wx in range(30, 35):
					ground_layer.set_cell(Vector2i(wx, wy), 0, ATLAS_TILE_WATER)
					detail_layer.erase_cell(Vector2i(wx, wy))
		else:
			_paint_biome_settlement_accents(road_tile)

	# 4. Paint tall-grass tiles inside every HabitatEncounterZone
	_paint_habitat_zones(self)
	# 4b. Paint habitat navigation readability accents (stepping-stone wear toward arenas/healers/shrines + focal habitat waterways/conduits)
	_paint_navigation_readability()
	# 5. Add BW2 scenic lighting, warm PointLight2D streetlamps, 8-habitat focal landmarks, fences, ferns & ponds
	_decorate_bw2_environment()


const FusionIslands = preload("res://overworld/fusion_island_layouts.gd")


func _paint_sparkcrag_city_layout(road_tile: Vector2i) -> void:
	## Pokémon-Metropolis Paved Boulevard Grid for Galvona City (50x34 tiles = 800x544px):
	##  - Grand 4-tile North-South Avenue (South Route 1 -> Central Plaza -> North Kilnwick)
	##  - Wide East-West Metropolis Boulevard linking West Skyscraper District, Med-Bay, Plaza, Tech-Mart & Caldera Gate
	##  - Ceremonial Paved Forecourts in front of Preservation Society HQ, Storm-Glass Arena, Guildhall & City Skyscrapers
	for child in warps_root.get_children():
		if child is OverworldWarp or child is ZoneTransitionPortal:
			_carve_border_opening((child as Node2D).position, road_tile)

	var paint_rect := func(x0: int, y0: int, x1: int, y1: int) -> void:
		for ty in range(y0, y1 + 1):
			for tx in range(x0, x1 + 1):
				if tx >= 2 and tx <= map_tiles_w - 3 and ty >= 2 and ty <= map_tiles_h - 3:
					detail_layer.set_cell(Vector2i(tx, ty), 0, road_tile)

	# 1. Grand North-South Avenue & Wide East-West Metropolis Boulevard (Saffron / Castelia / Jubilife Grid!)
	paint_rect.call(23, 2, 26, 31)
	paint_rect.call(2, 16, 47, 19)
	# Chamfer the square. Keep the west/east gates and north transit spine clear.
	paint_rect.call(20, 14, 29, 21)
	paint_rect.call(18, 15, 31, 20)
	# Two arcades with a gap for the northbound avenue, a compact HQ forecourt,
	# and side streets to the power station and clinic. Leave gardens between.
	paint_rect.call(5, 9, 45, 11)
	paint_rect.call(18, 10, 21, 15)
	paint_rect.call(30, 10, 35, 15)
	paint_rect.call(12, 13, 16, 16)
	paint_rect.call(6, 12, 8, 16)
	paint_rect.call(8, 15, 12, 16)
	paint_rect.call(39, 12, 42, 16)
	# Residential crescent, guild steps, east market and a quieter garden walk.
	paint_rect.call(9, 25, 41, 27)
	paint_rect.call(28, 23, 32, 26)
	paint_rect.call(16, 20, 18, 26)
	paint_rect.call(36, 20, 38, 26)
	paint_rect.call(9, 26, 12, 28)
	paint_rect.call(39, 26, 41, 28)
	paint_rect.call(19, 22, 22, 23)
	paint_rect.call(26, 21, 28, 22)


func _paint_basalt_haven_layout(road_tile: Vector2i) -> void:
	## Organic, Hand-Crafted Pokémon Starter Town Layout for Basalt Haven (44x32 tiles = 704x512px):
	##  - Asymmetric winding cobblestone lanes connecting Player's House, von Valencius Lab,
	##    Basalt Med-Bay, Rival Rory's House, Route 1 Gate & Scenic Overlook
	##  - Solid Coastal Water Cove north of Overlook (tx 28..41, ty 0..5) + Western Spring Pond (tx 4..8, ty 13..16)
	##  - Weathered 4-Tile Wooden Fishing Pier extending out over the NE Coastal Cove (tx 35..36, ty 2..5)!
	for child in warps_root.get_children():
		if child is OverworldWarp or child is ZoneTransitionPortal:
			_carve_border_opening((child as Node2D).position, road_tile)

	var paint_road_rect := func(x0: int, y0: int, x1: int, y1: int) -> void:
		for ty in range(y0, y1 + 1):
			for tx in range(x0, x1 + 1):
				if tx >= 2 and tx <= map_tiles_w - 3 and ty >= 2 and ty <= map_tiles_h - 3:
					detail_layer.set_cell(Vector2i(tx, ty), 0, road_tile)

	# 1. Center Courtyard Cobblestone Plaza (organic rounded corners + western pond nook & SE spur)
	paint_road_rect.call(18, 15, 25, 20)
	detail_layer.erase_cell(Vector2i(18, 15))
	detail_layer.erase_cell(Vector2i(25, 20))
	paint_road_rect.call(15, 16, 17, 17)
	paint_road_rect.call(26, 18, 27, 19)
	# 2. Direct Grand Avenue North to von Valencius Lab door (352, 196 -> ty 12)
	paint_road_rect.call(21, 12, 22, 15)
	# 3. Asymmetric West-East Main Lane (west side runs ty 17..18, east bends gently north ty 16..17!)
	paint_road_rect.call(10, 17, 18, 18)
	paint_road_rect.call(25, 16, 34, 17)
	# 4. Winding North-West Lane up to Route 1 Gate & Warp (176, 16 -> tx 10..11)
	paint_road_rect.call(10, 2, 11, 10)
	paint_road_rect.call(11, 10, 12, 17)
	# 5. Organic South-West Path down to Player's House (176, 412) & Baker Bramble's House (316, 440)
	paint_road_rect.call(10, 18, 11, 26)
	paint_road_rect.call(11, 24, 20, 25)
	paint_road_rect.call(19, 20, 21, 25)
	paint_road_rect.call(18, 26, 22, 27)
	# 5b. Garden lane west to Mira's Cottage front porch (84, 180 -> tx 5..10, ty 10..11)
	paint_road_rect.call(5, 10, 10, 11)
	# 6. Staggered South-East Path to Rival Rory's House (544, 440) & Cartographer's Cottage (624, 348)
	paint_road_rect.call(21, 26, 35, 27)
	paint_road_rect.call(31, 17, 32, 22)
	paint_road_rect.call(32, 21, 33, 26)
	paint_road_rect.call(33, 21, 39, 22)
	# 7. Winding East Avenue up to Elder Marlo's House (520, 254), Cove-View Cottage (624, 234) & Scenic Overlook Terrace
	paint_road_rect.call(32, 15, 39, 16)
	paint_road_rect.call(28, 11, 29, 17)
	paint_road_rect.call(29, 8, 30, 12)
	paint_road_rect.call(28, 7, 39, 8)
	paint_road_rect.call(34, 6, 37, 9)
	# Step down from the pier past the east cottages and back to the lab.
	paint_road_rect.call(37, 9, 38, 12)
	paint_road_rect.call(36, 12, 37, 15)
	# Pond-side footpath from the lane to the garden cottage.
	paint_road_rect.call(9, 11, 10, 14)
	paint_road_rect.call(9, 14, 11, 15)

	# 8. Solid North-East Coastal Water Cove (ty 0..5, tx 28..41) looking north to Epoch Citadel!
	for wy in range(0, 6):
		for wx in range(28, 42):
			ground_layer.set_cell(Vector2i(wx, wy), 0, ATLAS_TILE_WATER)
			detail_layer.erase_cell(Vector2i(wx, wy))
			roof_canopy_layer.erase_cell(Vector2i(wx, wy))

	# 8b. Walkable 4-Tile Weathered Wooden Fishing Pier extending out over the NE Cove (tx 35..36, ty 2..5)!
	# Ground becomes walkable deck while ALL surrounding tiles (tx 28..34, tx 37..41, and ty 0..1 north of tip) stay solid water!
	for py_pier in range(2, 6):
		for px_pier in [35, 36]:
			ground_layer.set_cell(Vector2i(px_pier, py_pier), 0, ATLAS_TILE_GROUND)
			detail_layer.set_cell(Vector2i(px_pier, py_pier), 0, ATLAS_TILE_SKYBRIDGE)

	# 9. Solid Western Town Spring Pond (tucked beside garden west of Plaza, tx 4..8, ty 13..16)
	for py in range(13, 17):
		for px in range(4, 9):
			ground_layer.set_cell(Vector2i(px, py), 0, ATLAS_TILE_WATER)
			detail_layer.erase_cell(Vector2i(px, py))


func _paint_fernhollow_layout() -> void:
	## Twin-Bank River Crossing Village for Fernhollow (50x34 tiles = 800x544px):
	##  - Sparkling emerald Triassic river cutting East-West (ty=12..14) with organic meanders
	##  - Twin elevated timber footbridges (West Bridge tx=13..15, East Bridge tx=32..34)
	##  - North Bank Research & Moss Grove promenade vs. South Bank Meadow Village & Wheelworks loop
	for child in warps_root.get_children():
		if child is OverworldWarp or child is ZoneTransitionPortal:
			_carve_border_opening((child as Node2D).position, ATLAS_TILE_ROAD)
	var ex_rects: Array[Rect2] = get_building_exclusion_rects(4.0)
	var paint_rect := func(x0: int, y0: int, x1: int, y1: int, ac: Vector2i) -> void:
		for ty in range(y0, y1 + 1):
			for tx in range(x0, x1 + 1):
				if tx < 2 or tx > map_tiles_w - 3 or ty < 2 or ty > map_tiles_h - 3:
					continue
				var pt := Vector2((float(tx) + 0.5) * float(TILE_SIZE), (float(ty) + 0.5) * float(TILE_SIZE))
				var blocked := false
				for br in ex_rects:
					if br.has_point(pt):
						blocked = true
						break
				if not blocked:
					detail_layer.set_cell(Vector2i(tx, ty), 0, ac)

	# 1. Winding East-West Emerald River across upper-mid town (ty=12..15 meandering,
	#    staying cleanly south of North Bank Promenade ty=9..11 so FernhollowCampfireCabin never overlaps water!)
	for tx in range(2, map_tiles_w - 2):
		var bend := 0
		if tx >= 17 and tx <= 30:
			bend = 1
		for dy in range(0, 3):
			var wy := 12 + bend + dy
			if wy >= 3 and wy <= map_tiles_h - 4:
				ground_layer.set_cell(Vector2i(tx, wy), 0, ATLAS_TILE_WATER)
				detail_layer.erase_cell(Vector2i(tx, wy))

	# 2. North Bank Promenade (Buckland Lab -> Trial02 Winnie Arena -> Campfire Cabin) — ensure dry ground under road!
	for ntx in range(6, 45):
		for nty in range(9, 12):
			ground_layer.set_cell(Vector2i(ntx, nty), 0, ATLAS_TILE_GROUND)
	paint_rect.call(6, 9, 44, 11, ATLAS_TILE_ROAD)
	paint_rect.call(21, 9, 28, 12, ATLAS_TILE_ROAD)
	# 3. South Bank Riverfront Promenade (West Route 1 <-> Center Plaza <-> East Caldera Gate)
	paint_rect.call(2, 16, 47, 19, ATLAS_TILE_ROAD)
	paint_rect.call(20, 16, 30, 21, ATLAS_TILE_ROAD)
	# 4. South Meadow Curved Village Loop (Med-Bay, Player House, Berry Stall, Wheelworks, Dojo, Rival House)
	paint_rect.call(7, 19, 12, 30, ATLAS_TILE_ROAD)
	paint_rect.call(10, 22, 22, 24, ATLAS_TILE_ROAD)
	paint_rect.call(17, 25, 22, 29, ATLAS_TILE_ROAD)
	paint_rect.call(24, 21, 26, 31, ATLAS_TILE_ROAD) # South avenue to Ochrebasin
	paint_rect.call(25, 21, 35, 24, ATLAS_TILE_ROAD) # Wheelworks courtyard apron
	paint_rect.call(36, 19, 42, 26, ATLAS_TILE_ROAD) # Dojo promenade
	paint_rect.call(34, 28, 44, 30, ATLAS_TILE_ROAD) # Rival House curved lane
	paint_rect.call(24, 28, 36, 30, ATLAS_TILE_ROAD)

	# 5. Twin Elevated Timber Footbridges spanning cleanly across the emerald river!
	for br_x in [13, 14, 15, 32, 33, 34]:
		for br_y in range(11, 17):
			ground_layer.set_cell(Vector2i(br_x, br_y), 0, ATLAS_TILE_GROUND)
			detail_layer.set_cell(Vector2i(br_x, br_y), 0, ATLAS_TILE_SKYBRIDGE)


func _paint_ochrebasin_layout() -> void:
	## Split-Level Canyon Amphitheater & Desert Oasis Market for Ochre Town (44x32 tiles = 704x512px):
	##  - NW Canyon Mesa terrace for Warden Monty's Arena with diagonal sandstone ramp
	##  - L-shaped West Quarry Bazaar Terrace (Med-Bay + Excavation Guildhouse)
	##  - Shimmering South-Central Turquoise Desert Oasis Pond (tx=19..24, ty=22..25)
	##  - East Apricorn Smithy, Chonk Alcove & SE Berry/Appraiser Oasis Market
	for child in warps_root.get_children():
		if child is OverworldWarp or child is ZoneTransitionPortal:
			_carve_border_opening((child as Node2D).position, ATLAS_TILE_ROAD)
	var ex_rects: Array[Rect2] = get_building_exclusion_rects(4.0)
	var paint_rect := func(x0: int, y0: int, x1: int, y1: int) -> void:
		for ty in range(y0, y1 + 1):
			for tx in range(x0, x1 + 1):
				if tx < 2 or tx > map_tiles_w - 3 or ty < 2 or ty > map_tiles_h - 3:
					continue
				var pt := Vector2((float(tx) + 0.5) * float(TILE_SIZE), (float(ty) + 0.5) * float(TILE_SIZE))
				var blocked := false
				for br in ex_rects:
					if br.has_point(pt):
						blocked = true
						break
				if not blocked:
					detail_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_ROAD)

	# 1. Central Canyon Market Plaza & Diagonal Ascent to NW Arena + North Amber Spine Pass
	paint_rect.call(17, 15, 28, 20)
	paint_rect.call(21, 2, 23, 16)   # North pass to Amber Spine Pass & Trial 1 Gate
	paint_rect.call(11, 9, 22, 11)   # NW Mesa Arena terrace
	paint_rect.call(14, 11, 18, 15)  # Diagonal stepped canyon ramp
	# 2. NE Sandstone Terrace (Tech-Mart & Apricorn Smithy)
	paint_rect.call(23, 10, 34, 12)
	paint_rect.call(33, 12, 39, 17)
	paint_rect.call(28, 16, 39, 20)  # East lane toward Chonk 2.0 & Smithy
	# 3. West Quarry Bazaar L-Terrace (West Galvona entry, Med-Bay, Excavation Guildhouse)
	paint_rect.call(2, 15, 17, 17)
	paint_rect.call(7, 16, 10, 27)
	paint_rect.call(10, 23, 12, 27)
	paint_rect.call(10, 18, 12, 19)
	paint_rect.call(12, 25, 18, 27)
	# 4. South Route 1 Loop skirting cleanly around the Turquoise Oasis Pond!
	paint_rect.call(16, 20, 18, 29)  # West Oasis Bank
	paint_rect.call(26, 20, 29, 25)
	paint_rect.call(25, 25, 31, 28)  # East Oasis Berry Market Bank (BotanistBerryStall @ 458, 412)
	paint_rect.call(16, 27, 39, 29)  # South Canyon Promenade (Appraiser & Shady Salesman)
	paint_rect.call(21, 27, 23, 29)  # South Warp to Route 1 (352, 496)

	# 5. Shimmering South-Central Turquoise Desert Oasis Pond (tx=19..24, ty=22..25 -> x=304..400, y=352..416)
	for wy in range(22, 26):
		for wx in range(19, 25):
			ground_layer.set_cell(Vector2i(wx, wy), 0, ATLAS_TILE_WATER)
			detail_layer.erase_cell(Vector2i(wx, wy))


func _paint_amberlink_hub_layout() -> void:
	## Twin-Canal Futuristic Skyrail Metropolis for Central Station (52x36 tiles = 832x576px):
	##  - Twin North-South glowing cyan canals (West Canal tx=16..18, East Canal tx=36..38)
	##  - Four elevated bronze-lit skyrail footbridges linking 3 distinct urban island districts
	##  - Central Skyscraper & Conduit Fountain Island + West Arcade/Med Island + East Arena/Ferry Pier
	for child in warps_root.get_children():
		if child is OverworldWarp or child is ZoneTransitionPortal:
			_carve_border_opening((child as Node2D).position, ATLAS_TILE_ROAD)
	var ex_rects: Array[Rect2] = get_building_exclusion_rects(4.0)
	var paint_rect := func(x0: int, y0: int, x1: int, y1: int) -> void:
		for ty in range(y0, y1 + 1):
			for tx in range(x0, x1 + 1):
				if tx < 2 or tx > map_tiles_w - 3 or ty < 2 or ty > map_tiles_h - 3:
					continue
				var pt := Vector2((float(tx) + 0.5) * float(TILE_SIZE), (float(ty) + 0.5) * float(TILE_SIZE))
				var blocked := false
				for br in ex_rects:
					if br.has_point(pt):
						blocked = true
						break
				if not blocked:
					detail_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_ROAD)

	# 1. Twin Shimmering Cyan Urban Water Canals bisecting West & East Districts
	for wy in range(4, 32):
		for wx in [16, 17, 18, 36, 37, 38]:
			ground_layer.set_cell(Vector2i(wx, wy), 0, ATLAS_TILE_WATER)
			detail_layer.erase_cell(Vector2i(wx, wy))

	# 2. Central Skyscraper Concourse Island (tx=19..35)
	paint_rect.call(24, 2, 27, 33)   # Grand North-South Skyrail Spine
	paint_rect.call(20, 10, 32, 12)
	paint_rect.call(21, 13, 23, 16)
	paint_rect.call(29, 13, 31, 16)  # Northern Twin-Tower Forecourt & Rotom/TriCore Terrace
	paint_rect.call(20, 16, 32, 22)
	paint_rect.call(22, 15, 30, 23)  # Central Conduit Fountain Plaza (fountain at 26, 18)
	paint_rect.call(21, 25, 34, 28)  # South Expedition Promenade
	# 3. West Canal Island (Arcade -> Med-Bay -> Tech-Mart canal embankment)
	paint_rect.call(8, 10, 11, 30)
	paint_rect.call(6, 18, 12, 21)
	paint_rect.call(7, 27, 12, 30)
	paint_rect.call(12, 11, 15, 13)
	paint_rect.call(12, 19, 15, 21)
	# 4. East Skyrail Pier Island (Trial03 Arena -> Conduit Ferry Terminal -> Amber-Wave Radio Tower)
	paint_rect.call(42, 10, 45, 30)
	paint_rect.call(40, 10, 46, 13)
	paint_rect.call(40, 28, 46, 30)
	paint_rect.call(39, 17, 46, 21)

	# 5. Four Elevated Bronze-Lit Skyrail Footbridges crossing both canals!
	for br_x_range in [[15, 19], [35, 39]]:
		for br_y in [16, 17, 18, 26, 27]:
			for bx in range(int(br_x_range[0]), int(br_x_range[1]) + 1):
				ground_layer.set_cell(Vector2i(bx, br_y), 0, ATLAS_TILE_GROUND)
				detail_layer.set_cell(Vector2i(bx, br_y), 0, ATLAS_TILE_SKYBRIDGE)


func _paint_ashcradle_layout() -> void:
	## Crescent Magma-Moat Volcanic Forge Town for Kilnwick (50x36 tiles = 800x576px):
	##  - Glowing molten horseshoe magma moat surrounding the Central Obsidian Forge Island
	##  - 3 Arched Basalt Bridges (South Main Forge Bridge, West Hot-Spring Bridge, East Foundry Bridge)
	##  - NW Volcanic Caldera Arena Ridge + West Hot-Spring Terrace + East Foundry Quarter
	for child in warps_root.get_children():
		if child is OverworldWarp or child is ZoneTransitionPortal:
			_carve_border_opening((child as Node2D).position, ATLAS_TILE_ROAD)
	var ex_rects: Array[Rect2] = get_building_exclusion_rects(4.0)
	var paint_rect := func(x0: int, y0: int, x1: int, y1: int) -> void:
		for ty in range(y0, y1 + 1):
			for tx in range(x0, x1 + 1):
				if tx < 2 or tx > map_tiles_w - 3 or ty < 2 or ty > map_tiles_h - 3:
					continue
				var pt := Vector2((float(tx) + 0.5) * float(TILE_SIZE), (float(ty) + 0.5) * float(TILE_SIZE))
				var blocked := false
				for br in ex_rects:
					if br.has_point(pt):
						blocked = true
						break
				if not blocked:
					detail_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_ROAD)

	# 1. Horseshoe Molten Magma Moat (rendered as animated glowing lava in HD2D!)
	for wy in range(11, 27):
		for wx in [15, 16, 17, 32, 33, 34]:
			ground_layer.set_cell(Vector2i(wx, wy), 0, ATLAS_TILE_WATER)
			detail_layer.erase_cell(Vector2i(wx, wy))
	for wy_s in range(24, 27):
		for wx_s in range(15, 35):
			ground_layer.set_cell(Vector2i(wx_s, wy_s), 0, ATLAS_TILE_WATER)
			detail_layer.erase_cell(Vector2i(wx_s, wy_s))

	# 2. Central Obsidian Forge Island (tx=18..31, ty=12..23)
	paint_rect.call(19, 13, 30, 22)
	# 3. North Pass, NW Ridge Arena Approach & NE Lavaridge Herb Apothecary Promenade
	paint_rect.call(24, 2, 26, 13)   # North trail to Bogstilt
	paint_rect.call(14, 8, 37, 10)   # Arena Caldera <-> Lavaridge Herb Apothecary ridge promenade
	# 4. West Hot-Spring Terrace (Med-Bay + SW Foothill Cottage)
	paint_rect.call(6, 16, 14, 19)
	paint_rect.call(7, 18, 11, 29)
	paint_rect.call(9, 28, 25, 30)   # Southern Foothill Link
	# 5. East Foundry Quarter (Ember Smith NE + SE Foothill Cottage + East Ridge Pass to Rimwatch)
	paint_rect.call(36, 13, 44, 18)
	paint_rect.call(39, 17, 43, 29)
	paint_rect.call(43, 17, 48, 20)
	paint_rect.call(25, 28, 42, 30)
	paint_rect.call(24, 27, 26, 33)  # South road to Sparkcrag

	# 6. Three Walkable Basalt Forge Bridges crossing the Glowing Magma Moat!
	# South Main Forge Bridge (tx=23..26, ty=23..27)
	for by_s in range(23, 28):
		for bx_s in range(23, 27):
			ground_layer.set_cell(Vector2i(bx_s, by_s), 0, ATLAS_TILE_GROUND)
			detail_layer.set_cell(Vector2i(bx_s, by_s), 0, ATLAS_TILE_ROAD)
	# West Hot-Spring Bridge & East Foundry Bridge (ty=16..18)
	for b_rng in [[14, 18], [31, 35]]:
		for by_h in [16, 17, 18]:
			for bx_h in range(int(b_rng[0]), int(b_rng[1]) + 1):
				ground_layer.set_cell(Vector2i(bx_h, by_h), 0, ATLAS_TILE_GROUND)
				detail_layer.set_cell(Vector2i(bx_h, by_h), 0, ATLAS_TILE_ROAD)


func _paint_bogstilt_layout() -> void:
	## Pacifidlog-Style Flooded Cypress Bayou Stilt-Water Village for Bogstilt (52x36 tiles = 832x576px):
	##  - ~65% flooded shimmering emerald-teal bayou water with lilypads & cypress reeds
	##  - 6 staggered raised timber stilt-island decks linked solely by Z-shaped raised boardwalks!
	for child in warps_root.get_children():
		if child is OverworldWarp or child is ZoneTransitionPortal:
			_carve_border_opening((child as Node2D).position, ATLAS_TILE_SKYBRIDGE)

	# 1. Flood the entire interior basin with emerald bayou water first!
	for wy in range(2, map_tiles_h - 2):
		for wx in range(2, map_tiles_w - 2):
			ground_layer.set_cell(Vector2i(wx, wy), 0, ATLAS_TILE_WATER)
			detail_layer.erase_cell(Vector2i(wx, wy))

	var ex_rects: Array[Rect2] = get_building_exclusion_rects(2.0)
	var paint_island := func(x0: int, y0: int, x1: int, y1: int, deck_under_buildings: bool = true) -> void:
		for ty in range(y0, y1 + 1):
			for tx in range(x0, x1 + 1):
				if tx < 2 or tx > map_tiles_w - 3 or ty < 2 or ty > map_tiles_h - 3:
					continue
				ground_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_GROUND)
				if deck_under_buildings:
					detail_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_SKYBRIDGE)
				else:
					var pt := Vector2((float(tx) + 0.5) * float(TILE_SIZE), (float(ty) + 0.5) * float(TILE_SIZE))
					var blocked := false
					for br in ex_rects:
						if br.has_point(pt):
							blocked = true
							break
					if not blocked:
						detail_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_SKYBRIDGE)

	# 2. Six Staggered Timber Stilt-Island Decks!
	paint_island.call(5, 8, 14, 15, true)     # Island 1: NW Med-Bay Deck
	paint_island.call(17, 4, 27, 11, true)    # Island 2a: North Mire Arena Deck
	paint_island.call(36, 6, 46, 14, true)    # Island 2b: Far-NE Apricorn Workshop Island
	paint_island.call(21, 16, 31, 23, true)   # Island 3: Central Octagonal Bayou Lantern Hub Deck
	paint_island.call(38, 18, 47, 26, true)   # Island 4: East Herbalist Pier
	paint_island.call(5, 20, 14, 28, true)    # Island 5a: SW Stilt-House Deck (+ Berry Hummock tx=5..8, ty=17..20)
	paint_island.call(5, 17, 8, 20, false)    # Mossy cypress hummock for BerryTree
	paint_island.call(15, 25, 24, 32, true)   # Island 5b: South-West-Center Stilt-House Deck
	paint_island.call(32, 25, 42, 32, true)   # Island 6: SE Stilt-House Pier

	# 3. Winding Z-Shaped Elevated Timber Stilt Boardwalks connecting all 6 islands & warps!
	paint_island.call(12, 14, 14, 21, true)   # West footbridge to the Med-Bay
	paint_island.call(14, 12, 22, 14, true)   # NW Med-Bay -> Mire Arena boardwalk
	paint_island.call(22, 11, 25, 16, true)   # Mire Arena -> Central Hub north bridge
	paint_island.call(27, 9, 36, 11, true)    # Mire Arena -> NE Apricorn Workshop sky-boardwalk
	paint_island.call(39, 14, 42, 18, true)   # NE Apricorn -> East Herbalist Pier bridge
	paint_island.call(31, 18, 49, 20, true)   # Central Hub -> East Herbalist & East Mirewatch Warp (814, 296)!
	paint_island.call(14, 21, 21, 23, true)   # Central Hub -> SW Stilt-House Deck bridge
	paint_island.call(24, 23, 27, 33, true)   # Central Hub -> South Ashcradle Warp (416, 558)!
	paint_island.call(24, 28, 32, 30, true)   # South Trunk -> SE Stilt-House Pier bridge


func _paint_tideglass_cove_layout() -> void:
	## Terraced Coastal Harbor, Sea-Glass Fountain & Lighthouse City for Port Nautilus (54x36 tiles):
	##  - Curved seaside crescent promenade encircling the Central Sea-Glass Fountain Plaza
	##  - Terraced spurs to Reef Arena, Dojo, Med-Bay, Maritime Museum, Harbor Mart & Ferry Quay
	##  - Preserved Eastern Timber Harbor Boardwalk (tx=41..43), North Lookout Pier & South Ferry Pier
	for child in warps_root.get_children():
		if child is OverworldWarp or child is ZoneTransitionPortal:
			_carve_border_opening((child as Node2D).position, ATLAS_TILE_ROAD)
	var ex_rects: Array[Rect2] = get_building_exclusion_rects(4.0)
	var paint_rect := func(x0: int, y0: int, x1: int, y1: int, tile_ac: Vector2i) -> void:
		for ty in range(y0, y1 + 1):
			for tx in range(x0, x1 + 1):
				if tx < 2 or tx > map_tiles_w - 3 or ty < 2 or ty > map_tiles_h - 3:
					continue
				var pt := Vector2((float(tx) + 0.5) * float(TILE_SIZE), (float(ty) + 0.5) * float(TILE_SIZE))
				var blocked := false
				for br in ex_rects:
					if br.has_point(pt):
						blocked = true
						break
				if not blocked:
					detail_layer.set_cell(Vector2i(tx, ty), 0, tile_ac)

	# 1. Central Rounded Sea-Glass Fountain Plaza (center 26.5, 19.0 -> tx=21..32, ty=16..23)
	paint_rect.call(22, 16, 31, 23, ATLAS_TILE_ROAD)
	paint_rect.call(20, 17, 33, 22, ATLAS_TILE_ROAD)
	# 2. Curved Seaside Crescent Promenade & Terraced Harbor Spurs
	paint_rect.call(2, 18, 21, 20, ATLAS_TILE_ROAD)   # West Frosthearth entry avenue
	paint_rect.call(7, 15, 16, 18, ATLAS_TILE_ROAD)   # Mid-West Dojo terrace
	paint_rect.call(26, 9, 32, 16, ATLAS_TILE_ROAD)   # North Reef Arena cliff stairs
	paint_rect.call(32, 14, 40, 17, ATLAS_TILE_ROAD)  # NE Harbor Mart Quay
	paint_rect.call(33, 18, 40, 21, ATLAS_TILE_ROAD)  # Central Boardwalk connector
	paint_rect.call(10, 27, 23, 29, ATLAS_TILE_ROAD)  # SW Med-Bay coastal lane
	paint_rect.call(17, 21, 20, 28, ATLAS_TILE_ROAD)  # West Crescent arc down to Med-Bay
	paint_rect.call(25, 23, 29, 33, ATLAS_TILE_ROAD)  # Maritime Museum Promenade -> South Cycad Warp
	paint_rect.call(29, 27, 40, 29, ATLAS_TILE_ROAD)  # SE Ferry Dock Quay

	# 3. Solid Eastern Harbor Bay Water (tx=44..53, ty=0..35)
	for wy in range(0, map_tiles_h):
		for wx in range(44, map_tiles_w):
			ground_layer.set_cell(Vector2i(wx, wy), 0, ATLAS_TILE_WATER)
			detail_layer.erase_cell(Vector2i(wx, wy))
			roof_canopy_layer.erase_cell(Vector2i(wx, wy))

	# 4. Walkable Eastern Timber Harbor Boardwalk (tx=41..43) + North Lookout & South Ferry Piers
	for by in range(6, 31):
		for bx in range(41, 44):
			ground_layer.set_cell(Vector2i(bx, by), 0, ATLAS_TILE_GROUND)
			detail_layer.set_cell(Vector2i(bx, by), 0, ATLAS_TILE_SKYBRIDGE)
	for py in range(26, 29):
		for px in range(44, 48):
			ground_layer.set_cell(Vector2i(px, py), 0, ATLAS_TILE_GROUND)
			detail_layer.set_cell(Vector2i(px, py), 0, ATLAS_TILE_SKYBRIDGE)
	# The crimson lagoon has its own lookout, clear of the passenger ferry.
	for y in range(5, 7):
		for x in range(42, 46):
			detail_layer.set_cell(Vector2i(x, y), 0, ATLAS_TILE_SKYBRIDGE)
	for py2 in range(13, 16):
		for px2 in range(44, 47):
			ground_layer.set_cell(Vector2i(px2, py2), 0, ATLAS_TILE_GROUND)
			detail_layer.set_cell(Vector2i(px2, py2), 0, ATLAS_TILE_SKYBRIDGE)


func _paint_frosthearth_layout() -> void:
	## Nordic Frozen-Lake & Circular Bonfire-Ring Village for Whitecap Village (52x36 tiles = 832x576px):
	##  - Shimmering NW Glacial Ice Lake (tx=4..20, ty=4..13) with crystalline shoreline
	##  - True Curved Circular Snowy Ring-Road looping around the Central Alpine Bonfire Hearth (27, 19)
	##  - NE Glacier Arena Ridge + North Ice-Shore Council Outpost + Curved Nordic Longhouse Arc
	for child in warps_root.get_children():
		if child is OverworldWarp or child is ZoneTransitionPortal:
			_carve_border_opening((child as Node2D).position, ATLAS_TILE_ROAD)
	var ex_rects: Array[Rect2] = get_building_exclusion_rects(4.0)
	var paint_tile := func(tx: int, ty: int) -> void:
		if tx < 2 or tx > map_tiles_w - 3 or ty < 2 or ty > map_tiles_h - 3:
			return
		var pt := Vector2((float(tx) + 0.5) * float(TILE_SIZE), (float(ty) + 0.5) * float(TILE_SIZE))
		for br in ex_rects:
			if br.has_point(pt):
				return
		detail_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_ROAD)

	# 1. Shimmering NW Glacial Frozen Ice Lake (organic rounded basin tx=4..20, ty=4..13)
	for wy in range(4, 14):
		for wx in range(4, 21):
			var dx := (float(wx) - 12.0) / 8.5
			var dy := (float(wy) - 8.5) / 5.2
			if dx * dx + dy * dy <= 1.04:
				ground_layer.set_cell(Vector2i(wx, wy), 0, ATLAS_TILE_WATER)
				detail_layer.erase_cell(Vector2i(wx, wy))

	# 2. Curved Circular Snowy Ring-Road encircling the Grand Alpine Bonfire Hearth (27, 19)!
	for ty in range(11, 29):
		for tx in range(16, 39):
			var dist := Vector2(float(tx) - 27.0, float(ty) - 19.5).length()
			if dist <= 8.6 and dist >= 2.2:
				paint_tile.call(tx, ty)
	# Inner hearth courtyard stone apron
	for ty_i in range(17, 23):
		for tx_i in range(24, 31):
			paint_tile.call(tx_i, ty_i)

	# 3. Radial Alpine Spurs to Warps, NE Glacier Arena, Council Outpost, SW Med-Bay & 3 Longhouses
	for tx in range(2, 20):
		for ty in [18, 19]:
			paint_tile.call(tx, ty) # West Mirewatch entry
	for tx in range(34, 50):
		for ty in [18, 19]:
			paint_tile.call(tx, ty) # East Tideglass entry + East Longhouse
	for ty in range(26, 34):
		for tx in [25, 26, 27]:
			paint_tile.call(tx, ty) # South Canopy Rest exit
	for tx in range(24, 47):
		for ty in [10, 11, 12]:
			paint_tile.call(tx, ty) # Council Outpost -> NE Glacier Arena -> Alpine Tea House ridge
	for ty in range(11, 15):
		for tx in [36, 37, 38]:
			paint_tile.call(tx, ty) # NE Glacier Arena stairs
	for ty in range(20, 31):
		for tx in [11, 12, 13, 14, 15]:
			if ty <= 24 or tx >= 13:
				paint_tile.call(tx, ty) # SW Med-Bay -> LonghouseWest arc
	for tx in range(13, 25):
		for ty in [29, 30]:
			paint_tile.call(tx, ty) # LonghouseWest front lane
	for tx in range(30, 42):
		for ty in [28, 29, 30]:
			paint_tile.call(tx, ty) # LonghouseEast curved arc


func _paint_cycad_spire_layout() -> void:
	## Fortree-Style Spiral Giant-Tree Canopy Skybridge Village for Cycadia (54x36 tiles):
	##  - Asymmetric figure-8 & diagonal elevated timber canopy walkways orbiting the central
	##    Hollow Mother-Cycad Trunk Hub (27, 20), with recessed jungle streams peeking underneath!
	for child in warps_root.get_children():
		if child is OverworldWarp or child is ZoneTransitionPortal:
			_carve_border_opening((child as Node2D).position, ATLAS_TILE_SKYBRIDGE)
	var ex_rects: Array[Rect2] = get_building_exclusion_rects(4.0)
	var paint_deck := func(x0: int, y0: int, x1: int, y1: int) -> void:
		for ty in range(y0, y1 + 1):
			for tx in range(x0, x1 + 1):
				if tx < 2 or tx > map_tiles_w - 3 or ty < 2 or ty > map_tiles_h - 3:
					continue
				var pt := Vector2((float(tx) + 0.5) * float(TILE_SIZE), (float(ty) + 0.5) * float(TILE_SIZE))
				var blocked := false
				for br in ex_rects:
					if br.has_point(pt):
						blocked = true
						break
				if not blocked:
					detail_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_SKYBRIDGE)

	# 1. Recessed Sunken Jungle Creek Pools visible beneath & beside the canopy walkways!
	for pool_r: Rect2i in [
		Rect2i(17, 13, 5, 4), Rect2i(32, 12, 5, 4),
		Rect2i(14, 24, 5, 4), Rect2i(34, 24, 5, 4),
	]:
		for wy in range(pool_r.position.y, pool_r.position.y + pool_r.size.y):
			for wx in range(pool_r.position.x, pool_r.position.x + pool_r.size.x):
				ground_layer.set_cell(Vector2i(wx, wy), 0, ATLAS_TILE_WATER)

	# 2. Central Ring Deck around the Hollow Mother-Cycad Trunk Plaza (27, 20)
	for ty in range(16, 26):
		for tx in range(21, 34):
			var dist := Vector2(float(tx) - 27.0, float(ty) - 20.5).length()
			if dist <= 6.4 and dist >= 2.2:
				ground_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_GROUND)
				paint_deck.call(tx, ty, tx, ty)
	paint_deck.call(24, 22, 30, 25)

	# 3. Diagonal Stepped Figure-8 Canopy Skybridges!
	paint_deck.call(26, 2, 28, 16)    # North Tideglass sky-path
	paint_deck.call(26, 24, 28, 33)   # South Drakeperch sky-path
	paint_deck.call(2, 17, 22, 19)    # West Canopy Rest -> Central Hub
	# NW diagonal ascent to Fuse Crucible Lab (176, 168 -> tx=11, ty=10)
	for step_nw in range(0, 8):
		var sx := 11 + step_nw
		var sy := 11 + int(step_nw * 0.75)
		ground_layer.set_cell(Vector2i(sx, sy), 0, ATLAS_TILE_GROUND)
		ground_layer.set_cell(Vector2i(sx + 1, sy), 0, ATLAS_TILE_GROUND)
		paint_deck.call(sx, sy, sx + 2, sy + 1)
	paint_deck.call(9, 10, 15, 13)
	# NE diagonal ascent to Canopy Arena Peak (616, 148 -> tx=38, ty=9)
	for step_ne in range(0, 9):
		var sx2 := 30 + step_ne
		var sy2 := 16 - int(step_ne * 0.75)
		ground_layer.set_cell(Vector2i(sx2, sy2), 0, ATLAS_TILE_GROUND)
		ground_layer.set_cell(Vector2i(sx2 + 1, sy2), 0, ATLAS_TILE_GROUND)
		paint_deck.call(sx2, sy2, sx2 + 2, sy2 + 1)
	paint_deck.call(35, 9, 43, 12)
	# East Suspended Lookout Deck to Rare Relic Trader (708, 312 -> tx=44, ty=19)
	paint_deck.call(33, 19, 46, 22)
	# Three Staggered Treehouse Branch Walkways (W, SW, SE)
	paint_deck.call(8, 19, 12, 24)    # CanopyTreehouseW
	paint_deck.call(16, 29, 27, 31)   # CanopyTreehouseC (SW branch)
	paint_deck.call(20, 23, 22, 30)
	paint_deck.call(32, 28, 42, 31)   # CanopyTreehouseE (SE branch)
	paint_deck.call(39, 21, 41, 29)


func _paint_drakeperch_layout() -> void:
	## Fortified Cliff-Citadel & Twin-Arena Sovereign Ridge for Pteros Peak (54x36 tiles = 864x576px):
	##  - Wide elevated fortress stone battlement terrace linking Twin North Sovereign Arenas
	##    (NW Apex Arena & NE Apex Battle Colosseum) flanking the Colossal Ribcage Arch!
	##  - Sunken Dragon-Crest Central Fortress Courtyard splitting West Garrison & East Merchant Wards
	for child in warps_root.get_children():
		if child is OverworldWarp or child is ZoneTransitionPortal:
			_carve_border_opening((child as Node2D).position, ATLAS_TILE_ROAD)
	var ex_rects: Array[Rect2] = get_building_exclusion_rects(4.0)
	var paint_stone := func(x0: int, y0: int, x1: int, y1: int) -> void:
		for ty in range(y0, y1 + 1):
			for tx in range(x0, x1 + 1):
				if tx < 2 or tx > map_tiles_w - 3 or ty < 2 or ty > map_tiles_h - 3:
					continue
				var pt := Vector2((float(tx) + 0.5) * float(TILE_SIZE), (float(ty) + 0.5) * float(TILE_SIZE))
				var blocked := false
				for br in ex_rects:
					if br.has_point(pt):
						blocked = true
						break
				if not blocked:
					detail_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_ROAD)

	# 1. Twin-Arena Northern Sovereign Ridge Terrace (tx=10..44, ty=9..13)
	paint_stone.call(10, 9, 44, 13)
	paint_stone.call(25, 2, 28, 17)   # Grand Central Fortress Stairs & North Cycad Pass
	# 2. Central Dragon-Crest Stone Fortress Courtyard (octagonal fortress court)
	paint_stone.call(20, 17, 34, 24)
	paint_stone.call(22, 16, 32, 25)
	# 3. West Garrison Ward (West Rimwatch Entry -> Med-Bay Bastion -> Veteran Lodge)
	paint_stone.call(2, 17, 20, 20)
	paint_stone.call(8, 20, 13, 24)
	paint_stone.call(13, 23, 17, 31)
	paint_stone.call(13, 29, 26, 31)
	# 4. East Merchant & Citadel Ward (Elite Mart -> Citadel Houses)
	paint_stone.call(34, 19, 46, 22)
	paint_stone.call(41, 22, 45, 31)
	paint_stone.call(26, 28, 44, 31)
	paint_stone.call(26, 24, 31, 30)


func _paint_rimwatch_camp_layout() -> void:
	## Horseshoe Crater-Rim Expedition Basecamp for Camp Cretacea (52x36 tiles = 832x576px):
	##  - Elevated Northern Battle Ridge terrace beneath Battle Tower
	##  - Wide Curved Horseshoe Trail encircling the Central Kindle Campfire (26, 21.5)
	##  - Four perimeter camp tents/cabins hugging the outer crater palisades
	for child in warps_root.get_children():
		if child is OverworldWarp or child is ZoneTransitionPortal:
			_carve_border_opening((child as Node2D).position, ATLAS_TILE_ROAD)
	var ex_rects: Array[Rect2] = get_building_exclusion_rects(4.0)
	var paint_stone := func(x0: int, y0: int, x1: int, y1: int) -> void:
		for ty in range(y0, y1 + 1):
			for tx in range(x0, x1 + 1):
				if tx < 2 or tx > map_tiles_w - 3 or ty < 2 or ty > map_tiles_h - 3:
					continue
				var pt := Vector2((float(tx) + 0.5) * float(TILE_SIZE), (float(ty) + 0.5) * float(TILE_SIZE))
				var blocked := false
				for br in ex_rects:
					if br.has_point(pt):
						blocked = true
						break
				if not blocked:
					detail_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_ROAD)

	# 1. Northern Battle Ridge Terrace (NW Battle Tower + Wide-Open Grand Ascent to the Steamworks!)
	paint_stone.call(12, 8, 22, 12)
	paint_stone.call(15, 11, 20, 15)
	paint_stone.call(23, 2, 28, 17)
	# 2. Central Campfire Clearing & Wide Curved Horseshoe Ring Trail!
	for ty in range(13, 31):
		for tx in range(9, 43):
			var dx := (float(tx) - 26.0) / 14.5
			var dy := (float(ty) - 21.5) / 8.8
			var r := sqrt(dx * dx + dy * dy)
			if (r >= 0.72 and r <= 1.05) or (Vector2(float(tx) - 26.0, float(ty) - 21.0).length() <= 5.4):
				paint_stone.call(tx, ty, tx, ty)
	# 3. West Caldera Pass & East Pteros Peak Pass + Tent Aprons
	paint_stone.call(2, 17, 14, 19)
	paint_stone.call(38, 17, 49, 19)
	paint_stone.call(14, 15, 22, 18)  # Inner path keeping Specialist (328,224) & Orlo (254,232) paved!
	paint_stone.call(29, 15, 38, 18)
	paint_stone.call(10, 28, 18, 30)  # Supply Tent apron
	paint_stone.call(34, 28, 42, 30)  # Campfire Cabin apron


func _paint_geyserwind_hall_layout() -> void:
	## Grand Imperial Colonnade & Twin Steaming Geyser Lagoons for Steamworks (48x34 tiles = 768x544px):
	##  - Broad ceremonial obsidian-and-gold Processional Avenue leading straight north to ApexLeagueChamber
	##  - Twin Steaming Turquoise Geyser Lagoons (West tx=13..19, East tx=28..34) split by island temple causeways
	##  - Isolated West Accord Sanctum & East Summit Healing Shrine terraces rising out of geothermal pools!
	for child in warps_root.get_children():
		if child is OverworldWarp or child is ZoneTransitionPortal:
			_carve_border_opening((child as Node2D).position, ATLAS_TILE_ROAD)
	var ex_rects: Array[Rect2] = get_building_exclusion_rects(4.0)
	var paint_stone := func(x0: int, y0: int, x1: int, y1: int) -> void:
		for ty in range(y0, y1 + 1):
			for tx in range(x0, x1 + 1):
				if tx < 2 or tx > map_tiles_w - 3 or ty < 2 or ty > map_tiles_h - 3:
					continue
				var pt := Vector2((float(tx) + 0.5) * float(TILE_SIZE), (float(ty) + 0.5) * float(TILE_SIZE))
				var blocked := false
				for br in ex_rects:
					if br.has_point(pt):
						blocked = true
						break
				if not blocked:
					detail_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_ROAD)

	# 1. Twin Steaming Turquoise Geothermal Geyser Lagoons flanking the Grand Avenue!
	for lag_r: Rect2i in [
		Rect2i(13, 11, 7, 6),  # NW Geyser Lagoon
		Rect2i(13, 21, 7, 6),  # SW Geyser Lagoon
		Rect2i(28, 11, 7, 6),  # NE Geyser Lagoon
		Rect2i(28, 21, 7, 6),  # SE Geyser Lagoon
	]:
		for wy in range(lag_r.position.y, lag_r.position.y + lag_r.size.y):
			for wx in range(lag_r.position.x, lag_r.position.x + lag_r.size.x):
				ground_layer.set_cell(Vector2i(wx, wy), 0, ATLAS_TILE_WATER)
				detail_layer.erase_cell(Vector2i(wx, wy))

	# 2. Grand Imperial Processional Avenue (tx=20..27) + Central Accord Star Plaza!
	paint_stone.call(21, 9, 26, 32)
	paint_stone.call(19, 17, 28, 23)  # Central Accord Star Compass Court
	paint_stone.call(19, 9, 28, 12)   # Apex League Chamber Grand Forecourt
	# 3. West & East Geothermal Island Causeways linking to Accord Sanctum & Summit Healing Shrine!
	paint_stone.call(5, 18, 20, 20)
	paint_stone.call(5, 15, 11, 22)   # West Accord Sanctum island pad
	paint_stone.call(27, 18, 42, 20)
	paint_stone.call(36, 15, 42, 22)  # East Summit Healing Shrine island pad


func _paint_splice_port_layout() -> void:
	## Sevii Islands / Battle Resort Style Post-Game Harbor City for Splice Port (50x34 tiles = 800x544px):
	##  - Shimmering Western & Southern Fusion Harbor Bay with raised timber Conduit Ferry Pier
	##  - Grand Central Amber Splicer Crucible Plaza linking Grand Fusion Lab, Med-Bay & Tech-Mart
	##  - Clean Northern Promenade to Verdant Hollow & Eastern Coastal Boardwalk to Coral Atoll!
	for child in warps_root.get_children():
		if child is OverworldWarp or child is ZoneTransitionPortal:
			_carve_border_opening((child as Node2D).position, ATLAS_TILE_ROAD)
	var ex_rects: Array[Rect2] = get_building_exclusion_rects(4.0)
	var paint_stone := func(x0: int, y0: int, x1: int, y1: int, tile_ac: Vector2i = ATLAS_TILE_ROAD) -> void:
		for ty in range(y0, y1 + 1):
			for tx in range(x0, x1 + 1):
				if tx < 2 or tx > map_tiles_w - 3 or ty < 2 or ty > map_tiles_h - 3:
					continue
				var pt := Vector2((float(tx) + 0.5) * float(TILE_SIZE), (float(ty) + 0.5) * float(TILE_SIZE))
				var blocked := false
				for br in ex_rects:
					if br.has_point(pt):
						blocked = true
						break
				if not blocked:
					detail_layer.set_cell(Vector2i(tx, ty), 0, tile_ac)

	# 1. Western & South-West Prism Harbor Cove Water (clear of ReturnFerry at 112,304 -> tx=7,ty=19 & Angler at 156,336 -> tx=9,ty=21!)
	for wy in range(15, 32):
		for wx in range(2, 6):
			ground_layer.set_cell(Vector2i(wx, wy), 0, ATLAS_TILE_WATER)
			detail_layer.erase_cell(Vector2i(wx, wy))
	for wy_s in range(29, 32):
		for wx_s in range(2, 28):
			ground_layer.set_cell(Vector2i(wx_s, wy_s), 0, ATLAS_TILE_WATER)
			detail_layer.erase_cell(Vector2i(wx_s, wy_s))

	# 2. Raised Wooden Harbor Quay & Ferry Pier along West Cove (tx=6..10, ty=17..23)
	for py in range(17, 24):
		for px in range(6, 11):
			ground_layer.set_cell(Vector2i(px, py), 0, ATLAS_TILE_GROUND)
			detail_layer.set_cell(Vector2i(px, py), 0, ATLAS_TILE_SKYBRIDGE)
	# Ferry Boarding Finger Pier extending cleanly west into the bay (tx=3..5, ty=18..20)
	for py_f in range(18, 21):
		for px_f in range(3, 6):
			ground_layer.set_cell(Vector2i(px_f, py_f), 0, ATLAS_TILE_GROUND)
			detail_layer.set_cell(Vector2i(px_f, py_f), 0, ATLAS_TILE_SKYBRIDGE)

	# 3. Grand Central Amber Splicer Plaza (around 400, 304 -> tx=25, ty=19 & Crucible at 400, 208 -> tx=25, ty=13)
	paint_stone.call(20, 12, 30, 22)
	paint_stone.call(24, 2, 26, 13)   # North Verdant Hollow Promenade
	paint_stone.call(11, 18, 47, 20)  # Grand East-West Harbor Boulevard (Ferry Quay <-> Plaza <-> Coral Atoll)
	paint_stone.call(11, 10, 21, 14)  # NW Grand Fusion Lab forecourt (208, 160)
	paint_stone.call(30, 10, 46, 14)  # NE Splice Med-Bay & Archipelago Battle Cafe oceanfront terrace
	paint_stone.call(11, 20, 16, 27)  # SW Splice Tech-Mart lane (208, 416)
	paint_stone.call(11, 25, 22, 28)  # SW Tech-Mart front terrace
	paint_stone.call(23, 22, 32, 28)  # South-Central Sovereign Ribbon Syndicate resort promenade


func _paint_navigation_readability() -> void:
	## Enhances spatial readability across all 8 Kindle Isles habitats:
	##  - Paints weathered stepping-stone ground wear (ATLAS_TILE_PATH_STEP) flanking major roads
	##    and leading directly to Warden Arenas, Med-Bays/healers, Labs, and Shrines.
	##  - Adds unmistakable habitat terrain signatures (stream + rope-bridge in Fernhollow,
	##    glowing magma pockets & volcanic fissures in Kilnwick, Accord rune rings in Chrono-Ossuary).
	var cx: int = map_tiles_w / 2
	var cy: int = map_tiles_h / 2
	var ex_rects: Array[Rect2] = get_building_exclusion_rects(4.0)
	var is_clear_tile := func(tx: int, ty: int) -> bool:
		if tx < 3 or tx > map_tiles_w - 4 or ty < 3 or ty > map_tiles_h - 4:
			return false
		var g_ac := ground_layer.get_cell_atlas_coords(Vector2i(tx, ty))
		if g_ac == ATLAS_TILE_CLIFF or g_ac == ATLAS_TILE_WATER:
			return false
		var pt := Vector2((float(tx) + 0.5) * float(TILE_SIZE), (float(ty) + 0.5) * float(TILE_SIZE))
		for br in ex_rects:
			if br.has_point(pt):
				return false
		return true

	# 1. Stepping-stone ground wear spurs in front of Warden Arenas, Med-Bays, Labs & Shrines
	if is_instance_valid(ysort_entities):
		for ch in ysort_entities.get_children():
			if ch is OverworldBuilding:
				var b := ch as OverworldBuilding
				var preset := str(b.building_preset).strip_edges().to_lower()
				var is_priority := preset in ["med_bay", "paleo_lab", "warden_arena", "gym", "shrine", "observatory", "museum"]
				var door_t := Vector2i(
					clampi(int(roundf(b.position.x / float(TILE_SIZE))), 3, map_tiles_w - 4),
					clampi(int(roundf((b.position.y + 18.0) / float(TILE_SIZE))), 3, map_tiles_h - 4)
				)
				for dy in range(0, 3 if is_priority else 2):
					var c_step := Vector2i(door_t.x, clampi(door_t.y + dy, 3, map_tiles_h - 4))
					if is_clear_tile.call(c_step.x, c_step.y) and detail_layer.get_cell_source_id(c_step) == -1:
						detail_layer.set_cell(c_step, 0, ATLAS_TILE_PATH_STEP)
					if is_priority:
						for sx in [-1, 1]:
							var c_flank := Vector2i(clampi(c_step.x + sx, 3, map_tiles_w - 4), c_step.y)
							if is_clear_tile.call(c_flank.x, c_flank.y) and detail_layer.get_cell_source_id(c_flank) == -1 and dy == 0:
								detail_layer.set_cell(c_flank, 0, ATLAS_TILE_PATH_STEP)

	# 2. Subtle habitat terrain accents for immediate visual identity in 2D BW2 view
	#    (Skip towns that already painted bespoke rivers, canals, magma moats, ice lakes & geyser lagoons!)
	if zone_id in ["fernhollow", "ochrebasin", "amberlink_hub", "ashcradle", "bogstilt", "tideglass_cove", "frosthearth", "cycad_spire", "drakeperch", "rimwatch_camp", "geyserwind_hall"]:
		return
	match canonical_habitat_id:
		"triassic_basin":
			if zone_id == "fernhollow":
				# Crystal brook tucked cleanly in the south-east meadow (clear of all NPCs) with a wooden rope-bridge span!
				for ty in range(cy + 4, mini(map_tiles_h - 3, cy + 8)):
					for tx in range(cx + 7, mini(map_tiles_w - 3, cx + 11)):
						if is_clear_tile.call(tx, ty) and detail_layer.get_cell_source_id(Vector2i(tx, ty)) == -1:
							ground_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_WATER)
				# Walkable wooden rope-bridge crossing the brook
				for bx in range(cx + 7, mini(map_tiles_w - 4, cx + 11)):
					var by: int = clampi(cy + 5, 3, map_tiles_h - 4)
					ground_layer.set_cell(Vector2i(bx, by), 0, ATLAS_TILE_GROUND)
					detail_layer.set_cell(Vector2i(bx, by), 0, ATLAS_TILE_SKYBRIDGE)
				# Stepping-stone garden path around central plaza
				for off_t: Vector2i in [Vector2i(-4, 0), Vector2i(4, 0), Vector2i(0, -3), Vector2i(0, 3)]:
					var st := Vector2i(cx + off_t.x, cy + off_t.y)
					if is_clear_tile.call(st.x, st.y) and detail_layer.get_cell_source_id(st) == -1:
						detail_layer.set_cell(st, 0, ATLAS_TILE_PATH_STEP)

		"volcanic_caldera":
			# Glowing animated magma pools tucked beside outer basalt edges + pulsing magma fissure conduits
			for pool_r: Rect2i in [
				Rect2i(4, 4, 5, 3),
				Rect2i(map_tiles_w - 9, 4, 5, 3),
				Rect2i(4, map_tiles_h - 7, 5, 3),
				Rect2i(map_tiles_w - 9, map_tiles_h - 7, 5, 3),
			]:
				for ty in range(pool_r.position.y, pool_r.position.y + pool_r.size.y):
					for tx in range(pool_r.position.x, pool_r.position.x + pool_r.size.x):
						if is_clear_tile.call(tx, ty) and detail_layer.get_cell_source_id(Vector2i(tx, ty)) == -1:
							ground_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_WATER)
			# Animated glowing magma conduit accents framing the central forge plaza
			for off_c: Vector2i in [
				Vector2i(-4, -2), Vector2i(-3, -2), Vector2i(3, -2), Vector2i(4, -2),
				Vector2i(-4, 2), Vector2i(-3, 2), Vector2i(3, 2), Vector2i(4, 2),
			]:
				var cc := Vector2i(cx + off_c.x, cy + off_c.y)
				if is_clear_tile.call(cc.x, cc.y):
					detail_layer.set_cell(cc, 0, ATLAS_TILE_CONDUIT)

		"chrono_ossuary":
			# Animated Accord rune conduit ring framing the central Chrono-Rift plaza
			for rx in range(cx - 4, cx + 5):
				for ry in [cy - 3, cy + 3]:
					if is_clear_tile.call(rx, ry):
						detail_layer.set_cell(Vector2i(rx, ry), 0, ATLAS_TILE_CONDUIT)
			for ry2 in range(cy - 2, cy + 3):
				for rx2 in [cx - 4, cx + 4]:
					if is_clear_tile.call(rx2, ry2):
						detail_layer.set_cell(Vector2i(rx2, ry2), 0, ATLAS_TILE_CONDUIT)
			# Abyssal temporal rift pools in upper sanctuary corners
			for pool_c: Rect2i in [Rect2i(4, 4, 4, 3), Rect2i(map_tiles_w - 8, 4, 4, 3)]:
				for ty in range(pool_c.position.y, pool_c.position.y + pool_c.size.y):
					for tx in range(pool_c.position.x, pool_c.position.x + pool_c.size.x):
						if is_clear_tile.call(tx, ty) and detail_layer.get_cell_source_id(Vector2i(tx, ty)) == -1:
							ground_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_WATER)

		"obsidian_badlands":
			# Storm-glass electric conduit accents along plaza edges
			for off_o: Vector2i in [Vector2i(-3, -2), Vector2i(3, -2), Vector2i(-3, 2), Vector2i(3, 2)]:
				var oc := Vector2i(cx + off_o.x, cy + off_o.y)
				if is_clear_tile.call(oc.x, oc.y):
					detail_layer.set_cell(oc, 0, ATLAS_TILE_CONDUIT)

		"sunken_reef":
			# Tide-cut coral water basins framing north corners
			for pool_s: Rect2i in [Rect2i(4, 4, 5, 3), Rect2i(map_tiles_w - 9, 4, 5, 3)]:
				for ty in range(pool_s.position.y, pool_s.position.y + pool_s.size.y):
					for tx in range(pool_s.position.x, pool_s.position.x + pool_s.size.x):
						if is_clear_tile.call(tx, ty) and detail_layer.get_cell_source_id(Vector2i(tx, ty)) == -1:
							ground_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_WATER)


func _decorate_bw2_environment() -> void:
	# Subtle Gen 5 atmospheric CanvasModulate tint tailored cleanly to the 8 habitats
	if get_node_or_null("EraLightingTint") == null:
		var mod := CanvasModulate.new()
		mod.name = "EraLightingTint"
		match canonical_habitat_id:
			"triassic_basin":
				mod.color = Color(0.99, 0.98, 0.93, 1.0)
			"volcanic_caldera":
				mod.color = Color(1.00, 0.93, 0.88, 1.0)
			"amber_canopy":
				mod.color = Color(0.96, 0.99, 0.92, 1.0)
			"coastal_lagoon":
				mod.color = Color(0.99, 0.99, 0.95, 1.0)
			"obsidian_badlands":
				mod.color = Color(0.91, 0.94, 1.00, 1.0)
			"glacial_ridge":
				mod.color = Color(0.94, 0.98, 1.00, 1.0)
			"sunken_reef":
				mod.color = Color(0.93, 0.99, 0.98, 1.0)
			"chrono_ossuary":
				mod.color = Color(0.94, 0.91, 1.00, 1.0)
			_:
				mod.color = Color(0.96, 0.96, 0.98, 1.0)
		add_child(mod)

	# Mount iconic Y-sorted 8-Habitat Landmarks & Junction Signposts (TEXTURE_FILTER_NEAREST, integer-snapped)
	habitat_landmark_count = HabitatLandmarkKit.decorate_zone_for_habitat(self, canonical_habitat_id)

	var lamp_tex := _load_prop_tex("res://assets/tiles/bw2/bw2_streetlamp.png")
	var fence_tex := _load_prop_tex("res://assets/tiles/bw2/bw2_fence.png")
	var fern_tex := _load_prop_tex("res://assets/tiles/bw2/bw2_fern_prop.png")
	var pond_tex := _load_prop_tex("res://assets/tiles/bw2/bw2_water_pond.png")
	var light_tex := _make_lamp_light_tex(96)

	var cx_px := float(map_tiles_w / 2) * float(TILE_SIZE)
	var cy_px := float(map_tiles_h / 2) * float(TILE_SIZE)

	# Place warm glowing Paleo-Tech streetlamps framing the central town/route plaza
	if lamp_tex != null:
		var lamp_spots: Array[Vector2] = [
			Vector2(cx_px - 68.0, cy_px - 44.0),
			Vector2(cx_px + 68.0, cy_px - 44.0),
			Vector2(cx_px - 68.0, cy_px + 54.0),
			Vector2(cx_px + 68.0, cy_px + 54.0),
		]
		for lp in lamp_spots:
			if _is_prop_spot_clear(lp, 26.0):
				_spawn_bw2_lamp(lp, lamp_tex, light_tex)

	# Zone-tailored handcrafted BW2 scenic props for Basalt Haven & Route 1 vertical slice
	if zone_id == "basalt_haven":
		if pond_tex != null:
			_spawn_ground_prop(Vector2(104.0, 240.0), pond_tex, 74.0, -4)
		if fence_tex != null:
			# North-East Scenic Overlook Railing facing Epoch Citadel + Cozy House Garden Fences
			for fx: float in [464.0, 492.0, 520.0, 548.0, 576.0, 604.0]:
				_spawn_ysort_prop(Vector2(fx, 100.0), fence_tex, 22.0)
			for fx2: float in [112.0, 140.0, 228.0, 474.0, 576.0, 604.0]:
				_spawn_ysort_prop(Vector2(fx2, 434.0), fence_tex, 22.0)
		if fern_tex != null:
			for fp: Vector2 in [
				Vector2(88.0, 104.0), Vector2(124.0, 128.0), Vector2(256.0, 118.0),
				Vector2(280.0, 148.0), Vector2(96.0, 316.0), Vector2(616.0, 296.0),
				Vector2(280.0, 356.0), Vector2(424.0, 356.0), Vector2(256.0, 228.0), Vector2(436.0, 228.0),
			]:
				_spawn_ysort_prop(fp, fern_tex, 26.0)
	elif zone_id == "route_1":
		if fence_tex != null:
			for fy: float in [136.0, 200.0, 344.0, 440.0]:
				_spawn_ysort_prop(Vector2(336.0, fy), fence_tex, 22.0)
				_spawn_ysort_prop(Vector2(432.0, fy), fence_tex, 22.0)
		if pond_tex != null:
			_spawn_ground_prop(Vector2(520.0, 456.0), pond_tex, 82.0, -4)
		if fern_tex != null:
			for fp: Vector2 in [
				Vector2(96.0, 112.0), Vector2(126.0, 256.0), Vector2(660.0, 152.0),
				Vector2(648.0, 220.0), Vector2(118.0, 472.0), Vector2(548.0, 456.0),
			]:
				_spawn_ysort_prop(fp, fern_tex, 28.0)
	else:
		_decorate_modular_settlement_biome(fern_tex, fence_tex, lamp_tex, light_tex, pond_tex)


func _paint_biome_settlement_accents(road_tile: Vector2i) -> void:
	## Adds readable cobblestone town plazas, coastal reef water coves, marsh channels,
	## alpine thermal pools, and caldera walkways while keeping every building door 100% clear.
	var cx: int = map_tiles_w / 2
	var cy: int = map_tiles_h / 2
	var ex_rects: Array[Rect2] = get_building_exclusion_rects(6.0)
	var is_tile_building_free := func(tx: int, ty: int) -> bool:
		var pt := Vector2((float(tx) + 0.5) * float(TILE_SIZE), (float(ty) + 0.5) * float(TILE_SIZE))
		for br in ex_rects:
			if br.has_point(pt):
				return false
		return true

	var is_water_tile_clear := func(tx: int, ty: int) -> bool:
		if not is_tile_building_free.call(tx, ty):
			return false
		var pt := Vector2((float(tx) + 0.5) * float(TILE_SIZE), (float(ty) + 0.5) * float(TILE_SIZE))
		if is_instance_valid(ysort_entities):
			for ch in ysort_entities.get_children():
				if ch is Node2D and not (ch is OverworldBuilding):
					if (ch as Node2D).position.distance_to(pt) < 28.0:
						return false
		if is_instance_valid(spawns_root):
			for sp in spawns_root.get_children():
				if sp is Node2D and (sp as Node2D).position.distance_to(pt) < 32.0:
					return false
		return true

	match zone_id:
		"tideglass_cove":
			# Eastern turquoise harbor basin (clear of MaritimeMuseum & FerryDock) + wide timber harbor quay
			for ty in range(3, map_tiles_h - 3):
				for tx in range(map_tiles_w - 6, map_tiles_w - 2):
					if is_tile_building_free.call(tx, ty) and not (ty >= 26 and ty <= 29):
						ground_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_WATER)
						detail_layer.erase_cell(Vector2i(tx, ty))
			# Walkable wooden quay pier leading east to TideglassBasaltFerry (756, 444 -> tx 47, ty 27..28)
			for tx in range(map_tiles_w - 8, map_tiles_w - 3):
				for ty in [27, 28]:
					ground_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_GROUND)
					detail_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_SKYBRIDGE)
			# Grand coastal plaza ring around central square
			for ty in range(cy - 3, cy + 4):
				for tx in range(cx - 5, cx + 6):
					if is_tile_building_free.call(tx, ty):
						detail_layer.set_cell(Vector2i(tx, ty), 0, road_tile)
		"bogstilt":
			# Jurassic marsh pools framing stilt village corners + two scenic foreground marsh basins beside boardwalks!
			for pool_rect: Rect2i in [
				Rect2i(3, 3, 7, 5), Rect2i(map_tiles_w - 10, 3, 7, 5),
				Rect2i(3, map_tiles_h - 8, 6, 5), Rect2i(map_tiles_w - 9, map_tiles_h - 8, 6, 5),
				Rect2i(15, 20, 5, 4), Rect2i(31, 22, 5, 4),
			]:
				for ty in range(pool_rect.position.y, pool_rect.position.y + pool_rect.size.y):
					for tx in range(pool_rect.position.x, pool_rect.position.x + pool_rect.size.x):
						if is_water_tile_clear.call(tx, ty) and detail_layer.get_cell_source_id(Vector2i(tx, ty)) == -1:
							ground_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_WATER)
		"frosthearth":
			# Steaming geothermal mineral pools tucked into NW/NE alpine alcoves + scenic foreground thermal spring
			for pool_rect: Rect2i in [
				Rect2i(4, 4, 6, 4), Rect2i(map_tiles_w - 10, 4, 6, 4),
				Rect2i(31, 21, 5, 4),
			]:
				for ty in range(pool_rect.position.y, pool_rect.position.y + pool_rect.size.y):
					for tx in range(pool_rect.position.x, pool_rect.position.x + pool_rect.size.x):
						if is_water_tile_clear.call(tx, ty) and detail_layer.get_cell_source_id(Vector2i(tx, ty)) == -1:
							ground_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_WATER)
		"cycad_spire":
			# Lush prehistoric canopy courtyard + dense perimeter canopy overhang fronds
			for ty in range(cy - 3, cy + 4):
				for tx in range(cx - 4, cx + 5):
					if is_tile_building_free.call(tx, ty):
						detail_layer.set_cell(Vector2i(tx, ty), 0, road_tile)
			for ty in range(2, map_tiles_h - 2):
				for tx in [2, map_tiles_w - 3]:
					if detail_layer.get_cell_source_id(Vector2i(tx, ty)) == -1:
						roof_canopy_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_CANOPY)
		"rimwatch_camp", "geyserwind_hall", "ashcradle", "drakeperch":
			# Broad fortified basalt courtyard cleanly paved with matching stone tiles
			for ty in range(cy - 3, cy + 4):
				for tx in range(cx - 5, cx + 6):
					if is_tile_building_free.call(tx, ty):
						detail_layer.set_cell(Vector2i(tx, ty), 0, road_tile)


func _decorate_modular_settlement_biome(
	fern_tex: Texture2D,
	fence_tex: Texture2D,
	lamp_tex: Texture2D,
	light_tex: ImageTexture,
	pond_tex: Texture2D
) -> void:
	var supported: PackedStringArray = [
		"ashcradle", "bogstilt", "tideglass_cove", "frosthearth",
		"cycad_spire", "drakeperch", "rimwatch_camp", "geyserwind_hall",
		"route_rest_mirewatch", "route_rest_canopy",
	]
	if not supported.has(zone_id):
		return
	var map_px := get_map_pixel_size()
	var cx_px := map_px.x * 0.5
	var cy_px := map_px.y * 0.5
	var ex_rects := get_building_exclusion_rects(14.0)
	var is_clear_of_buildings_and_roads := func(pos: Vector2, allow_road: bool = false) -> bool:
		if pos.x < 44.0 or pos.y < 44.0 or pos.x > map_px.x - 44.0 or pos.y > map_px.y - 44.0:
			return false
		var tc := Vector2i(int(pos.x / float(TILE_SIZE)), int(pos.y / float(TILE_SIZE)))
		if ground_layer.get_cell_atlas_coords(tc) in [ATLAS_TILE_CLIFF, ATLAS_TILE_WATER]:
			return false
		if not allow_road and detail_layer.get_cell_source_id(tc) != -1:
			return false
		for br in ex_rects:
			if br.has_point(pos):
				return false
		return _is_prop_spot_clear(pos, 26.0)

	# Extra warm plaza lanterns along upper and lower town avenues
	if lamp_tex != null:
		var extra_lamps: Array[Vector2] = [
			Vector2(cx_px - 128.0, cy_px - 44.0),
			Vector2(cx_px + 128.0, cy_px - 44.0),
			Vector2(cx_px - 128.0, cy_px + 68.0),
			Vector2(cx_px + 128.0, cy_px + 68.0),
		]
		for lp in extra_lamps:
			if is_clear_of_buildings_and_roads.call(lp, true):
				_spawn_bw2_lamp(lp, lamp_tex, light_tex)

	# Perimeter prehistoric ferns / cycad fronds framed cleanly along town borders & garden alcoves
	if fern_tex != null:
		var step_x: float = 54.0 if zone_id == "cycad_spire" else 76.0
		var step_y: float = 52.0 if zone_id == "cycad_spire" else 72.0
		var y_cur := 56.0
		while y_cur < map_px.y - 52.0:
			for x_side in [52.0, map_px.x - 52.0]:
				var pt := Vector2(x_side, y_cur)
				if is_clear_of_buildings_and_roads.call(pt, false):
					_spawn_ysort_prop(pt, fern_tex, 30.0 if zone_id == "cycad_spire" else 24.0)
			y_cur += step_y
		var x_cur := 88.0
		while x_cur < map_px.x - 84.0:
			for y_side in [58.0, map_px.y - 58.0]:
				var pt2 := Vector2(x_cur, y_side)
				if is_clear_of_buildings_and_roads.call(pt2, false):
					_spawn_ysort_prop(pt2, fern_tex, 28.0 if zone_id == "cycad_spire" else 24.0)
			x_cur += step_x

	# Warm prehistoric fern accents flanking the plaza edges (natural cedar-tinted timber rails on docks)
	if fern_tex != null and zone_id in ["tideglass_cove", "cycad_spire", "bogstilt", "route_rest_mirewatch", "route_rest_canopy", "rimwatch_camp"]:
		for fx_off in [-104.0, -76.0, 76.0, 104.0]:
			var fpt := Vector2(cx_px + fx_off, cy_px + 86.0)
			if is_clear_of_buildings_and_roads.call(fpt, false):
				_spawn_ysort_prop(fpt, fern_tex, 24.0)

	# Subtle reflection pond for Kilnwick / Rest Cabins
	if pond_tex != null and zone_id in ["ashcradle", "route_rest_mirewatch", "route_rest_canopy"]:
		var ppt := Vector2(116.0, map_px.y - 110.0)
		if is_clear_of_buildings_and_roads.call(ppt, false):
			_spawn_ground_prop(ppt, pond_tex, 74.0, -4)


func _load_prop_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path) as Texture2D
	return null


func _make_lamp_light_tex(sz: int) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(float(x) - half, float(y) - half).length() / half
			var a := clampf(1.0 - d * d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	return ImageTexture.create_from_image(img)


func _is_prop_spot_clear(world_pos: Vector2, min_dist: float) -> bool:
	for br in get_building_exclusion_rects(8.0):
		if br.has_point(world_pos):
			return false
	for ch in ysort_entities.get_children():
		if ch is Node2D and (ch as Node2D).position.distance_to(world_pos) < min_dist:
			return false
	for sp in spawns_root.get_children():
		if sp is Node2D and (sp as Node2D).position.distance_to(world_pos) < min_dist:
			return false
	return true


func _spawn_bw2_lamp(world_pos: Vector2, tex: Texture2D, light_tex: ImageTexture) -> void:
	var holder := Node2D.new()
	holder.position = world_pos.round()
	holder.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sc := clampf(34.0 / maxf(1.0, tex.get_size().y), 0.16, 1.0)
	sp.scale = Vector2(sc, sc)
	sp.offset = Vector2(0.0, -tex.get_size().y * 0.45)
	holder.add_child(sp)
	var glow := PointLight2D.new()
	glow.position = Vector2(0.0, -24.0)
	glow.color = Color(1.0, 0.78, 0.36, 1.0)
	glow.energy = 0.56
	glow.texture = light_tex
	glow.texture_scale = 1.25
	holder.add_child(glow)
	# Subtle additive amber halo around lantern glass without washing out nearby pixel sprites
	var halo := AnimatedBiomeProp.new()
	halo.prop_kind = "warm_window_halo"
	halo.position = Vector2(0.0, -24.0)
	halo.glow_radius_px = 18.0
	halo.glow_strength = 0.24
	halo.glow_color = Color("#FFBA48")
	holder.add_child(halo)
	ysort_entities.add_child(holder)


func _spawn_ysort_prop(world_pos: Vector2, tex: Texture2D, target_h: float) -> void:
	if not _is_prop_spot_clear(world_pos, 22.0):
		return
	var sp := Sprite2D.new()
	sp.position = world_pos.round()
	sp.texture = tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sc := clampf(target_h / maxf(1.0, tex.get_size().y), 0.14, 1.0)
	sp.scale = Vector2(sc, sc)
	sp.offset = Vector2(0.0, -tex.get_size().y * 0.42)
	ysort_entities.add_child(sp)


func _spawn_ground_prop(world_pos: Vector2, tex: Texture2D, target_w: float, z_ord: int) -> void:
	var sp := Sprite2D.new()
	sp.position = world_pos.round()
	sp.z_index = z_ord
	sp.texture = tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sc := clampf(target_w / maxf(1.0, tex.get_size().x), 0.14, 1.0)
	sp.scale = Vector2(sc, sc)
	add_child(sp)


func _carve_border_opening(world_pos: Vector2, road_tile: Vector2i) -> void:
	var tx: int = clampi(int(world_pos.x / float(TILE_SIZE)), 0, map_tiles_w - 1)
	var ty: int = clampi(int(world_pos.y / float(TILE_SIZE)), 0, map_tiles_h - 1)
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var p := Vector2i(clampi(tx + dx, 0, map_tiles_w - 1), clampi(ty + dy, 0, map_tiles_h - 1))
			ground_layer.set_cell(p, 0, ATLAS_TILE_GROUND)
			detail_layer.set_cell(p, 0, road_tile)
			roof_canopy_layer.erase_cell(p)


func _paint_road_line(from_t: Vector2i, to_t: Vector2i, road_tile: Vector2i) -> void:
	var cur := from_t
	while cur.x != to_t.x:
		detail_layer.set_cell(cur, 0, road_tile)
		detail_layer.set_cell(Vector2i(cur.x, clampi(cur.y + 1, 2, map_tiles_h - 3)), 0, road_tile)
		cur.x += 1 if to_t.x > cur.x else -1
	while cur.y != to_t.y:
		detail_layer.set_cell(cur, 0, road_tile)
		detail_layer.set_cell(Vector2i(clampi(cur.x + 1, 2, map_tiles_w - 3), cur.y), 0, road_tile)
		cur.y += 1 if to_t.y > cur.y else -1
	detail_layer.set_cell(to_t, 0, road_tile)


func _paint_habitat_zones(node: Node) -> void:
	if node is HabitatEncounterZone:
		var hz := node as HabitatEncounterZone
		var col := hz.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if col != null and col.shape is RectangleShape2D:
			var sz: Vector2 = (col.shape as RectangleShape2D).size
			var tl: Vector2 = hz.position + col.position - sz * 0.5
			var br: Vector2 = hz.position + col.position + sz * 0.5
			var x0 := clampi(int(floor(tl.x / float(TILE_SIZE))), 2, map_tiles_w - 3)
			var y0 := clampi(int(floor(tl.y / float(TILE_SIZE))), 2, map_tiles_h - 3)
			var x1 := clampi(int(ceil(br.x / float(TILE_SIZE))) - 1, 2, map_tiles_w - 3)
			var y1 := clampi(int(ceil(br.y / float(TILE_SIZE))) - 1, 2, map_tiles_h - 3)
			for ty in range(y0, y1 + 1):
				for tx in range(x0, x1 + 1):
					detail_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_TALL_GRASS)
	if node is ThermalLiquidZone:
		var lz := node as ThermalLiquidZone
		if lz.liquid_type == "water":
			var sz_w: Vector2 = lz.zone_size
			var tl_w: Vector2 = lz.position - sz_w * 0.5
			var br_w: Vector2 = lz.position + sz_w * 0.5
			var x0w := clampi(int(floor(tl_w.x / float(TILE_SIZE))), 2, map_tiles_w - 3)
			var y0w := clampi(int(floor(tl_w.y / float(TILE_SIZE))), 2, map_tiles_h - 3)
			var x1w := clampi(int(ceil(br_w.x / float(TILE_SIZE))) - 1, 2, map_tiles_w - 3)
			var y1w := clampi(int(ceil(br_w.y / float(TILE_SIZE))) - 1, 2, map_tiles_h - 3)
			for ty in range(y0w, y1w + 1):
				for tx in range(x0w, x1w + 1):
					ground_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_WATER)
					detail_layer.erase_cell(Vector2i(tx, ty))
	for child in node.get_children():
		_paint_habitat_zones(child)


func _build_map_boundaries() -> void:
	## Global Authoritative Overworld Collisions across ALL 16 zones:
	##  - MapBoundaries (Layer 1): Outer map border + every ATLAS_TILE_CLIFF rim tile (coalesced runs)
	##  - WaterColliders (Layer 1): Every non-skimmable ATLAS_TILE_WATER tile (skipping ThermalLiquidZone cells)
	##  - PropColliders (Layer 2): Solid footprints for fences, streetlamps, and overlook railings
	_boundary_body = get_node_or_null("MapBoundaries") as StaticBody2D
	if _boundary_body == null:
		_boundary_body = StaticBody2D.new()
		_boundary_body.name = "MapBoundaries"
		add_child(_boundary_body)
	_boundary_body.collision_layer = 1
	_boundary_body.collision_mask = 0
	for ch in _boundary_body.get_children():
		ch.queue_free()

	var sz := get_map_pixel_size()
	var t := 16.0
	_add_rect_to_body(_boundary_body, Rect2(0.0, -t, sz.x, t))
	_add_rect_to_body(_boundary_body, Rect2(0.0, sz.y, sz.x, t))
	_add_rect_to_body(_boundary_body, Rect2(-t, 0.0, t, sz.y))
	_add_rect_to_body(_boundary_body, Rect2(sz.x, 0.0, t, sz.y))
	if zone_id == "bellwick":
		preload("res://overworld/bellwick.gd").barriers(self, _boundary_body)

	# Collect any skimmable ThermalLiquidZone rects so Thermal Skimmer waters keep their own toggleable shore collider
	var skim_rects: Array[Rect2] = []
	_collect_thermal_liquid_rects(self, skim_rects)

	var water_body := get_node_or_null("WaterColliders") as StaticBody2D
	if water_body == null:
		water_body = StaticBody2D.new()
		water_body.name = "WaterColliders"
		add_child(water_body)
	water_body.collision_layer = 1
	water_body.collision_mask = 0
	for wch in water_body.get_children():
		wch.queue_free()

	# Coalesce horizontal runs of ATLAS_TILE_CLIFF -> MapBoundaries (Layer 1) and non-skimmable ATLAS_TILE_WATER -> WaterColliders (Layer 1)
	if is_instance_valid(ground_layer):
		for ty in range(map_tiles_h):
			var cliff_start := -1
			var water_start := -1
			for tx in range(map_tiles_w + 1):
				var is_cliff := false
				var is_solid_water := false
				if tx < map_tiles_w:
					var cell := Vector2i(tx, ty)
					var ac := ground_layer.get_cell_atlas_coords(cell)
					var has_walkable_deck := false
					if is_instance_valid(detail_layer) and detail_layer.get_cell_source_id(cell) != -1:
						var dac := detail_layer.get_cell_atlas_coords(cell)
						has_walkable_deck = (dac == ATLAS_TILE_ROAD or dac == ATLAS_TILE_SKYBRIDGE or dac == ATLAS_TILE_CONDUIT or dac == ATLAS_TILE_PATH_STEP)
					if ac == ATLAS_TILE_CLIFF and not has_walkable_deck:
						is_cliff = true
					elif ac == ATLAS_TILE_WATER and not has_walkable_deck:
						var tile_center := Vector2((float(tx) + 0.5) * float(TILE_SIZE), (float(ty) + 0.5) * float(TILE_SIZE))
						var in_skim := false
						for sr in skim_rects:
							if sr.has_point(tile_center):
								in_skim = true
								break
						is_solid_water = not in_skim
				if is_cliff and cliff_start < 0:
					cliff_start = tx
				elif not is_cliff and cliff_start >= 0:
					_add_rect_to_body(_boundary_body, Rect2(
						float(cliff_start * TILE_SIZE), float(ty * TILE_SIZE),
						float((tx - cliff_start) * TILE_SIZE), float(TILE_SIZE)
					))
					cliff_start = -1
				if is_solid_water and water_start < 0:
					water_start = tx
				elif not is_solid_water and water_start >= 0:
					_add_rect_to_body(water_body, Rect2(
						float(water_start * TILE_SIZE), float(ty * TILE_SIZE),
						float((tx - water_start) * TILE_SIZE), float(TILE_SIZE)
					))
					water_start = -1

	# Layer 2 solid colliders for fences, streetlamps, and overlook railings
	var prop_body := get_node_or_null("PropColliders") as StaticBody2D
	if prop_body == null:
		prop_body = StaticBody2D.new()
		prop_body.name = "PropColliders"
		add_child(prop_body)
	prop_body.collision_layer = 2
	prop_body.collision_mask = 0
	for pch in prop_body.get_children():
		pch.queue_free()

	if zone_id == "basalt_haven":
		# Solid North-East Scenic Overlook railing SPLIT cleanly around the wooden fishing pier mouth (x=560..592)!
		_add_rect_to_body(prop_body, Rect2(448.0, 92.0, 112.0, 10.0))
		_add_rect_to_body(prop_body, Rect2(592.0, 92.0, 48.0, 10.0))
		# Strictly solid wooden side guardrails flanking the 4-tile NE Fishing Pier (player walks safely out to y=32, never into water!)
		_add_rect_to_body(prop_body, Rect2(554.0, 32.0, 8.0, 62.0))
		_add_rect_to_body(prop_body, Rect2(590.0, 32.0, 8.0, 62.0))
		# Solid South garden fence lines flanking Player's House & Rory's House yards
		_add_rect_to_body(prop_body, Rect2(96.0, 428.0, 62.0, 12.0))
		_add_rect_to_body(prop_body, Rect2(218.0, 428.0, 26.0, 12.0))
		_add_rect_to_body(prop_body, Rect2(462.0, 428.0, 26.0, 12.0))
		_add_rect_to_body(prop_body, Rect2(566.0, 428.0, 56.0, 12.0))
		# Tight iron-and-wood Street Lantern post bases framing Ammonite Courtyard & Pier entrance
		for lp: Vector2 in [
			Vector2(284.0, 238.0), Vector2(422.0, 246.0),
			Vector2(292.0, 344.0), Vector2(414.0, 330.0),
			Vector2(600.0, 108.0),
		]:
			_add_rect_to_body(prop_body, Rect2(lp.x - 3.0, lp.y - 3.0, 6.0, 6.0))
		# Interactive Wooden Park Benches flanking Ammonite Courtyard & Scenic Overlook (1:1 with HD-2D benches!)
		# Each BenchInteractable provides its own Layer 2 solid collider AND smooth [E] sit/stand!
		_mount_basalt_haven_benches()
		# Solid Wooden Supply Crates aligned 1:1 with 3D crates beside Lab West flank (18.4, 10.9) & Player's House SW yard (8.38, 25.18)
		_add_rect_to_body(prop_body, Rect2(286.0, 168.0, 16.0, 12.0))
		_add_rect_to_body(prop_body, Rect2(126.0, 396.0, 16.0, 12.0))
		# Solid 2D Colliders matching von Valencius Lab's East Greenhouse Wing, Exterior Dressing & Amber-Core Relay Box!
		_add_rect_to_body(prop_body, Rect2(396.0, 140.0, 42.0, 52.0))
		_add_rect_to_body(prop_body, Rect2(374.0, 188.0, 20.0, 14.0))
		# Tight trunk-only colliders for 3D Town Trees & major cliff-edge Basalt Outcrops (small ground rocks, ferns & pebbles are 100% passable!)
		for tree_d: Dictionary in HD2DOverworldStage.get_playable_decorative_trees("basalt_haven"):
			var tp3: Vector3 = tree_d["pos"] as Vector3
			_add_rect_to_body(prop_body, Rect2(tp3.x * 16.0 - 4.0, tp3.z * 16.0 - 4.0, 8.0, 8.0))
		for basalt_m: Vector2 in [
			Vector2(16.4, 10.2), Vector2(23.2, 6.2),
			Vector2(5.8, 22.3), Vector2(41.0, 26.8),
		]:
			_add_rect_to_body(prop_body, Rect2(basalt_m.x * 16.0 - 7.0, basalt_m.y * 16.0 - 6.0, 14.0, 12.0))
		# Tight base colliders for the 2 tall Carved Stone Lanterns flanking Basalt Haven North Gate
		for gate_prop_m: Vector2 in [
			Vector2(8.15, 6.3), Vector2(13.85, 6.3),
		]:
			_add_rect_to_body(prop_body, Rect2(gate_prop_m.x * 16.0 - 3.0, gate_prop_m.y * 16.0 - 3.0, 6.0, 6.0))
		# Scenic waterfront flower planters flanking WaterfrontDockBench (1:1 aligned to 3D planters; stale relocated Wheelworks collider removed!)
		_add_rect_to_body(prop_body, Rect2(422.0 - 6.0, 124.0 - 4.0, 12.0, 8.0))
		_add_rect_to_body(prop_body, Rect2(492.0 - 6.0, 124.0 - 4.0, 12.0, 8.0))
		# Pier supply crates, Fishing Pier signpost & North Gatehouse Arch left/right carved stone pillars
		_add_rect_to_body(prop_body, Rect2(37.2 * 16.0 - 7.0, 6.8 * 16.0 - 6.0, 14.0, 12.0))
		_add_rect_to_body(prop_body, Rect2(34.5 * 16.0 - 4.0, 6.6 * 16.0 - 4.0, 8.0, 8.0))
		_add_rect_to_body(prop_body, Rect2(8.65 * 16.0 - 8.0, 4.8 * 16.0 - 6.0, 16.0, 12.0))
		_add_rect_to_body(prop_body, Rect2(13.35 * 16.0 - 8.0, 4.8 * 16.0 - 6.0, 16.0, 12.0))
	elif zone_id == "route_1":
		# Trim Route 1 Trailside Fences (keep road & grass access wide and snag-free!)
		for fz: float in [9.5, 13.5, 22.5, 27.5]:
			_add_rect_to_body(prop_body, Rect2(20.8 * 16.0 - 9.0, fz * 16.0 - 3.0, 18.0, 6.0))
			_add_rect_to_body(prop_body, Rect2(27.2 * 16.0 - 9.0, fz * 16.0 - 3.0, 18.0, 6.0))
		# Route 1 Reflective Marsh Pool solid water collider (Vector3(32.5, 0.04, 28.5), 5.2m x 3.4m)
		_add_rect_to_body(water_body, Rect2(32.5 * 16.0 - 42.0, 28.5 * 16.0 - 27.0, 84.0, 54.0))
		# Route 1 Major Basalt Outcrops & Tree Trunks only (all small trail rocks, pebbles & crystals are 100% passable!)
		for rbp: Vector2 in [
			Vector2(19.6, 20.6), Vector2(29.2, 21.8), Vector2(19.2, 13.8),
			Vector2(29.0, 13.8), Vector2(18.0, 30.2), Vector2(29.6, 25.0),
		]:
			_add_rect_to_body(prop_body, Rect2(rbp.x * 16.0 - 7.0, rbp.y * 16.0 - 6.0, 14.0, 12.0))
		for rtree_d: Dictionary in HD2DOverworldStage.get_playable_decorative_trees("route_1"):
			var rtp3: Vector3 = rtree_d["pos"] as Vector3
			_add_rect_to_body(prop_body, Rect2(rtp3.x * 16.0 - 4.0, rtp3.z * 16.0 - 4.0, 8.0, 8.0))
		# Route 1 Northern Arch left/right stone pillars (24.0 ± 2.8, z=5.4)
		_add_rect_to_body(prop_body, Rect2(21.2 * 16.0 - 7.0, 5.4 * 16.0 - 6.0, 14.0, 12.0))
		_add_rect_to_body(prop_body, Rect2(26.8 * 16.0 - 7.0, 5.4 * 16.0 - 6.0, 14.0, 12.0))
	elif zone_id == "ochrebasin":
		for otree_d: Dictionary in HD2DOverworldStage.get_playable_decorative_trees("ochrebasin"):
			var otp3: Vector3 = otree_d["pos"] as Vector3
			_add_rect_to_body(prop_body, Rect2(otp3.x * 16.0 - 4.0, otp3.z * 16.0 - 4.0, 8.0, 8.0))
		# Only the 4 actual corner basalt outcrops (removed 2 invisible colliders & 2 small rock debris blockers!)
		for obp: Vector2 in [
			Vector2(8.5, 9.8), Vector2(35.5, 9.8),
			Vector2(8.2, 26.8), Vector2(35.8, 26.8),
		]:
			_add_rect_to_body(prop_body, Rect2(obp.x * 16.0 - 7.0, obp.y * 16.0 - 6.0, 14.0, 12.0))


func _mount_basalt_haven_benches() -> void:
	if ysort_entities == null:
		return
	var specs: Array[Dictionary] = [
		{
			"name": "BenchPlazaNE",
			"id": "bh_bench_plaza_ne",
			"pos": Vector2(402.0, 246.0),
			"facing": Vector2.DOWN,
			"dismount": Vector2(0.0, 16.0),
			"follower_off": Vector2(-22.0, 4.0),
		},
		{
			"name": "BenchPlazaSW",
			"id": "bh_bench_plaza_sw",
			"pos": Vector2(302.0, 330.0),
			"facing": Vector2.UP,
			"dismount": Vector2(0.0, -16.0),
			"follower_off": Vector2(-22.0, -4.0),
		},
		{
			"name": "BenchPlazaSE",
			"id": "bh_bench_plaza_se",
			"pos": Vector2(388.0, 338.0),
			"facing": Vector2.UP,
			"dismount": Vector2(0.0, -16.0),
			"follower_off": Vector2(22.0, -4.0),
		},
		{
			"name": "BenchOverlookNE",
			"id": "bh_bench_overlook_ne",
			"pos": Vector2(526.0, 118.0),
			"facing": Vector2.UP,
			"dismount": Vector2(0.0, 16.0), # Dismount south onto paved overlook deck, clear of north railing!
			"follower_off": Vector2(-22.0, 4.0),
		},
	]
	for sp in specs:
		var bn_name: String = str(sp["name"])
		if ysort_entities.get_node_or_null(bn_name) != null:
			continue
		var bench := BenchInteractable.new()
		bench.name = bn_name
		bench.bench_id = str(sp["id"])
		bench.position = sp["pos"] as Vector2
		bench.bench_size = Vector2(24.0, 10.0)
		bench.seat_facing = sp["facing"] as Vector2
		bench.stand_up_offset = sp["dismount"] as Vector2
		bench.follower_seat_offset = sp["follower_off"] as Vector2
		bench.draw_2d_bench = false # 3D HD-2D park bench renders 1:1 in HD2DOverworldStage
		ysort_entities.add_child(bench)


func _collect_thermal_liquid_rects(node: Node, out_rects: Array[Rect2]) -> void:
	if node is Node3D or node is CanvasLayer or node is SubViewport or node is TileMapLayer:
		return
	if node is ThermalLiquidZone:
		var lz := node as ThermalLiquidZone
		if lz.liquid_type != "lava":
			out_rects.append(Rect2(lz.position - lz.zone_size * 0.5, lz.zone_size))
		return
	for ch in node.get_children():
		_collect_thermal_liquid_rects(ch, out_rects)


func _add_bound_rect(r: Rect2) -> void:
	_add_rect_to_body(_boundary_body, r)


func _add_rect_to_body(body: StaticBody2D, r: Rect2) -> void:
	if body == null:
		return
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = r.size
	col.shape = shape
	col.position = r.position + r.size * 0.5
	body.add_child(col)


func _mount_clinic_seating() -> void:
	# The clinic used to include a purely decorative bench in its 3D mesh.
	# Use one seat for collision, the interaction prompt and both renderers.
	for building in ysort_entities.get_children():
		if not building is OverworldBuilding or building.building_preset != "med_bay":
			continue
		var spot: Vector2 = building.position + Vector2(-38,16)
		var free := true
		for other in ysort_entities.get_children():
			if other == building or not other is Node2D: continue
			if other is BenchInteractable or other is OverworldBuilding or other is DynamicLoreNPC:
				if other.position.distance_to(spot) < 27:
					free = false
					break
		if not free: continue
		var bench := BenchInteractable.new()
		bench.name = "ClinicSeat_" + str(building.name)
		bench.bench_id = zone_id + "_" + str(bench.name)
		bench.seat_facing = Vector2.DOWN
		bench.stand_up_offset = Vector2(24,5) # Side aisle toward the clinic door
		bench.follower_seat_offset = Vector2(-22,4)
		bench.position = spot
		ysort_entities.add_child(bench)


func _setup_player_and_follower() -> void:
	player = ysort_entities.get_node_or_null("OverworldPlayer") as OverworldPlayer
	if player == null:
		player = OverworldPlayer.new()
		player.name = "OverworldPlayer"
		ysort_entities.add_child(player)
	player.z_index = 0

	if player.get_node_or_null("CollisionShape2D") == null:
		var p_col := CollisionShape2D.new()
		p_col.name = "CollisionShape2D"
		# Smooth circular hitbox glides naturally past tree trunks, fences & doorway corners with zero snagging!
		var p_shape := CircleShape2D.new()
		p_shape.radius = 4.5
		p_col.shape = p_shape
		player.add_child(p_col)

	# Remove any legacy blocky procedural ranger placeholder so OverworldPlayer's BW2CharacterSprite renders cleanly
	var legacy_vis := player.get_node_or_null("RangerVisual")
	if legacy_vis != null:
		legacy_vis.queue_free()

	# If OverworldPlayer didn't consume a pending spawn/exit/return, snap to default Marker2D
	if player.global_position.is_zero_approx():
		var placed := OverworldWarp.place_player_at_spawn(self, player, default_spawn_id)
		if not placed:
			player.global_position = get_map_pixel_size() * 0.5
	player.set_movement_locked(false)

	follower = ysort_entities.get_node_or_null("OverworldFollowerDinosaur") as OverworldFollowerDinosaur
	if follower == null:
		follower = OverworldFollowerDinosaur.new()
		follower.name = "OverworldFollowerDinosaur"
		ysort_entities.add_child(follower)
	follower.z_index = 0
	follower.player_path = follower.get_path_to(player)
	follower.sync_with_lead_party_member()
	follower.global_position = player.global_position + Vector2(0.0, 16.0)
	player.snap_follower_to_player()


func _setup_camera() -> void:
	if not is_instance_valid(player):
		return
	active_camera = player.get_node_or_null("ZoneCamera") as Camera2D
	if active_camera == null:
		active_camera = Camera2D.new()
		active_camera.name = "ZoneCamera"
		player.add_child(active_camera)
	var sz := get_map_pixel_size()
	active_camera.limit_left = 0
	active_camera.limit_top = 0
	active_camera.limit_right = int(sz.x)
	active_camera.limit_bottom = int(sz.y)
	# Crisp pixel-aligned tracking prevents subpixel tile shimmering on integer-scaled 384x240 displays
	active_camera.position_smoothing_enabled = false
	active_camera.make_current()


func _setup_atmosphere_and_hud() -> void:
	atmosphere = get_node_or_null("OverworldAtmosphere") as OverworldAtmosphere
	if atmosphere == null:
		atmosphere = OverworldAtmosphere.new()
		atmosphere.name = "OverworldAtmosphere"
		atmosphere.era_theme = era_theme
		atmosphere.effect_area_size = get_map_pixel_size()
		add_child(atmosphere)

	habitat_ambience = get_node_or_null("HabitatAmbience") as HabitatAmbience
	if habitat_ambience == null:
		habitat_ambience = HabitatAmbience.new()
		habitat_ambience.name = "HabitatAmbience"
		habitat_ambience.canonical_habitat = canonical_habitat_id
		add_child(habitat_ambience)
	else:
		habitat_ambience.setup_habitat(canonical_habitat_id)
	# Let nearest-neighbor HabitatAmbience replace legacy soft-circle OverworldAtmosphere puffs in 2D view
	if is_instance_valid(atmosphere):
		atmosphere.visible = false

	field_gear_hud = get_node_or_null("FieldGearHUD") as FieldGearHUD
	if field_gear_hud == null:
		field_gear_hud = FieldGearHUD.new()
		field_gear_hud.name = "FieldGearHUD"
		add_child(field_gear_hud)

	pause_menu = get_node_or_null("OverworldPauseMenu") as OverworldPauseMenu
	if pause_menu == null:
		pause_menu = OverworldPauseMenu.new()
		pause_menu.name = "OverworldPauseMenu"
		add_child(pause_menu)

	fishing_manager = get_node_or_null("FishingManager") as FishingManager
	if fishing_manager == null:
		fishing_manager = FishingManager.new()
		fishing_manager.name = "FishingManager"
		add_child(fishing_manager)

	_build_zone_hud_banner()


func is_point_over_water(world_pos: Vector2) -> bool:
	if is_instance_valid(ground_layer):
		var tx: int = int(floor(world_pos.x / float(TILE_SIZE)))
		var ty: int = int(floor(world_pos.y / float(TILE_SIZE)))
		if tx >= 0 and ty >= 0 and tx < map_tiles_w and ty < map_tiles_h:
			if ground_layer.get_cell_atlas_coords(Vector2i(tx, ty)) == ATLAS_TILE_WATER:
				return true
		elif zone_id == "basalt_haven" and world_pos.x >= 448.0 and world_pos.x <= 672.0 and world_pos.y < 32.0:
			return true
	var skim_rects: Array[Rect2] = []
	_collect_thermal_liquid_rects(self, skim_rects)
	for sr in skim_rects:
		if sr.has_point(world_pos):
			return true
	return false


func get_fishing_water_point(p: OverworldPlayer) -> Vector2:
	if p == null or not is_instance_valid(p):
		return Vector2.INF
	var dir: Vector2 = p.facing_dir.normalized() if p.facing_dir.length_squared() > 0.01 else Vector2.DOWN
	for dist in [18.0, 24.0, 32.0, 40.0]:
		var probe: Vector2 = p.global_position + dir * dist
		if is_point_over_water(probe):
			return probe
	return Vector2.INF


func try_start_fishing_from_player(p: OverworldPlayer, rod_id: String = "") -> Dictionary:
	if fishing_manager == null:
		fishing_manager = FishingManager.new()
		fishing_manager.name = "FishingManager"
		add_child(fishing_manager)
	return fishing_manager.try_start_fishing(p, self, rod_id)


func show_water_no_rod_hint() -> void:
	if fishing_manager == null:
		fishing_manager = FishingManager.new()
		fishing_manager.name = "FishingManager"
		add_child(fishing_manager)
	fishing_manager.show_water_hint(self, FishingManager.NO_ROD_WATER_HINT)


func _build_zone_hud_banner() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "ZoneHUDLayer"
	_hud_layer.layer = 18
	add_child(_hud_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hud_layer.add_child(root)

	# Carved-Bronze Zone Location Banner (top-left):
	# When ZoneManager owns the transition, HUDToastManager slides in the carved-bronze banner after fade-in;
	# on direct scene load, also show the Habitat subtitle cleanly on ZoneBannerRibbon.
	var ribbon := ZoneBannerRibbon.new()
	ribbon.name = "ZoneLocationRibbon"
	root.add_child(ribbon)
	var clean_sub := HabitatLandmarkKit.get_zone_banner_subtitle(zone_id, canonical_habitat_id)
	var hab_accent := HabitatLandmarkKit.get_habitat_accent(canonical_habitat_id)
	if ZoneManager != null and ZoneManager.transition_owns_entry_hooks:
		ribbon.visible = false
	else:
		ribbon.setup_banner(display_name, clean_sub, hab_accent, true)
	_banner_panel = ribbon
	if WeatherManager != null and not WeatherManager.weather_changed.is_connected(_on_overworld_weather_changed):
		WeatherManager.weather_changed.connect(_on_overworld_weather_changed)

	# Sleek Dark Obsidian Pill Control Hint Bar (Bottom-Left — context-aware [F] Fish vs [Shift] Sneak!)
	_last_fish_hint_active = -1
	_hint_bar = ZoneBannerRibbon.create_control_hint_bar(
		_format_context_control_hint(false),
		player,
		ZoneBannerRibbon.DEFAULT_ACCENT
	)
	root.add_child(_hint_bar)
	if TrainerSettings != null and not TrainerSettings.controls_changed.is_connected(_on_overworld_controls_changed):
		TrainerSettings.controls_changed.connect(_on_overworld_controls_changed)
	refresh_context_control_hint()

	# Paleodex Radar Floating Preview Pill (Shaking Grass & Sneaking close to Wild Creatures!)
	_paleodex_radar = PaleodexRadarUI.new(pixel_font)
	root.add_child(_paleodex_radar)

	# Top-Right Carved-Basalt & Aged-Bronze Ecosystem Pill Stack (Catch Combo, Amber Lure, Repel, Sneak)
	_ecosystem_hud_box = VBoxContainer.new()
	_ecosystem_hud_box.name = "EcosystemStatusPills"
	_ecosystem_hud_box.add_to_group("overworld_top_right_pills")
	_ecosystem_hud_box.anchor_left = 1.0
	_ecosystem_hud_box.anchor_right = 1.0
	_ecosystem_hud_box.offset_left = -146.0
	_ecosystem_hud_box.offset_right = -6.0
	_ecosystem_hud_box.offset_top = 6.0
	_ecosystem_hud_box.offset_bottom = 92.0
	_ecosystem_hud_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ecosystem_hud_box.add_theme_constant_override("separation", 3)
	root.add_child(_ecosystem_hud_box)

	var combo_pair := _make_ecosystem_pill("CatchComboPill", Color(1.0, 0.82, 0.28))
	_combo_pill = combo_pair["panel"] as PanelContainer
	_combo_pill_lbl = combo_pair["label"] as Label
	_ecosystem_hud_box.add_child(_combo_pill)

	var lure_pair := _make_ecosystem_pill("AmberLurePill", Color(1.0, 0.72, 0.22))
	_lure_pill = lure_pair["panel"] as PanelContainer
	_lure_pill_lbl = lure_pair["label"] as Label
	_ecosystem_hud_box.add_child(_lure_pill)

	var repel_pair := _make_ecosystem_pill("RepelPill", Color(0.36, 0.86, 0.98))
	_repel_pill = repel_pair["panel"] as PanelContainer
	_repel_pill_lbl = repel_pair["label"] as Label
	_ecosystem_hud_box.add_child(_repel_pill)

	var sneak_pair := _make_ecosystem_pill("SneakPill", Color(0.54, 0.94, 0.68))
	_sneak_pill = sneak_pair["panel"] as PanelContainer
	(sneak_pair["label"] as Label).text = "SNEAKING"
	_ecosystem_hud_box.add_child(_sneak_pill)

	var bike_pair := _make_ecosystem_pill("BikePill", Color(0.92, 0.44, 0.30))
	_bike_pill = bike_pair["panel"] as PanelContainer
	(bike_pair["label"] as Label).text = "BIKE • [SPACE] HOP"
	_ecosystem_hud_box.add_child(_bike_pill)

	# Authentic Pokémon Registered Key Item HUD Pill ([Y] + Pixel-Art Key Item Icon)
	_reg_key_pill = PanelContainer.new()
	_reg_key_pill.name = "RegisteredKeyItemPill"
	_reg_key_pill.visible = false
	_reg_key_pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	_reg_key_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reg_key_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.apply_carved_basalt_pill(_reg_key_pill, Color("#F4B842"), 7.0, 3.0)
	var rk_hb := HBoxContainer.new()
	rk_hb.add_theme_constant_override("separation", 3)
	rk_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reg_key_pill.add_child(rk_hb)
	_reg_key_ico = TextureRect.new()
	_reg_key_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_reg_key_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_reg_key_ico.custom_minimum_size = Vector2(10.0, 10.0)
	_reg_key_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_reg_key_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_reg_key_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rk_hb.add_child(_reg_key_ico)
	_reg_key_lbl = Label.new()
	_reg_key_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_reg_key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if pixel_font != null:
		_reg_key_lbl.add_theme_font_override("font", pixel_font)
	_reg_key_lbl.add_theme_font_size_override("font_size", 6)
	_reg_key_lbl.add_theme_color_override("font_color", Color("#FFE69A"))
	_reg_key_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.04, 0.72))
	_reg_key_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_reg_key_lbl.add_theme_constant_override("shadow_offset_y", 1)
	rk_hb.add_child(_reg_key_lbl)
	_ecosystem_hud_box.add_child(_reg_key_pill)

	# HGSS-Style Running Shoes Auto-Run Indicator Pill (with custom 24x24 pixel-art running_shoes.png!)
	_autorun_pill = PanelContainer.new()
	_autorun_pill.name = "AutoRunStatusPill"
	_autorun_pill.visible = false
	_autorun_pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	_autorun_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_autorun_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.apply_carved_basalt_pill(_autorun_pill, Color("#E86048"), 7.0, 3.0)
	var ar_hb := HBoxContainer.new()
	ar_hb.add_theme_constant_override("separation", 3)
	ar_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_autorun_pill.add_child(ar_hb)
	var ar_ico := TextureRect.new()
	ar_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ar_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ar_ico.custom_minimum_size = Vector2(10.0, 10.0)
	ar_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ar_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ar_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ar_ico.texture = HD2DMenuIcons.get_item_preview_icon("running_shoes", "KEY ITEM", Color("#E85848"))
	ar_hb.add_child(ar_ico)
	var ar_lbl := Label.new()
	ar_lbl.text = "AUTO-RUN"
	ar_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ar_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if pixel_font != null:
		ar_lbl.add_theme_font_override("font", pixel_font)
	ar_lbl.add_theme_font_size_override("font_size", 6)
	ar_lbl.add_theme_color_override("font_color", Color("#FFD8B8"))
	ar_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.04, 0.72))
	ar_lbl.add_theme_constant_override("shadow_offset_x", 1)
	ar_lbl.add_theme_constant_override("shadow_offset_y", 1)
	ar_hb.add_child(ar_lbl)
	_ecosystem_hud_box.add_child(_autorun_pill)

	# Top-Center Carved-Bronze Toast Banner (Mass Outbreaks, Back-Strike!, Repel/Lure activation/expiry)
	# Positioned at y=40..58 below the top-left Zone Banner so it never overlaps Route Name or top-right HUD pills!
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "EcosystemToastBanner"
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.offset_left = -124.0
	_toast_panel.offset_right = 124.0
	_toast_panel.offset_top = 40.0
	_toast_panel.offset_bottom = 58.0
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_toast_panel.visible = false
	MesozoicUIStyle.apply_carved_basalt_pill(_toast_panel, Color("#E8B458"), 10.0, 4.0)
	root.add_child(_toast_panel)

	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if pixel_font != null:
		_toast_lbl.add_theme_font_override("font", pixel_font)
	_toast_lbl.add_theme_font_size_override("font_size", 6)
	_toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.68))
	_toast_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.04, 0.72))
	_toast_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_toast_lbl.add_theme_constant_override("shadow_offset_y", 1)
	_toast_panel.add_child(_toast_lbl)

	if GameState != null:
		if not GameState.catch_combo_changed.is_connected(_on_catch_combo_changed):
			GameState.catch_combo_changed.connect(_on_catch_combo_changed)
		if not GameState.mass_outbreak_changed.is_connected(_on_mass_outbreak_toast):
			GameState.mass_outbreak_changed.connect(_on_mass_outbreak_toast)
		if not GameState.field_hunting_effect_changed.is_connected(_on_field_hunting_changed):
			GameState.field_hunting_effect_changed.connect(_on_field_hunting_changed)
		if not GameState.pause_menu_visibility_changed.is_connected(_on_pause_menu_visibility_changed):
			GameState.pause_menu_visibility_changed.connect(_on_pause_menu_visibility_changed)
		if not GameState.registered_key_item_changed.is_connected(_on_registered_key_item_changed):
			GameState.registered_key_item_changed.connect(_on_registered_key_item_changed)
	if TrainerSettings != null and not TrainerSettings.settings_changed.is_connected(_refresh_ecosystem_hud_pills):
		TrainerSettings.settings_changed.connect(_refresh_ecosystem_hud_pills)
	if is_instance_valid(player) and not player.back_strike_triggered.is_connected(_on_player_back_strike):
		player.back_strike_triggered.connect(_on_player_back_strike)

	_refresh_ecosystem_hud_pills()
	_minimap_canvas = null


func _make_ecosystem_pill(pill_name: String, accent: Color) -> Dictionary:
	var pc := PanelContainer.new()
	pc.name = pill_name
	pc.visible = false
	pc.size_flags_horizontal = Control.SIZE_SHRINK_END
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.apply_carved_basalt_pill(pc, accent, 9.0, 4.5)
	var lbl := Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", 6)
	lbl.add_theme_color_override("font_color", Color("#F2EAD3"))
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.04, 0.72))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	pc.add_child(lbl)
	return { "panel": pc, "label": lbl }


func is_town_or_interior_zone() -> bool:
	var zid := zone_id.strip_edges().to_lower()
	if TOWN_HUB_ZONE_IDS.has(zid):
		return true
	for kw in ["interior", "med_bay", "medbay", "house", "lab", "mart", "dojo", "trial", "lounge", "hall"]:
		if zid.find(kw) >= 0:
			return true
	return false


func _refresh_ecosystem_hud_pills() -> void:
	if GameState == null:
		return
	var modal_active: bool = (
		GameState.is_pause_menu_open
		or OptionsMenu.is_any_open()
		or MesozoicUIStyle.get_active_modal_count() > 0
		or TownNoticeBoard.is_any_open()
	)
	if is_instance_valid(_ecosystem_hud_box):
		_ecosystem_hud_box.visible = not modal_active
	if is_instance_valid(_combo_pill) and is_instance_valid(_combo_pill_lbl):
		var c_cnt := CatchComboManager.get_combo_count()
		var c_sp := CatchComboManager.get_combo_species()
		_combo_pill.visible = (not modal_active) and (not is_town_or_interior_zone()) and c_cnt > 0 and not c_sp.is_empty()
		if _combo_pill.visible:
			var mult := CatchComboManager.get_shiny_roll_multiplier(c_cnt)
			var mult_tag := (" - %dx" % mult) if mult > 1 else ""
			var label := GameState.get_species_default_display_name({"species_id": c_sp})
			_combo_pill_lbl.text = "COMBO x%d %s%s" % [c_cnt, label.to_upper().left(9), mult_tag]
	if is_instance_valid(_lure_pill) and is_instance_valid(_lure_pill_lbl):
		_lure_pill.visible = (not modal_active) and GameState.active_lure_steps > 0
		if _lure_pill.visible:
			_lure_pill_lbl.text = "LURE • %d STEPS" % GameState.active_lure_steps
	if is_instance_valid(_repel_pill) and is_instance_valid(_repel_pill_lbl):
		_repel_pill.visible = (not modal_active) and GameState.active_repel_steps > 0
		if _repel_pill.visible:
			_repel_pill_lbl.text = "REPEL • %d STEPS" % GameState.active_repel_steps
	if is_instance_valid(_reg_key_pill) and is_instance_valid(_reg_key_lbl) and is_instance_valid(_reg_key_ico):
		var rk_id := GameState.registered_key_item.strip_edges().to_lower()
		_reg_key_pill.visible = (not modal_active) and not rk_id.is_empty()
		if _reg_key_pill.visible:
			var short_rk := "BIKE" if rk_id == "bicycle" else ("SHOES" if rk_id == "running_shoes" else ("BEACON" if rk_id == "challenger_beacon" else ("MOUNT" if rk_id == "mount_whistle" else ("ROD" if rk_id.contains("rod") else ("FLUTE" if rk_id == "bone_flute" else rk_id.replace("_", " ").to_upper().left(8))))))
			_reg_key_lbl.text = "[Y] %s" % short_rk
			_reg_key_ico.texture = HD2DMenuIcons.get_item_preview_icon(rk_id, "KEY ITEM", Color("#F4B842"))
	if is_instance_valid(_autorun_pill):
		var has_shoes_flag := bool(GameState.get_flag("has_running_shoes", false))
		var ar_active := has_shoes_flag and TrainerSettings != null and TrainerSettings.auto_run_enabled
		_autorun_pill.visible = (not modal_active) and ar_active


func _on_registered_key_item_changed(_item_id: String) -> void:
	_refresh_ecosystem_hud_pills()


func _on_pause_menu_visibility_changed(_is_open: bool) -> void:
	_refresh_ecosystem_hud_pills()


func show_ecosystem_toast(message: String, border_col: Color = Color(1.0, 0.78, 0.28), hold_sec: float = 2.8) -> void:
	if message.strip_edges().is_empty() or not is_instance_valid(_toast_panel) or not is_instance_valid(_toast_lbl):
		return
	if is_instance_valid(_toast_tween):
		_toast_tween.kill()
	var sb := _toast_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = border_col
	_toast_lbl.text = message
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	if is_inside_tree():
		_toast_tween = create_tween()
		_toast_tween.tween_interval(hold_sec)
		_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.35)
		_toast_tween.tween_callback(func() -> void:
			if is_instance_valid(_toast_panel):
				_toast_panel.visible = false
		)


func _on_catch_combo_changed(_sp: String, _cnt: int, _broke: bool) -> void:
	_refresh_ecosystem_hud_pills()


func _on_mass_outbreak_toast(_ob: Dictionary, announcement: String) -> void:
	if not announcement.is_empty():
		show_ecosystem_toast(announcement, Color(1.0, 0.42, 0.22), 3.6)


func _on_field_hunting_changed(kind: String, steps: int, notice: String) -> void:
	_refresh_ecosystem_hud_pills()
	if not notice.is_empty():
		show_ecosystem_toast(notice, Color(1.0, 0.78, 0.28), 2.6)
	if kind == "repel" and steps <= 0 and GameState != null:
		var next_rep := EncounterQoL.find_next_repel_item_in_bag(GameState.last_expired_repel_item)
		if not next_rep.is_empty():
			_open_repel_reuse_prompt(next_rep)


func _open_repel_reuse_prompt(item_id: String) -> void:
	dismiss_repel_reuse_prompt()
	_repel_reuse_item_id = item_id
	if not is_instance_valid(_hud_layer):
		return
	# Authentic BW2 Repel Reuse Prompt: pause player gently so you don't wander into tall grass before choosing!
	if is_instance_valid(player):
		player.set_movement_locked(true)
	var spec: Dictionary = GameState.FIELD_HUNTING_ITEMS.get(item_id, {}) as Dictionary
	var dname := str(spec.get("display_name", item_id.replace("_", " ").capitalize()))
	var cnt := int(GameState.bag.get(item_id, 0))

	_repel_reuse_panel = PanelContainer.new()
	_repel_reuse_panel.name = "RepelReusePrompt"
	_repel_reuse_panel.position = Vector2(68.0, 154.0)
	_repel_reuse_panel.size = Vector2(248.0, 56.0)
	_repel_reuse_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_repel_reuse_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9.0, 7.0, 9.0, 7.0))
	_hud_layer.add_child(_repel_reuse_panel)
	MesozoicUIStyle.push_modal_overlay(_repel_reuse_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	_repel_reuse_panel.add_child(vb)

	var lbl := Label.new()
	lbl.text = "Repel wore off! Use another %s (%dx left)?" % [dname, cnt]
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	lbl.add_theme_font_size_override("font_size", 5)
	lbl.add_theme_color_override("font_color", Color("#F5EFE6"))
	vb.add_child(lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)

	var yes_btn := Button.new()
	yes_btn.name = "RepelReuseYesBtn"
	yes_btn.text = "YES — USE [E]"
	yes_btn.custom_minimum_size = Vector2(88.0, 17.0)
	yes_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(yes_btn, MesozoicUIStyle.get_pixel_font(), 5, true, false)
	yes_btn.pressed.connect(confirm_reuse_repel)
	row.add_child(yes_btn)

	var no_btn := Button.new()
	no_btn.name = "RepelReuseNoBtn"
	no_btn.text = "NO [ESC]"
	no_btn.custom_minimum_size = Vector2(66.0, 17.0)
	no_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(no_btn, MesozoicUIStyle.get_pixel_font(), 5, false, false)
	no_btn.pressed.connect(dismiss_repel_reuse_prompt)
	row.add_child(no_btn)

	var r_ctrls: Array[Control] = [yes_btn, no_btn]
	UIFocusHelper.ensure_focus_mode_all(r_ctrls)
	UIFocusHelper.wire_horizontal_row(r_ctrls, true)
	if AudioManager != null:
		AudioManager.play_ui_sfx("dialogue")
	yes_btn.grab_focus()


func is_repel_reuse_prompt_open() -> bool:
	return is_instance_valid(_repel_reuse_panel) and _repel_reuse_panel.visible


func confirm_reuse_repel() -> Dictionary:
	var rid := _repel_reuse_item_id
	dismiss_repel_reuse_prompt()
	if rid.is_empty() or GameState == null:
		return { "ok": false }
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
	return GameState.use_field_hunting_item(rid, false)


func dismiss_repel_reuse_prompt() -> void:
	var was_open := is_instance_valid(_repel_reuse_panel)
	if was_open:
		MesozoicUIStyle.pop_modal_overlay(_repel_reuse_panel)
		_repel_reuse_panel.queue_free()
	_repel_reuse_panel = null
	_repel_reuse_item_id = ""
	if was_open and is_instance_valid(player):
		player.set_movement_locked(false)


func is_blocking_pause_menu() -> bool:
	if is_repel_reuse_prompt_open():
		return true
	if is_instance_valid(player) and player.is_input_locked():
		return true
	if RoamingCutsceneDirector != null and RoamingCutsceneDirector.is_playing():
		return true
	return false


func _on_player_back_strike(_creature: Node) -> void:
	show_ecosystem_toast("BACK-STRIKE! 1.5s Opening Stun • 1.5x Catch Rate!", Color(1.0, 0.84, 0.28), 2.0)


func get_paleodex_radar() -> PaleodexRadarUI:
	return _paleodex_radar


func force_radar_preview_target(target_node: Node2D) -> void:
	_forced_radar_target = target_node
	_update_paleodex_radar_and_sneak()


func get_control_hint_text() -> String:
	if is_instance_valid(_hint_bar) and _hint_bar.has_method("get_hint_text"):
		return str(_hint_bar.call("get_hint_text"))
	return ""


func _format_context_control_hint(show_fish: bool) -> String:
	var move_tag := "WASD"
	var act_tag := "E"
	if TrainerSettings != null:
		if TrainerSettings.control_preset == TrainerSettings.PRESET_RH_ARROWS:
			move_tag = "ARROWS"
			act_tag = "ENT"
		elif TrainerSettings.control_preset == TrainerSettings.PRESET_RH_TWOHAND:
			move_tag = "WASD"
			act_tag = "J"
	if show_fish:
		return "[%s] Move • [Shift] Run • [F] Fish • [%s] Interact • [H] Kit • [M] Map • [ESC] Menu" % [move_tag, act_tag]
	return "[%s] Move • [Shift] Run • [Ctrl] Sneak • [%s] Interact • [H] Kit • [M] Map • [ESC] Menu" % [move_tag, act_tag]


func _on_overworld_controls_changed(_action_name: String = "") -> void:
	_last_fish_hint_active = -1
	refresh_context_control_hint()


func refresh_context_control_hint() -> void:
	if not is_instance_valid(_hint_bar):
		return
	var show_fish: bool = is_instance_valid(player) and player.can_fish_facing_water()
	var state_int: int = 1 if show_fish else 0
	if state_int == _last_fish_hint_active:
		return
	_last_fish_hint_active = state_int
	var next_txt := _format_context_control_hint(show_fish)
	if _hint_bar.has_method("set_hint_text"):
		_hint_bar.call("set_hint_text", next_txt)


func _update_paleodex_radar_and_sneak() -> void:
	if is_instance_valid(_sneak_pill) and is_instance_valid(player):
		_sneak_pill.visible = player.is_sneaking
	if is_instance_valid(_bike_pill) and is_instance_valid(player):
		_bike_pill.visible = player.is_riding_bike
	if not is_instance_valid(_paleodex_radar) or not is_instance_valid(wild_spawner):
		return

	var target: Node2D = null
	var data: Dictionary = {}

	if is_instance_valid(_forced_radar_target):
		target = _forced_radar_target
		if target.has_method("get_radar_preview_data"):
			data = target.call("get_radar_preview_data") as Dictionary
	elif is_instance_valid(player):
		# Priority 1: Nearby Shaking Grass Phenomenon (<= 88px)
		var sg := wild_spawner.get_active_shaking_grass()
		if is_instance_valid(sg) and sg.is_active and sg.position.distance_to(player.global_position) <= 88.0:
			target = sg
			data = sg.get_radar_preview_data()
		# Priority 2: Sneaking close to a roaming OverworldWildCreature (<= 82px)
		elif player.is_sneaking:
			var best_d := 82.0
			for wc in wild_spawner.get_active_wild_creatures():
				if not is_instance_valid(wc):
					continue
				var d := wc.position.distance_to(player.global_position)
				if d <= best_d:
					best_d = d
					target = wc
			if is_instance_valid(target):
				data = (target as OverworldWildCreature).get_radar_preview_data()

	if is_instance_valid(target) and not data.is_empty():
		var scr := Vector2(192.0, 110.0)
		if is_instance_valid(hd2d_stage):
			scr = hd2d_stage.project_2d_pos_to_screen(target.position, 1.55)
		if scr.x > -100.0:
			_paleodex_radar.show_radar_preview(data, scr)
		else:
			_paleodex_radar.hide_radar()
	else:
		_paleodex_radar.hide_radar()


func get_resolved_atmosphere() -> Dictionary:
	var atmo: Dictionary = LightingManager.resolve_zone_atmosphere(zone_id, habitat_id, {})
	if not lighting_preset.strip_edges().is_empty():
		atmo["lighting_preset"] = lighting_preset.strip_edges().to_upper()
	if not arena_theme.strip_edges().is_empty():
		atmo["arena_theme"] = arena_theme.strip_edges().to_lower()
	return atmo


func _sync_world_state_and_audio() -> void:
	if not scene_file_path.is_empty() and scene_file_path.begins_with("res://") and not scene_file_path.contains("/tools/"):
		GameState.last_saved_scene_path = scene_file_path
		if is_instance_valid(player):
			GameState.last_saved_position = player.global_position
	if not zone_id.is_empty():
		GameState.mark_zone_visited(zone_id, true, false)
		# Unlock Society Story Zone flag ONLY when actually reaching deeper zones (never Basalt Haven!)
		if GameState.SYNDICATE_ALLOWED_ZONES.has(zone_id):
			var ready_for_syndicate: bool = (
				(bool(GameState.get_flag(GameState.StoryFlags.HAS_STARTER, false))
				and (bool(GameState.get_flag(GameState.StoryFlags.DEFEATED_VEX_R1, false))
				or bool(GameState.get_flag(GameState.StoryFlags.ACT1_VEX_TOWN_BATTLE_DONE, false))))
				or bool(GameState.get_flag(GameState.StoryFlags.ACT1_IGNITION_FOSSIL_RESOLVED, false))
			)
			if ready_for_syndicate:
				GameState.set_flag(GameState.StoryFlags.REACHED_SYNDICATE_ZONE, true, false)
	if not habitat_id.is_empty():
		GameState.set_current_habitat(habitat_id)
	var atmo := get_resolved_atmosphere()
	GameState.current_lighting_preset = str(atmo.get("lighting_preset", "DAYLIGHT_MORNING"))
	GameState.current_arena_theme = str(atmo.get("arena_theme", "meadow_clearing"))
	if AudioManager != null:
		if ZoneManager == null or not ZoneManager.transition_owns_entry_hooks:
			AudioManager.enter_scene_audio(self, zone_id, "", 0.6)
			AudioManager.play_town_biome_ambient(zone_id)
	if WeatherManager != null:
		WeatherManager.on_outdoor_zone_entered(zone_id)


func _consume_pending_post_battle_dialogue() -> void:
	if GameState == null or not is_inside_tree():
		return
	var pending: Dictionary = GameState.consume_pending_post_battle_dialogue()
	if pending.is_empty():
		_try_trigger_postgame_side_story_radio()
		return
	var cid: String = str(pending.get("cutscene_id", "")).strip_edges().to_lower()
	if not cid.is_empty() and GameState.has_cutscene_played(cid):
		return
	if not cid.is_empty():
		GameState.mark_cutscene_played(cid, false)
	var raw_lines: Variant = pending.get("lines", PackedStringArray())
	var lines: PackedStringArray = PackedStringArray()
	if raw_lines is PackedStringArray:
		lines = raw_lines as PackedStringArray
	elif raw_lines is Array:
		for ln in (raw_lines as Array):
			lines.append(str(ln))
	if lines.is_empty():
		return

	if DisplayServer.get_name() == "headless":
		if is_instance_valid(player):
			player.set_movement_locked(false)
		return

	if is_instance_valid(player):
		player.set_movement_locked(true)
		if cid == "route1_birch_rescue_post_battle":
			player.set_facing(Vector2.UP)

	var speaker: String = str(pending.get("speaker", "Rival Rory"))
	var portrait_id: String = str(pending.get("portrait_id", "vex"))
	var jingle_id: String = str(pending.get("jingle", "")).strip_edges()
	var transition_scene: String = str(pending.get("post_dialogue_transition_scene", "")).strip_edges()
	var transition_spawn: String = str(pending.get("post_dialogue_transition_spawn", "")).strip_edges()
	if not jingle_id.is_empty() and AudioManager != null:
		AudioManager.play_jingle(jingle_id)

	var hd_dlg := HD2DDialogueBox.instantiate_in(self, pixel_font)
	hd_dlg.layer = 74
	hd_dlg.open_dialogue(speaker, lines, func() -> void:
		if is_instance_valid(hd_dlg):
			hd_dlg.queue_free()
		if not transition_scene.is_empty() and GameState != null and is_inside_tree():
			if transition_scene.contains("valencius_lab"):
				GameState.set_last_building_exit(
					"res://scenes/overworld/basalt_haven.tscn",
					Vector2(352.0, 240.0),
					Vector2.DOWN,
					"basalt_valencius_lab"
				)
			GameState.transition_to_scene(transition_scene, transition_spawn, 0.28)
			return
		if is_instance_valid(player):
			player.set_movement_locked(false)
		_try_trigger_postgame_side_story_radio()
	, null, portrait_id, null, null)


func _try_trigger_postgame_side_story_radio() -> void:
	if DisplayServer.get_name().to_lower() == "headless":
		return
	if not is_inside_tree() or get_tree() == null or get_tree().current_scene != self:
		return
	if SideStoryManager == null or not SideStoryManager.can_trigger_postgame_ginkgo_radio():
		return
	if is_instance_valid(_world_map_popup):
		return
	if SyndicateStoryDirector != null and (SyndicateStoryDirector.is_playing() or SyndicateStoryDirector.is_dialogue_open()):
		return
	if MesozoicUIStyle != null and (MesozoicUIStyle.is_any_dialogue_open() or MesozoicUIStyle.get_active_modal_count() > 0):
		return
	await SideStoryManager.try_trigger_fractured_sky_radio(self, { "auto_save": true })


func _on_overworld_weather_changed(_new_weather: String) -> void:
	if HUDToastManager != null and HUDToastManager.is_zone_banner_visible():
		return
	if ZoneManager != null and ZoneManager.is_transitioning:
		return
	if is_instance_valid(_banner_panel) and _banner_panel is ZoneBannerRibbon and _banner_panel.visible:
		var clean_sub := HabitatLandmarkKit.get_zone_banner_subtitle(zone_id, canonical_habitat_id)
		var hab_accent := HabitatLandmarkKit.get_habitat_accent(canonical_habitat_id)
		(_banner_panel as ZoneBannerRibbon).setup_banner(display_name, clean_sub, hab_accent, true)


func _exit_tree() -> void:
	if TrainerSettings != null and TrainerSettings.controls_changed.is_connected(_on_overworld_controls_changed):
		TrainerSettings.controls_changed.disconnect(_on_overworld_controls_changed)
	if WeatherManager != null and WeatherManager.weather_changed.is_connected(_on_overworld_weather_changed):
		WeatherManager.weather_changed.disconnect(_on_overworld_weather_changed)
	if GameState != null:
		if GameState.catch_combo_changed.is_connected(_on_catch_combo_changed):
			GameState.catch_combo_changed.disconnect(_on_catch_combo_changed)
		if GameState.mass_outbreak_changed.is_connected(_on_mass_outbreak_toast):
			GameState.mass_outbreak_changed.disconnect(_on_mass_outbreak_toast)
		if GameState.field_hunting_effect_changed.is_connected(_on_field_hunting_changed):
			GameState.field_hunting_effect_changed.disconnect(_on_field_hunting_changed)
		if GameState.pause_menu_visibility_changed.is_connected(_on_pause_menu_visibility_changed):
			GameState.pause_menu_visibility_changed.disconnect(_on_pause_menu_visibility_changed)
		if GameState.registered_key_item_changed.is_connected(_on_registered_key_item_changed):
			GameState.registered_key_item_changed.disconnect(_on_registered_key_item_changed)
	if TrainerSettings != null and TrainerSettings.settings_changed.is_connected(_refresh_ecosystem_hud_pills):
		TrainerSettings.settings_changed.disconnect(_refresh_ecosystem_hud_pills)
	if is_instance_valid(_repel_reuse_panel):
		MesozoicUIStyle.pop_modal_overlay(_repel_reuse_panel)
	if is_instance_valid(player) and player.back_strike_triggered.is_connected(_on_player_back_strike):
		player.back_strike_triggered.disconnect(_on_player_back_strike)


func _unhandled_input(event: InputEvent) -> void:
	if is_repel_reuse_prompt_open():
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			if AudioManager != null:
				AudioManager.play_ui_sfx("cancel")
			dismiss_repel_reuse_prompt()
			return
		var yes_b := _repel_reuse_panel.find_child("RepelReuseYesBtn", true, false) as Button
		var no_b := _repel_reuse_panel.find_child("RepelReuseNoBtn", true, false) as Button
		if event is InputEventKey:
			var rk := event as InputEventKey
			if rk.pressed and not rk.echo:
				if rk.keycode in [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT] and is_instance_valid(yes_b) and is_instance_valid(no_b):
					get_viewport().set_input_as_handled()
					if AudioManager != null:
						AudioManager.play_sfx("ui_cursor", 0.02, -5.0)
					if yes_b.has_focus():
						no_b.grab_focus()
					else:
						yes_b.grab_focus()
					return
				elif rk.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
					get_viewport().set_input_as_handled()
					if is_instance_valid(no_b) and no_b.has_focus():
						dismiss_repel_reuse_prompt()
					else:
						confirm_reuse_repel()
					return
		elif event is InputEventJoypadButton:
			var rjb := event as InputEventJoypadButton
			if rjb.pressed:
				if rjb.button_index == JOY_BUTTON_B:
					get_viewport().set_input_as_handled()
					dismiss_repel_reuse_prompt()
					return
				elif rjb.button_index == JOY_BUTTON_A:
					get_viewport().set_input_as_handled()
					if is_instance_valid(no_b) and no_b.has_focus():
						dismiss_repel_reuse_prompt()
					else:
						confirm_reuse_repel()
					return
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H:
		if is_blocking_pause_menu() or GameState.is_pause_menu_open or MesozoicUIStyle.is_any_dialogue_open() or MesozoicUIStyle.get_active_modal_count() > 0:
			return
		get_viewport().set_input_as_handled()
		var kit := preload("res://ui/field_kit.gd").new()
		kit.open(self)
		return
	if event.is_action_pressed("open_map"):
		if is_instance_valid(_world_map_popup):
			return
		if is_instance_valid(player) and player.is_input_locked():
			return
		if MesozoicUIStyle.is_any_dialogue_open() or MesozoicUIStyle.get_active_modal_count() > 0:
			return
		if GameState != null and GameState.is_pause_menu_open:
			return
		if RoamingCutsceneDirector != null and RoamingCutsceneDirector.is_playing():
			return
		if SyndicateStoryDirector != null and (SyndicateStoryDirector.is_playing() or SyndicateStoryDirector.is_dialogue_open()):
			return
		get_viewport().set_input_as_handled()
		open_world_map()


func open_world_map() -> WorldMapPopup:
	if is_instance_valid(_world_map_popup):
		return _world_map_popup
	var map_scene := load("res://ui/world_map_popup.tscn") as PackedScene
	if map_scene != null:
		_world_map_popup = map_scene.instantiate() as WorldMapPopup
	else:
		_world_map_popup = WorldMapPopup.new()
	if is_instance_valid(player):
		player.set_movement_locked(true)
	_world_map_popup.tree_exiting.connect(_on_world_map_popup_exiting)
	add_child(_world_map_popup)
	return _world_map_popup


func _on_world_map_popup_exiting() -> void:
	if is_instance_valid(player):
		player.set_movement_locked(false)
	_world_map_popup = null


func get_all_warps() -> Array[OverworldWarp]:
	var out: Array[OverworldWarp] = []
	_collect_warps(self, out)
	return out


func _collect_warps(node: Node, out: Array[OverworldWarp]) -> void:
	if node is OverworldWarp:
		out.append(node as OverworldWarp)
	for child in node.get_children():
		_collect_warps(child, out)


func get_all_transition_portals() -> Array[ZoneTransitionPortal]:
	var out: Array[ZoneTransitionPortal] = []
	_collect_transition_portals(self, out)
	return out


func _collect_transition_portals(node: Node, out: Array[ZoneTransitionPortal]) -> void:
	if node is ZoneTransitionPortal:
		out.append(node as ZoneTransitionPortal)
	for child in node.get_children():
		_collect_transition_portals(child, out)


func get_all_spawn_ids() -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	_collect_spawns(self, ids)
	return ids


func _collect_spawns(node: Node, ids: PackedStringArray) -> void:
	if node is Marker2D:
		ids.append(node.name)
		if node.has_meta("spawn_id"):
			ids.append(str(node.get_meta("spawn_id")))
	for child in node.get_children():
		_collect_spawns(child, ids)


func _style_label(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.07))
	lbl.add_theme_constant_override("outline_size", 1)


class _PixelRangerVisual extends Node2D:
	var player_ref: OverworldPlayer = null
	var _walk_t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _process(delta: float) -> void:
		if is_instance_valid(player_ref) and player_ref.velocity.length_squared() > 4.0:
			_walk_t += delta * 10.0
		else:
			_walk_t = 0.0
		queue_redraw()

	func _draw() -> void:
		var bob := absf(sin(_walk_t)) * 1.5
		# Ground shadow
		draw_circle(Vector2(0.0, 5.0), 6.0, Color(0.0, 0.0, 0.0, 0.36))
		# Paleo-Tech Ranger boots & jacket
		draw_rect(Rect2(-4.0, 1.0, 3.0, 4.0), Color(0.14, 0.16, 0.22), true)
		draw_rect(Rect2(1.0, 1.0, 3.0, 4.0), Color(0.14, 0.16, 0.22), true)
		draw_rect(Rect2(-5.0, -9.0 - bob, 10.0, 10.0), Color(0.16, 0.34, 0.56), true)
		draw_rect(Rect2(-5.0, -5.0 - bob, 10.0, 2.0), Color(1.0, 0.69, 0.13), true)
		# Head & Visor Cap
		draw_rect(Rect2(-4.0, -16.0 - bob, 8.0, 7.0), Color(0.96, 0.82, 0.68), true)
		draw_rect(Rect2(-5.0, -18.0 - bob, 10.0, 3.0), Color(0.14, 0.86, 0.96), true)
		# Directional eyes
		var facing := player_ref.facing_dir if is_instance_valid(player_ref) else Vector2.DOWN
		if facing.y >= -0.2:
			var ex := clampf(facing.x * 1.5, -1.5, 1.5)
			draw_rect(Rect2(-2.5 + ex, -13.0 - bob, 1.5, 2.0), Color(0.08, 0.10, 0.16), true)
			draw_rect(Rect2(1.0 + ex, -13.0 - bob, 1.5, 2.0), Color(0.08, 0.10, 0.16), true)


class _OverworldMinimapCanvas extends Control:
	## Clean Circular Walnut-Wood & Brushed-Brass Compass Minimap drawing paths, water, buildings, NPCs & player!
	var zone_ref: OverworldZone2D = null
	var pixel_font: Font = null

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := size
		var center := s * 0.5
		var outer_r := minf(s.x, s.y) * 0.5 - 1.0
		var map_r := outer_r - 5.0
		if map_r <= 4.0:
			return

		# Soft drop shadow + Carved Walnut Wood Outer Rim + Brushed Brass Bezel Ring!
		draw_circle(center + Vector2(1.0, 2.0), outer_r, Color(0.03, 0.02, 0.02, 0.52))
		draw_circle(center, outer_r, Color(0.18, 0.11, 0.06, 0.98))
		draw_circle(center, outer_r - 1.5, Color(0.38, 0.24, 0.13, 0.98))
		draw_arc(center, outer_r - 3.6, 0.0, TAU, 36, Color(0.84, 0.66, 0.28, 0.96), 1.8)
		# Warm mossy parchment-green circular map basin
		draw_circle(center, map_r, Color(0.16, 0.28, 0.17, 0.96))

		if zone_ref != null and is_instance_valid(zone_ref):
			var map_sz := zone_ref.get_map_pixel_size()
			if map_sz.x > 1.0 and map_sz.y > 1.0:
				var max_span := maxf(map_sz.x, map_sz.y)
				var scale_u := (map_r * 1.84) / max_span
				var map_center_world := map_sz * 0.5
				var max_r_sq := (map_r - 1.5) * (map_r - 1.5)
				var tile_w := maxf(1.4, float(OverworldZone2D.TILE_SIZE) * scale_u)

				# 1. Water tiles (coastal cove & garden pond) clipped strictly inside circular compass disc
				if is_instance_valid(zone_ref.ground_layer):
					for wcell in zone_ref.ground_layer.get_used_cells():
						if zone_ref.ground_layer.get_cell_atlas_coords(wcell) == OverworldZone2D.ATLAS_TILE_WATER:
							var wp := Vector2((float(wcell.x) + 0.5) * float(OverworldZone2D.TILE_SIZE), (float(wcell.y) + 0.5) * float(OverworldZone2D.TILE_SIZE))
							var dp := center + (wp - map_center_world) * scale_u
							if dp.distance_squared_to(center) <= max_r_sq:
								draw_rect(Rect2(dp - Vector2(tile_w * 0.5, tile_w * 0.5), Vector2(tile_w, tile_w)), Color(0.20, 0.54, 0.72, 0.94), true)

				# 2. Warm weathered cobblestone paths & tall grass patches
				if is_instance_valid(zone_ref.detail_layer):
					for cell in zone_ref.detail_layer.get_used_cells():
						var ac := zone_ref.detail_layer.get_cell_atlas_coords(cell)
						var cp := Vector2((float(cell.x) + 0.5) * float(OverworldZone2D.TILE_SIZE), (float(cell.y) + 0.5) * float(OverworldZone2D.TILE_SIZE))
						var dp := center + (cp - map_center_world) * scale_u
						if dp.distance_squared_to(center) > max_r_sq:
							continue
						if ac == OverworldZone2D.ATLAS_TILE_ROAD or ac == OverworldZone2D.ATLAS_TILE_SKYBRIDGE or ac == OverworldZone2D.ATLAS_TILE_CONDUIT:
							draw_rect(Rect2(dp - Vector2(tile_w * 0.5, tile_w * 0.5), Vector2(tile_w, tile_w)), Color(0.76, 0.70, 0.58, 0.94), true)
						elif ac == OverworldZone2D.ATLAS_TILE_TALL_GRASS:
							draw_rect(Rect2(dp - Vector2(tile_w * 0.5, tile_w * 0.5), Vector2(tile_w, tile_w)), Color(0.26, 0.52, 0.24, 0.90), true)

				# 3. Buildings & NPCs inside circular compass lens
				if is_instance_valid(zone_ref.ysort_entities):
					for ch in zone_ref.ysort_entities.get_children():
						if ch is OverworldBuilding:
							var b := ch as OverworldBuilding
							var bp := center + (b.position - map_center_world) * scale_u
							if bp.distance_squared_to(center) <= max_r_sq:
								var bcol := Color(0.84, 0.30, 0.24) if b.building_preset == "med_bay" else (Color(0.88, 0.68, 0.30) if b.building_preset == "paleo_lab" else (Color(0.42, 0.62, 0.84) if b.building_preset == "rival_house" or b.building_preset == "tech_mart" else Color(0.86, 0.52, 0.34)))
								draw_rect(Rect2(bp.x - 2.8, bp.y - 2.3, 5.6, 4.6), Color(0.14, 0.09, 0.05), true)
								draw_rect(Rect2(bp.x - 2.0, bp.y - 1.5, 4.0, 3.0), bcol, true)
						elif ch is OverworldTrainer:
							var tp := center + ((ch as Node2D).position - map_center_world) * scale_u
							if tp.distance_squared_to(center) <= max_r_sq:
								draw_circle(tp, 1.3, Color(0.96, 0.36, 0.24))
						elif ch is BerryTree:
							var btp := center + ((ch as Node2D).position - map_center_world) * scale_u
							if btp.distance_squared_to(center) <= max_r_sq:
								var btree := ch as BerryTree
								var dot_col := btree.get_berry_color() if btree.is_ripe() else Color(0.42, 0.34, 0.26)
								draw_circle(btp, 1.5, Color(0.10, 0.14, 0.08))
								draw_circle(btp, 1.1, dot_col)
						elif ch is DynamicLoreNPC and (ch as DynamicLoreNPC).prop_style == "npc":
							var np := center + ((ch as Node2D).position - map_center_world) * scale_u
							if np.distance_squared_to(center) <= max_r_sq:
								draw_circle(np, 1.2, Color(0.96, 0.88, 0.44))

				# 4. Pulsing Golden Player Marker
				if is_instance_valid(zone_ref.player):
					var pp := center + (zone_ref.player.position - map_center_world) * scale_u
					if pp.distance_to(center) > map_r - 2.0:
						pp = center + (pp - center).normalized() * (map_r - 2.0)
					var pulse := 2.2 + sin(float(Time.get_ticks_msec()) * 0.008) * 0.5
					draw_circle(pp, pulse + 1.0, Color(0.12, 0.07, 0.03, 0.96))
					draw_circle(pp, pulse, Color(1.0, 0.82, 0.26))
					draw_circle(pp, 1.0, Color.WHITE)

		# Inner shadow bevel + Brass Cardinal Compass Ticks (N / E / S / W) + Crisp Gold 'N' Crest!
		draw_arc(center, map_r, 0.0, TAU, 36, Color(0.14, 0.09, 0.05, 0.88), 1.4)
		for ang in [0.0, PI * 0.5, PI, PI * 1.5]:
			var dir := Vector2(cos(ang), sin(ang))
			draw_line(center + dir * (map_r - 1.5), center + dir * (outer_r - 2.0), Color(0.94, 0.78, 0.38), 1.2)
		# Distinct crimson-gold North pointer triangle + tiny 'N' badge at top of brass bezel
		var n_tip := center + Vector2(0.0, -(outer_r - 0.5))
		draw_circle(n_tip + Vector2(0.0, 3.2), 4.2, Color(0.24, 0.14, 0.07, 0.98))
		draw_arc(n_tip + Vector2(0.0, 3.2), 4.2, 0.0, TAU, 16, Color(0.92, 0.74, 0.32), 1.0)
		var fnt := pixel_font if pixel_font != null else ThemeDB.fallback_font
		if fnt != null:
			draw_string(fnt, Vector2(center.x - 2.5, n_tip.y + 5.6), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 5, Color(1.0, 0.90, 0.54))
