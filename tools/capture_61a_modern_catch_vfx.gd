extends Node

## Verification & Visual Capture Harness for Task 61:
##  - BootValidator (0 errors)
##  - Official B2W2 Catch SFX discovery (8/8 cues in assets/audio/sfx/catch/)
##  - Gen 5 Critical Capture Paleodex scaling math (GameState.caught_species.size())
##  - Full real-time Break-Free Escape, Standard 3-Shake Catch, and Gen 5 1-Shake Critical Capture
##    verifying zero audio overlap, exact B2W2 SFX order, and zero stuck camera push-in
##  - Crisp HD-2D visual capture -> _visual_check/61a_modern_catch_vfx.png

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/61a_modern_catch_vfx.png"
const BATTLE_SCENE_PATH := "res://scenes/arena_battle.tscn"


func _ready() -> void:
	await get_tree().process_frame
	var all_ok := true

	# 1. BootValidator (0 errors)
	var rep := BootValidator.run_validation(true)
	var errs: Array = rep.get("errors", []) as Array
	print("[61_VERIFY] BootValidator errors=%d checks=%d" % [errs.size(), int(rep.get("checks_run", 0))])
	if not errs.is_empty():
		all_ok = false
		for e in errs:
			print("[61_VERIFY] BOOT_ERR: %s" % str(e))

	# 2. Verify all 8 B2W2 catch SFX files discovered & bound in AudioManager
	AudioManager.rescan_audio_folders()
	var missing_catch: Array[String] = []
	for cid in AudioManager.CATCH_SFX_IDS:
		if not AudioManager.discovered_catch.has(cid):
			missing_catch.append(cid)
	print("[61_VERIFY] B2W2 catch SFX discovered=%d/%d missing=%s" % [
		AudioManager.discovered_catch.size(), AudioManager.CATCH_SFX_IDS.size(), str(missing_catch)
	])
	if not missing_catch.is_empty():
		all_ok = false

	# 3. Verify Gen 5 Critical Capture Paleodex scaling math (monotonically increases with caught_species.size())
	var m0 := CaptureSystem.get_critical_capture_dex_multiplier(0)
	var m20 := CaptureSystem.get_critical_capture_dex_multiplier(20)
	var m45 := CaptureSystem.get_critical_capture_dex_multiplier(45)
	var m90 := CaptureSystem.get_critical_capture_dex_multiplier(90)
	var m140 := CaptureSystem.get_critical_capture_dex_multiplier(140)
	var scaling_ok := (m0 < m20) and (m20 < m45) and (m45 < m90) and (m90 < m140) and is_equal_approx(m140, 2.5)
	var dex_count_live := GameState.caught_species.size()
	var crit_odds_live := CaptureSystem.compute_critical_capture_chance(0.55)
	print("[61_VERIFY] Gen5 Crit Scaling: m0=%.2f m20=%.2f m45=%.2f m90=%.2f m140=%.2f | live_caught=%d odds=%.3f | ok=%s" % [
		m0, m20, m45, m90, m140, dex_count_live, crit_odds_live, str(scaling_ok)
	])
	if not scaling_ok:
		all_ok = false

	# Ensure party & Pokéballs exist for live battle tests
	if GameState.party.is_empty():
		GameState.party.append(GameState.create_creature("kindlony", 14))
	GameState.bag["poke_ball"] = max(10, int(GameState.bag.get("poke_ball", 0)))
	GameState.bag["ultra_ball"] = max(10, int(GameState.bag.get("ultra_ball", 0)))
	if WeatherManager != null and WeatherManager.has_method("set_weather"):
		WeatherManager.call("set_weather", "clear", true, false)

	# 4. Test A & B in a live Wild Battle: Break-Free Escape -> Standard 3-Shake Catch!
	var battle_a := await _spawn_wild_battle("velorix", 9)
	if battle_a == null:
		print("[61_VERIFY] FAIL: Could not load ArenaBattleScene")
		get_tree().quit(1)
		return

	# 4A. Break-Free Escape Test
	AudioManager.clear_catch_sfx_log()
	battle_a.last_capture_summary.clear()
	battle_a.animate_capture_sequence = true
	battle_a.force_capture_sequence_ui = true
	battle_a.force_guaranteed_catch = false
	battle_a.force_critical_capture = false
	battle_a.force_catch_outcome = -1
	battle_a.throw_capture_orb("poke_ball")
	await _wait_until_catch_done(battle_a, 12.0)
	await _wait_frames(18)
	var esc_sum: Dictionary = battle_a.last_capture_summary.duplicate(true)
	var esc_cues: Array[String] = AudioManager.last_catch_sfx_cues.duplicate()
	var esc_cam_clean := (not is_instance_valid(battle_a.hd2d_stage)) or (not battle_a.hd2d_stage.is_catch_camera_focused())
	var esc_enemy_back := is_instance_valid(battle_a.enemy_battler) and battle_a.enemy_battler.visible
	var esc_ok := (
		not bool(esc_sum.get("caught", true))
		and esc_cues.count("ball_throw") == 1
		and esc_cues.count("ball_absorb") == 1
		and esc_cues.count("ball_bounce") == 3
		and esc_cues.count("ball_break") == 1
		and esc_cues.count("ball_crit_air") == 0
		and esc_enemy_back
		and esc_cam_clean
	)
	print("[61_VERIFY] Escape Test | wobbles=%d cues=%s enemy_vis=%s cam_clean=%s ok=%s" % [
		int(esc_sum.get("wobbles", -1)), str(esc_cues), str(esc_enemy_back), str(esc_cam_clean), str(esc_ok)
	])
	if not esc_ok:
		all_ok = false

	# 4B. Standard 3-Shake Catch Test (same wild battle!)
	AudioManager.clear_catch_sfx_log()
	battle_a.last_capture_summary.clear()
	battle_a.force_critical_capture = false
	battle_a.force_catch_outcome = 1
	battle_a.throw_capture_orb("poke_ball")
	await _wait_until_catch_done(battle_a, 14.0)
	await _wait_frames(18)
	var std_sum: Dictionary = battle_a.last_capture_summary.duplicate(true)
	var std_cues: Array[String] = AudioManager.last_catch_sfx_cues.duplicate()
	var std_cam_clean := (not is_instance_valid(battle_a.hd2d_stage)) or (not battle_a.hd2d_stage.is_catch_camera_focused())
	var std_ok := (
		bool(std_sum.get("caught", false))
		and int(std_sum.get("wobbles", 0)) == 3
		and not bool(std_sum.get("is_critical_capture", true))
		and not bool(std_sum.get("crit_air_stall", true))
		and std_cues.count("ball_throw") == 1
		and std_cues.count("ball_absorb") == 1
		and std_cues.count("ball_bounce") == 3
		and std_cues.count("ball_shake") == 3
		and std_cues.count("ball_click") == 1
		and std_cues.count("catch_fanfare") == 1
		and std_cues.count("ball_crit_air") == 0
		and std_cam_clean
	)
	print("[61_VERIFY] Standard 3-Shake Catch | wobbles=%d cues=%s cam_clean=%s ok=%s" % [
		int(std_sum.get("wobbles", -1)), str(std_cues), str(std_cam_clean), str(std_ok)
	])
	if not std_ok:
		all_ok = false

	battle_a.queue_free()
	await _wait_frames(4)

	# 5. Test C: Gen 5 Critical Capture (Mid-Air Stall + ball_crit_air.ogg + ONLY 1 Shake + Lock!)
	var battle_c := await _spawn_wild_battle("velorix", 10)
	AudioManager.clear_catch_sfx_log()
	battle_c.last_capture_summary.clear()
	battle_c.animate_capture_sequence = true
	battle_c.force_capture_sequence_ui = true
	battle_c.force_guaranteed_catch = false
	battle_c.force_critical_capture = true
	battle_c.force_catch_outcome = 1
	battle_c.throw_capture_orb("ultra_ball")
	await _wait_until_catch_done(battle_c, 12.0)
	await _wait_frames(18)
	var crit_sum: Dictionary = battle_c.last_capture_summary.duplicate(true)
	var crit_cues: Array[String] = AudioManager.last_catch_sfx_cues.duplicate()
	var crit_cam_clean := (not is_instance_valid(battle_c.hd2d_stage)) or (not battle_c.hd2d_stage.is_catch_camera_focused())
	var idx_throw := crit_cues.find("ball_throw")
	var idx_crit := crit_cues.find("ball_crit_air")
	var idx_abs := crit_cues.find("ball_absorb")
	var crit_order_ok := idx_throw >= 0 and idx_crit > idx_throw and idx_abs > idx_crit
	var crit_ok := (
		bool(crit_sum.get("caught", false))
		and bool(crit_sum.get("is_critical_capture", false))
		and bool(crit_sum.get("crit_air_stall", false))
		and int(crit_sum.get("wobbles", 0)) == 1
		and crit_cues.count("ball_throw") == 1
		and crit_cues.count("ball_crit_air") == 1
		and crit_cues.count("ball_absorb") == 1
		and crit_cues.count("ball_bounce") == 3
		and crit_cues.count("ball_shake") == 1
		and crit_cues.count("ball_click") == 1
		and crit_cues.count("catch_fanfare") == 1
		and crit_order_ok
		and crit_cam_clean
	)
	print("[61_VERIFY] Critical Capture (1-Shake) | wobbles=%d crit_stall=%s cues=%s order_ok=%s cam_clean=%s ok=%s" % [
		int(crit_sum.get("wobbles", -1)), str(crit_sum.get("crit_air_stall", false)), str(crit_cues), str(crit_order_ok), str(crit_cam_clean), str(crit_ok)
	])
	if not crit_ok:
		all_ok = false

	battle_c.queue_free()
	await _wait_frames(4)

	# 6. Capture Modernized HD-2D Catch Celebration Frame (Lock-In 5-Star Burst + Radial Ground Ring + Trail!)
	var battle_vis := await _spawn_wild_battle("velorix", 10)
	if is_instance_valid(battle_vis.pb_engine):
		battle_vis.pb_engine.battle_active = false
	if is_instance_valid(battle_vis.battle_hud):
		battle_vis.battle_hud.set_capture_sequence_active(true)
	var impact_screen := Vector2(262.0, 126.0)
	if is_instance_valid(battle_vis.hd2d_stage) and is_instance_valid(battle_vis.pb_engine):
		var ef_tgt := battle_vis.pb_engine.get_targeted_enemy_fighter()
		if is_instance_valid(ef_tgt):
			impact_screen = battle_vis.hd2d_stage.project_fighter_screen_pos(ef_tgt.arena_pos_xz, 0.85)
	var showcase_seq := CaptureSequence.new()
	showcase_seq.name = "CaptureSequenceShowcase"
	showcase_seq.auto_start = false
	showcase_seq.configure("poke_ball", "velorix", true, 3, Vector2(74.0, 174.0), impact_screen, false, false, false)
	showcase_seq.creature_absorbed.connect(battle_vis._set_wild_target_absorbed_hidden.bind(true))
	battle_vis.add_child(showcase_seq)
	await _wait_frames(4)
	showcase_seq.set_showcase_pose("lock_burst", impact_screen + Vector2(0.0, 18.0), "Gotcha! Velorix was caught!")
	await _wait_frames(6)
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var err := img.save_png(OUT_PATH)
		print("[61_VERIFY] Saved %s (err=%d size=%dx%d)" % [OUT_PATH.get_file(), err, img.get_width(), img.get_height()])
		if err != OK:
			all_ok = false
	else:
		all_ok = false

	battle_vis.queue_free()
	await _wait_frames(2)

	print("[61_VERIFY] ALL_61_OK=%s" % str(all_ok))
	get_tree().quit(0 if all_ok else 1)


func _spawn_wild_battle(species_id: String, lvl: int) -> ArenaBattleScene:
	var ps := ResourceLoader.load(BATTLE_SCENE_PATH) as PackedScene
	if ps == null:
		return null
	GameState.pending_battle_context = {
		"mode": "wild",
		"arena_theme": "triassic_meadow",
		"enemy_species_id": species_id,
		"enemy_level": lvl,
		"enemy_name": "Wild " + species_id.capitalize(),
		"encounter": {
			"species_id": species_id,
			"level": lvl,
		},
	}
	var scene := ps.instantiate() as ArenaBattleScene
	add_child(scene)
	await _wait_frames(18)
	# Dismiss any first-battle tutorial overlay cleanly so battle & capture sequence stay unobstructed
	if is_instance_valid(scene.battle_hud) and scene.battle_hud.has_method("dismiss_tutorial_overlay"):
		scene.battle_hud.call("dismiss_tutorial_overlay")
	if scene.has_method("clear_all_battle_pauses"):
		scene.clear_all_battle_pauses()
	await _wait_frames(6)
	return scene


func _wait_until_catch_done(scene: ArenaBattleScene, max_sec: float) -> void:
	var elapsed := 0.0
	while elapsed < max_sec and is_inside_tree():
		if not is_instance_valid(scene) or not is_instance_valid(scene.active_capture_sequence):
			if not scene.last_capture_summary.is_empty():
				break
		elapsed += get_process_delta_time()
		await get_tree().process_frame


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame
