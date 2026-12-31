extends Node

## Visual Verification Capture for Master UI & Polish Pass:
##  - _visual_check/27a_paleodex_thematic_modal.png (Kindle Isles Expedition Archive modal + unclipped ALPHA TIDALYX bg)
##  - _visual_check/27b_evolution_natural_modal.png (Natural Pokemon-style Evolution Complete + Pyrodon toast + stat pills)
##  - _visual_check/27c_battle_hud_and_arena_fix.png (Wild outdoor battle: unclipped FINNYX, soft cobble/sand, 0 flames, 0 dup callout)

const OUT_27A: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/27a_paleodex_thematic_modal.png"
const OUT_27B: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/27b_evolution_natural_modal.png"
const OUT_27C: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/27c_battle_hud_and_arena_fix.png"


func _ready() -> void:
	call_deferred("_run_captures")


func _tick(n: int = 2) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_captures() -> void:
	GameState.story_flags["battle_tutorial_complete"] = true
	GameState.story_flags["battle_tutorial_completed"] = true
	GameState.world_time_hours = 11.0
	if not GameState.cleared_apex_trials.has("trial_01_taro"):
		GameState.cleared_apex_trials.append("trial_01_taro")
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(11.0, true)
	if TrainerSettings != null:
		TrainerSettings.battle_tutorial_prompts = false
		TrainerSettings.start_in_manual = true
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)

	# ==========================================================================
	# 1. 27a_paleodex_thematic_modal.png — Kindle Isles Expedition Archive + Unclipped ALPHA TIDALYX
	# ==========================================================================
	GameState.paleodex.erase("trilobug")
	GameState.bag["amber_orb"] = 10
	var p_lead := GameState.create_creature("kindlony", 15)
	p_lead["moves"] = ["scratch", "growl", "ember", "quick_attack"]
	p_lead["learned_moves"] = ["scratch", "growl", "ember", "quick_attack", "flame_charge"]
	p_lead["exp"] = maxi(0, GameState.get_exp_for_next_level(15) - 5)
	GameState.party = [p_lead]
	GameState.party_changed.emit()

	var alpha_enc := GameState.create_creature("tidalyx", 16)
	alpha_enc["is_alpha"] = true
	alpha_enc["display_name"] = "Alpha Mosurge"
	GameState.current_habitat_id = "route_1"
	GameState.pending_battle_context = {
		"mode": "wild",
		"simulated": false,
		"zone_id": "route_1",
		"habitat_id": "route_1",
		"arena_theme": "meadow_clearing",
		"lighting_preset": "DAYLIGHT_MORNING",
		"show_spectators": false,
		"arena_mode": "natural",
		"encounter": alpha_enc,
	}

	var arena_a := (load("res://scenes/arena_battle.tscn") as PackedScene).instantiate() as ArenaBattleScene
	arena_a.blackout_perform_scene_change = false
	arena_a.enable_stun_to_catch = false
	add_child(arena_a)
	await _tick(14)

	var caught_trilo := GameState.create_creature("trilobug", 9)
	caught_trilo["origin_zone"] = "route_1"
	var dex_ui := (load("res://ui/PaleodexNewEntryUI.tscn") as PackedScene).instantiate() as PaleodexNewEntryUI
	dex_ui.configure(caught_trilo, "party", true)
	add_child(dex_ui)
	await _tick(10)
	await RenderingServer.frame_post_draw
	var img_a := get_viewport().get_texture().get_image()
	if img_a != null:
		img_a.save_png(OUT_27A)
		print("[CAPTURE 27a] saved %s (%dx%d) alpha_hdr='%s' fit=%s" % [
			OUT_27A, img_a.get_width(), img_a.get_height(),
			arena_a.get_drawn_header_name(false), str(arena_a.is_header_name_fitting(false))
		])
	dex_ui.queue_free()
	await _tick(3)

	# ==========================================================================
	# 2. 27b_evolution_natural_modal.png — Natural Evolution Complete + Pyrodon Toast + Stat Pills
	# ==========================================================================
	GameState.last_move_learn_banners.clear()
	GameState._deferred_evo_move_banners.clear()
	var exp_res := GameState.award_party_exp(0, 140, false)
	# Ensure EvolutionPopup runs directly with fast_mode = true (cleanly closing any auto-queued popup first)
	if is_instance_valid(GameState._active_evolution_popup):
		GameState._active_evolution_popup.queue_free()
		GameState._active_evolution_popup = null
		await _tick(2)
	var evo := (load("res://ui/EvolutionScreen.tscn") as PackedScene).instantiate() as EvolutionPopup
	evo.fast_mode = true
	evo.setup(0, "kindlony", "pyrodon", true, false)
	add_child(evo)
	await _tick(16)
	# Ensure fade-in of the top Pyrodon move-learn toast is fully opaque for visual inspection
	if is_instance_valid(GameState._move_banner_layer):
		var bp := GameState._move_banner_layer.get_node_or_null("LevelUpMoveBanner") as Control
		if is_instance_valid(bp):
			bp.modulate.a = 1.0
	await _tick(2)
	await RenderingServer.frame_post_draw
	var img_b := get_viewport().get_texture().get_image()
	if img_b != null:
		img_b.save_png(OUT_27B)
		var last_b := GameState.last_move_learn_banners[GameState.last_move_learn_banners.size() - 1] if not GameState.last_move_learn_banners.is_empty() else ""
		print("[CAPTURE 27b] saved %s (%dx%d) toast='%s' pills=%d exp_lv=%d" % [
			OUT_27B, img_b.get_width(), img_b.get_height(), last_b,
			evo.get_stat_gain_pill_count(), int(exp_res.get("new_level", 0))
		])
	evo.queue_free()
	arena_a.queue_free()
	if is_instance_valid(GameState._move_banner_layer):
		GameState._move_banner_layer.queue_free()
		GameState._move_banner_layer = null
	await _tick(4)

	# ==========================================================================
	# 3. 27c_battle_hud_and_arena_fix.png — Wild Outdoor Battle (FINNYX, Soft Floor, 0 Flames, 0 Dup Callout)
	# ==========================================================================
	var p0 := GameState.create_creature("kindlony", 14)
	p0["moves"] = ["ember", "quick_attack", "flame_charge", "protect"]
	var p1 := GameState.create_creature("finnyx", 13)
	var p2 := GameState.create_creature("cycylo", 12)
	GameState.party = [p0, p1, p2]
	GameState.party_changed.emit()
	GameState.pending_battle_context = {
		"mode": "wild",
		"simulated": false,
		"zone_id": "route_1",
		"habitat_id": "route_1",
		"arena_theme": "meadow_clearing",
		"lighting_preset": "DAYLIGHT_MORNING",
		"show_spectators": false,
		"arena_mode": "natural",
		"species_id": "finnyx",
		"level": 15,
	}

	var arena_c := (load("res://scenes/arena_battle.tscn") as PackedScene).instantiate() as ArenaBattleScene
	arena_c.blackout_perform_scene_change = false
	arena_c.enable_stun_to_catch = false
	add_child(arena_c)
	await _tick(12)

	arena_c.pb_engine.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	arena_c.pb_engine.player_pos = Vector2(-3.2, 0.3)
	arena_c.pb_engine.enemy_pos = Vector2(3.2, -0.3)
	arena_c.player_battler.reset_move_cooldowns()
	arena_c._refresh_pb_control_buttons()
	arena_c.battle_hud.refresh_move_buttons()
	await _tick(10)

	var mv0: MoveVFXData = arena_c.player_battler.moves[0]
	arena_c.pb_engine.request_player_move(mv0, true)
	await _tick(14)

	await RenderingServer.frame_post_draw
	var img_c := get_viewport().get_texture().get_image()
	if img_c != null:
		img_c.save_png(OUT_27C)
		print("[CAPTURE 27c] saved %s (%dx%d) enemy_hdr='%s' fit=%s banner='%s' callout=%s floor=%s sand=%s flames=%d" % [
			OUT_27C, img_c.get_width(), img_c.get_height(),
			arena_c.get_drawn_header_name(false), str(arena_c.is_header_name_fitting(false)),
			str(arena_c._move_banners[0].get("text", "")), str(arena_c._trainer_callouts[0]),
			arena_c.hd2d_stage.active_floor_texture_path, str(arena_c.hd2d_stage.has_center_sand_patch),
			arena_c.hd2d_stage.bare_outdoor_flame_count
		])
	arena_c.queue_free()
	await _tick(2)
	get_tree().quit(0)
