extends Node

## Automated 6-screenshot HD-2D & PB Ranked Visual Check capture tool.
## Captures crisp 1152x720 HD-2D PNGs (full HD 3D shadows/bloom/DoF + 3x pixel-exact 2D UI)
## into res://_visual_check/:
##   00_hd2d_title.png, 00b_main_menu.png, 01_hd2d_bedroom.png,
##   02_hd2d_basalt_haven.png, 03_hd2d_route_1.png, 04_pb_ranked_battle.png

const OUT_DIR: String = "res://_visual_check"
const TMP_SAVE_PATH: String = "user://_tmp_visual_check_save.json"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	AudioServer.set_bus_mute(0, true)
	call_deferred("_run_captures")


func _wait_frames(count: int = 8) -> void:
	for _i in range(count):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw


func _wait_sec(sec: float) -> void:
	var t := get_tree().create_timer(sec)
	await t.timeout
	await _wait_frames(4)


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		push_error("VisualCheck: Failed to grab viewport image for %s" % filename)
		return
	var abs_path := ProjectSettings.globalize_path("%s/%s" % [OUT_DIR, filename])
	var err := img.save_png(abs_path)
	if err != OK:
		push_error("VisualCheck: save_png failed (%d) for %s" % [err, abs_path])
	else:
		print("[VISUAL CHECK] Captured %s (%dx%d)" % [abs_path, img.get_width(), img.get_height()])


func _run_captures() -> void:
	# ------------------------------------------------------------------
	# 1) 00_hd2d_title.png — Live 3D HD-2D Title Screen
	# ------------------------------------------------------------------
	GameState.is_prime_sovereign = false
	var title_ps := load("res://ui/title_screen.tscn") as PackedScene
	var title_sc := title_ps.instantiate() as TitleScreen
	title_sc.perform_scene_change = false
	title_sc.allow_process_quit = false
	title_sc.save_file_path = TMP_SAVE_PATH
	add_child(title_sc)
	await _wait_sec(1.8)
	await _snap("00_hd2d_title.png")
	title_sc.queue_free()
	await _wait_frames(6)

	# ------------------------------------------------------------------
	# 2) 00b_main_menu.png — Modernized BW2 Main Menu over DoF-blurred HD-2D Stage
	# ------------------------------------------------------------------
	GameState.reset_for_new_game(false, TMP_SAVE_PATH)
	GameState.trainer_name = "AURORA"
	GameState.trainer_style = "scout_a"
	GameState.currency = 18500
	GameState.playtime_seconds = 4240.0
	GameState.cleared_apex_trials = ["trial_01_taro", "trial_02_maris", "trial_03_ignis"]
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("kindlony", 14))
	GameState.party.append(GameState.create_creature("finnyx", 12))
	GameState.party.append(GameState.create_creature("cycylo", 12))
	GameState.party.append(GameState.create_creature("calderex", 15))
	GameState.current_zone_id = "basalt_haven"
	GameState.save_game(TMP_SAVE_PATH)

	var menu_ps := load("res://ui/main_menu.tscn") as PackedScene
	var menu_sc := menu_ps.instantiate() as TitleScreen
	menu_sc.perform_scene_change = false
	menu_sc.allow_process_quit = false
	menu_sc.save_file_path = TMP_SAVE_PATH
	add_child(menu_sc)
	await _wait_sec(0.9)
	await _snap("00b_main_menu.png")
	menu_sc.queue_free()
	await _wait_frames(6)
	var abs_tmp := ProjectSettings.globalize_path(TMP_SAVE_PATH)
	if FileAccess.file_exists(abs_tmp):
		DirAccess.remove_absolute(abs_tmp)

	# ------------------------------------------------------------------
	# 3) 01_hd2d_bedroom.png — Cozy 3D HD-2D Player Bedroom (2F)
	# ------------------------------------------------------------------
	GameState.reset_for_new_game(false, TMP_SAVE_PATH)
	GameState.trainer_name = "AURORA"
	GameState.trainer_style = "scout_a"
	GameState.pending_warp_spawn_id = "BedroomWakeSpawn"
	var bed_ps := load("res://scenes/interiors/player_bedroom_interior.tscn") as PackedScene
	var bed_sc := bed_ps.instantiate() as PlayerBedroomInterior
	add_child(bed_sc)
	await _wait_sec(0.8)
	await _snap("01_hd2d_bedroom.png")
	bed_sc.queue_free()
	await _wait_frames(6)

	# ------------------------------------------------------------------
	# 3b) 01b_hd2d_valencius_lab.png — Prof. Von Valencius's Paleo-Tech Lab (3 Starter Amber-Orbs!)
	# ------------------------------------------------------------------
	GameState.set_flag("starter_chosen", false, false)
	var lab_ps := load("res://overworld/valencius_lab_interior.tscn") as PackedScene
	var lab_sc := lab_ps.instantiate() as ValenciusLabInterior
	add_child(lab_sc)
	await _wait_sec(0.8)
	await _snap("01b_hd2d_valencius_lab.png")
	lab_sc.queue_free()
	await _wait_frames(6)

	# ------------------------------------------------------------------
	# 4) 02_hd2d_basalt_haven.png — 3D HD-2D Basalt Haven Frontier Town
	# ------------------------------------------------------------------
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("kindlony", 10))
	GameState.party_changed.emit()
	GameState.set_flag("starter_chosen", true, false)
	GameState.set_flag("mom_intro_seen", true, false)
	GameState.set_flag("has_running_shoes", true, false)
	GameState.pending_warp_spawn_id = ""
	var town_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var town_sc := town_ps.instantiate() as OverworldZone2D
	add_child(town_sc)
	await _wait_frames(6)
	if is_instance_valid(town_sc.player):
		town_sc.player.global_position = Vector2(352.0, 276.0)
		town_sc.player.facing_dir = Vector2.DOWN
		if is_instance_valid(town_sc.follower):
			town_sc.follower.global_position = Vector2(324.0, 280.0)
			town_sc.follower.sync_with_lead_party_member()
	await _wait_sec(0.8)
	await _snap("02_hd2d_basalt_haven.png")
	town_sc.queue_free()
	await _wait_frames(6)

	# ------------------------------------------------------------------
	# 5) 03_hd2d_route_1.png — 3D HD-2D Route 1 Cycad Trail
	# ------------------------------------------------------------------
	GameState.defeated_trainers.erase("trainer_r1_kian")
	GameState.defeated_trainers["trainer_r1_mira"] = true
	GameState.pending_warp_spawn_id = ""
	var r1_ps := load("res://scenes/overworld/route_1.tscn") as PackedScene
	var r1_sc := r1_ps.instantiate() as OverworldZone2D
	add_child(r1_sc)
	await _wait_frames(6)
	if is_instance_valid(r1_sc.player):
		r1_sc.player.global_position = Vector2(384.0, 344.0)
		r1_sc.player.facing_dir = Vector2.UP
		if is_instance_valid(r1_sc.follower):
			r1_sc.follower.global_position = Vector2(360.0, 362.0)
			r1_sc.follower.sync_with_lead_party_member()
	await _wait_sec(0.8)
	await _snap("03_hd2d_route_1.png")
	r1_sc.queue_free()
	await _wait_frames(6)

	# ------------------------------------------------------------------
	# 6) 04_pb_ranked_battle.png — True 3D HD-2D PB Ranked Real-Time Battle
	# ------------------------------------------------------------------
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.set_flag("battle_tutorial_complete", true, false)
	GameState.set_flag("battle_tutorial_done", true, false)
	TrainerSettings.battle_tutorial_prompts = false
	GameState.current_habitat_id = "route_1"
	GameState.party.clear()
	var k_mon := GameState.create_creature("kindlony", 14)
	k_mon["moves"] = ["ember", "flame_charge", "quick_attack", "protect"]
	GameState.party.append(k_mon)
	GameState.party.append(GameState.create_creature("finnyx", 12))
	GameState.party.append(GameState.create_creature("cycylo", 12))
	GameState.party_changed.emit()
	var finnyx_enc := GameState.create_creature("finnyx", 14)
	finnyx_enc["display_name"] = "Wild Finnyx"
	GameState.pending_battle_context = {
		"mode": "wild",
		"habitat_id": "route_1",
		"encounter": finnyx_enc,
		"is_boss": false,
	}
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena_sc := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena_sc)
	await _wait_frames(8)
	# Launch a live real-time projectile so the screenshot showcases active PB Ranked combat & cooldown sweep!
	if is_instance_valid(arena_sc.pb_engine) and not arena_sc.player_battler.moves.is_empty():
		arena_sc.pb_engine.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
		arena_sc.pb_engine.player_pos = Vector2(-2.1, 0.35)
		arena_sc.pb_engine.enemy_pos = Vector2(2.1, -0.25)
		arena_sc.pb_engine.request_player_move(arena_sc.player_battler.moves[0])
		arena_sc.pb_engine.step(0.12)
		arena_sc.pb_engine.step(0.12)
	await _wait_frames(4)
	await _snap("04_pb_ranked_battle.png")
	arena_sc.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 6b) 04b_pb_ranked_doubles.png — True 3D HD-2D PB Ranked 2v2 Doubles Battle
	# ------------------------------------------------------------------
	var dp0 := GameState.create_creature("kindlony", 18)
	dp0["moves"] = ["heat_wave", "flamethrower", "quick_attack", "protect"]
	var dp1 := GameState.create_creature("cycylo", 18)
	dp1["moves"] = ["leaf_blade", "energy_ball", "double_team", "protect"]
	GameState.party.clear()
	GameState.party.append(dp0)
	GameState.party.append(dp1)
	GameState.party.append(GameState.create_creature("finnyx", 16))
	GameState.party_changed.emit()
	var de0 := GameState.create_creature("finnyx", 18)
	var de1 := GameState.create_creature("pyrodon", 18)
	GameState.pending_battle_context = {
		"mode": "trainer",
		"trainer_id": "visual_syndicate_duo",
		"trainer_name": "Syndicate Duo",
		"is_doubles": true,
		"battle_format": "doubles_2v2",
		"party_roster": [de0, de1],
		"habitat_id": "route_1",
	}
	var dbl_sc := arena_ps.instantiate() as ArenaBattleScene
	add_child(dbl_sc)
	await _wait_frames(8)
	if is_instance_valid(dbl_sc.pb_engine) and dbl_sc.pb_engine.is_doubles():
		dbl_sc.pb_engine.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
		dbl_sc.pb_engine.request_player_move(dbl_sc.player_battler.moves[0])
		dbl_sc.pb_engine.step(0.16)
		dbl_sc.pb_engine.step(0.12)
	await _wait_frames(4)
	await _snap("04b_pb_ranked_doubles.png")
	dbl_sc.queue_free()
	await _wait_frames(4)

	print("[VISUAL CHECK] ALL 6 HD-2D & PB RANKED SCREENSHOTS CAPTURED SUCCESSFULLY.")
	BW2SpriteAtlas.clear_cache()
	PortedDexLoader.clear_cache()
	OverworldZone2D._biome_tileset_cache.clear()
	get_tree().quit(0)
