extends Node

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/15a_battle_2v2_doubles.png"


func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1152, 720))
	get_tree().root.content_scale_size = Vector2i(384, 240)
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	get_tree().root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	call_deferred("_run")


func _run() -> void:
	if AudioManager != null:
		AudioServer.set_bus_mute(0, true)

	var p0 := GameState.create_creature("kindlony", 22)
	p0["moves"] = ["ember", "quick_attack", "flame_charge", "protect"]
	p0["hp"] = int(round(float(p0["max_hp"]) * 0.88))
	var p1 := GameState.create_creature("finnyx", 22)
	p1["moves"] = ["water_gun", "surf", "aqua_jet", "protect"]
	p1["hp"] = int(round(float(p1["max_hp"]) * 0.76))
	var p2 := GameState.create_creature("cycylo", 20)
	GameState.party = [p0, p1, p2]
	GameState.party_changed.emit()
	GameState.bag.erase("amber_nectar")
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.set_flag("battle_tutorial_completed", true)

	GameState.pending_battle_context = {
		"mode": "trainer",
		"battle_format": BattleConfig.BattleFormat.DOUBLES_2V2,
		"is_doubles": true,
		"trainer_name": "Duo Scouts Kai & Lina",
		"habitat_id": "route_1",
		"zone_id": "route_1",
		"arena_theme": "meadow_clearing",
		"lighting_preset": "DAYLIGHT_MORNING",
		"party_roster": [
			GameState.create_creature("cycylo", 21),
			GameState.create_creature("trilobug", 21),
		],
		"match_duration_sec": 240.0,
	}

	var sc := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := sc.instantiate() as ArenaBattleScene
	arena.blackout_perform_scene_change = false
	add_child(arena)

	for _i in range(16):
		await get_tree().process_frame

	var eng := arena.pb_engine
	eng.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	eng.match_time_left = 215.0 # 03:35
	# Swap focus to Slot 1 (Finnyx) via swap_player_focus to showcase gold focus highlight + Finnyx move bar!
	eng.swap_player_focus(0)
	eng.cycle_enemy_target(0)
	if eng.player_fighters.size() >= 2:
		eng.player_fighters[0].sync_pos_from_xz(Vector2(-3.2, -1.6))
		eng.player_fighters[1].sync_pos_from_xz(Vector2(-4.4, 2.2))
	if eng.enemy_fighters.size() >= 2:
		eng.enemy_fighters[0].sync_pos_from_xz(Vector2(2.8, -1.7))
		eng.enemy_fighters[1].sync_pos_from_xz(Vector2(4.2, 2.1))

	arena.enemy_battlers[0].hp = int(round(float(arena.enemy_battlers[0].max_hp) * 0.68))
	arena.enemy_battlers[1].hp = int(round(float(arena.enemy_battlers[1].max_hp) * 0.84))
	arena.player_battlers[0].reset_move_cooldowns()
	arena.player_battlers[0].start_move_cooldown(MoveDatabase.get_move("ember"))
	arena.player_battlers[0]._move_cooldowns["ember"] = 2.1
	arena.player_battlers[0].primal_charge = 100.0
	arena._set_log("")

	eng.battle_active = false
	arena.battle_hud.refresh_move_buttons()
	arena._refresh_pb_control_buttons()

	for _j in range(10):
		await get_tree().process_frame
		if is_instance_valid(arena.hd2d_stage):
			arena.hd2d_stage._process(0.016)
	await RenderingServer.frame_post_draw

	var img := get_viewport().get_texture().get_image()
	if img != null and not img.is_empty():
		var err := img.save_png(OUT_PATH)
		print("[CAPTURE_15A] Saved %s (%dx%d) err=%d" % [OUT_PATH, img.get_width(), img.get_height(), err])
	get_tree().quit(0)
