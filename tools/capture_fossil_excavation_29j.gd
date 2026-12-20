extends Node

## Visual verification capture for rebuilt DP/BDSP Paleo-Excavation Console (29j).
## Captures:
##   1. 29j_fossil_excavation_rebuild.png — live mid-dig console with 1 unearthed fossil
##      lit up in LOOT TRAY, 1 partially exposed fossil peeking from shadowed strata,
##      Layer 0..4 rock depth shadows, jagged top fissure, and active Chisel cursor + preview.
##   2. 29j_fossil_excavation_haul.png — collapse / EXCAVATION HAUL summary modal.

const OUT_MAIN := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/29j_fossil_excavation_rebuild.png"
const OUT_HAUL := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/29j_fossil_excavation_haul.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_capture")


func _run_capture() -> void:
	# Mount Route 1 backdrop behind the console for authentic in-world framing
	var r1_scene := load("res://overworld/route_1.tscn") as PackedScene
	if r1_scene != null:
		var r1 := r1_scene.instantiate()
		add_child(r1)
		await _wait_frames(8)

	var exc_scene := load("res://ui/fossil_excavation.tscn") as PackedScene
	var exc := exc_scene.instantiate() as FossilExcavation
	exc.generate_wall("amber_spine_pass", 4242)
	add_child(exc)
	await _wait_frames(8)

	# Finish sonar cleanly so the mid-dig screenshot shows crisp rock strata with ZERO sonar clutter
	exc._sonar_active = false
	exc._sonar_pings.clear()

	# 1. Fully unearth treasure #0 so it gleams on the wall AND lights up Slot 1 in LOOT TRAY!
	var t0: Dictionary = exc.hidden_treasures[0]
	for cv in (t0["cells"] as Array):
		var cell: Vector2i = cv as Vector2i
		for _h in range(4):
			if int((exc.grid_layers[cell.y] as Array)[cell.x]) > 0 and not exc.is_finished:
				exc.strike_cell(cell.x, cell.y, FossilExcavation.Tool.CHISEL)

	# 2. Partially uncover treasure #1 (about half its cells) so a second fossil peeks out beneath shadowed rock!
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

	# 3. Also strike near an Obsidian vein with Sledge to show clear multi-step strata relief & fissure crack
	exc.select_tool(FossilExcavation.Tool.CHISEL)
	exc.set_hover_cell(hover_target)
	exc._shake_intensity = 0.0
	if is_instance_valid(exc._console_frame):
		exc._console_frame.position = exc._console_base_pos
	exc._refresh_ui()
	# Wait for ghost soar animation to settle into LOOT TRAY (~0.55s)
	await get_tree().create_timer(0.60).timeout
	await _wait_frames(6)

	var img1 := get_viewport().get_texture().get_image()
	img1.save_png(OUT_MAIN)
	print("[29j Capture] Saved: ", OUT_MAIN, " size=", img1.get_size(), " durability=", exc.wall_durability, " unearthed=", exc.excavated_loot.size(), "/", exc.hidden_treasures.size())

	# 4. Trigger wall collapse haul summary on a non-treasure obsidian tile & capture 29j_fossil_excavation_haul.png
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

	var img2 := get_viewport().get_texture().get_image()
	img2.save_png(OUT_HAUL)
	print("[29j Capture] Saved: ", OUT_HAUL, " size=", img2.get_size(), " outcome=", exc.outcome)

	get_tree().quit(0)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame
