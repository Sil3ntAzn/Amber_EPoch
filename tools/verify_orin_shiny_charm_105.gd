extends Node2D

const MUSEUM_SCENE_PATH := "res://scenes/pois/KindleMuseum.tscn"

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
	print("=== VERIFY 105: ARCHIVIST BASIL SHINY CHARM CEREMONY (KINDLE MUSEUM) ===")

	# 1. BootValidator
	_assert(BootValidator.run_all_checks(), "BootValidator.run_all_checks() passed with 0 errors")

	# 2. PaleodexDB total species count
	var total_dex: int = PaleodexDB.get_total_species_count()
	_assert(
		total_dex > 0 and total_dex == GameState.PALEODEX_CATALOG.size(),
		"PaleodexDB.get_total_species_count() returns %d matching GameState.PALEODEX_CATALOG" % total_dex
	)

	# 3. Load KindleMuseum.tscn
	var mus_ps: PackedScene = ResourceLoader.load(MUSEUM_SCENE_PATH) as PackedScene
	_assert(mus_ps != null, "Loaded KindleMuseum.tscn")
	if mus_ps == null:
		get_tree().quit(1)
		return

	var mus := mus_ps.instantiate() as KindleMuseum
	add_child(mus)
	await get_tree().process_frame
	await get_tree().process_frame

	# 4. Path A: Full Paleodex -> Archivist Orin DialogueUI.play_lines ceremony
	GameState.reset_for_new_game()
	for spec in GameState.PALEODEX_CATALOG:
		GameState.mark_species_caught(str(spec["id"]), false, false)

	_assert(
		not GameState.has_shiny_charm() and GameState.can_unlock_shiny_charm(total_dex),
		"Full Paleodex (%d/%d) marks Shiny Charm ready without bypassing Archivist Basil" % [PaleodexDB.get_caught_species_count(), total_dex]
	)

	var sig_a := { "count": 0 }
	var on_orin_award := func() -> void:
		sig_a["count"] = int(sig_a["count"]) + 1
	mus.antiquarian_npc.shiny_charm_awarded_by_orin.connect(on_orin_award)

	var cer_res: Dictionary = await mus.try_award_orin_shiny_charm(0.05, true)
	await get_tree().process_frame
	var lines: Array = cer_res.get("lines", []) as Array
	var exact_lines_ok := (
		lines.size() == 2
		and str((lines[0] as Dictionary).get("speaker", "")) == "ARCHIVIST BASIL"
		and str((lines[0] as Dictionary).get("text", "")).contains("Museum Council authorized one final relic")
		and str((lines[1] as Dictionary).get("text", "")).contains("Take this Shiny Charm—its amber prism draws out the rarest colorations across every era.")
	)
	_assert(
		bool(cer_res.get("ok", false))
		and bool(cer_res.get("awarded", false))
		and exact_lines_ok
		and int(sig_a["count"]) == 1
		and GameState.has_shiny_charm()
		and int(GameState.bag.get("shiny_charm", 0)) >= 1,
		"Archivist Basil plays exact 2-line Museum Council ceremony via DialogueUI.play_lines and grants Shiny Charm"
	)

	var dup_res: Dictionary = await mus.try_award_orin_shiny_charm(0.05, false)
	_assert(
		not bool(dup_res.get("awarded", true)) and int(sig_a["count"]) == 1,
		"Second ceremony check cleanly no-ops once Shiny Charm is owned"
	)

	# 5. Path B: Kindle Museum Mastery (10 Accord Seals + 2 Post-Game Side Arcs) -> Interactive [E] step-through
	GameState.reset_for_new_game()
	for b_id in GameState.TRIPLE_BOSS_RECORD_ORDER:
		GameState.record_triple_boss_clear(b_id, 40.0, ["kindlony"], false)
	GameState.side_story_progress["fractured_sky"] = 4
	GameState.side_story_progress["echoes_of_the_accord"] = 4

	_assert(
		not GameState.has_shiny_charm() and GameState.can_unlock_shiny_charm(total_dex),
		"Path B (10 Accord Seals + both post-game side arcs) unlocks Basil's Shiny Charm ceremony"
	)

	var ui0: RelicAntiquarianUI = mus.interact_archivist_orin(false)
	await get_tree().process_frame
	_assert(
		ui0 == null and mus.antiquarian_npc.is_waiting_greeting() and not GameState.has_shiny_charm(),
		"Talking to Archivist Basil opens Line 1 of carved-bronze Shiny Charm ceremony"
	)

	var ui1: RelicAntiquarianUI = mus.antiquarian_npc.confirm_greeting_and_open_shop()
	await get_tree().process_frame
	_assert(
		ui1 == null and mus.antiquarian_npc.is_waiting_greeting() and not GameState.has_shiny_charm(),
		"1st confirm advances to Line 2 ('Take this Shiny Charm—its amber prism...')"
	)

	var ui2: RelicAntiquarianUI = mus.antiquarian_npc.confirm_greeting_and_open_shop()
	await get_tree().process_frame
	_assert(
		is_instance_valid(ui2)
		and GameState.has_shiny_charm()
		and int(sig_a["count"]) == 2
		and int(GameState.bag.get("shiny_charm", 0)) >= 1,
		"2nd confirm grants Shiny Charm, emits signal, and transitions cleanly into RelicAntiquarianUI"
	)

	if is_instance_valid(ui2):
		ui2.close_shop()
		await get_tree().process_frame
	_assert(not mus.is_input_locked(), "Closing RelicAntiquarianUI cleanly unlocks movement")

	mus.antiquarian_npc.shiny_charm_awarded_by_orin.disconnect(on_orin_award)
	mus.queue_free()
	await get_tree().process_frame

	print("----------------------------------------------------------------------")
	print("VERIFY 105 COMPLETE — %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
