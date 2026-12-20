extends Node

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")


func _tick(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run() -> void:
	await _tick(4)
	# Seed 3-mon party & clear tutorial flags so First-Battle Instructions fire cleanly
	GameState.party.clear()
	GameState.select_starter("kindlony", false)
	var m2 := GameState.create_starter_instance("finnyx", 6)
	var m3 := GameState.create_starter_instance("cycylo", 6)
	GameState.party.append(m2)
	GameState.party.append(m3)
	GameState.set_flag("battle_tutorial_completed", false, false)
	GameState.set_flag("battle_tutorial_complete", false, false)
	TrainerSettings.battle_tutorial_prompts = true

	GameState.pending_battle_context = {
		"mode": "trainer",
		"trainer_id": "rival_vex_lab_first",
		"trainer_name": "Rival Vex",
		"is_first_rival_battle": true,
		"habitat_id": "cycad_trail",
		"party_roster": [GameState.create_starter_instance("finnyx", 5)],
	}

	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena)
	await _tick(8)

	var all_ok := true

	# 1. Tutorial Instruction Pause check
	var tut_active := is_instance_valid(arena.battle_tutorial_controller) and arena.battle_tutorial_controller.is_active
	var tut_paused := get_tree().paused
	var t_before := arena.pb_engine.match_time_left
	await _tick(10)
	var t_after := arena.pb_engine.match_time_left
	var tut_timer_frozen := is_equal_approx(t_before, t_after)
	var check1 := tut_active and tut_paused and tut_timer_frozen
	print("CHECK1_TUTORIAL_PAUSE: active=%s paused=%s timer_frozen=%s (%.2f->%.2f) | %s" % [
		str(tut_active), str(tut_paused), str(tut_timer_frozen), t_before, t_after, "PASS" if check1 else "FAIL"
	])
	all_ok = all_ok and check1

	var img1 := get_viewport().get_texture().get_image()
	if img1 != null:
		img1.save_png(OUT_DIR + "49a_battle_tutorial_paused.png")

	# Dismiss tutorial -> must unpause
	arena.battle_tutorial_controller.skip_tutorial()
	await _tick(4)
	var unpaused_after_tut := not get_tree().paused
	print("CHECK1B_UNPAUSE_AFTER_TUT: unpaused=%s | %s" % [str(unpaused_after_tut), "PASS" if unpaused_after_tut else "FAIL"])
	all_ok = all_ok and unpaused_after_tut

	# 2. Switch Wheel Pause check
	arena.tactical_swap_wheel.open_wheel(arena._active_party_idx, arena.enemy_battler, false)
	await _tick(6)
	var swap_open := arena.tactical_swap_wheel.is_open
	var swap_paused := get_tree().paused
	var st_before := arena.pb_engine.match_time_left
	await _tick(10)
	var st_after := arena.pb_engine.match_time_left
	var swap_timer_frozen := is_equal_approx(st_before, st_after)
	var check2 := swap_open and swap_paused and swap_timer_frozen
	print("CHECK2_SWAP_WHEEL_PAUSE: open=%s paused=%s timer_frozen=%s (%.2f->%.2f) | %s" % [
		str(swap_open), str(swap_paused), str(swap_timer_frozen), st_before, st_after, "PASS" if check2 else "FAIL"
	])
	all_ok = all_ok and check2

	var img2 := get_viewport().get_texture().get_image()
	if img2 != null:
		img2.save_png(OUT_DIR + "49b_battle_swap_wheel_paused.png")

	# 3. Selecting a Pokémon closes modal pause AND triggers Switch-In Combat Freeze Beat!
	var selected_ok := arena.tactical_swap_wheel.select_party_slot(1)
	await _tick(4)
	var modal_unpaused := not get_tree().paused
	var switch_freeze_active := arena.is_switch_pause_active()
	var battlers_frozen := arena.player_battler.combat_paused and arena.enemy_battler.combat_paused
	var sw_t_before := arena.pb_engine.match_time_left
	await _tick(6)
	var sw_t_after := arena.pb_engine.match_time_left
	var sw_timer_frozen := is_equal_approx(sw_t_before, sw_t_after)
	var check3 := selected_ok and modal_unpaused and switch_freeze_active and battlers_frozen and sw_timer_frozen
	print("CHECK3_SWITCH_IN_PAUSE: sel=%s tree_unpaused=%s switch_freeze=%s battlers_frozen=%s timer_frozen=%s | %s" % [
		str(selected_ok), str(modal_unpaused), str(switch_freeze_active), str(battlers_frozen), str(sw_timer_frozen), "PASS" if check3 else "FAIL"
	])
	all_ok = all_ok and check3

	var img3 := get_viewport().get_texture().get_image()
	if img3 != null:
		img3.save_png(OUT_DIR + "49c_battle_switch_in_paused.png")

	# 4. Options Menu Pause check
	var opt := arena.open_battle_options_menu()
	await _tick(4)
	var opt_paused := get_tree().paused
	if is_instance_valid(opt):
		opt.close_and_save()
	await _tick(4)
	var opt_unpaused := not get_tree().paused
	var check4 := opt_paused and opt_unpaused
	print("CHECK4_OPTIONS_PAUSE: paused=%s unpaused=%s | %s" % [str(opt_paused), str(opt_unpaused), "PASS" if check4 else "FAIL"])
	all_ok = all_ok and check4

	# 5. Clean Exit
	arena.queue_free()
	await _tick(4)
	var clean_exit := (not get_tree().paused) and is_equal_approx(Engine.time_scale, 1.0)
	print("CHECK5_CLEAN_EXIT: clean=%s | %s" % [str(clean_exit), "PASS" if clean_exit else "FAIL"])
	all_ok = all_ok and clean_exit

	print("ALL_BATTLE_PAUSE_CHECKS_OK=", all_ok)
	get_tree().quit(0 if all_ok else 1)
