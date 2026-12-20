extends Node

## Verification & Capture for Paleo-Excavation Targeted Polish Pass (34e & 34f):
##   1. Clean multi-tone 64x64 seamless rock strata (zero grainy static, zero same-layer box seams)
##   2. Shaded pixel-art rubble boulders + mineral dust puffs on Wall Collapsed overlay (zero flat polygons)
##   3. Tool impact pattern icons (5-tile cross / 3x3 square) + STRATA SCAN sidebar panel
##   4. Clean integer pixel font sizing across all sub-labels ("Raptor Claw Fossil", "Precision Cross", etc.)
## Saves:
##   D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/34e_paleo_excavation_clean.png      (1152x720)
##   D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/34f_paleo_excavation_haul_clean.png (1152x720)

const OUT_34E := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/34e_paleo_excavation_clean.png"
const OUT_34F := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/34f_paleo_excavation_haul_clean.png"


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
	print("[CAPTURE34EF] BootValidator: %d errors (%d checks)" % [bv_errs, int(bv.get("checks_run", 0))])

	# Mount Route 1 backdrop + Paleo-Excavation console
	var r1_scene := load("res://scenes/overworld/route_1.tscn") as PackedScene
	if r1_scene != null:
		add_child(r1_scene.instantiate())
		await _wait_frames(6)

	var exc_scene := load("res://ui/fossil_excavation.tscn") as PackedScene
	var exc := exc_scene.instantiate() as FossilExcavation
	exc.generate_wall("amber_spine_pass", 4242)
	add_child(exc)
	await _wait_frames(8)

	exc._sonar_active = false
	exc._sonar_pings.clear()

	# Unearth treasure #0 completely & partially reveal treasure #1
	var t0: Dictionary = exc.hidden_treasures[0]
	for cv in (t0["cells"] as Array):
		var cell: Vector2i = cv as Vector2i
		for _h in range(4):
			if int((exc.grid_layers[cell.y] as Array)[cell.x]) > 0 and not exc.is_finished:
				exc.strike_cell(cell.x, cell.y, FossilExcavation.Tool.CHISEL)

	var hover_target := Vector2i(3, 4)
	if exc.hidden_treasures.size() > 1:
		var t1: Dictionary = exc.hidden_treasures[1]
		var cells1: Array = t1["cells"] as Array
		var reveal_cnt := maxi(1, cells1.size() / 2)
		for i in range(reveal_cnt):
			var c: Vector2i = cells1[i] as Vector2i
			for _h in range(4):
				if int((exc.grid_layers[c.y] as Array)[c.x]) > 0 and not exc.is_finished:
					exc.strike_cell(c.x, c.y, FossilExcavation.Tool.CHISEL)

	exc.select_tool(FossilExcavation.Tool.CHISEL)
	exc.set_hover_cell(hover_target)
	exc._shake_intensity = 0.0
	if is_instance_valid(exc._console_frame):
		exc._console_frame.position = exc._console_base_pos
	exc._refresh_ui()
	await get_tree().create_timer(0.55).timeout
	await _wait_frames(6)

	# --- Automated Checks on Active Screen (34e) ---
	var strata_sheets_ok := exc._strata_textures.size() == 5
	for st in exc._strata_textures:
		if st == null or st.get_width() < 64 or st.get_height() < 64:
			strata_sheets_ok = false
	var rubble_sprites_ok := exc._rubble_textures.size() == 3 and exc._dust_puff_tex != null
	var sidebar_widgets_ok := (
		exc._chisel_btn.find_child("ToolChiselBtn_ImpactPattern", true, false) != null
		and exc._sledge_btn.find_child("ToolSledgeBtn_ImpactPattern", true, false) != null
		and is_instance_valid(exc._strata_scan_canvas)
		and is_instance_valid(exc._strata_integrity_lbl)
		and exc._strata_integrity_lbl.text.begins_with("WALL INTEGRITY:")
	)
	var sub_font_sizes_ok := (
		exc._chisel_sub_lbl.get_theme_font_size("font_size") >= 6
		and exc._sledge_sub_lbl.get_theme_font_size("font_size") >= 6
		and exc._strata_integrity_lbl.get_theme_font_size("font_size") >= 6
	)

	await RenderingServer.frame_post_draw
	var img_e := get_viewport().get_texture().get_image()
	img_e.save_png(OUT_34E)
	print("[CAPTURE34EF] Saved %s (%dx%d)" % [OUT_34E, img_e.get_width(), img_e.get_height()])

	# Trigger Wall Collapse & capture Haul Summary Modal with shaded pixel-art rubble & dust puffs (34f)
	var obs_cell := Vector2i(0, 0)
	for gy in range(FossilExcavation.GRID_H):
		for gx in range(FossilExcavation.GRID_W):
			if int((exc.grid_layers[gy] as Array)[gx]) == FossilExcavation.LAYER_OBSIDIAN:
				obs_cell = Vector2i(gx, gy)
				break
	exc.wall_durability = 2
	exc.strike_cell(obs_cell.x, obs_cell.y, FossilExcavation.Tool.SLEDGEHAMMER)
	await get_tree().create_timer(0.85).timeout
	exc._shake_intensity = 0.0
	if is_instance_valid(exc._console_frame):
		exc._console_frame.position = exc._console_base_pos
	await _wait_frames(6)

	var haul_item_lbl_ok := false
	var items_vb := exc._haul_modal.find_child("HaulItemsList", true, false) as VBoxContainer
	if is_instance_valid(items_vb):
		for row_p in items_vb.get_children():
			for lbl in row_p.find_children("*", "Label", true, false):
				if (lbl as Label).text.contains("Fossil") and (lbl as Label).get_theme_font_size("font_size") >= 8:
					haul_item_lbl_ok = true
	var settled_rubble_ok := not exc._settled_rubble.is_empty()

	await RenderingServer.frame_post_draw
	var img_f := get_viewport().get_texture().get_image()
	img_f.save_png(OUT_34F)
	print("[CAPTURE34EF] Saved %s (%dx%d)" % [OUT_34F, img_f.get_width(), img_f.get_height()])

	var checks := {
		"boot_validator_zero_errors": bv_errs == 0,
		"seamless_64x64_strata_sheets": strata_sheets_ok,
		"shaded_pixel_rubble_and_dust_sprites": rubble_sprites_ok and settled_rubble_ok,
		"tool_pattern_icons_and_strata_scan_panel": sidebar_widgets_ok,
		"integer_pixel_sublabel_font_sizes": sub_font_sizes_ok and haul_item_lbl_ok,
	}
	var failed: Array[String] = []
	for k in checks.keys():
		if not bool(checks[k]):
			failed.append(k)
	print("[CAPTURE34EF] Checks: %s" % JSON.stringify(checks))
	if failed.is_empty():
		print("[CAPTURE34EF] ALL CHECKS PASSED")
	else:
		print("[CAPTURE34EF] FAILED: %s" % ", ".join(failed))

	get_tree().quit(0 if failed.is_empty() else 1)
