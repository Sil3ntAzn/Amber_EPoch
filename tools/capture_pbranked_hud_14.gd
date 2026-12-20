extends Node

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/14_pbranked_battle_hud_and_guard.png"


func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1152, 720))
	get_tree().root.content_scale_size = Vector2i(384, 240)
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	get_tree().root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	call_deferred("_run")


func _run() -> void:
	if AudioManager != null:
		AudioServer.set_bus_mute(0, true)

	# 3-creature party so Bottom-Left Bench Switch Strip shows 2 miniature portraits with live HP micro-bars!
	var p0 := GameState.create_creature("kindlony", 14)
	p0["moves"] = ["ember", "quick_attack", "flame_charge", "protect"]
	p0["hp"] = int(round(float(p0["max_hp"]) * 0.86))
	var p1 := GameState.create_creature("finnyx", 12)
	p1["hp"] = int(round(float(p1["max_hp"]) * 0.72))
	var p2 := GameState.create_creature("cycylo", 12)
	GameState.party = [p0, p1, p2]
	GameState.party_changed.emit()
	GameState.bag["amber_orb"] = 10
	GameState.bag.erase("amber_nectar")
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.set_flag("battle_tutorial_completed", true)
	GameState.set_weather(GameState.Weather.SUN, 18.0)

	GameState.pending_battle_context = {
		"mode": "wild",
		"simulated": false,
		"habitat_id": "route_1",
		"zone_id": "route_1",
		"arena_theme": "meadow_clearing",
		"lighting_preset": "DAYLIGHT_MORNING",
		"species_id": "trilobug",
		"level": 13,
		"match_duration_sec": 240.0,
	}

	var sc := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := sc.instantiate() as ArenaBattleScene
	arena.blackout_perform_scene_change = false
	arena.enable_stun_to_catch = false
	add_child(arena)

	for _i in range(18):
		await get_tree().process_frame

	# Frame fighters cleanly inside CLOSE/MID reach, activate Manual Mode, ATK+1 badge, BRN on foe,
	# Ember mid-cooldown (smooth cooldown sweep), Quick Attack + Flame Charge + Protect ready & glowing in-reach,
	# Primal ready glowing gold, Dodge mid-cooldown fill, and Balanced Guard actively bracing in cyan!
	var eng := arena.pb_engine
	var pf := eng.get_focused_player_fighter()
	var ef := eng.get_targeted_enemy_fighter()
	eng.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	eng.match_time_left = 222.0 # 03:42
	eng.player_pos = Vector2(-1.45, 0.25)
	eng.enemy_pos = Vector2(1.55, -0.25)
	if is_instance_valid(pf):
		pf.arena_pos_xz = Vector2(-1.45, 0.25)
		pf.guard_cd = 0.0
		pf.hit_stun_timer = 0.0
		pf.dodge_cd = 0.85
	if is_instance_valid(ef):
		ef.arena_pos_xz = Vector2(1.55, -0.25)

	GameState.set_weather(GameState.Weather.SUN, 18.0)
	arena.player_battler.modify_stat_stage("atk", 1, false)
	arena.enemy_battler.modify_stat_stage("def", -1, false)
	arena.player_battler.primal_charge = 100.0
	arena.player_battler.primal_charge_changed.emit(100.0, 100.0)
	arena.enemy_battler.hp = int(round(float(arena.enemy_battler.max_hp) * 0.64))
	arena.enemy_battler.status = ArenaBattler.StatusCondition.BURN
	arena.enemy_battler.hp_changed.emit(arena.enemy_battler.hp, arena.enemy_battler.max_hp)
	arena.enemy_battler.status_changed.emit(arena.enemy_battler.status)
	print("[CAPTURE_14] player_stages=", arena.player_battler.stat_stages, " enemy_stages=", arena.enemy_battler.stat_stages, " weather=", GameState.active_weather)

	# Trigger Balanced Guard brace (0.5s cyan shield + GRD! active state) & put Ember on cooldown sweep
	eng.trigger_guard(true)
	eng.player_dodge_cd = 0.85
	arena.player_battler.reset_move_cooldowns()
	arena.player_battler.start_move_cooldown(MoveDatabase.get_move("ember"))
	arena.player_battler._move_cooldowns["ember"] = 2.4
	arena._set_log("")

	# Freeze engine briefly so the posed combat snapshot stays ultra crisp during capture
	eng.battle_active = false
	arena.battle_hud.refresh_move_buttons()
	arena._refresh_pb_control_buttons()

	for _j in range(10):
		await get_tree().process_frame
		if is_instance_valid(arena.hd2d_stage):
			arena.hd2d_stage._process(0.016)
	# Ensure ATK+1 / DEF-1 stat badges stay crisp after any opening switch-in deferred effects
	arena.player_battler.stat_stages["atk"] = 1
	arena.enemy_battler.stat_stages["def"] = -1
	for _k in range(2):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw

	var img := get_viewport().get_texture().get_image()
	if img != null and not img.is_empty():
		var err := img.save_png(OUT_PATH)
		print("[CAPTURE_14] Saved %s (%dx%d) err=%d" % [OUT_PATH, img.get_width(), img.get_height(), err])
	else:
		push_error("[CAPTURE_14] Viewport image empty!")

	get_tree().quit(0)
