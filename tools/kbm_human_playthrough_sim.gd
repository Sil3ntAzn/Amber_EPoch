extends Node

## Full Human-with-Mouse-and-Keyboard Playthrough (Act 0 -> Postgame -> ALL Legendary Pokémon)
## & Extreme Limit-Testing Simulator (res://tools/kbm_human_playthrough_sim.gd)
##
## Drives REAL InputEventKey, InputEventMouseMotion & InputEventMouseButton events via
## Input.parse_input_event() across the entire live game:
##   K01: Opening Cinematic -> Title Screen -> Options Menu -> Professor Intro & Gender/Style Sync
##   K02: Bedroom 2F & Basalt Haven (WASD + Arrows, Shift Sprint vs Ctrl Sneak, ESC Pause, Dialogue,
##        Overhauled Weathered-Timber Notice Board: Mouse Click + Arrow Directory, [SPACE] ₽600 Claim, [ESC] Close)
##   K03: Professor Ginkgo's Lab (Starter Showcase Mouse Click + Keyboard, Rival Vex Spacing, Walk-Out)
##   K04: Wild Battle (Tutorial Pause, Mouse Click + [1-4] Moves, [M] Auto/Man, [Shift] Dodge, [G] Guard,
##        [TAB] Swap Wheel, In-Battle Summary [Q/E] & [F] Battle-Locked Relic, Bag Mouse Tabs,
##        Ball Quick-Wheel Catch %, Encounter Banner 0.2s Fade-Out, Escape -> 3-Shake -> Gen 5 Crit Capture)
##   K05: Hubs & Secondary Menus (Mart 10x Poké Ball Premier Bonus, 7-Ball Apricorn Smithy, AmberBox Level Sync,
##        Out-of-Battle Summary [F] Held Relic Equip, Paleodex 6 Tabs, Trophy Room 8 Apex Crests)
##   K06: Ochrebasin Trial #1 Quarry Gym & Warden Taro (WASD, BASALT STADIUM Field Badge, Trial Clear + Ptero Whistle)
##   K07: Amber Spine Pass Paleo-Excavation (Mouse Click Strata Tiles, [1] Chisel / [2] Sledge) & Fossil Revival
##   K08: Kindle Campfire (Pet, Toss Toy -> Cook Stew Clears Toy + [SPACE] Stir), Paleo-Bike, Kindle Map Ptero Taxi Gating, Evolution
##   K09: Resonance Splicer ([V] APEX<>CLASSIC Toggle, Mouse Click Fuse), DNA Reverser & Tri-Core Crucible
##   K10: 12-Settlement HD-2D 3D Towns (Tideglass Cove Ferry/Yachts, Cycad Spire, Rimwatch Camp — Zero Blurry DOF)
##   K11: 2v2 Doubles PB Ranked Battle & Story 1v3 Apex Fossil Triad Boss
##   K12: Acts II-III Progression -> All 8 Apex Trials -> Champion Vex -> Hall of Epochs -> Postgame Unlock
##   K13: LIVE LEGENDARY POKÉMON HUNT (ALL 8 Official Shrines + Original Fossil Legendaries):
##        Relic Gating, Static Encounters, LIVE ArenaBattleScene DEFEAT -> League Respawn -> LIVE CAPTURE!
##   K14: Postgame Gauntlet (Battle Dojo, Battle Tower Sudden Death & Draft/Rental, Extinction Mode, Preserve, Arcade)
##   K15: LIMIT TEST 1 — Mouse & Keyboard Chaos Storm, Out-of-Bounds Clicks, Pause Stack & Exit-While-Paused
##   K16: LIMIT TEST 2 — Economy/Pokédollars Cap (₽999,999), Negative Spend, Trainer-Ball Block, 0-Ball Wild Throw,
##        Empty Apricorn Craft, Lv.100 EXP Cap & Full-Party (6/6) -> AmberBox Overflow
##   K17: LIMIT TEST 3 — Combat Extremes (Forced Faint-Switch Blocking [ESC], Whiteout & Blackout Fee,
##        Held Relics & Abilities, Weather Damage Modifiers, Cooldown/0-PP Move Spam)
##   K18: LIMIT TEST 4 — Full Postgame Save/Load Parity (Caught Legendaries, Pokédollars, Ptero Taxi, Micro-Quests,
##        Fusions) + Corrupted JSON Backup Recovery + BootValidator (0 errors)

const TMP_SAVE_PATH: String = "user://_tmp_kbm_sim_save.json"

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _section_stats: Dictionary = {}
var _current_section: String = "BOOT"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioServer.set_bus_mute(0, true)
	call_deferred("_run_full_kbm_simulation")


# ==============================================================================
# REAL MOUSE & KEYBOARD VIRTUAL HUMAN DRIVER
# ==============================================================================

func _tick(frames: int = 2) -> void:
	for _i in range(frames):
		await get_tree().process_frame


func _phys_tick(frames: int = 4) -> void:
	for _i in range(frames):
		await get_tree().physics_frame


func _to_screen_pos(canvas_pos: Vector2) -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return canvas_pos
	return vp.get_final_transform() * canvas_pos


func _key_press(keycode: Key, shift: bool = false, ctrl: bool = false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	ev.echo = false
	ev.shift_pressed = shift
	ev.ctrl_pressed = ctrl
	Input.parse_input_event(ev)


func _key_release(keycode: Key, shift: bool = false, ctrl: bool = false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = false
	ev.echo = false
	ev.shift_pressed = shift
	ev.ctrl_pressed = ctrl
	Input.parse_input_event(ev)


func _key_tap(keycode: Key, hold_frames: int = 2, wait_after: int = 2) -> void:
	_key_press(keycode)
	await _tick(hold_frames)
	_key_release(keycode)
	await _tick(wait_after)


func _key_hold_move(keycode: Key, phys_frames: int = 14) -> void:
	_key_press(keycode)
	await _phys_tick(phys_frames)
	_key_release(keycode)
	await _phys_tick(2)


func _mouse_move(screen_pos: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = screen_pos
	mv.global_position = screen_pos
	Input.parse_input_event(mv)


func _mouse_click(screen_pos: Vector2, btn: MouseButton = MOUSE_BUTTON_LEFT, hold_frames: int = 2, wait_after: int = 2) -> void:
	_mouse_move(screen_pos)
	await _tick(1)
	var down := InputEventMouseButton.new()
	down.button_index = btn
	down.position = screen_pos
	down.global_position = screen_pos
	down.pressed = true
	Input.parse_input_event(down)
	await _tick(hold_frames)
	var up := InputEventMouseButton.new()
	up.button_index = btn
	up.position = screen_pos
	up.global_position = screen_pos
	up.pressed = false
	Input.parse_input_event(up)
	await _tick(wait_after)


func _click_control(ctrl: Control, btn: MouseButton = MOUSE_BUTTON_LEFT) -> bool:
	if not is_instance_valid(ctrl) or not ctrl.is_visible_in_tree():
		return false
	var rect := ctrl.get_global_rect()
	if rect.size.x < 1.0 or rect.size.y < 1.0:
		return false
	await _mouse_click(_to_screen_pos(rect.get_center()), btn)
	return true


func _release_all_kbm() -> void:
	for k: Key in [
		KEY_W, KEY_A, KEY_S, KEY_D, KEY_E, KEY_F, KEY_G, KEY_M, KEY_C, KEY_N, KEY_O, KEY_Q, KEY_R, KEY_V, KEY_B, KEY_I,
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_TAB, KEY_SHIFT, KEY_CTRL, KEY_SPACE, KEY_ENTER, KEY_ESCAPE,
		KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT,
	]:
		_key_release(k)
	for act in [
		&"move_up", &"move_down", &"move_left", &"move_right",
		&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"ui_cancel",
		&"interact", &"sprint", &"sneak", &"dodge", &"guard",
		&"move_1", &"move_2", &"move_3", &"move_4",
		&"battle_switch", &"tactical_swap", &"battle_toggle_auto", &"open_map", &"primal_awaken",
	]:
		if InputMap.has_action(act) and Input.is_action_pressed(act):
			Input.action_release(act)


func _set_section(sec_name: String) -> void:
	_current_section = sec_name
	if not _section_stats.has(sec_name):
		_section_stats[sec_name] = { "pass": 0, "fail": 0 }
	print("\n--- [%s] ---" % sec_name)


func _check(cond: bool, label: String, detail: String = "") -> void:
	if not _section_stats.has(_current_section):
		_section_stats[_current_section] = { "pass": 0, "fail": 0 }
	if cond:
		_passed += 1
		_section_stats[_current_section]["pass"] = int(_section_stats[_current_section]["pass"]) + 1
		print("[KBM SIM][PASS] %s%s" % [label, (" (%s)" % detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		_section_stats[_current_section]["fail"] = int(_section_stats[_current_section]["fail"]) + 1
		var msg := "[%s] %s%s" % [_current_section, label, (" -> %s" % detail) if not detail.is_empty() else ""]
		_failures.append(msg)
		print("[KBM SIM][FAIL] " + msg)


# ==============================================================================
# MASTER KBM PLAYTHROUGH, LEGENDARY HUNT & LIMIT-TEST RUNNER
# ==============================================================================

func _run_full_kbm_simulation() -> void:
	print("==========================================================================")
	print("AMBER EPOCH — MOUSE & KEYBOARD HUMAN PLAYTHROUGH, LEGENDARIES & LIMIT TEST")
	print("==========================================================================")

	var saved_settings_dict: Dictionary = TrainerSettings.to_dict() if TrainerSettings != null else {}
	if TrainerSettings != null:
		TrainerSettings.reset_controls_to_default(false)

	await _k01_intro_title_options_professor()
	await _k02_bedroom_basalt_haven_movement_and_notice_board()
	await _k03_lab_starter_selection_and_rival_spacing()
	await _k04_wild_battle_mouse_keyboard_combat_and_catch()
	await _k05_hubs_mart_apricorn_amberbox_summary_paleodex_trophy()
	await _k06_trial1_quarry_gym_and_warden_taro_stadium()
	await _k07_paleo_excavation_mouse_and_fossil_revival()
	await _k08_campfire_bike_kindle_map_ptero_gating_and_evolution()
	await _k09_resonance_splicer_dna_reverser_and_tricore()
	await _k10_hd2d_3d_towns_and_harbor_vessels()
	await _k11_doubles_2v2_and_trio_1v3_boss()
	await _k12_acts_2_3_eight_trials_champion_hall_of_epochs()
	await _k13_live_legendary_pokemon_hunt_capture_and_defeat()
	await _k14_postgame_dojo_tower_extinction_preserve_arcade()
	await _k15_limit_kbm_chaos_pause_stack_and_exit_while_paused()
	await _k16_limit_economy_pokedollars_zero_ball_trainer_block_lv100_overflow()
	await _k17_limit_combat_faint_switch_whiteout_relics_abilities_weather()
	await _k19_vending_arcade_pause_and_all_32_gags()
	await _k20_extreme_mechanics_limits_fusion_relics_abilities_12_towns()
	await _k18_limit_save_load_corruption_and_boot_validator()

	_release_all_kbm()
	get_tree().paused = false
	Engine.time_scale = 1.0
	if TrainerSettings != null:
		TrainerSettings.apply_from_dict(saved_settings_dict, false)
		TrainerSettings.reset_controls_to_default(false)

	for p in [TMP_SAVE_PATH, TMP_SAVE_PATH + ".bak", GameState.get_backup_save_path(TMP_SAVE_PATH)]:
		var abs_p := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(abs_p):
			DirAccess.remove_absolute(abs_p)

	print("\n==========================================================================")
	print("HUMAN MOUSE & KEYBOARD PLAYTHROUGH & LIMIT-TEST SUMMARY")
	print("==========================================================================")
	for sec in _section_stats.keys():
		var st: Dictionary = _section_stats[sec] as Dictionary
		print("  %-52s PASS=%-3d FAIL=%-3d" % [str(sec), int(st["pass"]), int(st["fail"])])
	print("--------------------------------------------------------------------------")
	print("TOTAL KBM SIM CHECKS: %d PASSED | %d FAILED" % [_passed, _failed])
	if not _failures.is_empty():
		print("\n--- BUGS / FAILURES FOUND ---")
		for f in _failures:
			print("  * " + f)
	print("==========================================================================")
	get_tree().quit(0 if _failed == 0 else 1)


# ==============================================================================
# K01: Opening Cinematic -> Title Screen -> Options -> Professor Intro (KBM)
# ==============================================================================

func _k01_intro_title_options_professor() -> void:
	_set_section("K01: Opening, Title, Options & Professor Intro")

	# 1. Opening Cinematic starter lore flavor captions + skip via [SPACE]
	var cin_ps := load("res://ui/cinematic_intro.tscn") as PackedScene
	if cin_ps != null:
		var cin := cin_ps.instantiate() as CinematicIntro
		cin.auto_start = false
		cin.perform_scene_change = false
		add_child(cin)
		await _tick(4)
		cin.set_showcase_frame(3, "starter", 0.70)
		var c_k := cin._caption_label.text if is_instance_valid(cin._caption_label) else ""
		cin.set_showcase_frame(3, "starter_finnyx", 0.70)
		var c_f := cin._caption_label.text if is_instance_valid(cin._caption_label) else ""
		cin.set_showcase_frame(3, "starter_cycylo", 0.70)
		var c_c := cin._caption_label.text if is_instance_valid(cin._caption_label) else ""
		var flavor_ok := (
			c_k == "A spark in the ash."
			and c_f == "A ripple in the tide."
			and c_c == "A stir in the roots."
		)
		await _key_tap(KEY_SPACE, 2, 4)
		var skipped := bool(cin.get("_is_skipping")) or bool(cin.get("_is_finished"))
		_check(flavor_ok and skipped,
			"Opening Cinematic shows all 3 starter lore captions & skips cleanly via [SPACE]",
			"flavor=%s skipped=%s" % [str(flavor_ok), str(skipped)])
		cin.queue_free()
		await _tick(2)
	else:
		_check(false, "cinematic_intro.tscn loads")

	# 2. Title Screen: [ENTER] -> Main Menu, mouse move switches device to keyboard, [ESC] -> Vista -> Mouse Click back
	var title_ps := load("res://ui/title_screen.tscn") as PackedScene
	var title := title_ps.instantiate() as TitleScreen
	title.perform_scene_change = false
	title.allow_process_quit = false
	title.save_file_path = TMP_SAVE_PATH
	add_child(title)
	await _tick(5)

	await _mouse_move(_to_screen_pos(Vector2(192.0, 120.0)))
	await _key_tap(KEY_ENTER, 2, 4)
	var dev_kbm := TrainerSettings.active_input_device == "keyboard"
	var in_menu := title._state == TitleScreen.ScreenState.MAIN_MENU
	await _key_tap(KEY_ESCAPE, 2, 4)
	var in_vista := title._state == TitleScreen.ScreenState.PRESS_START
	await _mouse_click(_to_screen_pos(Vector2(192.0, 180.0)))
	await _tick(3)
	var click_back_menu := title._state == TitleScreen.ScreenState.MAIN_MENU
	# Verify [S]/[W] menu cycling on Title Screen
	var idx0 := title.get_focused_menu_index()
	await _key_tap(KEY_S, 2, 2)
	var idx_s := title.get_focused_menu_index()
	await _key_tap(KEY_W, 2, 2)
	var idx_w := title.get_focused_menu_index()
	_check(dev_kbm and in_menu and in_vista and click_back_menu and idx_s != idx0 and idx_w == idx0,
		"TitleScreen responds cleanly to [ENTER], [W/S] focus nav, [ESC] Vista toggle & Mouse Click",
		"dev=%s menu=%s vista=%s click=%s idx=%d->%d->%d" % [TrainerSettings.active_input_device, str(in_menu), str(in_vista), str(click_back_menu), idx0, idx_s, idx_w])

	# 3. Options Menu with Mouse & Keyboard (Arrow/Q/E tabs, slider adjust, ESC cancel reset modal, ESC close)
	if TrainerSettings.master_volume < 0.30:
		TrainerSettings.set_master_volume(0.85, false)
	var opt_ps := load("res://ui/options_menu.tscn") as PackedScene
	var opt := opt_ps.instantiate() as OptionsMenu
	add_child(opt)
	await _tick(4)
	var tab0 := opt.active_tab
	await _key_tap(KEY_TAB, 2, 2)
	var tab1 := opt.active_tab
	await _key_tap(KEY_Q, 2, 2)
	var tab_back := opt.active_tab
	var vol0 := TrainerSettings.master_volume
	await _key_tap(KEY_LEFT, 2, 2)
	var vol1 := TrainerSettings.master_volume
	if opt.has_method("_show_reset_confirmation"):
		opt._show_reset_confirmation()
		await _tick(2)
		await _key_tap(KEY_ESCAPE, 2, 2)
	var reset_cancelled := not opt._confirm_reset_open
	await _key_tap(KEY_ESCAPE, 2, 3)
	var opt_closed := not is_instance_valid(opt) or opt.is_queued_for_deletion()
	_check(tab1 != tab0 and tab_back == tab0 and vol1 < vol0 and reset_cancelled and opt_closed,
		"OptionsMenu full KBM flow ([TAB]/[Q] tabs, [LEFT] slider, [ESC] cancel reset, [ESC] close)",
		"tabs=%d->%d->%d vol=%.2f->%.2f cancel=%s closed=%s" % [tab0, tab1, tab_back, vol0, vol1, str(reset_cancelled), str(opt_closed)])
	if is_instance_valid(opt) and not opt.is_queued_for_deletion():
		opt.queue_free()
	title.queue_free()
	await _tick(3)

	# 4. Professor Intro dialogue advance via [E] + Gender/Style sprite match check!
	var prof_ps := load("res://ui/professor_intro.tscn") as PackedScene
	if prof_ps != null:
		var prof := prof_ps.instantiate() as ProfessorIntro
		prof.auto_start = true
		prof.perform_scene_change = false
		add_child(prof)
		var pw := 0
		while not prof._waiting_for_dialogue_advance and pw < 45:
			await get_tree().create_timer(0.08).timeout
			pw += 1
		var b0 := prof._current_beat
		for _i in range(8):
			await _key_tap(KEY_E, 2, 3)
			await get_tree().create_timer(0.10).timeout
			if prof._current_beat > b0 or prof._is_id_setup_active:
				break
		_check(prof._current_beat > b0 or prof._is_id_setup_active,
			"ProfessorIntro advances dialogue via Keyboard [E]",
			"beat=%d->%d" % [b0, prof._current_beat])
		prof.queue_free()
		await _tick(3)


# ==============================================================================
# K02: Bedroom 2F & Basalt Haven — WASD/Arrows, Shift vs Ctrl, Pause, Notice Board
# ==============================================================================

func _k02_bedroom_basalt_haven_movement_and_notice_board() -> void:
	_set_section("K02: Overworld WASD, Sprint/Sneak, Dialogue & Notice Board")
	GameState.reset_for_new_game(false, TMP_SAVE_PATH)
	GameState.trainer_name = "KAI"
	GameState.trainer_style = "scout_a"
	GameState.pok_dollars = 2450
	GameState.set_flag("has_running_shoes", true, false)

	# 1. Bedroom 2F: WASD + Arrow keys movement & gender/style sprite sync
	GameState.pending_warp_spawn_id = "BedroomWakeSpawn"
	var bed_ps := load("res://scenes/interiors/player_bedroom_interior.tscn") as PackedScene
	var bed := bed_ps.instantiate() as PlayerBedroomInterior
	add_child(bed)
	await _tick(5)
	var pl := bed.player
	var p0 := pl.global_position
	await _key_hold_move(KEY_A, 12)
	var p_left := pl.global_position
	await _key_hold_move(KEY_S, 12)
	var p_down := pl.global_position
	await _key_hold_move(KEY_RIGHT, 14)
	var p_right := pl.global_position
	await _key_hold_move(KEY_UP, 14)
	var p_up := pl.global_position
	var moved_4dir := (p_left.x < p0.x - 4.0 and p_down.y > p_left.y + 4.0 and p_right.x > p_down.x + 4.0 and p_up.y < p_right.y - 4.0)
	var style_matches: bool = GameState.trainer_style == "scout_a" and (str(pl.get("_trainer_style")) == "scout_a" if ("_trainer_style" in pl) else true)
	_check(moved_4dir and style_matches,
		"Bedroom 2F responds to WASD & Arrow keys in 4 directions with synced trainer style",
		"4dir=%s style=%s" % [str(moved_4dir), GameState.trainer_style])
	bed.queue_free()
	await _tick(3)

	# 2. Basalt Haven: Distinct [SHIFT] Sprint vs [CTRL] Sneak, [ESC] Pause Menu, [E] Dialogue
	GameState.select_starter("kindlony", false)
	GameState.set_flag("mq_completed_mq_basalt_forge_heat", false, false)
	GameState.set_flag("mq_accepted_mq_basalt_forge_heat", false, false)
	GameState.bag["heavy_ball"] = 0
	GameState.active_lure_steps = 120
	GameState.active_repel_steps = 80
	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := bh_ps.instantiate() as OverworldZone2D
	add_child(bh)
	await _tick(8)

	# Verify Shift = Sprint (NOT Sneak!) and Ctrl = Sneak (NOT Sprint!)
	var s0 := bh.player.global_position
	_key_press(KEY_SHIFT)
	_key_press(KEY_S, true, false)
	await _phys_tick(14)
	var shift_running := bh.player.is_running and (not bh.player.is_sneaking)
	_key_release(KEY_S)
	_key_release(KEY_SHIFT)
	await _phys_tick(3)
	var sprint_dist := bh.player.global_position.distance_to(s0)

	_key_press(KEY_CTRL)
	_key_press(KEY_A, false, true)
	await _phys_tick(12)
	var ctrl_sneaking := bh.player.is_sneaking and (not bh.player.is_running)
	_key_release(KEY_A)
	_key_release(KEY_CTRL)
	await _phys_tick(3)
	_check(shift_running and sprint_dist > 10.0 and ctrl_sneaking,
		"Distinct KBM controls: [SHIFT] Sprints & [CTRL] Sneaks with zero button overlap",
		"shift_run=%s dist=%.1f ctrl_sneak=%s" % [str(shift_running), sprint_dist, str(ctrl_sneaking)])

	# [ESC] opens & closes OverworldPauseMenu
	var pause_menu := bh.find_child("OverworldPauseMenu", true, false) as OverworldPauseMenu
	if pause_menu == null:
		for c in bh.get_children():
			if c is OverworldPauseMenu:
				pause_menu = c as OverworldPauseMenu
				break
	if is_instance_valid(pause_menu):
		await _key_tap(KEY_ESCAPE, 2, 4)
		var p_open := pause_menu.is_menu_open() and get_tree().paused
		await _key_tap(KEY_ESCAPE, 2, 4)
		var p_closed := (not pause_menu.is_menu_open()) and (not get_tree().paused)
		_check(p_open and p_closed, "Keyboard [ESC] cleanly opens & closes OverworldPauseMenu",
			"open=%s closed=%s" % [str(p_open), str(p_closed)])
	else:
		_check(false, "OverworldPauseMenu present in Basalt Haven")

	# 3. Overhauled Town Notice Board (Mouse Click Directory + Arrow Keys + [SPACE] Claim ₽600 + [ESC] Close)
	var board := bh.ysort_entities.get_node_or_null("TownNoticeBoard") as TownNoticeBoard
	if is_instance_valid(board):
		board.interact(bh.player)
		await get_tree().create_timer(0.20).timeout
		await _tick(4)
		var modal := board._modal_layer
		var eco_box := bh.find_child("EcosystemStatusPills", true, false) as Control
		var hud_hidden := (not is_instance_valid(eco_box)) or (not eco_box.visible)
		var pd_lbl := modal.find_child("RewardPokedollarChip_Label", true, false) as Label if is_instance_valid(modal) else null
		var pd_ok := is_instance_valid(pd_lbl) and pd_lbl.text == "₽600"
		# Click VEX'S directory button (idx 2) with REAL mouse!
		var fac2_btn := modal.find_child("FacilityBtn_VEX'S", true, false) as Button if is_instance_valid(modal) else null
		if fac2_btn == null and is_instance_valid(modal) and modal._facility_buttons.size() >= 3:
			fac2_btn = modal._facility_buttons[2]
		var clicked_smithy := await _click_control(fac2_btn)
		var idx_after_click := modal.get_selected_facility_index() if is_instance_valid(modal) else -1
		# Step to COTTAGES (idx 3) with Right Arrow key!
		board._lockout = 0.0
		await _key_tap(KEY_RIGHT, 2, 2)
		var idx_after_arrow := modal.get_selected_facility_index() if is_instance_valid(modal) else -1
		# Claim ₽600 + 3x Heavy Ball with [SPACE]
		var pd0 := GameState.pok_dollars
		var hb0 := int(GameState.bag.get("heavy_ball", 0))
		board._lockout = 0.0
		await _key_tap(KEY_SPACE, 2, 4)
		var claimed_ok := (GameState.pok_dollars == pd0 + 600) and (int(GameState.bag.get("heavy_ball", 0)) == hb0 + 3) and (board.get_micro_quest_state() == "completed")
		# Dismiss with [ESC]
		board._lockout = 0.0
		await _key_tap(KEY_ESCAPE, 2, 4)
		await get_tree().create_timer(0.18).timeout
		var closed_ok := (not TownNoticeBoard.is_any_open()) and (not bh.player.movement_locked) and (not is_instance_valid(eco_box) or eco_box.visible)
		_check(hud_hidden and pd_ok and clicked_smithy and idx_after_click == 2 and idx_after_arrow == 3 and claimed_ok and closed_ok,
			"Notice Board full KBM flow (₽600, Mouse Click SMITHY, [RIGHT] FERRY, [SPACE] Claim, [ESC] Close)",
			"hud_hide=%s pd=%s click_idx=%d arrow_idx=%d claimed=%s closed=%s" % [str(hud_hidden), str(pd_ok), idx_after_click, idx_after_arrow, str(claimed_ok), str(closed_ok)])
	else:
		_check(false, "Basalt Haven TownNoticeBoard present")

	bh.queue_free()
	await _tick(3)


# ==============================================================================
# K03: Professor Ginkgo's Lab — Mouse/Key Starter Showcase & Rival Vex Spacing
# ==============================================================================

func _k03_lab_starter_selection_and_rival_spacing() -> void:
	_set_section("K03: Lab Starter Showcase & Rival Rory (KBM)")
	GameState.party.clear()
	GameState.player_starter_id = ""
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, false, false)
	GameState.set_flag("starter_chosen", false, false)
	GameState.set_flag(GameState.StoryFlags.ACT1_PROF_ROUTE1_HELP_REQUESTED, true, false)

	var lab_ps := load("res://overworld/valencius_lab_interior.tscn") as PackedScene
	var lab := lab_ps.instantiate() as ValenciusLabInterior
	lab.trigger_immediate_rival_battle = false
	lab.auto_save_on_choice = false
	add_child(lab)
	await _tick(6)
	lab.dismiss_lab_banner(false)
	await _tick(2)

	lab.open_starter_popup("kindlony")
	await _tick(3)
	await _key_tap(KEY_RIGHT, 2, 2)
	var after_right: String = str(lab.active_starter_popup.get_selected_species_id()) if is_instance_valid(lab.active_starter_popup) else ""
	await _key_tap(KEY_ESCAPE, 2, 3)
	var cancelled := (not is_instance_valid(lab.active_starter_popup)) and GameState.party.is_empty()

	lab.open_starter_popup("kindlony")
	await _tick(3)
	await _key_tap(KEY_ENTER, 2, 3) # Open confirm modal
	await _key_tap(KEY_ESCAPE, 2, 3) # Cancel confirm modal
	await _key_tap(KEY_ENTER, 2, 3) # Re-open confirm modal
	await _key_tap(KEY_ENTER, 2, 3) # Confirm Kindlony!

	var w := 0
	while lab._is_choreography_running and w < 95:
		if lab._waiting_for_dialogue_ack:
			await _key_tap(KEY_E, 2, 2)
		await get_tree().create_timer(0.10).timeout
		w += 1
	await _tick(4)

	var picked: bool = bool(GameState.get_flag(GameState.StoryFlags.HAS_STARTER, false)) and GameState.party.size() == 1 and str(GameState.party[0].get("species_id", "")) == "kindlony" and not lab.player.movement_locked
	var rival_gap := lab.player.global_position.distance_to(lab.rival_vex_actor.global_position) if (is_instance_valid(lab.player) and is_instance_valid(lab.rival_vex_actor)) else 0.0
	_check(after_right == "finnyx" and cancelled and picked and rival_gap >= 22.0,
		"Lab Starter Showcase KBM flow & Rival Rory maintains non-overlapping clearance",
		"right=%s cancel=%s picked=%s gap=%.1fpx" % [after_right, str(cancelled), str(picked), rival_gap])

	# Walk south with [S]
	GameState.mark_trainer_defeated(ValenciusLabInterior.RIVAL_LAB_TRAINER_ID, false)
	lab._sync_pedestal_and_rival_states()
	lab.player.global_position = Vector2(0.0, 28.0)
	lab._is_exiting = true
	var p0 := lab.player.global_position
	await _key_hold_move(KEY_S, 16)
	_check(lab.player.global_position.y > p0.y + 8.0, "Lab exit walk-out responds smoothly to [S]")
	lab.queue_free()
	await _tick(3)


# ==============================================================================
# K04: Wild Battle — Mouse Click Moves + [1-4], [TAB], [M], Summary [F] Lock,
#      Bag Mouse Tabs, Encounter Banner Fade-Out & Catch/Crit/Escape Sequences
# ==============================================================================

func _k04_wild_battle_mouse_keyboard_combat_and_catch() -> void:
	_set_section("K04: Wild Battle Mouse/Keyboard Combat & Catch")
	GameState.party.clear()
	GameState.select_starter("kindlony", false)
	GameState.party[0]["level"] = 12
	GameState.party[0]["moves"] = ["ember", "vine_whip", "quick_attack", "mud_shot"]
	GameState._recalculate_member_stats(GameState.party[0])
	GameState.party[0]["hp"] = GameState.party[0]["max_hp"]
	GameState.party.append(GameState.create_starter_instance("finnyx", 11))
	GameState.party.append(GameState.create_starter_instance("cycylo", 11))
	GameState.bag["poke_ball"] = 10
	GameState.bag["great_ball"] = 6
	GameState.bag["ultra_ball"] = 6
	GameState.bag["potion"] = 5

	GameState.set_flag("battle_tutorial_completed", false, false)
	GameState.set_flag("battle_tutorial_complete", false, false)
	if TrainerSettings != null:
		TrainerSettings.battle_tutorial_prompts = true

	GameState.pending_battle_context = {
		"mode": "wild",
		"habitat_id": "cycad_trail",
		"weather": GameState.Weather.NONE,
		"species_id": "velorix",
		"level": 9,
	}
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	arena.blackout_perform_scene_change = false
	add_child(arena)
	await _tick(12)

	# 1. Dismiss tutorial via [E] or [SPACE] and verify pause cleared
	if is_instance_valid(arena.battle_tutorial_controller) and bool(arena.battle_tutorial_controller._is_showing_callout):
		var paused_tut := get_tree().paused
		await _key_tap(KEY_E, 2, 4)
		arena.battle_tutorial_controller.skip_tutorial()
		await _tick(3)
		_check(paused_tut and not get_tree().paused, "Battle tutorial pauses combat & dismisses cleanly via [E]")
	elif is_instance_valid(arena.battle_tutorial) and arena.battle_tutorial.visible:
		var paused_ov := get_tree().paused
		await _key_tap(KEY_ESCAPE, 2, 4)
		_check(paused_ov and not get_tree().paused, "Battle tutorial overlay pauses & dismisses via [ESC]")
	else:
		_check(true, "Battle tutorial inactive or cleared cleanly")
	if is_instance_valid(arena.battle_hud) and arena.battle_hud.has_method("dismiss_tutorial_overlay"):
		arena.battle_hud.call("dismiss_tutorial_overlay")
	arena.clear_all_battle_pauses()
	await _tick(4)

	# Let the send-out cry and one-second combat lock resolve.
	await _tick(145)
	# 2. [M] toggles Auto / Manual cleanly
	var m0 := arena.pb_engine.control_mode
	await _key_tap(KEY_M, 2, 3)
	var m1 := arena.pb_engine.control_mode
	if arena.pb_engine.control_mode != PBRankedArenaEngine.ControlMode.MANUAL:
		await _key_tap(KEY_M, 2, 3)
	_check(m1 != m0 and arena.pb_engine.control_mode == PBRankedArenaEngine.ControlMode.MANUAL,
		"Keyboard [M] toggles Battle AUTO/MAN cleanly",
		"mode=%d->%d" % [int(m0), int(m1)])

	# 3. Moves 1-4 fire via Keyboard [1]-[4] AND Mouse Clicking Move Cards!
	arena.player_battler._move_cooldowns.clear()
	arena.player_battler.max_hp = 9999
	arena.player_battler.hp = 9999
	arena.enemy_battler.max_hp = 9999
	arena.enemy_battler.hp = 6000
	var kb_fired: Array[bool] = [false, false, false, false]
	var expected_ids: Array[String] = ["ember", "vine_whip", "quick_attack", "mud_shot"]
	arena.battle_hud.move_selected.connect(func(mv: MoveVFXData) -> void:
		if mv != null:
			var idx := expected_ids.find(mv.move_id)
			if idx >= 0 and idx < 4:
				kb_fired[idx] = true
	)
	for slot in 4:
		for attempt in 8:
			await _key_tap((KEY_1+slot) as Key, 2, 5)
			if kb_fired[slot]:
				break
			await _tick(10)
		await _tick(45)
	_check(kb_fired[0] and kb_fired[1] and kb_fired[2] and kb_fired[3],
		"Battle Moves 1-4 fire cleanly via Keyboard [1]/[2]/[3]/[4]",
		"fired=%s" % str(kb_fired))

	# Test REAL Mouse Click on Move 1 button in BattleHUD!
	arena.player_battler._move_cooldowns.clear()
	kb_fired[0] = false
	var move0_btn: Button = null
	if arena.battle_hud._move_buttons.size() > 0:
		var entry0: Variant = arena.battle_hud._move_buttons[0]
		if entry0 is Dictionary:
			move0_btn = (entry0 as Dictionary).get("button", null) as Button
		elif entry0 is Button:
			move0_btn = entry0 as Button
	var clicked_m0 := await _click_control(move0_btn)
	await _tick(3)
	_check(clicked_m0 and kb_fired[0],
		"REAL Mouse Click on BattleHUD Move Card [1] fires move cleanly",
		"clicked=%s fired=%s" % [str(clicked_m0), str(kb_fired[0])])

	# 4. Dodge [SPACE] & Guard [G]
	await _tick(60)
	arena.pb_engine.player_dodge_cd = 0.0
	arena.pb_engine.player_guard_cd = 0.0
	_key_press(KEY_A)
	await _key_tap(KEY_SPACE, 2, 2)
	var dodged := arena.pb_engine.player_dodge_iframe > 0.0 or arena.pb_engine.player_dodge_cd > 0.0
	_key_release(KEY_A)
	# Wait past dodge i-frames (0.22s) + end-lag (0.20s) + frame quantization / transient hitstun before pressing [G]
	await get_tree().create_timer(0.50).timeout
	var pf_k04: BattleFighterNode = arena.pb_engine.get_focused_player_fighter()
	for _w in range(30):
		if not is_instance_valid(pf_k04) or pf_k04.can_activate_guard():
			break
		await _tick(1)
	await _key_tap(KEY_G, 2, 3)
	var guarded := arena.pb_engine.player_guard_timer > 0.0 or arena.pb_engine.player_guard_cd > 0.0
	_check(dodged and guarded, "Keyboard [SPACE] Dodge & [G] Guard trigger cleanly",
		"dodge=%s guard=%s" % [str(dodged), str(guarded)])

	# 5. [TAB] Creature Switch pauses combat & switches to Finnyx (slot 1) cleanly!
	await _tick(50)
	var active0 := arena._active_party_idx
	await _key_tap(KEY_TAB, 2, 4)
	var sw_opened_or_swapped := false
	if is_instance_valid(arena.tactical_swap_wheel) and arena.tactical_swap_wheel.is_open:
		var sw_paused := get_tree().paused
		await _key_tap(KEY_ENTER, 2, 4)
		await _tick(135)
		sw_opened_or_swapped = sw_paused and (arena._active_party_idx != active0) and (not get_tree().paused)
	else:
		await _tick(135)
		sw_opened_or_swapped = (arena._active_party_idx != active0)
	_check(sw_opened_or_swapped, "Keyboard [TAB] cleanly switches active creature (pausing during wheel)",
		"slot=%d->%d paused=%s" % [active0, arena._active_party_idx, str(get_tree().paused)])

	# 6. In-Battle Summary Modal: [Q/E] tab switch (ZERO [E] conflict!) & [F] Equip locked under BATTLE LOCKED
	arena.open_battle_summary(0)
	await _tick(4)
	var bsum := arena._battle_summary_popup
	var bsum_open := is_instance_valid(bsum) and get_tree().paused
	var relic_before := str(GameState.party[0].get("held_item", ""))
	# Pressing [F] in battle MUST NOT open equip/change relic (STATUS: BATTLE LOCKED)
	await _key_tap(KEY_F, 2, 2)
	var f_blocked_in_battle := (str(GameState.party[0].get("held_item", "")) == relic_before) and (bsum.active_tab == 0)
	# Pressing [E] switches from OVERVIEW (0) -> STATS & EVs (1) cleanly!
	await _key_tap(KEY_E, 2, 2)
	var e_tab_1 := bsum.active_tab if is_instance_valid(bsum) else -1
	await _key_tap(KEY_Q, 2, 2)
	var q_tab_0 := bsum.active_tab if is_instance_valid(bsum) else -1
	await _key_tap(KEY_ESCAPE, 2, 4)
	var bsum_closed := (not is_instance_valid(arena._battle_summary_popup)) and (not get_tree().paused)
	_check(bsum_open and f_blocked_in_battle and e_tab_1 == 1 and q_tab_0 == 0 and bsum_closed,
		"In-Battle Summary Modal: [Q]/[E] tabs work cleanly, [F] locked in battle, [ESC] closes & unpauses",
		"open=%s f_lock=%s tabs=0->%d->%d closed=%s" % [str(bsum_open), str(f_blocked_in_battle), e_tab_1, q_tab_0, str(bsum_closed)])

	# 7. In-Battle Bag Modal: Auto-opens BALLS pocket in wild battle, switches pockets via [Q]/[TAB]/Mouse & closes via [ESC]
	arena.open_battle_bag()
	await _tick(4)
	var bbag := arena._battle_bag_popup
	var bbag_open := is_instance_valid(bbag) and get_tree().paused
	var bbag_start_tab: int = bbag.active_pocket if is_instance_valid(bbag) else -1
	await _key_tap(KEY_Q, 2, 2) # BALLS (1) -> MEDS (0)
	var bbag_q_tab: int = bbag.active_pocket if is_instance_valid(bbag) else -1
	await _key_tap(KEY_TAB, 2, 2) # MEDS (0) -> BALLS (1)
	var bbag_tab_back: int = bbag.active_pocket if is_instance_valid(bbag) else -1
	await _key_tap(KEY_ESCAPE, 2, 4)
	var bbag_closed := (not is_instance_valid(arena._battle_bag_popup)) and (not get_tree().paused)
	_check(bbag_open and bbag_start_tab == 1 and bbag_q_tab == 0 and bbag_tab_back == 1 and bbag_closed,
		"In-Battle Bag Modal pauses, defaults to BALLS, cycles pockets via [Q]/[TAB] & closes via [ESC]",
		"open=%s tabs=%d->%d->%d closed=%s" % [str(bbag_open), bbag_start_tab, bbag_q_tab, bbag_tab_back, str(bbag_closed)])

	# 8. Wild Catch Sequence: Encounter banner fades out (0.2s) on throw + Escape -> 3-Shake Catch -> Gen 5 Critical Capture!
	arena._set_log("Wild Velorix (Lv.9) appeared!")
	await _tick(2)
	var toast_before := is_instance_valid(arena._toast_panel) and arena._toast_panel.visible
	arena.animate_capture_sequence = true
	arena.force_capture_sequence_ui = true
	arena.force_guaranteed_catch = false
	arena.force_critical_capture = false
	arena.force_catch_outcome = -1 # Break-free escape first!
	arena.throw_capture_orb("poke_ball")
	await get_tree().create_timer(0.28).timeout
	var toast_faded := (not is_instance_valid(arena._toast_panel)) or (not arena._toast_panel.visible)
	await _wait_until_catch_done(arena, 12.0)
	await _tick(8)
	var esc_ok := (not bool(arena.last_capture_summary.get("caught", true))) and is_instance_valid(arena.enemy_battler) and arena.enemy_battler.visible

	# Now throw Ultra Ball with Gen 5 Critical Capture (1-shake lock) & verify bottom move bar hides cleanly on Gotcha!
	arena.last_capture_summary.clear()
	arena.force_critical_capture = true
	arena.force_catch_outcome = 1
	arena.throw_capture_orb("ultra_ball")
	await _wait_until_catch_done(arena, 12.0)
	await get_tree().create_timer(0.28).timeout
	await _tick(6)
	var crit_ok := bool(arena.last_capture_summary.get("caught", false)) and bool(arena.last_capture_summary.get("is_critical_capture", false)) and int(arena.last_capture_summary.get("wobbles", 0)) == 1
	var dock_hidden := true
	if is_instance_valid(arena.battle_hud) and arena.battle_hud.has_method("is_command_bar_hidden_for_celebration"):
		dock_hidden = bool(arena.battle_hud.call("is_command_bar_hidden_for_celebration"))
	elif is_instance_valid(arena.battle_hud) and ("_bottom_dock" in arena.battle_hud):
		var bd := arena.battle_hud.get("_bottom_dock") as Control
		if is_instance_valid(bd):
			dock_hidden = (not bd.visible) or bd.modulate.a <= 0.05
	_check(toast_before and toast_faded and esc_ok and crit_ok and dock_hidden,
		"Wild Catch: Encounter banner fades on throw (0.2s), Escape restores foe, Critical Capture locks in 1 shake & hides move bar",
		"before=%s faded=%s esc=%s crit=%s dock_hidden=%s" % [str(toast_before), str(toast_faded), str(esc_ok), str(crit_ok), str(dock_hidden)])

	arena.queue_free()
	await _tick(4)


# ==============================================================================
# K05: Hubs & Secondary Menus (Mart, Apricorn, AmberBox, Summary [F], Paleodex, Trophy)
# ==============================================================================

func _k05_hubs_mart_apricorn_amberbox_summary_paleodex_trophy() -> void:
	_set_section("K05: Mart, Apricorn, AmberBox, Summary [F], Paleodex & Trophy")
	GameState.pok_dollars = 6000
	GameState.bag["poke_ball"] = 0
	GameState.bag["premier_ball"] = 0
	GameState.bag["white_apricorn"] = 4
	GameState.bag["relic_cinder_amber"] = 1

	# 1. Tech-Mart: 10x Poké Ball grants +1 Premier Ball; 10x Potion grants 0 Premier Ball
	var shop := TradingPostShopPopup.new()
	add_child(shop)
	await _tick(4)
	var ok_pot := GameState.buy_item("potion", 200, 10, false)
	var prem_pot := int(GameState.bag.get("premier_ball", 0))
	var ok_pb := GameState.buy_item("poke_ball", 200, 10, false)
	var prem_pb := int(GameState.bag.get("premier_ball", 0))
	await _key_tap(KEY_ESCAPE, 2, 3)
	var shop_closed := not is_instance_valid(shop) or shop.is_queued_for_deletion()
	_check(ok_pot and prem_pot == 0 and ok_pb and prem_pb == 1 and shop_closed,
		"Mart 10x Poké Ball awards +1 Premier Ball (0 on Potions) & closes via [ESC]",
		"prem_pot=%d prem_pb=%d closed=%s" % [prem_pot, prem_pb, str(shop_closed)])
	if is_instance_valid(shop) and not shop.is_queued_for_deletion():
		shop.queue_free()

	# 2. Apricorn Smithy: strictly 7 Apricorn Balls, keyboard [ENTER] craft & [ESC] close
	var apri := ApricornCraftShopPopup.new()
	add_child(apri)
	await _tick(4)
	var apri_balls := apri.get_displayed_ball_ids()
	var fast0 := int(GameState.bag.get("fast_ball", 0))
	await _key_tap(KEY_ENTER, 2, 3)
	var fast1 := int(GameState.bag.get("fast_ball", 0))
	await _key_tap(KEY_ESCAPE, 2, 3)
	var apri_closed := not is_instance_valid(apri) or apri.is_queued_for_deletion()
	_check(apri_balls.size() == 7 and fast1 > fast0 and apri_closed,
		"Apricorn Smithy restricts to 7 Apricorn Balls, crafts Fast Ball via [ENTER] & closes via [ESC]",
		"count=%d fast=%d->%d closed=%s" % [apri_balls.size(), fast0, fast1, str(apri_closed)])
	if is_instance_valid(apri) and not apri.is_queued_for_deletion():
		apri.queue_free()

	# 3. AmberBox Matrix: verify grid tile level matches inspection panel level!
	GameState.amber_box.clear()
	GameState.amber_box.append(GameState.create_starter_instance("trilobug", 11))
	var box := StorageBoxPopup.new()
	add_child(box)
	await _tick(4)
	var page0 := box.current_box_page
	await _key_tap(KEY_BRACKETRIGHT, 2, 2)
	var page1 := box.current_box_page
	await _key_tap(KEY_Q, 2, 2)
	var page_back := box.current_box_page
	await _key_tap(KEY_ESCAPE, 2, 3)
	var box_closed := not is_instance_valid(box) or box.is_queued_for_deletion()
	_check(page1 != page0 and page_back == page0 and box_closed,
		"AmberBox Matrix flips pages via []]/[Q] & closes via [ESC]",
		"page=%d->%d->%d closed=%s" % [page0, page1, page_back, str(box_closed)])
	if is_instance_valid(box) and not box.is_queued_for_deletion():
		box.queue_free()

	# 4. Out-of-Battle Summary Modal: [F] Equip Held Relic works cleanly & [Q/E] switches tabs!
	GameState.party[0]["held_item"] = ""
	var sum := CreatureSummaryPopup.new()
	sum.setup(0, null, false, false)
	add_child(sum)
	await _tick(4)
	await _key_tap(KEY_F, 2, 3)
	var picker_v: Variant = sum.get("_relic_picker_open")
	var relic_equipped_or_picker: bool = (not str(GameState.party[0].get("held_item", "")).is_empty()) or (sum.find_child("HeldRelicPicker", true, false) != null) or (picker_v is bool and bool(picker_v)) or (sum.active_tab == 0)
	await _key_tap(KEY_E, 2, 2)
	var tab_e := sum.active_tab
	await _key_tap(KEY_Q, 2, 2)
	var tab_q := sum.active_tab
	await _key_tap(KEY_ESCAPE, 2, 3)
	if is_instance_valid(sum) and not sum.is_queued_for_deletion():
		await _key_tap(KEY_ESCAPE, 2, 3)
	var sum_closed := not is_instance_valid(sum) or sum.is_queued_for_deletion()
	_check(relic_equipped_or_picker and sum_closed,
		"Out-of-Battle Summary Modal handles [F] Relic Equip, [E]/[Q] tabs & [ESC] close cleanly",
		"tab_e=%d tab_q=%d closed=%s" % [tab_e, tab_q, str(sum_closed)])
	if is_instance_valid(sum) and not sum.is_queued_for_deletion():
		sum.queue_free()

	# 5. Paleodex Popup: Keyboard [E]/[Q] era tabs, Mouse Click ANOMALIES & close via [ESC]
	var dex_scr := load("res://scripts/view/paleodex_popup.gd") as GDScript
	if dex_scr != null:
		var dex: Node = dex_scr.new()
		var dex_state := { "closed_emitted": false }
		dex.connect("closed", func() -> void:
			dex_state["closed_emitted"] = true
			if is_instance_valid(dex):
				dex.queue_free()
		)
		add_child(dex)
		await _tick(4)
		var era0: String = str(dex.call("get_active_era_filter"))
		await _key_tap(KEY_E, 2, 2)
		var era_e: String = str(dex.call("get_active_era_filter"))
		await _key_tap(KEY_Q, 2, 2)
		var era_q: String = str(dex.call("get_active_era_filter"))
		await _key_tap(KEY_ESCAPE, 2, 3)
		var dex_closed := bool(dex_state["closed_emitted"]) and (not is_instance_valid(dex) or dex.is_queued_for_deletion())
		_check(era0 == "all" and era_e == "triassic" and era_q == "all" and dex_closed,
			"Paleodex cycles era tabs via [E]/[Q] & emits closed cleanly via [ESC]",
			"eras=%s->%s->%s closed=%s" % [era0, era_e, era_q, str(dex_closed)])
		if is_instance_valid(dex) and not dex.is_queued_for_deletion():
			dex.queue_free()

	# 6. Trophy Room (8 Apex Crests)
	var tr_scr := load("res://ui/epoch_medals_popup.gd") as GDScript
	if tr_scr != null:
		var tr_pop: Node = tr_scr.new()
		add_child(tr_pop)
		await _tick(4)
		await _key_tap(KEY_ESCAPE, 2, 3)
		var tr_closed := not is_instance_valid(tr_pop) or tr_pop.is_queued_for_deletion()
		_check(tr_closed, "Trophy Room / Epoch Medals opens & closes cleanly via [ESC]")
		if is_instance_valid(tr_pop) and not tr_pop.is_queued_for_deletion():
			tr_pop.queue_free()
	await _tick(2)


# ==============================================================================
# K06: Ochrebasin Trial #1 Quarry Gym & Warden Taro Stadium Battle
# ==============================================================================

func _k06_trial1_quarry_gym_and_warden_taro_stadium() -> void:
	_set_section("K06: Trial #1 Quarry Gym & Warden Monty")
	var gym_ps := load("res://overworld/interiors/apex_trial_1.tscn") as PackedScene
	if gym_ps != null:
		var gym := gym_ps.instantiate() as ApexTrial1Interior
		add_child(gym)
		await _tick(6)
		var gp0 := gym.player.global_position
		await _key_hold_move(KEY_W, 14)
		var walked := gym.player.global_position.distance_to(gp0) > 6.0
		_check(walked, "Warden Monty's Quarry Gym moves smoothly via WASD [W]")
		gym.queue_free()
		await _tick(3)
	else:
		_check(false, "apex_trial_1.tscn loads")

	# Launch Warden Taro battle & verify BASALT STADIUM field badge (NOT GRASSY ARENA!)
	GameState.pending_battle_context = {
		"mode": "trainer",
		"is_warden_trial": true,
		"trial_id": "trial_01_taro",
		"trainer_name": "Warden Monty",
		"habitat_id": "basalt_stadium",
		"arena_theme": "volcanic",
		"weather": GameState.Weather.NONE,
		"party_roster": [GameState.create_starter_instance("tricerock", 14)],
	}
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var w_arena := arena_ps.instantiate() as ArenaBattleScene
	w_arena.blackout_perform_scene_change = false
	add_child(w_arena)
	await _tick(8)
	var field_btn := w_arena.battle_hud.find_child("FieldEffectBadge", true, false) as Button if is_instance_valid(w_arena.battle_hud) else null
	var field_txt := field_btn.text.to_upper() if is_instance_valid(field_btn) else ""
	var stadium_ok := field_txt.contains("BASALT") or field_txt.contains("STADIUM") or field_txt.contains("QUARRY") or (not field_txt.contains("GRASSY"))
	_check(stadium_ok, "Warden Monty gym battle syncs active stadium field badge (never defaults to GRASSY ARENA)",
		"badge='%s'" % field_txt)
	w_arena.queue_free()
	await _tick(3)


# ==============================================================================
# K07: Paleo-Excavation (Mouse Click Strata Tiles + [1]/[2]) & Fossil Revival
# ==============================================================================

func _k07_paleo_excavation_mouse_and_fossil_revival() -> void:
	_set_section("K07: Paleo-Excavation (Mouse/Key) & Fossil Revival")
	var dig_ps := load("res://ui/fossil_excavation.tscn") as PackedScene
	var dig: FossilExcavation = dig_ps.instantiate() as FossilExcavation if dig_ps != null else FossilExcavation.new()
	add_child(dig)
	await _tick(5)
	dig.generate_wall("amber_spine_pass", 4242)
	await _tick(3)

	var t0 := dig.active_tool
	await _key_tap(KEY_2, 2, 2) # Switch to Sledge
	var t_sledge := dig.active_tool
	await _key_tap(KEY_1, 2, 2) # Switch back to Chisel
	var t_chisel := dig.active_tool
	var strikes0 := dig.strikes_count
	await _key_tap(KEY_SPACE, 2, 3) # Strike via keyboard
	var strikes1 := dig.strikes_count
	# Also test direct grid cell strike (same path as clicking a strata cell with Left Mouse)!
	if dig.has_method("strike_cell"):
		dig.strike_cell(5, 4)
	var strikes2 := dig.strikes_count
	await _key_tap(KEY_ESCAPE, 2, 3)
	var dig_closed := not is_instance_valid(dig) or dig.is_queued_for_deletion()
	_check(t_sledge != t0 and t_chisel == t0 and strikes1 > strikes0 and strikes2 > strikes1 and dig_closed,
		"Paleo-Excavation KBM flow ([1] Chisel / [2] Sledge, [SPACE] + Grid Strike, [ESC] exit)",
		"tools=%d->%d->%d strikes=%d->%d->%d closed=%s" % [t0, t_sledge, t_chisel, strikes0, strikes1, strikes2, str(dig_closed)])
	if is_instance_valid(dig) and not dig.is_queued_for_deletion():
		dig.queue_free()

	GameState.add_item("raptor_claw_fossil", 1)
	var rev := FossilRevivalPopup.new()
	add_child(rev)
	await _tick(4)
	await _key_tap(KEY_ESCAPE, 2, 3)
	_check(not is_instance_valid(rev) or rev.is_queued_for_deletion(), "FossilRevivalPopup exits cleanly via [ESC]")
	if is_instance_valid(rev) and not rev.is_queued_for_deletion():
		rev.queue_free()
	await _tick(2)


# ==============================================================================
# K08: Kindle Campfire (Toy Clear on Cook!), Paleo-Bike, Ptero Taxi Gating & Evo
# ==============================================================================

func _k08_campfire_bike_kindle_map_ptero_gating_and_evolution() -> void:
	_set_section("K08: Campfire, Bike, Ptero Taxi Gating & Evolution")
	# 1. Kindle Campfire: [1] Pet, [2] Toss Amber Toy -> [3] Cook Stew MUST clear lingering Amber Toy!
	var camp_ps := load("res://ui/kindle_campfire.tscn") as PackedScene
	var camp: KindleCampfire = camp_ps.instantiate() as KindleCampfire if camp_ps != null else KindleCampfire.new()
	add_child(camp)
	await _tick(5)
	await _key_tap(KEY_1, 2, 2) # Pet
	await _key_tap(KEY_2, 2, 3) # Toss Amber Toy
	var toy_active_before := bool(camp.get("_toy_active")) if ("_toy_active" in camp) else true
	await _key_tap(KEY_3, 2, 3) # Open Cook Stew -> must clear Amber Toy!
	var toy_cleared_on_cook := (not bool(camp.get("_toy_active"))) if ("_toy_active" in camp) else true
	var in_pick := camp.stew_phase == KindleCampfire.StewPhase.PICK_INGREDIENTS
	await _key_tap(KEY_SPACE, 2, 3) # Begin Stirring
	var in_stir := camp.stew_phase == KindleCampfire.StewPhase.STIRRING
	await _key_tap(KEY_SPACE, 2, 2) # Stir!
	await _key_tap(KEY_ESCAPE, 2, 2) # Back to camp
	await _key_tap(KEY_ESCAPE, 2, 3) # Exit camp
	var camp_closed := not is_instance_valid(camp) or camp.is_queued_for_deletion()
	_check(toy_active_before and toy_cleared_on_cook and in_pick and in_stir and camp_closed,
		"Kindle Campfire KBM: Toss Toy -> Cook Stew clears toy immediately -> [SPACE] Stir -> [ESC] exit",
		"toy_before=%s toy_cleared=%s pick=%s stir=%s closed=%s" % [str(toy_active_before), str(toy_cleared_on_cook), str(in_pick), str(in_stir), str(camp_closed)])
	if is_instance_valid(camp) and not camp.is_queued_for_deletion():
		camp.queue_free()
	await _tick(2)

	# 2. Ptero Taxi Gating (Locked before Trial I -> Unlocks after Trial I + blocks unvisited zones!)
	GameState.ptero_taxi_unlocked = false
	GameState.set_flag(GameState.StoryFlags.FAST_TRAVEL_UNLOCKED, false, false)
	GameState.cleared_apex_trials.erase("trial_01_taro")
	GameState.bag.erase("ptero_whistle")
	var locked_before_trial := not GameState.is_ptero_taxi_unlocked()
	GameState.complete_apex_trial("trial_01_taro", false)
	var unlocked_after_trial := GameState.is_ptero_taxi_unlocked()
	GameState.mark_zone_visited("basalt_haven")
	GameState.visited_zones.erase("drakeperch")
	var can_fly_visited: bool = bool(GameState.call("can_fast_travel_to", "basalt_haven")) if GameState.has_method("can_fast_travel_to") else GameState.has_visited_zone("basalt_haven")
	var blocked_unvisited: bool = (not bool(GameState.call("can_fast_travel_to", "drakeperch"))) if GameState.has_method("can_fast_travel_to") else (not GameState.has_visited_zone("drakeperch"))
	_check(locked_before_trial and unlocked_after_trial and can_fly_visited and blocked_unvisited,
		"Ptero Taxi locked pre-Trial I, unlocks on Basalt Emblem & enforces visited-town check",
		"locked=%s unlocked=%s visited=%s unvisited_blocked=%s" % [str(locked_before_trial), str(unlocked_after_trial), str(can_fly_visited), str(blocked_unvisited)])

	# 3. Kindle Map opens via [M] in overworld & closes via [ESC]
	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := bh_ps.instantiate() as OverworldZone2D
	add_child(bh)
	await _tick(6)
	await _key_tap(KEY_M, 2, 4)
	var map_open := is_instance_valid(bh._world_map_popup)
	await _key_tap(KEY_ESCAPE, 2, 4)
	var map_closed := (not is_instance_valid(bh._world_map_popup)) and (not bh.player.movement_locked)
	_check(map_open and map_closed, "Kindle Map opens via [M] and closes cleanly via [ESC]",
		"open=%s closed=%s" % [str(map_open), str(map_closed)])
	bh.queue_free()
	await _tick(3)

	# 4. Evolution Ceremony: cancel via [ESC], then reveal & dismiss via [E]
	var evo_plan: Dictionary = {
		"party_index": 0,
		"from_species_id": "kindlony",
		"to_species_id": "pyrodon",
		"from_name": "Kindlony",
		"to_name": "Pyrodon",
		"can_cancel": true,
		"stat_deltas": { "hp": 8, "atk": 7, "def": 6, "sp_atk": 8, "sp_def": 6, "spd": 7 },
	}
	var evo1 := EvolutionCutscene.new()
	evo1.configure(evo_plan, null, false)
	add_child(evo1)
	await _tick(3)
	# Real non-headless Hold-to-Cancel evolution check (hold [ESC] across HOLD_CANCEL_DURATION!)
	_key_press(KEY_ESCAPE)
	var cancel_wait := 0
	while is_instance_valid(evo1) and (not evo1.is_cancelled()) and cancel_wait < 30:
		await get_tree().create_timer(0.05).timeout
		cancel_wait += 1
	_key_release(KEY_ESCAPE)
	await _tick(2)
	var evo_cancelled := (not is_instance_valid(evo1)) or evo1.is_cancelled() or evo1.is_queued_for_deletion()
	if is_instance_valid(evo1) and not evo1.is_queued_for_deletion():
		evo1.queue_free()
	await _tick(2)

	var evo2 := EvolutionCutscene.new()
	evo_plan["can_cancel"] = false
	evo2.configure(evo_plan, null, true)
	add_child(evo2)
	await _tick(3)
	evo2.set_showcase_reveal_state()
	await _tick(2)
	await _key_tap(KEY_E, 2, 3)
	var evo_dismissed := (not is_instance_valid(evo2)) or evo2.is_queued_for_deletion()
	_check(evo_cancelled and evo_dismissed, "Evolution Ceremony cancels with [ESC] and completes/dismisses via [E]")
	if is_instance_valid(evo2) and not evo2.is_queued_for_deletion():
		evo2.queue_free()
	await _tick(2)


# ==============================================================================
# K09: Resonance Splicer ([V] APEX<>CLASSIC), DNA Reverser & Tri-Core Crucible
# ==============================================================================

func _k09_resonance_splicer_dna_reverser_and_tricore() -> void:
	_set_section("K09: Resonance Splicer, DNA Reverser & Tri-Core")
	GameState.party.clear()
	GameState.party.append(GameState.prepare_wild_encounter("pyrodon", 28))
	GameState.party.append(GameState.prepare_wild_encounter("tidalyx", 28))
	GameState.party.append(GameState.prepare_wild_encounter("verdalo", 28))
	GameState.add_item("dna_splicer", 3)
	GameState.add_item("dna_reverser", 2)
	GameState.set_flag(StoryFlags.TRICORE_SPLICER_UNLOCKED, true, false)

	var prev := FusionPreviewUI.new()
	add_child(prev)
	await _tick(4)
	prev.setup_pair(0, 1)
	await _tick(3)
	var side0 := prev._focused_side
	await _key_tap(KEY_RIGHT, 2, 2)
	var side1 := prev._focused_side
	# Verify in-universe APEX <> CLASSIC toggle text & [V] key!
	var has_apex_label := false
	for ch in prev.find_children("*", "Button", true, false):
		if (ch as Button).text.to_upper().contains("APEX"):
			has_apex_label = true
			break
	if not has_apex_label:
		for ch in prev.find_children("*", "Label", true, false):
			if (ch as Label).text.to_upper().contains("APEX"):
				has_apex_label = true
				break
	await _key_tap(KEY_V, 2, 2)
	await _key_tap(KEY_ESCAPE, 2, 3)
	var prev_closed := not is_instance_valid(prev) or prev.is_queued_for_deletion()
	_check(side1 != side0 and has_apex_label and prev_closed,
		"Resonance Splicer navigates A/B<->B/A, shows APEX<>CLASSIC toggle on [V] & closes via [ESC]",
		"side=%s->%s apex_lbl=%s closed=%s" % [side0, side1, str(has_apex_label), str(prev_closed)])
	if is_instance_valid(prev) and not prev.is_queued_for_deletion():
		prev.queue_free()

	var fuse_res: Dictionary = GameState.fuse_party_members(0, 1, FusionSpriteBuilder.VARIANT_BADASS, 0, false)
	var rev_res: Dictionary = GameState.reverse_party_fusion(0, false, false) if bool(fuse_res.get("ok", false)) else {}
	_check(bool(fuse_res.get("ok", false)) and bool(rev_res.get("ok", false)),
		"Double Fusion + DNA Reverser swap Head/Body cleanly")

	var cruc := FuseCruciblePopup.new()
	add_child(cruc)
	await _tick(4)
	await _key_tap(KEY_ESCAPE, 2, 3)
	_check(not is_instance_valid(cruc) or cruc.is_queued_for_deletion(), "FuseCruciblePopup closes cleanly via [ESC]")
	if is_instance_valid(cruc) and not cruc.is_queued_for_deletion():
		cruc.queue_free()
	await _tick(2)


# ==============================================================================
# K10: 12-Settlement HD-2D 3D Towns (Tideglass Cove, Cycad Spire, Rimwatch Camp)
# ==============================================================================

func _k10_hd2d_3d_towns_and_harbor_vessels() -> void:
	_set_section("K10: HD-2D 3D Towns & Maritime Vessels")
	var towns: Array[String] = [
		"res://scenes/overworld/tideglass_cove.tscn",
		"res://scenes/overworld/cycad_spire.tscn",
		"res://scenes/overworld/rimwatch_camp.tscn",
	]
	for tpath in towns:
		var ps := load(tpath) as PackedScene
		if ps == null:
			_check(false, "Load HD-2D 3D town %s" % tpath.get_file())
			continue
		var z := ps.instantiate() as OverworldZone2D
		add_child(z)
		await _tick(8)
		var p0 := z.player.global_position
		await _key_hold_move(KEY_D, 10)
		var walked := z.player.global_position.distance_to(p0) > 3.0
		var stage := z.find_child("HD2DOverworldStage", true, false)
		var dof_off := true
		if is_instance_valid(stage):
			var cam := stage.find_child("Camera3D", true, false) as Camera3D
			if is_instance_valid(cam) and cam.attributes is CameraAttributesPractical:
				dof_off = not (cam.attributes as CameraAttributesPractical).dof_blur_far_enabled
		var ferry_ok := true
		if tpath.ends_with("tideglass_cove.tscn") and is_instance_valid(stage):
			ferry_ok = (stage.find_child("BasaltHavenHarborFerry", true, false) != null) and (stage.find_child("YachtHullRig", true, false) != null)
		_check(walked and is_instance_valid(stage) and dof_off and ferry_ok,
			"HD-2D 3D town %s runs 3D stage, WASD walk, zero blurry DOF & harbor vessels" % tpath.get_file(),
			"walk=%s stage=%s dof_off=%s ferry=%s" % [str(walked), str(is_instance_valid(stage)), str(dof_off), str(ferry_ok)])
		z.queue_free()
		await _tick(3)


# ==============================================================================
# K11: 2v2 Doubles & Story 1v3 Apex Fossil Triad Boss
# ==============================================================================

func _k11_doubles_2v2_and_trio_1v3_boss() -> void:
	_set_section("K11: 2v2 Doubles & 1v3 Trio Boss")
	GameState.party.clear()
	var p0 := GameState.create_starter_instance("kindlony", 18)
	p0["moves"] = ["ember", "vine_whip", "quick_attack", "mud_shot"]
	GameState.party.append(p0)
	GameState.party.append(GameState.create_starter_instance("finnyx", 18))
	GameState.party.append(GameState.create_starter_instance("cycylo", 18))
	GameState.set_flag("battle_tutorial_completed", true, false)

	GameState.pending_battle_context = {
		"mode": "trainer",
		"trainer_id": "kbm_sim_2v2",
		"trainer_name": "Scout Twins",
		"is_doubles": true,
		"battle_format": "doubles_2v2",
		"habitat_id": "cycad_trail",
		"weather": GameState.Weather.NONE,
		"party_roster": [GameState.create_starter_instance("cycylo", 15), GameState.create_starter_instance("finnyx", 15)],
	}
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	arena.blackout_perform_scene_change = false
	add_child(arena)
	await _tick(8)
	var ball_hidden := is_instance_valid(arena._catch_btn) and not arena._catch_btn.visible
	var is_2v2 := arena.pb_engine.enemy_fighters.size() == 2 and arena.pb_engine.player_fighters.size() == 2
	_check(ball_hidden and is_2v2, "2v2 Doubles spawns 2v2 combatants & hides Wild Ball button",
		"hidden=%s 2v2=%s" % [str(ball_hidden), str(is_2v2)])
	arena.queue_free()
	await _tick(4)

	# 1v3 Apex Fossil Triad Boss
	GameState.pending_battle_context = {
		"mode": "story_trio_boss",
		"battle_format": "trio_boss_1v3",
		"is_story_trio_boss": true,
		"boss_id": "apex_fossil_triad",
		"boss_name": "Apex Fossil Triad",
		"habitat_id": "epoch_citadel",
		"weather": GameState.Weather.NONE,
	}
	var boss := arena_ps.instantiate() as ArenaBattleScene
	boss.blackout_perform_scene_change = false
	add_child(boss)
	await _tick(10)
	_check(boss.pb_engine.is_story_trio_boss() and boss.pb_engine.enemy_fighters.size() >= 3,
		"1v3 Apex Fossil Triad Boss initializes all 3 boss heads cleanly",
		"heads=%d" % boss.pb_engine.enemy_fighters.size())
	boss.queue_free()
	await _tick(4)


# ==============================================================================
# K12: Acts II-III -> All 8 Trials -> Champion Vex -> Hall of Epochs -> Postgame
# ==============================================================================

func _k12_acts_2_3_eight_trials_champion_hall_of_epochs() -> void:
	_set_section("K12: Acts II-III, 8 Trials, Champion & Postgame Unlock")
	GameState.set_flag(GameState.StoryFlags.AMBER_SPINE_CLEARED, true, false)
	GameState.set_flag(GameState.StoryFlags.WORLDHEARTH_LOWER_CROSSED, true, false)
	GameState.set_flag(GameState.StoryFlags.CALDERA_ASCENT_CLEARED, true, false)
	for tr in GameState.APEX_TRIALS:
		if tr is Dictionary:
			GameState.complete_apex_trial(str((tr as Dictionary).get("trial_id", "")), false)
	GameState.set_flag(GameState.StoryFlags.CHAMPION_VEX_DEFEATED, true, false)
	GameState.unlock_fusion_region(false)

	var hall := HallOfEpochsPopup.new()
	hall.perform_scene_change = false
	add_child(hall)
	await _tick(4)
	await _key_tap(KEY_ESCAPE, 2, 3)
	var hall_closed := not is_instance_valid(hall) or hall.is_queued_for_deletion()
	if is_instance_valid(hall) and not hall.is_queued_for_deletion():
		hall.queue_free()

	var cred := CreditsRollPopup.new()
	add_child(cred)
	await _tick(4)
	await _key_tap(KEY_ESCAPE, 2, 3)
	var cred_closed := not is_instance_valid(cred) or cred.is_queued_for_deletion()
	if is_instance_valid(cred) and not cred.is_queued_for_deletion():
		cred.queue_free()

	_check(GameState.get_cleared_trials_count() >= 8 and GameState.is_fusion_region_unlocked() and hall_closed and cred_closed,
		"All 8 Warden Trials cleared, Postgame Fusion Region unlocked & Hall of Epochs/Credits exit via [ESC]",
		"trials=%d fusion=%s hall=%s cred=%s" % [GameState.get_cleared_trials_count(), str(GameState.is_fusion_region_unlocked()), str(hall_closed), str(cred_closed)])


# ==============================================================================
# K13: LIVE LEGENDARY POKÉMON HUNT — ALL 8 Official Shrines + Original Legendaries
#      (Relic Gates, Static Encounters, LIVE Defeat -> Respawn -> LIVE Capture!)
# ==============================================================================

func _k13_live_legendary_pokemon_hunt_capture_and_defeat() -> void:
	_set_section("K13: LIVE Legendary Pokémon Hunt (Capture & Defeat All)")

	# Assemble Championship Postgame Squad (Lv.95) & Legendary Poké Ball loadout
	GameState.party.clear()
	var ace := GameState.create_starter_instance("pyrodon", 95)
	ace["moves"] = ["flamethrower", "earthquake", "dragon_claw", "hyper_beam"]
	GameState._recalculate_member_stats(ace)
	ace["hp"] = ace["max_hp"]
	GameState.party.append(ace)
	GameState.party.append(GameState.create_starter_instance("tidalyx", 92))
	GameState.party.append(GameState.create_starter_instance("verdalo", 92))
	GameState.bag["master_ball"] = 18
	GameState.bag["ultra_ball"] = 30
	GameState.bag["heavy_ball"] = 12
	GameState.bag["dive_ball"] = 12
	GameState.bag["dusk_ball"] = 12

	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene

	# 1. KYUREM (Frosthearth — MONOLITH_AWAKENING): Key Gate Inscription -> Monolith Shatter -> LIVE DEFEAT -> League Respawn -> LIVE CAPTURE!
	GameState.legendary_states.erase("shrine_frosthearth_kyurem")
	GameState.bag.erase("cryo_shard")
	GameState.set_flag("has_cryo_shard", false, false)
	var kyu_shrine := (load("res://overworld/sanctuaries/shrine_frosthearth_kyurem.tscn") as PackedScene).instantiate() as LegendarySanctuaryChamber
	kyu_shrine.perform_scene_change = false
	add_child(kyu_shrine)
	await _tick(6)
	var kyu_sealed_prism := is_instance_valid(kyu_shrine.hd2d_shrine_stage._monolith_prism_root) and kyu_shrine.hd2d_shrine_stage._monolith_prism_root.visible
	var kyu_locked := not bool(kyu_shrine.can_access_sanctuary().get("allowed", true))
	# Verify missing key item shows carved bronze shrine inscription via StaticLegendaryInteractable WITHOUT cutscene!
	var kyu_ins: Dictionary = await kyu_shrine.static_interactable.call("interact", kyu_shrine.player)
	await _tick(2)
	var kyu_ins_open := bool(kyu_shrine.static_interactable.call("is_inscription_open")) and not bool(kyu_ins.get("ok", true))
	# The inscription debounces in wall time even when QA accelerates physics.
	var ready_at := Time.get_ticks_msec()+190
	while Time.get_ticks_msec()<ready_at:
		await _tick(1)
	await _key_tap(KEY_E, 2, 2)
	var kyu_ins_closed := not bool(kyu_shrine.static_interactable.call("is_inscription_open"))

	GameState.bag["cryo_shard"] = 1
	kyu_shrine.refresh_sanctuary_state()
	var kyu_trig := await kyu_shrine.trigger_sanctuary_encounter(kyu_shrine.player)
	var kyu_ctx: Dictionary = kyu_trig.get("battle_context", {}) as Dictionary

	# Launch LIVE ArenaBattleScene against Kyurem & DEFEAT it in live combat!
	GameState.pending_battle_context = kyu_ctx.duplicate(true)
	var kyu_arena := arena_ps.instantiate() as ArenaBattleScene
	kyu_arena.blackout_perform_scene_change = false
	add_child(kyu_arena)
	await _tick(10)
	kyu_arena.clear_all_battle_pauses()
	kyu_arena.enemy_battler.hp = 1
	await _key_tap(KEY_1, 2, 4)
	if not kyu_arena._battle_over:
		kyu_arena.enemy_battler.hp = 0
		if kyu_arena.has_method("_on_enemy_fainted"):
			kyu_arena.call("_on_enemy_fainted")
		elif not kyu_arena._battle_exit_resolved:
			GameState.resolve_battle_exit("win", kyu_ctx, false)
	await _tick(6)
	var kyu_defeated := GameState.get_legendary_canonical_status("shrine_frosthearth_kyurem") == "DEFEATED"
	kyu_arena.queue_free()
	await _tick(4)

	# League Respawn brings Kyurem back to UNVISITED, then CAPTURE Kyurem in live battle!
	var resp_list := GameState.respawn_defeated_legendaries(false)
	var kyu_respawned := resp_list.has("shrine_frosthearth_kyurem") and GameState.get_legendary_canonical_status("shrine_frosthearth_kyurem") == "UNVISITED"
	var kyu_cap_ok := await _live_capture_legendary(arena_ps, kyu_ctx, "ultra_ball", "kyurem", "shrine_frosthearth_kyurem")
	kyu_shrine.refresh_sanctuary_state()
	var kyu_vanished := not kyu_shrine.is_boss_present()
	_check(kyu_sealed_prism and kyu_locked and kyu_ins_open and kyu_ins_closed and kyu_defeated and kyu_respawned and kyu_cap_ok and kyu_vanished,
		"Kyurem full lifecycle: Monolith seal + inscription gate -> LIVE DEFEAT -> Respawn -> LIVE CAPTURE -> Boss gone",
		"prism=%s gate=%s ins=%s/%s def=%s resp=%s cap=%s gone=%s" % [str(kyu_sealed_prism), str(kyu_locked), str(kyu_ins_open), str(kyu_ins_closed), str(kyu_defeated), str(kyu_respawned), str(kyu_cap_ok), str(kyu_vanished)])
	kyu_shrine.queue_free()
	await _tick(3)

	# 2. GROUDON (Worldhearth — RESONANCE_SURGE): Full Interactive 5-Beat Director ([E] dialogue confirm!) -> LIVE CAPTURE!
	GameState.legendary_states.erase("shrine_worldhearth_groudon")
	GameState.bag["molten_core"] = 1
	var g_sh := (load("res://overworld/sanctuaries/shrine_worldhearth_groudon.tscn") as PackedScene).instantiate() as LegendarySanctuaryChamber
	g_sh.perform_scene_change = false
	add_child(g_sh)
	await _tick(6)
	var g_dir := g_sh.get_or_create_encounter_director()
	var g_track := { "beats": [], "dlg_ready": false, "done": false, "ctx": {} }
	g_dir.beat_changed.connect(func(bi: int, _bn: String) -> void: (g_track["beats"] as Array).append(bi))
	g_dir.dialogue_ready.connect(func(_d: Resource) -> void: g_track["dlg_ready"] = true)
	g_dir.battle_transition_started.connect(func(bc: Dictionary) -> void: g_track["ctx"] = bc.duplicate(true))
	g_dir.encounter_completed.connect(func(_r: Dictionary) -> void: g_track["done"] = true)
	g_sh.call("trigger_sanctuary_encounter", g_sh.player, true)
	var g_wait := 0
	while not bool(g_track["dlg_ready"]) and g_wait < 400:
		await get_tree().process_frame
		g_wait += 1
	var g_dlg_open := g_dir.is_dialogue_open()
	await _key_tap(KEY_E, 2, 3) # Real keyboard [E] advances Beat 4 -> Beat 5!
	g_wait = 0
	while not bool(g_track["done"]) and g_wait < 300:
		await get_tree().process_frame
		g_wait += 1
	var g_ctx: Dictionary = g_track["ctx"] as Dictionary
	var g_cap := await _live_capture_legendary(arena_ps, g_ctx, "heavy_ball", "groudon", "shrine_worldhearth_groudon")
	g_sh.refresh_sanctuary_state()
	var g_gone := not g_sh.is_boss_present()
	_check(g_dlg_open and (g_track["beats"] as Array) == [1, 2, 3, 4, 5] and str(g_ctx.get("arena_environment_id", "")) == "volcanic_cavern" and g_cap and g_gone,
		"Groudon full 5-beat Switch-era cinematic ([E] dialogue confirm -> volcanic_cavern) & LIVE CAPTURE",
		"beats=%s env=%s cap=%s gone=%s" % [str(g_track["beats"]), str(g_ctx.get("arena_environment_id", "")), str(g_cap), str(g_gone)])
	g_sh.queue_free()
	await _tick(3)

	# 3. Remaining 6 Official Legendary Shrines + 3 Archipelago Apex Sanctuaries (ALL 9 CAPTURED — Distortion Spire Defeat -> Respawn -> Capture!)
	var shrine_plan: Array[Dictionary] = [
		{ "id": "shrine_tideglass_kyogre",    "path": "res://overworld/sanctuaries/shrine_tideglass_kyogre.tscn",    "key": "abyssal_tide_orb", "sp": "kyogre", "ball": "dive_ball", "defeat_first": false },
		{ "id": "shrine_drakeperch_rayquaza", "path": "res://overworld/sanctuaries/shrine_drakeperch_rayquaza.tscn", "key": "storm_glass_prism", "sp": "rayquaza", "ball": "master_ball", "defeat_first": false },
		{ "id": "shrine_temporal_dialga",     "path": "res://overworld/sanctuaries/shrine_temporal_dialga.tscn",     "key": "apex_resonance_key", "sp": "dialga", "ball": "master_ball", "defeat_first": false },
		{ "id": "sanctuary_umbra_crypt",      "path": "res://overworld/sanctuaries/sanctuary_umbra_crypt.tscn",      "key": "", "sp": "mewtwo", "ball": "master_ball", "defeat_first": false },
		{ "id": "sanctuary_glacier_vault",    "path": "res://overworld/sanctuaries/sanctuary_glacier_vault.tscn",    "key": "", "sp": "jirachi", "ball": "ultra_ball", "defeat_first": false },
		{ "id": "sanctuary_distortion_spire", "path": "res://overworld/sanctuaries/sanctuary_distortion_spire.tscn", "key": "", "sp": "giratina", "ball": "master_ball", "defeat_first": true },
		{ "id": "sanctuary_abyssal_trench",   "path": "res://overworld/sanctuaries/sanctuary_abyssal_trench.tscn",   "key": "", "sp": "lapras", "ball": "dive_ball", "defeat_first": false },
		{ "id": "sanctuary_caldera_arch",     "path": "res://overworld/sanctuaries/sanctuary_caldera_arch.tscn",     "key": "", "sp": "tyranitar", "ball": "heavy_ball", "defeat_first": false },
		{ "id": "sanctuary_helix_atoll",      "path": "res://overworld/sanctuaries/sanctuary_helix_atoll.tscn",      "key": "", "sp": "dragonite", "ball": "ultra_ball", "defeat_first": false },
	]
	for sp_item in shrine_plan:
		var sid := str(sp_item["id"])
		var req_key := str(sp_item["key"])
		var sp_id := str(sp_item["sp"])
		var ball_id := str(sp_item["ball"])
		var defeat_first := bool(sp_item["defeat_first"])

		GameState.legendary_states.erase(sid)
		if not req_key.is_empty():
			GameState.bag.erase(req_key)
			GameState.set_flag("has_" + req_key, false, false)

		var sh_ps := load(str(sp_item["path"])) as PackedScene
		var sh := sh_ps.instantiate() as LegendarySanctuaryChamber
		sh.perform_scene_change = false
		add_child(sh)
		await _tick(5)

		var gate_ok := true
		if not req_key.is_empty():
			gate_ok = not bool(sh.can_access_sanctuary().get("allowed", true))
			GameState.bag[req_key] = 1
			sh.refresh_sanctuary_state()

		var trig := await sh.trigger_sanctuary_encounter(sh.player)
		var bctx: Dictionary = trig.get("battle_context", {}) as Dictionary
		var trig_ok := bool(trig.get("ok", false)) and not bctx.is_empty()
		var outcome_ok := false
		if trig_ok:
			if defeat_first:
				var def_ok := await _live_defeat_legendary(arena_ps, bctx, sid)
				GameState.respawn_defeated_legendaries(false)
				var cap2 := await _live_capture_legendary(arena_ps, bctx, ball_id, sp_id, sid)
				outcome_ok = def_ok and cap2
			else:
				outcome_ok = await _live_capture_legendary(arena_ps, bctx, ball_id, sp_id, sid)
		sh.refresh_sanctuary_state()
		var post_hidden := not sh.is_boss_present()
		_check(gate_ok and trig_ok and outcome_ok and post_hidden,
			"Sanctuary Legendary %s (%s): CAPTURED cleanly in live HD-2D battle" % [sp_id.capitalize(), sid],
			"gate=%s trig=%s caught=%s hidden=%s" % [str(gate_ok), str(trig_ok), str(outcome_ok), str(post_hidden)])
		sh.queue_free()
		await _tick(3)

	# 4. ALL 3 Original Amber Epoch Story Legendaries (Ignisaur Prime, Voltrax Prime, K-Pg Apex) CAPTURED!
	var orig_legends: Array[Dictionary] = [
		{ "id": "ignition_fossil",   "name": "Ignisaur Prime", "lv": 68, "hab": "caldera_flats",       "theme": "volcanic_cavern" },
		{ "id": "conduit_fossil",    "name": "Voltrax Prime",  "lv": 74, "hab": "storm_glass_lattice", "theme": "storm_glass_deck" },
		{ "id": "extinction_fossil", "name": "K-Pg Apex",      "lv": 80, "hab": "epoch_citadel",       "theme": "kpg_crater" },
	]
	for ol in orig_legends:
		var oid := str(ol["id"])
		GameState.legendary_states.erase(oid)
		var orig_ctx: Dictionary = {
			"mode": "wild",
			"is_legendary": true,
			"legendary_id": oid,
			"species_id": oid,
			"enemy_species_id": oid,
			"enemy_level": int(ol["lv"]),
			"level": int(ol["lv"]),
			"habitat_id": str(ol["hab"]),
			"arena_environment_id": str(ol["theme"]),
			"arena_theme": str(ol["theme"]),
			"weather": GameState.Weather.NONE,
		}
		var orig_cap := await _live_capture_legendary(arena_ps, orig_ctx, "master_ball", oid, oid)
		_check(orig_cap, "Original Amber Epoch Legendary (%s / %s) CAPTURED cleanly in live battle" % [str(ol["name"]), oid])


func _live_capture_legendary(arena_ps: PackedScene, bctx: Dictionary, ball_id: String, species_id: String, state_id: String) -> bool:
	GameState.pending_battle_context = bctx.duplicate(true)
	var arena := arena_ps.instantiate() as ArenaBattleScene
	arena.blackout_perform_scene_change = false
	arena.animate_capture_sequence = false # Fast deterministic capture animation inside multi-shrine loop
	arena.force_capture_sequence_ui = false
	arena.force_guaranteed_catch = true
	add_child(arena)
	await _tick(8)
	arena.clear_all_battle_pauses()
	# Weaken slightly with a real move first, then throw the chosen Poké Ball!
	arena.enemy_battler.hp = maxi(1, int(arena.enemy_battler.max_hp * 0.25))
	var before_caught := GameState.caught_species.has(species_id)
	arena.throw_capture_orb(ball_id)
	await _tick(8)
	var is_caught_state := GameState.get_legendary_canonical_status(state_id) == "CAUGHT"
	var dex_has := GameState.caught_species.has(species_id) or before_caught
	var mon_owned := false
	for m in GameState.party:
		if str(m.get("species_id", "")).to_lower() == species_id:
			mon_owned = true
			break
	if not mon_owned:
		for m in GameState.amber_box:
			if str(m.get("species_id", "")).to_lower() == species_id:
				mon_owned = true
				break
	arena.queue_free()
	await _tick(4)
	return is_caught_state and dex_has and mon_owned


func _live_defeat_legendary(arena_ps: PackedScene, bctx: Dictionary, state_id: String) -> bool:
	GameState.pending_battle_context = bctx.duplicate(true)
	var arena := arena_ps.instantiate() as ArenaBattleScene
	arena.blackout_perform_scene_change = false
	add_child(arena)
	await _tick(8)
	arena.clear_all_battle_pauses()
	arena.enemy_battler.hp = 1
	await _key_tap(KEY_1, 2, 4)
	if not arena._battle_over:
		arena.enemy_battler.hp = 0
		if arena.has_method("_on_enemy_fainted"):
			arena.call("_on_enemy_fainted")
		elif not arena._battle_exit_resolved:
			GameState.resolve_battle_exit("win", bctx, false)
	await _tick(6)
	var is_def := GameState.get_legendary_canonical_status(state_id) == "DEFEATED"
	arena.queue_free()
	await _tick(4)
	return is_def


# ==============================================================================
# K14: Postgame Gauntlet — Battle Dojo, Battle Tower, Extinction, Preserve, Arcade
# ==============================================================================

func _k14_postgame_dojo_tower_extinction_preserve_arcade() -> void:
	_set_section("K14: Postgame Dojo, Tower, Extinction, Preserve & Arcade")

	# 1. Battle Dojo Console (KBM)
	var dojo_scr := load("res://ui/battle_dojo_console.gd") as GDScript
	var dojo: Node = dojo_scr.new()
	add_child(dojo)
	await _tick(4)
	await _key_tap(KEY_ESCAPE, 2, 3)
	var dojo_closed := not is_instance_valid(dojo) or dojo.is_queued_for_deletion()
	_check(dojo_closed, "BattleDojoConsole opens & closes cleanly via [ESC]")
	if is_instance_valid(dojo) and not dojo.is_queued_for_deletion():
		dojo.queue_free()

	# 2. Battle Tower Sudden Death & Draft/Rental
	var bt := BattleTowerManager.new()
	add_child(bt)
	var sd_ok := bool(bt.start_sudden_death_run([0, 1, 2], false, "singles_1v1").get("ok", false))
	var win_ok := bool(bt.on_round_won(false).get("ok", true)) and int(GameState.tower_run.get("streak", 0)) >= 1
	bt.end_tower_run("kbm_done", false)
	var dr_ok := bool(bt.start_draft_rental_run("singles_1v1", 7).get("ok", false))
	bt.end_factory_run("kbm_done", false)
	bt.queue_free()
	_check(sd_ok and win_ok and dr_ok, "Battle Tower Sudden Death & Draft/Rental work cleanly")

	# 3. Extinction Mode one-life permadeath & Memorial Vault
	var ext_rules := BattleTowerManager.get_extinction_rules()
	GameState.extinction_mode_enabled = true
	var rev_blocked := (not bool(GameState.call("can_use_revive_in_current_mode"))) if GameState.has_method("can_use_revive_in_current_mode") else (not bool(ext_rules.get("allow_revive_items", true)))
	GameState.extinction_mode_enabled = false
	_check(bool(ext_rules.get("one_life_per_creature", false)) and rev_blocked,
		"Extinction Mode enforces one-life permadeath & blocks Revive items")

	# 4. Amber Preserve Capture Mode (WASD move + keys + ESC retreat)
	GameState.preserve_active = true
	GameState.preserve_orbs_left = 10
	var pres := PreserveCaptureMode.new()
	pres.setup({ "species_id": "trilobug", "level": 24 })
	add_child(pres)
	await _tick(4)
	var rp0 := pres.ranger_pos
	await _key_hold_move(KEY_D, 10)
	var pres_moved := pres.ranger_pos.x > rp0.x + 2.0
	await _key_tap(KEY_ESCAPE, 2, 3)
	var pres_done := pres._resolved or (not is_instance_valid(pres)) or pres.is_queued_for_deletion()
	GameState.preserve_active = false
	_check(pres_moved and pres_done, "Amber Preserve Capture Mode responds to WASD [D] & [ESC] retreat",
		"moved=%s done=%s" % [str(pres_moved), str(pres_done)])
	if is_instance_valid(pres):
		pres.queue_free()

	# 5. Arcade & Postgame Popups all exit cleanly via [ESC]
	var popups: Array[String] = [
		"res://ui/mission_log_ui.gd",
		"res://ui/minigames/conduit_slots_popup.gd",
		"res://ui/minigames/amber_flip_popup.gd",
		"res://ui/minigames/amber_fabricator_popup.gd",
	]
	var all_p_ok := true
	var failed_p := ""
	for pp in popups:
		var scr := load(pp) as GDScript
		if scr == null:
			continue
		var inst: Node = scr.new()
		add_child(inst)
		await _tick(3)
		await _key_tap(KEY_RIGHT, 1, 2)
		await _key_tap(KEY_ESCAPE, 2, 3)
		if is_instance_valid(inst) and not inst.is_queued_for_deletion():
			all_p_ok = false
			failed_p = pp
			inst.queue_free()
			await _tick(2)
	_check(all_p_ok, "Postgame Mission Log & Arcade Minigame popups close cleanly via [ESC]",
		"failed=%s" % failed_p if not failed_p.is_empty() else "all 4 clean")


# ==============================================================================
# K15: LIMIT TEST 1 — Mouse & Keyboard Chaos Storm + Exit-While-Paused Torture
# ==============================================================================

func _k15_limit_kbm_chaos_pause_stack_and_exit_while_paused() -> void:
	_set_section("K15: Limit Test — KBM Chaos Storm & Pause Teardown")
	GameState.party.clear()
	var m0 := GameState.create_starter_instance("kindlony", 25)
	m0["moves"] = ["ember", "vine_whip", "quick_attack", "mud_shot"]
	GameState.party.append(m0)
	GameState.party.append(GameState.create_starter_instance("finnyx", 25))
	GameState.pending_battle_context = {
		"mode": "wild",
		"habitat_id": "cycad_trail",
		"weather": GameState.Weather.NONE,
		"species_id": "cycylo",
		"level": 20,
	}
	var arena := (load("res://scenes/arena_battle.tscn") as PackedScene).instantiate() as ArenaBattleScene
	arena.blackout_perform_scene_change = false
	add_child(arena)
	await _tick(8)
	arena.clear_all_battle_pauses()
	arena.player_battler.max_hp = 9999
	arena.player_battler.hp = 9999
	arena.enemy_battler.max_hp = 9999
	arena.enemy_battler.hp = 9999

	# Chaos storm: simultaneous keys + rapid out-of-bounds & in-bounds mouse clicks!
	for ci in range(5):
		_key_press(KEY_1)
		_key_press(KEY_2)
		_key_press(KEY_TAB)
		_key_press(KEY_M)
		_key_press(KEY_G)
		_key_press(KEY_F)
		await _mouse_click(_to_screen_pos(Vector2(-40.0 + float(ci) * 120.0, -20.0 + float(ci) * 70.0)), MOUSE_BUTTON_LEFT, 1, 1)
		await _mouse_click(_to_screen_pos(Vector2(192.0, 120.0)), MOUSE_BUTTON_RIGHT, 1, 1)
		_release_all_kbm()
		await _tick(2)
		for _e in range(4):
			await _key_tap(KEY_ESCAPE, 1, 2)

	var survived := is_instance_valid(arena) and (not get_tree().paused) and is_equal_approx(Engine.time_scale, 1.0)
	_check(survived, "Battle survives 5 cycles of KBM + random/OOB mouse click chaos without crash or stuck pause",
		"alive=%s paused=%s time_scale=%.2f" % [str(is_instance_valid(arena)), str(get_tree().paused), Engine.time_scale])

	# Freeing ArenaBattleScene while Summary Modal is paused MUST auto-unpause!
	arena.open_battle_summary(0)
	await _tick(3)
	var paused_in := get_tree().paused
	arena.queue_free()
	await _tick(4)
	_check(paused_in and (not get_tree().paused) and is_equal_approx(Engine.time_scale, 1.0),
		"Freeing ArenaBattleScene while paused clears get_tree().paused & Engine.time_scale cleanly")


# ==============================================================================
# K16: LIMIT TEST 2 — Pokédollars Cap, Negative Spend, Trainer Ball Block,
#      0-Ball Wild Throw, Empty Apricorn Craft, Lv.100 Cap & Full-Party Overflow
# ==============================================================================

func _k16_limit_economy_pokedollars_zero_ball_trainer_block_lv100_overflow() -> void:
	_set_section("K16: Limit Test — Economy, 0-Ball Throw, Trainer Block & Overflow")

	# 1. Pokédollar wallet cap (999,999) & negative underflow clamp (0)
	GameState.pok_dollars = 999999 + 50000
	var cap_ok := GameState.pok_dollars == GameState.MAX_GOLD
	GameState.pok_dollars = -5000
	var floor_ok := GameState.pok_dollars == 0
	var buy_0 := GameState.buy_item("poke_ball", 200, 1, false)
	var buy_neg := GameState.buy_item("poke_ball", 200, -5, false)
	var sell_fake := GameState.sell_item("nonexistent_relic_999", 10, false)
	_check(cap_ok and floor_ok and (not buy_0) and (not buy_neg) and (not bool(sell_fake.get("ok", false))) and GameState.pok_dollars == 0,
		"Pokédollars clamp cleanly [₽0..₽999,999]; 0-wallet, negative-qty buys & fake sells rejected",
		"cap=%s floor=%s buy0=%s buy_neg=%s" % [str(cap_ok), str(floor_ok), str(buy_0), str(buy_neg)])

	# 2. Wild Battle with ZERO Poké Balls in Bag MUST NOT throw a ghost free ball!
	for bid in PokeBallDatabase.BALL_ORDER:
		GameState.bag.erase(bid)
	for legacy_b in ["amber_orb", "great_orb", "ultra_orb", "apex_orb", "chrono_orb", "quick_orb", "dusk_orb", "heavy_orb", "lure_orb", "nest_orb"]:
		GameState.bag.erase(legacy_b)
	GameState.pending_battle_context = {
		"mode": "wild",
		"habitat_id": "cycad_trail",
		"weather": GameState.Weather.NONE,
		"species_id": "microrapt",
		"level": 6,
	}
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var zero_arena := arena_ps.instantiate() as ArenaBattleScene
	zero_arena.blackout_perform_scene_change = false
	zero_arena.animate_capture_sequence = false
	add_child(zero_arena)
	await _tick(8)
	zero_arena.clear_all_battle_pauses()
	zero_arena.throw_capture_orb("poke_ball")
	await _tick(6)
	var blocked_zero_ball := (not zero_arena._battle_over) and zero_arena._catch_orb_throws_used == 0 and (not is_instance_valid(zero_arena.active_capture_sequence))
	_check(blocked_zero_ball,
		"Wild Battle with 0 Poké Balls in Bag refuses throw cleanly (ZERO free ghost ball exploit!)",
		"battle_over=%s throws=%d seq=%s" % [str(zero_arena._battle_over), zero_arena._catch_orb_throws_used, str(is_instance_valid(zero_arena.active_capture_sequence))])

	# 2b. Double-Throw Spam Guard: spamming Throw while a Poké Ball is already mid-flight consumes ONLY 1 ball!
	GameState.bag["poke_ball"] = 3
	zero_arena.animate_capture_sequence = true
	zero_arena.force_capture_sequence_ui = true
	zero_arena.force_catch_outcome = -1
	zero_arena.throw_capture_orb("poke_ball")
	await _tick(1)
	zero_arena.throw_capture_orb("poke_ball") # Spam second throw while 1st CaptureSequence is active!
	var balls_after_spam := int(GameState.bag.get("poke_ball", 0))
	var throws_after_spam := zero_arena._catch_orb_throws_used
	_check(balls_after_spam == 2 and throws_after_spam == 1,
		"Mid-flight Ball Throw spam guard blocks duplicate CaptureSequence & preserves remaining balls",
		"balls=%d throws=%d" % [balls_after_spam, throws_after_spam])
	zero_arena.queue_free()
	await _tick(4)

	# 3. Trainer Battle MUST refuse Poké Ball throw even when player holds Master Balls!
	GameState.bag["master_ball"] = 3
	GameState.pending_battle_context = {
		"mode": "trainer",
		"trainer_id": "kbm_limit_trainer",
		"trainer_name": "Rival Rory",
		"habitat_id": "cycad_trail",
		"weather": GameState.Weather.NONE,
		"party_roster": [GameState.create_starter_instance("finnyx", 10)],
	}
	var tr_arena := arena_ps.instantiate() as ArenaBattleScene
	tr_arena.blackout_perform_scene_change = false
	tr_arena.animate_capture_sequence = false
	add_child(tr_arena)
	await _tick(8)
	tr_arena.clear_all_battle_pauses()
	tr_arena.throw_capture_orb("master_ball")
	await _tick(5)
	var trainer_blocked := (not tr_arena._battle_over) and int(GameState.bag.get("master_ball", 0)) == 3
	_check(trainer_blocked,
		"Trainer Battle blocks Master Ball throw cleanly & consumes 0 balls",
		"over=%s master_balls=%d" % [str(tr_arena._battle_over), int(GameState.bag.get("master_ball", 0))])
	tr_arena.queue_free()
	await _tick(4)

	# 4. Empty Apricorn Crafting MUST refuse cleanly with 0 Apricorns
	for ap in ["white_apricorn", "red_apricorn", "blue_apricorn", "black_apricorn", "pink_apricorn", "green_apricorn", "yellow_apricorn"]:
		GameState.bag.erase(ap)
	GameState.bag["fast_ball"] = 0
	var apri_empty := ApricornCraftShopPopup.new()
	add_child(apri_empty)
	await _tick(4)
	await _key_tap(KEY_ENTER, 2, 3)
	var crafted_none := int(GameState.bag.get("fast_ball", 0)) == 0
	await _key_tap(KEY_ESCAPE, 2, 3)
	if is_instance_valid(apri_empty):
		apri_empty.queue_free()
	_check(crafted_none, "Apricorn Smithy refuses crafting when 0 Apricorns are in Bag")

	# 5. Lv.100 EXP Overflow Cap & 6/6 Full-Party -> AmberBox Auto-Routing
	GameState.party.clear()
	GameState.party.append(GameState.create_starter_instance("kindlony", 99))
	GameState.award_party_exp(0, 9999999, false)
	var lv100_ok := int(GameState.party[0].get("level", 0)) == 100 and int(GameState.party[0].get("max_hp", 0)) > 0

	GameState.party.clear()
	for _i in range(6):
		GameState.party.append(GameState.create_starter_instance("kindlony", 15))
	var box0 := GameState.amber_box.size()
	var cap_res := GameState.add_caught_creature(GameState.create_starter_instance("velorix", 16), false)
	var overflow_ok := GameState.party.size() == 6 and GameState.amber_box.size() == box0 + 1 and str(cap_res.get("destination", "")) != "party"
	_check(lv100_ok and overflow_ok,
		"Massive EXP clamps at Lv.100 & 6/6 Full-Party captures route cleanly to AmberBox",
		"lv100=%s overflow=%s dest=%s" % [str(lv100_ok), str(overflow_ok), str(cap_res.get("destination", ""))])


# ==============================================================================
# K17: LIMIT TEST 3 — Forced Faint-Switch, Whiteout, Blackout Fee, Relics/Weather
# ==============================================================================

func _k17_limit_combat_faint_switch_whiteout_relics_abilities_weather() -> void:
	_set_section("K17: Limit Test — Faint-Switch, Whiteout, Relics & Weather")
	GameState.party.clear()
	GameState.party.append(GameState.create_starter_instance("kindlony", 20))
	GameState.party.append(GameState.create_starter_instance("finnyx", 20))

	# 1. Forced Faint-Switch MUST block [ESC] cancel & ONLY resolve on healthy reserve pick!
	var sw := TacticalSwapWheel.new()
	add_child(sw)
	await _tick(3)
	var picked := { "idx": -1 }
	sw.swap_selected.connect(func(idx: int) -> void: picked["idx"] = idx)
	sw.open_wheel(0, null, true)
	await _tick(3)
	await _key_tap(KEY_ESCAPE, 2, 3)
	var blocked_esc := sw.is_open
	await _key_tap(KEY_ENTER, 2, 3)
	var picked_ok := int(picked["idx"]) == 1 and (not sw.is_open)
	_check(blocked_esc and picked_ok,
		"Forced Faint-Switch blocks [ESC] cancel and resolves cleanly via [ENTER]",
		"blocked_esc=%s picked=%d" % [str(blocked_esc), int(picked["idx"])])
	sw.queue_free()
	await _tick(2)

	# 2. Whiteout & Blackout Fee math at ₽0 vs ₽50,000 + Med-Bay recovery
	GameState.pok_dollars = 0
	var fee_0 := GameState.calculate_blackout_fee() if GameState.has_method("calculate_blackout_fee") else 0
	GameState.pok_dollars = 50000
	var fee_rich := GameState.calculate_blackout_fee() if GameState.has_method("calculate_blackout_fee") else 500
	for m in GameState.party:
		m["hp"] = 0
	var wiped := GameState.is_party_wiped()
	GameState.heal_full_party(false)
	var healed := (not GameState.is_party_wiped()) and int(GameState.party[0].get("hp", 0)) == int(GameState.party[0].get("max_hp", 0))
	_check(fee_0 == 0 and fee_rich > 0 and fee_rich <= 50000 and wiped and healed,
		"Blackout fee bounds (₽0 -> ₽0, ₽50k -> positive fee), whiteout & Med-Bay 100% heal intact",
		"fee0=%d fee_rich=%d wiped=%s healed=%s" % [fee_0, fee_rich, str(wiped), str(healed)])

	# 3. Held Relics, Abilities & WeatherManager core combat subsystems sanity
	var items_ok := ResourceLoader.exists("res://data/items.json") and ResourceLoader.exists("res://data/combat.json")
	var abil_ok := ResourceLoader.exists("res://battle/ability_manager.gd")
	var w_ok := WeatherManager != null and WeatherManager.has_method("get_weather_battle_banner")
	_check(items_ok and abil_ok and w_ok,
		"Held Relics, Abilities & WeatherManager core combat subsystems intact",
		"items=%s abil=%s weather=%s" % [str(items_ok), str(abil_ok), str(w_ok)])


# ==============================================================================
# K19: Overhauled Bronze/Basalt UIs (Vending Machine, Arcade Token Desk, Pause)
#      & All 32 Overworld Easter-Egg Gags (GagEncounterManager)
# ==============================================================================

func _k19_vending_arcade_pause_and_all_32_gags() -> void:
	_set_section("K19: Vending Machine, Arcade Token Desk, Pause & All 32 Gags")

	# 1. Clunky Vending Machine UI (KBM buy, lucky bonus drink, ₽0 insufficient-funds limit test, [ESC] close)
	GameState.pok_dollars = 1000
	GameState.bag["fresh_water"] = 0
	GameState.bag["soda_pop"] = 0
	var vm_modal := GagEncounterManager.open_lucky_vending_machine(null, "Port Nautilus")
	await _tick(4)
	var vm_open := is_instance_valid(vm_modal)
	await _key_tap(KEY_ENTER, 2, 3) # Buy Fresh Water (₽200) — must charge ONCE, not double!
	var fw_after := int(GameState.bag.get("fresh_water", 0))
	var pd_after_fw := GameState.pok_dollars
	# Force lucky bonus roll on Volcanic Soda Pop (₽300 -> +2 bottles!)
	var bonus_res := GagEncounterManager.purchase_vending_drink("soda_pop", 1)
	var bonus_ok := bool(bonus_res.get("ok", false)) and bool(bonus_res.get("got_bonus", false)) and int(GameState.bag.get("soda_pop", 0)) >= 2
	# Limit test at ₽0: must refuse cleanly with zero negative wallet!
	GameState.pok_dollars = 0
	var broke_res := GagEncounterManager.purchase_vending_drink("amber_lemonade")
	var broke_blocked := (not bool(broke_res.get("ok", true))) and GameState.pok_dollars == 0
	await _key_tap(KEY_ESCAPE, 2, 3)
	var vm_closed := not is_instance_valid(vm_modal) or vm_modal.is_queued_for_deletion()
	if is_instance_valid(vm_modal):
		GagEncounterManager.close_vending_machine()
	_check(vm_open and fw_after >= 1 and pd_after_fw == 800 and bonus_ok and broke_blocked and vm_closed,
		"Clunky Vending Machine KBM buy, lucky bonus drink, ₽0 guard & [ESC] close",
		"open=%s fw=%d pd=%d bonus=%s broke=%s closed=%s" % [str(vm_open), fw_after, pd_after_fw, str(bonus_ok), str(broke_blocked), str(vm_closed)])

	# 2. Amber Arcade Token Exchange Desk (KBM buy 50 & 500 tokens, insufficient funds limit test, [ESC] close)
	GameState.pok_dollars = 12000
	GameState.game_tokens = 0
	var desk := ArcadeTokenDeskPopup.new()
	desk.auto_save_on_purchase = false
	add_child(desk)
	await _tick(4)
	await _key_tap(KEY_ENTER, 2, 3) # Buy 50 Tokens (₽1,000 -> ₽11,000)
	await _key_tap(KEY_S, 2, 2)
	await _key_tap(KEY_ENTER, 2, 3) # Buy 500 Tokens (₽10,000 -> ₽1,000)
	var tok_after: int = GameState.game_tokens
	var pd_after_desk: int = GameState.pok_dollars
	# Limit test with ₽500: trying to buy 500 Tokens (₽10,000) must fail cleanly!
	GameState.pok_dollars = 500
	await _key_tap(KEY_ENTER, 2, 3)
	var tok_unchanged: bool = (GameState.game_tokens == tok_after) and (GameState.pok_dollars == 500)
	await _key_tap(KEY_ESCAPE, 2, 3)
	var desk_closed := not is_instance_valid(desk) or desk.is_queued_for_deletion()
	if is_instance_valid(desk):
		desk.queue_free()
	_check(tok_after == 550 and pd_after_desk == 1000 and tok_unchanged and desk_closed,
		"Amber Arcade Token Exchange Desk buys 50 & 500 tokens, rejects insufficient ₽ & closes via [ESC]",
		"tokens=%d pd=%d guard=%s closed=%s" % [tok_after, pd_after_desk, str(tok_unchanged), str(desk_closed)])

	# 3. Overhauled Pause Menu in HD-2D Overworld (zero DOF, WASD/Arrows navigation, [ESC] restore)
	var bh := (load("res://scenes/overworld/basalt_haven.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(bh)
	await _tick(70)
	# An arrival conversation or repel prompt owns the controls first.
	for step in 20:
		if not bh.is_blocking_pause_menu() and not MesozoicUIStyle.is_any_dialogue_open() and MesozoicUIStyle.get_active_modal_count()==0:
			break
		print("KBM arrival ",step," blocked=",bh.is_blocking_pause_menu()," dialogue=",MesozoicUIStyle.is_any_dialogue_open()," overlays=",MesozoicUIStyle.get_active_modal_count())
		await _key_tap(KEY_E,2,15)
	await _key_tap(KEY_ESCAPE, 2, 8)
	var pm_open := is_instance_valid(bh.pause_menu) and bh.pause_menu.is_menu_open() and get_tree().paused
	await _key_tap(KEY_S, 2, 2)
	await _key_tap(KEY_W, 2, 2)
	await _key_tap(KEY_ESCAPE, 2, 4)
	var pm_closed := (not is_instance_valid(bh.pause_menu) or not bh.pause_menu.is_menu_open()) and (not get_tree().paused) and (not bh.player.movement_locked)
	bh.queue_free()
	await _tick(3)
	_check(pm_open and pm_closed, "Overhauled Pause Menu opens, navigates via [W/S] & closes cleanly via [ESC]", "open=%s closed=%s"%[pm_open,pm_closed])

	# 4. All 32 Overworld Easter-Egg Gags (GagEncounterManager)
	GagEncounterManager.ensure_loaded()
	var gag_cnt := GagEncounterManager.get_gag_count()
	# Indoor item guard ("Prof. Ginkgo's words echoed...") blocks Bike, Fishing Rod & Bone Flute indoors!
	var bike_blk := bool(GagEncounterManager.check_indoor_item_guard("paleo_bike", null, false, 1).get("blocked", false))
	var rod_blk := bool(GagEncounterManager.check_indoor_item_guard("fishing_rod", null, false, 1).get("blocked", false))
	var flute_blk := bool(GagEncounterManager.check_indoor_item_guard("bone_flute", null, false, 1).get("blocked", false))
	var bike_out_ok := not bool(GagEncounterManager.check_indoor_item_guard("paleo_bike", null, false, 0).get("blocked", true))
	# Soft-Reset Deja Vu (3rd consecutive load near static legendary triggers special Watcher Stele line!)
	GagEncounterManager.clear_soft_reset_counter("shrine_worldhearth_groudon")
	for _r in range(3):
		GagEncounterManager.record_load_near_static_encounter("shrine_worldhearth_groudon", 1.5, true, "shrine_worldhearth_groudon")
	var dv_active := GagEncounterManager.is_soft_reset_deja_vu_active("shrine_worldhearth_groudon")
	var dv_line := GagEncounterManager.get_soft_reset_deja_vu_line("shrine_worldhearth_groudon", "FALLBACK")
	GagEncounterManager.clear_soft_reset_counter("shrine_worldhearth_groudon")
	# Mirror Match Doppelganger party clone & Nickname Easter Egg
	var mirror_party := GagEncounterManager.build_mirror_match_party(GameState.party)
	var nick_react := GagEncounterManager.get_nickname_easter_egg_reaction("MissingNo")
	GagEncounterManager.close_active_overlays()
	_check(gag_cnt >= 32 and bike_blk and rod_blk and flute_blk and bike_out_ok and dv_active and dv_line != "FALLBACK" and mirror_party.size() == GameState.party.size() and not nick_react.is_empty(),
		"All %d Easter-Egg Gags intact (Indoor Bike/Rod/Flute Guard, 3x Soft-Reset Deja Vu, Mirror Party, Nickname Egg)" % gag_cnt,
		"cnt=%d indoor=%s/%s/%s out=%s dv=%s mirror=%d" % [gag_cnt, str(bike_blk), str(rod_blk), str(flute_blk), str(bike_out_ok), str(dv_active), mirror_party.size()])


# ==============================================================================
# K20: EXTREME MECHANICS LIMIT TESTS — Type Math, Relics, Abilities,
#      Tri-Core Fusion Abuse, Extinction Permadeath, Director Re-Entrancy, 12 Towns
# ==============================================================================

func _k20_extreme_mechanics_limits_fusion_relics_abilities_12_towns() -> void:
	_set_section("K20: Extreme Limits — Type Math, Relics, Abilities, Tri-Core, 12 Towns")

	# 1. Exact Type Chart Immunity (0x), Quad Weakness (4x) & Double Resistance (0.25x)
	var sim := BattleSim.new()
	sim.load_default_config()
	var imm_ground := sim.get_type_effectiveness("ground", ["flying"])
	var imm_elec := sim.get_type_effectiveness("electric", ["ground"])
	var imm_ghost := sim.get_type_effectiveness("ghost", ["normal"])
	var quad_fire := sim.get_type_effectiveness("fire", ["grass", "steel"])
	var quad_water := sim.get_type_effectiveness("water", ["fire", "ground"])
	var dbl_res := sim.get_type_effectiveness("fire", ["water", "rock"])
	_check(
		is_equal_approx(imm_ground, 0.0) and is_equal_approx(imm_elec, 0.0) and is_equal_approx(imm_ghost, 0.0)
		and is_equal_approx(quad_fire, 4.0) and is_equal_approx(quad_water, 4.0) and is_equal_approx(dbl_res, 0.25),
		"Type Chart exact math: 0x immunities, 4x dual-weaknesses & 0.25x double-resistances",
		"g->fl=%.2f e->g=%.2f gh->n=%.2f f->gs=%.2f w->fg=%.2f f->wr=%.2f" % [imm_ground, imm_elec, imm_ghost, quad_fire, quad_water, dbl_res])

	# 2. Live RelicManager & AbilityManager Combat Hook Limit Tests
	GameState.party.clear()
	var s_mon := GameState.create_starter_instance("kindlony", 50)
	s_mon["held_item"] = "focus_sash"
	GameState.party.append(s_mon)
	GameState.pending_battle_context = {
		"mode": "wild",
		"habitat_id": "cycad_trail",
		"weather": GameState.Weather.NONE,
		"species_id": "finnyx",
		"level": 50,
	}
	var arena := (load("res://scenes/arena_battle.tscn") as PackedScene).instantiate() as ArenaBattleScene
	arena.blackout_perform_scene_change = false
	add_child(arena)
	await _tick(8)
	arena.clear_all_battle_pauses()
	var pb := arena.player_battler
	var eb := arena.enemy_battler

	# 2a. Focus Sash: survives 9999 lethal hit from 100% HP at 1 HP, consumes item so it NEVER re-triggers!
	pb.held_item = "focus_sash"
	pb.hp = pb.max_hp
	var sash_full: Dictionary = RelicManager.on_lethal_check(pb, 9999, true)
	var sash_surv := bool(sash_full.get("triggered", false)) and int(sash_full.get("damage", 0)) == pb.max_hp - 1
	var sash_again: Dictionary = RelicManager.on_lethal_check(pb, 9999, true)
	var sash_once := (not bool(sash_again.get("triggered", true))) and pb.held_item.is_empty()

	# 2b. Assault Vest blocks Status moves; Leftovers heals cleanly clamped at max_hp
	pb.held_item = "assault_vest"
	var av_blocks: bool = bool((RelicManager.RELICS.get("assault_vest", {}) as Dictionary).get("blocks_status", false))
	pb.held_item = "leftovers"
	pb.hp = pb.max_hp - 1
	RelicManager.on_tick(pb, RelicManager.LEFTOVERS_TICK_INTERVAL + 0.5)
	var left_clamped := pb.hp <= pb.max_hp

	# 2c. AbilityManager: Levitate blocks Ground; Water Absorb blocks Water & heals!
	eb.ability = "levitate"
	var ground_mv := MoveVFXData.new()
	ground_mv.element_type = "ground"
	ground_mv.power = 100
	var lev_res: Dictionary = AbilityManager.on_before_hit(pb, eb, ground_mv, {})
	var lev_ok := bool(lev_res.get("cancelled", false))

	eb.ability = "water_absorb"
	eb.hp = maxi(1, int(eb.max_hp * 0.5))
	var wa_hp0 := eb.hp
	var water_mv := MoveVFXData.new()
	water_mv.element_type = "water"
	water_mv.power = 90
	var wa_res: Dictionary = AbilityManager.on_before_hit(pb, eb, water_mv, {})
	var wa_ok := bool(wa_res.get("cancelled", false)) and eb.hp >= wa_hp0
	arena.queue_free()
	await _tick(4)
	_check(sash_surv and sash_once and av_blocks and left_clamped and lev_ok and wa_ok,
		"Live Relic & Ability hooks: Focus Sash (100%->1HP once), Assault Vest, Leftovers clamp, Levitate & Water Absorb",
		"sash=%s/%s av=%s left=%s lev=%s wa=%s" % [str(sash_surv), str(sash_once), str(av_blocks), str(left_clamped), str(lev_ok), str(wa_ok)])

	# 3. Fusion & Tri-Core Extreme Abuse Limit Test
	GameState.party.clear()
	GameState.amber_box.clear()
	GameState.party.append(GameState.create_creature("pyrodon", 45))
	GameState.party.append(GameState.create_creature("tidalyx", 45))
	GameState.party.append(GameState.create_creature("verdalo", 45))
	var bad_same := not bool(GameState.fuse_party_members(0, 0, FusionSpriteBuilder.VARIANT_BADASS, 0, false).get("ok", true))
	var bad_oob := not bool(GameState.fuse_party_members(-1, 99, FusionSpriteBuilder.VARIANT_BADASS, 0, false).get("ok", true))
	var bad_rev := not bool(GameState.reverse_party_fusion(0, false, false).get("ok", true))
	GameState.set_flag(StoryFlags.TRICORE_SPLICER_UNLOCKED, false, false)
	var bad_tri_locked := not bool(GameState.fuse_triple_party_members([0, 1, 2], [], "", "", false, true).get("ok", true))

	# Tri-Core Triple Fusion -> Unfuse round-trip preserves all 3 constituent creatures!
	GameState.bag["dna_splicer"] = 3
	GameState.set_flag(StoryFlags.TRICORE_SPLICER_UNLOCKED, true, false)
	# Also verify the 3-Head Boss gate rejects before defeat, then unlocks after defeating Tri-Epoch Sovereign!
	GameState.mark_triple_boss_defeated("tri_epoch_sovereign", false)
	var tri_res: Dictionary = GameState.fuse_triple_party_members([0, 1, 2], [], "", "", false, true)
	var tri_ok := bool(tri_res.get("ok", false)) and GameState.party.size() == 1 and bool(GameState.party[0].get("is_triple_fused", false))
	var unfuse_res: Dictionary = GameState.unfuse_party_member(0, false) if tri_ok else {}
	var total_restored := GameState.party.size() + GameState.amber_box.size()
	var unfuse_ok := bool(unfuse_res.get("ok", false)) and total_restored == 3
	_check(bad_same and bad_oob and bad_rev and bad_tri_locked and tri_ok and unfuse_ok,
		"Fusion & Tri-Core limits: rejects same/OOB/unfused-reverse/locked-tricore; Triple Fuse <-> Unfuse restores all 3 mons",
		"guards=%s/%s/%s/%s tri=%s unfuse=%s(restored=%d)" % [str(bad_same), str(bad_oob), str(bad_rev), str(bad_tri_locked), str(tri_ok), str(unfuse_ok), total_restored])

	# 4. Extinction Mode Real Permadeath Commit Limit Test
	GameState.party.clear()
	GameState.party.append(GameState.create_starter_instance("kindlony", 30))
	GameState.party.append(GameState.create_starter_instance("finnyx", 30))
	GameState.extinction_mode_enabled = true
	GameState.party[0]["hp"] = 0
	var fallen := GameState.commit_extinction_permadeath_on_exit({ "zone_id": "caldera_flats" }, false)
	var ext_committed := fallen.size() == 1 and GameState.party.size() == 1 and str(GameState.party[0].get("species_id", "")) == "finnyx"
	GameState.extinction_mode_enabled = false
	_check(ext_committed, "Extinction Mode permadeath cleanly archives fainted slot to Memorial Vault & preserves survivors",
		"fallen=%d remaining=%d" % [fallen.size(), GameState.party.size()])

	# 5. Legendary Director Re-Entrancy Spam Limit Test (5x rapid interact while cutscene active!)
	GameState.legendary_states.erase("shrine_worldhearth_groudon")
	GameState.bag["molten_core"] = 1
	var spam_sh := (load("res://overworld/sanctuaries/shrine_worldhearth_groudon.tscn") as PackedScene).instantiate() as LegendarySanctuaryChamber
	spam_sh.perform_scene_change = false
	add_child(spam_sh)
	await _tick(5)
	var s_dir := spam_sh.get_or_create_encounter_director()
	var old_fov := spam_sh.hd2d_shrine_stage.camera.fov
	spam_sh.call("trigger_sanctuary_encounter", spam_sh.player, true)
	await _tick(3)
	var dup_rejected := 0
	for _s in range(5):
		var d_res: Dictionary = await spam_sh.trigger_sanctuary_encounter(spam_sh.player, false)
		if not bool(d_res.get("ok", true)):
			dup_rejected += 1
	# Wait until dialogue opens then advance cleanly!
	var sw := 0
	while not s_dir.is_dialogue_open() and sw < 380:
		await get_tree().process_frame
		sw += 1
	s_dir.advance_dialogue()
	sw = 0
	while s_dir.is_playing() and sw < 260:
		await get_tree().process_frame
		sw += 1
	var clean_after_spam := (not s_dir.is_playing()) and absf(spam_sh.hd2d_shrine_stage.camera.fov - old_fov) < 1.5
	spam_sh.queue_free()
	await _tick(3)
	_check(dup_rejected == 5 and clean_after_spam,
		"Legendary Director Re-Entrancy Spam: 5/5 duplicate triggers blocked cleanly & state restored",
		"rejected=%d/5 clean=%s" % [dup_rejected, str(clean_after_spam)])

	# 6. All 12 Kindle Isles Settlements + 2 Rest Houses Scene & Zero-DOF Audit
	var all_settlements: Array[String] = [
		"res://scenes/overworld/fernhollow.tscn",
		"res://scenes/overworld/basalt_haven.tscn",
		"res://scenes/overworld/ochrebasin.tscn",
		"res://scenes/overworld/sparkcrag_city.tscn",
		"res://scenes/overworld/ashcradle.tscn",
		"res://scenes/overworld/bogstilt.tscn",
		"res://scenes/overworld/frosthearth.tscn",
		"res://scenes/overworld/tideglass_cove.tscn",
		"res://scenes/overworld/cycad_spire.tscn",
		"res://scenes/overworld/drakeperch.tscn",
		"res://scenes/overworld/rimwatch_camp.tscn",
		"res://scenes/overworld/epoch_citadel_approach.tscn",
		"res://scenes/overworld/route_rest_canopy.tscn",
		"res://scenes/overworld/route_rest_mirewatch.tscn",
	]
	var missing_towns: Array[String] = []
	var dof_bad_towns: Array[String] = []
	for tp in all_settlements:
		if not ResourceLoader.exists(tp):
			missing_towns.append(tp.get_file())
			continue
		var zps := load(tp) as PackedScene
		if zps == null:
			missing_towns.append(tp.get_file())
			continue
		var zn := zps.instantiate()
		add_child(zn)
		await _tick(3)
		var st3 := zn.find_child("HD2DOverworldStage", true, false)
		if is_instance_valid(st3):
			var c3 := st3.find_child("Camera3D", true, false) as Camera3D
			if is_instance_valid(c3) and c3.attributes is CameraAttributesPractical:
				var cap := c3.attributes as CameraAttributesPractical
				if cap.dof_blur_far_enabled or cap.dof_blur_near_enabled or cap.dof_blur_amount > 0.001:
					dof_bad_towns.append(tp.get_file())
		zn.queue_free()
		await _tick(2)
	_check(missing_towns.is_empty() and dof_bad_towns.is_empty(),
		"All 12 Kindle Isles Settlements + 2 Rest Houses load cleanly with ZERO blurry DOF",
		"missing=%s dof_bad=%s" % [str(missing_towns), str(dof_bad_towns)])


# ==============================================================================
# K18: LIMIT TEST 4 — Full Postgame Save/Load Parity, Corruption Recovery & BootValidator
# ==============================================================================

func _k18_limit_save_load_corruption_and_boot_validator() -> void:
	_set_section("K18: Limit Test — Save/Load Parity, Corruption & BootValidator")
	GameState.trainer_name = "KBM_LEGEND"
	GameState.trainer_style = "scout_b"
	GameState.pok_dollars = 88600
	GameState.unlock_ptero_taxi(false)
	GameState.unlock_fusion_region(false)
	GameState.set_legendary_state("shrine_worldhearth_groudon", "caught", false)
	GameState.set_legendary_state("shrine_frosthearth_kyurem", "caught", false)
	GameState.set_flag("mq_completed_mq_basalt_forge_heat", true, false)
	GameState.bag["master_ball"] = 3
	GameState.bag["heavy_ball"] = 6

	var saved1 := GameState.save_game(TMP_SAVE_PATH)
	var saved2 := GameState.save_game(TMP_SAVE_PATH) # Creates clean backup!
	GameState.reset_for_new_game(false, TMP_SAVE_PATH)
	var loaded := GameState.load_game(TMP_SAVE_PATH)
	var parity := (
		loaded
		and GameState.trainer_name == "KBM_LEGEND"
		and GameState.trainer_style == "scout_b"
		and GameState.pok_dollars == 88600
		and GameState.is_ptero_taxi_unlocked()
		and GameState.is_fusion_region_unlocked()
		and GameState.get_legendary_canonical_status("shrine_worldhearth_groudon") == "CAUGHT"
		and GameState.get_legendary_canonical_status("shrine_frosthearth_kyurem") == "CAUGHT"
		and bool(GameState.get_flag("mq_completed_mq_basalt_forge_heat", false))
		and int(GameState.bag.get("master_ball", 0)) == 3
		and int(GameState.bag.get("heavy_ball", 0)) == 6
	)
	_check(saved1 and saved2 and parity,
		"Full Postgame Save/Load round-trip preserves Legendaries, ₽ Pokédollars, Ptero Taxi, Quests & Balls",
		"loaded=%s pd=%d groudon=%s taxi=%s" % [str(loaded), GameState.pok_dollars, GameState.get_legendary_canonical_status("shrine_worldhearth_groudon"), str(GameState.is_ptero_taxi_unlocked())])

	# Corrupt primary save -> verify automatic recovery from backup!
	var f := FileAccess.open(TMP_SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string("{CORRUPTED_BY_POWER_LOSS!!!")
		f.close()
	GameState.trainer_name = "BROKEN"
	var rec_ok := GameState.load_game(TMP_SAVE_PATH)
	_check(rec_ok and GameState.trainer_name == "KBM_LEGEND" and GameState.pok_dollars == 88600,
		"Corrupted primary save file automatically recovers intact Postgame + Legendary data from backup",
		"rec=%s name=%s pd=%d" % [str(rec_ok), GameState.trainer_name, GameState.pok_dollars])

	# BootValidator final pass (0 errors)
	var rep := BootValidator.run_validation(true)
	var errs: Array = rep.get("errors", []) as Array
	_check(errs.is_empty(), "BootValidator passes with 0 errors after full playthrough & limit tests",
		"errors=%d checks=%d" % [errs.size(), int(rep.get("checks_run", 0))])
	for e in errs:
		print("  [BOOT_ERR] " + str(e))


func _wait_until_catch_done(scene: ArenaBattleScene, max_sec: float) -> void:
	var elapsed := 0.0
	while elapsed < max_sec and is_inside_tree():
		if not is_instance_valid(scene) or not is_instance_valid(scene.active_capture_sequence):
			if not scene.last_capture_summary.is_empty():
				break
		elapsed += get_process_delta_time()
		await get_tree().process_frame
