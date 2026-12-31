extends Node

## Live GPU Spot-Check & Integrity Runner for Remaining Overworld Towns
## (res://tools/verify_remaining_towns_101.gd)
##
## Boots Bogstilt, Ochrebasin, Frosthearth, Sparkcrag, Drakeperch, and Rimwatch Camp,
## verifying TEXTURE_FILTER_NEAREST, Y-sorting, zero broken colliders, zero overlapping NPCs,
## smooth frame timing, and capturing crisp screenshots to _visual_check/101a..101f.png.

const CAPTURE_DIR: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check"

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	call_deferred("_detach_and_run")


func _detach_and_run() -> void:
	var tree := get_tree()
	if tree == null:
		return
	var root := tree.root
	if tree.current_scene == self:
		var placeholder := Node.new()
		placeholder.name = "DisposableStartScene"
		root.add_child(placeholder)
		tree.current_scene = placeholder
	elif get_parent() != root:
		reparent(root)
	await _run_all()


func _assert(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		printerr("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _save_viewport_png(filename: String) -> bool:
	var dir := DirAccess.open("res://")
	if dir != null and not DirAccess.dir_exists_absolute(CAPTURE_DIR):
		DirAccess.make_dir_recursive_absolute(CAPTURE_DIR)
	await RenderingServer.frame_post_draw
	var vp := get_viewport()
	if vp == null:
		return false
	var img := vp.get_texture().get_image()
	if img == null or img.is_empty():
		return false
	return img.save_png(CAPTURE_DIR.path_join(filename)) == OK


func _audit_zone(zone: OverworldZone2D, label: String, expected_hd2d: bool) -> void:
	_assert(zone != null, "%s loaded as OverworldZone2D" % label)
	if zone == null:
		return

	# 1. Crisp nearest-neighbor & strict Y-sorting
	_assert(zone.ysort_entities != null and zone.ysort_entities.y_sort_enabled, "%s Y-sorting enabled" % label)
	_assert(
		zone.ground_layer.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and zone.detail_layer.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and zone.ysort_entities.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and zone.habitat_ambience != null
		and zone.habitat_ambience.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
		"%s enforces TEXTURE_FILTER_NEAREST" % label
	)

	# 2. Verify HD-2D vs 2D WorldEnvironment separation (zero conflicting environments)
	var has_hd2d := is_instance_valid(zone.hd2d_stage)
	var has_2d_env := zone.get_node_or_null("Overworld2DEnvironment") != null
	_assert(
		has_hd2d == expected_hd2d and (has_hd2d != has_2d_env),
		"%s renderer & lighting stack cleanly configured" % label,
		"hd2d=%s env2d=%s" % [str(has_hd2d), str(has_2d_env)]
	)

	# 3. Verify authoritative colliders & unobstructed player spawn
	var map_bounds := zone.get_node_or_null("MapBoundaries") as StaticBody2D
	var water_col := zone.get_node_or_null("WaterColliders") as StaticBody2D
	_assert(
		map_bounds != null and map_bounds.get_child_count() >= 4 and water_col != null,
		"%s MapBoundaries & WaterColliders intact" % label,
		"bounds=%d water_shapes=%d" % [map_bounds.get_child_count() if map_bounds else 0, water_col.get_child_count() if water_col else 0]
	)
	var spawn_walkable := is_instance_valid(zone.player) and zone.is_tile_walkable_for_spawn(zone.player.global_position)
	_assert(spawn_walkable, "%s player spawned on walkable ground clear of cliffs/water" % label, str(zone.player.global_position if is_instance_valid(zone.player) else Vector2.ZERO))

	# 4. Verify zero overlapping NPCs (all NPCs >= 10px apart and clear of water/cliff)
	var npcs: Array[Node2D] = []
	for ch in zone.ysort_entities.get_children():
		if ch is DynamicLoreNPC and (ch as DynamicLoreNPC).prop_style == "npc":
			npcs.append(ch as Node2D)
	var overlap_pairs: Array[String] = []
	for i in range(npcs.size()):
		var a := npcs[i]
		if not zone.is_tile_walkable_for_spawn(a.position):
			overlap_pairs.append("%s on non-walkable tile %s" % [a.name, str(a.position)])
		for j in range(i + 1, npcs.size()):
			var b := npcs[j]
			var d := a.position.distance_to(b.position)
			if d < 10.0:
				overlap_pairs.append("%s<->%s (%.1fpx)" % [a.name, b.name, d])
	_assert(
		overlap_pairs.is_empty(),
		"%s zero overlapping or water-trapped NPCs" % label,
		("npcs=%d" % npcs.size()) if overlap_pairs.is_empty() else (", ".join(overlap_pairs))
	)

	# 5. Measure live frame rate across 24 steady frames
	var t0 := Time.get_ticks_usec()
	for _f in range(24):
		await get_tree().process_frame
	var elapsed_sec := maxf(0.001, float(Time.get_ticks_usec() - t0) / 1000000.0)
	var fps := 24.0 / elapsed_sec
	_assert(fps >= 30.0, "%s smooth frame rate" % label, "%.1f FPS" % fps)


func _run_all() -> void:
	print("=== VERIFY REMAINING 6 OVERWORLD TOWNS (101a-101f) ===")
	if GameState != null and GameState.party.is_empty():
		if GameState.has_method("give_starter"):
			GameState.call("give_starter", "kindlony")
		else:
			GameState.party.append({"species_id": "kindlony", "level": 22, "hp": 64, "max_hp": 64})
	if TimeOfDayManager != null and TimeOfDayManager.has_method("set_hour"):
		TimeOfDayManager.call("set_hour", 14.5)
	if WeatherManager != null and WeatherManager.has_method("set_weather"):
		WeatherManager.call("set_weather", "clear")

	var towns: Array[Dictionary] = [
		{ "name": "Bogstilt",      "scene": "res://scenes/overworld/bogstilt.tscn",       "spawn": "BogstiltSpawn",     "hab": "sunlit_canopy",   "hd2d": true,  "shot": "101a_bogstilt.png" },
		{ "name": "Ochre Town",    "scene": "res://scenes/overworld/ochrebasin.tscn",     "spawn": "OchrebasinSpawn",   "hab": "amber_marsh",     "hd2d": true,  "shot": "101b_ochrebasin_hd2d.png" },
		{ "name": "Whitecap Village",   "scene": "res://scenes/overworld/frosthearth.tscn",    "spawn": "FrosthearthSpawn",  "hab": "obsidian_peak",   "hd2d": true,  "shot": "101c_frosthearth.png" },
		{ "name": "Galvona",     "scene": "res://scenes/overworld/sparkcrag_city.tscn", "spawn": "SparkcragSpawn",    "hab": "amber_marsh",     "hd2d": true,  "shot": "101d_sparkcrag_hd2d.png" },
		{ "name": "Pteros Peak",    "scene": "res://scenes/overworld/drakeperch.tscn",     "spawn": "DrakeperchSpawn",   "hab": "obsidian_peak",   "hd2d": true,  "shot": "101e_drakeperch.png" },
		{ "name": "Camp Cretacea", "scene": "res://scenes/overworld/rimwatch_camp.tscn",  "spawn": "RimwatchCampSpawn", "hab": "obsidian_peak",   "hd2d": true,  "shot": "101f_rimwatch_camp_hd2d.png" },
	]

	OverworldZone2D.force_2d_bw2_zones = PackedStringArray()
	for t in towns:
		var ok: bool = await ZoneManager.transition_to_zone(str(t["scene"]), str(t["spawn"]), Vector2.DOWN, str(t["hab"]))
		_assert(ok, "Transition -> %s" % str(t["name"]))
		var z := get_tree().current_scene as OverworldZone2D
		# Keep captures clear of transient rain so lighting/particles read clearly
		if WeatherManager != null and WeatherManager.has_method("set_weather"):
			WeatherManager.call("set_weather", "clear")
		await get_tree().create_timer(0.45).timeout
		await _audit_zone(z, str(t["name"]), bool(t["hd2d"]))
		var saved := await _save_viewport_png(str(t["shot"]))
		_assert(saved, "Captured %s" % str(t["shot"]))

	print("----------------------------------------------------------------------")
	print("REMAINING TOWNS VERIFICATION: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
