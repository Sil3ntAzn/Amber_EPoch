extends Node

const OUT_DIR := "res://_visual_check"
const SCRATCH_MIRROR := "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/scratch/21c_mirror_match_check.png"


func _mount_arena(ctx: Dictionary) -> ArenaBattleScene:
	GameState.pending_battle_context = ctx.duplicate(true)
	var packed := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := packed.instantiate() as ArenaBattleScene
	arena.blackout_perform_scene_change = false
	get_tree().root.add_child(arena)
	return arena


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	GameState.reset_for_new_game(false)
	GameState.trainer_style = "scout_a"
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.set_flag("battle_tutorial_completed", true)
	GameState.world_time_hours = 11.0
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(11.0, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)
	if TrainerSettings != null:
		TrainerSettings.set_start_in_manual(true, false)
		TrainerSettings.battle_tutorial_prompts = false

	# ==========================================================================
	# 1. 21a_battle_stadium_polished.png — Warden Taro Stadium vs. Tricerock (ROCK / STEEL)
	# ==========================================================================
	var lead: Dictionary = GameState.create_creature("kindlony", 12)
	lead["moves"] = ["ember", "quick_attack", "flame_charge", "protect"]
	var p2: Dictionary = GameState.create_creature("finnyx", 10)
	var p3: Dictionary = GameState.create_creature("cycylo", 10)
	GameState.party = [lead, p2, p3]

	var arena_1 := _mount_arena({
		"mode": "trainer",
		"trainer_id": "warden_taro",
		"trainer_name": "Warden Taro",
		"trial_id": "trial_01_taro",
		"zone_id": "sparkcrag_citadel",
		"habitat": "volcanic",
		"arena_theme": "triassic_stadium",
		"lighting_preset": "AFTERNOON_GOLDEN",
		"show_spectators": true,
		"arena_mode": "stadium",
		"overworld_weather": "clear",
		"party_roster": [
			GameState.create_creature("tricerock", 14),
			GameState.create_creature("trilobug", 13),
		],
	})
	for _i in range(28):
		await get_tree().process_frame
	if arena_1.pb_engine != null and arena_1.pb_engine.control_mode != PBRankedArenaEngine.ControlMode.MANUAL:
		arena_1.pb_engine.toggle_control_mode()
		for _j in range(6):
			await get_tree().process_frame

	var audit_1: Dictionary = arena_1.hd2d_stage.get_trainer_sprite_audit()
	var pills_p1: Array[String] = arena_1.get_drawn_type_pills(true)
	var pills_e1: Array[String] = arena_1.get_drawn_type_pills(false)
	print("[21a] Stadium Audit: floor=%s sand=%s dups=%s player=%s enemy=%s crowd_n=%d" % [
		arena_1.hd2d_stage.active_floor_texture_path,
		str(arena_1.hd2d_stage.has_center_sand_patch),
		str(audit_1.get("has_any_duplicate", true)),
		str(audit_1.get("player_role", "")),
		str(audit_1.get("enemy_role", "")),
		arena_1.hd2d_stage.get_spectator_count(),
	])
	print("[21a] Type Pills: player=%s enemy=%s" % [str(pills_p1), str(pills_e1)])
	if arena_1.battle_hud != null:
		for mi in range(4):
			var mb: Button = arena_1.battle_hud.get_move_button(mi)
			if is_instance_valid(mb):
				print("[21a] Move[%d]: '%s' fs=%d fits=%s eff='%s'" % [
					mi, mb.text, arena_1.battle_hud.get_move_button_font_size(mi),
					str(arena_1.battle_hud.is_move_label_fitting(mi)),
					arena_1.battle_hud.get_move_effectiveness_badge_text(mi),
				])

	await RenderingServer.frame_post_draw
	var img_1 := get_viewport().get_texture().get_image()
	img_1.save_png(ProjectSettings.globalize_path(OUT_DIR + "/21a_battle_stadium_polished.png"))
	print("[21a] Saved 21a_battle_stadium_polished.png")

	arena_1.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# ==========================================================================
	# 2. 21b_battle_outdoor_polished.png — Rival Vex Outdoor Arena (Meadow Clearing)
	# ==========================================================================
	var lead_2: Dictionary = GameState.create_creature("kindlony", 10)
	lead_2["moves"] = ["ember", "quick_attack", "scratch", "growl"]
	GameState.party = [lead_2, GameState.create_creature("finnyx", 9)]

	var arena_2 := _mount_arena({
		"mode": "trainer",
		"trainer_id": "rival_vex_r1",
		"trainer_name": "Rival Vex",
		"is_rival_battle": true,
		"zone_id": "route_1",
		"habitat": "forest",
		"arena_theme": "meadow_clearing",
		"lighting_preset": "DAYLIGHT_MORNING",
		"show_spectators": false,
		"arena_mode": "natural",
		"overworld_weather": "clear",
		"party_roster": [
			GameState.create_creature("cycylo", 10),
		],
	})
	for _i in range(28):
		await get_tree().process_frame
	if arena_2.pb_engine != null and arena_2.pb_engine.control_mode != PBRankedArenaEngine.ControlMode.MANUAL:
		arena_2.pb_engine.toggle_control_mode()
		for _j in range(6):
			await get_tree().process_frame

	var audit_2: Dictionary = arena_2.hd2d_stage.get_trainer_sprite_audit()
	print("[21b] Outdoor Audit: floor=%s sand=%s flames=%d dups=%s player=%s enemy=%s crowd_n=%d" % [
		arena_2.hd2d_stage.active_floor_texture_path,
		str(arena_2.hd2d_stage.has_center_sand_patch),
		arena_2.hd2d_stage.bare_outdoor_flame_count,
		str(audit_2.get("has_any_duplicate", true)),
		str(audit_2.get("player_role", "")),
		str(audit_2.get("enemy_role", "")),
		arena_2.hd2d_stage.get_spectator_count(),
	])
	await RenderingServer.frame_post_draw
	var img_2 := get_viewport().get_texture().get_image()
	img_2.save_png(ProjectSettings.globalize_path(OUT_DIR + "/21b_battle_outdoor_polished.png"))
	print("[21b] Saved 21b_battle_outdoor_polished.png")

	arena_2.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# ==========================================================================
	# 3. Scratch Mirror-Match Visual Sanity Check (Kindlony vs. Kindlony!)
	# ==========================================================================
	var arena_3 := _mount_arena({
		"mode": "trainer",
		"trainer_id": "rival_vex_mirror",
		"trainer_name": "Rival Vex",
		"is_rival_battle": true,
		"zone_id": "route_1",
		"habitat": "forest",
		"arena_theme": "meadow_clearing",
		"lighting_preset": "DAYLIGHT_MORNING",
		"show_spectators": false,
		"arena_mode": "natural",
		"overworld_weather": "clear",
		"party_roster": [
			GameState.create_creature("kindlony", 10),
		],
	})
	for _i in range(20):
		await get_tree().process_frame
	if arena_3.pb_engine != null and arena_3.pb_engine.control_mode != PBRankedArenaEngine.ControlMode.MANUAL:
		arena_3.pb_engine.toggle_control_mode()
		for _j in range(6):
			await get_tree().process_frame
	var ef0: BattleFighterNode = arena_3.pb_engine.enemy_fighters[0]
	print("[21c] Mirror Match Check: enemy_is_mirror=%s rim_visible=%s" % [
		str(ef0.is_mirror_match_enemy),
		str(is_instance_valid(ef0.mirror_rim_sprite) and ef0.mirror_rim_sprite.visible),
	])
	await RenderingServer.frame_post_draw
	var img_3 := get_viewport().get_texture().get_image()
	img_3.save_png(SCRATCH_MIRROR)
	print("[21c] Saved mirror check to scratch")

	arena_3.queue_free()
	get_tree().quit(0)
