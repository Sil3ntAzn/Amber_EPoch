extends Node

## Comprehensive Automated Verification & Live-GPU Screenshot Suite for Classic Pokémon Turn-Based Mode (v1.8.31)
## Usage:
##   Headless full mechanics suite:
##     godot --headless --path . res://tools/verify_classic_turn_based_battle.tscn
##   Live-GPU visual capture suite:
##     godot --path . res://tools/verify_classic_turn_based_battle.tscn -- --capture-gpu

const ARENA_SCENE_PATH := "res://scenes/arena_battle.tscn"
const SCREENSHOT_DIR := "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/scratch/turn_based_qc"

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _capture_gpu: bool = false
var _saved_battle_style: String = "realtime"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--capture-gpu":
			_capture_gpu = true
	if TrainerSettings != null:
		_saved_battle_style = TrainerSettings.battle_style
	call_deferred("_run_all")


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		_failures.append(label)
		printerr("[FAIL] %s" % label)


func _wait_frames(n: int = 3) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _make_test_party() -> void:
	GameState.party.clear()
	var m1: Dictionary = GameState.create_creature("tidalyx", 28)
	m1["moves"] = ["water_gun", "quick_attack", "growl", "surf"]
	m1["ability"] = "torrent"
	var m2: Dictionary = GameState.create_creature("pyrodon", 28)
	m2["moves"] = ["flamethrower", "will_o_wisp", "protect", "crunch"]
	m2["ability"] = "blaze"
	var m3: Dictionary = GameState.create_creature("verdalo", 28)
	m3["moves"] = ["vine_whip", "energy_ball", "recover", "toxic"]
	m3["ability"] = "overgrow"
	GameState.party.append(m1)
	GameState.party.append(m2)
	GameState.party.append(m3)
	GameState.bag["potion"] = 5
	GameState.bag["amber_orb"] = 10
	GameState.bag["poke_ball"] = 10
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.set_flag("battle_tutorial_completed", true)
	GameState.defer_post_battle_popups = true


func _spawn_arena(ctx: Dictionary, turn_based: bool = true) -> ArenaBattleScene:
	if TrainerSettings != null:
		TrainerSettings.set_battle_style("turn_based" if turn_based else "realtime", false)
	GameState.pending_battle_context = ctx.duplicate(true)
	var packed := ResourceLoader.load(ARENA_SCENE_PATH) as PackedScene
	var arena := packed.instantiate() as ArenaBattleScene
	arena.show_level_up_ui = false
	arena.animate_capture_sequence = false
	arena.blackout_perform_scene_change = false
	arena.perform_exit_scene_change = false
	add_child(arena)
	await _wait_frames(4)
	if is_instance_valid(arena.classic_turn_controller):
		arena.classic_turn_controller.instant_turn_pacing = not _capture_gpu
	return arena


func _despawn_arena(arena: ArenaBattleScene) -> void:
	if is_instance_valid(arena):
		arena.queue_free()
	await _wait_frames(3)


func _wait_turn_done(ctrl: ClassicTurnBattleController, max_frames: int = 240) -> void:
	var deadline := Time.get_ticks_msec() + maxi(6000, max_frames * 17)
	while is_instance_valid(ctrl) and Time.get_ticks_msec() < deadline:
		if not ctrl.is_executing_turn and not ctrl.arena_scene._faint_transition_in_progress:
			break
		await get_tree().process_frame
	await _wait_frames(2)


func _save_shot(filename: String) -> void:
	if not _capture_gpu:
		return
	DirAccess.make_dir_recursive_absolute(SCREENSHOT_DIR)
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var out_path := SCREENSHOT_DIR.path_join(filename)
		var err := img.save_png(out_path)
		_check(err == OK, "GPU screenshot saved: %s (%dx%d)" % [filename, img.get_width(), img.get_height()])
	else:
		_check(false, "GPU screenshot capture failed: %s" % filename)


func _run_all() -> void:
	print("=== Classic Pokémon Turn-Based Mode Verification (capture_gpu=%s) ===" % str(_capture_gpu))
	if _capture_gpu:
		await _run_gpu_capture_flow()
	else:
		await _test_settings_and_options_ui()
		await _test_wild_boot_and_idle_no_dot()
		await _test_fight_priority_stats_pp_and_burn()
		await _test_classic_protect_and_realtime_state()
		await _test_bag_potion_and_ball_capture()
		await _test_voluntary_switch_and_forced_faint_switch()
		await _test_double_knockout_replacements()
		await _test_realtime_results_freeze()
		await _test_trainer_withdrawal()
		await _test_run_wild_and_trainer_refusal()
		await _test_multi_mon_trainer_and_wild_ko()
		await _test_doubles_2v2_turn_based()
		await _test_live_mid_battle_toggle()
		await _test_dojo_growth()
		await _test_guardian_health()

	# Restore original battle style without overwriting user's saved settings file
	if TrainerSettings != null:
		TrainerSettings.set_battle_style(_saved_battle_style, false)

	print("=== SUMMARY: %d PASSED / %d FAILED ===" % [_passed, _failed])
	if _failed > 0:
		for f in _failures:
			printerr("  FAILED: %s" % f)
		get_tree().quit(1)
	else:
		get_tree().quit(0)


func _test_settings_and_options_ui() -> void:
	print("--- T1: Settings, OptionsMenu & TrainerSettingsPopup toggles ---")
	TrainerSettings.set_battle_style("realtime", false)
	_check(not TrainerSettings.is_turn_based_battle(), "T1.1 Default/realtime reports is_turn_based_battle == false")
	TrainerSettings.toggle_battle_style(false)
	_check(TrainerSettings.is_turn_based_battle(), "T1.2 toggle_battle_style switches to turn_based")
	TrainerSettings.set_battle_style("invalid_garbage", false)
	_check(TrainerSettings.battle_style == "realtime", "T1.3 Invalid battle_style safely falls back to realtime")
	TrainerSettings.set_battle_style("turn_based", false)

	var opt := OptionsMenu.new()
	add_child(opt)
	opt.open_on_tab(OptionsMenu.Tab.GAMEPLAY)
	await _wait_frames(2)
	_check(opt.visible, "T1.4 OptionsMenu instantiated cleanly in turn_based mode")
	# Check that OptionsMenu displays Classic Turn-Based in BOTH Gameplay & Battle tabs!
	var found_tb_gp := false
	for nd in opt.find_children("*", "Label", true, false) + opt.find_children("*", "Button", true, false):
		if "text" in nd and str(nd.get("text")).to_lower().contains("turn-based"):
			found_tb_gp = true
			break
	opt.open_on_tab(OptionsMenu.Tab.BATTLE)
	await _wait_frames(2)
	var found_tb_bat := false
	for nd in opt.find_children("*", "Label", true, false) + opt.find_children("*", "Button", true, false):
		if "text" in nd and str(nd.get("text")).to_lower().contains("turn-based"):
			found_tb_bat = true
			break
	_check(found_tb_gp and found_tb_bat, "T1.5 OptionsMenu shows 'Classic Turn-Based' in both Gameplay & Battle tabs")
	opt.queue_free()

	var ts_pop := TrainerSettingsPopup.new()
	add_child(ts_pop)
	await _wait_frames(2)
	var found_ts_btn := false
	for nd in ts_pop.find_children("*", "Button", true, false):
		var b := nd as Button
		if b != null and b.text.to_upper().contains("CLASSIC TURN-BASED"):
			found_ts_btn = true
			break
	_check(found_ts_btn, "T1.6 TrainerSettingsPopup shows 'BATTLE STYLE: CLASSIC TURN-BASED'")
	ts_pop.queue_free()
	await _wait_frames(2)


func _check_staging(arena: ArenaBattleScene) -> void:
	var stage := arena.hd2d_stage
	var left := 0.0
	var right := 384.0
	for team in [arena.pb_engine.player_fighters, arena.pb_engine.enemy_fighters]:
		var ally: bool = team[0].is_player()
		var prev := -100.0
		for rig in team:
			var foot := stage.project_fighter_screen_pos(rig.arena_pos_xz, 0.0)
			var head := stage.project_fighter_screen_pos(rig.arena_pos_xz, 2.7)
			_check(foot.y < 165 and head.y > 34 and foot.x > 26 and foot.x < 358, "Classic battler clears HUD at %s" % foot)
			_check(foot.x - prev > 54, "Classic teammates have separate silhouettes")
			prev = foot.x
			if ally:
				left = maxf(left, foot.x)
			else:
				right = minf(right, foot.x)
	_check(right - left > 80, "Readable lane between classic teams")


func _test_wild_boot_and_idle_no_dot() -> void:
	print("--- T2: Wild Battle Boot & Zero Real-Time Wall-Clock Drift ---")
	_make_test_party()
	var arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "pyrodon",
		"level": 24,
		"is_simulated": true,
	}, true)
	var ctrl := arena.classic_turn_controller
	_check(arena.is_turn_based_mode(), "T2.1 Arena boots in Classic Turn-Based Mode")
	_check(ctrl != null and ctrl.active and ctrl.visible, "T2.2 ClassicTurnBattleController active & visible")
	_check(ctrl.menu_state == ClassicTurnBattleController.MenuState.MAIN, "T2.3 Initial menu state is MAIN (FIGHT/BAG/POKéMON/RUN)")
	_check(not arena.pb_engine.battle_active, "T2.4 Real-time PBRankedArenaEngine is paused")
	_check(arena.player_battler.turn_based_mode and arena.enemy_battler.turn_based_mode, "T2.5 Both battlers flagged turn_based_mode=true")
	_check(arena.battle_hud.turn_based_mode_active and arena.battle_hud.turn_based_turn_number == 1, "T2.6 BattleHUD shows TURN 1 classic header")
	_check(arena._battle_style_btn != null and arena._battle_style_btn.text == "TB", "T2.7 Top-right toggle pill shows 'TB'")
	var fighter := arena.pb_engine.get_focused_player_fighter()
	_check(not fighter.can_activate_guard() and not fighter.can_activate_dodge() and not arena._guard_btn.is_visible_in_tree() and not arena._dodge_btn.is_visible_in_tree(), "T2.9 Classic hides and disables timed defenses")

	_check_staging(arena)
	# Reproduce the first Volt Gym turn with menu time longer than a weather cycle.
	var env := arena.arena_environment
	var pair: Array[ArenaBattler] = [arena.player_battler, arena.enemy_battler]
	env.trigger_trial_hazard_preset("storm_conduits", pair)
	env.apply_overworld_weather("amber_storm", pair)
	var before := [pair[0].hp, pair[1].hp, pair[0].stat_stages.duplicate(), pair[1].stat_stages.duplicate()]
	for i in 900:
		env._process(1.0 / 60.0)
	_check(before == [pair[0].hp, pair[1].hp, pair[0].stat_stages, pair[1].stat_stages], "Classic first turn never loses HP or Speed to arena timers")
	_check(env.get_active_hazard_count() == 0 and env.spawn_hazard_event("storm_conduits").is_empty(), "No real-time hazard telegraphs in classic menus")

	# Inflict Burn and idle 20 physics frames — real-time DoT MUST NOT tick while player is thinking!
	arena.player_battler.status = ArenaBattler.StatusCondition.BURN
	var hp_before := arena.player_battler.hp
	for _i in range(20):
		await get_tree().physics_frame
	_check(arena.player_battler.hp == hp_before, "T2.8 Zero wall-clock Burn DoT while player thinks in Classic Turn-Based Mode")
	await _despawn_arena(arena)


func _test_classic_protect_and_realtime_state() -> void:
	_make_test_party()
	var arena := await _spawn_arena({"mode": "wild", "species_id": "pyrodon", "level": 24, "is_simulated": true}, true)
	_check(arena._plain_battle_quote("[mood=surprised]Ack!") == "Ack!", "Results strip portrait cues from trainer quotes")
	var attacker := arena.player_battler
	var defender := arena.enemy_battler
	for signature in ["shadow_force", "dragon_ascent"]:
		var played: bool = arena.hd2d_stage.play_cinematic_signature_vfx(signature, Vector2.ZERO, Vector2.ONE, Vector2.RIGHT, Color.WHITE, "", false, defender)
		_check(played and not defender.is_untargetable(), signature + " release does not leave the opponent invulnerable")
	arena.is_roamer_battle = true
	arena._on_enemy_hp_changed_phase_check(25, 100)
	_check(not arena.roamer_escape_telegraph_active and not arena.start_roamer_escape_telegraph(), "Classic roamer has no real-time countdown or parry instructions")
	arena.classic_turn_controller.turn_number = 3
	arena.classic_turn_controller._finish_classic_round()
	_check(arena.classic_turn_controller._default_prompt_text().contains("flee") and not arena._battle_over, "Roamer grants a last action before escape")
	defender.status = ArenaBattler.StatusCondition.SLEEP
	arena.classic_turn_controller._finish_classic_round()
	_check(not arena._battle_over and not arena.classic_turn_controller._roamer_warned, "Sleep cancels the escape")
	defender.status = ArenaBattler.StatusCondition.NONE
	arena.is_roamer_battle = false
	var move := MoveDatabase.get_move("water_gun")
	var baseline := attacker._calculate_move_damage(move, defender, false, 1.0)
	attacker.pb_damage_multiplier = 3.0
	defender.pb_guard_active = true
	defender.pb_perfect_parry_active = true
	defender.pb_whiff_counter_active = true
	var classic_damage := attacker._calculate_move_damage(move, defender, false, 1.0)
	_check(baseline > 0 and classic_damage == baseline, "Classic damage ignores Real-Time Guard, Parry, whiff and Sudden Death")
	var saved_mode := GameState.difficulty_mode
	var ctrl := arena.classic_turn_controller
	GameState.difficulty_mode = "STORY"
	_check(is_equal_approx(ctrl.classic_move_scale(defender, false), 0.60), "Story wild damage")
	arena._battle_context.mode = "trainer"
	_check(is_equal_approx(ctrl.classic_move_scale(defender, false), 0.82), "Story trainer damage")
	_check(is_equal_approx(ctrl.classic_move_scale(defender, true), 0.82 * 0.75), "Story spread scales once")
	GameState.difficulty_mode = "STANDARD"
	_check(is_equal_approx(ctrl.classic_move_scale(defender, false), 1.0), "Standard trainer damage")
	GameState.difficulty_mode = "HARD_MODE"
	_check(is_equal_approx(ctrl.classic_move_scale(defender, false), 1.08), "Hard trainer damage")
	GameState.difficulty_mode = saved_mode
	arena._battle_context.mode = "wild"
	attacker.classic_move_multiplier = ctrl.classic_move_scale(attacker, true)
	_check(attacker._calculate_move_damage(move, defender, false, 1.0) == maxi(1, roundi(0.75 * baseline)), "Player spread reduced independently of guard")
	attacker.classic_move_multiplier = 1.0
	_check(defender.try_activate_protect(MoveDatabase.get_move("protect")), "Classic can select the Protect move")
	var result := attacker.use_move(move, defender)
	_check(bool(result.get("blocked_by_protect", false)) and not bool(result.get("perfect_parry", false)) and int(result.get("damage", -1)) == 0, "Classic Protect blocks the move without resolving a parry")
	await _despawn_arena(arena)


func _test_fight_priority_stats_pp_and_burn() -> void:
	print("--- T3: FIGHT -> Effectiveness, Priority +1, Stat Stages, PP & End-of-Turn Burn ---")
	_make_test_party()
	var arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "pyrodon",
		"level": 24,
		"is_simulated": true,
	}, true)
	var ctrl := arena.classic_turn_controller
	# Make enemy much faster than player so Priority +1 Quick Attack must beat Speed!
	arena.player_battler.spd = 35
	arena.enemy_battler.spd = 180
	arena.player_battler.hp = arena.player_battler.max_hp
	arena.enemy_battler.hp = arena.enemy_battler.max_hp

	# Open FIGHT menu & inspect Water Gun effectiveness badge vs Fire Pyrodon (2x!)
	ctrl._on_main_cmd_pressed(0)
	await _wait_frames(2)
	_check(ctrl.menu_state == ClassicTurnBattleController.MenuState.FIGHT, "T3.1 Pressing FIGHT opens 2x2 Move Grid")
	var eff0 := (ctrl._move_meta[0]["eff"] as Label).text
	_check(eff0 == "2x" or eff0 == "4x!", "T3.2 Water Gun shows super-effective badge ('%s') vs Fire Pyrodon" % eff0)

	# Track who moves first using signal order when player uses Quick Attack (slot 1, Priority +1)
	var qa_mv: MoveVFXData = arena.player_battler.moves[1]
	var qa_pp_before := ctrl.get_current_pp(arena.player_battler, true, 0, qa_mv)
	var enemy_hp_before := arena.enemy_battler.hp
	ctrl._on_move_card_pressed(1)
	await _wait_turn_done(ctrl)
	var qa_pp_after := ctrl.get_current_pp(arena.player_battler, true, 0, qa_mv)
	_check(qa_pp_after == qa_pp_before - 1, "T3.3 Quick Attack consumed 1 PP (%d -> %d)" % [qa_pp_before, qa_pp_after])
	_check(arena.enemy_battler.hp < enemy_hp_before, "T3.4 Quick Attack damaged enemy (%d -> %d)" % [enemy_hp_before, arena.enemy_battler.hp])
	_check(ctrl.turn_number == 2, "T3.5 Turn counter advanced to TURN 2 (got %d)" % ctrl.turn_number)

	# Test Growl (timed_target_debuff in RT -> authentic -1 Atk stage in Turn-Based!)
	var atk_stage_before := int(arena.enemy_battler.stat_stages.get("atk", 0))
	ctrl._on_main_cmd_pressed(0)
	await _wait_frames(1)
	ctrl._on_move_card_pressed(2) # Growl
	await _wait_turn_done(ctrl)
	var atk_stage_after := int(arena.enemy_battler.stat_stages.get("atk", 0))
	_check(atk_stage_after == atk_stage_before - 1, "T3.6 Growl lowered enemy Attack stage by -1 (%d -> %d)" % [atk_stage_before, atk_stage_after])

	# Test End-of-Turn Burn damage tick (1/16 max HP) on enemy!
	arena.enemy_battler.hp = arena.enemy_battler.max_hp
	arena.enemy_battler.status = ArenaBattler.StatusCondition.BURN
	arena.player_battler.hp = arena.player_battler.max_hp
	var e_hp_pre_burn := arena.enemy_battler.hp
	ctrl._on_main_cmd_pressed(0)
	await _wait_frames(1)
	ctrl._on_move_card_pressed(2) # Growl (0 direct damage, so only Burn damages enemy!)
	await _wait_turn_done(ctrl)
	var expected_burn := maxi(1, int(floor(float(arena.enemy_battler.max_hp) / 16.0)))
	_check(arena.enemy_battler.hp == e_hp_pre_burn - expected_burn, "T3.7 End-of-Turn Burn dealt exact 1/16 HP (%d -> %d, burn=%d)" % [e_hp_pre_burn, arena.enemy_battler.hp, expected_burn])
	await _despawn_arena(arena)


func _test_bag_potion_and_ball_capture() -> void:
	print("--- T4: BAG -> Potion Turn Flow & Poké Ball Break-Free + Catch ---")
	_make_test_party()
	var arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "cycylo",
		"level": 18,
		"is_simulated": false,
		"allow_catch": true,
	}, true)
	var ctrl := arena.classic_turn_controller
	# Damage player & open battle bag -> verify 0 real-time medicine cooldown & using Potion advances turn!
	arena.player_battler.hp = maxi(1, arena.player_battler.max_hp - 30)
	arena.player_battler._sync_hp_to_party()
	var bag := arena.open_battle_bag(0)
	await _wait_frames(2)
	_check(bag != null and bag.battle_medicine_cooldown_left <= 0.001, "T4.1 Battle Bag has 0.0s cooldown in Classic Turn-Based Mode")
	var turn_before_pot := ctrl.turn_number
	bag.item_used.emit("potion", 0)
	await _wait_frames(2)
	await _wait_turn_done(ctrl)
	_check(ctrl.turn_number == turn_before_pot + 1, "T4.2 Using a Potion from Bag triggers enemy turn & advances turn (%d -> %d)" % [turn_before_pot, ctrl.turn_number])

	# Throw ball that breaks free -> enemy takes its turn & returns to MAIN!
	arena.player_battler.hp = arena.player_battler.max_hp
	arena.player_battler._sync_hp_to_party()
	arena.force_catch_outcome = -1
	var turn_before_ball := ctrl.turn_number
	ctrl.on_player_ball_broke_free("Amber Orb", arena.enemy_battler.display_name)
	await _wait_turn_done(ctrl)
	_check(ctrl.turn_number == turn_before_ball + 1 and ctrl.menu_state == ClassicTurnBattleController.MenuState.MAIN, "T4.3 Ball break-free lets wild Pokémon take its turn & returns to MAIN (turn=%d->%d state=%d php=%d)" % [turn_before_ball, ctrl.turn_number, ctrl.menu_state, arena.player_battler.hp])

	# Guaranteed Catch -> classic turn dock hides cleanly & battle ends!
	arena.force_catch_outcome = 1
	arena.throw_capture_orb("amber_orb")
	await _wait_frames(4)
	_check(arena._battle_over and not ctrl.visible, "T4.4 Successful Catch ends battle & hides Classic Turn dock cleanly")
	await _despawn_arena(arena)


func _test_voluntary_switch_and_forced_faint_switch() -> void:
	print("--- T5: POKéMON -> Voluntary Switch (PP preserved) & Forced Faint Switch ---")
	_make_test_party()
	var arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "cycylo",
		"level": 22,
		"is_simulated": true,
	}, true)
	var ctrl := arena.classic_turn_controller
	# Spend 1 PP on Water Gun for Slot 0 (Tidalyx)
	var wg_mv: MoveVFXData = arena.player_battler.moves[0]
	var wg_pp_init := ctrl.get_current_pp(arena.player_battler, true, 0, wg_mv)
	ctrl._on_main_cmd_pressed(0)
	await _wait_frames(1)
	ctrl._on_move_card_pressed(0)
	await _wait_turn_done(ctrl)
	var wg_pp_spent := ctrl.get_current_pp(arena.player_battler, true, 0, wg_mv)
	_check(wg_pp_spent == wg_pp_init - 1, "T5.1 Slot 0 Water Gun PP spent (%d -> %d)" % [wg_pp_init, wg_pp_spent])

	# Open POKéMON menu & voluntarily switch to Slot 1 (Pyrodon)
	ctrl._on_main_cmd_pressed(2)
	await _wait_frames(2)
	_check(ctrl.menu_state == ClassicTurnBattleController.MenuState.PARTY and ctrl._party_cancel_btn.visible, "T5.2 Voluntary POKéMON menu opens with Cancel button")
	ctrl._on_party_slot_chosen(1)
	await _wait_turn_done(ctrl)
	_check(arena.player_battler.species_id == "pyrodon" and arena._active_party_idx == 1, "T5.3 Voluntary switch brought out Pyrodon (party idx 1)")

	# Switch back to Slot 0 (Tidalyx) -> verify PP was preserved across switches!
	ctrl._on_main_cmd_pressed(2)
	await _wait_frames(1)
	ctrl._on_party_slot_chosen(0)
	await _wait_turn_done(ctrl)
	var wg_pp_preserved := ctrl.get_current_pp(arena.player_battler, true, 0, arena.player_battler.moves[0])
	_check(arena.player_battler.species_id == "tidalyx" and wg_pp_preserved == wg_pp_spent, "T5.4 Switching back preserved exact PP (%d)" % wg_pp_preserved)

	# Forced Faint Switch when active player Pokémon faints!
	arena.player_battler.hp = 1
	arena.player_battler._sync_hp_to_party()
	arena.player_battler.hp = 0
	arena.player_battler.state = ArenaBattler.State.FAINT
	arena.player_battler._sync_hp_to_party()
	arena.player_battler.fainted.emit(arena.player_battler)
	var deadline := Time.get_ticks_msec() + 3500
	while not ctrl.is_forced_faint_switch() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	_check(ctrl.menu_state == ClassicTurnBattleController.MenuState.PARTY and ctrl._forced_faint_switch and not ctrl._party_cancel_btn.visible, "T5.5 Player faint opens mandatory Forced Faint Switch menu (no cancel)")
	ctrl._on_party_slot_chosen(2) # Send out Verdalo
	await _wait_turn_done(ctrl)
	_check(arena.player_battler.species_id == "verdalo" and ctrl.menu_state == ClassicTurnBattleController.MenuState.MAIN, "T5.6 Selecting replacement sends out Frillfern & resumes MAIN menu cleanly")
	await _despawn_arena(arena)


func _wait_for_exchange(arena: ArenaBattleScene) -> void:
	for frame in 300:
		if not arena.is_switch_pause_active():
			return
		await get_tree().process_frame
	_check(false, "Send-out animation releases combat")


func _record_exchange() -> void:
	var out := "res://.godot/arenas107/"
	DirAccess.make_dir_recursive_absolute(out)
	for i in 14:
		await _wait_frames(6)
		await RenderingServer.frame_post_draw
		var frame := get_viewport().get_texture().get_image()
		_check(frame.save_png(out + "recall_%02d.png" % i) == OK, "Exchange frame %d" % i)


func _test_trainer_withdrawal() -> void:
	_make_test_party()
	var first := GameState.create_creature("tidalyx", 32)
	first["held_item"] = "focus_sash"
	var arena := await _spawn_arena({
		"mode": "trainer", "trainer_id": "test_swap", "trainer_name": "Rory",
		"party_roster": [first, GameState.create_creature("kindlony", 32)], "is_simulated": true,
	}, false)
	await _wait_for_exchange(arena)
	arena.enemy_battler.hp = 16
	arena.enemy_battler.status = ArenaBattler.StatusCondition.BURN
	arena.enemy_battler.held_item = ""
	if "--recall-frames" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		_record_exchange()
	await arena._on_pb_ai_tactical_swap_requested(1, "counter")
	_check(arena.enemy_battler.species_id == "kindlony" and arena.enemy_battler.hp == arena.enemy_battler.max_hp,
		"Fresh opponents enter with their own HP")
	await _wait_for_exchange(arena)
	await arena._on_pb_ai_tactical_swap_requested(0, "return")
	_check(arena.enemy_battler.species_id == "tidalyx" and arena.enemy_battler.hp == 16 and arena.enemy_battler.status == ArenaBattler.StatusCondition.BURN,
		"Tactical swaps retain prior damage and burn")
	_check(arena.enemy_battler.held_item.is_empty(), "Consumed held item stays gone after a switch")
	_check(arena.get_toast_queue_size() == 0, "No obsolete send-out queued")
	await _despawn_arena(arena)


func _test_realtime_results_freeze() -> void:
	_make_test_party()
	var arena := await _spawn_arena({
		"mode": "trainer", "trainer_id": "test_rt_victory", "trainer_name": "Magnus",
		"party_roster": [GameState.create_creature("kindlony", 18)], "is_simulated": true,
	}, false)
	arena.player_battler.status = ArenaBattler.StatusCondition.BURN
	arena.enemy_battler.hp = 0
	arena.enemy_battler.state = ArenaBattler.State.FAINT
	arena.enemy_battler.fainted.emit(arena.enemy_battler)
	await _wait_frames(8)
	_check(arena._battle_over and arena.player_battler.combat_paused and not arena.pb_engine.battle_active,
		"Real-time victory stops the combat clock")
	var after_win := arena.player_battler.hp
	await _wait_frames(240)
	_check(after_win == arena.player_battler.hp and after_win > 0, "Burn cannot drain HP on the results screen")
	await _despawn_arena(arena)


func _test_double_knockout_replacements() -> void:
	# Reproduce a contact KO with two live benches. Both signals arrive
	# before the first recall animation completes on a graphical build.
	for player_first in [true, false]:
		_make_test_party()
		var arena := await _spawn_arena({
			"mode": "trainer", "trainer_id": "test_double_ko",
			"trainer_name": "Cedar", "is_simulated": true,
			"party_roster": [
				GameState.create_creature("torterra", 59),
				GameState.create_creature("cycadwing", 60),
			],
		}, true)
		var ctrl := arena.classic_turn_controller
		var order := [arena.player_battler, arena.enemy_battler]
		if not player_first:
			order.reverse()
		for battler in order:
			battler.hp = 0
			battler.state = ArenaBattler.State.FAINT
			if battler == arena.player_battler:
				battler._sync_hp_to_party()
			battler.fainted.emit(battler)
		for frame in 420:
			if ctrl.is_forced_faint_switch() and not arena._faint_transition_in_progress:
				break
			await get_tree().process_frame
		var label := "Double KO, player first=%s " % player_first
		_check(ctrl.is_forced_faint_switch(), label + "offers a replacement")
		_check(arena._trainer_roster_idx == 1 and arena.enemy_battler.species_id == "cycadwing" and arena.enemy_battler.hp > 0, label + "advances the trainer's roster")
		ctrl._on_party_slot_chosen(2)
		await _wait_turn_done(ctrl)
		_check(arena.player_battler.hp > 0 and ctrl.menu_state == ClassicTurnBattleController.MenuState.MAIN and not arena.battle_controller._battle_ended, label + "resumes with two live opponents")
		await _despawn_arena(arena)


func _test_run_wild_and_trainer_refusal() -> void:
	print("--- T6: RUN -> Trainer Refusal & Wild Escape ---")
	_make_test_party()
	# Trainer battle refuses RUN without wasting turn
	var t_arena := await _spawn_arena({
		"mode": "trainer",
		"trainer_id": "test_tb_trainer_run",
		"trainer_name": "Scout Hugo",
		"party_roster": [
			GameState.create_creature("kindlony", 18),
		],
		"is_simulated": true,
	}, true)
	var t_ctrl := t_arena.classic_turn_controller
	var turn_pre := t_ctrl.turn_number
	t_ctrl._on_main_cmd_pressed(3)
	await _wait_frames(2)
	_check(not t_arena._battle_over and t_ctrl.turn_number == turn_pre and t_ctrl.menu_state == ClassicTurnBattleController.MenuState.MAIN, "T6.1 Trainer battle refuses RUN cleanly without wasting turn")
	_check(t_ctrl._msg_label.text.to_lower().contains("no running"), "T6.2 Classic 'No! There's no running from a Trainer battle!' message shown")
	await _despawn_arena(t_arena)

	# Wild battle RUN succeeds when player is faster!
	var w_arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "finnyx",
		"level": 10,
		"is_simulated": true,
	}, true)
	var w_ctrl := w_arena.classic_turn_controller
	w_arena.player_battler.spd = 200
	w_arena.enemy_battler.spd = 20
	# Prevent actual scene change during test by watching _battle_exit_resolved
	var flee_ok := await w_ctrl._resolve_run_attempt()
	_check(flee_ok, "T6.3 Wild battle RUN escapes cleanly via classic Gen 3-9 speed formula")
	await _despawn_arena(w_arena)


func _test_multi_mon_trainer_and_wild_ko() -> void:
	print("--- T7: Multi-Mon Trainer Sendout & Wild KO (No Stun-to-Catch) ---")
	_make_test_party()
	# 2-mon Trainer battle
	var arena := await _spawn_arena({
		"mode": "trainer",
		"trainer_id": "test_tb_multi_trainer",
		"trainer_name": "Ace Maya",
		"party_roster": [
			GameState.create_creature("kindlony", 10),
			GameState.create_creature("finnyx", 12),
		],
		"is_simulated": true,
	}, true)
	var ctrl := arena.classic_turn_controller
	arena.player_battler.spd = 220
	arena.enemy_battler.spd = 10
	arena.enemy_battler.hp = 1 # Guaranteed 1-hit KO on Pokémon #1
	var p_hp_before := arena.player_battler.hp
	ctrl._on_main_cmd_pressed(0)
	await _wait_frames(1)
	ctrl._on_move_card_pressed(1) # Priority +1 Quick Attack always outspeeds Kindlony & KOs it before it acts!
	await _wait_turn_done(ctrl)
	_check(not arena._battle_over and arena.enemy_battler.species_id == "finnyx", "T7.1 Trainer sent out 2nd Pokémon (Finnyx) after 1st fainted")
	_check(arena.player_battler.hp == p_hp_before, "T7.2 Newly sent-out Finnyx did NOT attack on sendout turn (HP untouched: %d)" % arena.player_battler.hp)
	_check(ctrl.menu_state == ClassicTurnBattleController.MenuState.MAIN, "T7.3 Menu returned cleanly to MAIN for Finnyx")

	# KO 2nd Pokémon -> Trainer Victory!
	arena.enemy_battler.hp = 1
	ctrl._on_main_cmd_pressed(0)
	await _wait_frames(1)
	ctrl._on_move_card_pressed(0)
	await _wait_turn_done(ctrl)
	_check(arena._battle_over and not ctrl.visible, "T7.4 KO'ing final Trainer Pokémon ends battle & hides Classic dock")
	await _despawn_arena(arena)

	# Wild KO must NOT trigger real-time Stun-to-Catch in Classic Turn-Based Mode!
	var w_arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "kindlony",
		"level": 10,
		"is_simulated": false,
		"allow_catch": true,
	}, true)
	var w_ctrl := w_arena.classic_turn_controller
	w_arena.player_battler.spd = 220
	w_arena.enemy_battler.hp = 1
	w_ctrl._on_main_cmd_pressed(0)
	await _wait_frames(1)
	w_ctrl._on_move_card_pressed(0)
	await _wait_turn_done(w_ctrl)
	_check(w_arena._battle_over and not w_arena.is_enemy_stunned_for_catch, "T7.5 Wild KO in Classic Turn-Based faints cleanly (no real-time Stun-to-Catch)")
	await _despawn_arena(w_arena)


func _test_doubles_2v2_turn_based() -> void:
	print("--- T8: 2v2 Doubles Classic Turn-Based Flow ---")
	_make_test_party()
	var arena := await _spawn_arena({
		"mode": "trainer",
		"battle_format": BattleConfig.BattleFormat.DOUBLES_2V2,
		"is_doubles": true,
		"trainer_id": "test_tb_doubles",
		"trainer_name": "Twins Kai & Lin",
		"party_roster": [
			GameState.create_creature("kindlony", 20),
			GameState.create_creature("cycylo", 20),
		],
		"is_simulated": true,
	}, true)
	var ctrl := arena.classic_turn_controller
	_check_staging(arena)
	_check(arena.pb_engine.is_doubles(), "T8.1 2v2 Doubles format active")
	_check(ctrl._selecting_player_slot == 0, "T8.2 Starts prompting Slot 1 (index 0)")
	ctrl._on_main_cmd_pressed(0)
	await _wait_frames(1)
	_check(ctrl._target_cycle_btn.visible, "T8.3 Target Cycle button ('T1/T2') visible in 2v2 Doubles")
	ctrl._on_move_card_pressed(1) # Slot 1 Quick Attack
	await _wait_frames(2)
	_check(ctrl._selecting_player_slot == 1 and ctrl.menu_state == ClassicTurnBattleController.MenuState.MAIN, "T8.4 After Slot 1 picks, prompts Slot 2 in MAIN menu")
	ctrl._on_main_cmd_pressed(0)
	await _wait_frames(1)
	ctrl._on_move_card_pressed(0) # Slot 2 Flamethrower
	await _wait_turn_done(ctrl)
	_check(ctrl.turn_number == 2 and ctrl._selecting_player_slot == 0, "T8.5 All 4 battlers resolved cleanly & advanced to TURN 2 (Slot 1)")
	await _despawn_arena(arena)


func _test_live_mid_battle_toggle() -> void:
	print("--- T9: Live Mid-Battle Toggle (TB <-> RT) ---")
	_make_test_party()
	var arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "pyrodon",
		"level": 24,
		"is_simulated": true,
	}, true)
	var ctrl := arena.classic_turn_controller
	var hp_snap := arena.player_battler.hp
	_check(arena.is_turn_based_mode() and not arena.pb_engine.battle_active, "T9.1 Starts in Classic Turn-Based Mode")

	# Toggle live to Real-Time!
	arena.toggle_battle_style_live(false)
	await _wait_frames(3)
	_check(not arena.is_turn_based_mode() and arena.pb_engine.battle_active, "T9.2 Toggling TB -> RT resumes PBRankedArenaEngine live")
	_check(not ctrl.visible and arena._battle_style_btn.text == "RT", "T9.3 Classic dock hidden & top-right pill reads 'RT'")
	_check(not arena.player_battler.turn_based_mode, "T9.4 Battlers switched back to turn_based_mode=false")

	var env := arena.arena_environment
	env.trigger_trial_hazard_preset("storm_conduits", [arena.player_battler, arena.enemy_battler])
	_check(not env.spawn_hazard_event("storm_conduits").is_empty(), "Real-time arena still telegraphs the Volt Gym hazard")

	# Toggle back to Classic Turn-Based!
	arena.toggle_battle_style_live(false)
	await _wait_frames(3)
	_check(arena.is_turn_based_mode() and not arena.pb_engine.battle_active, "T9.5 Toggling RT -> TB pauses real-time & reactivates Classic Turn-Based Mode")
	_check(env.get_active_hazard_count() == 0 and env.active_hazard_preset_id == "storm_conduits", "Switching cancels pending hits and retains arena preset")
	_check(ctrl.visible and arena._battle_style_btn.text == "TB", "T9.6 Classic dock restored & pill reads 'TB'")
	_check(arena.player_battler.hp <= hp_snap and arena.player_battler.hp > 0, "T9.7 Battler state preserved cleanly across live toggle")
	await _despawn_arena(arena)


func _test_dojo_growth() -> void:
	_make_test_party()
	var dojo := BattleDojo.new()
	var ctx := dojo.build_training_bout_context("exp_surge")
	dojo.free()
	GameState.party[1].hp -= 7
	GameState.party[2].hp = 0
	var arena := await _spawn_arena(ctx)
	_check(arena.battle_controller.defer_reward_save, "Dojo rewards wait for restored vitals")
	for mon in GameState.party:
		mon.max_hp += 4
		mon.hp = 0
	arena._restore_simulated_vitals_if_needed()
	var mons := GameState.party
	_check(mons[0].hp == mons[0].max_hp and mons[1].hp == mons[1].max_hp - 7 and mons[2].hp == 0, "Training preserves damage, fainted state and earned HP")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GameState.get_active_save_path()))
	_check(int(saved.party[1].hp) == mons[1].hp, "Continue loads restored HP, not battle damage")
	await _despawn_arena(arena)
	for species in ["pyrodon", "verdalo", "tidalyx"]:
		var move: String = EvolutionManager.EVOLUTION_SIGNATURE_MOVES[species]
		_check(move in GameState.get_moves_learned_at_level(species, 16), "%s evolution reward matches its level-16 learnset" % species)


func _run_gpu_capture_flow() -> void:
	print("--- Live-GPU Visual Inspection Capture ---")
	_make_test_party()
	var arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "pyrodon",
		"level": 24,
		"is_simulated": true,
	}, true)
	var ctrl := arena.classic_turn_controller
	await _wait_frames(8)
	await _save_shot("01_tb_main_menu.png")

	# Shot 2: FIGHT 2x2 Move Grid + Inspector
	ctrl._on_main_cmd_pressed(0)
	await _wait_frames(6)
	await _save_shot("02_tb_fight_moves.png")

	# Shot 3: POKéMON 2x3 Party Switch Overlay
	ctrl._show_main_menu(ctrl._default_prompt_text())
	await _wait_frames(2)
	ctrl._on_main_cmd_pressed(2)
	await _wait_frames(6)
	await _save_shot("03_tb_party_switch.png")

	# Shot 4: Executing Move Narration + HD-2D VFX (Quick Attack so Pyrodon survives for Shot 5 RT toggle!)
	ctrl._show_main_menu(ctrl._default_prompt_text())
	await _wait_frames(2)
	ctrl._on_main_cmd_pressed(0)
	await _wait_frames(2)
	ctrl._on_move_card_pressed(1) # Quick Attack!
	await _wait_frames(10)
	await _save_shot("04_tb_executing_turn.png")
	ctrl.instant_turn_pacing = true
	await _wait_turn_done(ctrl)

	# Shot 5: Live Toggle TB -> RT mid-battle!
	arena.toggle_battle_style_live(false)
	await _wait_frames(10)
	await _save_shot("05_tb_toggled_realtime.png")
	await _despawn_arena(arena)

	# Shot 6: OptionsMenu showing Battle Style row on BATTLE tab
	TrainerSettings.set_battle_style("turn_based", false)
	var opt := OptionsMenu.new()
	add_child(opt)
	opt.open_on_tab(OptionsMenu.Tab.BATTLE)
	await _wait_frames(8)
	await _save_shot("06_options_battle_style.png")
	opt.queue_free()
	await _wait_frames(2)


func _test_guardian_health() -> void:
	for id in TriCoreRegistry.get_all_ten_triple_boss_ids():
		var boss := TripleFusionBossController.new()
		boss.configure_boss(id)
		var realtime := boss.get_total_hp()
		boss.set_turn_health(true, DifficultyManager.DIFFICULTY_STORY)
		var story := boss.get_total_hp()
		boss.set_turn_health(true, DifficultyManager.DIFFICULTY_STANDARD)
		var standard := boss.get_total_hp()
		boss.set_turn_health(true, DifficultyManager.DIFFICULTY_HARD)
		var hard := boss.get_total_hp()
		_check(story >= 500 and story < standard and standard < hard and hard < realtime, "Three level-appropriate classic head pools • " + str(id))
		boss.heads[0].current_hp = 0
		boss.heads[0].is_broken = true
		boss.heads[1].current_hp = roundi(boss.heads[1].max_hp * 0.5)
		boss.set_turn_health(false, DifficultyManager.DIFFICULTY_STANDARD)
		_check(boss.get_total_max_hp() == realtime and boss.heads[0].current_hp == 0 and absf(float(boss.heads[1].current_hp) / boss.heads[1].max_hp - 0.5) < 0.01, "Live toggle keeps head damage and restores real-time scale • " + str(id))
		boss.free()

	_make_test_party()
	GameState.party[0] = GameState.create_creature("tidalyx", 82)
	var original_mode := GameState.difficulty_mode
	GameState.difficulty_mode = DifficultyManager.DIFFICULTY_STANDARD
	var ctx := TrophyPlaqueModal.build_museum_rematch_context("mewlebichi")
	ctx["guardian_trail"] = "mewlebichi"
	ctx["no_intro"] = true
	var arena := await _spawn_arena(ctx)
	await _wait_frames(35)
	var hud := arena.boss_head_hud
	_check(arena.hd2d_stage.location_set == "grove" and hud._status_lbl.text.contains("TURN 1"), "Sky Orchard battle uses its own habitat and a turn counter")
	_check(arena.enemy_battler.max_hp == arena.triple_boss_controller.get_total_max_hp() and arena.enemy_battler.max_hp < 2000, "Guardian and heads share a classic HP pool")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://guardian_turn.png")
	arena.apply_battle_style_mode(false)
	_check(arena.enemy_battler.max_hp == 3096 and not hud._classic_layout, "Real-time Standard trail restores 60% of the 5160 HP rematch pool and its own timer")
	GameState.difficulty_mode = original_mode
	await _despawn_arena(arena)
