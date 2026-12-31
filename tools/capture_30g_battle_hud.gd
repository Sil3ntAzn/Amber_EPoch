extends Node

## Full Verification & Live Capture Tool for the Unified Carved-Basalt & Aged-Bronze Battle HUD:
##  - Runs BootValidator (asserts 0 errors)
##  - Captures live 1v1 Rival Vex battle (Kindlony Lv.7 vs. Rival Vex's Finnyx Lv.7) ->
##    _visual_check/30g_battle_hud_overhaul.png
##  - Verifies live 1v1 Wild Battle (ORB [N] classic Poké Ball button + inset badges),
##    2v2 Doubles (Scout Twins -> 30g_battle_hud_2v2_verify.png), and 1v3 Story Trio Boss!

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
	print("[CAPTURE30G] BootValidator: %d errors (%d checks)" % [bv_errs, int(bv.get("checks_run", 0))])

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

	# --- 1) LIVE 1v1 RIVAL VEX BATTLE CAPTURE (Kindlony Lv.7 vs. Rival Vex's Finnyx Lv.7 -> 30g_battle_hud_overhaul.png) ---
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

	# Route canonical Rival Vex intro event banner cleanly through the FIFO toast queue + CLEAR weather pill
	GameState.clear_weather()
	arena.battle_hud.set_overworld_weather_badge("clear")
	arena.enqueue_battle_toast("")
	arena.enqueue_battle_toast("Rival Vex sent out Finnyx (Lv.7)!", Color("#1A1B20"), Color("#8C6239"), Color("#F6EED9"), 4.0)
	arena._refresh_pb_control_buttons()
	arena.battle_hud.refresh_type_effectiveness_badges()
	arena.battle_hud.refresh_move_buttons()
	if is_instance_valid(arena._hud_plates_canvas):
		arena._hud_plates_canvas.queue_redraw()
	for _j in range(6):
		await get_tree().process_frame

	# Freeze showcase cooldown for crisp deterministic capture
	if is_instance_valid(arena.player_battler):
		arena.player_battler._move_cooldowns["ember"] = 3.9
	arena.battle_hud.refresh_move_buttons()
	if is_instance_valid(arena._hud_plates_canvas):
		arena._hud_plates_canvas.queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw

	var med1 := arena.battle_hud.get_center_medallion_rect()
	var w1 := arena.battle_hud.get_active_weather_pill_rect()
	var dock1 := arena.battle_hud.get_bottom_command_dock().get_global_rect()
	var dodge_sb := arena._dodge_btn.get_theme_stylebox("normal") as StyleBoxFlat
	var mode_sb := arena._mode_btn.get_theme_stylebox("normal") as StyleBoxFlat
	var trainer_hides_orb := is_instance_valid(arena._catch_btn) and (not arena._catch_btn.visible)
	var has_tab_when_party_gt1 := is_instance_valid(arena.battle_hud.find_child("BenchSwitchKeyBadge", true, false)) and (arena.battle_hud.find_child("BenchSwitchKeyBadge", true, false) as Control).visible
	var all_cards_1v1 := true
	for mi in range(4):
		if not (arena.battle_hud.has_move_card_icons(mi) and arena.battle_hud.is_move_label_fitting(mi) and arena.battle_hud.is_move_badge_clear_of_title(mi)):
			all_cards_1v1 = false

	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/30g_battle_hud_overhaul.png" % OUT_DIR)
	print("[CAPTURE30G] Saved 30g_battle_hud_overhaul.png (%dx%d) enemy=%s" % [img.get_width(), img.get_height(), arena.enemy_battler.species_id if is_instance_valid(arena.enemy_battler) else ""])

	arena.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- 1B) WILD 1v1 VERIFICATION (Confirms ORB [N] classic Poké Ball button renders cleanly in wild battles!) ---
	var wild_e := GameState.create_creature("finnyx", 8)
	GameState.pending_battle_context = {
		"mode": "wild",
		"habitat_id": "cycad_trail",
		"zone_id": "route_1",
		"arena_theme": "meadow_clearing",
		"lighting_preset": "DAYLIGHT_MORNING",
		"encounter": wild_e,
		"enemy_species_id": "finnyx",
		"enemy_level": 8,
	}
	var wild_arena := arena_ps.instantiate() as ArenaBattleScene
	add_child(wild_arena)
	for _w in range(6):
		await get_tree().process_frame
	var wild_orb_ok := (
		is_instance_valid(wild_arena._catch_btn)
		and wild_arena._catch_btn.visible
		and is_instance_valid(wild_arena._catch_btn.get_node_or_null("OrbKeyBadge"))
		and is_instance_valid(wild_arena._catch_btn.get_node_or_null("PokeballIcon"))
	)
	wild_arena.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- 2) LIVE 2v2 DOUBLES VERIFICATION (Scout Twins -> 30g_battle_hud_2v2_verify.png) ---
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
		"party_roster": [GameState.create_creature("trilobug", 14), GameState.create_creature("tricerock", 14)],
	}
	var arena2 := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena2)
	for _k in range(8):
		await get_tree().process_frame
	arena2.battle_hud.set_field_effect("", false)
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
	await RenderingServer.frame_post_draw

	var med2 := arena2.battle_hud.get_center_medallion_rect()
	var dock2 := arena2.battle_hud.get_bottom_command_dock().get_global_rect()
	var mode2_sb := arena2._mode_btn.get_theme_stylebox("normal") as StyleBoxFlat
	var img2 := get_viewport().get_texture().get_image()
	img2.save_png("%s/30g_battle_hud_2v2_verify.png" % OUT_DIR)
	print("[CAPTURE30G] Saved 30g_battle_hud_2v2_verify.png (%dx%d)" % [img2.get_width(), img2.get_height()])

	arena2.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- 3) LIVE 1v3 STORY TRIO BOSS VERIFICATION ---
	GameState.pending_battle_context = {
		"mode": "boss",
		"is_story_trio_boss": true,
		"battle_format": BattleConfig.BattleFormat.STORY_TRIO_BOSS_1V3,
		"trio_boss_title": "APEX FOSSIL TRIAD",
		"triple_species_ids": ["ignition_fossil", "conduit_fossil", "extinction_fossil"],
		"level": 40,
		"habitat_id": "epoch_citadel",
		"arena_theme": "epoch_observatory",
	}
	var arena3 := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena3)
	for _n in range(8):
		await get_tree().process_frame
	var med3 := arena3.battle_hud.get_center_medallion_rect()
	var dock3 := arena3.battle_hud.get_bottom_command_dock().get_global_rect()
	arena3.queue_free()
	await get_tree().process_frame

	var checks := {
		"boot_validator_zero_errors": bv_errs == 0,
		"1v1_medallion_clear": med1.position.x >= 157.0 and med1.end.x <= 227.0,
		"1v1_weather_pill_wide": w1.size.x >= 50.0,
		"1v1_cards_icons_inset_fit": all_cards_1v1,
		"1v1_dock_fits_viewport": dock1.size.x <= 384.5 and dock1.position.x >= -0.5,
		"1v1_trainer_hides_orb": trainer_hides_orb,
		"1v1_party_gt1_shows_tab": has_tab_when_party_gt1,
		"wild_orb_n_badge_and_icon": wild_orb_ok,
		"dock_basalt_no_legacy_blue": (
			dodge_sb != null and dodge_sb.bg_color.is_equal_approx(Color("#1A1B20"))
			and mode_sb != null and mode_sb.bg_color.is_equal_approx(Color("#1A1B20"))
			and mode2_sb != null and mode2_sb.bg_color.is_equal_approx(Color("#1A1B20"))
		),
		"2v2_medallion_and_dock_clear": med2.position.x >= 157.0 and med2.end.x <= 227.0 and dock2.size.x <= 384.5,
		"1v3_medallion_and_dock_clear": med3.position.x >= 157.0 and med3.end.x <= 227.0 and dock3.size.x <= 384.5,
	}
	var failed: Array[String] = []
	for k in checks.keys():
		if not bool(checks[k]):
			failed.append(k)
	print("[CAPTURE30G] Checks: %s" % JSON.stringify(checks))
	print("[CAPTURE30G] Metrics: med1=%s med2=%s med3=%s w1=%s dock1=%s" % [str(med1), str(med2), str(med3), str(w1), str(dock1)])
	if failed.is_empty():
		print("[CAPTURE30G] ALL CHECKS PASSED!")
		get_tree().quit(0)
	else:
		push_error("[CAPTURE30G] FAILED CHECKS: %s" % ", ".join(failed))
		get_tree().quit(1)
