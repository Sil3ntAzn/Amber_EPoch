extends Node

## Verification & Visual Capture for Professor Ginkgo's Lab Polish:
##   1. High-density Prof. Ginkgo overworld walk sheet matching OverworldPlayer & Rival Vex pixel density,
##      facial detail, and crisp dark charcoal-indigo outline contrasting cleanly against the bright aquarium
##   2. Three starter Poké Balls scaled down ~15% (0.41m -> 0.348m) resting proportionally on their illuminated pedestals
## Saves:
##   D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/48f_ginkgo_lab_polish.png (1152x720)

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/48f_ginkgo_lab_polish.png"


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

	# 1. BootValidator (0 errors required)
	var bv := BootValidator.run_validation(true)
	var bv_errs := int(bv.get("error_count", 1))
	print("[CAPTURE48F] BootValidator: %d errors (%d checks)" % [bv_errs, int(bv.get("checks_run", 0))])

	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_a"
	if TrainerSettings != null:
		TrainerSettings.set_active_player_style("scout_a", false)
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, false, false)
	GameState.set_flag("lab_intro_seen", true, false)
	GameState.party = []
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(16.6, true)

	var lab_ps := load("res://overworld/valencius_lab_interior.tscn") as PackedScene
	var lab := lab_ps.instantiate() as ValenciusLabInterior
	add_child(lab)
	await _wait_frames(10)

	var lab_ribbon := lab.find_child("ZoneLocationRibbon", true, false) as ZoneBannerRibbon
	if is_instance_valid(lab_ribbon):
		lab_ribbon.is_faded_out = true
		lab_ribbon.visible = false

	if is_instance_valid(lab.player):
		lab.player.global_position = Vector2(0.0, 56.0)
		lab.player.set_facing(Vector2.UP)
		lab.player.set_movement_locked(true)
		lab.player.sync_active_player_avatar()

	await _wait_frames(28)

	var stg := lab.hd2d_stage

	# A. Verify Prof. Ginkgo billboard uses updated 320x320 crisp nearest-neighbor walk sheet!
	var prof_bb := stg.prof_billboard if is_instance_valid(stg) else null
	var prof_tex := prof_bb.sprite.texture if (is_instance_valid(prof_bb) and is_instance_valid(prof_bb.sprite)) else null
	var prof_ok := (
		is_instance_valid(prof_bb)
		and prof_tex != null
		and prof_tex.get_size() == Vector2(320.0, 320.0)
		and prof_bb.sprite.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST
	)

	# B. Verify 3 starter Poké Balls scaled down ~15% (~0.348m tall) and cleanly seated on pedestals!
	var balls_scaled_ok := true
	var ball_heights: Array[float] = []
	for sp_id in ["kindlony", "cycylo", "finnyx"]:
		var orb_r := stg.find_child("StarterOrb3D_" + sp_id, true, false) as Node3D
		var orb_sp := orb_r.get_node_or_null("StarterAmberOrbSprite3D") as Sprite3D if is_instance_valid(orb_r) else null
		if not is_instance_valid(orb_sp) or orb_sp.texture == null:
			balls_scaled_ok = false
			continue
		var h_m := orb_sp.pixel_size * float(orb_sp.texture.get_height())
		ball_heights.append(h_m)
		if h_m < 0.32 or h_m > 0.37 or orb_sp.texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST:
			balls_scaled_ok = false

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var save_err := img.save_png(OUT_PATH)
	print("[CAPTURE48F] Saved %s (%dx%d) err=%d" % [OUT_PATH, img.get_width(), img.get_height(), save_err])
	print("[CAPTURE48F] prof_ok=%s balls_scaled_ok=%s ball_heights_m=%s" % [str(prof_ok), str(balls_scaled_ok), str(ball_heights)])

	var ok := bv_errs == 0 and prof_ok and balls_scaled_ok and save_err == OK
	print("[CAPTURE48F] ALL_PASSED=%s" % str(ok))
	lab.queue_free()
	await _wait_frames(2)
	get_tree().quit(0 if ok else 1)
