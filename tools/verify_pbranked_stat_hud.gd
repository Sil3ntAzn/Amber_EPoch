extends Node

const SCRATCH_DIR := "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/scratch/"

var _passed: int = 0
var _failed: int = 0
var _capture_gpu: bool = false


func _ready() -> void:
	_capture_gpu = DisplayServer.get_name() != "headless"
	call_deferred("_run")


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		push_error("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _pump(frames: int = 8) -> void:
	for _i in range(frames):
		await get_tree().process_frame


func _save_shot(filename: String) -> void:
	if not _capture_gpu:
		return
	await _pump(6)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null and not img.is_empty():
		var full := SCRATCH_DIR + filename
		img.save_png(full)
		print("[CAPTURE] Saved %s (%dx%d)" % [full, img.get_width(), img.get_height()])


func _run() -> void:
	if AudioManager != null:
		AudioServer.set_bus_mute(0, true)

	var sc := load("res://scenes/arena_battle.tscn") as PackedScene
	_check(sc != null, "arena_battle.tscn loads cleanly")
	if sc == null:
		_finish()
		return

	# =========================================================================
	# 1. 1v1 Multi-Stat Changes (Stages + Crit + Paradox + Timed Debuff + Clear)
	# =========================================================================
	var p0 := GameState.create_creature("kindlony", 50)
	p0["moves"] = ["swords_dance", "flame_charge", "flamethrower", "protect"]
	var p1 := GameState.create_creature("finnyx", 50)
	var p2 := GameState.create_creature("cycylo", 50)
	GameState.party = [p0, p1, p2]
	GameState.party_changed.emit()
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.set_flag("battle_tutorial_completed", true)
	GameState.set_weather(GameState.Weather.NONE, 0.0)

	GameState.pending_battle_context = {
		"mode": "wild",
		"simulated": false,
		"habitat_id": "route_1",
		"zone_id": "route_1",
		"arena_theme": "meadow_clearing",
		"species_id": "pyrotitan",
		"level": 52,
		"match_duration_sec": 240.0,
	}

	var arena := sc.instantiate() as ArenaBattleScene
	arena.blackout_perform_scene_change = false
	arena.enable_stun_to_catch = false
	add_child(arena)
	await _pump(14)

	var eng := arena.pb_engine
	eng.battle_active = false
	var pf := eng.get_focused_player_fighter()
	var ef := eng.get_targeted_enemy_fighter()

	# Verify neutral state starts clean with zero pills & hidden overhead stat bars
	arena.player_battler.reset_stat_stages()
	arena.enemy_battler.reset_stat_stages()
	await _pump(6)
	_check(
		arena.get_last_drawn_stat_pills("player").is_empty() and arena.get_last_drawn_stat_pills("enemy").is_empty(),
		"1v1 neutral state renders 0 stat pills on both broadcast plates"
	)
	_check(
		is_instance_valid(pf) and is_instance_valid(pf.overhead_stat_bar) and not pf.overhead_stat_bar.visible,
		"1v1 neutral overhead stat bar stays cleanly hidden"
	)

	# Apply rich PB Ranked multi-stat changes on both Pokémon
	var sig_box := [false]
	arena.player_battler.stat_stages_changed.connect(func(_s: Dictionary) -> void: sig_box[0] = true)

	arena.player_battler.modify_stat_stage("atk", 4, false)
	arena.player_battler.modify_stat_stage("spd", 2, false)
	arena.player_battler.apply_focus_energy()
	arena.player_battler.protosynthesis_active = true
	arena.player_battler.protosynthesis_stat = "atk"

	arena.enemy_battler.modify_stat_stage("def", -2, false)
	arena.enemy_battler.modify_stat_stage("sp_atk", 1, false)
	arena.enemy_battler.modify_stat_stage("sp_def", -1, false)
	arena.enemy_battler.apply_timed_stat_debuff("spd", 0.75, 10.0, false)
	arena.enemy_battler.status = ArenaBattler.StatusCondition.BURN
	arena.enemy_battler.status_changed.emit(arena.enemy_battler.status)

	# Update overhead fighter rigs explicitly while battle is posed
	if is_instance_valid(pf):
		pf._update_overhead_hp_bar(0.016)
	if is_instance_valid(ef):
		ef._update_overhead_hp_bar(0.016)
	if is_instance_valid(arena._hud_plates_canvas):
		arena._hud_plates_canvas.queue_redraw()
	await _pump(6)

	var p_pills := arena.get_last_drawn_stat_pills("player")
	var e_pills := arena.get_last_drawn_stat_pills("enemy")
	_check(bool(sig_box[0]), "stat_stages_changed signal emits on stat modification")
	_check(
		p_pills.has("ATK +4") and p_pills.has("SPE +2") and p_pills.has("PRO ATK") and p_pills.has("CRIT +2"),
		"1v1 Player HUD renders all 4 stat chips (high boost + speed + Paradox + Crit)",
		"pills=%s" % str(p_pills)
	)
	_check(
		e_pills.has("DEF -2") and e_pills.has("SPA +1") and e_pills.has("SPD -1") and e_pills.has("SPE -25%"),
		"1v1 Enemy HUD renders all 4 stat chips (stages + timed debuff)",
		"pills=%s" % str(e_pills)
	)
	_check(
		is_instance_valid(arena._top_right_util_bar) and float(arena._top_right_util_bar.offset_top) >= arena._enemy_stat_strip_bottom_y,
		"Top-right utility bar clears active enemy stat strip with zero overlap",
		"util_top=%d strip_bottom=%.1f" % [int(arena._top_right_util_bar.offset_top), arena._enemy_stat_strip_bottom_y]
	)
	_check(
		is_instance_valid(pf) and pf.overhead_stat_bar.visible and is_instance_valid(ef) and ef.overhead_stat_bar.visible,
		"1v1 overhead stat chip bars appear cleanly above both fighters"
	)

	await _save_shot("pbranked_stat_hud_1v1.png")

	# =========================================================================
	# 2. Shell Smash + Omni-Boost 5+ Chip Wrapping & Haze Full Reset
	# =========================================================================
	for sk: String in ["atk", "def", "sp_atk", "sp_def", "spd"]:
		arena.enemy_battler.stat_stages[sk] = 1
	arena.enemy_battler.stat_stages_changed.emit(arena.enemy_battler.stat_stages.duplicate())
	await _pump(4)
	var omni_pills := arena.get_last_drawn_stat_pills("enemy")
	_check(
		omni_pills.size() >= 5 and omni_pills.has("ATK +1") and omni_pills.has("DEF +1") and omni_pills.has("SPA +1") and omni_pills.has("SPD +1") and omni_pills.has("SPE +1"),
		"5-stat Omni-Boost wraps cleanly with zero silent chip truncation",
		"pills=%s" % str(omni_pills)
	)

	# Full Haze / reset returns cleanly to neutral & restores utility bar position
	arena.player_battler.reset_stat_stages()
	arena.player_battler.reset_focus_energy()
	arena.enemy_battler.reset_stat_stages()
	if is_instance_valid(pf):
		pf._update_overhead_hp_bar(0.016)
	if is_instance_valid(ef):
		ef._update_overhead_hp_bar(0.016)
	await _pump(6)
	_check(
		arena.get_last_drawn_stat_pills("player").is_empty() and arena.get_last_drawn_stat_pills("enemy").is_empty() and not pf.overhead_stat_bar.visible and not ef.overhead_stat_bar.visible,
		"Haze / stat reset clears all broadcast pills and hides overhead stat bars cleanly"
	)
	_check(
		int(arena._top_right_util_bar.offset_top) == 29,
		"Top-right utility bar restores cleanly to y=29 after stat reset",
		"util_top=%d" % int(arena._top_right_util_bar.offset_top)
	)

	arena.queue_free()
	await _pump(4)

	# =========================================================================
	# 3. 2v2 Doubles — Independent Stat Strips on ALL 4 Pokémon
	# =========================================================================
	GameState.pending_battle_context = {
		"mode": "trainer",
		"battle_format": "doubles",
		"is_doubles": true,
		"simulated": false,
		"habitat_id": "route_1",
		"zone_id": "route_1",
		"arena_theme": "meadow_clearing",
		"trainer_name": "ACE DUO",
		"party_roster": [
			GameState.create_creature("pyrotitan", 50),
			GameState.create_creature("fulguiraptor", 50),
		],
		"match_duration_sec": 240.0,
	}

	var dbl := sc.instantiate() as ArenaBattleScene
	dbl.blackout_perform_scene_change = false
	dbl.enable_stun_to_catch = false
	add_child(dbl)
	await _pump(14)

	var deng := dbl.pb_engine
	deng.battle_active = false
	_check(deng.is_doubles() and deng.player_fighters.size() >= 2 and deng.enemy_fighters.size() >= 2, "2v2 Doubles arena spawned 4 active fighters")

	if deng.player_fighters.size() >= 2 and deng.enemy_fighters.size() >= 2:
		deng.player_fighters[0].battler.modify_stat_stage("atk", 2, false)
		deng.player_fighters[0].battler.modify_stat_stage("spd", 1, false)
		deng.player_fighters[1].battler.modify_stat_stage("def", 1, false)
		deng.player_fighters[1].battler.modify_stat_stage("sp_atk", 2, false)
		deng.enemy_fighters[0].battler.modify_stat_stage("atk", -1, false)
		deng.enemy_fighters[0].battler.modify_stat_stage("def", -2, false)
		deng.enemy_fighters[1].battler.modify_stat_stage("sp_def", -1, false)
		deng.enemy_fighters[1].battler.modify_stat_stage("spd", 2, false)
		for f in deng.get_all_fighters():
			if is_instance_valid(f):
				f._update_overhead_hp_bar(0.016)
		await _pump(6)

		var dp0 := dbl.get_last_drawn_stat_pills("doubles_player_0")
		var dp1 := dbl.get_last_drawn_stat_pills("doubles_player_1")
		var de0 := dbl.get_last_drawn_stat_pills("doubles_enemy_0")
		var de1 := dbl.get_last_drawn_stat_pills("doubles_enemy_1")
		_check(
			dp0.has("ATK+2") and dp0.has("SPE+1") and dp1.has("DEF+1") and dp1.has("SPA+2"),
			"2v2 Player Slot 0 & Slot 1 render independent stat-change strips",
			"p0=%s p1=%s" % [str(dp0), str(dp1)]
		)
		_check(
			de0.has("ATK-1") and de0.has("DEF-2") and de1.has("SPD-1") and de1.has("SPE+2"),
			"2v2 Enemy Slot 0 & Slot 1 render independent stat-change strips",
			"e0=%s e1=%s" % [str(de0), str(de1)]
		)
		var all_oh_vis := true
		for f in deng.get_all_fighters():
			if not (is_instance_valid(f) and is_instance_valid(f.overhead_stat_bar) and f.overhead_stat_bar.visible):
				all_oh_vis = false
		_check(all_oh_vis, "All 4 fighters in 2v2 Doubles show live overhead stat chip bars")
		_check(
			is_instance_valid(dbl._top_right_util_bar) and float(dbl._top_right_util_bar.offset_top) >= dbl._enemy_stat_strip_bottom_y,
			"2v2 top-right utility bar cleanly clears both stacked enemy stat strips",
			"util_top=%d strip_bottom=%.1f" % [int(dbl._top_right_util_bar.offset_top), dbl._enemy_stat_strip_bottom_y]
		)
		await _save_shot("pbranked_stat_hud_2v2.png")

	dbl.queue_free()
	await _pump(4)
	_finish()


func _finish() -> void:
	print("PB RANKED STAT HUD SUMMARY: %d passed | %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
