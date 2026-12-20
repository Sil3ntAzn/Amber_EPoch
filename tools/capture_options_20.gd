extends Node

## GPU Visual Verification Capture: Classic Pokémon HD-2D Options Menu
## Saves:
##  - D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/20_options_menu.png (1152x720)

const OUT_20 := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/20_options_menu.png"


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
		TimeOfDayManager.set_world_time(17.4, true)
	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_b"
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	GameState.party = [
		GameState.create_starter_instance("kindlony", 8),
	]

	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := bh_ps.instantiate() as OverworldZone2D
	add_child(bh)
	await _wait_frames(8)

	var rib := bh.find_child("ZoneLocationRibbon", true, false) as Control
	if is_instance_valid(rib):
		rib.visible = false
	if is_instance_valid(bh.player):
		bh.player.global_position = Vector2(352.0, 292.0)
		bh.player.set_facing(Vector2.DOWN)
		bh.player.set_movement_locked(true)
	if is_instance_valid(bh.follower):
		bh.follower.sync_with_lead_party_member()
		bh.follower.set_physics_process(false)
		bh.follower.global_position = Vector2(328.0, 294.0)
	if is_instance_valid(bh.hd2d_stage):
		bh.hd2d_stage._sync_all_actors(0.0)
		bh.hd2d_stage._snap_camera_to_player()

	# Open our crisp HD-2D OptionsMenu cleanly over live sunlit Basalt Haven!
	var opt_ps := load("res://ui/options_menu.tscn") as PackedScene
	var opt := opt_ps.instantiate() as OptionsMenu
	add_child(opt)
	await _wait_frames(20)

	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_20)
	print("[CAPTURE 20] Saved %s (%dx%d)" % [OUT_20, img.get_width(), img.get_height()])

	opt.queue_free()
	bh.queue_free()
	await _wait_frames(4)
	get_tree().quit(0)
