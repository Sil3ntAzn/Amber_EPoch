extends Node

## Verification & Visual Capture Harness for Task 67:
##  1. BootValidator (0 errors)
##  2. Upper "Wild [Species] (Lv.X) appeared!" encounter banner starts visible, then cleanly
##     fades out via 0.2s tween the instant a Poké Ball is thrown so it NEVER lingers behind
##     "Gotcha! [Species] was caught!".
##  3. Smooth classic Pokémon 5-pointed gold/yellow catch stars (#FFFBE6 -> #FFD24D -> #F4A236,
##     zero dark/black outline, soft additive glow halo), staggered parabolic B2W2 burst motion,
##     and 4-6 tiny twinkling 4-point pixel sparkle motes around the click-in flash.
##  4. Fresh GPU capture at peak sparkle burst -> _visual_check/67a_catch_vfx_polish.png

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/67a_catch_vfx_polish.png"
const BATTLE_SCENE_PATH := "res://scenes/arena_battle.tscn"


func _ready() -> void:
	await get_tree().process_frame
	var all_ok := true

	# 1. BootValidator (0 errors)
	var rep := BootValidator.run_validation(true)
	var errs: Array = rep.get("errors", []) as Array
	print("[67_VERIFY] BootValidator errors=%d checks=%d" % [errs.size(), int(rep.get("checks_run", 0))])
	if not errs.is_empty():
		all_ok = false
		for e in errs:
			print("[67_VERIFY] BOOT_ERR: %s" % str(e))

	# 2. Verify Smooth 5-Pointed Star Texture & Glow Halo (cream core, zero dark outline)
	var star_tex := CaptureSequence.get_smooth_star5_texture()
	var halo_tex := CaptureSequence.get_soft_glow_halo_texture()
	var mote_tex := CaptureSequence.get_twinkle_mote_texture()
	var star_img := star_tex.get_image() if star_tex != null else null
	var center_px := star_img.get_pixel(32, 32) if star_img != null else Color.BLACK
	var dark_outline_px := 0
	var visible_star_px := 0
	if star_img != null:
		for y in range(star_img.get_height()):
			for x in range(star_img.get_width()):
				var c := star_img.get_pixel(x, y)
				if c.a > 0.25:
					visible_star_px += 1
					if c.get_luminance() < 0.35:
						dark_outline_px += 1
	var tex_ok := (
		star_img != null
		and halo_tex != null
		and mote_tex != null
		and center_px.a > 0.95
		and center_px.r > 0.95 and center_px.g > 0.94 and center_px.b > 0.85
		and visible_star_px > 600
		and dark_outline_px == 0
	)
	print("[67_VERIFY] Star5Tex ok=%s center=%s vis_px=%d dark_outline_px=%d" % [
		str(tex_ok), str(center_px), visible_star_px, dark_outline_px
	])
	if not tex_ok:
		all_ok = false

	# Ensure party & Poké Balls exist
	if GameState.party.is_empty():
		GameState.party.append(GameState.create_creature("kindlony", 14))
	GameState.bag["poke_ball"] = max(10, int(GameState.bag.get("poke_ball", 0)))
	if WeatherManager != null and WeatherManager.has_method("set_weather"):
		WeatherManager.call("set_weather", "clear", true, false)

	# 3. Live Wild Battle: verify "Wild Velorix (Lv.10) appeared!" fades out over 0.2s on throw!
	var battle_live := await _spawn_wild_battle("velorix", 10)
	if battle_live == null:
		print("[67_VERIFY] FAIL: Could not load ArenaBattleScene")
		get_tree().quit(1)
		return

	var toast_before_vis := is_instance_valid(battle_live._toast_panel) and battle_live._toast_panel.visible
	var toast_before_txt := battle_live._log_label.text if is_instance_valid(battle_live._log_label) else ""
	var toast_before_a := battle_live._toast_panel.modulate.a if is_instance_valid(battle_live._toast_panel) else -1.0

	battle_live.animate_capture_sequence = true
	battle_live.force_capture_sequence_ui = true
	battle_live.force_guaranteed_catch = false
	battle_live.force_critical_capture = false
	battle_live.force_catch_outcome = 1
	battle_live.throw_capture_orb("poke_ball")

	# Wait 0.28s (> 0.20s tween duration) and confirm the encounter banner has completely faded out!
	await get_tree().create_timer(0.28).timeout
	var toast_after_throw_vis := is_instance_valid(battle_live._toast_panel) and battle_live._toast_panel.visible
	var toast_after_throw_a := battle_live._toast_panel.modulate.a if is_instance_valid(battle_live._toast_panel) else -1.0
	var banner_fade_ok := (
		toast_before_vis
		and toast_before_txt.find("appeared!") >= 0
		and toast_before_a >= 0.90
		and (not toast_after_throw_vis)
		and toast_after_throw_a <= 0.01
	)
	print("[67_VERIFY] EncounterBannerFade before=(vis=%s a=%.2f txt='%s') after_0.28s=(vis=%s a=%.2f) ok=%s" % [
		str(toast_before_vis), toast_before_a, toast_before_txt,
		str(toast_after_throw_vis), toast_after_throw_a, str(banner_fade_ok)
	])
	if not banner_fade_ok:
		all_ok = false

	# Wait for the live catch sequence to complete cleanly too
	await _wait_until_catch_done(battle_live, 12.0)
	await _wait_frames(8)
	var live_caught := bool(battle_live.last_capture_summary.get("caught", false))
	print("[67_VERIFY] LiveCatchCompleted caught=%s wobbles=%d" % [
		str(live_caught), int(battle_live.last_capture_summary.get("wobbles", -1))
	])
	if not live_caught:
		all_ok = false

	battle_live.queue_free()
	await _wait_frames(4)

	# 4. Peak Catch Sparkle Burst Visual Capture (encounter banner cleanly faded out!)
	var battle_vis := await _spawn_wild_battle("velorix", 10)
	if is_instance_valid(battle_vis.pb_engine):
		battle_vis.pb_engine.battle_active = false
	if is_instance_valid(battle_vis.battle_hud):
		battle_vis.battle_hud.set_capture_sequence_active(true)
	# Let the 0.2s encounter banner fade tween finish cleanly
	await get_tree().create_timer(0.26).timeout
	var vis_banner_gone := (not is_instance_valid(battle_vis._toast_panel)) or (not battle_vis._toast_panel.visible)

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
	var ball_rest := impact_screen + Vector2(0.0, 18.0)
	showcase_seq.set_showcase_pose("lock_burst", ball_rest, "Gotcha! Velorix was caught!")
	await _wait_frames(6)

	var star_count := showcase_seq.get_lock_star_count()
	var mote_count := showcase_seq.get_lock_mote_count()
	var star_states := showcase_seq.get_lock_star_states()
	var delays_seen: Dictionary = {}
	var all_above_ball := true
	var any_rotated := false
	for st in star_states:
		delays_seen[int(round(float(st.get("delay", 0.0)) * 1000.0))] = true
		var p: Vector2 = st.get("pos", Vector2.ZERO) as Vector2
		if p.y >= ball_rest.y - 6.0:
			all_above_ball = false
		if absf(float(st.get("rot", 0.0))) > 0.08:
			any_rotated = true
	var burst_ok := (
		vis_banner_gone
		and star_count >= 3 and star_count <= 5
		and mote_count >= 4 and mote_count <= 6
		and delays_seen.size() == star_count
		and all_above_ball
		and any_rotated
	)
	print("[67_VERIFY] LockBurst stars=%d staggered_delays=%d motes=%d above_ball=%s rotated=%s banner_gone=%s ok=%s" % [
		star_count, delays_seen.size(), mote_count, str(all_above_ball), str(any_rotated), str(vis_banner_gone), str(burst_ok)
	])
	if not burst_ok:
		all_ok = false

	var img := get_viewport().get_texture().get_image()
	if img != null:
		var err := img.save_png(OUT_PATH)
		print("[67_VERIFY] Saved %s (err=%d size=%dx%d)" % [OUT_PATH.get_file(), err, img.get_width(), img.get_height()])
		if err != OK:
			all_ok = false
	else:
		all_ok = false

	battle_vis.queue_free()
	await _wait_frames(2)

	print("[67_VERIFY] ALL_67_OK=%s" % str(all_ok))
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
