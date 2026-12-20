extends Node

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/15b_battle_1v3_story_trio_boss.png"


func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1152, 720))
	get_tree().root.content_scale_size = Vector2i(384, 240)
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	get_tree().root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	call_deferred("_run")


func _run() -> void:
	if AudioManager != null:
		AudioServer.set_bus_mute(0, true)

	var p0 := GameState.create_creature("kindlony", 46)
	p0["moves"] = ["flamethrower", "quick_attack", "flame_charge", "protect"]
	p0["hp"] = int(round(float(p0["max_hp"]) * 0.84))
	var p1 := GameState.create_creature("finnyx", 44)
	var p2 := GameState.create_creature("cycylo", 44)
	GameState.party = [p0, p1, p2]
	GameState.party_changed.emit()
	GameState.bag.erase("amber_nectar")
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.set_flag("battle_tutorial_completed", true)

	GameState.pending_battle_context = {
		"mode": "boss",
		"is_story_trio_boss": true,
		"battle_format": BattleConfig.BattleFormat.STORY_TRIO_BOSS_1V3,
		"trio_boss_title": "APEX FOSSIL TRIAD",
		"triple_species_ids": ["ignition_fossil", "conduit_fossil", "extinction_fossil"],
		"level": 48,
		"habitat_id": "epoch_citadel",
		"zone_id": "epoch_citadel",
		"arena_theme": "epoch_observatory",
		"lighting_preset": "NIGHT_CITADEL",
		"match_duration_sec": 300.0,
	}

	var sc := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := sc.instantiate() as ArenaBattleScene
	arena.blackout_perform_scene_change = false
	add_child(arena)

	for _i in range(16):
		await get_tree().process_frame

	var eng := arena.pb_engine
	eng.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	eng.match_time_left = 248.0 # 04:08
	eng.cycle_enemy_target(1) # Lock onto Center Core

	if not eng.player_fighters.is_empty():
		eng.player_fighters[0].sync_pos_from_xz(Vector2(-4.4, 0.2))
	if eng.enemy_fighters.size() >= 3:
		eng.enemy_fighters[0].sync_pos_from_xz(Vector2(3.2, -3.1))
		eng.enemy_fighters[1].sync_pos_from_xz(Vector2(5.1, 0.0))
		eng.enemy_fighters[2].sync_pos_from_xz(Vector2(3.2, 3.1))

	# Show distinct live HP progress on each of the 3 Triad parts!
	arena.enemy_battlers[0].hp = int(round(float(arena.enemy_battlers[0].max_hp) * 0.34))
	arena.enemy_battlers[1].hp = int(round(float(arena.enemy_battlers[1].max_hp) * 0.72))
	arena.enemy_battlers[2].hp = int(round(float(arena.enemy_battlers[2].max_hp) * 0.91))
	arena.player_battler.reset_move_cooldowns()
	arena.player_battler.start_move_cooldown(MoveDatabase.get_move("flamethrower"))
	arena.player_battler._move_cooldowns["flamethrower"] = 2.6
	arena.player_battler.primal_charge = 100.0
	arena._set_log("")

	eng.battle_active = false
	arena.battle_hud.refresh_move_buttons()
	arena._refresh_pb_control_buttons()

	for _j in range(10):
		await get_tree().process_frame
		if is_instance_valid(arena.hd2d_stage):
			arena.hd2d_stage._process(0.016)
	arena.player_battler.stat_stages["atk"] = 1
	for _k in range(2):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw

	var img := get_viewport().get_texture().get_image()
	if img != null and not img.is_empty():
		var err := img.save_png(OUT_PATH)
		print("[CAPTURE_15B] Saved %s (%dx%d) err=%d" % [OUT_PATH, img.get_width(), img.get_height(), err])
	get_tree().quit(0)
