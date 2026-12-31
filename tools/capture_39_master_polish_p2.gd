extends Node

## Master Polish Pass (Part 2) Full Verification & Visual Capture Harness:
##  - Runs BootValidator (0 errors)
##  - Captures:
##      37a_battle_1v1_polish.png (1v1 Grassy Arena + Rival Vex)
##      37b_battle_2v2_polish.png (2v2 Grassy Arena + Scout Twins)
##      37c_ochre_basin_taro_arena.png (Warden Taro Trial #1 Ochre Basin HD-2D Arena)
##      38a_fusion_preview_polish.png (Resonance Splicer Fusion Preview)
##      39a_paleodex_overhaul.png (Paleodex Era Tabs + BASE/PRIMAL + Segmented Stats + Lore)
##      39b_trophy_room_overhaul.png (Trophy Room 2x4 Pedestals + Bottom Milestone Strip)
##  - Verifies CombatJuice shader/hitstop, battle_dialogue.json hooks,
##    BattleTowerManager Sudden Death & Draft/Rental telemetry, and Extinction Mode vault!

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check"


func _ready() -> void:
	var win := get_window()
	if win != null:
		win.size = Vector2i(1152, 720)
	await get_tree().process_frame
	await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(OUT_DIR)

	var bv: Dictionary = BootValidator.run_validation(false)
	var bv_errs: int = int(bv.get("error_count", 1))
	print("[CAPTURE39] BootValidator: %d errors (%d checks)" % [bv_errs, int(bv.get("checks_run", 0))])

	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_a"
	if TrainerSettings != null:
		TrainerSettings.set_active_player_style("scout_a", false)
	GameState.clear_weather()
	GameState.story_flags["battle_tutorial_complete"] = true
	GameState.story_flags["battle_tutorial_completed"] = true
	GameState.active_battle_overworld_weather = "clear"
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(14.5, true)

	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene

	# --- 1) 1v1 BATTLE POLISH (37a_battle_1v1_polish.png) ---
	GameState.select_starter("kindlony", false)
	var p1 := GameState.create_starter_instance("kindlony", 7)
	p1["caught_ball_id"] = "poke_ball"
	p1["moves"] = ["scratch", "growl", "ember", "quick_attack"]
	var p2 := GameState.create_creature("trilobug", 6)
	p2["caught_ball_id"] = "poke_ball"
	GameState.party = [p1, p2]

	var vex_enc := Route1RivalVexEncounter.new()
	var vex_ctx := vex_enc.build_battle_context()
	vex_enc.free()
	vex_ctx["field_effect_id"] = FieldEffectManager.FIELD_GRASSY
	GameState.pending_battle_context = vex_ctx.duplicate(true)

	var arena1 := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena1)
	for _i in range(8):
		await get_tree().process_frame

	var vex_dlg_se := arena1.trigger_battle_dialogue_mid("on_player_super_effective")
	var vex_dlg_pg := arena1.trigger_battle_dialogue_mid("on_player_perfect_guard")
	var juice_ok := (
		is_instance_valid(arena1.combat_juice)
		and CombatJuice.get_combat_juice_shader_2d() != null
		and CombatJuice.get_combat_juice_shader_3d() != null
		and is_instance_valid(arena1._player_sprite)
		and arena1._player_sprite.material is ShaderMaterial
	)
	arena1.combat_juice.impact_standard(null)
	var trauma_after_std := arena1.combat_juice.get_trauma()

	if is_instance_valid(arena1.player_battler):
		arena1.player_battler.primal_charge = 64.0
		arena1.player_battler.primal_charge_changed.emit(64.0, false)
		arena1.player_battler._move_cooldowns["ember"] = 3.9
		arena1.player_battler._move_cooldown_max["ember"] = 5.0
	GameState.clear_weather()
	arena1.battle_hud.set_overworld_weather_badge("clear")
	arena1.enqueue_battle_toast("")
	arena1.enqueue_battle_toast("Rival Rory sent out Finnyx (Lv.7)!", Color("#1A1B20"), Color("#8C6239"), Color("#F6EED9"), 4.0)
	arena1._refresh_pb_control_buttons()
	arena1.battle_hud.refresh_type_effectiveness_badges()
	arena1.battle_hud.refresh_move_buttons()
	if is_instance_valid(arena1._hud_plates_canvas):
		arena1._hud_plates_canvas.queue_redraw()
	for _j in range(5):
		await get_tree().process_frame
	if is_instance_valid(arena1.player_battler):
		arena1.player_battler._move_cooldowns["ember"] = 3.9
	arena1.battle_hud.refresh_move_buttons()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/37a_battle_1v1_polish.png" % OUT_DIR)
	arena1.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- 2) 2v2 BATTLE POLISH (37b_battle_2v2_polish.png) ---
	GameState.party = [
		GameState.create_creature("kindlony", 16),
		GameState.create_creature("finnyx", 15),
		GameState.create_creature("cycylo", 15),
	]
	GameState.party[0]["moves"] = ["ember", "flame_charge", "quick_attack", "flamethrower"]
	GameState.pending_battle_context = {
		"mode": "trainer",
		"battle_format": BattleConfig.BattleFormat.DOUBLES_2V2,
		"trainer_id": "scout_twins_verify",
		"trainer_name": "Scout Twins",
		"zone_id": "route_1",
		"habitat_id": "cycad_trail",
		"arena_theme": "meadow_clearing",
		"lighting_preset": "DAYLIGHT_MORNING",
		"show_spectators": false,
		"arena_mode": "natural",
		"field_effect_id": FieldEffectManager.FIELD_GRASSY,
		"party_roster": [GameState.create_creature("trilobug", 14), GameState.create_creature("tricerock", 14)],
	}
	var arena2 := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena2)
	for _k in range(8):
		await get_tree().process_frame
	arena2.battle_hud.set_overworld_weather_badge("clear")
	arena2.battle_hud.set_field_effect(FieldEffectManager.FIELD_GRASSY, false)
	arena2.enqueue_battle_toast("")
	arena2.enqueue_battle_toast("Scout Twins challenged you to a 2v2! (Trilobug & Basaltrike)", Color("#1A1B20"), Color("#8C6239"), Color("#F6EED9"), 4.0)
	if is_instance_valid(arena2.player_battler):
		arena2.player_battler.primal_charge = 54.0
		arena2.player_battler._move_cooldowns["flamethrower"] = 3.9
		arena2.player_battler._move_cooldown_max["flamethrower"] = 5.0
	if is_instance_valid(arena2.pb_engine):
		arena2.pb_engine.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	arena2._refresh_pb_control_buttons()
	arena2.battle_hud.refresh_type_effectiveness_badges()
	arena2.battle_hud.refresh_move_buttons()
	if is_instance_valid(arena2._hud_plates_canvas):
		arena2._hud_plates_canvas.queue_redraw()
	for _m in range(4):
		await get_tree().process_frame
	if is_instance_valid(arena2.player_battler):
		arena2.player_battler._move_cooldowns["flamethrower"] = 3.9
	arena2.battle_hud.refresh_move_buttons()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/37b_battle_2v2_polish.png" % OUT_DIR)
	arena2.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- 3) WARDEN TARO OCHRE BASIN TRIAL #1 ARENA (37c_ochre_basin_taro_arena.png) ---
	var taro_npc := ApexWardenNPC.new()
	taro_npc.trial_id = "trial_01_taro"
	taro_npc.warden_roster = [
		{ "species_id": "tricerock", "level": 14, "nature": "impish" },
		{ "species_id": "ashenmaw", "level": 16, "nature": "adamant", "held_item": "sitrus_berry" },
	]
	var taro_ctx := taro_npc.build_warden_battle_context(false)
	taro_npc.free()
	GameState.pending_battle_context = taro_ctx.duplicate(true)
	var arena_taro := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena_taro)
	for _t in range(8):
		await get_tree().process_frame
	var ochre_floor_ok := is_instance_valid(arena_taro.hd2d_stage._arena_root.get_node_or_null("OchreBasinHD2DFloor"))
	var taro_dlg_phase := arena_taro.trigger_battle_dialogue_mid("on_phase_shift_50pct")
	var taro_dlg_break := arena_taro.trigger_battle_dialogue_mid("on_apex_part_break")
	var taro_dlg_primal := arena_taro.trigger_battle_dialogue_mid("on_enemy_primal_ready")
	arena_taro.enqueue_battle_toast("")
	arena_taro.enqueue_battle_toast("Warden Monty: \"%s\"" % taro_dlg_phase, Color("#1A1B20"), Color("#F4A236"), Color("#FFF4D4"), 4.0)
	if is_instance_valid(arena_taro.pb_engine) and not arena_taro.pb_engine.enemy_fighters.is_empty():
		arena_taro.pb_engine.enemy_fighters[0].set_boss_rage_intensity(0.85)
	for _t2 in range(4):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/37c_ochre_basin_taro_arena.png" % OUT_DIR)
	arena_taro.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- 4) RESONANCE SPLICER FUSION PREVIEW (38a_fusion_preview_polish.png) ---
	var mon_a := GameState.create_creature("tidalyx", 24)
	var mon_b := GameState.create_creature("pyrodon", 24)
	GameState.party = [mon_a, mon_b]
	var splicer := FusionPreviewUI.new()
	add_child(splicer)
	splicer.setup_pair(0, 1)
	for _s in range(6):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/38a_fusion_preview_polish.png" % OUT_DIR)
	splicer.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- 5) PALEODEX OVERHAUL (39a_paleodex_overhaul.png) ---
	for sp in ["kindlony", "pyrodon", "finnyx", "tidalyx", "cycylo", "verdalo", "trilobug", "tricerock", "ashenmaw", "microrapt"]:
		GameState.mark_species_seen(sp, false)
		GameState.mark_species_caught(sp, false)
	var dex := PaleodexPopup.new()
	add_child(dex)
	for _d in range(5):
		await get_tree().process_frame
	dex.set_primal_preview(false)
	dex._select_species("kindlony", false)
	for _d2 in range(4):
		await get_tree().process_frame
	var dex_ok := (
		dex.find_child("DexEraTab_ALL", true, false) != null
		and dex.find_child("DexEraTab_TRIASSIC", true, false) != null
		and dex.find_child("DexEraTab_JURASSIC", true, false) != null
		and dex.find_child("DexEraTab_CRETACEOUS", true, false) != null
		and dex.find_child("DexEraTab_FUSIONS", true, false) != null
		and dex.find_child("DexBaseFormButton", true, false) != null
		and dex.find_child("DexPrimalFormButton", true, false) != null
		and dex.find_child("PaleodexSegmentedStatsBox", true, false) != null
		and dex.find_child("PaleodexLoreBox", true, false) != null
	)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/39a_paleodex_overhaul.png" % OUT_DIR)
	dex.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- 6) TROPHY ROOM OVERHAUL (39b_trophy_room_overhaul.png) ---
	GameState.cleared_apex_trials = ["trial_01_taro", "trial_02_mirei", "trial_03_garrick"]
	GameState.tower_best_streak = 14
	GameState.battle_points = 185
	var trophy := EpochMedalsPopup.new()
	add_child(trophy)
	for _tr in range(5):
		await get_tree().process_frame
	var trophy_ok := (
		trophy.find_child("TrophyTab_APEX_CRESTS", true, false) != null
		and trophy.find_child("TrophyTab_BATTLE_TOWER", true, false) != null
		and trophy.find_child("ApexCrests2x4Grid", true, false) != null
		and trophy.find_child("TrialCrestPlinth_1", true, false) != null
		and trophy.find_child("TrialCrestPlinth_8", true, false) != null
		and trophy.find_child("BattleTowerStreakPlaque", true, false) != null
		and trophy.find_child("ExtinctionSurvivorPlaque", true, false) != null
	)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/39b_trophy_room_overhaul.png" % OUT_DIR)
	trophy.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- 7) BATTLE TOWER RULES & EXTINCTION MODE VERIFICATION ---
	var btm := BattleTowerManager.new()
	add_child(btm)
	var sd_res := btm.start_sudden_death_run([], false, "singles_1v1")
	GameState.party[0]["hp"] = 37
	btm.prepare_next_round_context()
	btm.on_round_won(false)
	var sd_no_heal_ok := bool(sd_res.get("ok", false)) and int(GameState.party[0].get("hp", 0)) == 37 and str(GameState.tower_run.get("mode", "")) == "sudden_death" and int(GameState.tower_run.get("streak", 0)) == 1
	btm.end_tower_run("verify", false)

	var dr_res := btm.start_draft_rental_run("singles_1v1", 0)
	var dr_conf := btm.confirm_factory_draft([0, 1, 2], false)
	btm.prepare_factory_round_context()
	var dr_win := btm.on_factory_round_won(0, 0, false)
	var dr_ok := int(dr_res.get("pool_size", 0)) == 6 and bool(dr_conf.get("ok", false)) and bool(dr_win.get("ok", false)) and str(GameState.tower_run.get("mode", "")) == "draft_rental" and int(GameState.tower_run.get("swaps_made", 0)) == 1
	btm.end_factory_run("verify", false)
	btm.queue_free()

	var saved_ext := GameState.extinction_mode_enabled
	var saved_vault := GameState.amber_memorial_vault.duplicate(true)
	GameState.extinction_mode_enabled = true
	GameState.amber_memorial_vault.clear()
	var ext_mon := GameState.create_creature("kindlony", 10)
	GameState.party = [ext_mon]
	GameState.pending_battle_context = { "mode": "wild", "habitat_id": "cycad_trail", "arena_theme": "meadow_clearing" }
	var ext_arena := arena_ps.instantiate() as ArenaBattleScene
	ext_arena.blackout_perform_scene_change = false
	add_child(ext_arena)
	for _ex in range(4):
		await get_tree().process_frame
	var f_rec := ext_arena._on_player_unit_fainted(GameState.party[0], 0)
	var ext_ok := bool(GameState.party[0].get("is_extinct", false)) and not f_rec.is_empty() and GameState.amber_memorial_vault.size() == 1
	ext_arena.queue_free()
	GameState.extinction_mode_enabled = saved_ext
	GameState.amber_memorial_vault = saved_vault

	var checks := {
		"boot_validator_zero_errors": bv_errs == 0,
		"combat_juice_shader_and_trauma": juice_ok and trauma_after_std >= 0.14,
		"battle_dialogue_vex_and_taro": not vex_dlg_se.is_empty() and not vex_dlg_pg.is_empty() and not taro_dlg_phase.is_empty() and not taro_dlg_break.is_empty() and not taro_dlg_primal.is_empty(),
		"ochre_basin_hd2d_floor": ochre_floor_ok,
		"paleodex_overhaul_widgets": dex_ok,
		"trophy_room_overhaul_widgets": trophy_ok,
		"battle_tower_sudden_death_no_heal": sd_no_heal_ok,
		"battle_tower_draft_rental_telemetry": dr_ok,
		"extinction_unit_faint_to_vault": ext_ok,
	}
	var failed: Array[String] = []
	for k in checks.keys():
		if not bool(checks[k]):
			failed.append(k)
	print("[CAPTURE39] Checks: %s" % JSON.stringify(checks))
	if failed.is_empty():
		print("[CAPTURE39] ALL CHECKS PASSED!")
		get_tree().quit(0)
	else:
		push_error("[CAPTURE39] FAILED CHECKS: %s" % ", ".join(failed))
		get_tree().quit(1)
