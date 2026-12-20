extends Node

## Visual Verification Capture for 100% Content, VFX, Ability Toast & Icon Coverage
##   LEFT : ArenaBattleScene showing carved-bronze Ability Activation Toasts ([BLAZE] / [DROUGHT])
##          + live MesozoicVFXManager bespoke multi-stage signature move burst
##   RIGHT: BagPopup open on FOSSILS & TMS showing crisp 24x24 nearest-neighbor icons

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/84a_content_vfx_and_icons.png"


func _ready() -> void:
	call_deferred("_run_capture")


func _run_capture() -> void:
	var orig_tut := TrainerSettings.battle_tutorial_prompts
	TrainerSettings.set_battle_tutorial_prompts(false, false)
	GameState.reset_for_new_game(false, "user://tmp_84a_content_audit.json")
	GameState.set_flag("battle_tutorial_completed", true, false)

	var lead := GameState.create_creature("pyrodon", 36)
	lead["ability"] = "blaze"
	GameState.party = [lead, GameState.create_creature("tidalyx", 34), GameState.create_creature("verdalo", 34)]
	GameState.bag["tm_flamethrower"] = 1
	GameState.bag["tm_ice_beam"] = 1
	GameState.bag["tm_thunderbolt"] = 1
	GameState.bag["tm_earthquake"] = 1
	GameState.bag["tm_leaf_blade"] = 1
	GameState.bag["tm_rock_slide"] = 1
	GameState.bag["amber_claw_fossil"] = 1
	GameState.bag["ammonite_coil_fossil"] = 1
	GameState.bag["tyrant_skull_fossil"] = 1
	GameState.bag["exp_candy_l"] = 3
	GameState.bag["summit_crest"] = 1

	var cap_left := await _capture_battle_vfx_and_toasts()
	var cap_right := await _capture_bag_icons()

	TrainerSettings.set_battle_tutorial_prompts(orig_tut, false)

	if cap_left != null and cap_right != null:
		cap_left.convert(Image.FORMAT_RGBA8)
		cap_right.convert(Image.FORMAT_RGBA8)
		if cap_left.get_width() > 1152:
			cap_left.resize(1152, 720, Image.INTERPOLATE_NEAREST)
		if cap_right.get_width() > 1152:
			cap_right.resize(1152, 720, Image.INTERPOLATE_NEAREST)
		var gap := 6
		var w := cap_left.get_width() + gap + cap_right.get_width()
		var h := maxi(cap_left.get_height(), cap_right.get_height())
		var comp := Image.create(w, h, false, Image.FORMAT_RGBA8)
		comp.fill(Color("#121014"))
		comp.blit_rect(cap_left, Rect2i(0, 0, cap_left.get_width(), cap_left.get_height()), Vector2i(0, 0))
		comp.blit_rect(cap_right, Rect2i(0, 0, cap_right.get_width(), cap_right.get_height()), Vector2i(cap_left.get_width() + gap, 0))
		comp.save_png(OUT_PATH)
		print("[CAPTURE 84a] Saved %s (%dx%d)" % [OUT_PATH, w, h])
	else:
		push_error("[CAPTURE 84a] Failed to capture verification panels")

	for p in ["user://tmp_84a_content_audit.json", GameState.get_backup_save_path("user://tmp_84a_content_audit.json")]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	get_tree().quit(0)


func _capture_battle_vfx_and_toasts() -> Image:
	var enc := GameState.prepare_wild_encounter("tricerock", 32, GameState.BASE_SHINY_ODDS, false)
	GameState.pending_battle_context = {
		"mode": "wild",
		"battle_type": "wild",
		"encounter": enc,
		"habitat_id": "cycad_trail",
		"skip_warden_intro": true,
	}
	var battle_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := battle_ps.instantiate()
	add_child(arena)
	await get_tree().process_frame
	var tut_ctrl: Variant = arena.get("battle_tutorial_controller")
	if tut_ctrl != null and is_instance_valid(tut_ctrl) and tut_ctrl.has_method("skip_tutorial"):
		tut_ctrl.call("skip_tutorial")
	for _f in range(16):
		await get_tree().process_frame

	# Trigger carved-bronze Ability Activation Toasts on both sides + bespoke starter signature VFX!
	var hud: Variant = arena.get("battle_hud")
	if hud != null and is_instance_valid(hud) and hud.has_method("show_ability_proc_toast"):
		hud.call("show_ability_proc_toast", true, "BLAZE", Color("#FF7426"), "FIRE +50%")
		hud.call("show_ability_proc_toast", false, "DROUGHT", Color("#FFB832"), "SUN")

	var stage: Variant = arena.get("hd2d_stage")
	var pb: Variant = arena.get("player_battler")
	var eb: Variant = arena.get("enemy_battler")
	if stage != null and is_instance_valid(stage) and pb != null and eb != null:
		var sig_mv := MoveDatabase.get_move("magma_storm")
		if sig_mv == null:
			sig_mv = MoveDatabase.get_move("flamethrower")
		MesozoicVFXManager.play_move_launch_vfx(stage, sig_mv, pb.global_position, eb.global_position, (eb.global_position - pb.global_position).normalized())
		MesozoicVFXManager.play_move_impact_vfx(stage, sig_mv, eb.global_position, (eb.global_position - pb.global_position).normalized(), true)

	for _f2 in range(12):
		await get_tree().process_frame
	if stage != null and is_instance_valid(stage) and pb != null and eb != null:
		var sig_mv := MoveDatabase.get_move("magma_storm")
		if sig_mv == null:
			sig_mv = MoveDatabase.get_move("flamethrower")
		MesozoicVFXManager.play_move_impact_vfx(stage, sig_mv, eb.global_position, (eb.global_position - pb.global_position).normalized(), true)
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	arena.queue_free()
	await get_tree().process_frame
	return img


func _capture_bag_icons() -> Image:
	var bag_ui := BagPopup.new()
	bag_ui.in_battle_mode = false
	add_child(bag_ui)
	await get_tree().process_frame
	bag_ui.set_pocket(4) # FOSSILS & TMS
	for _f in range(6):
		await get_tree().process_frame
	bag_ui.select_item(3) # Select TM17 Flamethrower
	for _f2 in range(6):
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	bag_ui.queue_free()
	await get_tree().process_frame
	return img
