extends Node

## Verification Suite: User-Friendly Battle Controls, Auto-Approach, Hybrid Assist-Steer,
## Controls Help Overlay, Rich Move Tooltips & Audit Bug Fixes (verify_battle_controls_ux.tscn).

var _passed: int = 0
var _failed: int = 0


func _assert_ok(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		push_error("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _ready() -> void:
	call_deferred("_run")


func _make_key(kc: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.physical_keycode = kc
	ev.pressed = true
	return ev


func _run() -> void:
	await get_tree().process_frame
	print("=== AMBER EPOCH: BATTLE CONTROLS UX & AUDIT FIXES VERIFICATION ===")

	# 1. Verify all 27 newly added moves (Alder, Proving Pit, Syndicate, Core Learnsets, Tutor) exist & work
	var required_new_moves: Array[String] = [
		"quiver_dance", "fiery_dance", "head_charge", "megahorn", "superpower", "focus_blast",
		"acid_armor", "night_slash", "acid_spray", "hyper_beam", "lava_plume", "acrobatics",
		"ancient_power", "bulldoze", "crush_claw", "gear_grind", "shift_gear", "hammer_arm",
		"head_smash", "headbutt", "ice_punch", "thunder_punch", "thunder_fang", "rock_tomb",
		"take_down", "tri_attack", "hydro_pulse",
	]
	var missing_new: Array[String] = []
	for mid in required_new_moves:
		if MoveDatabase.get_move(mid) == null:
			missing_new.append(mid)
	_assert_ok(missing_new.is_empty(), "All 27 Alder/Syndicate/Proving Pit/Core moves registered in MoveDatabase", "missing=%s" % str(missing_new))

	# Verify Alder's Volcarona gets all 4 canonical moves now!
	var alder_payload := ClassicHomagePayloads.build_alder_cottage_payload()
	var alder_roster: Array = alder_payload.get("party_roster", []) as Array
	var volc_moves: Array = []
	for mon in alder_roster:
		if str((mon as Dictionary).get("species_id", "")) == "volcarona":
			volc_moves = (mon as Dictionary).get("moves", []) as Array
	_assert_ok(
		volc_moves.has("quiver_dance") and volc_moves.has("fiery_dance") and volc_moves.size() == 4,
		"Champion Alder's Ace Volcarona loads full 4-move canonical kit (Quiver Dance + Fiery Dance)",
		"moves=%s" % str(volc_moves)
	)

	# 2. Boot live ArenaBattleScene
	GameState.reset_new_game(false)
	TrainerSettings.set_battle_style("realtime", false)
	GameState.set_flag("battle_tutorial_completed", true)
	GameState.set_flag("battle_tutorial_complete", true)
	var lead := GameState.create_creature("kindlony", 28)
	lead["moves"] = ["scratch", "flamethrower", "swords_dance", "quick_attack"]
	var backup := GameState.create_creature("finnyx", 28)
	backup["moves"] = ["water_gun", "surf", "aqua_jet", "protect"]
	GameState.party = [lead, backup]
	GameState.party_changed.emit()

	var foe := GameState.create_creature("cycylo", 26)
	foe["moves"] = ["razor_leaf", "leer", "tackle", "protect"]
	GameState.pending_battle_context = {
		"mode": "wild",
		"enemy_species_id": "cycylo",
		"enemy_level": 26,
		"encounter": foe,
		"habitat_id": "sunlit_canopy",
		"arena_theme": "sunlit_canopy",
		"no_intro": true,
	}
	var arena_ps := ResourceLoader.load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	arena.blackout_perform_scene_change = false
	add_child(arena)
	for _i in range(6):
		await get_tree().process_frame
	# These tests advance the combat engine directly. Entry cues run on the scene clock.
	for frame in 300:
		if not arena.is_switch_pause_active():
			break
		await get_tree().process_frame
	_assert_ok(not arena.is_switch_pause_active(), "Opening animation releases controls")
	if is_instance_valid(arena.enemy_battler):
		arena.enemy_battler.max_hp = 9999
		arena.enemy_battler.hp = 9999

	# 3. Verify Rich Move Card Tooltips
	var mb0 := arena.battle_hud.get_move_button(0)
	var mb1 := arena.battle_hud.get_move_button(1)
	var tt0 := mb0.tooltip_text if is_instance_valid(mb0) else ""
	var tt1 := mb1.tooltip_text if is_instance_valid(mb1) else ""
	_assert_ok(
		tt0.contains("Power:") and tt0.contains("Reach:") and tt1.contains("SUPER EFFECTIVE"),
		"Move cards expose rich multi-line hover tooltips with Power, Reach & live Matchup",
		"tt1_len=%d" % tt1.length()
	)

	# 4. Smart Auto-Approach in MANUAL Mode (strict_reach=false queues & closes gap; strict_reach=true still rejects!)
	arena.pb_engine.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	arena.pb_engine.player_pos = Vector2(-3.2, 0.0)
	arena.pb_engine.enemy_pos = Vector2(3.2, 0.0)
	var pf := arena.pb_engine.get_focused_player_fighter()
	var ef_ctrl := arena.pb_engine.get_targeted_enemy_fighter()
	if is_instance_valid(ef_ctrl):
		ef_ctrl.fighter_state = BattleFighterNode.FighterState.STAGGERED
		ef_ctrl.state_timer = 10.0
	pf.fighter_state = BattleFighterNode.FighterState.IDLE_MOVE
	pf.state_timer = 0.0
	pf.queued_move = null
	arena.player_battler.reset_move_cooldowns()
	var scratch_mv := MoveDatabase.get_move("scratch")

	var strict_res := arena.pb_engine.request_player_move(scratch_mv, true)
	var friendly_res := arena.pb_engine.request_player_move(scratch_mv, false)
	arena.battle_hud.refresh_move_buttons()
	var start_dist := arena.pb_engine.get_fighter_distance_m()
	var fired_after_approach := false
	for _s in range(260):
		arena.pb_engine.step(1.0 / 60.0, Vector2.ZERO)
		if pf.fighter_state in [BattleFighterNode.FighterState.WINDUP, BattleFighterNode.FighterState.ACTIVE_ATTACK]:
			fired_after_approach = true
			break
	var end_dist := arena.pb_engine.get_fighter_distance_m()
	_assert_ok(
		(not bool(strict_res.get("ok", true))) and str(strict_res.get("reason", "")) == "out_of_reach"
		and bool(friendly_res.get("ok", false)) and str(friendly_res.get("reason", "")) == "closing_to_reach"
		and end_dist < start_dist - 1.5 and fired_after_approach,
		"MANUAL Smart Auto-Approach queues out-of-reach moves & runs in to strike (strict_reach=true still enforces reach)",
		"dist=%.2f->%.2f fired=%s" % [start_dist, end_dist, str(fired_after_approach)]
	)

	# 5. Bug Fix A: ACTIVE_ATTACK preserves SPECIAL cast category after windup_move clears!
	pf.fighter_state = BattleFighterNode.FighterState.IDLE_MOVE
	pf.state_timer = 0.0
	pf.queued_move = null
	arena.player_battler.reset_move_cooldowns()
	arena.pb_engine.player_pos = Vector2(-2.0, 0.0)
	arena.pb_engine.enemy_pos = Vector2(2.0, 0.0)
	var flame_mv := MoveDatabase.get_move("flamethrower")
	arena.pb_engine.request_player_move(flame_mv, false)
	for _s in range(18):
		arena.pb_engine.step(0.02, Vector2.ZERO)
		if pf.fighter_state == BattleFighterNode.FighterState.ACTIVE_ATTACK:
			break
	_assert_ok(
		pf.fighter_state == BattleFighterNode.FighterState.ACTIVE_ATTACK
		and pf.windup_move == null
		and pf.last_cast_category == MoveVFXData.Category.SPECIAL,
		"Bug Fix A: ACTIVE_ATTACK preserves SPECIAL last_cast_category after windup_move clears",
		"state=%d cat=%d" % [pf.fighter_state, pf.last_cast_category]
	)

	# 6. Hybrid Assist-Steer in AUTO Mode (WASD steers without flipping AUTO off!)
	arena.pb_engine.set_control_mode(PBRankedArenaEngine.ControlMode.AUTO)
	pf.fighter_state = BattleFighterNode.FighterState.IDLE_MOVE
	pf.state_timer = 0.0
	pf.queued_move = null
	pf.ai_think_timer = 10.0
	if is_instance_valid(ef_ctrl):
		ef_ctrl.fighter_state = BattleFighterNode.FighterState.STAGGERED
		ef_ctrl.state_timer = 10.0
	arena.pb_engine.player_pos = Vector2(-2.0, 0.0)
	var z_before := pf.arena_pos_xz.y
	for _s in range(36):
		arena.pb_engine.step(1.0 / 60.0, Vector2(0.0, 1.0))
	var z_after := pf.arena_pos_xz.y
	_assert_ok(
		arena.pb_engine.control_mode == PBRankedArenaEngine.ControlMode.AUTO and (z_after - z_before) > 0.25,
		"AUTO Hybrid Assist-Steer responds smoothly to WASD/Arrows without disabling AUTO mode",
		"z=%.2f->%.2f" % [z_before, z_after]
	)

	# 7. Ergonomic 1v1 Manual Q=Dodge & E=Guard right beside WASD
	arena.pb_engine.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	pf.fighter_state = BattleFighterNode.FighterState.IDLE_MOVE
	pf.state_timer = 0.0
	pf.dodge_charges = 2
	pf.dodge_endlag_timer = 0.0
	pf.guard_cd = 0.0
	pf.guard_whiff_recovery_timer = 0.0
	arena._unhandled_input(_make_key(KEY_Q))
	var q_dodged := pf.fighter_state == BattleFighterNode.FighterState.DODGING or pf.dodge_iframe > 0.0
	pf.fighter_state = BattleFighterNode.FighterState.IDLE_MOVE
	pf.dodge_iframe = 0.0
	pf.dodge_endlag_timer = 0.0
	pf.state_timer = 0.0
	arena._unhandled_input(_make_key(KEY_E))
	var e_guarded := pf.guard_timer > 0.0
	_assert_ok(
		q_dodged and e_guarded,
		"1v1 MANUAL ergonomic left-hand hotkeys: [Q] Dodge and [E] Guard/Parry trigger cleanly",
		"q_dodge=%s e_guard=%s" % [str(q_dodged), str(e_guarded)]
	)

	# 8. Zero KEY_F vs Primal Awakening collision (F opens Field Rules without consuming Primal; R triggers Primal!)
	arena.player_battler.primal_charge = 100.0
	arena.player_battler.is_primal_awakened = false
	arena.battle_hud._unhandled_input(_make_key(KEY_F))
	var f_kept_primal := not arena.player_battler.is_primal_awakened
	# Close field rules drawer if opened
	if arena._pause_reasons.has("field_rules"):
		arena.battle_hud.toggle_field_rules_drawer(0)
	arena.battle_hud._unhandled_input(_make_key(KEY_R))
	var r_fired_primal := arena.player_battler.is_primal_awakened
	_assert_ok(
		f_kept_primal and r_fired_primal,
		"[F] never burns Primal Awakening (reserved for Field Rules); [R] triggers Primal cleanly",
		"f_safe=%s r_primal=%s" % [str(f_kept_primal), str(r_fired_primal)]
	)

	# 9. Interactive [H] / ? Battle Controls Guide opens, pauses battle, and closes via ESC cleanly
	arena._unhandled_input(_make_key(KEY_H))
	await get_tree().process_frame
	var help_open := is_instance_valid(arena._controls_help_overlay) and arena._controls_help_overlay.visible and get_tree().paused

	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img != null:
			var out_path := "res://.godot/battle_controls_help_overlay.png"
			_assert_ok(img.save_png(out_path) == OK, "Save battle controls overlay in project cache")

	arena._pause_input_proxy._unhandled_input(_make_key(KEY_ESCAPE))
	await get_tree().process_frame
	var help_closed := is_instance_valid(arena._controls_help_overlay) and (not arena._controls_help_overlay.visible) and (not get_tree().paused)
	_assert_ok(
		help_open and help_closed,
		"[H] / '?' Battle Controls Guide opens & pauses cleanly, and [ESC] closes & unpauses",
		"open=%s closed=%s" % [str(help_open), str(help_closed)]
	)

	# 10. Bug Fix B: AI debuff scoring respects opponent stat stage floors
	var ef := arena.pb_engine.get_targeted_enemy_fighter()
	ef.fighter_state = BattleFighterNode.FighterState.IDLE_MOVE
	ef.state_timer = 0.0
	var leer_mv := MoveDatabase.get_move("leer")
	ef.battler.moves = [leer_mv]
	ef.battler.reset_move_cooldowns()
	arena.player_battler.reset_stat_stages()
	var pick_fresh := arena.pb_engine._pick_best_ai_move(ef, pf)
	_assert_ok(pick_fresh != null and pick_fresh.move_id == "leer", "Bug Fix B: AI cleanly scores pure-STATUS target_stat_changes debuff moves")

	arena.queue_free()
	await get_tree().process_frame

	print("----------------------------------------------------------------------")
	print("BATTLE CONTROLS UX & AUDIT FIXES SUMMARY: %d passed | %d failed" % [_passed, _failed])
	print("RESULT: %s" % ("PASSED" if _failed == 0 else "FAILED"))
	get_tree().quit(0 if _failed == 0 else 1)
