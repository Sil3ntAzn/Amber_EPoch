class_name PlayerHouseF1Interior
extends Node2D

## Gen 5 (Black 2 & White 2) Player's House 1F — Living Room & Kitchen
## (res://scenes/interiors/player_house_f1_interior.gd).
## Features Mom / Guardian NPC (4x4 Gen 5 walk sheet) who greets the player on first
## walk-down, hands over the Running Shoes & Paleo-Gear Rig, and points them to
## Professor Von Valencius's Lab. Front Door Warp exits cleanly onto Basalt Haven.

signal living_room_ready
signal mom_intro_completed

const ROOM_BG_PATH: String = "res://assets/interiors/player_house_f1_bg.png"
const STAIRS_UP_SCENE: String = "res://scenes/interiors/player_bedroom_interior.tscn"
const STAIRS_UP_SPAWN: String = "FromF1Stairs"
const FRONT_DOOR_SCENE: String = "res://scenes/overworld/basalt_haven.tscn"
const FRONT_DOOR_SPAWN: String = "FromPlayerHouse"

@export var pixel_font: Font
@export var auto_trigger_mom_intro: bool = true
@export var auto_save_on_mom_intro: bool = true

var player: OverworldPlayer = null
var mom_npc: StaticBody2D = null
var mom_sprite: BW2CharacterSprite = null
var house_partner: AmbientTownCreature = null
var pause_menu: OverworldPauseMenu = null
var hd2d_stage: HD2DInteriorStage = null

var _hud_layer: CanvasLayer = null
var _dlg_layer: CanvasLayer = null
var _dlg_speaker: Label = null
var _dlg_text: Label = null
var _dlg_portrait: TextureRect = null
var _dlg_active: bool = false
var _dlg_lines: PackedStringArray = PackedStringArray()
var _dlg_idx: int = 0
var _dlg_on_done: Callable = Callable()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("overworld_zones"):
		add_to_group("overworld_zones")
	if not is_in_group("building_interiors"):
		add_to_group("building_interiors")
	if GameState != null and GameState.is_riding_bicycle:
		GameState.set_riding_bicycle(false)

	_build_room_visuals_and_lighting()
	_build_room_colliders_and_mom()
	_build_warps()
	_setup_player_and_camera()
	_mount_hd2d_stage()
	_setup_hud_and_pause_menu()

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


func _build_room_visuals_and_lighting() -> void:
	var bg := Sprite2D.new()
	bg.name = "LivingRoomBackdrop"
	bg.centered = false
	bg.position = Vector2.ZERO
	bg.z_index = -10
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(ROOM_BG_PATH):
		bg.texture = ResourceLoader.load(ROOM_BG_PATH) as Texture2D
	add_child(bg)

	var mod := CanvasModulate.new()
	mod.name = "HomeWarmTint"
	mod.color = Color(0.96, 0.94, 0.90, 1.0)
	add_child(mod)

	var win_light := PointLight2D.new()
	win_light.name = "LivingRoomWindowLight"
	win_light.position = Vector2(262.0, 92.0)
	win_light.color = Color(1.0, 0.88, 0.62, 1.0)
	win_light.energy = 0.50
	win_light.texture = _make_radial_light_tex(128)
	win_light.texture_scale = 1.40
	add_child(win_light)


func _make_radial_light_tex(sz: int) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(float(x) - half, float(y) - half).length() / half
			var a := clampf(1.0 - d * d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	return ImageTexture.create_from_image(img)


func _build_room_colliders_and_mom() -> void:
	var bounds := StaticBody2D.new()
	bounds.name = "RoomWalls"
	add_child(bounds)
	_add_wall_rect(bounds, Rect2(56.0, 36.0, 272.0, 68.0))  # North wall + kitchen counter + hearth + TV + bookshelf
	_add_wall_rect(bounds, Rect2(56.0, 198.0, 114.0, 16.0)) # South-left wall
	_add_wall_rect(bounds, Rect2(214.0, 198.0, 114.0, 16.0))# South-right wall
	_add_wall_rect(bounds, Rect2(52.0, 36.0, 16.0, 176.0))  # West wall
	_add_wall_rect(bounds, Rect2(316.0, 36.0, 16.0, 176.0)) # East wall
	# Zone Dividers & Scarlet/Violet Living Furniture (1:1 synced with HD2DInteriorStage, wide >=22px walkways!)
	_add_wall_rect(bounds, Rect2(150.0, 96.0, 10.0, 22.0))  # Low oak half-wall divider between Kitchen & Living Room
	_add_wall_rect(bounds, Rect2(84.0, 134.0, 50.0, 34.0))  # Oak dining table + chairs (3D (-2.60, 0.22))
	_add_wall_rect(bounds, Rect2(222.0, 145.0, 24.0, 14.0)) # Living room coffee table (3D (1.30, 0.26))
	_add_wall_rect(bounds, Rect2(214.0, 165.0, 40.0, 16.0)) # Plush crimson living room sofa (3D (1.30, 0.92))
	_add_wall_rect(bounds, Rect2(266.0, 147.0, 20.0, 16.0)) # Cozy reading armchair (3D (2.62, 0.34))
	_add_wall_rect(bounds, Rect2(106.0, 194.0, 18.0, 14.0)) # West foyer potted fern
	_add_wall_rect(bounds, Rect2(256.0, 194.0, 18.0, 14.0)) # East foyer potted fern

	var ysort := Node2D.new()
	ysort.name = "YSortEntities"
	ysort.y_sort_enabled = true
	ysort.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(ysort)

	# Mom / Guardian NPC standing warmly between Kitchen & Living Room
	var mom := _MomInteractable.new()
	mom.name = "MomNPC"
	mom.position = Vector2(156.0, 146.0)
	mom.on_interact_cb = _on_talk_to_mom
	var mcol := CollisionShape2D.new()
	var msh := RectangleShape2D.new()
	msh.size = Vector2(14.0, 12.0)
	mcol.shape = msh
	mom.add_child(mcol)

	mom_sprite = BW2CharacterSprite.new()
	mom_sprite.name = "MomCharacterSprite"
	mom_sprite.target_height_px = 28.0
	mom.add_child(mom_sprite)
	mom_sprite.set_character_role("mom")
	mom_sprite.set_facing_dir(Vector2.RIGHT)
	ysort.add_child(mom)
	mom_npc = mom

	# House Partner Creature (friendly Sapshell lounging warmly near the living-room rug & hearth!)
	house_partner = AmbientTownCreature.new()
	house_partner.name = "HousePartnerCreature"
	house_partner.species_id = "sapshell"
	house_partner.display_name = "Family Sapshell"
	house_partner.behavior = "lounge"
	house_partner.sprite_height_m = 0.86
	house_partner.position = Vector2(182.0, 126.0)
	house_partner.flavor_lines = PackedStringArray([
		"Mom's trusty Sapshell curls up warmly beside the living-room rug and lets out a cozy chirrup!",
		"Sapshell's golden amber shell smells faintly of sweet berry stew from the kitchen hearth.",
	])
	ysort.add_child(house_partner)

	# Scarlet & Violet Everyday Interactive Household Props (1:1 aligned with HD-2D Living Room, Kitchen & Foyer!)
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


func _add_wall_rect(body: StaticBody2D, rect: Rect2) -> void:
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = rect.size
	col.shape = sh
	col.position = rect.position + rect.size * 0.5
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

	var from_bed := Marker2D.new()
	from_bed.name = "FromBedroomStairs"
	from_bed.position = Vector2(246.0, 138.0)
	spawns.add_child(from_bed)

	var from_front := Marker2D.new()
	from_front.name = "EntrySpawn"
	from_front.position = Vector2(192.0, 174.0)
	spawns.add_child(from_front)

	var ysort := get_node_or_null("YSortEntities") as Node2D
	player = OverworldPlayer.new()
	player.name = "OverworldPlayer"
	player.position = from_bed.position
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(12.0, 10.0)
	col.shape = sh
	player.add_child(col)
	ysort.add_child(player)

	var cam := Camera2D.new()
	cam.name = "InteriorCamera"
	cam.position = Vector2(192.0, 120.0)
	cam.position_smoothing_enabled = false
	cam.enabled = true
	add_child(cam)
	cam.make_current()


func _mount_hd2d_stage() -> void:
	for n_name in ["LivingRoomBackdrop", "HomeWarmTint", "LivingRoomWindowLight"]:
		var nd := get_node_or_null(n_name)
		if nd is CanvasItem:
			(nd as CanvasItem).visible = false
	if is_instance_valid(player):
		player.modulate.a = 0.0
	if is_instance_valid(mom_npc):
		mom_npc.modulate.a = 0.0
	hd2d_stage = HD2DInteriorStage.new()
	hd2d_stage.name = "HD2DHouseF1Stage"
	add_child(hd2d_stage)
	hd2d_stage.setup_room("house_f1", player, mom_npc, { "house_partner": house_partner })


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

	var hint_bar := ZoneBannerRibbon.create_control_hint_bar(
		"[WASD] Move  •  [E] Interact  •  [ESC] Menu",
		player,
		ZoneBannerRibbon.DEFAULT_ACCENT
	)
	root.add_child(hint_bar)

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
	)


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
		]))
	else:
		_show_dialogue("MOM", PackedStringArray([
			"Professor Von Valencius's Lab is just north of our house in Basalt Haven. Go claim your first partner!",
		]))


func _show_dialogue(speaker: String, lines: PackedStringArray, on_done: Callable = Callable()) -> void:
	if lines.is_empty():
		return
	_dlg_lines = lines
	_dlg_idx = 0
	_dlg_active = true
	_dlg_on_done = on_done
	if is_instance_valid(player):
		player.set_movement_locked(true)
	if not is_instance_valid(_dlg_layer):
		_dlg_layer = CanvasLayer.new()
		_dlg_layer.layer = 70
		add_child(_dlg_layer)
		# Bold Gen 5 Pokémon elevated Speaker Nameplate tab
		var name_tab := PanelContainer.new()
		name_tab.position = Vector2(18.0, 155.0)
		name_tab.add_theme_stylebox_override("panel", _make_box_style(Color(0.10, 0.14, 0.24, 0.98), Color(1.0, 0.78, 0.22), 2, 3))
		_dlg_layer.add_child(name_tab)
		_dlg_speaker = Label.new()
		_style_lbl(_dlg_speaker, 7, Color(1.0, 0.86, 0.30))
		name_tab.add_child(_dlg_speaker)

		var panel := PanelContainer.new()
		panel.position = Vector2(12.0, 170.0)
		panel.size = Vector2(360.0, 60.0)
		panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.05, 0.08, 0.14, 0.97), Color(1.0, 0.74, 0.26), 2, 6))
		_dlg_layer.add_child(panel)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		panel.add_child(hb)
		_dlg_portrait = TextureRect.new()
		_dlg_portrait.custom_minimum_size = Vector2(40.0, 40.0)
		_dlg_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_dlg_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_dlg_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if ResourceLoader.exists("res://assets/portraits/wren.png"):
			_dlg_portrait.texture = ResourceLoader.load("res://assets/portraits/wren.png") as Texture2D
		hb.add_child(_dlg_portrait)
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 2)
		hb.add_child(vb)
		_dlg_text = Label.new()
		_dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_dlg_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_style_lbl(_dlg_text, 7, Color(0.97, 0.98, 1.0))
		vb.add_child(_dlg_text)
		var prompt := Label.new()
		prompt.text = "▼ [ENTER / E / CLICK]"
		prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_style_lbl(prompt, 6, Color(1.0, 0.84, 0.30))
		vb.add_child(prompt)
	_dlg_speaker.text = " %s " % speaker.to_upper()
	_dlg_text.text = _dlg_lines[0]
	_dlg_layer.visible = true
	if is_instance_valid(_hud_layer):
		_hud_layer.visible = false
	BattleSFX.play_cue("select", self)


func _input(event: InputEvent) -> void:
	if not _dlg_active:
		return
	var advance := event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if not advance and event is InputEventKey:
		var k := event as InputEventKey
		advance = k.pressed and not k.echo and (k.keycode == KEY_E or k.keycode == KEY_Z or k.keycode == KEY_SPACE or k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER)
	if not advance and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		advance = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	if advance:
		get_viewport().set_input_as_handled()
		_dlg_idx += 1
		if _dlg_idx >= _dlg_lines.size():
			_dlg_active = false
			if is_instance_valid(_dlg_layer):
				_dlg_layer.visible = false
			if is_instance_valid(_hud_layer):
				_hud_layer.visible = true
			if is_instance_valid(player):
				player.set_movement_locked(false)
			if _dlg_on_done.is_valid():
				var cb := _dlg_on_done
				_dlg_on_done = Callable()
				cb.call()
		else:
			BattleSFX.play_cue("select", self)
			_dlg_text.text = _dlg_lines[_dlg_idx]


func _style_lbl(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)


func _make_box_style(bg: Color, border: Color, bw: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(pad)
	return sb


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
