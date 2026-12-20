extends Node

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	await get_tree().process_frame
	print("=== VERIFY 108: WORLDMAP ROUTE COMPLETION GOLD CROWNS ===")

	await _run_checks()

	print("")
	print("SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _assert_ok(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		push_error("[FAIL] %s" % label)


func _collect_label_texts(node: Node, out: Array[String]) -> void:
	if node is Label:
		out.append((node as Label).text)
	for ch in node.get_children():
		_collect_label_texts(ch, out)


func _run_checks() -> void:
	# Clean Paleodex & party state so starter/default entries don't skew route counts
	GameState.paleodex.clear()
	GameState.party.clear()

	# 1. Verify route_encounters.json loads & every key matches a valid WorldMap archipelago node
	_assert_ok(FileAccess.file_exists(WorldMapUI.ROUTE_ENCOUNTERS_PATH), "route_encounters.json exists at res://data/route_encounters.json")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(WorldMapUI.ROUTE_ENCOUNTERS_PATH))
	_assert_ok(parsed is Dictionary and (parsed as Dictionary).size() == 13, "route_encounters.json parses cleanly with 13 archipelago routes")

	OverworldManager.ensure_graph_loaded()
	var valid_nodes: Dictionary = {}
	for n in OverworldManager.get_all_map_nodes():
		valid_nodes[str(n.get("node_id", ""))] = true

	var missing_nodes: Array[String] = []
	if parsed is Dictionary:
		for raw_k in (parsed as Dictionary).keys():
			var k := str(raw_k)
			if not valid_nodes.has(k):
				missing_nodes.append(k)
	_assert_ok(missing_nodes.is_empty(), "All 13 route_encounters.json keys match valid OverworldManager map nodes (missing=%s)" % [missing_nodes])

	# 2. Instantiate WorldMapUI and verify 7x7 gold pixel crown texture
	var ps := ResourceLoader.load("res://ui/WorldMapUI.tscn") as PackedScene
	var map_ui := ps.instantiate() as WorldMapUI
	map_ui.perform_scene_change = false
	get_tree().root.add_child(map_ui)
	await get_tree().process_frame

	_assert_ok(map_ui._tex_crown != null and map_ui._tex_crown is ImageTexture, "WorldMapUI builds _tex_crown ImageTexture on _ready")
	var crown_img: Image = map_ui._tex_crown.get_image() if map_ui._tex_crown != null else null
	var px_ok := false
	if crown_img != null and crown_img.get_width() == 7 and crown_img.get_height() == 7:
		var corner_alpha := crown_img.get_pixel(0, 0).a
		var yellow_px := crown_img.get_pixel(3, 1) # Y tip
		var orange_px := crown_img.get_pixel(3, 4) # O band
		px_ok = (
			corner_alpha < 0.01
			and yellow_px.is_equal_approx(Color("#FFE14D"))
			and orange_px.is_equal_approx(Color("#D97706"))
		)
	_assert_ok(px_ok, "_tex_crown is 7x7 nearest-neighbor pixel art with #FFE14D gold & #D97706 band")

	# 3. Verify merely SEEING all species on fernhollow does NOT count as caught
	var fh_pool: Array = (parsed as Dictionary).get("fernhollow", []) as Array
	for sp in fh_pool:
		GameState.mark_species_seen(str(sp), false, false)
	map_ui.refresh_map_markers()
	var seen_stats := map_ui._get_route_completion("fernhollow")
	_assert_ok(
		int(seen_stats.get("caught", -1)) == 0
		and int(seen_stats.get("total", -1)) == 4
		and not bool(seen_stats.get("complete", true))
		and not ("fernhollow" in map_ui._completed_route_zones),
		"Seen-only species do not award route completion crown (0/4)"
	)

	# 4. Partial capture (2/4 on fernhollow) -> no crown yet + Route Dex line in RichTextLabel tooltip
	GameState.mark_species_caught(str(fh_pool[0]), false, false)
	GameState.mark_species_caught(str(fh_pool[1]), false, false)
	map_ui.refresh_map_markers()
	map_ui.select_node("fernhollow", false)
	await get_tree().process_frame

	var partial_stats := map_ui._get_route_completion("fernhollow")
	var partial_bbcode := map_ui._side_desc_lbl.text if map_ui._side_desc_lbl != null else ""
	_assert_ok(
		map_ui._side_desc_lbl is RichTextLabel
		and map_ui._side_desc_lbl.bbcode_enabled
		and int(partial_stats.get("caught", -1)) == 2
		and not bool(partial_stats.get("complete", true))
		and not ("fernhollow" in map_ui._completed_route_zones)
		and partial_bbcode.ends_with("\nRoute Dex: 2/4"),
		"Partial capture appends '\\nRoute Dex: 2/4' in RichTextLabel tooltip without spawning crown"
	)

	# 5. Full capture (4/4 on fernhollow) -> gold crown spawned + BBCode ★ COMPLETE tooltip line
	GameState.mark_species_caught(str(fh_pool[2]), false, false)
	GameState.mark_species_caught(str(fh_pool[3]), false, false)
	map_ui.refresh_map_markers()
	map_ui.select_node("fernhollow", false)
	await get_tree().process_frame

	var full_stats := map_ui._get_route_completion("fernhollow")
	var full_bbcode := map_ui._side_desc_lbl.text if map_ui._side_desc_lbl != null else ""
	var full_parsed := map_ui._side_desc_lbl.get_parsed_text() if map_ui._side_desc_lbl != null else ""
	_assert_ok(
		int(full_stats.get("caught", -1)) == 4
		and bool(full_stats.get("complete", false))
		and ("fernhollow" in map_ui._completed_route_zones)
		and full_bbcode.ends_with("\nRoute Dex: 4/4 [color=#FFE14D]★ COMPLETE[/color]")
		and full_parsed.ends_with("\nRoute Dex: 4/4 ★ COMPLETE"),
		"100%% caught route spawns Gold Crown and renders BBCode '\\nRoute Dex: 4/4 [color=#FFE14D]★ COMPLETE[/color]'"
	)

	# 6. Multi-route completion: complete sparkcrag too and verify both crowned while others remain uncrowned
	var sc_pool: Array = (parsed as Dictionary).get("sparkcrag", []) as Array
	for sp in sc_pool:
		GameState.mark_species_caught(str(sp), false, false)
	map_ui.refresh_map_markers()
	await get_tree().process_frame
	_assert_ok(
		("fernhollow" in map_ui._completed_route_zones)
		and ("sparkcrag" in map_ui._completed_route_zones)
		and not ("ashcradle" in map_ui._completed_route_zones)
		and map_ui._completed_route_zones.size() == 2,
		"Multiple completed routes tracked independently (fernhollow + sparkcrag crowned, ashcradle uncrowned)"
	)

	# 7. TEXTURE_FILTER_NEAREST enforced on WorldMapUI root and archipelago canvas
	var root_ctrl := map_ui.get_node_or_null("WorldMapUIRoot") as Control
	_assert_ok(
		root_ctrl != null
		and root_ctrl.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and map_ui._canvas != null
		and map_ui._canvas.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
		"TEXTURE_FILTER_NEAREST enforced on WorldMapUIRoot and archipelago canvas"
	)

	map_ui.queue_free()
	await get_tree().process_frame
