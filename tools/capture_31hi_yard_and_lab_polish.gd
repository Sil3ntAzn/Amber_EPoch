extends Node

## GPU Visual Verification & BootValidator Capture:
##   1. Home / Front Yard Overworld Polish -> _visual_check/31h_home_yard_polish.png (1152x720)
##   2. Professor's Lab Interior Polish    -> _visual_check/31i_professors_lab_polish.png (1152x720)

const OUT_YARD := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/31h_home_yard_polish.png"
const OUT_LAB  := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/31i_professors_lab_polish.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_all")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_all() -> void:
	var win := get_window()
	if win != null:
		win.size = Vector2i(1152, 720)
	await _wait_frames(3)

	# 0. BootValidator (must pass with 0 errors!)
	var bv := BootValidator.run_validation(false)
	var err_cnt := int(bv.get("error_count", -1))
	var chk_cnt := int(bv.get("checks_run", 0))
	print("[VERIFY 31HI] BootValidator: errors=%d checks=%d" % [err_cnt, chk_cnt])
	var all_ok := (err_cnt == 0)

	# ==========================================================================
	# 1. HOME / FRONT YARD OVERWORLD POLISH (basalt_haven.tscn)
	# ==========================================================================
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

	# Let ZoneLocationRibbon finish its crisp 0.25s slide-in and confirm it renders visibly in exterior!
	await get_tree().create_timer(0.45).timeout
	await _wait_frames(4)

	var bh_ribbon := bh.find_child("ZoneLocationRibbon", true, false) as ZoneBannerRibbon
	var ribbon_visible_ext := is_instance_valid(bh_ribbon) and bh_ribbon.visible and bh_ribbon.modulate.a > 0.85
	var ribbon_has_icon := is_instance_valid(bh_ribbon) and bh_ribbon.find_child("TimeOfDayPhaseIcon", true, false) != null
	print("[VERIFY 31H] Top-Left Location Plate visible=%s alpha=%.2f has_phase_icon=%s title=%s" % [
		str(ribbon_visible_ext), bh_ribbon.modulate.a if is_instance_valid(bh_ribbon) else -1.0,
		str(ribbon_has_icon), bh_ribbon.title_text if is_instance_valid(bh_ribbon) else ""
	])

	# Verify contact shadows on outer dinos (ArchaeoPlume on grass, Microrapt hovering on cobbles)
	var micro_bb := bh.hd2d_stage.find_child("HD2DAmbientCritter_AmbientFlowerboxMicrorapt", true, false) as HD2DSpriteBillboard
	var arch_bb  := bh.hd2d_stage.find_child("HD2DAmbientCritter_AmbientGardenArchaeoPlume", true, false) as HD2DSpriteBillboard
	var micro_shadow_ok := (
		is_instance_valid(micro_bb)
		and is_instance_valid(micro_bb.shadow_decal)
		and micro_bb.position.y >= 0.062
		and micro_bb.hover_lift_m >= 0.08
		and micro_bb.shadow_scale_mult.x < 0.85
	)
	var arch_shadow_ok := (
		is_instance_valid(arch_bb)
		and is_instance_valid(arch_bb.shadow_decal)
		and arch_bb.shadow_decal.visible
	)
	print("[VERIFY 31H] Yard Dino Shadows: microrapt_ok=%s(y=%.3f lift=%.2f) archaeoplume_ok=%s(y=%.3f)" % [
		str(micro_shadow_ok),
		micro_bb.position.y if is_instance_valid(micro_bb) else -1.0,
		micro_bb.hover_lift_m if is_instance_valid(micro_bb) else -1.0,
		str(arch_shadow_ok),
		arch_bb.position.y if is_instance_valid(arch_bb) else -1.0,
	])

	# Frame PlayerHouse & front yard identically to 29e so every single fix is unmistakably visible!
	if is_instance_valid(bh.hd2d_stage) and is_instance_valid(bh.hd2d_stage.camera):
		bh.hd2d_stage.set_process(false)
		var house_ctr3 := bh.hd2d_stage._map_2d(Vector2(170.0, 392.0))
		bh.hd2d_stage.camera.fov = 38.0
		bh.hd2d_stage.camera.position = house_ctr3 + Vector3(0.0, 6.2, 7.6)
		bh.hd2d_stage.camera.look_at(house_ctr3 + Vector3(0.0, 0.9, 0.2), Vector3.UP)
	await _wait_frames(5)

	await RenderingServer.frame_post_draw
	var img_yard := get_viewport().get_texture().get_image()
	img_yard.save_png(OUT_YARD)
	print("[CAPTURE 31H] Saved %s (%dx%d)" % [OUT_YARD, img_yard.get_width(), img_yard.get_height()])

	# Verify ribbon hides cleanly when pause/overlay opens and restores when closed
	GameState.set_pause_menu_open(true)
	await _wait_frames(2)
	var ribbon_hides_on_overlay := is_instance_valid(bh_ribbon) and (not bh_ribbon.visible)
	GameState.set_pause_menu_open(false)
	await _wait_frames(2)
	var ribbon_restores := is_instance_valid(bh_ribbon) and bh_ribbon.visible
	print("[VERIFY 31H] Location Plate hide_on_overlay=%s restore=%s" % [str(ribbon_hides_on_overlay), str(ribbon_restores)])

	all_ok = all_ok and ribbon_visible_ext and ribbon_has_icon and micro_shadow_ok and arch_shadow_ok and ribbon_hides_on_overlay and ribbon_restores
	bh.queue_free()
	await _wait_frames(4)

	# ==========================================================================
	# 2. PROFESSOR'S LAB INTERIOR POLISH (valencius_lab_interior.tscn)
	# ==========================================================================
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, false, false)
	GameState.set_flag("lab_intro_seen", true, false)
	GameState.party = []
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(16.6, true)

	var lab_ps := load("res://overworld/valencius_lab_interior.tscn") as PackedScene
	var lab := lab_ps.instantiate() as ValenciusLabInterior
	add_child(lab)
	await _wait_frames(10)

	# Hide auto-fading lab entry banner after verifying it exists so full upper mezzanine & skull are crisp
	var lab_ribbon := lab.find_child("ZoneLocationRibbon", true, false) as ZoneBannerRibbon
	if is_instance_valid(lab_ribbon):
		lab_ribbon.is_faded_out = true
		lab_ribbon.visible = false

	if is_instance_valid(lab.player):
		lab.player.global_position = Vector2(0.0, 56.0)
		lab.player.set_facing(Vector2.UP)
		lab.player.set_movement_locked(true)
		lab.player.sync_active_player_avatar()

	await _wait_frames(25)

	var stg := lab.hd2d_stage
	var orbs_ok := true
	for sp_id in ["kindlony", "cycylo", "finnyx"]:
		var orb_r := stg.find_child("StarterOrb3D_" + sp_id, true, false) as Node3D
		var orb_sp := orb_r.get_node_or_null("StarterAmberOrbSprite3D") as Sprite3D if is_instance_valid(orb_r) else null
		var ring_m := stg.find_child("ElementalPedestalRing_" + sp_id, true, false) as MeshInstance3D
		if not is_instance_valid(orb_sp) or not is_instance_valid(ring_m):
			orbs_ok = false
	var stand_ok := is_instance_valid(stg.find_child("BalconySkullStand", true, false))
	var skull_ok := is_instance_valid(stg.find_child("BalconyFossilSkull", true, false))
	var pl_bb := stg.player_billboard
	var rv_bb := stg.rival_billboard
	var pf_bb := stg.prof_billboard
	var balc_bb := stg.find_child("HD2D_AssistantBalcony", true, false) as HD2DSpriteBillboard
	var lab_shadows_ok := (
		is_instance_valid(pl_bb) and pl_bb.position.y >= 0.076 and is_instance_valid(pl_bb.shadow_decal)
		and is_instance_valid(rv_bb) and rv_bb.position.y >= 0.076 and is_instance_valid(rv_bb.shadow_decal)
		and is_instance_valid(pf_bb) and pf_bb.position.y >= 0.140 and is_instance_valid(pf_bb.shadow_decal)
		and is_instance_valid(balc_bb) and balc_bb.position.y >= 2.400 and is_instance_valid(balc_bb.shadow_decal)
	)
	var lab_hint := lab.find_child("ControlHintRibbon", true, false) as PanelContainer
	var lab_sb := lab_hint.get_theme_stylebox("panel") as StyleBoxFlat if is_instance_valid(lab_hint) else null
	var lab_strip_ok := (
		lab_sb != null
		and lab_sb.bg_color.is_equal_approx(Color(0.102, 0.106, 0.125, 0.94))
		and lab_sb.border_color.is_equal_approx(Color("#8C6239"))
	)
	print("[VERIFY 31I] Lab orbs=%s stand=%s skull=%s shadows=%s(pl=%.3f rv=%.3f pf=%.3f balc=%.3f) basalt_strip=%s" % [
		str(orbs_ok), str(stand_ok), str(skull_ok), str(lab_shadows_ok),
		pl_bb.position.y if is_instance_valid(pl_bb) else -1.0,
		rv_bb.position.y if is_instance_valid(rv_bb) else -1.0,
		pf_bb.position.y if is_instance_valid(pf_bb) else -1.0,
		balc_bb.position.y if is_instance_valid(balc_bb) else -1.0,
		str(lab_strip_ok),
	])

	await RenderingServer.frame_post_draw
	var img_lab := get_viewport().get_texture().get_image()
	img_lab.save_png(OUT_LAB)
	print("[CAPTURE 31I] Saved %s (%dx%d)" % [OUT_LAB, img_lab.get_width(), img_lab.get_height()])

	all_ok = all_ok and orbs_ok and stand_ok and skull_ok and lab_shadows_ok and lab_strip_ok
	print("[VERIFY 31HI] ALL_CHECKS_PASSED=%s" % str(all_ok))

	lab.queue_free()
	await _wait_frames(3)
	get_tree().quit(0 if all_ok else 1)
