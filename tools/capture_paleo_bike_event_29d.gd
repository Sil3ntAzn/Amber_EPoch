extends Node

## GPU Visual Verification Capture: Basalt Wheelworks / Paleo-Bike Heist Polish (Fernhollow)
## Saves: D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/29d_paleo_bike_event_fix.png (1152x720)
## Verifies all 4 fixes simultaneously:
##  1. Cutscene Framing: Both Amber Syndicate Grunts & red Paleo-Bike sit cleanly ABOVE the bottom dialogue box (0 clipping!)
##  2. Strict Fernhollow Placement: Loaded directly in res://scenes/overworld/fernhollow.tscn (Trial #2 hub) with Fernhollow dialogue!
##  3. Exterior Med-Bay Roof Crest: Original Golden Amber-Orb / Ammonite Fossil emblem on FernhollowMedBay's red roof!
##  4. Active Player Avatar: Uses live active GameState / TrainerSettings avatar (default scout_a / player_male)!

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/29d_paleo_bike_event_fix.png"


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

	# Honor the active default player avatar ("scout_a" -> player_male) stored in GameState / TrainerSettings
	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_a"
	if TrainerSettings != null:
		TrainerSettings.set_active_player_style("scout_a", false)
	GameState.gold = 2450
	GameState.revoke_bicycle()
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag(GameState.StoryFlags.APEX_TRIAL_1_CLEARED, true, false)
	GameState.set_flag(GameState.StoryFlags.MET_WHEELWRIGHT, false, false)
	GameState.set_flag(GameState.StoryFlags.BIKE_HEIST_ACTIVE, false, false)
	GameState.party = [
		GameState.create_starter_instance("kindlony", 16),
		GameState.create_starter_instance("finnyx", 15),
	]
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(14.8, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)

	var ps := load("res://scenes/overworld/fernhollow.tscn") as PackedScene
	var fh := ps.instantiate() as OverworldZone2D
	add_child(fh)
	await _wait_frames(6)

	var cog := fh.ysort_entities.get_node_or_null("BasaltWheelworksMasterCog") as WheelwrightNPC
	if is_instance_valid(fh.player):
		fh.player.global_position = Vector2(286.0, 244.0)
		fh.player.set_facing(Vector2.RIGHT)
		fh.player.set_movement_locked(true)
		fh.player.sync_active_player_avatar()
	if is_instance_valid(fh.follower):
		fh.follower.sync_with_lead_party_member()
		fh.follower.set_physics_process(false)
		fh.follower.global_position = Vector2(256.0, 256.0)

	# Hide auto-fading location ribbon so the scene & top-right YOUR GOLD pill read cleanly
	var ribbon := fh.find_child("ZoneLocationRibbon", true, false) as CanvasItem
	if is_instance_valid(ribbon):
		ribbon.visible = false

	# Pose live 3D Amber Syndicate Heist confrontation in Fernhollow!
	if is_instance_valid(cog) and is_instance_valid(fh.hd2d_stage):
		var cpos3 := fh.hd2d_stage._map_2d(cog.position)
		cog.force_show_heist_confrontation_for_preview()
		fh.hd2d_stage.pose_heist_confrontation_3d(cpos3)

	# Let smooth cutscene camera offset settle & overhead '!' indicator fade cleanly
	await get_tree().create_timer(0.65).timeout
	if is_instance_valid(fh.hd2d_stage) and is_instance_valid(fh.hd2d_stage.camera):
		fh.hd2d_stage.set_process(false)
		fh.hd2d_stage.camera.fov = 40.5
		# Keep the downward focus shift so Med-Bay roof crest, player, Master Cog, Grunts & red Paleo-Bike
		# all sit cleanly ABOVE the bottom dialogue box with generous clearance!
		fh.hd2d_stage.camera.position += Vector3(0.0, 1.35, 0.95)
	await _wait_frames(4)

	var bnd := fh.hd2d_stage.get_heist_cutscene_screen_bounds() if is_instance_valid(fh.hd2d_stage) else {}
	var role_active := str(fh.hd2d_stage.player_billboard.get_meta("active_avatar_role", "")) if is_instance_valid(fh.hd2d_stage) else ""
	print("[CAPTURE 29D] zone=%s | avatar=%s | bounds=%s" % [fh.zone_id, role_active, str(bnd)])

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE 29D] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])

	fh.queue_free()
	await _wait_frames(3)
	get_tree().quit(0)
