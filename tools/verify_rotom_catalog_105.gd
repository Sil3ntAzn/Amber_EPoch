extends Node

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	await get_tree().process_frame
	print("=== VERIFY 105: SPARKCRAG ROTOM CATALOG ===")

	_test_signature_moves_registered()
	await _test_rotom_catalog_in_guildhall()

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


func _test_signature_moves_registered() -> void:
	var expected := {
		"overheat": "Fire",
		"hydro_pump": "Water",
		"blizzard": "Ice",
		"air_slash": "Flying",
		"leaf_storm": "Grass",
	}
	var all_ok := true
	for mid in expected.keys():
		var mv := MoveDatabase.get_move(mid)
		if mv == null or mv.element_type != str(expected[mid]):
			all_ok = false
			push_error("Move mismatch for %s" % mid)
	_assert_ok(all_ok, "All 5 Rotom form signature moves registered in MoveDatabase")


func _test_rotom_catalog_in_guildhall() -> void:
	var gh_ps := ResourceLoader.load("res://scenes/interiors/SparkcragGuildhall.tscn") as PackedScene
	var gh := gh_ps.instantiate() as SparkcragGuildhall
	add_child(gh)
	await get_tree().process_frame

	var catalog := gh.rotom_catalog
	_assert_ok(
		is_instance_valid(catalog)
		and catalog.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and catalog.position == catalog.position.round(),
		"SparkcragGuildhall mounts integer-snapped, nearest-neighbor RotomCatalog"
	)

	# 1. Without a Rotom in party -> refuses cleanly
	GameState.party = [GameState.create_creature("kindlony", 30)]
	_assert_ok(not catalog.interact(), "RotomCatalog refuses cleanly when no Rotom is in party")

	# 2. Add Base Rotom and cycle through all 5 appliance forms + revert to Base
	var rotom := GameState.create_creature("rotom", 50)
	rotom["moves"] = ["thunderbolt", "volt_switch", "shadow_ball"]
	GameState.party = [rotom]
	var base_def := int(GameState.party[0].get("def", 0))

	_assert_ok(catalog.interact(), "RotomCatalog opens cleanly with Base Rotom in party")

	var emitted_forms: Array[String] = []
	catalog.rotom_form_changed.connect(func(_idx: int, form_id: String) -> void: emitted_forms.append(form_id))

	var sequence := [
		["rotom_heat", "Fire", "overheat"],
		["rotom_wash", "Water", "hydro_pump"],
		["rotom_frost", "Ice", "blizzard"],
		["rotom_fan", "Flying", "air_slash"],
		["rotom_mow", "Grass", "leaf_storm"],
	]
	var all_forms_ok := true
	for step in sequence:
		var fid: String = step[0]
		var sec_type: String = step[1]
		var sig_move: String = step[2]
		catalog._active_party_idx = 0
		catalog._apply_rotom_form(fid)
		var cur: Dictionary = GameState.party[0]
		var types_arr: Array = cur.get("types", []) as Array
		var moves_arr: Array = cur.get("moves", []) as Array
		var form_move_count := 0
		for m in moves_arr:
			if str(m) in RotomCatalog.ALL_FORM_MOVES:
				form_move_count += 1
		var ok := (
			str(cur.get("species_id", "")) == fid
			and types_arr.size() == 2
			and str(types_arr[0]) == "Electric"
			and str(types_arr[1]) == sec_type
			and moves_arr.has(sig_move)
			and form_move_count == 1
			and int(cur.get("def", 0)) > base_def
		)
		if not ok:
			all_forms_ok = false
			push_error("Form swap failed for %s: types=%s moves=%s def=%d (base=%d)" % [fid, str(types_arr), str(moves_arr), int(cur.get("def", 0)), base_def])
	_assert_ok(all_forms_ok, "All 5 Rotom appliance forms update species, types, live stats, and swap signature moves cleanly")

	# 3. Revert back to Base Rotom -> removes form move & restores Electric/Ghost
	catalog._active_party_idx = 0
	catalog._apply_rotom_form("rotom")
	var reverted: Dictionary = GameState.party[0]
	var rev_moves: Array = reverted.get("moves", []) as Array
	var any_form_mv := false
	for m in rev_moves:
		if str(m) in RotomCatalog.ALL_FORM_MOVES:
			any_form_mv = true
	_assert_ok(
		str(reverted.get("species_id", "")) == "rotom"
		and (reverted.get("types", []) as Array) == ["Electric", "Ghost"]
		and not any_form_mv
		and emitted_forms.size() == 6,
		"Reverting to Base Rotom restores Electric/Ghost, removes form move, and emitted all 6 signals"
	)

	gh.queue_free()
	await get_tree().process_frame
