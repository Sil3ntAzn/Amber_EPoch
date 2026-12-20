extends Node

## Morning Visual Check Pack Capturer & Worst-Case Night + Amber Storm FPS Benchmark
## (res://tools/morning_visual_and_fps.gd)
## Captures fresh crisp 1152x720 screenshots into res://_visual_check/:
##   - 02_hd2d_basalt_haven.png (Day 10:00, Clear)
##   - 02e_basalt_haven_dusk.png (Dusk 18:30, Golden Hour + Lanterns)
##   - 02f_basalt_haven_night.png (Night 22:00, Dusk Lanterns + Glowing Windows)
##   - 01d_hd2d_medbay_2f.png (2F Amber-Core Med-Bay Lounge)
##   - 03_hd2d_pause_menu.png (Split Pause Menu over Basalt Haven)
##   - 03b_hd2d_bag_menu.png (7-Pocket Bag over Basalt Haven)
##   - 02h_basalt_haven_night_storm.png (Bonus: Night 22:00 + Amber Storm worst-case frame)
## And measures live GPU FPS & worst frame time over 180 frames under Night + Amber Storm.

const OUT_DIR: String = "res://_visual_check"
const FPS_REPORT_PATH: String = "res://_visual_check/overnight_fps_report.json"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	AudioServer.set_bus_mute(0, true)
	call_deferred("_run_captures_and_fps")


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
		push_error("MorningVisual: Failed to grab viewport image for %s" % filename)
		return
	var abs_path := ProjectSettings.globalize_path("%s/%s" % [OUT_DIR, filename])
	var err := img.save_png(abs_path)
	if err != OK:
		push_error("MorningVisual: save_png failed (%d) for %s" % [err, abs_path])
	else:
		print("[MORNING VISUAL] Captured %s (%dx%d)" % [abs_path, img.get_width(), img.get_height()])


func _run_captures_and_fps() -> void:
	# ------------------------------------------------------------------
	# 1) 01d_hd2d_medbay_2f.png — 2F Amber-Core Med-Bay Lounge
	# ------------------------------------------------------------------
	GameState.reset_for_new_game(false)
	GameState.trainer_name = "AURORA"
	GameState.trainer_style = "scout_a"
	GameState.party = [GameState.create_creature("kindlony", 12)]
	GameState.party_changed.emit()
	if MissionManager != null:
		MissionManager.reset_all_missions()
		MissionManager.accept_mission("basalt_harvest")
		GameState.berry_harvested.emit("qa_plot_1", "oran_sap_berry", 5, true)
	var med2_ps := load("res://overworld/interiors/medbay_2f.tscn") as PackedScene
	var med2_sc := med2_ps.instantiate() as MedBay2FInterior
	add_child(med2_sc)
	await _wait_frames(6)
	if is_instance_valid(med2_sc.player):
		med2_sc.player.global_position = Vector2(-12.0, 66.0)
		med2_sc.player.set_facing(Vector2.UP)
		if is_instance_valid(med2_sc.follower):
			med2_sc.follower.global_position = Vector2(20.0, 72.0)
			med2_sc.follower.sync_with_lead_party_member()
	await _wait_sec(0.85)
	await _snap("01d_hd2d_medbay_2f.png")
	med2_sc.queue_free()
	if MissionManager != null:
		MissionManager.reset_all_missions()
	await _wait_frames(6)

	# ------------------------------------------------------------------
	# 2) 02_hd2d_basalt_haven.png (Day 10:00, Clear)
	# ------------------------------------------------------------------
	GameState.party = [GameState.create_creature("kindlony", 10)]
	GameState.party_changed.emit()
	GameState.set_flag("starter_chosen", true, false)
	GameState.set_flag("mom_intro_seen", true, false)
	GameState.set_flag("has_running_shoes", true, false)
	GameState.pending_warp_spawn_id = ""
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(10.0, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)
	var town_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var town_sc := town_ps.instantiate() as OverworldZone2D
	add_child(town_sc)
	await _wait_frames(6)
	if is_instance_valid(town_sc.player):
		town_sc.player.global_position = Vector2(432.0, 260.0)
		town_sc.player.facing_dir = Vector2.UP
		town_sc.player.breadcrumb_trail.clear()
		town_sc.player.breadcrumb_trail.append(Vector2(406.0, 272.0))
		if is_instance_valid(town_sc.follower):
			town_sc.follower.global_position = Vector2(406.0, 272.0)
			town_sc.follower.sync_with_lead_party_member()
		if is_instance_valid(town_sc.hd2d_stage):
			town_sc.hd2d_stage._cam_dist = 18.6
	await _wait_sec(0.85)
	if is_instance_valid(town_sc.follower):
		town_sc.follower.global_position = Vector2(406.0, 272.0)
	await _wait_frames(3)
	await _snap("02_hd2d_basalt_haven.png")

	# ------------------------------------------------------------------
	# 3) 03_hd2d_pause_menu.png & 03b_hd2d_bag_menu.png
	# ------------------------------------------------------------------
	var pm_m1 := GameState.create_creature("kindlony", 14)
	pm_m1["held_item"] = "primal_fang"
	pm_m1["exp"] = int(float(GameState.get_exp_for_next_level(14)) * 0.72)
	var pm_m2 := GameState.create_creature("finnyx", 12)
	pm_m2["hp"] = int(float(pm_m2.get("max_hp", 32)) * 0.62)
	pm_m2["held_item"] = "oran_sap_berry"
	pm_m2["exp"] = int(float(GameState.get_exp_for_next_level(12)) * 0.44)
	var pm_m3 := GameState.create_creature("cycylo", 11)
	pm_m3["hp"] = int(float(pm_m3.get("max_hp", 30)) * 0.19)
	pm_m3["status"] = "burn"
	pm_m3["exp"] = int(float(GameState.get_exp_for_next_level(11)) * 0.85)
	GameState.party = [pm_m1, pm_m2, pm_m3]
	GameState.wallet = 2450
	GameState.cleared_apex_trials.assign(["triassic_trial", "caldera_trial"])
	for sp_c in ["kindlony", "finnyx", "cycylo"]:
		GameState.mark_species_caught(sp_c, false, false)
	GameState.bag["potion"] = 5
	GameState.bag["super_potion"] = 3
	GameState.bag["amber_nectar"] = 2
	GameState.bag["revive"] = 2
	GameState.bag["amber_orb"] = 10
	GameState.bag["great_orb"] = 4
	GameState.bag["oran_sap_berry"] = 6
	GameState.bag["amber_sitrus_berry"] = 3
	GameState.bag["sweet_amber_honey"] = 3
	GameState.bag["charred_relic"] = 1
	GameState.bag["damp_amber_shard"] = 1
	GameState.bag["tm_flamethrower"] = 1
	GameState.bag["amber_gourd_pail"] = 1
	GameState.bag["fossilized_sap_chunk"] = 3
	GameState.party_changed.emit()

	if is_instance_valid(town_sc.pause_menu):
		town_sc.pause_menu.open_menu(false)
		await _wait_frames(5)
		await _snap("03_hd2d_pause_menu.png")
		var bag_vis := town_sc.pause_menu.open_bag()
		bag_vis.set_pocket(0)
		await _wait_frames(5)
		await _snap("03b_hd2d_bag_menu.png")
		bag_vis.close_popup()
		town_sc.pause_menu.close_menu()
		await _wait_frames(4)
	town_sc.queue_free()
	await _wait_frames(6)

	# ------------------------------------------------------------------
	# 4) 02e_basalt_haven_dusk.png (Dusk 18:30)
	# ------------------------------------------------------------------
	GameState.party = [GameState.create_creature("kindlony", 10)]
	GameState.party_changed.emit()
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(18.5, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)
	var dusk_sc := town_ps.instantiate() as OverworldZone2D
	add_child(dusk_sc)
	await _wait_frames(6)
	if is_instance_valid(dusk_sc.player):
		dusk_sc.player.global_position = Vector2(432.0, 256.0)
		dusk_sc.player.facing_dir = Vector2.UP
		dusk_sc.player.breadcrumb_trail.clear()
		dusk_sc.player.breadcrumb_trail.append(Vector2(404.0, 268.0))
		if is_instance_valid(dusk_sc.follower):
			dusk_sc.follower.global_position = Vector2(404.0, 268.0)
			dusk_sc.follower.sync_with_lead_party_member()
		if is_instance_valid(dusk_sc.hd2d_stage):
			dusk_sc.hd2d_stage._cam_dist = 18.6
	await _wait_sec(0.85)
	await _wait_frames(3)
	await _snap("02e_basalt_haven_dusk.png")
	dusk_sc.queue_free()
	await _wait_frames(6)

	# ------------------------------------------------------------------
	# 5) 02f_basalt_haven_night.png (Night 22:00, Clear)
	# ------------------------------------------------------------------
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(22.0, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)
	var night_sc := town_ps.instantiate() as OverworldZone2D
	add_child(night_sc)
	await _wait_frames(6)
	if is_instance_valid(night_sc.player):
		night_sc.player.global_position = Vector2(432.0, 256.0)
		night_sc.player.facing_dir = Vector2.UP
		night_sc.player.breadcrumb_trail.clear()
		night_sc.player.breadcrumb_trail.append(Vector2(404.0, 268.0))
		if is_instance_valid(night_sc.follower):
			night_sc.follower.global_position = Vector2(404.0, 268.0)
			night_sc.follower.sync_with_lead_party_member()
		if is_instance_valid(night_sc.hd2d_stage):
			night_sc.hd2d_stage._cam_dist = 18.6
	await _wait_sec(0.9)
	await _wait_frames(3)
	await _snap("02f_basalt_haven_night.png")

	# ------------------------------------------------------------------
	# 6) Worst-Case Lighting & Weather FPS Check: Night (22:00) + Amber Storm!
	# ------------------------------------------------------------------
	if WeatherManager != null:
		WeatherManager.set_weather("amber_storm", true)
	# Warm up 35 frames so all storm GPUParticles/CPUParticles, dusk lanterns & ACES bloom are live
	for _w in range(35):
		await get_tree().process_frame
	await _snap("02h_basalt_haven_night_storm.png")

	var frame_ms: Array[float] = []
	var prev_us: int = Time.get_ticks_usec()
	for _f in range(180):
		await get_tree().process_frame
		var now_us: int = Time.get_ticks_usec()
		frame_ms.append(float(now_us - prev_us) / 1000.0)
		prev_us = now_us

	var sum_ms: float = 0.0
	var worst_ms: float = 0.0
	var best_ms: float = 999999.0
	for ms in frame_ms:
		sum_ms += ms
		if ms > worst_ms:
			worst_ms = ms
		if ms < best_ms:
			best_ms = ms
	var sorted_ms: Array[float] = frame_ms.duplicate()
	sorted_ms.sort()
	var p95_ms: float = sorted_ms[clampi(int(round(float(sorted_ms.size()) * 0.95)), 0, sorted_ms.size() - 1)]
	var avg_ms: float = sum_ms / float(maxi(1, frame_ms.size()))
	var avg_fps: float = 1000.0 / maxf(0.01, avg_ms)
	var min_fps: float = 1000.0 / maxf(0.01, worst_ms)
	var p95_fps: float = 1000.0 / maxf(0.01, p95_ms)
	var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var primitives: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var video_mem_mb: float = roundf((Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0)) * 100.0) / 100.0

	var fps_report: Dictionary = {
		"scene": "res://scenes/overworld/basalt_haven.tscn",
		"condition": "Night (22:00) + Amber Storm (all dusk lanterns + storm particles + ACES bloom)",
		"frames_sampled": frame_ms.size(),
		"avg_fps": roundf(avg_fps * 10.0) / 10.0,
		"p95_fps": roundf(p95_fps * 10.0) / 10.0,
		"min_fps": roundf(min_fps * 10.0) / 10.0,
		"avg_frame_ms": roundf(avg_ms * 100.0) / 100.0,
		"p95_frame_ms": roundf(p95_ms * 100.0) / 100.0,
		"worst_frame_ms": roundf(worst_ms * 100.0) / 100.0,
		"best_frame_ms": roundf(best_ms * 100.0) / 100.0,
		"draw_calls": draw_calls,
		"primitives": primitives,
		"video_mem_mb": video_mem_mb,
		"vsync_mode": DisplayServer.window_get_vsync_mode(),
	}
	var abs_fps := ProjectSettings.globalize_path(FPS_REPORT_PATH)
	var f := FileAccess.open(abs_fps, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(fps_report, "  ") + "\n")
		f.close()
	print("[MORNING FPS] Night + Amber Storm (180 frames): avg=%.1f FPS (%.2f ms) | p95=%.1f FPS (%.2f ms) | worst=%.2f ms (%.1f FPS) | draws=%d | vram=%.2f MB" % [
		float(fps_report["avg_fps"]), float(fps_report["avg_frame_ms"]),
		float(fps_report["p95_fps"]), float(fps_report["p95_frame_ms"]),
		float(fps_report["worst_frame_ms"]), float(fps_report["min_fps"]),
		draw_calls, video_mem_mb
	])

	night_sc.queue_free()
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(10.0, true)
	await _wait_frames(4)
	get_tree().quit(0)
