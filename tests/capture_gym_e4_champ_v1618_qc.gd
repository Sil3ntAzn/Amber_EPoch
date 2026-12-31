extends Node

const OUT_DIR := "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/v163_qc"

var _checks_passed: int = 0
var _checks_failed: int = 0


func _assert_ok(cond: bool, label: String) -> void:
	if cond:
		_checks_passed += 1
		print("  [PASS] ", label)
	else:
		_checks_failed += 1
		printerr("  [FAIL] ", label)


func _count_stylebox_flat(root: Node) -> int:
	var n := 0
	if str(root.name) == "ControlHintRibbon":
		return 0
	if root is Control:
		var c := root as Control
		if c.visible:
			for prop in ["panel", "normal", "background"]:
				if c.has_theme_stylebox_override(prop):
					var sb := c.get_theme_stylebox(prop)
					if sb is StyleBoxFlat:
						printerr("    [StyleBoxFlat] ", c.get_path(), " prop=", prop)
						n += 1
	for ch in root.get_children():
		n += _count_stylebox_flat(ch)
	return n


func _wait_frames(count: int = 8) -> void:
	for _i in range(count):
		await get_tree().process_frame


func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var full_path := OUT_DIR + "/" + filename
	var err := img.save_png(full_path)
	_assert_ok(err == OK and img.get_width() >= 1152 and img.get_height() >= 720, "Saved %s (%dx%d)" % [filename, img.get_width(), img.get_height()])


func _prep_champion_state() -> void:
	if GameState == null:
		return
	GameState.set_flag("prof_valencia_intro_done", true)
	GameState.set_flag("apex_trial_1_puzzle_solved", true)
	GameState.set_flag(StoryFlags.APEX_TRIAL_1_CLEARED, true)
	if GameState.party.is_empty():
		var p := GameState.create_creature("pyrodon", 68)
		GameState.party.append(p)
	else:
		GameState.party[0]["level"] = 68
	GameState.citadel_cleared_councilors.clear()
	GameState.citadel_run_active = false
	# Ensure fresh puzzle & guide flags for live gameplay verification of Gyms #2-#8
	for tid in ["trial_02_mirei", "trial_03_garrick", "trial_04_soren", "trial_05_yara", "trial_06_cael", "trial_07_orin", "trial_08_draka"]:
		GameState.set_flag(StoryFlags.get_gym_puzzle_flag(tid), {}, false)
		GameState.set_flag(StoryFlags.get_gym_guide_gift_flag(tid), false, false)
	GameState.set_flag("citadel_league_guide_gift_claimed", false, false)


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	_prep_champion_state()
	print("=== v1.6.18 LIVE GPU + PLAYABLE POKEMON GYM/LEAGUE QC ===")

	# ------------------------------------------------------------------
	# 1. GYM #1: TECTONIC QUARRY (Warden Taro — Lobby + Sanctum)
	# ------------------------------------------------------------------
	GameState.active_trial_id = "trial_01_taro"
	var g1 := (load("res://overworld/interiors/apex_trial_1.tscn") as PackedScene).instantiate()
	add_child(g1)
	await _wait_frames(12)
	await _capture("v1618_gym_01_taro_lobby.png")
	if g1.get("player") != null:
		(g1.get("player") as Node2D).global_position = Vector2(0.0, -150.0)
	await _wait_frames(14)
	await _capture("v1618_gym_01_taro_sanctum.png")
	g1.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 2. GYMS #2-#8: FULL CLASSIC POKEMON GYMS (CLYDE, STATUES, TRAINERS, PUZZLES!)
	# ------------------------------------------------------------------
	var gym_specs: Array[Array] = [
		["trial_02_mirei",   "v1618_gym_02_mirei_volt.png",         "marla",             "VOLT CIRCUIT",        true,  ["sw_west", "sw_east", "sw_center"]],
		["trial_03_garrick", "v1618_gym_03_garrick_caldera.png",    "flint",             "CALDERA FORGE",       false, ["sw_west", "sw_center", "sw_east"]],
		["trial_04_soren",   "v1618_gym_04_soren_mire.png",         "rowan",             "MIRE BAYOU",          true,  ["sw_west", "sw_east", "sw_center"]],
		["trial_05_yara",    "v1618_gym_05_yara_lagoon.png",        "reef_diver",        "NAUTILUS LAGOON",    false, ["sw_west", "sw_center", "sw_east"]],
		["trial_06_cael",    "v1618_gym_06_cael_glacier.png",       "ranger",            "WHITECAP VILLAGE GLACIER", true,  ["sw_west", "sw_center", "sw_east"]],
		["trial_07_orin",    "v1618_gym_07_orin_conservatory.png",  "fernhollow_warden", "CYCAD CONSERVATORY",  false, ["sw_west", "sw_center", "sw_east"]],
		["trial_08_draka",   "v1618_gym_08_draka_dragon.png",       "aurora",            "APEX VAULT",          true,  ["sw_west", "sw_center", "sw_east"]],
	]
	for gs in gym_specs:
		var tid := str(gs[0])
		var fname := str(gs[1])
		var exp_role := str(gs[2])
		var exp_title_sub := str(gs[3])
		var is_ordered := bool(gs[4])
		var order_ids: Array = gs[5] as Array
		GameState.active_trial_id = tid
		var sc := (load("res://overworld/interiors/trial_arena_interior.tscn") as PackedScene).instantiate()
		add_child(sc)
		await _wait_frames(12)

		var entities_nd := sc.get("entities_layer") as Node
		var warden_nd := entities_nd.get_node_or_null("PresetProps/ApexTrialWarden") if entities_nd != null else null
		var got_role := str(warden_nd.get_meta("character_role", "")) if warden_nd != null else ""
		var got_title := str(sc.get("_title_text"))
		_assert_ok(got_role == exp_role, "%s warden role=%s" % [tid, got_role])
		_assert_ok(got_title.to_upper().contains(exp_title_sub), "%s title='%s'" % [tid, got_title])
		_assert_ok(sc.get("gym_guide_npc") != null and (sc.get("trial_statues") as Array).size() == 2 and (sc.get("_elemental_trainers") as Array).size() == 2, "%s has Clyde + 2 Statues + 2 Elemental Gym Trainers" % tid)

		# Capture BOTH spacious Zone 2 Puzzle Hall (showing Trainers, 3 Puzzle Pedestals & Sleek Gate)
		# AND Zone 3 Elevated Warden Sanctum (and Lobby for Gym #2)!
		if tid == "trial_02_mirei":
			await _capture("v1618_gym_02_mirei_lobby.png")
		if sc.get("player") != null:
			(sc.get("player") as Node2D).global_position = Vector2(0.0, 92.0)
		await _wait_frames(14)
		await _capture(fname)
		if sc.get("player") != null:
			(sc.get("player") as Node2D).global_position = Vector2(0.0, -140.0)
		await _wait_frames(14)
		if tid in ["trial_02_mirei", "trial_05_yara", "trial_08_draka"]:
			await _capture(fname.replace(".png", "_sanctum.png"))

		# Live Gameplay Test 1: Trial Guide Clyde gifts 1x Amber Tonic!
		var tonics_before := int(GameState.bag.get("amber_tonic", 0))
		sc.call("interact_trial_guide")
		var tonics_after := int(GameState.bag.get("amber_tonic", 0))
		_assert_ok(tonics_after == tonics_before + 1, "%s Clyde gifted free Amber Tonic (%d -> %d)" % [tid, tonics_before, tonics_after])
		sc.call("_close_gym_dialogue")

		# Live Gameplay Test 2: Ordered Wrong-Switch Reset + Full 3-Switch Solve -> Drops Elemental Barrier!
		if is_ordered:
			var wrong_first := str(order_ids[2])
			sc.call("activate_elemental_switch", wrong_first, "WRONG")
			sc.call("_close_gym_dialogue")
			_assert_ok((sc.get("puzzle_switches_solved") as Dictionary).is_empty(), "%s ordered puzzle rejected wrong sequence & reset" % tid)
		for sid in order_ids:
			sc.call("activate_elemental_switch", str(sid), str(sid))
			sc.call("_close_gym_dialogue")
		var barrier_col := sc.get("_puzzle_barrier_col") as CollisionShape2D
		_assert_ok(bool(sc.get("is_puzzle_solved")) and barrier_col != null and barrier_col.disabled, "%s 3-switch puzzle solved & Elemental Barrier opened" % tid)

		sc.queue_free()
		await _wait_frames(4)

	# ------------------------------------------------------------------
	# 3. EPOCH CITADEL PLAZA (POKEMON LEAGUE LOBBY: NURSE, MART, CLYDE, 8-EMBLEM GATE)
	# ------------------------------------------------------------------
	var hub := (load("res://overworld/epoch_citadel_hub.tscn") as PackedScene).instantiate()
	hub.set("perform_scene_change", false)
	add_child(hub)
	await _wait_frames(12)
	var hub_flats := _count_stylebox_flat(hub)
	_assert_ok(hub_flats == 0, "EpochCitadelHub has 0 StyleBoxFlat (got %d)" % hub_flats)
	_assert_ok(hub.get("league_nurse_npc") != null and hub.get("league_mart_npc") != null and hub.get("league_guide_npc") != null, "EpochCitadelHub has League Nurse + Quartermaster Mart + Guide Clyde")
	await _capture("v1618_e4_00_citadel_hub.png")

	# Live Gameplay Test A: Pre-Gauntlet Nurse heals damaged party!
	GameState.party[0]["hp"] = 1
	hub.call("interact_league_nurse")
	var healed_hp := int(GameState.party[0].get("hp", 0))
	var max_hp := int(GameState.party[0].get("max_hp", 10))
	_assert_ok(healed_hp == max_hp, "Citadel Pre-Gauntlet Nurse restored party HP (%d/%d)" % [healed_hp, max_hp])
	if GagEncounterManager != null:
		GagEncounterManager.close_active_overlays()

	# Live Gameplay Test B: League Guide Clyde gifts 1x Full Restore!
	var fr_before := int(GameState.bag.get("full_restore", 0))
	hub.call("interact_league_guide")
	var fr_after := int(GameState.bag.get("full_restore", 0))
	_assert_ok(fr_after == fr_before + 1, "Citadel League Guide Clyde gifted 1x Full Restore (%d -> %d)" % [fr_before, fr_after])
	if GagEncounterManager != null:
		GagEncounterManager.close_active_overlays()

	# Live Gameplay Test C: Mid-Gauntlet Nurse REFUSES healing once run starts (classic Pokémon E4 rule!)
	GameState.citadel_run_active = true
	GameState.party[0]["hp"] = 5
	hub.call("interact_league_nurse")
	_assert_ok(int(GameState.party[0].get("hp", 0)) == 5, "Citadel Nurse locks healing mid-gauntlet (HP stayed 5)")
	if GagEncounterManager != null:
		GagEncounterManager.close_active_overlays()
	GameState.citadel_run_active = false
	GameState.heal_full_party(false)

	# Live Gameplay Test D: 8-Emblem Gate Check on enter_chamber() (blocked at 0, allowed at 8!)
	hub.set("perform_scene_change", false)
	var saved_trials := GameState.cleared_apex_trials.duplicate()
	var saved_unlock := bool(GameState.get_flag("epoch_citadel_unlocked", false))
	GameState.cleared_apex_trials.clear()
	GameState.set_flag("epoch_citadel_unlocked", false, false)
	var blocked_ok: bool = not bool(await hub.call("enter_chamber", "kaelen"))
	_assert_ok(blocked_ok, "Citadel enter_chamber('kaelen') blocks entry with 0/8 Emblems")
	GameState.cleared_apex_trials = saved_trials
	GameState.set_flag("epoch_citadel_unlocked", true, false)
	var allowed_ok: bool = bool(await hub.call("enter_chamber", "kaelen"))
	_assert_ok(allowed_ok, "Citadel enter_chamber('kaelen') opens cleanly with 8/8 Emblems")
	GameState.citadel_run_active = false
	GameState.set_flag("epoch_citadel_unlocked", saved_unlock, false)

	hub.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 4. ALL 4 DISTINCT ELITE 4 CHAMBERS (Kaelen, Lyra, Vance, Petra)
	# ------------------------------------------------------------------
	var e4_specs: Array[Array] = [
		["kaelen", "v1618_e4_01_kaelen_volcanic.png"],
		["lyra",   "v1618_e4_02_lyra_canopy.png"],
		["vance",  "v1618_e4_03_vance_tempest.png"],
		["petra",  "v1618_e4_04_petra_monolith.png"],
	]
	for es in e4_specs:
		var cid := str(es[0])
		var fname := str(es[1])
		var ch := (load("res://overworld/epoch_council_chamber.tscn") as PackedScene).instantiate()
		ch.set("councilor_id", cid)
		add_child(ch)
		await _wait_frames(12)
		var hdr := ch.get("_header_label") as Label
		_assert_ok(hdr != null and not hdr.text.to_upper().contains(cid.to_upper()), "Elite 4 %s HUD status pill clean ('%s')" % [cid, hdr.text if hdr != null else ""])
		_assert_ok(_count_stylebox_flat(ch) == 0, "Elite 4 %s has 0 StyleBoxFlat" % cid)
		await _capture(fname)
		ch.queue_free()
		await _wait_frames(4)

	# ------------------------------------------------------------------
	# 5. POKEMON CHAMPION CHAMBER — APEX OBSERVATORY SUMMIT
	# ------------------------------------------------------------------
	var obs := (load("res://overworld/apex_observatory.tscn") as PackedScene).instantiate()
	add_child(obs)
	await _wait_frames(12)
	_assert_ok(_count_stylebox_flat(obs) == 0, "ApexObservatory has 0 StyleBoxFlat")
	await _capture("v1618_champ_01_apex_observatory.png")
	obs.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 6. CIRCUIT AMPHITHEATER & HALL OF EPOCHS
	# ------------------------------------------------------------------
	var amph := (load("res://scenes/landmarks/CircuitAmphitheater.tscn") as PackedScene).instantiate()
	add_child(amph)
	await _wait_frames(12)
	_assert_ok(_count_stylebox_flat(amph) == 0, "CircuitAmphitheater has 0 StyleBoxFlat")
	await _capture("v1618_champ_02_circuit_amphitheater.png")
	amph.queue_free()
	await _wait_frames(4)

	var hall := (load("res://scenes/interiors/HallOfEpochs.tscn") as PackedScene).instantiate()
	add_child(hall)
	await _wait_frames(12)
	await _capture("v1618_champ_03_hall_of_epochs.png")
	hall.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 7. LIVE LEAGUE ENTRANCE, 8-EMBLEM GATE, RIVAL VEX, ACCORD SANCTUM & HOMECOMING
	# ------------------------------------------------------------------
	# 7A. Rimwatch Camp with <8 Emblems: 8-Emblem Gate LOCKED, BattleTower -> ApexBattleColosseum!
	GameState.cleared_apex_trials.clear()
	GameState.set_flag("epoch_citadel_unlocked", false, false)
	GameState.is_prime_sovereign = false
	GameState.set_flag("champion_defeated", false, false)
	GameState.set_flag(StoryFlags.ACT3_VEX_RIMWATCH_FINAL_DUEL, false, false)
	var rim1 := (load("res://scenes/overworld/rimwatch_camp.tscn") as PackedScene).instantiate()
	add_child(rim1)
	await _wait_frames(14)
	var bt_node := rim1.get_node_or_null("YSortEntities/BattleTower")
	_assert_ok(bt_node != null and str(bt_node.get("interior_scene_path")) == "res://scenes/interiors/ApexBattleColosseum.tscn", "Rimwatch BattleTower points to ApexBattleColosseum.tscn")
	var gate_node := rim1.get_node_or_null("YSortEntities/GeyserwindLeague8EmblemGate") as ProgressionGate
	_assert_ok(gate_node != null and not gate_node.is_unlocked(), "Rimwatch 8-Emblem Gate is LOCKED with 0 Emblems")
	var insp_node := rim1.get_node_or_null("YSortEntities/LeagueBadgeInspector")
	_assert_ok(insp_node != null, "Rimwatch League Badge Inspector Hal spawned")
	var vex_pre1 := rim1.get_node_or_null("YSortEntities/RivalVexRimwatchDuel")
	_assert_ok(vex_pre1 != null and not bool(vex_pre1.call("is_actor_visible")), "Rival Rory Rimwatch duel stays hidden before 8 Emblems")
	var rim1_pl := rim1.get("player") as Node2D
	if is_instance_valid(rim1_pl):
		rim1_pl.global_position = Vector2(416.0, 128.0)
	await _wait_frames(8)
	await _capture("v1618_league_01_rimwatch_gate_locked.png")
	rim1.queue_free()
	await _wait_frames(4)

	# 7B. Rimwatch Camp with all 8 Emblems: Gate UNLOCKED + Rival Vex pre-League encounter ACTIVE!
	for tid_k in ["trial_01_taro", "trial_02_mirei", "trial_03_garrick", "trial_04_soren", "trial_05_yara", "trial_06_cael", "trial_07_orin", "trial_08_draka"]:
		if not GameState.cleared_apex_trials.has(tid_k):
			GameState.cleared_apex_trials.append(tid_k)
	GameState.set_flag("epoch_citadel_unlocked", true, false)
	var rim2 := (load("res://scenes/overworld/rimwatch_camp.tscn") as PackedScene).instantiate()
	add_child(rim2)
	await _wait_frames(14)
	var gate_node2 := rim2.get_node_or_null("YSortEntities/GeyserwindLeague8EmblemGate") as ProgressionGate
	_assert_ok(gate_node2 != null and gate_node2.is_unlocked(), "Rimwatch 8-Emblem Gate UNLOCKS with 8 Emblems")
	var vex_pre2 := rim2.get_node_or_null("YSortEntities/RivalVexRimwatchDuel")
	_assert_ok(vex_pre2 != null and bool(vex_pre2.call("is_actor_visible")), "Rival Rory Rimwatch pre-League encounter ACTIVE with 8 Emblems")
	var vex_ctx: Dictionary = vex_pre2.call("build_battle_context") as Dictionary if vex_pre2 != null else {}
	_assert_ok((vex_ctx.get("party_roster", []) as Array).size() == 5, "Rival Rory pre-League roster has 5 endgame creatures")
	var rim2_pl := rim2.get("player") as Node2D
	if is_instance_valid(rim2_pl):
		rim2_pl.global_position = Vector2(416.0, 212.0)
	await _wait_frames(8)
	await _capture("v1618_league_02_rimwatch_vex_ready.png")
	rim2.queue_free()
	await _wait_frames(4)

	# 7C. Geyserwind Hall Exterior: AccordSanctum fixed + Prof. Von Valencius spawned!
	var gey := (load("res://scenes/overworld/geyserwind_hall.tscn") as PackedScene).instantiate()
	add_child(gey)
	await _wait_frames(14)
	var acc_b := gey.get_node_or_null("YSortEntities/AccordSanctum")
	_assert_ok(acc_b != null and str(acc_b.get("interior_scene_path")) == "res://overworld/interiors/residence_workshop_interior.tscn", "AccordSanctum no longer skips Elite 4 to apex_observatory")
	var val_gey := gey.get_node_or_null("YSortEntities/StoryNPC_ValenciusGeyserwind")
	_assert_ok(val_gey != null, "Prof. von Valencius spawns at the Steamworks forecourt")
	await _capture("v1618_league_03_geyserwind_hall.png")
	gey.queue_free()
	await _wait_frames(4)

	# 7D. Accord Sanctum Interior (High Archivist Tessa + Sanctum Gildodon)
	GameState.set_last_building_exit("res://scenes/overworld/geyserwind_hall.tscn", Vector2(132.0, 326.0), Vector2.DOWN, "worldhearth_accord_sanctum", false)
	var acc_int := (load("res://overworld/interiors/residence_workshop_interior.tscn") as PackedScene).instantiate()
	add_child(acc_int)
	await _wait_frames(14)
	await _capture("v1618_league_04_accord_sanctum.png")
	acc_int.queue_free()
	await _wait_frames(4)

	# 7E. Complete Champion Run & Basalt Haven Homecoming!
	GameState.complete_champion_run(false)
	_assert_ok(bool(GameState.get_flag("geyserwind_hall_cleared", false)), "complete_champion_run sets geyserwind_hall_cleared")
	_assert_ok(bool(GameState.get_flag("worldhearth_summit_cleared", false)), "complete_champion_run sets worldhearth_summit_cleared")
	var bas := (load("res://scenes/overworld/basalt_haven.tscn") as PackedScene).instantiate()
	add_child(bas)
	await _wait_frames(14)
	var val_home := bas.get_node_or_null("YSortEntities/StoryNPC_ValenciusHomecoming")
	_assert_ok(val_home != null, "Prof. von Valencius Champion Homecoming spawns in Basalt Haven")
	await _capture("v1618_league_05_basalt_homecoming.png")
	bas.queue_free()
	await _wait_frames(4)

	print("=== v1.6.18 LIVE GPU + PLAYABLE GYM/LEAGUE QC RESULT: %d PASSED / %d FAILED ===" % [_checks_passed, _checks_failed])
	get_tree().quit(0 if _checks_failed == 0 else 1)
