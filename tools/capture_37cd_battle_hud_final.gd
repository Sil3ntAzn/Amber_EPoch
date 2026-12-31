extends Node

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"
const ARENA_SCENE := preload("res://scenes/arena_battle.tscn")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	call_deferred("_run_captures")


func _wait_frames(n: int = 6) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_captures() -> void:
	var win := get_window()
	if win != null:
		win.size = Vector2i(1152, 720)
	await _wait_frames(4)

	# 1. BootValidator (0 errors)
	var bv := BootValidator.run_validation(false)
	var bv_errs: Array = bv.get("errors", []) as Array
	print("[CAPTURE 37CD] BootValidator errors=%d checks=%d" % [bv_errs.size(), int(bv.get("checks_run", 0))])

	# Clean baseline state
	GameState.is_prime_sovereign = false
	GameState.story_flags.clear()
	GameState.flags.clear()
	GameState.badges.clear()
	GameState.cleared_apex_trials.clear()
	GameState.active_weather = GameState.Weather.NONE
	GameState.active_terrain = GameState.Terrain.NONE
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.player_starter_id = "kindlony"
	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_a"

	# =========================================================================
	# 1. 1v1 Battle Capture: 37c_battle_1v1_final.png
	#    Showcases "Rival Vex sent out Finnyx (Lv.7)!", "Quick Attack", and
	#    recharging Slot #3 "Ember" (3.9s) with readable move title underneath!
	# =========================================================================
	var p1v1_0 := GameState.create_creature("kindlony", 7, "adamant")
	p1v1_0["moves"] = ["scratch", "growl", "ember", "quick_attack"]
	var p1v1_1 := GameState.create_creature("trilobug", 6, "impish")
	GameState.party = [p1v1_0, p1v1_1]
	GameState.heal_full_party(false)

	GameState.pending_battle_context = {
		"mode": "trainer",
		"is_trainer": true,
		"is_rival_battle": true,
		"trainer_id": "rival_vex_route1",
		"trainer_name": "Rival Vex",
		"habitat_id": "cycad_trail",
		"arena_theme": "meadow_clearing",
		"lighting_preset": "DAYLIGHT_MORNING",
		"overworld_weather": "clear",
		"party_roster": [
			{ "species_id": "finnyx", "level": 7 },
		],
	}
	var arena_1v1 := ARENA_SCENE.instantiate() as ArenaBattleScene
	add_child(arena_1v1)
	await _wait_frames(10)
	if is_instance_valid(arena_1v1.pb_engine):
		arena_1v1.pb_engine.set_control_mode(PBRankedArenaEngine.ControlMode.AUTO)
	# Put Slot #3 (Ember) onto cooldown so recharging sweep + legible title show crisply
	if is_instance_valid(arena_1v1.player_battler) and arena_1v1.player_battler.moves.size() >= 3:
		var ember_mv := arena_1v1.player_battler.moves[2]
		arena_1v1.player_battler.start_move_cooldown(ember_mv)
	arena_1v1.set("_toast_queue", [])
	arena_1v1.set("_toast_timer", 0.0)
	arena_1v1.enqueue_battle_toast("Rival Vex sent out Finnyx (Lv.7)!", Color("#1A1B20"), Color("#8C6239"), Color("#F6EED9"), 8.0)
	arena_1v1.battle_hud.refresh_move_buttons()
	await _wait_frames(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT_DIR + "37c_battle_1v1_final.png")
	print("[CAPTURE 37CD] Saved %s37c_battle_1v1_final.png" % OUT_DIR)

	var f_ok := true
	var disp_f := BattleHUD.get_display_font()
	if disp_f is FontVariation:
		var fv := disp_f as FontVariation
		print("[CAPTURE 37CD] DisplayFont spacing_space=%d wdth=%s" % [fv.spacing_space, str(fv.variation_opentype.get("wdth", 0))])
		if fv.spacing_space < 2:
			f_ok = false
	for mi in range(4):
		var mb := arena_1v1.battle_hud.get_move_button(mi)
		if mb != null:
			print("[CAPTURE 37CD] 1v1 slot %d text='%s' fs=%d cd='%s'" % [
				mi + 1, mb.text, arena_1v1.battle_hud.get_move_button_font_size(mi), arena_1v1.battle_hud.get_move_cooldown_timer_text(mi)
			])

	arena_1v1.queue_free()
	await _wait_frames(4)

	# =========================================================================
	# 2. 2v2 Battle Capture: 37d_battle_2v2_final.png
	#    Showcases "Scout Twins challenged you to a 2v2! (Trilobug & Basaltrike)",
	#    "Flame Charge", "Quick Attack", and recharging Slot #4 "Flamethrower" (3.9s)!
	# =========================================================================
	var p2v2_0 := GameState.create_creature("kindlony", 16, "adamant")
	p2v2_0["moves"] = ["ember", "flame_charge", "quick_attack", "flamethrower"]
	var p2v2_1 := GameState.create_creature("finnyx", 15, "modest")
	var p2v2_2 := GameState.create_creature("cycylo", 14, "impish")
	GameState.party = [p2v2_0, p2v2_1, p2v2_2]
	GameState.heal_full_party(false)

	GameState.pending_battle_context = {
		"mode": "trainer",
		"is_trainer": true,
		"battle_format": BattleConfig.BattleFormat.DOUBLES_2V2,
		"is_doubles": true,
		"trainer_id": "scout_twins_route1",
		"trainer_name": "Scout Twins",
		"habitat_id": "cycad_trail",
		"arena_theme": "meadow_clearing",
		"lighting_preset": "DAYLIGHT_MORNING",
		"overworld_weather": "clear",
		"party_roster": [
			{ "species_id": "trilobug", "level": 14 },
			{ "species_id": "tricerock", "level": 14 },
		],
	}
	var arena_2v2 := ARENA_SCENE.instantiate() as ArenaBattleScene
	add_child(arena_2v2)
	await _wait_frames(10)
	if is_instance_valid(arena_2v2.pb_engine):
		arena_2v2.pb_engine.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	if is_instance_valid(arena_2v2.player_battler) and arena_2v2.player_battler.moves.size() >= 4:
		var ft_mv := arena_2v2.player_battler.moves[3]
		arena_2v2.player_battler.start_move_cooldown(ft_mv)
	arena_2v2.set("_toast_queue", [])
	arena_2v2.set("_toast_timer", 0.0)
	arena_2v2.enqueue_battle_toast("Scout Twins challenged you to a 2v2! (Trilobug & Basaltrike)", Color("#1A1B20"), Color("#8C6239"), Color("#F6EED9"), 8.0)
	arena_2v2.battle_hud.refresh_move_buttons()
	await _wait_frames(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT_DIR + "37d_battle_2v2_final.png")
	print("[CAPTURE 37CD] Saved %s37d_battle_2v2_final.png" % OUT_DIR)

	for mi in range(4):
		var mb := arena_2v2.battle_hud.get_move_button(mi)
		if mb != null:
			print("[CAPTURE 37CD] 2v2 slot %d text='%s' fs=%d cd='%s'" % [
				mi + 1, mb.text, arena_2v2.battle_hud.get_move_button_font_size(mi), arena_2v2.battle_hud.get_move_cooldown_timer_text(mi)
			])

	arena_2v2.queue_free()
	await _wait_frames(3)
	var passed := bv_errs.is_empty() and f_ok
	print("[CAPTURE 37CD] PASSED=%s" % str(passed))
	get_tree().quit(0 if passed else 1)
