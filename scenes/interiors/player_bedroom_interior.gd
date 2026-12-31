class_name PlayerBedroomInterior
extends Node2D

## True 3D HD-2D Diorama Protagonist's 2F Bedroom
## (res://scenes/interior/player_house_2f.tscn & res://scenes/interiors/player_bedroom_interior.tscn).
## Matches Professor von Valencius's Lab, Player's House 1F, and Basalt Haven using
## HD2DInteriorStage ("bedroom") with crisp TEXTURE_FILTER_NEAREST pixel-art textures:
##   - Softened honey-oak floor planks & iconic center Amber-Orb / Pokéball rug
##   - Study desk with retro Paleo-PC, brass amber desk lamp, Pokéball & Paleo-Switch console
##   - Packed bookshelf with Starter Dino Plushies shelf, framed Kindle Isles map & castle poster
##   - Retro CRT TV, golden-hour curtained window with volumetric sunbeam & dust motes
##   - Cozy quilted bed paired with RestBedDialog + FadeTransition + live Time-of-Day 3D lighting
##   - Wooden staircase descending cleanly to 1F Living Room.

signal bedroom_ready
signal interactable_used(prop_id: String)
signal ambient_phase_updated(phase_name: String)

const STAIRS_TARGET_SCENE: String = "res://scenes/interiors/player_house_f1_interior.tscn"
const STAIRS_TARGET_SPAWN: String = "FromBedroomStairs"
const BOTTOM_HINT_TEXT: String = "[WASD] Move · [E] Interact · [STAIRS ->] 1F · [ESC] Menu"

@export var pixel_font: Font

var player: OverworldPlayer = null
var pause_menu: OverworldPauseMenu = null
var ysort_entities: Node2D = null
var hd2d_stage: HD2DInteriorStage = null

var _ambient_tint: CanvasModulate = null
var _active_phase: String = ""
var _dialogue_box: HD2DDialogueBox = null
var _hud_layer: CanvasLayer = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("overworld_zones"):
		add_to_group("overworld_zones")
	if not is_in_group("building_interiors"):
		add_to_group("building_interiors")
	if GameState != null and GameState.is_riding_bicycle:
		GameState.set_riding_bicycle(false)

	_hide_legacy_2d_tilemaps()
	_build_room_colliders_and_interactables()
	_build_stairs_warp()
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


func _hide_legacy_2d_tilemaps() -> void:
	for n_name in ["FloorTileMap", "WallTileMap", "IndoorAmbientTint"]:
		var nd := get_node_or_null(n_name)
		if nd is CanvasItem:
			(nd as CanvasItem).visible = false
	_ambient_tint = get_node_or_null("IndoorAmbientTint") as CanvasModulate


func _build_room_colliders_and_interactables() -> void:
	var bounds := StaticBody2D.new()
	bounds.name = "RoomWalls"
	add_child(bounds)

	# Perimeter walls & furniture colliders aligned 1:1 with HD2DInteriorStage._build_bedroom_2f_diorama()
	# (ORIGIN_2D = (192, 144), inner walkable box X = 80..304, Y = 102..184)
	_add_wall_rect(bounds, Rect2(64.0, 40.0, 256.0, 62.0))   # North wall + upper furniture
	_add_wall_rect(bounds, Rect2(64.0, 184.0, 256.0, 16.0))  # South wall
	_add_wall_rect(bounds, Rect2(62.0, 40.0, 18.0, 160.0))   # West wall
	_add_wall_rect(bounds, Rect2(304.0, 40.0, 18.0, 160.0))  # East wall
	# Staircase lower banister rail (aligned to 3D banister at z=+0.26 -> y=152; keeps full stair entry open!)
	_add_wall_rect(bounds, Rect2(254.0, 148.0, 52.0, 12.0))
	# Bedside nightstand & lamp (3D (-3.55, 0.02) -> 2D (78.4, 144.6))
	_add_wall_rect(bounds, Rect2(70.0, 136.0, 19.0, 19.0))
	# Bottom-right potted prehistoric fern & amber fossil display stand (3D (2.38,1.48) & (3.30,1.35))
	_add_wall_rect(bounds, Rect2(258.0, 174.0, 20.0, 16.0))
	_add_wall_rect(bounds, Rect2(280.0, 170.0, 28.0, 18.0))

	# 1. Study Desk — Retro CRT Paleo-PC (welcome Potion first, then live Pokemon PC Storage once starter obtained!)
	_add_interact_prop("pc_desk", Rect2(80.0, 94.0, 32.0, 18.0), func() -> void:
		if GameState != null and not bool(GameState.get_flag("bedroom_pc_potion_claimed", false)):
			GameState.set_flag("bedroom_pc_potion_claimed", true, false)
			GameState.collect_pickup("bedroom_pc_potion", "potion", 1, false)
			if AudioManager != null:
				AudioManager.play_jingle("item_get")
			var lines := PackedStringArray([
				"Checked your personal Paleo-PC... There's a welcome supply drop!",
				"Withdrew 1x POTION from PC Storage! (Tip: Press [M] outdoors for the World Map and [F2] for 2x Speed.)",
			])
			_show_dialogue("STUDY DESK · PALEO-PC", lines)
			interactable_used.emit("pc_desk")
		elif GameState != null and not GameState.party.is_empty():
			interactable_used.emit("pc_desk")
			var bed_pc := get_node_or_null("BedroomPCController") as AmberBoxTerminal
			if bed_pc == null:
				bed_pc = AmberBoxTerminal.new()
				bed_pc.name = "BedroomPCController"
				bed_pc.pixel_font = pixel_font
				add_child(bed_pc)
			bed_pc.interact(player)
		else:
			var lines := PackedStringArray([
				"Paleo-PC online! AmberBox storage links automatically once you receive your starter from Prof. von Valencius.",
			])
			_show_dialogue("STUDY DESK · PALEO-PC", lines)
			interactable_used.emit("pc_desk")
	)

	# 2. Handheld Paleo-Switch Console on right edge of desk
	var console_prop := FlavorPropInteractable.new()
	console_prop.name = "Prop_game_console"
	console_prop.prop_kind = "console"
	console_prop.position = Vector2(124.0, 103.0)
	console_prop.collider_size = Vector2(20.0, 18.0)
	console_prop.pixel_font = pixel_font
	console_prop.prop_inspected.connect(func(_k: String, _t: String) -> void: interactable_used.emit("game_console"))
	add_child(console_prop)

	# 3. Prehistoric Starter Plushies on top shelf of Bookshelf
	var plushies_prop := FlavorPropInteractable.new()
	plushies_prop.name = "Prop_dino_plushies"
	plushies_prop.prop_kind = "plushies"
	plushies_prop.speaker_title = "STARTER PLUSHIE SHELF"
	plushies_prop.position = Vector2(143.0, 103.0)
	plushies_prop.collider_size = Vector2(16.0, 18.0)
	plushies_prop.pixel_font = pixel_font
	plushies_prop.prop_inspected.connect(func(_k: String, _t: String) -> void: interactable_used.emit("dino_plushies"))
	add_child(plushies_prop)

	# 4. Bookshelf (colorful Mesozoic lore & tips)
	var bookshelf_prop := FlavorPropInteractable.new()
	bookshelf_prop.name = "Prop_bookshelf"
	bookshelf_prop.prop_kind = "bookshelf"
	bookshelf_prop.position = Vector2(161.0, 103.0)
	bookshelf_prop.collider_size = Vector2(18.0, 18.0)
	bookshelf_prop.pixel_font = pixel_font
	bookshelf_prop.prop_inspected.connect(func(_k: String, _t: String) -> void: interactable_used.emit("bookshelf"))
	add_child(bookshelf_prop)

	# 5. CRT Television on low wooden stand (story-dynamic Paleo-Net Breaking News!)
	var tv_prop := FlavorPropInteractable.new()
	tv_prop.name = "Prop_bedroom_tv"
	tv_prop.prop_kind = "tv"
	tv_prop.speaker_title = "PALEO-NET BREAKING NEWS"
	tv_prop.position = Vector2(189.0, 103.0)
	tv_prop.collider_size = Vector2(34.0, 18.0)
	tv_prop.pixel_font = pixel_font
	tv_prop.prop_inspected.connect(func(_k: String, _t: String) -> void: interactable_used.emit("bedroom_tv"))
	add_child(tv_prop)

	# 6. Wall Decor: Framed Epoch Citadel Poster & KINDLE ISLES Map
	var poster_prop := FlavorPropInteractable.new()
	poster_prop.name = "Prop_league_poster"
	poster_prop.prop_kind = "poster"
	poster_prop.speaker_title = "KINDLE ISLES MAP & EPOCH CITADEL POSTER"
	poster_prop.custom_lines = PackedStringArray([
		"A framed PB Ranked League skyline poster of the Epoch Citadel hangs beside your Kindle Isles regional map — someday you'll reach its summit.",
	])
	poster_prop.position = Vector2(225.0, 103.0)
	poster_prop.collider_size = Vector2(32.0, 18.0)
	poster_prop.pixel_font = pixel_font
	poster_prop.prop_inspected.connect(func(_k: String, _t: String) -> void: interactable_used.emit("league_poster"))
	add_child(poster_prop)

	# 7. Interactive Cozy Quilted Bed (bottom-left, aligned 1:1 with 3D bed at (-2.88, 1.05) -> 2D (100, 177))
	var bed := BedInteractable.new()
	bed.name = "Prop_player_bed"
	bed.bed_id = "player_bedroom_bed"
	bed.bed_title = "COZY BED"
	bed.position = Vector2(102.0, 172.0)
	bed.bed_size = Vector2(54.0, 36.0)
	bed.sleep_pos_offset = Vector2(0.0, -2.0)
	bed.wake_pos_offset = Vector2(46.0, -8.0) # Lands safely at (148, 164) right beside bed; facing LEFT detects cleanly!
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
	warp.position = Vector2(276.0, 126.0)
	warp.target_scene_path = STAIRS_TARGET_SCENE
	warp.target_spawn_id = STAIRS_TARGET_SPAWN
	warp.target_habitat_id = "basalt_haven"
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(40.0, 34.0)
	col.shape = sh
	warp.add_child(col)
	add_child(warp)


func _setup_player_and_camera() -> void:
	ysort_entities = get_node_or_null("YSortEntities") as Node2D
	if ysort_entities == null:
		ysort_entities = Node2D.new()
		ysort_entities.name = "YSortEntities"
		add_child(ysort_entities)
	ysort_entities.y_sort_enabled = true
	ysort_entities.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var spawns := Node2D.new()
	spawns.name = "SpawnMarkers"
	add_child(spawns)

	var wake_m := Marker2D.new()
	wake_m.name = "BedroomWakeSpawn"
	wake_m.position = Vector2(158.0, 148.0)
	spawns.add_child(wake_m)

	var stairs_m := Marker2D.new()
	stairs_m.name = "FromF1Stairs"
	stairs_m.position = Vector2(242.0, 126.0)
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
	ysort_entities.add_child(player)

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
	hd2d_stage = HD2DInteriorStage.new()
	hd2d_stage.name = "HD2DBedroomStage"
	add_child(hd2d_stage)
	hd2d_stage.setup_room("bedroom", player)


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
	if is_instance_valid(hd2d_stage):
		for ch in hd2d_stage.get_children():
			if ch is WorldEnvironment and (ch as WorldEnvironment).environment != null:
				return (ch as WorldEnvironment).environment.ambient_light_color
	return Color.WHITE


func _apply_time_of_day_lighting(smooth_crossfade: bool = true) -> void:
	var phase := _resolve_lighting_phase()
	_active_phase = phase
	if is_instance_valid(hd2d_stage):
		hd2d_stage.apply_time_of_day_phase(phase, smooth_crossfade)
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
