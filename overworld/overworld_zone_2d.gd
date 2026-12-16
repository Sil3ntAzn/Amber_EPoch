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
@export var default_spawn_id: String = "BasaltHavenSpawn"
@export var is_fusion_region: bool = false

@export_group("Map Dimensions (16x16 Tiles)")
@export var map_tiles_w: int = 44
@export var map_tiles_h: int = 32
@export var use_skybridge_roads: bool = false
@export var pixel_font: Font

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
var active_camera: Camera2D = null

var _world_map_popup: WorldMapPopup = null
var _hud_layer: CanvasLayer = null
var _banner_panel: PanelContainer = null
var _tile_set_cache: TileSet = null
var _boundary_body: StaticBody2D = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("overworld_zones"):
		add_to_group("overworld_zones")

	_ensure_layers()
	_build_biome_tileset()
	_paint_tilemap_layers()
	_build_map_boundaries()
	_setup_player_and_follower()
	_setup_camera()
	_setup_atmosphere_and_hud()
	_sync_world_state_and_audio()

	zone_ready.emit(zone_id)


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


func get_map_pixel_size() -> Vector2:
	return Vector2(float(map_tiles_w * TILE_SIZE), float(map_tiles_h * TILE_SIZE))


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


func _get_palette() -> Dictionary:
	return (BIOME_PALETTES.get(biome_palette, BIOME_PALETTES["triassic_town"]) as Dictionary)


func _build_biome_tileset() -> void:
	var pal := _get_palette()
	var img := Image.create(TILE_SIZE * 8, TILE_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var ground_a: Color = pal["ground_a"] as Color
	var ground_b: Color = pal["ground_b"] as Color
	var road: Color = pal["road"] as Color
	var conduit: Color = pal["conduit"] as Color
	var grass: Color = pal["grass"] as Color
	var cliff: Color = pal["cliff"] as Color
	var canopy: Color = pal["canopy"] as Color

	# Tile 0: Base Ground with subtle pixel grain
	_fill_tile(img, 0, ground_a)
	for py in range(TILE_SIZE):
		for px in range(TILE_SIZE):
			if ((px * 7 + py * 13) % 19) == 0:
				img.set_pixel(px, py, ground_a.lightened(0.08))
			elif ((px * 11 + py * 5) % 23) == 0:
				img.set_pixel(px, py, ground_a.darkened(0.10))

	# Tile 1: Textured Alt Ground (pebbles / moss flecks)
	_fill_tile(img, 1, ground_b)
	for py in range(TILE_SIZE):
		for px in range(TILE_SIZE):
			if ((px + py * 3) % 11) == 0:
				img.set_pixel(TILE_SIZE + px, py, ground_a.lightened(0.12))
			elif ((px * 5 + py * 7) % 17) == 0:
				img.set_pixel(TILE_SIZE + px, py, ground_b.darkened(0.16))

	# Tile 2: Carved Basalt / Cobble Road Tile with crisp 1px seam
	_fill_tile(img, 2, road)
	for px in range(TILE_SIZE):
		img.set_pixel(TILE_SIZE * 2 + px, 0, road.lightened(0.14))
		img.set_pixel(TILE_SIZE * 2 + px, TILE_SIZE - 1, road.darkened(0.22))
	for py in range(TILE_SIZE):
		img.set_pixel(TILE_SIZE * 2 + 0, py, road.lightened(0.10))
		img.set_pixel(TILE_SIZE * 2 + TILE_SIZE - 1, py, road.darkened(0.20))
	for py in range(3, TILE_SIZE - 3, 4):
		img.set_pixel(TILE_SIZE * 2 + 7, py, road.darkened(0.14))
		img.set_pixel(TILE_SIZE * 2 + 8, py, road.lightened(0.08))

	# Tile 3: Glowing Paleo-Tech Energy Conduit Road Trim
	_fill_tile(img, 3, road.darkened(0.12))
	for px in range(TILE_SIZE):
		img.set_pixel(TILE_SIZE * 3 + px, 7, conduit)
		img.set_pixel(TILE_SIZE * 3 + px, 8, conduit.lightened(0.25))
		img.set_pixel(TILE_SIZE * 3 + px, 6, conduit.darkened(0.45))
		img.set_pixel(TILE_SIZE * 3 + px, 9, conduit.darkened(0.45))
	for py in range(TILE_SIZE):
		if py < 6 or py > 9:
			img.set_pixel(TILE_SIZE * 3 + 7, py, conduit.darkened(0.25))
			img.set_pixel(TILE_SIZE * 3 + 8, py, conduit.darkened(0.25))

	# Tile 4: Prehistoric Tall Grass / Ferns
	for py in range(TILE_SIZE):
		for px in range(TILE_SIZE):
			var ox: int = TILE_SIZE * 4 + px
			var blade: bool = ((px % 4 == 1 or px % 4 == 2) and py >= 3) or ((px % 4 == 0) and py >= 8)
			if blade:
				var c := grass.lightened(0.24) if py <= 6 else (grass if py <= 11 else grass.darkened(0.22))
				img.set_pixel(ox, py, c)

	# Tile 5: Basalt Cliff / Rim Wall
	_fill_tile(img, 5, cliff)
	for px in range(TILE_SIZE):
		img.set_pixel(TILE_SIZE * 5 + px, 0, cliff.lightened(0.26))
		img.set_pixel(TILE_SIZE * 5 + px, 1, cliff.lightened(0.14))
		img.set_pixel(TILE_SIZE * 5 + px, TILE_SIZE - 1, cliff.darkened(0.35))
	for py in range(3, TILE_SIZE - 2):
		if (py % 4) == 0:
			for px in range(2, TILE_SIZE - 2, 3):
				img.set_pixel(TILE_SIZE * 5 + px, py, cliff.darkened(0.24))

	# Tile 6: Canopy Overhang (Ferns / Storm-Glass Arch Fronds)
	for py in range(TILE_SIZE):
		for px in range(TILE_SIZE):
			var dx := float(px) - 7.5
			var dy := float(py) - 7.5
			var d := sqrt(dx * dx + dy * dy)
			if d <= 7.2:
				var c := canopy.lightened(0.22) if dy < -1.5 else (canopy if d <= 5.5 else canopy.darkened(0.28))
				c.a = 0.90
				img.set_pixel(TILE_SIZE * 6 + px, py, c)

	# Tile 7: Titanium Skybridge Grate
	_fill_tile(img, 7, Color(0.18, 0.22, 0.30))
	for py in range(TILE_SIZE):
		for px in range(TILE_SIZE):
			var ox := TILE_SIZE * 7 + px
			if py == 0 or py == TILE_SIZE - 1:
				img.set_pixel(ox, py, conduit)
			elif (px + py) % 4 == 0:
				img.set_pixel(ox, py, Color(0.28, 0.34, 0.44))
			elif px == 0 or px == TILE_SIZE - 1:
				img.set_pixel(ox, py, Color(0.12, 0.15, 0.22))

	var atlas_tex := ImageTexture.create_from_image(img)
	var source := TileSetAtlasSource.new()
	source.texture = atlas_tex
	source.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	for tx in range(8):
		source.create_tile(Vector2i(tx, 0))

	_tile_set_cache = TileSet.new()
	_tile_set_cache.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	_tile_set_cache.add_source(source, 0)

	ground_layer.tile_set = _tile_set_cache
	detail_layer.tile_set = _tile_set_cache
	roof_canopy_layer.tile_set = _tile_set_cache


func _fill_tile(img: Image, tile_index: int, color: Color) -> void:
	var start_x: int = tile_index * TILE_SIZE
	for py in range(TILE_SIZE):
		for px in range(TILE_SIZE):
			img.set_pixel(start_x + px, py, color)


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
				var alt := ((tx * 13 + ty * 7) % 5 == 0)
				ground_layer.set_cell(Vector2i(tx, ty), 0, ATLAS_TILE_GROUND_ALT if alt else ATLAS_TILE_GROUND)

	# 2. Central Paleo-Tech Plaza & main avenues
	var cx: int = map_tiles_w / 2
	var cy: int = map_tiles_h / 2
	var road_tile := ATLAS_TILE_SKYBRIDGE if use_skybridge_roads else ATLAS_TILE_ROAD
	for ty in range(cy - 2, cy + 3):
		for tx in range(cx - 3, cx + 4):
			detail_layer.set_cell(Vector2i(tx, ty), 0, road_tile)
	detail_layer.set_cell(Vector2i(cx, cy), 0, ATLAS_TILE_CONDUIT)

	# 3. Paint crisp roads connecting center plaza to every Warp, Spawn, and Building door
	var road_targets: Array[Vector2] = []
	for child in warps_root.get_children():
		if child is OverworldWarp:
			road_targets.append((child as Node2D).position)
			_carve_border_opening((child as Node2D).position, road_tile)
	for child in ysort_entities.get_children():
		if child is OverworldBuilding:
			road_targets.append((child as Node2D).position + Vector2(0.0, 20.0))
		elif child is ConduitFerryTerminal or child is FuseCrucibleStation or child is ExpeditionHubNpc:
			road_targets.append((child as Node2D).position + Vector2(0.0, 16.0))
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

	# 4. Paint tall-grass tiles inside every HabitatEncounterZone
	_paint_habitat_zones(self)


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
	detail_layer.set_cell(to_t, 0, ATLAS_TILE_CONDUIT)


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
	for child in node.get_children():
		_paint_habitat_zones(child)


func _build_map_boundaries() -> void:
	_boundary_body = get_node_or_null("MapBoundaries") as StaticBody2D
	if _boundary_body == null:
		_boundary_body = StaticBody2D.new()
		_boundary_body.name = "MapBoundaries"
		add_child(_boundary_body)
	for ch in _boundary_body.get_children():
		ch.queue_free()

	var sz := get_map_pixel_size()
	var t := 16.0
	_add_bound_rect(Rect2(0.0, -t, sz.x, t))
	_add_bound_rect(Rect2(0.0, sz.y, sz.x, t))
	_add_bound_rect(Rect2(-t, 0.0, t, sz.y))
	_add_bound_rect(Rect2(sz.x, 0.0, t, sz.y))


func _add_bound_rect(r: Rect2) -> void:
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = r.size
	col.shape = shape
	col.position = r.position + r.size * 0.5
	_boundary_body.add_child(col)


func _setup_player_and_follower() -> void:
	player = ysort_entities.get_node_or_null("OverworldPlayer") as OverworldPlayer
	if player == null:
		player = OverworldPlayer.new()
		player.name = "OverworldPlayer"
		ysort_entities.add_child(player)

	if player.get_node_or_null("CollisionShape2D") == null:
		var p_col := CollisionShape2D.new()
		p_col.name = "CollisionShape2D"
		var p_shape := RectangleShape2D.new()
		p_shape.size = Vector2(12.0, 10.0)
		p_col.shape = p_shape
		player.add_child(p_col)

	if player.get_node_or_null("RangerVisual") == null:
		var vis := _PixelRangerVisual.new()
		vis.name = "RangerVisual"
		vis.player_ref = player
		player.add_child(vis)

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
	active_camera.position_smoothing_enabled = true
	active_camera.position_smoothing_speed = 9.0
	active_camera.make_current()


func _setup_atmosphere_and_hud() -> void:
	atmosphere = get_node_or_null("OverworldAtmosphere") as OverworldAtmosphere
	if atmosphere == null:
		atmosphere = OverworldAtmosphere.new()
		atmosphere.name = "OverworldAtmosphere"
		atmosphere.era_theme = era_theme
		atmosphere.effect_area_size = get_map_pixel_size()
		add_child(atmosphere)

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

	_build_zone_hud_banner()


func _build_zone_hud_banner() -> void:
	var pal := _get_palette()
	var accent: Color = pal["accent"] as Color

	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "ZoneHUDLayer"
	_hud_layer.layer = 18
	add_child(_hud_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hud_layer.add_child(root)

	# BW2 Slide-In Zone Entry Banner (Top-Left)
	_banner_panel = PanelContainer.new()
	_banner_panel.position = Vector2(8.0, -34.0)
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.11, 0.94)
	sb.border_color = accent
	sb.anti_aliasing = false
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_content_margin_all(4)
	_banner_panel.add_theme_stylebox_override("panel", sb)
	root.add_child(_banner_panel)

	var b_vb := VBoxContainer.new()
	b_vb.add_theme_constant_override("separation", 1)
	_banner_panel.add_child(b_vb)

	var title_lbl := Label.new()
	title_lbl.text = display_name.to_upper()
	_style_label(title_lbl, 8, accent.lightened(0.25))
	b_vb.add_child(title_lbl)

	var sub_lbl := Label.new()
	var reg_tag := "FUSION ARCHIPELAGO" if is_fusion_region else era_theme.to_upper()
	sub_lbl.text = "%s • %s" % [reg_tag, subtitle]
	_style_label(sub_lbl, 6, Color(0.84, 0.90, 0.96))
	b_vb.add_child(sub_lbl)

	# Compact Corner Control Strip (Bottom-Left)
	var hint_panel := PanelContainer.new()
	hint_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint_panel.offset_left = 6.0
	hint_panel.offset_top = -18.0
	hint_panel.offset_right = 214.0
	hint_panel.offset_bottom = -4.0
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color(0.05, 0.07, 0.11, 0.80)
	hsb.border_color = accent.darkened(0.35)
	hsb.anti_aliasing = false
	hsb.set_border_width_all(1)
	hsb.content_margin_left = 5
	hsb.content_margin_right = 5
	hsb.content_margin_top = 1
	hsb.content_margin_bottom = 1
	hint_panel.add_theme_stylebox_override("panel", hsb)
	root.add_child(hint_panel)

	var hint_lbl := Label.new()
	hint_lbl.text = "[WASD] Move  [E] Interact  [M] Map  [ESC] Menu"
	_style_label(hint_lbl, 6, Color(0.88, 0.93, 0.98))
	hint_panel.add_child(hint_lbl)

	if is_inside_tree():
		var tw := create_tween()
		tw.tween_property(_banner_panel, "position:y", 6.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_interval(2.2)
		tw.tween_property(_banner_panel, "position:y", -36.0, 0.24).set_trans(Tween.TRANS_SINE)


func _sync_world_state_and_audio() -> void:
	if not zone_id.is_empty():
		GameState.mark_zone_visited(zone_id, true, false)
	if not habitat_id.is_empty():
		GameState.set_current_habitat(habitat_id)
	if AudioManager != null:
		AudioManager.play_bgm(AudioManager.get_zone_bgm_id(zone_id))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("open_map"):
		if is_instance_valid(_world_map_popup):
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
	_world_map_popup.tree_exiting.connect(func() -> void:
		if is_instance_valid(player):
			player.set_movement_locked(false)
		_world_map_popup = null
	)
	add_child(_world_map_popup)
	return _world_map_popup


func get_all_warps() -> Array[OverworldWarp]:
	var out: Array[OverworldWarp] = []
	_collect_warps(self, out)
	return out


func _collect_warps(node: Node, out: Array[OverworldWarp]) -> void:
	if node is OverworldWarp:
		out.append(node as OverworldWarp)
	for child in node.get_children():
		_collect_warps(child, out)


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
