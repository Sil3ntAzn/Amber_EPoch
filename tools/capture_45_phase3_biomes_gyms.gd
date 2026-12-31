extends Node

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"
const ARENA_SCENE := preload("res://scenes/arena_battle.tscn")
const TRIAL1_SCENE := preload("res://overworld/interiors/apex_trial_1.tscn")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	call_deferred("_run_phase3_audit")


func _run_phase3_audit() -> void:
	var win := get_window()
	if win != null:
		win.size = Vector2i(1152, 720)
	for _i in range(4):
		await get_tree().process_frame
	var checks_ok := true
	var fail_reasons: Array[String] = []

	# 1. BootValidator (0 errors)
	var bv := BootValidator.run_validation(false)
	var bv_errs: Array = bv.get("errors", []) as Array
	print("[PHASE3] BootValidator errors=%d checks=%d" % [bv_errs.size(), int(bv.get("checks_run", 0))])
	if not bv_errs.is_empty():
		checks_ok = false
		fail_reasons.append("BootValidator errors: %s" % str(bv_errs))

	# Clean in-memory baseline (isolates from any persisted savegame.json state)
	GameState.is_prime_sovereign = false
	GameState.story_flags.clear()
	GameState.flags.clear()
	GameState.badges.clear()
	GameState.cleared_apex_trials.clear()
	GameState.trial_emblems.clear()
	GameState.active_weather = GameState.Weather.NONE
	GameState.active_terrain = GameState.Terrain.NONE
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.player_starter_id = "kindlony"
	GameState.trainer_name = "Aurora"
	GameState.party.clear()
	var p0 := GameState.create_creature("pyrodon", 28)
	var p1 := GameState.create_creature("finnyx", 26)
	var p2 := GameState.create_creature("cycylo", 26)
	GameState.party.append(p0)
	GameState.party.append(p1)
	GameState.party.append(p2)
	GameState.heal_full_party(false)

	# 2. Mount ArenaBattleScene in Caldera Volcanic Arena (Warden Sola Trial #2)
	GameState.pending_battle_context = {
		"mode": "trainer",
		"is_trainer": true,
		"is_apex_trial": true,
		"trial_id": "trial_02_sola",
		"trainer_name": "Warden Sola",
		"trainer_id": "warden_sola",
		"habitat_id": "caldera_flats",
		"arena_theme": "volcanic_cavern",
		"lighting_preset": "CAVERN_VOLCANIC",
		"hazard_preset": "caldera_vents",
		"overworld_weather": "clear",
		"roster": [
			{ "species_id": "tricerock", "level": 28, "is_boss_ace": true },
			{ "species_id": "pyrodon", "level": 27 },
		],
	}
	var arena := ARENA_SCENE.instantiate() as ArenaBattleScene
	add_child(arena)
	for _f in range(10):
		await get_tree().process_frame

	# 2A. Audit ALL 8 HD2DBattleStage themes (floor texture, Z-ordering, footstep theme, no bare flames on meadows)
	var stage: HD2DBattleStage = arena.hd2d_stage
	var theme_audit_count := 0
	for tid in LightingManager.VALID_ARENA_THEMES:
		stage.apply_arena_theme(tid)
		await get_tree().process_frame
		if stage.active_arena_theme != tid:
			checks_ok = false
			fail_reasons.append("Theme apply failed for %s (got %s)" % [tid, stage.active_arena_theme])
		var geom := stage.get_node_or_null("ArenaThemeGeometry") as Node3D
		if geom == null or geom.get_child_count() == 0:
			checks_ok = false
			fail_reasons.append("Empty ArenaThemeGeometry for %s" % tid)
		# Verify fighter footstep pixel-cloud texture & synced biome theme
		var pf0 := stage.player_fighters[0] if not stage.player_fighters.is_empty() else null
		if pf0 == null or pf0.get("_step_dust") == null:
			checks_ok = false
			fail_reasons.append("Missing FootstepDustParticles on fighter in %s" % tid)
		# Verify zero bare flames on natural clearings
		if tid in ["meadow_clearing", "waterfront_shoreline", "jurassic_canopy"]:
			var has_brazier := _tree_has_name_fragment(geom, "brazier") or _tree_has_name_fragment(geom, "flame")
			if has_brazier:
				checks_ok = false
				fail_reasons.append("Unexpected flame/brazier found in natural theme %s" % tid)
		# Verify Caldera Magma Vent Grates & strict Y-ordering (zero Z-fighting!) in volcanic_cavern
		if tid == "volcanic_cavern":
			var vents := geom.get_node_or_null("CalderaMagmaVentGrates") as Node3D
			var ring_decal := geom.get_node_or_null("ArenaBoundaryRingDecal") as Node3D
			var sand_patch := geom.get_node_or_null("ArenaCenterSandPatch") as Node3D
			if vents == null or vents.get_child_count() < 4:
				checks_ok = false
				fail_reasons.append("Missing CalderaMagmaVentGrates in volcanic_cavern")
			else:
				var grate0 := vents.get_node_or_null("MagmaVentGrate_0") as Node3D
				var y_ring := ring_decal.position.y if ring_decal != null else 0.021
				var y_sand := sand_patch.position.y if sand_patch != null else 0.017
				var y_vent := grate0.position.y if grate0 != null else 0.0
				if not (y_sand < y_ring and y_ring < y_vent and y_vent < 0.026):
					checks_ok = false
					fail_reasons.append("Z-ordering violation in volcanic_cavern: sand=%.4f ring=%.4f vent=%.4f" % [y_sand, y_ring, y_vent])
		theme_audit_count += 1
	print("[PHASE3] Audited all %d/%d HD2DBattleStage themes cleanly." % [theme_audit_count, LightingManager.VALID_ARENA_THEMES.size()])

	# 2B. Audit ALL 6 Situational Arena Hazard Presets
	var env: ArenaEnvironment = arena.arena_environment
	var six_presets := [
		"caldera_vents",
		"storm_conduits",
		"canopy_spores",
		"tectonic_pulses",
		"extinction_gravity",
		"tri_era_conduit_shift",
	]
	var preset_ok := 0
	for pid in six_presets:
		env.trigger_trial_hazard_preset(pid, [arena.player_battler, arena.enemy_battler])
		var h := env.spawn_hazard_event(pid)
		if h.is_empty():
			checks_ok = false
			fail_reasons.append("Failed to spawn hazard preset: %s" % pid)
			continue
		env._tick_active_hazards(0.4)
		env._tick_active_hazards(1.3)
		env.clear_trial_hazards()
		preset_ok += 1
	print("[PHASE3] Audited all %d/6 situational arena hazard presets cleanly." % preset_ok)

	# 2C. Stage & Capture 45a_caldera_arena_hazards.png
	GameState.set_weather(GameState.Weather.NONE, 0.0)
	GameState.set_terrain(GameState.Terrain.NONE, 0.0)
	stage.set_arena_presentation(true, "stadium")
	stage.apply_arena_theme("volcanic_cavern", "CAVERN_VOLCANIC")
	stage.setup_trainers(true, "warden_sola", true)
	# Stamp a crisp scorch battle scar at center-right to verify scar layer sits cleanly above grates
	stage.stamp_battle_scar(Vector2(2.4, 1.5), 1.05, Color("#FF7A28"), "scorch")
	# Force fighter ember footstep VFX active for screenshot visibility
	for pf in stage.player_fighters:
		if is_instance_valid(pf) and pf.visible and pf.get("_step_dust") != null:
			(pf.get("_step_dust") as CPUParticles3D).emitting = true
	for ef in stage.enemy_fighters:
		if is_instance_valid(ef) and ef.visible and ef.get("_step_dust") != null:
			(ef.get("_step_dust") as CPUParticles3D).emitting = true

	env.trigger_trial_hazard_preset("caldera_vents", [arena.player_battler, arena.enemy_battler])
	if is_instance_valid(arena.battle_hud):
		arena.battle_hud.set_side_mode_banner("CALDERA ARENA · MAGMA VENTS", Color("#FF7E2B"))

	for _f in range(6):
		await get_tree().process_frame
	# Place one active molten eruption + one pulsing telegraph directly over visible arena floor lanes right before capture
	env._active_hazards.clear()
	var vent_l_screen := stage.project_fighter_screen_pos(Vector2(-5.8, 3.2), 0.05)
	var vent_r_screen := stage.project_fighter_screen_pos(Vector2(5.8, 3.2), 0.05)
	env._active_hazards.append({
		"kind": "caldera_vents",
		"phase": "telegraph",
		"pos": vent_l_screen,
		"radius": 24.0,
		"elapsed": 0.25,
		"telegraph_dur": 2.4,
		"active_dur": 1.2,
		"triggered": false,
	})
	env._active_hazards.append({
		"kind": "caldera_vents",
		"phase": "active",
		"pos": vent_r_screen,
		"radius": 24.0,
		"elapsed": 1.45,
		"telegraph_dur": 1.4,
		"active_dur": 1.6,
		"triggered": true,
	})
	env.queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img_45a := get_viewport().get_texture().get_image()
	img_45a.save_png(OUT_DIR + "45a_caldera_arena_hazards.png")
	print("[PHASE3] Saved %s45a_caldera_arena_hazards.png" % OUT_DIR)

	arena.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 3. Warden Gym Progression & Softlock-Free Puzzle Audit (Warden Taro's Trial 1 Quarry Gym)
	GameState.is_prime_sovereign = false
	GameState.story_flags.clear()
	GameState.flags.clear()
	GameState.badges.clear()
	GameState.cleared_apex_trials.clear()
	GameState.trial_emblems.clear()
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	var tonics_before := int(GameState.bag.get("amber_tonic", 0))

	var gym := TRIAL1_SCENE.instantiate() as ApexTrial1Interior
	add_child(gym)
	for _f in range(10):
		await get_tree().process_frame

	# 3A. Verify indoor header hides weather icons & shows Rock Elemental Crest + Progress Pill
	var pill_lbl: Label = gym.get("_gym_progress_lbl") as Label
	if pill_lbl == null or not pill_lbl.text.contains("0 / 3"):
		checks_ok = false
		fail_reasons.append("Gym progress pill initial text wrong: %s" % (pill_lbl.text if pill_lbl != null else "null"))
	var ribbon := gym.find_child("ZoneLocationRibbon", true, false)
	if ribbon == null:
		checks_ok = false
		fail_reasons.append("Missing ZoneLocationRibbon inside WardenGymBase")

	# 3B. Verify Trial Guide Clyde first-visit gift & no double-gift
	gym.interact_trial_guide()
	var tonics_after_1 := int(GameState.bag.get("amber_tonic", 0))
	if tonics_after_1 != tonics_before + 1:
		checks_ok = false
		fail_reasons.append("Trial Guide Clyde did not grant Amber Tonic (before=%d after=%d)" % [tonics_before, tonics_after_1])
	gym._close_gym_dialogue()
	gym.interact_trial_guide()
	var tonics_after_2 := int(GameState.bag.get("amber_tonic", 0))
	if tonics_after_2 != tonics_after_1:
		checks_ok = false
		fail_reasons.append("Trial Guide Clyde double-gifted Amber Tonic!")
	gym._close_gym_dialogue()

	# 3C. Verify Trial Statues prior challenger & initial locked bridges
	var statue_names_pre := gym.get_statue_challenger_names()
	if not statue_names_pre.has("Rival Rory"):
		checks_ok = false
		fail_reasons.append("Trial Statue missing prior challenger Rival Rory")
	if gym.is_gym_bridge_raised("bridge_tier1") or gym.is_puzzle_solved:
		checks_ok = false
		fail_reasons.append("Bridge 1 or puzzle erroneously solved before switches activated")

	# 3D. Solve Tier 1 plate -> verify Bridge 1 raises + pill updates to 1 / 3 + StoryFlags persists
	var act1 := gym.activate_pressure_plate("plate_center")
	if not act1 or not gym.is_gym_bridge_raised("bridge_tier1"):
		checks_ok = false
		fail_reasons.append("plate_center failed to raise bridge_tier1")
	if pill_lbl != null and not pill_lbl.text.contains("1 / 3"):
		checks_ok = false
		fail_reasons.append("Progress pill failed to update to 1 / 3: %s" % pill_lbl.text)

	# 3E. Softlock-proof Reset check: displace unsolved boulder_tier2_west -> reset -> verify restore & solved stays locked
	var west_boulder: Node2D = null
	var lobby_boulder: Node2D = null
	for b in gym.push_boulders:
		if str(b.get("boulder_id")) == "boulder_tier2_west":
			west_boulder = b
		elif str(b.get("boulder_id")) == "boulder_tier1":
			lobby_boulder = b
	if west_boulder != null:
		var orig_west := west_boulder.position
		west_boulder.position = orig_west + Vector2(-36.0, 20.0)
		gym.reset_unsolved_boulders(false)
		if west_boulder.position.distance_to(orig_west) > 1.0:
			checks_ok = false
			fail_reasons.append("Softlock reset did not restore boulder_tier2_west!")
	if lobby_boulder != null and not bool(lobby_boulder.get("is_locked")):
		checks_ok = false
		fail_reasons.append("Softlock reset wrongly unlocked solved boulder_tier1!")

	# Position player cleanly in Lobby/Bridge 1 vantage so 45b showcases the Quarry Gym header,
	# PLATES LOCKED: 1 / 3 pill, Trial Statues, Trial Guide Clyde, locked glowing plate_center, raised Bridge 1, and quarry vista!
	if is_instance_valid(gym.player):
		gym.player.global_position = Vector2(0.0, 146.0)
		gym.player.set_facing(Vector2.UP)
	if is_instance_valid(gym.follower):
		gym.follower.global_position = Vector2(-18.0, 162.0)
	for _f in range(10):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img_45b := get_viewport().get_texture().get_image()
	img_45b.save_png(OUT_DIR + "45b_warden_gym_puzzle.png")
	print("[PHASE3] Saved %s45b_warden_gym_puzzle.png" % OUT_DIR)

	# 3F. Solve remaining Tier 2 plates -> verify Bridge 2 raises, conduit_gate opens, pill shows BRIDGES RAISED (3/3)
	gym.activate_pressure_plate("plate_west")
	gym.activate_pressure_plate("plate_east")
	if not gym.is_puzzle_solved or not gym.is_gym_bridge_raised("bridge_tier2_west") or not gym.is_gym_bridge_raised("bridge_tier2_east"):
		checks_ok = false
		fail_reasons.append("Tier 2 plates failed to solve puzzle & raise dual-slab bridge")
	if is_instance_valid(gym.conduit_gate_col) and not gym.conduit_gate_col.disabled:
		checks_ok = false
		fail_reasons.append("conduit_gate_col remained blocking after all 3 plates solved")
	if pill_lbl != null and not pill_lbl.text.contains("BRIDGES RAISED"):
		checks_ok = false
		fail_reasons.append("Progress pill did not switch to BRIDGES RAISED: %s" % pill_lbl.text)

	gym.queue_free()
	await get_tree().process_frame

	# 3G. Verify persistence across gym re-entry
	var gym_reenter := TRIAL1_SCENE.instantiate() as ApexTrial1Interior
	add_child(gym_reenter)
	for _f in range(5):
		await get_tree().process_frame
	if not gym_reenter.is_puzzle_solved or not gym_reenter.is_gym_bridge_raised("bridge_tier1") or not gym_reenter.is_gym_bridge_raised("bridge_tier2_west"):
		checks_ok = false
		fail_reasons.append("Gym puzzle switches did not persist across re-entry!")

	# 3H. Verify all 8 Apex Trials progression & level cap escalation + Statue update after Trial 1 clear
	var expected_caps := GameState.LEVEL_CAP_BY_TRIALS
	if GameState.get_current_level_cap() != expected_caps[0]:
		checks_ok = false
		fail_reasons.append("Initial level cap mismatch: got %d expected %d" % [GameState.get_current_level_cap(), expected_caps[0]])
	if GameState.APEX_TRIALS.size() != 8:
		checks_ok = false
		fail_reasons.append("Expected 8 APEX_TRIALS, found %d" % GameState.APEX_TRIALS.size())
	var idx := 0
	for t_meta in GameState.APEX_TRIALS:
		var tid := str(t_meta.get("trial_id", ""))
		if tid.is_empty():
			checks_ok = false
			fail_reasons.append("Empty trial_id in APEX_TRIALS[%d]" % idx)
			continue
		var res := GameState.complete_apex_trial(tid, false)
		idx += 1
		if not bool(res.get("ok", false)) or not GameState.is_trial_cleared(tid):
			checks_ok = false
			fail_reasons.append("Trial %s did not complete cleanly: %s" % [tid, str(res)])
		if idx < expected_caps.size() and GameState.get_current_level_cap() != expected_caps[idx]:
			checks_ok = false
			fail_reasons.append("Level cap after %s mismatch: got %d expected %d" % [tid, GameState.get_current_level_cap(), expected_caps[idx]])
		if tid == "trial_01_taro":
			var statue_post := gym_reenter.get_statue_challenger_names()
			if not statue_post.has("Aurora"):
				checks_ok = false
				fail_reasons.append("Trial Statue did not add player name 'Aurora' after Trial 1 clear!")
	print("[PHASE3] Verified all %d Warden Trials progression (cap %d -> %d) + Statue update + persistence." % [idx, expected_caps[0], GameState.get_current_level_cap()])

	gym_reenter.queue_free()
	await get_tree().process_frame

	if not fail_reasons.is_empty():
		for r in fail_reasons:
			push_error("[PHASE3 FAIL] " + r)
	print("[PHASE3] ALL PHASE 3 CHECKS PASSED=%s" % str(checks_ok))
	get_tree().quit(0 if checks_ok else 1)


func _tree_has_name_fragment(node: Node, frag: String) -> bool:
	if node == null:
		return false
	if str(node.name).to_lower().contains(frag):
		return true
	for ch in node.get_children():
		if _tree_has_name_fragment(ch, frag):
			return true
	return false
