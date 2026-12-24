class_name PlayerHouseF1Interior
extends Node2D

## True 3D HD-2D Diorama Protagonist's 1F Living Room & Kitchen
## (res://scenes/interior/player_house_1f.tscn & res://scenes/interiors/player_house_f1_interior.tscn).
## Matches Professor Von Valencius's Lab, Basalt Haven, and all other Kindle Isles interiors
## using HD2DInteriorStage ("house_f1") with crisp TEXTURE_FILTER_NEAREST pixel-art surfaces:
##   - West Kitchen & Dining Nook: terracotta checkerboard floor, cream pantry fridge, simmering
##     brick hearth stew pot with 3D cooking steam, prep counter, oak dining set with 4 chairs.
##   - Center-East Living Area: softened honey-oak planks, woven crimson-amber rug, plush red sofa,
##     coffee table, reading armchair, standing woven-shade floor lamp, curtained sunset window
##     with volumetric sunlight shaft, Mom NPC, and strictly ONE companion tortoise (Sapshell).
##   - East Oak Staircase up to 2F Bedroom & South Welcome Mat exit to Basalt Haven.
##   - Unified Global HD2DDialogueBox (res://ui/dialogue_box.tscn) with Pokémon-style typewriter.

signal living_room_ready
signal mom_intro_completed
signal ambient_phase_updated(phase_name: String)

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
var hd2d_stage: HD2DInteriorStage = null

var _ambient_tint: CanvasModulate = null
var _hud_layer: CanvasLayer = null
var _hint_bar: Control = null
var _active_phase: String = ""


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("overworld_zones"):
		add_to_group("overworld_zones")
	if not is_in_group("building_interiors"):
		add_to_group("building_interiors")
	if GameState != null and GameState.is_riding_bicycle:
		GameState.set_riding_bicycle(false)

	_hide_legacy_2d_tilemaps()
	_build_room_colliders_and_entities()
	_build_warps()
	_setup_player_and_camera()
	_mount_hd2d_stage()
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


func _hide_legacy_2d_tilemaps() -> void:
	for n_name in ["FloorTileMap", "WallTileMap", "IndoorAmbientTint"]:
		var nd := get_node_or_null(n_name)
		if nd is CanvasItem:
			(nd as CanvasItem).visible = false
	_ambient_tint = get_node_or_null("IndoorAmbientTint") as CanvasModulate


func _build_room_colliders_and_entities() -> void:
	var bounds := StaticBody2D.new()
	bounds.name = "RoomWalls"
	add_child(bounds)

	# Perimeter walls & furniture colliders aligned 1:1 with HD2DInteriorStage._build_house_f1_diorama()
	# (ORIGIN_2D = (192, 144), PX_TO_M = 1/32 -> 9.4m x 5.8m room = X 42..342, Y 52..236; walkable X 68..316, Y 104..198)
	_add_wall_rect(bounds, Rect2(56.0, 36.0, 272.0, 68.0))   # North wall + kitchen counter + hearth + TV + bookshelf
	_add_wall_rect(bounds, Rect2(56.0, 198.0, 114.0, 16.0))  # South-left cutaway wall
	_add_wall_rect(bounds, Rect2(214.0, 198.0, 114.0, 16.0)) # South-right cutaway wall (doorway gap X=170..214)
	_add_wall_rect(bounds, Rect2(52.0, 36.0, 16.0, 176.0))   # West wall
	_add_wall_rect(bounds, Rect2(316.0, 36.0, 16.0, 176.0))  # East wall

	# Solid 3D furniture footprints (wide >=24px central walkway kept 100% open!)
	_add_wall_rect(bounds, Rect2(150.0, 96.0, 10.0, 22.0))   # Low oak half-wall divider between Kitchen & Living Room
	_add_wall_rect(bounds, Rect2(84.0, 134.0, 50.0, 34.0))   # Oak dining table + 4 chairs (3D (-2.60, 0.22))
	_add_wall_rect(bounds, Rect2(222.0, 145.0, 24.0, 14.0))  # Living room coffee table (3D (1.30, 0.26))
	_add_wall_rect(bounds, Rect2(214.0, 165.0, 40.0, 16.0))  # Plush crimson living room sofa (3D (1.30, 0.92))
	_add_wall_rect(bounds, Rect2(266.0, 147.0, 20.0, 16.0))  # Cozy reading armchair (3D (2.62, 0.34))
	_add_wall_rect(bounds, Rect2(106.0, 194.0, 18.0, 14.0))  # West foyer potted wildflower
	_add_wall_rect(bounds, Rect2(256.0, 194.0, 18.0, 14.0))  # East foyer potted fern

	ysort_entities = get_node_or_null("YSortEntities") as Node2D
	if ysort_entities == null:
		ysort_entities = Node2D.new()
		ysort_entities.name = "YSortEntities"
		add_child(ysort_entities)
	ysort_entities.y_sort_enabled = true
	ysort_entities.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	# Mom / Guardian NPC standing warmly between Kitchen & Living Room
	var mom := _MomInteractable.new()
	mom.name = "MomNPC"
	mom.position = Vector2(156.0, 146.0)
	mom.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mom.on_interact_cb = _on_talk_to_mom
	var mcol := CollisionShape2D.new()
	var msh := RectangleShape2D.new()
	msh.size = Vector2(14.0, 12.0)
	mcol.shape = msh
	mom.add_child(mcol)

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
	# directly between Mom (156, 146) and the protagonist (212, 146)!
	house_partner = AmbientTownCreature.new()
	house_partner.name = "HousePartnerCreature"
	house_partner.species_id = "sapshell"
	house_partner.display_name = "Family Sapshell"
	house_partner.behavior = "lounge"
	house_partner.sprite_height_m = 0.86
	house_partner.position = Vector2(182.0, 134.0)
	house_partner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	house_partner.flavor_lines = PackedStringArray([
		"Mom's trusty Sapshell curls up warmly beside the living-room rug and lets out a cozy chirrup!",
		"Sapshell's golden amber shell smells faintly of sweet berry stew from the kitchen hearth.",
	])
	ysort_entities.add_child(house_partner)

	# Everyday Interactive Household Props (1:1 aligned with HD2DInteriorStage 3D props!)
	var fridge := FlavorPropInteractable.new()
	fridge.name = "KitchenFridge"
	fridge.prop_kind = "fridge"
	fridge.speaker_title = "PANTRY FRIDGE"
	fridge.position = Vector2(78.0, 104.0)
	fridge.collider_size = Vector2(24.0, 16.0)
	fridge.pixel_font = pixel_font
	add_child(fridge)

	var stove_pot := FlavorPropInteractable.new()
	stove_pot.name = "KitchenStovePot"
	stove_pot.prop_kind = "stove_pot"
	stove_pot.speaker_title = "SIMMERING HEARTH POT"
	stove_pot.position = Vector2(108.0, 104.0)
	stove_pot.collider_size = Vector2(28.0, 16.0)
	stove_pot.pixel_font = pixel_font
	add_child(stove_pot)

	var map_poster := FlavorPropInteractable.new()
	map_poster.name = "LivingRoomMesozoicMap"
	map_poster.prop_kind = "poster"
	map_poster.speaker_title = "KINDLE ISLES REGIONAL MAP"
	map_poster.custom_lines = PackedStringArray([
		"A framed hand-inked chart tracing Basalt Haven, Route 1's Cycad Trail, Sparkcrag City, and the towering Epoch Citadel.",
	])
	map_poster.position = Vector2(174.0, 104.0)
	map_poster.collider_size = Vector2(28.0, 16.0)
	map_poster.pixel_font = pixel_font
	add_child(map_poster)

	var lr_tv := FlavorPropInteractable.new()
	lr_tv.name = "LivingRoomTV"
	lr_tv.prop_kind = "tv"
	lr_tv.speaker_title = "KINDLE ISLES TV"
	lr_tv.position = Vector2(210.0, 104.0)
	lr_tv.collider_size = Vector2(28.0, 16.0)
	lr_tv.pixel_font = pixel_font
	add_child(lr_tv)

	var lr_bookshelf := FlavorPropInteractable.new()
	lr_bookshelf.name = "LivingRoomBookshelf"
	lr_bookshelf.prop_kind = "bookshelf"
	lr_bookshelf.speaker_title = "FAMILY BOOKSHELF"
	lr_bookshelf.position = Vector2(252.0, 104.0)
	lr_bookshelf.collider_size = Vector2(28.0, 16.0)
	lr_bookshelf.pixel_font = pixel_font
	add_child(lr_bookshelf)

	var foyer_rack := FlavorPropInteractable.new()
	foyer_rack.name = "EntryFoyerCoatRack"
	foyer_rack.prop_kind = "coat_rack"
	foyer_rack.speaker_title = "ENTRY FOYER"
	foyer_rack.position = Vector2(154.0, 192.0)
	foyer_rack.collider_size = Vector2(22.0, 14.0)
	foyer_rack.pixel_font = pixel_font
	add_child(foyer_rack)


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
	stairs_up.position = Vector2(292.0, 114.0)
	stairs_up.target_scene_path = STAIRS_UP_SCENE
	stairs_up.target_spawn_id = STAIRS_UP_SPAWN
	stairs_up.target_habitat_id = "basalt_haven"
	var ucol := CollisionShape2D.new()
	var ush := RectangleShape2D.new()
	ush.size = Vector2(32.0, 22.0)
	ucol.shape = ush
	stairs_up.add_child(ucol)
	add_child(stairs_up)

	var front_door := OverworldWarp.new()
	front_door.name = "FrontDoorToBasaltHaven"
	front_door.position = Vector2(192.0, 196.0)
	front_door.target_scene_path = FRONT_DOOR_SCENE
	front_door.target_spawn_id = FRONT_DOOR_SPAWN
	front_door.target_habitat_id = "basalt_haven"
	var dcol := CollisionShape2D.new()
	var dsh := RectangleShape2D.new()
	dsh.size = Vector2(46.0, 22.0)
	dcol.shape = dsh
	front_door.add_child(dcol)
	add_child(front_door)


func _setup_player_and_camera() -> void:
	var spawns := Node2D.new()
	spawns.name = "SpawnMarkers"
	add_child(spawns)

	# Landing cleanly on the living-room rug facing Mom & Family Sapshell
	var from_bed := Marker2D.new()
	from_bed.name = "FromBedroomStairs"
	from_bed.position = Vector2(212.0, 138.0)
	spawns.add_child(from_bed)

	var from_front := Marker2D.new()
	from_front.name = "EntrySpawn"
	from_front.position = Vector2(192.0, 174.0)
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
	ysort_entities.add_child(player)
	player.set_facing(Vector2.LEFT)

	var cam := Camera2D.new()
	cam.name = "InteriorCamera"
	cam.position = Vector2(192.0, 120.0)
	cam.position_smoothing_enabled = false
	cam.enabled = true
	add_child(cam)
	cam.make_current()


func _mount_hd2d_stage() -> void:
	if is_instance_valid(player):
		player.modulate.a = 0.0
	if is_instance_valid(mom_npc):
		mom_npc.modulate.a = 0.0
	if is_instance_valid(house_partner):
		house_partner.modulate.a = 0.0
	hd2d_stage = HD2DInteriorStage.new()
	hd2d_stage.name = "HD2DHouseF1Stage"
	add_child(hd2d_stage)
	hd2d_stage.setup_room("house_f1", player, mom_npc, { "house_partner": house_partner })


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
	if is_instance_valid(hd2d_stage):
		hd2d_stage.apply_time_of_day_phase(phase, smooth_crossfade)
	ambient_phase_updated.emit(phase)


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
		if HUDToastManager != null and HUDToastManager.has_method("show_item_obtained"):
			HUDToastManager.show_item_obtained("running_shoes", 1, "received", false, "Running Shoes")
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
		if GameState.is_prime_sovereign or bool(GameState.get_flag("champion_defeated", false)):
			var p_name := GameState.trainer_name if not GameState.trainer_name.is_empty() else "Sweetheart"
			_show_dialogue("MOM", PackedStringArray([
				"Welcome home, Prime Sovereign %s! I saw your Hall of Epochs ceremony on the Paleo-Broadcast and nearly cried!" % p_name,
				"Sit down and let me cook up your team's favorite Triassic berry stew—all healed up! Prof. Von Valencius mentioned new islands and legends waiting whenever you're ready!",
			]), Callable(), "mom")
		else:
			_show_dialogue("MOM", PackedStringArray([
				"Welcome home! Let me fix a quick meal for you and your team...",
				"All healed up and energized! Good luck with the Apex Trials!",
			]), Callable(), "mom")
	else:
		if GameState != null and bool(GameState.get_flag(StoryFlags.ACT1_PROF_ROUTE1_HELP_REQUESTED, false)):
			_show_dialogue("MOM", PackedStringArray([
				"Oh my—Prof. Von Valencius is cornered by a wild Velorix on Route 1?! Hurry to his Lab just north of the plaza, pick a partner, and go help him!",
			]), Callable(), "mom")
		else:
			_show_dialogue("MOM", PackedStringArray([
				"Prof. Von Valencius headed out toward Route 1 north of Basalt Haven to check those tremors. Go find him and make sure he's alright!",
			]), Callable(), "mom")


func _show_dialogue(speaker: String, lines: PackedStringArray, on_done: Callable = Callable(), portrait_id: String = "") -> void:
	if lines.is_empty():
		return
	if not is_instance_valid(dialogue_box):
		dialogue_box = HD2DDialogueBox.instantiate_in(self, pixel_font)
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
