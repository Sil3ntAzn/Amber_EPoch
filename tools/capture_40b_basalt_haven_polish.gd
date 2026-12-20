extends Node

## Verification & Visual Capture for Basalt Haven Overworld & Location Banner Polish:
##   1. Carved-basalt (#1A1B20) & aged-bronze (#8C6239) top-left Location Banner (BASALT HAVEN / TRIASSIC BASIN)
##   2. Low-contrast non-colliding grass tufts, wild clover patches & mossy pebbles dappling open lawns
##   3. Grounded Color(0,0,0,0.45) contact shadows under crates, barrel, fence posts & 4 roaming creatures +
##      gentle vertical gradient / ambient occlusion on the house's red tile roof
## Saves: D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/40b_basalt_haven_overworld_polish.png (1152x720)

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/40b_basalt_haven_overworld_polish.png"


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
	print("[CAPTURE40B] BootValidator: %d errors (%d checks)" % [bv_errs, int(bv.get("checks_run", 0))])

	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_a"
	if TrainerSettings != null:
		TrainerSettings.set_active_player_style("scout_a", false)
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.active_lure_steps = 0
	GameState.active_repel_steps = 0
	GameState.party = [
		GameState.create_starter_instance("kindlony", 6),
	]
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(15.2, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)

	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := bh_ps.instantiate() as OverworldZone2D
	add_child(bh)
	await _wait_frames(8)

	if is_instance_valid(bh.player):
		bh.player.global_position = Vector2(176.0, 422.0)
		bh.player.set_facing(Vector2.DOWN)
		bh.player.set_movement_locked(true)
		bh.player.sync_active_player_avatar()
	if is_instance_valid(bh.follower):
		bh.follower.sync_with_lead_party_member()
		bh.follower.set_physics_process(false)
		bh.follower.global_position = Vector2(194.0, 424.0)

	# Let ZoneLocationRibbon complete its 0.25s slide-in cleanly
	await get_tree().create_timer(0.45).timeout
	await _wait_frames(4)

	# Frame Player's House & front yard identically to 31h so every polish improvement reads clearly!
	if is_instance_valid(bh.hd2d_stage) and is_instance_valid(bh.hd2d_stage.camera):
		bh.hd2d_stage.set_process(false)
		var house_ctr3 := bh.hd2d_stage._map_2d(Vector2(170.0, 392.0))
		bh.hd2d_stage.camera.fov = 38.0
		bh.hd2d_stage.camera.position = house_ctr3 + Vector3(0.0, 6.2, 7.6)
		bh.hd2d_stage.camera.look_at(house_ctr3 + Vector3(0.0, 0.9, 0.2), Vector3.UP)
	await _wait_frames(5)

	# --- Automated Verification Checks ---
	# A. Top-left carved-basalt & aged-bronze Location Banner
	var bh_ribbon := bh.find_child("ZoneLocationRibbon", true, false) as ZoneBannerRibbon
	var frame_panel := bh_ribbon.find_child("LocationBasaltFrame", true, false) as Panel if is_instance_valid(bh_ribbon) else null
	var frame_sb := frame_panel.get_theme_stylebox("panel") as StyleBoxFlat if is_instance_valid(frame_panel) else null
	var banner_ok := (
		is_instance_valid(bh_ribbon)
		and bh_ribbon.visible
		and bh_ribbon.modulate.a > 0.85
		and bh_ribbon.title_text == "BASALT HAVEN"
		and bh_ribbon.subtitle_text == "TRIASSIC BASIN"
		and is_instance_valid(frame_panel)
		and frame_sb != null
		and frame_sb.bg_color.is_equal_approx(Color(0.102, 0.106, 0.125, 0.96))
		and frame_sb.border_color.is_equal_approx(Color("#8C6239"))
		and bh_ribbon.find_child("LocationDropShadow", true, false) != null
		and bh_ribbon.find_child("LocationBasaltRivets", true, false) != null
		and bh_ribbon.find_child("TimeOfDayPhaseIcon", true, false) != null
	)

	# B. Basalt Haven low-contrast non-colliding foliage dapple scatter
	var scatter_root := bh.hd2d_stage.get_node_or_null("BasaltHavenGroundDetails") as Node3D
	var total_sc := 0
	var tuft_cnt := 0
	var clover_cnt := 0
	var pebble_cnt := 0
	var has_col := false
	if is_instance_valid(scatter_root):
		for ch in scatter_root.get_children():
			if ch is Sprite3D:
				total_sc += 1
				if ch.name.begins_with("BasaltHavenTuft_"):
					tuft_cnt += 1
				elif ch.name.begins_with("BasaltHavenClover_"):
					clover_cnt += 1
				elif ch.name.begins_with("BasaltHavenPebbles_"):
					pebble_cnt += 1
			if ch is CollisionObject3D or ch.find_child("CollisionShape3D", true, false) != null:
				has_col = true
	var scatter_ok := (
		is_instance_valid(scatter_root)
		and total_sc >= 45
		and tuft_cnt >= 15
		and clover_cnt >= 10
		and pebble_cnt >= 6
		and not has_col
	)

	# C. Contact Shadows (crates, barrel, fence posts & 4 roaming creatures)
	var crate_sh := bh.hd2d_stage.find_child("CrateContactShadow", true, false) as MeshInstance3D
	var barrel_sh := bh.hd2d_stage.find_child("BarrelContactShadow", true, false) as MeshInstance3D
	var fence_sh := bh.hd2d_stage.find_child("FencePostContactShadow_0", true, false) as MeshInstance3D
	var arch_bb := bh.hd2d_stage.find_child("HD2DAmbientCritter_AmbientGardenArchaeoPlume", true, false) as HD2DSpriteBillboard
	var trilo_bb := bh.hd2d_stage.find_child("HD2DAmbientCritter_AmbientPorchTrilobug", true, false) as HD2DSpriteBillboard
	var micro_bb := bh.hd2d_stage.find_child("HD2DAmbientCritter_AmbientFlowerboxMicrorapt", true, false) as HD2DSpriteBillboard
	var fol_bb := bh.hd2d_stage.follower_billboard
	var shadows_ok := (
		is_instance_valid(crate_sh) and is_instance_valid(barrel_sh) and is_instance_valid(fence_sh)
		and is_instance_valid(arch_bb) and is_instance_valid(arch_bb.shadow_decal) and arch_bb.shadow_decal.visible
		and is_instance_valid(trilo_bb) and is_instance_valid(trilo_bb.shadow_decal) and trilo_bb.shadow_decal.visible
		and is_instance_valid(micro_bb) and is_instance_valid(micro_bb.shadow_decal) and micro_bb.shadow_decal.visible
		and is_instance_valid(fol_bb) and is_instance_valid(fol_bb.shadow_decal) and fol_bb.shadow_decal.visible
	)

	# D. Progressive House Red Tile Roof Vertical Shading & Eave AO
	var rt1 := bh.hd2d_stage.find_child("HouseRoofTier1Eave", true, false) as MeshInstance3D
	var rt4 := bh.hd2d_stage.find_child("HouseRoofTier4Ridge", true, false) as MeshInstance3D
	var eave_ao := bh.hd2d_stage.find_child("RoofEaveAOTrim", true, false) as MeshInstance3D
	var m1 := rt1.material_override as StandardMaterial3D if is_instance_valid(rt1) else null
	var m4 := rt4.material_override as StandardMaterial3D if is_instance_valid(rt4) else null
	var roof_ok := (
		is_instance_valid(rt1) and is_instance_valid(rt4) and is_instance_valid(eave_ao)
		and m1 != null and m4 != null
		and m1.albedo_color.r < m4.albedo_color.r - 0.10
	)

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE40B] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])

	var checks := {
		"boot_validator_zero_errors": bv_errs == 0,
		"location_banner_carved_basalt_frame": banner_ok,
		"basalt_haven_lawn_dapple_non_colliding": scatter_ok,
		"grounded_contact_shadows_props_and_4_creatures": shadows_ok,
		"house_roof_vertical_gradient_and_eave_ao": roof_ok,
	}
	var failed: Array[String] = []
	for k in checks.keys():
		if not bool(checks[k]):
			failed.append(k)
	print("[CAPTURE40B] Scatter: total=%d (tufts=%d, clover=%d, pebbles=%d) | roof_eave_r=%.3f < ridge_r=%.3f" % [
		total_sc, tuft_cnt, clover_cnt, pebble_cnt,
		m1.albedo_color.r if m1 != null else -1.0,
		m4.albedo_color.r if m4 != null else -1.0,
	])
	print("[CAPTURE40B] Checks: %s" % JSON.stringify(checks))
	if failed.is_empty():
		print("[CAPTURE40B] ALL CHECKS PASSED")
	else:
		print("[CAPTURE40B] FAILED: %s" % ", ".join(failed))

	get_tree().quit(0 if failed.is_empty() else 1)
