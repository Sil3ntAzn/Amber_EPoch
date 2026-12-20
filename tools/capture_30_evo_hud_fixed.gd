extends Node

## Verification Capture Script for Evolution Complete Modal & Live Carved-Basalt Battle HUD:
##   - 30j_evolution_ceremony_fixed.png   (Kindlony -> Pyrodon Lv.16 w/ Fire Fang in-card amber badge + crisp upward green arrows + 0 top scrim banner)
##   - 30j_evolution_cutscene_fixed.png   (EvolutionCutscene reveal parity check)
##   - 30g_battle_hud_overhaul.png        (Live Kindlony vs. Finnyx in SUN weather — carved-basalt HUD, unclipped SUN, icon dock, [TAB]/[M] badges)

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check"


func _tick(n: int = 2) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	await _tick(3)
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	GameState.story_flags["battle_tutorial_complete"] = true
	GameState.story_flags["battle_tutorial_completed"] = true
	if TrainerSettings != null:
		TrainerSettings.battle_tutorial_prompts = false

	# ------------------------------------------------------------------
	# 1. Capture 30j_evolution_ceremony_fixed.png (Live Lv.15->16 EvolutionPopup + Fire Fang in-card!)
	# ------------------------------------------------------------------
	var k15 := GameState.create_creature("kindlony", 15)
	k15["moves"] = ["scratch", "growl", "ember", "quick_attack"]
	k15["learned_moves"] = ["scratch", "growl", "ember", "quick_attack", "flame_charge"]
	k15["exp"] = maxi(0, GameState.get_exp_for_next_level(15) - 5)
	GameState.party = [k15]
	GameState.last_move_learn_banners.clear()
	GameState._deferred_evo_move_banners.clear()
	var exp_res := GameState.award_party_exp(0, 140, false)
	if is_instance_valid(GameState._active_evolution_popup):
		GameState._active_evolution_popup.queue_free()
		GameState._active_evolution_popup = null
		await _tick(2)

	var evo := (load("res://ui/EvolutionScreen.tscn") as PackedScene).instantiate() as EvolutionPopup
	evo.fast_mode = true
	evo.setup(0, "kindlony", "pyrodon", true, false)
	add_child(evo)
	await _tick(10)
	evo._flash_intensity = 0.06
	await _tick(2)
	await RenderingServer.frame_post_draw
	var img_evo := get_viewport().get_texture().get_image()
	img_evo.save_png("%s/30j_evolution_ceremony_fixed.png" % OUT_DIR)
	var top_banner_alive := is_instance_valid(GameState._move_banner_layer)
	var move_badge := evo.find_child("NewMoveLearnedBadge", true, false)
	var badge_lbl := move_badge.find_child("LearnedMoveBannerText", true, false) as Label if is_instance_valid(move_badge) else null
	print("[CAPTURE 30j] saved 30j_evolution_ceremony_fixed.png (%dx%d) pills=%d badges=%d top_scrim_banner=%s in_card_text='%s' lv=%d" % [
		img_evo.get_width(), img_evo.get_height(),
		evo.get_stat_gain_pill_count(), evo.get_badge_count(),
		str(top_banner_alive), badge_lbl.text if is_instance_valid(badge_lbl) else "",
		int(exp_res.get("new_level", 0))
	])
	evo.queue_free()
	await _tick(3)

	# ------------------------------------------------------------------
	# 2. Capture 30j_evolution_cutscene_fixed.png (EvolutionCutscene parity check)
	# ------------------------------------------------------------------
	var k18 := GameState.create_creature("kindlony", 18)
	k18["moves"] = ["scratch", "growl", "ember", "quick_attack"]
	GameState.party = [k18]
	var evo_plan := EvolutionManager.evaluate_party_evolution(0)
	var cut := EvolutionManager.launch_evolution_cutscene(self, evo_plan, null, false)
	await _tick(2)
	cut.set_showcase_reveal_state()
	await _tick(4)
	await RenderingServer.frame_post_draw
	var img_cut := get_viewport().get_texture().get_image()
	img_cut.save_png("%s/30j_evolution_cutscene_fixed.png" % OUT_DIR)
	print("[CAPTURE 30j_cut] saved 30j_evolution_cutscene_fixed.png (%dx%d) pills=%d badges=%d" % [
		img_cut.get_width(), img_cut.get_height(),
		cut.get_stat_gain_pill_count(), cut.get_badge_count()
	])
	cut.close_cutscene()
	await _tick(3)

	# ------------------------------------------------------------------
	# 3. Capture 30g_battle_hud_overhaul.png (Live Kindlony vs. Finnyx in SUN + Carved-Basalt HUD!)
	# ------------------------------------------------------------------
	GameState.clear_weather()
	GameState.active_battle_overworld_weather = "clear"
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)
	var p0 := GameState.create_creature("kindlony", 14)
	p0["moves"] = ["ember", "quick_attack", "flame_charge", "protect"]
	p0["caught_ball_id"] = "poke_ball"
	var p1 := GameState.create_creature("finnyx", 13)
	p1["caught_ball_id"] = "great_ball"
	var p2 := GameState.create_creature("cycylo", 12)
	p2["caught_ball_id"] = "friend_ball"
	var wild_fin := GameState.create_creature("finnyx", 15)
	GameState.party = [p0, p1, p2]
	GameState.party_changed.emit()
	GameState.bag["amber_orb"] = 8
	GameState.bag["amber_nectar"] = 2

	GameState.pending_battle_context = {
		"mode": "wild",
		"simulated": false,
		"zone_id": "route_1",
		"habitat_id": "route_1",
		"arena_theme": "meadow_clearing",
		"lighting_preset": "DAYLIGHT_MORNING",
		"show_spectators": false,
		"arena_mode": "natural",
		"encounter": wild_fin,
		"enemy_species_id": "finnyx",
		"enemy_level": 15,
	}

	var arena := (load("res://scenes/arena_battle.tscn") as PackedScene).instantiate() as ArenaBattleScene
	arena.blackout_perform_scene_change = false
	arena.enable_stun_to_catch = false
	add_child(arena)
	await _tick(10)

	if is_instance_valid(arena._toast_panel):
		arena._toast_panel.visible = false
	arena.pb_engine.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	arena.pb_engine.player_pos = Vector2(-3.2, 0.25)
	arena.pb_engine.enemy_pos = Vector2(3.2, -0.25)
	if is_instance_valid(arena.player_battler):
		arena.player_battler.primal_charge = 72.0
		arena.player_battler.primal_charge_changed.emit(72.0, false)
		var p_max := arena.player_battler.max_hp
		arena.player_battler.hp = int(round(float(p_max) * 0.86))
		arena._player_hp_trail = float(p_max) * 0.98
		arena.player_battler.stat_stages["atk"] = 1
		if arena.player_battler.moves.size() >= 1 and arena.player_battler.moves[0] != null:
			arena.player_battler._move_cooldowns[arena.player_battler.moves[0].move_id] = 2.4
	if is_instance_valid(arena.enemy_battler):
		var e_max := arena.enemy_battler.max_hp
		arena.enemy_battler.hp = int(round(float(e_max) * 0.68))
		arena._enemy_hp_trail = float(e_max) * 0.88

	# Live SUN weather inside the carved-bronze UnifiedCenterMedallion!
	GameState.set_weather(GameState.Weather.SUN, 15.0)
	arena._refresh_pb_control_buttons()
	arena.battle_hud.refresh_type_effectiveness_badges()
	arena.battle_hud.refresh_move_buttons()
	if is_instance_valid(arena._hud_plates_canvas):
		arena._hud_plates_canvas.queue_redraw()
	await _tick(6)
	if is_instance_valid(arena._toast_panel):
		arena._toast_panel.visible = false
	if is_instance_valid(arena.player_battler):
		arena._player_hp_trail = float(arena.player_battler.max_hp) * 0.98
	if is_instance_valid(arena.enemy_battler):
		arena._enemy_hp_trail = float(arena.enemy_battler.max_hp) * 0.88
	if is_instance_valid(arena._hud_plates_canvas):
		arena._hud_plates_canvas.queue_redraw()
	await _tick(2)
	await RenderingServer.frame_post_draw
	var img_hud := get_viewport().get_texture().get_image()
	img_hud.save_png("%s/30g_battle_hud_overhaul.png" % OUT_DIR)
	var tab_b := arena.battle_hud.get_bench_keybind_badge()
	var m_b := arena.battle_hud.get_auto_keybind_badge()
	print("[CAPTURE 30g] saved 30g_battle_hud_overhaul.png (%dx%d) weather='%s' tab_vis=%s m_vis=%s mode='%s'" % [
		img_hud.get_width(), img_hud.get_height(),
		arena.battle_hud._weather_label.text if is_instance_valid(arena.battle_hud._weather_label) else "",
		str(is_instance_valid(tab_b) and tab_b.visible),
		str(is_instance_valid(m_b) and m_b.visible),
		arena._mode_btn.text if is_instance_valid(arena._mode_btn) else ""
	])

	arena.queue_free()
	await _tick(2)
	get_tree().quit(0)
