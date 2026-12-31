extends Node

## Verification & Visual Capture for Fernhollow Nighttime Polish & Team Talon Unification:
##   1. Unified villain faction speaker tag ("TEAM TALON GRUNT A" — zero "Amber Syndicate")
##   2. Fire-type follower (Kindlony) warm amber dusk/night PointLight2D + 3D tail-flame glow & halo
##   3. Widened (+18%) player nighttime ambient lantern radius illuminating both player & follower
## Saves:
##   D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/48d_fernhollow_night_polish.png (1152x720)

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/48d_fernhollow_night_polish.png"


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

	# 1. BootValidator check (0 errors required)
	var bv: Dictionary = BootValidator.run_validation(true)
	var bv_errs: int = int(bv.get("error_count", 1))
	print("[CAPTURE48D] BootValidator: %d errors (%d checks)" % [bv_errs, int(bv.get("checks_run", 0))])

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
	# Deep nighttime lighting (21:36) so warm town lanterns, widened player lantern & Kindlony's tail flame glow pop!
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(21.6, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)

	var ps := load("res://scenes/overworld/fernhollow.tscn") as PackedScene
	var fh := ps.instantiate() as OverworldZone2D
	add_child(fh)
	await _wait_frames(8)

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

	var ribbon := fh.find_child("ZoneLocationRibbon", true, false) as CanvasItem
	if is_instance_valid(ribbon):
		ribbon.visible = false

	# Pose live 3D Team Talon Heist confrontation in Fernhollow at Night!
	if is_instance_valid(cog) and is_instance_valid(fh.hd2d_stage):
		var cpos3 := fh.hd2d_stage._map_2d(cog.position)
		cog.force_show_heist_confrontation_for_preview()
		fh.hd2d_stage.pose_heist_confrontation_3d(cpos3)

	await get_tree().create_timer(0.45).timeout
	if is_instance_valid(fh.hd2d_stage) and is_instance_valid(fh.hd2d_stage.camera):
		fh.hd2d_stage._sync_time_of_day_visuals()
		fh.hd2d_stage.set_process(false)
		fh.hd2d_stage.camera.fov = 40.5
		fh.hd2d_stage.camera.position += Vector3(0.0, 1.35, 0.95)
	await _wait_frames(5)

	# Programmatic Checks
	var spk_txt := cog._speaker_lbl.text if (is_instance_valid(cog) and is_instance_valid(cog._speaker_lbl)) else ""
	var talon_tag_ok := spk_txt == "PRESERVATION SOCIETY GRUNT A" and not spk_txt.to_upper().contains("SOCIETY")

	var f_glow_2d_ok := (
		is_instance_valid(fh.follower)
		and fh.follower.is_fire_type_follower()
		and fh.follower.is_fire_glow_active()
	)
	var f_light_3d := fh.hd2d_stage._follower_fire_light if is_instance_valid(fh.hd2d_stage) else null
	var f_halo_3d := fh.hd2d_stage._follower_fire_halo if is_instance_valid(fh.hd2d_stage) else null
	var f_glow_3d_ok := (
		is_instance_valid(f_light_3d) and f_light_3d.visible and f_light_3d.light_energy > 0.5
		and is_instance_valid(f_halo_3d) and f_halo_3d.visible
	)

	var p_lan_2d := fh.player.get_ambient_lantern() if is_instance_valid(fh.player) else null
	var p_lan_2d_ok := is_instance_valid(p_lan_2d) and p_lan_2d.visible and fh.player.get_ambient_lantern_radius_px() >= 60.0
	var p_lan_3d := fh.hd2d_stage._player_lantern_light if is_instance_valid(fh.hd2d_stage) else null
	var p_lan_3d_ok := is_instance_valid(p_lan_3d) and p_lan_3d.visible and p_lan_3d.light_energy > 0.5 and p_lan_3d.omni_range >= 4.95

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var save_err := img.save_png(OUT_PATH)
	print("[CAPTURE48D] Saved %s (%dx%d) err=%d" % [OUT_PATH, img.get_width(), img.get_height(), save_err])
	print("[CAPTURE48D] speaker='%s' | f_glow_2d=%s f_glow_3d=%s | p_lan_2d=%s (r=%.1fpx) p_lan_3d=%s (r=%.2fm)" % [
		spk_txt, str(f_glow_2d_ok), str(f_glow_3d_ok), str(p_lan_2d_ok),
		fh.player.get_ambient_lantern_radius_px() if is_instance_valid(fh.player) else 0.0,
		str(p_lan_3d_ok), p_lan_3d.omni_range if is_instance_valid(p_lan_3d) else 0.0
	])

	var ok := bv_errs == 0 and talon_tag_ok and f_glow_2d_ok and f_glow_3d_ok and p_lan_2d_ok and p_lan_3d_ok and save_err == OK
	print("[CAPTURE48D] ALL_PASSED=%s" % str(ok))
	get_tree().quit(0 if ok else 1)
