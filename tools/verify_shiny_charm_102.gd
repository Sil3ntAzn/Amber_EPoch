extends Node2D

const TMP_SAVE_PATH := "user://verify_shiny_charm_102_save.json"

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		printerr("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== VERIFY 102: DUAL-PATH SHINY CHARM & ODDS CONFIG ===")

	# 1. BootValidator check (0 errors)
	var bv_ok: bool = BootValidator.run_all_checks()
	_assert(bv_ok, "BootValidator.run_all_checks() passed with 0 errors")

	# 2. Constants check
	_assert(
		GameState.SHINY_BASE_ODDS == 4096 and GameState.SHINY_CHARM_EXTRA_ROLLS == 2,
		"Constants SHINY_BASE_ODDS=4096 and SHINY_CHARM_EXTRA_ROLLS=2"
	)

	# 3. Path A: Paleodex completion threshold
	GameState.reset_for_new_game()
	_assert(
		not GameState.has_shiny_charm() and not GameState.can_unlock_shiny_charm(5),
		"Fresh state starts without Shiny Charm and ineligible for Path A (5 species)"
	)
	var sample_species: Array[String] = ["kindlony", "finnyx", "cycylo", "velorix", "ankylith"]
	GameState.paleodex.clear()
	for i in range(4):
		GameState.mark_species_caught(sample_species[i], false, false)
	_assert(
		not GameState.can_unlock_shiny_charm(5),
		"Path A stays false at 4/5 Paleodex caught"
	)
	GameState.mark_species_caught(sample_species[4], false, false)
	_assert(
		GameState.can_unlock_shiny_charm(5),
		"Path A returns true at 5/5 Paleodex caught"
	)

	var signal_state := { "fired": false, "path": "" }
	var on_unlock := func(p: String) -> void:
		signal_state["fired"] = true
		signal_state["path"] = p
	GameState.shiny_charm_unlocked.connect(on_unlock)

	var granted_a: bool = GameState.grant_shiny_charm(false, null, true)
	await get_tree().process_frame
	await get_tree().process_frame

	var banner_ok := false
	var banner_style_clean := true
	if SideStoryManager != null and is_instance_valid(SideStoryManager._banner_panel):
		var b_node: Node = SideStoryManager._banner_panel
		banner_ok = true
		var nodes_to_check: Array[Node] = [b_node]
		nodes_to_check.append_array(_collect_descendants(b_node))
		for child in nodes_to_check:
			if child is PanelContainer:
				var sb: StyleBox = (child as PanelContainer).get_theme_stylebox("panel")
				if sb is StyleBoxFlat:
					banner_style_clean = false
			if child is CanvasItem and (child as CanvasItem).texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR:
				banner_style_clean = false

	_assert(
		granted_a and GameState.has_shiny_charm() and GameState.shiny_charm_awarded and int(GameState.bag.get("shiny_charm", 0)) >= 1 and bool(signal_state["fired"]),
		"grant_shiny_charm() marks owned, adds key item, and emits shiny_charm_unlocked"
	)
	_assert(
		banner_ok and banner_style_clean,
		"Carved-bronze KEY ITEM OBTAINED — SHINY CHARM banner displayed cleanly (0 StyleBoxFlat, nearest-neighbor)"
	)
	_assert(
		not GameState.can_unlock_shiny_charm(5) and not GameState.grant_shiny_charm(false),
		"Duplicate Shiny Charm grants cleanly blocked once owned"
	)
	GameState.shiny_charm_unlocked.disconnect(on_unlock)

	# 4. Path B: Kindle Museum Trophy Wing Mastery (10 Accord Seals + 2 Post-Game Side Arcs)
	GameState.reset_for_new_game()
	var all_bosses: Array[String] = GameState.TRIPLE_BOSS_RECORD_ORDER
	_assert(all_bosses.size() == 10, "TRIPLE_BOSS_RECORD_ORDER contains all 10 Triple Fusion bosses")

	# 4a: 10 Accord Seals + only 1 side arc -> false
	for b_id in all_bosses:
		GameState.record_triple_boss_clear(b_id, 42.0, ["kindlony"], false)
	GameState.side_story_progress["fractured_sky"] = 4
	GameState.side_story_progress["echoes_of_the_accord"] = 3
	_assert(
		not GameState.can_unlock_shiny_charm(),
		"Path B stays false with 10 Accord Seals + only 1 post-game side arc cleared"
	)

	# 4b: 10 Accord Seals + both side arcs -> true; pedestal marks shiny_charm_ready for Archivist Orin
	GameState.side_story_progress["echoes_of_the_accord"] = 4
	_assert(
		GameState.can_unlock_shiny_charm(),
		"Path B returns true with 10 Accord Seals + fractured_sky(4) + echoes_of_the_accord(4)"
	)
	var ped_res: Dictionary = GameState.claim_grand_accord_pedestal_reward(false)
	_assert(
		bool(ped_res.get("ok", false)) and bool(ped_res.get("shiny_charm_ready", false)) and not GameState.has_shiny_charm(),
		"claim_grand_accord_pedestal_reward() flags shiny_charm_ready cleanly for Archivist Orin ceremony"
	)

	# 4c: 9 Accord Seals + both side arcs -> false, then 10th mark_triple_boss_defeated() flips shiny_charm_ready!
	GameState.reset_for_new_game()
	GameState.side_story_progress["fractured_sky"] = 4
	GameState.side_story_progress["echoes_of_the_accord"] = 4
	for i in range(9):
		GameState.record_triple_boss_clear(all_bosses[i], 38.0, ["kindlony"], false)
	_assert(
		not GameState.can_unlock_shiny_charm(),
		"Path B stays false with 9/10 Accord Seals + both side arcs cleared"
	)
	var tenth_res: Dictionary = GameState.mark_triple_boss_defeated(all_bosses[9], false, false, 35.0, ["kindlony"])
	_assert(
		bool(tenth_res.get("shiny_charm_ready", false)) and GameState.can_unlock_shiny_charm() and not GameState.has_shiny_charm(),
		"10th Triple Boss defeat unlocks Shiny Charm eligibility for Archivist Orin ceremony"
	)
	_assert(
		GameState.grant_shiny_charm(false) and GameState.has_shiny_charm(),
		"grant_shiny_charm() awards Shiny Charm cleanly after Path B eligibility"
	)

	# 5. Save / Load persistence (has_shiny_charm & shiny_charm_awarded)
	var saved_ok: bool = GameState.save_game(TMP_SAVE_PATH)
	var raw_json_txt := FileAccess.get_file_as_string(TMP_SAVE_PATH)
	var parsed_v: Variant = JSON.parse_string(raw_json_txt)
	var parsed_dict: Dictionary = parsed_v as Dictionary if parsed_v is Dictionary else {}
	_assert(
		saved_ok and bool(parsed_dict.get("has_shiny_charm", false)) and bool(parsed_dict.get("shiny_charm_awarded", false)),
		"save_game() persists has_shiny_charm=true and shiny_charm_awarded=true"
	)
	GameState.reset_for_new_game()
	_assert(not GameState.has_shiny_charm(), "reset_for_new_game() clears Shiny Charm state cleanly")
	var loaded_ok: bool = GameState.load_game(TMP_SAVE_PATH)
	_assert(
		loaded_ok and GameState.has_shiny_charm() and GameState.shiny_charm_awarded and int(GameState.bag.get("shiny_charm", 0)) >= 1,
		"load_game() restores has_shiny_charm, shiny_charm_awarded, and bag['shiny_charm']"
	)
	if FileAccess.file_exists(TMP_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE_PATH))

	# 6. Multi-roll shiny odds & allow_shiny guardrail
	GameState.reset_for_new_game()
	var rolls_base_0: int = GameState.get_shiny_charm_total_rolls(0)
	var rolls_base_2: int = GameState.get_shiny_charm_total_rolls(2)
	_assert(rolls_base_0 == 1 and rolls_base_2 == 3, "Without Charm: total_rolls(0)=1, total_rolls(2)=3")

	seed(20261219)
	var hits_no_charm := 0
	for _i in range(4096):
		if GameState.roll_shiny_odds(0, true, 128):
			hits_no_charm += 1

	GameState.grant_shiny_charm(false)
	var rolls_charm_0: int = GameState.get_shiny_charm_total_rolls(0)
	var rolls_charm_2: int = GameState.get_shiny_charm_total_rolls(2)
	_assert(rolls_charm_0 == 3 and rolls_charm_2 == 5, "With Charm: total_rolls(0)=3, total_rolls(2)=5")

	seed(20261219)
	var hits_with_charm := 0
	for _i in range(4096):
		if GameState.roll_shiny_odds(0, true, 128):
			hits_with_charm += 1
	_assert(
		hits_with_charm > hits_no_charm * 2,
		"Shiny Charm roughly triples roll hits (no_charm=%d, with_charm=%d over 4096 @ 1/128)" % [hits_no_charm, hits_with_charm]
	)
	_assert(
		(not GameState.roll_shiny_odds(0, false, 1)) and (not GameState.roll_is_shiny(1, false, false, "kindlony", 0, false)) and GameState.roll_shiny_odds(0, true, 1),
		"allow_shiny=false strictly blocks shinies while allow_shiny=true rolls cleanly"
	)

	print("----------------------------------------------------------------------")
	print("VERIFY 102 COMPLETE — %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _collect_descendants(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	for c in root.get_children():
		out.append(c)
		out.append_array(_collect_descendants(c))
	return out
