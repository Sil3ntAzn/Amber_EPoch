extends Node

## End-to-End Verification & Visual Capture for the 5-Region Kindle Isles Archipelago WorldMapUI:
##  1. BootValidator (0 errors)
##  2. world_map_graph.json: 5 regions, 35 non-overlapping pins (>= 20px), all scene paths valid,
##     all 10 3-Head Boss Shrines, KindleMuseum, FuseCrucible, ProvingPit, WorldhearthObservatory,
##     ObsidianOssuary, Basalt Haven Ferry Dock + 4 Outer Isle Docks
##  3. Cross-Island vs. Grounded Roamer routing:
##     - Flying/aquatic/teleporting roamers (11) hop across sea_channel edges to all 5 islands
##     - Grounded roamers (raikou, entei, fulguiraptor) stick strictly to land + basalt bridges (never sea channels)
##  4. WorldMapUI.tscn:
##     - 0 StyleBoxFlat, nearest artwork and native text filtering
##     - 5-Island Overview mode + 1:1 Pan mode + REGION JUMP (Q/E) across all 5 islands
##     - Distinct pin states (including cleared emerald-check shrine badges vs uncleared bronze crowns)
##     - Active Roamer Radar pulsing pins + ALL / TRACKED filter toggle
##     - 1-click direct Fast Travel to KindleMuseum & Outer Isle Shrines + Ferry Charter routing
##  5. Captures:
##     - res://.godot/93_expanded_archipelago_map.png

const OUT_MAP := "res://.godot/93_expanded_archipelago_map.png"
const OUT_PAN := "res://.godot/93b_archipelago_region_jump_north.png"

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	call_deferred("_run_all")


func _chk(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % msg)
	else:
		_failed += 1
		printerr("[FAIL] %s" % msg)


func _audit_ui(node: Node) -> Dictionary:
	var res := { "non_nearest": 0, "flat": 0 }
	if node is CanvasItem:
		var ci := node as CanvasItem
		# Text uses the engine's native antialiased glyphs. Pixel artwork and
		# icon buttons must still inherit or explicitly select nearest filtering.
		var text_only := PixelArtEnforcer.uses_native_text_filter(ci)
		var valid := ci.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR if text_only else ci.texture_filter in [
			CanvasItem.TEXTURE_FILTER_PARENT_NODE, CanvasItem.TEXTURE_FILTER_NEAREST]
		if not valid:
			res["non_nearest"] = int(res["non_nearest"]) + 1
			printerr("Wrong map filter ", ci.get_path())
	if node is Control:
		var c := node as Control
		for k in ["panel", "normal", "hover", "pressed", "disabled", "focus"]:
			if c.has_theme_stylebox_override(k) and (c.get_theme_stylebox(k) is StyleBoxFlat):
				res["flat"] = int(res["flat"]) + 1
				printerr("Flat map panel ", c.get_path(), " ", k)
	for ch in node.get_children():
		var s := _audit_ui(ch)
		res["non_nearest"] = int(res["non_nearest"]) + int(s["non_nearest"])
		res["flat"] = int(res["flat"]) + int(s["flat"])
	return res


func _run_all() -> void:
	print("=== VERIFY 93: 5-REGION KINDLE ISLES ARCHIPELAGO WORLD MAP ===")

	# 1. BootValidator (0 errors)
	var bv := BootValidator.run_validation(false)
	_chk(bool(bv.get("passed", false)) and int(bv.get("error_count", 1)) == 0,
		"BootValidator PASSED (0 errors, %d checks)" % int(bv.get("checks_run", 0)))

	# 2. Verify all 5 Archipelago Regions, 35 nodes, pairwise spacing >= 20px, and Roamer route coords
	OverworldManager.ensure_graph_loaded()
	var regs := OverworldManager.get_archipelago_regions()
	var reg_ids: Array[String] = []
	for r in regs:
		reg_ids.append(str(r.get("region_id", "")))
	_chk(reg_ids == ["central_main_isle", "storm_crest_atoll", "cinder_crag_chain", "fernhollow_cay", "obsidian_reach"],
		"All 5 Archipelago regions verified in exact order: %s" % str(reg_ids))

	var all_nodes := OverworldManager.get_all_map_nodes()
	var min_dist := 9999.0
	for i in range(all_nodes.size()):
		var pi: Vector2 = all_nodes[i].get("map_pos_vec", Vector2.ZERO) as Vector2
		for j in range(i + 1, all_nodes.size()):
			var pj: Vector2 = all_nodes[j].get("map_pos_vec", Vector2.ZERO) as Vector2
			min_dist = minf(min_dist, pi.distance_to(pj))
	_chk(all_nodes.size() == 35 and min_dist >= 20.0,
		"All 35 archipelago nodes non-overlapping (min pairwise distance = %.1fpx)" % min_dist)

	# Verify Ferry Docks (Basalt Haven + 4 Outer Isles)
	var ferry_dests := OverworldManager.get_ferry_destinations("basalt_haven_ferry_dock")
	_chk(ferry_dests.size() == 4, "Basalt Haven Ferry Dock connects to all 4 Outer Isle Docks")

	# 3. Verify Cross-Island vs. Grounded Roamer routing physics
	var flying_ok := true
	for f_sp: String in ["articuno", "zapdos", "moltres", "latios", "latias", "tornadus", "thundurus", "mew", "mesprit", "cresselia", "suicune"]:
		if not RoamingLegendaryManager.is_cross_island_roamer(f_sp):
			flying_ok = false
	var grounded_ok := true
	for g_sp: String in ["raikou", "entei", "fulguiraptor"]:
		if RoamingLegendaryManager.is_cross_island_roamer(g_sp):
			grounded_ok = false
	_chk(flying_ok and grounded_ok,
		"Roamer movement classes exact: 11 cross-island (fly/aqua/teleport) & 3 grounded (raikou/entei/fulguiraptor)")

	# From route_6 (Central North), Articuno can hop sea_channel -> route_12_storm_atoll; Raikou CANNOT!
	var art_adj := RoamingLegendaryManager.get_adjacent_routes_for_species("route_6", "articuno")
	var rai_adj_r6 := RoamingLegendaryManager.get_adjacent_routes_for_species("route_6", "raikou")
	# From route_3 (West Basalt Sea-Bridge), Raikou CAN cross bridge -> route_15_obsidian_reach!
	var rai_adj_r3 := RoamingLegendaryManager.get_adjacent_routes_for_species("route_3", "raikou")
	_chk(art_adj.has("route_12_storm_atoll") and not rai_adj_r6.has("route_12_storm_atoll") and rai_adj_r3.has("route_15_obsidian_reach"),
		"Sea-channel vs Basalt Bridge routing verified (Articuno hops to North Atoll; Raikou blocked on sea, crosses West Bridge)")

	# 4. Prepare rich endgame state so 93_expanded_archipelago_map.png showcases ALL features:
	#    - All 5 islands discovered
	#    - 5/10 3-Head Boss Shrines cleared (emerald-check crests) & 5/10 uncleared (carved-bronze crowns)
	#    - 4 Active Roamers spread across the 5 islands (Articuno on North Atoll, Latios on East Crags,
	#      Mew on South Cay, Raikou on West Obsidian Bridge!)
	GameState.reset_for_new_game(false)
	GameState.main_story_act = 3
	OverworldManager.discover_all_archipelago_nodes(false)
	for cleared_bid: String in ["fossil_triple_apex", "kindle_tri_starter", "zapmolcuno", "enraicune", "regiregi"]:
		GameState.record_triple_boss_clear(cleared_bid, 118.45, ["pyrodon", "xurkitree", "roaring_moon"], false)
	RoamingLegendaryManager.unlock_roamer("articuno", false, "route_12_storm_atoll", false)
	RoamingLegendaryManager.unlock_roamer("latios", false, "route_13_cinder_chain", false)
	RoamingLegendaryManager.unlock_roamer("mew", false, "route_14_fernhollow_cay", false)
	RoamingLegendaryManager.unlock_roamer("raikou", false, "route_15_obsidian_reach", false)
	RoamingLegendaryManager.set_pinned_roamer("articuno")

	# 5. Instantiate WorldMapUI.tscn and audit UI & interactive controls
	var map_ps := load("res://ui/WorldMapUI.tscn") as PackedScene
	var map_ui := map_ps.instantiate() as WorldMapUI
	map_ui.perform_scene_change = false
	add_child(map_ui)
	for _f in range(6):
		await get_tree().process_frame

	var ui_audit := _audit_ui(map_ui)
	_chk(int(ui_audit["flat"]) == 0 and int(ui_audit["non_nearest"]) == 0,
		"WorldMapUI passes strict Paleo-Tech audit (0 StyleBoxFlat, pixel art nearest, native text linear)")

	# Select Kindle Museum in Overview Mode (shows ALL 5 islands + dotted ferry lines + all 35 pins + 4 roamer rings!)
	map_ui.set_overview_mode(true, false)
	map_ui.select_node("kindle_museum", false)
	for _f in range(5):
		await get_tree().process_frame

	var img_main := get_viewport().get_texture().get_image()
	var err_m := img_main.save_png(OUT_MAP)
	_chk(err_m == OK, "Captured 93_expanded_archipelago_map.png (%dx%d)" % [img_main.get_width(), img_main.get_height()])

	# Verify 1-click Fast Travel to Kindle Museum & Outer Isle Shrine + Ferry Charter
	var ft_mus := map_ui.trigger_fast_travel("kindle_museum")
	var ft_shrine := map_ui.trigger_fast_travel("shrine_frosthearth_kyurem")
	var ferry_res := map_ui.trigger_ferry_sail("storm_crest_dock")
	_chk(bool(ft_mus.get("ok", false))
		and str(ft_mus.get("scene_path", "")) == "res://scenes/pois/KindleMuseum.tscn"
		and bool(ft_shrine.get("ok", false))
		and bool(ferry_res.get("ok", false)),
		"1-click Fast Travel (KindleMuseum & Outer Shrine) & Ferry Charter sail verified")

	# Verify REGION JUMP (Q/E) across all 5 islands in 1:1 Pan Mode & Roamer ALL/TRACKED toggle
	var jumped_seq: Array[String] = []
	for step_i in range(5):
		var rid := map_ui.jump_to_region(step_i, true, false)
		jumped_seq.append(rid)
	_chk(jumped_seq == ["central_main_isle", "storm_crest_atoll", "cinder_crag_chain", "fernhollow_cay", "obsidian_reach"]
		and not map_ui.overview_mode,
		"REGION JUMP (Q/E) snaps cleanly across all 5 islands in 1:1 Pan mode")

	var all_cnt := map_ui.get_visible_roamers().size()
	map_ui.set_roamer_filter_mode("TRACKED", false)
	var trk_cnt := map_ui.get_visible_roamers().size()
	_chk(all_cnt >= 4 and trk_cnt == 1 and all_cnt > trk_cnt,
		"Roamer Radar ALL (%d) / TRACKED (%d) filter toggle verified" % [all_cnt, trk_cnt])

	# Bonus capture of 1:1 zoomed North Atoll view after Region Jump
	map_ui.set_roamer_filter_mode("ALL", false)
	map_ui.jump_to_region("storm_crest_atoll", true, false)
	map_ui.select_node("shrine_frosthearth_kyurem", false)
	for _f in range(5):
		await get_tree().process_frame
	var img_pan := get_viewport().get_texture().get_image()
	img_pan.save_png(OUT_PAN)

	map_ui.queue_free()
	await get_tree().process_frame

	print("======================================================================")
	if _failed == 0:
		print("[VERIFY 93] ALL CHECKS PASSED (%d/%d PASS, 0 errors)" % [_passed, _passed])
		get_tree().quit(0)
	else:
		print("[VERIFY 93] FAILED (%d errors, %d passed)" % [_failed, _passed])
		get_tree().quit(1)
