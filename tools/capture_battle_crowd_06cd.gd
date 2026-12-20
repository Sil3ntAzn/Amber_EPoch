extends Node

## GPU Visual Verification Capture: Battle Arena Context Gating & Pixel-Art NPC Spectators
## Saves:
##  - D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/06c_battle_natural_no_crowd.png
##  - D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/06d_battle_gym_pixel_crowd.png

const OUT_06C := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/06c_battle_natural_no_crowd.png"
const OUT_06D := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/06d_battle_gym_pixel_crowd.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_captures")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_captures() -> void:
	var win := get_window()
	if win != null:
		win.size = Vector2i(1152, 720)
	await _wait_frames(3)

	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(14.5, true)
	if TrainerSettings != null:
		TrainerSettings.set_calm_camera(false, false)
		TrainerSettings.battle_tutorial_prompts = false

	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_b"
	GameState.catch_combo_species = ""
	GameState.catch_combo_count = 0
	GameState.set_flag("battle_tutorial_complete", true, false)
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag(GameState.StoryFlags.DEFEATED_VEX_R1, true, false)
	var p1 := GameState.create_starter_instance("kindlony", 12)
	p1["moves"] = ["ember", "scratch", "growl", "quick_attack"]
	var p2 := GameState.create_starter_instance("finnyx", 11)
	GameState.party = [p1, p2]
	GameState.party_changed.emit()

	# ==========================================================================
	# 06c: Natural Clearing Rival Battle (ZERO Bleachers, ZERO Spectators!)
	# ==========================================================================
	GameState.pending_battle_context = {
		"mode": "trainer",
		"trainer_id": "rival_vex_route1",
		"trainer_name": "Rival Vex",
		"is_rival_battle": true,
		"zone_id": "route_1",
		"habitat_id": "cycad_trail",
		"party_roster": [GameState.create_creature("cycylo", 12)],
		"no_story_side_effects": true,
	}
	var nat_arena := ArenaBattleScene.new()
	nat_arena.name = "CaptureNaturalBattle06c"
	add_child(nat_arena)
	await _wait_frames(8)

	if is_instance_valid(nat_arena.pb_engine):
		nat_arena.pb_engine.control_mode = PBRankedArenaEngine.ControlMode.MANUAL
		nat_arena._refresh_pb_control_buttons()
		var pf := nat_arena.pb_engine.get_focused_player_fighter()
		var ef := nat_arena.pb_engine.get_targeted_enemy_fighter()
		if is_instance_valid(pf):
			pf.sync_pos_from_xz(Vector2(-5.2, 0.8))
		if is_instance_valid(ef):
			ef.sync_pos_from_xz(Vector2(5.2, -0.4))
	await _wait_frames(38)

	var stg_c := nat_arena.hd2d_stage
	print("[CAPTURE 06c] show_spectators=%s mode=%s spec_cnt=%d bleachers=%s wild_bg=%s" % [
		str(stg_c.show_spectators),
		stg_c.arena_mode,
		stg_c.get_spectator_count(),
		str(stg_c._arena_root.get_node_or_null("TieredStadiumBleachers") != null),
		str(stg_c._arena_root.get_node_or_null("WildNaturalBackdrop") != null),
	])
	var img_c := get_viewport().get_texture().get_image()
	img_c.save_png(OUT_06C)
	print("[CAPTURE 06c] Saved %s (%dx%d)" % [OUT_06C, img_c.get_width(), img_c.get_height()])

	nat_arena.queue_free()
	await _wait_frames(8)

	# ==========================================================================
	# 06d: Official Apex Trial / Gym Stadium Battle (Authentic Pixel-Art NPC Crowd!)
	# ==========================================================================
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(16.8, true)
	GameState.pending_battle_context = {
		"mode": "trainer",
		"trainer_id": "warden_taro_trial_01",
		"trainer_name": "Warden Taro",
		"is_apex_trial": true,
		"trial_id": "trial_01_sparkcrag",
		"zone_id": "sparkcrag_city",
		"habitat_id": "triassic_stadium",
		"arena_theme": "triassic_stadium",
		"lighting_preset": "AFTERNOON_GOLDEN",
		"party_roster": [GameState.create_creature("tricerock", 16), GameState.create_creature("ankylith", 15)],
		"no_story_side_effects": true,
	}
	var gym_arena := ArenaBattleScene.new()
	gym_arena.name = "CaptureGymBattle06d"
	add_child(gym_arena)
	await _wait_frames(8)

	if is_instance_valid(gym_arena.pb_engine):
		gym_arena.pb_engine.control_mode = PBRankedArenaEngine.ControlMode.MANUAL
		gym_arena._refresh_pb_control_buttons()
		var pf2 := gym_arena.pb_engine.get_focused_player_fighter()
		var ef2 := gym_arena.pb_engine.get_targeted_enemy_fighter()
		if is_instance_valid(pf2):
			pf2.sync_pos_from_xz(Vector2(-6.0, 1.2))
		if is_instance_valid(ef2):
			ef2.sync_pos_from_xz(Vector2(6.0, 0.2))
	await _wait_frames(28)

	# Trigger a live synchronized stadium cheer wave so we see the chibi pixel-art crowd cheering!
	var stg_d := gym_arena.hd2d_stage
	if is_instance_valid(stg_d):
		stg_d.trigger_crowd_cheer(1.15, "super_effective")
	await _wait_frames(14)

	print("[CAPTURE 06d] show_spectators=%s mode=%s npcs=%d partners=%d bleachers=%s cheering=%s" % [
		str(stg_d.show_spectators),
		stg_d.arena_mode,
		stg_d.spectator_manager.get_npc_spectator_count() if is_instance_valid(stg_d.spectator_manager) else 0,
		stg_d.spectator_manager.get_partner_creature_count() if is_instance_valid(stg_d.spectator_manager) else 0,
		str(stg_d._arena_root.get_node_or_null("TieredStadiumBleachers") != null),
		str(stg_d.spectator_manager.is_cheering() if is_instance_valid(stg_d.spectator_manager) else false),
	])
	var img_d := get_viewport().get_texture().get_image()
	img_d.save_png(OUT_06D)
	print("[CAPTURE 06d] Saved %s (%dx%d)" % [OUT_06D, img_d.get_width(), img_d.get_height()])

	gym_arena.queue_free()
	await _wait_frames(4)
	get_tree().quit(0)
