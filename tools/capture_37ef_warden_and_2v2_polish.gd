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

	var bv := BootValidator.run_validation(false)
	var bv_errs: Array = bv.get("errors", []) as Array
	print("[CAPTURE 37EF] BootValidator errors=%d checks=%d" % [bv_errs.size(), int(bv.get("checks_run", 0))])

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
	# 1. 37e_warden_stadium_polish.png — Warden Taro's Ochre Basin Gym Stadium
	#    BASALT STADIUM [F] + Rock/Mountain Icon + Full Spaced Dialogue Banner +
	#    Elemental Move Type Pills + Dual-Type ¼× RESIST (Normal vs Rock/Steel)
	# =========================================================================
	var p0 := GameState.create_creature("kindlony", 16, "adamant")
	p0["moves"] = ["ember", "flame_charge", "quick_attack", "flamethrower"]
	var p1 := GameState.create_creature("finnyx", 15, "modest")
	var p2 := GameState.create_creature("cycylo", 14, "impish")
	GameState.party = [p0, p1, p2]
	GameState.heal_full_party(false)

	var taro_npc := ApexWardenNPC.new()
	taro_npc.trial_id = "trial_01_taro"
	taro_npc.warden_roster = [
		{ "species_id": "tricerock", "level": 14, "nature": "impish" },
		{ "species_id": "ashenmaw", "level": 16, "nature": "adamant", "held_item": "sitrus_berry" },
	]
	var taro_ctx := taro_npc.build_warden_battle_context(false)
	taro_npc.free()
	GameState.pending_battle_context = taro_ctx.duplicate(true)

	var arena_taro := ARENA_SCENE.instantiate() as ArenaBattleScene
	add_child(arena_taro)
	await _wait_frames(10)
	if is_instance_valid(arena_taro.pb_engine):
		arena_taro.pb_engine.set_control_mode(PBRankedArenaEngine.ControlMode.AUTO)
		if not arena_taro.pb_engine.enemy_fighters.is_empty():
			arena_taro.pb_engine.enemy_fighters[0].set_boss_rage_intensity(0.75)

	arena_taro.battle_hud.refresh_type_effectiveness_badges()
	arena_taro.battle_hud.refresh_move_buttons()

	var field_btn_taro := arena_taro.battle_hud.get_field_effect_button()
	var field_txt_taro := field_btn_taro.text if is_instance_valid(field_btn_taro) else ""
	var qa_eff_taro := arena_taro.battle_hud.get_move_effectiveness_badge_text(2)

	var taro_dlg := "Good! Feel the bedrock answer your strike—Tectonic Brace, hold the line!"
	arena_taro.enqueue_battle_toast("")
	arena_taro.enqueue_battle_toast("Warden Taro: \"%s\"" % taro_dlg, Color("#1A1B20"), Color("#F4A236"), Color("#FFF4D4"), 8.0)

	# Show Slot #4 (Flamethrower) on 3.9s cooldown so both ¼× RESIST & readable recharging card shine!
	if is_instance_valid(arena_taro.player_battler):
		arena_taro.player_battler._move_cooldowns["flamethrower"] = 3.9
	arena_taro.battle_hud.refresh_move_buttons()
	await _wait_frames(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT_DIR + "37e_warden_stadium_polish.png")
	print("[CAPTURE 37EF] 37e field='%s' qa_eff='%s' cd3='%s'" % [
		field_txt_taro, qa_eff_taro, arena_taro.battle_hud.get_move_cooldown_timer_text(3),
	])

	arena_taro.queue_free()
	await _wait_frames(4)

	# =========================================================================
	# 2. 37f_battle_2v2_rain_polish.png — 2v2 Doubles in RAIN Weather
	#    RAIN Weather + GRASSY ARENA [F] + Recharging Move Readability +
	#    Elemental Move Type Pills + Dual-Type Effectiveness
	# =========================================================================
	GameState.heal_full_party(false)
	GameState.active_weather = GameState.Weather.RAIN
	GameState.pending_battle_context = {
		"mode": "trainer",
		"is_trainer": true,
		"battle_format": BattleConfig.BattleFormat.DOUBLES_2V2,
		"is_doubles": true,
		"trainer_id": "scout_twins_route1",
		"trainer_name": "Scout Twins",
		"habitat_id": "cycad_trail",
		"arena_theme": "meadow_clearing",
		"lighting_preset": "RAIN_OVERCAST",
		"overworld_weather": "rain",
		"weather": GameState.Weather.RAIN,
		"party_roster": [
			{ "species_id": "trilobug", "level": 14 },
			{ "species_id": "tricerock", "level": 14 },
		],
	}

	var arena_2v2 := ARENA_SCENE.instantiate() as ArenaBattleScene
	add_child(arena_2v2)
	await _wait_frames(10)
	GameState.set_weather(GameState.Weather.RAIN, 15.0)
	if is_instance_valid(arena_2v2.pb_engine):
		arena_2v2.pb_engine.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	arena_2v2.enqueue_battle_toast("")
	arena_2v2.enqueue_battle_toast("Scout Twins challenged you to a 2v2! (Trilobug & Basaltrike)", Color("#1A1B20"), Color("#8C6239"), Color("#F6EED9"), 8.0)
	if is_instance_valid(arena_2v2.player_battler):
		arena_2v2.player_battler._move_cooldowns["flamethrower"] = 3.9
	arena_2v2.battle_hud.refresh_type_effectiveness_badges()
	arena_2v2.battle_hud.refresh_move_buttons()
	await _wait_frames(8)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT_DIR + "37f_battle_2v2_rain_polish.png")

	var field_btn_2v2 := arena_2v2.battle_hud.get_field_effect_button()
	var field_txt_2v2 := field_btn_2v2.text if is_instance_valid(field_btn_2v2) else ""
	print("[CAPTURE 37EF] 37f field='%s' eff0='%s' eff2='%s' cd3='%s'" % [
		field_txt_2v2,
		arena_2v2.battle_hud.get_move_effectiveness_badge_text(0),
		arena_2v2.battle_hud.get_move_effectiveness_badge_text(2),
		arena_2v2.battle_hud.get_move_cooldown_timer_text(3),
	])

	arena_2v2.queue_free()
	await _wait_frames(3)
	var ok := bv_errs.is_empty() and ("BASALT STADIUM" in field_txt_taro) and ("¼× RESIST" in qa_eff_taro)
	print("[CAPTURE 37EF] PASSED=%s" % str(ok))
	get_tree().quit(0 if ok else 1)
