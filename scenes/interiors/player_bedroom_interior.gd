class_name PlayerBedroomInterior
extends Node2D

## Gen 5 (Black 2 & White 2) Player's Bedroom (2F) — Official New Game Spawn Interior
## (res://scenes/interiors/player_bedroom_interior.gd).
## Features custom pixel-art room backdrop (384x240), sunlit PointLight2D window glow,
## ambient amber dust motes, interactive Bed, PC Desk (with starter Potion gift!),
## Game Console & TV, Wall Map, Stairs Warp down to 1F, and OverworldPauseMenu.

signal bedroom_ready
signal interactable_used(prop_id: String)

const ROOM_BG_PATH: String = "res://assets/interiors/player_bedroom_bg.png"
const STAIRS_TARGET_SCENE: String = "res://scenes/interiors/player_house_f1_interior.tscn"
const STAIRS_TARGET_SPAWN: String = "FromBedroomStairs"

@export var pixel_font: Font

var player: OverworldPlayer = null
var pause_menu: OverworldPauseMenu = null
var hd2d_stage: HD2DInteriorStage = null
var _dlg_layer: CanvasLayer = null
var _dlg_speaker: Label = null
var _dlg_text: Label = null
var _dlg_arrow: Label = null
var _dlg_active: bool = false
var _dlg_lines: PackedStringArray = PackedStringArray()
var _dlg_idx: int = 0
var _dlg_anim_t: float = 0.0
var _hud_layer: CanvasLayer = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("overworld_zones"):
		add_to_group("overworld_zones")
	if not is_in_group("building_interiors"):
		add_to_group("building_interiors")
	if GameState != null and GameState.is_riding_bicycle:
		GameState.set_riding_bicycle(false)

	_build_room_visuals_and_lighting()
	_build_room_colliders_and_props()
	_build_stairs_warp()
	_setup_player_and_camera()
	_mount_hd2d_stage()
	_setup_hud_and_pause_menu()

	if GameState != null:
		GameState.current_habitat_id = "basalt_haven"
		GameState.last_saved_scene_path = "res://scenes/interiors/player_bedroom_interior.tscn"
		GameState.mark_zone_visited("basalt_haven")
	if AudioManager != null:
		AudioManager.enter_scenario("PLAYER_HOUSE", AudioManager.DEFAULT_BGM_FADE_SEC, true)
	if WeatherManager != null:
		WeatherManager.on_interior_entered()

	bedroom_ready.emit()


func _build_room_visuals_and_lighting() -> void:
	var bg := Sprite2D.new()
	bg.name = "BedroomBackdrop"
	bg.centered = false
	bg.position = Vector2.ZERO
	bg.z_index = -10
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(ROOM_BG_PATH):
		bg.texture = ResourceLoader.load(ROOM_BG_PATH) as Texture2D
	add_child(bg)

	# Warm Gen 5 morning window sunlight glow (PointLight2D + soft CanvasModulate)
	var mod := CanvasModulate.new()
	mod.name = "MorningTint"
	mod.color = Color(0.95, 0.93, 0.90, 1.0)
	add_child(mod)

	var win_light := PointLight2D.new()
	win_light.name = "WindowSunLight"
	win_light.position = Vector2(228.0, 88.0)
	win_light.color = Color(1.0, 0.86, 0.56, 1.0)
	win_light.energy = 0.55
	win_light.texture = _make_radial_light_tex(128)
	win_light.texture_scale = 1.45
	add_child(win_light)

	var pc_light := PointLight2D.new()
	pc_light.name = "PCMonitorLight"
	pc_light.position = Vector2(106.0, 88.0)
	pc_light.color = Color(0.18, 0.90, 1.0, 1.0)
	pc_light.energy = 0.38
	pc_light.texture = _make_radial_light_tex(96)
	pc_light.texture_scale = 0.85
	add_child(pc_light)

	# Subtle sunlit dust motes floating near the window
	var motes := CPUParticles2D.new()
	motes.name = "SunDustMotes"
	motes.position = Vector2(226.0, 96.0)
	motes.z_index = 14
	motes.amount = 14
	motes.lifetime = 3.2
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(36.0, 22.0)
	motes.gravity = Vector2(-2.0, 4.0)
	motes.initial_velocity_min = 2.0
	motes.initial_velocity_max = 6.0
	motes.scale_amount_min = 1.0
	motes.scale_amount_max = 1.8
	motes.color = Color(1.0, 0.92, 0.62, 0.45)
	add_child(motes)


func _make_radial_light_tex(sz: int) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(float(x) - half, float(y) - half).length() / half
			var a := clampf(1.0 - d * d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	return ImageTexture.create_from_image(img)


func _build_room_colliders_and_props() -> void:
	var bounds := StaticBody2D.new()
	bounds.name = "RoomWalls"
	add_child(bounds)
	# Perimeter walls matching player_bedroom_bg.png (inner walkable box ~78..304 x 104..184)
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

	# Interactive bedroom props (aligned 1:1 with HD2DInteriorStage 3D Bedroom furniture!)
	_add_interact_prop("pc_desk", Rect2(80.0, 94.0, 32.0, 18.0), func() -> void:
		var lines: PackedStringArray
		if GameState != null and not bool(GameState.get_flag("bedroom_pc_potion_claimed", false)):
			GameState.set_flag("bedroom_pc_potion_claimed", true, false)
			GameState.collect_pickup("bedroom_pc_potion", "potion", 1, false)
			if AudioManager != null:
				AudioManager.play_jingle("item_get")
			lines = PackedStringArray([
				"Checked your personal Paleo-PC... There's a welcome supply drop!",
				"Withdrew 1x POTION from PC Storage! (Tip: Press [M] outdoors for the World Map and [F2] for 2x Speed.)",
			])
		else:
			lines = PackedStringArray([
				"Paleo-PC online! AmberBox storage links automatically once you visit Prof. Von Valencius's Lab.",
			])
		_show_dialogue("PALEO-PC", lines)
		interactable_used.emit("pc_desk")
	)

	# Handheld Paleo-Switch Console on right edge of desk
	var console_prop := FlavorPropInteractable.new()
	console_prop.name = "Prop_game_console"
	console_prop.prop_kind = "console"
	console_prop.position = Vector2(124.0, 103.0)
	console_prop.collider_size = Vector2(20.0, 18.0)
	console_prop.pixel_font = pixel_font
	console_prop.prop_inspected.connect(func(_k: String, _t: String) -> void: interactable_used.emit("game_console"))
	add_child(console_prop)

	# Starter Dinosaur Plushies Shelf mounted above the bookcase (Kindlony, Finnyx & Cycylo!)
	var plushies_prop := FlavorPropInteractable.new()
	plushies_prop.name = "Prop_dino_plushies"
	plushies_prop.prop_kind = "plushies"
	plushies_prop.speaker_title = "STARTER PLUSHIE SHELF"
	plushies_prop.position = Vector2(143.0, 103.0)
	plushies_prop.collider_size = Vector2(16.0, 18.0)
	plushies_prop.pixel_font = pixel_font
	plushies_prop.prop_inspected.connect(func(_k: String, _t: String) -> void: interactable_used.emit("dino_plushies"))
	add_child(plushies_prop)

	# Bedroom Bookshelf (rotating Mesozoic lore, Type Matchups, Pokérus & Shaking Grass tips!)
	var bookshelf_prop := FlavorPropInteractable.new()
	bookshelf_prop.name = "Prop_bookshelf"
	bookshelf_prop.prop_kind = "bookshelf"
	bookshelf_prop.position = Vector2(161.0, 103.0)
	bookshelf_prop.collider_size = Vector2(18.0, 18.0)
	bookshelf_prop.pixel_font = pixel_font
	bookshelf_prop.prop_inspected.connect(func(_k: String, _t: String) -> void: interactable_used.emit("bookshelf"))
	add_child(bookshelf_prop)

	# Bedroom Retro TV (dynamic story-progress Breaking News bulletin!)
	var tv_prop := FlavorPropInteractable.new()
	tv_prop.name = "Prop_bedroom_tv"
	tv_prop.prop_kind = "tv"
	tv_prop.speaker_title = "PALEO-NET BREAKING NEWS"
	tv_prop.position = Vector2(189.0, 103.0)
	tv_prop.collider_size = Vector2(34.0, 18.0)
	tv_prop.pixel_font = pixel_font
	tv_prop.prop_inspected.connect(func(_k: String, _t: String) -> void: interactable_used.emit("bedroom_tv"))
	add_child(tv_prop)

	# Framed PB Ranked League / Epoch Citadel Poster
	var poster_prop := FlavorPropInteractable.new()
	poster_prop.name = "Prop_league_poster"
	poster_prop.prop_kind = "poster"
	poster_prop.speaker_title = "EPOCH CITADEL POSTER"
	poster_prop.custom_lines = PackedStringArray([
		"A framed PB Ranked League skyline poster of the Epoch Citadel towering above the volcanic peaks — someday you'll reach its summit.",
	])
	poster_prop.position = Vector2(225.0, 103.0)
	poster_prop.collider_size = Vector2(32.0, 18.0)
	poster_prop.pixel_font = pixel_font
	poster_prop.prop_inspected.connect(func(_k: String, _t: String) -> void: interactable_used.emit("league_poster"))
	add_child(poster_prop)

	# Interactive Cozy Bed ("Rest in bed for a while?" YES/NO -> fade, heal chime, full heal + Berry regrowth step!)
	var bed := BedInteractable.new()
	bed.name = "Prop_player_bed"
	bed.bed_id = "player_bedroom_bed"
	bed.bed_title = "COZY BED"
	bed.position = Vector2(102.0, 172.0)
	bed.bed_size = Vector2(54.0, 36.0)
	bed.sleep_pos_offset = Vector2(0.0, -2.0)
	bed.wake_pos_offset = Vector2(48.0, -14.0) # Lands safely at (150, 158) right beside bed!
	bed.draw_2d_bed = false
	bed.pixel_font = pixel_font
	bed.sleep_completed.connect(func(_b: BedInteractable, _regrown: int) -> void: interactable_used.emit("player_bed"))
	add_child(bed)


func _add_wall_rect(body: StaticBody2D, rect: Rect2) -> void:
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = rect.size
	col.shape = sh
	col.position = rect.position + rect.size * 0.5
	body.add_child(col)


func _add_interact_prop(prop_id: String, rect: Rect2, on_use: Callable) -> void:
	var prop := _BedroomPropInteractable.new()
	prop.name = "Prop_" + prop_id
	prop.position = rect.position + rect.size * 0.5
	prop.on_interact_cb = on_use
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = rect.size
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
	var spawns := Node2D.new()
	spawns.name = "SpawnMarkers"
	add_child(spawns)

	var wake_m := Marker2D.new()
	wake_m.name = "BedroomWakeSpawn"
	wake_m.position = Vector2(150.0, 152.0)
	spawns.add_child(wake_m)

	var stairs_m := Marker2D.new()
	stairs_m.name = "FromF1Stairs"
	stairs_m.position = Vector2(236.0, 130.0)
	spawns.add_child(stairs_m)

	var ysort := Node2D.new()
	ysort.name = "YSortEntities"
	ysort.y_sort_enabled = true
	ysort.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(ysort)

	player = OverworldPlayer.new()
	player.name = "OverworldPlayer"
	player.position = wake_m.position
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
	# Hide flat 2D backdrop/lights and render the cozy 3D HD-2D diorama room instead
	for n_name in ["BedroomBackdrop", "MorningTint", "WindowSunLight", "PCMonitorLight", "SunDustMotes"]:
		var nd := get_node_or_null(n_name)
		if nd is CanvasItem:
			(nd as CanvasItem).visible = false
	if is_instance_valid(player):
		player.modulate.a = 0.0
	hd2d_stage = HD2DInteriorStage.new()
	hd2d_stage.name = "HD2DBedroomStage"
	add_child(hd2d_stage)
	hd2d_stage.setup_room("bedroom", player)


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
	ribbon.setup_banner("%s'S ROOM • 2F" % p_name, "2F BEDROOM", ZoneBannerRibbon.DEFAULT_ACCENT, true)

	var hint_bar := ZoneBannerRibbon.create_control_hint_bar(
		"[WASD] Move  •  [E] Interact  •  [STAIRS ->] 1F  •  [ESC] Menu",
		player,
		ZoneBannerRibbon.DEFAULT_ACCENT
	)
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
	_dlg_lines = lines
	_dlg_idx = 0
	_dlg_active = true
	if is_instance_valid(player):
		player.set_movement_locked(true)
	if not is_instance_valid(_dlg_layer):
		_dlg_layer = CanvasLayer.new()
		_dlg_layer.layer = 70
		add_child(_dlg_layer)
		# Bold Gen 5 Pokémon elevated Speaker Nameplate tab protruding above dialogue box!
		var name_tab := PanelContainer.new()
		name_tab.position = Vector2(18.0, 159.0)
		name_tab.add_theme_stylebox_override("panel", _make_box_style(Color(0.10, 0.14, 0.24, 0.98), Color(1.0, 0.78, 0.22), 2, 3))
		_dlg_layer.add_child(name_tab)
		_dlg_speaker = Label.new()
		_style_lbl(_dlg_speaker, 7, Color(1.0, 0.86, 0.30))
		name_tab.add_child(_dlg_speaker)

		var panel := PanelContainer.new()
		panel.position = Vector2(12.0, 174.0)
		panel.size = Vector2(360.0, 56.0)
		panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.05, 0.07, 0.13, 0.97), Color(0.18, 0.92, 1.0), 2, 7))
		_dlg_layer.add_child(panel)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)
		panel.add_child(vb)
		_dlg_text = Label.new()
		_dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_dlg_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_style_lbl(_dlg_text, 7, Color(0.97, 0.98, 1.0))
		vb.add_child(_dlg_text)
		_dlg_arrow = Label.new()
		_dlg_arrow.text = "▼ [ENTER / E]"
		_dlg_arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_style_lbl(_dlg_arrow, 6, Color(1.0, 0.80, 0.24))
		vb.add_child(_dlg_arrow)
	_dlg_speaker.text = " %s " % speaker.to_upper()
	_dlg_text.text = _dlg_lines[0]
	_dlg_layer.visible = true
	BattleSFX.play_cue("select", self)


func _process(delta: float) -> void:
	if _dlg_active and is_instance_valid(_dlg_arrow):
		_dlg_anim_t += delta
		_dlg_arrow.modulate.a = 0.65 + 0.35 * sin(_dlg_anim_t * 7.5)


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
			if is_instance_valid(player):
				player.set_movement_locked(false)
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
