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
	_assert_ok(not r_depart.is_actor_visible(), "Post-battle: Basalt Departure Vex leaves town for Route 1 (zero lingering duplicate in Basalt Haven)")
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

	# ------------------------------------------------------------------
	# 4B. ZERO RIVAL DUPLICATES & STORY-PHASE GATING AUDIT ACROSS ALL ZONES
	# ------------------------------------------------------------------
	# A. Route 1: BEFORE starter -> ZERO Vexes; AFTER starter (before Route 1 clash) -> ONLY Route1RivalVexEncounter;
	#    AFTER Route 1 clash (before Trial 1) -> ONLY StoryNPC_Route1VexWarning; AFTER Trial 1 -> ZERO Vexes!
	GameState.reset_new_game(false)
	var r1_ps := load("res://scenes/overworld/route_1.tscn") as PackedScene
	var r1 := r1_ps.instantiate() as OverworldZone2D
	add_child(r1)
	await _wait_frames(4)
	var r1_exit_vex := r1.ysort_entities.get_node_or_null("Route1RivalVexEncounter") as Route1RivalVexEncounter
	var r1_warn_vex := r1.ysort_entities.get_node_or_null("StoryNPC_Route1VexWarning") as DynamicLoreNPC
	var r1_warn_3d := r1.hd2d_stage.get_node_or_null("HD2DNPC_StoryNPC_Route1VexWarning") as Node3D if is_instance_valid(r1.hd2d_stage) else null
	_assert_ok(
		r1_exit_vex != null and not r1_exit_vex.is_encounter_active()
		and r1_warn_vex != null and not r1_warn_vex.visible
		and (r1_warn_3d == null or not r1_warn_3d.visible),
		"Route 1 Pre-Starter: ZERO Rival Vexes visible in 2D or 3D"
	)

	GameState.player_starter_id = "kindlony"
	GameState.party = [GameState.create_starter_instance("kindlony", 6)]
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	await _wait_frames(4)
	_assert_ok(
		r1_exit_vex.is_encounter_active() and not r1_warn_vex.visible and (r1_warn_3d == null or not r1_warn_3d.visible),
		"Route 1 Post-Starter: ONLY Route1RivalVexEncounter is visible (StoryNPC_Route1VexWarning stays hidden -> ZERO double Vex!)"
	)

	GameState.set_flag(StoryFlags.ACT1_VEX_ROUTE1_EXIT, true, false)
	await _wait_frames(4)
	_assert_ok(
		not r1_exit_vex.is_encounter_active() and r1_warn_vex.visible and (r1_warn_3d == null or r1_warn_3d.visible),
		"Route 1 Post-Clash: ONLY StoryNPC_Route1VexWarning appears (still max 1 Vex!)"
	)

	GameState.cleared_apex_trials.append("trial_01_taro")
	r1_warn_vex.refresh_story_visibility()
	await _wait_frames(4)
	_assert_ok(
		not r1_exit_vex.is_encounter_active() and not r1_warn_vex.visible and (r1_warn_3d == null or not r1_warn_3d.visible),
		"Route 1 After Trial 1: ZERO Rival Vexes left on Route 1 (he moved on to Sparkcrag!)"
	)
	r1.queue_free()
	await _wait_frames(4)

	# B. Sparkcrag City: Hidden BEFORE Trial 1, visible AT Trial 1, hidden AFTER Sparkcrag rematch!
	GameState.reset_new_game(false)
	GameState.player_starter_id = "kindlony"
	GameState.party = [GameState.create_starter_instance("kindlony", 12)]
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	var sc_ps := load("res://scenes/overworld/sparkcrag_city.tscn") as PackedScene
	var sc := sc_ps.instantiate() as OverworldZone2D
	add_child(sc)
	await _wait_frames(6)
	_assert_ok(sc.ysort_entities.get_node_or_null("GagChronoCommuter") != null, "Sparkcrag City mounts relocated Chrono Commuter")
	var sc_vex := sc.ysort_entities.get_node_or_null("StoryNPC_VexSparkcrag") as RivalVexOverworldEncounter
	var sc_vex_3d := sc.hd2d_stage.get_node_or_null("HD2DRivalVexEncounter_StoryNPC_VexSparkcrag") as Node3D if is_instance_valid(sc.hd2d_stage) else null
	_assert_ok(sc_vex != null and sc_vex.encounter_mode == "sparkcrag_boulevard_rematch", "Sparkcrag City mounts walk-up StoryNPC_VexSparkcrag rematch encounter")
	_assert_ok(not sc_vex.is_actor_visible() and (sc_vex_3d == null or not sc_vex_3d.visible), "Sparkcrag Pre-Trial-1: Rival Vex stays HIDDEN until Trial 1 is cleared")

	GameState.cleared_apex_trials.append("trial_01_taro")
	sc_vex.refresh_spawn_state()
	await _wait_frames(4)
	_assert_ok(sc_vex.is_walkup_trigger_active() and sc_vex.is_actor_visible(), "Sparkcrag Rival Rematch activates cleanly after Trial 1")
	var sc_ctx := sc_vex.build_battle_context()
	_assert_ok(str(sc_ctx.get("trainer_id", "")) == "rival_vex_sparkcrag_rematch" and (sc_ctx.get("party_roster", []) as Array).size() >= 2, "Sparkcrag Rival Rematch launches Stage-2 multi-Pokemon squad")
	GameState.resolve_battle_exit("win", sc_ctx, false)
	await _wait_frames(4)
	_assert_ok(bool(GameState.get_flag(StoryFlags.ACT1_VEX_SPARKCRAG_REMATCH_DONE, false)), "Winning Sparkcrag Rival Rematch sets ACT1_VEX_SPARKCRAG_REMATCH_DONE")
	_assert_ok(not sc_vex.is_actor_visible() and (sc_vex_3d == null or not sc_vex_3d.visible), "Sparkcrag Post-Rematch: Rival Vex leaves Sparkcrag cleanly (zero duplicate!)")
	sc.queue_free()
	await _wait_frames(4)

	# C. Stormcrest Highlands: Hidden in Act 1/2, visible ONLY in Act 3, hidden after Project K-Pg!
	GameState.reset_new_game(false)
	var st_ps := load("res://scenes/overworld/stormcrest_highlands.tscn") as PackedScene
	var st := st_ps.instantiate() as OverworldZone2D
	add_child(st)
	await _wait_frames(4)
	var st_vex := st.ysort_entities.get_node_or_null("StoryNPC_VexStormcrest") as DynamicLoreNPC
	_assert_ok(st_vex != null and not st_vex.visible, "Stormcrest Act 1/2: Rival Vex stays HIDDEN before Act 3")
	GameState.set_flag(StoryFlags.ACT2_VESPERA_REVEAL_SEEN, true, false)
	await _wait_frames(4)
	_assert_ok(st_vex.visible, "Stormcrest Act 3: Rival Vex appears on time for K-Pg breach")
	GameState.set_flag(StoryFlags.PROJECT_KPG_STOPPED, true, false)
	await _wait_frames(4)
	_assert_ok(not st_vex.visible, "Stormcrest Post-K-Pg: Rival Vex leaves for Epoch Citadel (zero lingering duplicate!)")
	st.queue_free()
	await _wait_frames(4)

	# D. Splice Port Tri-Core Rival Vex: Hidden in Act 1, visible ONLY in Post-Game!
	GameState.reset_new_game(false)
	var sp_ps := load("res://scenes/overworld/fusion_splice_port.tscn") as PackedScene
	var sp := sp_ps.instantiate() as OverworldZone2D
	add_child(sp)
	await _wait_frames(4)
	var sp_vex := sp.ysort_entities.get_node_or_null("RivalVexTriCore") as TriCoreQuestNPC
	_assert_ok(sp_vex != null and not sp_vex.visible, "Splice Port Pre-Postgame: RivalVexTriCore stays HIDDEN until Post-Game")
	GameState.set_flag(StoryFlags.PROJECT_KPG_STOPPED, true, false)
	await _wait_frames(4)
	_assert_ok(sp_vex.visible, "Splice Port Post-Game: RivalVexTriCore appears cleanly when it is time")
	sp.queue_free()
	await _wait_frames(4)

	# E. Med-Bay 2F Challenger Pool: ZERO generic NPCs clone Rival Vex's sprite!
	var any_rival_clone := false
	for ch_d in MedBay2FInterior.DAILY_CHALLENGER_POOL:
		if str(ch_d.get("role", "")).to_lower() in ["rival", "vex", "rival_vex"]:
			any_rival_clone = true
	_assert_ok(not any_rival_clone, "MedBay 2F daily challengers have ZERO generic NPCs wearing Rival Vex's sprite")

	# F. Snag-Free Path Walkability Audit (Basalt Haven & Route 1 — zero small-rock or invisible-wall blockers!)
	GameState.reset_new_game(false)
	GameState.set_flag(StoryFlags.ACT1_VEX_TOWN_GREETING_DONE, true, false)
	var bh_walk := bh_ps.instantiate() as OverworldZone2D
	add_child(bh_walk)
	await _wait_frames(4)
	var p_col := bh_walk.player.get_node_or_null("CollisionShape2D") as CollisionShape2D if is_instance_valid(bh_walk.player) else null
	_assert_ok(p_col != null and p_col.shape is CircleShape2D, "OverworldPlayer uses smooth circular hitbox to glide past corners cleanly")
	# Walk straight SOUTH down Basalt Haven's West Cobblestone Avenue (x=176, y=148 -> y>=330, past former rock & invisible crystal blockers!)
	bh_walk.player.global_position = Vector2(176.0, 148.0)
	bh_walk.player.set_movement_locked(false)
	await get_tree().physics_frame
	for _step in range(125):
		bh_walk.player.velocity = Vector2(0.0, 96.0)
		bh_walk.player.move_and_slide()
		await get_tree().physics_frame
	_assert_ok(
		bh_walk.player.global_position.y >= 330.0,
		"Basalt Haven west cobblestone avenue is 100%% clear through former rock/crystal spots (y=%.1f)" % bh_walk.player.global_position.y
	)
	# Walk straight EAST across Basalt Haven's central plaza & east cobblestone avenue (y=282, x=300 -> x>=450)!
	bh_walk.player.global_position = Vector2(300.0, 282.0)
	await get_tree().physics_frame
	for _step_e in range(105):
		bh_walk.player.velocity = Vector2(96.0, 0.0)
		bh_walk.player.move_and_slide()
		await get_tree().physics_frame
	_assert_ok(
		bh_walk.player.global_position.x >= 450.0,
		"Basalt Haven east plaza cobblestone avenue is 100%% snag-free (x=%.1f)" % bh_walk.player.global_position.x
	)
	# Walk straight SOUTH through the removed invisible Wheelworks collider (x=436, inside old 434..454 x 116..128 box; old blocker stopped player at y=111.5!)
	bh_walk.player.global_position = Vector2(436.0, 106.0)
	await get_tree().physics_frame
	for _step_ov in range(24):
		bh_walk.player.velocity = Vector2(0.0, 96.0)
		bh_walk.player.move_and_slide()
		await get_tree().physics_frame
	_assert_ok(
		bh_walk.player.global_position.y >= 132.0,
		"Basalt Haven overlook terrace has zero leftover invisible Wheelworks collider (y=%.1f)" % bh_walk.player.global_position.y
	)
	bh_walk.queue_free()
	await _wait_frames(3)

	GameState.mark_trainer_defeated("trainer_r1_kian")
	GameState.mark_trainer_defeated("trainer_r1_mira")
	var r1_walk := r1_ps.instantiate() as OverworldZone2D
	add_child(r1_walk)
	await _wait_frames(4)
	# Walk straight north up Route 1's main trail along x=356 (past former rock blockers at (22.2, 26.8) & (22.1, 19.0))!
	r1_walk.player.global_position = Vector2(356.0, 448.0)
	r1_walk.player.set_movement_locked(false)
	await get_tree().physics_frame
	for _step2 in range(95):
		r1_walk.player.velocity = Vector2(0.0, -96.0)
		r1_walk.player.move_and_slide()
		await get_tree().physics_frame
	_assert_ok(
		r1_walk.player.global_position.y <= 300.0,
		"Route 1 main trail is 100%% snag-free past all former small-rock spots (y=%.1f)" % r1_walk.player.global_position.y
	)
	if DisplayServer.get_name() != "headless":
		r1_walk.player.global_position = Vector2(384.0, 320.0)
		await _wait_frames(6)
		await _save_shot("v137_route1_clear_path.png")
	r1_walk.queue_free()
	await _wait_frames(3)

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
