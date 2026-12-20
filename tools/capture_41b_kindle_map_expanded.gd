extends Node

## Visual Verification Capture — 41b Expanded 12-Settlement Volcanic Ring Kindle Map.
## Saves D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/41b_kindle_map_expanded.png

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/41b_kindle_map_expanded.png"


func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1152, 720))
	await get_tree().process_frame
	await get_tree().process_frame

	# Ensure BootValidator passes cleanly with 0 errors across all 12 settlements & routes!
	var report := BootValidator.run_validation(true)
	print("CAPTURE_41B_BOOT_ERRORS=", int(report.get("error_count", -1)))

	# Populate a realistic mid-campaign state (Act I + Act II visited, Act III upcoming)
	# so both glowing unlocked amber routes, upcoming dashed routes, the Sea Ferry arc,
	# Caldera Ridge Pass, Rest Houses, and Warden Trial cards shine simultaneously!
	GameState.active_rift_outbreaks.clear()
	GameState.visited_zones.clear()
	for z_id in [
		"fernhollow", "basalt_haven", "ochrebasin", "sparkcrag", "ashcradle",
		"bogstilt", "tideglass_cove", "frosthearth",
	]:
		GameState.mark_zone_visited(z_id, false, false)
	GameState.current_zone_id = "tideglass_cove"
	GameState.cleared_apex_trials.clear()
	for tid in ["trial_01_taro", "trial_02_mirei", "trial_03_garrick", "trial_04_soren"]:
		GameState.cleared_apex_trials.append(tid)
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag(StoryFlags.ACT1_KORR_RELAY_CLEARED, true, false)
	GameState.set_flag(StoryFlags.ACT1_IGNITION_FOSSIL_RESOLVED, true, false)
	GameState.set_flag(StoryFlags.ACT2_HUB_LOCKDOWN_CLEARED, true, false)
	FastTravelManager.unlock_ptero_whistle(false)

	var bg_scene := (load("res://scenes/overworld/basalt_haven.tscn") as PackedScene).instantiate()
	add_child(bg_scene)
	await get_tree().process_frame
	await get_tree().process_frame

	var map_ui := (load("res://ui/TownMapUI.tscn") as PackedScene).instantiate() as WorldMapPopup
	map_ui.perform_scene_change = false
	add_child(map_ui)
	await get_tree().process_frame
	await get_tree().process_frame
	# Select NEW expansion Major City Tideglass Cove so inspector showcases Act II · Jurassic, Major City,
	# Battle Dojo, Museum, Ferry link, Trial #5 Warden Yara crest & Ptero Taxi!
	map_ui.select_zone("tideglass_cove", false)
	for _i in range(6):
		await get_tree().process_frame

	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(OUT_PATH)
	print("CAPTURE_41B_SAVED=", OUT_PATH, " err=", err, " size=", img.get_size())

	# Also verify keyboard/controller navigation between connected nodes & Rest House inspection!
	var before_id := map_ui.get_selected_zone_id()
	map_ui.select_nearest_in_direction(Vector2.LEFT)
	var after_left := map_ui.get_selected_zone_id()
	map_ui.select_rest_house("rh_mirewatch_cabin", false)
	var rest_sel := map_ui.get_selected_rest_id()
	print("CAPTURE_41B_NAV=", before_id, " -> ", after_left, " rest=", rest_sel)

	get_tree().quit(0)
