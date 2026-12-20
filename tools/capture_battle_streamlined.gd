extends Node

## Captures crisp 1152x720 GPU verification screenshots of the overhauled Spacious PB Ranked
## Battle Arena, Dynamic BattleCamera, Combat Juice (Overhead HP bars, Outlined Damage + Angled
## SUPER EFFECTIVE! callout, Trainer Callout "Ember!", Angled EMBER! Move Banner, 15s Scorch Scar),
## and Broadcast HUD (Circular Portraits, HP %, Pokéballs, Stat-Stage Badges, AUTO collapse + MANUAL slim bar).

const OUT_AUTO := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/06_hd2d_battle_streamlined.png"
const OUT_MANUAL := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/06b_hd2d_battle_manual_slim.png"


func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1152, 720))
	await _run_capture()
	get_tree().quit(0)


func _wait_frames(n: int = 8) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_capture() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	if TrainerSettings != null:
		TrainerSettings.set_battle_tutorial_prompts(false, false)
		TrainerSettings.set_start_in_manual(false, false)
		TrainerSettings.set_auto_attacks_enabled(true, false)
		TrainerSettings.set_calm_camera(false, false)
		TrainerSettings.set_screen_shake_enabled(true, false)
	if GameState != null:
		GameState.set_flag("battle_tutorial_complete", true)
		GameState.set_flag("battle_tutorial_completed", true)
		var lead := GameState.create_creature("kindlony", 12)
		lead["moves"] = ["ember", "scratch", "growl", "quick_attack"]
		var ally2 := GameState.create_creature("finnyx", 11)
		var ally3 := GameState.create_creature("amberglow", 10)
		GameState.party = [lead, ally2, ally3]
		GameState.party_changed.emit()
		GameState.pending_battle_context = {
			"mode": "trainer",
			"trainer_id": "showcase_vex_stadium",
			"trainer_name": "Rival Vex",
			"habitat_id": "triassic_stadium",
			"arena_theme": "triassic_stadium",
			"lighting_preset": "AFTERNOON_GOLDEN",
			"overworld_weather": "clear",
			"party_roster": [
				GameState.create_creature("cycylo", 12),
				GameState.create_creature("resinmaw", 11),
			],
			"no_story_side_effects": true,
		}

	var arena := ArenaBattleScene.new()
	arena.name = "StreamlinedBattleShowcase"
	add_child(arena)
	await _wait_frames(18)

	var pbe := arena.pb_engine
	var stg := arena.hd2d_stage
	var pf := pbe.get_focused_player_fighter()
	var ef := pbe.get_targeted_enemy_fighter()

	# Position fighters in dynamic spacious clash with active stat stages & HP damage trails
	pf.sync_pos_from_xz(Vector2(-3.6, 0.55))
	ef.sync_pos_from_xz(Vector2(3.8, -0.45))
	pf.battler.hp = int(round(float(pf.battler.max_hp) * 0.84))
	arena._player_hp_trail = float(pf.battler.max_hp) * 0.96
	pf._oh_hp_trail = float(pf.battler.max_hp) * 0.96
	ef.battler.hp = int(round(float(ef.battler.max_hp) * 0.56))
	arena._enemy_hp_trail = float(ef.battler.max_hp) * 0.88
	ef._oh_hp_trail = float(ef.battler.max_hp) * 0.88
	pf.battler.modify_stat_stage("atk", 1)
	ef.battler.modify_stat_stage("def", -1)

	# Ensure AUTO mode collapsed bottom bar cleanly
	pbe.set_control_mode(PBRankedArenaEngine.ControlMode.AUTO)
	pbe.set_auto_attacks_enabled(true)
	if is_instance_valid(arena.battle_hud):
		arena.battle_hud.set_moves_collapsed(true, true)

	# Settle dynamic camera onto midpoint
	for _c in range(20):
		stg.battle_camera.update_tracking(0.05, pbe.get_all_fighters(), false, "side", false, pf, ef)
		pf.update_visuals(0.016, 1.2, true, false, ef.arena_pos_xz)
		ef.update_visuals(0.016, 1.2, false, true, pf.arena_pos_xz)

	# Trigger live mid-clash combat juice: clear intro toast, fire Ember banner + Trainer "Ember!" callout,
	# Scorch & Crack impact scars, bold 92! damage popup, angled SUPER EFFECTIVE! callout, and green +24 heal!
	arena._set_log("")
	var ember_mv := MoveDatabase.get_move("ember")
	arena._on_pb_move_launched(true, ember_mv, "projectile", pf.arena_pos_xz, Vector2.RIGHT)
	arena._on_pb_attack_landed(true, ember_mv, { "damage": 92, "crit": false, "effectiveness": 2.0 }, ef.arena_pos_xz, false)
	arena._spawn_floating_popup(pf.arena_pos_xz, "+24", Color(0.28, 0.98, 0.48), 10, 2.75, "heal")
	stg.stamp_battle_scar(ef.arena_pos_xz + Vector2(-0.5, 0.4), 1.35, Color(1.0, 0.42, 0.12), "scorch")
	stg.stamp_battle_scar(Vector2(-0.8, 1.2), 1.15, Color(0.55, 0.48, 0.42), "crack")

	# Advance banner/callout/popup timers by 0.18s so slide-in & pop-in are at peak crisp readability
	arena._move_banners[0]["life"] = float(arena._move_banners[0].get("max_life", 1.45)) - 0.18
	arena._trainer_callouts[0]["life"] = float(arena._trainer_callouts[0].get("max_life", 1.20)) - 0.18
	arena._speedline_timer = 0.14

	# Keep Match Timer live & visible while pausing AI movement for crisp mid-clash capture!
	pbe.match_time_left = 222.0
	if is_instance_valid(arena.battle_hud):
		arena.battle_hud._refresh_match_timer()
	arena.set_process(false)
	arena._hud_plates_canvas.queue_redraw()
	await _wait_frames(6)

	var img_auto := get_viewport().get_texture().get_image()
	img_auto.save_png(OUT_AUTO)
	print("[CAPTURE] Saved %s (%dx%d)" % [OUT_AUTO, img_auto.get_width(), img_auto.get_height()])

	# Also capture MANUAL mode showing the 40%-slimmer 4-move bottom deck with zero overlap!
	pbe.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	if is_instance_valid(arena.battle_hud):
		arena.battle_hud.set_moves_collapsed(false, true)
		arena.battle_hud.refresh_move_buttons()
	await _wait_frames(5)

	var img_man := get_viewport().get_texture().get_image()
	img_man.save_png(OUT_MANUAL)
	print("[CAPTURE] Saved %s (%dx%d)" % [OUT_MANUAL, img_man.get_width(), img_man.get_height()])
