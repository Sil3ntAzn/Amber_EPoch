extends Node

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"
const TABLE_RECT := Rect2(-50.0, -8.0, 100.0, 24.0)


func _ready() -> void:
	call_deferred("_run")


func _tick(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _segment_intersects_rect(a: Vector2, b: Vector2, r: Rect2) -> bool:
	var steps := 24
	for i in range(steps + 1):
		var p := a.lerp(b, float(i) / float(steps))
		if r.has_point(p):
			return true
	return false


func _reset_for_lab_test() -> void:
	GameState.party.clear()
	GameState.player_starter_id = ""
	GameState.rival_starter_id = ""
	GameState.set_flag("starter_chosen", false, false)
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, false, false)
	GameState.defeated_trainers.erase(ValenciusLabInterior.RIVAL_LAB_TRAINER_ID)
	GameState.pending_warp_spawn_id = "StarterTableFront"


func _verify_starter_case(species_id: String, capture_filename: String = "") -> bool:
	_reset_for_lab_test()
	var lab_ps := load("res://overworld/valencius_lab_interior.tscn") as PackedScene
	var lab := lab_ps.instantiate() as ValenciusLabInterior
	lab.auto_launch_battle = false
	lab.auto_advance_for_qa = true
	lab.auto_save_on_choice = false
	add_child(lab)
	await _tick(5)

	var rival_sp := GameState.get_rival_counter_starter(species_id)
	var rival_ped := lab.pedestals.get(rival_sp) as Node2D

	# Run choreography (auto_advance_for_qa skips waits; we still inspect final & waypoint geometry)
	await lab._run_starter_claim_choreography(species_id)
	await _tick(6)

	var p_pos := lab.player.position
	var v_pos := lab.rival_vex_actor.position
	var f_pos := lab.follower.position if is_instance_valid(lab.follower) else Vector2(999, 999)
	var pv_dist := p_pos.distance_to(v_pos)
	var fv_dist := f_pos.distance_to(v_pos)

	# Also inspect the exact planned waypoint polyline from initial Vex start (72, 6)
	var plan := lab._resolve_rival_claim_target(rival_ped)
	var wps := lab._build_rival_walk_waypoints(Vector2(72.0, 6.0), plan["pos"] as Vector2)
	var full_path: Array[Vector2] = [Vector2(72.0, 6.0)]
	for w in wps:
		full_path.append(w)
	var hits_table := false
	var min_seg_player := 999.0
	for i in range(full_path.size() - 1):
		if _segment_intersects_rect(full_path[i], full_path[i + 1], TABLE_RECT):
			hits_table = true
		var sd := ValenciusLabInterior._point_to_segment_distance(p_pos, full_path[i], full_path[i + 1])
		min_seg_player = minf(min_seg_player, sd)

	var ok := (pv_dist >= 30.0) and (fv_dist >= 22.0) and (not hits_table) and (min_seg_player >= 22.0)
	print("CASE %-8s -> rival=%-8s | player=%s vex=%s follower=%s | pv=%.1f fv=%.1f min_seg=%.1f table_hit=%s | %s" % [
		species_id, rival_sp, str(p_pos), str(v_pos), str(f_pos), pv_dist, fv_dist, min_seg_player, str(hits_table), "PASS" if ok else "FAIL"
	])

	if not capture_filename.is_empty():
		# Show Vex's challenge dialogue banner cleanly so the screenshot reflects the live moment!
		lab.show_lab_banner(
			"RIVAL VEX",
			"%s, huh? Then I'm taking %s. Don't expect me to go easy on you—let's test our new partners right now!" % [species_id.capitalize(), rival_sp.capitalize()],
			Color(1.0, 0.52, 0.24),
			0.0,
			"vex"
		)
		await _tick(8)
		var img := get_viewport().get_texture().get_image()
		if img != null:
			img.save_png(OUT_DIR + capture_filename)
			print("SAVED: ", OUT_DIR + capture_filename)

	lab.queue_free()
	await _tick(3)
	return ok


func _run() -> void:
	await _tick(4)
	var all_ok := true
	all_ok = (await _verify_starter_case("finnyx", "48a_lab_rival_finnyx_pick.png")) and all_ok
	all_ok = (await _verify_starter_case("cycylo", "48b_lab_rival_cycylo_pick.png")) and all_ok
	all_ok = (await _verify_starter_case("kindlony", "48c_lab_rival_kindlony_pick.png")) and all_ok

	# Edge case: player stands directly on (0, 30) outside front align by placing them after Step 0?
	# Test remote click from (0, 58) where player does NOT get auto-aligned to table front!
	_reset_for_lab_test()
	GameState.pending_warp_spawn_id = ""
	var lab_edge := (load("res://overworld/valencius_lab_interior.tscn") as PackedScene).instantiate() as ValenciusLabInterior
	lab_edge.auto_launch_battle = false
	lab_edge.auto_advance_for_qa = true
	lab_edge.auto_save_on_choice = false
	add_child(lab_edge)
	await _tick(4)
	lab_edge.player.position = Vector2(0.0, 56.0)
	lab_edge.player.set_facing(Vector2.UP)
	await lab_edge._run_starter_claim_choreography("finnyx")
	await _tick(4)
	var edge_d := lab_edge.player.position.distance_to(lab_edge.rival_vex_actor.position)
	var edge_ok := edge_d >= 26.0
	print("CASE edge_far -> player=%s vex=%s | pv=%.1f | %s" % [str(lab_edge.player.position), str(lab_edge.rival_vex_actor.position), edge_d, "PASS" if edge_ok else "FAIL"])
	all_ok = all_ok and edge_ok
	lab_edge.queue_free()
	await _tick(2)

	print("ALL_RIVAL_LAB_SPACING_OK=", all_ok)
	get_tree().quit(0 if all_ok else 1)
