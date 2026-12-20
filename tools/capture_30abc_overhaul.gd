extends Node

## Visual verification capture for Step 4:
##   - 30a_fossil_excavation_overhaul.png (13x10 layered rock strata, jagged top fissure, unearthed fossil shimmer)
##   - 30b_kindle_campfire_overhaul.png (4-layer HD-2D twilight camp, flickering firelight/particles, Y-sorted creatures, synced Loyalty header, collapsible APEX RADAR pill)
##   - 30c_campfire_stew_cooking.png (Interactive 3-tap Paleo-Stew cooking UI)

const OUT_30A := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/30a_fossil_excavation_overhaul.png"
const OUT_30B := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/30b_kindle_campfire_overhaul.png"
const OUT_30C := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/30c_campfire_stew_cooking.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_captures")


func _run_captures() -> void:
	# 1. Capture 30a: Fossil Excavation Overhaul
	var r1_scene := load("res://overworld/route_1.tscn") as PackedScene
	var r1: Node = null
	if r1_scene != null:
		r1 = r1_scene.instantiate()
		add_child(r1)
		await _wait_frames(6)

	var exc_scene := load("res://ui/fossil_excavation.tscn") as PackedScene
	var exc := exc_scene.instantiate() as FossilExcavation
	exc.generate_wall("amber_spine_pass", 4242)
	add_child(exc)
	await _wait_frames(8)

	exc._sonar_active = false
	exc._sonar_pings.clear()

	# Fully unearth treasure #0 so it gleams on the wall & populates Loot Tray Slot 1
	var t0: Dictionary = exc.hidden_treasures[0]
	for cv in (t0["cells"] as Array):
		var cell: Vector2i = cv as Vector2i
		for _h in range(4):
			if int((exc.grid_layers[cell.y] as Array)[cell.x]) > 0 and not exc.is_finished:
				exc.strike_cell(cell.x, cell.y, FossilExcavation.Tool.CHISEL)

	# Partially reveal treasure #1 beneath shadowed rock strata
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

	var img_a := get_viewport().get_texture().get_image()
	img_a.save_png(OUT_30A)
	print("[30 Capture] Saved ", OUT_30A, " size=", img_a.get_size(), " durability=", exc.wall_durability)

	exc.queue_free()
	if is_instance_valid(r1):
		r1.queue_free()
	await _wait_frames(6)

	# 2. Capture 30b: Kindle Campfire Overhaul
	var k := GameState.create_creature("kindlony", 18)
	k["friendship"] = 240
	var f := GameState.create_creature("finnyx", 16)
	f["friendship"] = 148
	var c := GameState.create_creature("cycylo", 17)
	c["friendship"] = 212
	var a := GameState.create_creature("amberglow", 15)
	a["friendship"] = 122
	GameState.party = [k, f, c, a]
	GameState.bag["cinder_pecha_berry"] = 3
	GameState.bag["oran_sap_berry"] = 3
	GameState.apply_stew_buff("rare_fossil_luck", "Caldera Hearty Stew", 900.0, 1.35, "FOSSIL LUCK +35%", false)

	var camp_scene := load("res://ui/kindle_campfire.tscn") as PackedScene
	var camp := camp_scene.instantiate() as KindleCampfire
	add_child(camp)
	await _wait_frames(8)

	camp.set_time_of_day_override("dusk")
	camp.set_showcase_apex_card({ "species_id": "pyrodon", "level": 29 })
	camp._refresh_buff_pill()

	if camp._party_actors.size() >= 4:
		camp._party_actors[1].force_nap()
		camp.pet_creature(0, false)
		camp.toss_toy(2, false)

	await get_tree().create_timer(0.32).timeout
	await _wait_frames(6)

	var img_b := get_viewport().get_texture().get_image()
	img_b.save_png(OUT_30B)
	print("[30 Capture] Saved ", OUT_30B, " size=", img_b.get_size(), " header='", camp._party_info_lbl.text, "'")

	# 3. Capture 30c: Interactive Paleo-Stew Cooking UI (3-tap stirring rhythm bar)
	camp.open_stew_cooking_loop()
	await _wait_frames(3)
	camp.start_stew_stirring()
	camp._stir_cursor = 0.52
	camp.tap_stew_stir(true)
	await _wait_frames(6)

	var img_c := get_viewport().get_texture().get_image()
	img_c.save_png(OUT_30C)
	print("[30 Capture] Saved ", OUT_30C, " size=", img_c.get_size())

	get_tree().quit(0)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame
