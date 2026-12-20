extends Node

## Verification & Visual Capture for Fernhollow Dialogue, YOUR GOLD Pill & Paleo-Bike Framing Polish
## Saves: D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/31g_fernhollow_dialogue_polish.png (1152x720)

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/31g_fernhollow_dialogue_polish.png"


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
	var bv: Dictionary = BootValidator.run_validation(false)
	var bv_errs: int = int(bv.get("error_count", 1))
	print("[CAPTURE31G] BootValidator: %d errors (%d checks)" % [bv_errs, int(bv.get("checks_run", 0))])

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

	await get_tree().create_timer(0.55).timeout
	if is_instance_valid(fh.hd2d_stage) and is_instance_valid(fh.hd2d_stage.camera):
		fh.hd2d_stage.set_process(false)
		fh.hd2d_stage.camera.fov = 40.5
		fh.hd2d_stage.camera.position += Vector3(0.0, 1.35, 0.95)
	await _wait_frames(4)

	# --- Automated Verification Checks ---
	var hints_hidden := true
	for n in get_tree().get_nodes_in_group("overworld_hint_bar"):
		if n is CanvasItem and (n as CanvasItem).visible:
			hints_hidden = false

	var dlg_panel := cog.find_child("WheelwrightDialoguePanel", true, false) as PanelContainer
	var por_frame := cog.find_child("WheelwrightPortraitFrame", true, false) as PanelContainer
	var caret := cog.find_child("DialogueContinueCaret", true, false) as Control
	var wallet_pill := cog.find_child("WheelwrightWalletPill", true, false) as PanelContainer
	var coin_icon := cog.find_child("GoldCoinIcon", true, false) as TextureRect

	var dlg_rect := dlg_panel.get_global_rect() if is_instance_valid(dlg_panel) else Rect2()
	var caret_rect := caret.get_global_rect() if is_instance_valid(caret) else Rect2()
	var wallet_rect := wallet_pill.get_global_rect() if is_instance_valid(wallet_pill) else Rect2()

	# Verify caret actually sits in bottom-right quadrant of dialogue box (NOT top-right header!)
	var caret_bottom_right_ok := (
		is_instance_valid(caret)
		and caret.visible
		and caret_rect.position.y > dlg_rect.position.y + dlg_rect.size.y * 0.55
		and caret_rect.end.x > dlg_rect.end.x - 24.0
		and caret_rect.end.x <= dlg_rect.end.x
	)
	# Verify bobbing over 0.25s
	var caret_y0 := caret.offset_bottom if is_instance_valid(caret) else 0.0
	await get_tree().create_timer(0.22).timeout
	var caret_y1 := caret.offset_bottom if is_instance_valid(caret) else 0.0
	var caret_bobbing_ok := absf(caret_y1 - caret_y0) > 0.15

	# Verify shrink-wrapped gold pill + crisp 16x16 coin icon
	var coin_tex_ok := is_instance_valid(coin_icon) and coin_icon.texture != null and coin_icon.texture.get_width() == 16 and coin_icon.texture.get_height() == 16
	var wallet_shrink_ok := (
		is_instance_valid(wallet_pill)
		and wallet_pill.visible
		and wallet_pill.custom_minimum_size.x == 0.0
		and wallet_pill.size_flags_horizontal == Control.SIZE_SHRINK_END
		and wallet_rect.size.x < 134.0
		and wallet_rect.end.x <= 376.0
	)
	var basalt_frames_ok := (
		is_instance_valid(dlg_panel) and bool(dlg_panel.get_meta("_basalt_frame_bound", false))
		and is_instance_valid(por_frame) and por_frame.get_node_or_null("PortraitBasaltDoubleTrim") != null
		and is_instance_valid(wallet_pill) and bool(wallet_pill.get_meta("_basalt_frame_bound", false))
	)

	# Verify Grunt A & Grunt B flanking separation & unobstructed Paleo-Bike cleanly above dialogue box!
	var bnd := fh.hd2d_stage.get_heist_cutscene_screen_bounds() if is_instance_valid(fh.hd2d_stage) else {}
	var ga := fh.hd2d_stage._heist_cutscene_ga
	var gb := fh.hd2d_stage._heist_cutscene_gb
	var bk := fh.hd2d_stage._heist_cutscene_bike
	var bike_framed_ok := (
		bool(bnd.get("active", false))
		and float(bnd.get("max_foot_y", 999.0)) < 162.0
		and is_instance_valid(ga) and is_instance_valid(gb) and is_instance_valid(bk)
		and absf(gb.position.x - ga.position.x) >= 1.90
		and bk.position.x > ga.position.x and bk.position.x < gb.position.x
		and bk.position.z > ga.position.z and bk.position.z > gb.position.z
	)

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE31G] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])

	var checks := {
		"boot_validator_zero_errors": bv_errs == 0,
		"control_strip_hidden_during_dialogue": hints_hidden,
		"caret_bottom_right_and_bobbing": caret_bottom_right_ok and caret_bobbing_ok,
		"wallet_shrink_wrapped_with_16x16_coin": wallet_shrink_ok and coin_tex_ok,
		"carved_basalt_double_border_rivets": basalt_frames_ok,
		"paleo_bike_unobstructed_between_grunts": bike_framed_ok,
	}
	var failed: Array[String] = []
	for k in checks.keys():
		if not bool(checks[k]):
			failed.append(k)
	print("[CAPTURE31G] Checks: %s" % JSON.stringify(checks))
	print("[CAPTURE31G] Metrics: wallet_rect=%s caret_rect=%s dlg_rect=%s bounds=%s" % [str(wallet_rect), str(caret_rect), str(dlg_rect), str(bnd)])

	fh.queue_free()
	await _wait_frames(3)
	if failed.is_empty():
		print("[CAPTURE31G] ALL CHECKS PASSED!")
		get_tree().quit(0)
	else:
		push_error("[CAPTURE31G] FAILED CHECKS: %s" % ", ".join(failed))
		get_tree().quit(1)
