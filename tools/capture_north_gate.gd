extends Node

## GPU Visual Verification Capture: Basalt Haven North Route 1 Gate Overhaul
## Saves: _visual_check/02l_hd2d_north_gate_fixed.png
## Verifies the new 2-layer depth-staggered pixel-art Fossil-Stone & Amber Gatehouse Arch,
## handcrafted Mossy Basalt Boulders, Carved Stone Lanterns, and unobstructed wooden ROUTE 1 signpost.

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/02l_hd2d_north_gate_fixed.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_capture")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_capture() -> void:
	var win := get_window()
	if win != null:
		win.size = Vector2i(1280, 720)
	await _wait_frames(3)

	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(11.2, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)

	GameState.party = [GameState.create_creature("kindlony", 8)]
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)

	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := bh_ps.instantiate() as OverworldZone2D
	add_child(bh)
	await _wait_frames(8)

	# Place player & Kindlony standing naturally on the cobblestone lane approaching the North Gate Arch!
	if is_instance_valid(bh.player):
		bh.player.global_position = Vector2(11.0 * 16.0, 7.6 * 16.0)
		bh.player.facing_dir = Vector2.UP
	var flw: Node2D = bh.get("follower") as Node2D
	if is_instance_valid(flw):
		flw.global_position = Vector2(10.3 * 16.0, 8.3 * 16.0)
	await _wait_frames(6)

	# Hide auto-fade zone HUD banner so the entire North Gate vista is crystal clear
	for ch in bh.get_children():
		if ch is CanvasLayer and ch.name.contains("HUD"):
			ch.visible = false

	# Frame the exact North Gate approach (Arch + Flanking Boulders/Lanterns + ROUTE 1 Signpost + Vine-Draped Cliffs!)
	if is_instance_valid(bh.hd2d_stage):
		var cam := bh.hd2d_stage.get_viewport().get_camera_3d()
		if cam != null:
			bh.hd2d_stage.set_process(false)
			cam.fov = 33.0
			cam.global_position = Vector3(11.2, 6.2, 16.2)
			cam.look_at(Vector3(11.2, 1.35, 5.2), Vector3.UP)
	await _wait_frames(8)

	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])

	bh.queue_free()
	await _wait_frames(3)
	get_tree().quit(0)
