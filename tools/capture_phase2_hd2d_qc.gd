extends Node

## Phase 2 AAA HD-2D Visuals, Lighting & Shaders QC Capture Script
## (res://tools/capture_phase2_hd2d_qc.gd)
## Captures 4 apples-to-apples live-GPU scenes into _visual_check/phase_2/:
##   01_town_daylight_basalt_haven.png   (ACES Filmic, warm/cool grading, shafts, contact shadows, rim light, pollen)
##   02_water_foliage_tideglass.png      (Pixel-art water ripples/foam/reflections, swaying foliage, coastal mist)
##   03_volcanic_night_ashcradle.png     (Selective HDR bloom, warm lava + cool moonlight sprite rim-light, embers)
##   04_battle_hd2d_lighting.png         (Battle WorldEnvironment, volumetric shafts, fighter rim-light, embers)

var _tag: String = "before"
var _out_dir: String = ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			_tag = arg.substr(6).strip_edges().to_lower()
	var env_tag := OS.get_environment("PHASE2_TAG").strip_edges().to_lower()
	if not env_tag.is_empty():
		_tag = env_tag
	_out_dir = ProjectSettings.globalize_path("res://_visual_check/phase_2")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	call_deferred("_run")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var path := _out_dir.path_join(filename)
		var err := img.save_png(path)
		print("[PHASE2_QC] Saved %s (%dx%d err=%d)" % [path, img.get_width(), img.get_height(), err])


func _capture_overworld_zone(scene_path: String, hour_of_day: float, out_file: String, player_pos_override: Vector2 = Vector2(-1, -1)) -> void:
	if TimeOfDayManager != null:
		TimeOfDayManager.is_paused = true
		if TimeOfDayManager.has_method("set_time_hours"):
			TimeOfDayManager.set_time_hours(hour_of_day)
		else:
			GameState.world_time_hours = hour_of_day
	if WeatherManager != null and WeatherManager.has_method("set_weather"):
		WeatherManager.set_weather("clear", true)
	var ps := load(scene_path) as PackedScene
	if ps == null:
		push_error("[PHASE2_QC] Missing scene: %s" % scene_path)
		return
	var zone := ps.instantiate()
	add_child(zone)
	await _wait_frames(10)
	if player_pos_override.x >= 0.0 and zone.has_node("YSortEntities/OverworldPlayer"):
		var pl := zone.get_node("YSortEntities/OverworldPlayer") as Node2D
		if pl != null:
			pl.position = player_pos_override
	elif player_pos_override.x >= 0.0 and "player" in zone and is_instance_valid(zone.player):
		zone.player.position = player_pos_override
	# Hide transient location toast banner if present so the full HD-2D world is unobstructed
	if HUDToastManager != null:
		HUDToastManager.dismiss_all()
	await _wait_frames(14)
	await _snap(out_file)
	zone.queue_free()
	await _wait_frames(4)


func _run() -> void:
	print("=== PHASE 2 HD-2D VISUAL QC (%s) ===" % _tag.to_upper())
	GameState.reset_for_new_game(false, "user://phase2_qc_tmp_save.json")
	var mon0 := GameState.create_creature("kindlony", 28, "jolly")
	mon0["moves"] = ["flamethrower", "flame_charge", "quick_attack", "protect"]
	var mon1 := GameState.create_creature("finnyx", 28, "modest")
	mon1["moves"] = ["surf", "ice_beam", "aqua_jet", "protect"]
	GameState.party = [mon0, mon1]
	GameState.set_flag("starter_chosen", true, false)
	GameState.set_flag("lab_intro_complete", true, false)
	GameState.set_flag("act1_birch_rescue_complete", true, false)
	GameState.set_flag("battle_tutorial_complete", true, false)
	GameState.set_flag("first_battle_tutorial_done", true, false)

	# 1. Basalt Haven (Daylight Morning 10:00 — town lighting, shafts, sprite contact shadows & rim light, pollen)
	await _capture_overworld_zone(
		"res://scenes/overworld/basalt_haven.tscn",
		10.0,
		"%s_01_town_daylight_basalt_haven.png" % _tag,
		Vector2(352.0, 296.0)
	)

	# 2. Tideglass Cove Harbor (Golden Afternoon 16:00 — animated pixel water, shoreline foam, reflections, coastal foliage)
	await _capture_overworld_zone(
		"res://scenes/overworld/tideglass_cove.tscn",
		16.0,
		"%s_02_water_foliage_tideglass.png" % _tag,
		Vector2(676.0, 336.0)
	)

	# 3. Ashcradle (Moonlit Night 21:30 — selective HDR bloom on lava/lanterns, warm lava + cool moonlight sprite rim-light, embers)
	await _capture_overworld_zone(
		"res://scenes/overworld/ashcradle.tscn",
		21.5,
		"%s_03_volcanic_night_ashcradle.png" % _tag
	)

	# 4. Route 1 Sun-Dappled Trail (Late Afternoon 16:30 — wind-sway tall grass/foliage, volumetric sunbeams, layered pollen)
	await _capture_overworld_zone(
		"res://scenes/overworld/route_1.tscn",
		16.5,
		"%s_04_foliage_sunbeams_route1.png" % _tag,
		Vector2(384.0, 304.0)
	)

	# 5. Volcanic Cavern Battle Arena (ACES Filmic, HDR bloom, light shafts, fighter rim-light & contact shadows, embers)
	if TimeOfDayManager != null:
		GameState.world_time_hours = 18.5
	var enemy_ace := GameState.create_creature("tricerock", 28, "adamant")
	enemy_ace["moves"] = ["rock_slide", "earthquake", "flare_blitz", "stone_edge"]
	GameState.pending_battle_context = {
		"mode": "trainer",
		"is_apex_trial": true,
		"is_simulated_bout": true,
		"trial_id": "trial_01_taro",
		"trainer_id": "phase2_qc_warden",
		"trainer_name": "Warden Monty",
		"party_roster": [enemy_ace],
		"arena_theme": "volcanic_cavern",
		"lighting_preset": "CAVERN_VOLCANIC",
		"hazard_preset_id": "caldera_vents",
		"skip_warden_intro": true,
	}
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	arena.show_level_up_ui = false
	arena.animate_capture_sequence = false
	add_child(arena)
	await _wait_frames(18)
	arena.fade_out_encounter_banner(0.0)
	await _wait_frames(6)
	await _snap("%s_05_battle_hd2d_lighting.png" % _tag)
	arena.queue_free()
	await _wait_frames(4)

	print("=== PHASE 2 HD-2D VISUAL QC (%s) COMPLETE ===" % _tag.to_upper())
	get_tree().quit(0)
