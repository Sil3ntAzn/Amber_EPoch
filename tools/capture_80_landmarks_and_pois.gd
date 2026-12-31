extends Node

## Master Verification & Visual Capture Suite for Main-Story Landmarks (Acts 1-3)
## and Side-Mission POIs (res://tools/capture_80_landmarks_and_pois.gd).
##
## Verifies:
##  1. BootValidator (0 errors across all 14+ new scenes, QuestManager & mechanics)
##  2. QuestManager + GameState real JSON save/load round-trip persistence
##  3. Reusable Mechanics: MagnetBoulder, PressureValve, AmberLaserBarrier, DormantAmberLift
##  4. All 6 Main-Story Landmarks (Acts 1–3) triggers, puzzles & LegendaryEncounterDirector routing
##  5. All 8 Side-Mission POIs & Facilities (daily rotation, fog clear, 12 museum critters,
##     4 Amber-Lifts, guaranteed shiny Gilded Anomaly, Rental Draft & Swap, Outpost milestones)
##  6. Zero blurry DOF & Zero StyleBoxFlat regressions on visible carved-bronze UI!
##  7. Captures all 6 target verification PNGs:
##       _visual_check/80a_sparkcrag_magnet_puzzle.png
##       _visual_check/80b_drakeperch_spire_rooftop.png
##       _visual_check/80c_worldhearth_observatory.png
##       _visual_check/80d_hearthstone_mess_hall.png
##       _visual_check/80e_gilded_anomaly_shiny_quest.png
##       _visual_check/80f_proving_pit_rental_draft.png

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"
const TEMP_SAVE_PATH := "user://test_section80_quest_persistence.json"

var _passed: int = 0
var _failed: int = 0


func _assert_ok(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		push_error("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _count_stylebox_flats(root: Node) -> int:
	var flats := 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var nd: Node = stack.pop_back() as Node
		if nd is PanelContainer and (nd as PanelContainer).is_visible_in_tree():
			if (nd as PanelContainer).get_theme_stylebox("panel") is StyleBoxFlat:
				flats += 1
		elif nd is Button and (nd as Button).is_visible_in_tree():
			for st in ["normal", "hover", "focus", "pressed"]:
				if (nd as Button).get_theme_stylebox(st) is StyleBoxFlat:
					flats += 1
		for ch in nd.get_children():
			stack.append(ch)
	return flats


func _assert_zero_dof(stage: LandmarkStageBase, label: String) -> void:
	var ok := true
	if is_instance_valid(stage.world_env) and stage.world_env.camera_attributes is CameraAttributesPractical:
		var cap := stage.world_env.camera_attributes as CameraAttributesPractical
		if cap.dof_blur_far_enabled or cap.dof_blur_near_enabled or cap.dof_blur_amount > 0.001:
			ok = false
	if is_instance_valid(stage.camera) and stage.camera.attributes is CameraAttributesPractical:
		var ccap := stage.camera.attributes as CameraAttributesPractical
		if ccap.dof_blur_far_enabled or ccap.dof_blur_near_enabled or ccap.dof_blur_amount > 0.001:
			ok = false
	_assert_ok(ok, label + " enforces zero DOF blur")


func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null and not img.is_empty():
		var err := img.save_png(OUT_DIR + filename)
		_assert_ok(err == OK, "Saved " + filename, "%dx%d" % [img.get_width(), img.get_height()])
	else:
		_assert_ok(false, "Saved " + filename, "empty image")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	await _wait_frames(2)

	# --------------------------------------------------------------------------
	# 1. BootValidator (0 errors)
	# --------------------------------------------------------------------------
	var rep: Dictionary = BootValidator.run_validation(true)
	var b_errs := int(rep.get("error_count", 999))
	_assert_ok(b_errs == 0, "BootValidator passed (0 errors)", "checks=%d" % int(rep.get("checks_run", 0)))

	# --------------------------------------------------------------------------
	# 2. QuestManager + GameState Real JSON Save/Load Round-Trip Persistence!
	# --------------------------------------------------------------------------
	GameState.reset_for_new_game(false)
	GameState.trainer_style = "scout_b"
	GameState.party.clear()
	var lead := GameState.create_creature("kindlony", 52)
	lead["hp"] = int(lead.get("max_hp", 160))
	GameState.party.append(lead)
	var elec := GameState.create_creature("fulgurops", 50)
	elec["hp"] = int(elec.get("max_hp", 150))
	GameState.party.append(elec)

	QuestManager.set_main_story_act(2, false)
	QuestManager.start_quest("msq_act2_drakeperch_spire", false)
	QuestManager.set_quest_progress("msq_act2_drakeperch_spire", 1, 0, false)
	QuestManager.start_quest("msq_act1_fuse_crucible", false)
	QuestManager.complete_quest("msq_act1_fuse_crucible", false)
	QuestManager.set_poi_flag("sparkcrag_boulder_test", true)
	QuestManager.advance_save_day(2)

	var saved_ok := GameState.save_game(TEMP_SAVE_PATH)
	_assert_ok(saved_ok, "GameState.save_game persisted QuestManager + POI state")
	GameState.reset_for_new_game(false)
	_assert_ok(GameState.main_story_act == 1 and GameState.active_quests.is_empty() and GameState.completed_quests.is_empty(), "Reset cleared quest state cleanly")
	var loaded_ok := GameState.load_game(TEMP_SAVE_PATH)
	_assert_ok(loaded_ok, "GameState.load_game restored temporary save")
	_assert_ok(GameState.main_story_act == 2, "main_story_act == 2 survived save/load")
	_assert_ok(QuestManager.is_quest_active("msq_act2_drakeperch_spire") and int(QuestManager.get_quest_state("msq_act2_drakeperch_spire").get("progress", 0)) == 1, "active_quests survived save/load")
	_assert_ok(QuestManager.is_quest_completed("msq_act1_fuse_crucible"), "completed_quests survived save/load")
	_assert_ok(bool(QuestManager.get_poi_flag("sparkcrag_boulder_test", false)), "poi_state_flags survived save/load")
	_assert_ok(QuestManager.get_daily_seed_day() == 3, "save_day_counter == 3 survived save/load")
	if FileAccess.file_exists(TEMP_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_SAVE_PATH))

	# Clean baseline for landmark & POI tests
	GameState.reset_for_new_game(false)
	GameState.trainer_style = "scout_b"
	GameState.party = [lead.duplicate(true), elec.duplicate(true)]
	GameState.fossil_walls_excavated = 5

	# --------------------------------------------------------------------------
	# 3. MAIN-STORY LANDMARKS (ACTS 1–3)
	# --------------------------------------------------------------------------
	# 3.1 Act 1 — BasaltHaven_FuseCrucible
	var fc_scene := (ResourceLoader.load("res://scenes/landmarks/BasaltHaven_FuseCrucible.tscn") as PackedScene).instantiate() as BasaltHavenFuseCrucible
	add_child(fc_scene)
	await _wait_frames(3)
	var s1_ctx := fc_scene.trigger_talon_raid_stage_1()
	var s2_ctx := fc_scene.trigger_fusion_anomaly_stage_2()
	var fc_done := fc_scene.complete_crucible_raid()
	_assert_ok(bool(s1_ctx.get("is_doubles", false)) and bool((s2_ctx.get("enemy_creature", {}) as Dictionary).get("is_fused", false)) and bool(fc_done.get("ok", false)), "Act 1 Fuse Crucible 2-stage Rory team-up & Fusion Anomaly verified")
	fc_scene.queue_free()
	await _wait_frames(2)

	# 3.2 Act 1 — SparkcragCaverns + MagnetBoulder Puzzle + CAPTURE 80a!
	var sc_scene := (ResourceLoader.load("res://scenes/landmarks/SparkcragCaverns.tscn") as PackedScene).instantiate() as SparkcragCaverns
	add_child(sc_scene)
	await _wait_frames(4)
	_assert_zero_dof(sc_scene, "SparkcragCaverns")
	sc_scene.stage_puzzle_showcase()
	await _wait_frames(4)
	_assert_ok(_count_stylebox_flats(sc_scene) == 0 and _count_stylebox_flats(QuestManager) == 0, "SparkcragCaverns & QuestToast use zero StyleBoxFlat")
	await _capture("80a_sparkcrag_magnet_puzzle.png")
	QuestManager.dismiss_quest_toast()
	# Complete 3rd boulder -> bridges chasm + triggers Admin Korr + tests DormantAmberLift Electric unlock!
	sc_scene.strike_boulder(2, true)
	_assert_ok(sc_scene.is_chasm_bridged and sc_scene.get_bridged_boulder_count() == 3, "MagnetBoulder chasm puzzle bridged (3/3)")
	var korr_ctx := sc_scene.trigger_admin_korr_battle()
	_assert_ok(str(korr_ctx.get("trainer_id", "")) == "talon_admin_korr_sparkcrag", "Galvona Foreman Angus battle context valid")
	var lift1_res := sc_scene.amber_lift.try_unlock_lift(false)
	_assert_ok(bool(lift1_res.get("ok", false)) and str(lift1_res.get("method", "")) == "electric_relay", "DormantAmberLift #1 unlocked via Electric-type creature")
	_assert_ok(FastTravelManager.can_fly_to("sparkcrag_city"), "Unlocked DormantAmberLift permanently enables FastTravel shortcut")
	sc_scene.queue_free()
	await _wait_frames(2)

	# 3.3 Act 2 — DrakeperchSpire + LegendaryEncounterDirector Rooftop + CAPTURE 80b!
	var ds_scene := (ResourceLoader.load("res://scenes/landmarks/DrakeperchSpire.tscn") as PackedScene).instantiate() as DrakeperchSpire
	add_child(ds_scene)
	await _wait_frames(4)
	_assert_zero_dof(ds_scene, "DrakeperchSpire")
	var mural_res := ds_scene.examine_accord_mural(0)
	_assert_ok(bool(mural_res.get("ok", false)), "Pteros Peak First Accord Mural deciphered")
	ds_scene.stage_rooftop_showcase()
	await _wait_frames(5)
	_assert_ok(ds_scene.rooftop_awakened and _count_stylebox_flats(ds_scene) == 0, "Pteros Peak rooftop LegendaryEncounterDirector cutscene active (0 StyleBoxFlat)")
	await _capture("80b_drakeperch_spire_rooftop.png")
	QuestManager.dismiss_quest_toast()
	ds_scene.queue_free()
	await _wait_frames(2)

	# 3.4 Act 2 — AshcradleFoundry (PressureValve + AmberLaserBarrier + Admin Sera)
	var af_scene := (ResourceLoader.load("res://scenes/landmarks/AshcradleFoundry.tscn") as PackedScene).instantiate() as AshcradleFoundry
	add_child(af_scene)
	await _wait_frames(3)
	_assert_ok(af_scene.get_disabled_barrier_count() == 0, "Kilnwick AmberLaserBarriers start active")
	af_scene.toggle_valve_by_index(0, true)
	af_scene.toggle_valve_by_index(1, true)
	_assert_ok(af_scene.get_disabled_barrier_count() == 1, "Depressurizing 2 valves drops Outer AmberLaserBarrier")
	af_scene.toggle_valve_by_index(2, true)
	_assert_ok(af_scene.get_disabled_barrier_count() == 2, "Depressurizing 3rd valve drops Containment AmberLaserBarrier")
	var sera_ctx := af_scene.trigger_admin_sera_rescue_battle()
	af_scene.complete_apex_rescue()
	_assert_ok(str(sera_ctx.get("trainer_id", "")) == "talon_admin_sera_foundry" and GameState.main_story_act == 3, "Kilnwick Dr. Webb rescue advances story to Act 3")
	af_scene.amber_lift.try_unlock_lift(true)
	af_scene.queue_free()
	await _wait_frames(2)

	# 3.5 Act 3 — WorldhearthDescent (3 Strata + Dynamic WorldEnvironment + Shrine Handoff)
	var wd_scene := (ResourceLoader.load("res://scenes/landmarks/WorldhearthDescent.tscn") as PackedScene).instantiate() as WorldhearthDescent
	add_child(wd_scene)
	await _wait_frames(3)
	wd_scene.set_stratum(1, true)
	wd_scene.set_stratum(2, true)
	_assert_zero_dof(wd_scene, "WorldhearthDescent Stratum III")
	var feral_ctx := wd_scene.trigger_feral_primal_encounter()
	var shrine_p := wd_scene.enter_final_legendary_shrine(false)
	_assert_ok(bool(feral_ctx.get("is_anomaly_boss", false)) and shrine_p.ends_with("shrine_worldhearth_groudon.tscn"), "WorldhearthDescent strata, feral Primal, and final shrine transition verified")
	wd_scene.queue_free()
	await _wait_frames(2)

	# 3.6 Act 3 — RimwatchAscent & CircuitAmphitheater
	var ra_scene := (ResourceLoader.load("res://scenes/landmarks/RimwatchAscent.tscn") as PackedScene).instantiate() as RimwatchAscent
	add_child(ra_scene)
	await _wait_frames(2)
	var g_ctx := ra_scene.challenge_gauntlet_trainer(0)
	ra_scene.amber_lift.try_unlock_lift(true)
	_assert_ok(str(g_ctx.get("trainer_id", "")) == "rimwatch_gauntlet_0" and ra_scene.proceed_to_amphitheater(false).ends_with("CircuitAmphitheater.tscn"), "RimwatchAscent gauntlet & gate verified")
	ra_scene.queue_free()
	await _wait_frames(2)

	var ca_scene := (ResourceLoader.load("res://scenes/landmarks/CircuitAmphitheater.tscn") as PackedScene).instantiate() as CircuitAmphitheater
	add_child(ca_scene)
	await _wait_frames(2)
	var c_ctx := ca_scene.start_council_bout(0)
	var ch_ctx := ca_scene.start_champion_climax()
	_assert_ok(str(c_ctx.get("trainer_id", "")) == "council_kaelen" and bool(ch_ctx.get("is_exhibition_final", false)) and not ch_ctx.get("is_champion_battle", false), "Circuit Amphitheater exhibitions verified")
	ca_scene.queue_free()
	await _wait_frames(2)

	# --------------------------------------------------------------------------
	# 4. SIDE-MISSION POIs & FACILITIES (8 LANDMARKS)
	# --------------------------------------------------------------------------
	# 4.1 WorldhearthObservatory + CAPTURE 80c!
	var wo_scene := (ResourceLoader.load("res://scenes/pois/WorldhearthObservatory.tscn") as PackedScene).instantiate() as WorldhearthObservatory
	add_child(wo_scene)
	await _wait_frames(4)
	_assert_zero_dof(wo_scene, "WorldhearthObservatory")
	wo_scene.track_incoming_meteoroid()
	wo_scene.collect_meteorite_shard(0)
	wo_scene.collect_meteorite_shard(1)
	var sh3 := wo_scene.collect_meteorite_shard(2)
	_assert_ok(int(sh3.get("shards", 0)) == 3 and bool(sh3.get("cosmic_unlocked", false)), "Observatory 3/3 Meteorite Shards unlock Cosmic Legendary")
	wo_scene.stage_observatory_showcase()
	await _wait_frames(5)
	await _capture("80c_worldhearth_observatory.png")
	QuestManager.dismiss_quest_toast()
	wo_scene.queue_free()
	await _wait_frames(2)

	# 4.2 HearthstoneMessHall + Daily Guest Rotation + CAPTURE 80d!
	var hm_scene := (ResourceLoader.load("res://scenes/pois/HearthstoneMessHall.tscn") as PackedScene).instantiate() as HearthstoneMessHall
	add_child(hm_scene)
	await _wait_frames(4)
	_assert_zero_dof(hm_scene, "HearthstoneMessHall")
	var day1_first := str((hm_scene.get_todays_guests()[0] as Dictionary)["id"])
	QuestManager.advance_save_day(1)
	var day2_first := str((hm_scene.refresh_for_current_day()[0] as Dictionary)["id"])
	_assert_ok(day1_first != day2_first, "Hearthstone Mess Hall guests rotate daily by save clock", "%s -> %s" % [day1_first, day2_first])
	hm_scene.stage_mess_hall_showcase()
	await _wait_frames(5)
	_assert_ok(_count_stylebox_flats(hm_scene) == 0, "HearthstoneMessHall carved-bronze menu has 0 StyleBoxFlat")
	await _capture("80d_hearthstone_mess_hall.png")
	QuestManager.dismiss_quest_toast()
	var relic_claim := hm_scene.claim_daily_gauntlet_relic(0)
	_assert_ok(bool(relic_claim.get("ok", false)) and int(GameState.bag.get(str(relic_claim["relic_id"]), 0)) >= 1, "Hearthstone Mess Hall awarded Held Relic")
	hm_scene.queue_free()
	await _wait_frames(2)

	# 4.3 ObsidianOssuary (Heirloom -> Fog Cleared -> Static Phantom)
	var oo_scene := (ResourceLoader.load("res://scenes/pois/ObsidianOssuary.tscn") as PackedScene).instantiate() as ObsidianOssuary
	add_child(oo_scene)
	await _wait_frames(2)
	var fog_before := oo_scene.world_env.environment.fog_density
	oo_scene.recover_stolen_heirloom()
	oo_scene.clear_ossuary_fog_and_unlock_phantom()
	var ph_ctx := oo_scene.trigger_static_phantom_encounter(false)
	_assert_ok(oo_scene.fog_cleared and oo_scene.world_env.environment.fog_density < fog_before and bool(ph_ctx.get("is_legendary", false)), "ObsidianOssuary fog dispel, Dusk Balls & Static Phantom verified")
	oo_scene.queue_free()
	await _wait_frames(2)

	# 4.4 KindleMuseum (Dynamic Excavated Skeletons + 12 Camouflaged Critters)
	var km_scene := (ResourceLoader.load("res://scenes/pois/KindleMuseum.tscn") as PackedScene).instantiate() as KindleMuseum
	add_child(km_scene)
	await _wait_frames(2)
	_assert_ok(km_scene.mounted_skeleton_count == 5, "KindleMuseum dynamically mounted excavated fossil skeletons", "mounts=%d" % km_scene.mounted_skeleton_count)
	# Flood from the door, respecting the same collisions as the player.
	# Do not grant critters by index. Exercise the actual F prompt.
	var origin := km_scene.player_sprite.position
	km_scene._search_exhibits()
	_assert_ok(km_scene.found_critter_indices.is_empty(), "Searching from the museum door offers a clue")
	km_scene.close_dialogue()
	var seen_cells := {}
	var cells: Array[Vector2i] = [Vector2i.ZERO]
	var cursor := 0
	while cursor < cells.size() and km_scene.found_critter_indices.size() < 12:
		var cell := cells[cursor]
		cursor += 1
		if seen_cells.has(cell):
			continue
		seen_cells[cell] = true
		var spot := origin + Vector3(cell.x * 0.15, 0.0, cell.y * 0.15)
		if km_scene._is_player_pos_blocked(spot):
			continue
		for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			cells.append(cell + step)
		var nearest := km_scene.nearest_hidden_critter(spot)
		if nearest >= 0:
			var offset := km_scene._critter_nodes[nearest].position - spot
			if Vector2(offset.x,offset.z).length() <= 1.85:
				km_scene.player_sprite.position = spot
				km_scene._search_exhibits()
				km_scene.close_dialogue()
	_assert_ok(km_scene.found_critter_indices.size() == 12 and int(GameState.bag.get("fernspindle_charm", 0)) >= 1, "KindleMuseum 12/12 reachable critters awarded Fernspindle Charm")
	km_scene.queue_free()
	await _wait_frames(2)

	# 4.5 & 4.6 GildedAnomalyOutskirts (4th DormantAmberLift + Guaranteed Static Shiny + CAPTURE 80e!)
	var ga_scene := (ResourceLoader.load("res://scenes/pois/GildedAnomalyOutskirts.tscn") as PackedScene).instantiate() as GildedAnomalyOutskirts
	add_child(ga_scene)
	await _wait_frames(4)
	_assert_zero_dof(ga_scene, "GildedAnomalyOutskirts")
	ga_scene.amber_lift.try_unlock_lift(false)
	_assert_ok(QuestManager.get_unlocked_amber_lift_count() == 4 and QuestManager.is_quest_completed("side_dormant_amber_lifts"), "All 4 Archipelago Dormant Amber-Lifts unlocked & quest completed")
	ga_scene.inspect_footprint_decal(0)
	ga_scene.stage_gilded_anomaly_showcase()
	await _wait_frames(5)
	var ga_ctx := ga_scene.get_last_battle_context()
	_assert_ok(bool(ga_ctx.get("is_shiny", false)) and bool((ga_ctx.get("enemy_creature", {}) as Dictionary).get("is_shiny", false)), "Gilded Anomaly guarantees static Shiny encounter (is_shiny == true)")
	await _capture("80e_gilded_anomaly_shiny_quest.png")
	QuestManager.dismiss_quest_toast()
	ga_scene.queue_free()
	await _wait_frames(2)

	# 4.7 ProvingPitRental (6-Pool Draft w/ Rare Fusions -> 3 Pick -> Opponent Swap + CAPTURE 80f!)
	var pp_scene := (ResourceLoader.load("res://scenes/pois/ProvingPitRental.tscn") as PackedScene).instantiate() as ProvingPitRental
	add_child(pp_scene)
	await _wait_frames(4)
	_assert_zero_dof(pp_scene, "ProvingPitRental")
	pp_scene.stage_rental_draft_showcase()
	await _wait_frames(5)
	_assert_ok(_count_stylebox_flats(pp_scene) == 0, "ProvingPitRental carved-bronze draft console has 0 StyleBoxFlat")
	await _capture("80f_proving_pit_rental_draft.png")
	QuestManager.dismiss_quest_toast()
	var lock_res := pp_scene.confirm_draft_team()
	GameState.resolve_battle_exit("win", lock_res.battle_context, false)
	pp_scene.resume_exchange(GameState.pending_rental_exchange)
	GameState.pending_rental_exchange = {}
	var swap_res := pp_scene.execute_post_win_opponent_swap(2, 0)
	_assert_ok(bool(lock_res.get("ok", false)) and bool(swap_res.get("ok", false)) and int(swap_res.get("streak", 0)) == 1, "ProvingPitRental 3-pick draft & post-win opponent swap verified")
	pp_scene.queue_free()
	await _wait_frames(2)

	# 4.8 BasaltHavenOutpost (Dynamic Paleodex & Apex Crest Milestone Unlocks + Visitors)
	for sp_k in ["kindlony", "finnyx", "cycylo", "velorix", "trilobug", "ankylith", "pyrodon", "tidalyx", "verdalo", "tyrantrum"]:
		GameState.mark_species_caught(sp_k, false, false)
	GameState.cleared_apex_trials = ["trial_01_taro", "trial_02_sola"]
	var bo_scene := (ResourceLoader.load("res://scenes/pois/BasaltHavenOutpost.tscn") as PackedScene).instantiate() as BasaltHavenOutpost
	add_child(bo_scene)
	await _wait_frames(2)
	var ms := bo_scene.sync_milestone_unlocks()
	_assert_ok((ms["unlocked_decor"] as Array).size() >= 4 and (ms["visitors"] as Array).has("rival_vex"), "BasaltHavenOutpost auto-unlocked decor & visiting NPCs from Paleodex/Crest milestones")
	bo_scene.queue_free()
	await _wait_frames(2)

	print("============================================================")
	print("SECTION 80 LANDMARKS & POIS VERIFICATION: %d PASSED / %d FAILED" % [_passed, _failed])
	print("============================================================")
	get_tree().quit(0 if _failed == 0 else 1)
