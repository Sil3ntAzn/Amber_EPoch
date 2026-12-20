extends Node

## Verification & Visual Capture Harness for Task 75c:
## Battle Capture Celebration HUD Polish — Hide Bottom Move Bar on Catch Celebration.
## Verifies:
##  1. BootValidator (0 errors)
##  2. Failed throw cleanly restores bottom command/move bar (default position.y, modulate.a=1.0, visible=true, MOUSE_FILTER_STOP)
##  3. Successful catch triggers 0.2s QUAD EASE_OUT slide-out (+40px position.y) + fade-out (modulate.a -> 0.0) + visible=false + MOUSE_FILTER_IGNORE
##  4. Bar stays hidden after sequence finishes and cleanly resets at start of the next battle
##  5. Captures Gotcha! celebration beat -> _visual_check/75c_catch_celebration_clean_hud.png

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/75c_catch_celebration_clean_hud.png"
const BATTLE_SCENE_PATH := "res://scenes/arena_battle.tscn"

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, msg: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", msg)
	else:
		_failed += 1
		print("  [FAIL] ", msg, (" :: " + detail) if not detail.is_empty() else "")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _ready() -> void:
	await _wait_frames(2)

	# 1. BootValidator (0 errors)
	var rep := BootValidator.run_validation(true)
	var boot_errs: int = int(rep.get("error_count", 999))
	_check(boot_errs == 0, "BootValidator 0 errors (%d checks)" % int(rep.get("checks_run", 0)), "errors=%d" % boot_errs)

	if GameState.party.is_empty():
		GameState.party.append(GameState.create_creature("kindlony", 14))
	GameState.bag["poke_ball"] = max(20, int(GameState.bag.get("poke_ball", 0)))
	if WeatherManager != null and WeatherManager.has_method("set_weather"):
		WeatherManager.call("set_weather", "clear", true, false)

	# 2. Live Wild Battle: Failed throw restores bottom bar cleanly, then successful catch slides it out of frame!
	var battle_live := await _spawn_wild_battle("velorix", 10)
	if battle_live == null:
		_check(false, "Load ArenaBattleScene")
		get_tree().quit(1)
		return

	var hud: BattleHUD = battle_live.battle_hud
	var bar_center: CenterContainer = hud.get_bottom_command_center()
	var bar_dock: PanelContainer = hud.get_bottom_command_dock()
	var rest_y: float = bar_center.position.y

	_check(
		bar_center.visible and is_equal_approx(bar_center.modulate.a, 1.0)
		and is_equal_approx(bar_dock.modulate.a, 1.0)
		and bar_dock.mouse_filter == Control.MOUSE_FILTER_STOP,
		"Bottom command bar starts visible, full opacity & interactive (rest_y=%.1f)" % rest_y
	)

	# 2a. Failed throw (force_catch_outcome = -1) -> battle resumes & bar resets cleanly!
	battle_live.animate_capture_sequence = true
	battle_live.force_capture_sequence_ui = true
	battle_live.force_guaranteed_catch = false
	battle_live.force_critical_capture = false
	battle_live.force_catch_outcome = -1
	battle_live.throw_capture_orb("poke_ball")
	await _wait_frames(3)
	_check(
		bar_dock.mouse_filter == Control.MOUSE_FILTER_IGNORE and bar_center.visible,
		"During throw/shakes, bottom bar is non-interactive before outcome resolves"
	)
	await _wait_until_catch_done(battle_live, 12.0)
	await _wait_frames(4)
	_check(
		bar_center.visible
		and is_equal_approx(bar_center.modulate.a, 1.0)
		and absf(bar_center.position.y - rest_y) <= 0.5
		and is_equal_approx(bar_dock.modulate.a, 1.0)
		and bar_dock.mouse_filter == Control.MOUSE_FILTER_STOP,
		"Failed throw cleanly resets bottom bar to default position.y (%.1f), alpha=1.0, visible=true" % bar_center.position.y,
		"vis=%s a=%.2f y=%.1f vs %.1f dock_a=%.2f mf=%d" % [
			str(bar_center.visible), bar_center.modulate.a, bar_center.position.y, rest_y, bar_dock.modulate.a, bar_dock.mouse_filter
		]
	)

	# 2b. Successful throw (force_catch_outcome = 1) -> slides down +40px & fades to 0.0 over 0.2s on Gotcha!
	var gotcha_state := { "fired": false }
	var saw_mid_tween := false
	var post_tween_ok := false
	battle_live.force_catch_outcome = 1
	battle_live.throw_capture_orb("poke_ball")
	await _wait_frames(2)
	var active_seq: CaptureSequence = battle_live.active_capture_sequence
	_check(is_instance_valid(active_seq), "Live CaptureSequence mounted")
	if is_instance_valid(active_seq):
		active_seq.capture_succeeded.connect(func() -> void:
			gotcha_state["fired"] = true
		)
	# Wait until capture_succeeded fires (Gotcha! moment!)
	var elapsed := 0.0
	while not bool(gotcha_state["fired"]) and elapsed < 12.0:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	_check(bool(gotcha_state["fired"]), "CaptureSequence emitted capture_succeeded at Gotcha! beat")

	# Sample mid-tween (~0.07s) and post-tween (~0.26s)
	await get_tree().create_timer(0.07).timeout
	saw_mid_tween = (bar_center.position.y > rest_y + 2.0) and (bar_center.modulate.a < 0.96)
	_check(saw_mid_tween,
		"Bottom bar actively slides downward & fades out mid-tween (y=%.1f, a=%.2f)" % [bar_center.position.y, bar_center.modulate.a],
		"y=%.1f rest_y=%.1f a=%.2f" % [bar_center.position.y, rest_y, bar_center.modulate.a])

	await get_tree().create_timer(0.22).timeout
	post_tween_ok = (
		(not bar_center.visible)
		and bar_center.modulate.a <= 0.01
		and bar_center.position.y >= rest_y + 39.0
		and bar_dock.mouse_filter == Control.MOUSE_FILTER_IGNORE
	)
	_check(post_tween_ok,
		"After 0.2s tween, bottom bar is cleanly hidden (vis=false, a=0.0, y=%.1f = +%.1fpx)" % [bar_center.position.y, bar_center.position.y - rest_y],
		"vis=%s a=%.2f y=%.1f mf=%d" % [str(bar_center.visible), bar_center.modulate.a, bar_center.position.y, bar_dock.mouse_filter])

	# Wait for full sequence completion and verify bar does NOT flash back on!
	await _wait_until_catch_done(battle_live, 6.0)
	await _wait_frames(5)
	_check(not bar_center.visible and bar_center.modulate.a <= 0.01,
		"Bottom bar stays cleanly hidden after catch sequence finishes (no pop-back!)")

	battle_live.queue_free()
	await _wait_frames(4)

	# 3. Next Battle Reset + Clean Gotcha! Celebration Visual Capture (75c_catch_celebration_clean_hud.png)
	var battle_vis := await _spawn_wild_battle("velorix", 10)
	var hud_vis: BattleHUD = battle_vis.battle_hud
	var bar_vis: CenterContainer = hud_vis.get_bottom_command_center()
	var dock_vis: PanelContainer = hud_vis.get_bottom_command_dock()
	var vis_rest_y: float = bar_vis.position.y
	_check(
		bar_vis.visible and is_equal_approx(bar_vis.modulate.a, 1.0)
		and absf(bar_vis.offset_top - BattleHUD.BOTTOM_CENTER_BASE_OFFSET_TOP) <= 0.5
		and dock_vis.mouse_filter == Control.MOUSE_FILTER_STOP,
		"Next battle resets bottom bar cleanly to default position.y (%.1f), alpha=1.0, visible=true" % vis_rest_y
	)

	if is_instance_valid(battle_vis.pb_engine):
		battle_vis.pb_engine.battle_active = false
	hud_vis.set_capture_sequence_active(true)

	var impact_screen := Vector2(262.0, 126.0)
	if is_instance_valid(battle_vis.hd2d_stage) and is_instance_valid(battle_vis.pb_engine):
		var ef_tgt := battle_vis.pb_engine.get_targeted_enemy_fighter()
		if is_instance_valid(ef_tgt):
			impact_screen = battle_vis.hd2d_stage.project_fighter_screen_pos(ef_tgt.arena_pos_xz, 0.85)

	var showcase_seq := CaptureSequence.new()
	showcase_seq.name = "CaptureSequenceShowcase75c"
	showcase_seq.auto_start = false
	showcase_seq.configure("poke_ball", "velorix", true, 3, Vector2(74.0, 174.0), impact_screen, false, false, false)
	showcase_seq.creature_absorbed.connect(battle_vis._set_wild_target_absorbed_hidden.bind(true))
	showcase_seq.capture_succeeded.connect(func() -> void:
		hud_vis.hide_bottom_bar_for_catch_celebration(0.20)
	)
	battle_vis.add_child(showcase_seq)
	await _wait_frames(3)
	var ball_rest := impact_screen + Vector2(0.0, 18.0)
	showcase_seq.set_showcase_pose("lock_burst", ball_rest, "Gotcha! Velorix was caught!")

	# Wait 0.28s so both the 0.2s encounter banner fade and the 0.2s bottom bar slide-out complete cleanly!
	await get_tree().create_timer(0.28).timeout
	await _wait_frames(4)

	_check(not bar_vis.visible and bar_vis.modulate.a <= 0.01,
		"Showcase Gotcha! frame has bottom command bar completely hidden out of frame")
	_check((not is_instance_valid(battle_vis._toast_panel)) or (not battle_vis._toast_panel.visible),
		"Showcase Gotcha! frame has upper wild encounter banner cleanly faded out")

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(OUT_PATH)
	_check(err == OK, "Saved 75c_catch_celebration_clean_hud.png (%dx%d)" % [img.get_width(), img.get_height()])

	battle_vis.queue_free()
	await _wait_frames(2)

	var all_ok := (_failed == 0)
	print("[75C] SUMMARY: passed=%d failed=%d ALL_75C_OK=%s" % [_passed, _failed, str(all_ok).to_lower()])
	get_tree().quit(0 if all_ok else 1)


func _spawn_wild_battle(species_id: String, level: int) -> ArenaBattleScene:
	var ps := ResourceLoader.load(BATTLE_SCENE_PATH) as PackedScene
	if ps == null:
		return null
	GameState.pending_battle_context = {
		"mode": "wild",
		"arena_theme": "triassic_meadow",
		"enemy_species_id": species_id,
		"enemy_level": level,
		"enemy_name": "Wild " + species_id.capitalize(),
		"encounter": {
			"species_id": species_id,
			"level": level,
		},
	}
	var sc := ps.instantiate() as ArenaBattleScene
	add_child(sc)
	await _wait_frames(18)
	if is_instance_valid(sc.battle_hud) and sc.battle_hud.has_method("dismiss_tutorial_overlay"):
		sc.battle_hud.call("dismiss_tutorial_overlay")
	if sc.has_method("clear_all_battle_pauses"):
		sc.clear_all_battle_pauses()
	await _wait_frames(6)
	return sc


func _wait_until_catch_done(sc: ArenaBattleScene, timeout_sec: float) -> void:
	var elapsed := 0.0
	while elapsed < timeout_sec:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		if not is_instance_valid(sc.active_capture_sequence):
			return
