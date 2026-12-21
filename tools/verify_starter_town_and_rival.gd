extends Node

## End-to-End Verification & GPU Visual Capture Suite for:
##  1. Classic Pokémon Starting Town Overhaul (Basalt Haven: 0 Med-Bay/Berry Stall/Smithy/Ferry/Kiosk, 7 Cozy Houses + Lab)
##  2. Relocated Facilities (Ochrebasin Berry Stall + Apricorn Smithy + Chonk; Tideglass Boatman; Sparkcrag Commuter)
##  3. Classic Walk-Up Rival Vex Encounters (Basalt Morning Greeting, Basalt Departure Battle, Sparkcrag Rematch, Route 1)

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check"

var _passed: int = 0
var _failed: int = 0


func _assert_ok(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		push_error("[FAIL] %s" % label)
		print("[FAIL] %s" % label)


func _save_shot(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var path := "%s/%s" % [OUT_DIR, filename]
		img.save_png(path)
		print("[SHOT] Saved %s (%dx%d)" % [path, img.get_width(), img.get_height()])


func _wait_frames(n: int = 6) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _check_zero_building_overlaps(zone: OverworldZone2D) -> int:
	var rects: Array[Rect2] = []
	var names: Array[String] = []
	for ch in zone.ysort_entities.get_children():
		if ch is OverworldBuilding:
			var b := ch as OverworldBuilding
			var fw := maxf(32.0, b.footprint_size.x)
			var fh := maxf(24.0, b.footprint_size.y)
			rects.append(Rect2(b.position.x - fw * 0.5, b.position.y - fh, fw, fh))
			names.append(b.name)
	var overlaps := 0
	for i in range(rects.size()):
		for j in range(i + 1, rects.size()):
			if rects[i].intersects(rects[j]):
				print("  [OVERLAP] %s (%s) <-> %s (%s)" % [names[i], str(rects[i]), names[j], str(rects[j])])
				overlaps += 1
	return overlaps


func _ready() -> void:
	print("=== VERIFY STARTER TOWN OVERHAUL & WALK-UP RIVAL VEX ENCOUNTERS ===")
	GameState.reset_new_game(false)
	GameState.set_flag(StoryFlags.ACT1_MOM_GEAR_GIVEN, true, false)

	# ------------------------------------------------------------------
	# 1. BASALT HAVEN: Classic Cozy Starter Town Audit + Morning Greeting
	# ------------------------------------------------------------------
	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := bh_ps.instantiate() as OverworldZone2D
	add_child(bh)
	await _wait_frames(8)

	var ysort := bh.ysort_entities
	_assert_ok(ysort.get_node_or_null("BasaltMedBay") == null, "Basalt Haven has NO Med-Bay (Pokemon Center removed)")
	_assert_ok(ysort.get_node_or_null("BotanistBerryStall") == null, "Basalt Haven has NO Berry Stall (moved to Ochrebasin)")
	_assert_ok(ysort.get_node_or_null("BasaltApricornSmithy") == null, "Basalt Haven has NO Apricorn Smithy (moved to Ochrebasin)")
	_assert_ok(ysort.get_node_or_null("BasaltFerryDock") == null, "Basalt Haven has NO commercial Ferry Dock")
	_assert_ok(ysort.get_node_or_null("BasaltAmberBoxKiosk") == null, "Basalt Haven has NO outdoor AmberBox Kiosk")

	var bldg_count := 0
	var house_count := 0
	for ch in ysort.get_children():
		if ch is OverworldBuilding:
			var b := ch as OverworldBuilding
			bldg_count += 1
			if b.building_preset != "paleo_lab":
				house_count += 1
	_assert_ok(bldg_count == 8 and house_count == 7, "Basalt Haven has Prof. Lab + 7 cozy houses (%d buildings, %d houses)" % [bldg_count, house_count])
	_assert_ok(_check_zero_building_overlaps(bh) == 0, "Basalt Haven has ZERO overlapping building footprints")

	# Shot 1: Basalt Haven central/south-west houses (Player's House, Baker Bramble's House, Lab)
	if is_instance_valid(bh.player):
		bh.player.global_position = Vector2(276.0, 356.0)
	await _wait_frames(8)
	await _save_shot("starter_01_basalt_haven_overview.png")

	# Shot 2: Basalt Haven east residential cottages (Elder Marlo's House, Cove-View Cottage, Cartographer's Cottage, Vex's House)
	if is_instance_valid(bh.player):
		bh.player.global_position = Vector2(544.0, 296.0)
	await _wait_frames(8)
	await _save_shot("starter_02_basalt_haven_east_cottages.png")

	# Verify Rival Vex Morning Greeting (Pre-Starter) — ZERO duplicate Vexes!
	var r_greet := ysort.get_node_or_null("RivalVexMorningGreeting") as RivalVexOverworldEncounter
	var r_depart := ysort.get_node_or_null("StoryNPC_VexBasaltHaven") as RivalVexOverworldEncounter
	_assert_ok(r_greet != null and r_depart != null, "Basalt Haven mounts both RivalVexMorningGreeting & StoryNPC_VexBasaltHaven")
	_assert_ok(r_greet.is_walkup_trigger_active() and r_greet.is_actor_visible(), "Pre-starter: Morning Greeting Rival Vex is active & visible")
	_assert_ok(not r_depart.is_actor_visible(), "Pre-starter: Departure Battle Vex stays hidden (zero duplicate Vexes)")

	var greet_3d := bh.hd2d_stage.get_node_or_null("HD2DRivalVexEncounter_RivalVexMorningGreeting") as Node3D if is_instance_valid(bh.hd2d_stage) else null
	_assert_ok(greet_3d != null and greet_3d.visible, "HD2DOverworldStage mounts visible 3D Rival Vex billboard for Morning Greeting")

	# Trigger Morning Greeting right outside Player's House along the sunlit cobblestone front walk!
	r_greet.auto_advance_for_qa = true
	if is_instance_valid(bh.player):
		bh.player.global_position = Vector2(194.0, 412.0)
	await _wait_frames(4)
	var greet_res: Dictionary = { "ok": true }
	if not r_greet._is_running and r_greet.is_walkup_trigger_active():
		greet_res = r_greet.trigger_encounter(bh.player, true)
	_assert_ok(bool(greet_res.get("ok", false)), "Morning Greeting Rival Vex walk-up triggers cleanly outside Player's House")

	if DisplayServer.get_name() != "headless":
		# Wait until Vex walks right up & opens dialogue box, then snap GPU screenshot!
		for _w in range(50):
			await get_tree().process_frame
			if r_greet._dlg_layer != null:
				break
		await _wait_frames(4)
		await _save_shot("starter_03_vex_morning_greeting.png")
		# Wait for greeting & Vex's jog to the Lab to finish
		for _w2 in range(180):
			await get_tree().process_frame
			if bool(GameState.get_flag(StoryFlags.ACT1_VEX_TOWN_GREETING_DONE, false)) and not r_greet._is_running:
				break

	_assert_ok(bool(GameState.get_flag(StoryFlags.ACT1_VEX_TOWN_GREETING_DONE, false)), "Morning Greeting sets act1_vex_town_greeting_done = true")
	_assert_ok(bool(GameState.get_flag(StoryFlags.ACT1_VEX_OUTSIDE_SEEN, false)), "Morning Greeting sets ACT1_VEX_OUTSIDE_SEEN = true")
	_assert_ok(not r_greet.is_actor_visible(), "Rival Vex exits toward Prof. Valencius's Lab after Morning Greeting")

	# ------------------------------------------------------------------
	# 2. BASALT HAVEN: Post-Starter Departure Rival Battle Walk-Up!
	# ------------------------------------------------------------------
	GameState.player_starter_id = "kindlony"
	GameState.party = [GameState.create_starter_instance("kindlony", 5)]
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	await _wait_frames(4)

	_assert_ok(not r_greet.is_actor_visible(), "Post-starter: Morning Greeting Vex stays hidden")
	_assert_ok(r_depart.is_walkup_trigger_active() and r_depart.is_actor_visible(), "Post-starter: Basalt Departure Rival Battle Vex activates near NW lane")

	r_depart.auto_launch_battle = false
	r_depart.auto_advance_for_qa = true
	var captured_ctx: Dictionary = {}
	r_depart.battle_launched.connect(func(ctx: Dictionary) -> void: captured_ctx.merge(ctx, true))
	if is_instance_valid(bh.player):
		bh.player.global_position = Vector2(178.0, 224.0)
	await _wait_frames(4)
	var dep_res: Dictionary = { "ok": true }
	if not r_depart._is_running and r_depart.is_walkup_trigger_active():
		dep_res = r_depart.trigger_encounter(bh.player, true)
	_assert_ok(bool(dep_res.get("ok", false)), "Basalt Departure Rival Battle walk-up triggers cleanly before Route 1")

	if DisplayServer.get_name() != "headless":
		for _w3 in range(50):
			await get_tree().process_frame
			if r_depart._dlg_layer != null:
				break
		await _wait_frames(4)
		await _save_shot("starter_04_vex_departure_battle.png")
		for _w4 in range(360):
			await get_tree().process_frame
			if not captured_ctx.is_empty():
				break
	else:
		captured_ctx = dep_res.get("battle_context", {}) as Dictionary

	_assert_ok(str(captured_ctx.get("trainer_id", "")) == "rival_vex_basalt_departure", "Basalt Departure battle trainer_id == rival_vex_basalt_departure")
	_assert_ok(str(captured_ctx.get("vex_counter_starter", "")) == "finnyx", "Vex brings dynamic counter-starter Finnyx vs Kindlony")
	_assert_ok(str(captured_ctx.get("battle_bgm", "")) == "rival_battle", "Basalt Departure battle queues rival_battle BGM")

	# Simulate winning the Starting-Town Rival Battle -> sets flag & heals party!
	GameState.party[0]["hp"] = 2
	GameState.resolve_battle_exit("win", captured_ctx, false)
	await _wait_frames(4)
	_assert_ok(bool(GameState.get_flag(StoryFlags.ACT1_VEX_TOWN_BATTLE_DONE, false)), "Winning Basalt Departure Battle sets act1_vex_town_battle_done = true")
	_assert_ok(int(GameState.party[0].get("hp", 0)) == int(GameState.party[0].get("max_hp", 1)), "Post-battle heal restores player's starter to full HP")
	_assert_ok(r_depart.is_post_clear_ambient_mode() and r_depart.is_actor_visible(), "Post-battle: Vex transitions to peaceful hometown chat outside Vex's House")
	GameState.pending_post_battle_dialogue = {}

	bh.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 3. OCHREBASIN: Relocated Berry Stall, Apricorn Smithy & Chonk 2.0
	# ------------------------------------------------------------------
	var ob_ps := load("res://scenes/overworld/ochrebasin.tscn") as PackedScene
	var ob := ob_ps.instantiate() as OverworldZone2D
	add_child(ob)
	await _wait_frames(8)

	_assert_ok(ob.ysort_entities.get_node_or_null("BotanistBerryStall") is BerryStallNPC, "Ochrebasin mounts relocated Botanist Tala's Berry & Sap Stall")
	_assert_ok(ob.ysort_entities.get_node_or_null("OchrebasinApricornSmithy") is OverworldBuilding, "Ochrebasin mounts relocated Apricorn Pokeball Smithy")
	_assert_ok(ob.ysort_entities.get_node_or_null("ChonkEncounterOchre") != null, "Ochrebasin mounts relocated Chonk 2.0 encounter")
	_assert_ok(ob.ysort_entities.get_node_or_null("OchrebasinMedBay") is OverworldBuilding, "Ochrebasin hosts the first Act 1 Med-Bay")
	_assert_ok(_check_zero_building_overlaps(ob) == 0, "Ochrebasin has ZERO overlapping building footprints after relocations")

	if is_instance_valid(ob.player):
		ob.player.global_position = Vector2(452.0, 426.0)
	await _wait_frames(8)
	await _save_shot("starter_05a_ochrebasin_berry_stall.png")

	if is_instance_valid(ob.player):
		ob.player.global_position = Vector2(586.0, 248.0)
	await _wait_frames(8)
	await _save_shot("starter_05b_ochrebasin_apricorn_smithy.png")

	ob.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 4. TIDEGLASS COVE & SPARKCRAG CITY: Boatman + Walk-Up Rival Rematch
	# ------------------------------------------------------------------
	var tc_ps := load("res://scenes/overworld/tideglass_cove.tscn") as PackedScene
	var tc := tc_ps.instantiate() as OverworldZone2D
	add_child(tc)
	await _wait_frames(4)
	_assert_ok(tc.ysort_entities.get_node_or_null("TideglassPaleodexBoatman") is OverworldHomageEvent2D, "Tideglass Cove mounts relocated Harbor Paleodex Boatman")
	tc.queue_free()
	await _wait_frames(4)

	GameState.cleared_apex_trials.append("trial_01_taro")
	var sc_ps := load("res://scenes/overworld/sparkcrag_city.tscn") as PackedScene
	var sc := sc_ps.instantiate() as OverworldZone2D
	add_child(sc)
	await _wait_frames(6)
	_assert_ok(sc.ysort_entities.get_node_or_null("GagChronoCommuter") != null, "Sparkcrag City mounts relocated Chrono Commuter")
	var sc_vex := sc.ysort_entities.get_node_or_null("StoryNPC_VexSparkcrag") as RivalVexOverworldEncounter
	_assert_ok(sc_vex != null and sc_vex.encounter_mode == "sparkcrag_boulevard_rematch", "Sparkcrag City mounts walk-up StoryNPC_VexSparkcrag rematch encounter")
	_assert_ok(sc_vex != null and sc_vex.is_walkup_trigger_active(), "Sparkcrag Rival Rematch activates after Trial 1")
	var sc_ctx := sc_vex.build_battle_context()
	_assert_ok(str(sc_ctx.get("trainer_id", "")) == "rival_vex_sparkcrag_rematch" and (sc_ctx.get("party_roster", []) as Array).size() >= 2, "Sparkcrag Rival Rematch launches Stage-2 multi-Pokemon squad")
	GameState.resolve_battle_exit("win", sc_ctx, false)
	_assert_ok(bool(GameState.get_flag(StoryFlags.ACT1_VEX_SPARKCRAG_REMATCH_DONE, false)), "Winning Sparkcrag Rival Rematch sets ACT1_VEX_SPARKCRAG_REMATCH_DONE")
	sc.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 5. NEW GAME RESET CHECK
	# ------------------------------------------------------------------
	GameState.reset_new_game(false)
	_assert_ok(
		not bool(GameState.get_flag(StoryFlags.ACT1_VEX_TOWN_GREETING_DONE, false))
		and not bool(GameState.get_flag(StoryFlags.ACT1_VEX_TOWN_BATTLE_DONE, false)),
		"GameState.reset_new_game() clears both new Basalt Haven Rival Vex flags"
	)

	print("----------------------------------------------------------------------")
	print("STARTER TOWN & RIVAL VERIFICATION SUMMARY: %d passed | %d failed" % [_passed, _failed])
	print("RESULT: %s" % ("PASSED" if _failed == 0 else "FAILED"))
	get_tree().quit(0 if _failed == 0 else 1)
