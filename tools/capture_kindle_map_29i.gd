extends Node

## GPU Visual Verification Capture: Carved-Basalt & Amber-Gold Kindle Map Overhaul (Hub 1: OCHREBASIN)
## Saves: D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/29i_kindle_map_overhaul.png (1152x720)
## Verifies:
##  1. Canonical Hub 1 Name Sync: OCHREBASIN (THE BASIN CROSSROADS) + exact updated description
##  2. Carved-Basalt & Amber-Gold Frame: Title plate w/ ammonite reliefs, beveled Era tabs, MESOZOIC BASIN / locked FUSION REGION (POST-GAME)
##  3. Illustrated Mesozoic Basin Island Map + glowing hex hubs + amber routes + animated corner-bracket reticle + bottom-left legend pill
##  4. Right-Hand Info Panel: Icon-backed facility pills (MED, MART, BOX, TRIAL, BOARD), Warden Taro (* CLEARED + TRIAL #1), Ptero Taxi Ready (5 Landing Pads) & PTERO TAXI -> MED-BAY [E]

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/29i_kindle_map_overhaul.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_capture")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_capture() -> void:
	var win := get_window()
	if win != null:
		win.size = Vector2i(1152, 720)
	await _wait_frames(3)

	# Configure realistic mid-early progression showcasing 5 Ptero Taxi landing pads + Warden Taro Cleared + Fusion locked
	GameState.is_prime_sovereign = false
	GameState.set_flag("fusion_region_unlocked", false, false)
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.visited_zones.clear()
	for z in ["basalt_haven", "route_1", "sparkcrag_city", "fernhollow", "caldera_flats", "amberlink_hub", "fernwood_canopy"]:
		GameState.mark_zone_visited(z, false, false)
	GameState.current_zone_id = "basalt_haven"
	GameState.cleared_apex_trials = ["trial_01_taro"]
	FastTravelManager.unlock_ptero_whistle(false)

	# Mount Basalt Haven behind the map so the subtle dark dim keeps world depth cleanly alive
	var bh := (load("res://scenes/overworld/basalt_haven.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(bh)
	await _wait_frames(5)

	var map_ui := (load("res://ui/TownMapUI.tscn") as PackedScene).instantiate() as WorldMapPopup
	map_ui.perform_scene_change = false
	add_child(map_ui)
	await _wait_frames(4)
	map_ui.select_zone("ochrebasin", false)
	await _wait_frames(18)

	print("[CAPTURE 29I] Selected=%s | Title=%s | Subtitle=%s | Era=%s | WarpBtn=%s" % [
		map_ui.get_selected_zone_id(),
		map_ui._zone_name_lbl.text,
		map_ui._zone_subtitle_lbl.text,
		map_ui._era_pill_lbl.text,
		map_ui._warp_btn.text,
	])

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE 29I] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])

	map_ui.queue_free()
	bh.queue_free()
	await _wait_frames(3)
	get_tree().quit(0)
