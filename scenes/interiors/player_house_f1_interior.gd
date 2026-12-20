class_name PlayerHouseF1Interior
extends Node2D

## Handcrafted 16-bit HD-2D Protagonist's 1F Living Room & Kitchen
## (res://scenes/interior/player_house_1f.tscn & res://scenes/interiors/player_house_f1_interior.tscn).
## Seamlessly matches the 2F Bedroom timber-framed wainscoting, exposed ceiling beams/posts,
## and interior_house.tres pixel-art tileset (cream-and-terracotta kitchen tiles + honey-oak
## living-room floorboards):
##   - Left Kitchen: retro cream fridge, brick-and-wood stove/counter with animated 2D steam
##     particles & Pokéball on counter, overhead spice/jar shelf with hanging utensils,
##     oak dining table with 4 chairs & dishes, front-left potted flowering plant.
##   - Center Living Area: red-orange patterned woven rug, low coffee table, plush dark-red sofa,
##     potted ferns, Mom NPC, and strictly ONE companion tortoise (HousePartnerCreature / Sapshell).
##   - Back Wall & Right Stairs: framed KINDLE ISLES map, center multi-paned window with
##     checkered curtains & volumetric sunlight beam, retro CRT TV, tall colorful bookshelf,
##     framed castle painting above timber staircase to 2F, green cushioned armchair,
##     standing floor lamp, and right wainscoting wall art.
##   - Dialogue UI: unified global HD2DDialogueBox (res://ui/dialogue_box.tscn).

signal living_room_ready
signal mom_intro_completed
signal ambient_phase_updated(phase_name: String)

const TILESET_PATH: String = "res://assets/tilesets/interior_house.tres"
const PROPS_1F_DIR: String = "res://assets/interiors/house_1f/"
const PROPS_2F_DIR: String = "res://assets/interiors/house_2f/"
const STAIRS_UP_SCENE: String = "res://scenes/interiors/player_bedroom_interior.tscn"
const STAIRS_UP_SPAWN: String = "FromF1Stairs"
const FRONT_DOOR_SCENE: String = "res://scenes/overworld/basalt_haven.tscn"
const FRONT_DOOR_SPAWN: String = "FromPlayerHouse"
const BOTTOM_HINT_TEXT: String = "[WASD] Move · [E] Interact · [ESC] Menu"

@export var pixel_font: Font
@export var auto_trigger_mom_intro: bool = true
@export var auto_save_on_mom_intro: bool = true

var player: OverworldPlayer = null
var mom_npc: StaticBody2D = null
var mom_sprite: BW2CharacterSprite = null
var house_partner: AmbientTownCreature = null
var pause_menu: OverworldPauseMenu = null
var ysort_entities: Node2D = null
var dialogue_box: HD2DDialogueBox = null
var hd2d_stage: Node = null  # Legacy 3D prototype retired; kept null for backward compatibility

var _floor_layer: TileMapLayer = null
var _wall_layer: TileMapLayer = null
var _ambient_tint: CanvasModulate = null
var _window_sprite: Sprite2D = null
var _window_sunbeam: Polygon2D = null
var _window_sunbeam_core: Polygon2D = null
var _sun_motes: CPUParticles2D = null
var _cooking_steam: CPUParticles2D = null
var _window_light: PointLight2D = null
var _floor_lamp_light: PointLight2D = null
var _stove_fire_light: PointLight2D = null
var _tv_light: PointLight2D = null
var _hud_layer: CanvasLayer = null
var _hint_bar: Control = null
var _active_phase: String = ""
var _lighting_tween: Tween = null
var _anim_t: float = 0.0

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
	_build_room_colliders_and_entities()
	_build_warps()
	_setup_player_and_camera()
	_build_lighting_and_atmosphere()
	_setup_hud_and_pause_menu()

	if TimeOfDayManager != null:
		if not TimeOfDayManager.phase_changed.is_connected(_on_time_phase_changed):
			TimeOfDayManager.phase_changed.connect(_on_time_phase_changed)
		if not TimeOfDayManager.time_updated.is_connected(_on_time_updated):
			TimeOfDayManager.time_updated.connect(_on_time_updated)
	_apply_time_of_day_lighting(false)

	if GameState != null:
		GameState.current_habitat_id = "basalt_haven"
		GameState.last_saved_scene_path = "res://scenes/interiors/player_house_f1_interior.tscn"
	if AudioManager != null:
		AudioManager.enter_scenario("PLAYER_HOUSE", AudioManager.DEFAULT_BGM_FADE_SEC, true)
	if WeatherManager != null:
		WeatherManager.on_interior_entered()

	living_room_ready.emit()

	if auto_trigger_mom_intro and GameState != null and not bool(GameState.get_flag("mom_intro_seen", false)):
		call_deferred("_run_first_time_mom_intro")


func _exit_tree() -> void:
	if TimeOfDayManager != null:
		if TimeOfDayManager.phase_changed.is_connected(_on_time_phase_changed):
			TimeOfDayManager.phase_changed.disconnect(_on_time_phase_changed)
		if TimeOfDayManager.time_updated.is_connected(_on_time_updated):
			TimeOfDayManager.time_updated.disconnect(_on_time_updated)


func _build_tilemap_architecture() -> void:
	var ts := load(TILESET_PATH) as TileSet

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

	_floor_layer.clear()
	_wall_layer.clear()
	if ts == null:
		return

	# 1. Floor tiles (cols 2..21 = X 32..352, rows 5..12 = Y 80..208):
	#    - Left Kitchen Zone (cols 2..8): Warm cream-and-terracotta tiled floor (atlas Row 4)
	#    - Center & Right Living Area (cols 9..21): Warm honey-oak floorboards (atlas Row 0)
	for ty in range(5, 13):
		for tx in range(2, 22):
			var variant := (tx * 3 + ty * 5) % 4
			var atlas_col := (4 + variant) if ty == 5 else variant
			var atlas_row := 4 if tx <= 8 else 0
			_floor_layer.set_cell(Vector2i(tx, ty), 0, Vector2i(atlas_col, atlas_row))

	# Recessed wooden floor threshold into the south front doorway opening (cols 11..12, row 13)
	_floor_layer.set_cell(Vector2i(11, 13), 0, Vector2i(1, 0))
	_floor_layer.set_cell(Vector2i(12, 13), 0, Vector2i(2, 0))

	# 2. North timber-framed wainscoting wall (rows 1..4) with exposed ceiling beams & pillars
	var pillar_cols := [2, 8, 17, 21]
	for tx in range(2, 22):
		if pillar_cols.has(tx):
			for wy in range(1, 5):
				_wall_layer.set_cell(Vector2i(tx, wy), 0, Vector2i(3, 1))
		else:
			_wall_layer.set_cell(Vector2i(tx, 1), 0, Vector2i(1, 1))
			if tx == 3 or tx == 18:
				_wall_layer.set_cell(Vector2i(tx, 2), 0, Vector2i(1, 3))
			elif tx == 7 or tx == 20:
				_wall_layer.set_cell(Vector2i(tx, 2), 0, Vector2i(2, 3))
			else:
				_wall_layer.set_cell(Vector2i(tx, 2), 0, Vector2i(0, 1))
			_wall_layer.set_cell(Vector2i(tx, 3), 0, Vector2i(0, 1))
			_wall_layer.set_cell(Vector2i(tx, 4), 0, Vector2i(2, 1))

	# 3. Cutaway outer timber wall framing (left col 1, right col 22, south row 13 with doorway gap at cols 11..12)
	for ty in range(1, 13):
		_wall_layer.set_cell(Vector2i(1, ty), 0, Vector2i(4, 1))
		_wall_layer.set_cell(Vector2i(22, ty), 0, Vector2i(5, 1))
	for tx in range(2, 22):
		if tx == 11 or tx == 12:
			continue  # Open front doorway threshold leading out to Basalt Haven!
		_wall_layer.set_cell(Vector2i(tx, 13), 0, Vector2i(6, 1))
	_wall_layer.set_cell(Vector2i(1, 13), 0, Vector2i(7, 1))
	_wall_layer.set_cell(Vector2i(22, 13), 0, Vector2i(7, 1))


func _build_ysort_and_furnishings() -> void:
	# Floor transition oak threshold cleanly dividing Kitchen tile (X=144) from Living floorboards
	var threshold := _make_prop_sprite("KitchenFloorThreshold", PROPS_1F_DIR + "floor_threshold.png", Vector2(144, 144), -6)
	add_child(threshold)

	# Center Living Area: Red-orange patterned woven rug (flat on floorboards beneath Y-sorted entities)
	var living_rug := _make_prop_sprite("RedOrangeLivingRug", PROPS_1F_DIR + "living_rug_red_orange.png", Vector2(224, 152), -4)
	add_child(living_rug)

	# South Front Door Welcome Mat
	var welcome_mat := _make_prop_sprite("FrontDoorWelcomeMat", PROPS_1F_DIR + "welcome_mat.png", Vector2(192, 198), -4)
	add_child(welcome_mat)

	# North Wall Decor (z_index = -3, flush on timber wainscoting above furniture)
	# Kitchen overhead spice/jar shelf with hanging utensils
	var spice_shelf := _make_prop_sprite("OverheadSpiceShelf", PROPS_1F_DIR + "spice_utensil_shelf.png", Vector2(102, 46), -3)
	add_child(spice_shelf)

	# Framed KINDLE ISLES region map above the living-room transition
	var map_sp := _make_prop_sprite("KindleIslesWallMap", PROPS_2F_DIR + "map_kindle_isles.png", Vector2(160, 42), -3)
	add_child(map_sp)

	# Multi-paned center back window with red-and-cream checkered curtains (swaps Day/Dusk/Night!)
	_window_sprite = _make_prop_sprite("CenterCheckeredWindow", PROPS_1F_DIR + "window_checkered_day.png", Vector2(213, 42), -3)
	add_child(_window_sprite)

	# Framed botanical/landscape wall art along the right wainscoting strip
	var wall_art_north := _make_prop_sprite("RightWainscotingWallArt", PROPS_1F_DIR + "right_wall_art.png", Vector2(286, 44), -3)
	add_child(wall_art_north)

	# Framed ancient castle painting directly above the timber staircase leading to 2F
	var castle_sp := _make_prop_sprite("AncientCastlePainting", PROPS_2F_DIR + "painting_castle.png", Vector2(322, 42), -3)
	add_child(castle_sp)

	# Main Y-Sorted Entity & Furniture Container (strict y_sort_enabled = true!)
	ysort_entities = get_node_or_null("YSortEntities") as Node2D
	if ysort_entities == null:
		ysort_entities = Node2D.new()
		ysort_entities.name = "YSortEntities"
		add_child(ysort_entities)
	ysort_entities.y_sort_enabled = true
	ysort_entities.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ysort_entities.z_index = 0

	# --- LEFT KITCHEN ZONE ---
	# 1. Retro cream refrigerator (back-left corner)
	ysort_entities.add_child(_make_prop_sprite("RetroFridgeSprite", PROPS_1F_DIR + "retro_fridge.png", Vector2(48, 92), 0, Vector2(0, -18)))

	# 2. Brick-and-wood stove & counter with simmering cooking pot + Pokéball on counter
	ysort_entities.add_child(_make_prop_sprite("KitchenStoveCounterSprite", PROPS_1F_DIR + "kitchen_stove_counter.png", Vector2(98, 92), 0, Vector2(0, -16)))

	# 3. Animated 2D cooking steam rising gently from the simmering pot!
	_cooking_steam = CPUParticles2D.new()
	_cooking_steam.name = "CookingSteam2D"
	_cooking_steam.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cooking_steam.position = Vector2(82.0, 58.0)
	_cooking_steam.z_index = 6
	_cooking_steam.amount = 14
	_cooking_steam.lifetime = 1.65
	_cooking_steam.preprocess = 0.8
	_cooking_steam.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_cooking_steam.emission_rect_extents = Vector2(5.0, 1.5)
	_cooking_steam.direction = Vector2(0.0, -1.0)
	_cooking_steam.spread = 18.0
	_cooking_steam.gravity = Vector2(1.5, -6.0)
	_cooking_steam.initial_velocity_min = 6.0
	_cooking_steam.initial_velocity_max = 12.0
	_cooking_steam.scale_amount_min = 1.6
	_cooking_steam.scale_amount_max = 3.0
	_cooking_steam.color = Color(0.98, 0.96, 0.90, 0.48)
	add_child(_cooking_steam)

	# 4. Oak wooden dining table with 4 chairs & dishes
	ysort_entities.add_child(_make_prop_sprite("DiningTableSetSprite", PROPS_1F_DIR + "dining_table_set.png", Vector2(88, 150), 0, Vector2(0, -6)))

	# 5. Potted flowering plant (front-left kitchen corner)
	ysort_entities.add_child(_make_prop_sprite("PottedFlowersSprite", PROPS_1F_DIR + "potted_flowers.png", Vector2(46, 194), 0, Vector2(0, -12)))

	# --- BACK WALL & RIGHT STAIRS ---
	# 6. Retro CRT television on a low wooden stand
	ysort_entities.add_child(_make_prop_sprite("CRTTVStandSprite", PROPS_2F_DIR + "crt_tv_stand.png", Vector2(172, 92), 0, Vector2(0, -16)))

	# 7. Potted prehistoric fern beneath the center window
	ysort_entities.add_child(_make_prop_sprite("PottedFernNorthSprite", PROPS_2F_DIR + "potted_fern.png", Vector2(213, 94), 0, Vector2(0, -14)))

	# 8. Tall bookshelf packed with colorful books (cleanly clears checkered window sill!)
	ysort_entities.add_child(_make_prop_sprite("TallBookshelfSprite", PROPS_1F_DIR + "bookshelf_tall.png", Vector2(261, 92), 0, Vector2(0, -24)))

	# 9. Timber staircase leading up to 2F
	ysort_entities.add_child(_make_prop_sprite("TimberStairsUpSprite", PROPS_1F_DIR + "timber_stairs_up.png", Vector2(320, 110), -2, Vector2(0, -10)))

	# --- CENTER LIVING AREA & RIGHT NOOK ---
	# 10. Low wooden coffee table (positioned cleanly below central QA walkway)
	ysort_entities.add_child(_make_prop_sprite("CoffeeTableSprite", PROPS_1F_DIR + "coffee_table.png", Vector2(246, 164), 0, Vector2(0, -4)))

	# 11. Plush dark-red sofa facing north toward the coffee table & CRT TV
	ysort_entities.add_child(_make_prop_sprite("PlushRedSofaSprite", PROPS_1F_DIR + "plush_red_sofa.png", Vector2(246, 186), 0, Vector2(0, -6)))

	# 12. Cozy green cushioned armchair (right side)
	ysort_entities.add_child(_make_prop_sprite("GreenArmchairSprite", PROPS_1F_DIR + "green_armchair.png", Vector2(304, 166), 0, Vector2(0, -8)))

	# 13. Standing floor lamp with warm glowing shade (right corner beside armchair)
	ysort_entities.add_child(_make_prop_sprite("StandingFloorLampSprite", PROPS_1F_DIR + "standing_floor_lamp.png", Vector2(336, 168), 0, Vector2(0, -18)))

	# 14. Second lush potted fern flanking the lower-right living area
	ysort_entities.add_child(_make_prop_sprite("PottedFernSouthSprite", PROPS_2F_DIR + "potted_fern.png", Vector2(294, 194), 0, Vector2(0, -14)))

	# 15. Entry foyer coat rack & umbrella crock beside the front door
	ysort_entities.add_child(_make_prop_sprite("EntryCoatRackSprite", PROPS_1F_DIR + "coat_rack.png", Vector2(154, 192), 0, Vector2(0, -14)))


func _make_prop_sprite(node_name: String, full_path: String, world_pos: Vector2, z_ord: int = 0, visual_offset: Vector2 = Vector2.ZERO) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.name = node_name
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.position = world_pos.round()
	sp.offset = visual_offset.round()
	sp.z_index = z_ord
	if ResourceLoader.exists(full_path):
		sp.texture = load(full_path) as Texture2D
	return sp


func _build_room_colliders_and_entities() -> void:
	var bounds := StaticBody2D.new()
	bounds.name = "RoomWalls"
	add_child(bounds)
	# Room perimeter walls matching TileMapLayer interior (walkable floor: X = 34..348, Y = 82..204)
	_add_wall_rect(bounds, Rect2(16.0, 16.0, 352.0, 66.0))   # North timber wall
	_add_wall_rect(bounds, Rect2(16.0, 206.0, 158.0, 22.0))  # South-left cutaway wall
	_add_wall_rect(bounds, Rect2(210.0, 206.0, 158.0, 22.0)) # South-right cutaway wall (doorway gap X=174..210)
	_add_wall_rect(bounds, Rect2(16.0, 16.0, 18.0, 210.0))   # West wall
	_add_wall_rect(bounds, Rect2(350.0, 16.0, 18.0, 210.0))  # East wall

	# Solid furniture colliders (integer-snapped footprints; keeps central X=188..230 walkway 100% open!)
	_add_wall_rect(bounds, Rect2(60.0, 134.0, 56.0, 28.0))   # Oak dining table + 4 chairs
	_add_wall_rect(bounds, Rect2(36.0, 184.0, 20.0, 16.0))   # Front-left potted flowering plant
	_add_wall_rect(bounds, Rect2(205.0, 82.0, 22.0, 18.0))   # Center-north potted fern
	_add_wall_rect(bounds, Rect2(292.0, 118.0, 56.0, 10.0))  # Timber staircase lower balustrade rail
	_add_wall_rect(bounds, Rect2(232.0, 156.0, 28.0, 12.0))  # Low wooden coffee table
	_add_wall_rect(bounds, Rect2(224.0, 176.0, 44.0, 16.0))  # Plush dark-red sofa
	_add_wall_rect(bounds, Rect2(292.0, 154.0, 24.0, 18.0))  # Cozy green cushioned armchair
	_add_wall_rect(bounds, Rect2(328.0, 158.0, 16.0, 14.0))  # Standing floor lamp
	_add_wall_rect(bounds, Rect2(283.0, 184.0, 22.0, 16.0))  # Lower-right potted fern

	# Mom / Guardian NPC standing warmly on the left edge of the red-orange rug
	var mom := _MomInteractable.new()
	mom.name = "MomNPC"
	mom.position = Vector2(162.0, 146.0)
	mom.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mom.on_interact_cb = _on_talk_to_mom
	var mcol := CollisionShape2D.new()
	var msh := RectangleShape2D.new()
	msh.size = Vector2(14.0, 12.0)
	mcol.shape = msh
	mom.add_child(mcol)

	# Grounded elliptical contact shadow under Mom (aligned cleanly to shoes)
	mom.add_child(_make_contact_shadow("MomContactShadow", Vector2(0.0, 2.0), 7.5, 3.0))

	mom_sprite = BW2CharacterSprite.new()
	mom_sprite.name = "MomCharacterSprite"
	mom_sprite.target_height_px = 28.0
	mom_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mom.add_child(mom_sprite)
	mom_sprite.set_character_role("mom")
	mom_sprite.set_facing_dir(Vector2.RIGHT)
	ysort_entities.add_child(mom)
	mom_npc = mom

	# Strictly ONE House Partner Creature (amber-shelled Sapshell tortoise) lounging on the rug
	# directly between Mom (162, 146) and the protagonist's living-room spot (210, 146)!
	house_partner = AmbientTownCreature.new()
	house_partner.name = "HousePartnerCreature"
	house_partner.species_id = "sapshell"
	house_partner.display_name = "Family Sapshell"
	house_partner.behavior = "lounge"
	house_partner.sprite_height_m = 0.86
	house_partner.position = Vector2(180.0, 146.0)
	house_partner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	house_partner.flavor_lines = PackedStringArray([
		"Mom's trusty Sapshell curls up warmly on the woven living-room rug and lets out a cozy chirrup!",
		"Sapshell's golden amber shell smells faintly of sweet berry stew from the kitchen stove.",
	])
	ysort_entities.add_child(house_partner)

	# Everyday Interactive Household Props (preserving exact canonical node names for story & QA!)
	var fridge := FlavorPropInteractable.new()
	fridge.name = "KitchenFridge"
	fridge.prop_kind = "fridge"
	fridge.speaker_title = "PANTRY FRIDGE"
	fridge.position = Vector2(48.0, 88.0)
	fridge.collider_size = Vector2(26.0, 20.0)
	fridge.pixel_font = pixel_font
	add_child(fridge)

	var stove_pot := FlavorPropInteractable.new()
	stove_pot.name = "KitchenStovePot"
	stove_pot.prop_kind = "stove_pot"
	stove_pot.speaker_title = "SIMMERING HEARTH POT"
	stove_pot.position = Vector2(98.0, 88.0)
	stove_pot.collider_size = Vector2(64.0, 20.0)
	stove_pot.pixel_font = pixel_font
	add_child(stove_pot)

	var map_poster := FlavorPropInteractable.new()
	map_poster.name = "LivingRoomMesozoicMap"
	map_poster.prop_kind = "poster"
	map_poster.speaker_title = "KINDLE ISLES REGIONAL MAP"
	map_poster.custom_lines = PackedStringArray([
		"A framed hand-inked chart tracing Basalt Haven, Route 1's Cycad Trail, Sparkcrag City, and the towering Epoch Citadel.",
	])
	map_poster.position = Vector2(146.0, 86.0)
	map_poster.collider_size = Vector2(16.0, 16.0)
	map_poster.pixel_font = pixel_font
	add_child(map_poster)

	var lr_tv := FlavorPropInteractable.new()
	lr_tv.name = "LivingRoomTV"
	lr_tv.prop_kind = "tv"
	lr_tv.speaker_title = "KINDLE ISLES TV"
	lr_tv.position = Vector2(174.0, 88.0)
	lr_tv.collider_size = Vector2(38.0, 20.0)
	lr_tv.pixel_font = pixel_font
	add_child(lr_tv)

	var lr_bookshelf := FlavorPropInteractable.new()
	lr_bookshelf.name = "LivingRoomBookshelf"
	lr_bookshelf.prop_kind = "bookshelf"
	lr_bookshelf.speaker_title = "FAMILY BOOKSHELF"
	lr_bookshelf.position = Vector2(261.0, 88.0)
	lr_bookshelf.collider_size = Vector2(36.0, 20.0)
	lr_bookshelf.pixel_font = pixel_font
	add_child(lr_bookshelf)

	var foyer_rack := FlavorPropInteractable.new()
	foyer_rack.name = "EntryFoyerCoatRack"
	foyer_rack.prop_kind = "coat_rack"
	foyer_rack.speaker_title = "ENTRY FOYER"
	foyer_rack.position = Vector2(154.0, 190.0)
	foyer_rack.collider_size = Vector2(20.0, 16.0)
	foyer_rack.pixel_font = pixel_font
	add_child(foyer_rack)


func _make_contact_shadow(node_name: String, offset_pos: Vector2, rx: float, ry: float) -> Polygon2D:
	var sh := Polygon2D.new()
	sh.name = node_name
	sh.z_index = -1
	sh.position = offset_pos.round()
	sh.color = Color(0.05, 0.03, 0.06, 0.38)
	var pts := PackedVector2Array()
	for i in range(12):
		var a := float(i) * TAU / 12.0
		pts.append(Vector2(roundf(cos(a) * rx), roundf(sin(a) * ry)))
	sh.polygon = pts
	return sh


func _add_wall_rect(body: StaticBody2D, rect_r: Rect2) -> void:
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = rect_r.size
	col.shape = sh
	col.position = (rect_r.position + rect_r.size * 0.5).round()
	body.add_child(col)


func _build_warps() -> void:
	var stairs_up := OverworldWarp.new()
	stairs_up.name = "StairsUpTo2F"
	stairs_up.position = Vector2(320.0, 100.0)
	stairs_up.target_scene_path = STAIRS_UP_SCENE
	stairs_up.target_spawn_id = STAIRS_UP_SPAWN
	stairs_up.target_habitat_id = "basalt_haven"
	var ucol := CollisionShape2D.new()
	var ush := RectangleShape2D.new()
	ush.size = Vector2(44.0, 28.0)
	ucol.shape = ush
	stairs_up.add_child(ucol)
	add_child(stairs_up)

	var front_door := OverworldWarp.new()
	front_door.name = "FrontDoorToBasaltHaven"
	front_door.position = Vector2(192.0, 204.0)
	front_door.target_scene_path = FRONT_DOOR_SCENE
	front_door.target_spawn_id = FRONT_DOOR_SPAWN
	front_door.target_habitat_id = "basalt_haven"
	var dcol := CollisionShape2D.new()
	var dsh := RectangleShape2D.new()
	dsh.size = Vector2(42.0, 16.0)
	dcol.shape = dsh
	front_door.add_child(dcol)
	add_child(front_door)


func _setup_player_and_camera() -> void:
	var spawns := Node2D.new()
	spawns.name = "SpawnMarkers"
	add_child(spawns)

	# Landing on the living-room rug facing Mom & Sapshell (seamless when descending from 2F)
	var from_bed := Marker2D.new()
	from_bed.name = "FromBedroomStairs"
	from_bed.position = Vector2(208.0, 146.0)
	spawns.add_child(from_bed)

	var from_front := Marker2D.new()
	from_front.name = "EntrySpawn"
	from_front.position = Vector2(192.0, 178.0)
	spawns.add_child(from_front)

	player = OverworldPlayer.new()
	player.name = "OverworldPlayer"
	player.position = from_bed.position
	player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(12.0, 10.0)
	col.shape = sh
	player.add_child(col)
	player.add_child(_make_contact_shadow("PlayerContactShadow", Vector2(0.0, 4.0), 7.0, 3.0))
	ysort_entities.add_child(player)

	var cam := Camera2D.new()
	cam.name = "InteriorCamera"
	cam.position = Vector2(192.0, 120.0)
	cam.position_smoothing_enabled = false
	cam.enabled = true
	add_child(cam)
	cam.make_current()


func _build_lighting_and_atmosphere() -> void:
	# 1. Warm indoor CanvasModulate tint (synced with TimeOfDayManager, matching 2F Bedroom!)
	_ambient_tint = get_node_or_null("IndoorAmbientTint") as CanvasModulate
	if _ambient_tint == null:
		_ambient_tint = CanvasModulate.new()
		_ambient_tint.name = "IndoorAmbientTint"
		add_child(_ambient_tint)
	_ambient_tint.color = Color("#FBF5EB")

	# 2. Soft golden PointLight2D glows on Standing Floor Lamp, Cooking Stove Fire, CRT TV & Window
	_floor_lamp_light = _make_point_light("FloorLampLight", Vector2(336.0, 144.0), Color("#FFC45E"), 0.68, 1.35)
	add_child(_floor_lamp_light)

	_stove_fire_light = _make_point_light("StoveFireLight", Vector2(84.0, 84.0), Color("#FF943C"), 0.62, 1.15)
	add_child(_stove_fire_light)

	_tv_light = _make_point_light("TVScreenLight", Vector2(172.0, 82.0), Color("#6CE4FF"), 0.44, 0.92)
	add_child(_tv_light)

	_window_light = _make_point_light("WindowSunLight", Vector2(213.0, 82.0), Color("#FFE496"), 0.64, 1.65)
	add_child(_window_light)

	# 3. Subtle Volumetric Sunlight Beam streaming diagonally through the center back checkered window
	var beam_mat := CanvasItemMaterial.new()
	beam_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	beam_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	_window_sunbeam = Polygon2D.new()
	_window_sunbeam.name = "WindowSunlightBeam"
	_window_sunbeam.z_index = 12
	_window_sunbeam.material = beam_mat
	_window_sunbeam.polygon = PackedVector2Array([
		Vector2(191, 56),
		Vector2(235, 56),
		Vector2(263, 174),
		Vector2(177, 174),
	])
	_window_sunbeam.vertex_colors = PackedColorArray([
		Color(1.0, 0.91, 0.60, 0.22),
		Color(1.0, 0.91, 0.60, 0.20),
		Color(1.0, 0.88, 0.56, 0.0),
		Color(1.0, 0.88, 0.56, 0.0),
	])
	add_child(_window_sunbeam)

	_window_sunbeam_core = Polygon2D.new()
	_window_sunbeam_core.name = "WindowSunlightBeamCore"
	_window_sunbeam_core.z_index = 12
	_window_sunbeam_core.material = beam_mat
	_window_sunbeam_core.polygon = PackedVector2Array([
		Vector2(201, 58),
		Vector2(225, 58),
		Vector2(245, 150),
		Vector2(191, 150),
	])
	_window_sunbeam_core.vertex_colors = PackedColorArray([
		Color(1.0, 0.96, 0.78, 0.15),
		Color(1.0, 0.96, 0.78, 0.14),
		Color(1.0, 0.94, 0.74, 0.0),
		Color(1.0, 0.94, 0.74, 0.0),
	])
	add_child(_window_sunbeam_core)

	# Gentle golden sunlit dust motes drifting inside the center window beam
	_sun_motes = CPUParticles2D.new()
	_sun_motes.name = "SunDustMotes"
	_sun_motes.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sun_motes.position = Vector2(222.0, 108.0)
	_sun_motes.z_index = 14
	_sun_motes.amount = 14
	_sun_motes.lifetime = 3.4
	_sun_motes.preprocess = 1.2
	_sun_motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_sun_motes.emission_rect_extents = Vector2(28.0, 26.0)
	_sun_motes.gravity = Vector2(2.0, 3.0)
	_sun_motes.initial_velocity_min = 1.5
	_sun_motes.initial_velocity_max = 4.5
	_sun_motes.scale_amount_min = 1.0
	_sun_motes.scale_amount_max = 1.5
	_sun_motes.color = Color(1.0, 0.94, 0.68, 0.52)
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


func _apply_time_of_day_lighting(smooth_crossfade: bool = true) -> void:
	var phase := _resolve_lighting_phase()
	_active_phase = phase

	var target_tint := Color("#FBF5EB")
	var win_file := "window_checkered_day.png"
	var win_col := Color("#FFE496")
	var win_energy := 0.62
	var lamp_energy := 0.64
	var stove_energy := 0.58
	var tv_energy := 0.42
	var beam_top := Color(1.0, 0.91, 0.60, 0.22)
	var beam_core := Color(1.0, 0.96, 0.78, 0.15)
	var mote_col := Color(1.0, 0.94, 0.68, 0.52)

	match phase:
		"morning":
			target_tint = Color("#FFF4DE")
			win_file = "window_checkered_day.png"
			win_col = Color("#FFE48E")
			win_energy = 0.72
			lamp_energy = 0.56
			stove_energy = 0.62
			tv_energy = 0.40
			beam_top = Color(1.0, 0.91, 0.58, 0.26)
			beam_core = Color(1.0, 0.97, 0.80, 0.17)
			mote_col = Color(1.0, 0.95, 0.68, 0.58)
		"day":
			target_tint = Color("#FBF5EB")
			win_file = "window_checkered_day.png"
			win_col = Color("#FFE8A6")
			win_energy = 0.62
			lamp_energy = 0.54
			stove_energy = 0.56
			tv_energy = 0.40
			beam_top = Color(1.0, 0.93, 0.68, 0.22)
			beam_core = Color(1.0, 0.98, 0.84, 0.14)
			mote_col = Color(1.0, 0.96, 0.76, 0.48)
		"dusk":
			target_tint = Color("#ECCBA8")
			win_file = "window_checkered_dusk.png"
			win_col = Color("#FFA858")
			win_energy = 0.68
			lamp_energy = 0.92
			stove_energy = 0.84
			tv_energy = 0.60
			beam_top = Color(1.0, 0.66, 0.34, 0.24)
			beam_core = Color(1.0, 0.82, 0.52, 0.15)
			mote_col = Color(1.0, 0.78, 0.48, 0.52)
		"night":
			target_tint = Color("#6C7AA8")
			win_file = "window_checkered_night.png"
			win_col = Color("#7CA6FF")
			win_energy = 0.50
			lamp_energy = 1.32
			stove_energy = 1.18
			tv_energy = 0.86
			beam_top = Color(0.54, 0.72, 1.0, 0.16)
			beam_core = Color(0.76, 0.88, 1.0, 0.10)
			mote_col = Color(0.74, 0.86, 1.0, 0.34)

	if is_instance_valid(_window_sprite) and ResourceLoader.exists(PROPS_1F_DIR + win_file):
		_window_sprite.texture = load(PROPS_1F_DIR + win_file) as Texture2D

	if is_instance_valid(_window_sunbeam):
		_window_sunbeam.vertex_colors = PackedColorArray([
			beam_top,
			Color(beam_top.r, beam_top.g, beam_top.b, beam_top.a * 0.86),
			Color(beam_top.r, beam_top.g, beam_top.b, 0.0),
			Color(beam_top.r, beam_top.g, beam_top.b, 0.0),
		])
	if is_instance_valid(_window_sunbeam_core):
		_window_sunbeam_core.vertex_colors = PackedColorArray([
			beam_core,
			Color(beam_core.r, beam_core.g, beam_core.b, beam_core.a * 0.86),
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
		if is_instance_valid(_floor_lamp_light):
			_lighting_tween.tween_property(_floor_lamp_light, "energy", lamp_energy, 0.55)
		if is_instance_valid(_stove_fire_light):
			_lighting_tween.tween_property(_stove_fire_light, "energy", stove_energy, 0.55)
		if is_instance_valid(_tv_light):
			_lighting_tween.tween_property(_tv_light, "energy", tv_energy, 0.55)
	else:
		if is_instance_valid(_ambient_tint):
			_ambient_tint.color = target_tint
		if is_instance_valid(_window_light):
			_window_light.color = win_col
			_window_light.energy = win_energy
		if is_instance_valid(_floor_lamp_light):
			_floor_lamp_light.energy = lamp_energy
		if is_instance_valid(_stove_fire_light):
			_stove_fire_light.energy = stove_energy
		if is_instance_valid(_tv_light):
			_tv_light.energy = tv_energy

	ambient_phase_updated.emit(phase)


func _process(delta: float) -> void:
	_anim_t += delta
	# Cozy living hearth flicker + subtle CRT screen glow shimmer
	if is_instance_valid(_stove_fire_light):
		var base_stove := 1.18 if _active_phase == "night" else (0.84 if _active_phase == "dusk" else 0.58)
		_stove_fire_light.energy = base_stove + sin(_anim_t * 8.2) * 0.05 + sin(_anim_t * 13.7) * 0.03
	if is_instance_valid(_tv_light):
		var base_tv := 0.86 if _active_phase == "night" else (0.60 if _active_phase == "dusk" else 0.40)
		_tv_light.energy = base_tv + sin(_anim_t * 6.4) * 0.04


func _setup_hud_and_pause_menu() -> void:
	var hud := CanvasLayer.new()
	hud.name = "HouseF1HUD"
	hud.layer = 40
	add_child(hud)
	_hud_layer = hud

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hud.add_child(root)

	var p_name := GameState.trainer_name.to_upper() if GameState != null and not GameState.trainer_name.is_empty() else "AURORA"
	var ribbon := ZoneBannerRibbon.new()
	ribbon.name = "ZoneLocationRibbon"
	root.add_child(ribbon)
	ribbon.setup_banner("%s'S HOUSE" % p_name, "1F LIVING ROOM", ZoneBannerRibbon.DEFAULT_ACCENT, true)

	_hint_bar = ZoneBannerRibbon.create_control_hint_bar(
		BOTTOM_HINT_TEXT,
		player,
		ZoneBannerRibbon.DEFAULT_ACCENT
	)
	_hint_bar.name = "HouseF1ControlHintBar"
	root.add_child(_hint_bar)

	pause_menu = OverworldPauseMenu.new()
	pause_menu.name = "OverworldPauseMenu"
	add_child(pause_menu)


func _run_first_time_mom_intro() -> void:
	if is_instance_valid(mom_sprite) and is_instance_valid(player):
		mom_sprite.set_facing_dir(mom_npc.global_position.direction_to(player.global_position))
	var p_name := GameState.trainer_name if GameState != null and not GameState.trainer_name.is_empty() else "Scout"
	var lines := StoryDirector.get_mom_intro_lines(p_name)
	_show_dialogue("MOM", lines, func() -> void:
		if GameState != null:
			GameState.set_flag("mom_intro_seen", true, false)
			GameState.set_flag("has_running_shoes", true, false)
			GameState.set_flag(GameState.StoryFlags.ACT1_MOM_GEAR_GIVEN, true, false)
			if auto_save_on_mom_intro:
				GameState.save_game()
		if AudioManager != null:
			AudioManager.play_jingle("item_get")
		mom_intro_completed.emit()
	, "mom")


func _on_talk_to_mom() -> void:
	if is_instance_valid(mom_sprite) and is_instance_valid(player):
		mom_sprite.set_facing_dir(mom_npc.global_position.direction_to(player.global_position))
	if GameState != null and not bool(GameState.get_flag("mom_intro_seen", false)):
		_run_first_time_mom_intro()
		return
	if GameState != null and not GameState.party.is_empty():
		GameState.heal_full_party(false)
		if AudioManager != null:
			AudioManager.play_jingle("heal_jingle")
		_show_dialogue("MOM", PackedStringArray([
			"Welcome home! Let me fix a quick meal for you and your team...",
			"All healed up and energized! Good luck with the Apex Trials!",
		]), Callable(), "mom")
	else:
		_show_dialogue("MOM", PackedStringArray([
			"Professor Von Valencius's Lab is just north of our house in Basalt Haven. Go claim your first partner!",
		]), Callable(), "mom")


func _show_dialogue(speaker: String, lines: PackedStringArray, on_done: Callable = Callable(), portrait_id: String = "") -> void:
	if lines.is_empty():
		return
	if not is_instance_valid(dialogue_box):
		dialogue_box = HD2DDialogueBox.instantiate_in(self, pixel_font)
	# Keep the location banner unobscured while letting MesozoicUIStyle cleanly hide/restore the bottom exploration HUD bar
	dialogue_box.open_dialogue(speaker, lines, on_done, null, portrait_id, player, null)


class _MomInteractable extends StaticBody2D:
	var on_interact_cb: Callable = Callable()

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")

	func interact(_player: OverworldPlayer = null) -> void:
		if on_interact_cb.is_valid():
			on_interact_cb.call()
