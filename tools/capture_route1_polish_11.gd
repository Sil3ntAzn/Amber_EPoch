extends Node

## GPU Visual Verification Capture: Route 1 — Cycad Trail Foliage, Meadow & HUD Polish
## Saves:
##  - D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/11_hd2d_route_1_foliage_polish.png

const OUT_11 := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/11_hd2d_route_1_foliage_polish.png"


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

	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(15.6, true)

	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_b"
	GameState.catch_combo_species = ""
	GameState.catch_combo_count = 0
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag(GameState.StoryFlags.DEFEATED_VEX_R1, true, false)
	GameState.party = [GameState.create_starter_instance("kindlony", 8)]

	# Guarantee Route 1 Berry Cycads are in full lush ripe state for visual inspection
	for pid in ["tree_route_1_oran_01", "tree_route_1_pecha_02"]:
		if GameState.berry_plots.has(pid):
			var d: Dictionary = GameState.berry_plots[pid]
			d["stage"] = GameState.BerryPlotStage.RIPE
			GameState.berry_plots[pid] = d

	var r1_ps := load("res://scenes/overworld/route_1.tscn") as PackedScene
	var r1 := r1_ps.instantiate() as OverworldZone2D
	add_child(r1)
	await _wait_frames(10)

	# Position Aurora & Kindlony along Route 1's eastern meadow-to-trail overlook:
	# Frames unified Araucaria Conifer (32.2, 17.8), benchmark Cycad Palm (30.4, 22.2),
	# Triassic Berry Cycad (31.25, 11.0), Ranger Mira's '!' alert (30.0, 17.0),
	# Fossil Ribcage Arch (24.0, 14.5), multi-tone meadow, packed-dirt foot-trails,
	# wildflowers/ferns/pebbles, tall grass wild spawns, and the obsidian pill bottom HUD!
	if is_instance_valid(r1.player):
		r1.player.global_position = Vector2(444.0, 296.0)
		r1.player.set_facing(Vector2.RIGHT)
		r1.player.set_movement_locked(true)
	if is_instance_valid(r1.follower):
		r1.follower.sync_with_lead_party_member()
		r1.follower.set_physics_process(false)
		r1.follower.global_position = Vector2(422.0, 304.0)

	if is_instance_valid(r1.hd2d_stage):
		r1.hd2d_stage._sync_all_actors(0.0)
		r1.hd2d_stage._snap_camera_to_player()

	# Wait ~38 frames (~0.65s) so particle motes, tall grass, wild spawns & the top-left
	# ROUTE 1 — CYCAD TRAIL ribbon (2.8s hold) AND bottom-left obsidian pill HUD are cleanly settled!
	await _wait_frames(38)

	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_11)
	print("[CAPTURE 11] Saved %s (%dx%d)" % [OUT_11, img.get_width(), img.get_height()])

	r1.queue_free()
	await _wait_frames(4)
	get_tree().quit(0)
