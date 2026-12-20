extends Node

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
	await _run_tests()


func _run_tests() -> void:
	var counts := {"passed": 0, "failed": 0}

	var chk := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			counts["passed"] = int(counts["passed"]) + 1
			print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
		else:
			counts["failed"] = int(counts["failed"]) + 1
			printerr("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])

	var bv: Dictionary = BootValidator.run_validation(false)
	chk.call(bool(bv.get("passed", false)), "BootValidator 0 errors", "checks=%d" % int(bv.get("checks_run", 0)))

	# 1. Before Act 2 Ash Squall, on_zone_entered should NOT move Fulguiraptor or spawn encounter
	GameState.reset_for_new_game(false)
	GameState.party.append(GameState.create_creature("kindlony", 50))
	GameState.roaming_fulguiraptor_zone = "route_7"
	GameState.set_flag("act2_ash_squall_triggered", false, false)
	var enc_locked: Dictionary = GameState.on_zone_entered("route_3")
	chk.call(enc_locked.is_empty() and GameState.roaming_fulguiraptor_zone == "route_7", "Gated behind act2_ash_squall_triggered")

	# 2. After Act 2 Ash Squall, entering a different zone advances Fulguiraptor & emits roamer_moved
	GameState.set_flag("act2_ash_squall_triggered", true, false)
	var moved_to := {"z": ""}
	GameState.roamer_moved.connect(func(nz: String) -> void: moved_to["z"] = nz, CONNECT_ONE_SHOT)
	GameState.on_zone_entered("route_2")
	chk.call(GameState.roaming_fulguiraptor_zone != "route_7" and moved_to["z"] == GameState.roaming_fulguiraptor_zone, "on_zone_entered advances Fulguiraptor & emits roamer_moved", "new=%s" % GameState.roaming_fulguiraptor_zone)

	# 3. Walking into Fulguiraptor's active zone checks encounter BEFORE moving it
	var target_r: String = GameState.roaming_fulguiraptor_zone
	GameState.set_roaming_fulguiraptor_hp_ratio(0.42)
	GameState.on_zone_entered(target_r)
	chk.call(GameState.roaming_fulguiraptor_zone == target_r, "Entering Fulguiraptor's route holds its route instead of fleeing before roll")

	# 4. check_roaming_fulguiraptor_encounter returns level 50, is_roamer=true, persisted hp_ratio, is_shiny bool
	var enc: Dictionary = GameState.check_roaming_fulguiraptor_encounter(true)
	chk.call(
		str(enc.get("species_id", "")) == "fulguiraptor"
		and int(enc.get("level", 0)) == 50
		and bool(enc.get("is_roamer", false))
		and is_equal_approx(float(enc.get("hp_ratio", 0.0)), 0.42)
		and enc.has("is_shiny"),
		"check_roaming_fulguiraptor_encounter returns valid Lv.50 roamer dict with persisted hp_ratio",
		str(enc)
	)

	# 5. ZoneManager.start_battle(roamer_encounter) launches BattleArena directly with Fulguiraptor & persisted HP!
	ZoneManager.start_battle(enc, null)
	# Wait for BattleArena scene load
	var waited := 0.0
	while waited < 5.0 and not (get_tree().current_scene is ArenaBattleScene):
		await get_tree().process_frame
		waited += 0.02
	var arena := get_tree().current_scene as ArenaBattleScene
	chk.call(arena != null, "ZoneManager.start_battle launched ArenaBattleScene directly")
	if arena != null:
		await get_tree().process_frame
		var eb := arena.enemy_battler
		var got_ratio := float(eb.hp) / float(maxi(1, eb.max_hp)) if eb != null else -1.0
		chk.call(
			arena.is_roamer_battle
			and eb != null
			and eb.species_id == "fulguiraptor"
			and eb.level == 50
			and absf(got_ratio - 0.42) <= 0.03,
			"ArenaBattleScene loaded Roaming Fulguiraptor Lv.50 with persisted HP ratio",
			"roamer=%s sp=%s lv=%d hp=%d/%d (%.2f)" % [str(arena.is_roamer_battle), eb.species_id if eb else "", eb.level if eb else 0, eb.hp if eb else 0, eb.max_hp if eb else 0, got_ratio]
		)

	# 6. Save & reload persistence of all 3 roaming_fulguiraptor_* fields
	var tmp_save := "user://verify_roamer_101_save.json"
	GameState.roaming_fulguiraptor_zone = "route_9"
	GameState.roaming_fulguiraptor_caught = false
	GameState.roaming_fulguiraptor_hp_ratio = 0.37
	var saved_ok: bool = GameState.save_game(tmp_save)
	GameState.reset_for_new_game(false)
	var loaded_ok: bool = GameState.load_game(tmp_save)
	chk.call(
		saved_ok and loaded_ok
		and GameState.roaming_fulguiraptor_zone == "route_9"
		and not GameState.roaming_fulguiraptor_caught
		and is_equal_approx(GameState.roaming_fulguiraptor_hp_ratio, 0.37),
		"Save/load persists roaming_fulguiraptor_zone, caught, and hp_ratio",
		"zone=%s hp_ratio=%.2f" % [GameState.roaming_fulguiraptor_zone, GameState.roaming_fulguiraptor_hp_ratio]
	)
	if FileAccess.file_exists(tmp_save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_save))

	print("ROAMING FULGUIRAPTOR VERIFICATION: %d PASSED, %d FAILED" % [int(counts["passed"]), int(counts["failed"])])
	get_tree().quit(0 if int(counts["failed"]) == 0 else 1)
