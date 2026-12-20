extends Node2D

const CAPTURE_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/99_world_map_markers.png"

var _passed: int = 0
var _failed: int = 0
var _roamer_signal_received: String = ""


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		printerr("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _count_stylebox_flats(node: Node) -> int:
	var n := 0
	if node is Control:
		var c := node as Control
		for prop in ["panel", "normal", "hover", "pressed", "focus", "disabled"]:
			if c.has_theme_stylebox_override(prop):
				if c.get_theme_stylebox(prop) is StyleBoxFlat:
					n += 1
	for ch in node.get_children():
		n += _count_stylebox_flats(ch)
	return n


func _collect_labels_text(node: Node, out: Array[String]) -> void:
	if node is Label:
		out.append((node as Label).text)
	for ch in node.get_children():
		_collect_labels_text(ch, out)


func _ready() -> void:
	await get_tree().process_frame
	print("=== VERIFY & CAPTURE 99: WORLD MAP MARKERS ===")

	# 1. BootValidator (0 errors — includes original_legendaries.json zone_id & Fulguiraptor route checks)
	var bv := get_node_or_null("/root/BootValidator")
	var bv_ok := is_instance_valid(bv) and bool(bv.call("run_all_checks"))
	var bv_errs: Array = bv.last_report.get("errors", []) if is_instance_valid(bv) else []
	_check(bv_ok, "BootValidator passes with 0 errors (all original_legendaries zone_ids mapped)", "errors=%d" % bv_errs.size())

	# 2. Prepare clean deterministic post-game GameState showcase
	GameState.legendary_states.clear()
	GameState.mounted_original_legendary_plaques.clear()
	GameState.paleodex.clear()
	GameState.main_story_act = 1
	GameState.rift_capacitor_shattered = false
	GameState.roaming_fulguiraptor_caught = false
	GameState.roaming_fulguiraptor_zone = "route_7"
	GameState.set_flag("act3_caldera_cleared", false, false)
	OverworldManager.discover_all_archipelago_nodes(false)

	var wm_scene := load("res://ui/WorldMapUI.tscn") as PackedScene
	var wm := wm_scene.instantiate() as WorldMapUI
	wm.perform_scene_change = false
	add_child(wm)
	await get_tree().process_frame

	# 3. Verify pre-story gating hides Act 2/3 legendaries in Act 1
	var act1_markers := wm.get_static_original_legendary_markers(false)
	_check(act1_markers.size() == 2, "Story-gating hides Act 2/3 legendaries in Act 1", "act1_visible=%d" % act1_markers.size())

	# Unlock Act 3 + Post-Game + Shiny Charm + 2 Caught Static Legendaries
	GameState.main_story_act = 3
	GameState.rift_capacitor_shattered = true
	GameState.set_flag("act3_caldera_cleared", true, false)
	GameState.mark_triple_boss_defeated("fossil_tricore_sovereign", false)
	GameState.grant_shiny_charm()
	GameState.set_legendary_state("shrine_orig_bronzolith", "caught", false)
	GameState.set_legendary_state("shrine_orig_ochregeist", "caught", false)

	var act3_markers := wm.get_static_original_legendary_markers(false)
	_check(act3_markers.size() == 12, "All 12 static Original Legendaries visible in Act 3 post-game (13th is Roaming Fulguiraptor)", "visible=%d" % act3_markers.size())

	# 4. Verify [F] Toggle Captured filters out caught legendaries (12 -> 10) and restores back to 12
	wm.toggle_show_caught_legendaries(false)
	var filtered_markers := wm.get_static_original_legendary_markers(false)
	_check(filtered_markers.size() == 10 and not wm.show_caught_legendaries, "[F] Filter Caught hides the 2 caught static legendaries", "filtered=%d" % filtered_markers.size())
	wm.toggle_show_caught_legendaries(false)
	_check(wm.get_static_original_legendary_markers(false).size() == 12 and wm.show_caught_legendaries, "[F] Filter Caught restores caught static legendaries cleanly")

	# 5. Verify Roaming Fulguiraptor advance & roamer_moved signal
	_roamer_signal_received = ""
	GameState.roamer_moved.connect(func(nz: String) -> void: _roamer_signal_received = nz)
	var start_fz := GameState.roaming_fulguiraptor_zone
	var moved_fz := GameState.advance_roaming_fulguiraptor()
	_check(not moved_fz.is_empty() and moved_fz != start_fz and _roamer_signal_received == moved_fz, "advance_roaming_fulguiraptor() moves route & emits roamer_moved", "%s -> %s" % [start_fz, moved_fz])

	# 6. Verify Chrono-Rifts (3 landmarks + 1 rotating daily rift route) + "+SHINY ODDS" tooltip
	var rifts := wm.get_active_chrono_rift_markers()
	_check(rifts.size() == 4, "get_active_chrono_rifts() returns 3 landmark portals + 1 daily rift route", "count=%d" % rifts.size())
	wm.select_chrono_rift("rift_obsidian_ossuary", false)
	await get_tree().process_frame
	var rift_labels: Array[String] = []
	_collect_labels_text(wm, rift_labels)
	var rift_blob := " | ".join(rift_labels)
	_check(rift_blob.contains("+SHINY ODDS"), "Chrono-Rift tooltip displays +SHINY ODDS micro-badge")
	_check(rift_blob.contains("SHINY CHARM BOOSTED"), "Tooltip displays SHINY CHARM BOOSTED when Shiny Charm owned")

	# 7. Verify Same-Zone Fulguiraptor Alert ("SIGNAL DETECTED — SAME ZONE!") & select for screenshot
	GameState.roaming_fulguiraptor_caught = false
	GameState.roaming_fulguiraptor_zone = "route_7"
	GameState.current_zone_id = "route_7"
	OverworldManager.current_route_id = "route_7"
	wm.select_fulguiraptor_tracker(false)
	await get_tree().process_frame
	var fulg_labels: Array[String] = []
	_collect_labels_text(wm, fulg_labels)
	var fulg_blob := " | ".join(fulg_labels)
	_check(wm.is_player_in_fulguiraptor_zone(), "is_player_in_fulguiraptor_zone() detects same-zone match on route_7")
	_check(fulg_blob.contains("SIGNAL DETECTED — SAME ZONE!"), "Tooltip displays 'SIGNAL DETECTED — SAME ZONE!' when on Fulguiraptor's route")

	# 8. Verify procedural pixel icons exist (11x11 & 5x5) and 0 StyleBoxFlat regressions
	var crown_t := WorldMapUI.get_pin_icon_texture("orig_legendary_crown")
	var pip_t := WorldMapUI.get_pin_icon_texture("captured_check_pip")
	var storm_t := WorldMapUI.get_pin_icon_texture("fulguiraptor_storm_pin")
	var v0 := WorldMapUI.get_pin_icon_texture("chrono_rift_vortex_0")
	var v1 := WorldMapUI.get_pin_icon_texture("chrono_rift_vortex_1")
	_check(
		crown_t.get_size() == Vector2(11, 11)
		and pip_t.get_size() == Vector2(5, 5)
		and storm_t.get_size() == Vector2(11, 11)
		and v0.get_size() == Vector2(11, 11)
		and v1.get_size() == Vector2(11, 11),
		"All procedural nearest-neighbor pixel marker icons generated cleanly"
	)
	var flats := _count_stylebox_flats(wm)
	_check(flats == 0, "Zero StyleBoxFlat regressions in WorldMapUI", "flats=%d" % flats)

	# 9. Let animations tick cleanly (~0.55s) so radar rings, crown bob, & vortex rotation render crisply, then capture!
	wm.set_overview_mode(true, false)
	for _i in range(20):
		await get_tree().process_frame

	if DisplayServer.get_name() != "headless":
		var img := get_viewport().get_texture().get_image()
		var dir_p := CAPTURE_PATH.get_base_dir()
		if not DirAccess.dir_exists_absolute(dir_p):
			DirAccess.make_dir_recursive_absolute(dir_p)
		var err := img.save_png(CAPTURE_PATH)
		_check(err == OK and FileAccess.file_exists(CAPTURE_PATH), "Captured 99_world_map_markers.png", CAPTURE_PATH)

	print("----------------------------------------------------------------------")
	print("CAPTURE 99 COMPLETE — %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
