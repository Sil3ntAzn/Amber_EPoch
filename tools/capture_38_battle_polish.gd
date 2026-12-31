extends Node

## Verification & Live Capture Tool for Battle Arena & HUD Polish (1v1 & 2v2):
##  - Runs BootValidator (asserts 0 errors)
##  - Captures 1v1 Rival Vex battle -> _visual_check/38a_battle_1v1_polish.png
##  - Captures 2v2 Scout Twins battle -> _visual_check/38b_battle_2v2_polish.png
##  - Verifies HD-2D Grassy Arena floor, centered floating HP bars (zero 2v2 overlap),
##    centered event toast, "2v2 · " timer format, and vertical cooldown sweep + centered countdown!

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
	print("[CAPTURE38] BootValidator: %d errors (%d checks)" % [bv_errs, int(bv.get("checks_run", 0))])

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

	# --- 1) LIVE 1v1 RIVAL VEX BATTLE (Kindlony Lv.7 vs. Rival Vex's Finnyx Lv.7) ---
	GameState.select_starter("kindlony", false)
	var p1 := GameState.create_starter_instance("kindlony", 7)
	p1["caught_ball_id"] = "poke_ball"
	p1["moves"] = ["scratch", "growl", "ember", "quick_attack"]
	var p2 := GameState.create_creature("trilobug", 6)
	p2["caught_ball_id"] = "poke_ball"
	GameState.party = [p1, p2]
	GameState.bag["amber_orb"] = 10
	GameState.bag["amber_nectar"] = 0

	var vex_enc := Route1RivalVexEncounter.new()
	var vex_ctx := vex_enc.build_battle_context()
	vex_enc.free()
	vex_ctx["field_effect_id"] = FieldEffectManager.FIELD_GRASSY
	GameState.pending_battle_context = vex_ctx.duplicate(true)

	var arena := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena)
	for _i in range(8):
		await get_tree().process_frame

	if is_instance_valid(arena.player_battler):
		arena.player_battler.primal_charge = 64.0
		arena.player_battler.primal_charge_changed.emit(64.0, false)
		arena.player_battler._move_cooldowns["ember"] = 3.9
		arena.player_battler._move_cooldown_max["ember"] = 5.0

	GameState.clear_weather()
	arena.battle_hud.set_overworld_weather_badge("clear")
	arena.enqueue_battle_toast("")
	arena.enqueue_battle_toast("Rival Rory sent out Finnyx (Lv.7)!", Color("#1A1B20"), Color("#8C6239"), Color("#F6EED9"), 4.0)
	arena._refresh_pb_control_buttons()
	arena.battle_hud.refresh_type_effectiveness_badges()
	arena.battle_hud.refresh_move_buttons()
	if is_instance_valid(arena._hud_plates_canvas):
		arena._hud_plates_canvas.queue_redraw()
	for _j in range(6):
		await get_tree().process_frame

	if is_instance_valid(arena.player_battler):
		arena.player_battler._move_cooldowns["ember"] = 3.9
	arena.battle_hud.refresh_move_buttons()
	if is_instance_valid(arena._hud_plates_canvas):
		arena._hud_plates_canvas.queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw

	var has_hd2d_floor_1v1: bool = is_instance_valid(arena.hd2d_stage._arena_root.get_node_or_null("GrassyArenaHD2DFloor"))
	var toast_rect_1v1: Rect2 = arena._toast_panel.get_global_rect() if is_instance_valid(arena._toast_panel) else Rect2()
	var toast_mid_1v1: float = toast_rect_1v1.position.x + toast_rect_1v1.size.x * 0.5
	var cd_txt_1v1: String = arena.battle_hud.get_move_cooldown_timer_text(2)
	var cd_vis_1v1: bool = arena.battle_hud.is_move_cooldown_fill_visible(2)

	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/38a_battle_1v1_polish.png" % OUT_DIR)
	print("[CAPTURE38] Saved 38a_battle_1v1_polish.png (%dx%d) hd2d_floor=%s toast_mid=%.1f cd=%s" % [img.get_width(), img.get_height(), str(has_hd2d_floor_1v1), toast_mid_1v1, cd_txt_1v1])

	arena.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- 2) LIVE 2v2 DOUBLES BATTLE (Kindlony + Finnyx vs. Scout Twins' Trilobug + Tricerock) ---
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
	arena2.battle_hud.set_overworld_weather_badge("rain")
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

	var timer_txt_2v2: String = arena2.battle_hud._timer_label.text if is_instance_valid(arena2.battle_hud._timer_label) else ""
	var toast_rect_2v2: Rect2 = arena2._toast_panel.get_global_rect() if is_instance_valid(arena2._toast_panel) else Rect2()
	var toast_mid_2v2: float = toast_rect_2v2.position.x + toast_rect_2v2.size.x * 0.5
	var cd_txt_2v2: String = arena2.battle_hud.get_move_cooldown_timer_text(3)
	var front_below_ok: bool = (
		arena2.pb_engine.player_fighters.size() == 2
		and arena2.pb_engine.enemy_fighters.size() == 2
		and (not arena2.pb_engine.player_fighters[0]._anchor_hp_below_ring)
		and arena2.pb_engine.player_fighters[1]._anchor_hp_below_ring
		and (not arena2.pb_engine.enemy_fighters[0]._anchor_hp_below_ring)
		and arena2.pb_engine.enemy_fighters[1]._anchor_hp_below_ring
	)
	var med2: Rect2 = arena2.battle_hud.get_center_medallion_rect()

	var img2 := get_viewport().get_texture().get_image()
	img2.save_png("%s/38b_battle_2v2_polish.png" % OUT_DIR)
	print("[CAPTURE38] Saved 38b_battle_2v2_polish.png (%dx%d) timer='%s' toast_mid=%.1f cd=%s med2=%s" % [img2.get_width(), img2.get_height(), timer_txt_2v2, toast_mid_2v2, cd_txt_2v2, str(med2)])

	arena2.queue_free()
	await get_tree().process_frame

	var checks := {
		"boot_validator_zero_errors": bv_errs == 0,
		"hd2d_grassy_floor_active": has_hd2d_floor_1v1,
		"1v1_toast_dead_centered": absf(toast_mid_1v1 - 192.0) <= 2.5,
		"2v2_toast_dead_centered": absf(toast_mid_2v2 - 192.0) <= 2.5,
		"2v2_timer_middle_dot": timer_txt_2v2.begins_with("2v2 · "),
		"2v2_medallion_clear": med2.position.x >= 157.0 and med2.end.x <= 227.0,
		"1v1_cooldown_3_9s_and_sweep": cd_txt_1v1 == "3.9s" and cd_vis_1v1,
		"2v2_cooldown_3_9s": cd_txt_2v2 == "3.9s",
		"2v2_front_lane_hp_below_ring": front_below_ok,
	}
	var failed: Array[String] = []
	for k in checks.keys():
		if not bool(checks[k]):
			failed.append(k)
	print("[CAPTURE38] Checks: %s" % JSON.stringify(checks))
	if failed.is_empty():
		print("[CAPTURE38] ALL CHECKS PASSED!")
		get_tree().quit(0)
	else:
		push_error("[CAPTURE38] FAILED CHECKS: %s" % ", ".join(failed))
		get_tree().quit(1)
