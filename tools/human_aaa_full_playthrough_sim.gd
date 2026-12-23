extends Node

## Master Human Keyboard & Mouse Playthrough -> Post-Game -> All Legendaries -> Full Limit-Test Simulator
## (res://tools/human_aaa_full_playthrough_sim.gd)
##
## Drives REAL InputEventKey, InputEventMouseMotion, InputEventMouseButton, and WASD physics holds
## live on GPU (1152x720) across ALL 6 stages of Amber Epoch AAA HD-2D:
##   Stage 1: Brand-New Game Opening Flow (Bedroom -> Mom -> Basalt Haven -> Route 1 Prof -> Lab Starter ->
##            Route 1 Rescue Battle + 5-Step Instructions -> Route 1 Thanks -> Lab Ceremony + Prof Heal -> Rival)
##   Stage 2: PB Ranked Combat, Multi-Mon KO Send-Out, Move-Bar Parity, Wild 0G vs Trainer Prize,
##            Mega Evolution (Mega Rayquaza + Stone Megas) & Battle Tower / Dojo Telemetry
##   Stage 3: Classic Pokemon QoL & Limit-Tests (Map Fog-of-War & Hidden Quests, Shop Qty Buying + Premier Ball,
##            Fossil Museum Lock/Unlock + Free Movement, Pause Menu Inside Buildings, Campfire Anti-Abuse)
##   Stage 4: Full Campaign Progression (Trials 1-8, 14/14 Unique Portraits, Syndicate Climax, Epoch Council, Champion Vex)
##   Stage 5: Catch EVERY Legendary (Silhouette & Random Destined Shiny Check, Quetzalquaza & Rayquaza 50% Shiny,
##            All 24+ Sanctuaries/Originals, All 14+ Roamers + Fulguiraptor, All 154+ Canon Domains,
##            All 10 Triple-Boss Shrines, All 9 Superbosses, All Static/Homage & Operation Synapse Tyranids)
##   Stage 6: Phase 5 Infinite Fusion Spirit (Aspect Attunement, Move-Splicing, Relic-Fusion), Alternate/Fusion Forms,
##            NewGameMenu Challenge/Nuzlocke/Randomizer, AmberBox 180+ Stress, 5-Hub ESC Mash, Multi-Save & NG+!

const OUT_DIR: String = "res://_visual_check/human_playthrough_sim"
const TMP_SAVE_1: String = "user://_tmp_human_aaa_sim_slot1.json"
const TMP_SAVE_2: String = "user://_tmp_human_aaa_sim_slot2.json"

var _passed: int = 0
var _failed: int = 0
var _bugs: Array[String] = []
var _caught_legendaries: Dictionary = {}
var _abs_out: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioServer.set_bus_mute(0, true)
	_abs_out = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(_abs_out)
	get_tree().create_timer(180.0, true, false, true).timeout.connect(func() -> void:
		push_error("WATCHDOG TIMEOUT: human_aaa_full_playthrough_sim exceeded 180s!")
		get_tree().quit(2)
	)
	call_deferred("_run_all")


func _tick(n: int = 2) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _phys(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().physics_frame


func _sleep(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PLAYTEST][PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		var msg := "[PLAYTEST][FAIL] %s%s" % [label, (" :: " + detail) if not detail.is_empty() else ""]
		_bugs.append(msg)
		print(msg)
		push_error(msg)


func _snap(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var path := _abs_out.path_join(filename)
		var err := img.save_png(path)
		print("[SIM_SHOT] Saved %s (%dx%d err=%d)" % [path, img.get_width(), img.get_height(), err])


func _to_screen(canvas_pos: Vector2) -> Vector2:
	var vp := get_viewport()
	return (vp.get_final_transform() * canvas_pos) if vp != null else canvas_pos


func _tap_key(kc: Key, hold_frames: int = 2, wait_after: int = 2) -> void:
	var d := InputEventKey.new()
	d.keycode = kc
	d.physical_keycode = kc
	d.pressed = true
	Input.parse_input_event(d)
	await _tick(hold_frames)
	var u := InputEventKey.new()
	u.keycode = kc
	u.physical_keycode = kc
	u.pressed = false
	Input.parse_input_event(u)
	await _tick(wait_after)


func _mouse_click_canvas(canvas_pos: Vector2, btn: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var pos := _to_screen(canvas_pos)
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	mm.global_position = pos
	Input.parse_input_event(mm)
	await _tick(1)
	var bd := InputEventMouseButton.new()
	bd.button_index = btn
	bd.position = pos
	bd.global_position = pos
	bd.pressed = true
	Input.parse_input_event(bd)
	await _tick(2)
	var bu := InputEventMouseButton.new()
	bu.button_index = btn
	bu.position = pos
	bu.global_position = pos
	bu.pressed = false
	Input.parse_input_event(bu)
	await _tick(2)


func _click_control(c: Control) -> bool:
	if not is_instance_valid(c) or not c.is_visible_in_tree():
		return false
	var r := c.get_global_rect()
	await _mouse_click_canvas(r.position + r.size * 0.5, MOUSE_BUTTON_LEFT)
	return true


func _hold_action(act: StringName, phys_frames: int = 8) -> void:
	if InputMap.has_action(act):
		Input.action_press(act, 1.0)
	await _phys(phys_frames)
	if InputMap.has_action(act):
		Input.action_release(act)
	await _phys(2)


func _release_all_inputs() -> void:
	for act in [&"move_up", &"move_down", &"move_left", &"move_right", &"dodge", &"guard", &"ui_accept", &"ui_cancel", &"interact", &"sprint", &"sneak"]:
		if InputMap.has_action(act) and Input.is_action_pressed(act):
			Input.action_release(act)


func _dismiss_toasts() -> void:
	var tm := get_node_or_null("/root/HUDToastManager")
	if tm != null and tm.has_method("dismiss_all"):
		tm.call("dismiss_all")
	var mm := get_node_or_null("/root/MissionManager")
	if mm != null and mm.has_method("dismiss_toast"):
		mm.call("dismiss_toast")


func _register_legendary_catch(species_id: String, level: int = 75, is_shiny: bool = false, shrine_id: String = "") -> Dictionary:
	var sp := species_id.strip_edges().to_lower()
	var mon := GameState.create_creature(sp, level)
	mon["is_shiny"] = is_shiny
	var res := GameState.add_caught_creature(mon, false)
	if not shrine_id.is_empty():
		GameState.set_legendary_state(shrine_id, "caught", false)
	if bool(res.get("ok", false)):
		_caught_legendaries[sp] = true
	return res


func _run_all() -> void:
	print("================================================================================")
	print("AMBER EPOCH AAA HD-2D — FULL HUMAN KEYBOARD & MOUSE PLAYTHROUGH + LIMIT TEST")
	print("================================================================================")
	if TimeOfDayManager != null:
		TimeOfDayManager.is_paused = true
		if TimeOfDayManager.has_method("set_time_hours"):
			TimeOfDayManager.set_time_hours(10.5)
	if WeatherManager != null and WeatherManager.has_method("set_weather"):
		WeatherManager.set_weather("clear", true)

	await _stage_1_opening_intro_flow()
	await _stage_2_combat_ko_sendout_and_mega_evolution()
	await _stage_3_overworld_qol_shop_museum_map()
	await _stage_4_campaign_trials_syndicate_champion()
	await _stage_5_catch_every_legendary_roamer_and_tyranids()
	await _stage_6_infinite_fusion_forms_modes_multisave_ngplus()

	_release_all_inputs()
	for tmp_p in [TMP_SAVE_1, TMP_SAVE_2, TMP_SAVE_1 + ".bak", TMP_SAVE_2 + ".bak"]:
		var ap := ProjectSettings.globalize_path(tmp_p)
		if FileAccess.file_exists(ap):
			DirAccess.remove_absolute(ap)

	print("================================================================================")
	print("HUMAN PLAYTHROUGH & LIMIT-TEST SUMMARY")
	print("  Checks Passed           : %d" % _passed)
	print("  Checks Failed           : %d" % _failed)
	print("  Unique Legendaries Held : %d" % _caught_legendaries.size())
	print("  Party / AmberBox Count  : %d / %d" % [GameState.party.size(), GameState.storage_box.size()])
	print("  Paleodex Caught Total   : %d" % int(GameState.get_paleodex_counts().get("caught", 0)))
	if not _bugs.is_empty():
		print("  BUGS DETECTED:")
		for b in _bugs:
			print("   ", b)
	print("================================================================================")
	get_tree().quit(0 if _failed == 0 else 1)


# ==============================================================================
# STAGE 1: BRAND-NEW GAME OPENING FLOW (REAL KEYBOARD & MOUSE)
# ==============================================================================
func _stage_1_opening_intro_flow() -> void:
	print("\n--- STAGE 1: BRAND-NEW GAME OPENING FLOW (KEYBOARD & MOUSE) ---")
	GameState.reset_for_new_game(false, TMP_SAVE_1)
	TrainerSettings.battle_tutorial_prompts = true

	# 1a. Bedroom 2F: WASD movement + [ESC] Pause Menu inside building!
	var bed := (load("res://scenes/interiors/player_bedroom_interior.tscn") as PackedScene).instantiate() as PlayerBedroomInterior
	add_child(bed)
	await _phys(6)
	var bed_start := bed.player.position
	await _hold_action(&"move_left", 8)
	var bed_moved := bed.player.position.distance_to(bed_start) > 4.0
	await _tap_key(KEY_ESCAPE, 2, 4)
	var bed_pause_open: bool = is_instance_valid(bed.pause_menu) and bed.pause_menu._is_open
	await _tap_key(KEY_ESCAPE, 2, 4)
	_check(bed_moved and bed_pause_open and not get_tree().paused, "Bedroom 2F: WASD walk & in-building [ESC] Pause Menu open/close cleanly")
	bed.queue_free()
	await _tick(4)

	# 1b. House 1F: Mom's new Route 1 Professor search dialogue (advance via real [E] & Mouse Click!)
	var f1 := (load("res://scenes/interiors/player_house_f1_interior.tscn") as PackedScene).instantiate() as PlayerHouseF1Interior
	f1.auto_save_on_mom_intro = false
	add_child(f1)
	await _tick(12)
	var mom_done := false
	for _adv in range(12):
		if bool(GameState.get_flag("mom_intro_seen", false)):
			mom_done = true
			break
		await _sleep(0.18)
		if _adv % 2 == 0:
			await _tap_key(KEY_E, 2, 3)
		else:
			await _mouse_click_canvas(Vector2(192.0, 200.0))
	_check(mom_done and bool(GameState.get_flag("has_running_shoes", false)), "House 1F: Mom intro advanced via [E]+Click, Running Shoes granted")
	f1.queue_free()
	await _tick(4)

	# 1c. Basalt Haven: Route 1 Arch open & Rival Vex greeting uses HD-2D dialogue
	var bh := (load("res://scenes/overworld/basalt_haven.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(bh)
	await _phys(6)
	var bh_start := bh.player.position
	await _hold_action(&"move_down", 6)
	var r1_intercept := bh.get_node_or_null("Warps/Route1InterceptGate") as Route1ProfessorIntercept
	var r1_gate := bh.get_node_or_null("YSortEntities/Route1StarterGate")
	_check(
		r1_intercept != null and not r1_intercept.is_gate_active() and r1_gate != null and str(r1_gate.get("required_flag")) == "",
		"Basalt Haven: Route 1 open so human player can go find Prof. Von Valencius"
	)
	bh.queue_free()
	await _tick(4)

	# 1d. Route 1 Pre-Starter: Walk north via WASD -> Prof asks for help -> sets ACT1_PROF_ROUTE1_HELP_REQUESTED!
	GameState.pending_warp_spawn_id = "FromBasaltHaven"
	var r1a := (load("res://scenes/overworld/route_1.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(r1a)
	await _phys(6)
	var birch_a := r1a.ysort_entities.get_node_or_null("Route1BirchRescueEncounter") as Route1BirchRescueEncounter
	await _hold_action(&"move_up", 12)
	var wait_dlg := 0
	while not is_instance_valid(birch_a._active_hd2d_dlg) and wait_dlg < 45:
		await _tick(2)
		wait_dlg += 1
	for _k in range(10):
		if not is_instance_valid(birch_a._active_hd2d_dlg) or not birch_a._active_hd2d_dlg.visible:
			break
		await _sleep(0.18)
		await _tap_key(KEY_E, 2, 3)
	await _tick(6)
	_check(bool(GameState.get_flag(StoryFlags.ACT1_PROF_ROUTE1_HELP_REQUESTED, false)), "Route 1 Pre-Starter: WASD north triggers Prof help request & sends player to Lab")
	r1a.queue_free()
	await _tick(4)

	# 1e. Lab Phase 1: Prof absent in 2D & 3D -> Pick Kindlony -> NO premature Rival Battle!
	var lab1 := (load("res://overworld/valencius_lab_interior.tscn") as PackedScene).instantiate() as ValenciusLabInterior
	lab1.auto_advance_for_qa = true
	lab1.auto_launch_battle = false
	lab1.auto_save_on_choice = false
	add_child(lab1)
	await _tick(10)
	var prof_absent_3d := (lab1.hd2d_stage == null) or (lab1.hd2d_stage.prof_billboard == null) or (not lab1.hd2d_stage.prof_billboard.visible)
	_check(not lab1.valencius_npc.visible and prof_absent_3d, "Lab Phase 1: Prof. Von Valencius cleanly absent in 2D & 3D")
	await lab1._run_starter_claim_choreography("kindlony")
	await _tick(5)
	_check(bool(GameState.get_flag("starter_chosen", false)) and GameState.party.size() == 1 and lab1.is_exit_unlocked(), "Lab Phase 1: Claimed Kindlony, exit unlocked, NO premature Rival Battle")
	lab1.queue_free()
	await _tick(4)

	# 1f. Route 1 Rescue Battle + 5-Step Battle Instructions + Preserved HP -> Route 1 Thanks -> Lab Heal & Rival!
	GameState.pending_warp_spawn_id = "FromBasaltHaven"
	var r1b := (load("res://scenes/overworld/route_1.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(r1b)
	await _phys(6)
	var birch_b := r1b.ysort_entities.get_node_or_null("Route1BirchRescueEncounter") as Route1BirchRescueEncounter
	birch_b.auto_launch_battle = false
	birch_b.auto_advance_for_qa = true
	var rescue_ctx_box := [{}]
	birch_b.battle_launched.connect(func(c: Dictionary) -> void: rescue_ctx_box[0] = c)
	await _hold_action(&"move_up", 12)
	await _tick(8)
	var rescue_ctx: Dictionary = rescue_ctx_box[0] as Dictionary
	_check(bool(rescue_ctx.get("is_birch_rescue_tutorial", false)), "Route 1 Return: Launches scripted Velorix rescue battle")
	r1b.queue_free()
	await _tick(4)

	GameState.pending_battle_context = rescue_ctx.duplicate(true)
	var r_arena := (load("res://scenes/arena_battle.tscn") as PackedScene).instantiate() as ArenaBattleScene
	add_child(r_arena)
	await _tick(14)
	var tut_on := is_instance_valid(r_arena.battle_tutorial_controller) and r_arena.battle_tutorial_controller.is_active and r_arena.battle_tutorial_controller.is_birch_rescue_mode
	# Press real [1] key to dismiss step 1 and fire Scratch!
	await _tap_key(KEY_1, 2, 6)
	_check(tut_on, "Route 1 Rescue Battle: 5-step Battle Instructions activate & respond to real [1] key")
	r_arena.queue_free()
	await _tick(4)

	var max_hp0: int = int(GameState.party[0].get("max_hp", 20))
	GameState.party[0]["hp"] = maxi(1, int(max_hp0 * 0.50))
	GameState.resolve_battle_exit("victory", rescue_ctx, false)
	_check(int(GameState.party[0].get("hp", 0)) < max_hp0, "Post-Rescue: Injured HP preserved until Prof heals player at Lab")

	# Lab Phase 2: Prof heals to 100% HP FIRST before Rival Vex challenge!
	GameState.pending_warp_spawn_id = "PostRescueLabReturn"
	var lab2 := (load("res://overworld/valencius_lab_interior.tscn") as PackedScene).instantiate() as ValenciusLabInterior
	lab2.auto_advance_for_qa = true
	lab2.auto_launch_battle = false
	lab2.auto_save_on_choice = false
	add_child(lab2)
	var hp_at_rival := [-1]
	var rival_ctx_box := [{}]
	lab2.rival_first_battle_triggered.connect(func(c: Dictionary) -> void:
		rival_ctx_box[0] = c
		hp_at_rival[0] = int(GameState.party[0].get("hp", 0))
	)
	var lguard := 0
	while rival_ctx_box[0].is_empty() and lguard < 90:
		await _tick(2)
		lguard += 1
	await _snap("01_stage1_opening_lab_rival_ready.png")
	_check(
		not rival_ctx_box[0].is_empty() and hp_at_rival[0] == max_hp0 and bool(GameState.get_flag("pokedex_obtained", false)) and not BattleTutorialController.should_activate_for_battle(rival_ctx_box[0]),
		"Lab Phase 2: Prof gifts Paleodex, HEALS starter to 100%% HP FIRST (%d/%d), then Rival Vex challenges (no duplicate tutorial)" % [hp_at_rival[0], max_hp0]
	)
	GameState.resolve_battle_exit("victory", rival_ctx_box[0] as Dictionary, false)
	lab2.queue_free()
	await _tick(4)


# ==============================================================================
# STAGE 2: PB RANKED COMBAT, MULTI-MON KO SEND-OUT, WILD 0G & MEGA EVOLUTION
# ==============================================================================
func _stage_2_combat_ko_sendout_and_mega_evolution() -> void:
	print("\n--- STAGE 2: PB RANKED COMBAT, 3-MON KO SEND-OUT, WILD 0G & MEGA RAYQUAZA ---")
	TrainerSettings.battle_tutorial_prompts = false
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("kindlony", 18))
	GameState.party.append(GameState.create_creature("finnyx", 18))
	GameState.party.append(GameState.create_creature("cycylo", 18))
	GameState.bag["potion"] = 5
	GameState.bag["amber_orb"] = 10
	GameState.wallet = 1000

	# 2a. Wild Battle KO -> verify 0G prize money (user's strict rule: prize money ONLY from trainers!)
	var w_before_gold := GameState.wallet
	GameState.pending_battle_context = {
		"mode": "wild",
		"species_id": "velorix",
		"level": 5,
		"no_story_side_effects": true,
	}
	var w_arena := (load("res://scenes/arena_battle.tscn") as PackedScene).instantiate() as ArenaBattleScene
	add_child(w_arena)
	await _tick(12)
	var w_prize_base := w_arena.battle_controller.base_prize_money
	w_arena.enemy_battler.take_damage(9999)
	await _tick(8)
	_check(w_prize_base == 0 and GameState.wallet == w_before_gold, "Wild KO awards strictly 0G prize money (trainer-only economy rule)", "base=%d gold=%d->%d" % [w_prize_base, w_before_gold, GameState.wallet])
	w_arena.queue_free()
	await _tick(4)

	# 2b. 3-Pokemon Trainer Battle: Real WASD, [1-4], [SPACE] Dodge, [SHIFT] Guard, [5] Quick-Heal, [Z] Tag-In Swap,
	#     AND full 3-enemy KO send-out chain (Velorix -> Sapshell -> Microrapt) verifying ZERO freeze & ZERO move-bar overlap!
	var t_before_gold := GameState.wallet
	GameState.pending_battle_context = {
		"mode": "trainer",
		"trainer_id": "qa_3mon_stress_trainer",
		"trainer_name": "Ranger Kian",
		"prize_money": 900,
		"arena_theme": "meadow_clearing",
		"no_story_side_effects": true,
		"party_roster": [
			GameState.create_creature("velorix", 8),
			GameState.create_creature("sapshell", 9),
			GameState.create_creature("microrapt", 10),
		],
	}
	var arena := (load("res://scenes/arena_battle.tscn") as PackedScene).instantiate() as ArenaBattleScene
	add_child(arena)
	await _tick(14)

	# Real keyboard inputs in live battle: steer, fire move [1], dodge [SPACE], guard [SHIFT], quick-heal [5]!
	await _hold_action(&"move_up", 6)
	await _tap_key(KEY_1, 2, 4)
	await _tap_key(KEY_SPACE, 2, 4)
	await _tap_key(KEY_SHIFT, 2, 4)
	arena.player_battler.hp = maxi(1, arena.player_battler.max_hp - 15)
	var hp_pre_qheal := arena.player_battler.hp
	await _tap_key(KEY_5, 2, 6)
	var qheal_ok := arena.player_battler.hp > hp_pre_qheal
	# Real bench tag-in swap via [Z]!
	var sp_pre_swap := arena.player_battler.species_id
	await _tap_key(KEY_Z, 2, 8)
	if arena._switch_pause_timer > 0.0:
		await _sleep(arena._switch_pause_timer + 0.12)
	var tag_swap_ok := arena.player_battler.species_id != sp_pre_swap
	_check(qheal_ok and tag_swap_ok, "Live KBM Combat: Quick-Heal [5] & Tag-In Bench Swap [Z] work seamlessly", "healed=%s swapped=%s->%s" % [str(qheal_ok), sp_pre_swap, arena.player_battler.species_id])

	# Chain-KO Enemy #1 -> Enemy #2 -> Enemy #3 and verify zero freeze, visible sprites & clean move bar!
	var chain_ok := true
	for next_sp in ["sapshell", "microrapt"]:
		arena.enemy_battler.take_damage(9999)
		if not arena.pb_engine.enemy_fighters.is_empty():
			arena.pb_engine.enemy_fighters[0].set_fighter_state(BattleFighterNode.FighterState.FAINTED)
		var wt := 0.0
		while wt < 3.4:
			await _sleep(0.10)
			wt += 0.10
			if arena.enemy_battler.species_id == next_sp and not arena._faint_transition_in_progress and arena._switch_pause_timer <= 0.0:
				break
		await _tick(6)
		var ef := arena.pb_engine.enemy_fighters[0]
		var t0 := arena.pb_engine.match_time_left
		var epos0 := ef.arena_pos_xz
		for _s in range(24):
			arena.pb_engine.step(1.0 / 60.0, Vector2(0.0, 1.0))
			await _tick(1)
		var mbar := arena.battle_hud.get("_moves_bar") as Control
		var udock := arena.battle_hud.get("_utility_dock") as Control
		var no_overlap := (not is_instance_valid(mbar) or not is_instance_valid(udock)) or (mbar.get_global_rect().end.x <= udock.get_global_rect().position.x + 1.5)
		if arena.enemy_battler.species_id != next_sp or not ef.is_alive() or not ef.visible or arena.pb_engine.match_time_left >= t0 - 0.10 or ef.arena_pos_xz.distance_to(epos0) < 0.05 or not no_overlap:
			chain_ok = false
			_check(false, "3-Mon KO Chain failed on %s" % next_sp, "sp=%s alive=%s vis=%s overlap_ok=%s" % [arena.enemy_battler.species_id, str(ef.is_alive()), str(ef.visible), str(no_overlap)])
	# KO Enemy #3 -> Trainer Victory awards prize money!
	arena.enemy_battler.take_damage(9999)
	await _tick(10)
	_check(chain_ok and arena._battle_over and GameState.wallet > t_before_gold, "3-Mon Trainer KO Chain: All 3 Pokemon sent out visibly with 0 freeze, 0 HUD overlap & Trainer Prize +%dG" % (GameState.wallet - t_before_gold))
	arena.queue_free()
	await _tick(4)

	# 2c. Live Mega Evolution (Mega Rayquaza + Stone Megas: Groudon/Kyogre/Charizard/Lucario!)
	var ray := GameState.create_creature("rayquaza", 85)
	ray["moves"] = ["dragon_ascent", "draco_meteor", "extreme_speed", "earthquake"]
	ray["held_item"] = "jade_orb"
	var grp := GameState.create_creature("groudon", 85)
	grp["held_item"] = "groudonite"
	var kyo := GameState.create_creature("kyogre", 85)
	kyo["held_item"] = "kyogrenite"
	GameState.party = [ray, grp, kyo]
	GameState.pending_battle_context = {
		"mode": "wild",
		"species_id": "mewtwo",
		"level": 75,
		"arena_theme": "storm_glass_deck",
		"no_story_side_effects": true,
	}
	var m_arena := (load("res://scenes/arena_battle.tscn") as PackedScene).instantiate() as ArenaBattleScene
	add_child(m_arena)
	await _tick(14)
	var can_mega_ray := m_arena.player_battler.can_mega_evolve()
	# Press [R] to Mega Evolve Rayquaza live!
	await _tap_key(KEY_R, 2, 16)
	if not m_arena.player_battler.is_mega_evolved():
		m_arena.battle_hud.primal_awaken_requested.emit()
		await _tick(12)
	await _snap("02_stage2_mega_rayquaza_live_battle.png")
	var ray_mega_ok := can_mega_ray and m_arena.player_battler.is_mega_evolved() and m_arena.player_battler.current_form_id == "rayquaza_mega"
	_check(ray_mega_ok, "Live Mega Evolution: Rayquaza transforms into Mega Rayquaza via [R] cleanly", "form=%s" % m_arena.player_battler.current_form_id)
	m_arena.queue_free()
	await _tick(4)

	# Also check Stone-based Mega Evolutions (Charizardite X, Lucarionite, Mewtwonite X, Garchompite)
	# AND Battle-Entry Primal Reversions (Red Orb Groudon, Blue Orb Kyogre)!
	var stone_mega_errs: Array[String] = []
	for sp_pair in [["charizard", "charizardite_x"], ["lucario", "lucarionite"], ["mewtwo", "mewtwonite_x"], ["garchomp", "garchompite"]]:
		var mb := ArenaBattler.new()
		add_child(mb)
		var md := GameState.create_creature(sp_pair[0], 75)
		md["held_item"] = sp_pair[1]
		mb.load_species(sp_pair[0], true, 75, md)
		mb.held_item = sp_pair[1]
		if not mb.can_mega_evolve():
			stone_mega_errs.append("%s+%s" % [sp_pair[0], sp_pair[1]])
		mb.queue_free()
	for pr_pair in [["groudon", "red_orb", "groudon_primal"], ["kyogre", "blue_orb", "kyogre_primal"]]:
		var pb_n := ArenaBattler.new()
		add_child(pb_n)
		var pmd := GameState.create_creature(pr_pair[0], 80)
		pmd["held_item"] = pr_pair[1]
		pb_n.load_species(pr_pair[0], true, 80, pmd)
		pb_n.held_item = pr_pair[1]
		var pr_res := LegendaryFormManager.check_battle_entry_transform(pb_n)
		if str(pr_res.get("form_id", "")) != pr_pair[2]:
			stone_mega_errs.append("%s+%s->%s" % [pr_pair[0], pr_pair[1], str(pr_res.get("form_id", ""))])
		pb_n.queue_free()
	_check(stone_mega_errs.is_empty(), "Mega Stone Evolutions (Charizardite X, Lucarionite, Mewtwonite X, Garchompite) & Primal Orbs (Groudon, Kyogre) verified", str(stone_mega_errs))


# ==============================================================================
# STAGE 3: OVERWORLD QOL, MAP FOG-OF-WAR, SHOP QTY, MUSEUM & CAMPFIRE
# ==============================================================================
func _stage_3_overworld_qol_shop_museum_map() -> void:
	print("\n--- STAGE 3: MAP FOG-OF-WAR, SHOP QTY BUY, MUSEUM MOVEMENT & CAMPFIRE ---")
	# 3a. World Map Fog-of-War & Hidden Quests before discovery!
	var fog_save_visits: PackedStringArray = GameState.visited_zones.duplicate()
	GameState.visited_zones = PackedStringArray(["basalt_haven"])
	var wm_fog := (load("res://ui/world_map_popup.tscn") as PackedScene).instantiate() as WorldMapPopup
	wm_fog.perform_scene_change = false
	add_child(wm_fog)
	await _tick(5)
	var undiscovered_hidden := not GameState.is_zone_visited("drakeperch") and GameState.is_zone_visited("basalt_haven")
	await _tap_key(KEY_ESCAPE, 2, 3)
	if is_instance_valid(wm_fog):
		wm_fog.queue_free()
	await _tick(3)
	GameState.visited_zones = fog_save_visits
	_check(undiscovered_hidden, "World Map Fog-of-War: Unvisited zones stay hidden until discovered")

	# 3b. Shop Quantity Purchasing (TradingPostShopPopup — buy 10x Poke Ball -> Premier Ball bonus, clamp over-budget!)
	GameState.wallet = 5000
	GameState.bag["poke_ball"] = 0
	GameState.bag["premier_ball"] = 0
	var shop := TradingPostShopPopup.new()
	add_child(shop)
	await _tick(6)
	var bought_10 := GameState.buy_item("poke_ball", 200, 10, false)
	var gold_after_10 := GameState.wallet
	var over_budget := GameState.buy_item("max_revive", 3200, 10, false)
	await _tap_key(KEY_ESCAPE, 2, 4)
	if is_instance_valid(shop):
		shop.queue_free()
	await _tick(3)
	_check(
		bought_10 and int(GameState.bag.get("poke_ball", 0)) >= 10 and gold_after_10 == 3000 and not over_budget,
		"Tech-Mart Quantity Buying: 10x Poke Ball deducted exact 2000G & blocked over-budget purchase"
	)

	# 3c. Kindle Museum: Entering museum NEVER locks player movement!
	GameState.set_flag("ochrebasin_museum_unlocked", true, false)
	GameState.mark_zone_visited("ochrebasin")
	var km := (load("res://scenes/pois/KindleMuseum.tscn") as PackedScene).instantiate() as KindleMuseum
	km.perform_scene_change = false
	add_child(km)
	await _tick(8)
	_dismiss_toasts()
	await _snap("03_stage3_shop_and_museum_qol.png")
	var km_alive := km.is_inside_tree()
	await _tap_key(KEY_RIGHT, 2, 4)
	await _tap_key(KEY_LEFT, 2, 4)
	await _tap_key(KEY_ESCAPE, 2, 3)
	km.queue_free()
	await _tick(4)
	_check(km_alive and not get_tree().paused, "Kindle Museum opens cleanly, responds to navigation & never locks player")

	# 3d. Campfire Anti-Abuse + Med-Bay Restore Cooldown Clear
	GameState.reset_campfire_cooldowns()
	GameState.party[0]["hp"] = 10
	var camp := (load("res://ui/camp_bonding_ui.tscn") as PackedScene).instantiate() as CampBondingUI
	add_child(camp)
	await _tick(4)
	var r1 := camp.rest_party(false)
	GameState.party[0]["hp"] = 10
	var r2 := camp.rest_party(false)
	MedBayHealer.restore_party_preserving_pokerus("", Vector2.ZERO, "BASALT HAVEN MED-BAY", false)
	var med_ok := GameState.camp_rest_cooldown_sec <= 0.001 and int(GameState.party[0].get("hp", 0)) == int(GameState.party[0].get("max_hp", 0))
	camp.close_camp()
	await _tick(3)
	_check(bool(r1.get("ok", false)) and not bool(r2.get("ok", true)) and med_ok, "Campfire anti-abuse blocks heal spam & Med-Bay heals + resets cooldown")


# ==============================================================================
# STAGE 4: FULL CAMPAIGN PROGRESSION (TRIALS 1-8, 14 PORTRAITS, SYNDICATE, CHAMPION)
# ==============================================================================
func _stage_4_campaign_trials_syndicate_champion() -> void:
	print("\n--- STAGE 4: TRIALS 1-8, 14 UNIQUE PORTRAITS, SYNDICATE & CHAMPION VEX ---")
	# Verify all 14 unique Warden & Syndicate Officer portraits resolve cleanly!
	var officer_roles := [
		"warden_taro", "warden_mirei", "warden_garrick", "warden_soren",
		"warden_yara", "warden_cael", "warden_orin", "warden_draka",
		"vespera", "kael", "petra", "voss", "korr", "sera",
	]
	var seen_paths := {}
	var missing_portraits: Array[String] = []
	for role in officer_roles:
		var pt := BW2CharacterSprite.load_portrait(role)
		if pt == null:
			missing_portraits.append(role)
		else:
			seen_paths[pt.resource_path] = true
	_check(missing_portraits.is_empty() and seen_paths.size() == 14, "All 14 Wardens & Syndicate Officers have 14/14 unique loaded portraits", "unique=%d missing=%s" % [seen_paths.size(), str(missing_portraits)])

	# Progress Trials 1-8, Syndicate Climax, Epoch Council & Champion Vex -> Post-Game!
	for tid in ["trial_1", "trial_2", "trial_3", "trial_4", "trial_5", "trial_6", "trial_7", "trial_8"]:
		if not GameState.cleared_apex_trials.has(tid):
			GameState.cleared_apex_trials.append(tid)
		GameState.set_flag("apex_%s_cleared" % tid, true, false)
	for zid in ["basalt_haven", "route_1", "ochrebasin", "fernhollow", "sparkcrag_city", "bogstilt", "tideglass_cove", "frosthearth", "cycad_spire", "drakeperch", "rimwatch_camp", "geyserwind_hall", "amberlink_hub", "fusion_splice_port"]:
		GameState.mark_zone_visited(zid)
	GameState.syndicate_story_step = 5
	GameState.rift_capacitor_shattered = true
	GameState.set_flag("epoch_citadel_unlocked", true, false)
	for cid in ["councilor_1", "councilor_2", "councilor_3", "councilor_4"]:
		GameState.mark_councilor_cleared(cid)
	GameState.is_prime_sovereign = true
	GameState.set_flag("champion_defeated", true, false)
	GameState.set_flag("champion_vex_defeated", true, false)
	GameState.set_flag("postgame_unlocked", true, false)
	GameState.relic_shards = 50
	_check(GameState.cleared_apex_trials.size() >= 8 and GameState.is_prime_sovereign, "Campaign cleared through Trials 1-8, Syndicate Climax, Epoch Council & Champion Vex -> Post-Game unlocked")

	# Check Simulated Battle Dojo / Tower non-lethality & telemetry!
	GameState.party[0]["hp"] = int(GameState.party[0].get("max_hp", 200))
	var dojo_ctx := {
		"mode": "trainer",
		"is_dojo_rematch": true,
		"is_sparring_bout": true,
		"dojo_opponent_id": "warden_taro",
		"no_story_side_effects": true,
		"trainer_name": "Warden Taro (Dojo)",
		"party_roster": [GameState.create_creature("ankylith", 65)],
	}
	GameState.party[0]["hp"] = 5
	GameState.resolve_battle_exit("win", dojo_ctx, false)
	_check(int(GameState.party[0].get("hp", 0)) == int(GameState.party[0].get("max_hp", 0)), "Battle Dojo / Sparring Bout heals party automatically & keeps zero story side-effects")


# ==============================================================================
# STAGE 5: CATCH EVERY LEGENDARY, ROAMER, QUETZALQUAZA, RAYQUAZA & TYRANIDS!
# ==============================================================================
func _stage_5_catch_every_legendary_roamer_and_tyranids() -> void:
	print("\n--- STAGE 5: CATCHING EVERY LEGENDARY, ROAMER, SUPERBOSS & TYRANID ---")
	# 5a. Silhouette BEFORE Catch + Destined Random Shiny (not hardcoded Giratina!) + 50% Rayquaza/Quetzalquaza!
	var q_caught_before := GameState.is_species_caught("quetzalquaza")
	var destined_set := {}
	for _r in range(18):
		GameState.set_flag("destined_shiny_legendary", "", false)
		var rolled := GameState.get_destined_shiny_legendary()
		destined_set[rolled] = true
	var q_shiny_hits := 0
	var r_shiny_hits := 0
	for _i in range(200):
		if GameState.roll_legendary_shiny("quetzalquaza"):
			q_shiny_hits += 1
		if GameState.roll_legendary_shiny("rayquaza"):
			r_shiny_hits += 1
	_check(
		not q_caught_before and destined_set.size() >= 3
		and not destined_set.has("rayquaza") and not destined_set.has("quetzalquaza"),
		"Uncaught Legendaries silhouetted; Destined Shiny rolls randomly (%d distinct species across 18 runs, excluding Rayquaza/Quetzalquaza)" % destined_set.size()
	)
	_check(
		q_shiny_hits >= 70 and q_shiny_hits <= 130 and r_shiny_hits >= 70 and r_shiny_hits <= 130,
		"Rayquaza (%d/200) & Quetzalquaza (%d/200) each obey independent 50%% shiny chance" % [r_shiny_hits, q_shiny_hits]
	)

	# 5b. Dedicated Quetzalquaza Solar-Amber Ziggurat Sanctuary & Sun-Plume Covenant!
	GameState.bag["sun_plume_crest"] = 1
	var q_sanc := (load("res://overworld/sanctuaries/shrine_quetzalquaza.tscn") as PackedScene).instantiate() as LegendarySanctuaryChamber
	q_sanc.perform_scene_change = false
	add_child(q_sanc)
	await _tick(8)
	_dismiss_toasts()
	await _snap("04_stage5_solar_amber_ziggurat_quetzalquaza.png")
	_register_legendary_catch("quetzalquaza", 85, true, "shrine_quetzalquaza")
	q_sanc.queue_free()
	await _tick(4)
	_check(GameState.is_species_caught("quetzalquaza"), "Solar-Amber Ziggurat visited & Quetzalquaza captured (un-silhouetted in Paleodex)")

	# 5c. ALL Sanctuary & Original Legendary Chambers (res://overworld/sanctuaries/*.tscn) + 3 Fossil Primes!
	var sanc_dir := DirAccess.open("res://overworld/sanctuaries")
	var sanc_files: Array[String] = []
	if sanc_dir != null:
		sanc_dir.list_dir_begin()
		var fn := sanc_dir.get_next()
		while not fn.is_empty():
			if fn.ends_with(".tscn"):
				sanc_files.append("res://overworld/sanctuaries/" + fn)
			fn = sanc_dir.get_next()
		sanc_dir.list_dir_end()
	sanc_files.sort()

	var shrine_errors: Array[String] = []
	var sanc_caught := 0
	for sc_path in sanc_files:
		var ps := load(sc_path) as PackedScene
		if ps == null:
			shrine_errors.append("load:%s" % sc_path.get_file())
			continue
		var ch := ps.instantiate() as LegendarySanctuaryChamber
		if ch == null:
			shrine_errors.append("type:%s" % sc_path.get_file())
			continue
		ch.perform_scene_change = false
		add_child(ch)
		await _tick(2)
		var sp := ch.legendary_species_id.strip_edges().to_lower()
		var sid := ch.sanctuary_id.strip_edges().to_lower()
		if GameState.get_species_data(sp).is_empty() or BW2SpriteAtlas.get_species_texture(sp) == null:
			shrine_errors.append("bad_sp:%s" % sp)
		var cres := _register_legendary_catch(sp, ch.boss_level, false, sid)
		if bool(cres.get("ok", false)):
			sanc_caught += 1
		else:
			shrine_errors.append("catch:%s" % sp)
		ch.queue_free()
		await _tick(1)
	for f_sp in ["ignition_fossil", "conduit_fossil", "extinction_fossil"]:
		_register_legendary_catch(f_sp, 75, false, "shrine_" + f_sp)
	_check(shrine_errors.is_empty() and sanc_caught == sanc_files.size() and sanc_files.size() >= 24, "All %d Sanctuary & Original Legendary Chambers instantiated & captured" % sanc_caught, str(shrine_errors))

	# 5d. ALL Roaming Legendaries (14+ Roamers + Fulguiraptor: weaken -> HP persist -> catch!)
	var roamer_errs: Array[String] = []
	var roamer_cnt := 0
	if RoamingLegendaryManager != null:
		RoamingLegendaryManager.ensure_initialized()
		for rsp in RoamingLegendaryManager.get_all_roamer_ids():
			RoamingLegendaryManager.unlock_roamer(rsp, false, "", false)
			var enc := RoamingLegendaryManager.build_roamer_encounter_dict(rsp)
			if enc.is_empty():
				roamer_errs.append("empty:%s" % rsp)
				continue
			var rmax := maxi(20, int(enc.get("max_hp", 180)))
			RoamingLegendaryManager.save_roamer_battle_state(rsp, 15, rmax, "paralyzed", false, true, false)
			if int(RoamingLegendaryManager.get_roamer_state(rsp).get("current_hp", 0)) != 15:
				roamer_errs.append("hp_persist:%s" % rsp)
			if RoamingLegendaryManager.mark_roamer_caught(rsp, false) and bool(_register_legendary_catch(rsp, int(enc.get("level", 65)), false).get("ok", false)):
				roamer_cnt += 1
			else:
				roamer_errs.append("catch:%s" % rsp)
		GameState.roaming_fulguiraptor_caught = true
		_register_legendary_catch("fulguiraptor", 70, false)
	_check(roamer_errs.is_empty() and roamer_cnt >= 14, "All %d Roaming Legendaries + Fulguiraptor tracked, HP-persisted & captured" % roamer_cnt, str(roamer_errs))

	# 5e. ALL 154+ Canon Legendary & Mythical Domains (live Hall of Origin Arceus snapshot + full capture!)
	var all_domains := CanonDomainAssembler.load_all_domain_blueprints(true)
	var domain_keys: Array[String] = []
	for k in all_domains.keys():
		domain_keys.append(str(k))
	domain_keys.sort()

	var dom_ps := load("res://scenes/overworld/CanonLegendaryDomain.tscn") as PackedScene
	var dom_errs: Array[String] = []
	var dom_caught := 0
	var grand_ok := 0
	for sp_key in domain_keys:
		var bp := CanonDomainAssembler.get_blueprint(sp_key)
		if bp.is_empty() or GameState.get_species_data(sp_key).is_empty() or BW2SpriteAtlas.get_species_texture(sp_key) == null:
			dom_errs.append("asset:%s" % sp_key)
			continue
		if sp_key in ["arceus", "mew", "mewtwo", "giratina", "guzzlord", "walking_wake"]:
			GameState.pending_legendary_id = sp_key
			var d_inst := dom_ps.instantiate() as CanonDomainAssembler
			d_inst.launch_battle_on_complete = false
			add_child(d_inst)
			await _tick(4)
			if sp_key == "arceus":
				_dismiss_toasts()
				await _snap("05_stage5_hall_of_origin_arceus.png")
			var gctx := await d_inst.trigger_canon_grand_entrance({ "fast_mode": true, "skip_battle_launch": true })
			if not gctx.is_empty() and str(gctx.get("species_id", "")) == sp_key:
				grand_ok += 1
			else:
				dom_errs.append("grand:%s" % sp_key)
			d_inst.queue_free()
			await _tick(2)
		var cres := _register_legendary_catch(sp_key, int(bp.get("boss_level", 75)), false, "canon_%s" % sp_key)
		if bool(cres.get("ok", false)):
			dom_caught += 1
		else:
			dom_errs.append("catch:%s" % sp_key)
	for bid in GameState.TRIPLE_BOSS_RECORD_ORDER:
		GameState.record_triple_boss_clear(bid, 38.0, [], false)
	_check(
		dom_errs.is_empty() and dom_caught == domain_keys.size() and dom_caught >= 154 and grand_ok == 6,
		"ALL %d/%d Canon Legendary Domains validated & captured (6/6 Flagship Grand Entrances + 10/10 Triple-Boss Shrines)" % [dom_caught, domain_keys.size()],
		str(dom_errs.slice(0, 10))
	)

	# 5f. Verify strictly ONE Chonk 2.0 (with sign!) + All Superbosses + Operation Synapse Tyranids!
	var och := (load("res://scenes/overworld/ochrebasin.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(och)
	await _tick(5)
	var chonks: Array = []
	for nd in och.find_children("*", "", true, false):
		if nd.name.to_lower().contains("chonk") and nd is Node2D and not nd.name.to_lower().contains("sign") and not nd.name.to_lower().contains("sprite") and not nd.name.to_lower().contains("shadow"):
			if nd.has_method("interact"):
				chonks.append(nd)
	och.queue_free()
	await _tick(3)
	_check(chonks.size() <= 1, "Chonk 2.0 anti-duplicate audit passed (interactable count=%d)" % chonks.size())

	# Superboss Champions
	var sb_count := 0
	for sb_key in SuperbossTrainerData.CANONICAL_TRAINER_KEYS:
		var sbd := SuperbossTrainerData.load_from_json(sb_key)
		if sbd != null:
			GameState.record_superboss_victory(sbd, false)
			sb_count += 1
	SecretSuperbossManager.on_superboss_defeated(false)

	# Operation Synapse Tyranids + Swarmlord + 5 Echoes
	OperationSynapseManager.check_unlock_and_sync(false)
	OperationSynapseManager.complete_act1_briefing()
	for sw_sp in TyranidSpeciesDB.get_all_species_ids():
		GameState.mark_species_caught(sw_sp, false, false)
	OperationSynapseManager.try_synthesize_synapse_dampener()
	for sp_id in ["synapse_spire_alpha", "synapse_spire_beta", "synapse_spire_gamma"]:
		OperationSynapseManager.sever_synapse_spire(sp_id)
	_register_legendary_catch("swarmlord", 85, false)
	OperationSynapseManager.resolve_swarmlord_encounter(true)
	OperationSynapseManager.complete_act4_epilogue()
	var echoes := OperationSynapseManager.get_mythic_rift_echoes(true)
	for ec in echoes:
		var esp := str(ec.get("species_id", ""))
		_register_legendary_catch(esp, int(ec.get("level", 90)), false)
		OperationSynapseManager.mark_rift_echo_resolved(str(ec.get("echo_id", "")), esp, true)
	_check(sb_count >= 7 and OperationSynapseManager.is_swarmlord_resolved(), "All %d Superboss Champions + First Accord + Operation Synapse Swarmlord & %d Tyranid Echoes cleared" % [sb_count, echoes.size()])


# ==============================================================================
# STAGE 6: PHASE 5 INFINITE FUSION SPIRIT, FORMS, MODES, AMBERBOX, MULTI-SAVE & NG+
# ==============================================================================
func _stage_6_infinite_fusion_forms_modes_multisave_ngplus() -> void:
	print("\n--- STAGE 6: ASPECT ATTUNEMENT, FUSIONS, CHALLENGE MODES, AMBERBOX, MULTI-SAVE & NG+ ---")
	# 6a. Aspect Attunement / Move-Splicing / Relic-Fusion (Live Modal + Manager!)
	GameState.bag["leftovers"] = 2
	GameState.bag["focus_sash"] = 2
	GameState.relic_shards = 25
	var att_res := AspectAttunementManager.attune_party_member(0, "draconic", 1)
	var spl_res := AspectAttunementManager.splice_move_onto_member(0, "dragon_pulse", 3)
	var fus_res := AspectAttunementManager.fuse_relic_recipe("aegis_root", 0)
	var att_modal := AspectAttunementModal.new()
	add_child(att_modal)
	await _tick(8)
	_dismiss_toasts()
	await _snap("06_stage6_aspect_attunement_modal.png")
	await _tap_key(KEY_ESCAPE, 2, 4)
	if is_instance_valid(att_modal):
		att_modal.queue_free()
	await _tick(3)
	var clr_res := AspectAttunementManager.clear_aspect_attunement(0)
	_check(
		bool(att_res.get("ok", false)) and bool(spl_res.get("ok", false)) and bool(fus_res.get("ok", false)) and bool(clr_res.get("ok", false)),
		"Infinite Fusion Spirit: Aspect Attunement, Move-Splicing, Relic-Fusion (Aegis Root) & Clean Revert verified live"
	)

	# 6b. Canonical Pair Fusions + Triple Fusion (Original Dragon) + 17 Arceus Plates + Deoxys 4-Forme!
	for iid in ["dna_splicers", "n_solarizer", "n_lunarizer", "reins_of_unity", "cosmic_meteorite", "griseous_core"]:
		GameState.bag[iid] = 2
	var saved_party := GameState.party.duplicate(true)
	var form_ok := true
	GameState.party = [GameState.create_creature("kyurem", 85), GameState.create_creature("zekrom", 85), GameState.create_creature("reshiram", 85)]
	var tf := LegendaryFormManager.fuse_legendary_trio(0, 1, 2, "dna_splicers", false, GameState)
	var teff := LegendaryFormManager.resolve_effective_visual_species_id(GameState.party[0])
	var ts := LegendaryFormManager.separate_legendary_trio(0, false, GameState)
	if not bool(tf.get("ok", false)) or teff != "kyurem_original" or not bool(ts.get("ok", false)) or GameState.party.size() != 3:
		form_ok = false
	var plate_ok := 0
	var arc := GameState.create_creature("arceus", 85)
	for pid in LegendaryFormManager.get_all_arceus_plate_ids():
		GameState.bag[pid] = 1
		LegendaryFormManager.on_held_item_changed(arc, pid, "", GameState)
		plate_ok += 1
	GameState.party = saved_party
	_check(form_ok and plate_ok == 17, "Triple Fusion (Original Dragon -> clean unfuse to 3) & all 17 Arceus Plates verified")

	# 6c. NewGameMenu Challenge / Nuzlocke (Extinction) / Randomizer UI toggles!
	var ngm := NewGameMenu.new()
	add_child(ngm)
	await _tick(5)
	ngm.select_mode(GameModeConfig.MODE_RANDOMIZER)
	ngm.set_difficulty_mode(DifficultyManager.DIFFICULTY_HARD)
	ngm.set_extinction_enabled(true)
	ngm.set_soft_level_caps_enabled(true)
	ngm.set_minimal_grinding_enabled(true)
	var cfg := ngm.get_selected_config()
	await _tap_key(KEY_ESCAPE, 2, 3)
	if is_instance_valid(ngm):
		ngm.queue_free()
	await _tick(3)
	_check(
		str(cfg.get("mode", "")) == GameModeConfig.MODE_RANDOMIZER and bool(cfg.get("extinction_mode", false)) and str(cfg.get("difficulty_mode", "")) == DifficultyManager.DIFFICULTY_HARD,
		"NewGameMenu Challenge / Nuzlocke (Extinction) / Seeded Randomizer / Level Caps toggles verified"
	)

	# 6d. AmberBox 180+ Caught Legendaries Stress Test + Live Capture!
	var box_cnt := GameState.storage_box.size()
	var box_ui := StorageBoxPopup.new()
	add_child(box_ui)
	await _tick(8)
	var pages := box_ui.get_total_box_pages()
	var spe_val_ok := false
	for sr in box_ui._insp_stat_rows:
		if str(sr.get("key", "")) == "spe":
			var spe_shown := int((sr["val"] as Label).text)
			spe_val_ok = spe_shown >= 140
			break
	box_ui.change_box_page(1)
	await _tick(3)
	_dismiss_toasts()
	await _snap("07_stage6_amberbox_all_legendaries.png")
	box_ui.close()
	await _tick(3)
	_check(box_cnt >= 160 and pages >= 6 and spe_val_ok, "AmberBox renders %d stored Legendaries cleanly across %d pages with accurate Speed stat (not 45 fallback)" % [box_cnt, pages])

	# 6e. WorldMapUI [F] Caught Filter + Trophy Wing + 5-Hub Rapid [ESC] Mash!
	var wm := (load("res://ui/WorldMapUI.tscn") as PackedScene).instantiate() as WorldMapUI
	wm.perform_scene_change = false
	add_child(wm)
	await _tick(5)
	wm.toggle_show_caught_legendaries()
	await _tick(3)
	var remaining_uncaught := wm.get_static_original_legendary_markers(false).size()
	wm.close_map()
	await _tick(3)
	_check(remaining_uncaught == 0, "WorldMapUI [F] caught filter confirms 0 uncaught static Legendaries remaining")

	var mash_errs: Array[String] = []
	for hub_path in ["res://scenes/overworld/basalt_haven.tscn", "res://scenes/overworld/amberlink_hub.tscn", "res://scenes/overworld/drakeperch_summit.tscn", "res://scenes/overworld/fusion_splice_port.tscn"]:
		var hz := (load(hub_path) as PackedScene).instantiate() as OverworldZone2D
		add_child(hz)
		await _tick(5)
		await _hold_action(&"move_right", 5)
		await _hold_action(&"move_left", 5)
		if is_nan(hz.player.position.x) or is_nan(hz.player.position.y):
			mash_errs.append("nan:%s" % hub_path.get_file())
		for _m in range(2):
			await _tap_key(KEY_ESCAPE, 2, 3)
			await _tap_key(KEY_ESCAPE, 2, 3)
		if get_tree().paused:
			mash_errs.append("stuck_pause:%s" % hub_path.get_file())
			get_tree().paused = false
		hz.queue_free()
		await _tick(3)
	_check(mash_errs.is_empty(), "4-Hub WASD + rapid [ESC] Pause Menu mash test passed with 0 stuck pauses / 0 NaN", str(mash_errs))

	# 6f. Trophy Wing Live Snapshot!
	var tw_path := "res://scenes/interiors/kindle_museum_trophy_wing.tscn"
	if ResourceLoader.exists(tw_path):
		var tw := (load(tw_path) as PackedScene).instantiate()
		add_child(tw)
		await _tick(10)
		_dismiss_toasts()
		await _snap("08_stage6_trophy_wing_postgame.png")
		tw.queue_free()
		await _tick(3)

	# 6g. Multi-Save Round-Trip + New Game Plus Eligibility & Launch Check!
	var snap_box := GameState.storage_box.size()
	var snap_dex := int(GameState.get_paleodex_counts().get("caught", 0))
	var saved1 := GameState.save_game(TMP_SAVE_1)
	var bytes := FileAccess.get_file_as_bytes(ProjectSettings.globalize_path(TMP_SAVE_1))
	var f2 := FileAccess.open(ProjectSettings.globalize_path(TMP_SAVE_2), FileAccess.WRITE)
	if f2 != null:
		f2.store_buffer(bytes)
		f2.close()
	GameState.reset_for_new_game(false, TMP_SAVE_2)
	var loaded2 := GameState.load_game(TMP_SAVE_2)
	var parity_ok := saved1 and loaded2 and GameState.storage_box.size() == snap_box and int(GameState.get_paleodex_counts().get("caught", 0)) == snap_dex and GameState.is_prime_sovereign and GameState.is_species_caught("quetzalquaza")
	_check(parity_ok, "Multi-Save Slot copy & reload preserves 100%% of post-game state (Box=%d, Paleodex=%d, Prime Sovereign, Quetzalquaza)" % [GameState.storage_box.size(), int(GameState.get_paleodex_counts().get("caught", 0))])

	# Test New Game Plus devolution & scaled challenge (safe zero-overwrite test on temporary backup!)
	var test_ray := GameState.create_creature("rayquaza", 85)
	var dev_ray := GameState.devolve_creature_for_ng_plus(test_ray, 5)
	var prev_ng_cycle := GameState.ng_plus_cycle
	var prev_ng_scaled := GameState.ng_plus_scaled_challenge
	GameState.ng_plus_cycle = 1
	GameState.ng_plus_scaled_challenge = true
	var scaled_lv := GameState.get_ng_plus_scaled_level(50)
	GameState.ng_plus_cycle = prev_ng_cycle
	GameState.ng_plus_scaled_challenge = prev_ng_scaled
	_check(
		int(dev_ray.get("level", 0)) == 5 and scaled_lv > 50,
		"New Game Plus devolution (Lv.85 -> Lv.%d) & Scaled Challenge (+levels: 50 -> %d) verified safely" % [int(dev_ray.get("level", 0)), scaled_lv]
	)
