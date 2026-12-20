extends Node

## Verification & Capture for 50a: Paleo-Excavation Polish
##  1. Crisp integer 8px pixel font on Sledge/Chisel subtitles ("Heavy 3x3 Smash" — zero "Sma sh" kerning gap)
##  2. Deduplicated telemetry: STABILITY METER keeps wall %, STRATA SCAN shows SIGNAL: DETECTED -> SIGNAL: CLEAR
##  3. BootValidator (0 errors) + 1152x720 capture saved to _visual_check/50a_paleo_excavation_polish.png

const OUT_50A := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/50a_paleo_excavation_polish.png"

var _fails: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("[PASS] %s" % msg)
	else:
		_fails.append(msg)
		push_error("[FAIL] %s" % msg)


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

	var bv := BootValidator.run_validation(true)
	var bv_errs := int(bv.get("error_count", 1))
	_check(bv_errs == 0, "BootValidator passed with 0 errors (%d checks)" % int(bv.get("checks_run", 0)))

	var r1_scene := load("res://scenes/overworld/route_1.tscn") as PackedScene
	if r1_scene != null:
		add_child(r1_scene.instantiate())
		await _wait_frames(5)

	var exc_scene := load("res://ui/fossil_excavation.tscn") as PackedScene
	var exc := exc_scene.instantiate() as FossilExcavation
	exc.generate_wall("amber_spine_pass", 4242)
	add_child(exc)
	await _wait_frames(6)

	exc._sonar_active = false
	exc._sonar_pings.clear()

	# Unearth treasure #0 completely & partially reveal treasure #1 so wall is ~90% and signal is still DETECTED
	var t0: Dictionary = exc.hidden_treasures[0]
	for cv in (t0["cells"] as Array):
		var cell: Vector2i = cv as Vector2i
		for _h in range(4):
			if int((exc.grid_layers[cell.y] as Array)[cell.x]) > 0 and not exc.is_finished:
				exc.strike_cell(cell.x, cell.y, FossilExcavation.Tool.CHISEL)

	if exc.hidden_treasures.size() > 1:
		var t1: Dictionary = exc.hidden_treasures[1]
		var cells1: Array = t1["cells"] as Array
		for i in range(maxi(1, cells1.size() / 2)):
			var c: Vector2i = cells1[i] as Vector2i
			for _h in range(4):
				if int((exc.grid_layers[c.y] as Array)[c.x]) > 0 and not exc.is_finished:
					exc.strike_cell(c.x, c.y, FossilExcavation.Tool.CHISEL)

	exc.wall_durability = 90
	exc.select_tool(FossilExcavation.Tool.CHISEL)
	exc.set_hover_cell(Vector2i(3, 4))
	exc._shake_intensity = 0.0
	if is_instance_valid(exc._console_frame):
		exc._console_frame.position = exc._console_base_pos
	exc._refresh_ui()
	await get_tree().create_timer(0.55).timeout
	await _wait_frames(6)

	# Assertions
	_check(exc._sledge_sub_lbl.get_theme_font_size("font_size") == 8,
		"Sledge subtitle snapped to exact integer 8px pixel font (size=%d)" % exc._sledge_sub_lbl.get_theme_font_size("font_size"))
	_check(exc._chisel_sub_lbl.get_theme_font_size("font_size") == 8,
		"Chisel subtitle snapped to exact integer 8px pixel font (size=%d)" % exc._chisel_sub_lbl.get_theme_font_size("font_size"))
	_check(exc._strata_integrity_lbl.text == "SIGNAL: DETECTED",
		"STRATA SCAN telemetry shows unique 'SIGNAL: DETECTED' instead of duplicate %% (got '%s')" % exc._strata_integrity_lbl.text)
	_check(not exc._strata_integrity_lbl.text.contains("90%"),
		"STRATA SCAN no longer duplicates STABILITY METER 90%% readout")

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_50A)
	print("[CAPTURED] %s (%dx%d)" % [OUT_50A, img.get_width(), img.get_height()])

	# Verify SIGNAL: CLEAR transition once all buried items are unearthed
	for t_rem in exc.hidden_treasures:
		if not bool(t_rem.get("excavated", false)):
			for cv in (t_rem["cells"] as Array):
				var cell: Vector2i = cv as Vector2i
				for _h in range(4):
					if int((exc.grid_layers[cell.y] as Array)[cell.x]) > 0 and not exc.is_finished:
						exc.strike_cell(cell.x, cell.y, FossilExcavation.Tool.CHISEL)
	exc._refresh_ui()
	_check(exc._strata_integrity_lbl.text == "SIGNAL: CLEAR",
		"STRATA SCAN switches to 'SIGNAL: CLEAR' once all buried items are unearthed (got '%s')" % exc._strata_integrity_lbl.text)

	print("=== 50A SUMMARY: %d FAILS ===" % _fails.size())
	get_tree().quit(0 if _fails.is_empty() else 1)
