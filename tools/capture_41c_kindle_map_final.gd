extends Node

## Visual Verification Capture — 41c Final 12-Settlement Volcanic Ring Kindle Map.
## Instantiates res://ui/KindleMap.tscn, verifies BootValidator (0 errors), tests
## [Q/E] era filters, [WASD] node navigation, [ENTER] fast travel modal, and saves
## D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/41c_kindle_map_final.png

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/41c_kindle_map_final.png"


func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1152, 720))
	await get_tree().process_frame
	await get_tree().process_frame

	var report := BootValidator.run_validation(true)
	print("CAPTURE_41C_BOOT_ERRORS=", int(report.get("error_count", -1)), " CHECKS=", int(report.get("checks_run", 0)))

	# Full 12/12 Locations · 8/8 Trials · Fast Travel [ON] state matching the Kindle Map showcase!
	GameState.active_rift_outbreaks.clear()
	GameState.visited_zones.clear()
	for z_id in [
		"fernhollow", "basalt_haven", "ochrebasin", "sparkcrag", "ashcradle",
		"bogstilt", "frosthearth", "tideglass_cove", "cycad_spire", "drakeperch",
		"rimwatch_camp", "geyserwind_hall",
	]:
		GameState.mark_zone_visited(z_id, false, false)
	GameState.current_zone_id = "tideglass_cove"
	GameState.cleared_apex_trials.clear()
	for tid in [
		"trial_01_taro", "trial_02_mirei", "trial_03_garrick", "trial_04_soren",
		"trial_05_yara", "trial_06_cael", "trial_07_orin", "trial_08_draka",
	]:
		GameState.cleared_apex_trials.append(tid)
	for i in range(1, 9):
		GameState.set_flag("apex_trial_%d_cleared" % i, true, false)
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag(StoryFlags.ACT1_KORR_RELAY_CLEARED, true, false)
	GameState.set_flag(StoryFlags.ACT1_IGNITION_FOSSIL_RESOLVED, true, false)
	GameState.set_flag(StoryFlags.ACT2_HUB_LOCKDOWN_CLEARED, true, false)
	FastTravelManager.unlock_ptero_whistle(false)

	var bg_scene := (load("res://scenes/overworld/basalt_haven.tscn") as PackedScene).instantiate()
	add_child(bg_scene)
	await get_tree().process_frame
	await get_tree().process_frame

	var map_ui := (load("res://ui/KindleMap.tscn") as PackedScene).instantiate() as KindleMap
	map_ui.perform_scene_change = false
	add_child(map_ui)
	await get_tree().process_frame
	await get_tree().process_frame

	# Focus Tideglass Cove to showcase JURASSIC ERA, TRIAL V · REEF ARENA, Biome Preview Thumbnail,
	# bulleted FACILITIES list, Warden Yara Trial Card, and [ENTER] FAST TRAVEL CTA!
	map_ui.select_zone("tideglass_cove", false)
	for _i in range(6):
		await get_tree().process_frame

	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(OUT_PATH)
	print("CAPTURE_41C_SAVED=", OUT_PATH, " err=", err, " size=", img.get_size())
	print("CAPTURE_41C_PROGRESS=", map_ui._progress_lbl.text)
	print("CAPTURE_41C_ZONE=", map_ui._zone_name_lbl.text, " | ERA=", map_ui._era_pill_lbl.text, " | TIER=", map_ui._tier_pill_lbl.text)
	print("CAPTURE_41C_FACS=", map_ui._facilities_row.get_child_count(), " BIOME_TEX=", map_ui._biome_preview_rect.texture != null)
	print("CAPTURE_41C_NODES=", map_ui.get_visible_region_nodes().size(), " REST_HOUSES=", map_ui.get_visible_rest_houses().size())

	# Verify [Q]/[E] era cycling, [WASD] directional nav, and [ENTER] warp confirmation!
	map_ui.cycle_era_filter(1)
	var era_e := map_ui.get_active_era_filter()
	map_ui.cycle_era_filter(-1)
	var era_q := map_ui.get_active_era_filter()
	map_ui.select_nearest_in_direction(Vector2.LEFT)
	var nav_left := map_ui.get_selected_zone_id()
	var nav_rest := map_ui.get_selected_rest_id()
	map_ui.select_zone("tideglass_cove", false)
	map_ui.open_warp_confirmation()
	var confirm_ok := map_ui.is_warp_confirm_open()
	map_ui.cancel_warp_confirmation()
	print("CAPTURE_41C_CONTROLS=era_e:%s era_q:%s nav_left:%s/%s confirm:%s" % [era_e, era_q, nav_left, nav_rest, str(confirm_ok)])

	get_tree().quit(0)
