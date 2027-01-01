extends Node

## Verification & Visual Check Suite for WorldMapUI & Paleodex Location Sync
## (res://tools/verify_worldmap_paleodex_sync.gd / .tscn)

const REQUIRED_ROUTES: Array[String] = [
	"route_1_triassic_basin", "route_2_triassic_basin", "route_3_amber_canopy",
	"route_4_amber_canopy", "route_5_coastal_lagoon", "route_6_volcanic_caldera",
	"route_7_storm_glass_caverns", "route_8_obsidian_badlands", "route_9_glacial_ridge",
	"route_10_rimwatch_trail", "route_11_high_badlands",
]
const REQUIRED_HUBS: Array[String] = [
	"fernhollow", "bogstilt", "ochrebasin", "sparkcrag_guildhall",
	"apex_battle_colosseum", "hearthstone_mess_hall", "team_talon_outpost",
	"worldhearth_observatory", "drakeperch_spire", "whaleback_viaduct", "bellwick",
]

var _passed: int = 0
var _failed: int = 0


func _assert_ok(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		push_error("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	await get_tree().process_frame
	print("=== AMBER EPOCH: WORLDMAP & PALEODEX SYNC VERIFICATION ===")

	# 1. Every route in route_encounters.json and every required hub/landmark has integer-snapped ZONE_COORDS
	var route_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(WorldMapUI.ROUTE_ENCOUNTERS_PATH))
	var route_dict: Dictionary = route_parsed as Dictionary if route_parsed is Dictionary else {}
	var missing_coords: Array[String] = []
	var nonsnapped: Array[String] = []
	var check_keys: Array[String] = []
	for rk in route_dict.keys():
		var rk_s := str(rk)
		if rk_s.begins_with("_"):
			continue
		check_keys.append(rk_s)
	for k in REQUIRED_ROUTES + REQUIRED_HUBS:
		if not check_keys.has(k):
			check_keys.append(k)
	for k in check_keys:
		if not WorldMapUI.ZONE_COORDS.has(k):
			missing_coords.append(k)
		else:
			var v: Vector2 = WorldMapUI.ZONE_COORDS[k] as Vector2
			if v != v.round():
				nonsnapped.append(k)
	_assert_ok(
		missing_coords.is_empty() and nonsnapped.is_empty(),
		"WorldMapUI.ZONE_COORDS covers all %d route_encounters & major POI keys with integer-snapped coords" % check_keys.size(),
		"missing=%s nonsnapped=%s" % [str(missing_coords), str(nonsnapped)]
	)

	# 2. Instantiate WorldMapUI and test hovering/selecting Routes 1-11, Worldhearth Observatory, & Major POIs
	GameState.reset_for_new_game(false)
	GameState.paleodex.clear()
	_assert_ok(not OverworldManager.is_node_discovered("route_9_glacial_ridge"), "A new player has not yet discovered Route 9")
	# Test a surveyed map. Unvisited locations are intentionally absent on a fresh save.
	for zone in check_keys:
		GameState.mark_zone_visited(zone, false, false)
	GameState.main_story_act = 3
	GameState.mark_species_seen("pyrotitan", false, false)
	RoamingLegendaryManager.unlock_roamer("moltres", false, "", false)
	var map_ps := load("res://ui/WorldMapUI.tscn") as PackedScene
	var map_ui := map_ps.instantiate() as WorldMapUI
	map_ui.perform_scene_change = false
	add_child(map_ui)
	await get_tree().process_frame
	await get_tree().process_frame

	var all_routes_tooltip_ok := true
	for r_id in REQUIRED_ROUTES + ["worldhearth_observatory", "drakeperch_spire"]:
		var nd := map_ui.select_node(r_id, false)
		var desc_txt := map_ui._side_desc_lbl.text if is_instance_valid(map_ui._side_desc_lbl) else ""
		var expect_dex := (route_dict.get(r_id, []) as Array).size() > 0
		if nd.is_empty() or (expect_dex and not desc_txt.contains("Route Dex:")):
			all_routes_tooltip_ok = false
			push_error("Tooltip missing Route Dex on %s (nd=%s, desc=%s)" % [r_id, str(not nd.is_empty()), desc_txt])
	_assert_ok(
		all_routes_tooltip_ok,
		"Selecting/hovering Routes 1-11, Caldera Observatory & Pteros Peak Spire populates Route Dex tooltips"
	)

	var all_pois_ok := true
	for h_id in REQUIRED_HUBS:
		if map_ui.select_node(h_id, false).is_empty():
			all_pois_ok = false
			push_error("Failed to select major hub/POI: %s" % h_id)
	_assert_ok(all_pois_ok, "All major hubs and landmarks including Whaleback and Bellwick selectable")

	# 2B. Verify exact clipped MapViewport -> MapCanvas (1280x960) -> MapBaseTexture + IslandTexture + 4 layers
	var map_vp := map_ui.find_child("MapViewport", true, false) as Control
	var map_cv := map_vp.get_node_or_null("MapCanvas") as Control if is_instance_valid(map_vp) else null
	var base_tx := map_cv.get_node_or_null("MapBaseTexture") as TextureRect if is_instance_valid(map_cv) else null
	var isl_tx := map_cv.get_node_or_null("IslandTexture") as TextureRect if is_instance_valid(map_cv) else null
	var l_towns := map_cv.get_node_or_null("Layer_Towns") as Control if is_instance_valid(map_cv) else null
	var l_routes := map_cv.get_node_or_null("Layer_Routes") as Control if is_instance_valid(map_cv) else null
	var l_legs := map_cv.get_node_or_null("Layer_Legendaries") as Control if is_instance_valid(map_cv) else null
	var l_roamers := map_cv.get_node_or_null("Layer_Roamers") as Control if is_instance_valid(map_cv) else null

	var base_active_ok := (
		is_instance_valid(base_tx)
		and base_tx.get_index() == 0
		and base_tx.visible
		and base_tx.texture != null
		and base_tx.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and base_tx.size == Vector2(1280, 960)
		and map_ui.is_using_custom_map_base()
		and is_instance_valid(isl_tx)
		and isl_tx.texture == null
	)
	var saved_base_tex := base_tx.texture if is_instance_valid(base_tx) else null
	map_ui.set_map_base_texture(null)
	var fallback_ok := is_instance_valid(base_tx) and not base_tx.visible and is_instance_valid(isl_tx) and isl_tx.texture != null
	map_ui.set_map_base_texture(saved_base_tex)
	var restored_ok := map_ui.is_using_custom_map_base() and is_instance_valid(isl_tx) and isl_tx.texture == null
	_assert_ok(
		base_active_ok and fallback_ok and restored_ok,
		"MapBaseTexture renders behind routes/markers with TEXTURE_FILTER_NEAREST and falls back cleanly when null",
		"active=%s fallback=%s restored=%s" % [str(base_active_ok), str(fallback_ok), str(restored_ok)]
	)

	var region_jump_ok := true
	for rid in WorldMapUI.REGION_ORDER:
		map_ui.jump_to_region(rid, true, false)
		if not is_instance_valid(base_tx) or base_tx.get_parent() != map_cv or base_tx.position != Vector2.ZERO:
			region_jump_ok = false
	map_ui.reset_view()
	_assert_ok(region_jump_ok, "Region tabs (MAIN/NORTH/EAST/SOUTH/WEST) keep MapBaseTexture locked 1:1 to MapCanvas transform")

	var hierarchy_ok := (
		is_instance_valid(map_vp) and map_vp.clip_contents
		and is_instance_valid(map_cv) and map_cv.custom_minimum_size == Vector2(1280, 960)
		and is_instance_valid(base_tx) and base_tx.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and is_instance_valid(isl_tx) and isl_tx.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and is_instance_valid(l_towns) and l_towns.get_child_count() > 0
		and is_instance_valid(l_routes) and l_routes.get_child_count() >= 11
		and is_instance_valid(l_legs) and l_legs.get_child_count() > 0
		and is_instance_valid(l_roamers) and l_roamers.get_child_count() > 0
	)
	_assert_ok(
		hierarchy_ok,
		"MapViewport (clip_contents) -> MapCanvas (1280x960) -> IslandTexture + 4 populated layers verified",
		"towns=%d routes=%d legs=%d roamers=%d" % [
			l_towns.get_child_count() if is_instance_valid(l_towns) else -1,
			l_routes.get_child_count() if is_instance_valid(l_routes) else -1,
			l_legs.get_child_count() if is_instance_valid(l_legs) else -1,
			l_roamers.get_child_count() if is_instance_valid(l_roamers) else -1,
		]
	)

	var default_routes_off := is_instance_valid(l_routes) and not l_routes.visible \
		and is_instance_valid(l_towns) and l_towns.visible \
		and is_instance_valid(l_legs) and l_legs.visible \
		and is_instance_valid(l_roamers) and l_roamers.visible

	# Verify all 5 compact layer toggle buttons + RESET [0] button exist with exact labels
	var b_towns := map_ui.find_child("LayerToggleTownsBtn", true, false) as Button
	var b_routes := map_ui.find_child("LayerToggleRoutesBtn", true, false) as Button
	var b_legs := map_ui.find_child("LayerToggleLegendsBtn", true, false) as Button
	var b_radar := map_ui.find_child("LayerToggleRadarBtn", true, false) as Button
	var b_reset := map_ui.find_child("ResetViewButton", true, false) as Button
	var btns_ok := (
		is_instance_valid(b_towns) and b_towns.text == "[1] TOWNS"
		and is_instance_valid(b_routes) and b_routes.text == "[2] ROUTES"
		and is_instance_valid(b_legs) and b_legs.text == "[3] LEGENDS"
		and is_instance_valid(b_radar) and b_radar.text == "[4] RADAR"
		and is_instance_valid(b_reset) and b_reset.text == "RESET [0]"
	)
	_assert_ok(
		default_routes_off and btns_ok,
		"1.0x defaults Layer_Routes OFF with 4 compact layer buttons ([1]-[4]) + RESET [0]",
		"routes_off=%s btns_ok=%s" % [str(default_routes_off), str(btns_ok)]
	)

	# Verify spread-out ZONE_COORDS give >= 20w (>= 56px@1280) separation across all display nodes
	var disp_nodes := map_ui.get_all_display_nodes()
	var min_disp_dist := 9999.0
	for i in range(disp_nodes.size()):
		var pi: Vector2 = disp_nodes[i].get("map_pos_vec", Vector2.ZERO) as Vector2
		for j in range(i + 1, disp_nodes.size()):
			var pj: Vector2 = disp_nodes[j].get("map_pos_vec", Vector2.ZERO) as Vector2
			min_disp_dist = minf(min_disp_dist, pi.distance_to(pj))
	_assert_ok(
		min_disp_dist >= 20.0,
		"All %d spread-out display nodes maintain >= 20.0w (>= 56px@1280) separation" % disp_nodes.size(),
		"min_dist=%.1fw" % min_disp_dist
	)

	# 2C. Verify ZOOM_STEPS [1.0, 1.5, 2.0, 2.5], auto-show Layer_Routes >= 1.5x, pin-scale compensation, viewport clamp, & buttons/hotkeys
	var focal_pt := map_vp.size * 0.5 if map_vp.size.x > 16.0 else Vector2(113.0, 86.0)
	var zoom_seq: Array[float] = [map_ui.get_zoom_factor()]
	map_ui._step_zoom(1, focal_pt) # 1.5x -> auto-shows Layer_Routes!
	zoom_seq.append(map_ui.get_zoom_factor())
	var routes_auto_shown_15 := is_instance_valid(l_routes) and l_routes.visible
	for _s in range(2):
		map_ui._step_zoom(1, focal_pt)
		zoom_seq.append(map_ui.get_zoom_factor())
	# Step past max should clamp cleanly at 2.5
	map_ui._step_zoom(1, focal_pt)
	var clamped_max := map_ui.get_zoom_factor()

	var expect_pin_scale := Vector2.ONE / lerpf(1.0, 2.5, 0.65)
	var sample_pin := l_towns.get_child(0) as Control if l_towns.get_child_count() > 0 else null
	var pin_scale_at_25 := sample_pin.scale.x if is_instance_valid(sample_pin) else -1.0
	var pin_scale_ok := is_instance_valid(sample_pin) and sample_pin.scale.distance_to(expect_pin_scale) < 0.005

	# Verify drag-pan clamps strictly inside viewport bounds (never drifts into empty void)
	map_cv.position += Vector2(500.0, 500.0)
	map_ui._clamp_canvas_position()
	var clamp_tl_ok := map_cv.position.x <= 0.0 and map_cv.position.y <= 0.0
	map_cv.position += Vector2(-2000.0, -2000.0)
	map_ui._clamp_canvas_position()
	var scaled_25 := map_cv.size * map_cv.scale
	var clamp_br_ok := map_cv.position.x >= (map_vp.size.x - scaled_25.x - 1.5) and map_cv.position.y >= (map_vp.size.y - scaled_25.y - 1.5)

	# Complete Route 9 (Glacial Ridge) now so 2.5x close-up showcases auto-shown Layer_Routes + Gold Crown!
	var r9_pool: Array = route_dict.get("route_9_glacial_ridge", []) as Array
	for sp in r9_pool:
		GameState.mark_species_caught(str(sp), false, false)
	GameState.mark_species_caught("pyrotitan", false, false)
	map_ui.refresh_map_markers()

	# Capture 2.5x close-up screenshot centered on North-Central Main Isle (Route 9 Gold Crown + Worldhearth Observatory)
	if DisplayServer.get_name() != "headless":
		map_ui.select_node("route_9_glacial_ridge", false)
		map_ui._camera_world_pos = Vector2(216.0, 146.0)
		map_ui._camera_target_pos = Vector2(216.0, 146.0)
		map_ui._apply_camera_to_canvas()
		await get_tree().process_frame
		await get_tree().process_frame
		var img_z := get_viewport().get_texture().get_image()
		if img_z != null:
			img_z.save_png("res://_visual_check/worldmap_zoom_2_5x.png")
			print("[SCREENSHOT] Saved _visual_check/worldmap_zoom_2_5x.png")

	# Verify clicking the 4 toggle buttons + KEY_1..KEY_4 hotkeys & clicking RESET [0] button
	var btn_toggle_ok := true
	for bpair in [[b_towns, l_towns], [b_routes, l_routes], [b_legs, l_legs], [b_radar, l_roamers]]:
		var b_ctrl := bpair[0] as Button
		var l_ctrl := bpair[1] as Control
		var was_v := l_ctrl.visible
		b_ctrl.pressed.emit()
		if l_ctrl.visible == was_v:
			btn_toggle_ok = false
		b_ctrl.pressed.emit()
		if l_ctrl.visible != was_v:
			btn_toggle_ok = false

	var hk_ok := true
	for pair in [[KEY_1, l_towns], [KEY_2, l_routes], [KEY_3, l_legs], [KEY_4, l_roamers]]:
		var ev := InputEventKey.new()
		ev.keycode = int(pair[0])
		ev.pressed = true
		map_ui._unhandled_input(ev)
		if (pair[1] as Control).visible:
			hk_ok = false
		map_ui._unhandled_input(ev)
		if not (pair[1] as Control).visible:
			hk_ok = false

	# Clicking RESET [0] returns to 1.0x AND restores default decluttered Layer_Routes OFF!
	b_reset.pressed.emit()
	var reset_ok := is_equal_approx(map_ui.get_zoom_factor(), 1.0) and map_ui.overview_mode and not l_routes.visible

	_assert_ok(
		zoom_seq == [1.0, 1.5, 2.0, 2.5]
		and is_equal_approx(clamped_max, 2.5)
		and routes_auto_shown_15
		and pin_scale_ok
		and clamp_tl_ok and clamp_br_ok
		and btn_toggle_ok and hk_ok and reset_ok,
		"Multi-step zoom [1.0..2.5], auto-show routes >= 1.5x, pin-scale, clamp, toggle buttons & RESET [0] verified",
		"seq=%s auto15=%s pin_scale25=%.3f clamp=(%s,%s) btns=%s hk=%s reset=%s" % [
			str(zoom_seq), str(routes_auto_shown_15), pin_scale_at_25,
			str(clamp_tl_ok), str(clamp_br_ok), str(btn_toggle_ok), str(hk_ok), str(reset_ok)
		]
	)

	# 3. Verify Route 9 Gold Crown + ★ COMPLETE + survives [F] filter!
	map_ui.select_node("route_9_glacial_ridge", false)
	var r9_desc := map_ui._side_desc_lbl.text
	var r9_crowned_before := ("route_9_glacial_ridge" in map_ui._completed_route_zones)
	var legs_before := map_ui.get_static_original_legendary_markers(false).size()

	# Toggle [F] filter -> hide captured legendaries/rifts, keep route completion crowns intact!
	var filter_state := map_ui.toggle_show_caught_legendaries(false)
	var r9_crowned_after := ("route_9_glacial_ridge" in map_ui._completed_route_zones)
	var r9_crown_node_after := l_routes.get_node_or_null("RouteCrown_route_9_glacial_ridge") if is_instance_valid(l_routes) else null
	var legs_after := map_ui.get_static_original_legendary_markers(false).size()
	_assert_ok(
		r9_crowned_before
		and r9_crowned_after
		and is_instance_valid(r9_crown_node_after)
		and not filter_state
		and r9_desc.contains("★ COMPLETE")
		and legs_after <= legs_before
		and map_ui._tex_crown != null
		and map_ui._canvas.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
		"Route Completion Gold Crown node in Layer_Routes & ★ COMPLETE render with TEXTURE_FILTER_NEAREST and survive [F] toggle",
		"before=%s after=%s crown_node=%s legs=%d->%d" % [str(r9_crowned_before), str(r9_crowned_after), str(is_instance_valid(r9_crown_node_after)), legs_before, legs_after]
	)

	# Capture visual check screenshot when running with a renderer (non-headless)
	if DisplayServer.get_name() != "headless":
		map_ui.select_node("worldhearth_observatory", false)
		await get_tree().process_frame
		await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		if img != null:
			img.save_png("res://_visual_check/worldmap_routes_sync.png")
			print("[SCREENSHOT] Saved _visual_check/worldmap_routes_sync.png")

	map_ui.queue_free()
	await get_tree().process_frame

	# 4. PaleodexPopup "Where to Catch: <Location>" lookup for official Pokémon, Ambree, Rotom & Chonk 2.0
	var loc_checks: Dictionary = {
		"rotom": "Preservation Society Outpost Monitor",
		"pikachu": "Route 7 (Storm-Glass Caverns)",
		"arceus": "Chrono-Rift Portals (World Map)",
		"ambree": "Route 1 (Triassic Basin)",
		"chonk_2_0": "Cycad Trail (Amber Flute Bridge)",
	}
	var all_loc_ok := true
	for sp_id in loc_checks.keys():
		var got_loc := PaleodexPopup.get_where_to_catch(str(sp_id))
		var expect_sub := str(loc_checks[sp_id])
		if not got_loc.contains(expect_sub):
			all_loc_ok = false
			push_error("Paleodex location mismatch for %s: got='%s' expected substr='%s'" % [sp_id, got_loc, expect_sub])
	_assert_ok(all_loc_ok, "PaleodexPopup.get_where_to_catch resolves Rotom, Pikachu, Arceus, Ambree & Chonk 2.0")

	GameState.mark_species_caught("chonk_2_0", false, false)
	GameState.mark_species_caught("ambree", false, false)
	var dex_ui := PaleodexPopup.new()
	add_child(dex_ui)
	await get_tree().process_frame
	dex_ui._select_species("chonk_2_0", false)
	var chonk_lbl := dex_ui._detail_location_lbl.text if is_instance_valid(dex_ui._detail_location_lbl) else ""
	dex_ui._select_species("ambree", false)
	var ambree_lbl := dex_ui._detail_location_lbl.text if is_instance_valid(dex_ui._detail_location_lbl) else ""
	_assert_ok(
		chonk_lbl.begins_with("Where to Catch:") and chonk_lbl.contains("Cycad Trail (Amber Flute Bridge)")
		and ambree_lbl.begins_with("Where to Catch:") and ambree_lbl.contains("Route 1"),
		"PaleodexPopup renders 'Where to Catch: <Location>' live on species detail card",
		"chonk='%s' | ambree='%s'" % [chonk_lbl, ambree_lbl]
	)

	if DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		await get_tree().process_frame
		var img2 := get_viewport().get_texture().get_image()
		if img2 != null:
			img2.save_png("res://_visual_check/paleodex_where_to_catch.png")
			print("[SCREENSHOT] Saved _visual_check/paleodex_where_to_catch.png")

	dex_ui.queue_free()
	await get_tree().process_frame

	print("----------------------------------------------------------------------")
	print("WORLDMAP & PALEODEX SYNC SUMMARY: %d passed | %d failed" % [_passed, _failed])
	print("RESULT: %s" % ("PASSED" if _failed == 0 else "FAILED"))
	get_tree().quit(0 if _failed == 0 else 1)
