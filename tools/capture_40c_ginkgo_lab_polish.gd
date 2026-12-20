extends Node

## Verification & Visual Capture for Professor Ginkgo's Lab Polish:
##   1. Crisp pixel-art Poké Balls on elemental pedestals + rising Fire/Grass/Water elemental particles
##   2. Diagonal pixel-art aquarium glass reflection/sheen + soft cool-cyan light spill onto rear table edge
##   3. Bottom-right potted fern nudged cleanly clear of the resting creature on the crimson cushion
##   4. Bottom controls bar horizontally centered at bottom of screen
## Saves: D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/40c_ginkgo_lab_polish.png (1152x720)

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/40c_ginkgo_lab_polish.png"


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
	var bv := BootValidator.run_validation(false)
	var bv_errs := int(bv.get("error_count", 1))
	print("[CAPTURE40C] BootValidator: %d errors (%d checks)" % [bv_errs, int(bv.get("checks_run", 0))])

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

	# Hide auto-fading lab entry banner so upper mezzanine & windows read cleanly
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

	# A. Verify 3 starter pixel-art Poké Balls + elemental rings + rising elemental particles
	var pokeballs_and_particles_ok := true
	for sp_id in ["kindlony", "cycylo", "finnyx"]:
		var orb_r := stg.find_child("StarterOrb3D_" + sp_id, true, false) as Node3D
		var orb_sp := orb_r.get_node_or_null("StarterAmberOrbSprite3D") as Sprite3D if is_instance_valid(orb_r) else null
		var pt := orb_r.get_node_or_null("StarterElementalParticles_" + sp_id) as CPUParticles3D if is_instance_valid(orb_r) else null
		var ring := stg.find_child("ElementalPedestalRing_" + sp_id, true, false) as MeshInstance3D
		if (
			not is_instance_valid(orb_sp)
			or orb_sp.texture == null
			or not str(orb_sp.texture.resource_path).ends_with("lab_starter_pokeball.png")
			or orb_sp.texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST
			or not is_instance_valid(ring)
			or not is_instance_valid(pt)
			or not pt.emitting
		):
			pokeballs_and_particles_ok = false

	# B. Verify aquarium diagonal glass sheen & cool-cyan light spill
	var aq_glass := stg.find_child("AquariumGlassSheenOverlay", true, false) as MeshInstance3D
	var aq_mat := aq_glass.material_override as StandardMaterial3D if is_instance_valid(aq_glass) else null
	var aq_spill := stg.find_child("AquariumCoolSpillLight", true, false) as OmniLight3D
	var aquarium_ok := (
		is_instance_valid(aq_glass)
		and aq_mat != null
		and aq_mat.albedo_texture != null
		and str(aq_mat.albedo_texture.resource_path).ends_with("lab_aquarium_glass_sheen.png")
		and aq_mat.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST
		and is_instance_valid(aq_spill)
		and aq_spill.light_color.b > aq_spill.light_color.r
	)

	# C. Verify bottom-right potted fern moved clear of cushion creature (x >= 2.65 vs cushion x = 1.75)
	var fern_se := stg.find_child("LabPottedFern_SE", true, false) as Node3D
	var fern_clear_ok := is_instance_valid(fern_se) and fern_se.position.x >= 2.65

	# D. Verify bottom controls bar is horizontally centered
	var hint_bar := lab.find_child("ControlHintRibbon", true, false) as PanelContainer
	var hint_rect := hint_bar.get_global_rect() if is_instance_valid(hint_bar) else Rect2()
	var hint_ctr_x := hint_rect.position.x + hint_rect.size.x * 0.5
	var vp_ctr_x := get_viewport().get_visible_rect().size.x * 0.5
	# Logical 384px viewport center = 192.0 (or live visible_rect center)
	var hint_centered_ok := (
		is_instance_valid(hint_bar)
		and hint_bar.visible
		and (absf(hint_ctr_x - 192.0) <= 2.5 or absf(hint_ctr_x - vp_ctr_x) <= 2.5)
	)

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE40C] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])

	var checks := {
		"boot_validator_zero_errors": bv_errs == 0,
		"starter_pokeballs_and_rising_particles": pokeballs_and_particles_ok,
		"aquarium_glass_sheen_and_cyan_spill": aquarium_ok,
		"bottom_right_fern_clear_of_cushion": fern_clear_ok,
		"bottom_controls_bar_centered": hint_centered_ok,
	}
	var failed: Array[String] = []
	for k in checks.keys():
		if not bool(checks[k]):
			failed.append(k)
	print("[CAPTURE40C] fern_se_x=%.2f | hint_rect=%s (ctr=%.1f)" % [
		fern_se.position.x if is_instance_valid(fern_se) else -1.0,
		str(hint_rect),
		hint_ctr_x,
	])
	print("[CAPTURE40C] Checks: %s" % JSON.stringify(checks))
	if failed.is_empty():
		print("[CAPTURE40C] ALL CHECKS PASSED")
	else:
		print("[CAPTURE40C] FAILED: %s" % ", ".join(failed))

	lab.queue_free()
	await _wait_frames(2)
	get_tree().quit(0 if failed.is_empty() else 1)
