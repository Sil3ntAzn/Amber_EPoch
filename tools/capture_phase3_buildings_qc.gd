extends Node

## Phase 3 Pokémon-Style Building Designs & Town/Interior Layouts QC Capture Script
## (res://tools/capture_phase3_buildings_qc.gd)
## Captures 4 apples-to-apples live-GPU views into _visual_check/phase_3/:
##   01_basalt_haven_buildings.png  (Von Valencius Lab, cottages, town plaza, fences/lampposts/paths)
##   02_ochrebasin_gym_mart.png     (Warden Trial Hall, Med-Bay, Tech-Mart, town streetscape flow)
##   03_medbay_interior.png         (Med-Bay Healing Sanctuary interior, counter, PC, sprites, lighting)
##   04_techmart_interior.png       (Tech-Mart Supply Outpost interior, stocked shelves, counter, lighting)

var _tag: String = "before"
var _out_dir: String = ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			_tag = arg.substr(6).strip_edges().to_lower()
	var env_tag := OS.get_environment("PHASE3_TAG").strip_edges().to_lower()
	if not env_tag.is_empty():
		_tag = env_tag
	_out_dir = ProjectSettings.globalize_path("res://_visual_check/phase_3")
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
		print("[PHASE3_QC] Saved %s (%dx%d err=%d)" % [path, img.get_width(), img.get_height(), err])


func _capture_scene(scene_path: String, hour_of_day: float, out_file: String, player_pos_override: Vector2 = Vector2(-1, -1)) -> void:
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
		push_error("[PHASE3_QC] Missing scene: %s" % scene_path)
		return
	var scn := ps.instantiate()
	add_child(scn)
	await _wait_frames(10)
	if player_pos_override.x >= 0.0:
		if scn.has_node("YSortEntities/OverworldPlayer"):
			(scn.get_node("YSortEntities/OverworldPlayer") as Node2D).position = player_pos_override
		elif "player" in scn and is_instance_valid(scn.player):
			scn.player.position = player_pos_override
	if HUDToastManager != null:
		HUDToastManager.dismiss_all()
	await _wait_frames(14)
	await _snap(out_file)
	scn.queue_free()
	await _wait_frames(5)


func _run() -> void:
	print("=== PHASE 3 BUILDINGS & INTERIORS QC (%s) ===" % _tag.to_upper())
	GameState.reset_for_new_game(false, "user://phase3_qc_tmp_save.json")
	var mon0 := GameState.create_creature("kindlony", 24, "jolly")
	mon0["moves"] = ["flamethrower", "flame_charge", "quick_attack", "protect"]
	var mon1 := GameState.create_creature("finnyx", 24, "modest")
	mon1["moves"] = ["surf", "ice_beam", "aqua_jet", "protect"]
	GameState.party = [mon0, mon1]
	GameState.set_flag("starter_chosen", true, false)
	GameState.set_flag("lab_intro_complete", true, false)
	GameState.set_flag("act1_birch_rescue_complete", true, false)
	GameState.set_flag("battle_tutorial_complete", true, false)
	GameState.set_flag("first_battle_tutorial_done", true, false)

	# 1. Basalt Haven Plaza & Landmark Buildings (Lab + Cottages + Town Flow)
	await _capture_scene(
		"res://scenes/overworld/basalt_haven.tscn",
		10.5,
		"%s_01_basalt_haven_buildings.png" % _tag,
		Vector2(352.0, 272.0)
	)

	# 2. Ochrebasin Town Streetscape (Warden Trial Hall + Med-Bay + Tech-Mart)
	await _capture_scene(
		"res://scenes/overworld/ochrebasin.tscn",
		11.0,
		"%s_02_ochrebasin_gym_mart.png" % _tag,
		Vector2(296.0, 232.0)
	)

	# 3. Med-Bay Healing Sanctuary Interior
	await _capture_scene(
		"res://overworld/interiors/med_bay_interior.tscn",
		11.0,
		"%s_03_medbay_interior.png" % _tag
	)

	# 4. Tech-Mart Supply Outpost Interior
	await _capture_scene(
		"res://overworld/interiors/tech_mart_interior.tscn",
		11.0,
		"%s_04_techmart_interior.png" % _tag
	)

	print("=== PHASE 3 BUILDINGS & INTERIORS QC (%s) COMPLETE ===" % _tag.to_upper())
	get_tree().quit(0)
