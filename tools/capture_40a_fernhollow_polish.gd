extends Node

## Verification & Visual Capture for Fernhollow Overworld Polish Pass:
##   1. Non-colliding HD-2D ground scatter (grass tufts, small prehistoric ferns, mossy pebbles)
##   2. Improved Wheelworks stall, Paleo-Bike & Amber Syndicate Grunt spacing + player-approach facing
##   3. Upgraded carved-basalt & aged-bronze Med-Bay Poké Ball emblem with glowing center button
## Saves:
##   D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/40a_fernhollow_overworld_polish.png (daylight, 1152x720)
##   D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/40a_fernhollow_dusk_glow_check.png  (dusk glow sanity check)

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/40a_fernhollow_overworld_polish.png"
const OUT_DUSK_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/40a_fernhollow_dusk_glow_check.png"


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
	print("[CAPTURE40A] BootValidator: %d errors (%d checks)" % [bv_errs, int(bv.get("checks_run", 0))])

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

	var ribbon := fh.find_child("ZoneLocationRibbon", true, false) as CanvasItem
	if is_instance_valid(ribbon):
		ribbon.visible = false

	# Pose live 3D Amber Syndicate Heist confrontation in Fernhollow!
	if is_instance_valid(cog) and is_instance_valid(fh.hd2d_stage):
		var cpos3 := fh.hd2d_stage._map_2d(cog.position)
		cog.force_show_heist_confrontation_for_preview()
		fh.hd2d_stage.pose_heist_confrontation_3d(cpos3)

	await get_tree().create_timer(0.45).timeout
	if is_instance_valid(fh.hd2d_stage) and is_instance_valid(fh.hd2d_stage.camera):
		fh.hd2d_stage.set_process(false)
		fh.hd2d_stage.camera.fov = 40.5
		fh.hd2d_stage.camera.position += Vector3(0.0, 1.35, 0.95)
	await _wait_frames(4)

	# --- Automated Verification Checks ---
	# A. Fernhollow HD-2D non-colliding ground detail scatter
	var scatter_root := fh.hd2d_stage.get_node_or_null("FernhollowGroundDetails") as Node3D
	var scatter_count := 0
	var scatter_has_colliders := false
	var tuft_count := 0
	var fern_count := 0
	var pebble_count := 0
	if is_instance_valid(scatter_root):
		for ch in scatter_root.get_children():
			if ch is Sprite3D:
				scatter_count += 1
				if ch.name.begins_with("FernhollowTuft_"):
					tuft_count += 1
				elif ch.name.begins_with("FernhollowFern_"):
					fern_count += 1
				elif ch.name.begins_with("FernhollowPebbles_"):
					pebble_count += 1
			if ch is CollisionObject3D or ch.find_child("CollisionShape3D", true, false) != null:
				scatter_has_colliders = true
	var scatter_ok := (
		is_instance_valid(scatter_root)
		and scatter_count >= 40
		and tuft_count >= 12
		and fern_count >= 8
		and pebble_count >= 6
		and not scatter_has_colliders
	)

	# B. Improved Stall, Bike & Grunt Spacing + Player-Approach Facing
	var bnd := fh.hd2d_stage.get_heist_cutscene_screen_bounds() if is_instance_valid(fh.hd2d_stage) else {}
	var ga := fh.hd2d_stage._heist_cutscene_ga
	var gb := fh.hd2d_stage._heist_cutscene_gb
	var bk := fh.hd2d_stage._heist_cutscene_bike
	var grunt_sep := absf(gb.position.x - ga.position.x) if (is_instance_valid(ga) and is_instance_valid(gb)) else 0.0
	var ga_yaw := ga.sprite.rotation_degrees.y if (is_instance_valid(ga) and is_instance_valid(ga.sprite)) else 0.0
	var gb_yaw := gb.sprite.rotation_degrees.y if (is_instance_valid(gb) and is_instance_valid(gb.sprite)) else 0.0
	var spacing_and_facing_ok := (
		bool(bnd.get("active", false))
		and float(bnd.get("max_foot_y", 999.0)) < 162.0
		and is_instance_valid(ga) and is_instance_valid(gb) and is_instance_valid(bk)
		and grunt_sep >= 2.25
		and bk.position.x > ga.position.x + 0.85
		and gb.position.x > bk.position.x + 0.85
		and bk.position.z > ga.position.z and bk.position.z > gb.position.z
		and ga_yaw < -4.0 and gb_yaw < -4.0
	)

	# C. Upgraded Med-Bay Poké Ball Crest + Center Button Glow Light
	var med_crest_ok := false
	for m in fh.hd2d_stage.medbay_exteriors:
		if is_instance_valid(m):
			var sign_nd := m.get_node_or_null("AmberCrestSign") as Sprite3D
			var glow_nd := m.get_node_or_null("CrestButtonGlowLight") as OmniLight3D
			var mat := sign_nd.material_override as StandardMaterial3D if is_instance_valid(sign_nd) else null
			if is_instance_valid(sign_nd) and is_instance_valid(glow_nd) and mat != null and mat.emission_enabled and mat.emission_texture != null:
				med_crest_ok = true
				break

	# Capture primary daylight polished screenshot
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE40A] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])

	# Capture secondary dusk sanity check to confirm center button emissive glow pops at dusk/night!
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(19.4, true)
	if is_instance_valid(fh.hd2d_stage):
		fh.hd2d_stage.set_process(true)
	await _wait_frames(8)
	if is_instance_valid(fh.hd2d_stage) and is_instance_valid(fh.hd2d_stage.camera):
		fh.hd2d_stage.set_process(false)
		fh.hd2d_stage.camera.fov = 40.5
		fh.hd2d_stage.camera.position += Vector3(0.0, 1.35, 0.95)
	await _wait_frames(4)
	await RenderingServer.frame_post_draw
	var img_dusk := get_viewport().get_texture().get_image()
	img_dusk.save_png(OUT_DUSK_PATH)
	print("[CAPTURE40A] Saved %s (%dx%d)" % [OUT_DUSK_PATH, img_dusk.get_width(), img_dusk.get_height()])

	var checks := {
		"boot_validator_zero_errors": bv_errs == 0,
		"fernhollow_ground_scatter_non_colliding": scatter_ok,
		"stall_bike_grunt_spacing_and_approach_facing": spacing_and_facing_ok,
		"medbay_pokeball_crest_and_button_glow": med_crest_ok,
	}
	var failed: Array[String] = []
	for k in checks.keys():
		if not bool(checks[k]):
			failed.append(k)
	print("[CAPTURE40A] Scatter counts: total=%d (tufts=%d, ferns=%d, pebbles=%d) | grunt_sep=%.2fm | yaw=(%.1f, %.1f) | max_foot_y=%.1f" % [
		scatter_count, tuft_count, fern_count, pebble_count, grunt_sep, ga_yaw, gb_yaw, float(bnd.get("max_foot_y", 999.0))
	])
	print("[CAPTURE40A] Checks: %s" % JSON.stringify(checks))
	if failed.is_empty():
		print("[CAPTURE40A] ALL CHECKS PASSED")
	else:
		print("[CAPTURE40A] FAILED: %s" % ", ".join(failed))

	get_tree().quit(0 if failed.is_empty() else 1)
