extends Node

## Automated GPU Capture for Route 1 Gate / Entrance Overhaul:
##   _visual_check/13_hd2d_route_1_gate_final.png (1152x720)
## Frames the player & Kindlony follower approaching the Ancient Triassic Stone Archway
## with perched Pterosaur, raised Amber Crest, twin glowing Stone Lanterns, Route 1 Signpost,
## left split-rail fence, right Triassic canopy tree, winding sunlit Route 1 trail through arch,
## warm sunbeams, and drifting golden pollen motes.

const OUT_DIR: String = "res://_visual_check"


func _ready() -> void:
	call_deferred("_run_capture")


func _run_capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	# Set up morning golden light + Aurora with Kindlony starter so Route 1 Gate is fully open!
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.party = [GameState.create_creature("kindlony", 8)]
	GameState.world_time_hours = 9.5
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)

	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := bh_ps.instantiate() as OverworldZone2D
	add_child(bh)
	await _wait_frames(8)

	# Hide intro zone banner cleanly so the full archway & perched Pterosaur are unobstructed!
	if is_instance_valid(bh._banner_panel):
		bh._banner_panel.visible = false

	# Position player approaching the polished Route 1 Gate on the stone steps with Kindlony trailing!
	if is_instance_valid(bh.player):
		bh.player.set_movement_locked(false)
		bh.player.global_position = Vector2(176.0, 94.0) # World (11.0m, 5.875m) on the stone steps approaching the arch!
		bh.player.facing_dir = Vector2.UP
		if is_instance_valid(bh.follower):
			bh.follower.global_position = Vector2(158.0, 108.0)

	if is_instance_valid(bh.hd2d_stage):
		bh.hd2d_stage._sync_all_actors(0.016)
		bh.hd2d_stage._snap_camera_to_player()

	await _wait_seconds(0.45)
	await _wait_frames(4)
	await _save_shot("13_hd2d_route_1_gate_final.png")

	bh.queue_free()
	await _wait_frames(2)
	get_tree().quit(0)


func _save_shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var full_path := ProjectSettings.globalize_path(OUT_DIR.path_join(filename))
	var err := img.save_png(full_path)
	print("[CAPTURE_ROUTE1_GATE] saved %s (%dx%d) err=%d" % [full_path, img.get_width(), img.get_height(), err])


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _wait_seconds(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
