extends Node

## Verification Suite for Save-File Destined Shiny Legendary System
## (res://tools/verify_destined_shiny_legendary.gd / .tscn)

const TEMP_SAVE := "user://verify_destined_shiny_save.json"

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
	print("=== AMBER EPOCH: DESTINED SHINY LEGENDARY VERIFICATION ===")

	# 1. Pool integrity: 9 requested + all 16 Original/Fossil Legendaries (24 unique)
	var pool: Array[String] = GameState.LEGENDARY_SHINY_POOL
	var required: Array[String] = [
		"groudon", "rayquaza", "jirachi", "arceus",
		"fulguiraptor", "shadow_lugia", "apex_shadow_ho_oh",
		"primal_dialga", "eternatus",
		"ignition_fossil", "conduit_fossil", "extinction_fossil",
		"pyrotitan", "zephyrodon", "kretaclaw", "glaciopleur",
		"mireloth", "sylvasaur", "bronzolith", "aetherwing",
		"ochregeist", "ambrix", "chicxulux", "accordia",
	]
	var missing: Array[String] = []
	for sid in required:
		if not pool.has(sid):
			missing.append(sid)
	_assert_ok(
		pool.size() == 24 and missing.is_empty(),
		"LEGENDARY_SHINY_POOL contains all 24 iconic + 16 Original/Fossil Legendaries",
		"size=%d missing=%s" % [pool.size(), str(missing)]
	)

	# 2. Deterministic per-save pick & flag persistence
	GameState.reset_for_new_game(false)
	var first_pick := GameState.get_destined_shiny_legendary()
	var second_pick := GameState.get_destined_shiny_legendary()
	_assert_ok(
		not first_pick.is_empty() and pool.has(first_pick) and first_pick == second_pick and str(GameState.get_flag("destined_shiny_legendary", "")) == first_pick,
		"get_destined_shiny_legendary() rolls once from pool and sticks in story_flags",
		"chosen=%s" % first_pick
	)

	# 3. 100% shiny guarantee for destined legendary (including shadow_ho_oh <-> apex_shadow_ho_oh alias)
	var all_true := true
	for _i in range(20):
		if not GameState.roll_legendary_shiny(first_pick):
			all_true = false
	_assert_ok(all_true, "roll_legendary_shiny(destined) returns true 20/20 times")

	GameState.set_flag("destined_shiny_legendary", "apex_shadow_ho_oh")
	_assert_ok(
		GameState.roll_legendary_shiny("shadow_ho_oh") and GameState.roll_legendary_shiny("apex_shadow_ho_oh"),
		"shadow_ho_oh <-> apex_shadow_ho_oh alias guarantees shiny on either ID"
	)

	# 4. Save / Load round-trip persistence
	GameState.set_flag("destined_shiny_legendary", "rayquaza")
	GameState.save_game(TEMP_SAVE)
	GameState.reset_for_new_game(false)
	var loaded_ok := GameState.load_game(TEMP_SAVE)
	var after_load := GameState.get_destined_shiny_legendary()
	if FileAccess.file_exists(TEMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_SAVE))
	_assert_ok(
		loaded_ok and after_load == "rayquaza",
		"destined_shiny_legendary persists cleanly across save/load round-trip",
		"after_load=%s" % after_load
	)

	# 5. ArenaBattleScene live encounter guarantee + shiny_locked guard
	GameState.reset_for_new_game(false)
	GameState.set_flag("destined_shiny_legendary", "groudon")
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("kindlony", 50))
	GameState.pending_battle_context = {
		"mode": "wild",
		"is_legendary": true,
		"species_id": "groudon",
		"level": 70,
		"habitat_id": "volcanic_caldera",
		"arena_theme": "volcanic_caldera",
	}
	var battle_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := battle_ps.instantiate()
	add_child(arena)
	await get_tree().process_frame
	await get_tree().process_frame
	var eb: ArenaBattler = arena.get("enemy_battler") as ArenaBattler
	var locked_check: bool = arena.call("_resolve_encounter_shininess", { "species_id": "groudon", "shiny_locked": true }, {})
	_assert_ok(
		eb != null and eb.species_id == "groudon" and eb.is_shiny and not locked_check,
		"ArenaBattleScene guarantees Shiny Groudon when destined, while still honoring shiny_locked=true",
		"sp=%s is_shiny=%s locked=%s" % [eb.species_id if eb != null else "null", str(eb.is_shiny) if eb != null else "null", str(locked_check)]
	)
	arena.queue_free()
	await get_tree().process_frame

	print("----------------------------------------------------------------------")
	print("DESTINED SHINY SUMMARY: %d passed | %d failed" % [_passed, _failed])
	print("RESULT: %s" % ("PASSED" if _failed == 0 else "FAILED"))
	get_tree().quit(0 if _failed == 0 else 1)
