class_name PlayerBedroomInterior
extends Node2D

## Handcrafted 16-bit HD-2D Protagonist's 2F Bedroom
## (res://scenes/interior/player_house_2f.tscn & res://scenes/interiors/player_bedroom_interior.tscn).
## Replaces the legacy blocky 3D diorama with warm wooden floorboards (interior_house.tres),
## timber-framed wood-paneled walls, study desk with retro CRT & Pokéball on stand,
## bookshelf with starter dino plushies, framed KINDLE ISLES map & ancient castle painting,
## glowing CRT TV + potted fern, patchwork quilt bed & bedside lamp, timber staircase to 1F,
## dynamic Time-of-Day CanvasModulate ambient crossfading, warm PointLight2D lamp glows,
## and a soft volumetric sunlight/moonlight beam from the right multi-paned window.

signal bedroom_ready
signal interactable_used(prop_id: String)
signal ambient_phase_updated(phase_name: String)

const TILESET_PATH: String = "res://assets/tilesets/interior_house.tres"
const PROPS_DIR: String = "res://assets/interiors/house_2f/"
const STAIRS_TARGET_SCENE: String = "res://scenes/interiors/player_house_f1_interior.tscn"
const STAIRS_TARGET_SPAWN: String = "FromBedroomStairs"
const BOTTOM_HINT_TEXT: String = "[WASD] Move · [E] Interact · [STAIRS ->] 1F · [ESC] Menu"

@export var pixel_font: Font

var player: OverworldPlayer = null
var pause_menu: OverworldPauseMenu = null
var ysort_entities: Node2D = null

var _floor_layer: TileMapLayer = null
var _wall_layer: TileMapLayer = null
var _ambient_tint: CanvasModulate = null
var _window_sprite: Sprite2D = null
var _window_sunbeam: Polygon2D = null
var _window_sunbeam_core: Polygon2D = null
var _window_light: PointLight2D = null
var _desk_lamp_light: PointLight2D = null
var _bedside_lamp_light: PointLight2D = null
var _tv_light: PointLight2D = null
var _pc_light: PointLight2D = null
var _sun_motes: CPUParticles2D = null
var _player_shadow: Polygon2D = null
var _active_phase: String = ""
var _lighting_tween: Tween = null
var _anim_t: float = 0.0

var _dialogue_box: HD2DDialogueBox = null
var _hud_layer: CanvasLayer = null

static var _radial_light_cache: Dictionary = {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("overworld_zones"):
		add_to_group("overworld_zones")
	if not is_in_group("building_interiors"):
		add_to_group("building_interiors")
	if GameState != null and GameState.is_riding_bicycle:
		GameState.set_riding_bicycle(false)

	_build_tilemap_architecture()
	_build_ysort_and_furnishings()
	_build_room_colliders_and_interactables()
	_build_stairs_warp()
	_setup_player_and_camera()
	_build_lighting_and_sunbeam()
	_setup_hud_and_pause_menu()

	if TimeOfDayManager != null:
		if not TimeOfDayManager.phase_changed.is_connected(_on_time_phase_changed):
			TimeOfDayManager.phase_changed.connect(_on_time_phase_changed)
		if not TimeOfDayManager.time_updated.is_connected(_on_time_updated):
			TimeOfDayManager.time_updated.connect(_on_time_updated)
	_apply_time_of_day_lighting(false)

	if GameState != null:
		GameState.current_habitat_id = "basalt_haven"
		GameState.last_saved_scene_path = "res://scenes/interiors/player_bedroom_interior.tscn"
		GameState.mark_zone_visited("basalt_haven")
	if AudioManager != null:
		AudioManager.enter_scenario("PLAYER_HOUSE", AudioManager.DEFAULT_BGM_FADE_SEC, true)
	if WeatherManager != null:
		WeatherManager.on_interior_entered()

	bedroom_ready.emit()


func _exit_tree() -> void:
	if TimeOfDayManager != null:
		if TimeOfDayManager.phase_changed.is_connected(_on_time_phase_changed):
			TimeOfDayManager.phase_changed.disconnect(_on_time_phase_changed)
		if TimeOfDayManager.time_updated.is_connected(_on_time_updated):
			TimeOfDayManager.time_updated.disconnect(_on_time_updated)


func _build_tilemap_architecture() -> void:
	var ts := load(TILESET_PATH) as TileSet

	# Deep dark-timber surround behind room
	var void_bg := ColorRect.new()
	void_bg.name = "RoomVoidBackground"
	void_bg.position = Vector2(-32.0, -32.0)
	void_bg.size = Vector2(448.0, 304.0)
	void_bg.color = Color("#0F0A0A")
	void_bg.z_index = -20
	void_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(void_bg)

	_floor_layer = get_node_or_null("FloorTileMap") as TileMapLayer
	if _floor_layer == null:
		_floor_layer = TileMapLayer.new()
		_floor_layer.name = "FloorTileMap"
		add_child(_floor_layer)
	_floor_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_floor_layer.z_index = -10
	if ts != null:
		_floor_layer.tile_set = ts

	_wall_layer = get_node_or_null("WallTileMap") as TileMapLayer
	if _wall_layer == null:
		_wall_layer = TileMapLayer.new()
		_wall_layer.name = "WallTileMap"
		add_child(_wall_layer)
	_wall_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_wall_layer.z_index = -8
	if ts != null:
		_wall_layer.tile_set = ts

	# 384x240 room grid = 24x15 tiles of 16x16.
	# Cozy interior occupies cols 2..21 (320px wide), walls rows 1..4, floorboards rows 5..12.
	_floor_layer.clear()
	_wall_layer.clear()
	if ts == null:
		return

	# 1. Warm honey-oak floorboards (cols 2..21, rows 5..12) with subtle plank variation & top baseboard shadow
	for ty in range(5, 13):
		for tx in range(2, 22):
			var variant := (tx * 3 + ty * 5) % 4
			var atlas_col := (4 + variant) if ty == 5 else variant
			_floor_layer.set_cell(Vector2i(tx, ty), 0, Vector2i(atlas_col, 0))

	# 2. Timber-framed rustic wood-paneled north wall (rows 1..4) with exposed walnut pillars & wainscoting
	var pillar_cols := [2, 7, 16, 21]
	for tx in range(2, 22):
		if pillar_cols.has(tx):
			# Exposed structural walnut pillars spanning wall height
			_wall_layer.set_cell(Vector2i(tx, 1), 0, Vector2i(3, 1))
			_wall_layer.set_cell(Vector2i(tx, 2), 0, Vector2i(3, 1))
			_wall_layer.set_cell(Vector2i(tx, 3), 0, Vector2i(3, 1))
			_wall_layer.set_cell(Vector2i(tx, 4), 0, Vector2i(3, 1))
		else:
			# Row 1: Top timber ceiling beam over warm wood paneling
			_wall_layer.set_cell(Vector2i(tx, 1), 0, Vector2i(1, 1))
			# Row 2..3: Rustic timber-paneled wall planks (with knee braces flanking corner pillars)
			if tx == 3 or tx == 17:
				_wall_layer.set_cell(Vector2i(tx, 2), 0, Vector2i(1, 3))
			elif tx == 6 or tx == 20:
				_wall_layer.set_cell(Vector2i(tx, 2), 0, Vector2i(2, 3))
			else:
				_wall_layer.set_cell(Vector2i(tx, 2), 0, Vector2i(0, 1))
			_wall_layer.set_cell(Vector2i(tx, 3), 0, Vector2i(0, 1))
			# Row 4: Wainscoting rail & dark skirting meeting the oak floorboards
			_wall_layer.set_cell(Vector2i(tx, 4), 0, Vector2i(2, 1))

	# 3. Left, right, and south cutaway timber border framing
	for ty in range(1, 13):
		_wall_layer.set_cell(Vector2i(1, ty), 0, Vector2i(4, 1))
		_wall_layer.set_cell(Vector2i(22, ty), 0, Vector2i(5, 1))
	for tx in range(2, 22):
		_wall_layer.set_cell(Vector2i(tx, 13), 0, Vector2i(6, 1))
	_wall_layer.set_cell(Vector2i(1, 13), 0, Vector2i(7, 1))
	_wall_layer.set_cell(Vector2i(22, 13), 0, Vector2i(7, 1))


func _build_ysort_and_furnishings() -> void:
	# Woven Area Rug resting flat on the wooden floorboards (beneath Y-sorted entities)
	var rug := _make_prop_sprite("WovenAreaRug", "woven_rug.png", Vector2(158, 152), -4)
	add_child(rug)

	# Wall Decor mounted on the north timber-paneled wall
	var map_sp := _make_prop_sprite("KindleIslesWallMap", "map_kindle_isles.png", Vector2(192, 42), -3)
	add_child(map_sp)
	var castle_sp := _make_prop_sprite("AncientCastlePainting", "painting_castle.png", Vector2(240, 42), -3)
	add_child(castle_sp)

	# Multi-Paned Window on the upper-right north wall (dynamically swaps Day / Dusk / Night sky!)
	_window_sprite = _make_prop_sprite("MultiPanedWindow", "window_day.png", Vector2(302, 42), -3)
	add_child(_window_sprite)

	# Y-Sorted Container for all 3D-depth-feeling 2D furniture & the protagonist!
	ysort_entities = get_node_or_null("YSortEntities") as Node2D
	if ysort_entities == null:
		ysort_entities = Node2D.new()
		ysort_entities.name = "YSortEntities"
		add_child(ysort_entities)
	ysort_entities.y_sort_enabled = true
	ysort_entities.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ysort_entities.z_index = 0

	# 1. Study Desk (upper-left): CRT monitor, keyboard, brass desk lamp, notes & Pokéball on stand
	var desk_sp := _make_prop_sprite("StudyDeskSprite", "study_desk.png", Vector2(78, 92), 0, Vector2(0, -14))
	ysort_entities.add_child(desk_sp)

	# 2. Bookshelf with colorful books & tiny prehistoric plushies on the top shelf
	var shelf_sp := _make_prop_sprite("BookshelfPlushiesSprite", "bookshelf_plushies.png", Vector2(140, 92), 0, Vector2(0, -24))
	ysort_entities.add_child(shelf_sp)

	# 3. Entertainment: CRT TV on low wooden stand next to Potted Prehistoric Fern
	var tv_sp := _make_prop_sprite("CRTTVStandSprite", "crt_tv_stand.png", Vector2(192, 92), 0, Vector2(0, -16))
	ysort_entities.add_child(tv_sp)

	var fern_sp := _make_prop_sprite("PottedFernSprite", "potted_fern.png", Vector2(236, 94), 0, Vector2(0, -14))
	ysort_entities.add_child(fern_sp)

	# 4. Detailed Timber Staircase & Railing (upper-right leading down to 1F)
	var stairs_sp := _make_prop_sprite("TimberStairsSprite", "timber_stairs.png", Vector2(320, 114), -2, Vector2(0, -10))
	ysort_entities.add_child(stairs_sp)

	# 5. Sleeping Area (lower-right): Warm wooden bed with patchwork quilt & pillows + Bedside table with glowing lamp
	var bed_sp := _make_prop_sprite("PatchworkBedSprite", "patchwork_bed.png", Vector2(256, 178), 0, Vector2(0, -6))
	ysort_entities.add_child(bed_sp)

	var nightstand_sp := _make_prop_sprite("BedsideLampTableSprite", "bedside_lamp_table.png", Vector2(332, 166), 0, Vector2(0, -14))
	ysort_entities.add_child(nightstand_sp)

	# 6. Lower-left cozy expedition storage chest
	var chest_sp := _make_prop_sprite("ExpeditionChestSprite", "storage_chest.png", Vector2(56, 190), 0, Vector2(0, -8))
	ysort_entities.add_child(chest_sp)


func _make_prop_sprite(node_name: String, filename: String, world_pos: Vector2, z_ord: int = 0, visual_offset: Vector2 = Vector2.ZERO) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.name = node_name
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.position = world_pos.round()
	sp.offset = visual_offset.round()
	sp.z_index = z_ord
	var p := PROPS_DIR + filename
	if ResourceLoader.exists(p):
		sp.texture = load(p) as Texture2D
	return sp


func _build_room_colliders_and_interactables() -> void:
	var bounds := StaticBody2D.new()
	bounds.name = "RoomWalls"
	add_child(bounds)
	# Room perimeter walls matching tilemap interior (walkable floor: X = 34..348, Y = 82..204)
	_add_wall_rect(bounds, Rect2(16.0, 16.0, 352.0, 68.0))   # North timber wall
	_add_wall_rect(bounds, Rect2(16.0, 206.0, 352.0, 22.0))  # South cutaway wall
	_add_wall_rect(bounds, Rect2(16.0, 16.0, 18.0, 210.0))   # West wall
	_add_wall_rect(bounds, Rect2(350.0, 16.0, 18.0, 210.0))  # East wall

	# Furniture solid colliders (exact integer footprints)
	_add_wall_rect(bounds, Rect2(225.0, 82.0, 22.0, 18.0))   # Potted Fern
	_add_wall_rect(bounds, Rect2(292.0, 122.0, 56.0, 10.0))  # Timber staircase lower balustrade rail (stair entry stays open!)
	_add_wall_rect(bounds, Rect2(320.0, 154.0, 24.0, 20.0))  # Bedside table & lamp
	_add_wall_rect(bounds, Rect2(40.0, 178.0, 32.0, 18.0))   # Lower-left expedition chest

	# Interactive Props (preserving exact canonical node names for story & QA compatibility!)
	# 1. Study Desk — Retro CRT Paleo-PC + Pokéball on stand (upper-left)
	_add_interact_prop("pc_desk", Rect2(40.0, 74.0, 52.0, 28.0), func() -> void:
		var lines: PackedStringArray
		if GameState != null and not bool(GameState.get_flag("bedroom_pc_potion_claimed", false)):
			GameState.set_flag("bedroom_pc_potion_claimed", true, false)
			GameState.collect_pickup("bedroom_pc_potion", "potion", 1, false)
			if AudioManager != null:
				AudioManager.play_jingle("item_get")
			lines = PackedStringArray([
				"Checked your retro Paleo-PC beside the Pokéball display stand... There's a welcome supply drop!",
				"Withdrew 1x POTION from PC Storage! (Tip: Press [M] outdoors for the World Map and [F2] for 2x Speed.)",
			])
		else:
			lines = PackedStringArray([
				"Paleo-PC online! Your red-and-white Pokéball gleams beside your study notes and brass lamp.",
			])
		_show_dialogue("STUDY DESK · PALEO-PC", lines)
		interactable_used.emit("pc_desk")
	)

	# 2. Desk Pokéball & Handheld Console interactable (right side of desk)
	var console_prop := FlavorPropInteractable.new()
	console_prop.name = "Prop_game_console"
	console_prop.prop_kind = "console"
	console_prop.position = Vector2(104.0, 90.0)
	console_prop.collider_size = Vector2(22.0, 24.0)
	console_prop.pixel_font = pixel_font
	console_prop.prop_inspected.connect(func(_k: String, _t: String) -> void: interactable_used.emit("game_console"))
	add_child(console_prop)

	# 3. Prehistoric Starter Plushies on top shelf of Bookshelf
	var plushies_prop := FlavorPropInteractable.new()
	plushies_prop.name = "Prop_dino_plushies"
	plushies_prop.prop_kind = "plushies"
	plushies_prop.speaker_title = "STARTER PLUSHIE SHELF"
	plushies_prop.position = Vector2(130.0, 88.0)
	plushies_prop.collider_size = Vector2(18.0, 20.0)
	plushies_prop.pixel_font = pixel_font
	plushies_prop.prop_inspected.connect(func(_k: String, _t: String) -> void: interactable_used.emit("dino_plushies"))
	add_child(plushies_prop)

	# 4. Bookshelf (colorful Mesozoic lore & tips)
	var bookshelf_prop := FlavorPropInteractable.new()
	bookshelf_prop.name = "Prop_bookshelf"
	bookshelf_prop.prop_kind = "bookshelf"
	bookshelf_prop.position = Vector2(150.0, 88.0)
	bookshelf_prop.collider_size = Vector2(20.0, 20.0)
	bookshelf_prop.pixel_font = pixel_font
	bookshelf_prop.prop_inspected.connect(func(_k: String, _t: String) -> void: interactable_used.emit("bookshelf"))
	add_child(bookshelf_prop)

	# 5. CRT Television on low wooden stand (story-dynamic Paleo-Net Breaking News!)
	var tv_prop := FlavorPropInteractable.new()
	tv_prop.name = "Prop_bedroom_tv"
	tv_prop.prop_kind = "tv"
	tv_prop.speaker_title = "PALEO-NET BREAKING NEWS"
	tv_prop.position = Vector2(192.0, 88.0)
	tv_prop.collider_size = Vector2(40.0, 22.0)
	tv_prop.pixel_font = pixel_font
	tv_prop.prop_inspected.connect(func(_k: String, _t: String) -> void: interactable_used.emit("bedroom_tv"))
	add_child(tv_prop)

	# 6. Wall Decor: Framed KINDLE ISLES Map & Framed Ancient Castle Painting
	var poster_prop := FlavorPropInteractable.new()
	poster_prop.name = "Prop_league_poster"
	poster_prop.prop_kind = "poster"
	poster_prop.speaker_title = "KINDLE ISLES MAP & CASTLE PAINTING"
	poster_prop.custom_lines = PackedStringArray([
		"A framed region map of the KINDLE ISLES hangs beside an antique painting of an ancient fortress perched above the volcanic peaks.",
	])
	poster_prop.position = Vector2(256.0, 86.0)
	poster_prop.collider_size = Vector2(26.0, 18.0)
	poster_prop.pixel_font = pixel_font
	poster_prop.prop_inspected.connect(func(_k: String, _t: String) -> void: interactable_used.emit("league_poster"))
	add_child(poster_prop)

	# 7. Interactive Patchwork Quilt Bed (lower-right, paired with RestBedDialog & FadeTransition!)
	var bed := BedInteractable.new()
	bed.name = "Prop_player_bed"
	bed.bed_id = "player_bedroom_bed"
	bed.bed_title = "COZY BED"
	bed.position = Vector2(256.0, 174.0)
	bed.bed_size = Vector2(54.0, 36.0)
	bed.sleep_pos_offset = Vector2(0.0, -4.0)
	bed.wake_pos_offset = Vector2(40.0, 0.0) # Lands safely at (296, 174) beside bed; facing LEFT interacts cleanly!
	bed.draw_2d_bed = false
	bed.pixel_font = pixel_font
	bed.bottom_hint_text = BOTTOM_HINT_TEXT
	bed.sleep_completed.connect(func(_b: BedInteractable, _regrown: int) -> void:
		_apply_time_of_day_lighting(true)
		interactable_used.emit("player_bed")
	)
	add_child(bed)


func _add_wall_rect(body: StaticBody2D, rect_r: Rect2) -> void:
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = rect_r.size
	col.shape = sh
	col.position = (rect_r.position + rect_r.size * 0.5).round()
	body.add_child(col)


func _add_interact_prop(prop_id: String, rect_r: Rect2, on_use: Callable) -> void:
	var prop := _BedroomPropInteractable.new()
	prop.name = "Prop_" + prop_id
	prop.position = (rect_r.position + rect_r.size * 0.5).round()
	prop.on_interact_cb = on_use
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = rect_r.size
	col.shape = sh
	prop.add_child(col)
	add_child(prop)


func _build_stairs_warp() -> void:
	var warp := OverworldWarp.new()
	warp.name = "StairsDownTo1F"
	warp.position = Vector2(320.0, 102.0)
	warp.target_scene_path = STAIRS_TARGET_SCENE
	warp.target_spawn_id = STAIRS_TARGET_SPAWN
	warp.target_habitat_id = "basalt_haven"
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(44.0, 32.0)
	col.shape = sh
	warp.add_child(col)
	add_child(warp)


func _setup_player_and_camera() -> void:
	var spawns := Node2D.new()
	spawns.name = "SpawnMarkers"
	add_child(spawns)

	var wake_m := Marker2D.new()
	wake_m.name = "BedroomWakeSpawn"
	wake_m.position = Vector2(184.0, 152.0)
	spawns.add_child(wake_m)

	var stairs_m := Marker2D.new()
	stairs_m.name = "FromF1Stairs"
	stairs_m.position = Vector2(276.0, 108.0)
	spawns.add_child(stairs_m)

	player = OverworldPlayer.new()
	player.name = "OverworldPlayer"
	player.position = wake_m.position
	player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(12.0, 10.0)
	col.shape = sh
	player.add_child(col)

	# Grounded soft oval contact shadow under the protagonist
	_player_shadow = Polygon2D.new()
	_player_shadow.name = "PlayerContactShadow"
	_player_shadow.z_index = -1
	_player_shadow.position = Vector2(0.0, 4.0)
	_player_shadow.color = Color(0.05, 0.03, 0.06, 0.38)
	_player_shadow.polygon = PackedVector2Array([
		Vector2(-7, 0), Vector2(-5, -2), Vector2(0, -3),
		Vector2(5, -2), Vector2(7, 0), Vector2(5, 2),
		Vector2(0, 3), Vector2(-5, 2),
	])
	player.add_child(_player_shadow)
	ysort_entities.add_child(player)

	var cam := Camera2D.new()
	cam.name = "InteriorCamera"
	cam.position = Vector2(192.0, 120.0)
	cam.position_smoothing_enabled = false
	cam.enabled = true
	add_child(cam)
	cam.make_current()


func _build_lighting_and_sunbeam() -> void:
	# 1. Warm indoor CanvasModulate (crossfades dynamically with TimeOfDayManager!)
	_ambient_tint = get_node_or_null("IndoorAmbientTint") as CanvasModulate
	if _ambient_tint == null:
		_ambient_tint = CanvasModulate.new()
		_ambient_tint.name = "IndoorAmbientTint"
		add_child(_ambient_tint)
	_ambient_tint.color = Color("#FBF5EB")

	# 2. Soft golden PointLight2D glows around Bedside Lamp, Desk Lamp, CRT TV, PC Monitor & Window
	_bedside_lamp_light = _make_point_light("BedsideLampLight", Vector2(332.0, 152.0), Color("#FFC058"), 0.58, 1.15)
	add_child(_bedside_lamp_light)

	_desk_lamp_light = _make_point_light("DeskLampLight", Vector2(106.0, 74.0), Color("#FFC662"), 0.56, 1.05)
	add_child(_desk_lamp_light)

	_tv_light = _make_point_light("TVScreenLight", Vector2(190.0, 84.0), Color("#6CE4FF"), 0.44, 0.92)
	add_child(_tv_light)

	_pc_light = _make_point_light("PCMonitorLight", Vector2(62.0, 74.0), Color("#58D8FF"), 0.34, 0.72)
	add_child(_pc_light)

	_window_light = _make_point_light("WindowSunLight", Vector2(292.0, 76.0), Color("#FFE294"), 0.65, 1.65)
	add_child(_window_light)

	# 3. Soft Volumetric Sunlight Beam entering diagonally from the right multi-paned window
	var beam_mat := CanvasItemMaterial.new()
	beam_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	beam_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	_window_sunbeam = Polygon2D.new()
	_window_sunbeam.name = "WindowSunlightBeam"
	_window_sunbeam.z_index = 12
	_window_sunbeam.material = beam_mat
	_window_sunbeam.polygon = PackedVector2Array([
		Vector2(280, 56),
		Vector2(324, 56),
		Vector2(262, 166),
		Vector2(194, 166),
	])
	_window_sunbeam.vertex_colors = PackedColorArray([
		Color(1.0, 0.90, 0.58, 0.24),
		Color(1.0, 0.90, 0.58, 0.20),
		Color(1.0, 0.88, 0.56, 0.0),
		Color(1.0, 0.88, 0.56, 0.0),
	])
	add_child(_window_sunbeam)

	_window_sunbeam_core = Polygon2D.new()
	_window_sunbeam_core.name = "WindowSunlightBeamCore"
	_window_sunbeam_core.z_index = 12
	_window_sunbeam_core.material = beam_mat
	_window_sunbeam_core.polygon = PackedVector2Array([
		Vector2(290, 58),
		Vector2(314, 58),
		Vector2(252, 144),
		Vector2(214, 144),
	])
	_window_sunbeam_core.vertex_colors = PackedColorArray([
		Color(1.0, 0.96, 0.78, 0.16),
		Color(1.0, 0.96, 0.78, 0.14),
		Color(1.0, 0.94, 0.74, 0.0),
		Color(1.0, 0.94, 0.74, 0.0),
	])
	add_child(_window_sunbeam_core)

	# Gentle sunlit golden dust motes drifting inside the volumetric sunbeam
	_sun_motes = CPUParticles2D.new()
	_sun_motes.name = "SunDustMotes"
	_sun_motes.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sun_motes.position = Vector2(268.0, 102.0)
	_sun_motes.z_index = 14
	_sun_motes.amount = 14
	_sun_motes.lifetime = 3.4
	_sun_motes.preprocess = 1.2
	_sun_motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_sun_motes.emission_rect_extents = Vector2(34.0, 26.0)
	_sun_motes.gravity = Vector2(-3.0, 3.0)
	_sun_motes.initial_velocity_min = 1.5
	_sun_motes.initial_velocity_max = 5.0
	_sun_motes.scale_amount_min = 1.0
	_sun_motes.scale_amount_max = 1.5
	_sun_motes.color = Color(1.0, 0.94, 0.68, 0.55)
	add_child(_sun_motes)


func _make_point_light(node_name: String, pos: Vector2, col: Color, energy_val: float, tex_scale: float) -> PointLight2D:
	var lt := PointLight2D.new()
	lt.name = node_name
	lt.position = pos.round()
	lt.color = col
	lt.energy = energy_val
	lt.texture = _get_radial_light_tex(128)
	lt.texture_scale = tex_scale
	lt.blend_mode = Light2D.BLEND_MODE_ADD
	return lt


static func _get_radial_light_tex(sz: int) -> ImageTexture:
	if _radial_light_cache.has(sz):
		return _radial_light_cache[sz] as ImageTexture
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(float(x) - half, float(y) - half).length() / half
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a * (3.0 - 2.0 * a)))
	var tex := ImageTexture.create_from_image(img)
	_radial_light_cache[sz] = tex
	return tex


func _on_time_phase_changed(_new_phase: String) -> void:
	_apply_time_of_day_lighting(true)


func _on_time_updated(_hours: float) -> void:
	var ph := _resolve_lighting_phase()
	if ph != _active_phase:
		_apply_time_of_day_lighting(true)


func _resolve_lighting_phase() -> String:
	var hr := TimeOfDayManager.get_world_time_hours() if TimeOfDayManager != null else 10.0
	if hr >= 5.5 and hr < 10.0:
		return "morning"
	elif hr >= 10.0 and hr < 17.0:
		return "day"
	elif hr >= 17.0 and hr < 20.0:
		return "dusk"
	return "night"


func get_active_lighting_phase() -> String:
	return _active_phase


func get_ambient_tint_color() -> Color:
	return _ambient_tint.color if is_instance_valid(_ambient_tint) else Color.WHITE


func _apply_time_of_day_lighting(smooth_crossfade: bool = true) -> void:
	var phase := _resolve_lighting_phase()
	_active_phase = phase

	var target_tint := Color("#FBF5EB")
	var win_file := "window_day.png"
	var win_col := Color("#FFE294")
	var win_energy := 0.62
	var lamp_energy := 0.56
	var tv_energy := 0.44
	var beam_top := Color(1.0, 0.90, 0.58, 0.24)
	var beam_core := Color(1.0, 0.96, 0.78, 0.16)
	var mote_col := Color(1.0, 0.94, 0.68, 0.55)

	match phase:
		"morning":
			target_tint = Color("#FFF4DE")
			win_file = "window_day.png"
			win_col = Color("#FFE48E")
			win_energy = 0.74
			lamp_energy = 0.50
			tv_energy = 0.42
			beam_top = Color(1.0, 0.91, 0.58, 0.28)
			beam_core = Color(1.0, 0.97, 0.80, 0.18)
			mote_col = Color(1.0, 0.95, 0.68, 0.60)
		"day":
			target_tint = Color("#FBF5EB")
			win_file = "window_day.png"
			win_col = Color("#FFE8A6")
			win_energy = 0.62
			lamp_energy = 0.44
			tv_energy = 0.40
			beam_top = Color(1.0, 0.93, 0.68, 0.23)
			beam_core = Color(1.0, 0.98, 0.84, 0.15)
			mote_col = Color(1.0, 0.96, 0.76, 0.50)
		"dusk":
			target_tint = Color("#ECCBA8")
			win_file = "window_dusk.png"
			win_col = Color("#FFA858")
			win_energy = 0.70
			lamp_energy = 0.88
			tv_energy = 0.62
			beam_top = Color(1.0, 0.66, 0.34, 0.26)
			beam_core = Color(1.0, 0.82, 0.52, 0.16)
			mote_col = Color(1.0, 0.78, 0.48, 0.55)
		"night":
			target_tint = Color("#6C7AA8")
			win_file = "window_night.png"
			win_col = Color("#7CA6FF")
			win_energy = 0.52
			lamp_energy = 1.32
			tv_energy = 0.88
			beam_top = Color(0.54, 0.72, 1.0, 0.17)
			beam_core = Color(0.76, 0.88, 1.0, 0.11)
			mote_col = Color(0.74, 0.86, 1.0, 0.35)

	if is_instance_valid(_window_sprite) and ResourceLoader.exists(PROPS_DIR + win_file):
		_window_sprite.texture = load(PROPS_DIR + win_file) as Texture2D

	if is_instance_valid(_window_sunbeam):
		_window_sunbeam.vertex_colors = PackedColorArray([
			beam_top,
			Color(beam_top.r, beam_top.g, beam_top.b, beam_top.a * 0.84),
			Color(beam_top.r, beam_top.g, beam_top.b, 0.0),
			Color(beam_top.r, beam_top.g, beam_top.b, 0.0),
		])
	if is_instance_valid(_window_sunbeam_core):
		_window_sunbeam_core.vertex_colors = PackedColorArray([
			beam_core,
			Color(beam_core.r, beam_core.g, beam_core.b, beam_core.a * 0.85),
			Color(beam_core.r, beam_core.g, beam_core.b, 0.0),
			Color(beam_core.r, beam_core.g, beam_core.b, 0.0),
		])
	if is_instance_valid(_sun_motes):
		_sun_motes.color = mote_col

	if smooth_crossfade and is_inside_tree():
		if _lighting_tween != null and _lighting_tween.is_valid():
			_lighting_tween.kill()
		_lighting_tween = create_tween()
		_lighting_tween.set_parallel(true)
		if is_instance_valid(_ambient_tint):
			_lighting_tween.tween_property(_ambient_tint, "color", target_tint, 0.55).set_trans(Tween.TRANS_SINE)
		if is_instance_valid(_window_light):
			_lighting_tween.tween_property(_window_light, "color", win_col, 0.55)
			_lighting_tween.tween_property(_window_light, "energy", win_energy, 0.55)
		if is_instance_valid(_bedside_lamp_light):
			_lighting_tween.tween_property(_bedside_lamp_light, "energy", lamp_energy, 0.55)
		if is_instance_valid(_desk_lamp_light):
			_lighting_tween.tween_property(_desk_lamp_light, "energy", lamp_energy * 0.94, 0.55)
		if is_instance_valid(_tv_light):
			_lighting_tween.tween_property(_tv_light, "energy", tv_energy, 0.55)
	else:
		if is_instance_valid(_ambient_tint):
			_ambient_tint.color = target_tint
		if is_instance_valid(_window_light):
			_window_light.color = win_col
			_window_light.energy = win_energy
		if is_instance_valid(_bedside_lamp_light):
			_bedside_lamp_light.energy = lamp_energy
		if is_instance_valid(_desk_lamp_light):
			_desk_lamp_light.energy = lamp_energy * 0.94
		if is_instance_valid(_tv_light):
			_tv_light.energy = tv_energy

	ambient_phase_updated.emit(phase)


func _setup_hud_and_pause_menu() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "BedroomHUD"
	_hud_layer.layer = 40
	add_child(_hud_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hud_layer.add_child(root)

	var p_name := GameState.trainer_name.to_upper() if GameState != null and not GameState.trainer_name.is_empty() else "AURORA"
	var ribbon := ZoneBannerRibbon.new()
	ribbon.name = "ZoneLocationRibbon"
	root.add_child(ribbon)
	ribbon.setup_banner("%s'S ROOM · 2F" % p_name, "2F BEDROOM", ZoneBannerRibbon.DEFAULT_ACCENT, true)

	var hint_bar := ZoneBannerRibbon.create_control_hint_bar(
		BOTTOM_HINT_TEXT,
		player,
		ZoneBannerRibbon.DEFAULT_ACCENT
	)
	hint_bar.name = "BedroomControlHintBar"
	root.add_child(hint_bar)

	pause_menu = OverworldPauseMenu.new()
	pause_menu.name = "OverworldPauseMenu"
	add_child(pause_menu)


func trigger_tv_breaking_news() -> void:
	if GameState != null:
		GameState.set_flag(GameState.StoryFlags.ACT1_BEDROOM_TV_SEEN, true, false)
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", -0.05, -2.0)
	_show_dialogue("PALEO-NET BREAKING NEWS", StoryDirector.get_bedroom_tv_alert_lines())


func _show_dialogue(speaker: String, lines: PackedStringArray) -> void:
	if lines.is_empty():
		return
	if not is_instance_valid(_dialogue_box):
		_dialogue_box = HD2DDialogueBox.instantiate_in(self, pixel_font)
	_dialogue_box.open_dialogue(speaker, lines, Callable(), null, "", player, null)


func _process(delta: float) -> void:
	_anim_t += delta
	# Subtle warm CRT screen shimmer & cozy lamp breathing
	if is_instance_valid(_tv_light):
		var base_tv := 0.88 if _active_phase == "night" else (0.62 if _active_phase == "dusk" else 0.42)
		_tv_light.energy = base_tv + sin(_anim_t * 6.5) * 0.04


class _BedroomPropInteractable extends StaticBody2D:
	var on_interact_cb: Callable = Callable()

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")

	func interact(_player: OverworldPlayer = null) -> void:
		if on_interact_cb.is_valid():
			on_interact_cb.call()
