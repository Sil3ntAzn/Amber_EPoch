extends Node

## Automated Zero-Bypass Verification Suite (v1.5.1):
## Proves that human players CANNOT sneak around Rivals, Professor Von Valencius,
## Overworld Trainers, or Syndicate Bosses by hugging map edges or sprinting past!

var _passed: int = 0
var _failed: int = 0


func _assert_ok(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		var msg := "[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""]
		print(msg)
		push_error(msg)


func _wait_phys(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().physics_frame


func _ready() -> void:
	print("=== AMBER EPOCH v1.5.1 VERIFICATION: BEGINNER TRAINERS, RIVALS & INTERCEPTS ===")
	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var r1_ps := load("res://scenes/overworld/route_1.tscn") as PackedScene
	var sc_ps := load("res://scenes/overworld/sparkcrag_city.tscn") as PackedScene
	var cf_ps := load("res://scenes/overworld/caldera_flats.tscn") as PackedScene
	var sh_ps := load("res://scenes/overworld/stormcrest_highlands.tscn") as PackedScene

	# ------------------------------------------------------------------
	# 1. BASALT HAVEN: Rival Vex Morning Greeting (west / north / east porch attempts)
	# ------------------------------------------------------------------
	for attempt in [
		{ "label": "Morning Greeting catches player walking WEST from porch", "pos": Vector2(116.0, 412.0) },
		{ "label": "Morning Greeting catches player walking NORTH from porch", "pos": Vector2(176.0, 392.0) },
		{ "label": "Morning Greeting catches player walking EAST from porch", "pos": Vector2(260.0, 412.0) },
	]:
		GameState.reset_new_game(false)
		GameState.set_flag(StoryFlags.ACT1_MOM_GEAR_GIVEN, true, false)
		var bh := bh_ps.instantiate() as OverworldZone2D
		add_child(bh)
		await _wait_phys(4)
		var greet := bh.ysort_entities.get_node_or_null("RivalVexMorningGreeting") as RivalVexOverworldEncounter
		var fired := [false]
		greet.encounter_started.connect(func(_m: String) -> void: fired[0] = true)
		bh.player.global_position = attempt["pos"] as Vector2
		bh.player.set_movement_locked(false)
		await _wait_phys(5)
		_assert_ok(fired[0], str(attempt["label"]), "pos=%s" % str(attempt["pos"]))
		bh.queue_free()
		await _wait_phys(2)

	# ------------------------------------------------------------------
	# 2. BASALT HAVEN: Prof. Von Valencius Route 1 Intercept (far-west & far-east flanks)
	# ------------------------------------------------------------------
	for attempt in [
		{ "label": "Route 1 rescue opening lets player pass the WEST edge of town", "pos": Vector2(96.0, 96.0) },
		{ "label": "Route 1 rescue opening lets player pass the EAST edge of town", "pos": Vector2(264.0, 96.0) },
	]:
		GameState.reset_new_game(false)
		GameState.set_flag(StoryFlags.ACT1_VEX_TOWN_GREETING_DONE, true, false)
		var bh := bh_ps.instantiate() as OverworldZone2D
		add_child(bh)
		await _wait_phys(4)
		var gate := bh.warps_root.get_node_or_null("Route1InterceptGate") as Route1ProfessorIntercept
		gate.auto_advance_for_qa = true
		gate.perform_scene_change = false
		var fired := [false]
		gate.intercept_started.connect(func() -> void: fired[0] = true)
		bh.player.global_position = attempt["pos"] as Vector2
		bh.player.set_movement_locked(false)
		await _wait_phys(5)
		_assert_ok(not gate.is_gate_active() and not fired[0] and not bh.player.movement_locked, str(attempt["label"]), "pos=%s" % str(attempt["pos"]))
		bh.queue_free()
		await _wait_phys(2)

	# ------------------------------------------------------------------
	# 3. BASALT HAVEN: Rival Vex Departure Battle (west flank & behind-Lab loop!)
	# ------------------------------------------------------------------
	for attempt in [
		{ "label": "Basalt Departure Rival Vex stops player hugging WEST side", "pos": Vector2(88.0, 212.0) },
		{ "label": "Basalt Departure Rival Vex stops player looping north-east behind Lab", "pos": Vector2(280.0, 140.0) },
	]:
		GameState.reset_new_game(false)
		GameState.set_flag(StoryFlags.ACT1_VEX_TOWN_GREETING_DONE, true, false)
		GameState.player_starter_id = "kindlony"
		GameState.party = [GameState.create_starter_instance("kindlony", 5)]
		GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
		var bh := bh_ps.instantiate() as OverworldZone2D
		add_child(bh)
		await _wait_phys(4)
		var dep := bh.ysort_entities.get_node_or_null("StoryNPC_VexBasaltHaven") as RivalVexOverworldEncounter
		dep.auto_launch_battle = false
		_assert_ok(not dep.is_walkup_trigger_active(), "Vex waits for the Professor rescue")
		GameState.set_flag(StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE, true, false)
		_assert_ok(dep.is_walkup_trigger_active(), "Rescue enables departure encounter if no lab duel")
		var fired := [false]
		dep.encounter_started.connect(func(_m: String) -> void: fired[0] = true)
		bh.player.global_position = attempt["pos"] as Vector2
		bh.player.set_movement_locked(false)
		await _wait_phys(5)
		_assert_ok(fired[0], str(attempt["label"]), "pos=%s" % str(attempt["pos"]))
		bh.queue_free()
		await _wait_phys(2)

	# ------------------------------------------------------------------
	# 4. ROUTE 1: OverworldTrainer Sight Corridors (Kian, Mira, Shoulder Brush, Defeated)
	# ------------------------------------------------------------------
	GameState.reset_new_game(false)
	GameState.player_starter_id = "kindlony"
	GameState.party = [GameState.create_starter_instance("kindlony", 6)]
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	var r1 := r1_ps.instantiate() as OverworldZone2D
	add_child(r1)
	await _wait_phys(4)

	var kian := r1.ysort_entities.get_node_or_null("Route1ScoutKian") as OverworldTrainer
	var mira := r1.ysort_entities.get_node_or_null("Route1RangerMira") as OverworldTrainer
	kian.auto_launch_battle = false
	mira.auto_launch_battle = false

	var kian_spotted := [false]
	kian.sight_triggered.connect(func(_p: OverworldPlayer) -> void: kian_spotted[0] = true)
	var mira_spotted := [false]
	mira.sight_triggered.connect(func(_p: OverworldPlayer) -> void: mira_spotted[0] = true)
	r1.player.global_position = Vector2(352, 416)
	r1.player.set_movement_locked(false)
	_assert_ok(not kian.can_spot_player(r1.player), "No trainer ambush during the rescue")
	r1.player.global_position = Vector2(384,360)
	GameState.set_flag(StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE, true, false)
	await _wait_phys(3)
	for pair in [[kian, kian_spotted, 384], [mira, mira_spotted, 356]]:
		var trainer := pair[0] as OverworldTrainer
		var spotted: Array = pair[1]
		spotted[0] = false
		r1.player.global_position = Vector2(pair[2], trainer.global_position.y + 8)
		r1.player.set_movement_locked(false)
		await _wait_phys(5)
		_assert_ok(not spotted[0] and not trainer.can_spot_player(r1.player), trainer.display_name + " leaves the outer lane open")
		r1.player.global_position = trainer.global_position + trainer.facing_dir * 44
		r1.player.set_movement_locked(false)
		await _wait_phys(5)
		_assert_ok(spotted[0], trainer.display_name + " challenges in the near lane")
		GameState.mark_trainer_defeated(trainer.trainer_id, false)
		await _wait_phys(5)

	# Defeated trainer must NOT stop player
	GameState.mark_trainer_defeated("trainer_r1_kian")
	kian_spotted[0] = false
	r1.player.global_position = Vector2(340.0, 416.0)
	r1.player.set_movement_locked(false)
	await _wait_phys(5)
	_assert_ok(not kian_spotted[0], "Defeated trainer Scout Kian does NOT re-trigger sightline")

	# ------------------------------------------------------------------
	# 5. ROUTE 1: Rival Vex Northern Exit (FAR WEST & FAR EAST cliff edge bypass attempts!)
	# ------------------------------------------------------------------
	for attempt in [
		{ "label": "Route 1 Rival Vex stops player hugging FAR WEST edge (x=64)", "pos": Vector2(64.0, 144.0) },
		{ "label": "Route 1 Rival Vex stops player hugging FAR EAST edge (x=700)", "pos": Vector2(700.0, 144.0) },
	]:
		var r1v := r1_ps.instantiate() as OverworldZone2D
		add_child(r1v)
		await _wait_phys(4)
		var vex_r1 := r1v.ysort_entities.get_node_or_null("Route1RivalVexEncounter") as Route1RivalVexEncounter
		vex_r1.auto_launch_battle = false
		var fired := [false]
		vex_r1.encounter_started.connect(func() -> void: fired[0] = true)
		r1v.player.global_position = attempt["pos"] as Vector2
		r1v.player.set_movement_locked(false)
		await _wait_phys(5)
		_assert_ok(fired[0], str(attempt["label"]), "pos=%s" % str(attempt["pos"]))
		r1v.queue_free()
		await _wait_phys(2)

	r1.queue_free()
	await _wait_phys(2)

	# ------------------------------------------------------------------
	# 6. SPARKCRAG CITY: Rival Vex Rematch (East Caldera exit & North Ashcradle exit attempts!)
	# ------------------------------------------------------------------
	for attempt in [
		{ "label": "Sparkcrag Rival Vex stops player heading EAST to Caldera Flats", "pos": Vector2(580.0, 288.0) },
		{ "label": "Sparkcrag Rival Vex stops player heading NORTH to Ashcradle", "pos": Vector2(400.0, 80.0) },
		{ "label": "Sparkcrag Rival Vex stops player crossing Grand Boulevard Plaza", "pos": Vector2(400.0, 332.0) },
	]:
		GameState.reset_new_game(false)
		GameState.player_starter_id = "kindlony"
		GameState.party = [GameState.create_starter_instance("kindlony", 14)]
		GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
		GameState.cleared_apex_trials.append("trial_01_taro")
		var sc := sc_ps.instantiate() as OverworldZone2D
		add_child(sc)
		await _wait_phys(4)
		var vex_sc := sc.ysort_entities.get_node_or_null("StoryNPC_VexSparkcrag") as RivalVexOverworldEncounter
		vex_sc.auto_launch_battle = false
		var fired := [false]
		vex_sc.encounter_started.connect(func(_m: String) -> void: fired[0] = true)
		sc.player.global_position = attempt["pos"] as Vector2
		sc.player.set_movement_locked(false)
		await _wait_phys(5)
		_assert_ok(fired[0], str(attempt["label"]), "pos=%s" % str(attempt["pos"]))
		sc.queue_free()
		await _wait_phys(2)

	# ------------------------------------------------------------------
	# 7. SYNDICATE BOSS CORRIDORS: Caldera Flats (Admin Korr) & Stormcrest (Director Vespera)
	# ------------------------------------------------------------------
	GameState.reset_new_game(false)
	GameState.player_starter_id = "kindlony"
	GameState.party = [GameState.create_starter_instance("kindlony", 25)]
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag(StoryFlags.DEFEATED_VEX_R1, true, false)
	GameState.set_flag(StoryFlags.REACHED_SYNDICATE_ZONE, true, false)
	GameState.cleared_apex_trials.append("trial_01_taro")
	var cf := cf_ps.instantiate() as OverworldZone2D
	add_child(cf)
	await _wait_phys(4)
	var korr := cf.ysort_entities.get_node_or_null("Act1AdminKorrBattle") as SyndicateEventTrigger
	korr.auto_launch_battle = false
	var korr_fired := [false]
	korr.event_started.connect(func(_f: String) -> void: korr_fired[0] = true)
	# 90px west of Korr's center (old 48px box missed this completely!)
	cf.player.global_position = Vector2(470.0, 176.0)
	cf.player.set_movement_locked(false)
	await _wait_phys(5)
	_assert_ok(korr_fired[0], "Caldera Flats Admin Korr stops player approaching wide flank (90px off-center)")
	cf.queue_free()
	await _wait_phys(2)

	for i in range(2, 7):
		GameState.cleared_apex_trials.append("trial_0%d" % i)
	var sh := sh_ps.instantiate() as OverworldZone2D
	add_child(sh)
	await _wait_phys(4)
	var breach := sh.ysort_entities.get_node_or_null("Act3SpireBreachTrigger") as SyndicateEventTrigger
	breach.auto_launch_battle = false
	var breach_fired := [false]
	breach.event_started.connect(func(_f: String) -> void: breach_fired[0] = true)
	# Far western flank of Stormcrest Highlands (x=96 — old 48px box missed this completely!)
	sh.player.global_position = Vector2(96.0, 368.0)
	sh.player.set_movement_locked(false)
	await _wait_phys(5)
	_assert_ok(breach_fired[0], "Stormcrest Highlands Act 3 Breach stops player hugging far west edge (x=96)")
	sh.queue_free()
	await _wait_phys(2)

	print("----------------------------------------------------------------------")
	print("STORY AND SIGHTLINE VERIFICATION: %d passed | %d failed" % [_passed, _failed])
	print("RESULT: %s" % ("PASSED" if _failed == 0 else "FAILED"))
	get_tree().quit(0 if _failed == 0 else 1)
