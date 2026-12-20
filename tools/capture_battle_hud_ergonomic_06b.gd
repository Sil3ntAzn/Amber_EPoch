extends Node

## Visual Verification Capture: 06b_hd2d_battle_hud_ergonomic.png
## Captures a live 1v1 wild battle in MANUAL mode showcasing:
## - Ergonomic bottom-center 4-Move + Utility command dock (zero corner sprawl)
## - Crisp 1-4 hotkey badges & unclipped move names (Ember, Quick Attack, Flame Charge, Protect)
## - Compact [MAN], [SWAP], [ORB], [RUN] pills tucked right beside the move dock
## - Zero universal GUARD button

const OUT_PATH_MANUAL: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/06b_hd2d_battle_hud_ergonomic.png"
const OUT_PATH_AUTO: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/06b_hd2d_battle_hud_auto_collapsed.png"
const OUT_PATH_WILD_POLISH: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/28_wild_outdoor_battle_polished.png"


func _ready() -> void:
	call_deferred("_run_capture")


func _tick(n: int = 2) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_capture() -> void:
	if GameState != null:
		GameState.story_flags["battle_tutorial_complete"] = true
		GameState.story_flags["battle_tutorial_completed"] = true
		GameState.world_time_hours = 11.0
		GameState.bag["amber_orb"] = 10
		var p0 := GameState.create_creature("kindlony", 14)
		p0["moves"] = ["ember", "quick_attack", "flame_charge", "protect"]
		var p1 := GameState.create_creature("finnyx", 13)
		var p2 := GameState.create_creature("cycylo", 12)
		GameState.party = [p0, p1, p2]
		GameState.party_changed.emit()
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
			"species_id": "finnyx",
			"level": 15,
		}
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(11.0, true)
	if TrainerSettings != null:
		TrainerSettings.battle_tutorial_prompts = false
		TrainerSettings.start_in_manual = true
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)

	var ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := ps.instantiate() as ArenaBattleScene
	arena.blackout_perform_scene_change = false
	arena.enable_stun_to_catch = false
	add_child(arena)
	await _tick(12)

	# Force crisp MANUAL framing with active combat positions and move in reach
	arena.pb_engine.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	arena.pb_engine.player_pos = Vector2(-3.2, 0.3)
	arena.pb_engine.enemy_pos = Vector2(3.2, -0.3)
	arena.player_battler.reset_move_cooldowns()
	arena._refresh_pb_control_buttons()
	arena.battle_hud.refresh_move_buttons()
	await _tick(10)

	# Fire Ember to show live combat action + active cooldown sweep on slot 1 while slots 2-4 stay crisp!
	var mv0: MoveVFXData = arena.player_battler.moves[0]
	arena.pb_engine.request_player_move(mv0, true)
	await _tick(16)

	var dock := arena.battle_hud.get_bottom_command_dock()
	var rect := dock.get_global_rect() if is_instance_valid(dock) else Rect2()
	print("CAPTURE_MANUAL_DOCK rect=%s center_x=%.1f" % [str(rect), rect.position.x + rect.size.x * 0.5])

	await RenderingServer.frame_post_draw
	var img_man := get_viewport().get_texture().get_image()
	if img_man != null:
		img_man.save_png(OUT_PATH_MANUAL)
		img_man.save_png(OUT_PATH_WILD_POLISH)
		print("SAVED_MANUAL_CAPTURE: %s (%dx%d) enemy_hdr='%s' fit=%s banner='%s' callout=%s floor=%s sand=%s flames=%d" % [
			OUT_PATH_WILD_POLISH, img_man.get_width(), img_man.get_height(),
			arena.get_drawn_header_name(false), str(arena.is_header_name_fitting(false)),
			str(arena._move_banners[0].get("text", "")), str(arena._trainer_callouts[0]),
			arena.hd2d_stage.active_floor_texture_path, str(arena.hd2d_stage.has_center_sand_patch),
			arena.hd2d_stage.bare_outdoor_flame_count
		])

	# Also capture lightweight centered AUTO collapse state to inspect both layouts!
	arena.pb_engine.set_control_mode(PBRankedArenaEngine.ControlMode.AUTO)
	arena._refresh_pb_control_buttons()
	await _tick(14)
	var auto_rect := dock.get_global_rect() if is_instance_valid(dock) else Rect2()
	print("CAPTURE_AUTO_DOCK rect=%s center_x=%.1f" % [str(auto_rect), auto_rect.position.x + auto_rect.size.x * 0.5])
	await RenderingServer.frame_post_draw
	var img_auto := get_viewport().get_texture().get_image()
	if img_auto != null:
		img_auto.save_png(OUT_PATH_AUTO)
		print("SAVED_AUTO_CAPTURE: %s (%dx%d)" % [OUT_PATH_AUTO, img_auto.get_width(), img_auto.get_height()])

	get_tree().quit(0)
