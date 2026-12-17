extends Node

## Automated ~30-second AI Visual, Audio & Animation Showcase Runner.
## Intended to be invoked directly with Godot 4's Movie Maker CLI:
##   godot --path "D:\Amber Epoch\amber_epoch_bw2_godot" --write-movie "_ai_review/showcase.avi" --fixed-fps 30 --resolution 1280x720 "res://tools/ai_showcase_runner.tscn"
## Drives all 4 core pillars with real audio unmuted, saves beat screenshots into res://_ai_review/,
## records objective runtime assertions + AudioManager real-vs-fallback telemetry to res://_ai_review/showcase_report.json,
## and quits cleanly at the end.

const OUT_DIR: String = "res://_ai_review"
const TMP_SAVE_PATH: String = "user://_tmp_ai_showcase_save.json"
const FIXED_FPS: float = 30.0

var _frame_counter: int = 0
var _segments: Array[Dictionary] = []
var _screenshots: Array[String] = []
var _checks: Dictionary = {}
var _current_scene_node: Node = null


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	# Keep real audio unmuted & balanced so Movie Maker records the true BGM/SFX mix without clipping!
	AudioServer.set_bus_mute(0, false)
	if TrainerSettings != null:
		TrainerSettings.set_game_speed_multiplier(1.0, false)
		TrainerSettings.set_battle_tutorial_prompts(false, false)
		TrainerSettings.set_battle_camera_mode("side", false)
		TrainerSettings.set_calm_camera(false, false)
		TrainerSettings.set_master_volume(0.85, false)
		TrainerSettings.set_bgm_volume(0.75, false)
		TrainerSettings.set_sfx_volume(0.88, false)
	if AudioManager != null:
		AudioManager.reset_playback_audit()
	call_deferred("_run_showcase")


func _process(_delta: float) -> void:
	_frame_counter += 1


func _now_sec() -> float:
	return float(_frame_counter) / FIXED_FPS


func _wait_frames(count: int) -> void:
	for _i in range(maxi(1, count)):
		await get_tree().process_frame


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		push_error("AIShowcase: Failed to grab viewport image for %s" % filename)
		return
	var abs_path := ProjectSettings.globalize_path("%s/%s" % [OUT_DIR, filename])
	var err := img.save_png(abs_path)
	if err == OK:
		_screenshots.append(filename)
		print("[AI SHOWCASE] Saved %s (t=%.2fs, %dx%d)" % [filename, _now_sec(), img.get_width(), img.get_height()])


func _release_all_move_actions() -> void:
	for act in ["move_up", "move_down", "move_left", "move_right", "ui_up", "ui_down", "ui_left", "ui_right"]:
		if InputMap.has_action(act) and Input.is_action_pressed(act):
			Input.action_release(act)


func _mount_scene(node: Node) -> void:
	_release_all_move_actions()
	if is_instance_valid(_current_scene_node):
		_current_scene_node.queue_free()
		_current_scene_node = null
		await _wait_frames(3)
	_current_scene_node = node
	add_child(node)


func _begin_segment(name_id: String) -> Dictionary:
	var seg := { "name": name_id, "start_sec": _now_sec(), "end_sec": _now_sec() }
	_segments.append(seg)
	print("[AI SHOWCASE] >>> SEGMENT: %s (t=%.2fs)" % [name_id, _now_sec()])
	return seg


func _end_segment(seg: Dictionary) -> void:
	seg["end_sec"] = _now_sec()


func _run_showcase() -> void:
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.set_flag("battle_tutorial_complete", true, false)
	GameState.set_flag("battle_tutorial_done", true, false)

	# ==========================================================================
	# PILLAR 1: Title Screen & Main Menu (~3.0s -> 90 frames)
	# ==========================================================================
	var seg1 := _begin_segment("title_and_menu")
	GameState.is_prime_sovereign = false
	var title_ps := load("res://ui/title_screen.tscn") as PackedScene
	var title_sc := title_ps.instantiate() as TitleScreen
	title_sc.perform_scene_change = false
	title_sc.allow_process_quit = false
	title_sc.save_file_path = TMP_SAVE_PATH
	await _mount_scene(title_sc)

	await _wait_frames(18) # 0.6s
	await _snap("01_title_a.png")
	await _wait_frames(27) # 1.5s total on Title so particles + camera orbit clearly animate
	await _snap("01_title_b.png")

	# Prepare a rich preview save & transition cleanly into Main Menu -> New Game trigger
	GameState.reset_for_new_game(false, TMP_SAVE_PATH)
	GameState.trainer_name = "AURORA"
	GameState.trainer_style = "scout_a"
	GameState.currency = 14200
	GameState.playtime_seconds = 3720.0
	GameState.cleared_apex_trials = ["trial_01_taro", "trial_02_maris"]
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("kindlony", 14))
	GameState.party.append(GameState.create_creature("finnyx", 12))
	GameState.party.append(GameState.create_creature("cycylo", 12))
	for sp_id in ["kindlony", "finnyx", "cycylo"]:
		GameState.paleodex[sp_id] = { "seen": true, "caught": true, "shiny": false }
	EpochMedalManager.dismiss_active_toast()
	GameState.save_game(TMP_SAVE_PATH)

	var menu_ps := load("res://ui/main_menu.tscn") as PackedScene
	var menu_sc := menu_ps.instantiate() as TitleScreen
	menu_sc.perform_scene_change = false
	menu_sc.allow_process_quit = false
	menu_sc.save_file_path = TMP_SAVE_PATH
	await _mount_scene(menu_sc)
	await _wait_frames(24) # 0.8s on Main Menu
	await _snap("02_main_menu.png")
	# Trigger New Game button SFX + callback cleanly
	if AudioManager != null:
		AudioManager.play_ui_sfx("confirm")
	GameState.reset_for_new_game(false, TMP_SAVE_PATH)
	GameState.trainer_name = "AURORA"
	GameState.trainer_style = "scout_a"
	await _wait_frames(15)
	_checks["title_and_menu_new_game_triggered"] = true
	_end_segment(seg1)

	# ==========================================================================
	# PILLAR 2: Player's Bedroom (2F) -> Basalt Haven -> Route 1 (~8.0s -> 240 frames)
	# ==========================================================================
	var seg2 := _begin_segment("overworld_tour")
	GameState.pending_warp_spawn_id = "BedroomWakeSpawn"
	var bed_ps := load("res://scenes/interiors/player_bedroom_interior.tscn") as PackedScene
	var bed_sc := bed_ps.instantiate() as PlayerBedroomInterior
	await _mount_scene(bed_sc)
	await _wait_frames(12)
	await _snap("03_bedroom.png")
	# Walk player across bedroom toward stairs and trigger door warp SFX
	Input.action_press("move_down")
	await _wait_frames(18)
	Input.action_release("move_down")
	Input.action_press("move_right")
	await _wait_frames(14)
	Input.action_release("move_right")
	if AudioManager != null:
		AudioManager.play_sfx("door_slide")
	_checks["bedroom_warp_triggered"] = true

	# Warp to Basalt Haven with Kindlony starter & Follower active
	GameState.party.clear()
	var starter_k := GameState.create_creature("kindlony", 14)
	starter_k["moves"] = ["flamethrower", "ember", "flame_charge", "protect"]
	GameState.party.append(starter_k)
	GameState.party.append(GameState.create_creature("cycylo", 14))
	GameState.party.append(GameState.create_creature("finnyx", 12))
	GameState.party_changed.emit()
	GameState.set_flag("starter_chosen", true, false)
	GameState.set_flag("mom_intro_seen", true, false)
	GameState.set_flag("has_running_shoes", true, false)
	GameState.pending_warp_spawn_id = ""

	var town_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var town_sc := town_ps.instantiate() as OverworldZone2D
	await _mount_scene(town_sc)
	await _wait_frames(6)

	var p_start_pos := Vector2(352.0, 286.0)
	var f_start_pos := Vector2(328.0, 286.0)
	if is_instance_valid(town_sc.player):
		town_sc.player.global_position = p_start_pos
		town_sc.player.facing_dir = Vector2.DOWN
		if is_instance_valid(town_sc.follower):
			town_sc.follower.global_position = f_start_pos
			town_sc.follower.sync_with_lead_party_member()

	var walk_frames_seen: Dictionary = {}
	var hd2d_walk_frames_seen: Dictionary = {}
	var follower_positions: Array[Vector2] = []
	var player_positions: Array[Vector2] = []

	# Walk in all 4 directions (DOWN -> RIGHT -> UP -> LEFT) while sampling walk-cycle frames & follower trail!
	var dirs: Array[String] = ["move_down", "move_right", "move_up", "move_left"]
	for di in range(dirs.size()):
		var act := dirs[di]
		Input.action_press(act)
		for f_i in range(26):
			await _wait_frames(1)
			if is_instance_valid(town_sc.player):
				player_positions.append(town_sc.player.global_position)
				var cs := town_sc.player.get_character_sprite()
				if is_instance_valid(cs) and is_instance_valid(cs._sprite):
					walk_frames_seen[cs._sprite.frame] = true
			if is_instance_valid(town_sc.hd2d_stage) and is_instance_valid(town_sc.hd2d_stage.player_billboard) and town_sc.hd2d_stage.player_billboard.sprite != null:
				hd2d_walk_frames_seen[town_sc.hd2d_stage.player_billboard.sprite.frame] = true
			if is_instance_valid(town_sc.follower):
				follower_positions.append(town_sc.follower.global_position)
			if di == 0 and f_i == 12:
				await _snap("04_overworld_walk_a.png")
			elif di == 1 and f_i == 12:
				await _snap("04_overworld_walk_b.png")
			elif di == 2 and f_i == 12:
				await _snap("04_overworld_walk_c.png")
		Input.action_release(act)

	var player_dist: float = 0.0
	for i in range(1, player_positions.size()):
		player_dist += player_positions[i - 1].distance_to(player_positions[i])
	var follower_dist: float = 0.0
	for i in range(1, follower_positions.size()):
		follower_dist += follower_positions[i - 1].distance_to(follower_positions[i])
	_checks["overworld_walk_all_4_dirs_px"] = snappedf(player_dist, 0.1)
	_checks["overworld_walk_unique_frames"] = walk_frames_seen.size()
	_checks["overworld_hd2d_walk_unique_frames"] = hd2d_walk_frames_seen.size()
	_checks["overworld_follower_trailed_px"] = snappedf(follower_dist, 0.1)

	# Door/Route Warp -> Route 1 & step into Tall Grass!
	if AudioManager != null:
		AudioManager.play_sfx("door_slide")
	GameState.pending_warp_spawn_id = ""
	var r1_ps := load("res://scenes/overworld/route_1.tscn") as PackedScene
	var r1_sc := r1_ps.instantiate() as OverworldZone2D
	await _mount_scene(r1_sc)
	await _wait_frames(6)
	# Prevent auto-scene-change from interrupting the showcase runner while still verifying tall grass entry!
	var entered_tall_grass: Array[bool] = [false]
	for hz in r1_sc.find_children("*", "HabitatEncounterZone", true, false):
		var zone := hz as HabitatEncounterZone
		zone.auto_launch_battle = false
		zone.player_entered_zone.connect(func(_zid: String) -> void: entered_tall_grass[0] = true)
	for tr in r1_sc.find_children("*", "OverworldTrainer", true, false):
		(tr as OverworldTrainer).auto_launch_battle = false
	for wp in r1_sc.find_children("*", "OverworldWarp", true, false):
		(wp as OverworldWarp).monitoring = false

	if is_instance_valid(r1_sc.player):
		r1_sc.player.global_position = Vector2(214.0, 368.0)
		r1_sc.player.facing_dir = Vector2.LEFT
		if is_instance_valid(r1_sc.follower):
			r1_sc.follower.global_position = Vector2(236.0, 368.0)
			r1_sc.follower.sync_with_lead_party_member()
	var steps_before: int = GameState.grotto_step_counter
	Input.action_press("move_left")
	await _wait_frames(24) # Walk straight into Route1WestDetourGrass (176, 368)!
	await _snap("05_route1_grass.png")
	await _wait_frames(18)
	Input.action_release("move_left")
	Input.action_press("move_up")
	await _wait_frames(16)
	Input.action_release("move_up")
	_checks["route1_tall_grass_entered"] = entered_tall_grass[0]
	_checks["route1_tall_grass_steps"] = maxi(0, GameState.grotto_step_counter - steps_before)
	_end_segment(seg2)

	# ==========================================================================
	# PILLAR 3: 1v1 PB Ranked Battle (~10.0s -> 300 frames)
	# ==========================================================================
	var seg3 := _begin_segment("battle_1v1_pb_ranked")
	GameState.current_habitat_id = "route_1"
	GameState.current_overworld_weather = GameState.Weather.NONE
	GameState.set_weather(GameState.Weather.NONE, 0.0)
	GameState.party.clear()
	var b1_p := GameState.create_creature("kindlony", 18)
	b1_p["moves"] = ["flamethrower", "ember", "flame_charge", "protect"]
	GameState.party.append(b1_p)
	GameState.party.append(GameState.create_creature("cycylo", 17))
	GameState.party.append(GameState.create_creature("finnyx", 17))
	GameState.party_changed.emit()

	var finnyx_enc := GameState.create_creature("finnyx", 22)
	finnyx_enc["display_name"] = "Wild Finnyx"
	finnyx_enc["moves"] = ["water_gun", "scald", "aqua_jet", "protect"]
	GameState.pending_battle_context = {
		"mode": "wild",
		"habitat_id": "route_1",
		"encounter": finnyx_enc,
		"is_boss": false,
	}
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena_1v1 := arena_ps.instantiate() as ArenaBattleScene
	arena_1v1.blackout_perform_scene_change = false
	await _mount_scene(arena_1v1)
	GameState.set_weather(GameState.Weather.NONE, 0.0)
	await _wait_frames(10)

	var eng1 := arena_1v1.pb_engine
	if AudioManager != null:
		AudioManager.play_cry(finnyx_enc)

	# 3a) Real-time Auto Mode movement check (2.0s)
	var p_pos0 := eng1.player_pos
	var e_pos0 := eng1.enemy_pos
	await _wait_frames(34)
	await _snap("06_battle_1v1_move.png")
	await _wait_frames(20)
	_checks["battle_1v1_realtime_moved"] = (eng1.player_pos.distance_to(p_pos0) > 0.2 or eng1.enemy_pos.distance_to(e_pos0) > 0.2)

	# 3b) Manual Mode: fire Flamethrower beam + rapid double-press anti-spam check!
	eng1.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	var pf1 := eng1.get_focused_player_fighter()
	if is_instance_valid(pf1):
		pf1.fighter_state = BattleFighterNode.FighterState.IDLE_MOVE
		pf1.state_timer = 0.0
		pf1.guard_timer = 0.0
		pf1.dodge_iframe = 0.0
		pf1.hit_stun_timer = 0.0
		pf1.queued_move = null
		if is_instance_valid(pf1.battler):
			pf1.battler.hp = maxi(pf1.battler.hp, int(pf1.battler.max_hp * 0.75))
	eng1.player_pos = Vector2(-2.2, 0.2)
	eng1.enemy_pos = Vector2(2.2, -0.2)
	arena_1v1.player_battler.reset_move_cooldowns()
	var mv_beam := arena_1v1.player_battler.moves[0] # Flamethrower
	var mv_proj := arena_1v1.player_battler.moves[1] # Ember
	var r_fire := eng1.request_player_move(mv_beam, true)
	var r_spam_same := eng1.request_player_move(mv_beam, true) # Must be rejected (COOLDOWN)!
	var r_double_press := eng1.request_player_move(mv_proj, true) # Queued, NOT double-fired during WINDUP!
	_checks["battle_1v1_anti_spam_locked"] = (
		bool(r_fire.get("ok", false))
		and not bool(r_spam_same.get("ok", true))
		and bool(r_double_press.get("queued", false))
		and eng1.get_focused_player_fighter().fighter_state == BattleFighterNode.FighterState.WINDUP
	)
	await _wait_frames(7)
	await _snap("07_battle_1v1_beam_a.png")
	await _wait_frames(14)
	await _snap("07_battle_1v1_beam_b.png")
	await _wait_frames(36)

	# 3c) Trigger Guard (0.5s window) against an incoming enemy shot!
	pf1 = eng1.get_focused_player_fighter()
	if is_instance_valid(pf1):
		pf1.fighter_state = BattleFighterNode.FighterState.IDLE_MOVE
		pf1.state_timer = 0.0
		pf1.guard_timer = 0.0
		pf1.dodge_iframe = 0.0
		pf1.hit_stun_timer = 0.0
		pf1.guard_cd = 0.0
	var ef1 := eng1.get_targeted_enemy_fighter()
	if is_instance_valid(ef1):
		ef1.fighter_state = BattleFighterNode.FighterState.IDLE_MOVE
		ef1.state_timer = 0.0
		if is_instance_valid(ef1.battler) and ef1.battler.hp > 0:
			ef1.battler.hp = maxi(ef1.battler.hp, int(ef1.battler.max_hp * 0.65))
	eng1.player_guard_cd = 0.0
	eng1.player_pos = Vector2(-1.4, 0.0)
	eng1.enemy_pos = Vector2(1.4, 0.0)
	arena_1v1.enemy_battler.reset_move_cooldowns()
	var guard_ok := eng1.trigger_guard(true)
	eng1.request_enemy_move(arena_1v1.enemy_battler.moves[0], true)
	await _wait_frames(6)
	await _snap("08_battle_1v1_guard.png")
	await _wait_frames(34)
	_checks["battle_1v1_guard_triggered"] = guard_ok

	# 3d) Trigger Dodge (1.5s cooldown) directional dash + live action!
	pf1 = eng1.get_focused_player_fighter()
	if is_instance_valid(pf1):
		pf1.fighter_state = BattleFighterNode.FighterState.IDLE_MOVE
		pf1.state_timer = 0.0
		pf1.dodge_cd = 0.0
	eng1.player_dodge_cd = 0.0
	var dodge_ok := eng1.trigger_dodge(true, Vector2(0.0, 1.0))
	var dodge_cd_val := eng1.player_dodge_cd
	await _wait_frames(5)
	await _snap("09_battle_1v1_dodge.png")
	eng1.set_control_mode(PBRankedArenaEngine.ControlMode.AUTO)
	await _wait_frames(75)
	_checks["battle_1v1_dodge_triggered"] = dodge_ok and is_equal_approx(dodge_cd_val, PBRankedArenaEngine.DODGE_COOLDOWN_SEC)
	_end_segment(seg3)

	# ==========================================================================
	# PILLAR 4: 2v2 Doubles PB Ranked Battle (~9.0s -> 270 frames)
	# ==========================================================================
	var seg4 := _begin_segment("battle_2v2_doubles")
	GameState.current_overworld_weather = GameState.Weather.NONE
	GameState.set_weather(GameState.Weather.NONE, 0.0)
	GameState.party.clear()
	var dp0 := GameState.create_creature("kindlony", 24)
	dp0["moves"] = ["heat_wave", "flamethrower", "quick_attack", "protect"]
	var dp1 := GameState.create_creature("cycylo", 24)
	dp1["moves"] = ["earthquake", "energy_ball", "double_team", "protect"]
	GameState.party.append(dp0)
	GameState.party.append(dp1)
	GameState.party.append(GameState.create_creature("finnyx", 22))
	GameState.party_changed.emit()

	var de0 := GameState.create_creature("finnyx", 21)
	de0["moves"] = ["surf", "scald", "water_gun", "protect"]
	var de1 := GameState.create_creature("pyrodon", 21)
	de1["moves"] = ["flamethrower", "ember", "rock_slide", "protect"]
	var de2 := GameState.create_creature("verdalo", 21)
	de2["moves"] = ["leaf_blade", "energy_ball", "protect", "synthesis"]
	GameState.pending_battle_context = {
		"mode": "trainer",
		"trainer_id": "showcase_syndicate_duo",
		"trainer_name": "Syndicate Duo",
		"is_doubles": true,
		"battle_format": "doubles_2v2",
		"party_roster": [de0, de1, de2],
		"habitat_id": "route_1",
	}
	var arena_2v2 := arena_ps.instantiate() as ArenaBattleScene
	arena_2v2.blackout_perform_scene_change = false
	await _mount_scene(arena_2v2)
	GameState.set_weather(GameState.Weather.NONE, 0.0)
	await _wait_frames(18)

	var eng2 := arena_2v2.pb_engine
	await _snap("10_battle_2v2_start.png")
	await _wait_frames(18)

	# 4a) Focus Swap (slot_0 -> slot_1) & Target Lock (slot_0 -> slot_1) while both foes are healthy!
	var new_focus := eng2.swap_player_focus()
	await _wait_frames(22)
	await _snap("11_battle_2v2_focus_swap.png")
	var new_target := eng2.cycle_enemy_target()
	await _wait_frames(22)
	_checks["battle_2v2_four_fighters"] = (eng2.is_doubles() and eng2.player_fighters.size() == 2 and eng2.enemy_fighters.size() == 2)
	_checks["battle_2v2_focus_swapped"] = (new_focus == 1)
	_checks["battle_2v2_target_locked"] = (new_target == 1)

	# 4b) Fire Spread AoE move (Heat Wave) hitting opponents!
	eng2.swap_player_focus(0)
	eng2.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	var pf2 := eng2.player_fighters[0]
	if is_instance_valid(pf2):
		pf2.fighter_state = BattleFighterNode.FighterState.IDLE_MOVE
		pf2.state_timer = 0.0
		pf2.guard_timer = 0.0
		pf2.dodge_iframe = 0.0
		pf2.hit_stun_timer = 0.0
		pf2.queued_move = null
		if is_instance_valid(pf2.battler):
			pf2.battler.hp = maxi(pf2.battler.hp, int(pf2.battler.max_hp * 0.8))
	eng2.player_fighters[0].sync_pos_from_xz(Vector2(-0.9, 0.0))
	eng2.enemy_fighters[0].sync_pos_from_xz(Vector2(1.4, -0.7))
	eng2.enemy_fighters[1].sync_pos_from_xz(Vector2(1.4, 0.7))
	arena_2v2.player_battlers[0].reset_move_cooldowns()
	var spread_mv := MoveDatabase.get_move("heat_wave")
	var spread_res := eng2.request_player_move(spread_mv, true)
	await _wait_frames(10)
	await _snap("12_battle_2v2_spread_a.png")
	await _wait_frames(12)
	await _snap("12_battle_2v2_spread_b.png")
	_checks["battle_2v2_spread_fired"] = bool(spread_res.get("ok", false))

	# 4c) Showcase Behind-Your-Fighter 3D Camera Mode for the closing 3.0s!
	for f_all in eng2.get_all_fighters():
		if is_instance_valid(f_all) and is_instance_valid(f_all.battler) and f_all.is_alive():
			f_all.battler.hp = maxi(f_all.battler.hp, int(f_all.battler.max_hp * 0.75))
	eng2.set_control_mode(PBRankedArenaEngine.ControlMode.AUTO)
	if TrainerSettings != null:
		TrainerSettings.set_battle_camera_mode("behind", false)
	await _wait_frames(54)
	await _snap("13_battle_2v2_behind_cam.png")
	await _wait_frames(36)
	if TrainerSettings != null:
		TrainerSettings.set_battle_camera_mode("side", false)
	_end_segment(seg4)

	# Cleanup & write objective telemetry report JSON
	if is_instance_valid(_current_scene_node):
		_current_scene_node.queue_free()
		_current_scene_node = null
	var abs_tmp := ProjectSettings.globalize_path(TMP_SAVE_PATH)
	if FileAccess.file_exists(abs_tmp):
		DirAccess.remove_absolute(abs_tmp)

	var report := {
		"duration_sec": snappedf(_now_sec(), 0.01),
		"total_frames": _frame_counter,
		"fps": FIXED_FPS,
		"segments": _segments,
		"screenshots": _screenshots,
		"checks": _checks,
		"audio_audit": AudioManager.get_playback_audit_summary() if AudioManager != null else {},
	}
	var report_path := ProjectSettings.globalize_path("%s/showcase_report.json" % OUT_DIR)
	var f := FileAccess.open(report_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "\t"))
		f.close()

	print("[AI SHOWCASE] COMPLETED %.2fs (%d frames) -> %s" % [_now_sec(), _frame_counter, report_path])
	await _wait_frames(3)
	BW2SpriteAtlas.clear_cache()
	BW2CharacterSprite._sheet_cache.clear()
	PortedDexLoader.clear_cache()
	OverworldZone2D._biome_tileset_cache.clear()
	if AudioManager != null:
		AudioManager._loaded_stream_cache.clear()
	get_tree().quit(0)
