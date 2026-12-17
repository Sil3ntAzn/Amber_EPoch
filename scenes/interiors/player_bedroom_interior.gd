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
	# Bottom-right chest/plant/fossil table
	_add_wall_rect(bounds, Rect2(262.0, 170.0, 44.0, 16.0))

	# Interactive bedroom props
	_add_interact_prop("pc_desk", Rect2(84.0, 94.0, 46.0, 18.0), func() -> void:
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

	_add_interact_prop("game_console", Rect2(174.0, 94.0, 36.0, 18.0), func() -> void:
		_show_dialogue("RETRO CONSOLE", PackedStringArray([
			"A sleek Paleo-Switch is plugged into the TV with a controller on the floor!",
			"Better head downstairs—Mom and Professor Von Valencius are waiting for you.",
		]))
		interactable_used.emit("game_console")
	)

	_add_interact_prop("wall_map", Rect2(142.0, 94.0, 30.0, 16.0), func() -> void:
		_show_dialogue("MESOZOIC WALL MAP", PackedStringArray([
			"A framed map of the Triassic Basin, Jurassic Canopy, and Cretaceous Highlands!",
			"Your hometown Basalt Haven sits on the southern frontier beside Route 1.",
		]))
		interactable_used.emit("wall_map")
	)

	_add_interact_prop("player_bed", Rect2(80.0, 146.0, 52.0, 36.0), func() -> void:
		if GameState != null and not GameState.party.is_empty():
			GameState.heal_full_party(false)
			if AudioManager != null:
				AudioManager.play_jingle("heal_jingle")
			_show_dialogue("COZY BED", PackedStringArray([
				"You took a quick rest on your amber quilt. Your party feels completely refreshed!",
			]))
		else:
			_show_dialogue("COZY BED", PackedStringArray([
				"No time to sleep in! Today is the day you receive your first partner from Prof. Von Valencius.",
			]))
		interactable_used.emit("player_bed")
	)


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

	var banner := PanelContainer.new()
	banner.position = Vector2(8.0, 8.0)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_theme_stylebox_override("panel", _make_box_style(Color(0.05, 0.08, 0.14, 0.92), Color(1.0, 0.72, 0.22), 2, 5))
	_hud_layer.add_child(banner)

	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 1)
	banner.add_child(bv)

	var t_lbl := Label.new()
	var p_name := GameState.trainer_name.to_upper() if GameState != null and not GameState.trainer_name.is_empty() else "PLAYER"
	t_lbl.text = "%s'S ROOM • 2F" % p_name
	_style_lbl(t_lbl, 8, Color(1.0, 0.80, 0.28))
	bv.add_child(t_lbl)

	var s_lbl := Label.new()
	s_lbl.text = "Head downstairs to meet Mom & visit Von Valencius's Lab"
	_style_lbl(s_lbl, 6, Color(0.84, 0.90, 0.98))
	bv.add_child(s_lbl)

	var hint := PanelContainer.new()
	hint.position = Vector2(8.0, 218.0)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_stylebox_override("panel", _make_box_style(Color(0.04, 0.06, 0.11, 0.84), Color(1.0, 0.72, 0.22, 0.72), 1, 3))
	_hud_layer.add_child(hint)

	var h_lbl := Label.new()
	h_lbl.text = "[WASD] Move  [E] Check PC / Bed / Console  [STAIRS ->] 1F  [ESC] Menu"
	_style_lbl(h_lbl, 6, Color(0.88, 0.92, 0.98))
	hint.add_child(h_lbl)

	pause_menu = OverworldPauseMenu.new()
	pause_menu.name = "OverworldPauseMenu"
	add_child(pause_menu)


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
		if not is_in_group("interactables"):
			add_to_group("interactables")

	func interact(_player: OverworldPlayer = null) -> void:
		if on_interact_cb.is_valid():
			on_interact_cb.call()
