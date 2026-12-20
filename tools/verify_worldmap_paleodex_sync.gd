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
	"worldhearth_observatory", "drakeperch_spire",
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
		check_keys.append(str(rk))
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
		"Selecting/hovering Routes 1-11, Worldhearth Observatory & Drakeperch Spire populates Route Dex tooltips"
	)

	var all_pois_ok := true
	for h_id in REQUIRED_HUBS:
		if map_ui.select_node(h_id, false).is_empty():
			all_pois_ok = false
			push_error("Failed to select major hub/POI: %s" % h_id)
	_assert_ok(all_pois_ok, "All 9 Major Hubs & Landmarks (Guildhall, Colosseum, Mess Hall, Talon Outpost, etc.) selectable")

	# 3. Complete Route 9 (Glacial Ridge) -> verify 7x7 Gold Crown + ★ COMPLETE + survives [F] filter!
	var r9_pool: Array = route_dict.get("route_9_glacial_ridge", []) as Array
	for sp in r9_pool:
		GameState.mark_species_caught(str(sp), false, false)
	# Also mark an Original Legendary caught so we can verify [F] hides caught legendaries WITHOUT hiding route crowns
	GameState.mark_species_caught("pyrotitan", false, false)
	map_ui.refresh_map_markers()
	map_ui.select_node("route_9_glacial_ridge", false)
	var r9_desc := map_ui._side_desc_lbl.text
	var r9_crowned_before := ("route_9_glacial_ridge" in map_ui._completed_route_zones)
	var legs_before := map_ui.get_static_original_legendary_markers(false).size()

	# Toggle [F] filter -> hide captured legendaries/rifts, keep route completion crowns intact!
	var filter_state := map_ui.toggle_show_caught_legendaries(false)
	var r9_crowned_after := ("route_9_glacial_ridge" in map_ui._completed_route_zones)
	var legs_after := map_ui.get_static_original_legendary_markers(false).size()
	_assert_ok(
		r9_crowned_before
		and r9_crowned_after
		and not filter_state
		and r9_desc.contains("★ COMPLETE")
		and legs_after <= legs_before
		and map_ui._tex_crown != null
		and map_ui._canvas.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
		"Route Completion Gold Crown & ★ COMPLETE render with TEXTURE_FILTER_NEAREST and survive [F] toggle",
		"before=%s after=%s legs=%d->%d" % [str(r9_crowned_before), str(r9_crowned_after), legs_before, legs_after]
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
		"rotom": "Team Talon Outpost Monitor",
		"pikachu": "Route 7 (Storm-Glass Caverns)",
		"arceus": "Chrono-Rift Portals (World Map)",
		"ambree": "Route 1 (Triassic Basin)",
		"chonk_2_0": "Basalt Haven",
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
		chonk_lbl.begins_with("Where to Catch:") and chonk_lbl.contains("Basalt Haven")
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
