extends Node

## GPU Visual Verification Capture: Basalt Wheelworks Paleo-Bike Quest (MISSION_PALEO_BIKE)
## Saves: D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/08b_hd2d_wheelworks_bike_quest.png
## Displays:
##  - Master Cog (crisp tinkerer Sprite3D with leather cap & brass goggles) at Basalt Wheelworks
##  - Parked Amber-Drive Paleo-Bike display prop right beside him on its timber stand
##  - Aurora & Kindlony standing cleanly in front of Master Cog
##  - The classic 1,000,000G Pokémon dialogue gag with [Buy: 1,000,000G] / [Too Rich For Me!] choice UI!

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/08b_hd2d_wheelworks_bike_quest.png"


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
	GameState.currency = 1500
	GameState.revoke_bicycle()
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag(GameState.StoryFlags.DEFEATED_VEX_R1, true, false)
	GameState.set_flag(GameState.StoryFlags.MET_WHEELWRIGHT, false, false)
	GameState.set_flag(GameState.StoryFlags.SYNDICATE_SPROCKET_RECOVERED, false, false)
	GameState.party = [
		GameState.create_starter_instance("kindlony", 8),
	]

	var ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := ps.instantiate() as OverworldZone2D
	add_child(bh)
	await _wait_frames(8)

	# Hide top-left location banner cleanly so Basalt Wheelworks stall & scenery read crisply
	var ribbon := bh.find_child("ZoneLocationRibbon", true, false) as Control
	if is_instance_valid(ribbon):
		ribbon.visible = false

	# Position Aurora & Kindlony cleanly facing Master Cog at Basalt Wheelworks (468, 126) on the sunlit NE Overlook!
	if is_instance_valid(bh.player):
		bh.player.global_position = Vector2(468.0, 154.0)
		bh.player.set_facing(Vector2.UP)
		bh.player.set_movement_locked(true)
	if is_instance_valid(bh.follower):
		bh.follower.sync_with_lead_party_member()
		bh.follower.set_physics_process(false)
		bh.follower.global_position = Vector2(446.0, 158.0)

	if is_instance_valid(bh.hd2d_stage):
		bh.hd2d_stage._sync_all_actors(0.0)
		bh.hd2d_stage._snap_camera_to_player()

	# Open Master Cog's 1,000,000G dialogue choice cleanly!
	var cog := bh.ysort_entities.get_node_or_null("BasaltWheelworksMasterCog") as WheelwrightNPC
	if is_instance_valid(cog):
		cog._active_player = bh.player
		cog.force_show_1m_gag_choice_for_preview()

	await _wait_frames(10)

	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE 08b] Saved %s (%dx%d) | ChoiceOpen=%s" % [OUT_PATH, img.get_width(), img.get_height(), str(is_instance_valid(cog) and cog.is_choice_open())])

	bh.queue_free()
	await _wait_frames(3)
	get_tree().quit(0)
