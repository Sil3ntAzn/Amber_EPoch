extends Node

## Verification + Capture for PaleoExcavationUI Polish Pass (34a & 34b):
##   - Runs BootValidator (0 errors)
##   - Verifies crisp pixel-font import flags on pokemon_bw2_bold.ttf & pokemon_bw2_regular.ttf
##   - Captures 34a_paleo_excavation_font_fix.png (active dig screen, crisp uppercase headers)
##   - Captures 34b_paleo_excavation_haul_modal_compact.png (compact, centered cave-in haul modal)
##   - Verifies ScrollContainer dynamic sizing (1-item min 126px@3x, 6-item cap 258px@3x)

const OUT_34A := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/34a_paleo_excavation_font_fix.png"
const OUT_34B := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/34b_paleo_excavation_haul_modal_compact.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_capture")


func _run_capture() -> void:
	# 1. BootValidator check
	var boot_res := BootValidator.run_validation(false)
	var boot_errs := int(boot_res.get("error_count", -1))
	print("[34AB] BootValidator errors=", boot_errs, " checks=", int(boot_res.get("checks", 0)))

	# 2. Verify pixel font import settings at runtime
	for fp in ["res://assets/fonts/pokemon_bw2_bold.ttf", "res://assets/fonts/pokemon_bw2_regular.ttf"]:
		var ff := ResourceLoader.load(fp) as FontFile
		if ff != null:
			print(
				"[34AB] Font ", fp.get_file(),
				" aa=", ff.antialiasing,
				" hint=", ff.hinting,
				" subpx=", ff.subpixel_positioning,
				" mip=", ff.generate_mipmaps,
				" msdf=", ff.multichannel_signed_distance_field,
				" oversample=", ff.oversampling
			)

	# 3. Mount Route 1 backdrop + FossilExcavation console
	var r1_scene := load("res://scenes/overworld/route_1.tscn") as PackedScene
	if r1_scene != null:
		add_child(r1_scene.instantiate())
		await _wait_frames(8)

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

	var hover_target := Vector2i(6, 5)
	if exc.hidden_treasures.size() > 1:
		var t1: Dictionary = exc.hidden_treasures[1]
		var cells1: Array = t1["cells"] as Array
		var reveal_cnt := maxi(1, cells1.size() / 2)
		for i in range(reveal_cnt):
			var c: Vector2i = cells1[i] as Vector2i
			for _h in range(4):
				if int((exc.grid_layers[c.y] as Array)[c.x]) > 0 and not exc.is_finished:
					exc.strike_cell(c.x, c.y, FossilExcavation.Tool.CHISEL)
		if reveal_cnt < cells1.size():
			hover_target = cells1[reveal_cnt] as Vector2i

	exc.select_tool(FossilExcavation.Tool.CHISEL)
	exc.set_hover_cell(hover_target)
	exc._shake_intensity = 0.0
	if is_instance_valid(exc._console_frame):
		exc._console_frame.position = exc._console_base_pos
	exc._refresh_ui()
	await get_tree().create_timer(0.60).timeout
	await _wait_frames(6)

	var img1 := get_viewport().get_texture().get_image()
	img1.save_png(OUT_34A)
	print("[34AB] Saved ", OUT_34A, " size=", img1.get_size(), " title='", exc._site_title_lbl.text, "' unearthed='", exc._unearthed_hdr_lbl.text, "'")

	# 4. Trigger wall collapse & capture compact Haul Modal (34b)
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

	var card := exc._haul_card
	var scr := exc._haul_loot_scroll
	print(
		"[34AB] 1-item HaulModal: card_size=", card.size, " (3x=", card.size * 3.0, ")",
		" card_pos=", card.position,
		" v_flags=", card.size_flags_vertical,
		" scroll_min_h=", scr.custom_minimum_size.y, " (3x=", scr.custom_minimum_size.y * 3.0, ")",
		" scroll_size=", scr.size
	)

	var img2 := get_viewport().get_texture().get_image()
	img2.save_png(OUT_34B)
	print("[34AB] Saved ", OUT_34B, " size=", img2.get_size(), " outcome=", exc.outcome)

	# 5. Verify large-haul scroll cap (6 unearthed items -> capped at HAUL_LIST_MAX_H = 86px / 258px@3x)
	var dummy_t: Dictionary = exc.hidden_treasures[0].duplicate(true)
	dummy_t["excavated"] = true
	for _k in range(5):
		exc.hidden_treasures.append(dummy_t.duplicate(true))
		exc.excavated_loot.append(str(dummy_t["item_id"]))
	exc._show_haul_summary_modal()
	await _wait_frames(4)
	print(
		"[34AB] 6-item HaulModal: card_size=", card.size, " (3x=", card.size * 3.0, ")",
		" scroll_min_h=", scr.custom_minimum_size.y, " (3x=", scr.custom_minimum_size.y * 3.0, ")"
	)

	get_tree().quit(0 if boot_errs == 0 else 1)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame
