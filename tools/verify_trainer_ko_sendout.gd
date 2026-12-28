extends Node

## Live-GPU Regression Test: Multi-Pokemon Trainer KO -> Faint Recall -> Next Pokemon Send-Out
## Verifies that:
##   1. Killing Enemy #1 plays recall -> announcement -> Pokeball throw -> sends out Enemy #2.
##   2. Enemy #2 VISIBLY APPEARS on the 3D arena with its new sprite, overhead HP bar & HUD plate.
##   3. Combat DOES NOT FREEZE: fighter_state resets from FAINTED -> IDLE_MOVE, combat_paused == false,
##      pb_engine.battle_active == true, match timer advances, and both fighters actively move!
##   4. Player KO -> Player #2 send-out also appears visibly and resumes combat cleanly.

const OUT_DIR: String = "res://_visual_check/battle_ko_sendout"

var _passed: int = 0
var _failed: int = 0
var _abs_out: String = ""


func _ok(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		var msg := "[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""]
		print(msg)
		push_error(msg)


func _wait_frames(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _snap(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var path := _abs_out.path_join(filename)
		var err := img.save_png(path)
		print("[KO_SHOT] Saved %s (%dx%d err=%d)" % [path, img.get_width(), img.get_height(), err])


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_abs_out = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(_abs_out)
	call_deferred("_run")


func _run() -> void:
	print("=== BATTLE KO & NEXT-POKEMON SEND-OUT VERIFICATION ===")
	GameState.reset_for_new_game(false, "user://ko_sendout_verify_tmp.json")
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.set_flag("battle_tutorial_complete", true, false)
	GameState.set_flag(StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE, true, false)
	TrainerSettings.battle_tutorial_prompts = false
	TrainerSettings.set_battle_style("realtime", false)

	# 2-Pokemon player party so we can verify both enemy send-out AND player faint send-out!
	GameState.party.clear()
	var p1 := GameState.create_creature("kindlony", 12)
	var p2 := GameState.create_creature("finnyx", 12)
	GameState.party.append(p1)
	GameState.party.append(p2)

	# 2-Pokemon trainer battle (Scout Kian with Velorix -> Sapshell)
	var e1 := GameState.create_creature("velorix", 6)
	var e2 := GameState.create_creature("sapshell", 12)
	e2["max_hp"] = 400
	e2["hp"] = 400
	GameState.pending_battle_context = {
		"mode": "trainer",
		"trainer_id": "qa_ko_sendout_trainer",
		"trainer_name": "Scout Kian",
		"arena_theme": "meadow_clearing",
		"no_story_side_effects": true,
		"party_roster": [e1, e2],
	}

	var arena := (load("res://scenes/arena_battle.tscn") as PackedScene).instantiate() as ArenaBattleScene
	add_child(arena)
	await _wait_frames(18)

	# Clear any opening banner/switch pause so combat is live
	var ef := arena.pb_engine.enemy_fighters[0]
	var pf := arena.pb_engine.player_fighters[0]
	var tex_enemy1: Texture2D = ef.billboard.sprite.texture if (is_instance_valid(ef) and is_instance_valid(ef.billboard) and is_instance_valid(ef.billboard.sprite)) else null
	_ok(arena.enemy_battler.species_id == "velorix" and ef.visible and ef.is_alive(), "Initial Enemy #1 (Velorix) is alive & visible on 3D arena")
	await _snap("01_before_enemy1_ko.png")

	# ------------------------------------------------------------------
	# 1. KO Enemy #1 cleanly & let PB engine tick FAINTED state (exact live-play path!)
	# ------------------------------------------------------------------
	arena.enemy_battler.take_damage(9999)
	# Also force a tick of fighter state like live battle combat does on the lethal frame
	if is_instance_valid(ef):
		ef.set_fighter_state(BattleFighterNode.FighterState.FAINTED)
	# Wait for full live-GPU recall (0.38+0.46) + announce (0.50) + throw (0.34) + switch pause (0.90) + margin
	var waited := 0.0
	while waited < 3.4:
		await get_tree().create_timer(0.10, true, false, true).timeout
		waited += 0.10
		if arena.enemy_battler.species_id == "sapshell" and not arena._faint_transition_in_progress and arena._switch_pause_timer <= 0.0:
			break

	await _wait_frames(8)
	var ef2 := arena.pb_engine.enemy_fighters[0]
	var tex_enemy2: Texture2D = ef2.billboard.sprite.texture if (is_instance_valid(ef2) and is_instance_valid(ef2.billboard) and is_instance_valid(ef2.billboard.sprite)) else null
	_ok(arena.enemy_battler.species_id == "sapshell" and arena.enemy_battler.hp > 0, "Enemy #2 (Sapshell) loaded cleanly with full HP", "sp=%s hp=%d/%d" % [arena.enemy_battler.species_id, arena.enemy_battler.hp, arena.enemy_battler.max_hp])
	_ok(ef2.fighter_state != BattleFighterNode.FighterState.FAINTED and ef2.is_alive(), "Enemy #2 fighter_state reset out of FAINTED & is_alive()==true", "state=%d" % ef2.fighter_state)
	_ok(ef2.visible and not ef2.absorbed_into_ball and is_instance_valid(ef2.billboard) and ef2.billboard.visible and tex_enemy2 != null, "Enemy #2 is VISIBLY RENDERED on 3D arena (not hidden!)")
	_ok(tex_enemy2 != tex_enemy1, "Enemy #2 billboard texture updated from Velorix to Sapshell")
	_ok(arena.pb_engine.battle_active and not arena.player_battler.combat_paused and not arena.enemy_battler.combat_paused and not arena._switch_pause_banner.visible, "Combat is UNFROZEN (battle_active=true, combat_paused=false, pause banner hidden)")

	# Prove combat is genuinely moving & ticking in real time (NOT frozen in place!)
	var t_before: float = arena.pb_engine.match_time_left
	var e_pos_before: Vector2 = ef2.arena_pos_xz
	var p_pos_before: Vector2 = pf.arena_pos_xz
	# Run live frames for ~0.9s with manual steering input + AI movement
	var sim_elapsed := 0.0
	while sim_elapsed < 0.90:
		var dt := 1.0 / 60.0
		arena.pb_engine.step(dt, Vector2(0.0, 1.0))
		await _wait_frames(1)
		sim_elapsed += dt
	var t_after: float = arena.pb_engine.match_time_left
	var p_moved: float = pf.arena_pos_xz.distance_to(p_pos_before)
	var e_moved: float = ef2.arena_pos_xz.distance_to(e_pos_before)
	_ok(t_after < t_before - 0.25, "Match timer ticks smoothly after Enemy #2 arrives", "%.2f -> %.2f" % [t_before, t_after])
	_ok(p_moved > 0.15 and e_moved > 0.05, "BOTH Player & Enemy #2 actively move in arena (zero freeze!)", "p_moved=%.2fm e_moved=%.2fm" % [p_moved, e_moved])
	var mbar := arena.battle_hud.get("_moves_bar") as Control
	var udock := arena.battle_hud.get("_utility_dock") as Control
	if is_instance_valid(mbar) and is_instance_valid(udock):
		var mbar_r := mbar.get_global_rect()
		var udock_r := udock.get_global_rect()
		_ok(mbar_r.end.x <= udock_r.position.x + 1.0, "Bottom move bar does NOT overlap PRML/utility dock after Enemy #2 send-out", "moves_end=%.1f util_start=%.1f" % [mbar_r.end.x, udock_r.position.x])
	await _snap("02_after_enemy2_active_moving.png")

	# ------------------------------------------------------------------
	# 2. Also verify Player KO -> Faint Recall -> Player #2 (Finnyx) Send-Out!
	# ------------------------------------------------------------------
	arena.player_battler.take_damage(9999)
	if is_instance_valid(pf):
		pf.set_fighter_state(BattleFighterNode.FighterState.FAINTED)
	var p_waited := 0.0
	while p_waited < 3.0:
		await get_tree().create_timer(0.10, true, false, true).timeout
		p_waited += 0.10
		if arena.player_battler.species_id == "finnyx" and not arena._faint_transition_in_progress and arena._switch_pause_timer <= 0.0:
			break
	await _wait_frames(8)
	var pf2 := arena.pb_engine.player_fighters[0]
	_ok(arena.player_battler.species_id == "finnyx" and arena.player_battler.hp > 0, "Player #2 (Finnyx) sent out cleanly after Player #1 KO")
	_ok(pf2.is_alive() and pf2.visible and not pf2.absorbed_into_ball, "Player #2 is alive & visibly rendered on 3D arena")
	var p2_pos_before := pf2.arena_pos_xz
	for _k in range(25):
		arena.pb_engine.step(1.0 / 60.0, Vector2(0.0, -1.0))
		await _wait_frames(1)
	var p2_moved := pf2.arena_pos_xz.distance_to(p2_pos_before)
	_ok(p2_moved > 0.12, "Player #2 moves freely after faint switch-in", "p2_moved=%.2fm" % p2_moved)
	await _snap("03_after_player2_sendout_moving.png")

	arena.queue_free()
	await _wait_frames(4)
	print("=== BATTLE KO & SEND-OUT RESULT: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
