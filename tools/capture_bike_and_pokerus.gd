extends Node

## GPU Visual Verification Capture: Folding Paleo-Bicycle Riding + Pokérus Party Card in Basalt Haven
## Saves: D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/08_hd2d_bike_and_pokerus.png
## Displays:
##  - Aurora riding the crimson-bronze HD-2D Paleo-Bicycle along Basalt Haven's sunlit cobblestone plaza
##  - Pixel-art dust-puff GPUParticles3D trail kicking up behind the rear wheel
##  - Follower Kindlony keeping pace smoothly right behind the bicycle
##  - Top-right active BIKE • [SPACE] HOP pill
##  - Sleek live Obsidian & Hammered-Gold Party Cards showing purple 'PKRS' badge (ACTIVE)
##    and golden-violet Cured Amber-Mark smiley icon (CURED)!

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/08_hd2d_bike_and_pokerus.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_capture")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_capture() -> void:
	var win := get_window()
	if win != null:
		win.size = Vector2i(1152, 720)
	await _wait_frames(3)

	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(10.5, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)

	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_b"
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag(GameState.StoryFlags.DEFEATED_VEX_R1, true, false)
	GameState.grant_bicycle(false)

	var p0 := GameState.create_starter_instance("kindlony", 12)
	p0["pokerus_state"] = GameState.PokerusState.ACTIVE
	p0["pokerus_days_remaining"] = 3
	p0["hp"] = int(p0.get("max_hp", 34))

	var p1 := GameState.create_starter_instance("finnyx", 11)
	p1["pokerus_state"] = GameState.PokerusState.CURED
	p1["pokerus_days_remaining"] = 0
	p1["hp"] = int(p1.get("max_hp", 32))
	GameState.party = [p0, p1]

	var ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var zone := ps.instantiate() as OverworldZone2D
	add_child(zone)
	await _wait_frames(6)

	if is_instance_valid(zone._banner_panel):
		zone._banner_panel.visible = false

	# Position Aurora riding right along Basalt Haven's central sunlit cobblestone plaza!
	if is_instance_valid(zone.player):
		zone.player.global_position = Vector2(316.0, 292.0)
		zone.player.set_facing(Vector2.RIGHT)
		zone.player.mount_bicycle(true)
		zone.player.set_movement_locked(true)
	if is_instance_valid(zone.follower):
		zone.follower.global_position = Vector2(282.0, 294.0)
		zone.follower.sync_with_lead_party_member()

	if is_instance_valid(zone.hd2d_stage):
		zone.hd2d_stage._snap_camera_to_player()

	# Mount sleek Party Cards (top-left) using OverworldPauseMenu's authentic PartyCard builder!
	var card_layer := CanvasLayer.new()
	card_layer.layer = 55
	add_child(card_layer)

	var card_shell := PanelContainer.new()
	card_shell.position = Vector2(8.0, 8.0)
	card_shell.size = Vector2(150.0, 72.0)
	card_shell.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card_shell.add_theme_stylebox_override("panel", HD2DMenuIcons.make_panel_style(
		HD2DMenuIcons.COL_OBSIDIAN_BG, HD2DMenuIcons.COL_GOLD_BORDER, 1, 5, 4, 4, true
	))
	card_layer.add_child(card_shell)

	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 3)
	card_shell.add_child(cvb)

	var hdr := Label.new()
	hdr.text = "ACTIVE PARTY  •  2x EV STRAIN"
	hdr.add_theme_font_override("font", HD2DMenuIcons.get_display_font())
	hdr.add_theme_font_size_override("font_size", 5)
	hdr.add_theme_color_override("font_color", HD2DMenuIcons.COL_AMBER_FOCUS)
	cvb.add_child(hdr)

	var helper_pm := OverworldPauseMenu.new()
	helper_pm.pixel_font = HD2DMenuIcons.get_display_font()
	cvb.add_child(helper_pm._build_filled_party_card(0, GameState.party[0]))
	cvb.add_child(helper_pm._build_filled_party_card(1, GameState.party[1]))
	helper_pm.free()

	# Drive smooth right-riding animation + rear wheel dust puffs across 32 frames!
	var dust_gpu := zone.hd2d_stage.get_bike_dust_particles() if is_instance_valid(zone.hd2d_stage) else null
	for i in range(34):
		if is_instance_valid(zone.player):
			zone.player.global_position = Vector2(316.0 + float(i) * 1.15, 292.0)
			zone.player.velocity = Vector2(160.0, 0.0)
			zone.player.set_facing(Vector2.RIGHT)
		if is_instance_valid(zone.follower):
			zone.follower.global_position = Vector2(284.0 + float(i) * 1.15, 294.0)
		if is_instance_valid(dust_gpu):
			dust_gpu.emitting = true
		await _wait_frames(1)

	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])

	card_layer.queue_free()
	zone.queue_free()
	await _wait_frames(3)
	get_tree().quit(0)
